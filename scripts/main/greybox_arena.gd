extends Node2D
## 阶段一灰盒手感与构筑闭环试玩验证场（暗紫斜向菱形赛博网格 + 2D HDR Glow + 关卡进度与终局 Boss + 经验球吸附 + 4 选 1 票据升级 + 结算重开）。
##
## 测试热键（仅用于本验证场，不改动 project.godot 正式输入映射）：
## - 1–4：开关/解锁 W01–W04（升级选卡弹出时由 LevelUpScreen 优先拦截）
## - R：能量满 100 时释放觉醒奥义全屏 Cut-in；U：调试一键满奥义能量
## - K：立即召唤阶段一终局 Boss《终极甲方 · DDL 裁决机》
## - V：开关自动波次刷怪导演 WaveDirector（默认开启，2s 宽限期后开始出怪）
## - G：围绕主角一键刷出 15 只测试怪潮（10 摸鱼史莱姆 + 5 暴走键盘侠）
## - B：切换测试发弹塔弹幕类型（普通红弹 +8 能量 / Boss 品红弹 +12 能量）
## - F：切换弹幕发射模式（三向扇形 / 八向环形 / 停火）
## - F3：开关左上角详细调试信息浮层（默认隐藏，展示正式紧凑街机 HUD）
## - Esc（pause 动作）：经 TimeManager 暂停 / 恢复
## - T：一键重置主角、等级经验、波次导演、强化构筑、清空怪潮与全部对象池活跃节点

const _WEAPON_W01: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _WEAPON_W02: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _WEAPON_W03: WeaponData = preload("res://data/weapons/res_wpn_w03_muyu.tres")
const _WEAPON_W04: WeaponData = preload("res://data/weapons/res_wpn_w04_truck.tres")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _KEYBOARD_SCENE: PackedScene = preload("res://scenes/enemies/enemy_keyboard_warrior.tscn")

## 封闭竞技场总宽高（px，中心位于原点）。
const ARENA_SIZE_PX: float = 2800.0
const ARENA_HALF_PX: float = 1400.0
const DIAMOND_STEP_PX: float = 116.0
const PLAYER_SPAWN_POS: Vector2 = Vector2(-240.0, 0.0)
const TURRET_FIRE_INTERVAL_SEC: float = 1.20
const BULLET_SPEED_NORMAL: float = 310.0
const BULLET_SPEED_BOSS: float = 270.0
const BULLET_RADIUS_NORMAL: float = 10.0
const BULLET_RADIUS_BOSS: float = 14.0
const BULLET_LIFETIME_SEC: float = 10.0
const BULLET_CULL_MARGIN_PX: float = 48.0
const TEST_WAVE_SIZE: int = 15
const TEST_WAVE_MIN_RADIUS_PX: float = 330.0
const TEST_WAVE_MAX_RADIUS_PX: float = 470.0
const _PAUSE_REASON: StringName = &"greybox_pause"
const _LOG_MODULE: String = "GreyboxArena"

## 固定测试发弹塔发射模式。
enum FirePattern {
	SPREAD_3 = 0,
	RING_8 = 1,
	PAUSED = 2,
}

enum _VentPhase {
	IDLE = 0,
	TELEGRAPH = 1,
	ERUPTING = 2,
}

class _ThermalVent extends RefCounted:
	var position: Vector2 = Vector2.ZERO
	var radius: float = 88.0
	var phase: _VentPhase = _VentPhase.IDLE
	var timer: float = 4.0
	var burn_tick: float = 0.0
	var boost_cooldown: float = 0.0

class _LanternTether extends RefCounted:
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO
	var remaining: float = 10.0
	var zap_tick: float = 0.0

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var floor_grid: Node2D = $FloorGrid
@onready var battlefield_decals: BattlefieldDecals = $BattlefieldDecals
@onready var props_container: Node2D = $PropsContainer
@onready var xp_orbs_container: Node2D = $XpOrbsContainer
@onready var test_turret: Node2D = $TestTurret
@onready var enemies_container: Node2D = $EnemiesContainer
@onready var hazards_container: Node2D = $HazardsContainer
@onready var player: PlayerController = $Player
@onready var weapon_controller: WeaponController = $WeaponController
@onready var skill_controller: SkillController = $SkillController
@onready var level_up_manager: LevelUpManager = $LevelUpManager
@onready var wave_director: WaveDirector = $WaveDirector
@onready var synergy_manager: SynergyManager = $SynergyManager
@onready var ultimate_controller: UltimateController = $UltimateController
@onready var arena_event_director: ArenaEventDirector = $ArenaEventDirector
@onready var ultimate_cutin_overlay: UltimateCutinOverlay = $UltimateCutinOverlay
@onready var camera_controller: CameraController = $CameraController
@onready var combat_hud: CombatHUD = $CombatHUD
@onready var level_up_screen: LevelUpScreen = $LevelUpScreen
@onready var run_result_screen: RunResultScreen = $RunResultScreen
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var chest_open_screen: ChestOpenScreen = $ChestOpenScreen
@onready var black_market_screen: BlackMarketScreen = $BlackMarketScreen
@onready var boss_warning_overlay: BossWarningOverlay = $BossWarningOverlay
@onready var debug_margin: MarginContainer = $DebugHUD/Margin

## 非无头实机游玩时 Boss 击杀后的慢动作爆裂特写延时（秒；--headless 无头测试环境或 <= 0 时立即同步弹出结算）。
@export var boss_victory_delay_sec: float = 0.75
@onready var debug_label: Label = $DebugHUD/Margin/Panel/DebugLabel
@onready var paused_label: Label = $DebugHUD/PausedLabel

var _run_state: RunState = RunState.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _boss_hazard_mode: bool = false
var _fire_pattern: FirePattern = FirePattern.PAUSED
var _fire_cooldown: float = 0.75
var _ring_phase_angle: float = 0.0
var _turret_aim_angle: float = PI
var _pause_handle: int = -1
var _kill_count: int = 0
var _elite_kill_count: int = 0
var _last_graze_note: String = "无"
var _player_diamond_cell: Vector2i = Vector2i(99999, 99999)
var _step_trail: Dictionary = {}
var _vending_spawn_timer: float = 18.0
var _thermal_vents: Array[_ThermalVent] = []
var _lantern_tethers: Array[_LanternTether] = []
var _last_ny_anchor_pos: Vector2 = Vector2(INF, INF)
var _ny_tether_phase: float = 0.0
var _gold_credited_this_run: int = 0
var _base_gold_multiplier: float = 1.0
var _boss_victory_pending: bool = false
var _boss_victory_timer: float = 0.0
var _boss_kill_burst_pos: Vector2 = Vector2.ZERO
var _boss_kill_burst_stage: int = 0
var _chests_opened_this_run: int = 0
var _boss_rush_stage_saved: bool = false
var _saved_stage_before_boss_rush: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
var _boss_rush_hits_taken: int = 0
var _boss_rush_market_node: Node2D = null
var _boss_rush_market_phase: float = 0.0
var floor_fx_overlay: Node2D = null
var stage_env_layer: StageEnvironmentLayer = null
var viewport_frame_layer: StageViewportFrameLayer = null
var fever_system: FeverSystem = null
var proc_chain_engine: ProcChainEngine = null
var gamble_altar_screen: GambleAltarScreen = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RunConfig.sanitize_selected_stage()
	_rng.randomize()
	_configure_hdr_environment()
	_ensure_enemy_hazard_pool()
	VFXManager.ensure_pools_ready()

	floor_grid.z_index = -80
	floor_grid.draw.connect(_on_floor_grid_draw)
	floor_fx_overlay = Node2D.new()
	floor_fx_overlay.name = "FloorFxOverlay"
	floor_fx_overlay.z_index = -79
	floor_fx_overlay.draw.connect(_on_floor_fx_overlay_draw)
	add_child(floor_fx_overlay)
	stage_env_layer = StageEnvironmentLayer.new()
	stage_env_layer.name = "StageEnvironmentLayer"
	stage_env_layer.arena_half_px = ARENA_HALF_PX
	add_child(stage_env_layer)
	viewport_frame_layer = StageViewportFrameLayer.new()
	viewport_frame_layer.name = "StageViewportFrameLayer"
	add_child(viewport_frame_layer)
	test_turret.z_index = 45
	test_turret.add_to_group(PlayerController.AIM_TARGET_GROUP)
	test_turret.draw.connect(_on_test_turret_draw)
	test_turret.visible = false

	player.position = PLAYER_SPAWN_POS
	player.bind_run_state(_run_state)
	if viewport_frame_layer != null:
		viewport_frame_layer.setup(player)
	DamagePipeline.bind_run_state(_run_state)
	_player_diamond_cell = _world_to_diamond_cell(player.position)

	weapon_controller.setup(player)
	weapon_controller.bind_run_state(_run_state)
	skill_controller.setup(player, weapon_controller, hazards_container, true)

	level_up_manager.setup(player, weapon_controller, _run_state, xp_orbs_container, true)
	_apply_character_loadout()
	_apply_meta_bonuses()
	_apply_gemini_contract()
	_base_gold_multiplier = level_up_manager.gold_gain_multiplier
	_init_stage_hazards()
	level_up_screen.bind_manager(level_up_manager)
	wave_director.arena_half_px = ARENA_HALF_PX
	wave_director.setup(player, _run_state, enemies_container, hazards_container)
	_prewarm_combat_assets()
	synergy_manager.setup(player, weapon_controller, level_up_manager, _run_state)
	ultimate_controller.setup(player, weapon_controller, _run_state, hazards_container, ultimate_cutin_overlay)
	chest_open_screen.bind_systems(weapon_controller, level_up_manager, _run_state)
	black_market_screen.bind_systems(player, level_up_manager, _run_state)
	arena_event_director.arena_half_px = ARENA_HALF_PX
	arena_event_director.setup(player, _run_state, level_up_manager, wave_director, props_container)
	fever_system = FeverSystem.new()
	fever_system.name = "FeverSystem"
	add_child(fever_system)
	fever_system.setup(player, weapon_controller, level_up_manager)
	if not fever_system.fever_started.is_connected(_on_fever_started):
		fever_system.fever_started.connect(_on_fever_started)
	proc_chain_engine = ProcChainEngine.new()
	proc_chain_engine.name = "ProcChainEngine"
	add_child(proc_chain_engine)
	proc_chain_engine.setup(player, level_up_manager, hazards_container, props_container)
	gamble_altar_screen = GambleAltarScreen.new()
	gamble_altar_screen.name = "GambleAltarScreen"
	add_child(gamble_altar_screen)
	gamble_altar_screen.setup(player, weapon_controller, level_up_manager, wave_director, _run_state, spawn_cyber_chest)
	if not gamble_altar_screen.pact_chosen.is_connected(_on_gamble_pact_chosen):
		gamble_altar_screen.pact_chosen.connect(_on_gamble_pact_chosen)
	if not arena_event_director.event_started.is_connected(_on_arena_event_started):
		arena_event_director.event_started.connect(_on_arena_event_started)
	if not arena_event_director.event_completed.is_connected(_on_arena_event_completed):
		arena_event_director.event_completed.connect(_on_arena_event_completed)
	if not arena_event_director.black_market_interact_requested.is_connected(_on_black_market_interact):
		arena_event_director.black_market_interact_requested.connect(_on_black_market_interact)
	if not arena_event_director.gamble_altar_interact_requested.is_connected(_on_gamble_altar_interact):
		arena_event_director.gamble_altar_interact_requested.connect(_on_gamble_altar_interact)
	if not black_market_screen.purchase_completed.is_connected(_on_black_market_purchased):
		black_market_screen.purchase_completed.connect(_on_black_market_purchased)
	if not chest_open_screen.rewards_claimed.is_connected(_on_chest_rewards_claimed):
		chest_open_screen.rewards_claimed.connect(_on_chest_rewards_claimed)
	if not wave_director.run_timer_completed.is_connected(_on_run_timer_completed):
		wave_director.run_timer_completed.connect(_on_run_timer_completed)
	if not wave_director.wave_changed.is_connected(_on_wave_changed):
		wave_director.wave_changed.connect(_on_wave_changed)
	if not wave_director.elite_spawned.is_connected(_on_elite_spawned):
		wave_director.elite_spawned.connect(_on_elite_spawned)
	if not wave_director.boss_warning_started.is_connected(_on_boss_warning_started):
		wave_director.boss_warning_started.connect(_on_boss_warning_started)
	if not wave_director.boss_spawned.is_connected(_on_boss_spawned):
		wave_director.boss_spawned.connect(_on_boss_spawned)
	if not wave_director.boss_defeated.is_connected(_on_boss_defeated):
		wave_director.boss_defeated.connect(_on_boss_defeated)
	if not wave_director.boss_rush_round_started.is_connected(_on_boss_rush_round_started):
		wave_director.boss_rush_round_started.connect(_on_boss_rush_round_started)
	if not wave_director.boss_rush_intermission_started.is_connected(_on_boss_rush_intermission_started):
		wave_director.boss_rush_intermission_started.connect(_on_boss_rush_intermission_started)
	if not wave_director.boss_rush_reinforcement_spawned.is_connected(_on_boss_rush_reinforcement_spawned):
		wave_director.boss_rush_reinforcement_spawned.connect(_on_boss_rush_reinforcement_spawned)
	if not wave_director.boss_rush_enrage_triggered.is_connected(_on_boss_rush_enrage_triggered):
		wave_director.boss_rush_enrage_triggered.connect(_on_boss_rush_enrage_triggered)
	if not wave_director.endless_tier_changed.is_connected(_on_endless_tier_changed):
		wave_director.endless_tier_changed.connect(_on_endless_tier_changed)
	if not run_result_screen.restart_requested.is_connected(_reset_arena):
		run_result_screen.restart_requested.connect(_reset_arena)
	if not run_result_screen.main_menu_requested.is_connected(_go_to_main_menu):
		run_result_screen.main_menu_requested.connect(_go_to_main_menu)
	if not run_result_screen.endless_requested.is_connected(_enter_endless_mode):
		run_result_screen.endless_requested.connect(_enter_endless_mode)
	if pause_menu != null:
		if not pause_menu.resume_requested.is_connected(_toggle_pause):
			pause_menu.resume_requested.connect(_toggle_pause)
		if not pause_menu.restart_requested.is_connected(_reset_arena):
			pause_menu.restart_requested.connect(_reset_arena)
		if not pause_menu.main_menu_requested.is_connected(_go_to_main_menu):
			pause_menu.main_menu_requested.connect(_go_to_main_menu)

	combat_hud.bind(player, _run_state, level_up_manager, skill_controller)
	combat_hud.bind_weapon_controller(weapon_controller)
	_sync_hud_character_identity()
	combat_hud.bind_synergy_manager(synergy_manager)
	combat_hud.bind_wave_director(wave_director)
	combat_hud.bind_event_director(arena_event_director)
	combat_hud.bind_fever_system(fever_system)
	if RunConfig.has_gemini_contract():
		var c_name: String = String(RunConfig.active_gemini_contract.get("contract_name", "AI契约"))
		var c_mod: String = RunConfig.format_contract_modifiers(RunConfig.active_gemini_contract)
		combat_hud.show_banner("✨ AI 契约生效：%s（%s）" % [c_name, c_mod], Color(0.84, 0.46, 1.0, 1.0))
	if not combat_hud.pause_button_pressed.is_connected(_toggle_pause):
		combat_hud.pause_button_pressed.connect(_toggle_pause)

	camera_controller.set_arena_bounds(Rect2(-ARENA_HALF_PX, -ARENA_HALF_PX, ARENA_SIZE_PX, ARENA_SIZE_PX))
	camera_controller.set_follow_target(player, true)
	VFXManager.register_camera(camera_controller)
	debug_margin.visible = false
	paused_label.visible = false

	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)
	if not EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.connect(_on_player_damaged)
	if not player.death_defy_triggered.is_connected(_on_player_death_defy_triggered):
		player.death_defy_triggered.connect(_on_player_death_defy_triggered)

	floor_grid.queue_redraw()
	if floor_fx_overlay != null:
		floor_fx_overlay.queue_redraw()
	test_turret.queue_redraw()
	AudioManager.set_boss_bgm_mode(false)
	AudioManager.play_stage_bgm(int(RunConfig.selected_stage))
	_start_boss_rush_if_selected()
	Log.info(_LOG_MODULE, "赛博验证场已就绪（关卡进度 + 终局 Boss + HDR Glow）。按 K 立即召唤 Boss，U 满奥义，R 释放奥义，F3 开关调试浮层。")

func _exit_tree() -> void:
	if _boss_rush_stage_saved:
		RunConfig.selected_stage = _saved_stage_before_boss_rush
		_boss_rush_stage_saved = false
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	if EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.disconnect(_on_player_damaged)
	DamagePipeline.bind_run_state(null)
	EnemyBase.clear_spatial_grid_cache()
	AudioManager.set_boss_bgm_mode(false)
	VFXManager.register_camera(null)
	WaveDirector.release_all_enemy_pools()
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	PoolManager.release_all(XPOrb.POOL_KEY)
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_check: InputEventKey = event as InputEventKey
		if key_check.pressed and not key_check.echo and key_check.physical_keycode == KEY_F3:
			toggle_debug_overlay()
			get_viewport().set_input_as_handled()
			return

	if level_up_screen.is_open() or run_result_screen.is_open() or chest_open_screen.is_open() or black_market_screen.is_open() or (gamble_altar_screen != null and gamble_altar_screen.is_open()):
		return

	if event.is_action_pressed(&"pause"):
		if pause_menu != null and pause_menu.is_settings_open():
			return
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		match key_event.physical_keycode:
			KEY_1:
				var on_w01: bool = toggle_or_unlock_test_weapon(WeaponController.WEAPON_ID_KATANA)
				Log.info(_LOG_MODULE, "W01【折叠机械太刀】: %s" % ("开启" if on_w01 else "关闭"))
			KEY_2:
				var on_w02: bool = toggle_or_unlock_test_weapon(WeaponController.WEAPON_ID_KEYCAP_SMG)
				Log.info(_LOG_MODULE, "W02【弹幕键帽冲锋枪】: %s" % ("开启" if on_w02 else "关闭"))
			KEY_3:
				var on_w03: bool = toggle_or_unlock_test_weapon(WeaponController.WEAPON_ID_MUYU)
				Log.info(_LOG_MODULE, "W03【物理超度木鱼】: %s" % ("开启" if on_w03 else "关闭"))
			KEY_4:
				var on_w04: bool = toggle_or_unlock_test_weapon(WeaponController.WEAPON_ID_TRUCK)
				Log.info(_LOG_MODULE, "W04【次元裂隙大运卡车】: %s" % ("开启" if on_w04 else "关闭"))
			KEY_K:
				var boss: EnemyBase = wave_director.force_spawn_boss()
				if boss != null:
					var bname: String = String(boss.call(&"get_boss_display_name")) if boss.has_method(&"get_boss_display_name") else EnemyBossDDL.BOSS_DISPLAY_NAME
					Log.info(_LOG_MODULE, "调试召唤：终局 Boss【%s】已登场！" % bname)
			KEY_V:
				wave_director.enabled = not wave_director.enabled
				Log.info(_LOG_MODULE, "自动波次导演: %s" % ("开启" if wave_director.enabled else "暂停"))
			KEY_U:
				ultimate_controller.add_energy(100.0)
				Log.info(_LOG_MODULE, "调试充能：觉醒奥义已满 100%，按 R 释放全屏 Cut-in！")
			KEY_G:
				var spawned: int = spawn_test_wave(TEST_WAVE_SIZE)
				Log.info(_LOG_MODULE, "已围绕主角刷出 %d 只测试怪潮（当前存活 %d）。" % [spawned, _count_live_enemies()])
			KEY_B:
				_boss_hazard_mode = not _boss_hazard_mode
				test_turret.queue_redraw()
				Log.info(_LOG_MODULE, "测试发弹塔已切换为: %s" % ("BOSS 弹 (+12 能量)" if _boss_hazard_mode else "普通弹 (+8 能量)"))
			KEY_F:
				_fire_pattern = ((int(_fire_pattern) + 1) % 3) as FirePattern
				test_turret.visible = (_fire_pattern != FirePattern.PAUSED) or debug_margin.visible
				Log.info(_LOG_MODULE, "测试发弹塔弹型已切换为: %s" % _get_pattern_label())
			KEY_T:
				_reset_arena()
			KEY_X:
				if combat_hud != null:
					combat_hud._on_speed_pressed()
				else:
					TimeManager.toggle_double_speed()
			KEY_J:
				trigger_showcase_new_skills()
				Log.info(_LOG_MODULE, "快捷体验：已解锁并齐发 S10–S18 特色绝技与 R19 咧嘴暴击猫！")

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	if _boss_victory_pending:
		_tick_boss_victory_finale(real_delta)
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta > 0.0:
		_run_state.elapsed_sec += combat_delta
		_update_turret(combat_delta)
		_cull_out_of_bounds_hazards()
		var cell: Vector2i = _world_to_diamond_cell(player.position)
		var floor_dirty: bool = false
		if cell != _player_diamond_cell:
			_player_diamond_cell = cell
			_step_trail[cell] = 1.0
			floor_dirty = true
		elif not _step_trail.has(cell):
			_step_trail[cell] = 1.0
			floor_dirty = true
		var expired_cells: Array[Vector2i] = []
		for k: Variant in _step_trail.keys():
			var c: Vector2i = k as Vector2i
			if c == _player_diamond_cell:
				_step_trail[c] = 1.0
				continue
			var v: float = float(_step_trail[c]) - combat_delta * 1.15
			if v <= 0.01:
				expired_cells.append(c)
			else:
				_step_trail[c] = v
			floor_dirty = true
		for ec: Vector2i in expired_cells:
			_step_trail.erase(ec)
		if floor_dirty and floor_fx_overlay != null:
			floor_fx_overlay.queue_redraw()
		_update_thermal_vents(combat_delta)
		_update_new_year_map_mechanics(combat_delta)
		_update_vending_spawner(combat_delta)
		_update_boss_rush_intermission_market(combat_delta)

	paused_label.visible = false
	if debug_margin.visible:
		_refresh_debug_overlay()

## 切换 F3 详细调试文本浮层的显隐状态并返回切换结果。
func toggle_debug_overlay() -> bool:
	debug_margin.visible = not debug_margin.visible
	player.show_debug_hurtbox = debug_margin.visible
	player.queue_redraw()
	test_turret.visible = debug_margin.visible or (_fire_pattern != FirePattern.PAUSED)
	if debug_margin.visible:
		_refresh_debug_overlay()
	return debug_margin.visible

## 快捷测试开关 W01–W04：若武器尚未解锁则立即以 Lv.1 装配启用并刷新 HUD，否则切换启停状态。
func toggle_or_unlock_test_weapon(weapon_id: StringName) -> bool:
	if weapon_controller.has_weapon(weapon_id):
		return weapon_controller.toggle_weapon(weapon_id)
	var data: WeaponData = null
	match weapon_id:
		WeaponController.WEAPON_ID_KATANA:
			data = _WEAPON_W01
		WeaponController.WEAPON_ID_KEYCAP_SMG:
			data = _WEAPON_W02
		WeaponController.WEAPON_ID_MUYU:
			data = _WEAPON_W03
		WeaponController.WEAPON_ID_TRUCK:
			data = _WEAPON_W04
	if data == null:
		return false
	var added_lv: int = weapon_controller.upgrade_or_add_weapon(data)
	combat_hud.refresh_build_icons()
	return added_lv > 0

## 快捷演示 S10–S16 高燃特效与爆梗绝技 + R19 咧嘴暴击猫（解锁至展示阶位并立即齐发，按 J 触发）。
func trigger_showcase_new_skills() -> void:
	if level_up_manager == null or weapon_controller == null or player == null:
		return
	var targets: Dictionary = {
		&"R19": 2,
		&"S10_DRAGON_DANMAKU_CARP": 4,
		&"S11_COME_HERE": 3,
		&"S12_LOVE_MYSELF": 3,
		&"S13_TIME_ALMOST_UP": 3,
		&"S14_RUN_AWAY_BRO": 3,
		&"S15_NAH_ID_WIN": 1,
		&"S16_WINTER_IS_COMING": 2,
		&"S17_DAIPAI": 3,
		&"S18_NO_SUCH_PERSON": 3,
	}
	for rid_var: Variant in targets.keys():
		var rid: StringName = rid_var as StringName
		var want_lv: int = int(targets[rid])
		while level_up_manager.get_relic_stacks(rid) < want_lv:
			if not level_up_manager.grant_relic_by_id(rid):
				break
	weapon_controller.trigger_love_myself_cast()
	weapon_controller.trigger_time_stop_cast()
	weapon_controller.trigger_come_here_cast()
	weapon_controller.trigger_run_away_cast()
	weapon_controller.trigger_daipai_cast()
	weapon_controller.trigger_no_such_person_cast()
	weapon_controller.trigger_cyber_dragon_cast(Vector2(0.85, -0.52).normalized())
	if combat_hud != null:
		combat_hud.refresh_build_icons()
		combat_hud.show_banner("✨ 绝技全开！带派不老铁 / 查无此人 / 会赢的 / 凛冬将至 / 跑路了兄弟！", Color(0.36, 0.96, 1.0, 1.0))

## 返回当前单局运行态引用。
func get_run_state() -> RunState:
	return _run_state

## 在主角周围环形刷出测试怪潮（默认 15 只，约 2:1 比例混合摸鱼史莱姆与暴走键盘侠）。
func spawn_test_wave(count: int = TEST_WAVE_SIZE) -> int:
	var total: int = maxi(count, 0)
	var limit: float = ARENA_HALF_PX - 80.0
	var base_angle: float = _rng.randf_range(0.0, TAU)
	var spawned: int = 0
	for i: int in range(total):
		var is_warrior: bool = (i % 3) == 2
		var scene: PackedScene = _KEYBOARD_SCENE if is_warrior else _SLIME_SCENE
		var enemy: EnemyBase = scene.instantiate() as EnemyBase
		var angle: float = base_angle + (TAU * float(i) / float(maxi(total, 1))) + _rng.randf_range(-0.14, 0.14)
		var dist: float = _rng.randf_range(TEST_WAVE_MIN_RADIUS_PX, TEST_WAVE_MAX_RADIUS_PX)
		var spawn_pos: Vector2 = player.global_position + Vector2.from_angle(angle) * dist
		spawn_pos.x = clampf(spawn_pos.x, -limit, limit)
		spawn_pos.y = clampf(spawn_pos.y, -limit, limit)
		enemy.position = spawn_pos
		enemy.set_target(player)
		enemies_container.add_child(enemy)
		spawned += 1
	return spawned

func _configure_hdr_environment() -> void:
	if world_environment == null:
		return
	var env: Environment = world_environment.environment
	if env == null:
		env = Environment.new()
		world_environment.environment = env
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

func _ensure_enemy_hazard_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		32,
		true
	)

func _update_turret(combat_delta: float) -> void:
	var to_player: Vector2 = player.global_position - test_turret.global_position
	if to_player.length_squared() > 0.01:
		_turret_aim_angle = to_player.angle()
		test_turret.queue_redraw()
	if _fire_pattern == FirePattern.PAUSED:
		return
	_fire_cooldown -= combat_delta
	if _fire_cooldown <= 0.0:
		_fire_cooldown = TURRET_FIRE_INTERVAL_SEC
		_emit_test_volley()

func _emit_test_volley() -> void:
	var speed: float = BULLET_SPEED_BOSS if _boss_hazard_mode else BULLET_SPEED_NORMAL
	var bullet_radius: float = BULLET_RADIUS_BOSS if _boss_hazard_mode else BULLET_RADIUS_NORMAL
	var dmg: float = 16.0 if _boss_hazard_mode else 10.0
	var src: StringName = &"turret_boss_orb" if _boss_hazard_mode else &"turret_normal_orb"

	match _fire_pattern:
		FirePattern.SPREAD_3:
			var offsets: Array[float] = [-0.26, 0.0, 0.26]
			for offset_rad: float in offsets:
				var dir: Vector2 = Vector2.from_angle(_turret_aim_angle + offset_rad)
				_spawn_hazard(dir * speed, bullet_radius, dmg, src)
		FirePattern.RING_8:
			var count: int = 8
			for i: int in range(count):
				var angle: float = _ring_phase_angle + (TAU * float(i) / float(count))
				var dir: Vector2 = Vector2.from_angle(angle)
				_spawn_hazard(dir * speed, bullet_radius, dmg, src)
			_ring_phase_angle = wrapf(_ring_phase_angle + 0.32, 0.0, TAU)

func _spawn_hazard(vel: Vector2, bullet_radius: float, dmg: float, src: StringName) -> void:
	_ensure_enemy_hazard_pool()
	var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, hazards_container)
	if not (node is HazardBase):
		return
	var hazard: HazardBase = node as HazardBase
	hazard.visible = true
	hazard.position = test_turret.position + vel.normalized() * 30.0
	hazard.configure(_boss_hazard_mode, dmg, src, vel, bullet_radius, BULLET_LIFETIME_SEC)

func _cull_out_of_bounds_hazards() -> void:
	var bound: float = ARENA_HALF_PX + BULLET_CULL_MARGIN_PX
	var children: Array[Node] = hazards_container.get_children()
	for child: Node in children:
		if child is Node2D and (child as CanvasItem).visible:
			var pos: Vector2 = (child as Node2D).position
			if absf(pos.x) > bound or absf(pos.y) > bound:
				if not PoolManager.release_node(child):
					child.queue_free()

func _count_live_enemies() -> int:
	var count: int = 0
	for child: Node in enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			count += 1
	return count

func _toggle_pause() -> void:
	if level_up_screen.is_open() or run_result_screen.is_open() or chest_open_screen.is_open() or black_market_screen.is_open() or (gamble_altar_screen != null and gamble_altar_screen.is_open()):
		return
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1
		if pause_menu != null:
			pause_menu.hide_menu()
	else:
		_pause_handle = TimeManager.push_pause(_PAUSE_REASON)
		if pause_menu != null:
			pause_menu.show_menu()

func _reset_arena() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1
	if pause_menu != null:
		pause_menu.hide_menu()
	run_result_screen.hide_result()
	level_up_screen.hide_draft()
	if chest_open_screen != null and chest_open_screen.is_open():
		chest_open_screen.claim_and_close()
	if black_market_screen != null and black_market_screen.is_open():
		black_market_screen.close_market()
	if gamble_altar_screen != null and gamble_altar_screen.is_open():
		gamble_altar_screen.close_altar()
	if boss_warning_overlay != null:
		boss_warning_overlay.cancel()
	_boss_victory_pending = false
	_boss_victory_timer = 0.0
	AudioManager.set_boss_bgm_mode(false)
	AudioManager.play_stage_bgm(int(RunConfig.selected_stage))
	if battlefield_decals != null:
		battlefield_decals.clear_all()
	if props_container != null:
		for p: Node in props_container.get_children():
			p.queue_free()
	_boss_rush_market_node = null
	_boss_rush_hits_taken = 0
	if _boss_rush_stage_saved:
		RunConfig.selected_stage = _saved_stage_before_boss_rush
		_boss_rush_stage_saved = false
	_step_trail.clear()
	_vending_spawn_timer = 18.0
	level_up_manager.reset()
	wave_director.reset()
	arena_event_director.reset()
	if fever_system != null:
		fever_system.reset()
	if proc_chain_engine != null:
		proc_chain_engine.reset_counters()
	synergy_manager.reset()
	ultimate_controller.reset()
	TimeManager.reset()
	DamagePipeline.reset()
	_run_state.reset_damage_stats()
	DamagePipeline.bind_run_state(_run_state)
	VFXManager.reset()
	WaveDirector.release_all_enemy_pools()
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	PoolManager.release_all(XPOrb.POOL_KEY)
	for child: Node in enemies_container.get_children():
		if not PoolManager.release_node(child):
			child.queue_free()
	for child: Node in get_children():
		if (
			child is MemeThrowProjectile
			or child is MemePieDecoy
			or child is SkillCyberDragonEntity
			or child is SkillComeHereEntity
			or child is SkillLoveMyselfEntity
			or child is SkillTimeStopEntity
			or child is SkillRunAwayBroEntity
			or child is SkillNahIdWinLowerBody
			or child is SkillWinterDomainEntity
			or child is SkillDaipaiEntity
			or child is SkillNoSuchPersonEntity
			or child is SkillHandcuffLinkEntity
			or child is SkillCrazyThursdayEntity
			or child is SkillRaceChallengeEntity
			or child is WeaponDingChainEntity
			or child is RelicGrinCatVFX
		):
			child.queue_free()
	skill_controller.reset()
	player.reset_stat_modifiers()
	player.reset_state(PLAYER_SPAWN_POS)
	weapon_controller.reset_progression()
	_apply_character_loadout()
	_apply_meta_bonuses()
	_apply_gemini_contract()
	_base_gold_multiplier = level_up_manager.gold_gain_multiplier
	_gold_credited_this_run = 0
	_init_stage_hazards()
	_sync_hud_character_identity()
	synergy_manager.recompute()
	camera_controller.clear_trauma()
	camera_controller.set_follow_target(player, true)
	combat_hud.set_active_boss(null)
	combat_hud.refresh_build_icons()
	combat_hud.refresh_status()
	_fire_cooldown = 0.75
	_kill_count = 0
	_elite_kill_count = 0
	_chests_opened_this_run = 0
	_last_graze_note = "已重置"
	EnemyBase.clear_spatial_grid_cache()
	_player_diamond_cell = _world_to_diamond_cell(player.position)
	floor_grid.queue_redraw()
	if floor_fx_overlay != null:
		floor_fx_overlay.queue_redraw()
	_start_boss_rush_if_selected()
	Log.info(_LOG_MODULE, "赛博验证场状态与波次升级进度已重置。")

func _on_graze_success(hazard_id: int, is_boss: bool, energy_gained: float, _world_pos: Vector2) -> void:
	var kind: String = "BOSS" if is_boss else "NORMAL"
	_last_graze_note = "#%d (%s) +%.1f 能量" % [hazard_id, kind, energy_gained]

func _on_enemy_killed(enemy: Node2D, ctx: AttackContext, world_pos: Vector2) -> void:
	_kill_count += 1
	var eid: StringName = _resolve_enemy_codex_id(enemy)
	var is_boss_kill: bool = (enemy is EnemyBossDDL) or (enemy is EnemyBossAICore) or (enemy is EnemyBossNailong) or (enemy is EnemyBossNian)
	SaveManager.record_enemy_kill(eid, 1, is_boss_kill)
	_check_kill_achievements(eid, ctx)
	if is_boss_kill:
		return
	var is_elite_kill: bool = (enemy is EnemyEliteKPI) or (enemy is EnemyElitePenguin)
	if not is_elite_kill and enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		if eb.enemy_data != null and eb.enemy_data.is_elite:
			is_elite_kill = true
	if is_elite_kill:
		_elite_kill_count += 1
		var elite_gold: int = maxi(int(roundf(14.0 * maxf(level_up_manager.gold_gain_multiplier, 0.1))), 14)
		_run_state.gold += elite_gold
		for i: int in range(4):
			var angle: float = (TAU * float(i) / 4.0) + _rng.randf_range(-0.25, 0.25)
			var speed: float = _rng.randf_range(100.0, 175.0)
			level_up_manager.spawn_xp_orb(world_pos, 10, Vector2.from_angle(angle) * speed)
		spawn_field_pickup(FieldPickup.PickupKind.MAGNET, world_pos)
		spawn_cyber_chest(world_pos + Vector2(36.0, 0.0))

func _on_player_damaged(amount: float, remaining_hp: float, source_id: StringName) -> void:
	if wave_director != null and wave_director.is_boss_rush_mode() and amount > 0.0:
		_boss_rush_hits_taken += 1
	if _run_state != null:
		_run_state.record_player_hit(source_id, amount, remaining_hp)
	if (remaining_hp <= 0.0 or player.is_dead) and not run_result_screen.is_open():
		level_up_screen.hide_draft()
		var in_endless: bool = wave_director.is_endless_mode()
		var gold_delta: int = maxi(_run_state.gold - _gold_credited_this_run, 0) if in_endless else -1
		run_result_screen.show_result(
			false,
			_run_state,
			_kill_count,
			_elite_kill_count,
			wave_director.get_current_wave_title(),
			false,
			wave_director.get_stage_progress() * 100.0,
			in_endless,
			gold_delta
		)
		_gold_credited_this_run = _run_state.gold

func _on_run_timer_completed() -> void:
	if run_result_screen.is_open() or _boss_victory_pending:
		return
	var use_slowmo_delay: bool = (
		wave_director.is_boss_defeated()
		and boss_victory_delay_sec > 0.0
		and DisplayServer.get_name() != "headless"
	)
	if use_slowmo_delay:
		_boss_victory_pending = true
		_boss_victory_timer = boss_victory_delay_sec
		_boss_kill_burst_stage = 0
		TimeManager.request_slowmo(boss_victory_delay_sec, 0.22, 9, &"boss_kill_finale")
		return
	_show_victory_result_now()

func _show_victory_result_now() -> void:
	_boss_victory_pending = false
	if not run_result_screen.is_open():
		level_up_screen.hide_draft()
		if player != null and player.is_upper_body_only:
			SaveManager.unlock_achievement("nah_id_win_survivor")
		var boss_rush_new_record: bool = false
		var boss_rush_report: Dictionary = {}
		if wave_director.is_boss_rush_mode():
			var grade_info: Dictionary = RunConfig.evaluate_boss_rush_grade(
				_run_state.elapsed_sec,
				_boss_rush_hits_taken,
				wave_director.get_boss_rush_speed_kills()
			)
			var bonus_gold: int = int(grade_info.get("bonus_gold", RunConfig.BOSS_RUSH_CLEAR_BONUS_GOLD))
			_run_state.gold += bonus_gold
			boss_rush_new_record = SaveManager.record_boss_rush_clear(_run_state.elapsed_sec)
			boss_rush_report = grade_info.duplicate()
			boss_rush_report["speed_kills"] = wave_director.get_boss_rush_speed_kills()
			boss_rush_report["hits_taken"] = _boss_rush_hits_taken
			boss_rush_report["round_times"] = wave_director.get_boss_rush_round_times()
			boss_rush_report["is_new_record"] = boss_rush_new_record
		run_result_screen.show_result(
			true,
			_run_state,
			_kill_count,
			_elite_kill_count,
			wave_director.get_current_wave_title(),
			wave_director.is_boss_defeated(),
			wave_director.get_stage_progress() * 100.0,
			wave_director.is_endless_mode(),
			-1,
			boss_rush_new_record,
			boss_rush_report
		)
		_gold_credited_this_run = _run_state.gold

func _tick_boss_victory_finale(real_delta: float) -> void:
	_boss_victory_timer -= maxf(real_delta, 0.0)
	if _boss_kill_burst_stage == 0 and _boss_victory_timer <= boss_victory_delay_sec * 0.66:
		_boss_kill_burst_stage = 1
		VFXManager.spawn_hit_spark(_boss_kill_burst_pos + Vector2(-42.0, -24.0), Color(0.32, 1.85, 2.2, 1.0), 1.5)
		VFXManager.spawn_aura_pulse(_boss_kill_burst_pos, 180.0, Color(0.28, 0.96, 1.0, 0.94), Color(1.0, 0.86, 0.24, 0.94), 0.36)
	elif _boss_kill_burst_stage == 1 and _boss_victory_timer <= boss_victory_delay_sec * 0.33:
		_boss_kill_burst_stage = 2
		VFXManager.spawn_hit_spark(_boss_kill_burst_pos + Vector2(46.0, 18.0), Color(2.1, 0.45, 1.25, 1.0), 1.6)
		VFXManager.spawn_aura_pulse(_boss_kill_burst_pos, 240.0, Color(1.0, 0.24, 0.64, 0.96), Color(1.0, 0.92, 0.32, 0.96), 0.42)
	if _boss_victory_timer <= 0.0:
		_show_victory_result_now()

func _enter_endless_mode() -> void:
	wave_director.start_endless_mode()
	player.heal(player.max_hp * 0.35)
	level_up_manager.gold_gain_multiplier = _base_gold_multiplier * wave_director.get_endless_gold_multiplier()
	if combat_hud != null:
		combat_hud.show_banner("🔥 进入无尽加班模式！每分钟怪物与金币倍率持续升级！", Color(0.82, 0.40, 1.0, 1.0))
		combat_hud.refresh_status()

func _on_endless_tier_changed(minute_index: int, scale_mult: float) -> void:
	level_up_manager.gold_gain_multiplier = _base_gold_multiplier * wave_director.get_endless_gold_multiplier()
	if minute_index >= 5:
		SaveManager.unlock_achievement("endless_5min")
	if minute_index >= 2 and combat_hud != null:
		combat_hud.show_banner(
			"∞ 无尽加班第 %d 分钟！敌怪倍率 x%.2f / 金币倍率 x%.2f" % [
				minute_index,
				scale_mult,
				wave_director.get_endless_gold_multiplier(),
			],
			Color(0.84, 0.42, 1.0, 1.0)
		)

func _on_player_death_defy_triggered(_cooldown_sec: float) -> void:
	SaveManager.unlock_achievement("death_defy_clutch")
	if combat_hud != null:
		combat_hud.show_banner("🛡 触发【他出了一个名刀司命】！1 秒无敌！", Color(1.0, 0.88, 0.24, 1.0))

func _check_kill_achievements(eid: StringName, ctx: AttackContext) -> void:
	if _kill_count >= 150:
		SaveManager.unlock_achievement("kill_150_run")
	if _kill_count >= 500:
		SaveManager.unlock_achievement("kill_500_run")
	if (SaveManager.total_kills + _kill_count) >= 1000:
		SaveManager.unlock_achievement("kill_1000_total")
	if ctx != null and ctx.source_id == &"S04_HUPOWANG":
		SaveManager.record_hupowang_kill(1)
	if eid == &"ppt_spinner" and SaveManager.get_enemy_kill_count(&"ppt_spinner") >= 15:
		SaveManager.unlock_achievement("anti_ppt_master")
	elif eid == &"laser_drone" and SaveManager.get_enemy_kill_count(&"laser_drone") >= 15:
		SaveManager.unlock_achievement("laser_survivor")
	elif eid == &"vortex_leech" and SaveManager.get_enemy_kill_count(&"vortex_leech") >= 15:
		SaveManager.unlock_achievement("vortex_breaker")
	elif eid == &"elite_penguin" and SaveManager.get_enemy_kill_count(&"elite_penguin") >= 3:
		SaveManager.unlock_achievement("elite_penguin_hunter")

func _world_to_diamond_cell(pos: Vector2) -> Vector2i:
	var u: int = int(floorf((pos.x + pos.y) / DIAMOND_STEP_PX))
	var v: int = int(floorf((pos.x - pos.y) / DIAMOND_STEP_PX))
	return Vector2i(u, v)

func _diamond_cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var u0: float = float(cell.x) * DIAMOND_STEP_PX
	var u1: float = u0 + DIAMOND_STEP_PX
	var v0: float = float(cell.y) * DIAMOND_STEP_PX
	var v1: float = v0 + DIAMOND_STEP_PX
	return PackedVector2Array([
		Vector2((u0 + v0) * 0.5, (u0 - v0) * 0.5),
		Vector2((u1 + v0) * 0.5, (u1 - v0) * 0.5),
		Vector2((u1 + v1) * 0.5, (u1 - v1) * 0.5),
		Vector2((u0 + v1) * 0.5, (u0 - v1) * 0.5),
	])

func _get_pattern_label() -> String:
	match _fire_pattern:
		FirePattern.SPREAD_3:
			return "三向扇形"
		FirePattern.RING_8:
			return "八向环形"
		FirePattern.PAUSED:
			return "停火"
	return "未知"

func _get_time_state_label() -> String:
	match TimeManager.get_active_state():
		TimeManager.TimeState.NORMAL:
			return "NORMAL"
		TimeManager.TimeState.SLOW_MO:
			return "SLOW_MO"
		TimeManager.TimeState.CUT_IN:
			return "CUT_IN"
		TimeManager.TimeState.PAUSE:
			return "PAUSE"
	return "UNKNOWN"

func _refresh_debug_overlay() -> void:
	var gs: GrazeSystem = player.graze_system
	var graze_count: int = int(_run_state.telemetry.get("graze_count", 0))
	var dash_count: int = int(_run_state.telemetry.get("dash_count", 0))
	var graze_rate: float = float(_run_state.telemetry.get("graze_success_rate", 0.0)) * 100.0
	var stationary_text: String = "衰减中 (50%%)" if gs.is_stationary_penalty_active() else "正常 (100%%)"
	var aim_text: String = "MANUAL" if player.is_manual_aim_active else "AUTO"
	var w01_text: String = "Lv.%d %s" % [weapon_controller.get_weapon_level(&"W01"), "ON" if weapon_controller.is_weapon_enabled(&"W01") else "OFF"]
	var w02_text: String = "Lv.%d %s" % [weapon_controller.get_weapon_level(&"W02"), "ON" if weapon_controller.is_weapon_enabled(&"W02") else "OFF"]
	var w03_text: String = "Lv.%d %s" % [weapon_controller.get_weapon_level(&"W03"), "ON" if weapon_controller.is_weapon_enabled(&"W03") else "OFF"] if weapon_controller.has_weapon(&"W03") else "未解锁"
	var w04_text: String = "Lv.%d %s" % [weapon_controller.get_weapon_level(&"W04"), "ON" if weapon_controller.is_weapon_enabled(&"W04") else "OFF"] if weapon_controller.has_weapon(&"W04") else "未解锁"
	var s01_text: String = "生效 %.1fs" % skill_controller.get_duration_remaining(&"S01") if skill_controller.is_skill_active(&"S01") else ("CD %.1fs" % skill_controller.get_cooldown_remaining(&"S01") if skill_controller.get_cooldown_remaining(&"S01") > 0.0 else "就绪")
	var s02_text: String = "生效 %.1fs" % skill_controller.get_duration_remaining(&"S02") if skill_controller.is_skill_active(&"S02") else ("CD %.1fs" % skill_controller.get_cooldown_remaining(&"S02") if skill_controller.get_cooldown_remaining(&"S02") > 0.0 else "就绪")
	var req_xp: int = LevelUpManager.get_required_xp(_run_state.level)
	var boss_ref: EnemyBase = wave_director.get_active_boss()
	var boss_phase: int = int(boss_ref.call(&"get_phase")) if (boss_ref != null and boss_ref.has_method(&"get_phase")) else 1
	var boss_text: String = "存活 P%d (%.0f/%.0f)" % [boss_phase, boss_ref.current_hp, boss_ref.max_hp] if boss_ref != null else ("已击破" if wave_director.is_boss_defeated() else "进度 %.0f%%" % (wave_director.get_stage_progress() * 100.0))

	debug_label.text = "\n".join([
		"[F3 详细调试浮层 | 2D HDR Glow]",
		"朝向: %s | flip_h=%s | 状态: %s | 速度: %.0f / %.0f px/s" % [player.get_facing_label(), str(player.body_flip_h), player.get_action_state_label(), player.move_velocity.length(), player.get_effective_move_speed()],
		"武器: [1]W01(%s) | [2]W02(%s) | [3]W03(%s) | [4]W04(%s)" % [w01_text, w02_text, w03_text, w04_text],
		"主动技: [Q]S01咖啡(%s) | [E]S02静音结界(%s) | 瞄准: %s" % [s01_text, s02_text, aim_text],
		"HP: %.0f / %.0f | 暴击率: %.0f%% | 磁吸半径: %.0fpx | 经验倍率: %.2fx" % [player.current_hp, player.max_hp, player.get_base_crit_chance() * 100.0, player.get_pickup_radius_px(), level_up_manager.xp_gain_multiplier],
		"等级: Lv.%d (%d / %d) | 累计经验: %d | 经验球: %d | 金币: %d" % [_run_state.level, _run_state.exp, req_xp, level_up_manager.total_xp_earned, level_up_manager.orbs_collected, _run_state.gold],
		"冲刺: %d/%d (CD %.2fs / %.2fs) | 奥义: %.1f/100 (按 R 释放) | 羁绊: %s" % [player.current_dash_charges, player.max_dash_charges, player.dash_cooldown_remaining, player.get_effective_dash_cooldown(), _run_state.ult_energy, synergy_manager.get_active_summary_text()],
		"擦弹: %d / %d (%.1f%%) | 全局CD: %.2fs | 最近: %s | 原地衰减: %s (%.0fpx)" % [graze_count, dash_count, graze_rate, gs.global_cooldown_remaining, _last_graze_note, stationary_text, gs.get_window_net_displacement_px()],
		"波次: %s (%s) | Boss: %s | 存活 %d / 击杀 %d (精英 %d)" % [wave_director.get_current_wave_title(), "ON" if wave_director.enabled else "OFF", boss_text, _count_live_enemies(), _kill_count, _elite_kill_count],
		"对象池活跃: 投射物 %d | 敌弹 %d | 经验球 %d | 跳字 %d | 残影 %d | 火花 %d" % [
			PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE),
			PoolManager.get_active_count(PoolManager.KEY_ENEMY_HAZARD),
			PoolManager.get_active_count(XPOrb.POOL_KEY),
			PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER),
			PoolManager.get_active_count(PoolManager.KEY_GHOST_TRAIL),
			PoolManager.get_active_count(PoolManager.KEY_HIT_SPARK),
		],
		"时间域: combat_scale=%.2f (倍速 %.1fx / %s) | Engine.time_scale=%.2f" % [TimeManager.combat_scale, TimeManager.get_speed_multiplier(), _get_time_state_label(), Engine.time_scale],
	])

func _on_floor_grid_draw() -> void:
	var bg_rect: Rect2 = Rect2(-ARENA_HALF_PX, -ARENA_HALF_PX, ARENA_SIZE_PX, ARENA_SIZE_PX)
	var is_stage2: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM
	var is_stage3: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY

	var base_tile: Color = Color.from_hsv(0.71, 0.22, 0.17, 1.0)
	var alt_tile: Color = Color.from_hsv(0.71, 0.20, 0.205, 0.85)
	var seam_dark: Color = Color.from_hsv(0.70, 0.28, 0.08, 0.96)
	var seam_accent: Color = Color.from_hsv(0.73, 0.24, 0.28, 0.52)
	var landmark_col: Color = Color(0.56, 0.24, 0.74, 0.24)
	if is_stage2:
		base_tile = Color.from_hsv(0.61, 0.44, 0.13, 1.0)
		alt_tile = Color.from_hsv(0.60, 0.42, 0.17, 0.88)
		seam_dark = Color(0.06, 0.22, 0.34, 0.94)
		seam_accent = Color(0.18, 0.78, 0.96, 0.56)
		landmark_col = Color(0.14, 0.72, 0.92, 0.24)
	elif is_stage3:
		# 三关《赛博春节不夜城》：暖调夜朱漆琉璃砖 + 鎏金微光接缝（喜庆年味浓郁且不抢敌弹视线）
		base_tile = Color.from_hsv(0.985, 0.48, 0.205, 1.0)
		alt_tile = Color.from_hsv(0.990, 0.44, 0.255, 0.90)
		seam_dark = Color(0.24, 0.06, 0.07, 0.95)
		seam_accent = Color(0.96, 0.76, 0.26, 0.56)
		landmark_col = Color(0.94, 0.54, 0.16, 0.28)

	floor_grid.draw_rect(bg_rect, base_tile, true)

	# 棋盘交错菱形砖面（一关暗紫赛博砖 / 二关深靛蓝电路板矩阵）
	var cell_span: int = int(ceilf((ARENA_HALF_PX * 2.0) / DIAMOND_STEP_PX))
	for u: int in range(-cell_span, cell_span + 1):
		for v: int in range(-cell_span, cell_span + 1):
			if ((u + v) & 1) != 0:
				continue
			var cx: float = float(u + v + 1) * DIAMOND_STEP_PX * 0.5
			var cy: float = float(u - v) * DIAMOND_STEP_PX * 0.5
			if absf(cx) > ARENA_HALF_PX + DIAMOND_STEP_PX or absf(cy) > ARENA_HALF_PX + DIAMOND_STEP_PX:
				continue
			floor_grid.draw_colored_polygon(_diamond_cell_polygon(Vector2i(u, v)), alt_tile)

	# 场地科技地标砖块
	for cell: Vector2i in [
		Vector2i(0, 0), Vector2i(2, -1), Vector2i(-3, 2), Vector2i(4, 3),
		Vector2i(-5, -2), Vector2i(1, 5), Vector2i(-2, -6), Vector2i(6, -4),
	]:
		floor_grid.draw_colored_polygon(_diamond_cell_polygon(cell), landmark_col)

	var max_k: float = ARENA_HALF_PX * 2.0
	var k_idx: int = int(ceilf(-max_k / DIAMOND_STEP_PX))
	var k_end: int = int(floorf(max_k / DIAMOND_STEP_PX))
	for i: int in range(k_idx, k_end + 1):
		var c: float = float(i) * DIAMOND_STEP_PX
		var is_major: bool = (i % 4) == 0
		var col: Color = seam_accent if is_major else seam_dark
		var width: float = 2.6 if is_major else 1.8

		var x1_a: float = maxf(-ARENA_HALF_PX, c - ARENA_HALF_PX)
		var x1_b: float = minf(ARENA_HALF_PX, c + ARENA_HALF_PX)
		if x1_b > x1_a:
			floor_grid.draw_line(Vector2(x1_a, c - x1_a), Vector2(x1_b, c - x1_b), col, width)

		var x2_a: float = maxf(-ARENA_HALF_PX, c - ARENA_HALF_PX)
		var x2_b: float = minf(ARENA_HALF_PX, c + ARENA_HALF_PX)
		if x2_b > x2_a:
			floor_grid.draw_line(Vector2(x2_a, x2_a - c), Vector2(x2_b, x2_b - c), col, width)

	var center_ring_col: Color = Color(0.46, 0.72, 1.0, 0.24)
	var border_col: Color = Color(0.68, 0.44, 1.24, 0.88)
	if is_stage2:
		center_ring_col = Color(0.28, 0.92, 1.0, 0.34)
		border_col = Color(0.24, 0.88, 1.32, 0.90)
	elif is_stage3:
		center_ring_col = Color(1.0, 0.80, 0.26, 0.36)
		border_col = Color(1.0, 0.68, 0.22, 0.92)
	floor_grid.draw_arc(Vector2.ZERO, 116.0, 0.0, TAU, 64, center_ring_col, 1.8, true)
	floor_grid.draw_rect(bg_rect, border_col, false, 6.0)

## 动态地板叠加层：绘制三张高帧率主题地图的主角踩踏发光菱形地砖特效与二关过热喷口。
func _on_floor_fx_overlay_draw() -> void:
	if floor_fx_overlay == null:
		return
	var is_stage2: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM
	var is_stage3: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	for k: Variant in _step_trail.keys():
		var c: Vector2i = k as Vector2i
		var intensity: float = clampf(float(_step_trail[c]), 0.0, 1.0)
		var glow_col: Color = Color(0.78, 0.34, 0.96, 0.44 * intensity)
		if is_stage2:
			glow_col = Color(0.20, 0.92, 1.0, 0.46 * intensity)
		elif is_stage3:
			glow_col = Color(1.0, 0.74, 0.22, 0.44 * intensity)
		floor_fx_overlay.draw_colored_polygon(_diamond_cell_polygon(c), glow_col)
	if is_stage2:
		for vent: _ThermalVent in _thermal_vents:
			_draw_thermal_vent(vent)
	elif is_stage3:
		_draw_new_year_plaza_aura_and_tethers()

## 返回当前地板踩踏残影活跃格子数（供自动化测试校验三关踩踏特效响应）。
func get_step_trail_count() -> int:
	return _step_trail.size()

func _on_test_turret_draw() -> void:
	var core_color: Color = Color(1.85, 0.14, 1.48, 1.0) if _boss_hazard_mode else Color(1.78, 0.20, 0.34, 1.0)
	test_turret.draw_circle(Vector2.ZERO, 29.0, Color(0.06, 0.08, 0.12, 1.0))
	test_turret.draw_circle(Vector2.ZERO, 24.0, Color(0.20, 0.24, 0.34, 1.0))
	var muzzle_dir: Vector2 = Vector2.from_angle(_turret_aim_angle)
	test_turret.draw_line(Vector2.ZERO, muzzle_dir * 35.0, Color(0.06, 0.08, 0.12, 1.0), 12.0)
	test_turret.draw_line(Vector2.ZERO, muzzle_dir * 32.0, core_color, 7.0)
	test_turret.draw_circle(Vector2.ZERO, 10.0, core_color)
	test_turret.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 32, Color(core_color.r, core_color.g, core_color.b, 0.55), 2.2, true)

## 按 RunConfig.selected_character 应用对应主角三向贴图、基础属性、被动效果与初始武器。
func _apply_character_loadout() -> void:
	var cid: RunConfig.CharacterId = RunConfig.selected_character
	var cfg: Dictionary = RunConfig.get_character_config(cid)

	player.set_character_sprites(
		PlaceholderArt.get_character_sprite(int(cid), 0),
		PlaceholderArt.get_character_sprite(int(cid), 1),
		PlaceholderArt.get_character_sprite(int(cid), 2)
	)
	if cid == RunConfig.CharacterId.JU_FUFU:
		player.set_character_action_sprites(PlaceholderArt.get_ju_fufu_dash_texture(), true)
	else:
		player.set_character_action_sprites(null, false)
	var base_hp: float = float(cfg.get("base_hp", 100.0))
	player.max_hp = base_hp
	player.current_hp = base_hp
	var base_spd: float = float(cfg.get("base_speed", 280.0))
	var spd_ratio: float = float(cfg.get("move_speed_ratio", 0.0))
	player.move_speed = base_spd * (1.0 + spd_ratio)

	var crit_flat: float = float(cfg.get("crit_chance_flat", 0.0))
	if crit_flat > 0.0:
		player.add_crit_chance_bonus(crit_flat)
	var pickup_ratio: float = float(cfg.get("pickup_radius_ratio", 0.0))
	if pickup_ratio > 0.0:
		player.add_pickup_radius_bonus(player.pickup_radius_px * pickup_ratio)

	var extra_proj: int = int(cfg.get("bonus_projectile_count", 0))
	if extra_proj > 0:
		weapon_controller.add_bonus_projectile_count(extra_proj)
	var proj_size_ratio: float = float(cfg.get("projectile_size_ratio", 0.0))
	if proj_size_ratio > 0.0:
		weapon_controller.add_projectile_size_bonus(proj_size_ratio)
	var range_ratio: float = float(cfg.get("range_ratio", 0.0))
	if range_ratio > 0.0:
		weapon_controller.add_range_multiplier_bonus(range_ratio)

	weapon_controller.clear_weapons()
	var start_list: Array = cfg.get("starting_weapons", []) as Array
	for item_var: Variant in start_list:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var wid: StringName = StringName(item.get("id", &"W01"))
		var target_lv: int = maxi(int(item.get("level", 1)), 1)
		var wdata: WeaponData = _resolve_weapon_data_by_id(wid)
		if wdata != null:
			for _lv_i: int in range(target_lv):
				weapon_controller.upgrade_or_add_weapon(wdata)

	var start_relics: Array = cfg.get("starting_relics", []) as Array
	for r_var: Variant in start_relics:
		var rid: StringName = StringName(r_var)
		if rid != &"" and level_up_manager != null:
			level_up_manager.grant_relic_by_id(rid)

func _sync_hud_character_identity() -> void:
	if combat_hud == null:
		return
	var cid: RunConfig.CharacterId = RunConfig.selected_character
	var cfg: Dictionary = RunConfig.get_character_config(cid)
	combat_hud.set_character_identity(
		PlaceholderArt.get_character_portrait(int(cid)),
		String(cfg.get("name", "林加班"))
	)

func _resolve_weapon_data_by_id(wid: StringName) -> WeaponData:
	match wid:
		WeaponController.WEAPON_ID_KATANA:
			return _WEAPON_W01
		WeaponController.WEAPON_ID_KEYCAP_SMG:
			return _WEAPON_W02
		WeaponController.WEAPON_ID_MUYU:
			return _WEAPON_W03
		WeaponController.WEAPON_ID_TRUCK:
			return _WEAPON_W04
	return _WEAPON_W01

func _init_stage_hazards() -> void:
	RunConfig.sanitize_selected_stage()
	StageInteractiveProp.reset_shared_anchor_state()
	_thermal_vents.clear()
	_lantern_tethers.clear()
	_last_ny_anchor_pos = Vector2(INF, INF)
	if stage_env_layer != null and is_instance_valid(stage_env_layer):
		stage_env_layer.reset_visuals()
	if floor_fx_overlay != null and is_instance_valid(floor_fx_overlay):
		floor_fx_overlay.z_index = -79
		floor_fx_overlay.queue_redraw()
	if viewport_frame_layer != null and is_instance_valid(viewport_frame_layer):
		viewport_frame_layer.refresh_stage()
	if props_container != null:
		for child: Node in props_container.get_children():
			if child is StageInteractiveProp:
				child.queue_free()

	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			# 二关专属：服务器过热喷口 + 2 组成对光纤传送门 + 2 座量子超频散热锚点
			var positions: Array[Vector2] = [
				Vector2(-420.0, -260.0),
				Vector2(420.0, -260.0),
				Vector2(0.0, 0.0),
				Vector2(-420.0, 320.0),
				Vector2(420.0, 320.0),
			]
			for i: int in range(positions.size()):
				var v: _ThermalVent = _ThermalVent.new()
				v.position = positions[i]
				v.radius = 88.0
				v.phase = _VentPhase.IDLE
				v.timer = 2.0 + float(i) * 1.15
				_thermal_vents.append(v)
			var p1a: StageInteractiveProp = _spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FIBER_PORTAL, Vector2(-620.0, -320.0), Color(0.24, 0.96, 1.0, 1.0))
			var p1b: StageInteractiveProp = _spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FIBER_PORTAL, Vector2(620.0, 320.0), Color(0.24, 0.96, 1.0, 1.0))
			if p1a != null and p1b != null:
				p1a.paired_portal = p1b
				p1b.paired_portal = p1a
			var p2a: StageInteractiveProp = _spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FIBER_PORTAL, Vector2(-620.0, 320.0), Color(0.84, 0.36, 1.0, 1.0))
			var p2b: StageInteractiveProp = _spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FIBER_PORTAL, Vector2(620.0, -320.0), Color(0.84, 0.36, 1.0, 1.0))
			if p2a != null and p2b != null:
				p2a.paired_portal = p2b
				p2b.paired_portal = p2a
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.OVERCLOCK_TOWER_ANCHOR, Vector2(-470.0, 0.0), Color(0.24, 0.96, 1.0, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.OVERCLOCK_TOWER_ANCHOR, Vector2(470.0, 0.0), Color(0.24, 0.96, 1.0, 1.0))
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			# 三关《赛博春节不夜城》6 大定制高清立绘特色建筑/锚点（环绕中央迎春广场六方落位）
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FIRECRACKER_SHRINE, Vector2(-470.0, -240.0), Color(1.0, 0.28, 0.20, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.FORTUNE_PAGODA, Vector2(470.0, -240.0), Color(1.0, 0.84, 0.24, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.DUMPLING_STALL, Vector2(-470.0, 260.0), Color(0.36, 0.98, 0.62, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.LION_DRUM_STAGE, Vector2(470.0, 260.0), Color(1.0, 0.56, 0.20, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.DRAGON_PARADE_ANCHOR, Vector2(0.0, -455.0), Color(1.0, 0.78, 0.22, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.WISH_LANTERN_ANCHOR, Vector2(0.0, 455.0), Color(1.0, 0.72, 0.24, 1.0))
		_:
			# 一关专属互动机关：4 台过载咖啡机 + 2 座弹跳踏板 + 2 座 996 打卡考勤锚点
			for pos: Vector2 in [
				Vector2(-460.0, -340.0),
				Vector2(460.0, -340.0),
				Vector2(-460.0, 340.0),
				Vector2(460.0, 340.0),
			]:
				_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.COFFEE_BOMB, pos, Color(1.0, 0.62, 0.20, 1.0))
			for pad_pos: Vector2 in [
				Vector2(-520.0, 0.0),
				Vector2(520.0, 0.0),
			]:
				_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.BOUNCE_PAD, pad_pos, Color(1.0, 0.84, 0.24, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.PUNCH_CLOCK_ANCHOR, Vector2(0.0, -420.0), Color(1.0, 0.34, 0.82, 1.0))
			_spawn_stage_interactive_prop(StageInteractiveProp.PropKind.PUNCH_CLOCK_ANCHOR, Vector2(0.0, 420.0), Color(1.0, 0.34, 0.82, 1.0))

func _spawn_stage_interactive_prop(kind: StageInteractiveProp.PropKind, world_pos: Vector2, accent: Color) -> StageInteractiveProp:
	if props_container == null:
		return null
	var prop: StageInteractiveProp = StageInteractiveProp.new()
	prop.position = world_pos
	prop.setup(kind, player, enemies_container, accent)
	prop.bind_arena_services(_run_state, level_up_manager, weapon_controller, hazards_container)
	prop.prop_triggered.connect(_on_stage_prop_triggered)
	props_container.add_child(prop)
	return prop

## 返回当前场地中所有专属战术互动机关（供自动化测试断言）。
func get_stage_interactive_props() -> Array[StageInteractiveProp]:
	var list: Array[StageInteractiveProp] = []
	if props_container == null:
		return list
	for child: Node in props_container.get_children():
		if child is StageInteractiveProp and not child.is_queued_for_deletion():
			list.append(child as StageInteractiveProp)
	return list

func _on_stage_prop_triggered(prop: StageInteractiveProp, summary: String) -> void:
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY and prop != null and prop.is_new_year_building():
		var cur_pos: Vector2 = prop.global_position
		if not is_inf(_last_ny_anchor_pos.x) and _last_ny_anchor_pos.distance_to(cur_pos) > 40.0:
			var tether: _LanternTether = _LanternTether.new()
			tether.a = _last_ny_anchor_pos
			tether.b = cur_pos
			tether.remaining = 10.0
			tether.zap_tick = 0.0
			_lantern_tethers.append(tether)
			if _lantern_tethers.size() > 3:
				_lantern_tethers.remove_at(0)
			if floor_fx_overlay != null:
				floor_fx_overlay.queue_redraw()
			if combat_hud != null:
				combat_hud.show_banner("🏮 彩灯庙会连线激活！拉怪穿过红金彩灯弧线持续灼烧敌群（10s）！", Color(1.0, 0.84, 0.28, 1.0), 2.4)
		_last_ny_anchor_pos = cur_pos
	if combat_hud != null and not summary.is_empty():
		combat_hud.show_banner(summary, Color(1.0, 0.86, 0.28, 1.0), 2.2)

## 返回第三关当前激活的红金彩灯庙会连线数量（供单元测试验证）。
func get_active_lantern_tether_count() -> int:
	return _lantern_tethers.size()

func _update_new_year_map_mechanics(dt: float) -> void:
	if RunConfig.selected_stage != RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		return
	_ny_tether_phase += dt * 4.2
	var need_redraw: bool = false

	# 1. 中央八角「福」字广场：守岁聚福核心（圈内战斗每秒额外充能 +1.8 奥义）
	if player != null and not player.is_dead and player.position.length() <= 245.0:
		if _run_state != null:
			_run_state.ult_energy = minf(_run_state.ult_energy + 1.8 * dt, 100.0)
		need_redraw = true

	# 2. 彩灯庙会连线持续灼烧穿过灯线的敌人
	if not _lantern_tethers.is_empty():
		need_redraw = true
		var remain: Array[_LanternTether] = []
		for t: _LanternTether in _lantern_tethers:
			t.remaining -= dt
			if t.remaining <= 0.0:
				continue
			t.zap_tick -= dt
			if t.zap_tick <= 0.0:
				t.zap_tick = 0.35
				_zap_enemies_on_tether(t)
			remain.append(t)
		_lantern_tethers = remain

	if need_redraw and floor_fx_overlay != null:
		floor_fx_overlay.queue_redraw()

func _zap_enemies_on_tether(t: _LanternTether) -> void:
	if enemies_container == null or not is_instance_valid(enemies_container):
		return
	var ab: Vector2 = t.b - t.a
	var ab_len_sq: float = maxf(ab.length_squared(), 1.0)
	for child: Node in enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
			var proj: float = clampf((e.global_position - t.a).dot(ab) / ab_len_sq, 0.0, 1.0)
			var closest: Vector2 = t.a + ab * proj
			if e.global_position.distance_to(closest) <= 34.0 + e.get_hit_radius_px():
				var ctx: AttackContext = DamagePipeline.create_environmental_context(&"stage3_lantern_tether", 55.0)
				DamagePipeline.process_damage(ctx, e, 1.0, 1.0)
				if is_inside_tree():
					VFXManager.spawn_hit_spark(e.global_position, Color(2.45, 1.68, 0.26, 1.0), 0.85)

func _draw_new_year_plaza_aura_and_tethers() -> void:
	if floor_fx_overlay == null:
		return
	# 中央福字广场聚福共鸣光环（主角在广场内时点亮金色聚福流光）
	if player != null and not player.is_dead and player.position.length() <= 245.0:
		var pulse: float = 0.5 + 0.5 * sin(_ny_tether_phase)
		floor_fx_overlay.draw_arc(Vector2.ZERO, 245.0, 0.0, TAU, 56, Color(2.35, 1.84, 0.28, 0.44 + 0.22 * pulse), 3.6, true)

	# 红金赛博彩灯连线（悬挂摇曳小灯笼 + 炽金连结电弧）
	for t: _LanternTether in _lantern_tethers:
		var u: float = clampf(t.remaining / 10.0, 0.15, 1.0)
		floor_fx_overlay.draw_line(t.a, t.b, Color(2.35, 0.28, 0.20, 0.42 * u), 12.0, true)
		floor_fx_overlay.draw_line(t.a, t.b, Color(2.45, 1.92, 0.32, 0.92 * u), 3.4, true)
		var lantern_cnt: int = 6
		for li: int in range(1, lantern_cnt):
			var frac: float = float(li) / float(lantern_cnt)
			var sway: float = sin(_ny_tether_phase * 1.3 + float(li) * 1.1) * 6.0
			var lp: Vector2 = t.a.lerp(t.b, frac) + Vector2(0.0, sway)
			floor_fx_overlay.draw_circle(lp, 11.0, Color(1.0, 0.44, 0.16, 0.28 * u))
			floor_fx_overlay.draw_circle(lp, 6.2, Color(0.96, 0.14, 0.16, 0.96 * u))
			floor_fx_overlay.draw_arc(lp, 6.2, 0.0, TAU, 12, Color(1.0, 0.86, 0.28, 0.92 * u), 1.5, true)

func _on_fever_started(duration_sec: float) -> void:
	if combat_hud != null:
		combat_hud.show_banner("🔥 FEVER TIME! %.0f秒 武器CD-25%% · 移速+15%% · 金币×2！" % duration_sec, Color(1.0, 0.88, 0.24, 1.0), 2.6)

func _on_gamble_altar_interact() -> void:
	if gamble_altar_screen != null and not gamble_altar_screen.is_open():
		gamble_altar_screen.open_altar()

func _on_gamble_pact_chosen(_pact_id: StringName, summary: String) -> void:
	if combat_hud != null:
		combat_hud.show_banner(summary, Color(1.0, 0.34, 0.52, 1.0), 2.8)
		combat_hud.refresh_build_icons()
		combat_hud.refresh_status()

func _update_thermal_vents(dt: float) -> void:
	if _thermal_vents.is_empty():
		return
	var need_redraw: bool = false
	for vent: _ThermalVent in _thermal_vents:
		if vent.boost_cooldown > 0.0:
			vent.boost_cooldown = maxf(vent.boost_cooldown - dt, 0.0)
		vent.timer -= dt
		match vent.phase:
			_VentPhase.IDLE:
				if vent.timer <= 0.0:
					vent.phase = _VentPhase.TELEGRAPH
					vent.timer = 1.20
					need_redraw = true
			_VentPhase.TELEGRAPH:
				need_redraw = true
				if vent.timer <= 0.0:
					vent.phase = _VentPhase.ERUPTING
					vent.timer = 1.80
					vent.burn_tick = 0.0
			_VentPhase.ERUPTING:
				need_redraw = true
				vent.burn_tick -= dt
				if vent.burn_tick <= 0.0:
					vent.burn_tick = 0.35
					_apply_vent_burn_to_enemies(vent)
				if player != null and not player.is_dead and player.is_dashing() and vent.boost_cooldown <= 0.0:
					if player.global_position.distance_to(vent.position) <= vent.radius + 18.0:
						vent.boost_cooldown = 2.5
						player.apply_vent_speed_boost(1.25, 2.5)
						if combat_hud != null:
							combat_hud.show_banner("🔥 穿过过热喷口！获得 2.5s 移速 +25% 气流加速！", Color(0.28, 0.96, 1.0, 1.0))
				if vent.timer <= 0.0:
					vent.phase = _VentPhase.IDLE
					vent.timer = 5.50
	if need_redraw and floor_fx_overlay != null:
		floor_fx_overlay.queue_redraw()

func _apply_vent_burn_to_enemies(vent: _ThermalVent) -> void:
	if enemies_container == null:
		return
	for child: Node in enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
			if e.global_position.distance_to(vent.position) <= vent.radius + e.get_hit_radius_px():
				var ctx: AttackContext = DamagePipeline.create_primary_context(
					&"stage2_thermal_vent",
					18.0,
					0.0,
					DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
					false
				)
				DamagePipeline.process_damage(ctx, e, 1.0, 1.0)

func _draw_thermal_vent(vent: _ThermalVent) -> void:
	if floor_fx_overlay == null:
		return
	var p: Vector2 = vent.position
	var r: float = vent.radius
	floor_fx_overlay.draw_circle(p, r, Color(0.05, 0.12, 0.22, 0.72))
	floor_fx_overlay.draw_arc(p, r, 0.0, TAU, 32, Color(0.20, 0.68, 0.86, 0.55), 2.5, true)
	floor_fx_overlay.draw_rect(Rect2(p - Vector2(22.0, 22.0), Vector2(44.0, 44.0)), Color(0.10, 0.22, 0.34, 0.90), true)
	if vent.phase == _VentPhase.TELEGRAPH:
		var prog: float = clampf(1.0 - (vent.timer / 1.20), 0.0, 1.0)
		floor_fx_overlay.draw_circle(p, r * prog, Color(1.0, 0.48, 0.16, 0.20 + 0.18 * prog))
		floor_fx_overlay.draw_arc(p, r, 0.0, TAU, 32, Color(1.0, 0.56, 0.18, 0.92), 3.4, true)
	elif vent.phase == _VentPhase.ERUPTING:
		floor_fx_overlay.draw_circle(p, r, Color(0.24, 0.94, 1.0, 0.28))
		floor_fx_overlay.draw_circle(p, r * 0.62, Color(1.0, 0.54, 0.20, 0.36))
		floor_fx_overlay.draw_arc(p, r, 0.0, TAU, 32, Color(0.45, 2.05, 2.40, 0.95), 4.2, true)

func _resolve_enemy_codex_id(enemy: Node2D) -> StringName:
	if enemy is EnemyBossNian:
		return &"boss_nian"
	if enemy is EnemyBossNailong:
		return &"boss_nailong"
	if enemy is EnemyBossAICore:
		return &"boss_ai_core"
	if enemy is EnemyBossDDL:
		return &"boss_ddl"
	if enemy is EnemyElitePenguin:
		return &"elite_penguin"
	if enemy is EnemyEliteKPI:
		return &"elite_kpi"
	if enemy is EnemyVortexLeech:
		return &"vortex_leech"
	if enemy is EnemyLaserDrone:
		return &"laser_drone"
	if enemy is EnemyPptSpinner:
		return &"ppt_spinner"
	if enemy is EnemyPopupBomber:
		return &"popup_bomber"
	if enemy is EnemyDanmakuTurret:
		return &"danmaku_turret"
	if enemy is EnemyKeyboardWarrior:
		return &"keyboard_warrior"
	if enemy is EnemySlime:
		return &"slime"
	if enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		if eb.enemy_data != null and eb.enemy_data.id != &"":
			return eb.enemy_data.id
	return &"slime"

## 进局或重开时自动将 SaveManager 局外职场天赋加成应用至主角、武器与经验/金币倍率。
func _apply_meta_bonuses() -> void:
	var bonuses: Dictionary = SaveManager.get_player_stat_bonuses()
	var hp_flat: float = float(bonuses.get("max_hp_flat", 0.0))
	if hp_flat > 0.0:
		player.add_max_hp(hp_flat, hp_flat)
	var speed_ratio: float = float(bonuses.get("move_speed_ratio", 0.0))
	if speed_ratio > 0.0:
		player.add_move_speed_delta(player.move_speed * speed_ratio)
	var dmg_ratio: float = float(bonuses.get("damage_ratio", 0.0))
	if dmg_ratio > 0.0:
		weapon_controller.add_damage_multiplier_bonus(dmg_ratio)
	var crit_flat: float = float(bonuses.get("crit_chance_flat", 0.0))
	if crit_flat > 0.0:
		player.add_crit_chance_bonus(crit_flat)
	var pickup_ratio: float = float(bonuses.get("pickup_radius_ratio", 0.0))
	if pickup_ratio > 0.0:
		player.add_pickup_radius_bonus(player.pickup_radius_px * pickup_ratio)
	var xp_ratio: float = float(bonuses.get("xp_gain_ratio", 0.0))
	if xp_ratio > 0.0:
		level_up_manager.xp_gain_multiplier += xp_ratio
	var gold_ratio: float = float(bonuses.get("gold_gain_ratio", 0.0))
	if gold_ratio > 0.0:
		level_up_manager.gold_gain_multiplier += gold_ratio

## 若玩家在出击前通过 Gemini 契约工坊装备了单局契约，将其数值修正应用到主角、武器与金币倍率。
func _apply_gemini_contract() -> void:
	if not RunConfig.has_gemini_contract():
		return
	var c: Dictionary = GeminiDirector.sanitize_and_clamp_contract(
		RunConfig.active_gemini_contract,
		String(RunConfig.active_gemini_contract.get("source_prompt", ""))
	)
	var hp_d: float = float(c.get("max_hp_delta", 0.0))
	if not is_zero_approx(hp_d):
		player.add_max_hp(hp_d, maxf(hp_d, 0.0))
	var spd_m: float = float(c.get("move_speed_mult", 1.0))
	if not is_equal_approx(spd_m, 1.0):
		player.add_move_speed_delta(player.move_speed * (spd_m - 1.0))
	var dmg_m: float = float(c.get("damage_mult", 1.0))
	if not is_equal_approx(dmg_m, 1.0):
		weapon_controller.add_damage_multiplier_bonus(dmg_m - 1.0)
	var cd_m: float = float(c.get("cooldown_mult", 1.0))
	if not is_equal_approx(cd_m, 1.0):
		weapon_controller.bonus_cooldown_multiplier = clampf(weapon_controller.bonus_cooldown_multiplier * cd_m, 0.35, 1.8)
	var crit_b: float = float(c.get("crit_bonus", 0.0))
	if not is_zero_approx(crit_b):
		player.add_crit_chance_bonus(crit_b)
	var pick_b: float = float(c.get("pickup_radius_bonus", 0.0))
	if not is_zero_approx(pick_b):
		player.add_pickup_radius_bonus(pick_b)
	var gold_m: float = float(c.get("gold_mult", 1.0))
	if not is_equal_approx(gold_m, 1.0):
		level_up_manager.gold_gain_multiplier = maxf(level_up_manager.gold_gain_multiplier * gold_m, 0.1)

## 返回当前契约附带的 Boss 登场专属放话台词（供测试断言）。
func get_active_contract_boss_taunt() -> String:
	if not RunConfig.has_gemini_contract():
		return ""
	return String(RunConfig.active_gemini_contract.get("boss_taunt_line", ""))

func _go_to_main_menu() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1
	AudioManager.set_boss_bgm_mode(false)
	AudioManager.play_default_bgm()
	TimeManager.reset()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")

func _on_wave_changed(_wave_index: int, wave_title: String) -> void:
	if combat_hud != null:
		combat_hud.show_banner("▶ 波次推进：%s" % wave_title, Color(0.32, 0.94, 1.0, 1.0))

func _on_elite_spawned(enemy: EnemyBase, _elapsed_sec: float) -> void:
	if combat_hud != null:
		if enemy is EnemyElitePenguin:
			combat_hud.show_banner("🐧 精英登场：高雅企鹅 · 视察官正优雅巡场！", Color(0.86, 0.44, 1.0, 1.0))
		else:
			combat_hud.show_banner("⚠ 精英登场：KPI 监工正在巡场！", Color(1.0, 0.30, 0.44, 1.0))

func _on_boss_warning_started(boss_name: String) -> void:
	if wave_director != null and wave_director.is_boss_rush_mode():
		var spec: Dictionary = RunConfig.get_boss_rush_round_spec(maxi(wave_director.get_boss_rush_round(), 1))
		_switch_boss_rush_arena_theme(spec.get("stage_id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId)
		_clear_boss_rush_intermission_market()
	AudioManager.play_sfx(&"sfx_ult_cutin", 0.04, 0.0, 0.05)
	AudioManager.set_boss_bgm_mode(true)
	VFXManager.add_camera_trauma(0.35)
	_play_boss_warning_banner(boss_name)
	if combat_hud != null:
		combat_hud.show_banner("🚨 终局警报：【%s】即将降临！" % boss_name, Color(1.0, 0.22, 0.48, 1.0))

func _on_boss_spawned(boss: EnemyBase) -> void:
	AudioManager.play_sfx(&"sfx_ult_cutin", 0.04, 0.0, 0.05)
	AudioManager.set_boss_bgm_mode(true)
	VFXManager.add_camera_trauma(0.45)
	var bname: String = String(boss.call(&"get_boss_display_name")) if (boss != null and boss.has_method(&"get_boss_display_name")) else EnemyBossDDL.BOSS_DISPLAY_NAME
	if boss_warning_overlay != null and not boss_warning_overlay.is_playing():
		_play_boss_warning_banner(bname)
	if combat_hud != null:
		combat_hud.set_active_boss(boss)
		var custom_taunt: String = get_active_contract_boss_taunt()
		if not custom_taunt.is_empty():
			combat_hud.show_banner("👑 %s 降临！「%s」" % [bname, custom_taunt], Color(1.0, 0.24, 0.62, 1.0))
		else:
			combat_hud.show_banner("👑 终局 Boss 降临：%s！" % bname, Color(1.0, 0.24, 0.62, 1.0))
	if boss != null and is_instance_valid(boss):
		if boss.has_signal(&"phase_changed") and not boss.is_connected(&"phase_changed", _on_boss_phase_changed):
			boss.connect(&"phase_changed", _on_boss_phase_changed)
		if boss.has_signal(&"boss_telegraph") and not boss.is_connected(&"boss_telegraph", _on_boss_telegraph):
			boss.connect(&"boss_telegraph", _on_boss_telegraph)

func _play_boss_warning_banner(boss_name: String) -> void:
	if boss_warning_overlay == null:
		return
	var boss_tex: Texture2D = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
	if boss_name.contains("年兽"):
		boss_tex = PlaceholderArtEnemiesExt.get_boss_nian_texture()
	elif boss_name.contains("奶龙"):
		boss_tex = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
	elif boss_name.contains("AI") or boss_name.contains("降本"):
		boss_tex = PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
	elif boss_name.contains("DDL") or boss_name.contains("甲方"):
		boss_tex = PlaceholderArtEnemiesExt.get_boss_ddl_texture()
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		boss_tex = PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		boss_tex = PlaceholderArtEnemiesExt.get_boss_nian_texture()
	boss_warning_overlay.play_warning(boss_name, boss_tex, BossWarningOverlay.DEFAULT_WARNING_DURATION_SEC)

func _on_boss_phase_changed(new_phase: int) -> void:
	if new_phase >= 2:
		AudioManager.play_sfx(&"sfx_ult_cutin", 0.04, 0.0, 0.05)
		VFXManager.add_camera_trauma(0.55)
		if combat_hud != null:
			combat_hud.show_banner("🔥 Boss 进入 P2 过载狂暴态！全技能强化！", Color(1.0, 0.20, 0.88, 1.0))

func _on_boss_telegraph(label: String) -> void:
	if combat_hud != null:
		combat_hud.show_banner("⚠ " + label, Color(1.0, 0.42, 0.36, 1.0))

func _on_boss_defeated(boss: EnemyBase) -> void:
	var boss_gold: int = maxi(int(roundf(50.0 * maxf(level_up_manager.gold_gain_multiplier, 0.1))), 50)
	_run_state.gold += boss_gold
	if boss is EnemyBossDDL:
		SaveManager.unlock_achievement("boss_ddl_slayer")
	elif boss is EnemyBossAICore:
		SaveManager.unlock_achievement("boss_ai_slayer")
	elif boss is EnemyBossNailong:
		SaveManager.unlock_achievement("boss_nailong_slayer")
	elif boss is EnemyBossNian:
		SaveManager.unlock_achievement("boss_nian_slayer")
	if RunConfig.get_heat_level() >= 2:
		SaveManager.unlock_achievement("heat_challenger")
	AudioManager.set_boss_bgm_mode(false)
	AudioManager.play_stage_bgm(int(RunConfig.selected_stage))
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.0, 0.05)
	VFXManager.add_camera_trauma(0.72)
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	_boss_kill_burst_pos = boss.global_position if (boss != null and is_instance_valid(boss)) else player.global_position
	VFXManager.spawn_hit_spark(_boss_kill_burst_pos, Color(2.2, 1.5, 0.35, 1.0), 1.8)
	VFXManager.spawn_aura_pulse(_boss_kill_burst_pos, 220.0, Color(1.0, 0.86, 0.24, 0.98), Color(1.0, 0.22, 0.62, 0.96), 0.46)
	if boss_warning_overlay != null:
		boss_warning_overlay.play_kill_flash(BossWarningOverlay.KILL_FLASH_DURATION_SEC)
	if combat_hud != null:
		combat_hud.set_active_boss(null)
		if not (wave_director.is_boss_rush_mode() and not wave_director.is_boss_defeated()):
			combat_hud.show_banner("🏆 终局 Boss 已击破！准点下班！", Color(0.32, 1.0, 0.66, 1.0))

## 若当前选择为《年终述职 · Boss Rush（三王车轮战）》，初始化主场写字楼、起手武器 Lv.3、50% 奥义、120 启动金币与精简 5 连抽构筑。
func _start_boss_rush_if_selected() -> void:
	if not RunConfig.is_boss_rush_mode():
		if arena_event_director != null:
			arena_event_director.enabled = true
		return
	if arena_event_director != null:
		arena_event_director.enabled = false
	if not _boss_rush_stage_saved:
		_saved_stage_before_boss_rush = RunConfig.selected_stage
		_boss_rush_stage_saved = true
	_boss_rush_hits_taken = 0
	_switch_boss_rush_arena_theme(RunConfig.StageId.STAGE1_CYBER_OFFICE)

	# 合理化起手体验：初始武器直接预升至 Lv.3 + 50% 奥义起手 + 精简 5 连精选抽，告别无聊重复点 8 次 Lv.1
	for entry: Dictionary in _run_state.weapons:
		var wdata: WeaponData = entry.get("data", null) as WeaponData
		if wdata == null:
			continue
		while weapon_controller.get_weapon_level(wdata.id) < RunConfig.BOSS_RUSH_START_WEAPON_LEVEL:
			var prev_lv: int = weapon_controller.get_weapon_level(wdata.id)
			weapon_controller.upgrade_or_add_weapon(wdata)
			if weapon_controller.get_weapon_level(wdata.id) <= prev_lv:
				break
	if ultimate_controller != null:
		ultimate_controller.add_energy(50.0)
	_run_state.gold += RunConfig.BOSS_RUSH_START_GOLD
	wave_director.start_boss_rush()
	level_up_manager.queue_bonus_drafts(RunConfig.BOSS_RUSH_START_DRAFTS)
	if combat_hud != null:
		combat_hud.refresh_build_icons()
		combat_hud.show_banner(
			"👑 年终述职开启！初始武器 Lv.%d + %d 连抽构筑，90s 内速杀三王赢 SSS 年终奖！" % [
				RunConfig.BOSS_RUSH_START_WEAPON_LEVEL,
				RunConfig.BOSS_RUSH_START_DRAFTS,
			],
			Color(1.0, 0.86, 0.26, 1.0),
			3.4
		)
		combat_hud.refresh_status()

## Boss Rush 每轮动态切换对应 Boss 的主场地图视觉、场地互动机关与 BGM（R1 写字楼 → R2 机房 → R3 热带雨林）。
func _switch_boss_rush_arena_theme(stage_id: RunConfig.StageId) -> void:
	if RunConfig.selected_stage == stage_id and not _step_trail.is_empty():
		return
	RunConfig.selected_stage = stage_id
	_step_trail.clear()
	_init_stage_hazards()
	if floor_grid != null:
		floor_grid.queue_redraw()
	if floor_fx_overlay != null:
		floor_fx_overlay.queue_redraw()
	AudioManager.play_stage_bgm(int(stage_id))

func _on_boss_rush_round_started(round_index: int, total_rounds: int, boss_name: String) -> void:
	var spec: Dictionary = RunConfig.get_boss_rush_round_spec(round_index)
	_switch_boss_rush_arena_theme(spec.get("stage_id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId)
	_clear_boss_rush_intermission_market()
	var audit_name: String = String(spec.get("audit_name", ""))
	if combat_hud != null:
		combat_hud.show_banner(
			"👑 R%d/%d【%s】· %s 登场！（90s 内速杀送黑市免单券）" % [round_index, total_rounds, audit_name, boss_name],
			Color(1.0, 0.30, 0.56, 1.0),
			3.2
		)

func _on_boss_rush_reinforcement_spawned(_round_index: int, label: String) -> void:
	AudioManager.play_sfx(&"sfx_ult_cutin", 0.04, -1.0, 0.05)
	VFXManager.add_camera_trauma(0.40)
	if combat_hud != null:
		combat_hud.show_banner("⚠ " + label, Color(1.0, 0.28, 0.72, 1.0), 3.0)

func _on_boss_rush_enrage_triggered(_round_index: int, boss_name: String) -> void:
	AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 0.5, 0.05)
	VFXManager.add_camera_trauma(0.50)
	VFXManager.trigger_screen_flash(0.24, 0.12, Color(1.0, 0.14, 0.24, 1.0))
	if combat_hud != null:
		combat_hud.show_banner("🔥 考核超时！%s 进入全面红温狂暴（移速/弹速/频率全面暴涨）！" % boss_name, Color(1.0, 0.18, 0.28, 1.0), 3.4)

func _on_boss_rush_intermission_started(completed_round: int, total_rounds: int, duration_sec: float) -> void:
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	player.heal(player.max_hp * 0.40)
	var reward_gold: int = RunConfig.BOSS_RUSH_INTERMISSION_GOLD
	var speed_kill: bool = wave_director.was_last_boss_rush_round_speed_kill()
	if speed_kill:
		reward_gold += RunConfig.BOSS_RUSH_SPEED_KILL_BONUS_GOLD
		_run_state.black_market_free_vouchers += 1
	_run_state.gold += reward_gold
	var limit: float = ARENA_HALF_PX - 150.0
	var chest_pos: Vector2 = player.global_position + Vector2(125.0, 0.0)
	chest_pos.x = clampf(chest_pos.x, -limit, limit)
	chest_pos.y = clampf(chest_pos.y, -limit, limit)
	spawn_cyber_chest(chest_pos)

	var market_pos: Vector2 = player.global_position + Vector2(-135.0, 0.0)
	market_pos.x = clampf(market_pos.x, -limit, limit)
	market_pos.y = clampf(market_pos.y, -limit, limit)
	_spawn_boss_rush_intermission_market(market_pos)

	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0
		level_up_manager.spawn_xp_orb(player.global_position, 14, Vector2.from_angle(ang) * 140.0)
	if combat_hud != null:
		var speed_tag: String = "⚡ 速杀嘉奖：额外 +%d 金 + 黑市免单券×1！" % RunConfig.BOSS_RUSH_SPEED_KILL_BONUS_GOLD if speed_kill else ""
		combat_hud.show_banner(
			"🏆 R%d/%d 通关！%s 开宝箱 & 逛中场黑市（%.0fs，按 K 提前开战）" % [
				completed_round,
				total_rounds,
				speed_tag,
				duration_sec,
			],
			Color(0.32, 1.0, 0.68, 1.0),
			4.0
		)
		combat_hud.refresh_status()

## 返回当前 Boss Rush 中场黑市补给站节点（供单元测试验证）。
func get_boss_rush_intermission_market_node() -> Node2D:
	if _boss_rush_market_node != null and is_instance_valid(_boss_rush_market_node):
		return _boss_rush_market_node
	return null

func _spawn_boss_rush_intermission_market(world_pos: Vector2) -> void:
	_clear_boss_rush_intermission_market()
	var node: Node2D = Node2D.new()
	node.name = "BossRushIntermissionMarket"
	node.position = world_pos
	node.z_index = 46
	node.draw.connect(_on_boss_rush_market_draw.bind(node))
	if props_container != null:
		props_container.add_child(node)
	else:
		add_child(node)
	_boss_rush_market_node = node
	_boss_rush_market_phase = 0.0
	node.queue_redraw()

func _clear_boss_rush_intermission_market() -> void:
	if _boss_rush_market_node != null and is_instance_valid(_boss_rush_market_node):
		_boss_rush_market_node.queue_free()
	_boss_rush_market_node = null

func _update_boss_rush_intermission_market(dt: float) -> void:
	if _boss_rush_market_node == null or not is_instance_valid(_boss_rush_market_node):
		return
	_boss_rush_market_phase += dt * 4.5
	_boss_rush_market_node.queue_redraw()
	if player != null and not player.is_dead and not black_market_screen.is_open() and not chest_open_screen.is_open():
		if player.global_position.distance_squared_to(_boss_rush_market_node.global_position) <= 86.0 * 86.0:
			_clear_boss_rush_intermission_market()
			_on_black_market_interact()

func _on_boss_rush_market_draw(node: Node2D) -> void:
	var pulse: float = 0.55 + 0.45 * sin(_boss_rush_market_phase)
	var bob: float = sin(_boss_rush_market_phase * 0.9) * 3.0
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-24.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(42.0, -180.0),
		Vector2(-42.0, -180.0),
	])
	node.draw_colored_polygon(beam, Color(0.80, 0.30, 1.0, 0.22 + 0.10 * pulse))
	node.draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.46))
	node.draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 36, Color(0.88, 0.38, 1.0, 0.92), 3.2, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	node.draw_rect(Rect2(-26.0, -48.0 + bob, 52.0, 68.0), Color(0.04, 0.02, 0.08, 1.0), true)
	node.draw_rect(Rect2(-23.0, -45.0 + bob, 46.0, 62.0), Color(0.26, 0.10, 0.44, 1.0), true)
	node.draw_rect(Rect2(-21.0, -43.0 + bob, 42.0, 10.0), Color(1.0, 0.84, 0.24, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-12.0, -2.0 + bob), "$", HORIZONTAL_ALIGNMENT_CENTER, 24.0, 28, CyberUITheme.GOLD_NEON)
	var has_voucher: bool = _run_state != null and _run_state.black_market_free_vouchers > 0
	var tag: String = "🕶 中场黑市(免单券!)" if has_voucher else "🕶 中场黑市补给"
	node.draw_string(font, Vector2(-72.0, -56.0 + bob), tag, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 14, Color(1.0, 0.90, 0.42, 1.0) if has_voucher else Color(0.92, 0.66, 1.0, 1.0))

## 在指定世界坐标生成一只精英赛博宝箱（靠近自动打开霓虹老虎机开箱界面）。
func spawn_cyber_chest(world_pos: Vector2) -> CyberChest:
	if props_container == null:
		return null
	var chest: CyberChest = CyberChest.new()
	chest.position = world_pos
	chest.setup(player)
	chest.opened.connect(_on_cyber_chest_opened)
	props_container.add_child(chest)
	if combat_hud != null:
		combat_hud.show_banner("🎁 精英掉落赛博宝箱！靠近开启霓虹老虎机抽奖！", Color(1.0, 0.86, 0.24, 1.0))
	return chest

func _on_cyber_chest_opened(_chest: CyberChest, _world_pos: Vector2) -> void:
	_chests_opened_this_run += 1
	if _chests_opened_this_run >= 2:
		SaveManager.unlock_achievement("chest_lucky_run")
	if chest_open_screen != null and not chest_open_screen.is_open():
		chest_open_screen.open_chest()

func _on_chest_rewards_claimed(_rewards: Array[Dictionary]) -> void:
	if combat_hud != null:
		combat_hud.refresh_build_icons()
		combat_hud.refresh_status()

func _on_arena_event_started(_kind: ArenaEventDirector.EventKind, title: String, _duration_sec: float) -> void:
	if combat_hud != null:
		combat_hud.show_banner(title, Color(1.0, 0.84, 0.24, 1.0))

func _on_arena_event_completed(_kind: ArenaEventDirector.EventKind, summary: String) -> void:
	if combat_hud != null:
		combat_hud.show_banner(summary, Color(0.32, 0.98, 0.68, 1.0))
		combat_hud.refresh_status()

func _on_black_market_interact() -> void:
	if black_market_screen != null and not black_market_screen.is_open():
		black_market_screen.open_market()

func _on_black_market_purchased(summary: String) -> void:
	if combat_hud != null:
		combat_hud.show_banner(summary, Color(0.86, 0.56, 1.0, 1.0))
		combat_hud.refresh_build_icons()
		combat_hud.refresh_status()

func _update_vending_spawner(dt: float) -> void:
	if props_container == null or player == null or player.is_dead:
		return
	if wave_director != null and wave_director.is_boss_rush_mode():
		return
	_vending_spawn_timer -= dt
	if _vending_spawn_timer > 0.0:
		return
	_vending_spawn_timer = 65.0
	var live_vending: int = 0
	for child: Node in props_container.get_children():
		if child is VendingMachine and not (child as VendingMachine).is_consumed():
			live_vending += 1
	if live_vending >= 2:
		return
	var ang: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(340.0, 560.0)
	var limit: float = ARENA_HALF_PX - 140.0
	var pos: Vector2 = player.global_position + Vector2.from_angle(ang) * dist
	pos.x = clampf(pos.x, -limit, limit)
	pos.y = clampf(pos.y, -limit, limit)
	spawn_vending_machine(pos)

## 预热高频透明抠图纹理与常规敌人/特效对象池，消除首波突发怪潮或首次触发绝技的单帧解码尖峰。
func _prewarm_combat_assets() -> void:
	PlaceholderArt.prewarm_common_textures()
	if wave_director != null:
		wave_director.prewarm_common_enemy_pools(10)

## 查询当前竞技场高频贴图预热状态（供自动化验收测试校验）。
func is_assets_prewarmed() -> bool:
	return PlaceholderArt.is_common_textures_prewarmed()

## 在指定世界坐标生成一台可交互赛博能量贩卖机。
func spawn_vending_machine(world_pos: Vector2) -> VendingMachine:
	if props_container == null:
		return null
	var vm: VendingMachine = VendingMachine.new()
	vm.global_position = world_pos
	vm.setup(player, _run_state)
	vm.interacted.connect(_on_vending_interacted)
	props_container.add_child(vm)
	if combat_hud != null:
		combat_hud.show_banner("🥤 路边刷新了赛博能量贩卖机，靠近即可补给！", Color(0.36, 0.96, 0.72, 1.0))
	return vm

## 在指定世界坐标生成场内可拾取道具（如精英掉落的全图磁铁）。
func spawn_field_pickup(kind: FieldPickup.PickupKind, world_pos: Vector2) -> FieldPickup:
	if props_container == null:
		return null
	var pickup: FieldPickup = FieldPickup.new()
	pickup.global_position = world_pos
	pickup.setup(kind, player)
	pickup.collected.connect(_on_field_pickup_collected)
	props_container.add_child(pickup)
	return pickup

func _on_vending_interacted(_world_pos: Vector2, _heal_amount: float, gold_amount: int) -> void:
	if combat_hud != null:
		combat_hud.show_banner("🥤 踢爆能量贩卖机！恢复 25%% 生命 + %d 金币" % gold_amount, Color(0.36, 1.0, 0.64, 1.0))

func _on_field_pickup_collected(kind: FieldPickup.PickupKind, _world_pos: Vector2) -> void:
	if kind == FieldPickup.PickupKind.MAGNET:
		var count: int = level_up_manager.magnetize_all_orbs()
		if combat_hud != null:
			combat_hud.show_banner("🧲 全图经验磁铁触发！吸引 %d 颗经验晶体" % count, Color(0.28, 0.96, 1.0, 1.0))
	elif kind == FieldPickup.PickupKind.HEAL_PACK:
		player.heal(player.max_hp * 0.30)
		if combat_hud != null:
			combat_hud.show_banner("💚 拾取能量补给包！恢复 30%% 生命", Color(0.36, 1.0, 0.56, 1.0))

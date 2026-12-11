extends Node2D
## 阶段一灰盒手感与打击感试玩验证场（2800×2800 赛博沥青广场 + 2D HDR Glow + 武器/怪潮/弹幕测试）。
##
## 测试热键（仅用于本验证场，不改动 project.godot 正式输入映射）：
## - 1：开关 W01【折叠机械太刀】
## - 2：开关 W02【弹幕键帽冲锋枪】
## - G：围绕主角一键刷出 15 只测试怪潮（10 摸鱼史莱姆 + 5 暴走键盘侠）
## - B：切换测试发弹塔弹幕类型（普通红弹 +8 能量 / Boss 品红弹 +12 能量）
## - F：切换弹幕发射模式（三向扇形 / 八向环形 / 停火）
## - Esc（pause 动作）：经 TimeManager 暂停 / 恢复
## - T：一键重置主角、清空怪潮与全部对象池活跃节点

const _WEAPON_W01: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _WEAPON_W02: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _KEYBOARD_SCENE: PackedScene = preload("res://scenes/enemies/enemy_keyboard_warrior.tscn")

## 封闭竞技场总宽高（px，中心位于原点）。
const ARENA_SIZE_PX: float = 2800.0
const ARENA_HALF_PX: float = 1400.0
const TILE_GRID_STEP_PX: float = 128.0
const MAJOR_GRID_STEP_PX: float = 512.0
const ROAD_HALF_WIDTH_PX: float = 176.0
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

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var floor_grid: Node2D = $FloorGrid
@onready var test_turret: Node2D = $TestTurret
@onready var enemies_container: Node2D = $EnemiesContainer
@onready var hazards_container: Node2D = $HazardsContainer
@onready var player: PlayerController = $Player
@onready var weapon_controller: WeaponController = $WeaponController
@onready var camera_controller: CameraController = $CameraController
@onready var debug_label: Label = $DebugHUD/Margin/Panel/DebugLabel
@onready var paused_label: Label = $DebugHUD/PausedLabel

var _run_state: RunState = RunState.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _boss_hazard_mode: bool = false
var _fire_pattern: FirePattern = FirePattern.SPREAD_3
var _fire_cooldown: float = 0.75
var _ring_phase_angle: float = 0.0
var _turret_aim_angle: float = PI
var _pause_handle: int = -1
var _kill_count: int = 0
var _last_graze_note: String = "无"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_configure_hdr_environment()
	_ensure_enemy_hazard_pool()
	VFXManager.ensure_pools_ready()

	floor_grid.z_index = -80
	floor_grid.draw.connect(_on_floor_grid_draw)
	test_turret.z_index = 45
	test_turret.add_to_group(PlayerController.AIM_TARGET_GROUP)
	test_turret.draw.connect(_on_test_turret_draw)

	player.position = PLAYER_SPAWN_POS
	player.bind_run_state(_run_state)

	weapon_controller.setup(player)
	weapon_controller.add_weapon(_WEAPON_W01, true)
	weapon_controller.add_weapon(_WEAPON_W02, true)

	camera_controller.set_arena_bounds(Rect2(-ARENA_HALF_PX, -ARENA_HALF_PX, ARENA_SIZE_PX, ARENA_SIZE_PX))
	camera_controller.set_follow_target(player, true)
	VFXManager.register_camera(camera_controller)
	paused_label.visible = false

	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

	floor_grid.queue_redraw()
	test_turret.queue_redraw()
	Log.info(_LOG_MODULE, "赛博灰盒验证场已就绪（HDR Glow 已开启）。按 G 刷 15 只测试怪，1/2 开关 W01/W02，B 切弹幕类型，F 切弹型，T 重置。")

func _exit_tree() -> void:
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	VFXManager.register_camera(null)
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		match key_event.physical_keycode:
			KEY_1:
				var on_w01: bool = weapon_controller.toggle_weapon(WeaponController.WEAPON_ID_KATANA)
				Log.info(_LOG_MODULE, "W01【折叠机械太刀】: %s" % ("开启" if on_w01 else "关闭"))
			KEY_2:
				var on_w02: bool = weapon_controller.toggle_weapon(WeaponController.WEAPON_ID_KEYCAP_SMG)
				Log.info(_LOG_MODULE, "W02【弹幕键帽冲锋枪】: %s" % ("开启" if on_w02 else "关闭"))
			KEY_G:
				var spawned: int = spawn_test_wave(TEST_WAVE_SIZE)
				Log.info(_LOG_MODULE, "已围绕主角刷出 %d 只测试怪潮（当前存活 %d）。" % [spawned, _count_live_enemies()])
			KEY_B:
				_boss_hazard_mode = not _boss_hazard_mode
				test_turret.queue_redraw()
				Log.info(_LOG_MODULE, "测试发弹塔已切换为: %s" % ("BOSS 弹 (+12 能量)" if _boss_hazard_mode else "普通弹 (+8 能量)"))
			KEY_F:
				_fire_pattern = ((int(_fire_pattern) + 1) % 3) as FirePattern
				Log.info(_LOG_MODULE, "测试发弹塔弹型已切换为: %s" % _get_pattern_label())
			KEY_T:
				_reset_arena()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta > 0.0:
		_update_turret(combat_delta)
		_cull_out_of_bounds_hazards()
	paused_label.visible = TimeManager.is_paused()
	_refresh_debug_overlay()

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
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1
	else:
		_pause_handle = TimeManager.push_pause(_PAUSE_REASON)

func _reset_arena() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	for child: Node in enemies_container.get_children():
		child.queue_free()
	player.reset_state(PLAYER_SPAWN_POS)
	weapon_controller.reset_cooldowns()
	camera_controller.clear_trauma()
	camera_controller.set_follow_target(player, true)
	_fire_cooldown = 0.75
	_kill_count = 0
	_last_graze_note = "已重置"
	Log.info(_LOG_MODULE, "赛博灰盒验证场状态已重置。")

func _on_graze_success(hazard_id: int, is_boss: bool, energy_gained: float, _world_pos: Vector2) -> void:
	var kind: String = "BOSS" if is_boss else "NORMAL"
	_last_graze_note = "#%d (%s) +%.1f 能量" % [hazard_id, kind, energy_gained]

func _on_enemy_killed(_enemy: Node2D, _ctx: AttackContext, _world_pos: Vector2) -> void:
	_kill_count += 1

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
	var w01_text: String = "ON" if weapon_controller.is_weapon_enabled(WeaponController.WEAPON_ID_KATANA) else "OFF"
	var w02_text: String = "ON" if weapon_controller.is_weapon_enabled(WeaponController.WEAPON_ID_KEYCAP_SMG) else "OFF"
	var invuln_text: String = "无"
	if player.is_in_dash_iframes():
		invuln_text = "冲刺无敌 %.2fs" % player.get_dash_iframes_remaining()
	elif player.is_in_hurt_iframes():
		invuln_text = "受击保护 %.2fs" % player.get_hurt_iframes_remaining()

	debug_label.text = "\n".join([
		"[阶段一 · 第三步 赛博灰盒打击感验证场 | 2D HDR Glow]",
		"朝向: %s | flip_h=%s | 状态: %s | 速度: %.0f / %.0f px/s" % [player.get_facing_label(), str(player.body_flip_h), player.get_action_state_label(), player.move_velocity.length(), player.move_speed],
		"瞄准: %s | WeaponPivot.z=%d | flip_v=%s | 武器: [1]W01太刀=%s  [2]W02冲锋枪=%s" % [aim_text, player.weapon_pivot.z_index, str(player.weapon_sprite.flip_v), w01_text, w02_text],
		"HP: %.0f / %.0f | 无敌: %s | 冲刺: %d/%d (CD %.2fs / %.2fs, 缓冲 %.2fs)" % [player.current_hp, player.max_hp, invuln_text, player.current_dash_charges, player.max_dash_charges, player.dash_cooldown_remaining, player.get_effective_dash_cooldown(), player.get_dash_buffer_remaining()],
		"奥义能量: %.1f / 100.0 | 擦弹专注: %.2fs (+%.0f%% 暴击)" % [_run_state.ult_energy, gs.focus_buff_remaining, gs.get_active_focus_crit_bonus() * 100.0],
		"擦弹: %d / %d (%.1f%%) | 全局CD: %.2fs | 最近: %s | 原地衰减: %s (%.0fpx)" % [graze_count, dash_count, graze_rate, gs.global_cooldown_remaining, _last_graze_note, stationary_text, gs.get_window_net_displacement_px()],
		"怪物: 存活 %d / 击杀 %d | 发弹塔: %s (%s) | Trauma: %.2f" % [_count_live_enemies(), _kill_count, "BOSS(+12)" if _boss_hazard_mode else "普通(+8)", _get_pattern_label(), camera_controller.get_trauma()],
		"对象池活跃: 投射物 %d | 敌弹 %d | 跳字 %d | 残影 %d | 火花 %d" % [
			PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE),
			PoolManager.get_active_count(PoolManager.KEY_ENEMY_HAZARD),
			PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER),
			PoolManager.get_active_count(PoolManager.KEY_GHOST_TRAIL),
			PoolManager.get_active_count(PoolManager.KEY_HIT_SPARK),
		],
		"时间域: combat_scale=%.2f (%s) | Engine.time_scale=%.2f" % [TimeManager.combat_scale, _get_time_state_label(), Engine.time_scale],
		"操作: WASD 移动 | Space/右键 冲刺 | 左键 手动瞄准 | 1/2 开关武器 | G 刷15怪 | B 切弹 | F 切弹型 | Esc 暂停 | T 重置",
	])

func _on_floor_grid_draw() -> void:
	# 严格遵守 GDD 第九章 9.4：地面基底低饱和 S<=25%、中暗 V<=35%，不抢高危弹幕视觉焦点
	var bg_rect: Rect2 = Rect2(-ARENA_HALF_PX, -ARENA_HALF_PX, ARENA_SIZE_PX, ARENA_SIZE_PX)
	var asphalt_dark: Color = Color.from_hsv(0.60, 0.24, 0.14, 1.0)
	var asphalt_patch: Color = Color.from_hsv(0.60, 0.22, 0.165, 1.0)
	var road_fill: Color = Color.from_hsv(0.61, 0.20, 0.19, 1.0)
	var plaza_fill: Color = Color.from_hsv(0.60, 0.23, 0.17, 1.0)
	var minor_line: Color = Color.from_hsv(0.59, 0.22, 0.21, 0.72)
	var major_line: Color = Color.from_hsv(0.57, 0.24, 0.27, 0.85)
	var zebra_paint: Color = Color.from_hsv(0.56, 0.12, 0.33, 0.82)
	var stop_line: Color = Color.from_hsv(0.55, 0.15, 0.34, 0.85)
	var neon_cyan_strip: Color = Color(0.28, 1.18, 1.34, 0.42)
	var neon_amber_strip: Color = Color(1.24, 0.78, 0.24, 0.42)

	floor_grid.draw_rect(bg_rect, asphalt_dark, true)

	# 交错暗调赛博街区地砖纹理，强化高速位移参照感
	var first_line: float = ceilf(-ARENA_HALF_PX / TILE_GRID_STEP_PX) * TILE_GRID_STEP_PX
	var tx: float = first_line
	var col_idx: int = 0
	while tx < ARENA_HALF_PX:
		var ty: float = first_line
		var row_idx: int = 0
		while ty < ARENA_HALF_PX:
			if ((col_idx + row_idx) % 2) == 0:
				var pw: float = minf(TILE_GRID_STEP_PX, ARENA_HALF_PX - tx)
				var ph: float = minf(TILE_GRID_STEP_PX, ARENA_HALF_PX - ty)
				floor_grid.draw_rect(Rect2(tx, ty, pw, ph), asphalt_patch, true)
			ty += TILE_GRID_STEP_PX
			row_idx += 1
		tx += TILE_GRID_STEP_PX
		col_idx += 1

	# 十字路口沥青主干道与中央广场
	floor_grid.draw_rect(Rect2(-ARENA_HALF_PX, -ROAD_HALF_WIDTH_PX, ARENA_SIZE_PX, ROAD_HALF_WIDTH_PX * 2.0), road_fill, true)
	floor_grid.draw_rect(Rect2(-ROAD_HALF_WIDTH_PX, -ARENA_HALF_PX, ROAD_HALF_WIDTH_PX * 2.0, ARENA_SIZE_PX), road_fill, true)
	floor_grid.draw_rect(Rect2(-ROAD_HALF_WIDTH_PX, -ROAD_HALF_WIDTH_PX, ROAD_HALF_WIDTH_PX * 2.0, ROAD_HALF_WIDTH_PX * 2.0), plaza_fill, true)

	# 细网格与 512px 主刻度线
	var gx: float = first_line
	while gx <= ARENA_HALF_PX:
		var is_major: bool = is_zero_approx(fmod(absf(gx), MAJOR_GRID_STEP_PX))
		floor_grid.draw_line(
			Vector2(gx, -ARENA_HALF_PX),
			Vector2(gx, ARENA_HALF_PX),
			major_line if is_major else minor_line,
			2.0 if is_major else 1.0
		)
		gx += TILE_GRID_STEP_PX

	var gy: float = first_line
	while gy <= ARENA_HALF_PX:
		var is_major: bool = is_zero_approx(fmod(absf(gy), MAJOR_GRID_STEP_PX))
		floor_grid.draw_line(
			Vector2(-ARENA_HALF_PX, gy),
			Vector2(ARENA_HALF_PX, gy),
			major_line if is_major else minor_line,
			2.0 if is_major else 1.0
		)
		gy += TILE_GRID_STEP_PX

	# 四向涩谷十字路口斑马线 + 克制发光霓虹引导细线
	var stripe_w: float = 24.0
	var stripe_gap: float = 44.0
	var zebra_len: float = 96.0
	var zebra_offset: float = ROAD_HALF_WIDTH_PX + 28.0
	var s: float = -ROAD_HALF_WIDTH_PX + 22.0
	while s + stripe_w <= ROAD_HALF_WIDTH_PX - 16.0:
		floor_grid.draw_rect(Rect2(s, -zebra_offset - zebra_len, stripe_w, zebra_len), zebra_paint, true)
		floor_grid.draw_rect(Rect2(s, zebra_offset, stripe_w, zebra_len), zebra_paint, true)
		floor_grid.draw_rect(Rect2(-zebra_offset - zebra_len, s, zebra_len, stripe_w), zebra_paint, true)
		floor_grid.draw_rect(Rect2(zebra_offset, s, zebra_len, stripe_w), zebra_paint, true)
		s += stripe_gap

	# 路口停止线与霓虹青色道路边轨（微超 HDR 1.05 产生柔和贴地辉光）
	for sign_v: float in [-1.0, 1.0]:
		var edge: float = sign_v * ROAD_HALF_WIDTH_PX
		floor_grid.draw_line(Vector2(-ARENA_HALF_PX, edge), Vector2(ARENA_HALF_PX, edge), neon_cyan_strip, 2.5)
		floor_grid.draw_line(Vector2(edge, -ARENA_HALF_PX), Vector2(edge, ARENA_HALF_PX), neon_cyan_strip, 2.5)
		var stop_pos: float = sign_v * (zebra_offset + zebra_len + 18.0)
		floor_grid.draw_line(Vector2(-ROAD_HALF_WIDTH_PX + 10.0, stop_pos), Vector2(ROAD_HALF_WIDTH_PX - 10.0, stop_pos), stop_line, 4.0)
		floor_grid.draw_line(Vector2(stop_pos, -ROAD_HALF_WIDTH_PX + 10.0), Vector2(stop_pos, ROAD_HALF_WIDTH_PX - 10.0), stop_line, 4.0)

	# 中央广场克制几何定位环与四角霓虹地标
	floor_grid.draw_arc(Vector2.ZERO, 128.0, 0.0, TAU, 64, neon_cyan_strip, 2.0, true)
	floor_grid.draw_line(Vector2(-28.0, 0.0), Vector2(28.0, 0.0), stop_line, 2.0)
	floor_grid.draw_line(Vector2(0.0, -28.0), Vector2(0.0, 28.0), stop_line, 2.0)
	for bx: float in [-512.0, 512.0]:
		for by: float in [-512.0, 512.0]:
			var center: Vector2 = Vector2(bx, by)
			floor_grid.draw_arc(center, 36.0, 0.0, TAU, 32, neon_amber_strip, 2.2, true)
			floor_grid.draw_line(center + Vector2(-14.0, 0.0), center + Vector2(14.0, 0.0), neon_amber_strip, 2.0)
			floor_grid.draw_line(center + Vector2(0.0, -14.0), center + Vector2(0.0, 14.0), neon_amber_strip, 2.0)

	# 封闭竞技场外框霓虹警示线
	floor_grid.draw_rect(bg_rect, Color(1.38, 0.72, 0.22, 0.92), false, 6.0)

func _on_test_turret_draw() -> void:
	var core_color: Color = Color(1.85, 0.14, 1.48, 1.0) if _boss_hazard_mode else Color(1.78, 0.20, 0.34, 1.0)
	test_turret.draw_circle(Vector2.ZERO, 29.0, Color(0.06, 0.08, 0.12, 1.0))
	test_turret.draw_circle(Vector2.ZERO, 24.0, Color(0.20, 0.24, 0.34, 1.0))
	var muzzle_dir: Vector2 = Vector2.from_angle(_turret_aim_angle)
	test_turret.draw_line(Vector2.ZERO, muzzle_dir * 35.0, Color(0.06, 0.08, 0.12, 1.0), 12.0)
	test_turret.draw_line(Vector2.ZERO, muzzle_dir * 32.0, core_color, 7.0)
	test_turret.draw_circle(Vector2.ZERO, 10.0, core_color)
	test_turret.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 32, Color(core_color.r, core_color.g, core_color.b, 0.55), 2.2, true)

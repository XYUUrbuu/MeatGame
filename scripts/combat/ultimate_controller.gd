class_name UltimateController
extends Node
## 觉醒奥义控制器：满 100 能量按 R（或 ultimate 动作）触发 Cut-in 冻结演出 + 全屏清弹与高额斩击清算。

const MAX_ULT_ENERGY: float = 100.0
const CUTIN_DURATION_SEC: float = 0.95
const CUTIN_REASON: StringName = &"player_ultimate"
const CHARACTER_ID: StringName = &"lin_jiaban"
const BASE_ULT_DAMAGE: float = 220.0
const ULT_RADIUS_PX: float = 920.0
const KILL_ENERGY_NORMAL: float = 0.60
const KILL_ENERGY_NORMAL_QUICK: float = 0.90
const KILL_ENERGY_ELITE: float = 8.0
const ULT_COOLDOWN_SEC: float = 22.0
const POST_CAST_LOCKOUT_SEC: float = 2.0
const BOSS_ULT_MAX_HP_RATIO: float = 0.12

signal ultimate_impact_executed(enemies_hit: int, hazards_cleared: int)

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _run_state: RunState = null
var _hazards_container: Node2D = null
var _cutin_overlay: UltimateCutinOverlay = null
var _cutin_handle: int = -1
var _is_casting: bool = false
var _resolving_impact: bool = false
var _cooldown_remaining: float = 0.0
var _energy_lockout_remaining: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _exit_tree() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	_release_cutin_state()

func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_run_state: RunState,
	p_hazards_container: Node2D,
	p_cutin_overlay: UltimateCutinOverlay = null
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_run_state = p_run_state
	_hazards_container = p_hazards_container
	_cutin_overlay = p_cutin_overlay
	if _cutin_overlay != null and not _cutin_overlay.cutin_finished.is_connected(_on_cutin_finished):
		_cutin_overlay.cutin_finished.connect(_on_cutin_finished)

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.is_dead or TimeManager.is_paused():
		return
	var triggered: bool = false
	if InputMap.has_action(&"ultimate") and event.is_action_pressed(&"ultimate"):
		triggered = true
	elif event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_R:
			triggered = true
	if triggered and try_cast_ultimate():
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _is_casting or _player == null or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(_cooldown_remaining - combat_delta, 0.0)
	if _energy_lockout_remaining > 0.0:
		_energy_lockout_remaining = maxf(_energy_lockout_remaining - combat_delta, 0.0)

func get_cooldown_remaining() -> float:
	return _cooldown_remaining

func is_ready() -> bool:
	return _run_state != null and _run_state.ult_energy >= MAX_ULT_ENERGY and _cooldown_remaining <= 0.0 and not _is_casting and _player != null and not _player.is_dead

func is_casting() -> bool:
	return _is_casting

func add_energy(amount: float) -> void:
	if _run_state == null or amount <= 0.0:
		return
	_run_state.ult_energy = minf(_run_state.ult_energy + amount, MAX_ULT_ENERGY)

func try_cast_ultimate() -> bool:
	if not is_ready():
		return false
	_is_casting = true
	_run_state.ult_energy = 0.0
	_cooldown_remaining = ULT_COOLDOWN_SEC
	_energy_lockout_remaining = POST_CAST_LOCKOUT_SEC
	var prev_casts: int = int(_run_state.telemetry.get("ult_cast_count", 0))
	_run_state.telemetry["ult_cast_count"] = prev_casts + 1

	_player.set_ult_cutin_active(true)
	_cutin_handle = TimeManager.request_cutin(0.0, CUTIN_DURATION_SEC, 10, CUTIN_REASON)
	EventBus.ultimate_cast.emit(CHARACTER_ID)
	VFXManager.flash_speedlines(CUTIN_DURATION_SEC, 0.85)

	if _cutin_overlay != null:
		var cid: RunConfig.CharacterId = RunConfig.selected_character
		if cid == RunConfig.CharacterId.JU_FUFU:
			_cutin_overlay.play_cutin(
				"橘福福 · 萌虎神拳",
				"虎破神拳——把所有需求全都拍飞喵！！",
				CUTIN_DURATION_SEC,
				PlaceholderArt.get_ju_fufu_ult_texture()
			)
		elif cid == RunConfig.CharacterId.JUAN_AQIANG:
			_cutin_overlay.play_cutin(
				"卷王阿强 · 弹幕狂魔",
				"通宵连发——极限过载清屏！！",
				CUTIN_DURATION_SEC
			)
		elif cid == RunConfig.CharacterId.CYBER_MONK:
			_cutin_overlay.play_cutin(
				"赛博禅师 · 功德无量",
				"电子佛光——物理超度一切需求！",
				CUTIN_DURATION_SEC
			)
		else:
			_cutin_overlay.play_cutin("林加班 · 社畜剑圣", "下班时间到——全部需求，一刀两断！", CUTIN_DURATION_SEC)
	else:
		_on_cutin_finished()
	return true

## 供自动化测试在无帧等待条件下立即完成 Cut-in 并触发全屏清算。
func finish_cutin_now() -> void:
	if not _is_casting:
		return
	if _cutin_overlay != null and _cutin_overlay.is_playing():
		_cutin_overlay.finish_immediately()
	else:
		_on_cutin_finished()

func reset() -> void:
	_cooldown_remaining = 0.0
	_energy_lockout_remaining = 0.0
	_release_cutin_state()
	if _cutin_overlay != null:
		_cutin_overlay.cancel()

func _on_cutin_finished() -> void:
	if not _is_casting:
		return
	_resolving_impact = true
	_release_cutin_state()
	if _player == null or not is_instance_valid(_player):
		_resolving_impact = false
		return

	var mult: float = _weapon_controller.bonus_damage_multiplier if _weapon_controller != null else 1.0
	var ult_dmg: float = BASE_ULT_DAMAGE * mult
	var origin: Vector2 = _player.global_position
	var hit_count: int = 0
	var cleared_hazards: int = 0

	# 1. 清空半径内所有非 Boss、非接触类敌方弹幕
	if _hazards_container != null and is_instance_valid(_hazards_container):
		var children: Array[Node] = _hazards_container.get_children()
		for child: Node in children:
			if child is HazardBase and (child as CanvasItem).visible:
				var h: HazardBase = child as HazardBase
				if not h.is_boss and not h.is_contact_hazard:
					if not PoolManager.release_node(h):
						h.queue_free()
					cleared_hazards += 1

	# 2. 对全屏范围内全部存活敌人造成高额清算伤害
	if is_inside_tree():
		var targets: Array[Node] = get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP)
		for node: Node in targets:
			if node is EnemyBase and (node as EnemyBase).is_alive():
				var e: EnemyBase = node as EnemyBase
				if origin.distance_to(e.global_position) <= ULT_RADIUS_PX:
					var target_dmg: float = ult_dmg
					if e.is_boss_enemy:
						target_dmg = minf(ult_dmg, maxf(e.max_hp * BOSS_ULT_MAX_HP_RATIO, 1.0))
					var ctx: AttackContext = DamagePipeline.create_primary_context(
						&"ULT_LIN_JIABAN",
						target_dmg,
						1.0,
						DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
						false
					)
					DamagePipeline.process_damage(ctx, e, 0.0, -1.0)
					hit_count += 1

	VFXManager.spawn_ultimate_slash_storm(origin, ULT_RADIUS_PX * 0.78)
	VFXManager.spawn_aura_pulse(origin, ULT_RADIUS_PX * 0.65, Color(0.26, 0.96, 1.0, 0.92), Color(1.0, 0.86, 0.30, 0.95), 0.42)
	VFXManager.spawn_comic_pop(origin + Vector2(0.0, -56.0), "绝命截稿 · 全屏清算!", Color(1.0, 0.92, 0.36, 1.0), 40)
	VFXManager.add_camera_trauma(0.55)
	_resolving_impact = false
	ultimate_impact_executed.emit(hit_count, cleared_hazards)

func _release_cutin_state() -> void:
	_is_casting = false
	if _cutin_handle >= 0:
		TimeManager.release_request(_cutin_handle)
		_cutin_handle = -1
	if _player != null and is_instance_valid(_player):
		_player.set_ult_cutin_active(false)

func _on_enemy_killed(enemy: Node2D, ctx: AttackContext, _world_pos: Vector2) -> void:
	if _is_casting or _resolving_impact or _energy_lockout_remaining > 0.0 or _run_state == null:
		return
	if ctx != null and ctx.source_id == &"ULT_LIN_JIABAN":
		return
	var is_elite: bool = enemy is EnemyEliteKPI
	if not is_elite and enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		if eb.enemy_data != null and eb.enemy_data.is_elite:
			is_elite = true
	var normal_gain: float = KILL_ENERGY_NORMAL_QUICK if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M else KILL_ENERGY_NORMAL
	add_energy(KILL_ENERGY_ELITE if is_elite else normal_gain)

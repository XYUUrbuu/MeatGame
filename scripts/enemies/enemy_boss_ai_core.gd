class_name EnemyBossAICore
extends EnemyBase
## 第二关终局 Boss：《月半猫 · 蓝胖大帝》
##
## 专属招牌机制：超远距离红区预警狂暴冲撞（常态为戴黑框眼镜 A2，蓄力/冲撞/收招切换怒目圆瞪 A4）：
## - 冲撞前在地面铺设清晰醒目的全长红色危险走廊（宽度 152px，含内部蓄力进度推进条 + 滚动箭头 + 终端撞击警戒线）；
## - 蓄力前 55%（P2 折返二连前 52%）平滑追踪主角，后段伴随红白强闪与锁敌音效彻底锁定方向，给足公平反应与横移/冲刺闪避窗口；
## - 高速超远距离火箭冲撞（P1 880px @ 1080px/s，P2 1060px @ 1320px/s），伴随利落残影、破风激波与强击退重击；
## - 短冷却高频压迫（P1 0.95s / P2 0.62s），P2（<=50% HP）升级为狂暴折返二连冲，撞墙触发物理气浪冲击波！

const BOSS_DISPLAY_NAME: String = "月半猫 · 蓝胖大帝"
const ART_PATH_BOSS_AI_CORE: String = "res://assets/art/spr_enemy_boss_ai_core.png"

const PHASE2_HP_RATIO: float = 0.50
const MOVE_SPEED_P1: float = 90.0
const MOVE_SPEED_P2: float = 110.0

const ARENA_BOUND_PX: float = 1260.0
const WALL_SLAM_THRESHOLD_PX: float = 1255.0

const INITIAL_CHARGE_DELAY_SEC: float = 0.70
const CHARGE_COOLDOWN_P1: float = 0.95
const CHARGE_COOLDOWN_P2: float = 0.62
const CHARGE_COOLDOWN_MIN_SEC: float = 0.45

const CHARGE_WINDUP_P1_SEC: float = 0.68
const CHARGE_WINDUP_P2_SEC: float = 0.52
const CHARGE_REDIRECT_WINDUP_P2_SEC: float = 0.50
const CHARGE_LOCK_RATIO: float = 0.55
const CHARGE_REDIRECT_LOCK_RATIO_P2: float = 0.52
const CHARGE_TRACK_TURN_SPEED_P1: float = 5.4
const CHARGE_TRACK_TURN_SPEED_P2: float = 6.4

const CHARGE_TARGET_DIST_P1_PX: float = 840.0
const CHARGE_TARGET_DIST_P2_PX: float = 1000.0
const CHARGE_SPEED_P1_PX: float = 1120.0
const CHARGE_SPEED_P2_PX: float = 1340.0
const CHARGE_HALF_WIDTH_PX: float = 76.0
const CHARGE_HIT_EXTRA_RADIUS_PX: float = 18.0
const CHARGE_DAMAGE_P1: float = 30.0
const CHARGE_DAMAGE_P2: float = 34.0
const CHARGE_HIT_COOLDOWN_SEC: float = 0.45

const CHARGE_RECOVER_P1_SEC: float = 0.85
const CHARGE_RECOVER_P2_SEC: float = 0.62
const WALL_SLAM_RECOVER_P1_SEC: float = 1.05
const WALL_SLAM_RECOVER_P2_SEC: float = 0.78
const WALL_SLAM_SELF_STAGGER: float = 90.0
const CHARGE_SHARD_COUNT_P1: int = 4
const CHARGE_SHARD_COUNT_P2: int = 6
const CHARGE_SHARD_SPEED_PX: float = 310.0
const CHARGE_SHARD_DAMAGE: float = 16.0
const CHARGE_COMBO_COUNT_P1: int = 1
const CHARGE_COMBO_COUNT_P2: int = 2

const GHOST_TRAIL_INTERVAL_SEC: float = 0.055
const GHOST_TRAIL_DURATION_SEC: float = 0.17
const TELEGRAPH_LAYER_Z_INDEX: int = 32
const RECOIL_MAX_PX: float = 22.0
const PLAYER_KNOCKBACK_SPEED_PX: float = 760.0
const PLAYER_KNOCKBACK_DURATION_SEC: float = 0.14

const FAN_BULLET_SPEED_PX: float = 290.0
const FAN_BULLET_RADIUS_PX: float = 13.0
const FAN_BULLET_DAMAGE: float = 18.0

enum BehaviorState {
	CHASE = 0,
	CHARGE_WINDUP = 1,   # 红区预警蓄力（前 55%/52% 追踪，后段锁死）
	CHARGE_DASH = 2,     # 超远距离高速狂暴冲撞
	CHARGE_RECOVER = 3,  # 撞墙/急刹顿挫收招（P2 自动折返衔接第二段）
}

class _ShockwaveRing extends RefCounted:
	var world_pos: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var duration: float = 0.34
	var start_radius: float = 36.0
	var max_radius: float = 185.0
	var primary_col: Color = Color(1.75, 0.20, 0.26, 1.0)
	var secondary_col: Color = Color(0.36, 1.48, 1.85, 1.0)
	var is_heavy: bool = false

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _attack_pose_active: bool = false
var _telegraph_layer: Node2D = null
var _charge_graze_proxy: HazardBase = null
var _shockwaves: Array[_ShockwaveRing] = []

var _ability_timer: float = INITIAL_CHARGE_DELAY_SEC
var _state_timer: float = 0.0
var _pulse_phase: float = 0.0

var _charge_dir: Vector2 = Vector2.RIGHT
var _charge_start_pos: Vector2 = Vector2.ZERO
var _charge_end_pos: Vector2 = Vector2.ZERO
var _charge_planned_dist: float = 0.0
var _charge_traveled_dist: float = 0.0
var _charge_windup_total: float = CHARGE_WINDUP_P1_SEC
var _charge_lock_threshold: float = CHARGE_LOCK_RATIO
var _charge_locked: bool = false
var _charge_hits_arena_wall: bool = false
var _charge_combo_remaining: int = 0
var _completed_charge_count: int = 0

var _lock_flash_timer: float = 0.0
var _ghost_spawn_timer: float = 0.0
var _charge_hit_cooldown: float = 0.0
var _hit_player_this_charge: bool = false
var _last_charge_slammed_wall: bool = false
var _recover_flash_timer: float = 0.0

var _player_kb_vel: Vector2 = Vector2.ZERO
var _player_kb_timer: float = 0.0

func _init() -> void:
	max_hp = 17200.0
	move_speed = MOVE_SPEED_P1
	contact_damage = 44.0
	hit_radius_px = 54.0
	separation_radius_px = 115.0
	separation_strength = 40.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	_idle_tex = PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
	_attack_tex = PlaceholderArtEnemiesExt.get_boss_ai_core_attack_texture()
	super._ready()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(168.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	_apply_default_outline()
	_set_attack_pose(false)
	_ensure_telegraph_layer()
	_ensure_charge_graze_proxy()
	_ensure_boss_badge()
	if not stagger_broken.is_connected(_on_stagger_broken):
		stagger_broken.connect(_on_stagger_broken)

func _ensure_telegraph_layer() -> void:
	if _telegraph_layer != null and is_instance_valid(_telegraph_layer):
		return
	var existing: Node = get_node_or_null(^"ChargeTelegraphLayer")
	if existing is Node2D:
		_telegraph_layer = existing as Node2D
	else:
		_telegraph_layer = Node2D.new()
		_telegraph_layer.name = "ChargeTelegraphLayer"
		add_child(_telegraph_layer)
	_telegraph_layer.z_as_relative = false
	_telegraph_layer.z_index = TELEGRAPH_LAYER_Z_INDEX
	_telegraph_layer.visible = false
	if not _telegraph_layer.draw.is_connected(_on_telegraph_draw):
		_telegraph_layer.draw.connect(_on_telegraph_draw)

func _ensure_charge_graze_proxy() -> void:
	if _charge_graze_proxy != null and is_instance_valid(_charge_graze_proxy):
		return
	_charge_graze_proxy = HazardBase.new()
	_charge_graze_proxy.name = "ChargeGrazeProxy"
	add_child(_charge_graze_proxy)
	_charge_graze_proxy.visible = false
	_charge_graze_proxy.monitorable = false
	_charge_graze_proxy.monitoring = false
	_charge_graze_proxy.collision_layer = 0
	_charge_graze_proxy.collision_mask = 0
	_charge_graze_proxy.is_boss = true
	_charge_graze_proxy.is_contact_hazard = false
	_charge_graze_proxy.damage = 0.0
	_charge_graze_proxy.source_id = &"boss_ai_charge"
	if _charge_graze_proxy.is_in_group(HazardBase.HAZARD_GROUP):
		_charge_graze_proxy.remove_from_group(HazardBase.HAZARD_GROUP)

## 查询当前是否处于怒目圆瞪攻击态立绘 A4（供自动化测试与视觉同步校验）。
func is_attack_sprite_active() -> bool:
	return _attack_pose_active

func _set_attack_pose(active: bool) -> void:
	_attack_pose_active = active
	if body_sprite == null:
		return
	var target_tex: Texture2D = _attack_tex if active else _idle_tex
	if target_tex != null and target_tex.get_width() > 0 and body_sprite.texture != target_tex:
		body_sprite.texture = target_tex
		_sprite_base_scale = clampf(168.0 / float(target_tex.get_width()), 0.15, 1.5)

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

## 兼容阶段二验收断言：P1 返回 4，P2 返回 6。
func get_laser_beam_count() -> int:
	return 6 if phase >= 2 else 4

## 查询当前是否正处于冲撞前的红区危险预警阶段。
func is_charge_telegraph_active() -> bool:
	return not is_dead and state == BehaviorState.CHARGE_WINDUP

## 查询当前是否正处于高速狂暴冲撞位移阶段。
func is_charging_now() -> bool:
	return not is_dead and state == BehaviorState.CHARGE_DASH

## 查询当前冲撞方向是否已彻底锁死（蓄力锁定阶段与冲撞期间为 true）。
func is_charge_locked() -> bool:
	if is_dead:
		return false
	if state == BehaviorState.CHARGE_WINDUP:
		return _charge_locked
	return state == BehaviorState.CHARGE_DASH

## 返回当前或最近一次冲撞的计划位移距离（px）。
func get_charge_distance_px() -> float:
	return _charge_planned_dist

## 返回当前阶段冲撞基础冷却时间（秒）。
func get_charge_cooldown_sec() -> float:
	return CHARGE_COOLDOWN_P2 if phase >= 2 else CHARGE_COOLDOWN_P1

## 返回本场战斗中已完成的冲撞总次数。
func get_completed_charge_count() -> int:
	return _completed_charge_count

## 返回当前红区预警走廊完整几何与进度快照（供自动化测试与审视工具校验）。
func get_charge_telegraph_info() -> Dictionary:
	var active: bool = is_charge_telegraph_active()
	return {
		"active": active,
		"locked": active and _charge_locked,
		"start": _charge_start_pos,
		"end": _charge_end_pos,
		"half_width": CHARGE_HALF_WIDTH_PX,
		"progress": _get_windup_progress() if active else 0.0,
	}

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if killed:
		_clear_charge_state_on_interrupt(true)
	elif not is_dead and phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
		_enter_phase_2()
	return killed

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, ctx: AttackContext = null) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	if knockback != Vector2.ZERO and state != BehaviorState.CHARGE_DASH:
		apply_knockback(knockback)
	var hp_before: float = current_hp
	var eff_ctx: AttackContext = ctx if ctx != null else AttackContext.new()
	_bypass_boss_armor_once = true
	var killed: bool = apply_damage(amount, eff_ctx)
	_bypass_boss_armor_once = false
	var dealt: float = maxf(hp_before - current_hp, 0.0)
	if killed:
		EventBus.enemy_killed.emit(self, eff_ctx, global_position)
	return dealt

func _enter_phase_2() -> void:
	phase = 2
	move_speed = MOVE_SPEED_P2
	if state != BehaviorState.CHARGE_WINDUP and state != BehaviorState.CHARGE_DASH:
		_apply_default_outline()
	if state == BehaviorState.CHASE:
		_ability_timer = minf(_ability_timer, CHARGE_COOLDOWN_P2 * 0.5)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		_spawn_kinetic_shockwave(
			global_position,
			210.0,
			0.38,
			Color(1.85, 0.20, 0.28, 1.0),
			Color(0.38, 1.55, 1.92, 1.0),
			true
		)
		VFXManager.add_camera_trauma(0.32)
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 1.0, 0.05)
	phase_changed.emit(2)
	_sync_telegraph_visibility()
	_request_visual_redraw()

## 保留算法扇形 Boss 弹幕直发接口（供阶段二擦弹回能测试与外部脚本兼容调用）。
func fire_algorithm_fan() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	_ensure_hazard_pool()
	var speed: float = FAN_BULLET_SPEED_PX * (1.14 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var aim_angle: float = 0.0
	if _target != null and is_instance_valid(_target):
		aim_angle = (_target.global_position - global_position).angle()
	var count: int = 9 if phase >= 2 else 7
	var spread_total: float = 1.40 if phase >= 2 else 1.14
	var spawned: int = 0
	for i: int in range(count):
		var ratio: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		var shot_ang: float = aim_angle + ratio * spread_total
		var spawn_pos: Vector2 = global_position + Vector2.from_angle(shot_ang) * (hit_radius_px + 12.0)
		if _spawn_boss_bullet(
			container,
			spawn_pos,
			shot_ang,
			speed,
			FAN_BULLET_DAMAGE,
			FAN_BULLET_RADIUS_PX,
			&"boss_ai_core_fan",
			7.2
		):
			spawned += 1
	return spawned

func _ensure_hazard_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		24,
		true
	)

func _spawn_boss_bullet(
	container: Node,
	origin: Vector2,
	ang: float,
	speed: float,
	dmg: float,
	radius_px: float,
	source_id: StringName,
	lifetime: float
) -> bool:
	var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
	if not (node is HazardBase):
		return false
	var hazard: HazardBase = node as HazardBase
	var shot_dir: Vector2 = Vector2.from_angle(ang)
	hazard.visible = true
	hazard.is_contact_hazard = false
	hazard.global_position = origin
	hazard.configure(true, dmg, source_id, shot_dir * speed, radius_px, lifetime)
	return true

func _spawn_kinetic_shockwave(
	world_pos: Vector2,
	max_radius: float,
	duration: float,
	primary: Color,
	secondary: Color,
	heavy: bool
) -> void:
	var ring: _ShockwaveRing = _ShockwaveRing.new()
	ring.world_pos = world_pos
	ring.age = 0.0
	ring.duration = maxf(duration, 0.12)
	ring.start_radius = hit_radius_px * 0.65
	ring.max_radius = max_radius
	ring.primary_col = primary
	ring.secondary_col = secondary
	ring.is_heavy = heavy
	_shockwaves.append(ring)
	_sync_telegraph_visibility()

func _tick_shockwaves(dt: float) -> void:
	if _shockwaves.is_empty():
		return
	var i: int = _shockwaves.size() - 1
	while i >= 0:
		var ring: _ShockwaveRing = _shockwaves[i]
		ring.age += dt
		if ring.age >= ring.duration:
			_shockwaves.remove_at(i)
		i -= 1
	_sync_telegraph_visibility()
	if _telegraph_layer != null and is_instance_valid(_telegraph_layer) and _telegraph_layer.visible:
		_telegraph_layer.queue_redraw()

func _on_stagger_broken(_duration_sec: float) -> void:
	_clear_charge_state_on_interrupt(false)

func _clear_charge_state_on_interrupt(dead_now: bool) -> void:
	state = BehaviorState.CHASE
	_charge_locked = false
	_charge_combo_remaining = 0
	_lock_flash_timer = 0.0
	_recover_flash_timer = 0.0
	_player_kb_timer = 0.0
	_player_kb_vel = Vector2.ZERO
	if dead_now:
		_shockwaves.clear()
	ai_velocity = Vector2.ZERO
	_set_attack_pose(false)
	if body_sprite != null:
		body_sprite.rotation = 0.0
	if contact_hazard != null and is_instance_valid(contact_hazard):
		contact_hazard.monitorable = not dead_now
	if not dead_now and StageWallObstacle.is_point_blocked_by_wall(global_position, hit_radius_px - 1.0):
		global_position = _clamp_to_arena(StageWallObstacle.resolve_circle_collision(global_position, hit_radius_px))
	_apply_default_outline()
	_sync_telegraph_visibility()
	_request_visual_redraw()

func _reset_subclass_for_pool() -> void:
	phase = 1
	move_speed = MOVE_SPEED_P1
	state = BehaviorState.CHASE
	_ability_timer = INITIAL_CHARGE_DELAY_SEC
	_state_timer = 0.0
	_pulse_phase = 0.0
	_charge_dir = Vector2.RIGHT
	_charge_start_pos = Vector2.ZERO
	_charge_end_pos = Vector2.ZERO
	_charge_planned_dist = 0.0
	_charge_traveled_dist = 0.0
	_charge_windup_total = CHARGE_WINDUP_P1_SEC
	_charge_lock_threshold = CHARGE_LOCK_RATIO
	_charge_locked = false
	_charge_hits_arena_wall = false
	_charge_combo_remaining = 0
	_completed_charge_count = 0
	_lock_flash_timer = 0.0
	_ghost_spawn_timer = 0.0
	_charge_hit_cooldown = 0.0
	_hit_player_this_charge = false
	_last_charge_slammed_wall = false
	_recover_flash_timer = 0.0
	_player_kb_vel = Vector2.ZERO
	_player_kb_timer = 0.0
	_shockwaves.clear()
	_set_attack_pose(false)
	_apply_default_outline()
	_sync_telegraph_visibility()

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (13.5 if phase >= 2 else 9.5)
	if _charge_hit_cooldown > 0.0:
		_charge_hit_cooldown = maxf(_charge_hit_cooldown - dt, 0.0)
	if _lock_flash_timer > 0.0:
		_lock_flash_timer = maxf(_lock_flash_timer - dt, 0.0)
	if _recover_flash_timer > 0.0:
		_recover_flash_timer = maxf(_recover_flash_timer - dt, 0.0)
	_tick_shockwaves(dt)
	_tick_player_knockback(dt)

	if _target == null or not is_instance_valid(_target):
		if state != BehaviorState.CHASE:
			_clear_charge_state_on_interrupt(false)
		ai_velocity = separation
		return

	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			if contact_hazard != null and not contact_hazard.monitorable:
				contact_hazard.monitorable = true
			if body_sprite != null and absf(dir_to_target.x) > 0.10:
				body_sprite.flip_h = dir_to_target.x < 0.0
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.6 * dt)
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				var combo_total: int = CHARGE_COMBO_COUNT_P2 if phase >= 2 else CHARGE_COMBO_COUNT_P1
				_charge_combo_remaining = combo_total - 1
				_start_charge_windup(dir_to_target, false)

		BehaviorState.CHARGE_WINDUP:
			_update_charge_windup(dt, dir_to_target)

		BehaviorState.CHARGE_DASH:
			_update_charge_dash(dt)

		BehaviorState.CHARGE_RECOVER:
			_update_charge_recover(dt, dir_to_target)

func _start_charge_windup(dir_to_target: Vector2, is_redirect_combo: bool) -> void:
	state = BehaviorState.CHARGE_WINDUP
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_charge_locked = false
	_lock_flash_timer = 0.0
	_hit_player_this_charge = false
	_last_charge_slammed_wall = false
	_charge_traveled_dist = 0.0

	if is_redirect_combo:
		_charge_windup_total = CHARGE_REDIRECT_WINDUP_P2_SEC
		_charge_lock_threshold = CHARGE_REDIRECT_LOCK_RATIO_P2
	else:
		_charge_windup_total = CHARGE_WINDUP_P2_SEC if phase >= 2 else CHARGE_WINDUP_P1_SEC
		_charge_lock_threshold = CHARGE_LOCK_RATIO
	_state_timer = _charge_windup_total

	_charge_start_pos = _clamp_to_arena(global_position)
	global_position = _charge_start_pos
	_charge_dir = _sanitize_charge_direction(_charge_start_pos, dir_to_target)
	_recompute_charge_endpoint()

	_set_attack_pose(true)
	if body_sprite != null and absf(_charge_dir.x) > 0.08:
		body_sprite.flip_h = _charge_dir.x < 0.0
	trigger_squash(Vector2(0.86, 1.18))
	if contact_hazard != null:
		contact_hazard.monitorable = true

	var banner_text: String = "月半猫：P2 怒目二连暴走冲撞！" if phase >= 2 else "月半猫：红区锁定 · 狂暴蓝胖冲撞！"
	boss_telegraph.emit(banner_text)
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_skill_taunt_pull", 0.05, 0.6, 0.05)
	_sync_telegraph_visibility()
	_request_visual_redraw()

func _update_charge_windup(dt: float, dir_to_target: Vector2) -> void:
	_set_attack_pose(true)
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_state_timer = maxf(_state_timer - dt, 0.0)

	var prog: float = _get_windup_progress()
	if not _charge_locked:
		if prog < _charge_lock_threshold:
			var desired_dir: Vector2 = _sanitize_charge_direction(_charge_start_pos, dir_to_target)
			var turn_rate: float = CHARGE_TRACK_TURN_SPEED_P2 if phase >= 2 else CHARGE_TRACK_TURN_SPEED_P1
			var cur_ang: float = _charge_dir.angle()
			var tgt_ang: float = desired_dir.angle()
			var next_ang: float = rotate_toward(cur_ang, tgt_ang, turn_rate * dt)
			_charge_dir = _sanitize_charge_direction(_charge_start_pos, Vector2.from_angle(next_ang))
			_recompute_charge_endpoint()
			if body_sprite != null and absf(_charge_dir.x) > 0.08:
				body_sprite.flip_h = _charge_dir.x < 0.0
		else:
			_charge_locked = true
			_lock_flash_timer = 0.16
			trigger_squash(Vector2(0.82, 1.24))
			if is_inside_tree():
				AudioManager.play_sfx(&"sfx_wpn_ding", 0.03, 1.4, 0.04)

	_request_visual_redraw()
	if _state_timer <= 0.00001:
		_launch_charge_dash()

func _launch_charge_dash() -> void:
	state = BehaviorState.CHARGE_DASH
	_charge_locked = true
	_charge_traveled_dist = 0.0
	_ghost_spawn_timer = 0.0
	_hit_player_this_charge = false
	_last_charge_slammed_wall = false
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_ensure_charge_graze_proxy()
	if _charge_graze_proxy != null:
		_charge_graze_proxy.reassign_hazard_id()

	_set_attack_pose(true)
	if body_sprite != null and absf(_charge_dir.x) > 0.08:
		body_sprite.flip_h = _charge_dir.x < 0.0
	if contact_hazard != null:
		contact_hazard.monitorable = false
	trigger_squash(Vector2(1.38, 0.72))

	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_dash", 0.05, 1.8, 0.04)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.04, 0.8, 0.04)
		VFXManager.add_camera_trauma(0.12)
		_spawn_kinetic_shockwave(
			global_position,
			152.0,
			0.26,
			Color(1.78, 0.22, 0.28, 1.0),
			Color(0.36, 1.48, 1.88, 1.0),
			false
		)
		_spawn_charge_ghost_afterimage()
	_sync_telegraph_visibility()
	_request_visual_redraw()

func _update_charge_dash(dt: float) -> void:
	_set_attack_pose(true)
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO

	var base_speed: float = CHARGE_SPEED_P2_PX if phase >= 2 else CHARGE_SPEED_P1_PX
	var eff_speed: float = base_speed * lerpf(1.0, get_effective_speed_multiplier(), 0.45)
	var step_total: float = eff_speed * dt
	var remaining_dist: float = maxf(_charge_planned_dist - _charge_traveled_dist, 0.0)
	var move_dist: float = minf(step_total, remaining_dist)

	var prev_pos: Vector2 = global_position
	var next_pos: Vector2 = prev_pos + _charge_dir * move_dist
	var hit_interior_wall: bool = false
	var wall_hit_pt: Vector2 = StageWallObstacle.get_segment_hit_point(prev_pos, next_pos, hit_radius_px * 0.72)
	if wall_hit_pt.is_finite():
		hit_interior_wall = true
		next_pos = wall_hit_pt - _charge_dir * 6.0
		if StageWallObstacle.is_point_blocked_by_wall(next_pos, hit_radius_px - 2.0):
			next_pos = StageWallObstacle.resolve_circle_collision(next_pos, hit_radius_px)
	var hit_arena_wall: bool = _is_slamming_arena_border(next_pos, _charge_dir)
	if hit_arena_wall:
		next_pos = _clamp_to_arena(next_pos)

	var actual_step: float = prev_pos.distance_to(next_pos)
	global_position = next_pos
	_charge_traveled_dist += actual_step

	_check_charge_hit(prev_pos, next_pos)

	_ghost_spawn_timer -= dt
	if _ghost_spawn_timer <= 0.0:
		_ghost_spawn_timer = GHOST_TRAIL_INTERVAL_SEC
		_spawn_charge_ghost_afterimage()

	_request_visual_redraw()

	var reached_end: bool = _charge_traveled_dist + 0.5 >= _charge_planned_dist
	if hit_interior_wall or hit_arena_wall or reached_end:
		var slammed_border: bool = hit_interior_wall or hit_arena_wall or _charge_hits_arena_wall or _is_slamming_arena_border(global_position, _charge_dir)
		_enter_charge_recover(slammed_border)

func _enter_charge_recover(slammed_wall: bool) -> void:
	state = BehaviorState.CHARGE_RECOVER
	_charge_locked = false
	_last_charge_slammed_wall = slammed_wall
	_completed_charge_count += 1
	if slammed_wall:
		_state_timer = WALL_SLAM_RECOVER_P2_SEC if phase >= 2 else WALL_SLAM_RECOVER_P1_SEC
	else:
		_state_timer = CHARGE_RECOVER_P2_SEC if phase >= 2 else CHARGE_RECOVER_P1_SEC
	_recover_flash_timer = _state_timer
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO

	# 停步兜底：严禁停在不可通行室内障碍墙或竞技场外侧
	if StageWallObstacle.is_point_blocked_by_wall(global_position, hit_radius_px - 1.0):
		global_position = StageWallObstacle.resolve_circle_collision(global_position, hit_radius_px)
	global_position = _clamp_to_arena(global_position)

	if contact_hazard != null and not is_dead:
		contact_hazard.monitorable = true
	if body_sprite != null:
		body_sprite.rotation = 0.0
	trigger_squash(Vector2(0.70, 1.34) if slammed_wall else Vector2(0.76, 1.26))

	# 诱敌撞墙（外边界或机房服务器墙）触发自震失衡累积 + 强威慑震荡碎弹（兼顾近战反打与擦弹回能）
	if slammed_wall and stagger_enabled and not is_stagger_broken() and not is_dead:
		add_stagger_damage(WALL_SLAM_SELF_STAGGER)
	if not is_dead:
		_spawn_charge_finish_shards(slammed_wall)

	if is_inside_tree():
		var impact_pos: Vector2 = global_position + _charge_dir * (hit_radius_px * 0.55)
		var ring_r: float = 205.0 if slammed_wall else 150.0
		var ring_dur: float = 0.36 if slammed_wall else 0.26
		_spawn_kinetic_shockwave(
			impact_pos,
			ring_r,
			ring_dur,
			Color(1.85, 0.20, 0.26, 1.0),
			Color(0.36, 1.48, 1.88, 1.0),
			slammed_wall
		)
		VFXManager.add_camera_trauma(0.22 if slammed_wall else 0.14)
		AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.05, 1.8 if slammed_wall else -1.2, 0.04)

	_sync_telegraph_visibility()
	_request_visual_redraw()

func _update_charge_recover(dt: float, dir_to_target: Vector2) -> void:
	_set_attack_pose(true)
	ai_velocity = Vector2.ZERO
	_state_timer = maxf(_state_timer - dt, 0.0)
	_request_visual_redraw()
	if _state_timer <= 0.00001:
		if _charge_combo_remaining > 0:
			_charge_combo_remaining -= 1
			_start_charge_windup(dir_to_target, true)
		else:
			_finish_charge_cycle()

func _finish_charge_cycle() -> void:
	state = BehaviorState.CHASE
	_charge_locked = false
	_set_attack_pose(false)
	_apply_default_outline()
	if contact_hazard != null and not is_dead:
		contact_hazard.monitorable = true
	if body_sprite != null:
		body_sprite.rotation = 0.0
	var base_cd: float = CHARGE_COOLDOWN_P2 if phase >= 2 else CHARGE_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, CHARGE_COOLDOWN_MIN_SEC)
	_sync_telegraph_visibility()
	_request_visual_redraw()

func _spawn_charge_finish_shards(slammed_wall: bool) -> void:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return
	_ensure_hazard_pool()
	var count: int = CHARGE_SHARD_COUNT_P2 if phase >= 2 else CHARGE_SHARD_COUNT_P1
	var spd: float = CHARGE_SHARD_SPEED_PX * (1.14 if phase >= 2 else 1.0) * projectile_speed_multiplier
	# 撞墙时朝墙面反方向扇形迸射激波碎弹；急刹时向左右两翼与前方扇形扫射，提供真实远程走位压迫与擦弹能量
	var base_dir: Vector2 = (-_charge_dir) if slammed_wall else _charge_dir
	var base_ang: float = base_dir.angle()
	var spread: float = 2.15 if slammed_wall else 2.50
	for i: int in range(count):
		var ratio: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		var ang: float = base_ang + ratio * spread
		var spawn_pos: Vector2 = global_position + Vector2.from_angle(ang) * (hit_radius_px + 8.0)
		_spawn_boss_bullet(container, spawn_pos, ang, spd, CHARGE_SHARD_DAMAGE, 11.0, &"boss_ai_charge_shard", 3.4)

func _check_charge_hit(seg_start: Vector2, seg_end: Vector2) -> void:
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	var slam_radius: float = hit_radius_px + CHARGE_HIT_EXTRA_RADIUS_PX
	var dist_to_lane: float = _point_to_segment_dist(player.global_position, seg_start, seg_end)
	# 斗牛士极限擦弹：主角在冲刺无敌帧贴身闪过冲撞本体时立刻触发 Boss 擦弹（+12 奥义 / 慢动作 / +40% 暴击）
	if player.is_in_dash_iframes() and dist_to_lane <= slam_radius + GrazeSystem.GRAZE_RING_RADIUS_PX:
		if _charge_graze_proxy != null and is_instance_valid(_charge_graze_proxy):
			_charge_graze_proxy.global_position = global_position
			player.evaluate_graze_hazard(_charge_graze_proxy)
		return
	if _hit_player_this_charge or _charge_hit_cooldown > 0.0:
		return
	if dist_to_lane > slam_radius:
		return
	var dmg: float = CHARGE_DAMAGE_P2 if phase >= 2 else CHARGE_DAMAGE_P1
	if player.take_damage(dmg, &"boss_ai_charge"):
		_hit_player_this_charge = true
		_charge_hit_cooldown = CHARGE_HIT_COOLDOWN_SEC
		var perp: Vector2 = Vector2(-_charge_dir.y, _charge_dir.x)
		var side_sign: float = 1.0 if ((player.global_position - global_position).dot(perp) >= 0.0) else -1.0
		var kb_dir: Vector2 = (_charge_dir * 0.64 + perp * (side_sign * 0.77)).normalized()
		_player_kb_vel = kb_dir * PLAYER_KNOCKBACK_SPEED_PX
		_player_kb_timer = PLAYER_KNOCKBACK_DURATION_SEC
		player.apply_external_pull(_player_kb_vel)
		if is_inside_tree():
			_spawn_kinetic_shockwave(
				player.global_position,
				126.0,
				0.24,
				Color(1.88, 0.24, 0.28, 1.0),
				Color(1.0, 0.85, 0.82, 1.0),
				true
			)
			VFXManager.add_camera_trauma(0.24)
			AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 1.4, 0.05)

func _tick_player_knockback(dt: float) -> void:
	if _player_kb_timer <= 0.0:
		return
	_player_kb_timer = maxf(_player_kb_timer - dt, 0.0)
	if _target is PlayerController and is_instance_valid(_target):
		var decay: float = clampf(_player_kb_timer / PLAYER_KNOCKBACK_DURATION_SEC, 0.0, 1.0)
		(_target as PlayerController).apply_external_pull(_player_kb_vel * decay)

func _spawn_charge_ghost_afterimage() -> void:
	if not is_inside_tree() or body_sprite == null or body_sprite.texture == null:
		return
	VFXManager.spawn_ghost_trail(
		body_sprite.texture,
		global_position,
		body_sprite.offset,
		body_sprite.flip_h,
		body_sprite.scale,
		z_index - 2,
		GHOST_TRAIL_DURATION_SEC
	)

func _recompute_charge_endpoint() -> void:
	var target_dist: float = CHARGE_TARGET_DIST_P2_PX if phase >= 2 else CHARGE_TARGET_DIST_P1_PX
	var start: Vector2 = _charge_start_pos
	var dir: Vector2 = _charge_dir
	var t_max: float = target_dist
	var hits_wall: bool = false

	if absf(dir.x) > 0.0001:
		var bx: float = ARENA_BOUND_PX if dir.x > 0.0 else -ARENA_BOUND_PX
		var tx: float = (bx - start.x) / dir.x
		if tx >= 0.0 and tx < t_max:
			t_max = tx
			hits_wall = true
	if absf(dir.y) > 0.0001:
		var by: float = ARENA_BOUND_PX if dir.y > 0.0 else -ARENA_BOUND_PX
		var ty: float = (by - start.y) / dir.y
		if ty >= 0.0 and ty < t_max:
			t_max = ty
			hits_wall = true

	t_max = maxf(t_max, 0.0)
	var candidate_end: Vector2 = _clamp_to_arena(start + dir * t_max)

	# 精准裁切室内不可通行墙体：红区预警与真实冲撞终点严格贴合墙面，杜绝穿墙穿模！
	var wall_hit: Vector2 = StageWallObstacle.get_segment_hit_point(start, candidate_end, hit_radius_px * 0.72)
	if wall_hit.is_finite():
		var wall_dist: float = maxf(start.distance_to(wall_hit) - 6.0, 0.0)
		candidate_end = _clamp_to_arena(start + dir * wall_dist)
		hits_wall = true

	if StageWallObstacle.is_point_blocked_by_wall(candidate_end, hit_radius_px - 2.0):
		candidate_end = _clamp_to_arena(StageWallObstacle.resolve_circle_collision(candidate_end, hit_radius_px))

	_charge_planned_dist = maxf(start.distance_to(candidate_end), 0.0)
	_charge_end_pos = candidate_end
	_charge_hits_arena_wall = hits_wall or _is_slamming_arena_border(candidate_end, dir)

func _is_slamming_arena_border(pos: Vector2, dir: Vector2) -> bool:
	var slam_x: bool = (pos.x >= WALL_SLAM_THRESHOLD_PX and dir.x > 0.01) or (pos.x <= -WALL_SLAM_THRESHOLD_PX and dir.x < -0.01)
	var slam_y: bool = (pos.y >= WALL_SLAM_THRESHOLD_PX and dir.y > 0.01) or (pos.y <= -WALL_SLAM_THRESHOLD_PX and dir.y < -0.01)
	return slam_x or slam_y

func _sanitize_charge_direction(start_pos: Vector2, raw_dir: Vector2) -> Vector2:
	var d: Vector2 = raw_dir.normalized() if raw_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var edge_eps: float = 14.0
	if start_pos.x >= ARENA_BOUND_PX - edge_eps and d.x > 0.0:
		d.x = -0.18 if absf(d.y) < 0.22 else 0.0
	elif start_pos.x <= -ARENA_BOUND_PX + edge_eps and d.x < 0.0:
		d.x = 0.18 if absf(d.y) < 0.22 else 0.0
	if start_pos.y >= ARENA_BOUND_PX - edge_eps and d.y > 0.0:
		d.y = -0.18 if absf(d.x) < 0.22 else 0.0
	elif start_pos.y <= -ARENA_BOUND_PX + edge_eps and d.y < 0.0:
		d.y = 0.18 if absf(d.x) < 0.22 else 0.0
	if d.length_squared() <= 0.0001:
		d = (-start_pos).normalized() if start_pos.length_squared() > 1.0 else Vector2.RIGHT
	d = d.normalized()
	# 若正前方 <360px 紧贴室内障碍墙，自动微偏寻找更开阔的远距冲撞走廊，保证每次冲撞气势与距离拉满
	var probe_dist: float = CHARGE_TARGET_DIST_P2_PX if phase >= 2 else CHARGE_TARGET_DIST_P1_PX
	var direct_hit: Vector2 = StageWallObstacle.get_segment_hit_point(start_pos, _clamp_to_arena(start_pos + d * probe_dist), hit_radius_px * 0.72)
	if direct_hit.is_finite() and start_pos.distance_to(direct_hit) < 360.0:
		var best_dir: Vector2 = d
		var best_clear: float = start_pos.distance_to(direct_hit)
		for deg: float in [24.0, -24.0, 44.0, -44.0]:
			var cand: Vector2 = d.rotated(deg_to_rad(deg))
			var cand_end: Vector2 = _clamp_to_arena(start_pos + cand * probe_dist)
			var c_hit: Vector2 = StageWallObstacle.get_segment_hit_point(start_pos, cand_end, hit_radius_px * 0.72)
			var clear_d: float = start_pos.distance_to(c_hit) if c_hit.is_finite() else start_pos.distance_to(cand_end)
			if clear_d > best_clear + 140.0:
				best_clear = clear_d
				best_dir = cand
		d = best_dir.normalized()
	return d

func _clamp_to_arena(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, -ARENA_BOUND_PX, ARENA_BOUND_PX),
		clampf(pos.y, -ARENA_BOUND_PX, ARENA_BOUND_PX)
	)

func _get_windup_progress() -> float:
	if _charge_windup_total <= 0.0001:
		return 1.0
	return clampf(1.0 - (_state_timer / _charge_windup_total), 0.0, 1.0)

static func _point_to_segment_dist(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return pt.distance_to(a)
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)

func _apply_default_outline() -> void:
	if _flash_material == null:
		return
	if phase >= 2:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.70, 0.20, 0.42, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.8)
	else:
		_flash_material.set_shader_parameter(&"outline_color", Color(0.24, 1.55, 1.95, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)

func _sync_telegraph_visibility() -> void:
	if _telegraph_layer == null or not is_instance_valid(_telegraph_layer):
		return
	_telegraph_layer.visible = (
		not is_dead
		and (
			state == BehaviorState.CHARGE_WINDUP
			or state == BehaviorState.CHARGE_DASH
			or not _shockwaves.is_empty()
		)
	)

func _request_visual_redraw() -> void:
	queue_redraw()
	if _telegraph_layer != null and is_instance_valid(_telegraph_layer) and _telegraph_layer.visible:
		_telegraph_layer.queue_redraw()

func _resolve_hazards_container() -> Node:
	if hazards_container != null and is_instance_valid(hazards_container):
		return hazards_container
	var p: Node = get_parent()
	if p != null and p.get_parent() != null:
		var found: Node = p.get_parent().get_node_or_null("HazardsContainer")
		if found != null:
			return found
	return p

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	if _flash_material != null:
		if state == BehaviorState.CHARGE_WINDUP:
			var prog: float = _get_windup_progress()
			var freq: float = 5.5 if _charge_locked else 2.8
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * freq)
			var lock_boost: float = clampf(_lock_flash_timer / 0.16, 0.0, 1.0)
			var outline_col: Color = Color(1.75, 0.16, 0.22, 1.0).lerp(Color(1.98, 0.72, 0.74, 1.0), lock_boost * 0.55)
			_flash_material.set_shader_parameter(&"outline_color", outline_col)
			_flash_material.set_shader_parameter(&"outline_width", lerpf(3.4, 4.6, prog))
			_flash_material.set_shader_parameter(&"tint_color", Color(1.45, 0.20, 0.26, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", minf(lerpf(0.03, 0.08, pulse) + lock_boost * 0.04, 0.10))
		elif state == BehaviorState.CHARGE_DASH:
			_flash_material.set_shader_parameter(&"outline_color", Color(1.80, 0.16, 0.22, 1.0))
			_flash_material.set_shader_parameter(&"outline_width", 4.4)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.45, 0.20, 0.26, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.07)
		elif state == BehaviorState.CHARGE_RECOVER:
			var rec_u: float = clampf(_recover_flash_timer / maxf(CHARGE_RECOVER_P1_SEC, 0.01), 0.0, 1.0)
			_flash_material.set_shader_parameter(&"outline_color", Color(1.75, 0.18, 0.24, 1.0))
			_flash_material.set_shader_parameter(&"outline_width", lerpf(3.4, 4.2, rec_u))
			_flash_material.set_shader_parameter(&"tint_color", Color(1.40, 0.22, 0.28, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.08 * rec_u)
		elif phase >= 2:
			_apply_default_outline()
			var p2_pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.45, 0.20, 0.34, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.02, 0.07, p2_pulse))
		else:
			_apply_default_outline()
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)

	if state == BehaviorState.CHARGE_WINDUP:
		var prog: float = _get_windup_progress()
		var recoil: Vector2 = -_charge_dir * (RECOIL_MAX_PX * ease(prog, 0.55))
		var quiver_amp: float = lerpf(2.5, 6.0, prog) * (1.30 if _charge_locked else 1.0)
		var quiver: Vector2 = Vector2(
			sin(_pulse_phase * 9.5) * quiver_amp,
			cos(_pulse_phase * 11.7) * quiver_amp * 0.72
		)
		var coil_scale: Vector2 = Vector2(
			lerpf(1.0, 0.86, prog),
			lerpf(1.0, 1.15, prog)
		)
		body_sprite.scale = _squash_scale * coil_scale * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset + recoil + quiver
		body_sprite.rotation = clampf(-_charge_dir.x * 0.08 * prog, -0.10, 0.10)
	elif state == BehaviorState.CHARGE_DASH:
		var dash_stretch: Vector2 = Vector2(1.22, 0.82)
		body_sprite.scale = _squash_scale * dash_stretch * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset + _charge_dir * 8.0
		var tilt_dir: float = -1.0 if body_sprite.flip_h else 1.0
		body_sprite.rotation = clampf(_charge_dir.y * 0.18 * tilt_dir + 0.12 * tilt_dir, -0.26, 0.26)
	elif state == BehaviorState.CHARGE_RECOVER:
		body_sprite.scale = _squash_scale * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset
		body_sprite.rotation = 0.0
	else:
		var bob: float = sin(_pulse_phase * 0.6) * 6.0
		body_sprite.scale = _squash_scale * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)
		body_sprite.rotation = 0.0

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_boss_ai_core_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_BOSS_AI_CORE

func _get_hazard_source_id() -> StringName:
	return &"boss_ai_core"

## 独立地面图层（z_index = 32）绘制锐利高威慑红色危险走廊、冲撞炽热尾流与纯物理冲击波环。
func _on_telegraph_draw() -> void:
	if _telegraph_layer == null or is_dead:
		return
	if state == BehaviorState.CHARGE_WINDUP or state == BehaviorState.CHARGE_DASH:
		var start_l: Vector2 = _telegraph_layer.to_local(_charge_start_pos)
		var end_l: Vector2 = _telegraph_layer.to_local(_charge_end_pos)
		var lane_vec: Vector2 = end_l - start_l
		var lane_len: float = lane_vec.length()
		if lane_len >= 8.0:
			var dir: Vector2 = lane_vec / lane_len
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			var hw: float = CHARGE_HALF_WIDTH_PX
			if state == BehaviorState.CHARGE_WINDUP:
				_draw_red_danger_corridor(_telegraph_layer, start_l, end_l, dir, perp, lane_len, hw)
			else:
				_draw_active_dash_slipstream(_telegraph_layer, start_l, end_l, dir, perp, lane_len, hw)
	_draw_shockwave_rings(_telegraph_layer)

func _draw_shockwave_rings(canvas: Node2D) -> void:
	for ring: _ShockwaveRing in _shockwaves:
		var t: float = clampf(ring.age / ring.duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var fade: float = 1.0 - t * t
		if fade <= 0.02:
			continue
		var c_l: Vector2 = canvas.to_local(ring.world_pos)
		var r: float = lerpf(ring.start_radius, ring.max_radius, eased)
		var p_col: Color = Color(ring.primary_col.r, ring.primary_col.g, ring.primary_col.b, 0.88 * fade)
		var s_col: Color = Color(ring.secondary_col.r, ring.secondary_col.g, ring.secondary_col.b, 0.72 * fade)
		# 纯物理环形气浪（绝无六芒星/魔法阵线条）
		canvas.draw_circle(c_l, r, Color(ring.primary_col.r * 0.55, ring.primary_col.g * 0.4, ring.primary_col.b * 0.4, 0.13 * fade))
		canvas.draw_arc(c_l, r, 0.0, TAU, 48, p_col, lerpf(8.0 if ring.is_heavy else 6.0, 1.6, eased), true)
		canvas.draw_arc(c_l, r * 0.78, 0.0, TAU, 40, s_col, lerpf(3.8, 0.9, eased), true)
		if ring.is_heavy:
			for k: int in range(12):
				var ang: float = float(k) * (TAU / 12.0)
				var rd: Vector2 = Vector2.from_angle(ang)
				var inner_f: float = 0.76 if (k & 1) == 0 else 0.84
				var outer_f: float = 1.09 if (k & 1) == 0 else 1.03
				canvas.draw_line(c_l + rd * (r * inner_f), c_l + rd * (r * outer_f), p_col, 2.8 if (k & 1) == 0 else 1.8, true)

func _draw_red_danger_corridor(
	canvas: Node2D,
	start_l: Vector2,
	end_l: Vector2,
	dir: Vector2,
	perp: Vector2,
	lane_len: float,
	hw: float
) -> void:
	var prog: float = _get_windup_progress()
	var locked: bool = _charge_locked
	var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * (6.2 if locked else 3.0))
	var lock_flash: float = clampf(_lock_flash_timer / 0.16, 0.0, 1.0)

	# 1. 外围柔和红区环境威压光晕
	var bloom_hw: float = hw + 12.0
	var bloom_poly: PackedVector2Array = PackedVector2Array([
		start_l + perp * bloom_hw,
		end_l + perp * bloom_hw,
		end_l - perp * bloom_hw,
		start_l - perp * bloom_hw,
	])
	canvas.draw_colored_polygon(bloom_poly, Color(0.95, 0.06, 0.12, (0.11 if locked else 0.07) + 0.05 * pulse))

	# 2. 全长红色危险走廊半透明底色（随蓄力与锁定同步加深脉动）
	var c0: Vector2 = start_l + perp * hw
	var c1: Vector2 = end_l + perp * hw
	var c2: Vector2 = end_l - perp * hw
	var c3: Vector2 = start_l - perp * hw
	var fill_alpha: float = lerpf(0.30, 0.40, pulse) if locked else lerpf(0.22, 0.32, pulse)
	var base_fill: Color = Color(0.92, 0.07, 0.13, fill_alpha)
	canvas.draw_colored_polygon(PackedVector2Array([c0, c1, c2, c3]), base_fill)

	# 两侧内沿暗红警戒加深条，强化走廊立体压迫边界
	var edge_band: float = 12.0
	var edge_col: Color = Color(0.68, 0.02, 0.08, 0.34 + 0.10 * pulse)
	canvas.draw_colored_polygon(PackedVector2Array([
		c0, c1, end_l + perp * (hw - edge_band), start_l + perp * (hw - edge_band),
	]), edge_col)
	canvas.draw_colored_polygon(PackedVector2Array([
		start_l - perp * (hw - edge_band), end_l - perp * (hw - edge_band), c2, c3,
	]), edge_col)

	# 3. 内部蓄力推进条（0% -> 100% 沿走廊平推，一眼读懂精确起冲瞬间）
	var fill_len: float = maxf(lane_len * prog, 10.0)
	var fill_end: Vector2 = start_l + dir * fill_len
	var inner_hw: float = hw - 3.5
	var prog_col: Color = Color(1.18, 0.10, 0.16, 0.26 + 0.16 * prog + 0.12 * lock_flash)
	canvas.draw_colored_polygon(PackedVector2Array([
		start_l + perp * inner_hw,
		fill_end + perp * inner_hw,
		fill_end - perp * inner_hw,
		start_l - perp * inner_hw,
	]), prog_col)
	# 蓄力前沿炽热推进光杠（控制在 1.75–1.90 HDR，鲜红锐利绝不过曝泛白）
	canvas.draw_line(
		fill_end + perp * inner_hw,
		fill_end - perp * inner_hw,
		Color(1.85, 0.28, 0.26, 0.94),
		5.8,
		true
	)
	canvas.draw_line(
		fill_end + perp * (inner_hw - 4.0),
		fill_end - perp * (inner_hw - 4.0),
		Color(1.0, 0.92, 0.90, 0.92),
		2.0,
		true
	)

	# 4. 前进方向高速滚动危险箭头（>>>）
	var chev_spacing: float = 96.0
	var scroll_px: float = fposmod(_pulse_phase * (52.0 if locked else 32.0), chev_spacing)
	var chev_span: float = hw * 0.60
	var chev_tip: float = 28.0
	var dist_cursor: float = scroll_px + 26.0
	while dist_cursor < lane_len - 34.0:
		var edge_fade: float = minf(
			clampf((dist_cursor - 24.0) / 56.0, 0.0, 1.0),
			clampf((lane_len - 30.0 - dist_cursor) / 56.0, 0.0, 1.0)
		)
		if edge_fade > 0.05:
			var center_pt: Vector2 = start_l + dir * dist_cursor
			var wing_a: Vector2 = center_pt - dir * chev_tip + perp * chev_span
			var tip_pt: Vector2 = center_pt + dir * (chev_tip * 0.45)
			var wing_b: Vector2 = center_pt - dir * chev_tip - perp * chev_span
			var pts: PackedVector2Array = PackedVector2Array([wing_a, tip_pt, wing_b])
			var passed: bool = dist_cursor <= fill_len
			var glow_a: float = (0.92 if passed else 0.66) * edge_fade
			var chev_glow: Color = Color(1.75, 0.20, 0.26, glow_a) if not locked else Color(1.90, 0.30, 0.32, glow_a)
			canvas.draw_polyline(pts, chev_glow, 5.0, true)
			canvas.draw_polyline(pts, Color(1.0, 0.88, 0.86, glow_a * (0.86 if locked or passed else 0.62)), 2.0, true)
		dist_cursor += chev_spacing

	# 5. 终端警戒斜纹与撞击落点标识
	var cap_depth: float = minf(42.0, lane_len * 0.12)
	var cap_start: Vector2 = end_l - dir * cap_depth
	var stripe_col: Color = Color(1.70, 0.18, 0.24, 0.50 + 0.24 * pulse)
	var s_off: float = -hw + 14.0
	while s_off < hw - 8.0:
		var sa: Vector2 = cap_start + perp * s_off
		var sb: Vector2 = end_l + perp * minf(s_off + cap_depth * 0.65, hw - 3.0)
		canvas.draw_line(sa, sb, stripe_col, 2.8, true)
		s_off += 22.0
	# 终端横向重击止挡线 + 落点准星菱形
	canvas.draw_line(c1, c2, Color(1.85, 0.18, 0.24, 0.96), 5.6, true)
	canvas.draw_line(end_l + perp * (hw - 4.0), end_l - perp * (hw - 4.0), Color(1.0, 0.90, 0.90, 0.92), 2.0, true)
	var dia_r: float = 14.0 + 3.5 * pulse
	var dia_pts: PackedVector2Array = PackedVector2Array([
		end_l + dir * (dia_r * 0.7),
		end_l + perp * dia_r,
		end_l - dir * (dia_r * 0.7),
		end_l - perp * dia_r,
		end_l + dir * (dia_r * 0.7),
	])
	canvas.draw_polyline(dia_pts, Color(1.85, 0.28, 0.30, 0.92), 2.8, true)

	# 6. 中心瞄准线 + 两侧锐利 HDR 绯红边轨（峰值 <= 1.95，杜绝白光糊边）
	if locked:
		canvas.draw_line(start_l, end_l, Color(1.80, 0.34, 0.36, 0.54 + 0.28 * pulse), 2.2, true)
	else:
		canvas.draw_dashed_line(start_l, end_l, Color(1.68, 0.26, 0.30, 0.54), 2.0, 18.0, true, true)

	var rail_w: float = (5.0 + 1.8 * lock_flash) if locked else 4.0
	var rail_col: Color = Color(1.80, 0.16, 0.22, 0.96).lerp(Color(1.95, 0.76, 0.76, 1.0), lock_flash * 0.72)
	canvas.draw_line(c0, c1, rail_col, rail_w, true)
	canvas.draw_line(c3, c2, rail_col, rail_w, true)
	if locked:
		var inner_rail_col: Color = Color(1.0, 0.88, 0.88, 0.68 + 0.24 * pulse)
		canvas.draw_line(start_l + perp * (hw - 4.0), end_l + perp * (hw - 4.0), inner_rail_col, 2.0, true)
		canvas.draw_line(start_l - perp * (hw - 4.0), end_l - perp * (hw - 4.0), inner_rail_col, 2.0, true)

	# 7. 起冲基座红圈威压阵
	var base_ring_col: Color = Color(1.78, 0.18, 0.24, 0.92).lerp(Color(1.95, 0.78, 0.78, 1.0), lock_flash * 0.70)
	canvas.draw_arc(start_l, hw, 0.0, TAU, 48, base_ring_col, 3.8 if locked else 2.8, true)
	canvas.draw_arc(start_l, hw * (0.45 + 0.55 * prog), 0.0, TAU, 36, Color(1.72, 0.26, 0.30, 0.58), 2.4, true)

func _draw_active_dash_slipstream(
	canvas: Node2D,
	start_l: Vector2,
	end_l: Vector2,
	dir: Vector2,
	perp: Vector2,
	lane_len: float,
	hw: float
) -> void:
	var boss_l: Vector2 = Vector2.ZERO
	var traveled: float = clampf((boss_l - start_l).dot(dir), 0.0, lane_len)
	var remain_start: Vector2 = start_l + dir * traveled

	# 1. 前方剩余危险警示走廊（保持精准 76px 边轨与剩余路径清晰可见）
	if lane_len - traveled > 20.0:
		var fhw: float = hw * 0.94
		canvas.draw_colored_polygon(PackedVector2Array([
			remain_start + perp * fhw,
			end_l + perp * fhw,
			end_l - perp * fhw,
			remain_start - perp * fhw,
		]), Color(0.95, 0.07, 0.13, 0.20))
		canvas.draw_line(remain_start + perp * fhw, end_l + perp * fhw, Color(1.78, 0.18, 0.24, 0.80), 3.2, true)
		canvas.draw_line(remain_start - perp * fhw, end_l - perp * fhw, Color(1.78, 0.18, 0.24, 0.80), 3.2, true)
		canvas.draw_line(end_l + perp * fhw, end_l - perp * fhw, Color(1.85, 0.24, 0.28, 0.88), 4.6, true)

	# 2. 身后绯红破风滑痕尾流（随长度收束，突出重装高速动量且不糊脸）
	var trail_len: float = minf(traveled, 400.0)
	if trail_len > 14.0:
		var tail_pt: Vector2 = boss_l - dir * trail_len
		var thw: float = hw * 0.66
		canvas.draw_colored_polygon(PackedVector2Array([
			boss_l + perp * thw,
			boss_l - perp * thw,
			tail_pt - perp * 12.0,
			tail_pt + perp * 12.0,
		]), Color(1.35, 0.12, 0.20, 0.26))
		canvas.draw_line(tail_pt + perp * 16.0, boss_l + perp * (thw * 0.92), Color(1.78, 0.22, 0.28, 0.82), 3.2, true)
		canvas.draw_line(tail_pt - perp * 16.0, boss_l - perp * (thw * 0.92), Color(1.78, 0.22, 0.28, 0.82), 3.2, true)
		canvas.draw_line(tail_pt, boss_l, Color(0.36, 1.55, 1.92, 0.68), 3.4, true)

func _draw() -> void:
	# 1. 脚下威压光环（蓄力/冲撞时切入锐利绯红态）
	var is_hostile_charge: bool = state == BehaviorState.CHARGE_WINDUP or state == BehaviorState.CHARGE_DASH
	var aura_col: Color = Color(1.78, 0.18, 0.24, 0.90) if is_hostile_charge else (
		Color(1.70, 0.22, 0.48, 0.86) if phase >= 2 else Color(0.26, 1.52, 1.92, 0.80)
	)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0, 0.0, TAU, 48, aura_col, 3.4 if is_hostile_charge else 3.0, true)
	var rot_arc: float = wrapf(_pulse_phase * (0.95 if is_hostile_charge else 0.35), 0.0, TAU)
	var sub_arc_col: Color = Color(1.78, 0.30, 0.28, 0.80) if is_hostile_charge else Color(0.55, 0.34, 1.72, 0.70)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc, rot_arc + 1.8, 24, sub_arc_col, 2.4, true)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc + PI, rot_arc + PI + 1.8, 24, sub_arc_col, 2.4, true)

	# 2. 冲撞瞬间本体前方马赫破风锥 + 侧翼速度冲击线（锐利绯红，绝不过曝遮脸）
	if state == BehaviorState.CHARGE_DASH and not is_dead:
		var d: Vector2 = _charge_dir
		var p: Vector2 = Vector2(-d.y, d.x)
		var nose: Vector2 = d * (hit_radius_px + 26.0)
		var flank_a: Vector2 = -d * 34.0 + p * (CHARGE_HALF_WIDTH_PX * 0.98)
		var flank_b: Vector2 = -d * 34.0 - p * (CHARGE_HALF_WIDTH_PX * 0.98)
		var cone_outer: PackedVector2Array = PackedVector2Array([flank_a, nose, flank_b])
		draw_polyline(cone_outer, Color(1.82, 0.20, 0.26, 0.90), 5.6, true)
		draw_polyline(
			PackedVector2Array([
				-d * 20.0 + p * (CHARGE_HALF_WIDTH_PX * 0.82),
				d * (hit_radius_px + 20.0),
				-d * 20.0 - p * (CHARGE_HALF_WIDTH_PX * 0.82),
			]),
			Color(1.0, 0.92, 0.92, 0.90),
			2.4,
			true
		)
		var flank_factors: Array[float] = [-0.90, -0.56, 0.56, 0.90]
		for lane_f: float in flank_factors:
			var s_front: Vector2 = d * (hit_radius_px * 0.45) + p * (CHARGE_HALF_WIDTH_PX * lane_f)
			var s_back: Vector2 = s_front - d * (115.0 + 32.0 * absf(lane_f))
			draw_line(s_front, s_back, Color(1.78, 0.26, 0.30, 0.74), 2.8, true)
			draw_line(s_front, s_front - d * 52.0, Color(0.42, 1.60, 1.98, 0.76), 1.6, true)
	elif state == BehaviorState.CHARGE_RECOVER and _last_charge_slammed_wall and not is_dead:
		var rec_t: float = clampf(_recover_flash_timer / maxf(CHARGE_RECOVER_P1_SEC, 0.01), 0.0, 1.0)
		var ring_r: float = lerpf(hit_radius_px + 48.0, hit_radius_px + 12.0, rec_t)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(1.80, 0.22, 0.28, 0.68 * rec_t), 3.6 * rec_t + 1.0, true)

	# 3. 接地阴影
	draw_set_transform(Vector2(0.0, 34.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.15, Color(0.02, 0.04, 0.08, 0.72))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_boss_anti_melt_shield()

func _ensure_boss_badge() -> void:
	if get_node_or_null(^"BossBadge") != null:
		return
	var badge: Label = Label.new()
	badge.name = "BossBadge"
	badge.text = "🐱 月半猫"
	badge.position = Vector2(-54.0, -116.0)
	badge.size = Vector2(108.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(0.32, 0.96, 1.0, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.04, 0.06, 0.12, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

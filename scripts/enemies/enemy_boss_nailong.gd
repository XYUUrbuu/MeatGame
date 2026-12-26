class_name EnemyBossNailong
extends EnemyBase
## 第一关终局 Boss：《暴走奶龙 · 摸鱼大帝》
##
## 特色双形态立绘切换：
## - 常态/追击：使用 BOSS1.png 无白边抠图（spr_boss_nailong_idle.png）；
## - 蓄力/施技期间：实时切换为 BOSS2.png 魔性大笑攻击态无白边抠图（spr_boss_nailong_attack.png）；
## 两阶段（<=50% HP 进入 P2 狂笑暴走）三大招牌独特机制：
## - 招式 A（摸鱼双旋火球龙卷）：双向逆旋金红火球风车弹幕 + 终结热浪环（is_boss = true，擦弹 +12 能量）；
## - 招式 B（吃货旋风吸盘 → 暴食分裂弹）：0.95s 引力旋涡向心吸附（可用冲刺挣脱），随后喷出巨型暴食弹在半空分裂成 6 枚 Boss 子弹；
## - 招式 C（天降陨石连跳 + 灼热熔岩池）：腾空跃起连续重砸 3/5 处落点，留下持续 3.8s 灼热熔岩池与十字火球。

const BOSS_DISPLAY_NAME: String = "暴走奶龙 · 摸鱼大帝"
const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 1.95
const ABILITY_COOLDOWN_P2: float = 1.35

const LAUGH_WINDUP_SEC: float = 0.52
const LAUGH_WAVE_INTERVAL_SEC: float = 0.24
const LAUGH_WAVE_COUNT_P1: int = 5
const LAUGH_WAVE_COUNT_P2: int = 7
const LAUGH_BULLET_SPEED_PX: float = 285.0
const LAUGH_BULLET_RADIUS_PX: float = 13.0
const LAUGH_BULLET_DAMAGE: float = 26.0

const VORTEX_WINDUP_SEC: float = 0.95
const VORTEX_RADIUS_PX: float = 380.0
const VORTEX_PULL_SPEED_PX: float = 135.0
const SPLIT_VOLLEY_DURATION_SEC: float = 1.15
const SPLIT_ORB_SPEED_PX: float = 250.0
const SPLIT_ORB_FUSE_SEC: float = 0.62
const SPLIT_ORB_RADIUS_PX: float = 22.0
const SPLIT_ORB_DAMAGE: float = 30.0
const SPLIT_CHILD_COUNT: int = 6

const METEOR_WINDUP_SEC: float = 0.85
const METEOR_JUMP_INTERVAL_SEC: float = 0.34
const METEOR_RADIUS_PX: float = 92.0
const METEOR_DAMAGE: float = 34.0
const MAGMA_POOL_DURATION_SEC: float = 3.80
const MAGMA_POOL_TICK_SEC: float = 0.55
const MAGMA_POOL_DAMAGE: float = 16.0

enum BehaviorState {
	CHASE = 0,
	LAUGH_WINDUP = 1,
	LAUGH_FIRING = 2,
	BELLY_WINDUP = 3,   # 吃货引力大吸盘蓄力
	BELLY_LUNGE = 4,    # 喷射暴食分裂巨弹
	STOMP_WINDUP = 5,   # 天降陨石连跳 + 熔岩池
}

class _SplitOrb extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var fuse: float = 0.62
	var max_fuse: float = 0.62
	var hit_player: bool = false

class _MagmaPool extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 84.0
	var remaining: float = 3.80
	var max_duration: float = 3.80
	var burn_tick: float = 0.0

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var locked_dir: Vector2 = Vector2.RIGHT

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _attack_pose_active: bool = false
var _ability_timer: float = 1.25
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _laugh_waves_left: int = 0
var _laugh_angle_cw: float = 0.0
var _laugh_angle_ccw: float = 0.0
var _split_orbs: Array[_SplitOrb] = []
var _magma_pools: Array[_MagmaPool] = []
var _stomp_targets: Array[Vector2] = []
var _stomp_next_index: int = 0
var _stomp_slam_timer: float = 0.0
var _leap_height_px: float = 0.0
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 13800.0
	move_speed = 98.0
	contact_damage = 46.0
	hit_radius_px = 56.0
	separation_radius_px = 115.0
	separation_strength = 40.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	_idle_tex = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
	_attack_tex = PlaceholderArtEnemiesExt.get_boss_nailong_attack_texture()
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(204.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 1.28, 0.16, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)
	_set_attack_pose(false)
	_ensure_boss_badge()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

## 返回当前是否正处于 BOSS2.png 攻击态贴图（供自动化测试断言）。
func is_attack_sprite_active() -> bool:
	return _attack_pose_active

## 返回当前活跃的灼热熔岩池数量（供测试与 HUD 观测）。
func get_active_magma_pool_count() -> int:
	return _magma_pools.size()

## 返回当前飞行中的暴食分裂巨弹数量（供测试观测）。
func get_active_split_orb_count() -> int:
	return _split_orbs.size()

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if not killed and not is_dead and phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
		_enter_phase_2()
	return killed

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, ctx: AttackContext = null) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	if knockback != Vector2.ZERO:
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
	move_speed = 118.0
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(2.35, 0.28, 0.62, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.0)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.35, 1.75, 0.24, 1.0), 1.65)
		VFXManager.add_camera_trauma(0.32)
	phase_changed.emit(2)
	queue_redraw()

## 发射一波双向逆旋火球龙卷 Boss 弹幕（is_boss = true，冲刺擦弹 +12 奥义能量）。
func fire_laugh_ring() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	_ensure_hazard_pool()
	var arms: int = 6 if phase >= 2 else 5
	var speed_fast: float = LAUGH_BULLET_SPEED_PX * (1.16 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var speed_slow: float = speed_fast * 0.76
	var spawned: int = 0
	for i: int in range(arms):
		var base_step: float = TAU * float(i) / float(arms)
		# 顺时针高速火球臂
		if _spawn_boss_bullet(container, global_position, _laugh_angle_cw + base_step, speed_fast, LAUGH_BULLET_DAMAGE, LAUGH_BULLET_RADIUS_PX, &"boss_nailong_vortex_cw", 6.8):
			spawned += 1
		# 逆时针中速火球臂（交织成双旋风车弹幕）
		if _spawn_boss_bullet(container, global_position, _laugh_angle_ccw + base_step + 0.35, speed_slow, LAUGH_BULLET_DAMAGE, LAUGH_BULLET_RADIUS_PX - 1.0, &"boss_nailong_vortex_ccw", 7.4):
			spawned += 1
	_laugh_angle_cw = wrapf(_laugh_angle_cw + (0.38 if phase >= 2 else 0.30), 0.0, TAU)
	_laugh_angle_ccw = wrapf(_laugh_angle_ccw - (0.34 if phase >= 2 else 0.26), 0.0, TAU)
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
	hazard.global_position = origin + shot_dir * 26.0
	hazard.configure(true, dmg, source_id, shot_dir * speed, radius_px, lifetime)
	return true

func _set_attack_pose(active: bool) -> void:
	_attack_pose_active = active
	if body_sprite == null:
		return
	var target_tex: Texture2D = _attack_tex if active else _idle_tex
	if target_tex != null and target_tex.get_width() > 0 and body_sprite.texture != target_tex:
		body_sprite.texture = target_tex
		_sprite_base_scale = clampf(204.0 / float(target_tex.get_width()), 0.15, 1.5)

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (11.5 if phase >= 2 else 7.5)
	_tick_split_orbs(dt)
	_tick_magma_pools(dt)
	if _leap_height_px > 0.0 and state != BehaviorState.STOMP_WINDUP:
		_leap_height_px = maxf(_leap_height_px - 420.0 * dt, 0.0)

	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.5 * dt)
			if body_sprite != null and absf(dir_to_target.x) > 0.08:
				body_sprite.flip_h = dir_to_target.x < 0.0
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.LAUGH_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.LAUGH_FIRING
				_laugh_waves_left = LAUGH_WAVE_COUNT_P2 if phase >= 2 else LAUGH_WAVE_COUNT_P1
				_state_timer = 0.0

		BehaviorState.LAUGH_FIRING:
			_set_attack_pose(true)
			ai_velocity = dir_to_target * (move_speed * 0.22)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				fire_laugh_ring()
				trigger_squash(Vector2(1.22, 0.82))
				_laugh_waves_left -= 1
				if _laugh_waves_left <= 0:
					if is_inside_tree():
						VFXManager.spawn_aura_pulse(global_position, 155.0, Color(2.35, 1.68, 0.22, 0.92), Color(2.30, 0.34, 0.42, 0.84), 0.34)
					_finish_attack()
				else:
					_state_timer = LAUGH_WAVE_INTERVAL_SEC * (0.86 if phase >= 2 else 1.0)

		BehaviorState.BELLY_WINDUP:
			# 吃货旋风吸盘：温和向心引力牵引主角（冲刺可轻松挣脱）
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_apply_gluttony_suction(dt)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.BELLY_LUNGE
				_state_timer = SPLIT_VOLLEY_DURATION_SEC
				_launch_split_orbs(dir_to_target)
				trigger_squash(Vector2(1.36, 0.72))
				if is_inside_tree():
					VFXManager.spawn_aura_pulse(global_position, 130.0, Color(2.40, 1.80, 0.24, 0.92), Color(2.30, 0.30, 0.65, 0.88), 0.32)
					VFXManager.add_camera_trauma(0.18)
				queue_redraw()

		BehaviorState.BELLY_LUNGE:
			_set_attack_pose(true)
			ai_velocity = -dir_to_target * (move_speed * 0.25)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_finish_attack()

		BehaviorState.STOMP_WINDUP:
			# 天降陨石连跳：先蓄力腾空，再依次重砸每个落点并留下持续灼热熔岩池
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			if _stomp_next_index == 0 and _state_timer > 0.0:
				_state_timer = maxf(_state_timer - dt, 0.0)
				var lift_prog: float = clampf(1.0 - (_state_timer / METEOR_WINDUP_SEC), 0.0, 1.0)
				_leap_height_px = sin(lift_prog * PI * 0.5) * 95.0
				queue_redraw()
				if _state_timer <= 0.00001:
					_detonate_single_meteor(0)
					_stomp_next_index = 1
					_stomp_slam_timer = METEOR_JUMP_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)
			else:
				_stomp_slam_timer = maxf(_stomp_slam_timer - dt, 0.0)
				var jump_prog: float = clampf(_stomp_slam_timer / maxf(METEOR_JUMP_INTERVAL_SEC, 0.05), 0.0, 1.0)
				_leap_height_px = sin(jump_prog * PI) * 82.0
				queue_redraw()
				if _stomp_slam_timer <= 0.00001:
					if _stomp_next_index < _stomp_targets.size():
						_detonate_single_meteor(_stomp_next_index)
						_stomp_next_index += 1
						_stomp_slam_timer = METEOR_JUMP_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)
					else:
						_leap_height_px = 0.0
						if phase >= 2:
							summon_requested.emit(global_position, 3)
						_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	locked_dir = dir_to_target
	ai_velocity = Vector2.ZERO
	_set_attack_pose(true)
	trigger_squash(Vector2(1.26, 0.78))

	match idx:
		0:
			state = BehaviorState.LAUGH_WINDUP
			_state_timer = LAUGH_WINDUP_SEC
			_laugh_angle_cw = dir_to_target.angle()
			_laugh_angle_ccw = dir_to_target.angle() + PI * 0.25
			boss_telegraph.emit("暴走奶龙：摸鱼双旋火球龙卷！")
		1:
			state = BehaviorState.BELLY_WINDUP
			_state_timer = VORTEX_WINDUP_SEC
			boss_telegraph.emit("暴走奶龙：吃货旋风吸盘 → 暴食分裂弹！")
		_:
			state = BehaviorState.STOMP_WINDUP
			_state_timer = METEOR_WINDUP_SEC
			_stomp_next_index = 0
			_stomp_slam_timer = 0.0
			_plan_meteor_targets()
			boss_telegraph.emit("暴走奶龙：天降陨石连跳 + 灼热熔岩池！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	_set_attack_pose(false)
	_leap_height_px = 0.0
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	_stomp_targets.clear()
	_stomp_next_index = 0
	queue_redraw()

func _apply_gluttony_suction(dt: float) -> void:
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var p: PlayerController = _target as PlayerController
	if p.is_dashing:
		return
	var to_boss: Vector2 = global_position - p.global_position
	var dist: float = to_boss.length()
	if dist <= hit_radius_px + 28.0 or dist > VORTEX_RADIUS_PX:
		return
	var strength: float = lerpf(1.0, 0.35, clampf(dist / VORTEX_RADIUS_PX, 0.0, 1.0))
	var pull_spd: float = VORTEX_PULL_SPEED_PX * (1.18 if phase >= 2 else 1.0) * strength
	p.global_position += (to_boss / dist) * pull_spd * dt

func _launch_split_orbs(dir_to_target: Vector2) -> void:
	var count: int = 5 if phase >= 2 else 3
	var spread: float = 1.24 if phase >= 2 else 0.88
	var base_ang: float = dir_to_target.angle()
	var spd: float = SPLIT_ORB_SPEED_PX * (1.12 if phase >= 2 else 1.0) * projectile_speed_multiplier
	for i: int in range(count):
		var frac: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		var ang: float = base_ang + frac * spread
		var orb: _SplitOrb = _SplitOrb.new()
		orb.pos = global_position + Vector2.from_angle(ang) * (hit_radius_px + 18.0)
		orb.vel = Vector2.from_angle(ang) * spd
		orb.fuse = SPLIT_ORB_FUSE_SEC + absf(frac) * 0.22
		orb.max_fuse = orb.fuse
		_split_orbs.append(orb)

func _tick_split_orbs(dt: float) -> void:
	if _split_orbs.is_empty():
		return
	var container: Node = _resolve_hazards_container()
	var i: int = _split_orbs.size() - 1
	while i >= 0:
		var orb: _SplitOrb = _split_orbs[i]
		orb.pos += orb.vel * dt
		orb.vel *= maxf(1.0 - 0.55 * dt, 0.4)
		orb.fuse -= dt
		if not orb.hit_player and _target is PlayerController and is_instance_valid(_target):
			var p: PlayerController = _target as PlayerController
			if p.global_position.distance_to(orb.pos) <= SPLIT_ORB_RADIUS_PX + 14.0:
				orb.hit_player = p.take_damage(SPLIT_ORB_DAMAGE, &"boss_nailong_split_orb")
		if orb.fuse <= 0.0:
			_detonate_split_orb(orb, container)
			_split_orbs.remove_at(i)
		i -= 1
	queue_redraw()

func _detonate_split_orb(orb: _SplitOrb, container: Node) -> void:
	if is_inside_tree():
		VFXManager.spawn_hit_spark(orb.pos, Color(2.40, 1.72, 0.26, 1.0), 1.35)
		VFXManager.spawn_aura_pulse(orb.pos, 72.0, Color(2.35, 1.65, 0.20, 0.90), Color(2.25, 0.28, 0.65, 0.85), 0.28)
	if container == null or not is_instance_valid(container):
		return
	_ensure_hazard_pool()
	var sub_count: int = SPLIT_CHILD_COUNT + (2 if phase >= 2 else 0)
	var base_ang: float = _rng.randf_range(0.0, TAU)
	var sub_spd: float = 235.0 * projectile_speed_multiplier
	for k: int in range(sub_count):
		var ang: float = base_ang + (TAU * float(k) / float(sub_count))
		_spawn_boss_bullet(container, orb.pos, ang, sub_spd, LAUGH_BULLET_DAMAGE * 0.85, 11.0, &"boss_nailong_split_sub", 5.8)

func _plan_meteor_targets() -> void:
	_stomp_targets.clear()
	var center: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	var count: int = 5 if phase >= 2 else 3
	for i: int in range(count):
		if i == 0:
			_stomp_targets.append(center)
		else:
			var ang: float = (TAU * float(i - 1) / float(maxi(count - 1, 1))) + _rng.randf_range(-0.28, 0.28)
			var r: float = _rng.randf_range(125.0, 235.0)
			var p: Vector2 = center + Vector2.from_angle(ang) * r
			p.x = clampf(p.x, -1240.0, 1240.0)
			p.y = clampf(p.y, -1240.0, 1240.0)
			_stomp_targets.append(p)

func _detonate_single_meteor(idx: int) -> void:
	if idx < 0 or idx >= _stomp_targets.size():
		return
	var pos: Vector2 = _stomp_targets[idx]
	var next_boss_pos: Vector2 = global_position.lerp(pos, 0.42)
	if StageWallObstacle.is_point_blocked_by_wall(next_boss_pos, hit_radius_px):
		next_boss_pos = StageWallObstacle.resolve_circle_collision(next_boss_pos, hit_radius_px)
	global_position = next_boss_pos
	trigger_squash(Vector2(1.42, 0.66))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(pos, Color(2.40, 1.55, 0.20, 1.0), 1.50)
		VFXManager.spawn_aura_pulse(pos, METEOR_RADIUS_PX, Color(2.40, 1.60, 0.22, 0.92), Color(2.35, 0.30, 0.32, 0.86), 0.36)
		VFXManager.add_camera_trauma(0.22)
	if _target is PlayerController and is_instance_valid(_target):
		var p: PlayerController = _target as PlayerController
		if p.global_position.distance_to(pos) <= METEOR_RADIUS_PX + 8.0:
			p.take_damage(METEOR_DAMAGE, &"boss_nailong_meteor")

	# 留下持续灼热熔岩池
	var pool: _MagmaPool = _MagmaPool.new()
	pool.pos = pos
	pool.radius = METEOR_RADIUS_PX * 0.88
	pool.remaining = MAGMA_POOL_DURATION_SEC
	pool.max_duration = MAGMA_POOL_DURATION_SEC
	pool.burn_tick = 0.28
	_magma_pools.append(pool)

	# 每个陨石落点释放十字 Boss 弹
	var container: Node = _resolve_hazards_container()
	if container != null and is_instance_valid(container):
		_ensure_hazard_pool()
		var rot_off: float = float(idx) * (PI * 0.25)
		for k: int in range(4):
			_spawn_boss_bullet(container, pos, rot_off + float(k) * (PI * 0.5), 255.0 * projectile_speed_multiplier, LAUGH_BULLET_DAMAGE * 0.9, 12.0, &"boss_nailong_meteor_cross", 5.5)

func _tick_magma_pools(dt: float) -> void:
	if _magma_pools.is_empty():
		return
	var i: int = _magma_pools.size() - 1
	while i >= 0:
		var pool: _MagmaPool = _magma_pools[i]
		pool.remaining -= dt
		if pool.burn_tick > 0.0:
			pool.burn_tick = maxf(pool.burn_tick - dt, 0.0)
		if pool.burn_tick <= 0.0 and _target is PlayerController and is_instance_valid(_target):
			var p: PlayerController = _target as PlayerController
			if not p.is_dashing and p.global_position.distance_to(pool.pos) <= pool.radius:
				if p.take_damage(MAGMA_POOL_DAMAGE, &"boss_nailong_magma"):
					pool.burn_tick = MAGMA_POOL_TICK_SEC
		if pool.remaining <= 0.0:
			_magma_pools.remove_at(i)
		i -= 1
	queue_redraw()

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
		if _attack_pose_active:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.8)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.35, 1.65, 0.22, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.08, 0.34, pulse))
		elif phase >= 2:
			var p2_pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.25, 0.32, 0.52, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.06, 0.22, p2_pulse))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_pulse_phase * (1.2 if _attack_pose_active else 0.55)) * (6.0 if _attack_pose_active else 4.0)
	var leap_scale: float = 1.0 + (_leap_height_px / 95.0) * 0.22
	body_sprite.scale = _squash_scale * (_sprite_base_scale * leap_scale)
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob - _leap_height_px)

func _get_default_placeholder_texture() -> Texture2D:
	return _idle_tex if _idle_tex != null else PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()

func _get_drop_in_art_path() -> String:
	return ""

func _get_hazard_source_id() -> StringName:
	return &"boss_nailong"

func _draw() -> void:
	# 1. 持续灼热熔岩池（世界坐标转局部坐标）
	for pool: _MagmaPool in _magma_pools:
		var lp: Vector2 = to_local(pool.pos)
		var alpha_k: float = clampf(pool.remaining / minf(pool.max_duration, 0.75), 0.0, 1.0)
		var boil: float = 0.5 + 0.5 * sin(_pulse_phase * 1.4 + pool.pos.x * 0.03)
		draw_circle(lp, pool.radius, Color(0.88, 0.20, 0.08, 0.34 * alpha_k))
		draw_circle(lp, pool.radius * (0.64 + 0.08 * boil), Color(1.0, 0.56, 0.12, 0.32 * alpha_k))
		draw_arc(lp, pool.radius, 0.0, TAU, 36, Color(2.30, 0.88, 0.18, 0.86 * alpha_k), 3.0, true)
		draw_arc(lp, pool.radius * 0.52, _pulse_phase * 0.6, _pulse_phase * 0.6 + 2.2, 18, Color(2.40, 1.65, 0.34, 0.72 * alpha_k), 2.2, true)

	# 2. 飞行中的暴食分裂巨弹
	for orb: _SplitOrb in _split_orbs:
		var olp: Vector2 = to_local(orb.pos)
		var fuse_prog: float = clampf(1.0 - (orb.fuse / maxf(orb.max_fuse, 0.05)), 0.0, 1.0)
		var r_now: float = SPLIT_ORB_RADIUS_PX * (1.0 + 0.35 * fuse_prog)
		draw_circle(olp, r_now * 1.45, Color(2.20, 0.85, 0.18, 0.28 + 0.22 * fuse_prog))
		draw_circle(olp, r_now, Color(2.40, 1.52, 0.22, 0.94))
		draw_circle(olp, r_now * 0.52, Color(1.0, 0.96, 0.82, 0.98))
		draw_arc(olp, r_now * 1.25, 0.0, TAU, 24, Color(2.35, 0.28, 0.62, 0.92), 2.6, true)

	# 3. 脚下 Boss 威压光环
	var aura_col: Color = Color(2.35, 0.32, 0.72, 0.90) if phase >= 2 else Color(2.25, 1.72, 0.22, 0.85)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0, 0.0, TAU, 48, aura_col, 3.4, true)

	# 4. 吃货旋风吸盘可视化引力场
	if state == BehaviorState.BELLY_WINDUP and not is_dead:
		var prog: float = clampf(1.0 - (_state_timer / VORTEX_WINDUP_SEC), 0.0, 1.0)
		draw_circle(Vector2.ZERO, VORTEX_RADIUS_PX, Color(1.0, 0.68, 0.14, 0.08 + 0.08 * prog))
		draw_arc(Vector2.ZERO, VORTEX_RADIUS_PX, 0.0, TAU, 56, Color(2.35, 1.65, 0.22, 0.62 + 0.30 * prog), 3.0, true)
		for ring_i: int in range(3):
			var phase_r: float = fposmod(1.0 - (_pulse_phase * 0.18 + float(ring_i) * 0.33), 1.0)
			var rr: float = lerpf(72.0, VORTEX_RADIUS_PX, phase_r)
			var a0: float = _pulse_phase * 0.8 + float(ring_i) * 2.1
			draw_arc(Vector2.ZERO, rr, a0, a0 + 1.9, 24, Color(2.40, 1.80, 0.30, 0.72 * (1.0 - phase_r)), 2.8, true)
			draw_arc(Vector2.ZERO, rr, a0 + PI, a0 + PI + 1.9, 24, Color(2.35, 0.42, 0.66, 0.68 * (1.0 - phase_r)), 2.4, true)

	# 5. 天降陨石连跳落点预警圈（未砸落点清晰高亮，下一个落点双环标红）
	if state == BehaviorState.STOMP_WINDUP and not is_dead:
		for t_idx: int in range(_stomp_next_index, _stomp_targets.size()):
			var lp: Vector2 = to_local(_stomp_targets[t_idx])
			var is_next: bool = (t_idx == _stomp_next_index)
			var fill_a: float = 0.28 if is_next else 0.12
			draw_circle(lp, METEOR_RADIUS_PX, Color(1.0, 0.56, 0.12, fill_a))
			draw_arc(lp, METEOR_RADIUS_PX, 0.0, TAU, 36, Color(2.40, 1.60, 0.20, 0.96 if is_next else 0.58), 3.4 if is_next else 2.2, true)
			if is_next:
				var shrink: float = clampf(_state_timer / METEOR_WINDUP_SEC, 0.08, 1.0) if t_idx == 0 else clampf(_stomp_slam_timer / METEOR_JUMP_INTERVAL_SEC, 0.08, 1.0)
				draw_arc(lp, METEOR_RADIUS_PX * shrink, 0.0, TAU, 32, Color(2.40, 0.26, 0.40, 0.96), 2.8, true)

	var shadow_scale: float = clampf(1.15 - (_leap_height_px / 95.0) * 0.42, 0.65, 1.15)
	draw_set_transform(Vector2(0.0, 38.0), 0.0, Vector2(shadow_scale, 0.44 * shadow_scale))
	draw_circle(Vector2.ZERO, hit_radius_px, Color(0.02, 0.03, 0.06, 0.72))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_boss_anti_melt_shield()

func _ensure_boss_badge() -> void:
	if get_node_or_null(^"BossBadge") != null:
		return
	var badge: Label = Label.new()
	badge.name = "BossBadge"
	badge.text = "🦖 奶龙 BOSS"
	badge.position = Vector2(-58.0, -104.0)
	badge.size = Vector2(116.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.26, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.10, 0.04, 0.02, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

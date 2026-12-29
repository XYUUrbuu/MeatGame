class_name EnemyBossAICore
extends EnemyBase
## 第二关终局 Boss：《月半猫 · 蓝胖大帝》
##
## 两阶段（<=50% HP 进入 P2 过载）三大专属机制（常态为戴黑框眼镜 A2，蓄力/施技切换怒目圆瞪 A4）：
## - 招式 A（全图蓝光网格封锁）：以主角为中心展开横纵交错的霓虹激光走廊网格（留出清晰安全方格），0.90s 扫瞄预警后瞬爆；
## - 招式 B（胖猫棱镜卫星阵 · 交叉合围）：在主角周身部署 3/4 枚浮游棱镜节点，拉出瞄准激光线并从多方向同步齐射 Boss 交叉弹幕；
## - 招式 C（吃货黑洞引力 + 404 无人机群）：释放缓慢追踪的暗紫黑洞奇点（温和牵引并周期脉冲 6 向 Boss 弹）同时召唤 404 无人机群。

const BOSS_DISPLAY_NAME: String = "月半猫 · 蓝胖大帝"
const ART_PATH_BOSS_AI_CORE: String = "res://assets/art/spr_enemy_boss_ai_core.png"

const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 2.00
const ABILITY_COOLDOWN_P2: float = 1.40

const GRID_WINDUP_SEC: float = 0.90
const GRID_FIRING_SEC: float = 0.65
const GRID_HALF_SPAN_PX: float = 680.0
const GRID_LANE_SPACING_PX: float = 215.0
const GRID_LANE_HALF_WIDTH_PX: float = 17.0
const GRID_DAMAGE: float = 28.0

const PRISM_WINDUP_SEC: float = 0.68
const PRISM_WAVE_INTERVAL_SEC: float = 0.44
const PRISM_WAVE_COUNT_P1: int = 2
const PRISM_WAVE_COUNT_P2: int = 3
const PRISM_ORBIT_RADIUS_PX: float = 285.0
const FAN_BULLET_SPEED_PX: float = 290.0
const FAN_BULLET_RADIUS_PX: float = 13.0
const FAN_BULLET_DAMAGE: float = 25.0

const SWARM_WINDUP_SEC: float = 0.62
const SINGULARITY_LIFETIME_SEC: float = 4.20
const SINGULARITY_PULSE_INTERVAL_SEC: float = 0.78
const SINGULARITY_PULL_RADIUS_PX: float = 260.0
const SINGULARITY_PULL_SPEED_PX: float = 95.0

enum BehaviorState {
	CHASE = 0,
	LASER_WINDUP = 1,   # 全图防火墙网格预警
	LASER_FIRING = 2,   # 防火墙网格瞬间引爆
	FAN_WINDUP = 3,     # 浮游棱镜卫星展开瞄准
	FAN_FIRING = 4,     # 棱镜卫星多方向交叉齐射
	SWARM_WINDUP = 5,   # 算法奇点黑洞 + 404 无人机群
}

class _GridLane extends RefCounted:
	var is_horizontal: bool = true
	var world_coord: float = 0.0
	var center_anchor: Vector2 = Vector2.ZERO

class _OrbitalPrism extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var aim_angle: float = 0.0

class _SingularityOrb extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var remaining: float = 4.20
	var pulse_timer: float = 0.65
	var spin: float = 0.0

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var laser_base_angle: float = 0.0

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _attack_pose_active: bool = false
var _ability_timer: float = 1.30
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _grid_lanes: Array[_GridLane] = []
var _grid_waves_left: int = 0
var _grid_hit_cooldown: float = 0.0
var _orbital_prisms: Array[_OrbitalPrism] = []
var _fan_waves_left: int = 0
var _singularities: Array[_SingularityOrb] = []
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 17200.0
	move_speed = 90.0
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
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(168.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(0.24, 1.92, 2.35, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)
	_set_attack_pose(false)
	_ensure_boss_badge()

## 查询当前是否处于超频暴走攻击态立绘（供自动化测试与视觉同步校验）。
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

## 返回当前防火墙激光网格线总数（P1: 4 条 = 2横2纵；P2: 6 条 = 3横3纵）。
func get_laser_beam_count() -> int:
	return 6 if phase >= 2 else 4

## 返回当前部署中的浮游棱镜卫星数量（供测试观测）。
func get_active_prism_count() -> int:
	return _orbital_prisms.size()

## 返回当前活跃的算法黑洞奇点数量（供测试观测）。
func get_active_singularity_count() -> int:
	return _singularities.size()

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
	move_speed = 110.0
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 0.24, 2.35, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.2)
	trigger_squash(Vector2(1.34, 0.74))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.42, 1.85, 2.45, 1.0), 1.6)
		VFXManager.add_camera_trauma(0.32)
	phase_changed.emit(2)
	queue_redraw()

## 浮游棱镜卫星交叉合围火力齐射（未部署棱镜时直接由本体发射算法追踪扇形弹，保证所有测试入口兼容）。
func fire_algorithm_fan() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	_ensure_hazard_pool()
	var speed: float = FAN_BULLET_SPEED_PX * (1.14 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var spawned: int = 0
	if not _orbital_prisms.is_empty():
		var shots_per_prism: int = 3
		var fan_spread: float = 0.42
		for prism: _OrbitalPrism in _orbital_prisms:
			if _target != null and is_instance_valid(_target):
				prism.aim_angle = (_target.global_position - prism.pos).angle()
			for j: int in range(shots_per_prism):
				var off: float = (float(j) / float(shots_per_prism - 1) - 0.5) * fan_spread
				if _spawn_boss_bullet(container, prism.pos, prism.aim_angle + off, speed, FAN_BULLET_DAMAGE, FAN_BULLET_RADIUS_PX, &"boss_ai_prism_crossfire", 6.5):
					spawned += 1
			if is_inside_tree():
				VFXManager.spawn_hit_spark(prism.pos, Color(0.32, 1.95, 2.45, 1.0), 0.9)
		return spawned

	var aim_angle: float = 0.0
	if _target != null and is_instance_valid(_target):
		aim_angle = (_target.global_position - global_position).angle()
	var count: int = 9 if phase >= 2 else 7
	var spread_total: float = 1.40 if phase >= 2 else 1.14
	for i: int in range(count):
		var ratio: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		var shot_ang: float = aim_angle + ratio * spread_total
		if _spawn_boss_bullet(container, global_position + Vector2.from_angle(shot_ang) * (hit_radius_px + 12.0), shot_ang, speed, FAN_BULLET_DAMAGE, FAN_BULLET_RADIUS_PX, &"boss_ai_core_fan", 7.2):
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

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (12.0 if phase >= 2 else 8.0)
	if _grid_hit_cooldown > 0.0:
		_grid_hit_cooldown = maxf(_grid_hit_cooldown - dt, 0.0)
	_tick_singularities(dt)

	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT
	if body_sprite != null and absf(dir_to_target.x) > 0.12:
		body_sprite.flip_h = dir_to_target.x < 0.0

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.2 * dt)
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.LASER_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.LASER_FIRING
				_state_timer = GRID_FIRING_SEC
				if is_inside_tree():
					VFXManager.add_camera_trauma(0.20)
				queue_redraw()

		BehaviorState.LASER_FIRING:
			ai_velocity = Vector2.ZERO
			_check_grid_hits()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_grid_waves_left -= 1
				if _grid_waves_left > 0:
					_plan_firewall_grid(true)
					state = BehaviorState.LASER_WINDUP
					_state_timer = GRID_WINDUP_SEC * 0.78
					queue_redraw()
				else:
					_grid_lanes.clear()
					_finish_attack()

		BehaviorState.FAN_WINDUP:
			ai_velocity = Vector2.ZERO
			_update_prism_aims()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.FAN_FIRING
				_fan_waves_left = PRISM_WAVE_COUNT_P2 if phase >= 2 else PRISM_WAVE_COUNT_P1
				_state_timer = 0.0

		BehaviorState.FAN_FIRING:
			ai_velocity = dir_to_target * (move_speed * 0.24)
			_update_prism_aims()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				fire_algorithm_fan()
				trigger_squash(Vector2(1.18, 0.86))
				_fan_waves_left -= 1
				if _fan_waves_left <= 0:
					_orbital_prisms.clear()
					_finish_attack()
				else:
					_state_timer = PRISM_WAVE_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)

		BehaviorState.SWARM_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_spawn_singularity_orb(dir_to_target)
				var drone_count: int = 5 if phase >= 2 else 3
				summon_requested.emit(global_position, drone_count)
				if is_inside_tree():
					VFXManager.spawn_hit_spark(global_position, Color(0.68, 0.36, 2.45, 1.0), 1.4)
				_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	ai_velocity = Vector2.ZERO
	_set_attack_pose(true)
	trigger_squash(Vector2(1.22, 0.82))

	match idx:
		0:
			state = BehaviorState.LASER_WINDUP
			_state_timer = GRID_WINDUP_SEC
			_grid_waves_left = 2 if phase >= 2 else 1
			_plan_firewall_grid(false)
			boss_telegraph.emit("月半猫：全图蓝光网格封锁！")
		1:
			state = BehaviorState.FAN_WINDUP
			_state_timer = PRISM_WINDUP_SEC
			_deploy_orbital_prisms()
			boss_telegraph.emit("月半猫：胖猫棱镜阵 · 交叉合围！")
		_:
			state = BehaviorState.SWARM_WINDUP
			_state_timer = SWARM_WINDUP_SEC
			boss_telegraph.emit("月半猫：吃货黑洞引力 + 404 无人机群！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	_set_attack_pose(false)
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	_grid_lanes.clear()
	_orbital_prisms.clear()
	queue_redraw()

func _plan_firewall_grid(shifted: bool) -> void:
	_grid_lanes.clear()
	var anchor: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	var per_axis: int = 3 if phase >= 2 else 2
	var shift_px: float = GRID_LANE_SPACING_PX * 0.5 if shifted else 0.0
	for i: int in range(per_axis):
		var offset: float = (float(i) - float(per_axis - 1) * 0.5) * GRID_LANE_SPACING_PX + shift_px
		var h_lane: _GridLane = _GridLane.new()
		h_lane.is_horizontal = true
		h_lane.world_coord = anchor.y + offset
		h_lane.center_anchor = anchor
		_grid_lanes.append(h_lane)

		var v_lane: _GridLane = _GridLane.new()
		v_lane.is_horizontal = false
		v_lane.world_coord = anchor.x + offset
		v_lane.center_anchor = anchor
		_grid_lanes.append(v_lane)

func _check_grid_hits() -> void:
	if _grid_hit_cooldown > 0.0 or not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var p: PlayerController = _target as PlayerController
	for lane: _GridLane in _grid_lanes:
		var hit: bool = false
		if lane.is_horizontal:
			hit = absf(p.global_position.y - lane.world_coord) <= GRID_LANE_HALF_WIDTH_PX + 10.0 and absf(p.global_position.x - lane.center_anchor.x) <= GRID_HALF_SPAN_PX
		else:
			hit = absf(p.global_position.x - lane.world_coord) <= GRID_LANE_HALF_WIDTH_PX + 10.0 and absf(p.global_position.y - lane.center_anchor.y) <= GRID_HALF_SPAN_PX
		if hit:
			if p.take_damage(GRID_DAMAGE, &"boss_ai_firewall_grid"):
				_grid_hit_cooldown = 0.45
			break

func _deploy_orbital_prisms() -> void:
	_orbital_prisms.clear()
	var center: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	var count: int = 4 if phase >= 2 else 3
	var start_ang: float = _rng.randf_range(0.0, TAU)
	for i: int in range(count):
		var ang: float = start_ang + (TAU * float(i) / float(count))
		var prism: _OrbitalPrism = _OrbitalPrism.new()
		prism.pos = center + Vector2.from_angle(ang) * PRISM_ORBIT_RADIUS_PX
		prism.pos.x = clampf(prism.pos.x, -1240.0, 1240.0)
		prism.pos.y = clampf(prism.pos.y, -1240.0, 1240.0)
		prism.aim_angle = (center - prism.pos).angle()
		_orbital_prisms.append(prism)

func _update_prism_aims() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	for prism: _OrbitalPrism in _orbital_prisms:
		prism.aim_angle = (_target.global_position - prism.pos).angle()

func _spawn_singularity_orb(dir_to_target: Vector2) -> void:
	var orb: _SingularityOrb = _SingularityOrb.new()
	orb.pos = global_position + dir_to_target * (hit_radius_px + 20.0)
	orb.vel = dir_to_target * 96.0
	orb.remaining = SINGULARITY_LIFETIME_SEC
	orb.pulse_timer = 0.55
	_singularities.append(orb)

func _tick_singularities(dt: float) -> void:
	if _singularities.is_empty():
		return
	var container: Node = _resolve_hazards_container()
	var i: int = _singularities.size() - 1
	while i >= 0:
		var s: _SingularityOrb = _singularities[i]
		s.remaining -= dt
		s.spin += dt * 4.6
		if _target != null and is_instance_valid(_target):
			var to_p: Vector2 = _target.global_position - s.pos
			var dist: float = to_p.length()
			if dist > 20.0:
				s.vel = s.vel.move_toward((to_p / dist) * 86.0, 120.0 * dt)
			if _target is PlayerController and dist > 26.0 and dist <= SINGULARITY_PULL_RADIUS_PX:
				var pc: PlayerController = _target as PlayerController
				if not pc.is_dashing:
					pc.global_position -= (to_p / dist) * SINGULARITY_PULL_SPEED_PX * dt
		s.pos += s.vel * dt
		s.pulse_timer -= dt
		if s.pulse_timer <= 0.0:
			s.pulse_timer = SINGULARITY_PULSE_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)
			if container != null and is_instance_valid(container):
				_ensure_hazard_pool()
				var rays: int = 8 if phase >= 2 else 6
				for r_i: int in range(rays):
					var ang: float = s.spin + (TAU * float(r_i) / float(rays))
					_spawn_boss_bullet(container, s.pos, ang, 225.0 * projectile_speed_multiplier, FAN_BULLET_DAMAGE * 0.85, 11.0, &"boss_ai_singularity", 5.2)
		if s.remaining <= 0.0:
			_singularities.remove_at(i)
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
		if state == BehaviorState.LASER_WINDUP or state == BehaviorState.FAN_WINDUP or state == BehaviorState.SWARM_WINDUP:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.8)
			_flash_material.set_shader_parameter(&"tint_color", Color(0.35, 1.95, 2.45, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.16, 0.65, pulse))
		elif phase >= 2:
			var p2_pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.95, 0.24, 2.25, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.08, 0.24, p2_pulse))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_pulse_phase * 0.6) * 6.0
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_boss_ai_core_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_BOSS_AI_CORE

func _get_hazard_source_id() -> StringName:
	return &"boss_ai_core"

func _draw() -> void:
	# 1. 脚下赛博青紫威压光环
	var aura_col: Color = Color(1.95, 0.28, 2.35, 0.90) if phase >= 2 else Color(0.28, 1.85, 2.35, 0.82)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0, 0.0, TAU, 48, aura_col, 3.2, true)
	var rot_arc: float = wrapf(_pulse_phase * 0.35, 0.0, TAU)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc, rot_arc + 1.8, 24, Color(0.65, 0.38, 2.10, 0.72), 2.4, true)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc + PI, rot_arc + PI + 1.8, 24, Color(0.65, 0.38, 2.10, 0.72), 2.4, true)

	# 2. 活跃算法黑洞奇点
	for s: _SingularityOrb in _singularities:
		var slp: Vector2 = to_local(s.pos)
		draw_circle(slp, SINGULARITY_PULL_RADIUS_PX, Color(0.46, 0.14, 0.88, 0.07))
		draw_arc(slp, SINGULARITY_PULL_RADIUS_PX * 0.72, s.spin, s.spin + 2.4, 24, Color(0.76, 0.34, 2.30, 0.56), 2.2, true)
		draw_circle(slp, 32.0, Color(0.04, 0.02, 0.10, 0.94))
		draw_arc(slp, 34.0, 0.0, TAU, 28, Color(0.32, 1.95, 2.45, 0.96), 3.4, true)
		draw_arc(slp, 22.0, -s.spin * 1.4, -s.spin * 1.4 + 2.6, 20, Color(2.20, 0.30, 1.85, 0.90), 2.6, true)

	# 3. 全图防火墙网格预警 / 引爆
	if (state == BehaviorState.LASER_WINDUP or state == BehaviorState.LASER_FIRING) and not is_dead:
		var is_firing: bool = state == BehaviorState.LASER_FIRING
		var prog: float = clampf(1.0 - (_state_timer / GRID_WINDUP_SEC), 0.0, 1.0) if not is_firing else 1.0
		for lane: _GridLane in _grid_lanes:
			var a_w: Vector2 = Vector2.ZERO
			var b_w: Vector2 = Vector2.ZERO
			if lane.is_horizontal:
				a_w = Vector2(lane.center_anchor.x - GRID_HALF_SPAN_PX, lane.world_coord)
				b_w = Vector2(lane.center_anchor.x + GRID_HALF_SPAN_PX, lane.world_coord)
			else:
				a_w = Vector2(lane.world_coord, lane.center_anchor.y - GRID_HALF_SPAN_PX)
				b_w = Vector2(lane.world_coord, lane.center_anchor.y + GRID_HALF_SPAN_PX)
			var a_l: Vector2 = to_local(a_w)
			var b_l: Vector2 = to_local(b_w)
			if is_firing:
				var outer_c: Color = Color(1.95, 0.22, 1.65, 0.52) if phase >= 2 else Color(0.24, 1.85, 2.40, 0.52)
				draw_line(a_l, b_l, outer_c, GRID_LANE_HALF_WIDTH_PX * 2.1, true)
				draw_line(a_l, b_l, Color(2.45, 0.34, 0.56, 0.96), GRID_LANE_HALF_WIDTH_PX * 0.92, true)
				draw_line(a_l, b_l, Color(1.0, 0.98, 1.0, 0.96), 4.2, true)
			else:
				draw_line(a_l, b_l, Color(2.25, 0.22, 0.42, 0.14 + 0.14 * prog), GRID_LANE_HALF_WIDTH_PX * 1.9, true)
				draw_dashed_line(a_l, b_l, Color(2.35, 0.32, 0.48, 0.58 + 0.40 * prog), 3.0, 18.0, true, true)

	# 4. 浮游棱镜卫星与交叉瞄准线
	if (state == BehaviorState.FAN_WINDUP or state == BehaviorState.FAN_FIRING) and not is_dead:
		for prism: _OrbitalPrism in _orbital_prisms:
			var plp: Vector2 = to_local(prism.pos)
			var aim_dir: Vector2 = Vector2.from_angle(prism.aim_angle)
			draw_dashed_line(plp, plp + aim_dir * 420.0, Color(0.32, 1.95, 2.45, 0.65), 2.4, 14.0, true, true)
			var pts: PackedVector2Array = PackedVector2Array([
				plp + Vector2(0.0, -22.0),
				plp + Vector2(18.0, 0.0),
				plp + Vector2(0.0, 22.0),
				plp + Vector2(-18.0, 0.0),
			])
			draw_colored_polygon(pts, Color(0.12, 0.26, 0.48, 0.94))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.36, 2.10, 2.45, 0.98), 3.0, true)
			draw_circle(plp, 7.0, Color(2.35, 0.38, 1.85, 0.96))

	# 接地阴影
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
	badge.position = Vector2(-54.0, -98.0)
	badge.size = Vector2(108.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(0.32, 0.96, 1.0, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.04, 0.06, 0.12, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

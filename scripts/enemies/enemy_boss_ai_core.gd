class_name EnemyBossAICore
extends EnemyBase
## 第二关终局 Boss：《AI 降本增效核心》
##
## 两阶段（<=50% HP 进入 P2 过载）三招式循环：
## - 招式 A（十字降本激光）：0.85s 红色细线预警后发射 4 向（P2 为 6 向）缓慢旋转激光束，持续 1.6s；
## - 招式 B（算法追踪弹幕）：向主角扇形发射多波青紫色 HDR Boss 弹（is_boss = true，冲刺擦弹 +12 奥义能量）；
## - 招式 C（优化无人机群）：在周围召唤 3 只（P2 为 5 只）404 自爆弹窗无人机向主角俯冲。

const BOSS_DISPLAY_NAME: String = "AI 降本增效核心"
const ART_PATH_BOSS_AI_CORE: String = "res://assets/art/spr_enemy_boss_ai_core.png"

const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 2.00
const ABILITY_COOLDOWN_P2: float = 1.40

const LASER_WINDUP_SEC: float = 0.85
const LASER_DURATION_SEC: float = 1.60
const LASER_LENGTH_PX: float = 780.0
const LASER_HALF_WIDTH_PX: float = 16.0
const LASER_DAMAGE: float = 28.0
const LASER_ROT_SPEED_P1: float = 0.52
const LASER_ROT_SPEED_P2: float = 0.76

const FAN_WINDUP_SEC: float = 0.45
const FAN_WAVE_INTERVAL_SEC: float = 0.36
const FAN_WAVE_COUNT_P1: int = 3
const FAN_WAVE_COUNT_P2: int = 4
const FAN_BULLET_SPEED_PX: float = 290.0
const FAN_BULLET_RADIUS_PX: float = 13.0
const FAN_BULLET_DAMAGE: float = 25.0

const SWARM_WINDUP_SEC: float = 0.60

enum BehaviorState {
	CHASE = 0,
	LASER_WINDUP = 1,
	LASER_FIRING = 2,
	FAN_WINDUP = 3,
	FAN_FIRING = 4,
	SWARM_WINDUP = 5,
}

## Boss 切换阶段时发出（1 -> 2）。
signal phase_changed(new_phase: int)
## Boss 释放大招预警时发出（供 HUD 播报）。
signal boss_telegraph(label: String)
## Boss 请求召唤 404 自爆无人机群助阵时发出。
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var laser_base_angle: float = 0.0

var _ability_timer: float = 1.30
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _fan_waves_left: int = 0
var _laser_hit_cooldown: float = 0.0
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 16800.0
	move_speed = 90.0
	contact_damage = 44.0
	hit_radius_px = 54.0
	separation_radius_px = 115.0
	separation_strength = 40.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and body_sprite.texture != null and body_sprite.texture.get_width() > 0:
		_sprite_base_scale = clampf(152.0 / float(body_sprite.texture.get_width()), 0.35, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(0.24, 1.92, 2.35, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.6)
	_ensure_boss_badge()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

func get_laser_beam_count() -> int:
	return 6 if phase >= 2 else 4

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if not killed and not is_dead and phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
		_enter_phase_2()
	return killed

## 供自动化测试或脚本直接扣血的便捷入口（自动处理击退、P2 过载切换与致死击杀事件）。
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
		VFXManager.add_camera_trauma(0.45)
	phase_changed.emit(2)
	queue_redraw()

## 供实战与自动化测试直接发射一波青紫色算法追踪扇形 Boss 弹幕（is_boss = true，擦弹 +12 奥义能量）。
func fire_algorithm_fan() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null:
		return 0
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		24,
		true
	)
	var aim_angle: float = 0.0
	if _target != null and is_instance_valid(_target):
		aim_angle = (_target.global_position - global_position).angle()
	var count: int = 9 if phase >= 2 else 7
	var spread_total: float = 1.45 if phase >= 2 else 1.18
	var speed: float = FAN_BULLET_SPEED_PX * (1.15 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var spawned: int = 0
	for i: int in range(count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var ratio: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		var shot_ang: float = aim_angle + ratio * spread_total
		var shot_dir: Vector2 = Vector2.from_angle(shot_ang)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 14.0)
		hazard.configure(true, FAN_BULLET_DAMAGE, &"boss_ai_core_fan", shot_dir * speed, FAN_BULLET_RADIUS_PX, 7.5)
		spawned += 1
	return spawned

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (12.0 if phase >= 2 else 8.0)
	if _laser_hit_cooldown > 0.0:
		_laser_hit_cooldown = maxf(_laser_hit_cooldown - dt, 0.0)
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.2 * dt)
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.LASER_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.LASER_FIRING
				_state_timer = LASER_DURATION_SEC
				if is_inside_tree():
					VFXManager.add_camera_trauma(0.24)
				queue_redraw()

		BehaviorState.LASER_FIRING:
			ai_velocity = Vector2.ZERO
			var rot_spd: float = LASER_ROT_SPEED_P2 if phase >= 2 else LASER_ROT_SPEED_P1
			laser_base_angle = wrapf(laser_base_angle + rot_spd * dt, 0.0, TAU)
			_check_laser_hits()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_finish_attack()

		BehaviorState.FAN_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.FAN_FIRING
				_fan_waves_left = FAN_WAVE_COUNT_P2 if phase >= 2 else FAN_WAVE_COUNT_P1
				_state_timer = 0.0

		BehaviorState.FAN_FIRING:
			ai_velocity = dir_to_target * (move_speed * 0.28)
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				fire_algorithm_fan()
				trigger_squash(Vector2(1.18, 0.86))
				_fan_waves_left -= 1
				if _fan_waves_left <= 0:
					_finish_attack()
				else:
					_state_timer = FAN_WAVE_INTERVAL_SEC * (0.86 if phase >= 2 else 1.0)

		BehaviorState.SWARM_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				var drone_count: int = 5 if phase >= 2 else 3
				summon_requested.emit(global_position, drone_count)
				if is_inside_tree():
					VFXManager.spawn_hit_spark(global_position, Color(0.32, 1.95, 2.45, 1.0), 1.3)
				_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	ai_velocity = Vector2.ZERO
	trigger_squash(Vector2(1.22, 0.82))

	match idx:
		0:
			state = BehaviorState.LASER_WINDUP
			_state_timer = LASER_WINDUP_SEC
			laser_base_angle = dir_to_target.angle() + (PI / float(get_laser_beam_count()))
			boss_telegraph.emit("Boss 施放：十字降本激光！" if phase == 1 else "Boss 施放：六向过载降本激光！")
		1:
			state = BehaviorState.FAN_WINDUP
			_state_timer = FAN_WINDUP_SEC
			boss_telegraph.emit("Boss 施放：算法追踪弹幕！")
		_:
			state = BehaviorState.SWARM_WINDUP
			_state_timer = SWARM_WINDUP_SEC
			boss_telegraph.emit("Boss 施放：优化无人机群！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	queue_redraw()

func _check_laser_hits() -> void:
	if _laser_hit_cooldown > 0.0 or not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var p: PlayerController = _target as PlayerController
	var beam_count: int = get_laser_beam_count()
	for i: int in range(beam_count):
		var ang: float = laser_base_angle + (TAU * float(i) / float(beam_count))
		var end_pt: Vector2 = global_position + Vector2.from_angle(ang) * LASER_LENGTH_PX
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p.global_position, global_position, end_pt)
		if closest.distance_to(p.global_position) <= LASER_HALF_WIDTH_PX + 12.0:
			if p.take_damage(LASER_DAMAGE, &"boss_ai_core_laser"):
				_laser_hit_cooldown = 0.45
			break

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
	# 脚下赛博青紫威压光环
	var aura_col: Color = Color(1.95, 0.28, 2.35, 0.90) if phase >= 2 else Color(0.28, 1.85, 2.35, 0.82)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0, 0.0, TAU, 48, aura_col, 3.2, true)
	var rot_arc: float = wrapf(_pulse_phase * 0.35, 0.0, TAU)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc, rot_arc + 1.8, 24, Color(0.65, 0.38, 2.10, 0.72), 2.4, true)
	draw_arc(Vector2.ZERO, hit_radius_px + 20.0, rot_arc + PI, rot_arc + PI + 1.8, 24, Color(0.65, 0.38, 2.10, 0.72), 2.4, true)

	var beam_count: int = get_laser_beam_count()
	if state == BehaviorState.LASER_WINDUP and not is_dead:
		var prog: float = clampf(1.0 - (_state_timer / LASER_WINDUP_SEC), 0.0, 1.0)
		var warn_col: Color = Color(2.25, 0.22, 0.38, 0.45 + 0.50 * prog)
		for i: int in range(beam_count):
			var ang: float = laser_base_angle + (TAU * float(i) / float(beam_count))
			var dir: Vector2 = Vector2.from_angle(ang)
			draw_dashed_line(dir * 32.0, dir * LASER_LENGTH_PX, warn_col, 3.2, 16.0, true, true)
	elif state == BehaviorState.LASER_FIRING and not is_dead:
		var outer_col: Color = Color(1.95, 0.22, 1.65, 0.55) if phase >= 2 else Color(0.28, 1.75, 2.35, 0.52)
		var core_col: Color = Color(2.45, 0.36, 0.58, 0.96)
		for i: int in range(beam_count):
			var ang: float = laser_base_angle + (TAU * float(i) / float(beam_count))
			var dir: Vector2 = Vector2.from_angle(ang)
			draw_line(dir * 26.0, dir * LASER_LENGTH_PX, outer_col, LASER_HALF_WIDTH_PX * 2.1, true)
			draw_line(dir * 26.0, dir * LASER_LENGTH_PX, core_col, LASER_HALF_WIDTH_PX * 0.9, true)
			draw_line(dir * 26.0, dir * LASER_LENGTH_PX, Color(1.0, 0.96, 1.0, 0.95), 4.0, true)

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
	badge.text = "🤖 AI BOSS"
	badge.position = Vector2(-54.0, -98.0)
	badge.size = Vector2(108.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(0.32, 0.96, 1.0, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.04, 0.06, 0.12, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

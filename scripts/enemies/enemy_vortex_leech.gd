class_name EnemyVortexLeech
extends EnemyBase
## 《内卷漩涡怪》（逼近 230px 内展开 1.6s 紫色引力漩涡轻度向心牵引 → 结束引爆 155px 脉冲冲击波）。

const ART_PATH_VORTEX_LEECH: String = "res://assets/art/spr_enemy_vortex_leech.png"
const TRIGGER_RANGE_PX: float = 230.0
const VORTEX_DURATION_SEC: float = 1.60
const VORTEX_PULL_RADIUS_PX: float = 245.0
const VORTEX_PULL_STRENGTH_PX: float = 88.0
const PULSE_RADIUS_PX: float = 155.0
const PULSE_DAMAGE: float = 17.5
const VORTEX_COOLDOWN_SEC: float = 2.05

enum BehaviorState {
	CHASE = 0,
	VORTEX = 1,
	COOLDOWN = 2,
}

var state: BehaviorState = BehaviorState.CHASE

var _state_timer: float = 0.45
var _spin_phase: float = 0.0
var _vortex_started_count: int = 0
var _pulse_detonated_count: int = 0

func _init() -> void:
	max_hp = 140.0
	move_speed = 126.0
	contact_damage = 15.0
	hit_radius_px = 22.0
	separation_radius_px = 52.0
	separation_strength = 135.0
	knockback_resistance = 0.45

func get_state() -> BehaviorState:
	return state

func get_vortex_started_count() -> int:
	return _vortex_started_count

func get_pulse_detonated_count() -> int:
	return _pulse_detonated_count

func _update_behavior(dt: float, separation: Vector2) -> void:
	_spin_phase += dt * (9.5 if state == BehaviorState.VORTEX else 4.5)
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			_state_timer = maxf(_state_timer - dt, 0.0)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation, move_speed * 5.2 * dt)
			if _state_timer <= 0.00001 and dist <= TRIGGER_RANGE_PX:
				state = BehaviorState.VORTEX
				_state_timer = VORTEX_DURATION_SEC
				_vortex_started_count += 1
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.22, 0.82))
				queue_redraw()

		BehaviorState.VORTEX:
			ai_velocity = dir_to_target * (move_speed * 0.24) + separation * 0.15
			_apply_gentle_gravity_pull()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_detonate_vortex_pulse()
				state = BehaviorState.COOLDOWN
				_state_timer = VORTEX_COOLDOWN_SEC * ability_cooldown_multiplier
				trigger_squash(Vector2(1.32, 0.72))
				queue_redraw()

		BehaviorState.COOLDOWN:
			_state_timer = maxf(_state_timer - dt, 0.0)
			ai_velocity = ai_velocity.move_toward(dir_to_target * (move_speed * 0.78) + separation, move_speed * 4.8 * dt)
			if _state_timer <= 0.00001:
				state = BehaviorState.CHASE
				_state_timer = 0.20

func _apply_gentle_gravity_pull() -> void:
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	var to_self: Vector2 = global_position - player.global_position
	var dist: float = to_self.length()
	if dist <= 26.0 or dist > VORTEX_PULL_RADIUS_PX:
		return
	var falloff: float = lerpf(0.45, 1.0, 1.0 - (dist / VORTEX_PULL_RADIUS_PX))
	player.apply_external_pull((to_self / dist) * (VORTEX_PULL_STRENGTH_PX * falloff))

func _detonate_vortex_pulse() -> void:
	_pulse_detonated_count += 1
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(global_position, PULSE_RADIUS_PX, Color(0.86, 0.28, 2.25, 0.92), Color(1.95, 0.34, 1.35, 0.90), 0.38)
		VFXManager.spawn_hit_spark(global_position, Color(0.90, 0.32, 2.20, 1.0), 1.15)
	if _target is PlayerController and is_instance_valid(_target):
		var player: PlayerController = _target as PlayerController
		if player.global_position.distance_to(global_position) <= PULSE_RADIUS_PX + 10.0:
			var dmg: float = maxf(PULSE_DAMAGE * (contact_damage / 11.0), PULSE_DAMAGE)
			player.take_damage(dmg, &"enemy_vortex_pulse")

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	if _flash_material != null:
		if state == BehaviorState.VORTEX:
			var ratio: float = 1.0 - clampf(_state_timer / VORTEX_DURATION_SEC, 0.0, 1.0)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.45, 0.32, 2.35, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.18, 0.72, ratio))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	body_sprite.rotation = sin(_spin_phase * 0.4) * (0.28 if state == BehaviorState.VORTEX else 0.08)
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_vortex_leech_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_VORTEX_LEECH

func _get_hazard_source_id() -> StringName:
	return &"vortex_leech"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.CHASE
	_state_timer = 0.45
	_spin_phase = 0.0
	_vortex_started_count = 0
	_pulse_detonated_count = 0

func _draw() -> void:
	if state == BehaviorState.VORTEX and not is_dead:
		var prog: float = clampf(1.0 - (_state_timer / VORTEX_DURATION_SEC), 0.0, 1.0)
		draw_circle(Vector2.ZERO, PULSE_RADIUS_PX, Color(0.62, 0.16, 0.96, 0.10 + 0.14 * prog))
		draw_arc(Vector2.ZERO, PULSE_RADIUS_PX, 0.0, TAU, 40, Color(1.55, 0.34, 2.25, 0.75 + 0.20 * prog), 2.8, true)
		var shrink_r: float = lerpf(VORTEX_PULL_RADIUS_PX * 0.85, 22.0, prog)
		draw_arc(Vector2.ZERO, shrink_r, _spin_phase, _spin_phase + 2.3, 24, Color(0.32, 1.85, 2.25, 0.85), 2.4, true)
		draw_arc(Vector2.ZERO, shrink_r, _spin_phase + PI, _spin_phase + PI + 2.3, 24, Color(2.05, 0.30, 1.45, 0.85), 2.4, true)
	super._draw()

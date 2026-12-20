class_name EnemyLaserDrone
extends EnemyBase
## 《需求激光扫描仪》（进入 460px 悬停 → 0.85s 锁定方向闪烁红线预警 → 瞬发 560×22px 品红穿透激光束 0.35s）。

const ART_PATH_LASER_DRONE: String = "res://assets/art/spr_enemy_laser_drone.png"
const ENGAGE_RANGE_PX: float = 460.0
const TELEGRAPH_DURATION_SEC: float = 0.85
const BEAM_DURATION_SEC: float = 0.35
const BEAM_COOLDOWN_SEC: float = 1.95
const BEAM_LENGTH_PX: float = 560.0
const BEAM_WIDTH_PX: float = 22.0
const BEAM_DAMAGE: float = 23.0

enum BehaviorState {
	APPROACH = 0,
	TELEGRAPH = 1,
	FIRING = 2,
	COOLDOWN = 3,
}

var state: BehaviorState = BehaviorState.APPROACH
var locked_beam_dir: Vector2 = Vector2.RIGHT

var _state_timer: float = 0.40
var _beam_hit_applied: bool = false
var _fire_count: int = 0
var _hover_phase: float = 0.0

func _init() -> void:
	max_hp = 156.0
	move_speed = 118.0
	contact_damage = 16.0
	hit_radius_px = 20.0
	separation_radius_px = 54.0
	separation_strength = 140.0
	knockback_resistance = 0.30

func get_state() -> BehaviorState:
	return state

func get_fire_count() -> int:
	return _fire_count

func _update_behavior(dt: float, separation: Vector2) -> void:
	_hover_phase += dt * 8.5
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.APPROACH:
			_state_timer = maxf(_state_timer - dt, 0.0)
			if dist > ENGAGE_RANGE_PX * 0.85:
				ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation, move_speed * 5.2 * dt)
			else:
				var strafe: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x)
				ai_velocity = ai_velocity.move_toward(strafe * (move_speed * 0.45) + separation, move_speed * 4.5 * dt)
			if _state_timer <= 0.00001 and dist <= ENGAGE_RANGE_PX:
				locked_beam_dir = dir_to_target
				state = BehaviorState.TELEGRAPH
				_state_timer = TELEGRAPH_DURATION_SEC
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.16, 0.86))
				queue_redraw()

		BehaviorState.TELEGRAPH:
			ai_velocity = separation * 0.10
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.FIRING
				_state_timer = BEAM_DURATION_SEC
				_beam_hit_applied = false
				_fire_count += 1
				trigger_squash(Vector2(0.80, 1.24))
				if is_inside_tree():
					VFXManager.add_camera_trauma(0.14)
				_check_beam_hit()
				queue_redraw()

		BehaviorState.FIRING:
			ai_velocity = Vector2.ZERO
			_check_beam_hit()
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.COOLDOWN
				_state_timer = BEAM_COOLDOWN_SEC * ability_cooldown_multiplier
				queue_redraw()

		BehaviorState.COOLDOWN:
			_state_timer = maxf(_state_timer - dt, 0.0)
			var drift: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x) * (move_speed * 0.55)
			if dist > ENGAGE_RANGE_PX:
				drift += dir_to_target * (move_speed * 0.65)
			ai_velocity = ai_velocity.move_toward(drift + separation, move_speed * 4.6 * dt)
			if _state_timer <= 0.00001:
				state = BehaviorState.APPROACH
				_state_timer = 0.20

func _check_beam_hit() -> void:
	if _beam_hit_applied or not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	var beam_end: Vector2 = global_position + locked_beam_dir * BEAM_LENGTH_PX
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(player.global_position, global_position, beam_end)
	var hit_half_w: float = BEAM_WIDTH_PX * 0.5 + 10.0
	if closest.distance_to(player.global_position) <= hit_half_w:
		var dmg: float = maxf(BEAM_DAMAGE * (contact_damage / 8.0), BEAM_DAMAGE)
		if player.take_damage(dmg, &"enemy_laser_drone"):
			_beam_hit_applied = true

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	if _flash_material != null:
		if state == BehaviorState.TELEGRAPH:
			var pulse: float = 0.5 + 0.5 * sin(_hover_phase * 3.2)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.25, 0.20, 0.62, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.22, 0.72, pulse))
		elif state == BehaviorState.FIRING:
			_flash_material.set_shader_parameter(&"tint_color", Color(2.35, 0.30, 0.92, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.55)
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_hover_phase) * 4.5
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_laser_drone_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_LASER_DRONE

func _get_hazard_source_id() -> StringName:
	return &"laser_drone"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.APPROACH
	locked_beam_dir = Vector2.RIGHT
	_state_timer = 0.40
	_beam_hit_applied = false
	_fire_count = 0
	_hover_phase = 0.0

func _draw() -> void:
	if state == BehaviorState.TELEGRAPH and not is_dead:
		var prog: float = clampf(1.0 - (_state_timer / TELEGRAPH_DURATION_SEC), 0.0, 1.0)
		var blink: float = 0.55 + 0.45 * sin(_hover_phase * 5.0)
		var warn_col: Color = Color(2.30, 0.18, 0.42, (0.38 + 0.58 * prog) * blink)
		draw_dashed_line(Vector2.ZERO, locked_beam_dir * BEAM_LENGTH_PX, warn_col, 3.0, 14.0, true, true)
		draw_circle(locked_beam_dir * 18.0, 5.0 + prog * 6.0, Color(2.2, 0.25, 0.65, 0.75))
	elif state == BehaviorState.FIRING and not is_dead:
		var fade: float = clampf(_state_timer / BEAM_DURATION_SEC, 0.0, 1.0)
		var outer_w: float = BEAM_WIDTH_PX * (1.25 + 0.35 * fade)
		draw_line(Vector2.ZERO, locked_beam_dir * BEAM_LENGTH_PX, Color(1.95, 0.18, 0.95, 0.45 * fade), outer_w, true)
		draw_line(Vector2.ZERO, locked_beam_dir * BEAM_LENGTH_PX, Color(2.35, 0.22, 0.65, 0.95 * fade), BEAM_WIDTH_PX * 0.72, true)
		draw_line(Vector2.ZERO, locked_beam_dir * BEAM_LENGTH_PX, Color(1.0, 0.96, 1.0, 0.95 * fade), 5.0, true)
	super._draw()

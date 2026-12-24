class_name EnemyPptSpinner
extends EnemyBase
## 《PPT 画饼师》（中距游走 240–380px → 0.45s 蓄力 → 投掷 380px 折返霓虹饼图回旋镖，命中施加短暂轻减速）。

const ART_PATH_PPT_SPINNER: String = "res://assets/art/spr_enemy_ppt_spinner.png"
const PREFERRED_MIN_RANGE_PX: float = 240.0
const PREFERRED_MAX_RANGE_PX: float = 380.0
const WINDUP_DURATION_SEC: float = 0.45
const FIRE_COOLDOWN_SEC: float = 2.15
const BOOMERANG_SPEED_PX: float = 340.0
const BOOMERANG_OUTBOUND_PX: float = 380.0
const BOOMERANG_DAMAGE: float = 12.0

enum BehaviorState {
	REPOSITION = 0,
	WINDUP = 1,
	COOLDOWN = 2,
}

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.REPOSITION
var locked_aim_dir: Vector2 = Vector2.RIGHT

var _state_timer: float = 0.55
var _boomerangs_thrown: int = 0
var _hover_phase: float = 0.0

func _init() -> void:
	max_hp = 168.0
	move_speed = 124.0
	contact_damage = 17.0
	hit_radius_px = 21.0
	separation_radius_px = 52.0
	separation_strength = 135.0
	knockback_resistance = 0.25

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boomerangs_thrown() -> int:
	return _boomerangs_thrown

func get_state() -> BehaviorState:
	return state

func _update_behavior(dt: float, separation: Vector2) -> void:
	_hover_phase += dt * 7.0
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT
	if body_sprite != null and absf(dir_to_target.x) > 0.08:
		body_sprite.flip_h = dir_to_target.x < 0.0

	match state:
		BehaviorState.REPOSITION:
			_state_timer = maxf(_state_timer - dt, 0.0)
			var desired: Vector2 = Vector2.ZERO
			if dist > PREFERRED_MAX_RANGE_PX:
				desired = dir_to_target * move_speed
			elif dist < PREFERRED_MIN_RANGE_PX:
				desired = -dir_to_target * (move_speed * 0.72)
			else:
				var strafe: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x)
				desired = strafe * (move_speed * 0.52)
			ai_velocity = ai_velocity.move_toward(desired + separation, move_speed * 5.5 * dt)
			if _state_timer <= 0.00001 and dist <= PREFERRED_MAX_RANGE_PX + 110.0:
				locked_aim_dir = dir_to_target
				state = BehaviorState.WINDUP
				_state_timer = WINDUP_DURATION_SEC
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.18, 0.84))
				queue_redraw()

		BehaviorState.WINDUP:
			ai_velocity = separation * 0.18
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_throw_pie_boomerang()
				state = BehaviorState.COOLDOWN
				_state_timer = FIRE_COOLDOWN_SEC * ability_cooldown_multiplier
				trigger_squash(Vector2(0.84, 1.20))
				queue_redraw()

		BehaviorState.COOLDOWN:
			_state_timer = maxf(_state_timer - dt, 0.0)
			var drift: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x) * (move_speed * 0.45)
			if dist > PREFERRED_MAX_RANGE_PX:
				drift += dir_to_target * (move_speed * 0.50)
			elif dist < PREFERRED_MIN_RANGE_PX * 0.85:
				drift -= dir_to_target * (move_speed * 0.50)
			ai_velocity = ai_velocity.move_toward(drift + separation, move_speed * 4.8 * dt)
			if _state_timer <= 0.00001:
				state = BehaviorState.REPOSITION
				_state_timer = 0.25

func _throw_pie_boomerang() -> void:
	var container: Node = _resolve_hazards_container()
	if container == null or not WaveDirector.can_spawn_ordinary_enemy_bullet(container):
		return
	var boomerang: PptBoomerangHazard = PptBoomerangHazard.new()
	container.add_child(boomerang)
	var dmg: float = maxf(BOOMERANG_DAMAGE * ranged_damage_multiplier, 1.0)
	boomerang.configure_boomerang(
		global_position + locked_aim_dir * (hit_radius_px + 10.0),
		locked_aim_dir,
		BOOMERANG_SPEED_PX * projectile_speed_multiplier,
		dmg,
		self,
		BOOMERANG_OUTBOUND_PX
	)
	_boomerangs_thrown += 1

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
		if state == BehaviorState.WINDUP:
			var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
			_flash_material.set_shader_parameter(&"tint_color", Color(0.32, 2.05, 0.65, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.18, 0.68, ratio))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_hover_phase) * 3.5
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_ppt_spinner_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_PPT_SPINNER

func _get_hazard_source_id() -> StringName:
	return &"ppt_spinner"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.REPOSITION
	locked_aim_dir = Vector2.RIGHT
	_state_timer = 0.55
	_boomerangs_thrown = 0
	_hover_phase = 0.0

func _draw() -> void:
	if state == BehaviorState.WINDUP and not is_dead:
		var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
		var col: Color = Color(1.95, 1.48, 0.25, lerpf(0.42, 0.96, ratio))
		draw_dashed_line(Vector2.ZERO, locked_aim_dir * 160.0, col, 2.6, 12.0, true, true)
		draw_arc(locked_aim_dir * 26.0, 10.0 + ratio * 5.0, 0.0, TAU, 20, Color(0.24, 1.95, 0.65, 0.92), 2.4, true)
	super._draw()

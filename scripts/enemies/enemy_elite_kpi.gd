class_name EnemyEliteKPI
extends EnemyBase
## 精英怪：KPI 监工（高血量 + 强击退抗性 + 高亮红描边与头顶“精英”标识 + 周期交替释放 5 向品红高能弹幕与短距重压冲撞）。

const ART_PATH_ELITE_KPI: String = "res://assets/art/spr_enemy_elite_kpi.png"
const ABILITY_COOLDOWN_SEC: float = 2.80
const VOLLEY_WINDUP_SEC: float = 0.60
const DASH_WINDUP_SEC: float = 0.55
const DASH_DURATION_SEC: float = 0.45
const DASH_SPEED_PX: float = 430.0
const VOLLEY_BULLET_SPEED_PX: float = 285.0
const VOLLEY_BULLET_RADIUS_PX: float = 12.0
const VOLLEY_BULLET_DAMAGE: float = 24.0
const VOLLEY_SPREAD_STEP_RAD: float = 0.22

enum BehaviorState {
	CHASE = 0,
	VOLLEY_WINDUP = 1,
	DASH_WINDUP = 2,
	DASHING = 3,
}

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var locked_dir: Vector2 = Vector2.RIGHT

var _ability_timer: float = 1.80
var _state_timer: float = 0.0
var _next_is_dash: bool = false
var _volley_count: int = 0
var _pulse_phase: float = 0.0

func _init() -> void:
	max_hp = 1650.0
	move_speed = 132.0
	contact_damage = 34.0
	hit_radius_px = 32.0
	separation_radius_px = 72.0
	separation_strength = 110.0
	knockback_resistance = 0.70

func _ready() -> void:
	super._ready()
	z_index = ENEMY_Z_INDEX + 4
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 0.14, 0.30, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)
	_ensure_elite_badge()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_volley_count() -> int:
	return _volley_count

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * 8.0
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.5, move_speed * 5.0 * dt)
			if body_sprite != null and absf(dir_to_target.x) > 0.08:
				body_sprite.flip_h = dir_to_target.x < 0.0
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001 and dist <= 560.0:
				locked_dir = dir_to_target
				if _next_is_dash:
					state = BehaviorState.DASH_WINDUP
					_state_timer = DASH_WINDUP_SEC
				else:
					state = BehaviorState.VOLLEY_WINDUP
					_state_timer = VOLLEY_WINDUP_SEC
				_next_is_dash = not _next_is_dash
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.22, 0.82))
				queue_redraw()

		BehaviorState.VOLLEY_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_fire_elite_volley()
				state = BehaviorState.CHASE
				_ability_timer = ABILITY_COOLDOWN_SEC
				trigger_squash(Vector2(0.86, 1.18))
				queue_redraw()

		BehaviorState.DASH_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.DASHING
				_state_timer = DASH_DURATION_SEC
				if contact_hazard != null:
					contact_hazard.reassign_hazard_id()
				trigger_squash(Vector2(1.32, 0.74))
				queue_redraw()

		BehaviorState.DASHING:
			ai_velocity = locked_dir * DASH_SPEED_PX
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				state = BehaviorState.CHASE
				_ability_timer = ABILITY_COOLDOWN_SEC
				queue_redraw()

func _fire_elite_volley() -> void:
	var container: Node = _resolve_hazards_container()
	if container == null:
		return
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		16,
		true
	)
	var base_angle: float = locked_dir.angle()
	for i: int in range(-2, 3):
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var shot_dir: Vector2 = Vector2.from_angle(base_angle + float(i) * VOLLEY_SPREAD_STEP_RAD)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 10.0)
		hazard.configure(true, VOLLEY_BULLET_DAMAGE, &"elite_kpi_volley", shot_dir * (VOLLEY_BULLET_SPEED_PX * projectile_speed_multiplier), VOLLEY_BULLET_RADIUS_PX, 7.0)
	_volley_count += 1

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
		if state == BehaviorState.VOLLEY_WINDUP or state == BehaviorState.DASH_WINDUP:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.5)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.05, 0.16, 0.95, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.22, 0.72, pulse))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_elite_kpi_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_ELITE_KPI

func _get_hazard_source_id() -> StringName:
	return &"elite_kpi"

func _draw() -> void:
	draw_arc(Vector2.ZERO, hit_radius_px + 6.0, 0.0, TAU, 36, Color(1.85, 0.16, 0.34, 0.85), 2.6, true)

	if state == BehaviorState.DASH_WINDUP and not is_dead:
		var lane_len: float = DASH_SPEED_PX * DASH_DURATION_SEC
		draw_dashed_line(Vector2.ZERO, locked_dir * lane_len, Color(2.05, 0.18, 0.42, 0.95), 4.0, 14.0, true, true)
	elif state == BehaviorState.VOLLEY_WINDUP and not is_dead:
		var base_angle: float = locked_dir.angle()
		for i: int in range(-2, 3):
			var d: Vector2 = Vector2.from_angle(base_angle + float(i) * VOLLEY_SPREAD_STEP_RAD)
			draw_dashed_line(Vector2.ZERO, d * 135.0, Color(1.95, 0.22, 1.45, 0.88), 2.4, 10.0, true, true)

	draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.08, Color(0.03, 0.04, 0.08, 0.65))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not is_dead:
		var bar_w: float = 58.0
		var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, 28.0, bar_w, 6.0), Color(0.05, 0.06, 0.10, 0.92), true)
		draw_rect(Rect2(-bar_w * 0.5, 28.0, bar_w * ratio, 6.0), Color(1.0, 0.22, 0.36, 0.98), true)

func _ensure_elite_badge() -> void:
	if get_node_or_null(^"EliteBadge") != null:
		return
	var badge: Label = Label.new()
	badge.name = "EliteBadge"
	badge.text = "精英"
	badge.position = Vector2(-24.0, -68.0)
	badge.size = Vector2(48.0, 22.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 14)
	badge.add_theme_color_override(&"font_color", Color(1.0, 0.36, 0.44, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.05, 0.02, 0.04, 1.0))
	badge.add_theme_constant_override(&"outline_size", 4)
	badge.z_index = 20
	add_child(badge)

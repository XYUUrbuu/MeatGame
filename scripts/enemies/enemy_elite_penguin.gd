class_name EnemyElitePenguin
extends EnemyBase
## 热梗精英怪：高雅企鹅 · 视察官（高移速 + 伞剑突刺预警残影 + 开伞正面减伤 50% 格挡与 6 枚慢速绅士扇形擦弹幕）。
##
## 视觉优先热加载 `res://assets/art/spr_elite_penguin.png`（透明 Q 版立绘）；
## 缺失时优雅回退至 PlaceholderArtEnemiesExt 程序化高雅企鹅（黑礼帽、墨镜反光、领带、黑伞细剑）。

const ART_PATH_ELITE_PENGUIN: String = "res://assets/art/spr_enemy_elite_penguin.png"
const ABILITY_COOLDOWN_SEC: float = 2.50
const LUNGE_WINDUP_SEC: float = 0.65
const LUNGE_DURATION_SEC: float = 0.38
const LUNGE_SPEED_PX: float = 520.0
const GUARD_DURATION_SEC: float = 1.20
const GUARD_DAMAGE_MULTIPLIER: float = 0.50
const VOLLEY_COUNT: int = 6
const VOLLEY_BULLET_SPEED_PX: float = 215.0
const VOLLEY_BULLET_RADIUS_PX: float = 11.5
const VOLLEY_BULLET_DAMAGE: float = 22.0
const VOLLEY_SPREAD_STEP_RAD: float = 0.21

enum BehaviorState {
	CHASE = 0,
	LUNGE_WINDUP = 1,
	LUNGING = 2,
	UMBRELLA_GUARD = 3,
}

signal state_changed(new_state: BehaviorState)
signal gentleman_volley_fired(bullet_count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var locked_dir: Vector2 = Vector2.RIGHT

var _ability_timer: float = 1.50
var _state_timer: float = 0.0
var _next_is_guard: bool = false
var _lunge_count: int = 0
var _volley_count: int = 0
var _guard_mitigated_hits: int = 0
var _ghost_timer: float = 0.0
var _pulse_phase: float = 0.0
var _grace_label: Label = null

func _init() -> void:
	max_hp = 1480.0
	move_speed = 158.0
	contact_damage = 32.0
	hit_radius_px = 30.0
	separation_radius_px = 68.0
	separation_strength = 115.0
	knockback_resistance = 0.60

func _ready() -> void:
	super._ready()
	z_index = ENEMY_Z_INDEX + 4
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 0.26, 0.68, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.0)
	_ensure_badges()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_state() -> BehaviorState:
	return state

func is_umbrella_guarding() -> bool:
	return state == BehaviorState.UMBRELLA_GUARD and not is_dead

func get_lunge_count() -> int:
	return _lunge_count

func get_volley_count() -> int:
	return _volley_count

func get_guard_mitigated_hits() -> int:
	return _guard_mitigated_hits

## 覆写受击结算：撑开黑伞举盾期间对来自正面的攻击减伤 50%（绕背攻击仍可打满全额伤害）。
func apply_damage(amount: float, ctx: AttackContext) -> bool:
	if is_dead or amount <= 0.0:
		return false
	var adjusted: float = amount
	if state == BehaviorState.UMBRELLA_GUARD and not is_stagger_broken():
		var is_frontal: bool = true
		if _target != null and is_instance_valid(_target):
			var to_attacker: Vector2 = _target.global_position - global_position
			if to_attacker.length_squared() > 4.0:
				is_frontal = locked_dir.dot(to_attacker.normalized()) >= -0.05
		if is_frontal:
			adjusted *= GUARD_DAMAGE_MULTIPLIER
			_guard_mitigated_hits += 1
			if is_inside_tree():
				VFXManager.spawn_hit_spark(global_position + locked_dir * 26.0, Color(0.76, 1.85, 2.25, 1.0), 0.7)
	return super.apply_damage(adjusted, ctx)

func _set_state(next_state: BehaviorState) -> void:
	if state == next_state:
		return
	state = next_state
	if _grace_label != null:
		_grace_label.visible = (state == BehaviorState.UMBRELLA_GUARD)
	state_changed.emit(state)
	queue_redraw()

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * 8.5
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.5, move_speed * 5.6 * dt)
			if body_sprite != null and absf(dir_to_target.x) > 0.08:
				body_sprite.flip_h = dir_to_target.x < 0.0
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001 and dist <= 580.0:
				locked_dir = dir_to_target
				if body_sprite != null and absf(locked_dir.x) > 0.08:
					body_sprite.flip_h = locked_dir.x < 0.0
				ai_velocity = Vector2.ZERO
				if _next_is_guard:
					_state_timer = GUARD_DURATION_SEC
					_set_state(BehaviorState.UMBRELLA_GUARD)
					trigger_squash(Vector2(0.90, 1.14))
					if is_inside_tree():
						VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -76.0), "优雅！", Color(0.96, 0.88, 1.0, 1.0), 26)
				else:
					_state_timer = LUNGE_WINDUP_SEC
					_set_state(BehaviorState.LUNGE_WINDUP)
					trigger_squash(Vector2(1.20, 0.82))
				_next_is_guard = not _next_is_guard

		BehaviorState.LUNGE_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_state_timer = LUNGE_DURATION_SEC
				_ghost_timer = 0.0
				_lunge_count += 1
				if contact_hazard != null:
					contact_hazard.reassign_hazard_id()
				trigger_squash(Vector2(1.36, 0.72))
				_set_state(BehaviorState.LUNGING)

		BehaviorState.LUNGING:
			ai_velocity = locked_dir * LUNGE_SPEED_PX
			_state_timer = maxf(_state_timer - dt, 0.0)
			_ghost_timer -= dt
			if _ghost_timer <= 0.0 and is_inside_tree() and body_sprite != null and body_sprite.texture != null:
				_ghost_timer = 0.045
				VFXManager.spawn_ghost_trail(
					body_sprite.texture,
					global_position,
					body_sprite.offset,
					body_sprite.flip_h,
					body_sprite.scale,
					z_index - 2,
					0.20
				)
			if _state_timer <= 0.00001:
				_ability_timer = ABILITY_COOLDOWN_SEC * ability_cooldown_multiplier
				_set_state(BehaviorState.CHASE)

		BehaviorState.UMBRELLA_GUARD:
			ai_velocity = ai_velocity.move_toward(Vector2.ZERO, move_speed * 8.0 * dt)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_fire_gentleman_volley()
				_ability_timer = ABILITY_COOLDOWN_SEC * ability_cooldown_multiplier
				trigger_squash(Vector2(1.18, 0.86))
				_set_state(BehaviorState.CHASE)

func _fire_gentleman_volley() -> void:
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
	var half_span: float = float(VOLLEY_COUNT - 1) * 0.5
	var fired: int = 0
	for i: int in range(VOLLEY_COUNT):
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var ang_offset: float = (float(i) - half_span) * VOLLEY_SPREAD_STEP_RAD
		var shot_dir: Vector2 = Vector2.from_angle(base_angle + ang_offset)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 12.0)
		hazard.configure(
			true,
			VOLLEY_BULLET_DAMAGE,
			&"elite_penguin_note",
			shot_dir * (VOLLEY_BULLET_SPEED_PX * projectile_speed_multiplier),
			VOLLEY_BULLET_RADIUS_PX,
			7.5
		)
		fired += 1
	_volley_count += 1
	gentleman_volley_fired.emit(fired)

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
		if state == BehaviorState.LUNGE_WINDUP:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.6)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.05, 0.22, 0.72, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.18, 0.65, pulse))
		elif state == BehaviorState.UMBRELLA_GUARD:
			_flash_material.set_shader_parameter(&"tint_color", Color(0.68, 1.32, 2.05, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.28)
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_elite_penguin_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_ELITE_PENGUIN

func _get_hazard_source_id() -> StringName:
	return &"elite_penguin"

func _draw() -> void:
	# 高雅紫金精英光环
	draw_arc(Vector2.ZERO, hit_radius_px + 6.0, 0.0, TAU, 36, Color(1.65, 0.42, 1.95, 0.85), 2.6, true)

	# 1. 高雅伞剑突刺品红预警细长警戒线
	if state == BehaviorState.LUNGE_WINDUP and not is_dead:
		var lane_len: float = LUNGE_SPEED_PX * LUNGE_DURATION_SEC
		var perp: Vector2 = locked_dir.orthogonal() * 14.0
		var poly: PackedVector2Array = PackedVector2Array([
			-perp,
			perp,
			locked_dir * lane_len + perp,
			locked_dir * lane_len - perp,
		])
		draw_colored_polygon(poly, Color(1.0, 0.16, 0.58, 0.16))
		draw_dashed_line(Vector2.ZERO, locked_dir * lane_len, Color(2.15, 0.18, 0.68, 0.96), 4.0, 14.0, true, true)
		draw_circle(locked_dir * lane_len, 7.0, Color(2.15, 0.28, 0.78, 0.90))

	# 2. 开伞格挡正面黑金伞盾弧 + 扇形音符散射预告线
	elif state == BehaviorState.UMBRELLA_GUARD and not is_dead:
		var aim_a: float = locked_dir.angle()
		var shield_r: float = hit_radius_px + 18.0
		draw_arc(Vector2.ZERO, shield_r, aim_a - 1.18, aim_a + 1.18, 28, Color(0.10, 0.11, 0.16, 0.95), 11.0, true)
		draw_arc(Vector2.ZERO, shield_r + 2.0, aim_a - 1.18, aim_a + 1.18, 28, Color(1.85, 1.56, 0.44, 0.94), 3.4, true)
		draw_line(Vector2.ZERO, locked_dir * (shield_r + 12.0), Color(0.90, 0.82, 0.46, 0.92), 3.0, true)
		var half_span: float = float(VOLLEY_COUNT - 1) * 0.5
		for i: int in range(VOLLEY_COUNT):
			var d: Vector2 = Vector2.from_angle(aim_a + (float(i) - half_span) * VOLLEY_SPREAD_STEP_RAD)
			draw_dashed_line(d * shield_r, d * 125.0, Color(1.65, 0.36, 1.95, 0.62), 2.0, 9.0, true, true)

	# 接地椭圆阴影
	draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.06, Color(0.03, 0.04, 0.08, 0.65))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 精英血条与失衡条
	if not is_dead:
		var bar_w: float = 58.0
		var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, 28.0, bar_w, 6.0), Color(0.05, 0.06, 0.10, 0.92), true)
		draw_rect(Rect2(-bar_w * 0.5, 28.0, bar_w * ratio, 6.0), Color(0.92, 0.34, 1.0, 0.98), true)
		if stagger_enabled and (stagger_current > 0.5 or is_stagger_broken()):
			var sr: float = get_stagger_ratio()
			draw_rect(Rect2(-bar_w * 0.5, 36.0, bar_w, 3.5), Color(0.06, 0.05, 0.09, 0.88), true)
			draw_rect(Rect2(-bar_w * 0.5, 36.0, bar_w * sr, 3.5), Color(1.0, 0.86, 0.24, 0.96), true)

func _ensure_badges() -> void:
	if get_node_or_null(^"EliteBadge") == null:
		var badge: Label = Label.new()
		badge.name = "EliteBadge"
		badge.text = "精英·企鹅"
		badge.position = Vector2(-38.0, -70.0)
		badge.size = Vector2(76.0, 22.0)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override(&"font_size", 13)
		badge.add_theme_color_override(&"font_color", Color(0.96, 0.74, 1.0, 1.0))
		badge.add_theme_color_override(&"font_outline_color", Color(0.05, 0.02, 0.08, 1.0))
		badge.add_theme_constant_override(&"outline_size", 4)
		badge.z_index = 20
		add_child(badge)

	if _grace_label == null:
		_grace_label = Label.new()
		_grace_label.name = "GraceLabel"
		_grace_label.text = "✦ 优雅格挡 -50% ✦"
		_grace_label.position = Vector2(-64.0, -94.0)
		_grace_label.size = Vector2(128.0, 22.0)
		_grace_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grace_label.add_theme_font_size_override(&"font_size", 13)
		_grace_label.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.42, 1.0))
		_grace_label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.10, 1.0))
		_grace_label.add_theme_constant_override(&"outline_size", 4)
		_grace_label.z_index = 22
		_grace_label.visible = false
		add_child(_grace_label)

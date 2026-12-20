class_name EnemyKeyboardWarrior
extends EnemyBase
## 暴走键盘侠（普通高速：折线追击 → 0.55s 红光与地面虚线预警 → 高速折线冲锋 → 0.60s 硬直）。

const ART_PATH_KEYBOARD: String = "res://assets/art/spr_enemy_keyboard_warrior.png"
## 进入蓄力预警的距离阈值（px）。
const CHARGE_TRIGGER_RANGE_PX: float = 260.0
## 冲锋前红光与地面虚线蓄力预警时长（秒，对齐 GDD 6.1）。
const WINDUP_DURATION_SEC: float = 0.55
## 高速折线冲锋持续时长（秒）。
const CHARGE_DURATION_SEC: float = 0.42
## 冲锋后原地硬直破绽时长（秒，对齐 GDD 6.1）。
const RECOVER_DURATION_SEC: float = 0.60
## 冲锋主轴推进速度（px/s）。
const CHARGE_SPEED_PX: float = 410.0

## 暴走键盘侠行为状态机。
enum BehaviorState {
	CHASE = 0,
	WINDUP = 1,
	CHARGE = 2,
	RECOVER = 3,
}

## 当前行为状态。
var state: BehaviorState = BehaviorState.CHASE
## 当前锁定冲锋方向单位向量。
var locked_charge_dir: Vector2 = Vector2.RIGHT

var _state_timer: float = 0.0
var _zigzag_phase: float = 0.0

func _init() -> void:
	max_hp = 155.0
	move_speed = 164.0
	contact_damage = 24.0
	hit_radius_px = 21.0
	separation_radius_px = 48.0
	separation_strength = 140.0
	knockback_resistance = 0.20

func _ready() -> void:
	super._ready()
	_zigzag_phase = float(get_instance_id() % 628) * 0.01

## 查询当前行为状态的剩余计时（CHASE 状态下为 0.0）。
func get_state_timer_remaining() -> float:
	return _state_timer

func _update_behavior(dt: float, separation: Vector2) -> void:
	_zigzag_phase += dt * 11.0
	match state:
		BehaviorState.CHASE:
			if _target == null or not is_instance_valid(_target):
				ai_velocity = separation
				return
			var to_target: Vector2 = _target.global_position - global_position
			var dist: float = to_target.length()
			if dist <= CHARGE_TRIGGER_RANGE_PX:
				locked_charge_dir = (to_target / dist) if dist > 0.001 else Vector2.RIGHT
				_enter_state(BehaviorState.WINDUP)
				return
			var forward: Vector2 = to_target / maxf(dist, 0.001)
			var perp: Vector2 = Vector2(-forward.y, forward.x)
			var weave: Vector2 = perp * sin(_zigzag_phase * 0.55) * (move_speed * 0.46)
			ai_velocity = forward * move_speed + weave + separation
			if body_sprite != null and absf(forward.x) > 0.08:
				body_sprite.flip_h = forward.x < 0.0

		BehaviorState.WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			if body_sprite != null and absf(locked_charge_dir.x) > 0.08:
				body_sprite.flip_h = locked_charge_dir.x < 0.0
			queue_redraw()
			if _state_timer <= 0.00001:
				_enter_state(BehaviorState.CHARGE)

		BehaviorState.CHARGE:
			var perp_c: Vector2 = Vector2(-locked_charge_dir.y, locked_charge_dir.x)
			var zig_offset: Vector2 = perp_c * sin(_zigzag_phase * 2.1) * 95.0
			ai_velocity = locked_charge_dir * CHARGE_SPEED_PX + zig_offset
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				_enter_state(BehaviorState.RECOVER)

		BehaviorState.RECOVER:
			ai_velocity = ai_velocity.move_toward(Vector2.ZERO, 980.0 * dt) + separation * 0.35
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				_enter_state(BehaviorState.CHASE)

func _enter_state(next_state: BehaviorState) -> void:
	state = next_state
	match next_state:
		BehaviorState.CHASE:
			_state_timer = 0.0
		BehaviorState.WINDUP:
			_state_timer = WINDUP_DURATION_SEC
			ai_velocity = Vector2.ZERO
			trigger_squash(Vector2(1.18, 0.84))
		BehaviorState.CHARGE:
			_state_timer = CHARGE_DURATION_SEC
			if contact_hazard != null:
				contact_hazard.reassign_hazard_id()
			trigger_squash(Vector2(1.30, 0.76))
		BehaviorState.RECOVER:
			_state_timer = RECOVER_DURATION_SEC
			trigger_squash(Vector2(1.14, 0.88))
	queue_redraw()

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	var shake_offset: Vector2 = Vector2.ZERO
	if state == BehaviorState.WINDUP:
		var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
		shake_offset = Vector2(sin(_zigzag_phase * 5.2) * (1.5 + ratio * 3.0), 0.0)
		if _flash_material != null:
			var pulse: float = 0.50 + 0.50 * sin(ratio * PI * 7.0)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.05, 0.16, 0.28, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.28, 0.82, ratio * 0.65 + pulse * 0.35))
	elif state == BehaviorState.CHARGE:
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_color", Color(1.85, 0.24, 0.32, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.36)
	elif state == BehaviorState.RECOVER:
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_color", Color(0.45, 0.52, 0.68, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", 0.42)
	else:
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)

	var tilt_y: float = -absf(sin(_zigzag_phase * 0.9)) * 2.8 if state == BehaviorState.CHASE else 0.0
	body_sprite.offset = _base_sprite_offset + shake_offset + Vector2(0.0, tilt_y)
	body_sprite.scale = _squash_scale * _sprite_base_scale

func _on_damaged_feedback() -> void:
	trigger_squash(Vector2(1.26, 0.76))

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArt.get_keyboard_warrior_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_KEYBOARD

func _get_hazard_source_id() -> StringName:
	return &"enemy_keyboard_warrior"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.CHASE
	locked_charge_dir = Vector2.RIGHT
	_state_timer = 0.0
	_zigzag_phase = float(get_instance_id() % 628) * 0.01

func _draw() -> void:
	# 0.55s 蓄力预警阶段绘制高对比度地面虚线轨道
	if state == BehaviorState.WINDUP and not is_dead:
		var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
		var lane_len: float = CHARGE_SPEED_PX * CHARGE_DURATION_SEC
		var dir: Vector2 = locked_charge_dir
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var half_w: float = 13.0
		var poly: PackedVector2Array = PackedVector2Array([
			perp * half_w,
			dir * lane_len + perp * half_w,
			dir * lane_len - perp * half_w,
			-perp * half_w,
		])
		draw_colored_polygon(poly, Color(1.45, 0.14, 0.26, lerpf(0.14, 0.34, ratio)))
		var line_col: Color = Color(2.05, 0.20, 0.34, lerpf(0.65, 1.0, ratio))
		draw_dashed_line(Vector2.ZERO, dir * lane_len, line_col, 3.0, 14.0, true, true)
		draw_circle(dir * lane_len, 5.5, line_col)
		# 头顶红色警报三角提示
		var tip: Vector2 = Vector2(0.0, -34.0)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0.0, -10.0), tip + Vector2(-6.0, 0.0), tip + Vector2(6.0, 0.0)]), line_col)
	super._draw()

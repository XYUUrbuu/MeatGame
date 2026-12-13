class_name PptBoomerangHazard
extends HazardBase
## PPT 画饼师投掷的回旋大饼镖（Layer 4 敌方威胁，可擦弹，飞出 380px 后减速折返，命中施加短暂减速）。

const DEFAULT_OUTBOUND_PX: float = 380.0
const RETURN_ACCEL_PX: float = 780.0
const SPIN_RAD_PER_SEC: float = 12.5

var launch_dir: Vector2 = Vector2.RIGHT
var launch_speed: float = 340.0
var outbound_distance_px: float = DEFAULT_OUTBOUND_PX
var owner_enemy: Node2D = null

var _origin_pos: Vector2 = Vector2.ZERO
var _traveled_px: float = 0.0
var _returning: bool = false
var _spin_angle: float = 0.0

func configure_boomerang(
	start_pos: Vector2,
	dir: Vector2,
	speed: float,
	p_damage: float,
	p_owner: Node2D = null,
	p_outbound_px: float = DEFAULT_OUTBOUND_PX
) -> void:
	global_position = start_pos
	_origin_pos = start_pos
	launch_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	launch_speed = maxf(speed, 120.0)
	outbound_distance_px = maxf(p_outbound_px, 120.0)
	owner_enemy = p_owner
	_traveled_px = 0.0
	_returning = false
	_spin_angle = 0.0
	is_contact_hazard = false
	configure(false, p_damage, &"enemy_ppt_boomerang", launch_dir * launch_speed, 13.0, 5.0)
	queue_redraw()

func is_returning() -> bool:
	return _returning

func step_motion(combat_delta: float) -> void:
	if combat_delta <= 0.0:
		return
	_spin_angle = wrapf(_spin_angle + SPIN_RAD_PER_SEC * combat_delta, 0.0, TAU)
	if not _returning:
		var remain_ratio: float = clampf(1.0 - (_traveled_px / maxf(outbound_distance_px, 1.0)), 0.0, 1.0)
		var cur_speed: float = launch_speed * lerpf(0.28, 1.0, sqrt(remain_ratio))
		velocity = launch_dir * cur_speed
		var step_dist: float = cur_speed * combat_delta
		position += velocity * combat_delta
		_traveled_px += step_dist
		if _traveled_px >= outbound_distance_px:
			_returning = true
			reassign_hazard_id()
	else:
		var return_target: Vector2 = owner_enemy.global_position if (owner_enemy != null and is_instance_valid(owner_enemy)) else _origin_pos
		var to_home: Vector2 = return_target - global_position
		var dist_home: float = to_home.length()
		if dist_home <= 26.0:
			_despawn()
			return
		var target_vel: Vector2 = (to_home / dist_home) * (launch_speed * 1.15)
		velocity = velocity.move_toward(target_vel, RETURN_ACCEL_PX * combat_delta)
		position += velocity * combat_delta

	if lifetime_sec > 0.0:
		_age_sec += combat_delta
		if _age_sec >= lifetime_sec:
			_despawn()
	queue_redraw()

func _draw() -> void:
	var r: float = radius
	draw_circle(Vector2.ZERO, r + 3.0, Color(0.05, 0.05, 0.09, 1.0))
	draw_circle(Vector2.ZERO, r, Color(1.95, 1.48, 0.26, 1.0))
	# 绘制旋转的 3 扇区霓虹饼图
	var sector_colors: Array[Color] = [
		Color(1.90, 1.45, 0.24, 1.0),
		Color(0.24, 1.80, 2.15, 1.0),
		Color(2.05, 0.28, 1.12, 1.0),
	]
	for s: int in range(3):
		var a0: float = _spin_angle + float(s) * (TAU / 3.0)
		var a1: float = a0 + (TAU / 3.0)
		var pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for step_i: int in range(7):
			var a: float = lerpf(a0, a1, float(step_i) / 6.0)
			pts.append(Vector2.from_angle(a) * (r - 1.5))
		draw_colored_polygon(pts, sector_colors[s])
		draw_line(Vector2.ZERO, Vector2.from_angle(a0) * r, Color(0.05, 0.06, 0.10, 1.0), 2.0, true)
	draw_arc(Vector2.ZERO, r + 1.5, 0.0, TAU, 24, Color(0.24, 1.95, 0.72, 0.85), 2.0, true)
	draw_circle(Vector2.ZERO, 3.2, Color.WHITE)

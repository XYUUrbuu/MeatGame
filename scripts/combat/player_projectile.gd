class_name PlayerProjectile
extends Area2D
## 玩家池化投射物（Layer 3: player_hitbox，仅检测 Layer 2: enemy_body）。
##
## 统一承载 W02【弹幕键帽冲锋枪】发光 RGB 键帽弹道与 W01【折叠机械太刀】暴击穿透剑气；
## 全程由 PoolManager 复用，禁止使用敌方独占的高危纯红/品红核心色（对齐 GDD 9.4）。

## 物理层位掩码常量。
const LAYER_PLAYER_HITBOX: int = 1 << 2
const LAYER_ENEMY_BODY: int = 1 << 1
## 渲染层级（GDD 9.4：玩家投射物与刀光独占 80–95；巨型卡车固定 Z=20 低于敌方弹幕）。
const PROJECTILE_Z_INDEX: int = 86
const TRUCK_Z_INDEX: int = 20

const _MAX_TRAIL_POINTS: int = 6

## 投射物视觉与行为原型。
enum Mode {
	KEYCAP = 0,
	SWORD_WAVE = 1,
	TRUCK = 2,
}

## 当前投射物模式。
var mode: Mode = Mode.KEYCAP
## 飞行方向单位向量。
var direction: Vector2 = Vector2.RIGHT
## 飞行速度（px/s）。
var speed_px: float = 760.0
## 最大射程（px）。
var max_range_px: float = 520.0
## 判定碰撞半径（px）。
var hit_radius_px: float = 10.0
## 剩余可穿透敌人次数（0 表示命中首个目标后回收）。
var pierce_remaining: int = 0
## 命中施加的击退冲量（px/s）。
var knockback_impulse: float = 135.0
## 投射物 HDR 发光主色。
var accent_color: Color = Color(0.45, 2.05, 2.40, 1.0)
## 绑定的防递归攻击上下文。
var attack_context: AttackContext = null

var _traveled_px: float = 0.0
var _forced_crit_roll: float = -1.0
var _forced_super_crit_roll: float = -1.0
var _hit_target_ids: Dictionary = {}
var _trail_world_points: PackedVector2Array = PackedVector2Array()
var _collision_shape: CollisionShape2D = null
var _active: bool = false

func _init() -> void:
	collision_layer = LAYER_PLAYER_HITBOX
	collision_mask = LAYER_ENEMY_BODY
	monitoring = true
	monitorable = false
	z_index = PROJECTILE_Z_INDEX

func _ready() -> void:
	_ensure_collision_shape()

func _physics_process(delta: float) -> void:
	if not _active:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
	if entity_delta <= 0.0:
		return
	step_projectile(entity_delta)

## 配置投射物运行参数并激活飞行与尾迹采样。
func launch(
	p_mode: Mode,
	origin: Vector2,
	p_direction: Vector2,
	p_speed_px: float,
	p_max_range_px: float,
	p_hit_radius_px: float,
	p_pierce_count: int,
	p_knockback: float,
	p_color: Color,
	p_context: AttackContext,
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0
) -> void:
	mode = p_mode
	z_index = TRUCK_Z_INDEX if mode == Mode.TRUCK else PROJECTILE_Z_INDEX
	global_position = origin
	direction = p_direction.normalized() if p_direction.length_squared() > 0.0001 else Vector2.RIGHT
	rotation = direction.angle()
	speed_px = maxf(p_speed_px, 1.0)
	max_range_px = maxf(p_max_range_px, 1.0)
	hit_radius_px = maxf(p_hit_radius_px, 2.0)
	pierce_remaining = maxi(p_pierce_count, 0)
	knockback_impulse = maxf(p_knockback, 0.0)
	accent_color = p_color
	attack_context = p_context
	_traveled_px = 0.0
	_forced_crit_roll = forced_crit_roll
	_forced_super_crit_roll = forced_super_crit_roll
	_hit_target_ids.clear()
	_trail_world_points.clear()
	_trail_world_points.append(origin)
	_active = true
	monitoring = true
	_ensure_collision_shape()
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = hit_radius_px
	queue_redraw()

## 推进投射物位移、尾迹采样与命中结算（返回本步命中的目标数量；供实机与测试共用）。
func step_projectile(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if not _active or combat_delta <= 0.0:
		return 0
	var step_dist: float = speed_px * combat_delta
	var prev_pos: Vector2 = global_position
	global_position += direction * step_dist
	_traveled_px += step_dist
	_record_trail_point(global_position)

	var hits: int = _resolve_hits(prev_pos, global_position, candidate_enemies, use_override_enemies)
	if not _active:
		return hits

	if _traveled_px >= max_range_px:
		_recycle()
		return hits

	queue_redraw()
	return hits

## 对象池借出钩子。
func on_pool_acquired() -> void:
	collision_layer = LAYER_PLAYER_HITBOX
	collision_mask = LAYER_ENEMY_BODY
	monitoring = true
	monitorable = false
	z_index = PROJECTILE_Z_INDEX

## 对象池回收钩子：清空上下文引用与命中去重表，防止状态泄漏。
func on_pool_released() -> void:
	_active = false
	monitoring = false
	attack_context = null
	_hit_target_ids.clear()
	_trail_world_points.clear()
	_traveled_px = 0.0
	_forced_crit_roll = -1.0
	_forced_super_crit_roll = -1.0

func _resolve_hits(
	seg_start: Vector2,
	seg_end: Vector2,
	candidate_enemies: Array[Node2D],
	use_override_enemies: bool
) -> int:
	if attack_context == null:
		return 0
	var targets: Array[Node2D] = []
	if use_override_enemies:
		targets = candidate_enemies
	else:
		if is_inside_tree():
			for body: Node2D in get_overlapping_bodies():
				targets.append(body)
			for node: Node in get_tree().get_nodes_in_group(&"enemies"):
				if node is Node2D:
					var enemy_node: Node2D = node as Node2D
					if not targets.has(enemy_node):
						targets.append(enemy_node)

	var hits: int = 0
	for target: Node2D in targets:
		if not _active:
			break
		if target == null or not is_instance_valid(target):
			continue
		var tid: int = target.get_instance_id()
		if _hit_target_ids.has(tid):
			continue
		if target.has_method(&"is_alive") and not bool(target.call(&"is_alive")):
			continue
		var target_radius: float = float(target.call(&"get_hit_radius_px")) if target.has_method(&"get_hit_radius_px") else 18.0
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(target.global_position, seg_start, seg_end)
		var combined_r: float = hit_radius_px + target_radius
		if closest.distance_squared_to(target.global_position) > combined_r * combined_r:
			continue

		_hit_target_ids[tid] = true
		hits += 1
		if knockback_impulse > 0.0 and target.has_method(&"apply_knockback"):
			target.call(&"apply_knockback", direction * knockback_impulse)
		DamagePipeline.process_damage(attack_context, target, _forced_crit_roll, _forced_super_crit_roll)
		if pierce_remaining <= 0:
			_recycle()
			break
		pierce_remaining -= 1
	return hits

func _record_trail_point(world_pos: Vector2) -> void:
	_trail_world_points.append(world_pos)
	while _trail_world_points.size() > _MAX_TRAIL_POINTS:
		_trail_world_points.remove_at(0)

func _recycle() -> void:
	_active = false
	if PoolManager.is_managed_node(self):
		PoolManager.release_node(self)
	else:
		queue_free()

func _ensure_collision_shape() -> void:
	if _collision_shape != null and is_instance_valid(_collision_shape):
		return
	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = hit_radius_px
	_collision_shape.shape = shape
	add_child(_collision_shape)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var count: int = _trail_world_points.size()
	if mode == Mode.KEYCAP:
		var kscale: float = maxf(hit_radius_px / 9.0, 0.6)
		if count >= 2:
			for i: int in range(1, count):
				var p0: Vector2 = to_local(_trail_world_points[i - 1])
				var p1: Vector2 = to_local(_trail_world_points[i])
				var t: float = float(i) / float(count - 1)
				var outer_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.28 * op)
				var col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.68 * op)
				draw_line(p0, p1, outer_col, lerpf(6.0, 16.0, t) * kscale, true)
				draw_line(p0, p1, col, lerpf(2.5, 8.5, t) * kscale, true)
				draw_line(p0, p1, Color(1.75, 1.95, 2.10, t * 0.52 * op), lerpf(1.0, 3.2, t) * kscale, true)
		# 外围等离子柔光晕 + 赛博机械发光键帽轮廓（按 hit_radius_px 等比缩放）
		draw_circle(Vector2.ZERO, 13.5 * kscale, Color(accent_color.r, accent_color.g, accent_color.b, 0.24 * op))
		draw_rect(Rect2(-9.5 * kscale, -7.5 * kscale, 19.0 * kscale, 15.0 * kscale), Color(0.05, 0.06, 0.12, 0.96 * op), true)
		draw_rect(Rect2(-7.8 * kscale, -5.8 * kscale, 15.6 * kscale, 11.6 * kscale), Color(accent_color.r, accent_color.g, accent_color.b, 0.98 * op), true)
		draw_rect(Rect2(-4.5 * kscale, -3.5 * kscale, 9.0 * kscale, 6.2 * kscale), Color(1.65, 1.85, 1.98, 0.96 * op), true)
		# 前端推进尖端星芒
		draw_circle(Vector2(9.5 * kscale, 0.0), 3.4 * kscale, Color(1.85, 2.15, 2.25, 0.92 * op))
	elif mode == Mode.TRUCK:
		# W04 次元裂隙发光大运卡车（Z=20，新增超音速马赫激波锥 + 音爆光环 + 双排离子尾焰）
		var fade_t: float = (1.0 - clampf((_traveled_px / maxf(max_range_px, 1.0) - 0.84) / 0.16, 0.0, 1.0)) * op
		var half_w: float = hit_radius_px
		var cargo_len: float = half_w * 2.15
		var cab_len: float = half_w * 0.92
		var total_front: float = cab_len
		var total_back: float = -cargo_len
		if count >= 2:
			for i: int in range(1, count):
				var p_local: Vector2 = to_local(_trail_world_points[i - 1])
				var ratio: float = float(i) / float(count)
				var wake_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, ratio * 0.26 * fade_t)
				draw_rect(Rect2(p_local.x - cargo_len * 0.65, p_local.y - half_w * 0.86, cargo_len * 0.5, half_w * 1.72), wake_col, true)
		# 双排高速喷射等离子尾焰（两个独立 3 顶点凸三角形）
		var flame_len: float = half_w * (1.35 + 0.35 * sin(_traveled_px * 0.08))
		for fy_sgn: float in [-1.0, 1.0]:
			var fy: float = fy_sgn * half_w * 0.52
			var f_top: Vector2 = Vector2(total_back, fy - half_w * 0.22)
			var f_bot: Vector2 = Vector2(total_back, fy + half_w * 0.22)
			var f_tip: Vector2 = Vector2(total_back - flame_len, fy)
			draw_colored_polygon(PackedVector2Array([f_top, f_bot, f_tip]), Color(0.32, 1.65, 2.15, 0.62 * fade_t))
			draw_colored_polygon(PackedVector2Array([
				Vector2(total_back, fy - half_w * 0.10),
				Vector2(total_back, fy + half_w * 0.10),
				Vector2(total_back - flame_len * 0.62, fy),
			]), Color(1.95, 1.65, 0.42, 0.90 * fade_t))
		# 双前照灯高能光束（严格凸梯形）
		var beam_col: Color = Color(0.52, 1.85, 2.15, 0.24 * fade_t)
		var beam_len: float = half_w * 2.35
		draw_colored_polygon(PackedVector2Array([
			Vector2(total_front, -half_w * 0.72),
			Vector2(total_front + beam_len, -half_w * 1.24),
			Vector2(total_front + beam_len, half_w * 1.24),
			Vector2(total_front, half_w * 0.72),
		]), beam_col)
		# 车头超音速空间撕裂马赫激波（V 形双线 + 垂直音爆椭圆环）
		var mach_tip: Vector2 = Vector2(total_front + half_w * 0.48, 0.0)
		var mach_u: Vector2 = Vector2(total_back * 0.35, -half_w * 1.68)
		var mach_d: Vector2 = Vector2(total_back * 0.35, half_w * 1.68)
		draw_line(mach_tip, mach_u, Color(0.35, 1.85, 2.25, 0.84 * fade_t), 4.2, true)
		draw_line(mach_tip, mach_d, Color(0.35, 1.85, 2.25, 0.84 * fade_t), 4.2, true)
		draw_line(mach_tip + Vector2(-10.0, 0.0), mach_u + Vector2(-14.0, -8.0), Color(1.85, 0.34, 1.75, 0.58 * fade_t), 2.6, true)
		draw_line(mach_tip + Vector2(-10.0, 0.0), mach_d + Vector2(-14.0, 8.0), Color(1.85, 0.34, 1.75, 0.58 * fade_t), 2.6, true)
		draw_set_transform(Vector2(total_front * 0.4, 0.0), 0.0, Vector2(0.32, 1.0))
		draw_arc(Vector2.ZERO, half_w * 1.42, 0.0, TAU, 32, Color(1.65, 2.15, 2.35, 0.76 * fade_t), 3.6, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 半透明发光货箱主体（遵守 GDD 中心 Alpha 节制避免盖住预警）
		var body_fill: Color = Color(0.18, 0.66, 0.88, 0.34 * fade_t)
		var rim_col_t: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.95 * fade_t)
		var gold_col: Color = Color(1.85, 1.50, 0.32, 0.88 * fade_t)
		var cargo_rect: Rect2 = Rect2(total_back, -half_w * 0.92, cargo_len - 4.0, half_w * 1.84)
		draw_rect(cargo_rect, body_fill, true)
		draw_rect(cargo_rect, rim_col_t, false, 4.0)
		draw_line(Vector2(total_back + 12.0, -half_w * 0.56), Vector2(-12.0, -half_w * 0.56), gold_col, 3.0)
		draw_line(Vector2(total_back + 12.0, half_w * 0.56), Vector2(-12.0, half_w * 0.56), gold_col, 3.0)
		# 驾驶室与高亮保险杠
		var cab_rect: Rect2 = Rect2(0.0, -half_w * 0.84, cab_len, half_w * 1.68)
		draw_rect(cab_rect, Color(0.75, 0.94, 1.0, 0.42 * fade_t), true)
		draw_rect(cab_rect, Color(1.65, 2.15, 2.45, 0.96 * fade_t), false, 3.8)
		draw_rect(Rect2(cab_len * 0.44, -half_w * 0.66, cab_len * 0.34, half_w * 1.32), Color(0.28, 1.55, 1.95, 0.58 * fade_t), true)
		draw_circle(Vector2(total_front - 3.0, -half_w * 0.58), 6.0, gold_col)
		draw_circle(Vector2(total_front - 3.0, half_w * 0.58), 6.0, gold_col)
	else:
		# W01 暴击穿透新月剑气（3 层交错新月残影 + 锯齿电弧附刃 + 刃尖星芒）
		var fade: float = (1.0 - clampf((_traveled_px / maxf(max_range_px, 1.0) - 0.68) / 0.32, 0.0, 1.0)) * op
		if count >= 2:
			for i: int in range(1, count):
				var p_local: Vector2 = to_local(_trail_world_points[i - 1])
				var t: float = float(i) / float(count)
				var ghost_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.36 * fade)
				draw_arc(p_local + Vector2(-12.0, 0.0), hit_radius_px * 0.96, -1.14, 1.14, 22, ghost_col, 8.5 * t, true)
		var wscale: float = clampf(hit_radius_px / 30.0, 0.85, 2.4)
		var rim_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.92 * fade)
		var magenta_rim: Color = Color(1.85, 0.28, 0.92, 0.62 * fade)
		var core_col: Color = Color(1.88, 2.25, 2.45, fade)
		draw_arc(Vector2(-15.0, 0.0), hit_radius_px * 1.06, -1.22, 1.22, 24, magenta_rim, 14.0 * wscale, true)
		draw_arc(Vector2(-12.0, 0.0), hit_radius_px, -1.18, 1.18, 24, rim_col, 11.0 * wscale, true)
		draw_arc(Vector2(-10.0, 0.0), hit_radius_px * 0.98, -1.04, 1.04, 24, core_col, 5.2 * wscale, true)
		# 剑气弧顶锯齿高压电丝
		var arc_bolt: PackedVector2Array = PackedVector2Array()
		for b: int in range(9):
			var ba: float = lerpf(-1.05, 1.05, float(b) / 8.0)
			var jit: float = sin(_traveled_px * 0.15 + float(b) * 2.8) * (4.5 * wscale)
			arc_bolt.append(Vector2(-10.0, 0.0) + Vector2.from_angle(ba) * (hit_radius_px + jit))
		draw_polyline(arc_bolt, Color(1.95, 1.72, 0.38, 0.92 * fade), 2.4 * wscale, true)
		# 剑锋前端星芒闪光
		var tip_pos: Vector2 = Vector2(-10.0 + hit_radius_px, 0.0)
		draw_line(tip_pos + Vector2(-10.0, 0.0), tip_pos + Vector2(12.0, 0.0), core_col, 2.8 * wscale, true)
		draw_line(tip_pos + Vector2(0.0, -10.0), tip_pos + Vector2(0.0, 10.0), core_col, 2.8 * wscale, true)

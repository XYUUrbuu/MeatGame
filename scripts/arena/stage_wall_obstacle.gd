class_name StageWallObstacle
extends StaticBody2D
## 三关协调主题不可通行竞技场墙体 / 结构立柱障碍物（Layer 7: environment）。
##
## 设计契约：
## - 真实 StaticBody2D + RectangleShape2D（collision_layer = 1 << 6），与竞技场边界墙同层，
##   主角（PlayerController）与敌人（EnemyBase）均无法穿透，贴墙自动顺滑滑动；
## - 低饱和 2.5D 建筑体块绘制（柔和接地投影 + 暗色南立面 + 倒角顶面 + 克制主题饰边），
##   严格对齐三关低饱和地板色板，绝不抢敌方高纯红/品红弹幕视线；
## - 提供零开销静态空间查询接口（点阻挡、线段命中、圆推出、切向绕墙引导、安全空位检索），
##   供敌人防卡墙、刷怪、突发事件、动态建筑与投射物碰撞共用。

## Layer 7: environment（对齐 project.godot 与 BoundaryWalls）。
const LAYER_ENVIRONMENT: int = 1 << 6
const WALL_Z_INDEX: int = 18
const WALL_GROUP: StringName = &"stage_wall_obstacles"
const SPAWN_CLEAR_RADIUS_PX: float = 380.0
const MIN_CORRIDOR_CLEARANCE_PX: float = 260.0
const _STAGE2_REDRAW_INTERVAL_SEC: float = 0.16
const _EPSILON: float = 1e-6

enum WallArchetype {
	PARTITION = 0,
	PILLAR = 1,
	BULKHEAD = 2,
}

static var _active_walls: Array[StageWallObstacle] = []
static var _cached_walls: Array[StageWallObstacle] = []
static var _wall_bounds: PackedFloat32Array = PackedFloat32Array()
static var _wall_count: int = 0
static var _union_min_x: float = 0.0
static var _union_min_y: float = 0.0
static var _union_max_x: float = 0.0
static var _union_max_y: float = 0.0
static var _wall_cache_dirty: bool = true
static var _wall_cache_frame: int = -1

@export var wall_size: Vector2 = Vector2(200.0, 48.0)
@export var stage_id: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
@export var archetype: WallArchetype = WallArchetype.PARTITION

var _collision_shape: CollisionShape2D = null
var _phase: float = 0.0
var _redraw_accum: float = 0.0
var _seed_offset: float = 0.0

func _init() -> void:
	collision_layer = LAYER_ENVIRONMENT
	collision_mask = 0
	z_index = WALL_Z_INDEX

func _enter_tree() -> void:
	set_notify_transform(true)
	if not is_in_group(WALL_GROUP):
		add_to_group(WALL_GROUP)
	if not _active_walls.has(self):
		_active_walls.append(self)
	_wall_cache_dirty = true

func _exit_tree() -> void:
	_active_walls.erase(self)
	_wall_cache_dirty = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_wall_cache_dirty = true

func _ready() -> void:
	collision_layer = LAYER_ENVIRONMENT
	collision_mask = 0
	z_index = WALL_Z_INDEX
	_seed_offset = fposmod(absf(position.x * 0.013 + position.y * 0.017), TAU)
	_ensure_collision_shape()
	set_process(stage_id == RunConfig.StageId.STAGE2_SERVER_ROOM)
	_wall_cache_dirty = true
	queue_redraw()

## 配置墙体尺寸、所属关卡主题与建筑形态并同步碰撞体与渲染。
func configure(
	p_size: Vector2,
	p_stage_id: RunConfig.StageId,
	p_archetype: WallArchetype = WallArchetype.PARTITION
) -> void:
	wall_size = Vector2(maxf(p_size.x, 32.0), maxf(p_size.y, 32.0))
	stage_id = p_stage_id
	archetype = p_archetype
	_seed_offset = fposmod(absf(position.x * 0.013 + position.y * 0.017), TAU)
	_ensure_collision_shape()
	set_process(stage_id == RunConfig.StageId.STAGE2_SERVER_ROOM)
	_wall_cache_dirty = true
	queue_redraw()

func _process(delta: float) -> void:
	if stage_id != RunConfig.StageId.STAGE2_SERVER_ROOM:
		set_process(false)
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	_phase += dt * 2.2
	_redraw_accum += dt
	if _redraw_accum >= _STAGE2_REDRAW_INTERVAL_SEC:
		_redraw_accum = 0.0
		queue_redraw()

## 返回墙体在世界坐标系中的物理占地矩形（与 RectangleShape2D 精准一致）。
func get_world_rect() -> Rect2:
	var center: Vector2 = global_position if is_inside_tree() else position
	return Rect2(center - wall_size * 0.5, wall_size)

func _ensure_collision_shape() -> void:
	if _collision_shape == null or not is_instance_valid(_collision_shape):
		for child: Node in get_children():
			if child is CollisionShape2D:
				_collision_shape = child as CollisionShape2D
				break
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		_collision_shape.name = "WallCollisionShape"
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = wall_size
		_collision_shape.shape = rect_shape
		add_child(_collision_shape)
	elif _collision_shape.shape is RectangleShape2D:
		(_collision_shape.shape as RectangleShape2D).size = wall_size
	else:
		var new_shape: RectangleShape2D = RectangleShape2D.new()
		new_shape.size = wall_size
		_collision_shape.shape = new_shape

# ==============================================================================
# 三关建筑布局规格与静态空间查询 API
# ==============================================================================

## 返回指定关卡的和谐墙体布局配置（6–10 座，出生点周边 >= 380px 无墙，通道净宽 >= 260px，无死胡同）。
static func get_stage_wall_specs(p_stage: RunConfig.StageId) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	match p_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			# 二关《霓虹服务器机房》：8 座机柜方块精准落在地板机柜基座上 + 2 座南北液冷隔舱壁（避开全部热喷口）
			for pos: Vector2 in [
				Vector2(-720.0, -240.0),
				Vector2(720.0, -240.0),
				Vector2(-720.0, 240.0),
				Vector2(720.0, 240.0),
				Vector2(-720.0, -720.0),
				Vector2(720.0, -720.0),
				Vector2(-720.0, 720.0),
				Vector2(720.0, 720.0),
			]:
				specs.append({
					"pos": pos,
					"size": Vector2(184.0, 64.0),
					"archetype": WallArchetype.BULKHEAD,
				})
			specs.append({
				"pos": Vector2(0.0, -820.0),
				"size": Vector2(180.0, 56.0),
				"archetype": WallArchetype.PARTITION,
			})
			specs.append({
				"pos": Vector2(0.0, 820.0),
				"size": Vector2(180.0, 56.0),
				"archetype": WallArchetype.PARTITION,
			})
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			# 三关《赛博春节不夜城》：4 座石雕朱漆庭院立柱（环守福字广场外角）+ 4 座庙会朱砖院墙 + 2 座南北影壁
			for pillar_pos: Vector2 in [
				Vector2(-580.0, -350.0),
				Vector2(580.0, -350.0),
				Vector2(-580.0, 350.0),
				Vector2(580.0, 350.0),
			]:
				specs.append({
					"pos": pillar_pos,
					"size": Vector2(88.0, 88.0),
					"archetype": WallArchetype.PILLAR,
				})
			for wall_pos: Vector2 in [
				Vector2(-700.0, -780.0),
				Vector2(700.0, -780.0),
				Vector2(-700.0, 780.0),
				Vector2(700.0, 780.0),
			]:
				specs.append({
					"pos": wall_pos,
					"size": Vector2(220.0, 48.0),
					"archetype": WallArchetype.PARTITION,
				})
			specs.append({
				"pos": Vector2(0.0, -960.0),
				"size": Vector2(200.0, 48.0),
				"archetype": WallArchetype.PARTITION,
			})
			specs.append({
				"pos": Vector2(0.0, 960.0),
				"size": Vector2(200.0, 48.0),
				"archetype": WallArchetype.PARTITION,
			})
		_:
			# 一关《赛博写字楼》：4 道玻璃混凝土工位隔断（贴合四大工位岛中轴）+ 4 座倒角结构承重柱 + 2 道南北大堂隔断
			for bay_pos: Vector2 in [
				Vector2(-650.0, -520.0),
				Vector2(650.0, -520.0),
				Vector2(-650.0, 520.0),
				Vector2(650.0, 520.0),
			]:
				specs.append({
					"pos": bay_pos,
					"size": Vector2(220.0, 48.0),
					"archetype": WallArchetype.PARTITION,
				})
			for col_pos: Vector2 in [
				Vector2(-1000.0, -240.0),
				Vector2(1000.0, -240.0),
				Vector2(-1000.0, 240.0),
				Vector2(1000.0, 240.0),
			]:
				specs.append({
					"pos": col_pos,
					"size": Vector2(88.0, 88.0),
					"archetype": WallArchetype.PILLAR,
				})
			specs.append({
				"pos": Vector2(0.0, -960.0),
				"size": Vector2(196.0, 48.0),
				"archetype": WallArchetype.PARTITION,
			})
			specs.append({
				"pos": Vector2(0.0, 960.0),
				"size": Vector2(196.0, 48.0),
				"archetype": WallArchetype.PARTITION,
			})
	return specs

## 返回当前场景中是否存在活跃有效墙体（零分配快速检查）。
static func has_active_walls() -> bool:
	_ensure_wall_cache()
	return _wall_count > 0

## 每物理帧至多重建一次紧凑扁平 AABB 缓存（[x0, y0, x1, y1]）与全局联合包围盒，消除 150 怪潮下的重复节点有效性检查。
static func _ensure_wall_cache() -> void:
	var cur_frame: int = Engine.get_physics_frames()
	if not _wall_cache_dirty and _wall_cache_frame == cur_frame:
		return
	_wall_cache_dirty = false
	_wall_cache_frame = cur_frame
	_cached_walls.clear()
	var valid_count: int = 0
	var need_prune: bool = false
	for w: StageWallObstacle in _active_walls:
		if w != null and is_instance_valid(w) and w.is_inside_tree() and not w.is_queued_for_deletion():
			_cached_walls.append(w)
			valid_count += 1
		else:
			need_prune = true
	if need_prune:
		_active_walls = _cached_walls.duplicate()
	_wall_count = valid_count
	_wall_bounds.resize(valid_count * 4)
	if valid_count == 0:
		_union_min_x = 0.0
		_union_min_y = 0.0
		_union_max_x = 0.0
		_union_max_y = 0.0
		return
	var umin_x: float = INF
	var umin_y: float = INF
	var umax_x: float = -INF
	var umax_y: float = -INF
	for i: int in range(valid_count):
		var w: StageWallObstacle = _cached_walls[i]
		var c: Vector2 = w.global_position
		var hx: float = w.wall_size.x * 0.5
		var hy: float = w.wall_size.y * 0.5
		var x0: float = c.x - hx
		var y0: float = c.y - hy
		var x1: float = c.x + hx
		var y1: float = c.y + hy
		var base: int = i * 4
		_wall_bounds[base] = x0
		_wall_bounds[base + 1] = y0
		_wall_bounds[base + 2] = x1
		_wall_bounds[base + 3] = y1
		if x0 < umin_x:
			umin_x = x0
		if y0 < umin_y:
			umin_y = y0
		if x1 > umax_x:
			umax_x = x1
		if y1 > umax_y:
			umax_y = y1
	_union_min_x = umin_x
	_union_min_y = umin_y
	_union_max_x = umax_x
	_union_max_y = umax_y

## 返回当前场景中全部活跃有效的墙体障碍物列表。
static func get_active_walls() -> Array[StageWallObstacle]:
	_wall_cache_dirty = true
	_ensure_wall_cache()
	return _cached_walls.duplicate()

## 清空静态活跃墙体缓存（场景重置或退出时调用）。
static func clear_active_walls() -> void:
	_active_walls.clear()
	_cached_walls.clear()
	_wall_bounds.resize(0)
	_wall_count = 0
	_wall_cache_dirty = true
	_wall_cache_frame = -1

## 单遍快速检测实体从 pos_a 移动到 pos_b（带外扩半径 margin）的包围盒是否接近任意墙体，用于 EnemyBase 快速内区位移判定。
static func is_motion_near_any_wall(pos_a: Vector2, pos_b: Vector2, margin: float) -> bool:
	_ensure_wall_cache()
	if _wall_count == 0:
		return false
	var pad: float = maxf(margin, 0.0)
	var min_x: float = minf(pos_a.x, pos_b.x) - pad
	var max_x: float = maxf(pos_a.x, pos_b.x) + pad
	if max_x < _union_min_x or min_x > _union_max_x:
		return false
	var min_y: float = minf(pos_a.y, pos_b.y) - pad
	var max_y: float = maxf(pos_a.y, pos_b.y) + pad
	if max_y < _union_min_y or min_y > _union_max_y:
		return false
	for i: int in range(_wall_count):
		var base: int = i * 4
		if max_x >= _wall_bounds[base] and min_x <= _wall_bounds[base + 2] and max_y >= _wall_bounds[base + 1] and min_y <= _wall_bounds[base + 3]:
			return true
	return false

## 判断指定世界坐标（含圆形安全外扩半径 margin）是否与任一不可通行墙体发生重叠。
static func is_point_blocked_by_wall(pos: Vector2, margin: float = 0.0) -> bool:
	_ensure_wall_cache()
	if _wall_count == 0:
		return false
	var pad: float = maxf(margin, 0.0)
	var px: float = pos.x
	var py: float = pos.y
	if px + pad < _union_min_x or px - pad > _union_max_x or py + pad < _union_min_y or py - pad > _union_max_y:
		return false
	var pad_sq: float = pad * pad
	for i: int in range(_wall_count):
		var base: int = i * 4
		var x0: float = _wall_bounds[base]
		var y0: float = _wall_bounds[base + 1]
		var x1: float = _wall_bounds[base + 2]
		var y1: float = _wall_bounds[base + 3]
		if px + pad < x0 or px - pad > x1 or py + pad < y0 or py - pad > y1:
			continue
		if pad <= _EPSILON:
			if px >= x0 and px <= x1 and py >= y0 and py <= y1:
				return true
		else:
			var cx: float = clampf(px, x0, x1)
			var cy: float = clampf(py, y0, y1)
			var dx: float = px - cx
			var dy: float = py - cy
			if dx * dx + dy * dy < pad_sq:
				return true
	return false

## 线段-墙体相交检测（梁-巴斯基 slab 算法）：若命中返回首个碰撞世界坐标，未命中返回 Vector2.INF。
static func get_segment_hit_point(seg_start: Vector2, seg_end: Vector2, margin: float = 0.0) -> Vector2:
	_ensure_wall_cache()
	if _wall_count == 0:
		return Vector2.INF
	var pad: float = maxf(margin, 0.0)
	var smin_x: float = minf(seg_start.x, seg_end.x) - pad
	var smax_x: float = maxf(seg_start.x, seg_end.x) + pad
	if smax_x < _union_min_x or smin_x > _union_max_x:
		return Vector2.INF
	var smin_y: float = minf(seg_start.y, seg_end.y) - pad
	var smax_y: float = maxf(seg_start.y, seg_end.y) + pad
	if smax_y < _union_min_y or smin_y > _union_max_y:
		return Vector2.INF
	var seg_vec: Vector2 = seg_end - seg_start
	var best_t: float = 2.0
	for i: int in range(_wall_count):
		var base: int = i * 4
		var x0: float = _wall_bounds[base] - pad
		var y0: float = _wall_bounds[base + 1] - pad
		var x1: float = _wall_bounds[base + 2] + pad
		var y1: float = _wall_bounds[base + 3] + pad
		if smax_x < x0 or smin_x > x1 or smax_y < y0 or smin_y > y1:
			continue
		var t_hit: float = _ray_bounds_first_hit_t(seg_start.x, seg_start.y, seg_vec.x, seg_vec.y, x0, y0, x1, y1)
		if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
			best_t = t_hit
	if best_t <= 1.0:
		return seg_start + seg_vec * best_t
	return Vector2.INF

## 快速判断线段是否与任一墙体相交。
static func does_segment_hit_wall(seg_start: Vector2, seg_end: Vector2, margin: float = 0.0) -> bool:
	return get_segment_hit_point(seg_start, seg_end, margin).is_finite()

## 将与墙体重叠的圆形实体平滑推出至最近的合法外部边缘（防止击退/传送/瞬移穿墙卡死）。
static func resolve_circle_collision(pos: Vector2, radius: float) -> Vector2:
	_ensure_wall_cache()
	if _wall_count == 0:
		return pos
	var resolved: Vector2 = pos
	var r: float = maxf(radius, 1.0)
	var r_sq: float = r * r
	for _pass: int in range(2):
		var moved: bool = false
		for i: int in range(_wall_count):
			var base: int = i * 4
			var x0: float = _wall_bounds[base]
			var y0: float = _wall_bounds[base + 1]
			var x1: float = _wall_bounds[base + 2]
			var y1: float = _wall_bounds[base + 3]
			if resolved.x + r < x0 or resolved.x - r > x1 or resolved.y + r < y0 or resolved.y - r > y1:
				continue
			var cx: float = clampf(resolved.x, x0, x1)
			var cy: float = clampf(resolved.y, y0, y1)
			var dx: float = resolved.x - cx
			var dy: float = resolved.y - cy
			var dist_sq: float = dx * dx + dy * dy
			if dist_sq < r_sq:
				if dist_sq > _EPSILON:
					var dist: float = sqrt(dist_sq)
					var push: float = (r - dist + 0.5) / dist
					resolved.x += dx * push
					resolved.y += dy * push
				else:
					# 圆心落在矩形内部：向距离最近的 4 条边之一推出
					var dl: float = absf(resolved.x - x0)
					var dr: float = absf(x1 - resolved.x)
					var dt_edge: float = absf(resolved.y - y0)
					var db: float = absf(y1 - resolved.y)
					var min_d: float = minf(minf(dl, dr), minf(dt_edge, db))
					if min_d == dl:
						resolved.x = x0 - r - 0.5
					elif min_d == dr:
						resolved.x = x1 + r + 0.5
					elif min_d == dt_edge:
						resolved.y = y0 - r - 0.5
					else:
						resolved.y = y1 + r + 0.5
				moved = true
		if not moved:
			break
	return resolved

## 当敌人沿 desired_dir 追击玩家且正前方受墙体阻挡时，计算顺滑绕过最近墙角的切向转向单位方向。
static func compute_wall_avoidance_steering(
	pos: Vector2,
	desired_dir: Vector2,
	radius: float,
	prefer_sign: float = 1.0
) -> Vector2:
	if desired_dir.length_squared() <= _EPSILON:
		return Vector2.ZERO
	var dir: Vector2 = desired_dir.normalized()
	_ensure_wall_cache()
	if _wall_count == 0:
		return dir
	var look_dist: float = maxf(radius, 12.0) + 34.0
	var r_pad: float = maxf(radius, 10.0) + 4.0
	var seg_dx: float = dir.x * look_dist
	var seg_dy: float = dir.y * look_dist
	var end_x: float = pos.x + seg_dx
	var end_y: float = pos.y + seg_dy
	var smin_x: float = minf(pos.x, end_x) - r_pad
	var smax_x: float = maxf(pos.x, end_x) + r_pad
	if smax_x < _union_min_x or smin_x > _union_max_x:
		return dir
	var smin_y: float = minf(pos.y, end_y) - r_pad
	var smax_y: float = maxf(pos.y, end_y) + r_pad
	if smax_y < _union_min_y or smin_y > _union_max_y:
		return dir
	var blocking_idx: int = -1
	var best_t: float = 2.0
	for i: int in range(_wall_count):
		var base: int = i * 4
		var x0: float = _wall_bounds[base] - r_pad
		var y0: float = _wall_bounds[base + 1] - r_pad
		var x1: float = _wall_bounds[base + 2] + r_pad
		var y1: float = _wall_bounds[base + 3] + r_pad
		if smax_x < x0 or smin_x > x1 or smax_y < y0 or smin_y > y1:
			continue
		var t_hit: float = _ray_bounds_first_hit_t(pos.x, pos.y, seg_dx, seg_dy, x0, y0, x1, y1)
		if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
			best_t = t_hit
			blocking_idx = i
	if blocking_idx < 0:
		return dir

	var b: int = blocking_idx * 4
	var bx0: float = _wall_bounds[b]
	var by0: float = _wall_bounds[b + 1]
	var bx1: float = _wall_bounds[b + 2]
	var by1: float = _wall_bounds[b + 3]
	var closest: Vector2 = Vector2(
		clampf(pos.x, bx0, bx1),
		clampf(pos.y, by0, by1)
	)
	var normal: Vector2 = pos - closest
	if normal.length_squared() <= _EPSILON:
		normal = -dir
	else:
		normal = normal.normalized()

	# 沿墙面切线方向选择距离更短、更易绕过墙角的一侧
	var tang_a: Vector2 = Vector2(-normal.y, normal.x)
	var tang_b: Vector2 = Vector2(normal.y, -normal.x)
	var center: Vector2 = Vector2((bx0 + bx1) * 0.5, (by0 + by1) * 0.5)
	var to_self: Vector2 = pos - center
	var dot_a: float = dir.dot(tang_a)
	var dot_b: float = dir.dot(tang_b)
	var chosen_tangent: Vector2 = tang_a
	if absf(dot_a - dot_b) > 0.12:
		chosen_tangent = tang_a if dot_a >= dot_b else tang_b
	else:
		# 几乎正垂直撞向墙面中线：偏向距离较近的端点角，彻底对称时由 prefer_sign 稳定破平
		var side_proj_a: float = to_self.dot(tang_a)
		if absf(side_proj_a) > 8.0:
			chosen_tangent = tang_a if side_proj_a >= 0.0 else tang_b
		else:
			chosen_tangent = tang_a if prefer_sign >= 0.0 else tang_b

	var blended: Vector2 = (chosen_tangent * 0.88 + normal * 0.14 + dir * 0.18).normalized()
	return blended if blended.length_squared() > _EPSILON else chosen_tangent

static func _ray_bounds_first_hit_t(
	ox: float,
	oy: float,
	dx: float,
	dy: float,
	x0: float,
	y0: float,
	x1: float,
	y1: float
) -> float:
	var t_min: float = 0.0
	var t_max: float = 1.0
	if absf(dx) <= _EPSILON:
		if ox < x0 or ox > x1:
			return -1.0
	else:
		var inv_x: float = 1.0 / dx
		var tx1: float = (x0 - ox) * inv_x
		var tx2: float = (x1 - ox) * inv_x
		if tx1 > tx2:
			var tmp_x: float = tx1
			tx1 = tx2
			tx2 = tmp_x
		if tx1 > t_min:
			t_min = tx1
		if tx2 < t_max:
			t_max = tx2
		if t_min > t_max:
			return -1.0
	if absf(dy) <= _EPSILON:
		if oy < y0 or oy > y1:
			return -1.0
	else:
		var inv_y: float = 1.0 / dy
		var ty1: float = (y0 - oy) * inv_y
		var ty2: float = (y1 - oy) * inv_y
		if ty1 > ty2:
			var tmp_y: float = ty1
			ty1 = ty2
			ty2 = tmp_y
		if ty1 > t_min:
			t_min = ty1
		if ty2 < t_max:
			t_max = ty2
		if t_min > t_max:
			return -1.0
	return t_min

## 在竞技场合法范围内就近查找一个不与任何墙体重叠的开阔世界坐标（保证生成物永不卡墙）。
static func find_safe_open_position(
	desired_pos: Vector2,
	margin: float = 36.0,
	fallback_center: Vector2 = Vector2.ZERO,
	arena_limit: float = 1280.0
) -> Vector2:
	var lim: float = maxf(arena_limit, 160.0)
	var clamped: Vector2 = Vector2(clampf(desired_pos.x, -lim, lim), clampf(desired_pos.y, -lim, lim))
	var pad: float = maxf(margin, 8.0)
	if not is_point_blocked_by_wall(clamped, pad):
		return clamped

	# 1. 优先尝试沿法线最小距离推出
	var pushed: Vector2 = resolve_circle_collision(clamped, pad + 6.0)
	pushed.x = clampf(pushed.x, -lim, lim)
	pushed.y = clampf(pushed.y, -lim, lim)
	if not is_point_blocked_by_wall(pushed, pad):
		return pushed

	# 2. 围绕期望坐标与兜底中心执行多环螺旋搜索
	for anchor: Vector2 in [clamped, fallback_center, Vector2.ZERO]:
		for ring: int in range(1, 8):
			var r: float = float(ring) * maxf(pad * 1.15, 56.0)
			for seg: int in range(12):
				var ang: float = (TAU * float(seg) / 12.0) + float(ring) * 0.25
				var cand: Vector2 = anchor + Vector2.from_angle(ang) * r
				cand.x = clampf(cand.x, -lim, lim)
				cand.y = clampf(cand.y, -lim, lim)
				if not is_point_blocked_by_wall(cand, pad):
					return cand
	return Vector2.ZERO

static func _ray_aabb_first_hit_t(origin: Vector2, delta: Vector2, rect: Rect2) -> float:
	if rect.has_point(origin):
		return 0.0
	var t_min: float = 0.0
	var t_max: float = 1.0
	if absf(delta.x) < _EPSILON:
		if origin.x < rect.position.x or origin.x > rect.end.x:
			return -1.0
	else:
		var inv_dx: float = 1.0 / delta.x
		var tx1: float = (rect.position.x - origin.x) * inv_dx
		var tx2: float = (rect.end.x - origin.x) * inv_dx
		if tx1 > tx2:
			var tmp_x: float = tx1
			tx1 = tx2
			tx2 = tmp_x
		t_min = maxf(t_min, tx1)
		t_max = minf(t_max, tx2)
		if t_min > t_max:
			return -1.0

	if absf(delta.y) < _EPSILON:
		if origin.y < rect.position.y or origin.y > rect.end.y:
			return -1.0
	else:
		var inv_dy: float = 1.0 / delta.y
		var ty1: float = (rect.position.y - origin.y) * inv_dy
		var ty2: float = (rect.end.y - origin.y) * inv_dy
		if ty1 > ty2:
			var tmp_y: float = ty1
			ty1 = ty2
			ty2 = tmp_y
		t_min = maxf(t_min, ty1)
		t_max = minf(t_max, ty2)
		if t_min > t_max:
			return -1.0
	return t_min if (t_min >= 0.0 and t_min <= 1.0) else -1.0

# ==============================================================================
# 三关和谐 2.5D 程序化建筑绘制（低饱和 · 柔和阴影 · 倒角顶面 · 不抢弹幕）
# ==============================================================================

func _draw() -> void:
	match stage_id:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_draw_stage2_server_block()
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			_draw_stage3_courtyard_wall()
		_:
			_draw_stage1_office_wall()

static func _make_chamfered_rect(rect: Rect2, bevel: float) -> PackedVector2Array:
	var b: float = clampf(bevel, 0.0, minf(rect.size.x, rect.size.y) * 0.42)
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	return PackedVector2Array([
		Vector2(x0 + b, y0),
		Vector2(x1 - b, y0),
		Vector2(x1, y0 + b),
		Vector2(x1, y1 - b),
		Vector2(x1 - b, y1),
		Vector2(x0 + b, y1),
		Vector2(x0, y1 - b),
		Vector2(x0, y0 + b),
	])

func _draw_closed_poly_outline(pts: PackedVector2Array, col: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, col, width, true)

func _draw_soft_ground_shadow(base_rect: Rect2, bevel: float, shadow_tint: Color) -> void:
	var outer_r: Rect2 = Rect2(base_rect.position + Vector2(8.0, 11.0), base_rect.size + Vector2(12.0, 12.0))
	var inner_r: Rect2 = Rect2(base_rect.position + Vector2(4.0, 6.0), base_rect.size + Vector2(5.0, 6.0))
	draw_colored_polygon(_make_chamfered_rect(outer_r, bevel + 4.0), Color(shadow_tint.r, shadow_tint.g, shadow_tint.b, shadow_tint.a * 0.45))
	draw_colored_polygon(_make_chamfered_rect(inner_r, bevel + 1.5), shadow_tint)

## 第一关《赛博写字楼》：深岩靛蓝磨砂玻璃混凝土隔断墙 & 倒角结构承重柱 + 淡薰衣草紫顶沿微饰边。
func _draw_stage1_office_wall() -> void:
	var hw: float = wall_size.x * 0.5
	var hh: float = wall_size.y * 0.5
	var roof_lift: float = 24.0 if archetype == WallArchetype.PILLAR else 20.0
	var bevel: float = 12.0 if archetype == WallArchetype.PILLAR else 8.0
	var base_rect: Rect2 = Rect2(-hw, -hh, wall_size.x, wall_size.y)
	var roof_rect: Rect2 = Rect2(-hw, -hh - roof_lift, wall_size.x, wall_size.y)

	_draw_soft_ground_shadow(base_rect, bevel, Color(0.015, 0.012, 0.035, 0.52))

	# 1. 较暗南向建筑立面（混凝土基座踢脚线 + 雾面玻璃立面幕墙 + 竖向金属窗梃）
	var body_poly: PackedVector2Array = _make_chamfered_rect(base_rect, bevel)
	draw_colored_polygon(body_poly, Color(0.175, 0.168, 0.265, 1.0))
	var facade_top: float = hh - roof_lift
	var facade_h: float = maxf(roof_lift - 3.0, 8.0)
	# 底部深炭石材踢脚线
	draw_rect(Rect2(-hw + bevel * 0.55, hh - 4.5, wall_size.x - bevel * 1.1, 4.0), Color(0.095, 0.090, 0.150, 0.98), true)
	# 立面雾面深蓝灰玻璃嵌板
	draw_rect(
		Rect2(-hw + bevel * 0.65, facade_top + 2.0, wall_size.x - bevel * 1.3, maxf(facade_h - 4.5, 6.0)),
		Color(0.230, 0.232, 0.355, 0.94),
		true
	)
	var rib_x: float = -hw + 28.0
	while rib_x < hw - 22.0:
		draw_line(Vector2(rib_x, facade_top + 1.5), Vector2(rib_x, hh - 4.0), Color(0.115, 0.110, 0.185, 0.90), 2.2)
		draw_line(Vector2(rib_x + 2.2, facade_top + 2.5), Vector2(rib_x + 2.2, hh - 5.0), Color(0.36, 0.37, 0.54, 0.32), 1.2)
		rib_x += 34.0
	draw_line(Vector2(-hw + bevel, hh), Vector2(hw - bevel, hh), Color(0.055, 0.050, 0.092, 0.96), 2.8)
	_draw_closed_poly_outline(body_poly, Color(0.075, 0.070, 0.125, 0.95), 2.0)

	# 2. 2.5D 倒角顶面（低饱和岩靛蓝建筑石材封边 + 内嵌磨砂玻璃顶板）
	var roof_poly: PackedVector2Array = _make_chamfered_rect(roof_rect, bevel)
	draw_colored_polygon(roof_poly, Color(0.310, 0.296, 0.435, 1.0))

	var inner_rect: Rect2 = roof_rect.grow(-6.5)
	if inner_rect.size.x > 14.0 and inner_rect.size.y > 10.0:
		var inner_poly: PackedVector2Array = _make_chamfered_rect(inner_rect, maxf(bevel - 3.0, 3.0))
		draw_colored_polygon(inner_poly, Color(0.228, 0.225, 0.345, 0.98))
		_draw_closed_poly_outline(inner_poly, Color(0.45, 0.41, 0.64, 0.62), 1.4)
		# 克制的建筑斜向玻璃反光微纹
		var sheen_x: float = inner_rect.position.x + 14.0
		while sheen_x < inner_rect.end.x - 18.0:
			var dx: float = minf(18.0, inner_rect.end.x - sheen_x)
			draw_line(
				Vector2(sheen_x, inner_rect.end.y - 3.0),
				Vector2(sheen_x + dx, inner_rect.position.y + 3.0),
				Color(0.62, 0.64, 0.86, 0.15),
				3.4
			)
			sheen_x += 44.0

	if archetype == WallArchetype.PILLAR:
		# 承重柱顶面双层倒角结构帽与四角金属锚点
		var c: Vector2 = roof_rect.get_center()
		var core_r: Rect2 = Rect2(c - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
		draw_colored_polygon(_make_chamfered_rect(core_r, 5.0), Color(0.345, 0.328, 0.485, 0.96))
		_draw_closed_poly_outline(_make_chamfered_rect(core_r, 5.0), Color(0.64, 0.56, 0.86, 0.72), 1.6)
		for corner_off: Vector2 in [
			Vector2(-25.0, -25.0), Vector2(25.0, -25.0),
			Vector2(-25.0, 25.0), Vector2(25.0, 25.0),
		]:
			draw_circle(c + corner_off, 2.8, Color(0.62, 0.58, 0.84, 0.72))

	# 淡薰衣草紫顶沿微饰边 + 北侧柔和受光高光（明度严格受控，零过曝）
	_draw_closed_poly_outline(roof_poly, Color(0.60, 0.52, 0.82, 0.78), 2.1)
	draw_line(
		Vector2(roof_rect.position.x + bevel, roof_rect.position.y + 1.2),
		Vector2(roof_rect.end.x - bevel, roof_rect.position.y + 1.2),
		Color(0.76, 0.70, 0.94, 0.62),
		2.0
	)

## 第二关《霓虹服务器机房》：深海军蓝服务器机柜组 / 液冷隔舱块 + 柔和冷青呼吸状态灯 + 金属倒角顶盖。
func _draw_stage2_server_block() -> void:
	var hw: float = wall_size.x * 0.5
	var hh: float = wall_size.y * 0.5
	var roof_lift: float = 22.0
	var bevel: float = 8.0
	var base_rect: Rect2 = Rect2(-hw, -hh, wall_size.x, wall_size.y)
	var roof_rect: Rect2 = Rect2(-hw, -hh - roof_lift, wall_size.x, wall_size.y)
	var breath: float = 0.5 + 0.5 * sin(_phase + _seed_offset)

	_draw_soft_ground_shadow(base_rect, bevel, Color(0.008, 0.020, 0.045, 0.56))

	# 1. 深海军蓝金属机柜南立面 + 散热百叶槽 + 柔和青色/琥珀微弱 LED 指示灯
	var body_poly: PackedVector2Array = _make_chamfered_rect(base_rect, bevel)
	draw_colored_polygon(body_poly, Color(0.115, 0.185, 0.285, 1.0))
	var facade_top: float = hh - roof_lift
	# 底部深钢底座条
	draw_rect(Rect2(-hw + bevel * 0.5, hh - 4.0, wall_size.x - bevel, 3.5), Color(0.055, 0.095, 0.155, 0.98), true)
	# 三道水平机柜散热百叶槽
	for sl: int in range(3):
		var sy: float = facade_top + 7.5 + float(sl) * 4.2
		draw_line(Vector2(-hw + 12.0, sy), Vector2(hw - 12.0, sy), Color(0.045, 0.080, 0.135, 0.96), 2.0)
	# 微弱状态指示灯（亮度严格低于 0.92，杜绝 HDR 刺眼泛白）
	var led_idx: int = 0
	var lx: float = -hw + 20.0
	while lx < hw - 18.0:
		var blink: float = 0.52 + 0.48 * absf(sin(_phase * 1.4 + _seed_offset + float(led_idx) * 1.1))
		var is_amber: bool = ((led_idx + int(_seed_offset * 3.0)) % 5) == 0
		var led_col: Color = Color(0.86, 0.66, 0.28, 0.72 * blink) if is_amber else Color(0.28, 0.84, 0.94, (0.50 + 0.36 * blink))
		draw_circle(Vector2(lx, facade_top + 3.6), 2.3, led_col)
		lx += 24.0
		led_idx += 1
	_draw_closed_poly_outline(body_poly, Color(0.045, 0.082, 0.140, 0.96), 2.0)

	# 2. 倒角深钢蓝金属顶盖 + 嵌入式液冷散热栅格
	var roof_poly: PackedVector2Array = _make_chamfered_rect(roof_rect, bevel)
	draw_colored_polygon(roof_poly, Color(0.195, 0.300, 0.415, 1.0))

	var inner_rect: Rect2 = roof_rect.grow(-7.0)
	if inner_rect.size.x > 24.0 and inner_rect.size.y > 14.0:
		var inner_poly: PackedVector2Array = _make_chamfered_rect(inner_rect, 4.0)
		draw_colored_polygon(inner_poly, Color(0.118, 0.192, 0.282, 0.98))
		# 机柜顶面分仓液冷栅格条纹
		var bays: int = clampi(int(inner_rect.size.x / 58.0), 1, 3)
		var bay_w: float = (inner_rect.size.x - float(bays + 1) * 6.0) / float(bays)
		for bi: int in range(bays):
			var bx: float = inner_rect.position.x + 6.0 + float(bi) * (bay_w + 6.0)
			var br: Rect2 = Rect2(bx, inner_rect.position.y + 4.5, bay_w, inner_rect.size.y - 9.0)
			draw_rect(br, Color(0.082, 0.138, 0.212, 0.96), true)
			draw_rect(br, Color(0.26, 0.52, 0.68, 0.62), false, 1.4)
			var fin_y: float = br.position.y + 5.0
			while fin_y < br.end.y - 3.0:
				draw_line(Vector2(br.position.x + 4.0, fin_y), Vector2(br.end.x - 4.0, fin_y), Color(0.22, 0.38, 0.52, 0.82), 1.6)
				fin_y += 6.5

	# 金属倒角边框 + 柔和冷青呼吸细饰线
	_draw_closed_poly_outline(roof_poly, Color(0.32, 0.72, 0.86, 0.66 + 0.12 * breath), 2.1)
	draw_line(
		Vector2(roof_rect.position.x + bevel, roof_rect.position.y + 1.2),
		Vector2(roof_rect.end.x - bevel, roof_rect.position.y + 1.2),
		Color(0.56, 0.84, 0.94, 0.56),
		2.0
	)

## 第三关《赛博春节不夜城》：暗朱砂青砖庭院墙 / 园林石柱 + 哑金飞檐倒角顶盖 + 暖调柔和投影。
func _draw_stage3_courtyard_wall() -> void:
	var hw: float = wall_size.x * 0.5
	var hh: float = wall_size.y * 0.5
	var roof_lift: float = 24.0 if archetype == WallArchetype.PILLAR else 20.0
	var bevel: float = 11.0 if archetype == WallArchetype.PILLAR else 7.0
	var base_rect: Rect2 = Rect2(-hw, -hh, wall_size.x, wall_size.y)
	# 屋檐顶盖略微出挑 2.5px，呈现协调优雅的传统院墙/园林柱檐口层次
	var roof_rect: Rect2 = Rect2(-hw - 2.5, -hh - roof_lift, wall_size.x + 5.0, wall_size.y + 2.5)

	_draw_soft_ground_shadow(base_rect, bevel, Color(0.045, 0.008, 0.012, 0.54))

	# 1. 南立面：深暖青石须弥座底边 + 暗朱砂砖砌立面（错缝砖纹）
	var body_poly: PackedVector2Array = _make_chamfered_rect(base_rect, bevel)
	var wall_fill: Color = Color(0.315, 0.225, 0.215, 1.0) if archetype == WallArchetype.PILLAR else Color(0.345, 0.135, 0.138, 1.0)
	draw_colored_polygon(body_poly, wall_fill)
	var facade_top: float = hh - roof_lift
	# 底部石质踢脚底座带
	draw_rect(Rect2(-hw + bevel * 0.5, hh - 5.5, wall_size.x - bevel, 5.0), Color(0.245, 0.180, 0.175, 0.98), true)
	draw_line(Vector2(-hw + bevel * 0.6, hh - 5.5), Vector2(hw - bevel * 0.6, hh - 5.5), Color(0.42, 0.32, 0.28, 0.52), 1.2)
	if archetype != WallArchetype.PILLAR:
		# 传统错缝朱砂砖砌灰缝纹理
		var mid_y: float = facade_top + (roof_lift - 5.5) * 0.50
		draw_line(Vector2(-hw + 8.0, mid_y), Vector2(hw - 8.0, mid_y), Color(0.195, 0.068, 0.072, 0.82), 1.6)
		var bx: float = -hw + 22.0
		while bx < hw - 16.0:
			draw_line(Vector2(bx, facade_top + 1.5), Vector2(bx, mid_y), Color(0.195, 0.068, 0.072, 0.78), 1.5)
			if bx + 12.0 < hw - 12.0:
				draw_line(Vector2(bx + 12.0, mid_y), Vector2(bx + 12.0, hh - 5.5), Color(0.195, 0.068, 0.072, 0.78), 1.5)
			bx += 24.0
	else:
		# 园林石柱立面朱漆金框嵌板
		draw_rect(Rect2(-hw + 14.0, facade_top + 2.5, wall_size.x - 28.0, maxf(roof_lift - 9.0, 6.0)), Color(0.385, 0.138, 0.140, 0.96), true)
		draw_rect(Rect2(-hw + 14.0, facade_top + 2.5, wall_size.x - 28.0, maxf(roof_lift - 9.0, 6.0)), Color(0.80, 0.62, 0.28, 0.56), false, 1.4)
	_draw_closed_poly_outline(body_poly, Color(0.125, 0.036, 0.040, 0.96), 2.0)

	# 2. 顶面飞檐琉璃瓦顶盖 + 哑金倒角檐边
	var roof_poly: PackedVector2Array = _make_chamfered_rect(roof_rect, bevel)
	draw_colored_polygon(roof_poly, Color(0.440, 0.178, 0.172, 1.0))

	if archetype == WallArchetype.PILLAR:
		# 园林石柱重檐方亭顶盖 + 中心宝顶装饰
		var tier_r: Rect2 = roof_rect.grow(-11.0)
		var tier_poly: PackedVector2Array = _make_chamfered_rect(tier_r, maxf(bevel - 3.0, 4.0))
		draw_colored_polygon(tier_poly, Color(0.515, 0.220, 0.198, 0.98))
		_draw_closed_poly_outline(tier_poly, Color(0.86, 0.68, 0.32, 0.74), 1.6)
		var c: Vector2 = roof_rect.get_center()
		for corner_pt: Vector2 in [
			roof_rect.position + Vector2(6.0, 6.0),
			Vector2(roof_rect.end.x - 6.0, roof_rect.position.y + 6.0),
			Vector2(roof_rect.position.x + 6.0, roof_rect.end.y - 6.0),
			roof_rect.end - Vector2(6.0, 6.0),
		]:
			draw_line(c, corner_pt, Color(0.84, 0.66, 0.30, 0.50), 1.8)
		draw_circle(c, 9.5, Color(0.28, 0.10, 0.10, 0.96))
		draw_circle(c, 5.5, Color(0.88, 0.70, 0.34, 0.86))
	else:
		# 庭院砖墙瓦垅纹 + 屋脊横梁 + 内圈哑金回纹框
		var tile_x: float = roof_rect.position.x + 14.0
		while tile_x < roof_rect.end.x - 12.0:
			draw_line(
				Vector2(tile_x, roof_rect.position.y + 3.0),
				Vector2(tile_x, roof_rect.end.y - 3.0),
				Color(0.275, 0.098, 0.100, 0.76),
				1.8
			)
			tile_x += 16.0
		var ridge_y: float = roof_rect.get_center().y
		draw_rect(
			Rect2(roof_rect.position.x + 10.0, ridge_y - 4.5, roof_rect.size.x - 20.0, 9.0),
			Color(0.535, 0.235, 0.198, 0.98),
			true
		)
		draw_line(
			Vector2(roof_rect.position.x + 10.0, ridge_y),
			Vector2(roof_rect.end.x - 10.0, ridge_y),
			Color(0.86, 0.68, 0.32, 0.62),
			1.6
		)
		var inner_frame: Rect2 = roof_rect.grow(-5.5)
		if inner_frame.size.x > 16.0 and inner_frame.size.y > 10.0:
			_draw_closed_poly_outline(_make_chamfered_rect(inner_frame, maxf(bevel - 2.0, 2.0)), Color(0.80, 0.62, 0.28, 0.44), 1.2)

	# 哑金飞檐倒角外轮廓 + 北侧暖金高光微边
	_draw_closed_poly_outline(roof_poly, Color(0.86, 0.68, 0.32, 0.82), 2.1)
	draw_line(
		Vector2(roof_rect.position.x + bevel, roof_rect.position.y + 1.2),
		Vector2(roof_rect.end.x - bevel, roof_rect.position.y + 1.2),
		Color(0.94, 0.80, 0.46, 0.64),
		2.0
	)

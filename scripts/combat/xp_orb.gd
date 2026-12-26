class_name XPOrb
extends Node2D
## 池化发光翠绿经验球（PoolManager 池名 &"xp_orbs"，上限 250）。
##
## 渲染于地面之上、角色与敌人之下（z_index = 25），使用高辨识度翠绿/薄荷色系，
## 与敌方高危纯红/品红弹幕保持强色相隔离；进入主角拾取磁吸半径后平滑加速吸附并自动回池。

## PoolManager 对象池键名。
const POOL_KEY: StringName = &"xp_orbs"
## 对象池硬上限。
const MAX_POOL_SIZE: int = 250
## 渲染层级（地面 -80 < 经验球 25 < 敌人 48 < 主角 50 < 敌方弹幕 110）。
const ORB_Z_INDEX: int = 25
## 触发实际拾取结算的贴身半径（px）。
const COLLECT_RADIUS_PX: float = 20.0
## 吸附启动初速度（px/s）。
const MAGNET_INITIAL_SPEED_PX: float = 190.0
## 吸附平滑加速度（px/s²）。
const MAGNET_ACCEL_PX_PER_SEC: float = 1380.0
## 吸附最大飞行速度（px/s）。
const MAGNET_MAX_SPEED_PX: float = 820.0

const _SCATTER_DAMPING: float = 9.5
const _COLOR_HALO: Color = Color(0.18, 1.45, 0.78, 0.34)
const _COLOR_OUTLINE: Color = Color(0.05, 0.14, 0.10, 0.95)
const _COLOR_BODY_SMALL: Color = Color(0.24, 1.65, 0.78, 1.0)
const _COLOR_BODY_MEDIUM: Color = Color(0.32, 1.95, 1.12, 1.0)
const _COLOR_CORE: Color = Color(1.45, 1.85, 1.55, 1.0)

## 本颗经验球承载的经验数值。
var xp_value: int = 5
## 是否为多颗经验球自动融合而成的【年终奖巨钻】。
var is_mega_diamond: bool = false
## 是否已被主角拾取圈锁定并进入磁吸加速态。
var is_magnetized: bool = false
## 当前磁吸飞行速率（px/s）。
var magnet_speed_px: float = 0.0

var _target: PlayerController = null
var _on_collected: Callable = Callable()
var _scatter_velocity: Vector2 = Vector2.ZERO
var _pulse_phase: float = 0.0
var _active: bool = false
var _redraw_tick: int = 0

func _init() -> void:
	z_index = ORB_Z_INDEX

func _physics_process(delta: float) -> void:
	if not _active:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_orb(combat_delta)

## 确保 &"xp_orbs" 对象池已在 PoolManager 完成注册与轻量预热。
static func ensure_pool(prewarm_count: int = 40) -> void:
	PoolManager.register_factory_pool(
		POOL_KEY,
		func() -> Node: return XPOrb.new(),
		MAX_POOL_SIZE,
		prewarm_count,
		true
	)

## 从对象池借出并激活一颗经验球；当场上活跃数已达 250 时将经验合并入最远一颗活跃球以防吞经验。
static func spawn_orb(
	world_pos: Vector2,
	p_xp_value: int,
	p_target: PlayerController,
	p_on_collected: Callable,
	scatter_velocity: Vector2 = Vector2.ZERO,
	parent_override: Node = null
) -> XPOrb:
	var safe_xp: int = maxi(p_xp_value, 1)
	ensure_pool()
	if PoolManager.get_active_count(POOL_KEY) >= MAX_POOL_SIZE:
		var merge_target: XPOrb = _find_farthest_active_orb(world_pos, p_target)
		if merge_target != null:
			merge_target.xp_value += safe_xp
			merge_target.queue_redraw()
			return merge_target

	var node: Node = PoolManager.acquire(POOL_KEY, parent_override)
	if not (node is XPOrb):
		return null
	var orb: XPOrb = node as XPOrb
	orb.activate(world_pos, safe_xp, p_target, p_on_collected, scatter_velocity)
	if PoolManager.get_active_count(POOL_KEY) >= 36:
		fuse_excess_orbs(p_target, 36, 18)
	return orb

## 当场上活跃经验球过多时，自动将最远的一批零散经验球聚合成一颗发光【年终奖巨钻】，减少杂乱且一口吃掉暴爽连升！
static func fuse_excess_orbs(target: PlayerController, threshold: int = 64, batch_count: int = 18) -> XPOrb:
	if PoolManager.get_active_count(POOL_KEY) < threshold:
		return null
	var ref_pos: Vector2 = target.global_position if (target != null and is_instance_valid(target)) else Vector2.ZERO
	var container: Node = PoolManager.get_node_or_null("Pool_%s" % String(POOL_KEY))
	var candidates: Array[XPOrb] = []
	var search_roots: Array[Node] = []
	if container != null:
		search_roots.append(container)
	if target != null and is_instance_valid(target) and target.get_parent() != null:
		var xp_cont: Node = target.get_parent().get_node_or_null("XpOrbsContainer")
		if xp_cont != null and xp_cont != container:
			search_roots.append(xp_cont)
	for root: Node in search_roots:
		for child: Node in root.get_children():
			if child is XPOrb and (child as CanvasItem).visible:
				var o: XPOrb = child as XPOrb
				if o._active and not o.is_magnetized and not o.is_mega_diamond:
					candidates.append(o)
	if candidates.size() < batch_count:
		return null
	candidates.sort_custom(func(a: XPOrb, b: XPOrb) -> bool:
		return a.global_position.distance_squared_to(ref_pos) > b.global_position.distance_squared_to(ref_pos)
	)
	var host_orb: XPOrb = candidates[0]
	var total_xp: int = host_orb.xp_value
	for i: int in range(1, mini(batch_count, candidates.size())):
		var donor: XPOrb = candidates[i]
		total_xp += donor.xp_value
		donor._active = false
		if PoolManager.is_managed_node(donor):
			PoolManager.release_node(donor)
		else:
			donor.queue_free()
	host_orb.xp_value = total_xp
	host_orb.is_mega_diamond = true
	host_orb.queue_redraw()
	return host_orb

## 初始化经验球位置、经验值、追踪主角与收集回调。
func activate(
	world_pos: Vector2,
	p_xp_value: int,
	p_target: PlayerController,
	p_on_collected: Callable,
	scatter_velocity: Vector2 = Vector2.ZERO
) -> void:
	global_position = world_pos
	xp_value = maxi(p_xp_value, 1)
	is_mega_diamond = false
	_target = p_target
	_on_collected = p_on_collected
	_scatter_velocity = scatter_velocity
	is_magnetized = false
	magnet_speed_px = 0.0
	_pulse_phase = float(get_instance_id() % 628) * 0.01
	_active = true
	z_index = ORB_Z_INDEX
	queue_redraw()

## 按战斗逻辑时间增量推进散落减速、磁吸检测与加速吸附；本步被拾取回池返回 true。
func step_orb(combat_delta: float) -> bool:
	if not _active or combat_delta <= 0.0:
		return false
	_pulse_phase += combat_delta * 6.5

	var moved: bool = false
	if _scatter_velocity.length_squared() > 4.0 and not is_magnetized:
		global_position += _scatter_velocity * combat_delta
		_scatter_velocity = _scatter_velocity.lerp(Vector2.ZERO, clampf(1.0 - exp(-_SCATTER_DAMPING * combat_delta), 0.0, 1.0))
		moved = true

	if _target != null and is_instance_valid(_target) and not _target.is_dead:
		var to_player: Vector2 = _target.global_position - global_position
		var dist_sq: float = to_player.length_squared()
		var pickup_radius: float = _target.get_pickup_radius_px()

		if not is_magnetized and dist_sq <= pickup_radius * pickup_radius:
			is_magnetized = true
			magnet_speed_px = MAGNET_INITIAL_SPEED_PX
			_scatter_velocity = Vector2.ZERO

		if is_magnetized:
			moved = true
			var dist: float = sqrt(dist_sq)
			magnet_speed_px = minf(magnet_speed_px + MAGNET_ACCEL_PX_PER_SEC * combat_delta, MAGNET_MAX_SPEED_PX)
			var step_dist: float = magnet_speed_px * combat_delta
			if dist <= COLLECT_RADIUS_PX or step_dist >= dist:
				_collect()
				return true
			global_position += (to_player / dist) * step_dist
			if global_position.distance_squared_to(_target.global_position) <= COLLECT_RADIUS_PX * COLLECT_RADIUS_PX:
				_collect()
				return true

	# 静止且未磁吸的地面经验球每 6 帧重绘一次（~10Hz 柔光呼吸），大幅削减大量掉落时的 CanvasItem 重绘开销
	_redraw_tick += 1
	if moved or is_mega_diamond or ((_redraw_tick + (get_instance_id() % 6)) % 6) == 0:
		queue_redraw()
	return false

## 强制进入全图高速磁吸态（由全图磁铁掉落物触发）。
func force_magnetize() -> void:
	if not _active:
		return
	is_magnetized = true
	magnet_speed_px = maxf(magnet_speed_px, MAGNET_INITIAL_SPEED_PX * 1.8)
	_scatter_velocity = Vector2.ZERO

## 对象池借出钩子。
func on_pool_acquired() -> void:
	z_index = ORB_Z_INDEX

## 对象池归还钩子：彻底清空目标引用与回调防止悬挂。
func on_pool_released() -> void:
	_active = false
	is_mega_diamond = false
	is_magnetized = false
	magnet_speed_px = 0.0
	_scatter_velocity = Vector2.ZERO
	_target = null
	_on_collected = Callable()

func _collect() -> void:
	var gained: int = xp_value
	var was_mega: bool = is_mega_diamond
	var callback: Callable = _on_collected
	_active = false
	is_mega_diamond = false
	AudioManager.play_xp_combo_sfx(was_mega)
	if was_mega and is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -28.0), "年终奖 +%d!" % gained, Color(1.0, 0.90, 0.28, 1.0), 26)
		VFXManager.spawn_aura_pulse(global_position, 110.0, Color(1.0, 0.88, 0.26, 0.96), Color(0.28, 0.96, 1.0, 0.90), 0.34)
	if PoolManager.is_managed_node(self):
		PoolManager.release_node(self)
	else:
		queue_free()
	if callback.is_valid():
		callback.call(gained)

static func _find_farthest_active_orb(fallback_pos: Vector2, target: PlayerController) -> XPOrb:
	var ref_pos: Vector2 = target.global_position if target != null and is_instance_valid(target) else fallback_pos
	var container: Node = PoolManager.get_node_or_null("Pool_%s" % String(POOL_KEY))
	if container == null:
		return null
	var best: XPOrb = null
	var best_dist_sq: float = -1.0
	for child: Node in container.get_children():
		if child is XPOrb and (child as CanvasItem).visible:
			var orb: XPOrb = child as XPOrb
			var d_sq: float = orb.global_position.distance_squared_to(ref_pos)
			if d_sq > best_dist_sq:
				best_dist_sq = d_sq
				best = orb
	return best

func _draw() -> void:
	var bob_y: float = 0.0 if is_magnetized else sin(_pulse_phase) * 2.2
	var center: Vector2 = Vector2(0.0, bob_y)
	if is_mega_diamond:
		var mega_r: float = 15.0 + sin(_pulse_phase * 2.2) * 1.8
		draw_circle(center, mega_r * 2.1, Color(1.0, 0.84, 0.22, 0.28))
		draw_arc(center, mega_r * 1.45, _pulse_phase, _pulse_phase + PI * 1.4, 24, Color(0.32, 1.85, 2.2, 0.88), 2.4, true)
		var big_d: PackedVector2Array = PackedVector2Array([
			center + Vector2(0.0, -mega_r * 1.25),
			center + Vector2(mega_r, 0.0),
			center + Vector2(0.0, mega_r * 1.25),
			center + Vector2(-mega_r, 0.0),
		])
		draw_colored_polygon(big_d, Color(1.95, 1.56, 0.28, 1.0))
		draw_polyline(PackedVector2Array([big_d[0], big_d[1], big_d[2], big_d[3], big_d[0]]), Color(0.06, 0.04, 0.02, 1.0), 2.6, true)
		draw_circle(center, mega_r * 0.44, Color(1.0, 1.0, 0.92, 1.0))
		return
	var is_medium: bool = xp_value >= 12
	var base_r: float = 7.6 if is_medium else 5.8
	var pulse: float = 1.0 + sin(_pulse_phase * 1.4) * 0.12
	var body_col: Color = _COLOR_BODY_MEDIUM if is_medium else _COLOR_BODY_SMALL

	draw_circle(center, base_r * 1.85 * pulse, _COLOR_HALO)
	draw_circle(center, base_r + 1.8, _COLOR_OUTLINE)
	if is_medium:
		var diamond: PackedVector2Array = PackedVector2Array([
			center + Vector2(0.0, -base_r * 1.15),
			center + Vector2(base_r, 0.0),
			center + Vector2(0.0, base_r * 1.15),
			center + Vector2(-base_r, 0.0),
		])
		draw_colored_polygon(diamond, body_col)
		draw_circle(center, base_r * 0.42, _COLOR_CORE)
	else:
		draw_circle(center, base_r, body_col)
		draw_circle(center + Vector2(-1.2, -1.2), base_r * 0.42, _COLOR_CORE)

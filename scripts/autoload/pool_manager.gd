extends Node
## 全局通用节点对象池 Autoload（对齐 GDD v2.1 第十二章 12.2、第十八章 SSOT 与附录 A.1）。
##
## 负责统一管理玩家投射物、敌方弹幕、伤害跳字（上限 120）、冲刺残影、受击火花粒子、
## 刀光弧线、擦弹扩散环与漫画拟声词，杜绝战斗热路径中的 instantiate()/queue_free() 抖动。

## 标准对象池键名常量。
const KEY_PLAYER_PROJECTILE: StringName = &"player_projectile"
const KEY_ENEMY_HAZARD: StringName = &"enemy_hazard"
const KEY_DAMAGE_NUMBER: StringName = &"damage_number"
const KEY_GHOST_TRAIL: StringName = &"ghost_trail"
const KEY_HIT_SPARK: StringName = &"hit_spark"
const KEY_SLASH_ARC: StringName = &"slash_arc"
const KEY_GRAZE_RING: StringName = &"graze_ring"
const KEY_COMIC_TEXT: StringName = &"comic_text"

## SSOT 缺省硬上限常量（第十八章）。
const DEFAULT_MAX_ENEMY_HAZARDS: int = 300
const DEFAULT_MAX_PLAYER_PROJECTILES: int = 250
const DEFAULT_MAX_DAMAGE_NUMBERS: int = 120
const DEFAULT_MAX_GHOST_TRAILS: int = 48
const DEFAULT_MAX_HIT_SPARKS: int = 48
const DEFAULT_MAX_SLASH_ARCS: int = 24
const DEFAULT_MAX_GRAZE_RINGS: int = 16
const DEFAULT_MAX_COMIC_TEXTS: int = 16

const _META_POOL_KEY: StringName = &"_pool_manager_key"
const _LOG_MODULE: String = "PoolManager"

class _PoolBucket extends RefCounted:
	var key: StringName = &""
	var factory: Callable = Callable()
	var max_size: int = 0
	var recycle_oldest: bool = false
	var container: Node2D = null
	var available: Array[Node] = []
	var active: Array[Node] = []
	var active_ids: Dictionary = {}

var _pools: Dictionary = {}

## 使用 PackedScene 注册对象池并可选预热指定数量节点；若同名池已存在则直接返回 true。
func register_scene_pool(
	key: StringName,
	scene: PackedScene,
	max_size: int,
	prewarm_count: int = 0,
	recycle_oldest: bool = false
) -> bool:
	if scene == null:
		Log.error(_LOG_MODULE, "无法注册对象池 %s：PackedScene 为空。" % String(key))
		return false
	var factory: Callable = func() -> Node:
		return scene.instantiate()
	return register_factory_pool(key, factory, max_size, prewarm_count, recycle_oldest)

## 使用工厂 Callable 注册对象池并可选预热指定数量节点；若同名池已存在则直接返回 true。
func register_factory_pool(
	key: StringName,
	factory: Callable,
	max_size: int,
	prewarm_count: int = 0,
	recycle_oldest: bool = false
) -> bool:
	if key == &"" or not factory.is_valid() or max_size <= 0:
		Log.error(_LOG_MODULE, "注册对象池参数无效（key=%s, max_size=%d）。" % [String(key), max_size])
		return false
	if _pools.has(key):
		return true

	var container: Node2D = Node2D.new()
	container.name = "Pool_%s" % String(key)
	add_child(container)

	var bucket: _PoolBucket = _PoolBucket.new()
	bucket.key = key
	bucket.factory = factory
	bucket.max_size = max_size
	bucket.recycle_oldest = recycle_oldest
	bucket.container = container
	_pools[key] = bucket

	var clamped_prewarm: int = clampi(prewarm_count, 0, max_size)
	for _i: int in range(clamped_prewarm):
		var node: Node = _create_instance(bucket)
		if node != null:
			bucket.available.append(node)
	return true

## 从指定对象池借出一个节点；达上限时按 recycle_oldest 策略复用最旧活跃节点或返回 null。
func acquire(key: StringName, parent_override: Node = null) -> Node:
	if not _pools.has(key):
		Log.warn(_LOG_MODULE, "尝试从未注册的对象池借出节点: %s" % String(key))
		return null
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	var node: Node = null

	while not bucket.available.is_empty():
		var candidate_var: Variant = bucket.available.pop_back()
		if is_instance_valid(candidate_var) and candidate_var is Node:
			node = candidate_var as Node
			break

	if node == null:
		var total_live: int = _prune_invalid_active(bucket)
		if total_live < bucket.max_size:
			node = _create_instance(bucket)
		elif bucket.recycle_oldest and not bucket.active.is_empty():
			var oldest: Node = bucket.active.pop_front() as Node
			if is_instance_valid(oldest):
				bucket.active_ids.erase(oldest.get_instance_id())
				_deactivate_node(oldest)
				node = oldest
		else:
			return null

	if node == null:
		return null

	var target_parent: Node = parent_override if parent_override != null and is_instance_valid(parent_override) else bucket.container
	if node.get_parent() != target_parent:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		target_parent.add_child(node)

	_activate_node(node)
	bucket.active.append(node)
	bucket.active_ids[node.get_instance_id()] = true
	return node

## 将节点归还到指定对象池；自动拦截空节点与重复归还。
func release(key: StringName, node: Node) -> bool:
	if node == null or not is_instance_valid(node) or not _pools.has(key):
		return false
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	var instance_id: int = node.get_instance_id()
	if not bucket.active_ids.has(instance_id):
		return false

	bucket.active_ids.erase(instance_id)
	var idx: int = bucket.active.find(node)
	if idx >= 0:
		bucket.active.remove_at(idx)

	_deactivate_node(node)
	if is_instance_valid(bucket.container) and node.get_parent() != bucket.container:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		bucket.container.add_child(node)
	bucket.available.append(node)
	return true

## 依据节点元数据自动归还到其所属对象池。
func release_node(node: Node) -> bool:
	if node == null or not is_instance_valid(node) or not node.has_meta(_META_POOL_KEY):
		return false
	var key: StringName = StringName(node.get_meta(_META_POOL_KEY))
	return release(key, node)

## 判断节点是否由 PoolManager 托管（用于兼容非池化测试实例）。
func is_managed_node(node: Node) -> bool:
	return node != null and is_instance_valid(node) and node.has_meta(_META_POOL_KEY)

## 回收指定对象池中全部正在活跃的节点（不销毁实例）。
func release_all(key: StringName) -> void:
	if not _pools.has(key):
		return
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	_prune_invalid_active(bucket)
	var snapshot: Array[Node] = bucket.active.duplicate()
	for node_var: Variant in snapshot:
		if is_instance_valid(node_var) and node_var is Node:
			release(key, node_var as Node)

## 回收全部已注册对象池中的活跃节点。
func release_all_pools() -> void:
	for key_var: Variant in _pools.keys():
		release_all(StringName(key_var))

## 销毁并注销指定对象池及其全部托管节点。
func clear_pool(key: StringName) -> void:
	if not _pools.has(key):
		return
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	_pools.erase(key)
	for node: Node in bucket.active:
		if is_instance_valid(node):
			node.free()
	for node: Node in bucket.available:
		if is_instance_valid(node):
			node.free()
	if is_instance_valid(bucket.container):
		bucket.container.free()

## 销毁并注销全部对象池（用于测试隔离）。
func reset_all_pools() -> void:
	var keys: Array[Variant] = _pools.keys()
	for key_var: Variant in keys:
		clear_pool(StringName(key_var))

## 查询对象池是否已注册。
func has_pool(key: StringName) -> bool:
	return _pools.has(key)

## 返回指定对象池当前活跃借出数量。
func get_active_count(key: StringName) -> int:
	if not _pools.has(key):
		return 0
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	return _prune_invalid_active(bucket)

## 返回指定对象池当前闲置可复用数量。
func get_available_count(key: StringName) -> int:
	if not _pools.has(key):
		return 0
	var bucket: _PoolBucket = _pools[key] as _PoolBucket
	var count: int = 0
	for node: Node in bucket.available:
		if is_instance_valid(node):
			count += 1
	return count

## 返回指定对象池已分配节点总数（活跃 + 闲置）。
func get_total_count(key: StringName) -> int:
	return get_active_count(key) + get_available_count(key)

## 返回指定对象池允许的最大容量上限。
func get_max_size(key: StringName) -> int:
	if not _pools.has(key):
		return 0
	return (_pools[key] as _PoolBucket).max_size

func _create_instance(bucket: _PoolBucket) -> Node:
	var created: Variant = bucket.factory.call()
	if not (created is Node):
		Log.error(_LOG_MODULE, "对象池 %s 工厂未返回 Node 实例。" % String(bucket.key))
		return null
	var node: Node = created as Node
	node.set_meta(_META_POOL_KEY, bucket.key)
	bucket.container.add_child(node)
	_deactivate_node(node)
	return node

func _activate_node(node: Node) -> void:
	node.process_mode = Node.PROCESS_MODE_INHERIT
	if node is CanvasItem:
		(node as CanvasItem).visible = true
	if node.has_method(&"on_pool_acquired"):
		node.call(&"on_pool_acquired")

func _deactivate_node(node: Node) -> void:
	if node.has_method(&"on_pool_released"):
		node.call(&"on_pool_released")
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	node.process_mode = Node.PROCESS_MODE_DISABLED

func _prune_invalid_active(bucket: _PoolBucket) -> int:
	for i: int in range(bucket.active.size() - 1, -1, -1):
		if not is_instance_valid(bucket.active[i]):
			bucket.active.remove_at(i)
	if bucket.active_ids.size() != bucket.active.size():
		bucket.active_ids.clear()
		for node: Node in bucket.active:
			bucket.active_ids[node.get_instance_id()] = true
	return bucket.active.size()

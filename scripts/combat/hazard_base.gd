class_name HazardBase
extends Area2D
## 敌方测试威胁体基类（Layer 4: enemy_hazard）。
##
## 每次实例化自动分配全局唯一递增的 hazard_id，用于极限擦弹终身单次判定；
## 若后续由对象池复用，须在出池初始化时调用 reassign_hazard_id()。

## 碰撞层掩码：Layer 4（enemy_hazard）。
const ENEMY_HAZARD_LAYER: int = 1 << 3
## 场景组名：供时停冻结与近身清弹技能统一检索全部活跃敌方威胁。
const HAZARD_GROUP: StringName = &"enemy_hazards"
## 渲染层级契约（GDD v2.1 第九章 9.4：敌方弹幕独占 100–120 最高可读性层）。
const HAZARD_Z_INDEX: int = 110

const _COLOR_OUTLINE: Color = Color(0.04, 0.03, 0.07, 1.0)
const _COLOR_NORMAL_GLOW: Color = Color(1.95, 0.18, 0.36, 0.42)
const _COLOR_NORMAL_FILL: Color = Color(1.90, 0.14, 0.30, 1.0)
const _COLOR_BOSS_FILL: Color = Color(2.05, 0.12, 1.65, 1.0)
const _COLOR_BOSS_HALO: Color = Color(1.85, 0.24, 1.65, 0.68)
const _COLOR_CORE: Color = Color(2.15, 2.15, 2.15, 1.0)

## 传递给擦弹与伤害判定的轻量威胁元数据（对应附录 A.1 的 HazardMeta）。
class HazardMeta extends RefCounted:
	var hazard_id: int = 0
	var is_boss: bool = false
	var damage: float = 0.0
	var source_id: StringName = &""

static var _next_hazard_id: int = 1

## 全局唯一递增威胁 ID（终身不可复用）。
var hazard_id: int = 0
## 是否属于 Boss 弹幕/激光（决定擦弹回复 +12 或 +8 奥义能量）。
@export var is_boss: bool = false:
	set(value):
		is_boss = value
		queue_redraw()
## 是否为敌人近战本体接触判定体（true 时不会被 S02 静音结界消融清除）。
var is_contact_hazard: bool = false
## 命中玩家 Hurtbox 时造成的基础伤害。
@export var damage: float = 10.0
## 伤害来源标识（供 player_damaged 事件上报）。
@export var source_id: StringName = &"enemy_hazard"
## 圆形判定半径（px）。
@export var radius: float = 10.0:
	set(value):
		radius = maxf(value, 1.0)
		_sync_collision_shape()
		queue_redraw()
## 线性飞行速度向量（px/s，受 TimeManager.combat_scale 缩放）。
@export var velocity: Vector2 = Vector2.ZERO
## 自动存活时长（秒）；<= 0.0 表示不自动过期销毁。
@export var lifetime_sec: float = 0.0

var _age_sec: float = 0.0
var _collision_shape: CollisionShape2D = null

func _init() -> void:
	hazard_id = allocate_hazard_id()
	collision_layer = ENEMY_HAZARD_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	z_index = HAZARD_Z_INDEX

func _ready() -> void:
	collision_layer = ENEMY_HAZARD_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	z_index = HAZARD_Z_INDEX
	if not is_in_group(HAZARD_GROUP):
		add_to_group(HAZARD_GROUP)
	_ensure_collision_shape()
	queue_redraw()

func _physics_process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
	if entity_delta <= 0.0:
		return
	step_motion(entity_delta)

## 按战斗逻辑时间增量推进威胁位移与存活计时。
func step_motion(combat_delta: float) -> void:
	if combat_delta <= 0.0:
		return
	if velocity != Vector2.ZERO:
		var prev_world: Vector2 = global_position if is_inside_tree() else position
		position += velocity * combat_delta
		if not is_contact_hazard and visible:
			var next_world: Vector2 = global_position if is_inside_tree() else position
			var wall_hit: Vector2 = StageWallObstacle.get_segment_hit_point(prev_world, next_world, maxf(radius * 0.40, 2.0))
			if wall_hit.is_finite():
				if is_inside_tree():
					var spark_col: Color = Color(1.65, 0.24, 1.45, 0.90) if is_boss else Color(1.65, 0.28, 0.36, 0.88)
					VFXManager.spawn_hit_spark(wall_hit, spark_col, 0.45)
				_despawn()
				return
	if lifetime_sec > 0.0:
		_age_sec += combat_delta
		if _age_sec >= lifetime_sec:
			_despawn()

## 对象池借出生命周期钩子：恢复 Layer 4 监听并分配全新 hazard_id。
func on_pool_acquired() -> void:
	collision_layer = ENEMY_HAZARD_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	if not is_in_group(HAZARD_GROUP):
		add_to_group(HAZARD_GROUP)
	reassign_hazard_id()
	queue_redraw()

## 对象池回收生命周期钩子：关闭碰撞检测并清空速度。
func on_pool_released() -> void:
	monitorable = false
	monitoring = false
	velocity = Vector2.ZERO
	_age_sec = 0.0

func _despawn() -> void:
	if PoolManager.is_managed_node(self):
		PoolManager.release_node(self)
	else:
		queue_free()

## 分配全局唯一递增威胁标识。
static func allocate_hazard_id() -> int:
	var allocated: int = _next_hazard_id
	_next_hazard_id += 1
	return allocated

## 重置全局威胁 ID 计数器（仅用于单元测试环境隔离）。
static func reset_id_counter(start_id: int = 1) -> void:
	_next_hazard_id = maxi(start_id, 1)

## 为对象池复用的威胁重新分配全局唯一 hazard_id 并清零存活时间。
func reassign_hazard_id() -> int:
	hazard_id = allocate_hazard_id()
	_age_sec = 0.0
	return hazard_id

## 一次性配置测试威胁参数并刷新判定半径与高对比度灰盒外观。
func configure(
	p_is_boss: bool,
	p_damage: float,
	p_source_id: StringName,
	p_velocity: Vector2,
	p_radius: float,
	p_lifetime_sec: float = 8.0
) -> void:
	is_boss = p_is_boss
	damage = maxf(p_damage, 0.0)
	source_id = p_source_id
	velocity = p_velocity
	radius = maxf(p_radius, 1.0)
	lifetime_sec = p_lifetime_sec
	_age_sec = 0.0

## 导出当前威胁体的只读元数据快照。
func to_meta() -> HazardMeta:
	var meta: HazardMeta = HazardMeta.new()
	meta.hazard_id = hazard_id
	meta.is_boss = is_boss
	meta.damage = damage
	meta.source_id = source_id
	return meta

func _ensure_collision_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape2D:
			_collision_shape = child as CollisionShape2D
			break
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		_collision_shape.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = radius
		_collision_shape.shape = circle
		add_child(_collision_shape)
	else:
		_sync_collision_shape()

func _sync_collision_shape() -> void:
	if _collision_shape == null:
		return
	if _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = radius

func _draw() -> void:
	# 弹幕可读性铁律：高饱和外光环 + 粗黑深炭描边 + 高纯红/品红弹体 + 极亮纯白内核（永远压过我方特效清晰可读）
	if velocity.length_squared() > 100.0 and not is_contact_hazard:
		var tail_dir: Vector2 = -velocity.normalized()
		var tail_col: Color = Color(1.85, 0.18, 1.45, 0.45) if is_boss else Color(1.85, 0.18, 0.32, 0.42)
		draw_line(Vector2.ZERO, tail_dir * (radius * 1.9), tail_col, maxf(radius * 0.72, 3.0), true)
	if is_boss:
		draw_circle(Vector2.ZERO, radius + 6.5, Color(1.80, 0.18, 1.55, 0.22))
		draw_arc(Vector2.ZERO, radius + 5.5, 0.0, TAU, 28, _COLOR_BOSS_HALO, 2.8, true)
	else:
		draw_circle(Vector2.ZERO, radius + 4.5, _COLOR_NORMAL_GLOW)
		draw_arc(Vector2.ZERO, radius + 3.6, 0.0, TAU, 20, Color(2.05, 0.24, 0.40, 0.72), 1.8, true)
	draw_circle(Vector2.ZERO, radius + 2.2, _COLOR_OUTLINE)
	draw_circle(Vector2.ZERO, radius, _COLOR_BOSS_FILL if is_boss else _COLOR_NORMAL_FILL)
	draw_circle(Vector2.ZERO, radius * 0.50, _COLOR_CORE)

class_name CameraController
extends Camera2D
## 平滑跟随 + FastNoiseLite 平方衰减 Trauma 震屏摄像机（对齐 GDD v2.1 第九章 9.1 与第十四章无障碍规范）。
##
## 支持外部设置 shake_intensity（0.0–1.0，为无障碍“震屏强度”滑块预留），
## 并在暂停期间冻结衰减与噪声采样，保证 offset 与 rotation 始终有限且不越界。

const _NOISE_ROW_X: float = 0.0
const _NOISE_ROW_Y: float = 100.0
const _NOISE_ROW_ROT: float = 200.0
const _EPSILON: float = 1e-6

## 可选编辑器配置的跟随目标路径。
@export var target_path: NodePath = NodePath()
## 指数平滑跟随速率（值越大跟手越紧，<= 0 表示瞬时锁定）。
@export var follow_smooth_speed: float = 10.0
## Trauma 每秒线性衰减量（最终视觉振幅为 trauma^2）。
@export var trauma_decay_rate: float = 1.6
## 满 Trauma 且强度 1.0 时的最大水平/垂直抖动偏移（px）。
@export var max_offset_px: Vector2 = Vector2(22.0, 22.0)
## 满 Trauma 且强度 1.0 时的最大旋转抖动角度（弧度）。
@export var max_rotation_rad: float = 0.045
## FastNoiseLite 采样推进速度。
@export var noise_speed: float = 28.0
## FastNoiseLite 采样频率。
@export var noise_frequency: float = 1.4:
	set(value):
		noise_frequency = maxf(value, 0.01)
		if _noise != null:
			_noise.frequency = noise_frequency
## 全局震屏强度缩放（0.0 = 完全关闭，1.0 = 全强度；对接无障碍设置滑块）。
@export_range(0.0, 1.0, 0.05) var shake_intensity: float = 1.0:
	set(value):
		shake_intensity = clampf(_sanitize_finite(value), 0.0, 1.0)
		_apply_shake_transform()
## 玩家受击时注入的轻中度测试 Trauma 值。
@export var damage_trauma: float = 0.55
## 极限擦弹成功时注入的轻度测试 Trauma 值。
@export var graze_trauma: float = 0.25
## 是否自动订阅 EventBus 的 player_damaged 与 graze_success 信号。
@export var listen_event_bus: bool = true

var _target: Node2D = null
var _trauma: float = 0.0
var _noise_time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()

func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = 4242
	_noise.frequency = noise_frequency

func _ready() -> void:
	ignore_rotation = false
	if not target_path.is_empty():
		var resolved: Node = get_node_or_null(target_path)
		if resolved is Node2D:
			set_follow_target(resolved as Node2D, true)
	if listen_event_bus:
		_connect_event_bus()

func _exit_tree() -> void:
	_disconnect_event_bus()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	step_camera(real_delta)

## 绑定跟随目标节点；snap_immediately 为 true 时立即对齐其全局坐标。
func set_follow_target(target: Node2D, snap_immediately: bool = false) -> void:
	_target = target
	if snap_immediately and _target != null and is_instance_valid(_target):
		global_position = _target.global_position

## 配置摄像机视野限制矩形（用于封闭竞技场边界）。
func set_arena_bounds(bounds: Rect2) -> void:
	limit_left = int(floorf(bounds.position.x))
	limit_top = int(floorf(bounds.position.y))
	limit_right = int(ceilf(bounds.end.x))
	limit_bottom = int(ceilf(bounds.end.y))

## 设置内部噪声随机种子（便于复现确定性抖动曲线）。
func set_noise_seed(seed_value: int) -> void:
	_noise.seed = seed_value

## 更新外部震屏强度倍率（钳制到 [0.0, 1.0] 并立即刷新偏移）。
func set_shake_intensity(intensity: float) -> void:
	shake_intensity = intensity

## 叠加 Trauma 能量（忽略 NaN/Inf/非正值，总值严格钳制在 [0.0, 1.0]）。
func add_trauma(amount: float) -> float:
	if is_nan(amount) or is_inf(amount) or amount <= 0.0:
		return _trauma
	_trauma = clampf(_trauma + amount, 0.0, 1.0)
	return _trauma

## 返回当前原始 Trauma 值（0.0–1.0）。
func get_trauma() -> float:
	return _trauma

## 返回经平方衰减与无障碍强度缩放后的实际震幅倍率（0.0–1.0）。
func get_shake_amount() -> float:
	return _trauma * _trauma * shake_intensity

## 立即清零 Trauma 及位移/旋转偏移。
func clear_trauma() -> void:
	_trauma = 0.0
	offset = Vector2.ZERO
	rotation = 0.0

## 按未缩放时间步长推进平滑跟随与 Trauma 衰减（Pause 期间冻结震屏更新）。
func step_camera(real_delta: float, follow_delta: float = -1.0) -> void:
	var dt: float = _sanitize_finite(real_delta)
	if dt <= 0.0:
		return
	if is_inside_tree() and TimeManager.is_paused():
		return

	if _target != null and is_instance_valid(_target):
		var f_dt: float = dt if follow_delta < 0.0 else maxf(_sanitize_finite(follow_delta), 0.0)
		if follow_smooth_speed <= 0.0:
			global_position = _target.global_position
		elif f_dt > 0.0:
			var weight: float = clampf(1.0 - exp(-follow_smooth_speed * f_dt), 0.0, 1.0)
			global_position = global_position.lerp(_target.global_position, weight)

	if _trauma > _EPSILON:
		_noise_time = fposmod(_noise_time + dt * noise_speed, 100000.0)
		_apply_shake_transform()
		_trauma = maxf(_trauma - maxf(trauma_decay_rate, 0.0) * dt, 0.0)
		if _trauma <= _EPSILON:
			clear_trauma()
	else:
		clear_trauma()

func _apply_shake_transform() -> void:
	var shake: float = get_shake_amount()
	if shake <= _EPSILON:
		offset = Vector2.ZERO
		rotation = 0.0
		return
	var nx: float = clampf(_sanitize_finite(_noise.get_noise_2d(_noise_time, _NOISE_ROW_X)), -1.0, 1.0)
	var ny: float = clampf(_sanitize_finite(_noise.get_noise_2d(_noise_time, _NOISE_ROW_Y)), -1.0, 1.0)
	var nrot: float = clampf(_sanitize_finite(_noise.get_noise_2d(_noise_time, _NOISE_ROW_ROT)), -1.0, 1.0)
	offset = Vector2(
		nx * maxf(max_offset_px.x, 0.0) * shake,
		ny * maxf(max_offset_px.y, 0.0) * shake
	)
	rotation = nrot * maxf(max_rotation_rad, 0.0) * shake

func _connect_event_bus() -> void:
	if not EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.connect(_on_player_damaged)
	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)

func _disconnect_event_bus() -> void:
	if EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.disconnect(_on_player_damaged)
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)

func _on_player_damaged(_amount: float, _remaining_hp: float, _source_id: StringName) -> void:
	add_trauma(damage_trauma)

func _on_graze_success(_hazard_id: int, _is_boss: bool, _energy_gained: float, _world_pos: Vector2) -> void:
	add_trauma(graze_trauma)

func _sanitize_finite(value: float) -> float:
	if is_nan(value) or is_inf(value):
		return 0.0
	return value

extends Node
## 五域时间控制架构核心 Autoload（对齐 GDD v2.1 第三章 3.4 与第九章 9.2）。
##
## 五域职责边界：
## 1. HitStop（局部实体冻结）：按实体实例 ID 维护独立计时器，取 max(current, new)，绝不改写全局 Engine.time_scale。
## 2. CombatClock（逻辑倍率）：按 Pause > CutIn > SlowMo > Normal 状态栈输出 combat_scale。
## 3. Animation（战斗动画域）：通过 combat_scale 与 time_scale_changed 驱动 speed_scale。
## 4. Audio（独立音频域）：BGM 维持 1.0 原速不变调，仅通过 audio_lowpass_changed 通知启用低通滤波。
## 5. UI & Pause（树暂停隔离）：由 Pause 状态层驱动 SceneTree.paused，自身保持 PROCESS_MODE_ALWAYS。

## 时间状态栈层级（数值越大优先级越高）。
enum TimeState {
	NORMAL = 0,
	SLOW_MO = 1,
	CUT_IN = 2,
	PAUSE = 3,
}

## 擦弹/Cut-in 慢动作期间的 BGM 目标低通截止频率（Hz）。
const SLOWMO_LOWPASS_CUTOFF_HZ: float = 1800.0
## 常规状态下的 BGM 低通截止频率（Hz）。
const DEFAULT_LOWPASS_CUTOFF_HZ: float = 20500.0
## 慢动作期间的 BGM 音量衰减（dB）。
const SLOWMO_BGM_VOLUME_OFFSET_DB: float = -4.0
## 战斗逻辑全局倍速档位常量（1.0x 原速 / 2.0x 二倍速）。
const NORMAL_SPEED_MULTIPLIER: float = 1.0
const DOUBLE_SPEED_MULTIPLIER: float = 2.0
const MIN_SPEED_MULTIPLIER: float = 0.5
const MAX_SPEED_MULTIPLIER: float = 4.0

const _LOG_MODULE: String = "TimeManager"
const _EPSILON: float = 1e-6

## 单条时间状态栈请求记录。
class TimeRequest extends RefCounted:
	var handle_id: int = 0
	var state: TimeState = TimeState.NORMAL
	var scale: float = 1.0
	var priority: int = 0
	var remaining_sec: float = -1.0
	var reason: StringName = &""

## 当 combat_scale 或主状态发生变化时发出。
signal time_scale_changed(new_scale: float, active_state: TimeState)
## 当慢动作/Cut-in 引起的音频低通开关状态变化时发出（BGM 保持 1.0 原速）。
signal audio_lowpass_changed(enabled: bool, cutoff_hz: float, volume_offset_db: float)
## 当全局战斗倍速档位（1.0x / 2.0x）变化时发出。
signal speed_multiplier_changed(new_multiplier: float)

## 当前生效的战斗逻辑时间倍率（Pause=0.0, Normal=1.0 * speed_multiplier）。
var combat_scale: float = 1.0
## 当前战斗节奏倍速倍率（1.0 = 原速，2.0 = 二倍速；不影响 Pause 与 UI 交互速度）。
var speed_multiplier: float = NORMAL_SPEED_MULTIPLIER
## 当前占据最高优先级的时间域状态。
var active_state: TimeState = TimeState.NORMAL
## 当前音频域是否应启用慢动作低通滤波。
var is_audio_lowpass_active: bool = false
## 敌方专属时停剩余时长（秒，来自 S13《时间差不多咯》：仅冻结敌军与敌方弹幕，主角与己方输出保持自由移动）。
var hostile_time_stop_remaining: float = 0.0

var _next_handle_id: int = 1
var _requests: Array[TimeRequest] = []
var _hitstop_timers: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_recompute_state(false)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	step(real_delta)

## 按未缩放真实墙钟增量推进时间状态栈与局部顿帧计时器。
## Pause 期间完全挂起 CutIn、SlowMo 与局部顿帧剩余时长；CutIn 期间挂起 SlowMo。
func step(real_delta: float) -> void:
	var dt: float = maxf(real_delta, 0.0)
	if dt <= 0.0:
		return

	if active_state == TimeState.PAUSE:
		return

	_step_hitstop_timers(dt)
	if hostile_time_stop_remaining > _EPSILON:
		hostile_time_stop_remaining = maxf(hostile_time_stop_remaining - dt * combat_scale, 0.0)
		if hostile_time_stop_remaining <= _EPSILON:
			hostile_time_stop_remaining = 0.0

	var expired_any: bool = false
	for i: int in range(_requests.size() - 1, -1, -1):
		var req: TimeRequest = _requests[i]
		if req.remaining_sec < 0.0:
			continue
		if active_state == TimeState.CUT_IN and req.state == TimeState.SLOW_MO:
			continue
		req.remaining_sec -= dt
		if req.remaining_sec <= _EPSILON:
			_requests.remove_at(i)
			expired_any = true

	if expired_any:
		_recompute_state(true)

## 压入一条带独立优先级与持续时间的慢动作请求，返回可用于提前取消的句柄 ID。
func request_slowmo(
	duration: float,
	scale: float = 0.40,
	priority: int = 0,
	reason: StringName = &"slowmo"
) -> int:
	if duration <= 0.0:
		Log.warn(_LOG_MODULE, "忽略无效慢动作请求（reason=%s, duration=%.4f）。" % [String(reason), duration])
		return -1
	return _add_request(TimeState.SLOW_MO, clampf(scale, 0.0, 1.0), priority, duration, reason)

## 压入一条奥义 Cut-in 状态请求；duration < 0 表示持续到显式调用 release_request。
func request_cutin(
	scale: float = 0.02,
	duration: float = -1.0,
	priority: int = 0,
	reason: StringName = &"cutin"
) -> int:
	if is_zero_approx(duration):
		Log.warn(_LOG_MODULE, "忽略持续时间为 0 的 Cut-in 请求（reason=%s）。" % String(reason))
		return -1
	return _add_request(TimeState.CUT_IN, clampf(scale, 0.0, 1.0), priority, duration, reason)

## 压入一条最高优先级 Pause 请求并同步暂停 SceneTree，返回句柄 ID。
func push_pause(reason: StringName = &"pause", priority: int = 0) -> int:
	return _add_request(TimeState.PAUSE, 0.0, priority, -1.0, reason)

## 弹出指定句柄的 Pause 请求；当 handle_id < 0 时弹出最近压入的一条 Pause 请求。
func pop_pause(handle_id: int = -1) -> bool:
	if handle_id >= 0:
		for i: int in range(_requests.size() - 1, -1, -1):
			var req: TimeRequest = _requests[i]
			if req.handle_id == handle_id and req.state == TimeState.PAUSE:
				_requests.remove_at(i)
				_recompute_state(true)
				return true
		return false

	for i: int in range(_requests.size() - 1, -1, -1):
		if _requests[i].state == TimeState.PAUSE:
			_requests.remove_at(i)
			_recompute_state(true)
			return true
	return false

## 按句柄释放任意层级的时间请求（幂等操作，重复释放返回 false）。
func release_request(handle_id: int) -> bool:
	if handle_id < 0:
		return false
	for i: int in range(_requests.size() - 1, -1, -1):
		if _requests[i].handle_id == handle_id:
			_requests.remove_at(i)
			_recompute_state(true)
			return true
	return false

## 释放所有匹配指定 reason 的时间请求，返回实际移除条数。
func release_by_reason(reason: StringName) -> int:
	var removed: int = 0
	for i: int in range(_requests.size() - 1, -1, -1):
		if _requests[i].reason == reason:
			_requests.remove_at(i)
			removed += 1
	if removed > 0:
		_recompute_state(true)
	return removed

## 为单个实体施加局部受击/攻击顿帧；重复施加取最大值 max(current, duration)，绝不叠加。
func apply_hitstop(entity: Object, duration: float) -> float:
	if entity == null or not is_instance_valid(entity) or duration <= 0.0:
		return 0.0
	var entity_id: int = entity.get_instance_id()
	var current: float = float(_hitstop_timers.get(entity_id, 0.0))
	var updated: float = maxf(current, duration)
	_hitstop_timers[entity_id] = updated
	return updated

## 返回指定实体当前是否处于局部顿帧冻结状态。
func is_in_hitstop(entity: Object) -> bool:
	return get_hitstop_remaining(entity) > 0.0

## 查询指定实体剩余的局部顿帧时间（秒）。
func get_hitstop_remaining(entity: Object) -> float:
	if entity == null or not is_instance_valid(entity):
		return 0.0
	return float(_hitstop_timers.get(entity.get_instance_id(), 0.0))

## 主动清除指定实体的局部顿帧状态（如对象池回收实体时调用）。
func clear_hitstop(entity: Object) -> void:
	if entity == null:
		return
	_hitstop_timers.erase(entity.get_instance_id())

## 开启敌方专属时停（冻结所有 enemies 与 enemy_hazards 组内实体，主角与玩家武器不受影响）；重复触发取最大值。
func request_hostile_time_stop(duration: float) -> float:
	if duration <= 0.0:
		return hostile_time_stop_remaining
	hostile_time_stop_remaining = maxf(hostile_time_stop_remaining, duration)
	return hostile_time_stop_remaining

## 立即解除敌方专属时停。
func clear_hostile_time_stop() -> void:
	hostile_time_stop_remaining = 0.0

## 查询当前是否处于敌方专属时停状态。
func is_hostile_time_stopped() -> bool:
	return hostile_time_stop_remaining > _EPSILON

## 查询敌方专属时停剩余时长（秒）。
func get_hostile_time_stop_remaining() -> float:
	return hostile_time_stop_remaining

## 返回受战斗逻辑时钟缩放后的帧时间增量（Pause 时恒为 0.0）。
func get_combat_delta(real_delta: float) -> float:
	if active_state == TimeState.PAUSE:
		return 0.0
	return maxf(real_delta, 0.0) * combat_scale

## 返回单个战斗实体本帧应使用的有效时间增量（Pause、处于局部顿帧或敌方时停期间的敌对实体返回 0.0）。
func get_entity_delta(entity: Object, real_delta: float) -> float:
	if is_in_hitstop(entity):
		return 0.0
	if hostile_time_stop_remaining > _EPSILON and entity is Node:
		var node_ref: Node = entity as Node
		if node_ref.is_in_group(&"enemies") or node_ref.is_in_group(&"enemy_hazards"):
			return 0.0
	return get_combat_delta(real_delta)

## 查询指定句柄请求的剩余时间（手动持续请求返回 -1.0，不存在返回 0.0）。
func get_remaining_time(handle_id: int) -> float:
	for req: TimeRequest in _requests:
		if req.handle_id == handle_id:
			return req.remaining_sec
	return 0.0

## 当前是否处于 Pause 状态。
func is_paused() -> bool:
	return active_state == TimeState.PAUSE

## 当前是否处于 Cut-in 状态。
func is_cutin_active() -> bool:
	return active_state == TimeState.CUT_IN

## 当前是否处于 SlowMo 状态。
func is_slowmo_active() -> bool:
	return active_state == TimeState.SLOW_MO

## 返回当前生效的最高时间状态。
func get_active_state() -> TimeState:
	return active_state

## 返回当前挂在状态栈中的活跃请求总数。
func get_stack_depth() -> int:
	return _requests.size()

## 设置全局战斗节奏倍速倍率（如 1.0 原速或 2.0 二倍速），不改写 Engine.time_scale 以保持 UI 顺滑。
func set_speed_multiplier(mult: float) -> float:
	var clamped: float = clampf(mult, MIN_SPEED_MULTIPLIER, MAX_SPEED_MULTIPLIER)
	if is_equal_approx(clamped, speed_multiplier):
		return speed_multiplier
	speed_multiplier = clamped
	_recompute_state(true)
	speed_multiplier_changed.emit(speed_multiplier)
	return speed_multiplier

## 在 1.0x 原速与 2.0x 二倍速之间一键切换并返回切换后的倍速值。
func toggle_double_speed() -> float:
	var next_mult: float = NORMAL_SPEED_MULTIPLIER if is_double_speed() else DOUBLE_SPEED_MULTIPLIER
	return set_speed_multiplier(next_mult)

## 返回当前是否处于二倍速（>= 2.0x）战斗模式。
func is_double_speed() -> bool:
	return speed_multiplier >= (DOUBLE_SPEED_MULTIPLIER - 0.01)

## 返回当前全局战斗倍速倍率。
func get_speed_multiplier() -> float:
	return speed_multiplier

## 重置全部时间请求、倍速倍率与局部顿帧记录，恢复 Normal 状态与 SceneTree.paused = false。
func reset() -> void:
	var had_custom_speed: bool = not is_equal_approx(speed_multiplier, NORMAL_SPEED_MULTIPLIER)
	speed_multiplier = NORMAL_SPEED_MULTIPLIER
	_requests.clear()
	_hitstop_timers.clear()
	hostile_time_stop_remaining = 0.0
	_recompute_state(true)
	if had_custom_speed:
		speed_multiplier_changed.emit(speed_multiplier)

func _add_request(
	state: TimeState,
	scale: float,
	priority: int,
	duration: float,
	reason: StringName
) -> int:
	var req: TimeRequest = TimeRequest.new()
	req.handle_id = _next_handle_id
	_next_handle_id += 1
	req.state = state
	req.scale = scale
	req.priority = priority
	req.remaining_sec = duration
	req.reason = reason
	_requests.append(req)
	_recompute_state(true)
	return req.handle_id

func _step_hitstop_timers(dt: float) -> void:
	if _hitstop_timers.is_empty():
		return
	var expired_ids: Array[int] = []
	for key: Variant in _hitstop_timers.keys():
		var entity_id: int = int(key)
		if not is_instance_id_valid(entity_id):
			expired_ids.append(entity_id)
			continue
		var remaining: float = float(_hitstop_timers[entity_id]) - dt
		if remaining <= _EPSILON:
			expired_ids.append(entity_id)
		else:
			_hitstop_timers[entity_id] = remaining
	for entity_id: int in expired_ids:
		_hitstop_timers.erase(entity_id)

func _recompute_state(emit_signals: bool) -> void:
	var winner: TimeRequest = null
	for req: TimeRequest in _requests:
		if winner == null or _is_higher_precedence(req, winner):
			winner = req

	var next_state: TimeState = TimeState.NORMAL
	var base_scale: float = 1.0
	if winner != null:
		next_state = winner.state
		base_scale = winner.scale
	var next_scale: float = 0.0 if next_state == TimeState.PAUSE else (base_scale * speed_multiplier)

	var next_lowpass: bool = next_state == TimeState.SLOW_MO or next_state == TimeState.CUT_IN
	var scale_or_state_changed: bool = (not is_equal_approx(next_scale, combat_scale)) or (next_state != active_state)
	var lowpass_changed: bool = next_lowpass != is_audio_lowpass_active

	active_state = next_state
	combat_scale = next_scale
	is_audio_lowpass_active = next_lowpass

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		var should_pause: bool = active_state == TimeState.PAUSE
		if tree.paused != should_pause:
			tree.paused = should_pause

	if emit_signals and scale_or_state_changed:
		time_scale_changed.emit(combat_scale, active_state)

	if emit_signals and lowpass_changed:
		var cutoff: float = SLOWMO_LOWPASS_CUTOFF_HZ if is_audio_lowpass_active else DEFAULT_LOWPASS_CUTOFF_HZ
		var volume_db: float = SLOWMO_BGM_VOLUME_OFFSET_DB if is_audio_lowpass_active else 0.0
		audio_lowpass_changed.emit(is_audio_lowpass_active, cutoff, volume_db)

func _is_higher_precedence(candidate: TimeRequest, current: TimeRequest) -> bool:
	if candidate.state != current.state:
		return candidate.state > current.state
	if candidate.priority != current.priority:
		return candidate.priority > current.priority
	return candidate.scale < current.scale

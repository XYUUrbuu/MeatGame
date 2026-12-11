class_name GrazeSystem
extends Node
## 极限擦弹判定、防刷规则校验与遥测更新系统（严格对齐 GDD v2.1 第三章 3.3 与第十八章 SSOT）。
##
## 五大底层防刷铁律：
## 1. 同一 hazard_id 终身仅可触发 1 次擦弹奖励；
## 2. 单次冲刺动作期间最多结算 1 次擦弹奖励；
## 3. 全局内置冷却 0.80s（冷却期内仅发 graze_spark_triggered，不给资源与慢动作）；
## 4. 反原地刷分：过去 4.0s 内玩家净位移 < 64 px 时，能量奖励衰减 50%；
## 5. 有效奖励：0.15s 慢动作（combat_scale = 0.40）、返还 25% 当前冲刺剩余冷却、
##    奥义能量（普通 +8 / Boss +12，上限 100）、2.0s【擦弹专注】Buff（下次攻击暴击率 +40%）。

## 擦弹环标准半径（px）。
const GRAZE_RING_RADIUS_PX: float = 44.0
## 擦弹成功触发的局部逻辑慢动作持续时长（秒）。
const SLOWMO_DURATION_SEC: float = 0.15
## 擦弹成功触发的逻辑时间倍率。
const SLOWMO_SCALE: float = 0.40
## 擦弹慢动作在 TimeManager SlowMo 域内的默认优先级。
const SLOWMO_PRIORITY: int = 10
## 擦弹成功返还当前冲刺剩余冷却的比例（25%）。
const DASH_CD_REFUND_RATIO: float = 0.25
## 擦弹普通敌方攻击回复的基础奥义能量。
const ENERGY_NORMAL: float = 8.0
## 擦弹 Boss 弹幕/激光回复的基础奥义能量。
const ENERGY_BOSS: float = 12.0
## 奥义能量槽硬上限。
const MAX_ULT_ENERGY: float = 100.0
## 【擦弹专注】增益持续时间（秒）。
const FOCUS_BUFF_DURATION_SEC: float = 2.0
## 【擦弹专注】提供的下次攻击额外暴击率（+40%）。
const FOCUS_BUFF_CRIT_BONUS: float = 0.40
## 擦弹全局内置冷却时间（秒）。
const GLOBAL_COOLDOWN_SEC: float = 0.80
## 反原地刷分位移采样回溯窗口（秒）。
const STATIONARY_WINDOW_SEC: float = 4.0
## 反原地刷分的最低有效净位移阈值（px）。
const STATIONARY_MIN_DISPLACEMENT_PX: float = 64.0
## 原地衰减激活时的奥义能量倍率（50%）。
const STATIONARY_ENERGY_MULTIPLIER: float = 0.50

const _SAMPLE_INTERVAL_SEC: float = 0.05
const _EPSILON: float = 1e-6

## 单次擦弹校验的判定结果枚举。
enum GrazeOutcome {
	IGNORED_INVALID_HAZARD = 0,
	IGNORED_NOT_INVULNERABLE = 1,
	IGNORED_ALREADY_GRAZED_THIS_DASH = 2,
	IGNORED_DUPLICATE_HAZARD = 3,
	SPARK_ONLY_GLOBAL_COOLDOWN = 4,
	SUCCESS = 5,
}

## 单次擦弹校验的强类型返回结构。
class GrazeResult extends RefCounted:
	var outcome: GrazeOutcome = GrazeOutcome.IGNORED_INVALID_HAZARD
	var hazard_id: int = -1
	var is_boss: bool = false
	var energy_gained: float = 0.0
	var dash_cd_refund_ratio: float = 0.0
	var dash_cd_refunded_sec: float = 0.0
	var focus_crit_bonus: float = 0.0
	var focus_duration_sec: float = 0.0
	var stationary_penalty_applied: bool = false

## 内部历史位移采样点。
class _PositionSample extends RefCounted:
	var time_sec: float = 0.0
	var position: Vector2 = Vector2.ZERO

## 全局冷却期间擦过威胁时发出的轻量视觉火花信号（不发放任何资源奖励）。
signal graze_spark_triggered(world_pos: Vector2)

## 当前这次冲刺是否已经结算过 1 次擦弹奖励。
var has_grazed_this_dash: bool = false
## 剩余擦弹全局内置冷却时间（秒）。
var global_cooldown_remaining: float = 0.0
## 剩余【擦弹专注】Buff 持续时间（秒）。
var focus_buff_remaining: float = 0.0

var _graze_ring: Area2D = null
var _run_state: RunState = null
var _grazed_id_set: Dictionary = {}
var _sparked_ids_this_dash: Dictionary = {}
var _position_samples: Array[_PositionSample] = []
var _clock_sec: float = 0.0
var _tracking_start_sec: float = 0.0
var _has_position_tracking: bool = false
var _current_position: Vector2 = Vector2.ZERO
var _last_net_displacement_px: float = 0.0

## 绑定擦弹环节点、单局运行态与玩家起始坐标。
func setup(p_graze_ring: Area2D, p_run_state: RunState, initial_pos: Vector2) -> void:
	_graze_ring = p_graze_ring
	_run_state = p_run_state
	_ensure_telemetry_keys()
	_reset_position_tracking(initial_pos)

## 更换绑定的 RunState 引用并补齐遥测统计键。
func set_run_state(p_run_state: RunState) -> void:
	_run_state = p_run_state
	_ensure_telemetry_keys()

## 返回当前绑定的 RunState 引用。
func get_run_state() -> RunState:
	return _run_state

## 按战斗逻辑时间增量推进全局冷却、专注 Buff 计时与 4.0s 位移采样窗口。
func step(combat_delta: float, player_position: Vector2) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if not _has_position_tracking:
		_reset_position_tracking(player_position)

	if dt > 0.0:
		_clock_sec += dt
		if global_cooldown_remaining > 0.0:
			global_cooldown_remaining = maxf(global_cooldown_remaining - dt, 0.0)
			if global_cooldown_remaining <= _EPSILON:
				global_cooldown_remaining = 0.0
		if focus_buff_remaining > 0.0:
			focus_buff_remaining = maxf(focus_buff_remaining - dt, 0.0)
			if focus_buff_remaining <= _EPSILON:
				focus_buff_remaining = 0.0

	_current_position = player_position
	var should_record: bool = _position_samples.is_empty()
	if not should_record:
		var latest: _PositionSample = _position_samples[_position_samples.size() - 1]
		should_record = (_clock_sec - latest.time_sec) + _EPSILON >= _SAMPLE_INTERVAL_SEC or (dt == 0.0 and latest.position != player_position)
	if should_record:
		_append_sample(_clock_sec, player_position)

	_prune_position_samples()
	_last_net_displacement_px = _compute_window_net_displacement()

## 每次冲刺开始时调用：重置单次冲刺擦弹标记并累计 dash_count 遥测。
func on_dash_started() -> void:
	has_grazed_this_dash = false
	_sparked_ids_this_dash.clear()
	if _run_state != null:
		_ensure_telemetry_keys()
		var dash_count: int = int(_run_state.telemetry.get("dash_count", 0)) + 1
		_run_state.telemetry["dash_count"] = dash_count
		_update_success_rate()

## 扫描绑定 GrazeRing 当前重叠的全部 Layer 4 威胁体并按 5 条防刷铁律尝试结算。
func scan_overlapping_hazards(
	is_in_dash_iframes: bool,
	world_pos: Vector2,
	remaining_dash_cd: float
) -> GrazeResult:
	if _graze_ring == null or not is_instance_valid(_graze_ring):
		return GrazeResult.new()
	if not is_in_dash_iframes or has_grazed_this_dash:
		var skipped: GrazeResult = GrazeResult.new()
		skipped.outcome = (
			GrazeOutcome.IGNORED_NOT_INVULNERABLE
			if not is_in_dash_iframes
			else GrazeOutcome.IGNORED_ALREADY_GRAZED_THIS_DASH
		)
		return skipped

	var fallback_result: GrazeResult = GrazeResult.new()
	for area: Area2D in _graze_ring.get_overlapping_areas():
		if area is HazardBase:
			var attempt: GrazeResult = try_graze(
				area as HazardBase,
				is_in_dash_iframes,
				world_pos,
				remaining_dash_cd
			)
			if attempt.outcome == GrazeOutcome.SUCCESS:
				return attempt
			if attempt.outcome == GrazeOutcome.SPARK_ONLY_GLOBAL_COOLDOWN:
				fallback_result = attempt
	return fallback_result

## 对单个敌方威胁体执行完整极限擦弹校验与奖励结算。
func try_graze(
	hazard: HazardBase,
	is_in_dash_iframes: bool,
	world_pos: Vector2,
	remaining_dash_cd: float = 0.0
) -> GrazeResult:
	var result: GrazeResult = GrazeResult.new()
	if hazard == null or not is_instance_valid(hazard) or hazard.hazard_id <= 0:
		result.outcome = GrazeOutcome.IGNORED_INVALID_HAZARD
		return result

	result.hazard_id = hazard.hazard_id
	result.is_boss = hazard.is_boss

	if not is_in_dash_iframes:
		result.outcome = GrazeOutcome.IGNORED_NOT_INVULNERABLE
		return result

	if has_grazed_this_dash:
		result.outcome = GrazeOutcome.IGNORED_ALREADY_GRAZED_THIS_DASH
		return result

	if global_cooldown_remaining > _EPSILON:
		result.outcome = GrazeOutcome.SPARK_ONLY_GLOBAL_COOLDOWN
		if not _sparked_ids_this_dash.has(hazard.hazard_id):
			_sparked_ids_this_dash[hazard.hazard_id] = true
			graze_spark_triggered.emit(world_pos)
		return result

	if _grazed_id_set.has(hazard.hazard_id):
		result.outcome = GrazeOutcome.IGNORED_DUPLICATE_HAZARD
		return result

	_grazed_id_set[hazard.hazard_id] = true
	has_grazed_this_dash = true
	global_cooldown_remaining = GLOBAL_COOLDOWN_SEC

	var penalty_active: bool = is_stationary_penalty_active()
	var base_energy: float = ENERGY_BOSS if hazard.is_boss else ENERGY_NORMAL
	var granted_energy: float = base_energy * (STATIONARY_ENERGY_MULTIPLIER if penalty_active else 1.0)
	var actual_energy_gained: float = granted_energy

	if _run_state != null:
		_ensure_telemetry_keys()
		var before_energy: float = _run_state.ult_energy
		_run_state.ult_energy = clampf(before_energy + granted_energy, 0.0, MAX_ULT_ENERGY)
		actual_energy_gained = _run_state.ult_energy - before_energy
		var graze_count: int = int(_run_state.telemetry.get("graze_count", 0)) + 1
		_run_state.telemetry["graze_count"] = graze_count
		_update_success_rate()

	var refunded_cd: float = maxf(remaining_dash_cd, 0.0) * DASH_CD_REFUND_RATIO
	focus_buff_remaining = FOCUS_BUFF_DURATION_SEC

	TimeManager.request_slowmo(SLOWMO_DURATION_SEC, SLOWMO_SCALE, SLOWMO_PRIORITY, &"graze")

	result.outcome = GrazeOutcome.SUCCESS
	result.energy_gained = actual_energy_gained
	result.dash_cd_refund_ratio = DASH_CD_REFUND_RATIO
	result.dash_cd_refunded_sec = refunded_cd
	result.focus_crit_bonus = FOCUS_BUFF_CRIT_BONUS
	result.focus_duration_sec = FOCUS_BUFF_DURATION_SEC
	result.stationary_penalty_applied = penalty_active

	if is_inside_tree():
		EventBus.graze_success.emit(hazard.hazard_id, hazard.is_boss, actual_energy_gained, world_pos)

	return result

## 查询当前是否命中反原地刷分衰减（需已累计满 4.0s 追踪窗口且净位移 < 64 px）。
func is_stationary_penalty_active() -> bool:
	if not _has_position_tracking:
		return false
	if (_clock_sec - _tracking_start_sec) + _EPSILON < STATIONARY_WINDOW_SEC:
		return false
	return _last_net_displacement_px + _EPSILON < STATIONARY_MIN_DISPLACEMENT_PX

## 返回玩家在回溯窗口（最多 4.0s）内的净位移（px）。
func get_window_net_displacement_px() -> float:
	return _last_net_displacement_px

## 查询指定 hazard_id 是否已在本局消耗过终身擦弹判定。
func has_grazed_hazard(hazard_id: int) -> bool:
	return _grazed_id_set.has(hazard_id)

## 查询当前【擦弹专注】Buff 提供的额外暴击率（未激活时返回 0.0）。
func get_active_focus_crit_bonus() -> float:
	return FOCUS_BUFF_CRIT_BONUS if focus_buff_remaining > _EPSILON else 0.0

## 消耗【擦弹专注】Buff 并返回本次攻击应获得的额外暴击率（+0.40 或 0.0）。
func consume_focus_crit_bonus() -> float:
	if focus_buff_remaining <= _EPSILON:
		return 0.0
	focus_buff_remaining = 0.0
	return FOCUS_BUFF_CRIT_BONUS

## 重置擦弹系统全部局内历史、冷却与位移采样记录。
func reset(initial_pos: Vector2 = Vector2.ZERO) -> void:
	has_grazed_this_dash = false
	global_cooldown_remaining = 0.0
	focus_buff_remaining = 0.0
	_grazed_id_set.clear()
	_sparked_ids_this_dash.clear()
	_clock_sec = 0.0
	_reset_position_tracking(initial_pos)
	if _run_state != null:
		_run_state.ult_energy = 0.0
		_run_state.telemetry["graze_count"] = 0
		_run_state.telemetry["dash_count"] = 0
		_run_state.telemetry["graze_success_rate"] = 0.0

func _reset_position_tracking(initial_pos: Vector2) -> void:
	_position_samples.clear()
	_tracking_start_sec = _clock_sec
	_current_position = initial_pos
	_has_position_tracking = true
	_last_net_displacement_px = 0.0
	_append_sample(_clock_sec, initial_pos)

func _append_sample(time_sec: float, pos: Vector2) -> void:
	var sample: _PositionSample = _PositionSample.new()
	sample.time_sec = time_sec
	sample.position = pos
	_position_samples.append(sample)

func _prune_position_samples() -> void:
	if _position_samples.size() <= 2:
		return
	var cutoff_sec: float = _clock_sec - STATIONARY_WINDOW_SEC
	while _position_samples.size() > 2 and _position_samples[1].time_sec <= cutoff_sec:
		_position_samples.remove_at(0)

func _compute_window_net_displacement() -> float:
	if _position_samples.is_empty():
		return 0.0
	var target_time: float = _clock_sec - STATIONARY_WINDOW_SEC
	var reference_pos: Vector2 = _sample_position_at(target_time)
	return _current_position.distance_to(reference_pos)

func _sample_position_at(target_time: float) -> Vector2:
	var first: _PositionSample = _position_samples[0]
	if target_time <= first.time_sec or _position_samples.size() == 1:
		return first.position
	for i: int in range(1, _position_samples.size()):
		var prev: _PositionSample = _position_samples[i - 1]
		var curr: _PositionSample = _position_samples[i]
		if target_time <= curr.time_sec:
			var span: float = curr.time_sec - prev.time_sec
			if span <= _EPSILON:
				return curr.position
			var weight: float = clampf((target_time - prev.time_sec) / span, 0.0, 1.0)
			return prev.position.lerp(curr.position, weight)
	return _position_samples[_position_samples.size() - 1].position

func _ensure_telemetry_keys() -> void:
	if _run_state == null:
		return
	if not _run_state.telemetry.has("graze_count"):
		_run_state.telemetry["graze_count"] = 0
	if not _run_state.telemetry.has("dash_count"):
		_run_state.telemetry["dash_count"] = 0
	if not _run_state.telemetry.has("graze_success_rate"):
		_run_state.telemetry["graze_success_rate"] = 0.0

func _update_success_rate() -> void:
	if _run_state == null:
		return
	var grazes: int = int(_run_state.telemetry.get("graze_count", 0))
	var dashes: int = int(_run_state.telemetry.get("dash_count", 0))
	_run_state.telemetry["graze_success_rate"] = float(grazes) / float(dashes) if dashes > 0 else 0.0

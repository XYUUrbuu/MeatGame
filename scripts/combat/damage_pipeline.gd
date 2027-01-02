extends Node
## 伤害结算与 12 条防递归/数值安全管线 Autoload（对齐 GDD v2.1 第四章 4.1 与第十八章 SSOT）。
##
## 落地规则总览：
## 1. 唯一递增 attack_id 与 root_attack_id。
## 2. 派生伤害强制记录 source_id 与 parent_attack_id。
## 3. 严格区分 PRIMARY / DERIVED / DOT / ENVIRONMENTAL 四类 DamageCategory。
## 4. 事件触发权限白名单（PRIMARY 允许 OnHit/OnCrit/OnKill；DERIVED 受 depth 与 can_trigger_procs 限制；DOT/ENVIRONMENTAL 仅允许 OnKill）。
## 5. 禁止自我触发（基于 AttackContext.visited_effect_ids）。
## 6. 最大触发深度上限 MAX_TRIGGER_DEPTH = 3。
## 7. 同一 root_attack_id 最大连锁目标次数 MAX_CHAIN_COUNT = 6。
## 8. 单遗物内部触发冷却（ICD）。
## 9. 单目标 0.5s 滑动窗口内同效果最多命中 4 次。
## 10. 每逻辑帧全局派生上限 MAX_TRIGGERS_PER_FRAME = 24，超限跳过特效并按 70% 合并结算且输出日志警告。
## 11. 多遗物互锁环路截断（基于 AttackContext.visited_relic_ids）。
## 12. 攻速上限 12 次/秒（1:1 溢出转伤害倍率）与玩家召唤物硬上限 8 个（溢出 +25%/个伤害）。

## 派生触发链路最大深度（PRIMARY 为 0，最多连续派生 3 层）。
const MAX_TRIGGER_DEPTH: int = 3
## 同一 root_attack_id 累计允许的最大连锁/传导/弹射次数。
const MAX_CHAIN_COUNT: int = 6
## 单遗物缺省内部触发冷却时间（秒）。
const DEFAULT_RELIC_ICD: float = 0.10
## 单目标同效果命中限流的滑动窗口长度（秒）。
const TARGET_EFFECT_WINDOW_SEC: float = 0.5
## 单目标在滑动窗口内允许被同一种派生效果命中的最大次数。
const MAX_SAME_EFFECT_HITS_PER_TARGET: int = 4
## 每逻辑帧全局允许创建的派生效果硬上限。
const MAX_TRIGGERS_PER_FRAME: int = 24
## 超出每帧全局触发上限时的伤害合并折算系数。
const OVERFLOW_DAMAGE_RATIO: float = 0.70
## 基础暴击倍率（150%）。
const DEFAULT_CRIT_MULTIPLIER: float = 1.5
## 溢出暴击率转化后的超暴击倍率（250%）。
const SUPER_CRIT_MULTIPLIER: float = 2.5
## 武器实际攻速硬上限（次/秒）。
const MAX_ATTACKS_PER_SECOND: float = 12.0
## 同屏玩家召唤物硬上限（个）。
const MAX_PLAYER_SUMMONS: int = 8
## 超出召唤物上限后每个溢出单位提供的伤害倍率加成。
const OVERFLOW_SUMMON_DAMAGE_BONUS: float = 0.25

const _MAX_TRACKED_ROOT_CHAINS: int = 512
const _EPSILON: float = 1e-6
const _LOG_MODULE: String = "DamagePipeline"

## 派生请求或伤害结算被安全机制截断的具体原因。
enum BlockReason {
	NONE = 0,
	INVALID_TARGET = 1,
	INVALID_CONTEXT = 2,
	CATEGORY_DISALLOWED = 3,
	PROCS_DISABLED = 4,
	MAX_DEPTH_REACHED = 5,
	SELF_TRIGGER = 6,
	RELIC_CYCLE = 7,
	MAX_CHAIN_REACHED = 8,
	RELIC_ICD = 9,
	TARGET_WINDOW_CAP = 10,
	FRAME_TRIGGER_CAP = 11,
}

## 单次伤害结算结果载体（对应附录 A.1 的 DamageResult）。
class DamageResult extends RefCounted:
	var accepted: bool = false
	var block_reason: BlockReason = BlockReason.NONE
	var attack_id: int = 0
	var root_attack_id: int = 0
	var final_damage: float = 0.0
	var is_crit: bool = false
	var is_super_crit: bool = false
	var is_kill: bool = false
	var can_trigger_on_hit: bool = false
	var can_trigger_on_crit: bool = false
	var can_trigger_on_kill: bool = false
	var spawn_vfx: bool = false

## 单次派生上下文创建与准入校验结果。
class DerivedDispatchResult extends RefCounted:
	var allowed: bool = false
	var block_reason: BlockReason = BlockReason.NONE
	var context: AttackContext = null
	var spawn_vfx: bool = false
	var degraded_by_frame_cap: bool = false
	var merged_overflow_damage: float = 0.0

## 高频攻速与召唤物硬上限的换算结果（对应第四章 4.1 规则 12）。
class CapResolution extends RefCounted:
	var effective_value: float = 0.0
	var overflow_damage_multiplier: float = 1.0

var _next_attack_id: int = 1
var _next_relic_runtime_id: int = 1
var _relic_runtime_ids: Dictionary = {}
var _chain_counts_by_root: Dictionary = {}
var _chain_root_order: Array[int] = []
var _relic_last_trigger_sec: Dictionary = {}
var _target_effect_hits: Dictionary = {}
var _pending_overflow_by_target: Dictionary = {}
var _frame_trigger_count: int = 0
var _frame_cap_warned: bool = false
var _last_cap_log_ms: int = -1
var _last_physics_frame: int = -1
var _clock_sec: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _active_run_state: RunState = null
var _bonus_crit_damage_multiplier: float = 0.0

## 绑定当前活跃单局 RunState，使每次结算后的实际伤害自动累加至 damage_by_source 输出战报。
func bind_run_state(p_run_state: RunState) -> void:
	_active_run_state = p_run_state

## 设置临时全局暴击伤害加成（如橘福福【威风】强化态 +0.45 暴伤倍率）。
func set_bonus_crit_damage_multiplier(bonus: float) -> void:
	_bonus_crit_damage_multiplier = clampf(bonus, 0.0, 2.5)

## 查询当前临时全局暴击伤害加成。
func get_bonus_crit_damage_multiplier() -> float:
	return _bonus_crit_damage_multiplier

func _ready() -> void:
	_rng.randomize()

func _physics_process(delta: float) -> void:
	var physics_frame: int = Engine.get_physics_frames()
	if physics_frame == _last_physics_frame:
		return
	_last_physics_frame = physics_frame
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	begin_new_frame(combat_delta)

## 推进管线战斗逻辑时钟，先合并结算上一帧的溢出伤害，再清零本帧派生计数器。
func begin_new_frame(combat_delta: float = 0.0) -> void:
	if combat_delta > 0.0:
		_clock_sec += combat_delta
	flush_overflow_damage()
	_frame_trigger_count = 0
	_frame_cap_warned = false

## 仅推进战斗逻辑时钟（不重置本帧计数，便于精确测试时间窗口与 ICD）。
func advance_clock(combat_delta: float) -> void:
	if combat_delta > 0.0:
		_clock_sec += combat_delta

## 分配全局唯一递增攻击 ID（规则 1）。
func allocate_attack_id() -> int:
	var allocated: int = _next_attack_id
	_next_attack_id += 1
	return allocated

## 将 RelicData.id（StringName）映射为当前会话稳定唯一的正整数 ID，以写入 PackedInt32Array。
func get_relic_runtime_id(relic_id: StringName) -> int:
	if relic_id == &"":
		return -1
	if _relic_runtime_ids.has(relic_id):
		return int(_relic_runtime_ids[relic_id])
	var assigned: int = _next_relic_runtime_id
	_next_relic_runtime_id += 1
	_relic_runtime_ids[relic_id] = assigned
	return assigned

## 构建深度为 0 的 PRIMARY 主攻击上下文（规则 1、3）。
func create_primary_context(
	source_id: StringName,
	base_damage: float,
	crit_chance: float = 0.10,
	crit_multiplier: float = DEFAULT_CRIT_MULTIPLIER,
	can_trigger_procs: bool = true
) -> AttackContext:
	var id: int = allocate_attack_id()
	var ctx: AttackContext = AttackContext.new()
	ctx.attack_id = id
	ctx.root_attack_id = id
	ctx.parent_attack_id = -1
	ctx.category = AttackContext.DamageCategory.PRIMARY
	ctx.source_id = source_id
	ctx.base_damage = maxf(base_damage, 0.0)
	ctx.crit_chance = maxf(crit_chance, 0.0)
	ctx.crit_multiplier = maxf(crit_multiplier, 1.0)
	ctx.trigger_depth = 0
	ctx.can_trigger_procs = can_trigger_procs
	return ctx

## 构建 DOT 持续伤害上下文（禁止触发 OnHit/OnCrit，仅允许触发 OnKill）。
func create_dot_context(
	source_id: StringName,
	base_damage: float,
	parent_ctx: AttackContext = null
) -> AttackContext:
	var id: int = allocate_attack_id()
	var ctx: AttackContext = AttackContext.new()
	ctx.attack_id = id
	ctx.root_attack_id = parent_ctx.root_attack_id if parent_ctx != null and parent_ctx.root_attack_id > 0 else id
	ctx.parent_attack_id = parent_ctx.attack_id if parent_ctx != null else -1
	ctx.category = AttackContext.DamageCategory.DOT
	ctx.source_id = source_id
	ctx.base_damage = maxf(base_damage, 0.0)
	ctx.crit_chance = 0.0
	ctx.crit_multiplier = 1.0
	ctx.trigger_depth = parent_ctx.trigger_depth if parent_ctx != null else 0
	ctx.can_trigger_procs = false
	if parent_ctx != null:
		ctx.visited_relic_ids = parent_ctx.visited_relic_ids.duplicate()
		ctx.visited_effect_ids = parent_ctx.visited_effect_ids.duplicate()
	return ctx

## 构建 ENVIRONMENTAL 地图机关伤害上下文（禁止触发 OnHit/OnCrit，仅允许触发 OnKill）。
func create_environmental_context(source_id: StringName, base_damage: float) -> AttackContext:
	var id: int = allocate_attack_id()
	var ctx: AttackContext = AttackContext.new()
	ctx.attack_id = id
	ctx.root_attack_id = id
	ctx.parent_attack_id = -1
	ctx.category = AttackContext.DamageCategory.ENVIRONMENTAL
	ctx.source_id = source_id
	ctx.base_damage = maxf(base_damage, 0.0)
	ctx.crit_chance = 0.0
	ctx.crit_multiplier = 1.0
	ctx.trigger_depth = 0
	ctx.can_trigger_procs = false
	return ctx

## 校验给定上下文是否拥有触发 OnHit 派生的白名单权限（规则 4、6）。
func can_context_trigger_on_hit(ctx: AttackContext) -> bool:
	if ctx == null:
		return false
	match ctx.category:
		AttackContext.DamageCategory.PRIMARY:
			return true
		AttackContext.DamageCategory.DERIVED:
			return ctx.can_trigger_procs and ctx.trigger_depth < MAX_TRIGGER_DEPTH
		AttackContext.DamageCategory.DOT, AttackContext.DamageCategory.ENVIRONMENTAL:
			return false
	return false

## 校验给定上下文是否拥有触发 OnCrit 派生的白名单权限（规则 4、6）。
func can_context_trigger_on_crit(ctx: AttackContext, is_crit: bool) -> bool:
	return is_crit and can_context_trigger_on_hit(ctx)

## 校验给定上下文是否拥有触发 OnKill 的白名单权限（四类伤害击杀后均允许触发）。
func can_context_trigger_on_kill(ctx: AttackContext, is_kill: bool) -> bool:
	return ctx != null and is_kill

## 执行规则 1–11 全套准入校验；通过时分配并返回一个已继承并追加 visited 集合的派生 AttackContext。
## 结构性拦截（权限/环路/自触发/深度/连锁）优先于有状态节流（ICD/目标窗口/帧上限），避免无效请求消耗额度。
func try_create_derived_context(
	parent_ctx: AttackContext,
	target: Node2D,
	source_id: StringName,
	base_damage: float,
	effect_id: StringName = &"",
	relic_numeric_id: int = -1,
	relic_icd: float = 0.0,
	crit_chance: float = 0.0,
	crit_multiplier: float = DEFAULT_CRIT_MULTIPLIER,
	can_trigger_procs: bool = false,
	chain_step: int = 1,
	from_kill_event: bool = false
) -> DerivedDispatchResult:
	var dispatch: DerivedDispatchResult = DerivedDispatchResult.new()

	if parent_ctx == null or source_id == &"":
		dispatch.block_reason = BlockReason.INVALID_CONTEXT
		Log.error(_LOG_MODULE, "派生请求缺少有效 parent_ctx 或 source_id。")
		return dispatch

	if target == null or not is_instance_valid(target):
		dispatch.block_reason = BlockReason.INVALID_TARGET
		return dispatch

	_ensure_attack_ids(parent_ctx)

	if not from_kill_event:
		if (
			parent_ctx.category == AttackContext.DamageCategory.DOT
			or parent_ctx.category == AttackContext.DamageCategory.ENVIRONMENTAL
		):
			dispatch.block_reason = BlockReason.CATEGORY_DISALLOWED
			return dispatch
		if parent_ctx.category == AttackContext.DamageCategory.DERIVED and not parent_ctx.can_trigger_procs:
			dispatch.block_reason = BlockReason.PROCS_DISABLED
			return dispatch

	var resolved_effect_id: StringName = effect_id if effect_id != &"" else source_id

	# 规则 11：多遗物互锁环路截断
	if relic_numeric_id >= 0 and parent_ctx.visited_relic_ids.has(relic_numeric_id):
		dispatch.block_reason = BlockReason.RELIC_CYCLE
		return dispatch

	# 规则 5：禁止自我触发（同派生链内不可再次触发已访问效果）
	if parent_ctx.visited_effect_ids.has(resolved_effect_id):
		dispatch.block_reason = BlockReason.SELF_TRIGGER
		return dispatch
	if parent_ctx.category == AttackContext.DamageCategory.DERIVED and parent_ctx.source_id == resolved_effect_id:
		dispatch.block_reason = BlockReason.SELF_TRIGGER
		return dispatch

	# 规则 6：最大触发深度上限（PRIMARY=0，最高派生到深度 3）
	if parent_ctx.trigger_depth >= MAX_TRIGGER_DEPTH:
		dispatch.block_reason = BlockReason.MAX_DEPTH_REACHED
		return dispatch

	# 规则 7：同一 root_attack_id 最大连锁目标次数上限
	var normalized_chain_step: int = maxi(chain_step, 0)
	var current_chain: int = int(_chain_counts_by_root.get(parent_ctx.root_attack_id, 0))
	if normalized_chain_step > 0 and (current_chain + normalized_chain_step) > MAX_CHAIN_COUNT:
		dispatch.block_reason = BlockReason.MAX_CHAIN_REACHED
		return dispatch

	# 规则 8：单遗物内部触发冷却（ICD）
	if relic_numeric_id >= 0 and relic_icd > 0.0 and _relic_last_trigger_sec.has(relic_numeric_id):
		var last_trigger_sec: float = float(_relic_last_trigger_sec[relic_numeric_id])
		if (_clock_sec - last_trigger_sec) + _EPSILON < relic_icd:
			dispatch.block_reason = BlockReason.RELIC_ICD
			return dispatch

	# 规则 9：单目标任意 0.5s 滑动窗口内同一种派生效果最多命中 4 次
	var target_id: int = target.get_instance_id()
	var target_effect_key: String = _make_target_effect_key(target_id, resolved_effect_id)
	var recent_hits: Array[float] = _prune_target_effect_hits(target_effect_key)
	if recent_hits.size() >= MAX_SAME_EFFECT_HITS_PER_TARGET:
		dispatch.block_reason = BlockReason.TARGET_WINDOW_CAP
		return dispatch

	# 规则 10：每逻辑帧全局派生上限 24，超限跳过特效并按 70% 合并待结算伤害
	var clamped_damage: float = maxf(base_damage, 0.0)
	if _frame_trigger_count >= MAX_TRIGGERS_PER_FRAME:
		var merged_damage: float = clamped_damage * OVERFLOW_DAMAGE_RATIO
		_pending_overflow_by_target[target_id] = float(_pending_overflow_by_target.get(target_id, 0.0)) + merged_damage
		dispatch.allowed = false
		dispatch.block_reason = BlockReason.FRAME_TRIGGER_CAP
		dispatch.spawn_vfx = false
		dispatch.degraded_by_frame_cap = true
		dispatch.merged_overflow_damage = merged_damage
		if not _frame_cap_warned:
			_frame_cap_warned = true
			var now_ms: int = Time.get_ticks_msec()
			if _last_cap_log_ms < 0 or (now_ms - _last_cap_log_ms) >= 30000:
				_last_cap_log_ms = now_ms
				Log.info(
					_LOG_MODULE,
					"每帧全局派生触发达到上限 %d，后续请求跳过 VFX 并按 %.0f%% 合并结算。"
					% [MAX_TRIGGERS_PER_FRAME, OVERFLOW_DAMAGE_RATIO * 100.0]
				)
		return dispatch

	# 所有安全规则通过，提交本条派生的状态额度
	_frame_trigger_count += 1
	if normalized_chain_step > 0:
		_record_chain_count(parent_ctx.root_attack_id, current_chain + normalized_chain_step)
	if relic_numeric_id >= 0:
		_relic_last_trigger_sec[relic_numeric_id] = _clock_sec
	recent_hits.append(_clock_sec)
	_target_effect_hits[target_effect_key] = recent_hits

	var child: AttackContext = parent_ctx.clone()
	child.attack_id = allocate_attack_id()
	child.root_attack_id = parent_ctx.root_attack_id
	child.parent_attack_id = parent_ctx.attack_id
	child.category = AttackContext.DamageCategory.DERIVED
	child.source_id = source_id
	child.base_damage = clamped_damage
	child.crit_chance = maxf(crit_chance, 0.0)
	child.crit_multiplier = maxf(crit_multiplier, 1.0)
	child.trigger_depth = parent_ctx.trigger_depth + 1
	child.can_trigger_procs = can_trigger_procs
	if parent_ctx.category == AttackContext.DamageCategory.DERIVED and parent_ctx.source_id != &"":
		if not child.visited_effect_ids.has(parent_ctx.source_id):
			child.visited_effect_ids.append(parent_ctx.source_id)
	child.visited_effect_ids.append(resolved_effect_id)
	if relic_numeric_id >= 0:
		child.visited_relic_ids.append(relic_numeric_id)

	dispatch.allowed = true
	dispatch.block_reason = BlockReason.NONE
	dispatch.context = child
	dispatch.spawn_vfx = true
	return dispatch

## 使用 RelicData.id（StringName）作为标识的便捷派生申请入口。
func try_create_relic_derived_context(
	parent_ctx: AttackContext,
	target: Node2D,
	relic_id: StringName,
	base_damage: float,
	effect_id: StringName = &"",
	relic_icd: float = DEFAULT_RELIC_ICD,
	crit_chance: float = 0.0,
	crit_multiplier: float = DEFAULT_CRIT_MULTIPLIER,
	can_trigger_procs: bool = false,
	chain_step: int = 1,
	from_kill_event: bool = false
) -> DerivedDispatchResult:
	var numeric_id: int = get_relic_runtime_id(relic_id)
	return try_create_derived_context(
		parent_ctx,
		target,
		relic_id,
		base_damage,
		effect_id,
		numeric_id,
		relic_icd,
		crit_chance,
		crit_multiplier,
		can_trigger_procs,
		chain_step,
		from_kill_event
	)

## 结算单次攻击伤害（含暴击/溢出超暴击计算），调用目标 apply_damage（若存在）并发出标准 EventBus 信号。
## crit_roll / super_crit_roll 传入 [0.0, 1.0) 时用于确定性测试；默认 -1.0 使用内部随机数生成器。
func process_damage(
	ctx: AttackContext,
	target: Node2D,
	crit_roll: float = -1.0,
	super_crit_roll: float = -1.0,
	damage_taken_multiplier: float = 1.0,
	spawn_vfx: bool = true
) -> DamageResult:
	var result: DamageResult = DamageResult.new()
	if ctx == null:
		result.block_reason = BlockReason.INVALID_CONTEXT
		return result
	if target == null or not is_instance_valid(target):
		result.block_reason = BlockReason.INVALID_TARGET
		return result

	_ensure_attack_ids(ctx)

	var is_crit: bool = false
	var is_super_crit: bool = false
	if ctx.crit_chance > 1.0:
		is_crit = true
		var overflow_crit_chance: float = clampf(ctx.crit_chance - 1.0, 0.0, 1.0)
		var rolled_super: float = super_crit_roll if super_crit_roll >= 0.0 else _rng.randf()
		is_super_crit = rolled_super < overflow_crit_chance
	elif ctx.crit_chance > 0.0:
		var rolled_crit: float = crit_roll if crit_roll >= 0.0 else _rng.randf()
		is_crit = rolled_crit < ctx.crit_chance

	var multiplier: float = 1.0
	if is_super_crit:
		multiplier = maxf(ctx.crit_multiplier, SUPER_CRIT_MULTIPLIER) + _bonus_crit_damage_multiplier
	elif is_crit:
		multiplier = maxf(ctx.crit_multiplier, 1.0) + _bonus_crit_damage_multiplier

	var final_damage: float = maxf(ctx.base_damage, 0.0) * multiplier * maxf(damage_taken_multiplier, 0.0)
	var is_kill: bool = _apply_damage_to_target(target, final_damage, ctx)
	if _active_run_state != null and final_damage > 0.0:
		_active_run_state.record_damage(ctx.source_id, final_damage)

	result.accepted = true
	result.block_reason = BlockReason.NONE
	result.attack_id = ctx.attack_id
	result.root_attack_id = ctx.root_attack_id
	result.final_damage = final_damage
	result.is_crit = is_crit
	result.is_super_crit = is_super_crit
	result.is_kill = is_kill
	result.can_trigger_on_hit = can_context_trigger_on_hit(ctx)
	result.can_trigger_on_crit = can_context_trigger_on_crit(ctx, is_crit)
	result.can_trigger_on_kill = can_context_trigger_on_kill(ctx, is_kill)
	result.spawn_vfx = spawn_vfx

	if is_inside_tree():
		EventBus.enemy_hit.emit(target, ctx, final_damage, is_crit)
		if ctx.category == AttackContext.DamageCategory.PRIMARY and is_instance_valid(target):
			EventBus.weapon_hit.emit(ctx.source_id, target, ctx)
		if is_crit and is_instance_valid(target):
			EventBus.crit_triggered.emit(target, ctx, is_super_crit)
		if is_kill and is_instance_valid(target):
			EventBus.enemy_killed.emit(target, ctx, target.global_position)

	return result

## 将超出每帧全局派生上限后累计的 70% 合并伤害一次性结算到存活目标（不再触发 OnHit/OnCrit 与特效）。
func flush_overflow_damage() -> Array[Dictionary]:
	var flushed: Array[Dictionary] = []
	if _pending_overflow_by_target.is_empty():
		return flushed

	var snapshot: Dictionary = _pending_overflow_by_target.duplicate()
	_pending_overflow_by_target.clear()

	for key: Variant in snapshot.keys():
		var target_id: int = int(key)
		var total_damage: float = float(snapshot[key])
		if total_damage <= 0.0 or not is_instance_id_valid(target_id):
			continue
		var obj: Object = instance_from_id(target_id)
		if not (obj is Node2D):
			continue
		var target: Node2D = obj as Node2D
		var id: int = allocate_attack_id()
		var overflow_ctx: AttackContext = AttackContext.new()
		overflow_ctx.attack_id = id
		overflow_ctx.root_attack_id = id
		overflow_ctx.parent_attack_id = -1
		overflow_ctx.category = AttackContext.DamageCategory.DERIVED
		overflow_ctx.source_id = &"overflow_merged"
		overflow_ctx.base_damage = total_damage
		overflow_ctx.crit_chance = 0.0
		overflow_ctx.crit_multiplier = 1.0
		overflow_ctx.trigger_depth = MAX_TRIGGER_DEPTH
		overflow_ctx.can_trigger_procs = false

		var is_kill: bool = _apply_damage_to_target(target, total_damage, overflow_ctx)
		if _active_run_state != null and total_damage > 0.0:
			_active_run_state.record_damage(overflow_ctx.source_id, total_damage)
		if is_inside_tree():
			EventBus.enemy_hit.emit(target, overflow_ctx, total_damage, false)
			if is_kill and is_instance_valid(target):
				EventBus.enemy_killed.emit(target, overflow_ctx, target.global_position)

		flushed.append({
			"target_id": target_id,
			"damage": total_damage,
			"is_kill": is_kill,
		})

	return flushed

## 计算武器攻速硬上限（12 次/秒）及 1:1 溢出伤害倍率（规则 12）。
func resolve_attack_speed_cap(raw_attacks_per_sec: float) -> CapResolution:
	var res: CapResolution = CapResolution.new()
	var clamped: float = maxf(raw_attacks_per_sec, 0.0)
	if clamped <= MAX_ATTACKS_PER_SECOND:
		res.effective_value = clamped
		res.overflow_damage_multiplier = 1.0
	else:
		res.effective_value = MAX_ATTACKS_PER_SECOND
		res.overflow_damage_multiplier = clamped / MAX_ATTACKS_PER_SECOND
	return res

## 计算同屏玩家召唤物硬上限（8 个）及溢出伤害倍率（+25%/个，规则 12）。
func resolve_summon_cap(desired_count: int) -> CapResolution:
	var res: CapResolution = CapResolution.new()
	var clamped: int = maxi(desired_count, 0)
	if clamped <= MAX_PLAYER_SUMMONS:
		res.effective_value = float(clamped)
		res.overflow_damage_multiplier = 1.0
	else:
		var overflow: int = clamped - MAX_PLAYER_SUMMONS
		res.effective_value = float(MAX_PLAYER_SUMMONS)
		res.overflow_damage_multiplier = 1.0 + float(overflow) * OVERFLOW_SUMMON_DAMAGE_BONUS
	return res

## 查询指定根攻击已消耗的连锁目标计数。
func get_chain_count(root_attack_id: int) -> int:
	return int(_chain_counts_by_root.get(root_attack_id, 0))

## 返回当前逻辑帧已放行的派生效果次数。
func get_frame_trigger_count() -> int:
	return _frame_trigger_count

## 返回目标当前待合并结算的溢出伤害总额。
func get_pending_overflow_damage(target: Node2D) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	return float(_pending_overflow_by_target.get(target.get_instance_id(), 0.0))

## 返回管线内部累计的战斗逻辑时钟秒数。
func get_clock_sec() -> float:
	return _clock_sec

## 设置内部随机数生成器种子（用于确定性测试或回放）。
func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

## 清空全部运行时防递归与限流缓存（用于新开一局或单元测试隔离）。
func reset() -> void:
	_bonus_crit_damage_multiplier = 0.0
	_next_attack_id = 1
	_next_relic_runtime_id = 1
	_relic_runtime_ids.clear()
	_chain_counts_by_root.clear()
	_chain_root_order.clear()
	_relic_last_trigger_sec.clear()
	_target_effect_hits.clear()
	_pending_overflow_by_target.clear()
	_frame_trigger_count = 0
	_frame_cap_warned = false
	_last_physics_frame = -1
	_clock_sec = 0.0
	_active_run_state = null

func _ensure_attack_ids(ctx: AttackContext) -> void:
	if ctx.attack_id <= 0:
		ctx.attack_id = allocate_attack_id()
	if ctx.root_attack_id <= 0:
		ctx.root_attack_id = ctx.attack_id

func _apply_damage_to_target(target: Node2D, amount: float, ctx: AttackContext) -> bool:
	if target.has_method(&"apply_damage"):
		var outcome: Variant = target.call(&"apply_damage", amount, ctx)
		if outcome is bool:
			return outcome as bool
	return false

func _record_chain_count(root_attack_id: int, new_count: int) -> void:
	if not _chain_counts_by_root.has(root_attack_id):
		_chain_root_order.append(root_attack_id)
		if _chain_root_order.size() > _MAX_TRACKED_ROOT_CHAINS:
			var evicted_root_id: int = int(_chain_root_order.pop_front())
			_chain_counts_by_root.erase(evicted_root_id)
	_chain_counts_by_root[root_attack_id] = new_count

func _make_target_effect_key(target_id: int, effect_id: StringName) -> String:
	return "%d:%s" % [target_id, String(effect_id)]

func _prune_target_effect_hits(target_effect_key: String) -> Array[float]:
	var pruned: Array[float] = []
	if not _target_effect_hits.has(target_effect_key):
		return pruned
	var raw_list: Variant = _target_effect_hits[target_effect_key]
	if raw_list is Array:
		for entry: Variant in raw_list:
			var ts: float = float(entry)
			if (_clock_sec - ts) + _EPSILON < TARGET_EFFECT_WINDOW_SEC:
				pruned.append(ts)
	if pruned.is_empty():
		_target_effect_hits.erase(target_effect_key)
	else:
		_target_effect_hits[target_effect_key] = pruned
	return pruned

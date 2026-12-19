class_name AttackContext
extends RefCounted
## 攻击与防递归触发链核心载体（严格对齐 GDD v2.1 附录 A.2）。

## 四类伤害来源分类枚举。
enum DamageCategory {
	PRIMARY,
	DERIVED,
	DOT,
	ENVIRONMENTAL,
}

## 当前攻击或派生实例的全局唯一递增 ID。
var attack_id: int = 0
## 整条触发链起点的根攻击 ID。
var root_attack_id: int = 0
## 父级攻击 ID（根攻击为 -1）。
var parent_attack_id: int = -1
## 伤害来源分类。
var category: DamageCategory = DamageCategory.PRIMARY
## 伤害来源标识（武器 ID、遗物 ID、效果 ID 或环境机关 ID）。
var source_id: StringName = &""
## 基础伤害值。
var base_damage: float = 0.0
## 暴击率（大于 1.0 的溢出部分转化为超暴击率）。
var crit_chance: float = 0.0
## 暴击倍率（默认 1.5 = 150%）。
var crit_multiplier: float = 1.5
## 当前派生触发深度（PRIMARY 固定为 0）。
var trigger_depth: int = 0
## 是否显式允许继续触发 OnHit/OnCrit 派生效果。
var can_trigger_procs: bool = true
## 当前派生链已访问过的遗物数值 ID 列表（用于环路截断）。
var visited_relic_ids: PackedInt32Array = PackedInt32Array()
## 当前派生链已访问过的效果 ID 列表（用于禁止自触发）。
var visited_effect_ids: Array[StringName] = []
## 是否为禁止二次传导的衍生伤害（如 S21 电子手铐传导伤害，严禁递归死循环）。
var is_non_propagating: bool = false
## 是否为真实伤害（跳过易伤/破防等额外承伤倍率缩放）。
var is_true_damage: bool = false

## 深拷贝当前攻击上下文，避免同层并行派生分支共享 visited 集合。
func clone() -> AttackContext:
	var copy: AttackContext = AttackContext.new()
	copy.attack_id = attack_id
	copy.root_attack_id = root_attack_id
	copy.parent_attack_id = parent_attack_id
	copy.category = category
	copy.source_id = source_id
	copy.base_damage = base_damage
	copy.crit_chance = crit_chance
	copy.crit_multiplier = crit_multiplier
	copy.trigger_depth = trigger_depth
	copy.can_trigger_procs = can_trigger_procs
	copy.visited_relic_ids = visited_relic_ids.duplicate()
	copy.visited_effect_ids = visited_effect_ids.duplicate()
	copy.is_non_propagating = is_non_propagating
	copy.is_true_damage = is_true_damage
	return copy

class_name RunState
extends RefCounted
## 单局游戏实时运行状态（严格对齐 GDD v2.1 附录 A.2）。

## 本局已进行的战斗秒数。
var elapsed_sec: float = 0.0
## 当前角色等级。
var level: int = 1
## 当前等级已累计经验值。
@warning_ignore("shadowed_global_identifier")
var exp: int = 0
## 当前持有局内金币。
var gold: int = 0
## 当前持有的黑市免单券张数（砍爆 0.01% 宝箱获得，可在移动黑市 0 金币白嫖任意一项）。
var black_market_free_vouchers: int = 0
## 当前觉醒奥义能量（满值 100.0）。
var ult_energy: float = 0.0
## 已装备武器栏位列表：[{data: WeaponData, level: int, evolved: bool}]。
var weapons: Array[Dictionary] = []
## 已持有遗物栏位列表（上限 9 槽）：[{data: RelicData, stacks: int}]。
var relics: Array[Dictionary] = []
## 当前激活的构筑羁绊字典。
var active_synergies: Dictionary = {}
## 本局各输出源累计实际造成伤害字典：{source_id(StringName): float}。
var damage_by_source: Dictionary = {}
## 最近受到的伤害流水记录（最多保留 5 条，用于阵亡界面致死复盘）：[{elapsed_sec, source_id, amount, remaining_hp}]。
var recent_damage_log: Array[Dictionary] = []
const MAX_RECENT_DAMAGE_LOG: int = 5
## 本局核心遥测统计字典。
var telemetry: Dictionary = {
	"graze_count": 0,
	"ult_cast_count": 0,
	"dash_count": 0,
}

## 累加某输出源造成的实际伤害（自动归并常见武器派生子 ID 到主武器条目）。
func record_damage(source_id: StringName, amount: float) -> void:
	if amount <= 0.0:
		return
	var key: StringName = normalize_damage_source(source_id)
	damage_by_source[key] = float(damage_by_source.get(key, 0.0)) + amount

## 清空本局输出伤害统计与受击复盘记录（重开对局时调用）。
func reset_damage_stats() -> void:
	damage_by_source.clear()
	recent_damage_log.clear()

## 记录玩家受到的一次伤害，供阵亡结算展示“致死元凶”与最近几击复盘。
func record_player_hit(source_id: StringName, amount: float, remaining_hp: float) -> void:
	if amount <= 0.0:
		return
	recent_damage_log.append({
		"elapsed_sec": elapsed_sec,
		"source_id": source_id if source_id != &"" else &"unknown",
		"amount": amount,
		"remaining_hp": maxf(remaining_hp, 0.0),
	})
	while recent_damage_log.size() > MAX_RECENT_DAMAGE_LOG:
		recent_damage_log.pop_front()

## 返回最后一次致命/最近一次受击记录（无记录时返回空字典）。
func get_fatal_hit() -> Dictionary:
	if recent_damage_log.is_empty():
		return {}
	return recent_damage_log[recent_damage_log.size() - 1]

## 返回本局全源累计实际造成伤害总和。
func get_total_damage() -> float:
	var total: float = 0.0
	for val: Variant in damage_by_source.values():
		total += maxf(float(val), 0.0)
	return total

## 返回按实际伤害从高到低排序的前 limit 名输出源列表：[{source_id, damage, share}]。
func get_top_damage_sources(limit: int = 4) -> Array[Dictionary]:
	var total: float = get_total_damage()
	var rows: Array[Dictionary] = []
	for k: Variant in damage_by_source.keys():
		var dmg: float = maxf(float(damage_by_source[k]), 0.0)
		if dmg <= 0.0:
			continue
		var sid: StringName = k as StringName if k is StringName else StringName(String(k))
		rows.append({
			"source_id": sid,
			"damage": dmg,
			"share": dmg / maxf(total, 1.0),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("damage", 0.0)) > float(b.get("damage", 0.0))
	)
	if limit > 0 and rows.size() > limit:
		rows.resize(limit)
	return rows

## 将武器派生子 ID（如 W01_sword_wave / W01_EVO_wave）归并到对应主武器，保留独立武器/奥义/机关条目。
static func normalize_damage_source(raw_id: StringName) -> StringName:
	var s: String = String(raw_id)
	if s.is_empty():
		return &"unknown"
	if s.begins_with("W01_EVO"):
		return &"W01_EVO"
	if s.begins_with("W01_"):
		return &"W01"
	if s.begins_with("W02_"):
		return &"W02"
	if s.begins_with("W03_EVO"):
		return &"W03_EVO"
	if s.begins_with("W03_"):
		return &"W03"
	if s.begins_with("W04_"):
		return &"W04"
	if s.begins_with("W05_EVO"):
		return &"W05_EVO"
	if s.begins_with("W05_"):
		return &"W05"
	return raw_id

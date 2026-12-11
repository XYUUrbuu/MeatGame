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
## 当前觉醒奥义能量（满值 100.0）。
var ult_energy: float = 0.0
## 已装备武器栏位列表：[{data: WeaponData, level: int, evolved: bool}]。
var weapons: Array[Dictionary] = []
## 已持有遗物栏位列表（上限 9 槽）：[{data: RelicData, stacks: int}]。
var relics: Array[Dictionary] = []
## 当前激活的构筑羁绊字典。
var active_synergies: Dictionary = {}
## 本局核心遥测统计字典。
var telemetry: Dictionary = {
	"graze_count": 0,
	"ult_cast_count": 0,
	"dash_count": 0,
}

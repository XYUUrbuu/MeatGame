class_name BossData
extends EnemyData
## 关底 Boss 静态配置数据（继承 EnemyData，严格对齐 GDD v2.1 附录 A.2）。

## 进入二阶段的生命值比例阈值。
@export var phase_two_hp_ratio: float = 0.55
## 进入狂暴状态的生命值比例阈值。
@export var enrage_hp_ratio: float = 0.20
## Boss 战专属 BGM 音频流。
@export var bgm_stream: AudioStream = null
## 二阶段规则变更（Rule Shift）标识列表。
@export var rule_shift_ids: Array[StringName] = []

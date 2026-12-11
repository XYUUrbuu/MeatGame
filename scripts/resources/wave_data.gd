class_name WaveData
extends Resource
## 刷怪波次配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 波次开始时间戳（秒）。
@export var start_sec: float = 0.0
## 波次结束时间戳（秒）。
@export var end_sec: float = 0.0
## 每秒刷怪预算。
@export var budget_per_sec: float = 0.0
## 敌人抽取权重映射（{ EnemyData: float }）。
@export var enemy_weights: Dictionary = {}

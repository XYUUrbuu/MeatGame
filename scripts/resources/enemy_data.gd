class_name EnemyData
extends Resource
## 敌人静态配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 敌人唯一标识。
@export var id: StringName = &""
## 是否为精英敌人。
@export var is_elite: bool = false
## 基础最大生命值。
@export var max_hp: float = 0.0
## 基础移动速度（px/s）。
@export var move_speed: float = 0.0
## 接触伤害值。
@export var contact_damage: float = 0.0
## 击杀掉落经验值。
@export var exp_value: int = 0
## 刷怪导演生成权重消耗预算。
@export var spawn_cost: float = 0.0
## 敌人预制场景。
@export var scene: PackedScene = null

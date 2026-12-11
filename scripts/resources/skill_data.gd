class_name SkillData
extends Resource
## 主动战术技能静态配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 主动技能唯一标识（例如 &"S01"）。
@export var id: StringName = &""
## 技能冷却时间（秒）。
@export var cooldown: float = 0.0
## 技能持续时间（秒）。
@export var duration: float = 0.0
## 技能运行时效果脚本。
@export var effect_script: Script = null

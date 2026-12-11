class_name CharacterData
extends Resource
## 可操作角色静态配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 角色唯一标识（例如 &"lin_jiaban"）。
@export var id: StringName = &""
## 角色显示名称的本地化 Key。
@export var display_name_key: String = ""
## 基础最大生命值。
@export var max_hp: float = 110.0
## 基础移动速度（px/s）。
@export var move_speed: float = 220.0
## 基础暴击率（0.10 = 10%）。
@export var base_crit_chance: float = 0.10
## 基础冲刺充能次数。
@export var dash_charges: int = 1
## 基础冲刺冷却时间（秒）。
@export var dash_cooldown: float = 2.2
## 初始专属武器配置。
@export var starting_weapon: WeaponData = null
## 初始专属主动技能配置。
@export var starting_skill: SkillData = null
## 角色精灵表贴图。
@export var sprite_sheet: Texture2D = null
## 觉醒奥义 Cut-in 横幅贴图。
@export var cutin_texture: Texture2D = null

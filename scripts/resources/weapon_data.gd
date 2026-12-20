class_name WeaponData
extends Resource
## 武器静态配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 武器唯一标识（例如 &"W01"）。
@export var id: StringName = &""
## 发射原型：0=MELEE, 1=PROJECTILE, 2=AURA, 3=SUMMON, 4=STRIKE。
@export var archetype: int = 0
## 基础伤害值。
@export var base_damage: float = 0.0
## 基础冷却时间（秒）。
@export var base_cooldown: float = 0.0
## 攻击范围或射程（px）。
@export var range_px: float = 0.0
## 最大等级。
@export var max_level: int = 5
## 构筑羁绊标签列表。
@export var tags: Array[StringName] = []
## 触发超进化所需的钥匙遗物 ID。
@export var evolution_key_relic_id: StringName = &""
## 可选兼容替代钥匙遗物 ID 列表（避免多把武器强绑定同一把钥匙遗物）。
@export var evolution_alt_relic_ids: Array[StringName] = []
## 超进化后的目标武器配置。
@export var evolved_weapon_data: WeaponData = null

@export_group("UI Display")
## UI 展示中文名称。
@export var display_name: String = ""
## 支持 BBCode 的效果描述文本（如 [color=#4dff88] / [color=#ff5c5c]）。
@export_multiline var description_bbcode: String = ""
## 卡片底部“质变效果”区预告说明。
@export var evolution_preview: String = ""
## HUD 与图标栏展示用的方形图标。
@export var icon: Texture2D = null
## 可选宽幅梗图插画槽位（留空时自动尝试 res://assets/art/cards/<id>.png 或占位图）。
@export var card_art: Texture2D = null

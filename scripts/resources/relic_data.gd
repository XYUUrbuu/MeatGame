class_name RelicData
extends Resource
## 遗物静态配置数据（严格对齐 GDD v2.1 附录 A.2）。

## 遗物唯一标识（例如 &"R09"）。
@export var id: StringName = &""
## 稀有度：0=COMMON, 1=RARE, 2=EPIC, 3=LEGENDARY。
@export var rarity: int = 0
## 最大叠加层数（1=不可叠，3=最多叠 3 层）。
@export var max_stacks: int = 1
## 单遗物内部触发冷却时间 ICD（秒）。
@export var internal_cooldown: float = 0.10
## 构筑羁绊标签列表。
@export var tags: Array[StringName] = []
## 遗物运行时效果脚本。
@export var effect_script: Script = null
## 热梗出圈/爆火年份（例如 2021、2024、2025；0 表示未标定年份）。
@export var meme_year: int = 0
## 热梗所属年份分池 ID（&"era_classic" / &"era_2022_2023" / &"era_2024" / &"era_2025_2026"，空值表示全池通用）。
@export var meme_era: StringName = &""
## 是否为全地图通用技能/遗物（true 时忽略地图年份池限制，三张地图均可抽到；如自生成图与影分身/应急食品）。
@export var universal_stage_pool: bool = false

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

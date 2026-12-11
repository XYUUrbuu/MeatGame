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

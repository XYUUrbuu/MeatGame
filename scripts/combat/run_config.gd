class_name RunConfig
extends RefCounted
## 单局角色、关卡地图与节奏模式配置中心（支持 3 名可选角色、2 张主题地图与 3 分钟极速 / 10 分钟标准局）。

enum StageMode {
	QUICK_3M = 0,
	STANDARD_10M = 1,
}

enum CharacterId {
	LIN_JIABAN = 0,
	JUAN_AQIANG = 1,
	CYBER_MONK = 2,
}

enum StageId {
	STAGE1_CYBER_OFFICE = 0,
	STAGE2_SERVER_ROOM = 1,
}

const CHAR_KEY_LIN: String = "lin_jiaban"
const CHAR_KEY_JUAN: String = "juan_aqiang"
const CHAR_KEY_MONK: String = "cyber_monk"

const STAGE_KEY_OFFICE: String = "stage1_cyber_office"
const STAGE_KEY_SERVER: String = "stage2_server_room"

## 当前选中的关卡节奏模式（默认 3 分钟极速试玩）。
static var selected_mode: StageMode = StageMode.QUICK_3M
## 当前选中的出战角色（默认林加班，兼容全部阶段一既有测试）。
static var selected_character: CharacterId = CharacterId.LIN_JIABAN
## 当前选中的出战关卡（默认第一关赛博加班写字楼，兼容全部阶段一既有测试）。
static var selected_stage: StageId = StageId.STAGE1_CYBER_OFFICE

## 返回当前模式下 Boss 降临的目标时间（秒）。
static func get_boss_spawn_sec() -> float:
	return 180.0 if selected_mode == StageMode.QUICK_3M else 600.0

## 返回当前模式的中文展示名称。
static func get_mode_label() -> String:
	if selected_mode == StageMode.QUICK_3M:
		return "极速试玩 (03:00 降临Boss)"
	return "标准完整 (10:00 降临Boss)"

## 在极速试玩与标准完整局之间切换，并返回切换后的模式。
static func toggle_mode() -> StageMode:
	selected_mode = StageMode.STANDARD_10M if selected_mode == StageMode.QUICK_3M else StageMode.QUICK_3M
	return selected_mode

static func get_character_key(char_id: CharacterId) -> String:
	match char_id:
		CharacterId.JUAN_AQIANG:
			return CHAR_KEY_JUAN
		CharacterId.CYBER_MONK:
			return CHAR_KEY_MONK
		_:
			return CHAR_KEY_LIN

static func get_stage_key(stage_id: StageId) -> String:
	match stage_id:
		StageId.STAGE2_SERVER_ROOM:
			return STAGE_KEY_SERVER
		_:
			return STAGE_KEY_OFFICE

## 返回指定角色的完整配置快照（名称、称号、简介、解锁费用、初始武器与被动属性修正）。
static func get_character_config(char_id: CharacterId) -> Dictionary:
	match char_id:
		CharacterId.JUAN_AQIANG:
			return {
				"id": CharacterId.JUAN_AQIANG,
				"key": CHAR_KEY_JUAN,
				"name": "卷王阿强",
				"title": "弹幕狂魔",
				"summary": "高机动擦弹弹幕流：初始 W02 冲锋枪 (Lv.2)，额外弹道 +1、暴击率 +10%、移速 +12%，基础 HP 85。",
				"unlock_cost": 80,
				"accent": Color(1.0, 0.28, 0.44, 1.0),
				"base_hp": 85.0,
				"base_speed": 280.0,
				"move_speed_ratio": 0.12,
				"crit_chance_flat": 0.10,
				"pickup_radius_ratio": 0.0,
				"bonus_projectile_count": 1,
				"projectile_size_ratio": 0.0,
				"range_ratio": 0.0,
				"starting_weapons": [
					{"id": &"W02", "level": 2},
				],
			}
		CharacterId.CYBER_MONK:
			return {
				"id": CharacterId.CYBER_MONK,
				"key": CHAR_KEY_MONK,
				"name": "赛博禅师",
				"title": "功德坦辅",
				"summary": "高坦度功德清屏流：初始 W03 物理超度木鱼 (Lv.2)，最大 HP +35、拾取半径 +35%、投射物与范围 +20%。",
				"unlock_cost": 120,
				"accent": Color(0.28, 0.96, 0.82, 1.0),
				"base_hp": 135.0,
				"base_speed": 280.0,
				"move_speed_ratio": 0.0,
				"crit_chance_flat": 0.0,
				"pickup_radius_ratio": 0.35,
				"bonus_projectile_count": 0,
				"projectile_size_ratio": 0.20,
				"range_ratio": 0.20,
				"starting_weapons": [
					{"id": &"W03", "level": 2},
				],
			}
		_:
			return {
				"id": CharacterId.LIN_JIABAN,
				"key": CHAR_KEY_LIN,
				"name": "林加班",
				"title": "社畜剑客",
				"summary": "均衡万金油：默认解锁，初始 W01 折叠太刀 + W02 键帽冲锋枪，基础 HP 100 / 移速 280。",
				"unlock_cost": 0,
				"accent": Color(0.32, 0.88, 1.0, 1.0),
				"base_hp": 100.0,
				"base_speed": 280.0,
				"move_speed_ratio": 0.0,
				"crit_chance_flat": 0.0,
				"pickup_radius_ratio": 0.0,
				"bonus_projectile_count": 0,
				"projectile_size_ratio": 0.0,
				"range_ratio": 0.0,
				"starting_weapons": [
					{"id": &"W01", "level": 1},
					{"id": &"W02", "level": 1},
				],
			}

static func get_all_character_configs() -> Array[Dictionary]:
	return [
		get_character_config(CharacterId.LIN_JIABAN),
		get_character_config(CharacterId.JUAN_AQIANG),
		get_character_config(CharacterId.CYBER_MONK),
	]

## 返回指定关卡的完整配置快照（名称、主题描述、Boss 名称与解锁条件）。
static func get_stage_config(stage_id: StageId) -> Dictionary:
	match stage_id:
		StageId.STAGE2_SERVER_ROOM:
			return {
				"id": StageId.STAGE2_SERVER_ROOM,
				"key": STAGE_KEY_SERVER,
				"name": "第二关 · 霓虹服务器机房",
				"theme": "深靛蓝电路板矩阵 · 周期过热喷口（灼烧敌人 / 主角冲刺穿过移速 +25%）",
				"boss_name": "AI 降本增效核心",
				"boss_id": &"boss_ai_core",
				"unlock_cost": 150,
				"unlock_hint": "通关第一关自动解锁，或花费 150 金币提前解锁",
				"accent": Color(0.24, 0.92, 1.0, 1.0),
			}
		_:
			return {
				"id": StageId.STAGE1_CYBER_OFFICE,
				"key": STAGE_KEY_OFFICE,
				"name": "第一关 · 赛博加班写字楼",
				"theme": "暗紫菱形赛博地砖 · 贩卖机能量补给 · 赶工怪潮与终极甲方",
				"boss_name": "终极甲方 · DDL 裁决机",
				"boss_id": &"boss_ddl",
				"unlock_cost": 0,
				"unlock_hint": "默认开放",
				"accent": Color(0.76, 0.44, 1.0, 1.0),
			}

static func get_all_stage_configs() -> Array[Dictionary]:
	return [
		get_stage_config(StageId.STAGE1_CYBER_OFFICE),
		get_stage_config(StageId.STAGE2_SERVER_ROOM),
	]

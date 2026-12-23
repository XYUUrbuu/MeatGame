class_name RunConfig
extends RefCounted
## 单局角色、关卡地图、加班热度词缀与节奏模式配置中心（支持 4 名可选角色、3 张高帧率主题地图、5 条 Heat 词缀、极速/标准/纯粹武器流/Boss Rush 四大模式）。

enum StageMode {
	QUICK_3M = 0,
	STANDARD_10M = 1,
	BOSS_RUSH = 2,
	WEAPON_PURE = 3,
}

## 对局时长选项（作用于普通模式与纯粹武器模式；BOSS 模式为三王车轮战不限时）。
enum RunDuration {
	MIN_3 = 0,
	MIN_10 = 1,
}

## 玩法规则大类（普通模式 / 纯粹武器模式 / BOSS 模式）。
enum GameplayMode {
	NORMAL = 0,
	WEAPON_PURE = 1,
	BOSS_RUSH = 2,
}

const BOSS_RUSH_TOTAL_ROUNDS: int = 3
const BOSS_RUSH_START_DRAFTS: int = 5
const BOSS_RUSH_START_WEAPON_LEVEL: int = 3
const BOSS_RUSH_START_GOLD: int = 120
const BOSS_RUSH_INTERMISSION_GOLD: int = 80
const BOSS_RUSH_PAR_TIME_SEC: float = 90.0
const BOSS_RUSH_SPEED_KILL_BONUS_GOLD: int = 45
const BOSS_RUSH_CLEAR_BONUS_GOLD: int = 180

enum CharacterId {
	LIN_JIABAN = 0,
	JUAN_AQIANG = 1,
	CYBER_MONK = 2,
	JU_FUFU = 3,
}

enum StageId {
	STAGE1_CYBER_OFFICE = 0,
	STAGE2_SERVER_ROOM = 1,
	STAGE3_NAILONG_ARENA = 2,
	STAGE3_NEW_YEAR_CITY = 3,
}

const CHAR_KEY_LIN: String = "lin_jiaban"
const CHAR_KEY_JUAN: String = "juan_aqiang"
const CHAR_KEY_MONK: String = "cyber_monk"
const CHAR_KEY_JUFUFU: String = "ju_fufu"

const STAGE_KEY_OFFICE: String = "stage1_cyber_office"
const STAGE_KEY_SERVER: String = "stage2_server_room"
const STAGE_KEY_NAILONG: String = "stage3_nailong_arena"
const STAGE_KEY_NEW_YEAR: String = "stage3_new_year_city"

const HEAT_GOLD_BONUS_PER_LEVEL: float = 0.25

const HEAT_AFFIX_CATALOG: Array[Dictionary] = [
	{
		"id": "swarm_overload",
		"name": "满员返工",
		"short_label": "满员返工",
		"desc": "刷怪速率 +40%，同屏敌人上限 +35（结算金币 +25%）",
		"accent": Color(1.0, 0.36, 0.56, 1.0),
	},
	{
		"id": "overclock_speed",
		"name": "连轴冲刺",
		"short_label": "连轴冲刺",
		"desc": "敌方移速 +20%，精英与普通弹速 +15%（结算金币 +25%）",
		"accent": Color(0.24, 0.92, 1.0, 1.0),
	},
	{
		"id": "double_supervisor",
		"name": "双倍监工",
		"short_label": "双倍监工",
		"desc": "每次精英节点同时刷出 2 只 KPI 监工（结算金币 +25%）",
		"accent": Color(1.0, 0.72, 0.22, 1.0),
	},
	{
		"id": "high_kpi",
		"name": "高压 KPI",
		"short_label": "高压KPI",
		"desc": "敌方生命 +35%，敌方伤害 +25%（结算金币 +25%）",
		"accent": Color(0.86, 0.34, 1.0, 1.0),
	},
	{
		"id": "boss_frenzy",
		"name": "终局狂暴",
		"short_label": "终局狂暴",
		"desc": "Boss 生命 +45%，Boss 技能冷却 -20%（结算金币 +25%）",
		"accent": Color(1.0, 0.22, 0.34, 1.0),
	},
]

## 当前选中的关卡节奏模式（默认 3 分钟极速试玩）。
static var selected_mode: StageMode = StageMode.QUICK_3M
## 当前选中的对局时长（3 分钟 / 10 分钟，与普通模式及纯粹武器模式组合生效）。
static var selected_duration: RunDuration = RunDuration.MIN_3
## 当前选中的出战角色（默认林加班，兼容全部阶段一既有测试）。
static var selected_character: CharacterId = CharacterId.LIN_JIABAN
## 当前选中的出战关卡（默认第一关赛博加班写字楼，兼容全部阶段一既有测试）。
static var selected_stage: StageId = StageId.STAGE1_CYBER_OFFICE
## 当前勾选的加班热度词缀 ID 列表（默认空数组，确保既有测试热度为 0）。
static var selected_heat_affixes: Array[String] = []
## 当前装备的 Gemini AI 锻造单局契约（默认空字典，确保既有测试零影响）。
static var active_gemini_contract: Dictionary = {}

## 返回当前模式下 Boss 降临的目标时间（秒）。
static func get_boss_spawn_sec() -> float:
	if selected_mode == StageMode.BOSS_RUSH:
		return 180.0
	if selected_mode == StageMode.STANDARD_10M:
		return 600.0
	if selected_mode == StageMode.QUICK_3M:
		return 180.0
	return 600.0 if selected_duration == RunDuration.MIN_10 else 180.0

## 查询当前是否为 10 分钟标准时长局（支持普通 10 分钟与纯粹武器 10 分钟）。
static func is_10m_duration() -> bool:
	if selected_mode == StageMode.STANDARD_10M:
		return true
	if selected_mode == StageMode.QUICK_3M:
		return false
	return selected_duration == RunDuration.MIN_10

## 查询当前是否处于《年终述职 · Boss Rush（三王车轮战）》模式。
static func is_boss_rush_mode() -> bool:
	return selected_mode == StageMode.BOSS_RUSH

## 查询当前是否处于《纯粹武器流》模式（技能极少、武器与被动为主，R21 多重弹道高概率出现）。
static func is_weapon_pure_mode() -> bool:
	return selected_mode == StageMode.WEAPON_PURE

## 返回当前选中的玩法大类（普通模式 / 纯粹武器模式 / BOSS 模式）。
static func get_gameplay_mode() -> GameplayMode:
	if selected_mode == StageMode.BOSS_RUSH:
		return GameplayMode.BOSS_RUSH
	if selected_mode == StageMode.WEAPON_PURE:
		return GameplayMode.WEAPON_PURE
	return GameplayMode.NORMAL

## 显式设置对局时长（3 分钟 / 10 分钟），并同步普通模式下的 StageMode 枚举。
static func set_duration(dur: RunDuration) -> void:
	selected_duration = dur
	if selected_mode == StageMode.QUICK_3M or selected_mode == StageMode.STANDARD_10M:
		selected_mode = StageMode.STANDARD_10M if dur == RunDuration.MIN_10 else StageMode.QUICK_3M

## 显式设置玩法模式（普通 / 纯粹武器 / BOSS 模式），保留当前所选时长。
static func set_gameplay_mode(gmode: GameplayMode) -> void:
	match gmode:
		GameplayMode.WEAPON_PURE:
			selected_mode = StageMode.WEAPON_PURE
		GameplayMode.BOSS_RUSH:
			selected_mode = StageMode.BOSS_RUSH
		_:
			selected_mode = StageMode.STANDARD_10M if selected_duration == RunDuration.MIN_10 else StageMode.QUICK_3M

## 将已下线的雨林图旧枚举值自动归一化到第一关，确保零卡顿与存档兼容。
static func sanitize_selected_stage() -> StageId:
	if selected_stage == StageId.STAGE3_NAILONG_ARENA:
		selected_stage = StageId.STAGE1_CYBER_OFFICE
	return selected_stage

## 显式设置当前对局节奏模式（同时同步 selected_duration）。
static func set_mode(mode: StageMode) -> void:
	selected_mode = mode
	if mode == StageMode.STANDARD_10M:
		selected_duration = RunDuration.MIN_10
	elif mode == StageMode.QUICK_3M:
		selected_duration = RunDuration.MIN_3

## 返回 Boss Rush 指定轮次（1..3）的考核词缀、不重复三图主场与单轮 45–80s 目标强化数值配置。
static func get_boss_rush_round_spec(round_idx: int) -> Dictionary:
	match round_idx:
		2:
			return {
				"round": 2,
				"stage_id": StageId.STAGE2_SERVER_ROOM,
				"audit_name": "二审 · 算力超频",
				"audit_desc": "切入服务器机房 · Boss 血量 1.55× / 技能冷却 -20% · P2 召唤高雅企鹅视察官",
				"hp_mult": 1.55,
				"cd_mult": 0.80,
				"proj_speed_mult": 1.15,
				"move_speed_mult": 1.12,
				"dmg_mult": 1.22,
				"escort_hp_mult": 1.55,
			}
		3:
			return {
				"round": 3,
				"stage_id": StageId.STAGE3_NEW_YEAR_CITY,
				"audit_name": "终审 · 岁末年兽",
				"audit_desc": "切入赛博春节不夜城 · Boss 血量 1.85× / 技能冷却 -28% · P2 召唤双精英监考官",
				"hp_mult": 1.85,
				"cd_mult": 0.72,
				"proj_speed_mult": 1.22,
				"move_speed_mult": 1.18,
				"dmg_mult": 1.30,
				"escort_hp_mult": 1.85,
			}
		_:
			return {
				"round": 1,
				"stage_id": StageId.STAGE1_CYBER_OFFICE,
				"audit_name": "一审 · 奶龙总考",
				"audit_desc": "赛博写字楼主场 · Boss 血量 1.25× / 技能冷却 -12% · P2 召唤 KPI 监工护卫",
				"hp_mult": 1.25,
				"cd_mult": 0.88,
				"proj_speed_mult": 1.08,
				"move_speed_mult": 1.06,
				"dmg_mult": 1.12,
				"escort_hp_mult": 1.25,
			}

## 根据 Boss Rush 总用时、受击次数与 90s 内速杀轮数评定年终述职绩效等级与年终奖金币。
static func evaluate_boss_rush_grade(total_sec: float, hits_taken: int, speed_kills: int) -> Dictionary:
	if speed_kills >= BOSS_RUSH_TOTAL_ROUNDS and hits_taken <= 2 and total_sec <= 180.0:
		return {
			"grade": "SSS",
			"bonus_gold": 260,
			"title": "👑 年终特优 SSS · 卷爆三王！",
			"color": "#ffd859",
		}
	if speed_kills >= 2 and total_sec <= 240.0:
		return {
			"grade": "S",
			"bonus_gold": BOSS_RUSH_CLEAR_BONUS_GOLD,
			"title": "👑 年终述职 S 级通过 · 三王全破！",
			"color": "#4dff88",
		}
	if speed_kills >= 1 or total_sec <= 300.0:
		return {
			"grade": "A",
			"bonus_gold": 120,
			"title": "🏆 年终述职 A 级达标 · 三王全破！",
			"color": "#52f0ff",
		}
	return {
		"grade": "B",
		"bonus_gold": 80,
		"title": "💼 年终述职 B 级险胜 · 三王全破！",
		"color": "#d28cff",
	}

## 返回当前模式的中文展示名称。
static func get_mode_label() -> String:
	if selected_mode == StageMode.BOSS_RUSH:
		return "BOSS 模式 · 年终述职 Boss Rush（三王车轮战）"
	var dur_str: String = "10:00" if is_10m_duration() else "03:00"
	if selected_mode == StageMode.WEAPON_PURE:
		return "纯粹武器模式 (%s 武器+被动)" % dur_str
	if is_10m_duration():
		return "普通模式 (10:00 标准完整)"
	return "普通模式 (03:00 极速试玩)"

## 返回紧凑时长文字（3 分钟 / 10 分钟）。
static func get_duration_short_label() -> String:
	return "10 分钟" if is_10m_duration() else "3 分钟"

## 返回紧凑玩法模式名称（普通模式 / 纯粹武器模式 / BOSS 模式）。
static func get_gameplay_mode_short_label() -> String:
	match get_gameplay_mode():
		GameplayMode.WEAPON_PURE:
			return "纯粹武器模式"
		GameplayMode.BOSS_RUSH:
			return "BOSS 模式"
		_:
			return "普通模式"

## 在极速试玩与标准完整局之间切换，并返回切换后的模式。
static func toggle_mode() -> StageMode:
	if selected_mode == StageMode.QUICK_3M:
		set_mode(StageMode.STANDARD_10M)
	else:
		set_mode(StageMode.QUICK_3M)
	return selected_mode

static func get_character_key(char_id: CharacterId) -> String:
	match char_id:
		CharacterId.JUAN_AQIANG:
			return CHAR_KEY_JUAN
		CharacterId.CYBER_MONK:
			return CHAR_KEY_MONK
		CharacterId.JU_FUFU:
			return CHAR_KEY_JUFUFU
		_:
			return CHAR_KEY_LIN

static func get_stage_key(stage_id: StageId) -> String:
	match stage_id:
		StageId.STAGE2_SERVER_ROOM:
			return STAGE_KEY_SERVER
		StageId.STAGE3_NAILONG_ARENA:
			return STAGE_KEY_NAILONG
		StageId.STAGE3_NEW_YEAR_CITY:
			return STAGE_KEY_NEW_YEAR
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
		CharacterId.JU_FUFU:
			return {
				"id": CharacterId.JU_FUFU,
				"key": CHAR_KEY_JUFUFU,
				"name": "橘福福",
				"title": "虎破拳师",
				"summary": "萌虎高爆发流：初始 W01 折叠太刀 + W03 物理超度木鱼 + Lv.1《一切献给虎破王》，基础 HP 115、移速 +8%、暴击率 +8%。",
				"unlock_cost": 100,
				"accent": Color(1.0, 0.78, 0.18, 1.0),
				"base_hp": 115.0,
				"base_speed": 280.0,
				"move_speed_ratio": 0.08,
				"crit_chance_flat": 0.08,
				"pickup_radius_ratio": 0.10,
				"bonus_projectile_count": 0,
				"projectile_size_ratio": 0.10,
				"range_ratio": 0.0,
				"starting_weapons": [
					{"id": &"W01", "level": 1},
					{"id": &"W03", "level": 1},
				],
				"starting_relics": [
					&"S04_HUPOWANG",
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
		get_character_config(CharacterId.JU_FUFU),
	]

## 返回指定关卡的完整配置快照（名称、主题描述、Boss 名称与解锁条件）。
static func get_stage_config(stage_id: StageId) -> Dictionary:
	match stage_id:
		StageId.STAGE2_SERVER_ROOM:
			return {
				"id": StageId.STAGE2_SERVER_ROOM,
				"key": STAGE_KEY_SERVER,
				"name": "第二关 · 霓虹服务器机房",
				"theme": "深靛蓝电路板矩阵 · 量子超频散热塔(攻速+链雷) + 光纤传送门 + 过热喷口 · AI 核心决战",
				"boss_name": "AI 降本增效核心",
				"boss_id": &"boss_ai_core",
				"unlock_cost": 150,
				"unlock_hint": "通关第一关自动解锁，或花费 150 金币提前解锁",
				"accent": Color(0.24, 0.92, 1.0, 1.0),
			}
		StageId.STAGE3_NEW_YEAR_CITY:
			return {
				"id": StageId.STAGE3_NEW_YEAR_CITY,
				"key": STAGE_KEY_NEW_YEAR,
				"name": "第三关 · 赛博春节不夜城",
				"theme": "6 大高清立绘新春锚点（烟花炮楼/摇钱树/九宫格火锅/醒狮鼓/赛博舞龙柱/孔明灯许愿坛）+ 彩灯连线 + 鞭炮红包突发",
				"boss_name": "年兽机甲 · 岁末裁决者",
				"boss_id": &"boss_nian",
				"unlock_cost": 0,
				"unlock_hint": "新春特供 · 默认开放",
				"accent": Color(1.0, 0.30, 0.24, 1.0),
			}
		_:
			return {
				"id": StageId.STAGE1_CYBER_OFFICE,
				"key": STAGE_KEY_OFFICE,
				"name": "第一关 · 赛博加班写字楼",
				"theme": "暗紫菱形赛博地砖 · 996 打卡考勤连签锚点 + 过载咖啡机爆破 + 弹跳踏板 · 暴走奶龙决战",
				"boss_name": "暴走奶龙 · 摸鱼大帝",
				"boss_id": &"boss_nailong",
				"unlock_cost": 0,
				"unlock_hint": "默认开放",
				"accent": Color(0.76, 0.44, 1.0, 1.0),
			}

static func get_all_stage_configs() -> Array[Dictionary]:
	return [
		get_stage_config(StageId.STAGE1_CYBER_OFFICE),
		get_stage_config(StageId.STAGE2_SERVER_ROOM),
		get_stage_config(StageId.STAGE3_NEW_YEAR_CITY),
	]

## 切换指定加班热度词缀开关，返回切换后的激活状态。
static func toggle_heat_affix(id: String) -> bool:
	var valid: bool = false
	for item: Dictionary in HEAT_AFFIX_CATALOG:
		if String(item.get("id", "")) == id:
			valid = true
			break
	if not valid:
		return false
	var idx: int = selected_heat_affixes.find(id)
	if idx >= 0:
		selected_heat_affixes.remove_at(idx)
		return false
	selected_heat_affixes.append(id)
	return true

## 查询指定加班热度词缀当前是否处于激活状态。
static func has_heat_affix(id: String) -> bool:
	return selected_heat_affixes.has(id)

## 清空全部已选加班热度词缀（测试清理与一键重置共用）。
static func clear_heat_affixes() -> void:
	selected_heat_affixes.clear()

## 返回当前勾选的热度等级（0..5）。
static func get_heat_level() -> int:
	return selected_heat_affixes.size()

## 返回当前加班热度赋予的结算金币倍率（每条 +25%）。
static func get_heat_gold_multiplier() -> float:
	return 1.0 + HEAT_GOLD_BONUS_PER_LEVEL * float(get_heat_level())

## 汇总当前勾选热度词缀对应的全部数值修正系数。
static func get_heat_modifiers() -> Dictionary:
	var swarm_on: bool = has_heat_affix("swarm_overload")
	var speed_on: bool = has_heat_affix("overclock_speed")
	var double_sup: bool = has_heat_affix("double_supervisor")
	var high_kpi: bool = has_heat_affix("high_kpi")
	var boss_frenzy: bool = has_heat_affix("boss_frenzy")
	return {
		"heat_level": get_heat_level(),
		"spawn_rate_mult": 1.40 if swarm_on else 1.0,
		"max_live_bonus": 35 if swarm_on else 0,
		"enemy_speed_mult": 1.20 if speed_on else 1.0,
		"projectile_speed_mult": 1.15 if speed_on else 1.0,
		"double_elites": double_sup,
		"enemy_hp_mult": 1.35 if high_kpi else 1.0,
		"enemy_damage_mult": 1.25 if high_kpi else 1.0,
		"boss_hp_mult": 1.45 if boss_frenzy else 1.0,
		"boss_cooldown_mult": 0.80 if boss_frenzy else 1.0,
		"gold_mult": get_heat_gold_multiplier(),
	}

## 装备由 Gemini 契约工坊锻造的单局契约。
static func set_gemini_contract(contract: Dictionary) -> void:
	active_gemini_contract = contract.duplicate(true)

## 卸下当前 Gemini 单局契约。
static func clear_gemini_contract() -> void:
	active_gemini_contract = {}

## 查询当前是否装备了 Gemini 单局契约。
static func has_gemini_contract() -> bool:
	return not active_gemini_contract.is_empty() and not String(active_gemini_contract.get("contract_name", "")).is_empty()

## 返回当前契约的紧凑数值摘要（用于出击界面与结算展示）。
static func format_contract_modifiers(contract: Dictionary) -> String:
	if contract.is_empty():
		return ""
	var parts: Array[String] = []
	var dmg_pct: int = int(roundf((float(contract.get("damage_mult", 1.0)) - 1.0) * 100.0))
	if dmg_pct != 0:
		parts.append("伤害 %s%d%%" % ["+" if dmg_pct > 0 else "", dmg_pct])
	var cd_pct: int = int(roundf((1.0 - float(contract.get("cooldown_mult", 1.0))) * 100.0))
	if cd_pct != 0:
		parts.append("攻速 %s%d%%" % ["+" if cd_pct > 0 else "", cd_pct])
	var spd_pct: int = int(roundf((float(contract.get("move_speed_mult", 1.0)) - 1.0) * 100.0))
	if spd_pct != 0:
		parts.append("移速 %s%d%%" % ["+" if spd_pct > 0 else "", spd_pct])
	var hp_d: int = int(roundf(float(contract.get("max_hp_delta", 0.0))))
	if hp_d != 0:
		parts.append("生命 %s%d" % ["+" if hp_d > 0 else "", hp_d])
	var crit_pct: int = int(roundf(float(contract.get("crit_bonus", 0.0)) * 100.0))
	if crit_pct != 0:
		parts.append("暴击 %s%d%%" % ["+" if crit_pct > 0 else "", crit_pct])
	var pick_d: int = int(roundf(float(contract.get("pickup_radius_bonus", 0.0))))
	if pick_d != 0:
		parts.append("拾取 %s%dpx" % ["+" if pick_d > 0 else "", pick_d])
	var gold_pct: int = int(roundf((float(contract.get("gold_mult", 1.0)) - 1.0) * 100.0))
	if gold_pct != 0:
		parts.append("金币 %s%d%%" % ["+" if gold_pct > 0 else "", gold_pct])
	return " · ".join(parts) if not parts.is_empty() else "均衡契约"

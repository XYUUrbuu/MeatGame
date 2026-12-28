class_name RunConfig
extends RefCounted
## 单局角色、关卡地图、加班热度词缀与节奏模式配置中心（支持 4 名可选角色、3 张高帧率主题地图、5 条 Heat 词缀、普通模式与纯粹武器模式）。

enum StageMode {
	QUICK_3M = 0,
	STANDARD_10M = 1,
	WEAPON_PURE = 3,
}

## 对局时长选项（3 分钟极速 / 10 分钟标准，作用于普通模式与纯粹武器模式）。
enum RunDuration {
	MIN_3 = 0,
	MIN_10 = 1,
}

## 玩法规则大类（普通模式 / 纯粹武器模式）。
enum GameplayMode {
	NORMAL = 0,
	WEAPON_PURE = 1,
}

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

const ALL_PLAYABLE_STAGE_IDS: Array[StageId] = [
	StageId.STAGE1_CYBER_OFFICE,
	StageId.STAGE2_SERVER_ROOM,
	StageId.STAGE3_NEW_YEAR_CITY,
]

const ERA_CLASSIC: StringName = &"era_classic"
const ERA_2022_2023: StringName = &"era_2022_2023"
const ERA_2024: StringName = &"era_2024"
const ERA_2025_2026: StringName = &"era_2025_2026"

const MEME_ERA_CATALOG: Array[Dictionary] = [
	{
		"id": &"era_classic",
		"label": "经典老梗",
		"year_range": "≤2021",
		"short_label": "≤2021",
		"desc": "2021 及以前的经典互联网与影视名场面热梗",
		"accent": Color(1.0, 0.78, 0.26, 1.0),
	},
	{
		"id": &"era_2022_2023",
		"label": "2022–2023 爆梗",
		"year_range": "2022–2023",
		"short_label": "2022–2023",
		"desc": "2022 至 2023 年爆火的现象级弹幕与热词技能",
		"accent": Color(0.28, 0.92, 1.0, 1.0),
	},
	{
		"id": &"era_2024",
		"label": "2024 年度热梗",
		"year_range": "2024",
		"short_label": "2024",
		"desc": "2024 年全网刷屏的年度名梗与高频鬼畜绝技",
		"accent": Color(0.84, 0.44, 1.0, 1.0),
	},
	{
		"id": &"era_2025_2026",
		"label": "2025–2026 最新热梗",
		"year_range": "2025–2026",
		"short_label": "2025–2026",
		"desc": "2025 至 2026 年最新出圈热梗与高燃新番绝技",
		"accent": Color(1.0, 0.36, 0.62, 1.0),
	},
]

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
## 分地图技能年份池配置：key 为 get_stage_key(stage_id)，value 为启用的 Array[StringName]；缺失或空数组代表全年份开启。
static var stage_skill_eras: Dictionary = {}

## 返回当前模式下 Boss 降临的目标时间（秒）。
static func get_boss_spawn_sec() -> float:
	sanitize_selected_mode()
	if selected_mode == StageMode.STANDARD_10M:
		return 600.0
	if selected_mode == StageMode.QUICK_3M:
		return 180.0
	return 600.0 if selected_duration == RunDuration.MIN_10 else 180.0

## 查询当前是否为 10 分钟标准时长局（支持普通 10 分钟与纯粹武器 10 分钟）。
static func is_10m_duration() -> bool:
	sanitize_selected_mode()
	if selected_mode == StageMode.STANDARD_10M:
		return true
	if selected_mode == StageMode.QUICK_3M:
		return false
	return selected_duration == RunDuration.MIN_10

## 查询当前是否处于《纯粹武器流》模式（技能极少、武器与被动为主，R21 多重弹道高概率出现）。
static func is_weapon_pure_mode() -> bool:
	sanitize_selected_mode()
	return selected_mode == StageMode.WEAPON_PURE

## 返回当前选中的玩法大类（普通模式 / 纯粹武器模式）。
static func get_gameplay_mode() -> GameplayMode:
	sanitize_selected_mode()
	if selected_mode == StageMode.WEAPON_PURE:
		return GameplayMode.WEAPON_PURE
	return GameplayMode.NORMAL

## 将来自旧存档或外部配置的模式值安全归一化（废弃的 BOSS_RUSH / 2 或未知值统一回退至普通模式）。
static func sanitize_mode_value(raw_value: Variant) -> StageMode:
	if raw_value is String or raw_value is StringName:
		var key: String = String(raw_value).strip_edges().to_upper()
		if key == "WEAPON_PURE":
			return StageMode.WEAPON_PURE
		if key == "STANDARD_10M":
			return StageMode.STANDARD_10M
		return StageMode.QUICK_3M
	if raw_value is int or raw_value is float:
		var iv: int = int(raw_value)
		if iv == int(StageMode.WEAPON_PURE):
			return StageMode.WEAPON_PURE
		if iv == int(StageMode.STANDARD_10M):
			return StageMode.STANDARD_10M
		return StageMode.QUICK_3M
	return StageMode.QUICK_3M

## 将来自旧存档或外部配置的玩法大类值安全归一化（废弃的 BOSS_RUSH / 2 统一回退至 NORMAL）。
static func sanitize_gameplay_mode_value(raw_value: Variant) -> GameplayMode:
	if raw_value is String or raw_value is StringName:
		var key: String = String(raw_value).strip_edges().to_upper()
		if key == "WEAPON_PURE":
			return GameplayMode.WEAPON_PURE
		return GameplayMode.NORMAL
	if raw_value is int or raw_value is float:
		if int(raw_value) == int(GameplayMode.WEAPON_PURE):
			return GameplayMode.WEAPON_PURE
		return GameplayMode.NORMAL
	return GameplayMode.NORMAL

## 归一化当前 selected_mode，若读取到已下线的旧值（如 BOSS_RUSH = 2）自动安全回退至普通模式。
static func sanitize_selected_mode() -> StageMode:
	var normalized: StageMode = sanitize_mode_value(int(selected_mode))
	if int(selected_mode) != int(normalized):
		selected_mode = normalized
		if normalized == StageMode.QUICK_3M:
			selected_duration = RunDuration.MIN_3
		elif normalized == StageMode.STANDARD_10M:
			selected_duration = RunDuration.MIN_10
	return selected_mode

## 显式设置对局时长（3 分钟 / 10 分钟），并同步普通模式下的 StageMode 枚举。
static func set_duration(dur: RunDuration) -> void:
	selected_duration = dur
	sanitize_selected_mode()
	if selected_mode == StageMode.QUICK_3M or selected_mode == StageMode.STANDARD_10M:
		selected_mode = StageMode.STANDARD_10M if dur == RunDuration.MIN_10 else StageMode.QUICK_3M

## 显式设置玩法模式（普通 / 纯粹武器），保留当前所选时长；非法或旧值安全回退至普通模式。
static func set_gameplay_mode(gmode: GameplayMode) -> void:
	var safe_gm: GameplayMode = sanitize_gameplay_mode_value(int(gmode))
	if safe_gm == GameplayMode.WEAPON_PURE:
		selected_mode = StageMode.WEAPON_PURE
	else:
		selected_mode = StageMode.STANDARD_10M if selected_duration == RunDuration.MIN_10 else StageMode.QUICK_3M

## 将已下线的雨林图旧枚举值自动归一化到第一关，确保零卡顿与存档兼容。
static func sanitize_selected_stage() -> StageId:
	if selected_stage == StageId.STAGE3_NAILONG_ARENA:
		selected_stage = StageId.STAGE1_CYBER_OFFICE
	return selected_stage

## 显式设置当前对局节奏模式（同时同步 selected_duration；若传入旧值自动回退至普通模式）。
static func set_mode(mode: StageMode) -> void:
	var safe_mode: StageMode = sanitize_mode_value(int(mode))
	selected_mode = safe_mode
	if safe_mode == StageMode.STANDARD_10M:
		selected_duration = RunDuration.MIN_10
	elif safe_mode == StageMode.QUICK_3M:
		selected_duration = RunDuration.MIN_3

## 返回当前模式的中文展示名称。
static func get_mode_label() -> String:
	sanitize_selected_mode()
	var dur_str: String = "10:00" if is_10m_duration() else "03:00"
	if selected_mode == StageMode.WEAPON_PURE:
		return "纯粹武器模式 (%s 武器+被动)" % dur_str
	if is_10m_duration():
		return "普通模式 (10:00 标准完整)"
	return "普通模式 (03:00 极速试玩)"

## 返回紧凑时长文字（3 分钟 / 10 分钟）。
static func get_duration_short_label() -> String:
	return "10 分钟" if is_10m_duration() else "3 分钟"

## 返回紧凑玩法模式名称（普通模式 / 纯粹武器模式）。
static func get_gameplay_mode_short_label() -> String:
	if get_gameplay_mode() == GameplayMode.WEAPON_PURE:
		return "纯粹武器模式"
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
				"name": "波奇",
				"title": "社恐吉他手",
				"summary": "高机动社恐弹幕流：初始 W02 冲锋枪 (Lv.2)，额外弹道 +1、暴击率 +10%、移速 +12%，基础 HP 85。",
				"unlock_cost": 80,
				"accent": Color(1.0, 0.56, 0.78, 1.0),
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
				"name": "星野",
				"title": "阿拜多斯大叔",
				"summary": "高坦度临战护盾清屏流：初始 W01 折叠机械太刀 (Lv.2)，最大 HP +35、拾取半径 +35%、投射物与范围 +20%。",
				"unlock_cost": 120,
				"accent": Color(0.46, 0.84, 1.0, 1.0),
				"base_hp": 135.0,
				"base_speed": 280.0,
				"move_speed_ratio": 0.0,
				"crit_chance_flat": 0.0,
				"pickup_radius_ratio": 0.35,
				"bonus_projectile_count": 0,
				"projectile_size_ratio": 0.20,
				"range_ratio": 0.20,
				"starting_weapons": [
					{"id": &"W01", "level": 2},
				],
			}
		CharacterId.JU_FUFU:
			return {
				"id": CharacterId.JU_FUFU,
				"key": CHAR_KEY_JUFUFU,
				"name": "橘福福",
				"title": "虎破拳师",
				"summary": "萌虎高爆发流：初始 W01 折叠机械太刀 (Lv.2) + Lv.1《一切献给虎破王》，基础 HP 115、移速 +8%、暴击率 +8%。",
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
					{"id": &"W01", "level": 2},
				],
				"starting_relics": [
					&"S04_HUPOWANG",
				],
			}
		_:
			return {
				"id": CharacterId.LIN_JIABAN,
				"key": CHAR_KEY_LIN,
				"name": "蝴蝶忍",
				"title": "虫柱剑士",
				"summary": "优雅剑舞均衡流：默认解锁，初始 W01 折叠太刀 + W02 键帽冲锋枪，基础 HP 100 / 移速 280。",
				"unlock_cost": 0,
				"accent": Color(0.76, 0.56, 1.0, 1.0),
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

## 返回全部 4 个梗年份分池的规范 ID 列表（严格按 MEME_ERA_CATALOG 顺序）。
static func get_all_meme_era_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for item: Dictionary in MEME_ERA_CATALOG:
		var eid: StringName = StringName(String(item.get("id", "")))
		if eid != &"":
			ids.append(eid)
	return ids

## 校验给定 era_id 是否为 MEME_ERA_CATALOG 中的有效年份分池 ID。
static func is_valid_meme_era(era_id: StringName) -> bool:
	if era_id == &"":
		return false
	for item: Dictionary in MEME_ERA_CATALOG:
		if StringName(String(item.get("id", ""))) == era_id:
			return true
	return false

## 返回指定年份分池的只读配置副本（id/label/year_range/short_label/desc/accent）；无效 ID 返回空字典。
static func get_meme_era_info(era_id: StringName) -> Dictionary:
	for item: Dictionary in MEME_ERA_CATALOG:
		if StringName(String(item.get("id", ""))) == era_id:
			return item.duplicate(true)
	return {}

## 返回指定地图显式勾选的年份分池子集；空数组表示“全年份开启”（默认状态）。
static func get_stage_selected_eras(stage_id: StageId) -> Array[StringName]:
	var stage_key: String = get_stage_key(stage_id)
	if not stage_skill_eras.has(stage_key):
		return []
	var raw_val: Variant = stage_skill_eras.get(stage_key, null)
	if not (raw_val is Array):
		return []
	var normalized: Array[StringName] = _normalize_era_variant_array(raw_val as Array)
	var all_ids: Array[StringName] = get_all_meme_era_ids()
	if normalized.is_empty() or normalized.size() >= all_ids.size():
		return []
	return normalized

## 查询指定地图是否处于“全年份开启”状态。
static func is_stage_all_eras_enabled(stage_id: StageId) -> bool:
	return get_stage_selected_eras(stage_id).is_empty()

## 查询指定年份分池在指定地图下是否启用。
static func is_era_enabled_for_stage(stage_id: StageId, era_id: StringName) -> bool:
	if not is_valid_meme_era(era_id):
		return false
	var selected: Array[StringName] = get_stage_selected_eras(stage_id)
	if selected.is_empty():
		return true
	return selected.has(era_id)

## 为指定地图设置启用的年份分池列表（自动去重、按目录排序；空数组或全选 4 个时归一化为“全年份开启”）。
static func set_stage_selected_eras(stage_id: StageId, eras: Array[StringName]) -> void:
	var stage_key: String = get_stage_key(stage_id)
	var normalized: Array[StringName] = _normalize_era_list(eras)
	var all_ids: Array[StringName] = get_all_meme_era_ids()
	if normalized.is_empty() or normalized.size() >= all_ids.size():
		stage_skill_eras.erase(stage_key)
		return
	stage_skill_eras[stage_key] = normalized

## 切换指定地图的某个年份分池开关，返回切换后该年份的激活状态：
## - 若当前为“全年份开启”，关闭某 1 个年份会自动保留其余 3 个年份并返回 false；
## - 若某年份是当前仅剩的最后 1 个启用年份，禁止取消勾选以保证地图至少有 1 个年份可用，保持启用并返回 true。
static func toggle_stage_era(stage_id: StageId, era_id: StringName) -> bool:
	if not is_valid_meme_era(era_id):
		return false
	var all_ids: Array[StringName] = get_all_meme_era_ids()
	var current: Array[StringName] = get_stage_selected_eras(stage_id)
	if current.is_empty():
		var remaining: Array[StringName] = []
		for eid: StringName in all_ids:
			if eid != era_id:
				remaining.append(eid)
		set_stage_selected_eras(stage_id, remaining)
		return false
	if current.has(era_id):
		if current.size() <= 1:
			return true
		var next_off: Array[StringName] = []
		for eid: StringName in current:
			if eid != era_id:
				next_off.append(eid)
		set_stage_selected_eras(stage_id, next_off)
		return false
	var next_on: Array[StringName] = current.duplicate()
	next_on.append(era_id)
	set_stage_selected_eras(stage_id, next_on)
	return true

## 将指定地图的年份分池重置为“全年份开启”。
static func reset_stage_eras(stage_id: StageId) -> void:
	stage_skill_eras.erase(get_stage_key(stage_id))

## 清空全部地图的自定义年份分池（全部恢复为“全年份开启”）。
static func clear_all_stage_eras() -> void:
	stage_skill_eras.clear()

## 判断某件遗物/技能是否允许在指定地图的年份池中出现（未标定 meme_era 的遗物始终允许）。
static func is_relic_allowed_for_stage(relic: RelicData, stage_id: StageId) -> bool:
	if relic == null:
		return false
	if relic.meme_era == &"":
		return true
	return is_era_enabled_for_stage(stage_id, relic.meme_era)

## 判断某件遗物/技能是否允许在当前选中地图的年份池中出现。
static func is_relic_allowed_for_current_stage(relic: RelicData) -> bool:
	return is_relic_allowed_for_stage(relic, sanitize_selected_stage())

## 返回指定地图年份分池的简洁摘要文案（例如 "全年份" 或 "2024 · 2025–2026"）。
static func get_stage_era_summary(stage_id: StageId) -> String:
	var selected: Array[StringName] = get_stage_selected_eras(stage_id)
	if selected.is_empty():
		return "全年份"
	var parts: PackedStringArray = PackedStringArray()
	for era_id: StringName in selected:
		var info: Dictionary = get_meme_era_info(era_id)
		var short_lbl: String = String(info.get("short_label", info.get("year_range", String(era_id))))
		parts.append(short_lbl)
	return " · ".join(parts)

## 导出适合 JSON 存档的地图年份池字典（仅包含存在显式子集的地图，格式 stage_key -> Array[String]）。
static func export_stage_skill_eras_dict() -> Dictionary:
	var out: Dictionary = {}
	for sid: StageId in ALL_PLAYABLE_STAGE_IDS:
		var sel: Array[StringName] = get_stage_selected_eras(sid)
		if not sel.is_empty():
			var arr: Array[String] = []
			for eid: StringName in sel:
				arr.append(String(eid))
			out[get_stage_key(sid)] = arr
	return out

## 从 JSON 存档字典恢复各地图年份池配置（自动过滤无效 key/era 并做归一化）。
static func import_stage_skill_eras_dict(raw_dict: Dictionary) -> void:
	stage_skill_eras.clear()
	for sid: StageId in ALL_PLAYABLE_STAGE_IDS:
		var skey: String = get_stage_key(sid)
		if not raw_dict.has(skey):
			continue
		var raw_val: Variant = raw_dict.get(skey, null)
		if raw_val is Array:
			var normalized: Array[StringName] = _normalize_era_variant_array(raw_val as Array)
			set_stage_selected_eras(sid, normalized)

static func _normalize_era_list(eras: Array[StringName]) -> Array[StringName]:
	var result: Array[StringName] = []
	for eid: StringName in get_all_meme_era_ids():
		if eras.has(eid):
			result.append(eid)
	return result

static func _normalize_era_variant_array(raw_arr: Array) -> Array[StringName]:
	var parsed: Array[StringName] = []
	for item: Variant in raw_arr:
		var s: String = String(item).strip_edges()
		if not s.is_empty():
			var sn: StringName = StringName(s)
			if not parsed.has(sn):
				parsed.append(sn)
	return _normalize_era_list(parsed)

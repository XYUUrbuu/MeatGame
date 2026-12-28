class_name SaveManagerNode
extends Node
## 局外持久化存档与设置管理器（Autoload `SaveManager`）。
##
## 使用 JSON（默认 `user://save_data.json`）持久化：
## - 局外总金币（total_gold）与 6 项职场天赋等级（upgrades, Lv.0–5）；
## - 生涯统计（runs_played / boss_kills / best_elapsed_sec / total_kills）；
## - 系统设置（bgm_volume / sfx_volume / muted / fullscreen）。
## 支持在单元测试中通过 `set_save_path()` 切换至临时文件，避免污染玩家真实存档。

const DEFAULT_SAVE_PATH: String = "user://save_data.json"
const SAVE_SCHEMA_VERSION: int = 1
const MAX_UPGRADE_LEVEL: int = 5
const _LOG_MODULE: String = "SaveManager"

## 6 项局外职场天赋静态配置表（Lv.0–5，递增金币费用）。
const UPGRADE_CATALOG: Array[Dictionary] = [
	{
		"id": "hp",
		"name": "养生枸杞",
		"subtitle": "保温杯续命",
		"stat_label": "最大生命",
		"per_level": 15.0,
		"unit": "HP",
		"is_percent": false,
		"accent": Color(0.32, 0.96, 0.58, 1.0),
		"costs": [30, 55, 85, 125, 175],
	},
	{
		"id": "speed",
		"name": "摸鱼跑鞋",
		"subtitle": "闪身溜号",
		"stat_label": "基础移速",
		"per_level": 0.05,
		"unit": "%",
		"is_percent": true,
		"accent": Color(0.28, 0.88, 1.0, 1.0),
		"costs": [30, 55, 85, 125, 175],
	},
	{
		"id": "damage",
		"name": "键盘重击",
		"subtitle": "输出拉满",
		"stat_label": "基础伤害",
		"per_level": 0.08,
		"unit": "%",
		"is_percent": true,
		"accent": Color(1.0, 0.36, 0.48, 1.0),
		"costs": [35, 65, 100, 145, 200],
	},
	{
		"id": "crit",
		"name": "暴击玄学",
		"subtitle": "一发入魂",
		"stat_label": "暴击率",
		"per_level": 0.03,
		"unit": "%",
		"is_percent": true,
		"accent": Color(1.0, 0.78, 0.24, 1.0),
		"costs": [35, 65, 100, 145, 200],
	},
	{
		"id": "pickup",
		"name": "薪资磁铁",
		"subtitle": "全图搜刮",
		"stat_label": "拾取半径",
		"per_level": 0.18,
		"unit": "%",
		"is_percent": true,
		"accent": Color(0.68, 0.44, 1.0, 1.0),
		"costs": [25, 45, 70, 105, 150],
	},
	{
		"id": "greed",
		"name": "绩效奖金",
		"subtitle": "年终翻倍",
		"stat_label": "金币与经验",
		"per_level": 0.08,
		"unit": "%",
		"is_percent": true,
		"accent": Color(1.0, 0.88, 0.32, 1.0),
		"costs": [40, 75, 115, 165, 225],
	},
]

## 12 项梗王成就静态配置表（防重复解锁、自动发放奖励金币并持久化）。
const ACHIEVEMENT_CATALOG: Array[Dictionary] = [
	{
		"id": "kill_150_run",
		"title": "割草入门",
		"desc": "单局击杀 ≥ 150 只敌人",
		"reward_gold": 30,
		"accent": Color(0.28, 0.94, 1.0, 1.0),
		"category": "combat",
	},
	{
		"id": "kill_500_run",
		"title": "满屏清障机",
		"desc": "单局击杀 ≥ 500 只敌人",
		"reward_gold": 80,
		"accent": Color(1.0, 0.34, 0.68, 1.0),
		"category": "combat",
	},
	{
		"id": "kill_1000_total",
		"title": "全勤收割者",
		"desc": "生涯累计击杀 ≥ 1000 只敌人",
		"reward_gold": 100,
		"accent": Color(1.0, 0.84, 0.24, 1.0),
		"category": "career",
	},
	{
		"id": "death_defy_clutch",
		"title": "绝境苟王",
		"desc": "触发 S03【他出了一个名刀司命】丝血免死效果",
		"reward_gold": 50,
		"accent": Color(1.0, 0.86, 0.22, 1.0),
		"category": "skill",
	},
	{
		"id": "hupowang_devotee",
		"title": "虎破王信徒",
		"desc": "使用《一切献给虎破王》累计击杀 ≥ 20 只敌人",
		"reward_gold": 60,
		"accent": Color(1.0, 0.52, 0.20, 1.0),
		"category": "skill",
	},
	{
		"id": "anti_ppt_master",
		"title": "拒绝画饼",
		"desc": "累计击杀 ≥ 15 只 PPT 画饼师",
		"reward_gold": 45,
		"accent": Color(0.24, 0.98, 0.56, 1.0),
		"category": "hunter",
	},
	{
		"id": "laser_survivor",
		"title": "激光舞者",
		"desc": "累计击杀 ≥ 15 只需求激光扫描仪",
		"reward_gold": 45,
		"accent": Color(1.0, 0.24, 0.72, 1.0),
		"category": "hunter",
	},
	{
		"id": "vortex_breaker",
		"title": "破卷而出",
		"desc": "累计击杀 ≥ 15 只内卷漩涡怪",
		"reward_gold": 45,
		"accent": Color(0.76, 0.36, 1.0, 1.0),
		"category": "hunter",
	},
	{
		"id": "chest_lucky_run",
		"title": "开箱欧皇",
		"desc": "单局开启 ≥ 2 次精英赛博宝箱",
		"reward_gold": 50,
		"accent": Color(1.0, 0.80, 0.26, 1.0),
		"category": "loot",
	},
	{
		"id": "boss_ddl_slayer",
		"title": "干碎首关 Boss",
		"desc": "击杀第一关终局 Boss（暴走奶龙或 DDL 裁决机）",
		"reward_gold": 60,
		"accent": Color(1.0, 0.24, 0.54, 1.0),
		"category": "boss",
	},
	{
		"id": "boss_ai_slayer",
		"title": "赛博拔电源",
		"desc": "击杀第二关终局 Boss「AI 降本增效核心」",
		"reward_gold": 80,
		"accent": Color(0.22, 0.94, 1.0, 1.0),
		"category": "boss",
	},
	{
		"id": "heat_challenger",
		"title": "真·卷王认证",
		"desc": "开启至少 2 条加班热度词缀通关任意关卡",
		"reward_gold": 100,
		"accent": Color(1.0, 0.22, 0.38, 1.0),
		"category": "challenge",
	},
	{
		"id": "boss_nailong_slayer",
		"title": "驯龙高手",
		"desc": "击杀终局 Boss「暴走奶龙 · 摸鱼大帝」",
		"reward_gold": 90,
		"accent": Color(1.0, 0.82, 0.20, 1.0),
		"category": "boss",
	},
	{
		"id": "boss_nian_slayer",
		"title": "岁末驱年兽",
		"desc": "在赛博春节不夜城击败终局 Boss「年兽机甲 · 岁末裁决者」",
		"reward_gold": 100,
		"accent": Color(1.0, 0.28, 0.24, 1.0),
		"category": "boss",
	},
	{
		"id": "elite_penguin_hunter",
		"title": "高雅克星",
		"desc": "累计击杀 ≥ 3 只精英「高雅企鹅视察官」",
		"reward_gold": 60,
		"accent": Color(0.84, 0.44, 1.0, 1.0),
		"category": "hunter",
	},
	{
		"id": "w05_ding_master",
		"title": "已读乱回",
		"desc": "将技能【已读不回 · 夺命连环钉】升至满级 Lv.5 觉醒赛博群轰炸",
		"reward_gold": 65,
		"accent": Color(0.24, 0.88, 1.0, 1.0),
		"category": "skill",
	},
	{
		"id": "nah_id_win_survivor",
		"title": "腰斩战神",
		"desc": "触发 S15【会赢的！】半身形态并赢下本局",
		"reward_gold": 75,
		"accent": Color(1.0, 0.46, 0.24, 1.0),
		"category": "skill",
	},
	{
		"id": "boss_inspection_pro",
		"title": "摸鱼影帝",
		"desc": "在「老板查岗」红灯期装忙完美通过考核",
		"reward_gold": 45,
		"accent": Color(0.26, 0.98, 0.66, 1.0),
		"category": "event",
	},
	{
		"id": "bargain_chest_breaker",
		"title": "拼夕夕终结者",
		"desc": "限时内成功砍爆「砍一刀宝箱」最后 0.01%",
		"reward_gold": 55,
		"accent": Color(1.0, 0.78, 0.22, 1.0),
		"category": "event",
	},
	{
		"id": "endless_5min",
		"title": "永不退缩打工人",
		"desc": "在无尽加班模式坚持至第 5 分钟",
		"reward_gold": 120,
		"accent": Color(0.84, 0.36, 1.0, 1.0),
		"category": "challenge",
	},
]

signal data_changed()
signal settings_changed()
signal achievement_unlocked(entry: Dictionary)

var total_gold: int = 0
var upgrades: Dictionary = {}
var runs_played: int = 0
var boss_kills: int = 0
var best_elapsed_sec: float = 0.0
var total_kills: int = 0

var unlocked_characters: Array[String] = []
var unlocked_stages: Array[String] = []
var discovered_weapons: Array[String] = []
var discovered_relics: Array[String] = []
var enemy_kills_by_id: Dictionary = {}
var unlocked_achievements: Array[String] = []
var hupowang_kills: int = 0
## 分地图技能年份池配置缓存（stage_key -> Array[String]，与 RunConfig.stage_skill_eras 保持双向同步）。
var stage_skill_eras: Dictionary = {}

var bgm_volume: float = 0.70
var sfx_volume: float = 0.80
var muted: bool = false
var fullscreen: bool = false
## 我方特效透明度缩放（0.30–1.00；绝不影响敌方弹幕与红线预警可读性）。
var vfx_opacity: float = 1.0
## 镜头震屏强度缩放（0.00–1.00，默认 0.60 柔化体感，0% 即完全关闭震屏）。
var camera_shake_intensity: float = 0.60

var _save_path: String = DEFAULT_SAVE_PATH

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reset_memory_only()
	load_save()
	apply_runtime_settings()

## 切换存档路径（主要用于单元测试隔离，避免污染真实玩家存档）。
func set_save_path(path: String, auto_load: bool = true) -> void:
	_save_path = path if not path.is_empty() else DEFAULT_SAVE_PATH
	if auto_load:
		load_save()

func get_save_path() -> String:
	return _save_path

## 返回全部 6 项天赋的只读配置副本（供商店 UI 遍历渲染）。
func get_upgrade_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in UPGRADE_CATALOG:
		result.append(entry.duplicate(true))
	return result

## 查询指定天赋当前等级（0..5）。
func get_upgrade_level(id: String) -> int:
	return clampi(int(upgrades.get(id, 0)), 0, MAX_UPGRADE_LEVEL)

## 查询指定天赋最大等级。
func get_upgrade_max_level(_id: String) -> int:
	return MAX_UPGRADE_LEVEL

## 查询指定天赋升至下一级所需金币；已满级或无效 ID 返回 -1。
func get_upgrade_cost(id: String) -> int:
	var def: Dictionary = _find_upgrade_def(id)
	if def.is_empty():
		return -1
	var lv: int = get_upgrade_level(id)
	var costs: Array = def.get("costs", []) as Array
	if lv < 0 or lv >= costs.size() or lv >= MAX_UPGRADE_LEVEL:
		return -1
	return int(costs[lv])

## 计算所有已购买天赋累计投入的金币总额（用于洗点预览与全额退款）。
func get_total_invested_gold() -> int:
	var sum: int = 0
	for def: Dictionary in UPGRADE_CATALOG:
		var id: String = String(def.get("id", ""))
		var lv: int = get_upgrade_level(id)
		var costs: Array = def.get("costs", []) as Array
		for i: int in range(mini(lv, costs.size())):
			sum += int(costs[i])
	return sum

## 增加或扣减总金币（保护下限 0），自动落盘并发出变更信号。
func add_gold(amount: int) -> int:
	if amount == 0:
		return total_gold
	total_gold = maxi(total_gold + amount, 0)
	save_now()
	data_changed.emit()
	return total_gold

## 尝试购买指定局外天赋 1 级；金币不足、无效 ID 或已满级返回 false。
func try_buy_upgrade(id: String) -> bool:
	var cost: int = get_upgrade_cost(id)
	if cost < 0 or total_gold < cost:
		return false
	var next_lv: int = get_upgrade_level(id) + 1
	total_gold -= cost
	upgrades[id] = next_lv
	save_now()
	data_changed.emit()
	return true

## 一键洗点：将所有已购天赋归零并全额退还已投入金币，返回退还金币数。
func refund_all_upgrades() -> int:
	var refunded: int = get_total_invested_gold()
	if refunded <= 0:
		return 0
	for def: Dictionary in UPGRADE_CATALOG:
		var id: String = String(def.get("id", ""))
		upgrades[id] = 0
	total_gold += refunded
	save_now()
	data_changed.emit()
	return refunded

## 结算单局战绩并将本局金币入账至总余额，更新生涯统计并持久化；通关第一关自动解锁第二关。
func record_run_result(
	gold_earned: int,
	kills: int,
	elapsed_sec: float,
	boss_defeated: bool,
	stage_key: String = ""
) -> Dictionary:
	var gained: int = maxi(gold_earned, 0)
	total_gold += gained
	runs_played += 1
	total_kills += maxi(kills, 0)
	best_elapsed_sec = maxf(best_elapsed_sec, maxf(elapsed_sec, 0.0))
	var unlocked_stage2_now: bool = false
	var unlocked_stage3_now: bool = false
	if boss_defeated:
		boss_kills += 1
		if stage_key.is_empty() or stage_key == RunConfig.STAGE_KEY_OFFICE:
			if not is_stage_unlocked(RunConfig.STAGE_KEY_SERVER):
				unlocked_stages.append(RunConfig.STAGE_KEY_SERVER)
				unlocked_stage2_now = true
		elif stage_key == RunConfig.STAGE_KEY_SERVER:
			if not is_stage_unlocked(RunConfig.STAGE_KEY_NAILONG):
				unlocked_stages.append(RunConfig.STAGE_KEY_NAILONG)
				unlocked_stage3_now = true
	if total_kills >= 1000:
		unlock_achievement("kill_1000_total")
	save_now()
	data_changed.emit()
	return {
		"gold_added": gained,
		"total_gold": total_gold,
		"runs_played": runs_played,
		"boss_kills": boss_kills,
		"best_elapsed_sec": best_elapsed_sec,
		"total_kills": total_kills,
		"unlocked_stage2": unlocked_stage2_now,
		"unlocked_stage3": unlocked_stage3_now,
	}

## 检查指定角色 key 是否已解锁（默认角色林加班始终解锁）。
func is_character_unlocked(char_key: String) -> bool:
	if char_key == RunConfig.CHAR_KEY_LIN:
		return true
	return unlocked_characters.has(char_key)

## 尝试花费金币解锁指定角色；已解锁或金币不足返回 false。
func try_unlock_character(char_key: String, cost: int) -> bool:
	if char_key.is_empty() or is_character_unlocked(char_key):
		return false
	var req: int = maxi(cost, 0)
	if total_gold < req:
		return false
	total_gold -= req
	unlocked_characters.append(char_key)
	save_now()
	data_changed.emit()
	return true

## 检查指定关卡 key 是否已解锁（第一关与新春特供不夜城始终默认解锁）。
func is_stage_unlocked(stage_key: String) -> bool:
	if stage_key == RunConfig.STAGE_KEY_OFFICE or stage_key == RunConfig.STAGE_KEY_NEW_YEAR:
		return true
	return unlocked_stages.has(stage_key)

## 免费解锁指定关卡（如通关一关自动解锁二关）。
func unlock_stage(stage_key: String, persist: bool = true) -> bool:
	if stage_key.is_empty() or is_stage_unlocked(stage_key):
		return false
	unlocked_stages.append(stage_key)
	if persist:
		save_now()
	data_changed.emit()
	return true

## 尝试花费金币提前解锁指定关卡。
func try_unlock_stage(stage_key: String, cost: int) -> bool:
	if stage_key.is_empty() or is_stage_unlocked(stage_key):
		return false
	var req: int = maxi(cost, 0)
	if total_gold < req:
		return false
	total_gold -= req
	unlocked_stages.append(stage_key)
	save_now()
	data_changed.emit()
	return true

## 图鉴登记已获取或超进化的武器 ID。
func record_discovered_weapon(weapon_id: StringName, persist: bool = true) -> void:
	var key: String = String(weapon_id)
	if key.is_empty() or discovered_weapons.has(key):
		return
	discovered_weapons.append(key)
	if persist:
		save_now()
	data_changed.emit()

## 图鉴登记已拾取的遗物 ID。
func record_discovered_relic(relic_id: StringName, persist: bool = true) -> void:
	var key: String = String(relic_id)
	if key.is_empty() or discovered_relics.has(key):
		return
	discovered_relics.append(key)
	if persist:
		save_now()
	data_changed.emit()

## 图鉴累加指定怪物/Boss ID 的历史击杀数（高频小怪击杀默认仅内存累计并在结算/Boss 击破时统一落盘）。
func record_enemy_kill(enemy_id: StringName, count: int = 1, persist: bool = false) -> void:
	var key: String = String(enemy_id)
	if key.is_empty() or count <= 0:
		return
	var prev: int = int(enemy_kills_by_id.get(key, 0))
	enemy_kills_by_id[key] = prev + count
	if persist:
		save_now()
		data_changed.emit()

func is_weapon_discovered(weapon_id: StringName) -> bool:
	return discovered_weapons.has(String(weapon_id))

func is_relic_discovered(relic_id: StringName) -> bool:
	return discovered_relics.has(String(relic_id))

func get_enemy_kill_count(enemy_id: StringName) -> int:
	return maxi(int(enemy_kills_by_id.get(String(enemy_id), 0)), 0)

## 返回全部 12 项梗王成就静态定义的只读副本（供成就墙 UI 渲染）。
func get_achievement_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in ACHIEVEMENT_CATALOG:
		result.append(item.duplicate(true))
	return result

## 查询指定成就 ID 是否已解锁。
func is_achievement_unlocked(id: String) -> bool:
	return unlocked_achievements.has(id)

## 返回当前已解锁成就总数。
func get_unlocked_achievement_count() -> int:
	return unlocked_achievements.size()

## 统计已解锁成就累计发放的奖励金币总额。
func get_total_achievement_gold() -> int:
	var sum: int = 0
	for item: Dictionary in ACHIEVEMENT_CATALOG:
		var aid: String = String(item.get("id", ""))
		if unlocked_achievements.has(aid):
			sum += maxi(int(item.get("reward_gold", 0)), 0)
	return sum

## 解锁指定成就：自动防重复、发放奖励金币到 total_gold、落盘并发出 achievement_unlocked 信号；无效或已解锁返回空字典。
func unlock_achievement(id: String) -> Dictionary:
	var def: Dictionary = _find_achievement_def(id)
	if def.is_empty() or unlocked_achievements.has(id):
		return {}
	unlocked_achievements.append(id)
	var reward: int = maxi(int(def.get("reward_gold", 0)), 0)
	total_gold += reward
	save_now()
	data_changed.emit()
	var entry: Dictionary = def.duplicate(true)
	achievement_unlocked.emit(entry)
	return entry

## 累计《一切献给虎破王》击杀数，达到 20 次时自动解锁【虎破王信徒】成就。
func record_hupowang_kill(count: int = 1, persist: bool = false) -> int:
	if count <= 0:
		return hupowang_kills
	hupowang_kills += count
	if hupowang_kills >= 20 and not is_achievement_unlocked("hupowang_devotee"):
		unlock_achievement("hupowang_devotee")
	elif persist:
		save_now()
	return hupowang_kills

## 汇总当前局外天赋赋予进局主角与构筑系统的属性加成快照。
func get_player_stat_bonuses() -> Dictionary:
	var hp_lv: int = get_upgrade_level("hp")
	var speed_lv: int = get_upgrade_level("speed")
	var dmg_lv: int = get_upgrade_level("damage")
	var crit_lv: int = get_upgrade_level("crit")
	var pickup_lv: int = get_upgrade_level("pickup")
	var greed_lv: int = get_upgrade_level("greed")
	return {
		"max_hp_flat": float(hp_lv) * 15.0,
		"move_speed_ratio": float(speed_lv) * 0.05,
		"damage_ratio": float(dmg_lv) * 0.08,
		"crit_chance_flat": float(crit_lv) * 0.03,
		"pickup_radius_ratio": float(pickup_lv) * 0.18,
		"xp_gain_ratio": float(greed_lv) * 0.08,
		"gold_gain_ratio": float(greed_lv) * 0.08,
	}

func set_bgm_volume(vol: float, persist: bool = true) -> void:
	bgm_volume = clampf(vol, 0.0, 1.0)
	AudioManager.set_bgm_volume(bgm_volume)
	if persist:
		save_now()
	settings_changed.emit()

func set_sfx_volume(vol: float, persist: bool = true) -> void:
	sfx_volume = clampf(vol, 0.0, 1.0)
	AudioManager.set_sfx_volume(sfx_volume)
	if persist:
		save_now()
	settings_changed.emit()

func set_muted(is_muted: bool, persist: bool = true) -> void:
	muted = is_muted
	AudioManager.set_muted(muted)
	if persist:
		save_now()
	settings_changed.emit()

func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	fullscreen = enabled
	_apply_window_mode()
	if persist:
		save_now()
	settings_changed.emit()

## 设置我方特效透明度（0.30–1.00），同步驱动 VFXManager 并可选落盘。
func set_vfx_opacity(val: float, persist: bool = true) -> void:
	vfx_opacity = clampf(val, 0.30, 1.0)
	VFXManager.set_player_vfx_opacity(vfx_opacity)
	if persist:
		save_now()
	settings_changed.emit()

## 设置镜头震屏强度（0.00–1.00），同步驱动 VFXManager/CameraController 并可选落盘。
func set_camera_shake_intensity(val: float, persist: bool = true) -> void:
	camera_shake_intensity = clampf(val, 0.0, 1.0)
	VFXManager.set_camera_shake_intensity(camera_shake_intensity)
	if persist:
		save_now()
	settings_changed.emit()

## 将当前设置同步至 AudioManager、VFXManager 与 DisplayServer。
func apply_runtime_settings() -> void:
	AudioManager.apply_settings(bgm_volume, sfx_volume, muted)
	VFXManager.set_player_vfx_opacity(vfx_opacity)
	VFXManager.set_camera_shake_intensity(camera_shake_intensity)
	_apply_window_mode()

## 设置指定地图的技能年份池并同步至 RunConfig，可选立即落盘。
func set_stage_skill_eras(stage_id: RunConfig.StageId, eras: Array[StringName], persist: bool = true) -> void:
	RunConfig.set_stage_selected_eras(stage_id, eras)
	stage_skill_eras = RunConfig.export_stage_skill_eras_dict()
	if persist:
		save_now()
	data_changed.emit()

## 查询指定地图当前启用的技能年份池子集（空数组表示全年份开启）。
func get_stage_skill_eras(stage_id: RunConfig.StageId) -> Array[StringName]:
	return RunConfig.get_stage_selected_eras(stage_id)

## 重置全部存档与设置至初始默认值（可选是否立即落盘）。
func reset_save(persist: bool = true) -> void:
	_reset_memory_only()
	apply_runtime_settings()
	if persist:
		save_now()
	data_changed.emit()
	settings_changed.emit()

## 从当前 _save_path 读取 JSON 存档；文件不存在或损坏时回退至默认值并返回 false。
func load_save() -> bool:
	_reset_memory_only()
	if not FileAccess.file_exists(_save_path):
		return false
	var raw: String = FileAccess.get_file_as_string(_save_path)
	if raw.strip_edges().is_empty():
		return false
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		Log.warn(_LOG_MODULE, "存档 JSON 格式无效，已回退至初始值: %s" % _save_path)
		return false
	var data: Dictionary = parsed as Dictionary
	total_gold = maxi(int(data.get("total_gold", 0)), 0)
	runs_played = maxi(int(data.get("runs_played", 0)), 0)
	boss_kills = maxi(int(data.get("boss_kills", 0)), 0)
	best_elapsed_sec = maxf(float(data.get("best_elapsed_sec", 0.0)), 0.0)
	total_kills = maxi(int(data.get("total_kills", 0)), 0)
	# 旧存档兼容：若包含已废弃的 BOSS_RUSH 模式配置，安全归一化回 NORMAL（普通模式）
	if data.has("selected_mode"):
		RunConfig.set_mode(RunConfig.sanitize_mode_value(data.get("selected_mode")))
	elif data.has("gameplay_mode"):
		RunConfig.set_gameplay_mode(RunConfig.sanitize_gameplay_mode_value(data.get("gameplay_mode")))

	var saved_upgrades: Variant = data.get("upgrades", {})
	if saved_upgrades is Dictionary:
		var upg_dict: Dictionary = saved_upgrades as Dictionary
		for def: Dictionary in UPGRADE_CATALOG:
			var id: String = String(def.get("id", ""))
			upgrades[id] = clampi(int(upg_dict.get(id, 0)), 0, MAX_UPGRADE_LEVEL)

	_load_string_array(data.get("unlocked_characters", []), unlocked_characters, [RunConfig.CHAR_KEY_LIN])
	_load_string_array(data.get("unlocked_stages", []), unlocked_stages, [RunConfig.STAGE_KEY_OFFICE, RunConfig.STAGE_KEY_NEW_YEAR])
	_load_string_array(data.get("discovered_weapons", []), discovered_weapons, [])
	_load_string_array(data.get("discovered_relics", []), discovered_relics, [])
	_load_string_array(data.get("unlocked_achievements", []), unlocked_achievements, [])
	unlocked_achievements.erase("boss_rush_clear")
	hupowang_kills = maxi(int(data.get("hupowang_kills", 0)), 0)
	enemy_kills_by_id.clear()
	var saved_kills: Variant = data.get("enemy_kills_by_id", {})
	if saved_kills is Dictionary:
		var kills_dict: Dictionary = saved_kills as Dictionary
		for k: Variant in kills_dict.keys():
			var ek: String = String(k)
			if not ek.is_empty():
				enemy_kills_by_id[ek] = maxi(int(kills_dict[k]), 0)

	var saved_stage_eras: Variant = data.get("stage_skill_eras", {})
	if saved_stage_eras is Dictionary:
		RunConfig.import_stage_skill_eras_dict(saved_stage_eras as Dictionary)
	else:
		RunConfig.clear_all_stage_eras()
	stage_skill_eras = RunConfig.export_stage_skill_eras_dict()

	var settings_var: Variant = data.get("settings", data)
	var settings_dict: Dictionary = settings_var as Dictionary if settings_var is Dictionary else data
	bgm_volume = clampf(float(settings_dict.get("bgm_volume", data.get("bgm_volume", 0.70))), 0.0, 1.0)
	sfx_volume = clampf(float(settings_dict.get("sfx_volume", data.get("sfx_volume", 0.80))), 0.0, 1.0)
	muted = bool(settings_dict.get("muted", data.get("muted", false)))
	fullscreen = bool(settings_dict.get("fullscreen", data.get("fullscreen", false)))
	vfx_opacity = clampf(float(settings_dict.get("vfx_opacity", data.get("vfx_opacity", 1.0))), 0.30, 1.0)
	camera_shake_intensity = clampf(float(settings_dict.get("camera_shake_intensity", data.get("camera_shake_intensity", 0.60))), 0.0, 1.0)
	apply_runtime_settings()
	data_changed.emit()
	settings_changed.emit()
	return true

## 将当前存档状态以可读 JSON 持久化到 _save_path。
func save_now() -> bool:
	stage_skill_eras = RunConfig.export_stage_skill_eras_dict()
	var payload: Dictionary = {
		"version": SAVE_SCHEMA_VERSION,
		"total_gold": total_gold,
		"upgrades": upgrades.duplicate(),
		"runs_played": runs_played,
		"boss_kills": boss_kills,
		"best_elapsed_sec": best_elapsed_sec,
		"total_kills": total_kills,
		"unlocked_characters": unlocked_characters.duplicate(),
		"unlocked_stages": unlocked_stages.duplicate(),
		"discovered_weapons": discovered_weapons.duplicate(),
		"discovered_relics": discovered_relics.duplicate(),
		"enemy_kills_by_id": enemy_kills_by_id.duplicate(),
		"unlocked_achievements": unlocked_achievements.duplicate(),
		"hupowang_kills": hupowang_kills,
		"stage_skill_eras": stage_skill_eras.duplicate(true),
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
		"fullscreen": fullscreen,
		"vfx_opacity": vfx_opacity,
		"camera_shake_intensity": camera_shake_intensity,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	var f: FileAccess = FileAccess.open(_save_path, FileAccess.WRITE)
	if f == null:
		Log.error(_LOG_MODULE, "无法写入存档文件: %s" % _save_path)
		return false
	f.store_string(json_text)
	f.close()
	return true

func _init_default_upgrades() -> void:
	upgrades.clear()
	for def: Dictionary in UPGRADE_CATALOG:
		upgrades[String(def.get("id", ""))] = 0

func _reset_memory_only() -> void:
	total_gold = 0
	_init_default_upgrades()
	runs_played = 0
	boss_kills = 0
	best_elapsed_sec = 0.0
	total_kills = 0
	unlocked_characters = [RunConfig.CHAR_KEY_LIN]
	unlocked_stages = [RunConfig.STAGE_KEY_OFFICE, RunConfig.STAGE_KEY_NEW_YEAR]
	discovered_weapons = []
	discovered_relics = []
	enemy_kills_by_id = {}
	unlocked_achievements = []
	hupowang_kills = 0
	stage_skill_eras = {}
	RunConfig.clear_all_stage_eras()
	bgm_volume = 0.70
	sfx_volume = 0.80
	muted = false
	fullscreen = false
	vfx_opacity = 1.0
	camera_shake_intensity = 0.60

func _load_string_array(raw_val: Variant, target: Array[String], required_defaults: Array[String]) -> void:
	target.clear()
	for req: String in required_defaults:
		if not target.has(req):
			target.append(req)
	if raw_val is Array:
		var arr: Array = raw_val as Array
		for item: Variant in arr:
			var s: String = String(item).strip_edges()
			if not s.is_empty() and not target.has(s):
				target.append(s)

func _find_upgrade_def(id: String) -> Dictionary:
	for def: Dictionary in UPGRADE_CATALOG:
		if String(def.get("id", "")) == id:
			return def
	return {}

func _find_achievement_def(id: String) -> Dictionary:
	for def: Dictionary in ACHIEVEMENT_CATALOG:
		if String(def.get("id", "")) == id:
			return def
	return {}

func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode: DisplayServer.WindowMode = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)

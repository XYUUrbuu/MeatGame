extends Node
## Stage 16 分地图固定年份梗池 + 图鉴年份筛选自动化验收套件（5 组核心用例）：
## 1. 全部 44 份遗物/技能 `.tres` 拥有有效 `meme_year > 0` 与有效 `meme_era`，四大年份分池数量完整（已下线 R01 显卡散热器与 R25 曼波）；
## 2. RunConfig 固定三图年份绑定：第一关=经典老梗(14)、第二关=2022–2023+2024(19)、第三关=2025–2026(19)；
## 3. LevelUpManager 局内抽卡严格遵守当前地图专属年份池（三图各自连续 20 次抽卡零跨年份泄露，保留超进化与自定义池直测兼容）；
## 4. LoadoutSelectScreen 极简战场卡只读年份徽章展示（无多余年份配置弹窗干扰，且既有模式→热度流程完好）；
## 5. CodexScreen 年份筛选条与 `[YYYY]` 年份徽章展示，且不破坏全量图鉴统计接口。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _R07_DATA: RelicData = preload("res://data/relics/res_relic_r07_red_scarf.tres")
const _TMP_SAVE_PATH: String = "user://test_stage16_year_skill_filter_tmp.json"
const _LOG_MODULE: String = "TestStage16YearFilter"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 16 分地图专属年份梗池自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode
	var prev_dur: RunConfig.RunDuration = RunConfig.selected_duration

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Catalog_44_Relics_MemeYear_And_Era_Population", _test_catalog_years_and_eras)
	await _run_case("RunConfig_Fixed_Three_Map_Era_Bindings", _test_run_config_fixed_map_eras)
	await _run_case("LevelUpManager_Runtime_Draft_Filtering_Per_Map", _test_level_up_draft_filtering)
	await _run_case("LoadoutSelectScreen_Clean_Stage_Era_Badges_And_Flow", _test_loadout_clean_badges)
	await _run_case("CodexScreen_Year_Filter_Bar_And_Year_Badges", _test_codex_year_filter)

	SaveManager.set_save_path(prev_path, true)
	if FileAccess.file_exists(_TMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_TMP_SAVE_PATH))
	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	RunConfig.selected_duration = prev_dur
	RunConfig.clear_heat_affixes()
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	Log.info(_LOG_MODULE, "========== 验收汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.clear_heat_affixes()
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	EnemyBase.clear_spatial_grid_cache()
	var t0: int = Time.get_ticks_usec()
	var err: String = String(await fn.call())
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.1f ms)" % [label, elapsed_ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s (%.1f ms)" % [label, err, elapsed_ms])

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_catalog_years_and_eras() -> String:
	var all_eras: Array[StringName] = RunConfig.get_all_meme_era_ids()
	if all_eras.size() != 4:
		return "RunConfig.MEME_ERA_CATALOG 应包含 4 个年份分池，实际 %d" % all_eras.size()

	var counts: Dictionary = {}
	for eid: StringName in all_eras:
		counts[eid] = 0
		var info: Dictionary = RunConfig.get_meme_era_info(eid)
		if info.is_empty() or String(info.get("label", "")).is_empty():
			return "年份分池元数据缺失: %s" % String(eid)

	var total_paths: int = LevelUpManager.DEFAULT_RELIC_PATHS.size()
	if total_paths != 44:
		return "DEFAULT_RELIC_PATHS 预期 44 项（已移除 R01/R25），实际 %d" % total_paths
	for removed_path: String in [
		"res://data/relics/res_relic_r01_gpu_cooler.tres",
		"res://data/relics/res_relic_r25_mambo.tres",
	]:
		if LevelUpManager.DEFAULT_RELIC_PATHS.has(removed_path):
			return "已下线遗物仍残留于 DEFAULT_RELIC_PATHS: %s" % removed_path

	for path: String in LevelUpManager.DEFAULT_RELIC_PATHS:
		var res: Resource = ResourceLoader.load(path)
		if not (res is RelicData):
			return "无法加载 RelicData: %s" % path
		var rd: RelicData = res as RelicData
		if rd.meme_year <= 0 or rd.meme_year > 2026:
			return "%s meme_year 非法 (%d)" % [path, rd.meme_year]
		if not RunConfig.is_valid_meme_era(rd.meme_era):
			return "%s meme_era 无效 (%s)" % [path, String(rd.meme_era)]
		counts[rd.meme_era] = int(counts.get(rd.meme_era, 0)) + 1

	for eid: StringName in all_eras:
		var c: int = int(counts.get(eid, 0))
		if c < 6:
			return "年份分池 %s 条目数不足 (>=6)，实际 %d" % [String(eid), c]
		var cached_cnt: int = LevelUpManager.get_relics_for_era(eid).size()
		if cached_cnt != c:
			return "LevelUpManager.get_relics_for_era(%s) 数量不一致 (%d != %d)" % [String(eid), cached_cnt, c]
	return ""

func _test_run_config_fixed_map_eras() -> String:
	var s1: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var s2: RunConfig.StageId = RunConfig.StageId.STAGE2_SERVER_ROOM
	var s3: RunConfig.StageId = RunConfig.StageId.STAGE3_NEW_YEAR_CITY

	if RunConfig.get_stage_meme_eras(s1) != [RunConfig.ERA_CLASSIC]:
		return "第一关应固定绑定经典老梗: %s" % str(RunConfig.get_stage_meme_eras(s1))
	if RunConfig.get_stage_meme_eras(s2) != [RunConfig.ERA_2022_2023, RunConfig.ERA_2024]:
		return "第二关应固定绑定 2022–2023 与 2024: %s" % str(RunConfig.get_stage_meme_eras(s2))
	if RunConfig.get_stage_meme_eras(s3) != [RunConfig.ERA_2025_2026]:
		return "第三关应固定绑定 2025–2026: %s" % str(RunConfig.get_stage_meme_eras(s3))

	var s1_cnt: int = LevelUpManager.get_allowed_relics_for_stage(s1).size()
	var s2_cnt: int = LevelUpManager.get_allowed_relics_for_stage(s2).size()
	var s3_cnt: int = LevelUpManager.get_allowed_relics_for_stage(s3).size()
	# 含全地图通用项（R08/S21 自生成图 + R21 影分身连射 + R17 应急食品储备）：一关 13+1=14，二关 16+3=19（已删 R01/R25），三关 15+4=19
	if s1_cnt != 14 or s2_cnt != 19 or s3_cnt != 19:
		return "三张地图分池数量预期 14 / 19 / 19（含全图通用 R08/S21/R21/R17），实际 %d / %d / %d" % [s1_cnt, s2_cnt, s3_cnt]

	var universal_ids: Array[StringName] = [&"R08", &"S21_HANDCUFF_LINK", &"R21", &"R17"]
	for uid: StringName in universal_ids:
		var found_r: RelicData = null
		for rd: RelicData in LevelUpManager.get_default_relics():
			if rd.id == uid:
				found_r = rd
				break
		if found_r == null or not found_r.universal_stage_pool:
			return "全图通用项 %s 未标记 universal_stage_pool = true" % String(uid)
		for st_check: RunConfig.StageId in [s1, s2, s3]:
			if not RunConfig.is_relic_allowed_for_stage(found_r, st_check):
				return "全图通用项 %s 应在全部 3 张地图开放 (blocked on stage %d)" % [String(uid), int(st_check)]

	if not RunConfig.get_stage_era_summary(s1).contains("经典老梗"):
		return "第一关年份摘要异常: %s" % RunConfig.get_stage_era_summary(s1)
	if not RunConfig.get_stage_era_summary(s2).contains("2022–2023") or not RunConfig.get_stage_era_summary(s2).contains("2024"):
		return "第二关年份摘要异常: %s" % RunConfig.get_stage_era_summary(s2)
	if not RunConfig.get_stage_era_summary(s3).contains("2025–2026"):
		return "第三关年份摘要异常: %s" % RunConfig.get_stage_era_summary(s3)

	var untagged: RelicData = RelicData.new()
	untagged.id = &"TEST_UNTAGGED"
	if not RunConfig.is_relic_allowed_for_stage(untagged, s1):
		return "未标注 meme_era 的遗物应默认放行"
	if RunConfig.is_relic_allowed_for_stage(null, s1):
		return "null 遗物不应放行"
	return ""

func _test_level_up_draft_filtering() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 1) 验证 3 张地图各连续 20 次抽卡严格只出各自专属年份的遗物与技能，且每次稳定产出 4 张不重复卡
	var map_checks: Array[Dictionary] = [
		{"stage": RunConfig.StageId.STAGE1_CYBER_OFFICE, "allowed": [RunConfig.ERA_CLASSIC]},
		{"stage": RunConfig.StageId.STAGE2_SERVER_ROOM, "allowed": [RunConfig.ERA_2022_2023, RunConfig.ERA_2024]},
		{"stage": RunConfig.StageId.STAGE3_NEW_YEAR_CITY, "allowed": [RunConfig.ERA_2025_2026]},
	]
	for entry: Dictionary in map_checks:
		var st: RunConfig.StageId = entry["stage"] as RunConfig.StageId
		var allowed_eras: Array = entry["allowed"] as Array
		RunConfig.selected_stage = st
		var relic_seen: int = 0
		for seed_i: int in range(1, 21):
			lum.set_rng_seed(seed_i * 107 + int(st) * 31)
			var picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
			if picks.size() != 4:
				await _dispose_node(arena)
				return "地图 %d seed=%d 抽卡不足 4 张 (%d)" % [int(st), seed_i, picks.size()]
			var ids_seen: Dictionary = {}
			for card: LevelUpManager.DraftCard in picks:
				if ids_seen.has(card.id):
					await _dispose_node(arena)
					return "地图 %d 抽卡出现重复 ID: %s" % [int(st), String(card.id)]
				ids_seen[card.id] = true
				if card.kind == LevelUpManager.CardKind.RELIC and card.relic_data != null:
					relic_seen += 1
					if not card.relic_data.universal_stage_pool and not allowed_eras.has(card.relic_data.meme_era):
						await _dispose_node(arena)
						return "地图 %d 抽卡泄露了非本地图年份技能: %s (era=%s)" % [int(st), String(card.id), String(card.relic_data.meme_era)]
		if relic_seen == 0:
			await _dispose_node(arena)
			return "地图 %d 20 轮抽卡未抽到任何本地图年份遗物/技能" % int(st)

	# 2) 验证第一关下满级 W01 + 钥匙遗物 R07 仍能正常触发 W01_EVO 超进化
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	for _i: int in range(5):
		wc.upgrade_or_add_weapon(_W01_DATA)
	lum.grant_relic_by_id(&"R07")
	var evo_picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var has_evo: bool = false
	for ec: LevelUpManager.DraftCard in evo_picks:
		if ec.kind == LevelUpManager.CardKind.EVOLUTION and ec.id == &"W01_EVO":
			has_evo = true
			break
	if not has_evo:
		await _dispose_node(arena)
		return "第一关满级 W01 + R07 仍应正常产出 W01_EVO 超进化卡"

	# 3) 验证显式 set_card_pools 自定义池不受地图年份裁剪（保障单测隔离）
	lum.set_card_pools([], [_R07_DATA])
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var found_custom: bool = false
	for k: int in range(1, 50):
		lum.set_rng_seed(k * 17)
		for cc: LevelUpManager.DraftCard in lum.generate_draft_choices(4):
			if cc.id == &"R07":
				found_custom = true
				break
		if found_custom:
			break
	await _dispose_node(arena)
	if not found_custom:
		return "显式 set_card_pools 自定义池应跳过地图年份裁剪"
	return ""

func _test_loadout_clean_badges() -> String:
	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	await get_tree().process_frame
	loadout.show_loadout(LoadoutSelectScreen.SelectStep.STAGE)
	await get_tree().process_frame

	var b1: String = loadout.get_stage_era_badge_text(int(RunConfig.StageId.STAGE1_CYBER_OFFICE))
	var b2: String = loadout.get_stage_era_badge_text(int(RunConfig.StageId.STAGE2_SERVER_ROOM))
	var b3: String = loadout.get_stage_era_badge_text(int(RunConfig.StageId.STAGE3_NEW_YEAR_CITY))
	if not b1.contains("经典老梗") or not b1.contains("14"):
		await _dispose_node(loadout)
		return "第一关战场卡年份徽章异常: %s" % b1
	if not b2.contains("2022–2023") or not b2.contains("2024") or not b2.contains("19"):
		await _dispose_node(loadout)
		return "第二关战场卡年份徽章异常: %s" % b2
	if not b3.contains("2025–2026") or not b3.contains("19"):
		await _dispose_node(loadout)
		return "第三关战场卡年份徽章异常: %s" % b3

	# 确认已去除繁琐年份设置弹窗，既有 模式选择 -> 加班热度 两步弹窗流畅无回归
	loadout.open_mode_popup()
	if loadout.get_popup_stage() != LoadoutSelectScreen.PopupStage.MODE_SELECT:
		await _dispose_node(loadout)
		return "open_mode_popup 未进入 MODE_SELECT"
	loadout.open_heat_popup()
	if loadout.get_popup_stage() != LoadoutSelectScreen.PopupStage.HEAT_SELECT:
		await _dispose_node(loadout)
		return "open_heat_popup 未进入 HEAT_SELECT"
	loadout.close_popups()
	await _dispose_node(loadout)
	return ""

func _test_codex_year_filter() -> String:
	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	await get_tree().process_frame
	codex.show_codex(CodexScreen.TabKind.WEAPONS)
	await get_tree().process_frame

	var full_skills: int = codex.get_skill_catalog_count()
	var full_relics: int = codex.get_relic_catalog_count()
	if full_relics != 44 or full_skills < 26:
		await _dispose_node(codex)
		return "图鉴全量统计异常 (relics=%d, skills=%d)" % [full_relics, full_skills]
	if codex.is_era_filter_bar_visible():
		await _dispose_node(codex)
		return "武器页签不应显示年份筛选条"

	codex.select_tab(CodexScreen.TabKind.SKILLS)
	if not codex.is_era_filter_bar_visible():
		await _dispose_node(codex)
		return "绝技页签应显示年份筛选条"
	codex.select_era_filter(RunConfig.ERA_2025_2026)
	var shown_new_skills: int = codex.get_displayed_entry_count()
	if shown_new_skills <= 0 or shown_new_skills >= full_skills:
		await _dispose_node(codex)
		return "绝技页签按 2025–2026 筛选数量异常 (%d / %d)" % [shown_new_skills, full_skills]

	codex.select_tab(CodexScreen.TabKind.RELICS)
	codex.select_era_filter(RunConfig.ERA_CLASSIC)
	var shown_classic_relics: int = codex.get_displayed_entry_count()
	if shown_classic_relics <= 0:
		await _dispose_node(codex)
		return "遗物页签按经典老梗筛选结果为空"
	await _dispose_node(codex)
	return ""

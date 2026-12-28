extends Node
## Stage 16 按年份分池技能与分地图自定义技能池完整自动化验收套件（6 组用例）：
## 1. 全量 46 个 DEFAULT_RELIC_PATHS 均具备有效 meme_year > 0 与合法 meme_era，且 4 大年份分池均饱满（>= 6）；
## 2. RunConfig 分地图独立年份池隔离、摘要生成与 toggle_stage_era 至少保留 1 年份保底；
## 3. SaveManager 分地图 stage_skill_eras 持久化保存/重载恢复与 reset_save 安全清空；
## 4. LevelUpManager 局内 4 选 1 抽卡按当前地图年份池严格过滤（含 WEAPON_PURE R21 保底安全、切图即生效、超进化不受阻）；
## 5. LoadoutSelectScreen 分地图卡片年份徽章、技能年份池弹窗实时预览与 SaveManager 联动，以及既有 MODE_SELECT -> HEAT_SELECT 流程零回归；
## 6. CodexScreen 绝技/遗物页签年份筛选栏、[YYYY] 年份徽章展示与全图鉴总数兼容。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage16_year_skill_filter_tmp.json"
const _LOG_MODULE: String = "TestStage16YearFilter"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 16 分年份技能池与分地图配置自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode
	var prev_dur: RunConfig.RunDuration = RunConfig.selected_duration

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Catalog_46_Relics_MemeYear_And_Era_Population", _test_catalog_46_meme_years)
	await _run_case("RunConfig_PerMap_Era_Isolation_And_ToggleGuard", _test_run_config_per_map_isolation)
	await _run_case("SaveManager_StageSkillEras_Persist_Reload_Reset", _test_save_manager_persistence)
	await _run_case("LevelUpManager_Runtime_Draft_Filtering_And_StageSwitch", _test_level_up_draft_filtering)
	await _run_case("LoadoutSelectScreen_PerMap_Era_Popup_And_ModeHeatFlow", _test_loadout_per_map_era_ui)
	await _run_case("CodexScreen_Year_Filter_Bar_And_Year_Badges", _test_codex_year_filter_and_badges)

	SaveManager.set_save_path(prev_path, true)
	var abs_tmp: String = ProjectSettings.globalize_path(_TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	RunConfig.clear_all_stage_eras()
	RunConfig.clear_heat_affixes()
	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.set_duration(prev_dur)
	RunConfig.set_mode(prev_mode)
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	EnemyBase.clear_spatial_grid_cache()
	Log.info(_LOG_MODULE, "========== Stage 16 验收汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.clear_all_stage_eras()
	RunConfig.clear_heat_affixes()
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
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

func _test_catalog_46_meme_years() -> String:
	var paths: Array[String] = LevelUpManager.DEFAULT_RELIC_PATHS
	if paths.size() != 46:
		return "DEFAULT_RELIC_PATHS 数量预期 46，实际 %d" % paths.size()

	var all_eras: Array[StringName] = RunConfig.get_all_meme_era_ids()
	if all_eras.size() != 4:
		return "RunConfig.MEME_ERA_CATALOG 年份分池数量预期 4，实际 %d" % all_eras.size()
	for eid: StringName in all_eras:
		var info: Dictionary = RunConfig.get_meme_era_info(eid)
		if info.is_empty() or String(info.get("label", "")).is_empty() or String(info.get("year_range", "")).is_empty():
			return "年份分池 %s 元数据不完整: %s" % [String(eid), str(info)]
	if not RunConfig.get_meme_era_info(&"era_invalid_999").is_empty():
		return "无效 era_id 应返回空字典"

	var era_counts: Dictionary = {}
	for eid: StringName in all_eras:
		era_counts[eid] = 0

	var default_relics: Array[RelicData] = LevelUpManager.get_default_relics()
	if default_relics.size() != 46:
		return "LevelUpManager.get_default_relics() 数量预期 46，实际 %d" % default_relics.size()

	for path: String in paths:
		var res: Resource = ResourceLoader.load(path)
		if not (res is RelicData):
			return "资源加载失败或非 RelicData: %s" % path
		var r: RelicData = res as RelicData
		if r.meme_year <= 0 or r.meme_year < 1970 or r.meme_year > 2026:
			return "%s (%s) meme_year 非法: %d" % [path, String(r.id), r.meme_year]
		if not RunConfig.is_valid_meme_era(r.meme_era):
			return "%s (%s) meme_era 不在 MEME_ERA_CATALOG 中: '%s'" % [path, String(r.id), String(r.meme_era)]
		if r.meme_era == RunConfig.ERA_CLASSIC and r.meme_year > 2021:
			return "%s 年份 %d 与 era_classic (<=2021) 不一致" % [String(r.id), r.meme_year]
		if r.meme_era == RunConfig.ERA_2022_2023 and (r.meme_year < 2022 or r.meme_year > 2023):
			return "%s 年份 %d 与 era_2022_2023 不一致" % [String(r.id), r.meme_year]
		if r.meme_era == RunConfig.ERA_2024 and r.meme_year != 2024:
			return "%s 年份 %d 与 era_2024 不一致" % [String(r.id), r.meme_year]
		if r.meme_era == RunConfig.ERA_2025_2026 and (r.meme_year < 2025 or r.meme_year > 2026):
			return "%s 年份 %d 与 era_2025_2026 不一致" % [String(r.id), r.meme_year]
		era_counts[r.meme_era] = int(era_counts.get(r.meme_era, 0)) + 1

	var total_counted: int = 0
	for eid: StringName in all_eras:
		var cnt: int = int(era_counts.get(eid, 0))
		total_counted += cnt
		if cnt < 6:
			return "年份分池 %s 技能/遗物数量不足 6，实际 %d" % [String(eid), cnt]
		var cached_era_list: Array[RelicData] = LevelUpManager.get_relics_for_era(eid)
		if cached_era_list.size() != cnt:
			return "LevelUpManager.get_relics_for_era(%s) 返回 %d，与实际 %d 不符" % [String(eid), cached_era_list.size(), cnt]

	if total_counted != 46:
		return "4 个年份分池汇总总数预期 46，实际 %d" % total_counted
	if LevelUpManager.get_relics_for_era(&"").size() != 46:
		return "LevelUpManager.get_relics_for_era(&\"\") 应返回全量 46 项"
	return ""

func _test_run_config_per_map_isolation() -> String:
	var s1: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var s2: RunConfig.StageId = RunConfig.StageId.STAGE2_SERVER_ROOM
	var s3: RunConfig.StageId = RunConfig.StageId.STAGE3_NEW_YEAR_CITY

	# 默认状态：三张地图均为全年份开启
	for sid: RunConfig.StageId in [s1, s2, s3]:
		if not RunConfig.is_stage_all_eras_enabled(sid) or not RunConfig.get_stage_selected_eras(sid).is_empty():
			return "初始地图 %s 应为全年份开启" % RunConfig.get_stage_key(sid)
		if RunConfig.get_stage_era_summary(sid) != "全年份":
			return "初始地图 %s 摘要应为 '全年份'，实际 '%s'" % [RunConfig.get_stage_key(sid), RunConfig.get_stage_era_summary(sid)]

	# 分地图独立设置：Stage 1 仅 2025-2026，Stage 2 仅 classic，Stage 3 保持全年份
	var s1_eras: Array[StringName] = [RunConfig.ERA_2025_2026]
	var s2_eras: Array[StringName] = [RunConfig.ERA_CLASSIC]
	RunConfig.set_stage_selected_eras(s1, s1_eras)
	RunConfig.set_stage_selected_eras(s2, s2_eras)

	if RunConfig.get_stage_selected_eras(s1) != s1_eras or RunConfig.is_stage_all_eras_enabled(s1):
		return "Stage 1 年份池设置未生效"
	if not RunConfig.is_era_enabled_for_stage(s1, RunConfig.ERA_2025_2026) or RunConfig.is_era_enabled_for_stage(s1, RunConfig.ERA_CLASSIC):
		return "Stage 1 年份开关判断异常"
	if RunConfig.get_stage_selected_eras(s2) != s2_eras or RunConfig.is_stage_all_eras_enabled(s2):
		return "Stage 2 年份池设置未生效"
	if not RunConfig.is_era_enabled_for_stage(s2, RunConfig.ERA_CLASSIC) or RunConfig.is_era_enabled_for_stage(s2, RunConfig.ERA_2025_2026):
		return "Stage 2 年份开关判断异常"
	if not RunConfig.is_stage_all_eras_enabled(s3) or LevelUpManager.get_allowed_relics_for_stage(s3).size() != 46:
		return "Stage 3 应完全不受 Stage 1/2 设置影响，保持 46 项全年份"

	var s1_allowed: Array[RelicData] = LevelUpManager.get_allowed_relics_for_stage(s1)
	var s2_allowed: Array[RelicData] = LevelUpManager.get_allowed_relics_for_stage(s2)
	if s1_allowed.size() != LevelUpManager.get_relics_for_era(RunConfig.ERA_2025_2026).size():
		return "Stage 1 允许遗物数 (%d) 与 era_2025_2026 不符" % s1_allowed.size()
	if s2_allowed.size() != LevelUpManager.get_relics_for_era(RunConfig.ERA_CLASSIC).size():
		return "Stage 2 允许遗物数 (%d) 与 era_classic 不符" % s2_allowed.size()

	# toggle_stage_era 保护：不可取消最后一个激活年份
	var keep_on: bool = RunConfig.toggle_stage_era(s1, RunConfig.ERA_2025_2026)
	if not keep_on or RunConfig.get_stage_selected_eras(s1) != s1_eras:
		return "toggle_stage_era 禁止关闭最后一个激活年份失败"

	# 在 Stage 1 追加 2024，验证排序与摘要
	var added_2024: bool = RunConfig.toggle_stage_era(s1, RunConfig.ERA_2024)
	var s1_expected_two: Array[StringName] = [RunConfig.ERA_2024, RunConfig.ERA_2025_2026]
	if not added_2024 or RunConfig.get_stage_selected_eras(s1) != s1_expected_two:
		return "Stage 1 追加 era_2024 后列表或顺序异常: %s" % str(RunConfig.get_stage_selected_eras(s1))
	if RunConfig.get_stage_era_summary(s1) != "2024 · 2025–2026":
		return "Stage 1 组合摘要异常: '%s'" % RunConfig.get_stage_era_summary(s1)

	# 在全年份开启的 Stage 3 关闭 1 个年份 -> 保留另外 3 个；再开启该年份 -> 归一化回全年份
	var s3_off: bool = RunConfig.toggle_stage_era(s3, RunConfig.ERA_CLASSIC)
	if s3_off or RunConfig.is_stage_all_eras_enabled(s3) or RunConfig.get_stage_selected_eras(s3).size() != 3:
		return "Stage 3 从全年份关闭 1 个年份后应保留其余 3 个年份"
	var s3_back_on: bool = RunConfig.toggle_stage_era(s3, RunConfig.ERA_CLASSIC)
	if not s3_back_on or not RunConfig.is_stage_all_eras_enabled(s3):
		return "Stage 3 重新勾选第 4 个年份后应归一化回全年份开启"

	# 未标定 meme_era 的通用遗物在任意受限地图下均允许，null 返回 false
	var untagged: RelicData = RelicData.new()
	untagged.id = &"TEST_UNTAGGED"
	untagged.meme_era = &""
	if not RunConfig.is_relic_allowed_for_stage(untagged, s1):
		return "未标定 meme_era 的遗物应在受限地图下保持允许"
	if RunConfig.is_relic_allowed_for_stage(null, s1):
		return "null RelicData 不应被允许"

	# 单地图重置不影响其他地图
	RunConfig.reset_stage_eras(s1)
	if not RunConfig.is_stage_all_eras_enabled(s1) or RunConfig.get_stage_selected_eras(s2) != s2_eras:
		return "reset_stage_eras(Stage 1) 不应影响 Stage 2 配置"
	return ""

func _test_save_manager_persistence() -> String:
	var s1: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var s2: RunConfig.StageId = RunConfig.StageId.STAGE2_SERVER_ROOM
	var s3: RunConfig.StageId = RunConfig.StageId.STAGE3_NEW_YEAR_CITY

	var s1_want: Array[StringName] = [RunConfig.ERA_2024, RunConfig.ERA_2025_2026]
	var s2_want: Array[StringName] = [RunConfig.ERA_CLASSIC]
	SaveManager.set_stage_skill_eras(s1, s1_want, true)
	SaveManager.set_stage_skill_eras(s2, s2_want, true)

	# 校验磁盘 JSON 内容结构
	var raw_json: String = FileAccess.get_file_as_string(_TMP_SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		return "存档 JSON 解析失败"
	var data: Dictionary = parsed as Dictionary
	var saved_map_var: Variant = data.get("stage_skill_eras", null)
	if not (saved_map_var is Dictionary):
		return "存档 JSON 缺少 stage_skill_eras 字典"
	var saved_map: Dictionary = saved_map_var as Dictionary
	if not saved_map.has(RunConfig.STAGE_KEY_OFFICE) or not saved_map.has(RunConfig.STAGE_KEY_SERVER) or saved_map.has(RunConfig.STAGE_KEY_NEW_YEAR):
		return "存档 JSON stage_skill_eras 键值异常: %s" % str(saved_map)

	# 清空内存后重载存档，验证精准恢复
	RunConfig.clear_all_stage_eras()
	if not RunConfig.is_stage_all_eras_enabled(s1) or not RunConfig.is_stage_all_eras_enabled(s2):
		return "内存清空后 RunConfig 应为全年份"
	var loaded: bool = SaveManager.load_save()
	if not loaded:
		return "SaveManager.load_save() 返回 false"
	if SaveManager.get_stage_skill_eras(s1) != s1_want or RunConfig.get_stage_selected_eras(s1) != s1_want:
		return "重载后 Stage 1 stage_skill_eras 恢复失败: %s" % str(RunConfig.get_stage_selected_eras(s1))
	if SaveManager.get_stage_skill_eras(s2) != s2_want or RunConfig.get_stage_selected_eras(s2) != s2_want:
		return "重载后 Stage 2 stage_skill_eras 恢复失败: %s" % str(RunConfig.get_stage_selected_eras(s2))
	if not RunConfig.is_stage_all_eras_enabled(s3):
		return "重载后 Stage 3 应仍为全年份开启"

	# reset_save(true) 应安全清空内存与磁盘中的分地图年份池
	SaveManager.reset_save(true)
	if not SaveManager.stage_skill_eras.is_empty() or not RunConfig.stage_skill_eras.is_empty():
		return "reset_save 后 stage_skill_eras 未清空"
	SaveManager.load_save()
	for sid: RunConfig.StageId in [s1, s2, s3]:
		if not RunConfig.is_stage_all_eras_enabled(sid):
			return "reset_save 后重载，地图 %s 应恢复全年份开启" % RunConfig.get_stage_key(sid)
	return ""

func _test_level_up_draft_filtering() -> String:
	var s1: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var s2: RunConfig.StageId = RunConfig.StageId.STAGE2_SERVER_ROOM

	var s1_only: Array[StringName] = [RunConfig.ERA_2025_2026]
	var s2_only: Array[StringName] = [RunConfig.ERA_CLASSIC]
	RunConfig.set_stage_selected_eras(s1, s1_only)
	RunConfig.set_stage_selected_eras(s2, s2_only)
	RunConfig.selected_stage = s1

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	lum.set_rng_seed(20261601)

	# 1. Stage 1（仅 era_2025_2026）：连续 20 次 4 选 1 抽卡绝不出现其他年份遗物/技能
	var s1_relic_draws: int = 0
	for roll_i: int in range(20):
		var picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		if picks.size() != 4:
			await _dispose_node(arena)
			return "Stage 1 第 %d 次抽卡返回张数=%d（预期 4）" % [roll_i, picks.size()]
		var uniq: Dictionary = {}
		for card: LevelUpManager.DraftCard in picks:
			if card == null or card.id == &"" or uniq.has(card.id):
				await _dispose_node(arena)
				return "Stage 1 第 %d 次抽卡存在空卡或重复卡: %s" % [roll_i, String(card.id) if card != null else "null"]
			uniq[card.id] = true
			if card.kind == LevelUpManager.CardKind.RELIC:
				if card.relic_data == null or card.relic_data.meme_era != RunConfig.ERA_2025_2026:
					var bad_id: String = String(card.id)
					var bad_era: String = String(card.relic_data.meme_era) if card.relic_data != null else "null"
					await _dispose_node(arena)
					return "Stage 1 抽卡越界抽出非 era_2025_2026 遗物: %s (era=%s)" % [bad_id, bad_era]
				s1_relic_draws += 1
	if s1_relic_draws <= 0:
		await _dispose_node(arena)
		return "Stage 1 20 次抽卡未抽到任何 era_2025_2026 技能/遗物"

	# 2. WEAPON_PURE 模式下 R21（era_classic）被 Stage 1 年份池排除时，R21 保底绝不可越界塞入
	RunConfig.set_gameplay_mode(RunConfig.GameplayMode.WEAPON_PURE)
	for wp_roll: int in range(10):
		var wp_picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		if wp_picks.size() != 4:
			await _dispose_node(arena)
			return "WEAPON_PURE 受限抽卡第 %d 次张数异常: %d" % [wp_roll, wp_picks.size()]
		for card: LevelUpManager.DraftCard in wp_picks:
			if card.kind == LevelUpManager.CardKind.RELIC and (card.relic_data == null or card.relic_data.meme_era != RunConfig.ERA_2025_2026):
				var leak_id: String = String(card.id)
				await _dispose_node(arena)
				return "WEAPON_PURE 模式下越界抽出非 era_2025_2026 遗物（含 R21 保底泄漏）: %s" % leak_id
	RunConfig.set_gameplay_mode(RunConfig.GameplayMode.NORMAL)

	# 3. 切至 Stage 2（仅 era_classic）：立刻生效并只抽 era_classic 遗物/技能
	RunConfig.selected_stage = s2
	var s2_relic_draws: int = 0
	for roll_j: int in range(20):
		var picks2: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		if picks2.size() != 4:
			await _dispose_node(arena)
			return "Stage 2 第 %d 次抽卡返回张数=%d（预期 4）" % [roll_j, picks2.size()]
		var uniq2: Dictionary = {}
		for card: LevelUpManager.DraftCard in picks2:
			if card == null or card.id == &"" or uniq2.has(card.id):
				await _dispose_node(arena)
				return "Stage 2 第 %d 次抽卡存在空卡或重复卡" % roll_j
			uniq2[card.id] = true
			if card.kind == LevelUpManager.CardKind.RELIC:
				if card.relic_data == null or card.relic_data.meme_era != RunConfig.ERA_CLASSIC:
					var bad_id2: String = String(card.id)
					var bad_era2: String = String(card.relic_data.meme_era) if card.relic_data != null else "null"
					await _dispose_node(arena)
					return "切换 Stage 2 后越界抽出非 era_classic 遗物: %s (era=%s)" % [bad_id2, bad_era2]
				s2_relic_draws += 1
	if s2_relic_draws <= 0:
		await _dispose_node(arena)
		return "Stage 2 20 次抽卡未抽到任何 era_classic 技能/遗物"

	# 4. 武器超进化卡不受年份分池阻断（Stage 1 仅 era_2025_2026，W01 Lv.5 + R07 仍正常弹出 W01_EVO）
	RunConfig.selected_stage = s1
	var w01_res: WeaponData = ResourceLoader.load("res://data/weapons/res_wpn_w01_katana.tres") as WeaponData
	for _u: int in range(5):
		wc.upgrade_or_add_weapon(w01_res)
	lum.grant_relic_by_id(&"R07")
	var evo_picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var saw_w01_evo: bool = false
	for ec: LevelUpManager.DraftCard in evo_picks:
		if ec.kind == LevelUpManager.CardKind.EVOLUTION and ec.id == &"W01_EVO":
			saw_w01_evo = true
			break
	await _dispose_node(arena)
	if not saw_w01_evo:
		return "年份分池过滤不应阻断满级武器超进化卡 W01_EVO"
	return ""

func _test_loadout_per_map_era_ui() -> String:
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_SERVER, false)
	var s1: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var s2: RunConfig.StageId = RunConfig.StageId.STAGE2_SERVER_ROOM
	var s3: RunConfig.StageId = RunConfig.StageId.STAGE3_NEW_YEAR_CITY

	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout(LoadoutSelectScreen.SelectStep.STAGE)
	await get_tree().process_frame

	# 1. 初始 3 地图徽章均为全年份 46 技能
	var init_b1: String = ls.get_stage_era_badge_text(int(s1))
	if not init_b1.contains("全年份") or not init_b1.contains("46"):
		await _dispose_node(ls)
		return "Stage 1 初始年份徽章异常: '%s'" % init_b1

	# 2. 点击「🗓 本地图技能年份池」打开弹窗并检查实时预览数
	var era_btn: Button = ls.get_stage_era_button()
	if era_btn == null:
		await _dispose_node(ls)
		return "LoadoutSelectScreen 缺少 StageEraPoolButton"
	era_btn.pressed.emit()
	if not ls.is_era_popup_open() or ls.get_popup_stage() != LoadoutSelectScreen.PopupStage.ERA_SELECT:
		await _dispose_node(ls)
		return "点击年份池按钮后未进入 PopupStage.ERA_SELECT"
	if ls.get_era_preview_card_count() != 46:
		var c0: int = ls.get_era_preview_card_count()
		await _dispose_node(ls)
		return "全年份弹窗实时预览卡片数预期 46，实际 %d" % c0

	# 3. 通过年份开关按钮关闭 era_classic（预期 46 - 13 = 33），并验证 SaveManager 立即同步
	var classic_toggle: Button = ls.get_era_toggle_button(RunConfig.ERA_CLASSIC)
	if classic_toggle == null:
		await _dispose_node(ls)
		return "年份池弹窗缺少 era_classic 切换按钮"
	var expected_after_off_classic: int = 46 - LevelUpManager.get_relics_for_era(RunConfig.ERA_CLASSIC).size()
	classic_toggle.pressed.emit()
	if ls.get_era_preview_card_count() != expected_after_off_classic:
		var c1: int = ls.get_era_preview_card_count()
		await _dispose_node(ls)
		return "关闭 era_classic 后实时预览卡片数预期 %d，实际 %d" % [expected_after_off_classic, c1]
	if SaveManager.get_stage_skill_eras(s1).size() != 3:
		await _dispose_node(ls)
		return "关闭 era_classic 后 SaveManager 未同步 3 个启用年份"

	# 4. 切换 Stage 1 为单年份 era_2025_2026，验证预览数、徽章与最后 1 个年份不可取消保底
	ls.select_single_preview_stage_era(RunConfig.ERA_2025_2026)
	var cnt_2526: int = LevelUpManager.get_relics_for_era(RunConfig.ERA_2025_2026).size()
	if ls.get_era_preview_card_count() != cnt_2526:
		var c2: int = ls.get_era_preview_card_count()
		await _dispose_node(ls)
		return "Stage 1 仅选 era_2025_2026 后预览数预期 %d，实际 %d" % [cnt_2526, c2]
	var toggle_2526: Button = ls.get_era_toggle_button(RunConfig.ERA_2025_2026)
	if toggle_2526 == null:
		await _dispose_node(ls)
		return "年份池弹窗缺少 era_2025_2026 切换按钮"
	toggle_2526.pressed.emit()
	if ls.get_era_preview_card_count() != cnt_2526 or not RunConfig.is_era_enabled_for_stage(s1, RunConfig.ERA_2025_2026):
		await _dispose_node(ls)
		return "弹窗尝试取消唯一激活年份时未触发保底"
	var s1_badge_after: String = ls.get_stage_era_badge_text(int(s1))
	if not s1_badge_after.contains("2025–2026") or not s1_badge_after.contains("%d" % cnt_2526):
		await _dispose_node(ls)
		return "Stage 1 徽章未实时更新: '%s'" % s1_badge_after

	# 5. 关闭弹窗 -> 切换至 Stage 2 -> 验证地图徽章独立，并为 Stage 2 单独设置 era_classic
	ls.close_era_popup()
	if ls.is_era_popup_open() or ls.get_popup_stage() != LoadoutSelectScreen.PopupStage.NONE:
		await _dispose_node(ls)
		return "close_era_popup() 未恢复至 PopupStage.NONE"
	ls.focus_stage(s2, true)
	var s2_badge_before: String = ls.get_stage_era_badge_text(int(s2))
	if not s2_badge_before.contains("全年份") or not s2_badge_before.contains("46"):
		await _dispose_node(ls)
		return "切换至 Stage 2 后其年份徽章被 Stage 1 污染: '%s'" % s2_badge_before

	ls.open_era_popup()
	ls.select_single_preview_stage_era(RunConfig.ERA_CLASSIC)
	var cnt_classic: int = LevelUpManager.get_relics_for_era(RunConfig.ERA_CLASSIC).size()
	if ls.get_era_preview_card_count() != cnt_classic:
		var c3: int = ls.get_era_preview_card_count()
		await _dispose_node(ls)
		return "Stage 2 仅选 era_classic 后预览数预期 %d，实际 %d" % [cnt_classic, c3]
	ls.close_era_popup()

	# 三图隔离终验：Stage 1=2025-2026 / Stage 2=<=2021 / Stage 3=全年份
	var b1_final: String = ls.get_stage_era_badge_text(int(s1))
	var b2_final: String = ls.get_stage_era_badge_text(int(s2))
	var b3_final: String = ls.get_stage_era_badge_text(int(s3))
	if not b1_final.contains("2025–2026") or not b2_final.contains("≤2021") or not b3_final.contains("全年份"):
		await _dispose_node(ls)
		return "三图独立年份徽章异常: s1='%s' s2='%s' s3='%s'" % [b1_final, b2_final, b3_final]

	# 6. 验证既有 MODE_SELECT -> HEAT_SELECT 主流程 100% 完好
	var confirm_btn: Button = ls.get_stage_confirm_button()
	var next_btn: Button = ls.get_mode_next_button()
	if confirm_btn == null or next_btn == null:
		await _dispose_node(ls)
		return "缺少既有确认选图或模式弹窗下一步按钮"
	confirm_btn.pressed.emit()
	var mode_ok: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.MODE_SELECT
	next_btn.pressed.emit()
	var heat_ok: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.HEAT_SELECT
	ls.close_popups()
	var closed_ok: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.NONE
	await _dispose_node(ls)

	if not mode_ok or not heat_ok or not closed_ok:
		return "既有 MODE_SELECT -> HEAT_SELECT 弹窗流回归失败 (mode=%s, heat=%s, closed=%s)" % [str(mode_ok), str(heat_ok), str(closed_ok)]
	return ""

func _test_codex_year_filter_and_badges() -> String:
	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	codex.show_codex(CodexScreen.TabKind.WEAPONS)
	await get_tree().process_frame

	if codex.is_era_filter_bar_visible():
		await _dispose_node(codex)
		return "WEAPONS 页签不应显示年份筛选栏"

	codex.select_tab(CodexScreen.TabKind.ENEMIES)
	if codex.is_era_filter_bar_visible():
		await _dispose_node(codex)
		return "ENEMIES 页签不应显示年份筛选栏"

	# 1. SKILLS 页签年份筛选栏与 [YYYY] 徽章校验
	codex.select_tab(CodexScreen.TabKind.SKILLS)
	if not codex.is_era_filter_bar_visible() or codex.get_selected_era_filter() != &"":
		await _dispose_node(codex)
		return "SKILLS 页签应显示年份筛选栏且默认选中全部"

	var full_skill_total: int = codex.get_skill_catalog_count()
	if full_skill_total < 26 or codex.get_displayed_entry_count() != full_skill_total:
		await _dispose_node(codex)
		return "SKILLS 全量展示数量异常 (catalog=%d, displayed=%d)" % [full_skill_total, codex.get_displayed_entry_count()]

	var btn_all: Button = codex.get_era_filter_button(&"")
	var btn_2526: Button = codex.get_era_filter_button(RunConfig.ERA_2025_2026)
	var btn_classic: Button = codex.get_era_filter_button(RunConfig.ERA_CLASSIC)
	if btn_all == null or btn_2526 == null or btn_classic == null:
		await _dispose_node(codex)
		return "CodexScreen 年份筛选按钮缺失"

	var expected_skills_2526: int = 0
	for r: RelicData in LevelUpManager.get_relics_for_era(RunConfig.ERA_2025_2026):
		if String(r.id).begins_with("S"):
			expected_skills_2526 += 1
	btn_2526.pressed.emit()
	if codex.get_selected_era_filter() != RunConfig.ERA_2025_2026:
		await _dispose_node(codex)
		return "点击 2025-2026 筛选按钮未更新选中态"
	if codex.get_displayed_entry_count() != expected_skills_2526:
		var got_s: int = codex.get_displayed_entry_count()
		await _dispose_node(codex)
		return "SKILLS 筛选 era_2025_2026 后卡片数预期 %d，实际 %d" % [expected_skills_2526, got_s]
	if codex.get_skill_catalog_count() != full_skill_total:
		await _dispose_node(codex)
		return "年份筛选不应改变 get_skill_catalog_count() 全量返回值"

	for card_node: Node in codex.content_grid.get_children():
		var yr: int = _extract_year_badge_from_node(card_node)
		if yr != 2025 and yr != 2026:
			await _dispose_node(codex)
			return "SKILLS 2025-2026 筛选卡片缺少合法 [2025]/[2026] 年份徽章 (got=%d)" % yr

	# 2. RELICS 页签年份筛选栏与 [YYYY] 徽章校验
	codex.select_tab(CodexScreen.TabKind.RELICS)
	if not codex.is_era_filter_bar_visible():
		await _dispose_node(codex)
		return "RELICS 页签应显示年份筛选栏"

	var full_relic_total: int = codex.get_relic_catalog_count()
	var full_passive_total: int = codex.get_passive_relic_catalog_count()
	var expected_passive_classic: int = 0
	for r2: RelicData in LevelUpManager.get_relics_for_era(RunConfig.ERA_CLASSIC):
		if not String(r2.id).begins_with("S"):
			expected_passive_classic += 1

	btn_classic.pressed.emit()
	if codex.get_displayed_entry_count() != expected_passive_classic:
		var got_r: int = codex.get_displayed_entry_count()
		await _dispose_node(codex)
		return "RELICS 筛选 era_classic 后卡片数预期 %d，实际 %d" % [expected_passive_classic, got_r]
	if codex.get_relic_catalog_count() != full_relic_total or codex.get_passive_relic_catalog_count() != full_passive_total:
		await _dispose_node(codex)
		return "年份筛选不应改变遗物全量图鉴总数"

	for card_node2: Node in codex.content_grid.get_children():
		var yr2: int = _extract_year_badge_from_node(card_node2)
		if yr2 <= 0 or yr2 > 2021:
			await _dispose_node(codex)
			return "RELICS era_classic 筛选卡片缺少合法 [<=2021] 年份徽章 (got=%d)" % yr2

	btn_all.pressed.emit()
	if codex.get_displayed_entry_count() != full_passive_total:
		var got_all: int = codex.get_displayed_entry_count()
		await _dispose_node(codex)
		return "切回全部筛选后 RELICS 展示数预期 %d，实际 %d" % [full_passive_total, got_all]

	await _dispose_node(codex)
	return ""

func _extract_year_badge_from_node(root: Node) -> int:
	if root is Label:
		var t: String = (root as Label).text.strip_edges()
		if t.length() == 6 and t.begins_with("[") and t.ends_with("]"):
			var inner: String = t.substr(1, 4)
			if inner.is_valid_int():
				return int(inner)
	for child: Node in root.get_children():
		var found: int = _extract_year_badge_from_node(child)
		if found > 0:
			return found
	return 0

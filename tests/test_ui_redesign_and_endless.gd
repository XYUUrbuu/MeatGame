extends Node
## 主界面 & 出击选择界面赛博视觉重构 + 结算武器 DPS 输出战报 + 无尽加班模式自动化验收套件（4 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_ui_redesign_endless.json"
const _LOG_MODULE: String = "TestUIRedesignEndless"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 UI 视觉重构 / DPS 战报 / 无尽加班模式验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("MainMenu_Redesign_And_Character_Cycling", _test_main_menu_redesign)
	_run_case("LoadoutSelect_Arcade_Layout_And_Launch", _test_loadout_arcade_layout)
	_run_case("RunState_Damage_Tracking_And_DPS_Report", _test_dps_tracking_and_report)
	_run_case("Endless_Overtime_Spawning_And_Scaling", _test_endless_overtime_mode)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	TimeManager.reset()
	DamagePipeline.reset()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	TimeManager.reset()
	DamagePipeline.reset()
	var t0: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.3f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s" % [label, err])

func _cleanup_tmp_file() -> void:
	var abs_p: String = ProjectSettings.globalize_path(_TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)

func _has_custom_stylebox(btn: Button) -> bool:
	if btn == null:
		return false
	if not btn.has_theme_stylebox_override(&"normal"):
		return false
	return btn.get_theme_stylebox(&"normal") is StyleBoxFlat

func _test_main_menu_redesign() -> String:
	SaveManager.add_gold(200)
	SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUAN, 80)

	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(mm)

	var styled_ok: bool = (
		_has_custom_stylebox(mm.start_button)
		and _has_custom_stylebox(mm.shop_button)
		and _has_custom_stylebox(mm.codex_button)
		and _has_custom_stylebox(mm.settings_button)
		and _has_custom_stylebox(mm.quit_button)
	)
	var mascot_ok: bool = mm.mascot_rect != null and mm.mascot_rect.texture != null
	var initial_name: String = mm.char_name_label.text
	var cycled_id: RunConfig.CharacterId = mm.cycle_preview_character(1)
	var cycled_name: String = mm.char_name_label.text
	var career_text: String = mm.career_summary_label.text
	mm.free()

	if not styled_ok:
		return "MainMenu 按钮未正确应用 CyberUITheme 自定义 StyleBoxFlat"
	if not mascot_ok:
		return "MainMenu 右侧全息展台角色立绘缺失"
	if initial_name != "蝴蝶忍" or cycled_id != RunConfig.CharacterId.JUAN_AQIANG or cycled_name != "波奇":
		return "MainMenu 角色快速切换异常 (init=%s, cycled=%d/%s)" % [initial_name, int(cycled_id), cycled_name]
	if not career_text.contains("120"):
		return "MainMenu 生涯胶囊栏未显示当前金币余额 120 (text=%s)" % career_text
	return ""

func _test_loadout_arcade_layout() -> String:
	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout()

	var char_cnt: int = ls.get_character_card_count()
	var stage_cnt: int = ls.get_stage_card_count()
	var styles_ok: bool = (
		_has_custom_stylebox(ls.launch_button)
		and _has_custom_stylebox(ls.close_button)
		and _has_custom_stylebox(ls.mode_quick_button)
		and _has_custom_stylebox(ls.mode_standard_button)
	)

	ls.focus_character(RunConfig.CharacterId.CYBER_MONK)
	var preview_hoshino: bool = (
		ls.get_preview_character() == RunConfig.CharacterId.CYBER_MONK
		and ls.focus_name_label.text == "星野"
	)

	# 切换节奏模式分段开关
	ls.mode_standard_button.pressed.emit()
	var switched_std: bool = RunConfig.selected_mode == RunConfig.StageMode.STANDARD_10M
	ls.mode_quick_button.pressed.emit()
	var switched_quick: bool = RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M

	# 验证点击立即出击信号发射且不会选中未解锁角色
	var launched_flag: Array[bool] = [false]
	ls.launch_requested.connect(func() -> void: launched_flag[0] = true)
	ls.launch_button.pressed.emit()
	var final_char: RunConfig.CharacterId = RunConfig.selected_character
	ls.free()

	if char_cnt < 3 or stage_cnt < 2:
		return "LoadoutSelectScreen 角色/关卡数量错误 (%d / %d)" % [char_cnt, stage_cnt]
	if not styles_ok:
		return "LoadoutSelectScreen 按钮未全部应用 CyberUITheme 样式"
	if not preview_hoshino:
		return "LoadoutSelectScreen 聚焦预览未解锁角色信息未同步更新"
	if not switched_std or not switched_quick:
		return "LoadoutSelectScreen 对局节奏分段开关切换失败"
	if not launched_flag[0] or final_char != RunConfig.CharacterId.LIN_JIABAN:
		return "立即出击信号未发射或未回退到已解锁角色 (launched=%s, char=%d)" % [str(launched_flag[0]), int(final_char)]
	return ""

func _test_dps_tracking_and_report() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var dummy: Node2D = Node2D.new()
	arena.add_child(dummy)

	# 经 DamagePipeline 结算多武器与奥义伤害（含 W01 派生剑气归并）
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"W01", 120.0, 0.0), dummy, 1.0, 1.0)
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"W01_sword_wave", 80.0, 0.0), dummy, 1.0, 1.0)
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"W02", 350.0, 0.0), dummy, 1.0, 1.0)
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"ULT_LIN_JIABAN", 500.0, 0.0), dummy, 1.0, 1.0)
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"W02_EVO", 90.0, 0.0), dummy, 1.0, 1.0)
	DamagePipeline.process_damage(DamagePipeline.create_primary_context(&"S24_DAYUN_TRUCK", 40.0, 0.0), dummy, 1.0, 1.0)

	var top4: Array[Dictionary] = rs.get_top_damage_sources(4)
	var w01_total: float = float(rs.damage_by_source.get(&"W01", 0.0))
	var first_sid: StringName = top4[0].get("source_id", &"") as StringName if top4.size() >= 1 else &""
	var second_sid: StringName = top4[1].get("source_id", &"") as StringName if top4.size() >= 2 else &""
	var third_sid: StringName = top4[2].get("source_id", &"") as StringName if top4.size() >= 3 else &""

	result_screen.show_result(true, rs, 25, 2, "FINAL", true, 100.0)
	var rendered_rows: int = result_screen.get_displayed_dps_row_count()
	var endless_btn_vis: bool = result_screen.endless_button.visible
	result_screen.hide_result()
	arena.free()

	if not is_equal_approx(w01_total, 200.0):
		return "W01 与 W01_sword_wave 伤害归并异常，期望 200.0 实际 %.1f" % w01_total
	if top4.size() != 4 or first_sid != &"ULT_LIN_JIABAN" or second_sid != &"W02" or third_sid != &"W01":
		return "TOP 4 排序异常 (size=%d, order=%s/%s/%s)" % [top4.size(), String(first_sid), String(second_sid), String(third_sid)]
	if rendered_rows != 4:
		return "RunResultScreen 输出战报应渲染 4 行伤害条，实际 %d" % rendered_rows
	if not endless_btn_vis:
		return "Boss 击破胜利结算界面应展示『自愿加班·进入无尽模式』按钮"
	return ""

func _test_endless_overtime_mode() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var enemies_node: Node2D = arena.get_node("EnemiesContainer") as Node2D
	wd.set_rng_seed(2026)

	# 1. 召唤并击杀一关 Boss -> 验证旧契约（胜利结算弹出）+ 新无尽入口按钮可见
	var boss: EnemyBase = wd.force_spawn_boss()
	if boss == null:
		arena.free()
		return "未能召唤终局 Boss"
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", boss.max_hp + 500.0, 0.0)
	DamagePipeline.process_damage(kill_ctx, boss, 1.0, 1.0)
	if not result_screen.is_open() or not result_screen.was_victory() or not result_screen.endless_button.visible:
		arena.free()
		return "击杀 Boss 后胜利结算或无尽按钮状态异常"

	# 2. 点击「自愿加班 · 进入无尽模式」
	result_screen.trigger_endless()
	var closed_ok: bool = not result_screen.is_open()
	var endless_on: bool = wd.is_endless_mode()
	var scale_resumed: bool = is_equal_approx(TimeManager.combat_scale, 1.0)
	hud.refresh_status()
	var hud_title_m1: String = hud.get_stage_title_text()

	var m1_hp: float = wd.get_endless_hp_multiplier()
	var m1_budget: float = wd.get_endless_budget_multiplier()
	var m1_gold: float = wd.get_endless_gold_multiplier()

	# 3. 推进无尽第 1 分钟刷怪
	var spawned_m1: int = 0
	for _i: int in range(5):
		spawned_m1 += wd.step_director(2.0)

	# 清理旧怪并跨过 60 秒进入第 2 分钟与第 3 分钟，检验倍率严格递增与新怪血量膨胀
	for child: Node in enemies_node.get_children():
		child.free()
	var tier_signals: Array[int] = []
	wd.endless_tier_changed.connect(func(min_idx: int, _mult: float) -> void: tier_signals.append(min_idx))

	wd.step_director(55.0) # 累计 65s -> 第 2 分钟
	var min_after_65: int = wd.get_endless_minute()
	var m2_hp: float = wd.get_endless_hp_multiplier()
	var m2_budget: float = wd.get_endless_budget_multiplier()
	var m2_gold: float = wd.get_endless_gold_multiplier()
	var spawned_m2: int = wd.step_director(2.0)

	var sample_enemy: EnemyBase = null
	for child: Node in enemies_node.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			sample_enemy = child as EnemyBase
			break
	var scaled_hp_ok: bool = false
	if sample_enemy != null and sample_enemy.enemy_data != null:
		scaled_hp_ok = sample_enemy.max_hp > sample_enemy.enemy_data.max_hp * 1.35

	wd.step_director(60.0) # 累计 127s -> 第 3 分钟
	var min_after_127: int = wd.get_endless_minute()
	var m3_hp: float = wd.get_endless_hp_multiplier()
	hud.refresh_status()
	var hud_title_m3: String = hud.get_stage_title_text()
	arena.free()

	if not closed_ok or not endless_on or not scale_resumed:
		return "进入无尽模式状态异常 (closed=%s, endless=%s, scale_ok=%s)" % [str(closed_ok), str(endless_on), str(scale_resumed)]
	if not hud_title_m1.contains("无尽加班") or not hud_title_m3.contains("第 3 分钟"):
		return "CombatHUD 顶部无尽进度条文案异常 (m1=%s, m3=%s)" % [hud_title_m1, hud_title_m3]
	if spawned_m1 <= 0 or spawned_m2 <= 0:
		return "无尽加班模式未持续刷怪 (m1=%d, m2=%d)" % [spawned_m1, spawned_m2]
	if min_after_65 != 2 or min_after_127 != 3 or not tier_signals.has(2) or not tier_signals.has(3):
		return "无尽模式分钟递进异常 (min65=%d, min127=%d, signals=%s)" % [min_after_65, min_after_127, str(tier_signals)]
	if not (m1_hp < m2_hp and m2_hp < m3_hp and (m3_hp - m2_hp) > (m2_hp - m1_hp) and m1_budget < m2_budget and m1_gold < m2_gold):
		return "无尽模式每分钟倍率未严格加速递增 (hp=%.2f/%.2f/%.2f)" % [m1_hp, m2_hp, m3_hp]
	if not scaled_hp_ok:
		return "无尽第 2 分钟刷出敌怪血量未按倍率正确缩放"
	return ""

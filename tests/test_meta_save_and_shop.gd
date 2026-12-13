extends Node
## 局外持久化存档、职场天赋商店、结算入账与通用设置面板自动化验收测试（5 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _PAUSE_MENU_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
const _TMP_SAVE_PATH: String = "user://test_meta_save_isolated.json"
const _LOG_MODULE: String = "TestMetaSaveAndShop"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行局外存档、天赋商店与设置面板验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("Save_ReadWrite_Persistence", _test_save_readwrite)
	_run_case("Buy_Upgrade_Cost_And_MaxCap", _test_buy_and_max_cap)
	_run_case("Refund_All_Upgrades_FullReturn", _test_refund_all)
	_run_case("Arena_Applies_Meta_Stat_Bonuses", _test_arena_meta_bonuses)
	_run_case("RunResult_Credits_Gold_And_UI_Sync", _test_result_credit_and_ui)

	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	TimeManager.reset()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	TimeManager.reset()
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

func _test_save_readwrite() -> String:
	SaveManager.add_gold(320)
	if not SaveManager.try_buy_upgrade("hp"):
		return "初始购买 hp 天赋失败"
	SaveManager.record_run_result(80, 42, 125.5, true)
	SaveManager.set_bgm_volume(0.35, true)
	SaveManager.set_sfx_volume(0.60, true)
	SaveManager.set_muted(true, true)
	SaveManager.set_fullscreen(true, true)

	var expected_gold: int = SaveManager.total_gold
	var reloaded: bool = SaveManager.load_save()
	if not reloaded:
		return "SaveManager.load_save() 从临时文件重载失败"
	if SaveManager.total_gold != expected_gold:
		return "重载后总金币不一致: %d != %d" % [SaveManager.total_gold, expected_gold]
	if SaveManager.get_upgrade_level("hp") != 1:
		return "重载后 hp 天赋等级应为 1，实际 %d" % SaveManager.get_upgrade_level("hp")
	if SaveManager.runs_played != 1 or SaveManager.boss_kills != 1 or SaveManager.total_kills != 42:
		return "重载后生涯统计异常"
	if not is_equal_approx(SaveManager.best_elapsed_sec, 125.5):
		return "重载后最长存活时间异常: %.2f" % SaveManager.best_elapsed_sec
	if not is_equal_approx(SaveManager.bgm_volume, 0.35) or not is_equal_approx(SaveManager.sfx_volume, 0.60):
		return "重载后音量设置异常"
	if not SaveManager.muted or not SaveManager.fullscreen:
		return "重载后静音/全屏设置未持久化"
	if not AudioManager.muted or not is_equal_approx(AudioManager.bgm_volume_linear, 0.35):
		return "重载后设置未同步驱动 AudioManager"
	return ""

func _test_buy_and_max_cap() -> String:
	var c0: int = SaveManager.get_upgrade_cost("damage")
	if c0 <= 0:
		return "damage 初始费用应大于 0"
	SaveManager.add_gold(c0 - 1)
	if SaveManager.try_buy_upgrade("damage"):
		return "金币不足时不应允许购买天赋"

	SaveManager.add_gold(2000)
	var prev_cost: int = 0
	for expected_lv: int in range(1, SaveManager.MAX_UPGRADE_LEVEL + 1):
		var cur_cost: int = SaveManager.get_upgrade_cost("damage")
		if cur_cost <= prev_cost:
			return "Lv.%d 费用未严格递增 (%d <= %d)" % [expected_lv, cur_cost, prev_cost]
		prev_cost = cur_cost
		var gold_before: int = SaveManager.total_gold
		if not SaveManager.try_buy_upgrade("damage"):
			return "金币充足时升至 Lv.%d 失败" % expected_lv
		if SaveManager.total_gold != gold_before - cur_cost:
			return "购买扣费金额不准确"
		if SaveManager.get_upgrade_level("damage") != expected_lv:
			return "购买后等级异常"

	if SaveManager.get_upgrade_cost("damage") != -1:
		return "满级后 get_upgrade_cost 应返回 -1"
	if SaveManager.try_buy_upgrade("damage"):
		return "满级 Lv.5 后必须拦截继续购买"
	return ""

func _test_refund_all() -> String:
	SaveManager.add_gold(1000)
	var ok1: bool = SaveManager.try_buy_upgrade("hp")
	var ok2: bool = SaveManager.try_buy_upgrade("hp")
	var ok3: bool = SaveManager.try_buy_upgrade("speed")
	var ok4: bool = SaveManager.try_buy_upgrade("greed")
	if not (ok1 and ok2 and ok3 and ok4):
		return "洗点前批量购买天赋失败"

	var invested: int = SaveManager.get_total_invested_gold()
	if invested <= 0 or SaveManager.total_gold + invested != 1000:
		return "累计投入与剩余余额之和不守恒 (%d + %d != 1000)" % [SaveManager.total_gold, invested]

	var refunded: int = SaveManager.refund_all_upgrades()
	if refunded != invested:
		return "洗点退款额应等于累计投入 (%d != %d)" % [refunded, invested]
	if SaveManager.total_gold != 1000:
		return "洗点后总金币必须全额归回 1000，实际 %d" % SaveManager.total_gold
	for def: Dictionary in SaveManager.get_upgrade_definitions():
		var id: String = String(def.get("id", ""))
		if SaveManager.get_upgrade_level(id) != 0:
			return "洗点后天赋 %s 未归零" % id
	return ""

func _test_arena_meta_bonuses() -> String:
	# 先测 0 级基线
	var arena_base: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_base)
	var p_base: PlayerController = arena_base.get_node("Player") as PlayerController
	var w_base: WeaponController = arena_base.get_node("WeaponController") as WeaponController
	var l_base: LevelUpManager = arena_base.get_node("LevelUpManager") as LevelUpManager
	var base_hp: float = p_base.max_hp
	var base_spd: float = p_base.move_speed
	var base_crit: float = p_base.get_base_crit_chance()
	var base_pickup: float = p_base.get_pickup_radius_px()
	var base_dmg_mult: float = w_base.bonus_damage_multiplier
	var base_xp_mult: float = l_base.xp_gain_multiplier
	var base_gold_mult: float = l_base.gold_gain_multiplier
	arena_base.free()

	# 为全部 6 项天赋各升 2 级
	SaveManager.add_gold(5000)
	for id: String in ["hp", "speed", "damage", "crit", "pickup", "greed"]:
		if not SaveManager.try_buy_upgrade(id) or not SaveManager.try_buy_upgrade(id):
			return "测试升至 Lv.2 失败: %s" % id

	var arena_buffed: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_buffed)
	var p: PlayerController = arena_buffed.get_node("Player") as PlayerController
	var w: WeaponController = arena_buffed.get_node("WeaponController") as WeaponController
	var l: LevelUpManager = arena_buffed.get_node("LevelUpManager") as LevelUpManager
	var hp_after: float = p.max_hp
	var spd_after: float = p.move_speed
	var crit_after: float = p.get_base_crit_chance()
	var pickup_after: float = p.get_pickup_radius_px()
	var dmg_after: float = w.bonus_damage_multiplier
	var xp_after: float = l.xp_gain_multiplier
	var gold_after: float = l.gold_gain_multiplier
	arena_buffed.free()

	if not is_equal_approx(hp_after, base_hp + 30.0):
		return "养生枸杞 Lv.2 应增加 +30 HP (%.1f -> %.1f)" % [base_hp, hp_after]
	if absf(spd_after - base_spd * 1.10) > 0.2:
		return "摸鱼跑鞋 Lv.2 应增加 +10%% 移速 (%.1f -> %.1f)" % [base_spd, spd_after]
	if absf(dmg_after - (base_dmg_mult + 0.16)) > 0.002:
		return "键盘重击 Lv.2 应增加 +16%% 伤害倍率 (%.3f -> %.3f)" % [base_dmg_mult, dmg_after]
	if absf(crit_after - (base_crit + 0.06)) > 0.002:
		return "暴击玄学 Lv.2 应增加 +6%% 暴击率 (%.3f -> %.3f)" % [base_crit, crit_after]
	if absf(pickup_after - base_pickup * 1.36) > 0.2:
		return "薪资磁铁 Lv.2 应增加 +36%% 拾取半径 (%.1f -> %.1f)" % [base_pickup, pickup_after]
	if absf(xp_after - (base_xp_mult + 0.16)) > 0.002 or absf(gold_after - (base_gold_mult + 0.16)) > 0.002:
		return "绩效奖金 Lv.2 应增加 +16%% 经验与金币倍率 (xp=%.3f, gold=%.3f)" % [xp_after, gold_after]
	return ""

func _test_result_credit_and_ui() -> String:
	SaveManager.add_gold(100)
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	rs.gold = 75
	rs.elapsed_sec = 92.0
	result_screen.show_result(true, rs, 38, 2, "FINAL · Boss 决战", true, 100.0)
	var stats_text: String = result_screen.stats_label.text
	result_screen.hide_result()
	arena.free()

	if SaveManager.total_gold != 175:
		return "结算入账后总金币应为 175，实际 %d" % SaveManager.total_gold
	if SaveManager.boss_kills != 1 or SaveManager.runs_played != 1:
		return "结算入账后 Boss 击破/出勤场次未递增"
	if not stats_text.contains("本局带出金币：+75") or not stats_text.contains("当前总余额 175"):
		return "结算面板缺少带出金币或当前总余额文案"

	# 校验主菜单商店/设置弹窗与暂停菜单设置弹窗均可正常实例化与联动
	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	var pm: PauseMenu = _PAUSE_MENU_SCENE.instantiate() as PauseMenu
	add_child(mm)
	add_child(pm)
	mm.meta_shop_screen.show_shop()
	var shop_cards: int = mm.meta_shop_screen.get_card_count()
	var career_ok: bool = mm.career_summary_label.text.contains("175") and mm.career_summary_label.text.contains("1")
	mm.meta_shop_screen.hide_shop()

	pm.show_menu()
	pm.settings_panel.show_settings()
	pm.settings_panel.bgm_slider.value = 45.0
	var bgm_synced: bool = is_equal_approx(SaveManager.bgm_volume, 0.45) and is_equal_approx(AudioManager.bgm_volume_linear, 0.45)
	pm.hide_menu()

	mm.free()
	pm.free()

	if shop_cards != 6:
		return "职场天赋商店应展示 6 张天赋卡片，实际 %d" % shop_cards
	if not career_ok:
		return "主菜单生涯摘要未同步展示累计金币与 Boss 击破数"
	if not bgm_synced:
		return "设置面板 BGM 滑条未实时联动 SaveManager 与 AudioManager"
	return ""

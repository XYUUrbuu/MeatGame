extends Node
## 阶段十四全量 QA 深度体验与修复回归测试：
## 1. 结算 / 宝箱 / 赌命祭坛防误触保护窗口与按钮焦点尊重；
## 2. 局内多弹窗互斥排队、暂停期间热键屏蔽、死亡/胜利时自动清理全部暂停栈（零 pause 泄漏）；
## 3. 奥义 Cut-in / Boss 预警暂停时冻结 + 老板查岗阶段 1->2 监控提示即刻转红；
## 4. 全仓 play_sfx 音效资产存在性校验 + 主动技能 Q/E 音效 + 慢动作 BGM 压低；
## 5. 盲盒宝箱/黑市剔除高风险整活技（S15/S23）+ 一关击杀奶龙同步解锁首关 Boss 成就 + Fever 同步自动绝技冷却；
## 6. UI/Shader 质感回归：SettingsPanel 静音文案、CombatHUD 顶部无叠压、UltimateCutin 大立绘、shd_hit_flash 无颜色平方暗化。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _RESULT_SCENE: PackedScene = preload("res://scenes/ui/run_result_screen.tscn")
const _SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/settings_panel.tscn")

var _passed: int = 0
var _failed: int = 0
var _orig_save_path: String = ""

func _ready() -> void:
	Log.info("TestStage14QA", "=== Stage 14 Full QA Regression Tests Start ===")
	_orig_save_path = SaveManager.get_save_path()
	SaveManager.set_save_path("user://test_stage14_qa_save.json", false)
	SaveManager.reset_save(false)

	_run_case("Anti_Misclick_And_Focus_Safety", _test_anti_misclick_and_focus)
	_run_case("Modal_Exclusivity_And_Pause_Cleanup", _test_modal_exclusivity_and_pause_cleanup)
	_run_case("Overlay_Pause_Freeze_And_Boss_Inspect_Sync", _test_overlay_pause_freeze_and_boss_inspect)
	_run_case("Audio_SFX_Integrity_And_Slowmo_Ducking", _test_audio_sfx_and_ducking)
	_run_case("Blind_Loot_Exclusions_Achievements_And_Fever_Sync", _test_blind_loot_achievements_and_fever)
	_run_case("UI_Polish_HUD_Stack_Cutin_And_Shader_Safety", _test_ui_polish_and_shader_safety)

	SaveManager.reset_save(false)
	SaveManager.set_save_path(_orig_save_path, false)
	TimeManager.reset()
	VFXManager.reset()
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	Log.info("TestStage14QA", "=== Stage 14 Full QA Regression Summary: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info("TestStage14QA", "[PASS] %s (%.2f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error("TestStage14QA", "[FAIL] %s -> %s" % [label, err])

func _make_key_event(code: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	ev.echo = false
	return ev

func _test_anti_misclick_and_focus() -> String:
	TimeManager.reset()
	# 1. 独立实例化 RunResultScreen：刚打开处于防误触期，Space 不得直接触发 restart
	var result_screen: RunResultScreen = _RESULT_SCENE.instantiate() as RunResultScreen
	add_child(result_screen)
	var run_state: RunState = RunState.new()
	var restart_hits: Array[int] = [0]
	var menu_hits: Array[int] = [0]
	result_screen.restart_requested.connect(func() -> void: restart_hits[0] += 1)
	result_screen.main_menu_requested.connect(func() -> void: menu_hits[0] += 1)
	result_screen.show_result(false, run_state, 0, 12.0, "test")
	result_screen._input(_make_key_event(KEY_SPACE))
	if restart_hits[0] != 0 or not result_screen.is_open():
		result_screen.free()
		return "RunResultScreen 未拦截防误触期内的 Space 误按"
	# 推进超过 ANTI_MISCLICK_SEC，聚焦到 main_menu_button 时按 Enter 应尊重焦点而非强行重开
	for _i: int in range(15):
		result_screen._process(0.05)
	result_screen.main_menu_button.grab_focus()
	result_screen._input(_make_key_event(KEY_ENTER))
	result_screen.hide_result()
	result_screen.free()
	if menu_hits[0] != 1 or restart_hits[0] != 0:
		return "RunResultScreen 未尊重已聚焦按钮（menu=%d, restart=%d）" % [menu_hits[0], restart_hits[0]]

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var chest_screen: ChestOpenScreen = arena.get_node(^"ChestOpenScreen") as ChestOpenScreen
	var gamble_screen: GambleAltarScreen = arena.get_node(^"GambleAltarScreen") as GambleAltarScreen

	# 2. ChestOpenScreen 刚打开处于防误触期，Space 不得立刻跳过滚动
	chest_screen.open_chest(1)
	chest_screen._input(_make_key_event(KEY_SPACE))
	if not chest_screen.is_spinning() or not chest_screen.is_open():
		chest_screen.claim_and_close()
		arena.free()
		return "ChestOpenScreen 防误触期内 Space 误跳过开箱滚动"
	chest_screen.claim_and_close()

	# 3. GambleAltarScreen 防误触期内按 1 不得直接扣血签约
	gamble_screen.open_altar()
	gamble_screen._input(_make_key_event(KEY_1))
	if not gamble_screen.is_open():
		arena.free()
		return "GambleAltarScreen 防误触期内按 1 误签契约"
	gamble_screen.close_altar()

	arena.free()
	TimeManager.reset()
	return ""

func _test_modal_exclusivity_and_pause_cleanup() -> String:
	TimeManager.reset()
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lum: LevelUpManager = arena.get_node(^"LevelUpManager") as LevelUpManager
	var chest_screen: ChestOpenScreen = arena.get_node(^"ChestOpenScreen") as ChestOpenScreen
	var result_screen: RunResultScreen = arena.get_node(^"RunResultScreen") as RunResultScreen
	var player: PlayerController = arena.get_node(^"Player") as PlayerController

	# 打开升级抽卡弹窗
	lum.add_xp(LevelUpManager.get_required_xp(1) + 5)
	if not lum.is_draft_open():
		arena.free()
		return "测试前置失败：未能打开升级抽卡弹窗"

	# 升级抽卡开启期间触发宝箱开箱，应排队延后而非双弹窗叠压
	arena.call(&"_on_cyber_chest_opened", null, Vector2.ZERO)
	if chest_screen.is_open():
		arena.free()
		return "宝箱弹窗在升级抽卡打开期间未延后，发生双弹窗叠压"

	# 选完升级卡后，排队的宝箱应自动打开
	lum.apply_choice(0)
	if not chest_screen.is_open():
		arena.free()
		return "升级抽卡关闭后，排队的宝箱弹窗未自动弹出"

	# 宝箱打开状态下模拟玩家阵亡：必须安全清理宝箱与所有暂停句柄，再弹结算；关闭结算后 TimeManager 必须彻底恢复非暂停
	player.take_damage(player.max_hp * 5.0, &"test_fatal")
	if chest_screen.is_open():
		arena.free()
		return "玩家阵亡时未关闭已打开的宝箱弹窗"
	if not result_screen.is_open():
		arena.free()
		return "玩家阵亡后结算界面未弹出"
	result_screen.hide_result()
	if TimeManager.is_paused():
		arena.free()
		return "关闭结算界面后存在残留暂停句柄（pause leak）"

	# 验证暂停状态下竞技场快捷键（如 G 刷怪）被安全屏蔽
	var enemies_container: Node2D = arena.get_node(^"EnemiesContainer") as Node2D
	var before_cnt: int = enemies_container.get_child_count()
	var pause_menu: PauseMenu = arena.get_node(^"PauseMenu") as PauseMenu
	pause_menu.show_menu()
	arena._unhandled_input(_make_key_event(KEY_G))
	var after_cnt: int = enemies_container.get_child_count()
	pause_menu.hide_menu()
	if after_cnt != before_cnt:
		arena.free()
		return "暂停状态下按下 G 仍触发了刷怪热键（before=%d after=%d）" % [before_cnt, after_cnt]

	arena.free()
	TimeManager.reset()
	return ""

func _test_overlay_pause_freeze_and_boss_inspect() -> String:
	TimeManager.reset()
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var cutin: UltimateCutinOverlay = arena.get_node(^"UltimateCutinOverlay") as UltimateCutinOverlay
	var warn: BossWarningOverlay = arena.get_node(^"BossWarningOverlay") as BossWarningOverlay
	var ev_dir: ArenaEventDirector = arena.get_node(^"ArenaEventDirector") as ArenaEventDirector

	# 1. Cut-in 与 Boss 预警在暂停时必须冻结计时，不能在后台偷偷播完
	cutin.play_cutin("林加班", "测试台词", 0.80, null, Color.CYAN)
	warn.play_warning("测试 Boss", null, 0.90)
	var ph: int = TimeManager.push_pause(&"test_freeze")
	for _i: int in range(30):
		cutin._process(0.05)
		warn._process(0.05)
	if not cutin.is_playing():
		TimeManager.release_request(ph)
		arena.free()
		return "UltimateCutinOverlay 在游戏暂停时未冻结"
	if not warn.is_playing():
		TimeManager.release_request(ph)
		arena.free()
		return "BossWarningOverlay 在游戏暂停时未冻结"
	TimeManager.release_request(ph)
	cutin.cancel()
	warn.cancel()

	# 2. 老板查岗 1->2 阶段转换瞬间，监控提示文案必须立刻刷新为红灯（无陈旧黄灯 0.0s 残留）
	ev_dir.trigger_event(ArenaEventDirector.EventKind.BOSS_INSPECTION)
	ev_dir.step_events(ArenaEventDirector.BOSS_WARN_SEC + 0.05)
	var hud_txt: String = ev_dir.get_active_event_hud_text()
	var monitor_lbl: Label = ev_dir._boss_monitor_label
	if not hud_txt.contains("红灯亮起"):
		arena.free()
		return "老板查岗未能进入红灯阶段：%s" % hud_txt
	if monitor_lbl == null or not monitor_lbl.text.contains("红灯亮起"):
		arena.free()
		return "老板查岗监控条文案滞后未转红：%s" % (monitor_lbl.text if monitor_lbl != null else "null")

	ev_dir.reset()
	arena.free()
	TimeManager.reset()
	return ""

func _test_audio_sfx_and_ducking() -> String:
	# 1. 验证本次修复与核心战斗所引用的全部 SFX 均存在对应磁盘音频文件
	var required_sfx: Array[StringName] = [
		&"sfx_wpn_muyu",
		&"sfx_hit_crit",
		&"sfx_hit_super_crit",
		&"sfx_skill_coffee",
		&"sfx_skill_mute",
		&"sfx_ui_click",
		&"sfx_level_up",
		&"sfx_dash",
		&"sfx_ult_cutin",
	]
	for sid: StringName in required_sfx:
		var found: bool = false
		for ext: String in [".wav", ".ogg", ".mp3"]:
			if ResourceLoader.exists(AudioManager.SFX_DIR + String(sid) + ext):
				found = true
				break
		if not found:
			return "缺失核心音效文件：%s" % String(sid)

	# 2. 验证慢动作/低通信号触发 BGM 压低，释放后归零
	TimeManager.reset()
	var sh: int = TimeManager.request_slowmo(0.40, 0.25, 0, &"test_duck")
	if AudioManager._slowmo_volume_offset_db >= -0.5:
		TimeManager.release_request(sh)
		return "慢动作期间 BGM 未自动压低音量（offset=%.2f dB）" % AudioManager._slowmo_volume_offset_db
	TimeManager.release_request(sh)
	if absf(AudioManager._slowmo_volume_offset_db) > 0.05:
		return "慢动作结束后 BGM 压低偏移未归零（offset=%.2f dB）" % AudioManager._slowmo_volume_offset_db
	TimeManager.reset()
	return ""

func _test_blind_loot_achievements_and_fever() -> String:
	TimeManager.reset()
	SaveManager.reset_save(false)
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var chest_screen: ChestOpenScreen = arena.get_node(^"ChestOpenScreen") as ChestOpenScreen
	var market_screen: BlackMarketScreen = arena.get_node(^"BlackMarketScreen") as BlackMarketScreen
	var wpn_ctrl: WeaponController = arena.get_node(^"WeaponController") as WeaponController
	var fever: FeverSystem = arena.get_node(^"FeverSystem") as FeverSystem
	var wd: WaveDirector = arena.get_node(^"WaveDirector") as WaveDirector

	# 1. 连续 25 次 5 连宝箱与 15 次黑市抽样，绝不盲抽 S15_NAH_ID_WIN 或 S23_CANT_OUTRUN_ME
	for seed_i: int in range(1, 26):
		chest_screen.set_rng_seed(seed_i * 73)
		chest_screen.open_chest(5)
		for rew: Dictionary in chest_screen.get_rolled_rewards():
			var rid: String = String(rew.get("id", ""))
			if rid == "S15_NAH_ID_WIN" or rid == "S23_CANT_OUTRUN_ME":
				chest_screen.claim_and_close()
				arena.free()
				return "宝箱盲抽意外抽中了高风险整活技：%s" % rid
		chest_screen.claim_and_close()

	var rs_market: RunState = arena.get("run_state") as RunState
	if rs_market != null:
		rs_market.gold = 9999
		for _mi: int in range(15):
			market_screen.open_market()
			market_screen.buy_high_rarity_relic()
			if market_screen.is_open():
				market_screen.close_market()
		for r_entry: Dictionary in rs_market.relics:
			var r_data: RelicData = r_entry.get("data", null) as RelicData
			if r_data != null and (r_data.id == &"S15_NAH_ID_WIN" or r_data.id == &"S23_CANT_OUTRUN_ME"):
				arena.free()
				return "黑市走私遗物盲抽意外抽中了 S15/S23"

	# 2. Fever 狂热激活时必须同步自动绝技冷却倍率到 AutoSkillDirector
	fever.add_heat(200.0)
	if not fever.is_fever_active:
		arena.free()
		return "Fever 热度满槽后未激活"
	if absf(wpn_ctrl.fever_cooldown_multiplier - FeverSystem.FEVER_COOLDOWN_MULT) > 0.01:
		arena.free()
		return "Fever 未同步 WeaponController 冷却倍率"
	var auto_dir: AutoSkillDirector = wpn_ctrl.get_auto_skill_director()
	if auto_dir == null or absf(auto_dir._owner_fever_cd_mult - FeverSystem.FEVER_COOLDOWN_MULT) > 0.01:
		arena.free()
		return "Fever 未同步 AutoSkillDirector 冷却倍率"

	# 3. 击杀第一关终局 Boss 暴走奶龙时，必须同时解锁 boss_nailong_slayer 与 boss_ddl_slayer（保障 20/20 成就全可达成）
	var nailong: EnemyBase = wd.force_spawn_boss()
	if nailong == null:
		arena.free()
		return "未能生成一关 Boss 奶龙"
	nailong.take_damage(nailong.max_hp * 2.0)
	if not SaveManager.is_achievement_unlocked("boss_nailong_slayer") or not SaveManager.is_achievement_unlocked("boss_ddl_slayer"):
		arena.free()
		return "击杀一关 Boss 奶龙后未同步解锁首关 Boss 成就"

	arena.free()
	TimeManager.reset()
	return ""

func _test_ui_polish_and_shader_safety() -> String:
	TimeManager.reset()
	# 1. SettingsPanel 非静音态文案为「声音正常」而非混淆的「已开启」
	var settings: SettingsPanel = _SETTINGS_SCENE.instantiate() as SettingsPanel
	add_child(settings)
	SaveManager.set_muted(false, false)
	settings.show_settings()
	var mute_txt: String = settings.mute_toggle.text
	settings.hide_settings()
	settings.free()
	if mute_txt != "声音正常":
		return "SettingsPanel 非静音开关文案不正确：%s" % mute_txt

	# 2. CombatHUD 顶部播报横幅与突发事件条同时显示时绝不叠压 + UltimateCutin 立绘尺寸 >= 300px
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var hud: CombatHUD = arena.get_node(^"CombatHUD") as CombatHUD
	var ev_dir: ArenaEventDirector = arena.get_node(^"ArenaEventDirector") as ArenaEventDirector
	var cutin: UltimateCutinOverlay = arena.get_node(^"UltimateCutinOverlay") as UltimateCutinOverlay
	ev_dir.trigger_event(ArenaEventDirector.EventKind.CAPTURE_ZONE)
	hud.show_banner("测试并发横幅", Color.CYAN, 2.0)
	hud.refresh_status()
	var br: Rect2 = hud.get_banner_rect()
	var er: Rect2 = hud.get_event_panel_rect()
	if br.size.y <= 0.0 or er.size.y <= 0.0 or br.end.y > er.position.y:
		arena.free()
		return "CombatHUD 播报横幅与突发事件条发生垂直叠压（banner=%s event=%s）" % [str(br), str(er)]
	if cutin.portrait_rect.size.x < 300.0 or cutin.portrait_rect.size.y < 300.0:
		arena.free()
		return "UltimateCutinOverlay 立绘尺寸过小：%s" % str(cutin.portrait_rect.size)
	ev_dir.reset()
	arena.free()

	# 3. shd_hit_flash.gdshader 源码校验：使用 varying v_modulate，杜绝 base.rgb * COLOR.rgb 颜色平方暗化 Bug
	var shd_txt: String = FileAccess.get_file_as_string("res://assets/vfx/shaders/shd_hit_flash.gdshader")
	if not shd_txt.contains("varying vec4 v_modulate") or shd_txt.contains("base.rgb * COLOR.rgb"):
		return "shd_hit_flash.gdshader 缺失 v_modulate 或仍存在 base.rgb * COLOR.rgb 颜色平方缺陷"

	TimeManager.reset()
	return ""

extends Node
## 三大梗玩法局内随机事件自动化验收套件（6 组用例）：
## 1. 老板查岗（123 木头人）：黄灯 2.5s 监控预警 -> 红灯 1.5s 原地装忙不动 -> 12s 双倍经验 + 45 护盾；
## 2. 老板查岗（123 木头人）：红灯期乱动 -> 触发老板激光点名扣血惩罚；
## 3. 砍一刀宝箱（0.01% 血条）：18 刀连击砍爆 -> 优先掉落当前持有武器缺失的超武前置遗物；
## 4. 砍一刀宝箱（0.01% 血条）：不缺超武前置遗物时必掉黑市免单券 -> 0 金币白嫖移动黑市高阶遗物；
## 5. 加班倒计时 / 茶水间摸鱼圈：圈内待满 6.0s -> 清空全场敌方弹幕并发放 +95 大量金币；
## 6. 自动调度与右侧滑入式提示条：开局 30s 内必然自动刷出新玩法之一并弹出右侧滑入横幅。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _WEAPON_W01: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _TMP_SAVE_PATH: String = "user://test_meme_events_tmp.json"
const _LOG_MODULE: String = "TestMemeEvents"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行三大梗玩法局内事件验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("BossInspection_Freeze_1500ms_Grants_2xXP_And_Shield", _test_boss_inspection_pass)
	_run_case("BossInspection_Move_During_RedLight_Laser_Penalty", _test_boss_inspection_fail)
	_run_case("BargainChest_Crack_Drops_EvoKeyRelic", _test_bargain_chest_evo_relic)
	_run_case("BargainChest_Crack_Drops_FreeVoucher_And_Market_ZeroGold", _test_bargain_chest_voucher_and_market)
	_run_case("PantrySafeZone_Hold_6s_ClearsBullets_And_DropsGold", _test_pantry_safe_zone)
	_run_case("AutoSchedule_Triggers_New_Meme_Event_Within_30s_And_Shows_SlideBanner", _test_auto_schedule_and_slide_banner)
	_run_case("HUD_ToastOffset_VoucherBadge_NewYearBGM_W05Ding_FirecrackerTotal", _test_polish_fixes)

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

func _test_boss_inspection_pass() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var lvl_mgr: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager

	player.velocity = Vector2.ZERO
	var started: bool = ev_dir.trigger_event(ArenaEventDirector.EventKind.BOSS_INSPECTION)
	var phase_warn: int = ev_dir.get_boss_inspection_phase()
	var hud_warn: String = ev_dir.get_active_event_hud_text()

	# 步进 2.55s 进入红灯期
	for _i: int in range(51):
		ev_dir.step_events(0.05)
	var phase_red: int = ev_dir.get_boss_inspection_phase()
	var hud_red: String = ev_dir.get_active_event_hud_text()

	# 红灯期 1.5s 保持原地不动
	for _i: int in range(32):
		player.velocity = Vector2.ZERO
		ev_dir.step_events(0.05)

	var passed: bool = ev_dir.did_last_boss_inspection_pass()
	var xp_mult: float = lvl_mgr.event_xp_multiplier
	var buff_left: float = ev_dir.get_boss_xp_buff_remaining()
	var shield_hp: float = player.get_temp_shield_hp()
	var has_watch_tex: bool = ev_dir.get_boss_watch_texture() != null
	var has_angry_tex: bool = ev_dir.get_boss_angry_texture() != null
	var angry_spawned_on_pass: bool = ev_dir.was_boss_angry_catch_vfx_spawned()
	arena.free()

	if not has_watch_tex or not has_angry_tex:
		return "老板查岗新素材1/新素材2抠图纹理未加载 (watch=%s, angry=%s)" % [str(has_watch_tex), str(has_angry_tex)]
	if angry_spawned_on_pass:
		return "原地装忙通过时不应触发新素材2暴怒抓包演出"
	if not started or phase_warn != 1 or not hud_warn.contains("老板查岗"):
		return "黄灯预警阶段异常 (started=%s, phase=%d, hud=%s)" % [str(started), phase_warn, hud_warn]
	if phase_red != 2 or not hud_red.contains("红灯"):
		return "红灯检测阶段异常 (phase=%d, hud=%s)" % [phase_red, hud_red]
	if not passed or xp_mult < 1.99 or buff_left < 10.0 or shield_hp < 44.0:
		return "原地装忙奖励未生效 (passed=%s, xp_mult=%.2f, buff=%.2f, shield=%.1f)" % [str(passed), xp_mult, buff_left, shield_hp]
	return ""

func _test_boss_inspection_fail() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector

	player.velocity = Vector2.ZERO
	var hp_before: float = player.current_hp
	ev_dir.trigger_event(ArenaEventDirector.EventKind.BOSS_INSPECTION)

	# 步进到红灯期
	for _i: int in range(52):
		ev_dir.step_events(0.05)
	if ev_dir.get_boss_inspection_phase() != 2:
		arena.free()
		return "未能进入红灯阶段"

	# 红灯期乱动 48px
	player.global_position += Vector2(48.0, 0.0)
	ev_dir.step_events(0.05)

	var hp_after: float = player.current_hp
	var passed: bool = ev_dir.did_last_boss_inspection_pass()
	var angry_vfx_triggered: bool = ev_dir.was_boss_angry_catch_vfx_spawned()
	var kind_after: ArenaEventDirector.EventKind = ev_dir.get_active_event_kind()
	arena.free()

	if hp_after >= hp_before - 1.0 or passed or kind_after != ArenaEventDirector.EventKind.NONE or not angry_vfx_triggered:
		return "红灯乱动未触发新素材2暴怒抓包与激光惩罚 (hp: %.1f -> %.1f, passed=%s, kind=%d, angry_vfx=%s)" % [
			hp_before, hp_after, str(passed), int(kind_after), str(angry_vfx_triggered)
		]
	return ""

func _test_bargain_chest_evo_relic() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var lvl_mgr: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController

	# 确保主角持有 W01 且尚未拥有其超武前置遗物
	if wc.get_weapon_level(&"W01") <= 0:
		wc.upgrade_or_add_weapon(_WEAPON_W01)
	var key_id: StringName = _WEAPON_W01.evolution_key_relic_id
	if key_id == &"":
		arena.free()
		return "前置条件失败：W01 缺少 evolution_key_relic_id"

	ev_dir.trigger_event(ArenaEventDirector.EventKind.BARGAIN_CHEST)
	var chest: BargainChestTarget = ev_dir.get_bargain_chest_node()
	if chest == null or not chest.is_in_group(EnemyBase.ENEMY_GROUP):
		arena.free()
		return "砍一刀宝箱未生成或未注册 EnemyBase.ENEMY_GROUP"

	var start_pct: String = chest.get_bargain_percent_text()
	var hit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 10.0, 0.0)
	for _i: int in range(ArenaEventDirector.BARGAIN_HITS_REQUIRED):
		DamagePipeline.process_damage(hit_ctx, chest, 1.0, 1.0)

	var reward_type: StringName = ev_dir.get_last_bargain_reward_type()
	var key_stacks: int = lvl_mgr.get_relic_stacks(key_id)
	arena.free()

	if not start_pct.begins_with("99.99"):
		return "宝箱初始进度文案不符合 99.99%%: %s" % start_pct
	if reward_type != &"evolution_key_relic" or key_stacks < 1:
		return "砍爆宝箱未掉落超武前置遗物 (reward=%s, stacks=%d)" % [String(reward_type), key_stacks]
	return ""

func _test_bargain_chest_voucher_and_market() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var lvl_mgr: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var market: BlackMarketScreen = arena.get_node("BlackMarketScreen") as BlackMarketScreen
	var run_state: RunState = arena.call("get_run_state") as RunState

	# 先把所有已有武器的超武前置遗物补齐，确保宝箱改发黑市免单券
	for wpn: WeaponData in lvl_mgr.get_weapon_pool():
		if wpn != null and wpn.evolution_key_relic_id != &"":
			lvl_mgr.grant_relic_by_id(wpn.evolution_key_relic_id)

	ev_dir.trigger_event(ArenaEventDirector.EventKind.BARGAIN_CHEST)
	var chest: BargainChestTarget = ev_dir.get_bargain_chest_node()
	if chest == null:
		arena.free()
		return "砍一刀宝箱未生成"

	var hit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 10.0, 0.0)
	for _i: int in range(ArenaEventDirector.BARGAIN_HITS_REQUIRED):
		DamagePipeline.process_damage(hit_ctx, chest, 1.0, 1.0)

	var reward_type: StringName = ev_dir.get_last_bargain_reward_type()
	var vouchers_after_crack: int = run_state.black_market_free_vouchers

	# 清零金币后打开黑市，使用免单券 0 金币白嫖高阶遗物
	run_state.gold = 0
	market.open_market()
	var buy_ok: bool = market.buy_high_rarity_relic()
	var vouchers_after_buy: int = run_state.black_market_free_vouchers
	var gold_after_buy: int = run_state.gold
	arena.free()

	if reward_type != &"black_market_voucher" or vouchers_after_crack != 1:
		return "砍爆宝箱未正确发放黑市免单券 (reward=%s, vouchers=%d)" % [String(reward_type), vouchers_after_crack]
	if not buy_ok or vouchers_after_buy != 0 or gold_after_buy != 0:
		return "黑市免单券 0 金币兑换失败 (buy_ok=%s, vouchers=%d, gold=%d)" % [str(buy_ok), vouchers_after_buy, gold_after_buy]
	return ""

func _test_pantry_safe_zone() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var props: Node2D = arena.get_node("PropsContainer") as Node2D
	var run_state: RunState = arena.call("get_run_state") as RunState

	# 场上注入 5 发非接触敌方弹幕
	for i: int in range(5):
		var hz: HazardBase = HazardBase.new()
		hz.is_contact_hazard = false
		hz.damage = 12.0
		hz.global_position = Vector2(220.0 + float(i) * 30.0, 180.0)
		props.add_child(hz)

	var gold_before: int = run_state.gold
	ev_dir.trigger_event(ArenaEventDirector.EventKind.PANTRY_SAFE_ZONE)
	var zone_pos: Vector2 = ev_dir.get_pantry_zone_position()
	player.global_position = zone_pos

	# 在茶水间摸鱼圈内待满 6.0s
	for _i: int in range(122):
		ev_dir.step_events(0.05)

	var cleared: int = ev_dir.get_last_pantry_cleared_bullets()
	var gold_gain: int = run_state.gold - gold_before
	var kind_after: ArenaEventDirector.EventKind = ev_dir.get_active_event_kind()
	arena.free()

	if cleared < 5 or gold_gain < ArenaEventDirector.PANTRY_REWARD_GOLD or kind_after != ArenaEventDirector.EventKind.NONE:
		return "茶水间摸鱼圈结算异常 (cleared=%d, gold_gain=%d, kind=%d)" % [cleared, gold_gain, int(kind_after)]
	return ""

func _test_auto_schedule_and_slide_banner() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	ev_dir.set_rng_seed(202612)
	ev_dir.reset()

	# 步进 28s，确认开局 30s 内必然自动触发新玩法之一并弹出右侧滑入提示条
	var triggered_kind: ArenaEventDirector.EventKind = ArenaEventDirector.EventKind.NONE
	for _i: int in range(280):
		ev_dir.step_events(0.1)
		if ev_dir.get_active_event_kind() != ArenaEventDirector.EventKind.NONE:
			triggered_kind = ev_dir.get_active_event_kind()
			break

	var banner_vis: bool = ev_dir.is_slide_banner_visible()
	var banner_title: String = ev_dir.get_last_slide_banner_title()
	arena.free()

	var is_new_meme: bool = (
		triggered_kind == ArenaEventDirector.EventKind.BOSS_INSPECTION
		or triggered_kind == ArenaEventDirector.EventKind.BARGAIN_CHEST
		or triggered_kind == ArenaEventDirector.EventKind.PANTRY_SAFE_ZONE
		or triggered_kind == ArenaEventDirector.EventKind.WATERMELON_CHALLENGE
	)
	if not is_new_meme:
		return "开局 28s 内未自动触发三大新玩法之一 (kind=%d)" % int(triggered_kind)
	if not banner_vis or banner_title.is_empty():
		return "右侧滑入式提示条未显示 (vis=%s, title=%s)" % [str(banner_vis), banner_title]
	return ""

func _test_polish_fixes() -> String:
	# 1. 第三关新春城 BGM 与 W05 专属叮咚音效
	AudioManager.set_boss_bgm_mode(false)
	var ok_ny: bool = AudioManager.play_stage_bgm(int(RunConfig.StageId.STAGE3_NEW_YEAR_CITY))
	var key_ny: String = AudioManager.get_current_bgm_key()
	if not ok_ny or not key_ny.begins_with("bgm_stage3_new_year"):
		return "第三关新春城未切换至专属新春 BGM (ok=%s, key=%s)" % [str(ok_ny), key_ny]
	if not AudioManager.has_sfx(&"sfx_wpn_ding"):
		return "AudioManager 未解析 W05 专属叮咚音效 sfx_wpn_ding"

	# 2. HUD 成就弹窗避让右侧事件条 + 左下角黑市免单券常驻徽章
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var run_state: RunState = arena.call("get_run_state") as RunState
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var props: Node2D = arena.get_node("PropsContainer") as Node2D

	var toast_top: float = hud.get_achievement_toast_top_offset()
	run_state.black_market_free_vouchers = 0
	hud.refresh_status()
	var badge_empty: String = hud.get_voucher_badge_text()
	run_state.black_market_free_vouchers = 2
	hud.refresh_status()
	var badge_two: String = hud.get_voucher_badge_text()

	# 3. 新春鞭炮累计清弹统计与完成右侧滑入横幅
	ev_dir.trigger_event(ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS)
	var fcs: Array[Node2D] = ev_dir.get_firecracker_nodes()
	if fcs.size() >= 2:
		for bi: int in range(2):
			var hz: HazardBase = HazardBase.new()
			hz.is_contact_hazard = false
			hz.damage = 10.0
			hz.global_position = fcs[bi].global_position + Vector2(20.0, 0.0)
			props.add_child(hz)
	var captured_summary: Array[String] = [""]
	ev_dir.event_completed.connect(func(_k: ArenaEventDirector.EventKind, s: String) -> void: captured_summary[0] = s)
	for fc: Node2D in fcs:
		if is_instance_valid(fc):
			player.global_position = fc.global_position
			ev_dir.step_events(0.05)
	var last_summary: String = captured_summary[0]
	var total_cleared: int = ev_dir.get_firecracker_cleared_bullets_total()
	var banner_title: String = ev_dir.get_last_slide_banner_title()
	arena.free()

	if toast_top < 180.0:
		return "成就弹窗顶部偏移过小，仍会与右侧事件条重叠 (offset_top=%.1f)" % toast_top
	if not badge_empty.is_empty() or not badge_two.contains("2"):
		return "黑市免单券 HUD 徽章状态异常 (empty='%s', two='%s')" % [badge_empty, badge_two]
	if total_cleared < 2 or not last_summary.contains("累计震碎 %d 枚" % total_cleared):
		return "新春鞭炮累计清弹统计异常 (total=%d, summary=%s)" % [total_cleared, last_summary]
	if not banner_title.contains("万响鞭炮"):
		return "新春鞭炮完成未弹出右侧滑入横幅 (title=%s)" % banner_title
	return ""

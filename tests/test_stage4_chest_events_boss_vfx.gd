extends Node
## 阶段四：局内高潮演出与随机事件自动化验收套件（6 组用例）：
## 1. 精英怪掉落 CyberChest -> 拾取打开 ChestOpenScreen 老虎机 -> 1/3/5 连与满级武器优先超进化校验；
## 2. ArenaEventDirector「摸鱼空投圈」站圈 4 秒完成占领 -> +45 金币 / +20% 回血 / 8 颗经验晶体；
## 3. ArenaEventDirector「全员红温潮」红温加速怪生成 + 1.8x 收益倍率 + 结束还原与全图磁铁；
## 4. ArenaEventDirector「移动黑市贩卖机」靠近弹窗与二选一扣费交易校验；
## 5. Boss 进场触发 WARNING 漫画警戒条与 AudioManager Boss 动态 BGM 1.12x 加速；
## 6. Boss 击杀后 AudioManager 恢复 1.0x 正常 BGM 且无头模式同步触发胜利结算。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _DATA_ELITE_KPI: EnemyData = preload("res://data/enemies/res_enemy_elite_kpi.tres")
const _WEAPON_W01: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _TMP_SAVE_PATH: String = "user://test_stage4_chest_events.json"
const _LOG_MODULE: String = "TestStage4Events"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段四赛博宝箱 / 突发事件 / Boss 高燃演出验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("Elite_Drops_CyberChest_And_Slot_Evolution", _test_elite_chest_and_slot_ui)
	_run_case("Event_CaptureZone_Hold_4s_Rewards", _test_event_capture_zone)
	_run_case("Event_OvertimeRush_Spawn_And_18x_Multiplier", _test_event_overtime_rush)
	_run_case("Event_BlackMarket_TwoChoice_Transactions", _test_event_black_market)
	_run_case("Boss_Warning_Banner_And_Dynamic_BGM", _test_boss_warning_and_bgm)
	_run_case("Boss_Defeat_Restores_BGM_And_Triggers_Victory", _test_boss_defeat_restore_and_victory)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	AudioManager.set_boss_bgm_mode(false)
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

func _test_elite_chest_and_slot_ui() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var props: Node2D = arena.get_node("PropsContainer") as Node2D
	var chest_ui: ChestOpenScreen = arena.get_node("ChestOpenScreen") as ChestOpenScreen
	chest_ui.set_rng_seed(2026)

	# 1. 将 W01 升满至 Lv.5（尚未超进化）
	for _i: int in range(4):
		wc.upgrade_or_add_weapon(_WEAPON_W01)
	if wc.get_weapon_level(&"W01") < 5 or wc.is_weapon_evolved(&"W01"):
		arena.free()
		return "前置条件失败：W01 应为 Lv.5 且未超进化"

	# 2. 击杀精英 KPI 监工 -> 校验场内掉落 CyberChest
	var elite: EnemyBase = wd.spawn_enemy_data(_DATA_ELITE_KPI)
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", elite.max_hp + 500.0, 0.0)
	DamagePipeline.process_damage(kill_ctx, elite, 1.0, 1.0)

	var found_chest: CyberChest = null
	for child: Node in props.get_children():
		if child is CyberChest:
			found_chest = child as CyberChest
			break
	if found_chest == null:
		arena.free()
		return "击杀精英怪后未在 PropsContainer 中掉落 CyberChest"

	# 3. 拾取宝箱打开 ChestOpenScreen，校验暂停与第一格优先触发满级武器超进化
	found_chest.trigger_pickup()
	var opened_ok: bool = chest_ui.is_open() and TimeManager.is_paused()
	var rewards_a: Array[Dictionary] = chest_ui.get_rolled_rewards()
	var first_is_evo: bool = (not rewards_a.is_empty()) and (rewards_a[0].get("type", &"") as StringName) == &"evolution"
	chest_ui.claim_and_close()
	var evolved_ok: bool = wc.is_weapon_evolved(&"W01")
	var resumed_ok: bool = not chest_ui.is_open() and is_equal_approx(TimeManager.combat_scale, 1.0)

	# 4. 校验 3 连大奖与 5 连欧皇大奖均可正常产出对应数量奖励并关闭恢复
	var r3: Array[Dictionary] = chest_ui.open_chest(3)
	var tier3: int = chest_ui.get_last_jackpot_tier()
	chest_ui.claim_and_close()
	var r5: Array[Dictionary] = chest_ui.open_chest(5)
	var tier5: int = chest_ui.get_last_jackpot_tier()
	chest_ui.claim_and_close()
	arena.free()

	if not opened_ok or not first_is_evo or not evolved_ok or not resumed_ok:
		return "宝箱开箱/超进化/恢复异常 (open=%s, evo_slot0=%s, evolved=%s, resumed=%s)" % [str(opened_ok), str(first_is_evo), str(evolved_ok), str(resumed_ok)]
	if r3.size() != 3 or tier3 != 3 or r5.size() != 5 or tier5 != 5:
		return "3 连/5 连大奖数量异常 (r3=%d/%d, r5=%d/%d)" % [r3.size(), tier3, r5.size(), tier5]
	return ""

func _test_event_capture_zone() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	ed.set_rng_seed(77)

	player.current_hp = player.max_hp * 0.5
	var hp_before: float = player.current_hp
	var gold_before: int = rs.gold
	var completed_flag: Array[bool] = [false]
	ed.event_completed.connect(func(kind: ArenaEventDirector.EventKind, _msg: String) -> void:
		if kind == ArenaEventDirector.EventKind.CAPTURE_ZONE:
			completed_flag[0] = true
	)

	var started: bool = ed.trigger_event(ArenaEventDirector.EventKind.CAPTURE_ZONE)
	var zone_pos: Vector2 = ed.get_capture_zone_position()
	player.position = zone_pos
	var hud_txt: String = ed.get_active_event_hud_text()
	hud.refresh_status()

	for _s: int in range(4):
		ed.step_events(1.02)

	var gold_after: int = rs.gold
	var hp_after: float = player.current_hp
	var active_orbs: int = PoolManager.get_active_count(XPOrb.POOL_KEY)
	arena.free()

	if not started or not hud_txt.contains("摸鱼空投圈"):
		return "摸鱼空投圈事件未能启动或 HUD 文本缺失 (%s)" % hud_txt
	if not completed_flag[0]:
		return "站圈 4 秒后摸鱼空投圈未触发完成回调"
	if gold_after != gold_before + ArenaEventDirector.CAPTURE_REWARD_GOLD:
		return "摸鱼空投圈金币奖励异常 (%d -> %d)" % [gold_before, gold_after]
	if hp_after <= hp_before + 1.0:
		return "摸鱼空投圈 20%% 回血奖励未生效 (%.1f -> %.1f)" % [hp_before, hp_after]
	if active_orbs < ArenaEventDirector.CAPTURE_REWARD_ORBS:
		return "摸鱼空投圈经验晶体掉落不足 (actual=%d)" % active_orbs
	return ""

func _test_event_overtime_rush() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	ed.set_rng_seed(88)

	var started: bool = ed.trigger_event(ArenaEventDirector.EventKind.OVERTIME_RUSH)
	var rush_enemies: Array[EnemyBase] = ed.get_overtime_rush_enemies()
	var xp_mult_during: float = lum.event_xp_multiplier
	var gold_mult_during: float = lum.event_gold_multiplier
	var gained_xp: int = lum.add_xp(10)

	# 推进 12.5s 结束全员红温潮 -> 校验倍率还原为 1.0
	var done_flag: Array[bool] = [false]
	ed.event_completed.connect(func(kind: ArenaEventDirector.EventKind, _msg: String) -> void:
		if kind == ArenaEventDirector.EventKind.OVERTIME_RUSH:
			done_flag[0] = true
	)
	ed.step_events(12.5)
	var xp_mult_after: float = lum.event_xp_multiplier
	var gold_mult_after: float = lum.event_gold_multiplier
	arena.free()

	if not started or rush_enemies.size() < 8:
		return "全员红温潮刷怪异常 (started=%s, count=%d)" % [str(started), rush_enemies.size()]
	if not is_equal_approx(xp_mult_during, 1.8) or not is_equal_approx(gold_mult_during, 1.8) or gained_xp < 18:
		return "全员红温潮 1.8x 收益倍率未生效 (xp_m=%.2f, gold_m=%.2f, xp10=%d)" % [xp_mult_during, gold_mult_during, gained_xp]
	if not done_flag[0] or not is_equal_approx(xp_mult_after, 1.0) or not is_equal_approx(gold_mult_after, 1.0):
		return "全员红温潮结束后未正确恢复 1.0 倍率 (done=%s, after=%.2f/%.2f)" % [str(done_flag[0]), xp_mult_after, gold_mult_after]
	return ""

func _test_event_black_market() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var bm: BlackMarketScreen = arena.get_node("BlackMarketScreen") as BlackMarketScreen
	ed.set_rng_seed(99)

	player.current_hp = 35.0
	rs.gold = 100
	var relics_before: int = rs.relics.size()

	ed.trigger_event(ArenaEventDirector.EventKind.BLACK_MARKET)
	var interacted: bool = ed.interact_black_market()
	var opened_1: bool = bm.is_open()
	var bought_heal: bool = bm.buy_heal_and_shield()
	var max_hp_expected: float = player.max_hp
	var hp_after_buy: float = player.current_hp
	var invuln_after_buy: bool = player.is_invulnerable()
	var gold_after_heal: int = rs.gold

	# 再次测试购买高稀有度遗物
	bm.open_market()
	var bought_relic: bool = bm.buy_high_rarity_relic()
	var relics_after: int = rs.relics.size()
	var gold_after_relic: int = rs.gold
	arena.free()

	if not interacted or not opened_1 or not bought_heal:
		return "黑市贩卖机交互或购买回血护盾失败"
	if not is_equal_approx(hp_after_buy, max_hp_expected) or not invuln_after_buy or gold_after_heal != 75:
		return "黑市满血护盾效果或扣费异常 (hp=%.1f, invuln=%s, gold=%d)" % [hp_after_buy, str(invuln_after_buy), gold_after_heal]
	if not bought_relic or relics_after <= relics_before or gold_after_relic != 35:
		return "黑市走私高阶遗物购买或扣费异常 (bought=%s, relics=%d->%d, gold=%d)" % [str(bought_relic), relics_before, relics_after, gold_after_relic]
	return ""

func _test_boss_warning_and_bgm() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var warn: BossWarningOverlay = arena.get_node("BossWarningOverlay") as BossWarningOverlay

	var boss: EnemyBase = wd.force_spawn_boss()
	var boss_spawned_ok: bool = (boss != null)
	var warn_playing: bool = warn.is_playing()
	var warn_name: String = warn.get_last_boss_name()
	var bgm_boss_on: bool = AudioManager.is_boss_bgm_active()
	var bgm_pitch: float = AudioManager.get_bgm_pitch_scale()
	arena.free()

	if not boss_spawned_ok:
		return "未能召唤终局 Boss"
	if not warn_playing or not warn_name.contains("DDL"):
		return "Boss 登场未触发 WARNING 漫画警戒条 (playing=%s, name=%s)" % [str(warn_playing), warn_name]
	if not bgm_boss_on or not is_equal_approx(bgm_pitch, AudioManager.BOSS_BGM_PITCH_SCALE):
		return "Boss 登场未切换动态加速 BGM (active=%s, pitch=%.2f)" % [str(bgm_boss_on), bgm_pitch]
	return ""

func _test_boss_defeat_restore_and_victory() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen

	var boss: EnemyBase = wd.force_spawn_boss()
	if boss == null or not AudioManager.is_boss_bgm_active():
		arena.free()
		return "Boss 登场或动态 BGM 激活失败"

	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", boss.max_hp + 500.0, 0.0)
	DamagePipeline.process_damage(kill_ctx, boss, 1.0, 1.0)

	var bgm_boss_after: bool = AudioManager.is_boss_bgm_active()
	var bgm_pitch_after: float = AudioManager.get_bgm_pitch_scale()
	var result_open: bool = result_screen.is_open()
	var result_victory: bool = result_screen.was_victory()
	result_screen.hide_result()
	arena.free()

	if bgm_boss_after or not is_equal_approx(bgm_pitch_after, 1.0):
		return "击杀 Boss 后未恢复正常 BGM 速率 (active=%s, pitch=%.2f)" % [str(bgm_boss_after), bgm_pitch_after]
	if not result_open or not result_victory:
		return "无头模式下击杀 Boss 应立即弹出胜利结算界面 (open=%s, victory=%s)" % [str(result_open), str(result_victory)]
	return ""

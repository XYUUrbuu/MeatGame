extends Node
## Stage 9 架构重构 + 构筑体验升级 + 20项成就/HUD冷却条 + 《年终述职 · Boss Rush》自动化验收套件（6 组用例）：
## 1. AutoSkillDirector 拆分委托 + W01(R07)/W03(R03) 双键超进化解耦 + W02/W04 Lv.5 共鸣；
## 2. 常规小怪 PoolManager 对象池复用 + EnemyBase 空间哈希网格查询；
## 3. 选卡体验升级：锁定（Lock）、拉黑（Banish）与自动绝技 5 槽位上限；
## 4. 羁绊 2 阶机制化（雷电冲刺弧光 / 溢疗转护盾 / 第4羁绊控场摸鱼流减CD+真伤）；
## 5. 20 项成就目录 + HUD 自动绝技冷却胶囊条 + LoadoutSelectScreen Boss Rush 模式入口；
## 6. 《年终述职 · Boss Rush（三王车轮战）》全流程：开局8连抽 -> DDL -> 中场休整 -> AI核心 -> 中场休整 -> 奶龙 -> 胜利与纪录持久化。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _WEAPON_W01: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _WEAPON_W02: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _WEAPON_W03: WeaponData = preload("res://data/weapons/res_wpn_w03_muyu.tres")
const _WEAPON_W04: WeaponData = preload("res://data/weapons/res_wpn_w04_truck.tres")
const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _TMP_SAVE_PATH: String = "user://test_stage9_refactor_boss_rush_tmp.json"
const _LOG_MODULE: String = "TestStage9"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 9 重构与 Boss Rush 验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("AutoSkillDirector_Resonance_And_DualKey_Evo", _test_autoskill_resonance_and_evo)
	_run_case("Enemy_Pooling_And_Spatial_Grid", _test_enemy_pooling_and_spatial_grid)
	_run_case("Draft_Lock_Banish_And_AutoSkill_Cap", _test_draft_lock_banish_and_cap)
	_run_case("Synergy_Tier2_Procs_And_ControlSlacker", _test_synergy_tier2_and_control_slacker)
	_run_case("Expanded_Achievements_HUD_CD_And_Loadout_Entry", _test_achievements_hud_and_loadout)
	_run_case("BossRush_Full_3Boss_Gauntlet_And_Record", _test_boss_rush_full_gauntlet)
	_run_case("Balance_RarityPyramid_And_BossAntiMelt", _test_balance_rarity_and_boss_anti_melt)
	_run_case("Relic_R07_Card_Art_And_Cutout_VFX_1_5s", _test_r07_card_and_cutout_vfx)
	_run_case("All_NonGenerated_Skills_And_Relics_Have_VFX", _test_all_meme_vfx_coverage)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	RunConfig.clear_heat_affixes()
	RunConfig.clear_gemini_contract()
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
	RunConfig.clear_heat_affixes()
	RunConfig.clear_gemini_contract()
	TimeManager.reset()
	DamagePipeline.reset()
	var t0: int = Time.get_ticks_usec()
	var res_var: Variant = fn.call()
	var err: String = res_var as String if (res_var is String) else "测试函数运行时异常中止"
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

func _test_autoskill_resonance_and_evo() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager

	if wc.auto_skill_director == null:
		arena.free()
		return "WeaponController.auto_skill_director 未初始化"

	lvl.grant_relic_by_id(&"S04_HUPOWANG")
	lvl.grant_relic_by_id(&"S11_COME_HERE")
	var owned_cnt: int = wc.auto_skill_director.get_owned_auto_skill_count()
	var snaps: Array[Dictionary] = wc.get_auto_skill_hud_snapshots()

	# 验证 W01 主键切换为 R07 后与 W03(R03) 彻底解耦，互不抢钥匙
	for _i: int in range(5):
		wc.upgrade_or_add_weapon(_WEAPON_W01)
		wc.upgrade_or_add_weapon(_WEAPON_W03)
		wc.upgrade_or_add_weapon(_WEAPON_W02)
		wc.upgrade_or_add_weapon(_WEAPON_W04)
	lvl.grant_relic_by_id(&"R07")
	lvl.grant_relic_by_id(&"R03")
	lvl.grant_relic_by_id(&"R02")
	lvl.grant_relic_by_id(&"R04")

	var w01_ready_by_r07: bool = lvl._has_evolution_key_relic(_WEAPON_W01)
	var w03_ready_by_r03: bool = lvl._has_evolution_key_relic(_WEAPON_W03)
	var w01_evo_ok: bool = wc.evolve_weapon(&"W01", _WEAPON_W01.evolved_weapon_data)
	var w03_evo_ok: bool = wc.evolve_weapon(&"W03", _WEAPON_W03.evolved_weapon_data)
	var w02_res: bool = wc.is_w02_arc_overload_active()
	var w04_res: bool = wc.is_w04_dual_convoy_active()
	arena.free()

	if owned_cnt < 2 or snaps.size() < 2:
		return "AutoSkillDirector 委托状态异常 (owned=%d, snaps=%d)" % [owned_cnt, snaps.size()]
	if not w01_ready_by_r07 or not w03_ready_by_r03 or not w01_evo_ok or not w03_evo_ok:
		return "W01(R07)/W03(R03) 解耦超进化失败 (w01_key=%s, w03_key=%s, w01_evo=%s, w03_evo=%s)" % [
			str(w01_ready_by_r07), str(w03_ready_by_r03), str(w01_evo_ok), str(w03_evo_ok)
		]
	if not w02_res or not w04_res:
		return "W02+R02 / W04+R04 满级隐藏共鸣未激活 (w02=%s, w04=%s)" % [str(w02_res), str(w04_res)]
	return ""

func _test_enemy_pooling_and_spatial_grid() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController
	wd.enabled = false

	var e1: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, player.global_position + Vector2(120.0, 0.0))
	var e2: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, player.global_position + Vector2(-120.0, 40.0))
	var e3: EnemyBase = wd.spawn_enemy_data(_DATA_WARRIOR, player.global_position + Vector2(0.0, 160.0))
	var slime_key: StringName = WaveDirector.get_enemy_pool_key(&"slime")
	var has_pool: bool = PoolManager.has_pool(slime_key)
	var active_before: int = PoolManager.get_active_count(slime_key)
	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), player.global_position, 400.0)
	var all_alive: Array[EnemyBase] = EnemyBase.get_all_alive_enemies(get_tree())

	# 击杀 1 只史莱姆，触发延迟回收回调并验证回归对象池而不是被销毁
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 9999.0, 0.0, 1.5, false)
	DamagePipeline.process_damage(kill_ctx, e1, 1.0, 1.0)
	if e1.is_dead:
		e1._despawn_self()
	var active_after_kill: int = PoolManager.get_active_count(slime_key)
	var e1_still_valid: bool = is_instance_valid(e1) and not e1.visible

	# 再次生成 1 只史莱姆，验证复用回收节点（实例被重新激活）
	var e4: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, player.global_position + Vector2(90.0, -90.0))
	var active_after_reuse: int = PoolManager.get_active_count(slime_key)
	var reused_alive: bool = e4 != null and e4.is_alive() and e4.visible and e4.current_hp >= e4.max_hp * 0.99
	var reused_same_instance: bool = (e4 == e1)
	arena.free()

	if e1 == null or e2 == null or e3 == null or not has_pool or active_before != 2:
		return "普通小怪对象池初始化或活跃计数异常 (has_pool=%s, active_before=%d)" % [str(has_pool), active_before]
	if nearby.size() < 3 or all_alive.size() < 3:
		return "空间哈希网格查询遗漏目标 (nearby=%d, all_alive=%d)" % [nearby.size(), all_alive.size()]
	if active_after_kill != 1 or not e1_still_valid:
		return "击杀小怪未正确归还对象池 (active_after_kill=%d, valid_hidden=%s)" % [active_after_kill, str(e1_still_valid)]
	if active_after_reuse != 2 or not reused_alive or not reused_same_instance:
		return "回收池实例复用异常 (active=%d, alive=%s, same_inst=%s)" % [
			active_after_reuse, str(reused_alive), str(reused_same_instance)
		]
	return ""

func _test_draft_lock_banish_and_cap() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var screen: LevelUpScreen = arena.get_node("LevelUpScreen") as LevelUpScreen
	lvl.set_rng_seed(90909)

	lvl.queue_bonus_drafts(1)
	var choices_0: Array[LevelUpManager.DraftCard] = lvl.get_current_choices()
	if choices_0.size() < 2 or not screen.is_open():
		arena.free()
		return "初始选卡未正常弹出 (choices=%d, open=%s)" % [choices_0.size(), str(screen.is_open())]

	var lock_id: StringName = choices_0[0].id
	var banish_id: StringName = choices_0[1].id
	var lock_on: bool = lvl.toggle_lock_choice(0)
	var banished_ok: bool = lvl.banish_choice(1)
	var banishes_left: int = lvl.banishes_remaining
	var reroll_ok: bool = lvl.reroll_current_draft()
	var choices_after: Array[LevelUpManager.DraftCard] = lvl.get_current_choices()
	var lock_preserved: bool = false
	var banish_leaked: bool = false
	for c: LevelUpManager.DraftCard in choices_after:
		if c.id == lock_id:
			lock_preserved = true
		if c.id == banish_id:
			banish_leaked = true
	lvl.apply_choice(0)

	# 塞满 5 个自动绝技槽位，验证不再向牌池投放第 6 个未持有自动绝技
	var five_auto: Array[StringName] = [
		&"S04_HUPOWANG",
		&"S05_SUPER_PIE",
		&"S06_MEETING_PULL",
		&"S10_DRAGON_DANMAKU_CARP",
		&"S11_COME_HERE",
	]
	for sid: StringName in five_auto:
		lvl.grant_relic_by_id(sid)
	var owned_auto: int = lvl.get_owned_auto_skill_count()
	var unowned_auto_offered: bool = false
	for _round: int in range(6):
		var cands: Array[LevelUpManager.DraftCard] = lvl.generate_draft_choices(4)
		for cand: LevelUpManager.DraftCard in cands:
			if LevelUpManager.is_auto_skill_relic_id(cand.id) and not five_auto.has(cand.id):
				unowned_auto_offered = true
				break
		if unowned_auto_offered:
			break
	arena.free()

	if not lock_on or not banished_ok or banishes_left != LevelUpManager.DEFAULT_BANISHES_PER_RUN - 1 or not reroll_ok:
		return "锁定/拉黑/刷新基础调用异常 (lock=%s, banish=%s, left=%d, reroll=%s)" % [
			str(lock_on), str(banished_ok), banishes_left, str(reroll_ok)
		]
	if not lock_preserved or banish_leaked:
		return "锁定保留或拉黑过滤失效 (lock_preserved=%s, banish_leaked=%s)" % [str(lock_preserved), str(banish_leaked)]
	if owned_auto != LevelUpManager.MAX_AUTO_SKILL_SLOTS or unowned_auto_offered:
		return "自动绝技 5 槽位上限未生效 (owned=%d, unowned_offered=%s)" % [owned_auto, str(unowned_auto_offered)]
	return ""

func _test_synergy_tier2_and_control_slacker() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var syn: SynergyManager = arena.get_node("SynergyManager") as SynergyManager
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 1) 雷电弹幕流 2 阶（W02 + R01 + R02 + R21 = 4 标签）-> 冲刺触发连锁青雷弧光
	lvl.grant_relic_by_id(&"R01")
	lvl.grant_relic_by_id(&"R02")
	lvl.grant_relic_by_id(&"R21")
	var e_near: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, player.global_position + Vector2(110.0, 0.0))
	var hp_before_dash: float = e_near.current_hp
	player.try_start_dash(Vector2.RIGHT)
	var thunder_procs: int = syn.thunder_dash_procs_triggered
	var dash_hurt_enemy: bool = e_near.current_hp < hp_before_dash

	# 2) 摸鱼续命流 2 阶（R21 + R08 + R14 + R24 + S03 >= 4 标签）-> 满血溢疗 60% 转化为临时护盾
	lvl.grant_relic_by_id(&"R08")
	lvl.grant_relic_by_id(&"R14")
	lvl.grant_relic_by_id(&"R24")
	lvl.grant_relic_by_id(&"S03_DEATH_DEFY")
	var overheal_ratio: float = player.overheal_to_shield_ratio
	player.current_hp = player.max_hp
	player.heal(30.0)
	var shield_after_overheal: float = player.get_temp_shield_hp()

	# 3) 第 4 羁绊：控场摸鱼流 2 阶 -> 自动绝技 CD -15% + 对减速目标附加 18% 真实派生伤害
	lvl.grant_relic_by_id(&"S06_MEETING_PULL")
	lvl.grant_relic_by_id(&"S11_COME_HERE")
	lvl.grant_relic_by_id(&"S13_TIME_ALMOST_UP")
	lvl.grant_relic_by_id(&"S16_WINTER_IS_COMING")
	var ctrl_tier: int = syn.get_synergy_tier(SynergyManager.SYNERGY_CONTROL_SLACKER)
	var auto_cd_mult: float = wc.auto_skill_director.auto_skill_cooldown_multiplier
	var e_cc: EnemyBase = wd.spawn_enemy_data(_DATA_WARRIOR, player.global_position + Vector2(-140.0, 0.0))
	e_cc.max_hp = 500.0
	e_cc.current_hp = 500.0
	e_cc.apply_frost_slow(0.5, 3.0)
	var hit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 50.0, 0.0, 1.5, false)
	DamagePipeline.process_damage(hit_ctx, e_cc, 1.0, 1.0)
	var cc_procs: int = syn.control_bonus_procs_triggered
	var cc_extra_dmg_applied: bool = e_cc.current_hp < 448.0
	arena.free()

	if thunder_procs < 1 or not dash_hurt_enemy:
		return "雷电弹幕流 2 阶冲刺连锁雷弧未触发 (procs=%d, hurt=%s)" % [thunder_procs, str(dash_hurt_enemy)]
	if overheal_ratio < 0.49 or shield_after_overheal < 14.0:
		return "摸鱼续命流 2 阶溢疗转护盾未生效 (ratio=%.2f, shield=%.1f)" % [overheal_ratio, shield_after_overheal]
	if ctrl_tier < 2 or auto_cd_mult > 0.89 or cc_procs < 1 or not cc_extra_dmg_applied:
		return "第4羁绊控场摸鱼流异常 (tier=%d, cd_mult=%.2f, cc_procs=%d, extra=%s)" % [
			ctrl_tier, auto_cd_mult, cc_procs, str(cc_extra_dmg_applied)
		]
	return ""

func _test_achievements_hud_and_loadout() -> String:
	var ach_count: int = SaveManager.ACHIEVEMENT_CATALOG.size()
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	lvl.grant_relic_by_id(&"S03_DEATH_DEFY")
	lvl.grant_relic_by_id(&"S04_HUPOWANG")
	hud.refresh_status()
	var cd_pills: int = hud.get_auto_skill_cd_count()
	arena.free()

	var menu: Control = _MAIN_MENU_SCENE.instantiate() as Control
	add_child(menu)
	menu.free()

	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	var has_br_btn: bool = loadout.get_boss_rush_mode_button() != null
	loadout.select_mode(RunConfig.StageMode.BOSS_RUSH)
	var is_br_selected: bool = RunConfig.is_boss_rush_mode()
	var mode_label: String = RunConfig.get_mode_label()
	loadout.free()

	if ach_count < 20:
		return "成就目录数量未扩展至 ≥20 (实际 %d)" % ach_count
	if cd_pills < 2:
		return "CombatHUD 左上角自动绝技冷却胶囊条未显示 (count=%d)" % cd_pills
	if not has_br_btn or not is_br_selected or not mode_label.contains("Boss Rush"):
		return "LoadoutSelectScreen Boss Rush 模式入口异常 (btn=%s, selected=%s, label=%s)" % [
			str(has_br_btn), str(is_br_selected), mode_label
		]
	return ""

func _test_boss_rush_full_gauntlet() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.set_mode(RunConfig.StageMode.BOSS_RUSH)
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var draft_ui: LevelUpScreen = arena.get_node("LevelUpScreen") as LevelUpScreen
	var result_ui: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var run_state: RunState = arena.call(&"get_run_state") as RunState

	var started_br: bool = wd.is_boss_rush_mode()
	var start_wpn_lv3: bool = wc.get_weapon_level(&"W01") >= RunConfig.BOSS_RUSH_START_WEAPON_LEVEL
	var start_ult_ok: bool = run_state.ult_energy >= 49.0
	var start_gold_ok: bool = run_state.gold >= RunConfig.BOSS_RUSH_START_GOLD
	var ev_disabled: bool = not ev_dir.enabled
	var opening_draft_open: bool = draft_ui.is_open()
	var drafts_completed: int = 0
	var guard: int = 0
	while lvl.is_draft_open() and guard < 16:
		guard += 1
		if lvl.apply_choice(0) != null:
			drafts_completed += 1
	var unpaused_after_drafts: bool = TimeManager.combat_scale > 0.99

	# 第 1 轮：暴走奶龙（1.25x HP + 写字楼主场 + P2 召唤 KPI 监工 + 90s 内速杀送免单券与中场黑市）
	run_state.elapsed_sec = 42.5
	var b1: EnemyBase = wd.advance_boss_rush_intermission_now()
	var r1_hp_ok: bool = (b1 is EnemyBossNailong) and b1.max_hp >= 20500.0 * 1.20 and wd.get_boss_rush_round() == 1
	var r1_stage_ok: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE1_CYBER_OFFICE
	b1.current_hp = b1.max_hp * 0.40
	wd.step_director(0.25)
	var r1_p2_elite_spawned: bool = wd.get_live_enemy_count() >= 2
	player.current_hp = player.max_hp * 0.40
	var hp_before_inter: float = player.current_hp
	var gold_before_inter: int = run_state.gold
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 999999.0, 0.0, 1.5, false)
	DamagePipeline.process_damage(kill_ctx, b1, 1.0, 1.0)
	var r1_intermission_ok: bool = (
		not result_ui.is_open()
		and wd.is_boss_rush_intermission()
		and wd.was_last_boss_rush_round_speed_kill()
		and run_state.black_market_free_vouchers >= 1
		and arena.call(&"get_boss_rush_intermission_market_node") != null
		and player.current_hp > hp_before_inter
		and run_state.gold >= gold_before_inter + RunConfig.BOSS_RUSH_INTERMISSION_GOLD + RunConfig.BOSS_RUSH_SPEED_KILL_BONUS_GOLD
	)
	hud.refresh_status()
	var inter_hud_title: String = hud.get_stage_title_text()

	# 第 2 轮：AI 降本增效核心（1.55x HP + 自动切入二关机房主题 + 90s 超期狂暴验证）
	run_state.elapsed_sec = 98.0
	var b2: EnemyBase = wd.advance_boss_rush_intermission_now()
	var r2_hp_ok: bool = (b2 is EnemyBossAICore) and b2.max_hp >= 16800.0 * 1.50 and wd.get_boss_rush_round() == 2
	var r2_stage_ok: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM
	var b2_speed_before_enrage: float = b2.move_speed
	wd.step_director(RunConfig.BOSS_RUSH_PAR_TIME_SEC + 1.0)
	var r2_enrage_ok: bool = wd.is_boss_rush_round_enraged() and b2.move_speed > b2_speed_before_enrage * 1.15
	DamagePipeline.process_damage(kill_ctx, b2, 1.0, 1.0)
	var r2_intermission_ok: bool = (not result_ui.is_open()) and wd.is_boss_rush_intermission()

	# 第 3 轮：年兽机甲 · 岁末裁决者（1.85x HP + 切入第三关赛博春节不夜城 + 终局绩效评定与纪录持久化）
	run_state.elapsed_sec = 165.0
	var b3: EnemyBase = wd.advance_boss_rush_intermission_now()
	var r3_hp_ok: bool = (b3 is EnemyBossNian) and b3.max_hp >= 17200.0 * 1.80 and wd.get_boss_rush_round() == 3
	var r3_stage_ok: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	DamagePipeline.process_damage(kill_ctx, b3, 1.0, 1.0)

	var victory_open: bool = result_ui.is_open() and result_ui.was_victory()
	var endless_hidden_in_br: bool = not result_ui.endless_button.visible
	var stats_has_grade: bool = result_ui.get_stats_text().contains("年终述职绩效")
	var clears_cnt: int = SaveManager.boss_rush_clears
	var best_sec: float = SaveManager.best_boss_rush_sec
	var br_ach: bool = SaveManager.is_achievement_unlocked("boss_rush_clear")
	var nailong_ach: bool = SaveManager.is_achievement_unlocked("boss_nailong_slayer")
	var nian_ach: bool = SaveManager.is_achievement_unlocked("boss_nian_slayer")
	arena.free()
	var stage_restored: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE1_CYBER_OFFICE

	if not started_br or not start_wpn_lv3 or not start_ult_ok or not start_gold_ok or not ev_disabled or not opening_draft_open:
		return "Boss Rush 初始化异常 (br=%s, lv3=%s, ult=%s, gold=%s, ev_off=%s, draft_open=%s)" % [
			str(started_br), str(start_wpn_lv3), str(start_ult_ok), str(start_gold_ok), str(ev_disabled), str(opening_draft_open)
		]
	if drafts_completed != RunConfig.BOSS_RUSH_START_DRAFTS or not unpaused_after_drafts:
		return "开局 5 连抽构筑未完整结算 (done=%d, unpaused=%s)" % [drafts_completed, str(unpaused_after_drafts)]
	if not r1_hp_ok or not r1_stage_ok or not r1_p2_elite_spawned or not r1_intermission_ok or not inter_hud_title.contains("年终述职"):
		return "第 1 轮暴走奶龙 / P2 援军 / 中场黑市异常 (hp=%s, stg=%s, elite=%s, inter=%s, hud=%s)" % [
			str(r1_hp_ok), str(r1_stage_ok), str(r1_p2_elite_spawned), str(r1_intermission_ok), inter_hud_title
		]
	if not r2_hp_ok or not r2_stage_ok or not r2_enrage_ok or not r2_intermission_ok:
		return "第 2 轮强化 AI 核心 / 机房切图 / 90s 狂暴异常 (hp=%s, stg=%s, enrage=%s, inter2=%s)" % [
			str(r2_hp_ok), str(r2_stage_ok), str(r2_enrage_ok), str(r2_intermission_ok)
		]
	if not r3_hp_ok or not r3_stage_ok or not victory_open or not endless_hidden_in_br or not stats_has_grade:
		return "第 3 轮年兽机甲 / 春节不夜城切图 / 绩效结算异常 (hp=%s, stg=%s, vic=%s, no_endless=%s, grade=%s)" % [
			str(r3_hp_ok), str(r3_stage_ok), str(victory_open), str(endless_hidden_in_br), str(stats_has_grade)
		]
	if clears_cnt < 1 or best_sec < 160.0 or not br_ach or not nailong_ach or not nian_ach or not stage_restored:
		return "Boss Rush 纪录/成就/关卡恢复异常 (clears=%d, best=%.1f, br_ach=%s, nailong_ach=%s, nian_ach=%s, restored=%s)" % [
			clears_cnt, best_sec, str(br_ach), str(nailong_ach), str(nian_ach), str(stage_restored)
		]
	return ""

func _test_balance_rarity_and_boss_anti_melt() -> String:
	# 1) 验证全部 34 件遗物/技能遵循合理肉鸽稀有度金字塔，且 R21 影分身升格为传说（上限 2 层）
	var counts: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0}
	var r21_ok: bool = false
	for path: String in LevelUpManager.DEFAULT_RELIC_PATHS:
		var res: Resource = ResourceLoader.load(path)
		if res is RelicData:
			var r: RelicData = res as RelicData
			counts[r.rarity] = int(counts.get(r.rarity, 0)) + 1
			if r.id == &"R21":
				r21_ok = (r.rarity == 3 and r.max_stacks == 2)
	var pyramid_ok: bool = (
		int(counts[0]) >= 6
		and int(counts[1]) >= 10
		and int(counts[2]) >= 6
		and int(counts[3]) >= 5
		and int(counts[3]) <= 8
	)
	if not pyramid_ok or not r21_ok:
		return "稀有度金字塔或 R21 评级异常 (counts=%s, r21_ok=%s)" % [str(counts), str(r21_ok)]

	# 2) 验证重构后的 Boss 防瞬秒防线：登场 1.2s 霸体减伤 + 易伤上限 1.20× + 6% 单击软上限 + 15% 窗口爆发阻尼（0.35 溢出）
	var constants_ok: bool = (
		is_equal_approx(EnemyBase.BOSS_ENTRANCE_ARMOR_SEC, 1.2)
		and is_equal_approx(EnemyBase.BOSS_SINGLE_HIT_SOFT_CAP_RATIO, 0.06)
		and is_equal_approx(EnemyBase.BOSS_WINDOW_DPS_CAP_RATIO, 0.15)
		and is_equal_approx(EnemyBase.BOSS_WINDOW_OVERFLOW_MULT, 0.35)
	)
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var boss: EnemyBase = wd.force_spawn_boss()
	var base_hp_ok: bool = boss != null and boss.max_hp >= 13500.0
	var entrance_on: bool = boss != null and boss.is_boss_entrance_armor_active()
	boss.apply_vulnerability(2.5, 4.0)
	var vuln_capped: bool = boss.get_vulnerability_multiplier() <= EnemyBase.BOSS_VULN_CAP + 0.001

	# 登场护盾期吃一发 3000 原始爆发伤害 -> 受 65% 登场减伤 + 6% 单击软上限压制，掉血应 < 8% MaxHP
	var hp0: float = boss.current_hp
	var burst_ctx: AttackContext = DamagePipeline.create_primary_context(&"S17_DAIPAI", 3000.0, 0.0, 1.5, false)
	DamagePipeline.process_damage(burst_ctx, boss, 1.0, 1.0)
	var entrance_loss_ratio: float = (hp0 - boss.current_hp) / maxf(boss.max_hp, 1.0)
	var entrance_mitigated: bool = boss.is_alive() and entrance_loss_ratio < 0.08

	# 解除登场霸体后同帧连续灌入 6 发 1200 爆发（合计 7200 原始伤害）-> 放宽后的 15% 窗口 + 0.35 溢出应打出可观压制（>3000）同时防止瞬间融化（<5200）
	boss.set_boss_entrance_armor_timer(0.0)
	var hp_mid: float = boss.current_hp
	for _i: int in range(6):
		var hit_c: AttackContext = DamagePipeline.create_primary_context(&"S10_DRAGON_DANMAKU_CARP", 1200.0, 0.0, 1.5, false)
		DamagePipeline.process_damage(hit_c, boss, 1.0, 1.0)
	var window_loss: float = hp_mid - boss.current_hp
	var window_mitigated: bool = boss.is_alive() and window_loss > 3000.0 and window_loss < 5200.0 and boss.current_hp > boss.max_hp * 0.65
	arena.free()

	if not constants_ok or not base_hp_ok or not entrance_on or not vuln_capped or not entrance_mitigated or not window_mitigated:
		return "Boss 防瞬秒护甲异常 (const=%s, hp_ok=%s, ent=%s, vuln_cap=%s, ent_loss=%.3f, win_loss=%.1f)" % [
			str(constants_ok), str(base_hp_ok), str(entrance_on), str(vuln_capped), entrance_loss_ratio, window_loss
		]
	return ""

func _test_r07_card_and_cutout_vfx() -> String:
	# 1) 验证 R07 选卡封面图已替换为新素材1（512x268 标准卡面）且透明人物抠图 vfx_r07_red_scarf.png（384x384）具备健康透明通道
	var card_tex: Texture2D = PlaceholderArt.resolve_card_art(&"R07", 1, null, null)
	if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
		return "R07 选卡封面图未正确替换为 512x268 新素材1 (w=%d, h=%d)" % [
			card_tex.get_width() if card_tex != null else 0,
			card_tex.get_height() if card_tex != null else 0,
		]
	RelicRedScarfVFX.clear_texture_cache()
	var cutout_tex: Texture2D = RelicRedScarfVFX.get_cutout_texture()
	if cutout_tex == null:
		return "未能加载 R07 透明人物抠图 vfx_r07_red_scarf.png"
	var img: Image = cutout_tex.get_image()
	if img == null or img.get_width() != 384 or img.get_height() != 384:
		return "R07 透明人物抠图尺寸应为 384x384 (actual=%s)" % [str(img.get_size()) if img != null else "null"]
	var total_px: int = img.get_width() * img.get_height()
	var trans_px: int = 0
	var opaque_px: int = 0
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var a: float = img.get_pixel(x, y).a
			if a < 0.08:
				trans_px += 1
			elif a > 0.80:
				opaque_px += 1
	var trans_ratio: float = float(trans_px) / float(total_px)
	var opaque_ratio: float = float(opaque_px) / float(total_px)
	if trans_ratio < 0.20 or trans_ratio > 0.78 or opaque_ratio < 0.25:
		return "R07 人物抠图透明像素占比异常 (trans=%.1f%%, opaque=%.1f%%)" % [trans_ratio * 100.0, opaque_ratio * 100.0]

	# 2) 模拟选卡获得 R07，验证自动生成持续 1.50 秒的人物抠图特效、跟随主角并在 1.50 秒后精准结束
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var spawned_ref: Array[RelicRedScarfVFX] = []
	lvl.r07_pickup_vfx_spawned.connect(func(v: RelicRedScarfVFX) -> void: spawned_ref.append(v))

	var stacks: int = lvl.grant_relic_by_id(&"R07")
	var vfx: RelicRedScarfVFX = lvl.get_active_r07_vfx()
	if stacks != 1 or spawned_ref.size() != 1 or vfx == null or vfx.get_rendered_texture() == null:
		arena.free()
		return "选卡获得 R07 未正确触发人物抠图特效 (stacks=%d, sig=%d, vfx=%s)" % [stacks, spawned_ref.size(), str(vfx != null)]
	if not is_equal_approx(vfx.get_duration(), 1.50):
		arena.free()
		return "R07 人物抠图特效持续时间应为 1.50s (actual=%.2f)" % vfx.get_duration()

	var finished_flag: Array[bool] = [false]
	vfx.finished.connect(func() -> void: finished_flag[0] = true)
	player.global_position += Vector2(120.0, -45.0)
	var done_mid1: bool = vfx.step_vfx(0.60)
	var followed_ok: bool = vfx.global_position.distance_to(player.global_position) < 1.0
	var done_mid2: bool = vfx.step_vfx(0.85) # 累计 1.45s < 1.50s，仍应持续
	var done_end: bool = vfx.step_vfx(0.10)  # 累计 1.55s >= 1.50s，应结束释放
	var still_active_after: bool = lvl.get_active_r07_vfx() != null
	arena.free()

	if done_mid1 or done_mid2 or not followed_ok or not done_end or not finished_flag[0] or still_active_after:
		return "R07 人物抠图特效 1.5s 生命周期或跟随异常 (mid1=%s, mid2=%s, follow=%s, end=%s, sig=%s, active=%s)" % [
			str(done_mid1), str(done_mid2), str(followed_ok), str(done_end), str(finished_flag[0]), str(still_active_after)
		]
	return ""

func _test_all_meme_vfx_coverage() -> String:
	MemeShowcaseVFX.clear_texture_cache()
	# 1) 验证全部 10 张新增透明底抠图可正常加载且具备有效透明通道
	var cutout_ids: Array[StringName] = [
		&"R01", &"R03", &"R14", &"R15", &"R16", &"R20", &"R22", &"R23",
		&"S06_MEETING_PULL", &"S22_CRAZY_THURSDAY",
	]
	for cid: StringName in cutout_ids:
		var tex: Texture2D = MemeShowcaseVFX.resolve_showcase_texture(cid)
		if tex == null:
			return "未能加载梗图透明抠图 %s" % String(cid)
		var img: Image = tex.get_image()
		if img == null or img.get_width() != 320 or img.get_height() != 320:
			return "梗图透明抠图 %s 尺寸异常 (%s)" % [String(cid), str(img.get_size()) if img != null else "null"]
		var sample_trans: int = 0
		var sample_opaque: int = 0
		for sy: int in range(0, 320, 8):
			for sx: int in range(0, 320, 8):
				var a: float = img.get_pixel(sx, sy).a
				if a < 0.08:
					sample_trans += 1
				elif a > 0.80:
					sample_opaque += 1
		if sample_trans < 250 or sample_opaque < 250:
			return "梗图透明抠图 %s 透明分布异常 (trans=%d, opaque=%d)" % [String(cid), sample_trans, sample_opaque]

	# 2) 验证我方程序生成图严格排除，不触发梗图浮现特效
	for excl_id: StringName in MemeShowcaseVFX.EXCLUDED_GENERATED_IDS:
		if MemeShowcaseVFX.has_showcase_for(excl_id):
			return "程序生成图 %s 不应注册到 MemeShowcaseVFX" % String(excl_id)

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var sc: SkillController = arena.get_node("SkillController") as SkillController

	# 选中 R08（程序生成图）不得生成梗图特效
	lvl.grant_relic_by_id(&"R08")
	if lvl.get_active_meme_vfx() != null:
		arena.free()
		return "程序生成图 R08 选中时不应生成 MemeShowcaseVFX"

	# 3) 验证全部非生成图被动遗物与保命秘技在选中时均弹出 1.5s 主题特效
	var pickup_relics: Array[StringName] = [
		&"R01", &"R02", &"R03", &"R04", &"R07",
		&"R14", &"R15", &"R16", &"R17", &"R18", &"R19",
		&"R20", &"R21", &"R22", &"R23", &"R24", &"R25", &"R26",
		&"S03_DEATH_DEFY",
	]
	for rid: StringName in pickup_relics:
		var got: int = lvl.grant_relic_by_id(rid)
		var vfx: Node2D = lvl.get_active_meme_vfx()
		if got < 1 or vfx == null:
			arena.free()
			return "选中实拍/梗图遗物 %s 未生成特效 (got=%d)" % [String(rid), got]
		if vfx is MemeShowcaseVFX:
			var mv: MemeShowcaseVFX = vfx as MemeShowcaseVFX
			if mv.card_id != rid or mv.get_rendered_texture() == null or not is_equal_approx(mv.get_duration(), 1.50):
				arena.free()
				return "遗物 %s 梗图特效属性异常 (id=%s, dur=%.2f)" % [String(rid), String(mv.card_id), mv.get_duration()]

	# 验证实拍强化卡 boost_overclock 选中触发特效，且 1.5s 后精准结束回收
	var ov_vfx: MemeShowcaseVFX = lvl.spawn_meme_pickup_vfx(&"boost_overclock", 1)
	if ov_vfx == null or ov_vfx.get_rendered_texture() == null:
		arena.free()
		return "boost_overclock 选卡梗图特效未触发"
	if ov_vfx.step_vfx(0.80) or not ov_vfx.step_vfx(0.75):
		arena.free()
		return "boost_overclock 1.5s 生命周期异常"

	# 4) 验证主动技能 S01/S02 与自动技能 S06/S22 在发动时均生成梗图特效
	if not sc.activate_skill_by_id(&"S01") or sc.get_active_skill_meme_vfx() == null or sc.get_active_skill_meme_vfx().card_id != &"S01":
		arena.free()
		return "主动技能 S01 发动时未生成梗图特效"
	if not sc.activate_skill_by_id(&"S02") or sc.get_active_skill_meme_vfx() == null or sc.get_active_skill_meme_vfx().card_id != &"S02":
		arena.free()
		return "主动技能 S02 发动时未生成梗图特效"

	lvl.grant_relic_by_id(&"S06_MEETING_PULL")
	var children_before_s06: int = arena.get_child_count()
	wc.trigger_meeting_pull(player.global_position + Vector2(120.0, 0.0))
	var found_s06_meme: bool = false
	for i: int in range(children_before_s06, arena.get_child_count()):
		var ch: Node = arena.get_child(i)
		if ch is MemeShowcaseVFX and (ch as MemeShowcaseVFX).card_id == &"S06_MEETING_PULL":
			found_s06_meme = true
			break
	if not found_s06_meme:
		arena.free()
		return "S06_MEETING_PULL 发动时未在拉扯中心生成透明贴纸特效"

	lvl.grant_relic_by_id(&"S22_CRAZY_THURSDAY")
	var crate: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(120.0, 0.0))
	var children_before_s22: int = arena.get_child_count()
	crate.trigger_pickup(SkillCrazyThursdayEntity.RewardKind.BUCKET_HEAL)
	var found_s22_meme: bool = false
	for i: int in range(children_before_s22, arena.get_child_count()):
		var ch: Node = arena.get_child(i)
		if ch is MemeShowcaseVFX and (ch as MemeShowcaseVFX).card_id == &"S22_CRAZY_THURSDAY":
			found_s22_meme = true
			break
	arena.free()
	if not found_s22_meme:
		return "S22_CRAZY_THURSDAY 发动时未生成 V我50 透明贴纸特效"
	return ""

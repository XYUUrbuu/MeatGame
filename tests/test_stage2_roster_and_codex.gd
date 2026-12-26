extends Node
## 阶段二内容扩容（3 名可选角色 + 二关《霓虹服务器机房》与新 Boss《AI 降本增效核心》+ 梗王图鉴）自动化验收套件（6 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage2_roster_codex.json"
const _LOG_MODULE: String = "TestStage2RosterCodex"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段二多角色 / 二关 Boss / 梗王图鉴验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("Roster_Sprites_And_Character_Loadouts", _test_roster_and_loadouts)
	_run_case("SaveManager_Character_And_Stage_Unlocks", _test_unlocks_and_persistence)
	_run_case("Stage2_Map_And_Boss_AICore_Phase2", _test_stage2_and_ai_core_phase2)
	_run_case("Boss_AICore_Danmaku_IsBoss_Graze_Plus12", _test_ai_core_graze)
	_run_case("Boss_AICore_Defeat_Triggers_Victory", _test_ai_core_defeat_victory)
	_run_case("Codex_Discovery_Persistence_And_UI", _test_codex_and_menus)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	TimeManager.reset()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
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

func _test_roster_and_loadouts() -> String:
	# 1. 校验 3 名角色三向高清精灵（>= 128×128，现已升级 512×512）与头像贴图
	for cid: int in [RunConfig.CharacterId.LIN_JIABAN, RunConfig.CharacterId.JUAN_AQIANG, RunConfig.CharacterId.CYBER_MONK]:
		for facing: int in [0, 1, 2]:
			var spr: Texture2D = PlaceholderArt.get_character_sprite(cid, facing)
			if spr == null or spr.get_width() < 128 or spr.get_height() < 128:
				return "角色 %d 朝向 %d 精灵贴图尺寸应 >= 128×128" % [cid, facing]
		var port: Texture2D = PlaceholderArt.get_character_portrait(cid)
		if port == null or port.get_width() < 64:
			return "角色 %d 头像贴图无效" % cid

	# 2. 波奇进局：初始 W02 Lv.2，额外弹道 +1，暴击 +10%，移速 +12%，基础 HP 85
	RunConfig.selected_character = RunConfig.CharacterId.JUAN_AQIANG
	var arena_juan: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_juan)
	var pj: PlayerController = arena_juan.get_node("Player") as PlayerController
	var wj: WeaponController = arena_juan.get_node("WeaponController") as WeaponController
	var hj: CombatHUD = arena_juan.get_node("CombatHUD") as CombatHUD
	var j_hp: float = pj.max_hp
	var j_spd: float = pj.move_speed
	var j_crit: float = pj.get_base_crit_chance()
	var j_proj: int = wj.bonus_projectile_count
	var j_w02_lv: int = wj.get_weapon_level(&"W02")
	var j_name: String = hj.portrait_name_label.text
	arena_juan.free()

	if not is_equal_approx(j_hp, 85.0):
		return "波奇基础 HP 应为 85，实际 %.1f" % j_hp
	if absf(j_spd - 280.0 * 1.12) > 0.2:
		return "波奇基础移速应为 313.6，实际 %.1f" % j_spd
	if j_crit < 0.199 or j_proj != 1 or j_w02_lv != 2 or j_name != "波奇":
		return "波奇被动/初始武器/HUD 身份异常 (crit=%.2f, proj=%d, w02=%d, name=%s)" % [j_crit, j_proj, j_w02_lv, j_name]

	# 3. 星野进局：初始 W01 Lv.2，HP 135 (+35)，拾取半径 +35%，投射物与范围 +20%
	RunConfig.selected_character = RunConfig.CharacterId.CYBER_MONK
	var arena_hoshino: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_hoshino)
	var pm: PlayerController = arena_hoshino.get_node("Player") as PlayerController
	var wm: WeaponController = arena_hoshino.get_node("WeaponController") as WeaponController
	var hm: CombatHUD = arena_hoshino.get_node("CombatHUD") as CombatHUD
	var m_hp: float = pm.max_hp
	var m_pickup: float = pm.get_pickup_radius_px()
	var m_size: float = wm.bonus_projectile_size_multiplier
	var m_range: float = wm.bonus_range_multiplier
	var m_w01_lv: int = wm.get_weapon_level(&"W01")
	var m_has_w03: bool = wm.has_weapon(&"W03")
	var m_name: String = hm.portrait_name_label.text
	arena_hoshino.free()

	if not is_equal_approx(m_hp, 135.0):
		return "星野最大 HP 应为 135，实际 %.1f" % m_hp
	if absf(m_pickup - 140.0 * 1.35) > 0.5:
		return "星野拾取半径应为 189px，实际 %.1f" % m_pickup
	if absf(m_size - 1.20) > 0.01 or absf(m_range - 1.20) > 0.01 or m_w01_lv != 2 or m_has_w03 or m_name != "星野":
		return "星野被动/初始武器/HUD 身份异常 (size=%.2f, range=%.2f, w01=%d, w03=%s, name=%s)" % [m_size, m_range, m_w01_lv, str(m_has_w03), m_name]
	return ""

func _test_unlocks_and_persistence() -> String:
	if not SaveManager.is_character_unlocked(RunConfig.CHAR_KEY_LIN):
		return "默认角色蝴蝶忍必须初始已解锁"
	if SaveManager.is_character_unlocked(RunConfig.CHAR_KEY_JUAN) or SaveManager.is_character_unlocked(RunConfig.CHAR_KEY_MONK):
		return "波奇与星野初始应处于未解锁态"
	if SaveManager.is_stage_unlocked(RunConfig.STAGE_KEY_SERVER):
		return "第二关初始应处于未解锁态"

	SaveManager.add_gold(50)
	if SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUAN, 80):
		return "金币不足 80 时不应解锁波奇"

	SaveManager.add_gold(400)
	if not SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUAN, 80):
		return "花费 80 金币解锁波奇失败"
	if not SaveManager.try_unlock_character(RunConfig.CHAR_KEY_MONK, 120):
		return "花费 120 金币解锁星野失败"
	if not SaveManager.try_unlock_stage(RunConfig.STAGE_KEY_SERVER, 150):
		return "花费 150 金币解锁第二关失败"
	if SaveManager.total_gold != 100:
		return "解锁扣费后总金币应剩 100，实际 %d" % SaveManager.total_gold

	if not SaveManager.load_save():
		return "重载解锁存档失败"
	if not SaveManager.is_character_unlocked(RunConfig.CHAR_KEY_JUAN) or not SaveManager.is_character_unlocked(RunConfig.CHAR_KEY_MONK):
		return "重载后已解锁角色未持久化"
	if not SaveManager.is_stage_unlocked(RunConfig.STAGE_KEY_SERVER):
		return "重载后已解锁第二关未持久化"

	# 另验：通关第一关免费自动解锁第二关
	SaveManager.reset_save(true)
	var summary: Dictionary = SaveManager.record_run_result(50, 20, 120.0, true, RunConfig.STAGE_KEY_OFFICE)
	if not bool(summary.get("unlocked_stage2", false)) or not SaveManager.is_stage_unlocked(RunConfig.STAGE_KEY_SERVER):
		return "通关第一关 Boss 后应自动解锁第二关"
	return ""

func _test_stage2_and_ai_core_phase2() -> String:
	var tex: Texture2D = PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
	if tex == null or tex.get_width() < 220 or tex.get_height() < 220:
		return "AI 核心 Boss 贴图应 >= 220×220"

	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController

	# 校验二关喷口加速 Buff 机制
	var spd_before: float = player.get_effective_move_speed()
	player.apply_vent_speed_boost(1.25, 2.5)
	var spd_boosted: float = player.get_effective_move_speed()

	var boss_node: EnemyBase = wd.force_spawn_boss()
	if not (boss_node is EnemyBossAICore):
		arena.free()
		return "二关 force_spawn_boss 应生成 EnemyBossAICore"
	var boss: EnemyBossAICore = boss_node as EnemyBossAICore
	var p1: int = boss.get_phase()
	var beams_p1: int = boss.get_laser_beam_count()
	var phase_sig: Array[int] = []
	boss.phase_changed.connect(func(np: int) -> void: phase_sig.append(np))
	boss.take_damage(boss.max_hp * 0.55)
	var p2: int = boss.get_phase()
	var beams_p2: int = boss.get_laser_beam_count()
	arena.free()

	if absf(spd_boosted - spd_before * 1.25) > 0.2:
		return "过热喷口冲刺加速未生效 +25%% (%.1f -> %.1f)" % [spd_before, spd_boosted]
	if p1 != 1 or p2 != 2 or beams_p1 != 4 or beams_p2 != 6 or phase_sig != [2]:
		return "AI 核心 Boss P1->P2 过载阶段/激光束数切换异常 (p1=%d p2=%d b1=%d b2=%d)" % [p1, p2, beams_p1, beams_p2]
	return ""

func _test_ai_core_graze() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D

	var boss: EnemyBossAICore = wd.force_spawn_boss() as EnemyBossAICore
	if boss == null:
		arena.free()
		return "二关 Boss 召唤失败"
	var count: int = boss.fire_algorithm_fan()
	var boss_bullet: HazardBase = null
	for child: Node in hazards.get_children():
		if child is HazardBase and (child as CanvasItem).visible and (child as HazardBase).is_boss:
			boss_bullet = child as HazardBase
			break
	var energy_before: float = rs.ult_energy
	var graze_ok: bool = false
	if boss_bullet != null:
		player.try_start_dash(Vector2.RIGHT)
		var res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(boss_bullet)
		graze_ok = (res.outcome == GrazeSystem.GrazeOutcome.SUCCESS) and (rs.ult_energy >= energy_before + 11.9)
	arena.free()

	if count < 7 or boss_bullet == null:
		return "AI 核心算法弹幕未生成带 is_boss=true 的弹幕 (count=%d)" % count
	if not graze_ok:
		return "AI 核心 Boss 弹幕擦弹未正确回能 +12"
	return ""

func _test_ai_core_defeat_victory() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var boss: EnemyBossAICore = wd.force_spawn_boss() as EnemyBossAICore
	if boss == null:
		arena.free()
		return "二关 Boss 召唤失败"
	boss.take_damage(boss.max_hp + 500.0)
	var defeated: bool = wd.is_boss_defeated()
	var opened: bool = result_screen.is_open()
	var victory: bool = result_screen.was_victory()
	var ai_kills: int = SaveManager.get_enemy_kill_count(&"boss_ai_core")
	result_screen.hide_result()
	arena.free()

	if not defeated:
		return "击杀 AI 核心 Boss 后 WaveDirector.is_boss_defeated 应为 true"
	if not opened or not victory:
		return "击杀 AI 核心 Boss 后应弹出胜利结算界面"
	if ai_kills < 1:
		return "击杀 AI 核心 Boss 后图鉴应记录 boss_ai_core 击杀计数"
	return ""

func _test_codex_and_menus() -> String:
	SaveManager.record_discovered_weapon(&"W02", true)
	SaveManager.record_discovered_weapon(&"W02_EVO", true)
	SaveManager.record_discovered_weapon(&"W01_EVO", true)
	SaveManager.record_discovered_relic(&"R21", true)
	SaveManager.record_discovered_relic(&"R22", true)
	SaveManager.record_discovered_relic(&"S24_DAYUN_TRUCK", true)
	SaveManager.record_discovered_relic(&"S25_READ_NO_REPLY", true)
	SaveManager.record_enemy_kill(&"slime", 5, true)
	SaveManager.record_enemy_kill(&"boss_ai_core", 1, true)

	if not SaveManager.load_save():
		return "图鉴发现数据重载失败"
	if not SaveManager.is_weapon_discovered(&"W02") or not SaveManager.is_weapon_discovered(&"W02_EVO") or not SaveManager.is_weapon_discovered(&"W01_EVO"):
		return "图鉴武器发现记录未持久化"
	if not SaveManager.is_relic_discovered(&"R21") or not SaveManager.is_relic_discovered(&"R22") or not SaveManager.is_relic_discovered(&"S24_DAYUN_TRUCK"):
		return "图鉴绝技/遗物发现记录未持久化"
	if SaveManager.get_enemy_kill_count(&"slime") != 5 or SaveManager.get_enemy_kill_count(&"boss_ai_core") != 1:
		return "图鉴怪物击杀统计未持久化"

	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(mm)
	mm.loadout_select_screen.show_loadout()
	var char_cards: int = mm.loadout_select_screen.get_character_card_count()
	var stage_cards: int = mm.loadout_select_screen.get_stage_card_count()
	mm.loadout_select_screen.hide_loadout()

	mm.codex_screen.show_codex(CodexScreen.TabKind.WEAPONS)
	var w_entries: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.select_tab(CodexScreen.TabKind.SKILLS)
	var s_entries: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.select_tab(CodexScreen.TabKind.RELICS)
	var r_entries: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.select_tab(CodexScreen.TabKind.ENEMIES)
	var e_entries: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.hide_codex()
	mm.free()

	if char_cards < 3 or stage_cards < 2:
		return "出击准备界面应渲染至少 3 角色卡 + 2 关卡卡 (actual=%d / %d)" % [char_cards, stage_cards]
	if w_entries != CodexScreen.WEAPON_CODEX_PATHS.size() or w_entries != 4 or s_entries < 18 or r_entries < 15 or e_entries < 12:
		return "图鉴 4 页签条目数量异常 (weapons=%d, skills=%d, relics=%d, enemies=%d)" % [w_entries, s_entries, r_entries, e_entries]
	return ""

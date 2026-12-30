extends Node
## 阶段十专项验收测试：
## 1. 雨林图彻底移除 + 暴走奶龙搬迁至第一关（零 RainforestFloorRect、2 张流畅地图）；
## 2. 三大 Boss 招牌独特技能循环（奶龙双旋火球/引力吸盘+分裂巨弹/陨石连跳+熔岩池；AI 核心防火墙网格/浮游棱镜卫星/黑洞奇点；DDL 正弦弹幕帘/收缩逃生牢笼/「改！」批注多米诺轰炸）；
## 3. 《纯粹武器流》模式（4 分钟局、自动绝技限 1 槽、武器与被动占主导、R21 子弹+1 爆率大幅提升且上限 4 层）；
## 4. 全新大气战术指挥栏 UI（4 张模式卡片 + 5 张加班热度卡片 + 悬停/激活解读栏与霓虹 HEAT 徽章）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _BOSS_DDL_SCENE: PackedScene = preload("res://scenes/enemies/enemy_boss_ddl.tscn")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestStage10", "=== 开始运行 Stage 10（去雨林 / 三王重做 / 纯粹武器流 / 战术UI）验收测试 ===")
	await _run_case("No_Rainforest_And_Stage1_Nailong", _test_no_rainforest_and_stage1_nailong)
	await _run_case("Three_Bosses_Signature_Attack_Kits", _test_three_bosses_signature_kits)
	await _run_case("Weapon_Pure_Mode_And_R21_Boost", _test_weapon_pure_mode_and_r21_boost)
	await _run_case("Tactical_Mode_And_Heat_UI_Redesign", _test_tactical_mode_and_heat_ui)
	Log.info("TestStage10", "=== Stage 10 测试完成：PASS=%d, FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(case_name: String, fn: Callable) -> void:
	_reset_globals()
	var err: String = await fn.call()
	_reset_globals()
	if err.is_empty():
		_passed += 1
		Log.info("TestStage10", "[PASS] %s" % case_name)
	else:
		_failed += 1
		Log.error("TestStage10", "[FAIL] %s -> %s" % [case_name, err])

func _reset_globals() -> void:
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.clear_heat_affixes()
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	AudioManager.set_boss_bgm_mode(false)
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	PoolManager.release_all(XPOrb.POOL_KEY)

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_no_rainforest_and_stage1_nailong() -> String:
	var all_stages: Array[Dictionary] = RunConfig.get_all_stage_configs()
	if all_stages.size() != 3:
		return "可选地图数量应为 3（写字楼/服务器机房/赛博春节不夜城，已移除卡顿雨林图），实际=%d" % all_stages.size()
	var s1_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.StageId.STAGE1_CYBER_OFFICE)
	if String(s1_cfg.get("boss_id", "")) != "boss_nailong":
		return "第一关配置 Boss 应为暴走奶龙，实际=%s" % String(s1_cfg.get("boss_id", ""))
	if ResourceLoader.exists("res://assets/shaders/stage_rainforest_floor.gdshader"):
		return "卡顿雨林地板着色器文件应已从工程删除"

	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var sanitized_ok: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE1_CYBER_OFFICE
	var rf_node: Node = arena.get_node_or_null("RainforestFloorRect")
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var boss: EnemyBase = wd.force_spawn_boss()
	var boss_ok: bool = boss is EnemyBossNailong
	await _dispose_node(arena)

	if not sanitized_ok or rf_node != null or not boss_ok:
		return "雨林下线或奶龙搬迁第一关校验失败 (sanitized=%s, rf=%s, boss_nailong=%s)" % [str(sanitized_ok), str(rf_node != null), str(boss_ok)]
	return ""

func _test_three_bosses_signature_kits() -> String:
	# 1. 第一关：暴走奶龙三大新技能（双旋火球、引力吸盘+分裂巨弹、天降陨石+熔岩池）
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var a1: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a1)
	var wd1: WaveDirector = a1.get_node("WaveDirector") as WaveDirector
	var wc1: WeaponController = a1.get_node("WeaponController") as WeaponController
	var p1: PlayerController = a1.get_node("Player") as PlayerController
	wc1.clear_weapons()
	wd1.enabled = false
	p1.max_hp = 9999.0
	p1.current_hp = 9999.0
	var nl: EnemyBossNailong = wd1.force_spawn_boss() as EnemyBossNailong
	var saw_nl_vortex: bool = false
	var saw_nl_split_orb: bool = false
	var saw_nl_magma: bool = false
	for _i: int in range(320):
		nl.step_ai(0.05)
		if nl.state == EnemyBossNailong.BehaviorState.LAUGH_FIRING:
			saw_nl_vortex = true
		if nl.get_active_split_orb_count() > 0:
			saw_nl_split_orb = true
		if nl.get_active_magma_pool_count() > 0:
			saw_nl_magma = true
	await _dispose_node(a1)
	if not saw_nl_vortex or not saw_nl_split_orb or not saw_nl_magma:
		return "暴走奶龙新招牌三连未全部触发 (vortex=%s, split_orb=%s, magma=%s)" % [str(saw_nl_vortex), str(saw_nl_split_orb), str(saw_nl_magma)]

	# 2. 第二关：月半猫（EnemyBossAICore）超远距离红区预警高速冲撞 + 锁敌公平闪避 + 短冷却 + P2 折返二连冲 + 撞墙安全
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var a2: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a2)
	var wd2: WaveDirector = a2.get_node("WaveDirector") as WaveDirector
	var wc2: WeaponController = a2.get_node("WeaponController") as WeaponController
	var p2: PlayerController = a2.get_node("Player") as PlayerController
	var rs2: RunState = a2.call(&"get_run_state") as RunState
	wc2.clear_weapons()
	wd2.enabled = false
	p2.max_hp = 9999.0
	p2.current_hp = 9999.0
	p2.global_position = Vector2(240.0, 0.0)
	var ai: EnemyBossAICore = wd2.force_spawn_boss() as EnemyBossAICore
	ai.global_position = Vector2(-360.0, 0.0)

	var ai_init_idle_ok: bool = (not ai.is_attack_sprite_active()) and (ai.get_charge_cooldown_sec() <= 1.1)
	var saw_telegraph_a4: bool = false
	var saw_long_range: bool = false
	var saw_wide_corridor: bool = false
	var saw_locked_fair: bool = false
	var saw_charging: bool = false
	var lock_check_done: bool = false
	var locked_end_pos: Vector2 = Vector2.ZERO
	var start_charge_pos: Vector2 = ai.global_position
	var max_dash_travel: float = 0.0

	# 阶段 A：观测第一次完整冲撞（A4 怒目红区 >=750px -> 锁死方向后横向躲出红区无伤 -> 完成冲撞回常态 A2）
	for _j: int in range(180):
		ai.step_ai(0.025)
		if ai.is_charge_telegraph_active():
			if ai.is_attack_sprite_active():
				saw_telegraph_a4 = true
			var info: Dictionary = ai.get_charge_telegraph_info()
			var s_pt: Vector2 = info.get("start", Vector2.ZERO) as Vector2
			var e_pt: Vector2 = info.get("end", Vector2.ZERO) as Vector2
			if ai.get_charge_distance_px() >= 750.0 and s_pt.distance_to(e_pt) >= 750.0:
				saw_long_range = true
			if float(info.get("half_width", 0.0)) >= 72.0:
				saw_wide_corridor = true
			if ai.is_charge_locked() and not lock_check_done:
				lock_check_done = true
				locked_end_pos = e_pt
				start_charge_pos = s_pt
				# 锁死后主角横移至红区外侧，校验后续步进终点不再偏移且冲撞无伤闪避
				p2.global_position = Vector2(240.0, 320.0)
				ai.step_ai(0.05)
				var info_after: Dictionary = ai.get_charge_telegraph_info()
				var end_after: Vector2 = info_after.get("end", Vector2.ZERO) as Vector2
				saw_locked_fair = (not ai.is_charge_telegraph_active()) or (locked_end_pos.distance_to(end_after) <= 2.0)
		if ai.is_charging_now():
			saw_charging = true
			max_dash_travel = maxf(max_dash_travel, ai.global_position.distance_to(start_charge_pos))
		if ai.get_completed_charge_count() >= 1 and ai.state == EnemyBossAICore.BehaviorState.CHASE:
			break
	var dodge_fair_no_dmg: bool = is_equal_approx(p2.current_hp, 9999.0)
	var returned_to_idle: bool = not ai.is_attack_sprite_active()

	# 阶段 B：站位红区走廊内正面承伤，校验命中伤害、boss_ai_charge 致死/受击来源记录与单次冲撞不连判
	ai.global_position = Vector2(-300.0, 0.0)
	p2.global_position = Vector2(120.0, 0.0)
	var hp_before_slam: float = p2.current_hp
	var count_before_slam: int = ai.get_completed_charge_count()
	for _s: int in range(180):
		ai.step_ai(0.025)
		if ai.get_completed_charge_count() > count_before_slam and ai.state == EnemyBossAICore.BehaviorState.CHASE:
			break
	var slam_dmg_taken: float = hp_before_slam - p2.current_hp
	var saw_charge_source: bool = false
	for rec: Dictionary in rs2.recent_damage_log:
		if (rec.get("source_id", &"") as StringName) == &"boss_ai_charge":
			saw_charge_source = true
			break
	var slam_hit_ok: bool = slam_dmg_taken >= 30.0 and slam_dmg_taken <= 46.0 and saw_charge_source

	# 阶段 C：半血 P2 狂暴折返二连冲 + 撞墙自损失衡 + 斗牛士擦弹 + 边界与室内墙防穿模校验
	ai.take_damage(ai.max_hp * 0.55)
	var p2_ok: bool = ai.get_phase() == 2 and ai.get_charge_cooldown_sec() <= 0.70
	ai.global_position = Vector2(820.0, 0.0)
	p2.global_position = Vector2(1180.0, 0.0)
	var stag_before_wall: float = ai.stagger_current
	var c_before_p2: int = ai.get_completed_charge_count()
	var bounds_safe: bool = true
	var wall_clip_zero: bool = true
	for _p2s: int in range(240):
		ai.step_ai(0.02)
		if absf(ai.global_position.x) > 1265.0 or absf(ai.global_position.y) > 1265.0:
			bounds_safe = false
		if StageWallObstacle.is_point_blocked_by_wall(ai.global_position, ai.hit_radius_px - 8.0):
			wall_clip_zero = false
		if ai.get_completed_charge_count() >= c_before_p2 + 2 and ai.state == EnemyBossAICore.BehaviorState.CHASE:
			break
	var p2_combo_ok: bool = ai.get_completed_charge_count() >= c_before_p2 + 2
	var wall_stagger_ok: bool = ai.stagger_current > stag_before_wall or ai.is_stagger_broken()
	var not_stuck_wall: bool = wall_clip_zero and (not StageWallObstacle.is_point_blocked_by_wall(ai.global_position, ai.hit_radius_px - 2.0))

	await _dispose_node(a2)
	if not (ai_init_idle_ok and saw_telegraph_a4 and saw_long_range and saw_wide_corridor and saw_locked_fair and saw_charging and max_dash_travel >= 700.0 and dodge_fair_no_dmg and returned_to_idle):
		return "月半猫红区超远冲撞核心循环异常 (init=%s a4=%s range=%s wide=%s lock=%s dash=%s dist=%.1f dodge=%s idle=%s)" % [
			str(ai_init_idle_ok), str(saw_telegraph_a4), str(saw_long_range), str(saw_wide_corridor),
			str(saw_locked_fair), str(saw_charging), max_dash_travel, str(dodge_fair_no_dmg), str(returned_to_idle)
		]
	if not (slam_hit_ok and p2_ok and p2_combo_ok and bounds_safe and not_stuck_wall and wall_stagger_ok):
		return "月半猫冲撞伤害/P2 二连冲/撞墙安全校验异常 (hit=%s dmg=%.1f src=%s p2=%s combo=%s bounds=%s wall=%s stag=%s)" % [
			str(slam_hit_ok), slam_dmg_taken, str(saw_charge_source), str(p2_ok), str(p2_combo_ok), str(bounds_safe), str(not_stuck_wall), str(wall_stagger_ok)
		]

	# 3. DDL 裁决机三大新技能（正弦弹幕帘、截稿收缩牢笼、「改！」多米诺批注轰炸）
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var a3: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a3)
	var enemies3: Node2D = a3.get_node("EnemiesContainer") as Node2D
	var hazards3: Node2D = a3.get_node("HazardsContainer") as Node2D
	var p3: PlayerController = a3.get_node("Player") as PlayerController
	var wc3: WeaponController = a3.get_node("WeaponController") as WeaponController
	var wd3: WaveDirector = a3.get_node("WaveDirector") as WaveDirector
	wc3.clear_weapons()
	wd3.enabled = false
	p3.max_hp = 9999.0
	p3.current_hp = 9999.0
	var ddl: EnemyBossDDL = _BOSS_DDL_SCENE.instantiate() as EnemyBossDDL
	ddl.global_position = Vector2(240.0, 0.0)
	enemies3.add_child(ddl)
	ddl.set_target(p3)
	ddl.set_hazards_container(hazards3)
	var saw_ddl_sine: bool = false
	var saw_ddl_cage: bool = false
	var saw_ddl_stamp: bool = false
	for _k: int in range(320):
		ddl.step_ai(0.05)
		if ddl.state == EnemyBossDDL.BehaviorState.SPIRAL_FIRING:
			saw_ddl_sine = true
		if ddl.is_deadline_cage_active():
			saw_ddl_cage = true
		if ddl.state == EnemyBossDDL.BehaviorState.MINE_WINDUP:
			saw_ddl_stamp = true
	await _dispose_node(a3)
	if not saw_ddl_sine or not saw_ddl_cage or not saw_ddl_stamp:
		return "DDL 裁决机新招牌三连未全部触发 (sine=%s, cage=%s, stamp=%s)" % [str(saw_ddl_sine), str(saw_ddl_cage), str(saw_ddl_stamp)]
	return ""

func _test_weapon_pure_mode_and_r21_boost() -> String:
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	RunConfig.set_gameplay_mode(RunConfig.GameplayMode.WEAPON_PURE)
	if not RunConfig.is_weapon_pure_mode() or not is_equal_approx(RunConfig.get_boss_spawn_sec(), 180.0):
		return "WEAPON_PURE 3 分钟时长配置异常 (sec=%.1f)" % RunConfig.get_boss_spawn_sec()
	RunConfig.set_duration(RunConfig.RunDuration.MIN_10)
	if not RunConfig.is_weapon_pure_mode() or not RunConfig.is_10m_duration() or not is_equal_approx(RunConfig.get_boss_spawn_sec(), 600.0):
		return "WEAPON_PURE 10 分钟时长配置异常 (sec=%.1f)" % RunConfig.get_boss_spawn_sec()
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	if LevelUpManager.get_effective_auto_skill_slot_cap() != 1:
		return "WEAPON_PURE 自动绝技槽位上限应为 1"

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	lum.set_rng_seed(20260401)

	# 统计 120 轮 4 选 1 抽卡构成（武器 + 被动应占绝对主导，且 R21 频繁现身）
	var total_cards: int = 0
	var weapon_or_passive_cards: int = 0
	var meme_skill_cards: int = 0
	var r21_hits_pure: int = 0
	for _r: int in range(120):
		var picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		for card: LevelUpManager.DraftCard in picks:
			total_cards += 1
			if card.id == &"R21":
				r21_hits_pure += 1
			if card.kind == LevelUpManager.CardKind.RELIC and LevelUpManager.is_meme_skill_relic_id(card.id):
				meme_skill_cards += 1
			else:
				weapon_or_passive_cards += 1

	# 验证 R21 在 WEAPON_PURE 模式下可叠至 4 层且每次实际增加 +1 弹道
	var proj_before: int = wc.bonus_projectile_count
	var s1: int = lum.grant_relic_by_id(&"R21")
	var s2: int = lum.grant_relic_by_id(&"R21")
	var s3: int = lum.grant_relic_by_id(&"R21")
	var s4: int = lum.grant_relic_by_id(&"R21")
	var s5: int = lum.grant_relic_by_id(&"R21")
	var proj_after: int = wc.bonus_projectile_count

	# 验证 W02_EVO 在 WEAPON_PURE 模式下同样正常刷出并完成超进化
	var w02_res: WeaponData = ResourceLoader.load("res://data/weapons/res_wpn_w02_keycap_smg.tres") as WeaponData
	for _u2: int in range(5):
		wc.upgrade_or_add_weapon(w02_res)
	lum.grant_relic_by_id(&"R02")
	var pure_evo_picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var pure_w02_evo_offered: bool = false
	for pc: LevelUpManager.DraftCard in pure_evo_picks:
		if pc.kind == LevelUpManager.CardKind.EVOLUTION and pc.id == &"W02_EVO":
			pure_w02_evo_offered = true
			break
	await _dispose_node(arena)

	var wp_ratio: float = float(weapon_or_passive_cards) / float(maxi(total_cards, 1))
	var skill_ratio: float = float(meme_skill_cards) / float(maxi(total_cards, 1))
	if wp_ratio < 0.80 or skill_ratio > 0.20:
		return "纯粹武器流卡池权重失衡 (weapon+passive=%.2f, meme_skill=%.2f)" % [wp_ratio, skill_ratio]
	if r21_hits_pure < 8:
		return "纯粹武器流模式下 R21 抽中次数偏低 (hits=%d / 120 rolls)" % r21_hits_pure
	if s1 != 1 or s2 != 2 or s3 != 3 or s4 != 4 or s5 != 4 or (proj_after - proj_before) != 4:
		return "纯粹武器流 R21 4 层叠加上限或弹道生效异常 (stacks=%d,%d,%d,%d,%d delta_proj=%d)" % [s1, s2, s3, s4, s5, proj_after - proj_before]
	if not pure_w02_evo_offered:
		return "纯粹武器流模式下 W02 Lv.5 + R02 未刷出 W02_EVO 超进化卡"
	return ""

func _test_tactical_mode_and_heat_ui() -> String:
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path("user://test_stage10_ui_tmp.json", false)
	SaveManager.reset_save()
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_SERVER, false)

	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout(LoadoutSelectScreen.SelectStep.STAGE)
	await get_tree().process_frame

	var stage_cnt: int = ls.get_stage_card_count()
	var vis_cnt: int = ls.get_visible_stage_card_count()
	var init_popup_none: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.NONE

	# Step 1：选定地图 -> 弹出「模式选择小窗」
	var confirm_btn: Button = ls.get_stage_confirm_button()
	var has_confirm: bool = confirm_btn != null
	if has_confirm:
		confirm_btn.pressed.emit()
	var mode_popup_open: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.MODE_SELECT

	# 在模式小窗中测试：选项一（3分钟/10分钟）+ 选项二（普通模式 / 纯粹武器模式）独立组合，且已无 BOSS 模式按钮
	var normal_btn: Button = ls.get_normal_mode_button()
	var wp_btn: Button = ls.get_weapon_pure_mode_button()
	var no_br_btn: bool = not ls.has_method(&"get_boss_rush_mode_button")
	var has_all_mode_btns: bool = (normal_btn != null and wp_btn != null and no_br_btn)
	var combo_ok: bool = false
	if has_all_mode_btns:
		ls.mode_standard_button.pressed.emit()
		wp_btn.pressed.emit()
		var wp_10m_ok: bool = RunConfig.is_weapon_pure_mode() and RunConfig.is_10m_duration() and is_equal_approx(RunConfig.get_boss_spawn_sec(), 600.0)
		ls.mode_quick_button.pressed.emit()
		var wp_3m_ok: bool = RunConfig.is_weapon_pure_mode() and (not RunConfig.is_10m_duration()) and is_equal_approx(RunConfig.get_boss_spawn_sec(), 180.0)
		normal_btn.pressed.emit()
		var norm_ok: bool = (RunConfig.get_gameplay_mode() == RunConfig.GameplayMode.NORMAL) and RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M
		wp_btn.pressed.emit()
		combo_ok = wp_10m_ok and wp_3m_ok and norm_ok

	# Step 2：点击下一步 -> 弹出「加班热度小窗」
	var mode_next_btn: Button = ls.get_mode_next_button()
	if mode_next_btn != null:
		mode_next_btn.pressed.emit()
	var heat_popup_open: bool = ls.get_popup_stage() == LoadoutSelectScreen.PopupStage.HEAT_SELECT

	var heat_cnt: int = ls.get_heat_chip_count()
	RunConfig.toggle_heat_affix("swarm_overload")
	RunConfig.toggle_heat_affix("high_kpi")
	ls.refresh_view()
	var heat_badge: String = ls.get_heat_badge_text()
	var heat_desc: String = ls.get_heat_desc_text()
	var launch_txt: String = ls.launch_button.text

	var launched: Array[bool] = [false]
	ls.launch_requested.connect(func() -> void: launched[0] = true)
	ls.launch_button.pressed.emit()

	await _dispose_node(ls)
	var abs_tmp: String = ProjectSettings.globalize_path("user://test_stage10_ui_tmp.json")
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	SaveManager.set_save_path(orig_path, true)

	if stage_cnt != 3 or vis_cnt != 3 or not init_popup_none:
		return "地图选择页应严格展示 3 张流畅地图卡且初始无小窗 (total=%d, vis=%d, init_none=%s)" % [stage_cnt, vis_cnt, str(init_popup_none)]
	if not has_confirm or not mode_popup_open or not has_all_mode_btns or not combo_ok:
		return "选定地图弹出模式小窗或时长/玩法双选项组合异常 (confirm=%s mode_open=%s btns=%s combo=%s)" % [str(has_confirm), str(mode_popup_open), str(has_all_mode_btns), str(combo_ok)]
	if not heat_popup_open or heat_cnt != 5 or not heat_badge.contains("Lv.2") or not heat_badge.contains("+50%") or heat_desc.is_empty():
		return "加班热度小窗弹出或词缀刷新异常 (heat_open=%s cnt=%d badge=%s desc=%s)" % [str(heat_popup_open), heat_cnt, heat_badge, heat_desc]
	if not launched[0] or not launch_txt.contains("武器流"):
		return "加班热度小窗确认出击信号或按钮文案异常 (launched=%s txt=%s)" % [str(launched[0]), launch_txt]
	return ""

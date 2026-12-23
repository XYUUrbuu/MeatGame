extends Node
## 阶段十二深度手感与数值重构验收套件（4 组核心用例）：
## 1. 四角色差异化专属大招（独立 ULT_* ID 计入 RunState.damage_by_source、各自机制效果、22s CD、2s 锁定与 Boss ≤8% 上限）；
## 2. 纯粹武器模式（WEAPON_PURE）每次 4 选 1 保底 ≥2 张武器/超武卡 + R21 连续 2 次未出第 3 次硬保底 + 武器升级 12% 回血与 140px 清弹补偿；
## 3. 普通模式开局 0–45 秒刷怪软封顶（0–20s ≤28 / 20–45s ≤45 / 45s+ 恢复 150）与 0.65× 接触伤害过渡系数 + 纹理与对象池初始化预热；
## 4. Boss Rush 三图三王不重复配置与 Boss 防秒杀新阻尼参数校验。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _SLIME_DATA: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _TMP_SAVE_PATH: String = "user://test_stage12_modes_ultimates_tmp.json"
const _LOG_MODULE: String = "TestStage12"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 12（三大模式重构 / 四角色专属大招 / 预热防卡顿）验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Four_Character_Unique_Ultimates_And_Boss_Cap", _test_four_character_ultimates)
	await _run_case("Weapon_Pure_Two_Weapon_Guarantee_R21_Pity_And_Sustain", _test_weapon_pure_pity_and_sustain)
	await _run_case("Early_0_45s_Curve_And_Asset_Pool_Prewarm", _test_early_curve_and_prewarm)
	await _run_case("Boss_Rush_Three_Maps_Three_Kings_And_Damping_Values", _test_boss_rush_specs_and_damping)

	_reset_globals()
	var abs_p: String = ProjectSettings.globalize_path(_TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)
	SaveManager.set_save_path(prev_path, true)
	Log.info(_LOG_MODULE, "========== Stage 12 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(case_name: String, fn: Callable) -> void:
	_reset_globals()
	var t0: int = Time.get_ticks_usec()
	var res_var: Variant = await fn.call()
	var err: String = res_var as String if (res_var is String) else "测试执行异常"
	_reset_globals()
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.2f ms)" % [case_name, ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s" % [case_name, err])

func _reset_globals() -> void:
	SaveManager.reset_save(true)
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.clear_heat_affixes()
	RunConfig.clear_gemini_contract()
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

func _test_four_character_ultimates() -> String:
	var cases: Array[Dictionary] = [
		{"cid": RunConfig.CharacterId.LIN_JIABAN, "ult_id": &"ULT_LIN_JIABAN", "char_key": &"lin_jiaban"},
		{"cid": RunConfig.CharacterId.JUAN_AQIANG, "ult_id": &"ULT_JUAN_AQIANG", "char_key": &"juan_aqiang"},
		{"cid": RunConfig.CharacterId.CYBER_MONK, "ult_id": &"ULT_CYBER_MONK", "char_key": &"cyber_monk"},
		{"cid": RunConfig.CharacterId.JU_FUFU, "ult_id": &"ULT_JU_FUFU", "char_key": &"ju_fufu"},
	]

	for cfg: Dictionary in cases:
		_reset_globals()
		var cid: RunConfig.CharacterId = cfg["cid"] as RunConfig.CharacterId
		var want_ult_id: StringName = cfg["ult_id"] as StringName
		var want_char_key: StringName = cfg["char_key"] as StringName
		RunConfig.selected_character = cid

		var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
		add_child(arena)
		var player: PlayerController = arena.get_node("Player") as PlayerController
		var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
		var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
		var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
		var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
		var hazards_box: Node2D = arena.get_node("HazardsContainer") as Node2D
		var rs: RunState = arena.call(&"get_run_state") as RunState
		wc.clear_weapons()
		wd.enabled = false
		wc.bonus_damage_multiplier = 40.0

		# 放 1 只 Boss（用于检验 ≤8% 伤害上限、破韧与易伤）与 1 只高血量普通史莱姆
		var boss: EnemyBase = wd.force_spawn_boss()
		boss.global_position = player.global_position + Vector2(220.0, 0.0)
		boss.set_boss_entrance_armor_timer(0.0)
		var boss_hp_before: float = boss.current_hp
		var boss_stagger_before: float = boss.stagger_current

		var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		slime.global_position = player.global_position + Vector2(-180.0, 0.0)
		enemies_box.add_child(slime)
		slime.max_hp = 50000.0
		slime.current_hp = 50000.0

		# 放 1 发近距普通弹与 1 发超远普通弹（1320px > ULT_RADIUS_PX，用于检验赛博禅师全屏清弹）
		var near_h: HazardBase = HazardBase.new()
		near_h.configure(false, 10.0, &"test_near", Vector2.ZERO, 10.0, 10.0)
		near_h.global_position = player.global_position + Vector2(120.0, 0.0)
		hazards_box.add_child(near_h)

		var far_h: HazardBase = HazardBase.new()
		far_h.configure(false, 10.0, &"test_far", Vector2.ZERO, 10.0, 10.0)
		far_h.global_position = player.global_position + Vector2(1320.0, 0.0)
		hazards_box.add_child(far_h)

		player.current_hp = player.max_hp * 0.50
		var hp_before: float = player.current_hp

		var emitted_char: Array[StringName] = [&""]
		var cb: Callable = func(ck: StringName) -> void: emitted_char[0] = ck
		EventBus.ultimate_cast.connect(cb)

		var impact_cleared: Array[int] = [0]
		ult.ultimate_impact_executed.connect(func(_h: int, c: int) -> void: impact_cleared[0] = c)

		ult.add_energy(100.0)
		var cast_ok: bool = ult.try_cast_ultimate()
		ult.finish_cutin_now()
		EventBus.ultimate_cast.disconnect(cb)

		var cd_left: float = ult.get_cooldown_remaining()
		var lock_left: float = ult.get_energy_lockout_remaining()
		var recorded_dmg: float = float(rs.damage_by_source.get(want_ult_id, 0.0))
		var lin_leaked: bool = (want_ult_id != &"ULT_LIN_JIABAN") and rs.damage_by_source.has(&"ULT_LIN_JIABAN")
		var boss_loss_ratio: float = (boss_hp_before - boss.current_hp) / maxf(boss.max_hp, 1.0)

		var specific_err: String = ""
		if cid == RunConfig.CharacterId.LIN_JIABAN:
			if boss.stagger_current <= boss_stagger_before + 100.0 and not boss.is_stagger_broken():
				specific_err = "林加班大招未施加高额破韧失衡 (before=%.1f, after=%.1f)" % [boss_stagger_before, boss.stagger_current]
		elif cid == RunConfig.CharacterId.JUAN_AQIANG:
			if player.vent_speed_multiplier < 1.25 or wc.get_temp_attack_speed_cooldown_multiplier() > 0.80:
				specific_err = "卷王阿强大招未施加 4s 移速/攻速爆发 (spd_m=%.2f, atk_cd_m=%.2f)" % [
					player.vent_speed_multiplier, wc.get_temp_attack_speed_cooldown_multiplier()
				]
		elif cid == RunConfig.CharacterId.CYBER_MONK:
			var expected_heal: float = player.max_hp * UltimateController.MONK_HEAL_RATIO
			if impact_cleared[0] < 2:
				specific_err = "赛博禅师大招应清除全屏普通弹幕包含远距弹 (cleared=%d)" % impact_cleared[0]
			elif (player.current_hp - hp_before) < expected_heal - 0.5 or player.get_temp_shield_hp() < 50.0:
				specific_err = "赛博禅师大招未回复 15%% 生命并赋予护盾 (heal=%.1f/%.1f, shield=%.1f)" % [
					player.current_hp - hp_before, expected_heal, player.get_temp_shield_hp()
				]
		elif cid == RunConfig.CharacterId.JU_FUFU:
			if slime.get_vulnerability_multiplier() < 1.30 or slime.get_vulnerability_remaining() < 4.5:
				specific_err = "橘福福大招未赋予 5s 易伤标记 (mult=%.2f, rem=%.1f)" % [
					slime.get_vulnerability_multiplier(), slime.get_vulnerability_remaining()
				]
			elif boss.get_vulnerability_multiplier() > EnemyBase.BOSS_VULN_CAP + 0.01:
				specific_err = "橘福福大招对 Boss 易伤超出上限 (mult=%.2f)" % boss.get_vulnerability_multiplier()

		await _dispose_node(arena)

		if not cast_ok or emitted_char[0] != want_char_key:
			return "角色 %s 大招施放或信号角色键异常 (ok=%s, key=%s)" % [String(want_ult_id), str(cast_ok), String(emitted_char[0])]
		if absf(cd_left - UltimateController.ULT_COOLDOWN_SEC) > 0.2 or absf(lock_left - UltimateController.POST_CAST_LOCKOUT_SEC) > 0.2:
			return "角色 %s 大招冷却或回能锁定异常 (cd=%.2f, lock=%.2f)" % [String(want_ult_id), cd_left, lock_left]
		if recorded_dmg <= 0.0 or lin_leaked:
			return "角色 %s 专属大招伤害来源 ID 未独立写入 damage_by_source (dmg=%.1f, lin_leaked=%s)" % [
				String(want_ult_id), recorded_dmg, str(lin_leaked)
			]
		if boss_loss_ratio > UltimateController.BOSS_ULT_MAX_HP_RATIO + 0.02:
			return "角色 %s 大招对 Boss 伤害超出上限保护 (ratio=%.3f)" % [String(want_ult_id), boss_loss_ratio]
		if not specific_err.is_empty():
			return specific_err
	return ""

func _test_weapon_pure_pity_and_sustain() -> String:
	RunConfig.set_duration(RunConfig.RunDuration.MIN_3)
	RunConfig.set_gameplay_mode(RunConfig.GameplayMode.WEAPON_PURE)
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var hazards_box: Node2D = arena.get_node("HazardsContainer") as Node2D
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	lum.set_rng_seed(987654)

	# 1. 验证连续 24 轮 4 选 1 抽卡：每轮均强制保底 ≥2 张武器/超武卡，且 R21 绝不连续 3 次缺席
	var max_r21_gap: int = 0
	var cur_r21_gap: int = 0
	var min_wpn_cards: int = 99
	for _round: int in range(24):
		var picks: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		var wpn_cnt: int = 0
		var saw_r21: bool = false
		for c: LevelUpManager.DraftCard in picks:
			if c.kind == LevelUpManager.CardKind.WEAPON or c.kind == LevelUpManager.CardKind.EVOLUTION:
				wpn_cnt += 1
			if c.id == &"R21":
				saw_r21 = true
		min_wpn_cards = mini(min_wpn_cards, wpn_cnt)
		if saw_r21:
			cur_r21_gap = 0
		else:
			cur_r21_gap += 1
			max_r21_gap = maxi(max_r21_gap, cur_r21_gap)

	# 2. 验证纯粹武器模式下升级武器附带 12% Max HP 回血 + 清除 140px 内普通敌方弹幕（260px 外保留）
	var near_bullet: HazardBase = HazardBase.new()
	near_bullet.configure(false, 10.0, &"wp_near", Vector2.ZERO, 10.0, 10.0)
	near_bullet.global_position = player.global_position + Vector2(100.0, 0.0)
	hazards_box.add_child(near_bullet)

	var far_bullet: HazardBase = HazardBase.new()
	far_bullet.configure(false, 10.0, &"wp_far", Vector2.ZERO, 10.0, 10.0)
	far_bullet.global_position = player.global_position + Vector2(260.0, 0.0)
	hazards_box.add_child(far_bullet)

	player.current_hp = player.max_hp * 0.50
	var hp_before: float = player.current_hp
	lum.add_xp(LevelUpManager.get_required_xp(1))
	var open_choices: Array[LevelUpManager.DraftCard] = lum.get_current_choices()
	var wpn_idx: int = -1
	for idx: int in range(open_choices.size()):
		if open_choices[idx].kind == LevelUpManager.CardKind.WEAPON or open_choices[idx].kind == LevelUpManager.CardKind.EVOLUTION:
			wpn_idx = idx
			break
	var chosen_card: LevelUpManager.DraftCard = lum.apply_choice(wpn_idx) if wpn_idx >= 0 else null
	var chosen_lv: int = wc.get_weapon_level(chosen_card.id) if chosen_card != null else 0

	var healed: float = player.current_hp - hp_before
	var expected_heal: float = player.max_hp * LevelUpManager.WEAPON_PURE_UPGRADE_HEAL_RATIO
	var near_cleared: bool = (not is_instance_valid(near_bullet)) or near_bullet.is_queued_for_deletion() or (not near_bullet.visible)
	var far_kept: bool = is_instance_valid(far_bullet) and (not far_bullet.is_queued_for_deletion()) and far_bullet.visible
	await _dispose_node(arena)

	if min_wpn_cards < 2:
		return "纯粹武器模式 4 选 1 武器保底失效 (min_wpn_cards=%d)" % min_wpn_cards
	if max_r21_gap > 2:
		return "纯粹武器模式 R21 保底机制失效，连续缺席 %d 次（上限 2 次）" % max_r21_gap
	if wpn_idx < 0 or chosen_lv < 1 or absf(healed - expected_heal) > 0.5 or not near_cleared or not far_kept:
		return "纯粹武器模式升级生存补偿异常 (wpn_idx=%d, lv=%d, heal=%.1f/%.1f, near_clr=%s, far_kept=%s)" % [
			wpn_idx, chosen_lv, healed, expected_heal, str(near_cleared), str(far_kept)
		]
	return ""

func _test_early_curve_and_prewarm() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wd.enabled = false

	# 1. 验证开局 0–45s 软封顶曲线（0–20s ≤28，20–45s ≤45，45s+ 恢复完整上限 150）
	rs.elapsed_sec = 8.0
	var cap_8s: int = wd.get_runtime_max_live_enemies()
	var e_early: EnemyBase = wd.spawn_enemy_data(_SLIME_DATA, Vector2(260.0, 0.0))
	var dmg_early: float = e_early.contact_damage if e_early != null else 0.0

	rs.elapsed_sec = 32.0
	var cap_32s: int = wd.get_runtime_max_live_enemies()

	rs.elapsed_sec = 52.0
	var cap_52s: int = wd.get_runtime_max_live_enemies()
	var e_late: EnemyBase = wd.spawn_enemy_data(_SLIME_DATA, Vector2(-260.0, 0.0))
	var dmg_late: float = e_late.contact_damage if e_late != null else 0.0

	# 2. 验证高频透明抠图纹理与常规敌人对象池已在竞技场初始化时完成预热
	var prewarmed_ok: bool = bool(arena.call(&"is_assets_prewarmed")) and PlaceholderArt.is_common_textures_prewarmed()
	var slime_pool_ready: bool = PoolManager.has_pool(WaveDirector.get_enemy_pool_key(&"slime"))
	var warrior_pool_ready: bool = PoolManager.has_pool(WaveDirector.get_enemy_pool_key(&"keyboard_warrior"))
	var vfx_tex_ok: bool = PlaceholderArt.get_prewarmed_vfx_texture("res://assets/art/vfx_s17_daipai.png") != null
	await _dispose_node(arena)

	if cap_8s > 28 or cap_32s > 45 or cap_52s != WaveDirector.DEFAULT_MAX_LIVE_ENEMIES:
		return "开局 0–45s 同屏敌人软封顶曲线异常 (8s=%d, 32s=%d, 52s=%d)" % [cap_8s, cap_32s, cap_52s]
	if dmg_early <= 0.0 or dmg_late <= 0.0 or dmg_early >= dmg_late * 0.72:
		return "开局前 45s 普通怪 0.65× 接触伤害过渡系数未生效 (early=%.2f, late=%.2f)" % [dmg_early, dmg_late]
	if not prewarmed_ok or not slime_pool_ready or not warrior_pool_ready or not vfx_tex_ok:
		return "竞技场初始化纹理与敌人对象池预热未就绪 (tex=%s, slime=%s, warrior=%s, vfx=%s)" % [
			str(prewarmed_ok), str(slime_pool_ready), str(warrior_pool_ready), str(vfx_tex_ok)
		]
	return ""

func _test_boss_rush_specs_and_damping() -> String:
	var s1: Dictionary = RunConfig.get_boss_rush_round_spec(1)
	var s2: Dictionary = RunConfig.get_boss_rush_round_spec(2)
	var s3: Dictionary = RunConfig.get_boss_rush_round_spec(3)
	var stg_ok: bool = (
		int(s1["stage_id"]) == int(RunConfig.StageId.STAGE1_CYBER_OFFICE)
		and int(s2["stage_id"]) == int(RunConfig.StageId.STAGE2_SERVER_ROOM)
		and int(s3["stage_id"]) == int(RunConfig.StageId.STAGE3_NEW_YEAR_CITY)
	)
	var hp_ok: bool = (
		is_equal_approx(float(s1["hp_mult"]), 1.25)
		and is_equal_approx(float(s2["hp_mult"]), 1.55)
		and is_equal_approx(float(s3["hp_mult"]), 1.85)
	)
	var damp_ok: bool = (
		is_equal_approx(EnemyBase.BOSS_ENTRANCE_ARMOR_SEC, 1.2)
		and is_equal_approx(EnemyBase.BOSS_SINGLE_HIT_SOFT_CAP_RATIO, 0.06)
		and is_equal_approx(EnemyBase.BOSS_WINDOW_DPS_CAP_RATIO, 0.15)
		and is_equal_approx(EnemyBase.BOSS_WINDOW_OVERFLOW_MULT, 0.35)
	)
	if not stg_ok or not hp_ok or not damp_ok:
		return "Boss Rush 三图三王配置或 Boss 阻尼参数异常 (stg=%s, hp=%s, damp=%s)" % [str(stg_ok), str(hp_ok), str(damp_ok)]
	return ""

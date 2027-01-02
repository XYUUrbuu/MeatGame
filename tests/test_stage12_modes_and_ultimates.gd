extends Node
## 阶段十二深度手感、平衡性与模式重构验收套件（4 组核心用例）：
## 1. 四角色差异化专属大招 + Boss 9% 单重上限 + 豁免 Boss 单击 6% 二次折减校验；
## 2. 纯粹武器模式（WEAPON_PURE）每次 4 选 1 保底 ≥2 张武器/超武卡 + R21 连续 2 次未出第 3 次硬保底 + 武器升级 12% 回血与 140px 清弹补偿；
## 3. 开局 0–45s 刷怪软封顶 + 前 30s 远程射手降频/限占比/弹幕数量软封顶（0–30s ≤20、30–60s ≤45）+ 前 45s 接触/弹幕双衰减 + 武器梯队与贴图预热；
## 4. Boss Rush 彻底移除 + 旧配置/旧存档安全归一化回 NORMAL + 三关 Boss 血量严格递增（13800 → 17200 → 21500）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _SLIME_DATA: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _TURRET_DATA: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _W02_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _W02_EVO_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_evo_gatling.tres")
const _TMP_SAVE_PATH: String = "user://test_stage12_modes_ultimates_tmp.json"
const _LOG_MODULE: String = "TestStage12"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 12（去 Boss Rush / Boss 血量阶梯 / 弹幕控制 / 四角色大招豁免 / 预热防卡顿）验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Four_Character_Unique_Ultimates_And_SingleCap_Exempt", _test_four_character_ultimates)
	await _run_case("Shinobu_Centipede_Dance_Zigzag_Detonation_And_Art", _test_shinobu_centipede_dance)
	await _run_case("Bocchi_180_Densest_Half_Guitar_Sweep_And_Art", _test_bocchi_guitar_sweep_180_targeting)
	await _run_case("Hoshino_And_Jufufu_Reworked_Ult_Assets_Pool_And_Follow", _test_hoshino_and_jufufu_ult_assets_pool_follow)
	await _run_case("Hoshino_Horus_Shield_And_3Blast_Cone_Stun_And_Art", _test_hoshino_horus_shield_and_3blast)
	await _run_case("JuFufu_Tiger_Blossom_TwoSlam_Burn_Weifeng_And_Art", _test_jufufu_tiger_blossom_twoslam_weifeng)
	await _run_case("Hoshino_And_JuFufu_Lifecycle_Cleanup_And_EdgeCases", _test_hoshino_jufufu_lifecycle_and_edge_cases)
	await _run_case("Weapon_Pure_Two_Weapon_Guarantee_R21_Pity_And_Sustain", _test_weapon_pure_pity_and_sustain)
	await _run_case("Early_0_45s_Danmaku_Control_Weapon_Balance_And_Prewarm", _test_early_danmaku_balance_and_prewarm)
	await _run_case("Boss_Rush_Removed_Legacy_Fallback_And_Boss_HP_Ladder", _test_boss_rush_removed_and_boss_hp_ladder)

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
	if not is_equal_approx(UltimateController.BOSS_ULT_MAX_HP_RATIO, 0.09):
		return "BOSS_ULT_MAX_HP_RATIO 应为 0.09，实际 %.3f" % UltimateController.BOSS_ULT_MAX_HP_RATIO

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

		# 放 1 只 Boss（用于检验 ≤9% 单重上限 + 豁免 6% single_cap 二次折减、破韧与易伤）与 1 只高血量普通史莱姆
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

		# 放 1 发近距普通弹与 1 发超远普通弹（1320px > ULT_RADIUS_PX，用于检验星野全屏清弹）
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
			elif boss_loss_ratio < 0.082:
				specific_err = "林加班大招疑似被 Boss 单击 6%% 二次折减压低，实伤占比应接近 9%% (ratio=%.3f)" % boss_loss_ratio
		elif cid == RunConfig.CharacterId.JUAN_AQIANG:
			if player.vent_speed_multiplier < 1.25 or wc.get_temp_attack_speed_cooldown_multiplier() > 0.80:
				specific_err = "卷王阿强大招未施加 4s 移速/攻速爆发 (spd_m=%.2f, atk_cd_m=%.2f)" % [
					player.vent_speed_multiplier, wc.get_temp_attack_speed_cooldown_multiplier()
				]
			elif boss_loss_ratio < 0.082:
				specific_err = "卷王阿强大招疑似被 Boss 二次折减压低 (ratio=%.3f)" % boss_loss_ratio
		elif cid == RunConfig.CharacterId.CYBER_MONK:
			var expected_heal: float = player.max_hp * UltimateController.MONK_HEAL_RATIO
			if impact_cleared[0] < 2:
				specific_err = "星野大招应清除全屏普通弹幕包含远距弹 (cleared=%d)" % impact_cleared[0]
			elif (player.current_hp - hp_before) < expected_heal - 0.5 or player.get_temp_shield_hp() < 50.0:
				specific_err = "星野大招未回复 15%% 生命并赋予护盾 (heal=%.1f/%.1f, shield=%.1f)" % [
					player.current_hp - hp_before, expected_heal, player.get_temp_shield_hp()
				]
			elif boss_loss_ratio < 0.082:
				specific_err = "星野大招疑似被 Boss 单击 6%% 二次折减压低 (ratio=%.3f)" % boss_loss_ratio
		elif cid == RunConfig.CharacterId.JU_FUFU:
			if slime.get_vulnerability_multiplier() < 1.30 or slime.get_vulnerability_remaining() < 4.5:
				specific_err = "橘福福大招未赋予 5s 易伤标记 (mult=%.2f, rem=%.1f)" % [
					slime.get_vulnerability_multiplier(), slime.get_vulnerability_remaining()
				]
			elif boss.get_vulnerability_multiplier() > EnemyBase.BOSS_VULN_CAP + 0.01:
				specific_err = "橘福福大招对 Boss 易伤超出上限 (mult=%.2f)" % boss.get_vulnerability_multiplier()
			elif boss_loss_ratio < 0.082:
				specific_err = "橘福福大招疑似被 Boss 二次折减压低 (ratio=%.3f)" % boss_loss_ratio

		await _dispose_node(arena)

		if not cast_ok or emitted_char[0] != want_char_key:
			return "角色 %s 大招施放或信号角色键异常 (ok=%s, key=%s)" % [String(want_ult_id), str(cast_ok), String(emitted_char[0])]
		if absf(cd_left - UltimateController.ULT_COOLDOWN_SEC) > 0.2 or absf(lock_left - UltimateController.POST_CAST_LOCKOUT_SEC) > 0.2:
			return "角色 %s 大招冷却或回能锁定异常 (cd=%.2f, lock=%.2f)" % [String(want_ult_id), cd_left, lock_left]
		if recorded_dmg <= 0.0 or lin_leaked:
			return "角色 %s 专属大招伤害来源 ID 未独立写入 damage_by_source (dmg=%.1f, lin_leaked=%s)" % [
				String(want_ult_id), recorded_dmg, str(lin_leaked)
			]
		if boss_loss_ratio > UltimateController.BOSS_ULT_MAX_HP_RATIO + 0.01:
			return "角色 %s 大招对 Boss 伤害超出 9%% 上限保护 (ratio=%.3f)" % [String(want_ult_id), boss_loss_ratio]
		if not specific_err.is_empty():
			return specific_err
	return ""

func _test_bocchi_guitar_sweep_180_targeting() -> String:
	# 1. 校验波奇大吉他立绘资产存在、透明四角合规、体积 < 350 KB 且已接入预热缓存
	var guitar_res_path: String = "res://assets/art/vfx_ult_bocchi_guitar.png"
	var guitar_abs_path: String = ProjectSettings.globalize_path(guitar_res_path)
	if not FileAccess.file_exists(guitar_abs_path):
		return "缺少波奇大吉他立绘文件: %s" % guitar_res_path
	var f_check: FileAccess = FileAccess.open(guitar_abs_path, FileAccess.READ)
	var file_bytes: int = f_check.get_length() if f_check != null else 0
	if f_check != null:
		f_check.close()
	if file_bytes <= 0 or file_bytes >= 350 * 1024:
		return "波奇大吉他立绘体积超出限制 (<350KB): %d bytes" % file_bytes
	var g_img: Image = Image.load_from_file(guitar_abs_path)
	if g_img == null or g_img.is_empty():
		return "波奇大吉他 PNG 解码失败"
	var gw: int = g_img.get_width()
	var gh: int = g_img.get_height()
	var corner_a: float = maxf(
		maxf(g_img.get_pixel(0, 0).a, g_img.get_pixel(gw - 1, 0).a),
		maxf(g_img.get_pixel(0, gh - 1).a, g_img.get_pixel(gw - 1, gh - 1).a)
	)
	if corner_a > 0.01:
		return "波奇大吉他立绘四角不透明 (max_corner_a=%.3f)" % corner_a

	# 2. 校验 180° 最密集半圆自动锁定：左侧放 5 只高血怪，右侧放 1 只高血怪
	RunConfig.selected_character = RunConfig.CharacterId.JUAN_AQIANG
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	wc.clear_weapons()
	wd.enabled = false

	var prewarm_guitar: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(guitar_res_path)
	var left_enemies: Array[EnemyBase] = []
	var left_offsets: Array[Vector2] = [
		Vector2(-240.0, -150.0),
		Vector2(-320.0, -60.0),
		Vector2(-280.0, 0.0),
		Vector2(-310.0, 80.0),
		Vector2(-230.0, 160.0),
	]
	for off: Vector2 in left_offsets:
		var e_l: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		e_l.global_position = player.global_position + off
		enemies_box.add_child(e_l)
		e_l.max_hp = 50000.0
		e_l.current_hp = 50000.0
		left_enemies.append(e_l)

	var right_enemy: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	right_enemy.global_position = player.global_position + Vector2(260.0, 0.0)
	enemies_box.add_child(right_enemy)
	right_enemy.max_hp = 50000.0
	right_enemy.current_hp = 50000.0

	# 额外放置 1 名位于视觉/命中半径 580px 之外（650px）的左半场怪，验证不存在“画外空气伤害”
	var far_left_enemy: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	far_left_enemy.global_position = player.global_position + Vector2(-650.0, 0.0)
	enemies_box.add_child(far_left_enemy)
	far_left_enemy.max_hp = 50000.0
	far_left_enemy.current_hp = 50000.0

	ult.add_energy(100.0)
	var cast_ok: bool = ult.try_cast_ultimate()
	ult.finish_cutin_now()

	var chosen_ang: float = ult.get_last_guitar_sweep_angle()
	var sweep_hits: int = ult.get_last_guitar_sweep_hits()
	var ang_err_to_left: float = absf(angle_difference(chosen_ang, PI))
	var left_damaged: int = 0
	for e_l: EnemyBase in left_enemies:
		if e_l.current_hp < e_l.max_hp:
			left_damaged += 1
	var right_untouched: bool = is_equal_approx(right_enemy.current_hp, right_enemy.max_hp)
	var far_untouched: bool = is_equal_approx(far_left_enemy.current_hp, far_left_enemy.max_hp)
	var active_sweep_nodes: int = PoolManager.get_active_count(&"ult_guitar_sweep")
	VFXManager.reset()
	var after_reset_sweep_nodes: int = PoolManager.get_active_count(&"ult_guitar_sweep")
	await _dispose_node(arena)

	if prewarm_guitar == null:
		return "波奇大吉他立绘未进入竞技场预热缓存"
	if not cast_ok or ang_err_to_left > 0.45:
		return "波奇大招未自动锁定敌人最多的左半场 180° (cast=%s, angle=%.3f, err_to_PI=%.3f)" % [str(cast_ok), chosen_ang, ang_err_to_left]
	if sweep_hits != 5 or left_damaged != 5 or not right_untouched or not far_untouched:
		return "波奇 180° 横扫命中范围与视觉半径不精确 (hits=%d, left_damaged=%d/5, right_untouched=%s, far_untouched=%s)" % [
			sweep_hits, left_damaged, str(right_untouched), str(far_untouched)
		]
	if active_sweep_nodes < 1 or after_reset_sweep_nodes != 0:
		return "波奇吉他横扫特效对象池激活/回收异常 (active=%d, after_reset=%d)" % [active_sweep_nodes, after_reset_sweep_nodes]
	return ""

func _validate_ult_png_asset(res_path: String) -> String:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return "缺少奥义特效贴图文件: %s" % res_path
	var f_check: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	var file_bytes: int = f_check.get_length() if f_check != null else 0
	if f_check != null:
		f_check.close()
	if file_bytes <= 0 or file_bytes >= 350 * 1024:
		return "奥义特效贴图体积超出限制 (<350KB): %s (%d bytes)" % [res_path, file_bytes]
	var img: Image = Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return "奥义特效 PNG 解码失败: %s" % res_path
	var w: int = img.get_width()
	var h: int = img.get_height()
	var corner_a: float = maxf(
		maxf(img.get_pixel(0, 0).a, img.get_pixel(w - 1, 0).a),
		maxf(img.get_pixel(0, h - 1).a, img.get_pixel(w - 1, h - 1).a)
	)
	if corner_a > 0.01:
		return "奥义特效贴图四角不透明: %s (max_corner_a=%.3f)" % [res_path, corner_a]
	return ""

func _test_shinobu_centipede_dance() -> String:
	# 1. 校验蝴蝶忍全套 5 张分层绘风奥义贴图存在、体积 < 350 KB、四角透明且接入预热缓存
	var shinobu_paths: Array[String] = [
		"res://assets/art/vfx_ult_shinobu_katana.png",
		"res://assets/art/vfx_ult_shinobu_butterfly.png",
		"res://assets/art/vfx_ult_shinobu_wisteria_mist.png",
		"res://assets/art/vfx_ult_shinobu_slash.png",
		"res://assets/art/vfx_ult_shinobu_wings.png",
	]
	for sp: String in shinobu_paths:
		var asset_err: String = _validate_ult_png_asset(sp)
		if not asset_err.is_empty():
			return asset_err

	# 2. 校验 6 段 Z 字路径生成、首段穿刺+易伤、以及 0.60s 紫藤花毒印延迟同步引爆二段伤害
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wc.clear_weapons()
	wd.enabled = false

	var prewarm_missing: String = ""
	for sp: String in shinobu_paths:
		if PlaceholderArt.get_prewarmed_vfx_texture(sp) == null:
			prewarm_missing = sp
			break
	var slimes: Array[EnemyBase] = []
	for off: Vector2 in [Vector2(-320.0, -180.0), Vector2(310.0, -120.0), Vector2(-280.0, 140.0), Vector2(290.0, 150.0)]:
		var e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		e.global_position = player.global_position + off
		enemies_box.add_child(e)
		e.max_hp = 50000.0
		e.current_hp = 50000.0
		slimes.append(e)

	ult.add_energy(100.0)
	var cast_ok: bool = ult.try_cast_ultimate()
	ult.finish_cutin_now()

	var wp_count: int = ult.get_last_shinobu_waypoints().size()
	var dmg_after_pierce: float = float(rs.damage_by_source.get(&"ULT_LIN_JIABAN", 0.0))
	var hp_after_pierce: float = slimes[0].current_hp
	var vuln_mult: float = slimes[0].get_vulnerability_multiplier()
	var active_centipede_nodes: int = PoolManager.get_active_count(&"ult_centipede_dance")

	# 步进百足蛇腹特效节点越过 0.60s，同时移动主角验证第 3 幕收刃蝶翼紧随主角本体！
	var dance_node: UltShinobuVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltShinobuVFX and (sub as Node2D).visible:
				dance_node = sub as UltShinobuVFX
				break
	var move_offset: Vector2 = Vector2(240.0, -40.0)
	player.global_position += move_offset
	if dance_node != null:
		for _step: int in range(16):
			dance_node.call(&"_process", 0.045)
	var finisher_anchor: Vector2 = dance_node.get_finisher_anchor_local() if dance_node != null else Vector2.ZERO
	var finisher_follows: bool = dance_node != null and finisher_anchor.distance_to(move_offset) < 2.0

	var dmg_after_detonate: float = float(rs.damage_by_source.get(&"ULT_LIN_JIABAN", 0.0))
	var hp_after_detonate: float = slimes[0].current_hp
	var det_hits: int = ult.get_last_shinobu_detonation_hits()
	VFXManager.reset()
	var after_reset_centipede: int = PoolManager.get_active_count(&"ult_centipede_dance")
	await _dispose_node(arena)

	if not prewarm_missing.is_empty():
		return "蝴蝶忍奥义贴图未进入竞技场预热缓存: %s" % prewarm_missing
	if dance_node == null:
		return "蝴蝶忍奥义未通过对象池激活 UltShinobuVFX 节点"
	if not cast_ok or wp_count != 7:
		return "蝴蝶忍百足蛇腹 6 段 Z 字路径生成异常 (cast=%s, wp=%d)" % [str(cast_ok), wp_count]
	if vuln_mult < 1.20 or hp_after_pierce >= 50000.0:
		return "蝴蝶忍首段穿刺伤害或紫藤易伤未生效 (hp=%.1f, vuln=%.2f)" % [hp_after_pierce, vuln_mult]
	if not finisher_follows:
		return "蝴蝶忍第 3 幕巨型蝶翼与收刃日轮刀未跟随移动中的主角 (anchor=%s, expect=%s)" % [str(finisher_anchor), str(move_offset)]
	if det_hits < 4 or hp_after_detonate >= hp_after_pierce - 1.0 or dmg_after_detonate <= dmg_after_pierce + 1.0:
		return "蝴蝶忍紫藤花毒印延迟同步引爆未触发二段伤害 (det_hits=%d, hp %.1f->%.1f, dmg %.1f->%.1f)" % [
			det_hits, hp_after_pierce, hp_after_detonate, dmg_after_pierce, dmg_after_detonate
		]
	if active_centipede_nodes < 1 or after_reset_centipede != 0:
		return "蝴蝶忍百足蛇腹特效对象池激活/回收异常 (active=%d, after_reset=%d)" % [active_centipede_nodes, after_reset_centipede]
	return ""

func _test_hoshino_and_jufufu_ult_assets_pool_follow() -> String:
	# 1. 校验星野 4 张 + 橘福福 4 张（共 8 张）重做奥义贴图均存在、<350KB、四角透明
	var asset_paths: Array[String] = [
		"res://assets/art/vfx_ult_hoshino_shield.png",
		"res://assets/art/vfx_ult_hoshino_shotgun.png",
		"res://assets/art/vfx_ult_hoshino_wave.png",
		"res://assets/art/vfx_ult_hoshino_halo.png",
		"res://assets/art/vfx_ult_jufufu_huwei.png",
		"res://assets/art/vfx_ult_jufufu_claw_slash.png",
		"res://assets/art/vfx_ult_jufufu_fire_cloud.png",
		"res://assets/art/vfx_ult_jufufu_tiger_spirit.png",
	]
	for p: String in asset_paths:
		var err: String = _validate_ult_png_asset(p)
		if not err.is_empty():
			return err

	# 2. 星野（CYBER_MONK）：0 敌人与走位跟随锚点 + 对象池激活/自动归还 + 全部 13 张预热缓存检查
	RunConfig.selected_character = RunConfig.CharacterId.CYBER_MONK
	var arena_h: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_h)
	var player_h: PlayerController = arena_h.get_node("Player") as PlayerController
	var wc_h: WeaponController = arena_h.get_node("WeaponController") as WeaponController
	var wd_h: WaveDirector = arena_h.get_node("WaveDirector") as WaveDirector
	var ult_h: UltimateController = arena_h.get_node("UltimateController") as UltimateController
	wc_h.clear_weapons()
	wd_h.enabled = false

	var prewarm_missing: String = ""
	for p13: String in PlaceholderArt.PREWARM_ULTIMATE_VFX_PATHS:
		if PlaceholderArt.get_prewarmed_vfx_texture(p13) == null:
			prewarm_missing = p13
			break

	ult_h.add_energy(100.0)
	var cast_h_ok: bool = ult_h.try_cast_ultimate()
	ult_h.finish_cutin_now()
	var active_lotus: int = PoolManager.get_active_count(&"ult_lotus_domain")
	var hoshino_node: UltHoshinoHorusVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltHoshinoHorusVFX and (sub as Node2D).visible:
				hoshino_node = sub as UltHoshinoHorusVFX
				break
	var move_h: Vector2 = Vector2(-180.0, 95.0)
	player_h.global_position += move_h
	if hoshino_node != null:
		hoshino_node.call(&"_process", 0.04)
	var h_anchor: Vector2 = hoshino_node.get_anchor_local() if hoshino_node != null else Vector2.ZERO
	var h_follows: bool = hoshino_node != null and h_anchor.distance_to(move_h) < 2.0
	if hoshino_node != null:
		for _step_h: int in range(36):
			if not hoshino_node.visible:
				break
			hoshino_node.call(&"_process", 0.04)
	var lotus_after_finish: int = PoolManager.get_active_count(&"ult_lotus_domain")
	VFXManager.reset()
	await _dispose_node(arena_h)

	if not prewarm_missing.is_empty():
		return "重做奥义贴图未进入竞技场预热缓存: %s" % prewarm_missing
	if not cast_h_ok or active_lotus < 1 or hoshino_node == null:
		return "星野重做奥义 UltHoshinoHorusVFX 对象池激活异常 (cast=%s, active=%d)" % [str(cast_h_ok), active_lotus]
	if not h_follows:
		return "星野奥义未跟随移动主角 (anchor=%s, expect=%s)" % [str(h_anchor), str(move_h)]
	if lotus_after_finish != 0:
		return "星野奥义播完后未自动归还对象池 (remain=%d)" % lotus_after_finish

	# 3. 橘福福（JU_FUFU）：0 敌人与走位跟随锚点 + 对象池激活/自动归还校验
	_reset_globals()
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena_j: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_j)
	var player_j: PlayerController = arena_j.get_node("Player") as PlayerController
	var wc_j: WeaponController = arena_j.get_node("WeaponController") as WeaponController
	var wd_j: WaveDirector = arena_j.get_node("WaveDirector") as WaveDirector
	var ult_j: UltimateController = arena_j.get_node("UltimateController") as UltimateController
	wc_j.clear_weapons()
	wd_j.enabled = false

	ult_j.add_energy(100.0)
	var cast_j_ok: bool = ult_j.try_cast_ultimate()
	ult_j.finish_cutin_now()
	var active_tiger: int = PoolManager.get_active_count(&"ult_tiger_flurry")
	var jufufu_node: UltJufufuTigerVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltJufufuTigerVFX and (sub as Node2D).visible:
				jufufu_node = sub as UltJufufuTigerVFX
				break
	var move_j: Vector2 = Vector2(210.0, -75.0)
	player_j.global_position += move_j
	if jufufu_node != null:
		jufufu_node.call(&"_process", 0.04)
	var j_anchor: Vector2 = jufufu_node.get_anchor_local() if jufufu_node != null else Vector2.ZERO
	var j_follows: bool = jufufu_node != null and j_anchor.distance_to(move_j) < 2.0
	if jufufu_node != null:
		for _step_j: int in range(38):
			if not jufufu_node.visible:
				break
			jufufu_node.call(&"_process", 0.04)
	var tiger_after_finish: int = PoolManager.get_active_count(&"ult_tiger_flurry")
	VFXManager.reset()
	await _dispose_node(arena_j)

	if not cast_j_ok or active_tiger < 1 or jufufu_node == null:
		return "橘福福重做奥义 UltJufufuTigerVFX 对象池激活异常 (cast=%s, active=%d)" % [str(cast_j_ok), active_tiger]
	if not j_follows:
		return "橘福福奥义未跟随移动主角 (anchor=%s, expect=%s)" % [str(j_anchor), str(move_j)]
	if tiger_after_finish != 0:
		return "橘福福奥义播完后未自动归还对象池 (remain=%d)" % tiger_after_finish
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

func _test_early_danmaku_balance_and_prewarm() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var hazards_box: Node2D = arena.get_node("HazardsContainer") as Node2D
	wd.enabled = false

	# 1. 验证开局 0–45s 同屏敌人数软封顶与接触伤害 0.65×
	rs.elapsed_sec = 8.0
	wd._sync_static_combat_clock()
	var cap_8s: int = wd.get_runtime_max_live_enemies()
	var e_early: EnemyBase = wd.spawn_enemy_data(_SLIME_DATA, Vector2(260.0, 0.0))
	var dmg_early: float = e_early.contact_damage if e_early != null else 0.0

	# 2. 验证前 30s 远程炮台射击冷却 ×1.45、前 45s 弹幕伤害 ×0.60 且同屏敌弹软封顶 ≤20 颗
	var early_turrets: Array[EnemyDanmakuTurret] = []
	for ti: int in range(10):
		var t_node: EnemyDanmakuTurret = wd.spawn_enemy_data(_TURRET_DATA, Vector2(-300.0 + float(ti) * 40.0, 180.0)) as EnemyDanmakuTurret
		if t_node != null:
			early_turrets.append(t_node)
	var early_cd_mult: float = early_turrets[0].ability_cooldown_multiplier if not early_turrets.is_empty() else 0.0
	var early_ranged_mult: float = early_turrets[0].ranged_damage_multiplier if not early_turrets.is_empty() else 0.0
	for t_node: EnemyDanmakuTurret in early_turrets:
		t_node._fire_spread_volley()
	var bullets_30s: int = WaveDirector.count_active_ordinary_enemy_bullets(hazards_box)
	var first_early_bullet_dmg: float = 0.0
	for h_child: Node in hazards_box.get_children():
		if h_child is HazardBase and (h_child as CanvasItem).visible and not (h_child as HazardBase).is_boss:
			first_early_bullet_dmg = (h_child as HazardBase).damage
			break

	# 3. 推进到 38s 验证 30–60s 同屏敌弹软封顶 ≤45 颗
	rs.elapsed_sec = 38.0
	wd._sync_static_combat_clock()
	var cap_38s: int = wd.get_runtime_max_live_enemies()
	for _volley: int in range(2):
		for t_node: EnemyDanmakuTurret in early_turrets:
			t_node._fire_spread_volley()
	var bullets_60s: int = WaveDirector.count_active_ordinary_enemy_bullets(hazards_box)

	# 4. 推进到 52s 验证 45s+ 接触伤害与完整上限恢复
	rs.elapsed_sec = 52.0
	wd._sync_static_combat_clock()
	var cap_52s: int = wd.get_runtime_max_live_enemies()
	var e_late: EnemyBase = wd.spawn_enemy_data(_SLIME_DATA, Vector2(-260.0, 0.0))
	var dmg_late: float = e_late.contact_damage if e_late != null else 0.0

	# 5. 验证武器梯队再平衡与高频纹理/对象池预热
	var weapon_tier_ok: bool = (
		is_equal_approx(_W01_DATA.base_damage, 34.0)
		and is_equal_approx(_W02_DATA.base_damage, 11.0)
		and is_equal_approx(_W02_EVO_DATA.base_damage, 16.0)
		and is_equal_approx(AutoSkillDirector.get_ding_chain_base_cooldown(1), 2.05)
		and is_equal_approx(WeaponDingChainEntity.BOUNCE_DAMAGE_GROWTH, 0.08)
	)
	var prewarmed_ok: bool = bool(arena.call(&"is_assets_prewarmed")) and PlaceholderArt.is_common_textures_prewarmed()
	var slime_pool_ready: bool = PoolManager.has_pool(WaveDirector.get_enemy_pool_key(&"slime"))
	var vfx_tex_ok: bool = PlaceholderArt.get_prewarmed_vfx_texture("res://assets/art/vfx_s17_daipai.png") != null
	await _dispose_node(arena)

	if cap_8s > 28 or cap_38s > 45 or cap_52s != WaveDirector.DEFAULT_MAX_LIVE_ENEMIES:
		return "开局 0–45s 同屏敌人软封顶曲线异常 (8s=%d, 38s=%d, 52s=%d)" % [cap_8s, cap_38s, cap_52s]
	if dmg_early <= 0.0 or dmg_late <= 0.0 or dmg_early >= dmg_late * 0.72:
		return "开局前 45s 普通怪 0.65× 接触伤害过渡系数未生效 (early=%.2f, late=%.2f)" % [dmg_early, dmg_late]
	if early_cd_mult < 1.44 or early_ranged_mult > 0.68 or first_early_bullet_dmg <= 0.0 or first_early_bullet_dmg > 8.0:
		return "开局前 30–45s 远程射手冷却或弹幕伤害衰减异常 (cd_m=%.2f, ranged_m=%.2f, bullet_dmg=%.2f)" % [
			early_cd_mult, early_ranged_mult, first_early_bullet_dmg
		]
	if bullets_30s > 20 or bullets_30s < 18 or bullets_60s > 45 or bullets_60s <= 20:
		return "前 0–60s 同屏普通敌弹软封顶异常 (0-30s=%d/20, 30-60s=%d/45)" % [bullets_30s, bullets_60s]
	if not weapon_tier_ok:
		return "W01/W02/W02_EVO/S25 武器与技能梯队平衡数值异常"
	if not prewarmed_ok or not slime_pool_ready or not vfx_tex_ok:
		return "竞技场初始化纹理与敌人对象池预热未就绪 (tex=%s, slime=%s, vfx=%s)" % [
			str(prewarmed_ok), str(slime_pool_ready), str(vfx_tex_ok)
		]
	return ""

func _test_boss_rush_removed_and_boss_hp_ladder() -> String:
	# 1. 验证 Boss Rush 模式与入口已彻底移除，且旧枚举值 2 / "BOSS_RUSH" 安全回退 NORMAL
	var no_br_enum: bool = not RunConfig.StageMode.has("BOSS_RUSH") and not RunConfig.GameplayMode.has("BOSS_RUSH")
	var san_int: bool = RunConfig.sanitize_mode_value(2) == RunConfig.StageMode.QUICK_3M
	var san_str: bool = RunConfig.sanitize_mode_value("BOSS_RUSH") == RunConfig.StageMode.QUICK_3M
	var san_gm: bool = RunConfig.sanitize_gameplay_mode_value(2) == RunConfig.GameplayMode.NORMAL
	var has_br_ach: bool = false
	for item: Dictionary in SaveManager.ACHIEVEMENT_CATALOG:
		if String(item.get("id", "")) == "boss_rush_clear":
			has_br_ach = true
			break

	# 写入含废弃 BOSS_RUSH 字段的旧存档，验证 load_save 不崩溃、不污染且安全归一化回 NORMAL
	var legacy_payload: Dictionary = {
		"version": 1,
		"total_gold": 320,
		"selected_mode": "BOSS_RUSH",
		"boss_rush_clears": 4,
		"best_boss_rush_sec": 142.5,
		"unlocked_achievements": ["kill_150_run", "boss_rush_clear"],
	}
	var f: FileAccess = FileAccess.open(_TMP_SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return "无法创建旧存档测试文件"
	f.store_string(JSON.stringify(legacy_payload, "\t"))
	f.close()
	RunConfig.set_mode(RunConfig.StageMode.WEAPON_PURE)
	var loaded_ok: bool = SaveManager.load_save()
	var fallback_normal: bool = (
		RunConfig.get_gameplay_mode() == RunConfig.GameplayMode.NORMAL
		and RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M
		and SaveManager.total_gold == 320
		and SaveManager.is_achievement_unlocked("kill_150_run")
		and not SaveManager.is_achievement_unlocked("boss_rush_clear")
	)

	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	var ui_no_br: bool = not ls.has_method(&"get_boss_rush_mode_button") and ls.get_normal_mode_button() != null and ls.get_weapon_pure_mode_button() != null
	await _dispose_node(ls)

	# 2. 验证三大关卡 Boss 基础血量严格递增（13800 → 17200 → 21500）
	var d_nailong: EnemyData = load("res://data/enemies/res_enemy_boss_nailong.tres") as EnemyData
	var d_ai: EnemyData = load("res://data/enemies/res_enemy_boss_ai_core.tres") as EnemyData
	var d_nian: EnemyData = load("res://data/enemies/res_enemy_boss_nian.tres") as EnemyData
	var hp1: float = d_nailong.max_hp if d_nailong != null else 0.0
	var hp2: float = d_ai.max_hp if d_ai != null else 0.0
	var hp3: float = d_nian.max_hp if d_nian != null else 0.0
	var ladder_ok: bool = (
		is_equal_approx(hp1, 13800.0)
		and is_equal_approx(hp2, 17200.0)
		and is_equal_approx(hp3, 21500.0)
		and hp1 < hp2
		and hp2 < hp3
	)

	if not no_br_enum or not san_int or not san_str or not san_gm or has_br_ach or not ui_no_br:
		return "Boss Rush 清理或旧值归一化校验失败 (no_enum=%s, san=%s/%s/%s, br_ach=%s, ui=%s)" % [
			str(no_br_enum), str(san_int), str(san_str), str(san_gm), str(has_br_ach), str(ui_no_br)
		]
	if not loaded_ok or not fallback_normal:
		return "含废弃 BOSS_RUSH 字段的旧存档加载未安全回退 NORMAL (loaded=%s, fallback=%s, mode=%d)" % [
			str(loaded_ok), str(fallback_normal), int(RunConfig.selected_mode)
		]
	if not ladder_ok:
		return "三大关卡 Boss 基础血量阶梯未呈严格递增 13800→17200→21500 (actual=%.1f, %.1f, %.1f)" % [hp1, hp2, hp3]
	return ""


func _verify_vfx_png_asset(res_path: String, label: String) -> String:
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_p):
		return "缺少%s贴图文件: %s" % [label, res_path]
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
	var bytes: int = f.get_length() if f != null else 0
	if f != null:
		f.close()
	if bytes <= 0 or bytes >= 350 * 1024:
		return "%s贴图体积超出限制 (<350KB): %d bytes" % [label, bytes]
	var img: Image = Image.load_from_file(abs_p)
	if img == null or img.is_empty():
		return "%s PNG 解码失败" % label
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ca: float = maxf(
		maxf(img.get_pixel(0, 0).a, img.get_pixel(w - 1, 0).a),
		maxf(img.get_pixel(0, h - 1).a, img.get_pixel(w - 1, h - 1).a)
	)
	if ca > 0.01:
		return "%s贴图四角不透明 (max_corner_a=%.3f)" % [label, ca]
	return ""

func _test_hoshino_horus_shield_and_3blast() -> String:
	var hoshino_paths: Array[String] = [
		"res://assets/art/vfx_ult_hoshino_shield.png",
		"res://assets/art/vfx_ult_hoshino_shotgun.png",
		"res://assets/art/vfx_ult_hoshino_wave.png",
		"res://assets/art/vfx_ult_hoshino_halo.png",
	]
	for hp: String in hoshino_paths:
		var err_h: String = _verify_vfx_png_asset(hp, "星野奥义")
		if not err_h.is_empty():
			return err_h

	RunConfig.selected_character = RunConfig.CharacterId.CYBER_MONK
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wc.clear_weapons()
	wd.enabled = false

	var pw_missing: String = ""
	for hp: String in hoshino_paths:
		if PlaceholderArt.get_prewarmed_vfx_texture(hp) == null:
			pw_missing = hp
			break

	# 右侧 104° 扇形内放 4 只高血怪，左侧放 1 只怪验证最密扇形锁定与画外不误伤
	var right_pack: Array[EnemyBase] = []
	for off: Vector2 in [Vector2(220.0, -90.0), Vector2(310.0, -25.0), Vector2(280.0, 40.0), Vector2(340.0, 95.0)]:
		var e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		e.global_position = player.global_position + off
		enemies_box.add_child(e)
		e.max_hp = 50000.0
		e.current_hp = 50000.0
		right_pack.append(e)

	var behind_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	behind_e.global_position = player.global_position + Vector2(-420.0, 0.0)
	enemies_box.add_child(behind_e)
	behind_e.max_hp = 50000.0
	behind_e.current_hp = 50000.0

	ult.add_energy(100.0)
	var cast_ok: bool = ult.try_cast_ultimate()
	ult.finish_cutin_now()

	var dmg_after_b1: float = float(rs.damage_by_source.get(&"ULT_CYBER_MONK", 0.0))
	var stun_rem: float = right_pack[0].get_stun_remaining()
	var cone_ang: float = ult.get_last_hoshino_cone_angle()
	var ang_err: float = absf(angle_difference(cone_ang, 0.0))

	# 步进对象池中的 UltHoshinoHorusVFX 节点越过 0.48s 触发第 2、3 发重型喷子连轰
	var hoshino_node: UltHoshinoHorusVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltHoshinoHorusVFX and (sub as Node2D).visible:
				hoshino_node = sub as UltHoshinoHorusVFX
				break
	if hoshino_node != null:
		for _s: int in range(18):
			hoshino_node.call(&"_process", 0.04)

	var blast_cnt: int = ult.get_last_hoshino_blast_count()
	var dmg_after_b3: float = float(rs.damage_by_source.get(&"ULT_CYBER_MONK", 0.0))
	var behind_untouched: bool = is_equal_approx(behind_e.current_hp, behind_e.max_hp)
	VFXManager.reset()
	await _dispose_node(arena)

	if not pw_missing.is_empty():
		return "星野大招贴图未进入竞技场预热缓存: %s" % pw_missing
	if not cast_ok or ang_err > 0.35:
		return "星野 104° 最密扇形锁定异常 (cast=%s, ang=%.3f, err=%.3f)" % [str(cast_ok), cone_ang, ang_err]
	if stun_rem < 1.70:
		return "星野重型霰弹未施加 1.8s 眩晕 (stun_rem=%.2f)" % stun_rem
	if blast_cnt != 3 or dmg_after_b3 <= dmg_after_b1 * 2.1:
		return "星野 3 连重型喷子未完整触发 3 发递增伤害 (blasts=%d, b1=%.1f, b3=%.1f)" % [blast_cnt, dmg_after_b1, dmg_after_b3]
	if not behind_untouched:
		return "星野扇形背面 420px 敌人不应吃到扇形霰弹伤害"
	return ""

func _test_jufufu_tiger_blossom_twoslam_weifeng() -> String:
	var jufufu_paths: Array[String] = [
		"res://assets/art/vfx_ult_jufufu_huwei.png",
		"res://assets/art/vfx_ult_jufufu_claw_slash.png",
		"res://assets/art/vfx_ult_jufufu_fire_cloud.png",
		"res://assets/art/vfx_ult_jufufu_tiger_spirit.png",
	]
	for jp: String in jufufu_paths:
		var err_j: String = _verify_vfx_png_asset(jp, "橘福福奥义")
		if not err_j.is_empty():
			return err_j

	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wc.clear_weapons()
	wd.enabled = false

	var pw_missing: String = ""
	for jp: String in jufufu_paths:
		if PlaceholderArt.get_prewarmed_vfx_texture(jp) == null:
			pw_missing = jp
			break

	# 核心聚落（位于 +220 处，第一砸 420px 与第二砸 560px 均命中）+ 外环目标（距聚落 490px，仅第二砸 560px 命中）
	var core_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	core_e.global_position = player.global_position + Vector2(220.0, 0.0)
	enemies_box.add_child(core_e)
	core_e.max_hp = 50000.0
	core_e.current_hp = 50000.0

	var outer_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	outer_e.global_position = player.global_position + Vector2(710.0, 0.0)
	enemies_box.add_child(outer_e)
	outer_e.max_hp = 50000.0
	outer_e.current_hp = 50000.0

	ult.add_energy(100.0)
	var cast_ok: bool = ult.try_cast_ultimate()
	ult.finish_cutin_now()

	var weifeng_active: bool = player.is_weifeng_active()
	var crit_bonus_active: float = DamagePipeline.get_bonus_crit_damage_multiplier()
	var core_burning: bool = core_e.is_burning()
	var core_hp_after_s1: float = core_e.current_hp
	var outer_hp_after_s1: float = outer_e.current_hp

	# 验证【威风】霸体免疫减速
	player.apply_brief_slow(0.65, 2.0)
	var immune_to_slow: bool = is_equal_approx(player.slow_speed_multiplier, 1.0)

	# 步进对象池中的 UltJufufuTigerVFX 节点越过 0.51s 触发第二砸（更大范围与更高伤害）
	var jufufu_node: UltJufufuTigerVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltJufufuTigerVFX and (sub as Node2D).visible:
				jufufu_node = sub as UltJufufuTigerVFX
				break
	if jufufu_node != null:
		for _s: int in range(16):
			jufufu_node.call(&"_process", 0.04)

	var s2_hits: int = ult.get_last_jufufu_slam2_hits()
	var core_hp_after_s2: float = core_e.current_hp
	var outer_hp_after_s2: float = outer_e.current_hp
	var ult_recorded_dmg: float = float(rs.damage_by_source.get(&"ULT_JU_FUFU", 0.0))

	# 步进 0.60s 验证灼烧 DOT 实际扣血
	core_e.step_ai(0.60)
	var core_hp_after_burn: float = core_e.current_hp
	var s1_loss: float = 50000.0 - core_hp_after_s1
	var s2_loss: float = core_hp_after_s1 - core_hp_after_s2
	VFXManager.reset()
	await _dispose_node(arena)

	if not pw_missing.is_empty():
		return "橘福福大招贴图未进入竞技场预热缓存: %s" % pw_missing
	if not cast_ok or not weifeng_active or crit_bonus_active < 0.40 or not immune_to_slow or ult_recorded_dmg <= 0.0:
		return "橘福福【威风】霸体/暴伤加成或伤害统计未生效 (cast=%s, wf=%s, crit_b=%.2f, immune=%s, dmg=%.1f)" % [
			str(cast_ok), str(weifeng_active), crit_bonus_active, str(immune_to_slow), ult_recorded_dmg
		]
	if not core_burning or core_hp_after_burn >= core_hp_after_s2 - 0.5:
		return "橘福福烈焰灼烧 DOT 未持续扣血 (burning=%s, before=%.1f, after=%.1f)" % [
			str(core_burning), core_hp_after_s2, core_hp_after_burn
		]
	if s2_hits < 2 or outer_hp_after_s1 < 49999.0 or outer_hp_after_s2 >= 49999.0 or s2_loss <= s1_loss:
		return "橘福福第二砸应拥有更大范围与更高伤害 (s2_hits=%d, outer %.1f->%.1f, s1_loss=%.1f, s2_loss=%.1f)" % [
			s2_hits, outer_hp_after_s1, outer_hp_after_s2, s1_loss, s2_loss
		]
	return ""

func _test_hoshino_jufufu_lifecycle_and_edge_cases() -> String:
	# 1. 校验全部 13 张三主角重做大招贴图均已列入 PlaceholderArt.PREWARM_VFX_ART_PATHS
	for req_path: String in PlaceholderArt.PREWARM_ULTIMATE_VFX_PATHS:
		if not PlaceholderArt.PREWARM_VFX_ART_PATHS.has(req_path):
			return "PREWARM_VFX_ART_PATHS 缺少重做大招贴图预热路径: %s" % req_path

	# 2. 校验星野开大后中途死亡：第 2/3 发延迟回调必须立即中止，且 VFXManager.reset() 能彻底回收池化演出节点
	RunConfig.selected_character = RunConfig.CharacterId.CYBER_MONK
	var arena1: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena1)
	var p1: PlayerController = arena1.get_node("Player") as PlayerController
	var wc1: WeaponController = arena1.get_node("WeaponController") as WeaponController
	var wd1: WaveDirector = arena1.get_node("WaveDirector") as WaveDirector
	var ult1: UltimateController = arena1.get_node("UltimateController") as UltimateController
	var enemies1: Node2D = arena1.get_node("EnemiesContainer") as Node2D
	wc1.clear_weapons()
	wd1.enabled = false

	var e1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e1.global_position = p1.global_position + Vector2(240.0, 0.0)
	enemies1.add_child(e1)
	e1.max_hp = 50000.0
	e1.current_hp = 50000.0

	ult1.add_energy(100.0)
	ult1.try_cast_ultimate()
	ult1.finish_cutin_now()
	var hp_after_b1: float = e1.current_hp
	var count_after_b1: int = ult1.get_last_hoshino_blast_count()

	# 模拟玩家在第 2 发前阵亡
	p1.is_dead = true
	var hoshino_vfx: UltHoshinoHorusVFX = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltHoshinoHorusVFX and (sub as Node2D).visible:
				hoshino_vfx = sub as UltHoshinoHorusVFX
				break
	if hoshino_vfx == null:
		await _dispose_node(arena1)
		return "星野开大后未找到对象池中的 UltHoshinoHorusVFX 演出节点"
	for _i: int in range(18):
		if is_instance_valid(hoshino_vfx) and hoshino_vfx.visible:
			hoshino_vfx.call(&"_process", 0.04)
	var hp_after_dead_step: float = e1.current_hp
	var count_after_dead_step: int = ult1.get_last_hoshino_blast_count()
	VFXManager.reset()
	var lotus_after_reset: int = PoolManager.get_active_count(&"ult_lotus_domain")
	await _dispose_node(arena1)
	if count_after_b1 != 1 or count_after_dead_step != 1 or absf(hp_after_dead_step - hp_after_b1) > 0.01:
		return "星野死亡后第 2/3 发延迟回调未中止 (count %d->%d, hp %.1f->%.1f)" % [
			count_after_b1, count_after_dead_step, hp_after_b1, hp_after_dead_step
		]
	if lotus_after_reset != 0:
		return "VFXManager.reset() 未回收星野 UltHoshinoHorusVFX 节点 (remain=%d)" % lotus_after_reset

	# 3. 校验橘福福开大后：(a) 玩家阵亡瞬间清零【威风】全局暴伤加成；(b) VFXManager.reset() 回收池化演出节点且第 2 砸不再触发；(c) 0 敌人安全施放无 NaN
	_reset_globals()
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena2: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena2)
	var p2: PlayerController = arena2.get_node("Player") as PlayerController
	var wc2: WeaponController = arena2.get_node("WeaponController") as WeaponController
	var wd2: WaveDirector = arena2.get_node("WaveDirector") as WaveDirector
	var ult2: UltimateController = arena2.get_node("UltimateController") as UltimateController
	wc2.clear_weapons()
	wd2.enabled = false
	p2.global_position = Vector2(320.0, 220.0)

	# 0 敌人场景施放橘福福大招
	ult2.add_energy(100.0)
	var j_cast_ok: bool = ult2.try_cast_ultimate()
	ult2.finish_cutin_now()
	var zero_enemy_center: Vector2 = ult2.get_last_jufufu_slam_center()
	var crit_before_death: float = DamagePipeline.get_bonus_crit_damage_multiplier()

	# 模拟致死伤害并检验【威风】暴伤立即清零
	p2.death_defy_level = 0
	p2.temp_shield_hp = 0.0
	p2.take_damage(999999.0, &"test_lethal")
	var crit_after_death: float = DamagePipeline.get_bonus_crit_damage_multiplier()

	# 检验 VFXManager.reset() 能彻底回收对象池中的 UltJufufuTigerVFX 节点
	VFXManager.reset()
	await get_tree().process_frame
	var active_jufufu_after_reset: int = PoolManager.get_active_count(&"ult_tiger_flurry")
	await _dispose_node(arena2)

	if not j_cast_ok or is_nan(zero_enemy_center.x) or is_nan(zero_enemy_center.y):
		return "橘福福 0 敌人施放大招失败或落点含 NaN (ok=%s, center=%s)" % [str(j_cast_ok), str(zero_enemy_center)]
	if crit_before_death < 0.40 or crit_after_death > 0.001:
		return "橘福福阵亡时未清零【威风】全局暴伤加成 (before=%.2f, after=%.2f)" % [crit_before_death, crit_after_death]
	if active_jufufu_after_reset != 0:
		return "VFXManager.reset() 未回收橘福福 UltJufufuTigerVFX 池化节点 (remain=%d)" % active_jufufu_after_reset
	return ""

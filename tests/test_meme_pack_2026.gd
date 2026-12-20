extends Node
## 2026 潮流梗图与武器视觉素材包自动化验收套件（4 组用例）：
## 1. 校验 19 张全新联网下载并规范裁切（512×268）的武器/绝技/梗图遗物卡面零回退热加载及 HUD 方图自动裁切；
## 2. 校验 4 件全新近几年爆梗遗物（R23 卡皮巴拉 / R24 打工人吗喽 / R25 曼波 / R26 赚大钱负鼠）资源注册与图鉴收录；
## 3. 校验 R23–R26 局内授予后真实改变主角/武器/经济数值并同步写入图鉴发现记录；
## 4. 校验 CodexScreen 与 4 选 1 LevelUpScreen 票据卡完整渲染（支持 MEATGAME_CAPTURE_DIR 实机 Vulkan 截图核验）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _LEVEL_UP_SCENE: PackedScene = preload("res://scenes/ui/level_up_screen.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_meme_pack_2026.json"
const _LOG_MODULE: String = "TestMemePack2026"

const _EXPECTED_19_CARD_IDS: Array[StringName] = [
	&"W01",
	&"W01_EVO",
	&"W02",
	&"W03",
	&"W04",
	&"S01",
	&"R01",
	&"S05_SUPER_PIE",
	&"S06_MEETING_PULL",
	&"S10_DRAGON_DANMAKU_CARP",
	&"S11_COME_HERE",
	&"S12_LOVE_MYSELF",
	&"S13_TIME_ALMOST_UP",
	&"S14_RUN_AWAY_BRO",
	&"S15_NAH_ID_WIN",
	&"S16_WINTER_IS_COMING",
	&"S17_DAIPAI",
	&"S18_NO_SUCH_PERSON",
	&"R23",
	&"R24",
	&"R25",
	&"R26",
]

const _NEW_RELIC_IDS: Array[StringName] = [
	&"R23",
	&"R24",
	&"R25",
	&"R26",
]

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 2026 潮流梗图与武器素材包自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Web_Card_Art_All_18_Loaded", _test_all_19_cards_loaded)
	await _run_case("Relic_R23_R26_Catalog_And_Codex", _test_r23_r26_catalog_and_codex)
	await _run_case("Relic_R23_R26_Combat_Stats_Apply", _test_r23_r26_combat_stats)
	await _run_case("S11_ComeHere_Far_Pull_And_Shockwave", _test_s11_come_here_skill)
	await _run_case("S12_LoveMyself_Heal_Shield_ClearBullets_Hearts", _test_s12_love_myself_skill)
	await _run_case("S13_TimeAlmostUp_Hostile_TimeStop_And_Shatter", _test_s13_time_stop_skill)
	await _run_case("S14_RunAwayBro_Escape_Speed_And_TailMines", _test_s14_run_away_skill)
	await _run_case("S15_NahIdWin_OneTime_Split_And_RunawayLegs", _test_s15_nah_id_win_skill)
	await _run_case("S16_WinterIsComing_SnowKing_Damage_And_Slow", _test_s16_winter_domain_skill)
	await _run_case("S17_Daipai_Cutout_Stomp_And_Aftershock", _test_s17_daipai_skill)
	await _run_case("S18_NoSuchPerson_Execute_Vuln_And_Vanish", _test_s18_no_such_person_skill)
	await _run_case("W04_Dayun_Doro_Truck_Cutout_VFX", _test_w04_dayun_truck_vfx)
	await _run_case("Cutout_VFX_Pack_And_AutoSkill_Stagger", _test_cutout_vfx_and_stagger)
	await _run_case("R19_GrinCat_Crit_Meme_Pop_And_Splash", _test_r19_grin_cat_vfx)
	await _run_case("UI_Codex_And_LevelUp_Card_Render", _test_ui_render_and_capture)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	Log.info(_LOG_MODULE, "========== 验收汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	RunConfig.clear_heat_affixes()
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	var t0: int = Time.get_ticks_usec()
	var err: String = String(await fn.call())
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.1f ms)" % [label, elapsed_ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s (%.1f ms)" % [label, err, elapsed_ms])

func _cleanup_tmp_file() -> void:
	var abs_p: String = ProjectSettings.globalize_path(_TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_all_19_cards_loaded() -> String:
	PlaceholderArt.clear_drop_in_cache()
	for cid: StringName in _EXPECTED_19_CARD_IDS:
		var found_path: String = PlaceholderArt.find_drop_in_card_path(cid)
		if found_path.is_empty():
			return "未在 assets/art/cards/ 中找到素材卡: %s" % String(cid)
		var card_tex: Texture2D = PlaceholderArt.resolve_card_art(cid, 2, null, null)
		if card_tex == null:
			return "resolve_card_art 返回 null: %s" % String(cid)
		var csize: Vector2i = Vector2i(int(card_tex.get_width()), int(card_tex.get_height()))
		if csize != Vector2i(512, 268):
			return "卡面 %s 尺寸预期 512x268，实际为 %dx%d（可能退回程序占位图）" % [String(cid), csize.x, csize.y]
		var icon_tex: Texture2D = PlaceholderArt.resolve_item_icon(cid, 2, null)
		if icon_tex == null:
			return "resolve_item_icon 返回 null: %s" % String(cid)
		if icon_tex.get_width() < 48 or icon_tex.get_height() < 48:
			return "HUD 复用图标 %s 尺寸异常: %dx%d" % [String(cid), icon_tex.get_width(), icon_tex.get_height()]
	return ""

func _test_r23_r26_catalog_and_codex() -> String:
	var expected_paths: Dictionary = {
		&"R23": "res://data/relics/res_relic_r23_capybara.tres",
		&"R24": "res://data/relics/res_relic_r24_malou.tres",
		&"R25": "res://data/relics/res_relic_r25_mambo.tres",
		&"R26": "res://data/relics/res_relic_r26_opossum.tres",
	}
	for rid: StringName in _NEW_RELIC_IDS:
		var p: String = String(expected_paths[rid])
		if not LevelUpManager.DEFAULT_RELIC_PATHS.has(p):
			return "LevelUpManager.DEFAULT_RELIC_PATHS 缺少 %s" % p
		if not ResourceLoader.exists(p):
			return "资源文件不存在: %s" % p
		var res: Resource = ResourceLoader.load(p)
		if not (res is RelicData):
			return "资源不是 RelicData: %s" % p
		var rd: RelicData = res as RelicData
		if rd.id != rid or rd.display_name.is_empty() or rd.description_bbcode.is_empty() or rd.evolution_preview.is_empty():
			return "RelicData 字段缺失: %s" % String(rid)

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	await get_tree().process_frame
	var count: int = codex.get_relic_catalog_count()
	await _dispose_node(codex)
	if count < 28:
		return "CodexScreen 遗物图鉴条目数预期 >= 28，实际 %d" % count
	return ""

func _test_s11_come_here_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	if not lum.grant_relic_by_id(&"S11_COME_HERE") or wc.get_come_here_level() != 1:
		await _dispose_node(arena)
		return "授予 S11_COME_HERE 失败（lv=%d）" % wc.get_come_here_level()
	var dmg_lv1: float = wc.get_come_here_damage()
	var rng_lv1: float = wc.get_come_here_range()
	lum.grant_relic_by_id(&"S11_COME_HERE")
	lum.grant_relic_by_id(&"S11_COME_HERE")
	if wc.get_come_here_level() != 3 or wc.get_come_here_damage() <= dmg_lv1 or wc.get_come_here_range() <= rng_lv1:
		await _dispose_node(arena)
		return "S11_COME_HERE 升阶数值未正确增长（lv=%d dmg=%.1f->%.1f range=%.1f->%.1f）" % [wc.get_come_here_level(), dmg_lv1, wc.get_come_here_damage(), rng_lv1, wc.get_come_here_range()]

	# 在主角远距离 680~860px 放置 3 只高血量测试怪，另在近身 75px 放 1 只验证防贴脸安全停驻
	var far_offsets: Array[Vector2] = [
		Vector2(720.0, -90.0),
		Vector2(-780.0, 140.0),
		Vector2(180.0, -840.0),
	]
	var far_enemies: Array[EnemyBase] = []
	for off: Vector2 in far_offsets:
		var e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		e.position = player.global_position + off
		e.set_target(player)
		enemies_root.add_child(e)
		e.max_hp = 1200.0
		e.current_hp = 1200.0
		far_enemies.append(e)

	var close_enemy: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	close_enemy.position = player.global_position + Vector2(75.0, 0.0)
	close_enemy.set_target(player)
	enemies_root.add_child(close_enemy)
	close_enemy.max_hp = 1200.0
	close_enemy.current_hp = 1200.0

	var entity: SkillComeHereEntity = wc.trigger_come_here_cast()
	if entity == null:
		await _dispose_node(arena)
		return "trigger_come_here_cast 返回 null"
	if entity.get_locked_count() < 4:
		await _dispose_node(arena)
		return "S11 锁定目标不足（locked=%d）" % entity.get_locked_count()

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	var captured_mid: bool = false
	var detonated_flag: bool = false
	for step_i: int in range(28):
		if entity.step_come_here(0.05):
			detonated_flag = true
		if step_i == 9 and not captured_mid and not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
			captured_mid = true
			await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute(capture_dir)
			var tex_s11: Texture2D = get_viewport().get_texture()
			if tex_s11 != null:
				var img_s11: Image = tex_s11.get_image()
				if img_s11 != null:
					img_s11.save_png(capture_dir.path_join("s11_come_here_vfx.png"))
		# 检查在拽怪过程中，所有被拽远怪不会被硬塞进玩家贴脸 hurtbox（距离保持 >= 100px）
		if not detonated_flag:
			for fe: EnemyBase in far_enemies:
				if fe.global_position.distance_to(player.global_position) < 98.0:
					await _dispose_node(arena)
					return "远距敌人被过度拽入玩家贴脸安全区（dist=%.1f）" % fe.global_position.distance_to(player.global_position)
		if detonated_flag:
			break

	if not detonated_flag or not entity.is_detonated():
		await _dispose_node(arena)
		return "S11 未在预期时间内触发震魂收割爆破"
	if entity.get_pulled_count() < 3:
		await _dispose_node(arena)
		return "S11 实际拖拽移动的远距敌人数量不足 3（pulled=%d）" % entity.get_pulled_count()
	for fe: EnemyBase in far_enemies:
		var end_dist: float = fe.global_position.distance_to(player.global_position)
		if end_dist > 260.0:
			await _dispose_node(arena)
			return "远距敌人未被快速拽到主角近身收割圈内（end_dist=%.1f）" % end_dist
		if fe.current_hp >= 1200.0:
			await _dispose_node(arena)
			return "被拽过来的敌人未受到终局震魂冲击波伤害"
	if float(rs.damage_by_source.get(&"S11_COME_HERE", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "RunState.damage_by_source 未记录 S11_COME_HERE 输出伤害"

	await _dispose_node(arena)
	return ""

func _test_s12_love_myself_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var hazards_root: Node = arena.get_node("HazardsContainer")

	if not lum.grant_relic_by_id(&"S12_LOVE_MYSELF") or wc.get_love_myself_level() != 1:
		await _dispose_node(arena)
		return "授予 S12_LOVE_MYSELF 失败（lv=%d）" % wc.get_love_myself_level()
	lum.grant_relic_by_id(&"S12_LOVE_MYSELF")
	lum.grant_relic_by_id(&"S12_LOVE_MYSELF")
	if wc.get_love_myself_level() != 3 or wc.get_love_myself_heart_count() < 6:
		await _dispose_node(arena)
		return "S12_LOVE_MYSELF 升阶失败（lv=%d hearts=%d）" % [wc.get_love_myself_level(), wc.get_love_myself_heart_count()]

	# 扣掉 10 HP 使治疗刚好既有回血又有溢出护盾，并放置 1 颗近身普通弹幕和 2 只敌人
	player.current_hp = maxf(player.max_hp - 10.0, 10.0)
	var hp_before: float = player.current_hp
	var nearby_bullet: HazardBase = HazardBase.new()
	nearby_bullet.position = player.global_position + Vector2(80.0, 0.0)
	nearby_bullet.configure(false, 10.0, &"test_bullet", Vector2(-120.0, 0.0), 10.0, 5.0)
	hazards_root.add_child(nearby_bullet)

	var targets: Array[EnemyBase] = []
	for off: Vector2 in [Vector2(210.0, -40.0), Vector2(-220.0, 55.0)]:
		var e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		e.position = player.global_position + off
		e.set_target(player)
		enemies_root.add_child(e)
		e.max_hp = 1200.0
		e.current_hp = 1200.0
		targets.append(e)

	var entity: SkillLoveMyselfEntity = wc.trigger_love_myself_cast()
	if entity == null:
		await _dispose_node(arena)
		return "trigger_love_myself_cast 返回 null"
	if player.current_hp <= hp_before or player.get_temp_shield_hp() <= 0.0:
		await _dispose_node(arena)
		return "S12 未触发回血或粉金护盾（hp=%.1f->%.1f shield=%.1f）" % [hp_before, player.current_hp, player.get_temp_shield_hp()]
	if entity.get_cleared_bullet_count() < 1:
		await _dispose_node(arena)
		return "S12 未清除身旁 145px 内的普通敌方弹幕"

	# 验证粉金护盾真实抵挡受击伤害不扣血
	var hp_after_heal: float = player.current_hp
	var shield_before_hit: float = player.get_temp_shield_hp()
	player.take_damage(8.0, &"test_shield_hit")
	if not is_equal_approx(player.current_hp, hp_after_heal) or player.get_temp_shield_hp() >= shield_before_hit:
		await _dispose_node(arena)
		return "S12 老己护盾未正确优先吸收伤害（hp=%.1f->%.1f shield=%.1f->%.1f）" % [hp_after_heal, player.current_hp, shield_before_hit, player.get_temp_shield_hp()]

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	var captured: bool = false
	for step_i: int in range(55):
		var done: bool = entity.step_love_myself(0.05)
		if step_i == 9 and not captured and not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
			captured = true
			await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute(capture_dir)
			var tex_s12: Texture2D = get_viewport().get_texture()
			if tex_s12 != null:
				var img_s12: Image = tex_s12.get_image()
				if img_s12 != null:
					img_s12.save_png(capture_dir.path_join("s12_love_myself_vfx.png"))
		if done:
			break

	if entity.get_total_hits() < 2 or float(rs.damage_by_source.get(&"S12_LOVE_MYSELF", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S12 追踪粉红爱心弹未命中敌人（hits=%d dmg=%.1f）" % [entity.get_total_hits(), float(rs.damage_by_source.get(&"S12_LOVE_MYSELF", 0.0))]

	await _dispose_node(arena)
	return ""

func _test_s13_time_stop_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var hazards_root: Node = arena.get_node("HazardsContainer")

	if not lum.grant_relic_by_id(&"S13_TIME_ALMOST_UP") or wc.get_time_stop_level() != 1:
		await _dispose_node(arena)
		return "授予 S13_TIME_ALMOST_UP 失败（lv=%d）" % wc.get_time_stop_level()
	lum.grant_relic_by_id(&"S13_TIME_ALMOST_UP")
	lum.grant_relic_by_id(&"S13_TIME_ALMOST_UP")
	if wc.get_time_stop_level() != 3 or wc.get_time_stop_duration() < 2.9:
		await _dispose_node(arena)
		return "S13_TIME_ALMOST_UP 升阶时长未增长（lv=%d dur=%.2f）" % [wc.get_time_stop_level(), wc.get_time_stop_duration()]

	var e1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e1.position = player.global_position + Vector2(240.0, -50.0)
	e1.set_target(player)
	enemies_root.add_child(e1)
	e1.max_hp = 1200.0
	e1.current_hp = 1200.0

	var e2: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e2.position = player.global_position + Vector2(-260.0, 70.0)
	e2.set_target(player)
	enemies_root.add_child(e2)
	e2.max_hp = 1200.0
	e2.current_hp = 1200.0

	var bullet: HazardBase = HazardBase.new()
	bullet.position = player.global_position + Vector2(180.0, 90.0)
	bullet.configure(false, 10.0, &"test_frozen_bullet", Vector2(-240.0, 0.0), 10.0, 6.0)
	hazards_root.add_child(bullet)

	var entity: SkillTimeStopEntity = wc.trigger_time_stop_cast()
	if entity == null:
		await _dispose_node(arena)
		return "trigger_time_stop_cast 返回 null"
	if not TimeManager.is_hostile_time_stopped():
		await _dispose_node(arena)
		return "S13 发动后 TimeManager 未进入敌方时停态"
	if TimeManager.get_entity_delta(e1, 0.05) != 0.0 or TimeManager.get_entity_delta(bullet, 0.05) != 0.0:
		await _dispose_node(arena)
		return "S13 时停期间敌人或敌方弹幕未被冻结（enemy_dt=%.4f bullet_dt=%.4f）" % [TimeManager.get_entity_delta(e1, 0.05), TimeManager.get_entity_delta(bullet, 0.05)]
	if TimeManager.get_entity_delta(player, 0.05) <= 0.0:
		await _dispose_node(arena)
		return "S13 时停错误冻结了主角自身！"

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	var captured: bool = false
	var resumed: bool = false
	for step_i: int in range(80):
		if entity.step_time_stop(0.05):
			resumed = true
		if step_i == 8 and not captured and not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
			captured = true
			await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute(capture_dir)
			var tex_s13: Texture2D = get_viewport().get_texture()
			if tex_s13 != null:
				var img_s13: Image = tex_s13.get_image()
				if img_s13 != null:
					img_s13.save_png(capture_dir.path_join("s13_time_almost_up_vfx.png"))
		if resumed:
			break

	if not resumed or not entity.is_shattered():
		await _dispose_node(arena)
		return "S13 未在预期时长后恢复流动并引爆时崩"
	if TimeManager.is_hostile_time_stopped():
		await _dispose_node(arena)
		return "S13 结束后 TimeManager 敌方时停未正确解除"
	if TimeManager.get_entity_delta(bullet, 0.05) <= 0.0:
		await _dispose_node(arena)
		return "S13 结束后敌方弹幕时间未恢复流动"
	# 等待时崩爆发命中触发的局部受击顿帧（0.04s）自然结束，确认敌人时间也已恢复流动
	TimeManager.step(0.08)
	if TimeManager.get_entity_delta(e1, 0.05) <= 0.0:
		await _dispose_node(arena)
		return "S13 结束后敌人时间未恢复流动"
	if entity.get_shatter_hit_count() < 2 or e1.current_hp >= 1200.0 or float(rs.damage_by_source.get(&"S13_TIME_ALMOST_UP", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S13 复流时崩未命中冻结敌人或未记入 DPS（hits=%d hp=%.1f dps=%.1f）" % [entity.get_shatter_hit_count(), e1.current_hp, float(rs.damage_by_source.get(&"S13_TIME_ALMOST_UP", 0.0))]

	await _dispose_node(arena)
	return ""

func _test_s14_run_away_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	if not lum.grant_relic_by_id(&"S14_RUN_AWAY_BRO") or wc.get_run_away_level() != 1:
		await _dispose_node(arena)
		return "授予 S14_RUN_AWAY_BRO 失败（lv=%d）" % wc.get_run_away_level()
	lum.grant_relic_by_id(&"S14_RUN_AWAY_BRO")
	lum.grant_relic_by_id(&"S14_RUN_AWAY_BRO")
	if wc.get_run_away_level() != 3 or wc.get_run_away_mine_count() < 9:
		await _dispose_node(arena)
		return "S14 升阶数值异常（lv=%d mines=%d）" % [wc.get_run_away_level(), wc.get_run_away_mine_count()]

	var base_spd: float = player.get_effective_move_speed()
	var e_close: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e_close.position = player.global_position + Vector2(-95.0, 12.0)
	e_close.set_target(player)
	enemies_root.add_child(e_close)
	e_close.max_hp = 1200.0
	e_close.current_hp = 1200.0

	var e_chase: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e_chase.position = player.global_position + Vector2(120.0, -18.0)
	e_chase.set_target(player)
	enemies_root.add_child(e_chase)
	e_chase.max_hp = 1200.0
	e_chase.current_hp = 1200.0

	var entity: SkillRunAwayBroEntity = wc.trigger_run_away_cast()
	if entity == null:
		await _dispose_node(arena)
		return "trigger_run_away_cast 返回 null"
	if player.get_effective_move_speed() <= base_spd * 1.35:
		await _dispose_node(arena)
		return "S14 狂飙移速加成未生效（%.1f -> %.1f）" % [base_spd, player.get_effective_move_speed()]

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	var captured: bool = false
	for step_i: int in range(32):
		player.global_position += Vector2(14.0, -2.5)
		entity.step_run_away(0.08)
		if step_i == 8 and not captured and not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
			captured = true
			await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute(capture_dir)
			var tex_s14: Texture2D = get_viewport().get_texture()
			if tex_s14 != null:
				var img_s14: Image = tex_s14.get_image()
				if img_s14 != null:
					img_s14.save_png(capture_dir.path_join("s14_run_away_bro_vfx.png"))

	if entity.get_mines_dropped() < 4 or entity.get_total_hits() < 2 or float(rs.damage_by_source.get(&"S14_RUN_AWAY_BRO", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S14 尾气风火雷投放或引爆异常（mines=%d hits=%d dps=%.1f）" % [entity.get_mines_dropped(), entity.get_total_hits(), float(rs.damage_by_source.get(&"S14_RUN_AWAY_BRO", 0.0))]

	await _dispose_node(arena)
	return ""

func _test_r19_grin_cat_vfx() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	lum.grant_relic_by_id(&"R19")
	lum.grant_relic_by_id(&"R19")
	if wc.get_grin_cat_stacks() != 2:
		await _dispose_node(arena)
		return "R19 咧嘴暴击猫层数未同步至 WeaponController（stacks=%d）" % wc.get_grin_cat_stacks()

	var e1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e1.position = player.global_position + Vector2(150.0, -10.0)
	e1.set_target(player)
	enemies_root.add_child(e1)
	e1.max_hp = 1200.0
	e1.current_hp = 1200.0

	var e2: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e2.position = player.global_position + Vector2(210.0, 20.0)
	e2.set_target(player)
	enemies_root.add_child(e2)
	e2.max_hp = 1200.0
	e2.current_hp = 1200.0

	var spawned_vfx: Array[RelicGrinCatVFX] = []
	wc.grin_cat_proc_spawned.connect(func(v: RelicGrinCatVFX) -> void: spawned_vfx.append(v))

	# 强制触发一次暴击命中 e1，应立即在战场上弹出 R19.png 咧嘴暴击猫并对周围 112px 敌人造成猫扑溅射
	var ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 30.0, 1.0, DamagePipeline.DEFAULT_CRIT_MULTIPLIER, true)
	DamagePipeline.process_damage(ctx, e1, 0.01, 1.0)
	if spawned_vfx.is_empty():
		await _dispose_node(arena)
		return "R19 暴击后未弹出 RelicGrinCatVFX 咧嘴猫梗图特效"
	var cat_vfx: RelicGrinCatVFX = spawned_vfx[0]
	var tex: Texture2D = cat_vfx.get_card_texture()
	if tex == null or tex.get_width() != 256 or tex.get_height() != 256:
		await _dispose_node(arena)
		return "R19 咧嘴暴击猫特效未加载 256x256 中央猫头透明抠图 vfx_r19_grin_cat.png"
	var cat_img: Image = tex.get_image()
	if cat_img == null or cat_img.get_pixel(2, 2).a > 0.1 or cat_img.get_pixel(128, 128).a < 0.9:
		await _dispose_node(arena)
		return "R19 咧嘴暴击猫抠图透明通道异常（四角应透明、中央猫脸应不透明）"
	if cat_vfx.get_display_size_px() < 160.0:
		await _dispose_node(arena)
		return "R19 咧嘴暴击猫特效显示尺寸偏小（size=%.1f）" % cat_vfx.get_display_size_px()
	var e2_hp_after: float = e2.current_hp if is_instance_valid(e2) else 0.0
	var r19_dps: float = float(rs.damage_by_source.get(&"R19_grin_cat", 0.0))

	cat_vfx.step_vfx(0.16)
	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_r19: Texture2D = get_viewport().get_texture()
		if tex_r19 != null:
			var img_r19: Image = tex_r19.get_image()
			if img_r19 != null:
				img_r19.save_png(capture_dir.path_join("r19_grin_cat_crit_vfx.png"))

	if e2_hp_after >= 1200.0 or r19_dps <= 0.0:
		await _dispose_node(arena)
		return "R19 暴击猫扑未对周围敌人造成溅射伤害或未记入 DPS（e2_hp=%.1f dps=%.1f）" % [e2_hp_after, r19_dps]

	await _dispose_node(arena)
	return ""

func _test_s15_nah_id_win_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController

	var split_legs: Array[SkillNahIdWinLowerBody] = []
	player.body_split_triggered.connect(func(node: Node2D) -> void:
		if node is SkillNahIdWinLowerBody:
			split_legs.append(node as SkillNahIdWinLowerBody)
	)

	var dmg_before: float = wc.bonus_damage_multiplier
	var crit_before: float = player.get_base_crit_chance()
	var stacks_1: int = lum.grant_relic_by_id(&"S15_NAH_ID_WIN")
	if stacks_1 != 1 or not player.is_upper_body_only:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 未成功激活上半身分离形态（stacks=%d, split=%s）" % [stacks_1, str(player.is_upper_body_only)]
	if absf(player.get_hurtbox_scale_factor() - PlayerController.NAH_ID_WIN_HURTBOX_SCALE) > 0.02:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 未缩小受击盒（scale=%.2f）" % player.get_hurtbox_scale_factor()
	if wc.bonus_damage_multiplier < dmg_before + 0.17 or player.get_base_crit_chance() < crit_before + 0.115:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 伤害或暴击增益未生效"
	if split_legs.is_empty():
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 未生成逃跑的下半身实体"

	var legs: SkillNahIdWinLowerBody = split_legs[0]
	var upper_tex: Texture2D = player.body_sprite.texture
	var lower_tex: Texture2D = legs.get_lower_texture()
	if upper_tex == null or lower_tex == null:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 上下半身裁切贴图缺失"
	# 推进过腰斩停顿并让下半身狂奔一段距离，验证真实跑离主角
	legs.step_runaway(0.32)
	legs.step_runaway(0.28)
	legs.step_runaway(0.25)
	if not legs.is_running_away() or legs.get_distance_traveled() < 120.0:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 下半身未跑走（running=%s, dist=%.1f）" % [str(legs.is_running_away()), legs.get_distance_traveled()]

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_s15: Texture2D = get_viewport().get_texture()
		if tex_s15 != null:
			var img_s15: Image = tex_s15.get_image()
			if img_s15 != null:
				img_s15.save_png(capture_dir.path_join("s15_nah_id_win_split.png"))

	# 严格验证「只能选择一次」：二次授予不得叠层或重复加伤害，且 20 次抽卡绝不再出现 S15_NAH_ID_WIN
	var dmg_after_first: float = wc.bonus_damage_multiplier
	var stacks_2: int = lum.grant_relic_by_id(&"S15_NAH_ID_WIN")
	if stacks_2 != 1 or absf(wc.bonus_damage_multiplier - dmg_after_first) > 0.001 or split_legs.size() != 1:
		await _dispose_node(arena)
		return "S15_NAH_ID_WIN 未限制为单次生效（stacks2=%d, legs=%d）" % [stacks_2, split_legs.size()]
	for seed_i: int in range(1, 21):
		lum.set_rng_seed(seed_i * 131)
		var choices: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
		for c: LevelUpManager.DraftCard in choices:
			if c.id == &"S15_NAH_ID_WIN":
				await _dispose_node(arena)
				return "已选过 S15_NAH_ID_WIN 后仍在升级 4 选 1 候选池中重复出现"

	await _dispose_node(arena)
	return ""

func _test_s16_winter_domain_skill() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	var stand_pos: Vector2 = Vector2(95.0, -25.0)
	player.global_position = stand_pos

	var spawned_domains: Array[SkillWinterDomainEntity] = []
	wc.winter_domain_spawned.connect(func(d: SkillWinterDomainEntity) -> void: spawned_domains.append(d))

	var lv1: int = lum.grant_relic_by_id(&"S16_WINTER_IS_COMING")
	if lv1 != 1 or spawned_domains.is_empty():
		await _dispose_node(arena)
		return "S16_WINTER_IS_COMING 选择后未立即在主角位置召唤雪王极寒领域"
	var dom: SkillWinterDomainEntity = spawned_domains[0]
	if dom.global_position.distance_to(stand_pos) > 1.0 or dom.get_radius_px() < 350.0:
		await _dispose_node(arena)
		return "S16 雪王召唤坐标或极寒范围异常（pos=%s, r=%.1f）" % [str(dom.global_position), dom.get_radius_px()]

	var sk_tex: Texture2D = dom.get_snow_king_texture()
	if sk_tex == null or sk_tex.get_width() != 256 or sk_tex.get_height() != 256:
		await _dispose_node(arena)
		return "S16 未加载 256x256 透明雪王抠图 vfx_s16_snow_king.png"
	var sk_img: Image = sk_tex.get_image()
	if sk_img == null or sk_img.get_pixel(2, 2).a > 0.1 or sk_img.get_pixel(140, 140).a < 0.9:
		await _dispose_node(arena)
		return "S16 雪王抠图透明通道异常"

	# 主角跑开到别处，雪王必须稳稳留在原召唤坐标
	player.global_position = Vector2(-260.0, 120.0)
	var e_in: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e_in.position = stand_pos + Vector2(180.0, 20.0)
	e_in.set_target(player)
	enemies_root.add_child(e_in)
	e_in.max_hp = 1200.0
	e_in.current_hp = 1200.0

	var e_out: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	e_out.position = stand_pos + Vector2(620.0, 0.0)
	e_out.set_target(player)
	enemies_root.add_child(e_out)
	e_out.max_hp = 1200.0
	e_out.current_hp = 1200.0

	var hits: int = dom.step_domain(0.50)
	var in_hp: float = e_in.current_hp if is_instance_valid(e_in) else 0.0
	var in_slowed: bool = e_in.is_frost_slowed() if is_instance_valid(e_in) else false
	var in_spd_mult: float = e_in.get_effective_speed_multiplier() if is_instance_valid(e_in) else 1.0
	var out_hp: float = e_out.current_hp if is_instance_valid(e_out) else 0.0
	var out_slowed: bool = e_out.is_frost_slowed() if is_instance_valid(e_out) else false
	var winter_dps: float = float(rs.damage_by_source.get(&"S16_WINTER_IS_COMING", 0.0))

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_s16: Texture2D = get_viewport().get_texture()
		if tex_s16 != null:
			var img_s16: Image = tex_s16.get_image()
			if img_s16 != null:
				img_s16.save_png(capture_dir.path_join("s16_winter_is_coming_domain.png"))

	if dom.global_position.distance_to(stand_pos) > 1.0:
		await _dispose_node(arena)
		return "主角跑开后雪王位置发生了偏移"
	if hits < 1 or in_hp >= 1200.0 or not in_slowed or in_spd_mult > 0.60 or winter_dps <= 0.0:
		await _dispose_node(arena)
		return "S16 范围内敌人未受伤或未减速（hits=%d, hp=%.1f, slowed=%s, spd=%.2f, dps=%.1f）" % [hits, in_hp, str(in_slowed), in_spd_mult, winter_dps]
	if out_hp < 1200.0 or out_slowed:
		await _dispose_node(arena)
		return "S16 范围外敌人不应被误伤或减速（out_hp=%.1f, out_slowed=%s）" % [out_hp, str(out_slowed)]

	await _dispose_node(arena)
	return ""

func _test_w04_dayun_truck_vfx() -> String:
	var tex: Texture2D = PlayerProjectile.get_truck_vfx_texture()
	if tex == null or tex.get_width() != 384 or tex.get_height() != 216:
		return "W04 大运卡车未加载 384x216 透明抠图 vfx_w04_dayun_truck.png"
	var img: Image = tex.get_image()
	if img == null or img.get_pixel(2, 2).a > 0.1 or img.get_pixel(192, 108).a < 0.9:
		return "W04 大运卡车抠图透明通道异常"

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var w04_data: WeaponData = ResourceLoader.load("res://data/weapons/res_wpn_w04_truck.tres") as WeaponData
	wc.upgrade_or_add_weapon(w04_data)

	var target_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	target_e.position = player.global_position + Vector2(180.0, 15.0)
	target_e.set_target(player)
	enemies_root.add_child(target_e)
	target_e.max_hp = 1200.0
	target_e.current_hp = 1200.0

	var trucks: Array[PlayerProjectile] = []
	wc.truck_spawned.connect(func(p: PlayerProjectile, _c: AttackContext) -> void: trucks.append(p))
	wc.fire_weapon_now(&"W04", 0.99, 0.99)
	if trucks.is_empty():
		await _dispose_node(arena)
		return "W04 未能召唤大运卡车投射物"
	var truck: PlayerProjectile = trucks[0]
	# 推进卡车驶入主角前方画面中央并碾压史莱姆
	for _i: int in range(18):
		truck.step_projectile(0.035)
	var e_hp_after: float = target_e.current_hp if is_instance_valid(target_e) else 0.0

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_w04: Texture2D = get_viewport().get_texture()
		if tex_w04 != null:
			var img_w04: Image = tex_w04.get_image()
			if img_w04 != null:
				img_w04.save_png(capture_dir.path_join("w04_dayun_truck_vfx.png"))

	if e_hp_after >= 1200.0:
		await _dispose_node(arena)
		return "W04 大运卡车未命中前方目标敌人（hp=%.1f）" % e_hp_after
	await _dispose_node(arena)
	return ""

func _test_cutout_vfx_and_stagger() -> String:
	# 1. 校验 W03 / S05 / S11 / S12 / S14 五组精选透明抠图均成功加载且具备有效透明边缘
	var tex_checks: Dictionary = {
		"W03_muyu": WeaponController.get_muyu_vfx_texture(),
		"S05_pie": MemePieDecoy.get_pie_vfx_texture(),
		"S11_come_here": SkillComeHereEntity.get_actor_vfx_texture(),
		"S12_love_myself": SkillLoveMyselfEntity.get_actor_vfx_texture(),
		"S14_runner": SkillRunAwayBroEntity.get_runner_vfx_texture(),
	}
	for k_var: Variant in tex_checks.keys():
		var k: String = String(k_var)
		var t: Texture2D = tex_checks[k_var] as Texture2D
		if t == null or t.get_width() != 256 or t.get_height() != 256:
			return "%s 透明抠图未正确加载（应为 256x256）" % k
		var img: Image = t.get_image()
		if img == null or img.get_pixel(2, 2).a > 0.12:
			return "%s 抠图左上角应为透明背景" % k

	# 2. 校验全局自动绝技错峰门控（多个绝技同帧就绪时单帧仅触发 1 个，避免同屏特效爆炸）
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var w03_data: WeaponData = ResourceLoader.load("res://data/weapons/res_wpn_w03_muyu.tres") as WeaponData
	wc.upgrade_or_add_weapon(w03_data)

	var dummy_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	dummy_e.position = player.global_position + Vector2(120.0, 0.0)
	dummy_e.set_target(player)
	enemies_root.add_child(dummy_e)
	dummy_e.max_hp = 2000.0
	dummy_e.current_hp = 2000.0

	lum.grant_relic_by_id(&"S05_SUPER_PIE")
	lum.grant_relic_by_id(&"S11_COME_HERE")
	lum.grant_relic_by_id(&"S12_LOVE_MYSELF")
	lum.grant_relic_by_id(&"S14_RUN_AWAY_BRO")

	var big_procs: Array[StringName] = []
	wc.super_pie_dropped.connect(func(_d: MemePieDecoy) -> void: big_procs.append(&"S05"))
	wc.come_here_spawned.connect(func(_e: SkillComeHereEntity) -> void: big_procs.append(&"S11"))
	wc.love_myself_spawned.connect(func(_e: SkillLoveMyselfEntity) -> void: big_procs.append(&"S12"))
	wc.run_away_spawned.connect(func(_e: SkillRunAwayBroEntity) -> void: big_procs.append(&"S14"))

	# 推进 0.6s（足以让 4 个绝技的首发延迟全部归零），但因为 1.25s 错峰门控，本步最多只能触发 1 个大型绝技
	wc.step_weapons(0.60)
	var after_step1: int = big_procs.size()
	# 再推进 1.35s 跨过错峰门控，应顺畅触发第 2 个绝技
	wc.step_weapons(1.35)
	var after_step2: int = big_procs.size()

	# 同时敲响 W03 卡皮巴拉木鱼 + 展示 S05 巨型芝麻大饼供 Vulkan 截图核验
	wc.fire_weapon_now(&"W03", 0.99, 0.99)
	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_pack: Texture2D = get_viewport().get_texture()
		if tex_pack != null:
			var img_pack: Image = tex_pack.get_image()
			if img_pack != null:
				img_pack.save_png(capture_dir.path_join("w03_s05_cutout_pack_vfx.png"))

	if after_step1 != 1 or after_step2 < 2:
		await _dispose_node(arena)
		return "大型绝技全局错峰门控异常（step1=%d 应为 1, step2=%d 应 >= 2, procs=%s）" % [after_step1, after_step2, str(big_procs)]
	if wc.get_super_pie_cooldown() < 11.0 or wc.get_come_here_cooldown() < 11.5 or wc.get_run_away_cooldown() < 13.0:
		await _dispose_node(arena)
		return "绝技冷却加长未生效（S05=%.1f, S11=%.1f, S14=%.1f）" % [wc.get_super_pie_cooldown(), wc.get_come_here_cooldown(), wc.get_run_away_cooldown()]

	await _dispose_node(arena)
	return ""

func _test_r23_r26_combat_stats() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController

	var hp0: float = player.max_hp
	var kh0: float = lum.kill_heal_per_enemy
	var pr0: float = player.get_pickup_radius_px()
	if not lum.grant_relic_by_id(&"R23"):
		await _dispose_node(arena)
		return "grant_relic_by_id(R23) 失败"
	if player.max_hp < hp0 + 19.5 or lum.kill_heal_per_enemy < kh0 + 0.75 or player.get_pickup_radius_px() < pr0 + 14.5:
		var err_r23: String = "R23 属性未生效（hp=%.1f->%.1f, kill_heal=%.1f->%.1f, pickup=%.1f->%.1f）" % [hp0, player.max_hp, kh0, lum.kill_heal_per_enemy, pr0, player.get_pickup_radius_px()]
		await _dispose_node(arena)
		return err_r23

	var dmg0: float = wc.bonus_damage_multiplier
	var dash_cd0: float = player.get_effective_dash_cooldown()
	var gold0: float = lum.gold_gain_multiplier
	if not lum.grant_relic_by_id(&"R24"):
		await _dispose_node(arena)
		return "grant_relic_by_id(R24) 失败"
	if wc.bonus_damage_multiplier < dmg0 + 0.095 or player.get_effective_dash_cooldown() >= dash_cd0 - 0.01 or lum.gold_gain_multiplier < gold0 + 0.175:
		var err_r24: String = "R24 属性未生效（dmg=%.2f->%.2f, dash_cd=%.2f->%.2f, gold=%.2f->%.2f）" % [dmg0, wc.bonus_damage_multiplier, dash_cd0, player.get_effective_dash_cooldown(), gold0, lum.gold_gain_multiplier]
		await _dispose_node(arena)
		return err_r24

	var spd0: float = player.get_effective_move_speed()
	var cd0: float = wc.bonus_cooldown_multiplier
	var pr1: float = player.get_pickup_radius_px()
	if not lum.grant_relic_by_id(&"R25"):
		await _dispose_node(arena)
		return "grant_relic_by_id(R25) 失败"
	if player.get_effective_move_speed() < spd0 + 21.0 or wc.bonus_cooldown_multiplier >= cd0 - 0.01 or player.get_pickup_radius_px() < pr1 + 34.0:
		var err_r25: String = "R25 属性未生效（spd=%.1f->%.1f, cd_mult=%.3f->%.3f, pickup=%.1f->%.1f）" % [spd0, player.get_effective_move_speed(), cd0, wc.bonus_cooldown_multiplier, pr1, player.get_pickup_radius_px()]
		await _dispose_node(arena)
		return err_r25

	var crit0: float = player.get_base_crit_chance()
	var xp0: float = lum.xp_gain_multiplier
	var gold1: float = lum.gold_gain_multiplier
	var psize0: float = wc.bonus_projectile_size_multiplier
	if not lum.grant_relic_by_id(&"R26"):
		await _dispose_node(arena)
		return "grant_relic_by_id(R26) 失败"
	if player.get_base_crit_chance() < crit0 + 0.065 or lum.xp_gain_multiplier < xp0 + 0.115 or lum.gold_gain_multiplier < gold1 + 0.145 or wc.bonus_projectile_size_multiplier < psize0 + 0.075:
		var err_r26: String = "R26 属性未生效（crit=%.2f->%.2f, xp=%.2f->%.2f, gold=%.2f->%.2f, size=%.2f->%.2f）" % [crit0, player.get_base_crit_chance(), xp0, lum.xp_gain_multiplier, gold1, lum.gold_gain_multiplier, psize0, wc.bonus_projectile_size_multiplier]
		await _dispose_node(arena)
		return err_r26

	for rid: StringName in _NEW_RELIC_IDS:
		if not SaveManager.is_relic_discovered(rid):
			await _dispose_node(arena)
			return "授予遗物 %s 后未自动登记至 SaveManager 图鉴" % String(rid)

	await _dispose_node(arena)
	return ""

func _test_ui_render_and_capture() -> String:
	# 标记全部武器与新遗物已发现，便于检验 CodexScreen 与 4 选 1 票据卡高亮展示
	for cid: StringName in _EXPECTED_19_CARD_IDS:
		var s: String = String(cid)
		if s.begins_with("W"):
			SaveManager.record_discovered_weapon(cid, false)
		else:
			SaveManager.record_discovered_relic(cid, false)

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	codex.show_codex(CodexScreen.TabKind.WEAPONS)
	await get_tree().process_frame
	await get_tree().process_frame
	if codex.get_displayed_entry_count() < 5:
		await _dispose_node(codex)
		return "CodexScreen 武器页签条目不足 5"
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_w: Texture2D = get_viewport().get_texture()
		if tex_w != null:
			var img_w: Image = tex_w.get_image()
			if img_w != null:
				img_w.save_png(capture_dir.path_join("codex_weapons_web_art.png"))
	await _dispose_node(codex)

	var screen: LevelUpScreen = _LEVEL_UP_SCENE.instantiate() as LevelUpScreen
	add_child(screen)
	var cards: Array[LevelUpManager.DraftCard] = []
	var paths: Array[String] = [
		"res://data/relics/res_relic_r23_capybara.tres",
		"res://data/relics/res_relic_r24_malou.tres",
		"res://data/relics/res_relic_r25_mambo.tres",
		"res://data/relics/res_relic_r26_opossum.tres",
	]
	for p: String in paths:
		var rd: RelicData = ResourceLoader.load(p) as RelicData
		var c: LevelUpManager.DraftCard = LevelUpManager.DraftCard.new()
		c.id = rd.id
		c.kind = LevelUpManager.CardKind.RELIC
		c.rarity = rd.rarity
		c.display_name = rd.display_name
		c.badge_text = "×0"
		c.category_label = "遗物"
		c.description_bbcode = rd.description_bbcode
		c.evolution_preview = rd.evolution_preview
		c.icon = PlaceholderArt.resolve_item_icon(rd.id, rd.rarity, rd.icon)
		c.card_art = PlaceholderArt.resolve_card_art(rd.id, rd.rarity, rd.card_art, rd.icon)
		c.relic_data = rd
		cards.append(c)
	screen.show_draft(5, cards, 0)
	for _i: int in range(24):
		await get_tree().process_frame
	if not screen.is_open():
		await _dispose_node(screen)
		return "LevelUpScreen 打开失败"
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		var tex_l: Texture2D = get_viewport().get_texture()
		if tex_l != null:
			var img_l: Image = tex_l.get_image()
			if img_l != null:
				img_l.save_png(capture_dir.path_join("levelup_r23_r26_memes.png"))
	await _dispose_node(screen)

	# 额外校验分步式可拖动 3 卡聚光轮播选人 / 选图界面（含亮度对比、第 4 卡拖动浮现与实机 Vulkan 截图）
	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	SaveManager.add_gold(500)
	SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUAN, 80)
	SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUFUFU, 100)
	SaveManager.try_unlock_stage(RunConfig.STAGE_KEY_NAILONG, 220)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	loadout.show_loadout()
	for _k: int in range(6):
		await get_tree().process_frame

	if loadout.get_active_step() != LoadoutSelectScreen.SelectStep.CHARACTER:
		await _dispose_node(loadout)
		return "show_loadout 默认应进入独立的「选择角色」界面"
	if loadout.get_visible_character_card_count() != 3:
		await _dispose_node(loadout)
		return "选择角色界面静止时应严格只显示 3 张卡片，实际 %d" % loadout.get_visible_character_card_count()
	var c0_b: float = loadout.get_character_card_brightness(0)
	var c1_b: float = loadout.get_character_card_brightness(1)
	var c2_b: float = loadout.get_character_card_brightness(2)
	if c0_b < 0.98 or c1_b > 0.55 or c2_b > 0.01:
		await _dispose_node(loadout)
		return "角色卡亮度层级或隐藏规则异常（center=%.2f side=%.2f hidden=%.2f）" % [c0_b, c1_b, c2_b]

	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		var tex_c1: Texture2D = get_viewport().get_texture()
		if tex_c1 != null:
			var img_c1: Image = tex_c1.get_image()
			if img_c1 != null:
				img_c1.save_png(capture_dir.path_join("step1_char_carousel_lin.png"))

	# 模拟水平向左拖动 1 格：原本隐藏的第 3 索引卡（赛博禅师）浮现入镜，卷王阿强进入中央高亮态
	loadout.drag_carousel_by(-LoadoutSelectScreen.CHAR_CARD_SPACING)
	loadout.finish_carousel_drag(0.0, true)
	await get_tree().process_frame
	if loadout.get_visible_character_card_count() != 3 or loadout.get_character_card_brightness(1) < 0.98 or loadout.get_character_card_brightness(2) <= 0.15 or loadout.get_character_card_brightness(3) > 0.01:
		await _dispose_node(loadout)
		return "向左拖动后第 4 张隐藏角色未正确浮现或亮度切换异常（b1=%.2f b2=%.2f b3=%.2f vis=%d）" % [
			loadout.get_character_card_brightness(1),
			loadout.get_character_card_brightness(2),
			loadout.get_character_card_brightness(3),
			loadout.get_visible_character_card_count(),
		]

	# 聚焦橘福福并截图
	loadout.focus_character(RunConfig.CharacterId.JU_FUFU, true)
	for _kf: int in range(12):
		await get_tree().process_frame
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		var tex_cf: Texture2D = get_viewport().get_texture()
		if tex_cf != null:
			var img_cf: Image = tex_cf.get_image()
			if img_cf != null:
				img_cf.save_png(capture_dir.path_join("step1_char_carousel_fufu.png"))

	# 切换至独立的「选择地图」界面，验证 3 卡轮播拖动与奶龙雨林亮度聚焦
	loadout.show_step(LoadoutSelectScreen.SelectStep.STAGE)
	await get_tree().process_frame
	if loadout.get_active_step() != LoadoutSelectScreen.SelectStep.STAGE:
		await _dispose_node(loadout)
		return "未能切换至独立的「选择地图」界面"
	loadout.drag_carousel_by(LoadoutSelectScreen.STAGE_CARD_SPACING)
	loadout.finish_carousel_drag(0.0, true)
	for _ks: int in range(16):
		await get_tree().process_frame
	if loadout.get_visible_stage_card_count() != 3 or loadout.get_preview_stage() != RunConfig.StageId.STAGE3_NAILONG_ARENA:
		await _dispose_node(loadout)
		return "选择地图向右拖动未切换至奶龙雨林广场（stage=%d vis=%d）" % [int(loadout.get_preview_stage()), loadout.get_visible_stage_card_count()]
	if loadout.get_stage_card_brightness(2) < 0.98 or loadout.get_stage_card_brightness(0) > 0.55:
		await _dispose_node(loadout)
		return "地图卡选中高亮与未选中压暗对比异常（sel=%.2f side=%.2f）" % [loadout.get_stage_card_brightness(2), loadout.get_stage_card_brightness(0)]

	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		var tex_s3: Texture2D = get_viewport().get_texture()
		if tex_s3 != null:
			var img_s3: Image = tex_s3.get_image()
			if img_s3 != null:
				img_s3.save_png(capture_dir.path_join("step2_stage_carousel_rainforest.png"))
	await _dispose_node(loadout)
	return ""

func _test_s17_daipai_skill() -> String:
	var card_tex: Texture2D = PlaceholderArt.resolve_card_art(&"S17_DAIPAI", 2, null, null)
	if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
		return "S17_DAIPAI 技能选卡图未正确加载 512x268 卡面"
	var vfx_tex: Texture2D = SkillDaipaiEntity.get_daipai_vfx_texture()
	if vfx_tex == null or vfx_tex.get_width() != 320 or vfx_tex.get_height() != 320:
		return "S17_DAIPAI 未正确加载 320x320 透明人物抠图 vfx_s17_daipai.png"
	var vfx_img: Image = vfx_tex.get_image()
	if vfx_img == null or vfx_img.get_pixel(2, 2).a > 0.10 or vfx_img.get_pixel(210, 170).a < 0.85:
		return "vfx_s17_daipai.png 透明背景或主体人物通道校验失败"

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 升到 Lv.3 验证主踩踏 + 二段余震
	for _lv: int in range(3):
		if not lum.grant_relic_by_id(&"S17_DAIPAI"):
			await _dispose_node(arena)
			return "授予 S17_DAIPAI 失败"
	if wc.get_daipai_level() != 3:
		await _dispose_node(arena)
		return "WeaponController 未同步 S17_DAIPAI Lv.3"

	var target_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	target_e.position = player.global_position + Vector2(180.0, 0.0)
	target_e.set_target(player)
	enemies_root.add_child(target_e)
	target_e.max_hp = 1600.0
	target_e.current_hp = 1600.0

	var entity: SkillDaipaiEntity = wc.trigger_daipai_cast(target_e.global_position)
	if entity == null:
		await _dispose_node(arena)
		return "未能释放 S17_DAIPAI 带派巨脚踩踏实体"

	entity.step_daipai(0.30)
	var hp_after_stomp1: float = target_e.current_hp
	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_cap: Texture2D = get_viewport().get_texture()
		if tex_cap != null:
			var img_cap: Image = tex_cap.get_image()
			if img_cap != null:
				img_cap.save_png(capture_dir.path_join("s17_daipai_stomp_vfx.png"))

	entity.step_daipai(0.30)
	var hp_after_stomp2: float = target_e.current_hp
	var slowed: bool = target_e.is_frost_slowed()
	var stomped: bool = entity.has_stomped()
	var aftershock: bool = entity.has_aftershock_triggered()
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var dps_s17: float = float(rs.damage_by_source.get(&"S17_DAIPAI", 0.0)) if rs != null else 0.0

	await _dispose_node(arena)
	if not stomped or not aftershock:
		return "S17 Lv.3 未完整触发主踩踏与二段余震（stomp=%s aftershock=%s）" % [str(stomped), str(aftershock)]
	if hp_after_stomp1 >= 1600.0 or hp_after_stomp2 >= hp_after_stomp1 or not slowed or dps_s17 <= 0.0:
		return "S17 踩踏/余震伤害或减速未生效（hp1=%.1f hp2=%.1f slowed=%s dps=%.1f）" % [hp_after_stomp1, hp_after_stomp2, str(slowed), dps_s17]
	return ""

func _test_s18_no_such_person_skill() -> String:
	var card_tex: Texture2D = PlaceholderArt.resolve_card_art(&"S18_NO_SUCH_PERSON", 3, null, null)
	if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
		return "S18_NO_SUCH_PERSON 技能选卡图未正确加载 512x268 卡面"
	var vfx_tex: Texture2D = SkillNoSuchPersonEntity.get_no_such_person_vfx_texture()
	if vfx_tex == null or vfx_tex.get_width() != 256 or vfx_tex.get_height() != 256:
		return "S18_NO_SUCH_PERSON 未正确加载 256x256 透明抠图 vfx_s18_no_such_person.png"
	var vfx_img: Image = vfx_tex.get_image()
	if vfx_img == null or vfx_img.get_pixel(2, 2).a > 0.10 or vfx_img.get_pixel(128, 128).a < 0.85:
		return "vfx_s18_no_such_person.png 透明背景或主体人物通道校验失败"

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 升到 Lv.2（4 目标，44% 血线档案注销秒杀，1.15s 主角隐匿无敌）
	for _lv: int in range(2):
		if not lum.grant_relic_by_id(&"S18_NO_SUCH_PERSON"):
			await _dispose_node(arena)
			return "授予 S18_NO_SUCH_PERSON 失败"
	if wc.get_no_such_person_level() != 2:
		await _dispose_node(arena)
		return "WeaponController 未同步 S18_NO_SUCH_PERSON Lv.2"

	var low_e1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	low_e1.position = player.global_position + Vector2(150.0, -40.0)
	enemies_root.add_child(low_e1)
	low_e1.max_hp = 500.0
	low_e1.current_hp = 100.0  # 20% <= 24% -> 应直接秒杀注销

	var low_e2: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	low_e2.position = player.global_position + Vector2(160.0, 45.0)
	enemies_root.add_child(low_e2)
	low_e2.max_hp = 500.0
	low_e2.current_hp = 115.0  # 23% <= 24% -> 应直接秒杀注销

	var high_e: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	high_e.position = player.global_position + Vector2(-160.0, 10.0)
	enemies_root.add_child(high_e)
	high_e.max_hp = 1500.0
	high_e.current_hp = 1500.0  # 100% > 44% -> 承受高额抹除重创与易伤减速

	var entity: SkillNoSuchPersonEntity = wc.trigger_no_such_person_cast()
	if entity == null:
		await _dispose_node(arena)
		return "未能释放 S18_NO_SUCH_PERSON 查无此人技能实体"

	var vanish_on: bool = player.is_vanish_phased() and player.is_invulnerable()
	var hp_before_hit: float = player.current_hp
	var hit_while_vanished: bool = player.take_damage(45.0, &"test_probe")
	var hp_after_hit: float = player.current_hp

	# 推进 0.45s 跨过 0.42s 档案盖章时刻
	entity.step_erasure(0.45)

	var capture_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR").strip_edges()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var tex_cap: Texture2D = get_viewport().get_texture()
		if tex_cap != null:
			var img_cap: Image = tex_cap.get_image()
			if img_cap != null:
				img_cap.save_png(capture_dir.path_join("s18_no_such_person_vfx.png"))

	var erased: int = entity.get_erased_count()
	var damaged: int = entity.get_damaged_count()
	var low1_dead: bool = (not is_instance_valid(low_e1)) or low_e1.is_dead
	var low2_dead: bool = (not is_instance_valid(low_e2)) or low_e2.is_dead
	var high_hp_after: float = high_e.current_hp if is_instance_valid(high_e) else 0.0
	var high_slowed: bool = is_instance_valid(high_e) and high_e.is_frost_slowed()
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var dps_s18: float = float(rs.damage_by_source.get(&"S18_NO_SUCH_PERSON", 0.0)) if rs != null else 0.0

	await _dispose_node(arena)
	if not vanish_on or hit_while_vanished or not is_equal_approx(hp_before_hit, hp_after_hit):
		return "S18 主角隐匿无敌相位未生效（vanish=%s hit=%s hp=%.1f->%.1f）" % [str(vanish_on), str(hit_while_vanished), hp_before_hit, hp_after_hit]
	if not low1_dead or not low2_dead or erased < 2:
		return "S18 未对低于斩杀线普通怪执行档案注销秒杀（d1=%s d2=%s erased=%d）" % [str(low1_dead), str(low2_dead), erased]
	if damaged < 3 or high_hp_after >= 1500.0 or not high_slowed or dps_s18 <= 0.0:
		return "S18 未对满血目标造成抹除重创与减速（damaged=%d high_hp=%.1f slowed=%s dps=%.1f）" % [damaged, high_hp_after, str(high_slowed), dps_s18]
	return ""

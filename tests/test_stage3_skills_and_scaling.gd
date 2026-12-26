extends Node
## 阶段三高规格升级自动化验收套件（6 组用例）：
## 1. MainMenu & LoadoutSelectScreen 商业级视觉重构、动态背景 Shader 加载与角色切换校验；
## 2. WaveDirector 敌人随时间动态难度成长曲线（0% vs 50% vs 100% 血量/伤害严格递增 + HUD 威胁标签）；
## 3. 《他出了一个名刀司命》(S03_DEATH_DEFY) 绝境锁血、1 秒绝对无敌与角色身上素材1渐隐特效；
## 4. 《一切献给虎破王》(S04_HUPOWANG) 升级选卡 + 素材3抠图贴图透明通道质量校验；
## 5. 投掷抠图《素材3》抛物线飞行落地 AoE 群伤、击退与 RunState.damage_by_source 战报记录；
## 6. 图鉴 CodexScreen 收录验证（含名刀司命与一切献给虎破王）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _TMP_SAVE_PATH: String = "user://test_stage3_skills_scaling.json"
const _LOG_MODULE: String = "TestStage3SkillsScaling"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段三 UI 重构 / 动态难度 / 名刀司命 / 虎破王验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("UI_Redesign_Shader_And_Character_Switch", _test_ui_redesign_and_shader)
	_run_case("Enemy_Dynamic_Scaling_Curve_And_Threat_HUD", _test_enemy_scaling_curve)
	_run_case("Skill_S03_DeathDefy_LockHP_Invuln_And_FadeOverlay", _test_s03_death_defy)
	_run_case("Skill_S04_Hupowang_Card_And_Cutout_Alpha", _test_s04_card_and_cutout)
	_run_case("Skill_S04_Hupowang_Throw_AoE_And_DPS_Report", _test_s04_throw_aoe_and_dps)
	_run_case("Codex_Includes_New_Meme_Skills", _test_codex_includes_new_skills)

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

func _test_ui_redesign_and_shader() -> String:
	SaveManager.add_gold(300)
	SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUAN, 80)

	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(mm)
	var mm_mat: ShaderMaterial = mm.get_bg_shader_material()
	var switched: RunConfig.CharacterId = mm.cycle_preview_character(1)
	var mm_name_after: String = mm.char_name_label.text
	mm.free()

	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout()
	var ls_mat: ShaderMaterial = ls.get_bg_shader_material()
	var char_cnt: int = ls.get_character_card_count()
	var stage_cnt: int = ls.get_stage_card_count()
	ls.focus_character(RunConfig.CharacterId.CYBER_MONK)
	var hoshino_preview: String = ls.focus_name_label.text
	ls.hide_loadout()
	ls.free()

	if mm_mat == null or mm_mat.shader == null:
		return "MainMenu 动态背景 ShaderMaterial 未加载"
	if ls_mat == null or ls_mat.shader == null:
		return "LoadoutSelectScreen 动态背景 ShaderMaterial 未加载"
	if switched != RunConfig.CharacterId.JUAN_AQIANG or mm_name_after != "波奇":
		return "MainMenu 角色切换异常 (id=%d, name=%s)" % [int(switched), mm_name_after]
	if char_cnt < 3 or stage_cnt < 2 or hoshino_preview != "星野":
		return "LoadoutSelectScreen 卡槽或预览异常 (%d/%d/%s)" % [char_cnt, stage_cnt, hoshino_preview]
	return ""

func _test_enemy_scaling_curve() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	wd.configure_stage_duration(180.0)

	# 0% 进度
	rs.elapsed_sec = 0.0
	var e0: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
	var m0: float = wd.get_enemy_threat_multiplier()
	hud.refresh_status()
	var threat_txt_0: String = hud.get_threat_label_text()

	# 50% 进度
	rs.elapsed_sec = 90.0
	var e50: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
	var m50: float = wd.get_enemy_threat_multiplier()

	# 100% 进度
	rs.elapsed_sec = 180.0
	var e100: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
	var m100: float = wd.get_enemy_threat_multiplier()
	hud.refresh_status()
	var threat_txt_100: String = hud.get_threat_label_text()

	var hp0: float = e0.max_hp if e0 != null else 0.0
	var hp50: float = e50.max_hp if e50 != null else 0.0
	var hp100: float = e100.max_hp if e100 != null else 0.0
	var dmg0: float = e0.contact_damage if e0 != null else 0.0
	var dmg50: float = e50.contact_damage if e50 != null else 0.0
	var dmg100: float = e100.contact_damage if e100 != null else 0.0
	var spd0: float = e0.move_speed if e0 != null else 0.0
	var spd100: float = e100.move_speed if e100 != null else 0.0
	arena.free()

	if not (hp0 < hp50 and hp50 < hp100 and (hp100 - hp50) > (hp50 - hp0)):
		return "敌人随进度血量未严格加速递增 (0%%=%.1f, 50%%=%.1f, 100%%=%.1f)" % [hp0, hp50, hp100]
	if not (dmg0 < dmg50 and dmg50 < dmg100):
		return "敌人随进度接触伤害未严格递增 (0%%=%.1f, 50%%=%.1f, 100%%=%.1f)" % [dmg0, dmg50, dmg100]
	if not (spd0 < spd100 and m0 < m50 and m50 < m100 and absf(m100 - 7.00) < 0.02):
		return "敌人移速或威胁倍率曲线异常 (m=%.2f/%.2f/%.2f)" % [m0, m50, m100]
	if not threat_txt_0.contains("威胁 Lv.") or not threat_txt_100.contains("x7.00"):
		return "CombatHUD 顶部威胁等级标签渲染异常 (t0=%s, t100=%s)" % [threat_txt_0, threat_txt_100]
	return ""

func _test_s03_death_defy() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager

	# 通过 LevelUpManager 赋予 Lv.1 -> Lv.3 校验冷却曲线 55s / 44s / 34s
	var lv1: int = lum.grant_relic_by_id(&"S03_DEATH_DEFY")
	var cd1: float = player.get_death_defy_cooldown_duration()
	var lv2: int = lum.grant_relic_by_id(&"S03_DEATH_DEFY")
	var cd2: float = player.get_death_defy_cooldown_duration()
	var lv3: int = lum.grant_relic_by_id(&"S03_DEATH_DEFY")
	var cd3: float = player.get_death_defy_cooldown_duration()

	# 触发致命伤害：血量应锁定 >= 1.0，不死亡，生成素材1淡出 Sprite2D，进入 1.0 秒绝对无敌
	var triggered_flag: Array[bool] = [false]
	player.death_defy_triggered.connect(func(_cd: float) -> void: triggered_flag[0] = true)
	player.current_hp = 20.0
	player.take_damage(999.0, &"lethal_test")

	var alive_after_lethal: bool = not player.is_dead
	var hp_after_lethal: float = player.current_hp
	var invuln_active: bool = player.is_death_defy_invulnerable()
	var overlay_spr: Sprite2D = player.get_death_defy_overlay_sprite()
	var overlay_present: bool = overlay_spr != null and overlay_spr.texture != null
	var alpha_start: float = overlay_spr.modulate.a if overlay_spr != null else 0.0

	# 推进 0.45 秒：特效仍在淡出，期间再吃一次致命伤害仍被免疫且 hp >= 1.0
	player.step_simulation(0.45, Vector2.ZERO, false, false, Vector2.ZERO)
	var alpha_mid: float = overlay_spr.modulate.a if is_instance_valid(overlay_spr) else 0.0
	var second_hit_applied: bool = player.take_damage(9999.0, &"second_lethal")
	var hp_during_invuln: float = player.current_hp
	var alive_during_invuln: bool = not player.is_dead

	# 推进至总计 1.10 秒：无敌结束且素材1覆盖特效已自动销毁
	player.step_simulation(0.65, Vector2.ZERO, false, false, Vector2.ZERO)
	var invuln_ended: bool = not player.is_death_defy_invulnerable()
	var overlay_cleared: bool = player.get_death_defy_overlay_sprite() == null
	arena.free()

	if lv1 != 1 or lv2 != 2 or lv3 != 3 or not is_equal_approx(cd1, 55.0) or not is_equal_approx(cd2, 44.0) or not is_equal_approx(cd3, 34.0):
		return "名刀司命升级与冷却表异常 (lv=%d/%d/%d, cd=%.1f/%.1f/%.1f)" % [lv1, lv2, lv3, cd1, cd2, cd3]
	if not triggered_flag[0] or not alive_after_lethal or hp_after_lethal < 1.0 or not invuln_active:
		return "致命伤未能触发绝境锁血 1 秒无敌 (triggered=%s, alive=%s, hp=%.1f, invuln=%s)" % [str(triggered_flag[0]), str(alive_after_lethal), hp_after_lethal, str(invuln_active)]
	if not overlay_present or alpha_start < 0.95 or not (alpha_mid < alpha_start and alpha_mid > 0.1):
		return "角色身上素材1淡出特效状态异常 (present=%s, a0=%.2f, aMid=%.2f)" % [str(overlay_present), alpha_start, alpha_mid]
	if second_hit_applied or not alive_during_invuln or hp_during_invuln < 1.0:
		return "1 秒无敌期间未拦截再次致命伤 (applied=%s, alive=%s, hp=%.1f)" % [str(second_hit_applied), str(alive_during_invuln), hp_during_invuln]
	if not invuln_ended or not overlay_cleared:
		return "1 秒结束后无敌或淡出特效未自动回收 (ended=%s, cleared=%s)" % [str(invuln_ended), str(overlay_cleared)]
	return ""

func _test_s04_card_and_cutout() -> String:
	# 1. 验证素材3抠图产物 vfx_meme_throw_actor.png 存在且具备有效透明通道
	var actor_tex: Texture2D = MemeThrowProjectile.get_actor_texture()
	if actor_tex == null:
		return "未能加载 vfx_meme_throw_actor.png 抠图贴图"
	var img: Image = actor_tex.get_image()
	if img == null or img.get_width() != 256 or img.get_height() != 256:
		return "抠图贴图尺寸应为 256x256"
	var total_px: int = img.get_width() * img.get_height()
	var transparent_px: int = 0
	var opaque_px: int = 0
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var a: float = img.get_pixel(x, y).a
			if a < 0.1:
				transparent_px += 1
			elif a > 0.8:
				opaque_px += 1
	var trans_ratio: float = float(transparent_px) / float(total_px)
	var opaque_ratio: float = float(opaque_px) / float(total_px)

	# 2. 验证 S04_HUPOWANG 与 S03_DEATH_DEFY 卡面资源均能正常解析加载
	var s03_art: Texture2D = PlaceholderArt.find_drop_in_card_texture(&"S03_DEATH_DEFY")
	var s04_art: Texture2D = PlaceholderArt.find_drop_in_card_texture(&"S04_HUPOWANG")

	if trans_ratio < 0.08 or trans_ratio > 0.90 or opaque_ratio < 0.08:
		return "素材3抠图透明像素占比异常 (transparent=%.1f%%, opaque=%.1f%%)" % [trans_ratio * 100.0, opaque_ratio * 100.0]
	if s03_art == null or s04_art == null:
		return "S03_death_defy.png 或 S04_hupowang.png 卡面未能通过投放目录加载"
	return ""

func _test_s04_throw_aoe_and_dps() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen

	var lv1: int = lum.grant_relic_by_id(&"S04_HUPOWANG")
	var cd1: float = wc.get_hupowang_cooldown()
	var r1: float = wc.get_hupowang_radius()
	var d1: float = wc.get_hupowang_damage()
	for _i: int in range(4):
		lum.grant_relic_by_id(&"S04_HUPOWANG")
	var lv5: int = wc.get_hupowang_level()
	var cd5: float = wc.get_hupowang_cooldown()
	var r5: float = wc.get_hupowang_radius()
	var d5: float = wc.get_hupowang_damage()
	var dmg_mult5: float = maxf(wc.bonus_damage_multiplier, 0.1)

	# 在指定落点附近放置 3 只高血量敌人（范围内）与 1 只远端敌人（范围外）
	var impact_pt: Vector2 = Vector2(220.0, 0.0)
	var in_targets: Array[EnemyBase] = []
	for off: Vector2 in [Vector2(0.0, 0.0), Vector2(65.0, 20.0), Vector2(-70.0, -35.0)]:
		var e: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
		e.position = impact_pt + off
		e.max_hp = 800.0
		e.current_hp = 800.0
		in_targets.append(e)
	var far_enemy: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
	far_enemy.position = impact_pt + Vector2(650.0, 0.0)
	far_enemy.max_hp = 800.0
	far_enemy.current_hp = 800.0

	var hit_counter: Array[int] = [0]
	var proj: MemeThrowProjectile = wc.trigger_hupowang_throw(impact_pt)
	if proj == null:
		arena.free()
		return "未能抛投 MemeThrowProjectile"
	proj.detonated.connect(func(_p: Vector2, cnt: int, _dmg: float) -> void: hit_counter[0] = cnt)

	# 分步推进抛物线飞行至落地引爆
	var detonated_ok: bool = false
	for _step: int in range(8):
		if proj.step_flight(0.10):
			detonated_ok = true
			break

	var all_in_damaged: bool = true
	for e: EnemyBase in in_targets:
		if e.current_hp >= 800.0:
			all_in_damaged = false
	var far_untouched: bool = is_equal_approx(far_enemy.current_hp, 800.0)
	var recorded_dmg: float = float(rs.damage_by_source.get(&"S04_HUPOWANG", 0.0))

	# 检验结算战报能正确渲染 S04_HUPOWANG 伤害条目
	result_screen.show_result(true, rs, 3, 0, "TEST", false, 50.0)
	var dps_rows: int = result_screen.get_displayed_dps_row_count()
	result_screen.hide_result()
	arena.free()

	if lv1 != 1 or lv5 != 5 or not is_equal_approx(cd1, 5.00) or not is_equal_approx(cd5, 3.00) or not is_equal_approx(d1, 32.0) or not is_equal_approx(d5, 92.0 * dmg_mult5) or not is_equal_approx(r1, 130.0) or not is_equal_approx(r5, 186.0):
		return "虎破王 Lv.1->Lv.5 成长数值异常 (cd=%.2f->%.2f, r=%.0f->%.0f, d=%.0f->%.0f)" % [cd1, cd5, r1, r5, d1, d5]
	if not detonated_ok or hit_counter[0] < 3 or not all_in_damaged or not far_untouched:
		return "虎破王落地 AoE 判定异常 (det=%s, hits=%d, in_dmg=%s, far_ok=%s)" % [str(detonated_ok), hit_counter[0], str(all_in_damaged), str(far_untouched)]
	if recorded_dmg <= 0.0 or dps_rows < 1:
		return "虎破王伤害未正确记入 RunState.damage_by_source 或战报 (dmg=%.1f, rows=%d)" % [recorded_dmg, dps_rows]
	return ""

func _test_codex_includes_new_skills() -> String:
	SaveManager.record_discovered_relic(&"S03_DEATH_DEFY", true)
	SaveManager.record_discovered_relic(&"S04_HUPOWANG", true)
	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(mm)
	mm.codex_screen.show_codex(CodexScreen.TabKind.RELICS)
	var relic_cnt: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.hide_codex()
	mm.free()
	if relic_cnt < 17:
		return "图鉴遗物/秘技页签应包含新增的名刀司命与虎破王 (expected>=17, actual=%d)" % relic_cnt
	if not SaveManager.is_relic_discovered(&"S03_DEATH_DEFY") or not SaveManager.is_relic_discovered(&"S04_HUPOWANG"):
		return "SaveManager 未正确记录 S03_DEATH_DEFY / S04_HUPOWANG 图鉴发现状态"
	return ""

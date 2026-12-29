extends Node
## 阶段十三自动化验收：全量高清立绘与怪物/Boss 资产规范、双形态切换、4 主角四态立绘与 UI/VFX 升级回归。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _BOSS_AI_SCENE: PackedScene = preload("res://scenes/enemies/enemy_boss_ai_core.tscn")
const _BOSS_NIAN_SCENE: PackedScene = preload("res://scenes/enemies/enemy_boss_nian.tscn")
const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

const MAX_SPRITE_BYTES: int = 350 * 1024
const MAX_JUFUFU_CARD_BYTES: int = 280 * 1024
const MAX_ANY_CARD_BYTES: int = 1024 * 1024

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestStage13", "=== Stage 13 Visual Overhaul Tests Start ===")
	_run_case("Four_Heroes_16_Poses_Size_Alpha_And_Bytes", _test_four_heroes_16_poses)
	_run_case("Nine_Enemies_And_Three_Bosses_DualForm_Assets", _test_enemies_and_bosses_assets)
	_run_case("Card_Normalization_And_Zero_Oversized_Assets", _test_card_normalization_and_provenance)
	_run_case("Boss_AI_Core_And_Nian_DualForm_Switching", _test_boss_dual_form_switching)
	_run_case("All_Four_Heroes_Poses_Loadout_Cutin_And_VFX", _test_four_heroes_ui_and_vfx)

	TimeManager.reset()
	VFXManager.reset()
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	Log.info("TestStage13", "=== Stage 13 Visual Overhaul Summary: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info("TestStage13", "[PASS] %s (%.2f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error("TestStage13", "[FAIL] %s -> %s" % [label, err])

func _validate_png_asset(res_path: String, expect_w: int, expect_h: int, max_bytes: int, require_transparency: bool) -> String:
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_p):
		return "缺失美术资产文件: %s" % res_path
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
	if f == null:
		return "无法读取文件: %s" % res_path
	var byte_len: int = f.get_length()
	f.close()
	if byte_len <= 1024:
		return "文件体积异常过小 (%d B): %s" % [byte_len, res_path]
	if byte_len > max_bytes:
		return "文件超体积上限 (%d B > %d B): %s" % [byte_len, max_bytes, res_path]

	var img: Image = Image.load_from_file(abs_p)
	if img == null or img.is_empty():
		return "Image 解码失败: %s" % res_path
	if img.get_width() != expect_w or img.get_height() != expect_h:
		return "尺寸不符 (%dx%d != %dx%d): %s" % [img.get_width(), img.get_height(), expect_w, expect_h, res_path]

	if require_transparency:
		var corner_a: float = img.get_pixel(1, 1).a + img.get_pixel(expect_w - 2, 1).a + img.get_pixel(1, expect_h - 2).a + img.get_pixel(expect_w - 2, expect_h - 2).a
		if corner_a > 0.25:
			return "四角未去背透明 (corner_alpha_sum=%.2f): %s" % [corner_a, res_path]
		var opaque_samples: int = 0
		var step: int = maxi(expect_w / 32, 4)
		var y: int = 0
		while y < expect_h:
			var x: int = 0
			while x < expect_w:
				if img.get_pixel(x, y).a > 0.45:
					opaque_samples += 1
				x += step
			y += step
		if opaque_samples < 35:
			return "有效不透明像素过少 (%d): %s" % [opaque_samples, res_path]
	return ""

func _test_four_heroes_16_poses() -> String:
	var hero_prefixes: Array[String] = [
		"res://assets/art/spr_char_lin_jiaban",
		"res://assets/art/spr_char_juan_aqiang",
		"res://assets/art/spr_char_cyber_monk",
		"res://assets/art/spr_char_ju_fufu",
	]
	var suffixes: Array[String] = ["", "_run", "_dash", "_ult"]
	for pref: String in hero_prefixes:
		for suf: String in suffixes:
			var err: String = _validate_png_asset("%s%s.png" % [pref, suf], 512, 512, MAX_SPRITE_BYTES, true)
			if not err.is_empty():
				return err

	for cid: int in [
		RunConfig.CharacterId.LIN_JIABAN,
		RunConfig.CharacterId.JUAN_AQIANG,
		RunConfig.CharacterId.CYBER_MONK,
		RunConfig.CharacterId.JU_FUFU,
	]:
		var t_idle: Texture2D = PlaceholderArt.get_character_sprite(cid, 0)
		var t_run: Texture2D = PlaceholderArt.get_character_sprite(cid, 2)
		var t_ult: Texture2D = PlaceholderArt.get_character_ult_texture(cid)
		var t_port: Texture2D = PlaceholderArt.get_character_portrait(cid)
		if t_idle == null or t_idle.get_width() != 512:
			return "角色 %d 主立绘未正确加载 512×512 PNG" % cid
		if t_run != t_idle:
			return "角色 %d 跑动应共用单张主立绘（不再切换跑动立绘）" % cid
		if t_ult == null or t_ult.get_width() != 512:
			return "角色 %d 大招立绘未正确加载 512×512 PNG" % cid
		if t_port == null or t_port.get_width() != 128:
			return "角色 %d 头像裁剪尺寸异常" % cid
	if String(RunConfig.get_character_config(RunConfig.CharacterId.LIN_JIABAN).get("name", "")) != "蝴蝶忍":
		return "默认角色名称应为 蝴蝶忍"
	if String(RunConfig.get_character_config(RunConfig.CharacterId.JUAN_AQIANG).get("name", "")) != "波奇":
		return "第二名角色名称应为 波奇"
	if String(RunConfig.get_character_config(RunConfig.CharacterId.CYBER_MONK).get("name", "")) != "星野":
		return "第三名角色名称应为 星野"
	return ""

func _test_enemies_and_bosses_assets() -> String:
	var mobs_256: Array[String] = [
		"res://assets/art/spr_enemy_slime.png",
		"res://assets/art/spr_enemy_keyboard_warrior.png",
		"res://assets/art/spr_enemy_popup_bomber.png",
		"res://assets/art/spr_enemy_danmaku_turret.png",
		"res://assets/art/spr_enemy_laser_drone.png",
		"res://assets/art/spr_enemy_ppt_spinner.png",
		"res://assets/art/spr_enemy_vortex_leech.png",
	]
	for p: String in mobs_256:
		var err: String = _validate_png_asset(p, 256, 256, MAX_SPRITE_BYTES, true)
		if not err.is_empty():
			return err

	for ep: String in [
		"res://assets/art/spr_enemy_elite_kpi.png",
		"res://assets/art/spr_enemy_elite_penguin.png",
	]:
		var err_e: String = _validate_png_asset(ep, 320, 320, MAX_SPRITE_BYTES, true)
		if not err_e.is_empty():
			return err_e

	for bp: String in [
		"res://assets/art/spr_boss_nailong_idle.png",
		"res://assets/art/spr_boss_nailong_attack.png",
		"res://assets/art/spr_enemy_boss_ai_core.png",
		"res://assets/art/spr_enemy_boss_ai_core_attack.png",
		"res://assets/art/spr_enemy_boss_nian.png",
		"res://assets/art/spr_enemy_boss_nian_attack.png",
	]:
		var err_b: String = _validate_png_asset(bp, 512, 512, MAX_SPRITE_BYTES, true)
		if not err_b.is_empty():
			return err_b

	# 确认运行时接口返回的均为升级后的高清贴图而非 128/160/220 几何占位符
	if PlaceholderArt.get_slime_texture().get_width() != 256:
		return "get_slime_texture 未加载 256×256 PNG"
	if PlaceholderArt.get_keyboard_warrior_texture().get_width() != 256:
		return "get_keyboard_warrior_texture 未加载 256×256 PNG"
	if PlaceholderArtEnemiesExt.get_elite_kpi_texture().get_width() != 320:
		return "get_elite_kpi_texture 未加载 320×320 PNG"
	if PlaceholderArtEnemiesExt.get_elite_penguin_texture().get_width() != 320:
		return "get_elite_penguin_texture 未加载 320×320 PNG"
	if PlaceholderArtEnemiesExt.get_boss_ai_core_texture().get_width() != 512:
		return "get_boss_ai_core_texture 未加载 512×512 PNG"
	if PlaceholderArtEnemiesExt.get_boss_ai_core_attack_texture().get_width() != 512:
		return "get_boss_ai_core_attack_texture 未加载 512×512 PNG"
	if PlaceholderArtEnemiesExt.get_boss_nian_attack_texture().get_width() != 512:
		return "get_boss_nian_attack_texture 未加载 512×512 PNG"
	return ""

func _test_card_normalization_and_provenance() -> String:
	var err_jff: String = _validate_png_asset("res://assets/art/cards/jufufu.png", 512, 512, MAX_JUFUFU_CARD_BYTES, false)
	if not err_jff.is_empty():
		return err_jff
	var err_s03: String = _validate_png_asset("res://assets/art/cards/S03_death_defy.png", 512, 268, MAX_SPRITE_BYTES, false)
	if not err_s03.is_empty():
		return err_s03
	var err_s04: String = _validate_png_asset("res://assets/art/cards/S04_hupowang.png", 512, 268, MAX_SPRITE_BYTES, false)
	if not err_s04.is_empty():
		return err_s04

	# 扫描 assets/art/ 与 assets/art/cards/，严禁存在任何 > 1 MB 未压缩大文件
	for dir_res: String in ["res://assets/art", "res://assets/art/cards"]:
		var abs_d: String = ProjectSettings.globalize_path(dir_res)
		for fname: String in DirAccess.get_files_at(abs_d):
			if fname.ends_with(".import") or fname.ends_with(".md") or fname.ends_with(".gitkeep"):
				continue
			var fp: String = abs_d.path_join(fname)
			var fa: FileAccess = FileAccess.open(fp, FileAccess.READ)
			if fa != null:
				var sz: int = fa.get_length()
				fa.close()
				if sz > MAX_ANY_CARD_BYTES:
					return "存在超过 1 MB 的未压缩美术资产 (%d B): %s/%s" % [sz, dir_res, fname]

	var doc_path: String = ProjectSettings.globalize_path("res://assets/art/ASSET_SOURCES.md")
	if not FileAccess.file_exists(doc_path):
		return "缺少资产来源说明文档 assets/art/ASSET_SOURCES.md"
	var doc_txt: String = FileAccess.get_file_as_string(doc_path)
	if doc_txt.length() < 200:
		return "ASSET_SOURCES.md 内容过短"
	return ""

func _test_boss_dual_form_switching() -> String:
	var host: Node2D = Node2D.new()
	add_child(host)
	var hazards: Node2D = Node2D.new()
	host.add_child(hazards)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2(260.0, 0.0)
	host.add_child(player)

	# 1. 第二关 Boss（月半猫 A2/A4）名称与双形态切换校验
	if not EnemyBossAICore.BOSS_DISPLAY_NAME.contains("月半猫"):
		host.free()
		return "第二关 Boss 名称应包含 月半猫，实际: %s" % EnemyBossAICore.BOSS_DISPLAY_NAME
	if not String(RunConfig.get_stage_config(RunConfig.StageId.STAGE2_SERVER_ROOM).get("boss_name", "")).contains("月半猫"):
		host.free()
		return "RunConfig 第二关 boss_name 应包含 月半猫"
	var ai_boss: EnemyBossAICore = _BOSS_AI_SCENE.instantiate() as EnemyBossAICore
	ai_boss.position = Vector2.ZERO
	ai_boss.set_target(player)
	ai_boss.set_hazards_container(hazards)
	host.add_child(ai_boss)
	if ai_boss.is_attack_sprite_active():
		host.free()
		return "月半猫初始应为常态 A2 立绘"
	var ai_switched: bool = false
	for _i: int in range(45):
		ai_boss.step_ai(0.05)
		if ai_boss.is_attack_sprite_active():
			ai_switched = true
			break
	if not ai_switched:
		host.free()
		return "月半猫进入蓄力/施技状态时未切换至怒目攻击态 A4 立绘"

	# 2. 第三关 Boss（圆头耄耋 C2/A2）名称与双形态切换校验
	if not EnemyBossNian.BOSS_DISPLAY_NAME.contains("耄耋"):
		host.free()
		return "第三关 Boss 名称应包含 耄耋，实际: %s" % EnemyBossNian.BOSS_DISPLAY_NAME
	if not String(RunConfig.get_stage_config(RunConfig.StageId.STAGE3_NEW_YEAR_CITY).get("boss_name", "")).contains("耄耋"):
		host.free()
		return "RunConfig 第三关 boss_name 应包含 耄耋"
	var nian_boss: EnemyBossNian = _BOSS_NIAN_SCENE.instantiate() as EnemyBossNian
	nian_boss.position = Vector2(-240.0, 0.0)
	nian_boss.set_target(player)
	nian_boss.set_hazards_container(hazards)
	host.add_child(nian_boss)
	if nian_boss.is_attack_sprite_active():
		host.free()
		return "圆头耄耋初始应为常态 C2 立绘"
	var nian_switched: bool = false
	for _j: int in range(45):
		nian_boss.step_ai(0.05)
		if nian_boss.is_attack_sprite_active():
			nian_switched = true
			break
	host.free()
	if not nian_switched:
		return "圆头耄耋进入蓄力/施技状态时未切换至尖牙哈气攻击态 A2 立绘"
	return ""

func _test_four_heroes_ui_and_vfx() -> String:
	# 1. 选人界面展示蝴蝶忍单立绘（不暴露多余姿态切换按钮）
	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	loadout.show_loadout(LoadoutSelectScreen.SelectStep.CHARACTER)
	var shinobu_shown: Texture2D = loadout.focus_sprite_rect.texture if loadout.focus_sprite_rect != null else null
	var shinobu_name: String = loadout.focus_name_label.text if loadout.focus_name_label != null else ""
	loadout.hide_loadout()
	loadout.free()
	if shinobu_shown != PlaceholderArt.get_character_sprite(RunConfig.CharacterId.LIN_JIABAN, 0) or shinobu_name != "蝴蝶忍":
		return "选人界面未正确展示蝴蝶忍单立绘与名称 (name=%s)" % shinobu_name

	# 2. 进局蝴蝶忍全程使用单张立绘 + 局内呼吸缩放动态起伏 + 预热全量贴图 + 升级光柱 VFX 与 4 角色大招特效正常无报错
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var prewarm_ok: bool = PlaceholderArt.is_common_textures_prewarmed()
	var hero_tex: Texture2D = PlaceholderArt.get_character_sprite(RunConfig.CharacterId.LIN_JIABAN, 0)

	# 校验待机与跑动呼吸大小起伏且始终保持同一张立绘
	var min_scale_y: float = 9.0
	var max_scale_y: float = 0.0
	var single_sprite_ok: bool = player.body_sprite.texture == hero_tex
	for _i: int in range(36):
		player.step_simulation(0.05, Vector2.ZERO)
		var mult: Vector2 = player.get_breath_scale_multiplier()
		min_scale_y = minf(min_scale_y, mult.y)
		max_scale_y = maxf(max_scale_y, mult.y)
		if player.body_sprite.texture != hero_tex:
			single_sprite_ok = false
	player.step_simulation(0.08, Vector2.RIGHT)
	if player.body_sprite.texture != hero_tex:
		single_sprite_ok = false
	var dashed: bool = player.try_start_dash(Vector2.RIGHT)
	if player.body_sprite.texture != hero_tex:
		single_sprite_ok = false

	var pillar: Node = VFXManager.spawn_level_up_pillar(player.global_position)
	var pillar_ok: bool = pillar != null and is_instance_valid(pillar)
	VFXManager.spawn_ultimate_slash_storm(player.global_position, 420.0)
	VFXManager.spawn_ultimate_lightning_storm(player.global_position, [Vector2(120.0, 0.0), Vector2(-120.0, 40.0)], 420.0)
	VFXManager.spawn_ultimate_lotus_domain(player.global_position, 420.0)
	VFXManager.spawn_ultimate_tiger_flurry(player.global_position, 420.0)
	VFXManager.reset()
	arena.free()

	if not prewarm_ok:
		return "PlaceholderArt.prewarm_common_textures() 未在进场完成预热"
	if not dashed or not single_sprite_ok:
		return "局内待机/跑动/冲刺必须保持单张立绘 (dashed=%s, single=%s)" % [str(dashed), str(single_sprite_ok)]
	if max_scale_y <= 1.05 or min_scale_y >= 0.95:
		return "局内立绘呼吸大小缩放幅度异常 (min=%.3f, max=%.3f)" % [min_scale_y, max_scale_y]
	if not pillar_ok:
		return "VFXManager.spawn_level_up_pillar() 未返回有效对象池节点"
	return ""

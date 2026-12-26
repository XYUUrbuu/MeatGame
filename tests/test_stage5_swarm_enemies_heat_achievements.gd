extends Node
## Stage 5 自动化验收测试：怪潮密度与怪潮包 + 3 种新怪 + 加班热度词缀 + 梗王成就系统 + 橘福福角色 + 暴走奶龙双形态 Boss。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _ACH_SCENE: PackedScene = preload("res://scenes/ui/achievement_screen.tscn")
const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const _PPT_SCENE: PackedScene = preload("res://scenes/enemies/enemy_ppt_spinner.tscn")
const _LASER_SCENE: PackedScene = preload("res://scenes/enemies/enemy_laser_drone.tscn")
const _VORTEX_SCENE: PackedScene = preload("res://scenes/enemies/enemy_vortex_leech.tscn")
const _SLIME_DATA: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _TEST_SAVE_PATH: String = "user://test_stage5_save.json"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestStage5", "=== 开始运行 Stage 5（怪潮重做 + 3 新怪 + Heat + 成就 + 橘福福 + 奶龙 Boss）自动化验证 ===")
	_run_case("Swarm_Density_Opening_Pack_And_Relocate", _test_swarm_density_and_relocate)
	_run_case("Three_New_Enemies_Art_Behavior_And_Codex", _test_three_new_enemies_and_codex)
	_run_case("Heat_Affixes_Director_Result_And_UI", _test_heat_affixes)
	_run_case("Meme_Achievements_Persistence_Toast_And_Wall", _test_achievements_and_wall)
	_run_case("Ju_Fufu_Character_Sprites_And_Loadout", _test_ju_fufu_character)
	_run_case("Boss_Nailong_Cutout_DualForm_And_Stage3_Victory", _test_boss_nailong_dual_form)

	Log.info("TestStage5", "=== Stage 5 验收汇总: %d 通过, %d 失败 ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(name: String, fn: Callable) -> void:
	_reset_globals()
	var err: String = String(fn.call())
	_reset_globals()
	if err.is_empty():
		_passed += 1
		Log.info("TestStage5", "[PASS] %s" % name)
	else:
		_failed += 1
		Log.error("TestStage5", "[FAIL] %s -> %s" % [name, err])

func _reset_globals() -> void:
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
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

func _test_swarm_density_and_relocate() -> String:
	if WaveDirector.DEFAULT_MAX_LIVE_ENEMIES != 150:
		return "DEFAULT_MAX_LIVE_ENEMIES 应为 150，实际 %d" % WaveDirector.DEFAULT_MAX_LIVE_ENEMIES
	if not is_equal_approx(WaveDirector.INITIAL_GRACE_SEC, 0.4):
		return "INITIAL_GRACE_SEC 应为 0.4，实际 %.2f" % WaveDirector.INITIAL_GRACE_SEC

	var host: Node2D = Node2D.new()
	add_child(host)
	var enemies: Node2D = Node2D.new()
	var hazards: Node2D = Node2D.new()
	host.add_child(enemies)
	host.add_child(hazards)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	host.add_child(player)
	var rs: RunState = RunState.new()
	var wd: WaveDirector = WaveDirector.new()
	host.add_child(wd)
	wd.setup(player, rs, enemies, hazards)
	wd.configure_stage_duration(180.0)
	wd.set_rng_seed(55501)

	var swarm_events: Array[int] = [0, 0]
	wd.swarm_wave_triggered.connect(func(_title: String, count: int) -> void:
		swarm_events[0] += 1
		swarm_events[1] += count
	)

	# 1. 开局 1 秒内立即刷出迎面怪群（8~10 只）
	rs.elapsed_sec = 0.55
	var burst_count: int = wd.step_director(0.25)
	if burst_count < 8:
		host.free()
		return "开局 1 秒内应立即刷出至少 8 只基础怪，实际 %d" % burst_count

	# 2. 进入 45s 后完整刷怪密度段，持续推进 18 秒，触发至少 1 次周期性怪潮包（3m 局间隔 16s）且总量显著高于旧版
	rs.elapsed_sec = 46.0
	for _i: int in range(36):
		rs.elapsed_sec += 0.5
		wd.step_director(0.5)
	var total_spawned: int = wd.get_total_spawned_count()

	# 3. 远距脱战怪物重定位测试
	var far_enemy: EnemyBase = wd.spawn_enemy_data(_SLIME_DATA, Vector2(1350.0, 0.0))
	player.global_position = Vector2.ZERO
	player.move_velocity = Vector2(260.0, 0.0)
	var relocated: int = wd.relocate_distant_enemies()
	var dist_after: float = far_enemy.global_position.distance_to(player.global_position) if far_enemy != null else 9999.0
	host.free()

	if swarm_events[0] < 1 or swarm_events[1] < 10:
		return "推进 18 秒后应触发至少 1 次怪潮包且刷怪 >=10 (events=%d, pack_cnt=%d)" % [swarm_events[0], swarm_events[1]]
	if total_spawned < 35:
		return "高密重做后 18 秒累计刷怪应 >= 35，实际 %d" % total_spawned
	if relocated < 1 or dist_after > 800.0:
		return "远距脱战怪重定位失败 (relocated=%d, dist_after=%.1f)" % [relocated, dist_after]
	return ""

func _test_three_new_enemies_and_codex() -> String:
	var textures: Array[Texture2D] = [
		PlaceholderArtEnemiesExt.get_ppt_spinner_texture(),
		PlaceholderArtEnemiesExt.get_laser_drone_texture(),
		PlaceholderArtEnemiesExt.get_vortex_leech_texture(),
	]
	for idx: int in range(textures.size()):
		var tex: Texture2D = textures[idx]
		if tex == null or tex.get_width() < 128 or tex.get_height() < 128:
			return "第 %d 张新怪贴图尺寸应 >= 128×128" % idx
		var img: Image = tex.get_image()
		if img != null and img.is_compressed():
			img = img.duplicate() as Image
			img.decompress()
		var opaque_px: int = _count_opaque_pixels(img)
		if opaque_px < 1000:
			return "第 %d 张新怪贴图几乎全透明 (opaque=%d)" % [idx, opaque_px]

	var host: Node2D = Node2D.new()
	add_child(host)
	var hazards: Node2D = Node2D.new()
	host.add_child(hazards)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	host.add_child(player)

	# 1. PPT 画饼师：投掷回旋镖且支持折返
	var ppt: EnemyPptSpinner = _PPT_SCENE.instantiate() as EnemyPptSpinner
	ppt.position = Vector2(300.0, 0.0)
	ppt.set_target(player)
	ppt.set_hazards_container(hazards)
	host.add_child(ppt)
	for _i: int in range(30):
		ppt.step_ai(0.05)
	var thrown: int = ppt.get_boomerangs_thrown()
	var boom_returned: bool = false
	for h: Node in hazards.get_children():
		if h is PptBoomerangHazard:
			var bh: PptBoomerangHazard = h as PptBoomerangHazard
			for _j: int in range(35):
				if is_instance_valid(bh):
					bh.step_motion(0.05)
					if bh.is_returning():
						boom_returned = true
						break

	# 2. 需求激光扫描仪：进入预警并发射穿透激光
	var drone: EnemyLaserDrone = _LASER_SCENE.instantiate() as EnemyLaserDrone
	drone.position = Vector2(340.0, 0.0)
	drone.set_target(player)
	host.add_child(drone)
	var saw_telegraph: bool = false
	for _i: int in range(35):
		drone.step_ai(0.05)
		if drone.get_state() == EnemyLaserDrone.BehaviorState.TELEGRAPH:
			saw_telegraph = true
	var laser_fires: int = drone.get_fire_count()

	# 3. 内卷漩涡怪：展开引力漩涡并引爆脉冲
	var vortex: EnemyVortexLeech = _VORTEX_SCENE.instantiate() as EnemyVortexLeech
	vortex.position = Vector2(180.0, 0.0)
	vortex.set_target(player)
	host.add_child(vortex)
	for _i: int in range(55):
		vortex.step_ai(0.05)
	var v_starts: int = vortex.get_vortex_started_count()
	var v_pulses: int = vortex.get_pulse_detonated_count()
	host.free()

	# 4. 图鉴已收录 3 种新怪 + 奶龙 Boss（共 11 项）
	var mm: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(mm)
	mm.codex_screen.show_codex(CodexScreen.TabKind.ENEMIES)
	var enemy_codex_cnt: int = mm.codex_screen.get_displayed_entry_count()
	mm.codex_screen.hide_codex()
	mm.free()

	if thrown < 1 or not boom_returned:
		return "PPT 画饼师回旋镖发射或折返失败 (thrown=%d, returned=%s)" % [thrown, str(boom_returned)]
	if not saw_telegraph or laser_fires < 1:
		return "需求激光扫描仪预警或射击失败 (telegraph=%s, fires=%d)" % [str(saw_telegraph), laser_fires]
	if v_starts < 1 or v_pulses < 1:
		return "内卷漩涡怪蓄力或脉冲引爆失败 (starts=%d, pulses=%d)" % [v_starts, v_pulses]
	if enemy_codex_cnt < 11:
		return "CodexScreen 怪物图鉴应包含全部 11 种敌人与 Boss，实际 %d" % enemy_codex_cnt
	return ""

func _test_heat_affixes() -> String:
	RunConfig.clear_heat_affixes()
	RunConfig.toggle_heat_affix("swarm_overload")
	RunConfig.toggle_heat_affix("double_supervisor")
	var lv: int = RunConfig.get_heat_level()
	var gmult: float = RunConfig.get_heat_gold_multiplier()

	var host: Node2D = Node2D.new()
	add_child(host)
	var enemies: Node2D = Node2D.new()
	var hazards: Node2D = Node2D.new()
	host.add_child(enemies)
	host.add_child(hazards)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	host.add_child(player)
	var rs: RunState = RunState.new()
	var wd: WaveDirector = WaveDirector.new()
	host.add_child(wd)
	wd.setup(player, rs, enemies, hazards)
	wd.configure_stage_duration(180.0)
	var eff_cap: int = wd.get_effective_max_live_enemies()

	var elites_spawned: Array[int] = [0]
	wd.elite_spawned.connect(func(_e: EnemyBase, _t: float) -> void: elites_spawned[0] += 1)
	rs.elapsed_sec = 60.0
	wd.step_director(0.25)
	host.free()

	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout()
	var chip_cnt: int = ls.get_heat_chip_count()
	var badge_txt: String = ls.get_heat_badge_text()
	ls.hide_loadout()
	ls.free()
	RunConfig.clear_heat_affixes()

	if lv != 2 or not is_equal_approx(gmult, 1.5):
		return "勾选 2 条词缀后热度与金币倍率错误 (lv=%d, mult=%.2f)" % [lv, gmult]
	if eff_cap != WaveDirector.DEFAULT_MAX_LIVE_ENEMIES + 35:
		return "满员返工应使同屏上限 +35 (actual=%d)" % eff_cap
	if elites_spawned[0] != 2:
		return "双倍监工应在精英节点生成 2 只精英，实际 %d" % elites_spawned[0]
	if chip_cnt != 5 or not badge_txt.contains("HEAT Lv.2"):
		return "LoadoutSelectScreen Heat 芯片栏渲染异常 (chips=%d, badge=%s)" % [chip_cnt, badge_txt]
	return ""

func _test_achievements_and_wall() -> String:
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TEST_SAVE_PATH, false)
	SaveManager.reset_save(true)

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD

	var first: Dictionary = SaveManager.unlock_achievement("kill_150_run")
	var gold_after_first: int = SaveManager.total_gold
	var toast_shown: bool = hud.is_achievement_toast_visible()
	var dup: Dictionary = SaveManager.unlock_achievement("kill_150_run")
	var gold_after_dup: int = SaveManager.total_gold
	arena.free()

	# 重载存档验证持久化
	SaveManager.load_save()
	var persisted_unlock: bool = SaveManager.is_achievement_unlocked("kill_150_run")
	var persisted_gold: int = SaveManager.total_gold

	# 成就墙 UI 验证
	var wall: AchievementScreen = _ACH_SCENE.instantiate() as AchievementScreen
	add_child(wall)
	wall.show_achievements()
	var card_cnt: int = wall.get_displayed_card_count()
	wall.hide_achievements()
	wall.free()

	_cleanup_temp_save(orig_path)

	if first.is_empty() or gold_after_first != 30:
		return "首次解锁成就应发放 +30 金币 (actual=%d)" % gold_after_first
	if not dup.is_empty() or gold_after_dup != 30:
		return "重复解锁成就不得重复发奖 (gold=%d)" % gold_after_dup
	if not toast_shown:
		return "解锁成就后 CombatHUD 应立即展示右上角 Toast"
	if not persisted_unlock or persisted_gold != 30:
		return "成就解锁与金币持久化重载失败 (unlocked=%s, gold=%d)" % [str(persisted_unlock), persisted_gold]
	if card_cnt != SaveManager.ACHIEVEMENT_CATALOG.size():
		return "AchievementScreen 应渲染全部 %d 张成就卡，实际 %d" % [SaveManager.ACHIEVEMENT_CATALOG.size(), card_cnt]
	return ""

func _test_ju_fufu_character() -> String:
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TEST_SAVE_PATH, false)
	SaveManager.reset_save(true)

	for facing: int in range(3):
		var spr: Texture2D = PlaceholderArt.get_character_sprite(int(RunConfig.CharacterId.JU_FUFU), facing)
		if spr == null or spr.get_width() < 128 or spr.get_height() < 128 or _count_opaque_pixels(spr.get_image()) < 1500:
			_cleanup_temp_save(orig_path)
			return "橘福福第 %d 朝向 Q 版贴图无效" % facing
	var portrait: Texture2D = PlaceholderArt.get_character_portrait(int(RunConfig.CharacterId.JU_FUFU))
	if portrait == null or portrait.get_width() != 128 or portrait.get_height() != 128:
		_cleanup_temp_save(orig_path)
		return "橘福福头像贴图无效"

	SaveManager.add_gold(200)
	var unlocked_ok: bool = SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUFUFU, 100)
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var w01_lv: int = wc.get_weapon_level(&"W01")
	var has_w03: bool = wc.has_weapon(&"W03")
	var has_s04: bool = lum.get_relic_stacks(&"S04_HUPOWANG") >= 1
	var hud_name: String = hud.portrait_name_label.text
	var hp_val: float = player.max_hp
	var display_h: float = float(player.body_sprite.texture.get_height()) * absf(player.body_sprite.scale.y) if (player.body_sprite != null and player.body_sprite.texture != null) else 0.0
	arena.free()
	_cleanup_temp_save(orig_path)

	if not unlocked_ok:
		return "橘福福金币解锁失败"
	if w01_lv != 2 or has_w03 or not has_s04:
		return "橘福福初始配置异常 (W01_lv=%d, has_W03=%s, S04=%s)" % [w01_lv, str(has_w03), str(has_s04)]
	if hp_val < 115.0 or hud_name != "橘福福":
		return "橘福福属性或 HUD 名称异常 (hp=%.1f, hud=%s)" % [hp_val, hud_name]
	if display_h < 54.0 or display_h > 84.0:
		return "橘福福局内显示高度异常 (%.1f px，应与常规角色一致)" % display_h
	return ""

func _test_boss_nailong_dual_form() -> String:
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TEST_SAVE_PATH, false)
	SaveManager.reset_save(true)

	var idle_tex: Texture2D = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
	var atk_tex: Texture2D = PlaceholderArtEnemiesExt.get_boss_nailong_attack_texture()
	if idle_tex == null or atk_tex == null or idle_tex == atk_tex:
		_cleanup_temp_save(orig_path)
		return "奶龙 Boss 常态/攻击态贴图加载异常或完全相同"
	var idle_img: Image = idle_tex.get_image()
	var atk_img: Image = atk_tex.get_image()
	if idle_img.get_pixel(0, 0).a > 0.05 or atk_img.get_pixel(0, 0).a > 0.05:
		_cleanup_temp_save(orig_path)
		return "奶龙 Boss 抠图四角必须为透明背景（无白边）"
	var idle_opaque: int = _count_opaque_pixels(idle_img)
	var atk_opaque: int = _count_opaque_pixels(atk_img)
	if idle_opaque < 5000 or atk_opaque < 5000:
		_cleanup_temp_save(orig_path)
		return "奶龙 Boss 抠图主体像素过少 (idle=%d, atk=%d)" % [idle_opaque, atk_opaque]

	SaveManager.unlock_stage(RunConfig.STAGE_KEY_NAILONG, true)
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rrs: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var boss: EnemyBase = wd.force_spawn_boss()
	if not (boss is EnemyBossNailong):
		arena.free()
		_cleanup_temp_save(orig_path)
		return "第三关召唤的终局 Boss 应为 EnemyBossNailong"

	var nl: EnemyBossNailong = boss as EnemyBossNailong
	var idle_initially: bool = (not nl.is_attack_sprite_active()) and (nl.body_sprite.texture == idle_tex)
	var entered_attack_pose: bool = false
	for _i: int in range(45):
		nl.step_ai(0.05)
		if nl.is_attack_sprite_active() and nl.body_sprite.texture == atk_tex:
			entered_attack_pose = true
			break

	nl.take_damage(99999.0)
	var victory_opened: bool = rrs.is_open() and rrs.was_victory()
	arena.free()
	_cleanup_temp_save(orig_path)

	if not idle_initially:
		return "奶龙 Boss 初始应使用 BOSS1 常态抠图"
	if not entered_attack_pose:
		return "奶龙 Boss 攻击时未切换为 BOSS2 攻击态抠图"
	if not victory_opened:
		return "击杀奶龙 Boss 后未弹出胜利结算界面"
	return ""

func _count_opaque_pixels(img: Image) -> int:
	if img == null or img.is_empty():
		return 0
	var work: Image = img
	if work.is_compressed():
		work = work.duplicate() as Image
		work.decompress()
	var count: int = 0
	var step: int = 2 if work.get_width() >= 512 else 1
	for y: int in range(0, work.get_height(), step):
		for x: int in range(0, work.get_width(), step):
			if work.get_pixel(x, y).a > 0.5:
				count += step * step
	return count

func _cleanup_temp_save(orig_path: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(_TEST_SAVE_PATH)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)
	SaveManager.set_save_path(orig_path, true)

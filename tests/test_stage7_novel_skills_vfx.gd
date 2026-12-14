extends Node
## 阶段七：4 大全新高燃视觉新技能（S07–S10）自动化验收与实机特效展示套件（5 组用例）：
## 1. S07《死循环 · 赛博黑洞表格》：重力奇点吸扯 + 周期撕裂伤害 + 终局超新星坍缩爆破；
## 2. S08《天基卫星炮 · 需求核爆》：优先锁定 Boss + Lv.3 双柱齐射 + 4 段贯穿离子核爆与巨额 Boss 失衡破防；
## 3. S09《满格 5G · 激光棱镜阵》：Lv.3 三塔三角高压激光绞杀区 + 射线与三角内高频切割；
## 4. S10《赛博锦鲤龙魂 · 游龙斩》：14 节运动学骨骼链智能寻敌穿刺撕咬 + Lv.4 金红/青紫双生龙魂；
## 5. 牌池/图鉴/专属卡面/DPS 战报汉化 + 竞技场 J 键一键齐发（含 Vulkan 实机截图校验）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage7_novel_skills.json"
const _LOG_MODULE: String = "TestStage7Skills"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段七 4 大炫酷新技能与多层次特效验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("S07_BlackHole_Pull_Ticks_And_Supernova_Collapse", _test_s07_black_hole)
	await _run_case("S08_OrbitalBeam_Lock_MultiBeam_And_Boss_Stagger", _test_s08_orbital_beam)
	await _run_case("S09_TeslaPrism_Triangle_Laser_Slice", _test_s09_tesla_prism)
	await _run_case("S10_CyberDragon_Steering_Bites_And_Twin_Dragons", _test_s10_cyber_dragon)
	await _run_case("Draft_Codex_CardArt_DPS_And_Showcase_VFX", _test_integration_and_showcase)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	RunConfig.selected_mode = prev_mode
	_cleanup_tmp_file()
	SaveManager.set_save_path(prev_path, true)
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.set_player_vfx_opacity(1.0)
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	RunConfig.clear_heat_affixes()
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	VFXManager.set_player_vfx_opacity(1.0)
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

func _dispose_arena(arena: Node) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _spawn_tank_slime(arena: Node2D, pos: Vector2, hp: float = 1200.0) -> EnemyBase:
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var s: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	s.position = pos
	s.set_target(player)
	enemies_root.add_child(s)
	s.max_hp = hp
	s.current_hp = hp
	return s

func _test_s07_black_hole() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState

	var granted: bool = lum.grant_relic_by_id(&"S07_BLACK_HOLE_EXCEL")
	if not granted or wc.get_black_hole_level() != 1:
		await _dispose_arena(arena)
		return "未能通过 LevelUpManager 正确授予 S07 黑洞技能（granted=%s lv=%d）" % [str(granted), wc.get_black_hole_level()]

	var focal: Vector2 = player.global_position + Vector2(220.0, 0.0)
	var s1: EnemyBase = _spawn_tank_slime(arena, focal + Vector2(165.0, 0.0), 1500.0)
	var s2: EnemyBase = _spawn_tank_slime(arena, focal + Vector2(-150.0, 75.0), 1500.0)
	var init_dist: float = s1.global_position.distance_to(focal)

	var bh: SkillBlackHoleEntity = wc.trigger_black_hole_cast(focal)
	if bh == null:
		await _dispose_arena(arena)
		return "trigger_black_hole_cast 返回 null"

	var pulled_closer: bool = false
	var collapsed_frame: bool = false
	for step_i: int in range(38):
		if bh.step_black_hole(0.1):
			collapsed_frame = true
		if step_i == 12 and s1.global_position.distance_to(focal) < init_dist - 40.0:
			pulled_closer = true

	var tick_hits: int = bh.get_total_tick_hits()
	var dmg_recorded: float = float(rs.damage_by_source.get(&"S07_BLACK_HOLE_EXCEL", 0.0))
	var is_col: bool = bh.is_collapsed()
	var s2_damaged: bool = s2.current_hp < 1500.0
	await _dispose_arena(arena)

	if not pulled_closer:
		return "S07 黑洞奇点未能将 165px 处敌人持续拉向中心"
	if tick_hits < 4:
		return "S07 黑洞周期撕裂命中次数不足: %d" % tick_hits
	if not collapsed_frame or not is_col:
		return "S07 黑洞在 3.8s 内未完成终局超新星坍缩"
	if dmg_recorded < 150.0 or not s2_damaged:
		return "S07 黑洞累计伤害统计异常（recorded=%.1f s2_damaged=%s）" % [dmg_recorded, str(s2_damaged)]
	return ""

func _test_s08_orbital_beam() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rs: RunState = arena.call(&"get_run_state") as RunState

	for _i: int in range(3):
		lum.grant_relic_by_id(&"S08_ORBITAL_PPT_BEAM")
	if wc.get_orbital_beam_level() != 3 or wc.get_orbital_beam_count() != 2:
		await _dispose_arena(arena)
		return "S08 Lv.3 应拥有 2 道齐射光柱（lv=%d count=%d）" % [wc.get_orbital_beam_level(), wc.get_orbital_beam_count()]

	var boss: EnemyBase = wd.force_spawn_boss()
	if boss == null:
		await _dispose_arena(arena)
		return "未能生成一关 Boss 用于天基卫星炮优先锁定测试"
	boss.global_position = player.global_position + Vector2(240.0, -40.0)
	var warn: BossWarningOverlay = arena.get_node_or_null("BossWarningOverlay") as BossWarningOverlay
	if warn != null:
		warn.cancel()
	var slime: EnemyBase = _spawn_tank_slime(arena, player.global_position + Vector2(-180.0, 90.0), 900.0)

	var beams: Array[SkillOrbitalBeamEntity] = wc.trigger_orbital_beam_cast(Vector2.INF, [slime, boss], true)
	if beams.size() != 2:
		await _dispose_arena(arena)
		return "S08 Lv.3 实际生成光柱数量错误: %d" % beams.size()
	var locked_boss_first: bool = (beams[0].track_target == boss)

	var saw_firing: bool = false
	var boss_hp_before: float = boss.current_hp
	for _s: int in range(26):
		for b: SkillOrbitalBeamEntity in beams:
			if is_instance_valid(b):
				b.step_beam(0.1)
				if b.is_firing():
					saw_firing = true

	var boss_dmg_taken: float = boss_hp_before - boss.current_hp
	var boss_stagger: float = boss.get_stagger_ratio()
	var boss_staggered: bool = boss.is_stagger_broken()
	var beam0_hits: int = beams[0].get_total_hits() if is_instance_valid(beams[0]) else 0
	var dps_rec: float = float(rs.damage_by_source.get(&"S08_ORBITAL_PPT_BEAM", 0.0))
	await _dispose_arena(arena)

	if not locked_boss_first:
		return "S08 第一道天基卫星炮未优先锁定 Boss 目标"
	if not saw_firing or beam0_hits < 4:
		return "S08 卫星光柱未正常进入轰击阶段或 4 段打击不足（firing=%s hits=%d）" % [str(saw_firing), beam0_hits]
	if boss_dmg_taken <= 120.0 or (boss_stagger <= 0.05 and not boss_staggered):
		return "S08 对 Boss 伤害或破防失衡不足（dmg=%.1f stagger=%.2f）" % [boss_dmg_taken, boss_stagger]
	if dps_rec <= 120.0:
		return "S08 未计入 RunState.damage_by_source（%.1f）" % dps_rec
	return ""

func _test_s09_tesla_prism() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState

	for _i: int in range(3):
		lum.grant_relic_by_id(&"S09_WIFI_TESLA_PRISM")
	if wc.get_tesla_prism_level() != 3 or wc.get_tesla_prism_tower_count() != 3:
		await _dispose_arena(arena)
		return "S09 Lv.3 应部署 3 座棱镜塔构成三角绞杀阵（lv=%d towers=%d）" % [wc.get_tesla_prism_level(), wc.get_tesla_prism_tower_count()]

	var center: Vector2 = player.global_position + Vector2(180.0, 0.0)
	var arr: SkillTeslaPrismArray = wc.trigger_tesla_prism_cast(center)
	if arr == null or arr.get_tower_count() != 3:
		await _dispose_arena(arena)
		return "S09 棱镜阵生成失败或塔数错误"

	var towers: Array[Vector2] = arr.get_world_tower_positions()
	var mid_beam: Vector2 = towers[0].lerp(towers[1], 0.5)
	var e_beam: EnemyBase = _spawn_tank_slime(arena, mid_beam, 1200.0)
	var e_center: EnemyBase = _spawn_tank_slime(arena, center, 1200.0)

	for _s: int in range(16):
		arr.step_array(0.1)

	var hits: int = arr.get_total_hits()
	var beam_hit_ok: bool = e_beam.current_hp < 1150.0
	var inner_hit_ok: bool = e_center.current_hp < 1150.0
	var dps_rec: float = float(rs.damage_by_source.get(&"S09_WIFI_TESLA_PRISM", 0.0))
	await _dispose_arena(arena)

	if hits < 6 or not beam_hit_ok or not inner_hit_ok:
		return "S09 三角高压激光阵切割或阵内杀伤未生效（hits=%d beam=%s inner=%s）" % [hits, str(beam_hit_ok), str(inner_hit_ok)]
	if dps_rec <= 80.0:
		return "S09 伤害未正确写入 RunState.damage_by_source（%.1f）" % dps_rec
	return ""

func _test_s10_cyber_dragon() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState

	for _i: int in range(4):
		lum.grant_relic_by_id(&"S10_DRAGON_DANMAKU_CARP")
	if wc.get_cyber_dragon_level() != 4 or wc.get_cyber_dragon_count() != 2:
		await _dispose_arena(arena)
		return "S10 Lv.4 应召唤 2 条双生锦鲤龙魂（lv=%d count=%d）" % [wc.get_cyber_dragon_level(), wc.get_cyber_dragon_count()]

	var s1: EnemyBase = _spawn_tank_slime(arena, player.global_position + Vector2(140.0, -50.0), 1400.0)
	var s2: EnemyBase = _spawn_tank_slime(arena, player.global_position + Vector2(180.0, 65.0), 1400.0)
	var s3: EnemyBase = _spawn_tank_slime(arena, player.global_position + Vector2(260.0, 10.0), 1400.0)

	var dragons: Array[SkillCyberDragonEntity] = wc.trigger_cyber_dragon_cast(Vector2.RIGHT)
	if dragons.size() != 2:
		await _dispose_arena(arena)
		return "S10 Lv.4 实际召唤游龙数错误: %d" % dragons.size()
	if dragons[0].get_segment_count() != SkillCyberDragonEntity.SEGMENT_COUNT:
		await _dispose_arena(arena)
		return "S10 游龙骨骼链节数异常: %d" % dragons[0].get_segment_count()

	for _s: int in range(36):
		for d: SkillCyberDragonEntity in dragons:
			if is_instance_valid(d):
				d.step_dragon(0.06)

	var total_hits: int = 0
	for d: SkillCyberDragonEntity in dragons:
		if is_instance_valid(d):
			total_hits += d.get_total_hits()
	var damaged_count: int = int(s1.current_hp < 1400.0) + int(s2.current_hp < 1400.0) + int(s3.current_hp < 1400.0)
	var dps_rec: float = float(rs.damage_by_source.get(&"S10_DRAGON_DANMAKU_CARP", 0.0))
	await _dispose_arena(arena)

	if total_hits < 3 or damaged_count < 2:
		return "S10 双生游龙寻敌撕咬命中不足（hits=%d targets_hit=%d）" % [total_hits, damaged_count]
	if dps_rec <= 100.0:
		return "S10 游龙伤害未计入 RunState.damage_by_source（%.1f）" % dps_rec
	return ""

func _test_integration_and_showcase() -> String:
	# 1. 校验 4 个新技能卡面、图鉴收录与结算 DPS 中文名
	var new_ids: Array[StringName] = [
		&"S07_BLACK_HOLE_EXCEL",
		&"S08_ORBITAL_PPT_BEAM",
		&"S09_WIFI_TESLA_PRISM",
		&"S10_DRAGON_DANMAKU_CARP",
	]
	for sid: StringName in new_ids:
		var art: Texture2D = PlaceholderArt.resolve_card_art(sid, 3)
		var icon: Texture2D = PlaceholderArt.resolve_item_icon(sid, 3)
		if art == null or art.get_width() < 120 or icon == null or icon.get_width() < 32:
			return "新技能 %s 专属卡面或图标生成失败" % String(sid)

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	var codex_relic_cnt: int = codex.get_relic_catalog_count()
	codex.queue_free()
	if codex_relic_cnt < 23:
		return "图鉴未完整收录新增 S07–S10 技能（actual=%d, expected>=23）" % codex_relic_cnt

	# 2. 进入第三关《奶龙热带雨林秘境》，测试 J 键全开方法并支持 Vulkan 实机同屏展示截图
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var result_ui: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen

	for sid: StringName in new_ids:
		var disp_name: String = String(result_ui.call(&"_resolve_source_display_name", sid))
		if disp_name == String(sid) or disp_name.is_empty():
			await _dispose_arena(arena)
			return "RunResultScreen 缺少 %s 的中文输出战报名称" % String(sid)

	# 召唤若干目标，一键触发全 4 大炫酷绝技！
	var center: Vector2 = player.global_position
	_spawn_tank_slime(arena, center + Vector2(-280.0, -30.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(-235.0, 20.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(290.0, 25.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(-10.0, 110.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(140.0, -90.0), 2600.0)
	var cam: CameraController = arena.get_node("CameraController") as CameraController
	cam.set_follow_target(player, true)

	arena.call(&"trigger_showcase_new_skills")

	var bh_ok: bool = wc.get_black_hole_level() >= 3
	var ob_ok: bool = wc.get_orbital_beam_level() >= 3
	var tp_ok: bool = wc.get_tesla_prism_level() >= 3
	var cd_ok: bool = wc.get_cyber_dragon_level() >= 4

	# 精准推进 1.05s 使天基卫星炮正处于 Phase 2 全屏双螺旋离子柱轰击巅峰态！
	for _f: int in range(18):
		for child: Node in arena.get_children():
			if child is SkillBlackHoleEntity:
				(child as SkillBlackHoleEntity).step_black_hole(0.058)
			elif child is SkillOrbitalBeamEntity:
				(child as SkillOrbitalBeamEntity).step_beam(0.058)
			elif child is SkillTeslaPrismArray:
				(child as SkillTeslaPrismArray).step_array(0.058)
			elif child is SkillCyberDragonEntity:
				(child as SkillCyberDragonEntity).step_dragon(0.058)
	await get_tree().process_frame
	await get_tree().process_frame

	var cap_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR")
	if not cap_dir.is_empty() and DisplayServer.get_name() != "headless":
		var vf: StageViewportFrameLayer = arena.get_node_or_null("StageViewportFrameLayer") as StageViewportFrameLayer
		if vf != null:
			vf.step_frame(0.1)
		await get_tree().process_frame
		await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(cap_dir.path_join("preview_stage7_skills.png"))

	var has_any_new_dps: bool = (
		float(rs.damage_by_source.get(&"S07_BLACK_HOLE_EXCEL", 0.0)) > 0.0
		and float(rs.damage_by_source.get(&"S08_ORBITAL_PPT_BEAM", 0.0)) > 0.0
		and float(rs.damage_by_source.get(&"S09_WIFI_TESLA_PRISM", 0.0)) > 0.0
	)
	await _dispose_arena(arena)

	if not (bh_ok and ob_ok and tp_ok and cd_ok):
		return "trigger_showcase_new_skills 未将 4 项新技能全部解锁至展示阶位"
	if not has_any_new_dps:
		return "同屏齐发 4 项新技能后未在 RunState.damage_by_source 中记录到对应伤害"
	return ""

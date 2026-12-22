extends Node
## 阶段七：高燃特效绝技（S10 赛博锦鲤龙魂 + J 键 S10–S13 同屏齐发）自动化验收套件（2 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage7_novel_skills.json"
const _LOG_MODULE: String = "TestStage7Skills"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段七高燃绝技与同屏特效验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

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

func _test_s10_cyber_dragon() -> String:
	# 0. 验证 S10 选卡图（512×268）与新素材1透明底抠图（384×384）均可正常加载且透明通道健康
	SkillCyberDragonEntity.clear_texture_cache()
	var card_tex: Texture2D = PlaceholderArt.resolve_card_art(&"S10_DRAGON_DANMAKU_CARP", 3)
	if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
		return "S10 新卡面尺寸异常（expected 512x268, got %dx%d）" % [
			card_tex.get_width() if card_tex != null else -1,
			card_tex.get_height() if card_tex != null else -1,
		]
	var cutout_tex: Texture2D = SkillCyberDragonEntity.get_vfx_cutout_texture()
	if cutout_tex == null:
		return "S10 新素材1透明底抠图加载失败"
	var cutout_img: Image = cutout_tex.get_image()
	if cutout_img == null or cutout_img.get_width() != 384 or cutout_img.get_height() != 384:
		return "S10 新素材1透明底抠图尺寸异常（expected 384x384, got %s）" % [
			str(cutout_img.get_size()) if cutout_img != null else "null"
		]
	var sample_trans: int = 0
	var sample_opaque: int = 0
	var sample_total: int = 0
	for sy: int in range(0, 384, 8):
		for sx: int in range(0, 384, 8):
			sample_total += 1
			var a: float = cutout_img.get_pixel(sx, sy).a
			if a < 0.08:
				sample_trans += 1
			elif a > 0.80:
				sample_opaque += 1
	var trans_ratio: float = float(sample_trans) / float(maxi(sample_total, 1))
	var opaque_ratio: float = float(sample_opaque) / float(maxi(sample_total, 1))
	if trans_ratio < 0.25 or opaque_ratio < 0.35:
		return "S10 新素材1透明底抠图透明占比异常（trans=%.1f%%, opaque=%.1f%%）" % [trans_ratio * 100.0, opaque_ratio * 100.0]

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
	if dragons[0].get_rendered_texture() == null or dragons[1].get_rendered_texture() == null:
		await _dispose_arena(arena)
		return "S10 双生游龙实体未绑定新素材1透明抠图贴图"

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
	var active_ids: Array[StringName] = [
		&"S10_DRAGON_DANMAKU_CARP",
		&"S11_COME_HERE",
		&"S12_LOVE_MYSELF",
		&"S13_TIME_ALMOST_UP",
	]
	for sid: StringName in active_ids:
		var art: Texture2D = PlaceholderArt.resolve_card_art(sid, 3)
		var icon: Texture2D = PlaceholderArt.resolve_item_icon(sid, 3)
		if art == null or art.get_width() < 120 or icon == null or icon.get_width() < 32:
			return "绝技 %s 专属卡面或图标加载失败" % String(sid)

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	var codex_relic_cnt: int = codex.get_relic_catalog_count()
	codex.queue_free()
	if codex_relic_cnt < 27:
		return "图鉴未完整收录当前遗物与绝技（actual=%d, expected>=27）" % codex_relic_cnt

	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var result_ui: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen

	for sid: StringName in active_ids:
		var disp_name: String = String(result_ui.call(&"_resolve_source_display_name", sid))
		if disp_name == String(sid) or disp_name.is_empty():
			await _dispose_arena(arena)
			return "RunResultScreen 缺少 %s 的中文输出战报名称" % String(sid)

	var center: Vector2 = player.global_position
	_spawn_tank_slime(arena, center + Vector2(-240.0, -30.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(220.0, 25.0), 2600.0)
	_spawn_tank_slime(arena, center + Vector2(120.0, -140.0), 2600.0)
	var cam: CameraController = arena.get_node("CameraController") as CameraController
	cam.set_follow_target(player, true)

	arena.call(&"trigger_showcase_new_skills")

	var levels_ok: bool = (
		wc.get_cyber_dragon_level() >= 4
		and wc.get_come_here_level() >= 3
		and wc.get_love_myself_level() >= 3
		and wc.get_time_stop_level() >= 3
	)

	for _f: int in range(36):
		for child: Node in arena.get_children():
			if child is SkillCyberDragonEntity:
				(child as SkillCyberDragonEntity).step_dragon(0.06)
			elif child is SkillComeHereEntity:
				(child as SkillComeHereEntity).step_come_here(0.06)
			elif child is SkillLoveMyselfEntity:
				(child as SkillLoveMyselfEntity).step_love_myself(0.06)
			elif child is SkillTimeStopEntity:
				(child as SkillTimeStopEntity).step_time_stop(0.10)
	await get_tree().process_frame
	await get_tree().process_frame

	var has_dps: bool = (
		float(rs.damage_by_source.get(&"S10_DRAGON_DANMAKU_CARP", 0.0)) > 0.0
		and float(rs.damage_by_source.get(&"S11_COME_HERE", 0.0)) > 0.0
	)
	await _dispose_arena(arena)

	if not levels_ok:
		return "trigger_showcase_new_skills 未将 S10–S13 全部解锁至展示阶位"
	if not has_dps:
		return "同屏齐发 S10–S13 后未在 RunState.damage_by_source 中记录到对应伤害"
	return ""

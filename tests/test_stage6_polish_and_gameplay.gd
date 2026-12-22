extends Node
## 阶段六：玩法深度、地图视觉与体验全面升级自动化验收套件（6 组用例）：
## 1. 三关场景装饰层（StageEnvironmentLayer）与三关差异化互动机关（咖啡机爆破 / 光纤传送门 / 电音蹦床破防）；
## 2. ZZZ 风格 Boss 失衡破防（4s 晕眩 + 1.8× 易伤 + HUD 失衡条）与 Fever Time 狂热时间三项加成与还原；
## 3. 经验球拾取升调音阶（AudioManager）与 64 颗自动聚合「年终奖巨钻」（XPOrb.fuse_excess_orbs）；
## 4. ProcChainEngine（暴击感电连锁 / 击杀尸爆 / 极限擦弹「已读不回」反击弹幕）；
## 5. 两大新梗图绝技（S05 画个超级大饼嘲讽爆破 / S06 拉群开会聚怪易伤）+ 隐藏双遗物融合（S03+R14 复活甲）；
## 6. 赌命祭坛三选一 + 我方特效透明度持久化 + 阵亡致死元凶复盘 + 三关差异化怪物生态。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage6_polish.json"
const _LOG_MODULE: String = "TestStage6Polish"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段六综合玩法深度、地图机关与体验打磨验证 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Stage_Visuals_And_Interactive_Props", _test_stage_visuals_and_props)
	await _run_case("Boss_Stagger_And_Fever_Time", _test_boss_stagger_and_fever)
	await _run_case("XP_Pitch_Ladder_And_Mega_Diamond_Fusion", _test_xp_pitch_and_mega_diamond)
	await _run_case("Proc_Chain_And_Graze_Reflect", _test_proc_chain_and_graze_reflect)
	await _run_case("Meme_Skills_S05_S06_And_Hidden_Fusion", _test_meme_skills_and_hidden_fusion)
	await _run_case("Gamble_Altar_VFX_Opacity_Death_Recap_And_Ecology", _test_altar_opacity_recap_and_ecology)
	await _run_case("Stage3_Rainforest_Floor_And_Viewport_Trees", _test_stage3_rainforest_and_viewport_trees)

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

func _dispose_arena(arena: Node) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_stage_visuals_and_props() -> String:
	# 1. 一关：StageEnvironmentLayer + 4 台过载咖啡机爆破
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var a1: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a1)
	var env1: Node = a1.get_node_or_null("StageEnvironmentLayer")
	if not (env1 is StageEnvironmentLayer):
		await _dispose_arena(a1)
		return "一关缺少 StageEnvironmentLayer"
	var props1: Array[StageInteractiveProp] = a1.call(&"get_stage_interactive_props") as Array[StageInteractiveProp]
	if props1.size() != 4 or props1[0].kind != StageInteractiveProp.PropKind.COFFEE_BOMB:
		await _dispose_arena(a1)
		return "一关咖啡机数量或类型错误: %d" % props1.size()
	var p1: PlayerController = a1.get_node("Player") as PlayerController
	var enemies1: Node2D = a1.get_node("EnemiesContainer") as Node2D
	var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	slime.max_hp = 300.0
	slime.current_hp = 300.0
	slime.position = props1[0].global_position + Vector2(60.0, 0.0)
	enemies1.add_child(slime)
	p1.global_position = props1[0].global_position
	props1[0].step_prop(0.05) # 触发预警
	var blasted: bool = props1[0].step_prop(0.75) # 引爆
	var hp_after_coffee: float = slime.current_hp
	await _dispose_arena(a1)
	if not blasted or hp_after_coffee >= 300.0:
		return "过载咖啡机未正确引爆造成伤害（blasted=%s hp=%.1f）" % [str(blasted), hp_after_coffee]

	# 2. 二关：4 个成对光纤传送门瞬移
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var a2: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a2)
	var props2: Array[StageInteractiveProp] = a2.call(&"get_stage_interactive_props") as Array[StageInteractiveProp]
	if props2.size() != 4 or props2[0].kind != StageInteractiveProp.PropKind.FIBER_PORTAL or props2[0].paired_portal == null:
		await _dispose_arena(a2)
		return "二关光纤传送门配对失败"
	var p2: PlayerController = a2.get_node("Player") as PlayerController
	var dest_pos: Vector2 = props2[0].paired_portal.global_position
	p2.global_position = props2[0].global_position
	var warped: bool = props2[0].step_prop(0.05)
	var moved_dist: float = p2.global_position.distance_to(dest_pos)
	await _dispose_arena(a2)
	if not warped or moved_dist > 28.0:
		return "光纤传送门未正确将主角传送到配对出口（dist=%.1f）" % moved_dist

	# 3. 三关：4 座电音蹦床震荡并削减 Boss 失衡条
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	var a3: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a3)
	var props3: Array[StageInteractiveProp] = a3.call(&"get_stage_interactive_props") as Array[StageInteractiveProp]
	if props3.size() != 4 or props3[0].kind != StageInteractiveProp.PropKind.BOUNCE_PAD:
		await _dispose_arena(a3)
		return "三关电音蹦床数量或类型错误"
	var wd3: WaveDirector = a3.get_node("WaveDirector") as WaveDirector
	var boss3: EnemyBase = wd3.force_spawn_boss()
	boss3.global_position = props3[0].global_position + Vector2(80.0, 0.0)
	var p3: PlayerController = a3.get_node("Player") as PlayerController
	p3.global_position = props3[0].global_position
	var bounced: bool = props3[0].step_prop(0.05)
	var boss_stagger: float = boss3.stagger_current
	await _dispose_arena(a3)
	if not bounced or boss_stagger <= 0.0:
		return "三关蹦床未削减 Boss 心态失衡条（bounced=%s stagger=%.1f）" % [str(bounced), boss_stagger]
	return ""

func _test_boss_stagger_and_fever() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var fever: FeverSystem = arena.get_node("FeverSystem") as FeverSystem

	# 1. Boss 失衡破防 + 1.4× 易伤验证
	var boss: EnemyBase = wd.force_spawn_boss()
	if boss == null or not boss.stagger_enabled:
		await _dispose_arena(arena)
		return "Boss 未自动启用心态失衡系统"
	var hp_before_normal: float = boss.current_hp
	boss.apply_damage(100.0, null)
	var normal_dealt: float = hp_before_normal - boss.current_hp
	boss.add_stagger_damage(EnemyBase.BOSS_STAGGER_MAX + 10.0)
	if not boss.is_stagger_broken():
		await _dispose_arena(arena)
		return "Boss 失衡值打满后未进入破防晕眩状态"
	hud.refresh_status()
	if not hud.get_boss_stagger_text().contains("1.4"):
		await _dispose_arena(arena)
		return "Boss 破防时 HUD 失衡条未展示 1.4× 易伤提示: %s" % hud.get_boss_stagger_text()
	var hp_before_broken: float = boss.current_hp
	boss.apply_damage(100.0, null)
	var broken_dealt: float = hp_before_broken - boss.current_hp
	if broken_dealt < normal_dealt * 1.35:
		await _dispose_arena(arena)
		return "Boss 破防易伤倍率异常（normal=%.1f broken=%.1f）" % [normal_dealt, broken_dealt]

	# 2. Fever Time 狂热时间触发、三项增益与结束精准还原
	var triggered: bool = fever.add_heat(FeverSystem.MAX_METER)
	if not triggered or not fever.is_fever_active:
		await _dispose_arena(arena)
		return "FeverSystem 热力值满 100 后未进入 Fever Time"
	if not is_equal_approx(player.fever_speed_multiplier, FeverSystem.FEVER_SPEED_MULT):
		await _dispose_arena(arena)
		return "Fever 移速倍率未生效: %.2f" % player.fever_speed_multiplier
	if not is_equal_approx(wc.fever_cooldown_multiplier, FeverSystem.FEVER_COOLDOWN_MULT):
		await _dispose_arena(arena)
		return "Fever 冷却倍率未生效: %.2f" % wc.fever_cooldown_multiplier
	if not is_equal_approx(lum.fever_gold_multiplier, FeverSystem.FEVER_GOLD_MULT):
		await _dispose_arena(arena)
		return "Fever 金币倍率未生效: %.2f" % lum.fever_gold_multiplier
	hud.refresh_status()
	if not hud.get_fever_label_text().contains("FEVER TIME"):
		await _dispose_arena(arena)
		return "Fever 期间 HUD 未切换狂热提示: %s" % hud.get_fever_label_text()

	fever.step_fever(FeverSystem.FEVER_DURATION_SEC + 0.5)
	var restored: bool = (
		not fever.is_fever_active
		and is_equal_approx(player.fever_speed_multiplier, 1.0)
		and is_equal_approx(wc.fever_cooldown_multiplier, 1.0)
		and is_equal_approx(lum.fever_gold_multiplier, 1.0)
	)
	await _dispose_arena(arena)
	if not restored:
		return "Fever 结束后三项倍率未精准归回 1.0"
	return ""

func _test_xp_pitch_and_mega_diamond() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var orb_box: Node2D = arena.get_node("XpOrbsContainer") as Node2D
	PoolManager.release_all(XPOrb.POOL_KEY)

	# 1. 拾取升调音阶测试
	AudioManager.play_xp_combo_sfx(false)
	var step1: int = AudioManager.get_xp_combo_step()
	AudioManager.play_xp_combo_sfx(false)
	var step2: int = AudioManager.get_xp_combo_step()
	if step2 <= step1:
		await _dispose_arena(arena)
		return "连续拾取经验球音阶未递增（%d -> %d）" % [step1, step2]

	# 2. 66 颗经验球自动融合为「年终奖巨钻」且经验不丢失
	for i: int in range(66):
		var pos: Vector2 = player.global_position + Vector2(360.0 + float(i % 11) * 18.0, float(i / 11) * 18.0)
		lum.spawn_xp_orb(pos, 5)
	var active_orbs: int = PoolManager.get_active_count(XPOrb.POOL_KEY)
	var mega_found: bool = false
	var total_xp_in_field: int = 0
	for child: Node in orb_box.get_children():
		if child is XPOrb and (child as CanvasItem).visible:
			var o: XPOrb = child as XPOrb
			total_xp_in_field += o.xp_value
			if o.is_mega_diamond and o.xp_value >= 90:
				mega_found = true
	await _dispose_arena(arena)
	if not mega_found or active_orbs >= 66 or total_xp_in_field != 330:
		return "经验球未正确聚合成巨钻或总经验丢失（mega=%s active=%d xp=%d）" % [str(mega_found), active_orbs, total_xp_in_field]
	return ""

func _test_proc_chain_and_graze_reflect() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var hazards_box: Node2D = arena.get_node("HazardsContainer") as Node2D
	var proc: ProcChainEngine = arena.get_node("ProcChainEngine") as ProcChainEngine
	proc.force_deterministic_procs = true

	var s0: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	var s1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	var s2: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	for s: EnemyBase in [s0, s1, s2]:
		s.max_hp = 200.0
		s.current_hp = 200.0
		enemies_box.add_child(s)
	s0.global_position = player.global_position + Vector2(120.0, 0.0)
	s1.global_position = s0.global_position + Vector2(55.0, 0.0)
	s2.global_position = s0.global_position + Vector2(0.0, 60.0)

	# 1. 暴击感电连锁
	var crit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 40.0, 1.0, 1.5, true)
	DamagePipeline.process_damage(crit_ctx, s0, 0.0, 0.99)
	if proc.lightning_chains_triggered < 1 or s1.current_hp >= 200.0:
		await _dispose_arena(arena)
		return "暴击感电连锁未触发或未传导到邻近敌人（chains=%d s1_hp=%.1f）" % [proc.lightning_chains_triggered, s1.current_hp]

	# 2. 击杀连环尸爆
	var s1_before_pop: float = s1.current_hp
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 500.0, 0.0, 1.5, true)
	DamagePipeline.process_damage(kill_ctx, s0, 0.99, 0.99)
	if proc.corpse_explosions_triggered < 1 or s1.current_hp >= s1_before_pop:
		await _dispose_arena(arena)
		return "击杀连环尸爆未触发（pops=%d s1_before=%.1f s1_after=%.1f）" % [proc.corpse_explosions_triggered, s1_before_pop, s1.current_hp]

	# 3. 极限擦弹「已读不回」反击弹幕
	var s3: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	s3.max_hp = 200.0
	s3.current_hp = 200.0
	s3.global_position = player.global_position + Vector2(190.0, 0.0)
	enemies_box.add_child(s3)
	var hazard: HazardBase = HazardBase.new()
	hazard.configure(false, 10.0, &"enemy_danmaku", Vector2.LEFT * 200.0, 10.0, 5.0)
	hazard.global_position = player.global_position + Vector2(28.0, 0.0)
	hazards_box.add_child(hazard)
	player.try_start_dash(Vector2.RIGHT)
	var graze_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(hazard)
	var reflect_cnt: int = proc.graze_reflects_triggered
	await _dispose_arena(arena)
	if graze_res.outcome != GrazeSystem.GrazeOutcome.SUCCESS or reflect_cnt < 1:
		return "极限擦弹反击弹幕未触发（outcome=%d reflects=%d）" % [int(graze_res.outcome), reflect_cnt]
	return ""

func _test_meme_skills_and_hidden_fusion() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var rs: RunState = arena.call(&"get_run_state") as RunState

	# 1. S05 画个超级大饼：嘲讽 + 2.6s 后爆炸结算
	lum.grant_relic_by_id(&"S05_SUPER_PIE")
	var s_pie: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	s_pie.max_hp = 300.0
	s_pie.current_hp = 300.0
	s_pie.global_position = player.global_position + Vector2(180.0, 0.0)
	enemies_box.add_child(s_pie)
	var decoy: MemePieDecoy = wc.trigger_super_pie_drop(s_pie.global_position + Vector2(20.0, 0.0))
	if decoy == null or decoy.get_taunted_count() < 1:
		await _dispose_arena(arena)
		return "S05 画个超级大饼未成功投放或未嘲讽周围敌人"
	var boom: bool = decoy.step_decoy(MemePieDecoy.DURATION_SEC + 0.1)
	if not boom or s_pie.current_hp >= 300.0 or float(rs.damage_by_source.get(&"S05_SUPER_PIE", 0.0)) <= 0.0:
		await _dispose_arena(arena)
		return "S05 大饼未引爆或未计入输出战报（boom=%s hp=%.1f）" % [str(boom), s_pie.current_hp]

	# 2. S06 拉群开会 · 全员对齐：聚怪 + 伤害 + 1.5× 易伤
	lum.grant_relic_by_id(&"S06_MEETING_PULL")
	var s_m1: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	var s_m2: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	for sm: EnemyBase in [s_m1, s_m2]:
		sm.max_hp = 300.0
		sm.current_hp = 300.0
		enemies_box.add_child(sm)
	var focal: Vector2 = player.global_position + Vector2(260.0, 0.0)
	s_m1.global_position = focal + Vector2(180.0, 0.0)
	s_m2.global_position = focal + Vector2(-180.0, 0.0)
	var pulled: int = wc.trigger_meeting_pull(focal)
	if pulled < 2 or s_m1.global_position.distance_to(focal) > 65.0 or float(rs.damage_by_source.get(&"S06_MEETING_PULL", 0.0)) <= 0.0:
		await _dispose_arena(arena)
		return "S06 拉群开会聚怪或伤害统计失败（pulled=%d dist=%.1f）" % [pulled, s_m1.global_position.distance_to(focal)]

	# 3. 隐藏双遗物融合：S03 名刀司命 + R14 熬夜护心丸 -> 《复活甲 · 彻底疯狂》
	lum.grant_relic_by_id(&"S03_DEATH_DEFY")
	lum.grant_relic_by_id(&"R14")
	if not player.has_revive_armor_fusion:
		await _dispose_arena(arena)
		return "同时持有 S03 与 R14 未激活隐藏融合《复活甲 · 彻底疯狂》"
	s_m1.global_position = player.global_position + Vector2(90.0, 0.0)
	var enemy_hp_before_blast: float = s_m1.current_hp
	player.current_hp = 12.0
	player.take_damage(999.0, &"enemy_slime")
	var revived_hp: float = player.current_hp
	var player_is_dead: bool = player.is_dead
	var expected_min_hp: float = player.max_hp * 0.28
	var enemy_hp_after_blast: float = s_m1.current_hp
	await _dispose_arena(arena)
	if player_is_dead or revived_hp < expected_min_hp or enemy_hp_after_blast >= enemy_hp_before_blast:
		return "隐藏融合复活甲未正确回血 30%% 或未震伤周围敌人（hp=%.1f / min=%.1f）" % [revived_hp, expected_min_hp]
	return ""

func _test_altar_opacity_recap_and_ecology() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var altar: GambleAltarScreen = arena.get_node("GambleAltarScreen") as GambleAltarScreen
	var result_ui: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen

	# 1. 赌命祭坛事件 -> 交互暂停 -> 签署血祭契约 -> 恢复战斗
	ev_dir.trigger_event(ArenaEventDirector.EventKind.GAMBLE_ALTAR)
	if ev_dir.get_active_event_kind() != ArenaEventDirector.EventKind.GAMBLE_ALTAR:
		await _dispose_arena(arena)
		return "ArenaEventDirector 未成功触发赌命祭坛事件"
	ev_dir.interact_gamble_altar()
	if not altar.is_open() or not TimeManager.is_paused():
		await _dispose_arena(arena)
		return "赌命祭坛打开后未正确暂停战斗时间"
	var hp_pre_pact: float = player.current_hp
	var signed: bool = altar.choose_pact(0)
	if not signed or altar.is_open() or TimeManager.is_paused() or player.current_hp >= hp_pre_pact:
		await _dispose_arena(arena)
		return "赌命祭坛血祭契约签署或恢复暂停失败"

	# 2. 我方特效透明度持久化设置（30%–100%）
	SaveManager.set_vfx_opacity(0.45, true)
	SaveManager.load_save()
	if not is_equal_approx(SaveManager.vfx_opacity, 0.45) or not is_equal_approx(VFXManager.player_vfx_opacity, 0.45):
		await _dispose_arena(arena)
		return "我方特效透明度未持久化或未同步至 VFXManager（save=%.2f vfx=%.2f）" % [SaveManager.vfx_opacity, VFXManager.player_vfx_opacity]

	# 3. 阵亡致死元凶复盘（清零血祭随机抽到名刀司命的概率干扰，确保必死触发复盘）
	player.set_death_defy_level(0)
	player.current_hp = 15.0
	player.take_damage(50.0, &"boss_nailong_stomp")
	var stats_txt: String = result_ui.get_stats_text()
	if not result_ui.is_open() or not stats_txt.contains("致死元凶") or not stats_txt.contains("奶龙"):
		await _dispose_arena(arena)
		return "阵亡结算界面未展示致死元凶复盘文本: %s" % stats_txt

	# 4. 三关差异化波次生态验证（Stage 1 保持经典，Stage 2 科技机房，Stage 3 奶龙梗怪）
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	wd.configure_stage_duration(180.0)
	var s1_w0: Array[StringName] = wd.get_wave_enemy_ids(0)
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	wd.configure_stage_duration(180.0)
	var s2_w0: Array[StringName] = wd.get_wave_enemy_ids(0)
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	wd.configure_stage_duration(180.0)
	var s3_w0: Array[StringName] = wd.get_wave_enemy_ids(0)
	await _dispose_arena(arena)

	if not s1_w0.has(&"slime") or not s2_w0.has(&"laser_drone") or not s3_w0.has(&"ppt_spinner"):
		return "三关差异化首波生态校验失败（S1=%s S2=%s S3=%s）" % [str(s1_w0), str(s2_w0), str(s3_w0)]
	return ""

func _test_stage3_rainforest_and_viewport_trees() -> String:
	# 1. 验证第一关默认隐藏雨林地板着色器
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var a1: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a1)
	var rf1: ColorRect = a1.get_node_or_null("RainforestFloorRect") as ColorRect
	var vf1: StageViewportFrameLayer = a1.get_node_or_null("StageViewportFrameLayer") as StageViewportFrameLayer
	var s1_rf_hidden: bool = (rf1 != null and not rf1.visible)
	var s1_vf_ok: bool = (vf1 != null and vf1.layer == StageViewportFrameLayer.FRAME_LAYER_INDEX and vf1.get_active_stage_id() == RunConfig.StageId.STAGE1_CYBER_OFFICE)
	await _dispose_arena(a1)
	if not s1_rf_hidden or not s1_vf_ok:
		return "一关雨林地板隐藏或视口前景层状态异常（rf_hidden=%s vf_ok=%s）" % [str(s1_rf_hidden), str(s1_vf_ok)]

	# 2. 验证第三关《奶龙热带雨林秘境》开启无缝雨林着色器 + 生态植被 + 玩家视角边框探出热带树冠与视差
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	var a3: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a3)
	var rf3: ColorRect = a3.get_node_or_null("RainforestFloorRect") as ColorRect
	var env3: StageEnvironmentLayer = a3.get_node_or_null("StageEnvironmentLayer") as StageEnvironmentLayer
	var vf3: StageViewportFrameLayer = a3.get_node_or_null("StageViewportFrameLayer") as StageViewportFrameLayer
	var p3: PlayerController = a3.get_node("Player") as PlayerController

	var shader_ok: bool = (rf3 != null and rf3.visible and rf3.material is ShaderMaterial)
	var eco_ok: bool = (env3 != null and env3.get_rainforest_prop_count() >= 50 and env3.get_border_canopy_count() >= 80)
	var canopy_ok: bool = (vf3 != null and vf3.layer == 18 and vf3.get_active_stage_id() == RunConfig.StageId.STAGE3_NAILONG_ARENA and vf3.get_canopy_element_count() >= 20)

	# 移动玩家跨越多个菱形格，验证热带雨林地板踩踏发光特效层 z_index 在生态层之上且产生多格足迹残影
	var fx3: Node2D = a3.get_node_or_null("FloorFxOverlay") as Node2D
	var fx3_z_ok: bool = (fx3 != null and fx3.z_index > StageEnvironmentLayer.LAYER_Z_INDEX)
	for step_p: Vector2 in [
		Vector2(120.0, 120.0),
		Vector2(210.0, 140.0),
		Vector2(300.0, 180.0),
		Vector2(380.0, 220.0),
	]:
		p3.global_position = step_p
		await get_tree().process_frame
	var trail_cells: int = int(a3.call(&"get_step_trail_count"))

	var wd3: WaveDirector = a3.get_node("WaveDirector") as WaveDirector
	var cap_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR")
	if not cap_dir.is_empty():
		RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
		a3.call(&"_apply_character_loadout")
		a3.call(&"_sync_hud_character_identity")
		p3.global_position = Vector2(380.0, 220.0)
		var b3: EnemyBase = wd3.force_spawn_boss()
		if b3 != null:
			b3.global_position = Vector2(80.0, 120.0)
		var warn3: BossWarningOverlay = a3.get_node_or_null("BossWarningOverlay") as BossWarningOverlay
		if warn3 != null:
			warn3.cancel()
		var cam3: CameraController = a3.get_node("CameraController") as CameraController
		cam3.set_follow_target(p3, true)
	for _i: int in range(2):
		vf3.step_frame(0.04)
		await get_tree().process_frame
	if not cap_dir.is_empty() and DisplayServer.get_name() != "headless":
		var img3: Image = get_viewport().get_texture().get_image()
		if img3 != null:
			img3.save_png(cap_dir.path_join("preview_stage3_rainforest.png"))
	p3.global_position = Vector2(520.0, -340.0)
	for _j: int in range(6):
		vf3.step_frame(0.08)
		await get_tree().process_frame
	var para: Vector2 = vf3.get_parallax_offset()
	var parallax_ok: bool = (para.x < -2.0 and para.y > 1.0)
	await _dispose_arena(a3)

	if not shader_ok:
		return "三关热带雨林地板着色器未激活或未绑定 ShaderMaterial"
	if not fx3_z_ok or trail_cells < 2:
		return "三关热带雨林地板踩踏特效层层级或足迹格数异常（z_ok=%s cells=%d）" % [str(fx3_z_ok), trail_cells]
	if not eco_ok:
		return "三关雨林地表生态植被或边界树冠数量不足"
	if not canopy_ok:
		return "三关玩家视角边框热带树前景层未挂载或树冠元素数量不足"
	if not parallax_ok:
		return "三关前景热带树视差位移未跟随玩家位置反向平滑更新: %s" % str(para)
	return ""

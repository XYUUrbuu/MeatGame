extends Node
## Stage 8 补缺与升级自动化验收套件（5 组用例）：
## 1. 新增 Boss 战 BGM、第三关雨林 BGM 与 S11–S18 专属音效 WAV 存在性及 AudioManager.play_stage_bgm() 切换恢复；
## 2. W03 满级 + R03 刷出 W03_EVO【赛博功德钟 · 物理大超度】，第 3 敲大钟震清普通敌弹、保留 Boss 弹、按上限回血与战报记账；
## 3. 新精英怪 EnemyElitePenguin【高雅企鹅 · 视察官】突刺预警、开伞正面减伤 50%、6 枚绅士弹幕、击杀掉赛博宝箱与图鉴计数；
## 4. WaveDirector 二/三关与无尽模式精英轮换刷新（高雅企鹅 + KPI 监工），一关维持 KPI 为主；
## 5. W03_EVO 与 R02/R03/R04/R07/R08 高清卡面 512×268 加载、素材1–3 清理校验与 CodexScreen 收录校验。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _W03_DATA: WeaponData = preload("res://data/weapons/res_wpn_w03_muyu.tres")
const _TMP_SAVE_PATH: String = "user://test_stage8_next_polish_tmp.json"
const _LOG_MODULE: String = "TestStage8NextPolish"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 8 补缺与升级自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Audio_Stage_Boss_BGM_And_S11_S18_SFX", _test_audio_stage_bgm_and_new_sfx)
	await _run_case("W03_Evo_Draft_GrandBell_ClearBullets_HealCap", _test_w03_evo_mechanics)
	await _run_case("ElitePenguin_States_Guard_Chest_Codex", _test_elite_penguin_combat_and_drop)
	await _run_case("WaveDirector_Elite_Rotation_By_Stage", _test_wave_director_elite_rotation)
	await _run_case("Card_Art_Backfill_Cleanup_And_Codex", _test_card_art_cleanup_and_codex)

	SaveManager.set_save_path(prev_path, true)
	if FileAccess.file_exists(_TMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_TMP_SAVE_PATH))
	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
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
	RunConfig.clear_heat_affixes()
	RunConfig.clear_gemini_contract()
	AudioManager.set_boss_bgm_mode(false)
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	EnemyBase.clear_spatial_grid_cache()
	var t0: int = Time.get_ticks_usec()
	var err: String = String(await fn.call())
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.1f ms)" % [label, elapsed_ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s (%.1f ms)" % [label, err, elapsed_ms])

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_audio_stage_bgm_and_new_sfx() -> String:
	var required_wavs: Array[String] = [
		"res://assets/audio/bgm/bgm_boss_battle.wav",
		"res://assets/audio/bgm/bgm_stage3_rainforest.wav",
		"res://assets/audio/sfx/sfx_skill_taunt_pull.wav",
		"res://assets/audio/sfx/sfx_skill_love_shield.wav",
		"res://assets/audio/sfx/sfx_skill_time_stop.wav",
		"res://assets/audio/sfx/sfx_skill_escape_smoke.wav",
		"res://assets/audio/sfx/sfx_skill_body_split.wav",
		"res://assets/audio/sfx/sfx_skill_frost_domain.wav",
		"res://assets/audio/sfx/sfx_skill_daipai_stomp.wav",
		"res://assets/audio/sfx/sfx_skill_stamp_erase.wav",
	]
	for p: String in required_wavs:
		var abs_p: String = ProjectSettings.globalize_path(p)
		if not FileAccess.file_exists(abs_p):
			return "缺失音频资产文件: %s" % p

	var sfx_ids: Array[StringName] = [
		&"sfx_skill_taunt_pull",
		&"sfx_skill_love_shield",
		&"sfx_skill_time_stop",
		&"sfx_skill_escape_smoke",
		&"sfx_skill_body_split",
		&"sfx_skill_frost_domain",
		&"sfx_skill_daipai_stomp",
		&"sfx_skill_stamp_erase",
	]
	for sid: StringName in sfx_ids:
		if not AudioManager.has_sfx(sid):
			return "AudioManager 未能解析新音效流: %s" % String(sid)
		AudioManager.play_sfx(sid, 0.05, 0.0, 0.05)

	var ok_s3: bool = AudioManager.play_stage_bgm(int(RunConfig.StageId.STAGE3_NAILONG_ARENA))
	var key_s3: String = AudioManager.get_current_bgm_key()
	AudioManager.set_boss_bgm_mode(true)
	var key_boss: String = AudioManager.get_current_bgm_key()
	AudioManager.set_boss_bgm_mode(false)
	var key_restored: String = AudioManager.get_current_bgm_key()

	if not ok_s3 or not key_s3.begins_with("bgm_stage3_rainforest"):
		return "第三关未切换至雨林 BGM（ok=%s key=%s）" % [str(ok_s3), key_s3]
	if not key_boss.begins_with("bgm_boss_"):
		return "Boss 战未切换至专属 Boss BGM（key=%s）" % key_boss
	if key_restored != key_s3:
		return "退出 Boss 战后未恢复第三关雨林 BGM（restored=%s != %s）" % [key_restored, key_s3]
	return ""

func _test_w03_evo_mechanics() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var hazards_root: Node = arena.get_node("HazardsContainer")
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 仅保留 W03 并升至满级 Lv.5 + 钥匙遗物 R03
	wc.clear_weapons()
	for _i: int in range(5):
		wc.upgrade_or_add_weapon(_W03_DATA)
	if not lum.grant_relic_by_id(&"R03"):
		await _dispose_node(arena)
		return "授予 R03 赛博念珠失败"

	var evolved_ids: Array[StringName] = []
	var on_evo: Callable = func(_old_id: StringName, new_id: StringName) -> void:
		evolved_ids.append(new_id)
	EventBus.weapon_evolved.connect(on_evo)

	# 触发升级并校验 4 选 1 刷出 W03_EVO
	lum.add_xp(LevelUpManager.get_required_xp(1) + 5)
	var choices: Array[LevelUpManager.DraftCard] = lum.get_current_choices()
	var evo_idx: int = -1
	for i: int in range(choices.size()):
		if choices[i].kind == LevelUpManager.CardKind.EVOLUTION and choices[i].id == &"W03_EVO":
			evo_idx = i
			break
	if evo_idx < 0:
		EventBus.weapon_evolved.disconnect(on_evo)
		await _dispose_node(arena)
		return "W03 Lv.5 + R03 时未刷出 W03_EVO 超进化票据卡"

	lum.apply_choice(evo_idx)
	EventBus.weapon_evolved.disconnect(on_evo)
	if not wc.is_weapon_evolved(&"W03_EVO") or not evolved_ids.has(&"W03_EVO"):
		await _dispose_node(arena)
		return "选中超进化卡后未成功进化为 W03_EVO"

	# 布置 12 只肉盾史莱姆 + 3 枚普通敌弹 + 1 枚 Boss 敌弹（验证清普通弹不误清 Boss 弹 + 单次回血上限 10 HP）
	player.max_hp = 100.0
	player.current_hp = 50.0
	for i: int in range(12):
		var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		slime.position = player.global_position + Vector2.from_angle(float(i) * (TAU / 12.0)) * 120.0
		enemies_root.add_child(slime)
		slime.max_hp = 2000.0
		slime.current_hp = 2000.0

	var normal_hazards: Array[HazardBase] = []
	for j: int in range(3):
		var hz: HazardBase = HazardBase.new()
		hz.global_position = player.global_position + Vector2(90.0 + float(j) * 20.0, 20.0)
		hazards_root.add_child(hz)
		hz.configure(false, 10.0, &"test_norm_bullet", Vector2.ZERO, 10.0, 8.0)
		normal_hazards.append(hz)

	var boss_hz: HazardBase = HazardBase.new()
	boss_hz.global_position = player.global_position + Vector2(-95.0, 10.0)
	hazards_root.add_child(boss_hz)
	boss_hz.configure(true, 18.0, &"test_boss_bullet", Vector2.ZERO, 12.0, 8.0)

	var grand_events: Array[Dictionary] = []
	wc.muyu_evo_grand_bell.connect(func(_o: Vector2, _r: float, hits: int, cleared: int, healed: float) -> void:
		grand_events.append({"hits": hits, "cleared": cleared, "healed": healed})
	)

	# 连续敲击 3 次：前 2 次常态双波段，第 3 次触发「功德圆满大钟震」
	wc.fire_weapon_now(&"W03_EVO", 0.99, 0.99)
	wc.fire_weapon_now(&"W03_EVO", 0.99, 0.99)
	if not grand_events.is_empty():
		await _dispose_node(arena)
		return "W03_EVO 前 2 敲不应提前触发大钟震"

	var hp_before_grand: float = player.current_hp
	wc.fire_weapon_now(&"W03_EVO", 0.99, 0.99)
	var hp_after_grand: float = player.current_hp
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var w03_evo_dps: float = float(rs.damage_by_source.get(&"W03_EVO", 0.0)) if rs != null else 0.0
	var boss_hz_alive: bool = is_instance_valid(boss_hz) and not boss_hz.is_queued_for_deletion()

	await _dispose_node(arena)
	if grand_events.size() != 1:
		return "W03_EVO 第 3 敲未触发功德圆满大钟震信号"
	var ev: Dictionary = grand_events[0]
	var cleared_cnt: int = int(ev.get("cleared", 0))
	var healed_amt: float = float(ev.get("healed", 0.0))
	if cleared_cnt < 3 or not boss_hz_alive:
		return "大钟震清弹逻辑异常（cleared=%d boss_hz_alive=%s）" % [cleared_cnt, str(boss_hz_alive)]
	if healed_amt <= 0.0 or healed_amt > 10.01 or (hp_after_grand - hp_before_grand) > 10.01:
		return "大钟震回血或上限控制异常（healed=%.2f hp_delta=%.2f）" % [healed_amt, hp_after_grand - hp_before_grand]
	if w03_evo_dps <= 0.0:
		return "RunState.damage_by_source 未正确记录 W03_EVO 独立伤害"
	return ""

func _test_elite_penguin_combat_and_drop() -> String:
	var p_tex: Texture2D = PlaceholderArtEnemiesExt.get_elite_penguin_texture()
	if p_tex == null or p_tex.get_width() < 128 or p_tex.get_height() < 128:
		return "高雅企鹅程序化兜底立绘未能正确生成"

	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var props_root: Node = arena.get_node("PropsContainer")
	wd.enabled = false

	var penguin: EnemyElitePenguin = wd.spawn_elite_penguin(player.global_position + Vector2(220.0, 0.0))
	if penguin == null:
		await _dispose_node(arena)
		return "WaveDirector.spawn_elite_penguin() 未能生成高雅企鹅"

	var saw_lunge_windup: bool = false
	var saw_lunging: bool = false
	var saw_guard: bool = false
	var guard_damage_tested: bool = false
	var guard_hp_lost: float = 0.0

	# 逐步推进状态机直至完整经历 伞剑突刺预警 -> 突刺 -> 追击 -> 开伞格挡（测正面减伤） -> 绅士扇形弹幕
	for _step: int in range(110):
		penguin.step_ai(0.08, [], true, 0.08)
		var st: EnemyElitePenguin.BehaviorState = penguin.get_state()
		if st == EnemyElitePenguin.BehaviorState.LUNGE_WINDUP:
			saw_lunge_windup = true
		elif st == EnemyElitePenguin.BehaviorState.LUNGING:
			saw_lunging = true
		elif st == EnemyElitePenguin.BehaviorState.UMBRELLA_GUARD:
			saw_guard = true
			if not guard_damage_tested:
				guard_damage_tested = true
				# 将主角放在企鹅正面方向测试开伞 50% 减伤
				player.global_position = penguin.global_position + penguin.locked_dir * 160.0
				var hp0: float = penguin.current_hp
				var ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 100.0, 0.0)
				DamagePipeline.process_damage(ctx, penguin, 0.99, 0.99)
				guard_hp_lost = hp0 - penguin.current_hp
		if saw_lunge_windup and saw_lunging and saw_guard and penguin.get_volley_count() >= 1:
			break

	var lunges: int = penguin.get_lunge_count()
	var volleys: int = penguin.get_volley_count()
	var mitigated: int = penguin.get_guard_mitigated_hits()

	# 击杀高雅企鹅：校验精英赛博宝箱掉落与图鉴击杀统计
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 99999.0, 0.0)
	DamagePipeline.process_damage(kill_ctx, penguin, 0.99, 0.99)
	var chests_found: int = 0
	for child: Node in props_root.get_children():
		if child is CyberChest:
			chests_found += 1
	var codex_kills: int = SaveManager.get_enemy_kill_count(&"elite_penguin")

	await _dispose_node(arena)
	if not saw_lunge_windup or not saw_lunging or lunges < 1:
		return "高雅企鹅伞剑突刺状态机未触发（windup=%s lunge=%s count=%d）" % [str(saw_lunge_windup), str(saw_lunging), lunges]
	if not saw_guard or volleys < 1:
		return "高雅企鹅开伞格挡与 6 枚绅士散射未触发（guard=%s volleys=%d）" % [str(saw_guard), volleys]
	if not guard_damage_tested or guard_hp_lost > 55.0 or guard_hp_lost < 45.0 or mitigated < 1:
		return "高雅企鹅开伞正面 50% 减伤未生效（lost=%.1f mitigated=%d）" % [guard_hp_lost, mitigated]
	if chests_found < 1 or codex_kills < 1:
		return "击杀高雅企鹅后未掉落赛博宝箱或未写入图鉴计数（chests=%d kills=%d）" % [chests_found, codex_kills]
	return ""

func _test_wave_director_elite_rotation() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 一关常规节点应固定刷新 KPI 监工
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	wd.reset()
	var s1_e1: EnemyData = wd._select_next_elite_data(false)
	var s1_e2: EnemyData = wd._select_next_elite_data(false)

	# 二关与三关应轮换刷新 高雅企鹅 与 KPI 监工
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	wd.reset()
	var s2_e1: EnemyData = wd._select_next_elite_data(false)
	var s2_e2: EnemyData = wd._select_next_elite_data(false)

	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	wd.reset()
	var s3_e1: EnemyData = wd._select_next_elite_data(false)
	var s3_e2: EnemyData = wd._select_next_elite_data(false)

	# 无尽模式同样轮换刷新
	var end_e1: EnemyData = wd._select_next_elite_data(true)
	var end_e2: EnemyData = wd._select_next_elite_data(true)

	await _dispose_node(arena)
	if s1_e1.id != &"elite_kpi" or s1_e2.id != &"elite_kpi":
		return "第一关精英轮换应以 KPI 监工为主"
	if s2_e1.id != &"elite_penguin" or s2_e2.id != &"elite_kpi":
		return "第二关未轮换刷新高雅企鹅与 KPI 监工（%s, %s）" % [String(s2_e1.id), String(s2_e2.id)]
	if s3_e1.id != &"elite_penguin" or s3_e2.id != &"elite_kpi":
		return "第三关未轮换刷新高雅企鹅与 KPI 监工（%s, %s）" % [String(s3_e1.id), String(s3_e2.id)]
	if end_e1.id != &"elite_penguin" or end_e2.id != &"elite_kpi":
		return "无尽模式未轮换刷新高雅企鹅与 KPI 监工（%s, %s）" % [String(end_e1.id), String(end_e2.id)]
	return ""

func _test_card_art_cleanup_and_codex() -> String:
	# 1. 临时残留文件应已清理
	for old_name: String in ["素材1.png", "素材2.png", "素材3.png"]:
		var abs_old: String = ProjectSettings.globalize_path("res://assets/art/cards/" + old_name)
		if FileAccess.file_exists(abs_old):
			return "临时残留卡面文件未删除: %s" % old_name

	# 2. W03_EVO + R02/R03/R04/R07/R08 全部具备 512×268 外置卡面
	for cid: StringName in [&"W03_EVO", &"R02", &"R03", &"R04", &"R07", &"R08"]:
		var tex: Texture2D = PlaceholderArt.resolve_card_art(cid, 2, null, null)
		if tex == null or tex.get_width() != 512 or tex.get_height() != 268:
			return "卡面 %s 未正确加载 512x268 高清外置图（w=%d h=%d）" % [
				String(cid),
				tex.get_width() if tex != null else -1,
				tex.get_height() if tex != null else -1,
			]

	# 3. CodexScreen 正确收录 W03_EVO（总 6 件武器，不恢复 W02_EVO/W04_EVO）与 elite_penguin
	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	codex.show_codex(CodexScreen.TabKind.WEAPONS)
	var weapon_cnt: int = codex.get_weapon_catalog_count()
	codex.select_tab(CodexScreen.TabKind.ENEMIES)
	var enemy_cnt: int = codex.get_displayed_entry_count()
	await _dispose_node(codex)

	if weapon_cnt < 6:
		return "CodexScreen 武器条目数应至少为 6（含 W01–W04 + W01_EVO + W03_EVO，不恢复 W02_EVO/W04_EVO），实际 %d" % weapon_cnt
	if enemy_cnt < 12:
		return "CodexScreen 怪物图鉴应包含高雅企鹅（>=12 项），实际 %d" % enemy_cnt
	return ""

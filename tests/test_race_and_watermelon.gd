extends Node
## 《你跑不过你信吗》（S23_CANT_OUTRUN_ME）竞速技能与《25秒切5西瓜》买瓜突发事件自动化验收套件（7 组用例）：
## 1. 新素材1卡面（512×268）与新素材2/3/4/5四张透明底抠图（384×384）尺寸与透明通道校验 + 临时源图清理；
## 2. S23《你跑不过你信吗》主角率先冲线 -> 永久移速 +10% 且持续不衰减；
## 3. S23《你跑不过你信吗》新素材2对手率先冲线 -> 10 秒短暂喘气减速 -15%（不永久毁档，10s 后恢复）；
## 4. 买瓜突发事件：新素材3开场 + 随机刷5个西瓜 + 25s内切完（武器与贴身双路径）-> 新素材4登场且永久攻击力 +10% + 额外金币；
## 5. 买瓜突发事件：25s超时未切完 -> 新素材5突袭扣除 15% 当前生命（绝不致死，最低保留 1 HP）+ 吐瓜皮弹飞周围小怪；
## 6. S23 在图鉴 CodexScreen、选卡卡片及不占自动绝技槽位逻辑的完整联动校验；
## 7. 买瓜结算抠图（胜利/超时）、老板查岗暴怒抠图与同类梗图特效停留时长及跟随主角回归校验。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_race_and_watermelon_tmp.json"
const _LOG_MODULE: String = "TestRaceAndWatermelon"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行《你跑不过你信吗》与《25秒切5西瓜》自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	_run_case("Assets_Card_512x268_And_Four_Cutouts_Valid", _test_assets_and_cleanup)
	_run_case("Skill_S23_Race_Win_Grants_Permanent_Plus10Pct_Speed", _test_race_win)
	_run_case("Skill_S23_Race_Lose_Applies_Temporary_10s_Slow", _test_race_lose)
	_run_case("Watermelon_Event_Win_Within_25s_Grants_Permanent_Plus10Pct_Attack_And_Gold", _test_watermelon_win)
	_run_case("Watermelon_Event_Timeout_25s_NonLethal_15Pct_CurrentHP_And_Knockback", _test_watermelon_timeout_fail)
	_run_case("Codex_And_Draft_Include_S23_Cant_Outrun_Me", _test_codex_and_draft_s23)
	_run_case("Event_End_Cameos_And_Meme_VFX_Lifetimes_Remain_Visible", _test_cameo_and_meme_vfx_lifetimes)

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
	RunConfig.clear_heat_affixes()
	RunConfig.clear_gemini_contract()
	TimeManager.reset()
	DamagePipeline.reset()
	var t0: int = Time.get_ticks_usec()
	var res_var: Variant = fn.call()
	var err: String = res_var as String if (res_var is String) else "测试函数运行时异常中止"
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

func _check_cutout_rgba(tex: Texture2D, label: String) -> String:
	if tex == null:
		return "%s 贴图为空" % label
	var img: Image = tex.get_image()
	if img == null or img.get_width() != 384 or img.get_height() != 384:
		return "%s 尺寸应为 384x384 (got %s)" % [label, str(img.get_size()) if img != null else "null"]
	var trans_cnt: int = 0
	var opaque_cnt: int = 0
	var total: int = 0
	for sy: int in range(0, 384, 8):
		for sx: int in range(0, 384, 8):
			total += 1
			var a: float = img.get_pixel(sx, sy).a
			if a < 0.08:
				trans_cnt += 1
			elif a > 0.80:
				opaque_cnt += 1
	var tr: float = float(trans_cnt) / float(maxi(total, 1))
	var op: float = float(opaque_cnt) / float(maxi(total, 1))
	if tr < 0.25 or op < 0.14:
		return "%s 透明分布异常 (trans=%.1f%%, opaque=%.1f%%)" % [label, tr * 100.0, op * 100.0]
	return ""

func _test_assets_and_cleanup() -> String:
	for i: int in range(1, 6):
		var raw_p: String = ProjectSettings.globalize_path("res://assets/art/cards/新素材%d.png" % i)
		if FileAccess.file_exists(raw_p):
			return "临时未清理原图残留: 新素材%d.png" % i

	var card_tex: Texture2D = PlaceholderArt.resolve_card_art(&"S23_CANT_OUTRUN_ME", 2, null, null)
	if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
		return "S23 选卡图尺寸应为 512x268 (got %dx%d)" % [
			card_tex.get_width() if card_tex != null else -1,
			card_tex.get_height() if card_tex != null else -1,
		]

	SkillRaceChallengeEntity.clear_texture_cache()
	var err_rival: String = _check_cutout_rgba(SkillRaceChallengeEntity.get_rival_cutout_texture(), "S23竞速对手新素材2")
	if not err_rival.is_empty():
		return err_rival

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var err_s: String = _check_cutout_rgba(ev_dir.get_watermelon_start_texture(), "买瓜开场新素材3")
	var err_w: String = _check_cutout_rgba(ev_dir.get_watermelon_win_texture(), "买瓜胜利新素材4")
	var err_a: String = _check_cutout_rgba(ev_dir.get_watermelon_attack_texture(), "买瓜攻击新素材5")
	arena.free()
	if not err_s.is_empty():
		return err_s
	if not err_w.is_empty():
		return err_w
	if not err_a.is_empty():
		return err_a
	return ""

func _test_race_win() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager

	var speed_before: float = player.get_effective_move_speed()
	var mult_before: float = player.get_permanent_speed_multiplier()
	var spawned_races: Array[SkillRaceChallengeEntity] = []
	lvl.race_challenge_spawned.connect(func(r: SkillRaceChallengeEntity) -> void: spawned_races.append(r))

	var stacks: int = lvl.grant_relic_by_id(&"S23_CANT_OUTRUN_ME")
	var race: SkillRaceChallengeEntity = lvl.get_active_race_challenge()
	if stacks != 1 or spawned_races.size() != 1 or race == null:
		arena.free()
		return "选择 S23《你跑不过你信吗》后未生成竞速挑战实体 (stacks=%d, sig=%d)" % [stacks, spawned_races.size()]

	var finish_pos: Vector2 = race.get_finish_position()
	var start_dist: float = player.global_position.distance_to(finish_pos)
	var rival_tex: Texture2D = race.get_rival_texture()
	if start_dist < 420.0 or rival_tex == null:
		arena.free()
		return "竞速终点距离或新素材2对手立绘异常 (dist=%.1f, tex=%s)" % [start_dist, str(rival_tex != null)]

	var finished_info: Dictionary = {"fired": false, "won": false, "delta": 0.0}
	race.race_finished.connect(func(won: bool, delta_r: float) -> void:
		finished_info["fired"] = true
		finished_info["won"] = won
		finished_info["delta"] = delta_r
	)

	# 步进过发令倒计时后让主角率先冲线
	for _i: int in range(12):
		race.step_race(0.10)
	player.global_position = finish_pos
	var settled: bool = race.step_race(0.05)

	var race_settled_flag: bool = race.is_settled()
	var race_won_flag: bool = race.did_player_win()
	var speed_after: float = player.get_effective_move_speed()
	var mult_after: float = player.get_permanent_speed_multiplier()
	# 再额外推进 5 秒战斗时间，验证 +10% 速度为永久生效不衰减
	for _j: int in range(50):
		player.step_simulation(0.10, Vector2.ZERO)
	var speed_later: float = player.get_effective_move_speed()
	arena.free()

	if not settled or not race_settled_flag or not race_won_flag:
		return "主角率先到达终点未判定胜利"
	if not bool(finished_info["fired"]) or not bool(finished_info["won"]) or not is_equal_approx(float(finished_info["delta"]), 0.10):
		return "竞速胜利信号参数异常 (%s)" % str(finished_info)
	if not is_equal_approx(mult_after, mult_before + 0.10) or absf(speed_after - speed_before * 1.10) > 0.25:
		return "竞速胜利未永久增加 10%% 移速 (mult: %.2f->%.2f, spd: %.1f->%.1f)" % [mult_before, mult_after, speed_before, speed_after]
	if absf(speed_later - speed_after) > 0.25:
		return "竞速胜利的 +10%% 移速未永久保持 (after=%.1f, later=%.1f)" % [speed_after, speed_later]
	return ""

func _test_race_lose() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lvl: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager

	var speed_before: float = player.get_effective_move_speed()
	var mult_before: float = player.get_permanent_speed_multiplier()
	lvl.grant_relic_by_id(&"S23_CANT_OUTRUN_ME")
	var race: SkillRaceChallengeEntity = lvl.get_active_race_challenge()
	if race == null:
		arena.free()
		return "未能生成竞速挑战实体"

	var finished_info: Dictionary = {"fired": false, "won": true, "delta": 0.0}
	race.race_finished.connect(func(won: bool, delta_r: float) -> void:
		finished_info["fired"] = true
		finished_info["won"] = won
		finished_info["delta"] = delta_r
	)

	# 主角原地不动，让新素材2对手一路狂奔冲过终点
	var settled: bool = false
	for _i: int in range(120):
		if race.step_race(0.10):
			settled = true
			break

	var race_settled_flag: bool = race.is_settled()
	var race_won_flag: bool = race.did_player_win()
	var speed_after: float = player.get_effective_move_speed()
	var mult_after: float = player.get_permanent_speed_multiplier()
	var slow_mult_immediate: float = player.slow_speed_multiplier
	# 推进 10.5 秒战斗时间，验证 10 秒短暂喘气减速自动完全恢复
	for _j: int in range(105):
		player.step_simulation(0.10, Vector2.ZERO)
	var speed_recovered: float = player.get_effective_move_speed()
	arena.free()

	if not settled or not race_settled_flag or race_won_flag:
		return "对手率先到达终点未判定主角落败"
	if not bool(finished_info["fired"]) or bool(finished_info["won"]) or not is_equal_approx(float(finished_info["delta"]), -0.15):
		return "竞速落败信号参数异常 (%s)" % str(finished_info)
	if not is_equal_approx(mult_after, mult_before):
		return "竞速落败不应永久扣减移速 (mult: %.2f->%.2f)" % [mult_before, mult_after]
	if slow_mult_immediate > 0.86 or absf(speed_after - speed_before * 0.85) > 0.35:
		return "竞速落败未施加 10s -15%% 短暂喘气减速 (slow_mult=%.2f, spd: %.1f->%.1f)" % [slow_mult_immediate, speed_before, speed_after]
	if absf(speed_recovered - speed_before) > 0.35:
		return "竞速落败的 10s 喘气减速未在到期后完全恢复 (before=%.1f, recovered=%.1f)" % [speed_before, speed_recovered]
	return ""

func _test_watermelon_win() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState

	var atk_before: float = wc.bonus_damage_multiplier
	var gold_before: int = rs.gold
	var completed_kinds: Array[int] = []
	ev_dir.event_completed.connect(func(k: ArenaEventDirector.EventKind, _s: String) -> void: completed_kinds.append(int(k)))

	var ok: bool = ev_dir.trigger_event(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)
	var melons: Array[WatermelonTarget] = ev_dir.get_watermelon_targets()
	var dur: float = ev_dir.get_active_event_time_left()
	var start_vfx: bool = ev_dir.was_watermelon_start_vfx_spawned()
	var banner_vis: bool = ev_dir.is_slide_banner_visible()
	var hud_txt: String = ev_dir.get_active_event_hud_text()

	if not ok or melons.size() != 5 or absf(dur - 25.0) > 0.1 or not start_vfx or not banner_vis:
		arena.free()
		return "买瓜突发事件初始化异常 (ok=%s, melons=%d, dur=%.1f, start_vfx=%s, banner=%s)" % [
			str(ok), melons.size(), dur, str(start_vfx), str(banner_vis)
		]

	# 前 4 个西瓜通过武器伤害管线切开，第 5 个通过主角贴脸掠过切开
	var hit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 25.0, 0.0)
	for i: int in range(4):
		if not melons[i].is_in_group(EnemyBase.ENEMY_GROUP):
			arena.free()
			return "西瓜 #%d 未注册到 EnemyBase.ENEMY_GROUP" % (i + 1)
		DamagePipeline.process_damage(hit_ctx, melons[i], 1.0, 1.0)
	player.global_position = melons[4].global_position
	ev_dir.step_events(0.10)

	var sliced_cnt: int = ev_dir.get_watermelons_sliced_count()
	var succeeded: bool = ev_dir.did_last_watermelon_succeed()
	var win_vfx: bool = ev_dir.was_watermelon_win_vfx_spawned()
	var atk_after: float = wc.bonus_damage_multiplier
	var gold_after: int = rs.gold
	var kind_after: ArenaEventDirector.EventKind = ev_dir.get_active_event_kind()
	arena.free()

	if not hud_txt.contains("西瓜"):
		return "买瓜突发 HUD 状态文案异常: %s" % hud_txt
	if sliced_cnt != 5 or not succeeded or not win_vfx or kind_after != ArenaEventDirector.EventKind.NONE:
		return "切完 5 西瓜结算异常 (sliced=%d, ok=%s, win_vfx=%s, kind=%d)" % [sliced_cnt, str(succeeded), str(win_vfx), int(kind_after)]
	if not completed_kinds.has(int(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)):
		return "切完 5 西瓜未发射 event_completed(WATERMELON_CHALLENGE)"
	if absf(atk_after - (atk_before + 0.10)) > 0.001:
		return "切完 5 西瓜未永久增加 +10%% 攻击力 (%.2f -> %.2f)" % [atk_before, atk_after]
	if gold_after < gold_before + ArenaEventDirector.WATERMELON_WIN_BONUS_GOLD:
		return "切完 5 西瓜未额外奖励金币 (gold: %d -> %d)" % [gold_before, gold_after]
	return ""

func _test_watermelon_timeout_fail() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D

	var slime_scene: PackedScene = load("res://scenes/enemies/enemy_slime.tscn") as PackedScene
	var near_slime: EnemyBase = slime_scene.instantiate() as EnemyBase
	near_slime.global_position = player.global_position + Vector2(110.0, 0.0)
	enemies_box.add_child(near_slime)

	player.current_hp = 80.0
	var hp_before: float = player.current_hp
	var atk_before: float = wc.bonus_damage_multiplier
	var expired_kinds: Array[int] = []
	ev_dir.event_expired.connect(func(k: ArenaEventDirector.EventKind) -> void: expired_kinds.append(int(k)))

	ev_dir.trigger_event(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)
	if absf(ev_dir.get_active_event_time_left() - 25.0) > 0.05:
		arena.free()
		return "买瓜突发时限应为 25.0 秒，实际为 %.2f 秒" % ev_dir.get_active_event_time_left()
	var melons: Array[WatermelonTarget] = ev_dir.get_watermelon_targets()
	# 故意只切 2 个西瓜，剩余 3 个放任 25 秒倒计时耗尽
	var hit_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 25.0, 0.0)
	DamagePipeline.process_damage(hit_ctx, melons[0], 1.0, 1.0)
	DamagePipeline.process_damage(hit_ctx, melons[1], 1.0, 1.0)

	for _i: int in range(52):
		ev_dir.step_events(0.50)

	var hp_after: float = player.current_hp
	var hp_lost: float = hp_before - hp_after
	var expected_loss: float = hp_before * 0.15
	var kb_len: float = near_slime.knockback_velocity.length()
	var atk_after: float = wc.bonus_damage_multiplier
	var succeeded: bool = ev_dir.did_last_watermelon_succeed()
	var attack_vfx: bool = ev_dir.was_watermelon_attack_vfx_spawned()
	var left_melons: int = ev_dir.get_watermelon_targets().size()
	var kind_after: ArenaEventDirector.EventKind = ev_dir.get_active_event_kind()

	# 额外验证残血（1.5 HP）吃 15% 当前生命惩罚绝不致死且最低保留 1.0 HP
	player.current_hp = 1.5
	player.apply_non_lethal_current_hp_penalty(0.15, &"watermelon_fail")
	var low_hp_survived: bool = (not player.is_dead) and player.current_hp >= 1.0
	arena.free()

	if succeeded or not attack_vfx or left_melons != 0 or kind_after != ArenaEventDirector.EventKind.NONE:
		return "买瓜超时惩罚状态异常 (ok=%s, atk_vfx=%s, left=%d, kind=%d)" % [str(succeeded), str(attack_vfx), left_melons, int(kind_after)]
	if not expired_kinds.has(int(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)):
		return "买瓜超时未发射 event_expired(WATERMELON_CHALLENGE)"
	if absf(hp_lost - expected_loss) > 0.5:
		return "买瓜超时未扣除 15%% 当前生命 (lost=%.1f, expected=%.1f, hp=%.1f->%.1f)" % [hp_lost, expected_loss, hp_before, hp_after]
	if kb_len < 120.0:
		return "买瓜超时未触发吐瓜皮弹飞周围小怪效果 (kb_len=%.1f)" % kb_len
	if not low_hp_survived:
		return "买瓜超时惩罚在残血时不应致死（最低保留 1 HP）"
	if absf(atk_after - atk_before) > 0.001:
		return "买瓜超时不应增加攻击力 (%.2f -> %.2f)" % [atk_before, atk_after]
	return ""

func _test_codex_and_draft_s23() -> String:
	if LevelUpManager.is_auto_skill_relic_id(&"S23_CANT_OUTRUN_ME"):
		return "S23《你跑不过你信吗》不应占用自动绝技 5 槽位配额"

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	var found_in_codex: bool = false
	for path: String in LevelUpManager.DEFAULT_RELIC_PATHS:
		if path.ends_with("res_relic_s23_cant_outrun_me.tres"):
			found_in_codex = true
			break
	var total_relics: int = codex.get_relic_catalog_count()
	codex.free()
	if not found_in_codex or total_relics < 35:
		return "图鉴未正确收录 S23《你跑不过你信吗》(found=%s, count=%d)" % [str(found_in_codex), total_relics]

	var res: Resource = ResourceLoader.load("res://data/relics/res_relic_s23_cant_outrun_me.tres")
	if not (res is RelicData):
		return "无法加载 res_relic_s23_cant_outrun_me.tres"
	var rd: RelicData = res as RelicData
	if rd.id != &"S23_CANT_OUTRUN_ME" or rd.display_name != "你跑不过你信吗":
		return "S23 资源名称或 ID 不匹配 (id=%s, name=%s)" % [String(rd.id), rd.display_name]

	# 验证 S10 / R02 / R03 / R04 / R07 最新改名与新高清西瓜精灵加载
	var expected_names: Dictionary = {
		"res://data/relics/res_relic_s10_cyber_dragon.tres": "野生狗奶",
		"res://data/relics/res_relic_r02_arc_coil.tres": "想吃电了",
		"res://data/relics/res_relic_r03_cyber_beads.tres": "功德+1",
		"res://data/relics/res_relic_r04_isekai_form.tres": "来异世界入口",
		"res://data/relics/res_relic_r07_red_scarf.tres": "我**妈",
	}
	for p_str: String in expected_names.keys():
		var r_loaded: Resource = ResourceLoader.load(p_str)
		if not (r_loaded is RelicData):
			return "无法加载资源: %s" % p_str
		var want_n: String = String(expected_names[p_str])
		if (r_loaded as RelicData).display_name != want_n:
			return "%s display_name 应为 %s (got %s)" % [p_str, want_n, (r_loaded as RelicData).display_name]

	WatermelonTarget.clear_texture_cache()
	var w_tex: Texture2D = WatermelonTarget.get_whole_texture()
	var h_tex: Texture2D = WatermelonTarget.get_half_texture()
	if w_tex == null or w_tex.get_width() != 256 or h_tex == null or h_tex.get_width() != 256:
		return "高清赛璐璐西瓜整瓜/半瓜精灵未正确加载"
	return ""

func _test_cameo_and_meme_vfx_lifetimes() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ev_dir: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector

	# 1. 买瓜超时失败抠图（新素材5）绝不能在 0.14s 秒删，且在 2.0s 时仍完整可见并持续跟随主角
	ev_dir.trigger_event(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)
	ev_dir.step_floating_cameos(3.0) # 先清掉开场新素材3，专注验证结束素材
	for _i: int in range(52):
		ev_dir.step_events(0.50)
	var fail_cameos: Array[Node2D] = ev_dir.get_active_floating_cameos()
	if fail_cameos.is_empty():
		arena.free()
		return "买瓜超时结束未生成跟随型 WatermelonFailAttackerVFX"
	var atk_node: Node2D = fail_cameos[0]
	var atk_visual: Node2D = atk_node.get_node_or_null("Visual") as Node2D
	ev_dir.step_floating_cameos(0.25)
	if not is_instance_valid(atk_node) or atk_node.is_queued_for_deletion():
		arena.free()
		return "买瓜超时抠图在 0.25s 时提前销毁（疑似 set_parallel 回归）"
	player.global_position = Vector2(360.0, -240.0)
	ev_dir.step_floating_cameos(1.75) # 累计 t = 2.00s
	if not is_instance_valid(atk_node) or atk_node.is_queued_for_deletion() or atk_visual == null or atk_visual.modulate.a < 0.95:
		arena.free()
		return "买瓜超时抠图在 2.00s 时不应提前消失或淡出"
	if atk_node.position.distance_to(player.global_position + Vector2(32.0, -118.0)) > 1.0:
		arena.free()
		return "买瓜超时抠图未跟随主角移动（pos=%s, player=%s）" % [str(atk_node.position), str(player.global_position)]
	ev_dir.step_floating_cameos(1.20) # 累计 t = 3.20s -> 应已退场清理
	if not ev_dir.get_active_floating_cameos().is_empty():
		arena.free()
		return "买瓜超时抠图在 3.20s 后未自动清理"

	# 2. 买瓜胜利抠图（新素材4）在 2.20s 时仍满不透明跟随主角，3.40s 后自动清理
	player.global_position = Vector2.ZERO
	ev_dir.trigger_event(ArenaEventDirector.EventKind.WATERMELON_CHALLENGE)
	ev_dir.step_floating_cameos(3.0)
	var melons: Array[WatermelonTarget] = ev_dir.get_watermelon_targets()
	for m: WatermelonTarget in melons:
		m.slice_now()
	var win_cameos: Array[Node2D] = ev_dir.get_active_floating_cameos()
	if win_cameos.is_empty():
		arena.free()
		return "买瓜胜利未生成跟随型 WatermelonCameoVFX"
	var win_node: Node2D = win_cameos[0]
	var win_visual: Node2D = win_node.get_node_or_null("Visual") as Node2D
	player.global_position = Vector2(-280.0, 190.0)
	ev_dir.step_floating_cameos(2.20)
	if not is_instance_valid(win_node) or win_node.is_queued_for_deletion() or win_visual == null or win_visual.modulate.a < 0.95:
		arena.free()
		return "买瓜胜利抠图在 2.20s 时不应提前消失或变透明"
	if win_node.position.distance_to(player.global_position + Vector2(0.0, -148.0)) > 1.0:
		arena.free()
		return "买瓜胜利抠图未跟随主角移动"
	ev_dir.step_floating_cameos(1.20)
	if not ev_dir.get_active_floating_cameos().is_empty():
		arena.free()
		return "买瓜胜利抠图在 3.40s 后未自动清理"

	# 3. 老板查岗抓包暴怒抠图（新素材2）在 2.00s 时仍满不透明跟随主角
	player.global_position = Vector2.ZERO
	ev_dir.trigger_event(ArenaEventDirector.EventKind.BOSS_INSPECTION)
	ev_dir.step_events(ArenaEventDirector.BOSS_WARN_SEC + 0.05)
	player.global_position = Vector2(95.0, 0.0)
	ev_dir.step_events(0.10)
	var boss_cameos: Array[Node2D] = ev_dir.get_active_floating_cameos()
	if boss_cameos.is_empty():
		arena.free()
		return "老板查岗抓包未生成跟随型 BossInspectionAngryCatchVFX"
	var boss_node: Node2D = boss_cameos[0]
	var boss_visual: Node2D = boss_node.get_node_or_null("Visual") as Node2D
	player.global_position = Vector2(260.0, 120.0)
	ev_dir.step_floating_cameos(2.00)
	if not is_instance_valid(boss_node) or boss_node.is_queued_for_deletion() or boss_visual == null or boss_visual.modulate.a < 0.95:
		arena.free()
		return "老板查岗暴怒抠图在 2.00s 时不应提前消失或淡出"
	if boss_node.position.distance_to(player.global_position + Vector2(0.0, -162.0)) > 1.0:
		arena.free()
		return "老板查岗暴怒抠图未跟随主角移动"

	# 4. 同类技能抠图、竞速结算与大字号长文本漫画飘字停留时长校验
	var long_pop: Node = VFXManager.spawn_comic_pop(Vector2.ZERO, "🍉 哈哈保熟! +10%攻 +35金!", Color.YELLOW, 34)
	var long_pop_dur: float = float(long_pop.get("duration")) if long_pop != null else 0.0
	arena.free()
	VFXManager.reset()

	if long_pop_dur < 1.50:
		return "大字号长文本漫画飘字停留时长过短（got %.2fs, expected >= 1.50s）" % long_pop_dur
	if SkillRaceChallengeEntity.SETTLE_HOLD_SEC < 2.20:
		return "S23 竞速结算停留时长过短（%.2fs）" % SkillRaceChallengeEntity.SETTLE_HOLD_SEC
	if SkillDaipaiEntity.TOTAL_DURATION_SEC < 1.80:
		return "S17 带派不老铁总停留时长过短（%.2fs）" % SkillDaipaiEntity.TOTAL_DURATION_SEC
	if SkillNoSuchPersonEntity.TOTAL_DURATION_SEC < 1.90:
		return "S18 查无此人总停留时长过短（%.2fs）" % SkillNoSuchPersonEntity.TOTAL_DURATION_SEC
	if SkillComeHereEntity.CARD_POP_DURATION_SEC < 1.40:
		return "S11 你过来啊抠图停留时长过短（%.2fs）" % SkillComeHereEntity.CARD_POP_DURATION_SEC
	if SkillLoveMyselfEntity.CARD_POP_DURATION_SEC < 1.70 or SkillRunAwayBroEntity.CARD_POP_DURATION_SEC < 1.70:
		return "S12/S14 抠图停留时长过短"
	if RelicGrinCatVFX.DURATION_SEC < 1.30:
		return "R19 咧嘴暴击猫停留时长过短（%.2fs）" % RelicGrinCatVFX.DURATION_SEC
	return ""

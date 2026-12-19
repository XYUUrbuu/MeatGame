extends Node
## W05/W05_EVO + S21 + S22 完整自动化验收套件（4 组核心用例）：
## 1. W05 连锁弹射次数、+12% 递增伤害、焦虑易伤施加，以及 W05 + R24 -> W05_EVO 进化与赛博钉钉网引爆；
## 2. S21 电子手铐主锚点锁定、-35% 减速、240px 软约束、真实伤害传导与严格防递归无死循环；
## 3. S22 疯狂星期四空投生成（单场上限 1 个）、金币 >= 50 扣费触发 4 类大奖、金币 < 50 触发穷鬼免单补偿；
## 4. 4 张卡面尺寸（512×268）、HUD 图标裁切、CodexScreen / SaveManager 图鉴收录与战报名称校验。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _W05_DATA: WeaponData = preload("res://data/weapons/res_wpn_w05_ding_chain.tres")
const _TMP_SAVE_PATH: String = "user://test_w05_s21_s22_tmp.json"
const _LOG_MODULE: String = "TestW05S21S22"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 W05 / W05_EVO / S21 / S22 自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("W05_Chain_Bounce_Scaling_Vuln_And_Evo_Web", _test_w05_and_evo)
	await _run_case("S21_Handcuff_Link_Slow_Restraint_NoRecursion", _test_s21_handcuff_link)
	await _run_case("S22_Crazy_Thursday_Airdrop_Paid_And_Freebie", _test_s22_crazy_thursday)
	await _run_case("Card_Art_512x268_And_Codex_SaveManager", _test_art_and_codex)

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

func _spawn_tanky_slime(container: Node, pos: Vector2, hp: float = 1200.0, is_boss: bool = false) -> EnemyBase:
	var eb: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	eb.position = pos
	eb.max_hp = hp
	eb.current_hp = hp
	eb.is_boss_enemy = is_boss
	container.add_child(eb)
	eb.max_hp = hp
	eb.current_hp = hp
	return eb

func _test_w05_and_evo() -> String:
	# 1. 校验 Lv.1~5 弹射次数 3/4/5/6/7 与冷却 1.85 -> 1.25
	var expected_bounces: Array[int] = [3, 4, 5, 6, 7]
	var expected_cds: Array[float] = [1.85, 1.70, 1.55, 1.40, 1.25]
	for lv: int in range(1, 6):
		var b: int = WeaponController.get_ding_chain_bounce_count(lv, false)
		var cd: float = WeaponController.get_ding_chain_base_cooldown(lv)
		if b != expected_bounces[lv - 1]:
			return "W05 Lv.%d 弹射次数错误: got %d, expect %d" % [lv, b, expected_bounces[lv - 1]]
		if absf(cd - expected_cds[lv - 1]) > 0.005:
			return "W05 Lv.%d 基础冷却错误: got %.2f, expect %.2f" % [lv, cd, expected_cds[lv - 1]]
	if WeaponController.get_ding_chain_bounce_count(5, true) != 9:
		return "W05_EVO 弹射次数应为 9"

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_box: Node = arena.get_node("EnemiesContainer")
	var rs: RunState = arena.call(&"get_run_state") as RunState

	wc.clear_weapons()
	wc.upgrade_or_add_weapon(_W05_DATA)

	var slimes: Array[EnemyBase] = []
	for i: int in range(5):
		var s: EnemyBase = _spawn_tanky_slime(enemies_box, player.global_position + Vector2(100.0 + float(i) * 90.0, 0.0), 2000.0)
		s.set_target(player)
		slimes.append(s)

	var spawned_chains: Array[WeaponDingChainEntity] = []
	var on_chain: Callable = func(ent: WeaponDingChainEntity) -> void:
		spawned_chains.append(ent)
	wc.ding_chain_spawned.connect(on_chain)

	var hit_damages: Array[float] = []
	var ok_fire: bool = wc.fire_weapon_now(&"W05", 1.0, 1.0)
	if not ok_fire or spawned_chains.is_empty():
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 未成功发射连锁气泡弹体"

	var chain_ent: WeaponDingChainEntity = spawned_chains[0]
	if absf(chain_ent.get_popup_duration_sec() - 0.60) > 0.005:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 右上角弹窗存续时长应为 0.6s，实际 %.2f" % chain_ent.get_popup_duration_sec()
	chain_ent.hit_recorded.connect(func(_t: Node2D, _bidx: int, dmg: float) -> void:
		hit_damages.append(dmg)
	)
	chain_ent.step_ding_chain(0.02)
	if chain_ent.get_active_popup_count() < 1:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 触发后未在敌人右上角生成弹窗"
	for _step: int in range(80):
		if not is_instance_valid(chain_ent):
			break
		chain_ent.step_ding_chain(0.04)
	await get_tree().process_frame

	# Lv.1 首次命中 + 3 次连环点名 = 4 次命中
	if hit_damages.size() != 4:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 Lv.1 预期 4 次命中（首发 + 3 弹射），实际 %d" % hit_damages.size()
	for i: int in range(1, hit_damages.size()):
		if hit_damages[i] <= hit_damages[i - 1] * 1.08:
			wc.ding_chain_spawned.disconnect(on_chain)
			await _dispose_node(arena)
			return "W05 弹射伤害未按 +12%% 递增: %s" % str(hit_damages)
	if slimes[0].get_vulnerability_multiplier() < 1.14 or slimes[0].get_vulnerability_remaining() <= 0.0:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 命中未施加 2.5s +15%% 焦虑易伤"
	if float(rs.damage_by_source.get(&"W05", 0.0)) <= 0.0:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "RunState.damage_by_source 未记录 W05 输出"

	# 2. 升满 Lv.5 + 持有 R24 -> 进化为 W05_EVO 并验收赛博钉钉网引爆
	for _u: int in range(4):
		wc.upgrade_or_add_weapon(_W05_DATA)
	if wc.get_weapon_level(&"W05") != 5:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 未能升至 Lv.5"
	lum.grant_relic_by_id(&"R24")
	var choices: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var evo_card: LevelUpManager.DraftCard = null
	for c: LevelUpManager.DraftCard in choices:
		if c.id == &"W05_EVO" and c.kind == LevelUpManager.CardKind.EVOLUTION:
			evo_card = c
			break
	if evo_card == null:
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 Lv.5 + R24 未刷出 W05_EVO 超武进化卡"

	var evolved: bool = wc.evolve_weapon(&"W05", _W05_DATA.evolved_weapon_data)
	if not evolved or not wc.is_weapon_evolved(&"W05"):
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05 超进化执行失败"

	spawned_chains.clear()
	wc.fire_weapon_now(&"W05_EVO", 1.0, 1.0)
	if spawned_chains.is_empty():
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05_EVO 未发射超武弹体"

	var evo_ent: WeaponDingChainEntity = spawned_chains[0]
	var detonate_res: Dictionary = {"hits": 0, "dmg": 0.0}
	evo_ent.web_detonated.connect(func(h: int, d: float) -> void:
		detonate_res["hits"] = h
		detonate_res["dmg"] = d
	)
	# 先步进完成弹射进入钉钉网状态
	for _s1: int in range(80):
		if not is_instance_valid(evo_ent) or evo_ent.is_web_active():
			break
		evo_ent.step_ding_chain(0.03)
	if not is_instance_valid(evo_ent) or not evo_ent.is_web_active():
		wc.ding_chain_spawned.disconnect(on_chain)
		await _dispose_node(arena)
		return "W05_EVO 弹射结束后未进入赛博钉钉网持续态"

	# 步进 2.7s 触发全网引爆并完成退场
	for _s2: int in range(80):
		if not is_instance_valid(evo_ent):
			break
		evo_ent.step_ding_chain(0.05)
	await get_tree().process_frame

	wc.ding_chain_spawned.disconnect(on_chain)
	var detonate_hits: int = int(detonate_res["hits"])
	var detonate_dmg: float = float(detonate_res["dmg"])
	if detonate_hits <= 0 or detonate_dmg <= 0.0:
		await _dispose_node(arena)
		return "W05_EVO 赛博钉钉网引爆未命中或未造成伤害 (hits=%d, dmg=%.1f)" % [detonate_hits, detonate_dmg]
	if float(rs.damage_by_source.get(&"W05_EVO", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "RunState.damage_by_source 未记录 W05_EVO 输出"

	# 3. 回归测试：击杀低血量敌人后继续推进 0.6s 弹窗不报错、不访问已释放对象
	var fragile_a: EnemyBase = _spawn_tanky_slime(enemies_box, player.global_position + Vector2(110.0, -40.0), 1.0)
	var fragile_b: EnemyBase = _spawn_tanky_slime(enemies_box, player.global_position + Vector2(160.0, 40.0), 1.0)
	fragile_a.set_target(player)
	fragile_b.set_target(player)
	spawned_chains.clear()
	wc.ding_chain_spawned.connect(on_chain)
	wc.fire_weapon_now(&"W05_EVO", 1.0, 1.0)
	wc.ding_chain_spawned.disconnect(on_chain)
	if not spawned_chains.is_empty():
		var kill_ent: WeaponDingChainEntity = spawned_chains[0]
		for _kf: int in range(30):
			if not is_instance_valid(kill_ent):
				break
			kill_ent.step_ding_chain(0.05)
			await get_tree().process_frame

	await _dispose_node(arena)
	return ""

func _test_s21_handcuff_link() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_box: Node = arena.get_node("EnemiesContainer")
	var rs: RunState = arena.call(&"get_run_state") as RunState

	lum.grant_relic_by_id(&"S21_HANDCUFF_LINK")
	if absf(wc.get_handcuff_link_cooldown() - 14.0) > 0.05 or wc.get_handcuff_link_max_linked() != 4 or absf(wc.get_handcuff_link_transfer_ratio() - 0.25) > 0.005:
		await _dispose_node(arena)
		return "S21 Lv.1 数值参数不匹配"
	lum.grant_relic_by_id(&"S21_HANDCUFF_LINK")
	lum.grant_relic_by_id(&"S21_HANDCUFF_LINK")
	if absf(wc.get_handcuff_link_cooldown() - 11.0) > 0.05 or wc.get_handcuff_link_max_linked() != 6 or absf(wc.get_handcuff_link_transfer_ratio() - 0.40) > 0.005:
		await _dispose_node(arena)
		return "S21 Lv.3 数值参数不匹配"

	var anchor: EnemyBase = _spawn_tanky_slime(enemies_box, player.global_position + Vector2(180.0, 0.0), 4000.0, true)
	var linked_a: EnemyBase = _spawn_tanky_slime(enemies_box, anchor.global_position + Vector2(120.0, 0.0), 2000.0, false)
	var linked_far: EnemyBase = _spawn_tanky_slime(enemies_box, anchor.global_position + Vector2(360.0, 0.0), 2000.0, false)

	var ent: SkillHandcuffLinkEntity = wc.trigger_handcuff_link_cast()
	if ent == null:
		await _dispose_node(arena)
		return "S21 触发失败"
	if ent.get_anchor() != anchor:
		await _dispose_node(arena)
		return "S21 未优先锁定 Boss/精英为主锚点"
	if ent.get_tethered_count() != 3:
		await _dispose_node(arena)
		return "S21 预期拴住 3 名目标（含锚点），实际 %d" % ent.get_tethered_count()

	var far_dist_before: float = anchor.global_position.distance_to(linked_far.global_position)
	for _i: int in range(6):
		ent.step_handcuff_link(0.05)
	var far_dist_after: float = anchor.global_position.distance_to(linked_far.global_position)
	if far_dist_after >= far_dist_before - 10.0:
		await _dispose_node(arena)
		return "S21 240px 软约束未将超距非 Boss 目标拉回 (before=%.1f, after=%.1f)" % [far_dist_before, far_dist_after]
	if linked_a.get_effective_speed_multiplier() > 0.66 or anchor.get_effective_speed_multiplier() > 0.66:
		await _dispose_node(arena)
		return "S21 未对被拴目标施加 -35%% 减速"

	# 对主锚点造成 100 点主攻击伤害，验证 40% 真实传导且严格无递归
	var hp_a_before: float = linked_a.current_hp
	var hp_far_before: float = linked_far.current_hp
	var primary_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 100.0, 0.0, 1.5, true)
	DamagePipeline.process_damage(primary_ctx, anchor, 1.0, 1.0)

	var loss_a: float = hp_a_before - linked_a.current_hp
	var loss_far: float = hp_far_before - linked_far.current_hp
	if absf(loss_a - 40.0) > 0.5 or absf(loss_far - 40.0) > 0.5:
		await _dispose_node(arena)
		return "S21 Lv.3 40%% 真实传导伤害异常 (loss_a=%.2f, loss_far=%.2f)" % [loss_a, loss_far]
	if ent.get_transfer_event_count() != 1:
		await _dispose_node(arena)
		return "S21 发生了二次递归传导！(transfer_events=%d)" % ent.get_transfer_event_count()
	if float(rs.damage_by_source.get(&"S21_HANDCUFF_LINK", 0.0)) < 79.0:
		await _dispose_node(arena)
		return "RunState.damage_by_source 未正确记录 S21_HANDCUFF_LINK 传导伤害"

	# 步进到期销毁，确保零孤儿节点
	for _k: int in range(60):
		if not is_instance_valid(ent):
			break
		ent.step_handcuff_link(0.10)
	await get_tree().process_frame
	await _dispose_node(arena)
	return ""

func _test_s22_crazy_thursday() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_box: Node = arena.get_node("EnemiesContainer")
	var rs: RunState = arena.call(&"get_run_state") as RunState

	lum.grant_relic_by_id(&"S22_CRAZY_THURSDAY")
	if absf(wc.get_crazy_thursday_cooldown() - 20.0) > 0.05 or wc.get_crazy_thursday_meteor_count() != 12 or absf(wc.get_crazy_thursday_shield_amount() - 30.0) > 0.1:
		await _dispose_node(arena)
		return "S22 Lv.1 参数不匹配"
	lum.grant_relic_by_id(&"S22_CRAZY_THURSDAY")
	lum.grant_relic_by_id(&"S22_CRAZY_THURSDAY")
	if absf(wc.get_crazy_thursday_cooldown() - 16.0) > 0.05 or wc.get_crazy_thursday_meteor_count() != 20 or absf(wc.get_crazy_thursday_shield_amount() - 60.0) > 0.1:
		await _dispose_node(arena)
		return "S22 Lv.3 参数不匹配"

	var slime: EnemyBase = _spawn_tanky_slime(enemies_box, player.global_position + Vector2(120.0, 0.0), 3000.0)
	slime.set_target(player)

	# 1. 空投生成与单场最多 1 个校验 + 奖励 0（炸鸡流星雨）
	rs.gold = 120
	var crate1: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(260.0, 0.0))
	if crate1 == null:
		await _dispose_node(arena)
		return "S22 空投箱生成失败"
	if wc.trigger_crazy_thursday_airdrop() != null:
		await _dispose_node(arena)
		return "S22 场上已有空投箱时不应重复生成第 2 个"

	crate1.trigger_pickup(SkillCrazyThursdayEntity.RewardKind.CHICKEN_METEOR)
	if rs.gold != 70:
		await _dispose_node(arena)
		return "S22 金币 >= 50 拾取后应扣除 50 金币，实际剩余 %d" % rs.gold
	for _m: int in range(40):
		if not is_instance_valid(crate1):
			break
		crate1.step_crazy_thursday(0.10)
	await get_tree().process_frame
	if float(rs.damage_by_source.get(&"S22_CRAZY_THURSDAY", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S22 炸鸡流星雨未计入 S22_CRAZY_THURSDAY DPS"

	# 2. 奖励 1（全家桶续命）
	rs.gold = 60
	player.current_hp = player.max_hp * 0.40
	var hp_before: float = player.current_hp
	var crate2: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(260.0, 0.0))
	crate2.trigger_pickup(SkillCrazyThursdayEntity.RewardKind.BUCKET_HEAL)
	if rs.gold != 10 or player.current_hp <= hp_before + player.max_hp * 0.30 or player.get_temp_shield_hp() < 55.0:
		await _dispose_node(arena)
		return "S22 全家桶续命未正确回血与赋予护盾"
	for _c2: int in range(10):
		if not is_instance_valid(crate2):
			break
		crate2.step_crazy_thursday(0.10)
	await get_tree().process_frame

	# 3. 奖励 2（疯狂暴击时刻）
	rs.gold = 60
	var crate3: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(260.0, 0.0))
	crate3.trigger_pickup(SkillCrazyThursdayEntity.RewardKind.CRAZY_CRIT)
	if player.get_temp_crit_bonus() < 0.59 or wc.get_temp_attack_speed_cooldown_multiplier() > 0.81:
		await _dispose_node(arena)
		return "S22 疯狂暴击时刻未正确赋予 +60%% 暴击率与 +25%% 攻速"
	for _c3: int in range(10):
		if not is_instance_valid(crate3):
			break
		crate3.step_crazy_thursday(0.10)
	await get_tree().process_frame

	# 4. 奖励 3（白嫖盲盒）
	rs.gold = 60
	var relics_before: int = rs.relics.size()
	var crate4: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(260.0, 0.0))
	crate4.trigger_pickup(SkillCrazyThursdayEntity.RewardKind.FREE_RELIC)
	if rs.relics.size() <= relics_before:
		await _dispose_node(arena)
		return "S22 白嫖盲盒未发放新普通遗物"
	for _c4: int in range(10):
		if not is_instance_valid(crate4):
			break
		crate4.step_crazy_thursday(0.10)
	await get_tree().process_frame

	# 5. 金币 < 50 触发穷鬼免单安慰爆炸 + 掉落 25 金币
	rs.gold = 30
	var slime_hp_before: float = slime.current_hp
	var crate5: SkillCrazyThursdayEntity = wc.trigger_crazy_thursday_airdrop(player.global_position + Vector2(30.0, 0.0))
	crate5.step_crazy_thursday(0.05)
	if crate5.get_triggered_reward() != SkillCrazyThursdayEntity.RewardKind.CONSOLATION_FREEBIE:
		await _dispose_node(arena)
		return "S22 金币 < 50 触碰未触发穷鬼免单"
	if rs.gold != 55:
		await _dispose_node(arena)
		return "S22 穷鬼免单应不扣金币并掉落 25 金币（预期 55，实际 %d）" % rs.gold
	if slime.current_hp >= slime_hp_before:
		await _dispose_node(arena)
		return "S22 穷鬼免单安慰爆炸未对附近敌人造成伤害"
	for _c5: int in range(10):
		if not is_instance_valid(crate5):
			break
		crate5.step_crazy_thursday(0.10)
	await get_tree().process_frame

	await _dispose_node(arena)
	return ""

func _test_art_and_codex() -> String:
	PlaceholderArt.clear_drop_in_cache()
	var ids: Array[StringName] = [&"W05", &"W05_EVO", &"S21_HANDCUFF_LINK", &"S22_CRAZY_THURSDAY"]
	for id: StringName in ids:
		var path: String = PlaceholderArt.find_drop_in_card_path(id)
		if path.is_empty():
			return "缺失卡面素材文件: %s" % String(id)
		var tex: Texture2D = PlaceholderArt.resolve_card_art(id, 3)
		if tex == null or tex.get_width() != 512 or tex.get_height() != 268:
			return "卡面 %s 尺寸异常: got %dx%d, expect 512x268" % [
				String(id),
				tex.get_width() if tex != null else -1,
				tex.get_height() if tex != null else -1,
			]
		var icon: Texture2D = PlaceholderArt.resolve_item_icon(id, 3)
		if icon == null or icon.get_width() != 64 or icon.get_height() != 64:
			return "HUD 图标裁切 %s 异常" % String(id)

	var ding_vfx: Texture2D = WeaponDingChainEntity.get_ding_vfx_texture()
	if ding_vfx == null or ding_vfx.get_width() <= 0 or ding_vfx.get_height() <= 0:
		return "W05 攻击特效抠图 vfx_w05_ding_chain.png 加载失败"

	# 图鉴收录与 SaveManager 发现记录校验
	SaveManager.record_discovered_weapon(&"W05", false)
	SaveManager.record_discovered_weapon(&"W05_EVO", false)
	SaveManager.record_discovered_relic(&"S21_HANDCUFF_LINK", false)
	SaveManager.record_discovered_relic(&"S22_CRAZY_THURSDAY", false)
	if not SaveManager.is_weapon_discovered(&"W05") or not SaveManager.is_weapon_discovered(&"W05_EVO"):
		return "SaveManager 未正确记录 W05 / W05_EVO 发现状态"
	if not SaveManager.is_relic_discovered(&"S21_HANDCUFF_LINK") or not SaveManager.is_relic_discovered(&"S22_CRAZY_THURSDAY"):
		return "SaveManager 未正确记录 S21 / S22 发现状态"

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	codex.show_codex(CodexScreen.TabKind.WEAPONS)
	var w_cnt: int = codex.get_weapon_catalog_count()
	codex.select_tab(CodexScreen.TabKind.RELICS)
	var r_cnt: int = codex.get_relic_catalog_count()
	await _dispose_node(codex)

	if w_cnt != 8:
		return "CodexScreen 武器条目数应为 8（W01–W05 + W01_EVO + W03_EVO + W05_EVO），实际 %d" % w_cnt
	if r_cnt < 34:
		return "CodexScreen 遗物与绝技条目数应包含 S21 与 S22（>=34），实际 %d" % r_cnt
	if LevelUpManager.DEFAULT_RELIC_PATHS.has("res://data/relics/res_relic_s07_"):
		return "严禁重新引入已移除的 S07–S09"
	return ""

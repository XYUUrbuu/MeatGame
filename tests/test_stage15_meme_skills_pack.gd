extends Node
## Stage 15 新一代 9 大爆梗自动绝技（S26–S34）完整自动化验收套件（6 组用例）：
## 1. 9 张 512×268 卡面 + 9 张 384×384 透明抠图预热 + CodexScreen 图鉴收录；
## 2. S26 嘎子偷狗（穿透撞击 + 顺手偷金币 + 爆经验球）& S27 难办掀桌（碾压击退 + 清扫普通敌弹）；
## 3. S28 熊大绷住（3s 临时护盾 + 结束范围爆破）& S29 厕所口罩嘉豪（领域电音减速伤害 + 圈内暴击增益）；
## 4. S30 中国人能飞（腾空移速/攻速增幅 + 多发走廊音爆）& S31 老叟戏顽童（棋局聚怪 + 易伤 + Lv.3 二连劫杀）；
## 5. S32 MJ特效（挂丝空降蛛网减速）& S33 肥嘟嘟（充气砸地易伤爆金 + Lv.3 回弹）& S34 周潇齐回头（深度缓速 + 必定暴击遗憾爆裂）；
## 6. AutoSkillDirector HUD 冷却快照、自动绝技槽位约束、战报中文名映射与零泄漏清理。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _CODEX_SCENE: PackedScene = preload("res://scenes/ui/codex_screen.tscn")
const _TMP_SAVE_PATH: String = "user://test_stage15_meme_pack_tmp.json"
const _LOG_MODULE: String = "TestStage15MemePack"

const _NEW_SKILL_IDS: Array[StringName] = [
	&"S26_GAZI_STEAL_DOG",
	&"S27_FLIP_TABLE",
	&"S28_XIONGDA_HOLD",
	&"S29_JIAHAO_MASK",
	&"S30_CHINESE_CAN_FLY",
	&"S31_CHUYING_GO",
	&"S32_MJ_SPIDER_DROP",
	&"S33_FAT_COURAGE",
	&"S34_ZHOUXIAOQI_LOOKBACK",
]

const _NEW_VFX_PATHS: Array[String] = [
	"res://assets/art/vfx_s26_gazi.png",
	"res://assets/art/vfx_s27_flip_table.png",
	"res://assets/art/vfx_s28_xiongda.png",
	"res://assets/art/vfx_s29_jiahao.png",
	"res://assets/art/vfx_s30_fly.png",
	"res://assets/art/vfx_s31_chuying.png",
	"res://assets/art/vfx_s32_mj.png",
	"res://assets/art/vfx_s33_feidudu.png",
	"res://assets/art/vfx_s34_zhouxiaoqi.png",
]

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Stage 15 九大爆梗绝技（S26–S34）自动化验收 ==========")
	var prev_path: String = SaveManager.get_save_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_case("Art_512x268_Cards_And_Prewarmed_Transparent_VFX", _test_art_and_codex)
	await _run_case("S26_Gazi_And_S27_FlipTable_Mechanics", _test_s26_s27)
	await _run_case("S28_Xiongda_And_S29_Jiahao_Mechanics", _test_s28_s29)
	await _run_case("S30_ChineseCanFly_And_S31_ChuyingGo_Mechanics", _test_s30_s31)
	await _run_case("S32_MjSpider_S33_FatCourage_S34_Zhouxiaoqi_Mechanics", _test_s32_s33_s34)
	await _run_case("AutoSkillDirector_HUD_Snapshots_SlotCap_And_Cleanup", _test_hud_slots_and_cleanup)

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

func _spawn_tanky_slime(container: Node, pos: Vector2, hp: float = 1500.0) -> EnemyBase:
	var eb: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	eb.position = pos
	eb.max_hp = hp
	eb.current_hp = hp
	container.add_child(eb)
	eb.max_hp = hp
	eb.current_hp = hp
	return eb

func _test_art_and_codex() -> String:
	PlaceholderArt.prewarm_common_textures()
	for sid: StringName in _NEW_SKILL_IDS:
		var card_tex: Texture2D = PlaceholderArt.resolve_card_art(sid, 2, null, null)
		if card_tex == null or card_tex.get_width() != 512 or card_tex.get_height() != 268:
			return "卡面 %s 尺寸异常 (%dx%d)" % [String(sid), card_tex.get_width() if card_tex != null else 0, card_tex.get_height() if card_tex != null else 0]
		var icon_tex: Texture2D = PlaceholderArt.resolve_item_icon(sid, 2, null)
		if icon_tex == null or icon_tex.get_width() <= 0:
			return "HUD 图标 %s 加载失败" % String(sid)

	for vp: String in _NEW_VFX_PATHS:
		var vtex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(vp)
		if vtex == null or vtex.get_width() != 384 or vtex.get_height() != 384:
			return "预热抠图 %s 加载或尺寸异常" % vp
		var img: Image = vtex.get_image()
		if img == null or img.is_empty():
			return "预热抠图 %s 无法提取像素" % vp
		if img.is_compressed():
			img = img.duplicate() as Image
			img.decompress()
		var transparent_px: int = 0
		var opaque_px: int = 0
		for y: int in range(0, img.get_height(), 8):
			for x: int in range(0, img.get_width(), 8):
				var a: float = img.get_pixel(x, y).a
				if a < 0.08:
					transparent_px += 1
				elif a > 0.85:
					opaque_px += 1
		if transparent_px < 100 or opaque_px < 100:
			return "抠图 %s 透明通道不健康 (transparent=%d, opaque=%d)" % [vp, transparent_px, opaque_px]

	var codex: CodexScreen = _CODEX_SCENE.instantiate() as CodexScreen
	add_child(codex)
	await get_tree().process_frame
	var skill_cnt: int = codex.get_skill_catalog_count()
	await _dispose_node(codex)
	if skill_cnt < 26:
		return "CodexScreen 绝技图鉴数量不足，预期 >= 26（含新增 S26–S34），实际 %d" % skill_cnt
	return ""

func _test_s26_s27() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var hazards_root: Node = arena.get_node("HazardsContainer")

	var e1: EnemyBase = _spawn_tanky_slime(enemies_root, player.global_position + Vector2(120.0, 0.0), 1500.0)
	var e2: EnemyBase = _spawn_tanky_slime(enemies_root, player.global_position + Vector2(240.0, 12.0), 1500.0)
	EnemyBase.clear_spatial_grid_cache()

	# S26 嘎子偷狗 Lv.5
	for _i: int in range(5):
		lum.grant_relic_by_id(&"S26_GAZI_STEAL_DOG")
	if wc.get_gazi_level() != 5:
		await _dispose_node(arena)
		return "S26 嘎子偷狗升至 Lv.5 失败 (lv=%d)" % wc.get_gazi_level()
	var gold_before: int = rs.gold
	var gazi: SkillGaziStealDogEntity = wc.trigger_gazi_cast(Vector2.RIGHT)
	if gazi == null:
		await _dispose_node(arena)
		return "S26 触发返回 null"
	for _step: int in range(28):
		if not is_instance_valid(gazi):
			break
		if gazi.step_gazi(0.05):
			break
	var gazi_hits: int = gazi.get_hit_count()
	var gazi_gold: int = gazi.get_stolen_gold()
	var gazi_orbs: int = gazi.get_bonus_orb_count()
	var gazi_dps: float = float(rs.damage_by_source.get(&"S26_GAZI_STEAL_DOG", 0.0))
	if gazi_hits < 2 or gazi_gold <= 0 or rs.gold <= gold_before or gazi_orbs < 2 or gazi_dps <= 0.0:
		await _dispose_node(arena)
		return "S26 穿透/偷金/掉球异常 (hits=%d, gold=%d, orbs=%d, dps=%.1f)" % [gazi_hits, gazi_gold, gazi_orbs, gazi_dps]

	# S27 难办掀桌 + 清普通敌弹
	for _j: int in range(3):
		lum.grant_relic_by_id(&"S27_FLIP_TABLE")
	var bullet: HazardBase = HazardBase.new()
	bullet.is_boss = false
	bullet.is_contact_hazard = false
	bullet.monitorable = true
	bullet.global_position = player.global_position + Vector2(180.0, 0.0)
	hazards_root.add_child(bullet)
	var flip: SkillFlipTableEntity = wc.trigger_flip_table_cast(Vector2.RIGHT)
	if flip == null:
		await _dispose_node(arena)
		return "S27 触发返回 null"
	for _step2: int in range(30):
		if not is_instance_valid(flip):
			break
		if flip.step_flip_table(0.05):
			break
	var flip_hits: int = flip.get_hit_count()
	var flip_cleared: int = flip.get_cleared_bullet_count()
	var flip_dps: float = float(rs.damage_by_source.get(&"S27_FLIP_TABLE", 0.0))
	if flip_hits < 1 or flip_cleared < 1 or flip_dps <= 0.0:
		await _dispose_node(arena)
		return "S27 掀桌碾压或清弹异常 (hits=%d, cleared=%d, dps=%.1f)" % [flip_hits, flip_cleared, flip_dps]

	if not is_instance_valid(e1) or not is_instance_valid(e2):
		await _dispose_node(arena)
		return "测试木桩意外销毁"
	await _dispose_node(arena)
	return ""

func _test_s28_s29() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	var e1: EnemyBase = _spawn_tanky_slime(enemies_root, player.global_position + Vector2(95.0, 0.0), 1500.0)
	EnemyBase.clear_spatial_grid_cache()

	# S28 熊大绷住
	lum.grant_relic_by_id(&"S28_XIONGDA_HOLD")
	var bear: SkillXiongdaHoldEntity = wc.trigger_xiongda_cast()
	if bear == null or player.get_temp_shield_hp() < 15.0:
		await _dispose_node(arena)
		return "S28 熊大未赋予临时护盾 (shield=%.1f)" % player.get_temp_shield_hp()
	for _s: int in range(36):
		if not is_instance_valid(bear):
			break
		if bear.step_xiongda(0.10):
			break
	if not bear.has_detonated() or bear.get_hit_count() < 1 or float(rs.damage_by_source.get(&"S28_XIONGDA_HOLD", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S28 熊大结束爆破未生效 (det=%s, hits=%d)" % [str(bear.has_detonated()), bear.get_hit_count()]

	# S29 厕所口罩嘉豪
	lum.grant_relic_by_id(&"S29_JIAHAO_MASK")
	var jia: SkillJiahaoMaskEntity = wc.trigger_jiahao_cast(player.global_position)
	if jia == null:
		await _dispose_node(arena)
		return "S29 嘉豪领域触发失败"
	for _s2: int in range(12):
		if not is_instance_valid(jia):
			break
		jia.step_jiahao(0.15)
	var crit_boost: float = player.get_temp_crit_bonus()
	var jia_hits: int = jia.get_total_hits()
	var jia_dps: float = float(rs.damage_by_source.get(&"S29_JIAHAO_MASK", 0.0))
	if not jia.did_buff_player() or crit_boost < 0.15 or jia_hits < 1 or jia_dps <= 0.0:
		await _dispose_node(arena)
		return "S29 嘉豪领域伤害或暴击增益异常 (crit=%.2f, hits=%d, dps=%.1f)" % [crit_boost, jia_hits, jia_dps]

	if not is_instance_valid(e1):
		await _dispose_node(arena)
		return "测试木桩意外销毁"
	await _dispose_node(arena)
	return ""

func _test_s30_s31() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	var e1: EnemyBase = _spawn_tanky_slime(enemies_root, player.global_position + Vector2(150.0, 0.0), 1500.0)
	EnemyBase.clear_spatial_grid_cache()

	# S30 中国人能飞
	lum.grant_relic_by_id(&"S30_CHINESE_CAN_FLY")
	var fly: SkillChineseCanFlyEntity = wc.trigger_chinese_can_fly_cast(Vector2.RIGHT)
	if fly == null:
		await _dispose_node(arena)
		return "S30 中国人能飞触发失败"
	if wc.get_temp_attack_speed_cooldown_multiplier() >= 0.99:
		await _dispose_node(arena)
		return "S30 未施加腾空攻速增幅"
	for _s: int in range(30):
		if not is_instance_valid(fly):
			break
		if fly.step_fly(0.05):
			break
	if fly.get_blasts_fired() < 4 or fly.get_total_hits() < 1 or float(rs.damage_by_source.get(&"S30_CHINESE_CAN_FLY", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S30 音爆走廊触发异常 (blasts=%d, hits=%d)" % [fly.get_blasts_fired(), fly.get_total_hits()]

	# S31 老叟戏顽童 Lv.3 (验证聚怪 + 易伤 + 二连劫杀)
	for _i: int in range(3):
		lum.grant_relic_by_id(&"S31_CHUYING_GO")
	var go_center: Vector2 = player.global_position + Vector2(100.0, 0.0)
	e1.global_position = go_center + Vector2(120.0, 0.0)
	EnemyBase.clear_spatial_grid_cache()
	var dist_before: float = e1.global_position.distance_to(go_center)
	var go_ent: SkillChuyingGoEntity = wc.trigger_chuying_cast(go_center)
	if go_ent == null:
		await _dispose_node(arena)
		return "S31 老叟戏顽童触发失败"
	for _s2: int in range(24):
		if not is_instance_valid(go_ent):
			break
		if go_ent.step_go_board(0.05):
			break
	var dist_after: float = e1.global_position.distance_to(go_center)
	if not go_ent.has_snapped() or not go_ent.has_followup_snapped() or dist_after >= dist_before or e1.get_vulnerability_multiplier() < 1.15:
		await _dispose_node(arena)
		return "S31 棋局聚怪/二连/易伤异常 (snap=%s, fol=%s, d=%.1f->%.1f, vuln=%.2f)" % [str(go_ent.has_snapped()), str(go_ent.has_followup_snapped()), dist_before, dist_after, e1.get_vulnerability_multiplier()]

	await _dispose_node(arena)
	return ""

func _test_s32_s33_s34() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false
	var enemies_root: Node = arena.get_node("EnemiesContainer")

	var e1: EnemyBase = _spawn_tanky_slime(enemies_root, player.global_position + Vector2(130.0, 0.0), 2500.0)
	EnemyBase.clear_spatial_grid_cache()

	# S32 MJ 特效
	lum.grant_relic_by_id(&"S32_MJ_SPIDER_DROP")
	var pts: Array[Vector2] = [e1.global_position, e1.global_position + Vector2(120.0, 0.0), e1.global_position + Vector2(-120.0, 0.0)]
	var mj: SkillMjSpiderDropEntity = wc.trigger_mj_spider_cast(pts)
	if mj == null:
		await _dispose_node(arena)
		return "S32 MJ特效触发失败"
	for _s: int in range(18):
		if not is_instance_valid(mj):
			break
		mj.step_mj_drop(0.06)
	if not mj.has_landed() or mj.get_total_hits() < 1 or mj.get_slowed_count() < 1 or float(rs.damage_by_source.get(&"S32_MJ_SPIDER_DROP", 0.0)) <= 0.0:
		await _dispose_node(arena)
		return "S32 MJ特效砸击或蛛网减速异常 (land=%s, hits=%d, slow=%d)" % [str(mj.has_landed()), mj.get_total_hits(), mj.get_slowed_count()]

	# S33 你的胆子真是肥嘟嘟的 Lv.3 (验证砸地 + 回弹 + 爆金)
	for _i: int in range(3):
		lum.grant_relic_by_id(&"S33_FAT_COURAGE")
	var gold_before: int = rs.gold
	var fat: SkillFatCourageEntity = wc.trigger_fat_courage_cast(e1.global_position)
	if fat == null:
		await _dispose_node(arena)
		return "S33 肥嘟嘟触发失败"
	for _s2: int in range(20):
		if not is_instance_valid(fat):
			break
		fat.step_fat_courage(0.05)
	if not fat.has_slammed() or not fat.has_bounce_slammed() or fat.get_bonus_gold_earned() <= 0 or rs.gold <= gold_before:
		await _dispose_node(arena)
		return "S33 肥嘟嘟砸地/回弹/爆金异常 (slam=%s, bnc=%s, gold=%d)" % [str(fat.has_slammed()), str(fat.has_bounce_slammed()), fat.get_bonus_gold_earned()]

	# S34 周潇齐回头 (验证深度缓速 + 必定暴击)
	var crit_seen: Array[bool] = [false]
	var crit_cb: Callable = func(_t: Node2D, ctx: AttackContext, _is_super: bool) -> void:
		if ctx != null and ctx.source_id == &"S34_ZHOUXIAOQI_LOOKBACK":
			crit_seen[0] = true
	EventBus.crit_triggered.connect(crit_cb)
	lum.grant_relic_by_id(&"S34_ZHOUXIAOQI_LOOKBACK")
	e1.global_position = player.global_position + Vector2(120.0, 0.0)
	EnemyBase.clear_spatial_grid_cache()
	var zxq: SkillZhouxiaoqiLookbackEntity = wc.trigger_zhouxiaoqi_cast()
	if zxq == null:
		EventBus.crit_triggered.disconnect(crit_cb)
		await _dispose_node(arena)
		return "S34 周潇齐回头触发失败"
	for _s3: int in range(16):
		if not is_instance_valid(zxq):
			break
		zxq.step_lookback(0.05)
	EventBus.crit_triggered.disconnect(crit_cb)
	if not zxq.has_bursted() or zxq.get_slowed_count() < 1 or zxq.get_hit_count() < 1 or not crit_seen[0]:
		await _dispose_node(arena)
		return "S34 周潇齐缓速或必定暴击异常 (burst=%s, slow=%d, hits=%d, crit=%s)" % [str(zxq.has_bursted()), zxq.get_slowed_count(), zxq.get_hit_count(), str(crit_seen[0])]

	await _dispose_node(arena)
	return ""

func _test_hud_slots_and_cleanup() -> String:
	for sid: StringName in _NEW_SKILL_IDS:
		if not LevelUpManager.is_auto_skill_relic_id(sid):
			return "%s 应归类为自动绝技以受槽位上限约束" % String(sid)

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	for sid: StringName in _NEW_SKILL_IDS:
		lum.grant_relic_by_id(sid)
	var snaps: Array[Dictionary] = wc.get_auto_skill_hud_snapshots()
	var seen: Dictionary = {}
	for snap: Dictionary in snaps:
		seen[snap.get("id", &"")] = true
	for sid: StringName in _NEW_SKILL_IDS:
		if not seen.has(sid):
			await _dispose_node(arena)
			return "HUD 冷却快照缺少 %s" % String(sid)
	if wc.auto_skill_director.get_owned_auto_skill_count() != 9:
		await _dispose_node(arena)
		return "get_owned_auto_skill_count 预期 9，实际 %d" % wc.auto_skill_director.get_owned_auto_skill_count()

	# 回归验收：1) PlayerProjectile 发射后保持 monitoring=false（免物理广相开销）；2) 错峰调度公平轮转不饿死后排 S26–S34
	var test_proj: PlayerProjectile = PlayerProjectile.new()
	add_child(test_proj)
	var test_ctx: AttackContext = DamagePipeline.create_primary_context(&"W02", 12.0, 0.0, 1.5, true)
	test_proj.launch(PlayerProjectile.Mode.KEYCAP, Vector2.ZERO, Vector2.RIGHT, 500.0, 300.0, 10.0, 0, 0.0, Color.CYAN, test_ctx)
	var proj_monitoring_after_launch: bool = test_proj.monitoring
	test_proj.queue_free()
	if proj_monitoring_after_launch:
		await _dispose_node(arena)
		return "PlayerProjectile.launch() 意外开启 monitoring=true，会引发弹幕物理广相性能退化"

	wc.reset_progression()
	var wd_rr: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd_rr.enabled = false
	var enemies_root_rr: Node = arena.get_node("EnemiesContainer")
	var dummy_rr: EnemyBase = _spawn_tanky_slime(enemies_root_rr, Vector2(180.0, 0.0), 5000.0)
	var rr_list: Array[Node2D] = [dummy_rr]
	lum.grant_relic_by_id(&"S05_SUPER_PIE")
	lum.grant_relic_by_id(&"S26_GAZI_STEAL_DOG")
	var gazi_fired_rr: Array[bool] = [false]
	var rr_cb: Callable = func(_ent: SkillGaziStealDogEntity) -> void:
		gazi_fired_rr[0] = true
	wc.auto_skill_director.gazi_spawned.connect(rr_cb)
	wc.auto_skill_director.step_auto_skills(0.35, rr_list)
	wc.auto_skill_director.step_auto_skills(AutoSkillDirector.AUTO_SKILL_STAGGER_SEC + 0.05, rr_list)
	wc.auto_skill_director.gazi_spawned.disconnect(rr_cb)
	if not gazi_fired_rr[0]:
		await _dispose_node(arena)
		return "AutoSkillDirector 公平轮转失效：后排 S26 被前排技能持续饿死"

	wc.reset_progression()
	if wc.auto_skill_director.get_owned_auto_skill_count() != 0:
		await _dispose_node(arena)
		return "reset_progression 后自动绝技未清零"

	# 验证结算面板 DPS 名称全部本地化（不回退为原始英文 ID）
	var rs_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	for sid: StringName in _NEW_SKILL_IDS:
		var formatted: String = String(rs_screen.call(&"_resolve_source_display_name", sid))
		if formatted == String(sid) or formatted.is_empty():
			await _dispose_node(arena)
			return "RunResultScreen 缺少 %s 中文战报名称" % String(sid)

	await _dispose_node(arena)
	return ""

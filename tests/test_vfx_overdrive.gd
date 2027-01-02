extends Node
## 次时代赛博特效大升级（VFX Overdrive）自动化验收与 Vulkan 视觉验收套件（5 组用例）：
## 1. 全屏冲击后处理 Shader（RGB 色差分离脉冲 / 空间折射冲击波环 / 高光闪帧 / Fever 四角燃边）激活与平滑衰减归零；
## 2. 暴击/超暴击十字星芒耀斑与斜贯空间裂斩痕（_ImpactCrossFlareNode）池化借还零泄漏；
## 3. 敌人击杀几何霓虹碎片爆散与精英/Boss 金色升华光柱（_KillShatterNode）及 Boss 破防全屏冲击联动；
## 4. 觉醒奥义终结《次元万剑斩裂阵》（spawn_ultimate_slash_storm）全屏 14 道空间裂斩触发与池化回收；
## 5. 全特效同屏实机集成（升级太刀 Shader / 马赫激波卡车 / 光环爆发阵 / 分叉闪电链 / Fever 燃边，含 Vulkan 截图）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _LOG_MODULE: String = "TestVfxOverdrive"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行次时代赛博特效大升级（VFX Overdrive）验证 ==========")
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	await _run_case("Screen_Impact_Shader_Chroma_Shockwave_Fever", _test_screen_impact_shader)
	await _run_case("Crit_CrossFlare_And_SuperCrit_SlashScar", _test_crit_cross_flare)
	await _run_case("Kill_Shatter_And_Boss_Stagger_Shockwave", _test_kill_shatter_and_stagger)
	await _run_case("Ultimate_Dimension_Slash_Storm_And_Pool", _test_ultimate_slash_storm)
	await _run_case("Reworked_Three_Ultimates_Pool_Follow_And_Prewarm", _test_reworked_ultimates_pool_follow_and_prewarm)
	await _run_case("Full_VFX_Overdrive_Arena_Showcase", _test_full_arena_showcase)

	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	VFXManager.set_player_vfx_opacity(1.0)
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.clear_heat_affixes()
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

func _dispose_arena(arena: Node) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_screen_impact_shader() -> String:
	VFXManager.trigger_chromatic_pulse(0.018, 0.20)
	VFXManager.trigger_screen_shockwave(Vector2.ZERO, 0.055, 0.32)
	VFXManager.trigger_screen_flash(0.24, 0.12)
	VFXManager.set_fever_glow_active(true)

	var ca_peak: float = VFXManager.get_chroma_strength()
	var sw_peak: float = VFXManager.get_shockwave_alpha()
	VFXManager.step_vfx(0.40)
	var fever_on: float = VFXManager.get_fever_glow()
	var ca_after: float = VFXManager.get_chroma_strength()
	var sw_after: float = VFXManager.get_shockwave_alpha()

	VFXManager.set_fever_glow_active(false)
	VFXManager.step_vfx(0.50)
	var fever_off: float = VFXManager.get_fever_glow()

	if ca_peak <= 0.01 or sw_peak <= 0.5:
		return "全屏色差脉冲或空间冲击波未激活（ca=%.4f sw=%.2f）" % [ca_peak, sw_peak]
	if ca_after > 0.0005 or sw_after > 0.001:
		return "全屏冲击后处理结束后未平滑归零（ca=%.4f sw=%.4f）" % [ca_after, sw_after]
	if fever_on < 0.7 or fever_off > 0.01:
		return "Fever 四角霓虹燃边平滑升起/归零异常（on=%.2f off=%.2f）" % [fever_on, fever_off]
	return ""

func _test_crit_cross_flare() -> String:
	var dummy: Node2D = Node2D.new()
	dummy.position = Vector2(120.0, -40.0)
	add_child(dummy)

	var ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 80.0, 1.50, 2.0, true)
	EventBus.crit_triggered.emit(dummy, ctx, true)
	var active_flares: int = PoolManager.get_active_count(&"impact_cross_flare")
	var ca_triggered: float = VFXManager.get_chroma_strength()
	dummy.queue_free()
	VFXManager.reset()
	var after_reset: int = PoolManager.get_active_count(&"impact_cross_flare")

	if active_flares < 1 or ca_triggered <= 0.005:
		return "超暴击未自动触发十字星芒裂斩痕与色差脉冲（flares=%d ca=%.4f）" % [active_flares, ca_triggered]
	if after_reset != 0:
		return "reset 后十字星芒对象池未清零（active=%d）" % after_reset
	return ""

func _test_kill_shatter_and_stagger() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var boss: EnemyBase = wd.force_spawn_boss()
	if boss == null:
		await _dispose_arena(arena)
		return "未能生成 Boss 验证破防全屏冲击波"
	var warn: BossWarningOverlay = arena.get_node_or_null("BossWarningOverlay") as BossWarningOverlay
	if warn != null:
		warn.cancel()

	# 1. 打满 Boss 失衡槽，验证破防触发全屏冲击波与十字裂斩
	var broke: bool = boss.add_stagger_damage(9999.0)
	var stagger_sw: float = VFXManager.get_shockwave_alpha()
	var stagger_flares: int = PoolManager.get_active_count(&"impact_cross_flare")

	# 2. 击杀小怪触发霓虹碎片爆散
	var enemies_root: Node = arena.get_node("EnemiesContainer")
	var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	slime.position = Vector2(150.0, 0.0)
	enemies_root.add_child(slime)
	var kill_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 999.0, 0.0)
	DamagePipeline.process_damage(kill_ctx, slime, 1.0, 1.0)
	var shatters: int = PoolManager.get_active_count(&"kill_shatter")

	await _dispose_arena(arena)

	if not broke or stagger_sw <= 0.5 or stagger_flares < 1:
		return "Boss 破防未触发空间冲击波或十字裂斩耀斑（broke=%s sw=%.2f flares=%d）" % [str(broke), stagger_sw, stagger_flares]
	if shatters < 1:
		return "敌人击杀未生成霓虹碎片爆散节点（shatters=%d）" % shatters
	return ""

func _test_ultimate_slash_storm() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	ult.add_energy(100.0)
	var cast_ok: bool = ult.try_cast_ultimate()
	ult.finish_cutin_now()

	var centipedes: int = PoolManager.get_active_count(&"ult_centipede_dance")
	var ca: float = VFXManager.get_chroma_strength()
	# 步进蝴蝶忍百足蛇腹演出越过 0.60s 触发紫藤花毒印同步引爆冲击波
	var dance_node: Node = null
	for pool_box: Node in PoolManager.get_children():
		for sub: Node in pool_box.get_children():
			if sub is UltShinobuVFX and (sub as Node2D).visible:
				dance_node = sub
				break
	if dance_node != null:
		for _step: int in range(16):
			dance_node.call(&"_process", 0.045)
	var sw: float = VFXManager.get_shockwave_alpha()

	# 同时验证旧版 spawn_ultimate_slash_storm 对象池接口依然完整可用
	VFXManager.spawn_ultimate_slash_storm(Vector2.ZERO, 520.0)
	var storms: int = PoolManager.get_active_count(&"ult_slash_storm")
	await _dispose_arena(arena)

	if not cast_ok or dance_node == null or centipedes < 1 or storms < 1 or sw <= 0.5 or ca <= 0.01:
		return "觉醒奥义百足蛇腹/斩裂阵与全屏冲击波校验失败（cast=%s centipedes=%d storms=%d sw=%.2f ca=%.4f）" % [
			str(cast_ok), centipedes, storms, sw, ca
		]
	return ""

func _test_reworked_ultimates_pool_follow_and_prewarm() -> String:
	PlaceholderArt.prewarm_common_textures()
	for p: String in PlaceholderArt.PREWARM_ULTIMATE_VFX_PATHS:
		if PlaceholderArt.get_prewarmed_vfx_texture(p) == null:
			return "重做奥义贴图预热失败: %s" % p

	var anchor_target: Node2D = Node2D.new()
	anchor_target.global_position = Vector2(120.0, -60.0)
	add_child(anchor_target)

	var s_node: Node = VFXManager.spawn_ultimate_centipede_dance(anchor_target.global_position, [], [], anchor_target)
	var h_node: Node = VFXManager.spawn_ultimate_lotus_domain(anchor_target.global_position, 640.0, 0.4, anchor_target)
	var j_node: Node = VFXManager.spawn_ultimate_tiger_flurry(anchor_target.global_position, 620.0, -0.5, anchor_target)
	var b_node: Node = VFXManager.spawn_ultimate_guitar_sweep(anchor_target.global_position, 0.0, 520.0, anchor_target)

	var move_delta: Vector2 = Vector2(160.0, 85.0)
	anchor_target.global_position += move_delta
	var types_ok: bool = (
		s_node is UltShinobuVFX
		and h_node is UltHoshinoHorusVFX
		and j_node is UltJufufuTigerVFX
		and b_node != null
	)
	var s_anchor: Vector2 = (s_node as UltShinobuVFX).get_finisher_anchor_local() if s_node is UltShinobuVFX else Vector2.ZERO
	var h_anchor: Vector2 = (h_node as UltHoshinoHorusVFX).get_anchor_local() if h_node is UltHoshinoHorusVFX else Vector2.ZERO
	var j_anchor: Vector2 = (j_node as UltJufufuTigerVFX).get_anchor_local() if j_node is UltJufufuTigerVFX else Vector2.ZERO
	var anchors_ok: bool = (
		s_anchor.distance_to(move_delta) < 1.0
		and h_anchor.distance_to(move_delta) < 1.0
		and j_anchor.distance_to(move_delta) < 1.0
	)
	var active_before_reset: int = (
		PoolManager.get_active_count(&"ult_centipede_dance")
		+ PoolManager.get_active_count(&"ult_lotus_domain")
		+ PoolManager.get_active_count(&"ult_tiger_flurry")
		+ PoolManager.get_active_count(&"ult_guitar_sweep")
	)

	VFXManager.reset()
	anchor_target.queue_free()
	var active_after_reset: int = (
		PoolManager.get_active_count(&"ult_centipede_dance")
		+ PoolManager.get_active_count(&"ult_lotus_domain")
		+ PoolManager.get_active_count(&"ult_tiger_flurry")
		+ PoolManager.get_active_count(&"ult_guitar_sweep")
	)

	if not types_ok or active_before_reset != 4:
		return "四大奥义池化节点类型或激活数量异常 (types_ok=%s, active=%d)" % [str(types_ok), active_before_reset]
	if not anchors_ok:
		return "三大重做奥义跟随锚点追踪失败 (s=%s, h=%s, j=%s, expect=%s)" % [
			str(s_anchor), str(h_anchor), str(j_anchor), str(move_delta)
		]
	if active_after_reset != 0:
		return "VFXManager.reset() 后奥义池未清零 (remain=%d)" % active_after_reset
	return ""

func _test_full_arena_showcase() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var fever: FeverSystem = arena.get_node_or_null("FeverSystem") as FeverSystem
	var cam: CameraController = arena.get_node("CameraController") as CameraController
	cam.set_follow_target(player, true)

	var center: Vector2 = player.global_position
	# 同时演示全线升级后的华丽特效：Fever 燃边 + 次元万剑斩裂阵 + 升级太刀弧光 + 马赫激波卡车 + 六芒星法阵 + 十字裂斩 + 霓虹碎片爆散 + 空间冲击波！
	if fever != null:
		fever.add_heat(100.0)
	VFXManager.step_vfx(0.32)
	VFXManager.spawn_ultimate_slash_storm(center, 540.0)
	VFXManager.spawn_slash_arc(center + Vector2(36.0, -10.0), -0.25, 165.0, 1.0, 0.35)
	VFXManager.spawn_aura_pulse(center + Vector2(-180.0, 75.0), 175.0, Color(1.75, 1.95, 0.42, 1.0), Color(0.34, 1.95, 1.85, 1.0), 0.55)
	VFXManager.spawn_impact_cross_flare(center + Vector2(210.0, -70.0), Color(2.15, 0.42, 0.52, 1.0), 1.65, true)
	VFXManager.spawn_kill_shatter(center + Vector2(-210.0, -85.0), Color(1.95, 1.58, 0.30, 1.0), true)
	VFXManager.spawn_graze_ring(center + Vector2(150.0, 95.0))
	# 发射超音速马赫激波大运卡车 + 暴击新月剑气
	var truck_node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
	if truck_node is PlayerProjectile:
		var truck: PlayerProjectile = truck_node as PlayerProjectile
		truck.launch(
			PlayerProjectile.Mode.TRUCK,
			center + Vector2(-260.0, 155.0),
			Vector2.RIGHT,
			760.0,
			1200.0,
			56.0,
			99,
			200.0,
			Color(0.32, 1.85, 2.25, 1.0),
			DamagePipeline.create_primary_context(&"S24_DAYUN_TRUCK", 90.0)
		)
		truck.step_projectile(0.18, [], true)
	var wave_node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
	if wave_node is PlayerProjectile:
		var wave: PlayerProjectile = wave_node as PlayerProjectile
		wave.launch(
			PlayerProjectile.Mode.SWORD_WAVE,
			center + Vector2(75.0, -135.0),
			Vector2(0.85, -0.35).normalized(),
			840.0,
			600.0,
			46.0,
			99,
			120.0,
			Color(0.32, 1.95, 2.35, 1.0),
			DamagePipeline.create_primary_context(&"W01", 60.0)
		)
		wave.step_projectile(0.08, [], true)

	# 推进 4 帧进入黄金展示时刻并支持 Vulkan 截图
	var vf: StageViewportFrameLayer = arena.get_node_or_null("StageViewportFrameLayer") as StageViewportFrameLayer
	for _i: int in range(4):
		if vf != null:
			vf.step_frame(0.04)
		await get_tree().process_frame

	var cap_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR")
	if not cap_dir.is_empty() and DisplayServer.get_name() != "headless":
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(cap_dir.path_join("preview_vfx_overdrive.png"))

	var active_total: int = (
		PoolManager.get_active_count(&"ult_slash_storm")
		+ PoolManager.get_active_count(&"impact_cross_flare")
		+ PoolManager.get_active_count(&"kill_shatter")
		+ PoolManager.get_active_count(&"aura_pulse")
	)
	var fever_glow_ok: bool = VFXManager.get_fever_glow() > 0.35
	await _dispose_arena(arena)

	if active_total < 4 or not fever_glow_ok:
		return "同屏综合炫酷特效展示节点未完整激活（active=%d fever_glow=%.2f）" % [active_total, VFXManager.get_fever_glow()]
	return ""

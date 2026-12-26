extends Node
## 150 怪潮性能优化（空间哈希/内区快速位移/动态地板分层/XP融合）与震屏柔化/节流专项验证套件（4 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/settings_panel.tscn")
const _TMP_SAVE_PATH: String = "user://test_swarm_perf_shake_tmp.json"
const _LOG_MODULE: String = "TestSwarmPerfAndShake"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 150 怪潮性能与震屏柔化专项验证 ==========")
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_save_path: String = SaveManager.get_save_path()

	await _run_case("Swarm_150_SpatialGrid_And_Projectile_Perf", _test_swarm_150_perf)
	await _run_case("Mass_AOE_Trauma_Cap_And_VFX_Throttle", _test_mass_aoe_trauma_and_vfx_throttle)
	await _run_case("Camera_Shake_Setting_Persist_And_UI", _test_camera_shake_setting_persist)
	await _run_case("XPOrb_Auto_Fusion_Threshold", _test_xp_orb_auto_fusion)
	await _run_case("Enemy_Batching_Speedlines_And_WallCache", _test_enemy_batching_speedlines_and_wall_cache)

	SaveManager.set_save_path(prev_save_path, true)
	if FileAccess.file_exists(_TMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_TMP_SAVE_PATH))
	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	EnemyBase.clear_spatial_grid_cache()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.clear_heat_affixes()
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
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

func _test_swarm_150_perf() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var enemies_root: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	var floor_fx: Node = arena.get_node_or_null("FloorFxOverlay")
	if floor_fx == null:
		await _dispose_node(arena)
		return "GreyboxArena 缺少分离后的动态地板叠加层 FloorFxOverlay"

	var swarm: Array[EnemyBase] = []
	for i: int in range(150):
		var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		var ring: float = 110.0 + float(i % 15) * 28.0
		var ang: float = float(i) * 0.42
		slime.position = player.global_position + Vector2.from_angle(ang) * ring
		slime.set_target(player)
		enemies_root.add_child(slime)
		swarm.append(slime)

	await get_tree().physics_frame
	var t_sim_start: int = Time.get_ticks_usec()
	for _tick: int in range(20):
		for eb: EnemyBase in swarm:
			if eb.is_alive():
				eb.step_ai(0.016, [], false, 0.016)

	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), player.global_position, 260.0)
	var hit_count_before: int = 0
	for eb: EnemyBase in swarm:
		if eb.current_hp < eb.max_hp:
			hit_count_before += 1

	var shots: Array[PlayerProjectile] = []
	for s: int in range(8):
		var proj_node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if proj_node is PlayerProjectile:
			var proj: PlayerProjectile = proj_node as PlayerProjectile
			var dir: Vector2 = Vector2.from_angle(float(s) * (TAU / 8.0))
			proj.launch(
				PlayerProjectile.Mode.SWORD_WAVE,
				player.global_position,
				dir,
				900.0,
				560.0,
				34.0,
				99,
				80.0,
				Color(0.32, 1.95, 2.35, 1.0),
				DamagePipeline.create_primary_context(&"W01", 12.0, 0.0)
			)
			shots.append(proj)

	for _step: int in range(6):
		for proj: PlayerProjectile in shots:
			if proj.is_inside_tree() and proj.visible:
				proj.step_projectile(0.05, [], false)

	var sim_ms: float = float(Time.get_ticks_usec() - t_sim_start) / 1000.0
	var damaged_after: int = 0
	for eb: EnemyBase in swarm:
		if not is_finite(eb.position.x) or not is_finite(eb.position.y):
			await _dispose_node(arena)
			return "150 怪潮步进后出现非法 NaN/Inf 坐标"
		if eb.current_hp < eb.max_hp or eb.is_dead:
			damaged_after += 1

	for proj: PlayerProjectile in shots:
		PoolManager.release_node(proj)
	await _dispose_node(arena)

	if nearby.size() < 15:
		return "空间哈希邻域查询命中过少（nearby=%d）" % nearby.size()
	if damaged_after <= hit_count_before + 8:
		return "空间哈希线段弹道查询未命中足够怪潮目标（damaged=%d）" % damaged_after
	if sim_ms > 2500.0:
		return "150 怪潮 20 tick 模拟耗时过长（%.1f ms > 2500 ms）" % sim_ms
	Log.info(_LOG_MODULE, "150 怪潮 20 tick + 8 穿透波空间网格模拟耗时: %.1f ms（邻域=%d 命中=%d）" % [sim_ms, nearby.size(), damaged_after])
	return ""

func _test_mass_aoe_trauma_and_vfx_throttle() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var cam: CameraController = arena.get_node("CameraController") as CameraController
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var enemies_root: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	VFXManager.reset()
	cam.clear_trauma()

	var batch: Array[EnemyBase] = []
	for i: int in range(32):
		var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
		slime.position = player.global_position + Vector2(180.0 + float(i % 8) * 32.0, -100.0 + float(i / 8) * 36.0)
		enemies_root.add_child(slime)
		batch.append(slime)

	# 模拟大范围 AOE 同帧暴击并击杀 32 只敌人
	for eb: EnemyBase in batch:
		var ctx: AttackContext = DamagePipeline.create_primary_context(&"W02_EVO", 999.0, 1.0, 2.0, true)
		DamagePipeline.process_damage(ctx, eb, 0.0, 1.0)

	# 再连续注入 10 次高额普通战斗震屏，验证仍被单帧预算与战斗天花板牢牢锁住
	for _k: int in range(10):
		VFXManager.add_camera_trauma(0.35)

	var trauma_peak: float = cam.get_trauma()
	var active_sparks: int = PoolManager.get_active_count(PoolManager.KEY_HIT_SPARK)
	var active_shatters: int = PoolManager.get_active_count(&"kill_shatter")
	var active_flares: int = PoolManager.get_active_count(&"impact_cross_flare")
	var active_dmg_labels: int = PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER)
	await _dispose_node(arena)

	if trauma_peak > 0.30:
		return "同帧 32 连暴击击杀后镜头 Trauma 仍过高（%.3f > 0.30）" % trauma_peak
	if active_sparks > 12:
		return "同帧受击/击杀火花未被正确节流（active_sparks=%d > 12）" % active_sparks
	if active_shatters > 6:
		return "同帧普通击杀碎片爆散未被正确节流（active_shatters=%d > 6）" % active_shatters
	if active_flares > 6:
		return "同帧暴击星芒耀斑未被正确节流（active_flares=%d > 6）" % active_flares
	if active_dmg_labels > 16:
		return "同帧伤害跳字未被正确节流（active_dmg_labels=%d > 16）" % active_dmg_labels
	Log.info(_LOG_MODULE, "32 目标同帧 AOE 检验: trauma=%.3f, sparks=%d, shatters=%d, flares=%d, dmg_labels=%d" % [
		trauma_peak, active_sparks, active_shatters, active_flares, active_dmg_labels
	])
	return ""

func _test_camera_shake_setting_persist() -> String:
	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)

	if not is_equal_approx(SaveManager.camera_shake_intensity, 0.60):
		return "默认震屏强度应为 0.60（实际 %.2f）" % SaveManager.camera_shake_intensity

	SaveManager.set_camera_shake_intensity(0.35, true)
	var reloaded: bool = SaveManager.load_save()
	if not reloaded or not is_equal_approx(SaveManager.camera_shake_intensity, 0.35):
		return "震屏强度写入与重新读取持久化失败（reloaded=%s val=%.2f）" % [str(reloaded), SaveManager.camera_shake_intensity]
	if not is_equal_approx(VFXManager.camera_shake_intensity, 0.35):
		return "SaveManager 未同步震屏强度至 VFXManager（%.2f）" % VFXManager.camera_shake_intensity

	var settings: SettingsPanel = _SETTINGS_SCENE.instantiate() as SettingsPanel
	add_child(settings)
	settings.show_settings()
	var slider_val: float = settings.shake_slider.value if settings.shake_slider != null else -1.0
	var label_text: String = settings.shake_value_label.text if settings.shake_value_label != null else ""
	await _dispose_node(settings)

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var cam: CameraController = arena.get_node("CameraController") as CameraController
	var cam_intensity: float = cam.shake_intensity
	await _dispose_node(arena)

	if absf(slider_val - 35.0) > 0.5 or label_text != "35%":
		return "SettingsPanel 震屏滑条未正确同步存档值（slider=%.1f label=%s）" % [slider_val, label_text]
	if not is_equal_approx(cam_intensity, 0.35):
		return "GreyboxArena 注册摄像机时未继承用户震屏强度设置（%.2f != 0.35）" % cam_intensity
	return ""

func _test_xp_orb_auto_fusion() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	var total_spawned_xp: int = 0
	for i: int in range(64):
		var pos: Vector2 = player.global_position + Vector2(560.0 + float(i % 8) * 26.0, -180.0 + float(i / 8) * 26.0)
		lum.spawn_xp_orb(pos, 5, Vector2.ZERO)
		total_spawned_xp += 5

	var active_orbs: int = PoolManager.get_active_count(XPOrb.POOL_KEY)
	var orbs_root: Node = arena.get_node("XpOrbsContainer")
	var preserved_xp: int = 0
	for child: Node in orbs_root.get_children():
		if child is XPOrb and child.visible:
			preserved_xp += (child as XPOrb).xp_value
	await _dispose_node(arena)

	if active_orbs > 50:
		return "64 颗远距经验球未触发自动融合降载（active=%d > 50）" % active_orbs
	if preserved_xp != total_spawned_xp:
		return "经验球自动融合后总经验值丢失（preserved=%d != spawned=%d）" % [preserved_xp, total_spawned_xp]
	return ""

func _test_enemy_batching_speedlines_and_wall_cache() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var enemies_root: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	# 1. 全屏速度线待机态必须隐藏，激活期间显示、衰减后重新隐藏
	var sl_rect: CanvasItem = VFXManager.get_node_or_null("SpeedlinesLayer/SpeedlinesRect") as CanvasItem
	if sl_rect == null:
		await _dispose_node(arena)
		return "VFXManager 缺少 SpeedlinesRect 节点"
	if sl_rect.visible:
		await _dispose_node(arena)
		return "全屏速度线在未触发待机状态下应保持 visible=false，避免全屏着色器空跑"
	VFXManager.flash_speedlines(0.16, 0.85)
	if not sl_rect.visible:
		await _dispose_node(arena)
		return "调用 flash_speedlines 后 SpeedlinesRect 应立即变为 visible=true"
	VFXManager.step_vfx(0.25)
	if sl_rect.visible:
		await _dispose_node(arena)
		return "速度线淡出归零后 SpeedlinesRect 应重新隐藏"

	# 2. 普通怪闲置态卸载独立 ShaderMaterial 以支持 2D 精灵合批，受击瞬间自动挂载，0.07s 后自动卸载
	var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	slime.position = Vector2(220.0, 0.0)
	enemies_root.add_child(slime)
	if slime.get_hit_flash_material() == null:
		await _dispose_node(arena)
		return "普通怪的 get_hit_flash_material() 必须保持非空"
	if slime.body_sprite != null and slime.body_sprite.material != null:
		await _dispose_node(arena)
		return "普通怪闲置常态下 body_sprite.material 应为 null 以便 2D 合批渲染"
	VFXManager.trigger_hit_flash(slime, VFXManager.HIT_FLASH_DURATION_SEC)
	if slime.body_sprite != null and slime.body_sprite.material != slime.get_hit_flash_material():
		await _dispose_node(arena)
		return "普通怪受击闪白瞬间应自动挂上 _flash_material"
	VFXManager.step_vfx(0.08)
	if slime.body_sprite != null and slime.body_sprite.material != null:
		await _dispose_node(arena)
		return "普通怪 0.07s 闪白结束后应自动卸载材质回归合批态"

	# 3. StageWallObstacle 紧凑 AABB 缓存快速判定一致性验证
	var walls: Array[StageWallObstacle] = StageWallObstacle.get_active_walls()
	if walls.is_empty():
		await _dispose_node(arena)
		return "第一关竞技场缺少活跃墙体用于验证缓存查询"
	var w0: StageWallObstacle = walls[0]
	var w_center: Vector2 = w0.get_world_rect().get_center()
	var near_wall: bool = StageWallObstacle.is_motion_near_any_wall(w_center + Vector2(10.0, 0.0), w_center + Vector2(20.0, 0.0), 20.0)
	var far_open: bool = StageWallObstacle.is_motion_near_any_wall(Vector2.ZERO, Vector2(10.0, 0.0), 20.0)
	await _dispose_node(arena)
	if not near_wall or far_open:
		return "StageWallObstacle 紧凑缓存判定异常（near_wall=%s, far_open=%s）" % [str(near_wall), str(far_open)]
	return ""

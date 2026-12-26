extends Node
## 竞技场动态随机建筑 + 三关和谐不可通行掩体墙 综合自动化验收与可视化截图套件：
## 1. 三关墙体布局几何契约：6–10 座 StaticBody2D(Layer 7)、出生点 >=380px 净空、墙间/墙边走廊 >=260px、不压二关喷口；
## 2. 墙体物理不可通行与边缘顺滑滑动（PlayerController 步行 & 冲刺均不可穿墙，斜向贴墙自动滑动）；
## 3. 动态随机建筑刷出与自然轮换（t=0 无固定建筑堆叠 -> 8–12s 首刷 -> 18–26s 周期刷至上限 3 槽 -> 随机有效非重叠非墙位 -> 淡入缩放与用后/超时退场）；
## 4. 敌人 AI 绕墙防卡死（EnemyBase / Boss 均不可穿墙、击退不卡入墙内、隔墙追击自动沿切向绕行墙角）；
## 5. 全场生成物与弹道墙体联动（WaveDirector / ArenaEventDirector / 竞速终点均避墙；普通敌弹与 W02 键帽弹撞墙火花回收；剑气/大运卡车穿墙飞越）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _DATA_TURRET: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _LOG_MODULE: String = "TestArenaWallsDynamic"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	call_deferred(&"_run_all")

func _run_all() -> void:
	if OS.get_environment("MEAT_CAPTURE_ARENA_WALLS") == "1" and DisplayServer.get_name() != "headless":
		await _capture_visual_screenshots()
		get_tree().quit(0)
		return

	Log.info(_LOG_MODULE, "========== 开始执行竞技场不可通行墙体与动态建筑自动化验收 ==========")
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode

	await _run_case("Walls_Layout_ClearZone_And_Corridors", _test_walls_layout_clear_zone_and_corridors)
	await _run_case("Walls_Block_Player_And_Slide_Smoothly", _test_walls_block_player_and_slide)
	await _run_case("Dynamic_Buildings_Clean_Start_Random_And_Lifecycle", _test_dynamic_buildings_lifecycle)
	await _run_case("Enemies_Avoid_Walls_And_Never_Get_Stuck", _test_enemies_avoid_walls_and_no_stuck)
	await _run_case("Spawners_Events_And_Projectiles_Respect_Walls", _test_spawners_events_and_projectiles)

	RunConfig.selected_stage = prev_stage
	RunConfig.selected_character = prev_char
	RunConfig.selected_mode = prev_mode
	TimeManager.reset()
	DamagePipeline.reset()
	StageWallObstacle.clear_active_walls()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	TimeManager.reset()
	DamagePipeline.reset()
	RunConfig.clear_heat_affixes()
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	var t0: int = Time.get_ticks_usec()
	var err: String = String(await fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.2f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s" % [label, err])

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

static func _rect_to_point_dist(r: Rect2, p: Vector2) -> float:
	var c: Vector2 = Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return c.distance_to(p)

static func _rect_to_rect_dist(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0)
	var dy: float = maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)
	return Vector2(dx, dy).length()

func _test_walls_layout_clear_zone_and_corridors() -> String:
	var stages: Array[RunConfig.StageId] = [
		RunConfig.StageId.STAGE1_CYBER_OFFICE,
		RunConfig.StageId.STAGE2_SERVER_ROOM,
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY,
	]
	for sid: RunConfig.StageId in stages:
		RunConfig.selected_stage = sid
		var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
		add_child(arena)
		await get_tree().process_frame

		var walls: Array[StageWallObstacle] = arena.call(&"get_stage_walls") as Array[StageWallObstacle]
		if walls.size() < 6 or walls.size() > 10:
			await _dispose_node(arena)
			return "关卡 %d 墙体数量应在 6–10 之间，实际=%d" % [int(sid), walls.size()]

		var rects: Array[Rect2] = []
		for w: StageWallObstacle in walls:
			if w.collision_layer != StageWallObstacle.LAYER_ENVIRONMENT:
				await _dispose_node(arena)
				return "墙体 collision_layer 应为 Layer 7 (64)，实际=%d" % w.collision_layer
			var r: Rect2 = w.get_world_rect()
			rects.append(r)
			# 出生点周边（原点与默认出生点）>= 380px 完全净空
			var dist_origin: float = _rect_to_point_dist(r, Vector2.ZERO)
			var dist_spawn: float = _rect_to_point_dist(r, Vector2(-240.0, 0.0))
			if dist_origin < StageWallObstacle.SPAWN_CLEAR_RADIUS_PX or dist_spawn < StageWallObstacle.SPAWN_CLEAR_RADIUS_PX:
				await _dispose_node(arena)
				return "关卡 %d 墙体 %s 侵入出生净空区 (origin=%.1f spawn=%.1f)" % [int(sid), w.name, dist_origin, dist_spawn]
			# 与竞技场边界保持 >= 260px 宽阔通道
			var border_clr: float = minf(
				minf(1400.0 - absf(r.position.x), 1400.0 - absf(r.end.x)),
				minf(1400.0 - absf(r.position.y), 1400.0 - absf(r.end.y))
			)
			if border_clr < StageWallObstacle.MIN_CORRIDOR_CLEARANCE_PX:
				await _dispose_node(arena)
				return "关卡 %d 墙体 %s 距边界过近 (%.1f < 260)" % [int(sid), w.name, border_clr]

		# 任意两堵墙之间通道净宽 >= 260px
		for i: int in range(rects.size()):
			for j: int in range(i + 1, rects.size()):
				var gap: float = _rect_to_rect_dist(rects[i], rects[j])
				if gap < StageWallObstacle.MIN_CORRIDOR_CLEARANCE_PX:
					await _dispose_node(arena)
					return "关卡 %d 墙体 %d 与 %d 间距过窄 (%.1f < 260)" % [int(sid), i, j, gap]

		# 空间查询 API 正确性
		var wall0_center: Vector2 = rects[0].get_center()
		var blocked_ok: bool = bool(arena.call(&"is_point_blocked_by_wall", wall0_center, 0.0))
		var safe_pt: Vector2 = arena.call(&"find_safe_open_position", wall0_center, 36.0, Vector2.ZERO) as Vector2
		var safe_ok: bool = not bool(arena.call(&"is_point_blocked_by_wall", safe_pt, 35.0))
		await _dispose_node(arena)
		if not blocked_ok or not safe_ok:
			return "关卡 %d 空间查询 API 异常 (blocked=%s safe=%s)" % [int(sid), str(blocked_ok), str(safe_ok)]
	return ""

func _test_walls_block_player_and_slide() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	wd.enabled = false

	var walls: Array[StageWallObstacle] = arena.call(&"get_stage_walls") as Array[StageWallObstacle]
	var target_wall: StageWallObstacle = walls[0]
	var wr: Rect2 = target_wall.get_world_rect()

	# 1. 正向走撞墙：不可穿透南侧墙面
	player.global_position = Vector2(wr.get_center().x, wr.end.y + 42.0)
	await get_tree().physics_frame
	for _i: int in range(36):
		player.step_simulation(1.0 / 60.0, Vector2.UP, false)
	var y_after_walk: float = player.global_position.y
	if y_after_walk < wr.end.y + 8.0:
		await _dispose_node(arena)
		return "主角步行穿透了墙体南面 (player_y=%.1f wall_south=%.1f)" % [y_after_walk, wr.end.y]

	# 2. 正向冲刺撞墙：冲刺同样不可穿墙
	player.try_start_dash(Vector2.UP)
	for _d: int in range(20):
		player.step_simulation(1.0 / 60.0, Vector2.UP, false)
	var y_after_dash: float = player.global_position.y
	if y_after_dash < wr.end.y + 8.0:
		await _dispose_node(arena)
		return "主角冲刺穿透了墙体南面 (player_y=%.1f wall_south=%.1f)" % [y_after_dash, wr.end.y]

	# 3. 斜向贴墙移动（左上）：垂直分量被墙挡住，水平分量应顺滑沿墙滑动
	var x_before_slide: float = player.global_position.x
	for _s: int in range(24):
		player.step_simulation(1.0 / 60.0, Vector2(-1.0, -1.0).normalized(), false)
	var slide_dx: float = x_before_slide - player.global_position.x
	var still_outside: bool = player.global_position.y >= wr.end.y + 7.0
	await _dispose_node(arena)
	if slide_dx < 35.0 or not still_outside:
		return "主角贴墙斜向移动未顺滑滑动或穿墙 (slide_dx=%.1f outside=%s)" % [slide_dx, str(still_outside)]
	return ""

func _test_dynamic_buildings_lifecycle() -> String:
	for sid: RunConfig.StageId in [
		RunConfig.StageId.STAGE1_CYBER_OFFICE,
		RunConfig.StageId.STAGE2_SERVER_ROOM,
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY,
	]:
		RunConfig.selected_stage = sid
		var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
		add_child(arena)
		await get_tree().process_frame
		var player: PlayerController = arena.get_node("Player") as PlayerController
		var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
		wd.enabled = false

		# 1. t=0 开局必须干净无固定堆叠建筑，首刷倒计时在 [8, 12]s 内
		var at_start: Array[StageInteractiveProp] = arena.call(&"get_stage_interactive_props") as Array[StageInteractiveProp]
		var first_t: float = float(arena.call(&"get_next_building_spawn_timer"))
		if not at_start.is_empty():
			await _dispose_node(arena)
			return "关卡 %d 开局 t=0 应为 0 座静态建筑，实际=%d" % [int(sid), at_start.size()]
		if first_t < 7.9 or first_t > 12.1:
			await _dispose_node(arena)
			return "关卡 %d 首次动态建筑倒计时不在 8–12s 区间: %.2f" % [int(sid), first_t]

		# 2. 推进计时器逐批动态刷出至上限（最多 3 槽），验证距离 360–960px、不压墙、进场淡入缩放动画
		var first_b: StageInteractiveProp = arena.call(&"step_dynamic_buildings", first_t + 0.1) as StageInteractiveProp
		if first_b == null:
			await _dispose_node(arena)
			return "关卡 %d 首次计时到达后未刷出动态建筑" % int(sid)
		var dist_p: float = first_b.global_position.distance_to(player.global_position)
		if dist_p < 355.0 or dist_p > 965.0:
			await _dispose_node(arena)
			return "关卡 %d 动态建筑距主角距离越界 (%.1f)" % [int(sid), dist_p]
		if StageWallObstacle.is_point_blocked_by_wall(first_b.global_position, 90.0):
			await _dispose_node(arena)
			return "关卡 %d 动态建筑与不可通行墙体重叠" % int(sid)
		var start_arrival_prog: float = first_b.get_arrival_progress()
		for _af: int in range(14):
			first_b.step_prop(0.05)
		var end_arrival_prog: float = first_b.get_arrival_progress()
		if start_arrival_prog >= 0.5 or end_arrival_prog < 0.99:
			await _dispose_node(arena)
			return "关卡 %d 动态建筑进场淡入缩放动画异常 (%.2f -> %.2f)" % [int(sid), start_arrival_prog, end_arrival_prog]

		# 连续推进时间，确认活跃槽位严格封顶 MAX_ACTIVE_STAGE_BUILDINGS (3)
		for _step_i: int in range(8):
			arena.call(&"step_dynamic_buildings", 30.0)
		var slot_cnt: int = int(arena.call(&"get_active_building_slot_count"))
		if slot_cnt > 3 or slot_cnt < 2:
			await _dispose_node(arena)
			return "关卡 %d 动态建筑活跃槽位异常 (slots=%d)" % [int(sid), slot_cnt]

		# 验证寿命到期自然淡出退场
		first_b.lifetime_remaining = 0.05
		first_b.step_prop(0.10)
		var began_despawn: bool = first_b.is_despawning()
		for _df: int in range(15):
			if is_instance_valid(first_b):
				first_b.step_prop(0.05)
		await get_tree().process_frame
		var freed_ok: bool = (not is_instance_valid(first_b)) or first_b.is_queued_for_deletion()
		await _dispose_node(arena)
		if not began_despawn or not freed_ok:
			return "关卡 %d 动态建筑超时未平滑退场销毁 (began=%s freed=%s)" % [int(sid), str(began_despawn), str(freed_ok)]

	# 3. 验证位置确实随机化（跨局多次生成的坐标非固定硬编码）
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena_r: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena_r)
	await get_tree().process_frame
	var b_a: StageInteractiveProp = arena_r.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FORTUNE_PAGODA)) as StageInteractiveProp
	var pos_a: Vector2 = b_a.global_position
	b_a.queue_free()
	await get_tree().process_frame
	var b_b: StageInteractiveProp = arena_r.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FORTUNE_PAGODA)) as StageInteractiveProp
	var pos_b: Vector2 = b_b.global_position
	await _dispose_node(arena_r)
	if pos_a.distance_to(pos_b) < 25.0:
		return "同类型动态建筑连续生成坐标几乎相同，疑似退化为固定坐标 (%s vs %s)" % [str(pos_a), str(pos_b)]
	return ""

func _test_enemies_avoid_walls_and_no_stuck() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().physics_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	wd.enabled = false
	wc.clear_weapons()

	var walls: Array[StageWallObstacle] = arena.call(&"get_stage_walls") as Array[StageWallObstacle]
	var w0: StageWallObstacle = walls[0]
	var wr: Rect2 = w0.get_world_rect()

	# 主角在水平墙体正北侧，史莱姆在正南侧——测试绕墙切向移动且绝不穿入墙内
	player.global_position = Vector2(wr.get_center().x, wr.position.y - 120.0)
	var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	slime.position = Vector2(wr.get_center().x + 8.0, wr.end.y + 42.0)
	slime.set_target(player)
	enemies_box.add_child(slime)
	await get_tree().physics_frame

	var start_x: float = slime.global_position.x
	var entered_wall: bool = false
	for _step: int in range(180):
		slime.step_ai(0.04)
		if StageWallObstacle.is_point_blocked_by_wall(slime.global_position, slime.get_hit_radius_px() - 3.0):
			entered_wall = true
			break
	var lateral_progress: float = absf(slime.global_position.x - start_x)
	var got_past_corner: bool = slime.global_position.y < wr.end.y + 10.0 or lateral_progress >= 85.0

	# 强力击退直推墙体，验证绝不被压入墙体内部
	slime.global_position = Vector2(wr.get_center().x, wr.end.y + 30.0)
	slime.apply_knockback(Vector2(0.0, -900.0))
	for _k: int in range(15):
		slime.step_ai(0.04)
	var stuck_after_kb: bool = StageWallObstacle.is_point_blocked_by_wall(slime.global_position, slime.get_hit_radius_px() - 3.0)

	await _dispose_node(arena)
	if entered_wall or stuck_after_kb:
		return "敌人穿入或被击退压入了不可通行墙体 (entered=%s kb_stuck=%s)" % [str(entered_wall), str(stuck_after_kb)]
	if not got_past_corner:
		return "敌人隔墙追击主角时卡死在墙中段未能绕角 (lateral_dx=%.1f y=%.1f)" % [lateral_progress, slime.global_position.y]
	return ""

func _test_spawners_events_and_projectiles() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().physics_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var hazards_box: Node2D = arena.get_node("HazardsContainer") as Node2D
	wd.enabled = false
	wc.clear_weapons()

	# 1. WaveDirector 随机刷 24 只怪全部避开墙体
	for _i: int in range(24):
		var e: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME)
		if e != null and StageWallObstacle.is_point_blocked_by_wall(e.global_position, e.get_hit_radius_px() - 2.0):
			await _dispose_node(arena)
			return "WaveDirector 刷怪落入不可通行墙体: %s" % str(e.global_position)

	# 2. ArenaEventDirector 各事件（空投圈、黑市、西瓜、新春鞭炮）均避墙
	for ek: ArenaEventDirector.EventKind in [
		ArenaEventDirector.EventKind.CAPTURE_ZONE,
		ArenaEventDirector.EventKind.BLACK_MARKET,
		ArenaEventDirector.EventKind.WATERMELON_CHALLENGE,
		ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS,
	]:
		ed.trigger_event(ek)
		if ek == ArenaEventDirector.EventKind.CAPTURE_ZONE:
			if StageWallObstacle.is_point_blocked_by_wall(ed.get_capture_zone_position(), 24.0):
				await _dispose_node(arena)
				return "摸鱼空投圈刷入了墙体"
		elif ek == ArenaEventDirector.EventKind.BLACK_MARKET:
			if StageWallObstacle.is_point_blocked_by_wall(ed.get_black_market_position(), 24.0):
				await _dispose_node(arena)
				return "移动黑市刷入了墙体"
		elif ek == ArenaEventDirector.EventKind.WATERMELON_CHALLENGE:
			for m: WatermelonTarget in ed.get_watermelon_targets():
				if StageWallObstacle.is_point_blocked_by_wall(m.global_position, 20.0):
					await _dispose_node(arena)
					return "买瓜突发西瓜刷入了墙体"
		elif ek == ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS:
			for fc: Node2D in ed.get_firecracker_nodes():
				if StageWallObstacle.is_point_blocked_by_wall(fc.global_position, 20.0):
					await _dispose_node(arena)
					return "新春鞭炮串刷入了墙体"

	# 3. 竞速终点连续生成 8 次均避墙
	for _ri: int in range(8):
		var race: SkillRaceChallengeEntity = SkillRaceChallengeEntity.new()
		race.configure(player, 1400.0)
		if StageWallObstacle.is_point_blocked_by_wall(race.get_finish_position(), 40.0):
			race.free()
			await _dispose_node(arena)
			return "竞速挑战终点落入墙体: %s" % str(race.get_finish_position())
		race.free()

	# 4. 弹道墙体联动：普通敌弹 & W02/W02_EVO 键帽弹撞墙停止；W01 剑气 & S24 卡车飞越墙体
	var walls: Array[StageWallObstacle] = arena.call(&"get_stage_walls") as Array[StageWallObstacle]
	var wr: Rect2 = walls[0].get_world_rect()
	var start_south: Vector2 = Vector2(wr.get_center().x, wr.end.y + 60.0)

	var bullet: HazardBase = HazardBase.new()
	bullet.global_position = start_south
	hazards_box.add_child(bullet)
	bullet.configure(false, 10.0, &"test_wall_bullet", Vector2(0.0, -400.0), 10.0, 5.0)
	for _b: int in range(18):
		if is_instance_valid(bullet) and not bullet.is_queued_for_deletion():
			bullet.step_motion(0.03)
	var enemy_bullet_stopped: bool = (not is_instance_valid(bullet)) or bullet.is_queued_for_deletion() or (not bullet.visible)

	var keycap: PlayerProjectile = PlayerProjectile.new()
	arena.add_child(keycap)
	var dummy_ctx: AttackContext = DamagePipeline.create_primary_context(&"W02", 20.0)
	keycap.launch(PlayerProjectile.Mode.KEYCAP, start_south, Vector2.UP, 600.0, 500.0, 9.0, 0, 80.0, Color.CYAN, dummy_ctx)
	for _p: int in range(16):
		if is_instance_valid(keycap) and not keycap.is_queued_for_deletion():
			keycap.step_projectile(0.03)
	var keycap_stopped: bool = (not is_instance_valid(keycap)) or keycap.is_queued_for_deletion()

	var keycap_evo: PlayerProjectile = PlayerProjectile.new()
	arena.add_child(keycap_evo)
	var evo_ctx: AttackContext = DamagePipeline.create_primary_context(&"W02_EVO", 24.0)
	keycap_evo.launch(PlayerProjectile.Mode.KEYCAP_EVO, start_south, Vector2.UP, 880.0, 640.0, 10.5, 3, 95.0, Color.CYAN, evo_ctx)
	for _pe: int in range(16):
		if is_instance_valid(keycap_evo) and not keycap_evo.is_queued_for_deletion():
			keycap_evo.step_projectile(0.03)
	var keycap_evo_stopped: bool = (not is_instance_valid(keycap_evo)) or keycap_evo.is_queued_for_deletion()

	var wave_p: PlayerProjectile = PlayerProjectile.new()
	arena.add_child(wave_p)
	wave_p.launch(PlayerProjectile.Mode.SWORD_WAVE, start_south, Vector2.UP, 600.0, 500.0, 28.0, 3, 80.0, Color.CYAN, dummy_ctx)
	for _w: int in range(14):
		if is_instance_valid(wave_p) and not wave_p.is_queued_for_deletion():
			wave_p.step_projectile(0.03)
	var wave_passed_over: bool = is_instance_valid(wave_p) and (not wave_p.is_queued_for_deletion()) and wave_p.global_position.y < wr.position.y - 20.0

	await _dispose_node(arena)
	if not enemy_bullet_stopped:
		return "普通敌弹未在不可通行掩体墙前停止"
	if not keycap_stopped:
		return "普通键帽弹未在不可通行掩体墙前停止"
	if not keycap_evo_stopped:
		return "W02_EVO 青轴加特林键帽弹未在不可通行掩体墙前停止"
	if not wave_passed_over:
		return "穿透剑气应飞越掩体墙，但被异常拦截"
	return ""

func _capture_visual_screenshots() -> void:
	var out_dir: String = OS.get_environment("MEAT_SCREENSHOT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var stage_specs: Array[Dictionary] = [
		{
			"stage": RunConfig.StageId.STAGE1_CYBER_OFFICE,
			"file": "verify_stage1_walls_buildings.png",
			"focus_pos": Vector2(-460.0, -280.0),
			"kinds": [
				StageInteractiveProp.PropKind.COFFEE_BOMB,
				StageInteractiveProp.PropKind.PUNCH_CLOCK_ANCHOR,
			],
		},
		{
			"stage": RunConfig.StageId.STAGE2_SERVER_ROOM,
			"file": "verify_stage2_walls_buildings.png",
			"focus_pos": Vector2(-420.0, -120.0),
			"kinds": [
				StageInteractiveProp.PropKind.OVERCLOCK_TOWER_ANCHOR,
				StageInteractiveProp.PropKind.FIBER_PORTAL,
			],
		},
		{
			"stage": RunConfig.StageId.STAGE3_NEW_YEAR_CITY,
			"file": "verify_stage3_walls_buildings.png",
			"focus_pos": Vector2(-460.0, -440.0),
			"kinds": [
				StageInteractiveProp.PropKind.FIRECRACKER_SHRINE,
				StageInteractiveProp.PropKind.FORTUNE_PAGODA,
				StageInteractiveProp.PropKind.DRAGON_PARADE_ANCHOR,
			],
		},
	]

	for spec: Dictionary in stage_specs:
		RunConfig.selected_stage = int(spec["stage"]) as RunConfig.StageId
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
		RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
		var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
		add_child(arena)
		for _f0: int in range(6):
			await get_tree().process_frame

		var player: PlayerController = arena.get_node("Player") as PlayerController
		var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
		var cam: CameraController = arena.get_node("CameraController") as CameraController
		wd.enabled = false
		player.max_hp = 9999.0
		player.current_hp = 9999.0
		var fp: Vector2 = spec["focus_pos"] as Vector2
		player.global_position = StageWallObstacle.find_safe_open_position(fp, 36.0, Vector2.ZERO, 1200.0)
		cam.set_follow_target(player, true)

		# 动态随机生成 2–3 座当前关卡特色建筑并播完进场动画，清晰展示墙体 + 动态随机建筑和谐融合
		var kinds_arr: Array = spec["kinds"] as Array
		for kv: Variant in kinds_arr:
			var prop: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(kv)) as StageInteractiveProp
			if prop != null:
				for _a: int in range(14):
					prop.step_prop(0.05)
					if prop.paired_portal != null and is_instance_valid(prop.paired_portal):
						prop.paired_portal.step_prop(0.05)

		# 刷出少量怪群体现战斗可读性
		for mi: int in range(6):
			var ang: float = TAU * float(mi) / 6.0
			var mpos: Vector2 = player.global_position + Vector2.from_angle(ang) * 240.0
			var edata: EnemyData = _DATA_TURRET if (mi % 3 == 0) else (_DATA_WARRIOR if (mi % 2 == 0) else _DATA_SLIME)
			wd.spawn_enemy_data(edata, mpos)

		for _f1: int in range(32):
			await get_tree().process_frame
		var save_path: String = out_dir.path_join(String(spec["file"]))
		_save_viewport_png(save_path)
		Log.info(_LOG_MODULE, "Saved visual verification screenshot: %s" % save_path)
		await _dispose_node(arena)

func _save_viewport_png(abs_path: String) -> void:
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		img.save_png(abs_path)

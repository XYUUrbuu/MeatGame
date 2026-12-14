class_name SkillTeslaPrismArray
extends Node2D
## 《满格 5G · 激光棱镜阵》（S09_WIFI_TESLA_PRISM）高频电浆棱镜激光阵实体：
## - 在战场部署 2 座（Lv.3+ 部署 3 座构成高能三角电磁绞杀区！）悬浮霓虹八面体棱镜塔，持续 5.5 秒；
## - 塔与塔之间实时拉起双股高频电光青 / 品红锯齿高压电浆激光线与穿梭能量球，每 0.25s 切割穿越射线及身处三角阵内的敌人；
## - 棱镜顶部每 1.35s 释放一圈 Wi-Fi 满格信号脉冲波，轻微击退逼近塔身的普通怪，攻守兼备。

const SOURCE_ID: StringName = &"S09_WIFI_TESLA_PRISM"
const DURATION_SEC: float = 5.50
const TICK_INTERVAL_SEC: float = 0.25
const WIFI_PULSE_INTERVAL_SEC: float = 1.35
const WIFI_PULSE_VISUAL_SEC: float = 0.45
const WIFI_PULSE_RADIUS_PX: float = 132.0
const WIFI_KNOCKBACK_FORCE: float = 155.0
const LINE_HIT_HALF_WIDTH_PX: float = 24.0

signal array_expired(total_hits: int, total_damage: float)

var tick_damage: float = 20.0
var crit_chance: float = 0.14

var _tower_offsets: Array[Vector2] = []
var _elapsed: float = 0.0
var _tick_accum: float = 0.0
var _pulse_accum: float = 0.0
var _pulse_visual_age: float = 0.0
var _total_hits: int = 0
var _total_damage: float = 0.0
var _expired: bool = false

func configure(
	p_tower_positions: Array[Vector2],
	p_tick_damage: float,
	p_crit_chance: float = 0.14
) -> void:
	tick_damage = maxf(p_tick_damage, 4.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	_tower_offsets.clear()

	if p_tower_positions.is_empty():
		global_position = Vector2.ZERO
		_tower_offsets.append(Vector2(-150.0, 0.0))
		_tower_offsets.append(Vector2(150.0, 0.0))
	else:
		var sum: Vector2 = Vector2.ZERO
		for pt: Vector2 in p_tower_positions:
			sum += pt
		global_position = sum / float(p_tower_positions.size())
		for pt: Vector2 in p_tower_positions:
			_tower_offsets.append(pt - global_position)

	z_index = 54

func _ready() -> void:
	_pulse_visual_age = 0.0
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_wpn_smg", 0.10, -2.5, 0.05)
		var label_text: String = "5G三角激光阵!" if _tower_offsets.size() >= 3 else "5G满格激光墙!"
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -56.0), label_text, Color(0.32, 2.25, 2.55, 1.0), 26)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_array(dt)

## 按战斗逻辑时间推进棱镜激光阵切割与 Wi-Fi 击退脉冲（实机与测试共用）；阵列结束当帧返回 true。
func step_array(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or _expired:
		return false

	_elapsed += dt
	_tick_accum += dt
	_pulse_accum += dt
	_pulse_visual_age += dt

	while _tick_accum >= TICK_INTERVAL_SEC:
		_tick_accum -= TICK_INTERVAL_SEC
		_deal_laser_slice_tick()

	while _pulse_accum >= WIFI_PULSE_INTERVAL_SEC:
		_pulse_accum -= WIFI_PULSE_INTERVAL_SEC
		_pulse_visual_age = 0.0
		_trigger_wifi_pulse()

	queue_redraw()
	if _elapsed >= DURATION_SEC:
		_expired = true
		array_expired.emit(_total_hits, _total_damage)
		queue_free()
		return true
	return false

func get_tower_count() -> int:
	return _tower_offsets.size()

func get_total_hits() -> int:
	return _total_hits

func get_world_tower_positions() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for off: Vector2 in _tower_offsets:
		pts.append(global_position + off)
	return pts

func _deal_laser_slice_tick() -> void:
	if not is_inside_tree() or _tower_offsets.size() < 2:
		return
	var world_towers: Array[Vector2] = get_world_tower_positions()
	var has_triangle: bool = world_towers.size() >= 3
	var tri_poly: PackedVector2Array = PackedVector2Array()
	if has_triangle:
		tri_poly.append(world_towers[0])
		tri_poly.append(world_towers[1])
		tri_poly.append(world_towers[2])

	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if not enemy.is_alive():
			continue

		var hit_point: Vector2 = enemy.global_position
		var is_sliced: bool = false
		var hit_thresh: float = LINE_HIT_HALF_WIDTH_PX + enemy.get_hit_radius_px()
		var hit_thresh_sq: float = hit_thresh * hit_thresh

		var t_count: int = world_towers.size()
		for i: int in range(t_count):
			if is_sliced:
				break
			for j: int in range(i + 1, t_count):
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
					enemy.global_position,
					world_towers[i],
					world_towers[j]
				)
				if enemy.global_position.distance_squared_to(closest) <= hit_thresh_sq:
					is_sliced = true
					hit_point = closest
					break

		var inside_killzone: bool = false
		if not is_sliced and has_triangle:
			if Geometry2D.is_point_in_polygon(enemy.global_position, tri_poly):
				is_sliced = true
				inside_killzone = true

		if not is_sliced:
			continue

		var dmg_val: float = tick_damage * (0.85 if inside_killzone else 1.0)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			dmg_val,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, enemy)
		if res.accepted and res.final_damage > 0.0:
			if enemy.stagger_enabled:
				enemy.add_stagger_damage(10.0)
			_total_hits += 1
			_total_damage += res.final_damage
			VFXManager.spawn_hit_spark(hit_point, Color(0.38, 2.25, 2.55, 1.0), 0.72)

func _trigger_wifi_pulse() -> void:
	if not is_inside_tree():
		return
	var world_towers: Array[Vector2] = get_world_tower_positions()
	var r_sq: float = WIFI_PULSE_RADIUS_PX * WIFI_PULSE_RADIUS_PX
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if not enemy.is_alive() or enemy.is_boss_enemy:
			continue
		for t_pos: Vector2 in world_towers:
			var delta_vec: Vector2 = enemy.global_position - t_pos
			var dist_sq: float = delta_vec.length_squared()
			if dist_sq <= r_sq and dist_sq > 1.0:
				enemy.apply_knockback(delta_vec.normalized() * WIFI_KNOCKBACK_FORCE)
				break

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if alpha_scale <= 0.01 or _tower_offsets.is_empty():
		return

	var spawn_in: float = clampf(_elapsed / 0.22, 0.0, 1.0)
	var fade_out: float = clampf((DURATION_SEC - _elapsed) / 0.35, 0.0, 1.0)
	var vis: float = spawn_in * fade_out
	var a_vis: float = vis * alpha_scale
	if a_vis <= 0.01:
		return

	# 1. 三角高压电磁杀伤区微光幕（3 节点必然为凸三角形，Vulkan 绝对安全）
	if _tower_offsets.size() >= 3:
		var tri: PackedVector2Array = PackedVector2Array([
			_tower_offsets[0],
			_tower_offsets[1],
			_tower_offsets[2],
		])
		var pulse_alpha: float = 0.09 + 0.05 * sin(_elapsed * 9.0)
		draw_colored_polygon(tri, Color(0.20, 0.92, 1.0, pulse_alpha * a_vis))
		# 内部脉动共振三角
		var inner_scale: float = 0.45 + 0.38 * fmod(_elapsed * 1.15, 1.0)
		var inner_tri: PackedVector2Array = PackedVector2Array([
			_tower_offsets[0] * inner_scale,
			_tower_offsets[1] * inner_scale,
			_tower_offsets[2] * inner_scale,
			_tower_offsets[0] * inner_scale,
		])
		draw_polyline(inner_tri, Color(0.45, 2.05, 2.45, 0.36 * a_vis), 2.0, true)

	# 2. 塔间双股高频电浆激光线 + 穿梭能量球
	var t_count: int = _tower_offsets.size()
	for i: int in range(t_count):
		for j: int in range(i + 1, t_count):
			_draw_plasma_beam(_tower_offsets[i], _tower_offsets[j], i * 3 + j, a_vis)

	# 3. 悬浮霓虹八面体棱镜塔 + 顶层 Wi-Fi 满格信号弧
	for idx: int in range(t_count):
		_draw_prism_tower(_tower_offsets[idx], idx, vis, a_vis)

func _draw_plasma_beam(p_a: Vector2, p_b: Vector2, beam_seed: int, a_vis: float) -> void:
	var seg_vec: Vector2 = p_b - p_a
	var seg_len: float = seg_vec.length()
	if seg_len < 4.0:
		return
	var dir: Vector2 = seg_vec / seg_len
	var perp: Vector2 = Vector2(-dir.y, dir.x)

	# 外层柔光辉光带（控制 HDR 亮度，确保双股青/品红锯齿电弧纹理锐利清晰不糊白）
	draw_line(p_a, p_b, Color(0.18, 1.15, 1.75, 0.26 * a_vis), 13.0, true)
	draw_line(p_a, p_b, Color(1.25, 0.28, 1.65, 0.18 * a_vis), 19.0, true)

	# 双股锯齿闪电链（电青 + 赛博品红）
	const SUB_STEPS: int = 12
	var cyan_bolt: PackedVector2Array = PackedVector2Array()
	var pink_bolt: PackedVector2Array = PackedVector2Array()
	var quant_t: float = floorf(_elapsed * 22.0) * 1.37 + float(beam_seed) * 4.13
	for s: int in range(SUB_STEPS + 1):
		var u: float = float(s) / float(SUB_STEPS)
		var base_pt: Vector2 = p_a.lerp(p_b, u)
		var env: float = sin(u * PI)
		var jit_c: float = sin(quant_t * 3.1 + float(s) * 2.4) * 12.5 * env
		var jit_p: float = cos(quant_t * 4.3 + float(s) * 2.9 + 1.2) * 11.0 * env
		cyan_bolt.append(base_pt + perp * jit_c)
		pink_bolt.append(base_pt + perp * jit_p)

	draw_polyline(pink_bolt, Color(1.62, 0.34, 1.58, 0.84 * a_vis), 3.0, true)
	draw_polyline(cyan_bolt, Color(0.32, 1.62, 1.98, 0.94 * a_vis), 3.4, true)
	# 炽白核心直射线
	draw_line(p_a, p_b, Color(1.42, 1.85, 2.05, 0.88 * a_vis), 2.0, true)

	# 沿线高速穿梭的 3 颗离子脉冲球
	for b: int in range(3):
		var frac: float = fmod(_elapsed * 1.95 + float(b) * 0.333 + float(beam_seed) * 0.17, 1.0)
		var bead_pos: Vector2 = p_a.lerp(p_b, frac)
		draw_circle(bead_pos, 6.8, Color(0.34, 1.55, 1.95, 0.44 * a_vis))
		draw_circle(bead_pos, 3.2, Color(1.65, 1.95, 2.15, 0.96 * a_vis))

func _draw_prism_tower(off: Vector2, idx: int, vis: float, a_vis: float) -> void:
	var bob: float = sin(_elapsed * 5.2 + float(idx) * 2.1) * 5.5
	var center: Vector2 = off + Vector2(0.0, -14.0 + bob)

	# 地面全息投影基座
	draw_circle(off, 24.0 * vis, Color(0.14, 0.85, 1.0, 0.24 * a_vis))
	draw_arc(off, 26.0 * vis, _elapsed * 3.0, _elapsed * 3.0 + TAU * 0.72, 28, Color(0.42, 2.15, 2.50, 0.86 * a_vis), 2.6, true)

	# Wi-Fi 脉冲冲击波扩散环
	if _pulse_visual_age < WIFI_PULSE_VISUAL_SEC:
		var pu: float = clampf(_pulse_visual_age / WIFI_PULSE_VISUAL_SEC, 0.0, 1.0)
		var pr: float = lerpf(22.0, WIFI_PULSE_RADIUS_PX, 1.0 - pow(1.0 - pu, 2.0))
		draw_arc(off, pr, 0.0, TAU, 36, Color(0.38, 2.25, 2.55, 0.72 * (1.0 - pu) * a_vis), 3.4 * (1.0 - pu * 0.5), true)

	# 悬浮霓虹八面体棱镜（拆分为 4 个独立凸三角形切面，绝不自交）
	var s: float = vis
	var top_pt: Vector2 = center + Vector2(0.0, -28.0 * s)
	var bot_pt: Vector2 = center + Vector2(0.0, 22.0 * s)
	var left_pt: Vector2 = center + Vector2(-17.0 * s, -3.0 * s)
	var right_pt: Vector2 = center + Vector2(17.0 * s, -3.0 * s)
	var mid_pt: Vector2 = center + Vector2(0.0, -3.0 * s)

	# 棱镜背后霓虹光晕
	draw_circle(mid_pt, 25.0 * s, Color(0.28, 1.75, 2.45, 0.34 * a_vis))

	draw_colored_polygon(PackedVector2Array([top_pt, left_pt, mid_pt]), Color(0.55, 2.25, 2.55, 0.96 * a_vis))
	draw_colored_polygon(PackedVector2Array([top_pt, mid_pt, right_pt]), Color(0.22, 1.35, 2.15, 0.96 * a_vis))
	draw_colored_polygon(PackedVector2Array([bot_pt, mid_pt, left_pt]), Color(1.55, 0.38, 2.05, 0.92 * a_vis))
	draw_colored_polygon(PackedVector2Array([bot_pt, right_pt, mid_pt]), Color(0.32, 0.72, 1.65, 0.94 * a_vis))

	# 粗暗色赛博描边 + 内部亮白核心菱形
	draw_polyline(PackedVector2Array([top_pt, right_pt, bot_pt, left_pt, top_pt]), Color(0.06, 0.08, 0.16, 0.92 * a_vis), 2.6, true)
	draw_circle(mid_pt, 5.2 * s, Color(2.40, 2.48, 2.55, 0.98 * a_vis))

	# 塔顶 3 格动态 Wi-Fi 满格信号弧
	var wifi_origin: Vector2 = top_pt + Vector2(0.0, -6.0 * s)
	var active_bar: int = int(floorf(_elapsed * 5.0)) % 3
	for bar: int in range(3):
		var br: float = (11.0 + float(bar) * 7.5) * s
		var is_lit: bool = bar <= active_bar
		var bar_col: Color = Color(0.52, 2.35, 1.45, 0.95 * a_vis) if is_lit else Color(0.35, 1.50, 2.0, 0.45 * a_vis)
		draw_arc(wifi_origin, br, -PI * 0.78, -PI * 0.22, 14, bar_col, 2.8 if is_lit else 2.0, true)

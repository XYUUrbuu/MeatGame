class_name SkillCyberDragonEntity
extends Node2D
## 《赛博锦鲤龙魂 · 游龙斩》（S10_DRAGON_DANMAKU_CARP）多节运动学游龙实体：
## - 召唤 1 条（Lv.4+ 召唤金红 + 青紫双生龙魂！）由 14 节运动学骨骼链组成的赛博霓虹锦鲤龙魂，持续 4.5 秒；
## - 龙头自带智能穿敌追踪 + 正弦游动摆尾算法，在怪群间优雅盘旋穿刺撕咬（附带 +25% 暴击加成、单目标 0.35s 撕咬间隔与 Boss 破防失衡）；
## - 具备 22 点星尘拖尾光带、逐节发光鳞片、背鳍、双叉飘逸锦鲤尾、龙角与随风飘舞的赛博龙须！

const SOURCE_ID: StringName = &"S10_DRAGON_DANMAKU_CARP"
const DURATION_SEC: float = 4.50
const SEGMENT_COUNT: int = 14
const SEGMENT_SPACING_PX: float = 15.5
const SPEED_PX: float = 560.0
const TURN_RATE_RAD: float = 6.8
const HIT_RADIUS_PX: float = 34.0
const PER_TARGET_ICD_SEC: float = 0.35
const BONUS_CRIT_CHANCE: float = 0.25
const TRAIL_POINT_COUNT: int = 22

signal dragon_finished(total_hits: int, total_damage: float)

var bite_damage: float = 38.0
var crit_chance: float = 0.10
var palette_variant: int = 0 # 0=炽金红锦鲤龙魂, 1=青紫电光双生龙魂

var _heading: Vector2 = Vector2.RIGHT
var _segments: Array[Vector2] = []
var _trail_points: Array[Vector2] = []
var _target_icds: Dictionary = {} # instance_id (int) -> remaining_sec (float)
var _elapsed: float = 0.0
var _total_hits: int = 0
var _total_damage: float = 0.0
var _finished: bool = false

func configure(
	p_spawn_pos: Vector2,
	p_initial_dir: Vector2,
	p_bite_damage: float,
	p_crit_chance: float = 0.10,
	p_palette_variant: int = 0
) -> void:
	global_position = p_spawn_pos
	_heading = p_initial_dir.normalized() if p_initial_dir.length_squared() > 0.001 else Vector2.RIGHT
	bite_damage = maxf(p_bite_damage, 6.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	palette_variant = p_palette_variant % 2

	_segments.clear()
	_trail_points.clear()
	for i: int in range(SEGMENT_COUNT):
		var seg_pos: Vector2 = p_spawn_pos - _heading * (float(i) * SEGMENT_SPACING_PX * 0.65)
		_segments.append(seg_pos)
	_trail_points.append(p_spawn_pos)
	z_index = 68

func _ready() -> void:
	if _segments.is_empty():
		configure(global_position, Vector2.RIGHT, bite_damage, crit_chance, palette_variant)
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_wpn_katana", 0.14, -2.0, 0.05)
		if palette_variant == 0:
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -52.0), "锦鲤龙魂·游龙斩!", Color(2.35, 1.85, 0.32, 1.0), 27)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_dragon(dt)

## 按战斗逻辑时间推进游龙骨骼链穿敌追踪与撕咬判定（实机与测试共用）；游龙结束当帧返回 true。
func step_dragon(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or _finished:
		return false

	_elapsed += dt
	_tick_target_icds(dt)

	# 1. 智能选敌转向 + 正弦游动摆动
	var desired_dir: Vector2 = _compute_desired_heading()
	var slither_angle: float = sin(_elapsed * 10.5 + float(palette_variant) * PI) * 0.28
	var target_angle: float = desired_dir.angle() + slither_angle
	var cur_angle: float = _heading.angle()
	var angle_diff: float = wrapf(target_angle - cur_angle, -PI, PI)
	var max_step: float = TURN_RATE_RAD * dt
	var next_angle: float = cur_angle + clampf(angle_diff, -max_step, max_step)
	_heading = Vector2.from_angle(next_angle)

	# 2. 推进龙头并求解 14 节运动学骨骼链
	var next_head: Vector2 = _segments[0] + _heading * (SPEED_PX * dt)
	_segments[0] = next_head
	global_position = next_head

	for i: int in range(1, SEGMENT_COUNT):
		var prev: Vector2 = _segments[i - 1]
		var cur: Vector2 = _segments[i]
		var diff: Vector2 = cur - prev
		var dist: float = diff.length()
		if dist > 0.001:
			_segments[i] = prev + (diff / dist) * SEGMENT_SPACING_PX
		else:
			_segments[i] = prev - _heading * SEGMENT_SPACING_PX

	# 记录星尘流光轨迹点
	if _trail_points.is_empty() or _trail_points[0].distance_squared_to(next_head) >= 196.0:
		_trail_points.push_front(next_head)
		if _trail_points.size() > TRAIL_POINT_COUNT:
			_trail_points.resize(TRAIL_POINT_COUNT)

	# 3. 龙头与颈部高速撕咬伤害判定
	_check_dragon_bites()

	queue_redraw()
	if _elapsed >= DURATION_SEC:
		_finished = true
		if is_inside_tree():
			var burst_col: Color = Color(2.35, 1.85, 0.34, 0.95) if palette_variant == 0 else Color(0.35, 2.25, 2.55, 0.95)
			VFXManager.spawn_aura_pulse(global_position, 96.0, burst_col, Color(1.0, 0.42, 0.26, 0.92), 0.30)
		dragon_finished.emit(_total_hits, _total_damage)
		queue_free()
		return true
	return false

func get_total_hits() -> int:
	return _total_hits

func get_segment_count() -> int:
	return _segments.size()

func _tick_target_icds(dt: float) -> void:
	if _target_icds.is_empty():
		return
	var expired_keys: Array[int] = []
	for key_var: Variant in _target_icds.keys():
		var tid: int = int(key_var)
		var rem: float = float(_target_icds[tid]) - dt
		if rem <= 0.0:
			expired_keys.append(tid)
		else:
			_target_icds[tid] = rem
	for tid: int in expired_keys:
		_target_icds.erase(tid)

func _compute_desired_heading() -> Vector2:
	if not is_inside_tree():
		return _heading
	var head: Vector2 = _segments[0]
	var best_ready: EnemyBase = null
	var best_ready_dist_sq: float = 950.0 * 950.0
	var fallback_enemy: EnemyBase = null
	var fallback_dist_sq: float = 950.0 * 950.0

	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if not enemy.is_alive():
			continue
		var d_sq: float = head.distance_squared_to(enemy.global_position)
		if not _target_icds.has(enemy.get_instance_id()):
			if d_sq < best_ready_dist_sq:
				best_ready_dist_sq = d_sq
				best_ready = enemy
		if d_sq < fallback_dist_sq:
			fallback_dist_sq = d_sq
			fallback_enemy = enemy

	if best_ready != null:
		var to_t: Vector2 = best_ready.global_position - head
		if to_t.length_squared() > 4.0:
			return to_t.normalized()
	elif fallback_enemy != null:
		# 周围敌人均处于 0.35s 咬合冷却时，向外侧优雅绕弧盘旋后再度俯冲
		var to_fb: Vector2 = fallback_enemy.global_position - head
		var dist: float = to_fb.length()
		if dist < 130.0:
			var perp_sign: float = 1.0 if palette_variant == 0 else -1.0
			var tangent: Vector2 = Vector2(-to_fb.y, to_fb.x).normalized() * perp_sign
			return (tangent * 0.85 - to_fb.normalized() * 0.35).normalized()
		return to_fb.normalized()

	# 场上无敌时沿顺畅大弧线盘旋
	return _heading.rotated((0.85 if palette_variant == 0 else -0.85) * 0.18)

func _check_dragon_bites() -> void:
	if not is_inside_tree() or _segments.size() < 3:
		return
	var head_pt: Vector2 = _segments[0]
	var neck_pt: Vector2 = _segments[2]
	var spark_col: Color = Color(2.35, 1.90, 0.36, 1.0) if palette_variant == 0 else Color(0.40, 2.25, 2.55, 1.0)

	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if not enemy.is_alive():
			continue
		var tid: int = enemy.get_instance_id()
		if _target_icds.has(tid):
			continue

		var hit_r: float = HIT_RADIUS_PX + enemy.get_hit_radius_px()
		var hit_r_sq: float = hit_r * hit_r
		if enemy.global_position.distance_squared_to(head_pt) > hit_r_sq and enemy.global_position.distance_squared_to(neck_pt) > hit_r_sq:
			continue

		_target_icds[tid] = PER_TARGET_ICD_SEC
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			bite_damage,
			clampf(crit_chance + BONUS_CRIT_CHANCE, 0.0, 1.0),
			2.15,
			true
		)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, enemy)
		if res.accepted and res.final_damage > 0.0:
			if enemy.stagger_enabled:
				enemy.add_stagger_damage(22.0)
			if not enemy.is_boss_enemy:
				enemy.apply_knockback(_heading * 140.0)
			_total_hits += 1
			_total_damage += res.final_damage
			VFXManager.spawn_hit_spark(enemy.global_position, spark_col, 1.05 if res.is_crit else 0.78)

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if alpha_scale <= 0.01 or _segments.size() < 2:
		return

	var spawn_in: float = clampf(_elapsed / 0.18, 0.0, 1.0)
	var fade_out: float = clampf((DURATION_SEC - _elapsed) / 0.35, 0.0, 1.0)
	var vis: float = spawn_in * fade_out
	var a_vis: float = vis * alpha_scale
	if a_vis <= 0.01:
		return

	# 配色方案：0=炽金红锦鲤龙魂，1=青紫电光双生龙魂（精确调校 HDR 使鳞片与墨线锐利不糊白）
	var primary_col: Color = Color(1.62, 1.18, 0.22, 1.0) if palette_variant == 0 else Color(0.24, 1.56, 1.92, 1.0)
	var accent_col: Color = Color(1.74, 0.34, 0.20, 1.0) if palette_variant == 0 else Color(1.48, 0.30, 1.78, 1.0)
	var whisker_col: Color = Color(0.38, 1.80, 2.15, 0.96) if palette_variant == 0 else Color(1.88, 1.50, 0.34, 0.96)
	var belly_col: Color = Color(1.78, 1.72, 1.32, 0.94) if palette_variant == 0 else Color(1.42, 1.82, 2.02, 0.94)

	# 1. 星尘拖尾流光带
	if _trail_points.size() >= 2:
		for t: int in range(_trail_points.size() - 1):
			var frac: float = 1.0 - float(t) / float(_trail_points.size())
			var lp0: Vector2 = _trail_points[t] - global_position
			var lp1: Vector2 = _trail_points[t + 1] - global_position
			draw_line(lp0, lp1, Color(primary_col.r, primary_col.g, primary_col.b, 0.30 * frac * a_vis), 15.0 * frac, true)
			if t % 2 == 0:
				var spark_off: Vector2 = Vector2(sin(_elapsed * 7.0 + float(t) * 2.1), cos(_elapsed * 6.0 + float(t) * 1.7)) * (10.0 * frac)
				draw_circle(lp0 + spark_off, 2.6 * frac, Color(belly_col.r, belly_col.g, belly_col.b, 0.85 * frac * a_vis))

	# 2. 双叉飘逸锦鲤尾鳍（两个独立 3 顶点凸三角形，绝对不会 Vulkan 三角化报错）
	var tail_idx: int = _segments.size() - 1
	var tail_pos: Vector2 = _segments[tail_idx] - global_position
	var tail_prev: Vector2 = _segments[tail_idx - 1] - global_position
	var tail_back: Vector2 = (tail_pos - tail_prev).normalized() if tail_pos.distance_squared_to(tail_prev) > 0.01 else -_heading
	var wag: float = sin(_elapsed * 16.0 + float(palette_variant) * 1.6) * 0.28
	var lobe_up: Vector2 = tail_pos + (tail_back.rotated(0.45 + wag)) * (30.0 * vis)
	var lobe_dn: Vector2 = tail_pos + (tail_back.rotated(-0.45 + wag)) * (30.0 * vis)
	var tail_mid: Vector2 = tail_pos + tail_back * (11.0 * vis)
	draw_colored_polygon(PackedVector2Array([tail_pos, lobe_up, tail_mid]), Color(accent_col.r, accent_col.g, accent_col.b, 0.90 * a_vis))
	draw_colored_polygon(PackedVector2Array([tail_pos, tail_mid, lobe_dn]), Color(primary_col.r, primary_col.g, primary_col.b, 0.90 * a_vis))

	# 3. 14 节发光龙身与侧鳍（从尾到头绘制，呈现立体重叠鳞片感）
	for i: int in range(tail_idx, 0, -1):
		var u: float = float(i) / float(tail_idx) # 0=近头, 1=尾部
		var seg_local: Vector2 = _segments[i] - global_position
		var prev_local: Vector2 = _segments[i - 1] - global_position
		var seg_dir: Vector2 = (prev_local - seg_local).normalized() if prev_local.distance_squared_to(seg_local) > 0.01 else _heading
		var seg_perp: Vector2 = Vector2(-seg_dir.y, seg_dir.x)
		var seg_r: float = lerpf(15.5, 5.2, pow(u, 0.82)) * vis

		# 背侧火焰流光鳍（每隔 3 节一对独立 3 顶点凸三角）
		if i == 3 or i == 6 or i == 9:
			var fin_len: float = seg_r * 1.95
			var f_l: Vector2 = seg_local + seg_perp * (seg_r * 0.7)
			var f_r: Vector2 = seg_local - seg_perp * (seg_r * 0.7)
			var f_back: Vector2 = seg_local - seg_dir * fin_len
			draw_colored_polygon(PackedVector2Array([f_l, f_l + seg_perp * (fin_len * 0.55) - seg_dir * (fin_len * 0.85), f_back]), Color(accent_col.r, accent_col.g, accent_col.b, 0.82 * a_vis))
			draw_colored_polygon(PackedVector2Array([f_r, f_back, f_r - seg_perp * (fin_len * 0.55) - seg_dir * (fin_len * 0.85)]), Color(accent_col.r, accent_col.g, accent_col.b, 0.82 * a_vis))

		# 外层 HDR 光晕 + 粗墨边 + 鳞片主体 + 亮心高光
		draw_circle(seg_local, seg_r * 1.48, Color(primary_col.r, primary_col.g, primary_col.b, 0.24 * a_vis))
		draw_circle(seg_local, seg_r + 2.2, Color(0.08, 0.06, 0.14, 0.88 * a_vis))
		var body_col: Color = primary_col.lerp(accent_col, 0.55 if (i % 2 == 1) else 0.12)
		draw_circle(seg_local, seg_r, Color(body_col.r, body_col.g, body_col.b, 0.96 * a_vis))
		draw_circle(seg_local + seg_dir * (seg_r * 0.22), seg_r * 0.45, Color(belly_col.r, belly_col.g, belly_col.b, 0.78 * a_vis))

	# 4. 霸气赛博龙头（局部坐标原点 = 龙头中心）
	var h_dir: Vector2 = _heading
	var h_perp: Vector2 = Vector2(-h_dir.y, h_dir.x)
	var head_r: float = 18.0 * vis

	# 龙头背后耀眼灵气环
	draw_circle(Vector2.ZERO, head_r * 1.85, Color(primary_col.r, primary_col.g, primary_col.b, 0.34 * a_vis))

	# 两侧弯曲发光龙角
	for horn_sgn: float in [-1.0, 1.0]:
		var h_p0: Vector2 = h_perp * (head_r * 0.55 * horn_sgn) - h_dir * (head_r * 0.25)
		var h_p1: Vector2 = h_perp * (head_r * 1.25 * horn_sgn) - h_dir * (head_r * 0.95)
		var h_p2: Vector2 = h_perp * (head_r * 1.55 * horn_sgn) - h_dir * (head_r * 1.85)
		draw_polyline(PackedVector2Array([h_p0, h_p1, h_p2]), Color(belly_col.r, belly_col.g, belly_col.b, 0.96 * a_vis), 3.6 * vis, true)

	# 龙头主体 + 锋利龙吻（凸圆 + 3 顶点凸三角）
	draw_circle(Vector2.ZERO, head_r + 2.6, Color(0.08, 0.06, 0.14, 0.94 * a_vis))
	draw_circle(Vector2.ZERO, head_r, Color(primary_col.r, primary_col.g, primary_col.b, 0.98 * a_vis))
	var snout_tip: Vector2 = h_dir * (head_r * 1.65)
	var snout_l: Vector2 = h_dir * (head_r * 0.35) + h_perp * (head_r * 0.78)
	var snout_r: Vector2 = h_dir * (head_r * 0.35) - h_perp * (head_r * 0.78)
	draw_colored_polygon(PackedVector2Array([snout_tip, snout_l, snout_r]), Color(accent_col.r, accent_col.g, accent_col.b, 0.98 * a_vis))
	draw_polyline(PackedVector2Array([snout_l, snout_tip, snout_r]), Color(0.08, 0.06, 0.14, 0.90 * a_vis), 2.4, true)

	# 两条随风舞动的赛博电光龙须
	for w_sgn: float in [-1.0, 1.0]:
		var w_pts: PackedVector2Array = PackedVector2Array()
		for k: int in range(5):
			var kf: float = float(k) / 4.0
			var wave: float = sin(_elapsed * 14.0 - kf * 4.0 + w_sgn) * (9.0 * kf * vis)
			var pt: Vector2 = h_dir * (head_r * (1.15 - kf * 2.15)) + h_perp * ((head_r * (0.55 + kf * 1.25)) * w_sgn + wave)
			w_pts.append(pt)
		draw_polyline(w_pts, Color(whisker_col.r, whisker_col.g, whisker_col.b, whisker_col.a * a_vis), 2.5 * vis, true)

	# 双目炽亮龙睛
	for e_sgn: float in [-1.0, 1.0]:
		var eye_pos: Vector2 = h_dir * (head_r * 0.42) + h_perp * (head_r * 0.46 * e_sgn)
		draw_circle(eye_pos, 4.6 * vis, Color(0.08, 0.06, 0.14, 0.95 * a_vis))
		draw_circle(eye_pos, 3.0 * vis, Color(2.50, 2.55, 2.55, 1.0 * a_vis))

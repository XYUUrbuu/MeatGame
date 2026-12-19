class_name WeaponDingChainEntity
extends Node2D
## 《已读不回 · 夺命连环钉》（W05）与超武《全员已读 · 赛博群轰炸》（W05_EVO）连锁弹射与赛博钉钉网实体：
## - 高速发射红色「@所有人 / 99+」未读气泡弹体，命中后在 340px 半径内向尚未命中的敌人高速连锁弹射；
## - W05 Lv.1~5 弹射 3 / 4 / 5 / 6 / 7 次，每次弹射伤害递增 +12%，并施加 2.5s +15% 焦虑易伤（仅刷新时长不叠加）；
## - W05_EVO 弹射次数提升至 9 次，每次弹射路径在地面保留高亮红线构成「赛博钉钉网」持续 2.6s，到期全网引爆（覆盖网内及线上 56px 宽度）。

const SOURCE_ID_BASE: StringName = &"W05"
const SOURCE_ID_EVO: StringName = &"W05_EVO"
const BOUNCE_RADIUS_PX: float = 340.0
const BOUNCE_DAMAGE_GROWTH: float = 0.12
const VULN_MULTIPLIER: float = 1.15
const VULN_DURATION_SEC: float = 2.5
const BUBBLE_SPEED_PX: float = 1120.0
const BUBBLE_HIT_RADIUS_PX: float = 24.0
const WEB_DURATION_SEC: float = 2.6
const WEB_LINE_HALF_WIDTH_PX: float = 28.0
const WEB_DETONATE_DMG_MULT: float = 1.85
const FADE_DURATION_SEC: float = 0.34
const MAX_FLIGHT_TIME_SEC: float = 1.20
const DING_VFX_PATH: String = "res://assets/art/vfx_w05_ding_chain.png"

static var _cached_ding_tex: Texture2D = null

signal hit_recorded(target: Node2D, bounce_index: int, final_damage: float)
signal web_detonated(hit_count: int, total_damage: float)
signal completed(total_hits: int)

var source_id: StringName = SOURCE_ID_BASE
var is_evo: bool = false
var base_damage: float = 28.0
var crit_chance: float = 0.10
var max_bounces: int = 3
var forced_crit_roll: float = -1.0
var forced_super_crit_roll: float = -1.0

var _current_target: Node2D = null
var _fallback_dir: Vector2 = Vector2.RIGHT
var _hit_target_ids: Dictionary = {}
var _bounce_index: int = 0
var _total_hits: int = 0
var _flight_elapsed: float = 0.0
var _bouncing_done: bool = false
var _web_active: bool = false
var _web_elapsed: float = 0.0
var _web_detonated_flag: bool = false
var _fade_elapsed: float = 0.0
var _finished: bool = false

var _segments: Array[Dictionary] = []
var _web_points: Array[Vector2] = []
var _trail_points: Array[Vector2] = []
var _override_enemies: Array[Node2D] = []
var _use_override_enemies: bool = false

## 返回 W05「已读不回 · 夺命连环钉」攻击特效透明抠图贴图（vfx_w05_ding_chain.png）。
static func get_ding_vfx_texture() -> Texture2D:
	if _cached_ding_tex != null:
		return _cached_ding_tex
	if ResourceLoader.exists(DING_VFX_PATH):
		var loaded: Resource = ResourceLoader.load(DING_VFX_PATH)
		if loaded is Texture2D:
			_cached_ding_tex = loaded as Texture2D
			return _cached_ding_tex
	var abs_p: String = ProjectSettings.globalize_path(DING_VFX_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_ding_tex = ImageTexture.create_from_image(img)
			return _cached_ding_tex
	return null

func configure(
	p_origin: Vector2,
	p_initial_target: Node2D,
	p_fallback_dir: Vector2,
	p_damage: float,
	p_crit_chance: float,
	p_max_bounces: int,
	p_is_evo: bool,
	p_forced_crit_roll: float = -1.0,
	p_forced_super_crit_roll: float = -1.0,
	p_override_enemies: Array[Node2D] = [],
	p_use_override_enemies: bool = false
) -> void:
	global_position = p_origin
	_current_target = p_initial_target
	_fallback_dir = p_fallback_dir.normalized() if p_fallback_dir.length_squared() > 0.0001 else Vector2.RIGHT
	base_damage = maxf(p_damage, 1.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	max_bounces = maxi(p_max_bounces, 1)
	is_evo = p_is_evo
	source_id = SOURCE_ID_EVO if is_evo else SOURCE_ID_BASE
	forced_crit_roll = p_forced_crit_roll
	forced_super_crit_roll = p_forced_super_crit_roll
	_override_enemies = p_override_enemies.duplicate()
	_use_override_enemies = p_use_override_enemies
	z_index = 64
	_trail_points.clear()
	_trail_points.append(p_origin)

func _ready() -> void:
	queue_redraw()

func _exit_tree() -> void:
	_current_target = null
	_override_enemies.clear()
	_segments.clear()
	_web_points.clear()
	_trail_points.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_ding_chain(dt)

## 推进未读气泡弹射、赛博钉钉网倒计时与全网引爆（实机与单测共用）。
func step_ding_chain(dt: float) -> void:
	if _finished or dt <= 0.0:
		return

	if not _bouncing_done:
		_step_bubble_flight(dt)
	elif _web_active and not _web_detonated_flag:
		_web_elapsed += dt
		if _web_elapsed >= WEB_DURATION_SEC:
			_detonate_cyber_web()
	else:
		_fade_elapsed += dt
		if _fade_elapsed >= FADE_DURATION_SEC:
			_finished = true
			completed.emit(_total_hits)
			queue_free()
			return
	queue_redraw()

func get_total_hits() -> int:
	return _total_hits

func get_bounce_count() -> int:
	return maxi(_total_hits - 1, 0)

func is_web_active() -> bool:
	return _web_active and not _web_detonated_flag

func has_web_detonated() -> bool:
	return _web_detonated_flag

func get_segment_count() -> int:
	return _segments.size()

func _step_bubble_flight(dt: float) -> void:
	_flight_elapsed += dt
	var step_dist: float = BUBBLE_SPEED_PX * dt

	if _current_target != null and is_instance_valid(_current_target) and _is_target_alive(_current_target):
		var target_pos: Vector2 = _current_target.global_position
		var to_t: Vector2 = target_pos - global_position
		var dist: float = to_t.length()
		var hit_r: float = BUBBLE_HIT_RADIUS_PX + _get_target_radius(_current_target)
		if dist <= step_dist + hit_r:
			var prev_pos: Vector2 = global_position
			global_position = target_pos
			_record_segment(prev_pos, target_pos)
			_apply_hit_and_advance(_current_target)
			return
		var dir: Vector2 = to_t / maxf(dist, 0.001)
		global_position += dir * step_dist
		_append_trail(global_position)
	else:
		# 当前目标失效，尝试就近寻找下一个未命中目标；若无则沿方向飞行并尽快结束
		var next_t: Node2D = _find_next_target(global_position, BOUNCE_RADIUS_PX)
		if next_t != null:
			_current_target = next_t
			return
		global_position += _fallback_dir * step_dist
		_append_trail(global_position)
		if _flight_elapsed >= 0.35 or _total_hits > 0:
			_finish_bouncing_phase()
			return

	if _flight_elapsed >= MAX_FLIGHT_TIME_SEC:
		_finish_bouncing_phase()

func _apply_hit_and_advance(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		_finish_bouncing_phase()
		return
	var tid: int = target.get_instance_id()
	_hit_target_ids[tid] = true
	var dmg_mult: float = pow(1.0 + BOUNCE_DAMAGE_GROWTH, float(_bounce_index))
	var deal_dmg: float = base_damage * dmg_mult
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		source_id,
		deal_dmg,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(
		ctx,
		target,
		forced_crit_roll,
		forced_super_crit_roll
	)
	if res.accepted:
		if target is EnemyBase and is_instance_valid(target):
			var eb: EnemyBase = target as EnemyBase
			eb.apply_vulnerability(VULN_MULTIPLIER, VULN_DURATION_SEC)
		if is_inside_tree():
			VFXManager.spawn_hit_spark(
				target.global_position,
				Color(2.25, 0.30, 0.38, 1.0) if is_evo else Color(2.15, 0.38, 0.42, 1.0),
				1.15 if is_evo else 0.90
			)
			if _bounce_index == 0:
				VFXManager.spawn_comic_pop(
					target.global_position + Vector2(0.0, -36.0),
					"@所有人" if is_evo else "钉!",
					Color(1.0, 0.34, 0.42, 1.0),
					22 if is_evo else 18
				)
			elif _bounce_index % 2 == 0:
				VFXManager.spawn_comic_pop(
					target.global_position + Vector2(0.0, -34.0),
					"99+%d" % _bounce_index,
					Color(1.0, 0.56, 0.46, 1.0),
					17
				)
		_total_hits += 1
		hit_recorded.emit(target, _bounce_index, res.final_damage)

	if _bounce_index >= max_bounces:
		_finish_bouncing_phase()
		return

	var next_target: Node2D = _find_next_target(global_position, BOUNCE_RADIUS_PX)
	if next_target == null:
		_finish_bouncing_phase()
		return

	_bounce_index += 1
	_current_target = next_target
	_flight_elapsed = 0.0

func _finish_bouncing_phase() -> void:
	_bouncing_done = true
	_current_target = null
	if is_evo and not _segments.is_empty():
		_web_active = true
		_web_elapsed = 0.0
	else:
		_web_active = false
		_fade_elapsed = 0.0

func _detonate_cyber_web() -> void:
	_web_detonated_flag = true
	_web_active = false
	_fade_elapsed = 0.0

	var enemies: Array[Node2D] = _gather_enemies()
	var hull: PackedVector2Array = _build_convex_hull(_web_points)
	var detonate_dmg: float = base_damage * WEB_DETONATE_DMG_MULT
	var hit_count: int = 0
	var total_dmg: float = 0.0

	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		var pos: Vector2 = enemy.global_position
		var hit_r: float = _get_target_radius(enemy)
		var inside: bool = _is_point_in_web(pos, hit_r, hull)
		if not inside:
			continue
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID_EVO,
			detonate_dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(
			ctx,
			enemy,
			forced_crit_roll,
			forced_super_crit_roll
		)
		if res.accepted:
			hit_count += 1
			total_dmg += res.final_damage
			if enemy is EnemyBase and is_instance_valid(enemy):
				(enemy as EnemyBase).apply_vulnerability(VULN_MULTIPLIER, VULN_DURATION_SEC)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(pos, Color(2.35, 0.28, 0.42, 1.0), 1.35)

	if is_inside_tree():
		var centroid: Vector2 = _compute_web_centroid()
		VFXManager.spawn_aura_pulse(
			centroid,
			190.0,
			Color(2.25, 0.24, 0.36, 0.96),
			Color(2.15, 0.72, 0.28, 0.90),
			0.42
		)
		VFXManager.add_camera_trauma(0.20)
		var pop_label: String = "全员已读 ×%d!" % hit_count if hit_count > 1 else "群轰炸引爆!"
		VFXManager.spawn_comic_pop(centroid + Vector2(0.0, -48.0), pop_label, Color(1.0, 0.36, 0.44, 1.0), 30)
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.05, 0.5, 0.06)

	web_detonated.emit(hit_count, total_dmg)

func _is_point_in_web(point: Vector2, target_radius: float, hull: PackedVector2Array) -> bool:
	var max_line_dist: float = WEB_LINE_HALF_WIDTH_PX + target_radius
	var max_line_dist_sq: float = max_line_dist * max_line_dist
	for seg: Dictionary in _segments:
		var a: Vector2 = seg["a"] as Vector2
		var b: Vector2 = seg["b"] as Vector2
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		if point.distance_squared_to(closest) <= max_line_dist_sq:
			return true
	if hull.size() >= 3 and Geometry2D.is_point_in_polygon(point, hull):
		return true
	return false

func _build_convex_hull(points: Array[Vector2]) -> PackedVector2Array:
	if points.size() < 3:
		return PackedVector2Array()
	var packed: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in points:
		packed.append(p)
	return Geometry2D.convex_hull(packed)

func _compute_web_centroid() -> Vector2:
	if _web_points.is_empty():
		return global_position
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in _web_points:
		sum += p
	return sum / float(_web_points.size())

func _record_segment(from_pos: Vector2, to_pos: Vector2) -> void:
	if _total_hits == 0 and not is_evo:
		_segments.append({"a": from_pos, "b": to_pos})
		return
	if _web_points.is_empty():
		_web_points.append(from_pos)
	_web_points.append(to_pos)
	_segments.append({"a": from_pos, "b": to_pos})

func _append_trail(world_pos: Vector2) -> void:
	_trail_points.append(world_pos)
	if _trail_points.size() > 14:
		_trail_points.pop_front()

func _find_next_target(from_pos: Vector2, radius: float) -> Node2D:
	var enemies: Array[Node2D] = _gather_enemies()
	var best: Node2D = null
	var best_d2: float = radius * radius
	for e: Node2D in enemies:
		if e == null or not is_instance_valid(e) or not _is_target_alive(e):
			continue
		if _hit_target_ids.has(e.get_instance_id()):
			continue
		var d2: float = from_pos.distance_squared_to(e.global_position)
		if d2 <= best_d2:
			best_d2 = d2
			best = e
	return best

func _gather_enemies() -> Array[Node2D]:
	if _use_override_enemies:
		return _override_enemies
	var result: Array[Node2D] = []
	if is_inside_tree():
		for n: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if n is Node2D and is_instance_valid(n):
				result.append(n as Node2D)
	return result

func _is_target_alive(node: Node2D) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.has_method(&"is_alive"):
		return bool(node.call(&"is_alive"))
	return true

func _get_target_radius(node: Node2D) -> float:
	if node != null and is_instance_valid(node) and node.has_method(&"get_hit_radius_px"):
		return float(node.call(&"get_hit_radius_px"))
	return 18.0

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade: float = 1.0 if not _bouncing_done or _web_active else clampf(1.0 - _fade_elapsed / FADE_DURATION_SEC, 0.0, 1.0)
	var a_scale: float = op * fade
	if a_scale <= 0.01:
		return

	# 1. 绘制连锁轨迹 / 赛博钉钉网红线
	var pulse: float = 0.5 + 0.5 * sin((_web_elapsed + _flight_elapsed) * 16.0)
	var urgent: float = clampf(_web_elapsed / WEB_DURATION_SEC, 0.0, 1.0) if _web_active else 0.0
	for seg: Dictionary in _segments:
		var la: Vector2 = (seg["a"] as Vector2) - global_position
		var lb: Vector2 = (seg["b"] as Vector2) - global_position
		if is_evo:
			# 56px 宽带半透明警告底光 + 高亮霓虹红核心激光线
			draw_line(la, lb, Color(1.65, 0.14, 0.24, (0.12 + 0.14 * urgent) * a_scale), WEB_LINE_HALF_WIDTH_PX * 2.0, true)
			draw_line(la, lb, Color(2.25, 0.22, 0.34, (0.72 + 0.24 * pulse) * a_scale), 4.6 + 2.4 * urgent, true)
			draw_line(la, lb, Color(2.55, 0.88, 0.86, 0.88 * a_scale), 1.8, true)
			draw_circle(lb, 7.0 + 3.0 * pulse, Color(2.35, 0.32, 0.42, 0.85 * a_scale))
		else:
			draw_line(la, lb, Color(2.15, 0.28, 0.36, 0.65 * a_scale), 3.4, true)
			draw_line(la, lb, Color(2.50, 0.85, 0.85, 0.80 * a_scale), 1.4, true)

	# 2. 绘制高速飞行中的「钉钉机器人 @所有人」抠图弹体（缺失时回退程序化未读红泡）
	if not _bouncing_done:
		var ding_tex: Texture2D = get_ding_vfx_texture()
		if ding_tex != null:
			var draw_w: float = 112.0 if is_evo else 92.0
			var tex_w: float = maxf(float(ding_tex.get_width()), 1.0)
			var tex_h: float = maxf(float(ding_tex.get_height()), 1.0)
			var draw_h: float = draw_w * (tex_h / tex_w)
			var wobble: float = sin(_flight_elapsed * 22.0) * 0.08
			var glow_col: Color = Color(2.25, 0.22, 0.36, 0.26 * a_scale) if is_evo else Color(1.95, 0.30, 0.42, 0.22 * a_scale)
			draw_set_transform(Vector2.ZERO, wobble, Vector2.ONE)
			# 轻柔霓虹外发光底衬，保证暗场高可读且不遮挡敌方弹幕
			draw_rect(Rect2(-draw_w * 0.54, -draw_h * 0.54, draw_w * 1.08, draw_h * 1.08), glow_col, true)
			var tint: Color = Color(1.08, 0.94, 0.96, 0.96 * a_scale) if is_evo else Color(1.0, 1.0, 1.0, 0.96 * a_scale)
			draw_texture_rect(ding_tex, Rect2(-draw_w * 0.5, -draw_h * 0.5, draw_w, draw_h), false, tint)
			# 右上角未读红点脉冲
			var badge_pos: Vector2 = Vector2(draw_w * 0.48, -draw_h * 0.44)
			draw_circle(badge_pos, 6.2 + 1.4 * pulse, Color(2.45, 0.20, 0.28, 0.96 * a_scale))
			draw_arc(badge_pos, 6.2 + 1.4 * pulse, 0.0, TAU, 16, Color(2.50, 2.40, 2.40, 0.92 * a_scale), 1.4, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var r: float = 17.0 if is_evo else 14.0
			draw_circle(Vector2.ZERO, r + 6.0, Color(2.20, 0.20, 0.30, 0.30 * a_scale))
			draw_circle(Vector2.ZERO, r, Color(0.96, 0.16, 0.24, 0.96 * a_scale))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(2.50, 0.82, 0.84, 0.98 * a_scale), 2.4, true)
			var tail: PackedVector2Array = PackedVector2Array([
				Vector2(-r * 0.65, r * 0.45),
				Vector2(-r * 1.15, r * 1.05),
				Vector2(-r * 0.15, r * 0.78),
			])
			draw_colored_polygon(tail, Color(0.96, 0.16, 0.24, 0.96 * a_scale))
			draw_circle(Vector2(r * 0.68, -r * 0.68), 5.5, Color(2.40, 2.35, 2.35, 0.96 * a_scale))
			draw_circle(Vector2(r * 0.68, -r * 0.68), 3.2, Color(2.35, 0.22, 0.30, 0.98 * a_scale))
			draw_arc(Vector2.ZERO, r * 0.42, 0.0, TAU, 16, Color(2.50, 2.45, 2.45, 0.95 * a_scale), 2.0, true)

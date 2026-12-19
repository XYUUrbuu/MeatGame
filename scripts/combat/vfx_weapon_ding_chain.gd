class_name WeaponDingChainEntity
extends Node2D
## 《已读不回 · 夺命连环钉》（W05）与超武《全员已读 · 赛博群轰炸》（W05_EVO）范围弹窗点名与赛博钉钉网实体：
## - 触发时在一定范围内按短错峰节奏依次点名周围敌人，在每个敌人右上角弹出「钉钉机器人 @所有人」透明抠图弹窗（每个弹窗独立存在 0.6s）并立即结算伤害；
## - W05 Lv.1~5 覆盖 4 / 5 / 6 / 7 / 8 名敌人（首发 + 3~7 次连环点名），每次伤害递增 +12%，并施加 2.5s +15% 焦虑易伤（仅刷新时长不叠加）；
## - W05_EVO 覆盖上限提升至 10 名敌人（首发 + 9 次连环），并在点名路径保留高亮红线构成「赛博钉钉网」持续 2.6s，到期全网引爆（覆盖网内及线上 56px 宽度）。

const SOURCE_ID_BASE: StringName = &"W05"
const SOURCE_ID_EVO: StringName = &"W05_EVO"
const BOUNCE_RADIUS_PX: float = 340.0
const POPUP_RANGE_PX: float = 480.0
const POPUP_RANGE_EVO_PX: float = 560.0
const POPUP_DURATION_SEC: float = 0.60
const POPUP_STAGGER_SEC: float = 0.055
const BOUNCE_DAMAGE_GROWTH: float = 0.12
const VULN_MULTIPLIER: float = 1.15
const VULN_DURATION_SEC: float = 2.5
const WEB_DURATION_SEC: float = 2.6
const WEB_LINE_HALF_WIDTH_PX: float = 28.0
const WEB_DETONATE_DMG_MULT: float = 1.85
const FADE_DURATION_SEC: float = 0.28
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
var _spawned_popup_count: int = 0
var _last_hit_pos: Vector2 = Vector2.ZERO
var _stagger_timer: float = 0.0
var _bouncing_done: bool = false
var _web_active: bool = false
var _web_elapsed: float = 0.0
var _web_detonated_flag: bool = false
var _fade_elapsed: float = 0.0
var _finished: bool = false

var _popups: Array[Dictionary] = []
var _segments: Array[Dictionary] = []
var _web_points: Array[Vector2] = []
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
	_last_hit_pos = p_origin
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
	_stagger_timer = 0.0
	z_index = 68

func _ready() -> void:
	queue_redraw()

func _exit_tree() -> void:
	_current_target = null
	_override_enemies.clear()
	_popups.clear()
	_segments.clear()
	_web_points.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_ding_chain(dt)

## 推进范围内敌人右上角弹窗点名、弹窗 0.6s 生命周期与超武赛博钉钉网引爆（实机与单测共用）。
func step_ding_chain(dt: float) -> void:
	if _finished or dt <= 0.0:
		return

	_advance_popups(dt)

	if not _bouncing_done:
		_step_popup_dispatch(dt)
	elif _web_active and not _web_detonated_flag:
		_web_elapsed += dt
		if _web_elapsed >= WEB_DURATION_SEC:
			_detonate_cyber_web()
	else:
		if _popups.is_empty():
			_fade_elapsed += dt
			if _fade_elapsed >= FADE_DURATION_SEC or not is_evo:
				_finished = true
				completed.emit(_total_hits)
				queue_free()
				return
	queue_redraw()

func get_total_hits() -> int:
	return _total_hits

func get_bounce_count() -> int:
	return maxi(_total_hits - 1, 0)

func get_popup_duration_sec() -> float:
	return POPUP_DURATION_SEC

func get_active_popup_count() -> int:
	return _popups.size()

func get_spawned_popup_count() -> int:
	return _spawned_popup_count

func is_web_active() -> bool:
	return _web_active and not _web_detonated_flag

func has_web_detonated() -> bool:
	return _web_detonated_flag

func get_segment_count() -> int:
	return _segments.size()

func _advance_popups(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for popup: Dictionary in _popups:
		var elapsed: float = float(popup["elapsed"]) + dt
		if elapsed >= POPUP_DURATION_SEC:
			continue
		var ref_var: Variant = popup.get("target_ref", null)
		if ref_var is WeakRef:
			var obj: Variant = (ref_var as WeakRef).get_ref()
			if obj != null and is_instance_valid(obj) and obj is Node2D:
				var tgt: Node2D = obj as Node2D
				if _is_target_alive(tgt):
					popup["last_pos"] = tgt.global_position
		popup["elapsed"] = elapsed
		keep.append(popup)
	_popups = keep

func _step_popup_dispatch(dt: float) -> void:
	_stagger_timer -= dt
	if _stagger_timer > 0.0:
		return

	var target: Node2D = _pick_next_target()
	if target == null:
		_finish_bouncing_phase()
		return

	var prev_pos: Vector2 = _last_hit_pos
	var target_pos: Vector2 = target.global_position
	if _total_hits > 0 or is_evo:
		_record_segment(prev_pos, target_pos)
	_last_hit_pos = target_pos
	_apply_hit_and_spawn_popup(target)

	if _bounce_index >= max_bounces:
		_finish_bouncing_phase()
		return

	_bounce_index += 1
	_stagger_timer = POPUP_STAGGER_SEC

func _pick_next_target() -> Node2D:
	if _total_hits == 0 and _current_target != null and is_instance_valid(_current_target) and _is_target_alive(_current_target):
		if not _hit_target_ids.has(_current_target.get_instance_id()):
			var chosen: Node2D = _current_target
			_current_target = null
			return chosen
	_current_target = null
	var search_range: float = POPUP_RANGE_EVO_PX if is_evo else POPUP_RANGE_PX
	var next_in_range: Node2D = _find_next_target(global_position, search_range)
	if next_in_range != null:
		return next_in_range
	return _find_next_target(_last_hit_pos, BOUNCE_RADIUS_PX)

func _apply_hit_and_spawn_popup(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var tid: int = target.get_instance_id()
	var initial_pos: Vector2 = target.global_position
	var hit_r: float = _get_target_radius(target)
	var target_ref: WeakRef = weakref(target)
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

	_popups.append({
		"target_ref": target_ref,
		"last_pos": initial_pos,
		"hit_r": hit_r,
		"elapsed": 0.0,
		"index": _bounce_index,
	})
	_spawned_popup_count += 1

	if res.accepted:
		if is_instance_valid(target) and target is EnemyBase:
			var eb: EnemyBase = target as EnemyBase
			eb.apply_vulnerability(VULN_MULTIPLIER, VULN_DURATION_SEC)
		if is_inside_tree():
			VFXManager.spawn_hit_spark(
				initial_pos,
				Color(2.25, 0.30, 0.38, 1.0) if is_evo else Color(2.15, 0.38, 0.42, 1.0),
				1.18 if is_evo else 0.95
			)
		_total_hits += 1
		var emit_target: Node2D = target if is_instance_valid(target) else null
		hit_recorded.emit(emit_target, _bounce_index, res.final_damage)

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
			if is_instance_valid(enemy) and enemy is EnemyBase:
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
	if _web_points.is_empty():
		_web_points.append(from_pos)
	_web_points.append(to_pos)
	_segments.append({"a": from_pos, "b": to_pos})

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
	if op <= 0.01:
		return

	var line_fade: float = 1.0 if (not _bouncing_done or _web_active or not _popups.is_empty()) else clampf(1.0 - _fade_elapsed / FADE_DURATION_SEC, 0.0, 1.0)
	var line_alpha: float = op * line_fade
	var pulse: float = 0.5 + 0.5 * sin((_web_elapsed + float(_spawned_popup_count) * 0.13) * 16.0)
	var urgent: float = clampf(_web_elapsed / WEB_DURATION_SEC, 0.0, 1.0) if _web_active else 0.0

	# 1. 绘制连环点名脉冲线 / 超武「赛博钉钉网」
	if line_alpha > 0.01:
		for seg: Dictionary in _segments:
			var la: Vector2 = (seg["a"] as Vector2) - global_position
			var lb: Vector2 = (seg["b"] as Vector2) - global_position
			if is_evo:
				draw_line(la, lb, Color(1.65, 0.14, 0.24, (0.12 + 0.14 * urgent) * line_alpha), WEB_LINE_HALF_WIDTH_PX * 2.0, true)
				draw_line(la, lb, Color(2.25, 0.22, 0.34, (0.72 + 0.24 * pulse) * line_alpha), 4.6 + 2.4 * urgent, true)
				draw_line(la, lb, Color(2.55, 0.88, 0.86, 0.88 * line_alpha), 1.8, true)
				draw_circle(lb, 7.0 + 3.0 * pulse, Color(2.35, 0.32, 0.42, 0.85 * line_alpha))
			else:
				draw_line(la, lb, Color(2.05, 0.32, 0.42, 0.38 * line_alpha), 2.8, true)
				draw_line(la, lb, Color(2.45, 0.86, 0.88, 0.55 * line_alpha), 1.2, true)

	# 2. 在每个受击敌人右上角绘制独立持续 0.6s 的「钉钉机器人 @所有人」弹窗
	var ding_tex: Texture2D = get_ding_vfx_texture()
	var base_w: float = 152.0 if is_evo else 134.0
	var aspect: float = 150.0 / 384.0
	if ding_tex != null and ding_tex.get_width() > 0:
		aspect = float(ding_tex.get_height()) / float(ding_tex.get_width())
	var base_h: float = base_w * aspect

	for popup: Dictionary in _popups:
		var elapsed: float = float(popup["elapsed"])
		var t: float = clampf(elapsed / POPUP_DURATION_SEC, 0.0, 1.0)
		var world_pos: Vector2 = popup["last_pos"] as Vector2
		var hit_r: float = float(popup["hit_r"])
		var local_enemy: Vector2 = world_pos - global_position

		# Q 弹进场 (0~0.09s) -> 清晰停留 (0.09~0.46s) -> 上浮淡出 (0.46~0.60s)
		var pop_scale: float = 1.0
		var pop_alpha: float = 0.96
		var float_y: float = 0.0
		if elapsed < 0.09:
			var k: float = elapsed / 0.09
			pop_scale = lerpf(0.35, 1.15, k)
			pop_alpha = lerpf(0.25, 0.98, k)
		elif elapsed < 0.16:
			var k2: float = (elapsed - 0.09) / 0.07
			pop_scale = lerpf(1.15, 1.0, k2)
		elif elapsed > 0.46:
			var k3: float = clampf((elapsed - 0.46) / 0.14, 0.0, 1.0)
			pop_alpha = lerpf(0.96, 0.0, k3)
			float_y = -14.0 * k3
		var final_a: float = op * pop_alpha
		if final_a <= 0.01:
			continue

		var draw_w: float = base_w * pop_scale
		var draw_h: float = base_h * pop_scale
		# 固定锚在敌人右上角，留出清晰间距避免遮挡角色本体
		var anchor_center: Vector2 = local_enemy + Vector2(hit_r + draw_w * 0.44 + 8.0, -(hit_r + draw_h * 0.58 + 10.0) + float_y)
		var bubble_bl: Vector2 = anchor_center + Vector2(-draw_w * 0.42, draw_h * 0.42)
		var enemy_tr: Vector2 = local_enemy + Vector2(hit_r * 0.65, -hit_r * 0.65)

		# 敌人右上角到弹窗左下角的引导小连线与冲击小圆环
		var accent_col: Color = Color(2.35, 0.24, 0.36, 0.85 * final_a) if is_evo else Color(0.25, 0.72, 2.20, 0.82 * final_a)
		draw_line(enemy_tr, bubble_bl, accent_col, 2.4, true)
		if elapsed < 0.22:
			var ring_t: float = elapsed / 0.22
			var ring_r: float = lerpf(hit_r * 0.7, hit_r * 1.9, ring_t)
			draw_arc(local_enemy, ring_r, 0.0, TAU, 20, Color(2.35, 0.30, 0.42, (1.0 - ring_t) * 0.75 * op), 2.6, true)

		var rect: Rect2 = Rect2(anchor_center - Vector2(draw_w * 0.5, draw_h * 0.5), Vector2(draw_w, draw_h))
		if ding_tex != null:
			# 柔和深底衬 + 醒目描边光晕，确保亮/暗地图都清晰可见
			var pad_rect: Rect2 = rect.grow(5.0)
			var back_col: Color = Color(0.08, 0.10, 0.18, 0.68 * final_a)
			var rim_col: Color = Color(2.35, 0.24, 0.38, 0.90 * final_a) if is_evo else Color(0.28, 0.72, 2.30, 0.86 * final_a)
			draw_rect(pad_rect, back_col, true)
			draw_rect(pad_rect, rim_col, false, 2.4 if is_evo else 1.8, true)
			var tint: Color = Color(1.06, 0.96, 0.98, final_a) if is_evo else Color(1.0, 1.0, 1.0, final_a)
			draw_texture_rect(ding_tex, rect, false, tint)
			# 弹窗右上角脉冲红点
			var dot_pos: Vector2 = Vector2(pad_rect.end.x - 2.0, pad_rect.position.y + 2.0)
			var dot_r: float = (6.8 + 1.6 * sin(t * TAU * 2.0)) * pop_scale
			draw_circle(dot_pos, dot_r, Color(2.45, 0.20, 0.28, final_a))
			draw_arc(dot_pos, dot_r, 0.0, TAU, 16, Color(2.50, 2.45, 2.45, 0.92 * final_a), 1.5, true)
		else:
			draw_rect(rect, Color(0.92, 0.20, 0.30, final_a), true)
			draw_rect(rect, Color(2.50, 0.86, 0.88, final_a), false, 2.2, true)

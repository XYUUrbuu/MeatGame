class_name SkillMjSpiderDropEntity
extends Node2D
## 《MJ 特效》（S32_MJ_SPIDER_DROP）抖音经典挂丝 Q 版蜘蛛侠空降蛛网禁锢绝技实体：
## - 从屏幕顶部垂下白色蛛丝，同步空降 3→5 只倒挂 Q 版小蜘蛛侠抠图砸向周围敌人；
## - 落地各造成范围伤害，并在原地留下 2.2s 发光白色蛛网陷阱（敌军移速 -55%，Lv.5 附带 +12% 易伤）。

const SOURCE_ID: StringName = &"S32_MJ_SPIDER_DROP"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s32_mj.png"
const DROP_DURATION_SEC: float = 0.38
const WEB_DURATION_SEC: float = 2.20
const TOTAL_DURATION_SEC: float = 2.58
const WEB_RADIUS_PX: float = 108.0
const SLOW_MULT: float = 0.45
const SLOW_REFRESH_SEC: float = 0.32

static var _cached_vfx_tex: Texture2D = null

static func get_mj_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 1, null, null)
	return _cached_vfx_tex

signal landed(total_hits: int, spider_count: int)
signal completed(total_hits: int)

var skill_level: int = 1
var impact_damage: float = 30.0
var spider_count: int = 3
var crit_chance: float = 0.14

var _vfx_tex: Texture2D = null
var _drop_points: Array[Vector2] = []
var _elapsed: float = 0.0
var _slow_accum: float = 0.0
var _landed: bool = false
var _finished: bool = false
var _total_hits: int = 0
var _slowed_count: int = 0

func configure(
	p_origin: Vector2,
	p_drop_points: Array[Vector2],
	p_level: int,
	p_damage: float,
	p_crit_chance: float = 0.14
) -> void:
	global_position = p_origin
	skill_level = clampi(p_level, 1, 5)
	impact_damage = maxf(p_damage, 14.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	_drop_points = p_drop_points.duplicate()
	if _drop_points.is_empty():
		for i: int in range(3):
			var ang: float = float(i) * (TAU / 3.0)
			_drop_points.append(p_origin + Vector2.from_angle(ang) * 145.0)
	spider_count = _drop_points.size()
	z_index = 63
	_vfx_tex = get_mj_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_mj_vfx_texture()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -92.0), "MJ!! MJ!!", Color(1.0, 0.42, 0.56, 1.0), 30)
		AudioManager.play_sfx(&"sfx_graze", 0.06, 0.5, 0.04)
	queue_redraw()

func _exit_tree() -> void:
	_drop_points.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_mj_drop(dt)

func step_mj_drop(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	if not _landed and _elapsed >= DROP_DURATION_SEC:
		_execute_landing()
	elif _landed:
		_slow_accum += dt
		if _slow_accum >= SLOW_REFRESH_SEC:
			_slow_accum -= SLOW_REFRESH_SEC
			_apply_web_snare()
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_total_hits)
		queue_free()
		return true
	queue_redraw()
	return false

func has_landed() -> bool:
	return _landed

func get_total_hits() -> int:
	return _total_hits

func get_slowed_count() -> int:
	return _slowed_count

func get_spider_count() -> int:
	return _drop_points.size()

func _execute_landing() -> void:
	_landed = true
	if is_inside_tree():
		var hit_counts: Dictionary = {}
		for pt: Vector2 in _drop_points:
			for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), pt, WEB_RADIUS_PX + 34.0):
				if eb == null or not is_instance_valid(eb) or not eb.is_alive():
					continue
				if pt.distance_to(eb.global_position) > WEB_RADIUS_PX + eb.get_hit_radius_px():
					continue
				var iid: int = eb.get_instance_id()
				var prev: int = int(hit_counts.get(iid, 0))
				var mult: float = 1.0 if prev == 0 else 0.55
				var ctx: AttackContext = DamagePipeline.create_primary_context(
					SOURCE_ID,
					impact_damage * mult,
					crit_chance,
					DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
					true
				)
				var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
				if res.accepted:
					hit_counts[iid] = prev + 1
					_total_hits += 1
					eb.apply_frost_slow(SLOW_MULT, 0.85)
					_slowed_count += 1
					if skill_level >= 5:
						eb.apply_vulnerability(1.12, 2.5)
			VFXManager.spawn_hit_spark(pt, Color(1.70, 0.54, 0.78, 1.0), 0.58)
		AudioManager.play_sfx(&"sfx_hit_normal", 0.08, 0.5, 0.04)
	landed.emit(_total_hits, _drop_points.size())

func _apply_web_snare() -> void:
	if not is_inside_tree():
		return
	for pt: Vector2 in _drop_points:
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), pt, WEB_RADIUS_PX + 28.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			if pt.distance_to(eb.global_position) <= WEB_RADIUS_PX + eb.get_hit_radius_px():
				eb.apply_frost_slow(SLOW_MULT, 0.55)
				_slowed_count += 1

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var drop_u: float = clampf(_elapsed / DROP_DURATION_SEC, 0.0, 1.0)
	var ease_drop: float = drop_u * drop_u
	var fade_out: float = 1.0 if _elapsed < (TOTAL_DURATION_SEC - 0.45) else clampf((TOTAL_DURATION_SEC - _elapsed) / 0.45, 0.0, 1.0)
	var a: float = fade_out * op
	if a <= 0.01:
		return

	for i: int in range(_drop_points.size()):
		var lp: Vector2 = _drop_points[i] - global_position
		if not _landed:
			# 地面目标落点圈 + 顶部垂下的蛛丝 + 倒挂小蜘蛛侠
			draw_arc(lp, WEB_RADIUS_PX * (0.45 + 0.55 * drop_u), 0.0, TAU, 24, Color(1.0, 0.56, 0.74, 0.65 * op), 2.2, true)
			var sp_y: float = lp.y - lerpf(340.0, 14.0, ease_drop)
			draw_line(Vector2(lp.x, lp.y - 380.0), Vector2(lp.x, sp_y), Color(0.96, 0.98, 1.0, 0.82 * op), 2.4, true)
			if _vfx_tex != null:
				var sway: float = sin(_elapsed * 14.0 + float(i) * 1.4) * 0.12
				_draw_spider(Vector2(lp.x, sp_y), 92.0, sway, op)
		else:
			# 真实向内垂坠凹弧蛛网（8 根放射锚丝 + 4 圈内凹抛物线蛛丝网，彻底告别死板自行车轮！）
			var post_t: float = _elapsed - DROP_DURATION_SEC
			var web_pop: float = 1.0 - pow(1.0 - clampf(post_t / 0.16, 0.0, 1.0), 3.0)
			var web_r: float = WEB_RADIUS_PX * lerpf(0.45, 1.0, web_pop)
			_draw_organic_spiderweb(lp, web_r, float(i) * 0.42, a)
			# 落地瞬间漫画“蜘蛛感应”红蓝爆裂电纹（前 0.35s）
			if post_t < 0.35:
				var st_u: float = clampf(post_t / 0.35, 0.0, 1.0)
				var sf: float = (1.0 - st_u) * op
				for zk: int in range(6):
					var za: float = float(zk) * (TAU / 6.0) + float(i) * 0.5
					var zd: Vector2 = Vector2.from_angle(za)
					var zp: Vector2 = Vector2(-zd.y, zd.x)
					var p0: Vector2 = lp + zd * (web_r * 0.30)
					var p1: Vector2 = lp + zd * (web_r * 0.65) + zp * 10.0
					var p2: Vector2 = lp + zd * (web_r * 1.04)
					var zcol: Color = Color(1.68, 0.36, 0.48, 0.78 * sf) if (zk % 2 == 0) else Color(0.42, 1.48, 1.82, 0.74 * sf)
					draw_polyline(PackedVector2Array([p0, p1, p2]), zcol, 2.4, true)
			# 小蜘蛛挂丝弹性回弹停留 0.95s 后优雅拉回
			if _vfx_tex != null and post_t < 0.95:
				var sp_fade: float = clampf(1.0 - maxf(post_t - 0.55, 0.0) / 0.40, 0.0, 1.0)
				var bounce_y: float = -18.0 - sin(clampf(post_t / 0.35, 0.0, 1.0) * PI) * 28.0
				draw_line(Vector2(lp.x, lp.y - 240.0), Vector2(lp.x, lp.y + bounce_y), Color(0.96, 0.98, 1.0, 0.64 * sp_fade * op), 2.0, true)
				_draw_spider(Vector2(lp.x, lp.y + bounce_y), 90.0, sin(post_t * 9.0 + float(i)) * 0.09, sp_fade * op)

func _draw_organic_spiderweb(center: Vector2, radius: float, rot_offset: float, alpha: float) -> void:
	# 极淡幽蓝白蛛网底雾
	draw_circle(center, radius * 0.92, Color(0.82, 0.90, 1.0, 0.09 * alpha))
	const SPOKES: int = 8
	var spoke_angles: PackedFloat32Array = PackedFloat32Array()
	var spoke_lens: PackedFloat32Array = PackedFloat32Array()
	spoke_angles.resize(SPOKES)
	spoke_lens.resize(SPOKES)
	for s: int in range(SPOKES):
		var jitter_a: float = sin(float(s) * 2.7 + rot_offset * 3.0) * 0.09
		var jitter_l: float = 0.92 + 0.14 * cos(float(s) * 1.9 + rot_offset)
		spoke_angles[s] = rot_offset + float(s) * (TAU / float(SPOKES)) + jitter_a
		spoke_lens[s] = radius * jitter_l
		var tip: Vector2 = center + Vector2.from_angle(spoke_angles[s]) * spoke_lens[s]
		draw_line(center, tip, Color(0.94, 0.97, 1.0, 0.62 * alpha), 1.6, true)
		draw_circle(tip, 2.8, Color(1.58, 0.48, 0.68, 0.72 * alpha))
	# 4 圈向圆心微凹下垂的真实蛛丝抛物线（每段用 4 段折线拟合柔美弧线）
	var ring_fracs: Array[float] = [0.24, 0.48, 0.72, 0.94]
	for r_idx: int in range(ring_fracs.size()):
		var rf: float = ring_fracs[r_idx]
		var sag_factor: float = 0.80 if r_idx >= 2 else 0.85
		var strand_col: Color = Color(0.96, 0.98, 1.0, (0.72 if r_idx == 3 else 0.56) * alpha)
		if r_idx == 1:
			strand_col = Color(1.58, 0.54, 0.76, 0.60 * alpha)
		var width_px: float = 2.0 if r_idx == 3 else 1.4
		for s2: int in range(SPOKES):
			var next_s: int = (s2 + 1) % SPOKES
			var p_a: Vector2 = center + Vector2.from_angle(spoke_angles[s2]) * (spoke_lens[s2] * rf)
			var p_b: Vector2 = center + Vector2.from_angle(spoke_angles[next_s]) * (spoke_lens[next_s] * rf)
			var mid: Vector2 = center.lerp((p_a + p_b) * 0.5, sag_factor)
			var q_pts: PackedVector2Array = PackedVector2Array()
			for k: int in range(5):
				var t: float = float(k) / 4.0
				var inv: float = 1.0 - t
				q_pts.append(p_a * (inv * inv) + mid * (2.0 * inv * t) + p_b * (t * t))
			draw_polyline(q_pts, strand_col, width_px, true)

func _draw_spider(pos: Vector2, sz: float, rot: float, alpha: float) -> void:
	if _vfx_tex == null or alpha <= 0.01:
		return
	draw_set_transform(pos, rot, Vector2.ONE)
	var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
	draw_texture_rect(_vfx_tex, dst.grow(2.6), false, Color(1.66, 0.42, 0.64, 0.38 * alpha))
	draw_texture_rect(_vfx_tex, dst, false, Color(1.06, 1.05, 1.05, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

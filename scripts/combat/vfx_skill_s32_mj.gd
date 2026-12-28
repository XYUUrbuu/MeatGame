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
const WEB_RADIUS_PX: float = 96.0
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
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			impact_damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		for pt: Vector2 in _drop_points:
			for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), pt, WEB_RADIUS_PX + 34.0):
				if eb == null or not is_instance_valid(eb) or not eb.is_alive():
					continue
				if pt.distance_to(eb.global_position) > WEB_RADIUS_PX + eb.get_hit_radius_px():
					continue
				var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
				if res.accepted:
					_total_hits += 1
					eb.apply_frost_slow(SLOW_MULT, 0.85)
					_slowed_count += 1
					if skill_level >= 5:
						eb.apply_vulnerability(1.12, 2.5)
			VFXManager.spawn_hit_spark(pt, Color(2.35, 0.56, 0.78, 1.0), 0.75)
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
			# 发光八角蛛网减速区域
			draw_circle(lp, WEB_RADIUS_PX, Color(0.92, 0.96, 1.0, 0.14 * a))
			draw_arc(lp, WEB_RADIUS_PX, 0.0, TAU, 24, Color(1.85, 1.92, 2.05, 0.72 * a), 2.4, true)
			draw_arc(lp, WEB_RADIUS_PX * 0.55, 0.0, TAU, 18, Color(1.95, 0.62, 0.84, 0.58 * a), 1.8, true)
			for spoke: int in range(8):
				var ang: float = float(spoke) * (TAU / 8.0)
				draw_line(lp, lp + Vector2.from_angle(ang) * WEB_RADIUS_PX, Color(0.96, 0.98, 1.0, 0.52 * a), 1.6)
			# 小蜘蛛挂丝弹性回弹停留 0.9s 后优雅拉回
			var post_t: float = _elapsed - DROP_DURATION_SEC
			if _vfx_tex != null and post_t < 0.95:
				var sp_fade: float = clampf(1.0 - maxf(post_t - 0.55, 0.0) / 0.40, 0.0, 1.0)
				var bounce_y: float = -18.0 - sin(clampf(post_t / 0.35, 0.0, 1.0) * PI) * 28.0
				draw_line(Vector2(lp.x, lp.y - 240.0), Vector2(lp.x, lp.y + bounce_y), Color(0.96, 0.98, 1.0, 0.60 * sp_fade * op), 2.0, true)
				_draw_spider(Vector2(lp.x, lp.y + bounce_y), 86.0, sin(post_t * 9.0 + float(i)) * 0.09, sp_fade * op)

func _draw_spider(pos: Vector2, sz: float, rot: float, alpha: float) -> void:
	if _vfx_tex == null or alpha <= 0.01:
		return
	draw_set_transform(pos, rot, Vector2.ONE)
	var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
	draw_texture_rect(_vfx_tex, dst.grow(2.5), false, Color(2.25, 0.44, 0.68, 0.32 * alpha))
	draw_texture_rect(_vfx_tex, dst, false, Color(1.04, 1.04, 1.04, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

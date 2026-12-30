class_name SkillFatCourageEntity
extends Node2D
## 《你的胆子真是肥嘟嘟的》（S33_FAT_COURAGE）肥嘟嘟黄袋鼠充气膨胀 Q 弹重压绝技实体：
## - 吐舌眼罩【肥嘟嘟黄袋鼠】抠图悬空 0.34s 充气膨胀至 2.15× 后轰然砸地；
## - 落地造成范围压扁伤害、强击退、3.0s +15% 易伤，并每命中压倒目标掉落额外金币；
## - Lv.3 起落地触发二次 Q 弹回弹冲击（+40% 伤害）；Lv.5 范围扩大 22% 且爆金翻倍。

const SOURCE_ID: StringName = &"S33_FAT_COURAGE"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s33_feidudu.png"
const SLAM_TIME_SEC: float = 0.34
const BOUNCE_TIME_SEC: float = 0.76
const FADE_START_SEC: float = 1.38
const TOTAL_DURATION_SEC: float = 1.82
const KNOCKBACK_FORCE: float = 310.0
const VULN_MULT: float = 1.15
const VULN_DURATION_SEC: float = 3.0
const BOUNCE_DAMAGE_RATIO: float = 0.40

static var _cached_vfx_tex: Texture2D = null

static func get_feidudu_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 1, null, null)
	return _cached_vfx_tex

signal slammed(hit_count: int, is_bounce: bool, bonus_gold: int)
signal completed(total_hits: int, total_bonus_gold: int)

var skill_level: int = 1
var slam_damage: float = 48.0
var slam_radius_px: float = 165.0
var bonus_gold_cap: int = 2
var crit_chance: float = 0.14

var _run_state: RunState = null
var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _primary_slammed: bool = false
var _bounce_slammed: bool = false
var _finished: bool = false
var _total_hits: int = 0
var _bonus_gold_earned: int = 0

func configure(
	p_center: Vector2,
	p_level: int,
	p_damage: float,
	p_radius: float,
	p_bonus_gold_cap: int,
	p_crit_chance: float,
	p_run_state: RunState
) -> void:
	global_position = p_center
	skill_level = clampi(p_level, 1, 5)
	slam_damage = maxf(p_damage, 18.0)
	slam_radius_px = maxf(p_radius, 130.0) * (1.22 if skill_level >= 5 else 1.0)
	bonus_gold_cap = maxi(p_bonus_gold_cap, 2) * (2 if skill_level >= 5 else 1)
	crit_chance = maxf(p_crit_chance, 0.0)
	_run_state = p_run_state
	z_index = 67
	_vfx_tex = get_feidudu_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_feidudu_vfx_texture()
	queue_redraw()

func _exit_tree() -> void:
	_run_state = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_fat_courage(dt)

func step_fat_courage(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	if not _primary_slammed and _elapsed >= SLAM_TIME_SEC:
		_execute_slam(false)
	if skill_level >= 3 and _primary_slammed and not _bounce_slammed and _elapsed >= BOUNCE_TIME_SEC:
		_execute_slam(true)
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_total_hits, _bonus_gold_earned)
		queue_free()
		return true
	queue_redraw()
	return false

func has_slammed() -> bool:
	return _primary_slammed

func has_bounce_slammed() -> bool:
	return _bounce_slammed

func get_total_hits() -> int:
	return _total_hits

func get_bonus_gold_earned() -> int:
	return _bonus_gold_earned

func _execute_slam(is_bounce: bool) -> void:
	if is_bounce:
		_bounce_slammed = true
	else:
		_primary_slammed = true
	var hits: int = 0
	var gold_gain: int = 0
	if is_inside_tree():
		var r: float = slam_radius_px * (1.08 if is_bounce else 1.0)
		var dmg: float = slam_damage * (BOUNCE_DAMAGE_RATIO if is_bounce else 1.0)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, r + 40.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			var dv: Vector2 = eb.global_position - global_position
			var dist: float = dv.length()
			if dist > r + eb.get_hit_radius_px():
				continue
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				hits += 1
				var push_dir: Vector2 = (dv / dist) if dist > 1.0 else Vector2.RIGHT
				eb.apply_knockback(push_dir * (KNOCKBACK_FORCE * (0.65 if is_bounce else 1.0)))
				eb.apply_vulnerability(VULN_MULT, VULN_DURATION_SEC)
		if hits > 0 and _bonus_gold_earned < bonus_gold_cap:
			gold_gain = mini(hits, bonus_gold_cap - _bonus_gold_earned)
			_bonus_gold_earned += gold_gain
			if _run_state != null:
				_run_state.gold += gold_gain
		VFXManager.spawn_aura_pulse(global_position, r, Color(1.72, 1.42, 0.30, 0.90), Color(1.68, 0.86, 0.28, 0.86), 0.30)
		VFXManager.add_camera_trauma(0.14 if is_bounce else 0.22)
		if not is_bounce:
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -124.0), "胆子真是肥嘟嘟的!", Color(1.0, 0.90, 0.28, 1.0), 30)
			AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.08, 0.0, 0.06)
		else:
			VFXManager.spawn_comic_pop(global_position + Vector2(18.0, -76.0), "Q弹二连压!", Color(1.0, 0.78, 0.26, 1.0), 24)
			AudioManager.play_sfx(&"sfx_wpn_muyu", 0.09, 0.0, 0.05)
	_total_hits += hits
	slammed.emit(hits, is_bounce, gold_gain)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_out: float = 1.0 if _elapsed < FADE_START_SEC else clampf(1.0 - (_elapsed - FADE_START_SEC) / (TOTAL_DURATION_SEC - FADE_START_SEC), 0.0, 1.0)
	var a: float = fade_out * op
	if a <= 0.01:
		return

	if not _primary_slammed:
		var u: float = clampf(_elapsed / SLAM_TIME_SEC, 0.0, 1.0)
		draw_circle(Vector2.ZERO, slam_radius_px, Color(1.0, 0.82, 0.20, (0.08 + 0.13 * u) * op))
		draw_arc(Vector2.ZERO, slam_radius_px, 0.0, TAU, 36, Color(1.68, 1.38, 0.30, 0.82 * op), 3.0, true)
		# 充气膨胀再猛然砸落
		if _vfx_tex != null:
			var sc: float = lerpf(0.62, 1.38, sin(u * PI * 0.5))
			var y_off: float = lerpf(-190.0, -24.0, u * u * u)
			_draw_kanga(Vector2(0.0, y_off), sc, sc, 0.0, op)
	else:
		var ring_u: float = clampf((_elapsed - SLAM_TIME_SEC) / 0.36, 0.0, 1.0)
		var ring_e: float = 1.0 - pow(1.0 - ring_u, 2.5)
		draw_circle(Vector2.ZERO, slam_radius_px * 0.90, Color(1.0, 0.78, 0.20, 0.12 * a))
		# 砸地漫画震裂地纹 + 飞溅金币星点
		for ck: int in range(8):
			var ca: float = float(ck) * (TAU / 8.0) + 0.24
			var cd: Vector2 = Vector2.from_angle(ca)
			var cp: Vector2 = Vector2(-cd.y, cd.x)
			var p0: Vector2 = cd * (slam_radius_px * 0.26)
			var p1: Vector2 = cd * (slam_radius_px * 0.60) + cp * (12.0 if (ck % 2 == 0) else -12.0)
			var p2: Vector2 = cd * (slam_radius_px * (0.72 + 0.26 * ring_e))
			draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1.68, 1.32, 0.34, 0.66 * a), 2.6, true)
			if ring_u < 1.0:
				var gp: Vector2 = cd * (slam_radius_px * (0.35 + 0.65 * ring_e)) + Vector2(0.0, -sin(ring_u * PI) * 34.0)
				draw_circle(gp, 5.2 * (1.0 - ring_u * 0.4), Color(1.74, 1.48, 0.34, (1.0 - ring_u) * 0.88 * op))
		draw_arc(Vector2.ZERO, slam_radius_px * (0.28 + 0.78 * ring_e), 0.0, TAU, 36, Color(1.72, 1.42, 0.32, (1.0 - ring_u) * 0.90 * op), 5.2, true)
		if _vfx_tex != null:
			var sq_u: float = clampf((_elapsed - SLAM_TIME_SEC) / 0.18, 0.0, 1.0)
			var sx: float = lerpf(1.62, 1.24, sq_u)
			var sy: float = lerpf(0.72, 1.18, sq_u)
			var y_off: float = -24.0
			if skill_level >= 3 and _elapsed >= 0.54 and _elapsed < BOUNCE_TIME_SEC:
				var hop: float = (_elapsed - 0.54) / (BOUNCE_TIME_SEC - 0.54)
				y_off -= sin(hop * PI) * 86.0
				sx = 1.12
				sy = 1.36
			elif _bounce_slammed:
				var b2: float = clampf((_elapsed - BOUNCE_TIME_SEC) / 0.18, 0.0, 1.0)
				sx = lerpf(1.56, 1.18, b2)
				sy = lerpf(0.76, 1.14, b2)
			_draw_kanga(Vector2(0.0, y_off), sx, sy, 0.0, a)

func _draw_kanga(center: Vector2, sx: float, sy: float, rot: float, alpha: float) -> void:
	if _vfx_tex == null or alpha <= 0.01:
		return
	var sz: float = 148.0
	draw_set_transform(center, rot, Vector2(sx, sy))
	var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
	draw_texture_rect(_vfx_tex, dst.grow(3.2), false, Color(1.70, 1.38, 0.30, 0.36 * alpha))
	draw_texture_rect(_vfx_tex, dst, false, Color(1.06, 1.04, 1.00, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

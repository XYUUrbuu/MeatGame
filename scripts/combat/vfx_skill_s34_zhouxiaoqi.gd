class_name SkillZhouxiaoqiLookbackEntity
extends Node2D
## 《周潇齐回头》（S34_ZHOUXIAOQI_LOOKBACK）暖金青春定格缓速 + 必定暴击遗憾爆裂绝技实体：
## - 暖金胶片光晕中浮现【周潇齐】深情回头透明抠图，立即荡开暖金时光涟漪使大范围敌军陷入 2.0s -70% 深度缓速；
## - 0.55s 后触发必定暴击的「再见了，青春！」遗憾爆裂，越靠近主角伤害最高额外 +35%；
## - Lv.3 起涟漪半径扩大至 340px；Lv.5 质变清扫近身普通敌弹并赋予主角 3.0s 移速 +20%。

const SOURCE_ID: StringName = &"S34_ZHOUXIAOQI_LOOKBACK"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s34_zhouxiaoqi.png"
const BURST_TIME_SEC: float = 0.55
const FADE_START_SEC: float = 1.45
const TOTAL_DURATION_SEC: float = 1.95
const SLOW_MULT: float = 0.30
const SLOW_DURATION_SEC: float = 2.0
const LV5_CLEAR_RADIUS_PX: float = 200.0
const CLOSE_BONUS_MAX: float = 0.35

static var _cached_vfx_tex: Texture2D = null

static func get_zhouxiaoqi_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_vfx_tex

signal regret_bursted(hit_count: int, slowed_count: int)
signal completed(hit_count: int)

var skill_level: int = 1
var burst_damage: float = 56.0
var ripple_radius_px: float = 280.0

var _anchor_player: PlayerController = null
var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _started: bool = false
var _bursted: bool = false
var _finished: bool = false
var _slowed_count: int = 0
var _hit_count: int = 0
var _bullets_cleared: int = 0

func configure(
	p_player: PlayerController,
	p_level: int,
	p_damage: float,
	p_radius: float
) -> void:
	_anchor_player = p_player
	skill_level = clampi(p_level, 1, 5)
	burst_damage = maxf(p_damage, 24.0)
	ripple_radius_px = maxf(p_radius, 220.0)
	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position
	z_index = 65
	_vfx_tex = get_zhouxiaoqi_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_zhouxiaoqi_vfx_texture()
	_begin_lookback()
	queue_redraw()

func _exit_tree() -> void:
	_anchor_player = null

func _begin_lookback() -> void:
	if _started:
		return
	_started = true
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
		if skill_level >= 5:
			_anchor_player.apply_vent_speed_boost(1.20, 3.0)
	if is_inside_tree():
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, ripple_radius_px + 36.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			if global_position.distance_to(eb.global_position) <= ripple_radius_px + eb.get_hit_radius_px():
				eb.apply_frost_slow(SLOW_MULT, SLOW_DURATION_SEC)
				_slowed_count += 1
		if skill_level >= 5:
			_clear_nearby_bullets()
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -172.0), "再见了,青春!", Color(1.0, 0.86, 0.52, 1.0), 30)
		AudioManager.play_sfx(&"sfx_skill_time_stop", 0.04, -2.0, 0.08)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_lookback(dt)

func step_lookback(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	if not _started:
		_begin_lookback()
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
	_elapsed += dt
	if not _bursted and _elapsed >= BURST_TIME_SEC:
		_execute_regret_burst()
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_hit_count)
		queue_free()
		return true
	queue_redraw()
	return false

func has_bursted() -> bool:
	return _bursted

func get_hit_count() -> int:
	return _hit_count

func get_slowed_count() -> int:
	return _slowed_count

func get_cleared_bullet_count() -> int:
	return _bullets_cleared

func _clear_nearby_bullets() -> void:
	if not is_inside_tree():
		return
	var r_sq: float = LV5_CLEAR_RADIUS_PX * LV5_CLEAR_RADIUS_PX
	for node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
		if not (node is HazardBase) or not is_instance_valid(node):
			continue
		var hb: HazardBase = node as HazardBase
		if hb.is_boss or hb.is_contact_hazard or not hb.monitorable:
			continue
		if global_position.distance_squared_to(hb.global_position) <= r_sq:
			if PoolManager.is_managed_node(hb):
				PoolManager.release_node(hb)
			else:
				hb.queue_free()
			_bullets_cleared += 1

func _execute_regret_burst() -> void:
	_bursted = true
	if is_inside_tree():
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, ripple_radius_px + 42.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			var dist: float = global_position.distance_to(eb.global_position)
			if dist > ripple_radius_px + eb.get_hit_radius_px():
				continue
			var closeness: float = clampf(1.0 - dist / maxf(ripple_radius_px, 1.0), 0.0, 1.0)
			var final_dmg: float = burst_damage * (1.0 + CLOSE_BONUS_MAX * closeness)
			# 必定暴击：crit_chance = 1.0 且 forced_crit_roll = 0.0
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				SOURCE_ID,
				final_dmg,
				1.0,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				true
			)
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb, 0.0, 1.0)
			if res.accepted:
				_hit_count += 1
				var push: Vector2 = (eb.global_position - global_position).normalized()
				eb.apply_knockback((push if push.length_squared() > 0.01 else Vector2.RIGHT) * 240.0)
		VFXManager.spawn_aura_pulse(global_position, ripple_radius_px, Color(1.72, 1.38, 0.52, 0.90), Color(1.66, 0.98, 0.42, 0.84), 0.36)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.04, 0.5, 0.06)
	regret_bursted.emit(_hit_count, _slowed_count)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_in: float = clampf(_elapsed / 0.24, 0.0, 1.0)
	var fade_out: float = 1.0 if _elapsed < FADE_START_SEC else clampf(1.0 - (_elapsed - FADE_START_SEC) / (TOTAL_DURATION_SEC - FADE_START_SEC), 0.0, 1.0)
	var a: float = minf(fade_in, fade_out) * op
	if a <= 0.01:
		return

	# 1. 电影胶片黄昏暖金时光场（柔光双层底韵 + 双旋转时光残弧 + 胶片四角画框感！）
	var ripple_u: float = clampf(_elapsed / BURST_TIME_SEC, 0.0, 1.0)
	var cur_r: float = ripple_radius_px * (0.28 + 0.72 * (1.0 - pow(1.0 - ripple_u, 2.2)))
	draw_circle(Vector2.ZERO, cur_r, Color(0.96, 0.68, 0.28, 0.11 * a))
	draw_circle(Vector2.ZERO, cur_r * 0.58, Color(1.0, 0.82, 0.46, 0.07 * a))
	draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 48, Color(1.66, 1.32, 0.52, 0.74 * a), 3.0, true)
	draw_arc(Vector2.ZERO, cur_r * 0.76, _elapsed * 0.9, _elapsed * 0.9 + PI * 0.85, 28, Color(1.70, 1.18, 0.48, 0.56 * a), 2.2, true)
	draw_arc(Vector2.ZERO, cur_r * 0.76, _elapsed * 0.9 + PI, _elapsed * 0.9 + PI * 1.85, 28, Color(1.72, 1.48, 0.74, 0.52 * a), 2.2, true)

	# 2. 0.55s「再见了，青春！」遗憾爆裂：暖金镜头眩光十字 + 记忆光斑扩散波！
	if _bursted:
		var bu: float = clampf((_elapsed - BURST_TIME_SEC) / 0.44, 0.0, 1.0)
		var be: float = 1.0 - pow(1.0 - bu, 2.5)
		var bf: float = (1.0 - bu * bu) * op
		draw_arc(Vector2.ZERO, ripple_radius_px * (0.22 + 0.86 * be), 0.0, TAU, 48, Color(1.74, 1.46, 0.62, 0.90 * bf), lerpf(6.0, 1.6, bu), true)
		draw_arc(Vector2.ZERO, ripple_radius_px * (0.14 + 0.62 * be), 0.0, TAU, 36, Color(1.68, 1.06, 0.44, 0.72 * bf), 3.2, true)
		# 水平电影宽银幕暖金眩光条（Anamorphic Lens Flare）
		var flare_w: float = ripple_radius_px * (0.65 + 0.45 * be)
		draw_line(Vector2(-flare_w, 0.0), Vector2(flare_w, 0.0), Color(1.76, 1.54, 0.88, 0.58 * bf), 4.0 * (1.0 - bu * 0.6), true)
		draw_line(Vector2(0.0, -flare_w * 0.45), Vector2(0.0, flare_w * 0.45), Color(1.72, 1.42, 0.64, 0.44 * bf), 2.6 * (1.0 - bu * 0.6), true)

	# 3. 14 片飘舞的暖金银杏/樱花花瓣（真实菱形旋转花瓣 + 柔和虚化光斑，告别单调小黄点！）
	for i: int in range(14):
		var ang: float = float(i) * (TAU / 14.0) + _elapsed * 0.68
		var rad: float = cur_r * (0.24 + 0.68 * fmod(float(i) * 0.29 + _elapsed * 0.28, 1.0))
		var p: Vector2 = Vector2.from_angle(ang) * rad + Vector2(sin(_elapsed * 2.6 + float(i)) * 12.0, -18.0 * sin(_elapsed * 2.2 + float(i)))
		if i % 3 == 0:
			# 电影黄昏柔和散景光斑（Bokeh）
			draw_circle(p, 11.0, Color(1.62, 1.24, 0.48, 0.22 * a))
			draw_circle(p, 5.5, Color(1.74, 1.48, 0.72, 0.48 * a))
		else:
			# 飘零旋转暖金花瓣
			var p_ang: float = _elapsed * 2.8 + float(i) * 1.1
			var pd: Vector2 = Vector2.from_angle(p_ang)
			var pp: Vector2 = Vector2(-pd.y, pd.x)
			var psz: float = 9.5 + float(i % 3) * 2.5
			var petal_poly: PackedVector2Array = PackedVector2Array([
				p + pd * psz,
				p + pp * (psz * 0.50),
				p - pd * (psz * 0.75),
				p - pp * (psz * 0.50),
			])
			var pcol: Color = Color(1.72, 1.40, 0.56, 0.84 * a) if (i % 2 == 0) else Color(1.68, 1.08, 0.52, 0.78 * a)
			draw_colored_polygon(petal_poly, pcol)

	# 4. 周潇齐深情回头抠图（暖金胶片光晕圆框托底，彻底摆脱“悬空单颗脑袋”的割裂感！）
	if _vfx_tex != null:
		var sz: float = 136.0
		var hover: Vector2 = Vector2(0.0, -90.0 + sin(_elapsed * 2.5) * 4.0)
		var med_r: float = sz * 0.50
		draw_circle(hover, med_r + 10.0, Color(1.56, 1.12, 0.42, 0.20 * a))
		draw_circle(hover, med_r, Color(0.18, 0.11, 0.05, 0.46 * a))
		draw_arc(hover, med_r + 2.0, 0.0, TAU, 32, Color(1.72, 1.42, 0.62, 0.78 * a), 2.6, true)
		# 精致胶片画框四角小括号
		var fc: float = med_r + 9.0
		var bcol: Color = Color(1.74, 1.50, 0.78, 0.68 * a)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner: Vector2 = hover + Vector2(sx * fc, sy * (fc * 0.82))
				draw_line(corner, corner + Vector2(-sx * 14.0, 0.0), bcol, 2.2, true)
				draw_line(corner, corner + Vector2(0.0, -sy * 12.0), bcol, 2.2, true)
		var dst: Rect2 = Rect2(hover.x - sz * 0.5, hover.y - sz * 0.5, sz, sz)
		draw_texture_rect(_vfx_tex, dst.grow(3.0), false, Color(1.70, 1.34, 0.52, 0.36 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.02, 0.94, 0.95 * a))

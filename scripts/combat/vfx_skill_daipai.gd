class_name SkillDaipaiEntity
extends Node2D
## 《带派不老铁》（S17_DAIPAI）高空带派大脚踩踏绝技实体：
## - 0.28s 俯冲预警：地面浮现红金东北靶圈与收缩投影，透明抠图版【带派大脚老铁】从高空猛然砸落；
## - 落地重踏：对半径 175→260px 内全部敌人造成高额踩踏伤害、强击退、1.8s -65% 震缓与高额失衡削减；
## - Lv.3 起落地 0.28s 后触发二段余震追击（55% 伤害、1.12× 范围）；Lv.5 质变附加 3.0s +25% 易伤。

const SOURCE_ID: StringName = &"S17_DAIPAI"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s17_daipai.png"
const DROP_DURATION_SEC: float = 0.28
const AFTERSHOCK_TIME_SEC: float = 0.56
const TOTAL_DURATION_SEC: float = 0.98
const KNOCKBACK_FORCE: float = 340.0
const SLOW_MULTIPLIER: float = 0.35
const SLOW_DURATION_SEC: float = 1.80
const AFTERSHOCK_DAMAGE_RATIO: float = 0.55
const STAGGER_DAMAGE: float = 52.0

static var _cached_vfx_tex: Texture2D = null

static func get_daipai_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	if ResourceLoader.exists(VFX_TEXTURE_PATH):
		var loaded: Resource = ResourceLoader.load(VFX_TEXTURE_PATH)
		if loaded is Texture2D:
			_cached_vfx_tex = loaded as Texture2D
			return _cached_vfx_tex
	var abs_p: String = ProjectSettings.globalize_path(VFX_TEXTURE_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_vfx_tex = ImageTexture.create_from_image(img)
			return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_vfx_tex

signal stomped(hit_count: int, is_aftershock: bool)
signal completed(total_hits: int)

var skill_level: int = 1
var stomp_damage: float = 76.0
var impact_radius_px: float = 175.0
var crit_chance: float = 0.14

var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _primary_stomped: bool = false
var _aftershock_stomped: bool = false
var _finished: bool = false
var _total_hits: int = 0
var _petal_angles: PackedFloat32Array = PackedFloat32Array()
var _petal_speeds: PackedFloat32Array = PackedFloat32Array()
var _crack_angles: PackedFloat32Array = PackedFloat32Array()

func configure(
	p_target_pos: Vector2,
	p_level: int,
	p_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.14
) -> void:
	global_position = p_target_pos
	skill_level = clampi(p_level, 1, 5)
	stomp_damage = maxf(p_damage, 20.0)
	impact_radius_px = maxf(p_radius, 120.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 68
	_vfx_tex = get_daipai_vfx_texture()
	_init_burst_geometry()

func _init_burst_geometry() -> void:
	_petal_angles.clear()
	_petal_speeds.clear()
	_crack_angles.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 17.0 + global_position.y * 31.0) + skill_level * 97
	for i: int in range(14):
		_petal_angles.append((TAU * float(i) / 14.0) + rng.randf_range(-0.16, 0.16))
		_petal_speeds.append(rng.randf_range(0.68, 1.18))
	for j: int in range(8):
		_crack_angles.append((TAU * float(j) / 8.0) + rng.randf_range(-0.18, 0.18))

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_daipai_vfx_texture()
	if _crack_angles.is_empty():
		_init_burst_geometry()
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_daipai(dt)

## 推进巨脚俯冲、重踏伤害结算、二段余震与收尾淡出（实机与测试共用）。
func step_daipai(dt: float) -> void:
	if _finished or dt <= 0.0:
		return
	_elapsed += dt
	if not _primary_stomped and _elapsed >= DROP_DURATION_SEC:
		_execute_stomp(false)
	if skill_level >= 3 and _primary_stomped and not _aftershock_stomped and _elapsed >= AFTERSHOCK_TIME_SEC:
		_execute_stomp(true)
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_total_hits)
		queue_free()
		return
	queue_redraw()

func has_stomped() -> bool:
	return _primary_stomped

func has_aftershock_triggered() -> bool:
	return _aftershock_stomped

func get_total_hits() -> int:
	return _total_hits

func _execute_stomp(is_aftershock: bool) -> void:
	if is_aftershock:
		_aftershock_stomped = true
	else:
		_primary_stomped = true

	var radius: float = impact_radius_px * (1.12 if is_aftershock else 1.0)
	var dmg: float = stomp_damage * (AFTERSHOCK_DAMAGE_RATIO if is_aftershock else 1.0)
	var hits: int = 0

	if is_inside_tree():
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var candidates: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), global_position, radius + 42.0)
		for eb: EnemyBase in candidates:
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			var delta_v: Vector2 = eb.global_position - global_position
			var dist: float = delta_v.length()
			if dist > radius + eb.get_hit_radius_px():
				continue
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				hits += 1
				var push_dir: Vector2 = (delta_v / dist) if dist > 1.0 else Vector2.RIGHT
				var kb: float = KNOCKBACK_FORCE * (0.65 if is_aftershock else 1.0)
				eb.apply_knockback(push_dir * kb)
				eb.apply_frost_slow(SLOW_MULTIPLIER, SLOW_DURATION_SEC)
				if skill_level >= 5:
					eb.apply_vulnerability(1.25, 3.0)
				if eb.stagger_enabled:
					eb.add_stagger_damage(STAGGER_DAMAGE * (0.55 if is_aftershock else 1.0))

		var col_a: Color = Color(1.95, 0.32, 0.42, 0.96) if not is_aftershock else Color(1.95, 0.78, 0.24, 0.90)
		var col_b: Color = Color(1.98, 1.56, 0.28, 0.94)
		VFXManager.spawn_aura_pulse(global_position, radius, col_a, col_b, 0.34 if not is_aftershock else 0.28)
		VFXManager.add_camera_trauma(0.16 if is_aftershock else 0.26)
		if not is_aftershock:
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -134.0), "带派不老铁!", Color(1.0, 0.88, 0.24, 1.0), 34)
			AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.05, 1.0, 0.08)
		else:
			VFXManager.spawn_comic_pop(global_position + Vector2(22.0, -78.0), "老铁双击!", Color(1.0, 0.52, 0.30, 1.0), 26)
			AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.09, -1.5, 0.08)

	_total_hits += hits
	stomped.emit(hits, is_aftershock)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var size_mult: float = 1.24 if skill_level >= 5 else (1.10 if skill_level >= 3 else 1.0)
	var fade_out: float = 1.0 if _elapsed < 0.72 else clampf(1.0 - (_elapsed - 0.72) / (TOTAL_DURATION_SEC - 0.72), 0.0, 1.0)

	if _elapsed < DROP_DURATION_SEC:
		var t: float = clampf(_elapsed / DROP_DURATION_SEC, 0.0, 1.0)
		var ease_in: float = t * t * t
		# 地面红金东北大花目标靶圈 + 逐渐收缩的巨脚投影
		var ring_r: float = impact_radius_px * lerpf(1.12, 1.0, t)
		draw_circle(Vector2.ZERO, ring_r, Color(0.95, 0.22, 0.28, (0.08 + 0.14 * t) * op))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 48, Color(1.85, 0.36, 0.38, (0.55 + 0.40 * t) * op), 3.4, true)
		draw_arc(Vector2.ZERO, ring_r * (1.0 - 0.55 * t), 0.0, TAU, 36, Color(1.95, 1.62, 0.28, 0.78 * op), 2.4, true)

		# 接地收缩阴影
		draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.48))
		draw_circle(Vector2.ZERO, lerpf(impact_radius_px * 0.26, impact_radius_px * 0.66, ease_in), Color(0.04, 0.02, 0.06, 0.42 * t * op))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 高空巨脚抠图人物俯冲砸落
		if _vfx_tex != null:
			var drop_pos: Vector2 = Vector2(lerpf(-46.0, 0.0, ease_in), lerpf(-310.0, -34.0, ease_in))
			var drop_scale: float = lerpf(1.78, 1.18, ease_in) * size_mult
			var tilt: float = lerpf(-0.22, 0.06, ease_in)
			_draw_cutout_sprite(drop_pos, drop_scale, drop_scale, tilt, (0.52 + 0.48 * t) * op)
	else:
		var post_t: float = clampf((_elapsed - DROP_DURATION_SEC) / (TOTAL_DURATION_SEC - DROP_DURATION_SEC), 0.0, 1.0)
		var ring_exp: float = clampf((_elapsed - DROP_DURATION_SEC) / 0.32, 0.0, 1.0)

		# 地面震裂放射纹与大红金光晕
		draw_circle(Vector2.ZERO, impact_radius_px * 0.94, Color(0.95, 0.24, 0.26, 0.14 * fade_out * op))
		draw_arc(Vector2.ZERO, impact_radius_px * lerpf(0.32, 1.06, 1.0 - pow(1.0 - ring_exp, 3.0)), 0.0, TAU, 48, Color(2.05, 1.56, 0.28, (1.0 - ring_exp) * 0.95 * op), 6.0, true)
		for ang: float in _crack_angles:
			var dir: Vector2 = Vector2.from_angle(ang)
			var mid: Vector2 = dir * (impact_radius_px * 0.48) + dir.orthogonal() * 12.0
			var tip: Vector2 = dir * (impact_radius_px * 0.92)
			draw_line(dir * 26.0, mid, Color(1.75, 0.34, 0.26, 0.72 * fade_out * op), 4.0, true)
			draw_line(mid, tip, Color(1.95, 1.55, 0.32, 0.56 * fade_out * op), 2.4, true)

		# 二段余震扩散波纹（Lv.3+）
		if _aftershock_stomped:
			var after_u: float = clampf((_elapsed - AFTERSHOCK_TIME_SEC) / 0.34, 0.0, 1.0)
			var after_r: float = impact_radius_px * 1.12 * (1.0 - pow(1.0 - after_u, 2.6))
			draw_arc(Vector2.ZERO, after_r, 0.0, TAU, 48, Color(2.15, 0.52, 0.28, (1.0 - after_u) * 0.92 * op), 5.2, true)

		# 东北红金花瓣火花四散
		for i: int in range(_petal_angles.size()):
			var p_ang: float = _petal_angles[i]
			var p_dist: float = impact_radius_px * _petal_speeds[i] * (0.28 + 0.85 * post_t)
			var p_pos: Vector2 = Vector2.from_angle(p_ang) * p_dist + Vector2(0.0, -28.0 * sin(post_t * PI))
			var p_col: Color = Color(1.95, 0.28, 0.42, 0.90 * fade_out * op) if (i & 1) == 0 else Color(2.05, 1.66, 0.26, 0.90 * fade_out * op)
			draw_circle(p_pos, lerpf(7.5, 2.5, post_t), p_col)

		# 抠图巨脚落地压扁弹跳 + 二段小跳再踩
		if _vfx_tex != null:
			var bounce_u: float = clampf((_elapsed - DROP_DURATION_SEC) / 0.16, 0.0, 1.0)
			var sx: float = lerpf(1.38, 1.12, bounce_u) * size_mult
			var sy: float = lerpf(0.76, 1.12, bounce_u) * size_mult
			var y_off: float = -34.0
			var tilt_post: float = lerpf(0.09, -0.02, bounce_u)
			if skill_level >= 3 and _elapsed >= 0.44 and _elapsed < AFTERSHOCK_TIME_SEC:
				var hop_u: float = (_elapsed - 0.44) / (AFTERSHOCK_TIME_SEC - 0.44)
				y_off -= sin(hop_u * PI) * 56.0
				sx = 1.06 * size_mult
				sy = 1.18 * size_mult
			elif _aftershock_stomped:
				var b2: float = clampf((_elapsed - AFTERSHOCK_TIME_SEC) / 0.16, 0.0, 1.0)
				sx = lerpf(1.32, 1.08, b2) * size_mult
				sy = lerpf(0.80, 1.08, b2) * size_mult
			_draw_cutout_sprite(Vector2(0.0, y_off), sx, sy, tilt_post, fade_out * op)

func _draw_cutout_sprite(center: Vector2, sx: float, sy: float, rot: float, alpha: float) -> void:
	if _vfx_tex == null or alpha <= 0.01:
		return
	var base_sz: float = 178.0
	draw_set_transform(center, rot, Vector2(sx, sy))
	var dst: Rect2 = Rect2(-base_sz * 0.5, -base_sz * 0.5, base_sz, base_sz)
	# 暖红金外发光描边衬托人物与大脚轮廓
	draw_texture_rect(_vfx_tex, dst.grow(3.6), false, Color(2.05, 0.55, 0.28, 0.36 * alpha))
	draw_texture_rect(_vfx_tex, dst, false, Color(1.06, 1.04, 1.02, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class_name VfxUltJuFufuTigerBlossom
extends Node2D

const HUWEI_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_huwei.png"
const TIGER_HEAD_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_tiger_head.png"
const SLAM1_TIME: float = 0.16
const SLAM2_TIME: float = 0.51
const TOTAL_DUR: float = 1.42

var age: float = 0.0
var slam1_radius: float = 420.0
var slam2_radius: float = 560.0
var on_slam2_callback: Callable = Callable()
var huwei_tex: Texture2D = null
var tiger_head_tex: Texture2D = null
var _slam1_sfx_played: bool = false
var _slam2_triggered: bool = false
var cracks: Array[Dictionary] = []
var popcorns: Array[Dictionary] = []
var embers: Array[Dictionary] = []

func _init() -> void:
	z_index = 42

func _load_tex(path: String) -> Texture2D:
	var tex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(path)
	if tex == null and ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	return tex

func _ensure_textures() -> void:
	if huwei_tex == null:
		huwei_tex = _load_tex(HUWEI_TEX_PATH)
	if tiger_head_tex == null:
		tiger_head_tex = _load_tex(TIGER_HEAD_TEX_PATH)

func activate(
	target_center: Vector2,
	p_slam1_radius: float = 420.0,
	seed_val: int = 202,
	p_slam2_radius: float = 560.0,
	p_on_slam2: Callable = Callable()
) -> void:
	global_position = target_center
	slam1_radius = clampf(p_slam1_radius, 280.0, 520.0)
	slam2_radius = clampf(p_slam2_radius, slam1_radius + 80.0, 680.0)
	on_slam2_callback = p_on_slam2
	age = 0.0
	_slam1_sfx_played = false
	_slam2_triggered = false
	_ensure_textures()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	# 预生成 10 条放射状炽热焦痕裂纹（折线点列）
	cracks.clear()
	for c_i: int in range(10):
		var base_a: float = (TAU * float(c_i) / 10.0) + rng.randf_range(-0.18, 0.18)
		var pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		var max_l: float = slam2_radius * rng.randf_range(0.76, 0.98)
		for seg: int in range(1, 6):
			var r_s: float = max_l * (float(seg) / 5.0)
			var a_s: float = base_a + rng.randf_range(-0.14, 0.14)
			pts.append(Vector2.from_angle(a_s) * r_s)
		cracks.append({"pts": pts, "w": rng.randf_range(5.0, 8.5)})
	# 预生成 26 颗爆米花火星礼花
	popcorns.clear()
	for p_i: int in range(26):
		var pa: float = (TAU * float(p_i) / 26.0) + rng.randf_range(-0.12, 0.12)
		popcorns.append({
			"ang": pa,
			"speed": rng.randf_range(260.0, 640.0),
			"lift": rng.randf_range(120.0, 310.0),
			"size": rng.randf_range(7.0, 14.5),
			"gold": (p_i % 3 != 0),
			"delay": rng.randf_range(0.0, 0.08),
		})
	# 预生成 18 颗第一砸四溅火星
	embers.clear()
	for e_i: int in range(18):
		var ea: float = (TAU * float(e_i) / 18.0) + rng.randf_range(-0.18, 0.18)
		embers.append({
			"ang": ea,
			"speed": rng.randf_range(190.0, 460.0),
			"size": rng.randf_range(5.0, 10.5),
		})
	queue_redraw()

func on_pool_released() -> void:
	on_slam2_callback = Callable()

func _process(delta: float) -> void:
	if TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)
	if not _slam1_sfx_played and age >= SLAM1_TIME:
		_slam1_sfx_played = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.2, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.044, 0.30, Color(2.35, 0.88, 0.20, 1.0))
		VFXManager.add_camera_trauma(0.32)
	if not _slam2_triggered and age >= SLAM2_TIME:
		_slam2_triggered = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.02, 2.2, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.068, 0.42, Color(2.45, 1.42, 0.24, 1.0))
		VFXManager.trigger_chromatic_pulse(0.020, 0.22)
		VFXManager.trigger_screen_flash(0.20, 0.10, Color(1.0, 0.90, 0.62, 1.0))
		VFXManager.add_camera_trauma(0.46)
		if on_slam2_callback.is_valid() and is_instance_valid(on_slam2_callback.get_object()):
			on_slam2_callback.call()
	if age >= TOTAL_DUR:
		if not PoolManager.release_node(self):
			queue_free()
		return
	queue_redraw()

func _draw_bagua_seal(radius: float, rot: float, alpha: float, is_climax: bool) -> void:
	if alpha <= 0.01:
		return
	var gold_col: Color = Color(2.45, 1.88, 0.34, 0.84 * alpha) if is_climax else Color(2.35, 1.38, 0.24, 0.72 * alpha)
	var flame_col: Color = Color(2.40, 0.68, 0.16, 0.70 * alpha)
	# 半透明炽热底盘
	draw_circle(Vector2.ZERO, radius * 0.96, Color(1.85, 0.56, 0.12, (0.14 if is_climax else 0.09) * alpha))
	# 双层旋转八卦外环
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, gold_col, 6.2 if is_climax else 4.2, true)
	draw_arc(Vector2.ZERO, radius * 0.82, 0.0, TAU, 56, flame_col, 3.6 if is_climax else 2.6, true)
	# 正八边形八卦框与 8 卦爻纹
	var oct_pts: PackedVector2Array = PackedVector2Array()
	for k: int in range(9):
		var oa: float = rot + float(k % 8) * (TAU / 8.0)
		oct_pts.append(Vector2.from_angle(oa) * (radius * 0.91))
	draw_polyline(oct_pts, gold_col, 3.0, true)
	for k2: int in range(8):
		var mid_a: float = rot + (float(k2) + 0.5) * (TAU / 8.0)
		var d: Vector2 = Vector2.from_angle(mid_a)
		var p: Vector2 = Vector2(-d.y, d.x)
		for bar: int in range(3):
			var br: float = radius * (0.64 + float(bar) * 0.065)
			var half_w: float = radius * 0.085
			var broken: bool = ((k2 >> bar) & 1) == 1
			if broken:
				draw_line(d * br - p * half_w, d * br - p * (half_w * 0.22), gold_col, 3.4, true)
				draw_line(d * br + p * (half_w * 0.22), d * br + p * half_w, gold_col, 3.4, true)
			else:
				draw_line(d * br - p * half_w, d * br + p * half_w, gold_col, 3.4, true)
	# 4 朵对称祥云弧纹
	for c_i: int in range(4):
		var ca: float = -rot * 1.2 + float(c_i) * (TAU * 0.25)
		draw_arc(Vector2.ZERO, radius * 0.50, ca, ca + 0.95, 16, Color(2.45, 2.08, 0.56, 0.68 * alpha), 3.4, true)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity
	_ensure_textures()

	# === 1. 地面八卦云纹虎印锁定与第二砸金色「虎」字烈焰巨印 ===
	if age < SLAM2_TIME:
		var lock_p: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
		var expand_p: float = clampf((age - SLAM1_TIME) / (SLAM2_TIME - SLAM1_TIME), 0.0, 1.0)
		var seal_r: float = lerpf(slam1_radius * 0.45, slam1_radius, lock_p) if age < SLAM1_TIME else lerpf(slam1_radius, slam2_radius, 1.0 - pow(1.0 - expand_p, 2.4))
		_draw_bagua_seal(seal_r, age * 1.2, op * 0.92, false)
	else:
		var s2_t: float = clampf((age - SLAM2_TIME) / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		var s2_fade: float = (1.0 - pow(s2_t, 1.75)) * op
		var s2_e: float = 1.0 - pow(1.0 - minf(s2_t * 4.0, 1.0), 3.0)
		var cur_r: float = lerpf(slam1_radius * 0.85, slam2_radius, s2_e)
		# 炽热焦痕裂地底色与 10 条熔岩裂纹
		draw_circle(Vector2.ZERO, cur_r * 0.92, Color(0.10, 0.03, 0.01, 0.34 * s2_fade))
		for cr_var: Variant in cracks:
			var cr: Dictionary = cr_var as Dictionary
			var pts: PackedVector2Array = cr["pts"] as PackedVector2Array
			var cw: float = float(cr["w"])
			var scaled_pts: PackedVector2Array = PackedVector2Array()
			for pt: Vector2 in pts:
				scaled_pts.append(pt * s2_e)
			draw_polyline(scaled_pts, Color(0.08, 0.02, 0.01, 0.85 * s2_fade), cw + 4.0, true)
			draw_polyline(scaled_pts, Color(2.45, 0.92, 0.18, 0.88 * s2_fade), cw * 0.72, true)
			draw_polyline(scaled_pts, Color(2.50, 2.28, 1.12, 0.82 * s2_fade), cw * 0.28, true)
		# 金色「虎」字烈焰八卦巨印
		_draw_bagua_seal(cur_r, SLAM2_TIME * 1.2 + (age - SLAM2_TIME) * 0.55, s2_fade, true)
		var font: Font = ThemeDB.fallback_font
		if font != null and s2_fade > 0.04:
			var fsize: int = int(lerpf(124.0, 162.0, s2_e))
			var txt: String = "虎"
			var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var tpos: Vector2 = Vector2(-tsize.x * 0.5, tsize.y * 0.32)
			draw_string_outline(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 10, Color(0.28, 0.05, 0.01, 0.86 * s2_fade))
			draw_string(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(2.45, 1.98, 0.42, 0.92 * s2_fade))
		# 第二砸烈焰冲击环
		if s2_t < 0.52:
			var wf2: float = (1.0 - s2_t / 0.52) * op
			var wr2: float = lerpf(84.0, slam2_radius * 1.14, 1.0 - pow(1.0 - s2_t / 0.52, 3.0))
			draw_arc(Vector2.ZERO, wr2, 0.0, TAU, 64, Color(2.45, 1.18, 0.22, 0.88 * wf2), lerpf(16.0, 2.4, s2_t / 0.52), true)
			draw_arc(Vector2.ZERO, wr2 * 0.86, 0.0, TAU, 56, Color(2.48, 2.15, 0.64, 0.72 * wf2), lerpf(8.0, 1.4, s2_t / 0.52), true)

	# === 2. 第一砸橙红烈焰波与火星（0.16–0.56s）===
	if age >= SLAM1_TIME and age < SLAM1_TIME + 0.42:
		var w1_t: float = clampf((age - SLAM1_TIME) / 0.42, 0.0, 1.0)
		var w1_e: float = 1.0 - pow(1.0 - w1_t, 3.0)
		var w1_f: float = (1.0 - pow(w1_t, 1.6)) * op
		var w1_r: float = lerpf(52.0, slam1_radius * 1.04, w1_e)
		draw_arc(Vector2.ZERO, w1_r, 0.0, TAU, 56, Color(2.45, 0.72, 0.16, 0.86 * w1_f), lerpf(13.0, 2.0, w1_t), true)
		draw_arc(Vector2.ZERO, w1_r * 0.78, 0.0, TAU, 44, Color(2.45, 1.82, 0.34, 0.68 * w1_f), lerpf(6.0, 1.2, w1_t), true)
		for em_var: Variant in embers:
			var em: Dictionary = em_var as Dictionary
			var ea: float = float(em["ang"])
			var dist: float = float(em["speed"]) * (age - SLAM1_TIME) * (1.0 - 0.3 * w1_t)
			var ep: Vector2 = Vector2.from_angle(ea) * dist
			var esz: float = float(em["size"]) * (1.0 - w1_t * 0.6)
			draw_circle(ep, esz, Color(2.45, 0.92, 0.20, 0.88 * w1_f))
			draw_circle(ep, esz * 0.45, Color(2.50, 2.38, 1.55, 0.94 * w1_f))

	# === 3. 黑金赛博机械虎威锅与双机械虎爪（跃起 → 第一砸 → 再跃起 → 第二砸重轰）===
	if huwei_tex != null and age < 1.12:
		var huwei_y: float = 0.0
		var sx: float = 1.0
		var sy: float = 1.0
		var h_alpha: float = 1.0
		if age < SLAM1_TIME:
			var p1: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
			var drop_p: float = p1 * p1
			huwei_y = lerpf(-310.0, -18.0, drop_p)
			sx = lerpf(0.86, 1.06, p1)
			sy = lerpf(1.18, 0.96, p1)
		elif age < SLAM1_TIME + 0.10:
			var sq1: float = clampf((age - SLAM1_TIME) / 0.10, 0.0, 1.0)
			huwei_y = -18.0
			sx = lerpf(1.32, 1.0, sq1)
			sy = lerpf(0.70, 1.0, sq1)
		elif age < SLAM2_TIME:
			var arc_t: float = clampf((age - (SLAM1_TIME + 0.10)) / (SLAM2_TIME - (SLAM1_TIME + 0.10)), 0.0, 1.0)
			# 抛物线高高跃起再加速砸落
			huwei_y = -18.0 - sin(arc_t * PI) * 320.0
			sx = lerpf(0.92, 1.14, arc_t)
			sy = lerpf(1.16, 0.92, arc_t)
		else:
			var s2_post: float = clampf((age - SLAM2_TIME) / 0.60, 0.0, 1.0)
			huwei_y = -16.0
			var imp_decay: float = exp(-s2_post * 9.0)
			sx = 1.14 + 0.34 * imp_decay
			sy = 1.14 - 0.44 * imp_decay
			h_alpha = 1.0 - clampf((age - 0.84) / 0.28, 0.0, 1.0)
		# 落地投影黑圈（随高度缩放）
		var sh_scale: float = clampf(1.0 + huwei_y / 480.0, 0.35, 1.15)
		draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 96.0 * sh_scale, Color(0.04, 0.02, 0.02, 0.56 * h_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 虎威锅主体绘制（带暖金轮廓背光）
		var hw: float = 256.0
		draw_set_transform(Vector2(0.0, huwei_y), 0.0, Vector2(sx * 1.07, sy * 1.07))
		draw_texture_rect(huwei_tex, Rect2(-hw * 0.5, -hw * 0.5, hw, hw), false, Color(2.45, 1.28, 0.22, 0.36 * h_alpha * op))
		draw_set_transform(Vector2(0.0, huwei_y), 0.0, Vector2(sx, sy))
		draw_texture_rect(huwei_tex, Rect2(-hw * 0.5, -hw * 0.5, hw, hw), false, Color(1.08, 1.06, 1.04, h_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 4. 第二砸爆米花火星礼花 + 巨型烈焰虎头虚影冲天绽放 ===
	if age >= SLAM2_TIME:
		var t2: float = age - SLAM2_TIME
		var u2: float = clampf(t2 / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		# 爆米花火星礼花
		for pc_var: Variant in popcorns:
			var pc: Dictionary = pc_var as Dictionary
			var pt: float = t2 - float(pc["delay"])
			if pt < 0.0 or pt > 0.72:
				continue
			var pu: float = pt / 0.72
			var pf: float = (1.0 - pu * pu) * op
			var pa: float = float(pc["ang"])
			var rad: float = float(pc["speed"]) * pt * (1.0 - 0.32 * pu)
			var px: float = cos(pa) * rad
			var py: float = sin(pa) * rad * 0.78 - float(pc["lift"]) * sin(pu * PI)
			var psz: float = float(pc["size"]) * (1.15 - pu * 0.55)
			var is_gold: bool = bool(pc["gold"])
			var c_out: Color = Color(2.48, 1.78, 0.34, 0.92 * pf) if is_gold else Color(2.48, 0.76, 0.18, 0.92 * pf)
			var c_in: Color = Color(2.55, 2.46, 2.05, 0.96 * pf)
			# 蓬松爆米花三瓣礼花形状
			draw_circle(Vector2(px, py), psz, c_out)
			draw_circle(Vector2(px - psz * 0.42, py - psz * 0.25), psz * 0.62, c_in)
			draw_circle(Vector2(px + psz * 0.38, py - psz * 0.18), psz * 0.55, c_in)
		# 巨型烈焰虎头虚影冲天绽放！
		if tiger_head_tex != null:
			var rise_e: float = 1.0 - pow(1.0 - minf(u2 * 2.8, 1.0), 3.0)
			var head_fade: float = (1.0 - clampf((u2 - 0.48) / 0.52, 0.0, 1.0)) * op
			if head_fade > 0.01:
				var head_scale: float = lerpf(0.32, 1.24, rise_e) + 0.10 * sin(u2 * PI)
				var head_sz: float = 408.0 * head_scale
				var head_y: float = lerpf(-38.0, -214.0, rise_e) - u2 * 34.0
				# 烈焰光环背衬 + 咆哮虎头主虚影
				draw_set_transform(Vector2(0.0, head_y), 0.0, Vector2(1.09, 1.09))
				draw_texture_rect(tiger_head_tex, Rect2(-head_sz * 0.5, -head_sz * 0.5, head_sz, head_sz), false, Color(2.48, 1.15, 0.18, 0.42 * head_fade))
				draw_set_transform(Vector2(0.0, head_y), 0.0, Vector2.ONE)
				draw_texture_rect(tiger_head_tex, Rect2(-head_sz * 0.5, -head_sz * 0.5, head_sz, head_sz), false, Color(1.22, 1.14, 1.06, 0.94 * head_fade))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func spawn(target_center: Vector2, p_slam1_radius: float = 420.0, p_slam2_radius: float = 560.0, p_on_slam2: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(target_center, p_slam1_radius, int(Time.get_ticks_usec() % 100000), p_slam2_radius, p_on_slam2)
	return node

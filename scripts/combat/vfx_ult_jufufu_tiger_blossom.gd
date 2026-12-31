class_name VfxUltJuFufuTigerBlossom
extends Node2D
## 橘福福专属奥义【恶虎七式 ·「猛虎炸开花」双连天降重砸】全层次演出节点：
## 1. 天降蓄势（0.00–0.16s）：云岿山反向双层八卦阵+卷云纹锁定敌群（先点亮 4 卦爻），黑金赛博虎威机械锅伴随三层炽焰流星尾锥+8 道垂直速度线纵向拉伸俯冲；
## 2. 第一砸起势（0.16–0.51s）：420px 橙红震地环 + 双机械虎爪交叉三道烈焰爪痕撕裂地面 + 剩余 4 卦爻顺次爆亮蓄力，虎威抛物线高跃蓄力；
## 3. 第二砸大高潮（0.51–1.46s）：极短暗赤压底冲击帧 + 28 尖刺烈焰锯齿波 + 10 条呼吸脉冲熔岩焦土裂纹 + 16 颗升腾余烬 + 云岿山朱砂金印「虎」字（CJK 书法字体 + 矢量双兜底）+ 26 颗带拖尾/弹跳的四瓣爆米花火星礼花 + 火山火柱与双斜气浪环托举巨型烈焰虎头冲天咆哮！

const HUWEI_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_huwei.png"
const TIGER_HEAD_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_tiger_head.png"
const SLAM1_TIME: float = 0.16
const SLAM2_TIME: float = 0.51
const TOTAL_DUR: float = 1.46

static var _cjk_seal_font_cached: Font = null
static var _cjk_seal_font_checked: bool = false

var age: float = 0.0
var slam1_radius: float = 420.0
var slam2_radius: float = 560.0
var on_slam2_callback: Callable = Callable()
var huwei_tex: Texture2D = null
var tiger_head_tex: Texture2D = null
var _slam1_sfx_played: bool = false
var _slam2_triggered: bool = false
var _released: bool = false
var cracks: Array[Dictionary] = []
var popcorns: Array[Dictionary] = []
var embers: Array[Dictionary] = []
var rising_embers: Array[Dictionary] = []
var jag_offsets: PackedFloat32Array = PackedFloat32Array()

func _init() -> void:
	z_as_relative = false
	z_index = 22

## 获取支持汉字「虎」的书法/粗体 CJK 字体（零豆腐块保护：缺失字形时返回 null 并自动启用矢量金印兜底）
static func get_cjk_seal_font() -> Font:
	if _cjk_seal_font_checked:
		return _cjk_seal_font_cached
	_cjk_seal_font_checked = true
	var tiger_cp: int = "虎".unicode_at(0)
	var sys_font: SystemFont = SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"STKaiti", "KaiTi", "FangSong", "SimHei", "Microsoft YaHei",
		"Noto Serif CJK SC", "Noto Sans CJK SC", "PingFang SC", "WenQuanYi Zen Hei"
	])
	sys_font.font_weight = 900
	if sys_font.has_char(tiger_cp):
		_cjk_seal_font_cached = sys_font
		return _cjk_seal_font_cached
	var fb: Font = ThemeDB.fallback_font
	if fb != null and fb.has_char(tiger_cp):
		_cjk_seal_font_cached = fb
	return _cjk_seal_font_cached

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
	_released = false
	_slam1_sfx_played = false
	_slam2_triggered = false
	_ensure_textures()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	# 预生成 10 条放射状炽热焦痕裂纹（含呼吸相位）
	cracks.clear()
	for c_i: int in range(10):
		var base_a: float = (TAU * float(c_i) / 10.0) + rng.randf_range(-0.18, 0.18)
		var pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		var max_l: float = slam2_radius * rng.randf_range(0.76, 0.98)
		for seg: int in range(1, 6):
			var r_s: float = max_l * (float(seg) / 5.0)
			var a_s: float = base_a + rng.randf_range(-0.14, 0.14)
			pts.append(Vector2.from_angle(a_s) * r_s)
		cracks.append({"pts": pts, "w": rng.randf_range(5.2, 8.6), "phase": float(c_i) * 1.15})
	# 预生成 28 点锯齿尖刺冲击波随机半径扰动
	jag_offsets.resize(28)
	for j_i: int in range(28):
		jag_offsets[j_i] = 1.12 if (j_i % 2 == 0) else rng.randf_range(0.86, 0.96)
	# 预生成 26 颗带抛物线拖尾与落地弹跳的四瓣爆米花火星礼花
	popcorns.clear()
	for p_i: int in range(26):
		var pa: float = (TAU * float(p_i) / 26.0) + rng.randf_range(-0.12, 0.12)
		popcorns.append({
			"ang": pa,
			"speed": rng.randf_range(260.0, 620.0),
			"lift": rng.randf_range(130.0, 315.0),
			"size": rng.randf_range(7.0, 13.5),
			"gold": (p_i % 3 != 0),
			"delay": rng.randf_range(0.0, 0.08),
		})
	# 预生成 18 颗第一砸四溅火星
	embers.clear()
	for e_i: int in range(18):
		var ea: float = (TAU * float(e_i) / 18.0) + rng.randf_range(-0.18, 0.18)
		embers.append({
			"ang": ea,
			"speed": rng.randf_range(190.0, 440.0),
			"size": rng.randf_range(5.0, 10.0),
		})
	# 预生成 16 颗熔岩焦土浮空升腾菱形余烬
	rising_embers.clear()
	for r_i: int in range(16):
		var ra: float = rng.randf_range(0.0, TAU)
		var rr: float = rng.randf_range(40.0, slam2_radius * 0.78)
		rising_embers.append({
			"x0": cos(ra) * rr,
			"y0": sin(ra) * rr * 0.78,
			"rise_speed": rng.randf_range(85.0, 185.0),
			"sway_phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(3.5, 6.8),
		})
	queue_redraw()

func on_pool_released() -> void:
	_released = true
	on_slam2_callback = Callable()

func cancel_and_free() -> void:
	if _released:
		return
	on_pool_released()
	if not PoolManager.release_node(self):
		queue_free()

func _process(delta: float) -> void:
	if _released or TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)
	if not _slam1_sfx_played and age >= SLAM1_TIME:
		_slam1_sfx_played = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.2, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.042, 0.28, Color(2.35, 0.88, 0.20, 1.0))
		VFXManager.add_camera_trauma(0.32)
	if not _slam2_triggered and age >= SLAM2_TIME:
		_slam2_triggered = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.02, 2.2, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.064, 0.40, Color(2.42, 1.38, 0.24, 1.0))
		VFXManager.trigger_chromatic_pulse(0.018, 0.20)
		VFXManager.trigger_screen_flash(0.18, 0.06, Color(1.0, 0.88, 0.56, 1.0))
		VFXManager.add_camera_trauma(0.46)
		if on_slam2_callback.is_valid() and is_instance_valid(on_slam2_callback.get_object()):
			on_slam2_callback.call()
	if age >= TOTAL_DUR:
		cancel_and_free()
		return
	queue_redraw()

## 反向双层旋转云岿山八卦阵 + 逐一点亮卦爻 + 末端卷云螺弧
func _draw_bagua_seal(radius: float, rot: float, alpha: float, is_climax: bool, lit_trigrams: int) -> void:
	if alpha <= 0.01:
		return
	var gold_col: Color = Color(2.38, 1.84, 0.34, 0.82 * alpha) if is_climax else Color(2.30, 1.36, 0.24, 0.70 * alpha)
	var dim_gold: Color = Color(1.65, 0.84, 0.18, 0.32 * alpha)
	var flame_col: Color = Color(2.35, 0.66, 0.16, 0.66 * alpha)
	# 外实内空通透底盘（避免高光死白遮怪）
	draw_circle(Vector2.ZERO, radius * 0.96, Color(1.65, 0.48, 0.10, (0.11 if is_climax else 0.07) * alpha))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, gold_col, 6.0 if is_climax else 4.0, true)
	draw_arc(Vector2.ZERO, radius * 0.82, 0.0, TAU, 56, flame_col, 3.4 if is_climax else 2.4, true)
	# 内环顺时针加速聚拢的正八边形
	var inner_rot: float = rot * (1.8 if not is_climax else 0.85)
	var oct_pts: PackedVector2Array = PackedVector2Array()
	for k: int in range(9):
		var oa: float = inner_rot + float(k % 8) * (TAU / 8.0)
		oct_pts.append(Vector2.from_angle(oa) * (radius * 0.90))
	draw_polyline(oct_pts, gold_col, 2.8, true)
	# 外环逆时针慢旋的 8 卦爻（第一砸前亮 4 卦，蓄力期间顺次点亮至 8 卦）
	var outer_rot: float = -rot * 0.72
	for k2: int in range(8):
		var is_lit: bool = (k2 < lit_trigrams)
		var bar_col: Color = gold_col if is_lit else dim_gold
		var bar_w: float = 3.8 if is_lit else 2.4
		var mid_a: float = outer_rot + (float(k2) + 0.5) * (TAU / 8.0)
		var d: Vector2 = Vector2.from_angle(mid_a)
		var p: Vector2 = Vector2(-d.y, d.x)
		for bar: int in range(3):
			var br: float = radius * (0.64 + float(bar) * 0.065)
			var half_w: float = radius * 0.085
			var broken: bool = ((k2 >> bar) & 1) == 1
			if broken:
				draw_line(d * br - p * half_w, d * br - p * (half_w * 0.22), bar_col, bar_w, true)
				draw_line(d * br + p * (half_w * 0.22), d * br + p * half_w, bar_col, bar_w, true)
			else:
				draw_line(d * br - p * half_w, d * br + p * half_w, bar_col, bar_w, true)
	# 4 朵云岿山回卷祥云纹（主弧 + 末端卷云螺）
	var cloud_col: Color = Color(2.40, 2.02, 0.54, 0.66 * alpha)
	for c_i: int in range(4):
		var ca: float = outer_rot * 1.15 + float(c_i) * (TAU * 0.25)
		var cr: float = radius * 0.50
		draw_arc(Vector2.ZERO, cr, ca, ca + 0.92, 16, cloud_col, 3.2, true)
		var end_pt: Vector2 = Vector2.from_angle(ca + 0.92) * cr
		var inward: Vector2 = -end_pt.normalized() * 14.0
		draw_arc(end_pt + inward, 14.0, ca + 0.92, ca + 0.92 + PI * 1.35, 10, cloud_col, 2.4, true)

## 双机械虎爪交叉三道烈焰爪痕（0.08s 极速刮出 → 0.36s 冷却熄灭成焦痕）
func _draw_tiger_claw_slashes(slash_age: float, scale_r: float, op: float) -> void:
	if slash_age < 0.0 or slash_age > 0.48:
		return
	var reveal: float = clampf(slash_age / 0.08, 0.0, 1.0)
	var fade: float = (1.0 - clampf((slash_age - 0.10) / 0.38, 0.0, 1.0)) * op
	if fade <= 0.01:
		return
	for pair_idx: int in range(2):
		var side_x: float = -108.0 if pair_idx == 0 else 108.0
		var ang: float = deg_to_rad(-28.0 if pair_idx == 0 else 28.0)
		var dir: Vector2 = Vector2.from_angle(ang)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var base_c: Vector2 = Vector2(side_x, 6.0)
		for stripe: int in range(3):
			var off: float = (float(stripe) - 1.0) * 26.0
			var len_s: float = scale_r * (0.68 if stripe == 1 else 0.56)
			var pts: PackedVector2Array = PackedVector2Array()
			var segs: int = 8
			for si: int in range(segs + 1):
				var frac: float = (float(si) / float(segs)) * reveal
				var along: float = lerpf(-len_s * 0.5, len_s * 0.5, frac)
				var bend: float = sin(frac * PI) * 18.0 * (1.0 if pair_idx == 0 else -1.0)
				pts.append(base_c + dir * along + perp * (off + bend))
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.14, 0.03, 0.01, 0.78 * fade), 13.0, true)
				draw_polyline(pts, Color(2.40, 0.88, 0.18, 0.88 * fade), 5.6, true)
				draw_polyline(pts, Color(2.50, 2.42, 1.85, 0.85 * fade), 2.2, true)

## 天降三层炽焰流星尾锥 + 8 道垂直速度线
func _draw_meteor_drop_trail(huwei_y: float, intensity: float, op: float) -> void:
	if intensity <= 0.01:
		return
	var f: float = intensity * op
	var tip_y: float = huwei_y - 250.0
	var base_y: float = huwei_y + 18.0
	var layers: Array[Dictionary] = [
		{"hw": 96.0, "col": Color(2.10, 0.54, 0.12, 0.34 * f)},
		{"hw": 62.0, "col": Color(2.38, 1.08, 0.18, 0.56 * f)},
		{"hw": 28.0, "col": Color(2.50, 2.34, 1.52, 0.78 * f)},
	]
	for lay: Dictionary in layers:
		var hw: float = float(lay["hw"])
		var col: Color = lay["col"] as Color
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(-hw, base_y), Vector2(0.0, tip_y), Vector2(hw, base_y), Vector2(0.0, base_y + 24.0)
		])
		draw_colored_polygon(pts, col)
	for vi: int in range(8):
		var vx: float = lerpf(-138.0, 138.0, float(vi) / 7.0)
		var vlen: float = 95.0 + float((vi * 37) % 115)
		var vy0: float = huwei_y - 40.0 - float((vi * 53) % 140)
		draw_line(Vector2(vx, vy0), Vector2(vx, vy0 - vlen), Color(2.45, 1.72, 0.42, 0.52 * f), 2.4, true)

## 云岿山朱砂金印「虎」字（CJK 书法字体优先 + 矢量双兜底，零豆腐块！）
func _draw_tiger_stamp(s2_e: float, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var punch: float = lerpf(1.42, 1.0, clampf(s2_e, 0.0, 1.0))
	var box_r: float = 94.0 * punch
	# 八角朱砂印章边框
	var stamp_pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(9):
		var a: float = float(i % 8) * (TAU / 8.0) + PI / 8.0
		stamp_pts.append(Vector2.from_angle(a) * box_r)
	draw_colored_polygon(stamp_pts, Color(0.24, 0.04, 0.01, 0.52 * alpha))
	draw_polyline(stamp_pts, Color(2.38, 0.58, 0.14, 0.84 * alpha), 5.0, true)
	draw_arc(Vector2.ZERO, box_r * 0.84, 0.0, TAU, 32, Color(2.42, 1.92, 0.38, 0.68 * alpha), 2.4, true)
	var font: Font = get_cjk_seal_font()
	if font != null:
		var fsize: int = int(128.0 * punch)
		var txt: String = "虎"
		var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tpos: Vector2 = Vector2(-tsize.x * 0.5, tsize.y * 0.32)
		draw_string_outline(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 12, Color(0.22, 0.03, 0.01, 0.88 * alpha))
		draw_string(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(2.45, 1.98, 0.42, 0.92 * alpha))
	else:
		# 矢量书法「虎」字极简印章兜底（即使无中文字体的 Linux 无头环境也能清晰绘制）
		var s: float = punch
		var dark_c: Color = Color(0.22, 0.03, 0.01, 0.88 * alpha)
		var gold_c: Color = Color(2.45, 1.98, 0.42, 0.92 * alpha)
		var strokes: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(-6.0, -56.0) * s, Vector2(-6.0, -24.0) * s]),
			PackedVector2Array([Vector2(-6.0, -40.0) * s, Vector2(30.0, -40.0) * s]),
			PackedVector2Array([Vector2(-40.0, -24.0) * s, Vector2(44.0, -24.0) * s, Vector2(32.0, -8.0) * s]),
			PackedVector2Array([Vector2(-38.0, -24.0) * s, Vector2(-42.0, 22.0) * s, Vector2(-54.0, 52.0) * s]),
			PackedVector2Array([Vector2(-24.0, -4.0) * s, Vector2(28.0, -8.0) * s]),
			PackedVector2Array([Vector2(-6.0, -20.0) * s, Vector2(-6.0, 12.0) * s, Vector2(28.0, 12.0) * s]),
			PackedVector2Array([Vector2(-12.0, 22.0) * s, Vector2(-24.0, 50.0) * s]),
			PackedVector2Array([Vector2(10.0, 20.0) * s, Vector2(10.0, 48.0) * s, Vector2(44.0, 48.0) * s, Vector2(48.0, 34.0) * s]),
		]
		for st_pts: PackedVector2Array in strokes:
			draw_polyline(st_pts, dark_c, 15.0 * s, true)
			draw_polyline(st_pts, gold_c, 8.5 * s, true)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity
	_ensure_textures()

	# === 1. 地面云岿山八卦云纹阵 + 第二砸熔岩焦土裂纹与朱砂「虎」金印 ===
	if age < SLAM2_TIME:
		var lock_p: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
		var expand_p: float = clampf((age - SLAM1_TIME) / (SLAM2_TIME - SLAM1_TIME), 0.0, 1.0)
		var seal_r: float = lerpf(slam1_radius * 0.45, slam1_radius, lock_p) if age < SLAM1_TIME else lerpf(slam1_radius, slam2_radius, 1.0 - pow(1.0 - expand_p, 2.4))
		# 第一砸前亮 4 卦，蓄力窗口内顺次点亮至 8 卦
		var lit_count: int = 4 if age < SLAM1_TIME else mini(4 + int(expand_p * 4.9), 8)
		_draw_bagua_seal(seal_r, age * 1.25, op * 0.90, false, lit_count)
	else:
		var s2_t: float = clampf((age - SLAM2_TIME) / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		var s2_fade: float = (1.0 - pow(s2_t, 1.75)) * op
		var s2_e: float = 1.0 - pow(1.0 - minf(s2_t * 4.2, 1.0), 3.0)
		var cur_r: float = lerpf(slam1_radius * 0.85, slam2_radius, s2_e)
		# 0.65s 后中心区快速回落保持战场可读性
		var center_read_fade: float = 1.0 if age < 0.65 else clampf(1.0 - (age - 0.65) / 0.42, 0.32, 1.0)
		# 暗赤焦土压底（制造高反差且护眼；前 0.05s 极短压暗冲击帧）
		var contrast_a: float = 0.54 if (age - SLAM2_TIME) < 0.05 else 0.36
		draw_circle(Vector2.ZERO, cur_r * 0.92, Color(0.08, 0.03, 0.02, contrast_a * s2_fade * center_read_fade))
		# 10 条相位错开呼吸脉冲熔岩裂纹
		for cr_var: Variant in cracks:
			var cr: Dictionary = cr_var as Dictionary
			var pts: PackedVector2Array = cr["pts"] as PackedVector2Array
			var cw: float = float(cr["w"])
			var pulse: float = 0.68 + 0.32 * sin(age * 14.0 + float(cr["phase"]))
			var scaled_pts: PackedVector2Array = PackedVector2Array()
			for pt: Vector2 in pts:
				scaled_pts.append(pt * s2_e)
			draw_polyline(scaled_pts, Color(0.08, 0.02, 0.01, 0.86 * s2_fade), cw + 4.0, true)
			draw_polyline(scaled_pts, Color(2.40, 0.88, 0.16, 0.86 * pulse * s2_fade), cw * 0.72, true)
			draw_polyline(scaled_pts, Color(2.48, 2.26, 1.10, 0.78 * pulse * s2_fade), cw * 0.26, true)
		# 16 颗缓慢上升微摆的菱形熔岩余烬
		var t_after2: float = age - SLAM2_TIME
		for re_var: Variant in rising_embers:
			var re: Dictionary = re_var as Dictionary
			var rx: float = float(re["x0"]) + sin(age * 5.2 + float(re["sway_phase"])) * 16.0
			var ry: float = float(re["y0"]) - float(re["rise_speed"]) * t_after2
			var rsz: float = float(re["size"]) * (1.0 - s2_t * 0.5)
			var rpts: PackedVector2Array = PackedVector2Array([
				Vector2(rx, ry - rsz), Vector2(rx + rsz * 0.6, ry),
				Vector2(rx, ry + rsz), Vector2(rx - rsz * 0.6, ry),
			])
			draw_colored_polygon(rpts, Color(2.40, 0.96, 0.20, 0.76 * s2_fade))
		# 8 卦全亮八卦巨印 + 云岿山朱砂金印「虎」
		_draw_bagua_seal(cur_r, SLAM2_TIME * 1.25 + t_after2 * 0.52, s2_fade * center_read_fade, true, 8)
		_draw_tiger_stamp(s2_e, s2_fade * center_read_fade)
		# 28 尖刺锯齿烈焰冲击波（打破单调圆环，爆发力拉满）
		if s2_t < 0.50:
			var wf2: float = (1.0 - s2_t / 0.50) * op
			var wr2: float = lerpf(84.0, slam2_radius * 1.14, 1.0 - pow(1.0 - s2_t / 0.50, 3.0))
			var jag_pts: PackedVector2Array = PackedVector2Array()
			for ji: int in range(29):
				var ja: float = float(ji % 28) * (TAU / 28.0) + s2_t * 0.25
				var jr: float = wr2 * jag_offsets[ji % 28]
				jag_pts.append(Vector2.from_angle(ja) * jr)
			draw_polyline(jag_pts, Color(2.42, 1.08, 0.20, 0.86 * wf2), lerpf(14.0, 2.2, s2_t / 0.50), true)
			draw_arc(Vector2.ZERO, wr2 * 0.86, 0.0, TAU, 56, Color(2.46, 2.08, 0.60, 0.68 * wf2), lerpf(7.0, 1.4, s2_t / 0.50), true)

	# === 2. 第一砸橙红烈焰波与火星（0.16–0.56s）+ 双机械虎爪交叉爪痕 ===
	if age >= SLAM1_TIME and age < SLAM1_TIME + 0.42:
		var w1_t: float = clampf((age - SLAM1_TIME) / 0.42, 0.0, 1.0)
		var w1_e: float = 1.0 - pow(1.0 - w1_t, 3.0)
		var w1_f: float = (1.0 - pow(w1_t, 1.6)) * op
		var w1_r: float = lerpf(52.0, slam1_radius * 1.02, w1_e)
		draw_arc(Vector2.ZERO, w1_r, 0.0, TAU, 56, Color(2.40, 0.70, 0.16, 0.84 * w1_f), lerpf(12.0, 2.0, w1_t), true)
		draw_arc(Vector2.ZERO, w1_r * 0.78, 0.0, TAU, 44, Color(2.42, 1.76, 0.34, 0.64 * w1_f), lerpf(5.5, 1.2, w1_t), true)
		for em_var: Variant in embers:
			var em: Dictionary = em_var as Dictionary
			var ea: float = float(em["ang"])
			var dist: float = float(em["speed"]) * (age - SLAM1_TIME) * (1.0 - 0.3 * w1_t)
			var ep: Vector2 = Vector2.from_angle(ea) * dist
			var esz: float = float(em["size"]) * (1.0 - w1_t * 0.6)
			draw_circle(ep, esz, Color(2.42, 0.88, 0.20, 0.86 * w1_f))
			draw_circle(ep, esz * 0.45, Color(2.48, 2.34, 1.50, 0.90 * w1_f))
	# 第一砸与第二砸均触发双机械虎爪交叉三道爪痕（第二砸更宽更燃）
	if age >= SLAM1_TIME and age < SLAM1_TIME + 0.46:
		_draw_tiger_claw_slashes(age - SLAM1_TIME, slam1_radius * 0.90, op)
	if age >= SLAM2_TIME and age < SLAM2_TIME + 0.50:
		_draw_tiger_claw_slashes(age - SLAM2_TIME, slam2_radius * 0.96, op)

	# === 3. 黑金赛博机械虎威锅与双机械虎爪（天降流星尾锥 → 挤压落地 → 高跃再砸）===
	if huwei_tex != null and age < 1.14:
		var huwei_y: float = 0.0
		var sx: float = 1.0
		var sy: float = 1.0
		var h_alpha: float = 1.0
		var drop_trail_intensity: float = 0.0
		if age < SLAM1_TIME:
			var p1: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
			huwei_y = lerpf(-340.0, -18.0, p1 * p1)
			sx = lerpf(0.84, 0.92, p1)
			sy = lerpf(1.24, 1.12, p1)
			drop_trail_intensity = 0.85 * p1
		elif age < SLAM1_TIME + 0.10:
			var sq1: float = clampf((age - SLAM1_TIME) / 0.10, 0.0, 1.0)
			huwei_y = -18.0
			sx = lerpf(1.30, 1.0, sq1)
			sy = lerpf(0.72, 1.0, sq1)
		elif age < SLAM2_TIME:
			var arc_t: float = clampf((age - (SLAM1_TIME + 0.10)) / (SLAM2_TIME - (SLAM1_TIME + 0.10)), 0.0, 1.0)
			huwei_y = -18.0 - sin(arc_t * PI) * 340.0
			if arc_t > 0.52:
				var fall2: float = (arc_t - 0.52) / 0.48
				sx = lerpf(0.96, 0.84, fall2)
				sy = lerpf(1.06, 1.26, fall2)
				drop_trail_intensity = 1.0 * fall2
			else:
				sx = lerpf(0.92, 1.06, arc_t * 2.0)
				sy = lerpf(1.14, 0.98, arc_t * 2.0)
		else:
			var s2_post: float = clampf((age - SLAM2_TIME) / 0.62, 0.0, 1.0)
			huwei_y = -16.0
			var imp_decay: float = exp(-s2_post * 9.0)
			sx = 1.14 + 0.34 * imp_decay
			sy = 1.14 - 0.42 * imp_decay
			h_alpha = 1.0 - clampf((age - 0.86) / 0.28, 0.0, 1.0)
		# 天降炽焰流星尾锥 + 速度线
		_draw_meteor_drop_trail(huwei_y, drop_trail_intensity, op)
		# 落地投影黑圈
		var sh_scale: float = clampf(1.0 + huwei_y / 480.0, 0.35, 1.18)
		draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 98.0 * sh_scale, Color(0.04, 0.02, 0.02, 0.56 * h_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 虎威锅主体绘制（克制暖金轮廓背光）
		var hw: float = 264.0
		draw_set_transform(Vector2(0.0, huwei_y), 0.0, Vector2(sx * 1.06, sy * 1.06))
		draw_texture_rect(huwei_tex, Rect2(-hw * 0.5, -hw * 0.5, hw, hw), false, Color(2.38, 1.24, 0.22, 0.30 * h_alpha * op))
		draw_set_transform(Vector2(0.0, huwei_y), 0.0, Vector2(sx, sy))
		draw_texture_rect(huwei_tex, Rect2(-hw * 0.5, -hw * 0.5, hw, hw), false, Color(1.08, 1.06, 1.04, h_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 4. 第二砸爆米花火星礼花（拖尾+弹跳+四瓣绽放）+ 火柱气浪托举烈焰虎头冲天 ===
	if age >= SLAM2_TIME:
		var t2: float = age - SLAM2_TIME
		var u2: float = clampf(t2 / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		for pc_var: Variant in popcorns:
			var pc: Dictionary = pc_var as Dictionary
			var pt: float = t2 - float(pc["delay"])
			if pt < 0.0 or pt > 0.74:
				continue
			var pu: float = pt / 0.74
			var pf: float = (1.0 - pu * pu) * op
			var pa: float = float(pc["ang"])
			var spd: float = float(pc["speed"])
			var lift: float = float(pc["lift"])
			var rad: float = spd * pt * (1.0 - 0.30 * pu)
			var px: float = cos(pa) * rad
			var py: float = sin(pa) * rad * 0.76 - lift * absf(sin(pu * PI * 1.35)) * (1.0 - 0.35 * pu)
			# 抛物线运动拖尾
			var prev_pt: float = maxf(pt - 0.032, 0.0)
			var prev_pu: float = prev_pt / 0.74
			var prev_rad: float = spd * prev_pt * (1.0 - 0.30 * prev_pu)
			var prev_x: float = cos(pa) * prev_rad
			var prev_y: float = sin(pa) * prev_rad * 0.76 - lift * absf(sin(prev_pu * PI * 1.35)) * (1.0 - 0.35 * prev_pu)
			var psz: float = float(pc["size"]) * (1.14 - pu * 0.52)
			var is_gold: bool = bool(pc["gold"])
			var c_rim: Color = Color(0.54, 0.24, 0.06, 0.84 * pf)
			var c_out: Color = Color(2.42, 1.78, 0.34, 0.90 * pf) if is_gold else Color(2.42, 0.76, 0.18, 0.90 * pf)
			var c_in: Color = Color(2.50, 2.44, 2.02, 0.94 * pf)
			draw_line(Vector2(prev_x, prev_y), Vector2(px, py), c_out * Color(1.0, 1.0, 1.0, 0.55), maxf(psz * 0.36, 2.0), true)
			# 四瓣焦糖蓬松爆米花星芒簇
			draw_circle(Vector2(px, py), psz * 1.08, c_rim)
			draw_circle(Vector2(px, py), psz * 0.88, c_out)
			draw_circle(Vector2(px - psz * 0.44, py - psz * 0.24), psz * 0.54, c_in)
			draw_circle(Vector2(px + psz * 0.42, py - psz * 0.20), psz * 0.50, c_in)
			draw_circle(Vector2(px, py + psz * 0.36), psz * 0.44, c_in)
		# 火山火柱底座 + 双斜透视气浪环 + 巨型烈焰虎头冲天咆哮！
		if tiger_head_tex != null:
			var rise_e: float = 1.0 - pow(1.0 - minf(u2 * 2.8, 1.0), 3.0)
			var head_fade: float = (1.0 - clampf((u2 - 0.48) / 0.52, 0.0, 1.0)) * op
			if head_fade > 0.01:
				var head_scale: float = lerpf(0.32, 1.24, rise_e) + 0.08 * sin(u2 * PI)
				var head_sz: float = 408.0 * head_scale
				var head_y: float = lerpf(-38.0, -214.0, rise_e) - u2 * 34.0
				# 上宽下窄透视火柱底座（托举虎头冲天，绝不孤立漂浮）
				var pil_w_bot: float = 68.0 * rise_e
				var pil_w_top: float = 152.0 * rise_e
				var pil_pts: PackedVector2Array = PackedVector2Array([
					Vector2(-pil_w_bot, 14.0), Vector2(-pil_w_top, head_y + 38.0),
					Vector2(pil_w_top, head_y + 38.0), Vector2(pil_w_bot, 14.0)
				])
				draw_colored_polygon(pil_pts, Color(2.10, 0.58, 0.14, 0.26 * head_fade))
				var core_pts: PackedVector2Array = PackedVector2Array([
					Vector2(-pil_w_bot * 0.46, 14.0), Vector2(-pil_w_top * 0.44, head_y + 46.0),
					Vector2(pil_w_top * 0.44, head_y + 46.0), Vector2(pil_w_bot * 0.46, 14.0)
				])
				draw_colored_polygon(core_pts, Color(2.42, 1.56, 0.34, 0.30 * head_fade))
				# 2 个随高度上升并横向拉扁的透视气浪环
				for rk: int in range(2):
					var ring_y: float = lerpf(-12.0, head_y + 52.0 + float(rk) * 44.0, rise_e)
					var ring_r: float = lerpf(85.0, 215.0 + float(rk) * 58.0, rise_e)
					draw_set_transform(Vector2(0.0, ring_y), 0.0, Vector2(1.0, 0.30))
					draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(2.42, 1.76, 0.44, (0.64 - float(rk) * 0.16) * head_fade), lerpf(7.0, 2.2, u2), true)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				# 烈焰光环背衬 + 咆哮虎头主虚影（封顶透明度 <= 0.86 防过曝）
				draw_set_transform(Vector2(0.0, head_y), 0.0, Vector2(1.07, 1.07))
				draw_texture_rect(tiger_head_tex, Rect2(-head_sz * 0.5, -head_sz * 0.5, head_sz, head_sz), false, Color(2.38, 1.12, 0.18, 0.34 * head_fade))
				draw_set_transform(Vector2(0.0, head_y), 0.0, Vector2.ONE)
				draw_texture_rect(tiger_head_tex, Rect2(-head_sz * 0.5, -head_sz * 0.5, head_sz, head_sz), false, Color(1.16, 1.10, 1.04, 0.86 * head_fade))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func spawn(target_center: Vector2, p_slam1_radius: float = 420.0, p_slam2_radius: float = 560.0, p_on_slam2: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(target_center, p_slam1_radius, int(Time.get_ticks_usec() % 100000), p_slam2_radius, p_on_slam2)
	VFXManager.register_external_vfx(node)
	return node

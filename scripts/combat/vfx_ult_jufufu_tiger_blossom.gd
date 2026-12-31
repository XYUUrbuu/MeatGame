class_name VfxUltJuFufuTigerBlossom
extends Node2D
const VfxCraft2D: GDScript = preload("res://scripts/combat/vfx_craft_2d.gd")
## 橘福福专属奥义【恶虎七式 ·「猛虎炸开花」水墨烈焰双连重砸】（美术监修重构版）：
## - 双层混合架构：主节点 MIX（z_index=22）绘制焦土墨渍、水墨斩弧、体积烟云、虎威锅、火虎与焦糖爆米花；
##   子层 ADD（z_index=23，均严格低于角色 z_index=50）绘制柔光爆发、熔岩脉络、液态火舌与高速火星。
## - 严格遵循 4 阶热力水墨色阶：墨黑焦炭(#140B0A) -> 朱砂赤焰(#C82414) -> 琥珀橘火(#F5731D) -> 象牙白热核心(#FFF2CC)，
##   彻底移除廉价荧光黄线框、硬圆环与尖刺锯齿线。

const HUWEI_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_huwei.png"
const TIGER_HEAD_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_tiger_head.png"
const SLAM1_TIME: float = 0.16
const SLAM2_TIME: float = 0.51
const TOTAL_DUR: float = 1.46

const COL_INK: Color = Color(0.08, 0.04, 0.04, 1.0)
const COL_SMOKE_DARK: Color = Color(0.16, 0.09, 0.08, 1.0)
const COL_VERMILION: Color = Color(0.84, 0.18, 0.08, 1.0)
const COL_TANGERINE: Color = Color(0.98, 0.48, 0.12, 1.0)
const COL_AMBER: Color = Color(1.0, 0.72, 0.24, 1.0)
const COL_IVORY: Color = Color(1.0, 0.95, 0.80, 1.0)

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

var _add_layer: _AddOverlayProxy = null
var fissures: Array[Dictionary] = []
var flame_plumes: Array[Dictionary] = []
var smoke_clouds: Array[Dictionary] = []
var ember_streaks: Array[Dictionary] = []
var popcorns: Array[Dictionary] = []
var ink_drops: Array[Dictionary] = []


class _AddOverlayProxy extends Node2D:
	var owner_vfx: Node2D = null
	func _draw() -> void:
		if owner_vfx != null and owner_vfx.has_method("_draw_additive_overlay"):
			owner_vfx.call("_draw_additive_overlay", self)


func _init() -> void:
	z_as_relative = false
	z_index = 22


func _ensure_add_layer() -> void:
	if _add_layer != null and is_instance_valid(_add_layer):
		return
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer = _AddOverlayProxy.new()
	_add_layer.name = "AdditiveFireLayer"
	_add_layer.owner_vfx = self
	_add_layer.z_as_relative = false
	_add_layer.z_index = 23
	_add_layer.material = mat
	add_child(_add_layer)


func _queue_redraw_all() -> void:
	queue_redraw()
	if _add_layer != null and is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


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
	_ensure_add_layer()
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

	# 1. 预生成 9 条有机弯曲熔岩地裂（宽根收尖，非直折线）
	fissures.clear()
	for fi: int in range(9):
		var base_a: float = (TAU * float(fi) / 9.0) + rng.randf_range(-0.18, 0.18)
		var max_l: float = slam2_radius * rng.randf_range(0.58, 0.88)
		var bend: float = rng.randf_range(-0.32, 0.32)
		var pts: PackedVector2Array = PackedVector2Array()
		for seg: int in range(8):
			var u: float = float(seg) / 7.0
			var a_u: float = base_a + bend * sin(u * PI) + rng.randf_range(-0.04, 0.04) * u
			var r_u: float = max_l * u
			pts.append(Vector2(cos(a_u) * r_u, sin(a_u) * r_u * 0.72))
		fissures.append({
			"pts": pts,
			"w": rng.randf_range(8.5, 13.5),
			"phase": rng.randf_range(0.0, TAU),
			"slam1": (fi % 2 == 0),
		})

	# 2. 预生成 14 簇液态火焰喷涌火舌（环绕焦土与虎威锅底部）
	flame_plumes.clear()
	for fl_i: int in range(14):
		var ang: float = (TAU * float(fl_i) / 14.0) + rng.randf_range(-0.16, 0.16)
		var dist_frac: float = rng.randf_range(0.24, 0.78)
		flame_plumes.append({
			"ang": ang,
			"dist": slam2_radius * dist_frac,
			"len": rng.randf_range(92.0, 178.0),
			"w": rng.randf_range(44.0, 76.0),
			"curl": rng.randf_range(-0.85, 0.85),
			"delay": rng.randf_range(0.0, 0.07),
			"dur": rng.randf_range(0.46, 0.72),
			"tilt": rng.randf_range(-0.28, 0.28),
		})

	# 3. 预生成 14 团体积暗烟与底光余烬烟云
	smoke_clouds.clear()
	for sm_i: int in range(14):
		var ang: float = (TAU * float(sm_i) / 14.0) + rng.randf_range(-0.22, 0.22)
		var r0: float = slam2_radius * rng.randf_range(0.18, 0.68)
		smoke_clouds.append({
			"x0": cos(ang) * r0,
			"y0": sin(ang) * r0 * 0.68,
			"vx": cos(ang) * rng.randf_range(55.0, 145.0),
			"vy": sin(ang) * rng.randf_range(28.0, 78.0) - rng.randf_range(45.0, 105.0),
			"sz0": rng.randf_range(76.0, 128.0),
			"sz1": rng.randf_range(165.0, 245.0),
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-0.9, 0.9),
			"delay": rng.randf_range(0.02, 0.14),
			"lit": (sm_i % 3 != 0),
		})

	# 4. 预生成 24 道速度对齐菱形余烬火星拖尾
	ember_streaks.clear()
	for em_i: int in range(24):
		var ea: float = (TAU * float(em_i) / 24.0) + rng.randf_range(-0.14, 0.14)
		ember_streaks.append({
			"ang": ea,
			"speed": rng.randf_range(340.0, 760.0),
			"lift": rng.randf_range(70.0, 195.0),
			"len": rng.randf_range(34.0, 76.0),
			"w": rng.randf_range(4.0, 8.5),
			"delay": rng.randf_range(0.0, 0.06),
			"dur": rng.randf_range(0.40, 0.72),
			"slam1": (em_i < 10),
		})

	# 5. 预生成 10 颗橘福福标志性焦糖蓬松爆米花（多瓣云团，非单圆点）
	popcorns.clear()
	for p_i: int in range(10):
		var pa: float = (TAU * float(p_i) / 10.0) + rng.randf_range(-0.18, 0.18)
		popcorns.append({
			"ang": pa,
			"speed": rng.randf_range(220.0, 480.0),
			"lift": rng.randf_range(145.0, 285.0),
			"sz": rng.randf_range(9.5, 14.5),
			"rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-9.0, 9.0),
			"delay": rng.randf_range(0.01, 0.07),
		})

	# 6. 预生成 12 颗水墨与朱砂飞溅墨滴
	ink_drops.clear()
	for d_i: int in range(12):
		var da: float = (TAU * float(d_i) / 12.0) + rng.randf_range(-0.20, 0.20)
		ink_drops.append({
			"ang": da,
			"dist": slam1_radius * rng.randf_range(0.55, 1.02),
			"sz": rng.randf_range(6.0, 13.0),
			"vermilion": (d_i % 3 == 0),
		})

	_queue_redraw_all()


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
		VFXManager.trigger_screen_shockwave(global_position, 0.042, 0.28, Color(0.95, 0.36, 0.12, 1.0))
		VFXManager.add_camera_trauma(0.32)
	if not _slam2_triggered and age >= SLAM2_TIME:
		_slam2_triggered = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.02, 2.2, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.064, 0.40, Color(1.0, 0.52, 0.16, 1.0))
		VFXManager.trigger_chromatic_pulse(0.018, 0.20)
		VFXManager.trigger_screen_flash(0.16, 0.05, Color(1.0, 0.86, 0.56, 1.0))
		VFXManager.add_camera_trauma(0.46)
		if on_slam2_callback.is_valid() and is_instance_valid(on_slam2_callback.get_object()):
			on_slam2_callback.call()
	if age >= TOTAL_DUR:
		cancel_and_free()
		return
	_queue_redraw_all()


## 绘制低对比水墨画意八卦地印（无硬边框线，用变宽笔触卦爻与柔边焦墨底盘托底）
func _draw_painterly_bagua_base(radius: float, rot: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var scorch_tex: Texture2D = VfxCraft2D.get_scorch_ring()
	# 焦墨水彩地面晕染（透视压扁 0.72，瞬间与地面融合）
	VfxCraft2D.draw_soft_tex(
		self, scorch_tex, Vector2.ZERO,
		Vector2(radius * 2.08, radius * 1.54), rot * 0.2,
		Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.52 * alpha)
	)
	# 柔和淡朱砂八卦笔触（变宽收尖，低透明仅作氛围衬托，绝不喧宾夺主）
	var trigram_col: Color = Color(0.76, 0.26, 0.11, 0.34 * alpha)
	var trigram_end: Color = Color(0.95, 0.55, 0.18, 0.24 * alpha)
	for k: int in range(8):
		var mid_a: float = rot + (float(k) + 0.5) * (TAU / 8.0)
		var d: Vector2 = Vector2(cos(mid_a), sin(mid_a))
		var p: Vector2 = Vector2(-d.y, d.x)
		for bar: int in range(3):
			var br: float = radius * (0.64 + float(bar) * 0.07)
			var hw: float = radius * 0.082
			var broken: bool = ((k >> bar) & 1) == 1
			if broken:
				var a0: Vector2 = (d * br - p * hw) * Vector2(1.0, 0.72)
				var a1: Vector2 = (d * br - p * (hw * 0.24)) * Vector2(1.0, 0.72)
				var b0: Vector2 = (d * br + p * (hw * 0.24)) * Vector2(1.0, 0.72)
				var b1: Vector2 = (d * br + p * hw) * Vector2(1.0, 0.72)
				VfxCraft2D.draw_tapered_ribbon(self, PackedVector2Array([a0, a0.lerp(a1, 0.5), a1]), 5.2, trigram_col, trigram_end, 0, 0.65)
				VfxCraft2D.draw_tapered_ribbon(self, PackedVector2Array([b0, b0.lerp(b1, 0.5), b1]), 5.2, trigram_col, trigram_end, 0, 0.65)
			else:
				var p0: Vector2 = (d * br - p * hw) * Vector2(1.0, 0.72)
				var p1: Vector2 = (d * br + p * hw) * Vector2(1.0, 0.72)
				VfxCraft2D.draw_tapered_ribbon(self, PackedVector2Array([p0, p0.lerp(p1, 0.5), p1]), 5.6, trigram_col, trigram_end, 0, 0.65)


## 计算虎威锅当前高度与挤压拉伸参数（供主层与 ADD 层共享）
func _compute_huwei_state() -> Dictionary:
	var huwei_y: float = -16.0
	var sx: float = 1.0
	var sy: float = 1.0
	var h_alpha: float = 1.0
	var drop_intensity: float = 0.0
	if age < SLAM1_TIME:
		var p1: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
		huwei_y = lerpf(-340.0, -16.0, pow(p1, 2.3))
		sx = lerpf(0.86, 0.94, p1)
		sy = lerpf(1.22, 1.10, p1)
		drop_intensity = p1
	elif age < SLAM1_TIME + 0.10:
		var sq1: float = clampf((age - SLAM1_TIME) / 0.10, 0.0, 1.0)
		huwei_y = -16.0
		sx = lerpf(1.28, 1.0, sq1)
		sy = lerpf(0.72, 1.0, sq1)
	elif age < SLAM2_TIME:
		var arc_t: float = clampf((age - (SLAM1_TIME + 0.10)) / (SLAM2_TIME - (SLAM1_TIME + 0.10)), 0.0, 1.0)
		huwei_y = -16.0 - sin(arc_t * PI) * 330.0
		if arc_t > 0.54:
			var fall2: float = (arc_t - 0.54) / 0.46
			sx = lerpf(0.96, 0.84, fall2)
			sy = lerpf(1.06, 1.24, fall2)
			drop_intensity = fall2
		else:
			sx = lerpf(0.92, 1.06, arc_t * 2.0)
			sy = lerpf(1.12, 0.96, arc_t * 2.0)
	else:
		var s2_post: float = clampf((age - SLAM2_TIME) / 0.65, 0.0, 1.0)
		huwei_y = -14.0
		var imp_decay: float = exp(-s2_post * 9.5)
		sx = 1.10 + 0.30 * imp_decay
		sy = 1.08 - 0.36 * imp_decay
		h_alpha = 1.0 - clampf((age - 0.92) / 0.28, 0.0, 1.0)
	return {"y": huwei_y, "sx": sx, "sy": sy, "alpha": h_alpha, "drop": drop_intensity}


## 主层绘制（BLEND_MODE_MIX）：焦墨地印、水墨斩击体、体积暗烟、虎威锅、火虎主体、焦糖爆米花
func _draw() -> void:
	_ensure_add_layer()
	_ensure_textures()
	var op: float = VFXManager.player_vfx_opacity
	var scorch_tex: Texture2D = VfxCraft2D.get_scorch_ring()
	var smoke_tex: Texture2D = VfxCraft2D.get_smoke_puff()
	var glow_tex: Texture2D = VfxCraft2D.get_soft_glow()

	# === 1. 地面水墨八卦晕染 & 焦土陨坑 ===
	if age < SLAM2_TIME:
		var lock_p: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
		var exp_p: float = clampf((age - SLAM1_TIME) / (SLAM2_TIME - SLAM1_TIME), 0.0, 1.0)
		var cur_r: float = lerpf(slam1_radius * 0.52, slam1_radius, lock_p) if age < SLAM1_TIME else lerpf(slam1_radius, slam2_radius * 0.94, 1.0 - pow(1.0 - exp_p, 2.2))
		_draw_painterly_bagua_base(cur_r, age * 0.45, op * 0.92)
		if age >= SLAM1_TIME:
			var s1_f: float = (1.0 - clampf((age - SLAM1_TIME) / 0.38, 0.0, 1.0)) * op
			VfxCraft2D.draw_soft_tex(
				self, scorch_tex, Vector2.ZERO,
				Vector2(slam1_radius * 1.55, slam1_radius * 1.12), 0.3,
				Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.62 * s1_f)
			)
	else:
		var s2_t: float = clampf((age - SLAM2_TIME) / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		var s2_e: float = 1.0 - pow(1.0 - minf(s2_t * 4.5, 1.0), 3.0)
		var s2_fade: float = (1.0 - pow(s2_t, 1.65)) * op
		var cur_r2: float = lerpf(slam1_radius * 0.88, slam2_radius, s2_e)
		_draw_painterly_bagua_base(cur_r2, SLAM2_TIME * 0.45 + s2_t * 0.25, s2_fade * 0.88)
		# 深邃焦炭陨坑核心（提供高对比暗底，让上层朱砂/橘金火浪自然发光）
		VfxCraft2D.draw_soft_tex(
			self, scorch_tex, Vector2.ZERO,
			Vector2(cur_r2 * 1.92, cur_r2 * 1.38), -0.45,
			Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.72 * s2_fade)
		)

	# === 2. 第一砸水墨-朱砂弯月斩弧 + 飞溅墨滴（0.16–0.44s）===
	if age >= SLAM1_TIME and age < SLAM1_TIME + 0.30:
		var u1: float = clampf((age - SLAM1_TIME) / 0.30, 0.0, 1.0)
		var e1: float = 1.0 - pow(1.0 - u1, 3.0)
		var f1: float = (1.0 - pow(u1, 1.5)) * op
		var r1: float = lerpf(slam1_radius * 0.45, slam1_radius * 0.96, e1)
		# 两条非对称水墨弯月笔触（外墨黑 + 内朱砂橘）
		VfxCraft2D.draw_tapered_arc(self, Vector2.ZERO, r1, -0.55 + u1 * 0.25, 1.85 + u1 * 0.25, lerpf(36.0, 10.0, u1), Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.78 * f1), Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.88 * f1), 24, 0.72, 0.45, 0.72)
		VfxCraft2D.draw_tapered_arc(self, Vector2.ZERO, r1 * 0.96, -0.45 + u1 * 0.25, 1.75 + u1 * 0.25, lerpf(22.0, 6.0, u1), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.82 * f1), Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.92 * f1), 24, 0.75, 0.42, 0.72)
		VfxCraft2D.draw_tapered_arc(self, Vector2.ZERO, r1 * 0.92, PI - 0.65 - u1 * 0.20, PI + 1.55 - u1 * 0.20, lerpf(30.0, 8.0, u1), Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.74 * f1), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.84 * f1), 22, 0.75, 0.45, 0.72)
		# 飞溅水墨/朱砂切线甩墨笔触（拒绝静态圆点）
		var drop_scale: float = sin(u1 * PI)
		for dp: Dictionary in ink_drops:
			var da: float = float(dp["ang"]) + u1 * 0.24
			var dd: float = float(dp["dist"]) * (0.68 + 0.36 * e1)
			var pos_d: Vector2 = Vector2(cos(da) * dd, sin(da) * dd * 0.72)
			var tang: Vector2 = Vector2(-sin(da), cos(da) * 0.72).normalized()
			var dlen: float = float(dp["sz"]) * (4.2 + 3.2 * drop_scale)
			var dw: float = float(dp["sz"]) * (0.85 + 0.35 * drop_scale)
			var dcol: Color = COL_VERMILION if bool(dp["vermilion"]) else COL_INK
			var dcol_mid: Color = COL_TANGERINE if bool(dp["vermilion"]) else Color(0.14, 0.06, 0.06, 1.0)
			VfxCraft2D.draw_velocity_streak(
				self, pos_d, tang, dlen, dw,
				Color(dcol.r, dcol.g, dcol.b, 0.88 * f1),
				Color(dcol_mid.r, dcol_mid.g, dcol_mid.b, 0.72 * f1),
				Color(dcol.r, dcol.g, dcol.b, 0.0), 0.22
			)

	# === 3. 第二砸水墨火浪冲击环 + 环绕液态火焰基底（0.51–1.25s）===
	if age >= SLAM2_TIME:
		var t2: float = age - SLAM2_TIME
		var u2: float = clampf(t2 / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		# 水墨火浪非对称双弧（彻底取代丑陋的锯齿折线圆）
		if t2 < 0.36:
			var sw_u: float = t2 / 0.36
			var sw_e: float = 1.0 - pow(1.0 - sw_u, 3.2)
			var sw_f: float = (1.0 - pow(sw_u, 1.4)) * op
			var sw_r: float = lerpf(slam2_radius * 0.28, slam2_radius * 1.04, sw_e)
			VfxCraft2D.draw_tapered_arc(self, Vector2.ZERO, sw_r, -0.35 + sw_u * 0.22, PI * 1.28 + sw_u * 0.22, lerpf(54.0, 14.0, sw_u), Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.72 * sw_f), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.88 * sw_f), 28, 0.72, 0.48, 0.72)
			VfxCraft2D.draw_tapered_arc(self, Vector2.ZERO, sw_r * 0.94, PI * 0.75 - sw_u * 0.18, PI * 2.25 - sw_u * 0.18, lerpf(46.0, 12.0, sw_u), Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.68 * sw_f), Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.86 * sw_f), 28, 0.74, 0.46, 0.72)
		# 环形焦土烈焰火床 + 贴地卷曲液态火舌（底座柔光+暖烟融合，绝非悬空孤立菱形）
		for fl: Dictionary in flame_plumes:
			var ft: float = t2 - float(fl["delay"])
			var fdur: float = float(fl["dur"])
			if ft < 0.0 or ft > fdur:
				continue
			var fu: float = ft / fdur
			var ff: float = sin(fu * PI) * (1.0 - fu * 0.28) * op
			var ang: float = float(fl["ang"])
			var dist: float = lerpf(slam2_radius * 0.42, slam2_radius * 0.86, clampf(float(fl["dist"]) / maxf(slam2_radius, 1.0), 0.15, 0.98)) * (0.78 + 0.26 * (1.0 - pow(1.0 - minf(fu * 2.2, 1.0), 2.5)))
			var base_p: Vector2 = Vector2(cos(ang) * dist, sin(ang) * dist * 0.68)
			# 先铺贴地柔光火床与暖烟托底，使火焰与地面连成一体火海
			var fl_w: float = float(fl["w"]) * 1.18 * (1.0 - fu * 0.36)
			VfxCraft2D.draw_soft_tex(self, smoke_tex, base_p + Vector2(0.0, 8.0), Vector2(fl_w * 3.1, fl_w * 1.8), ang * 0.4, Color(0.32, 0.08, 0.04, 0.48 * ff))
			VfxCraft2D.draw_soft_tex(self, glow_tex, base_p, Vector2(fl_w * 2.8, fl_w * 1.7), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.44 * ff))
			var up_dir: Vector2 = Vector2(sin(float(fl["tilt"])) * 0.55 + cos(ang) * 0.32, -1.0).normalized()
			var fl_len: float = float(fl["len"]) * 1.10 * (0.70 + 0.45 * sin(minf(fu * 1.6, 1.0) * PI * 0.5)) * (1.0 - fu * 0.30)
			var curl: float = (float(fl["curl"]) + cos(ang) * 0.35) * (0.75 + fu * 0.65)
			VfxCraft2D.draw_flame_tongue(
				self, base_p, up_dir, fl_len, fl_w,
				Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.82 * ff),
				Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.78 * ff),
				Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.0),
				curl
			)
		# 后景暗烟体积云团（先画在虎头与虎威后方托起层次）
		for sm: Dictionary in smoke_clouds:
			var st: float = t2 - float(sm["delay"])
			if st < 0.0 or st > 0.88:
				continue
			var su: float = st / 0.88
			var sf: float = clampf(su / 0.14, 0.0, 1.0) * (1.0 - pow(su, 1.5)) * op
			var drag_t: float = 1.0 - exp(-st * 3.2)
			var sx_p: float = float(sm["x0"]) + float(sm["vx"]) * drag_t * 0.48
			var sy_p: float = float(sm["y0"]) + float(sm["vy"]) * drag_t * 0.58
			var ssz: float = lerpf(float(sm["sz0"]), float(sm["sz1"]), pow(su, 0.75))
			var srot: float = float(sm["rot"]) + float(sm["spin"]) * st
			# 底层烟团带暖朱砂底光反射，高层退回深炭黑
			var warm_lit: float = clampf(1.0 - su * 2.2, 0.0, 1.0) if bool(sm["lit"]) else 0.0
			var scol: Color = COL_SMOKE_DARK.lerp(Color(0.62, 0.22, 0.09, 1.0), warm_lit * 0.78)
			scol.a = 0.58 * sf
			VfxCraft2D.draw_soft_tex(self, smoke_tex, Vector2(sx_p, sy_p), Vector2(ssz, ssz * 0.86), srot, scol)

	# === 4. 咆哮烈焰虎头（位于虎威锅后上方，自带暗墨朱砂对比底晕，自然融入火焰）===
	if age >= SLAM2_TIME and tiger_head_tex != null:
		var t2_h: float = age - SLAM2_TIME
		var u2_h: float = clampf(t2_h / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		var rise_e: float = 1.0 - pow(1.0 - minf(u2_h * 3.2, 1.0), 3.0)
		var head_fade: float = (1.0 - clampf((u2_h - 0.50) / 0.48, 0.0, 1.0)) * op
		if head_fade > 0.01:
			var head_scale: float = lerpf(0.38, 1.12, rise_e) + 0.05 * sin(u2_h * PI)
			var head_sz: float = 368.0 * head_scale
			var head_y: float = lerpf(-44.0, -188.0, rise_e) - u2_h * 26.0
			# 虎头背后柔和暗墨-朱砂对比云晕，让虎头轮廓如动画原画般立体突出
			VfxCraft2D.draw_soft_tex(self, glow_tex, Vector2(0.0, head_y + 12.0), Vector2(head_sz * 1.42, head_sz * 1.24), 0.0, Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.56 * head_fade))
			VfxCraft2D.draw_soft_tex(self, smoke_tex, Vector2(0.0, head_y + 24.0), Vector2(head_sz * 1.28, head_sz * 1.05), u2_h * 0.35, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.34 * head_fade))
			draw_set_transform(Vector2(0.0, head_y), 0.0, Vector2.ONE)
			draw_texture_rect(tiger_head_tex, Rect2(-head_sz * 0.5, -head_sz * 0.5, head_sz, head_sz), false, Color(1.04, 0.98, 0.94, 0.92 * head_fade))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 5. 黑金赛博虎威机械锅（带落地软投影与前缘包火融合）===
	if huwei_tex != null and age < 1.20:
		var hs: Dictionary = _compute_huwei_state()
		var hy: float = float(hs["y"])
		var sx: float = float(hs["sx"])
		var sy: float = float(hs["sy"])
		var ha: float = float(hs["alpha"]) * op
		var drop_i: float = float(hs["drop"])
		# 下坠水墨速度绸带（3 条收尖绸带，无硬直线）
		if drop_i > 0.02:
			for tr_i: int in range(3):
				var ox: float = (float(tr_i) - 1.0) * 52.0
				var rib: PackedVector2Array = PackedVector2Array([
					Vector2(ox, hy - 220.0),
					Vector2(ox * 0.85, hy - 110.0),
					Vector2(ox * 0.72, hy + 12.0),
				])
				VfxCraft2D.draw_tapered_ribbon(self, rib, 22.0 if tr_i == 1 else 14.0, Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.0), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.58 * drop_i * op), 0, 0.75)
		# 柔和接地暗影
		var sh_scale: float = clampf(1.0 + hy / 460.0, 0.35, 1.15)
		VfxCraft2D.draw_soft_tex(self, glow_tex, Vector2(0.0, 26.0), Vector2(240.0 * sh_scale, 96.0 * sh_scale), 0.0, Color(0.03, 0.01, 0.01, 0.72 * ha))
		var hw: float = 248.0
		draw_set_transform(Vector2(0.0, hy), 0.0, Vector2(sx, sy))
		draw_texture_rect(huwei_tex, Rect2(-hw * 0.5, -hw * 0.5, hw, hw), false, Color(1.02, 1.0, 0.98, ha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 锅底前缘包裹的 3 簇贴地火焰（让虎威锅“坐”在烈火中而非贴纸悬浮）
		if age >= SLAM2_TIME and ha > 0.05:
			var wrap_f: float = clampf(1.0 - (age - SLAM2_TIME) / 0.58, 0.0, 1.0) * ha
			for wi: int in range(3):
				var wx: float = (float(wi) - 1.0) * 58.0
				VfxCraft2D.draw_flame_tongue(
					self, Vector2(wx, 22.0), Vector2(wx * 0.004, -1.0).normalized(),
					lerpf(56.0, 82.0, float(wi == 1)), 42.0,
					Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.78 * wrap_f),
					Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.72 * wrap_f),
					Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.0),
					(float(wi) - 1.0) * 0.45
				)

	# === 6. 橘福福标志性焦糖蓬松爆米花礼花（多瓣云团+焦糖暗边，绝非圆点）===
	if age >= SLAM2_TIME:
		var t2_p: float = age - SLAM2_TIME
		for pc: Dictionary in popcorns:
			var pt: float = t2_p - float(pc["delay"])
			if pt < 0.0 or pt > 0.76:
				continue
			var pu: float = pt / 0.76
			var pf: float = (1.0 - pu * pu) * op
			var pa: float = float(pc["ang"])
			var spd: float = float(pc["speed"])
			var lift: float = float(pc["lift"])
			var rad: float = 82.0 + spd * pt * (1.18 - 0.34 * pu)
			var px: float = cos(pa) * rad
			var py: float = -24.0 + sin(pa) * rad * 0.72 - lift * absf(sin(pu * PI * 1.30)) * (1.0 - 0.35 * pu)
			var psz: float = float(pc["sz"]) * (1.08 - pu * 0.42)
			var prot: float = float(pc["rot"]) + float(pc["spin"]) * pt
			draw_set_transform(Vector2(px, py), prot, Vector2.ONE)
			# 焦糖外底 + 三瓣象牙白蓬松爆米花云朵
			draw_circle(Vector2(0.0, 1.5), psz * 0.92, Color(0.76, 0.44, 0.14, 0.92 * pf))
			draw_circle(Vector2(-psz * 0.38, -psz * 0.22), psz * 0.62, Color(1.0, 0.95, 0.82, 0.96 * pf))
			draw_circle(Vector2(psz * 0.38, -psz * 0.18), psz * 0.58, Color(1.0, 0.95, 0.82, 0.96 * pf))
			draw_circle(Vector2(0.0, psz * 0.32), psz * 0.54, Color(1.0, 0.92, 0.74, 0.94 * pf))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 叠加发光层（BLEND_MODE_ADD，z_index=23）：柔光辉光、熔岩脉络、白热切线、虎鬃火丝与高速火星
func _draw_additive_overlay(ci: CanvasItem) -> void:
	var op: float = VFXManager.player_vfx_opacity
	var glow_tex: Texture2D = VfxCraft2D.get_soft_glow()
	var flare_tex: Texture2D = VfxCraft2D.get_flare_streak()

	# === 1. 下落蓄力中心柔光池（0.00–0.16s）===
	if age < SLAM1_TIME:
		var p1: float = clampf(age / SLAM1_TIME, 0.0, 1.0)
		VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam1_radius * 1.15 * p1, slam1_radius * 0.78 * p1), 0.0, Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.30 * p1 * op))

	# === 2. 第一砸白热柔光爆发 + 熔岩裂纹 + 刀锋白热切线（0.16–0.51s）===
	if age >= SLAM1_TIME and age < SLAM2_TIME:
		var t1: float = age - SLAM1_TIME
		if t1 < 0.12:
			var fl1: float = (1.0 - t1 / 0.12) * op
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam1_radius * 1.75, slam1_radius * 1.12), 0.0, Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.56 * fl1))
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam1_radius * 0.92, slam1_radius * 0.58), 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.72 * fl1))
			VfxCraft2D.draw_soft_tex(ci, flare_tex, Vector2.ZERO, Vector2(slam1_radius * 1.85, 90.0), 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.62 * fl1))
		# 第一砸水墨弯月内侧锐利白热切线
		if t1 < 0.24:
			var u1: float = t1 / 0.24
			var e1: float = 1.0 - pow(1.0 - u1, 3.0)
			var f1: float = (1.0 - u1) * op
			var r1: float = lerpf(slam1_radius * 0.45, slam1_radius * 0.96, e1)
			VfxCraft2D.draw_tapered_arc(ci, Vector2.ZERO, r1 * 0.97, -0.35 + u1 * 0.22, 1.60 + u1 * 0.22, lerpf(9.0, 2.2, u1), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.62 * f1), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * f1), 22, 0.80, 0.5, 0.72)
		# 第一砸 5 条弯曲熔岩地裂
		var c1_f: float = (1.0 - clampf(t1 / 0.35, 0.0, 1.0)) * op
		for fis: Dictionary in fissures:
			if not bool(fis["slam1"]):
				continue
			var pts: PackedVector2Array = fis["pts"] as PackedVector2Array
			var scaled: PackedVector2Array = PackedVector2Array()
			for pt: Vector2 in pts:
				scaled.append(pt * 0.72)
			VfxCraft2D.draw_tapered_ribbon(ci, scaled, float(fis["w"]) * 0.85, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.62 * c1_f), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.0), 1, 0.9)
			VfxCraft2D.draw_tapered_ribbon(ci, scaled, float(fis["w"]) * 0.32, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.78 * c1_f), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.0), 1, 1.1)

	# === 3. 第二砸大高潮：透视柔光爆发 + 9 条呼吸熔岩脉络 + 液态火核 + 虎鬃火丝 ===
	if age >= SLAM2_TIME:
		var t2: float = age - SLAM2_TIME
		var u2: float = clampf(t2 / (TOTAL_DUR - SLAM2_TIME), 0.0, 1.0)
		var s2_e: float = 1.0 - pow(1.0 - minf(u2 * 4.5, 1.0), 3.0)
		var s2_fade: float = (1.0 - pow(u2, 1.65)) * op
		# 0.00–0.14s 极速爆发柔光（快速衰减，绝不糊屏）
		if t2 < 0.16:
			var fl2: float = (1.0 - t2 / 0.16) * op
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam2_radius * 2.10, slam2_radius * 1.35), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.48 * fl2))
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam2_radius * 1.35, slam2_radius * 0.86), 0.0, Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.56 * fl2))
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam2_radius * 0.68, slam2_radius * 0.44), 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.84 * fl2))
			VfxCraft2D.draw_soft_tex(ci, flare_tex, Vector2.ZERO, Vector2(slam2_radius * 2.15, 120.0), 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.68 * fl2))
		# 柔和地面余温光晕
		VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2.ZERO, Vector2(slam2_radius * 1.45, slam2_radius * 0.98), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.24 * s2_fade))
		# 9 条有机弯曲熔岩脉络（外朱砂辉光 + 内象牙白热核心）
		for fis2: Dictionary in fissures:
			var pts2: PackedVector2Array = fis2["pts"] as PackedVector2Array
			var scaled2: PackedVector2Array = PackedVector2Array()
			for pt2: Vector2 in pts2:
				scaled2.append(pt2 * s2_e)
			var pulse: float = 0.72 + 0.28 * sin(age * 11.0 + float(fis2["phase"]))
			var w2: float = float(fis2["w"])
			VfxCraft2D.draw_tapered_ribbon(ci, scaled2, w2 * 1.35, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.58 * pulse * s2_fade), Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.0), 1, 0.85)
			VfxCraft2D.draw_tapered_ribbon(ci, scaled2, w2 * 0.48, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.82 * pulse * s2_fade), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.0), 1, 1.05)
		# 水墨火浪白热内锋（0.00–0.28s）
		if t2 < 0.28:
			var sw_u: float = t2 / 0.28
			var sw_e: float = 1.0 - pow(1.0 - sw_u, 3.2)
			var sw_f: float = (1.0 - sw_u) * op
			var sw_r: float = lerpf(slam2_radius * 0.28, slam2_radius * 1.04, sw_e)
			VfxCraft2D.draw_tapered_arc(ci, Vector2.ZERO, sw_r * 0.99, -0.20 + sw_u * 0.22, PI * 1.15 + sw_u * 0.22, lerpf(12.0, 2.5, sw_u), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.65 * sw_f), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * sw_f), 26, 0.78, 0.5, 0.72)
			VfxCraft2D.draw_tapered_arc(ci, Vector2.ZERO, sw_r * 0.93, PI * 0.85 - sw_u * 0.18, PI * 2.15 - sw_u * 0.18, lerpf(10.0, 2.0, sw_u), Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.62 * sw_f), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.88 * sw_f), 26, 0.78, 0.5, 0.72)
		# 液态火舌白热内芯 + 贴地火海暖光辉光
		for fl2: Dictionary in flame_plumes:
			var ft2: float = t2 - float(fl2["delay"])
			var fdur2: float = float(fl2["dur"])
			if ft2 < 0.0 or ft2 > fdur2:
				continue
			var fu2: float = ft2 / fdur2
			var ff2: float = sin(fu2 * PI) * (1.0 - fu2 * 0.34) * op
			var ang2: float = float(fl2["ang"])
			var dist2: float = lerpf(slam2_radius * 0.42, slam2_radius * 0.86, clampf(float(fl2["dist"]) / maxf(slam2_radius, 1.0), 0.15, 0.98)) * (0.78 + 0.26 * (1.0 - pow(1.0 - minf(fu2 * 2.2, 1.0), 2.5)))
			var base_p2: Vector2 = Vector2(cos(ang2) * dist2, sin(ang2) * dist2 * 0.68)
			var up_dir2: Vector2 = Vector2(sin(float(fl2["tilt"])) * 0.55 + cos(ang2) * 0.32, -1.0).normalized()
			var fl_len2: float = float(fl2["len"]) * 0.68 * (0.70 + 0.45 * sin(minf(fu2 * 1.6, 1.0) * PI * 0.5)) * (1.0 - fu2 * 0.30)
			var fl_w2: float = float(fl2["w"]) * 0.56 * (1.0 - fu2 * 0.36)
			VfxCraft2D.draw_soft_tex(ci, glow_tex, base_p2, Vector2(fl_w2 * 4.5, fl_w2 * 2.8), 0.0, Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.34 * ff2))
			VfxCraft2D.draw_flame_tongue(
				ci, base_p2, up_dir2, fl_len2, fl_w2,
				Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.66 * ff2),
				Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.54 * ff2),
				Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.0),
				(float(fl2["curl"]) + cos(ang2) * 0.35) * 0.72
			)
		# 烈焰虎头柔光背晕与 4 条平滑 10 点飘逸虎鬃火丝（彻底告别生硬折线括号）
		var rise_e: float = 1.0 - pow(1.0 - minf(u2 * 3.2, 1.0), 3.0)
		var head_fade: float = (1.0 - clampf((u2 - 0.50) / 0.48, 0.0, 1.0)) * op
		if head_fade > 0.01:
			var head_y: float = lerpf(-44.0, -188.0, rise_e) - u2 * 26.0
			VfxCraft2D.draw_soft_tex(ci, glow_tex, Vector2(0.0, head_y), Vector2(490.0, 410.0), 0.0, Color(COL_TANGERINE.r, COL_TANGERINE.g, COL_TANGERINE.b, 0.38 * head_fade))
			for side_m: float in [-1.0, 1.0]:
				for strand: int in range(2):
					var mane_pts: PackedVector2Array = PackedVector2Array()
					var rad_off: float = 104.0 + float(strand) * 34.0
					for mp: int in range(10):
						var mu_p: float = float(mp) / 9.0
						var mx: float = side_m * (rad_off + sin(mu_p * PI * 0.92) * (64.0 + float(strand) * 26.0) + sin(mu_p * PI * 2.0 + age * 7.0) * 8.0)
						var my: float = head_y + 52.0 - mu_p * (175.0 + float(strand) * 28.0) - u2 * 32.0 * mu_p
						mane_pts.append(Vector2(mx, my))
					var m_col: Color = COL_VERMILION if strand == 1 else COL_TANGERINE
					VfxCraft2D.draw_tapered_ribbon(ci, mane_pts, 18.0 - float(strand) * 5.0, Color(m_col.r, m_col.g, m_col.b, 0.56 * head_fade), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.0), 0, 0.78)

	# === 4. 高速速度对齐菱形火星拖尾（第一砸 & 第二砸）===
	for em: Dictionary in ember_streaks:
		var is_s1: bool = bool(em["slam1"])
		var spawn_t: float = (SLAM1_TIME if is_s1 else SLAM2_TIME) + float(em["delay"])
		var et: float = age - spawn_t
		var edur: float = float(em["dur"])
		if et < 0.0 or et > edur:
			continue
		var eu: float = et / edur
		var ef: float = (1.0 - eu * eu) * op
		var ea: float = float(em["ang"])
		var drag: float = 1.0 - exp(-et * 4.2)
		var spd: float = float(em["speed"])
		var ex: float = cos(ea) * spd * drag * 0.32
		var ey: float = sin(ea) * spd * drag * 0.24 - float(em["lift"]) * eu
		var vel_dir: Vector2 = Vector2(cos(ea) * spd * exp(-et * 4.2), sin(ea) * spd * 0.75 * exp(-et * 4.2) - float(em["lift"]) / edur).normalized()
		var elen: float = float(em["len"]) * (1.15 - eu * 0.75)
		var ew: float = float(em["w"]) * (1.0 - eu * 0.55)
		VfxCraft2D.draw_velocity_streak(
			ci, Vector2(ex, ey), vel_dir, elen, ew,
			Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.94 * ef),
			Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.78 * ef),
			Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.0)
		)


static func spawn(target_center: Vector2, p_slam1_radius: float = 420.0, p_slam2_radius: float = 560.0, p_on_slam2: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(target_center, p_slam1_radius, int(Time.get_ticks_usec() % 100000), p_slam2_radius, p_on_slam2)
	VFXManager.register_external_vfx(node)
	return node

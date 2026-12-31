class_name VfxUltHoshinoHorus
extends Node2D

const SHIELD_TEX_PATH: String = "res://assets/art/vfx_ult_hoshino_shield.png"
const SHOTGUN_TEX_PATH: String = "res://assets/art/vfx_ult_hoshino_shotgun.png"
const TOTAL_DUR: float = 1.18
const BLAST_TIMES: Array[float] = [0.14, 0.36, 0.58]

var age: float = 0.0
var center_angle: float = 0.0
var cone_radius: float = 640.0
var cone_half_arc: float = deg_to_rad(52.0)
var shield_wave_radius: float = 680.0
var follow_target: Node2D = null
var on_blast_callback: Callable = Callable()
var shield_tex: Texture2D = null
var shotgun_tex: Texture2D = null
var _blast_triggered: Array[bool] = [false, false, false]
var shells: Array[Dictionary] = []
var pellets: Array[Array] = []
var shatter_shards: Array[Dictionary] = []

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
	if shield_tex == null:
		shield_tex = _load_tex(SHIELD_TEX_PATH)
	if shotgun_tex == null:
		shotgun_tex = _load_tex(SHOTGUN_TEX_PATH)

func activate(
	origin: Vector2,
	p_cone_radius: float = 640.0,
	p_center_angle: float = 0.0,
	p_half_arc: float = deg_to_rad(52.0),
	p_follow: Node2D = null,
	p_on_blast: Callable = Callable(),
	seed_val: int = 101
) -> void:
	global_position = origin
	cone_radius = clampf(p_cone_radius, 360.0, 760.0)
	shield_wave_radius = maxf(cone_radius * 1.06, 620.0)
	center_angle = p_center_angle
	cone_half_arc = clampf(p_half_arc, 0.55, 1.10)
	follow_target = p_follow
	on_blast_callback = p_on_blast
	age = 0.0
	_blast_triggered = [false, false, false]
	_ensure_textures()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	# 预生成 3 发射击的 11 条弹丸射线轨迹与 12 枚弹跳金色霰弹壳
	pellets.clear()
	shells.clear()
	var facing_left: bool = cos(center_angle) < -0.05
	var eject_sign: float = 1.0 if facing_left else -1.0
	for b_idx: int in range(3):
		var b_list: Array = []
		for p_i: int in range(11):
			var frac: float = (float(p_i) / 10.0) * 2.0 - 1.0
			var ang_off: float = frac * cone_half_arc * 0.94 + rng.randf_range(-0.04, 0.04)
			b_list.append({
				"ang_off": ang_off,
				"len_ratio": rng.randf_range(0.76, 1.04),
				"width": rng.randf_range(2.8, 5.4),
				"pink": (p_i % 2 == 0),
			})
		pellets.append(b_list)
		for s_i: int in range(4):
			shells.append({
				"spawn_t": BLAST_TIMES[b_idx] + float(s_i) * 0.014,
				"vx": eject_sign * rng.randf_range(85.0, 195.0) + rng.randf_range(-28.0, 28.0),
				"vy": -rng.randf_range(160.0, 275.0),
				"spin": rng.randf_range(-16.0, 16.0),
				"rot0": rng.randf_range(0.0, TAU),
				"floor_y": rng.randf_range(22.0, 48.0),
			})
	# 预生成清弹冲击波碎裂菱形晶体
	shatter_shards.clear()
	for k: int in range(18):
		var a: float = (TAU * float(k) / 18.0) + rng.randf_range(-0.14, 0.14)
		shatter_shards.append({
			"ang": a,
			"r_mult": rng.randf_range(0.68, 1.08),
			"size": rng.randf_range(7.0, 14.0),
			"spin": rng.randf_range(-7.0, 7.0),
		})
	queue_redraw()

func on_pool_released() -> void:
	follow_target = null
	on_blast_callback = Callable()

func _process(delta: float) -> void:
	if TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)
	if follow_target != null and is_instance_valid(follow_target):
		global_position = follow_target.global_position
	for b_idx: int in range(3):
		if not _blast_triggered[b_idx] and age >= BLAST_TIMES[b_idx]:
			_blast_triggered[b_idx] = true
			AudioManager.play_sfx(&"sfx_hit_super_crit" if b_idx == 2 else &"sfx_wpn_smg", 0.04, 1.8 if b_idx == 2 else 1.0, 0.02)
			VFXManager.add_camera_trauma(0.24 if b_idx == 2 else 0.16)
			if b_idx == 2:
				VFXManager.trigger_screen_shockwave(global_position, 0.036, 0.28, Color(1.95, 0.68, 1.18, 1.0))
			# 第 1 发伤害已在切入完成瞬间结算，第 2/3 发通过回调精准同步伤害与特效！
			if b_idx >= 1 and on_blast_callback.is_valid() and is_instance_valid(on_blast_callback.get_object()):
				on_blast_callback.call(b_idx)
	if age >= TOTAL_DUR:
		if not PoolManager.release_node(self):
			queue_free()
		return
	queue_redraw()

func _draw_abydos_halo(center: Vector2, base_r: float, rot: float, pulse: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var r: float = base_r * pulse
	var white_h: Color = Color(2.25, 2.38, 2.48, 0.88 * alpha)
	var cyan_h: Color = Color(0.42, 2.02, 2.48, 0.78 * alpha)
	var pink_h: Color = Color(2.22, 1.12, 1.68, 0.66 * alpha)
	draw_arc(center, r, rot + 0.22, rot + PI - 0.22, 28, white_h, 4.2, true)
	draw_arc(center, r, rot + PI + 0.22, rot + TAU - 0.22, 28, white_h, 4.2, true)
	draw_arc(center, r * 0.68, -rot * 1.3, -rot * 1.3 + TAU * 0.86, 26, cyan_h, 2.8, true)
	var wdir: Vector2 = Vector2.from_angle(rot * 0.25)
	var wperp: Vector2 = Vector2(-wdir.y, wdir.x)
	for side: float in [-1.0, 1.0]:
		var p0: Vector2 = center + wdir * (side * r * 0.72)
		var p1: Vector2 = center + wdir * (side * r * 1.52)
		draw_line(p0, p1, white_h, 3.6, true)
		draw_line(p0 + wperp * 6.5, p1 - wdir * (side * r * 0.16) + wperp * 6.5, cyan_h, 2.2, true)
		draw_line(p0 - wperp * 6.5, p1 - wdir * (side * r * 0.16) - wperp * 6.5, pink_h, 2.2, true)

func _draw_sector_ribbon(a0: float, a1: float, r_in: float, r_out: float, col_in: Color, col_out: Color, steps: int = 18) -> void:
	for i: int in range(steps):
		var f0: float = float(i) / float(steps)
		var f1: float = float(i + 1) / float(steps)
		var d0: Vector2 = Vector2.from_angle(lerpf(a0, a1, f0))
		var d1: Vector2 = Vector2.from_angle(lerpf(a0, a1, f1))
		var c: Color = col_in.lerp(col_out, 0.5)
		draw_colored_polygon(PackedVector2Array([d0 * r_in, d0 * r_out, d1 * r_out, d1 * r_in]), c)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity
	var env_fade: float = 1.0 - clampf((age - 0.86) / 0.32, 0.0, 1.0)
	if env_fade <= 0.01:
		return
	var aim_dir: Vector2 = Vector2.from_angle(center_angle)
	var perp_dir: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var facing_left: bool = cos(center_angle) < -0.05

	# === 1. 全向清弹冲击波（0.00–0.56s）===
	if age < 0.58:
		var wt: float = clampf(age / 0.58, 0.0, 1.0)
		var we: float = 1.0 - pow(1.0 - wt, 3.0)
		var wf: float = (1.0 - pow(wt, 1.7)) * op
		var wr: float = lerpf(56.0, shield_wave_radius, we)
		draw_circle(Vector2.ZERO, wr * 0.90, Color(0.36, 1.15, 1.68, 0.08 * wf))
		draw_arc(Vector2.ZERO, wr, 0.0, TAU, 64, Color(0.45, 2.02, 2.48, 0.74 * wf), lerpf(10.0, 2.0, wt), true)
		draw_arc(Vector2.ZERO, wr * 0.86, 0.0, TAU, 56, Color(2.25, 2.38, 2.48, 0.44 * wf), lerpf(4.5, 1.0, wt), true)
		# 六边形战术力场线框
		var hex_pts: PackedVector2Array = PackedVector2Array()
		var hrot: float = wt * 0.72
		for hk: int in range(7):
			hex_pts.append(Vector2.from_angle(hrot + float(hk % 6) * (TAU / 6.0)) * (wr * 0.74))
		draw_polyline(hex_pts, Color(0.48, 1.98, 2.45, 0.46 * wf), lerpf(3.2, 1.0, wt), true)
		# 弹碎敌方弹幕的青白菱形晶体碎片
		for sh: Dictionary in shatter_shards:
			var sa: float = float(sh["ang"])
			var sr: float = wr * float(sh["r_mult"])
			var sp: Vector2 = Vector2.from_angle(sa) * sr
			var ssz: float = float(sh["size"]) * (1.0 - wt * 0.55)
			var srot: float = sa + wt * float(sh["spin"])
			var sd: Vector2 = Vector2.from_angle(srot)
			var sp2: Vector2 = Vector2(-sd.y, sd.x)
			var dpts: PackedVector2Array = PackedVector2Array([
				sp + sd * ssz, sp + sp2 * (ssz * 0.52), sp - sd * ssz, sp - sp2 * (ssz * 0.52),
			])
			draw_colored_polygon(dpts, Color(0.65, 2.25, 2.55, 0.68 * wf))

	# === 2. 计算当前后坐力与光环脉冲（来自 3 发重型霰弹）===
	var recoil_kick: float = 0.0
	var muzzle_pitch: float = 0.0
	var halo_pulse: float = 1.0
	var active_cone_alpha: float = 0.0
	for b_idx: int in range(3):
		var dt_b: float = age - BLAST_TIMES[b_idx]
		if dt_b >= 0.0 and dt_b < 0.28:
			var bt: float = clampf(dt_b / 0.28, 0.0, 1.0)
			var kick_env: float = exp(-bt * 6.5)
			var shot_scale: float = 1.25 if b_idx == 2 else 1.0
			recoil_kick += 34.0 * shot_scale * kick_env
			muzzle_pitch += (-0.14 if not facing_left else 0.14) * shot_scale * kick_env
			halo_pulse = maxf(halo_pulse, 1.0 + 0.26 * shot_scale * kick_env)
			active_cone_alpha = maxf(active_cone_alpha, 1.0 - bt)

			# 104° 重型喷子扇形爆裂弹幕特效
			var bf: float = (1.0 - pow(bt, 1.5)) * op
			var be: float = 1.0 - pow(1.0 - minf(bt * 3.8, 1.0), 3.0)
			var a_lo: float = center_angle - cone_half_arc
			var a_hi: float = center_angle + cone_half_arc
			var r_now: float = lerpf(110.0, cone_radius * (1.06 if b_idx == 2 else 0.96), be)
			var muzzle_origin: Vector2 = aim_dir * 108.0
			# 克制通透的粉金+天青冲击扇面（绝不死白糊屏）
			_draw_sector_ribbon(
				a_lo, a_hi, 72.0, r_now,
				Color(2.05, 0.62, 1.18, 0.22 * bf),
				Color(0.42, 1.88, 2.38, 0.10 * bf),
				18
			)
			# 扇形冲击波前沿双弧线
			draw_arc(Vector2.ZERO, r_now, a_lo, a_hi, 32, Color(2.35, 0.92, 1.56, 0.84 * bf), lerpf(7.5, 1.8, bt), true)
			draw_arc(Vector2.ZERO, r_now * 0.78, a_lo, a_hi, 28, Color(0.55, 2.15, 2.48, 0.68 * bf), lerpf(4.2, 1.0, bt), true)
			# 11 条高能重型霰弹丸爆裂射线
			var b_pellets: Array = pellets[b_idx]
			for p_var: Variant in b_pellets:
				var pd: Dictionary = p_var as Dictionary
				var p_ang: float = center_angle + float(pd["ang_off"])
				var p_dir: Vector2 = Vector2.from_angle(p_ang)
				var p_len: float = r_now * float(pd["len_ratio"])
				var stagger_frac: float = fmod(absf(float(pd["ang_off"])) * 3.7, 0.28)
				var bolt_tail: float = lerpf(22.0, p_len * (0.58 + stagger_frac), clampf(bt * 1.35, 0.0, 1.0))
				var p_start: Vector2 = muzzle_origin + p_dir * bolt_tail
				var p_end: Vector2 = muzzle_origin + p_dir * maxf(p_len - 88.0, bolt_tail + 48.0)
				var pw: float = float(pd["width"]) * (1.0 - bt * 0.48)
				var is_pink: bool = bool(pd["pink"])
				var col_outer: Color = Color(2.35, 0.56, 1.24, 0.84 * bf) if is_pink else Color(2.40, 1.88, 0.52, 0.82 * bf)
				draw_line(p_start, p_end, Color(0.10, 0.05, 0.14, 0.46 * bf), pw + 3.2, true)
				draw_line(p_start, p_end, col_outer, pw, true)
				draw_line(p_start.lerp(p_end, 0.45), p_end, Color(2.48, 2.42, 2.50, 0.92 * bf), pw * 0.48, true)
				draw_circle(p_end, pw * 1.25, Color(2.48, 2.24, 1.32, 0.84 * bf))
			# 枪口星芒火光
			if bt < 0.45:
				var mf: float = (1.0 - bt / 0.45) * op
				var m_r: float = lerpf(68.0, 18.0, bt / 0.45) * shot_scale
				draw_circle(muzzle_origin, m_r * 0.48, Color(2.45, 1.88, 0.82, 0.65 * mf))
				draw_circle(muzzle_origin, m_r * 0.24, Color(2.50, 2.45, 2.40, 0.92 * mf))
				for s_ray: int in range(6):
					var ra: float = center_angle + (float(s_ray) - 2.5) * 0.42
					var rd: Vector2 = Vector2.from_angle(ra)
					draw_line(muzzle_origin, muzzle_origin + rd * m_r, Color(2.45, 1.42, 0.78, 0.84 * mf), 3.4 * mf, true)

	# === 3. 扇形战术瞄准锁定预警线（0.00–0.76s）===
	if age < 0.82:
		var tf: float = (1.0 - clampf((age - 0.56) / 0.26, 0.0, 1.0)) * op
		var a_lo2: float = center_angle - cone_half_arc
		var a_hi2: float = center_angle + cone_half_arc
		draw_line(Vector2.ZERO, Vector2.from_angle(a_lo2) * cone_radius, Color(0.54, 2.08, 2.48, 0.42 * tf), 2.4, true)
		draw_line(Vector2.ZERO, Vector2.from_angle(a_hi2) * cone_radius, Color(0.54, 2.08, 2.48, 0.42 * tf), 2.4, true)
		draw_arc(Vector2.ZERO, cone_radius, a_lo2, a_hi2, 32, Color(2.25, 0.88, 1.48, 0.36 * tf), 2.2, true)

	# === 4. 巨型半透明天青 + 白字「ABYDOS」战术防爆盾 ===
	_ensure_textures()
	var shield_pop: float = clampf(age / 0.10, 0.0, 1.0)
	var shield_scale: float = lerpf(0.42, 1.08, shield_pop) if age < 0.10 else lerpf(1.08, 1.0, clampf((age - 0.10) / 0.08, 0.0, 1.0))
	# 第 1 幕正面护身，第 2 幕微侧移至左翼护体，为粉色荷鲁斯之眼霰弹枪让出绝佳构图视野！
	var side_shift_t: float = clampf((age - 0.10) / 0.12, 0.0, 1.0)
	var guard_side: float = 1.0 if not facing_left else -1.0
	var shield_pos: Vector2 = aim_dir * lerpf(68.0, 58.0, side_shift_t) + perp_dir * (guard_side * lerpf(0.0, 62.0, side_shift_t))
	var shield_h: float = 210.0 * shield_scale
	var shield_w: float = shield_h * 0.75
	if shield_tex != null:
		# 天青发光能量背衬
		draw_set_transform(shield_pos, center_angle * 0.16, Vector2(1.07, 1.05))
		draw_texture_rect(shield_tex, Rect2(-shield_w * 0.5, -shield_h * 0.5, shield_w, shield_h), false, Color(0.45, 2.05, 2.48, 0.34 * env_fade * op))
		# 防爆盾清晰主立绘（保留半透明能量质感与「ABYDOS」白字锐度）
		draw_set_transform(shield_pos, center_angle * 0.16, Vector2.ONE)
		draw_texture_rect(shield_tex, Rect2(-shield_w * 0.5, -shield_h * 0.5, shield_w, shield_h), false, Color(1.06, 1.08, 1.10, 0.94 * env_fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 5. 巨型粉色「荷鲁斯之眼」泵动式霰弹枪 ===
	if age >= 0.07 and shotgun_tex != null:
		var gun_in: float = clampf((age - 0.07) / 0.08, 0.0, 1.0)
		var gun_scale: float = lerpf(0.55, 1.0, 1.0 - pow(1.0 - gun_in, 3.0))
		var gun_len: float = 318.0 * gun_scale
		var gun_h: float = gun_len * 0.40
		var gun_pos: Vector2 = aim_dir * (38.0 - recoil_kick) + Vector2(0.0, -6.0)
		var gun_rot: float = center_angle + muzzle_pitch
		var gun_sy: float = -1.0 if facing_left else 1.0
		# 樱粉+鎏金高光轮廓背衬
		draw_set_transform(gun_pos, gun_rot, Vector2(1.05, gun_sy * 1.08))
		draw_texture_rect(shotgun_tex, Rect2(-gun_len * 0.24, -gun_h * 0.5, gun_len, gun_h), false, Color(2.25, 0.86, 1.52, 0.34 * gun_in * env_fade * op))
		# 荷鲁斯之眼霰弹枪清晰主体
		draw_set_transform(gun_pos, gun_rot, Vector2(1.0, gun_sy))
		draw_texture_rect(shotgun_tex, Rect2(-gun_len * 0.24, -gun_h * 0.5, gun_len, gun_h), false, Color(1.08, 1.06, 1.08, gun_in * env_fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 6. 跳动的金色霰弹壳抛壳 ===
	for sh_var: Variant in shells:
		var sd: Dictionary = sh_var as Dictionary
		var st: float = age - float(sd["spawn_t"])
		if st < 0.0 or st > 0.62:
			continue
		var sf: float = 1.0 - clampf((st - 0.36) / 0.26, 0.0, 1.0)
		var sx: float = float(sd["vx"]) * st
		var sy: float = -12.0 + float(sd["vy"]) * st + 460.0 * st * st
		var fy: float = float(sd["floor_y"])
		if sy > fy:
			var over: float = sy - fy
			sy = fy - absf(sin(over * 0.08)) * minf(over * 0.42, 22.0)
		var s_rot: float = float(sd["rot0"]) + float(sd["spin"]) * st
		draw_set_transform(Vector2(sx, sy), s_rot, Vector2.ONE)
		# 经典红/粉弹体 + 亮金铜底霰弹壳
		draw_rect(Rect2(-7.0, -3.4, 14.0, 6.8), Color(0.10, 0.06, 0.08, 0.72 * sf), true)
		draw_rect(Rect2(-5.8, -2.4, 7.6, 4.8), Color(2.25, 0.52, 0.92, 0.96 * sf), true)
		draw_rect(Rect2(1.8, -2.4, 4.2, 4.8), Color(2.45, 2.02, 0.46, 0.98 * sf), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 7. 头顶阿拜多斯标志性几何光环闪耀 ===
	_draw_abydos_halo(Vector2(0.0, -84.0), 34.0, age * 1.45, halo_pulse, env_fade * op)

static func spawn(origin: Vector2, p_center_angle: float, p_cone_radius: float = 700.0, p_cone_half_arc: float = 0.91, p_follow_target: Node2D = null, p_on_blast: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(origin, p_cone_radius, p_center_angle, p_cone_half_arc, p_follow_target, p_on_blast, int(Time.get_ticks_usec() % 100000))
	return node

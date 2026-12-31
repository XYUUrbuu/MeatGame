class_name VfxUltHoshinoHorus
extends Node2D
## 临战星野专属奥义【战术镇压 · 「荷鲁斯之眼」铁壁连轰】全层次演出节点：
## 1. 起手铁壁（0.00–0.14s）：天青+白字「ABYDOS」重型防爆盾弹性砸地展开 + 接地阴影/地波 + 双层反向旋转六边形蜂巢清弹力场；
## 2. 铁壁连轰（0.14s / 0.36s）：粉色「荷鲁斯之眼」泵动霰弹枪精准锚定枪口，真径向渐变 104° 扇面 + 枪口左右 ±72° 制退气浪 + 白色音爆压缩环 + 护木泵动上膛闪光 + 盾面 45° 斜向反光扫光 + 弹跳金铜霰弹壳拖尾 + 脚底反冲尘浪；
## 3. 第 3 发终结高潮（0.58s）：15 条重型爆裂弹丸 + 扇面外扩 + 荷鲁斯之眼几何瞳孔闪印 + 枪口粉灰硝烟飘散 + 头顶 44px 阿拜多斯光环脉冲联动。

const SHIELD_TEX_PATH: String = "res://assets/art/vfx_ult_hoshino_shield.png"
const SHOTGUN_TEX_PATH: String = "res://assets/art/vfx_ult_hoshino_shotgun.png"
const TOTAL_DUR: float = 1.24
const BLAST_TIMES: Array[float] = [0.14, 0.36, 0.58]
## 640×256 荷鲁斯之眼贴图去除透明留白后的紧密有效区域（实测 387×87，上下左右各留 8px 抗锯齿余量）
const SHOTGUN_CROP_RECT: Rect2 = Rect2(128.0, 84.0, 404.0, 102.0)

var age: float = 0.0
var center_angle: float = 0.0
var cone_radius: float = 700.0
var cone_half_arc: float = deg_to_rad(52.0)
var shield_wave_radius: float = 720.0
var follow_target: Node2D = null
var on_blast_callback: Callable = Callable()
var shield_tex: Texture2D = null
var shotgun_tex: Texture2D = null
var _blast_triggered: Array[bool] = [false, false, false]
var _released: bool = false
var shells: Array[Dictionary] = []
var pellets: Array[Array] = []
var shatter_shards: Array[Dictionary] = []
var smoke_puffs: Array[Dictionary] = []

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
	p_cone_radius: float = 700.0,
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
	_released = false
	_blast_triggered = [false, false, false]
	_ensure_textures()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	# 预生成 3 发射击的弹丸射线轨迹（前两发 11 条，第 3 发终结高潮 15 条）与 12 枚弹跳金色霰弹壳
	pellets.clear()
	shells.clear()
	smoke_puffs.clear()
	var facing_left: bool = cos(center_angle) < -0.05
	var eject_sign: float = 1.0 if facing_left else -1.0
	for b_idx: int in range(3):
		var p_count: int = 15 if b_idx == 2 else 11
		var b_list: Array = []
		for p_i: int in range(p_count):
			var frac: float = (float(p_i) / float(p_count - 1)) * 2.0 - 1.0
			var ang_off: float = frac * cone_half_arc * 0.94 + rng.randf_range(-0.035, 0.035)
			b_list.append({
				"ang_off": ang_off,
				"len_ratio": rng.randf_range(0.76, 1.04),
				"width": rng.randf_range(3.0, 5.6) * (1.14 if b_idx == 2 else 1.0),
				"pink": (p_i % 2 == 0),
			})
		pellets.append(b_list)
		for s_i: int in range(4):
			shells.append({
				"spawn_t": BLAST_TIMES[b_idx] + float(s_i) * 0.014,
				"vx": eject_sign * rng.randf_range(95.0, 210.0) + rng.randf_range(-26.0, 26.0),
				"vy": -rng.randf_range(168.0, 285.0),
				"spin": rng.randf_range(-16.0, 16.0),
				"rot0": rng.randf_range(0.0, TAU),
				"floor_y": rng.randf_range(22.0, 48.0),
			})
		# 第 2、3 发后枪口飘散的低透明粉灰硝烟软圆
		if b_idx >= 1:
			for sm_i: int in range(4):
				smoke_puffs.append({
					"spawn_t": BLAST_TIMES[b_idx] + 0.03 + float(sm_i) * 0.024,
					"vx": cos(center_angle) * rng.randf_range(30.0, 95.0) + rng.randf_range(-24.0, 24.0),
					"vy": sin(center_angle) * rng.randf_range(30.0, 95.0) - rng.randf_range(28.0, 62.0),
					"r0": rng.randf_range(10.0, 18.0),
					"r1": rng.randf_range(28.0, 46.0),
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
	_released = true
	follow_target = null
	on_blast_callback = Callable()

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
	if follow_target != null and is_instance_valid(follow_target):
		global_position = follow_target.global_position
	for b_idx: int in range(3):
		if not _blast_triggered[b_idx] and age >= BLAST_TIMES[b_idx]:
			_blast_triggered[b_idx] = true
			AudioManager.play_sfx(&"sfx_hit_super_crit" if b_idx == 2 else &"sfx_wpn_smg", 0.04, 1.8 if b_idx == 2 else 1.0, 0.02)
			VFXManager.add_camera_trauma(0.25 if b_idx == 2 else 0.16)
			if b_idx == 2:
				VFXManager.trigger_screen_shockwave(global_position, 0.038, 0.28, Color(1.95, 0.68, 1.18, 1.0))
			# 第 1 发伤害已在切入完成瞬间结算，第 2/3 发通过回调精准同步伤害与特效！
			if b_idx >= 1 and on_blast_callback.is_valid() and is_instance_valid(on_blast_callback.get_object()):
				on_blast_callback.call(b_idx)
	if age >= TOTAL_DUR:
		cancel_and_free()
		return
	queue_redraw()

func _draw_abydos_halo(center: Vector2, base_r: float, rot: float, pulse: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var r: float = base_r * pulse
	var white_h: Color = Color(2.20, 2.35, 2.48, 0.90 * alpha)
	var cyan_h: Color = Color(0.38, 1.92, 2.38, 0.82 * alpha)
	var pink_h: Color = Color(2.15, 0.68, 1.28, 0.72 * alpha)
	var gold_h: Color = Color(2.35, 1.82, 0.54, 0.68 * alpha)
	# 外圈主白双弧 + 内圈天青旋转弧 + 中心粉金内环
	draw_arc(center, r, rot + 0.20, rot + PI - 0.20, 28, white_h, 4.6, true)
	draw_arc(center, r, rot + PI + 0.20, rot + TAU - 0.20, 28, white_h, 4.6, true)
	draw_arc(center, r * 0.72, -rot * 1.3, -rot * 1.3 + TAU * 0.84, 26, cyan_h, 3.0, true)
	draw_arc(center, r * 0.44, rot * 0.9, rot * 0.9 + TAU * 0.72, 20, gold_h, 2.0, true)
	var wdir: Vector2 = Vector2.from_angle(rot * 0.22)
	var wperp: Vector2 = Vector2(-wdir.y, wdir.x)
	for side: float in [-1.0, 1.0]:
		var p0: Vector2 = center + wdir * (side * r * 0.70)
		var p1: Vector2 = center + wdir * (side * r * 1.56)
		draw_line(p0, p1, white_h, 3.8, true)
		draw_line(p0 + wperp * 7.2, p1 - wdir * (side * r * 0.16) + wperp * 7.2, cyan_h, 2.4, true)
		draw_line(p0 - wperp * 7.2, p1 - wdir * (side * r * 0.16) - wperp * 7.2, pink_h, 2.4, true)

## 真径向渐变扇面填充（消除单色平涂感，并严守低透明防光污染红线）
func _draw_sector_ribbon(a0: float, a1: float, r_in: float, r_out: float, col_in: Color, col_out: Color, steps: int = 20) -> void:
	for i: int in range(steps):
		var f0: float = float(i) / float(steps)
		var f1: float = float(i + 1) / float(steps)
		var d0: Vector2 = Vector2.from_angle(lerpf(a0, a1, f0))
		var d1: Vector2 = Vector2.from_angle(lerpf(a0, a1, f1))
		var pts: PackedVector2Array = PackedVector2Array([d0 * r_in, d0 * r_out, d1 * r_out, d1 * r_in])
		var cols: PackedColorArray = PackedColorArray([col_in, col_out, col_out, col_in])
		draw_polygon(pts, cols)

## 第 3 发终结高潮：透明荷鲁斯之眼几何瞳孔闪印（0.22s 快速消散，酷炫不遮怪）
func _draw_horus_eye_sigil(pos: Vector2, rot: float, scale_r: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	draw_set_transform(pos, rot, Vector2.ONE)
	var gold_c: Color = Color(2.35, 1.82, 0.54, 0.84 * alpha)
	var cyan_c: Color = Color(0.38, 1.92, 2.38, 0.72 * alpha)
	var pink_c: Color = Color(2.15, 0.62, 1.24, 0.68 * alpha)
	# 上下杏眼尖弧 + 内瞳环 + 垂直荷鲁斯泪线与螺旋尾翼
	var upper: PackedVector2Array = PackedVector2Array()
	var lower: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var t: float = float(i) / 12.0
		var x: float = lerpf(-scale_r, scale_r, t)
		var arch: float = sin(t * PI)
		upper.append(Vector2(x, -arch * scale_r * 0.48))
		lower.append(Vector2(x, arch * scale_r * 0.42))
	draw_polyline(upper, gold_c, 3.4, true)
	draw_polyline(lower, cyan_c, 2.8, true)
	draw_arc(Vector2.ZERO, scale_r * 0.28, 0.0, TAU, 24, pink_c, 3.2, true)
	draw_circle(Vector2.ZERO, scale_r * 0.11, Color(2.45, 2.38, 2.48, 0.82 * alpha))
	draw_line(Vector2(0.0, scale_r * 0.42), Vector2(0.0, scale_r * 0.92), gold_c, 2.8, true)
	draw_line(Vector2(scale_r * 0.24, scale_r * 0.36), Vector2(scale_r * 0.62, scale_r * 0.76), cyan_c, 2.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity
	var env_fade: float = 1.0 - clampf((age - 0.90) / 0.34, 0.0, 1.0)
	if env_fade <= 0.01:
		return
	var aim_dir: Vector2 = Vector2.from_angle(center_angle)
	var perp_dir: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var facing_left: bool = cos(center_angle) < -0.05

	# === 0. 先计算当前 3 发后坐力、枪口抬升与精确枪口世界坐标 ===
	var recoil_kick: float = 0.0
	var muzzle_pitch: float = 0.0
	var halo_pulse: float = 1.0
	var shield_sheen_t: float = -1.0
	var pump_gleam_t: float = -1.0
	for b_idx: int in range(3):
		var dt_b: float = age - BLAST_TIMES[b_idx]
		if dt_b >= 0.0 and dt_b < 0.30:
			var bt: float = clampf(dt_b / 0.30, 0.0, 1.0)
			var kick_env: float = exp(-bt * 6.5)
			var shot_scale: float = 1.26 if b_idx == 2 else 1.0
			recoil_kick += 32.0 * shot_scale * kick_env
			muzzle_pitch += (-0.14 if not facing_left else 0.14) * shot_scale * kick_env
			halo_pulse = maxf(halo_pulse, 1.0 + 0.30 * shot_scale * kick_env)
			if dt_b < 0.12:
				shield_sheen_t = dt_b / 0.12
		# 第 1、2 发后 0.10–0.19s 触发护木泵动上膛闪光
		if b_idx < 2 and dt_b >= 0.10 and dt_b < 0.19:
			pump_gleam_t = (dt_b - 0.10) / 0.09

	var gun_in: float = clampf((age - 0.06) / 0.08, 0.0, 1.0)
	var gun_scale: float = lerpf(0.58, 1.0, 1.0 - pow(1.0 - gun_in, 3.0))
	var gun_len: float = 280.0 * gun_scale
	var gun_h: float = gun_len * (SHOTGUN_CROP_RECT.size.y / SHOTGUN_CROP_RECT.size.x)
	var gun_pos: Vector2 = aim_dir * (38.0 - recoil_kick) + Vector2(0.0, -6.0)
	var gun_rot: float = center_angle + muzzle_pitch
	var gun_dir: Vector2 = Vector2.from_angle(gun_rot)
	var gun_perp: Vector2 = Vector2(-gun_dir.y, gun_dir.x)
	# 精确锁死在裁切后枪管最前端（局部 x = +0.72 * gun_len），100% 跟随枪身位移与抬升！
	var muzzle_origin: Vector2 = gun_pos + gun_dir * (gun_len * 0.72)

	# === 1. 全向蜂巢战术清弹冲击波（0.00–0.58s）===
	if age < 0.58:
		var wt: float = clampf(age / 0.58, 0.0, 1.0)
		var we: float = 1.0 - pow(1.0 - wt, 3.0)
		var wf: float = (1.0 - pow(wt, 1.7)) * op
		var wr: float = lerpf(56.0, shield_wave_radius, we)
		# 克制通透底圆（alpha <= 0.055 防糊屏）
		draw_circle(Vector2.ZERO, wr * 0.90, Color(0.36, 1.18, 1.72, 0.055 * wf))
		draw_arc(Vector2.ZERO, wr, 0.0, TAU, 64, Color(0.38, 1.92, 2.38, 0.72 * wf), lerpf(9.5, 2.0, wt), true)
		draw_arc(Vector2.ZERO, wr * 0.86, 0.0, TAU, 56, Color(2.20, 2.36, 2.48, 0.42 * wf), lerpf(4.0, 1.0, wt), true)
		# 双层反向旋转六边形蜂巢力场 + 6 顶点十字瞄准短芒
		var hrot_out: float = wt * 0.68
		var hrot_in: float = -wt * 0.92 + PI / 6.0
		var hex_out: PackedVector2Array = PackedVector2Array()
		var hex_in: PackedVector2Array = PackedVector2Array()
		for hk: int in range(7):
			var v_out: Vector2 = Vector2.from_angle(hrot_out + float(hk % 6) * (TAU / 6.0)) * (wr * 0.76)
			hex_out.append(v_out)
			hex_in.append(Vector2.from_angle(hrot_in + float(hk % 6) * (TAU / 6.0)) * (wr * 0.58))
			if hk < 6:
				var vd: Vector2 = v_out.normalized()
				var vp: Vector2 = Vector2(-vd.y, vd.x)
				draw_line(v_out - vd * 12.0, v_out + vd * 14.0, Color(2.25, 2.38, 2.48, 0.54 * wf), 2.2, true)
				draw_line(v_out - vp * 9.0, v_out + vp * 9.0, Color(0.42, 1.95, 2.42, 0.48 * wf), 2.0, true)
		draw_polyline(hex_out, Color(0.42, 1.96, 2.42, 0.46 * wf), lerpf(3.0, 1.0, wt), true)
		draw_polyline(hex_in, Color(2.15, 0.72, 1.32, 0.30 * wf), lerpf(2.2, 0.8, wt), true)
		# 14 道切向弹幕碎裂波纹弧 + 18 枚菱形晶体碎片
		for arc_i: int in range(14):
			var aa: float = float(arc_i) * (TAU / 14.0) + wt * 0.35
			draw_arc(Vector2.ZERO, wr * 0.94, aa, aa + 0.16, 6, Color(0.62, 2.20, 2.50, 0.48 * wf), 2.4, true)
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
			draw_colored_polygon(dpts, Color(0.62, 2.20, 2.52, 0.66 * wf))

	# === 2. 扇形战术 HUD 锁定预警线 + 角度刻度 + 荷鲁斯三角准星（0.00–0.84s）===
	if age < 0.84:
		var tf: float = (1.0 - clampf((age - 0.58) / 0.26, 0.0, 1.0)) * op
		var a_lo2: float = center_angle - cone_half_arc
		var a_hi2: float = center_angle + cone_half_arc
		draw_line(Vector2.ZERO, Vector2.from_angle(a_lo2) * cone_radius, Color(0.42, 1.96, 2.42, 0.36 * tf), 2.0, true)
		draw_line(Vector2.ZERO, Vector2.from_angle(a_hi2) * cone_radius, Color(0.42, 1.96, 2.42, 0.36 * tf), 2.0, true)
		draw_arc(Vector2.ZERO, cone_radius, a_lo2, a_hi2, 32, Color(2.15, 0.72, 1.32, 0.34 * tf), 2.0, true)
		# 15° / 30° 战术角度短刻度齿
		for deg_step: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
			var ta: float = center_angle + deg_to_rad(deg_step)
			var td: Vector2 = Vector2.from_angle(ta)
			var tick_len: float = 22.0 if is_equal_approx(deg_step, 0.0) else 13.0
			draw_line(td * (cone_radius - tick_len), td * cone_radius, Color(2.35, 1.82, 0.54, 0.38 * tf), 2.0, true)
		# 中轴 0.62R 处阿拜多斯三角战术锁定准星（起手快速收缩锁定）
		var lock_s: float = lerpf(1.75, 1.0, clampf(age / 0.14, 0.0, 1.0))
		var ret_c: Vector2 = aim_dir * (cone_radius * 0.62)
		var ret_r: float = 28.0 * lock_s
		var tri_pts: PackedVector2Array = PackedVector2Array()
		for ti: int in range(4):
			tri_pts.append(ret_c + Vector2.from_angle(center_angle + float(ti % 3) * (TAU / 3.0)) * ret_r)
		draw_polyline(tri_pts, Color(0.42, 2.02, 2.46, 0.36 * tf), 1.8, true)

	# === 3. 3 连重型霰弹爆裂弹幕 + 枪口制退气浪 + 音爆环 + 地面反冲尘浪 ===
	for b_idx: int in range(3):
		var dt_b: float = age - BLAST_TIMES[b_idx]
		if dt_b >= 0.0 and dt_b < 0.30:
			var bt: float = clampf(dt_b / 0.30, 0.0, 1.0)
			var shot_scale: float = 1.24 if b_idx == 2 else 1.0
			var bf: float = (1.0 - pow(bt, 1.5)) * op
			var be: float = 1.0 - pow(1.0 - minf(bt * 3.8, 1.0), 3.0)
			var a_lo: float = center_angle - cone_half_arc
			var a_hi: float = center_angle + cone_half_arc
			var r_now: float = lerpf(120.0, cone_radius * (1.10 if b_idx == 2 else 0.96), be)
			# 真径向渐变通透扇面（严守 col_in <= 0.17, col_out <= 0.04 防光污染）
			_draw_sector_ribbon(
				a_lo, a_hi, 86.0, r_now,
				Color(2.05, 0.62, 1.18, 0.17 * bf),
				Color(0.38, 1.88, 2.38, 0.04 * bf),
				20
			)
			# 前沿 26px 高亮冲击波窄带 + 双弧线
			_draw_sector_ribbon(
				a_lo, a_hi, maxf(r_now - 26.0, 86.0), r_now,
				Color(0.45, 1.98, 2.42, 0.06 * bf),
				Color(2.30, 0.88, 1.52, 0.24 * bf),
				20
			)
			draw_arc(Vector2.ZERO, r_now, a_lo, a_hi, 32, Color(2.25, 0.82, 1.44, 0.82 * bf), lerpf(7.0, 1.6, bt), true)
			draw_arc(Vector2.ZERO, r_now * 0.78, a_lo, a_hi, 28, Color(0.45, 2.04, 2.44, 0.62 * bf), lerpf(3.8, 1.0, bt), true)
			# 11/15 条重型爆裂霰弹丸（带深色外描边防亮底发白）
			var b_pellets: Array = pellets[b_idx]
			for p_var: Variant in b_pellets:
				var pd: Dictionary = p_var as Dictionary
				var p_ang: float = center_angle + float(pd["ang_off"])
				var p_dir: Vector2 = Vector2.from_angle(p_ang)
				var p_len: float = r_now * float(pd["len_ratio"])
				var stagger_frac: float = fmod(absf(float(pd["ang_off"])) * 3.7, 0.26)
				var bolt_tail: float = lerpf(16.0, p_len * (0.56 + stagger_frac), clampf(bt * 1.35, 0.0, 1.0))
				var p_start: Vector2 = muzzle_origin + p_dir * bolt_tail
				var p_end: Vector2 = muzzle_origin + p_dir * maxf(p_len - 120.0, bolt_tail + 54.0)
				var pw: float = float(pd["width"]) * (1.0 - bt * 0.48)
				var is_pink: bool = bool(pd["pink"])
				var col_outer: Color = Color(2.18, 0.56, 1.22, 0.86 * bf) if is_pink else Color(2.35, 1.82, 0.50, 0.84 * bf)
				draw_line(p_start, p_end, Color(0.10, 0.05, 0.14, 0.48 * bf), pw + 3.2, true)
				draw_line(p_start, p_end, col_outer, pw, true)
				draw_line(p_start.lerp(p_end, 0.48), p_end, Color(2.45, 2.40, 2.48, 0.90 * bf), pw * 0.46, true)
				draw_circle(p_end, pw * 1.20, Color(2.42, 2.18, 1.24, 0.82 * bf))
			# 枪口星芒火光 + 左右 ±72° 制退气浪 + 白色音爆压缩环
			if bt < 0.42:
				var mf: float = (1.0 - bt / 0.42) * op
				var m_r: float = lerpf(64.0, 16.0, bt / 0.42) * shot_scale
				draw_circle(muzzle_origin, m_r * 0.44, Color(2.38, 1.82, 0.76, 0.62 * mf))
				draw_circle(muzzle_origin, m_r * 0.22, Color(2.48, 2.44, 2.38, 0.86 * mf))
				for s_ray: int in range(6):
					var ra: float = gun_rot + (float(s_ray) - 2.5) * 0.40
					draw_line(muzzle_origin, muzzle_origin + Vector2.from_angle(ra) * m_r, Color(2.38, 1.38, 0.72, 0.82 * mf), 3.2 * mf, true)
				# 左右 ±72° 制退器侧喷火焰（三角泪滴）
				for side_v: float in [-1.0, 1.0]:
					var v_dir: Vector2 = Vector2.from_angle(gun_rot + side_v * deg_to_rad(72.0))
					var v_perp: Vector2 = Vector2(-v_dir.y, v_dir.x)
					var v_len: float = m_r * 0.82
					var v_pts: PackedVector2Array = PackedVector2Array([
						muzzle_origin - gun_dir * 6.0,
						muzzle_origin - gun_dir * 6.0 + v_dir * (v_len * 0.45) + v_perp * (m_r * 0.14),
						muzzle_origin - gun_dir * 6.0 + v_dir * v_len,
						muzzle_origin - gun_dir * 6.0 + v_dir * (v_len * 0.45) - v_perp * (m_r * 0.14),
					])
					draw_colored_polygon(v_pts, Color(2.36, 1.62, 0.68, 0.74 * mf))
			# 0.00–0.09s 压缩空气白色音爆环
			if dt_b < 0.09:
				var sonic_t: float = dt_b / 0.09
				var sonic_f: float = (1.0 - sonic_t) * op
				var sonic_r: float = lerpf(12.0, 56.0 * shot_scale, sonic_t)
				draw_set_transform(muzzle_origin + gun_dir * lerpf(6.0, 34.0, sonic_t), gun_rot, Vector2(0.38, 1.0))
				draw_arc(Vector2.ZERO, sonic_r, 0.0, TAU, 24, Color(2.35, 2.42, 2.50, 0.78 * sonic_f), lerpf(4.2, 1.0, sonic_t), true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 脚下反方向（-aim_dir）低矮反冲尘浪弧
			if dt_b < 0.22:
				var dust_t: float = dt_b / 0.22
				var dust_f: float = (1.0 - dust_t) * op
				for dk: int in range(3):
					var dr: float = lerpf(26.0, 118.0 + float(dk) * 28.0, dust_t)
					draw_arc(Vector2(0.0, 26.0), dr, center_angle + PI - 0.62, center_angle + PI + 0.62, 16, Color(0.82, 0.92, 1.0, (0.34 - float(dk) * 0.07) * dust_f), 2.4, true)
			# 第 3 发终结高潮：荷鲁斯之眼几何瞳孔闪印（0.22s 快速消散）
			if b_idx == 2 and dt_b < 0.22:
				var eye_t: float = dt_b / 0.22
				var eye_a: float = (1.0 - pow(eye_t, 1.4)) * 0.85 * op
				var eye_r: float = lerpf(58.0, 96.0, 1.0 - pow(1.0 - eye_t, 2.5))
				_draw_horus_eye_sigil(aim_dir * (cone_radius * 0.44), center_angle, eye_r, eye_a)

	# === 4. 枪口飘散的低透明粉灰硝烟软圆 ===
	for sm_var: Variant in smoke_puffs:
		var sm: Dictionary = sm_var as Dictionary
		var st: float = age - float(sm["spawn_t"])
		if st < 0.0 or st > 0.46:
			continue
		var su: float = st / 0.46
		var sp: Vector2 = muzzle_origin + Vector2(float(sm["vx"]) * st, float(sm["vy"]) * st)
		var sr: float = lerpf(float(sm["r0"]), float(sm["r1"]), su)
		draw_circle(sp, sr, Color(0.88, 0.78, 0.86, 0.16 * (1.0 - su) * op))

	# === 5. 巨型半透明天青 + 白字「ABYDOS」战术防爆盾（带接地阴影、六边形护框与 45° 反光扫光）===
	_ensure_textures()
	var shield_scale: float = 1.0
	if age < 0.10:
		var sp0: float = clampf(age / 0.10, 0.0, 1.0)
		shield_scale = lerpf(0.42, 1.20, 1.0 - pow(1.0 - sp0, 3.0))
	elif age < 0.18:
		var sp1: float = clampf((age - 0.10) / 0.08, 0.0, 1.0)
		shield_scale = lerpf(1.20, 1.0, sp1)
	var side_shift_t: float = clampf((age - 0.10) / 0.12, 0.0, 1.0)
	var guard_side: float = 1.0 if not facing_left else -1.0
	var shield_pos: Vector2 = aim_dir * lerpf(68.0, 58.0, side_shift_t) + perp_dir * (guard_side * lerpf(0.0, 62.0, side_shift_t))
	var shield_h: float = 214.0 * shield_scale
	var shield_w: float = shield_h * 0.75
	if shield_tex != null:
		# 接地扁椭圆阴影 + 地面天青反光弧
		draw_set_transform(shield_pos + Vector2(0.0, shield_h * 0.48), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, shield_w * 0.52, Color(0.04, 0.06, 0.10, 0.46 * env_fade))
		draw_arc(Vector2.ZERO, shield_w * 0.62, 0.0, TAU, 24, Color(0.38, 1.92, 2.38, 0.38 * env_fade * op), 2.8, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 外圈低透明战术六边形护盾框
		var sh_hex: PackedVector2Array = PackedVector2Array()
		for shi: int in range(7):
			var ha: float = float(shi % 6) * (TAU / 6.0) + PI / 6.0
			sh_hex.append(shield_pos + Vector2(cos(ha) * shield_w * 0.62, sin(ha) * shield_h * 0.56))
		draw_polyline(sh_hex, Color(0.38, 1.92, 2.38, 0.28 * env_fade * op), 2.2, true)
		# 克制的天青能量背衬（alpha <= 0.26 保证 ABYDOS 白字锐利不糊）
		draw_set_transform(shield_pos, center_angle * 0.16, Vector2(1.05, 1.04))
		draw_texture_rect(shield_tex, Rect2(-shield_w * 0.5, -shield_h * 0.5, shield_w, shield_h), false, Color(0.38, 1.92, 2.38, 0.26 * env_fade * op))
		# 防爆盾清晰主立绘
		draw_set_transform(shield_pos, center_angle * 0.16, Vector2.ONE)
		draw_texture_rect(shield_tex, Rect2(-shield_w * 0.5, -shield_h * 0.5, shield_w, shield_h), false, Color(1.06, 1.08, 1.10, 0.94 * env_fade))
		# 开火瞬间盾面 45° 斜向青白扫光带
		if shield_sheen_t >= 0.0 and shield_sheen_t <= 1.0:
			var sheen_y: float = lerpf(-shield_h * 0.42, shield_h * 0.42, shield_sheen_t)
			var sheen_a: float = sin(shield_sheen_t * PI) * 0.46 * env_fade * op
			var sp_pts: PackedVector2Array = PackedVector2Array([
				Vector2(-shield_w * 0.36, sheen_y - 12.0),
				Vector2(shield_w * 0.36, sheen_y - 28.0),
				Vector2(shield_w * 0.36, sheen_y - 8.0),
				Vector2(-shield_w * 0.36, sheen_y + 8.0),
			])
			draw_colored_polygon(sp_pts, Color(0.75, 2.28, 2.50, sheen_a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 6. 巨型粉色「荷鲁斯之眼」泵动式霰弹枪（紧密裁切无缩水 + 护木泵动上膛闪光）===
	if age >= 0.06 and shotgun_tex != null:
		var gun_sy: float = -1.0 if facing_left else 1.0
		var tex_sz: Vector2 = shotgun_tex.get_size()
		var use_crop: bool = (tex_sz.x >= 600.0 and tex_sz.y >= 240.0)
		var dst_rect: Rect2 = Rect2(-gun_len * 0.28, -gun_h * 0.5, gun_len, gun_h)
		# 克制的樱粉轮廓背衬（alpha <= 0.26 保证荷鲁斯之眼浮雕锐度）
		draw_set_transform(gun_pos, gun_rot, Vector2(1.04, gun_sy * 1.06))
		if use_crop:
			draw_texture_rect_region(shotgun_tex, dst_rect, SHOTGUN_CROP_RECT, Color(2.15, 0.68, 1.32, 0.26 * gun_in * env_fade * op))
		else:
			draw_texture_rect(shotgun_tex, dst_rect, false, Color(2.15, 0.68, 1.32, 0.26 * gun_in * env_fade * op))
		# 荷鲁斯之眼霰弹枪清晰主体
		draw_set_transform(gun_pos, gun_rot, Vector2(1.0, gun_sy))
		if use_crop:
			draw_texture_rect_region(shotgun_tex, dst_rect, SHOTGUN_CROP_RECT, Color(1.08, 1.06, 1.08, gun_in * env_fade))
		else:
			draw_texture_rect(shotgun_tex, dst_rect, false, Color(1.08, 1.06, 1.08, gun_in * env_fade))
		# 泵动上膛护木白金闪光条（模拟开火后利落拉栓）
		if pump_gleam_t >= 0.0 and pump_gleam_t <= 1.0:
			var gx: float = lerpf(gun_len * 0.42, gun_len * 0.14, sin(pump_gleam_t * PI))
			var ga: float = sin(pump_gleam_t * PI) * 0.85 * op
			draw_line(Vector2(gx - 22.0, 2.0), Vector2(gx + 22.0, 2.0), Color(2.45, 2.24, 1.48, ga), 5.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 7. 跳动的金色霰弹壳抛壳（含铜光运动拖尾 + 落地星火闪烁）===
	for sh_var: Variant in shells:
		var sd: Dictionary = sh_var as Dictionary
		var st: float = age - float(sd["spawn_t"])
		if st < 0.0 or st > 0.64:
			continue
		var sf: float = 1.0 - clampf((st - 0.38) / 0.26, 0.0, 1.0)
		var vx: float = float(sd["vx"])
		var vy: float = float(sd["vy"])
		var fy: float = float(sd["floor_y"])
		var sx: float = vx * st
		var sy_raw: float = -12.0 + vy * st + 460.0 * st * st
		var sy: float = sy_raw
		var bounced_just_now: bool = false
		if sy_raw > fy:
			var over: float = sy_raw - fy
			sy = fy - absf(sin(over * 0.08)) * minf(over * 0.42, 22.0)
			if over < 18.0:
				bounced_just_now = true
		# 极细金橙拖尾线
		var prev_t: float = maxf(st - 0.025, 0.0)
		var prev_x: float = vx * prev_t
		var prev_y: float = minf(-12.0 + vy * prev_t + 460.0 * prev_t * prev_t, fy)
		draw_line(Vector2(prev_x, prev_y), Vector2(sx, sy), Color(2.35, 1.82, 0.54, 0.46 * sf * op), 2.0, true)
		if bounced_just_now:
			draw_circle(Vector2(sx, fy), 6.0, Color(2.45, 2.15, 0.85, 0.78 * sf * op))
		var s_rot: float = float(sd["rot0"]) + float(sd["spin"]) * st
		draw_set_transform(Vector2(sx, sy), s_rot, Vector2.ONE)
		draw_rect(Rect2(-7.0, -3.4, 14.0, 6.8), Color(0.10, 0.06, 0.08, 0.72 * sf), true)
		draw_rect(Rect2(-5.8, -2.4, 7.6, 4.8), Color(2.18, 0.56, 0.98, 0.96 * sf), true)
		draw_rect(Rect2(1.8, -2.4, 4.2, 4.8), Color(2.40, 1.98, 0.48, 0.98 * sf), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 8. 头顶 44px 阿拜多斯标志性几何光环（开火时上浮 + 外扩联动）===
	var halo_lift: float = (halo_pulse - 1.0) * 20.0
	_draw_abydos_halo(Vector2(0.0, -88.0 - halo_lift), 44.0, age * 1.45, halo_pulse, env_fade * op)

static func spawn(origin: Vector2, p_center_angle: float, p_cone_radius: float = 700.0, p_cone_half_arc: float = 0.91, p_follow_target: Node2D = null, p_on_blast: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(origin, p_cone_radius, p_center_angle, p_cone_half_arc, p_follow_target, p_on_blast, int(Time.get_ticks_usec() % 100000))
	VFXManager.register_external_vfx(node)
	return node

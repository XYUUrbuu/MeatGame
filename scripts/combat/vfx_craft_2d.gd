extends RefCounted
## 工作室级 2D 程序化特效绘制与柔光贴图工具库（Godot 4.7.2 Forward+ / OpenGL3 双兼容，strict typing）。
## 原则：
## - 全部程序化贴图采用纯白 RGB + 柔和 Alpha（straight alpha），确保 MIX 与 BLEND_MODE_ADD 均无暗边或平方衰减；
## - 所有弧光、火焰、裂纹、弹道均使用变宽收尖多边形（0 -> peak -> 0）与顶点色渐变，杜绝程序员等宽线框感。

static var _soft_glow: ImageTexture = null
static var _smoke_puff: ImageTexture = null
static var _flare_streak: ImageTexture = null
static var _scorch_ring: ImageTexture = null


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## 平滑高斯径向柔光贴图（128x128，纯白 RGB + 平滑 Alpha 衰减）。
static func get_soft_glow() -> ImageTexture:
	if _soft_glow != null:
		return _soft_glow
	const SIZE: int = 128
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(SIZE * SIZE * 4)
	var half: float = float(SIZE - 1) * 0.5
	var idx: int = 0
	for y: int in range(SIZE):
		var dy: float = (float(y) - half) / half
		for x: int in range(SIZE):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var gauss: float = exp(-4.6 * r * r)
			var edge: float = 1.0 - _smoothstep(0.66, 1.0, r)
			var a: float = clampf(gauss * edge, 0.0, 1.0)
			buf[idx] = 255
			buf[idx + 1] = 255
			buf[idx + 2] = 255
			buf[idx + 3] = int(roundf(a * 255.0))
			idx += 4
	var img: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, buf)
	_soft_glow = ImageTexture.create_from_image(img)
	return _soft_glow


## 有机多瓣体积烟云贴图（128x128，5 团交错高斯烟团 + 轻微顶光体积明暗）。
static func get_smoke_puff() -> ImageTexture:
	if _smoke_puff != null:
		return _smoke_puff
	const SIZE: int = 128
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(SIZE * SIZE * 4)
	var half: float = float(SIZE - 1) * 0.5
	var lobes: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, 0.52),
		Vector3(-0.30, -0.14, 0.37),
		Vector3(0.28, -0.18, 0.35),
		Vector3(-0.22, 0.24, 0.34),
		Vector3(0.25, 0.20, 0.36),
	])
	var idx: int = 0
	for y: int in range(SIZE):
		var ny: float = (float(y) - half) / half
		for x: int in range(SIZE):
			var nx: float = (float(x) - half) / half
			var density: float = 0.0
			for i: int in range(lobes.size()):
				var lobe: Vector3 = lobes[i]
				var dx: float = nx - lobe.x
				var dy: float = ny - lobe.y
				var d2: float = (dx * dx + dy * dy) / maxf(lobe.z * lobe.z, 0.0001)
				density = maxf(density, exp(-2.7 * d2))
			var radial: float = sqrt(nx * nx + ny * ny)
			var mask: float = 1.0 - _smoothstep(0.64, 0.98, radial)
			var a: float = clampf(density * mask, 0.0, 1.0)
			var shade: int = int(roundf(clampf(0.74 + 0.26 * (-ny * 0.72 - nx * 0.28), 0.60, 1.0) * 255.0))
			buf[idx] = shade
			buf[idx + 1] = shade
			buf[idx + 2] = shade
			buf[idx + 3] = int(roundf(a * 255.0))
			idx += 4
	var img: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, buf)
	_smoke_puff = ImageTexture.create_from_image(img)
	return _smoke_puff


## 定向拉长辉光条纹贴图（128x32，适合枪口爆发高光与横扫光晕）。
static func get_flare_streak() -> ImageTexture:
	if _flare_streak != null:
		return _flare_streak
	const W: int = 128
	const H: int = 32
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(W * H * 4)
	var hx: float = float(W - 1) * 0.5
	var hy: float = float(H - 1) * 0.5
	var idx: int = 0
	for y: int in range(H):
		var dy: float = (float(y) - hy) / hy
		for x: int in range(W):
			var dx: float = (float(x) - hx) / hx
			var core: float = exp(-12.0 * dy * dy) * exp(-3.2 * dx * dx)
			var halo: float = exp(-3.6 * dy * dy) * exp(-6.0 * dx * dx) * 0.55
			var edge: float = (1.0 - _smoothstep(0.78, 1.0, absf(dx))) * (1.0 - _smoothstep(0.75, 1.0, absf(dy)))
			var a: float = clampf((core + halo) * edge, 0.0, 1.0)
			buf[idx] = 255
			buf[idx + 1] = 255
			buf[idx + 2] = 255
			buf[idx + 3] = int(roundf(a * 255.0))
			idx += 4
	var img: Image = Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, buf)
	_flare_streak = ImageTexture.create_from_image(img)
	return _flare_streak


## 有机焦土陨坑贴图（128x128，不规则边缘 + 外缘柔和羽化）。
static func get_scorch_ring() -> ImageTexture:
	if _scorch_ring != null:
		return _scorch_ring
	const SIZE: int = 128
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(SIZE * SIZE * 4)
	var half: float = float(SIZE - 1) * 0.5
	var idx: int = 0
	for y: int in range(SIZE):
		var dy: float = (float(y) - half) / half
		for x: int in range(SIZE):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var wobble: float = 0.08 * sin(ang * 5.0) + 0.05 * cos(ang * 9.0 + 1.1) + 0.03 * sin(ang * 13.0 - 0.6)
			var rw: float = r + wobble
			var fill: float = 1.0 - _smoothstep(0.24, 0.94, rw)
			var rim: float = exp(-36.0 * pow(rw - 0.64, 2.0)) * 0.52
			var a: float = clampf(maxf(fill * 0.78, rim), 0.0, 1.0)
			buf[idx] = 255
			buf[idx + 1] = 255
			buf[idx + 2] = 255
			buf[idx + 3] = int(roundf(a * 255.0))
			idx += 4
	var img: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, buf)
	_scorch_ring = ImageTexture.create_from_image(img)
	return _scorch_ring


## 居中旋转缩放绘制柔光/烟云/焦土贴图（自动还原 transform）。
static func draw_soft_tex(
	ci: CanvasItem,
	tex: Texture2D,
	center: Vector2,
	size: Vector2,
	rot: float,
	col: Color
) -> void:
	if tex == null or col.a <= 0.004 or size.x <= 0.5 or size.y <= 0.5:
		return
	ci.draw_set_transform(center, rot, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-size * 0.5, size), false, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 变宽收尖弧形月牙/水墨斩击带（两端收尖为 0，支持透视压扁 scale_y 与前凸弧度 bow_ratio）。
static func draw_tapered_arc(
	ci: CanvasItem,
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	peak_width: float,
	col_tail: Color,
	col_head: Color,
	segments: int = 24,
	taper_power: float = 0.78,
	inner_bias: float = 0.42,
	scale_y: float = 1.0,
	bow_ratio: float = 0.0
) -> void:
	if segments < 3 or peak_width <= 0.2 or absf(end_angle - start_angle) < 0.002:
		return
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	var outer_cols: PackedColorArray = PackedColorArray()
	var inner_cols: PackedColorArray = PackedColorArray()
	outer_pts.resize(segments + 1)
	inner_pts.resize(segments + 1)
	outer_cols.resize(segments + 1)
	inner_cols.resize(segments + 1)

	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(start_angle, end_angle, t)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var prof: float = pow(maxf(sin(PI * t), 0.0), taper_power)
		var u_mid: float = (t - 0.5) * 2.0
		var r_bow: float = radius * (1.0 - bow_ratio * u_mid * u_mid)
		var w: float = peak_width * prof
		var r_out: float = r_bow + w * (1.0 - inner_bias)
		var r_in: float = maxf(2.0, r_bow - w * inner_bias)
		var p_out: Vector2 = dir * r_out
		var p_in: Vector2 = dir * r_in
		p_out.y *= scale_y
		p_in.y *= scale_y
		outer_pts[i] = center + p_out
		inner_pts[i] = center + p_in

		var c: Color = col_tail.lerp(col_head, t)
		c.a *= prof
		outer_cols[i] = c
		var c_in: Color = c
		c_in.a *= 0.22
		inner_cols[i] = c_in

	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var total: int = (segments + 1) * 2
	pts.resize(total)
	cols.resize(total)
	for i: int in range(segments + 1):
		pts[i] = outer_pts[i]
		cols[i] = outer_cols[i]
		var rev: int = segments - i
		pts[segments + 1 + i] = inner_pts[rev]
		cols[segments + 1 + i] = inner_cols[rev]

	ci.draw_polygon(pts, cols)


## 沿任意曲线脊柱绘制变宽收尖笔触/熔岩裂纹/火焰丝带（taper_mode: 0=两头尖, 1=起点粗到终点尖）。
static func draw_tapered_ribbon(
	ci: CanvasItem,
	spine: PackedVector2Array,
	peak_width: float,
	col_start: Color,
	col_end: Color,
	taper_mode: int = 0,
	taper_power: float = 0.80
) -> void:
	var n: int = spine.size()
	if n < 2 or peak_width <= 0.2:
		return
	var left_pts: PackedVector2Array = PackedVector2Array()
	var right_pts: PackedVector2Array = PackedVector2Array()
	var left_cols: PackedColorArray = PackedColorArray()
	var right_cols: PackedColorArray = PackedColorArray()
	left_pts.resize(n)
	right_pts.resize(n)
	left_cols.resize(n)
	right_cols.resize(n)

	for i: int in range(n):
		var t: float = float(i) / float(n - 1)
		var tangent: Vector2
		if i == 0:
			tangent = spine[1] - spine[0]
		elif i == n - 1:
			tangent = spine[n - 1] - spine[n - 2]
		else:
			tangent = spine[i + 1] - spine[i - 1]
		if tangent.length_squared() < 0.0001:
			tangent = Vector2.RIGHT
		else:
			tangent = tangent.normalized()
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		var prof: float = 1.0
		if taper_mode == 0:
			prof = pow(maxf(sin(PI * t), 0.0), taper_power)
		else:
			prof = pow(maxf(1.0 - t, 0.0), taper_power)
		var half_w: float = maxf(peak_width * 0.5 * prof, 0.15)
		left_pts[i] = spine[i] + normal * half_w
		right_pts[i] = spine[i] - normal * half_w

		var c: Color = col_start.lerp(col_end, t)
		if taper_mode == 0:
			c.a *= pow(maxf(sin(PI * t), 0.0), 0.65)
		else:
			c.a *= clampf(1.0 - t * 0.88, 0.0, 1.0)
		left_cols[i] = c
		right_cols[i] = c

	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	pts.resize(n * 2)
	cols.resize(n * 2)
	for i: int in range(n):
		pts[i] = left_pts[i]
		cols[i] = left_cols[i]
		var rev: int = n - 1 - i
		pts[n + i] = right_pts[rev]
		cols[n + i] = right_cols[rev]

	ci.draw_polygon(pts, cols)


## 菱形/针尖高速曳光拖尾（拒绝火柴棒+圆点，头部锐利、尾部渐隐收尖）。
static func draw_velocity_streak(
	ci: CanvasItem,
	pos: Vector2,
	dir: Vector2,
	length: float,
	max_width: float,
	col_head: Color,
	col_mid: Color,
	col_tail: Color,
	head_ratio: float = 0.18
) -> void:
	if length <= 0.8 or max_width <= 0.25:
		return
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var n: Vector2 = Vector2(-d.y, d.x)
	var half_w: float = max_width * 0.5
	var head: Vector2 = pos + d * (length * head_ratio)
	var mid_l: Vector2 = pos + n * half_w
	var tail: Vector2 = pos - d * (length * (1.0 - head_ratio))
	var mid_r: Vector2 = pos - n * half_w

	var pts: PackedVector2Array = PackedVector2Array([head, mid_l, tail, mid_r])
	var cols: PackedColorArray = PackedColorArray([col_head, col_mid, col_tail, col_mid])
	ci.draw_polygon(pts, cols)


## 有机 S 形液态动漫火舌（14 顶点圆润底部 + S 形甩尾收尖，彻底告别菱形几何感）。
static func draw_flame_tongue(
	ci: CanvasItem,
	base_pos: Vector2,
	dir: Vector2,
	length: float,
	width: float,
	col_base: Color,
	col_mid: Color,
	col_tip: Color,
	curl: float = 0.0
) -> void:
	if length <= 1.2 or width <= 0.5:
		return
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.UP
	var n: Vector2 = Vector2(-d.y, d.x)
	const STEPS: int = 6
	var left_pts: PackedVector2Array = PackedVector2Array()
	var right_pts: PackedVector2Array = PackedVector2Array()
	var left_cols: PackedColorArray = PackedColorArray()
	var right_cols: PackedColorArray = PackedColorArray()
	left_pts.resize(STEPS)
	right_pts.resize(STEPS)
	left_cols.resize(STEPS)
	right_cols.resize(STEPS)
	for i: int in range(STEPS):
		var u: float = float(i) / float(STEPS) # 0.0 .. 0.833
		# 底部圆润鼓起，中后段优雅收窄至尖端
		var half_w: float = width * 0.5 * pow(sin(clampf(u * 0.88 + 0.12, 0.0, 1.0) * PI), 0.72) * (1.0 - u * 0.42)
		var sway: float = sin(u * PI * 1.35) * curl * length * 0.18 + u * u * curl * length * 0.16
		var spine_p: Vector2 = base_pos + d * (length * u) + n * sway
		left_pts[i] = spine_p + n * half_w
		right_pts[i] = spine_p - n * half_w
		var c: Color = col_base.lerp(col_mid, clampf(u * 1.45, 0.0, 1.0)) if u < 0.65 else col_mid.lerp(col_tip, clampf((u - 0.65) / 0.35, 0.0, 1.0))
		left_cols[i] = c
		right_cols[i] = c
	var tip_p: Vector2 = base_pos + d * length + n * (curl * length * 0.30)
	var bot_p: Vector2 = base_pos - d * (length * 0.06)
	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	pts.append(bot_p)
	cols.append(col_base)
	for i: int in range(STEPS):
		pts.append(left_pts[i])
		cols.append(left_cols[i])
	pts.append(tip_p)
	cols.append(col_tip)
	for i: int in range(STEPS - 1, -1, -1):
		pts.append(right_pts[i])
		cols.append(right_cols[i])
	ci.draw_polygon(pts, cols)


## 锐利动漫四角星芒闪光。
static func draw_star_flare(
	ci: CanvasItem,
	center: Vector2,
	radius_major: float,
	radius_minor: float,
	rotation: float,
	col_core: Color,
	col_tip: Color
) -> void:
	if radius_major <= 0.5 or col_core.a <= 0.005:
		return
	var cos_r: float = cos(rotation)
	var sin_r: float = sin(rotation)
	var ax: Vector2 = Vector2(cos_r, sin_r)
	var ay: Vector2 = Vector2(-sin_r, cos_r)
	var pts: PackedVector2Array = PackedVector2Array([
		center + ax * radius_major,
		center + (ax + ay).normalized() * radius_minor,
		center + ay * radius_major,
		center + (-ax + ay).normalized() * radius_minor,
		center - ax * radius_major,
		center + (-ax - ay).normalized() * radius_minor,
		center - ay * radius_major,
		center + (ax - ay).normalized() * radius_minor,
	])
	var cols: PackedColorArray = PackedColorArray([
		col_tip, col_core, col_tip, col_core,
		col_tip, col_core, col_tip, col_core,
	])
	ci.draw_polygon(pts, cols)

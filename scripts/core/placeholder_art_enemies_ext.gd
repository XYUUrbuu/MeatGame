class_name PlaceholderArtEnemiesExt
extends RefCounted
## 第六步新增敌人（弹幕喷子炮台、404 自爆弹窗、精英怪 KPI 监工）的赛璐璐程序占位贴图扩展。

static var _turret_enemy_tex: ImageTexture = null
static var _popup_bomber_tex: ImageTexture = null
static var _elite_kpi_tex: ImageTexture = null

## 获取弹幕喷子炮台占位贴图（机械三脚炮塔 + 荧光红炮口 + 高对比度核心）。
static func get_turret_enemy_texture() -> ImageTexture:
	if _turret_enemy_tex != null:
		return _turret_enemy_tex
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_draw_segment(img, Vector2(32.0, 38.0), Vector2(14.0, 56.0), 3.0, Color(0.20, 0.24, 0.32, 1.0))
	_draw_segment(img, Vector2(32.0, 38.0), Vector2(50.0, 56.0), 3.0, Color(0.20, 0.24, 0.32, 1.0))
	_draw_segment(img, Vector2(32.0, 38.0), Vector2(32.0, 58.0), 3.0, Color(0.15, 0.18, 0.26, 1.0))
	_fill_ellipse(img, 32.0, 30.0, 18.0, 16.0, Color(0.26, 0.20, 0.38, 1.0))
	_fill_ellipse(img, 32.0, 26.0, 14.0, 10.0, Color(0.38, 0.28, 0.54, 1.0))
	_fill_rect(img, 40, 25, 18, 10, Color(0.18, 0.20, 0.28, 1.0))
	_fill_rect(img, 53, 26, 6, 8, Color(1.0, 0.22, 0.36, 1.0))
	_fill_ellipse(img, 34.0, 30.0, 6.0, 6.0, Color(1.0, 0.28, 0.42, 1.0))
	_fill_ellipse(img, 34.0, 30.0, 2.5, 2.5, Color(1.0, 0.94, 0.96, 1.0))
	_turret_enemy_tex = ImageTexture.create_from_image(img)
	return _turret_enemy_tex

## 获取 404 自爆弹窗占位贴图（经典报错弹窗框 + 霓虹红感叹号核心）。
static func get_popup_bomber_texture() -> ImageTexture:
	if _popup_bomber_tex != null:
		return _popup_bomber_tex
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_rect(img, 10, 14, 44, 36, Color(0.16, 0.14, 0.24, 1.0))
	_fill_rect(img, 10, 14, 44, 10, Color(0.95, 0.20, 0.32, 1.0))
	_fill_rect(img, 45, 16, 6, 6, Color(1.0, 0.88, 0.90, 1.0))
	_fill_rect(img, 13, 26, 38, 21, Color(0.90, 0.92, 0.98, 1.0))
	_fill_rect(img, 30, 28, 4, 10, Color(0.96, 0.16, 0.28, 1.0))
	_fill_rect(img, 30, 41, 4, 4, Color(0.96, 0.16, 0.28, 1.0))
	_popup_bomber_tex = ImageTexture.create_from_image(img)
	return _popup_bomber_tex

## 获取精英怪 KPI 监工占位贴图（加大体型暗紫西装机甲 + 红金警示肩甲 + 发光红镜片）。
static func get_elite_kpi_texture() -> ImageTexture:
	if _elite_kpi_tex != null:
		return _elite_kpi_tex
	var img: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_ellipse(img, 48.0, 56.0, 30.0, 26.0, Color(0.20, 0.14, 0.30, 1.0))
	_fill_rect(img, 20, 36, 16, 18, Color(0.88, 0.18, 0.34, 1.0))
	_fill_rect(img, 60, 36, 16, 18, Color(0.88, 0.18, 0.34, 1.0))
	_fill_rect(img, 44, 46, 8, 26, Color(1.0, 0.26, 0.38, 1.0))
	_fill_ellipse(img, 48.0, 28.0, 18.0, 16.0, Color(0.28, 0.22, 0.40, 1.0))
	_fill_rect(img, 34, 24, 28, 8, Color(1.0, 0.18, 0.42, 1.0))
	_fill_rect(img, 38, 26, 20, 4, Color(1.0, 0.88, 0.92, 1.0))
	_elite_kpi_tex = ImageTexture.create_from_image(img)
	return _elite_kpi_tex

static func _fill_rect(img: Image, x: int, y: int, rw: int, rh: int, color: Color) -> void:
	var x0: int = clampi(x, 0, img.get_width() - 1)
	var y0: int = clampi(y, 0, img.get_height() - 1)
	var x1: int = clampi(x + rw, 0, img.get_width())
	var y1: int = clampi(y + rh, 0, img.get_height())
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			img.set_pixel(px, py, color)

static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var x0: int = clampi(int(floorf(cx - rx)), 0, img.get_width() - 1)
	var y0: int = clampi(int(floorf(cy - ry)), 0, img.get_height() - 1)
	var x1: int = clampi(int(ceilf(cx + rx)), 0, img.get_width())
	var y1: int = clampi(int(ceilf(cy + ry)), 0, img.get_height())
	var inv_rx: float = 1.0 / maxf(rx, 0.001)
	var inv_ry: float = 1.0 / maxf(ry, 0.001)
	for py: int in range(y0, y1):
		var dy: float = (float(py) + 0.5 - cy) * inv_ry
		for px: int in range(x0, x1):
			var dx: float = (float(px) + 0.5 - cx) * inv_rx
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(px, py, color)

static func _draw_segment(img: Image, a: Vector2, b: Vector2, thickness: float, color: Color) -> void:
	var steps: int = maxi(int(ceilf(a.distance_to(b) * 2.0)), 1)
	var half_t: float = maxf(thickness * 0.5, 0.5)
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var pt: Vector2 = a.lerp(b, t)
		_fill_ellipse(img, pt.x, pt.y, half_t, half_t, color)

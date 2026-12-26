class_name UltimateCutinOverlay
extends CanvasLayer
## 觉醒奥义日漫斜切 Cut-in 全屏演出层（四角色专属 _ult.png 高清立绘 + 主题色霓虹斜切横幅 + 速度线爆发）。

const ART_PATH_ULT_CUTIN: String = "res://assets/art/art_ult_cutin.png"
const DEFAULT_DURATION_SEC: float = 0.95

signal cutin_finished()

@onready var root_control: Control = $Root
@onready var banner_canvas: Control = $Root/BannerCanvas
@onready var portrait_rect: TextureRect = $Root/PortraitRect
@onready var name_label: Label = $Root/NameLabel
@onready var quote_label: Label = $Root/QuoteLabel

var _active: bool = false
var _elapsed: float = 0.0
var _duration: float = DEFAULT_DURATION_SEC
var _accent_color: Color = Color(0.24, 0.96, 1.0, 1.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	root_control.visible = false
	banner_canvas.draw.connect(_on_banner_draw)
	portrait_rect.texture = PlaceholderArt.get_character_ult_texture(int(RunConfig.selected_character))
	if name_label != null:
		name_label.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
		name_label.add_theme_constant_override(&"outline_size", 7)
	if quote_label != null:
		quote_label.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
		quote_label.add_theme_constant_override(&"outline_size", 6)

func _process(delta: float) -> void:
	if not _active or TimeManager.is_paused():
		return
	_elapsed += delta
	var slide_in: float = clampf(_elapsed / 0.16, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - slide_in, 3.0)
	portrait_rect.position.x = lerpf(-340.0, 72.0, ease_out)
	var pop_s: float = lerpf(1.14, 1.0, ease_out)
	portrait_rect.scale = Vector2(pop_s, pop_s)
	quote_label.modulate.a = clampf(_elapsed / 0.18, 0.0, 1.0)
	name_label.modulate.a = clampf(_elapsed / 0.14, 0.0, 1.0)
	banner_canvas.queue_redraw()
	if _elapsed >= _duration:
		finish_immediately()

func is_playing() -> bool:
	return _active

func play_cutin(
	character_title: String = "蝴蝶忍 · 虫之呼吸·蝶舞斩",
	quote: String = "今晚的月色真美——化作紫藤蝶影消散吧！",
	duration_sec: float = DEFAULT_DURATION_SEC,
	portrait_override: Texture2D = null,
	accent_color: Color = Color(-1.0, -1.0, -1.0, 1.0)
) -> void:
	_active = true
	_elapsed = 0.0
	_duration = maxf(duration_sec, 0.15)
	if accent_color.r >= 0.0:
		_accent_color = accent_color
	else:
		var cfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
		_accent_color = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	name_label.text = character_title
	name_label.add_theme_color_override(&"font_color", _accent_color.lightened(0.28))
	quote_label.text = quote
	if portrait_override != null:
		portrait_rect.texture = portrait_override
	else:
		portrait_rect.texture = PlaceholderArt.get_character_ult_texture(int(RunConfig.selected_character))
	root_control.visible = true
	banner_canvas.queue_redraw()

func finish_immediately() -> void:
	if not _active:
		return
	_active = false
	root_control.visible = false
	cutin_finished.emit()

func cancel() -> void:
	_active = false
	root_control.visible = false

func _on_banner_draw() -> void:
	var sz: Vector2 = banner_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var enter: float = clampf(_elapsed / 0.14, 0.0, 1.0)
	var cy: float = sz.y * 0.5
	var band_h: float = 256.0 * enter
	var slant: float = 42.0

	# 暗夜柔暗角背景压暗战场聚焦演出
	banner_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.02, 0.06, 0.48 * enter), true)

	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, cy - band_h * 0.5 + slant),
		Vector2(sz.x, cy - band_h * 0.5 - slant),
		Vector2(sz.x, cy + band_h * 0.5 - slant),
		Vector2(0.0, cy + band_h * 0.5 + slant),
	])
	banner_canvas.draw_colored_polygon(poly, Color(0.04, 0.05, 0.12, 0.96))

	# 角色主题色斜向发光内带
	var glow_poly: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, cy - band_h * 0.34 + slant),
		Vector2(sz.x * 0.72, cy - band_h * 0.34 - slant * 0.38),
		Vector2(sz.x * 0.64, cy + band_h * 0.34 - slant * 0.22),
		Vector2(0.0, cy + band_h * 0.34 + slant),
	])
	banner_canvas.draw_colored_polygon(glow_poly, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.18))

	# 高亮主题色 + 琥珀金双层斜切霓虹边框
	banner_canvas.draw_line(poly[0], poly[1], _accent_color, 7.0, true)
	banner_canvas.draw_line(poly[0] + Vector2(0.0, 9.0), poly[1] + Vector2(0.0, 9.0), Color(1.0, 1.0, 1.0, 0.45), 2.0, true)
	banner_canvas.draw_line(poly[3], poly[2], CyberUITheme.GOLD_NEON, 7.0, true)

	# 左侧角色大招立绘背光爆发环（精准同心对齐 PortraitRect 中心）
	var port_center: Vector2 = portrait_rect.position + portrait_rect.size * 0.5 if portrait_rect != null else Vector2(242.0, cy)
	banner_canvas.draw_circle(port_center, 174.0 * enter, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.24))
	banner_canvas.draw_circle(port_center, 128.0 * enter, Color(1.0, 1.0, 1.0, 0.10))
	banner_canvas.draw_arc(port_center, 164.0 * enter, _elapsed * 2.4, _elapsed * 2.4 + TAU * 0.76, 48, _accent_color, 4.5, true)
	banner_canvas.draw_arc(port_center, 182.0 * enter, -_elapsed * 1.8, -_elapsed * 1.8 + TAU * 0.55, 40, CyberUITheme.GOLD_NEON, 2.5, true)

	# 动态高速漫画速度线装饰
	var phase: float = _elapsed * 1650.0
	for i: int in range(14):
		var y_off: float = lerpf(-band_h * 0.44, band_h * 0.44, float(i) / 13.0)
		var x_start: float = fposmod(phase + float(i) * 195.0, sz.x + 360.0) - 360.0
		var line_col: Color = _accent_color if (i % 3 != 0) else CyberUITheme.GOLD_NEON
		line_col.a = 0.42
		var p1: Vector2 = Vector2(x_start, cy + y_off)
		var p2: Vector2 = Vector2(x_start + 290.0, cy + y_off - 14.0)
		banner_canvas.draw_line(p1, p2, line_col, 3.0 if (i % 2 == 0) else 1.8, true)

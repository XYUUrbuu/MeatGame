class_name UltimateCutinOverlay
extends CanvasLayer
## 觉醒奥义日漫斜切 Cut-in 全屏演出层（支持 res://assets/art/art_ult_cutin.png 零代码立绘替换）。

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	root_control.visible = false
	banner_canvas.draw.connect(_on_banner_draw)
	portrait_rect.texture = PlaceholderArt.load_slot_or_fallback(null, ART_PATH_ULT_CUTIN, PlaceholderArt.get_player_portrait())

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(_duration, 0.05), 0.0, 1.0)
	var slide_in: float = clampf(t / 0.18, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - slide_in, 3.0)
	portrait_rect.position.x = lerpf(-260.0, 140.0, ease_out)
	quote_label.modulate.a = clampf(t / 0.22, 0.0, 1.0)
	banner_canvas.queue_redraw()
	if _elapsed >= _duration:
		finish_immediately()

func is_playing() -> bool:
	return _active

func play_cutin(
	character_title: String = "林加班 · 社畜剑圣",
	quote: String = "下班时间到——全部需求，一刀两断！",
	duration_sec: float = DEFAULT_DURATION_SEC,
	portrait_override: Texture2D = null
) -> void:
	_active = true
	_elapsed = 0.0
	_duration = maxf(duration_sec, 0.15)
	name_label.text = character_title
	quote_label.text = quote
	if portrait_override != null:
		portrait_rect.texture = portrait_override
	elif RunConfig.selected_character == RunConfig.CharacterId.JU_FUFU:
		portrait_rect.texture = PlaceholderArt.get_ju_fufu_ult_texture()
	else:
		portrait_rect.texture = PlaceholderArt.load_slot_or_fallback(
			null,
			ART_PATH_ULT_CUTIN,
			PlaceholderArt.get_character_portrait(int(RunConfig.selected_character))
		)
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
	var cy: float = sz.y * 0.5
	var band_h: float = 210.0
	var slant: float = 44.0
	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, cy - band_h * 0.5 + slant),
		Vector2(sz.x, cy - band_h * 0.5 - slant),
		Vector2(sz.x, cy + band_h * 0.5 - slant),
		Vector2(0.0, cy + band_h * 0.5 + slant),
	])
	banner_canvas.draw_colored_polygon(poly, Color(0.04, 0.07, 0.14, 0.94))
	# 高亮青金斜切边框
	banner_canvas.draw_line(poly[0], poly[1], Color(0.24, 0.96, 1.0, 1.0), 6.0, true)
	banner_canvas.draw_line(poly[3], poly[2], Color(1.0, 0.84, 0.26, 1.0), 6.0, true)
	# 动态速度线装饰
	var phase: float = _elapsed * 1400.0
	for i: int in range(10):
		var y_off: float = lerpf(-band_h * 0.42, band_h * 0.42, float(i) / 9.0)
		var x_start: float = fposmod(phase + float(i) * 230.0, sz.x + 320.0) - 320.0
		var p1: Vector2 = Vector2(x_start, cy + y_off)
		var p2: Vector2 = Vector2(x_start + 260.0, cy + y_off - 12.0)
		banner_canvas.draw_line(p1, p2, Color(0.32, 0.92, 1.0, 0.34), 2.5, true)

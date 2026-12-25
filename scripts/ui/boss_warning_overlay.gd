class_name BossWarningOverlay
extends CanvasLayer
## Boss 登场 0.9 秒非阻塞赛博漫画红色警戒条 + Boss 斩杀瞬时白闪特效层。
##
## - 不阻挡玩家走位与输入（全部子控件 mouse_filter = IGNORE）；
## - 上下两条斜向黑黄警戒胶带反向高速滚动 + 中央震动大字 WARNING // BOSS APPROACHING + Boss 名牌与高清头像特写；
## - 0.9 秒后向两侧帅气拉开退场。

const DEFAULT_WARNING_DURATION_SEC: float = 0.90
const KILL_FLASH_DURATION_SEC: float = 0.28

signal warning_started(boss_name: String)
signal warning_finished()

var _canvas: Control = null
var _playing: bool = false
var _elapsed: float = 0.0
var _duration: float = DEFAULT_WARNING_DURATION_SEC
var _boss_name: String = ""
var _boss_tex: Texture2D = null
var _flash_alpha: float = 0.0
var _flash_duration: float = KILL_FLASH_DURATION_SEC

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 75
	_canvas = Control.new()
	_canvas.name = "BossWarningCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)

## 播放 0.9 秒非阻塞赛博漫画 Boss 警报横幅。
func play_warning(boss_name: String, boss_tex: Texture2D = null, duration_sec: float = DEFAULT_WARNING_DURATION_SEC) -> void:
	_boss_name = boss_name
	_boss_tex = boss_tex
	_duration = maxf(duration_sec, 0.20)
	_elapsed = 0.0
	_playing = true
	if _canvas != null:
		_canvas.visible = true
		_canvas.queue_redraw()
	warning_started.emit(boss_name)

## 触发 Boss 斩杀瞬时屏幕白闪。
func play_kill_flash(duration_sec: float = KILL_FLASH_DURATION_SEC) -> void:
	_flash_duration = maxf(duration_sec, 0.08)
	_flash_alpha = 0.92
	if _canvas != null:
		_canvas.visible = true
		_canvas.queue_redraw()

func is_playing() -> bool:
	return _playing

func get_last_boss_name() -> String:
	return _boss_name

func cancel() -> void:
	_playing = false
	_elapsed = 0.0
	_flash_alpha = 0.0
	if _canvas != null:
		_canvas.queue_redraw()

func _process(delta: float) -> void:
	if TimeManager.is_paused():
		return
	var dt: float = minf(delta, 0.05)
	var dirty: bool = false
	if _playing:
		_elapsed += dt
		dirty = true
		if _elapsed >= _duration:
			_playing = false
			warning_finished.emit()
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(_flash_alpha - (dt / maxf(_flash_duration, 0.05)), 0.0)
		dirty = true
	if dirty and _canvas != null:
		_canvas.queue_redraw()

func _on_canvas_draw() -> void:
	if _canvas == null:
		return
	var sz: Vector2 = _canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return

	# 1. Boss 斩杀瞬时白闪
	if _flash_alpha > 0.005:
		_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.96, 0.92, _flash_alpha * 0.72), true)

	if not _playing:
		return

	var enter_t: float = clampf(_elapsed / minf(0.14, _duration * 0.25), 0.0, 1.0)
	var rem_sec: float = maxf(_duration - _elapsed, 0.0)
	var exit_span: float = minf(0.18, _duration * 0.25)
	var exit_t: float = clampf(1.0 - (rem_sec / maxf(exit_span, 0.01)), 0.0, 1.0)
	var alpha: float = enter_t * (1.0 - exit_t)

	var band_h: float = 196.0 * (1.0 - exit_t * 0.65)
	var cy: float = sz.y * 0.46
	var top_y: float = cy - band_h * 0.5
	var slide_x: float = lerpf(-sz.x * 0.24, 0.0, enter_t) + lerpf(0.0, sz.x * 0.34, exit_t)

	# 2. 深红赛博漫画主底带 + 速度线（提高不透明度保证战场高可读性）
	var main_rect: Rect2 = Rect2(0.0, top_y, sz.x, band_h)
	_canvas.draw_rect(main_rect, Color(0.14, 0.02, 0.06, 0.94 * alpha), true)
	for i: int in range(10):
		var ly: float = top_y + 28.0 + float(i) * (band_h - 56.0) / 9.0
		var lx: float = fmod(_elapsed * (900.0 + float(i % 3) * 280.0) + float(i) * 190.0, sz.x + 260.0) - 260.0
		_canvas.draw_line(Vector2(lx, ly), Vector2(lx + 180.0, ly), Color(1.0, 0.22, 0.48, 0.34 * alpha), 2.5)

	# 3. 上下两条反向高速滚动黑黄警戒胶带
	var tape_h: float = 22.0
	_draw_hazard_tape(Rect2(0.0, top_y, sz.x, tape_h), _elapsed * 320.0, alpha)
	_draw_hazard_tape(Rect2(0.0, top_y + band_h - tape_h, sz.x, tape_h), -_elapsed * 320.0, alpha)

	# 4. 中央居中震动大字 WARNING // BOSS APPROACHING + Boss 名牌与高清头像特写
	var shake: Vector2 = Vector2(sin(_elapsed * 78.0) * 4.5, cos(_elapsed * 94.0) * 2.5) * (1.0 - exit_t)
	var font: Font = ThemeDB.fallback_font
	var has_port: bool = _boss_tex != null and _boss_tex.get_width() > 0 and _boss_tex.get_height() > 0
	var total_block_w: float = 890.0 if has_port else 720.0
	var block_left: float = (sz.x - total_block_w) * 0.5 + slide_x + shake.x
	var text_center_x: float = block_left + (152.0 if has_port else 0.0)

	# Boss 头像特写框（左侧，带赛博霓虹角标括号与高危红金光晕）
	if has_port:
		var port_pos: Vector2 = Vector2(block_left, cy - 64.0 + shake.y)
		var port_rect: Rect2 = Rect2(port_pos, Vector2(128.0, 128.0))
		_canvas.draw_rect(Rect2(port_pos + Vector2(6.0, 6.0), port_rect.size), Color(0.02, 0.01, 0.04, 0.94 * alpha), true)
		_canvas.draw_rect(port_rect, Color(0.08, 0.02, 0.09, 0.98 * alpha), true)
		_canvas.draw_circle(port_rect.get_center(), 54.0, Color(1.0, 0.24, 0.46, 0.28 * alpha))
		_canvas.draw_texture_rect(_boss_tex, port_rect.grow(-6.0), false, Color(1.0, 1.0, 1.0, alpha))
		_canvas.draw_rect(port_rect, Color(1.0, 0.28, 0.48, alpha), false, 3.0)
		CyberUITheme.draw_corner_brackets(_canvas, port_rect.grow(5.0), Color(1.0, 0.90, 0.24, alpha), 14.0, 3.0)

	# 主警报文字（粗黑阴影 + 高亮猩红白字）
	var warn_txt: String = "⚠ WARNING // BOSS APPROACHING"
	_canvas.draw_string(font, Vector2(text_center_x + 4.0, cy - 8.0 + shake.y + 4.0), warn_txt, HORIZONTAL_ALIGNMENT_LEFT, 820.0, 42, Color(0.02, 0.01, 0.03, 0.98 * alpha))
	_canvas.draw_string(font, Vector2(text_center_x, cy - 8.0 + shake.y), warn_txt, HORIZONTAL_ALIGNMENT_LEFT, 820.0, 42, Color(1.0, 0.36, 0.50, alpha))

	var boss_line: String = "终局强敌降临：【%s】" % _boss_name
	_canvas.draw_string(font, Vector2(text_center_x + 3.0, cy + 42.0 + shake.y + 3.0), boss_line, HORIZONTAL_ALIGNMENT_LEFT, 820.0, 29, Color(0.02, 0.01, 0.03, 0.98 * alpha))
	_canvas.draw_string(font, Vector2(text_center_x, cy + 42.0 + shake.y), boss_line, HORIZONTAL_ALIGNMENT_LEFT, 820.0, 29, Color(1.0, 0.94, 0.42, alpha))

func _draw_hazard_tape(rect: Rect2, scroll_px: float, alpha: float) -> void:
	_canvas.draw_rect(rect, Color(0.05, 0.04, 0.07, 0.96 * alpha), true)
	var step: float = 38.0
	var off: float = fposmod(scroll_px, step)
	var x: float = -step + off
	while x < rect.size.x + step:
		var poly: PackedVector2Array = PackedVector2Array([
			Vector2(x, rect.position.y),
			Vector2(x + 18.0, rect.position.y),
			Vector2(x + 6.0, rect.end.y),
			Vector2(x - 12.0, rect.end.y),
		])
		_canvas.draw_colored_polygon(poly, Color(1.0, 0.86, 0.14, 0.96 * alpha))
		x += step
	_canvas.draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(1.0, 0.22, 0.44, alpha), 2.0)
	_canvas.draw_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(1.0, 0.22, 0.44, alpha), 2.0)

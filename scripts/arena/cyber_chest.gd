class_name CyberChest
extends Node2D
## 精英怪击杀掉落的场内赛博宝箱实体：
## - 程序化绘制暗金/品红霓虹箱体 + 顶部上下浮动光柱 + 接地光环；
## - 自带屏幕外边缘方向箭头与「精英宝箱」提示，防止玩家走位跑远漏捡；
## - 玩家靠近（<= 64px）自动触发开箱信号并销毁自身。

const PICKUP_RADIUS_PX: float = 64.0
const INDICATOR_MARGIN_PX: float = 46.0

signal opened(chest: CyberChest, world_pos: Vector2)

var _player: PlayerController = null
var _collected: bool = false
var _phase: float = 0.0
var _indicator_layer: CanvasLayer = null
var _indicator_canvas: Control = null

func _ready() -> void:
	z_index = 46
	_build_offscreen_indicator()
	queue_redraw()

func _exit_tree() -> void:
	if _indicator_layer != null and is_instance_valid(_indicator_layer):
		_indicator_layer.queue_free()
		_indicator_layer = null
		_indicator_canvas = null

func setup(p_player: PlayerController) -> void:
	_player = p_player

func is_collected() -> bool:
	return _collected

func _process(delta: float) -> void:
	if _collected:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt > 0.0:
		_phase += dt * 4.2
		queue_redraw()
		if _player != null and is_instance_valid(_player) and not _player.is_dead:
			if global_position.distance_squared_to(_player.global_position) <= PICKUP_RADIUS_PX * PICKUP_RADIUS_PX:
				trigger_pickup()
				return
	if _indicator_canvas != null:
		_indicator_canvas.queue_redraw()

## 触发宝箱拾取（玩家靠近自动触发，或供自动化测试直接触发）。
func trigger_pickup() -> bool:
	if _collected:
		return false
	_collected = true
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.04)
		VFXManager.spawn_aura_pulse(global_position, 96.0, Color(1.0, 0.84, 0.22, 0.96), Color(1.0, 0.22, 0.64, 0.94), 0.34)
		VFXManager.spawn_hit_spark(global_position, Color(1.5, 1.25, 0.35, 1.0), 1.2)
	opened.emit(self, global_position)
	queue_free()
	return true

func _build_offscreen_indicator() -> void:
	_indicator_layer = CanvasLayer.new()
	_indicator_layer.name = "CyberChestOffscreenLayer"
	_indicator_layer.layer = 42
	add_child(_indicator_layer)

	_indicator_canvas = Control.new()
	_indicator_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_indicator_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator_canvas.draw.connect(_on_indicator_draw)
	_indicator_layer.add_child(_indicator_canvas)

func _on_indicator_draw() -> void:
	if _collected or _indicator_canvas == null or not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_rect: Rect2 = vp.get_visible_rect()
	if vp_rect.size.x <= 10.0 or vp_rect.size.y <= 10.0:
		return
	var screen_pos: Vector2 = vp.get_canvas_transform() * global_position
	var inner_rect: Rect2 = vp_rect.grow(-24.0)
	if inner_rect.has_point(screen_pos):
		return

	var center: Vector2 = vp_rect.size * 0.5
	var dir: Vector2 = (screen_pos - center).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var clamped: Vector2 = Vector2(
		clampf(screen_pos.x, INDICATOR_MARGIN_PX, vp_rect.size.x - INDICATOR_MARGIN_PX),
		clampf(screen_pos.y, INDICATOR_MARGIN_PX + 24.0, vp_rect.size.y - INDICATOR_MARGIN_PX)
	)
	var pulse: float = 0.78 + 0.22 * sin(_phase * 1.6)
	var tip: Vector2 = clamped + dir * 18.0
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var tri: PackedVector2Array = PackedVector2Array([
		tip,
		clamped - dir * 8.0 + perp * 12.0,
		clamped - dir * 8.0 - perp * 12.0,
	])
	_indicator_canvas.draw_colored_polygon(tri, Color(1.0, 0.84, 0.22, pulse))
	var outline: PackedVector2Array = tri.duplicate()
	outline.append(tri[0])
	_indicator_canvas.draw_polyline(outline, Color(1.0, 0.20, 0.58, 0.96), 2.4, true)

	var font: Font = ThemeDB.fallback_font
	var label_pos: Vector2 = clamped - dir * 24.0 + Vector2(-34.0, 5.0)
	label_pos.x = clampf(label_pos.x, 12.0, vp_rect.size.x - 90.0)
	label_pos.y = clampf(label_pos.y, 24.0, vp_rect.size.y - 12.0)
	_indicator_canvas.draw_string(font, label_pos, "🎁 精英宝箱", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.90, 0.36, 0.96))

func _draw() -> void:
	var pulse: float = 0.55 + 0.45 * sin(_phase)
	var bob: float = sin(_phase * 1.1) * 4.5

	# 1. 顶部升空全息光柱（高辨识度防漏捡）
	var beam_w: float = 24.0 + 6.0 * pulse
	var beam_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-beam_w * 0.65, -8.0),
		Vector2(beam_w * 0.65, -8.0),
		Vector2(beam_w * 1.15, -138.0 + bob * 0.5),
		Vector2(-beam_w * 1.15, -138.0 + bob * 0.5),
	])
	draw_colored_polygon(beam_pts, Color(1.0, 0.82, 0.24, 0.16 + 0.08 * pulse))
	draw_line(Vector2(0.0, -10.0), Vector2(0.0, -124.0 + bob), Color(1.0, 0.28, 0.68, 0.55), 3.0)

	# 2. 接地暗金/品红脉冲光环
	draw_set_transform(Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, 34.0, Color(0.03, 0.02, 0.06, 0.60))
	draw_arc(Vector2.ZERO, 38.0 + 5.0 * pulse, 0.0, TAU, 36, Color(1.0, 0.84, 0.22, 0.78), 2.8, true)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 28, Color(1.0, 0.24, 0.62, 0.84), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. 粗墨边暗金赛博宝箱本体
	var y_off: float = bob - 18.0
	draw_rect(Rect2(-24.0, y_off - 14.0, 48.0, 34.0), Color(0.04, 0.03, 0.08, 1.0), true)
	draw_rect(Rect2(-21.0, y_off - 11.0, 42.0, 28.0), Color(0.24, 0.14, 0.30, 1.0), true)
	# 箱盖暗金霓虹边
	draw_rect(Rect2(-21.0, y_off - 11.0, 42.0, 11.0), Color(0.88, 0.64, 0.16, 1.0), true)
	draw_rect(Rect2(-19.0, y_off - 9.0, 38.0, 4.0), Color(1.0, 0.92, 0.48, 0.88), true)
	# 品红霓虹腰带与中央发光锁扣
	draw_rect(Rect2(-21.0, y_off + 1.0, 42.0, 4.0), Color(1.0, 0.22, 0.62, 1.0), true)
	draw_rect(Rect2(-6.0, y_off - 3.0, 12.0, 12.0), Color(0.04, 0.03, 0.08, 1.0), true)
	draw_rect(Rect2(-4.0, y_off - 1.0, 8.0, 8.0), Color(0.26, 0.96, 1.0, 1.0), true)
	# 悬浮光粒
	for i: int in range(4):
		var a: float = _phase * 0.9 + float(i) * (TAU * 0.25)
		var sp: Vector2 = Vector2(cos(a) * 28.0, y_off - 6.0 + sin(a * 1.4) * 14.0)
		draw_circle(sp, 3.0, Color(1.0, 0.90, 0.34, 0.88))

class_name StageViewportFrameLayer
extends CanvasLayer
## 玩家视角前景边框氛围层（CanvasLayer layer = 18，位于游戏世界与弹幕之上、CombatHUD(layer=30) 之下，全穿透不挡操作）：
## - 第一关《赛博加班写字楼》：四角探出深夜写字楼工业钢梁桁架剪影与青粉霓虹反光条。
## - 第二关《霓虹服务器机房》：顶角与侧边探出弯曲液冷光纤电缆束与沿线流动青蓝脉冲光点。
## - 第三关《赛博春节不夜城》：顶角轻摆大红鎏金宫灯与底角朱漆金纹边框（轻量矢量零卡顿）。

const FRAME_LAYER_INDEX: int = 18
const PARALLAX_MAX_X: float = 26.0
const PARALLAX_MAX_Y: float = 18.0
const _REDRAW_INTERVAL_SEC: float = 0.042

var _player: Node2D = null
var _canvas: Control = null
var _phase: float = 0.0
var _redraw_accum: float = 0.0
var _parallax_offset: Vector2 = Vector2.ZERO
var _last_stage: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE

func _ready() -> void:
	layer = FRAME_LAYER_INDEX
	process_mode = Node.PROCESS_MODE_INHERIT
	_canvas = Control.new()
	_canvas.name = "ViewportFrameCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)
	_last_stage = RunConfig.sanitize_selected_stage()
	_canvas.queue_redraw()

## 绑定玩家节点以驱动前景钢梁与光纤电缆的 2.5D 视差位移。
func setup(p_player: Node2D) -> void:
	_player = p_player
	refresh_stage()

## 切换关卡或重开时同步刷新边框视觉主题。
func refresh_stage() -> void:
	_last_stage = RunConfig.sanitize_selected_stage()
	_parallax_offset = Vector2.ZERO
	_redraw_accum = 0.0
	if _canvas != null:
		_canvas.queue_redraw()

func get_active_stage_id() -> RunConfig.StageId:
	return _last_stage

func get_parallax_offset() -> Vector2:
	return _parallax_offset

## 返回当前地图边框探出的前景元素数量（供自动化验证断言）。
func get_canopy_element_count() -> int:
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		return 8
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		return 8
	return 6

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_frame(dt)

## 按战斗逻辑时间步长推进视差位移（实机与测试共用）。
func step_frame(combat_delta: float) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return
	_phase += dt
	_last_stage = RunConfig.sanitize_selected_stage()

	if _player != null and is_instance_valid(_player):
		var target_px: float = clampf(-_player.global_position.x * 0.022, -PARALLAX_MAX_X, PARALLAX_MAX_X)
		var target_py: float = clampf(-_player.global_position.y * 0.018, -PARALLAX_MAX_Y, PARALLAX_MAX_Y)
		var w: float = clampf(1.0 - exp(-5.5 * dt), 0.0, 1.0)
		_parallax_offset = _parallax_offset.lerp(Vector2(target_px, target_py), w)

	if _canvas != null:
		_redraw_accum += dt
		if _redraw_accum >= _REDRAW_INTERVAL_SEC:
			_redraw_accum = 0.0
			_canvas.queue_redraw()

func _on_canvas_draw() -> void:
	if _canvas == null:
		return
	var sz: Vector2 = _canvas.size
	if sz.x < 100.0 or sz.y < 100.0:
		return
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		_draw_server_room_viewport_frame(sz)
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		_draw_new_year_viewport_frame(sz)
	else:
		_draw_cyber_office_viewport_frame(sz)

## ==================== 第一关：赛博写字楼工业钢梁视口边框 ====================
func _draw_cyber_office_viewport_frame(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc * 0.55
	var pulse: float = 0.5 + 0.5 * sin(_phase * 2.2)

	_draw_soft_edge_vignette(sz, Color(0.04, 0.015, 0.08, 0.34), 64.0 * sc)

	var beam_col: Color = Color(0.04, 0.03, 0.08, 0.78)
	var neon_c: Color = Color(0.30, 0.88, 1.0, 0.46 + 0.14 * pulse)
	var neon_m: Color = Color(0.96, 0.22, 0.66, 0.44 + 0.14 * pulse)

	var bl: PackedVector2Array = PackedVector2Array([
		Vector2(-20.0, h + 20.0) + para,
		Vector2(-20.0, h - 115.0 * sc) + para,
		Vector2(145.0 * sc, h + 20.0) + para,
	])
	_canvas.draw_colored_polygon(bl, beam_col)
	_canvas.draw_line(bl[1], bl[2], neon_c, 2.8 * sc, true)

	var br: PackedVector2Array = PackedVector2Array([
		Vector2(w + 20.0, h + 20.0) + para,
		Vector2(w + 20.0, h - 130.0 * sc) + para,
		Vector2(w - 170.0 * sc, h + 20.0) + para,
	])
	_canvas.draw_colored_polygon(br, beam_col)
	_canvas.draw_line(br[1], br[2], neon_m, 2.8 * sc, true)

	_canvas.draw_line(Vector2(16.0 * sc, 16.0 * sc) + para * 0.4, Vector2(88.0 * sc, 16.0 * sc) + para * 0.4, neon_c, 2.2 * sc, true)
	_canvas.draw_line(Vector2(w - 16.0 * sc, 16.0 * sc) + para * 0.4, Vector2(w - 88.0 * sc, 16.0 * sc) + para * 0.4, neon_m, 2.2 * sc, true)

## ==================== 第二关：超算服务器机房液冷光纤视口边框 ====================
func _draw_server_room_viewport_frame(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc * 0.65

	_draw_soft_edge_vignette(sz, Color(0.01, 0.04, 0.09, 0.38), 68.0 * sc)

	_draw_fiber_cable(Vector2(w + 18.0, h - 220.0 * sc) + para, Vector2(w - 230.0 * sc, h + 18.0) + para, Vector2(-72.0, -56.0) * sc, 0.0, sc)
	_draw_fiber_cable(Vector2(w + 18.0, h - 150.0 * sc) + para, Vector2(w - 155.0 * sc, h + 18.0) + para, Vector2(-50.0, -38.0) * sc, 1.8, sc)
	_draw_fiber_cable(Vector2(-18.0, h - 195.0 * sc) + para, Vector2(205.0 * sc, h + 18.0) + para, Vector2(64.0, -48.0) * sc, 3.1, sc)
	_draw_fiber_cable(Vector2(w + 18.0, 170.0 * sc) + para * 0.8, Vector2(w - 190.0 * sc, -18.0) + para * 0.8, Vector2(-60.0, 48.0) * sc, 4.4, sc)

func _draw_fiber_cable(a: Vector2, b: Vector2, bend: Vector2, phase_off: float, sc: float) -> void:
	var ctrl: Vector2 = a.lerp(b, 0.5) + bend
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 12
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var inv: float = 1.0 - u
		pts.append(a * (inv * inv) + ctrl * (2.0 * inv * u) + b * (u * u))
	_canvas.draw_polyline(pts, Color(0.02, 0.06, 0.11, 0.90), 14.0 * sc, true)
	_canvas.draw_polyline(pts, Color(0.09, 0.24, 0.36, 0.86), 8.5 * sc, true)
	_canvas.draw_polyline(pts, Color(0.22, 0.90, 1.0, 0.45), 2.4 * sc, true)
	var pu: float = fposmod(_phase * 0.55 + phase_off, 1.0)
	var inv_p: float = 1.0 - pu
	var ppos: Vector2 = a * (inv_p * inv_p) + ctrl * (2.0 * inv_p * pu) + b * (pu * pu)
	_canvas.draw_circle(ppos, 9.0 * sc, Color(0.24, 0.96, 1.0, 0.34))
	_canvas.draw_circle(ppos, 4.2 * sc, Color(0.84, 1.0, 1.0, 0.88))

## ==================== 第三关：赛博春节不夜城红灯笼与鎏金角框 ====================
func _draw_new_year_viewport_frame(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc * 0.50
	var pulse: float = 0.5 + 0.5 * sin(_phase * 2.2)

	_draw_soft_edge_vignette(sz, Color(0.11, 0.015, 0.02, 0.32), 62.0 * sc)

	# 顶部左右轻摆大红金穗宫灯（置于顶部中央两侧留白区，完全避开左上角技能槽与右上角时钟/事件条）
	var sway_l: float = sin(_phase * 1.8) * 6.0 * sc
	var sway_r: float = sin(_phase * 1.8 + 1.1) * 6.0 * sc
	_draw_corner_lantern(Vector2(w * 0.325, 16.0 * sc) + para * 0.35, sway_l, 0.74 * sc, pulse)
	_draw_corner_lantern(Vector2(w * 0.675, 16.0 * sc) + para * 0.35, sway_r, 0.74 * sc, pulse)

	# 底部左右朱漆鎏金国潮窗棂角饰
	var lacquer: Color = Color(0.16, 0.025, 0.035, 0.80)
	var gold: Color = Color(1.0, 0.80, 0.26, 0.62 + 0.16 * pulse)
	var crimson: Color = Color(0.96, 0.20, 0.18, 0.55)

	var bl: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, h + 18.0) + para,
		Vector2(-18.0, h - 108.0 * sc) + para,
		Vector2(138.0 * sc, h + 18.0) + para,
	])
	_canvas.draw_colored_polygon(bl, lacquer)
	_canvas.draw_line(bl[1], bl[2], gold, 3.0 * sc, true)
	_canvas.draw_line(bl[1] + Vector2(0.0, 14.0 * sc), bl[2] + Vector2(-18.0 * sc, 0.0), crimson, 2.0 * sc, true)

	var br: PackedVector2Array = PackedVector2Array([
		Vector2(w + 18.0, h + 18.0) + para,
		Vector2(w + 18.0, h - 108.0 * sc) + para,
		Vector2(w - 138.0 * sc, h + 18.0) + para,
	])
	_canvas.draw_colored_polygon(br, lacquer)
	_canvas.draw_line(br[1], br[2], gold, 3.0 * sc, true)
	_canvas.draw_line(br[1] + Vector2(0.0, 14.0 * sc), br[2] + Vector2(18.0 * sc, 0.0), crimson, 2.0 * sc, true)

func _draw_corner_lantern(anchor: Vector2, sway_x: float, sc: float, pulse: float) -> void:
	var body_c: Vector2 = anchor + Vector2(sway_x, 38.0 * sc)
	var gold: Color = Color(1.0, 0.82, 0.26, 0.90)
	# 挂绳
	_canvas.draw_line(Vector2(anchor.x, 0.0), body_c + Vector2(0.0, -22.0 * sc), gold, 2.2 * sc, true)
	# 外暖光晕
	_canvas.draw_circle(body_c, 36.0 * sc, Color(1.0, 0.44, 0.16, 0.14 + 0.06 * pulse))
	# 红灯笼椭球灯身
	_canvas.draw_set_transform(body_c, 0.0, Vector2(1.18, 0.92))
	_canvas.draw_circle(Vector2.ZERO, 22.0 * sc, Color(0.86, 0.12, 0.14, 0.88))
	_canvas.draw_circle(Vector2(0.0, -2.0 * sc), 12.0 * sc, Color(1.0, 0.54, 0.20, 0.42))
	_canvas.draw_arc(Vector2.ZERO, 22.0 * sc, 0.0, TAU, 20, gold, 1.8 * sc, true)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 上下金盖与底部流苏穗
	_canvas.draw_rect(Rect2(body_c.x - 13.0 * sc, body_c.y - 24.0 * sc, 26.0 * sc, 5.5 * sc), gold, true)
	_canvas.draw_rect(Rect2(body_c.x - 11.0 * sc, body_c.y + 18.0 * sc, 22.0 * sc, 5.0 * sc), gold, true)
	_canvas.draw_line(body_c + Vector2(0.0, 23.0 * sc), body_c + Vector2(sway_x * 0.45, 44.0 * sc), Color(1.0, 0.28, 0.22, 0.88), 3.0 * sc, true)
	_canvas.draw_circle(body_c + Vector2(0.0, 24.0 * sc), 3.2 * sc, gold)

func _draw_soft_edge_vignette(sz: Vector2, tint: Color, thickness: float) -> void:
	var w: float = sz.x
	var h: float = sz.y
	for k: int in range(3):
		var frac: float = 1.0 - float(k) * 0.30
		var t_px: float = thickness * frac
		var a: float = tint.a * (0.34 if k == 0 else (0.38 if k == 1 else 0.48))
		var col: Color = Color(tint.r, tint.g, tint.b, a)
		_canvas.draw_rect(Rect2(0.0, 0.0, w, t_px), col, true)
		_canvas.draw_rect(Rect2(0.0, h - t_px, w, t_px), col, true)
		_canvas.draw_rect(Rect2(0.0, t_px, t_px, maxf(h - t_px * 2.0, 0.0)), col, true)
		_canvas.draw_rect(Rect2(w - t_px, t_px, t_px, maxf(h - t_px * 2.0, 0.0)), col, true)

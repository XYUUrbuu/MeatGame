class_name StageEnvironmentLayer
extends Node2D
## 商业级三关主题场景氛围与建筑装饰层（z_index = -70，位于地板之上、弹幕与角色之下）。
##
## 严守高可读性明度隔离（低饱和/低透明氛围层，绝不抢敌方纯红/品红弹幕视线）：
## - 一关《赛博加班写字楼》：4 座霓虹办公工位岛、荧光十字导引主通道、中央 996 徽记光环、漂浮紫青尘埃光点；
## - 二关《霓虹服务器机房》：12 条发光电路总线与流动脉冲数据包、8 组金属散热格栅、高压边界光柱；
## - 三关《黄金奶龙游乐场》：暖金电音中心舞池、4 束慢速旋转聚光灯锥、8 座脉冲灯柱与漂浮金色星屑。

const LAYER_Z_INDEX: int = -70
const AMBIENT_MOTE_COUNT: int = 44

var arena_half_px: float = 1400.0
var _phase: float = 0.0
var _motes: Array[Vector4] = [] # (x, y, radius, seed)

func _ready() -> void:
	z_index = LAYER_Z_INDEX
	_init_motes()
	queue_redraw()

func reset_visuals() -> void:
	_phase = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	_phase += combat_delta
	queue_redraw()

func _init_motes() -> void:
	_motes.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260996
	var span: float = maxf(arena_half_px - 100.0, 400.0)
	for _i: int in range(AMBIENT_MOTE_COUNT):
		_motes.append(Vector4(
			rng.randf_range(-span, span),
			rng.randf_range(-span, span),
			rng.randf_range(2.2, 5.4),
			rng.randf_range(0.0, TAU)
		))

func _draw() -> void:
	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_draw_stage2_server_room()
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			_draw_stage3_nailong_arena()
		_:
			_draw_stage1_cyber_office()
	_draw_ambient_motes()

func _draw_stage1_cyber_office() -> void:
	var half: float = arena_half_px
	# 1. 十字赛博荧光主走廊 + 边缘霓虹导引双线
	var corridor_w: float = 220.0
	var cor_fill: Color = Color(0.14, 0.09, 0.24, 0.34)
	var cor_line: Color = Color(0.36, 0.82, 1.0, 0.24)
	var cor_line_m: Color = Color(0.92, 0.28, 0.72, 0.22)
	draw_rect(Rect2(-half + 24.0, -corridor_w * 0.5, (half - 24.0) * 2.0, corridor_w), cor_fill, true)
	draw_rect(Rect2(-corridor_w * 0.5, -half + 24.0, corridor_w, (half - 24.0) * 2.0), cor_fill, true)
	draw_line(Vector2(-half + 32.0, -corridor_w * 0.5), Vector2(half - 32.0, -corridor_w * 0.5), cor_line, 2.2)
	draw_line(Vector2(-half + 32.0, corridor_w * 0.5), Vector2(half - 32.0, corridor_w * 0.5), cor_line, 2.2)
	draw_line(Vector2(-corridor_w * 0.5, -half + 32.0), Vector2(-corridor_w * 0.5, half - 32.0), cor_line_m, 2.2)
	draw_line(Vector2(corridor_w * 0.5, -half + 32.0), Vector2(corridor_w * 0.5, half - 32.0), cor_line_m, 2.2)

	# 2. 中央大堂柔和全息地徽光环 + 旋转刻度
	var pulse: float = 0.5 + 0.5 * sin(_phase * 1.8)
	draw_circle(Vector2.ZERO, 240.0, Color(0.28, 0.14, 0.44, 0.16))
	draw_arc(Vector2.ZERO, 236.0, 0.0, TAU, 72, Color(0.46, 0.82, 1.0, 0.24 + 0.10 * pulse), 2.6, true)
	draw_arc(Vector2.ZERO, 178.0, _phase * 0.25, _phase * 0.25 + PI * 1.4, 48, Color(0.92, 0.34, 0.78, 0.26), 2.0, true)
	draw_arc(Vector2.ZERO, 178.0, _phase * 0.25 + PI, _phase * 0.25 + PI * 1.8, 32, Color(0.32, 0.90, 1.0, 0.22), 2.0, true)

	# 3. 四象限俯视赛博工位岛（纯装饰低饱和建筑地标，不阻挡寻路）
	var bay_centers: Array[Vector2] = [
		Vector2(-640.0, -520.0),
		Vector2(640.0, -520.0),
		Vector2(-640.0, 520.0),
		Vector2(640.0, 520.0),
	]
	var font: Font = ThemeDB.fallback_font
	for i: int in range(bay_centers.size()):
		var c: Vector2 = bay_centers[i]
		var bay_rect: Rect2 = Rect2(c - Vector2(210.0, 130.0), Vector2(420.0, 260.0))
		draw_rect(bay_rect, Color(0.09, 0.07, 0.16, 0.56), true)
		draw_rect(bay_rect, Color(0.54, 0.34, 0.88, 0.34), false, 2.4)
		# 工位桌阵装饰与柔和屏幕微光
		for row: int in range(2):
			for col: int in range(3):
				var dx: float = c.x - 140.0 + float(col) * 140.0
				var dy: float = c.y - 54.0 + float(row) * 108.0
				draw_rect(Rect2(dx - 44.0, dy - 18.0, 88.0, 36.0), Color(0.14, 0.12, 0.24, 0.72), true)
				draw_rect(Rect2(dx - 44.0, dy - 18.0, 88.0, 36.0), Color(0.32, 0.68, 0.92, 0.24), false, 1.5)
				var glow_a: float = 0.16 + 0.08 * sin(_phase * 2.2 + float(i + row + col))
				draw_rect(Rect2(dx - 24.0, dy - 6.0, 48.0, 8.0), Color(0.28, 0.88, 1.0, glow_a), true)
		draw_string(
			font,
			bay_rect.position + Vector2(14.0, 24.0),
			"SECTOR 0%d // OVERTIME BAY" % (i + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.56, 0.76, 0.98, 0.34)
		)

	# 4. 四角氛围聚光池 + 赛博警戒边带
	for corner: Vector2 in [
		Vector2(-half + 120.0, -half + 120.0),
		Vector2(half - 120.0, -half + 120.0),
		Vector2(-half + 120.0, half - 120.0),
		Vector2(half - 120.0, half - 120.0),
	]:
		draw_circle(corner, 160.0, Color(0.76, 0.24, 0.84, 0.08 + 0.03 * pulse))
		draw_arc(corner, 92.0, 0.0, TAU, 32, Color(0.42, 0.84, 1.0, 0.22), 2.0, true)

func _draw_stage2_server_room() -> void:
	var half: float = arena_half_px
	# 1. 纵横青色电路板数据总线与高速奔流光包
	var tracks: Array[float] = [-960.0, -480.0, 0.0, 480.0, 960.0]
	for idx: int in range(tracks.size()):
		var coord: float = tracks[idx]
		var line_col: Color = Color(0.14, 0.76, 0.96, 0.24)
		draw_line(Vector2(-half + 40.0, coord), Vector2(half - 40.0, coord), line_col, 3.0)
		draw_line(Vector2(coord, -half + 40.0), Vector2(coord, half - 40.0), line_col, 3.0)
		# 数据脉冲光点沿总线穿梭
		var span: float = (half - 60.0) * 2.0
		var px: float = -half + 60.0 + fposmod(_phase * (210.0 + float(idx) * 28.0) + float(idx) * 410.0, span)
		var py: float = -half + 60.0 + fposmod(_phase * (190.0 + float(idx) * 24.0) + float(idx) * 530.0, span)
		draw_circle(Vector2(px, coord), 6.5, Color(0.32, 1.25, 1.55, 0.58))
		draw_circle(Vector2(coord, py), 6.5, Color(0.45, 1.35, 1.45, 0.52))
		# 电路节点焊盘
		draw_circle(Vector2(coord, coord), 12.0, Color(0.10, 0.34, 0.48, 0.55))
		draw_arc(Vector2(coord, coord), 12.0, 0.0, TAU, 20, Color(0.26, 0.92, 1.0, 0.38), 1.8, true)

	# 2. 8 组服务器冷通道散热格栅
	var racks: Array[Vector2] = [
		Vector2(-720.0, -720.0), Vector2(720.0, -720.0),
		Vector2(-720.0, 720.0), Vector2(720.0, 720.0),
		Vector2(-720.0, -240.0), Vector2(720.0, -240.0),
		Vector2(-720.0, 240.0), Vector2(720.0, 240.0),
	]
	var breath: float = 0.5 + 0.5 * sin(_phase * 2.4)
	for rpos: Vector2 in racks:
		var rect: Rect2 = Rect2(rpos - Vector2(110.0, 56.0), Vector2(220.0, 112.0))
		draw_rect(rect, Color(0.04, 0.10, 0.18, 0.68), true)
		draw_rect(rect, Color(0.18, 0.78, 0.98, 0.32), false, 2.0)
		for s: int in range(6):
			var sy: float = rect.position.y + 14.0 + float(s) * 16.0
			draw_line(Vector2(rect.position.x + 12.0, sy), Vector2(rect.end.x - 12.0, sy), Color(0.12, 0.56, 0.76, 0.24 + 0.10 * breath), 2.5)

	# 3. 中央核心算法圆环
	draw_circle(Vector2.ZERO, 220.0, Color(0.06, 0.24, 0.36, 0.18))
	draw_arc(Vector2.ZERO, 218.0, 0.0, TAU, 64, Color(0.24, 0.94, 1.0, 0.34), 2.6, true)
	draw_arc(Vector2.ZERO, 152.0, -_phase * 0.45, -_phase * 0.45 + PI * 1.25, 48, Color(0.58, 0.36, 1.0, 0.30), 2.4, true)

func _draw_stage3_nailong_arena() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_phase * 3.0)
	# 1. 中央暖黑金电音主舞台圆盘
	draw_circle(Vector2.ZERO, 340.0, Color(0.24, 0.16, 0.05, 0.22))
	draw_arc(Vector2.ZERO, 336.0, 0.0, TAU, 72, Color(1.0, 0.80, 0.22, 0.36 + 0.12 * pulse), 3.4, true)
	draw_arc(Vector2.ZERO, 260.0, _phase * 0.35, _phase * 0.35 + PI * 1.5, 56, Color(1.0, 0.38, 0.72, 0.28), 2.4, true)
	draw_arc(Vector2.ZERO, 175.0, -_phase * 0.50, -_phase * 0.50 + PI * 1.3, 44, Color(1.0, 0.88, 0.34, 0.30), 2.2, true)

	# 2. 4 束缓慢旋转的柔和舞台聚光灯锥（极低透明，营造演唱会氛围且绝不遮弹幕）
	for i: int in range(4):
		var ang: float = _phase * 0.26 + float(i) * (PI * 0.5)
		var origin: Vector2 = Vector2.from_angle(ang + PI) * 860.0
		var dir: Vector2 = Vector2.from_angle(ang)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var cone: PackedVector2Array = PackedVector2Array([
			origin,
			origin + dir * 1350.0 + perp * 165.0,
			origin + dir * 1350.0 - perp * 165.0,
		])
		var cone_col: Color = Color(1.0, 0.82, 0.24, 0.045) if (i % 2 == 0) else Color(1.0, 0.34, 0.68, 0.040)
		draw_colored_polygon(cone, cone_col)

	# 3. 8 座环场电音灯柱基座
	for i: int in range(8):
		var a: float = float(i) * (TAU / 8.0) + PI / 8.0
		var pos: Vector2 = Vector2.from_angle(a) * 840.0
		var p_col: Color = Color(1.0, 0.80, 0.22, 0.32 + 0.14 * sin(_phase * 3.4 + float(i))) if (i % 2 == 0) else Color(1.0, 0.34, 0.68, 0.28 + 0.12 * sin(_phase * 3.4 + float(i)))
		draw_circle(pos, 66.0, Color(0.18, 0.12, 0.05, 0.45))
		draw_arc(pos, 64.0, 0.0, TAU, 32, p_col, 2.8, true)
		draw_circle(pos, 18.0, p_col)

func _draw_ambient_motes() -> void:
	var base_col: Color = Color(0.56, 0.46, 1.0, 1.0)
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		base_col = Color(0.24, 0.92, 1.0, 1.0)
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NAILONG_ARENA:
		base_col = Color(1.0, 0.84, 0.28, 1.0)
	for m: Vector4 in _motes:
		var drift_x: float = m.x + sin(_phase * 0.55 + m.w) * 28.0
		var drift_y: float = m.y + cos(_phase * 0.42 + m.w * 1.3) * 24.0
		var a: float = 0.14 + 0.11 * sin(_phase * 1.9 + m.w)
		draw_circle(Vector2(drift_x, drift_y), m.z, Color(base_col.r, base_col.g, base_col.b, a))

class_name StageEnvironmentLayer
extends Node2D
## 商业级三张高帧率主题场景氛围与建筑地标层（z_index = -70，位于地板之上、弹幕与角色之下）。
##
## 严守高可读性明度隔离（低饱和/低明度背景生态，绝不抢敌方纯红/品红弹幕视线）：
## - 一关《赛博加班写字楼》：深夜办公大厅荧光导引通道、4 座带双屏显示器/办公椅/盆栽的工位岛、斜射城市霓虹窗光柱、四角落地幕墙柱；
## - 二关《霓虹服务器机房》：纵横液冷光纤总线与流动数据包、8 组带呼吸 LED 状态灯阵的机柜冷通道、黑黄警戒条纹通道、中央量子核心基座；
## - 三关《赛博春节不夜城》：十字庙会红毯大道、中央八角迎春祈福广场与金福地徽、四象限新春灯会庙会庭院与暖金浮灯粒子（零着色器开销、满帧 60FPS）。

const LAYER_Z_INDEX: int = -70
const AMBIENT_MOTE_COUNT: int = 52
const _REDRAW_INTERVAL_SEC: float = 0.066

var arena_half_px: float = 1400.0
var _phase: float = 0.0
var _redraw_accum: float = 0.0
var _motes: Array[Vector4] = [] # (x, y, radius, seed)

func _ready() -> void:
	z_index = LAYER_Z_INDEX
	_init_motes()
	queue_redraw()

func reset_visuals() -> void:
	_phase = 0.0
	_redraw_accum = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	_phase += combat_delta
	_redraw_accum += combat_delta
	if _redraw_accum >= _REDRAW_INTERVAL_SEC:
		_redraw_accum = 0.0
		queue_redraw()

func _init_motes() -> void:
	_motes.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260996
	var span: float = maxf(arena_half_px - 90.0, 400.0)
	for _i: int in range(AMBIENT_MOTE_COUNT):
		_motes.append(Vector4(
			rng.randf_range(-span, span),
			rng.randf_range(-span, span),
			rng.randf_range(2.2, 5.2),
			rng.randf_range(0.0, TAU)
		))

func _draw() -> void:
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		_draw_stage2_server_room()
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		_draw_stage3_new_year_city()
	else:
		_draw_stage1_cyber_office()
	_draw_ambient_motes()

func _draw_stage1_cyber_office() -> void:
	var half: float = arena_half_px
	var pulse: float = 0.5 + 0.5 * sin(_phase * 1.8)
	var font: Font = ThemeDB.fallback_font

	# 1. 斜射落地窗霓虹城市光束（低透明紫青窗影，拉满深夜写字楼氛围）
	for i: int in range(5):
		var bx: float = -1020.0 + float(i) * 510.0
		var beam: PackedVector2Array = PackedVector2Array([
			Vector2(bx, -half + 20.0),
			Vector2(bx + 150.0, -half + 20.0),
			Vector2(bx - 180.0, half - 20.0),
			Vector2(bx - 330.0, half - 20.0),
		])
		var bcol: Color = Color(0.26, 0.78, 1.0, 0.028) if (i % 2 == 0) else Color(0.92, 0.24, 0.68, 0.024)
		draw_colored_polygon(beam, bcol)

	# 2. 十字赛博荧光主走廊 + 流动箭头地标导引线
	var corridor_w: float = 236.0
	var cor_fill: Color = Color(0.11, 0.07, 0.20, 0.42)
	var cor_line: Color = Color(0.34, 0.86, 1.0, 0.30)
	var cor_line_m: Color = Color(0.95, 0.26, 0.72, 0.28)
	draw_rect(Rect2(-half + 24.0, -corridor_w * 0.5, (half - 24.0) * 2.0, corridor_w), cor_fill, true)
	draw_rect(Rect2(-corridor_w * 0.5, -half + 24.0, corridor_w, (half - 24.0) * 2.0), cor_fill, true)
	draw_line(Vector2(-half + 32.0, -corridor_w * 0.5), Vector2(half - 32.0, -corridor_w * 0.5), cor_line, 2.6)
	draw_line(Vector2(-half + 32.0, corridor_w * 0.5), Vector2(half - 32.0, corridor_w * 0.5), cor_line, 2.6)
	draw_line(Vector2(-corridor_w * 0.5, -half + 32.0), Vector2(-corridor_w * 0.5, half - 32.0), cor_line_m, 2.6)
	draw_line(Vector2(corridor_w * 0.5, -half + 32.0), Vector2(corridor_w * 0.5, half - 32.0), cor_line_m, 2.6)

	# 走廊中心流动光导虚线
	var dash_off: float = fposmod(_phase * 48.0, 96.0)
	var gx: float = -half + 90.0 + dash_off
	while gx < half - 90.0:
		if absf(gx) > 260.0:
			draw_line(Vector2(gx, 0.0), Vector2(gx + 34.0, 0.0), Color(0.32, 0.88, 1.0, 0.16), 2.0)
		gx += 96.0

	# 3. 中央大堂柔和全息地徽光环 + 电梯厅大理石圆盘
	draw_circle(Vector2.ZERO, 248.0, Color(0.22, 0.11, 0.36, 0.24))
	draw_arc(Vector2.ZERO, 244.0, 0.0, TAU, 72, Color(0.42, 0.86, 1.0, 0.28 + 0.10 * pulse), 2.8, true)
	draw_arc(Vector2.ZERO, 184.0, _phase * 0.25, _phase * 0.25 + PI * 1.4, 48, Color(0.92, 0.30, 0.76, 0.30), 2.2, true)
	draw_arc(Vector2.ZERO, 184.0, _phase * 0.25 + PI, _phase * 0.25 + PI * 1.8, 32, Color(0.30, 0.90, 1.0, 0.24), 2.2, true)
	draw_string(font, Vector2(-74.0, 152.0), "996 LOBBY // HUB", HORIZONTAL_ALIGNMENT_CENTER, 148.0, 12, Color(0.54, 0.80, 1.0, 0.32))

	# 4. 四象限精致赛博工位岛（双排办公桌 + 发光双屏显示器 + 办公椅 + 角落绿植盆栽）
	var bay_centers: Array[Vector2] = [
		Vector2(-650.0, -520.0),
		Vector2(650.0, -520.0),
		Vector2(-650.0, 520.0),
		Vector2(650.0, 520.0),
	]
	for i: int in range(bay_centers.size()):
		var c: Vector2 = bay_centers[i]
		var bay_rect: Rect2 = Rect2(c - Vector2(228.0, 142.0), Vector2(456.0, 284.0))
		draw_rect(bay_rect, Color(0.08, 0.06, 0.15, 0.64), true)
		draw_rect(bay_rect, Color(0.56, 0.32, 0.90, 0.36), false, 2.4)
		draw_line(Vector2(c.x - 196.0, c.y), Vector2(c.x + 196.0, c.y), Color(0.36, 0.68, 0.96, 0.32), 4.0)
		for row: int in range(2):
			for col: int in range(3):
				var dx: float = c.x - 140.0 + float(col) * 140.0
				var dy: float = c.y - 52.0 + float(row) * 104.0
				draw_rect(Rect2(dx - 46.0, dy - 18.0, 92.0, 36.0), Color(0.14, 0.12, 0.24, 0.80), true)
				draw_rect(Rect2(dx - 46.0, dy - 18.0, 92.0, 36.0), Color(0.32, 0.72, 0.96, 0.28), false, 1.5)
				var glow_a: float = 0.24 + 0.10 * sin(_phase * 2.3 + float(i * 3 + row + col))
				var mon_col: Color = Color(0.28, 0.90, 1.0, glow_a) if ((col + row) % 2 == 0) else Color(0.95, 0.36, 0.74, glow_a)
				draw_rect(Rect2(dx - 30.0, dy - 6.0, 26.0, 8.0), mon_col, true)
				draw_rect(Rect2(dx + 4.0, dy - 6.0, 26.0, 8.0), mon_col, true)
				var chair_y: float = dy - 30.0 if row == 0 else dy + 30.0
				draw_circle(Vector2(dx, chair_y), 11.0, Color(0.18, 0.16, 0.28, 0.78))
				draw_arc(Vector2(dx, chair_y), 11.0, 0.0, TAU, 16, Color(0.44, 0.42, 0.62, 0.42), 1.4, true)
		for pc: Vector2 in [
			bay_rect.position + Vector2(20.0, 20.0),
			Vector2(bay_rect.end.x - 20.0, bay_rect.end.y - 20.0),
		]:
			draw_circle(pc, 13.0, Color(0.08, 0.26, 0.18, 0.78))
			draw_circle(pc + Vector2(-4.0, -3.0), 7.0, Color(0.14, 0.42, 0.28, 0.72))
			draw_circle(pc + Vector2(4.0, 3.0), 6.0, Color(0.12, 0.36, 0.24, 0.72))
		draw_string(
			font,
			bay_rect.position + Vector2(36.0, 24.0),
			"SECTOR 0%d // OVERTIME BAY" % (i + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			Color(0.56, 0.78, 0.98, 0.36)
		)

	# 5. 四周玻璃幕墙立柱与角落氛围灯池
	for corner: Vector2 in [
		Vector2(-half + 120.0, -half + 120.0),
		Vector2(half - 120.0, -half + 120.0),
		Vector2(-half + 120.0, half - 120.0),
		Vector2(half - 120.0, half - 120.0),
	]:
		draw_circle(corner, 168.0, Color(0.76, 0.24, 0.84, 0.09 + 0.03 * pulse))
		draw_arc(corner, 92.0, 0.0, TAU, 32, Color(0.42, 0.84, 1.0, 0.24), 2.2, true)
	var col_pos: float = -half + 200.0
	while col_pos <= half - 200.0:
		for edge_p: Vector2 in [
			Vector2(col_pos, -half + 18.0),
			Vector2(col_pos, half - 18.0),
			Vector2(-half + 18.0, col_pos),
			Vector2(half - 18.0, col_pos),
		]:
			draw_rect(Rect2(edge_p - Vector2(18.0, 18.0), Vector2(36.0, 36.0)), Color(0.10, 0.08, 0.20, 0.88), true)
			draw_rect(Rect2(edge_p - Vector2(18.0, 18.0), Vector2(36.0, 36.0)), Color(0.46, 0.78, 1.0, 0.38), false, 1.8)
		col_pos += 350.0

func _draw_stage2_server_room() -> void:
	var half: float = arena_half_px
	var breath: float = 0.5 + 0.5 * sin(_phase * 2.6)

	# 1. 纵横液冷光纤数据总线 + 高速奔流数据包
	var tracks: Array[float] = [-960.0, -480.0, 0.0, 480.0, 960.0]
	for idx: int in range(tracks.size()):
		var coord: float = tracks[idx]
		draw_line(Vector2(-half + 40.0, coord), Vector2(half - 40.0, coord), Color(0.08, 0.44, 0.62, 0.34), 9.0)
		draw_line(Vector2(-half + 40.0, coord), Vector2(half - 40.0, coord), Color(0.20, 0.86, 1.0, 0.30), 2.8)
		draw_line(Vector2(coord, -half + 40.0), Vector2(coord, half - 40.0), Color(0.08, 0.44, 0.62, 0.34), 9.0)
		draw_line(Vector2(coord, -half + 40.0), Vector2(coord, half - 40.0), Color(0.20, 0.86, 1.0, 0.30), 2.8)
		var span: float = (half - 60.0) * 2.0
		var px: float = -half + 60.0 + fposmod(_phase * (220.0 + float(idx) * 28.0) + float(idx) * 410.0, span)
		var py: float = -half + 60.0 + fposmod(_phase * (195.0 + float(idx) * 24.0) + float(idx) * 530.0, span)
		draw_circle(Vector2(px, coord), 7.5, Color(0.32, 1.25, 1.55, 0.62))
		draw_circle(Vector2(coord, py), 7.5, Color(0.45, 1.35, 1.45, 0.56))
		draw_circle(Vector2(coord, coord), 14.0, Color(0.08, 0.30, 0.44, 0.68))
		draw_arc(Vector2(coord, coord), 14.0, 0.0, TAU, 20, Color(0.26, 0.94, 1.0, 0.44), 2.0, true)

	# 2. 8 组立体金属服务器机柜底座 + 呼吸 LED 状态指示灯阵 + 液冷格栅
	var racks: Array[Vector2] = [
		Vector2(-720.0, -720.0), Vector2(720.0, -720.0),
		Vector2(-720.0, 720.0), Vector2(720.0, 720.0),
		Vector2(-720.0, -240.0), Vector2(720.0, -240.0),
		Vector2(-720.0, 240.0), Vector2(720.0, 240.0),
	]
	for r_idx: int in range(racks.size()):
		var rpos: Vector2 = racks[r_idx]
		var rect: Rect2 = Rect2(rpos - Vector2(124.0, 62.0), Vector2(248.0, 124.0))
		draw_rect(rect, Color(0.04, 0.09, 0.16, 0.78), true)
		draw_rect(rect, Color(0.18, 0.80, 1.0, 0.38), false, 2.2)
		for st: int in range(8):
			var sx: float = rect.position.x + 8.0 + float(st) * 30.0
			draw_rect(Rect2(sx, rect.end.y - 8.0, 14.0, 5.0), Color(0.96, 0.76, 0.16, 0.28), true)
		for s: int in range(5):
			var sy: float = rect.position.y + 16.0 + float(s) * 18.0
			draw_line(Vector2(rect.position.x + 14.0, sy), Vector2(rect.end.x - 44.0, sy), Color(0.12, 0.56, 0.76, 0.26 + 0.10 * breath), 3.0)
			var blink: float = 0.35 + 0.65 * absf(sin(_phase * 3.8 + float(r_idx * 5 + s)))
			var led_col: Color = Color(0.24, 0.96, 0.82, 0.55 * blink) if ((s + r_idx) % 3 != 0) else Color(1.0, 0.42, 0.24, 0.55 * blink)
			draw_circle(Vector2(rect.end.x - 24.0, sy), 3.4, led_col)
			draw_circle(Vector2(rect.end.x - 14.0, sy), 2.6, Color(0.24, 0.88, 1.0, 0.40))

	# 3. 中央量子核心多层算法基座
	draw_circle(Vector2.ZERO, 232.0, Color(0.05, 0.22, 0.34, 0.24))
	draw_arc(Vector2.ZERO, 228.0, 0.0, TAU, 64, Color(0.24, 0.94, 1.0, 0.38), 2.8, true)
	draw_arc(Vector2.ZERO, 162.0, -_phase * 0.45, -_phase * 0.45 + PI * 1.25, 48, Color(0.58, 0.36, 1.0, 0.34), 2.6, true)
	draw_arc(Vector2.ZERO, 108.0, _phase * 0.65, _phase * 0.65 + PI * 1.1, 32, Color(0.32, 0.96, 0.88, 0.30), 2.0, true)

func _draw_stage3_new_year_city() -> void:
	var half: float = arena_half_px
	var pulse: float = 0.5 + 0.5 * sin(_phase * 2.0)
	var font: Font = ThemeDB.fallback_font

	# 1. 十字庙会红毯大道（暖朱漆底 + 烫金双边线 + 流动鎏金灯火导引线）
	var ave_w: float = 248.0
	var carpet_fill: Color = Color(0.36, 0.075, 0.085, 0.62)
	var gold_edge: Color = Color(0.98, 0.78, 0.26, 0.52)
	var gold_inner: Color = Color(1.0, 0.84, 0.34, 0.28)
	draw_rect(Rect2(-half + 24.0, -ave_w * 0.5, (half - 24.0) * 2.0, ave_w), carpet_fill, true)
	draw_rect(Rect2(-ave_w * 0.5, -half + 24.0, ave_w, (half - 24.0) * 2.0), carpet_fill, true)
	draw_line(Vector2(-half + 32.0, -ave_w * 0.5), Vector2(half - 32.0, -ave_w * 0.5), gold_edge, 3.0)
	draw_line(Vector2(-half + 32.0, ave_w * 0.5), Vector2(half - 32.0, ave_w * 0.5), gold_edge, 3.0)
	draw_line(Vector2(-ave_w * 0.5, -half + 32.0), Vector2(-ave_w * 0.5, half - 32.0), gold_edge, 3.0)
	draw_line(Vector2(ave_w * 0.5, -half + 32.0), Vector2(ave_w * 0.5, half - 32.0), gold_edge, 3.0)
	draw_line(Vector2(-half + 32.0, -ave_w * 0.42), Vector2(half - 32.0, -ave_w * 0.42), gold_inner, 1.4)
	draw_line(Vector2(-half + 32.0, ave_w * 0.42), Vector2(half - 32.0, ave_w * 0.42), gold_inner, 1.4)

	var dash_off: float = fposmod(_phase * 44.0, 104.0)
	var gx: float = -half + 96.0 + dash_off
	while gx < half - 96.0:
		if absf(gx) > 290.0:
			draw_line(Vector2(gx, 0.0), Vector2(gx + 34.0, 0.0), Color(1.0, 0.80, 0.28, 0.22), 2.4)
			draw_line(Vector2(0.0, gx), Vector2(0.0, gx + 34.0), Color(1.0, 0.80, 0.28, 0.22), 2.4)
		gx += 104.0

	# 2. 中央八角迎春祈福广场 + 菱形鎏金“福”字地徽
	var oct_pts: PackedVector2Array = PackedVector2Array()
	for oi: int in range(8):
		var oa: float = (TAU * float(oi) / 8.0) + PI * 0.125
		oct_pts.append(Vector2.from_angle(oa) * 268.0)
	draw_colored_polygon(oct_pts, Color(0.38, 0.08, 0.095, 0.58))
	var oct_closed: PackedVector2Array = oct_pts.duplicate()
	oct_closed.append(oct_pts[0])
	draw_polyline(oct_closed, Color(1.0, 0.80, 0.28, 0.64 + 0.14 * pulse), 3.4, true)
	draw_arc(Vector2.ZERO, 206.0, _phase * 0.22, _phase * 0.22 + PI * 1.35, 48, Color(1.0, 0.82, 0.30, 0.46), 2.6, true)
	draw_arc(Vector2.ZERO, 206.0, _phase * 0.22 + PI, _phase * 0.22 + PI * 1.75, 32, Color(0.96, 0.30, 0.24, 0.42), 2.4, true)
	# 中心红底金边倒福菱形地砖
	var fu_pts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -76.0),
		Vector2(76.0, 0.0),
		Vector2(0.0, 76.0),
		Vector2(-76.0, 0.0),
	])
	draw_colored_polygon(fu_pts, Color(0.48, 0.08, 0.10, 0.78))
	var fu_border: PackedVector2Array = fu_pts.duplicate()
	fu_border.append(fu_pts[0])
	draw_polyline(fu_border, Color(1.0, 0.84, 0.30, 0.82), 2.8, true)
	draw_string(font, Vector2(-24.0, 15.0), "福", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 44, Color(1.0, 0.88, 0.34, 0.82))
	draw_string(font, Vector2(-108.0, 162.0), "NEW YEAR PLAZA // 2026", HORIZONTAL_ALIGNMENT_CENTER, 216.0, 12, Color(1.0, 0.86, 0.46, 0.56))

	# 3. 四象限赛博庙会灯会庭院（低饱和朱漆亭台 + 暖金灯笼串 + 迎春牌楼顶）
	var fairs: Array[Vector2] = [
		Vector2(-700.0, -640.0),
		Vector2(700.0, -640.0),
		Vector2(-700.0, 640.0),
		Vector2(700.0, 640.0),
	]
	var fair_tags: Array[String] = ["【东市花灯坊】", "【瑞岁炮竹街】", "【锦绣食味巷】", "【醒狮迎春台】"]
	for i: int in range(fairs.size()):
		var c: Vector2 = fairs[i]
		var box: Rect2 = Rect2(c - Vector2(215.0, 128.0), Vector2(430.0, 256.0))
		draw_rect(box, Color(0.14, 0.045, 0.06, 0.62), true)
		draw_rect(box, Color(0.94, 0.72, 0.24, 0.36), false, 2.4)
		# 赛博琉璃檐顶横梁
		draw_rect(Rect2(box.position.x + 18.0, box.position.y + 12.0, box.size.x - 36.0, 14.0), Color(0.36, 0.08, 0.10, 0.76), true)
		draw_line(
			Vector2(box.position.x + 12.0, box.position.y + 12.0),
			Vector2(box.end.x - 12.0, box.position.y + 12.0),
			Color(1.0, 0.82, 0.32, 0.46),
			2.6
		)
		# 四盏暖金红灯笼点缀庭院
		for lx_idx: int in range(4):
			var lx: float = box.position.x + 62.0 + float(lx_idx) * 102.0
			var ly: float = box.position.y + 52.0
			var glow: float = 0.22 + 0.12 * sin(_phase * 2.4 + float(i * 4 + lx_idx))
			draw_circle(Vector2(lx, ly), 22.0, Color(1.0, 0.56, 0.18, glow * 0.55))
			draw_circle(Vector2(lx, ly), 11.0, Color(0.86, 0.18, 0.16, 0.78))
			draw_arc(Vector2(lx, ly), 11.0, 0.0, TAU, 16, Color(1.0, 0.82, 0.30, 0.65), 1.6, true)
		# 庭院地面金色云纹框
		var inner_r: Rect2 = Rect2(c - Vector2(150.0, 12.0), Vector2(300.0, 96.0))
		draw_rect(inner_r, Color(0.22, 0.06, 0.08, 0.44), true)
		draw_rect(inner_r, Color(0.96, 0.74, 0.26, 0.26), false, 1.6)
		draw_string(font, Vector2(c.x - 90.0, c.y + 44.0), fair_tags[i], HORIZONTAL_ALIGNMENT_CENTER, 180.0, 14, Color(1.0, 0.84, 0.42, 0.44))

	# 4. 四周朱漆立柱 + 角落暖金灯池
	for corner: Vector2 in [
		Vector2(-half + 125.0, -half + 125.0),
		Vector2(half - 125.0, -half + 125.0),
		Vector2(-half + 125.0, half - 125.0),
		Vector2(half - 125.0, half - 125.0),
	]:
		draw_circle(corner, 164.0, Color(0.98, 0.48, 0.18, 0.08 + 0.03 * pulse))
		draw_arc(corner, 88.0, 0.0, TAU, 28, Color(1.0, 0.78, 0.28, 0.28), 2.2, true)
	var col_pos: float = -half + 220.0
	while col_pos <= half - 220.0:
		for edge_p: Vector2 in [
			Vector2(col_pos, -half + 18.0),
			Vector2(col_pos, half - 18.0),
			Vector2(-half + 18.0, col_pos),
			Vector2(half - 18.0, col_pos),
		]:
			draw_rect(Rect2(edge_p - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), Color(0.24, 0.05, 0.07, 0.88), true)
			draw_rect(Rect2(edge_p - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), Color(0.98, 0.78, 0.28, 0.42), false, 1.8)
		col_pos += 380.0

func _draw_ambient_motes() -> void:
	var base_col: Color = Color(0.56, 0.46, 1.0, 1.0)
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		base_col = Color(0.24, 0.92, 1.0, 1.0)
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		base_col = Color(1.0, 0.78, 0.28, 1.0)
	for m: Vector4 in _motes:
		var drift_x: float = m.x + sin(_phase * 0.55 + m.w) * 28.0
		var drift_y: float = m.y + cos(_phase * 0.42 + m.w * 1.3) * 24.0
		var a: float = 0.14 + 0.11 * sin(_phase * 1.9 + m.w)
		draw_circle(Vector2(drift_x, drift_y), m.z, Color(base_col.r, base_col.g, base_col.b, a))

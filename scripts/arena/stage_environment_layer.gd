class_name StageEnvironmentLayer
extends Node2D
## 商业级三关主题场景氛围、地表生态与建筑地标层（z_index = -70，位于地板之上、弹幕与角色之下）。
##
## 严守高可读性明度隔离（低饱和/低明度背景生态，绝不抢敌方纯红/品红弹幕视线）：
## - 一关《赛博加班写字楼》：深夜办公大厅荧光导引通道、4 座带双屏显示器/办公椅/盆栽的工位岛、斜射城市霓虹窗光柱、四角落地幕墙柱；
## - 二关《霓虹服务器机房》：纵横液冷光纤总线与流动数据包、8 组带呼吸 LED 状态灯阵的机柜冷通道、黑黄警戒条纹通道、中央量子核心基座；
## - 三关《奶龙热带雨林秘境》：中央苔藓黄金图腾石坛与四角火炬柱、溪流荷叶与睡莲、原木踏步小桥、54 组龟背竹/蕨类/扶桑花/荧光蘑菇/古树桩、四周密实雨林树冠墙与漫天萤火虫。

const LAYER_Z_INDEX: int = -70
const AMBIENT_MOTE_COUNT: int = 52
const RAINFOREST_PROP_COUNT: int = 54
const STAGE3_MAP_PNG_PATH: String = "res://assets/art/bg_stage3_nailong_arena.png"
const STAGE3_MAP_JPG_PATH: String = "res://assets/art/bg_stage3_nailong_arena.jpg"
const STAGE3_MAP_WEBP_PATH: String = "res://assets/art/bg_stage3_nailong_arena.webp"

static var _stage3_map_tex_cache: Texture2D = null
static var _stage3_map_lookup_done: bool = false

enum _JunglePropKind {
	MONSTERA = 0,
	FERN_CLUSTER = 1,
	HIBISCUS_BUSH = 2,
	GLOW_MUSHROOMS = 3,
	MOSS_STUMP = 4,
}

class _JungleProp extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var kind: _JunglePropKind = _JunglePropKind.MONSTERA
	var scale_f: float = 1.0
	var angle: float = 0.0
	var seed_f: float = 0.0
	var accent: Color = Color(1.0, 0.42, 0.34, 1.0)

class _CanopyTree extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 100.0
	var shade: float = 0.0
	var palm_angle: float = 0.0
	var has_palm: bool = false
	var seed_f: float = 0.0

var arena_half_px: float = 1400.0
var _phase: float = 0.0
var _motes: Array[Vector4] = [] # (x, y, radius, seed)
var _jungle_props: Array[_JungleProp] = []
var _lily_pads: Array[Vector4] = [] # (x, y, radius, angle)
var _border_canopy: Array[_CanopyTree] = []

func _ready() -> void:
	z_index = LAYER_Z_INDEX
	_init_motes()
	_init_rainforest_ecology()
	call_deferred(&"_apply_stage3_map_to_floor")
	queue_redraw()

func reset_visuals() -> void:
	_phase = 0.0
	_apply_stage3_map_to_floor()
	queue_redraw()

## 加载第三关《奶龙热带雨林秘境》高清手绘俯视竞技场地图（支持 png/jpg/webp 零代码直读替换）。
static func get_stage3_rainforest_map_texture(force_reload: bool = false) -> Texture2D:
	if _stage3_map_lookup_done and not force_reload:
		return _stage3_map_tex_cache
	_stage3_map_lookup_done = true
	_stage3_map_tex_cache = null
	for candidate_path: String in [STAGE3_MAP_PNG_PATH, STAGE3_MAP_JPG_PATH, STAGE3_MAP_WEBP_PATH]:
		if ResourceLoader.exists(candidate_path):
			var loaded_res: Resource = ResourceLoader.load(candidate_path)
			if loaded_res is Texture2D:
				_stage3_map_tex_cache = loaded_res as Texture2D
				return _stage3_map_tex_cache
		var abs_img: String = ProjectSettings.globalize_path(candidate_path)
		if FileAccess.file_exists(abs_img):
			var disk_img: Image = Image.load_from_file(abs_img)
			if disk_img != null and not disk_img.is_empty():
				_stage3_map_tex_cache = ImageTexture.create_from_image(disk_img)
				return _stage3_map_tex_cache
	return null

func _apply_stage3_map_to_floor() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	var rf: ColorRect = p.get_node_or_null("RainforestFloorRect") as ColorRect
	if rf == null or not (rf.material is ShaderMaterial):
		return
	var mat: ShaderMaterial = rf.material as ShaderMaterial
	var map_tex: Texture2D = get_stage3_rainforest_map_texture()
	if map_tex != null:
		mat.set_shader_parameter(&"map_tex", map_tex)
		mat.set_shader_parameter(&"use_map_tex", true)
	else:
		mat.set_shader_parameter(&"use_map_tex", false)

func get_rainforest_prop_count() -> int:
	return _jungle_props.size()

func get_border_canopy_count() -> int:
	return _border_canopy.size()

## 与 stage_rainforest_floor.gdshader 严格一致的雨林溪流中心线 Y 坐标函数。
static func sample_rainforest_river_y(world_x: float) -> float:
	return world_x * 0.38 + sin(world_x * 0.0026 + 0.6) * 290.0 + cos(world_x * 0.0062) * 58.0 + 245.0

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
	var span: float = maxf(arena_half_px - 90.0, 400.0)
	for _i: int in range(AMBIENT_MOTE_COUNT):
		_motes.append(Vector4(
			rng.randf_range(-span, span),
			rng.randf_range(-span, span),
			rng.randf_range(2.2, 5.2),
			rng.randf_range(0.0, TAU)
		))

func _init_rainforest_ecology() -> void:
	_jungle_props.clear()
	_lily_pads.clear()
	_border_canopy.clear()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260303
	var limit: float = maxf(arena_half_px - 150.0, 420.0)

	# 1. 沿雨林溪流排布 16 片荷叶（避开中央石坛）
	for i: int in range(18):
		var wx: float = lerpf(-limit + 60.0, limit - 60.0, float(i) / 17.0) + rng.randf_range(-28.0, 28.0)
		var wy: float = sample_rainforest_river_y(wx) + rng.randf_range(-34.0, 34.0)
		if absf(wy) > limit:
			continue
		if Vector2(wx, wy).length() < 340.0:
			continue
		_lily_pads.append(Vector4(wx, wy, rng.randf_range(16.0, 28.0), rng.randf_range(0.0, TAU)))

	# 2. 散布 54 组多层热带植物（避开中央石坛与溪流主河道）
	var flower_palette: Array[Color] = [
		Color(1.0, 0.36, 0.42, 0.92),
		Color(1.0, 0.66, 0.18, 0.92),
		Color(1.0, 0.44, 0.74, 0.90),
		Color(1.0, 0.88, 0.24, 0.92),
	]
	var attempts: int = 0
	while _jungle_props.size() < RAINFOREST_PROP_COUNT and attempts < 400:
		attempts += 1
		var p: Vector2 = Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
		if p.length() < 365.0:
			continue
		var river_y: float = sample_rainforest_river_y(p.x)
		if absf(p.y - river_y) < 115.0:
			continue
		var too_close: bool = false
		for existing: _JungleProp in _jungle_props:
			if existing.pos.distance_squared_to(p) < 165.0 * 165.0:
				too_close = true
				break
		if too_close:
			continue
		var jp: _JungleProp = _JungleProp.new()
		jp.pos = p
		var roll: float = rng.randf()
		if roll < 0.32:
			jp.kind = _JunglePropKind.MONSTERA
		elif roll < 0.60:
			jp.kind = _JunglePropKind.FERN_CLUSTER
		elif roll < 0.78:
			jp.kind = _JunglePropKind.HIBISCUS_BUSH
		elif roll < 0.90:
			jp.kind = _JunglePropKind.GLOW_MUSHROOMS
		else:
			jp.kind = _JunglePropKind.MOSS_STUMP
		jp.scale_f = rng.randf_range(0.85, 1.32)
		jp.angle = rng.randf_range(0.0, TAU)
		jp.seed_f = rng.randf_range(0.0, TAU)
		jp.accent = flower_palette[rng.randi_range(0, flower_palette.size() - 1)]
		_jungle_props.append(jp)

	# 3. 沿竞技场四边 ±1400px 生成茂密的热带雨林边界树冠墙
	var step: float = 115.0
	var half: float = arena_half_px
	var count_per_side: int = int(ceilf((half * 2.0) / step))
	for side: int in range(4):
		for i: int in range(count_per_side + 1):
			var u: float = lerpf(-half, half, float(i) / float(count_per_side))
			var tpos: Vector2 = Vector2.ZERO
			var inward_ang: float = 0.0
			match side:
				0:
					tpos = Vector2(u, -half + rng.randf_range(-18.0, 26.0))
					inward_ang = PI * 0.5
				1:
					tpos = Vector2(u, half + rng.randf_range(-26.0, 18.0))
					inward_ang = -PI * 0.5
				2:
					tpos = Vector2(-half + rng.randf_range(-18.0, 26.0), u)
					inward_ang = 0.0
				3:
					tpos = Vector2(half + rng.randf_range(-26.0, 18.0), u)
					inward_ang = PI
			var tree: _CanopyTree = _CanopyTree.new()
			tree.pos = tpos
			tree.radius = rng.randf_range(74.0, 118.0)
			tree.shade = rng.randf()
			tree.has_palm = (i % 3 == 0)
			tree.palm_angle = inward_ang + rng.randf_range(-0.45, 0.45)
			tree.seed_f = rng.randf_range(0.0, TAU)
			_border_canopy.append(tree)

func _draw() -> void:
	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_draw_stage2_server_room()
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			_draw_stage3_rainforest_ruins()
		_:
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
		# 办公区深靛地毯底面
		draw_rect(bay_rect, Color(0.08, 0.06, 0.15, 0.64), true)
		draw_rect(bay_rect, Color(0.56, 0.32, 0.90, 0.36), false, 2.4)
		# 工位隔板中脊
		draw_line(Vector2(c.x - 196.0, c.y), Vector2(c.x + 196.0, c.y), Color(0.36, 0.68, 0.96, 0.32), 4.0)
		for row: int in range(2):
			for col: int in range(3):
				var dx: float = c.x - 140.0 + float(col) * 140.0
				var dy: float = c.y - 52.0 + float(row) * 104.0
				# 办公桌与桌面投影
				draw_rect(Rect2(dx - 46.0, dy - 18.0, 92.0, 36.0), Color(0.14, 0.12, 0.24, 0.80), true)
				draw_rect(Rect2(dx - 46.0, dy - 18.0, 92.0, 36.0), Color(0.32, 0.72, 0.96, 0.28), false, 1.5)
				# 发光双联显示器
				var glow_a: float = 0.24 + 0.10 * sin(_phase * 2.3 + float(i * 3 + row + col))
				var mon_col: Color = Color(0.28, 0.90, 1.0, glow_a) if ((col + row) % 2 == 0) else Color(0.95, 0.36, 0.74, glow_a)
				draw_rect(Rect2(dx - 30.0, dy - 6.0, 26.0, 8.0), mon_col, true)
				draw_rect(Rect2(dx + 4.0, dy - 6.0, 26.0, 8.0), mon_col, true)
				# 办公椅背
				var chair_y: float = dy - 30.0 if row == 0 else dy + 30.0
				draw_circle(Vector2(dx, chair_y), 11.0, Color(0.18, 0.16, 0.28, 0.78))
				draw_arc(Vector2(dx, chair_y), 11.0, 0.0, TAU, 16, Color(0.44, 0.42, 0.62, 0.42), 1.4, true)
		# 工位岛四角点缀办公室小盆栽（低饱和暗绿）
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
		# 黑黄工业警示底边条
		for st: int in range(8):
			var sx: float = rect.position.x + 8.0 + float(st) * 30.0
			draw_rect(Rect2(sx, rect.end.y - 8.0, 14.0, 5.0), Color(0.96, 0.76, 0.16, 0.28), true)
		for s: int in range(5):
			var sy: float = rect.position.y + 16.0 + float(s) * 18.0
			draw_line(Vector2(rect.position.x + 14.0, sy), Vector2(rect.end.x - 44.0, sy), Color(0.12, 0.56, 0.76, 0.26 + 0.10 * breath), 3.0)
			# 右侧服务器 LED 状态灯
			var blink: float = 0.35 + 0.65 * absf(sin(_phase * 3.8 + float(r_idx * 5 + s)))
			var led_col: Color = Color(0.24, 0.96, 0.82, 0.55 * blink) if ((s + r_idx) % 3 != 0) else Color(1.0, 0.42, 0.24, 0.55 * blink)
			draw_circle(Vector2(rect.end.x - 24.0, sy), 3.4, led_col)
			draw_circle(Vector2(rect.end.x - 14.0, sy), 2.6, Color(0.24, 0.88, 1.0, 0.40))

	# 3. 中央量子核心多层算法基座
	draw_circle(Vector2.ZERO, 232.0, Color(0.05, 0.22, 0.34, 0.24))
	draw_arc(Vector2.ZERO, 228.0, 0.0, TAU, 64, Color(0.24, 0.94, 1.0, 0.38), 2.8, true)
	draw_arc(Vector2.ZERO, 162.0, -_phase * 0.45, -_phase * 0.45 + PI * 1.25, 48, Color(0.58, 0.36, 1.0, 0.34), 2.6, true)
	draw_arc(Vector2.ZERO, 108.0, _phase * 0.65, _phase * 0.65 + PI * 1.1, 32, Color(0.32, 0.96, 0.88, 0.30), 2.0, true)

func _draw_stage3_rainforest_ruins() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_phase * 2.4)
	# 当高清手绘热带雨林竞技场地图已加载时，保留精美手绘地貌，仅叠加轻盈动态金纹与护城水环呼吸微光
	if get_stage3_rainforest_map_texture() != null:
		draw_arc(Vector2.ZERO, 248.0, _phase * 0.12, _phase * 0.12 + PI * 1.35, 56, Color(1.0, 0.84, 0.34, 0.16 + 0.06 * pulse), 2.4, true)
		draw_arc(Vector2.ZERO, 336.0, -_phase * 0.09, -_phase * 0.09 + PI * 1.25, 64, Color(0.32, 0.92, 0.88, 0.12 + 0.05 * pulse), 2.0, true)
		return
	var wind: float = sin(_phase * 1.45)

	# 1. 中央古老热带黄金图腾石坛（刻纹金环 + 4 座暖金雨林石火炬柱 + 爬藤）
	draw_arc(Vector2.ZERO, 304.0, 0.0, TAU, 72, Color(0.86, 0.72, 0.28, 0.28 + 0.08 * pulse), 3.4, true)
	draw_arc(Vector2.ZERO, 226.0, _phase * 0.14, _phase * 0.14 + PI * 1.65, 56, Color(0.24, 0.78, 0.48, 0.28), 2.4, true)
	draw_arc(Vector2.ZERO, 150.0, -_phase * 0.20, -_phase * 0.20 + PI * 1.4, 44, Color(0.95, 0.78, 0.26, 0.30), 2.2, true)
	# 古老太阳图腾放射纹
	for r_i: int in range(12):
		var a: float = float(r_i) * (TAU / 12.0)
		var p_in: Vector2 = Vector2.from_angle(a) * 158.0
		var p_out: Vector2 = Vector2.from_angle(a) * 214.0
		draw_line(p_in, p_out, Color(0.88, 0.74, 0.28, 0.20), 2.2)

	# 4 座雨林图腾石火炬柱（微弱暖金火光摇曳）
	for t_i: int in range(4):
		var ang: float = float(t_i) * (PI * 0.5) + PI * 0.25
		var tpos: Vector2 = Vector2.from_angle(ang) * 308.0
		var flicker: float = 0.82 + 0.18 * sin(_phase * 6.2 + float(t_i) * 1.7)
		draw_circle(tpos, 52.0 * flicker, Color(1.0, 0.72, 0.20, 0.10))
		draw_circle(tpos, 26.0, Color(0.14, 0.16, 0.13, 0.88))
		draw_arc(tpos, 26.0, 0.0, TAU, 24, Color(0.24, 0.46, 0.26, 0.72), 2.6, true)
		draw_circle(tpos, 11.0 * flicker, Color(1.0, 0.76, 0.22, 0.56))
		draw_circle(tpos, 5.5, Color(1.0, 0.94, 0.58, 0.76))

	# 2. 跨溪原木踏步小桥（位于左右溪流要道，视觉引导自然通畅）
	for bx: float in [-560.0, 560.0]:
		var by: float = sample_rainforest_river_y(bx)
		_draw_jungle_wood_bridge(Vector2(bx, by), 0.36)

	# 3. 漂浮在碧蓝雨林溪流上的荷叶与粉白睡莲
	for lp: Vector4 in _lily_pads:
		var pos: Vector2 = Vector2(lp.x, lp.y) + Vector2(sin(_phase * 1.2 + lp.w) * 3.0, cos(_phase * 1.0 + lp.w) * 2.5)
		var r: float = lp.z
		var notch_ang: float = lp.w + sin(_phase * 0.7 + lp.w) * 0.12
		_draw_lily_pad(pos, r, notch_ang, int(lp.x + lp.y) % 3 == 0)

	# 4. 林间 54 组多层热带植被（龟背竹 / 蕨类 / 扶桑花 / 发光蘑菇 / 古树桩）
	for jp: _JungleProp in _jungle_props:
		var local_sway: float = sin(_phase * 1.55 + jp.seed_f) * 0.075
		match jp.kind:
			_JunglePropKind.MONSTERA:
				_draw_monstera_cluster(jp.pos, jp.scale_f, jp.angle + local_sway)
			_JunglePropKind.FERN_CLUSTER:
				_draw_fern_cluster(jp.pos, jp.scale_f, jp.angle + local_sway * 1.3)
			_JunglePropKind.HIBISCUS_BUSH:
				_draw_hibiscus_bush(jp.pos, jp.scale_f, jp.angle + local_sway, jp.accent)
			_JunglePropKind.GLOW_MUSHROOMS:
				_draw_glow_mushrooms(jp.pos, jp.scale_f, jp.seed_f)
			_JunglePropKind.MOSS_STUMP:
				_draw_moss_stump(jp.pos, jp.scale_f, jp.angle)

	# 5. 斜射林间柔和阳光光柱（极低透明暖金绿丁达尔感）
	for s_i: int in range(4):
		var sx: float = -820.0 + float(s_i) * 560.0 + wind * 24.0
		var sun_beam: PackedVector2Array = PackedVector2Array([
			Vector2(sx, -arena_half_px),
			Vector2(sx + 165.0, -arena_half_px),
			Vector2(sx - 260.0, arena_half_px),
			Vector2(sx - 425.0, arena_half_px),
		])
		draw_colored_polygon(sun_beam, Color(0.86, 1.0, 0.48, 0.022 + 0.008 * sin(_phase * 1.1 + float(s_i))))

	# 6. 地图四周密实热带雨林边界树冠墙（彻底告别硬框，沉浸式丛林密林边界）
	for tree: _CanopyTree in _border_canopy:
		var sway_off: Vector2 = Vector2(sin(_phase * 1.35 + tree.seed_f) * 4.5, cos(_phase * 1.1 + tree.seed_f) * 3.0)
		var p: Vector2 = tree.pos + sway_off
		var dark_c: Color = Color(0.03, 0.11, 0.06, 0.94)
		var mid_c: Color = Color(0.06 + tree.shade * 0.04, 0.21 + tree.shade * 0.08, 0.10 + tree.shade * 0.03, 0.90)
		var hi_c: Color = Color(0.12 + tree.shade * 0.05, 0.34 + tree.shade * 0.08, 0.14, 0.62)
		draw_circle(p + Vector2(8.0, 12.0), tree.radius * 1.06, Color(0.01, 0.04, 0.02, 0.58))
		draw_circle(p, tree.radius, dark_c)
		draw_circle(p + Vector2(-8.0, -8.0), tree.radius * 0.78, mid_c)
		draw_circle(p + Vector2(-16.0, -16.0), tree.radius * 0.46, hi_c)
		if tree.has_palm:
			var f_sway: float = sin(_phase * 1.9 + tree.seed_f) * 0.08
			for k: int in range(-1, 2):
				_draw_ground_palm_frond(p, tree.palm_angle + float(k) * 0.52 + f_sway, tree.radius * 1.32)

func _draw_jungle_wood_bridge(center: Vector2, rot: float) -> void:
	var dir: Vector2 = Vector2.from_angle(rot + PI * 0.5)
	var perp: Vector2 = Vector2.from_angle(rot)
	# 7 根粗原木踏板横跨溪流
	for i: int in range(-3, 4):
		var plank_c: Vector2 = center + dir * (float(i) * 24.0)
		var pts: PackedVector2Array = PackedVector2Array([
			plank_c - perp * 52.0 - dir * 8.5,
			plank_c + perp * 52.0 - dir * 8.5,
			plank_c + perp * 52.0 + dir * 8.5,
			plank_c - perp * 52.0 + dir * 8.5,
		])
		draw_colored_polygon(pts, Color(0.24, 0.16, 0.09, 0.88))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.10, 0.07, 0.04, 0.85), 1.8, true)
	# 两侧麻绳栏杆线
	draw_line(center - perp * 44.0 - dir * 82.0, center - perp * 44.0 + dir * 82.0, Color(0.38, 0.28, 0.16, 0.78), 3.0)
	draw_line(center + perp * 44.0 - dir * 82.0, center + perp * 44.0 + dir * 82.0, Color(0.38, 0.28, 0.16, 0.78), 3.0)

func _draw_lily_pad(center: Vector2, r: float, notch_ang: float, has_lotus: bool) -> void:
	draw_circle(center + Vector2(2.0, 4.0), r, Color(0.02, 0.08, 0.09, 0.36))
	var pts: PackedVector2Array = PackedVector2Array([center])
	var steps: int = 18
	for s: int in range(steps + 1):
		var a: float = notch_ang + 0.32 + (TAU - 0.64) * (float(s) / float(steps))
		pts.append(center + Vector2.from_angle(a) * r)
	draw_colored_polygon(pts, Color(0.11, 0.34, 0.19, 0.86))
	draw_arc(center, r * 0.94, notch_ang + 0.34, notch_ang + TAU - 0.34, 18, Color(0.22, 0.54, 0.28, 0.65), 1.6, true)
	if has_lotus:
		for k: int in range(6):
			var fa: float = notch_ang + float(k) * (TAU / 6.0)
			var tip: Vector2 = center + Vector2.from_angle(fa) * (r * 0.46)
			draw_line(center, tip, Color(1.0, 0.68, 0.82, 0.88), 4.2, true)
		draw_circle(center, 3.8, Color(1.0, 0.88, 0.30, 0.94))

func _draw_monstera_cluster(center: Vector2, s: float, base_ang: float) -> void:
	draw_circle(center + Vector2(5.0, 7.0), 38.0 * s, Color(0.01, 0.05, 0.03, 0.36))
	# 非对称 5 叶错落龟背竹丛（自然大小层次 + 翠绿亮边 + 叶脉高光，告别十字对称感）
	var offsets: Array[float] = [0.0, 1.18, 2.52, 3.85, 5.10]
	var scales: Array[float] = [1.12, 0.92, 1.04, 0.86, 0.96]
	for i: int in range(5):
		var a: float = base_ang + offsets[i]
		var ls: float = s * scales[i]
		var d: Vector2 = Vector2.from_angle(a)
		var p: Vector2 = Vector2(-d.y, d.x)
		var leaf_c: Vector2 = center + d * (23.0 * ls)
		var leaf_pts: PackedVector2Array = PackedVector2Array([
			center + d * (3.0 * ls),
			leaf_c - p * (17.0 * ls) - d * (3.0 * ls),
			leaf_c - p * (13.0 * ls) + d * (14.0 * ls),
			leaf_c + d * (25.0 * ls),
			leaf_c + p * (13.0 * ls) + d * (14.0 * ls),
			leaf_c + p * (17.0 * ls) - d * (3.0 * ls),
		])
		var col: Color = Color(0.08, 0.30, 0.15, 0.88) if (i % 2 == 0) else Color(0.12, 0.38, 0.18, 0.88)
		draw_colored_polygon(leaf_pts, col)
		draw_polyline(PackedVector2Array([leaf_pts[0], leaf_pts[1], leaf_pts[2], leaf_pts[3], leaf_pts[4], leaf_pts[5], leaf_pts[0]]), Color(0.03, 0.12, 0.06, 0.72), 1.6, true)
		draw_line(center + d * (4.0 * ls), leaf_c + d * (21.0 * ls), Color(0.28, 0.58, 0.24, 0.62), 1.8, true)
		draw_line(leaf_c - p * (14.0 * ls), leaf_c - p * (5.0 * ls), Color(0.04, 0.13, 0.08, 0.68), 2.0)
		draw_line(leaf_c + p * (14.0 * ls), leaf_c + p * (5.0 * ls), Color(0.04, 0.13, 0.08, 0.68), 2.0)

func _draw_fern_cluster(center: Vector2, s: float, base_ang: float) -> void:
	draw_circle(center + Vector2(3.0, 5.0), 26.0 * s, Color(0.01, 0.05, 0.03, 0.36))
	for i: int in range(6):
		var a: float = base_ang + float(i) * (TAU / 6.0)
		var d: Vector2 = Vector2.from_angle(a)
		var p: Vector2 = Vector2(-d.y, d.x)
		var tip: Vector2 = center + d * (36.0 * s)
		var pts: PackedVector2Array = PackedVector2Array([
			center,
			center + d * (16.0 * s) - p * (9.5 * s),
			tip,
			center + d * (16.0 * s) + p * (9.5 * s),
		])
		draw_colored_polygon(pts, Color(0.09, 0.29, 0.14, 0.82) if (i % 2 == 0) else Color(0.13, 0.36, 0.17, 0.80))
		draw_line(center, tip, Color(0.24, 0.54, 0.22, 0.52), 1.5, true)
	draw_circle(center, 6.0 * s, Color(0.05, 0.16, 0.09, 0.88))

func _draw_hibiscus_bush(center: Vector2, s: float, base_ang: float, flower_col: Color) -> void:
	_draw_fern_cluster(center, s * 0.92, base_ang)
	# 点缀 2 朵盛开的热带扶桑花
	for f_idx: int in range(2):
		var fpos: Vector2 = center + Vector2.from_angle(base_ang + float(f_idx) * 2.5) * (12.0 * s)
		for k: int in range(5):
			var pa: float = base_ang + float(k) * (TAU / 5.0)
			draw_circle(fpos + Vector2.from_angle(pa) * (5.8 * s), 4.6 * s, Color(flower_col.r, flower_col.g, flower_col.b, 0.78))
		draw_circle(fpos, 3.2 * s, Color(1.0, 0.90, 0.32, 0.92))

func _draw_glow_mushrooms(center: Vector2, s: float, seed_f: float) -> void:
	var glow: float = 0.62 + 0.38 * sin(_phase * 2.8 + seed_f)
	draw_circle(center, 34.0 * s, Color(0.24, 0.92, 0.72, 0.11 * glow))
	var offsets: Array[Vector2] = [Vector2(-10.0, 4.0), Vector2(8.0, -5.0), Vector2(2.0, 10.0)]
	var radii: Array[float] = [10.5, 8.2, 6.8]
	for i: int in range(3):
		var mp: Vector2 = center + offsets[i] * s
		var mr: float = radii[i] * s
		draw_circle(mp + Vector2(1.5, 3.0), mr, Color(0.02, 0.05, 0.04, 0.45))
		draw_circle(mp, mr, Color(0.14, 0.62, 0.56, 0.85))
		draw_arc(mp, mr, 0.0, TAU, 16, Color(0.42, 0.98, 0.86, 0.75 * glow), 1.6, true)
		draw_circle(mp + Vector2(-mr * 0.25, -mr * 0.2), mr * 0.25, Color(0.84, 1.0, 0.94, 0.82 * glow))

func _draw_moss_stump(center: Vector2, s: float, ang: float) -> void:
	var r: float = 22.0 * s
	draw_circle(center + Vector2(4.0, 6.0), r * 1.15, Color(0.02, 0.05, 0.03, 0.50))
	draw_circle(center, r, Color(0.20, 0.14, 0.09, 0.92))
	draw_circle(center, r * 0.78, Color(0.29, 0.21, 0.13, 0.90))
	draw_arc(center, r * 0.52, 0.0, TAU, 18, Color(0.18, 0.12, 0.08, 0.65), 1.5, true)
	draw_arc(center, r * 0.26, 0.0, TAU, 14, Color(0.18, 0.12, 0.08, 0.65), 1.2, true)
	# 边缘青苔贴片与嫩芽
	var mp: Vector2 = center + Vector2.from_angle(ang) * (r * 0.72)
	draw_circle(mp, r * 0.44, Color(0.12, 0.36, 0.17, 0.84))

func _draw_ground_palm_frond(origin: Vector2, ang: float, length_px: float) -> void:
	var dir: Vector2 = Vector2.from_angle(ang)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var tip: Vector2 = origin + dir * length_px
	draw_line(origin, tip, Color(0.08, 0.26, 0.11, 0.86), 4.0, true)
	for k: int in range(1, 7):
		var u: float = float(k) / 7.0
		var base_p: Vector2 = origin.lerp(tip, u)
		var leaf_w: float = sin(u * PI) * length_px * 0.30
		var sweep: Vector2 = dir * (length_px * 0.11)
		draw_line(base_p, base_p + perp * leaf_w + sweep, Color(0.10, 0.32, 0.14, 0.82), 5.5, true)
		draw_line(base_p, base_p - perp * leaf_w + sweep, Color(0.08, 0.28, 0.12, 0.82), 5.5, true)

func _draw_ambient_motes() -> void:
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NAILONG_ARENA:
		# 热带雨林暖金与碧绿萤火虫群（柔和呼吸荧光）
		for i: int in range(_motes.size()):
			var m: Vector4 = _motes[i]
			var drift_x: float = m.x + sin(_phase * 0.68 + m.w) * 38.0
			var drift_y: float = m.y + cos(_phase * 0.52 + m.w * 1.4) * 32.0
			var blink: float = pow(0.5 + 0.5 * sin(_phase * 2.4 + m.w * 2.1), 1.6)
			var is_gold: bool = (i % 3 != 0)
			var halo_c: Color = Color(0.98, 0.86, 0.26, 0.14 * blink) if is_gold else Color(0.34, 0.96, 0.62, 0.13 * blink)
			var core_c: Color = Color(1.0, 0.96, 0.56, 0.58 * blink) if is_gold else Color(0.58, 1.0, 0.78, 0.52 * blink)
			draw_circle(Vector2(drift_x, drift_y), m.z * 2.4, halo_c)
			draw_circle(Vector2(drift_x, drift_y), m.z * 0.72, core_c)
		return

	var base_col: Color = Color(0.56, 0.46, 1.0, 1.0)
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		base_col = Color(0.24, 0.92, 1.0, 1.0)
	for m: Vector4 in _motes:
		var drift_x: float = m.x + sin(_phase * 0.55 + m.w) * 28.0
		var drift_y: float = m.y + cos(_phase * 0.42 + m.w * 1.3) * 24.0
		var a: float = 0.14 + 0.11 * sin(_phase * 1.9 + m.w)
		draw_circle(Vector2(drift_x, drift_y), m.z, Color(base_col.r, base_col.g, base_col.b, a))

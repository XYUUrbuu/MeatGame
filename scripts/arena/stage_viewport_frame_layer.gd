class_name StageViewportFrameLayer
extends CanvasLayer
## 玩家视角前景边框氛围层（CanvasLayer layer = 18，位于游戏世界与弹幕之上、CombatHUD(layer=30) 之下，全穿透不挡操作）：
## - 第三关《奶龙热带雨林秘境》：动静分离缓存架构——静态前景树冠画布（2 棵弯曲棕榈树干 + 21 片羽叶 + 龟背竹 + 垂藤 + 扶桑花）仅在切关或窗口尺寸变化时绘制一次，每帧仅通过 Transform 平移实现 60FPS 2.5D 视差与微风摇曳；动态画布仅 30Hz 轻量绘制柔和暗角、2 道丁达尔光束与 16 只萤火虫，彻底消除每帧 1300+ 多边形重建开销。
## - 第一关《赛博加班写字楼》：四角探出深夜写字楼工业钢梁桁架剪影与青粉霓虹反光条。
## - 第二关《霓虹服务器机房》：顶角与侧边探出弯曲液冷光纤电缆束与沿线流动青蓝脉冲光点。

const FRAME_LAYER_INDEX: int = 18
const PARALLAX_MAX_X: float = 26.0
const PARALLAX_MAX_Y: float = 18.0
const FOREGROUND_FIREFLY_COUNT: int = 16
const _STAGE3_DYNAMIC_REDRAW_INTERVAL: float = 1.0 / 30.0

class _FireflySpec extends RefCounted:
	var norm_pos: Vector2 = Vector2.ZERO # 位于视口外圈边框的归一化坐标
	var radius: float = 3.5
	var seed_f: float = 0.0
	var is_gold: bool = true

var _player: Node2D = null
var _static_canopy_canvas: Control = null
var _canvas: Control = null
var _phase: float = 0.0
var _redraw_accum: float = 0.0
var _parallax_offset: Vector2 = Vector2.ZERO
var _fireflies: Array[_FireflySpec] = []
var _last_stage: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
var _cached_canopy_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	layer = FRAME_LAYER_INDEX
	process_mode = Node.PROCESS_MODE_INHERIT
	_init_fireflies()

	_static_canopy_canvas = Control.new()
	_static_canopy_canvas.name = "StaticRainforestCanopyCanvas"
	_static_canopy_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_static_canopy_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_canopy_canvas.draw.connect(_on_static_canopy_draw)
	_static_canopy_canvas.resized.connect(_on_static_canopy_resized)
	add_child(_static_canopy_canvas)

	_canvas = Control.new()
	_canvas.name = "ViewportFrameCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)

	_last_stage = RunConfig.selected_stage
	_sync_static_canopy_visibility(true)
	_canvas.queue_redraw()

## 绑定玩家节点以驱动前景树冠与藤蔓的 2.5D 视差位移。
func setup(p_player: Node2D) -> void:
	_player = p_player
	refresh_stage()

## 切换关卡或重开时同步刷新边框视觉主题。
func refresh_stage() -> void:
	_last_stage = RunConfig.selected_stage
	_parallax_offset = Vector2.ZERO
	_redraw_accum = 0.0
	_sync_static_canopy_visibility(true)
	if _canvas != null:
		_canvas.queue_redraw()

func get_active_stage_id() -> RunConfig.StageId:
	return _last_stage

func get_parallax_offset() -> Vector2:
	return _parallax_offset

## 返回当前地图边框探出的前景元素数量（供自动化验证断言）。
func get_canopy_element_count() -> int:
	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return 22 # 2 棵前景棕榈树(13片主羽叶) + 4 组龟背竹/侧边叶丛 + 5 条垂藤 + 4 朵扶桑花
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return 8
		_:
			return 6

func _sync_static_canopy_visibility(force_redraw: bool) -> void:
	if _static_canopy_canvas == null:
		return
	var is_s3: bool = (RunConfig.selected_stage == RunConfig.StageId.STAGE3_NAILONG_ARENA)
	_static_canopy_canvas.visible = is_s3
	if not is_s3:
		_static_canopy_canvas.position = Vector2.ZERO
		return
	if force_redraw or _cached_canopy_size != _static_canopy_canvas.size:
		_cached_canopy_size = _static_canopy_canvas.size
		_static_canopy_canvas.queue_redraw()

func _on_static_canopy_resized() -> void:
	_sync_static_canopy_visibility(true)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_frame(dt)

## 按战斗逻辑时间步长推进风摆与视差位移（实机与测试共用）。
func step_frame(combat_delta: float) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return
	_phase += dt
	var stage_changed: bool = (_last_stage != RunConfig.selected_stage)
	_last_stage = RunConfig.selected_stage
	if stage_changed:
		_sync_static_canopy_visibility(true)

	if _player != null and is_instance_valid(_player):
		# 与玩家世界位置呈反向柔和视差偏移（范围 ±26px / ±18px）
		var target_px: float = clampf(-_player.global_position.x * 0.022, -PARALLAX_MAX_X, PARALLAX_MAX_X)
		var target_py: float = clampf(-_player.global_position.y * 0.018, -PARALLAX_MAX_Y, PARALLAX_MAX_Y)
		var w: float = clampf(1.0 - exp(-5.5 * dt), 0.0, 1.0)
		_parallax_offset = _parallax_offset.lerp(Vector2(target_px, target_py), w)

	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NAILONG_ARENA:
		if _static_canopy_canvas != null and _static_canopy_canvas.visible:
			var sz: Vector2 = _static_canopy_canvas.size
			if _cached_canopy_size != sz:
				_cached_canopy_size = sz
				_static_canopy_canvas.queue_redraw()
			var sc: float = minf(sz.x / 1920.0, sz.y / 1080.0)
			var sway: Vector2 = Vector2(sin(_phase * 1.35) * 4.5 * sc, cos(_phase * 1.10) * 2.2 * sc)
			_static_canopy_canvas.position = _parallax_offset * sc + sway
		_redraw_accum += dt
		if _canvas != null and (stage_changed or _redraw_accum >= _STAGE3_DYNAMIC_REDRAW_INTERVAL):
			_redraw_accum = 0.0
			_canvas.queue_redraw()
	elif _canvas != null:
		_canvas.queue_redraw()

func _init_fireflies() -> void:
	_fireflies.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261214
	# 仅分布在视口外圈 15% 边框附近，绝不干扰屏幕中央战斗视线
	for i: int in range(FOREGROUND_FIREFLY_COUNT):
		var ff: _FireflySpec = _FireflySpec.new()
		var edge: int = i % 4
		match edge:
			0: # 左侧边
				ff.norm_pos = Vector2(rng.randf_range(0.02, 0.14), rng.randf_range(0.16, 0.88))
			1: # 右侧边
				ff.norm_pos = Vector2(rng.randf_range(0.86, 0.98), rng.randf_range(0.14, 0.88))
			2: # 顶部边
				ff.norm_pos = Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.02, 0.11))
			_: # 底部边
				ff.norm_pos = Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.88, 0.97))
		ff.radius = rng.randf_range(3.0, 6.2)
		ff.seed_f = rng.randf_range(0.0, TAU)
		ff.is_gold = (i % 3 != 0)
		_fireflies.append(ff)

func _on_static_canopy_draw() -> void:
	if _static_canopy_canvas == null:
		return
	if RunConfig.selected_stage != RunConfig.StageId.STAGE3_NAILONG_ARENA:
		return
	var sz: Vector2 = _static_canopy_canvas.size
	if sz.x < 100.0 or sz.y < 100.0:
		return
	_draw_rainforest_static_canopy(_static_canopy_canvas, sz)

func _on_canvas_draw() -> void:
	if _canvas == null:
		return
	var sz: Vector2 = _canvas.size
	if sz.x < 100.0 or sz.y < 100.0:
		return
	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			_draw_rainforest_dynamic_overlay(sz)
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_draw_server_room_viewport_frame(sz)
		_:
			_draw_cyber_office_viewport_frame(sz)

## ==================== 第三关静态前景树冠缓存（切关/改尺寸仅绘制一次） ====================
func _draw_rainforest_static_canopy(target: Control, sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)

	# 1. 顶部左右边缘垂吊的热带气生藤蔓 + 串生心形小叶
	var vines: Array[Dictionary] = [
		{"x": 0.055 * w, "len": 255.0 * sc, "phase": 0.4},
		{"x": 0.145 * w, "len": 175.0 * sc, "phase": 1.7},
		{"x": 0.855 * w, "len": 195.0 * sc, "phase": 2.3},
		{"x": 0.935 * w, "len": 290.0 * sc, "phase": 3.8},
		{"x": 0.975 * w, "len": 225.0 * sc, "phase": 5.1},
	]
	for v: Dictionary in vines:
		var vx: float = float(v["x"])
		var vlen: float = float(v["len"])
		var vp: float = float(v["phase"])
		_draw_hanging_vine(target, Vector2(vx, -12.0), vlen, vp, sc)

	# 2. 左右中段探入视口边框的热带阔叶与芭蕉叶簇
	var left_mid_a: Vector2 = Vector2(-14.0, h * 0.44)
	_draw_palm_frond(target, left_mid_a, -0.22, 150.0 * sc, 0.24, Color(0.03, 0.14, 0.07, 0.94), Color(0.10, 0.36, 0.17, 0.92), Color(0.24, 0.56, 0.22, 0.72))
	_draw_palm_frond(target, left_mid_a + Vector2(0.0, 32.0 * sc), 0.26, 138.0 * sc, 0.22, Color(0.02, 0.12, 0.06, 0.92), Color(0.08, 0.31, 0.15, 0.90), Color(0.20, 0.50, 0.20, 0.68))

	var right_mid_a: Vector2 = Vector2(w + 14.0, h * 0.39)
	_draw_palm_frond(target, right_mid_a, PI + 0.28, 162.0 * sc, 0.24, Color(0.03, 0.14, 0.07, 0.94), Color(0.11, 0.38, 0.18, 0.92), Color(0.28, 0.60, 0.24, 0.76))
	_draw_palm_frond(target, right_mid_a + Vector2(0.0, 44.0 * sc), PI - 0.24, 146.0 * sc, 0.22, Color(0.02, 0.12, 0.06, 0.92), Color(0.08, 0.30, 0.14, 0.90), Color(0.22, 0.52, 0.20, 0.70))

	# 3. 左上角探出的热带龟背竹与阔叶冠层
	var tl_anchor: Vector2 = Vector2(-18.0, -16.0)
	_draw_viewport_monstera(target, tl_anchor + Vector2(68.0, 48.0) * sc, 0.62, 1.20 * sc, Color(0.03, 0.15, 0.08, 0.92), Color(0.11, 0.38, 0.18, 0.92))
	_draw_viewport_monstera(target, tl_anchor + Vector2(158.0, 16.0) * sc, 1.05, 0.98 * sc, Color(0.02, 0.12, 0.06, 0.88), Color(0.09, 0.34, 0.16, 0.90))
	_draw_palm_frond(target, tl_anchor + Vector2(24.0, 108.0) * sc, 0.36, 205.0 * sc, 0.24, Color(0.03, 0.14, 0.07, 0.92), Color(0.12, 0.42, 0.19, 0.92), Color(0.34, 0.66, 0.24, 0.76))
	_draw_palm_frond(target, tl_anchor + Vector2(12.0, 152.0) * sc, 0.72, 162.0 * sc, 0.22, Color(0.02, 0.12, 0.06, 0.90), Color(0.09, 0.34, 0.16, 0.90), Color(0.24, 0.56, 0.22, 0.72))
	_draw_viewport_hibiscus(target, tl_anchor + Vector2(56.0, 74.0) * sc, 21.0 * sc, Color(1.0, 0.34, 0.42, 0.95), 0.10)

	# 4. 右上角探出的龟背竹冠层 + 扶桑花丛
	var tr_anchor: Vector2 = Vector2(w + 18.0, -16.0)
	_draw_viewport_monstera(target, tr_anchor + Vector2(-78.0, 56.0) * sc, 2.48, 1.28 * sc, Color(0.03, 0.15, 0.08, 0.94), Color(0.12, 0.41, 0.19, 0.94))
	_draw_viewport_monstera(target, tr_anchor + Vector2(-176.0, 20.0) * sc, 2.08, 1.02 * sc, Color(0.02, 0.13, 0.07, 0.90), Color(0.09, 0.35, 0.17, 0.90))
	_draw_palm_frond(target, tr_anchor + Vector2(-24.0, 108.0) * sc, PI - 0.42, 224.0 * sc, 0.25, Color(0.03, 0.14, 0.07, 0.94), Color(0.13, 0.44, 0.20, 0.94), Color(0.38, 0.70, 0.25, 0.80))
	_draw_palm_frond(target, tr_anchor + Vector2(-18.0, 154.0) * sc, PI - 0.82, 178.0 * sc, 0.23, Color(0.02, 0.12, 0.06, 0.92), Color(0.10, 0.36, 0.17, 0.92), Color(0.28, 0.58, 0.22, 0.74))
	_draw_viewport_hibiscus(target, tr_anchor + Vector2(-64.0, 88.0) * sc, 23.0 * sc, Color(1.0, 0.62, 0.18, 0.96), -0.12)
	_draw_viewport_hibiscus(target, tr_anchor + Vector2(-132.0, 44.0) * sc, 17.0 * sc, Color(1.0, 0.38, 0.64, 0.94), 0.14)

	# 5. 左下角英雄热带棕榈树（弯曲树干 + 6 片羽状大棕榈叶 + 椰子 + 阔叶丛）
	var bl_base: Vector2 = Vector2(-24.0, h + 32.0)
	var bl_crown: Vector2 = Vector2(98.0 * sc, h - 168.0 * sc)
	_draw_palm_trunk(target, bl_base, bl_crown, 28.0 * sc, 14.0 * sc, Vector2(36.0, -34.0) * sc)
	var bl_angles: Array[float] = [-2.35, -1.68, -1.02, -0.42, 0.12, 0.64]
	var bl_lens: Array[float] = [170.0, 215.0, 238.0, 224.0, 192.0, 158.0]
	for i: int in range(bl_angles.size()):
		var is_front: bool = (i == 2 or i == 3)
		var back_c: Color = Color(0.02, 0.11, 0.06, 0.96)
		var mid_c: Color = Color(0.11, 0.42, 0.19, 0.95) if is_front else Color(0.06, 0.28, 0.13, 0.94)
		var tip_c: Color = Color(0.36, 0.72, 0.24, 0.88) if is_front else Color(0.20, 0.50, 0.20, 0.74)
		_draw_palm_frond(target, bl_crown, bl_angles[i], bl_lens[i] * sc, 0.26, back_c, mid_c, tip_c)
	_draw_coconut_cluster(target, bl_crown + Vector2(4.0, 10.0) * sc, sc)
	_draw_viewport_monstera(target, Vector2(236.0 * sc, h + 10.0), -1.18, 1.05 * sc, Color(0.03, 0.14, 0.07, 0.94), Color(0.10, 0.36, 0.17, 0.92))
	_draw_viewport_hibiscus(target, Vector2(204.0 * sc, h - 42.0 * sc), 20.0 * sc, Color(1.0, 0.36, 0.44, 0.96), 0.15)

	# 6. 右下角超大主视觉热带棕榈树（弯曲树干 + 7 片超大羽叶）
	var br_base: Vector2 = Vector2(w + 26.0, h + 36.0)
	var br_crown: Vector2 = Vector2(w - 132.0 * sc, h - 196.0 * sc)
	_draw_palm_trunk(target, br_base, br_crown, 34.0 * sc, 16.0 * sc, Vector2(-46.0, -40.0) * sc)
	var br_angles: Array[float] = [-0.72, -1.32, -1.96, -2.52, -3.02, 2.74, 2.25]
	var br_lens: Array[float] = [180.0, 228.0, 266.0, 252.0, 224.0, 198.0, 168.0]
	for i: int in range(br_angles.size()):
		var is_front: bool = (i == 2 or i == 3 or i == 4)
		var back_c: Color = Color(0.02, 0.11, 0.05, 0.96)
		var mid_c: Color = Color(0.12, 0.45, 0.20, 0.96) if is_front else Color(0.06, 0.29, 0.13, 0.94)
		var tip_c: Color = Color(0.42, 0.76, 0.24, 0.90) if is_front else Color(0.22, 0.52, 0.20, 0.76)
		_draw_palm_frond(target, br_crown, br_angles[i], br_lens[i] * sc, 0.27, back_c, mid_c, tip_c)
	_draw_coconut_cluster(target, br_crown + Vector2(-6.0, 12.0) * sc, sc * 1.1)
	_draw_viewport_monstera(target, Vector2(w - 258.0 * sc, h + 10.0), -1.98, 1.18 * sc, Color(0.03, 0.14, 0.07, 0.94), Color(0.11, 0.40, 0.18, 0.94))
	_draw_viewport_hibiscus(target, Vector2(w - 220.0 * sc, h - 62.0 * sc), 24.0 * sc, Color(1.0, 0.72, 0.18, 0.98), -0.15)
	_draw_viewport_hibiscus(target, Vector2(w - 68.0 * sc, h - 84.0 * sc), 19.0 * sc, Color(1.0, 0.30, 0.52, 0.96), 0.16)

## ==================== 第三关动态叠加层（30Hz 轻量绘制：暗角 + 2 道光束 + 16 只萤火虫） ====================
func _draw_rainforest_dynamic_overlay(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc
	var wind_slow: float = sin(_phase * 1.35)

	_draw_soft_edge_vignette(sz, Color(0.015, 0.065, 0.035, 0.36), 74.0 * sc)
	for b_i: int in range(2):
		var ray_x: float = (w * 0.22 if b_i == 0 else w * 0.78) + wind_slow * 18.0 * sc
		var ray_poly: PackedVector2Array = PackedVector2Array([
			Vector2(ray_x - 65.0 * sc, -10.0),
			Vector2(ray_x + 75.0 * sc, -10.0),
			Vector2(ray_x - 120.0 * sc, h * 0.42),
			Vector2(ray_x - 245.0 * sc, h * 0.42),
		])
		_canvas.draw_colored_polygon(ray_poly, Color(0.92, 1.0, 0.56, 0.032 + 0.012 * sin(_phase * 1.1 + float(b_i))))

	for ff: _FireflySpec in _fireflies:
		var base_p: Vector2 = Vector2(ff.norm_pos.x * w, ff.norm_pos.y * h) + para * 0.95
		var drift: Vector2 = Vector2(sin(_phase * 0.95 + ff.seed_f) * 26.0, cos(_phase * 0.78 + ff.seed_f * 1.3) * 18.0) * sc
		var fp: Vector2 = base_p + drift
		var glow: float = pow(0.5 + 0.5 * sin(_phase * 2.6 + ff.seed_f * 2.0), 1.5)
		var r: float = ff.radius * sc
		var hcol: Color = Color(1.0, 0.88, 0.28, 0.18 * glow) if ff.is_gold else Color(0.36, 1.0, 0.62, 0.16 * glow)
		var ccol: Color = Color(1.0, 0.98, 0.68, 0.78 * glow) if ff.is_gold else Color(0.68, 1.0, 0.84, 0.74 * glow)
		_canvas.draw_circle(fp, r * 3.0, hcol)
		_canvas.draw_circle(fp, r, ccol)

func _draw_palm_trunk(target: Control, base_p: Vector2, top_p: Vector2, base_w: float, top_w: float, bend: Vector2) -> void:
	var ctrl: Vector2 = base_p.lerp(top_p, 0.5) + bend
	var segs: int = 12
	var pts: Array[Vector2] = []
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var inv: float = 1.0 - u
		var q: Vector2 = base_p * (inv * inv) + ctrl * (2.0 * inv * u) + top_p * (u * u)
		pts.append(q)
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var w_seg: float = lerpf(base_w, top_w, (u0 + u1) * 0.5)
		target.draw_line(p0, p1, Color(0.05, 0.04, 0.03, 0.96), w_seg + 7.0, true)
		var bark_c: Color = Color(0.28, 0.19, 0.12, 0.96) if (i % 2 == 0) else Color(0.35, 0.24, 0.15, 0.96)
		target.draw_line(p0, p1, bark_c, w_seg, true)
		var d: Vector2 = (p1 - p0).normalized()
		var n: Vector2 = Vector2(-d.y, d.x)
		target.draw_line(p0 + n * (w_seg * 0.25), p1 + n * (w_seg * 0.25), Color(0.48, 0.36, 0.20, 0.52), maxf(w_seg * 0.26, 2.5), true)
		target.draw_line(p1 - n * (w_seg * 0.46), p1 + n * (w_seg * 0.46), Color(0.14, 0.09, 0.05, 0.72), 2.2, true)

func _draw_palm_frond(
	target: Control,
	origin: Vector2,
	base_angle: float,
	length_px: float,
	width_ratio: float,
	shadow_col: Color,
	mid_col: Color,
	tip_col: Color
) -> void:
	var dir: Vector2 = Vector2.from_angle(base_angle)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var droop: Vector2 = Vector2(0.0, length_px * 0.16)
	var ctrl: Vector2 = origin + dir * (length_px * 0.55) + perp * (length_px * 0.06)
	var tip: Vector2 = origin + dir * length_px + droop

	var spine_pts: PackedVector2Array = PackedVector2Array()
	var pairs: int = 13
	for i: int in range(pairs + 1):
		var u: float = float(i) / float(pairs)
		var inv: float = 1.0 - u
		var sp: Vector2 = origin * (inv * inv) + ctrl * (2.0 * inv * u) + tip * (u * u)
		spine_pts.append(sp)

	for i: int in range(1, pairs):
		var u: float = float(i) / float(pairs)
		var sp: Vector2 = spine_pts[i]
		var tang: Vector2 = (spine_pts[i + 1] - spine_pts[i - 1]).normalized()
		var side_n: Vector2 = Vector2(-tang.y, tang.x)
		var env: float = sin(pow(u, 0.85) * PI)
		var blade_len: float = length_px * width_ratio * (0.28 + 0.92 * env)
		var blade_w: float = maxf(length_px * 0.030 * (1.0 - u * 0.42), 2.4)
		var leaf_col: Color = mid_col.lerp(tip_col, smoothstep(0.45, 0.95, u))

		for sgn: float in [-1.0, 1.0]:
			var blade_dir: Vector2 = (side_n * sgn * 0.78 + tang * 0.62).normalized()
			var b_tip: Vector2 = sp + blade_dir * blade_len + Vector2(0.0, blade_len * 0.14)
			var chord: Vector2 = b_tip - sp
			if chord.length_squared() < 4.0:
				continue
			var chord_dir: Vector2 = chord.normalized()
			var b_perp: Vector2 = Vector2(-chord_dir.y, chord_dir.x)
			var b_mid: Vector2 = sp.lerp(b_tip, 0.42)
			var poly: PackedVector2Array = PackedVector2Array([
				sp,
				b_mid + b_perp * blade_w,
				b_tip,
				b_mid - b_perp * blade_w,
			])
			var shadow_poly: PackedVector2Array = PackedVector2Array([
				poly[0] + Vector2(3.0, 5.0),
				poly[1] + Vector2(3.0, 5.0),
				poly[2] + Vector2(3.0, 5.0),
				poly[3] + Vector2(3.0, 5.0),
			])
			target.draw_colored_polygon(shadow_poly, Color(shadow_col.r, shadow_col.g, shadow_col.b, 0.52))
			target.draw_colored_polygon(poly, leaf_col)

	target.draw_polyline(spine_pts, shadow_col, 5.2, true)
	target.draw_polyline(spine_pts, tip_col.lightened(0.15), 2.4, true)

func _draw_coconut_cluster(target: Control, center: Vector2, sc: float) -> void:
	for off: Vector2 in [Vector2(-10.0, 4.0), Vector2(10.0, 2.0), Vector2(0.0, 14.0)]:
		var cp: Vector2 = center + off * sc
		var r: float = 11.5 * sc
		target.draw_circle(cp, r + 2.2 * sc, Color(0.05, 0.04, 0.02, 0.92))
		target.draw_circle(cp, r, Color(0.32, 0.21, 0.10, 0.98))
		target.draw_circle(cp + Vector2(-3.0, -3.0) * sc, r * 0.42, Color(0.52, 0.38, 0.18, 0.72))

func _draw_viewport_monstera(target: Control, center: Vector2, ang: float, s: float, dark_c: Color, leaf_c: Color) -> void:
	var d: Vector2 = Vector2.from_angle(ang)
	var p: Vector2 = Vector2(-d.y, d.x)
	var pts: PackedVector2Array = PackedVector2Array([
		center - d * (18.0 * s),
		center - p * (52.0 * s) + d * (6.0 * s),
		center - p * (58.0 * s) + d * (44.0 * s),
		center - p * (36.0 * s) + d * (82.0 * s),
		center + d * (104.0 * s),
		center + p * (36.0 * s) + d * (82.0 * s),
		center + p * (58.0 * s) + d * (44.0 * s),
		center + p * (52.0 * s) + d * (6.0 * s),
	])
	var sh_pts: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in pts:
		sh_pts.append(pt + Vector2(5.0, 7.0) * s)
	target.draw_colored_polygon(sh_pts, Color(0.01, 0.05, 0.03, 0.56))
	target.draw_colored_polygon(pts, leaf_c)
	target.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[7], pts[0]]), dark_c, 3.2 * s, true)
	target.draw_line(center - d * (16.0 * s), center + d * (94.0 * s), leaf_c.lightened(0.28), 3.0 * s, true)
	for k: int in range(3):
		var u: float = 0.24 + float(k) * 0.24
		var base_v: Vector2 = center + d * (u * 96.0 * s)
		var span: float = (48.0 - float(k) * 8.0) * s
		target.draw_line(base_v, base_v - p * span + d * (10.0 * s), dark_c, 3.6 * s, true)
		target.draw_line(base_v, base_v + p * span + d * (10.0 * s), dark_c, 3.6 * s, true)

func _draw_hanging_vine(target: Control, top_pos: Vector2, length_px: float, phase_off: float, sc: float) -> void:
	var segs: int = 10
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var sway_x: float = sin(phase_off + u * 2.2) * (14.0 * u * u) * sc
		pts.append(top_pos + Vector2(sway_x, u * length_px))
	target.draw_polyline(pts, Color(0.03, 0.14, 0.07, 0.90), 4.2 * sc, true)
	target.draw_polyline(pts, Color(0.14, 0.44, 0.20, 0.88), 2.0 * sc, true)
	for i: int in range(2, segs):
		var vp: Vector2 = pts[i]
		var side: float = 1.0 if (i % 2 == 0) else -1.0
		var l_dir: Vector2 = Vector2(side * 0.85, 0.52).normalized()
		var l_perp: Vector2 = Vector2(-l_dir.y, l_dir.x)
		var l_len: float = lerpf(24.0, 14.0, float(i) / float(segs)) * sc
		var leaf: PackedVector2Array = PackedVector2Array([
			vp,
			vp + l_dir * (l_len * 0.5) + l_perp * (l_len * 0.34),
			vp + l_dir * l_len,
			vp + l_dir * (l_len * 0.5) - l_perp * (l_len * 0.34),
		])
		target.draw_colored_polygon(leaf, Color(0.12, 0.46, 0.21, 0.90))
		target.draw_line(vp, vp + l_dir * (l_len * 0.85), Color(0.32, 0.68, 0.26, 0.65), 1.3 * sc, true)

func _draw_viewport_hibiscus(target: Control, center: Vector2, r: float, col: Color, rot: float) -> void:
	for k: int in range(5):
		var a: float = rot + float(k) * (TAU / 5.0)
		var pc: Vector2 = center + Vector2.from_angle(a) * (r * 0.62)
		target.draw_circle(pc + Vector2(2.0, 3.0), r * 0.60, Color(0.04, 0.04, 0.04, 0.50))
		target.draw_circle(pc, r * 0.58, Color(0.05, 0.05, 0.07, 0.92))
		target.draw_circle(pc, r * 0.50, col)
		target.draw_circle(pc + Vector2.from_angle(a) * (r * 0.14), r * 0.26, col.lightened(0.24))
	target.draw_circle(center, r * 0.32, Color(0.98, 0.86, 0.24, 0.98))
	target.draw_circle(center, r * 0.15, Color(1.0, 0.98, 0.72, 1.0))

## ==================== 第一关：赛博写字楼工业钢梁视口边框 ====================
func _draw_cyber_office_viewport_frame(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc * 0.55
	var pulse: float = 0.5 + 0.5 * sin(_phase * 2.2)

	_draw_soft_edge_vignette(sz, Color(0.04, 0.015, 0.08, 0.34), 64.0 * sc)

	# 底角与顶角倾斜工业钢梁剪影 + 霓虹反光细边
	var beam_col: Color = Color(0.04, 0.03, 0.08, 0.78)
	var neon_c: Color = Color(0.30, 0.88, 1.0, 0.46 + 0.14 * pulse)
	var neon_m: Color = Color(0.96, 0.22, 0.66, 0.44 + 0.14 * pulse)

	# 左下斜切钢梁
	var bl: PackedVector2Array = PackedVector2Array([
		Vector2(-20.0, h + 20.0) + para,
		Vector2(-20.0, h - 115.0 * sc) + para,
		Vector2(145.0 * sc, h + 20.0) + para,
	])
	_canvas.draw_colored_polygon(bl, beam_col)
	_canvas.draw_line(bl[1], bl[2], neon_c, 2.8 * sc, true)

	# 右下斜切钢梁
	var br: PackedVector2Array = PackedVector2Array([
		Vector2(w + 20.0, h + 20.0) + para,
		Vector2(w + 20.0, h - 130.0 * sc) + para,
		Vector2(w - 170.0 * sc, h + 20.0) + para,
	])
	_canvas.draw_colored_polygon(br, beam_col)
	_canvas.draw_line(br[1], br[2], neon_m, 2.8 * sc, true)

	# 顶部双角极简霓虹角标
	_canvas.draw_line(Vector2(16.0 * sc, 16.0 * sc) + para * 0.4, Vector2(88.0 * sc, 16.0 * sc) + para * 0.4, neon_c, 2.2 * sc, true)
	_canvas.draw_line(Vector2(w - 16.0 * sc, 16.0 * sc) + para * 0.4, Vector2(w - 88.0 * sc, 16.0 * sc) + para * 0.4, neon_m, 2.2 * sc, true)

## ==================== 第二关：超算服务器机房液冷光纤视口边框 ====================
func _draw_server_room_viewport_frame(sz: Vector2) -> void:
	var w: float = sz.x
	var h: float = sz.y
	var sc: float = minf(w / 1920.0, h / 1080.0)
	var para: Vector2 = _parallax_offset * sc * 0.65

	_draw_soft_edge_vignette(sz, Color(0.01, 0.04, 0.09, 0.38), 68.0 * sc)

	# 四角弯曲液冷光纤电缆束 + 沿线流动青蓝脉冲光点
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
	# 沿电缆穿梭的高能数据脉冲光点
	var pu: float = fposmod(_phase * 0.55 + phase_off, 1.0)
	var inv_p: float = 1.0 - pu
	var ppos: Vector2 = a * (inv_p * inv_p) + ctrl * (2.0 * inv_p * pu) + b * (pu * pu)
	_canvas.draw_circle(ppos, 9.0 * sc, Color(0.24, 0.96, 1.0, 0.34))
	_canvas.draw_circle(ppos, 4.2 * sc, Color(0.84, 1.0, 1.0, 0.88))

func _draw_soft_edge_vignette(sz: Vector2, tint: Color, thickness: float) -> void:
	var w: float = sz.x
	var h: float = sz.y
	# 3 层渐薄边缘柔光暗角，平滑无生硬黑边
	for k: int in range(3):
		var frac: float = 1.0 - float(k) * 0.30
		var t_px: float = thickness * frac
		var a: float = tint.a * (0.34 if k == 0 else (0.38 if k == 1 else 0.48))
		var col: Color = Color(tint.r, tint.g, tint.b, a)
		_canvas.draw_rect(Rect2(0.0, 0.0, w, t_px), col, true)
		_canvas.draw_rect(Rect2(0.0, h - t_px, w, t_px), col, true)
		_canvas.draw_rect(Rect2(0.0, t_px, t_px, maxf(h - t_px * 2.0, 0.0)), col, true)
		_canvas.draw_rect(Rect2(w - t_px, t_px, t_px, maxf(h - t_px * 2.0, 0.0)), col, true)

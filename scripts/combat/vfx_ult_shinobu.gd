class_name UltShinobuVFX
extends Node2D
## 蝴蝶忍专属奥义《虫之呼吸 · 蝶之舞·紫藤花毒》三幕式油画风视觉演出节点。
##
## 彻底摒弃纯线条/程序多边形线框，完全基于 5 张分层绘风透明贴图驱动三幕映画级演出：
## - 第 1 幕（0.00–0.60s，六连百足蛇腹突刺）：6 段弧形 Z 字路径沿切线铺展绘风紫藤/薄荷新月剑气浪、
##   翻涌紫藤花毒雾云（z=44 位于敌我下方）、高清日轮刀（带暗墨立体轮廓与双色半透明残影）极速穿刺，
##   以及成群振翅绘风燕尾蝶；被标记敌人脚下浮现双层旋涌紫藤毒雾与环绕迷你荧光蝶。
## - 第 2 幕（0.60s，紫藤花毒同步引爆）：精确单次触发 on_detonate 回调并释放全屏紫韵冲击波，
##   全部毒印位置同步绽放多层丰盈紫藤花毒雾团与四散飞舞的绘风燕尾蝶。
## - 第 3 幕（0.60–1.55s，残心蝶翼收刃定格）：锚定实时主角位置（get_finisher_anchor_local），
##   在蝴蝶忍正后方（z=44）舒展呼吸感紫青双层流光绘风巨型燕尾蝶翼，右侧斜举 580px 高清日轮刀，
##   伴随飘散紫藤花雾与前景飞蝶柔美谢幕。

const TEX_KATANA_PATH: String = "res://assets/art/vfx_ult_shinobu_katana.png"
const TEX_BUTTERFLY_PATH: String = "res://assets/art/vfx_ult_shinobu_butterfly.png"
const TEX_WISTERIA_MIST_PATH: String = "res://assets/art/vfx_ult_shinobu_wisteria_mist.png"
const TEX_SLASH_PATH: String = "res://assets/art/vfx_ult_shinobu_slash.png"
const TEX_WINGS_PATH: String = "res://assets/art/vfx_ult_shinobu_wings.png"

const LEG_COUNT: int = 6
const LEG_DUR: float = 0.10
const ZIGZAG_DUR: float = float(LEG_COUNT) * LEG_DUR
const DETONATE_DUR: float = 0.95
const TOTAL_DUR: float = ZIGZAG_DUR + DETONATE_DUR

## 背景图层严格低于敌人（z=48）与主角（z=50），确保毒雾与巨型蝶翼绝不遮挡蝴蝶忍本体与敌弹。
const _Z_BEHIND_ACTORS: int = 44
const _Z_FOREGROUND: int = 95

const _KATANA_THRUST_LEN_PX: float = 540.0
const _KATANA_FINISHER_LEN_PX: float = 580.0
const _WINGS_FULL_SPAN_PX: float = 560.0

class _SealEntry extends RefCounted:
	var target_ref: WeakRef = null
	var fallback_local: Vector2 = Vector2.ZERO
	var unlock_time: float = 0.0
	var rot_seed: float = 0.0
	var scale_mult: float = 1.0
	var burst_angles: PackedFloat32Array = PackedFloat32Array()

class _SlashStamp extends RefCounted:
	var leg_idx: int = 0
	var param_u: float = 0.5
	var pos: Vector2 = Vector2.ZERO
	var tangent: Vector2 = Vector2.RIGHT
	var angle: float = 0.0
	var flip_y: float = 1.0
	var spawn_time: float = 0.0
	var length_px: float = 320.0
	var height_scale: float = 1.0
	var mint_shift: bool = false

class _MistPuff extends RefCounted:
	var origin: Vector2 = Vector2.ZERO
	var drift: Vector2 = Vector2.ZERO
	var spawn_time: float = 0.0
	var duration: float = 0.95
	var diameter: float = 160.0
	var base_rot: float = 0.0
	var rot_speed: float = 0.4
	var phase: float = 0.0
	var tone: int = 0

class _ButterflyActor extends RefCounted:
	var origin: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var spawn_time: float = 0.0
	var duration: float = 1.10
	var size_px: float = 48.0
	var flap_speed: float = 15.0
	var phase: float = 0.0
	var curve_amp: float = 18.0
	var curve_freq: float = 5.2
	var mint_accent: bool = false
	var anchor_to_hero: bool = false

class _ClimaxWisp extends RefCounted:
	var offset: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var delay: float = 0.0
	var diameter: float = 64.0
	var base_rot: float = 0.0
	var rot_speed: float = 0.65
	var tone: int = 0

var age: float = 0.0
var follow_target: Node2D = null
var detonate_callback: Callable = Callable()

var _behind_layer: Node2D = null
var _local_waypoints: Array[Vector2] = []
var _leg_bows: PackedFloat32Array = PackedFloat32Array()
var _seal_entries: Array[_SealEntry] = []
var _slash_stamps: Array[_SlashStamp] = []
var _mist_puffs: Array[_MistPuff] = []
var _butterflies: Array[_ButterflyActor] = []
var _climax_wisps: Array[_ClimaxWisp] = []

var _tex_katana: Texture2D = null
var _tex_butterfly: Texture2D = null
var _tex_wisteria_mist: Texture2D = null
var _tex_slash: Texture2D = null
var _tex_wings: Texture2D = null

var _last_leg_sfx_idx: int = -1
var _detonated: bool = false
var _is_active: bool = false
var _finisher_seed: float = 0.0

func _init() -> void:
	z_index = _Z_FOREGROUND
	_behind_layer = Node2D.new()
	_behind_layer.name = "ShinobuBehindLayer"
	_behind_layer.z_as_relative = false
	_behind_layer.z_index = _Z_BEHIND_ACTORS
	_behind_layer.draw.connect(_on_behind_layer_draw)
	add_child(_behind_layer)

func _exit_tree() -> void:
	if _behind_layer != null and is_instance_valid(_behind_layer):
		if _behind_layer.draw.is_connected(_on_behind_layer_draw):
			_behind_layer.draw.disconnect(_on_behind_layer_draw)
	follow_target = null
	detonate_callback = Callable()

## 启动三幕式蝴蝶忍奥义演出（保留与 UltimateController / VFXManager / 自动化测试 100% 兼容接口）。
func activate(
	origin: Vector2,
	world_waypoints: Array[Vector2],
	marked_targets: Array[Node2D],
	p_follow_target: Node2D,
	p_on_detonate: Callable,
	seed_val: int
) -> void:
	global_position = origin
	follow_target = p_follow_target
	detonate_callback = p_on_detonate
	age = 0.0
	_last_leg_sfx_idx = -1
	_detonated = false
	_is_active = true
	_ensure_textures()

	_local_waypoints.clear()
	for wp: Vector2 in world_waypoints:
		_local_waypoints.append(wp - origin)
	if _local_waypoints.size() < LEG_COUNT + 1:
		_local_waypoints = [
			Vector2.ZERO,
			Vector2(-380.0, -235.0),
			Vector2(410.0, -140.0),
			Vector2(-420.0, 18.0),
			Vector2(405.0, 165.0),
			Vector2(-325.0, 255.0),
			Vector2.ZERO,
		]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	_finisher_seed = rng.randf_range(0.0, TAU)

	_leg_bows.resize(LEG_COUNT)
	for li: int in range(LEG_COUNT):
		var b_sign: float = 1.0 if (li % 2 == 0) else -1.0
		_leg_bows[li] = b_sign * rng.randf_range(36.0, 58.0)

	_build_slash_stamps(rng)
	_build_trail_mist_puffs(rng)
	_build_seal_entries(origin, marked_targets, rng)
	_build_butterflies(rng)
	_build_climax_wisps(rng)
	_queue_redraw_all()

## 对象池回收清理：立刻断开外部引用、取消未触发回调并清空活动粒子。
func on_pool_released() -> void:
	_is_active = false
	follow_target = null
	detonate_callback = Callable()
	age = 0.0
	_last_leg_sfx_idx = -1
	_detonated = false
	_local_waypoints.clear()
	_seal_entries.clear()
	_slash_stamps.clear()
	_mist_puffs.clear()
	_butterflies.clear()
	_climax_wisps.clear()
	_queue_redraw_all()

## 返回第 3 幕巨型蝶翼与收刃日轮刀的实时局部锚点（跟随移动中的 follow_target）。
func get_finisher_anchor_local() -> Vector2:
	if follow_target != null and is_instance_valid(follow_target):
		return follow_target.global_position - global_position
	return Vector2.ZERO

## 查询全部 5 张蝴蝶忍专属绘风 VFX 纹理是否均已成功加载。
func has_all_textures_loaded() -> bool:
	_ensure_textures()
	return (
		_tex_katana != null
		and _tex_butterfly != null
		and _tex_wisteria_mist != null
		and _tex_slash != null
		and _tex_wings != null
	)

## 返回当前成功加载的蝴蝶忍专属 VFX 纹理数量（满分 5）。
func get_loaded_texture_count() -> int:
	_ensure_textures()
	var count: int = 0
	if _tex_katana != null:
		count += 1
	if _tex_butterfly != null:
		count += 1
	if _tex_wisteria_mist != null:
		count += 1
	if _tex_slash != null:
		count += 1
	if _tex_wings != null:
		count += 1
	return count

func _process(delta: float) -> void:
	if not _is_active or TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)

	var cur_leg: int = clampi(int(floorf(age / LEG_DUR)), 0, LEG_COUNT - 1)
	if age < ZIGZAG_DUR and cur_leg > _last_leg_sfx_idx:
		_last_leg_sfx_idx = cur_leg
		AudioManager.play_sfx(&"sfx_wpn_katana", 0.04, 0.8, 0.015)

	if not _detonated and age >= ZIGZAG_DUR:
		_detonated = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.8, 0.02)
		VFXManager.trigger_screen_shockwave(global_position, 0.014, 0.20, Color(0.38, 0.18, 0.56, 1.0))
		VFXManager.trigger_chromatic_pulse(0.012, 0.14)
		VFXManager.add_camera_trauma(0.30)
		if detonate_callback.is_valid():
			var cb: Callable = detonate_callback
			detonate_callback = Callable()
			cb.call()

	if age >= TOTAL_DUR:
		PoolManager.release_node(self)
		return
	_queue_redraw_all()

func _queue_redraw_all() -> void:
	queue_redraw()
	if _behind_layer != null and is_instance_valid(_behind_layer):
		_behind_layer.queue_redraw()

func _ensure_textures() -> void:
	if _tex_katana == null:
		_tex_katana = _load_vfx_texture(TEX_KATANA_PATH)
	if _tex_butterfly == null:
		_tex_butterfly = _load_vfx_texture(TEX_BUTTERFLY_PATH)
	if _tex_wisteria_mist == null:
		_tex_wisteria_mist = _load_vfx_texture(TEX_WISTERIA_MIST_PATH)
	if _tex_slash == null:
		_tex_slash = _load_vfx_texture(TEX_SLASH_PATH)
	if _tex_wings == null:
		_tex_wings = _load_vfx_texture(TEX_WINGS_PATH)

func _load_vfx_texture(res_path: String) -> Texture2D:
	var tex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(res_path)
	if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
		return tex
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			var res_tex: Texture2D = loaded as Texture2D
			if res_tex.get_width() > 0 and res_tex.get_height() > 0:
				return res_tex
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty() and img.get_width() > 0:
			return ImageTexture.create_from_image(img)
	return null

func _get_tex_aspect(tex: Texture2D, fallback_aspect: float) -> float:
	if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
		return float(tex.get_height()) / float(tex.get_width())
	return fallback_aspect

func _eval_leg_point(leg_idx: int, t: float) -> Vector2:
	var p0: Vector2 = _local_waypoints[leg_idx]
	var p1: Vector2 = _local_waypoints[leg_idx + 1]
	var seg: Vector2 = p1 - p0
	var dist: float = maxf(seg.length(), 1.0)
	var perp: Vector2 = Vector2(-seg.y, seg.x) / dist
	var bow: float = _leg_bows[leg_idx] if leg_idx < _leg_bows.size() else 0.0
	var ctrl: Vector2 = p0.lerp(p1, 0.5) + perp * bow
	var u: float = clampf(t, 0.0, 1.0)
	var inv: float = 1.0 - u
	return p0 * (inv * inv) + ctrl * (2.0 * inv * u) + p1 * (u * u)

func _eval_leg_tangent(leg_idx: int, t: float) -> Vector2:
	var p0: Vector2 = _local_waypoints[leg_idx]
	var p1: Vector2 = _local_waypoints[leg_idx + 1]
	var seg: Vector2 = p1 - p0
	var dist: float = maxf(seg.length(), 1.0)
	var perp: Vector2 = Vector2(-seg.y, seg.x) / dist
	var bow: float = _leg_bows[leg_idx] if leg_idx < _leg_bows.size() else 0.0
	var ctrl: Vector2 = p0.lerp(p1, 0.5) + perp * bow
	var u: float = clampf(t, 0.0, 1.0)
	var deriv: Vector2 = (ctrl - p0) * (2.0 * (1.0 - u)) + (p1 - ctrl) * (2.0 * u)
	return deriv.normalized() if deriv.length_squared() > 0.001 else (seg / dist)

func _build_slash_stamps(rng: RandomNumberGenerator) -> void:
	_slash_stamps.clear()
	# 每段弧线仅布置 1 道修长凌厉的绘风新月剑气浪（u=0.68，紧致窄弧防椭圆叠圈），让 6 连穿刺清晰如浮世绘笔触
	for li: int in range(LEG_COUNT):
		var seg_len: float = _local_waypoints[li].distance_to(_local_waypoints[li + 1])
		var bow_sign: float = 1.0 if (_leg_bows[li] >= 0.0) else -1.0
		var u: float = 0.68
		var stamp: _SlashStamp = _SlashStamp.new()
		stamp.leg_idx = li
		stamp.param_u = u
		stamp.pos = _eval_leg_point(li, u)
		stamp.tangent = _eval_leg_tangent(li, u)
		stamp.angle = stamp.tangent.angle()
		stamp.flip_y = bow_sign
		stamp.spawn_time = float(li) * LEG_DUR + u * LEG_DUR * 0.62
		stamp.length_px = clampf(seg_len * rng.randf_range(0.46, 0.54), 280.0, 410.0)
		stamp.height_scale = rng.randf_range(0.36, 0.45)
		stamp.mint_shift = (li % 2 == 1)
		_slash_stamps.append(stamp)

func _build_trail_mist_puffs(rng: RandomNumberGenerator) -> void:
	_mist_puffs.clear()
	# 每段弧线沿途生成 3 团翻涌紫藤花毒雾 + 每个折返角生成 1 团浓郁转向紫雾
	for li: int in range(LEG_COUNT):
		for mi: int in range(3):
			var u: float = (float(mi) + rng.randf_range(0.22, 0.78)) / 3.0
			var pt: Vector2 = _eval_leg_point(li, u)
			var tan_dir: Vector2 = _eval_leg_tangent(li, u)
			var perp: Vector2 = Vector2(-tan_dir.y, tan_dir.x)
			var side: float = 1.0 if ((li + mi) % 2 == 0) else -1.0
			var puff: _MistPuff = _MistPuff.new()
			puff.origin = pt + perp * (side * rng.randf_range(8.0, 26.0))
			puff.drift = perp * (side * rng.randf_range(28.0, 62.0)) + tan_dir * rng.randf_range(16.0, 42.0)
			puff.spawn_time = float(li) * LEG_DUR + u * LEG_DUR * 0.85
			puff.duration = rng.randf_range(0.72, 0.96)
			puff.diameter = rng.randf_range(148.0, 212.0)
			puff.base_rot = rng.randf_range(0.0, TAU)
			puff.rot_speed = (1.0 if (mi % 2 == 0) else -1.0) * rng.randf_range(0.32, 0.54)
			puff.phase = rng.randf_range(0.0, TAU)
			puff.tone = (li + mi) % 3
			_mist_puffs.append(puff)

		if li > 0:
			var pivot_puff: _MistPuff = _MistPuff.new()
			pivot_puff.origin = _local_waypoints[li]
			pivot_puff.drift = Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-32.0, 14.0))
			pivot_puff.spawn_time = float(li) * LEG_DUR
			pivot_puff.duration = 0.76
			pivot_puff.diameter = rng.randf_range(192.0, 236.0)
			pivot_puff.base_rot = rng.randf_range(0.0, TAU)
			pivot_puff.rot_speed = (1.0 if (li % 2 == 0) else -1.0) * 0.52
			pivot_puff.phase = rng.randf_range(0.0, TAU)
			pivot_puff.tone = li % 2
			_mist_puffs.append(pivot_puff)

func _build_seal_entries(origin: Vector2, marked_targets: Array[Node2D], rng: RandomNumberGenerator) -> void:
	_seal_entries.clear()
	for t_node: Node2D in marked_targets:
		if _seal_entries.size() >= 14:
			break
		if t_node == null or not is_instance_valid(t_node):
			continue
		var entry: _SealEntry = _SealEntry.new()
		entry.target_ref = weakref(t_node)
		entry.fallback_local = t_node.global_position - origin
		entry.unlock_time = rng.randf_range(0.05, ZIGZAG_DUR * 0.80)
		entry.rot_seed = rng.randf_range(0.0, TAU)
		entry.scale_mult = rng.randf_range(0.90, 1.14)
		entry.burst_angles = PackedFloat32Array([
			entry.rot_seed + rng.randf_range(-0.35, 0.35),
			entry.rot_seed + TAU * 0.35 + rng.randf_range(-0.35, 0.35),
			entry.rot_seed + TAU * 0.68 + rng.randf_range(-0.35, 0.35),
		])
		_seal_entries.append(entry)

	if _seal_entries.size() < 4:
		for wi: int in range(1, mini(_local_waypoints.size() - 1, 5)):
			var entry: _SealEntry = _SealEntry.new()
			entry.target_ref = null
			entry.fallback_local = _local_waypoints[wi]
			entry.unlock_time = float(wi) * LEG_DUR
			entry.rot_seed = rng.randf_range(0.0, TAU)
			entry.scale_mult = 1.0
			entry.burst_angles = PackedFloat32Array([
				entry.rot_seed,
				entry.rot_seed + TAU * 0.33,
				entry.rot_seed + TAU * 0.66,
			])
			_seal_entries.append(entry)

func _build_butterflies(rng: RandomNumberGenerator) -> void:
	_butterflies.clear()
	# 26 只绘风燕尾蝶：前 10 只为第 3 幕环绕蝴蝶忍的大翼主角蝶，后 16 只沿第 1 幕六段刀路翩然起舞
	for bi: int in range(26):
		var bf: _ButterflyActor = _ButterflyActor.new()
		var is_hero: bool = bi < 10
		if is_hero:
			var h_ang: float = (TAU * float(bi) / 10.0) + rng.randf_range(-0.20, 0.20)
			bf.anchor_to_hero = true
			bf.origin = Vector2.from_angle(h_ang) * rng.randf_range(76.0, 178.0)
			bf.vel = Vector2.from_angle(h_ang + rng.randf_range(-0.28, 0.28)) * rng.randf_range(130.0, 245.0) + Vector2(0.0, -52.0)
			bf.spawn_time = ZIGZAG_DUR - 0.04 + float(bi) * 0.032
			bf.duration = rng.randf_range(0.86, 1.04)
			bf.size_px = rng.randf_range(56.0, 76.0)
			bf.flap_speed = rng.randf_range(11.5, 16.5)
		else:
			var leg_idx: int = (bi - 10) % LEG_COUNT
			var frac: float = rng.randf_range(0.14, 0.92)
			var base_pt: Vector2 = _eval_leg_point(leg_idx, frac)
			var leg_dir: Vector2 = _eval_leg_tangent(leg_idx, frac)
			var perp: Vector2 = Vector2(-leg_dir.y, leg_dir.x)
			var side: float = 1.0 if (bi % 2 == 0) else -1.0
			bf.anchor_to_hero = false
			bf.origin = base_pt + perp * (side * rng.randf_range(10.0, 32.0))
			bf.vel = (perp * side * rng.randf_range(72.0, 175.0)) + leg_dir * rng.randf_range(24.0, 105.0) + Vector2(0.0, rng.randf_range(-68.0, -14.0))
			bf.spawn_time = float(leg_idx) * LEG_DUR + frac * LEG_DUR * 0.72
			bf.duration = rng.randf_range(0.96, 1.24)
			bf.size_px = rng.randf_range(38.0, 56.0)
			bf.flap_speed = rng.randf_range(14.5, 21.0)
		bf.phase = rng.randf_range(0.0, TAU)
		bf.curve_amp = rng.randf_range(12.0, 24.0)
		bf.curve_freq = rng.randf_range(4.4, 6.8)
		bf.mint_accent = (bi % 3 == 0)
		_butterflies.append(bf)

func _build_climax_wisps(rng: RandomNumberGenerator) -> void:
	_climax_wisps.clear()
	# 16 团飘散的柔光紫藤花雾片（随第 3 幕收刃在主角周身环绕升腾，替代生硬多边形花瓣）
	for wi: int in range(16):
		var w: _ClimaxWisp = _ClimaxWisp.new()
		var ang: float = (TAU * float(wi) / 16.0) + rng.randf_range(-0.18, 0.18)
		var r: float = rng.randf_range(58.0, 235.0)
		w.offset = Vector2.from_angle(ang) * r
		w.vel = Vector2.from_angle(ang + rng.randf_range(-0.26, 0.26)) * rng.randf_range(78.0, 196.0) + Vector2(0.0, rng.randf_range(-58.0, -12.0))
		w.delay = rng.randf_range(0.0, 0.14)
		w.diameter = rng.randf_range(46.0, 92.0)
		w.base_rot = rng.randf_range(0.0, TAU)
		w.rot_speed = (1.0 if (wi % 2 == 0) else -1.0) * rng.randf_range(0.45, 1.05)
		w.tone = wi % 3
		_climax_wisps.append(w)

func _resolve_seal_local_pos(entry: _SealEntry) -> Vector2:
	if entry.target_ref != null:
		var obj: Variant = entry.target_ref.get_ref()
		if obj is Node2D and is_instance_valid(obj):
			var p_local: Vector2 = (obj as Node2D).global_position - global_position
			entry.fallback_local = p_local
			return p_local
	return entry.fallback_local

func _draw_wisteria_mist_sprite(
	canvas: CanvasItem,
	pos: Vector2,
	diameter: float,
	rot_rad: float,
	tint: Color,
	scale_xy: Vector2 = Vector2.ONE
) -> void:
	if diameter <= 1.0 or tint.a <= 0.005:
		return
	if _tex_wisteria_mist != null:
		var aspect: float = _get_tex_aspect(_tex_wisteria_mist, 1.0)
		var w: float = diameter
		var h: float = diameter * aspect
		canvas.draw_set_transform(pos, rot_rad, scale_xy)
		canvas.draw_texture_rect(_tex_wisteria_mist, Rect2(-w * 0.5, -h * 0.5, w, h), false, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# 安全柔和云团回退（纯体积光晕，绝无硬线条）
	var r: float = diameter * 0.5 * maxf(scale_xy.x, scale_xy.y)
	var a: float = tint.a
	canvas.draw_circle(pos, r * 0.92, Color(0.32 * tint.r, 0.10 * tint.g, 0.48 * tint.b, 0.28 * a))
	for i: int in range(5):
		var ang: float = rot_rad + float(i) * (TAU / 5.0)
		var lobe: Vector2 = pos + Vector2.from_angle(ang) * (r * 0.32)
		canvas.draw_circle(lobe, r * 0.48, Color(0.56 * tint.r, 0.20 * tint.g, 0.78 * tint.b, 0.34 * a))
	canvas.draw_circle(pos, r * 0.44, Color(0.84 * tint.r, 0.48 * tint.g, 0.96 * tint.b, 0.38 * a))

func _draw_slash_sprite(
	canvas: CanvasItem,
	pos: Vector2,
	angle_rad: float,
	length_px: float,
	height_scale: float,
	flip_y: float,
	tint: Color,
	pivot_ratio_x: float = 0.5
) -> void:
	if length_px <= 2.0 or tint.a <= 0.005:
		return
	if _tex_slash != null:
		var aspect: float = _get_tex_aspect(_tex_slash, 0.5)
		var w: float = length_px
		var h: float = length_px * aspect * height_scale
		canvas.draw_set_transform(pos, angle_rad, Vector2(1.0, flip_y))
		canvas.draw_texture_rect(_tex_slash, Rect2(-w * pivot_ratio_x, -h * 0.5, w, h), false, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# 柔和无描边回退云带
	var dir: Vector2 = Vector2.from_angle(angle_rad)
	for step_i: int in range(-2, 3):
		var frac: float = float(step_i) * 0.20
		var pt: Vector2 = pos + dir * (length_px * frac)
		var r: float = length_px * 0.14 * (1.0 - absf(frac) * 1.1)
		canvas.draw_circle(pt, maxf(r, 4.0), Color(tint.r, tint.g, tint.b, tint.a * 0.35))

func _draw_butterfly_sprite(
	canvas: CanvasItem,
	pos: Vector2,
	heading_rad: float,
	size_px: float,
	flap_y: float,
	alpha: float,
	mint_accent: bool
) -> void:
	if alpha <= 0.01 or size_px <= 2.0:
		return
	var clamped_flap: float = clampf(flap_y, 0.38, 1.0)
	var wing_stretch_x: float = lerpf(1.06, 0.97, clamped_flap)
	# 克制提亮，完整保留琉璃紫脉与薄荷青翅斑的原画层次（绝不过曝发白）
	var body_tint: Color = Color(0.96, 1.18, 1.20, alpha) if mint_accent else Color(1.14, 1.04, 1.22, alpha)
	var glow_tint: Color = Color(0.76, 1.22, 1.22, 0.24 * alpha) if mint_accent else Color(1.16, 0.80, 1.32, 0.24 * alpha)

	if _tex_butterfly != null:
		var aspect: float = _get_tex_aspect(_tex_butterfly, 1.0)
		var w: float = size_px
		var h: float = size_px * aspect
		var dst: Rect2 = Rect2(-w * 0.5, -h * 0.5, w, h)
		# 外层柔和荧光羽粉晕光
		canvas.draw_set_transform(pos, heading_rad, Vector2(wing_stretch_x * 1.18, clamped_flap * 1.18))
		canvas.draw_texture_rect(_tex_butterfly, dst, false, glow_tint)
		# 主绘风燕尾蝶本体
		canvas.draw_set_transform(pos, heading_rad, Vector2(wing_stretch_x, clamped_flap))
		canvas.draw_texture_rect(_tex_butterfly, dst, false, body_tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# 安全柔和光斑回退（绝不画线条多边形）
	canvas.draw_circle(pos, size_px * 0.38, glow_tint)
	canvas.draw_circle(pos, size_px * 0.22, Color(body_tint.r, body_tint.g, body_tint.b, body_tint.a * 0.80))

## 在蝴蝶忍正后方绘制绘风巨型燕尾蝶光翼（兼容旧测试 has_method 校验，100% 驱动自 vfx_ult_shinobu_wings.png）。
func _draw_giant_butterfly_wing_halo(
	open_frac: float,
	alpha: float,
	anchor_center: Vector2 = Vector2.ZERO,
	target_canvas: CanvasItem = null
) -> void:
	if alpha <= 0.01 or open_frac <= 0.01:
		return
	var canvas: CanvasItem = target_canvas if target_canvas != null else self
	var wing_center: Vector2 = anchor_center + Vector2(0.0, -16.0)
	var det_elapsed: float = maxf(age - ZIGZAG_DUR, 0.0)
	var breath_x: float = 1.0 + 0.032 * sin(det_elapsed * 7.2 + _finisher_seed)
	var breath_y: float = 1.0 + 0.022 * cos(det_elapsed * 7.2 + _finisher_seed)
	var shimmer: float = 0.55 + 0.45 * sin(det_elapsed * 10.5 + _finisher_seed * 1.4)

	if _tex_wings != null:
		var aspect: float = _get_tex_aspect(_tex_wings, 320.0 / 512.0)
		var span_w: float = _WINGS_FULL_SPAN_PX * lerpf(0.32, 1.0, open_frac)
		var span_h: float = span_w * aspect
		var dst: Rect2 = Rect2(-span_w * 0.5, -span_h * 0.5, span_w, span_h)

		# 1. 紫藤柔光背衬层（克制 HDR <= 1.38，饱满梦幻景深而不泛白，中央凹槽保持完全通透）
		canvas.draw_set_transform(wing_center, 0.0, Vector2(breath_x * 1.05, breath_y * 1.06))
		canvas.draw_texture_rect(_tex_wings, dst, false, Color(1.18, 0.84, 1.38, 0.40 * alpha))

		# 2. 蝴蝶忍羽织风薄荷青流光闪耀层（轻微呼吸位移）
		var mint_drift: Vector2 = Vector2(0.0, sin(det_elapsed * 8.6) * 3.0)
		canvas.draw_set_transform(wing_center + mint_drift, 0.0, Vector2(breath_x * 1.02, breath_y * 1.02))
		canvas.draw_texture_rect(_tex_wings, dst, false, Color(0.84, 1.28, 1.26, 0.24 * shimmer * alpha))

		# 3. 清晰丰盈的主绘风燕尾蝶双翼本体（+10% 饱满通透度，完整保留琉璃紫脉与珍珠光点）
		canvas.draw_set_transform(wing_center, 0.0, Vector2(breath_x, breath_y))
		canvas.draw_texture_rect(_tex_wings, dst, false, Color(1.18, 1.12, 1.26, minf(alpha, 1.0)))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# 安全柔和双翼光晕回退
	var r: float = 165.0 * open_frac
	canvas.draw_circle(wing_center + Vector2(-r * 0.65, -10.0), r * 0.68, Color(0.84, 0.36, 1.36, 0.28 * alpha))
	canvas.draw_circle(wing_center + Vector2(r * 0.65, -10.0), r * 0.68, Color(0.84, 0.36, 1.36, 0.28 * alpha))

## 绘制高辨识度真实蝴蝶忍日轮刀（附紫藤柔光外晕 + 暗墨硬朗背影底衬，从任何背景中立体托出）。
func _draw_hero_katana(
	canvas: CanvasItem,
	local_pos: Vector2,
	angle_rad: float,
	blade_len: float,
	scale_y: float,
	pivot_ratio_x: float,
	alpha: float,
	with_aura: bool
) -> void:
	if _tex_katana == null or alpha <= 0.01:
		return
	var aspect: float = _get_tex_aspect(_tex_katana, 180.0 / 640.0)
	var blade_h: float = blade_len * aspect
	var dst: Rect2 = Rect2(-blade_len * pivot_ratio_x, -blade_h * 0.5, blade_len, blade_h)
	if with_aura:
		# 1. 柔和紫藤外发光层（克制 HDR <= 1.32）
		canvas.draw_set_transform(local_pos, angle_rad, Vector2(1.03, scale_y * 1.28))
		canvas.draw_texture_rect(_tex_katana, dst, false, Color(1.16, 0.72, 1.32, 0.28 * alpha))
		# 2. 暗墨深度轮廓衬底（让纤细紫银刀身与蝶翼护手立体鲜明）
		canvas.draw_set_transform(local_pos + Vector2(0.0, 2.8), angle_rad, Vector2(1.015, scale_y * 1.15))
		canvas.draw_texture_rect(_tex_katana, dst, false, Color(0.04, 0.01, 0.09, 0.78 * alpha))
	# 3. 真实清晰高清日轮刀本体
	canvas.draw_set_transform(local_pos, angle_rad, Vector2(1.0, scale_y))
	canvas.draw_texture_rect(_tex_katana, dst, false, Color(1.12, 1.10, 1.16, alpha))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_katana_ghost(
	canvas: CanvasItem,
	local_pos: Vector2,
	angle_rad: float,
	blade_len: float,
	scale_y: float,
	pivot_ratio_x: float,
	tint: Color
) -> void:
	if _tex_katana == null or tint.a <= 0.01:
		return
	var aspect: float = _get_tex_aspect(_tex_katana, 180.0 / 640.0)
	var blade_h: float = blade_len * aspect
	var dst: Rect2 = Rect2(-blade_len * pivot_ratio_x, -blade_h * 0.5, blade_len, blade_h)
	canvas.draw_set_transform(local_pos, angle_rad, Vector2(1.0, scale_y))
	canvas.draw_texture_rect(_tex_katana, dst, false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 底层绘制（z=44，严格位于主角 z=50 与敌人 z=48 之下）：紫藤夜幕底晕、翻涌紫藤毒雾云、毒印雾气与第 3 幕巨型绘风蝶翼。
func _on_behind_layer_draw() -> void:
	if not _is_active or _behind_layer == null or _local_waypoints.size() < LEG_COUNT + 1:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var in_zigzag: bool = age < ZIGZAG_DUR
	var det_t: float = clampf((age - ZIGZAG_DUR) / DETONATE_DUR, 0.0, 1.0)
	var hero_anchor: Vector2 = get_finisher_anchor_local()

	# 1. 柔和暗紫夜幕氛围底光（绝不压暗战场与敌弹）
	var stage_alpha: float = (clampf(age / 0.14, 0.0, 1.0) if in_zigzag else (1.0 - det_t)) * op
	if stage_alpha > 0.02:
		var stage_center: Vector2 = Vector2.ZERO if in_zigzag else hero_anchor
		_behind_layer.draw_circle(stage_center, 440.0, Color(0.18, 0.04, 0.30, 0.13 * stage_alpha))

	# 2. 第 1 幕沿 6 段弧线翻涌的体积感紫藤花毒雾云（耄耋级双层逆旋体积云）
	for puff: _MistPuff in _mist_puffs:
		if age < puff.spawn_time:
			continue
		var p_age: float = age - puff.spawn_time
		var p_t: float = clampf(p_age / puff.duration, 0.0, 1.0)
		if p_t >= 1.0:
			continue
		var bloom_u: float = clampf(p_age / 0.18, 0.0, 1.0)
		var bloom_scale: float = lerpf(0.38, 1.0, 1.0 - pow(1.0 - bloom_u, 2.8))
		var breath: float = 1.0 + 0.05 * sin(age * 5.2 + puff.phase)
		var fade_out: float = 1.0 - smoothstep(0.42, 1.0, p_t)
		var alpha: float = clampf(bloom_u * 1.4, 0.0, 1.0) * fade_out * op
		if alpha <= 0.01:
			continue
		var p_pos: Vector2 = puff.origin + puff.drift * (1.0 - pow(1.0 - p_t, 2.0))
		var cur_diam: float = puff.diameter * bloom_scale * breath
		var cur_rot: float = puff.base_rot + puff.rot_speed * p_age
		var main_tint: Color
		var inner_tint: Color
		if puff.tone == 0:
			main_tint = Color(1.06, 0.94, 1.16, 0.66 * alpha)
			inner_tint = Color(1.14, 0.88, 1.16, 0.22 * alpha)
		elif puff.tone == 1:
			main_tint = Color(1.14, 0.88, 1.16, 0.62 * alpha)
			inner_tint = Color(0.86, 1.16, 1.18, 0.20 * alpha)
		else:
			main_tint = Color(0.90, 1.12, 1.18, 0.56 * alpha)
			inner_tint = Color(1.10, 0.92, 1.18, 0.22 * alpha)
		_behind_layer.draw_circle(p_pos, cur_diam * 0.34, Color(0.48, 0.14, 0.82, 0.12 * alpha))
		_draw_wisteria_mist_sprite(_behind_layer, p_pos, cur_diam, cur_rot, main_tint)
		_draw_wisteria_mist_sprite(_behind_layer, p_pos, cur_diam * 0.74, -cur_rot * 0.72 + puff.phase, inner_tint)

	# 3. 标记敌人脚下的旋涌紫藤毒印云（第 1 幕蓄毒）与第 2 幕丰盈多层紫藤毒爆云团
	for se: _SealEntry in _seal_entries:
		var sp: Vector2 = _resolve_seal_local_pos(se)
		if in_zigzag:
			if age < se.unlock_time:
				continue
			var enter_u: float = clampf((age - se.unlock_time) / 0.15, 0.0, 1.0)
			var enter_e: float = 1.0 - pow(1.0 - enter_u, 2.6)
			var pulse: float = 1.0 + 0.07 * sin(age * 11.0 + se.rot_seed)
			var seal_diam: float = 132.0 * se.scale_mult * lerpf(0.46, 1.0, enter_e) * pulse
			var sa: float = enter_e * op
			_behind_layer.draw_circle(sp, seal_diam * 0.36, Color(0.52, 0.16, 0.86, 0.18 * sa))
			_draw_wisteria_mist_sprite(
				_behind_layer,
				sp,
				seal_diam,
				se.rot_seed + age * 1.15,
				Color(1.08, 0.94, 1.18, 0.78 * sa)
			)
			_draw_wisteria_mist_sprite(
				_behind_layer,
				sp,
				seal_diam * 0.68,
				-se.rot_seed - age * 1.55,
				Color(0.88, 1.18, 1.20, 0.30 * sa)
			)
		elif det_t < 0.78:
			var bt: float = clampf(det_t / 0.78, 0.0, 1.0)
			var be: float = 1.0 - pow(1.0 - bt, 2.8)
			var bf: float = (1.0 - smoothstep(0.32, 1.0, bt)) * op
			if bf <= 0.01:
				continue
			var base_diam: float = lerpf(86.0, 242.0, be) * se.scale_mult
			_behind_layer.draw_circle(sp, base_diam * 0.40, Color(0.56, 0.16, 0.92, 0.20 * bf))
			# 外层皇室紫罗兰毒雾主云团
			_draw_wisteria_mist_sprite(
				_behind_layer,
				sp,
				base_diam,
				se.rot_seed + bt * 0.85,
				Color(1.08, 0.96, 1.18, 0.88 * bf)
			)
			# 中层兰花品红逆旋体积云
			_draw_wisteria_mist_sprite(
				_behind_layer,
				sp + Vector2.from_angle(se.rot_seed) * (16.0 * be),
				base_diam * 0.74,
				-se.rot_seed - bt * 1.25,
				Color(1.16, 0.86, 1.18, 0.54 * bf)
			)
			# 内核薄荷紫藤辉光芯雾
			_draw_wisteria_mist_sprite(
				_behind_layer,
				sp,
				base_diam * 0.48,
				se.rot_seed * 1.7 + bt * 1.60,
				Color(0.88, 1.20, 1.20, 0.38 * bf)
			)

	# 4. 第 3 幕高潮名场面：主角正后方紫藤花雾圣域 + 巨型绘风燕尾蝶双翼展开（紧贴实时主角位置！）
	if not in_zigzag:
		var open_u: float = clampf(det_t / 0.20, 0.0, 1.0)
		var elastic_open: float = 1.0 - pow(1.0 - open_u, 3.0)
		if open_u > 0.65 and open_u < 1.0:
			var bump: float = sin(((open_u - 0.65) / 0.35) * PI)
			elastic_open += 0.045 * bump
		var wing_alpha: float = (1.0 - clampf((det_t - 0.66) / 0.34, 0.0, 1.0)) * op
		if wing_alpha > 0.01:
			# 蝶翼底层柔和双旋紫藤花雾圣域（把巨型蝶翼与蝴蝶忍主体柔美托起）
			var aura_diam: float = lerpf(190.0, 445.0, minf(elastic_open, 1.0))
			_behind_layer.draw_circle(hero_anchor + Vector2(0.0, -10.0), aura_diam * 0.44, Color(0.46, 0.14, 0.82, 0.18 * wing_alpha))
			_draw_wisteria_mist_sprite(
				_behind_layer,
				hero_anchor + Vector2(0.0, -12.0),
				aura_diam,
				_finisher_seed + det_t * 0.65,
				Color(1.08, 0.90, 1.18, 0.42 * wing_alpha)
			)
			_draw_wisteria_mist_sprite(
				_behind_layer,
				hero_anchor + Vector2(0.0, -16.0),
				aura_diam * 0.66,
				-_finisher_seed - det_t * 0.92,
				Color(0.86, 1.18, 1.20, 0.26 * wing_alpha)
			)
			# 巨型绘风燕尾蝶光翼（严格位于蝴蝶忍身后 z=44，让 Q 版正脸 100% 清晰！）
			_draw_giant_butterfly_wing_halo(elastic_open, wing_alpha, hero_anchor, _behind_layer)

## 前景绘制（z=95）：弧形绘风新月剑气浪、高清日轮刀穿刺与收刃定格、毒印环绕蝶、飞舞燕尾蝶群与飘散紫藤花雾。
func _draw() -> void:
	if not _is_active or _local_waypoints.size() < LEG_COUNT + 1:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var in_zigzag: bool = age < ZIGZAG_DUR
	var det_t: float = clampf((age - ZIGZAG_DUR) / DETONATE_DUR, 0.0, 1.0)
	var trail_fade: float = 1.0 if in_zigzag else (1.0 - clampf(det_t / 0.18, 0.0, 1.0))
	var hero_anchor: Vector2 = get_finisher_anchor_local()

	# 1. 第 1 幕：沿 6 段弧形 Z 字路径铺展的修长绘风新月剑气浪（每段 1 道 + 0.30s 利落消散，绝不重叠成椭圆圈）
	if trail_fade > 0.01:
		for st: _SlashStamp in _slash_stamps:
			if age < st.spawn_time:
				continue
			var s_age: float = age - st.spawn_time
			var life_t: float = clampf(s_age / 0.30, 0.0, 1.0)
			if life_t >= 1.0:
				continue
			var pop_u: float = clampf(s_age / 0.075, 0.0, 1.0)
			var pop_e: float = 1.0 - pow(1.0 - pop_u, 2.6)
			var fade_out: float = 1.0 - smoothstep(0.32, 1.0, life_t)
			var sa: float = pop_e * fade_out * trail_fade * op
			if sa <= 0.01:
				continue
			var drift_pos: Vector2 = st.pos + st.tangent * (38.0 * life_t)
			var cur_len: float = st.length_px * lerpf(0.56, 1.08, pop_e)
			var cur_h: float = st.height_scale * lerpf(0.84, 1.0, pop_e) * (1.0 - 0.18 * life_t)
			# 克制 HDR（1.02-1.22），单层利落绘风新月浪保留薄荷青锋缘与紫罗兰笔触，杜绝叠圈！
			var main_col: Color = Color(1.10, 1.00, 1.22, 0.78 * sa) if not st.mint_shift else Color(0.94, 1.16, 1.22, 0.74 * sa)
			_draw_slash_sprite(self, drift_pos, st.angle, cur_len, cur_h, st.flip_y, main_col, 0.86)

		# 当前激活弧段：540px 高清蝴蝶忍日轮刀疾驰突刺 + 双色半透明残影 + 柔美剑尖绘风突刺光浪
		if in_zigzag:
			var cur_leg: int = clampi(int(floorf(age / LEG_DUR)), 0, LEG_COUNT - 1)
			var leg_p: float = clampf((age - float(cur_leg) * LEG_DUR) / LEG_DUR, 0.0, 1.0)
			var leg_eased: float = 1.0 - pow(1.0 - leg_p, 2.35)
			var cur_tip: Vector2 = _eval_leg_point(cur_leg, leg_eased)
			var cur_dir: Vector2 = _eval_leg_tangent(cur_leg, leg_eased)
			var seg_ang: float = cur_dir.angle()
			var bow_sign: float = 1.0 if (_leg_bows[cur_leg] >= 0.0) else -1.0
			# 向左突刺时镜像 Y 轴，确保虫柱日轮刀特有的上方蜂刺刀尖刃口始终朝上
			var thrust_sy: float = -1.18 if cur_dir.x < -0.10 else 1.18

			# 2 层紫藤/薄荷半透明残影日轮刀
			_draw_katana_ghost(
				self,
				cur_tip - cur_dir * 116.0,
				seg_ang,
				_KATANA_THRUST_LEN_PX,
				thrust_sy,
				0.94,
				Color(1.18, 0.68, 1.38, 0.28 * op)
			)
			_draw_katana_ghost(
				self,
				cur_tip - cur_dir * 58.0,
				seg_ang,
				_KATANA_THRUST_LEN_PX,
				thrust_sy,
				0.94,
				Color(0.76, 1.26, 1.26, 0.40 * op)
			)
			# 高清日轮刀本体（附紫藤柔光与暗墨立体底衬）
			_draw_hero_katana(self, cur_tip, seg_ang, _KATANA_THRUST_LEN_PX, thrust_sy, 0.94, op, true)
			# 刀尖绘风突刺破风新月光浪（修长紧致锋面包裹针锋刀尖推进，零线条十字！）
			var tip_pulse: float = 0.78 + 0.22 * sin(leg_p * PI)
			_draw_slash_sprite(
				self,
				cur_tip + cur_dir * 12.0,
				seg_ang,
				196.0 * tip_pulse,
				0.42,
				bow_sign,
				Color(1.14, 1.08, 1.26, 0.74 * op),
				0.90
			)
			_draw_wisteria_mist_sprite(
				self,
				cur_tip,
				64.0 * tip_pulse,
				seg_ang + age * 4.0,
				Color(1.18, 1.06, 1.28, 0.50 * op)
			)

	# 2. 标记敌人前景：第 1 幕环绕荧光迷你绘风燕尾蝶 → 第 2 幕毒爆飞散燕尾蝶与柔光气浪
	for se: _SealEntry in _seal_entries:
		var sp: Vector2 = _resolve_seal_local_pos(se)
		if in_zigzag:
			if age < se.unlock_time:
				continue
			var s_enter: float = clampf((age - se.unlock_time) / 0.14, 0.0, 1.0)
			var sa: float = s_enter * op
			var orbit_r: float = (36.0 + 4.0 * sin(age * 9.0 + se.rot_seed)) * se.scale_mult
			for oi: int in range(2):
				var o_ang: float = se.rot_seed + age * 3.4 + float(oi) * PI
				var b_pos: Vector2 = sp + Vector2.from_angle(o_ang) * orbit_r + Vector2(0.0, -8.0)
				var b_head: float = o_ang + PI * 0.5
				var b_flap: float = 0.40 + 0.60 * absf(sin(age * 19.0 + se.rot_seed + float(oi) * 1.7))
				_draw_butterfly_sprite(self, b_pos, b_head, 36.0 * se.scale_mult, b_flap, 0.92 * sa, oi == 1)
		elif det_t < 0.78:
			var bt: float = clampf(det_t / 0.78, 0.0, 1.0)
			var be: float = 1.0 - pow(1.0 - bt, 2.5)
			var bf: float = (1.0 - smoothstep(0.40, 1.0, bt)) * op
			if bf <= 0.01:
				continue
			# 2 段对称向外扩散的修长新月紫藤冲击波（窄弧高动感，绝无机械圆环/椭圆圈）
			if bt < 0.45:
				var w_fade: float = (1.0 - bt / 0.45) * 0.34 * op
				var w_dist: float = lerpf(24.0, 96.0, be) * se.scale_mult
				for wi: int in range(2):
					var wa: float = se.rot_seed + float(wi) * PI + bt * 0.45
					var w_pos: Vector2 = sp + Vector2.from_angle(wa) * w_dist
					_draw_slash_sprite(
						self,
						w_pos,
						wa,
						128.0 * se.scale_mult,
						0.46,
						1.0 if wi == 0 else -1.0,
						Color(1.12, 1.00, 1.24, w_fade) if wi == 0 else Color(0.86, 1.20, 1.22, w_fade * 0.90),
						0.86
					)
			# 每处毒爆翩然散出 3 只绘风燕尾蝶
			for bi: int in range(se.burst_angles.size()):
				var ba: float = se.burst_angles[bi]
				var dist_out: float = lerpf(14.0, 118.0 * se.scale_mult, be)
				var b_pos: Vector2 = sp + Vector2.from_angle(ba) * dist_out + Vector2(0.0, -bt * 52.0)
				var b_flap: float = 0.38 + 0.62 * absf(sin(age * 18.0 + se.rot_seed + float(bi) * 1.9))
				var b_sz: float = lerpf(44.0, 34.0, bt) * se.scale_mult
				_draw_butterfly_sprite(self, b_pos, ba, b_sz, b_flap, bf, (bi % 2 == 1))

	# 3. 第 3 幕高潮收刃定格：双侧向外绽放的新月紫青风弧 + 飘散紫藤花雾片 + 580px 高清日轮刀霸气斜举！
	if not in_zigzag:
		# 3a. 开幕 0.42s 内随蝶翼展开向左右优雅绽放的修长新月气浪（窄弧朝外，绝不抢戏巨型蝶翼！）
		if det_t < 0.42:
			var gust_t: float = clampf(det_t / 0.42, 0.0, 1.0)
			var gust_e: float = 1.0 - pow(1.0 - gust_t, 2.8)
			var gust_a: float = clampf(gust_t / 0.14, 0.0, 1.0) * (1.0 - smoothstep(0.28, 1.0, gust_t)) * 0.30 * op
			var gust_r: float = lerpf(155.0, 325.0, gust_e)
			for side_i: int in range(2):
				var ga: float = (-0.24 if side_i == 0 else PI + 0.24) + (0.26 if side_i == 0 else -0.26) * gust_t
				var g_pos: Vector2 = hero_anchor + Vector2.from_angle(ga) * gust_r
				var g_col: Color = Color(1.10, 0.98, 1.24, gust_a) if side_i == 0 else Color(0.84, 1.20, 1.22, gust_a * 0.92)
				_draw_slash_sprite(self, g_pos, ga, 240.0, 0.48, 1.0 if side_i == 0 else -1.0, g_col, 0.86)

		# 3b. 飘散的柔光紫藤花雾片（随主角实时位移并轻盈升腾）
		for cw: _ClimaxWisp in _climax_wisps:
			var w_elapsed: float = (age - ZIGZAG_DUR) - cw.delay
			if w_elapsed <= 0.0:
				continue
			var wt: float = clampf(w_elapsed / (DETONATE_DUR - cw.delay), 0.0, 1.0)
			var we: float = 1.0 - pow(1.0 - wt, 2.2)
			var wa: float = clampf(wt / 0.14, 0.0, 1.0) * (1.0 - smoothstep(0.45, 1.0, wt)) * 0.58 * op
			if wa <= 0.01:
				continue
			var w_pos: Vector2 = hero_anchor + cw.offset + cw.vel * (we * 0.85)
			var w_diam: float = cw.diameter * lerpf(0.62, 1.12, we)
			var w_rot: float = cw.base_rot + cw.rot_speed * w_elapsed
			var w_col: Color
			if cw.tone == 0:
				w_col = Color(1.10, 0.94, 1.20, wa)
			elif cw.tone == 1:
				w_col = Color(1.16, 0.86, 1.18, wa * 0.92)
			else:
				w_col = Color(0.86, 1.20, 1.20, wa * 0.86)
			_draw_wisteria_mist_sprite(self, w_pos, w_diam, w_rot, w_col, Vector2(1.16, 0.78))

		# 3c. 580px 高清蝴蝶忍日轮刀收刃定格（紧贴蝴蝶忍右侧斜举，100% 不遮挡萌脸！）
		var pose_enter: float = clampf(det_t / 0.15, 0.0, 1.0)
		var pose_e: float = 1.0 - pow(1.0 - pose_enter, 3.0)
		var pose_alpha: float = (1.0 - clampf((det_t - 0.68) / 0.32, 0.0, 1.0)) * op
		if pose_alpha > 0.01:
			var pose_ang: float = lerpf(-1.12, -0.56, pose_e)
			var float_y: float = -9.0 * sin(det_t * PI)
			var blade_anchor: Vector2 = hero_anchor + Vector2(58.0, 22.0 + float_y)
			# 入场瞬间附带一道轻微残影，强化挥刀定格的干脆收刃感
			if pose_enter < 0.85:
				var ghost_a: float = (1.0 - pose_enter / 0.85) * 0.34 * pose_alpha
				_draw_katana_ghost(
					self,
					blade_anchor,
					pose_ang - 0.16,
					_KATANA_FINISHER_LEN_PX,
					1.20,
					0.14,
					Color(0.80, 1.24, 1.24, ghost_a)
				)
			_draw_hero_katana(self, blade_anchor, pose_ang, _KATANA_FINISHER_LEN_PX, 1.20, 0.14, pose_alpha, true)

			# 蝶翼护手与针锋刀尖的柔光星辉（纯绘风贴图微光，零硬线十字）
			var glint_s: float = sin(clampf(det_t / 0.62, 0.0, 1.0) * PI)
			if glint_s > 0.04:
				var b_dir: Vector2 = Vector2.from_angle(pose_ang)
				var tsuba_pt: Vector2 = blade_anchor + b_dir * (_KATANA_FINISHER_LEN_PX * 0.04)
				var tip_pt: Vector2 = blade_anchor + b_dir * (_KATANA_FINISHER_LEN_PX * 0.84)
				_draw_wisteria_mist_sprite(
					self,
					tsuba_pt,
					68.0 * glint_s,
					det_t * 1.8,
					Color(0.88, 1.24, 1.24, 0.52 * glint_s * pose_alpha)
				)
				_draw_slash_sprite(
					self,
					tip_pt,
					pose_ang,
					118.0 * glint_s,
					0.56,
					1.0,
					Color(1.22, 1.14, 1.32, 0.62 * glint_s * pose_alpha),
					0.86
				)
				_draw_wisteria_mist_sprite(
					self,
					tip_pt,
					58.0 * glint_s,
					-det_t * 2.4,
					Color(1.18, 1.10, 1.30, 0.52 * glint_s * pose_alpha)
				)

	# 4. 贯穿全三幕的漫天绘风燕尾蝶群（自动朝向曲线飞行切线，振翅柔和舒展）
	for bf: _ButterflyActor in _butterflies:
		if age < bf.spawn_time:
			continue
		var b_age: float = age - bf.spawn_time
		var b_t: float = clampf(b_age / bf.duration, 0.0, 1.0)
		if b_t >= 1.0:
			continue
		var b_fade: float = clampf(b_age / 0.09, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, b_t)) * op
		if b_fade <= 0.01:
			continue
		var base_anchor: Vector2 = hero_anchor if bf.anchor_to_hero else Vector2.ZERO
		var cur_prog: float = 1.0 - pow(1.0 - b_t, 1.70)
		var prev_prog: float = 1.0 - pow(1.0 - maxf(b_t - 0.04, 0.0), 1.70)
		var wobble: Vector2 = Vector2(
			sin(age * bf.curve_freq + bf.phase) * bf.curve_amp,
			cos(age * (bf.curve_freq * 0.82) + bf.phase) * (bf.curve_amp * 0.84)
		)
		var prev_wobble: Vector2 = Vector2(
			sin((age - 0.04) * bf.curve_freq + bf.phase) * bf.curve_amp,
			cos((age - 0.04) * (bf.curve_freq * 0.82) + bf.phase) * (bf.curve_amp * 0.84)
		)
		var b_pos: Vector2 = base_anchor + bf.origin + bf.vel * (cur_prog * 0.92) + wobble
		var prev_pos: Vector2 = base_anchor + bf.origin + bf.vel * (prev_prog * 0.92) + prev_wobble
		var move_vec: Vector2 = b_pos - prev_pos
		var heading: float = move_vec.angle() if move_vec.length_squared() > 0.01 else bf.vel.angle()
		# 蝶尾微弱荧光磷粉软雾（替代生硬线条尾迹）
		_draw_wisteria_mist_sprite(
			self,
			prev_pos,
			bf.size_px * 0.62,
			heading,
			Color(0.84, 1.18, 1.20, 0.22 * b_fade) if bf.mint_accent else Color(1.12, 0.92, 1.20, 0.22 * b_fade)
		)
		var flap: float = 0.38 + 0.62 * absf(sin(age * bf.flap_speed + bf.phase))
		var b_sz: float = bf.size_px * (1.0 - b_t * 0.22)
		_draw_butterfly_sprite(self, b_pos, heading, b_sz, flap, b_fade, bf.mint_accent)

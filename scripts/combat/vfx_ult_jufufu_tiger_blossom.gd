class_name UltJufufuTigerVFX
extends Node2D
## 橘福福专属奥义【虎威焚天 · 烈焰虎爪狂舞】三幕式厚涂体积火特效（1.22s，严格追踪主角实时锚点）。
##
## 五层深度渲染架构（绝无纯线稿、绝无几何线框、绝不遮挡主角立绘）：
## - 本节点 self（z_index=45, MIX）：焦暖热浪底晕 + 中心暖红底雾 + 翻涌体积烈焰火云阵（位于敌人 z=48 与主角 z=50 下方）；
## - _backdrop_layer（z_index=49, MIX）：严格位于普通敌人（z=48）上方、主角（z=50）下方，绘制咆哮烈焰虎灵与环绕虎颈的厚涂火云披风，
##   确保橘福福 Q 版正脸永远清晰立于正中；
## - _huwei_layer（z_index=58, MIX）：独立伴生道具层，高于精英（52）与 Boss（56），固定落位于橘福福清朗侧翼（不遮挡主角正中），
##   自带赤金轮廓辉光让黑金机械虎威锅在全三幕均清晰霸气；
## - _foreground_layer（z_index=90, MIX）：三连厚涂烈焰虎爪斩弧与赤金残影（横扫敌人与 Boss 上方，左右交替+交叉交叠狂舞）；
## - _additive_layer（z_index=91, ADD）：克制 HDR（1.05–1.62）柔光火缘高光与 36 枚螺旋上升的炽金火星余烬。

const HUWEI_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_huwei.png"
const CLAW_SLASH_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_claw_slash.png"
const FIRE_CLOUD_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_fire_cloud.png"
const TIGER_SPIRIT_TEX_PATH: String = "res://assets/art/vfx_ult_jufufu_tiger_spirit.png"

const TOTAL_DUR: float = 1.22
const ACT1_IMPACT_TIME: float = 0.12
const ACT1_END: float = 0.26
const SLAM2_TIME: float = 0.51
const ACT2_END: float = 0.74

const Z_GROUND_CLOUDS: int = 45
const Z_HERO_BACKDROP: int = 49
const Z_HUWEI_COMPANION: int = 58
const Z_CLAW_FOREGROUND: int = 90
const Z_ADDITIVE_GLOW: int = 91

## 4 阶克制烈焰色板（Forward+ Glow 友好，最大 HDR 严格 <= 1.62，杜绝刺眼死白过曝）
const COL_CHARCOAL: Color = Color(0.14, 0.04, 0.02, 1.0)
const COL_CRIMSON: Color = Color(1.18, 0.24, 0.10, 1.0)
const COL_VERMILION: Color = Color(1.36, 0.48, 0.12, 1.0)
const COL_AMBER: Color = Color(1.48, 0.84, 0.24, 1.0)
const COL_GOLD_SPARK: Color = Color(1.62, 1.24, 0.48, 1.0)
const COL_IVORY_CORE: Color = Color(1.64, 1.46, 0.92, 1.0)

static var _soft_glow_tex: ImageTexture = null


class _FireCloudPuff extends RefCounted:
	var base_angle: float = 0.0
	var start_dist: float = 120.0
	var end_dist: float = 260.0
	var orbit_speed: float = 0.18
	var start_size: float = 150.0
	var end_size: float = 250.0
	var rot0: float = 0.0
	var spin: float = 0.45
	var spawn_time: float = 0.10
	var duration: float = 0.92
	var phase: float = 0.0
	var is_inner: bool = true
	var warm_bias: float = 0.5


class _ClawSlashEvent extends RefCounted:
	var start_time: float = 0.26
	var duration: float = 0.34
	var local_offset: Vector2 = Vector2.ZERO
	var lunge_vec: Vector2 = Vector2.ZERO
	var rot_start: float = 0.0
	var rot_end: float = 0.0
	var width_px: float = 430.0
	var flip_x: float = 1.0
	var flip_y: float = 1.0
	var alpha_mult: float = 1.0
	var is_echo: bool = false
	var wake_angles: PackedFloat32Array = PackedFloat32Array()
	var wake_offsets: PackedVector2Array = PackedVector2Array()
	var wake_sizes: PackedFloat32Array = PackedFloat32Array()


class _EmberParticle extends RefCounted:
	var spawn_time: float = 0.12
	var duration: float = 0.52
	var start_offset: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var lift_speed: float = 140.0
	var swirl_amp: float = 18.0
	var swirl_freq: float = 7.0
	var phase: float = 0.0
	var length_px: float = 26.0
	var width_px: float = 6.5
	var is_golden: bool = true


class _HuweiState extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var base_pos: Vector2 = Vector2.ZERO
	var y_off: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	var rot: float = 0.0
	var alpha: float = 1.0
	var drop: float = 0.0


var age: float = 0.0
var aim_angle: float = 0.0
var effect_radius: float = 580.0
var follow_target: Node2D = null

var _active: bool = false
var _facing_sign: float = 1.0
var _radius_scale: float = 1.0
var _last_anchor_local: Vector2 = Vector2.ZERO

var _huwei_tex: Texture2D = null
var _claw_tex: Texture2D = null
var _fire_cloud_tex: Texture2D = null
var _tiger_spirit_tex: Texture2D = null

var _backdrop_layer: Node2D = null
var _huwei_layer: Node2D = null
var _foreground_layer: Node2D = null
var _additive_layer: Node2D = null

var _ground_clouds: Array[_FireCloudPuff] = []
var _claw_events: Array[_ClawSlashEvent] = []
var _embers: Array[_EmberParticle] = []

var _sfx_slam_played: bool = false
var _sfx_slash_played: Array[bool] = [false, false, false]
var _sfx_roar_played: bool = false
var _slam2_triggered: bool = false
var _on_slam2_callback: Callable = Callable()


func _init() -> void:
	z_as_relative = false
	z_index = Z_GROUND_CLOUDS


func _ready() -> void:
	_ensure_layers()


func _exit_tree() -> void:
	_active = false
	follow_target = null
	_on_slam2_callback = Callable()


func _ensure_layers() -> void:
	if _backdrop_layer == null or not is_instance_valid(_backdrop_layer):
		_backdrop_layer = Node2D.new()
		_backdrop_layer.name = "JufufuHeroBackdropLayer"
		_backdrop_layer.z_as_relative = false
		_backdrop_layer.z_index = Z_HERO_BACKDROP
		_backdrop_layer.draw.connect(_on_draw_backdrop)
		add_child(_backdrop_layer)

	if _huwei_layer == null or not is_instance_valid(_huwei_layer):
		_huwei_layer = Node2D.new()
		_huwei_layer.name = "JufufuHuweiCompanionLayer"
		_huwei_layer.z_as_relative = false
		_huwei_layer.z_index = Z_HUWEI_COMPANION
		_huwei_layer.draw.connect(_on_draw_huwei)
		add_child(_huwei_layer)

	if _foreground_layer == null or not is_instance_valid(_foreground_layer):
		_foreground_layer = Node2D.new()
		_foreground_layer.name = "JufufuClawForegroundLayer"
		_foreground_layer.z_as_relative = false
		_foreground_layer.z_index = Z_CLAW_FOREGROUND
		_foreground_layer.draw.connect(_on_draw_foreground)
		add_child(_foreground_layer)

	if _additive_layer == null or not is_instance_valid(_additive_layer):
		var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_additive_layer = Node2D.new()
		_additive_layer.name = "JufufuAdditiveGlowLayer"
		_additive_layer.z_as_relative = false
		_additive_layer.z_index = Z_ADDITIVE_GLOW
		_additive_layer.material = add_mat
		_additive_layer.draw.connect(_on_draw_additive)
		add_child(_additive_layer)


func _queue_redraw_all() -> void:
	queue_redraw()
	if _backdrop_layer != null and is_instance_valid(_backdrop_layer):
		_backdrop_layer.queue_redraw()
	if _huwei_layer != null and is_instance_valid(_huwei_layer):
		_huwei_layer.queue_redraw()
	if _foreground_layer != null and is_instance_valid(_foreground_layer):
		_foreground_layer.queue_redraw()
	if _additive_layer != null and is_instance_valid(_additive_layer):
		_additive_layer.queue_redraw()


static func _get_soft_glow_tex() -> ImageTexture:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	const SIZE: int = 128
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(SIZE * SIZE * 4)
	var half: float = float(SIZE - 1) * 0.5
	var idx: int = 0
	for y: int in range(SIZE):
		var dy: float = (float(y) - half) / half
		for x: int in range(SIZE):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var gauss: float = exp(-4.4 * r * r)
			var edge_t: float = clampf((r - 0.65) / 0.35, 0.0, 1.0)
			var smooth_edge: float = 1.0 - (edge_t * edge_t * (3.0 - 2.0 * edge_t))
			var alpha: float = clampf(gauss * smooth_edge, 0.0, 1.0)
			buf[idx] = 255
			buf[idx + 1] = 255
			buf[idx + 2] = 255
			buf[idx + 3] = int(roundf(alpha * 255.0))
			idx += 4
	var img: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, buf)
	_soft_glow_tex = ImageTexture.create_from_image(img)
	return _soft_glow_tex


func _load_vfx_tex(path: String) -> Texture2D:
	var tex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(path)
	if tex != null:
		return tex
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			var typed_tex: Texture2D = loaded
			if typed_tex.get_width() > 0 and typed_tex.get_height() > 0:
				return typed_tex
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var disk_img: Image = Image.load_from_file(abs_path)
		if disk_img != null and not disk_img.is_empty() and disk_img.get_width() > 0:
			return ImageTexture.create_from_image(disk_img)
	return null


func _ensure_textures() -> void:
	if _huwei_tex == null:
		_huwei_tex = _load_vfx_tex(HUWEI_TEX_PATH)
	if _claw_tex == null:
		_claw_tex = _load_vfx_tex(CLAW_SLASH_TEX_PATH)
	if _fire_cloud_tex == null:
		_fire_cloud_tex = _load_vfx_tex(FIRE_CLOUD_TEX_PATH)
	if _tiger_spirit_tex == null:
		_tiger_spirit_tex = _load_vfx_tex(TIGER_SPIRIT_TEX_PATH)


## 激活橘福福奥义特效（严格对齐三幕式编排与实时锚点追踪契约，可选绑定第 2 砸回调）。
func activate(
	origin: Vector2,
	p_aim_angle: float = 0.0,
	p_radius_px: float = 580.0,
	p_follow_target: Node2D = null,
	seed_val: int = 202,
	p_on_slam2: Callable = Callable()
) -> void:
	_ensure_layers()
	_ensure_textures()

	global_position = origin
	aim_angle = p_aim_angle
	effect_radius = clampf(p_radius_px, 340.0, 760.0)
	_radius_scale = clampf(effect_radius / 580.0, 0.78, 1.14)
	follow_target = p_follow_target
	_last_anchor_local = (follow_target.global_position - origin) if (follow_target != null and is_instance_valid(follow_target)) else Vector2.ZERO
	_facing_sign = -1.0 if cos(aim_angle) < -0.05 else 1.0

	age = 0.0
	_active = true
	_sfx_slam_played = false
	_sfx_slash_played = [false, false, false]
	_sfx_roar_played = false
	_slam2_triggered = false
	_on_slam2_callback = p_on_slam2

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	_build_ground_clouds(rng)
	_build_claw_flurry(rng)
	_build_embers(rng)
	_queue_redraw_all()


## 对象池回收清理：立刻解除对外部 Node2D 的引用并取消未触发回调，杜绝悬空或跨局串用。
func on_pool_released() -> void:
	_active = false
	follow_target = null
	_on_slam2_callback = Callable()
	_slam2_triggered = false
	_last_anchor_local = Vector2.ZERO
	age = 0.0
	_ground_clouds.clear()
	_claw_events.clear()
	_embers.clear()
	_queue_redraw_all()


## 返回实时跟随主角的局部锚点偏移（主角移动时平滑/精确同步，供测试与渲染共用）。
func get_anchor_local() -> Vector2:
	if follow_target != null and is_instance_valid(follow_target):
		_last_anchor_local = follow_target.global_position - global_position
	return _last_anchor_local


func _build_ground_clouds(rng: RandomNumberGenerator) -> void:
	_ground_clouds.clear()
	# 内圈 6 团错落体积火云（半径 85–155px 错峰排布，配合中心暖雾自然连成一片火海、杜绝空心花环感）
	for i: int in range(6):
		var c: _FireCloudPuff = _FireCloudPuff.new()
		c.base_angle = (TAU * float(i) / 6.0) + rng.randf_range(-0.22, 0.22)
		var is_tight: bool = (i % 2 == 0)
		c.start_dist = (rng.randf_range(85.0, 108.0) if is_tight else rng.randf_range(118.0, 152.0)) * _radius_scale
		c.end_dist = (rng.randf_range(148.0, 192.0) if is_tight else rng.randf_range(198.0, 255.0)) * _radius_scale
		c.orbit_speed = (0.28 if (i & 1) == 0 else -0.24) * rng.randf_range(0.85, 1.15)
		c.start_size = rng.randf_range(118.0, 154.0) * _radius_scale
		c.end_size = rng.randf_range(218.0, 272.0) * _radius_scale
		c.rot0 = rng.randf_range(0.0, TAU)
		c.spin = (1.0 if (i & 1) == 0 else -1.0) * rng.randf_range(0.42, 0.72)
		c.spawn_time = 0.09 + rng.randf_range(0.0, 0.045)
		c.duration = rng.randf_range(0.96, 1.10)
		c.phase = rng.randf_range(0.0, TAU)
		c.is_inner = true
		c.warm_bias = rng.randf_range(0.55, 1.0)
		_ground_clouds.append(c)

	# 外圈 8 团翻涌烈焰云团：大半径铺开形成极具压迫感的厚涂火海
	for j: int in range(8):
		var c2: _FireCloudPuff = _FireCloudPuff.new()
		c2.base_angle = (TAU * float(j) / 8.0) + 0.36 + rng.randf_range(-0.18, 0.18)
		c2.start_dist = rng.randf_range(155.0, 205.0) * _radius_scale
		c2.end_dist = rng.randf_range(295.0, 385.0) * _radius_scale
		c2.orbit_speed = (-0.20 if (j & 1) == 0 else 0.18) * rng.randf_range(0.85, 1.15)
		c2.start_size = rng.randf_range(138.0, 178.0) * _radius_scale
		c2.end_size = rng.randf_range(250.0, 325.0) * _radius_scale
		c2.rot0 = rng.randf_range(0.0, TAU)
		c2.spin = (-1.0 if (j & 1) == 0 else 1.0) * rng.randf_range(0.32, 0.62)
		c2.spawn_time = 0.12 + float(j % 4) * 0.032
		c2.duration = rng.randf_range(0.95, 1.08)
		c2.phase = rng.randf_range(0.0, TAU)
		c2.is_inner = false
		c2.warm_bias = rng.randf_range(0.25, 0.85)
		_ground_clouds.append(c2)


func _build_claw_flurry(rng: RandomNumberGenerator) -> void:
	_claw_events.clear()
	var s: float = _radius_scale
	# 贴图 vfx_ult_jufufu_claw_slash.png (512x384) 默认形态为向上拱起(∩)、自左向右顺时针挥砍的三连烈焰虎爪；
	# 利用凹面始终朝向正中橘福福的构图，延长第 1/2 爪驻留（0.44s）令错峰三连交叉斩在画面中极具连招张力！

	# 第 1 爪（0.26s，持续 0.44s）：左侧外拱顺时针猛劈（凸背朝左上外侧，凹面护住中心橘福福）
	var sl1: _ClawSlashEvent = _ClawSlashEvent.new()
	sl1.start_time = 0.26
	sl1.duration = 0.44
	sl1.local_offset = Vector2(-186.0 * s, -16.0 * s)
	sl1.lunge_vec = Vector2(-24.0 * s, -22.0 * s)
	sl1.rot_start = -1.36
	sl1.rot_end = -0.92
	sl1.width_px = 442.0 * s
	sl1.flip_x = 1.0
	sl1.flip_y = 1.0
	sl1.alpha_mult = 0.96
	sl1.is_echo = false
	_populate_slash_wake(sl1, rng, 3)
	_claw_events.append(sl1)

	# 第 2 爪（0.41s，持续 0.44s）：右侧镜像外拱逆时针回扫（与第 1 爪交叠形成对称双翼撕裂）
	var sl2: _ClawSlashEvent = _ClawSlashEvent.new()
	sl2.start_time = 0.41
	sl2.duration = 0.44
	sl2.local_offset = Vector2(186.0 * s, -16.0 * s)
	sl2.lunge_vec = Vector2(24.0 * s, -22.0 * s)
	sl2.rot_start = 1.36
	sl2.rot_end = 0.92
	sl2.width_px = 468.0 * s
	sl2.flip_x = -1.0
	sl2.flip_y = 1.0
	sl2.alpha_mult = 0.98
	sl2.is_echo = false
	_populate_slash_wake(sl2, rng, 3)
	_claw_events.append(sl2)

	# 第 3 爪主弧（0.56s，持续 0.40s）：高位拱顶横贯斩（拱起于橘福福上方 y=-74px，横扫正面全场不盖主角正脸）
	var aim_bias: float = clampf(sin(aim_angle) * 0.16, -0.16, 0.16)
	var sl3a: _ClawSlashEvent = _ClawSlashEvent.new()
	sl3a.start_time = 0.56
	sl3a.duration = 0.40
	sl3a.local_offset = Vector2(_facing_sign * 16.0 * s, -74.0 * s)
	sl3a.lunge_vec = Vector2(_facing_sign * 34.0 * s, -12.0 * s)
	sl3a.rot_start = -0.34 * _facing_sign + aim_bias
	sl3a.rot_end = 0.10 * _facing_sign + aim_bias
	sl3a.width_px = 532.0 * s
	sl3a.flip_x = _facing_sign
	sl3a.flip_y = 1.0
	sl3a.alpha_mult = 0.96
	sl3a.is_echo = false
	_populate_slash_wake(sl3a, rng, 3)
	_claw_events.append(sl3a)

	# 第 3 爪交叉回声（0.59s，持续 0.38s）：下位倒拱反扫（倒拱于橘福福下方 y=+70px，与高位主弧交汇成炽烈双爪结界）
	var sl3b: _ClawSlashEvent = _ClawSlashEvent.new()
	sl3b.start_time = 0.59
	sl3b.duration = 0.38
	sl3b.local_offset = Vector2(-_facing_sign * 14.0 * s, 70.0 * s)
	sl3b.lunge_vec = Vector2(-_facing_sign * 30.0 * s, 12.0 * s)
	sl3b.rot_start = 0.34 * _facing_sign + aim_bias
	sl3b.rot_end = -0.10 * _facing_sign + aim_bias
	sl3b.width_px = 468.0 * s
	sl3b.flip_x = -_facing_sign
	sl3b.flip_y = -1.0
	sl3b.alpha_mult = 0.86
	sl3b.is_echo = true
	_populate_slash_wake(sl3b, rng, 2)
	_claw_events.append(sl3b)


func _populate_slash_wake(sl: _ClawSlashEvent, rng: RandomNumberGenerator, count: int) -> void:
	var angles: PackedFloat32Array = PackedFloat32Array()
	var offsets: PackedVector2Array = PackedVector2Array()
	var sizes: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(count):
		var frac: float = (float(i) / float(maxi(count - 1, 1))) - 0.5
		angles.append(rng.randf_range(0.0, TAU))
		offsets.append(Vector2(frac * sl.width_px * 0.52, rng.randf_range(-42.0, 42.0)))
		sizes.append(rng.randf_range(120.0, 175.0) * _radius_scale)
	sl.wake_angles = angles
	sl.wake_offsets = offsets
	sl.wake_sizes = sizes


func _build_embers(rng: RandomNumberGenerator) -> void:
	_embers.clear()
	var huwei_base: Vector2 = Vector2(-_facing_sign * 136.0 * _radius_scale, -20.0 * _radius_scale)

	# 1. 第 1 幕虎威砸地迸发 12 枚火星
	for i: int in range(12):
		var e: _EmberParticle = _EmberParticle.new()
		var ang: float = (TAU * float(i) / 12.0) + rng.randf_range(-0.18, 0.18)
		e.spawn_time = ACT1_IMPACT_TIME + rng.randf_range(0.0, 0.05)
		e.duration = rng.randf_range(0.46, 0.74)
		e.start_offset = huwei_base + Vector2(cos(ang) * 38.0, sin(ang) * 24.0)
		e.vel = Vector2(cos(ang) * rng.randf_range(140.0, 310.0), sin(ang) * rng.randf_range(95.0, 210.0))
		e.lift_speed = rng.randf_range(115.0, 225.0)
		e.swirl_amp = rng.randf_range(10.0, 22.0)
		e.swirl_freq = rng.randf_range(5.5, 9.0)
		e.phase = rng.randf_range(0.0, TAU)
		e.length_px = rng.randf_range(22.0, 38.0)
		e.width_px = rng.randf_range(4.8, 8.0)
		e.is_golden = (i % 3 != 0)
		_embers.append(e)

	# 2. 第 2 幕三连虎爪沿途飞溅 12 枚切线火星
	var slash_times: PackedFloat32Array = PackedFloat32Array([0.27, 0.42, 0.57])
	var slash_centers: PackedVector2Array = PackedVector2Array([
		Vector2(-175.0 * _radius_scale, -18.0),
		Vector2(175.0 * _radius_scale, -22.0),
		Vector2(_facing_sign * 25.0 * _radius_scale, -34.0),
	])
	for k: int in range(12):
		var group: int = k / 4
		var e2: _EmberParticle = _EmberParticle.new()
		var ang2: float = rng.randf_range(-PI, PI)
		e2.spawn_time = slash_times[group] + rng.randf_range(0.0, 0.06)
		e2.duration = rng.randf_range(0.38, 0.62)
		e2.start_offset = slash_centers[group] + Vector2(rng.randf_range(-80.0, 80.0), rng.randf_range(-56.0, 56.0))
		e2.vel = Vector2(cos(ang2) * rng.randf_range(180.0, 390.0), sin(ang2) * rng.randf_range(120.0, 260.0))
		e2.lift_speed = rng.randf_range(120.0, 240.0)
		e2.swirl_amp = rng.randf_range(12.0, 24.0)
		e2.swirl_freq = rng.randf_range(6.0, 10.5)
		e2.phase = rng.randf_range(0.0, TAU)
		e2.length_px = rng.randf_range(26.0, 44.0)
		e2.width_px = rng.randf_range(5.2, 8.6)
		e2.is_golden = (k % 2 == 0)
		_embers.append(e2)

	# 3. 第 3 幕烈焰虎灵咆哮螺旋升腾 12 枚炽金灵火火星
	for m: int in range(12):
		var e3: _EmberParticle = _EmberParticle.new()
		var ang3: float = (TAU * float(m) / 12.0) + rng.randf_range(-0.22, 0.22)
		var r3: float = rng.randf_range(78.0, 240.0) * _radius_scale
		e3.spawn_time = 0.72 + rng.randf_range(0.0, 0.12)
		e3.duration = rng.randf_range(0.38, 0.50)
		e3.start_offset = Vector2(cos(ang3) * r3, -65.0 + sin(ang3) * r3 * 0.45)
		e3.vel = Vector2(cos(ang3) * rng.randf_range(45.0, 130.0), rng.randf_range(-60.0, 25.0))
		e3.lift_speed = rng.randf_range(190.0, 340.0)
		e3.swirl_amp = rng.randf_range(16.0, 32.0)
		e3.swirl_freq = rng.randf_range(6.5, 11.0)
		e3.phase = rng.randf_range(0.0, TAU)
		e3.length_px = rng.randf_range(20.0, 36.0)
		e3.width_px = rng.randf_range(4.6, 7.6)
		e3.is_golden = true
		_embers.append(e3)


func _process(delta: float) -> void:
	if not _active or TimeManager.is_paused():
		return
	var engine_scale: float = Engine.time_scale
	var dt: float = delta / engine_scale if engine_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)

	var world_anchor: Vector2 = global_position + get_anchor_local()
	if not _sfx_slam_played and age >= ACT1_IMPACT_TIME:
		_sfx_slam_played = true
		AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.04, 0.8, 0.02)
		VFXManager.add_camera_trauma(0.20)

	var slash_triggers: PackedFloat32Array = PackedFloat32Array([0.26, 0.41, 0.56])
	for si: int in range(3):
		if not _sfx_slash_played[si] and age >= slash_triggers[si]:
			_sfx_slash_played[si] = true
			if si < 2:
				AudioManager.play_sfx(&"sfx_wpn_sword_wave", 0.05, 0.6 + float(si) * 0.4, 0.018)
				VFXManager.add_camera_trauma(0.14)
			else:
				AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.1, 0.02)
				VFXManager.add_camera_trauma(0.22)

	if not _slam2_triggered and age >= SLAM2_TIME:
		_slam2_triggered = true
		if _on_slam2_callback.is_valid():
			var cb: Callable = _on_slam2_callback
			_on_slam2_callback = Callable()
			var cb_obj: Object = cb.get_object()
			if cb_obj == null or is_instance_valid(cb_obj):
				cb.call()

	if not _sfx_roar_played and age >= ACT2_END:
		_sfx_roar_played = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.02, 1.6, 0.02)
		VFXManager.trigger_screen_shockwave(world_anchor, 0.014, 0.20, Color(0.55, 0.28, 0.10, 1.0))
		VFXManager.trigger_chromatic_pulse(0.011, 0.15)
		VFXManager.add_camera_trauma(0.30)

	if age >= TOTAL_DUR:
		_active = false
		if not PoolManager.release_node(self):
			on_pool_released()
			queue_free()
		return

	_queue_redraw_all()


func _ease_out_cubic(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


func _ease_out_back(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	var u: float = c - 1.0
	return 1.0 + 2.35 * u * u * u + 1.35 * u * u


func _compute_huwei_state(anchor: Vector2) -> _HuweiState:
	var state: _HuweiState = _HuweiState.new()
	var base_pos: Vector2 = anchor + Vector2(-_facing_sign * 136.0 * _radius_scale, -26.0 * _radius_scale)
	var y_off: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	var rot_rad: float = 0.0
	var alpha: float = 1.0
	var drop_frac: float = 0.0

	if age < ACT1_IMPACT_TIME:
		var p: float = clampf(age / ACT1_IMPACT_TIME, 0.0, 1.0)
		y_off = lerpf(-300.0, 0.0, pow(p, 2.25))
		sx = lerpf(0.82, 0.92, p)
		sy = lerpf(1.24, 1.12, p)
		alpha = clampf(p * 3.0, 0.0, 1.0)
		drop_frac = p
	elif age < ACT1_END:
		var sq: float = clampf((age - ACT1_IMPACT_TIME) / (ACT1_END - ACT1_IMPACT_TIME), 0.0, 1.0)
		var bounce: float = exp(-sq * 7.5) * cos(sq * PI * 1.65)
		sx = 1.0 + 0.30 * bounce
		sy = 1.0 - 0.28 * bounce
		y_off = -12.0 * maxf(-bounce, 0.0)
	elif age < ACT2_END:
		var local_flurry_pulse: float = 0.0
		var tilt_acc: float = 0.0
		var slash_t: PackedFloat32Array = PackedFloat32Array([0.26, 0.41, 0.56])
		for si: int in range(3):
			var dt_s: float = age - slash_t[si]
			if dt_s >= 0.0 and dt_s < 0.16:
				var w: float = sin((dt_s / 0.16) * PI)
				local_flurry_pulse = maxf(local_flurry_pulse, w)
				var sgn: float = -1.0 if si == 0 else (1.0 if si == 1 else _facing_sign)
				tilt_acc += sgn * 0.075 * w
		sx = 1.0 + 0.09 * local_flurry_pulse
		sy = 1.0 - 0.07 * local_flurry_pulse
		y_off = -10.0 * local_flurry_pulse
		rot_rad = tilt_acc
	else:
		var a3: float = clampf((age - ACT2_END) / (TOTAL_DUR - ACT2_END), 0.0, 1.0)
		var lift: float = _ease_out_cubic(minf(a3 * 2.4, 1.0))
		var pulse: float = sin(a3 * PI * 3.0) * (1.0 - a3) * 0.04
		y_off = -16.0 * lift
		sx = 1.04 + pulse
		sy = 1.02 - pulse * 0.8
		alpha = 1.0 - clampf((a3 - 0.50) / 0.48, 0.0, 1.0)

	state.pos = base_pos + Vector2(0.0, y_off)
	state.base_pos = base_pos
	state.y_off = y_off
	state.sx = sx
	state.sy = sy
	state.rot = rot_rad
	state.alpha = alpha
	state.drop = drop_frac
	return state


func _draw_centered_tex(
	ci: CanvasItem,
	tex: Texture2D,
	center: Vector2,
	size: Vector2,
	rot_rad: float,
	tint: Color,
	scale_vec: Vector2 = Vector2.ONE
) -> void:
	if tex == null or tint.a <= 0.004 or size.x <= 0.5 or size.y <= 0.5:
		return
	ci.draw_set_transform(center, rot_rad, scale_vec)
	ci.draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fire_cloud_or_fallback(
	ci: CanvasItem,
	center: Vector2,
	diam: float,
	rot_rad: float,
	tint: Color
) -> void:
	if diam <= 1.0 or tint.a <= 0.004:
		return
	if _fire_cloud_tex != null:
		_draw_centered_tex(ci, _fire_cloud_tex, center, Vector2(diam, diam), rot_rad, tint)
		return
	var glow: Texture2D = _get_soft_glow_tex()
	_draw_centered_tex(ci, glow, center, Vector2(diam * 1.05, diam * 0.92), rot_rad, Color(tint.r * 0.85, tint.g * 0.42, tint.b * 0.12, tint.a * 0.72))
	_draw_centered_tex(ci, glow, center + Vector2(0.0, -diam * 0.08), Vector2(diam * 0.65, diam * 0.60), -rot_rad, Color(tint.r, tint.g * 0.72, tint.b * 0.25, tint.a * 0.55))


## 图层 1（self, z_index=45, MIX）：焦暖热浪底晕 + 双环翻涌厚涂体积烈焰火云（严格位于主角与敌人下方）。
func _draw() -> void:
	if not _active:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var anchor: Vector2 = get_anchor_local()
	var glow: Texture2D = _get_soft_glow_tex()

	# 1. 地面焦暖热浪柔光池 + 中心轻柔赤金底雾（z=45 严格低于主角，既消解空心花环感又保持橘福福正中清晰）
	var global_env: float = clampf(age / 0.14, 0.0, 1.0) * (1.0 - clampf((age - 0.96) / 0.26, 0.0, 1.0))
	if global_env > 0.01:
		var swell: float = _ease_out_cubic(minf(age / 0.42, 1.0))
		var base_w: float = lerpf(320.0, 760.0, swell) * _radius_scale
		var base_h: float = base_w * 0.74
		_draw_centered_tex(self, glow, anchor + Vector2(0.0, 12.0), Vector2(base_w, base_h), 0.0, Color(COL_CHARCOAL.r, COL_CHARCOAL.g, COL_CHARCOAL.b, 0.44 * global_env * op))
		_draw_centered_tex(self, glow, anchor + Vector2(0.0, 6.0), Vector2(base_w * 0.78, base_h * 0.78), 0.0, Color(0.92, 0.28, 0.08, 0.24 * global_env * op))
		var center_diam: float = 340.0 * _radius_scale * (0.86 + 0.18 * swell + sin(age * 5.2) * 0.03)
		_draw_fire_cloud_or_fallback(self, anchor + Vector2(0.0, 6.0), center_diam, age * 0.30, Color(1.06, 0.74, 0.50, 0.22 * global_env * op))
		_draw_fire_cloud_or_fallback(self, anchor + Vector2(0.0, 2.0), center_diam * 0.76, -age * 0.38 + 1.1, Color(1.12, 0.84, 0.56, 0.13 * global_env * op))

	# 1b. 虎威锅柔和接地暗影（留在地面层 z=45，避免盖住敌人脚底）
	var hs_ground: _HuweiState = _compute_huwei_state(anchor)
	var hg_alpha: float = hs_ground.alpha * op
	if hg_alpha > 0.01:
		var shadow_s: float = clampf(1.0 + hs_ground.y_off / 420.0, 0.34, 1.12)
		_draw_centered_tex(self, glow, hs_ground.base_pos + Vector2(0.0, 68.0 * _radius_scale), Vector2(224.0 * shadow_s * _radius_scale, 88.0 * shadow_s * _radius_scale), 0.0, Color(0.04, 0.01, 0.01, 0.66 * hg_alpha))

	# 2. 14 团翻涌厚涂体积烈焰烟云（对标圆头耄耋紫毒云质感：双层逆旋体积膨胀 + 中心留白护航主角清晰度）
	var climax_boost: float = 0.0
	if age >= ACT2_END:
		var a3: float = clampf((age - ACT2_END) / (TOTAL_DUR - ACT2_END), 0.0, 1.0)
		climax_boost = sin(minf(a3 * 2.2, 1.0) * PI * 0.5) * (1.0 - a3)

	for c: _FireCloudPuff in _ground_clouds:
		var ct: float = age - c.spawn_time
		if ct < 0.0 or ct > c.duration:
			continue
		var u: float = clampf(ct / c.duration, 0.0, 1.0)
		var bloom_u: float = _ease_out_cubic(clampf(ct / 0.20, 0.0, 1.0))
		var fade_in: float = clampf(ct / 0.09, 0.0, 1.0)
		var fade_out: float = 1.0 - clampf((u - 0.68) / 0.32, 0.0, 1.0)
		var alpha: float = fade_in * fade_out * (0.86 if c.is_inner else 0.78) * op
		if alpha <= 0.008:
			continue

		var dist_e: float = _ease_out_cubic(minf(u * 1.45, 1.0))
		var cur_dist: float = lerpf(c.start_dist, c.end_dist, dist_e) + climax_boost * 28.0
		var cur_ang: float = c.base_angle + c.orbit_speed * ct
		var pos: Vector2 = anchor + Vector2(cos(cur_ang) * cur_dist, sin(cur_ang) * cur_dist * 0.76)
		var breath: float = 1.0 + sin(age * 6.5 + c.phase) * 0.055 + climax_boost * 0.08
		var diam: float = lerpf(c.start_size, c.end_size, bloom_u * 0.65 + u * 0.35) * breath
		var rot_main: float = c.rot0 + c.spin * ct

		# 随生命周期由炽金橘焰自然过渡到浓朱砂暖烟（忠实还原厚涂火云明暗层次，杜绝过曝）
		var cool_t: float = clampf((u - 0.42) / 0.58, 0.0, 1.0)
		var hot_col: Color = Color(1.08, 0.98, 0.92, 1.0).lerp(Color(1.16, 0.88, 0.76, 1.0), 1.0 - c.warm_bias)
		var cool_col: Color = Color(0.80, 0.46, 0.36, 1.0)
		var main_tint: Color = hot_col.lerp(cool_col, cool_t * 0.65)
		main_tint.a = alpha

		var inner_tint: Color = Color(1.14, 0.86, 0.56, alpha * 0.24 * (1.0 - cool_t * 0.5))
		_draw_fire_cloud_or_fallback(self, pos, diam, rot_main, main_tint)
		_draw_fire_cloud_or_fallback(self, pos, diam * 0.74, -rot_main * 0.72 + c.phase, inner_tint)


## 图层 2（_backdrop_layer, z_index=49, MIX）：严格高于普通敌人（48）、低于主角（50），绘制第 3 幕咆哮烈焰虎灵与披风火云。
func _on_draw_backdrop() -> void:
	if not _active or _backdrop_layer == null:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var ci: CanvasItem = _backdrop_layer
	var anchor: Vector2 = get_anchor_local()
	var glow: Texture2D = _get_soft_glow_tex()

	# === 第 3 幕高潮：咆哮烈焰虎灵（0.74–1.22s，位于虎威锅与橘福福身后升起，披风火云自然衔接）===
	if age >= ACT2_END - 0.03:
		var t3: float = maxf(age - ACT2_END, 0.0)
		var dur3: float = TOTAL_DUR - ACT2_END
		var u3: float = clampf(t3 / dur3, 0.0, 1.0)
		var enter_u: float = clampf((age - (ACT2_END - 0.03)) / 0.16, 0.0, 1.0)
		var rise_e: float = _ease_out_cubic(enter_u)
		var zoom_e: float = _ease_out_back(enter_u)
		var fade_in: float = clampf((age - (ACT2_END - 0.03)) / 0.07, 0.0, 1.0)
		var fade_out: float = 1.0 - clampf((u3 - 0.52) / 0.48, 0.0, 1.0)
		var spirit_a: float = fade_in * fade_out * op

		if spirit_a > 0.01:
			var roar_pulse: float = sin(t3 * 26.0) * exp(-t3 * 4.2) * 0.055
			var dissolve_grow: float = clampf((u3 - 0.55) / 0.45, 0.0, 1.0) * 0.12
			var spirit_scale: float = lerpf(0.42, 1.06, zoom_e) + roar_pulse + dissolve_grow
			var roar_shake: Vector2 = Vector2(
				sin(t3 * 72.0) * 3.0,
				cos(t3 * 64.0) * 2.2
			) * exp(-t3 * 7.5)
			var spirit_pos: Vector2 = anchor + Vector2(0.0, lerpf(-106.0, -196.0, rise_e) - u3 * 18.0) + roar_shake
			var spirit_sz: float = 456.0 * _radius_scale * spirit_scale

			# 1. 虎灵背后深焦炭+赤焰对比晕染，让烈焰毛发在任何地图上立体浮现
			_draw_centered_tex(ci, glow, spirit_pos + Vector2(0.0, 18.0), Vector2(spirit_sz * 1.48, spirit_sz * 1.24), 0.0, Color(COL_CHARCOAL.r, COL_CHARCOAL.g, COL_CHARCOAL.b, 0.44 * spirit_a))
			_draw_centered_tex(ci, glow, spirit_pos + Vector2(0.0, 10.0), Vector2(spirit_sz * 1.22, spirit_sz * 1.08), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.26 * spirit_a))

			# 2. 后景 4 团环绕虎灵肩鬃的翻涌体积火云
			var back_mantle: Array[Vector2] = [
				Vector2(-152.0, 40.0),
				Vector2(152.0, 40.0),
				Vector2(-96.0, -48.0),
				Vector2(96.0, -48.0),
			]
			for bi: int in range(back_mantle.size()):
				var m_off: Vector2 = back_mantle[bi] * (_radius_scale * lerpf(0.65, 1.08, rise_e))
				var m_dir: float = -1.0 if (bi % 2 == 0) else 1.0
				var m_pos: Vector2 = spirit_pos + m_off + Vector2(m_dir * u3 * 36.0, -u3 * 24.0)
				var m_diam: float = (188.0 if bi < 2 else 152.0) * _radius_scale * (0.85 + 0.25 * rise_e)
				_draw_fire_cloud_or_fallback(ci, m_pos, m_diam, m_dir * (0.4 + t3 * 1.1) + float(bi) * 1.3, Color(1.10, 0.88, 0.72, 0.70 * spirit_a))

			# 3. 咆哮烈焰虎灵本体（厚涂 raster sprite，忠实保留烈焰纹理与灵雾边缘）
			if _tiger_spirit_tex != null:
				var tex_w: float = maxf(float(_tiger_spirit_tex.get_width()), 1.0)
				var tex_h: float = maxf(float(_tiger_spirit_tex.get_height()), 1.0)
				var aspect: float = tex_h / tex_w
				_draw_centered_tex(
					ci,
					_tiger_spirit_tex,
					spirit_pos,
					Vector2(spirit_sz, spirit_sz * aspect),
					0.0,
					Color(1.05, 1.00, 0.96, 0.96 * spirit_a)
				)
			else:
				_draw_centered_tex(ci, glow, spirit_pos, Vector2(spirit_sz * 0.85, spirit_sz * 0.85), 0.0, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.62 * spirit_a))

			# 4. 前景 2 团柔和低位火云丝带轻拂虎灵下颌与肩缘，彻底消除生硬贴纸感
			for fi: int in range(2):
				var f_sgn: float = -1.0 if fi == 0 else 1.0
				var f_pos: Vector2 = spirit_pos + Vector2(f_sgn * (78.0 + u3 * 34.0) * _radius_scale, 122.0 * _radius_scale - u3 * 14.0)
				_draw_fire_cloud_or_fallback(ci, f_pos, 162.0 * _radius_scale, f_sgn * (1.2 + t3 * 1.4), Color(1.12, 0.92, 0.76, 0.54 * spirit_a))


## 图层 2b（_huwei_layer, z_index=58, MIX）：独立伴生层（高于精英 52 与 Boss 56），在橘福福清朗侧翼清晰展示黑金虎威锅。
func _on_draw_huwei() -> void:
	if not _active or _huwei_layer == null:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var ci: CanvasItem = _huwei_layer
	var anchor: Vector2 = get_anchor_local()
	var glow: Texture2D = _get_soft_glow_tex()

	var hs: _HuweiState = _compute_huwei_state(anchor)
	var h_alpha: float = hs.alpha * op
	if h_alpha <= 0.01:
		return
	var h_pos: Vector2 = hs.pos
	var h_base: Vector2 = hs.base_pos
	var h_sx: float = hs.sx
	var h_sy: float = hs.sy
	var h_rot: float = hs.rot
	var h_drop: float = hs.drop
	var hw_sz: float = 230.0 * _radius_scale

	# 1. 炉火赤金背光托底（让深邃黑金装甲与机械虎爪在暗紫赛博地板上瞬间立住）
	_draw_centered_tex(ci, glow, h_pos + Vector2(0.0, -16.0 * _radius_scale), Vector2(hw_sz * 1.46, hw_sz * 1.32), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.34 * h_alpha))

	# 2. 下坠瞬间 2 层赤金残影，强化重力砸地速度感
	if h_drop > 0.05 and _huwei_tex != null:
		for gi: int in range(2, 0, -1):
			var g_pos: Vector2 = h_pos + Vector2(0.0, -float(gi) * 44.0)
			var g_col: Color = Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, (0.34 - float(gi) * 0.10) * h_drop * op)
			_draw_centered_tex(ci, _huwei_tex, g_pos, Vector2(hw_sz, hw_sz), h_rot, g_col, Vector2(h_sx, h_sy))

	# 3. 微妙赤金轮廓背光 + 虎威锅高清本体（清朗侧翼完全不遮挡橘福福，永不被精英怪盖住）
	if _huwei_tex != null:
		_draw_centered_tex(ci, _huwei_tex, h_pos, Vector2(hw_sz, hw_sz), h_rot, Color(1.42, 0.72, 0.22, 0.40 * h_alpha), Vector2(h_sx * 1.07, h_sy * 1.07))
		_draw_centered_tex(ci, _huwei_tex, h_pos, Vector2(hw_sz, hw_sz), h_rot, Color(1.10, 1.05, 1.00, h_alpha), Vector2(h_sx, h_sy))
	else:
		_draw_centered_tex(ci, glow, h_pos, Vector2(hw_sz * 0.75, hw_sz * 0.75), 0.0, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.75 * h_alpha))

	# 4. 虎威锅落地瞬间锅底包裹的 3 团贴地烈焰烟云（让虎威“坐”在翻涌火云中）
	if age >= ACT1_IMPACT_TIME and age < 0.72:
		var w_t: float = clampf((age - ACT1_IMPACT_TIME) / 0.58, 0.0, 1.0)
		var w_e: float = _ease_out_cubic(minf(w_t * 2.4, 1.0))
		var w_a: float = (1.0 - w_t * w_t) * h_alpha * 0.68
		for wi: int in range(3):
			var side_f: float = float(wi - 1)
			var w_pos: Vector2 = h_base + Vector2(side_f * lerpf(34.0, 92.0, w_e) * _radius_scale, 56.0 * _radius_scale - w_t * 16.0)
			var w_diam: float = lerpf(84.0, 140.0, w_e) * _radius_scale * (1.10 if wi == 1 else 0.88)
			_draw_fire_cloud_or_fallback(ci, w_pos, w_diam, side_f * (0.8 + w_t * 1.4), Color(1.14, 0.88, 0.68, w_a))


## 图层 3（_foreground_layer, z_index=90, MIX）：第 2 幕三连厚涂烈焰虎爪狂舞（左扫 → 右扫 → 交叉收尾，零直线火柴棒）。
func _on_draw_foreground() -> void:
	if not _active or _foreground_layer == null:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var ci: CanvasItem = _foreground_layer
	var anchor: Vector2 = get_anchor_local()

	for sl: _ClawSlashEvent in _claw_events:
		var lt: float = age - sl.start_time
		if lt < 0.0 or lt > sl.duration:
			continue
		var u: float = clampf(lt / sl.duration, 0.0, 1.0)
		var whip_u: float = _ease_out_cubic(clampf(lt / 0.10, 0.0, 1.0))
		var fade_in: float = clampf(lt / 0.032, 0.0, 1.0)
		var fade_out: float = 1.0 - clampf((u - 0.42) / 0.58, 0.0, 1.0)
		var alpha: float = fade_in * fade_out * sl.alpha_mult * op
		if alpha <= 0.008:
			continue

		var pos: Vector2 = anchor + sl.local_offset + sl.lunge_vec * whip_u
		var cur_rot: float = lerpf(sl.rot_start, sl.rot_end, whip_u) + (sl.rot_end - sl.rot_start) * 0.14 * u
		var pop_scale: float = lerpf(0.60, 1.12, whip_u) if lt < 0.10 else lerpf(1.12, 1.02, clampf((lt - 0.10) / 0.14, 0.0, 1.0))

		# 1. 虎爪斩击沿途激起的局部厚涂火云尾迹
		var wake_n: int = sl.wake_offsets.size()
		var wake_e: float = _ease_out_cubic(minf(u * 2.1, 1.0))
		var wake_a: float = fade_in * (1.0 - u * u) * 0.56 * sl.alpha_mult * op
		for wi: int in range(wake_n):
			var w_off: Vector2 = sl.wake_offsets[wi].rotated(cur_rot) * (0.72 + 0.36 * wake_e)
			var w_sz: float = sl.wake_sizes[wi] * lerpf(0.55, 1.10, wake_e)
			_draw_fire_cloud_or_fallback(ci, pos + w_off, w_sz, sl.wake_angles[wi] + lt * 1.6, Color(1.18, 0.80, 0.54, wake_a))

		# 2. 厚涂烈焰虎爪主体（深朱砂暖影衬底 + 双层动态模糊残影 + 高清厚涂火爪本体）
		if _claw_tex != null:
			var tex_w: float = maxf(float(_claw_tex.get_width()), 1.0)
			var tex_h: float = maxf(float(_claw_tex.get_height()), 1.0)
			var aspect: float = tex_h / tex_w
			var base_sz: Vector2 = Vector2(sl.width_px, sl.width_px * aspect)
			var scale_v: Vector2 = Vector2(sl.flip_x * pop_scale, sl.flip_y * pop_scale)
			var rot_delta: float = sl.rot_end - sl.rot_start
			var sweep_sign: float = 1.0 if rot_delta >= 0.0 else -1.0

			# 2a. 深赤朱砂暖影衬底，确保火焰爪弧在亮金地板上依然锐利醒目而不显发灰
			_draw_centered_tex(
				ci, _claw_tex,
				pos + Vector2(0.0, 6.0),
				base_sz * 1.03,
				cur_rot,
				Color(0.36, 0.05, 0.02, 0.28 * alpha),
				scale_v
			)

			# 2b. 双层弧形运动模糊残影（深绯红 -> 炽橘金，前 65% 生命周期内流畅跟随）
			var ghost_env: float = clampf(1.0 - u * 1.35, 0.0, 1.0)
			if ghost_env > 0.02:
				var lag2_rot: float = cur_rot - sweep_sign * 0.20 * (1.0 - u * 0.5)
				var lag2_pos: Vector2 = pos - sl.lunge_vec * 0.52
				_draw_centered_tex(
					ci, _claw_tex,
					lag2_pos,
					base_sz * 0.98,
					lag2_rot,
					Color(1.12, 0.26, 0.10, 0.36 * ghost_env * alpha),
					scale_v
				)
				var lag1_rot: float = cur_rot - sweep_sign * 0.10 * (1.0 - u * 0.4)
				var lag1_pos: Vector2 = pos - sl.lunge_vec * 0.26
				_draw_centered_tex(
					ci, _claw_tex,
					lag1_pos,
					base_sz * 1.01,
					lag1_rot,
					Color(1.26, 0.56, 0.16, 0.48 * ghost_env * alpha),
					scale_v
				)

			# 2c. 厚涂烈焰三爪主精灵（保留熔金内核明暗层次，避免死白过曝）
			var hero_tint: Color = Color(1.14, 0.84, 0.62, 0.88 * alpha) if sl.is_echo else Color(1.06, 1.00, 0.94, 0.96 * alpha)
			_draw_centered_tex(ci, _claw_tex, pos, base_sz, cur_rot, hero_tint, scale_v)
		else:
			var glow: Texture2D = _get_soft_glow_tex()
			_draw_centered_tex(ci, glow, pos, Vector2(sl.width_px * 0.82, sl.width_px * 0.34), cur_rot, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.65 * alpha))


## 图层 4（_additive_layer, z_index=91, ADD）：克制 HDR 烈焰辉光 + 36 枚螺旋上升的炽金火星余烬。
func _on_draw_additive() -> void:
	if not _active or _additive_layer == null:
		return
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var ci: CanvasItem = _additive_layer
	var anchor: Vector2 = get_anchor_local()
	var glow: Texture2D = _get_soft_glow_tex()

	# 1. 第 1 幕虎威砸地瞬间克制暖橘脉冲辉光（0.12–0.32s）
	if age >= ACT1_IMPACT_TIME and age < 0.34:
		var s1_u: float = clampf((age - ACT1_IMPACT_TIME) / 0.22, 0.0, 1.0)
		var s1_a: float = (1.0 - s1_u * s1_u) * op
		var h_base: Vector2 = anchor + Vector2(-_facing_sign * 136.0 * _radius_scale, 22.0 * _radius_scale)
		_draw_centered_tex(ci, glow, h_base, Vector2(350.0 * _radius_scale, 200.0 * _radius_scale), 0.0, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.30 * s1_a))

	# 2. 第 2 幕虎爪爆发前 0.16s 柔和火缘高光（仅轻度提亮，绝不白糊）
	for sl: _ClawSlashEvent in _claw_events:
		var lt: float = age - sl.start_time
		if lt < 0.0 or lt > 0.18:
			continue
		var su: float = clampf(lt / 0.18, 0.0, 1.0)
		var sa: float = sin((1.0 - su) * PI * 0.5) * sl.alpha_mult * op
		var whip_u: float = _ease_out_cubic(clampf(lt / 0.10, 0.0, 1.0))
		var pos: Vector2 = anchor + sl.local_offset + sl.lunge_vec * whip_u
		var cur_rot: float = lerpf(sl.rot_start, sl.rot_end, whip_u)
		if _claw_tex != null:
			var tex_w: float = maxf(float(_claw_tex.get_width()), 1.0)
			var tex_h: float = maxf(float(_claw_tex.get_height()), 1.0)
			var base_sz: Vector2 = Vector2(sl.width_px, sl.width_px * (tex_h / tex_w))
			var pop_scale: float = lerpf(0.64, 1.12, whip_u)
			_draw_centered_tex(
				ci, _claw_tex,
				pos,
				base_sz,
				cur_rot,
				Color(1.28, 0.62, 0.18, 0.22 * sa),
				Vector2(sl.flip_x * pop_scale, sl.flip_y * pop_scale)
			)

	# 3. 第 3 幕烈焰虎灵咆哮克制金橘背光与灵焰闪烁（0.74–1.18s）
	if age >= ACT2_END:
		var t3: float = age - ACT2_END
		var u3: float = clampf(t3 / (TOTAL_DUR - ACT2_END), 0.0, 1.0)
		var roar_env: float = clampf(t3 / 0.08, 0.0, 1.0) * (1.0 - clampf((u3 - 0.45) / 0.55, 0.0, 1.0)) * op
		if roar_env > 0.01:
			var rise_e: float = _ease_out_cubic(clampf(t3 / 0.16, 0.0, 1.0))
			var spirit_pos: Vector2 = anchor + Vector2(0.0, lerpf(-106.0, -196.0, rise_e) - u3 * 18.0)
			var pulse_w: float = 0.85 + 0.15 * sin(t3 * 24.0)
			_draw_centered_tex(ci, glow, spirit_pos, Vector2(540.0 * _radius_scale, 460.0 * _radius_scale), 0.0, Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.22 * pulse_w * roar_env))
			if _tiger_spirit_tex != null and t3 < 0.26:
				var flash_u: float = 1.0 - clampf(t3 / 0.26, 0.0, 1.0)
				var tex_w2: float = maxf(float(_tiger_spirit_tex.get_width()), 1.0)
				var tex_h2: float = maxf(float(_tiger_spirit_tex.get_height()), 1.0)
				var sz2: float = 456.0 * _radius_scale * lerpf(0.55, 1.12, _ease_out_back(clampf(t3 / 0.14, 0.0, 1.0)))
				_draw_centered_tex(ci, _tiger_spirit_tex, spirit_pos, Vector2(sz2, sz2 * (tex_h2 / tex_w2)), 0.0, Color(1.36, 0.72, 0.22, 0.18 * flash_u * op))

	# 4. 36 枚菱形渐隐炽金火星余烬（平滑顶色渐变，无生硬圆点与直线）
	for em: _EmberParticle in _embers:
		var et: float = age - em.spawn_time
		if et < 0.0 or et > em.duration:
			continue
		var eu: float = clampf(et / em.duration, 0.0, 1.0)
		var ef: float = clampf(et / 0.05, 0.0, 1.0) * (1.0 - eu * eu) * op
		if ef <= 0.01:
			continue
		var drag: float = 1.0 - exp(-et * 3.6)
		var swirl_x: float = sin(et * em.swirl_freq + em.phase) * em.swirl_amp * eu
		var pos_e: Vector2 = anchor + em.start_offset + em.vel * (drag * 0.34) + Vector2(swirl_x, -em.lift_speed * et * (1.0 - 0.18 * eu))
		var vel_inst: Vector2 = em.vel * exp(-et * 3.6) * 0.34 + Vector2(cos(et * em.swirl_freq + em.phase) * em.swirl_amp * em.swirl_freq * 0.15, -em.lift_speed)
		var dir: Vector2 = vel_inst.normalized() if vel_inst.length_squared() > 0.01 else Vector2.UP
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var elen: float = em.length_px * (1.08 - eu * 0.62)
		var half_w: float = em.width_px * 0.5 * (1.0 - eu * 0.48)
		var head: Vector2 = pos_e + dir * (elen * 0.26)
		var tail: Vector2 = pos_e - dir * (elen * 0.74)
		var left: Vector2 = pos_e + perp * half_w
		var right: Vector2 = pos_e - perp * half_w
		var c_head: Color = Color(COL_IVORY_CORE.r, COL_IVORY_CORE.g, COL_IVORY_CORE.b, 0.90 * ef)
		var c_mid: Color = Color(COL_GOLD_SPARK.r, COL_GOLD_SPARK.g, COL_GOLD_SPARK.b, 0.74 * ef) if em.is_golden else Color(COL_VERMILION.r, COL_VERMILION.g, COL_VERMILION.b, 0.74 * ef)
		var c_tail: Color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.0)
		ci.draw_polygon(
			PackedVector2Array([head, left, tail, right]),
			PackedColorArray([c_head, c_mid, c_tail, c_mid])
		)

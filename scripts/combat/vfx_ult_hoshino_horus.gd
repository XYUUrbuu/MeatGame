class_name UltHoshinoHorusVFX
extends Node2D
## 星野（CYBER_MONK）专属奥义《阿拜多斯 · 临战铁壁·荷鲁斯轰击》三幕式高清手绘特效节点。
##
## 架构与审美准则（对齐波奇巨型吉他横扫 + 耄耋体积毒雾品质，零纯线稿/零六边形CAD框/零火柴棒）：
## - 四层景深混合（全程严格保清中心星野 Q 版立绘 z_index=50）：
##   1. BackMixLayer（z=45, MIX）：幕一柔光体积等离子护盾穹顶与扩散波、幕三阿拜多斯神圣光环底绘；
##   2. BackAddLayer（z=46, ADD）：幕一扩散波辉光与清弹星芒、幕三光环冰青/樱粉双色呼吸辉光；
##   3. MainNode（z=91, MIX）：幕一「铁壁荷鲁斯」战术防爆盾重砸、幕二「荷鲁斯之眼」霰弹枪架枪双连轰、冷暖硝烟与抛壳弹壳；
##   4. FrontAddLayer（z=93, ADD）：幕一盾面冲击波瓣、幕二拉伸手绘等离子轰击锥 + 丝带爆焰 + 曳光弹簇、幕三上升治愈光尘。
## - 所有 HDR 发光强度克制在 1.05–1.62 区间，Forward+ Glow 下色彩通透梦幻不惨白过曝。
## - 完整适配 PoolManager 复用与实时 follow_target 跟随（get_anchor_local() 返回相对 origin 的实时锚点偏移）。

const TEX_SHIELD_PATH: String = "res://assets/art/vfx_ult_hoshino_shield.png"
const TEX_SHOTGUN_PATH: String = "res://assets/art/vfx_ult_hoshino_shotgun.png"
const TEX_WAVE_PATH: String = "res://assets/art/vfx_ult_hoshino_wave.png"
const TEX_HALO_PATH: String = "res://assets/art/vfx_ult_hoshino_halo.png"

const ACT1_END: float = 0.28
const ACT2_END: float = 0.64
const TOTAL_DUR: float = 1.18
const SLAM_IMPACT_TIME: float = 0.075
const SHOT1_TIME: float = 0.30
const SHOT2_TIME: float = 0.48
const HALO_START_TIME: float = 0.58

const Z_BACK_MIX: int = 45
const Z_BACK_ADD: int = 46
const Z_MAIN_MIX: int = 91
const Z_FRONT_ADD: int = 93

const PASS_BACK_MIX: int = 0
const PASS_BACK_ADD: int = 1
const PASS_FRONT_ADD: int = 2

## 阿拜多斯克制 HDR 色板（全通道严格 <= 1.40，杜绝 Forward+ 泛光死白过曝）
const COL_CYAN: Color = Color(0.36, 1.18, 1.40, 1.0)
const COL_AZURE: Color = Color(0.16, 0.66, 1.16, 1.0)
const COL_SAKURA: Color = Color(1.34, 0.48, 0.86, 1.0)
const COL_ROSE: Color = Color(1.08, 0.30, 0.58, 1.0)
const COL_CHAMPAGNE: Color = Color(1.34, 1.06, 0.56, 1.0)
const COL_IVORY: Color = Color(1.22, 1.18, 1.14, 1.0)
const COL_SMOKE_COOL: Color = Color(0.32, 0.38, 0.52, 1.0)
const COL_SMOKE_WARM: Color = Color(1.02, 0.64, 0.80, 1.0)

static var _soft_glow_tex: ImageTexture = null
static var _used_rect_cache: Dictionary = {}


class _LayerProxy extends Node2D:
	var owner_vfx: UltHoshinoHorusVFX = null
	var pass_id: int = 0

	func _draw() -> void:
		if owner_vfx != null and is_instance_valid(owner_vfx):
			owner_vfx.draw_layer_pass(self, pass_id)


class _BuckshotStreak extends RefCounted:
	var shot_idx: int = 0
	var ang_off: float = 0.0
	var delay: float = 0.0
	var dist_ratio: float = 0.85
	var streak_len: float = 110.0
	var streak_w: float = 6.0
	var tint_kind: int = 0


class _MuzzleFlame extends RefCounted:
	var shot_idx: int = 0
	var ang_off: float = 0.0
	var flame_len: float = 80.0
	var flame_w: float = 34.0
	var curl: float = 0.0


class _ShellCasing extends RefCounted:
	var shot_idx: int = 0
	var spawn_time: float = 0.30
	var origin_local: Vector2 = Vector2.ZERO
	var spawned: bool = false
	var vx: float = 0.0
	var vy: float = -180.0
	var rot0: float = 0.0
	var spin: float = 10.0
	var floor_off_y: float = 36.0


class _SmokePuff extends RefCounted:
	var shot_idx: int = 0
	var spawn_time: float = 0.30
	var origin_local: Vector2 = Vector2.ZERO
	var spawned: bool = false
	var vel: Vector2 = Vector2.ZERO
	var size0: float = 48.0
	var size1: float = 128.0
	var rot0: float = 0.0
	var spin: float = 0.8
	var dur: float = 0.48


class _VaporGlint extends RefCounted:
	var ang: float = 0.0
	var radial_ratio: float = 0.72
	var delay: float = 0.04
	var dur: float = 0.24
	var sz: float = 22.0
	var is_sakura: bool = false


class _HealMote extends RefCounted:
	var x_off: float = 0.0
	var y_start: float = 18.0
	var rise_dist: float = 130.0
	var sway_amp: float = 12.0
	var sway_freq: float = 5.0
	var phase: float = 0.0
	var delay: float = 0.0
	var dur: float = 0.44
	var sz: float = 11.0
	var tone: int = 0


var age: float = 0.0
var aim_angle: float = 0.0
var effect_radius: float = 720.0
var follow_target: Node2D = null

var _shield_tex: Texture2D = null
var _shotgun_tex: Texture2D = null
var _wave_tex: Texture2D = null
var _halo_tex: Texture2D = null

var _back_mix_layer: _LayerProxy = null
var _back_add_layer: _LayerProxy = null
var _front_add_layer: _LayerProxy = null

var _released: bool = false
var _played_slam_sfx: bool = false
var _played_shot1_sfx: bool = false
var _played_shot2_sfx: bool = false
var _played_halo_sfx: bool = false
var _on_blast_callback: Callable = Callable()

var _streaks: Array[_BuckshotStreak] = []
var _flames: Array[_MuzzleFlame] = []
var _shells: Array[_ShellCasing] = []
var _smoke_puffs: Array[_SmokePuff] = []
var _vapor_glints: Array[_VaporGlint] = []
var _heal_motes: Array[_HealMote] = []


func _init() -> void:
	z_as_relative = false
	z_index = Z_MAIN_MIX


func _exit_tree() -> void:
	follow_target = null
	_on_blast_callback = Callable()
	if _back_mix_layer != null and is_instance_valid(_back_mix_layer):
		_back_mix_layer.owner_vfx = null
	if _back_add_layer != null and is_instance_valid(_back_add_layer):
		_back_add_layer.owner_vfx = null
	if _front_add_layer != null and is_instance_valid(_front_add_layer):
		_front_add_layer.owner_vfx = null


func _ensure_layers() -> void:
	if _back_mix_layer == null or not is_instance_valid(_back_mix_layer):
		_back_mix_layer = _LayerProxy.new()
		_back_mix_layer.name = "BackMixLayer"
		_back_mix_layer.owner_vfx = self
		_back_mix_layer.pass_id = PASS_BACK_MIX
		_back_mix_layer.z_as_relative = false
		_back_mix_layer.z_index = Z_BACK_MIX
		add_child(_back_mix_layer)

	if _back_add_layer == null or not is_instance_valid(_back_add_layer):
		var back_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		back_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_back_add_layer = _LayerProxy.new()
		_back_add_layer.name = "BackAddLayer"
		_back_add_layer.owner_vfx = self
		_back_add_layer.pass_id = PASS_BACK_ADD
		_back_add_layer.z_as_relative = false
		_back_add_layer.z_index = Z_BACK_ADD
		_back_add_layer.material = back_mat
		add_child(_back_add_layer)

	if _front_add_layer == null or not is_instance_valid(_front_add_layer):
		var front_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		front_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_front_add_layer = _LayerProxy.new()
		_front_add_layer.name = "FrontAddLayer"
		_front_add_layer.owner_vfx = self
		_front_add_layer.pass_id = PASS_FRONT_ADD
		_front_add_layer.z_as_relative = false
		_front_add_layer.z_index = Z_FRONT_ADD
		_front_add_layer.material = front_mat
		add_child(_front_add_layer)


func _queue_redraw_all() -> void:
	queue_redraw()
	if _back_mix_layer != null and is_instance_valid(_back_mix_layer):
		_back_mix_layer.queue_redraw()
	if _back_add_layer != null and is_instance_valid(_back_add_layer):
		_back_add_layer.queue_redraw()
	if _front_add_layer != null and is_instance_valid(_front_add_layer):
		_front_add_layer.queue_redraw()


static func _load_vfx_texture(path: String) -> Texture2D:
	var tex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(path)
	if tex != null and tex.get_width() > 0:
		return tex
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			var loaded_tex: Texture2D = loaded as Texture2D
			if loaded_tex.get_width() > 0:
				return loaded_tex
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty() and img.get_width() > 0:
			return ImageTexture.create_from_image(img)
	return null


static func _get_tight_src_rect(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2()
	var tex_w: float = float(tex.get_width())
	var tex_h: float = float(tex.get_height())
	var fallback: Rect2 = Rect2(0.0, 0.0, tex_w, tex_h)
	var key: int = tex.get_instance_id()
	if _used_rect_cache.has(key):
		return _used_rect_cache[key] as Rect2
	var img: Image = tex.get_image()
	var result: Rect2 = fallback
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 8 and used.size.y > 8:
			var pad: int = 4
			var x0: int = maxi(used.position.x - pad, 0)
			var y0: int = maxi(used.position.y - pad, 0)
			var x1: int = mini(used.position.x + used.size.x + pad, img.get_width())
			var y1: int = mini(used.position.y + used.size.y + pad, img.get_height())
			result = Rect2(float(x0), float(y0), float(x1 - x0), float(y1 - y0))
	_used_rect_cache[key] = result
	return result


static func _get_soft_glow_tex() -> ImageTexture:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	const SZ: int = 64
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(SZ * SZ * 4)
	var half: float = float(SZ - 1) * 0.5
	var idx: int = 0
	for y: int in range(SZ):
		var dy: float = (float(y) - half) / half
		for x: int in range(SZ):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var g: float = exp(-4.4 * r * r)
			var edge: float = 1.0 - smoothstep(0.66, 1.0, r)
			var a: int = int(roundf(clampf(g * edge, 0.0, 1.0) * 255.0))
			buf[idx] = 255
			buf[idx + 1] = 255
			buf[idx + 2] = 255
			buf[idx + 3] = a
			idx += 4
	var img: Image = Image.create_from_data(SZ, SZ, false, Image.FORMAT_RGBA8, buf)
	_soft_glow_tex = ImageTexture.create_from_image(img)
	return _soft_glow_tex


func _ensure_textures() -> void:
	if _shield_tex == null:
		_shield_tex = _load_vfx_texture(TEX_SHIELD_PATH)
	if _shotgun_tex == null:
		_shotgun_tex = _load_vfx_texture(TEX_SHOTGUN_PATH)
	if _wave_tex == null:
		_wave_tex = _load_vfx_texture(TEX_WAVE_PATH)
	if _halo_tex == null:
		_halo_tex = _load_vfx_texture(TEX_HALO_PATH)


## 激活星野三幕式奥义特效（标准对象池契约接口，可选绑定第 2/3 发重型霰弹回调）。
func activate(
	origin: Vector2,
	p_aim_angle: float = 0.0,
	radius_px: float = 720.0,
	p_follow_target: Node2D = null,
	seed_val: int = 101,
	p_on_blast: Callable = Callable()
) -> void:
	_ensure_layers()
	_ensure_textures()
	global_position = origin
	aim_angle = p_aim_angle
	effect_radius = clampf(radius_px, 380.0, 920.0)
	follow_target = p_follow_target
	_on_blast_callback = p_on_blast
	age = 0.0
	_released = false
	_played_slam_sfx = false
	_played_shot1_sfx = false
	_played_shot2_sfx = false
	_played_halo_sfx = false

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	_build_choreography_particles(rng)
	_queue_redraw_all()


## 对象池回收清理回调（严禁悬空引用）。
func on_pool_released() -> void:
	_released = true
	follow_target = null
	_on_blast_callback = Callable()


## 返回星野实时位置相对于特效 origin 的局部偏移（供移动中跟随锚定与自动化测试验证）。
func get_anchor_local() -> Vector2:
	if follow_target != null and is_instance_valid(follow_target):
		return follow_target.global_position - global_position
	return Vector2.ZERO


func _build_choreography_particles(rng: RandomNumberGenerator) -> void:
	_streaks.clear()
	_flames.clear()
	_shells.clear()
	_smoke_puffs.clear()
	_vapor_glints.clear()
	_heal_motes.clear()

	var facing_left: bool = cos(aim_angle) < -0.05
	var eject_sign: float = 1.0 if facing_left else -1.0
	var half_cone: float = deg_to_rad(42.0)

	# 1. 幕一清弹星芒闪烁（16 枚分布于大范围护盾等离子扩散波外缘）
	for vi: int in range(16):
		var g: _VaporGlint = _VaporGlint.new()
		g.ang = (TAU * float(vi) / 16.0) + rng.randf_range(-0.20, 0.20)
		g.radial_ratio = rng.randf_range(0.56, 0.98)
		g.delay = SLAM_IMPACT_TIME + rng.randf_range(0.02, 0.14)
		g.dur = rng.randf_range(0.22, 0.32)
		g.sz = rng.randf_range(20.0, 36.0)
		g.is_sakura = (vi % 3 == 0)
		_vapor_glints.append(g)

	# 2. 幕二双连发霰弹轰击（Shot 0 @ 0.30s，Shot 1 @ 0.48s 过载强化）
	var shot_times: Array[float] = [SHOT1_TIME, SHOT2_TIME]
	var streak_counts: Array[int] = [12, 16]
	var shell_counts: Array[int] = [3, 4]
	var smoke_counts: Array[int] = [4, 6]
	for b_idx: int in range(2):
		var shot_scale: float = 0.92 if b_idx == 0 else 1.16
		var st_base: float = shot_times[b_idx]

		# 2a. 非均匀三簇高工艺宽幅菱形等离子曳光弹（绝非等距火柴棒）
		var sc: int = streak_counts[b_idx]
		for si: int in range(sc):
			var sk: _BuckshotStreak = _BuckshotStreak.new()
			sk.shot_idx = b_idx
			var cluster: int = si % 3
			if cluster == 0:
				sk.ang_off = rng.randf_range(-0.32, 0.32) * half_cone
			elif cluster == 1:
				sk.ang_off = rng.randf_range(0.30, 0.98) * half_cone
			else:
				sk.ang_off = rng.randf_range(-0.98, -0.30) * half_cone
			sk.delay = rng.randf_range(0.0, 0.036)
			sk.dist_ratio = rng.randf_range(0.58, 1.04)
			sk.streak_len = rng.randf_range(115.0, 195.0) * shot_scale
			sk.streak_w = rng.randf_range(7.0, 13.5) * shot_scale
			sk.tint_kind = 0 if (si % 3 == 0) else (1 if (si % 3 == 1) else 2)
			_streaks.append(sk)

		# 2b. 5 瓣有机液态动漫枪口爆焰（非对称宽张开，层次清晰不糊白）
		var flame_specs: Array[Array] = [
			[rng.randf_range(-0.06, 0.06), rng.randf_range(125.0, 155.0), rng.randf_range(44.0, 56.0), rng.randf_range(-0.22, 0.22)],
			[rng.randf_range(0.28, 0.56), rng.randf_range(88.0, 118.0), rng.randf_range(32.0, 42.0), 0.44],
			[rng.randf_range(-0.56, -0.28), rng.randf_range(86.0, 116.0), rng.randf_range(32.0, 42.0), -0.44],
			[rng.randf_range(0.68, 0.94), rng.randf_range(58.0, 80.0), rng.randf_range(22.0, 30.0), 0.58],
			[rng.randf_range(-0.94, -0.68), rng.randf_range(58.0, 80.0), rng.randf_range(22.0, 30.0), -0.58],
		]
		for spec: Array in flame_specs:
			var fl: _MuzzleFlame = _MuzzleFlame.new()
			fl.shot_idx = b_idx
			fl.ang_off = float(spec[0])
			fl.flame_len = float(spec[1]) * shot_scale
			fl.flame_w = float(spec[2]) * shot_scale
			fl.curl = float(spec[3])
			_flames.append(fl)

		# 2c. 抛壳窗弹出的亮金铜+樱粉 12 号霰弹壳（带重力抛物线与地面弹跳）
		var sh_cnt: int = shell_counts[b_idx]
		for shi: int in range(sh_cnt):
			var sh: _ShellCasing = _ShellCasing.new()
			sh.shot_idx = b_idx
			sh.spawn_time = st_base + float(shi) * 0.018
			sh.vx = eject_sign * rng.randf_range(105.0, 195.0) + rng.randf_range(-24.0, 24.0)
			sh.vy = -rng.randf_range(200.0, 290.0)
			sh.rot0 = rng.randf_range(0.0, TAU)
			sh.spin = rng.randf_range(-19.0, 19.0)
			sh.floor_off_y = rng.randf_range(36.0, 62.0)
			_shells.append(sh)

		# 2d. 体积硝烟团
		var sm_cnt: int = smoke_counts[b_idx]
		for smi: int in range(sm_cnt):
			var sm: _SmokePuff = _SmokePuff.new()
			sm.shot_idx = b_idx
			sm.spawn_time = st_base + rng.randf_range(0.0, 0.026)
			var sm_ang: float = aim_angle + rng.randf_range(-0.55, 0.55) * half_cone
			if smi >= sm_cnt - 2:
				sm_ang = aim_angle + (1.0 if (smi & 1) == 0 else -1.0) * deg_to_rad(rng.randf_range(64.0, 82.0))
			var spd: float = rng.randf_range(105.0, 235.0)
			sm.vel = Vector2(cos(sm_ang) * spd, sin(sm_ang) * spd - rng.randf_range(18.0, 44.0))
			sm.size0 = rng.randf_range(54.0, 78.0) * shot_scale
			sm.size1 = rng.randf_range(140.0, 210.0) * shot_scale
			sm.rot0 = rng.randf_range(0.0, TAU)
			sm.spin = rng.randf_range(-1.3, 1.3)
			sm.dur = rng.randf_range(0.40, 0.56)
			_smoke_puffs.append(sm)

	# 3. 幕三阿拜多斯光环圣域上升治愈光尘（28 颗广泛铺开于 x=-235..+235）
	for mi: int in range(28):
		var m: _HealMote = _HealMote.new()
		m.x_off = rng.randf_range(-235.0, 235.0)
		m.y_start = rng.randf_range(-34.0, 125.0)
		m.rise_dist = rng.randf_range(125.0, 235.0)
		m.sway_amp = rng.randf_range(9.0, 22.0)
		m.sway_freq = rng.randf_range(4.0, 7.2)
		m.phase = rng.randf_range(0.0, TAU)
		m.delay = HALO_START_TIME + rng.randf_range(0.0, 0.24)
		m.dur = rng.randf_range(0.38, 0.56)
		m.sz = rng.randf_range(12.0, 23.0)
		m.tone = mi % 3
		_heal_motes.append(m)


func _process(delta: float) -> void:
	if _released or TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)

	var anchor: Vector2 = get_anchor_local()

	# 幕一铁壁重砸音效与轻震屏
	if not _played_slam_sfx and age >= SLAM_IMPACT_TIME:
		_played_slam_sfx = true
		AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.04, 0.6, 0.02)
		VFXManager.add_camera_trauma(0.18)

	# 幕二霰弹第 1 发（触发第 2 发重型霰弹玩法清算回调）
	if not _played_shot1_sfx and age >= SHOT1_TIME:
		_played_shot1_sfx = true
		AudioManager.play_sfx(&"sfx_hit_crit", 0.05, 0.8, 0.02)
		VFXManager.add_camera_trauma(0.16)
		if _on_blast_callback.is_valid():
			var obj1: Object = _on_blast_callback.get_object()
			if obj1 == null or is_instance_valid(obj1):
				_on_blast_callback.call(1)

	# 幕二霰弹第 2 发（过载收尾爆轰，触发第 3 发重型霰弹玩法清算回调；保持画面通透利落）
	if not _played_shot2_sfx and age >= SHOT2_TIME:
		_played_shot2_sfx = true
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.4, 0.02)
		VFXManager.add_camera_trauma(0.24)
		if _on_blast_callback.is_valid():
			var cb2: Callable = _on_blast_callback
			_on_blast_callback = Callable()
			var obj2: Object = cb2.get_object()
			if obj2 == null or is_instance_valid(obj2):
				cb2.call(2)

	# 幕三阿拜多斯光环圣域展开轻吟
	if not _played_halo_sfx and age >= ACT2_END:
		_played_halo_sfx = true
		AudioManager.play_sfx(&"sfx_skill_love_shield", 0.04, 0.2, 0.03)

	# 为刚触发的弹壳与硝烟锁定发射瞬间世界坐标（后续在世界空间自然抛落，不随主角走位平移）
	var gun_muzzle: Vector2 = _get_gun_muzzle_local(anchor)
	var gun_eject: Vector2 = _get_gun_eject_local(anchor)
	for sh: _ShellCasing in _shells:
		if not sh.spawned and age >= sh.spawn_time:
			sh.spawned = true
			sh.origin_local = gun_eject
	for sm: _SmokePuff in _smoke_puffs:
		if not sm.spawned and age >= sm.spawn_time:
			sm.spawned = true
			sm.origin_local = gun_muzzle

	if age >= TOTAL_DUR:
		_release_self()
		return
	_queue_redraw_all()


func _release_self() -> void:
	if _released:
		return
	if not PoolManager.release_node(self):
		on_pool_released()
		queue_free()


## ==================== 姿态与几何计算（确保星野本体 100% 清晰可见） ====================

func _get_side_up_vec() -> Vector2:
	var aim_dir: Vector2 = Vector2.from_angle(aim_angle)
	var facing_left: bool = cos(aim_angle) < -0.05
	return Vector2(-aim_dir.y, aim_dir.x) * (1.0 if facing_left else -1.0)


func _get_shield_center_local(anchor: Vector2) -> Vector2:
	var aim_dir: Vector2 = Vector2.from_angle(aim_angle)
	var side_up: Vector2 = _get_side_up_vec()
	var drop_y: float = 0.0
	if age < SLAM_IMPACT_TIME:
		var u: float = clampf(age / SLAM_IMPACT_TIME, 0.0, 1.0)
		drop_y = lerpf(-132.0, 0.0, u * u)
	# 幕一重砸矗立正前方 (+112px)；幕二顺滑侧移至星野防御侧翼，彻底避让荷鲁斯之眼霰弹枪射界！
	var act1_pos: Vector2 = anchor + aim_dir * 112.0 + Vector2(0.0, 4.0 + drop_y)
	var flank_pos: Vector2 = anchor + aim_dir * 58.0 - side_up * 88.0 + Vector2(0.0, 6.0)
	var shift_t: float = smoothstep(0.20, 0.30, age)
	return act1_pos.lerp(flank_pos, shift_t)


func _compute_gun_recoil_kick() -> float:
	var kick: float = 0.0
	var shot_times: Array[float] = [SHOT1_TIME, SHOT2_TIME]
	var kicks: Array[float] = [18.0, 26.0]
	for i: int in range(2):
		var dt_s: float = age - shot_times[i]
		if dt_s >= 0.0 and dt_s < 0.24:
			kick += kicks[i] * exp(-dt_s * 16.0)
	return kick


func _compute_gun_pitch_rad() -> float:
	var facing_left: bool = cos(aim_angle) < -0.05
	var pitch_sign: float = 1.0 if facing_left else -1.0
	var pitch: float = 0.0
	if age >= 0.23 and age < 0.30:
		var swing_u: float = clampf((age - 0.23) / 0.07, 0.0, 1.0)
		var swing_e: float = 1.0 - pow(1.0 - swing_u, 3.0)
		pitch += pitch_sign * lerpf(-0.34, 0.0, swing_e)
	var shot_times: Array[float] = [SHOT1_TIME, SHOT2_TIME]
	var pitches: Array[float] = [deg_to_rad(4.2), deg_to_rad(6.6)]
	for i: int in range(2):
		var dt_s: float = age - shot_times[i]
		if dt_s >= 0.0 and dt_s < 0.22:
			pitch += pitch_sign * pitches[i] * exp(-dt_s * 15.0)
	return pitch


func _compute_gun_len() -> float:
	var enter_u: float = clampf((age - 0.23) / 0.07, 0.0, 1.0)
	var enter_e: float = 1.0 - pow(1.0 - enter_u, 3.0)
	return 298.0 * lerpf(0.74, 1.0, enter_e)


func _get_gun_pivot_local(anchor: Vector2) -> Vector2:
	var aim_dir: Vector2 = Vector2.from_angle(aim_angle)
	var side_up: Vector2 = _get_side_up_vec()
	var recoil: float = _compute_gun_recoil_kick()
	# 枪托稳踞星野上侧翼 (+48px 前置, +38px 上提)，与侧移后的铁壁盾零重叠且 100% 露脸
	return anchor + aim_dir * (48.0 - recoil * 0.65) + side_up * 38.0


func _get_gun_muzzle_local(anchor: Vector2) -> Vector2:
	var pivot: Vector2 = _get_gun_pivot_local(anchor)
	var gun_rot: float = aim_angle + _compute_gun_pitch_rad()
	var gun_dir: Vector2 = Vector2.from_angle(gun_rot)
	var gun_normal: Vector2 = Vector2(-gun_dir.y, gun_dir.x)
	var facing_left: bool = cos(aim_angle) < -0.05
	var flip_y: float = -1.0 if facing_left else 1.0
	var gun_len: float = _compute_gun_len()
	var gun_h: float = gun_len * (108.0 / 480.0)
	if _shotgun_tex != null:
		var src_rect: Rect2 = _get_tight_src_rect(_shotgun_tex)
		gun_h = gun_len * (src_rect.size.y / maxf(src_rect.size.x, 1.0))
	# 新 512x220 紧密裁切荷鲁斯霰弹枪贴图：上枪管口位于 x=98.5%, y=-28%（严格对齐枪口中心）
	return pivot + gun_dir * (gun_len * 0.985) + gun_normal * (-0.28 * gun_h * flip_y)


func _get_gun_eject_local(anchor: Vector2) -> Vector2:
	var pivot: Vector2 = _get_gun_pivot_local(anchor)
	var gun_rot: float = aim_angle + _compute_gun_pitch_rad()
	var gun_dir: Vector2 = Vector2.from_angle(gun_rot)
	var gun_normal: Vector2 = Vector2(-gun_dir.y, gun_dir.x)
	var facing_left: bool = cos(aim_angle) < -0.05
	var flip_y: float = -1.0 if facing_left else 1.0
	var gun_len: float = _compute_gun_len()
	var gun_h: float = gun_len * (108.0 / 480.0)
	if _shotgun_tex != null:
		var src_rect: Rect2 = _get_tight_src_rect(_shotgun_tex)
		gun_h = gun_len * (src_rect.size.y / maxf(src_rect.size.x, 1.0))
	# 抛壳窗精准位于机匣中段 x=50%, y=-29%
	return pivot + gun_dir * (gun_len * 0.50) + gun_normal * (-0.29 * gun_h * flip_y)


## ==================== 统一分发 4 层绘制 ====================

func draw_layer_pass(ci: CanvasItem, pass_id: int) -> void:
	_ensure_textures()
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var anchor: Vector2 = get_anchor_local()
	if pass_id == PASS_BACK_MIX:
		_draw_back_mix(ci, anchor, op)
	elif pass_id == PASS_BACK_ADD:
		_draw_back_add(ci, anchor, op)
	elif pass_id == PASS_FRONT_ADD:
		_draw_front_add(ci, anchor, op)


## 主层（z=91, BLEND_MODE_MIX）：枪口冷暖硝烟、铁壁荷鲁斯防爆盾本体、荷鲁斯之眼霰弹枪本体、抛壳弹壳
func _draw() -> void:
	_ensure_layers()
	_ensure_textures()
	var op: float = VFXManager.player_vfx_opacity
	if op <= 0.01:
		return
	var anchor: Vector2 = get_anchor_local()
	_draw_smoke_puffs(self, op)
	_draw_shotgun_blast_mix(self, anchor, op)
	_draw_iron_horus_shield(self, anchor, op)
	_draw_eye_of_horus_shotgun(self, anchor, op)
	_draw_ejected_shells(self, op)


## 底层 MIX（z=45，严格在星野 z=50 之下）：幕一大尺度护盾等离子穹顶底色 + 幕三大气阿拜多斯光环圣域
func _draw_back_mix(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	var wave_tex: Texture2D = _wave_tex
	var glow_tex: Texture2D = _get_soft_glow_tex()

	# === 幕一（0.04–0.54s）：大尺度柔光体积等离子护盾穹顶（扩展至 560px，紧随主角且保清中心星野）===
	if age >= 0.04 and age < 0.56:
		var dome_u: float = clampf((age - 0.04) / 0.52, 0.0, 1.0)
		var dome_enter: float = 1.0 - pow(1.0 - clampf((age - 0.04) / 0.13, 0.0, 1.0), 3.0)
		var dome_fade: float = dome_enter * (1.0 - smoothstep(0.46, 1.0, dome_u)) * op
		var dome_d: float = lerpf(310.0, 560.0, 1.0 - pow(1.0 - dome_u, 2.2))
		if wave_tex != null:
			_draw_centered_sprite(ci, wave_tex, anchor, Vector2(dome_d, dome_d), age * 0.42, Color(1.00, 1.04, 1.10, 0.42 * dome_fade))
			_draw_centered_sprite(ci, wave_tex, anchor, Vector2(dome_d * 0.78, dome_d * 0.78), -age * 0.55 + 1.2, Color(1.14, 0.90, 1.06, 0.26 * dome_fade))
		else:
			_draw_centered_sprite(ci, glow_tex, anchor, Vector2(dome_d, dome_d), 0.0, Color(0.32, 0.92, 1.15, 0.26 * dome_fade))

	# === 幕一（0.06–0.48s）：世界空间扩展清弹等离子浪潮底晕（大尺度 940px）===
	if age >= SLAM_IMPACT_TIME - 0.01 and age < 0.50:
		var wu: float = clampf((age - (SLAM_IMPACT_TIME - 0.01)) / 0.44, 0.0, 1.0)
		var we: float = 1.0 - pow(1.0 - wu, 2.6)
		var wf: float = clampf(wu / 0.12, 0.0, 1.0) * (1.0 - smoothstep(0.38, 1.0, wu)) * op
		var wave_d: float = lerpf(260.0, minf(effect_radius * 1.38, 940.0), we)
		if wave_tex != null:
			_draw_centered_sprite(ci, wave_tex, Vector2.ZERO, Vector2(wave_d, wave_d), aim_angle + wu * 0.45, Color(1.00, 1.05, 1.10, 0.30 * wf))

	# === 幕三（0.58–1.18s）：宏大阿拜多斯神圣光环圣域（475px 雕塑光环 + 560px 双层旋转圣域云雾）===
	if age >= HALO_START_TIME:
		var hu: float = clampf((age - HALO_START_TIME) / (TOTAL_DUR - HALO_START_TIME), 0.0, 1.0)
		var h_enter: float = 1.0 - pow(1.0 - clampf(hu / 0.20, 0.0, 1.0), 3.0)
		var h_overshoot: float = lerpf(0.52, 1.04, clampf(hu / 0.18, 0.0, 1.0)) if hu < 0.18 else lerpf(1.04, 1.0, clampf((hu - 0.18) / 0.16, 0.0, 1.0))
		var h_fade: float = h_enter * (1.0 - smoothstep(0.66, 1.0, hu)) * op
		var halo_center: Vector2 = anchor + Vector2(0.0, -18.0 - sin(hu * PI) * 7.0)
		var breath: float = 1.0 + sin(age * 9.0) * 0.028
		var halo_sz: float = 472.0 * h_overshoot * breath

		# 1. 宽广奢华的双层反向旋转阿拜多斯圣域底雾（560px 外层 + 450px 内层 + 4 团外围飘渺青粉圣云）
		if wave_tex != null:
			var mist_scale: float = lerpf(0.68, 1.04, h_enter)
			_draw_centered_sprite(ci, wave_tex, anchor + Vector2(0.0, 4.0), Vector2(560.0 * mist_scale, 510.0 * mist_scale), -age * 0.30, Color(0.98, 1.04, 1.10, 0.30 * h_fade))
			_draw_centered_sprite(ci, wave_tex, anchor + Vector2(0.0, -6.0), Vector2(450.0 * mist_scale, 410.0 * mist_scale), age * 0.38 + 0.9, Color(1.14, 0.92, 1.08, 0.24 * h_fade))
			for oi: int in range(4):
				var o_ang: float = age * 0.42 + float(oi) * (TAU * 0.25)
				var o_pos: Vector2 = anchor + Vector2(cos(o_ang) * 228.0, sin(o_ang) * 165.0)
				var o_col: Color = Color(0.96, 1.05, 1.12, 0.18 * h_fade) if (oi % 2 == 0) else Color(1.12, 0.90, 1.08, 0.16 * h_fade)
				_draw_centered_sprite(ci, wave_tex, o_pos, Vector2(265.0 * mist_scale, 235.0 * mist_scale), -o_ang * 0.6, o_col)

		# 2. 深海蓝底影 + 原色清晰 472px 阿拜多斯同心光环（严控不过曝，环纹与侧翼纤毫毕现）
		if _halo_tex != null:
			var h_rot: float = sin(age * 2.2) * 0.035
			_draw_centered_sprite(ci, _halo_tex, halo_center + Vector2(0.0, 5.0), Vector2(halo_sz * 1.04, halo_sz * 1.04), h_rot, Color(0.03, 0.08, 0.18, 0.44 * h_fade))
			_draw_centered_sprite(ci, _halo_tex, halo_center, Vector2(halo_sz, halo_sz), h_rot, Color(1.00, 1.03, 1.08, 0.94 * h_fade))
		else:
			_draw_centered_sprite(ci, glow_tex, halo_center, Vector2(halo_sz * 0.9, halo_sz * 0.9), 0.0, Color(0.45, 1.10, 1.25, 0.45 * h_fade))


## 底层 ADD（z=46，仍在星野 z=50 之下）：幕一扩展柔光浪潮、清弹星芒与幕三超克制光环轻辉
func _draw_back_add(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	var wave_tex: Texture2D = _wave_tex
	var glow_tex: Texture2D = _get_soft_glow_tex()

	# === 幕一护盾重砸扩散等离子波与柔光收尖月牙带（大尺度 620px 直径）===
	if age >= SLAM_IMPACT_TIME - 0.01 and age < 0.48:
		var wu: float = clampf((age - (SLAM_IMPACT_TIME - 0.01)) / 0.42, 0.0, 1.0)
		var we: float = 1.0 - pow(1.0 - wu, 2.8)
		var wf: float = clampf(wu / 0.10, 0.0, 1.0) * (1.0 - smoothstep(0.34, 1.0, wu)) * op
		var wave_r: float = lerpf(118.0, minf(effect_radius * 0.72, 520.0), we)

		if wave_tex != null:
			var d_out: float = wave_r * 2.10
			_draw_centered_sprite(ci, wave_tex, Vector2.ZERO, Vector2(d_out, d_out), aim_angle + wu * 0.60, Color(0.76, 1.04, 1.22, 0.24 * wf))
			_draw_centered_sprite(ci, wave_tex, anchor, Vector2(d_out * 0.64, d_out * 0.64), -aim_angle - wu * 0.46, Color(1.14, 0.76, 1.02, 0.18 * wf))

		# 两段柔和宽幅的收尖填充等离子风弧（克制亮度不过曝）
		var arc_rot: float = aim_angle + wu * 0.52
		_draw_tapered_arc(ci, Vector2.ZERO, wave_r, arc_rot - 1.32, arc_rot + 1.32, lerpf(32.0, 6.0, wu), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.42 * wf), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.48 * wf), 24, 0.85, 0.50)
		_draw_tapered_arc(ci, Vector2.ZERO, wave_r * 0.88, arc_rot + PI - 1.15, arc_rot + PI + 1.15, lerpf(24.0, 5.0, wu), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.36 * wf), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.42 * wf), 22, 0.85, 0.50)

	# === 幕一清弹星芒（柔光四角星 + 微晕，遍布整个 500px 清弹力场）===
	var max_v_r: float = minf(effect_radius * 0.68, 490.0)
	for g: _VaporGlint in _vapor_glints:
		var gt: float = age - g.delay
		if gt < 0.0 or gt > g.dur:
			continue
		var gu: float = gt / g.dur
		var gf: float = sin(gu * PI) * op
		var gr: float = lerpf(115.0, max_v_r * g.radial_ratio, 1.0 - pow(1.0 - gu, 2.2))
		var gp: Vector2 = Vector2.from_angle(g.ang) * gr
		var gcol: Color = COL_SAKURA if g.is_sakura else COL_CYAN
		_draw_centered_sprite(ci, glow_tex, gp, Vector2(g.sz * 2.2, g.sz * 2.2), 0.0, Color(gcol.r, gcol.g, gcol.b, 0.28 * gf))
		_draw_star_flare(ci, gp, g.sz * (0.75 + 0.40 * sin(gu * PI)), g.sz * 0.22, g.ang + gu * 1.4, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.68 * gf), Color(gcol.r, gcol.g, gcol.b, 0.0))

	# === 幕三阿拜多斯光环：仅保留单层极轻边缘呼吸微光（<= 0.12），零白色底团，绝不漂白星野五官与环纹！===
	if age >= HALO_START_TIME:
		var hu: float = clampf((age - HALO_START_TIME) / (TOTAL_DUR - HALO_START_TIME), 0.0, 1.0)
		var h_enter: float = 1.0 - pow(1.0 - clampf(hu / 0.20, 0.0, 1.0), 3.0)
		var h_fade: float = h_enter * (1.0 - smoothstep(0.64, 1.0, hu)) * op
		var halo_center: Vector2 = anchor + Vector2(0.0, -18.0 - sin(hu * PI) * 7.0)
		var pulse: float = 0.78 + 0.22 * sin(age * 9.0)
		var base_sz: float = 472.0 * (lerpf(0.55, 1.04, clampf(hu / 0.18, 0.0, 1.0)) if hu < 0.18 else lerpf(1.04, 1.0, clampf((hu - 0.18) / 0.16, 0.0, 1.0)))

		if _halo_tex != null:
			var rot_s: float = sin(age * 2.2) * 0.035
			_draw_centered_sprite(ci, _halo_tex, halo_center, Vector2(base_sz * 1.03, base_sz * 1.03), rot_s, Color(0.38, 0.85, 1.05, 0.12 * pulse * h_fade))

		# 圣域外沿两道轻柔旋转的青粉微风丝带（在 r=265..310px 处轻拢全屏圣域边界，远离星野面部）
		var r_breeze: float = lerpf(210.0, 295.0, h_enter)
		var b_rot: float = age * 0.75
		_draw_tapered_arc(ci, anchor, r_breeze, b_rot - 1.15, b_rot + 1.15, 18.0 * h_fade, Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.24 * h_fade), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.26 * h_fade), 22, 0.85, 0.50)
		_draw_tapered_arc(ci, anchor, r_breeze * 0.92, b_rot + PI - 1.05, b_rot + PI + 1.05, 15.0 * h_fade, Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.22 * h_fade), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.24 * h_fade), 20, 0.85, 0.50)


## 顶层 ADD（z=93）：幕一盾面冲击波瓣、幕二宽幅鲜明青粉金等离子霰弹爆轰、幕三宽屏上升治愈光尘
func _draw_front_add(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	var wave_tex: Texture2D = _wave_tex
	var glow_tex: Texture2D = _get_soft_glow_tex()
	var aim_dir: Vector2 = Vector2.from_angle(aim_angle)

	# === 幕一（0.07–0.32s）：铁壁荷鲁斯重砸落地瞬间盾前等离子冲击爆瓣 ===
	if age >= SLAM_IMPACT_TIME and age < 0.34:
		var su: float = clampf((age - SLAM_IMPACT_TIME) / 0.26, 0.0, 1.0)
		var se: float = 1.0 - pow(1.0 - su, 2.8)
		var sf: float = (1.0 - smoothstep(0.25, 1.0, su)) * op
		var shield_front: Vector2 = _get_shield_center_local(anchor) + aim_dir * 38.0
		if wave_tex != null:
			var stretch_x: float = lerpf(150.0, 340.0, se)
			var stretch_y: float = lerpf(190.0, 370.0, se)
			_draw_centered_sprite(ci, wave_tex, shield_front + aim_dir * (se * 42.0), Vector2(stretch_x, stretch_y), aim_angle, Color(0.76, 1.06, 1.24, 0.34 * sf))
			_draw_centered_sprite(ci, wave_tex, shield_front + aim_dir * (se * 24.0), Vector2(stretch_x * 0.72, stretch_y * 0.76), aim_angle + 0.12, Color(1.16, 0.74, 1.02, 0.24 * sf))
		# 盾底落地柔光横闪
		_draw_centered_sprite(ci, glow_tex, _get_shield_center_local(anchor) + Vector2(0.0, 94.0), Vector2(lerpf(145.0, 310.0, se), lerpf(46.0, 24.0, su)), 0.0, Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.38 * sf))
		# 前向收尖等离子护盾冲击月牙
		_draw_tapered_arc(ci, _get_shield_center_local(anchor), lerpf(68.0, 265.0, se), aim_angle - 1.18, aim_angle + 1.18, lerpf(30.0, 5.5, su), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.48 * sf), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.54 * sf), 22, 0.84, 0.45)

	# === 幕二（0.28–0.76s）：荷鲁斯之眼 2 连发宽幅等离子霰弹轰击（鲜明樱粉+冰青+香槟金，杜绝死白坨！）===
	var gun_rot: float = aim_angle + _compute_gun_pitch_rad()
	var gun_dir: Vector2 = Vector2.from_angle(gun_rot)
	var muzzle: Vector2 = _get_gun_muzzle_local(anchor)
	var shot_times: Array[float] = [SHOT1_TIME, SHOT2_TIME]
	var cone_reach: float = clampf(effect_radius * 0.76, 460.0, 580.0)

	# 预击发微小枪口聚光星芒（0.25–0.30s）
	if age >= 0.25 and age < SHOT1_TIME:
		var pre_u: float = (age - 0.25) / (SHOT1_TIME - 0.25)
		var pre_a: float = sin(pre_u * PI) * op
		_draw_star_flare(ci, muzzle, 32.0 * pre_u, 6.5 * pre_u, gun_rot, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.62 * pre_a), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.0))

	for b_idx: int in range(2):
		var dt_b: float = age - shot_times[b_idx]
		var blast_dur: float = 0.26 if b_idx == 0 else 0.32
		if dt_b < 0.0 or dt_b > blast_dur:
			continue
		var shot_scale: float = 0.92 if b_idx == 0 else 1.16
		var bu: float = clampf(dt_b / blast_dur, 0.0, 1.0)
		var be: float = 1.0 - pow(1.0 - bu, 2.8)
		var bf: float = (1.0 - smoothstep(0.22, 1.0, bu)) * op

		# 1. 克制型 ADD 手绘等离子轰击锥高光（主色彩由主层 MIX 轰击云团托起，此处 <= 0.28 绝不过曝！）
		var c_len: float = lerpf(295.0, cone_reach * shot_scale, be)
		var c_wid: float = lerpf(225.0, 415.0 * shot_scale, be)
		var cone_center: Vector2 = muzzle + aim_dir * (c_len * 0.46)
		if wave_tex != null:
			_draw_centered_sprite(ci, wave_tex, cone_center, Vector2(c_len, c_wid), aim_angle, Color(1.22, 0.72, 1.04, 0.26 * bf))
			_draw_centered_sprite(ci, wave_tex, muzzle + aim_dir * (c_len * 0.34), Vector2(c_len * 0.74, c_wid * 0.64), aim_angle, Color(0.66, 1.06, 1.24, 0.26 * bf))
		else:
			_draw_centered_sprite(ci, glow_tex, cone_center, Vector2(c_len, c_wid * 0.8), aim_angle, Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.26 * bf))

		# 2. 宽幅多层次波奇级渐隐收尖冲击月牙带（外樱粉 + 内冰青 + 滞后香槟金，克制不过曝）
		var wave_r: float = lerpf(95.0, cone_reach * 0.94 * shot_scale, be)
		var arc_span: float = deg_to_rad(44.0 if b_idx == 0 else 50.0)
		_draw_tapered_arc(ci, muzzle, wave_r, aim_angle - arc_span, aim_angle + arc_span, lerpf(42.0, 8.0, bu) * shot_scale, Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.48 * bf), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.52 * bf), 26, 0.84, 0.54)
		_draw_tapered_arc(ci, muzzle, wave_r * 1.03, aim_angle - arc_span * 0.88, aim_angle + arc_span * 0.88, lerpf(16.0, 3.2, bu) * shot_scale, Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.52 * bf), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.56 * bf), 24, 0.86, 0.40)
		if b_idx == 1 and dt_b > 0.035:
			var bu2: float = clampf((dt_b - 0.035) / 0.26, 0.0, 1.0)
			var be2: float = 1.0 - pow(1.0 - bu2, 2.7)
			var bf2: float = (1.0 - smoothstep(0.24, 1.0, bu2)) * 0.48 * op
			_draw_tapered_arc(ci, muzzle, lerpf(64.0, cone_reach * 0.78, be2), aim_angle - arc_span * 1.06, aim_angle + arc_span * 1.06, lerpf(24.0, 4.5, bu2), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.46 * bf2), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.50 * bf2), 24, 0.84, 0.48)

		# 3. 枪口多瓣樱粉-冰青-香槟金丝带爆焰（大幅克制叠加 Alpha 至 0.36/0.40，清晰分层绝不糊白！）
		if dt_b < 0.16:
			var mu: float = dt_b / 0.16
			var mf: float = (1.0 - pow(mu, 1.45)) * op
			var pinch: float = 1.0 - mu * 0.58
			for fl: _MuzzleFlame in _flames:
				if fl.shot_idx != b_idx:
					continue
				var fdir: Vector2 = Vector2.from_angle(gun_rot + fl.ang_off)
				var flen: float = fl.flame_len * (0.94 + 0.24 * sin(mu * PI))
				var fw: float = fl.flame_w * pinch
				_draw_flame_tongue(ci, muzzle, fdir, flen, fw, Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.38 * mf), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.34 * mf), Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.0), fl.curl)
				_draw_flame_tongue(ci, muzzle, fdir, flen * 0.62, fw * 0.50, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.42 * mf), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.36 * mf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0), fl.curl * 0.65)
			# 制退器左右 ±74° 侧喷气翼
			for side_v: float in [-1.0, 1.0]:
				var vdir: Vector2 = Vector2.from_angle(gun_rot + side_v * deg_to_rad(74.0))
				_draw_flame_tongue(ci, muzzle - gun_dir * 8.0, vdir, 62.0 * shot_scale * (1.0 - mu * 0.34), 20.0 * shot_scale * pinch, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.42 * mf), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.34 * mf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0), side_v * 0.32)
			# 枪口喉部克制暖金柔光 + 锐利四角星芒
			_draw_centered_sprite(ci, glow_tex, muzzle + gun_dir * 14.0, Vector2(104.0 * shot_scale, 90.0 * shot_scale), gun_rot, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.32 * mf))
			_draw_star_flare(ci, muzzle + gun_dir * 10.0, 74.0 * shot_scale * (1.0 - mu * 0.36), 12.0 * shot_scale * pinch, gun_rot + 0.14, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.56 * mf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0))

		# 4. 非均匀宽幅三簇等离子曳光弹丸（鲜明冰青/樱粉/香槟金，清晰锐利）
		for sk: _BuckshotStreak in _streaks:
			if sk.shot_idx != b_idx:
				continue
			var st: float = dt_b - sk.delay
			var sdur: float = 0.22 if b_idx == 0 else 0.28
			if st < 0.0 or st > sdur:
				continue
			var su: float = st / sdur
			var se: float = 1.0 - pow(1.0 - su, 2.6)
			var sf: float = (1.0 - pow(su, 1.55)) * op
			var pdir: Vector2 = Vector2.from_angle(aim_angle + sk.ang_off)
			var travel: float = lerpf(42.0, cone_reach * sk.dist_ratio * shot_scale, se)
			var slen: float = sk.streak_len * (1.06 - su * 0.54)
			var sw: float = sk.streak_w * (1.0 - su * 0.48)
			var c_mid: Color = COL_CYAN if sk.tint_kind == 0 else (COL_SAKURA if sk.tint_kind == 1 else COL_CHAMPAGNE)
			var c_tail: Color = COL_AZURE if sk.tint_kind == 0 else COL_ROSE
			_draw_velocity_streak(
				ci,
				muzzle + pdir * travel,
				pdir,
				slen,
				sw,
				Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.66 * sf),
				Color(c_mid.r, c_mid.g, c_mid.b, 0.64 * sf),
				Color(c_tail.r, c_tail.g, c_tail.b, 0.0),
				0.18
			)

	# === 幕三（0.58–1.18s）：28 颗宽屏阿拜多斯治愈圣域上升光尘 ===
	if age >= HALO_START_TIME:
		for m: _HealMote in _heal_motes:
			var mt: float = age - m.delay
			if mt < 0.0 or mt > m.dur:
				continue
			var mu: float = mt / m.dur
			var mf: float = sin(mu * PI) * op
			var mx: float = anchor.x + m.x_off + sin(age * m.sway_freq + m.phase) * m.sway_amp
			var my: float = anchor.y + m.y_start - m.rise_dist * (1.0 - pow(1.0 - mu, 1.8))
			var mp: Vector2 = Vector2(mx, my)
			var mcol: Color = COL_CYAN if m.tone == 0 else (COL_SAKURA if m.tone == 1 else COL_CHAMPAGNE)
			_draw_centered_sprite(ci, glow_tex, mp, Vector2(m.sz * 2.3, m.sz * 2.3), 0.0, Color(mcol.r, mcol.g, mcol.b, 0.28 * mf))
			_draw_star_flare(ci, mp, m.sz * (0.85 + 0.25 * sin(age * 14.0 + m.phase)), m.sz * 0.26, 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.68 * mf), Color(mcol.r, mcol.g, mcol.b, 0.0))


## ==================== 武器与实体绘制（主层 MIX） ====================

## 幕二 MIX 层宽幅手绘等离子轰击体积云（在枪身下层渲染，饱满呈现冰青+樱粉手绘质感且永不惨白过曝）
func _draw_shotgun_blast_mix(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	if _wave_tex == null or age < SHOT1_TIME:
		return
	var aim_dir: Vector2 = Vector2.from_angle(aim_angle)
	var muzzle: Vector2 = _get_gun_muzzle_local(anchor)
	var shot_times: Array[float] = [SHOT1_TIME, SHOT2_TIME]
	var cone_reach: float = clampf(effect_radius * 0.76, 460.0, 580.0)
	for b_idx: int in range(2):
		var dt_b: float = age - shot_times[b_idx]
		var blast_dur: float = 0.26 if b_idx == 0 else 0.34
		if dt_b < 0.0 or dt_b > blast_dur:
			continue
		var shot_scale: float = 0.92 if b_idx == 0 else 1.16
		var bu: float = clampf(dt_b / blast_dur, 0.0, 1.0)
		var be: float = 1.0 - pow(1.0 - bu, 2.8)
		var bf: float = (1.0 - smoothstep(0.24, 1.0, bu)) * op
		var c_len: float = lerpf(280.0, cone_reach * shot_scale, be)
		var c_wid: float = lerpf(210.0, 420.0 * shot_scale, be)
		# 外层樱粉晕染等离子轰击体积云 + 内层冰青核心轰击云
		_draw_centered_sprite(ci, _wave_tex, muzzle + aim_dir * (c_len * 0.48), Vector2(c_len, c_wid), aim_angle, Color(1.16, 0.84, 1.06, 0.44 * bf))
		_draw_centered_sprite(ci, _wave_tex, muzzle + aim_dir * (c_len * 0.34), Vector2(c_len * 0.74, c_wid * 0.66), aim_angle + 0.08, Color(0.92, 1.08, 1.16, 0.42 * bf))


func _draw_iron_horus_shield(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	if _shield_tex == null or age > 0.82:
		return
	var enter_a: float = clampf(age / 0.06, 0.0, 1.0)
	var exit_a: float = 1.0 - smoothstep(0.62, 0.80, age)
	# 幕二侧移护卫时略降透明度至 0.78，让荷鲁斯之眼霰弹枪与宽幅轰击稳居视觉 C 位
	var act2_dim: float = lerpf(1.0, 0.78, smoothstep(0.22, 0.32, age))
	var alpha: float = enter_a * exit_a * act2_dim * op
	if alpha <= 0.01:
		return

	var src_rect: Rect2 = _get_tight_src_rect(_shield_tex)
	var aspect: float = src_rect.size.x / maxf(src_rect.size.y, 1.0)
	var shield_h: float = 244.0
	var shield_w: float = shield_h * aspect

	# 挤压回弹重量感（俯冲拉伸 -> 落地压扁 -> 弹性回正）
	var sx: float = 1.0
	var sy: float = 1.0
	if age < SLAM_IMPACT_TIME:
		sx = 0.86
		sy = 1.16
	else:
		var dt_imp: float = age - SLAM_IMPACT_TIME
		if dt_imp < 0.24:
			var damp: float = exp(-dt_imp * 14.0) * cos(dt_imp * 28.0)
			sx = 1.0 + 0.22 * damp
			sy = 1.0 - 0.18 * damp
		if age > 0.62:
			var out_u: float = clampf((age - 0.62) / 0.18, 0.0, 1.0)
			sx *= lerpf(1.0, 0.88, out_u)
			sy *= lerpf(1.0, 1.08, out_u)

	var facing_left: bool = cos(aim_angle) < -0.05
	var flip_x: float = -1.0 if facing_left else 1.0
	var lean_rot: float = clampf(sin(aim_angle) * 0.22 * flip_x, -0.22, 0.22) + flip_x * 0.05
	var pos: Vector2 = _get_shield_center_local(anchor)
	var dst_rect: Rect2 = Rect2(-shield_w * 0.5, -shield_h * 0.5, shield_w, shield_h)

	# 1. 柔和阿拜多斯冰青外背光
	ci.draw_set_transform(pos, lean_rot, Vector2(flip_x * sx * 1.09, sy * 1.06))
	ci.draw_texture_rect_region(_shield_tex, dst_rect, src_rect, Color(0.36, 1.10, 1.34, 0.26 * alpha))
	# 2. 暗蓝深影硬朗底衬（令银白青盾牌在任意明亮/暗色地图轮廓分明）
	ci.draw_set_transform(pos + Vector2(0.0, 4.0), lean_rot, Vector2(flip_x * sx * 1.03, sy * 1.02))
	ci.draw_texture_rect_region(_shield_tex, dst_rect, src_rect, Color(0.04, 0.06, 0.14, 0.72 * alpha))
	# 3. 清晰锐利高清「铁壁荷鲁斯」本体
	ci.draw_set_transform(pos, lean_rot, Vector2(flip_x * sx, sy))
	ci.draw_texture_rect_region(_shield_tex, dst_rect, src_rect, Color(1.06, 1.06, 1.10, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_eye_of_horus_shotgun(ci: CanvasItem, anchor: Vector2, op: float) -> void:
	if _shotgun_tex == null or age < 0.23 or age > 0.80:
		return
	var enter_a: float = clampf((age - 0.23) / 0.06, 0.0, 1.0)
	var exit_a: float = 1.0 - smoothstep(0.62, 0.78, age)
	var alpha: float = enter_a * exit_a * op
	if alpha <= 0.01:
		return

	var src_rect: Rect2 = _get_tight_src_rect(_shotgun_tex)
	var aspect_h: float = src_rect.size.y / maxf(src_rect.size.x, 1.0)
	var gun_len: float = _compute_gun_len()
	var gun_h: float = gun_len * aspect_h
	var facing_left: bool = cos(aim_angle) < -0.05
	var flip_y: float = -1.0 if facing_left else 1.0

	var sq: float = 0.0
	var dt2: float = age - SHOT2_TIME
	if dt2 >= 0.0 and dt2 < 0.06:
		sq = 1.0 - dt2 / 0.06
	var sx: float = 1.0 - 0.08 * sq
	var sy: float = flip_y * (1.0 + 0.08 * sq)

	var pivot: Vector2 = _get_gun_pivot_local(anchor)
	var gun_rot: float = aim_angle + _compute_gun_pitch_rad()
	var dst_rect: Rect2 = Rect2(0.0, -gun_h * 0.5, gun_len, gun_h)

	# 1. 樱粉金外背光
	ci.draw_set_transform(pivot, gun_rot, Vector2(sx * 1.04, sy * 1.16))
	ci.draw_texture_rect_region(_shotgun_tex, dst_rect, src_rect, Color(1.28, 0.54, 0.86, 0.24 * alpha))
	# 2. 暗色硬边轮廓底衬
	ci.draw_set_transform(pivot + Vector2(0.0, 3.0), gun_rot, Vector2(sx * 1.02, sy * 1.10))
	ci.draw_texture_rect_region(_shotgun_tex, dst_rect, src_rect, Color(0.06, 0.03, 0.10, 0.74 * alpha))
	# 3. 清晰高清「荷鲁斯之眼」樱粉金霰弹枪本体
	ci.draw_set_transform(pivot, gun_rot, Vector2(sx, sy))
	ci.draw_texture_rect_region(_shotgun_tex, dst_rect, src_rect, Color(1.06, 1.04, 1.06, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_smoke_puffs(ci: CanvasItem, op: float) -> void:
	var tex: Texture2D = _wave_tex if _wave_tex != null else _get_soft_glow_tex()
	for sm: _SmokePuff in _smoke_puffs:
		if not sm.spawned:
			continue
		var st: float = age - sm.spawn_time
		if st < 0.0 or st > sm.dur:
			continue
		var su: float = st / sm.dur
		var sf: float = clampf(su / 0.14, 0.0, 1.0) * (1.0 - pow(su, 1.45)) * op
		var drag: float = 1.0 - exp(-st * 4.8)
		var sp: Vector2 = sm.origin_local + sm.vel * (drag * 0.42) + Vector2(0.0, -st * 20.0)
		var ssz: float = lerpf(sm.size0, sm.size1, pow(su, 0.74))
		var srot: float = sm.rot0 + sm.spin * st
		var lit_t: float = clampf(1.0 - st / 0.11, 0.0, 1.0)
		var scol: Color = COL_SMOKE_COOL.lerp(COL_SMOKE_WARM, lit_t)
		scol.a = 0.34 * sf
		_draw_centered_sprite(ci, tex, sp, Vector2(ssz, ssz * 0.88), srot, scol)


func _draw_ejected_shells(ci: CanvasItem, op: float) -> void:
	for sh: _ShellCasing in _shells:
		if not sh.spawned:
			continue
		var st: float = age - sh.spawn_time
		if st < 0.0 or st > 0.62:
			continue
		var sf: float = (1.0 - smoothstep(0.36, 0.62, st)) * op
		if sf <= 0.01:
			continue
		var sx_p: float = sh.origin_local.x + sh.vx * st
		var fy: float = sh.origin_local.y + sh.floor_off_y
		var sy_raw: float = sh.origin_local.y - 6.0 + sh.vy * st + 560.0 * st * st
		var sy_p: float = sy_raw
		if sy_raw > fy:
			var over: float = sy_raw - fy
			sy_p = fy - absf(sin(over * 0.095)) * minf(over * 0.36, 18.0)
		var s_rot: float = sh.rot0 + sh.spin * st
		ci.draw_set_transform(Vector2(sx_p, sy_p), s_rot, Vector2.ONE)
		ci.draw_rect(Rect2(-9.0, -4.2, 18.0, 8.4), Color(0.10, 0.05, 0.09, 0.82 * sf), true)
		ci.draw_rect(Rect2(-7.5, -3.0, 10.2, 6.0), Color(1.0, 0.50, 0.72, 0.96 * sf), true)
		ci.draw_rect(Rect2(2.7, -3.0, 4.8, 6.0), Color(0.96, 0.80, 0.38, 0.98 * sf), true)
		ci.draw_rect(Rect2(5.6, -3.0, 1.8, 6.0), Color(1.0, 0.98, 0.90, 0.92 * sf), true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## ==================== 高工艺绘制辅助原语（全填充渐隐多边形，零火柴棒线稿） ====================

static func _draw_centered_sprite(
	ci: CanvasItem,
	tex: Texture2D,
	center: Vector2,
	size: Vector2,
	rot: float,
	tint: Color
) -> void:
	if tex == null or tint.a <= 0.004 or size.x <= 0.5 or size.y <= 0.5:
		return
	ci.draw_set_transform(center, rot, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_tapered_arc(
	ci: CanvasItem,
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	peak_width: float,
	col_tail: Color,
	col_head: Color,
	segments: int = 22,
	taper_power: float = 0.82,
	inner_bias: float = 0.46
) -> void:
	if segments < 3 or peak_width <= 0.25 or absf(end_angle - start_angle) < 0.002:
		return
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	var outer_cols: PackedColorArray = PackedColorArray()
	var inner_cols: PackedColorArray = PackedColorArray()
	outer_pts.resize(segments + 1)
	inner_pts.resize(segments + 1)
	outer_cols.resize(segments + 1)
	inner_cols.resize(segments + 1)

	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(start_angle, end_angle, t)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var prof: float = pow(maxf(sin(PI * t), 0.0), taper_power)
		var w: float = peak_width * prof
		var r_out: float = radius + w * (1.0 - inner_bias)
		var r_in: float = maxf(2.0, radius - w * inner_bias)
		outer_pts[i] = center + dir * r_out
		inner_pts[i] = center + dir * r_in

		var c: Color = col_tail.lerp(col_head, t)
		c.a *= prof
		outer_cols[i] = c
		var c_in: Color = c
		c_in.a *= 0.22
		inner_cols[i] = c_in

	# 逐段凸四边形/尖端三角形条带绘制：100% 杜绝凹多边形三角剖分失败与重复顶点告警
	for i: int in range(segments):
		if i == 0:
			var tip_pts: PackedVector2Array = PackedVector2Array([outer_pts[0], outer_pts[1], inner_pts[1]])
			var tip_cols: PackedColorArray = PackedColorArray([outer_cols[0], outer_cols[1], inner_cols[1]])
			ci.draw_polygon(tip_pts, tip_cols)
		elif i == segments - 1:
			var end_pts: PackedVector2Array = PackedVector2Array([outer_pts[i], outer_pts[i + 1], inner_pts[i]])
			var end_cols: PackedColorArray = PackedColorArray([outer_cols[i], outer_cols[i + 1], inner_cols[i]])
			ci.draw_polygon(end_pts, end_cols)
		else:
			var q_pts: PackedVector2Array = PackedVector2Array([outer_pts[i], outer_pts[i + 1], inner_pts[i + 1], inner_pts[i]])
			var q_cols: PackedColorArray = PackedColorArray([outer_cols[i], outer_cols[i + 1], inner_cols[i + 1], inner_cols[i]])
			ci.draw_polygon(q_pts, q_cols)


static func _draw_velocity_streak(
	ci: CanvasItem,
	pos: Vector2,
	dir: Vector2,
	length: float,
	max_width: float,
	col_head: Color,
	col_mid: Color,
	col_tail: Color,
	head_ratio: float = 0.18
) -> void:
	if length <= 1.0 or max_width <= 0.3:
		return
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var n: Vector2 = Vector2(-d.y, d.x)
	var half_w: float = max_width * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		pos + d * (length * head_ratio),
		pos + n * half_w,
		pos - d * (length * (1.0 - head_ratio)),
		pos - n * half_w,
	])
	var cols: PackedColorArray = PackedColorArray([col_head, col_mid, col_tail, col_mid])
	ci.draw_polygon(pts, cols)


static func _draw_flame_tongue(
	ci: CanvasItem,
	base_pos: Vector2,
	dir: Vector2,
	length: float,
	width: float,
	col_base: Color,
	col_mid: Color,
	col_tip: Color,
	curl: float = 0.0
) -> void:
	if length <= 1.5 or width <= 0.5:
		return
	var d: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var n: Vector2 = Vector2(-d.y, d.x)
	const STEPS: int = 6
	var left_pts: PackedVector2Array = PackedVector2Array()
	var right_pts: PackedVector2Array = PackedVector2Array()
	var ring_cols: PackedColorArray = PackedColorArray()
	left_pts.resize(STEPS)
	right_pts.resize(STEPS)
	ring_cols.resize(STEPS)
	for i: int in range(STEPS):
		var u: float = float(i) / float(STEPS)
		var half_w: float = maxf(width * 0.5 * pow(sin(clampf(u * 0.88 + 0.12, 0.0, 1.0) * PI), 0.72) * (1.0 - u * 0.42), 0.4)
		var sway: float = sin(u * PI * 1.35) * curl * length * 0.18 + u * u * curl * length * 0.16
		var spine_p: Vector2 = base_pos + d * (length * u) + n * sway
		left_pts[i] = spine_p + n * half_w
		right_pts[i] = spine_p - n * half_w
		ring_cols[i] = col_base.lerp(col_mid, clampf(u * 1.45, 0.0, 1.0)) if u < 0.65 else col_mid.lerp(col_tip, clampf((u - 0.65) / 0.35, 0.0, 1.0))

	var bot_p: Vector2 = base_pos - d * (length * 0.06)
	var tip_p: Vector2 = base_pos + d * length + n * (curl * length * 0.30)
	# 底部圆润三角形 + 中段逐节凸四边形 + 尖端收锋三角形（100% 凸面零自交）
	ci.draw_polygon(PackedVector2Array([bot_p, left_pts[0], right_pts[0]]), PackedColorArray([col_base, ring_cols[0], ring_cols[0]]))
	for i: int in range(STEPS - 1):
		var q_pts: PackedVector2Array = PackedVector2Array([left_pts[i], left_pts[i + 1], right_pts[i + 1], right_pts[i]])
		var q_cols: PackedColorArray = PackedColorArray([ring_cols[i], ring_cols[i + 1], ring_cols[i + 1], ring_cols[i]])
		ci.draw_polygon(q_pts, q_cols)
	var last: int = STEPS - 1
	ci.draw_polygon(PackedVector2Array([left_pts[last], tip_p, right_pts[last]]), PackedColorArray([ring_cols[last], col_tip, ring_cols[last]]))


static func _draw_star_flare(
	ci: CanvasItem,
	center: Vector2,
	radius_major: float,
	radius_minor: float,
	rot: float,
	col_core: Color,
	col_tip: Color
) -> void:
	if radius_major <= 0.5 or col_core.a <= 0.005:
		return
	var ax: Vector2 = Vector2(cos(rot), sin(rot))
	var ay: Vector2 = Vector2(-ax.y, ax.x)
	var diag1: Vector2 = (ax + ay).normalized() * radius_minor
	var diag2: Vector2 = (-ax + ay).normalized() * radius_minor
	var mid_c: Color = col_core.lerp(col_tip, 0.35)
	var tips: Array[Vector2] = [ax * radius_major, ay * radius_major, -ax * radius_major, -ay * radius_major]
	var prev_diags: Array[Vector2] = [-diag2, diag1, diag2, -diag1]
	var next_diags: Array[Vector2] = [diag1, diag2, -diag1, -diag2]
	# 4 枚凸风筝形星芒翼（中心最亮 -> 翼尖柔隐，绝无凹多边形剖分风险）
	for i: int in range(4):
		var kite_pts: PackedVector2Array = PackedVector2Array([
			center,
			center + prev_diags[i],
			center + tips[i],
			center + next_diags[i],
		])
		var kite_cols: PackedColorArray = PackedColorArray([col_core, mid_c, col_tip, mid_c])
		ci.draw_polygon(kite_pts, kite_cols)

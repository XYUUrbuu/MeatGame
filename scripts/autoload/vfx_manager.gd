extends Node
## 全局视觉特效与打击感调度 Autoload（对齐 GDD v2.1 第九章与附录 A.1）。
##
## 订阅 EventBus.enemy_hit / crit_triggered / graze_success / enemy_killed，统一驱动：
## - 受击闪白 Shader（0.07s 纯白回落）
## - 局部实体顿帧 Hit Stop（0.035s–0.05s，同步冻结受击目标与刀光，绝不改写全局 Engine.time_scale）
## - 弹性伤害跳字池（普通白字 / 暴击金色 1.35× 弹跳 / 红金描边超暴击 1.70× 抖动，上限 120）
## - 受击火花 GPUParticles2D 池与轻度 Trauma 震屏
## - 冲刺青蓝残影池（0.22s 淡出）、全屏极坐标速度线 Shader（0.18s）、擦弹“唰！”漫画字效与发光扩散环

const _SPEEDLINES_SHADER: Shader = preload("res://assets/vfx/shaders/shd_screen_speedlines.gdshader")
const _SLASH_SHADER: Shader = preload("res://assets/vfx/shaders/shd_slash_dissolve.gdshader")

## 默认受击闪白持续时长（秒，对齐 GDD 9.1）。
const HIT_FLASH_DURATION_SEC: float = 0.07
## 普通主攻击局部顿帧时长（秒）。
const HITSTOP_NORMAL_SEC: float = 0.035
## 暴击主攻击局部顿帧时长（秒）。
const HITSTOP_CRIT_SEC: float = 0.045
## 超暴击主攻击局部顿帧时长（秒）。
const HITSTOP_SUPER_CRIT_SEC: float = 0.050
## 冲刺残影淡出时长（秒）。
const GHOST_TRAIL_DURATION_SEC: float = 0.22
## 默认极坐标速度线闪现时长（秒）。
const SPEEDLINES_DURATION_SEC: float = 0.18
## 轻度打击震屏 Trauma 基准值。
const TRAUMA_HIT_NORMAL: float = 0.08
const TRAUMA_HIT_CRIT_BONUS: float = 0.10
const TRAUMA_HIT_SUPER_CRIT_BONUS: float = 0.20
const TRAUMA_ENEMY_KILL: float = 0.14

const _Z_AURA_PULSE: int = 22
const _Z_SLASH_ARC: int = 88
const _Z_HIT_SPARK: int = 92
const _Z_GRAZE_RING: int = 94
const _Z_DAMAGE_NUMBER: int = 140
const _Z_COMIC_POP: int = 148
const _SPEEDLINES_LAYER: int = 40
const _KEY_AURA_PULSE: StringName = &"aura_pulse"
const _MAX_AURA_PULSES: int = 20

## 冲刺青蓝残影池节点。
class _GhostTrailNode extends Sprite2D:
	var age: float = 0.0
	var duration: float = GHOST_TRAIL_DURATION_SEC
	var start_color: Color = Color(0.42, 1.85, 2.45, 0.76)
	var end_color: Color = Color(0.16, 0.45, 1.55, 0.0)

	func activate(
		tex: Texture2D,
		world_pos: Vector2,
		sprite_offset: Vector2,
		is_flipped_h: bool,
		sprite_scale: Vector2,
		target_z: int,
		p_duration: float
	) -> void:
		texture = tex
		global_position = world_pos
		offset = sprite_offset
		flip_h = is_flipped_h
		scale = sprite_scale
		z_index = target_z
		age = 0.0
		duration = maxf(p_duration, 0.01)
		modulate = start_color

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		var t: float = clampf(age / duration, 0.0, 1.0)
		var c: Color = start_color.lerp(end_color, t * t)
		c.a *= VFXManager.player_vfx_opacity
		modulate = c
		if t >= 1.0:
			PoolManager.release_node(self)

## 弹性伤害跳字池节点（普通 / 暴击 1.35× / 超暴击 1.70×）。
class _DamageNumberNode extends Node2D:
	var label: Label = null
	var age: float = 0.0
	var duration: float = 0.56
	var base_pos: Vector2 = Vector2.ZERO
	var drift_velocity: Vector2 = Vector2.ZERO
	var peak_scale: float = 1.0
	var jitter_px: float = 0.0
	var is_crit_style: bool = false
	var is_super_style: bool = false
	var raw_amount: float = 0.0
	var rng_phase: float = 0.0

	func _init() -> void:
		z_index = _Z_DAMAGE_NUMBER
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2(-64.0, -24.0)
		label.size = Vector2(128.0, 48.0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func activate(world_pos: Vector2, amount: float, is_crit: bool, is_super_crit: bool, spread_x: float) -> void:
		age = 0.0
		raw_amount = amount
		base_pos = world_pos + Vector2(spread_x, -26.0)
		global_position = base_pos
		drift_velocity = Vector2(spread_x * 2.1, -96.0)
		rng_phase = spread_x * 1.7
		apply_style(is_crit, is_super_crit)

	func apply_style(is_crit: bool, is_super_crit: bool) -> void:
		is_crit_style = is_crit
		is_super_style = is_super_crit
		var display_value: int = maxi(int(roundf(raw_amount)), 1)
		if is_super_crit:
			duration = 0.78
			peak_scale = 1.70
			jitter_px = 4.2
			drift_velocity.y = -126.0
			label.text = "%d!!" % display_value
			label.add_theme_font_size_override(&"font_size", 30)
			label.add_theme_color_override(&"font_color", Color(2.15, 0.34, 0.20, 1.0))
			label.add_theme_color_override(&"font_outline_color", Color(1.90, 1.48, 0.24, 1.0))
			label.add_theme_constant_override(&"outline_size", 6)
		elif is_crit:
			duration = 0.66
			peak_scale = 1.35
			jitter_px = 1.4
			drift_velocity.y = -112.0
			label.text = "%d!" % display_value
			label.add_theme_font_size_override(&"font_size", 25)
			label.add_theme_color_override(&"font_color", Color(1.75, 1.38, 0.26, 1.0))
			label.add_theme_color_override(&"font_outline_color", Color(0.10, 0.08, 0.06, 1.0))
			label.add_theme_constant_override(&"outline_size", 5)
		else:
			duration = 0.52
			peak_scale = 1.0
			jitter_px = 0.0
			label.text = "%d" % display_value
			label.add_theme_font_size_override(&"font_size", 19)
			label.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 1.0))
			label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.08, 0.12, 1.0))
			label.add_theme_constant_override(&"outline_size", 4)
		scale = Vector2.ONE * (peak_scale * 0.55)
		modulate = Color.WHITE

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		var t: float = clampf(age / duration, 0.0, 1.0)
		base_pos += drift_velocity * dt
		drift_velocity.y += 220.0 * dt
		drift_velocity.x = move_toward(drift_velocity.x, 0.0, 80.0 * dt)

		var s: float = peak_scale
		if t < 0.18:
			var p: float = t / 0.18
			s = lerpf(peak_scale * 0.45, peak_scale * 1.18, 1.0 - pow(1.0 - p, 3.0))
		elif t < 0.38:
			var p: float = (t - 0.18) / 0.20
			s = lerpf(peak_scale * 1.18, peak_scale, p)
		scale = Vector2.ONE * s

		var jitter: Vector2 = Vector2.ZERO
		if jitter_px > 0.0 and t < 0.65:
			var decay: float = 1.0 - (t / 0.65)
			jitter = Vector2(
				sin(age * 92.0 + rng_phase) * jitter_px * decay,
				cos(age * 107.0 - rng_phase) * jitter_px * decay
			)
		global_position = base_pos + jitter
		modulate.a = (1.0 - clampf((t - 0.58) / 0.42, 0.0, 1.0)) * VFXManager.player_vfx_opacity
		if t >= 1.0:
			PoolManager.release_node(self)

## 受击火花 GPUParticles2D 池节点（采用墙钟寿命回收，headless 环境下同样零泄漏）。
class _HitSparkNode extends GPUParticles2D:
	var age: float = 0.0
	var max_age: float = 0.30

	func _init(shared_mat: ParticleProcessMaterial) -> void:
		z_index = _Z_HIT_SPARK
		one_shot = true
		explosiveness = 0.94
		amount = 16
		lifetime = 0.22
		emitting = false
		texture = PlaceholderArt.get_spark_texture()
		process_material = shared_mat

	func activate(world_pos: Vector2, tint: Color, burst_ratio: float) -> void:
		global_position = world_pos
		var scaled: Color = tint
		scaled.a *= VFXManager.player_vfx_opacity
		modulate = scaled
		amount_ratio = clampf(burst_ratio, 0.25, 1.0)
		age = 0.0
		max_age = lifetime + 0.08
		restart()
		emitting = true

	func on_pool_released() -> void:
		emitting = false

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		if age >= max_age:
			PoolManager.release_node(self)

## W01 UV 滚动溶解弧形刀光池节点（受 TimeManager.get_entity_delta 驱动，支持随命中一起顿帧）。
class _SlashArcNode extends Sprite2D:
	var shader_mat: ShaderMaterial = null
	var age: float = 0.0
	var duration: float = 0.19
	var follow_target: Node2D = null
	var local_offset: Vector2 = Vector2.ZERO
	var bound_attack_id: int = -1
	var release_callback: Callable = Callable()

	func _init() -> void:
		z_index = _Z_SLASH_ARC
		texture = PlaceholderArt.get_unit_white_texture()
		shader_mat = ShaderMaterial.new()
		shader_mat.shader = _SLASH_SHADER
		material = shader_mat

	func activate(
		origin: Vector2,
		angle_rad: float,
		radius_px: float,
		flip_dir: float,
		p_duration: float,
		p_follow: Node2D,
		p_offset: Vector2,
		p_attack_id: int,
		p_on_release: Callable
	) -> void:
		global_position = origin
		rotation = angle_rad
		var diameter: float = radius_px * 2.25
		scale = Vector2(diameter / 4.0, diameter / 4.0)
		age = 0.0
		duration = maxf(p_duration, 0.05)
		follow_target = p_follow
		local_offset = p_offset
		bound_attack_id = p_attack_id
		release_callback = p_on_release
		shader_mat.set_shader_parameter(&"flip_dir", flip_dir)
		shader_mat.set_shader_parameter(&"progress", 0.0)
		modulate = Color(1.0, 1.0, 1.0, VFXManager.player_vfx_opacity)

	func on_pool_released() -> void:
		TimeManager.clear_hitstop(self)
		if bound_attack_id >= 0 and release_callback.is_valid():
			release_callback.call(bound_attack_id)
		bound_attack_id = -1
		follow_target = null

	func _process(delta: float) -> void:
		var engine_scale: float = Engine.time_scale
		var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
		var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
		if entity_delta <= 0.0:
			return
		if follow_target != null and is_instance_valid(follow_target):
			global_position = follow_target.global_position + local_offset
		age += entity_delta
		var t: float = clampf(age / duration, 0.0, 1.0)
		shader_mat.set_shader_parameter(&"progress", t)
		if t >= 1.0:
			PoolManager.release_node(self)

## 擦弹成功青白 HDR 发光扩散环。
class _GrazeRingNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.26
	var start_radius: float = 40.0
	var end_radius: float = 132.0
	var ring_color: Color = Color(0.85, 2.25, 2.65, 1.0)

	func _init() -> void:
		z_index = _Z_GRAZE_RING

	func activate(world_pos: Vector2) -> void:
		global_position = world_pos
		age = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		if age >= duration:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(age / duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var r: float = lerpf(start_radius, end_radius, eased)
		var alpha: float = (1.0 - t * t) * VFXManager.player_vfx_opacity
		var col: Color = Color(ring_color.r, ring_color.g, ring_color.b, alpha)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, col, lerpf(6.5, 1.2, eased), true)
		var inner_col: Color = Color(1.9, 2.4, 2.6, alpha * 0.55)
		draw_arc(Vector2.ZERO, r * 0.80, 0.0, TAU, 36, inner_col, lerpf(2.8, 0.6, eased), true)

## 动态弹性缩放漫画拟声词池节点（如擦弹“唰！”与木鱼“功德+1”）。
class _ComicPopNode extends Node2D:
	var label: Label = null
	var age: float = 0.0
	var duration: float = 0.44
	var velocity: Vector2 = Vector2(22.0, -78.0)

	func _init() -> void:
		z_index = _Z_COMIC_POP
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2(-92.0, -32.0)
		label.size = Vector2(184.0, 64.0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override(&"font_size", 34)
		label.add_theme_color_override(&"font_color", Color(1.45, 2.25, 2.55, 1.0))
		label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.09, 0.15, 1.0))
		label.add_theme_constant_override(&"outline_size", 8)
		add_child(label)

	func activate(world_pos: Vector2, text_value: String, tint: Color, font_size_px: int = 34) -> void:
		global_position = world_pos
		label.text = text_value
		label.add_theme_font_size_override(&"font_size", font_size_px)
		label.add_theme_constant_override(&"outline_size", 5 if font_size_px <= 24 else 8)
		label.add_theme_color_override(&"font_color", tint)
		rotation = -0.06 if font_size_px <= 24 else -0.16
		age = 0.0
		duration = 0.62 if font_size_px <= 24 else 0.44
		velocity = Vector2(10.0, -72.0) if font_size_px <= 24 else Vector2(28.0, -82.0)
		scale = Vector2(0.35, 0.35)
		modulate = Color.WHITE

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		var t: float = clampf(age / duration, 0.0, 1.0)
		global_position += velocity * dt
		velocity *= maxf(1.0 - 4.2 * dt, 0.0)
		var s: float = 1.0
		if t < 0.20:
			var p: float = t / 0.20
			s = lerpf(0.35, 1.48, 1.0 - pow(1.0 - p, 3.0))
		elif t < 0.42:
			var p: float = (t - 0.20) / 0.22
			s = lerpf(1.48, 1.08, p)
		scale = Vector2.ONE * s
		modulate.a = (1.0 - clampf((t - 0.60) / 0.40, 0.0, 1.0)) * VFXManager.player_vfx_opacity
		if t >= 1.0:
			PoolManager.release_node(self)

## W03 木鱼功德声波 / W04 次元裂隙入口扩散光环（z_index = 22，严格位于敌弹与角色下方）。
class _AuraPulseNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.34
	var max_radius: float = 170.0
	var primary_color: Color = Color(1.55, 1.88, 0.55, 1.0)
	var secondary_color: Color = Color(0.38, 1.95, 1.65, 1.0)

	func _init() -> void:
		z_index = _Z_AURA_PULSE

	func activate(
		origin: Vector2,
		p_max_radius: float,
		p_primary: Color,
		p_secondary: Color,
		p_duration: float
	) -> void:
		global_position = origin
		max_radius = maxf(p_max_radius, 12.0)
		primary_color = p_primary
		secondary_color = p_secondary
		duration = maxf(p_duration, 0.06)
		age = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		var engine_scale: float = Engine.time_scale
		var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
		var entity_delta: float = TimeManager.get_combat_delta(real_delta)
		if entity_delta <= 0.0:
			return
		age += entity_delta
		if age >= duration:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(age / duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var r: float = lerpf(max_radius * 0.16, max_radius, eased)
		var alpha: float = (1.0 - t * t) * VFXManager.player_vfx_opacity
		draw_circle(Vector2.ZERO, r, Color(secondary_color.r * 0.45, secondary_color.g * 0.45, secondary_color.b * 0.45, alpha * 0.22))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.94), lerpf(8.5, 1.8, eased), true)
		draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 48, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.72), lerpf(4.0, 0.9, eased), true)
		var rot: float = t * 1.15
		var hex_pts: PackedVector2Array = PackedVector2Array()
		for k: int in range(7):
			var ang: float = rot + float(k) * TAU / 6.0
			hex_pts.append(Vector2.from_angle(ang) * (r * 0.68))
		draw_polyline(hex_pts, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.48), 2.0, true)

class _FlashEntry extends RefCounted:
	var material: ShaderMaterial = null
	var remaining: float = 0.0
	var duration: float = HIT_FLASH_DURATION_SEC

## 我方技能/刀光/跳字/残影特效透明度缩放（0.30–1.00，绝不影响敌方弹幕与预警线）。
var player_vfx_opacity: float = 1.0

var _camera: CameraController = null
var _spark_process_material: ParticleProcessMaterial = null
var _speedlines_layer: CanvasLayer = null
var _speedlines_rect: ColorRect = null
var _speedlines_material: ShaderMaterial = null
var _speedlines_remaining: float = 0.0
var _speedlines_duration: float = SPEEDLINES_DURATION_SEC
var _speedlines_peak: float = 0.0
var _active_flashes: Dictionary = {}
var _attack_vfx_map: Dictionary = {}
var _last_damage_label_by_attack: Dictionary = {}
var _spread_rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spread_rng.randomize()
	_build_shared_spark_material()
	_build_speedlines_overlay()
	_ensure_pools_registered()
	_connect_event_bus()

func _exit_tree() -> void:
	_disconnect_event_bus()

func _process(delta: float) -> void:
	if TimeManager.is_paused():
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	step_vfx(real_delta)

## 按未缩放真实时间步长推进受击闪白与全屏极坐标速度线淡出（供实机与测试复用）。
func step_vfx(real_delta: float) -> void:
	var dt: float = maxf(real_delta, 0.0)
	if dt <= 0.0:
		return

	if not _active_flashes.is_empty():
		var expired: Array[int] = []
		for key_var: Variant in _active_flashes.keys():
			var mat_id: int = int(key_var)
			var entry: _FlashEntry = _active_flashes[mat_id] as _FlashEntry
			if entry == null or entry.material == null or not is_instance_valid(entry.material):
				expired.append(mat_id)
				continue
			entry.remaining = maxf(entry.remaining - dt, 0.0)
			var ratio: float = clampf(entry.remaining / maxf(entry.duration, 0.001), 0.0, 1.0)
			entry.material.set_shader_parameter(&"flash_mix", ratio)
			if entry.remaining <= 0.00001:
				entry.material.set_shader_parameter(&"flash_mix", 0.0)
				expired.append(mat_id)
		for mat_id: int in expired:
			_active_flashes.erase(mat_id)

	if _speedlines_remaining > 0.0 and _speedlines_material != null:
		_speedlines_remaining = maxf(_speedlines_remaining - dt, 0.0)
		var t: float = 1.0 - clampf(_speedlines_remaining / maxf(_speedlines_duration, 0.001), 0.0, 1.0)
		var cur_intensity: float = _speedlines_peak * pow(1.0 - t, 1.6)
		_speedlines_material.set_shader_parameter(&"intensity", cur_intensity)
		if _speedlines_remaining <= 0.00001:
			_speedlines_peak = 0.0
			_speedlines_material.set_shader_parameter(&"intensity", 0.0)

## 绑定当前场景的 Trauma 摄像机以接收命中、击杀与武器/技能震屏。
func register_camera(camera: CameraController) -> void:
	_camera = camera

## 向当前已绑定的摄像机注入轻度 Trauma 震屏（未绑定摄像机时安全忽略）。
func add_camera_trauma(amount: float) -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.add_trauma(amount)

## 确保 VFXManager 所需的全部对象池已在 PoolManager 完成注册与轻量预热。
func ensure_pools_ready() -> void:
	_ensure_pools_registered()

## 将一次攻击对应的刀光等特效节点与 attack_id 绑定，以便命中时同步施加局部顿帧。
func register_attack_vfx(attack_id: int, vfx_node: Node) -> void:
	if attack_id <= 0 or vfx_node == null or not is_instance_valid(vfx_node):
		return
	_attack_vfx_map[attack_id] = vfx_node

## 为目标节点触发 0.07s 受击纯白闪白回落（读取 get_hit_flash_material() 或 BodySprite.material）。
func trigger_hit_flash(target: Object, duration: float = HIT_FLASH_DURATION_SEC) -> bool:
	var mat: ShaderMaterial = _resolve_flash_material(target)
	if mat == null:
		return false
	var dur: float = maxf(duration, 0.01)
	var mat_id: int = mat.get_instance_id()
	var entry: _FlashEntry = _FlashEntry.new()
	entry.material = mat
	entry.duration = dur
	entry.remaining = dur
	_active_flashes[mat_id] = entry
	mat.set_shader_parameter(&"flash_mix", 1.0)
	return true

## 设置我方特效透明度缩放（0.30–1.00），不降低敌方弹幕或预警线可读性。
func set_player_vfx_opacity(opacity: float) -> void:
	player_vfx_opacity = clampf(opacity, 0.30, 1.0)

## 查询全屏极坐标速度线当前生效强度（0.0–1.0）。
func get_speedlines_intensity() -> float:
	if _speedlines_material == null:
		return 0.0
	return float(_speedlines_material.get_shader_parameter(&"intensity"))

## 闪现全屏中心挖空极坐标速度线（冲刺/擦弹共用）。
func flash_speedlines(
	duration: float = SPEEDLINES_DURATION_SEC,
	peak_intensity: float = 0.85,
	color: Color = Color(1.35, 1.95, 2.35, 1.0)
) -> void:
	if _speedlines_material == null or duration <= 0.0 or peak_intensity <= 0.0:
		return
	_speedlines_duration = maxf(duration, _speedlines_remaining)
	_speedlines_remaining = maxf(_speedlines_remaining, duration)
	_speedlines_peak = maxf(_speedlines_peak, clampf(peak_intensity * player_vfx_opacity, 0.0, 1.0))
	_speedlines_material.set_shader_parameter(&"line_color", color)
	_speedlines_material.set_shader_parameter(&"intensity", _speedlines_peak)

## 从对象池生成冲刺青蓝渐变残影。
func spawn_ghost_trail(
	tex: Texture2D,
	world_pos: Vector2,
	sprite_offset: Vector2,
	is_flipped_h: bool,
	sprite_scale: Vector2,
	target_z: int = 46,
	duration: float = GHOST_TRAIL_DURATION_SEC
) -> Node:
	if tex == null:
		return null
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_GHOST_TRAIL)
	if node is _GhostTrailNode:
		(node as _GhostTrailNode).activate(tex, world_pos, sprite_offset, is_flipped_h, sprite_scale, target_z, duration)
	return node

## 从对象池生成弹性伤害跳字（普通白字 / 暴击金字 1.35× / 超暴击红金 1.70×）。
func spawn_damage_number(
	world_pos: Vector2,
	amount: float,
	is_crit: bool = false,
	is_super_crit: bool = false
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_DAMAGE_NUMBER)
	if node is _DamageNumberNode:
		var spread_x: float = _spread_rng.randf_range(-18.0, 18.0)
		(node as _DamageNumberNode).activate(world_pos, amount, is_crit, is_super_crit, spread_x)
	return node

## 从对象池生成受击火花 GPUParticles2D。
func spawn_hit_spark(world_pos: Vector2, tint: Color = Color(1.25, 2.05, 2.45, 1.0), burst_ratio: float = 0.65) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_HIT_SPARK)
	if node is _HitSparkNode:
		(node as _HitSparkNode).activate(world_pos, tint, burst_ratio)
	return node

## 从对象池生成 W01 UV 滚动溶解弧形刀光，可选绑定至 attack_id 实现命中同步顿帧。
func spawn_slash_arc(
	origin: Vector2,
	angle_rad: float,
	radius_px: float,
	flip_dir: float = 1.0,
	duration: float = 0.19,
	follow_target: Node2D = null,
	local_offset: Vector2 = Vector2.ZERO,
	attack_id: int = -1
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_SLASH_ARC)
	if node is _SlashArcNode:
		(node as _SlashArcNode).activate(
			origin,
			angle_rad,
			radius_px,
			flip_dir,
			duration,
			follow_target,
			local_offset,
			attack_id,
			_on_slash_arc_released
		)
		if attack_id > 0:
			register_attack_vfx(attack_id, node)
	return node

## 从对象池生成擦弹成功扩散发光环。
func spawn_graze_ring(world_pos: Vector2) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_GRAZE_RING)
	if node is _GrazeRingNode:
		(node as _GrazeRingNode).activate(world_pos)
	return node

## 从对象池生成漫画拟声词弹性弹字（如“唰！”或“功德+1”）。
func spawn_comic_pop(
	world_pos: Vector2,
	text_value: String,
	tint: Color = Color(1.45, 2.25, 2.55, 1.0),
	font_size_px: int = 34
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(PoolManager.KEY_COMIC_TEXT)
	if node is _ComicPopNode:
		(node as _ComicPopNode).activate(world_pos, text_value, tint, font_size_px)
	return node

## 从对象池生成环形 HDR 光环脉冲（用于 W03 木鱼功德声波、W04 裂隙入口或技能爆发波纹）。
func spawn_aura_pulse(
	origin: Vector2,
	max_radius: float,
	primary_color: Color = Color(1.55, 1.88, 0.55, 1.0),
	secondary_color: Color = Color(0.38, 1.95, 1.65, 1.0),
	duration: float = 0.34
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_AURA_PULSE)
	if node is _AuraPulseNode:
		(node as _AuraPulseNode).activate(origin, max_radius, primary_color, secondary_color, duration)
	return node

## 清空活跃闪白、速度线与全部 VFX 池内活跃节点（用于场景复位或单元测试隔离）。
func reset() -> void:
	for key_var: Variant in _active_flashes.keys():
		var entry: _FlashEntry = _active_flashes[key_var] as _FlashEntry
		if entry != null and entry.material != null and is_instance_valid(entry.material):
			entry.material.set_shader_parameter(&"flash_mix", 0.0)
	_active_flashes.clear()
	_attack_vfx_map.clear()
	_last_damage_label_by_attack.clear()
	_speedlines_remaining = 0.0
	_speedlines_peak = 0.0
	if _speedlines_material != null:
		_speedlines_material.set_shader_parameter(&"intensity", 0.0)
	for key: StringName in [
		PoolManager.KEY_DAMAGE_NUMBER,
		PoolManager.KEY_GHOST_TRAIL,
		PoolManager.KEY_HIT_SPARK,
		PoolManager.KEY_SLASH_ARC,
		PoolManager.KEY_GRAZE_RING,
		PoolManager.KEY_COMIC_TEXT,
		_KEY_AURA_PULSE,
	]:
		PoolManager.release_all(key)

func _ensure_pools_registered() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_DAMAGE_NUMBER,
		func() -> Node: return _DamageNumberNode.new(),
		PoolManager.DEFAULT_MAX_DAMAGE_NUMBERS,
		24,
		true
	)
	PoolManager.register_factory_pool(
		PoolManager.KEY_GHOST_TRAIL,
		func() -> Node: return _GhostTrailNode.new(),
		PoolManager.DEFAULT_MAX_GHOST_TRAILS,
		12,
		true
	)
	PoolManager.register_factory_pool(
		PoolManager.KEY_HIT_SPARK,
		func() -> Node: return _HitSparkNode.new(_spark_process_material),
		PoolManager.DEFAULT_MAX_HIT_SPARKS,
		16,
		true
	)
	PoolManager.register_factory_pool(
		PoolManager.KEY_SLASH_ARC,
		func() -> Node: return _SlashArcNode.new(),
		PoolManager.DEFAULT_MAX_SLASH_ARCS,
		6,
		true
	)
	PoolManager.register_factory_pool(
		PoolManager.KEY_GRAZE_RING,
		func() -> Node: return _GrazeRingNode.new(),
		PoolManager.DEFAULT_MAX_GRAZE_RINGS,
		4,
		true
	)
	PoolManager.register_factory_pool(
		PoolManager.KEY_COMIC_TEXT,
		func() -> Node: return _ComicPopNode.new(),
		PoolManager.DEFAULT_MAX_COMIC_TEXTS,
		4,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_AURA_PULSE,
		func() -> Node: return _AuraPulseNode.new(),
		_MAX_AURA_PULSES,
		6,
		true
	)

func _build_shared_spark_material() -> void:
	var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	mat.particle_flag_align_y = false
	mat.particle_flag_rotate_y = false
	mat.spread = 180.0
	mat.initial_velocity_min = 160.0
	mat.initial_velocity_max = 390.0
	mat.damping_min = 520.0
	mat.damping_max = 820.0
	mat.gravity = Vector3.ZERO
	mat.scale_min = 0.55
	mat.scale_max = 1.25
	mat.color = Color.WHITE
	_spark_process_material = mat

func _build_speedlines_overlay() -> void:
	_speedlines_layer = CanvasLayer.new()
	_speedlines_layer.name = "SpeedlinesLayer"
	_speedlines_layer.layer = _SPEEDLINES_LAYER
	_speedlines_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_speedlines_layer)

	_speedlines_rect = ColorRect.new()
	_speedlines_rect.name = "SpeedlinesRect"
	_speedlines_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speedlines_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speedlines_rect.color = Color.WHITE
	_speedlines_material = ShaderMaterial.new()
	_speedlines_material.shader = _SPEEDLINES_SHADER
	_speedlines_material.set_shader_parameter(&"intensity", 0.0)
	_speedlines_rect.material = _speedlines_material
	_speedlines_layer.add_child(_speedlines_rect)

func _connect_event_bus() -> void:
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	if not EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.connect(_on_crit_triggered)
	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _disconnect_event_bus() -> void:
	if EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.disconnect(_on_enemy_hit)
	if EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.disconnect(_on_crit_triggered)
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)

func _on_enemy_hit(enemy: Node2D, ctx: AttackContext, final_damage: float, is_crit: bool) -> void:
	if enemy == null or not is_instance_valid(enemy) or ctx == null:
		return
	var is_overflow: bool = ctx.source_id == &"overflow_merged"
	trigger_hit_flash(enemy, HIT_FLASH_DURATION_SEC)
	var dmg_node: Node = spawn_damage_number(enemy.global_position, final_damage, is_crit, false)
	if dmg_node is _DamageNumberNode:
		_last_damage_label_by_attack[ctx.attack_id] = dmg_node
	if _last_damage_label_by_attack.size() > 64:
		_last_damage_label_by_attack.clear()

	if is_overflow:
		return
	if ctx.category == AttackContext.DamageCategory.PRIMARY:
		var stop_sec: float = HITSTOP_CRIT_SEC if is_crit else HITSTOP_NORMAL_SEC
		TimeManager.apply_hitstop(enemy, stop_sec)
		_apply_hitstop_to_attack_vfx(ctx.attack_id, stop_sec)

	var spark_color: Color = Color(1.95, 1.55, 0.35, 1.0) if is_crit else Color(1.15, 2.05, 2.45, 1.0)
	spawn_hit_spark(enemy.global_position, spark_color, 0.90 if is_crit else 0.55)
	if _camera != null and is_instance_valid(_camera):
		_camera.add_trauma(TRAUMA_HIT_NORMAL)

func _on_crit_triggered(target: Node2D, ctx: AttackContext, is_super_crit: bool) -> void:
	if target == null or not is_instance_valid(target) or ctx == null:
		return
	if is_super_crit and _last_damage_label_by_attack.has(ctx.attack_id):
		var label_node: Variant = _last_damage_label_by_attack[ctx.attack_id]
		if is_instance_valid(label_node) and label_node is _DamageNumberNode:
			(label_node as _DamageNumberNode).apply_style(true, true)
	var stop_sec: float = HITSTOP_SUPER_CRIT_SEC if is_super_crit else HITSTOP_CRIT_SEC
	TimeManager.apply_hitstop(target, stop_sec)
	_apply_hitstop_to_attack_vfx(ctx.attack_id, stop_sec)
	if is_super_crit:
		spawn_hit_spark(target.global_position, Color(2.35, 0.45, 0.25, 1.0), 1.0)
	if _camera != null and is_instance_valid(_camera):
		_camera.add_trauma(TRAUMA_HIT_SUPER_CRIT_BONUS if is_super_crit else TRAUMA_HIT_CRIT_BONUS)

func _on_graze_success(_hazard_id: int, _is_boss: bool, _energy_gained: float, world_pos: Vector2) -> void:
	flash_speedlines(SPEEDLINES_DURATION_SEC, 0.95, Color(1.40, 2.15, 2.55, 1.0))
	spawn_graze_ring(world_pos)
	spawn_comic_pop(world_pos + Vector2(28.0, -34.0), "唰！", Color(1.55, 2.35, 2.65, 1.0))

func _on_enemy_killed(_enemy: Node2D, _ctx: AttackContext, world_pos: Vector2) -> void:
	spawn_hit_spark(world_pos, Color(2.15, 1.68, 0.42, 1.0), 1.0)
	if _camera != null and is_instance_valid(_camera):
		_camera.add_trauma(TRAUMA_ENEMY_KILL)

func _apply_hitstop_to_attack_vfx(attack_id: int, duration: float) -> void:
	if not _attack_vfx_map.has(attack_id):
		return
	var vfx_obj: Variant = _attack_vfx_map[attack_id]
	if is_instance_valid(vfx_obj) and vfx_obj is Object:
		TimeManager.apply_hitstop(vfx_obj as Object, duration)
	else:
		_attack_vfx_map.erase(attack_id)

func _on_slash_arc_released(attack_id: int) -> void:
	_attack_vfx_map.erase(attack_id)

func _resolve_flash_material(target: Object) -> ShaderMaterial:
	if target == null or not is_instance_valid(target):
		return null
	if target.has_method(&"get_hit_flash_material"):
		var mat_var: Variant = target.call(&"get_hit_flash_material")
		if mat_var is ShaderMaterial:
			return mat_var as ShaderMaterial
	if target is Node:
		var sprite: Node = (target as Node).get_node_or_null(^"BodySprite")
		if sprite is CanvasItem and (sprite as CanvasItem).material is ShaderMaterial:
			return (sprite as CanvasItem).material as ShaderMaterial
	if target is CanvasItem and (target as CanvasItem).material is ShaderMaterial:
		return (target as CanvasItem).material as ShaderMaterial
	return null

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
const _IMPACT_SHADER: Shader = preload("res://assets/vfx/shaders/shd_screen_impact.gdshader")

## 默认受击全身爆红持续时长（秒；普通命中 0.07s，暴击/超暴击 0.10s，配合高饱和保持曲线让全身红光一眼清晰）。
const HIT_FLASH_DURATION_SEC: float = 0.07
const HIT_FLASH_DURATION_CRIT_SEC: float = 0.10
## 敌人受击全身爆红色板（鲜明高对比炽红 / 暴击猩红 / 超暴击炽焰红）。
const HIT_FLASH_COLOR_NORMAL: Color = Color(2.15, 0.12, 0.10, 1.0)
const HIT_FLASH_COLOR_CRIT: Color = Color(2.55, 0.24, 0.12, 1.0)
const HIT_FLASH_COLOR_SUPER_CRIT: Color = Color(2.85, 0.34, 0.14, 1.0)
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
## 轻度打击震屏 Trauma 基准值（微震增强刀刀到肉手感，仍受单帧上限 0.12 严密保护绝不晃晕）。
const TRAUMA_HIT_NORMAL: float = 0.012
const TRAUMA_HIT_CRIT_BONUS: float = 0.042
const TRAUMA_HIT_SUPER_CRIT_BONUS: float = 0.075
const TRAUMA_ENEMY_KILL: float = 0.025
const TRAUMA_MAJOR_KILL: float = 0.16
## 单帧 Trauma 预算与上限（防止多目标 AOE / 怪潮爆炸瞬间把震屏打满至 1.0）。
const _TRAUMA_FRAME_CAP_NORMAL: float = 0.12
const _TRAUMA_FRAME_CAP_MAJOR: float = 0.32
const _TRAUMA_MAX_COMBAT_CEILING: float = 0.42
const _TRAUMA_MAX_CINEMATIC_CEILING: float = 0.68
## 同帧事件驱动 VFX 生成节流上限（仅作用于 EventBus 回调，不阻塞测试直接调用 spawn_* API）。
const _MAX_EVENT_DMG_NUMBERS_PER_FRAME: int = 8
const _MAX_EVENT_CRIT_DMG_NUMBERS_PER_FRAME: int = 12
const _MAX_EVENT_SPARKS_PER_FRAME: int = 5
const _MAX_EVENT_PRIORITY_SPARKS_PER_FRAME: int = 7
const _MAX_EVENT_FLARES_PER_FRAME: int = 4
const _MAX_EVENT_SUPER_FLARES_PER_FRAME: int = 5
const _MAX_EVENT_SHATTERS_PER_FRAME: int = 4
const _MAX_EVENT_FLASHES_PER_FRAME: int = 20
## 怪潮高压降载阈值（存活敌人 >= 55 时自动收紧每帧与同屏并发特效密度，保证流畅 60FPS 与视野清晰）。
const _SWARM_HEAVY_ENEMY_THRESHOLD: int = 55
const _MAX_CONCURRENT_NORMAL_DMG_LABELS: int = 38
const _MAX_CONCURRENT_SWARM_NORMAL_DMG_LABELS: int = 22
const _MAX_CONCURRENT_CRIT_DMG_LABELS: int = 56
const _MAX_DIRECT_SPARKS_PER_FRAME: int = 8
const _MAX_DIRECT_SPARKS_SWARM_PER_FRAME: int = 4
const _MAX_CONCURRENT_SPARKS_SOFT: int = 18
const _SUPER_CRIT_SCREEN_FX_COOLDOWN_SEC: float = 0.28

const _Z_AURA_PULSE: int = 22
const _Z_KILL_SHATTER: int = 76
const _Z_SLASH_ARC: int = 88
const _Z_HIT_SPARK: int = 92
const _Z_GRAZE_RING: int = 94
const _Z_CROSS_FLARE: int = 94
const _Z_ULT_STORM: int = 92
const _Z_LEVEL_UP_PILLAR: int = 90
const _Z_DAMAGE_NUMBER: int = 140
const _Z_COMIC_POP: int = 148
const _SPEEDLINES_LAYER: int = 40
const _IMPACT_LAYER: int = 42
const _KEY_AURA_PULSE: StringName = &"aura_pulse"
const _KEY_CROSS_FLARE: StringName = &"impact_cross_flare"
const _KEY_KILL_SHATTER: StringName = &"kill_shatter"
const _KEY_LEVEL_UP_PILLAR: StringName = &"level_up_pillar"
const _KEY_ULT_STORM: StringName = &"ult_slash_storm"
const _KEY_ULT_LIGHTNING: StringName = &"ult_lightning_storm"
const _KEY_ULT_GUITAR_SWEEP: StringName = &"ult_guitar_sweep"
const _KEY_ULT_LOTUS: StringName = &"ult_lotus_domain"
const _KEY_ULT_TIGER: StringName = &"ult_tiger_flurry"
const _MAX_AURA_PULSES: int = 20
const _MAX_CROSS_FLARES: int = 28
const _MAX_KILL_SHATTERS: int = 36
const _MAX_LEVEL_UP_PILLARS: int = 4
const _MAX_ULT_STORMS: int = 4
const _MAX_ULT_LIGHTNINGS: int = 4
const _MAX_ULT_GUITAR_SWEEPS: int = 4
const _MAX_ULT_LOTUSES: int = 4
const _MAX_ULT_TIGERS: int = 4

## 冲刺霓虹光谱残影池节点（青蓝 → 电光紫 → 赛博品红渐变消散）。
class _GhostTrailNode extends Sprite2D:
	var age: float = 0.0
	var duration: float = GHOST_TRAIL_DURATION_SEC
	var start_color: Color = Color(0.36, 1.75, 2.35, 0.80)
	var mid_color: Color = Color(1.32, 0.42, 2.25, 0.48)
	var end_color: Color = Color(1.95, 0.24, 0.92, 0.0)
	var base_scale: Vector2 = Vector2.ONE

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
		base_scale = sprite_scale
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
		var c: Color = start_color.lerp(mid_color, clampf(t * 2.0, 0.0, 1.0)) if t < 0.5 else mid_color.lerp(end_color, clampf((t - 0.5) * 2.0, 0.0, 1.0))
		c.a *= VFXManager.player_vfx_opacity
		modulate = c
		scale = base_scale * lerpf(1.0, 1.12, t)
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
	var _applied_style_tier: int = -1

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
		var style_tier: int = 2 if is_super_crit else (1 if is_crit else 0)
		var style_changed: bool = style_tier != _applied_style_tier
		_applied_style_tier = style_tier
		if is_super_crit:
			duration = 0.80
			peak_scale = 1.78
			jitter_px = 4.6
			drift_velocity.y = -132.0
			label.text = "%d!!" % display_value
			if style_changed:
				label.add_theme_font_size_override(&"font_size", 31)
				label.add_theme_color_override(&"font_color", Color(2.25, 0.30, 0.18, 1.0))
				label.add_theme_color_override(&"font_outline_color", Color(1.95, 1.52, 0.24, 1.0))
				label.add_theme_constant_override(&"outline_size", 6)
		elif is_crit:
			duration = 0.68
			peak_scale = 1.42
			jitter_px = 1.8
			drift_velocity.y = -118.0
			label.text = "%d!" % display_value
			if style_changed:
				label.add_theme_font_size_override(&"font_size", 26)
				label.add_theme_color_override(&"font_color", Color(1.88, 1.46, 0.24, 1.0))
				label.add_theme_color_override(&"font_outline_color", Color(0.10, 0.06, 0.05, 1.0))
				label.add_theme_constant_override(&"outline_size", 5)
		else:
			duration = 0.54
			peak_scale = 1.05
			jitter_px = 0.0
			label.text = "%d" % display_value
			if style_changed:
				label.add_theme_font_size_override(&"font_size", 20)
				label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.94, 1.0))
				label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.05, 0.08, 1.0))
				label.add_theme_constant_override(&"outline_size", 4)
		scale = Vector2.ONE * (peak_scale * 0.48)
		modulate = Color.WHITE

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		var t: float = clampf(age / duration, 0.0, 1.0)
		base_pos += drift_velocity * dt
		drift_velocity.y += 225.0 * dt
		drift_velocity.x = move_toward(drift_velocity.x, 0.0, 80.0 * dt)

		var s: float = peak_scale
		if t < 0.16:
			var p: float = t / 0.16
			s = lerpf(peak_scale * 0.42, peak_scale * 1.28, 1.0 - pow(1.0 - p, 3.2))
		elif t < 0.36:
			var p: float = (t - 0.16) / 0.20
			s = lerpf(peak_scale * 1.28, peak_scale, p)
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

## 受击火花轻量 2D 矢量爆发池节点（零 Vulkan Compute 粒子管线阻塞，纯 2D 合批高燃射线火花）。
class _HitSparkNode extends Node2D:
	var age: float = 0.0
	var max_age: float = 0.22
	var tint_color: Color = Color(1.25, 2.05, 2.45, 1.0)
	var ray_count: int = 6
	var base_angle: float = 0.0
	var reach_px: float = 42.0

	func _init() -> void:
		z_index = _Z_HIT_SPARK

	func activate(world_pos: Vector2, tint: Color, burst_ratio: float, seed_angle: float) -> void:
		global_position = world_pos
		tint_color = tint
		var clamped_ratio: float = clampf(burst_ratio, 0.25, 1.5)
		ray_count = clampi(int(roundf(5.0 + clamped_ratio * 3.0)), 5, 9)
		reach_px = lerpf(28.0, 56.0, clampf(clamped_ratio, 0.0, 1.2) / 1.2)
		base_angle = seed_angle
		age = 0.0
		max_age = 0.21
		queue_redraw()

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += dt
		if age >= max_age:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(age / max_age, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.8)
		var fade: float = (1.0 - t * t) * VFXManager.player_vfx_opacity
		if fade <= 0.02:
			return
		var line_col: Color = Color(tint_color.r, tint_color.g, tint_color.b, tint_color.a * fade)
		var core_col: Color = Color(2.15, 2.10, 2.05, 0.96 * fade)
		# 1. 瞬扩打击冲击波环（前 55% 生命内迅猛张开，一眼强化“打实了”的拳拳到肉反馈）
		if t < 0.55:
			var rt: float = t / 0.55
			var ring_r: float = lerpf(6.0, reach_px * 0.72, 1.0 - pow(1.0 - rt, 2.6))
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 18, Color(tint_color.r, tint_color.g, tint_color.b, 0.82 * (1.0 - rt) * VFXManager.player_vfx_opacity), lerpf(4.2, 1.0, rt), true)
		# 2. 锐利迸射打击射线火花
		var inner_r: float = reach_px * eased * 0.38
		var outer_r: float = reach_px * (0.34 + 0.86 * eased)
		var width: float = lerpf(4.2, 1.0, t)
		var step_ang: float = TAU / float(ray_count)
		for i: int in range(ray_count):
			var ang: float = base_angle + float(i) * step_ang + (0.22 if (i & 1) == 1 else -0.14)
			var dir: Vector2 = Vector2.from_angle(ang)
			var len_mul: float = 1.12 if (i & 1) == 0 else 0.74
			draw_line(dir * (inner_r * len_mul), dir * (outer_r * len_mul), line_col, width, false)
		# 3. 命中中心白热十字星闪核心
		if t < 0.48:
			var ct: float = t / 0.48
			var core_r: float = lerpf(11.5, 2.0, ct)
			var cross_r: float = core_r * 1.9
			var cdir: Vector2 = Vector2.from_angle(base_angle)
			var cperp: Vector2 = Vector2(-cdir.y, cdir.x)
			draw_line(-cdir * cross_r, cdir * cross_r, core_col, lerpf(3.6, 1.0, ct), false)
			draw_line(-cperp * cross_r, cperp * cross_r, core_col, lerpf(3.6, 1.0, ct), false)
			draw_circle(Vector2.ZERO, core_r * 0.78, core_col)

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
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, lerpf(7.0, 1.2, eased), true)
		var inner_col: Color = Color(1.85, 2.25, 2.45, alpha * 0.65)
		draw_arc(Vector2.ZERO, r * 0.78, t * 4.5, t * 4.5 + PI * 1.45, 24, inner_col, lerpf(3.2, 0.8, eased), true)
		draw_arc(Vector2.ZERO, r * 0.56, -t * 5.8, -t * 5.8 + PI * 1.30, 20, Color(1.85, 1.52, 0.34, alpha * 0.78), lerpf(2.6, 0.6, eased), true)
		# 8 道时间裂切放射星芒刻度针
		for k: int in range(8):
			var ang: float = float(k) * (TAU / 8.0) + t * 1.25
			var dir: Vector2 = Vector2.from_angle(ang)
			var tick_len: float = (22.0 if k % 2 == 0 else 12.0) * (1.0 - t * 0.45)
			draw_line(dir * (r * 0.76), dir * (r + tick_len), Color(1.65, 2.15, 2.45, alpha * 0.86), 2.4 if k % 2 == 0 else 1.5, true)

## 动态弹性缩放漫画拟声词池节点（如擦弹“唰！”与星野“临战铁壁”）。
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
		label.position = Vector2(-280.0, -34.0)
		label.size = Vector2(560.0, 68.0)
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
		age = 0.0
		var text_len: int = text_value.length()
		if text_len >= 9:
			duration = 1.65
			velocity = Vector2(6.0, -48.0)
			rotation = -0.04
		elif text_len >= 5:
			duration = 1.15
			velocity = Vector2(12.0, -60.0)
			rotation = -0.06
		else:
			duration = 0.62 if font_size_px <= 24 else 0.56
			velocity = Vector2(10.0, -72.0) if font_size_px <= 24 else Vector2(24.0, -82.0)
			rotation = -0.06 if font_size_px <= 24 else -0.14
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
		var pop_in_sec: float = minf(duration * 0.20, 0.14)
		var settle_sec: float = minf(duration * 0.22, 0.14)
		var s: float = 1.04
		if age < pop_in_sec:
			var p: float = age / maxf(pop_in_sec, 0.001)
			s = lerpf(0.35, 1.38, 1.0 - pow(1.0 - p, 3.0))
		elif age < pop_in_sec + settle_sec:
			var p: float = (age - pop_in_sec) / maxf(settle_sec, 0.001)
			s = lerpf(1.38, 1.04, p)
		scale = Vector2.ONE * s
		modulate.a = (1.0 - clampf((t - 0.72) / 0.28, 0.0, 1.0)) * VFXManager.player_vfx_opacity
		if t >= 1.0:
			PoolManager.release_node(self)

## W02_EVO 暴击电爆 / S24 次元裂隙入口扩散光环（z_index = 22，严格位于敌弹与角色下方）。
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
		draw_circle(Vector2.ZERO, r, Color(secondary_color.r * 0.42, secondary_color.g * 0.42, secondary_color.b * 0.42, alpha * 0.18))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.94), lerpf(9.0, 1.8, eased), true)
		draw_arc(Vector2.ZERO, r * 0.86, t * 2.2, t * 2.2 + TAU * 0.82, 28, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.78), lerpf(4.4, 0.9, eased), true)
		# 双层反向旋转六芒星法阵（两个独立闭合三角形 + 12 道外放射线）
		var rot_a: float = t * 1.45
		var rot_b: float = -t * 1.45 + PI / 3.0
		var tri_a: PackedVector2Array = PackedVector2Array()
		var tri_b: PackedVector2Array = PackedVector2Array()
		for k: int in range(4):
			var ang_a: float = rot_a + float(k) * (TAU / 3.0)
			var ang_b: float = rot_b + float(k) * (TAU / 3.0)
			tri_a.append(Vector2.from_angle(ang_a) * (r * 0.72))
			tri_b.append(Vector2.from_angle(ang_b) * (r * 0.72))
		draw_polyline(tri_a, Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.56), 2.4, true)
		draw_polyline(tri_b, Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha * 0.52), 2.0, true)
		for s: int in range(12):
			var sa: float = float(s) * (TAU / 12.0) + rot_a * 0.5
			var dir: Vector2 = Vector2.from_angle(sa)
			var inner_f: float = 0.74 if s % 2 == 0 else 0.84
			draw_line(dir * (r * inner_f), dir * (r * 1.04), Color(primary_color.r, primary_color.g, primary_color.b, alpha * 0.68), 2.2 if s % 2 == 0 else 1.4, true)

## 暴击 / 超暴击 / 处决高燃十字星芒耀斑与空间裂斩痕池节点。
class _ImpactCrossFlareNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.24
	var flare_color: Color = Color(1.95, 1.55, 0.32, 1.0)
	var flare_scale: float = 1.0
	var tilt_rad: float = 0.35
	var with_slash_scar: bool = false

	func _init() -> void:
		z_index = _Z_CROSS_FLARE

	func activate(world_pos: Vector2, p_color: Color, p_scale: float, p_slash_scar: bool, p_tilt: float) -> void:
		global_position = world_pos
		flare_color = p_color
		flare_scale = maxf(p_scale, 0.4)
		with_slash_scar = p_slash_scar
		tilt_rad = p_tilt
		age = 0.0
		duration = 0.30 if p_slash_scar else 0.22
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
		var pop: float = sin(minf(t * 2.2, 1.0) * PI * 0.5)
		var fade: float = (1.0 - t * t) * VFXManager.player_vfx_opacity
		if fade <= 0.01:
			return
		var main_len: float = (84.0 if with_slash_scar else 56.0) * flare_scale * (0.45 + 0.72 * pop)
		var sub_len: float = main_len * 0.55
		var thick: float = (10.0 if with_slash_scar else 7.0) * flare_scale * (1.0 - t * 0.65)
		var d1: Vector2 = Vector2.from_angle(tilt_rad)
		var d2: Vector2 = Vector2(-d1.y, d1.x)

		# 主星芒 4 个凸三角形芒刺（绝对不自交，Vulkan 100% 安全）
		var tip_col: Color = Color(flare_color.r, flare_color.g, flare_color.b, 0.92 * fade)
		var core_col: Color = Color(1.95, 2.05, 2.15, 0.98 * fade)
		for axis_pair: Array in [[d1, d2, main_len], [d2, d1, sub_len]]:
			var ax: Vector2 = axis_pair[0] as Vector2
			var perp: Vector2 = axis_pair[1] as Vector2
			var half_l: float = float(axis_pair[2])
			draw_colored_polygon(PackedVector2Array([ax * half_l, perp * thick, -perp * thick]), tip_col)
			draw_colored_polygon(PackedVector2Array([-ax * half_l, -perp * thick, perp * thick]), tip_col)
			draw_line(-ax * (half_l * 0.82), ax * (half_l * 0.82), core_col, maxf(thick * 0.42, 1.6), true)

		# 菱形冲击波框
		var dia_r: float = lerpf(12.0, 52.0 * flare_scale, 1.0 - pow(1.0 - t, 3.0))
		var dia_pts: PackedVector2Array = PackedVector2Array([
			d1 * dia_r, d2 * dia_r, -d1 * dia_r, -d2 * dia_r, d1 * dia_r,
		])
		draw_polyline(dia_pts, Color(flare_color.r, flare_color.g, flare_color.b, 0.80 * fade), 2.6 * (1.0 - t * 0.5), true)

		# 超暴击 / 处决专属斜贯空间裂斩痕
		if with_slash_scar:
			var scar_dir: Vector2 = Vector2.from_angle(tilt_rad - 0.52)
			var scar_len: float = 175.0 * flare_scale * (0.55 + 0.55 * pop)
			draw_line(-scar_dir * scar_len, scar_dir * scar_len, Color(0.05, 0.02, 0.10, 0.88 * fade), 9.0 * (1.0 - t * 0.6), true)
			draw_line(-scar_dir * scar_len, scar_dir * scar_len, Color(1.95, 0.38, 0.72, 0.92 * fade), 5.6 * (1.0 - t * 0.55), true)
			draw_line(-scar_dir * (scar_len * 0.92), scar_dir * (scar_len * 0.92), core_col, 2.4 * (1.0 - t * 0.5), true)
		draw_circle(Vector2.ZERO, 13.0 * flare_scale * (1.0 - t * 0.55), core_col)

## 敌人击杀几何霓虹碎片爆散 + 灵魂扩散冲击环（精英/Boss 附带升华金光柱）。
class _KillShatterNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.44
	var base_color: Color = Color(0.36, 1.85, 2.25, 1.0)
	var is_major: bool = false
	var shards: Array[Dictionary] = []

	func _init() -> void:
		z_index = _Z_KILL_SHATTER

	func activate(world_pos: Vector2, p_color: Color, p_major: bool, seed_val: int) -> void:
		global_position = world_pos
		base_color = p_color
		is_major = p_major
		age = 0.0
		duration = 0.62 if p_major else 0.40
		shards.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val
		var count: int = 10 if p_major else 6
		for i: int in range(count):
			var ang: float = (TAU * float(i) / float(count)) + rng.randf_range(-0.24, 0.24)
			var spd: float = rng.randf_range(160.0, 390.0) * (1.35 if p_major else 1.0)
			shards.append({
				"vel": Vector2.from_angle(ang) * spd,
				"rot": rng.randf_range(0.0, TAU),
				"spin": rng.randf_range(-11.0, 11.0),
				"size": rng.randf_range(7.0, 14.0) * (1.35 if p_major else 1.0),
				"alt": (i % 2 == 1),
			})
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
		var fade: float = (1.0 - t * t) * VFXManager.player_vfx_opacity
		if fade <= 0.01:
			return

		# 1. 地面灵魂爆裂扩散环 + 斩杀瞬闪红核（清脆炸裂爽感）
		var ring_r: float = lerpf(16.0, 108.0 if is_major else 66.0, eased)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, Color(base_color.r, base_color.g, base_color.b, 0.90 * fade), lerpf(5.8, 1.2, eased), true)
		if t < 0.30:
			var pt: float = t / 0.30
			draw_circle(Vector2.ZERO, lerpf(26.0 if is_major else 17.0, 4.0, pt), Color(2.35, 0.36, 0.24, 0.62 * (1.0 - pt) * VFXManager.player_vfx_opacity))
			draw_arc(Vector2.ZERO, ring_r * 0.62, 0.0, TAU, 18, Color(2.35, 2.25, 2.15, 0.85 * (1.0 - pt) * VFXManager.player_vfx_opacity), lerpf(3.6, 0.8, pt), true)

		# 2. 精英 / Boss 专属冲天金色升华光柱
		if is_major:
			var pw: float = lerpf(34.0, 4.0, t)
			var ph: float = lerpf(160.0, 520.0, eased)
			draw_rect(Rect2(-pw * 1.4, -ph, pw * 2.8, ph), Color(1.65, 1.25, 0.26, 0.30 * fade), true)
			draw_rect(Rect2(-pw * 0.55, -ph, pw * 1.1, ph), Color(1.95, 1.92, 1.65, 0.78 * fade), true)

		# 3. 旋转飞散的赛博几何霓虹碎片（全部为 3 顶点凸三角形 + 粗黑漫画描边）
		var alt_col: Color = Color(1.85, 1.52, 0.30, 1.0) if not is_major else Color(1.95, 0.36, 0.85, 1.0)
		for sh: Dictionary in shards:
			var vel: Vector2 = sh["vel"] as Vector2
			var pos: Vector2 = vel * (eased * duration * 0.58)
			var rot: float = float(sh["rot"]) + float(sh["spin"]) * age
			var sz: float = float(sh["size"]) * (1.0 - t * 0.72)
			if sz <= 1.2:
				continue
			var p0: Vector2 = pos + Vector2.from_angle(rot) * (sz * 1.35)
			var p1: Vector2 = pos + Vector2.from_angle(rot + 2.25) * sz
			var p2: Vector2 = pos + Vector2.from_angle(rot - 2.25) * sz
			var c_src: Color = alt_col if bool(sh["alt"]) else base_color
			var tri: PackedVector2Array = PackedVector2Array([p0, p1, p2])
			draw_colored_polygon(tri, Color(c_src.r, c_src.g, c_src.b, 0.94 * fade))
			draw_polyline(PackedVector2Array([p0, p1, p2, p0]), Color(0.05, 0.04, 0.10, 0.88 * fade), 1.8, true)

## 觉醒奥义终结《次元万剑斩裂阵》全屏空间裂斩风暴节点。
class _DimensionSlashStormNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.56
	var storm_radius: float = 680.0
	var slashes: Array[Dictionary] = []

	func _init() -> void:
		z_index = _Z_ULT_STORM

	func activate(origin: Vector2, radius_px: float, seed_val: int) -> void:
		global_position = origin
		storm_radius = maxf(radius_px, 260.0)
		age = 0.0
		slashes.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val
		for i: int in range(14):
			var ang: float = (TAU * float(i) / 14.0) + rng.randf_range(-0.18, 0.18)
			var off_r: float = rng.randf_range(0.0, storm_radius * 0.42)
			var off_a: float = rng.randf_range(0.0, TAU)
			slashes.append({
				"center": Vector2.from_angle(off_a) * off_r,
				"dir": Vector2.from_angle(ang),
				"half_len": rng.randf_range(storm_radius * 0.48, storm_radius * 0.92),
				"delay": float(i) * 0.015,
				"palette": i % 3,
			})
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
		var op: float = VFXManager.player_vfx_opacity
		var env_fade: float = (1.0 - pow(t, 1.8)) * op
		if env_fade <= 0.01:
			return

		# 1. 中心八芒星觉醒爆发光轮 + 青白剑雨残影（适度半透明 0.35–0.62，保持敌弹清晰可读）
		var star_r: float = lerpf(80.0, storm_radius * 0.52, 1.0 - pow(1.0 - t, 3.0))
		draw_circle(Vector2.ZERO, star_r * 0.85, Color(0.24, 1.55, 2.05, 0.14 * env_fade))
		draw_arc(Vector2.ZERO, star_r, 0.0, TAU, 64, Color(0.36, 1.85, 2.25, 0.62 * env_fade), lerpf(9.0, 1.8, t), true)
		draw_arc(Vector2.ZERO, star_r * 0.72, t * 3.0, t * 3.0 + PI * 1.6, 48, Color(1.95, 1.55, 0.30, 0.60 * env_fade), lerpf(5.5, 1.2, t), true)
		# 青白残影剑雨斜落轨迹
		for r_i: int in range(8):
			var rx: float = lerpf(-storm_radius * 0.68, storm_radius * 0.68, float(r_i) / 7.0)
			var ry: float = lerpf(-340.0, 220.0, clampf(t * 1.35 + float(r_i % 3) * 0.12, 0.0, 1.0))
			var sword_tail: Vector2 = Vector2(rx - 44.0, ry - 92.0)
			var sword_tip: Vector2 = Vector2(rx, ry)
			draw_line(sword_tail, sword_tip, Color(0.45, 2.05, 2.45, 0.52 * env_fade), 4.0, true)
			draw_line(sword_tail.lerp(sword_tip, 0.4), sword_tip, Color(1.95, 2.20, 2.35, 0.64 * env_fade), 1.8, true)

		# 2. 14 道贯穿全屏的日漫空间斩裂光痕（错峰爆斩）
		for sl: Dictionary in slashes:
			var delay: float = float(sl["delay"])
			if age < delay:
				continue
			var lt: float = clampf((age - delay) / maxf(duration - delay, 0.15), 0.0, 1.0)
			var pop: float = 1.0 - pow(1.0 - minf(lt * 4.5, 1.0), 3.0)
			var lf: float = (1.0 - lt * lt) * op
			var c_pt: Vector2 = sl["center"] as Vector2
			var d: Vector2 = sl["dir"] as Vector2
			var hl: float = float(sl["half_len"]) * pop
			var a: Vector2 = c_pt - d * hl
			var b: Vector2 = c_pt + d * hl
			var pal: int = int(sl["palette"])
			var edge_c: Color = Color(0.32, 1.82, 2.28, 0.62 * lf) if pal == 0 else (Color(1.92, 0.32, 0.96, 0.58 * lf) if pal == 1 else Color(1.95, 1.58, 0.28, 0.62 * lf))
			draw_line(a, b, Color(0.04, 0.02, 0.09, 0.56 * lf), 12.0 * (1.0 - lt * 0.55), true)
			draw_line(a, b, edge_c, 6.8 * (1.0 - lt * 0.52), true)
			draw_line(c_pt - d * (hl * 0.92), c_pt + d * (hl * 0.92), Color(1.98, 2.15, 2.28, 0.65 * lf), 2.4 * (1.0 - lt * 0.45), true)

## 卷王阿强专属奥义《超频闪电连环轰击》青蓝高压电弧落雷池节点。
class _LightningStormNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.56
	var storm_radius: float = 680.0
	var bolts: Array[PackedVector2Array] = []
	var bolt_delays: Array[float] = []

	func _init() -> void:
		z_index = _Z_ULT_STORM

	func activate(origin: Vector2, target_positions: Array[Vector2], radius_px: float, seed_val: int) -> void:
		global_position = origin
		storm_radius = maxf(radius_px, 260.0)
		age = 0.0
		bolts.clear()
		bolt_delays.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val
		var strike_pts: Array[Vector2] = []
		for tp: Vector2 in target_positions:
			if strike_pts.size() >= 10:
				break
			strike_pts.append(tp - origin)
		while strike_pts.size() < 8:
			var ang: float = (TAU * float(strike_pts.size()) / 8.0) + rng.randf_range(-0.22, 0.22)
			var dist: float = rng.randf_range(storm_radius * 0.26, storm_radius * 0.82)
			strike_pts.append(Vector2.from_angle(ang) * dist)
		for idx: int in range(strike_pts.size()):
			var end_pt: Vector2 = strike_pts[idx]
			var start_pt: Vector2 = end_pt + Vector2(rng.randf_range(-85.0, 85.0), -rng.randf_range(380.0, 520.0))
			var poly: PackedVector2Array = PackedVector2Array()
			var segs: int = 7
			for s: int in range(segs + 1):
				var frac: float = float(s) / float(segs)
				var pt: Vector2 = start_pt.lerp(end_pt, frac)
				if s > 0 and s < segs:
					pt += Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(-14.0, 14.0))
				poly.append(pt)
			bolts.append(poly)
			bolt_delays.append(float(idx) * 0.022)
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
		var op: float = VFXManager.player_vfx_opacity
		var env_fade: float = (1.0 - pow(t, 1.9)) * op
		if env_fade <= 0.01:
			return
		var ring_r: float = lerpf(64.0, storm_radius * 0.62, 1.0 - pow(1.0 - t, 3.0))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 56, Color(0.24, 1.95, 2.45, 0.60 * env_fade), lerpf(8.5, 1.8, t), true)
		draw_arc(Vector2.ZERO, ring_r * 0.78, -t * 5.2, -t * 5.2 + PI * 1.45, 44, Color(0.76, 0.42, 2.45, 0.58 * env_fade), lerpf(4.5, 1.0, t), true)
		var prev_hit: Vector2 = Vector2.ZERO
		var has_prev_hit: bool = false
		for i: int in range(bolts.size()):
			var dly: float = bolt_delays[i]
			if age < dly:
				continue
			var lt: float = clampf((age - dly) / maxf(duration - dly, 0.14), 0.0, 1.0)
			var lf: float = (1.0 - lt * lt) * op
			var poly: PackedVector2Array = bolts[i]
			draw_polyline(poly, Color(0.56, 0.24, 2.25, 0.44 * lf), 11.0 * (1.0 - lt * 0.55), true)
			draw_polyline(poly, Color(0.45, 2.05, 2.55, 0.64 * lf), 5.6 * (1.0 - lt * 0.45), true)
			draw_polyline(poly, Color(1.95, 2.25, 2.45, 0.65 * lf), 2.2 * (1.0 - lt * 0.40), true)
			if poly.size() > 0:
				var hit_pt: Vector2 = poly[poly.size() - 1]
				draw_arc(hit_pt, lerpf(16.0, 74.0, lt), 0.0, TAU, 24, Color(0.36, 2.05, 2.55, 0.58 * lf), 3.0 * (1.0 - lt * 0.5), true)
				# 蓝紫连锁电网连线（落点间相互跃弧）
				if has_prev_hit:
					var mid_pt: Vector2 = prev_hit.lerp(hit_pt, 0.5) + Vector2(sin(age * 42.0 + float(i)) * 18.0, cos(age * 38.0 - float(i)) * 18.0)
					draw_polyline(PackedVector2Array([prev_hit, mid_pt, hit_pt]), Color(0.72, 0.42, 2.45, 0.54 * lf), 3.6, true)
					draw_polyline(PackedVector2Array([prev_hit, mid_pt, hit_pt]), Color(1.45, 2.10, 2.55, 0.62 * lf), 1.5, true)
				prev_hit = hit_pt
				has_prev_hit = true

## 波奇专属奥义《孤独摇滚·黑金巨型吉他 180° 横扫》三段式演出节点：
## 1. 举起蓄力（0.00–0.20s）：高举巨型黑金 Les Paul Custom 吉他并展示 180° 半圆扫荡预警；
## 2. 极速 180° 横扫（0.20–0.44s）：巨型吉他拖拽樱粉金电音六弦刀光扇面与残影高速划过满 180°；
## 3. 急停定格（0.44–0.96s）：在终点角度猛然刹停并带过冲微震与强力音爆环，霸气定格后平滑淡出。
class _BocchiGuitarSweepNode extends Node2D:
	const GUITAR_TEX_PATH: String = "res://assets/art/vfx_ult_bocchi_guitar.png"
	const RAISE_DUR: float = 0.20
	const SWEEP_DUR: float = 0.24
	const HOLD_DUR: float = 0.52
	const TOTAL_DUR: float = RAISE_DUR + SWEEP_DUR + HOLD_DUR

	var age: float = 0.0
	var center_angle: float = 0.0
	var sweep_sign: float = 1.0
	var start_angle: float = -PI * 0.5
	var end_angle: float = PI * 0.5
	var sweep_radius: float = 540.0
	var follow_target: Node2D = null
	var guitar_tex: Texture2D = null
	var sparks: Array[Dictionary] = []
	var _played_sweep_sfx: bool = false
	var _played_stop_sfx: bool = false

	func _init() -> void:
		z_index = _Z_ULT_STORM + 3

	func _ensure_guitar_texture() -> Texture2D:
		if guitar_tex != null:
			return guitar_tex
		guitar_tex = PlaceholderArt.get_prewarmed_vfx_texture(GUITAR_TEX_PATH)
		if guitar_tex == null and ResourceLoader.exists(GUITAR_TEX_PATH):
			var loaded: Resource = ResourceLoader.load(GUITAR_TEX_PATH)
			if loaded is Texture2D:
				guitar_tex = loaded as Texture2D
		if guitar_tex == null:
			var abs_p: String = ProjectSettings.globalize_path(GUITAR_TEX_PATH)
			if FileAccess.file_exists(abs_p):
				var img: Image = Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					guitar_tex = ImageTexture.create_from_image(img)
		return guitar_tex

	func activate(
		origin: Vector2,
		p_center_angle: float,
		p_radius_px: float,
		p_follow: Node2D,
		seed_val: int
	) -> void:
		global_position = origin
		center_angle = p_center_angle
		# 无论瞄准左半场还是右半场，尽量从上方举起向下划过整整 180°，动作最具重量感与可读性
		sweep_sign = -1.0 if cos(center_angle) < -0.05 else 1.0
		start_angle = center_angle - sweep_sign * (PI * 0.5)
		end_angle = center_angle + sweep_sign * (PI * 0.5)
		sweep_radius = clampf(p_radius_px, 380.0, 660.0)
		follow_target = p_follow
		age = 0.0
		_played_sweep_sfx = false
		_played_stop_sfx = false
		_ensure_guitar_texture()
		sparks.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val
		for i: int in range(18):
			var frac: float = (float(i) + rng.randf_range(0.1, 0.9)) / 18.0
			sparks.append({
				"frac": clampf(frac, 0.04, 0.98),
				"radius_ratio": rng.randf_range(0.42, 1.06),
				"radial_spd": rng.randf_range(65.0, 210.0),
				"tan_spd": rng.randf_range(40.0, 140.0),
				"size": rng.randf_range(7.0, 15.0),
				"spin": rng.randf_range(-9.0, 9.0),
				"kind": i % 3,
			})
		queue_redraw()

	func on_pool_released() -> void:
		follow_target = null

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
			return
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += clampf(dt, 0.0, 0.05)
		if follow_target != null and is_instance_valid(follow_target):
			global_position = follow_target.global_position
		if not _played_sweep_sfx and age >= RAISE_DUR:
			_played_sweep_sfx = true
			AudioManager.play_sfx(&"sfx_wpn_katana", 0.03, 2.0, 0.02)
		if not _played_stop_sfx and age >= RAISE_DUR + SWEEP_DUR:
			_played_stop_sfx = true
			AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 1.5, 0.02)
			VFXManager.trigger_screen_shockwave(global_position, 0.034, 0.30, Color(1.65, 0.48, 1.05, 1.0))
			VFXManager.add_camera_trauma(0.28)
		if age >= TOTAL_DUR:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _compute_sweep_eased(sweep_t: float) -> float:
		var t: float = clampf(sweep_t, 0.0, 1.0)
		var smooth: float = t * t * (3.0 - 2.0 * t)
		var fast_out: float = 1.0 - pow(1.0 - t, 3.0)
		return lerpf(smooth, fast_out, 0.55)

	func _draw_slash_ribbon(a0: float, a1: float, r_inner: float, r_outer: float, col_start: Color, col_end: Color, steps: int) -> void:
		var segs: int = maxi(steps, 4)
		for i: int in range(segs):
			var f0: float = float(i) / float(segs)
			var f1: float = float(i + 1) / float(segs)
			var ang0: float = lerpf(a0, a1, f0)
			var ang1: float = lerpf(a0, a1, f1)
			var d0: Vector2 = Vector2.from_angle(ang0)
			var d1: Vector2 = Vector2.from_angle(ang1)
			var c: Color = col_start.lerp(col_end, (f0 + f1) * 0.5)
			if c.a <= 0.005:
				continue
			var quad: PackedVector2Array = PackedVector2Array([
				d0 * r_inner,
				d0 * r_outer,
				d1 * r_outer,
				d1 * r_inner,
			])
			draw_colored_polygon(quad, c)

	func _draw_guitar_instance(
		pos_offset: Vector2,
		ang: float,
		guitar_len: float,
		scale_x: float,
		scale_y: float,
		tint: Color
	) -> void:
		var tex: Texture2D = _ensure_guitar_texture()
		if tex == null or tint.a <= 0.01:
			return
		var guitar_w: float = guitar_len * 0.50
		# 旋转 ang - PI/2 使贴图竖直向下的琴身（+Y）精准指向当前横扫方向 ang；
		# 握持轴心紧贴波奇手边（+2% 处），既让波奇可爱 Q 版正脸完全露在圆心，又让硕大黑金琴身横扫最外圈！
		draw_set_transform(pos_offset, ang - PI * 0.5, Vector2(scale_x * sweep_sign, scale_y))
		var dst_rect: Rect2 = Rect2(-guitar_w * 0.5, guitar_len * 0.02, guitar_w, guitar_len)
		draw_texture_rect(tex, dst_rect, false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		var op: float = VFXManager.player_vfx_opacity
		var guitar_len: float = clampf(sweep_radius * 0.90, 380.0, 428.0)
		var fan_outer: float = sweep_radius * 1.00
		var fan_inner: float = sweep_radius * 0.34
		var arc_low: float = minf(start_angle, end_angle)
		var arc_high: float = maxf(start_angle, end_angle)

		if age < RAISE_DUR:
			# === 阶段 1：高举巨型吉他蓄力 + 180° 樱粉金舞台预警弧 ===
			var p: float = clampf(age / RAISE_DUR, 0.0, 1.0)
			var ease_p: float = 1.0 - pow(1.0 - p, 2.6)
			var cur_ang: float = start_angle - sweep_sign * 0.16 * (1.0 - ease_p)
			var lift_off: Vector2 = Vector2(0.0, -22.0 * sin(p * PI * 0.5))
			var pop_scale: float = lerpf(0.45, 1.08, ease_p) if p < 0.75 else lerpf(1.08, 1.0, (p - 0.75) / 0.25)

			# 半圆 180° 舞台灯光预警底盘与边界标线
			var tele_a: float = ease_p * 0.44 * op
			_draw_slash_ribbon(
				start_angle,
				end_angle,
				fan_inner * 0.35,
				fan_outer * (0.65 + 0.35 * ease_p),
				Color(1.0, 0.38, 0.74, 0.07 * ease_p * op),
				Color(1.0, 0.56, 0.84, 0.15 * ease_p * op),
				22
			)
			draw_arc(Vector2.ZERO, fan_outer * (0.72 + 0.28 * ease_p), arc_low, arc_high, 40, Color(1.75, 0.58, 1.24, tele_a * 1.35), 4.0, true)
			draw_arc(Vector2.ZERO, fan_outer * 0.68, arc_low, arc_high, 32, Color(1.75, 1.42, 0.38, tele_a), 2.2, true)
			draw_line(Vector2.ZERO, Vector2.from_angle(start_angle) * fan_outer, Color(1.85, 0.74, 1.38, tele_a * 1.35), 3.0, true)
			draw_line(Vector2.ZERO, Vector2.from_angle(end_angle) * fan_outer, Color(1.78, 1.45, 0.42, tele_a * 1.1), 2.4, true)

			# 高举吉他背后的樱粉金爆发星芒背光
			var body_center: Vector2 = lift_off + Vector2.from_angle(cur_ang) * (guitar_len * 0.74)
			var glint_r: float = lerpf(24.0, 96.0, ease_p)
			draw_circle(body_center, glint_r * 0.64, Color(1.65, 0.46, 1.05, 0.20 * ease_p * op))
			var g_d1: Vector2 = Vector2.from_angle(cur_ang)
			var g_d2: Vector2 = Vector2(-g_d1.y, g_d1.x)
			draw_line(body_center - g_d1 * glint_r, body_center + g_d1 * glint_r, Color(1.85, 1.62, 0.88, 0.78 * ease_p * op), 3.8, true)
			draw_line(body_center - g_d2 * (glint_r * 0.72), body_center + g_d2 * (glint_r * 0.72), Color(1.85, 0.66, 1.32, 0.78 * ease_p * op), 3.0, true)

			# 吉他发光底衬 + 本体清晰立绘
			_draw_guitar_instance(lift_off, cur_ang, guitar_len, pop_scale * 1.06, pop_scale * 1.04, Color(1.75, 0.56, 1.18, 0.32 * ease_p * op))
			_draw_guitar_instance(lift_off, cur_ang, guitar_len, pop_scale, pop_scale, Color(1.06, 1.04, 1.08, clampf(ease_p * 1.3, 0.0, 1.0)))
			return

		var is_sweeping: bool = age < (RAISE_DUR + SWEEP_DUR)
		var cur_sweep_frac: float = 1.0
		var cur_ang: float = end_angle
		var fan_fade: float = 1.0
		var guitar_alpha: float = 1.0
		var stop_p: float = 0.0

		var guitar_pos_off: Vector2 = Vector2.ZERO
		if is_sweeping:
			var sp: float = clampf((age - RAISE_DUR) / SWEEP_DUR, 0.0, 1.0)
			cur_sweep_frac = _compute_sweep_eased(sp)
			cur_ang = lerpf(start_angle, end_angle, cur_sweep_frac)
			guitar_pos_off = Vector2(0.0, -22.0 * (1.0 - clampf(sp / 0.35, 0.0, 1.0)))
			fan_fade = 1.0
			guitar_alpha = 1.0
		else:
			# === 阶段 3：满 180° 猛然急停 + 过冲微震 + 定格展示 + 淡出 ===
			stop_p = clampf((age - (RAISE_DUR + SWEEP_DUR)) / HOLD_DUR, 0.0, 1.0)
			var recoil: float = sweep_sign * 0.11 * exp(-stop_p * 13.5) * cos(stop_p * 34.0)
			cur_ang = end_angle + recoil
			fan_fade = 1.0 - clampf((stop_p - 0.16) / 0.64, 0.0, 1.0)
			guitar_alpha = 1.0 - clampf((stop_p - 0.64) / 0.36, 0.0, 1.0)

		var swept_end: float = lerpf(start_angle, end_angle, cur_sweep_frac)
		var swept_low: float = minf(start_angle, swept_end)
		var swept_high: float = maxf(start_angle, swept_end)

		# 1. 华丽 180° 电音摇滚多层次横扫光扇（克制 HDR 避免死白过曝，让 6 根琴弦与黑金吉他主体纤毫毕现）
		if fan_fade > 0.02 and absf(swept_end - start_angle) > 0.03:
			var fa: float = fan_fade * op
			# 底层樱粉紫宽幅音浪
			_draw_slash_ribbon(
				start_angle,
				swept_end,
				fan_inner * 0.55,
				fan_outer * 1.00,
				Color(0.95, 0.18, 0.68, 0.05 * fa),
				Color(1.42, 0.28, 0.78, 0.34 * fa),
				28
			)
			# 中层黑金吉他镶边呼应暖金弧带
			_draw_slash_ribbon(
				start_angle,
				swept_end,
				fan_outer * 0.76,
				fan_outer * 0.95,
				Color(1.25, 0.76, 0.16, 0.03 * fa),
				Color(1.58, 1.12, 0.28, 0.30 * fa),
				28
			)
			# 刀锋最前沿收窄锐利樱白电音高光带（不糊白、保清敌弹）
			var lead_start: float = lerpf(start_angle, swept_end, 0.62)
			_draw_slash_ribbon(
				lead_start,
				swept_end,
				fan_outer * 0.93,
				fan_outer * 1.02,
				Color(1.65, 0.86, 1.32, 0.06 * fa),
				Color(1.78, 1.52, 1.72, 0.44 * fa),
				16
			)
			# 6 根高能电吉他弦弧线（随扫过角度发光颤动）
			for s_i: int in range(6):
				var frac_r: float = lerpf(0.46, 0.96, float(s_i) / 5.0)
				var vib: float = sin(age * 68.0 + float(s_i) * 1.35) * (3.6 if not is_sweeping else 2.0) * fan_fade
				var str_r: float = fan_outer * frac_r + vib
				var str_col: Color = Color(1.72, 1.48, 0.78, 0.72 * fa) if (s_i % 2 == 0) else Color(1.78, 0.56, 1.24, 0.68 * fa)
				if s_i == 5:
					str_col = Color(0.48, 1.62, 1.88, 0.76 * fa)
				draw_arc(Vector2.ZERO, str_r, swept_low, swept_high, 40, str_col, 3.0 if s_i == 4 or s_i == 5 else 1.8, true)
			# 最外缘锐利霓虹收边弧线
			draw_arc(Vector2.ZERO, fan_outer * 1.01, swept_low, swept_high, 44, Color(1.88, 1.62, 1.80, 0.78 * fa), lerpf(5.2, 1.8, 1.0 - fan_fade), true)

		# 2. 横扫沿途迸溅的波奇蓝黄小方块 + 樱粉电音音符火花
		var sweep_elapsed: float = maxf(age - RAISE_DUR, 0.0)
		for sp_item: Dictionary in sparks:
			var trig_frac: float = float(sp_item["frac"])
			if cur_sweep_frac < trig_frac:
				continue
			var spark_age: float = maxf(sweep_elapsed - trig_frac * SWEEP_DUR * 0.85, 0.0)
			var spark_t: float = clampf(spark_age / 0.44, 0.0, 1.0)
			if spark_t >= 1.0:
				continue
			var sf: float = (1.0 - spark_t * spark_t) * op
			var base_a: float = lerpf(start_angle, end_angle, trig_frac)
			var dir_r: Vector2 = Vector2.from_angle(base_a)
			var dir_t: Vector2 = Vector2(-dir_r.y, dir_r.x) * sweep_sign
			var base_r: float = fan_outer * float(sp_item["radius_ratio"])
			var pt: Vector2 = dir_r * (base_r + float(sp_item["radial_spd"]) * spark_age) + dir_t * (float(sp_item["tan_spd"]) * spark_age)
			var sz: float = float(sp_item["size"]) * (1.0 - spark_t * 0.55)
			var kind: int = int(sp_item["kind"])
			if kind == 0:
				# 波奇标志天蓝发饰方块
				var rot_s: float = float(sp_item["spin"]) * spark_age
				draw_set_transform(pt, rot_s, Vector2.ONE)
				draw_rect(Rect2(-sz * 0.55, -sz * 0.55, sz * 1.1, sz * 1.1), Color(0.42, 1.85, 2.45, 0.92 * sf), true)
				draw_rect(Rect2(-sz * 0.55, -sz * 0.55, sz * 1.1, sz * 1.1), Color(0.06, 0.05, 0.10, 0.86 * sf), false, 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif kind == 1:
				# 波奇标志暖黄发饰方块
				var rot_s2: float = float(sp_item["spin"]) * spark_age
				draw_set_transform(pt, rot_s2, Vector2.ONE)
				draw_rect(Rect2(-sz * 0.55, -sz * 0.55, sz * 1.1, sz * 1.1), Color(2.45, 2.02, 0.42, 0.92 * sf), true)
				draw_rect(Rect2(-sz * 0.55, -sz * 0.55, sz * 1.1, sz * 1.1), Color(0.06, 0.05, 0.10, 0.86 * sf), false, 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				# 樱粉八分音符火花（实心符头 + 符干 + 符尾）
				var ncol: Color = Color(2.45, 0.72, 1.56, 0.94 * sf)
				draw_circle(pt, sz * 0.46, ncol)
				draw_line(pt + Vector2(sz * 0.36, 0.0), pt + Vector2(sz * 0.36, -sz * 1.45), ncol, 2.6, true)
				draw_line(pt + Vector2(sz * 0.36, -sz * 1.45), pt + Vector2(sz * 1.05, -sz * 1.05), ncol, 2.6, true)

		# 3. 急停瞬间强力音爆冲击波（在满 180° 刹停处猛烈绽放，强化“最后停下”的斩击定格感）
		if not is_sweeping and stop_p < 0.46:
			var imp_t: float = clampf(stop_p / 0.46, 0.0, 1.0)
			var imp_e: float = 1.0 - pow(1.0 - imp_t, 2.6)
			var imp_fade: float = (1.0 - imp_t * imp_t) * op
			var end_dir: Vector2 = Vector2.from_angle(end_angle)
			var slam_pt: Vector2 = end_dir * (guitar_len * 0.74)
			draw_line(Vector2.ZERO, end_dir * (fan_outer * 1.02), Color(1.85, 1.56, 0.84, 0.84 * imp_fade), lerpf(8.5, 1.8, imp_e), true)
			draw_arc(slam_pt, lerpf(26.0, 168.0, imp_e), 0.0, TAU, 36, Color(1.85, 0.56, 1.24, 0.80 * imp_fade), lerpf(7.2, 1.6, imp_e), true)
			draw_arc(slam_pt, lerpf(16.0, 118.0, imp_e), 0.0, TAU, 28, Color(1.85, 1.52, 0.44, 0.84 * imp_fade), lerpf(4.4, 1.1, imp_e), true)
			draw_circle(slam_pt, lerpf(32.0, 6.0, imp_e), Color(1.92, 1.86, 1.94, 0.44 * imp_fade))

		# 4. 横扫高速残影（仅在挥动及刚刹停瞬间拖出 3 层樱粉/金蓝幻影吉他）
		if is_sweeping or stop_p < 0.14:
			var ghost_fade: float = 1.0 if is_sweeping else (1.0 - stop_p / 0.14)
			for g_i: int in range(3, 0, -1):
				var lag_rad: float = sweep_sign * float(g_i) * 0.16
				var g_ang: float = cur_ang - lag_rad
				# 不越过起始角度
				if (sweep_sign > 0.0 and g_ang < start_angle) or (sweep_sign < 0.0 and g_ang > start_angle):
					continue
				var g_col: Color = Color(2.35, 0.58, 1.38, (0.44 - float(g_i) * 0.10) * ghost_fade * op)
				if g_i == 1:
					g_col = Color(2.45, 1.92, 0.62, 0.42 * ghost_fade * op)
				_draw_guitar_instance(Vector2.ZERO, g_ang, guitar_len, 1.04, 1.0, g_col)

		# 5. 巨型黑金 Les Paul 吉他主体（略带挥动拉伸 + 清晰霓虹轮廓发光 + 刹停定格展示）
		if guitar_alpha > 0.01:
			var stretch_x: float = 1.10 if is_sweeping else 1.0
			var stretch_y: float = 1.04 if is_sweeping else 1.0
			# 轻微樱粉金外背光，确保黑金琴身在深紫/深蓝/暗红三张地图上都熠熠生辉、一眼聚焦！
			_draw_guitar_instance(
				guitar_pos_off,
				cur_ang,
				guitar_len,
				stretch_x * 1.08,
				stretch_y * 1.04,
				Color(2.35, 0.78, 1.56, 0.34 * guitar_alpha * op)
			)
			_draw_guitar_instance(
				guitar_pos_off,
				cur_ang,
				guitar_len,
				stretch_x,
				stretch_y,
				Color(1.06, 1.04, 1.06, guitar_alpha)
			)

## 星野专属奥义《临战铁壁·午睡禁区》粉青阿拜多斯几何光环与六边形战术护盾冲击波池节点。
class _LotusDomainNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.64
	var domain_radius: float = 720.0

	func _init() -> void:
		z_index = _Z_ULT_STORM

	func activate(origin: Vector2, radius_px: float) -> void:
		global_position = origin
		domain_radius = maxf(radius_px, 280.0)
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
		var fade: float = (1.0 - pow(t, 1.85)) * VFXManager.player_vfx_opacity
		if fade <= 0.01:
			return
		var r: float = lerpf(84.0, domain_radius, eased)
		# 天青 + 樱粉双色战术铁壁力场底盘
		draw_circle(Vector2.ZERO, r * 0.92, Color(0.42, 0.96, 1.48, 0.11 * fade))
		draw_circle(Vector2.ZERO, r * 0.46, Color(2.10, 1.12, 1.62, 0.10 * fade))
		# 外环天青护盾主冲击波 + 樱粉次波
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(0.46, 1.96, 2.45, 0.72 * fade), lerpf(11.0, 2.2, t), true)
		draw_arc(Vector2.ZERO, r * 1.07, -t * 1.8, -t * 1.8 + TAU * 0.90, 64, Color(2.25, 1.24, 1.78, 0.52 * fade), lerpf(4.4, 1.0, t), true)
		# 阿拜多斯标志性白色双层几何光环（分段弧 + 两侧水平翼条）
		var halo_rot: float = t * 0.85
		var white_halo: Color = Color(2.25, 2.35, 2.45, 0.78 * fade)
		var cyan_halo: Color = Color(0.48, 2.08, 2.45, 0.66 * fade)
		draw_arc(Vector2.ZERO, r * 0.76, halo_rot + 0.18, halo_rot + PI - 0.18, 40, white_halo, lerpf(6.0, 1.6, t), true)
		draw_arc(Vector2.ZERO, r * 0.76, halo_rot + PI + 0.18, halo_rot + TAU - 0.18, 40, white_halo, lerpf(6.0, 1.6, t), true)
		draw_arc(Vector2.ZERO, r * 0.52, -halo_rot * 1.4, -halo_rot * 1.4 + TAU * 0.84, 44, cyan_halo, lerpf(4.5, 1.2, t), true)
		# 两侧对称几何翼芒（呼应星野头顶光环横向翼条）
		var wing_dir: Vector2 = Vector2.from_angle(halo_rot)
		var wing_perp: Vector2 = Vector2(-wing_dir.y, wing_dir.x)
		for side: float in [-1.0, 1.0]:
			var w_in: Vector2 = wing_dir * (side * r * 0.56)
			var w_out: Vector2 = wing_dir * (side * r * 1.02)
			draw_line(w_in, w_out, white_halo, lerpf(5.5, 1.5, t), true)
			draw_line(w_in + wing_perp * (r * 0.08), w_out * 0.90 + wing_perp * (r * 0.08), cyan_halo, lerpf(3.2, 0.9, t), true)
			draw_line(w_in - wing_perp * (r * 0.08), w_out * 0.90 - wing_perp * (r * 0.08), Color(2.25, 1.32, 1.82, 0.62 * fade), lerpf(3.2, 0.9, t), true)
		# 6 面战术六边形铁壁护盾切面 + 顶角节点
		var shield_sides: int = 6
		var hex_rot: float = -t * 0.95
		var hex_pts: PackedVector2Array = PackedVector2Array()
		for k: int in range(shield_sides + 1):
			var ang: float = hex_rot + float(k % shield_sides) * (TAU / float(shield_sides))
			hex_pts.append(Vector2.from_angle(ang) * (r * 0.86))
		draw_polyline(hex_pts, Color(0.54, 2.04, 2.45, 0.58 * fade), lerpf(3.6, 1.1, t), true)
		for k2: int in range(shield_sides):
			var ang2: float = hex_rot + float(k2) * (TAU / float(shield_sides))
			var vdir: Vector2 = Vector2.from_angle(ang2)
			var vperp: Vector2 = Vector2(-vdir.y, vdir.x)
			var p_tip: Vector2 = vdir * (r * 0.93)
			var p_l: Vector2 = vdir * (r * 0.72) + vperp * (r * 0.09)
			var p_r: Vector2 = vdir * (r * 0.72) - vperp * (r * 0.09)
			var facet_col: Color = Color(0.46, 1.78, 2.35, 0.22 * fade) if (k2 % 2 == 0) else Color(2.20, 1.24, 1.78, 0.20 * fade)
			draw_colored_polygon(PackedVector2Array([p_tip, p_l, p_r]), facet_col)
			draw_circle(vdir * (r * 0.86), 5.2 * (1.0 - t * 0.35), white_halo)

## 橘福福专属奥义《烈焰虎爪狂舞》橙金三连爪裂爆破池节点。
class _TigerFlurryNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.60
	var flurry_radius: float = 680.0
	var claw_sets: Array[Dictionary] = []

	func _init() -> void:
		z_index = _Z_ULT_STORM

	func activate(origin: Vector2, radius_px: float, seed_val: int) -> void:
		global_position = origin
		flurry_radius = maxf(radius_px, 260.0)
		age = 0.0
		claw_sets.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val
		for i: int in range(6):
			var ang: float = (TAU * float(i) / 6.0) + rng.randf_range(-0.24, 0.24)
			var off_r: float = rng.randf_range(0.0, flurry_radius * 0.36)
			var off_a: float = rng.randf_range(0.0, TAU)
			claw_sets.append({
				"center": Vector2.from_angle(off_a) * off_r,
				"dir": Vector2.from_angle(ang),
				"half_len": rng.randf_range(flurry_radius * 0.46, flurry_radius * 0.82),
				"delay": float(i) * 0.038,
			})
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
		var op: float = VFXManager.player_vfx_opacity
		var env_fade: float = (1.0 - pow(t, 1.85)) * op
		if env_fade <= 0.01:
			return
		var ring_r: float = lerpf(70.0, flurry_radius * 0.64, 1.0 - pow(1.0 - t, 3.0))
		draw_circle(Vector2.ZERO, ring_r * 0.78, Color(2.15, 0.76, 0.16, 0.12 * env_fade))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 56, Color(2.35, 0.96, 0.22, 0.62 * env_fade), lerpf(9.5, 2.0, t), true)
		draw_arc(Vector2.ZERO, ring_r * 0.72, t * 3.6, t * 3.6 + PI * 1.5, 44, Color(2.35, 1.72, 0.34, 0.64 * env_fade), lerpf(5.2, 1.2, t), true)
		for cs: Dictionary in claw_sets:
			var delay: float = float(cs["delay"])
			if age < delay:
				continue
			var lt: float = clampf((age - delay) / maxf(duration - delay, 0.14), 0.0, 1.0)
			var pop: float = 1.0 - pow(1.0 - minf(lt * 4.2, 1.0), 3.0)
			var lf: float = (1.0 - lt * lt) * op
			var c_pt: Vector2 = cs["center"] as Vector2
			var d: Vector2 = cs["dir"] as Vector2
			var perp: Vector2 = Vector2(-d.y, d.x)
			var hl: float = float(cs["half_len"]) * pop
			# 每组绘制 4 条橙金烈焰猛虎连爪轨迹 + 末端灼烧火星
			for claw_i: int in range(-1, 3):
				var lane_idx: float = float(claw_i) - 0.5
				var lane: Vector2 = c_pt + perp * (lane_idx * 24.0)
				var lane_hl: float = hl * (1.0 if absf(lane_idx) <= 0.6 else 0.80)
				var a: Vector2 = lane - d * lane_hl
				var b: Vector2 = lane + d * lane_hl
				draw_line(a, b, Color(0.14, 0.03, 0.02, 0.54 * lf), 11.0 * (1.0 - lt * 0.5), true)
				draw_line(a, b, Color(2.35, 0.78, 0.18, 0.64 * lf), 6.6 * (1.0 - lt * 0.45), true)
				draw_line(lane - d * (lane_hl * 0.90), lane + d * (lane_hl * 0.90), Color(2.45, 2.18, 1.35, 0.65 * lf), 2.5 * (1.0 - lt * 0.40), true)
				draw_circle(b, 5.5 * (1.0 - lt * 0.5), Color(2.45, 1.48, 0.28, 0.62 * lf))

## 升级瞬间冲天金青光柱与扩散环脉冲（PROCESS_MODE_ALWAYS，选卡暂停期间平滑播完）。
class _LevelUpPillarNode extends Node2D:
	var age: float = 0.0
	var duration: float = 0.72

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		z_index = _Z_LEVEL_UP_PILLAR

	func activate(origin: Vector2) -> void:
		global_position = origin
		age = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		age += clampf(dt, 0.0, 0.05)
		if age >= duration:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(age / duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var fade: float = (1.0 - pow(t, 1.7)) * VFXManager.player_vfx_opacity
		if fade <= 0.01:
			return
		# 冲天金青光柱（适度 Alpha 0.35–0.62，炫目不刺眼）
		var beam_w: float = lerpf(86.0, 14.0, eased)
		var beam_h: float = lerpf(260.0, 680.0, eased)
		draw_rect(Rect2(-beam_w * 0.5, -beam_h, beam_w, beam_h + 24.0), Color(0.28, 1.85, 2.35, 0.26 * fade), true)
		draw_rect(Rect2(-beam_w * 0.26, -beam_h, beam_w * 0.52, beam_h + 24.0), Color(2.20, 1.82, 0.38, 0.48 * fade), true)
		draw_rect(Rect2(-beam_w * 0.10, -beam_h, beam_w * 0.20, beam_h + 24.0), Color(1.95, 2.05, 2.15, 0.62 * fade), true)
		# 双层地面扩充升级光环
		var r1: float = lerpf(28.0, 210.0, eased)
		var r2: float = lerpf(16.0, 148.0, clampf(t * 1.25, 0.0, 1.0))
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 48, Color(2.25, 1.86, 0.34, 0.62 * fade), lerpf(7.0, 1.4, t), true)
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 40, Color(0.32, 2.05, 2.45, 0.58 * fade), lerpf(4.5, 1.0, t), true)
		# 上升菱形粒子星光
		for i: int in range(8):
			var px: float = sin(float(i) * 1.9 + t * 3.0) * lerpf(26.0, 74.0, eased)
			var py: float = -lerpf(18.0, 320.0, clampf(t + float(i % 4) * 0.14, 0.0, 1.0))
			var sz: float = (8.0 - float(i % 3) * 1.5) * (1.0 - t * 0.5)
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(px, py - sz), Vector2(px + sz * 0.7, py), Vector2(px, py + sz), Vector2(px - sz * 0.7, py),
			])
			draw_colored_polygon(pts, Color(2.30, 1.98, 0.54, 0.62 * fade))

class _FlashEntry extends RefCounted:
	var material: ShaderMaterial = null
	var target_ref: WeakRef = null
	var remaining: float = 0.0
	var duration: float = HIT_FLASH_DURATION_SEC

## 我方技能/刀光/跳字/残影特效透明度缩放（0.30–1.00，绝不影响敌方弹幕与预警线）。
var player_vfx_opacity: float = 1.0
## 全局摄像机震屏强度缩放（0.0–1.0，默认 0.60 柔化体感，联动 SaveManager 与 SettingsPanel）。
var camera_shake_intensity: float = 0.60

var _camera: CameraController = null
var _vfx_budget_frame: int = -1
var _trauma_budget_used: float = 0.0
var _frame_dmg_number_count: int = 0
var _frame_spark_count: int = 0
var _frame_direct_spark_count: int = 0
var _frame_flare_count: int = 0
var _frame_shatter_count: int = 0
var _frame_flash_count: int = 0
var _super_crit_screen_fx_cd: float = 0.0
var _speedlines_layer: CanvasLayer = null
var _speedlines_rect: ColorRect = null
var _speedlines_material: ShaderMaterial = null
var _speedlines_remaining: float = 0.0
var _speedlines_duration: float = SPEEDLINES_DURATION_SEC
var _speedlines_peak: float = 0.0
var _impact_layer: CanvasLayer = null
var _impact_rect: ColorRect = null
var _impact_material: ShaderMaterial = null
var _chroma_remaining: float = 0.0
var _chroma_duration: float = 0.16
var _chroma_peak: float = 0.0
var _shockwave_remaining: float = 0.0
var _shockwave_duration: float = 0.34
var _shockwave_peak_strength: float = 0.0
var _flash_remaining: float = 0.0
var _flash_duration: float = 0.12
var _flash_peak: float = 0.0
var _fever_glow_target: float = 0.0
var _fever_glow_current: float = 0.0
var _active_flashes: Dictionary = {}
var _attack_vfx_map: Dictionary = {}
var _last_damage_label_by_attack: Dictionary = {}
var _spread_rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spread_rng.randomize()
	_build_speedlines_overlay()
	_build_impact_overlay()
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
	if _super_crit_screen_fx_cd > 0.0:
		_super_crit_screen_fx_cd = maxf(_super_crit_screen_fx_cd - dt, 0.0)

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
			if entry.remaining <= 0.00001:
				var tgt: Variant = entry.target_ref.get_ref() if entry.target_ref != null else null
				if tgt != null and is_instance_valid(tgt) and tgt.has_method(&"set_flash_mix_visual"):
					tgt.call(&"set_flash_mix_visual", 0.0)
				else:
					entry.material.set_shader_parameter(&"flash_mix", 0.0)
				expired.append(mat_id)
			else:
				# 高饱和保持衰减曲线：前段强保红光一眼清晰，尾部利落收回
				entry.material.set_shader_parameter(&"flash_mix", clampf(pow(ratio, 0.45), 0.0, 1.0))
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
			if _speedlines_rect != null:
				_speedlines_rect.visible = false

	if _impact_material != null:
		if _chroma_remaining > 0.0:
			_chroma_remaining = maxf(_chroma_remaining - dt, 0.0)
			var ct: float = 1.0 - clampf(_chroma_remaining / maxf(_chroma_duration, 0.001), 0.0, 1.0)
			var cur_ca: float = _chroma_peak * pow(1.0 - ct, 1.8) * player_vfx_opacity
			_impact_material.set_shader_parameter(&"chroma_strength", cur_ca)
			if _chroma_remaining <= 0.00001:
				_chroma_peak = 0.0
				_impact_material.set_shader_parameter(&"chroma_strength", 0.0)
		if _shockwave_remaining > 0.0:
			_shockwave_remaining = maxf(_shockwave_remaining - dt, 0.0)
			var st: float = 1.0 - clampf(_shockwave_remaining / maxf(_shockwave_duration, 0.001), 0.0, 1.0)
			var eased_s: float = 1.0 - pow(1.0 - st, 2.4)
			_impact_material.set_shader_parameter(&"shockwave_radius", lerpf(0.04, 1.25, eased_s))
			_impact_material.set_shader_parameter(&"shockwave_alpha", (1.0 - st * st) * player_vfx_opacity)
			_impact_material.set_shader_parameter(&"shockwave_strength", _shockwave_peak_strength * (1.0 - st))
			if _shockwave_remaining <= 0.00001:
				_shockwave_peak_strength = 0.0
				_impact_material.set_shader_parameter(&"shockwave_alpha", 0.0)
				_impact_material.set_shader_parameter(&"shockwave_strength", 0.0)
		if _flash_remaining > 0.0:
			_flash_remaining = maxf(_flash_remaining - dt, 0.0)
			var ft: float = 1.0 - clampf(_flash_remaining / maxf(_flash_duration, 0.001), 0.0, 1.0)
			_impact_material.set_shader_parameter(&"flash_alpha", _flash_peak * pow(1.0 - ft, 2.0) * player_vfx_opacity)
			if _flash_remaining <= 0.00001:
				_flash_peak = 0.0
				_impact_material.set_shader_parameter(&"flash_alpha", 0.0)
		var next_fever: float = move_toward(_fever_glow_current, _fever_glow_target * player_vfx_opacity, dt * 3.5)
		if not is_equal_approx(next_fever, _fever_glow_current):
			_fever_glow_current = next_fever
			_impact_material.set_shader_parameter(&"fever_glow", _fever_glow_current)
		_sync_impact_rect_visibility()

## 绑定当前场景的 Trauma 摄像机以接收命中、击杀与武器/技能震屏，并同步用户震屏强度设置。
func register_camera(camera: CameraController) -> void:
	_camera = camera
	if _camera != null and is_instance_valid(_camera):
		_camera.set_shake_intensity(camera_shake_intensity)

## 设置全局震屏强度（0.0–1.0），立即同步到当前已绑定的场景摄像机。
func set_camera_shake_intensity(intensity: float) -> void:
	camera_shake_intensity = clampf(intensity, 0.0, 1.0)
	if _camera != null and is_instance_valid(_camera):
		_camera.set_shake_intensity(camera_shake_intensity)

## 向当前已绑定的摄像机注入柔化压缩后的 Trauma 震屏（同帧预算封顶，杜绝怪潮/AOE 连续叠加震晕）。
func add_camera_trauma(amount: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	if is_nan(amount) or is_inf(amount) or amount <= 0.0:
		return
	_reset_frame_budgets_if_needed()
	var is_major_event: bool = amount >= 0.45
	var scaled: float = amount * (0.62 if is_major_event else 0.42)
	var frame_cap: float = _TRAUMA_FRAME_CAP_MAJOR if is_major_event else _TRAUMA_FRAME_CAP_NORMAL
	var remaining_budget: float = maxf(frame_cap - _trauma_budget_used, 0.0)
	if remaining_budget <= 0.0001:
		return
	var ceiling: float = _TRAUMA_MAX_CINEMATIC_CEILING if is_major_event else _TRAUMA_MAX_COMBAT_CEILING
	var headroom: float = maxf(ceiling - _camera.get_trauma(), 0.0)
	var grant: float = minf(scaled, minf(remaining_budget, headroom))
	if grant > 0.0001:
		_trauma_budget_used += grant
		_camera.add_trauma(grant)

## 确保 VFXManager 所需的全部对象池已在 PoolManager 完成注册与轻量预热。
func ensure_pools_ready() -> void:
	_ensure_pools_registered()

## 将一次攻击对应的刀光等特效节点与 attack_id 绑定，以便命中时同步施加局部顿帧。
func register_attack_vfx(attack_id: int, vfx_node: Node) -> void:
	if attack_id <= 0 or vfx_node == null or not is_instance_valid(vfx_node):
		return
	_attack_vfx_map[attack_id] = vfx_node

## 为目标节点触发受击全身炽红闪烁回落（读取 get_hit_flash_material() 或 BodySprite.material，并兼容敌人懒加载材质合批）。
func trigger_hit_flash(
	target: Object,
	duration: float = HIT_FLASH_DURATION_SEC,
	flash_color: Color = HIT_FLASH_COLOR_NORMAL
) -> bool:
	var mat: ShaderMaterial = _resolve_flash_material(target)
	if mat == null:
		return false
	var dur: float = maxf(duration, 0.01)
	var mat_id: int = mat.get_instance_id()
	var entry: _FlashEntry = _FlashEntry.new()
	entry.material = mat
	entry.target_ref = weakref(target)
	entry.duration = dur
	entry.remaining = dur
	_active_flashes[mat_id] = entry
	mat.set_shader_parameter(&"flash_color", flash_color)
	if target.has_method(&"set_flash_mix_visual"):
		target.call(&"set_flash_mix_visual", 1.0)
	else:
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

## 查询全屏色差冲击脉冲当前强度（供自动化测试校验）。
func get_chroma_strength() -> float:
	if _impact_material == null:
		return 0.0
	return float(_impact_material.get_shader_parameter(&"chroma_strength"))

## 查询全屏空间冲击波当前透明度（供自动化测试校验）。
func get_shockwave_alpha() -> float:
	if _impact_material == null:
		return 0.0
	return float(_impact_material.get_shader_parameter(&"shockwave_alpha"))

## 查询 Fever Time 全屏燃边当前强度。
func get_fever_glow() -> float:
	return _fever_glow_current

## 触发瞬时 RGB 色差分离脉冲（暴击/擦弹/奥义/Boss破防）。
func trigger_chromatic_pulse(strength: float = 0.012, duration: float = 0.16) -> void:
	if _impact_material == null or strength <= 0.0 or duration <= 0.0:
		return
	_chroma_peak = maxf(_chroma_peak, clampf(strength, 0.0, 0.032))
	_chroma_duration = maxf(_chroma_duration, duration)
	_chroma_remaining = maxf(_chroma_remaining, duration)
	_impact_material.set_shader_parameter(&"chroma_strength", _chroma_peak * player_vfx_opacity)
	_sync_impact_rect_visibility()

## 触发真实折射屏幕像素的径向空间冲击波扩散环（自动将世界坐标映射至屏幕 UV）。
func trigger_screen_shockwave(
	world_pos: Vector2,
	strength: float = 0.042,
	duration: float = 0.34,
	color: Color = Color(0.35, 1.85, 2.35, 1.0)
) -> void:
	if _impact_material == null or strength <= 0.0 or duration <= 0.0:
		return
	var uv_center: Vector2 = _world_to_screen_uv(world_pos)
	_shockwave_peak_strength = clampf(strength, 0.0, 0.10)
	_shockwave_duration = maxf(duration, 0.08)
	_shockwave_remaining = _shockwave_duration
	_impact_material.set_shader_parameter(&"shockwave_center", uv_center)
	_impact_material.set_shader_parameter(&"shockwave_radius", 0.04)
	_impact_material.set_shader_parameter(&"shockwave_color", color)
	_impact_material.set_shader_parameter(&"shockwave_strength", _shockwave_peak_strength)
	_impact_material.set_shader_parameter(&"shockwave_alpha", player_vfx_opacity)
	_sync_impact_rect_visibility()

## 触发瞬时打击高光闪帧（严格限制上限，避免刺眼）。
func trigger_screen_flash(alpha: float = 0.20, duration: float = 0.10, color: Color = Color(1.0, 0.98, 0.94, 1.0)) -> void:
	if _impact_material == null or alpha <= 0.0 or duration <= 0.0:
		return
	_flash_peak = maxf(_flash_peak, clampf(alpha, 0.0, 0.42))
	_flash_duration = maxf(duration, 0.04)
	_flash_remaining = maxf(_flash_remaining, duration)
	_impact_material.set_shader_parameter(&"flash_color", color)
	_impact_material.set_shader_parameter(&"flash_alpha", _flash_peak * player_vfx_opacity)
	_sync_impact_rect_visibility()

## 开关 Fever Time 全屏四角霓虹燃边辉光。
func set_fever_glow_active(active: bool) -> void:
	_fever_glow_target = 1.0 if active else 0.0
	if not active and _impact_material != null and _fever_glow_current <= 0.01:
		_impact_material.set_shader_parameter(&"fever_glow", 0.0)
	_sync_impact_rect_visibility()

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
	if _speedlines_rect != null:
		_speedlines_rect.visible = true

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

## 从对象池生成受击火花轻量矢量爆发（含怪潮同帧并发限流，杜绝高频穿透弹幕触发火花风暴）。
func spawn_hit_spark(world_pos: Vector2, tint: Color = Color(1.25, 2.05, 2.45, 1.0), burst_ratio: float = 0.65) -> Node:
	_ensure_pools_registered()
	_reset_frame_budgets_if_needed()
	var heavy_swarm: bool = EnemyBase.get_live_count_cached() >= _SWARM_HEAVY_ENEMY_THRESHOLD
	var active_sparks: int = PoolManager.get_active_count(PoolManager.KEY_HIT_SPARK)
	var direct_cap: int = _MAX_DIRECT_SPARKS_SWARM_PER_FRAME if heavy_swarm else _MAX_DIRECT_SPARKS_PER_FRAME
	if active_sparks >= _MAX_CONCURRENT_SPARKS_SOFT and _frame_direct_spark_count >= 2:
		return null
	if active_sparks >= 10 and _frame_direct_spark_count >= direct_cap:
		return null
	_frame_direct_spark_count += 1
	var node: Node = PoolManager.acquire(PoolManager.KEY_HIT_SPARK)
	if node is _HitSparkNode:
		(node as _HitSparkNode).activate(world_pos, tint, burst_ratio, _spread_rng.randf_range(0.0, TAU))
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

## 从对象池生成环形 HDR 光环脉冲（用于 W02_EVO 暴击电爆、S24 裂隙入口或技能爆发波纹）。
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

## 从对象池生成暴击/超暴击十字星芒耀斑与可选空间裂斩痕。
func spawn_impact_cross_flare(
	world_pos: Vector2,
	color: Color = Color(1.95, 1.55, 0.32, 1.0),
	scale_mult: float = 1.0,
	with_slash_scar: bool = false
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_CROSS_FLARE)
	if node is _ImpactCrossFlareNode:
		var tilt: float = _spread_rng.randf_range(-0.65, 0.65)
		(node as _ImpactCrossFlareNode).activate(world_pos, color, scale_mult, with_slash_scar, tilt)
	return node

## 从对象池生成敌人击杀几何霓虹碎片爆散（精英/Boss 附带升华金光柱）。
func spawn_kill_shatter(
	world_pos: Vector2,
	primary_color: Color = Color(0.36, 1.85, 2.25, 1.0),
	is_major: bool = false
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_KILL_SHATTER)
	if node is _KillShatterNode:
		(node as _KillShatterNode).activate(world_pos, primary_color, is_major, _spread_rng.randi())
	return node

## 从对象池生成觉醒奥义全屏《次元万剑斩裂阵》+ 空间冲击波与色差脉冲（林加班专属）。
func spawn_ultimate_slash_storm(origin: Vector2, radius_px: float = 680.0) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_STORM)
	if node is _DimensionSlashStormNode:
		(node as _DimensionSlashStormNode).activate(origin, radius_px, _spread_rng.randi())
	trigger_screen_shockwave(origin, 0.068, 0.44, Color(1.95, 1.55, 0.32, 1.0))
	trigger_chromatic_pulse(0.020, 0.24)
	trigger_screen_flash(0.28, 0.14, Color(0.92, 0.98, 1.0, 1.0))
	return node

## 从对象池生成卷王阿强专属奥义《超频闪电连环轰击》青蓝电弧落雷风暴。
func spawn_ultimate_lightning_storm(
	origin: Vector2,
	target_positions: Array[Vector2] = [],
	radius_px: float = 680.0
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_LIGHTNING)
	if node is _LightningStormNode:
		(node as _LightningStormNode).activate(origin, target_positions, radius_px, _spread_rng.randi())
	trigger_screen_shockwave(origin, 0.062, 0.40, Color(0.28, 1.95, 2.45, 1.0))
	trigger_chromatic_pulse(0.022, 0.24)
	trigger_screen_flash(0.24, 0.12, Color(0.74, 0.96, 1.0, 1.0))
	return node

## 从对象池生成波奇专属奥义《孤独摇滚·黑金巨型吉他 180° 横扫》（举起 → 极速 180° 横扫 → 急停定格）。
func spawn_ultimate_guitar_sweep(
	origin: Vector2,
	center_angle: float,
	radius_px: float = 460.0,
	follow_target: Node2D = null
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_GUITAR_SWEEP)
	if node is _BocchiGuitarSweepNode:
		(node as _BocchiGuitarSweepNode).activate(origin, center_angle, radius_px, follow_target, _spread_rng.randi())
	trigger_chromatic_pulse(0.014, 0.18)
	trigger_screen_flash(0.14, 0.09, Color(1.0, 0.86, 0.94, 1.0))
	return node

## 从对象池生成星野专属奥义《临战铁壁·午睡禁区》阿拜多斯光环护盾冲击波。
func spawn_ultimate_lotus_domain(origin: Vector2, radius_px: float = 720.0) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_LOTUS)
	if node is _LotusDomainNode:
		(node as _LotusDomainNode).activate(origin, radius_px)
	trigger_screen_shockwave(origin, 0.065, 0.46, Color(0.46, 1.88, 2.40, 1.0))
	trigger_chromatic_pulse(0.016, 0.20)
	trigger_screen_flash(0.24, 0.13, Color(0.84, 0.96, 1.0, 1.0))
	return node

## 从对象池生成橘福福专属奥义《烈焰虎爪狂舞》橙金三连爪裂爆破。
func spawn_ultimate_tiger_flurry(origin: Vector2, radius_px: float = 680.0) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_TIGER)
	if node is _TigerFlurryNode:
		(node as _TigerFlurryNode).activate(origin, radius_px, _spread_rng.randi())
	trigger_screen_shockwave(origin, 0.068, 0.42, Color(2.35, 1.05, 0.24, 1.0))
	trigger_chromatic_pulse(0.020, 0.22)
	trigger_screen_flash(0.26, 0.13, Color(1.0, 0.88, 0.68, 1.0))
	return node

## 从对象池生成升级瞬间冲天金青光柱与脉冲环（在升级弹卡暂停期间仍可流畅播完）。
func spawn_level_up_pillar(origin: Vector2) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_LEVEL_UP_PILLAR)
	if node is _LevelUpPillarNode:
		(node as _LevelUpPillarNode).activate(origin)
	trigger_screen_flash(0.16, 0.12, Color(1.0, 0.94, 0.62, 1.0))
	return node

## 清空活跃闪白、速度线与全部 VFX 池内活跃节点（用于场景复位或单元测试隔离）。
func reset() -> void:
	for key_var: Variant in _active_flashes.keys():
		var entry: _FlashEntry = _active_flashes[key_var] as _FlashEntry
		if entry != null and entry.material != null and is_instance_valid(entry.material):
			var tgt: Variant = entry.target_ref.get_ref() if entry.target_ref != null else null
			if tgt != null and is_instance_valid(tgt) and tgt.has_method(&"set_flash_mix_visual"):
				tgt.call(&"set_flash_mix_visual", 0.0)
			else:
				entry.material.set_shader_parameter(&"flash_mix", 0.0)
	_active_flashes.clear()
	_attack_vfx_map.clear()
	_last_damage_label_by_attack.clear()
	_vfx_budget_frame = -1
	_trauma_budget_used = 0.0
	_frame_dmg_number_count = 0
	_frame_spark_count = 0
	_frame_direct_spark_count = 0
	_frame_flare_count = 0
	_frame_shatter_count = 0
	_frame_flash_count = 0
	_super_crit_screen_fx_cd = 0.0
	_speedlines_remaining = 0.0
	_speedlines_peak = 0.0
	if _speedlines_material != null:
		_speedlines_material.set_shader_parameter(&"intensity", 0.0)
	if _speedlines_rect != null:
		_speedlines_rect.visible = false
	_chroma_remaining = 0.0
	_chroma_peak = 0.0
	_shockwave_remaining = 0.0
	_shockwave_peak_strength = 0.0
	_flash_remaining = 0.0
	_flash_peak = 0.0
	_fever_glow_target = 0.0
	_fever_glow_current = 0.0
	if _impact_material != null:
		_impact_material.set_shader_parameter(&"chroma_strength", 0.0)
		_impact_material.set_shader_parameter(&"shockwave_alpha", 0.0)
		_impact_material.set_shader_parameter(&"shockwave_strength", 0.0)
		_impact_material.set_shader_parameter(&"flash_alpha", 0.0)
		_impact_material.set_shader_parameter(&"fever_glow", 0.0)
	_sync_impact_rect_visibility()
	for key: StringName in [
		PoolManager.KEY_DAMAGE_NUMBER,
		PoolManager.KEY_GHOST_TRAIL,
		PoolManager.KEY_HIT_SPARK,
		PoolManager.KEY_SLASH_ARC,
		PoolManager.KEY_GRAZE_RING,
		PoolManager.KEY_COMIC_TEXT,
		_KEY_AURA_PULSE,
		_KEY_CROSS_FLARE,
		_KEY_KILL_SHATTER,
		_KEY_LEVEL_UP_PILLAR,
		_KEY_ULT_STORM,
		_KEY_ULT_LIGHTNING,
		_KEY_ULT_GUITAR_SWEEP,
		_KEY_ULT_LOTUS,
		_KEY_ULT_TIGER,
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
		func() -> Node: return _HitSparkNode.new(),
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
	PoolManager.register_factory_pool(
		_KEY_CROSS_FLARE,
		func() -> Node: return _ImpactCrossFlareNode.new(),
		_MAX_CROSS_FLARES,
		8,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_KILL_SHATTER,
		func() -> Node: return _KillShatterNode.new(),
		_MAX_KILL_SHATTERS,
		10,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_LEVEL_UP_PILLAR,
		func() -> Node: return _LevelUpPillarNode.new(),
		_MAX_LEVEL_UP_PILLARS,
		2,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_ULT_STORM,
		func() -> Node: return _DimensionSlashStormNode.new(),
		_MAX_ULT_STORMS,
		1,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_ULT_LIGHTNING,
		func() -> Node: return _LightningStormNode.new(),
		_MAX_ULT_LIGHTNINGS,
		1,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_ULT_GUITAR_SWEEP,
		func() -> Node: return _BocchiGuitarSweepNode.new(),
		_MAX_ULT_GUITAR_SWEEPS,
		1,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_ULT_LOTUS,
		func() -> Node: return _LotusDomainNode.new(),
		_MAX_ULT_LOTUSES,
		1,
		true
	)
	PoolManager.register_factory_pool(
		_KEY_ULT_TIGER,
		func() -> Node: return _TigerFlurryNode.new(),
		_MAX_ULT_TIGERS,
		1,
		true
	)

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
	_speedlines_rect.visible = false
	_speedlines_layer.add_child(_speedlines_rect)

func _build_impact_overlay() -> void:
	_impact_layer = CanvasLayer.new()
	_impact_layer.name = "ImpactPostLayer"
	_impact_layer.layer = _IMPACT_LAYER
	_impact_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_impact_layer)

	_impact_rect = ColorRect.new()
	_impact_rect.name = "ImpactPostRect"
	_impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_rect.color = Color.WHITE
	_impact_material = ShaderMaterial.new()
	_impact_material.shader = _IMPACT_SHADER
	_impact_rect.material = _impact_material
	_impact_rect.visible = false
	_impact_layer.add_child(_impact_rect)

func _sync_impact_rect_visibility() -> void:
	if _impact_rect == null:
		return
	var active: bool = (
		_chroma_remaining > 0.0001
		or _shockwave_remaining > 0.0001
		or _flash_remaining > 0.0001
		or _fever_glow_current > 0.001
		or _fever_glow_target > 0.001
	)
	_impact_rect.visible = active

func _world_to_screen_uv(world_pos: Vector2) -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var vis_size: Vector2 = vp.get_visible_rect().size
	if vis_size.x <= 1.0 or vis_size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var screen_pt: Vector2 = vp.get_canvas_transform() * world_pos
	return Vector2(
		clampf(screen_pt.x / vis_size.x, 0.05, 0.95),
		clampf(screen_pt.y / vis_size.y, 0.05, 0.95)
	)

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

func _reset_frame_budgets_if_needed() -> void:
	var cur_frame: int = Engine.get_process_frames() * 1000003 + Engine.get_physics_frames()
	if cur_frame != _vfx_budget_frame:
		_vfx_budget_frame = cur_frame
		_trauma_budget_used = 0.0
		_frame_dmg_number_count = 0
		_frame_spark_count = 0
		_frame_direct_spark_count = 0
		_frame_flare_count = 0
		_frame_shatter_count = 0
		_frame_flash_count = 0

func _on_enemy_hit(enemy: Node2D, ctx: AttackContext, final_damage: float, is_crit: bool) -> void:
	if enemy == null or not is_instance_valid(enemy) or ctx == null:
		return
	_reset_frame_budgets_if_needed()
	var is_overflow: bool = ctx.source_id == &"overflow_merged"
	var heavy_swarm: bool = EnemyBase.get_live_count_cached() >= _SWARM_HEAVY_ENEMY_THRESHOLD
	var flash_cap: int = 12 if heavy_swarm else _MAX_EVENT_FLASHES_PER_FRAME
	if _frame_flash_count < flash_cap:
		_frame_flash_count += 1
		var flash_dur: float = HIT_FLASH_DURATION_CRIT_SEC if is_crit else HIT_FLASH_DURATION_SEC
		var flash_col: Color = HIT_FLASH_COLOR_CRIT if is_crit else HIT_FLASH_COLOR_NORMAL
		trigger_hit_flash(enemy, flash_dur, flash_col)
	if enemy is EnemyBase:
		(enemy as EnemyBase).trigger_hit_impact(is_crit, false)
	var dmg_limit: int = (6 if is_crit else 4) if heavy_swarm else (_MAX_EVENT_CRIT_DMG_NUMBERS_PER_FRAME if is_crit else _MAX_EVENT_DMG_NUMBERS_PER_FRAME)
	var active_dmg: int = PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER)
	var conc_dmg_cap: int = _MAX_CONCURRENT_CRIT_DMG_LABELS if is_crit else (_MAX_CONCURRENT_SWARM_NORMAL_DMG_LABELS if heavy_swarm else _MAX_CONCURRENT_NORMAL_DMG_LABELS)
	if _frame_dmg_number_count < dmg_limit and active_dmg < conc_dmg_cap:
		_frame_dmg_number_count += 1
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

	var spark_limit: int = (4 if is_crit else 2) if heavy_swarm else (_MAX_EVENT_PRIORITY_SPARKS_PER_FRAME if is_crit else _MAX_EVENT_SPARKS_PER_FRAME)
	if _frame_spark_count < spark_limit:
		_frame_spark_count += 1
		var spark_color: Color = Color(2.45, 1.55, 0.24, 1.0) if is_crit else Color(2.35, 0.42, 0.22, 1.0)
		spawn_hit_spark(enemy.global_position, spark_color, 1.05 if is_crit else 0.72)
	if TRAUMA_HIT_NORMAL > 0.0:
		add_camera_trauma(TRAUMA_HIT_NORMAL)

func _on_crit_triggered(target: Node2D, ctx: AttackContext, is_super_crit: bool) -> void:
	if target == null or not is_instance_valid(target) or ctx == null:
		return
	_reset_frame_budgets_if_needed()
	var heavy_swarm: bool = EnemyBase.get_live_count_cached() >= _SWARM_HEAVY_ENEMY_THRESHOLD
	if is_super_crit and _last_damage_label_by_attack.has(ctx.attack_id):
		var label_node: Variant = _last_damage_label_by_attack[ctx.attack_id]
		if is_instance_valid(label_node) and label_node is _DamageNumberNode:
			(label_node as _DamageNumberNode).apply_style(true, true)
	if is_super_crit:
		trigger_hit_flash(target, HIT_FLASH_DURATION_CRIT_SEC + 0.02, HIT_FLASH_COLOR_SUPER_CRIT)
	if target is EnemyBase:
		(target as EnemyBase).trigger_hit_impact(true, is_super_crit)
	var stop_sec: float = HITSTOP_SUPER_CRIT_SEC if is_super_crit else HITSTOP_CRIT_SEC
	TimeManager.apply_hitstop(target, stop_sec)
	_apply_hitstop_to_attack_vfx(ctx.attack_id, stop_sec)
	var flare_limit: int = (3 if is_super_crit else 2) if heavy_swarm else (_MAX_EVENT_SUPER_FLARES_PER_FRAME if is_super_crit else _MAX_EVENT_FLARES_PER_FRAME)
	var prio_spark_limit: int = 4 if heavy_swarm else _MAX_EVENT_PRIORITY_SPARKS_PER_FRAME
	if is_super_crit:
		if _frame_spark_count < prio_spark_limit:
			_frame_spark_count += 1
			spawn_hit_spark(target.global_position, Color(2.35, 0.45, 0.25, 1.0), 1.0)
		if _frame_flare_count < flare_limit:
			_frame_flare_count += 1
			spawn_impact_cross_flare(target.global_position, Color(2.15, 0.45, 0.30, 1.0), 1.38, true)
		if _super_crit_screen_fx_cd <= 0.0:
			_super_crit_screen_fx_cd = 0.55 if heavy_swarm else _SUPER_CRIT_SCREEN_FX_COOLDOWN_SEC
			trigger_chromatic_pulse(0.013, 0.16)
			trigger_screen_flash(0.14, 0.08, Color(1.0, 0.90, 0.72, 1.0))
	else:
		if _frame_flare_count < flare_limit:
			_frame_flare_count += 1
			spawn_impact_cross_flare(target.global_position, Color(1.95, 1.58, 0.34, 1.0), 0.92, false)
	add_camera_trauma(TRAUMA_HIT_SUPER_CRIT_BONUS if is_super_crit else TRAUMA_HIT_CRIT_BONUS)

func _on_graze_success(_hazard_id: int, _is_boss: bool, _energy_gained: float, world_pos: Vector2) -> void:
	flash_speedlines(SPEEDLINES_DURATION_SEC, 0.95, Color(1.40, 2.15, 2.55, 1.0))
	spawn_graze_ring(world_pos)
	spawn_comic_pop(world_pos + Vector2(28.0, -34.0), "唰！", Color(1.55, 2.35, 2.65, 1.0))
	trigger_chromatic_pulse(0.011, 0.14)
	trigger_screen_shockwave(world_pos, 0.032, 0.26, Color(0.45, 2.15, 2.45, 1.0))

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, world_pos: Vector2) -> void:
	_reset_frame_budgets_if_needed()
	var heavy_swarm: bool = EnemyBase.get_live_count_cached() >= _SWARM_HEAVY_ENEMY_THRESHOLD
	var is_major: bool = false
	if enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		is_major = eb.is_boss_enemy or (eb.enemy_data != null and eb.enemy_data.is_elite)
	var prio_spark_limit: int = 4 if heavy_swarm else _MAX_EVENT_PRIORITY_SPARKS_PER_FRAME
	var shatter_limit: int = 2 if heavy_swarm else _MAX_EVENT_SHATTERS_PER_FRAME
	if is_major or _frame_spark_count < prio_spark_limit:
		_frame_spark_count += 1
		spawn_hit_spark(world_pos, Color(2.15, 1.68, 0.42, 1.0), 1.0)
	if is_major or _frame_shatter_count < shatter_limit:
		_frame_shatter_count += 1
		var shatter_col: Color = Color(2.35, 1.58, 0.28, 1.0) if is_major else Color(2.25, 0.32, 0.26, 1.0)
		spawn_kill_shatter(world_pos, shatter_col, is_major)
	if is_major:
		trigger_screen_shockwave(world_pos, 0.056, 0.38, Color(1.95, 1.55, 0.30, 1.0))
		trigger_chromatic_pulse(0.016, 0.20)
	add_camera_trauma(TRAUMA_MAJOR_KILL if is_major else TRAUMA_ENEMY_KILL)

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

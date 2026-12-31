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
const _KEY_ULT_CENTIPEDE: StringName = &"ult_centipede_dance"
const _KEY_ULT_LIGHTNING: StringName = &"ult_lightning_storm"
const _KEY_ULT_GUITAR_SWEEP: StringName = &"ult_guitar_sweep"
const _KEY_ULT_LOTUS: StringName = &"ult_lotus_domain"
const _KEY_ULT_TIGER: StringName = &"ult_tiger_flurry"
const _MAX_AURA_PULSES: int = 20
const _MAX_CROSS_FLARES: int = 28
const _MAX_KILL_SHATTERS: int = 36
const _MAX_LEVEL_UP_PILLARS: int = 4
const _MAX_ULT_STORMS: int = 4
const _MAX_ULT_CENTIPEDES: int = 4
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

## 蝴蝶忍专属奥义《虫之呼吸 · 蜈蚣之舞「百足蛇腹」》三幕式动漫演出节点（ufotable 浮世绘墨韵 + 紫藤花毒 + 真实高清日轮刀）：
## 1. 六连弧形墨韵 Z 字突刺（0.00–0.60s）：大型高清蝴蝶忍日轮刀沿 6 段凌厉弧线高速连刺，拖拽紫黑墨笔剑气、薄荷青蝶丝、地面踏碎星芒与大翼振翅紫蓝燕尾蝶；
## 2. 紫藤花毒印锁定（0.00–0.60s）：所有被穿刺目标身上浮现柔和旋转的紫藤花瓣毒印；
## 3. 巨翼蝶影绽放 + 高清日轮刀斜举收刃 + 全场紫藤毒爆（0.60–1.52s）：弧形剑气碎散化蝶，蝴蝶忍背后展开巨型半透明紫青燕尾蝶光翼，
##    右侧高举 620px 真实蝴蝶忍日轮刀（蝶翼刀镡闪耀寒芒），同时全场所有毒印同步绽放出丰盈的紫藤花毒雾与花瓣雨！
class _ShinobuCentipedeDanceNode extends Node2D:
	const KATANA_TEX_PATH: String = "res://assets/art/vfx_ult_shinobu_katana.png"
	const LEG_COUNT: int = 6
	const LEG_DUR: float = 0.10
	const ZIGZAG_DUR: float = float(LEG_COUNT) * LEG_DUR
	const DETONATE_DUR: float = 0.92
	const TOTAL_DUR: float = ZIGZAG_DUR + DETONATE_DUR

	var age: float = 0.0
	var local_waypoints: Array[Vector2] = []
	var leg_bows: PackedFloat32Array = PackedFloat32Array()
	var follow_target: Node2D = null
	var katana_tex: Texture2D = null
	var seal_entries: Array[Dictionary] = []
	var butterflies: Array[Dictionary] = []
	var petals: Array[Dictionary] = []
	var detonate_callback: Callable = Callable()
	var _last_leg_sfx_idx: int = -1
	var _detonated: bool = false

	func _init() -> void:
		z_index = _Z_ULT_STORM + 3

	func _ensure_katana_texture() -> Texture2D:
		if katana_tex != null:
			return katana_tex
		katana_tex = PlaceholderArt.get_prewarmed_vfx_texture(KATANA_TEX_PATH)
		if katana_tex == null and ResourceLoader.exists(KATANA_TEX_PATH):
			var loaded: Resource = ResourceLoader.load(KATANA_TEX_PATH)
			if loaded is Texture2D:
				katana_tex = loaded as Texture2D
		if katana_tex == null:
			var abs_p: String = ProjectSettings.globalize_path(KATANA_TEX_PATH)
			if FileAccess.file_exists(abs_p):
				var img: Image = Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					katana_tex = ImageTexture.create_from_image(img)
		return katana_tex

	func _eval_leg_point(leg_idx: int, t: float) -> Vector2:
		var p0: Vector2 = local_waypoints[leg_idx]
		var p1: Vector2 = local_waypoints[leg_idx + 1]
		var seg: Vector2 = p1 - p0
		var dist: float = maxf(seg.length(), 1.0)
		var perp: Vector2 = Vector2(-seg.y, seg.x) / dist
		var bow: float = leg_bows[leg_idx] if leg_idx < leg_bows.size() else 0.0
		var ctrl: Vector2 = p0.lerp(p1, 0.5) + perp * bow
		var u: float = clampf(t, 0.0, 1.0)
		var inv: float = 1.0 - u
		return p0 * (inv * inv) + ctrl * (2.0 * inv * u) + p1 * (u * u)

	func _eval_leg_tangent(leg_idx: int, t: float) -> Vector2:
		var p0: Vector2 = local_waypoints[leg_idx]
		var p1: Vector2 = local_waypoints[leg_idx + 1]
		var seg: Vector2 = p1 - p0
		var dist: float = maxf(seg.length(), 1.0)
		var perp: Vector2 = Vector2(-seg.y, seg.x) / dist
		var bow: float = leg_bows[leg_idx] if leg_idx < leg_bows.size() else 0.0
		var ctrl: Vector2 = p0.lerp(p1, 0.5) + perp * bow
		var u: float = clampf(t, 0.0, 1.0)
		var deriv: Vector2 = (ctrl - p0) * (2.0 * (1.0 - u)) + (p1 - ctrl) * (2.0 * u)
		return deriv.normalized() if deriv.length_squared() > 0.001 else (seg / dist)

	func activate(
		origin: Vector2,
		world_waypoints: Array[Vector2],
		marked_targets: Array[Node2D],
		p_follow: Node2D,
		p_on_detonate: Callable,
		seed_val: int
	) -> void:
		global_position = origin
		follow_target = p_follow
		detonate_callback = p_on_detonate
		age = 0.0
		_last_leg_sfx_idx = -1
		_detonated = false
		_ensure_katana_texture()

		local_waypoints.clear()
		for wp: Vector2 in world_waypoints:
			local_waypoints.append(wp - origin)
		if local_waypoints.size() < LEG_COUNT + 1:
			local_waypoints = [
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
		leg_bows.resize(LEG_COUNT)
		for li: int in range(LEG_COUNT):
			var b_sign: float = 1.0 if (li % 2 == 0) else -1.0
			leg_bows[li] = b_sign * rng.randf_range(34.0, 56.0)

		seal_entries.clear()
		for t_node: Node2D in marked_targets:
			if seal_entries.size() >= 14:
				break
			if t_node == null or not is_instance_valid(t_node):
				continue
			var rel: Vector2 = t_node.global_position - origin
			seal_entries.append({
				"ref": weakref(t_node),
				"fallback_local": rel,
				"unlock_time": rng.randf_range(0.06, ZIGZAG_DUR * 0.82),
				"rot_seed": rng.randf_range(0.0, TAU),
				"scale": rng.randf_range(0.88, 1.12),
			})
		if seal_entries.size() < 4:
			for wi: int in range(1, mini(local_waypoints.size() - 1, 5)):
				seal_entries.append({
					"ref": null,
					"fallback_local": local_waypoints[wi],
					"unlock_time": float(wi) * LEG_DUR,
					"rot_seed": rng.randf_range(0.0, TAU),
					"scale": 1.0,
				})

		# 26 只优雅华丽燕尾蝶（含 8 只大翼主角前景蝶 34–46px + 18 只灵动中翼蝶 22–32px）
		butterflies.clear()
		for bi: int in range(26):
			var is_hero: bool = bi < 8
			var leg_idx: int = bi % LEG_COUNT
			var frac: float = rng.randf_range(0.15, 0.94)
			var base_pt: Vector2 = _eval_leg_point(leg_idx, frac)
			var leg_dir: Vector2 = _eval_leg_tangent(leg_idx, frac)
			var perp: Vector2 = Vector2(-leg_dir.y, leg_dir.x)
			var side: float = 1.0 if (bi % 2 == 0) else -1.0
			var drift: Vector2 = (perp * side * rng.randf_range(65.0, 175.0)) + leg_dir * rng.randf_range(25.0, 110.0) + Vector2(0.0, rng.randf_range(-70.0, -18.0))
			if is_hero:
				var h_ang: float = (TAU * float(bi) / 8.0) + rng.randf_range(-0.22, 0.22)
				base_pt = Vector2.from_angle(h_ang) * rng.randf_range(90.0, 195.0)
				drift = Vector2.from_angle(h_ang + rng.randf_range(-0.25, 0.25)) * rng.randf_range(135.0, 245.0) + Vector2(0.0, -45.0)
			butterflies.append({
				"spawn_time": (0.12 + float(bi) * 0.055) if is_hero else (float(leg_idx) * LEG_DUR + frac * LEG_DUR * 0.75),
				"origin": base_pt,
				"vel": drift,
				"size": rng.randf_range(34.0, 46.0) if is_hero else rng.randf_range(20.0, 31.0),
				"flap_spd": rng.randf_range(13.0, 20.0) if is_hero else rng.randf_range(17.0, 25.0),
				"phase": rng.randf_range(0.0, TAU),
				"heading": drift.angle(),
				"mint_accent": (bi % 3 == 0),
			})

		# 44 片轻盈飘落的紫藤花瓣雨
		petals.clear()
		for pi: int in range(44):
			var p_ang: float = (TAU * float(pi) / 44.0) + rng.randf_range(-0.16, 0.16)
			var start_r: float = rng.randf_range(26.0, 220.0)
			var spd: float = rng.randf_range(115.0, 360.0)
			petals.append({
				"origin": Vector2.from_angle(p_ang) * start_r,
				"vel": Vector2.from_angle(p_ang + rng.randf_range(-0.28, 0.28)) * spd,
				"size": rng.randf_range(7.5, 15.0),
				"rot": rng.randf_range(0.0, TAU),
				"spin": rng.randf_range(-6.5, 6.5),
				"tone": pi % 3,
			})
		queue_redraw()

	func on_pool_released() -> void:
		follow_target = null
		detonate_callback = Callable()
		seal_entries.clear()

	func _process(delta: float) -> void:
		if TimeManager.is_paused():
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
			VFXManager.trigger_screen_shockwave(global_position, 0.030, 0.34, Color(1.25, 0.48, 1.72, 1.0))
			VFXManager.trigger_chromatic_pulse(0.012, 0.14)
			VFXManager.add_camera_trauma(0.30)
			if detonate_callback.is_valid():
				var cb: Callable = detonate_callback
				detonate_callback = Callable()
				cb.call()

		if age >= TOTAL_DUR:
			PoolManager.release_node(self)
			return
		queue_redraw()

	func _draw_curved_brush_leg(leg_idx: int, max_u: float, max_half_w: float, col: Color, steps: int = 12) -> void:
		if col.a <= 0.005 or max_u <= 0.02:
			return
		var segs: int = maxi(steps, 4)
		for i: int in range(segs):
			var u0: float = max_u * (float(i) / float(segs))
			var u1: float = max_u * (float(i + 1) / float(segs))
			var pt0: Vector2 = _eval_leg_point(leg_idx, u0)
			var pt1: Vector2 = _eval_leg_point(leg_idx, u1)
			var d0: Vector2 = _eval_leg_tangent(leg_idx, u0)
			var d1: Vector2 = _eval_leg_tangent(leg_idx, u1)
			var n0: Vector2 = Vector2(-d0.y, d0.x)
			var n1: Vector2 = Vector2(-d1.y, d1.x)
			# 两端尖锐如毛笔收锋，中段饱满凌厉
			var w0: float = max_half_w * (0.14 + 0.86 * sin(clampf(u0 / maxf(max_u, 0.01), 0.0, 1.0) * PI))
			var w1: float = max_half_w * (0.14 + 0.86 * sin(clampf(u1 / maxf(max_u, 0.01), 0.0, 1.0) * PI))
			var quad: PackedVector2Array = PackedVector2Array([
				pt0 + n0 * w0,
				pt1 + n1 * w1,
				pt1 - n1 * w1,
				pt0 - n0 * w0,
			])
			draw_colored_polygon(quad, col)

	## 生成光滑有机蝴蝶翅瓣的凸弧多边形点列（100% 流畅圆润无折角，零纸飞机感）。
	func _build_smooth_wing_lobe(p_root: Vector2, p_tip: Vector2, bulge_left: float, bulge_right: float, steps: int = 8) -> PackedVector2Array:
		var seg: Vector2 = p_tip - p_root
		var dist: float = maxf(seg.length(), 1.0)
		var dir: Vector2 = seg / dist
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var pts: PackedVector2Array = PackedVector2Array()
		# 左半弧：从翅根圆润鼓出到翅尖
		for i: int in range(steps + 1):
			var u: float = float(i) / float(steps)
			var arch: float = sin(u * PI) * pow(maxf(u, 0.05), 0.35)
			pts.append(p_root + dir * (dist * u) + perp * (bulge_left * arch))
		# 右半弧：从翅尖圆润收回到翅根
		for j: int in range(steps - 1, 0, -1):
			var u2: float = float(j) / float(steps)
			var arch2: float = sin(u2 * PI) * pow(maxf(u2, 0.05), 0.42)
			pts.append(p_root + dir * (dist * u2) - perp * (bulge_right * arch2))
		return pts

	func _draw_swallowtail_butterfly(pos: Vector2, heading: float, sz: float, flap: float, alpha: float, mint_accent: bool) -> void:
		if alpha <= 0.02 or sz <= 2.0:
			return
		draw_set_transform(pos, heading, Vector2(1.0, clampf(flap, 0.28, 1.0)))
		var ink_col: Color = Color(0.06, 0.01, 0.12, 0.92 * alpha)
		var glow_col: Color = Color(0.45, 1.55, 1.50, 0.22 * alpha) if mint_accent else Color(1.26, 0.48, 1.72, 0.22 * alpha)
		var outer_col: Color = Color(0.38, 1.46, 1.42, 0.88 * alpha) if mint_accent else Color(1.14, 0.44, 1.66, 0.88 * alpha)
		var inner_col: Color = Color(1.48, 0.64, 1.78, 0.86 * alpha) if mint_accent else Color(0.54, 1.62, 1.54, 0.84 * alpha)
		var tip_spot: Color = Color(1.78, 1.66, 1.94, 0.92 * alpha)
		draw_circle(Vector2.ZERO, sz * 0.78, glow_col)
		for side: float in [-1.0, 1.0]:
			# 1. 圆润流线型前翅（有机泪滴弧面，无任何硬角）
			var fw_tip: Vector2 = Vector2(sz * 0.72, side * sz * 0.92)
			var fw: PackedVector2Array = _build_smooth_wing_lobe(
				Vector2(sz * 0.08, 0.0),
				fw_tip,
				sz * 0.46 if side > 0.0 else sz * 0.26,
				sz * 0.26 if side > 0.0 else sz * 0.46,
				7
			)
			draw_colored_polygon(fw, outer_col)
			var fw_closed: PackedVector2Array = fw.duplicate()
			fw_closed.append(fw[0])
			draw_polyline(fw_closed, ink_col, maxf(sz * 0.055, 1.5), true)
			# 前翅内渐变斑纹
			var fw_in: PackedVector2Array = _build_smooth_wing_lobe(
				Vector2(sz * 0.12, side * sz * 0.08),
				Vector2(sz * 0.56, side * sz * 0.72),
				sz * 0.28 if side > 0.0 else sz * 0.16,
				sz * 0.16 if side > 0.0 else sz * 0.28,
				6
			)
			draw_colored_polygon(fw_in, inner_col)
			# 2. 柔美圆润后翅 + 纤细燕尾飘尖
			var hw_tip: Vector2 = Vector2(-sz * 0.78, side * sz * 0.62)
			var hw: PackedVector2Array = _build_smooth_wing_lobe(
				Vector2(-sz * 0.06, 0.0),
				hw_tip,
				sz * 0.24 if side > 0.0 else sz * 0.34,
				sz * 0.34 if side > 0.0 else sz * 0.24,
				6
			)
			draw_colored_polygon(hw, outer_col)
			var hw_closed: PackedVector2Array = hw.duplicate()
			hw_closed.append(hw[0])
			draw_polyline(hw_closed, ink_col, maxf(sz * 0.048, 1.3), true)
			# 燕尾细尖
			draw_line(hw_tip * 0.88, hw_tip * 1.16 + Vector2(-sz * 0.12, 0.0), ink_col, 1.8, true)
			# 翅缘星点
			draw_circle(Vector2(sz * 0.48, side * sz * 0.58), sz * 0.10, tip_spot)
			draw_circle(Vector2(-sz * 0.44, side * sz * 0.36), sz * 0.075, tip_spot)
		# 优雅修长蝶身与弧形触须
		draw_line(Vector2(-sz * 0.44, 0.0), Vector2(sz * 0.44, 0.0), ink_col, maxf(sz * 0.085, 2.0), true)
		draw_line(Vector2(sz * 0.40, 0.0), Vector2(sz * 0.72, -sz * 0.22), tip_spot, 1.4, true)
		draw_line(Vector2(sz * 0.40, 0.0), Vector2(sz * 0.72, sz * 0.22), tip_spot, 1.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## 返回第 3 幕收刃定格与巨型蝶翼实时锚点（随蝴蝶忍走位紧贴角色本体）。
	func get_finisher_anchor_local() -> Vector2:
		if follow_target != null and is_instance_valid(follow_target):
			return follow_target.global_position - global_position
		return Vector2.ZERO

	## 在蝴蝶忍身后展开巨型柔美流线型紫青燕尾蝶光翼（仿照蝴蝶忍羽织的圆弧蝶翼与荧光斑点）
	func _draw_giant_butterfly_wing_halo(open_frac: float, alpha: float, anchor_center: Vector2 = Vector2.ZERO) -> void:
		if alpha <= 0.02 or open_frac <= 0.02:
			return
		var span: float = lerpf(78.0, 320.0, open_frac)
		var lift: float = lerpf(0.62, 1.0, open_frac)
		var base_c: Vector2 = anchor_center + Vector2(0.0, -4.0)
		for sx: float in [-1.0, 1.0]:
			# 1. 巨型流线圆润上蝶翼（顶部高弧优雅隆起，底部轻柔贴合下翼，真实凤蝶比例！）
			var up_root: Vector2 = base_c + Vector2(sx * 14.0, -4.0)
			var up_tip: Vector2 = base_c + Vector2(sx * span * 1.00, -span * 0.44 * lift)
			var up_poly: PackedVector2Array = _build_smooth_wing_lobe(
				up_root,
				up_tip,
				span * 0.24 if sx > 0.0 else span * 0.44,
				span * 0.44 if sx > 0.0 else span * 0.24,
				12
			)
			draw_colored_polygon(up_poly, Color(0.64, 0.20, 1.16, 0.20 * alpha))
			# 内层薄荷青羽织晕染渐层
			var up_in: PackedVector2Array = _build_smooth_wing_lobe(
				up_root + Vector2(sx * 10.0, -2.0),
				up_root.lerp(up_tip, 0.78),
				span * 0.16 if sx > 0.0 else span * 0.30,
				span * 0.30 if sx > 0.0 else span * 0.16,
				10
			)
			draw_colored_polygon(up_in, Color(0.36, 1.38, 1.34, 0.16 * alpha))
			# 外缘暗墨 + 紫藤柔光双层描边
			var up_closed: PackedVector2Array = up_poly.duplicate()
			up_closed.append(up_poly[0])
			draw_polyline(up_closed, Color(0.06, 0.02, 0.14, 0.52 * alpha), 5.5, true)
			draw_polyline(up_closed, Color(1.48, 0.74, 1.88, 0.64 * alpha), 2.6, true)

			# 2. 巨型流线圆润下燕尾翼（下缘丰满圆润垂坠）
			var lo_root: Vector2 = base_c + Vector2(sx * 14.0, 10.0)
			var lo_tip: Vector2 = base_c + Vector2(sx * span * 0.72, span * 0.56 * lift)
			var lo_poly: PackedVector2Array = _build_smooth_wing_lobe(
				lo_root,
				lo_tip,
				span * 0.34 if sx > 0.0 else span * 0.20,
				span * 0.20 if sx > 0.0 else span * 0.34,
				10
			)
			draw_colored_polygon(lo_poly, Color(0.76, 0.24, 1.22, 0.17 * alpha))
			var lo_in: PackedVector2Array = _build_smooth_wing_lobe(
				lo_root + Vector2(sx * 8.0, 4.0),
				lo_root.lerp(lo_tip, 0.74),
				span * 0.22 if sx > 0.0 else span * 0.13,
				span * 0.13 if sx > 0.0 else span * 0.22,
				8
			)
			draw_colored_polygon(lo_in, Color(1.36, 0.56, 1.62, 0.14 * alpha))
			var lo_closed: PackedVector2Array = lo_poly.duplicate()
			lo_closed.append(lo_poly[0])
			draw_polyline(lo_closed, Color(0.06, 0.02, 0.14, 0.46 * alpha), 4.5, true)
			draw_polyline(lo_closed, Color(0.48, 1.58, 1.52, 0.54 * alpha), 2.2, true)

			# 3. 优雅的弧形翼脉与蝴蝶忍羽织风荧光圆斑
			for vi: int in range(3):
				var vfrac: float = lerpf(0.54, 0.86, float(vi) / 2.0)
				var v_ang_off: float = lerpf(-0.18, 0.20, float(vi) / 2.0) * sx
				var v_vec: Vector2 = (up_tip - up_root).rotated(v_ang_off) * vfrac
				draw_line(up_root, up_root + v_vec, Color(1.52, 1.18, 1.88, 0.36 * alpha), 1.6, true)
			# 翼缘标志性薄荷青 / 樱粉圆点花纹
			draw_circle(up_root + Vector2(sx * span * 0.72, -span * 0.36 * lift), 11.5 * open_frac, Color(0.54, 1.72, 1.66, 0.62 * alpha))
			draw_circle(up_root + Vector2(sx * span * 0.56, -span * 0.14 * lift), 8.0 * open_frac, Color(1.66, 0.88, 1.86, 0.56 * alpha))
			draw_circle(lo_root + Vector2(sx * span * 0.48, span * 0.36 * lift), 9.0 * open_frac, Color(1.68, 0.82, 1.58, 0.56 * alpha))

	func _draw_wisteria_seal(pos: Vector2, rot: float, sc: float, pulse: float, alpha: float) -> void:
		if alpha <= 0.02:
			return
		var r: float = (30.0 + 5.5 * pulse) * sc
		draw_circle(pos, r * 0.78, Color(0.48, 0.14, 0.82, 0.20 * alpha))
		# 6 瓣丰盈紫藤花徽记（取代死板单环）
		for k: int in range(6):
			var a: float = rot + float(k) * (TAU / 6.0)
			var dir: Vector2 = Vector2.from_angle(a)
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			var petal: PackedVector2Array = PackedVector2Array([
				pos + dir * (r * 0.18),
				pos + dir * (r * 0.62) + perp * (r * 0.24),
				pos + dir * (r * 1.08),
				pos + dir * (r * 0.62) - perp * (r * 0.24),
			])
			draw_colored_polygon(petal, Color(1.26, 0.48, 1.72, 0.68 * alpha) if (k % 2 == 0) else Color(0.46, 1.52, 1.46, 0.54 * alpha))
		# 两段对称水墨残月弧
		draw_arc(pos, r * 1.12, rot, rot + PI * 0.68, 18, Color(1.48, 0.72, 1.86, 0.80 * alpha), 2.4, true)
		draw_arc(pos, r * 1.12, rot + PI, rot + PI * 1.68, 18, Color(0.50, 1.62, 1.54, 0.76 * alpha), 2.2, true)
		draw_circle(pos, 5.0 * sc, Color(1.78, 1.62, 1.92, 0.90 * alpha))

	## 绘制高辨识度真实蝴蝶忍日轮刀（附暗墨描边背影 + 紫藤/薄荷双色柔光，绝不隐没于任何战场或剑气之中）
	func _draw_hero_katana(
		world_local_pos: Vector2,
		ang: float,
		blade_len: float,
		scale_y: float,
		pivot_ratio_x: float,
		alpha: float,
		with_aura: bool
	) -> void:
		var tex: Texture2D = _ensure_katana_texture()
		if tex == null or alpha <= 0.01:
			return
		var blade_h: float = blade_len * (180.0 / 640.0)
		var dst: Rect2 = Rect2(-blade_len * pivot_ratio_x, -blade_h * 0.5, blade_len, blade_h)
		if with_aura:
			# 1. 紫藤外发光层
			draw_set_transform(world_local_pos, ang, Vector2(1.03, scale_y * 1.38))
			draw_texture_rect(tex, dst, false, Color(1.36, 0.52, 1.80, 0.34 * alpha))
			# 2. 暗墨硬朗描边底衬（把纤细银紫刀身与蝶翼护手从任何背景/剑气中立体托出！）
			draw_set_transform(world_local_pos + Vector2(0.0, 3.0), ang, Vector2(1.015, scale_y * 1.18))
			draw_texture_rect(tex, dst, false, Color(0.04, 0.01, 0.09, 0.78 * alpha))
		# 3. 真实清晰高清日轮刀本体
		draw_set_transform(world_local_pos, ang, Vector2(1.0, scale_y))
		draw_texture_rect(tex, dst, false, Color(1.14, 1.12, 1.18, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_katana_ghost(world_local_pos: Vector2, ang: float, blade_len: float, scale_y: float, pivot_ratio_x: float, tint: Color) -> void:
		var tex: Texture2D = _ensure_katana_texture()
		if tex == null or tint.a <= 0.01:
			return
		var blade_h: float = blade_len * (180.0 / 640.0)
		draw_set_transform(world_local_pos, ang, Vector2(1.0, scale_y))
		draw_texture_rect(tex, Rect2(-blade_len * pivot_ratio_x, -blade_h * 0.5, blade_len, blade_h), false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _resolve_seal_local_pos(entry: Dictionary) -> Vector2:
		var wr: Variant = entry.get("ref", null)
		if wr is WeakRef:
			var obj: Variant = (wr as WeakRef).get_ref()
			if obj is Node2D and is_instance_valid(obj):
				var p_local: Vector2 = (obj as Node2D).global_position - global_position
				entry["fallback_local"] = p_local
				return p_local
		return entry["fallback_local"] as Vector2

	func _draw() -> void:
		var op: float = VFXManager.player_vfx_opacity
		var in_zigzag: bool = age < ZIGZAG_DUR
		var det_t: float = clampf((age - ZIGZAG_DUR) / DETONATE_DUR, 0.0, 1.0)
		# 引爆后 0.34s 内将 Z 字轨迹迅速碎散消融，让第 3 幕画面干净聚焦在巨型蝶翼 + 日轮刀收刃 + 紫藤花毒爆！
		var trail_fade: float = 1.0 if in_zigzag else (1.0 - clampf(det_t / 0.34, 0.0, 1.0))

		# 1. 中心暗紫夜幕微光场
		var stage_alpha: float = (clampf(age / 0.12, 0.0, 1.0) if in_zigzag else (1.0 - det_t)) * op
		if stage_alpha > 0.02:
			draw_circle(Vector2.ZERO, 470.0, Color(0.14, 0.03, 0.24, 0.16 * stage_alpha))

		# 2. 六段弧形墨韵「百足蛇腹」Z 字极速穿刺轨迹 + 真实 550px 高清日轮刀突刺
		if trail_fade > 0.02:
			var tf: float = trail_fade * op
			for leg_i: int in range(LEG_COUNT):
				var leg_start_t: float = float(leg_i) * LEG_DUR
				if age < leg_start_t:
					break
				var leg_p: float = clampf((age - leg_start_t) / LEG_DUR, 0.0, 1.0)
				var leg_eased: float = 1.0 - pow(1.0 - leg_p, 2.4)
				var leg_age_after: float = maxf(age - (leg_start_t + LEG_DUR), 0.0)
				var leg_local_fade: float = clampf(1.0 - leg_age_after * 0.65, 0.28, 1.0) * tf
				var w_mult: float = 1.15 if leg_p < 1.0 else lerpf(0.92, 0.42, clampf(leg_age_after / 0.55, 0.0, 1.0))

				# 浮世绘黑墨底笔 + 紫藤辉光弧带 + 薄荷青灵动双丝 + 细银芯
				_draw_curved_brush_leg(leg_i, leg_eased, 16.0 * w_mult, Color(0.06, 0.01, 0.14, 0.72 * leg_local_fade), 12)
				_draw_curved_brush_leg(leg_i, leg_eased, 9.6 * w_mult, Color(1.22, 0.42, 1.68, 0.62 * leg_local_fade), 12)
				# 轻盈薄荷青双缠绕蝶气丝线
				var w_pts: PackedVector2Array = PackedVector2Array()
				var w_segs: int = 14
				for ws: int in range(w_segs + 1):
					var wu: float = leg_eased * (float(ws) / float(w_segs))
					var wpt: Vector2 = _eval_leg_point(leg_i, wu)
					var wdir: Vector2 = _eval_leg_tangent(leg_i, wu)
					var wperp: Vector2 = Vector2(-wdir.y, wdir.x)
					var env: float = sin((float(ws) / float(w_segs)) * PI)
					w_pts.append(wpt + wperp * (sin(wu * PI * 3.0 + float(leg_i) * 1.5) * 20.0 * env))
				draw_polyline(w_pts, Color(0.42, 1.56, 1.48, 0.68 * leg_local_fade), 2.5 * w_mult, true)
				_draw_curved_brush_leg(leg_i, leg_eased, 2.4 * w_mult, Color(1.74, 1.62, 1.88, 0.78 * leg_local_fade), 10)

				# 折返点踏碎地面冲击星芒（无硬圆套圈，改用锐利水墨残弧 + 辐射星芒）
				if leg_i > 0:
					var pivot_t: float = clampf((age - leg_start_t) / 0.38, 0.0, 1.0)
					if pivot_t < 1.0:
						var p0: Vector2 = local_waypoints[leg_i]
						var pfade: float = (1.0 - pivot_t * pivot_t) * op
						var pr: float = lerpf(16.0, 68.0, 1.0 - pow(1.0 - pivot_t, 2.4))
						draw_arc(p0, pr, float(leg_i) * 1.1, float(leg_i) * 1.1 + PI * 1.15, 18, Color(1.36, 0.54, 1.78, 0.76 * pfade), lerpf(4.0, 1.0, pivot_t), true)
						draw_arc(p0, pr * 0.68, float(leg_i) * 1.1 + PI, float(leg_i) * 1.1 + PI * 2.10, 16, Color(0.44, 1.60, 1.52, 0.72 * pfade), 2.2, true)
						for rk: int in range(6):
							var ra: float = float(rk) * (TAU / 6.0) + float(leg_i) * 0.62
							var rd: Vector2 = Vector2.from_angle(ra)
							draw_line(p0 + rd * (pr * 0.25), p0 + rd * (pr * 1.15), Color(1.62, 1.18, 1.84, 0.74 * pfade), 2.2, true)

				# 当前激活折线段：550px 超清晰真实蝴蝶忍日轮刀疾驰突刺！
				if in_zigzag and leg_p < 1.0:
					var cur_tip: Vector2 = _eval_leg_point(leg_i, leg_eased)
					var cur_dir: Vector2 = _eval_leg_tangent(leg_i, leg_eased)
					var cur_perp: Vector2 = Vector2(-cur_dir.y, cur_dir.x)
					var seg_ang: float = cur_dir.angle()
					var blade_len: float = 550.0
					var blade_sy: float = 1.24
					# 2 层紫藤/薄荷青高速拖影刀
					for g_i: int in range(2, 0, -1):
						var g_pos: Vector2 = cur_tip - cur_dir * (float(g_i) * 62.0)
						var g_col: Color = Color(1.36, 0.48, 1.78, (0.46 - float(g_i) * 0.14) * op) if g_i == 2 else Color(0.44, 1.62, 1.54, 0.42 * op)
						_draw_katana_ghost(g_pos, seg_ang, blade_len, blade_sy, 0.94, g_col)
					_draw_hero_katana(cur_tip, seg_ang, blade_len, blade_sy, 0.94, 1.0, true)
					# 针锋刺刃尖端瞬爆菱形星芒
					var tip_flare: float = 68.0 * (0.65 + 0.55 * sin(leg_p * PI))
					draw_line(cur_tip - cur_dir * (tip_flare * 0.40), cur_tip + cur_dir * (tip_flare * 1.25), Color(1.85, 1.74, 1.94, 0.90 * op), 4.0, true)
					draw_line(cur_tip - cur_perp * (tip_flare * 0.52), cur_tip + cur_perp * (tip_flare * 0.52), Color(0.50, 1.70, 1.62, 0.86 * op), 2.6, true)
					draw_circle(cur_tip, 10.0, Color(1.86, 1.80, 1.94, 0.90 * op))

		# 3. 紫藤花毒印（蓄毒旋转 → 0.60s 丰盈紫藤花团爆裂，克制半径无杂乱雷达套圈！）
		for se: Dictionary in seal_entries:
			var sp: Vector2 = _resolve_seal_local_pos(se)
			var u_t: float = float(se["unlock_time"])
			var sc: float = float(se["scale"])
			var r_seed: float = float(se["rot_seed"])
			if in_zigzag:
				if age < u_t:
					continue
				var s_enter: float = clampf((age - u_t) / 0.14, 0.0, 1.0)
				var pulse: float = 0.5 + 0.5 * sin(age * 20.0 + r_seed)
				_draw_wisteria_seal(sp, r_seed + age * 2.2, sc * lerpf(1.40, 1.0, s_enter), pulse, s_enter * op)
			elif det_t < 0.72:
				var bt: float = clampf(det_t / 0.72, 0.0, 1.0)
				var be: float = 1.0 - pow(1.0 - bt, 2.8)
				var bf: float = (1.0 - bt * bt) * op
				var exp_r: float = lerpf(24.0, 96.0 * sc, be)
				# 柔和丰盈紫藤花毒雾团（双层紫粉柔雾，取代空洞大圆圈）
				draw_circle(sp, exp_r * 0.95, Color(0.62, 0.16, 1.04, 0.24 * bf))
				draw_circle(sp, exp_r * 0.52, Color(1.36, 0.52, 1.78, 0.28 * bf))
				# 两段残月水墨冲击弧（保留动感又绝不形成机械网格套圈）
				draw_arc(sp, exp_r, r_seed + bt * 1.4, r_seed + bt * 1.4 + PI * 0.82, 18, Color(1.46, 0.62, 1.84, 0.82 * bf), lerpf(5.8, 1.2, bt), true)
				draw_arc(sp, exp_r * 0.78, r_seed + PI - bt * 1.8, r_seed + PI * 1.82 - bt * 1.8, 16, Color(0.46, 1.62, 1.54, 0.76 * bf), lerpf(3.6, 0.9, bt), true)
				# 6 片大瓣紫藤花炸裂飞散
				for fk: int in range(6):
					var fa: float = r_seed + float(fk) * (TAU / 6.0) + bt * 0.55
					var fd: Vector2 = Vector2.from_angle(fa)
					var fp: Vector2 = Vector2(-fd.y, fd.x)
					var f_center: Vector2 = sp + fd * (exp_r * 0.72)
					var psz: float = lerpf(18.0, 6.0, bt) * sc
					var pquad: PackedVector2Array = PackedVector2Array([
						f_center + fd * psz,
						f_center + fp * (psz * 0.54),
						f_center - fd * (psz * 0.72),
						f_center - fp * (psz * 0.54),
					])
					draw_colored_polygon(pquad, Color(1.38, 0.54, 1.80, 0.86 * bf) if (fk % 2 == 0) else Color(1.56, 0.62, 1.42, 0.82 * bf))
				# 每朵毒爆中翩然飞出 1 只高辨识度紫青小蝶
				var b_ang: float = r_seed + 0.65
				var bpos: Vector2 = sp + Vector2.from_angle(b_ang) * (exp_r * 0.75) + Vector2(0.0, -bt * 44.0)
				var bflap: float = 0.30 + 0.70 * absf(sin(age * 18.0 + r_seed))
				_draw_swallowtail_butterfly(bpos, b_ang, 20.0 * sc, bflap, bf, int(r_seed * 10.0) % 2 == 0)

		# 4. 第 3 幕高潮名场面：巨型半透明燕尾蝶光翼展开 + 紫藤花瓣雨 + 620px 真实日轮刀霸气斜举收刃（锚定实时主角位置）！
		if not in_zigzag:
			var hero_anchor: Vector2 = get_finisher_anchor_local()
			var halo_open: float = 1.0 - pow(1.0 - clampf(det_t / 0.22, 0.0, 1.0), 3.0)
			var halo_alpha: float = (1.0 - clampf((det_t - 0.58) / 0.42, 0.0, 1.0)) * op
			_draw_giant_butterfly_wing_halo(halo_open, halo_alpha, hero_anchor)

			var bloom_t: float = clampf(det_t / 0.68, 0.0, 1.0)
			if bloom_t < 1.0:
				var bloom_e: float = 1.0 - pow(1.0 - bloom_t, 2.8)
				var bloom_f: float = (1.0 - bloom_t * bloom_t) * op
				var grand_r: float = lerpf(64.0, 420.0, bloom_e)
				# 优雅残月双紫青风弧（非死板完整圆）
				draw_arc(hero_anchor, grand_r, -0.35 + bloom_t * 0.8, 1.85 + bloom_t * 0.8, 36, Color(1.42, 0.56, 1.82, 0.66 * bloom_f), lerpf(7.5, 1.6, bloom_t), true)
				draw_arc(hero_anchor, grand_r, PI - 0.35 + bloom_t * 0.8, PI + 1.85 + bloom_t * 0.8, 36, Color(0.46, 1.62, 1.54, 0.60 * bloom_f), lerpf(6.0, 1.4, bloom_t), true)
				for pet: Dictionary in petals:
					var ppos: Vector2 = hero_anchor + (pet["origin"] as Vector2) + (pet["vel"] as Vector2) * (bloom_e * 0.72) + Vector2(0.0, bloom_t * 42.0)
					var psz: float = float(pet["size"]) * (1.0 - bloom_t * 0.42)
					var prot: float = float(pet["rot"]) + float(pet["spin"]) * (age - ZIGZAG_DUR)
					var pdir: Vector2 = Vector2.from_angle(prot)
					var pperp: Vector2 = Vector2(-pdir.y, pdir.x)
					var ppoly: PackedVector2Array = PackedVector2Array([
						ppos + pdir * psz,
						ppos + pperp * (psz * 0.52),
						ppos - pdir * (psz * 0.76),
						ppos - pperp * (psz * 0.52),
					])
					var tone: int = int(pet["tone"])
					var pcol: Color = Color(1.42, 0.62, 1.84, 0.90 * bloom_f) if tone == 0 else (Color(1.58, 0.58, 1.38, 0.86 * bloom_f) if tone == 1 else Color(0.50, 1.64, 1.56, 0.84 * bloom_f))
					draw_colored_polygon(ppoly, pcol)

			# 收刃定格：610px 超清晰高清蝴蝶忍日轮刀紧随主角斜举于右上方（与波奇大吉他同等级主角视觉份量！）
			var pose_enter: float = clampf(det_t / 0.14, 0.0, 1.0)
			var pose_e: float = 1.0 - pow(1.0 - pose_enter, 3.0)
			var pose_alpha: float = 1.0 - clampf((det_t - 0.68) / 0.32, 0.0, 1.0)
			if pose_alpha > 0.01:
				var pose_ang: float = lerpf(-1.05, -0.62, pose_e)
				var blade_anchor: Vector2 = hero_anchor + Vector2(36.0, 14.0) + Vector2(0.0, -10.0 * sin(det_t * PI))
				var pose_len: float = 610.0
				var pose_sy: float = 1.32
				_draw_hero_katana(blade_anchor, pose_ang, pose_len, pose_sy, 0.11, pose_alpha, true)
				# 蝶翼刀镡与针锋刀尖绽放清冷星芒
				var bdir: Vector2 = Vector2.from_angle(pose_ang)
				var bperp: Vector2 = Vector2(-bdir.y, bdir.x)
				var tsuba_pt: Vector2 = blade_anchor + bdir * (pose_len * 0.065)
				var tip_pt: Vector2 = blade_anchor + bdir * (pose_len * 0.86)
				var glint_s: float = sin(clampf(det_t / 0.58, 0.0, 1.0) * PI)
				if glint_s > 0.04:
					var gr: float = 62.0 * glint_s
					draw_line(tsuba_pt - Vector2(gr, 0.0), tsuba_pt + Vector2(gr, 0.0), Color(0.54, 1.78, 1.68, 0.92 * glint_s * op), 3.4, true)
					draw_line(tsuba_pt - Vector2(0.0, gr * 0.88), tsuba_pt + Vector2(0.0, gr * 0.88), Color(1.62, 0.88, 1.88, 0.88 * glint_s * op), 2.8, true)
					draw_line(tip_pt - bdir * (gr * 1.15), tip_pt + bdir * (gr * 1.15), Color(1.88, 1.80, 1.96, 0.94 * glint_s * op), 3.6, true)
					draw_line(tip_pt - bperp * (gr * 0.72), tip_pt + bperp * (gr * 0.72), Color(1.48, 0.64, 1.86, 0.88 * glint_s * op), 2.6, true)

		# 5. 漫天优雅大翼燕尾蝶（贯穿全三幕，自带纤细荧光磷粉尾迹）
		for bf_item: Dictionary in butterflies:
			var st: float = float(bf_item["spawn_time"])
			if age < st:
				continue
			var b_age: float = age - st
			var b_t: float = clampf(b_age / 1.12, 0.0, 1.0)
			if b_t >= 1.0:
				continue
			var b_fade: float = clampf(b_age / 0.08, 0.0, 1.0) * (1.0 - pow(b_t, 2.2)) * op
			var vel: Vector2 = bf_item["vel"] as Vector2
			var wobble: Vector2 = Vector2(sin(age * 6.0 + float(bf_item["phase"])) * 16.0, cos(age * 4.8 + float(bf_item["phase"])) * 14.0)
			var cur_prog: float = 1.0 - pow(1.0 - b_t, 1.75)
			var bpos: Vector2 = (bf_item["origin"] as Vector2) + vel * cur_prog * 0.94 + wobble
			# 细柔磷粉尾迹
			var prev_prog: float = 1.0 - pow(1.0 - maxf(b_t - 0.14, 0.0), 1.75)
			var tail_pos: Vector2 = (bf_item["origin"] as Vector2) + vel * prev_prog * 0.94 + wobble * 0.6
			var mint_a: bool = bool(bf_item["mint_accent"])
			draw_line(tail_pos, bpos, Color(0.46, 1.56, 1.50, 0.34 * b_fade) if mint_a else Color(1.32, 0.56, 1.76, 0.34 * b_fade), 2.2, true)
			var flap: float = 0.28 + 0.72 * absf(sin(age * float(bf_item["flap_spd"]) + float(bf_item["phase"])))
			var bsz: float = float(bf_item["size"]) * (1.0 - b_t * 0.24)
			_draw_swallowtail_butterfly(bpos, float(bf_item["heading"]), bsz, flap, b_fade, mint_a)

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
		# 实心黑金吉他保持 430px 优雅构图（绝不裁切 1080p），外层半透明樱粉金音浪精准延展至满命中半径 sweep_radius (580px)！
		var guitar_len: float = clampf(sweep_radius * 0.74, 380.0, 430.0)
		var fan_outer: float = sweep_radius * 1.00
		var fan_inner: float = sweep_radius * 0.28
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
var _active_external_vfx: Array[WeakRef] = []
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

## 注册非 PoolManager 托管的大招独立演出节点，确保 VFXManager.reset() 时统一取消回调并安全销毁。
func register_external_vfx(vfx_node: Node) -> void:
	if vfx_node == null or not is_instance_valid(vfx_node):
		return
	_active_external_vfx.append(weakref(vfx_node))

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

## 从对象池生成觉醒奥义全屏《次元万剑斩裂阵》+ 空间冲击波与色差脉冲（保留供旧测试兼容）。
func spawn_ultimate_slash_storm(origin: Vector2, radius_px: float = 680.0) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_STORM)
	if node is _DimensionSlashStormNode:
		(node as _DimensionSlashStormNode).activate(origin, radius_px, _spread_rng.randi())
	trigger_screen_shockwave(origin, 0.068, 0.44, Color(1.95, 1.55, 0.32, 1.0))
	trigger_chromatic_pulse(0.020, 0.24)
	trigger_screen_flash(0.28, 0.14, Color(0.92, 0.98, 1.0, 1.0))
	return node

## 从对象池生成蝴蝶忍专属奥义《虫之呼吸 · 蜈蚣之舞「百足蛇腹」》（6 段 Z 字日轮刀连刺 + 振翅毒蝶 + 紫藤花毒印延迟同爆）。
func spawn_ultimate_centipede_dance(
	origin: Vector2,
	world_waypoints: Array[Vector2],
	marked_targets: Array[Node2D],
	follow_target: Node2D = null,
	on_detonate: Callable = Callable()
) -> Node:
	_ensure_pools_registered()
	var node: Node = PoolManager.acquire(_KEY_ULT_CENTIPEDE)
	if node is _ShinobuCentipedeDanceNode:
		(node as _ShinobuCentipedeDanceNode).activate(origin, world_waypoints, marked_targets, follow_target, on_detonate, _spread_rng.randi())
	trigger_chromatic_pulse(0.015, 0.18)
	trigger_screen_flash(0.14, 0.09, Color(0.92, 0.80, 1.0, 1.0))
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
	for wr: WeakRef in _active_external_vfx:
		var ext_obj: Variant = wr.get_ref()
		if ext_obj is Node and is_instance_valid(ext_obj):
			var ext_node: Node = ext_obj as Node
			if ext_node.has_method(&"cancel_and_free"):
				ext_node.call(&"cancel_and_free")
			else:
				ext_node.queue_free()
	_active_external_vfx.clear()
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
		_KEY_ULT_CENTIPEDE,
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
		_KEY_ULT_CENTIPEDE,
		func() -> Node: return _ShinobuCentipedeDanceNode.new(),
		_MAX_ULT_CENTIPEDES,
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

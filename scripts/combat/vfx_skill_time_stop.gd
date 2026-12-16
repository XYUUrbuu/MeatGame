class_name SkillTimeStopEntity
extends Node2D
## 《时间差不多咯》（S13_TIME_ALMOST_UP）全场敌方时停领域 + 黄金怀表表盘 + 复流时崩斩杀技能实体：
## - 发动瞬间调用 TimeManager.request_hostile_time_stop(duration)，冻结全屏敌军与敌方弹幕，主角与己方输出保持 100% 流畅自由行动；
## - 场景中展开巨型黄金怀表刻度盘、冻僵齿轮、全屏冷靛金时停滤镜与敌军脚下冰金时间枷锁印记，头顶弹出「时间差不多咯」全息卡面；
## - 时停结束瞬间表盘轰然碎裂，引爆全屏 580→820px 时崩冲击波，造成 68→210 范围爆发并重创 Boss 破防条，随后时间恢复流动。

const SOURCE_ID: StringName = &"S13_TIME_ALMOST_UP"
const SHATTER_TAIL_SEC: float = 0.42
const CARD_POP_DURATION_SEC: float = 1.15
const FREEZE_VULN_MULT: float = 1.35
const BOSS_STAGGER_DAMAGE: float = 55.0

signal time_stop_started(duration_sec: float, frozen_count: int)
signal time_resumed(world_pos: Vector2, shatter_hits: int)

var stop_duration_sec: float = 2.20
var shatter_radius_px: float = 580.0
var shatter_damage: float = 68.0
var crit_chance: float = 0.14

var _anchor_player: Node2D = null
var _card_tex: Texture2D = null
var _overlay_layer: CanvasLayer = null
var _overlay_tint: ColorRect = null
var _overlay_badge: Label = null
var _frozen_enemies: Array[EnemyBase] = []
var _elapsed: float = 0.0
var _started: bool = false
var _shattered: bool = false
var _tail_timer: float = 0.0
var _shatter_hit_count: int = 0
var _hand_angle_hour: float = -PI * 0.35
var _hand_angle_min: float = -PI * 0.50

func configure(
	p_player: Node2D,
	p_origin: Vector2,
	p_stop_duration: float,
	p_shatter_damage: float,
	p_shatter_radius: float = 580.0,
	p_crit_chance: float = 0.14
) -> void:
	_anchor_player = p_player
	global_position = p_origin
	stop_duration_sec = clampf(p_stop_duration, 1.0, 6.0)
	shatter_damage = maxf(p_shatter_damage, 20.0)
	shatter_radius_px = maxf(p_shatter_radius, 320.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 62
	_card_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 3, null, null)

func _ready() -> void:
	_build_screen_overlay()
	_activate_time_stop_once()
	queue_redraw()

func _exit_tree() -> void:
	# 防止场景切换或异常提前销毁导致敌方时停残留
	if _started and not _shattered:
		TimeManager.clear_hostile_time_stop()

func _build_screen_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 42
	add_child(_overlay_layer)

	_overlay_tint = ColorRect.new()
	_overlay_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_tint.color = Color(0.08, 0.14, 0.28, 0.19)
	_overlay_layer.add_child(_overlay_tint)

	_overlay_badge = Label.new()
	_overlay_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_overlay_badge.offset_left = -220.0
	_overlay_badge.offset_right = 220.0
	_overlay_badge.offset_top = 66.0
	_overlay_badge.offset_bottom = 104.0
	_overlay_badge.add_theme_font_size_override(&"font_size", 20)
	_overlay_badge.add_theme_color_override(&"font_color", Color(1.0, 0.90, 0.42, 1.0))
	_overlay_badge.add_theme_color_override(&"font_outline_color", Color(0.04, 0.06, 0.12, 0.95))
	_overlay_badge.add_theme_constant_override(&"outline_size", 5)
	_overlay_badge.text = "⏱ 时间差不多咯 · 全场时停 %.1fs" % stop_duration_sec
	_overlay_layer.add_child(_overlay_badge)

func _activate_time_stop_once() -> void:
	if _started:
		return
	_started = true
	TimeManager.request_hostile_time_stop(stop_duration_sec)
	_frozen_enemies.clear()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if node is EnemyBase and is_instance_valid(node) and (node as EnemyBase).is_alive():
				var eb: EnemyBase = node as EnemyBase
				_frozen_enemies.append(eb)
				eb.apply_vulnerability(FREEZE_VULN_MULT, stop_duration_sec + 1.5)
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -44.0),
			"时间差不多咯！",
			Color(1.36, 1.18, 0.34, 1.0),
			30
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			460.0,
			Color(2.15, 1.85, 0.42, 1.0),
			Color(0.32, 1.88, 2.25, 1.0),
			0.48
		)
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_ult_cutin", 0.10, -2.0, 0.04)
	time_stop_started.emit(stop_duration_sec, _frozen_enemies.size())

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_time_stop(dt)

## 按战斗逻辑时间推进时停领域倒计时与复流时崩爆发（实机与单元测试共用）；复流爆破当帧返回 true。
func step_time_stop(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	if not _started:
		_activate_time_stop_once()

	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position

	if _shattered:
		_tail_timer = maxf(_tail_timer - dt, 0.0)
		if _overlay_tint != null:
			var fade_u: float = clampf(_tail_timer / maxf(SHATTER_TAIL_SEC, 0.01), 0.0, 1.0)
			_overlay_tint.color = Color(0.95, 0.85, 0.38, 0.16 * fade_u)
		if _overlay_badge != null:
			_overlay_badge.visible = false
		queue_redraw()
		if _tail_timer <= 0.0001:
			queue_free()
		return false

	_elapsed += dt
	var remaining: float = maxf(stop_duration_sec - _elapsed, 0.0)
	# 在时停持续期内保持 TimeManager 同步，避免二倍速或单步测试出现提前解冻
	if remaining > 0.01:
		TimeManager.hostile_time_stop_remaining = maxf(TimeManager.hostile_time_stop_remaining, remaining)
	if _overlay_badge != null:
		_overlay_badge.text = "⏱ 时间差不多咯 · 全场时停 %.1fs" % remaining
	if _overlay_tint != null:
		var pulse_bg: float = 0.5 + 0.5 * sin(_elapsed * 7.5)
		_overlay_tint.color = Color(0.07, 0.13, 0.28, 0.16 + 0.05 * pulse_bg)

	# 最后 0.6s 分针震颤倒数加速，营造「滴答—复流！」临爆张力
	if remaining < 0.60:
		_hand_angle_min += dt * 11.5
		_hand_angle_hour += dt * 2.4

	queue_redraw()
	if _elapsed >= stop_duration_sec:
		_resume_and_shatter()
		return true
	return false

func is_shattered() -> bool:
	return _shattered

func get_frozen_enemy_count() -> int:
	return _frozen_enemies.size()

func get_shatter_hit_count() -> int:
	return _shatter_hit_count

func _resume_and_shatter() -> void:
	_shattered = true
	_tail_timer = SHATTER_TAIL_SEC
	TimeManager.clear_hostile_time_stop()

	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		shatter_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)

	var hits: int = 0
	var seen: Dictionary = {}
	var targets: Array[EnemyBase] = []
	for eb: EnemyBase in _frozen_enemies:
		if eb != null and is_instance_valid(eb) and eb.is_alive():
			seen[eb.get_instance_id()] = true
			targets.append(eb)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if node is EnemyBase and is_instance_valid(node) and (node as EnemyBase).is_alive():
				var eb2: EnemyBase = node as EnemyBase
				if not seen.has(eb2.get_instance_id()):
					seen[eb2.get_instance_id()] = true
					targets.append(eb2)

	for eb: EnemyBase in targets:
		var dist: float = global_position.distance_to(eb.global_position)
		if dist > shatter_radius_px + eb.get_hit_radius_px():
			continue
		if eb.stagger_enabled:
			eb.add_stagger_damage(BOSS_STAGGER_DAMAGE)
		DamagePipeline.process_damage(ctx, eb)
		hits += 1

	_shatter_hit_count = hits
	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -52.0),
			"时间恢复流动!",
			Color(1.42, 1.98, 2.25, 1.0),
			26
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			minf(shatter_radius_px * 0.85, 520.0),
			Color(2.25, 1.92, 0.36, 1.0),
			Color(0.36, 2.05, 2.35, 1.0),
			0.44
		)
		VFXManager.spawn_impact_cross_flare(
			global_position,
			Color(2.25, 1.88, 0.42, 1.0),
			1.65,
			true
		)
		VFXManager.add_camera_trauma(0.32)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.08, 2.0, 0.05)

	time_resumed.emit(global_position, _shatter_hit_count)
	queue_redraw()

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if _shattered:
		var u: float = clampf(_tail_timer / maxf(SHATTER_TAIL_SEC, 0.01), 0.0, 1.0)
		var inv: float = 1.0 - u
		var r_blast: float = minf(shatter_radius_px, 560.0) * (0.35 + 0.72 * inv)
		draw_arc(Vector2.ZERO, r_blast, 0.0, TAU, 64, Color(2.30, 1.92, 0.38, 0.92 * u * alpha_scale), 5.5 * u, true)
		draw_arc(Vector2.ZERO, r_blast * 0.74, 0.0, TAU, 56, Color(0.38, 2.05, 2.35, 0.85 * u * alpha_scale), 3.4 * u, true)
		for shard_i: int in range(12):
			var ang: float = float(shard_i) * (TAU / 12.0)
			var dv: Vector2 = Vector2.from_angle(ang)
			draw_line(dv * (r_blast * 0.55), dv * (r_blast * 1.06), Color(2.35, 2.05, 0.58, 0.75 * u * alpha_scale), 2.8 * u, true)
		return

	var intro_u: float = clampf(_elapsed / 0.24, 0.0, 1.0)
	var dial_r: float = lerpf(48.0, 265.0, 1.0 - pow(1.0 - intro_u, 2.4))
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 10.0)

	# 1. 巨型黄金×冰青怀表表盘（12 小时大刻度 + 60 精细刻度 + 震颤指针）
	draw_circle(Vector2.ZERO, dial_r, Color(0.06, 0.12, 0.26, 0.14 * alpha_scale))
	draw_arc(Vector2.ZERO, dial_r, 0.0, TAU, 72, Color(2.15, 1.82, 0.36, 0.86 * alpha_scale), 3.6, true)
	draw_arc(Vector2.ZERO, dial_r * 0.86, 0.0, TAU, 64, Color(0.38, 1.92, 2.25, 0.62 * alpha_scale), 2.0, true)
	draw_arc(Vector2.ZERO, dial_r * 0.48, 0.0, TAU, 48, Color(2.05, 1.72, 0.34, 0.45 * alpha_scale), 1.8, true)

	for h_i: int in range(12):
		var a: float = float(h_i) * (TAU / 12.0) - PI * 0.5
		var dv: Vector2 = Vector2.from_angle(a)
		var is_major: bool = (h_i % 3) == 0
		var inner_f: float = 0.78 if is_major else 0.85
		var tick_w: float = 3.4 if is_major else 2.0
		draw_line(dv * (dial_r * inner_f), dv * (dial_r * 0.97), Color(2.25, 1.94, 0.46, 0.90 * alpha_scale), tick_w, true)

	# 指针（冻结期间微微震颤，即将复流时高速旋转）
	var jitter: float = sin(_elapsed * 42.0) * 0.018
	var h_dir: Vector2 = Vector2.from_angle(_hand_angle_hour + jitter)
	var m_dir: Vector2 = Vector2.from_angle(_hand_angle_min - jitter * 1.4)
	draw_line(Vector2.ZERO, h_dir * (dial_r * 0.48), Color(2.25, 1.88, 0.36, 0.88 * alpha_scale), 4.2, true)
	draw_line(Vector2.ZERO, m_dir * (dial_r * 0.76), Color(0.45, 2.10, 2.35, 0.92 * alpha_scale), 2.8, true)

	# 2. 每个被冻结的敌人脚下绘制冰青×金时间枷锁六角星/圆环
	for eb: EnemyBase in _frozen_enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var lp: Vector2 = eb.global_position - global_position
		if lp.length() > shatter_radius_px + 60.0:
			continue
		var sr: float = eb.get_hit_radius_px() + 10.0
		draw_arc(lp, sr, 0.0, TAU, 20, Color(0.42, 2.05, 2.35, (0.72 + 0.18 * pulse) * alpha_scale), 2.2, true)
		draw_line(lp + Vector2(-sr * 0.55, 0.0), lp + Vector2(sr * 0.55, 0.0), Color(2.15, 1.82, 0.38, 0.72 * alpha_scale), 1.8, true)
		draw_line(lp + Vector2(0.0, -sr * 0.55), lp + Vector2(0.0, sr * 0.55), Color(2.15, 1.82, 0.38, 0.72 * alpha_scale), 1.8, true)

	# 3. 主角头顶经典「时间差不多咯」全息梗图卡面浮现（与下方文字零叠压）
	if _card_tex != null and _elapsed < CARD_POP_DURATION_SEC:
		var u_card: float = _elapsed / CARD_POP_DURATION_SEC
		var pop_scale: float = 1.0
		if u_card < 0.16:
			pop_scale = lerpf(0.35, 1.12, u_card / 0.16)
		elif u_card < 0.28:
			pop_scale = lerpf(1.12, 1.0, (u_card - 0.16) / 0.12)
		var card_alpha: float = 1.0 if u_card < 0.66 else clampf(1.0 - (u_card - 0.66) / 0.34, 0.0, 1.0)
		card_alpha *= 0.96 * alpha_scale
		var cw: float = 116.0 * pop_scale
		var ch: float = 60.0 * pop_scale
		var center_y: float = -108.0 - u_card * 14.0
		var rect: Rect2 = Rect2(-cw * 0.5, center_y - ch * 0.5, cw, ch)
		draw_rect(rect.grow(4.0), Color(0.05, 0.07, 0.13, 0.88 * card_alpha), true)
		draw_rect(rect.grow(2.2), Color(2.20, 1.86, 0.38, 0.96 * card_alpha), false, 2.4)
		draw_texture_rect(_card_tex, rect, false, Color(1.0, 1.0, 1.0, card_alpha))

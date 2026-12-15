class_name SkillOrbitalBeamEntity
extends Node2D
## 《天基卫星炮 · 需求核爆》（S08_ORBITAL_PPT_BEAM）贯穿苍穹卫星离子光柱实体：
## - 阶段 1（0.75s 卫星轨道锁定）：地面三重旋转瞄准环 + 四向收束瞄准括号 + 天顶垂直引导细激光；
## - 阶段 2（1.10s 贯穿全屏超级离子光柱）：从天顶直轰 1400px 超亮三层 HDR 离子柱 + 地面翻涌熔岩等离子池 + 上升电浆火花 + 4 段高频核爆（超高 Boss 破防失衡！）；
## - 阶段 3（0.35s 离子收束余烬）：光柱收束消散并保留炽热焦环。

const SOURCE_ID: StringName = &"S08_ORBITAL_PPT_BEAM"
const LOCK_DURATION_SEC: float = 0.75
const BEAM_DURATION_SEC: float = 1.10
const FADE_DURATION_SEC: float = 0.35
const BEAM_HIT_COUNT: int = 4
const BEAM_SKY_HEIGHT_PX: float = 1450.0
const SPARK_COUNT: int = 24

signal beam_fired(world_pos: Vector2)
signal beam_finished(world_pos: Vector2, total_hits: int, total_damage: float)

var beam_radius: float = 128.0
var damage_per_tick: float = 38.0
var crit_chance: float = 0.16
var track_target: Node2D = null

var _elapsed: float = 0.0
var _phase_state: int = 0 # 0=LOCK, 1=FIRING, 2=FADE
var _hits_dispatched: int = 0
var _total_hits: int = 0
var _total_damage: float = 0.0
var _sparks: Array[Vector4] = [] # (x_off, y_off, rise_speed, seed)

func configure(
	p_pos: Vector2,
	p_damage_per_tick: float,
	p_radius: float = 128.0,
	p_crit_chance: float = 0.16,
	p_track_target: Node2D = null
) -> void:
	global_position = p_pos
	damage_per_tick = maxf(p_damage_per_tick, 8.0)
	beam_radius = maxf(p_radius, 72.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	track_target = p_track_target
	z_index = 84

func _ready() -> void:
	_init_sparks()
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_ui_click", 0.08, 0.0, 0.04)
	queue_redraw()

func _init_sparks() -> void:
	_sparks.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 19.0 + global_position.y * 43.0) + 808
	for _i: int in range(SPARK_COUNT):
		_sparks.append(Vector4(
			rng.randf_range(-1.0, 1.0),
			rng.randf_range(0.0, 1.0),
			rng.randf_range(280.0, 620.0),
			rng.randf_range(0.0, TAU)
		))

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_beam(dt)

## 按战斗逻辑时间步长推进锁定、贯穿轰击与余热消散（实机与测试共用）；完全结束返回 true。
func step_beam(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_elapsed += dt

	if _phase_state == 0:
		# 锁定前半段温和追踪 Boss/高血目标，后半段钉死地面给视觉冲击
		if _elapsed < LOCK_DURATION_SEC * 0.65 and track_target != null and is_instance_valid(track_target):
			if not (track_target is EnemyBase) or (track_target as EnemyBase).is_alive():
				global_position = global_position.lerp(track_target.global_position, clampf(dt * 7.5, 0.0, 1.0))
		if _elapsed >= LOCK_DURATION_SEC:
			_enter_firing_phase()
	elif _phase_state == 1:
		var fire_t: float = _elapsed - LOCK_DURATION_SEC
		var expected_hits: int = mini(int(floorf((fire_t / BEAM_DURATION_SEC) * float(BEAM_HIT_COUNT))) + 1, BEAM_HIT_COUNT)
		while _hits_dispatched < expected_hits:
			_hits_dispatched += 1
			_deal_beam_tick()
		if fire_t >= BEAM_DURATION_SEC:
			_phase_state = 2
	else:
		if _elapsed >= LOCK_DURATION_SEC + BEAM_DURATION_SEC + FADE_DURATION_SEC:
			beam_finished.emit(global_position, _total_hits, _total_damage)
			queue_free()
			return true

	queue_redraw()
	return false

func is_firing() -> bool:
	return _phase_state == 1

func get_total_hits() -> int:
	return _total_hits

func _enter_firing_phase() -> void:
	_phase_state = 1
	_hits_dispatched = 0
	if is_inside_tree():
		VFXManager.add_camera_trauma(0.42)
		VFXManager.trigger_screen_shockwave(global_position, 0.052, 0.36, Color(0.36, 1.95, 2.35, 1.0))
		VFXManager.trigger_chromatic_pulse(0.014, 0.18)
		VFXManager.spawn_aura_pulse(global_position, beam_radius * 1.45, Color(0.36, 2.35, 2.55, 0.98), Color(1.0, 0.88, 0.28, 0.95), 0.44)
		VFXManager.spawn_hit_spark(global_position, Color(0.48, 2.25, 2.55, 1.0), 1.65)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -76.0), "天基需求核爆!", Color(0.42, 2.25, 2.55, 1.0), 32)
		AudioManager.play_sfx(&"sfx_wpn_truck", 0.06, 1.5, 0.05)
	beam_fired.emit(global_position)
	_hits_dispatched = 1
	_deal_beam_tick()

func _deal_beam_tick() -> void:
	if not is_inside_tree():
		return
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		damage_per_tick,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var e: EnemyBase = node as EnemyBase
		if not e.is_alive():
			continue
		if global_position.distance_to(e.global_position) <= beam_radius + e.get_hit_radius_px():
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, e)
			if res.accepted:
				_total_hits += 1
				_total_damage += res.final_damage
				if e.stagger_enabled:
					# 天基卫星炮是顶级 Boss 破防利器（4 段最高可打 112 点失衡！）
					e.add_stagger_damage(28.0)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0

	if _phase_state == 0:
		# 阶段 1：地面三重旋转卫星瞄准环 + 收束括号 + 天顶引导激光细线
		var u: float = clampf(_elapsed / LOCK_DURATION_SEC, 0.0, 1.0)
		var shrink_r: float = lerpf(beam_radius * 1.38, beam_radius * 0.92, u * u)
		draw_circle(Vector2.ZERO, beam_radius, Color(0.18, 0.86, 1.0, (0.08 + 0.14 * u) * op))
		draw_arc(Vector2.ZERO, beam_radius, 0.0, TAU, 48, Color(0.28, 0.96, 1.0, 0.84 * op), 2.6, true)
		draw_arc(Vector2.ZERO, shrink_r, _elapsed * 3.8, _elapsed * 3.8 + PI * 1.5, 40, Color(1.0, 0.86, 0.28, 0.92 * op), 3.0, true)
		draw_arc(Vector2.ZERO, beam_radius * (0.28 + 0.72 * (1.0 - u)), -_elapsed * 5.0, -_elapsed * 5.0 + PI * 1.2, 32, Color(1.0, 0.30, 0.62, 0.85 * op), 2.2, true)
		# 四向向心收束瞄准刻度
		for k: int in range(4):
			var a: float = float(k) * (PI * 0.5) + PI * 0.25
			var d: Vector2 = Vector2.from_angle(a)
			draw_line(d * (shrink_r + 18.0), d * (shrink_r - 12.0), Color(1.0, 0.94, 0.38, 0.96 * op), 3.2, true)
		# 从天际射下的精准引导激光
		draw_line(Vector2(0.0, -BEAM_SKY_HEIGHT_PX), Vector2.ZERO, Color(0.36, 0.96, 1.0, (0.28 + 0.55 * u) * op), lerpf(2.0, 8.0, u), true)
		draw_circle(Vector2.ZERO, lerpf(6.0, 18.0, u), Color(0.84, 1.0, 1.0, 0.92 * op))
		return

	if _phase_state == 1:
		# 阶段 2：超级贯穿天际的三层 HDR 离子光柱 + 翻涌等离子冲击池 + 螺旋能量丝 + 上升电浆火花
		var fire_t: float = _elapsed - LOCK_DURATION_SEC
		var punch: float = 1.0 + 0.18 * sin(fire_t * 48.0)
		var half_w: float = beam_radius * 0.62 * punch

		# 1. 地面熔融等离子冲击椭圆（透视扁平）
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.54))
		draw_circle(Vector2.ZERO, beam_radius * 1.12, Color(0.20, 0.86, 1.0, 0.28 * op))
		draw_circle(Vector2.ZERO, beam_radius * 0.74, Color(0.84, 0.98, 1.0, 0.52 * op))
		var shock_r: float = beam_radius * (0.45 + 0.85 * fmod(fire_t * 3.4, 1.0))
		draw_arc(Vector2.ZERO, shock_r, 0.0, TAU, 44, Color(0.45, 2.25, 2.55, 0.92 * op), 4.0, true)
		draw_arc(Vector2.ZERO, beam_radius * 1.05, 0.0, TAU, 48, Color(1.0, 0.88, 0.30, 0.78 * op), 2.8, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. 贯穿天际的三层超亮光柱（外层青蓝辉光 + 中层电光冰蓝 + 中心炽白核）
		draw_rect(Rect2(-half_w * 1.48, -BEAM_SKY_HEIGHT_PX, half_w * 2.96, BEAM_SKY_HEIGHT_PX), Color(0.16, 0.74, 1.05, 0.24 * op), true)
		draw_rect(Rect2(-half_w * 0.90, -BEAM_SKY_HEIGHT_PX, half_w * 1.80, BEAM_SKY_HEIGHT_PX), Color(0.32, 1.38, 1.88, 0.70 * op), true)
		draw_rect(Rect2(-half_w * 0.38, -BEAM_SKY_HEIGHT_PX, half_w * 0.76, BEAM_SKY_HEIGHT_PX), Color(1.48, 1.78, 1.98, 0.94 * op), true)

		# 3. 沿光柱高速旋转的双螺旋高压电弧带
		for h_i: int in range(2):
			var helix: PackedVector2Array = PackedVector2Array()
			var p_off: float = float(h_i) * PI
			for seg: int in range(18):
				var sy: float = -float(seg) * 58.0
				var sx: float = sin(float(seg) * 0.65 - fire_t * 22.0 + p_off) * (half_w * 1.32)
				helix.append(Vector2(sx, sy))
			var h_col: Color = Color(1.65, 1.36, 0.30, 0.94 * op) if h_i == 0 else Color(1.65, 0.32, 1.18, 0.90 * op)
			draw_polyline(helix, h_col, 4.6, true)

		# 4. 底部爆射上升的 24 颗炽热电浆火花
		for sp: Vector4 in _sparks:
			var rise: float = fmod(fire_t * sp.z + sp.y * 420.0, 460.0)
			var sx: float = sp.x * beam_radius * 0.95 + sin(fire_t * 9.0 + sp.w) * 14.0
			var sp_a: float = (1.0 - rise / 460.0) * op
			var sp_pos: Vector2 = Vector2(sx, -rise)
			draw_line(sp_pos, sp_pos + Vector2(0.0, 22.0), Color(0.42, 1.65, 2.05, sp_a), 3.0, true)
			draw_circle(sp_pos, 3.6, Color(1.45, 1.32, 0.56, sp_a))
		return

	# 阶段 3：离子光柱优雅收束 + 地面炽热焦环余烬
	var fade_u: float = 1.0 - clampf((_elapsed - LOCK_DURATION_SEC - BEAM_DURATION_SEC) / FADE_DURATION_SEC, 0.0, 1.0)
	var thin_w: float = beam_radius * 0.50 * fade_u
	draw_rect(Rect2(-thin_w, -BEAM_SKY_HEIGHT_PX, thin_w * 2.0, BEAM_SKY_HEIGHT_PX), Color(0.42, 1.85, 2.45, 0.65 * fade_u * op), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.54))
	draw_circle(Vector2.ZERO, beam_radius * 0.85, Color(0.06, 0.12, 0.16, 0.48 * fade_u * op))
	draw_arc(Vector2.ZERO, beam_radius * 0.85, 0.0, TAU, 36, Color(0.42, 0.96, 1.0, 0.62 * fade_u * op), 2.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

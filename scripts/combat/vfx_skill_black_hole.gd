class_name SkillBlackHoleEntity
extends Node2D
## 《死循环 · 赛博黑洞表格》（S07_BLACK_HOLE_EXCEL）重力奇点技能实体：
## - 持续 3.2 秒撕开深紫电光品红奇点，双层对数螺线吸积盘星尘 + 扭曲爱因斯坦光环 + 环绕荧光「#REF! / 996」碎片；
## - 持续将 260px 内普通敌人螺旋吸扯向奇点中心并每 0.35s 造成撕裂伤害；
## - 最后 0.22s 奇点极速坍缩并引爆青金超新星冲击波（高额范围斩杀伤害 + Boss 破防失衡 + 十字星芒耀斑）。

const SOURCE_ID: StringName = &"S07_BLACK_HOLE_EXCEL"
const VORTEX_DURATION_SEC: float = 3.20
const COLLAPSE_WINDUP_SEC: float = 0.22
const FLASH_TAIL_SEC: float = 0.36
const TICK_INTERVAL_SEC: float = 0.35
const PULL_STRENGTH_PX: float = 250.0
const ORBIT_SWIRL_PX: float = 115.0
const STAR_PARTICLE_COUNT: int = 34

signal collapsed(world_pos: Vector2, hit_count: int, total_damage: float)

var pull_radius: float = 260.0
var collapse_radius: float = 225.0
var tick_damage: float = 18.0
var collapse_damage: float = 72.0
var crit_chance: float = 0.14

var _elapsed: float = 0.0
var _tick_accum: float = 0.0
var _collapsed: bool = false
var _tail_timer: float = 0.0
var _total_tick_hits: int = 0
var _stars: Array[Vector4] = [] # (angle, radius_ratio, speed, hue_mix)

func configure(
	p_pos: Vector2,
	p_tick_damage: float,
	p_collapse_damage: float,
	p_pull_radius: float = 260.0,
	p_crit_chance: float = 0.14
) -> void:
	global_position = p_pos
	tick_damage = maxf(p_tick_damage, 4.0)
	collapse_damage = maxf(p_collapse_damage, 16.0)
	pull_radius = maxf(p_pull_radius, 120.0)
	collapse_radius = maxf(pull_radius * 0.88, 120.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 46

func _ready() -> void:
	_init_stars()
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_ult_cutin", 0.12, -6.0, 0.06)
	queue_redraw()

func _init_stars() -> void:
	_stars.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 31.0 + global_position.y * 17.0) + 707
	for _i: int in range(STAR_PARTICLE_COUNT):
		_stars.append(Vector4(
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.18, 1.0),
			rng.randf_range(1.6, 3.6),
			rng.randf()
		))

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_black_hole(dt)

## 按战斗逻辑时间推进黑洞吸扯、绞杀与终局超新星坍缩（实机与单元测试共用）；坍缩当帧返回 true。
func step_black_hole(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false

	if _collapsed:
		_tail_timer = maxf(_tail_timer - dt, 0.0)
		queue_redraw()
		if _tail_timer <= 0.0001:
			queue_free()
		return false

	_elapsed += dt
	# 吸积盘星尘沿对数螺线被卷入事件视界
	for i: int in range(_stars.size()):
		var st: Vector4 = _stars[i]
		var r_next: float = st.y - dt * (0.28 + 0.42 * (1.0 - st.y))
		var ang_next: float = st.x + dt * st.z * (1.0 + 1.8 * (1.0 - st.y))
		if r_next <= 0.10:
			r_next = 1.0
		_stars[i] = Vector4(ang_next, r_next, st.z, st.w)

	_apply_vortex_pull(dt)
	_tick_accum += dt
	while _tick_accum >= TICK_INTERVAL_SEC:
		_tick_accum -= TICK_INTERVAL_SEC
		_deal_vortex_tick()

	queue_redraw()
	if _elapsed >= VORTEX_DURATION_SEC + COLLAPSE_WINDUP_SEC:
		_detonate_collapse()
		return true
	return false

func is_collapsed() -> bool:
	return _collapsed

func get_total_tick_hits() -> int:
	return _total_tick_hits

func _apply_vortex_pull(dt: float) -> void:
	if not is_inside_tree():
		return
	var r_sq: float = pull_radius * pull_radius
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var e: EnemyBase = node as EnemyBase
		if not e.is_alive() or e.is_boss_enemy:
			continue
		var to_center: Vector2 = global_position - e.global_position
		var d2: float = to_center.length_squared()
		if d2 > r_sq or d2 < 4.0:
			continue
		var dist: float = sqrt(d2)
		var dir_in: Vector2 = to_center / dist
		var swirl_dir: Vector2 = Vector2(-dir_in.y, dir_in.x)
		var factor: float = clampf(1.0 - dist / pull_radius, 0.25, 1.0)
		var move_vec: Vector2 = (dir_in * PULL_STRENGTH_PX + swirl_dir * ORBIT_SWIRL_PX) * factor * dt
		if dist < 24.0:
			move_vec = swirl_dir * ORBIT_SWIRL_PX * 0.55 * dt
		e.global_position += move_vec

func _deal_vortex_tick() -> void:
	if not is_inside_tree():
		return
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		tick_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var r_sq: float = pull_radius * pull_radius
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var e: EnemyBase = node as EnemyBase
		if not e.is_alive():
			continue
		if global_position.distance_squared_to(e.global_position) <= r_sq:
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, e)
			if res.accepted:
				_total_tick_hits += 1
				if e.stagger_enabled:
					e.add_stagger_damage(8.0)

func _detonate_collapse() -> void:
	if _collapsed:
		return
	_collapsed = true
	_tail_timer = FLASH_TAIL_SEC
	var hits: int = 0
	var total_dmg: float = 0.0
	if is_inside_tree():
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			collapse_damage,
			crit_chance + 0.15,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if not (node is EnemyBase) or not is_instance_valid(node):
				continue
			var e: EnemyBase = node as EnemyBase
			if not e.is_alive():
				continue
			var diff: Vector2 = e.global_position - global_position
			var dist: float = diff.length()
			if dist <= collapse_radius + e.get_hit_radius_px():
				var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, e)
				if res.accepted:
					hits += 1
					total_dmg += res.final_damage
					var push_dir: Vector2 = (diff / dist) if dist > 1.0 else Vector2.RIGHT
					e.apply_knockback(push_dir * 320.0)
					if e.stagger_enabled:
						e.add_stagger_damage(52.0)
		VFXManager.spawn_aura_pulse(global_position, collapse_radius * 1.15, Color(0.74, 0.34, 2.40, 0.98), Color(0.32, 2.25, 2.45, 0.96), 0.42)
		VFXManager.spawn_impact_cross_flare(global_position, Color(1.55, 0.42, 2.35, 1.0), 1.65, true)
		VFXManager.trigger_screen_shockwave(global_position, 0.062, 0.42, Color(0.84, 0.38, 2.35, 1.0))
		VFXManager.trigger_chromatic_pulse(0.016, 0.18)
		VFXManager.spawn_hit_spark(global_position, Color(1.95, 0.68, 2.45, 1.0), 1.45)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -52.0), "#REF! 坍缩!", Color(0.86, 0.56, 2.45, 1.0), 30)
		VFXManager.add_camera_trauma(0.30)
		AudioManager.play_sfx(&"sfx_muyu_hit", 0.05, 2.0, 0.04)
	collapsed.emit(global_position, hits, total_dmg)
	queue_redraw()

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if _collapsed:
		# 超新星坍缩十字耀斑残光
		var u: float = clampf(_tail_timer / FLASH_TAIL_SEC, 0.0, 1.0)
		var flare_len: float = lerpf(collapse_radius * 1.15, 28.0, 1.0 - u)
		draw_circle(Vector2.ZERO, collapse_radius * (1.0 - u * 0.4), Color(0.56, 0.22, 1.0, 0.16 * u * op))
		draw_line(Vector2(-flare_len, 0.0), Vector2(flare_len, 0.0), Color(0.42, 0.96, 1.0, 0.92 * u * op), 6.0 * u, true)
		draw_line(Vector2(0.0, -flare_len), Vector2(0.0, flare_len), Color(0.96, 0.36, 1.0, 0.92 * u * op), 6.0 * u, true)
		draw_circle(Vector2.ZERO, 34.0 * u, Color(1.0, 0.98, 1.0, 0.90 * u * op))
		return

	var collapse_t: float = clampf((_elapsed - VORTEX_DURATION_SEC) / COLLAPSE_WINDUP_SEC, 0.0, 1.0)
	var intro_t: float = clampf(_elapsed / 0.25, 0.0, 1.0)
	var scale_env: float = intro_t * lerpf(1.0, 0.24, collapse_t * collapse_t)
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 11.0)

	# 1. 外圈引力域深紫柔光与旋转表格坐标环
	draw_circle(Vector2.ZERO, pull_radius * scale_env, Color(0.28, 0.06, 0.52, 0.13 * op))
	draw_arc(Vector2.ZERO, pull_radius * scale_env, 0.0, TAU, 56, Color(0.76, 0.28, 1.0, (0.34 + 0.16 * pulse) * op), 2.4, true)
	draw_arc(Vector2.ZERO, pull_radius * 0.66 * scale_env, _elapsed * 1.9, _elapsed * 1.9 + PI * 1.45, 44, Color(0.28, 0.94, 1.0, 0.42 * op), 2.2, true)

	# 2. 对数螺线双股漩涡光臂（6 条向中心卷曲的吸积臂）
	for arm: int in range(6):
		var arm_pts: PackedVector2Array = PackedVector2Array()
		var base_a: float = float(arm) * (TAU / 6.0) + _elapsed * 2.4
		for step: int in range(10):
			var frac: float = float(step) / 9.0
			var r: float = lerpf(24.0, pull_radius * 0.92, frac) * scale_env
			var a: float = base_a + frac * 2.15
			arm_pts.append(Vector2.from_angle(a) * r)
		var arm_col: Color = Color(0.84, 0.30, 1.0, 0.32 * op) if (arm % 2 == 0) else Color(0.26, 0.92, 1.0, 0.28 * op)
		draw_polyline(arm_pts, arm_col, 3.0, true)

	# 3. 被吸入事件视界的 34 颗星尘与迷你赛博格块
	for st: Vector4 in _stars:
		var r: float = st.y * pull_radius * scale_env
		var pos: Vector2 = Vector2.from_angle(st.x) * r
		var prev_pos: Vector2 = Vector2.from_angle(st.x - 0.18) * (r * 1.06)
		var sc: Color = Color(0.32, 0.98, 1.0, 0.85 * op) if st.w < 0.45 else (Color(1.0, 0.32, 0.84, 0.85 * op) if st.w < 0.82 else Color(1.0, 0.88, 0.30, 0.92 * op))
		draw_line(prev_pos, pos, Color(sc.r, sc.g, sc.b, sc.a * 0.45), 2.2, true)
		draw_circle(pos, 2.8 + (1.0 - st.y) * 2.4, sc)

	# 4. 环绕视界高速旋转的迷你「表格单元格」碎片
	for c_i: int in range(6):
		var ca: float = -_elapsed * 3.1 + float(c_i) * (TAU / 6.0)
		var cp: Vector2 = Vector2.from_angle(ca) * (66.0 * scale_env)
		draw_rect(Rect2(cp - Vector2(8.0, 5.0), Vector2(16.0, 10.0)), Color(0.10, 0.38, 0.26, 0.78 * op), true)
		draw_rect(Rect2(cp - Vector2(8.0, 5.0), Vector2(16.0, 10.0)), Color(0.36, 1.0, 0.72, 0.90 * op), false, 1.5)

	# 5. 纯黑奇点核心 + 超亮 HDR 爱因斯坦引力透镜光环
	var core_r: float = maxf(34.0 * scale_env * (1.0 + 0.08 * pulse), 10.0)
	draw_circle(Vector2.ZERO, core_r * 1.52, Color(0.68, 0.20, 1.0, 0.32 * op))
	draw_circle(Vector2.ZERO, core_r, Color(0.01, 0.005, 0.03, 0.98))
	draw_arc(Vector2.ZERO, core_r + 2.5, 0.0, TAU, 36, Color(1.65, 0.56, 2.45, 0.96 * op), 4.0, true)
	draw_arc(Vector2.ZERO, core_r + 6.5, _elapsed * 4.5, _elapsed * 4.5 + PI * 1.35, 32, Color(0.45, 2.25, 2.55, 0.92 * op), 2.6, true)

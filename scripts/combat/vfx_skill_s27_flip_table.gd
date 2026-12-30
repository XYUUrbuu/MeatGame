class_name SkillFlipTableEntity
extends Node2D
## 《难办？那就别办了！》（S27_FLIP_TABLE）乌鸦哥掀桌清弹碾压绝技实体：
## - 起手位置闪现乌鸦哥透明抠图与红金爆发线，随后将一张发光霓虹酒席圆桌向前高速旋飞砸出；
## - 沿途宽幅碾压敌人造成高额伤害、强击退与失衡削减，并直接震碎路径上全部非 Boss 普通敌弹；
## - Lv.3 起飞桌更宽且附加 2.0s -40% 震慑减速；Lv.5 质变在终点爆裂菜盘二次冲击波。

const SOURCE_ID: StringName = &"S27_FLIP_TABLE"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s27_flip_table.png"
const TRAVEL_DURATION_SEC: float = 0.90
const TOTAL_DURATION_SEC: float = 1.32
const TRAVEL_DISTANCE_PX: float = 610.0
const KNOCKBACK_FORCE: float = 390.0
const STAGGER_DAMAGE: float = 28.0
const LV5_SHATTER_RATIO: float = 0.65

static var _cached_vfx_tex: Texture2D = null

static func get_wuya_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_vfx_tex

signal completed(hit_count: int, bullets_cleared: int)

var skill_level: int = 1
var table_damage: float = 54.0
var table_radius_px: float = 84.0
var crit_chance: float = 0.14

var _vfx_tex: Texture2D = null
var _origin_pos: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.RIGHT
var _table_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _finished: bool = false
var _lv5_exploded: bool = false
var _hit_ids: Dictionary = {}
var _hit_count: int = 0
var _bullets_cleared: int = 0

func configure(
	p_origin: Vector2,
	p_dir: Vector2,
	p_level: int,
	p_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.14
) -> void:
	skill_level = clampi(p_level, 1, 5)
	table_damage = maxf(p_damage, 20.0)
	table_radius_px = maxf(p_radius, 70.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	_origin_pos = p_origin
	_dir = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.RIGHT
	_table_pos = _origin_pos + _dir * 42.0
	global_position = _origin_pos
	z_index = 67
	_vfx_tex = get_wuya_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_wuya_vfx_texture()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(_origin_pos + Vector2(0.0, -108.0), "难办?那就别办了!", Color(1.0, 0.36, 0.44, 1.0), 30)
		VFXManager.add_camera_trauma(0.18)
		AudioManager.play_sfx(&"sfx_skill_daipai_stomp", 0.06, 0.0, 0.06)
	queue_redraw()

func _exit_tree() -> void:
	_hit_ids.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_flip_table(dt)

func step_flip_table(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	var u: float = clampf(_elapsed / TRAVEL_DURATION_SEC, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - u, 2.2)
	_table_pos = _origin_pos + _dir * (42.0 + TRAVEL_DISTANCE_PX * eased)
	if _elapsed <= TRAVEL_DURATION_SEC + 0.02:
		_sweep_enemies_and_bullets()
	elif skill_level >= 5 and not _lv5_exploded:
		_trigger_lv5_shatter()
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_hit_count, _bullets_cleared)
		queue_free()
		return true
	queue_redraw()
	return false

func get_hit_count() -> int:
	return _hit_count

func get_cleared_bullet_count() -> int:
	return _bullets_cleared

func _sweep_enemies_and_bullets() -> void:
	if not is_inside_tree():
		return
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		table_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), _table_pos, table_radius_px + 42.0)
	for eb: EnemyBase in nearby:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var iid: int = eb.get_instance_id()
		if _hit_ids.has(iid):
			continue
		if _table_pos.distance_to(eb.global_position) > table_radius_px + eb.get_hit_radius_px():
			continue
		_hit_ids[iid] = true
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			_hit_count += 1
			eb.apply_knockback(_dir * KNOCKBACK_FORCE)
			if skill_level >= 3:
				eb.apply_frost_slow(0.60, 2.0)
			if eb.stagger_enabled:
				eb.add_stagger_damage(STAGGER_DAMAGE)
			VFXManager.spawn_hit_spark(eb.global_position, Color(1.68, 0.46, 0.34, 1.0), 0.62)

	# 掀飞清扫沿途所有非 Boss 普通敌弹
	var clear_r_sq: float = (table_radius_px + 24.0) * (table_radius_px + 24.0)
	for node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
		if not (node is HazardBase) or not is_instance_valid(node):
			continue
		var hb: HazardBase = node as HazardBase
		if hb.is_boss or hb.is_contact_hazard or not hb.monitorable:
			continue
		if _table_pos.distance_squared_to(hb.global_position) > clear_r_sq:
			continue
		VFXManager.spawn_hit_spark(hb.global_position, Color(1.68, 1.32, 0.38, 1.0), 0.40)
		if PoolManager.is_managed_node(hb):
			PoolManager.release_node(hb)
		else:
			hb.queue_free()
		_bullets_cleared += 1

func _trigger_lv5_shatter() -> void:
	_lv5_exploded = true
	if not is_inside_tree():
		return
	var blast_r: float = table_radius_px * 1.55
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		table_damage * LV5_SHATTER_RATIO,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), _table_pos, blast_r + 36.0):
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		if _table_pos.distance_to(eb.global_position) <= blast_r + eb.get_hit_radius_px():
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				_hit_count += 1
				var push: Vector2 = (eb.global_position - _table_pos).normalized()
				eb.apply_knockback((push if push.length_squared() > 0.01 else _dir) * 260.0)
	VFXManager.spawn_aura_pulse(_table_pos, blast_r, Color(1.68, 0.38, 0.42, 0.90), Color(1.72, 1.38, 0.34, 0.88), 0.32)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var local_tbl: Vector2 = _table_pos - global_position
	var perp: Vector2 = Vector2(-_dir.y, _dir.x)
	var tbl_fade: float = 1.0 if _elapsed < TRAVEL_DURATION_SEC else clampf(1.0 - (_elapsed - TRAVEL_DURATION_SEC) / (TOTAL_DURATION_SEC - TRAVEL_DURATION_SEC), 0.0, 1.0)
	var ta: float = tbl_fade * op

	# 1. 精致锥形飓风拖尾气浪 + 漫画速度线（彻底告别难看的实心大红条！仅随桌尾 240px 动态跟随）
	if ta > 0.01:
		var travel_len: float = local_tbl.length()
		var wake_len: float = minf(travel_len, 240.0)
		if wake_len > 18.0:
			var wake_back: Vector2 = local_tbl - _dir * wake_len
			var half_front: float = table_radius_px * 0.72
			var half_tail: float = 12.0
			# 透明锥形红金气浪扇带
			var wake_outer: PackedVector2Array = PackedVector2Array([
				local_tbl + perp * half_front,
				local_tbl - perp * half_front,
				wake_back - perp * half_tail,
				wake_back + perp * half_tail,
			])
			draw_colored_polygon(wake_outer, Color(1.38, 0.24, 0.34, 0.16 * ta))
			var wake_core: PackedVector2Array = PackedVector2Array([
				local_tbl + perp * (half_front * 0.42),
				local_tbl - perp * (half_front * 0.42),
				wake_back - perp * 5.0,
				wake_back + perp * 5.0,
			])
			draw_colored_polygon(wake_core, Color(1.65, 1.18, 0.32, 0.20 * ta))
			# 6 条凌厉漫画白金风切线
			for s_i: int in range(6):
				var lane_f: float = (float(s_i) / 5.0) * 2.0 - 1.0
				var p_head: Vector2 = local_tbl + perp * (lane_f * table_radius_px * 0.88) - _dir * (18.0 + float(s_i % 3) * 14.0)
				var p_tail: Vector2 = p_head - _dir * (95.0 + float((s_i * 41) % 90))
				var s_col: Color = Color(1.70, 1.44, 0.64, 0.62 * ta) if (s_i % 2 == 0) else Color(1.62, 0.42, 0.50, 0.52 * ta)
				draw_line(p_head, p_tail, s_col, 2.6 if (s_i == 0 or s_i == 5) else 1.8, true)

		# 2. 飞溅而出的白瓷碗碟、汤水与筷子粒子（沿旋转弧线向四周炸飞，真实“掀桌”喜剧张力！）
		var travel_u: float = clampf(_elapsed / TRAVEL_DURATION_SEC, 0.0, 1.0)
		for dp: int in range(10):
			var side_s: float = -1.0 if (dp % 2 == 0) else 1.0
			var phase_u: float = clampf(travel_u * 1.35 - float(dp) * 0.06, 0.0, 1.0)
			if phase_u <= 0.01:
				continue
			var p_fade: float = (1.0 - phase_u * phase_u) * ta
			var lateral: float = side_s * (table_radius_px * 0.62 + phase_u * (78.0 + float(dp % 3) * 28.0))
			var lag: float = phase_u * (68.0 + float(dp % 4) * 30.0)
			var hop_y: float = -sin(phase_u * PI) * (44.0 + float(dp % 3) * 18.0)
			var prop_pos: Vector2 = local_tbl - _dir * lag + perp * lateral + Vector2(0.0, hop_y)
			var prop_rot: float = _elapsed * (8.5 + float(dp % 3) * 3.0) * side_s
			draw_set_transform(prop_pos, prop_rot, Vector2.ONE)
			if dp % 3 == 0:
				# 翻飞白瓷圆盘（白瓷边 + 青花内纹）
				draw_circle(Vector2.ZERO, 10.5, Color(0.96, 0.97, 1.0, 0.90 * p_fade))
				draw_arc(Vector2.ZERO, 10.5, 0.0, TAU, 14, Color(0.18, 0.24, 0.36, 0.80 * p_fade), 1.6, true)
				draw_arc(Vector2.ZERO, 6.2, 0.0, TAU, 12, Color(0.36, 0.62, 0.96, 0.72 * p_fade), 1.4, true)
			elif dp % 3 == 1:
				# 飞舞红金筷子一对
				draw_line(Vector2(-12.0, -2.5), Vector2(12.0, -1.5), Color(0.96, 0.78, 0.32, 0.92 * p_fade), 2.4, true)
				draw_line(Vector2(-11.0, 2.5), Vector2(13.0, 3.2), Color(0.84, 0.22, 0.24, 0.92 * p_fade), 2.4, true)
			else:
				# 翻倒瓷碗 + 金色热汤飞滴
				draw_arc(Vector2.ZERO, 9.0, 0.0, PI, 10, Color(0.98, 0.97, 0.95, 0.92 * p_fade), 4.0, true)
				draw_circle(Vector2(0.0, -6.0), 4.5, Color(1.62, 1.08, 0.28, 0.82 * p_fade))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. 凌空高速旋转的豪华中式酒席大圆桌（暗影 + 红木桌沿 + 绣金大红桌布折痕 + 旋转玻璃转盘 + 弧形冲击锋刃）
		var fly_lift: float = -sin(clampf(_elapsed / TRAVEL_DURATION_SEC, 0.0, 1.0) * PI) * 26.0
		# 地面透视投影
		draw_set_transform(local_tbl + Vector2(0.0, 26.0), _dir.angle(), Vector2(1.0, 0.52))
		draw_circle(Vector2.ZERO, table_radius_px * 0.90, Color(0.04, 0.02, 0.06, 0.38 * ta))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var table_draw_pos: Vector2 = local_tbl + Vector2(0.0, fly_lift)
		var spin_ang: float = _elapsed * 10.5
		draw_set_transform(table_draw_pos, spin_ang, Vector2(1.0, 0.78))
		# 暗墨硬朗外描边 + 实木桌框
		draw_circle(Vector2.ZERO, table_radius_px + 3.0, Color(0.10, 0.03, 0.05, 0.88 * ta))
		draw_circle(Vector2.ZERO, table_radius_px, Color(0.42, 0.14, 0.08, 0.94 * ta))
		# 垂褶大红丝绒桌布底面
		draw_circle(Vector2.ZERO, table_radius_px * 0.91, Color(0.76, 0.12, 0.18, 0.94 * ta))
		# 8 道放射金线桌布褶皱与祥云边饰
		for fold_i: int in range(8):
			var fa: float = float(fold_i) * (TAU / 8.0)
			var fdir: Vector2 = Vector2.from_angle(fa)
			draw_line(fdir * (table_radius_px * 0.44), fdir * (table_radius_px * 0.88), Color(0.95, 0.74, 0.28, 0.46 * ta), 2.0, true)
		# 中央半透明玻璃转盘 + 金色雕花外圈
		draw_circle(Vector2.ZERO, table_radius_px * 0.44, Color(0.92, 0.97, 1.0, 0.30 * ta))
		draw_arc(Vector2.ZERO, table_radius_px * 0.44, 0.0, TAU, 24, Color(1.68, 1.44, 0.62, 0.88 * ta), 2.6, true)
		draw_arc(Vector2.ZERO, table_radius_px * 0.91, 0.0, TAU, 32, Color(1.72, 1.38, 0.38, 0.94 * ta), 3.6, true)
		# 玻璃转盘上的高光反光条
		draw_arc(Vector2.ZERO, table_radius_px * 0.30, -0.8, 0.6, 12, Color(1.0, 1.0, 1.0, 0.62 * ta), 3.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 前锋旋转破风红金半月弧（沿运动方向紧贴圆桌前端）
		var front_ang: float = _dir.angle()
		draw_arc(table_draw_pos, table_radius_px * 1.12, front_ang - 1.05, front_ang + 1.05, 22, Color(1.72, 1.34, 0.40, 0.84 * ta), 5.0, true)
		draw_arc(table_draw_pos, table_radius_px * 1.20, front_ang - 0.85, front_ang + 0.85, 18, Color(1.68, 0.36, 0.46, 0.72 * ta), 3.2, true)

	# 4. 起手处乌鸦哥霸气特写（绘制在气浪顶层 + 漫画怒气爆裂底纹，绝不被任何特效遮盖！）
	if _vfx_tex != null and _elapsed < 0.82:
		var actor_a: float = clampf(1.0 - maxf(_elapsed - 0.40, 0.0) / 0.42, 0.0, 1.0) * op
		var pop: float = clampf(_elapsed / 0.12, 0.0, 1.0)
		var sz: float = lerpf(92.0, 152.0, 1.0 - pow(1.0 - pop, 3.0))
		var actor_c: Vector2 = Vector2(0.0, -54.0)
		# 漫画红金怒气放射星芒背板
		for rk: int in range(10):
			var ra: float = float(rk) * (TAU / 10.0) + _elapsed * 1.4
			var rdir: Vector2 = Vector2.from_angle(ra)
			var r_out: float = sz * (0.64 if (rk % 2 == 0) else 0.48)
			draw_line(actor_c + rdir * 26.0, actor_c + rdir * r_out, Color(1.68, 0.42, 0.36, 0.48 * actor_a), 3.0, true)
		draw_circle(actor_c, sz * 0.42, Color(0.14, 0.03, 0.06, 0.46 * actor_a))
		var dst: Rect2 = Rect2(actor_c.x - sz * 0.5, actor_c.y - sz * 0.5, sz, sz)
		draw_texture_rect(_vfx_tex, dst.grow(3.6), false, Color(1.68, 0.40, 0.38, 0.46 * actor_a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.05, 1.02, actor_a))

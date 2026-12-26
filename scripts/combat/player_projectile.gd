class_name PlayerProjectile
extends Area2D
## 玩家池化投射物（Layer 3: player_hitbox，仅检测 Layer 2: enemy_body）。
##
## 统一承载 W02【弹幕键帽冲锋枪】、W02_EVO【全键无冲·赛博青轴加特林】高穿暴击电爆键帽、
## W01【折叠机械太刀】暴击穿透剑气，以及 S24【次元裂隙大运卡车】全穿透重卡；
## 全程由 PoolManager 复用，禁止使用敌方独占的高危纯红/品红核心色（对齐 GDD 9.4）。

## 物理层位掩码常量。
const LAYER_PLAYER_HITBOX: int = 1 << 2
const LAYER_ENEMY_BODY: int = 1 << 1
## 渲染层级（GDD 9.4：玩家投射物与刀光独占 80–95；巨型卡车固定 Z=20 低于敌方弹幕）。
const PROJECTILE_Z_INDEX: int = 86
const TRUCK_Z_INDEX: int = 20
## S24 大运卡车实图透明抠图路径（提取自大运车头 + 双 Doro）。
const TRUCK_VFX_TEXTURE_PATH: String = "res://assets/art/vfx_w04_dayun_truck.png"
## W02_EVO 青轴加特林暴击电爆派生半径与伤害系数（走 DamagePipeline DERIVED 防递归）。
const GATLING_CRIT_BURST_RADIUS_PX: float = 96.0
const GATLING_CRIT_BURST_DMG_RATIO: float = 0.85

const _MAX_TRAIL_POINTS: int = 9

static var _cached_truck_tex: Texture2D = null

## 投射物视觉与行为原型。
enum Mode {
	KEYCAP = 0,
	SWORD_WAVE = 1,
	TRUCK = 2,
	KEYCAP_EVO = 3,
}

## 当前投射物模式。
var mode: Mode = Mode.KEYCAP
## 飞行方向单位向量。
var direction: Vector2 = Vector2.RIGHT
## 飞行速度（px/s）。
var speed_px: float = 760.0
## 最大射程（px）。
var max_range_px: float = 520.0
## 判定碰撞半径（px）。
var hit_radius_px: float = 10.0
## 剩余可穿透敌人次数（0 表示命中首个目标后回收）。
var pierce_remaining: int = 0
## 命中施加的击退冲量（px/s）。
var knockback_impulse: float = 135.0
## 投射物 HDR 发光主色。
var accent_color: Color = Color(0.45, 2.05, 2.40, 1.0)
## 绑定的防递归攻击上下文。
var attack_context: AttackContext = null

var _traveled_px: float = 0.0
var _forced_crit_roll: float = -1.0
var _forced_super_crit_roll: float = -1.0
var _hit_target_ids: Dictionary = {}
var _trail_world_points: PackedVector2Array = PackedVector2Array()
var _collision_shape: CollisionShape2D = null
var _active: bool = false

func _init() -> void:
	collision_layer = LAYER_PLAYER_HITBOX
	collision_mask = LAYER_ENEMY_BODY
	monitoring = true
	monitorable = false
	z_index = PROJECTILE_Z_INDEX

func _ready() -> void:
	_ensure_collision_shape()

func _physics_process(delta: float) -> void:
	if not _active:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
	if entity_delta <= 0.0:
		return
	step_projectile(entity_delta)

## 返回 S24 大运卡车实图抠图纹理（优先加载 vfx_w04_dayun_truck.png，缺失时回退 S24_DAYUN_TRUCK 卡面）。
static func get_truck_vfx_texture() -> Texture2D:
	if _cached_truck_tex != null:
		return _cached_truck_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(TRUCK_VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_truck_tex = prewarmed
		return _cached_truck_tex
	_cached_truck_tex = PlaceholderArt.resolve_card_art(&"S24_DAYUN_TRUCK", 2, null, null)
	return _cached_truck_tex

## 配置投射物运行参数并激活飞行与尾迹采样。
func launch(
	p_mode: Mode,
	origin: Vector2,
	p_direction: Vector2,
	p_speed_px: float,
	p_max_range_px: float,
	p_hit_radius_px: float,
	p_pierce_count: int,
	p_knockback: float,
	p_color: Color,
	p_context: AttackContext,
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0
) -> void:
	mode = p_mode
	z_index = TRUCK_Z_INDEX if mode == Mode.TRUCK else PROJECTILE_Z_INDEX
	global_position = origin
	direction = p_direction.normalized() if p_direction.length_squared() > 0.0001 else Vector2.RIGHT
	rotation = direction.angle()
	speed_px = maxf(p_speed_px, 1.0)
	max_range_px = maxf(p_max_range_px, 1.0)
	hit_radius_px = maxf(p_hit_radius_px, 2.0)
	pierce_remaining = maxi(p_pierce_count, 0)
	knockback_impulse = maxf(p_knockback, 0.0)
	accent_color = p_color
	attack_context = p_context
	_traveled_px = 0.0
	_forced_crit_roll = forced_crit_roll
	_forced_super_crit_roll = forced_super_crit_roll
	_hit_target_ids.clear()
	_trail_world_points.clear()
	_trail_world_points.append(origin)
	_active = true
	monitoring = true
	_ensure_collision_shape()
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = hit_radius_px
	queue_redraw()

## 推进投射物位移、尾迹采样与命中结算（返回本步命中的目标数量；供实机与测试共用）。
func step_projectile(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if not _active or combat_delta <= 0.0:
		return 0
	var step_dist: float = speed_px * combat_delta
	var prev_pos: Vector2 = global_position
	var next_pos: Vector2 = prev_pos + direction * step_dist
	# 普通子弹（W02 键帽弹）撞击不可通行掩体墙后产生微火花并回收；穿透剑气与大运卡车无视墙体飞越
	var wall_hit: Vector2 = Vector2.INF
	if mode == Mode.KEYCAP:
		wall_hit = StageWallObstacle.get_segment_hit_point(prev_pos, next_pos, maxf(hit_radius_px * 0.42, 2.0))
	global_position = wall_hit if wall_hit.is_finite() else next_pos
	_traveled_px += prev_pos.distance_to(global_position)
	_record_trail_point(global_position)

	var hits: int = _resolve_hits(prev_pos, global_position, candidate_enemies, use_override_enemies)
	if not _active:
		return hits

	if wall_hit.is_finite():
		if is_inside_tree():
			VFXManager.spawn_hit_spark(wall_hit, Color(accent_color.r, accent_color.g, accent_color.b, 0.85), 0.38)
		_recycle()
		return hits

	if _traveled_px >= max_range_px:
		_recycle()
		return hits

	queue_redraw()
	return hits

## 对象池借出钩子。
func on_pool_acquired() -> void:
	collision_layer = LAYER_PLAYER_HITBOX
	collision_mask = LAYER_ENEMY_BODY
	monitoring = true
	monitorable = false
	z_index = PROJECTILE_Z_INDEX

## 对象池回收钩子：清空上下文引用与命中去重表，防止状态泄漏。
func on_pool_released() -> void:
	_active = false
	monitoring = false
	attack_context = null
	_hit_target_ids.clear()
	_trail_world_points.clear()
	_traveled_px = 0.0
	_forced_crit_roll = -1.0
	_forced_super_crit_roll = -1.0

func _resolve_hits(
	seg_start: Vector2,
	seg_end: Vector2,
	candidate_enemies: Array[Node2D],
	use_override_enemies: bool
) -> int:
	if attack_context == null:
		return 0
	var targets: Array[Node2D] = []
	if use_override_enemies:
		targets = candidate_enemies
	else:
		if is_inside_tree():
			var seen_tids: Dictionary = {}
			var near_enemies: Array[EnemyBase] = EnemyBase.query_enemies_along_segment(
				get_tree(),
				seg_start,
				seg_end,
				hit_radius_px + 48.0
			)
			for eb: EnemyBase in near_enemies:
				var eid: int = eb.get_instance_id()
				seen_tids[eid] = true
				targets.append(eb)
			for body: Node2D in get_overlapping_bodies():
				var bid: int = body.get_instance_id()
				if not seen_tids.has(bid):
					seen_tids[bid] = true
					targets.append(body)

	var hits: int = 0
	for target: Node2D in targets:
		if not _active:
			break
		if target == null or not is_instance_valid(target):
			continue
		var tid: int = target.get_instance_id()
		if _hit_target_ids.has(tid):
			continue
		if target.has_method(&"is_alive") and not bool(target.call(&"is_alive")):
			continue
		var target_radius: float = float(target.call(&"get_hit_radius_px")) if target.has_method(&"get_hit_radius_px") else 18.0
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(target.global_position, seg_start, seg_end)
		var combined_r: float = hit_radius_px + target_radius
		if closest.distance_squared_to(target.global_position) > combined_r * combined_r:
			continue

		_hit_target_ids[tid] = true
		hits += 1
		if knockback_impulse > 0.0 and target.has_method(&"apply_knockback"):
			target.call(&"apply_knockback", direction * knockback_impulse)
		if (mode == Mode.KEYCAP or mode == Mode.KEYCAP_EVO) and is_inside_tree():
			VFXManager.spawn_hit_spark(target.global_position, Color(accent_color.r, accent_color.g, accent_color.b, 0.92), 0.56 if mode == Mode.KEYCAP_EVO else 0.42)
		var impact_pos: Vector2 = target.global_position
		var dmg_res: DamagePipeline.DamageResult = DamagePipeline.process_damage(attack_context, target, _forced_crit_roll, _forced_super_crit_roll)
		if mode == Mode.KEYCAP_EVO and dmg_res.accepted and dmg_res.is_crit:
			_trigger_gatling_crit_burst(impact_pos, candidate_enemies, use_override_enemies)
		if pierce_remaining <= 0:
			_recycle()
			break
		pierce_remaining -= 1
	return hits

func _trigger_gatling_crit_burst(
	burst_center: Vector2,
	candidate_enemies: Array[Node2D],
	use_override_enemies: bool
) -> void:
	if attack_context == null:
		return
	var burst_dmg: float = maxf(attack_context.base_damage * GATLING_CRIT_BURST_DMG_RATIO, 8.0)
	var nearby: Array[Node2D] = []
	if use_override_enemies:
		nearby = candidate_enemies
	elif is_inside_tree():
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), burst_center, GATLING_CRIT_BURST_RADIUS_PX + 28.0):
			nearby.append(eb)
	var hit_any: bool = false
	for enemy: Node2D in nearby:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var er: float = float(enemy.call(&"get_hit_radius_px")) if enemy.has_method(&"get_hit_radius_px") else 18.0
		var max_d: float = GATLING_CRIT_BURST_RADIUS_PX + er
		if burst_center.distance_squared_to(enemy.global_position) > max_d * max_d:
			continue
		var dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			attack_context,
			enemy,
			&"W02_EVO_crit_burst",
			burst_dmg,
			&"w02_evo_crit_burst",
			-1,
			0.0,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false,
			1
		)
		if dispatch.allowed and dispatch.context != null:
			var bres: DamagePipeline.DamageResult = DamagePipeline.process_damage(dispatch.context, enemy, 1.0, 1.0)
			if bres.accepted:
				hit_any = true
				if is_inside_tree():
					VFXManager.spawn_hit_spark(enemy.global_position, Color(0.35, 2.30, 2.55, 0.96), 0.72)
	if is_inside_tree() and hit_any:
		VFXManager.spawn_aura_pulse(
			burst_center,
			GATLING_CRIT_BURST_RADIUS_PX,
			Color(0.32, 2.30, 2.60, 0.92),
			Color(1.92, 0.44, 2.48, 0.88),
			0.24
		)

func _record_trail_point(world_pos: Vector2) -> void:
	_trail_world_points.append(world_pos)
	while _trail_world_points.size() > _MAX_TRAIL_POINTS:
		_trail_world_points.remove_at(0)

func _recycle() -> void:
	_active = false
	if PoolManager.is_managed_node(self):
		PoolManager.release_node(self)
	else:
		queue_free()

func _ensure_collision_shape() -> void:
	if _collision_shape != null and is_instance_valid(_collision_shape):
		return
	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = hit_radius_px
	_collision_shape.shape = shape
	add_child(_collision_shape)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var count: int = _trail_world_points.size()
	if mode == Mode.KEYCAP:
		var kscale: float = maxf(hit_radius_px / 9.0, 0.6)
		if count >= 2:
			for i: int in range(1, count):
				var p0: Vector2 = to_local(_trail_world_points[i - 1])
				var p1: Vector2 = to_local(_trail_world_points[i])
				var t: float = float(i) / float(count - 1)
				var outer_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.28 * op)
				var col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.68 * op)
				draw_line(p0, p1, outer_col, lerpf(6.0, 16.0, t) * kscale, true)
				draw_line(p0, p1, col, lerpf(2.5, 8.5, t) * kscale, true)
				draw_line(p0, p1, Color(1.75, 1.95, 2.10, t * 0.52 * op), lerpf(1.0, 3.2, t) * kscale, true)
		# 外围等离子柔光晕 + 赛博机械发光键帽轮廓（按 hit_radius_px 等比缩放）
		draw_circle(Vector2.ZERO, 13.5 * kscale, Color(accent_color.r, accent_color.g, accent_color.b, 0.24 * op))
		draw_rect(Rect2(-9.5 * kscale, -7.5 * kscale, 19.0 * kscale, 15.0 * kscale), Color(0.05, 0.06, 0.12, 0.96 * op), true)
		draw_rect(Rect2(-7.8 * kscale, -5.8 * kscale, 15.6 * kscale, 11.6 * kscale), Color(accent_color.r, accent_color.g, accent_color.b, 0.98 * op), true)
		draw_rect(Rect2(-4.5 * kscale, -3.5 * kscale, 9.0 * kscale, 6.2 * kscale), Color(1.65, 1.85, 1.98, 0.96 * op), true)
		# 前端推进尖端星芒
		draw_circle(Vector2(9.5 * kscale, 0.0), 3.4 * kscale, Color(1.85, 2.15, 2.25, 0.92 * op))
	elif mode == Mode.KEYCAP_EVO:
		# W02_EVO 全键无冲·赛博青轴加特林高穿青品霓虹键帽暴雨弹道
		var escale: float = maxf(hit_radius_px / 10.5, 0.72)
		var sec_col: Color = Color(1.92, 0.42, 2.48, 1.0) if accent_color.g > accent_color.r else Color(0.28, 2.35, 2.65, 1.0)
		if count >= 2:
			for i: int in range(1, count):
				var p0: Vector2 = to_local(_trail_world_points[i - 1])
				var p1: Vector2 = to_local(_trail_world_points[i])
				var t: float = float(i) / float(count - 1)
				draw_line(p0, p1, Color(sec_col.r, sec_col.g, sec_col.b, t * 0.34 * op), lerpf(8.5, 21.0, t) * escale, true)
				draw_line(p0, p1, Color(accent_color.r, accent_color.g, accent_color.b, t * 0.82 * op), lerpf(3.4, 10.8, t) * escale, true)
				draw_line(p0, p1, Color(2.10, 2.35, 2.50, t * 0.76 * op), lerpf(1.4, 4.2, t) * escale, true)
		# 双色超载光晕 + 侧翼能量鳍
		draw_circle(Vector2.ZERO, 16.5 * escale, Color(accent_color.r, accent_color.g, accent_color.b, 0.30 * op))
		draw_circle(Vector2(-3.0 * escale, 0.0), 11.5 * escale, Color(sec_col.r, sec_col.g, sec_col.b, 0.28 * op))
		draw_line(Vector2(-9.0 * escale, -9.5 * escale), Vector2(4.0 * escale, -5.5 * escale), Color(sec_col.r, sec_col.g, sec_col.b, 0.90 * op), 2.4 * escale, true)
		draw_line(Vector2(-9.0 * escale, 9.5 * escale), Vector2(4.0 * escale, 5.5 * escale), Color(sec_col.r, sec_col.g, sec_col.b, 0.90 * op), 2.4 * escale, true)
		# 加大精雕霓虹机械键帽 + MX 轴体十字高光
		draw_rect(Rect2(-11.2 * escale, -8.8 * escale, 22.4 * escale, 17.6 * escale), Color(0.04, 0.05, 0.11, 0.98 * op), true)
		draw_rect(Rect2(-9.4 * escale, -7.0 * escale, 18.8 * escale, 14.0 * escale), Color(accent_color.r, accent_color.g, accent_color.b, 0.98 * op), true)
		draw_rect(Rect2(-5.8 * escale, -4.4 * escale, 11.6 * escale, 8.0 * escale), Color(2.05, 2.30, 2.45, 0.98 * op), true)
		draw_line(Vector2(-3.4 * escale, -0.4 * escale), Vector2(3.4 * escale, -0.4 * escale), Color(sec_col.r, sec_col.g, sec_col.b, 0.95 * op), 2.0 * escale, true)
		draw_line(Vector2(0.0, -3.6 * escale), Vector2(0.0, 2.8 * escale), Color(sec_col.r, sec_col.g, sec_col.b, 0.95 * op), 2.0 * escale, true)
		# 前端高亮穿甲星芒
		draw_circle(Vector2(11.8 * escale, 0.0), 4.4 * escale, Color(2.20, 2.45, 2.55, 0.96 * op))
	elif mode == Mode.TRUCK:
		# S24 次元裂隙大运卡车（Z=20：使用实图大运车头 + 双 Doro，叠加超音速马赫激波与等离子尾焰）
		var fade_t: float = (1.0 - clampf((_traveled_px / maxf(max_range_px, 1.0) - 0.84) / 0.16, 0.0, 1.0)) * op
		var half_w: float = hit_radius_px
		var truck_w: float = half_w * 4.10
		var truck_tex: Texture2D = get_truck_vfx_texture()
		var tex_aspect: float = 216.0 / 384.0
		if truck_tex != null and truck_tex.get_width() > 0:
			tex_aspect = float(truck_tex.get_height()) / float(truck_tex.get_width())
		var truck_h: float = truck_w * tex_aspect
		var total_front: float = truck_w * 0.48
		var total_back: float = -truck_w * 0.48
		if count >= 2:
			for i: int in range(1, count):
				var p_local: Vector2 = to_local(_trail_world_points[i - 1])
				var ratio: float = float(i) / float(count)
				var wake_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, ratio * 0.22 * fade_t)
				draw_rect(Rect2(p_local.x - truck_w * 0.45, p_local.y - half_w * 0.90, truck_w * 0.42, half_w * 1.80), wake_col, true)
		# 双排高速喷射等离子尾焰（两个独立 3 顶点凸三角形）
		var flame_len: float = half_w * (1.55 + 0.35 * sin(_traveled_px * 0.08))
		for fy_sgn: float in [-1.0, 1.0]:
			var fy: float = fy_sgn * half_w * 0.56
			var f_top: Vector2 = Vector2(total_back, fy - half_w * 0.24)
			var f_bot: Vector2 = Vector2(total_back, fy + half_w * 0.24)
			var f_tip: Vector2 = Vector2(total_back - flame_len, fy)
			draw_colored_polygon(PackedVector2Array([f_top, f_bot, f_tip]), Color(0.32, 1.65, 2.15, 0.58 * fade_t))
			draw_colored_polygon(PackedVector2Array([
				Vector2(total_back, fy - half_w * 0.11),
				Vector2(total_back, fy + half_w * 0.11),
				Vector2(total_back - flame_len * 0.62, fy),
			]), Color(1.95, 1.65, 0.42, 0.88 * fade_t))
		# 双前照灯高能光束（严格凸梯形，沿推进方向照亮前方）
		var beam_col: Color = Color(1.0, 0.92, 0.56, 0.20 * fade_t)
		var beam_len: float = half_w * 2.55
		draw_colored_polygon(PackedVector2Array([
			Vector2(total_front * 0.85, -half_w * 0.82),
			Vector2(total_front + beam_len, -half_w * 1.42),
			Vector2(total_front + beam_len, half_w * 1.42),
			Vector2(total_front * 0.85, half_w * 0.82),
		]), beam_col)
		# 车头超音速空间撕裂马赫激波（置于车头外围，不遮挡挡风玻璃里的双 Doro）
		var mach_tip: Vector2 = Vector2(total_front + half_w * 0.55, 0.0)
		var mach_u: Vector2 = Vector2(total_back * 0.35, -half_w * 1.95)
		var mach_d: Vector2 = Vector2(total_back * 0.35, half_w * 1.95)
		draw_line(mach_tip, mach_u, Color(0.35, 1.85, 2.25, 0.78 * fade_t), 3.8, true)
		draw_line(mach_tip, mach_d, Color(0.35, 1.85, 2.25, 0.78 * fade_t), 3.8, true)
		draw_line(mach_tip + Vector2(-10.0, 0.0), mach_u + Vector2(-14.0, -8.0), Color(1.85, 0.34, 1.75, 0.52 * fade_t), 2.4, true)
		draw_line(mach_tip + Vector2(-10.0, 0.0), mach_d + Vector2(-14.0, 8.0), Color(1.85, 0.34, 1.75, 0.52 * fade_t), 2.4, true)
		draw_set_transform(Vector2(total_front * 0.92, 0.0), 0.0, Vector2(0.28, 1.0))
		draw_arc(Vector2.ZERO, half_w * 1.58, 0.0, TAU, 32, Color(1.45, 2.05, 2.35, 0.58 * fade_t), 3.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 逆旋转保持大运车头与双 Doro 始终正向朝上（左行自动镜像，带竖直疾驰颠簸与冲锋倾角）
		var flip_x: float = -1.0 if direction.x < -0.15 else 1.0
		var drift_tilt: float = clampf(direction.y * 0.12, -0.12, 0.12) + (0.06 if direction.x >= 0.0 else -0.06)
		var rumble_y: float = sin(_traveled_px * 0.11) * 3.2
		var screen_down_local: Vector2 = Vector2(0.0, 1.0).rotated(-rotation)
		# 车底接地重压阴影（始终位于车头正下方）
		draw_set_transform(screen_down_local * (truck_h * 0.44 + rumble_y), -rotation, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, truck_w * 0.46, Color(0.02, 0.03, 0.06, 0.52 * fade_t))
		# 绘制实图抠出的大运卡车头 + 赛博金青发光轮廓 + 闪烁大灯
		draw_set_transform(screen_down_local * rumble_y, -rotation + drift_tilt, Vector2(flip_x, 1.0))
		var dst: Rect2 = Rect2(-truck_w * 0.5, -truck_h * 0.5, truck_w, truck_h)
		if truck_tex != null:
			draw_texture_rect(truck_tex, dst.grow(4.0), false, Color(0.55, 1.85, 2.35, 0.42 * fade_t))
			draw_texture_rect(truck_tex, dst, false, Color(1.12, 1.10, 1.08, 0.99 * fade_t))
		var hl_y: float = truck_h * 0.39
		var hl_x: float = truck_w * 0.36
		var hl_glow: Color = Color(2.25, 1.95, 0.55, 0.88 * fade_t)
		draw_circle(Vector2(-hl_x, hl_y), 10.5, Color(1.85, 1.55, 0.35, 0.34 * fade_t))
		draw_circle(Vector2(hl_x, hl_y), 10.5, Color(1.85, 1.55, 0.35, 0.34 * fade_t))
		draw_circle(Vector2(-hl_x, hl_y), 5.0, hl_glow)
		draw_circle(Vector2(hl_x, hl_y), 5.0, hl_glow)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# W01 暴击穿透新月剑气（3 层交错新月残影 + 锯齿电弧附刃 + 刃尖星芒）
		var fade: float = (1.0 - clampf((_traveled_px / maxf(max_range_px, 1.0) - 0.68) / 0.32, 0.0, 1.0)) * op
		if count >= 2:
			for i: int in range(1, count):
				var p_local: Vector2 = to_local(_trail_world_points[i - 1])
				var t: float = float(i) / float(count)
				var ghost_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, t * 0.36 * fade)
				draw_arc(p_local + Vector2(-12.0, 0.0), hit_radius_px * 0.96, -1.14, 1.14, 22, ghost_col, 8.5 * t, true)
		var wscale: float = clampf(hit_radius_px / 30.0, 0.85, 2.4)
		var rim_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.92 * fade)
		var magenta_rim: Color = Color(1.85, 0.28, 0.92, 0.62 * fade)
		var core_col: Color = Color(1.88, 2.25, 2.45, fade)
		draw_arc(Vector2(-15.0, 0.0), hit_radius_px * 1.06, -1.22, 1.22, 24, magenta_rim, 14.0 * wscale, true)
		draw_arc(Vector2(-12.0, 0.0), hit_radius_px, -1.18, 1.18, 24, rim_col, 11.0 * wscale, true)
		draw_arc(Vector2(-10.0, 0.0), hit_radius_px * 0.98, -1.04, 1.04, 24, core_col, 5.2 * wscale, true)
		# 剑气弧顶锯齿高压电丝
		var arc_bolt: PackedVector2Array = PackedVector2Array()
		for b: int in range(9):
			var ba: float = lerpf(-1.05, 1.05, float(b) / 8.0)
			var jit: float = sin(_traveled_px * 0.15 + float(b) * 2.8) * (4.5 * wscale)
			arc_bolt.append(Vector2(-10.0, 0.0) + Vector2.from_angle(ba) * (hit_radius_px + jit))
		draw_polyline(arc_bolt, Color(1.95, 1.72, 0.38, 0.92 * fade), 2.4 * wscale, true)
		# 剑锋前端星芒闪光
		var tip_pos: Vector2 = Vector2(-10.0 + hit_radius_px, 0.0)
		draw_line(tip_pos + Vector2(-10.0, 0.0), tip_pos + Vector2(12.0, 0.0), core_col, 2.8 * wscale, true)
		draw_line(tip_pos + Vector2(0.0, -10.0), tip_pos + Vector2(0.0, 10.0), core_col, 2.8 * wscale, true)

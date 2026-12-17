class_name SkillLoveMyselfEntity
extends Node2D
## 《爱你老己》（S12_LOVE_MYSELF）自爱续航 + 护盾泡泡 + 清弹 + 追踪粉红爱心轰炸技能实体：
## - 发动瞬间为自己点一杯续命奶茶：回复 12%→24% 最大生命，溢出治疗 + 基础盾量自动转为 5s 粉金护盾，提速 +22% 并返还 35% 冲刺 CD；
## - 立即消融主角身周 145px 内的非 Boss 敌方普通弹幕（拒绝内耗！）；
## - 主角头顶弹性弹出经典猫猫比心「爱你老己」全息卡面，周身召唤 4→8 枚发光粉红爱心环绕蓄势后自动追踪轰炸周围敌人！

const SOURCE_ID: StringName = &"S12_LOVE_MYSELF"
const ACTOR_VFX_PATH: String = "res://assets/art/vfx_s12_love_myself.png"
const CLEAR_BULLET_RADIUS_PX: float = 145.0
const CARD_POP_DURATION_SEC: float = 1.05
const SHIELD_DURATION_SEC: float = 5.0
const SPEED_BOOST_MULT: float = 1.22
const SPEED_BOOST_DURATION_SEC: float = 3.5
const DASH_CD_REFUND_RATIO: float = 0.35
const HEART_ORBIT_RADIUS_PX: float = 58.0
const HEART_SEEK_SPEED_PX: float = 640.0
const HEART_HIT_RADIUS_PX: float = 28.0
const HEART_KNOCKBACK: float = 135.0
const MAX_LIFETIME_SEC: float = 3.20

static var _cached_actor_tex: Texture2D = null

static func get_actor_vfx_texture() -> Texture2D:
	if _cached_actor_tex != null:
		return _cached_actor_tex
	if ResourceLoader.exists(ACTOR_VFX_PATH):
		var loaded: Resource = ResourceLoader.load(ACTOR_VFX_PATH)
		if loaded is Texture2D:
			_cached_actor_tex = loaded as Texture2D
			return _cached_actor_tex
	var abs_p: String = ProjectSettings.globalize_path(ACTOR_VFX_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_actor_tex = ImageTexture.create_from_image(img)
			return _cached_actor_tex
	_cached_actor_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_actor_tex

class _LoveHeartMissile extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var orbit_angle: float = 0.0
	var launch_delay: float = 0.35
	var launched: bool = false
	var finished: bool = false
	var age: float = 0.0
	var trail: Array[Vector2] = []
	var target: EnemyBase = null

signal completed(total_hits: int, heal_applied: float, shield_granted: float)

var heal_ratio: float = 0.12
var base_shield_hp: float = 10.0
var heart_count: int = 4
var heart_damage: float = 30.0
var crit_chance: float = 0.14

var _anchor_player: PlayerController = null
var _card_tex: Texture2D = null
var _hearts: Array[_LoveHeartMissile] = []
var _elapsed: float = 0.0
var _applied_self_care: bool = false
var _heal_applied: float = 0.0
var _shield_granted: float = 0.0
var _cleared_bullets: int = 0
var _total_hits: int = 0
var _finished: bool = false
var _bursts: Array[Vector3] = [] # (x, y, remaining_sec)

func configure(
	p_player: PlayerController,
	p_origin: Vector2,
	p_heal_ratio: float,
	p_base_shield: float,
	p_heart_count: int,
	p_heart_damage: float,
	p_crit_chance: float = 0.14
) -> void:
	_anchor_player = p_player
	global_position = p_origin
	heal_ratio = clampf(p_heal_ratio, 0.05, 0.50)
	base_shield_hp = maxf(p_base_shield, 4.0)
	heart_count = clampi(p_heart_count, 2, 10)
	heart_damage = maxf(p_heart_damage, 10.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 63
	_card_tex = get_actor_vfx_texture()
	_init_hearts()

func _ready() -> void:
	if _hearts.is_empty():
		_init_hearts()
	_apply_self_care_once()
	queue_redraw()

func _exit_tree() -> void:
	_hearts.clear()
	_bursts.clear()
	_anchor_player = null

func _init_hearts() -> void:
	_hearts.clear()
	for i: int in range(heart_count):
		var m: _LoveHeartMissile = _LoveHeartMissile.new()
		m.orbit_angle = (TAU * float(i)) / float(maxi(heart_count, 1))
		m.launch_delay = 0.34 + float(i) * 0.14
		m.pos = global_position + Vector2.from_angle(m.orbit_angle) * HEART_ORBIT_RADIUS_PX
		_hearts.append(m)

func _apply_self_care_once() -> void:
	if _applied_self_care:
		return
	_applied_self_care = true
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		var raw_heal: float = _anchor_player.max_hp * heal_ratio
		_heal_applied = _anchor_player.heal(raw_heal)
		var overflow: float = maxf(raw_heal - _heal_applied, 0.0)
		var shield_add: float = base_shield_hp + overflow
		_anchor_player.add_temp_shield(shield_add, SHIELD_DURATION_SEC)
		_shield_granted = shield_add
		_anchor_player.apply_vent_speed_boost(SPEED_BOOST_MULT, SPEED_BOOST_DURATION_SEC)
		_anchor_player.refund_dash_cooldown_ratio(DASH_CD_REFUND_RATIO)
	_cleared_bullets = _clear_nearby_normal_bullets()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -44.0),
			"爱你老己！",
			Color(1.42, 0.56, 1.06, 1.0),
			28
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			CLEAR_BULLET_RADIUS_PX,
			Color(2.05, 0.68, 1.48, 1.0),
			Color(2.15, 1.80, 0.56, 1.0),
			0.40
		)
		AudioManager.play_sfx(&"sfx_skill_love_shield", 0.05, 0.5, 0.08)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_love_myself(dt)

## 按战斗逻辑时间推进爱心环绕蓄势、自动追踪轰炸与粉色爆裂演出；全部结束当帧返回 true。
func step_love_myself(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	if not _applied_self_care:
		_apply_self_care_once()
	if _finished:
		return true

	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position

	_elapsed += dt
	for b_i: int in range(_bursts.size() - 1, -1, -1):
		var b: Vector3 = _bursts[b_i]
		b.z -= dt
		if b.z <= 0.0:
			_bursts.remove_at(b_i)
		else:
			_bursts[b_i] = b

	var alive_hearts: int = 0
	var enemies: Array[EnemyBase] = _collect_alive_enemies()
	for m: _LoveHeartMissile in _hearts:
		if m.finished:
			continue
		alive_hearts += 1
		m.age += dt
		if not m.launched:
			m.orbit_angle += dt * 4.6
			m.pos = global_position + Vector2.from_angle(m.orbit_angle) * HEART_ORBIT_RADIUS_PX
			if _elapsed >= m.launch_delay:
				m.launched = true
				m.target = _pick_target(m.pos, enemies)
				var init_dir: Vector2 = (m.target.global_position - m.pos).normalized() if (m.target != null and is_instance_valid(m.target)) else Vector2.from_angle(m.orbit_angle)
				m.vel = init_dir * HEART_SEEK_SPEED_PX
		else:
			if m.target == null or not is_instance_valid(m.target) or not m.target.is_alive():
				m.target = _pick_target(m.pos, enemies)
			if m.target != null and is_instance_valid(m.target):
				var desired: Vector2 = (m.target.global_position - m.pos).normalized() * HEART_SEEK_SPEED_PX
				m.vel = m.vel.lerp(desired, clampf(dt * 9.5, 0.0, 1.0))
				if m.vel.length_squared() > 1.0:
					m.vel = m.vel.normalized() * HEART_SEEK_SPEED_PX
			m.pos += m.vel * dt
			m.trail.append(m.pos)
			if m.trail.size() > 9:
				m.trail.remove_at(0)
			var hit_enemy: EnemyBase = _check_heart_collision(m, enemies)
			if hit_enemy != null:
				_detonate_heart(m, hit_enemy)
			elif m.age >= 2.2 or m.pos.distance_to(global_position) > 960.0:
				m.finished = true

	queue_redraw()
	if (alive_hearts == 0 and _bursts.is_empty() and _elapsed >= CARD_POP_DURATION_SEC) or _elapsed >= MAX_LIFETIME_SEC:
		_finished = true
		completed.emit(_total_hits, _heal_applied, _shield_granted)
		queue_free()
		return true
	return false

func get_heal_applied() -> float:
	return _heal_applied

func get_shield_granted() -> float:
	return _shield_granted

func get_cleared_bullet_count() -> int:
	return _cleared_bullets

func get_total_hits() -> int:
	return _total_hits

func _clear_nearby_normal_bullets() -> int:
	if not is_inside_tree():
		return 0
	var cleared: int = 0
	var r_sq: float = CLEAR_BULLET_RADIUS_PX * CLEAR_BULLET_RADIUS_PX
	var hazards: Array[Node] = get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP)
	for node: Node in hazards:
		if not (node is HazardBase) or not is_instance_valid(node):
			continue
		var hb: HazardBase = node as HazardBase
		if hb.is_boss or hb.is_contact_hazard or not hb.monitorable:
			continue
		if global_position.distance_squared_to(hb.global_position) > r_sq:
			continue
		VFXManager.spawn_hit_spark(hb.global_position, Color(2.05, 0.72, 1.48, 1.0), 0.45)
		if PoolManager.is_managed_node(hb):
			PoolManager.release_node(hb)
		else:
			hb.queue_free()
		cleared += 1
	return cleared

func _collect_alive_enemies() -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	if not is_inside_tree():
		return result
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node) and (node as EnemyBase).is_alive():
			result.append(node as EnemyBase)
	return result

func _pick_target(origin: Vector2, enemies: Array[EnemyBase]) -> EnemyBase:
	var best: EnemyBase = null
	var best_d2: float = 820.0 * 820.0
	for eb: EnemyBase in enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var d2: float = origin.distance_squared_to(eb.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = eb
	return best

func _check_heart_collision(m: _LoveHeartMissile, enemies: Array[EnemyBase]) -> EnemyBase:
	for eb: EnemyBase in enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var r: float = HEART_HIT_RADIUS_PX + eb.get_hit_radius_px()
		if m.pos.distance_squared_to(eb.global_position) <= r * r:
			return eb
	return null

func _detonate_heart(m: _LoveHeartMissile, target: EnemyBase) -> void:
	m.finished = true
	_total_hits += 1
	_bursts.append(Vector3(m.pos.x, m.pos.y, 0.28))
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		heart_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var push_dir: Vector2 = m.vel.normalized() if m.vel.length_squared() > 1.0 else Vector2.RIGHT
	if not target.is_boss_enemy:
		target.apply_knockback(push_dir * HEART_KNOCKBACK)
	DamagePipeline.process_damage(ctx, target)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(m.pos, Color(2.15, 0.72, 1.52, 1.0), 0.72)
		AudioManager.play_sfx(&"sfx_hit_normal", 0.05, -4.0, 0.08)

func _draw_heart_shape(center: Vector2, size_px: float, fill_col: Color, rim_col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 18
	for i: int in range(steps):
		var t: float = (TAU * float(i)) / float(steps)
		var hx: float = 16.0 * pow(sin(t), 3.0)
		var hy: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(center + Vector2(hx, hy) * (size_px / 16.0))
	draw_colored_polygon(pts, fill_col)
	pts.append(pts[0])
	draw_polyline(pts, rim_col, 2.0, true)

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0

	# 1. 主角周身柔美粉金自爱守护光环
	if _elapsed < 1.35:
		var u_aura: float = clampf(1.0 - _elapsed / 1.35, 0.0, 1.0)
		draw_arc(Vector2.ZERO, HEART_ORBIT_RADIUS_PX, 0.0, TAU, 44, Color(2.05, 0.72, 1.48, 0.55 * u_aura * alpha_scale), 2.4, true)

	# 2. 环绕 & 追踪粉红爱心弹 + 粉金丝带尾迹
	for m: _LoveHeartMissile in _hearts:
		if m.finished:
			continue
		if m.trail.size() >= 2:
			for t_i: int in range(1, m.trail.size()):
				var frac: float = float(t_i) / float(m.trail.size())
				var p0: Vector2 = m.trail[t_i - 1] - global_position
				var p1: Vector2 = m.trail[t_i] - global_position
				draw_line(p0, p1, Color(2.05, 0.68, 1.48, 0.65 * frac * alpha_scale), 4.6 * frac, true)
		var lp: Vector2 = m.pos - global_position
		draw_circle(lp, 16.0, Color(1.0, 0.48, 0.82, 0.22 * alpha_scale))
		_draw_heart_shape(
			lp,
			11.5,
			Color(2.15, 0.58, 1.28, 0.96 * alpha_scale),
			Color(2.30, 1.98, 0.85, 0.96 * alpha_scale)
		)

	# 3. 爱心命中粉金礼花爆裂圈
	for b: Vector3 in _bursts:
		var u_b: float = clampf(b.z / 0.28, 0.0, 1.0)
		var bp: Vector2 = Vector2(b.x, b.y) - global_position
		var br: float = lerpf(44.0, 12.0, u_b)
		draw_arc(bp, br, 0.0, TAU, 24, Color(2.15, 0.72, 1.48, 0.90 * u_b * alpha_scale), 3.0 * u_b, true)
		draw_circle(bp, br * 0.42, Color(2.25, 1.88, 0.82, 0.35 * u_b * alpha_scale))

	# 4. 主角头顶透明比心猫猫抠图显灵（无矩形卡框，粉金柔光轮廓）
	if _card_tex != null and _elapsed < CARD_POP_DURATION_SEC:
		var u_card: float = _elapsed / CARD_POP_DURATION_SEC
		var pop_scale: float = 1.0
		if u_card < 0.16:
			pop_scale = lerpf(0.32, 1.16, u_card / 0.16)
		elif u_card < 0.28:
			pop_scale = lerpf(1.16, 1.0, (u_card - 0.16) / 0.12)
		var card_alpha: float = 1.0 if u_card < 0.65 else clampf(1.0 - (u_card - 0.65) / 0.35, 0.0, 1.0)
		card_alpha *= 0.96 * alpha_scale
		var cat_sz: float = 118.0 * pop_scale
		var center_y: float = -108.0 - u_card * 14.0
		var tilt: float = sin(_elapsed * 11.0) * 0.05
		draw_set_transform(Vector2(0.0, center_y), tilt, Vector2.ONE)
		var rect: Rect2 = Rect2(-cat_sz * 0.5, -cat_sz * 0.5, cat_sz, cat_sz)
		draw_texture_rect(_card_tex, rect.grow(3.5), false, Color(2.05, 0.72, 1.48, 0.34 * card_alpha))
		draw_texture_rect(_card_tex, rect, false, Color(1.06, 1.05, 1.05, card_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

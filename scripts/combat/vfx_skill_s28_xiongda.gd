class_name SkillXiongdaHoldEntity
extends Node2D
## 《熊大大绷住时代》（S28_XIONGDA_HOLD）端坐护盾结界 + 轻松绷住爆破绝技实体：
## - 发动瞬间召唤端坐稳如泰山的【熊大】透明抠图护持主角 3.0s，赋予 16→36 临时护盾；
## - 期间每 0.5s 温和震退贴脸小怪（Lv.3+ 开场清扫近身普通敌弹）；
## - 结界圆满结束时释放暖金「轻松绷住！」大范围冲击波造成伤害与强击退（Lv.5 额外回复 6% 最大生命并扩大范围）。

const SOURCE_ID: StringName = &"S28_XIONGDA_HOLD"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s28_xiongda.png"
const HOLD_DURATION_SEC: float = 3.0
const FADE_TAIL_SEC: float = 0.38
const TOTAL_DURATION_SEC: float = 3.38
const REPEL_INTERVAL_SEC: float = 0.50
const REPEL_RADIUS_PX: float = 128.0
const REPEL_FORCE: float = 195.0
const BLAST_KNOCKBACK: float = 360.0

static var _cached_vfx_tex: Texture2D = null

static func get_xiongda_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 1, null, null)
	return _cached_vfx_tex

signal detonated(hit_count: int, shield_granted: float)
signal completed(hit_count: int)

var skill_level: int = 1
var shield_amount: float = 16.0
var blast_damage: float = 44.0
var blast_radius_px: float = 175.0
var crit_chance: float = 0.14

var _anchor_player: PlayerController = null
var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _repel_accum: float = 0.0
var _started: bool = false
var _detonated: bool = false
var _finished: bool = false
var _hit_count: int = 0
var _bullets_cleared: int = 0

func configure(
	p_player: PlayerController,
	p_level: int,
	p_shield: float,
	p_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.14
) -> void:
	_anchor_player = p_player
	skill_level = clampi(p_level, 1, 5)
	shield_amount = maxf(p_shield, 10.0)
	blast_damage = maxf(p_damage, 20.0)
	blast_radius_px = maxf(p_radius, 140.0) * (1.25 if skill_level >= 5 else 1.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position
	z_index = 62
	_vfx_tex = get_xiongda_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_xiongda_vfx_texture()
	_begin_hold()
	queue_redraw()

func _exit_tree() -> void:
	_anchor_player = null

func _begin_hold() -> void:
	if _started:
		return
	_started = true
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
		_anchor_player.add_temp_shield(shield_amount, HOLD_DURATION_SEC + 0.6)
	if skill_level >= 3:
		_clear_nearby_bullets()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -108.0), "轻松绷住!", Color(1.0, 0.84, 0.34, 1.0), 28)
		AudioManager.play_sfx(&"sfx_skill_love_shield", 0.05, 0.0, 0.06)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_xiongda(dt)

func step_xiongda(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	if not _started:
		_begin_hold()
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
	_elapsed += dt
	if not _detonated:
		_repel_accum += dt
		if _repel_accum >= REPEL_INTERVAL_SEC:
			_repel_accum -= REPEL_INTERVAL_SEC
			_pulse_repel()
		if _elapsed >= HOLD_DURATION_SEC:
			_trigger_detonate()
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_hit_count)
		queue_free()
		return true
	queue_redraw()
	return false

func has_detonated() -> bool:
	return _detonated

func get_hit_count() -> int:
	return _hit_count

func get_cleared_bullet_count() -> int:
	return _bullets_cleared

func _clear_nearby_bullets() -> void:
	if not is_inside_tree():
		return
	var r_sq: float = (REPEL_RADIUS_PX + 28.0) * (REPEL_RADIUS_PX + 28.0)
	for node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
		if not (node is HazardBase) or not is_instance_valid(node):
			continue
		var hb: HazardBase = node as HazardBase
		if hb.is_boss or hb.is_contact_hazard or not hb.monitorable:
			continue
		if global_position.distance_squared_to(hb.global_position) <= r_sq:
			if PoolManager.is_managed_node(hb):
				PoolManager.release_node(hb)
			else:
				hb.queue_free()
			_bullets_cleared += 1

func _pulse_repel() -> void:
	if not is_inside_tree():
		return
	for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, REPEL_RADIUS_PX + 24.0):
		if eb == null or not is_instance_valid(eb) or not eb.is_alive() or eb.is_boss_enemy:
			continue
		var delta_v: Vector2 = eb.global_position - global_position
		var dist: float = delta_v.length()
		if dist <= REPEL_RADIUS_PX + eb.get_hit_radius_px():
			var push: Vector2 = (delta_v / dist) if dist > 1.0 else Vector2.RIGHT
			eb.apply_knockback(push * REPEL_FORCE)

func _trigger_detonate() -> void:
	_detonated = true
	if skill_level >= 5 and _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		_anchor_player.heal(_anchor_player.max_hp * 0.06)
	if is_inside_tree():
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			blast_damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, blast_radius_px + 38.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			var dv: Vector2 = eb.global_position - global_position
			var d: float = dv.length()
			if d > blast_radius_px + eb.get_hit_radius_px():
				continue
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				_hit_count += 1
				var push_dir: Vector2 = (dv / d) if d > 1.0 else Vector2.RIGHT
				eb.apply_knockback(push_dir * BLAST_KNOCKBACK)
				if eb.stagger_enabled:
					eb.add_stagger_damage(20.0)
		VFXManager.spawn_aura_pulse(global_position, blast_radius_px, Color(1.68, 1.28, 0.32, 0.90), Color(0.42, 1.56, 1.82, 0.86), 0.34)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -76.0), "绷不住了爆!", Color(1.0, 0.88, 0.28, 1.0), 28)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.05, 0.5, 0.05)
	detonated.emit(_hit_count, shield_amount)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade: float = 1.0 if not _detonated else clampf(1.0 - (_elapsed - HOLD_DURATION_SEC) / FADE_TAIL_SEC, 0.0, 1.0)
	var a: float = fade * op
	if a <= 0.01:
		return

	if not _detonated:
		var pulse: float = 0.5 + 0.5 * sin(_elapsed * 6.0)
		var dome_r: float = lerpf(88.0, 96.0, pulse)
		var repel_u: float = clampf(_repel_accum / REPEL_INTERVAL_SEC, 0.0, 1.0)
		# 多层暖金翡翠六边形护盾力场（稳如泰山质感）
		draw_circle(Vector2.ZERO, dome_r, Color(0.95, 0.66, 0.18, 0.11 * a))
		draw_circle(Vector2.ZERO, dome_r * 0.64, Color(0.32, 0.88, 0.95, 0.07 * a))
		# 旋转六边形能量护盾外框 + 顶角晶棱
		var hex_rot: float = _elapsed * 0.65
		var hex_pts: PackedVector2Array = PackedVector2Array()
		for hi: int in range(7):
			var ha: float = hex_rot + float(hi % 6) * (TAU / 6.0)
			hex_pts.append(Vector2.from_angle(ha) * (dome_r * 1.04))
		draw_polyline(hex_pts, Color(1.64, 1.24, 0.34, 0.68 * a), 2.8, true)
		for hi2: int in range(6):
			var ha2: float = hex_rot + float(hi2) * (TAU / 6.0)
			var hdir: Vector2 = Vector2.from_angle(ha2)
			draw_circle(hdir * (dome_r * 1.04), 4.2, Color(1.74, 1.56, 0.72, 0.86 * a))
			draw_line(hdir * (dome_r * 0.82), hdir * (dome_r * 1.02), Color(1.62, 1.22, 0.36, 0.44 * a), 1.6, true)
		# 主护盾光环 + 青色倒计时外圈
		draw_arc(Vector2.ZERO, dome_r, 0.0, TAU, 36, Color(1.68, 1.32, 0.36, 0.80 * a), 3.0, true)
		var prog: float = clampf(_elapsed / HOLD_DURATION_SEC, 0.0, 1.0)
		draw_arc(Vector2.ZERO, dome_r + 12.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - prog), 36, Color(0.42, 1.58, 1.85, 0.84 * a), 2.8, true)
		# 每 0.5s 震退脉冲外扩涟漪（让震退肉眼可见！）
		var rep_r: float = lerpf(dome_r * 0.65, REPEL_RADIUS_PX, 1.0 - pow(1.0 - repel_u, 2.0))
		draw_arc(Vector2.ZERO, rep_r, 0.0, TAU, 32, Color(1.65, 1.34, 0.48, (1.0 - repel_u) * 0.56 * a), 2.6, true)
		# 6 颗缓升暖金护持光粒
		for mi: int in range(6):
			var ma: float = float(mi) * (TAU / 6.0) + _elapsed * 1.1
			var rise: float = fmod(_elapsed * 0.65 + float(mi) * 0.17, 1.0)
			var mp: Vector2 = Vector2.from_angle(ma) * (dome_r * 0.78) + Vector2(0.0, -rise * 42.0)
			draw_circle(mp, 3.6 * (1.0 - rise * 0.5), Color(1.72, 1.48, 0.48, (1.0 - rise) * 0.78 * a))
	else:
		var u: float = clampf((_elapsed - HOLD_DURATION_SEC) / FADE_TAIL_SEC, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - u, 2.6)
		var bf: float = (1.0 - u) * op
		draw_circle(Vector2.ZERO, blast_radius_px * (0.28 + 0.76 * eased), Color(1.0, 0.74, 0.24, 0.12 * bf))
		draw_arc(Vector2.ZERO, blast_radius_px * (0.30 + 0.78 * eased), 0.0, TAU, 36, Color(1.72, 1.36, 0.36, 0.90 * bf), 5.6, true)
		draw_arc(Vector2.ZERO, blast_radius_px * (0.18 + 0.62 * eased), 0.0, TAU, 28, Color(0.42, 1.60, 1.85, 0.78 * bf), 3.2, true)
		for rk: int in range(10):
			var ra: float = float(rk) * (TAU / 10.0) + 0.2
			var rd: Vector2 = Vector2.from_angle(ra)
			draw_line(rd * (blast_radius_px * 0.35), rd * (blast_radius_px * (0.48 + 0.56 * eased)), Color(1.72, 1.44, 0.52, 0.66 * bf), 2.8, true)

	if _vfx_tex != null:
		var float_y: float = -82.0 + sin(_elapsed * 3.8) * 5.0
		var sz: float = 112.0
		var dst: Rect2 = Rect2(-sz * 0.5, float_y - sz * 0.5, sz, sz)
		draw_circle(Vector2(0.0, float_y), sz * 0.44, Color(0.16, 0.10, 0.04, 0.36 * a))
		draw_texture_rect(_vfx_tex, dst.grow(3.5), false, Color(1.68, 1.26, 0.34, 0.42 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.05, 1.02, 0.96 * a))

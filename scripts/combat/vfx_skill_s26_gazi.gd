class_name SkillGaziStealDogEntity
extends Node2D
## 《嘎子偷狗》（S26_GAZI_STEAL_DOG）抱狗狂奔穿透顺手牵羊绝技实体：
## - 召唤抱着哈士奇狂奔的【嘎子哥】透明抠图沿弧线高速横穿敌群；
## - 沿途穿透撞击敌人造成伤害与击退，每命中目标顺手偷取额外金币（单次上限 4→12）并掉落额外翠绿经验球；
## - Lv.5 质变提速并在终点额外爆出 2 颗翠绿经验球。

const SOURCE_ID: StringName = &"S26_GAZI_STEAL_DOG"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s26_gazi.png"
const FLIGHT_DURATION_SEC: float = 1.05
const FADE_TAIL_SEC: float = 0.25
const TOTAL_DURATION_SEC: float = 1.30
const HIT_RADIUS_PX: float = 98.0
const KNOCKBACK_FORCE: float = 230.0
const SPRINT_DISTANCE_PX: float = 740.0

static var _cached_vfx_tex: Texture2D = null

static func get_gazi_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 1, null, null)
	return _cached_vfx_tex

signal completed(hit_count: int, stolen_gold: int, bonus_orbs: int)

var skill_level: int = 1
var hit_damage: float = 42.0
var max_steal_gold: int = 4
var crit_chance: float = 0.14

var _run_state: RunState = null
var _level_up_manager: Node = null
var _vfx_tex: Texture2D = null
var _start_pos: Vector2 = Vector2.ZERO
var _end_pos: Vector2 = Vector2.ZERO
var _perp_vec: Vector2 = Vector2.UP
var _face_sign: float = 1.0
var _elapsed: float = 0.0
var _finished: bool = false
var _hit_ids: Dictionary = {}
var _hit_count: int = 0
var _stolen_gold: int = 0
var _bonus_orbs: int = 0
var _trail_pts: Array[Vector2] = []
var _lv5_orbs_dropped: bool = false

func configure(
	p_origin: Vector2,
	p_dir: Vector2,
	p_level: int,
	p_damage: float,
	p_max_gold: int,
	p_crit_chance: float,
	p_run_state: RunState,
	p_level_up_manager: Node
) -> void:
	skill_level = clampi(p_level, 1, 5)
	hit_damage = maxf(p_damage, 16.0)
	max_steal_gold = maxi(p_max_gold, 2)
	crit_chance = maxf(p_crit_chance, 0.0)
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager
	var dir: Vector2 = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.RIGHT
	_face_sign = -1.0 if dir.x < -0.05 else 1.0
	var dist: float = SPRINT_DISTANCE_PX * (1.14 if skill_level >= 5 else 1.0)
	_start_pos = p_origin - dir * (dist * 0.28)
	_end_pos = p_origin + dir * (dist * 0.72)
	_perp_vec = Vector2(-dir.y, dir.x)
	global_position = _start_pos
	z_index = 66
	_vfx_tex = get_gazi_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_gazi_vfx_texture()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -72.0), "注意看,这个男人叫嘎子!", Color(1.0, 0.88, 0.28, 1.0), 26)
		AudioManager.play_sfx(&"sfx_dash", 0.06, 0.5, 0.04)
	queue_redraw()

func _exit_tree() -> void:
	_hit_ids.clear()
	_trail_pts.clear()
	_run_state = null
	_level_up_manager = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_gazi(dt)

func step_gazi(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	var t: float = clampf(_elapsed / FLIGHT_DURATION_SEC, 0.0, 1.0)
	var arc_offset: float = sin(t * PI) * 58.0
	global_position = _start_pos.lerp(_end_pos, t) + _perp_vec * arc_offset
	if _elapsed <= FLIGHT_DURATION_SEC:
		_trail_pts.append(global_position)
		if _trail_pts.size() > 10:
			_trail_pts.remove_at(0)
		_check_hits()
	elif skill_level >= 5 and not _lv5_orbs_dropped:
		_lv5_orbs_dropped = true
		_spawn_bonus_xp_orb(global_position + Vector2(-28.0, 10.0), 12)
		_spawn_bonus_xp_orb(global_position + Vector2(28.0, -10.0), 12)
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_hit_count, _stolen_gold, _bonus_orbs)
		queue_free()
		return true
	queue_redraw()
	return false

func get_hit_count() -> int:
	return _hit_count

func get_stolen_gold() -> int:
	return _stolen_gold

func get_bonus_orb_count() -> int:
	return _bonus_orbs

func _check_hits() -> void:
	if not is_inside_tree():
		return
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		hit_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), global_position, HIT_RADIUS_PX + 36.0)
	var sprint_dir: Vector2 = (_end_pos - _start_pos).normalized()
	for eb: EnemyBase in nearby:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var iid: int = eb.get_instance_id()
		if _hit_ids.has(iid):
			continue
		if global_position.distance_to(eb.global_position) > HIT_RADIUS_PX + eb.get_hit_radius_px():
			continue
		_hit_ids[iid] = true
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			_hit_count += 1
			eb.apply_knockback(sprint_dir * KNOCKBACK_FORCE)
			if _stolen_gold < max_steal_gold:
				var steal_step: int = 2 if skill_level >= 3 else 1
				var add_gold: int = mini(steal_step, max_steal_gold - _stolen_gold)
				_stolen_gold += add_gold
				if _run_state != null:
					_run_state.gold += add_gold
				if _hit_count <= 2:
					VFXManager.spawn_comic_pop(eb.global_position + Vector2(0.0, -34.0), "+%dG 顺走!" % add_gold, Color(1.0, 0.90, 0.30, 1.0), 20)
			if _bonus_orbs < 2:
				_spawn_bonus_xp_orb(eb.global_position, 8)
			VFXManager.spawn_hit_spark(eb.global_position, Color(1.65, 1.38, 0.34, 1.0), 0.58)

func _spawn_bonus_xp_orb(pos: Vector2, xp_val: int) -> void:
	if _level_up_manager != null and is_instance_valid(_level_up_manager) and _level_up_manager.has_method(&"spawn_xp_orb"):
		_level_up_manager.call(&"spawn_xp_orb", pos, xp_val, Vector2(0.0, -40.0))
		_bonus_orbs += 1

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade: float = 1.0 if _elapsed < FLIGHT_DURATION_SEC else clampf(1.0 - (_elapsed - FLIGHT_DURATION_SEC) / FADE_TAIL_SEC, 0.0, 1.0)
	var a: float = fade * op
	if a <= 0.01:
		return

	var sprint_dir: Vector2 = (_end_pos - _start_pos).normalized()
	var back_dir: Vector2 = -sprint_dir
	var perp: Vector2 = Vector2(-sprint_dir.y, sprint_dir.x)

	# 1. 多层次漫画疾奔气浪带 + 蓬松漫画尘烟 + 飞溅顺手金币星芒
	for i: int in range(1, _trail_pts.size()):
		var u: float = float(i) / float(_trail_pts.size())
		var p0: Vector2 = _trail_pts[i - 1] - global_position
		var p1: Vector2 = _trail_pts[i] - global_position
		draw_line(p0, p1, Color(1.48, 0.96, 0.22, 0.30 * u * a), 28.0 * u, true)
		draw_line(p0, p1, Color(1.68, 1.44, 0.44, 0.62 * u * a), 8.0 * u, true)
		if (i & 1) == 0:
			var puff_r: float = lerpf(16.0, 7.0, u)
			var puff_p: Vector2 = p0 + Vector2(0.0, 36.0) + perp * (sin(float(i) * 2.1) * 8.0)
			draw_circle(puff_p, puff_r, Color(0.95, 0.90, 0.78, 0.30 * u * a))
			draw_circle(puff_p + Vector2(puff_r * 0.45, -3.0), puff_r * 0.68, Color(1.0, 0.96, 0.86, 0.26 * u * a))
			# 飞出的闪亮小金币粒
			var coin_p: Vector2 = p0 + perp * (sin(_elapsed * 12.0 + float(i) * 1.9) * 26.0) + Vector2(0.0, -14.0)
			draw_circle(coin_p, 4.8 * u, Color(1.68, 1.42, 0.30, 0.86 * u * a))
			draw_arc(coin_p, 4.8 * u, 0.0, TAU, 10, Color(0.32, 0.18, 0.04, 0.75 * u * a), 1.2, true)

	# 2. 紧跟人物的 5 条高速漫画风切速度线
	for sl: int in range(5):
		var lane: float = (float(sl) - 2.0) * 19.0
		var sl_len: float = 75.0 + float((sl * 37) % 55)
		var sl_start: Vector2 = perp * lane + back_dir * 26.0
		var sl_end: Vector2 = sl_start + back_dir * sl_len
		draw_line(sl_start, sl_end, Color(1.68, 1.54, 0.88, 0.56 * a), 2.2, true)

	# 3. 脚底椭圆奔跑投影
	draw_set_transform(Vector2(0.0, 52.0), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 48.0, Color(0.04, 0.03, 0.08, 0.42 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 抱着哈士奇狂奔的嘎子哥抠图（奔跑颠簸 + 朝向镜像 + 金辉清晰背衬）
	if _vfx_tex != null:
		var bob_y: float = -absf(sin(_elapsed * 19.0)) * 16.0
		var tilt: float = (0.10 + sin(_elapsed * 19.0) * 0.07) * _face_sign
		var sz: float = 152.0 if skill_level < 5 else 170.0
		draw_set_transform(Vector2(0.0, bob_y - 10.0), tilt, Vector2(_face_sign, 1.0))
		var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
		draw_texture_rect(_vfx_tex, dst.grow(4.0), false, Color(1.64, 1.32, 0.34, 0.44 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.05, 1.02, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

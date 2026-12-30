class_name SkillChineseCanFlyEntity
extends Node2D
## 《中国人能飞》（S30_CHINESE_CAN_FLY）揽佬起飞音爆走廊 + 腾空提速绝技实体：
## - 发动瞬间赋予主角 3.2s（Lv.5 为 4.2s）腾空增益：移速 +22%、攻速 +16%（Lv.5 附带暴击 +12%）；
## - 墨镜【揽佬】透明抠图斜掠战场高速起飞，沿飞行走廊依次引爆 4→6 发红金孟菲斯重低音音爆！

const SOURCE_ID: StringName = &"S30_CHINESE_CAN_FLY"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s30_fly.png"
const FLIGHT_DURATION_SEC: float = 1.05
const FADE_TAIL_SEC: float = 0.35
const TOTAL_DURATION_SEC: float = 1.40
const CORRIDOR_LENGTH_PX: float = 720.0
const BLAST_RADIUS_PX: float = 124.0
const SPEED_BOOST_MULT: float = 1.22
const ATK_SPEED_BONUS: float = 0.16

static var _cached_vfx_tex: Texture2D = null

static func get_fly_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_vfx_tex

signal blast_triggered(index: int, hit_count: int)
signal completed(total_hits: int, blasts_fired: int)

var skill_level: int = 1
var blast_damage: float = 36.0
var blast_count: int = 4
var crit_chance: float = 0.14

var _player: PlayerController = null
var _weapon_controller: Node = null
var _vfx_tex: Texture2D = null
var _start_pos: Vector2 = Vector2.ZERO
var _end_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _buff_applied: bool = false
var _blasts_fired: int = 0
var _total_hits: int = 0
var _finished: bool = false
var _blast_rings: Array[Vector3] = [] # (x, y, age)
var _enemy_hit_counts: Dictionary = {}

func configure(
	p_player: PlayerController,
	p_weapon_controller: Node,
	p_origin: Vector2,
	p_dir: Vector2,
	p_level: int,
	p_damage: float,
	p_blast_count: int,
	p_crit_chance: float = 0.14
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	skill_level = clampi(p_level, 1, 5)
	blast_damage = maxf(p_damage, 16.0)
	blast_count = clampi(p_blast_count, 3, 7)
	crit_chance = maxf(p_crit_chance, 0.0)
	var dir: Vector2 = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2(0.86, -0.50).normalized()
	_start_pos = p_origin - dir * (CORRIDOR_LENGTH_PX * 0.25)
	_end_pos = p_origin + dir * (CORRIDOR_LENGTH_PX * 0.75)
	global_position = _start_pos
	z_index = 68
	_vfx_tex = get_fly_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_fly_vfx_texture()
	_apply_liftoff_buff()
	queue_redraw()

func _exit_tree() -> void:
	_blast_rings.clear()
	_enemy_hit_counts.clear()
	_player = null
	_weapon_controller = null

func _apply_liftoff_buff() -> void:
	if _buff_applied:
		return
	_buff_applied = true
	var dur: float = 4.2 if skill_level >= 5 else 3.2
	if _player != null and is_instance_valid(_player) and not _player.is_dead:
		_player.apply_vent_speed_boost(SPEED_BOOST_MULT, dur)
		if skill_level >= 5:
			_player.apply_temp_crit_boost(0.12, dur)
	if _weapon_controller != null and is_instance_valid(_weapon_controller) and _weapon_controller.has_method(&"apply_temp_attack_speed_boost"):
		_weapon_controller.call(&"apply_temp_attack_speed_boost", ATK_SPEED_BONUS, dur)
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -82.0), "中国人能飞!!", Color(1.0, 0.82, 0.26, 1.0), 30)
		AudioManager.play_sfx(&"sfx_wpn_truck", 0.06, -1.0, 0.06)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_fly(dt)

func step_fly(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	if not _buff_applied:
		_apply_liftoff_buff()
	_elapsed += dt
	var u: float = clampf(_elapsed / FLIGHT_DURATION_SEC, 0.0, 1.0)
	global_position = _start_pos.lerp(_end_pos, u)

	for i: int in range(_blast_rings.size() - 1, -1, -1):
		var br: Vector3 = _blast_rings[i]
		br.z += dt
		if br.z >= 0.42:
			_blast_rings.remove_at(i)
		else:
			_blast_rings[i] = br

	while _blasts_fired < blast_count:
		var threshold: float = (float(_blasts_fired) + 0.45) / float(blast_count)
		if u < threshold:
			break
		var b_pos: Vector2 = _start_pos.lerp(_end_pos, clampf(threshold, 0.05, 0.96))
		_detonate_bass_blast(b_pos, _blasts_fired)
		_blasts_fired += 1

	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_total_hits, _blasts_fired)
		queue_free()
		return true
	queue_redraw()
	return false

func get_total_hits() -> int:
	return _total_hits

func get_blasts_fired() -> int:
	return _blasts_fired

func _detonate_bass_blast(world_pos: Vector2, idx: int) -> void:
	_blast_rings.append(Vector3(world_pos.x, world_pos.y, 0.0))
	var hits: int = 0
	if is_inside_tree():
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), world_pos, BLAST_RADIUS_PX + 34.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			if world_pos.distance_to(eb.global_position) > BLAST_RADIUS_PX + eb.get_hit_radius_px():
				continue
			var iid: int = eb.get_instance_id()
			var prev_hits: int = int(_enemy_hit_counts.get(iid, 0))
			var overlap_mult: float = 1.0 if prev_hits == 0 else 0.62
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				SOURCE_ID,
				blast_damage * overlap_mult,
				crit_chance,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				true
			)
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				_enemy_hit_counts[iid] = prev_hits + 1
				hits += 1
				var push: Vector2 = (eb.global_position - world_pos).normalized()
				eb.apply_knockback((push if push.length_squared() > 0.01 else Vector2.UP) * 195.0)
		VFXManager.spawn_hit_spark(world_pos, Color(1.72, 0.44, 0.34, 1.0), 0.62)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.08, -2.0, 0.04)
	_total_hits += hits
	blast_triggered.emit(idx, hits)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade: float = 1.0 if _elapsed < FLIGHT_DURATION_SEC else clampf(1.0 - (_elapsed - FLIGHT_DURATION_SEC) / FADE_TAIL_SEC, 0.0, 1.0)
	var a: float = fade * op
	var flight_vec: Vector2 = _end_pos - _start_pos
	var dir: Vector2 = flight_vec.normalized() if flight_vec.length_squared() > 1.0 else Vector2.RIGHT
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var face_sign: float = -1.0 if dir.x < -0.05 else 1.0

	# 1. 动态锥形超音速喷气尾流 + 双重马赫激波锥（告别拉满全屏的僵硬火车轨！）
	var traveled_len: float = (global_position - _start_pos).length()
	var wake_len: float = minf(traveled_len, 260.0)
	if wake_len > 14.0 and a > 0.01:
		var back_pt: Vector2 = -dir * wake_len
		# 宽幅红金音爆喷气锥
		var outer_cone: PackedVector2Array = PackedVector2Array([
			perp * 26.0,
			-perp * 26.0,
			back_pt - perp * 4.0,
			back_pt + perp * 4.0,
		])
		draw_colored_polygon(outer_cone, Color(1.52, 0.32, 0.28, 0.24 * a))
		var inner_cone: PackedVector2Array = PackedVector2Array([
			perp * 11.0,
			-perp * 11.0,
			back_pt * 0.72 - perp * 2.0,
			back_pt * 0.72 + perp * 2.0,
		])
		draw_colored_polygon(inner_cone, Color(1.74, 1.42, 0.36, 0.38 * a))
		# 双层 V 字白色音障激波锥（随飞行脉动）
		for ci: int in range(2):
			var c_off: float = 28.0 + float(ci) * 52.0 + fmod(_elapsed * 180.0, 28.0)
			if c_off < wake_len:
				var tip: Vector2 = -dir * (c_off - 22.0)
				var wing_l: Vector2 = -dir * (c_off + 26.0) + perp * (44.0 + float(ci) * 16.0)
				var wing_r: Vector2 = -dir * (c_off + 26.0) - perp * (44.0 + float(ci) * 16.0)
				var c_col: Color = Color(1.76, 1.66, 1.18, (0.68 - float(ci) * 0.22) * a)
				draw_polyline(PackedVector2Array([wing_l, tip, wing_r]), c_col, 3.2 - float(ci) * 0.8, true)

	# 2. 孟菲斯重低音音爆多环波纹 + 放射声浪尖刺
	for br: Vector3 in _blast_rings:
		var bu: float = clampf(br.z / 0.42, 0.0, 1.0)
		var be: float = 1.0 - pow(1.0 - bu, 2.4)
		var bf: float = (1.0 - bu * bu) * op
		var lp: Vector2 = Vector2(br.x, br.y) - global_position
		var r: float = BLAST_RADIUS_PX * (0.28 + 0.80 * be)
		draw_circle(lp, r * 0.82, Color(1.0, 0.38, 0.22, 0.14 * bf))
		draw_arc(lp, r, 0.0, TAU, 32, Color(1.74, 1.36, 0.34, 0.88 * bf), lerpf(5.4, 1.5, bu), true)
		draw_arc(lp, r * 0.72, bu * 2.2, bu * 2.2 + PI * 1.35, 24, Color(1.68, 0.38, 0.44, 0.74 * bf), 3.0, true)
		for sk: int in range(8):
			var sa: float = float(sk) * (TAU / 8.0) + bu * 0.4
			var sdir: Vector2 = Vector2.from_angle(sa)
			draw_line(lp + sdir * (r * 0.62), lp + sdir * (r * 1.08), Color(1.74, 1.48, 0.46, 0.66 * bf), 2.4, true)

	# 3. 凌空飞驰的墨镜揽佬透明抠图（带地面阴影与正确飞行朝向）
	if _vfx_tex != null and a > 0.01:
		var soar_u: float = clampf(_elapsed / FLIGHT_DURATION_SEC, 0.0, 1.0)
		var soar_y: float = -36.0 - sin(soar_u * PI) * 44.0
		# 地面透视阴影
		draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, lerpf(42.0, 26.0, sin(soar_u * PI)), Color(0.04, 0.02, 0.06, 0.34 * a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sz: float = 144.0
		draw_set_transform(Vector2(0.0, soar_y), -0.14 * face_sign, Vector2(face_sign, 1.0))
		var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
		draw_texture_rect(_vfx_tex, dst.grow(4.0), false, Color(1.72, 1.36, 0.34, 0.44 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.05, 1.02, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

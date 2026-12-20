class_name SkillNoSuchPersonEntity
extends Node2D
## 《查无此人》（S18_NO_SUCH_PERSON）档案注销抹除 + 主角存在隐匿绝技实体：
## - 发动瞬间赋予主角 1.0→1.65s「查无此人」隐匿无敌相位（半透明故障剪影 + 移速 +22%）；
## - 同步检索 660px 内最多 3→7 名高危/残血敌军，浮现透明抠图西装大佬虚影与红色扫描框；
## - 0.42s 后盖下【查无此人】注销红章：低于斩杀线（38%→62%）的普通怪直接档案抹除秒杀，其余目标与精英/Boss 承受高额抹除伤害、3.0s +25% 易伤、2.0s -40% 震缓与高额失衡削减。

const SOURCE_ID: StringName = &"S18_NO_SUCH_PERSON"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s18_no_such_person.png"
const LOCK_RANGE_PX: float = 660.0
const SCAN_DURATION_SEC: float = 0.42
const TOTAL_DURATION_SEC: float = 1.06
const VULN_MULTIPLIER: float = 1.18
const VULN_DURATION_SEC: float = 3.0
const SLOW_MULTIPLIER: float = 0.60
const SLOW_DURATION_SEC: float = 2.0
const STAGGER_DAMAGE: float = 28.0
const VANISH_SPEED_MULT: float = 1.22

static var _cached_vfx_tex: Texture2D = null

static func get_no_such_person_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	if ResourceLoader.exists(VFX_TEXTURE_PATH):
		var loaded: Resource = ResourceLoader.load(VFX_TEXTURE_PATH)
		if loaded is Texture2D:
			_cached_vfx_tex = loaded as Texture2D
			return _cached_vfx_tex
	var abs_p: String = ProjectSettings.globalize_path(VFX_TEXTURE_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_vfx_tex = ImageTexture.create_from_image(img)
			return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 3, null, null)
	return _cached_vfx_tex

class _StampedRecord extends RefCounted:
	var target: EnemyBase = null
	var world_pos: Vector2 = Vector2.ZERO
	var was_executed: bool = false
	var was_hit: bool = false

signal stamped(erased_count: int, damaged_count: int)
signal completed(erased_count: int, damaged_count: int)

var skill_level: int = 1
var max_targets: int = 3
var execute_hp_ratio: float = 0.38
var erasure_damage: float = 68.0
var vanish_duration_sec: float = 1.0
var crit_chance: float = 0.14

var _anchor_player: PlayerController = null
var _vfx_tex: Texture2D = null
var _records: Array[_StampedRecord] = []
var _elapsed: float = 0.0
var _started: bool = false
var _stamped: bool = false
var _finished: bool = false
var _erased_count: int = 0
var _damaged_count: int = 0

func configure(
	p_player: PlayerController,
	p_origin: Vector2,
	p_level: int,
	p_max_targets: int,
	p_execute_ratio: float,
	p_damage: float,
	p_vanish_sec: float,
	p_crit_chance: float = 0.14
) -> void:
	_anchor_player = p_player
	global_position = p_origin
	skill_level = clampi(p_level, 1, 5)
	max_targets = clampi(p_max_targets, 1, 10)
	execute_hp_ratio = clampf(p_execute_ratio, 0.20, 0.75)
	erasure_damage = maxf(p_damage, 20.0)
	vanish_duration_sec = clampf(p_vanish_sec, 0.5, 2.5)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 70
	_vfx_tex = get_no_such_person_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_no_such_person_vfx_texture()
	_begin_dossier_scan()
	queue_redraw()

func _exit_tree() -> void:
	_records.clear()
	_anchor_player = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_erasure(dt)

## 推进档案检索、盖章注销斩杀与故障残影淡出（实机与测试共用）。
func step_erasure(dt: float) -> void:
	if _finished or dt <= 0.0:
		return
	_elapsed += dt
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
	if not _stamped:
		for rec: _StampedRecord in _records:
			if rec.target != null and is_instance_valid(rec.target) and rec.target.is_alive():
				rec.world_pos = rec.target.global_position
		if _elapsed >= SCAN_DURATION_SEC:
			_execute_stamp()
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_erased_count, _damaged_count)
		queue_free()
		return
	queue_redraw()

func get_locked_count() -> int:
	return _records.size()

func has_stamped() -> bool:
	return _stamped

func get_erased_count() -> int:
	return _erased_count

func get_damaged_count() -> int:
	return _damaged_count

func _begin_dossier_scan() -> void:
	if _started:
		return
	_started = true
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
		_anchor_player.apply_vanish_phase(vanish_duration_sec, VANISH_SPEED_MULT)
		if is_inside_tree():
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -138.0), "查无此人·隐匿!", Color(0.62, 0.94, 1.0, 1.0), 28)
			AudioManager.play_sfx(&"sfx_graze", 0.05, 0.5, 0.04)

	if not is_inside_tree():
		return
	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), global_position, LOCK_RANGE_PX)
	var scored: Array[Dictionary] = []
	for eb: EnemyBase in nearby:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var dist: float = global_position.distance_to(eb.global_position)
		if dist > LOCK_RANGE_PX + eb.get_hit_radius_px():
			continue
		var is_elite: bool = eb.enemy_data != null and eb.enemy_data.is_elite
		var hp_ratio: float = eb.current_hp / maxf(eb.max_hp, 1.0)
		var can_exec: bool = (not eb.is_boss_enemy) and (not is_elite) and (hp_ratio <= execute_hp_ratio)
		var prio: float = 0.0
		if can_exec:
			prio += 600.0 + (1.0 - hp_ratio) * 180.0
		elif eb.is_boss_enemy or is_elite:
			prio += 420.0
		else:
			prio += 200.0 + minf(eb.max_hp, 240.0)
		prio -= dist * 0.25
		scored.append({"enemy": eb, "prio": prio})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["prio"]) > float(b["prio"])
	)
	var limit: int = mini(max_targets, scored.size())
	for i: int in range(limit):
		var eb: EnemyBase = scored[i]["enemy"] as EnemyBase
		var rec: _StampedRecord = _StampedRecord.new()
		rec.target = eb
		rec.world_pos = eb.global_position
		_records.append(rec)

func _execute_stamp() -> void:
	_stamped = true
	if not is_inside_tree():
		stamped.emit(0, 0)
		return

	var pop_budget: int = 0
	for rec: _StampedRecord in _records:
		var eb: EnemyBase = rec.target
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		rec.world_pos = eb.global_position
		var is_elite: bool = eb.enemy_data != null and eb.enemy_data.is_elite
		var hp_ratio: float = eb.current_hp / maxf(eb.max_hp, 1.0)
		var should_execute: bool = (not eb.is_boss_enemy) and (not is_elite) and (hp_ratio <= execute_hp_ratio)

		var deal_dmg: float = (eb.current_hp + 60.0) if should_execute else erasure_damage
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			deal_dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			rec.was_hit = true
			_damaged_count += 1
			if should_execute or not eb.is_alive():
				rec.was_executed = true
				_erased_count += 1
				if pop_budget < 2:
					pop_budget += 1
					VFXManager.spawn_comic_pop(rec.world_pos + Vector2(0.0, -44.0), "查无此人!", Color(1.0, 0.34, 0.46, 1.0), 30)
			else:
				eb.apply_vulnerability(VULN_MULTIPLIER, VULN_DURATION_SEC)
				eb.apply_frost_slow(SLOW_MULTIPLIER, SLOW_DURATION_SEC)
				if eb.stagger_enabled:
					eb.add_stagger_damage(STAGGER_DAMAGE)

	if _damaged_count > 0:
		VFXManager.add_camera_trauma(0.18)
		AudioManager.play_sfx(&"sfx_skill_stamp_erase", 0.04, 1.0, 0.08)
	stamped.emit(_erased_count, _damaged_count)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_out: float = 1.0 if _elapsed < 0.72 else clampf(1.0 - (_elapsed - 0.72) / (TOTAL_DURATION_SEC - 0.72), 0.0, 1.0)

	# 1. 主角脚下「查无此人」隐匿相位故障虚线环 + 悬浮抠图大佬全息审定影像
	var self_alpha: float = fade_out * op
	var spin: float = _elapsed * 4.5
	for seg: int in range(6):
		var a0: float = spin + float(seg) * (TAU / 6.0)
		draw_arc(Vector2.ZERO, 44.0, a0, a0 + 0.58, 12, Color(0.54, 1.85, 2.35, 0.72 * self_alpha), 2.4, true)

	if _vfx_tex != null:
		var pop_in: float = clampf(_elapsed / 0.14, 0.0, 1.0)
		var hover_y: float = -76.0 - sin(pop_in * PI * 0.5) * 14.0
		var sz: float = lerpf(62.0, 96.0, 1.0 - pow(1.0 - pop_in, 3.0))
		var dst: Rect2 = Rect2(-sz * 0.5, hover_y - sz * 0.5, sz, sz)
		# 全息红蓝微错位故障投影 + 透明抠图人物主体
		draw_texture_rect(_vfx_tex, Rect2(dst.position + Vector2(-4.0, 0.0), dst.size), false, Color(2.1, 0.28, 0.44, 0.34 * self_alpha))
		draw_texture_rect(_vfx_tex, Rect2(dst.position + Vector2(4.0, 0.0), dst.size), false, Color(0.28, 1.85, 2.35, 0.30 * self_alpha))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.04, 1.04, 1.08, 0.94 * self_alpha))
		# 审定框角标
		var bx0: float = dst.position.x - 4.0
		var by0: float = dst.position.y - 4.0
		var bx1: float = dst.end.x + 4.0
		var by1: float = dst.end.y + 4.0
		var bcol: Color = Color(1.95, 0.34, 0.48, 0.88 * self_alpha)
		for corner: Array in [
			[Vector2(bx0, by0), Vector2(14.0, 0.0), Vector2(0.0, 14.0)],
			[Vector2(bx1, by0), Vector2(-14.0, 0.0), Vector2(0.0, 14.0)],
			[Vector2(bx0, by1), Vector2(14.0, 0.0), Vector2(0.0, -14.0)],
			[Vector2(bx1, by1), Vector2(-14.0, 0.0), Vector2(0.0, -14.0)],
		]:
			var cpos: Vector2 = corner[0] as Vector2
			draw_line(cpos, cpos + (corner[1] as Vector2), bcol, 2.5, true)
			draw_line(cpos, cpos + (corner[2] as Vector2), bcol, 2.5, true)

	# 2. 每个被锁定的敌军目标：扫描红框 -> 盖章红叉注销 + 故障数据切片消散
	for rec: _StampedRecord in _records:
		var local_p: Vector2 = rec.world_pos - global_position
		if not _stamped:
			var scan_t: float = clampf(_elapsed / SCAN_DURATION_SEC, 0.0, 1.0)
			var box_r: float = lerpf(46.0, 30.0, scan_t)
			var scan_col: Color = Color(2.05, 0.28, 0.46, (0.48 + 0.46 * scan_t) * op)
			draw_line(Vector2.ZERO, local_p, Color(1.65, 0.24, 0.44, 0.22 * op), 1.6, true)
			draw_rect(Rect2(local_p - Vector2(box_r, box_r), Vector2(box_r * 2.0, box_r * 2.0)), scan_col, false, 2.4)
			var scan_y: float = lerpf(-box_r, box_r, fmod(scan_t * 2.4, 1.0))
			draw_line(local_p + Vector2(-box_r, scan_y), local_p + Vector2(box_r, scan_y), Color(0.45, 2.05, 2.40, 0.85 * op), 2.2, true)
		else:
			var stamp_u: float = clampf((_elapsed - SCAN_DURATION_SEC) / (TOTAL_DURATION_SEC - SCAN_DURATION_SEC), 0.0, 1.0)
			var st_alpha: float = (1.0 - stamp_u) * op
			var stamp_r: float = lerpf(42.0, 26.0, clampf(stamp_u * 3.5, 0.0, 1.0))
			var main_col: Color = Color(2.20, 0.26, 0.42, st_alpha) if rec.was_executed else Color(1.95, 0.62, 0.28, st_alpha)
			# 盖章红色边框与斜穿注销大叉（REDACTED / ERASED）
			draw_rect(Rect2(local_p - Vector2(stamp_r, stamp_r * 0.62), Vector2(stamp_r * 2.0, stamp_r * 1.24)), Color(0.14, 0.02, 0.06, 0.42 * st_alpha), true)
			draw_rect(Rect2(local_p - Vector2(stamp_r, stamp_r * 0.62), Vector2(stamp_r * 2.0, stamp_r * 1.24)), main_col, false, 3.2)
			draw_line(local_p + Vector2(-stamp_r * 0.85, -stamp_r * 0.55), local_p + Vector2(stamp_r * 0.85, stamp_r * 0.55), main_col, 4.2, true)
			draw_line(local_p + Vector2(stamp_r * 0.85, -stamp_r * 0.55), local_p + Vector2(-stamp_r * 0.85, stamp_r * 0.55), main_col, 4.2, true)
			# 故障像素切片向外飘散
			for k: int in range(6):
				var k_ang: float = float(k) * (TAU / 6.0) + 0.35
				var g_pos: Vector2 = local_p + Vector2.from_angle(k_ang) * (18.0 + stamp_u * 58.0)
				var g_col: Color = Color(0.36, 2.05, 2.40, st_alpha * 0.88) if (k & 1) == 0 else main_col
				draw_rect(Rect2(g_pos - Vector2(7.0, 2.5), Vector2(14.0, 5.0)), g_col, true)

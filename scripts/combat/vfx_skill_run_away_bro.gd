class_name SkillRunAwayBroEntity
extends Node2D
## 《跑路了兄弟！》（S14_RUN_AWAY_BRO）提桶烟雾震飞脱身 + 极速狂飙 + 沿途风火尾气雷技能实体：
## - 发动瞬间原地炸开蓝金烟雾冲击波（190→270px）强力震飞贴脸敌人、返还 50% 冲刺冷却并赋予 +42% 极速狂飙；
## - 主角头顶弹出金色「跑路了兄弟！」全息卡面与奔跑疾风箭头残影；
## - 狂飙期间沿途自动向身后抛撒 6→12 枚爆裂金蓝风火尾气雷，追兵踩中或延迟引爆后炸出 115px 范围高爆伤害与击退。

const SOURCE_ID: StringName = &"S14_RUN_AWAY_BRO"
const RUNNER_VFX_PATH: String = "res://assets/art/vfx_s14_running_man.png"
const SPEED_BOOST_MULT: float = 1.42
const DASH_REFUND_RATIO: float = 0.50
const ESCAPE_KNOCKBACK_FORCE: float = 320.0
const MINE_DROP_DIST_PX: float = 68.0
const MINE_DROP_INTERVAL_SEC: float = 0.28
const MINE_TRIGGER_RADIUS_PX: float = 68.0
const MINE_BLAST_RADIUS_PX: float = 118.0
const MINE_FUSE_SEC: float = 0.68
const MINE_KNOCKBACK_FORCE: float = 170.0
const CARD_POP_DURATION_SEC: float = 1.05
const TAIL_WAIT_SEC: float = 0.85

static var _cached_runner_tex: Texture2D = null

static func get_runner_vfx_texture() -> Texture2D:
	if _cached_runner_tex != null:
		return _cached_runner_tex
	if ResourceLoader.exists(RUNNER_VFX_PATH):
		var loaded: Resource = ResourceLoader.load(RUNNER_VFX_PATH)
		if loaded is Texture2D:
			_cached_runner_tex = loaded as Texture2D
			return _cached_runner_tex
	var abs_p: String = ProjectSettings.globalize_path(RUNNER_VFX_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_runner_tex = ImageTexture.create_from_image(img)
			return _cached_runner_tex
	_cached_runner_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_runner_tex

class _TailMine extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var detonated: bool = false

signal completed(mines_dropped: int, total_hits: int)

var sprint_duration_sec: float = 3.0
var escape_radius_px: float = 190.0
var escape_damage: float = 42.0
var mine_damage: float = 36.0
var max_mines: int = 6
var crit_chance: float = 0.14

var _anchor_player: PlayerController = null
var _card_tex: Texture2D = null
var _elapsed: float = 0.0
var _started: bool = false
var _finished: bool = false
var _last_drop_pos: Vector2 = Vector2.ZERO
var _drop_timer: float = 0.0
var _mines: Array[_TailMine] = []
var _trail_pts: Array[Vector2] = []
var _blasts: Array[Vector3] = [] # (x, y, remaining_sec)
var _mines_dropped: int = 0
var _total_hits: int = 0

func configure(
	p_player: PlayerController,
	p_origin: Vector2,
	p_sprint_duration: float,
	p_escape_radius: float,
	p_escape_damage: float,
	p_mine_damage: float,
	p_max_mines: int,
	p_crit_chance: float = 0.14
) -> void:
	_anchor_player = p_player
	global_position = p_origin
	_last_drop_pos = p_origin
	sprint_duration_sec = clampf(p_sprint_duration, 1.5, 5.5)
	escape_radius_px = maxf(p_escape_radius, 120.0)
	escape_damage = maxf(p_escape_damage, 14.0)
	mine_damage = maxf(p_mine_damage, 12.0)
	max_mines = clampi(p_max_mines, 3, 14)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 61
	_card_tex = get_runner_vfx_texture()

func _ready() -> void:
	_activate_escape_once()
	queue_redraw()

func _exit_tree() -> void:
	_mines.clear()
	_trail_pts.clear()
	_blasts.clear()
	_anchor_player = null

func _activate_escape_once() -> void:
	if _started:
		return
	_started = true
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
		_last_drop_pos = global_position
		_anchor_player.apply_vent_speed_boost(SPEED_BOOST_MULT, sprint_duration_sec)
		_anchor_player.refund_dash_cooldown_ratio(DASH_REFUND_RATIO)

	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		escape_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if not (node is EnemyBase) or not is_instance_valid(node):
				continue
			var eb: EnemyBase = node as EnemyBase
			if not eb.is_alive():
				continue
			var offset: Vector2 = eb.global_position - global_position
			var dist: float = offset.length()
			if dist > escape_radius_px + eb.get_hit_radius_px():
				continue
			var push_dir: Vector2 = (offset / dist) if dist > 0.001 else Vector2.RIGHT
			if not eb.is_boss_enemy:
				eb.apply_knockback(push_dir * ESCAPE_KNOCKBACK_FORCE)
			DamagePipeline.process_damage(ctx, eb)
			_total_hits += 1
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -44.0),
			"跑路了兄弟!",
			Color(1.42, 1.18, 0.26, 1.0),
			28
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			escape_radius_px,
			Color(2.25, 1.84, 0.28, 1.0),
			Color(0.28, 1.48, 2.25, 1.0),
			0.38
		)
		VFXManager.add_camera_trauma(0.22)
		AudioManager.play_sfx(&"sfx_skill_escape_smoke", 0.06, 1.0, 0.08)
	_blasts.append(Vector3(global_position.x, global_position.y, 0.34))
	_drop_mine_at(global_position)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_run_away(dt)

## 按战斗逻辑时间推进狂飙疾风尾迹、尾气风火雷投放与追兵引爆；全部结束当帧返回 true。
func step_run_away(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	if not _started:
		_activate_escape_once()
	if _finished:
		return true

	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position

	_elapsed += dt
	if _elapsed <= sprint_duration_sec:
		_trail_pts.append(global_position)
		if _trail_pts.size() > 16:
			_trail_pts.remove_at(0)
		_drop_timer += dt
		if _mines_dropped < max_mines and (global_position.distance_to(_last_drop_pos) >= MINE_DROP_DIST_PX or _drop_timer >= MINE_DROP_INTERVAL_SEC):
			_drop_mine_at(global_position)
			_drop_timer = 0.0

	for b_i: int in range(_blasts.size() - 1, -1, -1):
		var b: Vector3 = _blasts[b_i]
		b.z -= dt
		if b.z <= 0.0:
			_blasts.remove_at(b_i)
		else:
			_blasts[b_i] = b

	var enemies: Array[EnemyBase] = _collect_alive_enemies()
	var active_mines: int = 0
	for m: _TailMine in _mines:
		if m.detonated:
			continue
		active_mines += 1
		m.age += dt
		var stepped_on: bool = false
		for eb: EnemyBase in enemies:
			var r: float = MINE_TRIGGER_RADIUS_PX + eb.get_hit_radius_px()
			if m.pos.distance_squared_to(eb.global_position) <= r * r:
				stepped_on = true
				break
		if stepped_on or m.age >= MINE_FUSE_SEC:
			_detonate_mine(m, enemies)

	queue_redraw()
	if _elapsed >= sprint_duration_sec + TAIL_WAIT_SEC or (_elapsed >= sprint_duration_sec and active_mines == 0 and _blasts.is_empty()):
		_finished = true
		completed.emit(_mines_dropped, _total_hits)
		queue_free()
		return true
	return false

func get_mines_dropped() -> int:
	return _mines_dropped

func get_total_hits() -> int:
	return _total_hits

func is_finished() -> bool:
	return _finished

func _drop_mine_at(pos: Vector2) -> void:
	var m: _TailMine = _TailMine.new()
	m.pos = pos
	_mines.append(m)
	_last_drop_pos = pos
	_mines_dropped += 1

func _collect_alive_enemies() -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	if not is_inside_tree():
		return result
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node) and (node as EnemyBase).is_alive():
			result.append(node as EnemyBase)
	return result

func _detonate_mine(m: _TailMine, enemies: Array[EnemyBase]) -> void:
	m.detonated = true
	_blasts.append(Vector3(m.pos.x, m.pos.y, 0.30))
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		mine_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	for eb: EnemyBase in enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var offset: Vector2 = eb.global_position - m.pos
		var dist: float = offset.length()
		if dist > MINE_BLAST_RADIUS_PX + eb.get_hit_radius_px():
			continue
		var push_dir: Vector2 = (offset / dist) if dist > 0.001 else Vector2.RIGHT
		if not eb.is_boss_enemy:
			eb.apply_knockback(push_dir * MINE_KNOCKBACK_FORCE)
		DamagePipeline.process_damage(ctx, eb)
		_total_hits += 1
	if is_inside_tree():
		VFXManager.spawn_hit_spark(m.pos, Color(2.25, 1.82, 0.28, 1.0), 0.72)
		AudioManager.play_sfx(&"sfx_hit_normal", 0.06, -3.5, 0.07)

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0

	# 1. 狂飙金蓝疾风丝带尾迹
	if _trail_pts.size() >= 2 and _elapsed <= sprint_duration_sec:
		for i: int in range(1, _trail_pts.size()):
			var frac: float = float(i) / float(_trail_pts.size())
			var p0: Vector2 = _trail_pts[i - 1] - global_position
			var p1: Vector2 = _trail_pts[i] - global_position
			draw_line(p0, p1, Color(0.28, 1.52, 2.35, 0.42 * frac * alpha_scale), 10.0 * frac, true)
			draw_line(p0, p1, Color(2.30, 1.88, 0.34, 0.78 * frac * alpha_scale), 4.0 * frac, true)

	# 2. 沿途闪烁待爆的「跑路小人尾气雷」（使用 S14 奔跑小人透明抠图）
	for m: _TailMine in _mines:
		if m.detonated:
			continue
		var lp: Vector2 = m.pos - global_position
		var u_m: float = clampf(m.age / MINE_FUSE_SEC, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(m.age * 28.0)
		draw_circle(lp, 18.0 + 5.0 * pulse, Color(0.24, 0.96, 1.0, 0.16 * alpha_scale))
		draw_arc(lp, lerpf(24.0, MINE_BLAST_RADIUS_PX * 0.44, u_m), 0.0, TAU, 24, Color(2.15, 1.76, 0.28, 0.80 * alpha_scale), 2.2, true)
		if _card_tex != null:
			var m_sz: float = 48.0 * (0.94 + 0.16 * pulse)
			draw_texture_rect(_card_tex, Rect2(lp.x - m_sz * 0.5, lp.y - m_sz * 0.5, m_sz, m_sz), false, Color(1.15, 1.12, 1.05, 0.96 * alpha_scale))
		else:
			draw_circle(lp, 8.5, Color(2.35, 1.98, 0.42, 0.95 * alpha_scale))

	# 3. 烟雾/风火雷爆裂冲击波
	for b: Vector3 in _blasts:
		var u_b: float = clampf(b.z / 0.32, 0.0, 1.0)
		var bp: Vector2 = Vector2(b.x, b.y) - global_position
		var r_b: float = lerpf(MINE_BLAST_RADIUS_PX, 28.0, u_b)
		draw_circle(bp, r_b * 0.65, Color(0.24, 1.25, 2.05, 0.18 * u_b * alpha_scale))
		draw_arc(bp, r_b, 0.0, TAU, 32, Color(2.20, 1.80, 0.30, 0.86 * u_b * alpha_scale), 3.6 * u_b, true)

	# 4. 主角头顶「奔跑小人」透明抠图疾冲显灵（无矩形天蓝底框）
	if _card_tex != null and _elapsed < CARD_POP_DURATION_SEC:
		var u_card: float = _elapsed / CARD_POP_DURATION_SEC
		var pop_scale: float = 1.0
		if u_card < 0.16:
			pop_scale = lerpf(0.32, 1.18, u_card / 0.16)
		elif u_card < 0.28:
			pop_scale = lerpf(1.18, 1.0, (u_card - 0.16) / 0.12)
		var card_alpha: float = 1.0 if u_card < 0.64 else clampf(1.0 - (u_card - 0.64) / 0.36, 0.0, 1.0)
		card_alpha *= 0.96 * alpha_scale
		var run_sz: float = 120.0 * pop_scale
		var center_y: float = -102.0 - u_card * 14.0
		var tilt: float = -0.06 + sin(_elapsed * 22.0) * 0.08
		draw_set_transform(Vector2(0.0, center_y), tilt, Vector2.ONE)
		var rect: Rect2 = Rect2(-run_sz * 0.5, -run_sz * 0.5, run_sz, run_sz)
		draw_texture_rect(_card_tex, rect.grow(3.5), false, Color(0.36, 1.75, 2.35, 0.34 * card_alpha))
		draw_texture_rect(_card_tex, rect, false, Color(1.12, 1.10, 1.04, card_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

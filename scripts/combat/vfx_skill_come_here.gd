class_name SkillComeHereEntity
extends Node2D
## 《你过来啊！》（S11_COME_HERE）远距嘲讽极速拽怪 + 红温易伤 + 震魂收割技能实体：
## - 阶段 1（0.00s → 0.22s）：主角头顶弹出经典「你过来啊！」漫画全息卡面与三层金红挑衅声波，锁定远距离敌军（最远 920→1240px）；
## - 阶段 2（0.22s → 1.02s）：对全部锁定敌人施加 3.5s 1.45× 红温易伤，绘制金红牵引锁链与向心冲锋箭头，将远距敌人极速拖拽至主角身周 112px 安全收割环；
## - 阶段 3（t = 1.02s）：引爆金红「一指震魂」冲击波（235→315px），对聚拢敌军造成高额范围伤害、轻击退防贴脸及 Boss 破防失衡。

const SOURCE_ID: StringName = &"S11_COME_HERE"
const ACTOR_VFX_PATH: String = "res://assets/art/vfx_s11_come_here.png"
const WINDUP_DURATION_SEC: float = 0.22
const PULL_DURATION_SEC: float = 0.80
const TOTAL_ACTIVE_SEC: float = WINDUP_DURATION_SEC + PULL_DURATION_SEC
const BLAST_TAIL_SEC: float = 0.36
const CARD_POP_DURATION_SEC: float = 0.88
const STOP_RADIUS_PX: float = 112.0
const ARENA_CLAMP_PX: float = 1355.0
const MAX_LOCKED_TARGETS: int = 36
const VULNERABILITY_MULT: float = 1.45
const VULNERABILITY_DURATION_SEC: float = 3.5
const BLAST_KNOCKBACK_FORCE: float = 185.0
const BOSS_STAGGER_DAMAGE: float = 45.0

static var _cached_actor_tex: Texture2D = null

signal detonated(world_pos: Vector2, pulled_count: int, blast_hits: int)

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

var pull_range_px: float = 920.0
var pull_speed_px: float = 780.0
var blast_radius_px: float = 235.0
var blast_damage: float = 52.0
var crit_chance: float = 0.14

var _anchor_player: Node2D = null
var _card_tex: Texture2D = null
var _locked_enemies: Array[EnemyBase] = []
var _initial_positions: Dictionary = {} # int(instance_id) -> Vector2
var _elapsed: float = 0.0
var _detonated: bool = false
var _tail_timer: float = 0.0
var _pulled_count: int = 0
var _blast_hit_count: int = 0
var _wind_streaks: Array[Vector3] = [] # (angle, radius_ratio, speed)

func configure(
	p_player: Node2D,
	p_origin: Vector2,
	p_blast_damage: float,
	p_pull_range_px: float = 920.0,
	p_pull_speed_px: float = 780.0,
	p_blast_radius_px: float = 235.0,
	p_crit_chance: float = 0.14,
	p_override_enemies: Array[Node2D] = [],
	p_use_override_enemies: bool = false
) -> void:
	_anchor_player = p_player
	global_position = p_origin
	blast_damage = maxf(p_blast_damage, 12.0)
	pull_range_px = maxf(p_pull_range_px, 260.0)
	pull_speed_px = maxf(p_pull_speed_px, 240.0)
	blast_radius_px = maxf(p_blast_radius_px, 140.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 64
	_card_tex = get_actor_vfx_texture()
	_init_wind_streaks()
	_lock_distant_targets(p_override_enemies, p_use_override_enemies)

func _ready() -> void:
	if _wind_streaks.is_empty():
		_init_wind_streaks()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -44.0),
			"你过来啊！",
			Color(1.28, 1.04, 0.22, 1.0),
			30
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			minf(pull_range_px * 0.42, 420.0),
			Color(2.15, 1.62, 0.25, 1.0),
			Color(2.15, 0.34, 0.42, 1.0),
			0.34
		)
		AudioManager.play_sfx(&"sfx_skill_taunt_pull", 0.06, 1.0, 0.08)
	queue_redraw()

func _init_wind_streaks() -> void:
	_wind_streaks.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 19.0 + global_position.y * 37.0) + 1111
	for _i: int in range(12):
		_wind_streaks.append(Vector3(
			rng.randf_range(0.0, TAU),
			rng.randf_range(0.35, 1.0),
			rng.randf_range(1.4, 2.6)
		))

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_come_here(dt)

## 按战斗逻辑时间推进嘲讽声波、极速拽怪与终局震魂爆破（实机与单元测试共用）；爆破当帧返回 true。
func step_come_here(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false

	if _anchor_player != null and is_instance_valid(_anchor_player):
		global_position = _anchor_player.global_position

	if _detonated:
		_tail_timer = maxf(_tail_timer - dt, 0.0)
		queue_redraw()
		if _tail_timer <= 0.0001:
			queue_free()
		return false

	_elapsed += dt
	for i: int in range(_wind_streaks.size()):
		var ws: Vector3 = _wind_streaks[i]
		var next_r: float = ws.y - dt * ws.z
		if next_r <= 0.14:
			next_r = 1.0
		_wind_streaks[i] = Vector3(ws.x, next_r, ws.z)

	if _elapsed >= WINDUP_DURATION_SEC:
		_apply_taunt_pull(dt)

	queue_redraw()
	if _elapsed >= TOTAL_ACTIVE_SEC:
		_detonate_shockwave()
		return true
	return false

func get_locked_count() -> int:
	return _locked_enemies.size()

func get_pulled_count() -> int:
	return _pulled_count

func get_blast_hit_count() -> int:
	return _blast_hit_count

func is_detonated() -> bool:
	return _detonated

func _lock_distant_targets(override_enemies: Array[Node2D], use_override: bool) -> void:
	_locked_enemies.clear()
	_initial_positions.clear()
	var pool: Array[Node] = []
	if use_override:
		for n: Node2D in override_enemies:
			pool.append(n)
	elif is_inside_tree():
		pool = get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP)
	elif _anchor_player != null and is_instance_valid(_anchor_player) and _anchor_player.is_inside_tree():
		pool = _anchor_player.get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP)

	var candidates: Array[Dictionary] = []
	var max_r_sq: float = pull_range_px * pull_range_px
	for node: Node in pool:
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var eb: EnemyBase = node as EnemyBase
		if not eb.is_alive():
			continue
		var d2: float = global_position.distance_squared_to(eb.global_position)
		if d2 > max_r_sq:
			continue
		# 优先锁定远距离游击敌人（越远排序越靠前），确保满屏远程怪被优先拽过来
		var dist: float = sqrt(d2)
		var priority: float = dist + (120.0 if dist >= STOP_RADIUS_PX + 40.0 else 0.0)
		candidates.append({"enemy": eb, "priority": priority})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["priority"]) > float(b["priority"]))
	for entry: Dictionary in candidates:
		if _locked_enemies.size() >= MAX_LOCKED_TARGETS:
			break
		var eb: EnemyBase = entry["enemy"] as EnemyBase
		_locked_enemies.append(eb)
		_initial_positions[eb.get_instance_id()] = eb.global_position
		eb.apply_vulnerability(VULNERABILITY_MULT, VULNERABILITY_DURATION_SEC)

func _apply_taunt_pull(dt: float) -> void:
	var pull_progress: float = clampf((_elapsed - WINDUP_DURATION_SEC) / maxf(PULL_DURATION_SEC, 0.01), 0.0, 1.0)
	# 前段急速加速、末段稳稳刹停在安全收割环（Ease-Out 爆发拉力）
	var speed_curve: float = 1.32 - 0.52 * pull_progress
	var moved_ids: Dictionary = {}
	for eb: EnemyBase in _locked_enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var to_player: Vector2 = global_position - eb.global_position
		var dist: float = to_player.length()
		if dist <= STOP_RADIUS_PX + 2.0:
			continue
		var pull_dir: Vector2 = to_player / dist
		var factor: float = 1.0
		if eb.is_boss_enemy:
			factor = 0.14
		elif eb.enemy_data != null and eb.enemy_data.is_elite:
			factor = 0.62
		var step_dist: float = minf(pull_speed_px * speed_curve * factor * dt, maxf(dist - STOP_RADIUS_PX, 0.0))
		if step_dist > 0.5:
			var next_pos: Vector2 = eb.global_position + pull_dir * step_dist
			next_pos.x = clampf(next_pos.x, -ARENA_CLAMP_PX, ARENA_CLAMP_PX)
			next_pos.y = clampf(next_pos.y, -ARENA_CLAMP_PX, ARENA_CLAMP_PX)
			eb.global_position = next_pos
			moved_ids[eb.get_instance_id()] = true
	if moved_ids.size() > _pulled_count:
		_pulled_count = moved_ids.size()

func _detonate_shockwave() -> void:
	_detonated = true
	_tail_timer = BLAST_TAIL_SEC
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		blast_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)

	var candidates: Array[EnemyBase] = []
	var seen: Dictionary = {}
	for eb: EnemyBase in _locked_enemies:
		if eb != null and is_instance_valid(eb) and eb.is_alive():
			var iid: int = eb.get_instance_id()
			seen[iid] = true
			candidates.append(eb)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if not (node is EnemyBase) or not is_instance_valid(node):
				continue
			var eb: EnemyBase = node as EnemyBase
			if not eb.is_alive():
				continue
			var iid: int = eb.get_instance_id()
			if not seen.has(iid):
				seen[iid] = true
				candidates.append(eb)

	var hits: int = 0
	for eb: EnemyBase in candidates:
		var hit_r: float = eb.get_hit_radius_px()
		var offset: Vector2 = eb.global_position - global_position
		var dist: float = offset.length()
		if dist > blast_radius_px + hit_r:
			continue
		eb.apply_vulnerability(VULNERABILITY_MULT, VULNERABILITY_DURATION_SEC)
		if eb.stagger_enabled:
			eb.add_stagger_damage(BOSS_STAGGER_DAMAGE)
		var push_dir: Vector2 = (offset / dist) if dist > 0.001 else Vector2.RIGHT
		if not eb.is_boss_enemy:
			eb.apply_knockback(push_dir * BLAST_KNOCKBACK_FORCE)
		DamagePipeline.process_damage(ctx, eb)
		hits += 1

	_blast_hit_count = hits
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(
			global_position,
			blast_radius_px * 1.15,
			Color(2.35, 1.85, 0.30, 1.0),
			Color(2.25, 0.32, 0.44, 1.0),
			0.38
		)
		VFXManager.spawn_impact_cross_flare(
			global_position,
			Color(2.35, 1.72, 0.28, 1.0),
			1.55,
			true
		)
		VFXManager.spawn_hit_spark(global_position, Color(2.25, 1.68, 0.32, 1.0), 1.0)
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.08, 2.0, 0.05)

	detonated.emit(global_position, _pulled_count, _blast_hit_count)
	queue_redraw()

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if _detonated:
		var u: float = clampf(_tail_timer / maxf(BLAST_TAIL_SEC, 0.01), 0.0, 1.0)
		var inv: float = 1.0 - u
		var r_outer: float = blast_radius_px * (0.45 + 0.72 * inv)
		draw_circle(Vector2.ZERO, blast_radius_px * (0.38 + 0.58 * inv), Color(1.0, 0.78, 0.16, 0.24 * u * alpha_scale))
		draw_arc(Vector2.ZERO, r_outer, 0.0, TAU, 56, Color(2.35, 1.82, 0.26, 0.92 * u * alpha_scale), 5.5 * u, true)
		draw_arc(Vector2.ZERO, r_outer * 0.78, 0.0, TAU, 48, Color(2.25, 0.30, 0.46, 0.85 * u * alpha_scale), 3.2 * u, true)
		for ray_i: int in range(12):
			var ang: float = float(ray_i) * (TAU / 12.0) + inv * 0.35
			var dir_v: Vector2 = Vector2.from_angle(ang)
			draw_line(
				dir_v * (STOP_RADIUS_PX * 0.55),
				dir_v * (r_outer * 1.08),
				Color(2.35, 1.92, 0.42, 0.72 * u * alpha_scale),
				2.8 * u,
				true
			)
		return

	var active_t: float = clampf(_elapsed / maxf(TOTAL_ACTIVE_SEC, 0.01), 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * 22.0)

	# 1. 双层挑衅声波扩散环（精简清晰不挡弹幕）
	for ring_i: int in range(2):
		var ring_t: float = clampf((_elapsed - float(ring_i) * 0.09) / 0.42, 0.0, 1.0)
		if ring_t > 0.0 and ring_t < 1.0:
			var ring_r: float = lerpf(36.0, minf(pull_range_px * 0.58, 520.0), 1.0 - pow(1.0 - ring_t, 2.2))
			var ring_a: float = (1.0 - ring_t) * 0.68 * alpha_scale
			var ring_col: Color = Color(2.10, 1.66, 0.24, ring_a) if (ring_i % 2 == 0) else Color(2.05, 0.34, 0.46, ring_a)
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 52, ring_col, 3.0 - 1.6 * ring_t, true)

	# 2. 主角周身安全收割环 + 蓄力爆破预警圈
	draw_circle(Vector2.ZERO, STOP_RADIUS_PX, Color(1.0, 0.78, 0.16, (0.06 + 0.05 * pulse) * alpha_scale))
	draw_arc(Vector2.ZERO, STOP_RADIUS_PX, 0.0, TAU, 48, Color(2.15, 1.76, 0.28, (0.72 + 0.22 * pulse) * alpha_scale), 3.0, true)
	draw_arc(Vector2.ZERO, blast_radius_px, 0.0, TAU, 56, Color(2.15, 0.36, 0.48, (0.28 + 0.45 * active_t) * alpha_scale), 2.2, true)

	# 3. 向心高速气浪速度线
	for ws: Vector3 in _wind_streaks:
		var dir_v: Vector2 = Vector2.from_angle(ws.x)
		var r_far: float = blast_radius_px * (0.55 + 0.95 * ws.y)
		var r_near: float = maxf(r_far - 58.0, STOP_RADIUS_PX * 0.75)
		draw_line(
			dir_v * r_far,
			dir_v * r_near,
			Color(2.20, 1.76, 0.35, (1.0 - absf(ws.y - 0.55)) * 0.55 * alpha_scale),
			2.0,
			true
		)

	# 4. 每条被锁定的远距敌人金红牵引锁链 + 向心流动箭头
	for eb: EnemyBase in _locked_enemies:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var lp: Vector2 = eb.global_position - global_position
		var dist: float = lp.length()
		if dist < 12.0:
			continue
		var inward: Vector2 = -lp / dist
		var perp: Vector2 = Vector2(-inward.y, inward.x)
		var stop_pt: Vector2 = -inward * minf(STOP_RADIUS_PX, dist)
		draw_line(lp, stop_pt, Color(2.20, 0.34, 0.42, 0.36 * alpha_scale), 6.0, true)
		draw_line(lp, stop_pt, Color(2.35, 1.90, 0.32, 0.88 * alpha_scale), 2.2, true)
		# 目标脚下红温锁定准星圈
		draw_arc(lp, 20.0 + 4.0 * pulse, 0.0, TAU, 20, Color(2.25, 0.36, 0.42, 0.88 * alpha_scale), 2.4, true)
		# 沿连线高速向主角奔涌的 2 枚金黄箭头
		var chev_count: int = 2 if dist > 200.0 else 1
		for c_i: int in range(chev_count):
			var phase: float = fmod(_elapsed * 3.6 + float(c_i) * 0.5, 1.0)
			var pt: Vector2 = lp.lerp(stop_pt, phase)
			var tip: Vector2 = pt + inward * 9.0
			var wing_l: Vector2 = pt - inward * 6.0 + perp * 7.5
			var wing_r: Vector2 = pt - inward * 6.0 - perp * 7.5
			draw_line(wing_l, tip, Color(2.40, 2.02, 0.44, 0.94 * alpha_scale), 2.6, true)
			draw_line(wing_r, tip, Color(2.40, 2.02, 0.44, 0.94 * alpha_scale), 2.6, true)

	# 5. 主角头顶透明抠图人物显灵（沈腾勾手，无矩形边框，带金光外影与轻度挑衅摇晃）
	if _card_tex != null and _elapsed < CARD_POP_DURATION_SEC:
		var u_card: float = _elapsed / CARD_POP_DURATION_SEC
		var pop_scale: float = 1.0
		if u_card < 0.16:
			pop_scale = lerpf(0.32, 1.16, u_card / 0.16)
		elif u_card < 0.28:
			pop_scale = lerpf(1.16, 1.0, (u_card - 0.16) / 0.12)
		var card_alpha: float = 1.0 if u_card < 0.62 else clampf(1.0 - (u_card - 0.62) / 0.38, 0.0, 1.0)
		card_alpha *= 0.96 * alpha_scale
		var actor_sz: float = 122.0 * pop_scale
		var center_y: float = -106.0 - u_card * 14.0
		var wiggle: float = sin(_elapsed * 18.0) * 0.055
		draw_set_transform(Vector2(0.0, center_y), wiggle, Vector2.ONE)
		var rect: Rect2 = Rect2(-actor_sz * 0.5, -actor_sz * 0.5, actor_sz, actor_sz)
		draw_texture_rect(_card_tex, rect.grow(3.5), false, Color(2.15, 1.72, 0.26, 0.34 * card_alpha))
		draw_texture_rect(_card_tex, rect, false, Color(1.08, 1.06, 1.04, card_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class_name SkillHandcuffLinkEntity
extends Node2D
## 《你小子真刑 · 电子手铐》（S21_HANDCUFF_LINK）锁链禁锢与真实伤害传导绝技实体：
## - 锁定场上血量最高的 1 名精英或 Boss（若无则选最近高血量怪）为主锚点；
## - 用发光红蓝警戒锁链拴住周围 420px 内至多 4 / 5 / 6 只敌人，持续 4.0 / 4.5 / 5.0s；
## - 禁锢：被拴目标移速降低 35%，且被软约束在距主锚点 240px 范围内（Boss 仅减速不强拉位移）；
## - 伤害传导：任意被拴目标受击时，其余存活被拴目标同步承受 25% / 32% / 40% 真实传导伤害（来源记为 &"S21_HANDCUFF_LINK"）；
## - 严格防递归：传导伤害标记 is_non_propagating = true 且为 DERIVED 不可触发 procs，严禁二次传导或死循环。

const SOURCE_ID: StringName = &"S21_HANDCUFF_LINK"
const TETHER_SEARCH_RADIUS_PX: float = 420.0
const TETHER_MAX_DISTANCE_PX: float = 240.0
const SLOW_MULTIPLIER: float = 0.65
const SLOW_REFRESH_SEC: float = 0.30
const SOFT_PULL_SPEED_PX: float = 520.0

signal tethered(anchor: EnemyBase, linked_count: int)
signal damage_transferred(source_target: Node2D, recipients: int, transferred_each: float)
signal completed(total_transfer_events: int, total_transferred_damage: float)

var skill_level: int = 1
var max_linked_enemies: int = 4
var duration_sec: float = 4.0
var transfer_ratio: float = 0.25

var _origin_pos: Vector2 = Vector2.ZERO
var _anchor: EnemyBase = null
var _linked_targets: Array[EnemyBase] = []
var _all_tethered: Array[EnemyBase] = []
var _elapsed: float = 0.0
var _started: bool = false
var _finished: bool = false
var _propagating_damage: bool = false
var _transfer_event_count: int = 0
var _total_transferred_damage: float = 0.0
var _flash_pulses: Array[Dictionary] = []

func configure(
	p_origin: Vector2,
	p_level: int,
	p_max_linked: int,
	p_duration: float,
	p_transfer_ratio: float
) -> void:
	_origin_pos = p_origin
	global_position = p_origin
	skill_level = clampi(p_level, 1, 3)
	max_linked_enemies = clampi(p_max_linked, 1, 8)
	duration_sec = maxf(p_duration, 1.0)
	transfer_ratio = clampf(p_transfer_ratio, 0.10, 0.80)
	z_index = 65

func _ready() -> void:
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	_acquire_targets()
	queue_redraw()

func _exit_tree() -> void:
	if EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.disconnect(_on_enemy_hit)
	_anchor = null
	_linked_targets.clear()
	_all_tethered.clear()
	_flash_pulses.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_handcuff_link(dt)

## 推进电子手铐锁链减速、240px 软约束、脉冲动画与到期收尾（实机与单测共用）。
func step_handcuff_link(dt: float) -> void:
	if _finished or dt <= 0.0:
		return
	if not _started:
		_acquire_targets()
	_elapsed += dt

	# 更新电弧闪光脉冲
	var next_pulses: Array[Dictionary] = []
	for p: Dictionary in _flash_pulses:
		var rem: float = float(p["rem"]) - dt
		if rem > 0.0:
			p["rem"] = rem
			next_pulses.append(p)
	_flash_pulses = next_pulses

	# 维护被拴目标列表、减速与 240px 软约束
	_prune_dead_targets()
	if _anchor != null and is_instance_valid(_anchor) and _anchor.is_alive():
		global_position = _anchor.global_position
		_anchor.apply_frost_slow(SLOW_MULTIPLIER, SLOW_REFRESH_SEC)

	for eb: EnemyBase in _linked_targets:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		eb.apply_frost_slow(SLOW_MULTIPLIER, SLOW_REFRESH_SEC)
		if eb.is_boss_enemy:
			continue
		if _anchor != null and is_instance_valid(_anchor) and _anchor.is_alive():
			var offset: Vector2 = eb.global_position - _anchor.global_position
			var dist: float = offset.length()
			if dist > TETHER_MAX_DISTANCE_PX:
				var excess: float = dist - TETHER_MAX_DISTANCE_PX
				var pull_step: float = minf(excess, SOFT_PULL_SPEED_PX * dt)
				var pull_dir: Vector2 = -offset / maxf(dist, 0.001)
				eb.global_position += pull_dir * pull_step

	if _elapsed >= duration_sec or _all_tethered.size() <= 1:
		_finished = true
		completed.emit(_transfer_event_count, _total_transferred_damage)
		queue_free()
		return
	queue_redraw()

func get_anchor() -> EnemyBase:
	return _anchor

func get_linked_targets() -> Array[EnemyBase]:
	_prune_dead_targets()
	return _linked_targets.duplicate()

func get_tethered_count() -> int:
	_prune_dead_targets()
	return _all_tethered.size()

func get_transfer_event_count() -> int:
	return _transfer_event_count

func get_total_transferred_damage() -> float:
	return _total_transferred_damage

func _acquire_targets() -> void:
	if _started:
		return
	_started = true
	_anchor = null
	_linked_targets.clear()
	_all_tethered.clear()
	if not is_inside_tree():
		return

	var all_enemies: Array[EnemyBase] = []
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node):
			var eb: EnemyBase = node as EnemyBase
			if eb.is_alive():
				all_enemies.append(eb)
	if all_enemies.is_empty():
		return

	# 优先锁定场上血量最高的 1 名精英或 Boss
	var best_vip: EnemyBase = null
	var best_vip_hp: float = -1.0
	for eb: EnemyBase in all_enemies:
		var is_elite: bool = eb.enemy_data != null and eb.enemy_data.is_elite
		if eb.is_boss_enemy or is_elite:
			if eb.current_hp > best_vip_hp:
				best_vip_hp = eb.current_hp
				best_vip = eb

	if best_vip != null:
		_anchor = best_vip
	else:
		# 无精英/Boss 时选最近高血量怪（综合距离与血量，优先近处高血量）
		var best_fallback: EnemyBase = null
		var best_score: float = -INF
		for eb: EnemyBase in all_enemies:
			var dist: float = _origin_pos.distance_to(eb.global_position)
			var score: float = eb.current_hp * 2.0 - dist * 0.45
			if score > best_score:
				best_score = score
				best_fallback = eb
		_anchor = best_fallback

	if _anchor == null:
		return

	global_position = _anchor.global_position
	_anchor.apply_frost_slow(SLOW_MULTIPLIER, SLOW_REFRESH_SEC)
	_all_tethered.append(_anchor)

	# 搜索主锚点周围 420px 内至多 max_linked_enemies 只敌人
	var nearby_candidates: Array[Dictionary] = []
	var search_sq: float = TETHER_SEARCH_RADIUS_PX * TETHER_SEARCH_RADIUS_PX
	for eb: EnemyBase in all_enemies:
		if eb == _anchor:
			continue
		var d2: float = _anchor.global_position.distance_squared_to(eb.global_position)
		if d2 <= search_sq:
			nearby_candidates.append({"enemy": eb, "d2": d2})

	nearby_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d2"]) < float(b["d2"])
	)

	var limit: int = mini(max_linked_enemies, nearby_candidates.size())
	for i: int in range(limit):
		var eb: EnemyBase = nearby_candidates[i]["enemy"] as EnemyBase
		_linked_targets.append(eb)
		_all_tethered.append(eb)
		eb.apply_frost_slow(SLOW_MULTIPLIER, SLOW_REFRESH_SEC)

	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			_anchor.global_position + Vector2(0.0, -56.0),
			"你小子真刑!",
			Color(0.36, 0.72, 1.0, 1.0),
			30
		)
		VFXManager.spawn_aura_pulse(
			_anchor.global_position,
			160.0,
			Color(2.15, 0.24, 0.34, 0.92),
			Color(0.26, 0.78, 2.35, 0.92),
			0.36
		)
		AudioManager.play_sfx(&"sfx_ui_click", 0.05, 0.5, 0.04)

	tethered.emit(_anchor, _linked_targets.size())

func _on_enemy_hit(enemy: Node2D, ctx: AttackContext, final_damage: float, _is_crit: bool) -> void:
	if _finished or _propagating_damage or final_damage <= 0.0:
		return
	if ctx == null:
		return
	# 严格防递归拦截：衍生非传导伤害与本技能自身来源绝不二次传导
	if ctx.is_non_propagating or ctx.source_id == SOURCE_ID:
		return
	if not (enemy is EnemyBase) or not is_instance_valid(enemy):
		return
	var hit_eb: EnemyBase = enemy as EnemyBase
	if not _all_tethered.has(hit_eb):
		return

	var shared_dmg: float = final_damage * transfer_ratio
	if shared_dmg <= 0.001:
		return

	_propagating_damage = true
	var recipients: int = 0
	var snapshot: Array[EnemyBase] = _all_tethered.duplicate()
	for other: EnemyBase in snapshot:
		if other == hit_eb or other == null or not is_instance_valid(other) or not other.is_alive():
			continue
		var transfer_ctx: AttackContext = AttackContext.new()
		transfer_ctx.attack_id = DamagePipeline.allocate_attack_id()
		transfer_ctx.root_attack_id = ctx.root_attack_id if ctx.root_attack_id > 0 else transfer_ctx.attack_id
		transfer_ctx.parent_attack_id = ctx.attack_id
		transfer_ctx.category = AttackContext.DamageCategory.DERIVED
		transfer_ctx.source_id = SOURCE_ID
		transfer_ctx.base_damage = shared_dmg
		transfer_ctx.crit_chance = 0.0
		transfer_ctx.crit_multiplier = 1.0
		transfer_ctx.trigger_depth = DamagePipeline.MAX_TRIGGER_DEPTH
		transfer_ctx.can_trigger_procs = false
		transfer_ctx.is_non_propagating = true
		transfer_ctx.is_true_damage = true
		if not transfer_ctx.visited_effect_ids.has(SOURCE_ID):
			transfer_ctx.visited_effect_ids.append(SOURCE_ID)

		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(transfer_ctx, other, 1.0, 1.0, 1.0, false)
		if res.accepted:
			recipients += 1
			_total_transferred_damage += res.final_damage
			_flash_pulses.append({
				"a": hit_eb.global_position,
				"b": other.global_position,
				"rem": 0.22,
			})
	_propagating_damage = false

	if recipients > 0:
		_transfer_event_count += 1
		damage_transferred.emit(hit_eb, recipients, shared_dmg)
		queue_redraw()

func _prune_dead_targets() -> void:
	if _anchor != null and (not is_instance_valid(_anchor) or not _anchor.is_alive()):
		_anchor = null
	var alive_linked: Array[EnemyBase] = []
	for eb: EnemyBase in _linked_targets:
		if eb != null and is_instance_valid(eb) and eb.is_alive():
			alive_linked.append(eb)
	_linked_targets = alive_linked
	if _anchor == null and not _linked_targets.is_empty():
		_anchor = _linked_targets.pop_front()
	_all_tethered.clear()
	if _anchor != null:
		_all_tethered.append(_anchor)
	for eb: EnemyBase in _linked_targets:
		_all_tethered.append(eb)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade: float = 1.0 if _elapsed < duration_sec - 0.35 else clampf((duration_sec - _elapsed) / 0.35, 0.0, 1.0)
	var a: float = op * fade
	if a <= 0.01 or _anchor == null or not is_instance_valid(_anchor):
		return

	var siren: float = 0.5 + 0.5 * sin(_elapsed * 14.0)
	var red_col: Color = Color(2.25, 0.22, 0.34, (0.76 + 0.20 * siren) * a)
	var blue_col: Color = Color(0.24, 0.78, 2.35, (0.76 + 0.20 * (1.0 - siren)) * a)
	var anchor_local: Vector2 = _anchor.global_position - global_position

	# 1. 主锚点 240px 软约束虚线警戒圈
	var seg_count: int = 24
	for i: int in range(seg_count):
		var ang0: float = (TAU * float(i) / float(seg_count)) + _elapsed * 0.45
		var ang1: float = ang0 + (TAU / float(seg_count)) * 0.52
		var ring_col: Color = red_col if (i & 1) == 0 else blue_col
		ring_col.a *= 0.34
		draw_arc(anchor_local, TETHER_MAX_DISTANCE_PX, ang0, ang1, 6, ring_col, 2.0, true)

	# 2. 主锚点红蓝双环电子手铐徽记
	draw_arc(anchor_local, 28.0, 0.0, TAU, 28, red_col, 3.6, true)
	draw_arc(anchor_local, 22.0, _elapsed * 3.0, _elapsed * 3.0 + PI, 16, blue_col, 2.6, true)

	# 3. 红蓝交替发光警戒锁链连接每名被拴目标
	for eb: EnemyBase in _linked_targets:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		var lp: Vector2 = eb.global_position - global_position
		var links: int = 8
		for k: int in range(links):
			var u0: float = float(k) / float(links)
			var u1: float = float(k + 1) / float(links)
			var p0: Vector2 = anchor_local.lerp(lp, u0)
			var p1: Vector2 = anchor_local.lerp(lp, u1)
			var c: Color = red_col if ((k + int(_elapsed * 8.0)) & 1) == 0 else blue_col
			draw_line(p0, p1, c, 3.8, true)
			draw_line(p0, p1, Color(2.45, 2.45, 2.55, 0.55 * a), 1.3, true)
		# 被拴目标脚下电子手铐环
		draw_arc(lp, 20.0, 0.0, TAU, 20, blue_col, 2.8, true)
		draw_arc(lp, 15.0, -_elapsed * 4.0, -_elapsed * 4.0 + PI, 12, red_col, 2.0, true)

	# 4. 伤害传导瞬间的高亮白金电弧脉冲
	for pulse: Dictionary in _flash_pulses:
		var u: float = clampf(float(pulse["rem"]) / 0.22, 0.0, 1.0)
		var pa: Vector2 = (pulse["a"] as Vector2) - global_position
		var pb: Vector2 = (pulse["b"] as Vector2) - global_position
		draw_line(pa, pb, Color(2.45, 2.15, 0.52, 0.92 * u * op), 5.2 * u, true)

class_name ProcChainEngine
extends Node
## 构筑化学反应触发引擎 + 极限擦弹反击弹幕（严格经由 DamagePipeline 12 条防递归规则结算）：
## 1. 暴击感电连锁（&"proc_chain_lightning"）：暴击时对周边最多 3 名敌人传导锯齿电弧并叠加失衡；
## 2. 击杀连环尸爆（&"proc_corpse_pop"）：击杀敌人时按概率引爆 125px 范围伤害（from_kill_event=true）；
## 3. 超暴击处决（&"proc_execute"）：超暴击或高暴击命中残血（<=18%）非 Boss 敌人立即斩杀并弹出「优化！」；
## 4. 极限擦弹反击（&"graze_reflect"）：擦弹瞬间反弹/反射青金追踪弹幕轰击最近敌人或 Boss（高额破防失衡 + 「已读不回!」）。

const LIGHTNING_SOURCE_ID: StringName = &"proc_chain_lightning"
const CORPSE_POP_SOURCE_ID: StringName = &"proc_corpse_pop"
const EXECUTE_SOURCE_ID: StringName = &"proc_execute"
const GRAZE_REFLECT_SOURCE_ID: StringName = &"graze_reflect"

const LIGHTNING_RANGE_PX: float = 230.0
const LIGHTNING_MAX_HOPS: int = 3
const LIGHTNING_DAMAGE_RATIO: float = 0.42
const LIGHTNING_BASE_CHANCE: float = 0.36
const LIGHTNING_RELIC_CHANCE: float = 0.85

const CORPSE_POP_RADIUS_PX: float = 125.0
const CORPSE_POP_BASE_DAMAGE: float = 34.0
const CORPSE_POP_BASE_CHANCE: float = 0.25
const CORPSE_POP_RELIC_CHANCE: float = 0.62

const EXECUTE_HP_RATIO_THRESHOLD: float = 0.18
const GRAZE_REFLECT_SEARCH_PX: float = 84.0
const GRAZE_REFLECT_BASE_DAMAGE: float = 46.0
const GRAZE_REFLECT_BOSS_STAGGER: float = 65.0

## 锯齿感电连锁电弧短寿命视觉节点。
class _LightningArcVFX extends Node2D:
	var points: PackedVector2Array = PackedVector2Array()
	var _timer: float = 0.22
	const _DURATION: float = 0.22

	func _ready() -> void:
		z_index = 74
		queue_redraw()

	func _process(delta: float) -> void:
		var engine_scale: float = Engine.time_scale
		var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
		var dt: float = TimeManager.get_combat_delta(real_delta)
		if dt <= 0.0:
			return
		_timer -= dt
		if _timer <= 0.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if points.size() < 2:
			return
		var u: float = clampf(_timer / _DURATION, 0.0, 1.0)
		var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
		var local_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in points:
			local_pts.append(p - global_position)
		# 外层宽电浆辉光 + 主电弧 + 炽白核心
		draw_polyline(local_pts, Color(0.24, 1.25, 2.05, 0.34 * u * op), 12.0, true)
		draw_polyline(local_pts, Color(0.42, 1.85, 2.35, 0.86 * u * op), 5.2, true)
		draw_polyline(local_pts, Color(1.95, 1.92, 1.35, 0.98 * u * op), 2.4, true)
		# 分叉次级闪电支脉（Forked Branches）+ 端点电击爆裂环
		for i: int in range(1, local_pts.size() - 1):
			var pt: Vector2 = local_pts[i]
			var seg_d: Vector2 = (local_pts[i + 1] - local_pts[i - 1]).normalized()
			var br_dir: Vector2 = Vector2(-seg_d.y, seg_d.x) * (1.0 if (i % 2 == 0) else -1.0)
			var br_mid: Vector2 = pt + (br_dir + seg_d * 0.4).normalized() * 20.0
			var br_tip: Vector2 = br_mid + (br_dir * 0.8 - seg_d * 0.3).normalized() * 16.0
			draw_polyline(PackedVector2Array([pt, br_mid, br_tip]), Color(0.36, 1.75, 2.25, 0.78 * u * op), 2.4, true)
		var end_pt: Vector2 = local_pts[local_pts.size() - 1]
		draw_arc(end_pt, lerpf(10.0, 32.0, 1.0 - u), 0.0, TAU, 24, Color(0.45, 2.05, 2.45, 0.88 * u * op), 2.8 * u, true)
		draw_circle(end_pt, 8.0 * u, Color(1.95, 1.95, 1.65, 0.92 * u * op))

## 极限擦弹「已读不回」青金追踪反击弹。
class _ReflectedCounterBolt extends Node2D:
	var target: EnemyBase = null
	var damage: float = 46.0
	var stagger_damage: float = 65.0
	var speed: float = 960.0
	var _velocity: Vector2 = Vector2.RIGHT * 960.0
	var _life: float = 1.6
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		z_index = 78
		queue_redraw()

	func _process(delta: float) -> void:
		var engine_scale: float = Engine.time_scale
		var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
		var dt: float = TimeManager.get_combat_delta(real_delta)
		if dt <= 0.0:
			return
		_life -= dt
		if _life <= 0.0:
			queue_free()
			return
		if target != null and is_instance_valid(target) and target.is_alive():
			var to_t: Vector2 = target.global_position - global_position
			var dist: float = to_t.length()
			if dist <= maxf(target.get_hit_radius_px() + 18.0, 32.0):
				_impact_target()
				return
			_velocity = (to_t / dist) * speed
		global_position += _velocity * dt
		_trail.append(global_position)
		if _trail.size() > 7:
			_trail.pop_front()
		queue_redraw()

	func _impact_target() -> void:
		if target != null and is_instance_valid(target) and target.is_alive():
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				GRAZE_REFLECT_SOURCE_ID,
				damage,
				0.25,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				false
			)
			DamagePipeline.process_damage(ctx, target)
			if target.stagger_enabled:
				target.add_stagger_damage(stagger_damage)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(target.global_position, Color(0.32, 2.15, 2.45, 1.0), 0.95)
				AudioManager.play_sfx(&"sfx_crit", 0.08, -1.0, 0.04)
		queue_free()

	func _draw() -> void:
		var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
		for i: int in range(_trail.size()):
			var t_u: float = float(i + 1) / float(_trail.size())
			var lp: Vector2 = _trail[i] - global_position
			draw_circle(lp, 11.5 * t_u, Color(0.28, 1.55, 2.15, 0.34 * t_u * op))
			draw_circle(lp, 5.2 * t_u, Color(1.95, 1.68, 0.36, 0.58 * t_u * op))
		draw_circle(Vector2.ZERO, 16.0, Color(0.28, 1.65, 2.25, 0.42 * op))
		draw_circle(Vector2.ZERO, 8.0, Color(1.95, 1.85, 0.56, 0.98 * op))
		draw_arc(Vector2.ZERO, 12.5, 0.0, TAU, 20, Color(1.95, 2.15, 2.25, 0.94 * op), 2.2, true)
		# 彗星十字星芒头
		draw_line(Vector2(-18.0, 0.0), Vector2(18.0, 0.0), Color(1.95, 2.15, 2.25, 0.92 * op), 2.6, true)
		draw_line(Vector2(0.0, -18.0), Vector2(0.0, 18.0), Color(0.42, 2.05, 2.35, 0.92 * op), 2.6, true)

## 单元测试可开启确定性触发（100% 触发感电连锁与尸爆），默认关闭使用正常构筑概率。
var force_deterministic_procs: bool = false
## 遥测与测试断言计数器。
var lightning_chains_triggered: int = 0
var corpse_explosions_triggered: int = 0
var executes_triggered: int = 0
var graze_reflects_triggered: int = 0

var _player: PlayerController = null
var _level_up_manager: LevelUpManager = null
var _hazards_container: Node2D = null
var _vfx_parent: Node2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _corpse_vfx_frame: int = -1
var _corpse_vfx_count: int = 0

func _ready() -> void:
	_rng.randomize()
	_connect_signals()

func _exit_tree() -> void:
	_disconnect_signals()

func setup(
	p_player: PlayerController,
	p_lvl_mgr: LevelUpManager,
	p_hazards_container: Node2D = null,
	p_vfx_parent: Node2D = null
) -> void:
	_player = p_player
	_level_up_manager = p_lvl_mgr
	_hazards_container = p_hazards_container
	_vfx_parent = p_vfx_parent

func reset_counters() -> void:
	lightning_chains_triggered = 0
	corpse_explosions_triggered = 0
	executes_triggered = 0
	graze_reflects_triggered = 0
	_corpse_vfx_frame = -1
	_corpse_vfx_count = 0

func _connect_signals() -> void:
	if not EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.connect(_on_crit_triggered)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)
	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)

func _disconnect_signals() -> void:
	if EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.disconnect(_on_crit_triggered)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)

func _on_crit_triggered(target: Node2D, ctx: AttackContext, is_super_crit: bool) -> void:
	if not is_inside_tree() or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	if target == null or not is_instance_valid(target) or ctx == null:
		return
	if not DamagePipeline.can_context_trigger_on_crit(ctx, true):
		return

	# 1. 超暴击或高暴击（>=35%）残血非 Boss 处决：「优化！」
	if target is EnemyBase:
		var eb: EnemyBase = target as EnemyBase
		var high_crit: bool = is_super_crit or _player.get_base_crit_chance() >= 0.35 or force_deterministic_procs
		if high_crit and eb.is_alive() and not eb.is_boss_enemy and eb.max_hp > 1.0:
			if (eb.current_hp / eb.max_hp) <= EXECUTE_HP_RATIO_THRESHOLD:
				var exec_dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
					ctx,
					eb,
					EXECUTE_SOURCE_ID,
					eb.current_hp + 20.0,
					EXECUTE_SOURCE_ID,
					-1,
					0.0,
					0.0,
					1.0,
					false,
					1
				)
				if exec_dispatch.allowed and exec_dispatch.context != null:
					DamagePipeline.process_damage(exec_dispatch.context, eb, 0.99, 0.99)
					executes_triggered += 1
					VFXManager.spawn_impact_cross_flare(eb.global_position, Color(2.15, 0.34, 0.58, 1.0), 1.42, true)
					VFXManager.trigger_chromatic_pulse(0.012, 0.14)
					VFXManager.spawn_comic_pop(eb.global_position + Vector2(0.0, -34.0), "优化！", Color(1.0, 0.32, 0.42, 1.0), 26)

	# 2. 暴击感电连锁（经 DamagePipeline 规则 5/6/7/8/9/10/11 严密保护）
	var has_elec_relic: bool = false
	if _level_up_manager != null:
		has_elec_relic = (_level_up_manager.get_relic_stacks(&"R02") > 0 or _level_up_manager.get_relic_stacks(&"R01") > 0)
	var chance: float = 1.0 if (force_deterministic_procs or is_super_crit) else (LIGHTNING_RELIC_CHANCE if has_elec_relic else LIGHTNING_BASE_CHANCE)
	if _rng.randf() > chance:
		return

	var neighbors: Array[EnemyBase] = _find_nearby_enemies(target.global_position, LIGHTNING_RANGE_PX, target, LIGHTNING_MAX_HOPS)
	if neighbors.is_empty():
		return
	var relic_num_id: int = DamagePipeline.get_relic_runtime_id(&"proc_chain_lightning")
	var chain_dmg: float = maxf(ctx.base_damage * LIGHTNING_DAMAGE_RATIO, 8.0)
	var prev_pos: Vector2 = target.global_position
	var chained_any: bool = false

	for idx: int in range(neighbors.size()):
		var nb: EnemyBase = neighbors[idx]
		var icd: float = 0.0 if idx > 0 else 0.08
		var dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			ctx,
			nb,
			LIGHTNING_SOURCE_ID,
			chain_dmg,
			LIGHTNING_SOURCE_ID,
			relic_num_id if idx == 0 else -1,
			icd,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false,
			1
		)
		if not dispatch.allowed or dispatch.context == null:
			break
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(dispatch.context, nb, 0.99, 0.99)
		if res.accepted:
			chained_any = true
			if nb.stagger_enabled:
				nb.add_stagger_damage(14.0)
			if dispatch.spawn_vfx:
				_spawn_lightning_arc(prev_pos, nb.global_position)
			prev_pos = nb.global_position
	if chained_any:
		lightning_chains_triggered += 1

func _on_enemy_killed(enemy: Node2D, ctx: AttackContext, world_pos: Vector2) -> void:
	if not is_inside_tree() or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	if ctx == null:
		return
	# 防止尸爆无限自我递归（DamagePipeline 规则 5 也会拦截，此处提前剪枝）
	if ctx.source_id == CORPSE_POP_SOURCE_ID:
		return
	var has_pop_relic: bool = false
	if _level_up_manager != null:
		has_pop_relic = (_level_up_manager.get_relic_stacks(&"R04") > 0 or _level_up_manager.get_relic_stacks(&"R20") > 0)
	var chance: float = 1.0 if force_deterministic_procs else (CORPSE_POP_RELIC_CHANCE if has_pop_relic else CORPSE_POP_BASE_CHANCE)
	if _rng.randf() > chance:
		return

	var neighbors: Array[EnemyBase] = _find_nearby_enemies(world_pos, CORPSE_POP_RADIUS_PX, enemy, 5)
	if neighbors.is_empty():
		return
	var pop_dmg: float = clampf(ctx.base_damage * 0.45, CORPSE_POP_BASE_DAMAGE, 140.0)
	var hit_any: bool = false
	for nb: EnemyBase in neighbors:
		var dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			ctx,
			nb,
			CORPSE_POP_SOURCE_ID,
			pop_dmg,
			CORPSE_POP_SOURCE_ID,
			-1,
			0.0,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false,
			1,
			true
		)
		if not dispatch.allowed or dispatch.context == null:
			continue
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(dispatch.context, nb, 0.99, 0.99)
		if res.accepted:
			hit_any = true
	if hit_any:
		corpse_explosions_triggered += 1
		var frame_key: int = Engine.get_process_frames() * 1000003 + Engine.get_physics_frames()
		if frame_key != _corpse_vfx_frame:
			_corpse_vfx_frame = frame_key
			_corpse_vfx_count = 0
		# 同帧大范围连锁尸爆仅渲染前 2 次全套光环/耀斑/冲击波，避免 150 怪连环爆时掉帧刺眼
		if _corpse_vfx_count < 2:
			_corpse_vfx_count += 1
			VFXManager.spawn_aura_pulse(world_pos, CORPSE_POP_RADIUS_PX, Color(1.0, 0.42, 0.18, 0.90), Color(1.0, 0.84, 0.24, 0.92), 0.28)
			VFXManager.spawn_impact_cross_flare(world_pos, Color(1.95, 0.78, 0.24, 1.0), 1.12, false)
			VFXManager.trigger_screen_shockwave(world_pos, 0.028, 0.24, Color(1.95, 0.85, 0.26, 1.0))
			VFXManager.spawn_hit_spark(world_pos, Color(1.85, 0.72, 0.22, 1.0), 0.85)

func _on_graze_success(hazard_id: int, is_boss_hazard: bool, _energy_gained: float, world_pos: Vector2) -> void:
	if not is_inside_tree() or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	# 1. 若擦到的是非 Boss 普通弹幕，直接将其反制消融并化作青金追踪弹飞回敌阵！
	if not is_boss_hazard:
		var matched_hazard: HazardBase = _find_grazed_hazard(hazard_id, world_pos)
		if matched_hazard != null and not matched_hazard.is_contact_hazard:
			if PoolManager.is_managed_node(matched_hazard):
				PoolManager.release_node(matched_hazard)
			else:
				matched_hazard.queue_free()

	# 2. 锁定最近敌人或 Boss，发射「已读不回」追踪反击弹
	var target: EnemyBase = _find_nearest_enemy_for_reflect(world_pos, is_boss_hazard)
	if target == null:
		return
	var bolt: _ReflectedCounterBolt = _ReflectedCounterBolt.new()
	bolt.global_position = world_pos
	bolt.target = target
	bolt.damage = GRAZE_REFLECT_BASE_DAMAGE * (1.25 if is_boss_hazard else 1.0)
	bolt.stagger_damage = GRAZE_REFLECT_BOSS_STAGGER if is_boss_hazard else 35.0
	var host: Node = _vfx_parent if (_vfx_parent != null and is_instance_valid(_vfx_parent)) else (_player.get_parent() if _player.get_parent() != null else self)
	host.add_child(bolt)
	graze_reflects_triggered += 1
	VFXManager.spawn_comic_pop(world_pos + Vector2(0.0, -48.0), "已读不回!", Color(0.32, 0.96, 1.0, 1.0), 26)

func _find_grazed_hazard(hazard_id: int, world_pos: Vector2) -> HazardBase:
	if _hazards_container == null or not is_instance_valid(_hazards_container):
		return null
	var nearest: HazardBase = null
	var best_d2: float = GRAZE_REFLECT_SEARCH_PX * GRAZE_REFLECT_SEARCH_PX
	for child: Node in _hazards_container.get_children():
		if child is HazardBase and is_instance_valid(child):
			var h: HazardBase = child as HazardBase
			if not h.visible or h.is_contact_hazard:
				continue
			if h.hazard_id == hazard_id:
				return h
			var d2: float = world_pos.distance_squared_to(h.global_position)
			if d2 < best_d2:
				best_d2 = d2
				nearest = h
	return nearest

func _find_nearest_enemy_for_reflect(origin: Vector2, prefer_boss: bool) -> EnemyBase:
	var best: EnemyBase = null
	var best_score: float = INF
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node):
			var eb: EnemyBase = node as EnemyBase
			if not eb.is_alive():
				continue
			var d: float = origin.distance_to(eb.global_position)
			if d > 880.0:
				continue
			var score: float = d * (0.35 if (prefer_boss and eb.is_boss_enemy) else 1.0)
			if score < best_score:
				best_score = score
				best = eb
	return best

func _find_nearby_enemies(center: Vector2, radius: float, exclude: Node, max_count: int) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	var r_sq: float = radius * radius
	var candidates: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), center, radius) if is_inside_tree() else []
	for eb: EnemyBase in candidates:
		if eb == exclude or not is_instance_valid(eb) or not eb.is_alive():
			continue
		if center.distance_squared_to(eb.global_position) <= r_sq:
			found.append(eb)
	found.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool:
		return center.distance_squared_to(a.global_position) < center.distance_squared_to(b.global_position)
	)
	if found.size() > max_count:
		found.resize(max_count)
	return found

func _spawn_lightning_arc(from_pos: Vector2, to_pos: Vector2) -> void:
	var arc: _LightningArcVFX = _LightningArcVFX.new()
	arc.global_position = from_pos
	var pts: PackedVector2Array = PackedVector2Array([from_pos])
	var segs: int = 4
	var delta_v: Vector2 = to_pos - from_pos
	var perp: Vector2 = Vector2(-delta_v.y, delta_v.x).normalized() if delta_v.length_squared() > 1.0 else Vector2.UP
	for i: int in range(1, segs):
		var u: float = float(i) / float(segs)
		var jitter: float = _rng.randf_range(-16.0, 16.0)
		pts.append(from_pos.lerp(to_pos, u) + perp * jitter)
	pts.append(to_pos)
	arc.points = pts
	var host: Node = _vfx_parent if (_vfx_parent != null and is_instance_valid(_vfx_parent)) else (_player.get_parent() if (_player != null and _player.get_parent() != null) else self)
	host.add_child(arc)

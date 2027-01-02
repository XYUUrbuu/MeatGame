class_name UltimateController
extends Node
## 觉醒奥义控制器：满 100 能量按 R（或 ultimate 动作）触发 Cut-in 冻结演出 + 四角色差异化专属奥义清算。
##
## 1. 蝴蝶忍（ULT_LIN_JIABAN）：虫之呼吸 · 蜈蚣之舞「百足蛇腹」六连 Z 字日轮刀极速穿刺 + 高额失衡破韧（+125）+ 全场紫藤花毒印延迟同步引爆；
## 2. 波奇（ULT_JUAN_AQIANG）：孤独摇滚·黑金巨型吉他 180° 最密半圆横扫（举起→极速划过→急停定格）+ 强力击退破韧 + 4s 移速(+30%)/攻速(+35%) 摇滚亢奋；
## 3. 星野（ULT_CYBER_MONK）：阿拜多斯临战铁壁护盾冲击波 + 清除全屏普通敌方弹幕 + 回复 15% 生命 + 护盾；
## 4. 橘福福（ULT_JU_FUFU）：烈焰虎爪狂舞三段范围灼烧爆破 + 赋予目标 5s 易伤标记。
## 统一保留 22s 冷却、2s 施放后回能锁定与 Boss 单次大招伤害上限保护（≤9% Max HP，且豁免 Boss 单击 6% 二次折减）。

const MAX_ULT_ENERGY: float = 100.0
const CUTIN_DURATION_SEC: float = 0.95
const CUTIN_REASON: StringName = &"player_ultimate"
const CHARACTER_ID: StringName = &"lin_jiaban"
const ULT_ID_LIN_JIABAN: StringName = &"ULT_LIN_JIABAN"
const ULT_ID_JUAN_AQIANG: StringName = &"ULT_JUAN_AQIANG"
const ULT_ID_CYBER_MONK: StringName = &"ULT_CYBER_MONK"
const ULT_ID_JU_FUFU: StringName = &"ULT_JU_FUFU"

const BASE_ULT_DAMAGE: float = 220.0
const ULT_RADIUS_PX: float = 920.0
const KILL_ENERGY_NORMAL: float = 0.60
const KILL_ENERGY_NORMAL_QUICK: float = 0.90
const KILL_ENERGY_ELITE: float = 8.0
const ULT_COOLDOWN_SEC: float = 22.0
const POST_CAST_LOCKOUT_SEC: float = 2.0
const BOSS_ULT_MAX_HP_RATIO: float = 0.09

## 4 名角色专属机制参数（总强度均衡）。
const LIN_STAGGER_DAMAGE: float = 125.0
const SHINOBU_POISON_BURST_RATIO: float = 0.46
const SHINOBU_DETONATE_STAGGER_BONUS: float = 25.0
const SHINOBU_VULN_MULT: float = 1.22
const SHINOBU_VULN_DURATION_SEC: float = 4.0
const JUAN_BUFF_DURATION_SEC: float = 4.0
const JUAN_SPEED_MULT: float = 1.30
const JUAN_ATK_SPEED_BONUS: float = 0.35
const BOCCHI_SWEEP_RADIUS_PX: float = 580.0
const BOCCHI_SWEEP_HALF_ARC_RAD: float = PI * 0.5
const BOCCHI_SWEEP_DAMAGE_MULT: float = 1.68
const BOCCHI_SWEEP_KNOCKBACK_IMPULSE: float = 440.0
const BOCCHI_SWEEP_STAGGER_DAMAGE: float = 70.0
const MONK_HEAL_RATIO: float = 0.15
const MONK_SHIELD_AMOUNT: float = 55.0
const MONK_SHIELD_DURATION_SEC: float = 8.0
const MONK_KNOCKBACK_IMPULSE: float = 360.0
const JUFUFU_FLURRY_HITS: int = 3
const JUFUFU_VULN_MULT: float = 1.35
const JUFUFU_VULN_DURATION_SEC: float = 5.0

signal ultimate_impact_executed(enemies_hit: int, hazards_cleared: int)

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _run_state: RunState = null
var _hazards_container: Node2D = null
var _cutin_overlay: UltimateCutinOverlay = null
var _cutin_handle: int = -1
var _is_casting: bool = false
var _resolving_impact: bool = false
var _casting_character: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
var _last_cast_ult_id: StringName = ULT_ID_LIN_JIABAN
var _last_guitar_sweep_angle: float = 0.0
var _last_guitar_sweep_hits: int = 0
var _last_shinobu_waypoints: Array[Vector2] = []
var _last_shinobu_detonation_hits: int = 0
var _cooldown_remaining: float = 0.0
var _energy_lockout_remaining: float = 0.0

## 按角色枚举返回对应的专属奥义伤害来源 ID（用于 DamagePipeline 与结算 DPS 统计）。
static func get_ult_source_id_for_character(cid: RunConfig.CharacterId) -> StringName:
	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			return ULT_ID_JUAN_AQIANG
		RunConfig.CharacterId.CYBER_MONK:
			return ULT_ID_CYBER_MONK
		RunConfig.CharacterId.JU_FUFU:
			return ULT_ID_JU_FUFU
		_:
			return ULT_ID_LIN_JIABAN

## 判断给定伤害来源 ID 是否属于任意角色的觉醒奥义。
static func is_ultimate_source_id(sid: StringName) -> bool:
	return (
		sid == ULT_ID_LIN_JIABAN
		or sid == ULT_ID_JUAN_AQIANG
		or sid == ULT_ID_CYBER_MONK
		or sid == ULT_ID_JU_FUFU
	)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _exit_tree() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	_release_cutin_state()

func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_run_state: RunState,
	p_hazards_container: Node2D,
	p_cutin_overlay: UltimateCutinOverlay = null
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_run_state = p_run_state
	_hazards_container = p_hazards_container
	_cutin_overlay = p_cutin_overlay
	if _cutin_overlay != null and not _cutin_overlay.cutin_finished.is_connected(_on_cutin_finished):
		_cutin_overlay.cutin_finished.connect(_on_cutin_finished)

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.is_dead or TimeManager.is_paused():
		return
	var triggered: bool = false
	if InputMap.has_action(&"ultimate") and event.is_action_pressed(&"ultimate"):
		triggered = true
	elif event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_R:
			triggered = true
	if triggered and try_cast_ultimate():
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _is_casting or _player == null or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(_cooldown_remaining - combat_delta, 0.0)
	if _energy_lockout_remaining > 0.0:
		_energy_lockout_remaining = maxf(_energy_lockout_remaining - combat_delta, 0.0)

func get_cooldown_remaining() -> float:
	return _cooldown_remaining

func get_energy_lockout_remaining() -> float:
	return _energy_lockout_remaining

## 返回当前选中角色对应的专属奥义 ID。
func get_active_ult_source_id() -> StringName:
	return get_ult_source_id_for_character(RunConfig.selected_character)

## 返回最近一次施放的专属奥义 ID。
func get_last_cast_ult_source_id() -> StringName:
	return _last_cast_ult_id

## 返回最近一次波奇巨型吉他 180° 横扫选定的中心朝向角（弧度）。
func get_last_guitar_sweep_angle() -> float:
	return _last_guitar_sweep_angle

## 返回最近一次波奇巨型吉他 180° 横扫命中的敌人数。
func get_last_guitar_sweep_hits() -> int:
	return _last_guitar_sweep_hits

## 返回最近一次蝴蝶忍「百足蛇腹」生成的 6 段 Z 字穿刺路径点（共 7 个顶点）。
func get_last_shinobu_waypoints() -> Array[Vector2]:
	return _last_shinobu_waypoints.duplicate()

## 返回最近一次蝴蝶忍紫藤花毒印延迟同步引爆实际引爆的敌人数。
func get_last_shinobu_detonation_hits() -> int:
	return _last_shinobu_detonation_hits

## 在给定半径内寻找覆盖最多存活敌人的 180° 半圆中心角（人数相同时优先含 Boss/精英与更紧凑的簇；无敌人时回退当前朝向）。
func find_densest_180_direction(origin: Vector2, radius_px: float, fallback_dir: Vector2) -> float:
	var fallback_angle: float = fallback_dir.angle() if fallback_dir.length_squared() > 0.001 else 0.0
	if not is_inside_tree():
		return fallback_angle
	var entries: Array[Dictionary] = []
	for e: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), origin, radius_px):
		if e == null or not is_instance_valid(e) or not e.is_alive():
			continue
		var rel: Vector2 = e.global_position - origin
		var dist: float = rel.length()
		if dist > radius_px:
			continue
		if dist < 1.0:
			continue
		var ang: float = fposmod(rel.angle(), TAU)
		var is_elite: bool = e.enemy_data != null and e.enemy_data.is_elite
		# 人数绝对优先（每名敌人 1.0），同人数时以小权重向 Boss(+0.25)/精英(+0.08)倾斜
		var weight: float = 1.0 + (0.25 if e.is_boss_enemy else (0.08 if is_elite else 0.0))
		entries.append({"angle": ang, "weight": weight})
	if entries.is_empty():
		return fallback_angle
	if entries.size() == 1:
		return wrapf(float(entries[0]["angle"]), -PI, PI)

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["angle"]) < float(b["angle"])
	)
	var n: int = entries.size()
	var ext_angles: PackedFloat32Array = PackedFloat32Array()
	var ext_weights: PackedFloat32Array = PackedFloat32Array()
	ext_angles.resize(n * 2)
	ext_weights.resize(n * 2)
	for i: int in range(n):
		var a: float = float(entries[i]["angle"])
		var w: float = float(entries[i]["weight"])
		ext_angles[i] = a
		ext_weights[i] = w
		ext_angles[i + n] = a + TAU
		ext_weights[i + n] = w

	# 窗口略小于严格 180°（PI - 0.02），防止恰好相对 180° 的两只怪把朝向拉歪到 90° 侧面
	var max_window_span: float = PI - 0.02
	var best_weight: float = -1.0
	var best_span: float = INF
	var best_center: float = fallback_angle
	var right_idx: int = 0
	var cur_weight: float = 0.0
	for left_idx: int in range(n):
		if right_idx < left_idx:
			right_idx = left_idx
			cur_weight = 0.0
		while right_idx < left_idx + n and (ext_angles[right_idx] - ext_angles[left_idx]) <= max_window_span:
			cur_weight += ext_weights[right_idx]
			right_idx += 1
		var covered_end: int = right_idx - 1
		if covered_end >= left_idx:
			var span: float = ext_angles[covered_end] - ext_angles[left_idx]
			if cur_weight > best_weight + 0.0001 or (absf(cur_weight - best_weight) <= 0.0001 and span < best_span):
				best_weight = cur_weight
				best_span = span
				best_center = (ext_angles[left_idx] + ext_angles[covered_end]) * 0.5
		cur_weight -= ext_weights[left_idx]
	return wrapf(best_center, -PI, PI)

func is_ready() -> bool:
	return _run_state != null and _run_state.ult_energy >= MAX_ULT_ENERGY and _cooldown_remaining <= 0.0 and not _is_casting and _player != null and not _player.is_dead

func is_casting() -> bool:
	return _is_casting

func add_energy(amount: float) -> void:
	if _run_state == null or amount <= 0.0:
		return
	_run_state.ult_energy = minf(_run_state.ult_energy + amount, MAX_ULT_ENERGY)

func try_cast_ultimate() -> bool:
	if not is_ready():
		return false
	_is_casting = true
	_casting_character = RunConfig.selected_character
	_last_cast_ult_id = get_ult_source_id_for_character(_casting_character)
	_run_state.ult_energy = 0.0
	_cooldown_remaining = ULT_COOLDOWN_SEC
	_energy_lockout_remaining = POST_CAST_LOCKOUT_SEC
	var prev_casts: int = int(_run_state.telemetry.get("ult_cast_count", 0))
	_run_state.telemetry["ult_cast_count"] = prev_casts + 1

	_player.set_ult_cutin_active(true)
	_cutin_handle = TimeManager.request_cutin(0.0, CUTIN_DURATION_SEC, 10, CUTIN_REASON)
	EventBus.ultimate_cast.emit(StringName(RunConfig.get_character_key(_casting_character)))
	VFXManager.flash_speedlines(CUTIN_DURATION_SEC, 0.85)

	if _cutin_overlay != null:
		var ult_tex: Texture2D = PlaceholderArt.get_character_ult_texture(int(_casting_character))
		if _casting_character == RunConfig.CharacterId.JU_FUFU:
			_cutin_overlay.play_cutin(
				"橘福福 · 烈焰虎爪狂舞",
				"烈焰虎爪——把所有需求全都拍碎点燃喵！！",
				CUTIN_DURATION_SEC,
				ult_tex,
				Color(1.0, 0.56, 0.16, 1.0)
			)
		elif _casting_character == RunConfig.CharacterId.JUAN_AQIANG:
			_cutin_overlay.play_cutin(
				"波奇 · 孤独摇滚·巨型吉他180°横扫",
				"不、不要看我啦——黑金大吉他 180° 横扫！！",
				CUTIN_DURATION_SEC,
				ult_tex,
				Color(1.0, 0.56, 0.78, 1.0)
			)
		elif _casting_character == RunConfig.CharacterId.CYBER_MONK:
			_cutin_overlay.play_cutin(
				"星野 · 临战铁壁·午睡禁区",
				"うへぇ～大叔要展开铁壁清场咯，别打扰午睡呀！",
				CUTIN_DURATION_SEC,
				ult_tex,
				Color(0.46, 0.84, 1.0, 1.0)
			)
		else:
			_cutin_overlay.play_cutin(
				"蝴蝶忍 · 虫之呼吸·百足蛇腹",
				"虫之呼吸 蜈蚣之舞·百足蛇腹——紫藤花毒，绽放吧！",
				CUTIN_DURATION_SEC,
				ult_tex,
				Color(0.76, 0.56, 1.0, 1.0)
			)
	else:
		_on_cutin_finished()
	return true

## 供自动化测试在无帧等待条件下立即完成 Cut-in 并触发全屏清算。
func finish_cutin_now() -> void:
	if not _is_casting:
		return
	if _cutin_overlay != null and _cutin_overlay.is_playing():
		_cutin_overlay.finish_immediately()
	else:
		_on_cutin_finished()

func reset() -> void:
	_cooldown_remaining = 0.0
	_energy_lockout_remaining = 0.0
	_casting_character = RunConfig.selected_character
	_last_cast_ult_id = get_ult_source_id_for_character(_casting_character)
	_last_guitar_sweep_angle = 0.0
	_last_guitar_sweep_hits = 0
	_last_shinobu_waypoints.clear()
	_last_shinobu_detonation_hits = 0
	_release_cutin_state()
	if _cutin_overlay != null:
		_cutin_overlay.cancel()

func _on_cutin_finished() -> void:
	if not _is_casting:
		return
	_resolving_impact = true
	var cid: RunConfig.CharacterId = _casting_character
	var ult_source_id: StringName = get_ult_source_id_for_character(cid)
	_last_cast_ult_id = ult_source_id
	_release_cutin_state()
	if _player == null or not is_instance_valid(_player):
		_resolving_impact = false
		return

	var mult: float = _weapon_controller.bonus_damage_multiplier if _weapon_controller != null else 1.0
	var ult_dmg: float = BASE_ULT_DAMAGE * mult
	var origin: Vector2 = _player.global_position
	var hit_count: int = 0
	var cleared_hazards: int = _clear_ordinary_hazards(origin, cid == RunConfig.CharacterId.CYBER_MONK)

	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			hit_count = _execute_bocchi_guitar_sweep(origin, ult_dmg, ult_source_id)
		RunConfig.CharacterId.CYBER_MONK:
			hit_count = _execute_monk_lotus_domain(origin, ult_dmg, ult_source_id)
		RunConfig.CharacterId.JU_FUFU:
			hit_count = _execute_jufufu_tiger_flurry(origin, ult_dmg, ult_source_id)
		_:
			hit_count = _execute_shinobu_centipede_dance(origin, ult_dmg, ult_source_id)

	_resolving_impact = false
	ultimate_impact_executed.emit(hit_count, cleared_hazards)

func _clear_ordinary_hazards(origin: Vector2, full_arena: bool) -> int:
	var cleared: int = 0
	if _hazards_container == null or not is_instance_valid(_hazards_container):
		return 0
	var children: Array[Node] = _hazards_container.get_children()
	for child: Node in children:
		if child is HazardBase and (child as CanvasItem).visible:
			var h: HazardBase = child as HazardBase
			if not h.is_boss and not h.is_contact_hazard:
				if full_arena or origin.distance_to(h.global_position) <= ULT_RADIUS_PX:
					if not PoolManager.release_node(h):
						h.queue_free()
					cleared += 1
	return cleared

## 1. 蝴蝶忍：虫之呼吸 · 蜈蚣之舞「百足蛇腹」六连 Z 字日轮刀极速穿刺 + 高额失衡破韧 + 紫藤花毒印延迟同步引爆。
func _execute_shinobu_centipede_dance(origin: Vector2, ult_dmg: float, ult_source_id: StringName) -> int:
	var hit_count: int = 0
	var marked_enemies: Array[EnemyBase] = []
	var marked_nodes: Array[Node2D] = []
	if is_inside_tree():
		for e: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), origin, ULT_RADIUS_PX):
			if e == null or not is_instance_valid(e) or not e.is_alive() or origin.distance_to(e.global_position) > ULT_RADIUS_PX:
				continue
			# Boss 当场吃满单重 9% 上限伤害与高破韧，普通/精英吃首段穿刺并挂紫藤毒印待 0.60s 后同步二次引爆！
			var pierce_raw: float = ult_dmg * (1.15 if e.is_boss_enemy else 0.78)
			var target_dmg: float = _cap_boss_ult_damage(e, pierce_raw, BOSS_ULT_MAX_HP_RATIO)
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				ult_source_id,
				target_dmg,
				1.0,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				false
			)
			DamagePipeline.process_damage(ctx, e, 0.0, -1.0)
			if is_instance_valid(e) and e.is_alive():
				if e.stagger_enabled:
					e.add_stagger_damage(LIN_STAGGER_DAMAGE)
				e.apply_vulnerability(SHINOBU_VULN_MULT, SHINOBU_VULN_DURATION_SEC)
				marked_enemies.append(e)
				marked_nodes.append(e)
			hit_count += 1

	var waypoints: Array[Vector2] = _build_shinobu_zigzag_waypoints(origin, marked_enemies)
	_last_shinobu_waypoints = waypoints
	_last_shinobu_detonation_hits = 0

	# 封存弱引用清单供 0.60s 紫藤花毒印同时引爆（若中途 reset/回池则安全取消，零悬空引用）
	var marked_refs: Array[WeakRef] = []
	for em: EnemyBase in marked_enemies:
		marked_refs.append(weakref(em))
	var poison_burst_dmg: float = ult_dmg * SHINOBU_POISON_BURST_RATIO
	var on_detonate: Callable = func() -> void:
		_detonate_shinobu_wisteria_marks(marked_refs, poison_burst_dmg, ult_source_id)

	VFXManager.spawn_ultimate_centipede_dance(origin, waypoints, marked_nodes, _player, on_detonate)
	VFXManager.spawn_comic_pop(origin + Vector2(0.0, -142.0), "🦋 虫之呼吸 · 百足蛇腹!", Color(0.84, 0.64, 1.0, 1.0), 36)
	VFXManager.add_camera_trauma(0.42)
	return hit_count

func _build_shinobu_zigzag_waypoints(origin: Vector2, targets: Array[EnemyBase]) -> Array[Vector2]:
	# 屏幕安全可视 Z 字骨架（左右交替折返，100% 完整呈现在 1920×1080 视野内）
	var base_slots: Array[Vector2] = [
		Vector2(-380.0, -235.0),
		Vector2(410.0, -140.0),
		Vector2(-420.0, 18.0),
		Vector2(405.0, 165.0),
		Vector2(-325.0, 255.0),
	]
	var used_ids: Dictionary = {}
	var waypoints: Array[Vector2] = [origin]
	for slot: Vector2 in base_slots:
		var slot_world: Vector2 = origin + slot
		var best_pos: Vector2 = slot_world
		var best_score: float = -INF
		var best_eid: int = -1
		for e: EnemyBase in targets:
			if e == null or not is_instance_valid(e) or not e.is_alive():
				continue
			var eid: int = e.get_instance_id()
			if used_ids.has(eid):
				continue
			var rel: Vector2 = e.global_position - origin
			# 只吸附视野内的真实目标，保持 Z 字折线的凌厉宽幅与可读性
			if absf(rel.x) > 510.0 or absf(rel.y) > 330.0:
				continue
			if signf(rel.x) != 0.0 and signf(rel.x) != signf(slot.x):
				continue
			var dist_to_slot: float = rel.distance_to(slot)
			var prio: float = 280.0 if e.is_boss_enemy else (120.0 if (e.enemy_data != null and e.enemy_data.is_elite) else 0.0)
			var score: float = prio - dist_to_slot
			if score > best_score and dist_to_slot <= 290.0:
				best_score = score
				best_pos = e.global_position
				best_eid = eid
		if best_eid != -1:
			used_ids[best_eid] = true
		waypoints.append(best_pos)
	waypoints.append(origin)
	return waypoints

func _detonate_shinobu_wisteria_marks(marked_refs: Array[WeakRef], burst_dmg: float, ult_source_id: StringName) -> void:
	if not is_inside_tree() or _player == null or not is_instance_valid(_player):
		return
	var det_hits: int = 0
	for wr: WeakRef in marked_refs:
		var obj: Variant = wr.get_ref()
		if not (obj is EnemyBase) or not is_instance_valid(obj):
			continue
		var e: EnemyBase = obj as EnemyBase
		if not e.is_alive():
			continue
		if e.is_boss_enemy:
			# Boss 已在穿刺阶段吃满 9% 上限伤害，引爆时追加失衡压制与视觉毒爆而不突破 9% 血量护盾
			if e.stagger_enabled:
				e.add_stagger_damage(SHINOBU_DETONATE_STAGGER_BONUS)
			det_hits += 1
			continue
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			ult_source_id,
			burst_dmg,
			1.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false
		)
		DamagePipeline.process_damage(ctx, e, 0.0, -1.0)
		det_hits += 1
	_last_shinobu_detonation_hits = det_hits
	if det_hits > 0:
		VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -214.0), "✿ 紫藤花毒 · 同步引爆!!", Color(0.92, 0.68, 1.0, 1.0), 32)

## 2. 波奇：孤独摇滚·黑金巨型吉他 180° 最密半圆横扫（高举 → 极速 180° 划过 → 急停定格）+ 4s 移速/攻速摇滚亢奋。
func _execute_bocchi_guitar_sweep(origin: Vector2, ult_dmg: float, ult_source_id: StringName) -> int:
	var fallback_dir: Vector2 = _player.aim_direction if _player != null else Vector2.RIGHT
	var center_angle: float = find_densest_180_direction(origin, BOCCHI_SWEEP_RADIUS_PX, fallback_dir)
	var sweep_sign: float = -1.0 if cos(center_angle) < -0.05 else 1.0
	var hit_count: int = 0
	var sweep_raw_dmg: float = ult_dmg * BOCCHI_SWEEP_DAMAGE_MULT
	if is_inside_tree():
		for e: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), origin, BOCCHI_SWEEP_RADIUS_PX):
			if e == null or not is_instance_valid(e) or not e.is_alive():
				continue
			var rel: Vector2 = e.global_position - origin
			var dist: float = rel.length()
			if dist > BOCCHI_SWEEP_RADIUS_PX:
				continue
			if dist >= 1.0:
				var ang_diff: float = absf(angle_difference(center_angle, rel.angle()))
				if ang_diff > BOCCHI_SWEEP_HALF_ARC_RAD + 0.005:
					continue
			var target_dmg: float = _cap_boss_ult_damage(e, sweep_raw_dmg, BOSS_ULT_MAX_HP_RATIO)
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				ult_source_id,
				target_dmg,
				1.0,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				false
			)
			DamagePipeline.process_damage(ctx, e, 0.0, -1.0)
			if is_instance_valid(e) and e.is_alive():
				var out_dir: Vector2 = rel.normalized() if dist >= 1.0 else Vector2.from_angle(center_angle)
				var tan_dir: Vector2 = Vector2(-out_dir.y, out_dir.x) * sweep_sign
				var knock_dir: Vector2 = (out_dir * 0.72 + tan_dir * 0.28).normalized()
				e.apply_knockback(knock_dir * BOCCHI_SWEEP_KNOCKBACK_IMPULSE)
				if e.stagger_enabled:
					e.add_stagger_damage(BOCCHI_SWEEP_STAGGER_DAMAGE)
			hit_count += 1

	_last_guitar_sweep_angle = center_angle
	_last_guitar_sweep_hits = hit_count
	_player.apply_vent_speed_boost(JUAN_SPEED_MULT, JUAN_BUFF_DURATION_SEC)
	if _weapon_controller != null:
		_weapon_controller.apply_temp_attack_speed_boost(JUAN_ATK_SPEED_BONUS, JUAN_BUFF_DURATION_SEC)

	VFXManager.spawn_ultimate_guitar_sweep(origin, center_angle, BOCCHI_SWEEP_RADIUS_PX, _player)
	VFXManager.spawn_comic_pop(origin + Vector2(0.0, -64.0), "🎸 巨型吉他 180° 横扫!!", Color(1.0, 0.62, 0.84, 1.0), 38)
	VFXManager.add_camera_trauma(0.46)
	return hit_count

## 3. 星野：阿拜多斯临战光环铁壁冲击波 + 清除全屏普通弹幕 + 回复 15% 生命 + 55 护盾。
func _execute_monk_lotus_domain(origin: Vector2, ult_dmg: float, ult_source_id: StringName) -> int:
	var hit_count: int = 0
	if is_inside_tree():
		for e: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), origin, ULT_RADIUS_PX):
			if not e.is_alive() or origin.distance_to(e.global_position) > ULT_RADIUS_PX:
				continue
			var target_dmg: float = _cap_boss_ult_damage(e, ult_dmg * 0.85, BOSS_ULT_MAX_HP_RATIO)
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				ult_source_id,
				target_dmg,
				1.0,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				false
			)
			DamagePipeline.process_damage(ctx, e, 0.0, -1.0)
			if e.is_alive():
				var push_dir: Vector2 = (e.global_position - origin).normalized()
				if push_dir.length_squared() < 0.01:
					push_dir = Vector2.RIGHT
				e.apply_knockback(push_dir * MONK_KNOCKBACK_IMPULSE)
			hit_count += 1

	_player.heal(_player.max_hp * MONK_HEAL_RATIO)
	_player.add_temp_shield(MONK_SHIELD_AMOUNT, MONK_SHIELD_DURATION_SEC)

	var fallback_dir: Vector2 = _player.aim_direction if _player != null else Vector2.RIGHT
	var aim_angle: float = find_densest_180_direction(origin, ULT_RADIUS_PX, fallback_dir)
	VFXManager.spawn_ultimate_lotus_domain(origin, ULT_RADIUS_PX * 0.80, aim_angle, _player)
	VFXManager.spawn_comic_pop(origin + Vector2(0.0, -56.0), "🛡 临战铁壁 · 全屏清弹 +15%HP&护盾!", Color(0.56, 0.92, 1.0, 1.0), 36)
	VFXManager.add_camera_trauma(0.48)
	return hit_count

## 4. 橘福福：烈焰虎爪狂舞三段灼烧爆破 + 赋予目标 5s 易伤（橙金火焰特效）。
func _execute_jufufu_tiger_flurry(origin: Vector2, ult_dmg: float, ult_source_id: StringName) -> int:
	var hit_count: int = 0
	var per_hit_raw: float = ult_dmg * 0.36
	var boss_ratio_per_hit: float = BOSS_ULT_MAX_HP_RATIO / float(JUFUFU_FLURRY_HITS)
	if is_inside_tree():
		for e: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), origin, ULT_RADIUS_PX):
			if not e.is_alive() or origin.distance_to(e.global_position) > ULT_RADIUS_PX:
				continue
			e.apply_vulnerability(JUFUFU_VULN_MULT, JUFUFU_VULN_DURATION_SEC)
			hit_count += 1
			for _h: int in range(JUFUFU_FLURRY_HITS):
				if not is_instance_valid(e) or not e.is_alive():
					break
				var target_dmg: float = _cap_boss_ult_damage(e, per_hit_raw, boss_ratio_per_hit)
				var ctx: AttackContext = DamagePipeline.create_primary_context(
					ult_source_id,
					target_dmg,
					1.0,
					DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
					false
				)
				DamagePipeline.process_damage(ctx, e, 0.0, -1.0)

	var fallback_dir: Vector2 = _player.aim_direction if _player != null else Vector2.RIGHT
	var aim_angle: float = find_densest_180_direction(origin, ULT_RADIUS_PX, fallback_dir)
	VFXManager.spawn_ultimate_tiger_flurry(origin, ULT_RADIUS_PX * 0.78, aim_angle, _player)
	VFXManager.spawn_comic_pop(origin + Vector2(0.0, -56.0), "🔥 烈焰虎爪狂舞 · 三段灼烧+5s易伤!", Color(1.0, 0.68, 0.24, 1.0), 38)
	VFXManager.add_camera_trauma(0.55)
	return hit_count

func _cap_boss_ult_damage(e: EnemyBase, raw_dmg: float, max_ratio: float) -> float:
	if e != null and e.is_boss_enemy:
		var crit_m: float = maxf(DamagePipeline.DEFAULT_CRIT_MULTIPLIER, 1.0)
		var vuln_m: float = maxf(e.get_vulnerability_multiplier(), 1.0)
		if e.is_stagger_broken():
			vuln_m *= EnemyBase.BOSS_STAGGER_VULN_MULTIPLIER
		var pre_crit_cap: float = maxf((e.max_hp * max_ratio) / (crit_m * vuln_m), 1.0)
		return minf(raw_dmg, pre_crit_cap)
	return raw_dmg

func _release_cutin_state() -> void:
	_is_casting = false
	if _cutin_handle >= 0:
		TimeManager.release_request(_cutin_handle)
		_cutin_handle = -1
	if _player != null and is_instance_valid(_player):
		_player.set_ult_cutin_active(false)

func _on_enemy_killed(enemy: Node2D, ctx: AttackContext, _world_pos: Vector2) -> void:
	if _is_casting or _resolving_impact or _energy_lockout_remaining > 0.0 or _run_state == null:
		return
	if ctx != null and is_ultimate_source_id(ctx.source_id):
		return
	var is_elite: bool = (enemy is EnemyEliteKPI) or (enemy is EnemyElitePenguin)
	if not is_elite and enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		if eb.enemy_data != null and eb.enemy_data.is_elite:
			is_elite = true
	var normal_gain: float = KILL_ENERGY_NORMAL if RunConfig.is_10m_duration() else KILL_ENERGY_NORMAL_QUICK
	add_energy(KILL_ENERGY_ELITE if is_elite else normal_gain)

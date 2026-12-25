class_name SynergyManager
extends Node
## 4 大核心构筑羁绊流派管理器（基于 RunState.weapons 与 RunState.relics 的 tags 实时结算 2 件 / 4 件阈值与 2 阶质变机制）。
##
## - crit_blade（暴击剑圣流：martial / crit）：暴击率与伤害加成，2 阶暴击回奥义能量；
## - thunder_barrage（雷霆弹幕流：rapid / lightning）：全局冷却缩减与伤害加成，2 阶冲刺释放连锁雷电弧；
## - meme_sustain（整活续航流：summon / meme / sustain）：经验与生命/伤害加成，2 阶溢出治疗 50% 转为临时护盾；
## - control_slacker（控场摸鱼流：control / timestop / pull / taunt）：冷却与伤害加成，2 阶自动绝技冷却 -12% 且命中受控敌人附加真实追伤。

const SYNERGY_CRIT_BLADE: StringName = &"crit_blade"
const SYNERGY_THUNDER_BARRAGE: StringName = &"thunder_barrage"
const SYNERGY_MEME_SUSTAIN: StringName = &"meme_sustain"
const SYNERGY_CONTROL_SLACKER: StringName = &"control_slacker"

const TIER_1_THRESHOLD: int = 2
const TIER_2_THRESHOLD: int = 4
const CRIT_ULT_ICD_SEC: float = 0.25
const THUNDER_DASH_ICD_SEC: float = 0.35
const THUNDER_DASH_RADIUS_PX: float = 260.0
const THUNDER_DASH_MAX_TARGETS: int = 3
const THUNDER_DASH_BASE_DAMAGE: float = 24.0
const CONTROL_EXEC_ICD_SEC: float = 0.42
const CONTROL_BONUS_DMG_RATIO: float = 0.12
const MEME_OVERHEAL_SHIELD_RATIO: float = 0.50

signal synergies_changed(active_map: Dictionary)

## 质变机制遥测与自动化测试计数器。
var thunder_dash_procs_triggered: int = 0
var control_bonus_procs_triggered: int = 0

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _level_up_manager: LevelUpManager = null
var _run_state: RunState = null

var _applied_crit_bonus: float = 0.0
var _applied_dmg_bonus: float = 0.0
var _applied_xp_bonus: float = 0.0
var _applied_hp_bonus: float = 0.0
var _applied_cd_mult: float = 1.0
var _crit_ult_ready_clock: float = 0.0
var _thunder_dash_ready_clock: float = 0.0
var _control_bonus_ready_clock: float = 0.0
var _tag_counts: Dictionary = {}

func _ready() -> void:
	if not EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.connect(_on_crit_triggered)
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)

func _exit_tree() -> void:
	if EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.disconnect(_on_crit_triggered)
	if EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.disconnect(_on_enemy_hit)
	if _player != null and is_instance_valid(_player) and _player.dash_started.is_connected(_on_player_dash_started):
		_player.dash_started.disconnect(_on_player_dash_started)

func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_level_up_manager: LevelUpManager,
	p_run_state: RunState
) -> void:
	if _player != null and is_instance_valid(_player) and _player.dash_started.is_connected(_on_player_dash_started):
		_player.dash_started.disconnect(_on_player_dash_started)
	_player = p_player
	_weapon_controller = p_weapon_controller
	_level_up_manager = p_level_up_manager
	_run_state = p_run_state
	if _player != null and not _player.dash_started.is_connected(_on_player_dash_started):
		_player.dash_started.connect(_on_player_dash_started)
	if _level_up_manager != null and not _level_up_manager.build_changed.is_connected(recompute):
		_level_up_manager.build_changed.connect(recompute)
	if _weapon_controller != null and not _weapon_controller.weapon_level_changed.is_connected(_on_weapon_changed):
		_weapon_controller.weapon_level_changed.connect(_on_weapon_changed)
	recompute()

func reset() -> void:
	_clear_applied_deltas()
	if _player != null and is_instance_valid(_player):
		_player.overheal_to_shield_ratio = 0.0
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		_weapon_controller.get_auto_skill_director().auto_skill_cooldown_multiplier = 1.0
	_crit_ult_ready_clock = 0.0
	_thunder_dash_ready_clock = 0.0
	_control_bonus_ready_clock = 0.0
	thunder_dash_procs_triggered = 0
	control_bonus_procs_triggered = 0
	_tag_counts.clear()
	if _run_state != null:
		_run_state.active_synergies.clear()
	synergies_changed.emit({})

func get_synergy_tier(synergy_id: StringName) -> int:
	if _run_state == null:
		return 0
	return int(_run_state.active_synergies.get(synergy_id, 0))

func get_tag_count(synergy_id: StringName) -> int:
	return int(_tag_counts.get(synergy_id, 0))

func get_active_summary_text() -> String:
	var parts: Array[String] = []
	var t_crit: int = get_synergy_tier(SYNERGY_CRIT_BLADE)
	if t_crit > 0:
		parts.append("暴击剑圣·%d阶" % t_crit)
	var t_thunder: int = get_synergy_tier(SYNERGY_THUNDER_BARRAGE)
	if t_thunder > 0:
		parts.append("雷霆弹幕·%d阶" % t_thunder)
	var t_meme: int = get_synergy_tier(SYNERGY_MEME_SUSTAIN)
	if t_meme > 0:
		parts.append("整活续航·%d阶" % t_meme)
	var t_ctrl: int = get_synergy_tier(SYNERGY_CONTROL_SLACKER)
	if t_ctrl > 0:
		parts.append("控场摸鱼·%d阶" % t_ctrl)
	return " | ".join(parts) if not parts.is_empty() else "无"

## 依据 RunState.weapons 与 RunState.relics 重新统计 4 大羁绊阶数并按差量安全刷新属性修正与 2 阶质变开关。
func recompute() -> Dictionary:
	if _run_state == null:
		return {}
	var crit_count: int = 0
	var thunder_count: int = 0
	var meme_count: int = 0
	var control_count: int = 0

	for entry: Dictionary in _run_state.weapons:
		var w: WeaponData = entry.get("data", null) as WeaponData
		if w == null:
			continue
		if _has_any_tag(w.tags, [&"martial", &"crit"]):
			crit_count += 1
		if _has_any_tag(w.tags, [&"rapid", &"lightning"]):
			thunder_count += 1
		if _has_any_tag(w.tags, [&"summon", &"meme", &"sustain"]):
			meme_count += 1
		if _has_any_tag(w.tags, [&"control", &"timestop", &"pull", &"taunt"]):
			control_count += 1

	for entry: Dictionary in _run_state.relics:
		var r: RelicData = entry.get("data", null) as RelicData
		if r == null:
			continue
		var stacks: int = maxi(int(entry.get("stacks", 1)), 1)
		if _has_any_tag(r.tags, [&"martial", &"crit"]):
			crit_count += stacks
		if _has_any_tag(r.tags, [&"rapid", &"lightning"]):
			thunder_count += stacks
		if _has_any_tag(r.tags, [&"summon", &"meme", &"sustain"]):
			meme_count += stacks
		if _has_any_tag(r.tags, [&"control", &"timestop", &"pull", &"taunt"]):
			control_count += stacks

	_tag_counts = {
		SYNERGY_CRIT_BLADE: crit_count,
		SYNERGY_THUNDER_BARRAGE: thunder_count,
		SYNERGY_MEME_SUSTAIN: meme_count,
		SYNERGY_CONTROL_SLACKER: control_count,
	}

	var next_map: Dictionary = {
		SYNERGY_CRIT_BLADE: _tier_for_count(crit_count),
		SYNERGY_THUNDER_BARRAGE: _tier_for_count(thunder_count),
		SYNERGY_MEME_SUSTAIN: _tier_for_count(meme_count),
		SYNERGY_CONTROL_SLACKER: _tier_for_count(control_count),
	}
	_run_state.active_synergies = next_map.duplicate()
	_apply_synergy_deltas(next_map)
	synergies_changed.emit(_run_state.active_synergies.duplicate())
	return _run_state.active_synergies

func _apply_synergy_deltas(active_map: Dictionary) -> void:
	var t_crit: int = int(active_map.get(SYNERGY_CRIT_BLADE, 0))
	var t_thunder: int = int(active_map.get(SYNERGY_THUNDER_BARRAGE, 0))
	var t_meme: int = int(active_map.get(SYNERGY_MEME_SUSTAIN, 0))
	var t_ctrl: int = int(active_map.get(SYNERGY_CONTROL_SLACKER, 0))

	var target_crit: float = 0.12 if t_crit >= 2 else (0.06 if t_crit == 1 else 0.0)
	var target_dmg: float = (
		(0.16 if t_crit >= 2 else (0.08 if t_crit == 1 else 0.0))
		+ (0.10 if t_thunder >= 2 else 0.0)
		+ (0.14 if t_meme >= 2 else (0.07 if t_meme == 1 else 0.0))
		+ (0.12 if t_ctrl >= 2 else (0.06 if t_ctrl == 1 else 0.0))
	)
	var target_xp: float = 0.20 if t_meme >= 2 else (0.10 if t_meme == 1 else 0.0)
	var target_hp: float = 15.0 if t_meme >= 2 else 0.0
	var thunder_cd: float = 0.88 if t_thunder >= 2 else (0.94 if t_thunder == 1 else 1.0)
	var target_cd_mult: float = thunder_cd

	if _player != null:
		var d_crit: float = target_crit - _applied_crit_bonus
		if absf(d_crit) > 0.0001:
			_player.add_crit_chance_bonus(d_crit)
			_applied_crit_bonus = target_crit
		var d_hp: float = target_hp - _applied_hp_bonus
		if absf(d_hp) > 0.0001:
			_player.add_max_hp(d_hp, maxf(d_hp, 0.0))
			_applied_hp_bonus = target_hp
		# 整活续航 2 阶质变：溢出治疗 50% 转为临时护盾
		_player.overheal_to_shield_ratio = MEME_OVERHEAL_SHIELD_RATIO if t_meme >= 2 else 0.0

	if _weapon_controller != null:
		var d_dmg: float = target_dmg - _applied_dmg_bonus
		if absf(d_dmg) > 0.0001:
			_weapon_controller.add_damage_multiplier_bonus(d_dmg)
			_applied_dmg_bonus = target_dmg
		if absf(target_cd_mult - _applied_cd_mult) > 0.0001:
			_weapon_controller.bonus_cooldown_multiplier = maxf(_weapon_controller.bonus_cooldown_multiplier * (target_cd_mult / _applied_cd_mult), 0.10)
			_applied_cd_mult = target_cd_mult
		# 控场摸鱼 2 阶质变：全部自动绝技冷却额外缩减 12%
		_weapon_controller.get_auto_skill_director().auto_skill_cooldown_multiplier = 0.88 if t_ctrl >= 2 else 1.0

	if _level_up_manager != null:
		var d_xp: float = target_xp - _applied_xp_bonus
		if absf(d_xp) > 0.0001:
			_level_up_manager.xp_gain_multiplier = maxf(_level_up_manager.xp_gain_multiplier + d_xp, 0.25)
			_applied_xp_bonus = target_xp

func _clear_applied_deltas() -> void:
	_applied_crit_bonus = 0.0
	_applied_dmg_bonus = 0.0
	_applied_xp_bonus = 0.0
	_applied_hp_bonus = 0.0
	_applied_cd_mult = 1.0

func _on_weapon_changed(_weapon_id: StringName, _new_level: int) -> void:
	recompute()

func _on_crit_triggered(_target: Node2D, _ctx: AttackContext, _is_super_crit: bool) -> void:
	if _run_state == null or get_synergy_tier(SYNERGY_CRIT_BLADE) < 2:
		return
	var now: float = DamagePipeline.get_clock_sec()
	if now < _crit_ult_ready_clock:
		return
	_crit_ult_ready_clock = now + CRIT_ULT_ICD_SEC
	_run_state.ult_energy = minf(_run_state.ult_energy + 4.0, 100.0)

## 雷霆弹幕 2 阶质变：冲刺瞬间释放连锁青色电弧，轰击 260px 内最多 3 名敌人。
func _on_player_dash_started(_dash_dir: Vector2) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	if get_synergy_tier(SYNERGY_THUNDER_BARRAGE) < 2:
		return
	var now: float = DamagePipeline.get_clock_sec()
	if now < _thunder_dash_ready_clock:
		return
	var tree_ref: SceneTree = get_tree() if is_inside_tree() else (_player.get_tree() if _player.is_inside_tree() else null)
	if tree_ref == null:
		return
	var origin: Vector2 = _player.global_position
	var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(tree_ref, origin, THUNDER_DASH_RADIUS_PX)
	if nearby.is_empty():
		return
	nearby.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
	)
	_thunder_dash_ready_clock = now + THUNDER_DASH_ICD_SEC
	var dmg_scale: float = maxf(_weapon_controller.bonus_damage_multiplier, 0.1) if _weapon_controller != null else 1.0
	var dmg: float = THUNDER_DASH_BASE_DAMAGE * dmg_scale
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		&"synergy_thunder_dash",
		dmg,
		_player.get_base_crit_chance(),
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		false
	)
	var hit_n: int = 0
	for eb: EnemyBase in nearby:
		if hit_n >= THUNDER_DASH_MAX_TARGETS:
			break
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		if origin.distance_to(eb.global_position) > THUNDER_DASH_RADIUS_PX + eb.get_hit_radius_px():
			continue
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			hit_n += 1
			if eb.stagger_enabled:
				eb.add_stagger_damage(18.0)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(eb.global_position, Color(0.32, 2.05, 2.45, 1.0), 0.92)
	if hit_n > 0:
		thunder_dash_procs_triggered += 1
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(origin, 110.0, Color(0.36, 2.05, 2.45, 0.90), Color(1.95, 1.85, 0.42, 0.85), 0.28)
			AudioManager.play_sfx(&"sfx_hit_crit", 0.12, -3.5, 0.06)

## 控场摸鱼 2 阶质变：命中处于减速/易伤/破防状态的敌人时，附加 18% 真实追伤与失衡削减（走 DamagePipeline PROC 防递归）。
func _on_enemy_hit(enemy: Node2D, ctx: AttackContext, final_damage: float, _is_crit: bool) -> void:
	if get_synergy_tier(SYNERGY_CONTROL_SLACKER) < 2:
		return
	if ctx == null or ctx.source_id == &"synergy_control_proc" or final_damage <= 0.5:
		return
	if not (enemy is EnemyBase) or not is_instance_valid(enemy):
		return
	var eb: EnemyBase = enemy as EnemyBase
	if not eb.is_alive():
		return
	var is_cc: bool = eb.is_frost_slowed() or eb.get_vulnerability_multiplier() > 1.01 or eb.is_stagger_broken() or eb.external_speed_multiplier < 0.95
	if not is_cc:
		return
	var now: float = DamagePipeline.get_clock_sec()
	if now < _control_bonus_ready_clock:
		return
	var bonus_dmg: float = maxf(final_damage * CONTROL_BONUS_DMG_RATIO, 6.0)
	var derived: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		ctx,
		eb,
		&"synergy_control_proc",
		bonus_dmg,
		&"synergy_control_proc",
		-1,
		CONTROL_EXEC_ICD_SEC,
		0.0,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		false,
		1
	)
	if derived.allowed and derived.context != null:
		derived.context.is_true_damage = true
		_control_bonus_ready_clock = now + CONTROL_EXEC_ICD_SEC
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(derived.context, eb, 1.0, 1.0)
		if res.accepted:
			control_bonus_procs_triggered += 1
			if eb.stagger_enabled:
				eb.add_stagger_damage(10.0)

func _tier_for_count(cnt: int) -> int:
	if cnt >= TIER_2_THRESHOLD:
		return 2
	if cnt >= TIER_1_THRESHOLD:
		return 1
	return 0

func _has_any_tag(tags: Array[StringName], wanted: Array[StringName]) -> bool:
	for t: StringName in tags:
		if wanted.has(t):
			return true
	return false

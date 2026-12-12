class_name SynergyManager
extends Node
## 3 大核心构筑羁绊流派管理器（基于 RunState.weapons 与 RunState.relics 的 tags 实时结算 2 件 / 4 件阈值）。
##
## - crit_blade（暴击剑圣流：martial / crit）：暴击率与伤害加成，2 阶额外提供暴击回奥义能量；
## - thunder_barrage（雷霆弹幕流：rapid / lightning）：全局冷却缩减与伤害加成；
## - meme_sustain（整活续航流：summon / meme / sustain）：经验获取与伤害/生命加成。

const SYNERGY_CRIT_BLADE: StringName = &"crit_blade"
const SYNERGY_THUNDER_BARRAGE: StringName = &"thunder_barrage"
const SYNERGY_MEME_SUSTAIN: StringName = &"meme_sustain"

const TIER_1_THRESHOLD: int = 2
const TIER_2_THRESHOLD: int = 4
const CRIT_ULT_ICD_SEC: float = 0.25

signal synergies_changed(active_map: Dictionary)

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _level_up_manager: LevelUpManager = null
var _run_state: RunState = null

var _applied_crit_bonus: float = 0.0
var _applied_dmg_bonus: float = 0.0
var _applied_xp_bonus: float = 0.0
var _applied_hp_bonus: float = 0.0
var _applied_cd_tier: int = 0
var _crit_ult_ready_clock: float = 0.0
var _tag_counts: Dictionary = {}

func _ready() -> void:
	if not EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.connect(_on_crit_triggered)

func _exit_tree() -> void:
	if EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.disconnect(_on_crit_triggered)

func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_level_up_manager: LevelUpManager,
	p_run_state: RunState
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_level_up_manager = p_level_up_manager
	_run_state = p_run_state
	if _level_up_manager != null and not _level_up_manager.build_changed.is_connected(recompute):
		_level_up_manager.build_changed.connect(recompute)
	if _weapon_controller != null and not _weapon_controller.weapon_level_changed.is_connected(_on_weapon_changed):
		_weapon_controller.weapon_level_changed.connect(_on_weapon_changed)
	recompute()

func reset() -> void:
	_clear_applied_deltas()
	_crit_ult_ready_clock = 0.0
	_tag_counts.clear()
	if _run_state != null:
		_run_state.active_synergies.clear()
	synergies_changed.emit({})

func get_synergy_tier(synergy_id: StringName) -> int:
	if _run_state == null:
		return 0
	return int(_run_state.active_synergies.get(synergy_id, 0))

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
	return " | ".join(parts) if not parts.is_empty() else "无"

## 依据 RunState.weapons 与 RunState.relics 重新统计羁绊阶数并按差量安全刷新属性修正。
func recompute() -> Dictionary:
	if _run_state == null:
		return {}
	var crit_count: int = 0
	var thunder_count: int = 0
	var meme_count: int = 0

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

	_tag_counts = {
		SYNERGY_CRIT_BLADE: crit_count,
		SYNERGY_THUNDER_BARRAGE: thunder_count,
		SYNERGY_MEME_SUSTAIN: meme_count,
	}

	var next_map: Dictionary = {
		SYNERGY_CRIT_BLADE: _tier_for_count(crit_count),
		SYNERGY_THUNDER_BARRAGE: _tier_for_count(thunder_count),
		SYNERGY_MEME_SUSTAIN: _tier_for_count(meme_count),
	}
	_run_state.active_synergies = next_map.duplicate()
	_apply_synergy_deltas(next_map)
	synergies_changed.emit(_run_state.active_synergies.duplicate())
	return _run_state.active_synergies

func _apply_synergy_deltas(active_map: Dictionary) -> void:
	var t_crit: int = int(active_map.get(SYNERGY_CRIT_BLADE, 0))
	var t_thunder: int = int(active_map.get(SYNERGY_THUNDER_BARRAGE, 0))
	var t_meme: int = int(active_map.get(SYNERGY_MEME_SUSTAIN, 0))

	var target_crit: float = 0.20 if t_crit >= 2 else (0.10 if t_crit == 1 else 0.0)
	var target_dmg: float = (
		(0.30 if t_crit >= 2 else (0.15 if t_crit == 1 else 0.0))
		+ (0.18 if t_thunder >= 2 else 0.0)
		+ (0.25 if t_meme >= 2 else (0.12 if t_meme == 1 else 0.0))
	)
	var target_xp: float = 0.30 if t_meme >= 2 else (0.15 if t_meme == 1 else 0.0)
	var target_hp: float = 15.0 if t_meme >= 2 else 0.0

	if _player != null:
		var d_crit: float = target_crit - _applied_crit_bonus
		if absf(d_crit) > 0.0001:
			_player.add_crit_chance_bonus(d_crit)
			_applied_crit_bonus = target_crit
		var d_hp: float = target_hp - _applied_hp_bonus
		if absf(d_hp) > 0.0001:
			_player.add_max_hp(d_hp, maxf(d_hp, 0.0))
			_applied_hp_bonus = target_hp

	if _weapon_controller != null:
		var d_dmg: float = target_dmg - _applied_dmg_bonus
		if absf(d_dmg) > 0.0001:
			_weapon_controller.add_damage_multiplier_bonus(d_dmg)
			_applied_dmg_bonus = target_dmg
		if t_thunder != _applied_cd_tier:
			var old_mult: float = 0.80 if _applied_cd_tier >= 2 else (0.90 if _applied_cd_tier == 1 else 1.0)
			var new_mult: float = 0.80 if t_thunder >= 2 else (0.90 if t_thunder == 1 else 1.0)
			_weapon_controller.bonus_cooldown_multiplier = maxf(_weapon_controller.bonus_cooldown_multiplier * (new_mult / old_mult), 0.10)
			_applied_cd_tier = t_thunder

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
	_applied_cd_tier = 0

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

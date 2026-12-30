class_name WeaponController
extends Node
## 武器栏位自动循环、手动/自动瞄准衔接与主武器（W01/W01_EVO、W02/W02_EVO）释放调度器。
##
## - 主武器与超武：W01【折叠机械太刀】-> W01_EVO【终焉加班刃】、W02【弹幕键帽冲锋枪】-> W02_EVO【全键无冲·赛博青轴加特林】；
## - S04–S25（含原大运卡车 S24 与夺命连环钉 S25）与 R19 自动绝技调度已统一委托至子模块 AutoSkillDirector，对外保持完整兼容接口与信号。

## 最大同时装备武器栏位数。
const MAX_WEAPON_SLOTS: int = 4
## 武器 ID 常量。
const WEAPON_ID_KATANA: StringName = &"W01"
const WEAPON_ID_KEYCAP_SMG: StringName = &"W02"
const WEAPON_ID_KATANA_EVO: StringName = &"W01_EVO"
const WEAPON_ID_KEYCAP_SMG_EVO: StringName = &"W02_EVO"
## 全局大型自动绝技错峰释放间隔（秒）。
const AUTO_SKILL_STAGGER_SEC: float = 1.25
## 默认基础武器资源路径（仅保留核心主武器 W01 与 W02）。
const DEFAULT_WEAPON_PATHS: Array[String] = [
	"res://data/weapons/res_wpn_w01_katana.tres",
	"res://data/weapons/res_wpn_w02_keycap_smg.tres",
]

const _KATANA_HALF_ARC_RAD: float = 1.18
const _KATANA_POINT_BLANK_PX: float = 34.0
const _KATANA_KNOCKBACK: float = 230.0
const _KATANA_WAVE_SPEED: float = 840.0
const _KATANA_WAVE_RANGE: float = 420.0
const _KATANA_WAVE_RADIUS: float = 34.0
const _KATANA_WAVE_DAMAGE_RATIO: float = 0.75
const _KATANA_WAVE_KNOCKBACK: float = 175.0
const _SMG_BULLET_SPEED: float = 760.0
const _SMG_BULLET_RADIUS: float = 9.0
const _SMG_KNOCKBACK: float = 115.0
const _SMG_SPREAD_RAD: float = 0.035
const _GATLING_EVO_BULLET_SPEED: float = 960.0
const _GATLING_EVO_BULLET_RADIUS: float = 11.5
const _GATLING_EVO_KNOCKBACK: float = 135.0
const _GATLING_EVO_BASE_PIERCE: int = 3
const _GATLING_EVO_BASE_STREAMS: int = 3

const _KEYCAP_COLORS: Array[Color] = [
	Color(0.42, 2.08, 2.45, 1.0),
	Color(0.48, 2.12, 1.28, 1.0),
	Color(2.08, 1.64, 0.34, 1.0),
	Color(1.06, 0.78, 2.30, 1.0),
]
const _GATLING_EVO_COLORS: Array[Color] = [
	Color(0.16, 1.42, 1.72, 1.0),
	Color(1.52, 0.22, 1.62, 1.0),
	Color(0.22, 1.50, 1.28, 1.0),
]

const _LEVEL_DAMAGE_MULTIPLIERS: Array[float] = [1.0, 1.18, 1.38, 1.62, 1.90]
const _LEVEL_COOLDOWN_MULTIPLIERS: Array[float] = [1.0, 0.94, 0.88, 0.82, 0.76]

class _WeaponSlot extends RefCounted:
	var base_data: WeaponData = null
	var data: WeaponData = null
	var level: int = 1
	var evolved: bool = false
	var enabled: bool = true
	var cooldown_remaining: float = 0.0

signal crit_sword_wave_spawned(projectile: PlayerProjectile, parent_ctx: AttackContext)
signal truck_spawned(projectile: PlayerProjectile, ctx: AttackContext)
signal weapon_level_changed(weapon_id: StringName, new_level: int)
signal hupowang_thrown(projectile: MemeThrowProjectile)
signal super_pie_dropped(decoy: MemePieDecoy)
signal meeting_pull_cast(center: Vector2, pulled_count: int)
signal cyber_dragons_spawned(dragons: Array[SkillCyberDragonEntity])
signal come_here_spawned(entity: SkillComeHereEntity)
signal love_myself_spawned(entity: SkillLoveMyselfEntity)
signal time_stop_spawned(entity: SkillTimeStopEntity)
signal run_away_spawned(entity: SkillRunAwayBroEntity)
signal winter_domain_spawned(domain: SkillWinterDomainEntity)
signal daipai_spawned(entity: SkillDaipaiEntity)
signal no_such_person_spawned(entity: SkillNoSuchPersonEntity)
signal ding_chain_spawned(entity: WeaponDingChainEntity)
signal handcuff_link_spawned(entity: SkillHandcuffLinkEntity)
signal crazy_thursday_spawned(entity: SkillCrazyThursdayEntity)
signal gazi_spawned(entity: SkillGaziStealDogEntity)
signal flip_table_spawned(entity: SkillFlipTableEntity)
signal xiongda_spawned(entity: SkillXiongdaHoldEntity)
signal jiahao_spawned(entity: SkillJiahaoMaskEntity)
signal chinese_can_fly_spawned(entity: SkillChineseCanFlyEntity)
signal chuying_spawned(entity: SkillChuyingGoEntity)
signal mj_spider_spawned(entity: SkillMjSpiderDropEntity)
signal fat_courage_spawned(entity: SkillFatCourageEntity)
signal zhouxiaoqi_spawned(entity: SkillZhouxiaoqiLookbackEntity)
signal grin_cat_proc_spawned(vfx: RelicGrinCatVFX)

var bonus_damage_multiplier: float = 1.0
var bonus_cooldown_multiplier: float = 1.0
var skill_cooldown_multiplier: float = 1.0
var fever_cooldown_multiplier: float = 1.0
var bonus_projectile_count: int = 0
var bonus_projectile_size_multiplier: float = 1.0
var bonus_range_multiplier: float = 1.0

## 解耦后的自动绝技调度子模块（S04–S25 与 R19）。
var auto_skill_director: AutoSkillDirector = null

var _player: PlayerController = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null
var _slots: Array[_WeaponSlot] = []
var _katana_swing_sign: float = 1.0
var _katana_evo_swing_count: int = 0
var _smg_burst_count: int = 0
var _keycap_color_index: int = 0
var _temp_atk_speed_cd_mult: float = 1.0
var _temp_atk_speed_timer: float = 0.0
var _temp_damage_mult: float = 1.0
var _temp_damage_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	_ensure_auto_skill_director()

func _ready() -> void:
	_rng.randomize()
	_ensure_auto_skill_director()
	if auto_skill_director.get_parent() == null:
		add_child(auto_skill_director)
	_sync_auto_skill_context()
	ensure_projectile_pool()

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_entity_delta(_player, real_delta)
	if combat_delta <= 0.0:
		return
	step_weapons(combat_delta)

func _ensure_auto_skill_director() -> void:
	if auto_skill_director != null and is_instance_valid(auto_skill_director):
		return
	auto_skill_director = AutoSkillDirector.new()
	auto_skill_director.name = "AutoSkillDirector"
	auto_skill_director.hupowang_thrown.connect(func(p: MemeThrowProjectile) -> void: hupowang_thrown.emit(p))
	auto_skill_director.super_pie_dropped.connect(func(d: MemePieDecoy) -> void: super_pie_dropped.emit(d))
	auto_skill_director.meeting_pull_cast.connect(func(c: Vector2, n: int) -> void: meeting_pull_cast.emit(c, n))
	auto_skill_director.cyber_dragons_spawned.connect(func(ds: Array[SkillCyberDragonEntity]) -> void: cyber_dragons_spawned.emit(ds))
	auto_skill_director.come_here_spawned.connect(func(e: SkillComeHereEntity) -> void: come_here_spawned.emit(e))
	auto_skill_director.love_myself_spawned.connect(func(e: SkillLoveMyselfEntity) -> void: love_myself_spawned.emit(e))
	auto_skill_director.time_stop_spawned.connect(func(e: SkillTimeStopEntity) -> void: time_stop_spawned.emit(e))
	auto_skill_director.run_away_spawned.connect(func(e: SkillRunAwayBroEntity) -> void: run_away_spawned.emit(e))
	auto_skill_director.winter_domain_spawned.connect(func(d: SkillWinterDomainEntity) -> void: winter_domain_spawned.emit(d))
	auto_skill_director.daipai_spawned.connect(func(e: SkillDaipaiEntity) -> void: daipai_spawned.emit(e))
	auto_skill_director.no_such_person_spawned.connect(func(e: SkillNoSuchPersonEntity) -> void: no_such_person_spawned.emit(e))
	auto_skill_director.handcuff_link_spawned.connect(func(e: SkillHandcuffLinkEntity) -> void: handcuff_link_spawned.emit(e))
	auto_skill_director.crazy_thursday_spawned.connect(func(e: SkillCrazyThursdayEntity) -> void: crazy_thursday_spawned.emit(e))
	auto_skill_director.truck_spawned.connect(func(p: PlayerProjectile, c: AttackContext) -> void: truck_spawned.emit(p, c))
	auto_skill_director.ding_chain_spawned.connect(func(e: WeaponDingChainEntity) -> void: ding_chain_spawned.emit(e))
	auto_skill_director.gazi_spawned.connect(func(e: SkillGaziStealDogEntity) -> void: gazi_spawned.emit(e))
	auto_skill_director.flip_table_spawned.connect(func(e: SkillFlipTableEntity) -> void: flip_table_spawned.emit(e))
	auto_skill_director.xiongda_spawned.connect(func(e: SkillXiongdaHoldEntity) -> void: xiongda_spawned.emit(e))
	auto_skill_director.jiahao_spawned.connect(func(e: SkillJiahaoMaskEntity) -> void: jiahao_spawned.emit(e))
	auto_skill_director.chinese_can_fly_spawned.connect(func(e: SkillChineseCanFlyEntity) -> void: chinese_can_fly_spawned.emit(e))
	auto_skill_director.chuying_spawned.connect(func(e: SkillChuyingGoEntity) -> void: chuying_spawned.emit(e))
	auto_skill_director.mj_spider_spawned.connect(func(e: SkillMjSpiderDropEntity) -> void: mj_spider_spawned.emit(e))
	auto_skill_director.fat_courage_spawned.connect(func(e: SkillFatCourageEntity) -> void: fat_courage_spawned.emit(e))
	auto_skill_director.zhouxiaoqi_spawned.connect(func(e: SkillZhouxiaoqiLookbackEntity) -> void: zhouxiaoqi_spawned.emit(e))
	auto_skill_director.grin_cat_proc_spawned.connect(func(v: RelicGrinCatVFX) -> void: grin_cat_proc_spawned.emit(v))

func _sync_auto_skill_context() -> void:
	_ensure_auto_skill_director()
	auto_skill_director.bind_context(self, _player, _run_state, _level_up_manager)
	auto_skill_director.sync_modifiers(
		bonus_damage_multiplier,
		bonus_cooldown_multiplier,
		skill_cooldown_multiplier,
		fever_cooldown_multiplier,
		bonus_range_multiplier,
		bonus_projectile_count,
		bonus_projectile_size_multiplier,
		get_temp_damage_multiplier()
	)

## 返回解耦后的 AutoSkillDirector 子模块（供 HUD 冷却显示、羁绊与单元测试调用）。
func get_auto_skill_director() -> AutoSkillDirector:
	_ensure_auto_skill_director()
	return auto_skill_director

## 绑定所属主角控制器并确保玩家投射物对象池就绪。
func setup(p_player: PlayerController) -> void:
	_player = p_player
	if _player != null and _player.run_state != null and _run_state == null:
		_run_state = _player.run_state
	_sync_auto_skill_context()
	ensure_projectile_pool()
	_sync_run_state_weapons()

func bind_run_state(p_run_state: RunState) -> void:
	_run_state = p_run_state
	_sync_auto_skill_context()
	_sync_run_state_weapons()

func bind_level_up_manager(p_lum: LevelUpManager) -> void:
	_level_up_manager = p_lum
	_sync_auto_skill_context()

func ensure_projectile_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_PLAYER_PROJECTILE,
		func() -> Node: return PlayerProjectile.new(),
		PoolManager.DEFAULT_MAX_PLAYER_PROJECTILES,
		48,
		false
	)

func add_weapon(data: WeaponData, enabled: bool = true) -> bool:
	if data == null or data.id == &"" or _slots.size() >= MAX_WEAPON_SLOTS:
		return false
	if _find_slot(data.id) != null:
		return false
	var slot: _WeaponSlot = _WeaponSlot.new()
	slot.base_data = data
	slot.data = data
	slot.level = 1
	slot.evolved = false
	slot.enabled = enabled
	slot.cooldown_remaining = 0.0
	_slots.append(slot)
	_sync_run_state_weapons()
	SaveManager.record_discovered_weapon(data.id, true)
	if enabled and _player != null:
		_sync_player_held_sprite(data.id)
	return true

func clear_weapons() -> void:
	_slots.clear()
	_sync_run_state_weapons()

func upgrade_or_add_weapon(data: WeaponData) -> int:
	if data == null or data.id == &"":
		return 0
	var existing: _WeaponSlot = _find_slot(data.id)
	if existing != null:
		var cap_level: int = maxi(existing.data.max_level, 1)
		if existing.level < cap_level:
			existing.level += 1
		existing.enabled = true
		existing.cooldown_remaining = minf(existing.cooldown_remaining, get_effective_weapon_cooldown(data.id))
		_sync_run_state_weapons()
		weapon_level_changed.emit(data.id, existing.level)
		return existing.level
	if not add_weapon(data, true):
		return 0
	weapon_level_changed.emit(data.id, 1)
	return 1

func get_weapon_level(weapon_id: StringName) -> int:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot.level if slot != null else 0

func has_weapon(weapon_id: StringName) -> bool:
	return _find_slot(weapon_id) != null

func evolve_weapon(base_weapon_id: StringName, evolved_data: WeaponData) -> bool:
	if base_weapon_id == &"" or evolved_data == null or evolved_data.id == &"":
		return false
	var slot: _WeaponSlot = _find_slot(base_weapon_id)
	if slot == null or slot.evolved:
		return false
	slot.data = evolved_data
	slot.level = maxi(evolved_data.max_level, 5)
	slot.evolved = true
	slot.enabled = true
	slot.cooldown_remaining = 0.0
	_sync_run_state_weapons()
	SaveManager.record_discovered_weapon(evolved_data.id, true)
	EventBus.weapon_evolved.emit(base_weapon_id, evolved_data.id)
	weapon_level_changed.emit(evolved_data.id, slot.level)
	return true

func is_weapon_evolved(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot != null and slot.evolved

## 查询 W02 满级（或已超进化为 W02_EVO）+ R02 的「电弧超载」共鸣是否激活。
func is_w02_arc_overload_active() -> bool:
	var slot: _WeaponSlot = _find_slot(WEAPON_ID_KEYCAP_SMG)
	if slot == null or slot.data == null:
		return false
	return (slot.evolved or slot.level >= maxi(slot.data.max_level, 5)) and _has_relic_stack(&"R02")

## 查询 S24 大运卡车满级 + R04 来异世界入口的隐藏共鸣「双车联运」是否激活。
func is_dayun_dual_convoy_active() -> bool:
	_sync_auto_skill_context()
	return auto_skill_director.is_dayun_dual_convoy_active()

func get_weapon_count() -> int:
	return _slots.size()

static func get_weapon_damage_multiplier(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _LEVEL_DAMAGE_MULTIPLIERS.size() - 1)
	return _LEVEL_DAMAGE_MULTIPLIERS[idx]

static func get_weapon_cooldown_multiplier(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _LEVEL_COOLDOWN_MULTIPLIERS.size() - 1)
	return _LEVEL_COOLDOWN_MULTIPLIERS[idx]

func get_effective_weapon_damage(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	var raw_cd: float = _compute_raw_cooldown(slot)
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(1.0 / raw_cd)
	return slot.data.base_damage * get_weapon_damage_multiplier(slot.level) * maxf(bonus_damage_multiplier, 0.1) * aps_cap.overflow_damage_multiplier

func get_effective_weapon_cooldown(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	var raw_cd: float = _compute_raw_cooldown(slot)
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(1.0 / raw_cd)
	return 1.0 / maxf(aps_cap.effective_value, 0.01)

func add_damage_multiplier_bonus(delta_ratio: float) -> void:
	bonus_damage_multiplier = maxf(bonus_damage_multiplier + delta_ratio, 0.1)
	_sync_auto_skill_context()

func add_cooldown_reduction_ratio(ratio: float) -> void:
	var factor: float = clampf(1.0 - ratio, 0.1, 2.0)
	bonus_cooldown_multiplier = maxf(bonus_cooldown_multiplier * factor, 0.1)
	_sync_auto_skill_context()

## 设置狂热时间（Fever Time）冷却倍率并同步至 AutoSkillDirector。
func set_fever_cooldown_multiplier(mult: float) -> void:
	fever_cooldown_multiplier = clampf(mult, 0.25, 2.0)
	_sync_auto_skill_context()

func add_bonus_projectile_count(delta: int) -> void:
	bonus_projectile_count = clampi(bonus_projectile_count + delta, 0, 6)

func add_projectile_size_bonus(delta_ratio: float) -> void:
	bonus_projectile_size_multiplier = clampf(bonus_projectile_size_multiplier + delta_ratio, 0.5, 3.0)

func add_range_multiplier_bonus(delta_ratio: float) -> void:
	bonus_range_multiplier = clampf(bonus_range_multiplier + delta_ratio, 0.5, 3.0)
	_sync_auto_skill_context()

func get_effective_weapon_range(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	return slot.data.range_px * maxf(bonus_range_multiplier, 0.5)

static func get_truck_half_width(level: int) -> float:
	return AutoSkillDirector.get_truck_half_width(level)

static func get_truck_speed(level: int) -> float:
	return AutoSkillDirector.get_truck_speed(level)

static func get_ding_chain_bounce_count(level: int, is_evo: bool = false) -> int:
	return AutoSkillDirector.get_ding_chain_bounce_count(level, is_evo)

static func get_ding_chain_base_cooldown(level: int) -> float:
	return AutoSkillDirector.get_ding_chain_base_cooldown(level)

func apply_temp_attack_speed_boost(speed_bonus_ratio: float, duration_sec: float) -> void:
	if speed_bonus_ratio <= 0.0 or duration_sec <= 0.0:
		return
	var cd_mult: float = 1.0 / (1.0 + speed_bonus_ratio)
	_temp_atk_speed_cd_mult = minf(_temp_atk_speed_cd_mult, cd_mult)
	_temp_atk_speed_timer = maxf(_temp_atk_speed_timer, duration_sec)

func get_temp_attack_speed_cooldown_multiplier() -> float:
	return _temp_atk_speed_cd_mult if _temp_atk_speed_timer > 0.00001 else 1.0

## 施加限时全局武器伤害增幅（如新春地图《财神聚宝阁》祝福，到期自动归回 1.0）。
func apply_temp_damage_boost(damage_bonus_ratio: float, duration_sec: float) -> void:
	if damage_bonus_ratio <= 0.0 or duration_sec <= 0.0:
		return
	_temp_damage_mult = maxf(_temp_damage_mult, 1.0 + damage_bonus_ratio)
	_temp_damage_timer = maxf(_temp_damage_timer, duration_sec)

func get_temp_damage_multiplier() -> float:
	return _temp_damage_mult if _temp_damage_timer > 0.00001 else 1.0

func reset_progression() -> void:
	bonus_damage_multiplier = 1.0
	bonus_cooldown_multiplier = 1.0
	skill_cooldown_multiplier = 1.0
	fever_cooldown_multiplier = 1.0
	bonus_projectile_count = 0
	bonus_projectile_size_multiplier = 1.0
	bonus_range_multiplier = 1.0
	_katana_evo_swing_count = 0
	_smg_burst_count = 0
	_temp_atk_speed_cd_mult = 1.0
	_temp_atk_speed_timer = 0.0
	_temp_damage_mult = 1.0
	_temp_damage_timer = 0.0
	_ensure_auto_skill_director()
	auto_skill_director.reset_all()
	for slot: _WeaponSlot in _slots:
		if slot.base_data != null:
			slot.data = slot.base_data
		slot.level = 1
		slot.evolved = false
		slot.cooldown_remaining = 0.0
	_sync_run_state_weapons()

func set_weapon_enabled(weapon_id: StringName, enabled: bool) -> void:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null:
		return
	slot.enabled = enabled
	if enabled:
		slot.cooldown_remaining = minf(slot.cooldown_remaining, 0.05)
		_sync_player_held_sprite(weapon_id)
	else:
		var active_ids: Array[StringName] = get_enabled_weapon_ids()
		if not active_ids.is_empty():
			_sync_player_held_sprite(active_ids[0])

func toggle_weapon(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null:
		return false
	set_weapon_enabled(weapon_id, not slot.enabled)
	return slot.enabled

func is_weapon_enabled(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot != null and slot.enabled

func get_enabled_weapon_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot: _WeaponSlot in _slots:
		if slot.enabled and slot.data != null:
			ids.append(slot.data.id)
	return ids

func reset_cooldowns() -> void:
	for slot: _WeaponSlot in _slots:
		slot.cooldown_remaining = 0.0

## 查询已拥有自动绝技的实时冷却状态快照（供 CombatHUD 展示）。
func get_auto_skill_hud_snapshots() -> Array[Dictionary]:
	_sync_auto_skill_context()
	return auto_skill_director.get_hud_cooldown_snapshots()

# ------------------------------------------------------------------------------
# 自动绝技兼容委托区（全部实际实现由 AutoSkillDirector 承载）
# ------------------------------------------------------------------------------
func set_hupowang_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_hupowang_level(lv)
func get_hupowang_level() -> int:
	return auto_skill_director.get_hupowang_level()
func get_hupowang_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_hupowang_cooldown()
func get_hupowang_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_hupowang_damage()
func get_hupowang_radius() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_hupowang_radius()
func trigger_hupowang_throw(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemeThrowProjectile:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_hupowang_throw(target_override, candidate_enemies, use_override_enemies)

func set_super_pie_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_super_pie_level(lv)
func get_super_pie_level() -> int:
	return auto_skill_director.get_super_pie_level()
func get_super_pie_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_super_pie_cooldown()
func get_super_pie_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_super_pie_damage()
func trigger_super_pie_drop(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemePieDecoy:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_super_pie_drop(target_override, candidate_enemies, use_override_enemies)

func set_meeting_pull_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_meeting_pull_level(lv)
func get_meeting_pull_level() -> int:
	return auto_skill_director.get_meeting_pull_level()
func get_meeting_pull_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_meeting_pull_cooldown()
func get_meeting_pull_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_meeting_pull_damage()
func trigger_meeting_pull(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> int:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_meeting_pull(center_override, candidate_enemies, use_override_enemies)

func set_cyber_dragon_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_cyber_dragon_level(lv)
func get_cyber_dragon_level() -> int:
	return auto_skill_director.get_cyber_dragon_level()
func get_cyber_dragon_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_cyber_dragon_cooldown()
func get_cyber_dragon_bite_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_cyber_dragon_bite_damage()
func get_cyber_dragon_count() -> int:
	return auto_skill_director.get_cyber_dragon_count()
func trigger_cyber_dragon_cast(dir_override: Vector2 = Vector2.ZERO) -> Array[SkillCyberDragonEntity]:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_cyber_dragon_cast(dir_override)

func set_come_here_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_come_here_level(lv)
func get_come_here_level() -> int:
	return auto_skill_director.get_come_here_level()
func get_come_here_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_come_here_cooldown()
func get_come_here_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_come_here_damage()
func get_come_here_range() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_come_here_range()
func get_come_here_pull_speed() -> float:
	return auto_skill_director.get_come_here_pull_speed()
func get_come_here_blast_radius() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_come_here_blast_radius()
func trigger_come_here_cast(candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillComeHereEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_come_here_cast(candidate_enemies, use_override_enemies)

func set_love_myself_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_love_myself_level(lv)
func get_love_myself_level() -> int:
	return auto_skill_director.get_love_myself_level()
func get_love_myself_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_love_myself_cooldown()
func get_love_myself_heal_ratio() -> float:
	return auto_skill_director.get_love_myself_heal_ratio()
func get_love_myself_base_shield() -> float:
	return auto_skill_director.get_love_myself_base_shield()
func get_love_myself_heart_count() -> int:
	return auto_skill_director.get_love_myself_heart_count()
func get_love_myself_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_love_myself_damage()
func trigger_love_myself_cast() -> SkillLoveMyselfEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_love_myself_cast()

func set_time_stop_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_time_stop_level(lv)
func get_time_stop_level() -> int:
	return auto_skill_director.get_time_stop_level()
func get_time_stop_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_time_stop_cooldown()
func get_time_stop_duration() -> float:
	return auto_skill_director.get_time_stop_duration()
func get_time_stop_shatter_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_time_stop_shatter_damage()
func get_time_stop_shatter_radius() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_time_stop_shatter_radius()
func trigger_time_stop_cast() -> SkillTimeStopEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_time_stop_cast()

func set_run_away_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_run_away_level(lv)
func get_run_away_level() -> int:
	return auto_skill_director.get_run_away_level()
func get_run_away_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_run_away_cooldown()
func get_run_away_duration() -> float:
	return auto_skill_director.get_run_away_duration()
func get_run_away_escape_radius() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_run_away_escape_radius()
func get_run_away_escape_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_run_away_escape_damage()
func get_run_away_mine_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_run_away_mine_damage()
func get_run_away_mine_count() -> int:
	return auto_skill_director.get_run_away_mine_count()
func trigger_run_away_cast() -> SkillRunAwayBroEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_run_away_cast()

func set_winter_domain_level(lv: int) -> SkillWinterDomainEntity:
	_sync_auto_skill_context()
	return auto_skill_director.set_winter_domain_level(lv)
func get_winter_domain_level() -> int:
	return auto_skill_director.get_winter_domain_level()
func get_active_winter_domains() -> Array[SkillWinterDomainEntity]:
	return auto_skill_director.get_active_winter_domains()
func trigger_winter_domain_at(world_pos: Vector2) -> SkillWinterDomainEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_winter_domain_at(world_pos)

func set_daipai_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_daipai_level(lv)
func get_daipai_level() -> int:
	return auto_skill_director.get_daipai_level()
func get_daipai_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_daipai_cooldown()
func get_daipai_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_daipai_damage()
func get_daipai_radius() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_daipai_radius()
func trigger_daipai_cast(target_pos_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillDaipaiEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_daipai_cast(target_pos_override, candidate_enemies, use_override_enemies)

func set_no_such_person_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_no_such_person_level(lv)
func get_no_such_person_level() -> int:
	return auto_skill_director.get_no_such_person_level()
func get_no_such_person_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_no_such_person_cooldown()
func get_no_such_person_target_count() -> int:
	return auto_skill_director.get_no_such_person_target_count()
func get_no_such_person_execute_ratio() -> float:
	return auto_skill_director.get_no_such_person_execute_ratio()
func get_no_such_person_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_no_such_person_damage()
func get_no_such_person_vanish_duration() -> float:
	return auto_skill_director.get_no_such_person_vanish_duration()
func trigger_no_such_person_cast() -> SkillNoSuchPersonEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_no_such_person_cast()

func set_handcuff_link_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_handcuff_link_level(lv)
func get_handcuff_link_level() -> int:
	return auto_skill_director.get_handcuff_link_level()
func get_handcuff_link_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_handcuff_link_cooldown()
func get_handcuff_link_max_linked() -> int:
	return auto_skill_director.get_handcuff_link_max_linked()
func get_handcuff_link_duration() -> float:
	return auto_skill_director.get_handcuff_link_duration()
func get_handcuff_link_transfer_ratio() -> float:
	return auto_skill_director.get_handcuff_link_transfer_ratio()
func trigger_handcuff_link_cast() -> SkillHandcuffLinkEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_handcuff_link_cast()

func set_crazy_thursday_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_crazy_thursday_level(lv)
func get_crazy_thursday_level() -> int:
	return auto_skill_director.get_crazy_thursday_level()
func get_crazy_thursday_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_crazy_thursday_cooldown()
func get_crazy_thursday_meteor_count() -> int:
	return auto_skill_director.get_crazy_thursday_meteor_count()
func get_crazy_thursday_shield_amount() -> float:
	return auto_skill_director.get_crazy_thursday_shield_amount()
func get_active_crazy_thursday_crate() -> SkillCrazyThursdayEntity:
	return auto_skill_director.get_active_crazy_thursday_crate()
func trigger_crazy_thursday_airdrop(pos_override: Vector2 = Vector2.INF) -> SkillCrazyThursdayEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_crazy_thursday_airdrop(pos_override)

func set_dayun_truck_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_dayun_truck_level(lv)
func get_dayun_truck_level() -> int:
	return auto_skill_director.get_dayun_truck_level()
func get_dayun_truck_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_dayun_truck_cooldown()
func get_dayun_truck_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_dayun_truck_damage()
func trigger_dayun_truck_cast(forced_crit_roll: float = -1.0, forced_super_crit_roll: float = -1.0, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> bool:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_dayun_truck_cast(forced_crit_roll, forced_super_crit_roll, candidate_enemies, use_override_enemies)

func set_ding_chain_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_ding_chain_level(lv)
func get_ding_chain_level() -> int:
	return auto_skill_director.get_ding_chain_level()
func get_ding_chain_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_ding_chain_cooldown()
func get_ding_chain_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_ding_chain_damage()
func is_ding_chain_max_evo() -> bool:
	return auto_skill_director.is_ding_chain_max_evo()
func trigger_ding_chain_cast(forced_crit_roll: float = -1.0, forced_super_crit_roll: float = -1.0, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> bool:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_ding_chain_cast(forced_crit_roll, forced_super_crit_roll, candidate_enemies, use_override_enemies)

func set_gazi_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_gazi_level(lv)
func get_gazi_level() -> int:
	return auto_skill_director.get_gazi_level()
func get_gazi_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_gazi_cooldown()
func get_gazi_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_gazi_damage()
func trigger_gazi_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillGaziStealDogEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_gazi_cast(dir_override, candidate_enemies, use_override_enemies)

func set_flip_table_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_flip_table_level(lv)
func get_flip_table_level() -> int:
	return auto_skill_director.get_flip_table_level()
func get_flip_table_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_flip_table_cooldown()
func get_flip_table_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_flip_table_damage()
func trigger_flip_table_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillFlipTableEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_flip_table_cast(dir_override, candidate_enemies, use_override_enemies)

func set_xiongda_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_xiongda_level(lv)
func get_xiongda_level() -> int:
	return auto_skill_director.get_xiongda_level()
func get_xiongda_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_xiongda_cooldown()
func get_xiongda_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_xiongda_damage()
func trigger_xiongda_cast() -> SkillXiongdaHoldEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_xiongda_cast()

func set_jiahao_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_jiahao_level(lv)
func get_jiahao_level() -> int:
	return auto_skill_director.get_jiahao_level()
func get_jiahao_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_jiahao_cooldown()
func get_jiahao_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_jiahao_damage()
func trigger_jiahao_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillJiahaoMaskEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_jiahao_cast(center_override, candidate_enemies, use_override_enemies)

func set_chinese_can_fly_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_chinese_can_fly_level(lv)
func get_chinese_can_fly_level() -> int:
	return auto_skill_director.get_chinese_can_fly_level()
func get_chinese_can_fly_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_chinese_can_fly_cooldown()
func get_chinese_can_fly_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_chinese_can_fly_damage()
func trigger_chinese_can_fly_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillChineseCanFlyEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_chinese_can_fly_cast(dir_override, candidate_enemies, use_override_enemies)

func set_chuying_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_chuying_level(lv)
func get_chuying_level() -> int:
	return auto_skill_director.get_chuying_level()
func get_chuying_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_chuying_cooldown()
func get_chuying_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_chuying_damage()
func trigger_chuying_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillChuyingGoEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_chuying_cast(center_override, candidate_enemies, use_override_enemies)

func set_mj_spider_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_mj_spider_level(lv)
func get_mj_spider_level() -> int:
	return auto_skill_director.get_mj_spider_level()
func get_mj_spider_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_mj_spider_cooldown()
func get_mj_spider_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_mj_spider_damage()
func trigger_mj_spider_cast(drop_points_override: Array[Vector2] = [], candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillMjSpiderDropEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_mj_spider_cast(drop_points_override, candidate_enemies, use_override_enemies)

func set_fat_courage_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_fat_courage_level(lv)
func get_fat_courage_level() -> int:
	return auto_skill_director.get_fat_courage_level()
func get_fat_courage_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_fat_courage_cooldown()
func get_fat_courage_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_fat_courage_damage()
func trigger_fat_courage_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillFatCourageEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_fat_courage_cast(center_override, candidate_enemies, use_override_enemies)

func set_zhouxiaoqi_level(lv: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_zhouxiaoqi_level(lv)
func get_zhouxiaoqi_level() -> int:
	return auto_skill_director.get_zhouxiaoqi_level()
func get_zhouxiaoqi_cooldown() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_zhouxiaoqi_cooldown()
func get_zhouxiaoqi_damage() -> float:
	_sync_auto_skill_context()
	return auto_skill_director.get_zhouxiaoqi_damage()
func trigger_zhouxiaoqi_cast() -> SkillZhouxiaoqiLookbackEntity:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_zhouxiaoqi_cast()

func set_grin_cat_stacks(stacks: int) -> void:
	_sync_auto_skill_context()
	auto_skill_director.set_grin_cat_stacks(stacks)
func get_grin_cat_stacks() -> int:
	return auto_skill_director.get_grin_cat_stacks()
func trigger_grin_cat_vfx_at(world_pos: Vector2, is_super_crit: bool = false) -> RelicGrinCatVFX:
	_sync_auto_skill_context()
	return auto_skill_director.trigger_grin_cat_vfx_at(world_pos, is_super_crit)

# ------------------------------------------------------------------------------
# 主循环与 5 把主武器释放逻辑
# ------------------------------------------------------------------------------
func step_weapons(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return 0
	var dt: float = maxf(combat_delta, 0.0)
	if _temp_atk_speed_timer > 0.0:
		_temp_atk_speed_timer = maxf(_temp_atk_speed_timer - dt, 0.0)
		if _temp_atk_speed_timer <= 0.00001:
			_temp_atk_speed_timer = 0.0
			_temp_atk_speed_cd_mult = 1.0
	if _temp_damage_timer > 0.0:
		_temp_damage_timer = maxf(_temp_damage_timer - dt, 0.0)
		if _temp_damage_timer <= 0.00001:
			_temp_damage_timer = 0.0
			_temp_damage_mult = 1.0
	var fired_count: int = 0
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)

	for slot: _WeaponSlot in _slots:
		if not slot.enabled or slot.data == null:
			continue
		if slot.cooldown_remaining > 0.0:
			slot.cooldown_remaining = maxf(slot.cooldown_remaining - dt, 0.0)
		if slot.cooldown_remaining > 0.00001:
			continue
		var check_range: float = get_effective_weapon_range(slot.data.id) + 28.0
		if not _player.is_manual_aim_active and not _has_enemy_in_range(enemies, check_range):
			continue
		if _execute_slot(slot, enemies, -1.0, -1.0):
			fired_count += 1

	_sync_auto_skill_context()
	fired_count += auto_skill_director.step_auto_skills(dt, enemies)
	return fired_count

func fire_weapon_now(
	weapon_id: StringName,
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return false
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return false
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	return _execute_slot(slot, enemies, forced_crit_roll, forced_super_crit_roll)

func _execute_slot(
	slot: _WeaponSlot,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	ensure_projectile_pool()
	var data: WeaponData = slot.data
	var raw_cd: float = _compute_raw_cooldown(slot)
	var raw_aps: float = 1.0 / raw_cd
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(raw_aps)
	var effective_cooldown: float = 1.0 / maxf(aps_cap.effective_value, 0.01)
	var scaled_damage: float = data.base_damage * get_weapon_damage_multiplier(slot.level) * maxf(bonus_damage_multiplier, 0.1) * get_temp_damage_multiplier() * aps_cap.overflow_damage_multiplier
	slot.cooldown_remaining = effective_cooldown

	var focus_bonus: float = _player.graze_system.consume_focus_crit_bonus()
	var total_crit: float = _player.get_base_crit_chance() + focus_bonus
	var origin: Vector2 = _player.weapon_pivot.global_position
	var aim_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.0001 else Vector2.RIGHT

	_sync_player_held_sprite(data.id)
	if data.id == WEAPON_ID_KATANA_EVO:
		return _cast_katana_evo(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.id == WEAPON_ID_KEYCAP_SMG_EVO:
		return _cast_keycap_gatling_evo(slot, scaled_damage, total_crit, origin, aim_dir, forced_crit_roll, forced_super_crit_roll)
	if data.archetype == 0 or data.id == WEAPON_ID_KATANA:
		return _cast_katana(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	return _cast_keycap_smg(slot, scaled_damage, total_crit, origin, aim_dir, forced_crit_roll, forced_super_crit_roll)

func _has_relic_stack(relic_id: StringName) -> bool:
	return _level_up_manager != null and _level_up_manager.get_relic_stacks(relic_id) > 0

func _cast_katana(
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		data.id,
		damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var swing_sign: float = _katana_swing_sign
	_katana_swing_sign = -_katana_swing_sign
	var aim_angle: float = aim_dir.angle()

	if is_inside_tree():
		VFXManager.spawn_slash_arc(
			origin,
			aim_angle,
			data.range_px,
			swing_sign,
			0.19,
			_player,
			_player.weapon_pivot.position,
			ctx.attack_id
		)
		EventBus.weapon_cast.emit(data.id, origin, aim_dir)
	_player.apply_weapon_recoil(7.0, swing_sign * 1.18)

	var first_crit_target: Node2D = null
	var min_dot: float = cos(_KATANA_HALF_ARC_RAD)
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var enemy_radius: float = float(enemy.call(&"get_hit_radius_px")) if enemy.has_method(&"get_hit_radius_px") else 18.0
		var to_enemy: Vector2 = enemy.global_position - origin
		var dist: float = to_enemy.length()
		if dist > data.range_px + enemy_radius:
			continue
		if dist > _KATANA_POINT_BLANK_PX and aim_dir.dot(to_enemy / dist) < min_dot:
			continue

		var push_dir: Vector2 = (to_enemy / dist) if dist > 0.001 else aim_dir
		if enemy.has_method(&"apply_knockback"):
			enemy.call(&"apply_knockback", push_dir * _KATANA_KNOCKBACK)
		var dmg_res: DamagePipeline.DamageResult = DamagePipeline.process_damage(
			ctx,
			enemy,
			forced_crit_roll,
			forced_super_crit_roll
		)
		if dmg_res.is_crit and first_crit_target == null:
			first_crit_target = enemy

	if first_crit_target != null:
		_spawn_crit_sword_wave(ctx, first_crit_target, damage * _KATANA_WAVE_DAMAGE_RATIO, origin, aim_dir)
	return true

func _spawn_crit_sword_wave(
	parent_ctx: AttackContext,
	crit_target: Node2D,
	wave_damage: float,
	origin: Vector2,
	aim_dir: Vector2
) -> void:
	var dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		parent_ctx,
		crit_target,
		&"W01_sword_wave",
		wave_damage,
		&"w01_crit_wave",
		-1,
		0.0,
		0.0,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		false,
		1
	)
	if not dispatch.allowed or dispatch.context == null:
		return
	var wave_count: int = 1 + bonus_projectile_count
	var wave_radius: float = _KATANA_WAVE_RADIUS * bonus_projectile_size_multiplier
	for i: int in range(wave_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var angle_off: float = (float(i) - float(wave_count - 1) * 0.5) * 0.14
		var wave_dir: Vector2 = aim_dir.rotated(angle_off)
		var wave_ctx: AttackContext = dispatch.context if i == 0 else DamagePipeline.create_primary_context(
			&"W01_sword_wave",
			wave_damage,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false
		)
		var wave: PlayerProjectile = node as PlayerProjectile
		wave.launch(
			PlayerProjectile.Mode.SWORD_WAVE,
			origin + wave_dir * 26.0,
			wave_dir,
			_KATANA_WAVE_SPEED,
			_KATANA_WAVE_RANGE,
			wave_radius,
			999,
			_KATANA_WAVE_KNOCKBACK,
			Color(0.38, 2.15, 2.55, 1.0),
			wave_ctx
		)
		crit_sword_wave_spawned.emit(wave, parent_ctx)

func _cast_keycap_smg(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	_smg_burst_count += 1
	# R02 高压电弧线圈 + W02 Lv.5 隐藏武器共鸣「电弧超载」：每第 5 轮额外射出 1 发穿透高压电弧键帽
	var r02_overdrive: bool = slot.level >= maxi(data.max_level, 5) and _has_relic_stack(&"R02") and (_smg_burst_count % 5 == 0)
	var level_extra_shot: int = (2 if slot.level >= 4 else (1 if slot.level >= 2 else 0))
	var base_pierce: int = (2 if slot.level >= 4 else (1 if slot.level >= 2 else 0))
	var shot_count: int = 1 + bonus_projectile_count + level_extra_shot + (1 if r02_overdrive else 0)
	var spread: float = 0.0 if forced_crit_roll >= 0.0 else _rng.randf_range(-_SMG_SPREAD_RAD, _SMG_SPREAD_RAD)
	var base_dir: Vector2 = aim_dir.rotated(spread)
	var bullet_radius: float = _SMG_BULLET_RADIUS * bonus_projectile_size_multiplier * (1.28 if r02_overdrive else 1.0)
	var launched_any: bool = false
	for i: int in range(shot_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var fan_off: float = (float(i) - float(shot_count - 1) * 0.5) * 0.11
		var shot_dir: Vector2 = base_dir.rotated(fan_off)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			data.id,
			damage * (1.22 if r02_overdrive else 1.0),
			minf(crit_chance + (0.15 if r02_overdrive else 0.0), 1.0),
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var color: Color = Color(0.55, 2.25, 2.55, 1.0) if r02_overdrive else _KEYCAP_COLORS[_keycap_color_index % _KEYCAP_COLORS.size()]
		_keycap_color_index += 1
		var proj: PlayerProjectile = node as PlayerProjectile
		proj.launch(
			PlayerProjectile.Mode.KEYCAP,
			origin + shot_dir * 26.0,
			shot_dir,
			_SMG_BULLET_SPEED * (1.18 if r02_overdrive else 1.0),
			data.range_px * (1.15 if r02_overdrive else 1.0),
			bullet_radius,
			(base_pierce + 2) if r02_overdrive else base_pierce,
			_SMG_KNOCKBACK,
			color,
			ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		launched_any = true
	if not launched_any:
		return false
	_player.apply_weapon_recoil(-6.5, 0.0)
	if is_inside_tree():
		EventBus.weapon_cast.emit(data.id, origin, base_dir)
	return true

func _cast_keycap_gatling_evo(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	_smg_burst_count += 1
	var is_overdrive: bool = (_smg_burst_count % 4) == 0
	var stream_count: int = _GATLING_EVO_BASE_STREAMS + bonus_projectile_count + (2 if is_overdrive else 0)
	var spread: float = 0.0 if forced_crit_roll >= 0.0 else _rng.randf_range(-0.022, 0.022)
	var base_dir: Vector2 = aim_dir.rotated(spread)
	var perp: Vector2 = Vector2(-base_dir.y, base_dir.x)
	var bullet_radius: float = _GATLING_EVO_BULLET_RADIUS * bonus_projectile_size_multiplier * (1.16 if is_overdrive else 1.0)
	var pierce_cnt: int = _GATLING_EVO_BASE_PIERCE + (1 if is_overdrive else 0)
	var bullet_speed: float = _GATLING_EVO_BULLET_SPEED * (1.12 if is_overdrive else 1.0)
	var bullet_range: float = data.range_px * maxf(bonus_range_multiplier, 0.5) * (1.12 if is_overdrive else 1.0)
	var deal_dmg: float = damage * (1.18 if is_overdrive else 1.0)
	var eff_crit: float = minf(crit_chance + (0.15 if is_overdrive else 0.06), 1.5)
	var launched_any: bool = false

	for i: int in range(stream_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var center_offset: float = float(i) - float(stream_count - 1) * 0.5
		var fan_off: float = center_offset * 0.072
		var barrel_lat: float = center_offset * 11.0
		var shot_dir: Vector2 = base_dir.rotated(fan_off)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			WEAPON_ID_KEYCAP_SMG_EVO,
			deal_dmg,
			eff_crit,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var color: Color = Color(0.62, 1.55, 1.85, 1.0) if (is_overdrive and i == stream_count / 2) else _GATLING_EVO_COLORS[(_keycap_color_index + i) % _GATLING_EVO_COLORS.size()]
		var proj: PlayerProjectile = node as PlayerProjectile
		proj.launch(
			PlayerProjectile.Mode.KEYCAP_EVO,
			origin + shot_dir * 30.0 + perp * barrel_lat,
			shot_dir,
			bullet_speed,
			bullet_range,
			bullet_radius,
			pierce_cnt,
			_GATLING_EVO_KNOCKBACK,
			color,
			ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		launched_any = true
	_keycap_color_index += 1
	if not launched_any:
		return false
	_player.apply_weapon_recoil(-7.8 if is_overdrive else -5.2, 0.0)
	if is_inside_tree():
		if is_overdrive:
			VFXManager.spawn_hit_spark(origin + base_dir * 34.0, Color(0.32, 2.35, 2.65, 0.96), 0.85)
		EventBus.weapon_cast.emit(WEAPON_ID_KEYCAP_SMG_EVO, origin, base_dir)
	return true

func _cast_katana_evo(
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		data.id,
		damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var swing_sign: float = _katana_swing_sign
	_katana_swing_sign = -_katana_swing_sign
	_katana_evo_swing_count += 1
	var is_rift_burst: bool = (_katana_evo_swing_count % 3) == 0
	var slash_range: float = maxf(data.range_px, 195.0)
	var aim_angle: float = aim_dir.angle()

	if is_inside_tree():
		VFXManager.spawn_slash_arc(
			origin,
			aim_angle,
			slash_range,
			swing_sign,
			0.19,
			_player,
			_player.weapon_pivot.position,
			ctx.attack_id
		)
		EventBus.weapon_cast.emit(data.id, origin, aim_dir)
	_player.apply_weapon_recoil(9.5, swing_sign * 1.32)

	var min_dot: float = cos(1.44)
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var enemy_radius: float = float(enemy.call(&"get_hit_radius_px")) if enemy.has_method(&"get_hit_radius_px") else 18.0
		var to_enemy: Vector2 = enemy.global_position - origin
		var dist: float = to_enemy.length()
		if dist > slash_range + enemy_radius:
			continue
		if dist > _KATANA_POINT_BLANK_PX and aim_dir.dot(to_enemy / dist) < min_dot:
			continue
		var push_dir: Vector2 = (to_enemy / dist) if dist > 0.001 else aim_dir
		if enemy.has_method(&"apply_knockback"):
			enemy.call(&"apply_knockback", push_dir * (_KATANA_KNOCKBACK * 1.25))
		DamagePipeline.process_damage(ctx, enemy, forced_crit_roll, forced_super_crit_roll)
		if is_rift_burst and enemy.has_method(&"is_alive") and bool(enemy.call(&"is_alive")):
			var derived: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx,
				enemy,
				&"W01_EVO_rift_burst",
				damage * 0.48,
				&"w01_evo_rift_burst",
				-1,
				0.05,
				0.0,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				false,
				1
			)
			if derived.allowed and derived.context != null:
				DamagePipeline.process_damage(derived.context, enemy, forced_crit_roll, forced_super_crit_roll)
				if is_inside_tree():
					VFXManager.spawn_hit_spark(enemy.global_position, Color(2.10, 0.85, 0.25, 1.0), 0.9)

	var evo_wave_count: int = 2 + bonus_projectile_count
	var evo_wave_radius: float = _KATANA_WAVE_RADIUS * 1.20 * bonus_projectile_size_multiplier
	for i: int in range(evo_wave_count):
		var angle_offset: float = (float(i) - float(evo_wave_count - 1) * 0.5) * 0.28 if evo_wave_count == 2 else (float(i) - float(evo_wave_count - 1) * 0.5) * 0.16
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var wave_dir: Vector2 = aim_dir.rotated(angle_offset)
		var wave_ctx: AttackContext = DamagePipeline.create_primary_context(
			&"W01_EVO_wave",
			damage * 0.56,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false
		)
		var wave: PlayerProjectile = node as PlayerProjectile
		wave.launch(
			PlayerProjectile.Mode.SWORD_WAVE,
			origin + wave_dir * 28.0,
			wave_dir,
			_KATANA_WAVE_SPEED * 1.18,
			_KATANA_WAVE_RANGE * 1.25,
			evo_wave_radius,
			999,
			_KATANA_WAVE_KNOCKBACK * 1.2,
			Color(1.95, 0.92, 0.30, 1.0) if is_rift_burst else Color(0.32, 2.15, 2.55, 1.0),
			wave_ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		crit_sword_wave_spawned.emit(wave, ctx)
	return true

func _gather_enemies(candidate_enemies: Array[Node2D], use_override_enemies: bool) -> Array[Node2D]:
	if use_override_enemies:
		return candidate_enemies
	var list: Array[Node2D] = []
	if is_inside_tree():
		for eb: EnemyBase in EnemyBase.get_all_alive_enemies(get_tree()):
			list.append(eb)
	return list

func _has_enemy_in_range(enemies: Array[Node2D], max_range: float) -> bool:
	var origin: Vector2 = _player.weapon_pivot.global_position
	var limit_sq: float = max_range * max_range
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) <= limit_sq:
			return true
	return false

func _find_slot(weapon_id: StringName) -> _WeaponSlot:
	for slot: _WeaponSlot in _slots:
		if slot.data != null and slot.data.id == weapon_id:
			return slot
		if slot.base_data != null and slot.base_data.id == weapon_id:
			return slot
	return null

func _compute_raw_cooldown(slot: _WeaponSlot) -> float:
	var temp_cd: float = get_temp_attack_speed_cooldown_multiplier()
	var global_mult: float = maxf(bonus_cooldown_multiplier, 0.1) * maxf(skill_cooldown_multiplier, 0.1) * maxf(fever_cooldown_multiplier, 0.1) * temp_cd
	var cd_mult: float = get_weapon_cooldown_multiplier(slot.level) * global_mult
	return maxf(slot.data.base_cooldown * cd_mult, 0.01)

func _sync_run_state_weapons() -> void:
	if _run_state == null:
		return
	var synced: Array[Dictionary] = []
	for slot: _WeaponSlot in _slots:
		if slot.data == null:
			continue
		synced.append({
			"data": slot.data,
			"level": slot.level,
			"evolved": slot.evolved,
		})
	_run_state.weapons = synced

func _sync_player_held_sprite(weapon_id: StringName) -> void:
	if _player == null:
		return
	var drop_in: String = "res://assets/art/tex_wpn_%s.png" % String(weapon_id).to_lower()
	var tex: Texture2D = PlaceholderArt.load_slot_or_fallback(
		null,
		drop_in,
		PlaceholderArt.get_weapon_texture(weapon_id)
	)
	_player.set_weapon_visual(tex)

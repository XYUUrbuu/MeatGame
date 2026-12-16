class_name WeaponController
extends Node
## 武器栏位自动循环、手动/自动瞄准衔接与 W01–W04 及超进化形态释放调度器（对齐 GDD v2.1 附录 A.1）。
##
## - W01【折叠机械太刀】/ W01_EVO【终焉加班刃 · 次元一闪】；
## - W02【弹幕键帽冲锋枪】/ W02_EVO【机械青轴 · 雷神加特林】；
## - W03【物理超度木鱼】；
## - W04【次元裂隙大运卡车】/ W04_EVO【黄金新干线 · 全次元特快】；
## - 所有伤害均通过 DamagePipeline 结算，自动吃满 GrazeSystem 提供的 +40% 暴击专注 Buff。

## 最大同时装备武器栏位数。
const MAX_WEAPON_SLOTS: int = 4
## 武器 ID 常量。
const WEAPON_ID_KATANA: StringName = &"W01"
const WEAPON_ID_KEYCAP_SMG: StringName = &"W02"
const WEAPON_ID_MUYU: StringName = &"W03"
const WEAPON_ID_TRUCK: StringName = &"W04"
const WEAPON_ID_KATANA_EVO: StringName = &"W01_EVO"
const WEAPON_ID_KEYCAP_SMG_EVO: StringName = &"W02_EVO"
const WEAPON_ID_TRUCK_EVO: StringName = &"W04_EVO"
## Demo 首批 4 把默认基础武器资源路径。
const DEFAULT_WEAPON_PATHS: Array[String] = [
	"res://data/weapons/res_wpn_w01_katana.tres",
	"res://data/weapons/res_wpn_w02_keycap_smg.tres",
	"res://data/weapons/res_wpn_w03_muyu.tres",
	"res://data/weapons/res_wpn_w04_truck.tres",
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
const _MUYU_KNOCKBACK: float = 145.0
const _MUYU_RANGE_GROWTH_PER_LV: float = 0.12
const _TRUCK_BASE_HALF_WIDTH: float = 45.0
const _TRUCK_WIDTH_GROWTH_PER_LV: float = 0.12
const _TRUCK_BASE_SPEED: float = 740.0
const _TRUCK_SPEED_BONUS_PER_LV: float = 75.0
const _TRUCK_SPAWN_BACK_OFFSET: float = 460.0
const _TRUCK_TRAVEL_RANGE: float = 1180.0
const _TRUCK_CLUSTER_RADIUS_PX: float = 170.0
const _TRUCK_KNOCKBACK: float = 440.0
const _TRUCK_TRAUMA: float = 0.24

## W02 键帽 HDR 霓虹配色轮播（避开敌方独占纯红/品红）。
const _KEYCAP_COLORS: Array[Color] = [
	Color(0.42, 2.08, 2.45, 1.0),
	Color(0.48, 2.12, 1.28, 1.0),
	Color(2.08, 1.64, 0.34, 1.0),
	Color(1.06, 0.78, 2.30, 1.0),
]

## 武器 Lv.1–Lv.5 伤害倍率表（Lv.1 保持 1.00 以兼容既有基线）。
const _LEVEL_DAMAGE_MULTIPLIERS: Array[float] = [1.0, 1.25, 1.55, 1.90, 2.35]
## 武器 Lv.1–Lv.5 冷却倍率表（Lv.1 保持 1.00 以兼容既有基线）。
const _LEVEL_COOLDOWN_MULTIPLIERS: Array[float] = [1.0, 0.92, 0.84, 0.76, 0.68]
## 《一切献给虎破王》Lv.1–Lv.5 抛投冷却（秒）、基础范围伤害与爆炸半径（px）。
const _HUPOWANG_COOLDOWNS: Array[float] = [3.60, 3.20, 2.85, 2.50, 2.15]
const _HUPOWANG_DAMAGES: Array[float] = [40.0, 56.0, 74.0, 96.0, 120.0]
const _HUPOWANG_RADII: Array[float] = [130.0, 144.0, 158.0, 172.0, 186.0]
## 《画个超级大饼》（S05）Lv.1–Lv.5 冷却与爆破伤害表。
const _SUPER_PIE_COOLDOWNS: Array[float] = [8.5, 7.6, 6.8, 6.0, 5.2]
const _SUPER_PIE_DAMAGES: Array[float] = [65.0, 90.0, 118.0, 146.0, 175.0]
## 《拉群开会 · 全员对齐》（S06）Lv.1–Lv.5 冷却与对齐伤害表。
const _MEETING_PULL_COOLDOWNS: Array[float] = [9.5, 8.5, 7.5, 6.5, 5.5]
const _MEETING_PULL_DAMAGES: Array[float] = [36.0, 50.0, 66.0, 84.0, 105.0]
const _MEETING_PULL_RADIUS_PX: float = 240.0
## 《死循环 · 赛博黑洞表格》（S07）Lv.1–Lv.5 冷却、撕裂伤害与坍缩爆发伤害表。
const _BLACK_HOLE_COOLDOWNS: Array[float] = [8.2, 7.4, 6.6, 5.8, 5.0]
const _BLACK_HOLE_TICK_DAMAGES: Array[float] = [18.0, 25.0, 33.0, 42.0, 52.0]
const _BLACK_HOLE_COLLAPSE_DAMAGES: Array[float] = [72.0, 98.0, 126.0, 156.0, 188.0]
## 《天基卫星炮 · 需求核爆》（S08）Lv.1–Lv.5 冷却、单段离子伤害与齐射光柱数量表。
const _ORBITAL_BEAM_COOLDOWNS: Array[float] = [7.5, 6.7, 6.0, 5.2, 4.5]
const _ORBITAL_BEAM_TICK_DAMAGES: Array[float] = [36.0, 48.0, 62.0, 78.0, 96.0]
const _ORBITAL_BEAM_COUNTS: Array[int] = [1, 1, 2, 2, 3]
## 《满格 5G · 激光棱镜阵》（S09）Lv.1–Lv.5 冷却、高频切割伤害与部署棱镜数表。
const _TESLA_PRISM_COOLDOWNS: Array[float] = [9.0, 8.1, 7.2, 6.4, 5.6]
const _TESLA_PRISM_TICK_DAMAGES: Array[float] = [20.0, 28.0, 38.0, 48.0, 60.0]
const _TESLA_PRISM_TOWER_COUNTS: Array[int] = [2, 2, 3, 3, 3]
## 《赛博锦鲤龙魂 · 游龙斩》（S10）Lv.1–Lv.5 冷却、游龙撕咬伤害与龙魂数量表。
const _CYBER_DRAGON_COOLDOWNS: Array[float] = [8.0, 7.2, 6.4, 5.6, 4.8]
const _CYBER_DRAGON_BITE_DAMAGES: Array[float] = [38.0, 52.0, 68.0, 86.0, 108.0]
const _CYBER_DRAGON_COUNTS: Array[int] = [1, 1, 1, 2, 2]
## 《你过来啊！》（S11）Lv.1–Lv.5 冷却、收割震爆伤害、远距锁定范围、拖拽速度与震爆半径表。
const _COME_HERE_COOLDOWNS: Array[float] = [8.2, 7.2, 6.2, 5.2, 4.3]
const _COME_HERE_DAMAGES: Array[float] = [52.0, 74.0, 102.0, 136.0, 178.0]
const _COME_HERE_RANGES: Array[float] = [920.0, 1000.0, 1080.0, 1160.0, 1240.0]
const _COME_HERE_PULL_SPEEDS: Array[float] = [780.0, 865.0, 950.0, 1035.0, 1120.0]
const _COME_HERE_BLAST_RADII: Array[float] = [235.0, 255.0, 275.0, 295.0, 315.0]
## 《爱你老己》（S12）Lv.1–Lv.5 冷却、自愈比例、基础粉金护盾、追踪爱心数量与单发伤害表。
const _LOVE_MYSELF_COOLDOWNS: Array[float] = [9.2, 8.1, 7.1, 6.1, 5.2]
const _LOVE_MYSELF_HEAL_RATIOS: Array[float] = [0.12, 0.15, 0.18, 0.21, 0.24]
const _LOVE_MYSELF_BASE_SHIELDS: Array[float] = [10.0, 14.0, 18.0, 22.0, 28.0]
const _LOVE_MYSELF_HEART_COUNTS: Array[int] = [4, 5, 6, 7, 8]
const _LOVE_MYSELF_DAMAGES: Array[float] = [30.0, 42.0, 55.0, 69.0, 84.0]
## 《时间差不多咯》（S13）Lv.1–Lv.5 触发冷却、敌方时停时长、时崩爆发伤害与时崩半径表。
const _TIME_STOP_COOLDOWNS: Array[float] = [13.5, 11.8, 10.2, 8.8, 7.5]
const _TIME_STOP_DURATIONS: Array[float] = [2.2, 2.6, 3.0, 3.5, 4.0]
const _TIME_STOP_SHATTER_DAMAGES: Array[float] = [68.0, 96.0, 130.0, 168.0, 210.0]
const _TIME_STOP_SHATTER_RADII: Array[float] = [580.0, 640.0, 700.0, 760.0, 820.0]

class _MeetingPullVFX extends Node2D:
	var focal_pos: Vector2 = Vector2.ZERO
	var start_points: Array[Vector2] = []
	var radius: float = 240.0
	var _timer: float = 0.44
	const _DURATION: float = 0.44

	func _ready() -> void:
		z_index = 62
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
		var u: float = clampf(_timer / _DURATION, 0.0, 1.0)
		var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
		var local_center: Vector2 = focal_pos - global_position
		draw_arc(local_center, radius * (0.28 + 0.72 * u), 0.0, TAU, 48, Color(1.0, 0.24, 0.48, 0.78 * u * alpha_scale), 3.0, true)
		draw_circle(local_center, 18.0 * u, Color(1.0, 0.86, 0.28, 0.55 * u * alpha_scale))
		for pt: Vector2 in start_points:
			var lp: Vector2 = pt - global_position
			draw_line(lp, local_center, Color(1.0, 0.28, 0.52, 0.88 * u * alpha_scale), 2.8, true)
			draw_circle(lp.lerp(local_center, 1.0 - u), 5.0 * u, Color(0.32, 0.96, 1.0, 0.92 * u * alpha_scale))

class _WeaponSlot extends RefCounted:
	var base_data: WeaponData = null
	var data: WeaponData = null
	var level: int = 1
	var evolved: bool = false
	var enabled: bool = true
	var cooldown_remaining: float = 0.0

## W01 暴击派生出穿透剑气时发出的本地信号（便于特效扩展与测试断言）。
signal crit_sword_wave_spawned(projectile: PlayerProjectile, parent_ctx: AttackContext)
## W04 召唤次元裂隙大运卡车时发出的本地信号（便于测试断言与扩展）。
signal truck_spawned(projectile: PlayerProjectile, ctx: AttackContext)
## W03 敲响物理超度木鱼脉冲时发出的本地信号。
signal muyu_pulsed(origin: Vector2, radius_px: float, hit_count: int)
## 武器新增或升阶时发出的本地信号。
signal weapon_level_changed(weapon_id: StringName, new_level: int)
## 《一切献给虎破王》抛投出抠图人物投射物时发出的信号。
signal hupowang_thrown(projectile: MemeThrowProjectile)
## 《画个超级大饼》投放嘲讽诱饵时发出的信号。
signal super_pie_dropped(decoy: MemePieDecoy)
## 《拉群开会 · 全员对齐》触发聚怪易伤时发出的信号。
signal meeting_pull_cast(center: Vector2, pulled_count: int)
## 《死循环 · 赛博黑洞表格》（S07）开启重力奇点时发出的信号。
signal black_hole_spawned(entity: SkillBlackHoleEntity)
## 《天基卫星炮 · 需求核爆》（S08）锁定时发出的信号。
signal orbital_beams_spawned(beams: Array[SkillOrbitalBeamEntity])
## 《满格 5G · 激光棱镜阵》（S09）部署棱镜激光阵时发出的信号。
signal tesla_prism_spawned(array_entity: SkillTeslaPrismArray)
## 《赛博锦鲤龙魂 · 游龙斩》（S10）召唤游龙时发出的信号。
signal cyber_dragons_spawned(dragons: Array[SkillCyberDragonEntity])
## 《你过来啊！》（S11）发动远距嘲讽极速拽怪时发出的信号。
signal come_here_spawned(entity: SkillComeHereEntity)
## 《爱你老己》（S12）发动续命奶茶护盾与追踪爱心轰炸时发出的信号。
signal love_myself_spawned(entity: SkillLoveMyselfEntity)
## 《时间差不多咯》（S13）展开全场敌方时停领域时发出的信号。
signal time_stop_spawned(entity: SkillTimeStopEntity)

## 遗物/强化提供的全局武器伤害倍率修正。
var bonus_damage_multiplier: float = 1.0
## 遗物/强化提供的全局武器冷却倍率修正（攻速仍受 DamagePipeline 12/s 上限保护）。
var bonus_cooldown_multiplier: float = 1.0
## 主动战术技能（如 S01 紧急加班咖啡）提供的临时冷却倍率修正（结束精准归回 1.0）。
var skill_cooldown_multiplier: float = 1.0
## 狂热时间（Fever Time）提供的临时冷却倍率（常规 1.0，Fever 期间 0.75）。
var fever_cooldown_multiplier: float = 1.0
## 遗物提供的额外并行投射物数量加成（如 R21 影分身连射每层 +1）。
var bonus_projectile_count: int = 0
## 遗物提供的投射物体积与判定半径倍率（如 R22 哆啦放大灯每层 +35%）。
var bonus_projectile_size_multiplier: float = 1.0
## 角色被动/遗物提供的全局攻击范围倍率（作用于 W03 木鱼光环与索敌范围）。
var bonus_range_multiplier: float = 1.0

var _player: PlayerController = null
var _run_state: RunState = null
var _slots: Array[_WeaponSlot] = []
var _katana_swing_sign: float = 1.0
var _katana_evo_swing_count: int = 0
var _keycap_color_index: int = 0
var _hupowang_level: int = 0
var _hupowang_cooldown: float = 0.0
var _super_pie_level: int = 0
var _super_pie_cooldown: float = 0.0
var _meeting_pull_level: int = 0
var _meeting_pull_cooldown: float = 0.0
var _black_hole_level: int = 0
var _black_hole_cooldown: float = 0.0
var _orbital_beam_level: int = 0
var _orbital_beam_cooldown: float = 0.0
var _tesla_prism_level: int = 0
var _tesla_prism_cooldown: float = 0.0
var _cyber_dragon_level: int = 0
var _cyber_dragon_cooldown: float = 0.0
var _come_here_level: int = 0
var _come_here_cooldown: float = 0.0
var _love_myself_level: int = 0
var _love_myself_cooldown: float = 0.0
var _time_stop_level: int = 0
var _time_stop_cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	ensure_projectile_pool()
	if not EventBus.graze_success.is_connected(_on_graze_shorten_time_stop):
		EventBus.graze_success.connect(_on_graze_shorten_time_stop)
	if not EventBus.crit_triggered.is_connected(_on_crit_shorten_time_stop):
		EventBus.crit_triggered.connect(_on_crit_shorten_time_stop)

func _exit_tree() -> void:
	if EventBus.graze_success.is_connected(_on_graze_shorten_time_stop):
		EventBus.graze_success.disconnect(_on_graze_shorten_time_stop)
	if EventBus.crit_triggered.is_connected(_on_crit_shorten_time_stop):
		EventBus.crit_triggered.disconnect(_on_crit_shorten_time_stop)

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_entity_delta(_player, real_delta)
	if combat_delta <= 0.0:
		return
	step_weapons(combat_delta)

## 绑定所属主角控制器并确保玩家投射物对象池就绪。
func setup(p_player: PlayerController) -> void:
	_player = p_player
	if _player != null and _player.run_state != null and _run_state == null:
		_run_state = _player.run_state
	ensure_projectile_pool()
	_sync_run_state_weapons()

## 显式绑定 RunState 并将当前已装配武器栏位同步至 RunState.weapons。
func bind_run_state(p_run_state: RunState) -> void:
	_run_state = p_run_state
	_sync_run_state_weapons()

## 确保 PoolManager 中已注册玩家投射物对象池（上限 250，对齐 SSOT）。
func ensure_projectile_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_PLAYER_PROJECTILE,
		func() -> Node: return PlayerProjectile.new(),
		PoolManager.DEFAULT_MAX_PLAYER_PROJECTILES,
		48,
		false
	)

## 向武器栏位添加一把武器配置；超出 4 槽或重复 ID 时返回 false。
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

## 清空全部武器槽位（用于多角色开局或重开时按角色配置重新装配初始武器）。
func clear_weapons() -> void:
	_slots.clear()
	_sync_run_state_weapons()

## 新增武器或将已装备武器升阶 1 级（上限 data.max_level），并同步写入 RunState.weapons。
## 返回变更后的武器等级；若参数无效或栏位已满且未持有则返回 0。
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

## 返回指定武器当前等级（未持有时返回 0）。
func get_weapon_level(weapon_id: StringName) -> int:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot.level if slot != null else 0

## 判断当前是否已持有指定武器。
func has_weapon(weapon_id: StringName) -> bool:
	return _find_slot(weapon_id) != null

## 将已达到满级的指定基础武器超进化为目标形态，并同步 RunState 与发射 EventBus.weapon_evolved。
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

## 判断指定武器（按当前 ID 或超进化 ID）是否已完成超进化。
func is_weapon_evolved(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot != null and slot.evolved

## 返回当前已装备栏位总数。
func get_weapon_count() -> int:
	return _slots.size()

## 查询指定等级对应的武器伤害倍率。
static func get_weapon_damage_multiplier(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _LEVEL_DAMAGE_MULTIPLIERS.size() - 1)
	return _LEVEL_DAMAGE_MULTIPLIERS[idx]

## 查询指定等级对应的武器冷却倍率。
static func get_weapon_cooldown_multiplier(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _LEVEL_COOLDOWN_MULTIPLIERS.size() - 1)
	return _LEVEL_COOLDOWN_MULTIPLIERS[idx]

## 计算指定武器叠加等级、全局强化与攻速上限溢出转化后的当前单次有效伤害。
func get_effective_weapon_damage(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	var raw_cd: float = _compute_raw_cooldown(slot)
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(1.0 / raw_cd)
	return slot.data.base_damage * get_weapon_damage_multiplier(slot.level) * maxf(bonus_damage_multiplier, 0.1) * aps_cap.overflow_damage_multiplier

## 计算指定武器叠加等级、全局冷却修正与攻速硬上限（12/s）后的当前有效冷却时间。
func get_effective_weapon_cooldown(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	var raw_cd: float = _compute_raw_cooldown(slot)
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(1.0 / raw_cd)
	return 1.0 / maxf(aps_cap.effective_value, 0.01)

## 增加全局武器伤害倍率加成（如 +0.15 表示 +15%）。
func add_damage_multiplier_bonus(delta_ratio: float) -> void:
	bonus_damage_multiplier = maxf(bonus_damage_multiplier + delta_ratio, 0.1)

## 乘法缩短全局武器冷却时间（如 ratio = 0.10 表示 -10%）。
func add_cooldown_reduction_ratio(ratio: float) -> void:
	var factor: float = clampf(1.0 - ratio, 0.1, 2.0)
	bonus_cooldown_multiplier = maxf(bonus_cooldown_multiplier * factor, 0.1)

## 增加所有投射物武器的单次额外子弹数量（如 +1）。
func add_bonus_projectile_count(delta: int) -> void:
	bonus_projectile_count = clampi(bonus_projectile_count + delta, 0, 6)

## 增加所有投射物的体积与判定半径倍率（如 +0.35 表示 +35%）。
func add_projectile_size_bonus(delta_ratio: float) -> void:
	bonus_projectile_size_multiplier = clampf(bonus_projectile_size_multiplier + delta_ratio, 0.5, 3.0)

## 增加所有武器的全局作用范围倍率（如赛博禅师被动 +0.20 表示 +20%）。
func add_range_multiplier_bonus(delta_ratio: float) -> void:
	bonus_range_multiplier = clampf(bonus_range_multiplier + delta_ratio, 0.5, 3.0)

## 查询指定武器叠加等级成长后的有效作用范围/索敌射程（px）。
func get_effective_weapon_range(weapon_id: StringName) -> float:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return 0.0
	if slot.data.archetype == 2 or slot.data.id == WEAPON_ID_MUYU:
		return slot.data.range_px * (1.0 + float(slot.level - 1) * _MUYU_RANGE_GROWTH_PER_LV) * maxf(bonus_range_multiplier, 0.5)
	return slot.data.range_px * maxf(bonus_range_multiplier, 0.5)

## 查询 W04 大运卡车在指定等级下的碰撞半宽（px，Lv.1 半宽 45 / 全宽 90）。
static func get_truck_half_width(level: int) -> float:
	return _TRUCK_BASE_HALF_WIDTH * (1.0 + float(maxi(level, 1) - 1) * _TRUCK_WIDTH_GROWTH_PER_LV)

## 查询 W04 大运卡车在指定等级下的碾压移速（px/s）。
static func get_truck_speed(level: int) -> float:
	return _TRUCK_BASE_SPEED + float(maxi(level, 1) - 1) * _TRUCK_SPEED_BONUS_PER_LV

## 重置全部武器等级、超进化状态、全局倍率修正与冷却，并同步回 RunState.weapons。
func reset_progression() -> void:
	bonus_damage_multiplier = 1.0
	bonus_cooldown_multiplier = 1.0
	skill_cooldown_multiplier = 1.0
	fever_cooldown_multiplier = 1.0
	bonus_projectile_count = 0
	bonus_projectile_size_multiplier = 1.0
	bonus_range_multiplier = 1.0
	_katana_evo_swing_count = 0
	_hupowang_level = 0
	_hupowang_cooldown = 0.0
	_super_pie_level = 0
	_super_pie_cooldown = 0.0
	_meeting_pull_level = 0
	_meeting_pull_cooldown = 0.0
	_black_hole_level = 0
	_black_hole_cooldown = 0.0
	_orbital_beam_level = 0
	_orbital_beam_cooldown = 0.0
	_tesla_prism_level = 0
	_tesla_prism_cooldown = 0.0
	_cyber_dragon_level = 0
	_cyber_dragon_cooldown = 0.0
	_come_here_level = 0
	_come_here_cooldown = 0.0
	_love_myself_level = 0
	_love_myself_cooldown = 0.0
	_time_stop_level = 0
	_time_stop_cooldown = 0.0
	for slot: _WeaponSlot in _slots:
		if slot.base_data != null:
			slot.data = slot.base_data
		slot.level = 1
		slot.evolved = false
		slot.cooldown_remaining = 0.0
	_sync_run_state_weapons()

## 设置指定武器的启停状态（不卸载栏位，便于灰盒场按 1/2 自由组合开关）。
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

## 切换指定武器的开关状态并返回切换后的布尔值。
func toggle_weapon(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null:
		return false
	set_weapon_enabled(weapon_id, not slot.enabled)
	return slot.enabled

## 查询指定武器当前是否启用。
func is_weapon_enabled(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot != null and slot.enabled

## 返回当前全部已启用武器 ID 列表。
func get_enabled_weapon_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot: _WeaponSlot in _slots:
		if slot.enabled and slot.data != null:
			ids.append(slot.data.id)
	return ids

## 复位全部已装备武器的冷却计时器。
func reset_cooldowns() -> void:
	for slot: _WeaponSlot in _slots:
		slot.cooldown_remaining = 0.0

## 设置《一切献给虎破王》技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_hupowang_level(lv: int) -> void:
	var prev: int = _hupowang_level
	_hupowang_level = clampi(lv, 0, _HUPOWANG_COOLDOWNS.size())
	if _hupowang_level > 0 and prev <= 0:
		_hupowang_cooldown = 0.15
	elif _hupowang_level > 0:
		_hupowang_cooldown = minf(_hupowang_cooldown, get_hupowang_cooldown())

func get_hupowang_level() -> int:
	return _hupowang_level

func get_hupowang_cooldown() -> float:
	if _hupowang_level <= 0:
		return 0.0
	var idx: int = clampi(_hupowang_level - 1, 0, _HUPOWANG_COOLDOWNS.size() - 1)
	return maxf(_HUPOWANG_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 0.55)

func get_hupowang_damage() -> float:
	if _hupowang_level <= 0:
		return 0.0
	var idx: int = clampi(_hupowang_level - 1, 0, _HUPOWANG_DAMAGES.size() - 1)
	return _HUPOWANG_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_hupowang_radius() -> float:
	if _hupowang_level <= 0:
		return 0.0
	var idx: int = clampi(_hupowang_level - 1, 0, _HUPOWANG_RADII.size() - 1)
	return _HUPOWANG_RADII[idx] * maxf(bonus_range_multiplier, 0.5)

## 立即抛投一次抠图《一切献给虎破王》投射物（供自动周期触发与自动化测试调用）。
func trigger_hupowang_throw(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemeThrowProjectile:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _hupowang_level <= 0:
		return null
	var target_pos: Vector2 = target_override
	if not target_pos.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		target_pos = _pick_hupowang_target(enemies)
	var proj: MemeThrowProjectile = MemeThrowProjectile.new()
	var crit_chance: float = _player.get_base_crit_chance()
	proj.configure(
		_player.global_position,
		target_pos,
		get_hupowang_damage(),
		get_hupowang_radius(),
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(proj)
	_hupowang_cooldown = get_hupowang_cooldown()
	hupowang_thrown.emit(proj)
	return proj

## 设置《画个超级大饼》（S05）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_super_pie_level(lv: int) -> void:
	var prev: int = _super_pie_level
	_super_pie_level = clampi(lv, 0, _SUPER_PIE_COOLDOWNS.size())
	if _super_pie_level > 0 and prev <= 0:
		_super_pie_cooldown = 0.25
	elif _super_pie_level > 0:
		_super_pie_cooldown = minf(_super_pie_cooldown, get_super_pie_cooldown())

func get_super_pie_level() -> int:
	return _super_pie_level

func get_super_pie_cooldown() -> float:
	if _super_pie_level <= 0:
		return 0.0
	var idx: int = clampi(_super_pie_level - 1, 0, _SUPER_PIE_COOLDOWNS.size() - 1)
	return maxf(_SUPER_PIE_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 1.8)

func get_super_pie_damage() -> float:
	if _super_pie_level <= 0:
		return 0.0
	var idx: int = clampi(_super_pie_level - 1, 0, _SUPER_PIE_DAMAGES.size() - 1)
	return _SUPER_PIE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

## 立即投放一枚《画个超级大饼》嘲讽爆炸诱饵（供自动循环与测试调用）。
func trigger_super_pie_drop(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemePieDecoy:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _super_pie_level <= 0:
		return null
	var drop_pos: Vector2 = target_override
	if not drop_pos.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		drop_pos = _pick_hupowang_target(enemies)
	var decoy: MemePieDecoy = MemePieDecoy.new()
	decoy.configure(
		drop_pos,
		get_super_pie_damage(),
		MemePieDecoy.TAUNT_RADIUS_PX * maxf(bonus_range_multiplier, 0.6),
		MemePieDecoy.EXPLOSION_RADIUS_PX * maxf(bonus_range_multiplier, 0.6),
		_player.get_base_crit_chance()
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(decoy)
	_super_pie_cooldown = get_super_pie_cooldown()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(drop_pos + Vector2(0.0, -44.0), "画个大饼!", Color(1.0, 0.88, 0.24, 1.0), 24)
		AudioManager.play_sfx(&"sfx_ui_click", 0.06, 0.0, 0.04)
	super_pie_dropped.emit(decoy)
	return decoy

## 设置《拉群开会 · 全员对齐》（S06）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_meeting_pull_level(lv: int) -> void:
	var prev: int = _meeting_pull_level
	_meeting_pull_level = clampi(lv, 0, _MEETING_PULL_COOLDOWNS.size())
	if _meeting_pull_level > 0 and prev <= 0:
		_meeting_pull_cooldown = 0.30
	elif _meeting_pull_level > 0:
		_meeting_pull_cooldown = minf(_meeting_pull_cooldown, get_meeting_pull_cooldown())

func get_meeting_pull_level() -> int:
	return _meeting_pull_level

func get_meeting_pull_cooldown() -> float:
	if _meeting_pull_level <= 0:
		return 0.0
	var idx: int = clampi(_meeting_pull_level - 1, 0, _MEETING_PULL_COOLDOWNS.size() - 1)
	return maxf(_MEETING_PULL_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.0)

func get_meeting_pull_damage() -> float:
	if _meeting_pull_level <= 0:
		return 0.0
	var idx: int = clampi(_meeting_pull_level - 1, 0, _MEETING_PULL_DAMAGES.size() - 1)
	return _MEETING_PULL_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

## 立即触发一次《拉群开会 · 全员对齐》聚怪 + 范围伤害 + 2.5s 1.5× 易伤，返回命中敌人数。
func trigger_meeting_pull(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _meeting_pull_level <= 0:
		return 0
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	var focal: Vector2 = center_override
	if not focal.is_finite():
		focal = _pick_hupowang_target(enemies)
	var radius: float = _MEETING_PULL_RADIUS_PX * maxf(bonus_range_multiplier, 0.6)
	var dmg: float = get_meeting_pull_damage()
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		&"S06_MEETING_PULL",
		dmg,
		_player.get_base_crit_chance(),
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var pulled_points: Array[Vector2] = []
	var pulled_count: int = 0
	for node: Node2D in enemies:
		if node == null or not is_instance_valid(node):
			continue
		if node is EnemyBase and not (node as EnemyBase).is_alive():
			continue
		var dist: float = focal.distance_to(node.global_position)
		if dist > radius:
			continue
		pulled_points.append(node.global_position)
		if node is EnemyBase:
			var eb: EnemyBase = node as EnemyBase
			eb.apply_vulnerability(1.5, 2.5)
			if not eb.is_boss_enemy:
				# 强力拉向对齐点（留 24px 微散避免完全重合）
				var offset_vec: Vector2 = eb.global_position - focal
				var target_p: Vector2 = focal + (offset_vec.normalized() * minf(offset_vec.length() * 0.22, 28.0) if offset_vec.length_squared() > 1.0 else Vector2.ZERO)
				eb.global_position = eb.global_position.lerp(target_p, 0.85)
			if eb.stagger_enabled:
				eb.add_stagger_damage(30.0)
		DamagePipeline.process_damage(ctx, node)
		pulled_count += 1

	_meeting_pull_cooldown = get_meeting_pull_cooldown()
	if is_inside_tree():
		var vfx: _MeetingPullVFX = _MeetingPullVFX.new()
		vfx.global_position = focal
		vfx.focal_pos = focal
		vfx.radius = radius
		vfx.start_points = pulled_points
		var host: Node = _player.get_parent() if _player.get_parent() != null else self
		host.add_child(vfx)
		VFXManager.spawn_comic_pop(focal + Vector2(0.0, -46.0), "全员对齐!", Color(1.0, 0.34, 0.56, 1.0), 26)
		AudioManager.play_sfx(&"sfx_muyu_hit", 0.08, 0.0, 0.04)
	meeting_pull_cast.emit(focal, pulled_count)
	return pulled_count

## 设置《死循环 · 赛博黑洞表格》（S07）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_black_hole_level(lv: int) -> void:
	var prev: int = _black_hole_level
	_black_hole_level = clampi(lv, 0, _BLACK_HOLE_COOLDOWNS.size())
	if _black_hole_level > 0 and prev <= 0:
		_black_hole_cooldown = 0.25
	elif _black_hole_level > 0:
		_black_hole_cooldown = minf(_black_hole_cooldown, get_black_hole_cooldown())

func get_black_hole_level() -> int:
	return _black_hole_level

func get_black_hole_cooldown() -> float:
	if _black_hole_level <= 0:
		return 0.0
	var idx: int = clampi(_black_hole_level - 1, 0, _BLACK_HOLE_COOLDOWNS.size() - 1)
	return maxf(_BLACK_HOLE_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.2)

func get_black_hole_tick_damage() -> float:
	if _black_hole_level <= 0:
		return 0.0
	var idx: int = clampi(_black_hole_level - 1, 0, _BLACK_HOLE_TICK_DAMAGES.size() - 1)
	return _BLACK_HOLE_TICK_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_black_hole_collapse_damage() -> float:
	if _black_hole_level <= 0:
		return 0.0
	var idx: int = clampi(_black_hole_level - 1, 0, _BLACK_HOLE_COLLAPSE_DAMAGES.size() - 1)
	return _BLACK_HOLE_COLLAPSE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

## 立即在怪群密集处撕开一座《死循环 · 赛博黑洞表格》重力奇点（供自动循环与测试调用）。
func trigger_black_hole_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillBlackHoleEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _black_hole_level <= 0:
		return null
	var focal: Vector2 = center_override
	if not focal.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		focal = _pick_hupowang_target(enemies)
	var bh: SkillBlackHoleEntity = SkillBlackHoleEntity.new()
	var pull_r: float = (250.0 + float(_black_hole_level - 1) * 18.0) * maxf(bonus_range_multiplier, 0.6)
	bh.configure(
		focal,
		get_black_hole_tick_damage(),
		get_black_hole_collapse_damage(),
		pull_r,
		_player.get_base_crit_chance()
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(bh)
	_black_hole_cooldown = get_black_hole_cooldown()
	black_hole_spawned.emit(bh)
	return bh

## 设置《天基卫星炮 · 需求核爆》（S08）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_orbital_beam_level(lv: int) -> void:
	var prev: int = _orbital_beam_level
	_orbital_beam_level = clampi(lv, 0, _ORBITAL_BEAM_COOLDOWNS.size())
	if _orbital_beam_level > 0 and prev <= 0:
		_orbital_beam_cooldown = 0.25
	elif _orbital_beam_level > 0:
		_orbital_beam_cooldown = minf(_orbital_beam_cooldown, get_orbital_beam_cooldown())

func get_orbital_beam_level() -> int:
	return _orbital_beam_level

func get_orbital_beam_cooldown() -> float:
	if _orbital_beam_level <= 0:
		return 0.0
	var idx: int = clampi(_orbital_beam_level - 1, 0, _ORBITAL_BEAM_COOLDOWNS.size() - 1)
	return maxf(_ORBITAL_BEAM_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 1.8)

func get_orbital_beam_tick_damage() -> float:
	if _orbital_beam_level <= 0:
		return 0.0
	var idx: int = clampi(_orbital_beam_level - 1, 0, _ORBITAL_BEAM_TICK_DAMAGES.size() - 1)
	return _ORBITAL_BEAM_TICK_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_orbital_beam_count() -> int:
	if _orbital_beam_level <= 0:
		return 0
	var idx: int = clampi(_orbital_beam_level - 1, 0, _ORBITAL_BEAM_COUNTS.size() - 1)
	return _ORBITAL_BEAM_COUNTS[idx]

## 立即呼叫天基卫星离子炮轰击（优先锁定 Boss 与最高血量敌人；Lv.3=2 道，Lv.5=3 道）。
func trigger_orbital_beam_cast(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> Array[SkillOrbitalBeamEntity]:
	var spawned: Array[SkillOrbitalBeamEntity] = []
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _orbital_beam_level <= 0:
		return spawned
	var beam_count: int = get_orbital_beam_count()
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	var radius: float = (122.0 + float(_orbital_beam_level - 1) * 10.0) * maxf(bonus_range_multiplier, 0.65)
	var tick_dmg: float = get_orbital_beam_tick_damage()
	var crit_c: float = _player.get_base_crit_chance()

	if target_override.is_finite():
		for i: int in range(beam_count):
			var offset: Vector2 = Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * float(i) / float(maxi(beam_count, 1))) * 155.0
			var beam: SkillOrbitalBeamEntity = SkillOrbitalBeamEntity.new()
			beam.configure(target_override + offset, tick_dmg, radius, crit_c, null)
			host.add_child(beam)
			spawned.append(beam)
	else:
		var targets: Array[Node2D] = _pick_orbital_beam_targets(beam_count, enemies)
		for i: int in range(beam_count):
			var t_node: Node2D = targets[i] if i < targets.size() else null
			var pos: Vector2 = t_node.global_position if t_node != null else (_player.global_position + Vector2.from_angle(float(i) * 2.1 + _player.aim_direction.angle()) * 210.0)
			var beam: SkillOrbitalBeamEntity = SkillOrbitalBeamEntity.new()
			beam.configure(pos, tick_dmg, radius, crit_c, t_node)
			host.add_child(beam)
			spawned.append(beam)

	_orbital_beam_cooldown = get_orbital_beam_cooldown()
	orbital_beams_spawned.emit(spawned)
	return spawned

## 设置《满格 5G · 激光棱镜阵》（S09）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_tesla_prism_level(lv: int) -> void:
	var prev: int = _tesla_prism_level
	_tesla_prism_level = clampi(lv, 0, _TESLA_PRISM_COOLDOWNS.size())
	if _tesla_prism_level > 0 and prev <= 0:
		_tesla_prism_cooldown = 0.25
	elif _tesla_prism_level > 0:
		_tesla_prism_cooldown = minf(_tesla_prism_cooldown, get_tesla_prism_cooldown())

func get_tesla_prism_level() -> int:
	return _tesla_prism_level

func get_tesla_prism_cooldown() -> float:
	if _tesla_prism_level <= 0:
		return 0.0
	var idx: int = clampi(_tesla_prism_level - 1, 0, _TESLA_PRISM_COOLDOWNS.size() - 1)
	return maxf(_TESLA_PRISM_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.4)

func get_tesla_prism_tick_damage() -> float:
	if _tesla_prism_level <= 0:
		return 0.0
	var idx: int = clampi(_tesla_prism_level - 1, 0, _TESLA_PRISM_TICK_DAMAGES.size() - 1)
	return _TESLA_PRISM_TICK_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_tesla_prism_tower_count() -> int:
	if _tesla_prism_level <= 0:
		return 0
	var idx: int = clampi(_tesla_prism_level - 1, 0, _TESLA_PRISM_TOWER_COUNTS.size() - 1)
	return _TESLA_PRISM_TOWER_COUNTS[idx]

## 立即在战场部署一座《满格 5G · 激光棱镜阵》（2 塔激光墙，Lv.3+ 自动升级为 3 塔三角绞杀区！）。
func trigger_tesla_prism_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillTeslaPrismArray:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _tesla_prism_level <= 0:
		return null
	var center: Vector2 = center_override
	if not center.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		if enemies.is_empty():
			center = _player.global_position
		else:
			center = _player.global_position.lerp(_pick_hupowang_target(enemies), 0.55)
	var tower_count: int = get_tesla_prism_tower_count()
	var span_r: float = (175.0 + float(_tesla_prism_level - 1) * 14.0) * maxf(bonus_range_multiplier, 0.65)
	var base_ang: float = _player.aim_direction.angle() + PI * 0.5
	var positions: Array[Vector2] = []
	for i: int in range(tower_count):
		var ang: float = base_ang + TAU * float(i) / float(tower_count)
		positions.append(center + Vector2.from_angle(ang) * span_r)

	var arr: SkillTeslaPrismArray = SkillTeslaPrismArray.new()
	arr.configure(positions, get_tesla_prism_tick_damage(), _player.get_base_crit_chance())
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(arr)
	_tesla_prism_cooldown = get_tesla_prism_cooldown()
	tesla_prism_spawned.emit(arr)
	return arr

## 设置《赛博锦鲤龙魂 · 游龙斩》（S10）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_cyber_dragon_level(lv: int) -> void:
	var prev: int = _cyber_dragon_level
	_cyber_dragon_level = clampi(lv, 0, _CYBER_DRAGON_COOLDOWNS.size())
	if _cyber_dragon_level > 0 and prev <= 0:
		_cyber_dragon_cooldown = 0.25
	elif _cyber_dragon_level > 0:
		_cyber_dragon_cooldown = minf(_cyber_dragon_cooldown, get_cyber_dragon_cooldown())

func get_cyber_dragon_level() -> int:
	return _cyber_dragon_level

func get_cyber_dragon_cooldown() -> float:
	if _cyber_dragon_level <= 0:
		return 0.0
	var idx: int = clampi(_cyber_dragon_level - 1, 0, _CYBER_DRAGON_COOLDOWNS.size() - 1)
	return maxf(_CYBER_DRAGON_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.2)

func get_cyber_dragon_bite_damage() -> float:
	if _cyber_dragon_level <= 0:
		return 0.0
	var idx: int = clampi(_cyber_dragon_level - 1, 0, _CYBER_DRAGON_BITE_DAMAGES.size() - 1)
	return _CYBER_DRAGON_BITE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_cyber_dragon_count() -> int:
	if _cyber_dragon_level <= 0:
		return 0
	var idx: int = clampi(_cyber_dragon_level - 1, 0, _CYBER_DRAGON_COUNTS.size() - 1)
	return _CYBER_DRAGON_COUNTS[idx]

## 立即召唤赛博锦鲤龙魂穿梭猎敌（Lv.4+ 召唤金红 + 青紫双生龙魂！）。
func trigger_cyber_dragon_cast(dir_override: Vector2 = Vector2.ZERO) -> Array[SkillCyberDragonEntity]:
	var dragons: Array[SkillCyberDragonEntity] = []
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _cyber_dragon_level <= 0:
		return dragons
	var count: int = get_cyber_dragon_count()
	var base_dir: Vector2 = dir_override.normalized() if dir_override.length_squared() > 0.001 else _player.aim_direction
	if base_dir.length_squared() <= 0.001:
		base_dir = Vector2.RIGHT
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	var bite_dmg: float = get_cyber_dragon_bite_damage()
	var crit_c: float = _player.get_base_crit_chance()

	for i: int in range(count):
		var launch_dir: Vector2 = base_dir.rotated(0.55 if i == 0 else -0.55) if count >= 2 else base_dir
		var dragon: SkillCyberDragonEntity = SkillCyberDragonEntity.new()
		dragon.configure(_player.global_position + launch_dir * 26.0, launch_dir, bite_dmg, crit_c, i)
		host.add_child(dragon)
		dragons.append(dragon)

	_cyber_dragon_cooldown = get_cyber_dragon_cooldown()
	cyber_dragons_spawned.emit(dragons)
	return dragons

## 设置《你过来啊！》（S11）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_come_here_level(lv: int) -> void:
	var prev: int = _come_here_level
	_come_here_level = clampi(lv, 0, _COME_HERE_COOLDOWNS.size())
	if _come_here_level > 0 and prev <= 0:
		_come_here_cooldown = 0.28
	elif _come_here_level > 0:
		_come_here_cooldown = minf(_come_here_cooldown, get_come_here_cooldown())

func get_come_here_level() -> int:
	return _come_here_level

func get_come_here_cooldown() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_COOLDOWNS.size() - 1)
	return maxf(_COME_HERE_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.0)

func get_come_here_damage() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_DAMAGES.size() - 1)
	return _COME_HERE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_come_here_range() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_RANGES.size() - 1)
	return _COME_HERE_RANGES[idx] * maxf(bonus_range_multiplier, 0.7)

func get_come_here_pull_speed() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_PULL_SPEEDS.size() - 1)
	return _COME_HERE_PULL_SPEEDS[idx]

func get_come_here_blast_radius() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_BLAST_RADII.size() - 1)
	return _COME_HERE_BLAST_RADII[idx] * maxf(bonus_range_multiplier, 0.7)

## 立即发动《你过来啊！》：超远距锁定游击敌军，极速拖拽至主角身周安全收割圈并引爆震魂冲击波。
func trigger_come_here_cast(candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillComeHereEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _come_here_level <= 0:
		return null
	var entity: SkillComeHereEntity = SkillComeHereEntity.new()
	entity.configure(
		_player,
		_player.global_position,
		get_come_here_damage(),
		get_come_here_range(),
		get_come_here_pull_speed(),
		get_come_here_blast_radius(),
		_player.get_base_crit_chance(),
		candidate_enemies,
		use_override_enemies
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_come_here_cooldown = get_come_here_cooldown()
	come_here_spawned.emit(entity)
	return entity

## 设置《爱你老己》（S12）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_love_myself_level(lv: int) -> void:
	var prev: int = _love_myself_level
	_love_myself_level = clampi(lv, 0, _LOVE_MYSELF_COOLDOWNS.size())
	if _love_myself_level > 0 and prev <= 0:
		_love_myself_cooldown = 0.30
	elif _love_myself_level > 0:
		_love_myself_cooldown = minf(_love_myself_cooldown, get_love_myself_cooldown())

func get_love_myself_level() -> int:
	return _love_myself_level

func get_love_myself_cooldown() -> float:
	if _love_myself_level <= 0:
		return 0.0
	var idx: int = clampi(_love_myself_level - 1, 0, _LOVE_MYSELF_COOLDOWNS.size() - 1)
	return maxf(_LOVE_MYSELF_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.5)

func get_love_myself_heal_ratio() -> float:
	if _love_myself_level <= 0:
		return 0.0
	var idx: int = clampi(_love_myself_level - 1, 0, _LOVE_MYSELF_HEAL_RATIOS.size() - 1)
	return _LOVE_MYSELF_HEAL_RATIOS[idx]

func get_love_myself_base_shield() -> float:
	if _love_myself_level <= 0:
		return 0.0
	var idx: int = clampi(_love_myself_level - 1, 0, _LOVE_MYSELF_BASE_SHIELDS.size() - 1)
	return _LOVE_MYSELF_BASE_SHIELDS[idx]

func get_love_myself_heart_count() -> int:
	if _love_myself_level <= 0:
		return 0
	var idx: int = clampi(_love_myself_level - 1, 0, _LOVE_MYSELF_HEART_COUNTS.size() - 1)
	return _LOVE_MYSELF_HEART_COUNTS[idx]

func get_love_myself_damage() -> float:
	if _love_myself_level <= 0:
		return 0.0
	var idx: int = clampi(_love_myself_level - 1, 0, _LOVE_MYSELF_DAMAGES.size() - 1)
	return _LOVE_MYSELF_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

## 立即发动《爱你老己》：回血 + 溢出粉金护盾 + 加速清弹 + 发射追踪粉红爱心弹。
func trigger_love_myself_cast() -> SkillLoveMyselfEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _love_myself_level <= 0:
		return null
	var entity: SkillLoveMyselfEntity = SkillLoveMyselfEntity.new()
	entity.configure(
		_player,
		_player.global_position,
		get_love_myself_heal_ratio(),
		get_love_myself_base_shield(),
		get_love_myself_heart_count(),
		get_love_myself_damage(),
		_player.get_base_crit_chance()
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_love_myself_cooldown = get_love_myself_cooldown()
	love_myself_spawned.emit(entity)
	return entity

## 设置《时间差不多咯》（S13）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
func set_time_stop_level(lv: int) -> void:
	var prev: int = _time_stop_level
	_time_stop_level = clampi(lv, 0, _TIME_STOP_COOLDOWNS.size())
	if _time_stop_level > 0 and prev <= 0:
		_time_stop_cooldown = 0.65
	elif _time_stop_level > 0:
		_time_stop_cooldown = minf(_time_stop_cooldown, get_time_stop_cooldown())

func get_time_stop_level() -> int:
	return _time_stop_level

func get_time_stop_cooldown() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_COOLDOWNS.size() - 1)
	return maxf(_TIME_STOP_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 4.5)

func get_time_stop_duration() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_DURATIONS.size() - 1)
	return _TIME_STOP_DURATIONS[idx]

func get_time_stop_shatter_damage() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_SHATTER_DAMAGES.size() - 1)
	return _TIME_STOP_SHATTER_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_time_stop_shatter_radius() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_SHATTER_RADII.size() - 1)
	return _TIME_STOP_SHATTER_RADII[idx] * maxf(bonus_range_multiplier, 0.7)

## 立即发动《时间差不多咯》：冻结全屏敌军与弹幕，主角自由输出，复流引爆全屏时崩冲击波。
func trigger_time_stop_cast() -> SkillTimeStopEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _time_stop_level <= 0:
		return null
	var entity: SkillTimeStopEntity = SkillTimeStopEntity.new()
	entity.configure(
		_player,
		_player.global_position,
		get_time_stop_duration(),
		get_time_stop_shatter_damage(),
		get_time_stop_shatter_radius(),
		_player.get_base_crit_chance()
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_time_stop_cooldown = get_time_stop_cooldown() + get_time_stop_duration()
	time_stop_spawned.emit(entity)
	return entity

func _on_graze_shorten_time_stop(_hazard_id: int, _is_boss: bool, _energy_gained: float, _world_pos: Vector2) -> void:
	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped():
		_time_stop_cooldown = maxf(_time_stop_cooldown - 1.2, 0.0)

func _on_crit_shorten_time_stop(_target: Node2D, _ctx: AttackContext, _is_super_crit: bool) -> void:
	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped() and _rng.randf() < 0.18:
		_time_stop_cooldown = maxf(_time_stop_cooldown - 0.85, 0.0)

func _pick_orbital_beam_targets(count: int, enemies: Array[Node2D]) -> Array[Node2D]:
	var scored: Array[Dictionary] = []
	var max_r_sq: float = 760.0 * 760.0
	for e: Node2D in enemies:
		if e == null or not is_instance_valid(e):
			continue
		if e is EnemyBase and not (e as EnemyBase).is_alive():
			continue
		var d2: float = _player.global_position.distance_squared_to(e.global_position)
		if d2 > max_r_sq:
			continue
		var score: float = 100.0
		if e is EnemyBase:
			var eb: EnemyBase = e as EnemyBase
			score = eb.current_hp
			if eb.is_boss_enemy:
				score += 100000.0
			elif eb.enemy_data != null and eb.enemy_data.is_elite:
				score += 20000.0
		scored.append({"node": e, "score": score})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var picked: Array[Node2D] = []
	for entry: Dictionary in scored:
		if picked.size() >= count:
			break
		picked.append(entry["node"] as Node2D)
	return picked

## 按战斗逻辑时间步长推进武器冷却并自动循环触发射程内攻击（手动瞄准时支持空挥/连射）。
func step_weapons(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return 0
	var dt: float = maxf(combat_delta, 0.0)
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

	if _hupowang_level > 0:
		if _hupowang_cooldown > 0.0:
			_hupowang_cooldown = maxf(_hupowang_cooldown - dt, 0.0)
		if _hupowang_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_hupowang_throw(Vector2.INF, enemies, true) != null:
				fired_count += 1

	if _super_pie_level > 0:
		if _super_pie_cooldown > 0.0:
			_super_pie_cooldown = maxf(_super_pie_cooldown - dt, 0.0)
		if _super_pie_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_super_pie_drop(Vector2.INF, enemies, true) != null:
				fired_count += 1

	if _meeting_pull_level > 0:
		if _meeting_pull_cooldown > 0.0:
			_meeting_pull_cooldown = maxf(_meeting_pull_cooldown - dt, 0.0)
		if _meeting_pull_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_meeting_pull(Vector2.INF, enemies, true) > 0:
				fired_count += 1

	if _black_hole_level > 0:
		if _black_hole_cooldown > 0.0:
			_black_hole_cooldown = maxf(_black_hole_cooldown - dt, 0.0)
		if _black_hole_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_black_hole_cast(Vector2.INF, enemies, true) != null:
				fired_count += 1

	if _orbital_beam_level > 0:
		if _orbital_beam_cooldown > 0.0:
			_orbital_beam_cooldown = maxf(_orbital_beam_cooldown - dt, 0.0)
		if _orbital_beam_cooldown <= 0.00001 and not enemies.is_empty():
			if not trigger_orbital_beam_cast(Vector2.INF, enemies, true).is_empty():
				fired_count += 1

	if _tesla_prism_level > 0:
		if _tesla_prism_cooldown > 0.0:
			_tesla_prism_cooldown = maxf(_tesla_prism_cooldown - dt, 0.0)
		if _tesla_prism_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_tesla_prism_cast(Vector2.INF, enemies, true) != null:
				fired_count += 1

	if _cyber_dragon_level > 0:
		if _cyber_dragon_cooldown > 0.0:
			_cyber_dragon_cooldown = maxf(_cyber_dragon_cooldown - dt, 0.0)
		if _cyber_dragon_cooldown <= 0.00001 and not enemies.is_empty():
			if not trigger_cyber_dragon_cast().is_empty():
				fired_count += 1

	if _come_here_level > 0:
		if _come_here_cooldown > 0.0:
			_come_here_cooldown = maxf(_come_here_cooldown - dt, 0.0)
		if _come_here_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_come_here_cast(enemies, true) != null:
				fired_count += 1

	if _love_myself_level > 0:
		if _love_myself_cooldown > 0.0:
			_love_myself_cooldown = maxf(_love_myself_cooldown - dt, 0.0)
		if _love_myself_cooldown <= 0.00001 and (not enemies.is_empty() or _player.current_hp < _player.max_hp):
			if trigger_love_myself_cast() != null:
				fired_count += 1

	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped():
		if _time_stop_cooldown > 0.0:
			_time_stop_cooldown = maxf(_time_stop_cooldown - dt, 0.0)
		if _time_stop_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_time_stop_cast() != null:
				fired_count += 1
	return fired_count

func _pick_hupowang_target(enemies: Array[Node2D]) -> Vector2:
	var best_pos: Vector2 = _player.global_position + _player.aim_direction * 220.0
	var best_score: float = -1.0
	var search_r_sq: float = 640.0 * 640.0
	var cluster_r_sq: float = 160.0 * 160.0
	for e: Node2D in enemies:
		if e == null or not is_instance_valid(e):
			continue
		var d2: float = _player.global_position.distance_squared_to(e.global_position)
		if d2 > search_r_sq:
			continue
		var neighbors: int = 0
		for o: Node2D in enemies:
			if o != null and is_instance_valid(o) and e.global_position.distance_squared_to(o.global_position) <= cluster_r_sq:
				neighbors += 1
		var score: float = float(neighbors) * 100.0 - sqrt(d2) * 0.12
		if score > best_score:
			best_score = score
			best_pos = e.global_position
	return best_pos

## 立即按指定武器 ID 强制释放一次（支持传入确定性暴击掷骰供单元测试验收）。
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
	var scaled_damage: float = data.base_damage * get_weapon_damage_multiplier(slot.level) * maxf(bonus_damage_multiplier, 0.1) * aps_cap.overflow_damage_multiplier
	slot.cooldown_remaining = effective_cooldown

	var focus_bonus: float = _player.graze_system.consume_focus_crit_bonus()
	var total_crit: float = _player.get_base_crit_chance() + focus_bonus
	var origin: Vector2 = _player.weapon_pivot.global_position
	var aim_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.0001 else Vector2.RIGHT

	_sync_player_held_sprite(data.id)
	if data.id == WEAPON_ID_KATANA_EVO:
		return _cast_katana_evo(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.id == WEAPON_ID_KEYCAP_SMG_EVO:
		return _cast_keycap_smg_evo(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.id == WEAPON_ID_TRUCK_EVO:
		return _cast_truck_evo(slot, scaled_damage, total_crit, _player.global_position, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.archetype == 0 or data.id == WEAPON_ID_KATANA:
		return _cast_katana(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.archetype == 2 or data.id == WEAPON_ID_MUYU:
		return _cast_muyu(slot, scaled_damage, total_crit, _player.global_position, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.archetype == 4 or data.archetype == 3 or data.id == WEAPON_ID_TRUCK:
		return _cast_truck(slot, scaled_damage, total_crit, _player.global_position, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	return _cast_keycap_smg(data, scaled_damage, total_crit, origin, aim_dir, forced_crit_roll, forced_super_crit_roll)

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
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var shot_count: int = 1 + bonus_projectile_count
	var spread: float = 0.0 if forced_crit_roll >= 0.0 else _rng.randf_range(-_SMG_SPREAD_RAD, _SMG_SPREAD_RAD)
	var base_dir: Vector2 = aim_dir.rotated(spread)
	var bullet_radius: float = _SMG_BULLET_RADIUS * bonus_projectile_size_multiplier
	var launched_any: bool = false
	for i: int in range(shot_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var fan_off: float = (float(i) - float(shot_count - 1) * 0.5) * 0.11
		var shot_dir: Vector2 = base_dir.rotated(fan_off)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			data.id,
			damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var color: Color = _KEYCAP_COLORS[_keycap_color_index % _KEYCAP_COLORS.size()]
		_keycap_color_index += 1
		var proj: PlayerProjectile = node as PlayerProjectile
		proj.launch(
			PlayerProjectile.Mode.KEYCAP,
			origin + shot_dir * 26.0,
			shot_dir,
			_SMG_BULLET_SPEED,
			data.range_px,
			bullet_radius,
			0,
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

func _cast_muyu(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	center: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	var radius: float = data.range_px * (1.0 + float(slot.level - 1) * _MUYU_RANGE_GROWTH_PER_LV) * maxf(bonus_range_multiplier, 0.5)
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		data.id,
		damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var hit_count: int = 0
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var enemy_radius: float = float(enemy.call(&"get_hit_radius_px")) if enemy.has_method(&"get_hit_radius_px") else 18.0
		var to_enemy: Vector2 = enemy.global_position - center
		var dist: float = to_enemy.length()
		if dist > radius + enemy_radius:
			continue
		var push_dir: Vector2 = (to_enemy / dist) if dist > 0.001 else Vector2.RIGHT
		if enemy.has_method(&"apply_knockback"):
			enemy.call(&"apply_knockback", push_dir * _MUYU_KNOCKBACK)
		DamagePipeline.process_damage(ctx, enemy, forced_crit_roll, forced_super_crit_roll)
		hit_count += 1

	if is_inside_tree():
		VFXManager.spawn_aura_pulse(
			center,
			radius,
			Color(1.75, 1.92, 0.46, 1.0),
			Color(0.36, 2.02, 1.72, 1.0),
			0.36
		)
		var jitter_x: float = _rng.randf_range(-24.0, 24.0)
		VFXManager.spawn_comic_pop(
			center + Vector2(jitter_x, -44.0),
			"功德+1",
			Color(1.58, 2.15, 0.96, 1.0),
			22
		)
		EventBus.weapon_cast.emit(data.id, center, Vector2.RIGHT)
	muyu_pulsed.emit(center, radius, hit_count)
	return true

func _cast_truck(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	player_center: Vector2,
	fallback_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	var target_anchor: Vector2 = _select_densest_enemy_position(player_center, data.range_px, enemies)
	var strike_dir: Vector2 = fallback_dir
	var line_anchor: Vector2 = player_center
	if target_anchor != Vector2.INF:
		line_anchor = target_anchor
		var delta_vec: Vector2 = target_anchor - player_center
		if delta_vec.length_squared() > 1.0:
			strike_dir = delta_vec.normalized()

	var spawn_origin: Vector2 = line_anchor - strike_dir * _TRUCK_SPAWN_BACK_OFFSET
	var perp: Vector2 = Vector2(-strike_dir.y, strike_dir.x)
	var half_w: float = get_truck_half_width(slot.level) * bonus_projectile_size_multiplier
	var speed: float = get_truck_speed(slot.level)
	var truck_count: int = 1 + bonus_projectile_count
	var lane_gap: float = maxf(half_w * 1.6, 68.0)
	var spawned_any: bool = false
	for i: int in range(truck_count):
		var t_node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (t_node is PlayerProjectile):
			continue
		var lane_offset: float = (float(i) - float(truck_count - 1) * 0.5) * lane_gap
		var lane_origin: Vector2 = spawn_origin + perp * lane_offset
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			data.id,
			damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var truck: PlayerProjectile = t_node as PlayerProjectile
		truck.launch(
			PlayerProjectile.Mode.TRUCK,
			lane_origin,
			strike_dir,
			speed,
			_TRUCK_TRAVEL_RANGE,
			half_w,
			999,
			_TRUCK_KNOCKBACK,
			Color(0.42, 2.08, 2.48, 1.0),
			ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(
				lane_origin,
				half_w * 1.65,
				Color(0.46, 2.15, 2.55, 1.0),
				Color(1.45, 0.72, 2.25, 1.0),
				0.32
			)
		truck_spawned.emit(truck, ctx)
		spawned_any = true
	if not spawned_any:
		return false
	if is_inside_tree():
		VFXManager.add_camera_trauma(_TRUCK_TRAUMA)
		EventBus.weapon_cast.emit(data.id, spawn_origin, strike_dir)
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
				damage * 0.65,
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

	# 终焉加班刃必发双道穿透次元剑气（受影分身连射与放大灯加成）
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
			damage * 0.72,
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

func _cast_keycap_smg_evo(
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var shot_count: int = 1 + bonus_projectile_count
	var spread: float = 0.0 if forced_crit_roll >= 0.0 else _rng.randf_range(-0.025, 0.025)
	var base_dir: Vector2 = aim_dir.rotated(spread)
	var evo_radius: float = _SMG_BULLET_RADIUS * 1.25 * bonus_projectile_size_multiplier
	var first_ctx: AttackContext = null
	for i: int in range(shot_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var fan_off: float = (float(i) - float(shot_count - 1) * 0.5) * 0.10
		var shot_dir: Vector2 = base_dir.rotated(fan_off)
		var shot_ctx: AttackContext = DamagePipeline.create_primary_context(
			data.id,
			damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		if first_ctx == null:
			first_ctx = shot_ctx
		var proj: PlayerProjectile = node as PlayerProjectile
		proj.launch(
			PlayerProjectile.Mode.KEYCAP,
			origin + shot_dir * 26.0,
			shot_dir,
			_SMG_BULLET_SPEED * 1.25,
			maxf(data.range_px, 600.0),
			evo_radius,
			2,
			_SMG_KNOCKBACK * 1.1,
			Color(0.35, 1.95, 2.45, 1.0),
			shot_ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
	if first_ctx == null:
		return false
	var ctx: AttackContext = first_ctx
	_player.apply_weapon_recoil(-4.5, 0.0)
	if is_inside_tree():
		EventBus.weapon_cast.emit(data.id, origin, base_dir)

	# 雷神加特林附带高频连锁落雷派生（走 DamagePipeline 防递归截断）
	var strike_target: Node2D = null
	var best_dist_sq: float = INF
	var max_r_sq: float = maxf(data.range_px, 600.0) * maxf(data.range_px, 600.0)
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var d_sq: float = _player.global_position.distance_squared_to(enemy.global_position)
		if d_sq <= max_r_sq and d_sq < best_dist_sq:
			best_dist_sq = d_sq
			strike_target = enemy
	if strike_target != null:
		var derived: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			ctx,
			strike_target,
			&"W02_EVO_thunder_bolt",
			damage * 0.55,
			&"w02_evo_thunder_bolt",
			-1,
			0.12,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false,
			1
		)
		if derived.allowed and derived.context != null:
			DamagePipeline.process_damage(derived.context, strike_target, forced_crit_roll, forced_super_crit_roll)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(strike_target.global_position, Color(0.42, 1.78, 2.55, 1.0), 0.75)
	return true

func _cast_truck_evo(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	player_center: Vector2,
	fallback_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	var target_anchor: Vector2 = _select_densest_enemy_position(player_center, maxf(data.range_px, 760.0), enemies)
	var strike_dir: Vector2 = fallback_dir
	var line_anchor: Vector2 = player_center
	if target_anchor != Vector2.INF:
		line_anchor = target_anchor
		var delta_vec: Vector2 = target_anchor - player_center
		if delta_vec.length_squared() > 1.0:
			strike_dir = delta_vec.normalized()
	var perp: Vector2 = Vector2(-strike_dir.y, strike_dir.x)
	var half_w: float = get_truck_half_width(slot.level) * 1.32 * bonus_projectile_size_multiplier
	var speed: float = get_truck_speed(slot.level) + 340.0
	var spawned_any: bool = false
	var evo_truck_count: int = 2 + bonus_projectile_count
	var lane_gap: float = maxf(half_w * 1.55, 96.0)

	for i: int in range(evo_truck_count):
		var lane_offset: float = (float(i) - float(evo_truck_count - 1) * 0.5) * lane_gap
		var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (node is PlayerProjectile):
			continue
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			data.id,
			damage,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var spawn_origin: Vector2 = line_anchor - strike_dir * _TRUCK_SPAWN_BACK_OFFSET + perp * lane_offset
		var truck: PlayerProjectile = node as PlayerProjectile
		truck.launch(
			PlayerProjectile.Mode.TRUCK,
			spawn_origin,
			strike_dir,
			speed,
			_TRUCK_TRAVEL_RANGE + 180.0,
			half_w,
			9999,
			_TRUCK_KNOCKBACK * 1.35,
			Color(2.25, 1.82, 0.28, 1.0),
			ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		truck_spawned.emit(truck, ctx)
		spawned_any = true
	if spawned_any and is_inside_tree():
		VFXManager.add_camera_trauma(_TRUCK_TRAUMA * 1.45)
		VFXManager.spawn_comic_pop(player_center + Vector2(0.0, -48.0), "黄金新干线 · 发车!", Color(1.0, 0.88, 0.28, 1.0), 30)
		EventBus.weapon_cast.emit(data.id, player_center, strike_dir)
	return spawned_any

func _select_densest_enemy_position(origin: Vector2, max_range: float, enemies: Array[Node2D]) -> Vector2:
	var in_range: Array[Node2D] = []
	var range_sq: float = max_range * max_range
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) <= range_sq:
			in_range.append(enemy)
	if in_range.is_empty():
		return Vector2.INF
	var cluster_sq: float = _TRUCK_CLUSTER_RADIUS_PX * _TRUCK_CLUSTER_RADIUS_PX
	var best_pos: Vector2 = in_range[0].global_position
	var best_score: int = -1
	var best_dist_sq: float = INF
	for candidate: Node2D in in_range:
		var cpos: Vector2 = candidate.global_position
		var neighbors: int = 0
		for other: Node2D in in_range:
			if cpos.distance_squared_to(other.global_position) <= cluster_sq:
				neighbors += 1
		var dist_sq: float = origin.distance_squared_to(cpos)
		if neighbors > best_score or (neighbors == best_score and dist_sq < best_dist_sq):
			best_score = neighbors
			best_dist_sq = dist_sq
			best_pos = cpos
	return best_pos

func _gather_enemies(candidate_enemies: Array[Node2D], use_override_enemies: bool) -> Array[Node2D]:
	if use_override_enemies:
		return candidate_enemies
	var list: Array[Node2D] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if node is Node2D and is_instance_valid(node):
				list.append(node as Node2D)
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
	var cd_mult: float = get_weapon_cooldown_multiplier(slot.level) * maxf(bonus_cooldown_multiplier, 0.1) * maxf(skill_cooldown_multiplier, 0.1) * maxf(fever_cooldown_multiplier, 0.1)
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

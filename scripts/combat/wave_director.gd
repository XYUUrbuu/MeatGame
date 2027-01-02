class_name WaveDirector
extends Node
## 关卡进度与高密波次刷怪导演（支持高密怪潮、开局迎面簇刷、周期怪潮包、远距重定位、Heat 词缀与三关终局 Boss）。

const DEFAULT_MAX_LIVE_ENEMIES: int = 150
const DEFAULT_RUN_VICTORY_SEC: float = 600.0
const STANDARD_10M_BOSS_HP_MULT: float = 1.75
const INITIAL_GRACE_SEC: float = 0.4
const BOSS_WARNING_DURATION_SEC: float = 1.50
const SPAWN_MIN_RADIUS_PX: float = 520.0
const SPAWN_MAX_RADIUS_PX: float = 700.0
const ARENA_MARGIN_PX: float = 80.0
const SWARM_PACK_INTERVAL_STD_SEC: float = 22.0
const SWARM_PACK_INTERVAL_QUICK_SEC: float = 16.0
const SOFT_RELOCATE_INTERVAL_SEC: float = 0.60
const SOFT_RELOCATE_DISTANCE_PX: float = 1080.0
const SOFT_RELOCATE_MIN_PX: float = 560.0
const SOFT_RELOCATE_MAX_PX: float = 680.0
const ENDLESS_TIER_INTERVAL_SEC: float = 60.0
const ENDLESS_ELITE_INTERVAL_SEC: float = 45.0
const ENDLESS_BASE_HP_MULT: float = 16.00
const ENDLESS_HP_STEP_PER_MIN: float = 3.50
const ENDLESS_HP_QUAD_PER_MIN: float = 1.10
const ENDLESS_ELITE_BASE_HP_MULT: float = 5.50
const ENDLESS_ELITE_HP_STEP_PER_MIN: float = 1.35
const ENDLESS_ELITE_HP_QUAD_PER_MIN: float = 0.45
const ENDLESS_DAMAGE_STEP_PER_MIN: float = 0.18
const ENDLESS_SPEED_CAP_MULT: float = 1.45
const ENDLESS_BASE_BUDGET_MULT: float = 1.15
const ENDLESS_BUDGET_STEP_PER_MIN: float = 0.22
const ENDLESS_BASE_GOLD_MULT: float = 1.15
const ENDLESS_GOLD_STEP_PER_MIN: float = 0.20
const EARLY_STAGE_CAP_20S: int = 28
const EARLY_STAGE_CAP_45S: int = 45
const EARLY_STAGE_SOFT_WINDOW_SEC: float = 45.0
const EARLY_STAGE_SHOOTER_THROTTLE_SEC: float = 30.0
const EARLY_STAGE_CONTACT_DMG_MULT: float = 0.65
const EARLY_STAGE_RANGED_DMG_MULT: float = 0.60
const EARLY_STAGE_RANGED_CD_MULT: float = 1.45
const EARLY_BULLET_CAP_30S: int = 20
const EARLY_BULLET_CAP_60S: int = 45
const MID_BULLET_CAP_180S: int = 68
const LATE_BULLET_CAP: int = 88
const ENDLESS_BULLET_CAP: int = 110
const EARLY_SHOOTER_MAX_LIVE_30S: int = 3
const EARLY_SHOOTER_WEIGHT_MULT_30S: float = 0.32
const ENEMY_POOL_MAX_PER_KIND: int = 96

static var _registered_enemy_pool_keys: Array[StringName] = []
static var _active_combat_elapsed_sec: float = -1.0
static var _active_endless_flag: bool = false

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _DATA_TURRET: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _DATA_POPUP: EnemyData = preload("res://data/enemies/res_enemy_popup_bomber.tres")
const _DATA_PPT: EnemyData = preload("res://data/enemies/res_enemy_ppt_spinner.tres")
const _DATA_LASER: EnemyData = preload("res://data/enemies/res_enemy_laser_drone.tres")
const _DATA_VORTEX: EnemyData = preload("res://data/enemies/res_enemy_vortex_leech.tres")
const _DATA_ELITE_KPI: EnemyData = preload("res://data/enemies/res_enemy_elite_kpi.tres")
const _DATA_ELITE_PENGUIN: EnemyData = preload("res://data/enemies/res_enemy_elite_penguin.tres")
const _DATA_BOSS_DDL: EnemyData = preload("res://data/enemies/res_enemy_boss_ddl.tres")
const _DATA_BOSS_AI_CORE: EnemyData = preload("res://data/enemies/res_enemy_boss_ai_core.tres")
const _DATA_BOSS_NAILONG: EnemyData = preload("res://data/enemies/res_enemy_boss_nailong.tres")
const _DATA_BOSS_NIAN: EnemyData = preload("res://data/enemies/res_enemy_boss_nian.tres")

signal wave_changed(wave_index: int, wave_title: String)
signal swarm_wave_triggered(title: String, count: int)
signal elite_spawned(enemy: EnemyBase, elapsed_sec: float)
signal boss_warning_started(boss_name: String)
signal boss_spawned(boss: EnemyBase)
signal boss_defeated(boss: EnemyBase)
signal run_timer_completed()
signal endless_started()
signal endless_tier_changed(minute_index: int, scale_mult: float)

## 是否启用自动波次刷怪（支持灰盒场按 V 随时开关）。
@export var enabled: bool = true
## 同屏存活敌人基础硬上限（开启满员返工 Heat 词缀时额外 +35）。
@export var max_live_enemies: int = DEFAULT_MAX_LIVE_ENEMIES
## 关卡 Boss 降临目标时长（秒；setup/reset 时自动同步 RunConfig）。
@export var run_victory_sec: float = DEFAULT_RUN_VICTORY_SEC
## 竞技场半宽/半高（px），用于安全裁剪刷怪坐标。
@export var arena_half_px: float = 1400.0

var _player: PlayerController = null
var _run_state: RunState = null
var _enemies_container: Node2D = null
var _hazards_container: Node2D = null
var _waves: Array[WaveData] = []
var _wave_titles: Array[String] = []
var _elite_schedule_sec: Array[float] = []
var _next_elite_idx: int = 0
var _elite_rotation_count: int = 0
var _current_wave_index: int = -1
var _budget_pool: float = 0.0
var _opening_burst_done: bool = false
var _swarm_pack_timer: float = SWARM_PACK_INTERVAL_QUICK_SEC
var _swarm_pack_index: int = 0
var _relocate_timer: float = SOFT_RELOCATE_INTERVAL_SEC
var _victory_emitted: bool = false
var _boss_warning_active: bool = false
var _boss_warning_timer: float = 0.0
var _boss_spawned_flag: bool = false
var _boss_defeated_flag: bool = false
var _active_boss: EnemyBase = null
var _total_spawned_count: int = 0
var _endless_active: bool = false
var _endless_elapsed_sec: float = 0.0
var _endless_minute_tier: int = 0
var _endless_elite_timer: float = ENDLESS_ELITE_INTERVAL_SEC
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	configure_stage_duration(RunConfig.get_boss_spawn_sec())
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _exit_tree() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	_active_combat_elapsed_sec = -1.0
	_active_endless_flag = false

func _process(delta: float) -> void:
	if not enabled or _player == null or _run_state == null or _enemies_container == null:
		return
	if _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_director(combat_delta)

## 绑定玩家、单局状态与敌人/弹幕父容器，并按当前 RunConfig 构建关卡波次与精英时间轴。
func setup(
	p_player: PlayerController,
	p_run_state: RunState,
	p_enemies_container: Node2D,
	p_hazards_container: Node2D = null
) -> void:
	_player = p_player
	_run_state = p_run_state
	_enemies_container = p_enemies_container
	_hazards_container = p_hazards_container
	_sync_static_combat_clock()
	configure_stage_duration(RunConfig.get_boss_spawn_sec())

## 按指定 Boss 降临总时长（秒）按比例生成 4 个阶段波次与精英刷新节点。
func configure_stage_duration(duration_sec: float) -> void:
	run_victory_sec = maxf(duration_sec, 30.0)
	_build_scaled_waves(run_victory_sec)
	_swarm_pack_timer = _get_swarm_pack_interval()

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func reset() -> void:
	configure_stage_duration(RunConfig.get_boss_spawn_sec())
	_next_elite_idx = 0
	_elite_rotation_count = 0
	_current_wave_index = -1
	_budget_pool = 0.0
	_opening_burst_done = false
	_swarm_pack_timer = _get_swarm_pack_interval()
	_swarm_pack_index = 0
	_relocate_timer = SOFT_RELOCATE_INTERVAL_SEC
	_victory_emitted = false
	_boss_warning_active = false
	_boss_warning_timer = 0.0
	_boss_spawned_flag = false
	_boss_defeated_flag = false
	_active_boss = null
	_total_spawned_count = 0
	_endless_active = false
	_endless_elapsed_sec = 0.0
	_endless_minute_tier = 0
	_endless_elite_timer = ENDLESS_ELITE_INTERVAL_SEC
	_sync_static_combat_clock()

## 同步静态实战时间窗，供普通远程敌人在 0–60s 内执行同屏敌弹软封顶检查。
func _sync_static_combat_clock() -> void:
	_active_endless_flag = _endless_active
	_active_combat_elapsed_sec = _run_state.elapsed_sec if _run_state != null else -1.0

## 返回指定对局时间对应的普通敌方弹幕同屏软封顶（0–30s ≤20 颗，30–60s ≤45 颗，60s+/无尽返回 -1 表示不限）。
static func get_ordinary_enemy_bullet_cap(elapsed_sec: float = -2.0) -> int:
	if _active_endless_flag:
		return ENDLESS_BULLET_CAP
	var t: float = _active_combat_elapsed_sec if elapsed_sec < -1.5 else elapsed_sec
	if t < 0.0:
		return -1
	if t < EARLY_STAGE_SHOOTER_THROTTLE_SEC:
		return EARLY_BULLET_CAP_30S
	if t < 60.0:
		return EARLY_BULLET_CAP_60S
	if t < 180.0:
		return MID_BULLET_CAP_180S
	return LATE_BULLET_CAP

## 统计指定容器中当前存活且可见的非 Boss、非接触类普通敌方弹幕数量。
static func count_active_ordinary_enemy_bullets(container: Node) -> int:
	if container == null or not is_instance_valid(container):
		return 0
	var count: int = 0
	for child: Node in container.get_children():
		if child is HazardBase and (child as CanvasItem).visible:
			var h: HazardBase = child as HazardBase
			if not h.is_boss and not h.is_contact_hazard:
				count += 1
	return count

## 判断当前帧是否允许普通远程怪再发射 1 颗敌方弹幕（严格遵守 0–30s ≤20 / 30–60s ≤45 软封顶）。
static func can_spawn_ordinary_enemy_bullet(container: Node) -> bool:
	var cap: int = get_ordinary_enemy_bullet_cap()
	if cap < 0:
		return true
	return count_active_ordinary_enemy_bullets(container) < cap

## 判断指定 EnemyData 是否属于前期需要控频控占比的远程射手单位。
static func is_ranged_shooter_data(data: EnemyData) -> bool:
	if data == null:
		return false
	return data.id == &"danmaku_turret" or data.id == &"ppt_spinner" or data.id == &"laser_drone"

## 返回考虑加班热度加成后的同屏最大敌人数上限配置。
func get_effective_max_live_enemies() -> int:
	var heat: Dictionary = RunConfig.get_heat_modifiers()
	return maxi(max_live_enemies + int(heat.get("max_live_bonus", 0)), 1)

## 返回叠加开局 0–45 秒软封顶后的实时同屏敌人数上限（0–20s ≤28，20–45s ≤45，45s 后平滑恢复完整上限）。
func get_runtime_max_live_enemies() -> int:
	var base_cap: int = get_effective_max_live_enemies()
	if _endless_active or _run_state == null:
		return base_cap
	var elapsed: float = _run_state.elapsed_sec
	if elapsed < 20.0:
		return mini(base_cap, EARLY_STAGE_CAP_20S)
	if elapsed < EARLY_STAGE_SOFT_WINDOW_SEC:
		return mini(base_cap, EARLY_STAGE_CAP_45S)
	return base_cap

## 预热常规小怪对象池（竞技场初始化时调用，消除首波突发刷怪造成的单帧解码与实例化尖峰）。
func prewarm_common_enemy_pools(count_per_kind: int = 12) -> void:
	var warm_n: int = clampi(count_per_kind, 0, 24)
	for data: EnemyData in [_DATA_SLIME, _DATA_WARRIOR, _DATA_TURRET, _DATA_PPT]:
		if not _is_poolable_enemy_data(data):
			continue
		var pool_key: StringName = get_enemy_pool_key(data.id)
		if not PoolManager.has_pool(pool_key):
			if PoolManager.register_scene_pool(pool_key, data.scene, ENEMY_POOL_MAX_PER_KIND, warm_n, false):
				if not _registered_enemy_pool_keys.has(pool_key):
					_registered_enemy_pool_keys.append(pool_key)

func get_current_wave_index() -> int:
	return _current_wave_index

func get_current_wave_title() -> String:
	if _endless_active:
		return "∞ 无尽加班 · 第 %d 分钟（倍率 x%.2f）" % [get_endless_minute(), get_endless_hp_multiplier()]
	if _boss_spawned_flag and not _boss_defeated_flag:
		return "FINAL · Boss 决战"
	if _boss_warning_active:
		return "⚠ Boss 降临预警"
	if _current_wave_index >= 0 and _current_wave_index < _wave_titles.size():
		return _wave_titles[_current_wave_index]
	return "待机"

## 返回当前关卡进度（0.0 ~ 1.0），用于顶部关卡进度条渲染。
func get_stage_progress() -> float:
	if _endless_active or _boss_spawned_flag or _boss_warning_active or _boss_defeated_flag:
		return 1.0
	if _run_state == null:
		return 0.0
	return clampf(_run_state.elapsed_sec / maxf(run_victory_sec, 1.0), 0.0, 1.0)

## 启动无尽加班模式：解除 Boss 胜利停刷状态，持续刷怪并每 60 秒提升怪物血量、预算与金币倍率。
func start_endless_mode() -> void:
	_endless_active = true
	_sync_static_combat_clock()
	_boss_defeated_flag = false
	_boss_spawned_flag = false
	_boss_warning_active = false
	_boss_warning_timer = 0.0
	_active_boss = null
	_endless_elapsed_sec = 0.0
	_endless_minute_tier = 1
	_endless_elite_timer = ENDLESS_ELITE_INTERVAL_SEC
	_swarm_pack_timer = _get_swarm_pack_interval()
	_budget_pool = 10.0
	endless_started.emit()
	endless_tier_changed.emit(_endless_minute_tier, get_endless_hp_multiplier())

func is_endless_mode() -> bool:
	return _endless_active

func get_endless_elapsed_sec() -> float:
	return _endless_elapsed_sec

func get_endless_minute() -> int:
	return maxi(_endless_minute_tier, 1) if _endless_active else 0

func get_endless_hp_multiplier() -> float:
	if not _endless_active:
		return 1.0
	var extra_min: float = float(maxi(_endless_minute_tier - 1, 0))
	return ENDLESS_BASE_HP_MULT + ENDLESS_HP_STEP_PER_MIN * extra_min + ENDLESS_HP_QUAD_PER_MIN * extra_min * extra_min

func get_endless_budget_multiplier() -> float:
	if not _endless_active:
		return 1.0
	return ENDLESS_BASE_BUDGET_MULT + ENDLESS_BUDGET_STEP_PER_MIN * float(maxi(_endless_minute_tier - 1, 0))

func get_endless_gold_multiplier() -> float:
	if not _endless_active:
		return 1.0
	return ENDLESS_BASE_GOLD_MULT + ENDLESS_GOLD_STEP_PER_MIN * float(maxi(_endless_minute_tier - 1, 0))

## 返回当前敌军综合威胁倍率（常规阶段按关卡进度 1.00 -> 7.00 加速陡升，无尽模式每分钟二次叠加）。
func get_enemy_threat_multiplier() -> float:
	if _endless_active:
		return get_endless_hp_multiplier()
	var p: float = clampf(get_stage_progress(), 0.0, 1.0)
	return 1.0 + 1.40 * p + 4.60 * pow(p, 2.2)

## 返回供顶部 HUD 展示的离散威胁等级（Lv.1 起步，每 +0.50x 提升一级）。
func get_enemy_threat_level() -> int:
	var mult: float = get_enemy_threat_multiplier()
	return 1 + int(floorf(maxf(mult - 1.0, 0.0) / 0.50))

## 计算普通怪 / 精英怪在当前进度或无尽分钟下的四维动态难度成长倍率（叠加 Heat 词缀倍率）。
func get_enemy_scaling_for(is_elite: bool) -> Dictionary:
	var heat: Dictionary = RunConfig.get_heat_modifiers()
	var heat_hp: float = float(heat.get("enemy_hp_mult", 1.0))
	var heat_spd: float = float(heat.get("enemy_speed_mult", 1.0))
	var heat_dmg: float = float(heat.get("enemy_damage_mult", 1.0))
	if _endless_active:
		var extra_min: float = float(maxi(_endless_minute_tier - 1, 0))
		if is_elite:
			var elite_endless_hp: float = ENDLESS_ELITE_BASE_HP_MULT + ENDLESS_ELITE_HP_STEP_PER_MIN * extra_min + ENDLESS_ELITE_HP_QUAD_PER_MIN * extra_min * extra_min
			return {
				"hp": elite_endless_hp * heat_hp,
				"speed": minf(1.18 + 0.05 * extra_min, ENDLESS_SPEED_CAP_MULT) * heat_spd,
				"damage": (1.70 + ENDLESS_DAMAGE_STEP_PER_MIN * extra_min) * heat_dmg,
				"xp": 1.40 + 0.15 * extra_min,
			}
		return {
			"hp": get_endless_hp_multiplier() * heat_hp,
			"speed": minf(1.26 + 0.04 * extra_min, ENDLESS_SPEED_CAP_MULT) * heat_spd,
			"damage": (1.45 + ENDLESS_DAMAGE_STEP_PER_MIN * extra_min) * heat_dmg,
			"xp": 2.60 + 0.35 * extra_min,
		}
	var p: float = clampf(get_stage_progress(), 0.0, 1.0)
	if is_elite:
		return {
			"hp": (1.0 + 0.85 * p + 2.15 * pow(p, 2.0)) * heat_hp,
			"speed": (1.0 + 0.16 * p) * heat_spd,
			"damage": (1.0 + 0.40 * p) * heat_dmg,
			"xp": 1.0 + 0.85 * p + 1.25 * pow(p, 1.8),
		}
	var early_dmg_mult: float = 1.0
	var early_ranged_dmg_mult: float = 1.0
	var early_ranged_cd_mult: float = 1.0
	if _run_state != null:
		if _run_state.elapsed_sec < EARLY_STAGE_SOFT_WINDOW_SEC:
			early_dmg_mult = EARLY_STAGE_CONTACT_DMG_MULT
			early_ranged_dmg_mult = EARLY_STAGE_RANGED_DMG_MULT
		if _run_state.elapsed_sec < EARLY_STAGE_SHOOTER_THROTTLE_SEC:
			early_ranged_cd_mult = EARLY_STAGE_RANGED_CD_MULT
	return {
		"hp": (1.0 + 2.50 * p + 9.00 * pow(p, 2.2)) * heat_hp,
		"speed": (1.0 + 0.26 * p) * heat_spd,
		"damage": (1.0 + 0.45 * p) * heat_dmg * early_dmg_mult,
		"ranged_damage": (1.0 + 0.35 * p) * heat_dmg * early_ranged_dmg_mult,
		"ranged_cd_mult": early_ranged_cd_mult,
		"xp": 1.0 + 0.70 * p + 1.15 * pow(p, 1.8),
	}

## 返回精英刷新节点在进度条上的归一化位置（0.0 ~ 1.0）。
func get_elite_progress_markers() -> Array[float]:
	var markers: Array[float] = []
	var denom: float = maxf(run_victory_sec, 1.0)
	for sec: float in _elite_schedule_sec:
		markers.append(clampf(sec / denom, 0.05, 0.95))
	return markers

func is_boss_active() -> bool:
	return _active_boss != null and is_instance_valid(_active_boss) and _active_boss.is_alive()

func is_boss_defeated() -> bool:
	return _boss_defeated_flag

func get_active_boss() -> EnemyBase:
	if is_boss_active():
		return _active_boss
	return null

func get_total_spawned_count() -> int:
	return _total_spawned_count

func get_live_enemy_count() -> int:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return 0
	var count: int = 0
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			count += 1
	return count

## 立即召唤当前关卡对应的终局 Boss（供热键 K 或自动化测试使用）。
func force_spawn_boss() -> EnemyBase:
	if is_boss_active():
		return _active_boss
	_boss_warning_active = false
	_boss_warning_timer = 0.0
	_boss_spawned_flag = true
	_boss_defeated_flag = false
	return _spawn_boss_now()

## 立即在玩家外环召唤 1 只精英 KPI 监工（供赌命祭坛等突发契约事件调用）。
func spawn_elite_now() -> EnemyBase:
	var elite: EnemyBase = spawn_enemy_data(_DATA_ELITE_KPI)
	if elite != null:
		var elapsed_now: float = _run_state.elapsed_sec if _run_state != null else 0.0
		elite_spawned.emit(elite, elapsed_now)
	return elite

## 返回指定波次配置包含的所有敌人 ID 列表（供关卡生态差异化测试断言）。
func get_wave_enemy_ids(wave_index: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	if wave_index < 0 or wave_index >= _waves.size():
		return ids
	var w: WaveData = _waves[wave_index]
	for k: Variant in w.enemy_weights.keys():
		if k is EnemyData:
			ids.append((k as EnemyData).id)
	return ids

## 将距离主角超过 1080px 的普通存活怪平滑重定位到主角移动方向外环 560–680px，防止掉队浪费同屏名额。
func relocate_distant_enemies() -> int:
	if _enemies_container == null or _player == null or not is_instance_valid(_player):
		return 0
	var limit: float = maxf(arena_half_px - ARENA_MARGIN_PX, 120.0)
	var player_pos: Vector2 = _player.global_position
	var has_heading: bool = _player.move_velocity.length_squared() > 25.0
	var base_angle: float = _player.move_velocity.angle() if has_heading else _rng.randf_range(0.0, TAU)
	var relocated: int = 0
	for child: Node in _enemies_container.get_children():
		if not (child is EnemyBase):
			continue
		var enemy: EnemyBase = child as EnemyBase
		if not enemy.is_alive() or enemy.is_boss_enemy:
			continue
		if enemy is EnemyEliteKPI or enemy is EnemyElitePenguin or (enemy.enemy_data != null and enemy.enemy_data.is_elite):
			continue
		if enemy.global_position.distance_to(player_pos) <= SOFT_RELOCATE_DISTANCE_PX:
			continue
		var ang: float = base_angle + _rng.randf_range(-0.95, 0.95) if has_heading else _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(SOFT_RELOCATE_MIN_PX, SOFT_RELOCATE_MAX_PX)
		var target_pos: Vector2 = player_pos + Vector2.from_angle(ang) * dist
		target_pos.x = clampf(target_pos.x, -limit, limit)
		target_pos.y = clampf(target_pos.y, -limit, limit)
		target_pos = StageWallObstacle.find_safe_open_position(target_pos, enemy.get_hit_radius_px() + 14.0, player_pos, limit)
		enemy.global_position = target_pos
		relocated += 1
	return relocated

## 推进一次导演逻辑（实机与自动化测试共用）。
func step_director(combat_delta: float) -> int:
	if not enabled or combat_delta <= 0.0 or _run_state == null or _player == null or _enemies_container == null:
		return 0

	_sync_static_combat_clock()

	if _endless_active:
		return _step_endless_director(combat_delta)

	if _boss_defeated_flag:
		return 0

	var elapsed: float = _run_state.elapsed_sec

	# 1. 进度达标 -> 进入 Boss 降临预警与正式召唤
	if elapsed >= run_victory_sec and not _boss_spawned_flag:
		if not _boss_warning_active:
			_boss_warning_active = true
			_boss_warning_timer = BOSS_WARNING_DURATION_SEC
			var stg_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
			boss_warning_started.emit(String(stg_cfg.get("boss_name", EnemyBossDDL.BOSS_DISPLAY_NAME)))
		else:
			_boss_warning_timer -= combat_delta
			if _boss_warning_timer <= 0.0:
				_boss_warning_active = false
				_boss_spawned_flag = true
				var boss: EnemyBase = _spawn_boss_now()
				return 1 if boss != null else 0
		return 0

	# Boss 存活期间停止常规刷怪（仅保留 Boss P2 召唤的小怪）
	if _boss_spawned_flag:
		return 0

	if elapsed < INITIAL_GRACE_SEC:
		return 0

	_tick_soft_relocate(combat_delta)

	var wave_idx: int = _resolve_wave_index(elapsed)
	if wave_idx != _current_wave_index and wave_idx >= 0:
		_current_wave_index = wave_idx
		wave_changed.emit(wave_idx, get_current_wave_title())

	var spawned_now: int = 0
	var cap: int = get_runtime_max_live_enemies()
	var heat: Dictionary = RunConfig.get_heat_modifiers()

	# 首次突破开局宽限期时，立即在视野外环分 2–3 个小簇刷出 8–10 只基础怪，确保开局 1 秒内即刻开打
	if not _opening_burst_done:
		_opening_burst_done = true
		spawned_now += _spawn_opening_burst(cap)

	var elite_copies: int = 2 if bool(heat.get("double_elites", false)) else 1
	while _next_elite_idx < _elite_schedule_sec.size() and elapsed >= _elite_schedule_sec[_next_elite_idx]:
		_next_elite_idx += 1
		for _copy_i: int in range(elite_copies):
			var elite_data: EnemyData = _select_next_elite_data(false)
			var elite: EnemyBase = spawn_enemy_data(elite_data)
			if elite != null:
				spawned_now += 1
				elite_spawned.emit(elite, elapsed)

	if wave_idx < 0 or wave_idx >= _waves.size():
		return spawned_now
	var wave: WaveData = _waves[wave_idx]

	# 周期性怪潮包（扇形突袭《需求突击队》/ 四面合围《全员围剿阵》）
	_swarm_pack_timer -= combat_delta
	if _swarm_pack_timer <= 0.0:
		_swarm_pack_timer = _get_swarm_pack_interval()
		spawned_now += _trigger_swarm_pack(wave, cap)

	var effective_rate: float = wave.budget_per_sec * float(heat.get("spawn_rate_mult", 1.0))
	_budget_pool = minf(_budget_pool + effective_rate * combat_delta, effective_rate * 4.0)

	var live_count: int = get_live_enemy_count()
	var safety_loops: int = 0
	while live_count < cap and safety_loops < 14:
		safety_loops += 1
		var picked: EnemyData = _pick_weighted_enemy(wave.enemy_weights)
		if picked == null:
			break
		var cost: float = maxf(picked.spawn_cost, 0.5)
		if _budget_pool < cost:
			break
		_budget_pool -= cost
		var enemy: EnemyBase = spawn_enemy_data(picked)
		if enemy != null:
			live_count += 1
			spawned_now += 1
	return spawned_now

## 返回常规小怪对应的 PoolManager 池键名。
static func get_enemy_pool_key(enemy_id: StringName) -> StringName:
	return StringName("enemy_%s" % String(enemy_id))

## 回收全部已注册常规小怪对象池中的活跃实例（用于场景重置、退出树与测试隔离）。
static func release_all_enemy_pools() -> void:
	for k: StringName in _registered_enemy_pool_keys:
		PoolManager.release_all(k)

static func _is_poolable_enemy_data(data: EnemyData) -> bool:
	if data == null or data.scene == null or data.id == &"" or data.is_elite:
		return false
	return not String(data.id).begins_with("boss_")

## 按指定 EnemyData 在主角外环安全位置生成敌人并绑定目标、弹幕容器与动态难度/Heat 倍率（普通小怪优先走 PoolManager 池化复用）。
func spawn_enemy_data(data: EnemyData, explicit_pos: Vector2 = Vector2(INF, INF)) -> EnemyBase:
	if data == null or data.scene == null or _enemies_container == null or _player == null:
		return null
	var enemy: EnemyBase = null
	var from_pool: bool = false
	if _is_poolable_enemy_data(data):
		var pool_key: StringName = get_enemy_pool_key(data.id)
		if not PoolManager.has_pool(pool_key):
			if PoolManager.register_scene_pool(pool_key, data.scene, ENEMY_POOL_MAX_PER_KIND, 0, false):
				if not _registered_enemy_pool_keys.has(pool_key):
					_registered_enemy_pool_keys.append(pool_key)
		var pooled_node: Node = PoolManager.acquire(pool_key, _enemies_container)
		if pooled_node is EnemyBase:
			enemy = pooled_node as EnemyBase
			enemy.reset_for_pool(data)
			from_pool = true
	if enemy == null:
		var inst: Node = data.scene.instantiate()
		if not (inst is EnemyBase):
			inst.queue_free()
			return null
		enemy = inst as EnemyBase
		enemy.enemy_data = data
	var limit: float = maxf(arena_half_px - ARENA_MARGIN_PX, 120.0)
	var wall_margin: float = enemy.get_hit_radius_px() + 14.0
	var pos: Vector2 = explicit_pos
	if is_inf(pos.x) or is_inf(pos.y):
		var found_clear: bool = false
		for _try_i: int in range(8):
			var angle: float = _rng.randf_range(0.0, TAU)
			var dist: float = _rng.randf_range(SPAWN_MIN_RADIUS_PX, SPAWN_MAX_RADIUS_PX)
			var cand: Vector2 = _player.global_position + Vector2.from_angle(angle) * dist
			cand.x = clampf(cand.x, -limit, limit)
			cand.y = clampf(cand.y, -limit, limit)
			pos = cand
			if not StageWallObstacle.is_point_blocked_by_wall(cand, wall_margin):
				found_clear = true
				break
		if not found_clear:
			pos = StageWallObstacle.find_safe_open_position(pos, wall_margin, _player.global_position, limit)
	else:
		pos.x = clampf(pos.x, -limit, limit)
		pos.y = clampf(pos.y, -limit, limit)
		if StageWallObstacle.is_point_blocked_by_wall(pos, enemy.get_hit_radius_px() + 6.0):
			pos = StageWallObstacle.find_safe_open_position(pos, wall_margin, _player.global_position, limit)
	enemy.position = pos
	enemy.set_target(_player)
	if enemy is EnemyDanmakuTurret and _hazards_container != null:
		(enemy as EnemyDanmakuTurret).set_hazards_container(_hazards_container)
	elif enemy is EnemyPptSpinner and _hazards_container != null:
		(enemy as EnemyPptSpinner).set_hazards_container(_hazards_container)
	elif enemy is EnemyEliteKPI and _hazards_container != null:
		(enemy as EnemyEliteKPI).set_hazards_container(_hazards_container)
	elif enemy is EnemyElitePenguin and _hazards_container != null:
		(enemy as EnemyElitePenguin).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossDDL and _hazards_container != null:
		(enemy as EnemyBossDDL).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossAICore and _hazards_container != null:
		(enemy as EnemyBossAICore).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossNailong and _hazards_container != null:
		(enemy as EnemyBossNailong).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossNian and _hazards_container != null:
		(enemy as EnemyBossNian).set_hazards_container(_hazards_container)

	var heat: Dictionary = RunConfig.get_heat_modifiers()
	enemy.projectile_speed_multiplier = float(heat.get("projectile_speed_mult", 1.0))

	if not from_pool:
		_enemies_container.add_child(enemy)
	var is_boss: bool = enemy.is_boss_enemy or (enemy is EnemyBossDDL) or (enemy is EnemyBossAICore) or (enemy is EnemyBossNailong) or (enemy is EnemyBossNian)
	if is_boss:
		var boss_hp_mult: float = float(heat.get("boss_hp_mult", 1.0))
		var boss_cd_mult: float = float(heat.get("boss_cooldown_mult", 1.0))
		if run_victory_sec >= 480.0:
			boss_hp_mult *= STANDARD_10M_BOSS_HP_MULT
		if not is_equal_approx(boss_hp_mult, 1.0):
			enemy.max_hp = maxf(enemy.max_hp * boss_hp_mult, 1.0)
			enemy.current_hp = enemy.max_hp
		enemy.ability_cooldown_multiplier = clampf(boss_cd_mult, 0.35, 1.5)
	else:
		var is_elite: bool = (data != null and data.is_elite) or (enemy is EnemyEliteKPI) or (enemy is EnemyElitePenguin)
		var sc: Dictionary = get_enemy_scaling_for(is_elite)
		enemy.apply_difficulty_scaling(
			float(sc.get("hp", 1.0)),
			float(sc.get("speed", 1.0)),
			float(sc.get("damage", 1.0)),
			float(sc.get("xp", 1.0))
		)
		if not is_elite:
			enemy.ranged_damage_multiplier = maxf(float(sc.get("ranged_damage", float(sc.get("damage", 1.0)))), 0.1)
			enemy.ability_cooldown_multiplier = clampf(float(sc.get("ranged_cd_mult", 1.0)), 0.5, 2.5)
	_total_spawned_count += 1
	return enemy

func _tick_soft_relocate(dt: float) -> void:
	_relocate_timer -= dt
	if _relocate_timer <= 0.0:
		_relocate_timer = SOFT_RELOCATE_INTERVAL_SEC
		relocate_distant_enemies()

func _get_swarm_pack_interval() -> float:
	return SWARM_PACK_INTERVAL_QUICK_SEC if run_victory_sec <= 240.0 else SWARM_PACK_INTERVAL_STD_SEC

func _spawn_opening_burst(cap: int) -> int:
	var live: int = get_live_enemy_count()
	var available: int = maxi(cap - live, 0)
	if available <= 0 or _player == null:
		return 0
	var count: int = mini(_rng.randi_range(8, 10), available)
	var cluster_count: int = _rng.randi_range(2, 3)
	var base_ang: float = _rng.randf_range(0.0, TAU)
	var spawned: int = 0
	for i: int in range(count):
		var cluster_idx: int = i % cluster_count
		var cluster_ang: float = base_ang + (TAU * float(cluster_idx) / float(cluster_count))
		var ang: float = cluster_ang + _rng.randf_range(-0.18, 0.18)
		var dist: float = _rng.randf_range(SPAWN_MIN_RADIUS_PX, SPAWN_MIN_RADIUS_PX + 110.0)
		var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
		var data: EnemyData = _DATA_WARRIOR if (i % 4 == 3) else _DATA_SLIME
		if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
			# 第二关开局以 404 弹窗与近战为主，严格控制前 30s 远程射手数量避免开局弹幕糊脸
			if i == 2:
				data = _DATA_TURRET
			elif i == 6:
				data = _DATA_LASER
			elif i % 3 == 0:
				data = _DATA_WARRIOR
			else:
				data = _DATA_POPUP
		elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			if i == 5:
				data = _DATA_PPT
			elif i % 3 == 1:
				data = _DATA_WARRIOR
			else:
				data = _DATA_SLIME
		if spawn_enemy_data(data, pos) != null:
			spawned += 1
	return spawned

func _trigger_swarm_pack(wave: WaveData, cap: int) -> int:
	var live: int = get_live_enemy_count()
	var available: int = maxi(cap - live, 0)
	if available <= 0 or _player == null:
		return 0
	var use_fan: bool = (_swarm_pack_index % 2 == 0)
	_swarm_pack_index += 1
	var title: String = "需求突击队" if use_fan else "全员围剿阵"
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		title = "红围巾拜年团" if use_fan else "守岁围剿阵"
	var desired: int = _rng.randi_range(10, 15) if use_fan else _rng.randi_range(12, 18)
	var count: int = mini(desired, available)
	var main_ang: float = _rng.randf_range(0.0, TAU)
	var fan_half: float = deg_to_rad(28.0)
	var spawned: int = 0
	for i: int in range(count):
		var pos: Vector2 = Vector2.ZERO
		if use_fan:
			var ratio: float = (float(i) / float(maxi(count - 1, 1))) * 2.0 - 1.0
			var ang: float = main_ang + ratio * fan_half + _rng.randf_range(-0.06, 0.06)
			var dist: float = _rng.randf_range(510.0, 640.0)
			pos = _player.global_position + Vector2.from_angle(ang) * dist
		else:
			var ang: float = (TAU * float(i) / float(maxi(count, 1))) + _rng.randf_range(-0.08, 0.08)
			pos = _player.global_position + Vector2.from_angle(ang) * 540.0
		var picked: EnemyData = _pick_weighted_enemy(wave.enemy_weights)
		if picked == null:
			picked = _DATA_SLIME
		if spawn_enemy_data(picked, pos) != null:
			spawned += 1
	if spawned > 0:
		swarm_wave_triggered.emit(title, spawned)
	return spawned

func _step_endless_director(combat_delta: float) -> int:
	_endless_elapsed_sec += combat_delta
	_tick_soft_relocate(combat_delta)
	var new_tier: int = 1 + int(floorf(_endless_elapsed_sec / ENDLESS_TIER_INTERVAL_SEC))
	if new_tier > _endless_minute_tier:
		_endless_minute_tier = new_tier
		endless_tier_changed.emit(_endless_minute_tier, get_endless_hp_multiplier())

	var spawned_now: int = 0
	var heat: Dictionary = RunConfig.get_heat_modifiers()
	var cap: int = get_runtime_max_live_enemies()
	var elite_copies: int = 2 if bool(heat.get("double_elites", false)) else 1
	_endless_elite_timer -= combat_delta
	if _endless_elite_timer <= 0.0:
		_endless_elite_timer = ENDLESS_ELITE_INTERVAL_SEC
		for _copy_i: int in range(elite_copies):
			var elite_data: EnemyData = _select_next_elite_data(true)
			var elite: EnemyBase = spawn_enemy_data(elite_data)
			if elite != null:
				spawned_now += 1
				elite_spawned.emit(elite, _run_state.elapsed_sec)

	if _waves.is_empty():
		return spawned_now
	var top_wave: WaveData = _waves[_waves.size() - 1]

	_swarm_pack_timer -= combat_delta
	if _swarm_pack_timer <= 0.0:
		_swarm_pack_timer = _get_swarm_pack_interval()
		spawned_now += _trigger_swarm_pack(top_wave, cap)

	var scaled_rate: float = top_wave.budget_per_sec * get_endless_budget_multiplier() * float(heat.get("spawn_rate_mult", 1.0))
	_budget_pool = minf(_budget_pool + scaled_rate * combat_delta, scaled_rate * 4.0)

	var live_count: int = get_live_enemy_count()
	var safety_loops: int = 0
	while live_count < cap and safety_loops < 14:
		safety_loops += 1
		var picked: EnemyData = _pick_weighted_enemy(top_wave.enemy_weights)
		if picked == null:
			break
		var cost: float = maxf(picked.spawn_cost, 0.5)
		if _budget_pool < cost:
			break
		_budget_pool -= cost
		var enemy: EnemyBase = spawn_enemy_data(picked)
		if enemy != null:
			live_count += 1
			spawned_now += 1
	return spawned_now

## 按当前关卡与轮换计数选择下一次精英怪配置：一关以 KPI 监工为主，二/三关与无尽模式轮换刷新高雅企鹅与 KPI 监工。
func _select_next_elite_data(is_endless: bool) -> EnemyData:
	var idx: int = _elite_rotation_count
	_elite_rotation_count += 1
	if not is_endless and RunConfig.selected_stage == RunConfig.StageId.STAGE1_CYBER_OFFICE:
		return _DATA_ELITE_KPI
	return _DATA_ELITE_PENGUIN if (idx % 2 == 0) else _DATA_ELITE_KPI

## 立即在主角视野外环生成一名精英怪《高雅企鹅 · 视察官》（供调试与自动化测试使用）。
func spawn_elite_penguin(explicit_pos: Vector2 = Vector2(INF, INF)) -> EnemyElitePenguin:
	var spawned: EnemyBase = spawn_enemy_data(_DATA_ELITE_PENGUIN, explicit_pos)
	if spawned is EnemyElitePenguin:
		var elapsed: float = _run_state.elapsed_sec if _run_state != null else 0.0
		elite_spawned.emit(spawned, elapsed)
		return spawned as EnemyElitePenguin
	return null

func _spawn_boss_now() -> EnemyBase:
	var target_boss_data: EnemyData = _DATA_BOSS_NAILONG
	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		target_boss_data = _DATA_BOSS_AI_CORE
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		target_boss_data = _DATA_BOSS_NIAN
	var spawned: EnemyBase = spawn_enemy_data(target_boss_data)
	if spawned == null:
		return null
	_active_boss = spawned
	if spawned is EnemyBossDDL:
		var b1: EnemyBossDDL = spawned as EnemyBossDDL
		if not b1.summon_requested.is_connected(_on_boss_summon_requested):
			b1.summon_requested.connect(_on_boss_summon_requested)
	elif spawned is EnemyBossAICore:
		var b2: EnemyBossAICore = spawned as EnemyBossAICore
		if not b2.summon_requested.is_connected(_on_boss_summon_requested):
			b2.summon_requested.connect(_on_boss_summon_requested)
	elif spawned is EnemyBossNailong:
		var b3: EnemyBossNailong = spawned as EnemyBossNailong
		if not b3.summon_requested.is_connected(_on_boss_summon_requested):
			b3.summon_requested.connect(_on_boss_summon_requested)
	elif spawned is EnemyBossNian:
		var b4: EnemyBossNian = spawned as EnemyBossNian
		if not b4.summon_requested.is_connected(_on_boss_summon_requested):
			b4.summon_requested.connect(_on_boss_summon_requested)
	boss_spawned.emit(spawned)
	return spawned

func _on_boss_summon_requested(world_pos: Vector2, count: int) -> void:
	if _enemies_container == null or not is_instance_valid(_enemies_container) or _player == null or not is_instance_valid(_player):
		return
	var live: int = get_live_enemy_count()
	var cap: int = get_runtime_max_live_enemies()
	var limit: float = maxf(arena_half_px - ARENA_MARGIN_PX, 120.0)
	var is_ai_core: bool = _active_boss is EnemyBossAICore
	for i: int in range(count):
		if live >= cap:
			break
		var data: EnemyData = _DATA_POPUP if is_ai_core else (_DATA_WARRIOR if (i % 2 == 0) else _DATA_SLIME)
		var ang: float = (TAU * float(i) / float(maxi(count, 1))) + _rng.randf_range(-0.2, 0.2)
		var p: Vector2 = world_pos + Vector2.from_angle(ang) * 120.0
		p.x = clampf(p.x, -limit, limit)
		p.y = clampf(p.y, -limit, limit)
		p = StageWallObstacle.find_safe_open_position(p, 34.0, world_pos, limit)
		var minion: EnemyBase = spawn_enemy_data(data, p)
		if minion != null:
			live += 1

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, _world_pos: Vector2) -> void:
	if enemy == _active_boss and not _boss_defeated_flag:
		var defeated_boss: EnemyBase = _active_boss
		_active_boss = null
		_boss_defeated_flag = true
		boss_defeated.emit(defeated_boss)
		if not _victory_emitted:
			_victory_emitted = true
			run_timer_completed.emit()

func _build_scaled_waves(total_sec: float) -> void:
	_waves.clear()
	_wave_titles.clear()
	_elite_schedule_sec.clear()

	var t1: float = total_sec * 0.20
	var t2: float = total_sec * 0.45
	var t3: float = total_sec * 0.72
	var pace_boost: float = 1.25 if total_sec <= 240.0 else 1.0

	if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM:
		# 第二关《霓虹服务器机房》专属科技生态：前期以 404 弹窗为主，温和引入炮台与激光无人机（避免开局弹幕秒杀脆皮）
		var s2_w0: WaveData = WaveData.new()
		s2_w0.start_sec = 0.0
		s2_w0.end_sec = t1
		s2_w0.budget_per_sec = 4.6 * pace_boost
		s2_w0.enemy_weights = {_DATA_POPUP: 56.0, _DATA_WARRIOR: 18.0, _DATA_TURRET: 16.0, _DATA_LASER: 10.0}
		_waves.append(s2_w0)
		_wave_titles.append("Wave 1 · 机房入侵警报")

		var s2_w1: WaveData = WaveData.new()
		s2_w1.start_sec = t1
		s2_w1.end_sec = t2
		s2_w1.budget_per_sec = 7.0 * pace_boost
		s2_w1.enemy_weights = {_DATA_LASER: 32.0, _DATA_POPUP: 28.0, _DATA_TURRET: 24.0, _DATA_VORTEX: 16.0}
		_waves.append(s2_w1)
		_wave_titles.append("Wave 2 · 防火墙激光网")

		var s2_w2: WaveData = WaveData.new()
		s2_w2.start_sec = t2
		s2_w2.end_sec = t3
		s2_w2.budget_per_sec = 9.6 * pace_boost
		s2_w2.enemy_weights = {
			_DATA_LASER: 24.0,
			_DATA_VORTEX: 24.0,
			_DATA_POPUP: 22.0,
			_DATA_TURRET: 18.0,
			_DATA_WARRIOR: 12.0,
		}
		_waves.append(s2_w2)
		_wave_titles.append("Wave 3 · 算力过载漩涡")

		var s2_w3: WaveData = WaveData.new()
		s2_w3.start_sec = t3
		s2_w3.end_sec = total_sec
		s2_w3.budget_per_sec = 13.0 * pace_boost
		s2_w3.enemy_weights = {
			_DATA_LASER: 20.0,
			_DATA_VORTEX: 20.0,
			_DATA_POPUP: 20.0,
			_DATA_TURRET: 16.0,
			_DATA_PPT: 12.0,
			_DATA_WARRIOR: 12.0,
		}
		_waves.append(s2_w3)
		_wave_titles.append("Wave 4 · 月半猫降临前夜")
	elif RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		# 第三关《赛博春节不夜城》专属红围巾年节怪潮生态，终局迎战《圆头耄耋 · 哈气猫爹》
		var ny_w0: WaveData = WaveData.new()
		ny_w0.start_sec = 0.0
		ny_w0.end_sec = t1
		ny_w0.budget_per_sec = 4.6 * pace_boost
		ny_w0.enemy_weights = {_DATA_SLIME: 48.0, _DATA_WARRIOR: 32.0, _DATA_PPT: 20.0}
		_waves.append(ny_w0)
		_wave_titles.append("Wave 1 · 庙会守岁潮")

		var ny_w1: WaveData = WaveData.new()
		ny_w1.start_sec = t1
		ny_w1.end_sec = t2
		ny_w1.budget_per_sec = 7.2 * pace_boost
		ny_w1.enemy_weights = {_DATA_PPT: 28.0, _DATA_WARRIOR: 26.0, _DATA_TURRET: 24.0, _DATA_POPUP: 22.0}
		_waves.append(ny_w1)
		_wave_titles.append("Wave 2 · 爆竹画饼团")

		var ny_w2: WaveData = WaveData.new()
		ny_w2.start_sec = t2
		ny_w2.end_sec = t3
		ny_w2.budget_per_sec = 9.8 * pace_boost
		ny_w2.enemy_weights = {
			_DATA_PPT: 22.0,
			_DATA_POPUP: 22.0,
			_DATA_TURRET: 18.0,
			_DATA_VORTEX: 20.0,
			_DATA_LASER: 18.0,
		}
		_waves.append(ny_w2)
		_wave_titles.append("Wave 3 · 跨年烟花夜")

		var ny_w3: WaveData = WaveData.new()
		ny_w3.start_sec = t3
		ny_w3.end_sec = total_sec
		ny_w3.budget_per_sec = 13.4 * pace_boost
		ny_w3.enemy_weights = {
			_DATA_SLIME: 12.0,
			_DATA_WARRIOR: 16.0,
			_DATA_TURRET: 15.0,
			_DATA_POPUP: 16.0,
			_DATA_PPT: 15.0,
			_DATA_LASER: 13.0,
			_DATA_VORTEX: 13.0,
		}
		_waves.append(ny_w3)
		_wave_titles.append("Wave 4 · 圆头耄耋炸毛前夜")
	else:
		# 第一关《赛博写字楼》：循序渐进的写字楼怪潮，终局迎战《暴走奶龙 · 摸鱼大帝》
		var w0: WaveData = WaveData.new()
		w0.start_sec = 0.0
		w0.end_sec = t1
		w0.budget_per_sec = 4.2 * pace_boost
		w0.enemy_weights = {_DATA_SLIME: 72.0, _DATA_WARRIOR: 28.0}
		_waves.append(w0)
		_wave_titles.append("Wave 1 · 摸鱼热身")

		var w1: WaveData = WaveData.new()
		w1.start_sec = t1
		w1.end_sec = t2
		w1.budget_per_sec = 6.5 * pace_boost
		w1.enemy_weights = {_DATA_SLIME: 32.0, _DATA_WARRIOR: 24.0, _DATA_TURRET: 24.0, _DATA_PPT: 20.0}
		_waves.append(w1)
		_wave_titles.append("Wave 2 · 弹幕喷涌")

		var w2: WaveData = WaveData.new()
		w2.start_sec = t2
		w2.end_sec = t3
		w2.budget_per_sec = 9.0 * pace_boost
		w2.enemy_weights = {
			_DATA_SLIME: 18.0,
			_DATA_WARRIOR: 18.0,
			_DATA_TURRET: 18.0,
			_DATA_POPUP: 18.0,
			_DATA_PPT: 14.0,
			_DATA_LASER: 14.0,
		}
		_waves.append(w2)
		_wave_titles.append("Wave 3 · 404 弹窗潮")

		var w3: WaveData = WaveData.new()
		w3.start_sec = t3
		w3.end_sec = total_sec
		w3.budget_per_sec = 12.5 * pace_boost
		w3.enemy_weights = {
			_DATA_SLIME: 14.0,
			_DATA_WARRIOR: 15.0,
			_DATA_TURRET: 14.0,
			_DATA_POPUP: 15.0,
			_DATA_PPT: 14.0,
			_DATA_LASER: 14.0,
			_DATA_VORTEX: 14.0,
		}
		_waves.append(w3)
		_wave_titles.append("Wave 4 · 奶龙暴走终局冲刺")

	if total_sec <= 240.0:
		_elite_schedule_sec = [total_sec * 0.30, total_sec * 0.68]
	else:
		_elite_schedule_sec = [total_sec * 0.18, total_sec * 0.38, total_sec * 0.58, total_sec * 0.80]

func _resolve_wave_index(elapsed: float) -> int:
	for i: int in range(_waves.size()):
		var w: WaveData = _waves[i]
		if elapsed >= w.start_sec and elapsed < w.end_sec:
			return i
	return _waves.size() - 1 if not _waves.is_empty() else -1

func _count_live_ranged_shooters() -> int:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return 0
	var count: int = 0
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			if child is EnemyDanmakuTurret or child is EnemyPptSpinner or child is EnemyLaserDrone:
				count += 1
	return count

func _pick_weighted_enemy(weights: Dictionary) -> EnemyData:
	var early_throttle: bool = (
		not _endless_active
		and _run_state != null
		and _run_state.elapsed_sec < EARLY_STAGE_SHOOTER_THROTTLE_SEC
	)
	var shooter_cap_hit: bool = early_throttle and _count_live_ranged_shooters() >= EARLY_SHOOTER_MAX_LIVE_30S
	var total: float = 0.0
	var adjusted: Dictionary = {}
	for k: Variant in weights.keys():
		if k is EnemyData:
			var ed: EnemyData = k as EnemyData
			var w: float = maxf(float(weights[k]), 0.0)
			if early_throttle and is_ranged_shooter_data(ed):
				w = 0.0 if shooter_cap_hit else (w * EARLY_SHOOTER_WEIGHT_MULT_30S)
			adjusted[ed] = w
			total += w
	if total <= 0.0:
		for k2: Variant in weights.keys():
			if k2 is EnemyData:
				var w2: float = maxf(float(weights[k2]), 0.0)
				adjusted[k2 as EnemyData] = w2
				total += w2
	if total <= 0.0:
		return null
	var roll: float = _rng.randf_range(0.0, total)
	var acc: float = 0.0
	for k3: Variant in adjusted.keys():
		acc += float(adjusted[k3])
		if roll <= acc:
			return k3 as EnemyData
	return null

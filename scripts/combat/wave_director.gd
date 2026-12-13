class_name WaveDirector
extends Node
## 关卡进度与波次刷怪导演（按 RunConfig 支持 3 分钟极速局 / 10 分钟标准局、定时精英、进度满 100% 召唤终局 Boss、击杀 Boss 通关）。

const DEFAULT_MAX_LIVE_ENEMIES: int = 75
const DEFAULT_RUN_VICTORY_SEC: float = 600.0
const INITIAL_GRACE_SEC: float = 2.0
const BOSS_WARNING_DURATION_SEC: float = 1.50
const SPAWN_MIN_RADIUS_PX: float = 520.0
const SPAWN_MAX_RADIUS_PX: float = 700.0
const ARENA_MARGIN_PX: float = 80.0
const ENDLESS_TIER_INTERVAL_SEC: float = 60.0
const ENDLESS_ELITE_INTERVAL_SEC: float = 45.0
const ENDLESS_BASE_HP_MULT: float = 2.35
const ENDLESS_HP_STEP_PER_MIN: float = 0.30
const ENDLESS_DAMAGE_STEP_PER_MIN: float = 0.12
const ENDLESS_SPEED_CAP_MULT: float = 1.35
const ENDLESS_BASE_BUDGET_MULT: float = 1.15
const ENDLESS_BUDGET_STEP_PER_MIN: float = 0.22
const ENDLESS_BASE_GOLD_MULT: float = 1.15
const ENDLESS_GOLD_STEP_PER_MIN: float = 0.20

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _DATA_TURRET: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _DATA_POPUP: EnemyData = preload("res://data/enemies/res_enemy_popup_bomber.tres")
const _DATA_ELITE_KPI: EnemyData = preload("res://data/enemies/res_enemy_elite_kpi.tres")
const _DATA_BOSS_DDL: EnemyData = preload("res://data/enemies/res_enemy_boss_ddl.tres")
const _DATA_BOSS_AI_CORE: EnemyData = preload("res://data/enemies/res_enemy_boss_ai_core.tres")

signal wave_changed(wave_index: int, wave_title: String)
signal elite_spawned(enemy: EnemyBase, elapsed_sec: float)
signal boss_warning_started(boss_name: String)
signal boss_spawned(boss: EnemyBase)
signal boss_defeated(boss: EnemyBase)
signal run_timer_completed()
signal endless_started()
signal endless_tier_changed(minute_index: int, scale_mult: float)

## 是否启用自动波次刷怪（支持灰盒场按 V 随时开关）。
@export var enabled: bool = true
## 同屏存活敌人硬上限，防止高密刷怪拖垮帧率。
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
var _current_wave_index: int = -1
var _budget_pool: float = 0.0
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
	configure_stage_duration(RunConfig.get_boss_spawn_sec())

## 按指定 Boss 降临总时长（秒）按比例生成 4 个阶段波次与精英刷新节点。
func configure_stage_duration(duration_sec: float) -> void:
	run_victory_sec = maxf(duration_sec, 30.0)
	_build_scaled_waves(run_victory_sec)

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func reset() -> void:
	configure_stage_duration(RunConfig.get_boss_spawn_sec())
	_next_elite_idx = 0
	_current_wave_index = -1
	_budget_pool = 0.0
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
	_boss_defeated_flag = false
	_boss_spawned_flag = false
	_boss_warning_active = false
	_boss_warning_timer = 0.0
	_active_boss = null
	_endless_elapsed_sec = 0.0
	_endless_minute_tier = 1
	_endless_elite_timer = ENDLESS_ELITE_INTERVAL_SEC
	_budget_pool = 6.0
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
	return ENDLESS_BASE_HP_MULT + ENDLESS_HP_STEP_PER_MIN * float(maxi(_endless_minute_tier - 1, 0))

func get_endless_budget_multiplier() -> float:
	if not _endless_active:
		return 1.0
	return ENDLESS_BASE_BUDGET_MULT + ENDLESS_BUDGET_STEP_PER_MIN * float(maxi(_endless_minute_tier - 1, 0))

func get_endless_gold_multiplier() -> float:
	if not _endless_active:
		return 1.0
	return ENDLESS_BASE_GOLD_MULT + ENDLESS_GOLD_STEP_PER_MIN * float(maxi(_endless_minute_tier - 1, 0))

## 返回当前敌军综合威胁倍率（常规阶段按关卡进度 1.0 -> 2.35 平滑成长，无尽模式每分钟继续叠加 +30%）。
func get_enemy_threat_multiplier() -> float:
	if _endless_active:
		return get_endless_hp_multiplier()
	var p: float = clampf(get_stage_progress(), 0.0, 1.0)
	return 1.0 + 1.35 * pow(p, 1.3)

## 返回供顶部 HUD 展示的离散威胁等级（Lv.1 起步，每 +0.25x 提升一级）。
func get_enemy_threat_level() -> int:
	var mult: float = get_enemy_threat_multiplier()
	return 1 + int(floorf(maxf(mult - 1.0, 0.0) / 0.25))

## 计算普通怪 / 精英怪在当前进度或无尽分钟下的四维动态难度成长倍率。
func get_enemy_scaling_for(is_elite: bool) -> Dictionary:
	if _endless_active:
		var extra_min: float = float(maxi(_endless_minute_tier - 1, 0))
		if is_elite:
			return {
				"hp": 1.90 + ENDLESS_HP_STEP_PER_MIN * extra_min,
				"speed": minf(1.12 + 0.04 * extra_min, ENDLESS_SPEED_CAP_MULT),
				"damage": 1.40 + ENDLESS_DAMAGE_STEP_PER_MIN * extra_min,
				"xp": 1.40 + 0.15 * extra_min,
			}
		return {
			"hp": ENDLESS_BASE_HP_MULT + ENDLESS_HP_STEP_PER_MIN * extra_min,
			"speed": minf(1.22 + 0.04 * extra_min, ENDLESS_SPEED_CAP_MULT),
			"damage": 1.55 + ENDLESS_DAMAGE_STEP_PER_MIN * extra_min,
			"xp": 1.40 + 0.15 * extra_min,
		}
	var p: float = clampf(get_stage_progress(), 0.0, 1.0)
	if is_elite:
		return {
			"hp": 1.0 + 0.90 * p,
			"speed": 1.0 + 0.12 * p,
			"damage": 1.0 + 0.40 * p,
			"xp": 1.0 + 0.40 * p,
		}
	return {
		"hp": 1.0 + 1.35 * pow(p, 1.3),
		"speed": 1.0 + 0.22 * p,
		"damage": 1.0 + 0.55 * p,
		"xp": 1.0 + 0.40 * p,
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

## 立即召唤当前关卡对应的终局 Boss（一关 DDL 裁决机 / 二关 AI 降本增效核心；供热键 K 或自动化测试使用）。
func force_spawn_boss() -> EnemyBase:
	if is_boss_active():
		return _active_boss
	_boss_warning_active = false
	_boss_warning_timer = 0.0
	_boss_spawned_flag = true
	_boss_defeated_flag = false
	return _spawn_boss_now()

## 推进一次导演逻辑（实机与自动化测试共用）。
func step_director(combat_delta: float) -> int:
	if not enabled or combat_delta <= 0.0 or _run_state == null or _player == null or _enemies_container == null:
		return 0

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

	var wave_idx: int = _resolve_wave_index(elapsed)
	if wave_idx != _current_wave_index and wave_idx >= 0:
		_current_wave_index = wave_idx
		wave_changed.emit(wave_idx, get_current_wave_title())

	var spawned_now: int = 0

	while _next_elite_idx < _elite_schedule_sec.size() and elapsed >= _elite_schedule_sec[_next_elite_idx]:
		_next_elite_idx += 1
		var elite: EnemyBase = spawn_enemy_data(_DATA_ELITE_KPI)
		if elite != null:
			spawned_now += 1
			elite_spawned.emit(elite, elapsed)

	if wave_idx < 0 or wave_idx >= _waves.size():
		return spawned_now
	var wave: WaveData = _waves[wave_idx]
	_budget_pool = minf(_budget_pool + wave.budget_per_sec * combat_delta, wave.budget_per_sec * 4.0)

	var live_count: int = get_live_enemy_count()
	var safety_loops: int = 0
	while live_count < max_live_enemies and safety_loops < 6:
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

## 按指定 EnemyData 在主角外环安全位置生成敌人并绑定目标与弹幕容器。
func spawn_enemy_data(data: EnemyData) -> EnemyBase:
	if data == null or data.scene == null or _enemies_container == null or _player == null:
		return null
	var inst: Node = data.scene.instantiate()
	if not (inst is EnemyBase):
		inst.queue_free()
		return null
	var enemy: EnemyBase = inst as EnemyBase
	enemy.enemy_data = data
	var limit: float = maxf(arena_half_px - ARENA_MARGIN_PX, 120.0)
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(SPAWN_MIN_RADIUS_PX, SPAWN_MAX_RADIUS_PX)
	var pos: Vector2 = _player.global_position + Vector2.from_angle(angle) * dist
	pos.x = clampf(pos.x, -limit, limit)
	pos.y = clampf(pos.y, -limit, limit)
	enemy.position = pos
	enemy.set_target(_player)
	if enemy is EnemyDanmakuTurret and _hazards_container != null:
		(enemy as EnemyDanmakuTurret).set_hazards_container(_hazards_container)
	elif enemy is EnemyEliteKPI and _hazards_container != null:
		(enemy as EnemyEliteKPI).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossDDL and _hazards_container != null:
		(enemy as EnemyBossDDL).set_hazards_container(_hazards_container)
	elif enemy is EnemyBossAICore and _hazards_container != null:
		(enemy as EnemyBossAICore).set_hazards_container(_hazards_container)
	_enemies_container.add_child(enemy)
	var is_boss: bool = enemy.is_boss_enemy or (enemy is EnemyBossDDL) or (enemy is EnemyBossAICore)
	if not is_boss:
		var is_elite: bool = (data != null and data.is_elite) or (enemy is EnemyEliteKPI)
		var sc: Dictionary = get_enemy_scaling_for(is_elite)
		enemy.apply_difficulty_scaling(
			float(sc.get("hp", 1.0)),
			float(sc.get("speed", 1.0)),
			float(sc.get("damage", 1.0)),
			float(sc.get("xp", 1.0))
		)
	_total_spawned_count += 1
	return enemy

func _step_endless_director(combat_delta: float) -> int:
	_endless_elapsed_sec += combat_delta
	var new_tier: int = 1 + int(floorf(_endless_elapsed_sec / ENDLESS_TIER_INTERVAL_SEC))
	if new_tier > _endless_minute_tier:
		_endless_minute_tier = new_tier
		endless_tier_changed.emit(_endless_minute_tier, get_endless_hp_multiplier())

	var spawned_now: int = 0
	_endless_elite_timer -= combat_delta
	if _endless_elite_timer <= 0.0:
		_endless_elite_timer = ENDLESS_ELITE_INTERVAL_SEC
		var elite: EnemyBase = spawn_enemy_data(_DATA_ELITE_KPI)
		if elite != null:
			spawned_now += 1
			elite_spawned.emit(elite, _run_state.elapsed_sec)

	if _waves.is_empty():
		return spawned_now
	var top_wave: WaveData = _waves[_waves.size() - 1]
	var scaled_rate: float = top_wave.budget_per_sec * get_endless_budget_multiplier()
	_budget_pool = minf(_budget_pool + scaled_rate * combat_delta, scaled_rate * 4.0)

	var live_count: int = get_live_enemy_count()
	var safety_loops: int = 0
	while live_count < max_live_enemies and safety_loops < 6:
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

func _spawn_boss_now() -> EnemyBase:
	var target_boss_data: EnemyData = _DATA_BOSS_AI_CORE if RunConfig.selected_stage == RunConfig.StageId.STAGE2_SERVER_ROOM else _DATA_BOSS_DDL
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
	boss_spawned.emit(spawned)
	return spawned

func _on_boss_summon_requested(world_pos: Vector2, count: int) -> void:
	if _enemies_container == null or _player == null:
		return
	var live: int = get_live_enemy_count()
	var limit: float = maxf(arena_half_px - ARENA_MARGIN_PX, 120.0)
	var is_ai_core: bool = _active_boss is EnemyBossAICore
	for i: int in range(count):
		if live >= max_live_enemies:
			break
		var data: EnemyData = _DATA_POPUP if is_ai_core else (_DATA_WARRIOR if (i % 2 == 0) else _DATA_SLIME)
		var minion: EnemyBase = spawn_enemy_data(data)
		if minion != null:
			var ang: float = (TAU * float(i) / float(maxi(count, 1))) + _rng.randf_range(-0.2, 0.2)
			var p: Vector2 = world_pos + Vector2.from_angle(ang) * 120.0
			p.x = clampf(p.x, -limit, limit)
			p.y = clampf(p.y, -limit, limit)
			minion.position = p
			live += 1

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, _world_pos: Vector2) -> void:
	if enemy == _active_boss and not _boss_defeated_flag:
		var defeated_boss: EnemyBase = _active_boss
		_boss_defeated_flag = true
		_active_boss = null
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

	var w0: WaveData = WaveData.new()
	w0.start_sec = 0.0
	w0.end_sec = t1
	w0.budget_per_sec = 1.5 * pace_boost
	w0.enemy_weights = {_DATA_SLIME: 75.0, _DATA_WARRIOR: 25.0}
	_waves.append(w0)
	_wave_titles.append("Wave 1 · 摸鱼热身")

	var w1: WaveData = WaveData.new()
	w1.start_sec = t1
	w1.end_sec = t2
	w1.budget_per_sec = 2.2 * pace_boost
	w1.enemy_weights = {_DATA_SLIME: 40.0, _DATA_WARRIOR: 30.0, _DATA_TURRET: 30.0}
	_waves.append(w1)
	_wave_titles.append("Wave 2 · 弹幕喷涌")

	var w2: WaveData = WaveData.new()
	w2.start_sec = t2
	w2.end_sec = t3
	w2.budget_per_sec = 3.0 * pace_boost
	w2.enemy_weights = {_DATA_SLIME: 25.0, _DATA_WARRIOR: 25.0, _DATA_TURRET: 25.0, _DATA_POPUP: 25.0}
	_waves.append(w2)
	_wave_titles.append("Wave 3 · 404 弹窗潮")

	var w3: WaveData = WaveData.new()
	w3.start_sec = t3
	w3.end_sec = total_sec
	w3.budget_per_sec = 3.8 * pace_boost
	w3.enemy_weights = {_DATA_SLIME: 22.0, _DATA_WARRIOR: 26.0, _DATA_TURRET: 26.0, _DATA_POPUP: 26.0}
	_waves.append(w3)
	_wave_titles.append("Wave 4 · 需求暴走冲刺")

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

func _pick_weighted_enemy(weights: Dictionary) -> EnemyData:
	var total: float = 0.0
	for k: Variant in weights.keys():
		if k is EnemyData:
			total += maxf(float(weights[k]), 0.0)
	if total <= 0.0:
		return null
	var roll: float = _rng.randf_range(0.0, total)
	var acc: float = 0.0
	for k: Variant in weights.keys():
		if k is EnemyData:
			acc += maxf(float(weights[k]), 0.0)
			if roll <= acc:
				return k as EnemyData
	return null

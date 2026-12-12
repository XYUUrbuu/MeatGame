class_name WaveDirector
extends Node
## 波次刷怪导演（按 RunState.elapsed_sec 驱动 00:00–12:00 预算刷怪、定时精英怪与同屏硬上限控制）。

const DEFAULT_MAX_LIVE_ENEMIES: int = 75
const DEFAULT_RUN_VICTORY_SEC: float = 720.0
const INITIAL_GRACE_SEC: float = 2.0
const SPAWN_MIN_RADIUS_PX: float = 520.0
const SPAWN_MAX_RADIUS_PX: float = 700.0
const ARENA_MARGIN_PX: float = 80.0

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _DATA_TURRET: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _DATA_POPUP: EnemyData = preload("res://data/enemies/res_enemy_popup_bomber.tres")
const _DATA_ELITE_KPI: EnemyData = preload("res://data/enemies/res_enemy_elite_kpi.tres")

signal wave_changed(wave_index: int, wave_title: String)
signal elite_spawned(enemy: EnemyBase, elapsed_sec: float)
signal run_timer_completed()

## 是否启用自动波次刷怪（支持灰盒场按 V 随时开关）。
@export var enabled: bool = true
## 同屏存活敌人硬上限，防止高密刷怪拖垮帧率。
@export var max_live_enemies: int = DEFAULT_MAX_LIVE_ENEMIES
## 标准试玩波次目标生存时长（秒，默认 12 分钟 = 720s）。
@export var run_victory_sec: float = DEFAULT_RUN_VICTORY_SEC
## 竞技场半宽/半高（px），用于安全裁剪刷怪坐标。
@export var arena_half_px: float = 1400.0

var _player: PlayerController = null
var _run_state: RunState = null
var _enemies_container: Node2D = null
var _hazards_container: Node2D = null
var _waves: Array[WaveData] = []
var _wave_titles: Array[String] = []
var _elite_schedule_sec: Array[float] = [90.0, 210.0, 360.0, 540.0, 660.0]
var _next_elite_idx: int = 0
var _current_wave_index: int = -1
var _budget_pool: float = 0.0
var _victory_emitted: bool = false
var _total_spawned_count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_build_default_waves()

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

## 绑定玩家、单局状态与敌人/弹幕父容器。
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
	if _waves.is_empty():
		_build_default_waves()

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func reset() -> void:
	_next_elite_idx = 0
	_current_wave_index = -1
	_budget_pool = 0.0
	_victory_emitted = false
	_total_spawned_count = 0

func get_current_wave_index() -> int:
	return _current_wave_index

func get_current_wave_title() -> String:
	if _current_wave_index >= 0 and _current_wave_index < _wave_titles.size():
		return _wave_titles[_current_wave_index]
	return "待机"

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

## 推进一次导演逻辑（实机与自动化测试共用）。
func step_director(combat_delta: float) -> int:
	if not enabled or combat_delta <= 0.0 or _run_state == null or _player == null or _enemies_container == null:
		return 0
	var elapsed: float = _run_state.elapsed_sec
	if elapsed >= run_victory_sec and not _victory_emitted:
		_victory_emitted = true
		run_timer_completed.emit()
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
	_enemies_container.add_child(enemy)
	_total_spawned_count += 1
	return enemy

func _build_default_waves() -> void:
	_waves.clear()
	_wave_titles.clear()

	var w0: WaveData = WaveData.new()
	w0.start_sec = 0.0
	w0.end_sec = 90.0
	w0.budget_per_sec = 1.4
	w0.enemy_weights = {_DATA_SLIME: 75.0, _DATA_WARRIOR: 25.0}
	_waves.append(w0)
	_wave_titles.append("Wave 1 · 摸鱼热身")

	var w1: WaveData = WaveData.new()
	w1.start_sec = 90.0
	w1.end_sec = 210.0
	w1.budget_per_sec = 2.1
	w1.enemy_weights = {_DATA_SLIME: 40.0, _DATA_WARRIOR: 30.0, _DATA_TURRET: 30.0}
	_waves.append(w1)
	_wave_titles.append("Wave 2 · 弹幕喷涌")

	var w2: WaveData = WaveData.new()
	w2.start_sec = 210.0
	w2.end_sec = 360.0
	w2.budget_per_sec = 2.9
	w2.enemy_weights = {_DATA_SLIME: 25.0, _DATA_WARRIOR: 25.0, _DATA_TURRET: 25.0, _DATA_POPUP: 25.0}
	_waves.append(w2)
	_wave_titles.append("Wave 3 · 404 弹窗潮")

	var w3: WaveData = WaveData.new()
	w3.start_sec = 360.0
	w3.end_sec = 720.0
	w3.budget_per_sec = 3.8
	w3.enemy_weights = {_DATA_SLIME: 22.0, _DATA_WARRIOR: 26.0, _DATA_TURRET: 26.0, _DATA_POPUP: 26.0}
	_waves.append(w3)
	_wave_titles.append("Wave 4 · 需求暴走冲刺")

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

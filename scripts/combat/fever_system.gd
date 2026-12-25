class_name FeverSystem
extends Node
## 【摸鱼狂热 · Fever Time】连杀与擦弹多巴胺高潮系统：
## - 击杀小怪 +2.4 / 精英 +18 / 极限擦弹 +14 累积热力槽（0–100），脱战 5 秒后缓慢衰减；
## - 满槽自动引爆 10 秒《🔥 带薪摸鱼狂热》：全武器冷却 -25%、主角移速 +15%、金币收益 ×2.0、每 1.2s 全图自动吸经验球！

const MAX_METER: float = 100.0
const FEVER_DURATION_SEC: float = 10.0
const KILL_GAIN_NORMAL: float = 2.4
const KILL_GAIN_ELITE: float = 18.0
const GRAZE_GAIN: float = 14.0
const DECAY_DELAY_SEC: float = 5.0
const DECAY_PER_SEC: float = 6.5
const MAGNET_PULSE_INTERVAL_SEC: float = 1.20

const FEVER_COOLDOWN_MULT: float = 0.75
const FEVER_SPEED_MULT: float = 1.15
const FEVER_GOLD_MULT: float = 2.0

signal fever_started(duration_sec: float)
signal fever_ended()
signal fever_changed(meter: float, is_active: bool, remaining_sec: float)

var meter: float = 0.0
var is_fever_active: bool = false
var fever_remaining_sec: float = 0.0
var total_fevers_triggered: int = 0

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _level_up_manager: LevelUpManager = null
var _idle_since_gain_sec: float = 0.0
var _magnet_timer: float = 0.0
var _applied_gold_boost: bool = false

func _ready() -> void:
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)
	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)

func _exit_tree() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)
	_remove_fever_modifiers()

func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_level_up_manager: LevelUpManager
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_level_up_manager = p_level_up_manager
	reset()

func reset() -> void:
	_remove_fever_modifiers()
	meter = 0.0
	is_fever_active = false
	fever_remaining_sec = 0.0
	_idle_since_gain_sec = 0.0
	_magnet_timer = 0.0
	fever_changed.emit(meter, false, 0.0)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_fever(dt)

## 推进狂热倒计时、脱战缓慢衰减与狂热期周期全图磁吸（实机与测试共用）。
func step_fever(combat_delta: float) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return
	if is_fever_active:
		fever_remaining_sec = maxf(fever_remaining_sec - dt, 0.0)
		meter = (fever_remaining_sec / FEVER_DURATION_SEC) * MAX_METER
		_magnet_timer -= dt
		if _magnet_timer <= 0.0:
			_magnet_timer = MAGNET_PULSE_INTERVAL_SEC
			if _level_up_manager != null and is_instance_valid(_level_up_manager):
				_level_up_manager.magnetize_all_orbs()
		if fever_remaining_sec <= 0.0001:
			_end_fever()
		else:
			fever_changed.emit(meter, true, fever_remaining_sec)
		return

	_idle_since_gain_sec += dt
	if _idle_since_gain_sec >= DECAY_DELAY_SEC and meter > 0.0:
		meter = maxf(meter - DECAY_PER_SEC * dt, 0.0)
		fever_changed.emit(meter, false, 0.0)

## 手动或事件增加热力值，满 100 时立即引爆带薪摸鱼狂热。
func add_heat(amount: float) -> bool:
	if amount <= 0.0 or is_fever_active:
		return false
	_idle_since_gain_sec = 0.0
	meter = minf(meter + amount, MAX_METER)
	if meter >= MAX_METER - 0.001:
		_start_fever()
		return true
	fever_changed.emit(meter, false, 0.0)
	return false

func get_meter_ratio() -> float:
	return clampf(meter / MAX_METER, 0.0, 1.0)

func _start_fever() -> void:
	is_fever_active = true
	fever_remaining_sec = FEVER_DURATION_SEC
	meter = MAX_METER
	_magnet_timer = 0.15
	total_fevers_triggered += 1
	_apply_fever_modifiers()
	if _player != null and is_instance_valid(_player) and is_inside_tree():
		VFXManager.set_fever_glow_active(true)
		VFXManager.trigger_screen_shockwave(_player.global_position, 0.048, 0.36, Color(1.95, 1.55, 0.28, 1.0))
		VFXManager.trigger_chromatic_pulse(0.014, 0.18)
		VFXManager.spawn_aura_pulse(_player.global_position, 190.0, Color(2.35, 1.82, 0.24, 0.96), Color(2.25, 0.30, 0.78, 0.92), 0.44)
		VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -58.0), "FEVER TIME!!", Color(1.0, 0.90, 0.24, 1.0), 36)
		VFXManager.flash_speedlines(0.35, 0.80, Color(1.85, 1.45, 0.32, 1.0))
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_weapon_evolve", 0.04, 0.5, 0.08)
	fever_started.emit(FEVER_DURATION_SEC)
	fever_changed.emit(meter, true, fever_remaining_sec)

func _end_fever() -> void:
	is_fever_active = false
	fever_remaining_sec = 0.0
	meter = 0.0
	_idle_since_gain_sec = 0.0
	_remove_fever_modifiers()
	fever_ended.emit()
	fever_changed.emit(0.0, false, 0.0)

func _apply_fever_modifiers() -> void:
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		_weapon_controller.set_fever_cooldown_multiplier(FEVER_COOLDOWN_MULT)
	if _player != null and is_instance_valid(_player):
		_player.fever_speed_multiplier = FEVER_SPEED_MULT
	if _level_up_manager != null and is_instance_valid(_level_up_manager) and not _applied_gold_boost:
		_level_up_manager.fever_gold_multiplier = FEVER_GOLD_MULT
		_applied_gold_boost = true

func _remove_fever_modifiers() -> void:
	if VFXManager != null:
		VFXManager.set_fever_glow_active(false)
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		_weapon_controller.set_fever_cooldown_multiplier(1.0)
	if _player != null and is_instance_valid(_player):
		_player.fever_speed_multiplier = 1.0
	if _level_up_manager != null and is_instance_valid(_level_up_manager) and _applied_gold_boost:
		_level_up_manager.fever_gold_multiplier = 1.0
		_applied_gold_boost = false

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, _world_pos: Vector2) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var is_elite: bool = (enemy is EnemyEliteKPI) or (enemy is EnemyElitePenguin)
	if not is_elite and enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		is_elite = eb.is_boss_enemy or (eb.enemy_data != null and eb.enemy_data.is_elite)
	add_heat(KILL_GAIN_ELITE if is_elite else KILL_GAIN_NORMAL)

func _on_graze_success(_hazard_id: int, _is_boss: bool, _energy_gained: float, _world_pos: Vector2) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	add_heat(GRAZE_GAIN)

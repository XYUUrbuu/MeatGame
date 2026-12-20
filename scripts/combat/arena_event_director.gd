class_name ArenaEventDirector
extends Node
## 局内突发随机事件导演（常规战斗期间每 50–65 秒随机触发一次，连续两次不重复）：
## - 事件 A：摸鱼空投圈（Capture Zone，站圈 4.0s 奖励 +45 金币 + 8 颗高额经验晶体 + 20% 回血，18s 过期）；
## - 事件 B：全员红温潮（Overtime Rush，12s 限时生成高速红温怪 + 收益 ×1.8 倍，结束/全歼送全图经验磁铁）；
## - 事件 C：移动黑市贩卖机（Black Market Drop，持续 32s，靠近弹出局内金币二选一交易面板）；
## - 事件 D：资本家赌命祭坛（Gamble Altar，持续 26s，靠近签署高风险高回报契约）；
## - 事件 E：老板查岗（123 木头人：2.5s 监控预警 + 1.5s 红灯冻结，原地装忙不动得 12s 双倍经验 + 45 护盾，乱动吃激光点名）；
## - 事件 F：砍一刀宝箱（0.01% 血条：15s 内高频连击 18 刀砍爆 99.99% 巨型金箱，必掉超武前置遗物或黑市免单券）；
## - 事件 G：加班倒计时 / 茶水间摸鱼圈（待满 6.0s 清空全场敌方弹幕并掉落 +95 大量金币）。

enum EventKind {
	NONE = 0,
	CAPTURE_ZONE = 1,
	OVERTIME_RUSH = 2,
	BLACK_MARKET = 3,
	GAMBLE_ALTAR = 4,
	BOSS_INSPECTION = 5,
	BARGAIN_CHEST = 6,
	PANTRY_SAFE_ZONE = 7,
}

const MIN_INTERVAL_SEC: float = 50.0
const MAX_INTERVAL_SEC: float = 65.0

const CAPTURE_RADIUS_PX: float = 135.0
const CAPTURE_REQUIRED_SEC: float = 4.0
const CAPTURE_LIFETIME_SEC: float = 18.0
const CAPTURE_REWARD_GOLD: int = 45
const CAPTURE_REWARD_ORBS: int = 8
const CAPTURE_REWARD_ORB_XP: int = 12
const CAPTURE_HEAL_RATIO: float = 0.20

const RUSH_DURATION_SEC: float = 12.0
const RUSH_SPAWN_COUNT: int = 10
const RUSH_SPEED_MULT: float = 1.25
const RUSH_REWARD_MULT: float = 1.80

const MARKET_LIFETIME_SEC: float = 32.0
const MARKET_INTERACT_RADIUS_PX: float = 96.0
const STANDARD_10M_MARKET_MILESTONES: Array[float] = [150.0, 330.0, 510.0]
const ALTAR_LIFETIME_SEC: float = 26.0
const ALTAR_INTERACT_RADIUS_PX: float = 78.0

# 老板查岗（123 木头人）参数
const BOSS_WARN_SEC: float = 2.5
const BOSS_RED_LIGHT_SEC: float = 1.5
const BOSS_MOVE_TOLERANCE_PX: float = 14.0
const BOSS_MOVE_SPEED_THRESHOLD: float = 35.0
const BOSS_XP_BUFF_MULT: float = 2.0
const BOSS_XP_BUFF_DURATION_SEC: float = 12.0
const BOSS_SHIELD_HP: float = 45.0
const BOSS_SHIELD_DURATION_SEC: float = 10.0
const BOSS_LASER_DAMAGE_RATIO: float = 0.14
const BOSS_LASER_MIN_DAMAGE: float = 16.0

# 砍一刀宝箱（0.01% 血条）参数
const BARGAIN_LIFETIME_SEC: float = 15.0
const BARGAIN_HITS_REQUIRED: int = 18
const BARGAIN_BONUS_GOLD: int = 35

# 茶水间摸鱼圈（加班倒计时 / 摸鱼安全区）参数
const PANTRY_RADIUS_PX: float = 148.0
const PANTRY_REQUIRED_SEC: float = 6.0
const PANTRY_LIFETIME_SEC: float = 22.0
const PANTRY_REWARD_GOLD: int = 95

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _TEX_BOSS_CAM_PATH: String = "res://assets/art/vfx_evt_boss_cam.svg"
const _TEX_PANTRY_COFFEE_PATH: String = "res://assets/art/vfx_evt_pantry_coffee.svg"

signal event_started(kind: EventKind, title: String, duration_sec: float)
signal event_completed(kind: EventKind, summary: String)
signal event_expired(kind: EventKind)
signal black_market_interact_requested()
signal gamble_altar_interact_requested()

@export var enabled: bool = true
@export var arena_half_px: float = 1400.0

var _player: PlayerController = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null
var _wave_director: WaveDirector = null
var _props_container: Node2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _next_event_timer: float = 55.0
var _active_kind: EventKind = EventKind.NONE
var _last_kind: EventKind = EventKind.NONE
var _event_time_left: float = 0.0
var _capture_progress: float = 0.0
var _prop_node: Node2D = null
var _prop_phase: float = 0.0
var _rush_enemies: Array[EnemyBase] = []
var _next_market_milestone_idx: int = 0

# 新事件运行态字段
var _boss_phase: int = 0 # 0=无, 1=黄灯预警倒计时, 2=红灯1.5s不动检测
var _boss_phase_timer: float = 0.0
var _boss_red_anchor_pos: Vector2 = Vector2.ZERO
var _boss_xp_buff_timer: float = 0.0
var _last_boss_inspection_passed: bool = false
var _boss_monitor_layer: CanvasLayer = null
var _boss_monitor_style: StyleBoxFlat = null
var _boss_monitor_label: Label = null

var _bargain_chest: BargainChestTarget = null
var _last_bargain_reward_type: StringName = &""

var _pantry_progress: float = 0.0
var _last_pantry_cleared_bullets: int = 0

var _tex_boss_cam: Texture2D = null
var _tex_pantry_coffee: Texture2D = null

func _ready() -> void:
	_rng.randomize()
	_next_event_timer = _rng.randf_range(MIN_INTERVAL_SEC, MAX_INTERVAL_SEC)
	if ResourceLoader.exists(_TEX_BOSS_CAM_PATH):
		_tex_boss_cam = load(_TEX_BOSS_CAM_PATH) as Texture2D
	if ResourceLoader.exists(_TEX_PANTRY_COFFEE_PATH):
		_tex_pantry_coffee = load(_TEX_PANTRY_COFFEE_PATH) as Texture2D

func setup(
	p_player: PlayerController,
	p_run_state: RunState,
	p_lvl_mgr: LevelUpManager,
	p_wave_dir: WaveDirector,
	p_props_container: Node2D
) -> void:
	_player = p_player
	_run_state = p_run_state
	_level_up_manager = p_lvl_mgr
	_wave_director = p_wave_dir
	_props_container = p_props_container

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func reset() -> void:
	_boss_xp_buff_timer = 0.0
	_cleanup_active_event()
	if _level_up_manager != null:
		_level_up_manager.event_xp_multiplier = 1.0
		_level_up_manager.event_gold_multiplier = 1.0
	_last_kind = EventKind.NONE
	_next_market_milestone_idx = 0
	_last_boss_inspection_passed = false
	_last_bargain_reward_type = &""
	_last_pantry_cleared_bullets = 0
	_next_event_timer = _rng.randf_range(MIN_INTERVAL_SEC, MAX_INTERVAL_SEC)

func _process(delta: float) -> void:
	if not enabled or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_events(combat_delta)

## 按战斗逻辑时间步长推进突发事件调度与活跃事件状态（实机与单元测试共用）。
func step_events(combat_delta: float) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return

	# 独立维护「老板查岗」通过后的 12s 双倍经验 Buff
	if _boss_xp_buff_timer > 0.0:
		_boss_xp_buff_timer = maxf(_boss_xp_buff_timer - dt, 0.0)
		if _level_up_manager != null:
			if _boss_xp_buff_timer > 0.0:
				_level_up_manager.event_xp_multiplier = maxf(_level_up_manager.event_xp_multiplier, BOSS_XP_BUFF_MULT)
			elif _active_kind != EventKind.OVERTIME_RUSH:
				_level_up_manager.event_xp_multiplier = 1.0

	if _active_kind == EventKind.NONE:
		# Boss 存活期间不开启新的随机突发事件
		if _wave_director != null and _wave_director.is_boss_active():
			return
		if _should_trigger_scheduled_market():
			_next_market_milestone_idx += 1
			trigger_event(EventKind.BLACK_MARKET)
			return
		_next_event_timer -= dt
		if _next_event_timer <= 0.0:
			_trigger_random_non_repeating()
		return

	_prop_phase += dt * 4.5
	_event_time_left = maxf(_event_time_left - dt, 0.0)

	match _active_kind:
		EventKind.CAPTURE_ZONE:
			_step_capture_zone(dt)
		EventKind.OVERTIME_RUSH:
			_step_overtime_rush()
		EventKind.BLACK_MARKET:
			_step_black_market()
		EventKind.GAMBLE_ALTAR:
			_step_gamble_altar()
		EventKind.BOSS_INSPECTION:
			_step_boss_inspection(dt)
		EventKind.BARGAIN_CHEST:
			_step_bargain_chest(dt)
		EventKind.PANTRY_SAFE_ZONE:
			_step_pantry_safe_zone(dt)

## 立即手动触发指定突发事件（供随机调度与自动化测试调用）。
func trigger_event(kind: EventKind) -> bool:
	if kind == EventKind.NONE or _player == null or not is_instance_valid(_player):
		return false
	_cleanup_active_event()
	_active_kind = kind
	_last_kind = kind
	_prop_phase = 0.0
	_capture_progress = 0.0
	_pantry_progress = 0.0

	match kind:
		EventKind.CAPTURE_ZONE:
			_event_time_left = CAPTURE_LIFETIME_SEC
			_spawn_capture_zone_prop()
			event_started.emit(kind, "📡 突发事件：摸鱼空投圈降临！站圈 4 秒赢取暴富补给！", CAPTURE_LIFETIME_SEC)
			return true
		EventKind.OVERTIME_RUSH:
			_event_time_left = RUSH_DURATION_SEC
			_start_overtime_rush()
			event_started.emit(kind, "🔥 突发事件：全员红温潮！12 秒内经验与金币收益 ×1.8 倍！", RUSH_DURATION_SEC)
			return true
		EventKind.BLACK_MARKET:
			_event_time_left = MARKET_LIFETIME_SEC
			_spawn_black_market_prop()
			event_started.emit(kind, "🕶 突发事件：移动黑市贩卖机空投！靠近消耗金币兑换神装！", MARKET_LIFETIME_SEC)
			return true
		EventKind.GAMBLE_ALTAR:
			_event_time_left = ALTAR_LIFETIME_SEC
			_spawn_gamble_altar_prop()
			event_started.emit(kind, "⚖ 突发事件：资本家赌命祭坛降临！靠近签署高风险高回报契约！", ALTAR_LIFETIME_SEC)
			return true
		EventKind.BOSS_INSPECTION:
			_event_time_left = BOSS_WARN_SEC + BOSS_RED_LIGHT_SEC
			_start_boss_inspection()
			event_started.emit(kind, "📹 老板查岗！2.5 秒后红灯亮起，红灯 1.5s 原地装忙不动赢双倍经验+护盾！", _event_time_left)
			return true
		EventKind.BARGAIN_CHEST:
			_event_time_left = BARGAIN_LIFETIME_SEC
			_spawn_bargain_chest()
			event_started.emit(kind, "🪓 砍一刀宝箱空降！15 秒内高频连击砍爆最后 0.01%，必掉超武前置遗物或黑市免单券！", BARGAIN_LIFETIME_SEC)
			return true
		EventKind.PANTRY_SAFE_ZONE:
			_event_time_left = PANTRY_LIFETIME_SEC
			_spawn_pantry_safe_zone_prop()
			event_started.emit(kind, "☕ 加班倒计时：茶水间摸鱼圈刷新！圈内待满 6 秒清空敌方弹幕并爆大量金币！", PANTRY_LIFETIME_SEC)
			return true
	return false

func get_active_event_kind() -> EventKind:
	return _active_kind

func get_active_event_time_left() -> float:
	return _event_time_left

func get_capture_progress() -> float:
	return _capture_progress

func get_capture_zone_position() -> Vector2:
	if _active_kind == EventKind.CAPTURE_ZONE and _prop_node != null and is_instance_valid(_prop_node):
		return _prop_node.global_position
	return Vector2.ZERO

func get_black_market_position() -> Vector2:
	if _active_kind == EventKind.BLACK_MARKET and _prop_node != null and is_instance_valid(_prop_node):
		return _prop_node.global_position
	return Vector2.ZERO

func get_gamble_altar_position() -> Vector2:
	if _active_kind == EventKind.GAMBLE_ALTAR and _prop_node != null and is_instance_valid(_prop_node):
		return _prop_node.global_position
	return Vector2.ZERO

## 返回老板查岗当前阶段（0=未激活，1=黄灯预警倒计时，2=红灯 1.5s 静止检测）。
func get_boss_inspection_phase() -> int:
	return _boss_phase if _active_kind == EventKind.BOSS_INSPECTION else 0

## 返回老板查岗奖励的双倍经验 Buff 剩余秒数。
func get_boss_xp_buff_remaining() -> float:
	return _boss_xp_buff_timer

## 返回最近一次老板查岗是否装忙通过。
func did_last_boss_inspection_pass() -> bool:
	return _last_boss_inspection_passed

## 返回当前活跃的砍一刀巨型金箱目标节点（未激活时为 null）。
func get_bargain_chest_node() -> BargainChestTarget:
	if _active_kind == EventKind.BARGAIN_CHEST and _bargain_chest != null and is_instance_valid(_bargain_chest):
		return _bargain_chest
	return null

## 返回最近一次砍一刀宝箱掉落奖励类型（&"evolution_key_relic" / &"black_market_voucher"）。
func get_last_bargain_reward_type() -> StringName:
	return _last_bargain_reward_type

## 返回茶水间摸鱼圈世界坐标（未激活时返回 Vector2.ZERO）。
func get_pantry_zone_position() -> Vector2:
	if _active_kind == EventKind.PANTRY_SAFE_ZONE and _prop_node != null and is_instance_valid(_prop_node):
		return _prop_node.global_position
	return Vector2.ZERO

## 返回茶水间摸鱼圈当前已待满秒数。
func get_pantry_progress() -> float:
	return _pantry_progress

## 返回最近一次茶水间摸鱼圈清除的敌方弹幕数量。
func get_last_pantry_cleared_bullets() -> int:
	return _last_pantry_cleared_bullets

func is_overtime_rush_active() -> bool:
	return _active_kind == EventKind.OVERTIME_RUSH

func get_overtime_rush_enemies() -> Array[EnemyBase]:
	var alive: Array[EnemyBase] = []
	for e: EnemyBase in _rush_enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			alive.append(e)
	return alive

## 供 CombatHUD 顶部事件条实时读取状态与倒计时文本；无活跃事件时返回空串（若有双倍经验余韵则提示）。
func get_active_event_hud_text() -> String:
	match _active_kind:
		EventKind.CAPTURE_ZONE:
			return "📡 摸鱼空投圈 · 占领 %.1f/%.0fs  |  剩余 %.0fs" % [_capture_progress, CAPTURE_REQUIRED_SEC, ceilf(_event_time_left)]
		EventKind.OVERTIME_RUSH:
			var alive_cnt: int = get_overtime_rush_enemies().size()
			return "🔥 全员红温潮 · 收益 ×1.8  |  剩余 %d 怪 / %.1fs" % [alive_cnt, _event_time_left]
		EventKind.BLACK_MARKET:
			return "🕶 移动黑市贩卖机 · 靠近开启二选一交易  |  剩余 %.0fs" % ceilf(_event_time_left)
		EventKind.GAMBLE_ALTAR:
			return "⚖ 资本家赌命祭坛 · 靠近签署高风险契约  |  剩余 %.0fs" % ceilf(_event_time_left)
		EventKind.BOSS_INSPECTION:
			if _boss_phase == 1:
				return "🟡 老板查岗监控倒计时 %.1fs · 准备原地装忙！" % _boss_phase_timer
			return "🚨 红灯亮起！原地装忙别动！剩余 %.1fs" % _boss_phase_timer
		EventKind.BARGAIN_CHEST:
			if _bargain_chest != null and is_instance_valid(_bargain_chest):
				return "🪓 砍一刀宝箱 %s · 剩 %d 刀  |  剩余 %.1fs" % [_bargain_chest.get_bargain_percent_text(), _bargain_chest.hits_remaining, _event_time_left]
			return "🪓 砍一刀宝箱 · 剩余 %.1fs" % _event_time_left
		EventKind.PANTRY_SAFE_ZONE:
			return "☕ 茶水间摸鱼圈 · 摸鱼 %.1f/%.0fs（清弹幕+爆金币） |  剩余 %.0fs" % [_pantry_progress, PANTRY_REQUIRED_SEC, ceilf(_event_time_left)]
	if _boss_xp_buff_timer > 0.05:
		return "🛡️ 装忙嘉奖 · 双倍经验 ×2.0 生效中  |  剩余 %.1fs" % _boss_xp_buff_timer
	return ""

## 触发移动黑市交互（玩家靠近自动触发或测试直调）。
func interact_black_market() -> bool:
	if _active_kind != EventKind.BLACK_MARKET:
		return false
	_cleanup_active_event()
	_schedule_next_event()
	black_market_interact_requested.emit()
	return true

## 触发资本家赌命祭坛交互（玩家靠近自动触发或测试直调）。
func interact_gamble_altar() -> bool:
	if _active_kind != EventKind.GAMBLE_ALTAR:
		return false
	_cleanup_active_event()
	_schedule_next_event()
	gamble_altar_interact_requested.emit()
	return true

func _should_trigger_scheduled_market() -> bool:
	if _run_state == null or RunConfig.selected_mode != RunConfig.StageMode.STANDARD_10M:
		return false
	if _next_market_milestone_idx >= STANDARD_10M_MARKET_MILESTONES.size():
		return false
	return _run_state.elapsed_sec >= STANDARD_10M_MARKET_MILESTONES[_next_market_milestone_idx]

func _trigger_random_non_repeating() -> void:
	var pool: Array[EventKind] = [
		EventKind.CAPTURE_ZONE,
		EventKind.OVERTIME_RUSH,
		EventKind.BLACK_MARKET,
		EventKind.GAMBLE_ALTAR,
		EventKind.BOSS_INSPECTION,
		EventKind.BARGAIN_CHEST,
		EventKind.PANTRY_SAFE_ZONE,
	]
	if _last_kind != EventKind.NONE:
		pool.erase(_last_kind)
	var picked: EventKind = pool[_rng.randi_range(0, pool.size() - 1)]
	trigger_event(picked)

func _spawn_capture_zone_prop() -> void:
	var pos: Vector2 = _pick_nearby_pos(260.0, 420.0)
	var node: Node2D = Node2D.new()
	node.name = "CaptureZoneEventProp"
	node.position = pos
	node.z_index = -10
	node.draw.connect(_on_capture_zone_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()

func _step_capture_zone(dt: float) -> void:
	if _prop_node == null or not is_instance_valid(_prop_node):
		_cleanup_active_event()
		_schedule_next_event()
		return
	var dist: float = _player.global_position.distance_to(_prop_node.global_position)
	if dist <= CAPTURE_RADIUS_PX:
		_capture_progress = minf(_capture_progress + dt, CAPTURE_REQUIRED_SEC)
	_prop_node.queue_redraw()

	if _capture_progress >= CAPTURE_REQUIRED_SEC - 0.0001:
		var zone_pos: Vector2 = _prop_node.global_position
		if _run_state != null:
			_run_state.gold += CAPTURE_REWARD_GOLD
		_player.heal(_player.max_hp * CAPTURE_HEAL_RATIO)
		if _level_up_manager != null:
			for i: int in range(CAPTURE_REWARD_ORBS):
				var ang: float = (TAU * float(i) / float(CAPTURE_REWARD_ORBS)) + _rng.randf_range(-0.18, 0.18)
				var vel: Vector2 = Vector2.from_angle(ang) * _rng.randf_range(95.0, 175.0)
				_level_up_manager.spawn_xp_orb(zone_pos, CAPTURE_REWARD_ORB_XP, vel)
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(zone_pos, CAPTURE_RADIUS_PX * 1.25, Color(0.24, 0.96, 1.0, 0.96), Color(1.0, 0.88, 0.24, 0.96), 0.45)
			VFXManager.spawn_hit_spark(zone_pos, Color(1.4, 1.2, 0.35, 1.0), 1.4)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.04)
		_cleanup_active_event()
		_schedule_next_event()
		event_completed.emit(EventKind.CAPTURE_ZONE, "🎉 摸鱼空投占领成功！+%d 金币 / 8 颗高额经验 / +20%% 生命！" % CAPTURE_REWARD_GOLD)
		return

	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.CAPTURE_ZONE)

func _start_overtime_rush() -> void:
	_rush_enemies.clear()
	if _level_up_manager != null:
		_level_up_manager.event_xp_multiplier = maxf(_level_up_manager.event_xp_multiplier, RUSH_REWARD_MULT)
		_level_up_manager.event_gold_multiplier = RUSH_REWARD_MULT
	if _wave_director == null:
		return
	var limit: float = maxf(arena_half_px - 100.0, 160.0)
	for i: int in range(RUSH_SPAWN_COUNT):
		var data: EnemyData = _DATA_WARRIOR if (i % 3 == 2) else _DATA_SLIME
		var enemy: EnemyBase = _wave_director.spawn_enemy_data(data)
		if enemy == null:
			continue
		var ang: float = (TAU * float(i) / float(RUSH_SPAWN_COUNT)) + _rng.randf_range(-0.14, 0.14)
		var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * _rng.randf_range(360.0, 450.0)
		pos.x = clampf(pos.x, -limit, limit)
		pos.y = clampf(pos.y, -limit, limit)
		enemy.position = pos
		enemy.move_speed *= RUSH_SPEED_MULT
		if enemy.body_sprite != null:
			enemy.body_sprite.modulate = Color(1.50, 0.48, 0.52, 1.0)
		var mat: ShaderMaterial = enemy.get_hit_flash_material()
		if mat != null:
			mat.set_shader_parameter(&"outline_color", Color(0.95, 0.08, 0.18, 1.0))
		_rush_enemies.append(enemy)

func _step_overtime_rush() -> void:
	var alive: Array[EnemyBase] = get_overtime_rush_enemies()
	var cleared_all: bool = (not _rush_enemies.is_empty()) and alive.is_empty()
	if _event_time_left <= 0.0 or cleared_all:
		var sucked: int = 0
		if _level_up_manager != null:
			sucked = _level_up_manager.magnetize_all_orbs()
		_cleanup_active_event()
		_schedule_next_event()
		event_completed.emit(
			EventKind.OVERTIME_RUSH,
			"🧲 全员红温潮结算！触发全图经验磁铁（吸引 %d 颗经验晶体）！" % sucked
		)

func _spawn_black_market_prop() -> void:
	var pos: Vector2 = _pick_nearby_pos(220.0, 340.0)
	var node: Node2D = Node2D.new()
	node.name = "BlackMarketDropProp"
	node.position = pos
	node.z_index = 44
	node.draw.connect(_on_black_market_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()

func _step_black_market() -> void:
	if _prop_node == null or not is_instance_valid(_prop_node):
		_cleanup_active_event()
		_schedule_next_event()
		return
	_prop_node.queue_redraw()
	if _player.global_position.distance_squared_to(_prop_node.global_position) <= MARKET_INTERACT_RADIUS_PX * MARKET_INTERACT_RADIUS_PX:
		interact_black_market()
		return
	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.BLACK_MARKET)

func _spawn_gamble_altar_prop() -> void:
	var pos: Vector2 = _pick_nearby_pos(220.0, 340.0)
	var node: Node2D = Node2D.new()
	node.name = "GambleAltarEventProp"
	node.position = pos
	node.z_index = 44
	node.draw.connect(_on_gamble_altar_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()

func _step_gamble_altar() -> void:
	if _prop_node == null or not is_instance_valid(_prop_node):
		_cleanup_active_event()
		_schedule_next_event()
		return
	_prop_node.queue_redraw()
	if _player.global_position.distance_squared_to(_prop_node.global_position) <= ALTAR_INTERACT_RADIUS_PX * ALTAR_INTERACT_RADIUS_PX:
		interact_gamble_altar()
		return
	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.GAMBLE_ALTAR)

# ==============================================================================
# 事件 E：老板查岗（123 木头人）
# ==============================================================================
func _start_boss_inspection() -> void:
	_boss_phase = 1
	_boss_phase_timer = BOSS_WARN_SEC
	_boss_red_anchor_pos = _player.global_position
	_last_boss_inspection_passed = false

	var node: Node2D = Node2D.new()
	node.name = "BossInspectionProp"
	node.position = _player.global_position
	node.z_index = 62
	node.draw.connect(_on_boss_inspection_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()
	_spawn_boss_monitor_ui()
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 1.0, 0.04)

func _step_boss_inspection(dt: float) -> void:
	if _prop_node != null and is_instance_valid(_prop_node):
		_prop_node.position = _player.global_position
		_prop_node.queue_redraw()
	_refresh_boss_monitor_ui()

	_boss_phase_timer = maxf(_boss_phase_timer - dt, 0.0)
	if _boss_phase == 1:
		if _boss_phase_timer <= 0.0001:
			_boss_phase = 2
			_boss_phase_timer = BOSS_RED_LIGHT_SEC
			_boss_red_anchor_pos = _player.global_position
			if is_inside_tree():
				VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -76.0), "🚨红灯! 别动!", Color(1.0, 0.24, 0.36, 1.0), 30)
				VFXManager.trigger_screen_flash(0.14, 0.08, Color(1.0, 0.16, 0.28, 1.0))
				AudioManager.play_sfx(&"sfx_hit_crit", 0.03, 0.5, 0.04)
		return

	if _boss_phase == 2:
		var moved_dist: float = _player.global_position.distance_to(_boss_red_anchor_pos)
		var speed_now: float = _player.velocity.length()
		if moved_dist > BOSS_MOVE_TOLERANCE_PX or speed_now > BOSS_MOVE_SPEED_THRESHOLD:
			# 红灯期乱动 -> 老板激光点名惩罚！
			var hit_pos: Vector2 = _player.global_position
			var dmg: float = maxf(_player.max_hp * BOSS_LASER_DAMAGE_RATIO, BOSS_LASER_MIN_DAMAGE)
			_player.take_damage(dmg, &"event_boss_laser")
			_spawn_boss_laser_vfx(hit_pos)
			if is_inside_tree():
				VFXManager.spawn_comic_pop(hit_pos + Vector2(0.0, -78.0), "摸鱼被抓! 激光点名!", Color(1.0, 0.20, 0.30, 1.0), 30)
				VFXManager.spawn_hit_spark(hit_pos, Color(2.2, 0.28, 0.36, 1.0), 1.65)
				VFXManager.trigger_screen_flash(0.24, 0.12, Color(1.0, 0.12, 0.22, 1.0))
				VFXManager.add_camera_trauma(0.42)
				AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 1.5, 0.04)
			_last_boss_inspection_passed = false
			_cleanup_active_event()
			_schedule_next_event()
			event_expired.emit(EventKind.BOSS_INSPECTION)
			return

		if _boss_phase_timer <= 0.0001:
			# 红灯期 1.5s 原地装忙不动 -> 发放双倍经验 + 护盾！
			_boss_xp_buff_timer = BOSS_XP_BUFF_DURATION_SEC
			if _level_up_manager != null:
				_level_up_manager.event_xp_multiplier = maxf(_level_up_manager.event_xp_multiplier, BOSS_XP_BUFF_MULT)
			_player.add_temp_shield(BOSS_SHIELD_HP, BOSS_SHIELD_DURATION_SEC)
			if is_inside_tree():
				var pos: Vector2 = _player.global_position
				VFXManager.spawn_aura_pulse(pos, 140.0, Color(0.26, 1.0, 0.68, 0.96), Color(1.0, 0.88, 0.24, 0.94), 0.45)
				VFXManager.spawn_comic_pop(pos + Vector2(0.0, -78.0), "装忙成功! 2×XP+护盾", Color(0.32, 1.0, 0.72, 1.0), 28)
				AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.04)
			_last_boss_inspection_passed = true
			_cleanup_active_event()
			_schedule_next_event()
			event_completed.emit(
				EventKind.BOSS_INSPECTION,
				"🛡️ 老板查岗通过！装忙成功：获得 %.0fs 双倍经验 + %.0f 点临时护盾！" % [BOSS_XP_BUFF_DURATION_SEC, BOSS_SHIELD_HP]
			)

func _spawn_boss_laser_vfx(target_pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var laser: Node2D = Node2D.new()
	laser.name = "BossInspectionLaserVFX"
	laser.position = target_pos
	laser.z_index = 80
	laser.draw.connect(func() -> void:
		var outer: PackedVector2Array = PackedVector2Array([
			Vector2(-26.0, -480.0),
			Vector2(26.0, -480.0),
			Vector2(34.0, 12.0),
			Vector2(-34.0, 12.0),
		])
		var inner: PackedVector2Array = PackedVector2Array([
			Vector2(-10.0, -480.0),
			Vector2(10.0, -480.0),
			Vector2(14.0, 12.0),
			Vector2(-14.0, 12.0),
		])
		laser.draw_colored_polygon(outer, Color(1.0, 0.14, 0.26, 0.68))
		laser.draw_colored_polygon(inner, Color(1.0, 0.92, 0.94, 0.95))
		laser.draw_circle(Vector2.ZERO, 42.0, Color(1.0, 0.22, 0.34, 0.58))
	)
	var host: Node = _props_container if _props_container != null else self
	host.add_child(laser)
	laser.queue_redraw()
	var tw: Tween = laser.create_tween()
	tw.tween_property(laser, "modulate:a", 0.0, 0.38).set_ease(Tween.EASE_OUT)
	tw.tween_callback(laser.queue_free)

# ==============================================================================
# 事件 F：砍一刀宝箱（0.01% 血条）
# ==============================================================================
func _spawn_bargain_chest() -> void:
	_last_bargain_reward_type = &""
	var pos: Vector2 = _pick_nearby_pos(200.0, 310.0)
	var chest: BargainChestTarget = BargainChestTarget.new()
	chest.name = "BargainChestEventTarget"
	chest.position = pos
	chest.configure_chest(BARGAIN_HITS_REQUIRED, BARGAIN_LIFETIME_SEC)
	chest.chest_cracked.connect(_on_bargain_chest_cracked)
	if _props_container != null:
		_props_container.add_child(chest)
	else:
		add_child(chest)
	_bargain_chest = chest
	_prop_node = chest
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(pos, 120.0, Color(1.0, 0.86, 0.22, 0.94), Color(1.0, 0.26, 0.42, 0.88), 0.40)

func _step_bargain_chest(_dt: float) -> void:
	if _bargain_chest == null or not is_instance_valid(_bargain_chest) or _bargain_chest.is_dead:
		return
	_bargain_chest.time_left_sec = _event_time_left
	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.BARGAIN_CHEST)

func _on_bargain_chest_cracked(world_pos: Vector2) -> void:
	if _active_kind != EventKind.BARGAIN_CHEST:
		return
	if _run_state != null:
		_run_state.gold += BARGAIN_BONUS_GOLD
	var granted_relic: RelicData = _grant_missing_evolution_key_relic()
	var summary: String = ""
	if granted_relic != null:
		_last_bargain_reward_type = &"evolution_key_relic"
		var rname: String = granted_relic.display_name if not granted_relic.display_name.is_empty() else String(granted_relic.id)
		summary = "🪓 砍一刀成功！0.01%% 砍爆：必掉超武前置遗物【%s】 + %d 金币！" % [rname, BARGAIN_BONUS_GOLD]
	else:
		_last_bargain_reward_type = &"black_market_voucher"
		if _run_state != null:
			_run_state.black_market_free_vouchers += 1
		summary = "🪓 砍一刀成功！0.01%% 砍爆：获得【黑市免单券 ×1】 + %d 金币！" % BARGAIN_BONUS_GOLD

	if is_inside_tree():
		VFXManager.spawn_aura_pulse(world_pos, 165.0, Color(1.0, 0.88, 0.22, 0.98), Color(1.0, 0.28, 0.46, 0.94), 0.50)
		VFXManager.spawn_hit_spark(world_pos, Color(2.2, 1.8, 0.35, 1.0), 1.8)
		VFXManager.spawn_comic_pop(world_pos + Vector2(0.0, -76.0), "砍爆 0.01%!!", Color(1.0, 0.92, 0.28, 1.0), 34)
		VFXManager.add_camera_trauma(0.32)
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)

	_bargain_chest = null
	_prop_node = null
	_cleanup_active_event()
	_schedule_next_event()
	event_completed.emit(EventKind.BARGAIN_CHEST, summary)

# ==============================================================================
# 事件 G：加班倒计时 / 茶水间摸鱼圈（待满 6s 清敌方弹幕 + 掉大量金币）
# ==============================================================================
func _spawn_pantry_safe_zone_prop() -> void:
	var pos: Vector2 = _pick_nearby_pos(250.0, 410.0)
	var node: Node2D = Node2D.new()
	node.name = "PantrySafeZoneProp"
	node.position = pos
	node.z_index = -9
	node.draw.connect(_on_pantry_safe_zone_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()

func _step_pantry_safe_zone(dt: float) -> void:
	if _prop_node == null or not is_instance_valid(_prop_node):
		_cleanup_active_event()
		_schedule_next_event()
		return
	var dist: float = _player.global_position.distance_to(_prop_node.global_position)
	if dist <= PANTRY_RADIUS_PX:
		_pantry_progress = minf(_pantry_progress + dt, PANTRY_REQUIRED_SEC)
	_prop_node.queue_redraw()

	if _pantry_progress >= PANTRY_REQUIRED_SEC - 0.0001:
		var zone_pos: Vector2 = _prop_node.global_position
		var cleared_bullets: int = _clear_all_enemy_bullets()
		_last_pantry_cleared_bullets = cleared_bullets
		if _run_state != null:
			_run_state.gold += PANTRY_REWARD_GOLD
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(zone_pos, 460.0, Color(0.24, 1.0, 0.72, 0.96), Color(1.0, 0.88, 0.28, 0.94), 0.55)
			VFXManager.spawn_hit_spark(zone_pos, Color(1.8, 1.5, 0.35, 1.0), 1.6)
			VFXManager.spawn_comic_pop(zone_pos + Vector2(0.0, -72.0), "摸鱼成功! 清弹幕 +%d金" % PANTRY_REWARD_GOLD, Color(0.32, 1.0, 0.74, 1.0), 30)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.8, 0.04)
		_cleanup_active_event()
		_schedule_next_event()
		event_completed.emit(
			EventKind.PANTRY_SAFE_ZONE,
			"☕ 茶水间摸鱼完成！清空 %d 发敌方弹幕并获得 +%d 摸鱼大金币！" % [cleared_bullets, PANTRY_REWARD_GOLD]
		)
		return

	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.PANTRY_SAFE_ZONE)

func _clear_all_enemy_bullets() -> int:
	if not is_inside_tree():
		return 0
	var cleared: int = 0
	for h_node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
		if h_node is HazardBase and is_instance_valid(h_node):
			var hz: HazardBase = h_node as HazardBase
			if hz.is_contact_hazard:
				continue
			cleared += 1
			if PoolManager.is_managed_node(hz):
				PoolManager.release_node(hz)
			else:
				hz.queue_free()
	return cleared

func _cleanup_active_event() -> void:
	if _level_up_manager != null:
		_level_up_manager.event_xp_multiplier = BOSS_XP_BUFF_MULT if _boss_xp_buff_timer > 0.0 else 1.0
		_level_up_manager.event_gold_multiplier = 1.0
	if _bargain_chest != null and is_instance_valid(_bargain_chest):
		if _bargain_chest.chest_cracked.is_connected(_on_bargain_chest_cracked):
			_bargain_chest.chest_cracked.disconnect(_on_bargain_chest_cracked)
		if not _bargain_chest.is_dead:
			_bargain_chest.queue_free()
	_bargain_chest = null
	if _prop_node != null and is_instance_valid(_prop_node):
		_prop_node.queue_free()
	_prop_node = null
	if _boss_monitor_layer != null and is_instance_valid(_boss_monitor_layer):
		_boss_monitor_layer.queue_free()
	_boss_monitor_layer = null
	_boss_monitor_style = null
	_boss_monitor_label = null
	_rush_enemies.clear()
	_active_kind = EventKind.NONE
	_event_time_left = 0.0
	_capture_progress = 0.0
	_pantry_progress = 0.0
	_boss_phase = 0
	_boss_phase_timer = 0.0

func _spawn_boss_monitor_ui() -> void:
	if not is_inside_tree():
		return
	if _boss_monitor_layer != null and is_instance_valid(_boss_monitor_layer):
		_boss_monitor_layer.queue_free()
	var layer_node: CanvasLayer = CanvasLayer.new()
	layer_node.name = "BossInspectionMonitorLayer"
	layer_node.layer = 42
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -290.0
	panel.offset_right = 290.0
	panel.offset_top = 162.0
	panel.offset_bottom = 212.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.24, 0.16, 0.03, 0.94)
	style.border_color = Color(1.0, 0.80, 0.18, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override(&"panel", style)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	if _tex_boss_cam != null:
		var icon: TextureRect = TextureRect.new()
		icon.texture = _tex_boss_cam
		icon.custom_minimum_size = Vector2(32.0, 32.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override(&"font_size", 18)
	lbl.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.38, 1.0))
	lbl.add_theme_color_override(&"font_outline_color", Color(0.04, 0.02, 0.06, 1.0))
	lbl.add_theme_constant_override(&"outline_size", 4)
	row.add_child(lbl)
	panel.add_child(row)
	layer_node.add_child(panel)
	add_child(layer_node)
	_boss_monitor_layer = layer_node
	_boss_monitor_style = style
	_boss_monitor_label = lbl
	_refresh_boss_monitor_ui()

func _refresh_boss_monitor_ui() -> void:
	if _boss_monitor_style == null or _boss_monitor_label == null:
		return
	if _boss_phase == 2:
		var flash: float = 0.65 + 0.35 * sin(_prop_phase * 4.5)
		_boss_monitor_style.bg_color = Color(0.46 * flash, 0.04, 0.09, 0.96)
		_boss_monitor_style.border_color = Color(1.0, 0.16, 0.28, 1.0)
		_boss_monitor_label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.96, 1.0))
		_boss_monitor_label.text = "🚨 红灯亮起！原地装忙别动！剩余 %.1fs" % _boss_phase_timer
	else:
		_boss_monitor_style.bg_color = Color(0.24, 0.16, 0.03, 0.94)
		_boss_monitor_style.border_color = Color(1.0, 0.80, 0.18, 1.0)
		_boss_monitor_label.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.38, 1.0))
		_boss_monitor_label.text = "🟡 老板查岗监控倒计时 %.1fs · 准备原地装忙！" % _boss_phase_timer

func _grant_missing_evolution_key_relic() -> RelicData:
	if _level_up_manager == null or _run_state == null:
		return null
	for entry: Dictionary in _run_state.weapons:
		var wpn_var: Variant = entry.get("data", null)
		if not (wpn_var is WeaponData):
			continue
		var wpn: WeaponData = wpn_var as WeaponData
		if wpn.evolution_key_relic_id == &"" or wpn.evolved_weapon_data == null:
			continue
		if bool(entry.get("evolved", false)):
			continue
		if _level_up_manager.get_relic_stacks(wpn.evolution_key_relic_id) > 0:
			continue
		for relic: RelicData in _level_up_manager.get_relic_pool():
			if relic != null and relic.id == wpn.evolution_key_relic_id:
				var before_stacks: int = _level_up_manager.get_relic_stacks(relic.id)
				var after_stacks: int = _level_up_manager.grant_relic_by_id(relic.id)
				if after_stacks > before_stacks:
					return relic
	return null

func _schedule_next_event() -> void:
	_next_event_timer = _rng.randf_range(MIN_INTERVAL_SEC, MAX_INTERVAL_SEC)

func _pick_nearby_pos(min_r: float, max_r: float) -> Vector2:
	var ang: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(min_r, max_r)
	var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
	var limit: float = maxf(arena_half_px - 190.0, 180.0)
	pos.x = clampf(pos.x, -limit, limit)
	pos.y = clampf(pos.y, -limit, limit)
	return pos

func _on_capture_zone_draw(node: Node2D) -> void:
	var prog: float = clampf(_capture_progress / CAPTURE_REQUIRED_SEC, 0.0, 1.0)
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase)

	# 亮青/金色霓虹占领圆环 + 进度扇形填充
	node.draw_circle(Vector2.ZERO, CAPTURE_RADIUS_PX, Color(0.14, 0.88, 1.0, 0.12 + 0.08 * prog))
	if prog > 0.01:
		var segs: int = maxi(int(ceilf(prog * 36.0)), 3)
		var fan: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for i: int in range(segs + 1):
			var a: float = -PI * 0.5 + TAU * prog * (float(i) / float(segs))
			fan.append(Vector2.from_angle(a) * (CAPTURE_RADIUS_PX - 4.0))
		node.draw_colored_polygon(fan, Color(1.0, 0.86, 0.24, 0.30))

	node.draw_arc(Vector2.ZERO, CAPTURE_RADIUS_PX, 0.0, TAU, 52, Color(0.24, 0.96, 1.0, 0.92), 3.6, true)
	node.draw_arc(Vector2.ZERO, CAPTURE_RADIUS_PX * (0.78 + 0.06 * pulse), 0.0, TAU, 44, Color(1.0, 0.88, 0.26, 0.78), 2.2, true)
	# 中心脉冲光柱
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, 0.0),
		Vector2(18.0, 0.0),
		Vector2(30.0, -145.0),
		Vector2(-30.0, -145.0),
	])
	node.draw_colored_polygon(beam, Color(0.24, 0.96, 1.0, 0.14 + 0.08 * pulse))
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-56.0, -10.0), "📡 空投占领 %.0f%%" % (prog * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 112.0, 15, Color(1.0, 0.94, 0.42, 0.98))

func _on_black_market_draw(node: Node2D) -> void:
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase)
	var bob: float = sin(_prop_phase * 0.8) * 2.5

	# 紫色霓虹光柱
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-20.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(34.0, -145.0),
		Vector2(-34.0, -145.0),
	])
	node.draw_colored_polygon(beam, Color(0.76, 0.28, 1.0, 0.18 + 0.08 * pulse))
	# 接地紫色交互环
	node.draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.44))
	node.draw_arc(Vector2.ZERO, MARKET_INTERACT_RADIUS_PX * 0.62, 0.0, TAU, 36, Color(0.84, 0.34, 1.0, 0.85), 2.8, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 紫色黑市机身 + 醒目 $ 霓虹标志
	node.draw_rect(Rect2(-24.0, -44.0 + bob, 48.0, 64.0), Color(0.04, 0.02, 0.08, 1.0), true)
	node.draw_rect(Rect2(-21.0, -41.0 + bob, 42.0, 58.0), Color(0.24, 0.10, 0.40, 1.0), true)
	node.draw_rect(Rect2(-19.0, -39.0 + bob, 38.0, 9.0), Color(0.86, 0.30, 1.0, 1.0), true)
	node.draw_rect(Rect2(-16.0, -26.0 + bob, 32.0, 30.0), Color(0.09, 0.04, 0.18, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-10.0, -4.0 + bob), "$", HORIZONTAL_ALIGNMENT_CENTER, 20.0, 26, CyberUITheme.GOLD_NEON)
	node.draw_string(font, Vector2(-40.0, -52.0 + bob), "🕶 黑市", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, Color(0.92, 0.64, 1.0, 1.0))

func _on_gamble_altar_draw(node: Node2D) -> void:
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase * 1.3)
	var bob: float = sin(_prop_phase * 0.9) * 3.5

	# 猩红/金色赌命祭坛光柱
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-24.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(40.0, -165.0),
		Vector2(-40.0, -165.0),
	])
	node.draw_colored_polygon(beam, Color(1.0, 0.16, 0.36, 0.18 + 0.10 * pulse))
	# 接地猩红契约法阵
	node.draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.44))
	node.draw_arc(Vector2.ZERO, ALTAR_INTERACT_RADIUS_PX * 0.68, 0.0, TAU, 36, Color(1.0, 0.24, 0.42, 0.90), 3.0, true)
	node.draw_arc(Vector2.ZERO, ALTAR_INTERACT_RADIUS_PX * 0.44, 0.0, TAU, 24, Color(1.0, 0.86, 0.24, 0.80), 2.0, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 祭坛石柱与悬浮黄金天平
	node.draw_rect(Rect2(-24.0, -34.0, 48.0, 50.0), Color(0.06, 0.02, 0.05, 1.0), true)
	node.draw_rect(Rect2(-20.0, -30.0, 40.0, 42.0), Color(0.30, 0.06, 0.14, 1.0), true)
	node.draw_rect(Rect2(-22.0, -34.0, 44.0, 8.0), Color(1.0, 0.82, 0.22, 0.96), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-14.0, -40.0 + bob), "⚖", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 26, CyberUITheme.GOLD_NEON)
	node.draw_string(font, Vector2(-50.0, -68.0 + bob), "赌命祭坛", HORIZONTAL_ALIGNMENT_CENTER, 100.0, 14, Color(1.0, 0.42, 0.56, 1.0))

func _on_boss_inspection_draw(node: Node2D) -> void:
	var is_red: bool = (_boss_phase == 2)
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase * (3.2 if is_red else 1.5))
	var cone_col: Color = Color(1.0, 0.14, 0.24, 0.24 + 0.14 * pulse) if is_red else Color(1.0, 0.82, 0.18, 0.16 + 0.10 * pulse)
	var ring_col: Color = Color(1.0, 0.18, 0.30, 0.95) if is_red else Color(1.0, 0.84, 0.22, 0.90)

	# 顶部探照灯锥体锁定主角
	var sweep_x: float = 0.0 if is_red else sin(_prop_phase * 1.4) * 32.0
	var cone: PackedVector2Array = PackedVector2Array([
		Vector2(sweep_x - 16.0, -185.0),
		Vector2(sweep_x + 16.0, -185.0),
		Vector2(54.0, 20.0),
		Vector2(-54.0, 20.0),
	])
	node.draw_colored_polygon(cone, cone_col)
	# 脚下监控锁定圆环
	node.draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.45))
	node.draw_arc(Vector2.ZERO, 46.0 + 4.0 * pulse, 0.0, TAU, 36, ring_col, 3.2, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 顶部监控摄像头图标
	var cam_pos: Vector2 = Vector2(sweep_x, -185.0)
	if _tex_boss_cam != null:
		node.draw_texture_rect(_tex_boss_cam, Rect2(cam_pos + Vector2(-28.0, -28.0), Vector2(56.0, 56.0)), false, Color.WHITE)
	else:
		node.draw_circle(cam_pos, 18.0, ring_col)
	var font: Font = ThemeDB.fallback_font
	var tag: String = "🚨 别动! %.1fs" % _boss_phase_timer if is_red else "📹 查岗 %.1fs" % _boss_phase_timer
	node.draw_string(font, Vector2(-64.0, -122.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 16, ring_col)

func _on_pantry_safe_zone_draw(node: Node2D) -> void:
	var prog: float = clampf(_pantry_progress / PANTRY_REQUIRED_SEC, 0.0, 1.0)
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase * 1.1)
	var bob: float = sin(_prop_phase * 0.85) * 3.0

	# 翠绿/暖金茶水间摸鱼安全区底色与进度扇形
	node.draw_circle(Vector2.ZERO, PANTRY_RADIUS_PX, Color(0.10, 0.86, 0.58, 0.14 + 0.10 * prog))
	if prog > 0.01:
		var segs: int = maxi(int(ceilf(prog * 40.0)), 3)
		var fan: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for i: int in range(segs + 1):
			var a: float = -PI * 0.5 + TAU * prog * (float(i) / float(segs))
			fan.append(Vector2.from_angle(a) * (PANTRY_RADIUS_PX - 4.0))
		node.draw_colored_polygon(fan, Color(0.28, 1.0, 0.68, 0.28))

	node.draw_arc(Vector2.ZERO, PANTRY_RADIUS_PX, 0.0, TAU, 56, Color(0.24, 1.0, 0.68, 0.94), 3.8, true)
	node.draw_arc(Vector2.ZERO, PANTRY_RADIUS_PX * (0.82 + 0.05 * pulse), 0.0, TAU, 44, Color(1.0, 0.88, 0.30, 0.82), 2.2, true)
	# 中心悬浮茶水间咖啡杯图标
	if _tex_pantry_coffee != null:
		node.draw_texture_rect(_tex_pantry_coffee, Rect2(-32.0, -48.0 + bob, 64.0, 64.0), false, Color.WHITE)
	else:
		node.draw_circle(Vector2(0.0, -16.0 + bob), 18.0, Color(0.24, 1.0, 0.68, 0.9))
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-72.0, 32.0), "☕ 茶水间摸鱼 %.1f/%.0fs" % [_pantry_progress, PANTRY_REQUIRED_SEC], HORIZONTAL_ALIGNMENT_CENTER, 144.0, 15, Color(0.86, 1.0, 0.72, 1.0))

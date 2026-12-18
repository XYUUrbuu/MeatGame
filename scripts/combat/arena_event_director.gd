class_name ArenaEventDirector
extends Node
## 局内突发随机事件导演（常规战斗期间每 50–65 秒随机触发一次，连续两次不重复）：
## - 事件 A：摸鱼空投圈（Capture Zone，站圈 4.0s 奖励 +45 金币 + 8 颗高额经验晶体 + 20% 回血，18s 过期）；
## - 事件 B：全员红温潮（Overtime Rush，12s 限时生成高速红温怪 + 收益 ×1.8 倍，结束/全歼送全图经验磁铁）；
## - 事件 C：移动黑市贩卖机（Black Market Drop，持续 25s，靠近弹出局内金币二选一交易面板）。

enum EventKind {
	NONE = 0,
	CAPTURE_ZONE = 1,
	OVERTIME_RUSH = 2,
	BLACK_MARKET = 3,
	GAMBLE_ALTAR = 4,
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

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")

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

func _ready() -> void:
	_rng.randomize()
	_next_event_timer = _rng.randf_range(MIN_INTERVAL_SEC, MAX_INTERVAL_SEC)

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
	_cleanup_active_event()
	_last_kind = EventKind.NONE
	_next_market_milestone_idx = 0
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

## 立即手动触发指定突发事件（供随机调度与自动化测试调用）。
func trigger_event(kind: EventKind) -> bool:
	if kind == EventKind.NONE or _player == null or not is_instance_valid(_player):
		return false
	_cleanup_active_event()
	_active_kind = kind
	_last_kind = kind
	_prop_phase = 0.0
	_capture_progress = 0.0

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

func is_overtime_rush_active() -> bool:
	return _active_kind == EventKind.OVERTIME_RUSH

func get_overtime_rush_enemies() -> Array[EnemyBase]:
	var alive: Array[EnemyBase] = []
	for e: EnemyBase in _rush_enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			alive.append(e)
	return alive

## 供 CombatHUD 顶部事件条实时读取状态与倒计时文本；无活跃事件时返回空串。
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
	var pool: Array[EventKind] = [EventKind.CAPTURE_ZONE, EventKind.OVERTIME_RUSH, EventKind.BLACK_MARKET, EventKind.GAMBLE_ALTAR]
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
		_level_up_manager.event_xp_multiplier = RUSH_REWARD_MULT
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

func _cleanup_active_event() -> void:
	if _level_up_manager != null:
		_level_up_manager.event_xp_multiplier = 1.0
		_level_up_manager.event_gold_multiplier = 1.0
	if _prop_node != null and is_instance_valid(_prop_node):
		_prop_node.queue_free()
	_prop_node = null
	_rush_enemies.clear()
	_active_kind = EventKind.NONE
	_event_time_left = 0.0
	_capture_progress = 0.0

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

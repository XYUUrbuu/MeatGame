class_name ArenaEventDirector
extends Node
## 局内突发随机事件导演（开局 20–26s 首次触发，之后每 30–40 秒随机触发一次，连续两次不重复）：
## - 事件 A：摸鱼空投圈（Capture Zone，站圈 4.0s 奖励 +45 金币 + 8 颗高额经验晶体 + 20% 回血，18s 过期）；
## - 事件 B：全员红温潮（Overtime Rush，12s 限时生成高速红温怪 + 收益 ×1.8 倍，结束/全歼送全图经验磁铁）；
## - 事件 C：移动黑市贩卖机（Black Market Drop，持续 32s，靠近弹出局内金币二选一交易面板）；
## - 事件 D：资本家赌命祭坛（Gamble Altar，持续 26s，靠近签署高风险高回报契约）；
## - 事件 E：老板查岗（123 木头人：2.5s 监控预警 + 1.5s 红灯冻结，原地装忙不动得 12s 双倍经验 + 45 护盾，乱动吃激光点名）；
## - 事件 F：砍一刀宝箱（0.01% 血条：15s 内高频连击 18 刀砍爆 99.99% 巨型金箱，必掉超武前置遗物或黑市免单券）；
## - 事件 G：加班倒计时 / 茶水间摸鱼圈（待满 6.0s 清空全场敌方弹幕并掉落 +95 大量金币）；
## - 事件 H：买瓜突发挑战（新素材3 登场，地图随机刷 5 个西瓜，25s 内切完出现新素材4 永久 +10% 攻击力，超时扣 15% 当前血并吐瓜皮震退小怪）；
## - 事件 I：万响鞭炮闹新春（场内刷出 5 串挂红鞭炮，靠近引爆触发 230px 连环爆破清弹幕，全引爆奖励 +45 金与永久 +10% 攻击力）；
## - 事件 J：天降新春红包雨（14s 持续撒落发光大红包，捡取回血+金币+奥义，集齐 6 个额外爆出 +50 压岁大奖）。

enum EventKind {
	NONE = 0,
	CAPTURE_ZONE = 1,
	OVERTIME_RUSH = 2,
	BLACK_MARKET = 3,
	GAMBLE_ALTAR = 4,
	BOSS_INSPECTION = 5,
	BARGAIN_CHEST = 6,
	PANTRY_SAFE_ZONE = 7,
	WATERMELON_CHALLENGE = 8,
	NEW_YEAR_FIRECRACKERS = 9,
	NEW_YEAR_RED_ENVELOPE_RAIN = 10,
}

const FIRST_EVENT_MIN_SEC: float = 20.0
const FIRST_EVENT_MAX_SEC: float = 26.0
const MIN_INTERVAL_SEC: float = 30.0
const MAX_INTERVAL_SEC: float = 40.0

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

# 买瓜突发挑战（25 秒切 5 西瓜）参数
const WATERMELON_COUNT: int = 5
const WATERMELON_DURATION_SEC: float = 25.0
const WATERMELON_WIN_ATK_BONUS: float = 0.10
const WATERMELON_WIN_BONUS_GOLD: int = 35
const WATERMELON_FAIL_HP_LOSS_RATIO: float = 0.15
const WATERMELON_FAIL_RIND_PUSH_RADIUS_PX: float = 240.0
const WATERMELON_TOUCH_SLICE_RADIUS_PX: float = 54.0

# 新春万响鞭炮突发事件参数
const FIRECRACKER_STRING_COUNT: int = 5
const FIRECRACKER_EVENT_DURATION_SEC: float = 22.0
const FIRECRACKER_IGNITE_RADIUS_PX: float = 68.0
const FIRECRACKER_BLAST_RADIUS_PX: float = 230.0
const FIRECRACKER_BLAST_DAMAGE: float = 135.0
const FIRECRACKER_FINALE_GOLD: int = 45
const FIRECRACKER_FINALE_ATK_BONUS: float = 0.10

# 新春天降红包雨突发事件参数
const RED_ENVELOPE_DURATION_SEC: float = 14.0
const RED_ENVELOPE_TARGET_COUNT: int = 6
const RED_ENVELOPE_SPAWN_INTERVAL_SEC: float = 1.25
const RED_ENVELOPE_PICKUP_RADIUS_PX: float = 60.0
const RED_ENVELOPE_GOLD_EACH: int = 12
const RED_ENVELOPE_HEAL_EACH: float = 8.0
const RED_ENVELOPE_ULT_EACH: float = 8.0
const RED_ENVELOPE_JACKPOT_GOLD: int = 50

# 右侧滑入式事件提示条动画参数（从右侧冒出 -> 停顿 3.6s -> 慢慢推回右侧消失）
const SLIDE_BANNER_IN_SEC: float = 0.38
const SLIDE_BANNER_HOLD_SEC: float = 3.6
const SLIDE_BANNER_OUT_SEC: float = 0.65

# 跟随主角头顶演出的事件人物抠图持续时长（实机实时秒数，暂停时自动冻结，不受 2 倍速加速挤压）
const MELON_START_CAMEO_SEC: float = 2.60
const MELON_WIN_CAMEO_SEC: float = 3.20
const MELON_ATTACK_CAMEO_SEC: float = 2.95
const BOSS_ANGRY_CAMEO_SEC: float = 2.85

class _FloatingCameoEntry extends RefCounted:
	var root: Node2D = null
	var visual: Node2D = null
	var base_offset: Vector2 = Vector2.ZERO
	var lunge_start_offset: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var total_sec: float = 2.80
	var fade_sec: float = 0.50
	var mode: int = 0 # 0=pop_hold, 1=shake_hold, 2=lunge_shake_hold
const SLIDE_BANNER_WIDTH_PX: float = 470.0
const SLIDE_BANNER_HEIGHT_PX: float = 88.0

const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _TEX_BOSS_CAM_PATH: String = "res://assets/art/vfx_evt_boss_cam.svg"
const _TEX_BOSS_WATCH_PATH: String = "res://assets/art/vfx_evt_boss_inspect_watch.png"
const _TEX_BOSS_ANGRY_PATH: String = "res://assets/art/vfx_evt_boss_inspect_angry.png"
const _TEX_BARGAIN_CHEST_PATH: String = "res://assets/art/vfx_evt_bargain_chest.png"
const _TEX_PANTRY_COFFEE_PATH: String = "res://assets/art/vfx_evt_pantry_coffee.png"
const _TEX_BLACK_MARKET_PATH: String = "res://assets/art/evt_black_market_booth.png"
const _TEX_GAMBLE_ALTAR_PATH: String = "res://assets/art/evt_gamble_altar.png"
const _TEX_AIRDROP_CRATE_PATH: String = "res://assets/art/evt_airdrop_crate.png"
const _TEX_NY_FIRECRACKER_PATH: String = "res://assets/art/vfx_evt_ny_firecracker.png"
const _TEX_NY_RED_ENVELOPE_PATH: String = "res://assets/art/vfx_evt_ny_red_envelope.png"
const _TEX_MELON_START_PATH: String = "res://assets/art/vfx_evt_melon_start.png"
const _TEX_MELON_WIN_PATH: String = "res://assets/art/vfx_evt_melon_win.png"
const _TEX_MELON_ATTACK_PATH: String = "res://assets/art/vfx_evt_melon_attack.png"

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

var _next_event_timer: float = 22.0
var _events_triggered_count: int = 0
var _active_kind: EventKind = EventKind.NONE
var _last_kind: EventKind = EventKind.NONE
var _event_time_left: float = 0.0
var _capture_progress: float = 0.0
var _prop_node: Node2D = null
var _guide_arrow_node: Node2D = null
var _prop_phase: float = 0.0
var _rush_enemies: Array[EnemyBase] = []
var _next_market_milestone_idx: int = 0

# 新事件运行态字段
var _boss_phase: int = 0 # 0=无, 1=黄灯预警倒计时, 2=红灯1.5s不动检测
var _boss_phase_timer: float = 0.0
var _boss_red_anchor_pos: Vector2 = Vector2.ZERO
var _boss_xp_buff_timer: float = 0.0
var _last_boss_inspection_passed: bool = false
var _last_boss_angry_vfx_spawned: bool = false
var _boss_monitor_layer: CanvasLayer = null
var _boss_monitor_style: StyleBoxFlat = null
var _boss_monitor_label: Label = null
var _boss_edge_canvas: Control = null

var _bargain_chest: BargainChestTarget = null
var _last_bargain_reward_type: StringName = &""

var _pantry_progress: float = 0.0
var _last_pantry_cleared_bullets: int = 0

var _watermelons: Array[WatermelonTarget] = []
var _watermelons_sliced: int = 0
var _last_watermelon_succeeded: bool = false
var _last_watermelon_start_vfx_spawned: bool = false
var _last_watermelon_win_vfx_spawned: bool = false
var _last_watermelon_attack_vfx_spawned: bool = false

# 新春鞭炮 & 红包雨运行态
var _firecracker_nodes: Array[Node2D] = []
var _firecrackers_ignited: int = 0
var _firecracker_cleared_bullets_total: int = 0
var _red_envelope_nodes: Array[Node2D] = []
var _red_envelopes_collected: int = 0
var _red_envelope_spawn_timer: float = 0.0

# 右侧滑入式高显眼事件横幅
var _slide_banner_layer: CanvasLayer = null
var _slide_banner_panel: PanelContainer = null
var _slide_banner_tween: Tween = null
var _last_slide_banner_title: String = ""
var _floating_cameos: Array[_FloatingCameoEntry] = []

var _tex_boss_cam: Texture2D = null
var _tex_boss_watch: Texture2D = null
var _tex_boss_angry: Texture2D = null
var _tex_bargain_chest: Texture2D = null
var _tex_pantry_coffee: Texture2D = null
var _tex_melon_start: Texture2D = null
var _tex_melon_win: Texture2D = null
var _tex_melon_attack: Texture2D = null
var _tex_black_market: Texture2D = null
var _tex_gamble_altar: Texture2D = null
var _tex_airdrop_crate: Texture2D = null
var _tex_ny_firecracker: Texture2D = null
var _tex_ny_red_envelope: Texture2D = null

func _ready() -> void:
	_rng.randomize()
	_next_event_timer = _rng.randf_range(FIRST_EVENT_MIN_SEC, FIRST_EVENT_MAX_SEC)
	_tex_boss_cam = _load_event_texture(_TEX_BOSS_CAM_PATH)
	_tex_boss_watch = _load_event_texture(_TEX_BOSS_WATCH_PATH)
	_tex_boss_angry = _load_event_texture(_TEX_BOSS_ANGRY_PATH)
	_tex_bargain_chest = _load_event_texture(_TEX_BARGAIN_CHEST_PATH)
	_tex_pantry_coffee = _load_event_texture(_TEX_PANTRY_COFFEE_PATH)
	_tex_black_market = _load_event_texture(_TEX_BLACK_MARKET_PATH)
	_tex_gamble_altar = _load_event_texture(_TEX_GAMBLE_ALTAR_PATH)
	_tex_airdrop_crate = _load_event_texture(_TEX_AIRDROP_CRATE_PATH)
	_tex_ny_firecracker = _load_event_texture(_TEX_NY_FIRECRACKER_PATH)
	_tex_ny_red_envelope = _load_event_texture(_TEX_NY_RED_ENVELOPE_PATH)
	_tex_melon_start = _load_event_texture(_TEX_MELON_START_PATH)
	_tex_melon_win = _load_event_texture(_TEX_MELON_WIN_PATH)
	_tex_melon_attack = _load_event_texture(_TEX_MELON_ATTACK_PATH)

static func _load_event_texture(res_path: String) -> Texture2D:
	return PlaceholderArt.get_prewarmed_vfx_texture(res_path)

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
	_clear_floating_cameos()
	_clear_slide_banner()
	if _level_up_manager != null:
		_level_up_manager.event_xp_multiplier = 1.0
		_level_up_manager.event_gold_multiplier = 1.0
	_last_kind = EventKind.NONE
	_events_triggered_count = 0
	_next_market_milestone_idx = 0
	_last_boss_inspection_passed = false
	_last_boss_angry_vfx_spawned = false
	_last_bargain_reward_type = &""
	_last_pantry_cleared_bullets = 0
	_watermelons_sliced = 0
	_last_watermelon_succeeded = false
	_last_watermelon_start_vfx_spawned = false
	_last_watermelon_win_vfx_spawned = false
	_last_watermelon_attack_vfx_spawned = false
	_firecrackers_ignited = 0
	_firecracker_cleared_bullets_total = 0
	_red_envelopes_collected = 0
	_red_envelope_spawn_timer = 0.0
	_last_slide_banner_title = ""
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		_next_event_timer = _rng.randf_range(14.0, 18.0)
	else:
		_next_event_timer = _rng.randf_range(FIRST_EVENT_MIN_SEC, FIRST_EVENT_MAX_SEC)

func _exit_tree() -> void:
	_clear_floating_cameos()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	if not TimeManager.is_paused():
		step_floating_cameos(real_delta)
	if not enabled or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_events(combat_delta)

## 按实机真实秒数推进跟随主角的人物抠图特写（暂停时冻结，2 倍速下亦保持完整观赏时长）。
func step_floating_cameos(dt: float) -> void:
	var step_dt: float = maxf(dt, 0.0)
	var alive_list: Array[_FloatingCameoEntry] = []
	for entry: _FloatingCameoEntry in _floating_cameos:
		if entry == null or entry.root == null or not is_instance_valid(entry.root) or entry.root.is_queued_for_deletion():
			continue
		if _player != null and is_instance_valid(_player):
			entry.root.position = _player.global_position + entry.base_offset
		if step_dt > 0.0:
			entry.elapsed += step_dt
		if entry.elapsed >= entry.total_sec:
			entry.root.queue_free()
			continue
		_apply_floating_cameo_pose(entry)
		alive_list.append(entry)
	_floating_cameos = alive_list

func _sync_floating_cameo_positions() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for entry: _FloatingCameoEntry in _floating_cameos:
		if entry != null and entry.root != null and is_instance_valid(entry.root) and not entry.root.is_queued_for_deletion():
			entry.root.position = _player.global_position + entry.base_offset

func _apply_floating_cameo_pose(entry: _FloatingCameoEntry) -> void:
	if entry.visual == null or not is_instance_valid(entry.visual):
		return
	var t: float = entry.elapsed
	var fade_start: float = maxf(entry.total_sec - entry.fade_sec, 0.10)
	var alpha: float = 1.0
	if t > fade_start:
		var fu: float = clampf((t - fade_start) / maxf(entry.fade_sec, 0.01), 0.0, 1.0)
		alpha = 1.0 - fu * fu
	var local_pos: Vector2 = Vector2.ZERO
	var sc: float = 1.0
	match entry.mode:
		0:
			# 弹性放大亮相 -> 柔和上下呼吸漂浮展示 -> 尾声平滑淡出
			if t < 0.16:
				var p: float = t / 0.16
				sc = lerpf(0.28, 1.18, 1.0 - pow(1.0 - p, 3.0))
			elif t < 0.28:
				sc = lerpf(1.18, 1.0, (t - 0.16) / 0.12)
			else:
				sc = 1.0 + sin((t - 0.28) * 5.0) * 0.025
				local_pos.y = sin((t - 0.28) * 4.5) * 4.5
		1:
			# 老板抓包暴怒：瞬间炸出 -> 0.26s 高频震颤 -> 怒目定格悬停 -> 淡出
			if t < 0.12:
				var p: float = t / 0.12
				sc = lerpf(0.32, 1.24, 1.0 - pow(1.0 - p, 3.0))
			elif t < 0.38:
				var su: float = (t - 0.12) / 0.26
				var damp: float = 1.0 - su * 0.35
				sc = 1.24
				local_pos = Vector2(sin(su * TAU * 3.5) * 11.0 * damp, cos(su * TAU * 2.5) * 4.5 * damp)
			elif t < 0.56:
				sc = lerpf(1.24, 1.08, (t - 0.38) / 0.18)
			else:
				sc = 1.08 + sin((t - 0.56) * 8.0) * 0.02
				local_pos.x = sin((t - 0.56) * 20.0) * 1.4
		2:
			# 买瓜超时突袭：0.14s 侧方高速扑杀 -> 0.26s 狂暴震颤 -> 清晰定格威慑 -> 淡出
			if t < 0.14:
				var p: float = t / 0.14
				var ease_out: float = 1.0 - pow(1.0 - p, 3.5)
				local_pos = entry.lunge_start_offset.lerp(Vector2.ZERO, ease_out)
				sc = lerpf(0.45, 1.26, ease_out)
			elif t < 0.40:
				var su: float = (t - 0.14) / 0.26
				var damp: float = 1.0 - su * 0.30
				sc = 1.26
				local_pos = Vector2(sin(su * TAU * 4.0) * 14.0 * damp, cos(su * TAU * 3.0) * 6.0 * damp)
			elif t < 0.58:
				sc = lerpf(1.26, 1.10, (t - 0.40) / 0.18)
			else:
				sc = 1.10 + sin((t - 0.58) * 7.5) * 0.025
				local_pos = Vector2(sin((t - 0.58) * 18.0) * 1.8, sin((t - 0.58) * 4.2) * 3.5)
	entry.visual.position = local_pos
	entry.visual.scale = Vector2(sc, sc)
	entry.visual.modulate = Color(1.0, 1.0, 1.0, alpha)

func _register_floating_cameo(
	root: Node2D,
	visual: Node2D,
	base_offset: Vector2,
	total_sec: float,
	fade_sec: float,
	mode: int,
	lunge_start_offset: Vector2 = Vector2.ZERO
) -> void:
	var entry: _FloatingCameoEntry = _FloatingCameoEntry.new()
	entry.root = root
	entry.visual = visual
	entry.base_offset = base_offset
	entry.lunge_start_offset = lunge_start_offset
	entry.total_sec = maxf(total_sec, 0.50)
	entry.fade_sec = clampf(fade_sec, 0.15, entry.total_sec * 0.45)
	entry.mode = mode
	_floating_cameos.append(entry)
	_apply_floating_cameo_pose(entry)

func _clear_floating_cameos() -> void:
	for entry: _FloatingCameoEntry in _floating_cameos:
		if entry != null and entry.root != null and is_instance_valid(entry.root) and not entry.root.is_queued_for_deletion():
			entry.root.queue_free()
	_floating_cameos.clear()

## 返回当前仍在场上播出的事件人物特写根节点列表（供测试验证停留时长与跟人状态）。
func get_active_floating_cameos() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for entry: _FloatingCameoEntry in _floating_cameos:
		if entry != null and entry.root != null and is_instance_valid(entry.root) and not entry.root.is_queued_for_deletion():
			out.append(entry.root)
	return out

## 按战斗逻辑时间步长推进突发事件调度与活跃事件状态（实机与单元测试共用）。
func step_events(combat_delta: float) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	_sync_floating_cameo_positions()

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
	_update_guide_arrow()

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
		EventKind.WATERMELON_CHALLENGE:
			_step_watermelon_challenge(dt)
		EventKind.NEW_YEAR_FIRECRACKERS:
			_step_new_year_firecrackers(dt)
		EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
			_step_new_year_red_envelopes(dt)

## 立即手动触发指定突发事件（供随机调度与自动化测试调用）。
func trigger_event(kind: EventKind) -> bool:
	if kind == EventKind.NONE or _player == null or not is_instance_valid(_player):
		return false
	_cleanup_active_event()
	_active_kind = kind
	_last_kind = kind
	_events_triggered_count += 1
	_prop_phase = 0.0
	_capture_progress = 0.0
	_pantry_progress = 0.0

	match kind:
		EventKind.CAPTURE_ZONE:
			_event_time_left = CAPTURE_LIFETIME_SEC
			_spawn_capture_zone_prop()
			_spawn_guide_arrow()
			_show_right_slide_banner("📡 摸鱼空投圈降临！", "站圈 4 秒赢取 +45 金币、8 颗高额经验与回血！", Color(0.24, 0.96, 1.0, 1.0), null)
			event_started.emit(kind, "📡 突发事件：摸鱼空投圈降临！站圈 4 秒赢取暴富补给！", CAPTURE_LIFETIME_SEC)
			return true
		EventKind.OVERTIME_RUSH:
			_event_time_left = RUSH_DURATION_SEC
			_start_overtime_rush()
			_show_right_slide_banner("🔥 全员红温潮来袭！", "12 秒内经验与金币收益 ×1.8 倍，结束触发全图磁铁！", Color(1.0, 0.36, 0.28, 1.0), null)
			event_started.emit(kind, "🔥 突发事件：全员红温潮！12 秒内经验与金币收益 ×1.8 倍！", RUSH_DURATION_SEC)
			return true
		EventKind.BLACK_MARKET:
			_event_time_left = MARKET_LIFETIME_SEC
			_spawn_black_market_prop()
			_spawn_guide_arrow()
			_show_right_slide_banner("🕶 移动黑市空投！", "靠近消耗金币或黑市免单券兑换高阶遗物！", Color(0.84, 0.42, 1.0, 1.0), null)
			event_started.emit(kind, "🕶 突发事件：移动黑市贩卖机空投！靠近消耗金币兑换神装！", MARKET_LIFETIME_SEC)
			return true
		EventKind.GAMBLE_ALTAR:
			_event_time_left = ALTAR_LIFETIME_SEC
			_spawn_gamble_altar_prop()
			_spawn_guide_arrow()
			_show_right_slide_banner("⚖ 资本家赌命祭坛！", "靠近签署高风险高回报契约！", Color(1.0, 0.24, 0.44, 1.0), null)
			event_started.emit(kind, "⚖ 突发事件：资本家赌命祭坛降临！靠近签署高风险高回报契约！", ALTAR_LIFETIME_SEC)
			return true
		EventKind.BOSS_INSPECTION:
			_event_time_left = BOSS_WARN_SEC + BOSS_RED_LIGHT_SEC
			_start_boss_inspection()
			var watch_icon: Texture2D = _tex_boss_watch if _tex_boss_watch != null else _tex_boss_cam
			_show_right_slide_banner("👀 老板查岗（123木头人）！", "2.5s 后亮红灯！红灯 1.5s 原地别动拿双倍经验+护盾，乱动直接被抓！", Color(1.0, 0.22, 0.32, 1.0), watch_icon)
			event_started.emit(kind, "👀 老板查岗！2.5 秒后红灯亮起，红灯 1.5s 原地装忙不动赢双倍经验+护盾！", _event_time_left)
			return true
		EventKind.BARGAIN_CHEST:
			_event_time_left = BARGAIN_LIFETIME_SEC
			_spawn_bargain_chest()
			_spawn_guide_arrow()
			_show_right_slide_banner("🪓 砍一刀巨型金箱（99.99%）！", "15 秒内高频连击砍爆最后 0.01%，必掉超武前置遗物或黑市免单券！", Color(1.0, 0.84, 0.20, 1.0), _tex_bargain_chest)
			event_started.emit(kind, "🪓 砍一刀宝箱空降！15 秒内高频连击砍爆最后 0.01%，必掉超武前置遗物或黑市免单券！", BARGAIN_LIFETIME_SEC)
			return true
		EventKind.PANTRY_SAFE_ZONE:
			_event_time_left = PANTRY_LIFETIME_SEC
			_spawn_pantry_safe_zone_prop()
			_spawn_guide_arrow()
			_show_right_slide_banner("☕ 茶水间摸鱼安全区刷新！", "圈内待满 6 秒直接清空全场敌方弹幕并爆 +95 大量金币！", Color(0.24, 1.0, 0.68, 1.0), _tex_pantry_coffee)
			event_started.emit(kind, "☕ 加班倒计时：茶水间摸鱼圈刷新！圈内待满 6 秒清空敌方弹幕并爆大量金币！", PANTRY_LIFETIME_SEC)
			return true
		EventKind.WATERMELON_CHALLENGE:
			_event_time_left = WATERMELON_DURATION_SEC
			_spawn_watermelon_challenge()
			_spawn_guide_arrow()
			_show_right_slide_banner("🍉 突发事件：这瓜保熟吗？", "25 秒内切完 5 个西瓜永久攻击 +10%% 并 +35 金；超时扣 15%% 当前血并吐瓜皮震退小怪！", Color(0.26, 0.96, 0.46, 1.0), _tex_melon_start)
			event_started.emit(kind, "🍉 买瓜突发：25 秒内切完地图 5 个西瓜！切完永久 +10% 攻 +35 金，超时扣 15% 当前血并吐瓜皮！", WATERMELON_DURATION_SEC)
			return true
		EventKind.NEW_YEAR_FIRECRACKERS:
			_event_time_left = FIRECRACKER_EVENT_DURATION_SEC
			_spawn_new_year_firecrackers()
			_spawn_guide_arrow()
			_show_right_slide_banner("🧨 突发事件：万响鞭炮闹新春！", "22 秒内靠近引爆 5 串红鞭炮清弹幕轰敌！全引爆赢 +45 金与永久 +10% 攻击！", Color(1.0, 0.30, 0.22, 1.0), null)
			event_started.emit(kind, "🧨 万响鞭炮闹新春！靠近引爆 5 串挂红鞭炮清弹幕重创敌群！", FIRECRACKER_EVENT_DURATION_SEC)
			return true
		EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
			_event_time_left = RED_ENVELOPE_DURATION_SEC
			_start_new_year_red_envelope_rain()
			_spawn_guide_arrow()
			_show_right_slide_banner("🧧 突发事件：天降新春红包雨！", "14 秒内抢拾发光红包回血+金币+奥义！抢满 6 个再送 +50 压岁大奖！", Color(1.0, 0.82, 0.22, 1.0), null)
			event_started.emit(kind, "🧧 天降新春红包雨！拾取发光红包回血+金币+奥义，集齐 6 个爆 +50 大奖！", RED_ENVELOPE_DURATION_SEC)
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

## 返回老板查岗倒计时盯防人物抠图纹理（新素材1）。
func get_boss_watch_texture() -> Texture2D:
	return _tex_boss_watch

## 返回老板查岗红灯乱动抓包暴怒抠图纹理（新素材2）。
func get_boss_angry_texture() -> Texture2D:
	return _tex_boss_angry

## 返回最近一次老板查岗是否触发了新素材2暴怒抓包特写演出。
func was_boss_angry_catch_vfx_spawned() -> bool:
	return _last_boss_angry_vfx_spawned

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

## 返回当前活跃的待切西瓜目标列表。
func get_watermelon_targets() -> Array[WatermelonTarget]:
	var alive: Array[WatermelonTarget] = []
	for m: WatermelonTarget in _watermelons:
		if m != null and is_instance_valid(m) and not m.is_dead:
			alive.append(m)
	return alive

## 返回本次买瓜突发事件已切掉的西瓜数量（0..5）。
func get_watermelons_sliced_count() -> int:
	return _watermelons_sliced

## 返回买瓜突发开场（新素材3）/ 切完胜利（新素材4）/ 超时劈砍（新素材5）人物抠图纹理。
func get_watermelon_start_texture() -> Texture2D:
	return _tex_melon_start

func get_watermelon_win_texture() -> Texture2D:
	return _tex_melon_win

func get_watermelon_attack_texture() -> Texture2D:
	return _tex_melon_attack

func did_last_watermelon_succeed() -> bool:
	return _last_watermelon_succeeded

func was_watermelon_start_vfx_spawned() -> bool:
	return _last_watermelon_start_vfx_spawned

func was_watermelon_win_vfx_spawned() -> bool:
	return _last_watermelon_win_vfx_spawned

func was_watermelon_attack_vfx_spawned() -> bool:
	return _last_watermelon_attack_vfx_spawned

## 返回当前活跃的待引爆鞭炮串节点列表（供测试与指引使用）。
func get_firecracker_nodes() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for fc: Node2D in _firecracker_nodes:
		if fc != null and is_instance_valid(fc) and not fc.is_queued_for_deletion():
			alive.append(fc)
	return alive

func get_firecrackers_ignited_count() -> int:
	return _firecrackers_ignited

## 返回最近一次新春鞭炮事件累计震碎的敌方弹幕总数（供测试验证）。
func get_firecracker_cleared_bullets_total() -> int:
	return _firecracker_cleared_bullets_total

## 返回当前活跃的发光红包节点列表（供测试与指引使用）。
func get_red_envelope_nodes() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for env: Node2D in _red_envelope_nodes:
		if env != null and is_instance_valid(env) and not env.is_queued_for_deletion():
			alive.append(env)
	return alive

func get_red_envelopes_collected_count() -> int:
	return _red_envelopes_collected

## 返回右侧滑入式事件提示条当前是否可见（供测试验证）。
func is_slide_banner_visible() -> bool:
	return _slide_banner_panel != null and is_instance_valid(_slide_banner_panel) and _slide_banner_panel.visible

## 返回最近一次右侧滑入式提示条标题（供测试验证）。
func get_last_slide_banner_title() -> String:
	return _last_slide_banner_title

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
		EventKind.WATERMELON_CHALLENGE:
			return "🍉 买瓜突发 · 已切 %d/%d 个西瓜（切完+10%%攻+35金 / 超时-15%%当前血） |  剩余 %.1fs" % [_watermelons_sliced, WATERMELON_COUNT, _event_time_left]
		EventKind.NEW_YEAR_FIRECRACKERS:
			return "🧨 万响鞭炮闹新春 · 已引爆 %d/%d 串（清弹幕+爆破） |  剩余 %.1fs" % [_firecrackers_ignited, FIRECRACKER_STRING_COUNT, _event_time_left]
		EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
			return "🧧 天降新春红包雨 · 已抢 %d/%d 个（回血+金币+奥义） |  剩余 %.1fs" % [_red_envelopes_collected, RED_ENVELOPE_TARGET_COUNT, _event_time_left]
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
	if _run_state == null or not RunConfig.is_10m_duration():
		return false
	if _next_market_milestone_idx >= STANDARD_10M_MARKET_MILESTONES.size():
		return false
	return _run_state.elapsed_sec >= STANDARD_10M_MARKET_MILESTONES[_next_market_milestone_idx]

func _trigger_random_non_repeating() -> void:
	var pool: Array[EventKind] = []
	if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		# 新春不夜城优先高频率触发「万响鞭炮闹新春」与「天降新春红包雨」
		if _events_triggered_count < 2:
			pool = [
				EventKind.NEW_YEAR_FIRECRACKERS,
				EventKind.NEW_YEAR_RED_ENVELOPE_RAIN,
			]
		else:
			pool = [
				EventKind.NEW_YEAR_FIRECRACKERS,
				EventKind.NEW_YEAR_FIRECRACKERS,
				EventKind.NEW_YEAR_FIRECRACKERS,
				EventKind.NEW_YEAR_RED_ENVELOPE_RAIN,
				EventKind.NEW_YEAR_RED_ENVELOPE_RAIN,
				EventKind.NEW_YEAR_RED_ENVELOPE_RAIN,
				EventKind.BARGAIN_CHEST,
				EventKind.PANTRY_SAFE_ZONE,
				EventKind.BLACK_MARKET,
				EventKind.OVERTIME_RUSH,
			]
	elif _events_triggered_count < 2:
		# 前 2 次随机事件优先从三大特色梗玩法中不重复抽取，确保每局都能高频体验到新玩法
		pool = [
			EventKind.BOSS_INSPECTION,
			EventKind.BARGAIN_CHEST,
			EventKind.PANTRY_SAFE_ZONE,
			EventKind.WATERMELON_CHALLENGE,
		]
	else:
		# 后续全池轮换，特色梗玩法拥有双倍权重
		pool = [
			EventKind.CAPTURE_ZONE,
			EventKind.OVERTIME_RUSH,
			EventKind.BLACK_MARKET,
			EventKind.GAMBLE_ALTAR,
			EventKind.BOSS_INSPECTION,
			EventKind.BOSS_INSPECTION,
			EventKind.BARGAIN_CHEST,
			EventKind.BARGAIN_CHEST,
			EventKind.PANTRY_SAFE_ZONE,
			EventKind.PANTRY_SAFE_ZONE,
			EventKind.WATERMELON_CHALLENGE,
			EventKind.WATERMELON_CHALLENGE,
		]
	if _last_kind != EventKind.NONE:
		while pool.has(_last_kind):
			pool.erase(_last_kind)
	if pool.is_empty():
		pool = [EventKind.NEW_YEAR_FIRECRACKERS, EventKind.NEW_YEAR_RED_ENVELOPE_RAIN] if RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY else [EventKind.BOSS_INSPECTION, EventKind.BARGAIN_CHEST, EventKind.PANTRY_SAFE_ZONE, EventKind.WATERMELON_CHALLENGE]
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
		_show_right_slide_banner("🎉 摸鱼空投占领成功！", "获得 +%d 金币、8 颗高额经验晶体与 +20%% 生命回复！" % CAPTURE_REWARD_GOLD, Color(0.24, 0.96, 1.0, 1.0), null)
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
		pos = StageWallObstacle.find_safe_open_position(pos, enemy.get_hit_radius_px() + 14.0, _player.global_position, limit)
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
		_show_right_slide_banner("🧲 全员红温潮结算！", "已触发全图经验磁铁，吸引 %d 颗经验晶体！" % sucked, Color(1.0, 0.44, 0.30, 1.0), null)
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
	_last_boss_angry_vfx_spawned = false

	var node: Node2D = Node2D.new()
	node.name = "BossInspectionProp"
	node.position = _player.global_position
	node.z_index = 70
	node.draw.connect(_on_boss_inspection_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()
	_spawn_boss_monitor_ui()
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(_player.global_position, 200.0, Color(0.95, 0.78, 0.24, 0.78), Color(0.88, 0.24, 0.30, 0.68), 0.42)
		VFXManager.trigger_screen_flash(0.06, 0.08, Color(0.96, 0.78, 0.22, 1.0))
		VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -86.0), "📹 老板查岗!", Color(1.0, 0.88, 0.24, 1.0), 34)
		AudioManager.play_sfx(&"sfx_hit_crit", 0.04, 1.0, 0.04)

func _step_boss_inspection(dt: float) -> void:
	if _prop_node != null and is_instance_valid(_prop_node):
		_prop_node.position = _player.global_position
		_prop_node.queue_redraw()

	_boss_phase_timer = maxf(_boss_phase_timer - dt, 0.0)
	if _boss_phase == 1:
		if _boss_phase_timer <= 0.0001:
			_boss_phase = 2
			_boss_phase_timer = BOSS_RED_LIGHT_SEC
			_boss_red_anchor_pos = _player.global_position
			if is_inside_tree():
				VFXManager.spawn_aura_pulse(_player.global_position, 240.0, Color(0.94, 0.18, 0.26, 0.82), Color(0.96, 0.80, 0.26, 0.70), 0.38)
				VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -90.0), "🚨 红灯! 别动!", Color(1.0, 0.22, 0.34, 1.0), 36)
				VFXManager.trigger_screen_flash(0.09, 0.10, Color(0.94, 0.16, 0.24, 1.0))
				VFXManager.add_camera_trauma(0.24)
				AudioManager.play_sfx(&"sfx_hit_super_crit", 0.03, 0.5, 0.04)
		_refresh_boss_monitor_ui()
		return

	_refresh_boss_monitor_ui()

	if _boss_phase == 2:
		var moved_dist: float = _player.global_position.distance_to(_boss_red_anchor_pos)
		var speed_now: float = _player.velocity.length()
		if moved_dist > BOSS_MOVE_TOLERANCE_PX or speed_now > BOSS_MOVE_SPEED_THRESHOLD:
			# 红灯期乱动 -> 切换为新素材2暴怒抓包特写 + 老板激光点名惩罚！
			var hit_pos: Vector2 = _player.global_position
			var dmg: float = maxf(_player.max_hp * BOSS_LASER_DAMAGE_RATIO, BOSS_LASER_MIN_DAMAGE)
			_player.take_damage(dmg, &"event_boss_laser")
			_spawn_boss_laser_vfx(hit_pos)
			_spawn_boss_angry_catch_vfx(hit_pos)
			if is_inside_tree():
				VFXManager.spawn_comic_pop(hit_pos + Vector2(0.0, -96.0), "摸鱼被抓! 还敢乱动!", Color(1.0, 0.20, 0.30, 1.0), 36)
				VFXManager.spawn_hit_spark(hit_pos, Color(0.98, 0.26, 0.32, 1.0), 1.45)
				VFXManager.trigger_screen_flash(0.11, 0.11, Color(0.94, 0.16, 0.22, 1.0))
				VFXManager.add_camera_trauma(0.42)
				AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 1.5, 0.04)
			_last_boss_inspection_passed = false
			_cleanup_active_event()
			_schedule_next_event()
			var angry_icon: Texture2D = _tex_boss_angry if _tex_boss_angry != null else _tex_boss_cam
			_show_right_slide_banner("🤬 查岗被抓！还敢乱动！", "红灯期乱动被老板当场抓包激光扣血，下次记得装忙别动！", Color(1.0, 0.18, 0.28, 1.0), angry_icon)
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
				VFXManager.spawn_aura_pulse(pos, 220.0, Color(0.26, 1.0, 0.68, 0.98), Color(1.0, 0.88, 0.24, 0.96), 0.50)
				VFXManager.spawn_comic_pop(pos + Vector2(0.0, -84.0), "装忙成功! 2×XP+护盾", Color(0.32, 1.0, 0.72, 1.0), 32)
				AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.04)
			_last_boss_inspection_passed = true
			SaveManager.unlock_achievement("boss_inspection_pro")
			_cleanup_active_event()
			_schedule_next_event()
			var pass_icon: Texture2D = _tex_boss_watch if _tex_boss_watch != null else _tex_boss_cam
			_show_right_slide_banner("🛡️ 老板查岗通过！", "原地装忙成功：获得 12s 双倍经验 ×2.0 + 45 点临时护盾！", Color(0.26, 1.0, 0.68, 1.0), pass_icon)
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
	laser.z_index = 85
	laser.draw.connect(func() -> void:
		# 细腻聚焦红光束 + 接地焦痕环（去除刺眼大块白底光柱）
		var outer: PackedVector2Array = PackedVector2Array([
			Vector2(-16.0, -560.0),
			Vector2(16.0, -560.0),
			Vector2(24.0, 14.0),
			Vector2(-24.0, 14.0),
		])
		var inner: PackedVector2Array = PackedVector2Array([
			Vector2(-5.0, -560.0),
			Vector2(5.0, -560.0),
			Vector2(7.0, 14.0),
			Vector2(-7.0, 14.0),
		])
		laser.draw_colored_polygon(outer, Color(0.92, 0.18, 0.24, 0.42))
		laser.draw_colored_polygon(inner, Color(1.0, 0.72, 0.72, 0.84))
		laser.draw_set_transform(Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.46))
		laser.draw_circle(Vector2.ZERO, 38.0, Color(0.10, 0.03, 0.04, 0.48))
		laser.draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 32, Color(0.96, 0.24, 0.30, 0.78), 2.6, true)
		laser.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	var host: Node = _props_container if _props_container != null else self
	host.add_child(laser)
	laser.queue_redraw()
	var tw: Tween = laser.create_tween()
	tw.tween_property(laser, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_callback(laser.queue_free)

## 红灯期乱动被抓时，在主角头顶弹射新素材2（暴怒指镜人物抠图）进行跟随震颤与定格特写演出。
func _spawn_boss_angry_catch_vfx(target_pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var tex: Texture2D = _tex_boss_angry if _tex_boss_angry != null else _tex_boss_watch
	if tex == null:
		return
	_last_boss_angry_vfx_spawned = true

	var base_offset: Vector2 = Vector2(0.0, -162.0)
	var pop_root: Node2D = Node2D.new()
	pop_root.name = "BossInspectionAngryCatchVFX"
	pop_root.position = target_pos + base_offset
	pop_root.z_index = 92

	var visual: Node2D = Node2D.new()
	visual.name = "Visual"
	pop_root.add_child(visual)

	# 底层猩红漫画冲击爆发光环
	var burst_bg: Node2D = Node2D.new()
	burst_bg.draw.connect(func() -> void:
		burst_bg.draw_circle(Vector2.ZERO, 96.0, Color(1.0, 0.12, 0.24, 0.42))
		burst_bg.draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 36, Color(1.0, 0.24, 0.34, 0.96), 4.5, true)
		for i: int in range(12):
			var ang: float = TAU * float(i) / 12.0
			burst_bg.draw_line(
				Vector2.from_angle(ang) * 74.0,
				Vector2.from_angle(ang) * 116.0,
				Color(1.0, 0.88, 0.24, 0.90),
				3.2
			)
	)
	visual.add_child(burst_bg)
	burst_bg.queue_redraw()

	var spr: Sprite2D = Sprite2D.new()
	spr.texture = tex
	var w_tex: float = float(maxi(tex.get_width(), 1))
	var base_s: float = 176.0 / w_tex
	spr.scale = Vector2(base_s, base_s)
	visual.add_child(spr)

	var host: Node = _props_container if _props_container != null else self
	host.add_child(pop_root)
	_register_floating_cameo(pop_root, visual, base_offset, BOSS_ANGRY_CAMEO_SEC, 0.48, 1)

# ==============================================================================
# 事件 F：砍一刀宝箱（0.01% 血条）
# ==============================================================================
func _spawn_bargain_chest() -> void:
	_last_bargain_reward_type = &""
	var pos: Vector2 = _pick_nearby_pos(180.0, 280.0)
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
		VFXManager.spawn_aura_pulse(pos, 210.0, Color(0.96, 0.80, 0.26, 0.80), Color(0.90, 0.28, 0.34, 0.70), 0.48)
		VFXManager.spawn_hit_spark(pos, Color(0.98, 0.82, 0.32, 1.0), 1.35)
		VFXManager.trigger_screen_flash(0.06, 0.07, Color(0.96, 0.82, 0.28, 1.0))
		VFXManager.trigger_screen_shockwave(pos, 0.036, 0.32, Color(0.96, 0.80, 0.26, 1.0))
		VFXManager.spawn_comic_pop(pos + Vector2(0.0, -110.0), "🪓 砍一刀金箱 99.99%!", Color(1.0, 0.92, 0.26, 1.0), 32)
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.6, 0.04)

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
	SaveManager.unlock_achievement("bargain_chest_breaker")
	if _run_state != null:
		_run_state.gold += BARGAIN_BONUS_GOLD
	var granted_relic: RelicData = _grant_missing_evolution_key_relic()
	var summary: String = ""
	var banner_sub: String = ""
	if granted_relic != null:
		_last_bargain_reward_type = &"evolution_key_relic"
		var rname: String = granted_relic.display_name if not granted_relic.display_name.is_empty() else String(granted_relic.id)
		summary = "🪓 砍一刀成功！0.01%% 砍爆：必掉超武前置遗物【%s】 + %d 金币！" % [rname, BARGAIN_BONUS_GOLD]
		banner_sub = "掉落超武前置遗物【%s】 + %d 金币！" % [rname, BARGAIN_BONUS_GOLD]
	else:
		_last_bargain_reward_type = &"black_market_voucher"
		if _run_state != null:
			_run_state.black_market_free_vouchers += 1
		summary = "🪓 砍一刀成功！0.01%% 砍爆：获得【黑市免单券 ×1】 + %d 金币！" % BARGAIN_BONUS_GOLD
		banner_sub = "获得【黑市免单券 ×1】（黑市 0 金币白嫖）+ %d 金币！" % BARGAIN_BONUS_GOLD

	if is_inside_tree():
		VFXManager.spawn_aura_pulse(world_pos, 240.0, Color(0.98, 0.82, 0.26, 0.82), Color(0.92, 0.30, 0.38, 0.72), 0.50)
		VFXManager.spawn_hit_spark(world_pos, Color(0.98, 0.84, 0.34, 1.0), 1.50)
		VFXManager.trigger_screen_shockwave(world_pos, 0.045, 0.36, Color(0.96, 0.82, 0.26, 1.0))
		VFXManager.spawn_comic_pop(world_pos + Vector2(0.0, -86.0), "砍爆 0.01%!!", Color(1.0, 0.92, 0.28, 1.0), 36)
		VFXManager.add_camera_trauma(0.32)
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)

	_bargain_chest = null
	_prop_node = null
	_cleanup_active_event()
	_schedule_next_event()
	_show_right_slide_banner("🎉 砍爆 0.01% 金箱！", banner_sub, Color(1.0, 0.86, 0.22, 1.0), _tex_bargain_chest)
	event_completed.emit(EventKind.BARGAIN_CHEST, summary)

# ==============================================================================
# 事件 G：加班倒计时 / 茶水间摸鱼圈（待满 6s 清敌方弹幕 + 掉大量金币）
# ==============================================================================
func _spawn_pantry_safe_zone_prop() -> void:
	var pos: Vector2 = _pick_nearby_pos(220.0, 340.0)
	var node: Node2D = Node2D.new()
	node.name = "PantrySafeZoneProp"
	node.position = pos
	node.z_index = -8
	node.draw.connect(_on_pantry_safe_zone_draw.bind(node))
	if _props_container != null:
		_props_container.add_child(node)
	else:
		add_child(node)
	_prop_node = node
	node.queue_redraw()
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(pos, 220.0, Color(0.30, 0.88, 0.62, 0.76), Color(0.96, 0.82, 0.32, 0.68), 0.48)
		VFXManager.trigger_screen_flash(0.05, 0.07, Color(0.32, 0.88, 0.62, 1.0))
		VFXManager.spawn_comic_pop(pos + Vector2(0.0, -88.0), "☕ 茶水间摸鱼圈!", Color(0.32, 1.0, 0.72, 1.0), 32)
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.04)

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
			VFXManager.spawn_aura_pulse(zone_pos, 480.0, Color(0.30, 0.88, 0.64, 0.78), Color(0.96, 0.82, 0.30, 0.70), 0.52)
			VFXManager.spawn_hit_spark(zone_pos, Color(0.96, 0.82, 0.34, 1.0), 1.40)
			VFXManager.trigger_screen_shockwave(zone_pos, 0.048, 0.38, Color(0.32, 0.88, 0.66, 1.0))
			VFXManager.spawn_comic_pop(zone_pos + Vector2(0.0, -84.0), "摸鱼成功! 清弹幕 +%d金" % PANTRY_REWARD_GOLD, Color(0.32, 1.0, 0.74, 1.0), 34)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.8, 0.04)
		_cleanup_active_event()
		_schedule_next_event()
		_show_right_slide_banner("☕ 茶水间摸鱼成功！", "清空全场 %d 发敌方弹幕并爆出 +%d 摸鱼大金币！" % [cleared_bullets, PANTRY_REWARD_GOLD], Color(0.26, 1.0, 0.70, 1.0), _tex_pantry_coffee)
		event_completed.emit(
			EventKind.PANTRY_SAFE_ZONE,
			"☕ 茶水间摸鱼完成！清空 %d 发敌方弹幕并获得 +%d 摸鱼大金币！" % [cleared_bullets, PANTRY_REWARD_GOLD]
		)
		return

	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.PANTRY_SAFE_ZONE)

# ==============================================================================
# 事件 H：买瓜突发挑战（新素材3 开场 -> 25s 切 5 西瓜 -> 切完新素材4 +10%攻 / 超时新素材5 劈扣 15%当前血）
# ==============================================================================
func _spawn_watermelon_challenge() -> void:
	_watermelons.clear()
	_watermelons_sliced = 0
	_last_watermelon_succeeded = false
	_last_watermelon_start_vfx_spawned = false
	_last_watermelon_win_vfx_spawned = false
	_last_watermelon_attack_vfx_spawned = false

	var limit: float = maxf(arena_half_px - 200.0, 240.0)
	var chosen_positions: Array[Vector2] = []
	for idx: int in range(WATERMELON_COUNT):
		var pos: Vector2 = Vector2.ZERO
		var placed: bool = false
		for _attempt: int in range(28):
			var base_ang: float = (TAU * float(idx) / float(WATERMELON_COUNT)) + _rng.randf_range(-0.55, 0.55)
			var dist: float = _rng.randf_range(320.0, 820.0)
			var cand: Vector2 = _player.global_position + Vector2.from_angle(base_ang) * dist
			cand.x = clampf(cand.x, -limit, limit)
			cand.y = clampf(cand.y, -limit, limit)
			var spaced_ok: bool = cand.distance_to(_player.global_position) >= 210.0 and not StageWallObstacle.is_point_blocked_by_wall(cand, 52.0)
			if spaced_ok:
				for prev_p: Vector2 in chosen_positions:
					if cand.distance_to(prev_p) < 210.0:
						spaced_ok = false
						break
			if spaced_ok:
				pos = cand
				placed = true
				break
		if not placed:
			var fallback_ang: float = TAU * float(idx) / float(WATERMELON_COUNT)
			pos = _player.global_position + Vector2.from_angle(fallback_ang) * 420.0
			pos = StageWallObstacle.find_safe_open_position(pos, 52.0, _player.global_position, limit)
		chosen_positions.append(pos)

		var melon: WatermelonTarget = WatermelonTarget.new()
		melon.name = "WatermelonTarget_%d" % (idx + 1)
		melon.position = pos
		melon.configure_melon(idx + 1, WatermelonTarget.DEFAULT_HITS_REQUIRED)
		melon.watermelon_sliced.connect(_on_watermelon_sliced)
		if _props_container != null:
			_props_container.add_child(melon)
		else:
			add_child(melon)
		_watermelons.append(melon)

	_prop_node = _find_nearest_watermelon()
	_spawn_melon_cameo_vfx(
		_tex_melon_start,
		_player.global_position,
		"🍉 这瓜保熟吗？25秒切5个!",
		Color(0.28, 0.98, 0.50, 1.0),
		Color(1.0, 0.88, 0.24, 1.0),
		MELON_START_CAMEO_SEC
	)
	_last_watermelon_start_vfx_spawned = true
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(_player.global_position, 200.0, Color(0.30, 0.86, 0.44, 0.78), Color(0.92, 0.32, 0.36, 0.68), 0.44)
		VFXManager.trigger_screen_flash(0.05, 0.07, Color(0.30, 0.86, 0.46, 1.0))
		AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.2, 0.04)

func _find_nearest_watermelon() -> WatermelonTarget:
	if _player == null or not is_instance_valid(_player):
		return null
	var nearest: WatermelonTarget = null
	var best_d_sq: float = INF
	for m: WatermelonTarget in _watermelons:
		if m == null or not is_instance_valid(m) or m.is_dead:
			continue
		var d_sq: float = _player.global_position.distance_squared_to(m.global_position)
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			nearest = m
	return nearest

func _step_watermelon_challenge(_dt: float) -> void:
	if _active_kind != EventKind.WATERMELON_CHALLENGE:
		return
	# 贴脸跑过或冲刺掠过西瓜也可直接一刀劈开（与武器攻击双通道兼容，手感极佳）
	var touch_r_sq: float = WATERMELON_TOUCH_SLICE_RADIUS_PX * WATERMELON_TOUCH_SLICE_RADIUS_PX
	var snapshot: Array[WatermelonTarget] = get_watermelon_targets()
	for m: WatermelonTarget in snapshot:
		if m != null and is_instance_valid(m) and not m.is_dead:
			if _player.global_position.distance_squared_to(m.global_position) <= touch_r_sq:
				m.slice_now()
				if _active_kind != EventKind.WATERMELON_CHALLENGE:
					return

	_prop_node = _find_nearest_watermelon()

	# 25 秒倒计时结束仍有未切完的西瓜 -> 扣除 15% 当前血量（保底留 1 HP 绝不致死）+ 搞笑吐瓜皮弹飞周围小怪！
	if _event_time_left <= 0.0:
		var hit_pos: Vector2 = _player.global_position
		var hp_lost: float = _player.apply_non_lethal_current_hp_penalty(WATERMELON_FAIL_HP_LOSS_RATIO, &"event_watermelon_fail")
		_last_watermelon_succeeded = false
		_spawn_melon_attack_vfx(hit_pos)
		# 搞笑吐瓜皮冲击波：把主角周围 240px 内的小怪狠狠弹飞，防止双重夹击暴毙
		if is_inside_tree():
			for e_node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
				if e_node is EnemyBase and is_instance_valid(e_node) and (e_node as EnemyBase).is_alive():
					var eb: EnemyBase = e_node as EnemyBase
					var diff: Vector2 = eb.global_position - hit_pos
					var d: float = diff.length()
					if d <= WATERMELON_FAIL_RIND_PUSH_RADIUS_PX + eb.get_hit_radius_px():
						var push_dir: Vector2 = (diff / d) if d > 0.01 else Vector2.RIGHT
						eb.apply_knockback(push_dir * 480.0)
			VFXManager.spawn_aura_pulse(hit_pos, WATERMELON_FAIL_RIND_PUSH_RADIUS_PX, Color(0.32, 0.86, 0.44, 0.78), Color(0.92, 0.30, 0.34, 0.72), 0.40)
			VFXManager.spawn_comic_pop(hit_pos + Vector2(0.0, -98.0), "🍉 呸! 吐瓜皮弹飞! -15%当前血", Color(1.0, 0.44, 0.34, 1.0), 34)
			VFXManager.spawn_hit_spark(hit_pos, Color(0.74, 0.94, 0.38, 1.0), 1.35)
			VFXManager.trigger_screen_flash(0.08, 0.09, Color(0.94, 0.24, 0.28, 1.0))
			VFXManager.add_camera_trauma(0.28)
			AudioManager.play_sfx(&"sfx_hit_crit", 0.04, 0.8, 0.04)
		_cleanup_active_event()
		_schedule_next_event()
		_show_right_slide_banner(
			"🍉 切瓜超时！怒吐瓜皮弹飞敌群！",
			"未切完 5 个西瓜，扣除 15%% 当前生命（-%.0f HP，最低保留 1 血）并吐出瓜皮震飞周围小怪！" % hp_lost,
			Color(1.0, 0.42, 0.30, 1.0),
			_tex_melon_attack
		)
		event_expired.emit(EventKind.WATERMELON_CHALLENGE)

func _on_watermelon_sliced(melon: WatermelonTarget, world_pos: Vector2) -> void:
	if _active_kind != EventKind.WATERMELON_CHALLENGE:
		return
	_watermelons.erase(melon)
	_watermelons_sliced = mini(_watermelons_sliced + 1, WATERMELON_COUNT)
	if is_inside_tree() and _watermelons_sliced < WATERMELON_COUNT:
		VFXManager.spawn_comic_pop(
			world_pos + Vector2(0.0, -64.0),
			"🍉 保熟! (%d/%d)" % [_watermelons_sliced, WATERMELON_COUNT],
			Color(0.34, 1.0, 0.56, 1.0),
			26
		)
	_prop_node = _find_nearest_watermelon()

	if _watermelons_sliced >= WATERMELON_COUNT:
		# 25 秒内切完全部 5 个西瓜 -> 新素材4 登场，永久增加 10% 攻击力并额外掉落金币！
		_last_watermelon_succeeded = true
		if _level_up_manager != null:
			_level_up_manager.grant_permanent_damage_bonus(WATERMELON_WIN_ATK_BONUS)
		if _run_state != null:
			_run_state.gold += WATERMELON_WIN_BONUS_GOLD
		var win_pos: Vector2 = _player.global_position if (_player != null and is_instance_valid(_player)) else world_pos
		_spawn_melon_cameo_vfx(
			_tex_melon_win,
			win_pos,
			"🍉 哈哈保熟! +10%%攻 +%d金!" % WATERMELON_WIN_BONUS_GOLD,
			Color(1.0, 0.88, 0.24, 1.0),
			Color(0.28, 1.0, 0.58, 1.0),
			MELON_WIN_CAMEO_SEC
		)
		_last_watermelon_win_vfx_spawned = true
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(win_pos, 230.0, Color(0.96, 0.82, 0.26, 0.80), Color(0.32, 0.88, 0.56, 0.72), 0.50)
			VFXManager.spawn_hit_spark(win_pos, Color(0.98, 0.84, 0.34, 1.0), 1.40)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)
		_cleanup_active_event()
		_schedule_next_event()
		_show_right_slide_banner(
			"🍉 5 个西瓜全切完！瓜真保熟！",
			"强哥大悦：本局永久增加 +10%% 全局攻击力，并额外赏赐 +%d 金币！" % WATERMELON_WIN_BONUS_GOLD,
			Color(1.0, 0.86, 0.22, 1.0),
			_tex_melon_win
		)
		event_completed.emit(
			EventKind.WATERMELON_CHALLENGE,
			"🍉 买瓜挑战大成功！25 秒内切完 5 个西瓜，永久攻击力 +10%% 并获得 +%d 金币！" % WATERMELON_WIN_BONUS_GOLD
		)

func _spawn_melon_cameo_vfx(
	tex: Texture2D,
	origin_pos: Vector2,
	pop_text: String,
	primary_col: Color,
	secondary_col: Color,
	hold_sec: float = MELON_WIN_CAMEO_SEC
) -> void:
	if not is_inside_tree():
		return
	if not pop_text.is_empty():
		VFXManager.spawn_comic_pop(origin_pos + Vector2(0.0, -214.0), pop_text, primary_col, 34)
	if tex == null:
		return
	var base_offset: Vector2 = Vector2(0.0, -148.0)
	var pop_root: Node2D = Node2D.new()
	pop_root.name = "WatermelonCameoVFX"
	pop_root.position = origin_pos + base_offset
	pop_root.z_index = 90

	var visual: Node2D = Node2D.new()
	visual.name = "Visual"
	pop_root.add_child(visual)

	var bg_ring: Node2D = Node2D.new()
	bg_ring.draw.connect(func() -> void:
		bg_ring.draw_circle(Vector2.ZERO, 94.0, Color(primary_col.r, primary_col.g, primary_col.b, 0.28))
		bg_ring.draw_arc(Vector2.ZERO, 94.0, 0.0, TAU, 36, primary_col, 4.0, true)
		for i: int in range(10):
			var ang: float = TAU * float(i) / 10.0
			var c: Color = primary_col if (i & 1) == 0 else secondary_col
			bg_ring.draw_line(Vector2.from_angle(ang) * 74.0, Vector2.from_angle(ang) * 116.0, c, 3.0)
	)
	visual.add_child(bg_ring)
	bg_ring.queue_redraw()

	var spr: Sprite2D = Sprite2D.new()
	spr.texture = tex
	var tex_w: float = float(maxi(tex.get_width(), 1))
	var sc: float = 186.0 / tex_w
	spr.scale = Vector2(sc, sc)
	visual.add_child(spr)

	var host: Node = _props_container if _props_container != null else self
	host.add_child(pop_root)
	_register_floating_cameo(pop_root, visual, base_offset, maxf(hold_sec, 1.80), 0.50, 0)

## 25 秒未切完西瓜时，新素材5（强哥怒目挥臂劈砍抠图）从侧方突袭冲向主角并跟随震颤定格演出！
func _spawn_melon_attack_vfx(target_pos: Vector2) -> void:
	_last_watermelon_attack_vfx_spawned = true
	if not is_inside_tree():
		return
	var host: Node = _props_container if _props_container != null else self

	# 1. 巨型猩红劈砍刀光弧
	var slash_node: Node2D = Node2D.new()
	slash_node.name = "WatermelonFailCleaveSlashVFX"
	slash_node.position = target_pos
	slash_node.z_index = 91
	slash_node.draw.connect(func() -> void:
		# 弯月形写实刀锋斩弧（替换原硬块多边形，避免生硬色块）
		slash_node.draw_arc(Vector2.ZERO, 96.0, -PI * 0.76, PI * 0.24, 32, Color(0.86, 0.18, 0.24, 0.62), 12.0, true)
		slash_node.draw_arc(Vector2.ZERO, 96.0, -PI * 0.74, PI * 0.22, 32, Color(0.98, 0.86, 0.78, 0.88), 4.0, true)
		slash_node.draw_arc(Vector2.ZERO, 80.0, -PI * 0.68, PI * 0.16, 24, Color(0.94, 0.34, 0.30, 0.38), 3.0, true)
	)
	host.add_child(slash_node)
	slash_node.queue_redraw()
	var tw_s: Tween = slash_node.create_tween()
	tw_s.tween_property(slash_node, "scale", Vector2(1.28, 1.28), 0.14).set_ease(Tween.EASE_OUT)
	tw_s.tween_interval(0.18)
	tw_s.tween_property(slash_node, "modulate:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
	tw_s.tween_callback(slash_node.queue_free)

	# 2. 新素材5 人物抠图从右侧高速突进劈向主角，跟随主角震颤定格后平滑退场
	if _tex_melon_attack == null:
		return
	var base_offset: Vector2 = Vector2(32.0, -118.0)
	var atk_root: Node2D = Node2D.new()
	atk_root.name = "WatermelonFailAttackerVFX"
	atk_root.position = target_pos + base_offset
	atk_root.z_index = 93

	var visual: Node2D = Node2D.new()
	visual.name = "Visual"
	atk_root.add_child(visual)

	var danger_bg: Node2D = Node2D.new()
	danger_bg.draw.connect(func() -> void:
		danger_bg.draw_circle(Vector2.ZERO, 98.0, Color(1.0, 0.10, 0.20, 0.44))
		danger_bg.draw_arc(Vector2.ZERO, 98.0, 0.0, TAU, 36, Color(1.0, 0.22, 0.32, 0.98), 4.6, true)
	)
	visual.add_child(danger_bg)
	danger_bg.queue_redraw()

	var spr: Sprite2D = Sprite2D.new()
	spr.texture = _tex_melon_attack
	var tex_w: float = float(maxi(_tex_melon_attack.get_width(), 1))
	var sc: float = 196.0 / tex_w
	spr.scale = Vector2(sc, sc)
	visual.add_child(spr)
	host.add_child(atk_root)

	_register_floating_cameo(
		atk_root,
		visual,
		base_offset,
		MELON_ATTACK_CAMEO_SEC,
		0.50,
		2,
		Vector2(168.0, 48.0)
	)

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
	for m: WatermelonTarget in _watermelons:
		if m != null and is_instance_valid(m):
			if m.watermelon_sliced.is_connected(_on_watermelon_sliced):
				m.watermelon_sliced.disconnect(_on_watermelon_sliced)
			if not m.is_dead:
				m.queue_free()
	_watermelons.clear()
	for fc: Node2D in _firecracker_nodes:
		if fc != null and is_instance_valid(fc):
			fc.queue_free()
	_firecracker_nodes.clear()
	for env: Node2D in _red_envelope_nodes:
		if env != null and is_instance_valid(env):
			env.queue_free()
	_red_envelope_nodes.clear()
	if _prop_node != null and is_instance_valid(_prop_node):
		if not (_prop_node is WatermelonTarget):
			_prop_node.queue_free()
	_prop_node = null
	if _guide_arrow_node != null and is_instance_valid(_guide_arrow_node):
		_guide_arrow_node.queue_free()
	_guide_arrow_node = null
	if _boss_monitor_layer != null and is_instance_valid(_boss_monitor_layer):
		_boss_monitor_layer.queue_free()
	_boss_monitor_layer = null
	_boss_monitor_style = null
	_boss_monitor_label = null
	_boss_edge_canvas = null
	_rush_enemies.clear()
	_active_kind = EventKind.NONE
	_event_time_left = 0.0
	_capture_progress = 0.0
	_pantry_progress = 0.0
	_boss_phase = 0
	_boss_phase_timer = 0.0

# ==============================================================================
# 右侧滑入式高显眼事件提示条（从右侧冒出 -> 停顿 3.0s -> 慢慢推回右侧消失）
# ==============================================================================
func _show_right_slide_banner(title: String, subtitle: String, accent_col: Color, icon_tex: Texture2D) -> void:
	_last_slide_banner_title = title
	if not is_inside_tree():
		return
	_clear_slide_banner()

	var layer_node: CanvasLayer = CanvasLayer.new()
	layer_node.name = "ArenaEventSlideBannerLayer"
	layer_node.layer = 48

	var root_ctrl: Control = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_node.add_child(root_ctrl)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "EventSlideBannerPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.custom_minimum_size = Vector2(SLIDE_BANNER_WIDTH_PX, SLIDE_BANNER_HEIGHT_PX)
	panel.offset_top = 86.0
	panel.offset_bottom = 86.0 + SLIDE_BANNER_HEIGHT_PX
	# 初始藏在屏幕右侧外
	panel.offset_left = 24.0
	panel.offset_right = 24.0 + SLIDE_BANNER_WIDTH_PX

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.04, 0.14, 0.96)
	style.border_color = accent_col
	style.border_width_left = 8
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.set_corner_radius_all(12)
	style.content_margin_left = 14.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	style.shadow_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.45)
	style.shadow_size = 14
	panel.add_theme_stylebox_override(&"panel", style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 12)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel.add_child(hbox)

	if icon_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(56.0, 56.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon_rect)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override(&"separation", 3)
	hbox.add_child(vbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override(&"font_size", 21)
	title_lbl.add_theme_color_override(&"font_color", accent_col.lerp(Color.WHITE, 0.35))
	title_lbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.01, 0.06, 1.0))
	title_lbl.add_theme_constant_override(&"outline_size", 5)
	vbox.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = subtitle
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override(&"font_size", 14)
	sub_lbl.add_theme_color_override(&"font_color", Color(0.95, 0.96, 1.0, 0.96))
	sub_lbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.01, 0.06, 1.0))
	sub_lbl.add_theme_constant_override(&"outline_size", 3)
	vbox.add_child(sub_lbl)

	root_ctrl.add_child(panel)
	add_child(layer_node)
	_slide_banner_layer = layer_node
	_slide_banner_panel = panel

	# 严格按需求编排：从右侧冒出(0.38s) -> 停顿 3.6s -> 慢慢推回右侧直到消失(0.65s)
	var rest_left: float = -SLIDE_BANNER_WIDTH_PX - 22.0
	var rest_right: float = -22.0
	var exit_left: float = 40.0
	var exit_right: float = 40.0 + SLIDE_BANNER_WIDTH_PX

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(panel, "offset_left", rest_left, SLIDE_BANNER_IN_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "offset_right", rest_right, SLIDE_BANNER_IN_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(SLIDE_BANNER_HOLD_SEC)
	tw.chain().set_parallel(true)
	tw.tween_property(panel, "offset_left", exit_left, SLIDE_BANNER_OUT_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "offset_right", exit_right, SLIDE_BANNER_OUT_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(_clear_slide_banner)
	_slide_banner_tween = tw

func _clear_slide_banner() -> void:
	if _slide_banner_tween != null and is_instance_valid(_slide_banner_tween):
		_slide_banner_tween.kill()
	_slide_banner_tween = null
	if _slide_banner_layer != null and is_instance_valid(_slide_banner_layer):
		_slide_banner_layer.queue_free()
	_slide_banner_layer = null
	_slide_banner_panel = null

# ==============================================================================
# 主角脚边指向性霓虹指引箭头（确保空降宝箱/摸鱼圈在视野外也能一眼找到）
# ==============================================================================
func _spawn_guide_arrow() -> void:
	if _guide_arrow_node != null and is_instance_valid(_guide_arrow_node):
		_guide_arrow_node.queue_free()
	var arrow: Node2D = Node2D.new()
	arrow.name = "ArenaEventGuideArrow"
	arrow.z_index = 78
	arrow.draw.connect(_on_guide_arrow_draw.bind(arrow))
	if _props_container != null:
		_props_container.add_child(arrow)
	else:
		add_child(arrow)
	_guide_arrow_node = arrow
	_update_guide_arrow()

func _update_guide_arrow() -> void:
	if _guide_arrow_node == null or not is_instance_valid(_guide_arrow_node):
		return
	if _player == null or not is_instance_valid(_player) or _prop_node == null or not is_instance_valid(_prop_node):
		_guide_arrow_node.visible = false
		return
	_guide_arrow_node.position = _player.global_position
	var dist: float = _player.global_position.distance_to(_prop_node.global_position)
	_guide_arrow_node.visible = dist > 115.0
	if _guide_arrow_node.visible:
		_guide_arrow_node.queue_redraw()

func _on_guide_arrow_draw(node: Node2D) -> void:
	if _prop_node == null or not is_instance_valid(_prop_node) or _player == null or not is_instance_valid(_player):
		return
	var delta_v: Vector2 = _prop_node.global_position - _player.global_position
	var dist: float = delta_v.length()
	if dist <= 1.0:
		return
	var dir: Vector2 = delta_v / dist
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase * 2.4)
	var col: Color = Color(1.0, 0.86, 0.22, 0.96)
	var tag: String = "事件"
	match _active_kind:
		EventKind.BARGAIN_CHEST:
			col = Color(1.0, 0.84, 0.20, 0.98)
			tag = "🪓 砍一刀金箱"
		EventKind.PANTRY_SAFE_ZONE:
			col = Color(0.24, 1.0, 0.68, 0.98)
			tag = "☕ 茶水间摸鱼圈"
		EventKind.CAPTURE_ZONE:
			col = Color(0.24, 0.96, 1.0, 0.96)
			tag = "📡 空投圈"
		EventKind.BLACK_MARKET:
			col = Color(0.84, 0.42, 1.0, 0.96)
			tag = "🕶 移动黑市"
		EventKind.GAMBLE_ALTAR:
			col = Color(1.0, 0.26, 0.44, 0.96)
			tag = "⚖ 赌命祭坛"
		EventKind.WATERMELON_CHALLENGE:
			col = Color(0.28, 1.0, 0.52, 0.98)
			tag = "🍉 西瓜(剩%d)" % maxi(WATERMELON_COUNT - _watermelons_sliced, 0)
		EventKind.NEW_YEAR_FIRECRACKERS:
			col = Color(1.0, 0.34, 0.22, 0.98)
			tag = "鞭炮(剩%d)" % maxi(FIRECRACKER_STRING_COUNT - _firecrackers_ignited, 0)
		EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
			col = Color(1.0, 0.84, 0.24, 0.98)
			tag = "红包(%d/%d)" % [_red_envelopes_collected, RED_ENVELOPE_TARGET_COUNT]

	var orbit_r: float = 92.0 + 10.0 * pulse
	var tip: Vector2 = dir * (orbit_r + 18.0)
	var base: Vector2 = dir * (orbit_r - 6.0)
	var perp: Vector2 = Vector2(-dir.y, dir.x) * 14.0
	var tri: PackedVector2Array = PackedVector2Array([tip, base + perp, base - perp])
	node.draw_colored_polygon(tri, col)
	node.draw_polyline(PackedVector2Array([tip, base + perp, base - perp, tip]), Color(0.04, 0.02, 0.08, 0.95), 2.5, true)
	var font: Font = ThemeDB.fallback_font
	var txt_pos: Vector2 = dir * (orbit_r + 34.0) + Vector2(-56.0, 5.0)
	var dist_m: int = maxi(int(roundf(dist / 28.0)), 1)
	node.draw_string(font, txt_pos, "%s %dm" % [tag, dist_m], HORIZONTAL_ALIGNMENT_CENTER, 112.0, 14, col)

func _spawn_boss_monitor_ui() -> void:
	if not is_inside_tree():
		return
	if _boss_monitor_layer != null and is_instance_valid(_boss_monitor_layer):
		_boss_monitor_layer.queue_free()
	var layer_node: CanvasLayer = CanvasLayer.new()
	layer_node.name = "BossInspectionMonitorLayer"
	layer_node.layer = 46

	# 全屏边缘红/黄警戒光框（老板查岗期间全屏可见）
	var edge: Control = Control.new()
	edge.name = "BossEdgeWarning"
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.draw.connect(_on_boss_edge_draw.bind(edge))
	layer_node.add_child(edge)
	_boss_edge_canvas = edge

	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -330.0
	panel.offset_right = 330.0
	panel.offset_top = 172.0
	panel.offset_bottom = 234.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.26, 0.17, 0.03, 0.96)
	style.border_color = Color(1.0, 0.82, 0.18, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override(&"panel", style)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	var monitor_icon_tex: Texture2D = _tex_boss_watch if _tex_boss_watch != null else _tex_boss_cam
	if monitor_icon_tex != null:
		var icon: TextureRect = TextureRect.new()
		icon.texture = monitor_icon_tex
		icon.custom_minimum_size = Vector2(44.0, 44.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override(&"font_size", 22)
	lbl.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.38, 1.0))
	lbl.add_theme_color_override(&"font_outline_color", Color(0.04, 0.02, 0.06, 1.0))
	lbl.add_theme_constant_override(&"outline_size", 5)
	row.add_child(lbl)
	panel.add_child(row)
	layer_node.add_child(panel)
	add_child(layer_node)
	_boss_monitor_layer = layer_node
	_boss_monitor_style = style
	_boss_monitor_label = lbl
	_refresh_boss_monitor_ui()

func _on_boss_edge_draw(ctrl: Control) -> void:
	var sz: Vector2 = ctrl.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var is_red: bool = (_boss_phase == 2)
	var pulse: float = 0.55 + 0.45 * sin(_prop_phase * (4.0 if is_red else 1.8))
	var col: Color = Color(0.92, 0.16, 0.24, 0.24 + 0.16 * pulse) if is_red else Color(0.94, 0.76, 0.22, 0.14 + 0.10 * pulse)
	var thick: float = 8.0 if is_red else 5.0
	ctrl.draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, thick)), col, true)
	ctrl.draw_rect(Rect2(Vector2(0.0, sz.y - thick), Vector2(sz.x, thick)), col, true)
	ctrl.draw_rect(Rect2(Vector2.ZERO, Vector2(thick, sz.y)), col, true)
	ctrl.draw_rect(Rect2(Vector2(sz.x - thick, 0.0), Vector2(thick, sz.y)), col, true)

func _refresh_boss_monitor_ui() -> void:
	if _boss_edge_canvas != null and is_instance_valid(_boss_edge_canvas):
		_boss_edge_canvas.queue_redraw()
	if _boss_monitor_style == null or _boss_monitor_label == null:
		return
	if _boss_phase == 2:
		var flash: float = 0.65 + 0.35 * sin(_prop_phase * 5.0)
		_boss_monitor_style.bg_color = Color(0.52 * flash, 0.04, 0.09, 0.98)
		_boss_monitor_style.border_color = Color(1.0, 0.16, 0.28, 1.0)
		_boss_monitor_label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.96, 1.0))
		_boss_monitor_label.text = "🚨 红灯亮起！原地装忙别动！剩余 %.1fs" % _boss_phase_timer
	else:
		_boss_monitor_style.bg_color = Color(0.26, 0.17, 0.03, 0.96)
		_boss_monitor_style.border_color = Color(1.0, 0.82, 0.18, 1.0)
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
	var limit: float = maxf(arena_half_px - 190.0, 180.0)
	var pos: Vector2 = _player.global_position
	for _attempt: int in range(24):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(min_r, max_r)
		var cand: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
		cand.x = clampf(cand.x, -limit, limit)
		cand.y = clampf(cand.y, -limit, limit)
		pos = cand
		if not StageWallObstacle.is_point_blocked_by_wall(cand, 72.0):
			return cand
	return StageWallObstacle.find_safe_open_position(pos, 72.0, _player.global_position, limit)

func _on_capture_zone_draw(node: Node2D) -> void:
	var prog: float = clampf(_capture_progress / CAPTURE_REQUIRED_SEC, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase)

	# 写实空投着陆区：柔和地面占领圈 + 中心战术空投箱贴图（移除冲天光柱）
	node.draw_circle(Vector2.ZERO, CAPTURE_RADIUS_PX, Color(0.18, 0.62, 0.76, 0.08 + 0.06 * prog))
	if prog > 0.01:
		var segs: int = maxi(int(ceilf(prog * 36.0)), 3)
		var fan: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for i: int in range(segs + 1):
			var a: float = -PI * 0.5 + TAU * prog * (float(i) / float(segs))
			fan.append(Vector2.from_angle(a) * (CAPTURE_RADIUS_PX - 4.0))
		node.draw_colored_polygon(fan, Color(0.92, 0.78, 0.28, 0.18))

	node.draw_arc(Vector2.ZERO, CAPTURE_RADIUS_PX, 0.0, TAU, 52, Color(0.38, 0.84, 0.94, 0.70), 2.6, true)
	node.draw_arc(Vector2.ZERO, CAPTURE_RADIUS_PX - 5.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, Color(0.96, 0.82, 0.30, 0.88), 3.2, true)
	# 接地阴影与中心战术补给箱
	node.draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.45))
	node.draw_circle(Vector2.ZERO, 44.0, Color(0.02, 0.02, 0.04, 0.50))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_airdrop_crate != null:
		node.draw_texture_rect(_tex_airdrop_crate, Rect2(-52.0, -64.0, 104.0, 104.0), false, Color(1.26, 1.26, 1.22, 1.0))
	else:
		node.draw_rect(Rect2(-24.0, -24.0, 48.0, 48.0), Color(0.32, 0.42, 0.28, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-64.0, 48.0), "📡 空投占领 %.0f%%" % (prog * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 128.0, 15, Color(0.98, 0.90, 0.46, 0.96 + 0.04 * pulse))

func _on_black_market_draw(node: Node2D) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase)
	var bob: float = sin(_prop_phase * 0.8) * 1.4

	# 写实黑市摊位（移除紫光柱与矩形色块）
	node.draw_set_transform(Vector2(0.0, 22.0), 0.0, Vector2(1.0, 0.44))
	node.draw_circle(Vector2.ZERO, 54.0, Color(0.02, 0.02, 0.04, 0.52))
	node.draw_arc(Vector2.ZERO, MARKET_INTERACT_RADIUS_PX * 0.62, 0.0, TAU, 36, Color(0.84, 0.58, 0.96, 0.42 + 0.16 * pulse), 2.0, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_black_market != null:
		node.draw_texture_rect(_tex_black_market, Rect2(-64.0, -86.0 + bob, 128.0, 128.0), false, Color(1.26, 1.22, 1.30, 1.0))
	else:
		node.draw_rect(Rect2(-24.0, -44.0 + bob, 48.0, 64.0), Color(0.24, 0.16, 0.30, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-46.0, 52.0), "🕶 移动黑市", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 14, Color(0.92, 0.78, 1.0, 0.96))

func _on_gamble_altar_draw(node: Node2D) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase * 1.2)
	var bob: float = sin(_prop_phase * 0.9) * 1.4

	# 写实黑曜石黄铜天平祭坛（移除红光柱与矩形色块）
	node.draw_set_transform(Vector2(0.0, 22.0), 0.0, Vector2(1.0, 0.44))
	node.draw_circle(Vector2.ZERO, 52.0, Color(0.02, 0.01, 0.02, 0.54))
	node.draw_arc(Vector2.ZERO, ALTAR_INTERACT_RADIUS_PX * 0.66, 0.0, TAU, 36, Color(0.92, 0.36, 0.42, 0.48 + 0.16 * pulse), 2.2, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_gamble_altar != null:
		node.draw_texture_rect(_tex_gamble_altar, Rect2(-60.0, -82.0 + bob, 120.0, 120.0), false, Color(1.28, 1.20, 1.22, 1.0))
	else:
		node.draw_rect(Rect2(-24.0, -34.0, 48.0, 50.0), Color(0.26, 0.10, 0.14, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-52.0, 50.0), "⚖ 赌命祭坛", HORIZONTAL_ALIGNMENT_CENTER, 104.0, 14, Color(0.98, 0.68, 0.68, 0.96))

func _on_boss_inspection_draw(node: Node2D) -> void:
	var is_red: bool = (_boss_phase == 2)
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase * (3.6 if is_red else 1.6))
	var cone_col: Color = Color(0.92, 0.18, 0.24, 0.18 + 0.08 * pulse) if is_red else Color(0.94, 0.78, 0.24, 0.12 + 0.06 * pulse)
	var ring_col: Color = Color(0.96, 0.22, 0.30, 0.90) if is_red else Color(0.96, 0.80, 0.26, 0.86)

	# 柔和监视探照灯锥体锁定主角（降低不透明度避免遮挡视线）
	var sweep_x: float = 0.0 if is_red else sin(_prop_phase * 1.5) * 38.0
	var cone: PackedVector2Array = PackedVector2Array([
		Vector2(sweep_x - 18.0, -206.0),
		Vector2(sweep_x + 18.0, -206.0),
		Vector2(66.0, 22.0),
		Vector2(-66.0, 22.0),
	])
	node.draw_colored_polygon(cone, cone_col)
	# 脚下精致监控锁定环
	node.draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.48))
	node.draw_arc(Vector2.ZERO, 54.0 + 4.0 * pulse, 0.0, TAU, 40, ring_col, 3.0, true)
	node.draw_arc(Vector2.ZERO, 32.0, 0.0, TAU, 32, Color(0.96, 0.96, 0.96, 0.65), 1.6, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_red:
		node.draw_line(Vector2(-62.0, 16.0), Vector2(62.0, 16.0), Color(0.96, 0.24, 0.30, 0.58), 1.8)
		node.draw_line(Vector2(0.0, -14.0), Vector2(0.0, 46.0), Color(0.96, 0.24, 0.30, 0.58), 1.8)
	# 顶部悬浮盯梢人物透明抠图
	var bob_y: float = sin(_prop_phase * 1.4) * 5.0
	var cam_pos: Vector2 = Vector2(sweep_x, -210.0 + bob_y)
	var float_tex: Texture2D = _tex_boss_watch if _tex_boss_watch != null else _tex_boss_cam
	if float_tex != null:
		var draw_size: float = (118.0 + 6.0 * pulse) if is_red else (104.0 + 3.0 * pulse)
		var half: float = draw_size * 0.5
		node.draw_circle(cam_pos, half * 0.88, Color(0.08, 0.04, 0.06, 0.36))
		node.draw_arc(cam_pos, half * 0.90, 0.0, TAU, 32, ring_col, 2.4 if is_red else 1.8, true)
		var tint: Color = Color(1.06, 0.94, 0.94, 1.0) if is_red else Color.WHITE
		node.draw_texture_rect(float_tex, Rect2(cam_pos + Vector2(-half, -half), Vector2(draw_size, draw_size)), false, tint)
	else:
		node.draw_circle(cam_pos, 22.0, ring_col)
	var font: Font = ThemeDB.fallback_font
	var tag: String = "🚨 红灯别动! %.1fs" % _boss_phase_timer if is_red else "👀 老板盯着你 %.1fs" % _boss_phase_timer
	node.draw_string(font, Vector2(-92.0, -140.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 184.0, 18, ring_col)

func _on_pantry_safe_zone_draw(node: Node2D) -> void:
	var prog: float = clampf(_pantry_progress / PANTRY_REQUIRED_SEC, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase * 1.2)
	var bob: float = sin(_prop_phase * 0.8) * 1.6

	# 写实茶水间摸鱼安全区（移除冲天绿光柱，保留柔和地面范围与中心木质咖啡台）
	node.draw_circle(Vector2.ZERO, PANTRY_RADIUS_PX, Color(0.18, 0.74, 0.52, 0.10 + 0.08 * prog))
	if prog > 0.01:
		var segs: int = maxi(int(ceilf(prog * 44.0)), 3)
		var fan: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		for i: int in range(segs + 1):
			var a: float = -PI * 0.5 + TAU * prog * (float(i) / float(segs))
			fan.append(Vector2.from_angle(a) * (PANTRY_RADIUS_PX - 4.0))
		node.draw_colored_polygon(fan, Color(0.32, 0.86, 0.62, 0.22))

	node.draw_arc(Vector2.ZERO, PANTRY_RADIUS_PX, 0.0, TAU, 60, Color(0.34, 0.86, 0.62, 0.74), 3.0, true)
	node.draw_arc(Vector2.ZERO, PANTRY_RADIUS_PX - 6.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 48, Color(0.96, 0.84, 0.34, 0.90), 3.4, true)
	# 接地阴影与中心写实茶水间木桌
	node.draw_set_transform(Vector2(0.0, 22.0), 0.0, Vector2(1.0, 0.45))
	node.draw_circle(Vector2.ZERO, 48.0, Color(0.02, 0.03, 0.02, 0.48))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_pantry_coffee != null:
		node.draw_texture_rect(_tex_pantry_coffee, Rect2(-56.0, -76.0 + bob, 112.0, 112.0), false, Color.WHITE)
	else:
		node.draw_circle(Vector2(0.0, -18.0 + bob), 22.0, Color(0.32, 0.82, 0.58, 0.92))
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-112.0, 52.0), "☕ 茶水间摸鱼 %.1f/%.0fs（清弹幕+95金）" % [_pantry_progress, PANTRY_REQUIRED_SEC], HORIZONTAL_ALIGNMENT_CENTER, 224.0, 15, Color(0.90, 0.98, 0.78, 0.96 + 0.04 * pulse))

# ==============================================================================
# 事件 I：万响鞭炮闹新春（5 串挂红鞭炮 -> 靠近引爆清弹幕轰敌 -> 全引爆 +45金/+10%永久攻）
# ==============================================================================
func _spawn_new_year_firecrackers() -> void:
	_firecracker_nodes.clear()
	_firecrackers_ignited = 0
	_firecracker_cleared_bullets_total = 0
	var limit: float = maxf(arena_half_px - 180.0, 220.0)
	for i: int in range(FIRECRACKER_STRING_COUNT):
		var ang: float = (TAU * float(i) / float(FIRECRACKER_STRING_COUNT)) + _rng.randf_range(-0.30, 0.30)
		var dist: float = _rng.randf_range(260.0, 520.0)
		var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
		pos.x = clampf(pos.x, -limit, limit)
		pos.y = clampf(pos.y, -limit, limit)
		pos = StageWallObstacle.find_safe_open_position(pos, 52.0, _player.global_position, limit)
		var fc: Node2D = Node2D.new()
		fc.name = "NewYearFirecracker_%d" % (i + 1)
		fc.position = pos
		fc.z_index = 46
		fc.draw.connect(_on_new_year_firecracker_draw.bind(fc))
		if _props_container != null:
			_props_container.add_child(fc)
		else:
			add_child(fc)
		fc.queue_redraw()
		_firecracker_nodes.append(fc)
	_prop_node = _find_nearest_node(_firecracker_nodes)

func _step_new_year_firecrackers(_dt: float) -> void:
	if _active_kind != EventKind.NEW_YEAR_FIRECRACKERS:
		return
	var ignite_r_sq: float = FIRECRACKER_IGNITE_RADIUS_PX * FIRECRACKER_IGNITE_RADIUS_PX
	var snapshot: Array[Node2D] = get_firecracker_nodes()
	for fc: Node2D in snapshot:
		fc.queue_redraw()
		if _player.global_position.distance_squared_to(fc.global_position) <= ignite_r_sq:
			_ignite_firecracker_node(fc)
			if _active_kind != EventKind.NEW_YEAR_FIRECRACKERS:
				return
	_prop_node = _find_nearest_node(_firecracker_nodes)
	if _event_time_left <= 0.0:
		_cleanup_active_event()
		_schedule_next_event()
		event_expired.emit(EventKind.NEW_YEAR_FIRECRACKERS)

func _ignite_firecracker_node(fc: Node2D) -> void:
	var blast_pos: Vector2 = fc.global_position
	_firecracker_nodes.erase(fc)
	fc.queue_free()
	_firecrackers_ignited += 1
	var hits: int = _deal_event_aoe_damage(blast_pos, &"evt_new_year_firecrackers", FIRECRACKER_BLAST_RADIUS_PX, FIRECRACKER_BLAST_DAMAGE, 420.0, 45.0)
	var cleared: int = _clear_enemy_bullets_near(blast_pos, FIRECRACKER_BLAST_RADIUS_PX)
	_firecracker_cleared_bullets_total += cleared
	if is_inside_tree():
		VFXManager.spawn_hit_spark(blast_pos, Color(0.98, 0.42, 0.22, 1.0), 1.45)
		VFXManager.spawn_aura_pulse(blast_pos, FIRECRACKER_BLAST_RADIUS_PX, Color(0.94, 0.28, 0.20, 0.82), Color(0.96, 0.78, 0.26, 0.72), 0.44)
		VFXManager.spawn_comic_pop(blast_pos + Vector2(0.0, -48.0), "🧨 噼里啪啦! (%d/%d)" % [_firecrackers_ignited, FIRECRACKER_STRING_COUNT], Color(1.0, 0.84, 0.26, 1.0), 28)
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.08, 0.4, 0.04)

	if _firecrackers_ignited >= FIRECRACKER_STRING_COUNT:
		if _run_state != null:
			_run_state.gold += FIRECRACKER_FINALE_GOLD
		if _level_up_manager != null:
			_level_up_manager.grant_permanent_damage_bonus(FIRECRACKER_FINALE_ATK_BONUS)
		_deal_event_aoe_damage(_player.global_position, &"evt_new_year_firecrackers", 420.0, 165.0, 480.0, 75.0)
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(_player.global_position, 400.0, Color(0.96, 0.80, 0.26, 0.84), Color(0.92, 0.26, 0.22, 0.74), 0.52)
			VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -76.0), "🎆 万响齐鸣! +45G / +10%攻!", Color(1.0, 0.90, 0.30, 1.0), 34)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.6, 0.04)
		var total_cleared: int = _firecracker_cleared_bullets_total
		_cleanup_active_event()
		_schedule_next_event()
		_show_right_slide_banner(
			"🎆 万响鞭炮全引爆！",
			"累计震碎 %d 枚弹幕，赢取 +%d 金币与永久 +10%% 攻击力！" % [total_cleared, FIRECRACKER_FINALE_GOLD],
			Color(1.0, 0.34, 0.22, 1.0),
			_tex_ny_firecracker
		)
		event_completed.emit(
			EventKind.NEW_YEAR_FIRECRACKERS,
			"🎆 万响鞭炮全引爆！重创敌群并累计震碎 %d 枚弹幕，赢取 +%d 金币与永久 +10%% 攻击力！" % [total_cleared, FIRECRACKER_FINALE_GOLD]
		)
	elif hits > 0:
		_prop_node = _find_nearest_node(_firecracker_nodes)

func _on_new_year_firecracker_draw(node: Node2D) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase * 2.0)
	var bob: float = sin(_prop_phase * 1.4 + node.position.x * 0.02) * 2.0
	# 写实接地阴影与柔和交互细环
	node.draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.45))
	node.draw_circle(Vector2.ZERO, 36.0, Color(0.02, 0.01, 0.01, 0.48))
	node.draw_arc(Vector2.ZERO, 40.0 + pulse * 2.5, 0.0, TAU, 28, Color(0.94, 0.72, 0.26, 0.52), 2.0, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_ny_firecracker != null:
		node.draw_texture_rect(_tex_ny_firecracker, Rect2(-40.0, -44.0 + bob, 80.0, 80.0), false, Color.WHITE)
	else:
		node.draw_rect(Rect2(-12.0, -24.0 + bob, 24.0, 36.0), Color(0.88, 0.16, 0.16, 1.0), true)
	# 引信处细腻小火星（无过曝）
	node.draw_circle(Vector2(12.0, 18.0 + bob), 3.6 + pulse * 1.4, Color(1.0, 0.78, 0.26, 0.92))
	var font: Font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(-50.0, -48.0 + bob), "【靠近引爆】", HORIZONTAL_ALIGNMENT_CENTER, 100.0, 13, Color(1.0, 0.90, 0.48, 0.96))

# ==============================================================================
# 事件 J：天降新春红包雨（14s 撒落发光大红包 -> 捡满 6 个再送 +50 压岁大奖）
# ==============================================================================
func _start_new_year_red_envelope_rain() -> void:
	_red_envelope_nodes.clear()
	_red_envelopes_collected = 0
	_red_envelope_spawn_timer = RED_ENVELOPE_SPAWN_INTERVAL_SEC
	for _i: int in range(4):
		_spawn_one_red_envelope()
	_prop_node = _find_nearest_node(_red_envelope_nodes)

func _spawn_one_red_envelope() -> void:
	if _red_envelope_nodes.size() >= 12 or _player == null or not is_instance_valid(_player):
		return
	var limit: float = maxf(arena_half_px - 150.0, 200.0)
	var ang: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(180.0, 440.0)
	var pos: Vector2 = _player.global_position + Vector2.from_angle(ang) * dist
	pos.x = clampf(pos.x, -limit, limit)
	pos.y = clampf(pos.y, -limit, limit)
	pos = StageWallObstacle.find_safe_open_position(pos, 40.0, _player.global_position, limit)
	var env: Node2D = Node2D.new()
	env.name = "NewYearRedEnvelope_%d" % _rng.randi_range(1000, 9999)
	env.position = pos
	env.z_index = 45
	env.draw.connect(_on_new_year_red_envelope_draw.bind(env))
	if _props_container != null:
		_props_container.add_child(env)
	else:
		add_child(env)
	env.queue_redraw()
	_red_envelope_nodes.append(env)

func _step_new_year_red_envelopes(dt: float) -> void:
	if _active_kind != EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
		return
	_red_envelope_spawn_timer -= dt
	if _red_envelope_spawn_timer <= 0.0:
		_red_envelope_spawn_timer = RED_ENVELOPE_SPAWN_INTERVAL_SEC
		_spawn_one_red_envelope()

	var pick_r_sq: float = RED_ENVELOPE_PICKUP_RADIUS_PX * RED_ENVELOPE_PICKUP_RADIUS_PX
	var snapshot: Array[Node2D] = get_red_envelope_nodes()
	for env: Node2D in snapshot:
		env.queue_redraw()
		if _player.global_position.distance_squared_to(env.global_position) <= pick_r_sq:
			var pos: Vector2 = env.global_position
			_red_envelope_nodes.erase(env)
			env.queue_free()
			_red_envelopes_collected += 1
			if _run_state != null:
				_run_state.gold += RED_ENVELOPE_GOLD_EACH
				_run_state.ult_energy = minf(_run_state.ult_energy + RED_ENVELOPE_ULT_EACH, 100.0)
			_player.heal(RED_ENVELOPE_HEAL_EACH)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(pos, Color(0.98, 0.82, 0.28, 1.0), 1.05)
				VFXManager.spawn_comic_pop(pos + Vector2(0.0, -34.0), "🧧 +%dG / +8奥义" % RED_ENVELOPE_GOLD_EACH, Color(1.0, 0.88, 0.28, 1.0), 22)
				AudioManager.play_sfx(&"sfx_xp_pickup", 0.08, 0.0, 0.04)
			if _red_envelopes_collected >= RED_ENVELOPE_TARGET_COUNT:
				if _run_state != null:
					_run_state.gold += RED_ENVELOPE_JACKPOT_GOLD
				if is_inside_tree():
					VFXManager.spawn_aura_pulse(_player.global_position, 240.0, Color(0.98, 0.82, 0.28, 0.84), Color(0.92, 0.26, 0.22, 0.72), 0.48)
					VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -68.0), "🧧 压岁钱爆棚! +%dG!" % RED_ENVELOPE_JACKPOT_GOLD, Color(1.0, 0.92, 0.32, 1.0), 32)
					AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.6, 0.04)
				_cleanup_active_event()
				_schedule_next_event()
				_show_right_slide_banner(
					"🧧 压岁红包大满贯！",
					"抢满 %d 个新春红包，额外爆出 +%d 压岁金币大奖！" % [RED_ENVELOPE_TARGET_COUNT, RED_ENVELOPE_JACKPOT_GOLD],
					Color(1.0, 0.84, 0.22, 1.0),
					_tex_ny_red_envelope
				)
				event_completed.emit(
					EventKind.NEW_YEAR_RED_ENVELOPE_RAIN,
					"🧧 抢满 %d 个新春红包！额外爆出 +%d 压岁金币大奖！" % [RED_ENVELOPE_TARGET_COUNT, RED_ENVELOPE_JACKPOT_GOLD]
				)
				return

	_prop_node = _find_nearest_node(_red_envelope_nodes)
	if _event_time_left <= 0.0:
		var got: int = _red_envelopes_collected
		_cleanup_active_event()
		_schedule_next_event()
		if got > 0:
			_show_right_slide_banner(
				"🧧 新春红包雨结算！",
				"本轮共抢到 %d 个压岁红包，满载而归！" % got,
				Color(1.0, 0.82, 0.24, 1.0),
				_tex_ny_red_envelope
			)
			event_completed.emit(EventKind.NEW_YEAR_RED_ENVELOPE_RAIN, "🧧 新春红包雨结束！共抢到 %d 个压岁红包！" % got)
		else:
			event_expired.emit(EventKind.NEW_YEAR_RED_ENVELOPE_RAIN)

func _on_new_year_red_envelope_draw(node: Node2D) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_prop_phase * 2.0 + node.position.y * 0.03)
	var bob: float = sin(_prop_phase * 1.5 + node.position.x * 0.02) * 3.5
	node.draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.44))
	node.draw_circle(Vector2.ZERO, 24.0, Color(0.02, 0.01, 0.01, 0.42))
	node.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(0.96, 0.80, 0.28, 0.46 + 0.18 * pulse), 1.8, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex_ny_red_envelope != null:
		node.draw_texture_rect(_tex_ny_red_envelope, Rect2(-32.0, -36.0 + bob, 64.0, 64.0), false, Color.WHITE)
	else:
		node.draw_rect(Rect2(-15.0, -21.0 + bob, 30.0, 42.0), Color(0.88, 0.14, 0.16, 1.0), true)

func _find_nearest_node(nodes: Array[Node2D]) -> Node2D:
	if _player == null or not is_instance_valid(_player):
		return null
	var nearest: Node2D = null
	var best_d_sq: float = INF
	for n: Node2D in nodes:
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var d_sq: float = _player.global_position.distance_squared_to(n.global_position)
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			nearest = n
	return nearest

func _deal_event_aoe_damage(center: Vector2, source_id: StringName, radius_px: float, dmg: float, knockback: float, stagger_bonus: float) -> int:
	if not is_inside_tree():
		return 0
	var hits: int = 0
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node) and (node as EnemyBase).is_alive():
			var e: EnemyBase = node as EnemyBase
			var diff: Vector2 = e.global_position - center
			var dist: float = diff.length()
			if dist <= radius_px + e.get_hit_radius_px():
				var ctx: AttackContext = DamagePipeline.create_environmental_context(source_id, dmg)
				DamagePipeline.process_damage(ctx, e, 1.0, 1.0)
				if e.is_alive():
					var dir: Vector2 = (diff / dist) if dist > 0.01 else Vector2.RIGHT
					e.apply_knockback(dir * knockback)
					if stagger_bonus > 0.0:
						e.add_stagger_damage(stagger_bonus)
				hits += 1
	return hits

func _clear_enemy_bullets_near(center: Vector2, radius_px: float) -> int:
	if not is_inside_tree():
		return 0
	var cleared: int = 0
	var r_sq: float = radius_px * radius_px
	for h_node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
		if h_node is HazardBase and is_instance_valid(h_node):
			var hz: HazardBase = h_node as HazardBase
			if hz.is_contact_hazard or not hz.visible:
				continue
			if hz.global_position.distance_squared_to(center) <= r_sq:
				cleared += 1
				if PoolManager.is_managed_node(hz):
					PoolManager.release_node(hz)
				else:
					hz.queue_free()
	return cleared

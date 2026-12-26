class_name StageInteractiveProp
extends Node2D
## 三张高帧率主题地图差异化互动建筑与战略锚点系统（零卡顿轻量矢量 + 定制高清赛璐璐立绘）：
## - 一关《赛博写字楼》：过载咖啡机（COFFEE_BOMB）、电音弹跳踏板（BOUNCE_PAD）、【新锚点】996 打卡考勤锚点（PUNCH_CLOCK_ANCHOR，连签赚金 + 暴击增幅）；
## - 二关《霓虹服务器机房》：成对光纤传送门（FIBER_PORTAL）、【新锚点】量子超频散热锚点（OVERCLOCK_TOWER_ANCHOR，站圈高频攻速 + 自动链雷 + 满热液氮泄压波）；
## - 三关《赛博春节不夜城》6 大高清立绘特色新春建筑/锚点：
##   1. FIRECRACKER_SHRINE（天雷连环烟花炮楼）：340px 清敌弹 + 齐射 3 枚自导烟花火箭轰击敌群；
##   2. FORTUNE_PAGODA（赛博财神摇钱树）：摇落金元宝雨 +22 金币 + 全图吸经验 + 6s 武器增伤 +30%；
##   3. DUMPLING_STALL（九宫格火锅饺子摊）：回血 28% + 2.5s 无敌护盾 + 5.5s 麻辣沸腾火锅灼烧减速结界；
##   4. LION_DRUM_STAGE（醒狮电音战鼓台）：3 拍递进金色鼓浪（220→320→420px）重创 Boss 失衡 + 6s 双速 +25%；
##   5. DRAGON_PARADE_ANCHOR（赛博舞龙巡游柱）：唤醒 10 节发光金红赛博舞龙环绕主角巡游 8s，沿途龙火灼烧击退敌群；
##   6. WISH_LANTERN_ANCHOR（孔明灯祈福许愿坛）：站圈 2.2s 放飞 3 盏升空孔明灯，抽取永久增伤/发财/平安新春签运！

enum PropKind {
	COFFEE_BOMB = 0,
	FIBER_PORTAL = 1,
	BOUNCE_PAD = 2,
	FIRECRACKER_SHRINE = 3,
	FORTUNE_PAGODA = 4,
	DUMPLING_STALL = 5,
	LION_DRUM_STAGE = 6,
	PUNCH_CLOCK_ANCHOR = 7,
	OVERCLOCK_TOWER_ANCHOR = 8,
	DRAGON_PARADE_ANCHOR = 9,
	WISH_LANTERN_ANCHOR = 10,
}

const COFFEE_TRIGGER_RADIUS_PX: float = 78.0
const COFFEE_BLAST_RADIUS_PX: float = 190.0
const COFFEE_BLAST_DAMAGE: float = 95.0
const COFFEE_WINDUP_SEC: float = 0.65
const COFFEE_RESPAWN_SEC: float = 20.0

const PORTAL_TRIGGER_RADIUS_PX: float = 58.0
const PORTAL_COOLDOWN_SEC: float = 3.5

const BOUNCE_TRIGGER_RADIUS_PX: float = 62.0
const BOUNCE_BLAST_RADIUS_PX: float = 185.0
const BOUNCE_BLAST_DAMAGE: float = 85.0
const BOUNCE_COOLDOWN_SEC: float = 5.5

const NEW_YEAR_TRIGGER_RADIUS_PX: float = 84.0
const FIRECRACKER_SHRINE_BLAST_RADIUS_PX: float = 340.0
const FIRECRACKER_SHRINE_DAMAGE: float = 145.0
const FIRECRACKER_SHRINE_COOLDOWN_SEC: float = 12.0

const FORTUNE_PAGODA_GOLD: int = 22
const FORTUNE_PAGODA_DMG_BONUS: float = 0.30
const FORTUNE_PAGODA_BUFF_SEC: float = 6.0
const FORTUNE_PAGODA_COOLDOWN_SEC: float = 16.0

const DUMPLING_STALL_HEAL_RATIO: float = 0.28
const DUMPLING_STALL_SHIELD_SEC: float = 2.5
const DUMPLING_STALL_STEAM_RADIUS_PX: float = 190.0
const DUMPLING_STALL_BROTH_DURATION_SEC: float = 5.5
const DUMPLING_STALL_COOLDOWN_SEC: float = 18.0

const LION_DRUM_RADIUS_PX: float = 420.0
const LION_DRUM_DAMAGE: float = 92.0
const LION_DRUM_STAGGER: float = 95.0
const LION_DRUM_BUFF_SEC: float = 6.0
const LION_DRUM_COOLDOWN_SEC: float = 15.0

const PUNCH_CLOCK_TRIGGER_RADIUS_PX: float = 80.0
const PUNCH_CLOCK_COOLDOWN_SEC: float = 11.0
const PUNCH_CLOCK_CRIT_BONUS: float = 0.18
const PUNCH_CLOCK_CRIT_SEC: float = 8.0
const PUNCH_CLOCK_MAX_STREAK: int = 5

const OVERCLOCK_ZONE_RADIUS_PX: float = 175.0
const OVERCLOCK_FULL_HEAT_SEC: float = 4.5
const OVERCLOCK_ARC_INTERVAL_SEC: float = 0.75
const OVERCLOCK_ARC_DAMAGE: float = 75.0
const OVERCLOCK_VENT_RADIUS_PX: float = 260.0
const OVERCLOCK_VENT_DAMAGE: float = 130.0
const OVERCLOCK_COOLDOWN_SEC: float = 12.0

const DRAGON_PARADE_DURATION_SEC: float = 8.0
const DRAGON_PARADE_SEGMENTS: int = 10
const DRAGON_PARADE_COOLDOWN_SEC: float = 16.0
const DRAGON_PARADE_HIT_INTERVAL_SEC: float = 0.24
const DRAGON_PARADE_SEG_DAMAGE: float = 48.0

const WISH_ALTAR_ZONE_RADIUS_PX: float = 125.0
const WISH_ALTAR_REQUIRED_SEC: float = 2.2
const WISH_ALTAR_COOLDOWN_SEC: float = 18.0

const ARRIVAL_DURATION_SEC: float = 0.55
const DESPAWN_DURATION_SEC: float = 0.55
const DEFAULT_DYNAMIC_LIFETIME_SEC: float = 55.0

const _PROP_ART_PATHS: Dictionary = {
	PropKind.COFFEE_BOMB: "res://assets/art/bld_s1_coffee_bomb.png",
	PropKind.BOUNCE_PAD: "res://assets/art/bld_s1_bounce_pad.png",
	PropKind.FIBER_PORTAL: "res://assets/art/bld_s2_fiber_portal.png",
	PropKind.FIRECRACKER_SHRINE: "res://assets/art/bld_ny_firecracker_tower.png",
	PropKind.FORTUNE_PAGODA: "res://assets/art/bld_ny_fortune_tree.png",
	PropKind.DUMPLING_STALL: "res://assets/art/bld_ny_hotpot_stall.png",
	PropKind.LION_DRUM_STAGE: "res://assets/art/bld_ny_lion_drum.png",
	PropKind.DRAGON_PARADE_ANCHOR: "res://assets/art/bld_ny_dragon_pillar.png",
	PropKind.WISH_LANTERN_ANCHOR: "res://assets/art/bld_ny_wish_altar.png",
	PropKind.PUNCH_CLOCK_ANCHOR: "res://assets/art/bld_s1_punch_clock.png",
	PropKind.OVERCLOCK_TOWER_ANCHOR: "res://assets/art/bld_s2_overclock_tower.png",
}

static var _prop_texture_cache: Dictionary = {}
static var _shared_punch_streak: int = 0

class _PropFireworkRocket extends RefCounted:
	var start_pos: Vector2 = Vector2.ZERO
	var target_pos: Vector2 = Vector2.ZERO
	var current_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var duration: float = 0.45
	var color: Color = Color(1.0, 0.34, 0.24, 1.0)

class _RisingLantern extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var remaining: float = 2.6
	var max_life: float = 2.6
	var sway_seed: float = 0.0

class _FallingCoin extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var remaining: float = 1.1

signal prop_triggered(prop: StageInteractiveProp, summary: String)

var kind: PropKind = PropKind.COFFEE_BOMB
var paired_portal: StageInteractiveProp = null
var cooldown_remaining: float = 0.0
var windup_remaining: float = 0.0
var portal_accent: Color = Color(0.24, 0.94, 1.0, 1.0)
var dynamic_lifecycle_enabled: bool = false
var lifetime_remaining: float = -1.0
var uses_remaining: int = -1

var _arrival_elapsed: float = ARRIVAL_DURATION_SEC
var _despawning: bool = false
var _despawn_elapsed: float = 0.0
var _waiting_lingering_despawn: bool = false

var _player: PlayerController = null
var _enemies_container: Node2D = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null
var _weapon_controller: WeaponController = null
var _hazards_container: Node2D = null
var _phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 特色建筑/锚点子系统状态
var _firework_rockets: Array[_PropFireworkRocket] = []
var _falling_coins: Array[_FallingCoin] = []
var _hotpot_broth_timer: float = 0.0
var _hotpot_tick_timer: float = 0.0
var _drum_wave_queue: int = 0
var _drum_wave_timer: float = 0.0

var _overclock_heat: float = 0.0
var _overclock_arc_timer: float = 0.0
var _overclock_arc_visual_timer: float = 0.0
var _overclock_arc_target: Vector2 = Vector2.ZERO
var _overclock_player_inside: bool = false

var _dragon_timer: float = 0.0
var _dragon_phase: float = 0.0
var _dragon_hit_tick: float = 0.0
var _dragon_segments: Array[Vector2] = []

var _wish_progress: float = 0.0
var _wish_player_inside: bool = false
var _wish_fortune_index: int = 0
var _last_wish_fortune: String = ""
var _rising_lanterns: Array[_RisingLantern] = []

## 重置跨建筑共享连签计数（新开一局或重开时由竞技场调用）。
static func reset_shared_anchor_state() -> void:
	_shared_punch_streak = 0

## 加载并缓存指定建筑/锚点的高清定制透明立绘（支持 ResourceLoader 与磁盘直读）。
static func get_prop_texture(p_kind: PropKind) -> Texture2D:
	if _prop_texture_cache.has(p_kind):
		return _prop_texture_cache[p_kind] as Texture2D
	if not _PROP_ART_PATHS.has(p_kind):
		return null
	var res_path: String = String(_PROP_ART_PATHS[p_kind])
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D and (loaded as Texture2D).get_width() > 0:
			tex = loaded as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_prop_texture_cache[p_kind] = tex
	return tex

func _ready() -> void:
	_rng.randomize()
	z_index = 22
	queue_redraw()

func setup(
	p_kind: PropKind,
	p_player: PlayerController,
	p_enemies_container: Node2D,
	p_accent: Color = Color(0.24, 0.94, 1.0, 1.0)
) -> void:
	kind = p_kind
	_player = p_player
	_enemies_container = p_enemies_container
	portal_accent = p_accent
	cooldown_remaining = 0.0
	windup_remaining = 0.0
	_firework_rockets.clear()
	_falling_coins.clear()
	_hotpot_broth_timer = 0.0
	_hotpot_tick_timer = 0.0
	_drum_wave_queue = 0
	_drum_wave_timer = 0.0
	_overclock_heat = 0.0
	_overclock_arc_timer = 0.0
	_overclock_arc_visual_timer = 0.0
	_overclock_player_inside = false
	_dragon_timer = 0.0
	_dragon_segments.clear()
	_wish_progress = 0.0
	_wish_player_inside = false
	_rising_lanterns.clear()
	queue_redraw()

## 绑定单局经济、升级磁吸、武器增幅与弹幕容器服务（供各关特色功能建筑与锚点联动）。
func bind_arena_services(
	p_run_state: RunState,
	p_level_up_manager: LevelUpManager,
	p_weapon_controller: WeaponController,
	p_hazards_container: Node2D
) -> void:
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager
	_weapon_controller = p_weapon_controller
	_hazards_container = p_hazards_container

func is_ready() -> bool:
	return (not _despawning) and (not _waiting_lingering_despawn) and cooldown_remaining <= 0.001 and windup_remaining <= 0.001

## 启用动态刷出生命周期（淡入缩放进场 + 超时自动轮换退场 + 使用后收尾退场）。
func enable_dynamic_lifecycle(p_lifetime_sec: float = DEFAULT_DYNAMIC_LIFETIME_SEC, p_max_uses: int = 1) -> void:
	dynamic_lifecycle_enabled = true
	lifetime_remaining = maxf(p_lifetime_sec, 5.0)
	uses_remaining = p_max_uses
	_arrival_elapsed = 0.0
	_despawning = false
	_despawn_elapsed = 0.0
	_waiting_lingering_despawn = false
	scale = Vector2(0.38, 0.38)
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(global_position, 92.0, Color(portal_accent.r, portal_accent.g, portal_accent.b, 0.62), Color(0.95, 0.96, 1.0, 0.42), 0.42)

## 查询当前建筑是否仍有未播完的派生特效（烟花火箭 / 沸汤结界 / 舞龙巡游 / 孔明灯 / 鼓浪 / 落币）。
func has_active_lingering_effects() -> bool:
	return (
		(not _firework_rockets.is_empty())
		or (not _falling_coins.is_empty())
		or _hotpot_broth_timer > 0.001
		or _drum_wave_queue > 0
		or _dragon_timer > 0.001
		or (not _rising_lanterns.is_empty())
	)

## 查询建筑是否已进入退场或收尾等待退场状态。
func is_despawning() -> bool:
	return _despawning or _waiting_lingering_despawn

## 返回进场动画归一化进度（0.0 -> 1.0）。
func get_arrival_progress() -> float:
	return clampf(_arrival_elapsed / ARRIVAL_DURATION_SEC, 0.0, 1.0)

## 触发平滑退场（若尚有持续派生特效则自动等待特效收尾后再淡出销毁）。
func begin_despawn() -> void:
	if _despawning:
		return
	if has_active_lingering_effects():
		_waiting_lingering_despawn = true
		modulate.a = minf(modulate.a, 0.42)
	else:
		_waiting_lingering_despawn = false
		_despawning = true
		_despawn_elapsed = 0.0

func is_new_year_building() -> bool:
	return (
		kind == PropKind.FIRECRACKER_SHRINE
		or kind == PropKind.FORTUNE_PAGODA
		or kind == PropKind.DUMPLING_STALL
		or kind == PropKind.LION_DRUM_STAGE
		or kind == PropKind.DRAGON_PARADE_ANCHOR
		or kind == PropKind.WISH_LANTERN_ANCHOR
	)

func get_active_rocket_count() -> int:
	return _firework_rockets.size()

func is_hotpot_broth_active() -> bool:
	return _hotpot_broth_timer > 0.001

func get_active_dragon_segment_count() -> int:
	return _dragon_segments.size() if _dragon_timer > 0.001 else 0

func get_wish_progress() -> float:
	return _wish_progress

func get_last_wish_fortune() -> String:
	return _last_wish_fortune

func get_punch_streak() -> int:
	return _shared_punch_streak

func get_overclock_heat_ratio() -> float:
	return clampf(_overclock_heat / OVERCLOCK_FULL_HEAT_SEC, 0.0, 1.0)

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_prop(dt)

## 按战斗逻辑时间步长推进机关/锚点状态、持续特效与交互判定（实机与测试共用）。
func step_prop(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_phase += dt * 4.5
	var triggered_now: bool = false

	# 持续推进建筑派生动态效果（即便主体进入冷却或退场也能完整收尾）
	_tick_firework_rockets(dt)
	_tick_falling_coins(dt)
	_tick_hotpot_broth(dt)
	_tick_drum_waves(dt)
	_tick_dragon_parade(dt)
	_tick_rising_lanterns(dt)
	if _overclock_arc_visual_timer > 0.0:
		_overclock_arc_visual_timer = maxf(_overclock_arc_visual_timer - dt, 0.0)

	# 1. 动态进场平滑淡入缩放
	if _arrival_elapsed < ARRIVAL_DURATION_SEC:
		_arrival_elapsed = minf(_arrival_elapsed + dt, ARRIVAL_DURATION_SEC)
		var u: float = clampf(_arrival_elapsed / ARRIVAL_DURATION_SEC, 0.0, 1.0)
		var inv_u: float = 1.0 - u
		var s: float = lerpf(0.38, 1.0, 1.0 - inv_u * inv_u * inv_u) + sin(u * PI) * 0.06
		scale = Vector2(s, s)
		if not _despawning and not _waiting_lingering_despawn:
			modulate = Color(1.0, 1.0, 1.0, clampf(u * 1.25, 0.0, 1.0))

	# 2. 等待派生持续特效结束后的退场衔接
	if _waiting_lingering_despawn:
		_overclock_player_inside = false
		_wish_player_inside = false
		if not has_active_lingering_effects():
			_waiting_lingering_despawn = false
			_despawning = true
			_despawn_elapsed = 0.0
		queue_redraw()
		return false

	# 3. 平滑淡出缩容销毁
	if _despawning:
		_overclock_player_inside = false
		_wish_player_inside = false
		_despawn_elapsed += dt
		var du: float = clampf(_despawn_elapsed / DESPAWN_DURATION_SEC, 0.0, 1.0)
		var ds: float = lerpf(1.0, 0.52, du * du)
		scale = Vector2(ds, ds)
		modulate = Color(1.0, 1.0, 1.0, clampf(1.0 - du, 0.0, 1.0))
		queue_redraw()
		if _despawn_elapsed >= DESPAWN_DURATION_SEC:
			queue_free()
		return false

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(cooldown_remaining - dt, 0.0)
		_overclock_player_inside = false
		_wish_player_inside = false
		_tick_dynamic_lifetime(dt)
		queue_redraw()
		return false

	if kind == PropKind.COFFEE_BOMB and windup_remaining > 0.0:
		windup_remaining = maxf(windup_remaining - dt, 0.0)
		queue_redraw()
		if windup_remaining <= 0.001:
			_detonate_coffee_bomb()
			triggered_now = true
			_on_dynamic_use_consumed()
		return triggered_now

	if _player != null and is_instance_valid(_player) and not _player.is_dead:
		var dist: float = _player.global_position.distance_to(global_position)
		match kind:
			PropKind.COFFEE_BOMB:
				if dist <= COFFEE_TRIGGER_RADIUS_PX:
					windup_remaining = COFFEE_WINDUP_SEC
					AudioManager.play_sfx(&"sfx_ui_click", 0.08, 0.0, 0.04)
			PropKind.FIBER_PORTAL:
				if dist <= PORTAL_TRIGGER_RADIUS_PX and paired_portal != null and is_instance_valid(paired_portal):
					_trigger_portal_warp()
					triggered_now = true
			PropKind.BOUNCE_PAD:
				if dist <= BOUNCE_TRIGGER_RADIUS_PX:
					_trigger_bounce_slam()
					triggered_now = true
			PropKind.FIRECRACKER_SHRINE:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_firecracker_shrine()
					triggered_now = true
			PropKind.FORTUNE_PAGODA:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_fortune_pagoda()
					triggered_now = true
			PropKind.DUMPLING_STALL:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_dumpling_stall()
					triggered_now = true
			PropKind.LION_DRUM_STAGE:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_lion_drum_stage()
					triggered_now = true
			PropKind.PUNCH_CLOCK_ANCHOR:
				if dist <= PUNCH_CLOCK_TRIGGER_RADIUS_PX:
					_trigger_punch_clock()
					triggered_now = true
			PropKind.OVERCLOCK_TOWER_ANCHOR:
				triggered_now = _step_overclock_tower(dt, dist)
			PropKind.DRAGON_PARADE_ANCHOR:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_dragon_parade()
					triggered_now = true
			PropKind.WISH_LANTERN_ANCHOR:
				triggered_now = _step_wish_lantern_altar(dt, dist)

	if triggered_now:
		_on_dynamic_use_consumed()
	else:
		_tick_dynamic_lifetime(dt)

	queue_redraw()
	return triggered_now

func _on_dynamic_use_consumed() -> void:
	if not dynamic_lifecycle_enabled or uses_remaining < 0:
		return
	uses_remaining = maxi(uses_remaining - 1, 0)
	if kind == PropKind.FIBER_PORTAL and paired_portal != null and is_instance_valid(paired_portal):
		paired_portal.uses_remaining = uses_remaining
	if uses_remaining <= 0:
		begin_despawn()
		if kind == PropKind.FIBER_PORTAL and paired_portal != null and is_instance_valid(paired_portal):
			paired_portal.begin_despawn()

func _tick_dynamic_lifetime(dt: float) -> void:
	if not dynamic_lifecycle_enabled or lifetime_remaining < 0.0:
		return
	if windup_remaining > 0.001 or _overclock_player_inside or _wish_player_inside:
		return
	lifetime_remaining = maxf(lifetime_remaining - dt, 0.0)
	if lifetime_remaining <= 0.001:
		begin_despawn()
		if kind == PropKind.FIBER_PORTAL and paired_portal != null and is_instance_valid(paired_portal):
			paired_portal.begin_despawn()

# ==============================================================================
# 一关 / 二关 机关与新锚点逻辑
# ==============================================================================
func _detonate_coffee_bomb() -> void:
	cooldown_remaining = COFFEE_RESPAWN_SEC
	var hits: int = _deal_aoe_damage(global_position, &"prop_coffee_bomb", COFFEE_BLAST_RADIUS_PX, COFFEE_BLAST_DAMAGE, 320.0, 40.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.56, 0.20, 1.0), 1.35)
		VFXManager.spawn_aura_pulse(global_position, COFFEE_BLAST_RADIUS_PX, Color(0.96, 0.54, 0.18, 0.85), Color(0.88, 0.28, 0.14, 0.72), 0.42)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -34.0), "咖啡过载!", Color(1.0, 0.78, 0.24, 1.0), 26)
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_wpn_truck", 0.08, -2.0, 0.06)
	prop_triggered.emit(self, "☕ 引爆过载咖啡机！滚烫咖啡波重创 %d 名敌人！" % hits)

func _trigger_portal_warp() -> void:
	cooldown_remaining = PORTAL_COOLDOWN_SEC
	paired_portal.cooldown_remaining = PORTAL_COOLDOWN_SEC
	var origin: Vector2 = _player.global_position
	var dest: Vector2 = StageWallObstacle.find_safe_open_position(
		paired_portal.global_position + Vector2(0.0, 12.0),
		24.0,
		paired_portal.global_position,
		1320.0
	)
	_player.global_position = dest
	_player.grant_shield_invuln(0.35)
	_player.apply_vent_speed_boost(1.25, 1.30)
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(origin, 96.0, portal_accent, Color(0.82, 0.42, 1.0, 0.90), 0.32)
		VFXManager.spawn_aura_pulse(dest, 112.0, portal_accent, Color(0.36, 1.0, 0.88, 0.94), 0.36)
		VFXManager.spawn_comic_pop(dest + Vector2(0.0, -40.0), "光纤闪现!", portal_accent, 24)
		AudioManager.play_sfx(&"sfx_dash", 0.08, 1.0, 0.04)
	prop_triggered.emit(self, "🌀 穿越光纤传送门！获得短暂无敌与移速 +25%！")

func _trigger_bounce_slam() -> void:
	cooldown_remaining = BOUNCE_COOLDOWN_SEC
	_player.grant_shield_invuln(0.45)
	_player.apply_vent_speed_boost(1.20, 1.40)
	var hits: int = _deal_aoe_damage(global_position, &"prop_bounce_pad", BOUNCE_BLAST_RADIUS_PX, BOUNCE_BLAST_DAMAGE, 420.0, 55.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.82, 0.26, 1.0), 1.30)
		VFXManager.spawn_aura_pulse(global_position, BOUNCE_BLAST_RADIUS_PX, Color(0.96, 0.80, 0.26, 0.82), Color(0.88, 0.34, 0.62, 0.68), 0.40)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -42.0), "蹦床重砸!", Color(1.0, 0.90, 0.28, 1.0), 28)
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 1.5, 0.05)
	prop_triggered.emit(self, "🎪 触发电音蹦床跃起震荡！击飞 %d 名敌人并削减 Boss 心态！" % hits)

func _trigger_punch_clock() -> void:
	cooldown_remaining = PUNCH_CLOCK_COOLDOWN_SEC
	_shared_punch_streak = mini(_shared_punch_streak + 1, PUNCH_CLOCK_MAX_STREAK)
	var gold_gain: int = 12 + _shared_punch_streak * 6
	if _level_up_manager != null:
		gold_gain = maxi(int(roundf(float(gold_gain) * maxf(_level_up_manager.gold_gain_multiplier, 0.1))), gold_gain)
	if _run_state != null:
		_run_state.gold += gold_gain
	_player.apply_temp_crit_boost(PUNCH_CLOCK_CRIT_BONUS, PUNCH_CLOCK_CRIT_SEC)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.88, 0.38, 0.86, 1.0), 1.25)
		VFXManager.spawn_aura_pulse(global_position, 170.0, Color(0.28, 0.94, 1.0, 0.94), Color(1.0, 0.28, 0.82, 0.90), 0.38)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -64.0), "996 连签×%d! +%dG" % [_shared_punch_streak, gold_gain], Color(1.0, 0.42, 0.88, 1.0), 26)
		AudioManager.play_sfx(&"sfx_level_up", 0.06, 0.2, 0.04)
	prop_triggered.emit(self, "🕘 996 考勤打卡成功（连签 ×%d）！+%d 金币 · 8s 暴击 +18%%！" % [_shared_punch_streak, gold_gain])

func _step_overclock_tower(dt: float, dist: float) -> bool:
	_overclock_player_inside = dist <= OVERCLOCK_ZONE_RADIUS_PX
	if not _overclock_player_inside:
		_overclock_heat = maxf(_overclock_heat - dt * 0.85, 0.0)
		return false

	if _weapon_controller != null:
		_weapon_controller.apply_temp_attack_speed_boost(0.35, 0.45)
	_overclock_heat = minf(_overclock_heat + dt, OVERCLOCK_FULL_HEAT_SEC)
	_overclock_arc_timer -= dt
	if _overclock_arc_timer <= 0.0:
		_overclock_arc_timer = OVERCLOCK_ARC_INTERVAL_SEC
		_fire_overclock_chain_arc()

	if _overclock_heat >= OVERCLOCK_FULL_HEAT_SEC - 0.001:
		_overclock_heat = 0.0
		_overclock_player_inside = false
		cooldown_remaining = OVERCLOCK_COOLDOWN_SEC
		var hits: int = _deal_aoe_damage(global_position, &"prop_overclock_tower", OVERCLOCK_VENT_RADIUS_PX, OVERCLOCK_VENT_DAMAGE, 420.0, 55.0)
		_apply_frost_in_radius(global_position, OVERCLOCK_VENT_RADIUS_PX, 0.65, 2.5)
		if is_inside_tree():
			VFXManager.spawn_hit_spark(global_position, Color(0.32, 2.35, 2.55, 1.0), 1.80)
			VFXManager.spawn_aura_pulse(global_position, OVERCLOCK_VENT_RADIUS_PX, Color(0.24, 2.25, 2.55, 0.96), Color(0.56, 0.36, 2.35, 0.90), 0.44)
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -68.0), "液氮过热泄压!", Color(0.36, 0.96, 1.0, 1.0), 28)
			VFXManager.add_camera_trauma(0.24)
			AudioManager.play_sfx(&"sfx_hit_crit", 0.06, 0.4, 0.04)
		prop_triggered.emit(self, "⚡ 量子超频塔满载泄压！冰冻重创 %d 名敌人，快切光纤传送门转场！" % hits)
		return true
	return false

func _fire_overclock_chain_arc() -> void:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return
	var nearest: EnemyBase = null
	var best_d_sq: float = 420.0 * 420.0
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
			var d_sq: float = e.global_position.distance_squared_to(global_position)
			if d_sq < best_d_sq:
				best_d_sq = d_sq
				nearest = e
	if nearest == null:
		return
	var ctx: AttackContext = DamagePipeline.create_environmental_context(&"prop_overclock_tower", OVERCLOCK_ARC_DAMAGE)
	DamagePipeline.process_damage(ctx, nearest, 1.0, 1.0)
	_overclock_arc_target = nearest.global_position
	_overclock_arc_visual_timer = 0.24
	if is_inside_tree():
		VFXManager.spawn_hit_spark(nearest.global_position, Color(0.30, 2.15, 2.55, 1.0), 1.0)

# ==============================================================================
# 三关《赛博春节不夜城》6 大特色高清立绘建筑 & 新奇锚点逻辑
# ==============================================================================
func _trigger_firecracker_shrine() -> void:
	cooldown_remaining = FIRECRACKER_SHRINE_COOLDOWN_SEC
	var hits: int = _deal_aoe_damage(global_position, &"prop_firecracker_shrine", FIRECRACKER_SHRINE_BLAST_RADIUS_PX, FIRECRACKER_SHRINE_DAMAGE, 440.0, 65.0)
	var cleared_bullets: int = _clear_enemy_bullets_in_radius(FIRECRACKER_SHRINE_BLAST_RADIUS_PX)
	_launch_homing_firework_rockets(3)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.42, 0.20, 1.0), 1.45)
		VFXManager.spawn_aura_pulse(global_position, FIRECRACKER_SHRINE_BLAST_RADIUS_PX, Color(0.94, 0.28, 0.20, 0.84), Color(0.96, 0.78, 0.26, 0.72), 0.46)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -72.0), "天雷烟花齐射!", Color(1.0, 0.84, 0.26, 1.0), 28)
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.08, 0.5, 0.05)
	prop_triggered.emit(self, "🏮 点燃天雷烟花炮楼！3 枚自导烟花齐射，重创 %d 怪并震碎 %d 枚弹幕！" % [hits, cleared_bullets])

func _launch_homing_firework_rockets(count: int) -> void:
	var targets: Array[Vector2] = []
	if _enemies_container != null and is_instance_valid(_enemies_container):
		for child: Node in _enemies_container.get_children():
			if child is EnemyBase and (child as EnemyBase).is_alive():
				targets.append((child as EnemyBase).global_position)
	var palette: Array[Color] = [
		Color(1.0, 0.30, 0.22, 1.0),
		Color(1.0, 0.86, 0.26, 1.0),
		Color(1.0, 0.34, 0.76, 1.0),
	]
	for i: int in range(count):
		var dst: Vector2 = Vector2.ZERO
		if i < targets.size():
			dst = targets[i]
		else:
			var ang: float = (TAU * float(i) / float(maxi(count, 1))) + _rng.randf_range(-0.25, 0.25)
			dst = global_position + Vector2.from_angle(ang) * _rng.randf_range(220.0, 340.0)
		var rk: _PropFireworkRocket = _PropFireworkRocket.new()
		rk.start_pos = global_position + Vector2(0.0, -48.0)
		rk.current_pos = rk.start_pos
		rk.target_pos = dst
		rk.duration = 0.42 + float(i) * 0.08
		rk.color = palette[i % palette.size()]
		_firework_rockets.append(rk)

func _tick_firework_rockets(dt: float) -> void:
	if _firework_rockets.is_empty():
		return
	var remain: Array[_PropFireworkRocket] = []
	for rk: _PropFireworkRocket in _firework_rockets:
		rk.elapsed += dt
		var u: float = clampf(rk.elapsed / maxf(rk.duration, 0.05), 0.0, 1.0)
		rk.current_pos = rk.start_pos.lerp(rk.target_pos, u) + Vector2(0.0, -sin(u * PI) * 86.0)
		if u >= 1.0:
			_deal_aoe_damage(rk.target_pos, &"prop_firecracker_shrine", 150.0, 135.0, 360.0, 32.0)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(rk.target_pos, rk.color * 2.1, 1.55)
				VFXManager.spawn_aura_pulse(rk.target_pos, 150.0, rk.color, Color(1.0, 0.88, 0.30, 0.94), 0.36)
		else:
			remain.append(rk)
	_firework_rockets = remain

func _trigger_fortune_pagoda() -> void:
	cooldown_remaining = FORTUNE_PAGODA_COOLDOWN_SEC
	var gold_gain: int = FORTUNE_PAGODA_GOLD
	if _level_up_manager != null:
		gold_gain = maxi(int(roundf(float(FORTUNE_PAGODA_GOLD) * maxf(_level_up_manager.gold_gain_multiplier, 0.1))), FORTUNE_PAGODA_GOLD)
	if _run_state != null:
		_run_state.gold += gold_gain
	var pulled: int = _level_up_manager.magnetize_all_orbs() if _level_up_manager != null else 0
	if _weapon_controller != null:
		_weapon_controller.apply_temp_damage_boost(FORTUNE_PAGODA_DMG_BONUS, FORTUNE_PAGODA_BUFF_SEC)
	for _ci: int in range(10):
		var c: _FallingCoin = _FallingCoin.new()
		c.pos = Vector2(_rng.randf_range(-42.0, 42.0), _rng.randf_range(-68.0, -34.0))
		c.vel = Vector2(_rng.randf_range(-58.0, 58.0), _rng.randf_range(-90.0, -30.0))
		c.remaining = _rng.randf_range(0.75, 1.15)
		_falling_coins.append(c)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.84, 0.30, 1.0), 1.35)
		VFXManager.spawn_aura_pulse(global_position, 240.0, Color(0.96, 0.80, 0.26, 0.82), Color(0.88, 0.34, 0.22, 0.68), 0.44)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -72.0), "摇钱树赐福! +%dG" % gold_gain, Color(1.0, 0.90, 0.30, 1.0), 28)
		AudioManager.play_sfx(&"sfx_level_up", 0.06, 0.2, 0.04)
	prop_triggered.emit(self, "⛩ 摇动赛博财神摇钱树！+%d 金币 · 磁吸 %d 颗经验 · 6s 伤害 +30%%！" % [gold_gain, pulled])

func _tick_falling_coins(dt: float) -> void:
	if _falling_coins.is_empty():
		return
	var remain: Array[_FallingCoin] = []
	for c: _FallingCoin in _falling_coins:
		c.remaining -= dt
		if c.remaining > 0.0:
			c.vel.y += 260.0 * dt
			c.pos += c.vel * dt
			remain.append(c)
	_falling_coins = remain

func _trigger_dumpling_stall() -> void:
	cooldown_remaining = DUMPLING_STALL_COOLDOWN_SEC
	var heal_amt: float = _player.max_hp * DUMPLING_STALL_HEAL_RATIO
	_player.heal(heal_amt)
	_player.grant_shield_invuln(DUMPLING_STALL_SHIELD_SEC)
	_hotpot_broth_timer = DUMPLING_STALL_BROTH_DURATION_SEC
	_hotpot_tick_timer = 0.0
	var pushed: int = _deal_aoe_damage(global_position, &"prop_dumpling_stall", DUMPLING_STALL_STEAM_RADIUS_PX, 32.0, 380.0, 20.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(1.45, 2.25, 1.25, 1.0), 1.45)
		VFXManager.spawn_aura_pulse(global_position, DUMPLING_STALL_STEAM_RADIUS_PX, Color(0.36, 0.88, 0.56, 0.78), Color(0.94, 0.42, 0.18, 0.72), 0.44)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -72.0), "九宫格火锅开涮!", Color(0.42, 1.0, 0.68, 1.0), 26)
		AudioManager.play_sfx(&"sfx_level_up", 0.08, -1.0, 0.04)
	prop_triggered.emit(self, "🥟 九宫格火锅饺子摊开锅！回血 %.0f + 2.5s 无敌 + 5.5s 麻辣沸汤灼烧圈（推开 %d 怪）！" % [heal_amt, pushed])

func _tick_hotpot_broth(dt: float) -> void:
	if _hotpot_broth_timer <= 0.0:
		return
	_hotpot_broth_timer = maxf(_hotpot_broth_timer - dt, 0.0)
	_hotpot_tick_timer -= dt
	if _hotpot_tick_timer <= 0.0:
		_hotpot_tick_timer = 0.50
		_deal_aoe_damage(global_position, &"prop_dumpling_stall", DUMPLING_STALL_STEAM_RADIUS_PX, 26.0, 65.0, 6.0)
		_apply_frost_in_radius(global_position, DUMPLING_STALL_STEAM_RADIUS_PX, 0.70, 0.75)

func _trigger_lion_drum_stage() -> void:
	cooldown_remaining = LION_DRUM_COOLDOWN_SEC
	var hits: int = _deal_aoe_damage(global_position, &"prop_lion_drum", LION_DRUM_RADIUS_PX, LION_DRUM_DAMAGE, 460.0, LION_DRUM_STAGGER)
	_drum_wave_queue = 2
	_drum_wave_timer = 0.22
	_player.apply_vent_speed_boost(1.25, LION_DRUM_BUFF_SEC)
	if _weapon_controller != null:
		_weapon_controller.apply_temp_attack_speed_boost(0.25, LION_DRUM_BUFF_SEC)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.72, 0.24, 1.0), 1.40)
		VFXManager.spawn_aura_pulse(global_position, 220.0, Color(0.96, 0.74, 0.24, 0.84), Color(0.90, 0.24, 0.22, 0.72), 0.36)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -72.0), "咚咚锵! 三连战鼓!", Color(1.0, 0.84, 0.24, 1.0), 28)
		VFXManager.add_camera_trauma(0.22)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 1.5, 0.05)
	prop_triggered.emit(self, "🥁 擂响醒狮电音战鼓台！三连鼓浪震退 %d 怪重创 Boss 失衡 + 6s 双速 +25%%！" % hits)

func _tick_drum_waves(dt: float) -> void:
	if _drum_wave_queue <= 0:
		return
	_drum_wave_timer -= dt
	if _drum_wave_timer <= 0.0:
		_drum_wave_timer = 0.22
		var wave_r: float = 320.0 if _drum_wave_queue == 2 else LION_DRUM_RADIUS_PX
		_drum_wave_queue -= 1
		_deal_aoe_damage(global_position, &"prop_lion_drum", wave_r, 42.0, 260.0, 28.0)
		if is_inside_tree():
			VFXManager.spawn_aura_pulse(global_position, wave_r, Color(0.96, 0.74, 0.24, 0.78), Color(0.90, 0.26, 0.22, 0.68), 0.34)
			AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 0.6, 0.04)

func _trigger_dragon_parade() -> void:
	cooldown_remaining = DRAGON_PARADE_COOLDOWN_SEC
	_dragon_timer = DRAGON_PARADE_DURATION_SEC
	_dragon_phase = 0.0
	_dragon_hit_tick = 0.0
	_update_dragon_segments()
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.80, 0.26, 1.0), 1.45)
		VFXManager.spawn_aura_pulse(global_position, 220.0, Color(0.96, 0.78, 0.24, 0.82), Color(0.28, 0.84, 0.94, 0.72), 0.46)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -76.0), "赛博金龙巡游!", Color(1.0, 0.88, 0.28, 1.0), 30)
		AudioManager.play_sfx(&"sfx_ult_cutin", 0.06, -1.5, 0.05)
	prop_triggered.emit(self, "🐉 唤醒赛博舞龙巡游柱！金龙护体巡游 8 秒，龙火席卷沿途敌群！")

func _update_dragon_segments() -> void:
	_dragon_segments.clear()
	if _player == null or not is_instance_valid(_player):
		return
	var anchor: Vector2 = _player.global_position
	for si: int in range(DRAGON_PARADE_SEGMENTS):
		var t: float = _dragon_phase - float(si) * 0.26
		var r: float = 165.0 + sin(t * 2.1) * 44.0
		var wp: Vector2 = anchor + Vector2(cos(t) * r, sin(t) * r * 0.82)
		_dragon_segments.append(wp)

func _tick_dragon_parade(dt: float) -> void:
	if _dragon_timer <= 0.0:
		return
	_dragon_timer = maxf(_dragon_timer - dt, 0.0)
	_dragon_phase += dt * 3.6
	_update_dragon_segments()
	if _dragon_timer <= 0.0:
		_dragon_segments.clear()
		return
	_dragon_hit_tick -= dt
	if _dragon_hit_tick > 0.0 or _enemies_container == null or not is_instance_valid(_enemies_container):
		return
	_dragon_hit_tick = DRAGON_PARADE_HIT_INTERVAL_SEC
	for child: Node in _enemies_container.get_children():
		if not (child is EnemyBase) or not (child as EnemyBase).is_alive():
			continue
		var e: EnemyBase = child as EnemyBase
		for seg_pos: Vector2 in _dragon_segments:
			if e.global_position.distance_squared_to(seg_pos) <= (38.0 + e.get_hit_radius_px()) * (38.0 + e.get_hit_radius_px()):
				var ctx: AttackContext = DamagePipeline.create_environmental_context(&"prop_dragon_parade", DRAGON_PARADE_SEG_DAMAGE)
				DamagePipeline.process_damage(ctx, e, 1.0, 1.0)
				if e.is_alive():
					var dir: Vector2 = (e.global_position - seg_pos).normalized()
					e.apply_knockback((dir if dir.length_squared() > 0.01 else Vector2.RIGHT) * 210.0)
				if is_inside_tree():
					VFXManager.spawn_hit_spark(e.global_position, Color(0.98, 0.72, 0.24, 1.0), 0.85)
				break

func _step_wish_lantern_altar(dt: float, dist: float) -> bool:
	_wish_player_inside = dist <= WISH_ALTAR_ZONE_RADIUS_PX
	if not _wish_player_inside:
		_wish_progress = maxf(_wish_progress - dt * 0.55, 0.0)
		return false

	_wish_progress = minf(_wish_progress + dt, WISH_ALTAR_REQUIRED_SEC)
	if _wish_progress >= WISH_ALTAR_REQUIRED_SEC - 0.001:
		_wish_progress = 0.0
		_wish_player_inside = false
		cooldown_remaining = WISH_ALTAR_COOLDOWN_SEC
		for li: int in range(3):
			var lt: _RisingLantern = _RisingLantern.new()
			lt.pos = Vector2(float(li - 1) * 34.0, -34.0 - float(li % 2) * 14.0)
			lt.vel = Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-95.0, -70.0))
			lt.remaining = 2.6
			lt.max_life = 2.6
			lt.sway_seed = float(li) * 1.9
			_rising_lanterns.append(lt)

		var roll: int = _wish_fortune_index % 3
		_wish_fortune_index += 1
		var summary: String = ""
		match roll:
			0:
				_last_wish_fortune = "上上签 · 鸿运当头"
				if _level_up_manager != null:
					_level_up_manager.grant_permanent_damage_bonus(0.06)
				_player.apply_temp_crit_boost(0.20, 10.0)
				summary = "🏮 放飞孔明灯抽中【上上签 · 鸿运当头】！永久伤害 +6%% + 10s 暴击 +20%%！"
			1:
				_last_wish_fortune = "发财签 · 招财进宝"
				if _run_state != null:
					_run_state.gold += 48
				var sucked: int = _level_up_manager.magnetize_all_orbs() if _level_up_manager != null else 0
				summary = "🏮 放飞孔明灯抽中【发财签 · 招财进宝】！+48 金币 + 全图吸取 %d 颗经验！" % sucked
			_:
				_last_wish_fortune = "平安签 · 岁岁平安"
				_player.heal(_player.max_hp * 0.25)
				_player.add_temp_shield(60.0, 12.0)
				if _run_state != null:
					_run_state.ult_energy = minf(_run_state.ult_energy + 35.0, 100.0)
				summary = "🏮 放飞孔明灯抽中【平安签 · 岁岁平安】！回血 25%% + 60 护盾 + 35 奥义！"

		if is_inside_tree():
			VFXManager.spawn_hit_spark(global_position, Color(0.98, 0.82, 0.30, 1.0), 1.40)
			VFXManager.spawn_aura_pulse(global_position, 220.0, Color(0.96, 0.80, 0.28, 0.82), Color(0.92, 0.32, 0.22, 0.72), 0.48)
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -78.0), _last_wish_fortune + "!", Color(1.0, 0.92, 0.36, 1.0), 28)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.6, 0.04)
		prop_triggered.emit(self, summary)
		return true
	return false

func _tick_rising_lanterns(dt: float) -> void:
	if _rising_lanterns.is_empty():
		return
	var remain: Array[_RisingLantern] = []
	for lt: _RisingLantern in _rising_lanterns:
		lt.remaining -= dt
		if lt.remaining > 0.0:
			lt.pos += lt.vel * dt
			lt.pos.x += sin(_phase * 1.4 + lt.sway_seed) * 18.0 * dt
			remain.append(lt)
	_rising_lanterns = remain

func _clear_enemy_bullets_in_radius(radius_px: float) -> int:
	var cleared: int = 0
	var r_sq: float = radius_px * radius_px
	if _hazards_container != null and is_instance_valid(_hazards_container):
		var snapshot: Array[Node] = _hazards_container.get_children()
		for child: Node in snapshot:
			if child is HazardBase and is_instance_valid(child):
				var hz: HazardBase = child as HazardBase
				if hz.is_contact_hazard or not hz.visible:
					continue
				if hz.global_position.distance_squared_to(global_position) <= r_sq:
					cleared += 1
					if PoolManager.is_managed_node(hz):
						PoolManager.release_node(hz)
					else:
						hz.queue_free()
	return cleared

func _deal_aoe_damage(center: Vector2, source_id: StringName, radius_px: float, dmg: float, knockback: float, stagger_bonus: float) -> int:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return 0
	var hits: int = 0
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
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

func _apply_frost_in_radius(center: Vector2, radius_px: float, speed_mult: float, duration_sec: float) -> void:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
			if e.global_position.distance_to(center) <= radius_px + e.get_hit_radius_px():
				e.apply_frost_slow(speed_mult, duration_sec)

# ==============================================================================
# 高清立绘建筑 & 动态特效渲染
# ==============================================================================
func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_phase)
	match kind:
		PropKind.COFFEE_BOMB:
			_draw_coffee_bomb(pulse)
		PropKind.FIBER_PORTAL:
			_draw_fiber_portal()
		PropKind.BOUNCE_PAD:
			_draw_bounce_pad(pulse)
		PropKind.FIRECRACKER_SHRINE:
			_draw_illustrated_landmark(pulse, FIRECRACKER_SHRINE_COOLDOWN_SEC, Color(1.0, 0.30, 0.22, 1.0), Color(1.0, 0.86, 0.30, 1.0), "【天雷烟花炮楼】", "清弹幕 · 3发追踪烟花", 136.0)
		PropKind.FORTUNE_PAGODA:
			_draw_illustrated_landmark(pulse, FORTUNE_PAGODA_COOLDOWN_SEC, Color(1.0, 0.84, 0.24, 1.0), Color(1.0, 0.92, 0.42, 1.0), "【财神摇钱树】", "+金币 · 吸经验 · +30%伤", 142.0)
		PropKind.DUMPLING_STALL:
			if _hotpot_broth_timer > 0.001:
				var ba: float = clampf(_hotpot_broth_timer / DUMPLING_STALL_BROTH_DURATION_SEC, 0.25, 1.0)
				draw_circle(Vector2.ZERO, DUMPLING_STALL_STEAM_RADIUS_PX, Color(0.88, 0.28, 0.16, 0.11 * ba))
				draw_arc(Vector2.ZERO, DUMPLING_STALL_STEAM_RADIUS_PX, 0.0, TAU, 40, Color(0.94, 0.44, 0.18, 0.58 * ba), 2.4, true)
			_draw_illustrated_landmark(pulse, DUMPLING_STALL_COOLDOWN_SEC, Color(0.36, 0.98, 0.62, 1.0), Color(1.0, 0.88, 0.38, 1.0), "【九宫格火锅摊】", "+28%血 · 2.5s无敌 · 沸汤", 140.0)
		PropKind.LION_DRUM_STAGE:
			_draw_illustrated_landmark(pulse, LION_DRUM_COOLDOWN_SEC, Color(1.0, 0.54, 0.20, 1.0), Color(1.0, 0.88, 0.32, 1.0), "【醒狮战鼓戏台】", "三连鼓浪破防 · 双速+25%", 142.0)
		PropKind.PUNCH_CLOCK_ANCHOR:
			var streak_sub: String = "连签×%d · +金 · 8s暴击+18%%" % maxi(_shared_punch_streak, 1)
			_draw_illustrated_landmark(pulse, PUNCH_CLOCK_COOLDOWN_SEC, Color(1.0, 0.34, 0.82, 1.0), Color(0.32, 0.94, 1.0, 1.0), "【996 打卡锚点】", streak_sub, 128.0)
		PropKind.OVERCLOCK_TOWER_ANCHOR:
			_draw_overclock_zone(pulse)
			var heat_pct: int = int(roundf(get_overclock_heat_ratio() * 100.0))
			var sub_oc: String = ("站圈超频 %d%% · 链雷+35%%攻速" % heat_pct) if _overclock_heat > 0.05 else "站圈 +35%攻速 · 满热冰爆"
			_draw_illustrated_landmark(pulse, OVERCLOCK_COOLDOWN_SEC, Color(0.24, 0.94, 1.0, 1.0), Color(0.64, 0.98, 1.0, 1.0), "【量子超频塔】", sub_oc, 140.0)
		PropKind.DRAGON_PARADE_ANCHOR:
			_draw_illustrated_landmark(pulse, DRAGON_PARADE_COOLDOWN_SEC, Color(1.0, 0.78, 0.22, 1.0), Color(0.32, 0.96, 1.0, 1.0), "【赛博舞龙柱】", "8s金龙巡游护体灼烧", 150.0)
		PropKind.WISH_LANTERN_ANCHOR:
			_draw_wish_altar_zone(pulse)
			var wish_pct: int = int(roundf(clampf(_wish_progress / WISH_ALTAR_REQUIRED_SEC, 0.0, 1.0) * 100.0))
			var sub_w: String = ("祈福中 %d%%..." % wish_pct) if _wish_progress > 0.05 else "站圈2.2s 放孔明灯抽上上签"
			_draw_illustrated_landmark(pulse, WISH_ALTAR_COOLDOWN_SEC, Color(1.0, 0.72, 0.22, 1.0), Color(1.0, 0.92, 0.46, 1.0), "【孔明灯许愿坛】", sub_w, 138.0)

	_draw_dynamic_overlays(pulse)

func _draw_illustrated_landmark(
	pulse: float,
	max_cd: float,
	primary_col: Color,
	trim_col: Color,
	title_txt: String,
	sub_txt: String,
	sprite_px: float
) -> void:
	var ready_now: bool = cooldown_remaining <= 0.001
	var alpha: float = 1.0 if ready_now else 0.50
	var font: Font = ThemeDB.fallback_font
	var bob: float = sin(_phase * 0.75) * (2.6 if ready_now else 0.0)

	# 1. 写实接地阴影与克制的交互基座环
	draw_set_transform(Vector2(0.0, 24.0), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, 60.0, Color(0.02, 0.02, 0.04, 0.48 * alpha))
	draw_circle(Vector2.ZERO, 38.0, Color(0.01, 0.01, 0.02, 0.32 * alpha))
	draw_arc(Vector2.ZERO, 62.0 + (pulse * 2.5 if ready_now else 0.0), 0.0, TAU, 40, Color(primary_col.r, primary_col.g, primary_col.b, 0.56 * alpha), 2.4 if ready_now else 1.6, true)
	if not ready_now:
		var prog: float = clampf(1.0 - cooldown_remaining / maxf(max_cd, 0.1), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 52.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, Color(trim_col.r, trim_col.g, trim_col.b, 0.78), 3.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 高清写实建筑立绘（去光晕杂讯，保持材质真实感）
	var tex: Texture2D = get_prop_texture(kind)
	if tex != null:
		var half_s: float = sprite_px * 0.5
		var dst: Rect2 = Rect2(-half_s, -sprite_px * 0.72 + bob * 0.45, sprite_px, sprite_px)
		var tint: Color = Color.WHITE if ready_now else Color(0.56, 0.54, 0.58, 0.82)
		draw_texture_rect(tex, dst, false, tint)
	else:
		draw_circle(Vector2(0.0, -16.0), 28.0, Color(primary_col.r, primary_col.g, primary_col.b, 0.85 * alpha))

	# 3. 建筑铭牌暗条 + 清晰功能副标
	draw_rect(Rect2(-76.0, 44.0, 152.0, 34.0), Color(0.07, 0.02, 0.04, 0.82 * alpha), true)
	draw_rect(Rect2(-76.0, 44.0, 152.0, 34.0), Color(trim_col.r, trim_col.g, trim_col.b, 0.45 * alpha), false, 1.4)
	draw_string(font, Vector2(-76.0, 58.0), title_txt, HORIZONTAL_ALIGNMENT_CENTER, 152.0, 13, Color(trim_col.r, trim_col.g, trim_col.b, 1.0 * alpha))
	var bottom_txt: String = sub_txt if ready_now else ("充能 %.0fs" % ceilf(cooldown_remaining))
	draw_string(font, Vector2(-80.0, 73.0), bottom_txt, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 11, Color(0.98, 0.96, 0.92, 0.94 * alpha))

func _draw_overclock_zone(pulse: float) -> void:
	if cooldown_remaining > 0.001:
		return
	var heat_r: float = get_overclock_heat_ratio()
	var zone_col: Color = Color(0.24, 0.94, 1.0, 0.10 + 0.14 * heat_r)
	if heat_r > 0.72:
		zone_col = Color(1.0, 0.44, 0.24, 0.18 + 0.12 * pulse)
	draw_circle(Vector2.ZERO, OVERCLOCK_ZONE_RADIUS_PX, zone_col)
	draw_arc(Vector2.ZERO, OVERCLOCK_ZONE_RADIUS_PX, 0.0, TAU, 36, Color(0.28, 0.96, 1.0, 0.65), 2.4, true)
	if heat_r > 0.01:
		draw_arc(Vector2.ZERO, OVERCLOCK_ZONE_RADIUS_PX - 6.0, -PI * 0.5, -PI * 0.5 + TAU * heat_r, 36, Color(1.0, 0.62, 0.22, 0.94), 4.0, true)

func _draw_wish_altar_zone(pulse: float) -> void:
	if cooldown_remaining > 0.001:
		return
	var prog: float = clampf(_wish_progress / WISH_ALTAR_REQUIRED_SEC, 0.0, 1.0)
	draw_circle(Vector2.ZERO, WISH_ALTAR_ZONE_RADIUS_PX, Color(1.0, 0.78, 0.22, 0.10 + 0.16 * prog))
	draw_arc(Vector2.ZERO, WISH_ALTAR_ZONE_RADIUS_PX, 0.0, TAU, 36, Color(1.0, 0.84, 0.28, 0.68 + 0.18 * pulse), 2.6, true)
	if prog > 0.01:
		draw_arc(Vector2.ZERO, WISH_ALTAR_ZONE_RADIUS_PX - 6.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 36, Color(0.98, 0.82, 0.28, 0.88), 3.6, true)

func _draw_dynamic_overlays(pulse: float) -> void:
	# 1. 天雷烟花炮楼自导烟花火箭
	for rk: _PropFireworkRocket in _firework_rockets:
		var lc: Vector2 = to_local(rk.current_pos)
		var lt: Vector2 = to_local(rk.target_pos)
		draw_arc(lt, 42.0, 0.0, TAU, 20, Color(rk.color.r, rk.color.g, rk.color.b, 0.78), 2.2, true)
		draw_circle(lc, 8.0, rk.color)
		draw_circle(lc, 4.0, Color.WHITE)

	# 2. 财神摇钱树飘落金元宝
	for c: _FallingCoin in _falling_coins:
		var a: float = clampf(c.remaining, 0.0, 1.0)
		draw_circle(c.pos, 6.5, Color(1.0, 0.86, 0.24, a))
		draw_rect(Rect2(c.pos - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), Color(0.32, 0.08, 0.08, a), true)

	# 3. 量子超频塔链雷电弧（收敛亮度，避免 HDR 泛白）
	if _overclock_arc_visual_timer > 0.001:
		var dst: Vector2 = to_local(_overclock_arc_target)
		var src: Vector2 = Vector2(0.0, -56.0)
		var mid: Vector2 = src.lerp(dst, 0.5) + Vector2(-dst.y, dst.x).normalized() * 18.0
		draw_polyline(PackedVector2Array([src, mid, dst]), Color(0.32, 0.88, 1.0, 0.82), 3.2, true)
		draw_polyline(PackedVector2Array([src, mid, dst]), Color(0.88, 0.98, 1.0, 0.92), 1.4, true)

	# 4. 赛博舞龙 10 节金红巡游巨龙（柔和金属红金质感）
	if _dragon_timer > 0.001 and _dragon_segments.size() >= 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for seg: Vector2 in _dragon_segments:
			pts.append(to_local(seg))
		draw_polyline(pts, Color(0.76, 0.14, 0.14, 0.86), 20.0, true)
		draw_polyline(pts, Color(0.95, 0.74, 0.24, 0.92), 11.0, true)
		for i: int in range(pts.size() - 1, -1, -1):
			var r_seg: float = lerpf(15.0, 7.5, float(i) / float(pts.size()))
			draw_circle(pts[i], r_seg + 2.0, Color(0.14, 0.03, 0.03, 0.88))
			draw_circle(pts[i], r_seg, Color(0.95, 0.76, 0.26, 0.94) if (i % 2 == 0) else Color(0.84, 0.18, 0.16, 0.94))
		var head: Vector2 = pts[0]
		var head_dir: Vector2 = (pts[0] - pts[1]).normalized() if pts.size() >= 2 else Vector2.RIGHT
		draw_circle(head, 18.0, Color(0.96, 0.76, 0.24, 0.96))
		draw_circle(head + head_dir * 8.0, 4.5, Color(0.32, 0.88, 0.96, 0.95))
		draw_circle(head + head_dir * 32.0, 9.0 + pulse * 2.0, Color(0.38, 0.88, 0.96, 0.82))

	# 5. 放飞升空的暖金孔明灯（纸灯暖光不刺眼）
	for lt: _RisingLantern in _rising_lanterns:
		var u: float = clampf(lt.remaining / maxf(lt.max_life, 0.1), 0.0, 1.0)
		draw_circle(lt.pos, 18.0, Color(0.98, 0.64, 0.22, 0.16 * u))
		draw_rect(Rect2(lt.pos - Vector2(9.0, 12.0), Vector2(18.0, 24.0)), Color(0.96, 0.74, 0.28, 0.92 * u), true)
		draw_rect(Rect2(lt.pos - Vector2(9.0, 12.0), Vector2(18.0, 24.0)), Color(0.72, 0.20, 0.14, 0.88 * u), false, 1.8)
		draw_circle(lt.pos + Vector2(0.0, 5.0), 4.0, Color(1.0, 0.90, 0.48, 0.92 * u))

func _draw_coffee_bomb(pulse: float) -> void:
	var tex: Texture2D = get_prop_texture(PropKind.COFFEE_BOMB)
	var ready_now: bool = cooldown_remaining <= 0.001
	var alpha: float = 1.0 if ready_now else 0.52
	if windup_remaining > 0.0:
		var u: float = clampf(1.0 - windup_remaining / COFFEE_WINDUP_SEC, 0.0, 1.0)
		draw_circle(Vector2.ZERO, COFFEE_BLAST_RADIUS_PX * u, Color(0.96, 0.44, 0.16, 0.16 + 0.12 * u))
		draw_arc(Vector2.ZERO, COFFEE_BLAST_RADIUS_PX, 0.0, TAU, 44, Color(0.98, 0.48, 0.18, 0.78), 2.6, true)
	# 接地阴影与克制状态环
	draw_set_transform(Vector2(0.0, 20.0), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, 44.0, Color(0.02, 0.02, 0.03, 0.50 * alpha))
	draw_circle(Vector2.ZERO, 36.0, Color(0.26, 0.22, 0.20, 0.26 * alpha))
	if ready_now:
		draw_arc(Vector2.ZERO, 46.0 + pulse * 2.0, 0.0, TAU, 32, Color(0.94, 0.58, 0.24, 0.62), 2.4, true)
	else:
		var ratio: float = clampf(1.0 - cooldown_remaining / COFFEE_RESPAWN_SEC, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 42.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.90, 0.56, 0.24, 0.65), 2.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex != null:
		var shake_x: float = sin(_phase * 18.0) * 2.5 if windup_remaining > 0.0 else 0.0
		var tint: Color = Color(1.30, 0.98, 0.86, 1.0) if windup_remaining > 0.0 else (Color(1.24, 1.24, 1.26, 1.0) if ready_now else Color(0.60, 0.56, 0.56, 0.80))
		draw_texture_rect(tex, Rect2(-52.0 + shake_x, -68.0, 104.0, 104.0), false, tint)
	else:
		draw_rect(Rect2(-18.0, -22.0, 36.0, 38.0), Color(0.32, 0.24, 0.20, alpha), true)
	var f1: Font = ThemeDB.fallback_font
	draw_string(f1, Vector2(-46.0, 50.0), "【过载咖啡机】", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 11, Color(0.98, 0.84, 0.50, 0.92 * alpha))

func _draw_fiber_portal() -> void:
	var tex: Texture2D = get_prop_texture(PropKind.FIBER_PORTAL)
	var ready_now: bool = cooldown_remaining <= 0.001
	var col: Color = portal_accent if ready_now else Color(0.36, 0.44, 0.52, 0.55)
	draw_set_transform(Vector2(0.0, 10.0), 0.0, Vector2(1.0, 0.54))
	draw_circle(Vector2.ZERO, 52.0, Color(0.02, 0.03, 0.05, 0.48))
	draw_circle(Vector2.ZERO, 40.0, Color(0.16, 0.26, 0.36, 0.26))
	if ready_now:
		draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.62), 2.4, true)
	else:
		var pr: float = clampf(1.0 - cooldown_remaining / PORTAL_COOLDOWN_SEC, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 48.0, -PI * 0.5, -PI * 0.5 + TAU * pr, 28, Color(col.r, col.g, col.b, 0.72), 2.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex != null:
		var tint: Color = Color(1.24, 1.26, 1.30, 1.0) if ready_now else Color(0.60, 0.62, 0.68, 0.78)
		draw_texture_rect(tex, Rect2(-52.0, -48.0, 104.0, 104.0), false, tint)
	else:
		draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 32, col, 2.4, true)
	var f2: Font = ThemeDB.fallback_font
	draw_string(f2, Vector2(-46.0, 62.0), "【光纤传送门】", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 11, Color(0.76, 0.92, 0.98, 0.90))

func _draw_bounce_pad(pulse: float) -> void:
	var tex: Texture2D = get_prop_texture(PropKind.BOUNCE_PAD)
	var ready_b: bool = cooldown_remaining <= 0.001
	draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.48))
	draw_circle(Vector2.ZERO, 50.0, Color(0.02, 0.02, 0.03, 0.50))
	draw_circle(Vector2.ZERO, 40.0, Color(0.28, 0.24, 0.16, 0.26))
	if ready_b:
		draw_arc(Vector2.ZERO, 52.0 + pulse * 2.0, 0.0, TAU, 36, Color(0.94, 0.78, 0.28, 0.62), 2.4, true)
	else:
		var br: float = clampf(1.0 - cooldown_remaining / BOUNCE_COOLDOWN_SEC, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 46.0, -PI * 0.5, -PI * 0.5 + TAU * br, 28, Color(0.92, 0.76, 0.30, 0.72), 2.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex != null:
		var bob: float = sin(_phase * 1.1) * 1.4 if ready_b else 0.0
		var tint: Color = Color(1.24, 1.24, 1.26, 1.0) if ready_b else Color(0.60, 0.58, 0.56, 0.80)
		draw_texture_rect(tex, Rect2(-52.0, -56.0 + bob, 104.0, 104.0), false, tint)
	else:
		draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 28, Color(0.90, 0.74, 0.26, 0.80), 2.4, true)
	var f3: Font = ThemeDB.fallback_font
	draw_string(f3, Vector2(-46.0, 62.0), "【电音蹦床】", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 11, Color(0.98, 0.88, 0.48, 0.92))

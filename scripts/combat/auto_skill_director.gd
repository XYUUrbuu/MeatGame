class_name AutoSkillDirector
extends Node
## 自动绝技与暴击显灵调度中心（从 WeaponController 解耦出 S04–S22 与 R19 咧嘴暴击猫）。
##
## 职责：
## - 统一管理全部 15 项自动释放绝技（S04/S05/S06/S10/S11/S12/S13/S14/S16/S17/S18/S21/S22/S24/S25）与 R19 暴击显灵；
## - 维护 1.25s 全局大型演出错峰门控（AUTO_SKILL_STAGGER_SEC）与控制流羁绊冷却倍率；
## - 向 CombatHUD 提供实时自动绝技冷却快照（get_hud_cooldown_snapshots）。

## 全局大型自动绝技错峰释放间隔（秒）：避免多个绝技同帧齐爆导致同屏特效过密。
const AUTO_SKILL_STAGGER_SEC: float = 1.25

const _HUPOWANG_COOLDOWNS: Array[float] = [5.00, 4.45, 3.95, 3.45, 3.00]
const _HUPOWANG_DAMAGES: Array[float] = [32.0, 44.0, 58.0, 74.0, 92.0]
const _HUPOWANG_RADII: Array[float] = [130.0, 144.0, 158.0, 172.0, 186.0]

const _SUPER_PIE_COOLDOWNS: Array[float] = [12.5, 11.2, 10.0, 8.8, 7.6]
const _SUPER_PIE_DAMAGES: Array[float] = [48.0, 66.0, 86.0, 108.0, 132.0]

const _MEETING_PULL_COOLDOWNS: Array[float] = [13.5, 12.0, 10.6, 9.2, 8.0]
const _MEETING_PULL_DAMAGES: Array[float] = [30.0, 42.0, 56.0, 72.0, 90.0]
const _MEETING_PULL_RADIUS_PX: float = 240.0

const _CYBER_DRAGON_COOLDOWNS: Array[float] = [15.0, 13.8, 12.6, 11.4, 10.2]
const _CYBER_DRAGON_BITE_DAMAGES: Array[float] = [22.0, 29.0, 37.0, 46.0, 56.0]
const _CYBER_DRAGON_COUNTS: Array[int] = [1, 1, 1, 2, 2]

const _COME_HERE_COOLDOWNS: Array[float] = [14.5, 13.2, 12.0, 10.8, 9.6]
const _COME_HERE_DAMAGES: Array[float] = [38.0, 52.0, 68.0, 88.0, 110.0]
const _COME_HERE_RANGES: Array[float] = [920.0, 1000.0, 1080.0, 1160.0, 1240.0]
const _COME_HERE_PULL_SPEEDS: Array[float] = [780.0, 865.0, 950.0, 1035.0, 1120.0]
const _COME_HERE_BLAST_RADII: Array[float] = [235.0, 255.0, 275.0, 295.0, 315.0]

const _LOVE_MYSELF_COOLDOWNS: Array[float] = [16.5, 15.2, 14.0, 12.8, 11.6]
const _LOVE_MYSELF_HEAL_RATIOS: Array[float] = [0.08, 0.10, 0.12, 0.14, 0.16]
const _LOVE_MYSELF_BASE_SHIELDS: Array[float] = [10.0, 14.0, 18.0, 22.0, 28.0]
const _LOVE_MYSELF_HEART_COUNTS: Array[int] = [4, 5, 6, 7, 8]
const _LOVE_MYSELF_DAMAGES: Array[float] = [18.0, 24.0, 31.0, 39.0, 48.0]

const _TIME_STOP_COOLDOWNS: Array[float] = [28.0, 26.0, 24.0, 22.0, 20.0]
const _TIME_STOP_DURATIONS: Array[float] = [2.2, 2.6, 3.0, 3.3, 3.6]
const _TIME_STOP_MAX_CYCLE_CD_REDUCTION: float = 3.0
const _TIME_STOP_SHATTER_DAMAGES: Array[float] = [48.0, 64.0, 82.0, 104.0, 128.0]
const _TIME_STOP_SHATTER_RADII: Array[float] = [580.0, 640.0, 700.0, 760.0, 820.0]

const _RUN_AWAY_COOLDOWNS: Array[float] = [14.5, 13.0, 11.5, 10.0, 8.8]
const _RUN_AWAY_DURATIONS: Array[float] = [3.0, 3.3, 3.6, 3.9, 4.2]
const _RUN_AWAY_ESCAPE_RADII: Array[float] = [190.0, 210.0, 230.0, 250.0, 270.0]
const _RUN_AWAY_ESCAPE_DAMAGES: Array[float] = [32.0, 44.0, 58.0, 74.0, 92.0]
const _RUN_AWAY_MINE_DAMAGES: Array[float] = [26.0, 35.0, 46.0, 58.0, 72.0]
const _RUN_AWAY_MINE_COUNTS: Array[int] = [6, 7, 9, 10, 12]

const _DAIPAI_COOLDOWNS: Array[float] = [12.5, 11.4, 10.3, 9.2, 8.2]
const _DAIPAI_DAMAGES: Array[float] = [52.0, 68.0, 86.0, 108.0, 132.0]
const _DAIPAI_RADII: Array[float] = [175.0, 195.0, 215.0, 235.0, 260.0]

const _NO_SUCH_COOLDOWNS: Array[float] = [16.5, 15.2, 14.0, 12.8, 11.6]
const _NO_SUCH_TARGETS: Array[int] = [3, 4, 5, 6, 7]
const _NO_SUCH_EXEC_RATIOS: Array[float] = [0.20, 0.24, 0.28, 0.32, 0.36]
const _NO_SUCH_DAMAGES: Array[float] = [44.0, 58.0, 74.0, 92.0, 114.0]
const _NO_SUCH_VANISH_SECS: Array[float] = [0.65, 0.75, 0.85, 0.95, 1.05]

const _HANDCUFF_COOLDOWNS: Array[float] = [14.0, 12.5, 11.0]
const _HANDCUFF_MAX_LINKED: Array[int] = [4, 5, 6]
const _HANDCUFF_DURATIONS: Array[float] = [4.0, 4.5, 5.0]
const _HANDCUFF_TRANSFER_RATIOS: Array[float] = [0.25, 0.32, 0.40]

const _CRAZY_THURSDAY_COOLDOWNS: Array[float] = [20.0, 18.0, 16.0]
const _CRAZY_THURSDAY_METEORS: Array[int] = [12, 16, 20]
const _CRAZY_THURSDAY_SHIELDS: Array[float] = [30.0, 45.0, 60.0]

const _DAYUN_COOLDOWNS: Array[float] = [3.20, 3.01, 2.82, 2.62, 2.43]
const _DAYUN_DAMAGES: Array[float] = [68.0, 80.0, 94.0, 110.0, 129.0]
const _DAYUN_RANGE_PX: float = 680.0
const _TRUCK_BASE_HALF_WIDTH: float = 45.0
const _TRUCK_WIDTH_GROWTH_PER_LV: float = 0.12
const _TRUCK_BASE_SPEED: float = 740.0
const _TRUCK_SPEED_BONUS_PER_LV: float = 75.0
const _TRUCK_SPAWN_BACK_OFFSET: float = 460.0
const _TRUCK_TRAVEL_RANGE: float = 1180.0
const _TRUCK_KNOCKBACK: float = 440.0
const _TRUCK_TRAUMA: float = 0.24

const _DING_COOLDOWNS: Array[float] = [2.05, 1.90, 1.75, 1.60, 1.35]
const _DING_DAMAGES: Array[float] = [28.0, 33.0, 39.0, 45.0, 56.0]
const _DING_BOUNCE_COUNTS: Array[int] = [3, 4, 5, 6, 9]
const _DING_RANGE_PX: float = 540.0
const _DING_EVO_RANGE_PX: float = 580.0

const _GAZI_COOLDOWNS: Array[float] = [11.5, 10.7, 9.9, 9.1, 8.3]
const _GAZI_DAMAGES: Array[float] = [42.0, 56.0, 70.0, 86.0, 102.0]
const _GAZI_GOLD_CAPS: Array[int] = [4, 6, 8, 10, 12]

const _FLIP_TABLE_COOLDOWNS: Array[float] = [13.5, 12.6, 11.7, 10.8, 9.9]
const _FLIP_TABLE_DAMAGES: Array[float] = [54.0, 70.0, 88.0, 108.0, 128.0]
const _FLIP_TABLE_RADII: Array[float] = [84.0, 90.0, 98.0, 105.0, 112.0]

const _XIONGDA_COOLDOWNS: Array[float] = [12.5, 11.7, 10.9, 10.1, 9.3]
const _XIONGDA_SHIELDS: Array[float] = [16.0, 21.0, 26.0, 31.0, 36.0]
const _XIONGDA_DAMAGES: Array[float] = [44.0, 58.0, 74.0, 90.0, 108.0]
const _XIONGDA_RADII: Array[float] = [168.0, 178.0, 188.0, 198.0, 208.0]

const _JIAHAO_COOLDOWNS: Array[float] = [13.0, 12.1, 11.2, 10.4, 9.6]
const _JIAHAO_DAMAGES: Array[float] = [18.0, 24.0, 30.0, 36.0, 42.0]
const _JIAHAO_RADII: Array[float] = [215.0, 230.0, 245.0, 260.0, 275.0]

const _FLY_COOLDOWNS: Array[float] = [12.0, 11.2, 10.4, 9.6, 8.8]
const _FLY_DAMAGES: Array[float] = [36.0, 47.0, 59.0, 71.0, 84.0]
const _FLY_BLAST_COUNTS: Array[int] = [4, 4, 5, 5, 6]

const _CHUYING_COOLDOWNS: Array[float] = [11.5, 10.7, 9.9, 9.2, 8.5]
const _CHUYING_DAMAGES: Array[float] = [52.0, 68.0, 86.0, 104.0, 124.0]
const _CHUYING_RADII: Array[float] = [195.0, 208.0, 220.0, 232.0, 245.0]

const _MJ_COOLDOWNS: Array[float] = [10.0, 9.3, 8.6, 8.0, 7.4]
const _MJ_DAMAGES: Array[float] = [30.0, 40.0, 50.0, 61.0, 72.0]
const _MJ_COUNTS: Array[int] = [3, 3, 4, 4, 5]

const _FAT_COURAGE_COOLDOWNS: Array[float] = [11.0, 10.3, 9.6, 8.9, 8.2]
const _FAT_COURAGE_DAMAGES: Array[float] = [48.0, 64.0, 81.0, 99.0, 118.0]
const _FAT_COURAGE_RADII: Array[float] = [165.0, 178.0, 190.0, 202.0, 215.0]
const _FAT_COURAGE_GOLD_CAPS: Array[int] = [2, 3, 4, 5, 6]

const _ZHOUXIAOQI_COOLDOWNS: Array[float] = [14.0, 13.1, 12.2, 11.3, 10.4]
const _ZHOUXIAOQI_DAMAGES: Array[float] = [56.0, 74.0, 93.0, 113.0, 134.0]
const _ZHOUXIAOQI_RADII: Array[float] = [280.0, 300.0, 340.0, 360.0, 385.0]

const _GRIN_CAT_VFX_ICD_SEC: float = 1.60
const _GRIN_CAT_SPLASH_DMG_PER_STACK: float = 16.0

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
signal handcuff_link_spawned(entity: SkillHandcuffLinkEntity)
signal crazy_thursday_spawned(entity: SkillCrazyThursdayEntity)
signal truck_spawned(projectile: PlayerProjectile, ctx: AttackContext)
signal ding_chain_spawned(entity: WeaponDingChainEntity)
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

## 控制流羁绊等系统赋予的自动绝技专属冷却倍率（常规 1.0，控场摸鱼 2 阶为 0.85）。
var auto_skill_cooldown_multiplier: float = 1.0

var _owner_wc: Node = null
var _player: PlayerController = null
var _run_state: RunState = null
var _level_up_manager: Node = null
var _owner_dmg_mult: float = 1.0
var _owner_cd_mult: float = 1.0
var _owner_skill_cd_mult: float = 1.0
var _owner_fever_cd_mult: float = 1.0
var _owner_range_mult: float = 1.0
var _owner_bonus_proj_count: int = 0
var _owner_bonus_proj_size: float = 1.0
var _owner_temp_dmg_mult: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _hupowang_level: int = 0
var _hupowang_cooldown: float = 0.0
var _super_pie_level: int = 0
var _super_pie_cooldown: float = 0.0
var _meeting_pull_level: int = 0
var _meeting_pull_cooldown: float = 0.0
var _cyber_dragon_level: int = 0
var _cyber_dragon_cooldown: float = 0.0
var _come_here_level: int = 0
var _come_here_cooldown: float = 0.0
var _love_myself_level: int = 0
var _love_myself_cooldown: float = 0.0
var _time_stop_level: int = 0
var _time_stop_cooldown: float = 0.0
var _time_stop_cycle_cd_reduced: float = 0.0
var _run_away_level: int = 0
var _run_away_cooldown: float = 0.0
var _winter_domain_level: int = 0
var _winter_domains: Array[SkillWinterDomainEntity] = []
var _daipai_level: int = 0
var _daipai_cooldown: float = 0.0
var _no_such_level: int = 0
var _no_such_cooldown: float = 0.0
var _handcuff_level: int = 0
var _handcuff_cooldown: float = 0.0
var _crazy_thursday_level: int = 0
var _crazy_thursday_cooldown: float = 0.0
var _active_crazy_thursday_crate: SkillCrazyThursdayEntity = null
var _dayun_truck_level: int = 0
var _dayun_truck_cooldown: float = 0.0
var _dayun_truck_cast_count: int = 0
var _ding_chain_level: int = 0
var _ding_chain_cooldown: float = 0.0
var _gazi_level: int = 0
var _gazi_cooldown: float = 0.0
var _flip_table_level: int = 0
var _flip_table_cooldown: float = 0.0
var _xiongda_level: int = 0
var _xiongda_cooldown: float = 0.0
var _jiahao_level: int = 0
var _jiahao_cooldown: float = 0.0
var _fly_level: int = 0
var _fly_cooldown: float = 0.0
var _chuying_level: int = 0
var _chuying_cooldown: float = 0.0
var _mj_level: int = 0
var _mj_cooldown: float = 0.0
var _fat_courage_level: int = 0
var _fat_courage_cooldown: float = 0.0
var _zhouxiaoqi_level: int = 0
var _zhouxiaoqi_cooldown: float = 0.0
var _grin_cat_stacks: int = 0
var _grin_cat_vfx_cooldown: float = 0.0
var _auto_skill_stagger_timer: float = 0.0

func _ready() -> void:
	_rng.randomize()
	if not EventBus.graze_success.is_connected(_on_graze_shorten_time_stop):
		EventBus.graze_success.connect(_on_graze_shorten_time_stop)
	if not EventBus.crit_triggered.is_connected(_on_crit_shorten_time_stop):
		EventBus.crit_triggered.connect(_on_crit_shorten_time_stop)

func _exit_tree() -> void:
	if EventBus.graze_success.is_connected(_on_graze_shorten_time_stop):
		EventBus.graze_success.disconnect(_on_graze_shorten_time_stop)
	if EventBus.crit_triggered.is_connected(_on_crit_shorten_time_stop):
		EventBus.crit_triggered.disconnect(_on_crit_shorten_time_stop)

func bind_context(
	p_owner_wc: Node,
	p_player: PlayerController,
	p_run_state: RunState,
	p_level_up_manager: Node
) -> void:
	_owner_wc = p_owner_wc
	_player = p_player
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager

func sync_modifiers(
	p_dmg_mult: float,
	p_cd_mult: float,
	p_skill_cd_mult: float,
	p_fever_cd_mult: float,
	p_range_mult: float,
	p_bonus_proj_count: int = 0,
	p_bonus_proj_size: float = 1.0,
	p_temp_dmg_mult: float = 1.0
) -> void:
	_owner_dmg_mult = maxf(p_dmg_mult, 0.1)
	_owner_cd_mult = maxf(p_cd_mult, 0.1)
	_owner_skill_cd_mult = maxf(p_skill_cd_mult, 0.1)
	_owner_fever_cd_mult = maxf(p_fever_cd_mult, 0.1)
	_owner_range_mult = maxf(p_range_mult, 0.5)
	_owner_bonus_proj_count = clampi(p_bonus_proj_count, 0, 6)
	_owner_bonus_proj_size = clampf(p_bonus_proj_size, 0.5, 3.0)
	_owner_temp_dmg_mult = maxf(p_temp_dmg_mult, 0.1)

func reset_all() -> void:
	auto_skill_cooldown_multiplier = 1.0
	_hupowang_level = 0
	_hupowang_cooldown = 0.0
	_super_pie_level = 0
	_super_pie_cooldown = 0.0
	_meeting_pull_level = 0
	_meeting_pull_cooldown = 0.0
	_cyber_dragon_level = 0
	_cyber_dragon_cooldown = 0.0
	_come_here_level = 0
	_come_here_cooldown = 0.0
	_love_myself_level = 0
	_love_myself_cooldown = 0.0
	_time_stop_level = 0
	_time_stop_cooldown = 0.0
	_time_stop_cycle_cd_reduced = 0.0
	_run_away_level = 0
	_run_away_cooldown = 0.0
	_winter_domain_level = 0
	for dom: SkillWinterDomainEntity in _winter_domains:
		if dom != null and is_instance_valid(dom):
			dom.queue_free()
	_winter_domains.clear()
	_daipai_level = 0
	_daipai_cooldown = 0.0
	_no_such_level = 0
	_no_such_cooldown = 0.0
	_handcuff_level = 0
	_handcuff_cooldown = 0.0
	_crazy_thursday_level = 0
	_crazy_thursday_cooldown = 0.0
	if _active_crazy_thursday_crate != null and is_instance_valid(_active_crazy_thursday_crate):
		_active_crazy_thursday_crate.queue_free()
	_active_crazy_thursday_crate = null
	_dayun_truck_level = 0
	_dayun_truck_cooldown = 0.0
	_dayun_truck_cast_count = 0
	_ding_chain_level = 0
	_ding_chain_cooldown = 0.0
	_gazi_level = 0
	_gazi_cooldown = 0.0
	_flip_table_level = 0
	_flip_table_cooldown = 0.0
	_xiongda_level = 0
	_xiongda_cooldown = 0.0
	_jiahao_level = 0
	_jiahao_cooldown = 0.0
	_fly_level = 0
	_fly_cooldown = 0.0
	_chuying_level = 0
	_chuying_cooldown = 0.0
	_mj_level = 0
	_mj_cooldown = 0.0
	_fat_courage_level = 0
	_fat_courage_cooldown = 0.0
	_zhouxiaoqi_level = 0
	_zhouxiaoqi_cooldown = 0.0
	_grin_cat_stacks = 0
	_grin_cat_vfx_cooldown = 0.0
	_auto_skill_stagger_timer = 0.0

func _cd_scale() -> float:
	return (
		maxf(_owner_cd_mult, 0.1)
		* maxf(_owner_skill_cd_mult, 0.1)
		* maxf(_owner_fever_cd_mult, 0.1)
		* maxf(auto_skill_cooldown_multiplier, 0.25)
	)

func _dmg_scale() -> float:
	return maxf(_owner_dmg_mult, 0.1) * maxf(_owner_temp_dmg_mult, 0.1)

func _has_relic_stack(relic_id: StringName) -> bool:
	if _level_up_manager == null or not is_instance_valid(_level_up_manager):
		return false
	if _level_up_manager.has_method(&"get_relic_stacks"):
		return int(_level_up_manager.call(&"get_relic_stacks", relic_id)) > 0
	return false

func _range_scale(min_floor: float = 0.5) -> float:
	return maxf(_owner_range_mult, min_floor)

func _resolve_spawn_host() -> Node:
	if _player != null and is_instance_valid(_player) and _player.get_parent() != null:
		return _player.get_parent()
	if _owner_wc != null and is_instance_valid(_owner_wc):
		return _owner_wc
	return self

func _gather_enemies(candidate_enemies: Array[Node2D], use_override_enemies: bool) -> Array[Node2D]:
	if use_override_enemies:
		return candidate_enemies
	var list: Array[Node2D] = []
	var tree_ref: SceneTree = get_tree() if is_inside_tree() else (_owner_wc.get_tree() if (_owner_wc != null and _owner_wc.is_inside_tree()) else null)
	if tree_ref != null:
		for eb: EnemyBase in EnemyBase.get_all_alive_enemies(tree_ref):
			list.append(eb)
	return list

func _in_tree_any() -> bool:
	return is_inside_tree() or (_owner_wc != null and _owner_wc.is_inside_tree())

## 返回已拥有自动绝技的实时冷却状态快照（供 CombatHUD 渲染紧凑冷却条）。
func get_hud_cooldown_snapshots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _time_stop_level > 0:
		out.append({"id": &"S13_TIME_ALMOST_UP", "label": "时停", "level": _time_stop_level, "remaining": _time_stop_cooldown, "total": get_time_stop_cooldown(), "accent": Color(1.0, 0.86, 0.28, 1.0)})
	if _no_such_level > 0:
		out.append({"id": &"S18_NO_SUCH_PERSON", "label": "注销", "level": _no_such_level, "remaining": _no_such_cooldown, "total": get_no_such_person_cooldown(), "accent": Color(0.96, 0.34, 0.56, 1.0)})
	if _crazy_thursday_level > 0:
		out.append({"id": &"S22_CRAZY_THURSDAY", "label": "疯四", "level": _crazy_thursday_level, "remaining": _crazy_thursday_cooldown, "total": get_crazy_thursday_cooldown(), "accent": Color(1.0, 0.56, 0.22, 1.0)})
	if _handcuff_level > 0:
		out.append({"id": &"S21_HANDCUFF_LINK", "label": "手铐", "level": _handcuff_level, "remaining": _handcuff_cooldown, "total": get_handcuff_link_cooldown(), "accent": Color(0.32, 0.78, 1.0, 1.0)})
	if _run_away_level > 0:
		out.append({"id": &"S14_RUN_AWAY_BRO", "label": "跑路", "level": _run_away_level, "remaining": _run_away_cooldown, "total": get_run_away_cooldown(), "accent": Color(1.0, 0.84, 0.26, 1.0)})
	if _daipai_level > 0:
		out.append({"id": &"S17_DAIPAI", "label": "带派", "level": _daipai_level, "remaining": _daipai_cooldown, "total": get_daipai_cooldown(), "accent": Color(0.36, 0.96, 0.68, 1.0)})
	if _love_myself_level > 0:
		out.append({"id": &"S12_LOVE_MYSELF", "label": "老己", "level": _love_myself_level, "remaining": _love_myself_cooldown, "total": get_love_myself_cooldown(), "accent": Color(1.0, 0.48, 0.78, 1.0)})
	if _come_here_level > 0:
		out.append({"id": &"S11_COME_HERE", "label": "过来", "level": _come_here_level, "remaining": _come_here_cooldown, "total": get_come_here_cooldown(), "accent": Color(0.36, 0.94, 1.0, 1.0)})
	if _cyber_dragon_level > 0:
		out.append({"id": &"S10_DRAGON_DANMAKU_CARP", "label": "狗奶", "level": _cyber_dragon_level, "remaining": _cyber_dragon_cooldown, "total": get_cyber_dragon_cooldown(), "accent": Color(1.0, 0.72, 0.24, 1.0)})
	if _hupowang_level > 0:
		out.append({"id": &"S04_HUPOWANG", "label": "虎破", "level": _hupowang_level, "remaining": _hupowang_cooldown, "total": get_hupowang_cooldown(), "accent": Color(1.0, 0.66, 0.18, 1.0)})
	if _super_pie_level > 0:
		out.append({"id": &"S05_SUPER_PIE", "label": "大饼", "level": _super_pie_level, "remaining": _super_pie_cooldown, "total": get_super_pie_cooldown(), "accent": Color(1.0, 0.88, 0.30, 1.0)})
	if _meeting_pull_level > 0:
		out.append({"id": &"S06_MEETING_PULL", "label": "对齐", "level": _meeting_pull_level, "remaining": _meeting_pull_cooldown, "total": get_meeting_pull_cooldown(), "accent": Color(0.96, 0.36, 0.62, 1.0)})
	if _dayun_truck_level > 0:
		out.append({"id": &"S24_DAYUN_TRUCK", "label": "大运", "level": _dayun_truck_level, "remaining": _dayun_truck_cooldown, "total": get_dayun_truck_cooldown(), "accent": Color(0.32, 0.90, 1.0, 1.0)})
	if _ding_chain_level > 0:
		out.append({"id": &"S25_READ_NO_REPLY", "label": "连环钉", "level": _ding_chain_level, "remaining": _ding_chain_cooldown, "total": get_ding_chain_cooldown(), "accent": Color(1.0, 0.32, 0.44, 1.0)})
	if _gazi_level > 0:
		out.append({"id": &"S26_GAZI_STEAL_DOG", "label": "嘎子", "level": _gazi_level, "remaining": _gazi_cooldown, "total": get_gazi_cooldown(), "accent": Color(1.0, 0.86, 0.30, 1.0)})
	if _flip_table_level > 0:
		out.append({"id": &"S27_FLIP_TABLE", "label": "掀桌", "level": _flip_table_level, "remaining": _flip_table_cooldown, "total": get_flip_table_cooldown(), "accent": Color(1.0, 0.34, 0.40, 1.0)})
	if _xiongda_level > 0:
		out.append({"id": &"S28_XIONGDA_HOLD", "label": "绷住", "level": _xiongda_level, "remaining": _xiongda_cooldown, "total": get_xiongda_cooldown(), "accent": Color(1.0, 0.76, 0.32, 1.0)})
	if _jiahao_level > 0:
		out.append({"id": &"S29_JIAHAO_MASK", "label": "嘉豪", "level": _jiahao_level, "remaining": _jiahao_cooldown, "total": get_jiahao_cooldown(), "accent": Color(0.82, 0.42, 1.0, 1.0)})
	if _fly_level > 0:
		out.append({"id": &"S30_CHINESE_CAN_FLY", "label": "能飞", "level": _fly_level, "remaining": _fly_cooldown, "total": get_chinese_can_fly_cooldown(), "accent": Color(1.0, 0.56, 0.24, 1.0)})
	if _chuying_level > 0:
		out.append({"id": &"S31_CHUYING_GO", "label": "棋局", "level": _chuying_level, "remaining": _chuying_cooldown, "total": get_chuying_cooldown(), "accent": Color(0.36, 0.92, 1.0, 1.0)})
	if _mj_level > 0:
		out.append({"id": &"S32_MJ_SPIDER_DROP", "label": "MJ", "level": _mj_level, "remaining": _mj_cooldown, "total": get_mj_spider_cooldown(), "accent": Color(1.0, 0.44, 0.62, 1.0)})
	if _fat_courage_level > 0:
		out.append({"id": &"S33_FAT_COURAGE", "label": "肥嘟嘟", "level": _fat_courage_level, "remaining": _fat_courage_cooldown, "total": get_fat_courage_cooldown(), "accent": Color(1.0, 0.88, 0.26, 1.0)})
	if _zhouxiaoqi_level > 0:
		out.append({"id": &"S34_ZHOUXIAOQI_LOOKBACK", "label": "回头", "level": _zhouxiaoqi_level, "remaining": _zhouxiaoqi_cooldown, "total": get_zhouxiaoqi_cooldown(), "accent": Color(1.0, 0.82, 0.46, 1.0)})
	return out

## 返回当前已拥有的自动绝技种类数（用于流派统计与测试校验）。
func get_owned_auto_skill_count() -> int:
	var n: int = 0
	for lv: int in [
		_hupowang_level, _super_pie_level, _meeting_pull_level, _cyber_dragon_level,
		_come_here_level, _love_myself_level, _time_stop_level, _run_away_level,
		_winter_domain_level, _daipai_level, _no_such_level, _handcuff_level,
		_crazy_thursday_level, _dayun_truck_level, _ding_chain_level,
		_gazi_level, _flip_table_level, _xiongda_level, _jiahao_level,
		_fly_level, _chuying_level, _mj_level, _fat_courage_level, _zhouxiaoqi_level,
	]:
		if lv > 0:
			n += 1
	return n

# ------------------------------------------------------------------------------
# S04 《一切献给虎破王》
# ------------------------------------------------------------------------------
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
	return maxf(_HUPOWANG_COOLDOWNS[idx] * _cd_scale(), 0.55)

func get_hupowang_damage() -> float:
	if _hupowang_level <= 0:
		return 0.0
	var idx: int = clampi(_hupowang_level - 1, 0, _HUPOWANG_DAMAGES.size() - 1)
	return _HUPOWANG_DAMAGES[idx] * _dmg_scale()

func get_hupowang_radius() -> float:
	if _hupowang_level <= 0:
		return 0.0
	var idx: int = clampi(_hupowang_level - 1, 0, _HUPOWANG_RADII.size() - 1)
	return _HUPOWANG_RADII[idx] * _range_scale(0.5)

func trigger_hupowang_throw(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemeThrowProjectile:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _hupowang_level <= 0:
		return null
	var target_pos: Vector2 = target_override
	if not target_pos.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		target_pos = _pick_dense_target(enemies)
	var proj: MemeThrowProjectile = MemeThrowProjectile.new()
	proj.configure(
		_player.global_position,
		target_pos,
		get_hupowang_damage(),
		get_hupowang_radius(),
		_player.get_base_crit_chance(),
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER
	)
	_resolve_spawn_host().add_child(proj)
	_hupowang_cooldown = get_hupowang_cooldown()
	hupowang_thrown.emit(proj)
	return proj

# ------------------------------------------------------------------------------
# S05 《画个超级大饼》
# ------------------------------------------------------------------------------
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
	return maxf(_SUPER_PIE_COOLDOWNS[idx] * _cd_scale(), 1.8)

func get_super_pie_damage() -> float:
	if _super_pie_level <= 0:
		return 0.0
	var idx: int = clampi(_super_pie_level - 1, 0, _SUPER_PIE_DAMAGES.size() - 1)
	return _SUPER_PIE_DAMAGES[idx] * _dmg_scale()

func trigger_super_pie_drop(target_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> MemePieDecoy:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _super_pie_level <= 0:
		return null
	var drop_pos: Vector2 = target_override
	if not drop_pos.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		drop_pos = _pick_dense_target(enemies)
	var decoy: MemePieDecoy = MemePieDecoy.new()
	decoy.configure(
		drop_pos,
		get_super_pie_damage(),
		MemePieDecoy.TAUNT_RADIUS_PX * _range_scale(0.6),
		MemePieDecoy.EXPLOSION_RADIUS_PX * _range_scale(0.6),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(decoy)
	_super_pie_cooldown = get_super_pie_cooldown()
	if _in_tree_any():
		VFXManager.spawn_comic_pop(drop_pos + Vector2(0.0, -44.0), "画个大饼!", Color(1.0, 0.88, 0.24, 1.0), 24)
		AudioManager.play_sfx(&"sfx_ui_click", 0.06, 0.0, 0.04)
	super_pie_dropped.emit(decoy)
	return decoy

# ------------------------------------------------------------------------------
# S06 《拉群开会 · 全员对齐》
# ------------------------------------------------------------------------------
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
	return maxf(_MEETING_PULL_COOLDOWNS[idx] * _cd_scale(), 2.0)

func get_meeting_pull_damage() -> float:
	if _meeting_pull_level <= 0:
		return 0.0
	var idx: int = clampi(_meeting_pull_level - 1, 0, _MEETING_PULL_DAMAGES.size() - 1)
	return _MEETING_PULL_DAMAGES[idx] * _dmg_scale()

func trigger_meeting_pull(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _meeting_pull_level <= 0:
		return 0
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	var focal: Vector2 = center_override
	if not focal.is_finite():
		focal = _pick_dense_target(enemies)
	var radius: float = _MEETING_PULL_RADIUS_PX * _range_scale(0.6)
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
		if focal.distance_to(node.global_position) > radius:
			continue
		pulled_points.append(node.global_position)
		if node is EnemyBase:
			var eb: EnemyBase = node as EnemyBase
			eb.apply_vulnerability(1.5, 2.5)
			if not eb.is_boss_enemy:
				var offset_vec: Vector2 = eb.global_position - focal
				var target_p: Vector2 = focal + (offset_vec.normalized() * minf(offset_vec.length() * 0.22, 28.0) if offset_vec.length_squared() > 1.0 else Vector2.ZERO)
				eb.global_position = eb.global_position.lerp(target_p, 0.85)
			if eb.stagger_enabled:
				eb.add_stagger_damage(30.0)
		DamagePipeline.process_damage(ctx, node)
		pulled_count += 1

	_meeting_pull_cooldown = get_meeting_pull_cooldown()
	if _in_tree_any():
		var spawn_host: Node = _resolve_spawn_host()
		var vfx: _MeetingPullVFX = _MeetingPullVFX.new()
		vfx.global_position = focal
		vfx.focal_pos = focal
		vfx.radius = radius
		vfx.start_points = pulled_points
		spawn_host.add_child(vfx)
		var meme_vfx: MemeShowcaseVFX = MemeShowcaseVFX.new()
		if meme_vfx.configure(&"S06_MEETING_PULL", null, focal, _meeting_pull_level, false, false):
			spawn_host.add_child(meme_vfx)
		else:
			meme_vfx.free()
		VFXManager.spawn_comic_pop(focal + Vector2(0.0, -46.0), "全员对齐!", Color(1.0, 0.34, 0.56, 1.0), 26)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.08, 0.0, 0.04)
	meeting_pull_cast.emit(focal, pulled_count)
	return pulled_count

# ------------------------------------------------------------------------------
# S10 《赛博锦鲤龙魂 · 游龙斩》
# ------------------------------------------------------------------------------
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
	return maxf(_CYBER_DRAGON_COOLDOWNS[idx] * _cd_scale(), 2.2)

func get_cyber_dragon_bite_damage() -> float:
	if _cyber_dragon_level <= 0:
		return 0.0
	var idx: int = clampi(_cyber_dragon_level - 1, 0, _CYBER_DRAGON_BITE_DAMAGES.size() - 1)
	return _CYBER_DRAGON_BITE_DAMAGES[idx] * _dmg_scale()

func get_cyber_dragon_count() -> int:
	if _cyber_dragon_level <= 0:
		return 0
	var idx: int = clampi(_cyber_dragon_level - 1, 0, _CYBER_DRAGON_COUNTS.size() - 1)
	return _CYBER_DRAGON_COUNTS[idx]

func trigger_cyber_dragon_cast(dir_override: Vector2 = Vector2.ZERO) -> Array[SkillCyberDragonEntity]:
	var dragons: Array[SkillCyberDragonEntity] = []
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _cyber_dragon_level <= 0:
		return dragons
	var count: int = get_cyber_dragon_count()
	var base_dir: Vector2 = dir_override.normalized() if dir_override.length_squared() > 0.001 else _player.aim_direction
	if base_dir.length_squared() <= 0.001:
		base_dir = Vector2.RIGHT
	var host: Node = _resolve_spawn_host()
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

# ------------------------------------------------------------------------------
# S11 《你过来啊！》
# ------------------------------------------------------------------------------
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
	return maxf(_COME_HERE_COOLDOWNS[idx] * _cd_scale(), 2.0)

func get_come_here_damage() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_DAMAGES.size() - 1)
	return _COME_HERE_DAMAGES[idx] * _dmg_scale()

func get_come_here_range() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_RANGES.size() - 1)
	return _COME_HERE_RANGES[idx] * _range_scale(0.7)

func get_come_here_pull_speed() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_PULL_SPEEDS.size() - 1)
	return _COME_HERE_PULL_SPEEDS[idx]

func get_come_here_blast_radius() -> float:
	if _come_here_level <= 0:
		return 0.0
	var idx: int = clampi(_come_here_level - 1, 0, _COME_HERE_BLAST_RADII.size() - 1)
	return _COME_HERE_BLAST_RADII[idx] * _range_scale(0.7)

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
	_resolve_spawn_host().add_child(entity)
	_come_here_cooldown = get_come_here_cooldown()
	come_here_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S12 《爱你老己》
# ------------------------------------------------------------------------------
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
	return maxf(_LOVE_MYSELF_COOLDOWNS[idx] * _cd_scale(), 5.5)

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
	return _LOVE_MYSELF_DAMAGES[idx] * _dmg_scale()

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
	_resolve_spawn_host().add_child(entity)
	_love_myself_cooldown = get_love_myself_cooldown()
	love_myself_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S13 《时间差不多咯》
# ------------------------------------------------------------------------------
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
	return maxf(_TIME_STOP_COOLDOWNS[idx] * _cd_scale(), 9.0)

func get_time_stop_duration() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_DURATIONS.size() - 1)
	return _TIME_STOP_DURATIONS[idx]

func get_time_stop_shatter_damage() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_SHATTER_DAMAGES.size() - 1)
	return _TIME_STOP_SHATTER_DAMAGES[idx] * _dmg_scale()

func get_time_stop_shatter_radius() -> float:
	if _time_stop_level <= 0:
		return 0.0
	var idx: int = clampi(_time_stop_level - 1, 0, _TIME_STOP_SHATTER_RADII.size() - 1)
	return _TIME_STOP_SHATTER_RADII[idx] * _range_scale(0.7)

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
	_resolve_spawn_host().add_child(entity)
	_time_stop_cooldown = get_time_stop_cooldown() + get_time_stop_duration()
	_time_stop_cycle_cd_reduced = 0.0
	time_stop_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S14 《跑路了兄弟！》
# ------------------------------------------------------------------------------
func set_run_away_level(lv: int) -> void:
	var prev: int = _run_away_level
	_run_away_level = clampi(lv, 0, _RUN_AWAY_COOLDOWNS.size())
	if _run_away_level > 0 and prev <= 0:
		_run_away_cooldown = 0.35
	elif _run_away_level > 0:
		_run_away_cooldown = minf(_run_away_cooldown, get_run_away_cooldown())

func get_run_away_level() -> int:
	return _run_away_level

func get_run_away_cooldown() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_COOLDOWNS.size() - 1)
	return maxf(_RUN_AWAY_COOLDOWNS[idx] * _cd_scale(), 2.5)

func get_run_away_duration() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_DURATIONS.size() - 1)
	return _RUN_AWAY_DURATIONS[idx]

func get_run_away_escape_radius() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_ESCAPE_RADII.size() - 1)
	return _RUN_AWAY_ESCAPE_RADII[idx] * _range_scale(0.7)

func get_run_away_escape_damage() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_ESCAPE_DAMAGES.size() - 1)
	return _RUN_AWAY_ESCAPE_DAMAGES[idx] * _dmg_scale()

func get_run_away_mine_damage() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_MINE_DAMAGES.size() - 1)
	return _RUN_AWAY_MINE_DAMAGES[idx] * _dmg_scale()

func get_run_away_mine_count() -> int:
	if _run_away_level <= 0:
		return 0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_MINE_COUNTS.size() - 1)
	return _RUN_AWAY_MINE_COUNTS[idx]

func trigger_run_away_cast() -> SkillRunAwayBroEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _run_away_level <= 0:
		return null
	var entity: SkillRunAwayBroEntity = SkillRunAwayBroEntity.new()
	entity.configure(
		_player,
		_player.global_position,
		get_run_away_duration(),
		get_run_away_escape_radius(),
		get_run_away_escape_damage(),
		get_run_away_mine_damage(),
		get_run_away_mine_count(),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_run_away_cooldown = get_run_away_cooldown()
	run_away_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S16 《凛冬将至》
# ------------------------------------------------------------------------------
func set_winter_domain_level(lv: int) -> SkillWinterDomainEntity:
	_winter_domain_level = clampi(lv, 0, 5)
	_prune_winter_domains()
	if _winter_domain_level <= 0:
		return null
	var crit_c: float = _player.get_base_crit_chance() if _player != null and is_instance_valid(_player) else 0.10
	for dom: SkillWinterDomainEntity in _winter_domains:
		dom.upgrade_level(_winter_domain_level, _dmg_scale(), crit_c)
	if _player == null or not is_instance_valid(_player):
		return null
	return trigger_winter_domain_at(_player.global_position)

func get_winter_domain_level() -> int:
	return _winter_domain_level

func get_active_winter_domains() -> Array[SkillWinterDomainEntity]:
	_prune_winter_domains()
	return _winter_domains.duplicate()

func trigger_winter_domain_at(world_pos: Vector2) -> SkillWinterDomainEntity:
	if _winter_domain_level <= 0:
		return null
	_prune_winter_domains()
	while _winter_domains.size() >= 5:
		var oldest: SkillWinterDomainEntity = _winter_domains.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()
	var crit_c: float = _player.get_base_crit_chance() if _player != null and is_instance_valid(_player) else 0.10
	var dom: SkillWinterDomainEntity = SkillWinterDomainEntity.new()
	dom.configure(world_pos, _winter_domain_level, _dmg_scale(), crit_c)
	_resolve_spawn_host().add_child(dom)
	_winter_domains.append(dom)
	winter_domain_spawned.emit(dom)
	return dom

func _prune_winter_domains() -> void:
	var alive: Array[SkillWinterDomainEntity] = []
	for dom: SkillWinterDomainEntity in _winter_domains:
		if dom != null and is_instance_valid(dom) and not dom.is_queued_for_deletion():
			alive.append(dom)
	_winter_domains = alive

# ------------------------------------------------------------------------------
# S17 《带派不老铁》
# ------------------------------------------------------------------------------
func set_daipai_level(lv: int) -> void:
	var prev: int = _daipai_level
	_daipai_level = clampi(lv, 0, _DAIPAI_COOLDOWNS.size())
	if _daipai_level > 0 and prev <= 0:
		_daipai_cooldown = 0.30
	elif _daipai_level > 0:
		_daipai_cooldown = minf(_daipai_cooldown, get_daipai_cooldown())

func get_daipai_level() -> int:
	return _daipai_level

func get_daipai_cooldown() -> float:
	if _daipai_level <= 0:
		return 0.0
	var idx: int = clampi(_daipai_level - 1, 0, _DAIPAI_COOLDOWNS.size() - 1)
	return maxf(_DAIPAI_COOLDOWNS[idx] * _cd_scale(), 2.2)

func get_daipai_damage() -> float:
	if _daipai_level <= 0:
		return 0.0
	var idx: int = clampi(_daipai_level - 1, 0, _DAIPAI_DAMAGES.size() - 1)
	return _DAIPAI_DAMAGES[idx] * _dmg_scale()

func get_daipai_radius() -> float:
	if _daipai_level <= 0:
		return 0.0
	var idx: int = clampi(_daipai_level - 1, 0, _DAIPAI_RADII.size() - 1)
	return _DAIPAI_RADII[idx] * _range_scale(0.7)

func trigger_daipai_cast(target_pos_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillDaipaiEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _daipai_level <= 0:
		return null
	var target_pos: Vector2 = target_pos_override
	if not target_pos.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var dense_pos: Vector2 = _select_densest_enemy_position(_player.global_position, 620.0, enemies)
		if dense_pos.is_finite():
			target_pos = dense_pos
		else:
			var aim_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.001 else Vector2.RIGHT
			target_pos = _player.global_position + aim_dir * 180.0
	var entity: SkillDaipaiEntity = SkillDaipaiEntity.new()
	entity.configure(
		target_pos,
		_daipai_level,
		get_daipai_damage(),
		get_daipai_radius(),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_daipai_cooldown = get_daipai_cooldown()
	daipai_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S18 《查无此人》
# ------------------------------------------------------------------------------
func set_no_such_person_level(lv: int) -> void:
	var prev: int = _no_such_level
	_no_such_level = clampi(lv, 0, _NO_SUCH_COOLDOWNS.size())
	if _no_such_level > 0 and prev <= 0:
		_no_such_cooldown = 0.40
	elif _no_such_level > 0:
		_no_such_cooldown = minf(_no_such_cooldown, get_no_such_person_cooldown())

func get_no_such_person_level() -> int:
	return _no_such_level

func get_no_such_person_cooldown() -> float:
	if _no_such_level <= 0:
		return 0.0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_COOLDOWNS.size() - 1)
	return maxf(_NO_SUCH_COOLDOWNS[idx] * _cd_scale(), 5.5)

func get_no_such_person_target_count() -> int:
	if _no_such_level <= 0:
		return 0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_TARGETS.size() - 1)
	return _NO_SUCH_TARGETS[idx]

func get_no_such_person_execute_ratio() -> float:
	if _no_such_level <= 0:
		return 0.0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_EXEC_RATIOS.size() - 1)
	return _NO_SUCH_EXEC_RATIOS[idx]

func get_no_such_person_damage() -> float:
	if _no_such_level <= 0:
		return 0.0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_DAMAGES.size() - 1)
	return _NO_SUCH_DAMAGES[idx] * _dmg_scale()

func get_no_such_person_vanish_duration() -> float:
	if _no_such_level <= 0:
		return 0.0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_VANISH_SECS.size() - 1)
	return _NO_SUCH_VANISH_SECS[idx]

func trigger_no_such_person_cast() -> SkillNoSuchPersonEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _no_such_level <= 0:
		return null
	var entity: SkillNoSuchPersonEntity = SkillNoSuchPersonEntity.new()
	entity.configure(
		_player,
		_player.global_position,
		_no_such_level,
		get_no_such_person_target_count(),
		get_no_such_person_execute_ratio(),
		get_no_such_person_damage(),
		get_no_such_person_vanish_duration(),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_no_such_cooldown = get_no_such_person_cooldown()
	no_such_person_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S21 《你小子真刑 · 电子手铐》
# ------------------------------------------------------------------------------
func set_handcuff_link_level(lv: int) -> void:
	var prev: int = _handcuff_level
	_handcuff_level = clampi(lv, 0, _HANDCUFF_COOLDOWNS.size())
	if _handcuff_level > 0 and prev <= 0:
		_handcuff_cooldown = 0.35
	elif _handcuff_level > 0:
		_handcuff_cooldown = minf(_handcuff_cooldown, get_handcuff_link_cooldown())

func get_handcuff_link_level() -> int:
	return _handcuff_level

func get_handcuff_link_cooldown() -> float:
	if _handcuff_level <= 0:
		return 0.0
	var idx: int = clampi(_handcuff_level - 1, 0, _HANDCUFF_COOLDOWNS.size() - 1)
	return maxf(_HANDCUFF_COOLDOWNS[idx] * _cd_scale(), 5.0)

func get_handcuff_link_max_linked() -> int:
	if _handcuff_level <= 0:
		return 0
	var idx: int = clampi(_handcuff_level - 1, 0, _HANDCUFF_MAX_LINKED.size() - 1)
	return _HANDCUFF_MAX_LINKED[idx]

func get_handcuff_link_duration() -> float:
	if _handcuff_level <= 0:
		return 0.0
	var idx: int = clampi(_handcuff_level - 1, 0, _HANDCUFF_DURATIONS.size() - 1)
	return _HANDCUFF_DURATIONS[idx]

func get_handcuff_link_transfer_ratio() -> float:
	if _handcuff_level <= 0:
		return 0.0
	var idx: int = clampi(_handcuff_level - 1, 0, _HANDCUFF_TRANSFER_RATIOS.size() - 1)
	return _HANDCUFF_TRANSFER_RATIOS[idx]

func trigger_handcuff_link_cast() -> SkillHandcuffLinkEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _handcuff_level <= 0:
		return null
	var entity: SkillHandcuffLinkEntity = SkillHandcuffLinkEntity.new()
	entity.configure(
		_player.global_position,
		_handcuff_level,
		get_handcuff_link_max_linked(),
		get_handcuff_link_duration(),
		get_handcuff_link_transfer_ratio()
	)
	_resolve_spawn_host().add_child(entity)
	_handcuff_cooldown = get_handcuff_link_cooldown()
	handcuff_link_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# S22 《疯狂星期四 · V 我 50》
# ------------------------------------------------------------------------------
func set_crazy_thursday_level(lv: int) -> void:
	var prev: int = _crazy_thursday_level
	_crazy_thursday_level = clampi(lv, 0, _CRAZY_THURSDAY_COOLDOWNS.size())
	if _crazy_thursday_level > 0 and prev <= 0:
		_crazy_thursday_cooldown = 0.45
	elif _crazy_thursday_level > 0:
		_crazy_thursday_cooldown = minf(_crazy_thursday_cooldown, get_crazy_thursday_cooldown())

func get_crazy_thursday_level() -> int:
	return _crazy_thursday_level

func get_crazy_thursday_cooldown() -> float:
	if _crazy_thursday_level <= 0:
		return 0.0
	var idx: int = clampi(_crazy_thursday_level - 1, 0, _CRAZY_THURSDAY_COOLDOWNS.size() - 1)
	return maxf(_CRAZY_THURSDAY_COOLDOWNS[idx] * _cd_scale(), 8.0)

func get_crazy_thursday_meteor_count() -> int:
	if _crazy_thursday_level <= 0:
		return 0
	var idx: int = clampi(_crazy_thursday_level - 1, 0, _CRAZY_THURSDAY_METEORS.size() - 1)
	return _CRAZY_THURSDAY_METEORS[idx]

func get_crazy_thursday_shield_amount() -> float:
	if _crazy_thursday_level <= 0:
		return 0.0
	var idx: int = clampi(_crazy_thursday_level - 1, 0, _CRAZY_THURSDAY_SHIELDS.size() - 1)
	return _CRAZY_THURSDAY_SHIELDS[idx]

func get_active_crazy_thursday_crate() -> SkillCrazyThursdayEntity:
	if _active_crazy_thursday_crate != null and is_instance_valid(_active_crazy_thursday_crate) and _active_crazy_thursday_crate.is_crate_active():
		return _active_crazy_thursday_crate
	return null

func trigger_crazy_thursday_airdrop(pos_override: Vector2 = Vector2.INF) -> SkillCrazyThursdayEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _crazy_thursday_level <= 0:
		return null
	if get_active_crazy_thursday_crate() != null:
		return null
	var drop_pos: Vector2 = pos_override if pos_override.is_finite() else _pick_walkable_airdrop_pos(_player.global_position, 220.0, 420.0)
	var crate: SkillCrazyThursdayEntity = SkillCrazyThursdayEntity.new()
	crate.configure(
		drop_pos,
		_player,
		_owner_wc,
		_level_up_manager,
		_run_state,
		_crazy_thursday_level,
		get_crazy_thursday_meteor_count(),
		get_crazy_thursday_shield_amount(),
		_dmg_scale(),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(crate)
	_active_crazy_thursday_crate = crate
	_crazy_thursday_cooldown = get_crazy_thursday_cooldown()
	crazy_thursday_spawned.emit(crate)
	return crate

# ------------------------------------------------------------------------------
# S24 《次元裂隙大运卡车》（由原 W04 迁移至自动绝技体系，保留全穿透重卡与 R04 双车联运）
# ------------------------------------------------------------------------------
static func get_truck_half_width(level: int) -> float:
	return _TRUCK_BASE_HALF_WIDTH * (1.0 + float(maxi(level, 1) - 1) * _TRUCK_WIDTH_GROWTH_PER_LV)

static func get_truck_speed(level: int) -> float:
	return _TRUCK_BASE_SPEED + float(maxi(level, 1) - 1) * _TRUCK_SPEED_BONUS_PER_LV

func set_dayun_truck_level(lv: int) -> void:
	var prev: int = _dayun_truck_level
	_dayun_truck_level = clampi(lv, 0, _DAYUN_COOLDOWNS.size())
	if _dayun_truck_level > 0 and prev <= 0:
		_dayun_truck_cooldown = 0.22
	elif _dayun_truck_level > 0:
		_dayun_truck_cooldown = minf(_dayun_truck_cooldown, get_dayun_truck_cooldown())

func get_dayun_truck_level() -> int:
	return _dayun_truck_level

func get_dayun_truck_cooldown() -> float:
	if _dayun_truck_level <= 0:
		return 0.0
	var idx: int = clampi(_dayun_truck_level - 1, 0, _DAYUN_COOLDOWNS.size() - 1)
	return maxf(_DAYUN_COOLDOWNS[idx] * _cd_scale(), 0.55)

func get_dayun_truck_damage() -> float:
	if _dayun_truck_level <= 0:
		return 0.0
	var idx: int = clampi(_dayun_truck_level - 1, 0, _DAYUN_DAMAGES.size() - 1)
	return _DAYUN_DAMAGES[idx] * _dmg_scale()

func is_dayun_dual_convoy_active() -> bool:
	return _dayun_truck_level >= _DAYUN_COOLDOWNS.size() and _has_relic_stack(&"R04")

func trigger_dayun_truck_cast(
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _dayun_truck_level <= 0:
		return false
	if _owner_wc != null and _owner_wc.has_method(&"ensure_projectile_pool"):
		_owner_wc.call(&"ensure_projectile_pool")
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	var player_center: Vector2 = _player.global_position
	var fallback_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.0001 else Vector2.RIGHT
	_dayun_truck_cast_count += 1
	# R04 来异世界入口 + S24 Lv.5 隐藏共鸣「双车联运」：每第 3 辆额外并联召唤 1 辆同向紫金幽灵卡车
	var r04_convoy: bool = is_dayun_dual_convoy_active() and (_dayun_truck_cast_count % 3 == 0)
	var target_anchor: Vector2 = _select_densest_enemy_position(player_center, _DAYUN_RANGE_PX * _range_scale(0.6), enemies)
	var strike_dir: Vector2 = fallback_dir
	var line_anchor: Vector2 = player_center
	if target_anchor != Vector2.INF:
		line_anchor = target_anchor
		var delta_vec: Vector2 = target_anchor - player_center
		if delta_vec.length_squared() > 1.0:
			strike_dir = delta_vec.normalized()

	var spawn_origin: Vector2 = line_anchor - strike_dir * _TRUCK_SPAWN_BACK_OFFSET
	var perp: Vector2 = Vector2(-strike_dir.y, strike_dir.x)
	var half_w: float = get_truck_half_width(_dayun_truck_level) * _owner_bonus_proj_size
	var speed: float = get_truck_speed(_dayun_truck_level)
	var truck_count: int = 1 + _owner_bonus_proj_count + (1 if r04_convoy else 0)
	var lane_gap: float = maxf(half_w * 1.6, 68.0)
	var damage: float = get_dayun_truck_damage()
	var crit_chance: float = _player.get_base_crit_chance()
	var spawned_any: bool = false
	for i: int in range(truck_count):
		var t_node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
		if not (t_node is PlayerProjectile):
			continue
		var lane_offset: float = (float(i) - float(truck_count - 1) * 0.5) * lane_gap
		var lane_origin: Vector2 = spawn_origin + perp * lane_offset
		var is_ghost_convoy: bool = r04_convoy and i == truck_count - 1
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			&"S24_DAYUN_TRUCK",
			damage * (0.60 if is_ghost_convoy else 1.0),
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var truck: PlayerProjectile = t_node as PlayerProjectile
		truck.launch(
			PlayerProjectile.Mode.TRUCK,
			lane_origin,
			strike_dir,
			speed * (1.10 if is_ghost_convoy else 1.0),
			_TRUCK_TRAVEL_RANGE,
			half_w,
			999,
			_TRUCK_KNOCKBACK,
			Color(1.95, 0.72, 2.45, 1.0) if is_ghost_convoy else Color(0.42, 2.08, 2.48, 1.0),
			ctx,
			forced_crit_roll,
			forced_super_crit_roll
		)
		if _in_tree_any():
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
	_dayun_truck_cooldown = get_dayun_truck_cooldown()
	if _in_tree_any():
		VFXManager.add_camera_trauma(_TRUCK_TRAUMA)
		EventBus.weapon_cast.emit(&"S24_DAYUN_TRUCK", spawn_origin, strike_dir)
	return true

# ------------------------------------------------------------------------------
# S25 《已读不回 · 夺命连环钉》（由原 W05/W05_EVO 迁移至自动绝技体系，Lv.5 觉醒赛博钉钉网）
# ------------------------------------------------------------------------------
static func get_ding_chain_bounce_count(level: int, is_evo: bool = false) -> int:
	if is_evo or level >= _DING_BOUNCE_COUNTS.size():
		return _DING_BOUNCE_COUNTS[_DING_BOUNCE_COUNTS.size() - 1]
	var idx: int = clampi(level - 1, 0, _DING_BOUNCE_COUNTS.size() - 1)
	return _DING_BOUNCE_COUNTS[idx]

static func get_ding_chain_base_cooldown(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _DING_COOLDOWNS.size() - 1)
	return _DING_COOLDOWNS[idx]

func set_ding_chain_level(lv: int) -> void:
	var prev: int = _ding_chain_level
	_ding_chain_level = clampi(lv, 0, _DING_COOLDOWNS.size())
	if _ding_chain_level > 0 and prev <= 0:
		_ding_chain_cooldown = 0.18
	elif _ding_chain_level > 0:
		_ding_chain_cooldown = minf(_ding_chain_cooldown, get_ding_chain_cooldown())
	if _ding_chain_level >= _DING_COOLDOWNS.size() and prev < _DING_COOLDOWNS.size():
		SaveManager.unlock_achievement("w05_ding_master")

func get_ding_chain_level() -> int:
	return _ding_chain_level

func is_ding_chain_max_evo() -> bool:
	return _ding_chain_level >= _DING_COOLDOWNS.size()

func get_ding_chain_cooldown() -> float:
	if _ding_chain_level <= 0:
		return 0.0
	var idx: int = clampi(_ding_chain_level - 1, 0, _DING_COOLDOWNS.size() - 1)
	return maxf(_DING_COOLDOWNS[idx] * _cd_scale(), 0.45)

func get_ding_chain_damage() -> float:
	if _ding_chain_level <= 0:
		return 0.0
	var idx: int = clampi(_ding_chain_level - 1, 0, _DING_DAMAGES.size() - 1)
	return _DING_DAMAGES[idx] * _dmg_scale()

func trigger_ding_chain_cast(
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _ding_chain_level <= 0:
		return false
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	var origin: Vector2 = _player.weapon_pivot.global_position if _player.weapon_pivot != null else _player.global_position
	var aim_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.0001 else Vector2.RIGHT
	var is_max_web: bool = is_ding_chain_max_evo()
	var max_bounces: int = get_ding_chain_bounce_count(_ding_chain_level, is_max_web)
	var range_limit: float = (_DING_EVO_RANGE_PX if is_max_web else _DING_RANGE_PX) * _range_scale(0.6)
	var nearest: Node2D = null
	var best_d2: float = range_limit * range_limit
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var d2: float = origin.distance_squared_to(enemy.global_position)
		if d2 <= best_d2:
			best_d2 = d2
			nearest = enemy
	var launch_dir: Vector2 = (nearest.global_position - origin).normalized() if (nearest != null and nearest.global_position.distance_squared_to(origin) > 1.0) else aim_dir
	var shot_count: int = 1 + _owner_bonus_proj_count
	var host: Node = _resolve_spawn_host()
	var dmg: float = get_ding_chain_damage()
	var crit_chance: float = _player.get_base_crit_chance()
	var web_bonus: float = 1.18 if (is_max_web and _has_relic_stack(&"R24")) else 1.0
	var empty_override: Array[Node2D] = []
	var override_list: Array[Node2D] = candidate_enemies if use_override_enemies else empty_override
	for i: int in range(shot_count):
		var angle_off: float = (float(i) - float(shot_count - 1) * 0.5) * 0.14
		var entity: WeaponDingChainEntity = WeaponDingChainEntity.new()
		entity.configure(
			origin,
			nearest,
			launch_dir.rotated(angle_off),
			dmg,
			crit_chance,
			max_bounces,
			is_max_web,
			forced_crit_roll,
			forced_super_crit_roll,
			override_list,
			use_override_enemies
		)
		entity.web_detonate_bonus_mult = web_bonus
		host.add_child(entity)
		ding_chain_spawned.emit(entity)
	_ding_chain_cooldown = get_ding_chain_cooldown()
	if _in_tree_any():
		EventBus.weapon_cast.emit(&"S25_READ_NO_REPLY", origin, launch_dir)
	return true

# ------------------------------------------------------------------------------
# S26–S34 新一代爆梗自动绝技群（嘎子偷狗 / 乌鸦掀桌 / 熊大绷住 / 口罩嘉豪 / 中国人能飞 / 老叟戏顽童 / MJ特效 / 肥嘟嘟 / 周潇齐回头）
# ------------------------------------------------------------------------------
func set_gazi_level(lv: int) -> void:
	var prev: int = _gazi_level
	_gazi_level = clampi(lv, 0, _GAZI_COOLDOWNS.size())
	if _gazi_level > 0 and prev <= 0:
		_gazi_cooldown = 0.28
	elif _gazi_level > 0:
		_gazi_cooldown = minf(_gazi_cooldown, get_gazi_cooldown())

func get_gazi_level() -> int:
	return _gazi_level

func get_gazi_cooldown() -> float:
	if _gazi_level <= 0:
		return 0.0
	var idx: int = clampi(_gazi_level - 1, 0, _GAZI_COOLDOWNS.size() - 1)
	return maxf(_GAZI_COOLDOWNS[idx] * _cd_scale(), 2.4)

func get_gazi_damage() -> float:
	if _gazi_level <= 0:
		return 0.0
	var idx: int = clampi(_gazi_level - 1, 0, _GAZI_DAMAGES.size() - 1)
	return _GAZI_DAMAGES[idx] * _dmg_scale()

func trigger_gazi_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillGaziStealDogEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _gazi_level <= 0:
		return null
	var dir: Vector2 = dir_override.normalized() if dir_override.length_squared() > 0.001 else Vector2.ZERO
	if dir.length_squared() <= 0.001:
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var target_pos: Vector2 = _pick_dense_target(enemies)
		var dv: Vector2 = target_pos - _player.global_position
		dir = dv.normalized() if dv.length_squared() > 1.0 else (_player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.001 else Vector2.RIGHT)
	var idx: int = clampi(_gazi_level - 1, 0, _GAZI_GOLD_CAPS.size() - 1)
	var entity: SkillGaziStealDogEntity = SkillGaziStealDogEntity.new()
	entity.configure(
		_player.global_position,
		dir,
		_gazi_level,
		get_gazi_damage(),
		_GAZI_GOLD_CAPS[idx],
		_player.get_base_crit_chance(),
		_run_state,
		_level_up_manager
	)
	_resolve_spawn_host().add_child(entity)
	_gazi_cooldown = get_gazi_cooldown()
	gazi_spawned.emit(entity)
	return entity

func set_flip_table_level(lv: int) -> void:
	var prev: int = _flip_table_level
	_flip_table_level = clampi(lv, 0, _FLIP_TABLE_COOLDOWNS.size())
	if _flip_table_level > 0 and prev <= 0:
		_flip_table_cooldown = 0.30
	elif _flip_table_level > 0:
		_flip_table_cooldown = minf(_flip_table_cooldown, get_flip_table_cooldown())

func get_flip_table_level() -> int:
	return _flip_table_level

func get_flip_table_cooldown() -> float:
	if _flip_table_level <= 0:
		return 0.0
	var idx: int = clampi(_flip_table_level - 1, 0, _FLIP_TABLE_COOLDOWNS.size() - 1)
	return maxf(_FLIP_TABLE_COOLDOWNS[idx] * _cd_scale(), 3.0)

func get_flip_table_damage() -> float:
	if _flip_table_level <= 0:
		return 0.0
	var idx: int = clampi(_flip_table_level - 1, 0, _FLIP_TABLE_DAMAGES.size() - 1)
	return _FLIP_TABLE_DAMAGES[idx] * _dmg_scale()

func trigger_flip_table_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillFlipTableEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _flip_table_level <= 0:
		return null
	var dir: Vector2 = dir_override.normalized() if dir_override.length_squared() > 0.001 else Vector2.ZERO
	if dir.length_squared() <= 0.001:
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var target_pos: Vector2 = _pick_dense_target(enemies)
		var dv: Vector2 = target_pos - _player.global_position
		dir = dv.normalized() if dv.length_squared() > 1.0 else (_player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.001 else Vector2.RIGHT)
	var idx: int = clampi(_flip_table_level - 1, 0, _FLIP_TABLE_RADII.size() - 1)
	var entity: SkillFlipTableEntity = SkillFlipTableEntity.new()
	entity.configure(
		_player.global_position,
		dir,
		_flip_table_level,
		get_flip_table_damage(),
		_FLIP_TABLE_RADII[idx] * _range_scale(0.75),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_flip_table_cooldown = get_flip_table_cooldown()
	flip_table_spawned.emit(entity)
	return entity

func set_xiongda_level(lv: int) -> void:
	var prev: int = _xiongda_level
	_xiongda_level = clampi(lv, 0, _XIONGDA_COOLDOWNS.size())
	if _xiongda_level > 0 and prev <= 0:
		_xiongda_cooldown = 0.25
	elif _xiongda_level > 0:
		_xiongda_cooldown = minf(_xiongda_cooldown, get_xiongda_cooldown())

func get_xiongda_level() -> int:
	return _xiongda_level

func get_xiongda_cooldown() -> float:
	if _xiongda_level <= 0:
		return 0.0
	var idx: int = clampi(_xiongda_level - 1, 0, _XIONGDA_COOLDOWNS.size() - 1)
	return maxf(_XIONGDA_COOLDOWNS[idx] * _cd_scale(), 4.0)

func get_xiongda_damage() -> float:
	if _xiongda_level <= 0:
		return 0.0
	var idx: int = clampi(_xiongda_level - 1, 0, _XIONGDA_DAMAGES.size() - 1)
	return _XIONGDA_DAMAGES[idx] * _dmg_scale()

func trigger_xiongda_cast() -> SkillXiongdaHoldEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _xiongda_level <= 0:
		return null
	var idx: int = clampi(_xiongda_level - 1, 0, _XIONGDA_SHIELDS.size() - 1)
	var entity: SkillXiongdaHoldEntity = SkillXiongdaHoldEntity.new()
	entity.configure(
		_player,
		_xiongda_level,
		_XIONGDA_SHIELDS[idx],
		get_xiongda_damage(),
		_XIONGDA_RADII[idx] * _range_scale(0.75),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_xiongda_cooldown = get_xiongda_cooldown()
	xiongda_spawned.emit(entity)
	return entity

func set_jiahao_level(lv: int) -> void:
	var prev: int = _jiahao_level
	_jiahao_level = clampi(lv, 0, _JIAHAO_COOLDOWNS.size())
	if _jiahao_level > 0 and prev <= 0:
		_jiahao_cooldown = 0.30
	elif _jiahao_level > 0:
		_jiahao_cooldown = minf(_jiahao_cooldown, get_jiahao_cooldown())

func get_jiahao_level() -> int:
	return _jiahao_level

func get_jiahao_cooldown() -> float:
	if _jiahao_level <= 0:
		return 0.0
	var idx: int = clampi(_jiahao_level - 1, 0, _JIAHAO_COOLDOWNS.size() - 1)
	return maxf(_JIAHAO_COOLDOWNS[idx] * _cd_scale(), 4.2)

func get_jiahao_damage() -> float:
	if _jiahao_level <= 0:
		return 0.0
	var idx: int = clampi(_jiahao_level - 1, 0, _JIAHAO_DAMAGES.size() - 1)
	return _JIAHAO_DAMAGES[idx] * _dmg_scale()

func trigger_jiahao_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillJiahaoMaskEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _jiahao_level <= 0:
		return null
	var center: Vector2 = center_override
	if not center.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var dense: Vector2 = _select_densest_enemy_position(_player.global_position, 440.0, enemies)
		center = dense if dense.is_finite() else _player.global_position
	var idx: int = clampi(_jiahao_level - 1, 0, _JIAHAO_RADII.size() - 1)
	var entity: SkillJiahaoMaskEntity = SkillJiahaoMaskEntity.new()
	entity.configure(
		center,
		_player,
		_jiahao_level,
		get_jiahao_damage(),
		_JIAHAO_RADII[idx] * _range_scale(0.75),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_jiahao_cooldown = get_jiahao_cooldown()
	jiahao_spawned.emit(entity)
	return entity

func set_chinese_can_fly_level(lv: int) -> void:
	var prev: int = _fly_level
	_fly_level = clampi(lv, 0, _FLY_COOLDOWNS.size())
	if _fly_level > 0 and prev <= 0:
		_fly_cooldown = 0.28
	elif _fly_level > 0:
		_fly_cooldown = minf(_fly_cooldown, get_chinese_can_fly_cooldown())

func get_chinese_can_fly_level() -> int:
	return _fly_level

func get_chinese_can_fly_cooldown() -> float:
	if _fly_level <= 0:
		return 0.0
	var idx: int = clampi(_fly_level - 1, 0, _FLY_COOLDOWNS.size() - 1)
	return maxf(_FLY_COOLDOWNS[idx] * _cd_scale(), 3.2)

func get_chinese_can_fly_damage() -> float:
	if _fly_level <= 0:
		return 0.0
	var idx: int = clampi(_fly_level - 1, 0, _FLY_DAMAGES.size() - 1)
	return _FLY_DAMAGES[idx] * _dmg_scale()

func trigger_chinese_can_fly_cast(dir_override: Vector2 = Vector2.ZERO, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillChineseCanFlyEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _fly_level <= 0:
		return null
	var dir: Vector2 = dir_override.normalized() if dir_override.length_squared() > 0.001 else Vector2.ZERO
	if dir.length_squared() <= 0.001:
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var target_pos: Vector2 = _pick_dense_target(enemies)
		var dv: Vector2 = target_pos - _player.global_position
		dir = dv.normalized() if dv.length_squared() > 1.0 else Vector2(0.86, -0.50).normalized()
	var idx: int = clampi(_fly_level - 1, 0, _FLY_BLAST_COUNTS.size() - 1)
	var entity: SkillChineseCanFlyEntity = SkillChineseCanFlyEntity.new()
	entity.configure(
		_player,
		_owner_wc,
		_player.global_position,
		dir,
		_fly_level,
		get_chinese_can_fly_damage(),
		_FLY_BLAST_COUNTS[idx],
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_fly_cooldown = get_chinese_can_fly_cooldown()
	chinese_can_fly_spawned.emit(entity)
	return entity

func set_chuying_level(lv: int) -> void:
	var prev: int = _chuying_level
	_chuying_level = clampi(lv, 0, _CHUYING_COOLDOWNS.size())
	if _chuying_level > 0 and prev <= 0:
		_chuying_cooldown = 0.28
	elif _chuying_level > 0:
		_chuying_cooldown = minf(_chuying_cooldown, get_chuying_cooldown())

func get_chuying_level() -> int:
	return _chuying_level

func get_chuying_cooldown() -> float:
	if _chuying_level <= 0:
		return 0.0
	var idx: int = clampi(_chuying_level - 1, 0, _CHUYING_COOLDOWNS.size() - 1)
	return maxf(_CHUYING_COOLDOWNS[idx] * _cd_scale(), 2.8)

func get_chuying_damage() -> float:
	if _chuying_level <= 0:
		return 0.0
	var idx: int = clampi(_chuying_level - 1, 0, _CHUYING_DAMAGES.size() - 1)
	return _CHUYING_DAMAGES[idx] * _dmg_scale()

func trigger_chuying_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillChuyingGoEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _chuying_level <= 0:
		return null
	var center: Vector2 = center_override
	if not center.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var dense: Vector2 = _select_densest_enemy_position(_player.global_position, 560.0, enemies)
		center = dense if dense.is_finite() else (_player.global_position + _player.aim_direction * 160.0)
	var idx: int = clampi(_chuying_level - 1, 0, _CHUYING_RADII.size() - 1)
	var entity: SkillChuyingGoEntity = SkillChuyingGoEntity.new()
	entity.configure(
		center,
		_chuying_level,
		get_chuying_damage(),
		_CHUYING_RADII[idx] * _range_scale(0.75),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_chuying_cooldown = get_chuying_cooldown()
	chuying_spawned.emit(entity)
	return entity

func set_mj_spider_level(lv: int) -> void:
	var prev: int = _mj_level
	_mj_level = clampi(lv, 0, _MJ_COOLDOWNS.size())
	if _mj_level > 0 and prev <= 0:
		_mj_cooldown = 0.26
	elif _mj_level > 0:
		_mj_cooldown = minf(_mj_cooldown, get_mj_spider_cooldown())

func get_mj_spider_level() -> int:
	return _mj_level

func get_mj_spider_cooldown() -> float:
	if _mj_level <= 0:
		return 0.0
	var idx: int = clampi(_mj_level - 1, 0, _MJ_COOLDOWNS.size() - 1)
	return maxf(_MJ_COOLDOWNS[idx] * _cd_scale(), 2.6)

func get_mj_spider_damage() -> float:
	if _mj_level <= 0:
		return 0.0
	var idx: int = clampi(_mj_level - 1, 0, _MJ_DAMAGES.size() - 1)
	return _MJ_DAMAGES[idx] * _dmg_scale()

func trigger_mj_spider_cast(drop_points_override: Array[Vector2] = [], candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillMjSpiderDropEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _mj_level <= 0:
		return null
	var idx: int = clampi(_mj_level - 1, 0, _MJ_COUNTS.size() - 1)
	var want_cnt: int = _MJ_COUNTS[idx]
	var pts: Array[Vector2] = drop_points_override.duplicate()
	if pts.is_empty():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		for e: Node2D in enemies:
			if pts.size() >= want_cnt:
				break
			if e == null or not is_instance_valid(e):
				continue
			if _player.global_position.distance_squared_to(e.global_position) > 540.0 * 540.0:
				continue
			var too_close: bool = false
			for ex: Vector2 in pts:
				if ex.distance_squared_to(e.global_position) < 92.0 * 92.0:
					too_close = true
					break
			if not too_close:
				pts.append(e.global_position)
		while pts.size() < want_cnt:
			var ang: float = float(pts.size()) * (TAU / float(want_cnt)) + _rng.randf_range(-0.2, 0.2)
			pts.append(_player.global_position + Vector2.from_angle(ang) * _rng.randf_range(120.0, 240.0))
	var entity: SkillMjSpiderDropEntity = SkillMjSpiderDropEntity.new()
	entity.configure(
		_player.global_position,
		pts,
		_mj_level,
		get_mj_spider_damage(),
		_player.get_base_crit_chance()
	)
	_resolve_spawn_host().add_child(entity)
	_mj_cooldown = get_mj_spider_cooldown()
	mj_spider_spawned.emit(entity)
	return entity

func set_fat_courage_level(lv: int) -> void:
	var prev: int = _fat_courage_level
	_fat_courage_level = clampi(lv, 0, _FAT_COURAGE_COOLDOWNS.size())
	if _fat_courage_level > 0 and prev <= 0:
		_fat_courage_cooldown = 0.28
	elif _fat_courage_level > 0:
		_fat_courage_cooldown = minf(_fat_courage_cooldown, get_fat_courage_cooldown())

func get_fat_courage_level() -> int:
	return _fat_courage_level

func get_fat_courage_cooldown() -> float:
	if _fat_courage_level <= 0:
		return 0.0
	var idx: int = clampi(_fat_courage_level - 1, 0, _FAT_COURAGE_COOLDOWNS.size() - 1)
	return maxf(_FAT_COURAGE_COOLDOWNS[idx] * _cd_scale(), 2.8)

func get_fat_courage_damage() -> float:
	if _fat_courage_level <= 0:
		return 0.0
	var idx: int = clampi(_fat_courage_level - 1, 0, _FAT_COURAGE_DAMAGES.size() - 1)
	return _FAT_COURAGE_DAMAGES[idx] * _dmg_scale()

func trigger_fat_courage_cast(center_override: Vector2 = Vector2.INF, candidate_enemies: Array[Node2D] = [], use_override_enemies: bool = false) -> SkillFatCourageEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _fat_courage_level <= 0:
		return null
	var center: Vector2 = center_override
	if not center.is_finite():
		var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
		var dense: Vector2 = _select_densest_enemy_position(_player.global_position, 560.0, enemies)
		center = dense if dense.is_finite() else (_player.global_position + _player.aim_direction * 150.0)
	var idx: int = clampi(_fat_courage_level - 1, 0, _FAT_COURAGE_RADII.size() - 1)
	var entity: SkillFatCourageEntity = SkillFatCourageEntity.new()
	entity.configure(
		center,
		_fat_courage_level,
		get_fat_courage_damage(),
		_FAT_COURAGE_RADII[idx] * _range_scale(0.75),
		_FAT_COURAGE_GOLD_CAPS[idx],
		_player.get_base_crit_chance(),
		_run_state
	)
	_resolve_spawn_host().add_child(entity)
	_fat_courage_cooldown = get_fat_courage_cooldown()
	fat_courage_spawned.emit(entity)
	return entity

func set_zhouxiaoqi_level(lv: int) -> void:
	var prev: int = _zhouxiaoqi_level
	_zhouxiaoqi_level = clampi(lv, 0, _ZHOUXIAOQI_COOLDOWNS.size())
	if _zhouxiaoqi_level > 0 and prev <= 0:
		_zhouxiaoqi_cooldown = 0.32
	elif _zhouxiaoqi_level > 0:
		_zhouxiaoqi_cooldown = minf(_zhouxiaoqi_cooldown, get_zhouxiaoqi_cooldown())

func get_zhouxiaoqi_level() -> int:
	return _zhouxiaoqi_level

func get_zhouxiaoqi_cooldown() -> float:
	if _zhouxiaoqi_level <= 0:
		return 0.0
	var idx: int = clampi(_zhouxiaoqi_level - 1, 0, _ZHOUXIAOQI_COOLDOWNS.size() - 1)
	return maxf(_ZHOUXIAOQI_COOLDOWNS[idx] * _cd_scale(), 3.6)

func get_zhouxiaoqi_damage() -> float:
	if _zhouxiaoqi_level <= 0:
		return 0.0
	var idx: int = clampi(_zhouxiaoqi_level - 1, 0, _ZHOUXIAOQI_DAMAGES.size() - 1)
	return _ZHOUXIAOQI_DAMAGES[idx] * _dmg_scale()

func trigger_zhouxiaoqi_cast() -> SkillZhouxiaoqiLookbackEntity:
	if _player == null or not is_instance_valid(_player) or _player.is_dead or _zhouxiaoqi_level <= 0:
		return null
	var idx: int = clampi(_zhouxiaoqi_level - 1, 0, _ZHOUXIAOQI_RADII.size() - 1)
	var entity: SkillZhouxiaoqiLookbackEntity = SkillZhouxiaoqiLookbackEntity.new()
	entity.configure(
		_player,
		_zhouxiaoqi_level,
		get_zhouxiaoqi_damage(),
		_ZHOUXIAOQI_RADII[idx] * _range_scale(0.75)
	)
	_resolve_spawn_host().add_child(entity)
	_zhouxiaoqi_cooldown = get_zhouxiaoqi_cooldown()
	zhouxiaoqi_spawned.emit(entity)
	return entity

# ------------------------------------------------------------------------------
# R19 《咧嘴暴击猫》与 EventBus 暴击/擦弹联动
# ------------------------------------------------------------------------------
func set_grin_cat_stacks(stacks: int) -> void:
	_grin_cat_stacks = maxi(stacks, 0)

func get_grin_cat_stacks() -> int:
	return _grin_cat_stacks

func trigger_grin_cat_vfx_at(world_pos: Vector2, is_super_crit: bool = false) -> RelicGrinCatVFX:
	if _grin_cat_stacks <= 0 or _player == null or not is_instance_valid(_player):
		return null
	var vfx: RelicGrinCatVFX = RelicGrinCatVFX.new()
	vfx.configure(world_pos, _grin_cat_stacks, is_super_crit)
	_resolve_spawn_host().add_child(vfx)
	grin_cat_proc_spawned.emit(vfx)
	return vfx

func _on_graze_shorten_time_stop(_hazard_id: int, _is_boss: bool, _energy_gained: float, _world_pos: Vector2) -> void:
	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped():
		var remain_cap: float = maxf(_TIME_STOP_MAX_CYCLE_CD_REDUCTION - _time_stop_cycle_cd_reduced, 0.0)
		var cut: float = minf(0.6, remain_cap)
		if cut > 0.0:
			_time_stop_cycle_cd_reduced += cut
			_time_stop_cooldown = maxf(_time_stop_cooldown - cut, 0.0)

func _on_crit_shorten_time_stop(target: Node2D, ctx: AttackContext, is_super_crit: bool) -> void:
	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped() and _rng.randf() < 0.18:
		var remain_cap: float = maxf(_TIME_STOP_MAX_CYCLE_CD_REDUCTION - _time_stop_cycle_cd_reduced, 0.0)
		var cut: float = minf(0.45, remain_cap)
		if cut > 0.0:
			_time_stop_cycle_cd_reduced += cut
			_time_stop_cooldown = maxf(_time_stop_cooldown - cut, 0.0)
	if _grin_cat_stacks > 0 and _grin_cat_vfx_cooldown <= 0.0001 and target != null and is_instance_valid(target):
		if ctx == null or ctx.source_id != &"R19_grin_cat":
			_grin_cat_vfx_cooldown = _GRIN_CAT_VFX_ICD_SEC
			var impact_pos: Vector2 = target.global_position
			trigger_grin_cat_vfx_at(impact_pos, is_super_crit)
			_apply_grin_cat_splash(impact_pos, ctx)

func _apply_grin_cat_splash(center: Vector2, parent_ctx: AttackContext) -> void:
	var tree_ref: SceneTree = get_tree() if is_inside_tree() else (_owner_wc.get_tree() if (_owner_wc != null and _owner_wc.is_inside_tree()) else null)
	if tree_ref == null or parent_ctx == null or _grin_cat_stacks <= 0:
		return
	var splash_dmg: float = _GRIN_CAT_SPLASH_DMG_PER_STACK * float(_grin_cat_stacks) * _dmg_scale()
	var r_sq: float = RelicGrinCatVFX.SPLASH_RADIUS_PX * RelicGrinCatVFX.SPLASH_RADIUS_PX
	var targets: Array[EnemyBase] = []
	for eb: EnemyBase in EnemyBase.query_nearby_enemies(tree_ref, center, RelicGrinCatVFX.SPLASH_RADIUS_PX):
		if eb.is_alive() and center.distance_squared_to(eb.global_position) <= r_sq:
			targets.append(eb)
	var icd_passed: bool = false
	for eb: EnemyBase in targets:
		if not is_instance_valid(eb) or not eb.is_alive():
			continue
		var icd_to_check: float = 0.0 if icd_passed else 0.35
		var derived: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			parent_ctx,
			eb,
			&"R19_grin_cat",
			splash_dmg,
			&"r19_grin_cat",
			19,
			icd_to_check,
			0.0,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			false,
			1
		)
		if derived.allowed and derived.context != null:
			icd_passed = true
			DamagePipeline.process_damage(derived.context, eb, 1.0, 1.0)
		elif not icd_passed:
			break

## 推进全部自动绝技冷却与错峰释放门控，返回本步释放数量。
func step_auto_skills(dt: float, enemies: Array[Node2D]) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return 0
	var fired_count: int = 0
	if _auto_skill_stagger_timer > 0.0:
		_auto_skill_stagger_timer = maxf(_auto_skill_stagger_timer - dt, 0.0)
	if _grin_cat_vfx_cooldown > 0.0:
		_grin_cat_vfx_cooldown = maxf(_grin_cat_vfx_cooldown - dt, 0.0)

	if _hupowang_level > 0:
		if _hupowang_cooldown > 0.0:
			_hupowang_cooldown = maxf(_hupowang_cooldown - dt, 0.0)
		if _hupowang_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_hupowang_throw(Vector2.INF, enemies, true) != null:
				fired_count += 1

	if _dayun_truck_level > 0:
		if _dayun_truck_cooldown > 0.0:
			_dayun_truck_cooldown = maxf(_dayun_truck_cooldown - dt, 0.0)
		if _dayun_truck_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_dayun_truck_cast(-1.0, -1.0, enemies, true):
				fired_count += 1

	if _ding_chain_level > 0:
		if _ding_chain_cooldown > 0.0:
			_ding_chain_cooldown = maxf(_ding_chain_cooldown - dt, 0.0)
		if _ding_chain_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_ding_chain_cast(-1.0, -1.0, enemies, true):
				fired_count += 1

	if _super_pie_level > 0:
		if _super_pie_cooldown > 0.0:
			_super_pie_cooldown = maxf(_super_pie_cooldown - dt, 0.0)
		if _super_pie_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_super_pie_drop(Vector2.INF, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _meeting_pull_level > 0:
		if _meeting_pull_cooldown > 0.0:
			_meeting_pull_cooldown = maxf(_meeting_pull_cooldown - dt, 0.0)
		if _meeting_pull_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_meeting_pull(Vector2.INF, enemies, true) > 0:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _cyber_dragon_level > 0:
		if _cyber_dragon_cooldown > 0.0:
			_cyber_dragon_cooldown = maxf(_cyber_dragon_cooldown - dt, 0.0)
		if _cyber_dragon_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if not trigger_cyber_dragon_cast().is_empty():
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _come_here_level > 0:
		if _come_here_cooldown > 0.0:
			_come_here_cooldown = maxf(_come_here_cooldown - dt, 0.0)
		if _come_here_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_come_here_cast(enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _love_myself_level > 0:
		if _love_myself_cooldown > 0.0:
			_love_myself_cooldown = maxf(_love_myself_cooldown - dt, 0.0)
		if _love_myself_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and (not enemies.is_empty() or _player.current_hp < _player.max_hp):
			if trigger_love_myself_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _time_stop_level > 0 and not TimeManager.is_hostile_time_stopped():
		if _time_stop_cooldown > 0.0:
			_time_stop_cooldown = maxf(_time_stop_cooldown - dt, 0.0)
		if _time_stop_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_time_stop_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _run_away_level > 0:
		if _run_away_cooldown > 0.0:
			_run_away_cooldown = maxf(_run_away_cooldown - dt, 0.0)
		if _run_away_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_run_away_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _daipai_level > 0:
		if _daipai_cooldown > 0.0:
			_daipai_cooldown = maxf(_daipai_cooldown - dt, 0.0)
		if _daipai_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_daipai_cast(Vector2.INF, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _no_such_level > 0:
		if _no_such_cooldown > 0.0:
			_no_such_cooldown = maxf(_no_such_cooldown - dt, 0.0)
		if _no_such_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_no_such_person_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _handcuff_level > 0:
		if _handcuff_cooldown > 0.0:
			_handcuff_cooldown = maxf(_handcuff_cooldown - dt, 0.0)
		if _handcuff_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_handcuff_link_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _crazy_thursday_level > 0:
		if _crazy_thursday_cooldown > 0.0:
			_crazy_thursday_cooldown = maxf(_crazy_thursday_cooldown - dt, 0.0)
		if _crazy_thursday_cooldown <= 0.00001 and get_active_crazy_thursday_crate() == null:
			if trigger_crazy_thursday_airdrop() != null:
				fired_count += 1

	if _gazi_level > 0:
		if _gazi_cooldown > 0.0:
			_gazi_cooldown = maxf(_gazi_cooldown - dt, 0.0)
		if _gazi_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_gazi_cast(Vector2.ZERO, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _flip_table_level > 0:
		if _flip_table_cooldown > 0.0:
			_flip_table_cooldown = maxf(_flip_table_cooldown - dt, 0.0)
		if _flip_table_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_flip_table_cast(Vector2.ZERO, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _xiongda_level > 0:
		if _xiongda_cooldown > 0.0:
			_xiongda_cooldown = maxf(_xiongda_cooldown - dt, 0.0)
		if _xiongda_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_xiongda_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _jiahao_level > 0:
		if _jiahao_cooldown > 0.0:
			_jiahao_cooldown = maxf(_jiahao_cooldown - dt, 0.0)
		if _jiahao_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_jiahao_cast(Vector2.INF, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _fly_level > 0:
		if _fly_cooldown > 0.0:
			_fly_cooldown = maxf(_fly_cooldown - dt, 0.0)
		if _fly_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_chinese_can_fly_cast(Vector2.ZERO, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _chuying_level > 0:
		if _chuying_cooldown > 0.0:
			_chuying_cooldown = maxf(_chuying_cooldown - dt, 0.0)
		if _chuying_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_chuying_cast(Vector2.INF, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _mj_level > 0:
		if _mj_cooldown > 0.0:
			_mj_cooldown = maxf(_mj_cooldown - dt, 0.0)
		if _mj_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_mj_spider_cast([], enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _fat_courage_level > 0:
		if _fat_courage_cooldown > 0.0:
			_fat_courage_cooldown = maxf(_fat_courage_cooldown - dt, 0.0)
		if _fat_courage_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_fat_courage_cast(Vector2.INF, enemies, true) != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	if _zhouxiaoqi_level > 0:
		if _zhouxiaoqi_cooldown > 0.0:
			_zhouxiaoqi_cooldown = maxf(_zhouxiaoqi_cooldown - dt, 0.0)
		if _zhouxiaoqi_cooldown <= 0.00001 and _auto_skill_stagger_timer <= 0.00001 and not enemies.is_empty():
			if trigger_zhouxiaoqi_cast() != null:
				_auto_skill_stagger_timer = AUTO_SKILL_STAGGER_SEC
				fired_count += 1

	return fired_count

func _pick_dense_target(enemies: Array[Node2D]) -> Vector2:
	var best_pos: Vector2 = _player.global_position + _player.aim_direction * 220.0
	var best_score: float = -1.0
	var search_r_sq: float = 640.0 * 640.0
	var cluster_r_sq: float = 160.0 * 160.0
	var step: int = maxi(1, enemies.size() / 24)
	for i: int in range(0, enemies.size(), step):
		var e: Node2D = enemies[i]
		if e == null or not is_instance_valid(e):
			continue
		var d2: float = _player.global_position.distance_squared_to(e.global_position)
		if d2 > search_r_sq:
			continue
		var neighbors: int = 0
		for j: int in range(0, enemies.size(), step):
			var o: Node2D = enemies[j]
			if o != null and is_instance_valid(o) and e.global_position.distance_squared_to(o.global_position) <= cluster_r_sq:
				neighbors += 1
		var score: float = float(neighbors) * 100.0 - sqrt(d2) * 0.12
		if score > best_score:
			best_score = score
			best_pos = e.global_position
	return best_pos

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
	var cluster_sq: float = 170.0 * 170.0
	var best_pos: Vector2 = in_range[0].global_position
	var best_score: int = -1
	var best_dist_sq: float = INF
	var total_in_range: int = in_range.size()
	var sample_step: int = maxi(1, total_in_range / 24)
	for i: int in range(0, total_in_range, sample_step):
		var candidate: Node2D = in_range[i]
		var cpos: Vector2 = candidate.global_position
		var neighbors: int = 0
		for j: int in range(0, total_in_range, sample_step):
			var other: Node2D = in_range[j]
			if cpos.distance_squared_to(other.global_position) <= cluster_sq:
				neighbors += 1
		var dist_sq: float = origin.distance_squared_to(cpos)
		if neighbors > best_score or (neighbors == best_score and dist_sq < best_dist_sq):
			best_score = neighbors
			best_dist_sq = dist_sq
			best_pos = cpos
	return best_pos

func _pick_walkable_airdrop_pos(origin: Vector2, min_r: float, max_r: float) -> Vector2:
	var limit: float = 1260.0
	for _attempt: int in range(16):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(min_r, max_r)
		var cand: Vector2 = origin + Vector2.from_angle(ang) * dist
		cand.x = clampf(cand.x, -limit, limit)
		cand.y = clampf(cand.y, -limit, limit)
		if cand.distance_to(origin) >= min_r * 0.8:
			return cand
	var fallback: Vector2 = origin + Vector2(min_r + 40.0, 0.0)
	fallback.x = clampf(fallback.x, -limit, limit)
	fallback.y = clampf(fallback.y, -limit, limit)
	return fallback

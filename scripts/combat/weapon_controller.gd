class_name WeaponController
extends Node
## 武器栏位自动循环、手动/自动瞄准衔接与 W01–W04 及超进化形态释放调度器（对齐 GDD v2.1 附录 A.1）。
##
## - W01【折叠机械太刀】/ W01_EVO【终焉加班刃 · 次元一闪】；
## - W02【弹幕键帽冲锋枪】；
## - W03【物理超度木鱼】；
## - W04【次元裂隙大运卡车】；
## - 所有伤害均通过 DamagePipeline 结算，自动吃满 GrazeSystem 提供的 +40% 暴击专注 Buff。

## 最大同时装备武器栏位数。
const MAX_WEAPON_SLOTS: int = 4
## 武器 ID 常量。
const WEAPON_ID_KATANA: StringName = &"W01"
const WEAPON_ID_KEYCAP_SMG: StringName = &"W02"
const WEAPON_ID_MUYU: StringName = &"W03"
const WEAPON_ID_TRUCK: StringName = &"W04"
const WEAPON_ID_DING_CHAIN: StringName = &"W05"
const WEAPON_ID_KATANA_EVO: StringName = &"W01_EVO"
const WEAPON_ID_MUYU_EVO: StringName = &"W03_EVO"
const WEAPON_ID_DING_CHAIN_EVO: StringName = &"W05_EVO"
## 默认基础武器资源路径。
const DEFAULT_WEAPON_PATHS: Array[String] = [
	"res://data/weapons/res_wpn_w01_katana.tres",
	"res://data/weapons/res_wpn_w02_keycap_smg.tres",
	"res://data/weapons/res_wpn_w03_muyu.tres",
	"res://data/weapons/res_wpn_w04_truck.tres",
	"res://data/weapons/res_wpn_w05_ding_chain.tres",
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
const _MUYU_EVO_GRAND_BELL_DMG_MULT: float = 1.55
const _MUYU_EVO_GRAND_BELL_RADIUS_MULT: float = 1.24
const _MUYU_EVO_HEAL_PER_HIT: float = 1.5
const _MUYU_EVO_MAX_HEAL_PER_CAST: float = 10.0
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
const _HUPOWANG_COOLDOWNS: Array[float] = [5.00, 4.45, 3.95, 3.45, 3.00]
const _HUPOWANG_DAMAGES: Array[float] = [40.0, 56.0, 74.0, 96.0, 120.0]
const _HUPOWANG_RADII: Array[float] = [130.0, 144.0, 158.0, 172.0, 186.0]
## 《画个超级大饼》（S05）Lv.1–Lv.5 冷却与爆破伤害表。
const _SUPER_PIE_COOLDOWNS: Array[float] = [12.5, 11.2, 10.0, 8.8, 7.6]
const _SUPER_PIE_DAMAGES: Array[float] = [65.0, 90.0, 118.0, 146.0, 175.0]
## 《拉群开会 · 全员对齐》（S06）Lv.1–Lv.5 冷却与对齐伤害表。
const _MEETING_PULL_COOLDOWNS: Array[float] = [13.5, 12.0, 10.6, 9.2, 8.0]
const _MEETING_PULL_DAMAGES: Array[float] = [36.0, 50.0, 66.0, 84.0, 105.0]
const _MEETING_PULL_RADIUS_PX: float = 240.0
## 《赛博锦鲤龙魂 · 游龙斩》（S10）Lv.1–Lv.5 冷却、游龙撕咬伤害与龙魂数量表。
const _CYBER_DRAGON_COOLDOWNS: Array[float] = [12.0, 10.8, 9.6, 8.4, 7.4]
const _CYBER_DRAGON_BITE_DAMAGES: Array[float] = [38.0, 52.0, 68.0, 86.0, 108.0]
const _CYBER_DRAGON_COUNTS: Array[int] = [1, 1, 1, 2, 2]
## 《你过来啊！》（S11）Lv.1–Lv.5 冷却、收割震爆伤害、远距锁定范围、拖拽速度与震爆半径表。
const _COME_HERE_COOLDOWNS: Array[float] = [13.0, 11.5, 10.0, 8.8, 7.6]
const _COME_HERE_DAMAGES: Array[float] = [52.0, 74.0, 102.0, 136.0, 178.0]
const _COME_HERE_RANGES: Array[float] = [920.0, 1000.0, 1080.0, 1160.0, 1240.0]
const _COME_HERE_PULL_SPEEDS: Array[float] = [780.0, 865.0, 950.0, 1035.0, 1120.0]
const _COME_HERE_BLAST_RADII: Array[float] = [235.0, 255.0, 275.0, 295.0, 315.0]
## 《爱你老己》（S12）Lv.1–Lv.5 冷却、自愈比例、基础粉金护盾、追踪爱心数量与单发伤害表。
const _LOVE_MYSELF_COOLDOWNS: Array[float] = [16.5, 15.2, 14.0, 12.8, 11.6]
const _LOVE_MYSELF_HEAL_RATIOS: Array[float] = [0.08, 0.10, 0.12, 0.14, 0.16]
const _LOVE_MYSELF_BASE_SHIELDS: Array[float] = [10.0, 14.0, 18.0, 22.0, 28.0]
const _LOVE_MYSELF_HEART_COUNTS: Array[int] = [4, 5, 6, 7, 8]
const _LOVE_MYSELF_DAMAGES: Array[float] = [22.0, 30.0, 38.0, 48.0, 58.0]
## 《时间差不多咯》（S13）Lv.1–Lv.5 触发冷却、敌方时停时长、时崩爆发伤害与时崩半径表。
const _TIME_STOP_COOLDOWNS: Array[float] = [24.0, 22.0, 20.0, 18.0, 16.0]
const _TIME_STOP_DURATIONS: Array[float] = [2.2, 2.6, 3.0, 3.3, 3.6]
const _TIME_STOP_MAX_CYCLE_CD_REDUCTION: float = 3.0
const _TIME_STOP_SHATTER_DAMAGES: Array[float] = [68.0, 96.0, 130.0, 168.0, 210.0]
const _TIME_STOP_SHATTER_RADII: Array[float] = [580.0, 640.0, 700.0, 760.0, 820.0]
## 《跑路了兄弟！》（S14）Lv.1–Lv.5 触发冷却、狂飙时长、烟雾震飞半径/伤害、尾气雷伤害与最大投放数表。
const _RUN_AWAY_COOLDOWNS: Array[float] = [14.5, 13.0, 11.5, 10.0, 8.8]
const _RUN_AWAY_DURATIONS: Array[float] = [3.0, 3.3, 3.6, 3.9, 4.2]
const _RUN_AWAY_ESCAPE_RADII: Array[float] = [190.0, 210.0, 230.0, 250.0, 270.0]
const _RUN_AWAY_ESCAPE_DAMAGES: Array[float] = [42.0, 60.0, 80.0, 102.0, 126.0]
const _RUN_AWAY_MINE_DAMAGES: Array[float] = [36.0, 50.0, 66.0, 84.0, 102.0]
const _RUN_AWAY_MINE_COUNTS: Array[int] = [6, 7, 9, 10, 12]
## 《带派不老铁》（S17）Lv.1–Lv.5 触发冷却、高空大脚踩踏伤害与冲击半径表。
const _DAIPAI_COOLDOWNS: Array[float] = [9.2, 8.2, 7.2, 6.4, 5.6]
const _DAIPAI_DAMAGES: Array[float] = [76.0, 104.0, 136.0, 174.0, 218.0]
const _DAIPAI_RADII: Array[float] = [175.0, 195.0, 215.0, 235.0, 260.0]
## 《查无此人》（S18）Lv.1–Lv.5 触发冷却、锁定目标数、普通怪斩杀血线、抹除伤害与主角隐匿无敌时长表。
const _NO_SUCH_COOLDOWNS: Array[float] = [13.5, 12.4, 11.3, 10.2, 9.2]
const _NO_SUCH_TARGETS: Array[int] = [3, 4, 5, 6, 7]
const _NO_SUCH_EXEC_RATIOS: Array[float] = [0.25, 0.30, 0.35, 0.40, 0.45]
const _NO_SUCH_DAMAGES: Array[float] = [58.0, 80.0, 104.0, 132.0, 165.0]
const _NO_SUCH_VANISH_SECS: Array[float] = [0.65, 0.75, 0.85, 0.95, 1.05]
## 《已读不回 · 夺命连环钉》（W05）Lv.1–Lv.5 弹射次数与精确冷却表（1.85s → 1.25s）；超武固定 9 次弹射。
const _W05_BOUNCE_COUNTS: Array[int] = [3, 4, 5, 6, 7]
const _W05_COOLDOWNS: Array[float] = [1.85, 1.70, 1.55, 1.40, 1.25]
const _W05_EVO_BOUNCE_COUNT: int = 9
## 《你小子真刑 · 电子手铐》（S21）Lv.1–Lv.3 冷却、最大拴住敌人数、持续时长与伤害传导比例表。
const _HANDCUFF_COOLDOWNS: Array[float] = [14.0, 12.5, 11.0]
const _HANDCUFF_MAX_LINKED: Array[int] = [4, 5, 6]
const _HANDCUFF_DURATIONS: Array[float] = [4.0, 4.5, 5.0]
const _HANDCUFF_TRANSFER_RATIOS: Array[float] = [0.25, 0.32, 0.40]
## 《疯狂星期四 · V 我 50》（S22）Lv.1–Lv.3 空投冷却、炸鸡流星雨发数与全家桶护盾表。
const _CRAZY_THURSDAY_COOLDOWNS: Array[float] = [20.0, 18.0, 16.0]
const _CRAZY_THURSDAY_METEORS: Array[int] = [12, 16, 20]
const _CRAZY_THURSDAY_SHIELDS: Array[float] = [30.0, 45.0, 60.0]
## 《咧嘴暴击猫》（R19）暴击显现特效冷却（1.15s 防高频刷屏）与每层猫扑溅射基础伤害。
const _GRIN_CAT_VFX_ICD_SEC: float = 1.15
const _GRIN_CAT_SPLASH_DMG_PER_STACK: float = 24.0
## 全局大型自动绝技错峰释放间隔（秒）：避免多个绝技同帧齐爆导致同屏特效过密。
const AUTO_SKILL_STAGGER_SEC: float = 1.25
## W03 卡皮巴拉木鱼透明抠图路径。
const MUYU_VFX_PATH: String = "res://assets/art/vfx_w03_muyu.png"

static var _cached_muyu_tex: Texture2D = null

class _MuyuKnockVFX extends Node2D:
	var tex: Texture2D = null
	var _elapsed: float = 0.0
	const _DURATION: float = 0.42

	func _ready() -> void:
		z_index = 66
		queue_redraw()

	func _process(delta: float) -> void:
		var engine_scale: float = Engine.time_scale
		var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
		var dt: float = TimeManager.get_combat_delta(real_delta)
		if dt <= 0.0:
			return
		_elapsed += dt
		if _elapsed >= _DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
		var u: float = clampf(_elapsed / _DURATION, 0.0, 1.0)
		var sx: float = lerpf(1.26, 0.96, clampf(u * 2.8, 0.0, 1.0))
		var sy: float = lerpf(0.76, 1.04, clampf(u * 2.8, 0.0, 1.0))
		var a: float = 1.0 if u < 0.55 else clampf(1.0 - (u - 0.55) / 0.45, 0.0, 1.0)
		a *= 0.95 * alpha_scale
		var sz: float = 78.0
		draw_set_transform(Vector2(0.0, -u * 14.0), sin(u * PI) * -0.10, Vector2(sx, sy))
		var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
		draw_texture_rect(tex, dst.grow(2.6), false, Color(1.75, 1.92, 0.46, 0.34 * a))
		draw_texture_rect(tex, dst, false, Color(1.08, 1.06, 1.02, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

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
## W03_EVO 每第 3 敲触发「功德圆满大钟震」时发出的本地信号（含清弹数与受上限保护的回血量）。
signal muyu_evo_grand_bell(origin: Vector2, radius_px: float, hit_count: int, cleared_hazards: int, healed_hp: float)
## 武器新增或升阶时发出的本地信号。
signal weapon_level_changed(weapon_id: StringName, new_level: int)
## 《一切献给虎破王》抛投出抠图人物投射物时发出的信号。
signal hupowang_thrown(projectile: MemeThrowProjectile)
## 《画个超级大饼》投放嘲讽诱饵时发出的信号。
signal super_pie_dropped(decoy: MemePieDecoy)
## 《拉群开会 · 全员对齐》触发聚怪易伤时发出的信号。
signal meeting_pull_cast(center: Vector2, pulled_count: int)
## 《赛博锦鲤龙魂 · 游龙斩》（S10）召唤游龙时发出的信号。
signal cyber_dragons_spawned(dragons: Array[SkillCyberDragonEntity])
## 《你过来啊！》（S11）发动远距嘲讽极速拽怪时发出的信号。
signal come_here_spawned(entity: SkillComeHereEntity)
## 《爱你老己》（S12）发动续命奶茶护盾与追踪爱心轰炸时发出的信号。
signal love_myself_spawned(entity: SkillLoveMyselfEntity)
## 《时间差不多咯》（S13）展开全场敌方时停领域时发出的信号。
signal time_stop_spawned(entity: SkillTimeStopEntity)
## 《跑路了兄弟！》（S14）发动提桶烟雾震飞与风火尾气雷狂飙时发出的信号。
signal run_away_spawned(entity: SkillRunAwayBroEntity)
## 《凛冬将至》（S16）在玩家脚下召唤雪王极寒领域时发出的信号。
signal winter_domain_spawned(domain: SkillWinterDomainEntity)
## 《带派不老铁》（S17）召唤高空带派大脚老铁踩踏时发出的信号。
signal daipai_spawned(entity: SkillDaipaiEntity)
## 《查无此人》（S18）发动档案注销抹除与隐匿相位时发出的信号。
signal no_such_person_spawned(entity: SkillNoSuchPersonEntity)
## 《已读不回 · 夺命连环钉》（W05 / W05_EVO）发射未读气泡弹体时发出的信号。
signal ding_chain_spawned(entity: WeaponDingChainEntity)
## 《你小子真刑 · 电子手铐》（S21）触发红蓝警戒锁链时发出的信号。
signal handcuff_link_spawned(entity: SkillHandcuffLinkEntity)
## 《疯狂星期四 · V 我 50》（S22）空投全家桶交互箱时发出的信号。
signal crazy_thursday_spawned(entity: SkillCrazyThursdayEntity)
## 《咧嘴暴击猫》（R19）在暴击位置弹出梗图显灵特效时发出的信号。
signal grin_cat_proc_spawned(vfx: RelicGrinCatVFX)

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
var _level_up_manager: LevelUpManager = null
var _slots: Array[_WeaponSlot] = []
var _katana_swing_sign: float = 1.0
var _katana_evo_swing_count: int = 0
var _muyu_evo_knock_count: int = 0
var _keycap_color_index: int = 0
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
var _temp_atk_speed_cd_mult: float = 1.0
var _temp_atk_speed_timer: float = 0.0
var _grin_cat_stacks: int = 0
var _grin_cat_vfx_cooldown: float = 0.0
var _auto_skill_stagger_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## 返回 W03 卡皮巴拉木鱼实图透明抠图纹理（优先加载 vfx_w03_muyu.png）。
static func get_muyu_vfx_texture() -> Texture2D:
	if _cached_muyu_tex != null:
		return _cached_muyu_tex
	if ResourceLoader.exists(MUYU_VFX_PATH):
		var loaded: Resource = ResourceLoader.load(MUYU_VFX_PATH)
		if loaded is Texture2D:
			_cached_muyu_tex = loaded as Texture2D
			return _cached_muyu_tex
	var abs_p: String = ProjectSettings.globalize_path(MUYU_VFX_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_muyu_tex = ImageTexture.create_from_image(img)
			return _cached_muyu_tex
	_cached_muyu_tex = PlaceholderArt.resolve_card_art(WEAPON_ID_MUYU, 1, null, null)
	return _cached_muyu_tex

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

## 显式绑定 LevelUpManager（供 S22 白嫖盲盒抽取未满级普通遗物）。
func bind_level_up_manager(p_lum: LevelUpManager) -> void:
	_level_up_manager = p_lum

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

## 查询 W05 / W05_EVO 在指定等级下的连锁弹射次数（Lv.1~5: 3/4/5/6/7；EVO: 9）。
static func get_ding_chain_bounce_count(level: int, is_evo: bool = false) -> int:
	if is_evo:
		return _W05_EVO_BOUNCE_COUNT
	var idx: int = clampi(level - 1, 0, _W05_BOUNCE_COUNTS.size() - 1)
	return _W05_BOUNCE_COUNTS[idx]

## 查询 W05 在指定等级下的基础冷却时间（1.85s → 1.25s）。
static func get_ding_chain_base_cooldown(level: int) -> float:
	var idx: int = clampi(level - 1, 0, _W05_COOLDOWNS.size() - 1)
	return _W05_COOLDOWNS[idx]

## 赋予限时攻速增益（如 S22 疯狂暴击时刻：8.0s 攻速 +25%，即冷却倍率 0.80）。
func apply_temp_attack_speed_boost(speed_bonus_ratio: float, duration_sec: float) -> void:
	if speed_bonus_ratio <= 0.0 or duration_sec <= 0.0:
		return
	var cd_mult: float = 1.0 / (1.0 + speed_bonus_ratio)
	_temp_atk_speed_cd_mult = minf(_temp_atk_speed_cd_mult, cd_mult)
	_temp_atk_speed_timer = maxf(_temp_atk_speed_timer, duration_sec)

## 查询当前限时攻速对应的冷却倍率（常态 1.0）。
func get_temp_attack_speed_cooldown_multiplier() -> float:
	return _temp_atk_speed_cd_mult if _temp_atk_speed_timer > 0.00001 else 1.0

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
	_muyu_evo_knock_count = 0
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
	_temp_atk_speed_cd_mult = 1.0
	_temp_atk_speed_timer = 0.0
	_grin_cat_stacks = 0
	_grin_cat_vfx_cooldown = 0.0
	_auto_skill_stagger_timer = 0.0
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
	return maxf(_LOVE_MYSELF_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 5.5)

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
	return maxf(_TIME_STOP_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 9.0)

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
	_time_stop_cycle_cd_reduced = 0.0
	time_stop_spawned.emit(entity)
	return entity

## 设置《跑路了兄弟！》（S14）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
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
	return maxf(_RUN_AWAY_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.5)

func get_run_away_duration() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_DURATIONS.size() - 1)
	return _RUN_AWAY_DURATIONS[idx]

func get_run_away_escape_radius() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_ESCAPE_RADII.size() - 1)
	return _RUN_AWAY_ESCAPE_RADII[idx] * maxf(bonus_range_multiplier, 0.7)

func get_run_away_escape_damage() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_ESCAPE_DAMAGES.size() - 1)
	return _RUN_AWAY_ESCAPE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_run_away_mine_damage() -> float:
	if _run_away_level <= 0:
		return 0.0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_MINE_DAMAGES.size() - 1)
	return _RUN_AWAY_MINE_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_run_away_mine_count() -> int:
	if _run_away_level <= 0:
		return 0
	var idx: int = clampi(_run_away_level - 1, 0, _RUN_AWAY_MINE_COUNTS.size() - 1)
	return _RUN_AWAY_MINE_COUNTS[idx]

## 立即发动《跑路了兄弟！》：烟雾震飞贴脸怪 + 返还 50% 冲刺 CD + 极速狂飙沿途撒风火尾气雷。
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
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_run_away_cooldown = get_run_away_cooldown()
	run_away_spawned.emit(entity)
	return entity

## 设置《凛冬将至》（S16）等级并在玩家当前所站位置立刻召唤雪王极寒领域（升级同步强化全部已部署冰域，最多 5 座）。
func set_winter_domain_level(lv: int) -> SkillWinterDomainEntity:
	_winter_domain_level = clampi(lv, 0, 5)
	_prune_winter_domains()
	if _winter_domain_level <= 0:
		return null
	var crit_c: float = _player.get_base_crit_chance() if _player != null and is_instance_valid(_player) else 0.10
	for dom: SkillWinterDomainEntity in _winter_domains:
		dom.upgrade_level(_winter_domain_level, bonus_damage_multiplier, crit_c)
	if _player == null or not is_instance_valid(_player):
		return null
	return trigger_winter_domain_at(_player.global_position)

func get_winter_domain_level() -> int:
	return _winter_domain_level

func get_active_winter_domains() -> Array[SkillWinterDomainEntity]:
	_prune_winter_domains()
	return _winter_domains.duplicate()

## 在指定世界坐标召唤一座雪王极寒领域（超出 5 座上限时替换最早一座）。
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
	dom.configure(world_pos, _winter_domain_level, bonus_damage_multiplier, crit_c)
	var host: Node = _player.get_parent() if _player != null and is_instance_valid(_player) and _player.get_parent() != null else self
	host.add_child(dom)
	_winter_domains.append(dom)
	winter_domain_spawned.emit(dom)
	return dom

func _prune_winter_domains() -> void:
	var alive: Array[SkillWinterDomainEntity] = []
	for dom: SkillWinterDomainEntity in _winter_domains:
		if dom != null and is_instance_valid(dom) and not dom.is_queued_for_deletion():
			alive.append(dom)
	_winter_domains = alive

## 设置《带派不老铁》（S17）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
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
	return maxf(_DAIPAI_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 2.2)

func get_daipai_damage() -> float:
	if _daipai_level <= 0:
		return 0.0
	var idx: int = clampi(_daipai_level - 1, 0, _DAIPAI_DAMAGES.size() - 1)
	return _DAIPAI_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_daipai_radius() -> float:
	if _daipai_level <= 0:
		return 0.0
	var idx: int = clampi(_daipai_level - 1, 0, _DAIPAI_RADII.size() - 1)
	return _DAIPAI_RADII[idx] * maxf(bonus_range_multiplier, 0.7)

## 立即发动《带派不老铁》：锁定密集敌群从高空砸下透明抠图大脚老铁重踏。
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
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_daipai_cooldown = get_daipai_cooldown()
	daipai_spawned.emit(entity)
	return entity

## 设置《查无此人》（S18）技能等级（0=未拥有，1..5=Lv.1..Lv.5）。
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
	return maxf(_NO_SUCH_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 5.5)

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
	return _NO_SUCH_DAMAGES[idx] * maxf(bonus_damage_multiplier, 0.1)

func get_no_such_person_vanish_duration() -> float:
	if _no_such_level <= 0:
		return 0.0
	var idx: int = clampi(_no_such_level - 1, 0, _NO_SUCH_VANISH_SECS.size() - 1)
	return _NO_SUCH_VANISH_SECS[idx]

## 立即发动《查无此人》：锁定高危/残血敌军盖章档案注销抹除 + 赋予主角隐匿无敌相位。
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
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_no_such_cooldown = get_no_such_person_cooldown()
	no_such_person_spawned.emit(entity)
	return entity

## 设置《你小子真刑 · 电子手铐》（S21）技能等级（0=未拥有，1..3=Lv.1..Lv.3）。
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
	return maxf(_HANDCUFF_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 5.0)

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

## 立即发动《你小子真刑 · 电子手铐》：锁定主锚点并以红蓝警戒锁链拴住周围敌人并传导真实伤害。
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
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(entity)
	_handcuff_cooldown = get_handcuff_link_cooldown()
	handcuff_link_spawned.emit(entity)
	return entity

## 设置《疯狂星期四 · V 我 50》（S22）技能等级（0=未拥有，1..3=Lv.1..Lv.3）。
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
	return maxf(_CRAZY_THURSDAY_COOLDOWNS[idx] * bonus_cooldown_multiplier * skill_cooldown_multiplier * maxf(fever_cooldown_multiplier, 0.1), 8.0)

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

## 立即在主角周围 220~420px 可通行区域空投 1 个「V 我 50 全家桶」交互箱（场上最多同时存在 1 个）。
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
		self,
		_level_up_manager,
		_run_state,
		_crazy_thursday_level,
		get_crazy_thursday_meteor_count(),
		get_crazy_thursday_shield_amount(),
		bonus_damage_multiplier,
		_player.get_base_crit_chance()
	)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(crate)
	_active_crazy_thursday_crate = crate
	_crazy_thursday_cooldown = get_crazy_thursday_cooldown()
	crazy_thursday_spawned.emit(crate)
	return crate

func _pick_walkable_airdrop_pos(origin: Vector2, min_r: float, max_r: float) -> Vector2:
	var limit: float = 1260.0
	var is_rainforest: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NAILONG_ARENA
	for _attempt: int in range(16):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(min_r, max_r)
		var cand: Vector2 = origin + Vector2.from_angle(ang) * dist
		cand.x = clampf(cand.x, -limit, limit)
		cand.y = clampf(cand.y, -limit, limit)
		if is_rainforest:
			var river_y: float = StageEnvironmentLayer.sample_rainforest_river_y(cand.x)
			if absf(cand.y - river_y) < 110.0:
				continue
		if cand.distance_to(origin) >= min_r * 0.8:
			return cand
	var fallback: Vector2 = origin + Vector2(min_r + 40.0, 0.0)
	fallback.x = clampf(fallback.x, -limit, limit)
	fallback.y = clampf(fallback.y, -limit, limit)
	return fallback

## 设置《咧嘴暴击猫》（R19）层数（>0 时每次暴击均会在战场上弹出 R19.png 咧嘴猫特效并引爆猫扑溅射）。
func set_grin_cat_stacks(stacks: int) -> void:
	_grin_cat_stacks = maxi(stacks, 0)

func get_grin_cat_stacks() -> int:
	return _grin_cat_stacks

## 在指定世界坐标显灵弹出 R19 咧嘴暴击猫梗图特效（供暴击联动与单元测试调用）。
func trigger_grin_cat_vfx_at(world_pos: Vector2, is_super_crit: bool = false) -> RelicGrinCatVFX:
	if _grin_cat_stacks <= 0 or _player == null or not is_instance_valid(_player):
		return null
	var vfx: RelicGrinCatVFX = RelicGrinCatVFX.new()
	vfx.configure(world_pos, _grin_cat_stacks, is_super_crit)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(vfx)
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
	if not is_inside_tree() or parent_ctx == null or _grin_cat_stacks <= 0:
		return
	var splash_dmg: float = _GRIN_CAT_SPLASH_DMG_PER_STACK * float(_grin_cat_stacks) * maxf(bonus_damage_multiplier, 0.1)
	var r_sq: float = RelicGrinCatVFX.SPLASH_RADIUS_PX * RelicGrinCatVFX.SPLASH_RADIUS_PX
	var targets: Array[EnemyBase] = []
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var eb: EnemyBase = node as EnemyBase
		if not eb.is_alive():
			continue
		if center.distance_squared_to(eb.global_position) <= r_sq:
			targets.append(eb)
	var icd_passed: bool = false
	for idx: int in range(targets.size()):
		var eb: EnemyBase = targets[idx]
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

## 按战斗逻辑时间步长推进武器冷却并自动循环触发射程内攻击（手动瞄准时支持空挥/连射）。
func step_weapons(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return 0
	var dt: float = maxf(combat_delta, 0.0)
	if _temp_atk_speed_timer > 0.0:
		_temp_atk_speed_timer = maxf(_temp_atk_speed_timer - dt, 0.0)
		if _temp_atk_speed_timer <= 0.00001:
			_temp_atk_speed_timer = 0.0
			_temp_atk_speed_cd_mult = 1.0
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

	if _auto_skill_stagger_timer > 0.0:
		_auto_skill_stagger_timer = maxf(_auto_skill_stagger_timer - dt, 0.0)

	if _hupowang_level > 0:
		if _hupowang_cooldown > 0.0:
			_hupowang_cooldown = maxf(_hupowang_cooldown - dt, 0.0)
		if _hupowang_cooldown <= 0.00001 and not enemies.is_empty():
			if trigger_hupowang_throw(Vector2.INF, enemies, true) != null:
				fired_count += 1

	# 以下 7 个大型画面表现绝技共用 1.25s 全局错峰门控，防止后期多技能同帧齐爆糊屏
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

	if _grin_cat_vfx_cooldown > 0.0:
		_grin_cat_vfx_cooldown = maxf(_grin_cat_vfx_cooldown - dt, 0.0)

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
	if data.id == WEAPON_ID_MUYU_EVO:
		return _cast_muyu_evo(slot, scaled_damage, total_crit, _player.global_position, enemies, forced_crit_roll, forced_super_crit_roll)
	if data.id == WEAPON_ID_DING_CHAIN or data.id == WEAPON_ID_DING_CHAIN_EVO:
		return _cast_ding_chain(slot, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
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
			Color(1.75, 1.92, 0.46, 0.88),
			Color(0.36, 2.02, 1.72, 0.82),
			0.34
		)
		var muyu_vfx: _MuyuKnockVFX = _MuyuKnockVFX.new()
		muyu_vfx.tex = get_muyu_vfx_texture()
		muyu_vfx.global_position = center + Vector2(0.0, -56.0)
		var muyu_host: Node = _player.get_parent() if _player != null and is_instance_valid(_player) and _player.get_parent() != null else self
		muyu_host.add_child(muyu_vfx)
		var jitter_x: float = _rng.randf_range(-24.0, 24.0)
		VFXManager.spawn_comic_pop(
			center + Vector2(jitter_x, -92.0),
			"功德+1",
			Color(1.58, 2.15, 0.96, 1.0),
			20
		)
		EventBus.weapon_cast.emit(data.id, center, Vector2.RIGHT)
	muyu_pulsed.emit(center, radius, hit_count)
	return true

func _cast_muyu_evo(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	center: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	_muyu_evo_knock_count += 1
	var is_grand_bell: bool = (_muyu_evo_knock_count % 3) == 0
	var base_radius: float = data.range_px * (1.0 + float(slot.level - 1) * _MUYU_RANGE_GROWTH_PER_LV) * maxf(bonus_range_multiplier, 0.5)
	var radius: float = base_radius * (_MUYU_EVO_GRAND_BELL_RADIUS_MULT if is_grand_bell else 1.0)
	var deal_damage: float = damage * (_MUYU_EVO_GRAND_BELL_DMG_MULT if is_grand_bell else 1.0)
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		WEAPON_ID_MUYU_EVO,
		deal_damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)

	var hit_count: int = 0
	var kb_force: float = _MUYU_KNOCKBACK * (2.15 if is_grand_bell else 1.35)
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
			enemy.call(&"apply_knockback", push_dir * kb_force)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, enemy, forced_crit_roll, forced_super_crit_roll)
		if res.accepted:
			hit_count += 1
			if is_grand_bell and enemy is EnemyBase and (enemy as EnemyBase).stagger_enabled:
				(enemy as EnemyBase).add_stagger_damage(32.0)

	var cleared_hazards: int = 0
	var healed_hp: float = 0.0
	if is_grand_bell:
		if is_inside_tree():
			var r_sq: float = radius * radius
			for h_node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
				if h_node is HazardBase and is_instance_valid(h_node):
					var hz: HazardBase = h_node as HazardBase
					if hz.is_boss or hz.is_contact_hazard:
						continue
					if center.distance_squared_to(hz.global_position) <= r_sq:
						cleared_hazards += 1
						if PoolManager.is_managed_node(hz):
							PoolManager.release_node(hz)
						else:
							hz.queue_free()
		if hit_count > 0 and _player != null and is_instance_valid(_player) and not _player.is_dead:
			var want_heal: float = minf(float(hit_count) * _MUYU_EVO_HEAL_PER_HIT, _MUYU_EVO_MAX_HEAL_PER_CAST)
			healed_hp = _player.heal(want_heal)

	if is_inside_tree():
		# 双波段金青功德震荡波（内青翠波 + 外煌金波）
		VFXManager.spawn_aura_pulse(
			center,
			radius * 0.78,
			Color(0.32, 2.18, 1.92, 0.90),
			Color(1.95, 1.72, 0.36, 0.85),
			0.32
		)
		VFXManager.spawn_aura_pulse(
			center,
			radius,
			Color(2.15, 1.82, 0.32, 0.96) if is_grand_bell else Color(1.88, 1.98, 0.44, 0.90),
			Color(0.36, 2.15, 1.88, 0.90),
			0.46 if is_grand_bell else 0.36
		)
		var muyu_vfx: _MuyuKnockVFX = _MuyuKnockVFX.new()
		muyu_vfx.tex = get_muyu_vfx_texture()
		muyu_vfx.scale = Vector2(1.32, 1.32) if is_grand_bell else Vector2(1.12, 1.12)
		muyu_vfx.global_position = center + Vector2(0.0, -58.0)
		var muyu_host: Node = _player.get_parent() if _player != null and is_instance_valid(_player) and _player.get_parent() != null else self
		muyu_host.add_child(muyu_vfx)
		var pop_text: String = "功德圆满!" if is_grand_bell else "功德+99"
		var pop_col: Color = Color(1.0, 0.90, 0.24, 1.0) if is_grand_bell else Color(1.45, 2.25, 1.12, 1.0)
		VFXManager.spawn_comic_pop(center + Vector2(_rng.randf_range(-20.0, 20.0), -98.0), pop_text, pop_col, 30 if is_grand_bell else 22)
		if is_grand_bell:
			VFXManager.add_camera_trauma(0.22)
			AudioManager.play_sfx(&"sfx_weapon_evolve", 0.04, -1.5, 0.12)
		EventBus.weapon_cast.emit(WEAPON_ID_MUYU_EVO, center, Vector2.RIGHT)

	muyu_pulsed.emit(center, radius, hit_count)
	if is_grand_bell:
		muyu_evo_grand_bell.emit(center, radius, hit_count, cleared_hazards, healed_hp)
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

func _cast_ding_chain(
	slot: _WeaponSlot,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var data: WeaponData = slot.data
	var is_evo: bool = (data.id == WEAPON_ID_DING_CHAIN_EVO) or slot.evolved
	var max_bounces: int = get_ding_chain_bounce_count(slot.level, is_evo)
	var range_limit: float = get_effective_weapon_range(data.id)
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
	var shot_count: int = 1 + bonus_projectile_count
	var host: Node = _player.get_parent() if _player != null and is_instance_valid(_player) and _player.get_parent() != null else self
	for i: int in range(shot_count):
		var angle_off: float = (float(i) - float(shot_count - 1) * 0.5) * 0.14
		var entity: WeaponDingChainEntity = WeaponDingChainEntity.new()
		entity.configure(
			origin,
			nearest,
			launch_dir.rotated(angle_off),
			damage,
			crit_chance,
			max_bounces,
			is_evo,
			forced_crit_roll,
			forced_super_crit_roll,
			[],
			false
		)
		host.add_child(entity)
		ding_chain_spawned.emit(entity)
	if is_inside_tree():
		EventBus.weapon_cast.emit(data.id, origin, launch_dir)
	return true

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
	var temp_cd: float = get_temp_attack_speed_cooldown_multiplier()
	var global_mult: float = maxf(bonus_cooldown_multiplier, 0.1) * maxf(skill_cooldown_multiplier, 0.1) * maxf(fever_cooldown_multiplier, 0.1) * temp_cd
	if slot.data != null and slot.data.id == WEAPON_ID_DING_CHAIN and not slot.evolved:
		return maxf(get_ding_chain_base_cooldown(slot.level) * global_mult, 0.01)
	var cd_mult: float = get_weapon_cooldown_multiplier(slot.level) * global_mult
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

class_name LevelUpManager
extends Node
## 经验值结算、连续升级队列、4 选 1 票据梗卡加权抽卡与时间暂停联动控制器。
##
## - 监听 EventBus.enemy_killed 在击杀坐标生成池化翠绿经验球（&"xp_orbs"，上限 250），并结算击杀金币与回血；
## - 经验曲线：二次+三次递增（Lv.1=35 / Lv.2=70 / Lv.3=130 / Lv.10=1325），越到后面越难升级，支持超额经验连续入队；
## - 升级弹出时通过 TimeManager.push_pause(&"level_up_draft") 冻结战斗，队列清空后精准 release_request 恢复。

## 每次升级展示的固定候选票据卡数量。
const DRAFT_CHOICE_COUNT: int = 4
## 每局默认免费刷新选卡次数。
const DEFAULT_REROLLS_PER_RUN: int = 2
## 每局默认永久拉黑（Banish）次数，防止卡池稀释抽不到目标流派。
const DEFAULT_BANISHES_PER_RUN: int = 3
## 常规升级池允许同时新学的自动绝技种类上限（已学绝技仍可继续升至满级，避免后期十技齐发糊屏）。
const MAX_AUTO_SKILL_SLOTS: int = 5
## 《纯粹武器流》模式下自动绝技槽位上限（以武器与被动强化为主，仅保留 1 席绝技位）。
const WEAPON_PURE_AUTO_SKILL_SLOTS: int = 1
## 《纯粹武器流》模式下 R21（子弹数量 +1）允许叠加的最高层数。
const WEAPON_PURE_R21_MAX_STACKS: int = 4
## 《纯粹武器流》每次 4 选 1 强制保底的最少武器/超武卡数量（只要仍有可用武器）。
const WEAPON_PURE_MIN_WEAPON_CARDS: int = 2
## 《纯粹武器流》连续未出现 R21 的次数阈值（连续 2 次未出则第 3 次强制保底出现）。
const WEAPON_PURE_R21_PITY_MISS_LIMIT: int = 2
## 《纯粹武器流》武器升阶/进化附带的基础生存补偿（回复 12% 最大生命并清除周围 140px 普通敌弹）。
const WEAPON_PURE_UPGRADE_HEAL_RATIO: float = 0.12
const WEAPON_PURE_UPGRADE_CLEAR_RADIUS_PX: float = 140.0
## 《纯粹武器流》重点强化的武器攻速/弹体/暴击/增伤核心遗物集合（其余无关遗物权重压缩 ×0.45）。
const WEAPON_PURE_CORE_RELIC_IDS: Array[StringName] = [
	&"R01", &"R02", &"R03", &"R04", &"R07",
	&"R18", &"R19", &"R20", &"R21", &"R22", &"R24", &"R25",
]
## R21（子弹数量 +1）在常规与纯粹武器流模式下的抽取权重倍率。
const R21_WEIGHT_BOOST_NORMAL: float = 2.0
const R21_WEIGHT_BOOST_WEAPON_PURE: float = 4.2
const GOLD_REROLL_BASE_COST: int = 150
const GOLD_REROLL_STEP_COST: int = 100
## 暂停状态栈 reason 标识。
const PAUSE_REASON: StringName = &"level_up_draft"
## 默认测试期武器与遗物池资源路径。
const DEFAULT_WEAPON_PATHS: Array[String] = [
	"res://data/weapons/res_wpn_w01_katana.tres",
	"res://data/weapons/res_wpn_w02_keycap_smg.tres",
]
const DEFAULT_RELIC_PATHS: Array[String] = [
	"res://data/relics/res_relic_r07_red_scarf.tres",
	"res://data/relics/res_relic_r01_gpu_cooler.tres",
	"res://data/relics/res_relic_r02_arc_coil.tres",
	"res://data/relics/res_relic_r03_cyber_beads.tres",
	"res://data/relics/res_relic_r04_isekai_form.tres",
	"res://data/relics/res_relic_r08_magnet_snack.tres",
	"res://data/relics/res_relic_r14_night_pill.tres",
	"res://data/relics/res_relic_r15_iron_shoulder.tres",
	"res://data/relics/res_relic_r16_wisdom_siphon.tres",
	"res://data/relics/res_relic_r17_emergency_food.tres",
	"res://data/relics/res_relic_r18_hold_laugh.tres",
	"res://data/relics/res_relic_r19_grin_cat.tres",
	"res://data/relics/res_relic_r20_nailong_stare.tres",
	"res://data/relics/res_relic_r21_shadow_clone.tres",
	"res://data/relics/res_relic_r22_big_light.tres",
	"res://data/relics/res_relic_r23_capybara.tres",
	"res://data/relics/res_relic_r24_malou.tres",
	"res://data/relics/res_relic_r25_mambo.tres",
	"res://data/relics/res_relic_r26_opossum.tres",
	"res://data/relics/res_relic_s03_death_defy.tres",
	"res://data/relics/res_relic_s04_hupowang.tres",
	"res://data/relics/res_relic_s05_super_pie.tres",
	"res://data/relics/res_relic_s06_meeting_pull.tres",
	"res://data/relics/res_relic_s10_cyber_dragon.tres",
	"res://data/relics/res_relic_s11_come_here.tres",
	"res://data/relics/res_relic_s12_love_myself.tres",
	"res://data/relics/res_relic_s13_time_almost_up.tres",
	"res://data/relics/res_relic_s14_run_away_bro.tres",
	"res://data/relics/res_relic_s15_nah_id_win.tres",
	"res://data/relics/res_relic_s16_winter_is_coming.tres",
	"res://data/relics/res_relic_s17_daipai.tres",
	"res://data/relics/res_relic_s18_no_such_person.tres",
	"res://data/relics/res_relic_s21_handcuff_link.tres",
	"res://data/relics/res_relic_s22_crazy_thursday.tres",
	"res://data/relics/res_relic_s23_cant_outrun_me.tres",
	"res://data/relics/res_relic_s24_dayun_truck.tres",
	"res://data/relics/res_relic_s25_read_no_reply.tres",
	"res://data/relics/res_relic_s26_gazi_steal_dog.tres",
	"res://data/relics/res_relic_s27_flip_table.tres",
	"res://data/relics/res_relic_s28_xiongda_hold.tres",
	"res://data/relics/res_relic_s29_jiahao_mask.tres",
	"res://data/relics/res_relic_s30_chinese_can_fly.tres",
	"res://data/relics/res_relic_s31_chuying_go.tres",
	"res://data/relics/res_relic_s32_mj_spider_drop.tres",
	"res://data/relics/res_relic_s33_fat_courage.tres",
	"res://data/relics/res_relic_s34_zhouxiaoqi_lookback.tres",
]

## 稀有度抽取权重：0=普通灰 / 1=稀有青蓝 / 2=史诗紫 / 3=传说金。
const _RARITY_WEIGHTS: Array[float] = [52.0, 30.0, 13.0, 5.0]
const _DEFAULT_SLIME_XP: int = 5
const _DEFAULT_WARRIOR_XP: int = 8
const _BOOST_MAX_STACKS: int = 5

## 票据卡大类枚举。
enum CardKind {
	WEAPON = 0,
	RELIC = 1,
	BOOST = 2,
	EVOLUTION = 3,
}

## 传递给 LevelUpScreen 与外部测试的强类型候选卡快照。
class DraftCard extends RefCounted:
	var id: StringName = &""
	var kind: CardKind = CardKind.BOOST
	var rarity: int = 0
	var display_name: String = ""
	var badge_text: String = ""
	var category_label: String = ""
	var description_bbcode: String = ""
	var evolution_preview: String = ""
	var icon: Texture2D = null
	var card_art: Texture2D = null
	var current_level_or_stacks: int = 0
	var next_level_or_stacks: int = 1
	var is_upgrade: bool = false
	var weapon_data: WeaponData = null
	var relic_data: RelicData = null

class _BoostSpec extends RefCounted:
	var id: StringName = &""
	var display_name: String = ""
	var rarity: int = 0
	var max_stacks: int = _BOOST_MAX_STACKS
	var description_bbcode: String = ""
	var evolution_preview: String = ""

## 经验、等级或累计经验球数发生变化时发出。
signal xp_changed(current_exp: int, required_exp: int, level: int, total_exp: int, orbs_collected: int)
## 打开（或连续切入下一级）4 选 1 选卡界面时发出。
signal draft_opened(target_level: int, choices: Array[DraftCard])
## 玩家选中一张票据卡并完成实时属性/武器结算后发出。
signal draft_applied(card: DraftCard)
## 所有排队中的升级均已选卡完毕并解除暂停后发出。
signal draft_closed()
## 武器、遗物或基础强化列表变化时发出（通知 CombatHUD 刷新图标行）。
signal build_changed()
## 选中并获得 R07《热血红围巾》时生成 1.5 秒人物抠图登场特效后发出。
signal r07_pickup_vfx_spawned(vfx: RelicRedScarfVFX)
## 选中任意实拍/梗图遗物或强化卡时生成 1.5 秒主题特效后发出（程序生成图不触发）。
signal meme_pickup_vfx_spawned(card_id: StringName, vfx: Node2D)
## 选中 S23《你跑不过你信吗》后在场内生成极速竞速挑战实体时发出。
signal race_challenge_spawned(race: SkillRaceChallengeEntity)

## 是否自动监听 EventBus.enemy_killed 掉落经验球。
@export var auto_spawn_orbs: bool = true

## 当前局内经验获取倍率（由电子榨菜磁盒 / 磁力扩容 / 绩效奖金等强化提升）。
var xp_gain_multiplier: float = 1.0
## 当前局内金币获取倍率（由局外天赋“绩效奖金”等提升）。
var gold_gain_multiplier: float = 1.0
## 突发事件（如「全员红温潮」）附加的临时经验与金币倍率（常规为 1.0）。
var event_xp_multiplier: float = 1.0
var event_gold_multiplier: float = 1.0
## 狂热时间（Fever Time）提供的临时金币倍率（常规 1.0，Fever 期间 2.0）。
var fever_gold_multiplier: float = 1.0
## 累计获得的总经验值（用于左下角“经验存量”显示）。
var total_xp_earned: int = 0
## 本局累计拾取的翠绿经验球颗数。
var orbs_collected: int = 0
## 本局剩余免费刷新次数。
var rerolls_remaining: int = DEFAULT_REROLLS_PER_RUN
var gold_rerolls_used: int = 0
## 本局剩余永久拉黑（Banish）次数。
var banishes_remaining: int = DEFAULT_BANISHES_PER_RUN
## 每次击杀敌人触发的回复生命值（来自熬夜护心丸 R14）。
var kill_heal_per_enemy: float = 0.0

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _run_state: RunState = null
var _orb_parent: Node = null
var _weapon_pool: Array[WeaponData] = []
var _relic_pool: Array[RelicData] = []
var _use_custom_card_pool: bool = false
var _boost_specs: Array[_BoostSpec] = []
var _fallback_specs: Array[_BoostSpec] = []
var _boost_stacks: Dictionary = {}
var _banished_ids: Dictionary = {}
var _locked_card_id: StringName = &""
var _pending_level_ups: Array[int] = []
var _current_choices: Array[DraftCard] = []
var _pause_handle: int = -1
var _is_draft_open: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _active_r07_vfx: RelicRedScarfVFX = null
var _active_meme_vfx: MemeShowcaseVFX = null
var _active_race_challenge: SkillRaceChallengeEntity = null
var _weapon_pure_r21_miss_streak: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_build_default_boost_specs()
	_connect_event_bus()

func _exit_tree() -> void:
	_disconnect_event_bus()
	_release_pause_if_held()
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx):
		_active_r07_vfx.queue_free()
	_active_r07_vfx = null
	if _active_meme_vfx != null and is_instance_valid(_active_meme_vfx):
		_active_meme_vfx.queue_free()
	_active_meme_vfx = null
	if _active_race_challenge != null and is_instance_valid(_active_race_challenge):
		_active_race_challenge.queue_free()
	_active_race_challenge = null

## 计算从 level 升至 level + 1 所需的经验值（二次+三次加速递增曲线，越到后面越难升级，按 5 取整）：
## Lv.1->35 / Lv.2->70 / Lv.3->130 / Lv.5->315 / Lv.10->1325 / Lv.15->3305 / Lv.20->6520。
static func get_required_xp(level: int) -> int:
	var lv: int = maxi(level, 1)
	var n: int = lv - 1
	var nf: float = float(n)
	if lv <= 12:
		var raw: float = 35.0 + 25.0 * nf + 10.0 * nf * nf + 0.35 * nf * nf * nf
		return int(roundf(raw / 5.0)) * 5
	var extra: float = nf - 11.0
	var raw_late: float = 1985.0 + 130.0 * extra + 6.0 * extra * extra
	return int(roundf(raw_late / 5.0)) * 5

## 绑定主角、武器控制器与单局运行态，注册经验球对象池并加载默认测试牌池。
func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_run_state: RunState,
	p_orb_parent: Node = null,
	load_defaults: bool = true
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_run_state = p_run_state
	_orb_parent = p_orb_parent
	if _weapon_controller != null:
		_weapon_controller.bind_level_up_manager(self)
		if _run_state != null:
			_weapon_controller.bind_run_state(_run_state)
	XPOrb.ensure_pool()
	if load_defaults and _weapon_pool.is_empty() and _relic_pool.is_empty():
		load_default_pools()
	_emit_xp_changed()
	build_changed.emit()

static var _cached_default_weapons: Array[WeaponData] = []
static var _cached_default_relics: Array[RelicData] = []

## 返回静态缓存的全量默认遗物与绝技列表（全会话仅首次读取磁盘一次）。
static func get_default_relics() -> Array[RelicData]:
	if _cached_default_relics.is_empty():
		for path: String in DEFAULT_RELIC_PATHS:
			var res: Resource = ResourceLoader.load(path)
			if res is RelicData:
				_cached_default_relics.append(res as RelicData)
	return _cached_default_relics.duplicate()

## 返回指定年份分池 ID 下的全部技能与遗物列表（空 ID 返回全量默认遗物；基于静态缓存零磁盘开销）。
static func get_relics_for_era(era_id: StringName) -> Array[RelicData]:
	var all_relics: Array[RelicData] = get_default_relics()
	if era_id == &"":
		return all_relics
	var result: Array[RelicData] = []
	for relic: RelicData in all_relics:
		if relic != null and relic.meme_era == era_id:
			result.append(relic)
	return result

## 返回指定地图当前年份分池设置下允许出现的全部技能与遗物列表（基于静态缓存零磁盘开销）。
static func get_allowed_relics_for_stage(stage_id: RunConfig.StageId) -> Array[RelicData]:
	var all_relics: Array[RelicData] = get_default_relics()
	var result: Array[RelicData] = []
	for relic: RelicData in all_relics:
		if RunConfig.is_relic_allowed_for_stage(relic, stage_id):
			result.append(relic)
	return result

## 从 res://data/ 加载默认测试期武器池与遗物池（静态缓存，全会话仅首次读取磁盘一次）。
func load_default_pools() -> void:
	if _cached_default_weapons.is_empty():
		for path: String in DEFAULT_WEAPON_PATHS:
			var res: Resource = ResourceLoader.load(path)
			if res is WeaponData:
				_cached_default_weapons.append(res as WeaponData)
	_weapon_pool = _cached_default_weapons.duplicate()
	_relic_pool = get_default_relics()
	_use_custom_card_pool = false

## 显式注入自定义武器与遗物候选池（便于单元测试或扩展阶段替换；显式注入时跳过地图年份池裁剪）。
func set_card_pools(weapons: Array[WeaponData], relics: Array[RelicData]) -> void:
	_weapon_pool = weapons.duplicate()
	_relic_pool = relics.duplicate()
	_use_custom_card_pool = true

## 返回当前武器候选池副本（供宝箱老虎机与图鉴查询）。
func get_weapon_pool() -> Array[WeaponData]:
	return _weapon_pool.duplicate()

## 返回当前遗物与秘技候选池副本（供宝箱老虎机与黑市查询）。
func get_relic_pool() -> Array[RelicData]:
	return _relic_pool.duplicate()

## 设置内部随机数种子（便于确定性回归测试）。
func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

## 在指定世界坐标生成一颗池化经验球并绑定回收结算回调。
func spawn_xp_orb(world_pos: Vector2, xp_value: int, scatter_velocity: Vector2 = Vector2.ZERO) -> XPOrb:
	return XPOrb.spawn_orb(world_pos, xp_value, _player, _on_orb_collected, scatter_velocity, _orb_parent)

## 结算新增经验值；若超出当前等级阈值则循环扣减并按序压入连续升级队列（不吞余量经验）。
func add_xp(raw_amount: int) -> int:
	if _run_state == null or raw_amount <= 0:
		return 0
	var scaled_amount: int = maxi(int(roundf(float(raw_amount) * xp_gain_multiplier * event_xp_multiplier)), 1)
	_run_state.exp += scaled_amount
	total_xp_earned += scaled_amount

	var required: int = get_required_xp(_run_state.level)
	while _run_state.exp >= required:
		_run_state.exp -= required
		_run_state.level += 1
		_pending_level_ups.append(_run_state.level)
		required = get_required_xp(_run_state.level)

	_emit_xp_changed()
	if not _is_draft_open and not _pending_level_ups.is_empty():
		_open_next_draft()
	return scaled_amount

## 从当前可用武器、遗物与强化池中按稀有度权重无放回抽取 count（默认 4）张不重复候选卡。
func generate_draft_choices(count: int = DRAFT_CHOICE_COUNT) -> Array[DraftCard]:
	var candidates: Array[DraftCard] = []
	var weights: Array[float] = []
	var seen_ids: Dictionary = {}

	var forced_evolutions: Array[DraftCard] = []
	for wpn: WeaponData in _weapon_pool:
		if wpn == null or wpn.id == &"" or wpn.evolved_weapon_data == null:
			continue
		if _weapon_controller == null:
			continue
		var cur_lv_evo: int = _weapon_controller.get_weapon_level(wpn.id)
		var max_lv_evo: int = maxi(wpn.max_level, 1)
		if cur_lv_evo >= max_lv_evo and not _weapon_controller.is_weapon_evolved(wpn.id) and _has_evolution_key_relic(wpn):
			var evo_card: DraftCard = _build_evolution_card(wpn)
			forced_evolutions.append(evo_card)
			seen_ids[evo_card.id] = true

	var owned_auto_skills: int = _count_owned_auto_skills()
	var is_weapon_pure: bool = RunConfig.is_weapon_pure_mode()
	var auto_skill_cap: int = get_effective_auto_skill_slot_cap()
	var locked_candidate: DraftCard = null
	var weapon_candidates: Array[DraftCard] = []
	var weapon_weights: Array[float] = []
	var r21_candidate: DraftCard = null
	var r21_eligible: bool = false

	for wpn: WeaponData in _weapon_pool:
		if wpn == null or wpn.id == &"" or seen_ids.has(wpn.id) or _banished_ids.has(wpn.id):
			continue
		var cur_lv: int = _weapon_controller.get_weapon_level(wpn.id) if _weapon_controller != null else 0
		var max_lv: int = maxi(wpn.max_level, 1)
		var slot_count: int = _weapon_controller.get_weapon_count() if _weapon_controller != null else 0
		if cur_lv >= max_lv:
			continue
		if cur_lv == 0 and slot_count >= WeaponController.MAX_WEAPON_SLOTS:
			continue
		var card: DraftCard = _build_weapon_card(wpn, cur_lv)
		var base_w: float = _weight_for_rarity(card.rarity) * _get_synergy_affinity_mult(wpn.tags)
		if _locked_card_id != &"" and card.id == _locked_card_id:
			locked_candidate = card
			seen_ids[wpn.id] = true
			continue
		var wpn_mult: float = 1.85 if cur_lv > 0 else 1.30
		if is_weapon_pure:
			wpn_mult *= 2.40
		var final_wpn_w: float = base_w * wpn_mult
		weapon_candidates.append(card)
		weapon_weights.append(final_wpn_w)
		candidates.append(card)
		weights.append(final_wpn_w)
		seen_ids[wpn.id] = true

	for relic: RelicData in _relic_pool:
		if relic == null or relic.id == &"" or seen_ids.has(relic.id) or _banished_ids.has(relic.id):
			continue
		if not _use_custom_card_pool and not RunConfig.is_relic_allowed_for_current_stage(relic):
			continue
		var cur_stacks: int = get_relic_stacks(relic.id)
		var max_s: int = get_effective_relic_max_stacks(relic)
		if cur_stacks >= max_s:
			continue
		if cur_stacks == 0 and is_auto_skill_relic_id(relic.id) and owned_auto_skills >= auto_skill_cap:
			continue
		var card: DraftCard = _build_relic_card(relic, cur_stacks)
		var rel_w: float = _weight_for_rarity(card.rarity) * _get_synergy_affinity_mult(relic.tags)
		if cur_stacks == 0 and _weapon_controller != null:
			var evo_boost: float = _get_evolution_key_relic_weight_mult(relic.id)
			rel_w *= evo_boost
		elif cur_stacks > 0 and is_auto_skill_relic_id(relic.id):
			rel_w *= 1.35
		if is_weapon_pure:
			if is_meme_skill_relic_id(relic.id):
				rel_w *= 0.14
			elif WEAPON_PURE_CORE_RELIC_IDS.has(relic.id):
				rel_w *= 2.15
				if relic.id == &"R22":
					rel_w *= 1.35
			else:
				# 压缩非武器无关遗物权重（×0.45）
				rel_w *= 0.45
		if relic.id == &"R21":
			rel_w *= (R21_WEIGHT_BOOST_WEAPON_PURE if is_weapon_pure else R21_WEIGHT_BOOST_NORMAL)
			r21_eligible = true
			r21_candidate = card
		if _locked_card_id != &"" and card.id == _locked_card_id:
			locked_candidate = card
			seen_ids[relic.id] = true
			continue
		candidates.append(card)
		weights.append(rel_w)
		seen_ids[relic.id] = true

	for spec: _BoostSpec in _boost_specs:
		if seen_ids.has(spec.id) or _banished_ids.has(spec.id):
			continue
		var cur_stacks: int = get_boost_stacks(spec.id)
		if cur_stacks >= spec.max_stacks:
			continue
		var card: DraftCard = _build_boost_card(spec, cur_stacks)
		if _locked_card_id != &"" and card.id == _locked_card_id:
			locked_candidate = card
			seen_ids[spec.id] = true
			continue
		candidates.append(card)
		weights.append(_weight_for_rarity(card.rarity) * (1.35 if is_weapon_pure else 1.0))
		seen_ids[spec.id] = true

	var picked: Array[DraftCard] = []
	var target_count: int = maxi(count, 0)
	for evo_c: DraftCard in forced_evolutions:
		if picked.size() < target_count:
			picked.append(evo_c)
	if locked_candidate != null and picked.size() < target_count and not _contains_card_id(picked, locked_candidate.id):
		picked.append(locked_candidate)

	# 纯粹武器模式硬保底 1：强制至少出现 2 张武器/超武卡（只要仍有未满级或未解锁武器）
	if is_weapon_pure and target_count >= WEAPON_PURE_MIN_WEAPON_CARDS:
		var cur_wpn_in_picked: int = 0
		for pc: DraftCard in picked:
			if pc.kind == CardKind.WEAPON or pc.kind == CardKind.EVOLUTION:
				cur_wpn_in_picked += 1
		while cur_wpn_in_picked < WEAPON_PURE_MIN_WEAPON_CARDS and picked.size() < target_count and not weapon_candidates.is_empty():
			var w_idx: int = _pick_weighted_index(weapon_weights)
			var w_card: DraftCard = weapon_candidates[w_idx]
			weapon_candidates.remove_at(w_idx)
			weapon_weights.remove_at(w_idx)
			if _contains_card_id(picked, w_card.id):
				continue
			picked.append(w_card)
			cur_wpn_in_picked += 1
			var main_idx: int = candidates.find(w_card)
			if main_idx >= 0:
				candidates.remove_at(main_idx)
				weights.remove_at(main_idx)

	# 纯粹武器模式硬保底 2：连续 2 次升级未出现 R21 且未满 4 层时，第 3 次强制塞入 1 张 R21
	if is_weapon_pure and r21_eligible and r21_candidate != null and _weapon_pure_r21_miss_streak >= WEAPON_PURE_R21_PITY_MISS_LIMIT:
		if picked.size() < target_count and not _contains_card_id(picked, r21_candidate.id):
			picked.append(r21_candidate)
			var r21_idx: int = candidates.find(r21_candidate)
			if r21_idx >= 0:
				candidates.remove_at(r21_idx)
				weights.remove_at(r21_idx)

	while picked.size() < target_count and not candidates.is_empty():
		var chosen_idx: int = _pick_weighted_index(weights)
		picked.append(candidates[chosen_idx])
		candidates.remove_at(chosen_idx)
		weights.remove_at(chosen_idx)

	# 兜底池：确保即使所有武器/遗物/主强化全部叠满，仍可稳定产出 4 张不重复候选卡
	for fb: _BoostSpec in _fallback_specs:
		if picked.size() >= target_count:
			break
		if _contains_card_id(picked, fb.id):
			continue
		picked.append(_build_boost_card(fb, get_boost_stacks(fb.id)))

	if is_weapon_pure and target_count >= DRAFT_CHOICE_COUNT:
		if _contains_card_id(picked, &"R21"):
			_weapon_pure_r21_miss_streak = 0
		elif r21_eligible:
			_weapon_pure_r21_miss_streak += 1
		else:
			_weapon_pure_r21_miss_streak = 0

	return picked

## 确认选择第 index（0..3）张候选卡并应用真实效果；若仍有排队升级则无缝切入下一轮 4 选 1。
func apply_choice(index: int) -> DraftCard:
	if not _is_draft_open or index < 0 or index >= _current_choices.size():
		return null
	var chosen: DraftCard = _current_choices[index]
	if chosen.id == _locked_card_id:
		_locked_card_id = &""
	_apply_card_effect(chosen)
	draft_applied.emit(chosen)
	_emit_xp_changed()
	build_changed.emit()

	if not _pending_level_ups.is_empty():
		_open_next_draft()
	else:
		_current_choices.clear()
		_is_draft_open = false
		_release_pause_if_held()
		draft_closed.emit()
	return chosen

## 消耗 1 次刷新次数重新生成当前 4 张候选票据卡，成功返回 true。
func get_next_gold_reroll_cost() -> int:
	return GOLD_REROLL_BASE_COST + gold_rerolls_used * GOLD_REROLL_STEP_COST

func can_reroll_draft() -> bool:
	if not _is_draft_open:
		return false
	if rerolls_remaining > 0:
		return true
	return _run_state != null and _run_state.gold >= get_next_gold_reroll_cost()

func reroll_current_draft() -> bool:
	if not _is_draft_open:
		return false
	if rerolls_remaining > 0:
		rerolls_remaining -= 1
	elif _run_state != null and _run_state.gold >= get_next_gold_reroll_cost():
		_run_state.gold -= get_next_gold_reroll_cost()
		gold_rerolls_used += 1
	else:
		return false
	_current_choices = generate_draft_choices(DRAFT_CHOICE_COUNT)
	var target_level: int = _run_state.level if _run_state != null else 1
	draft_opened.emit(target_level, _current_choices)
	return true

func _get_evolution_key_relic_weight_mult(relic_id: StringName) -> float:
	if _weapon_controller == null or relic_id == &"":
		return 1.0
	var best_mult: float = 1.0
	for wpn: WeaponData in _weapon_pool:
		if wpn == null or wpn.evolved_weapon_data == null:
			continue
		var is_primary: bool = (wpn.evolution_key_relic_id == relic_id)
		var is_alt: bool = wpn.evolution_alt_relic_ids.has(relic_id)
		if not is_primary and not is_alt:
			continue
		var lv: int = _weapon_controller.get_weapon_level(wpn.id)
		var key_scale: float = 1.0 if is_primary else 0.78
		if lv >= maxi(wpn.max_level, 1) and not _weapon_controller.is_weapon_evolved(wpn.id):
			best_mult = maxf(best_mult, 4.2 * key_scale)
		elif lv >= 3:
			best_mult = maxf(best_mult, 2.8 * key_scale)
		elif lv >= 1:
			best_mult = maxf(best_mult, 1.6 * key_scale)
	return best_mult

func _has_evolution_key_relic(wpn: WeaponData) -> bool:
	if wpn == null:
		return false
	if wpn.evolution_key_relic_id != &"" and get_relic_stacks(wpn.evolution_key_relic_id) > 0:
		return true
	for alt_id: StringName in wpn.evolution_alt_relic_ids:
		if alt_id != &"" and get_relic_stacks(alt_id) > 0:
			return true
	return false

## 判断遗物 ID 是否属于占槽位的自动释放绝技（S04–S22，排除保命被动 S03、限定腰斩 S15 与竞速挑战 S23）。
static func is_auto_skill_relic_id(relic_id: StringName) -> bool:
	var s: String = String(relic_id)
	if not s.begins_with("S"):
		return false
	return relic_id != &"S03_DEATH_DEFY" and relic_id != &"S15_NAH_ID_WIN" and relic_id != &"S23_CANT_OUTRUN_ME"

## 判断是否属于主动/梗技类卡片（在纯粹武器流中大幅降权，保留武器与纯被动强化主导）。
static func is_meme_skill_relic_id(relic_id: StringName) -> bool:
	var s: String = String(relic_id)
	if not s.begins_with("S"):
		return false
	return relic_id != &"S03_DEATH_DEFY"

## 返回当前模式下允许新学的自动绝技槽位上限。
static func get_effective_auto_skill_slot_cap() -> int:
	return WEAPON_PURE_AUTO_SKILL_SLOTS if RunConfig.is_weapon_pure_mode() else MAX_AUTO_SKILL_SLOTS

## 返回当前模式下指定遗物的有效叠加上限（纯粹武器流下 R21 最高可叠至 4 层）。
static func get_effective_relic_max_stacks(relic: RelicData) -> int:
	if relic == null:
		return 1
	if relic.id == &"R21" and RunConfig.is_weapon_pure_mode():
		return WEAPON_PURE_R21_MAX_STACKS
	return maxi(relic.max_stacks, 1)

func _count_owned_auto_skills() -> int:
	if _run_state == null:
		return 0
	var cnt: int = 0
	for entry: Dictionary in _run_state.relics:
		var r: RelicData = entry.get("data", null) as RelicData
		if r != null and is_auto_skill_relic_id(r.id) and int(entry.get("stacks", 0)) > 0:
			cnt += 1
	return cnt

func _get_synergy_affinity_mult(tags: Array[StringName]) -> float:
	if _run_state == null or tags.is_empty():
		return 1.0
	var syn: Dictionary = _run_state.active_synergies
	if syn.is_empty():
		return 1.0
	for t: StringName in tags:
		if (t == &"martial" or t == &"crit") and int(syn.get(SynergyManager.SYNERGY_CRIT_BLADE, 0)) > 0:
			return 1.28
		if (t == &"rapid" or t == &"lightning") and int(syn.get(SynergyManager.SYNERGY_THUNDER_BARRAGE, 0)) > 0:
			return 1.28
		if (t == &"summon" or t == &"meme" or t == &"sustain") and int(syn.get(SynergyManager.SYNERGY_MEME_SUSTAIN, 0)) > 0:
			return 1.28
		if (t == &"control" or t == &"timestop" or t == &"pull" or t == &"taunt") and int(syn.get(SynergyManager.SYNERGY_CONTROL_SLACKER, 0)) > 0:
			return 1.28
	return 1.0

## 查询当前第 index 张候选卡是否允许被本局拉黑（Banish）。
func can_banish_choice(index: int) -> bool:
	if not _is_draft_open or banishes_remaining <= 0 or index < 0 or index >= _current_choices.size():
		return false
	var card: DraftCard = _current_choices[index]
	if card == null or card.kind == CardKind.EVOLUTION:
		return false
	if String(card.id).begins_with("fb_"):
		return false
	return true

## 消耗 1 次拉黑次数将第 index 张候选卡移出本局牌池，并原地补抽 1 张不重复新卡。
func banish_choice(index: int) -> bool:
	if not can_banish_choice(index):
		return false
	var removed: DraftCard = _current_choices[index]
	_banished_ids[removed.id] = true
	if _locked_card_id == removed.id:
		_locked_card_id = &""
	banishes_remaining -= 1

	var existing_ids: Dictionary = {}
	for i: int in range(_current_choices.size()):
		if i != index and _current_choices[i] != null:
			existing_ids[_current_choices[i].id] = true
	var fresh_pool: Array[DraftCard] = generate_draft_choices(DRAFT_CHOICE_COUNT + 4)
	var replacement: DraftCard = null
	for cand: DraftCard in fresh_pool:
		if cand != null and not existing_ids.has(cand.id) and cand.id != removed.id:
			replacement = cand
			break
	if replacement != null:
		_current_choices[index] = replacement
	else:
		_current_choices = generate_draft_choices(DRAFT_CHOICE_COUNT)
	var target_level: int = _run_state.level if _run_state != null else 1
	draft_opened.emit(target_level, _current_choices.duplicate())
	return true

## 切换锁定第 index 张候选卡（锁定后该卡会在下一次刷新或升级时必出），返回最新锁定状态。
func toggle_lock_choice(index: int) -> bool:
	if not _is_draft_open or index < 0 or index >= _current_choices.size():
		return false
	var card: DraftCard = _current_choices[index]
	if card == null or card.kind == CardKind.EVOLUTION:
		return false
	if _locked_card_id == card.id:
		_locked_card_id = &""
		return false
	_locked_card_id = card.id
	return true

func get_locked_card_id() -> StringName:
	return _locked_card_id

func is_card_banished(card_id: StringName) -> bool:
	return _banished_ids.has(card_id)

func get_banished_count() -> int:
	return _banished_ids.size()

func get_owned_auto_skill_count() -> int:
	return _count_owned_auto_skills()

## 查询纯粹武器模式下 R21 连续未出现的保底计数（满 2 次则下一次必出）。
func get_weapon_pure_r21_miss_streak() -> int:
	return _weapon_pure_r21_miss_streak

## 强制激活场上全部活跃经验球高速飞向主角，返回被磁吸的数量。
func magnetize_all_orbs() -> int:
	var count: int = 0
	var containers: Array[Node] = []
	if _orb_parent != null and is_instance_valid(_orb_parent):
		containers.append(_orb_parent)
	var pool_container: Node = PoolManager.get_node_or_null("Pool_%s" % String(XPOrb.POOL_KEY))
	if pool_container != null and not containers.has(pool_container):
		containers.append(pool_container)
	for box: Node in containers:
		for child: Node in box.get_children():
			if child is XPOrb and (child as CanvasItem).visible:
				(child as XPOrb).force_magnetize()
				count += 1
	return count

## 当前是否正处于 4 选 1 升级选卡冻结状态。
func is_draft_open() -> bool:
	return _is_draft_open

## 返回尚未弹出的排队升级次数（不含当前正在展示的这一轮）。
func get_pending_level_up_count() -> int:
	return _pending_level_ups.size()

## 返回当前正在展示的候选票据卡数组副本。
func get_current_choices() -> Array[DraftCard]:
	return _current_choices.duplicate()

## 查询指定遗物当前在 RunState.relics 中的叠加层数。
func get_relic_stacks(relic_id: StringName) -> int:
	if _run_state == null:
		return 0
	for entry: Dictionary in _run_state.relics:
		var data_var: Variant = entry.get("data", null)
		if data_var is RelicData and (data_var as RelicData).id == relic_id:
			return int(entry.get("stacks", 0))
	return 0

## 按遗物/秘技 ID 直接赋予一层并触发实时效果（供升级直选或测试调用，返回新层数；已达 max_stacks 上限时不再重复触发）。
func grant_relic_by_id(relic_id: StringName) -> int:
	for relic: RelicData in _relic_pool:
		if relic != null and relic.id == relic_id:
			var cur_stacks: int = get_relic_stacks(relic.id)
			var max_s: int = get_effective_relic_max_stacks(relic)
			if cur_stacks >= max_s:
				return cur_stacks
			var stacks: int = _add_relic_to_run_state(relic)
			_apply_relic_stat_effect(relic.id)
			build_changed.emit()
			return stacks
	return 0

## 查询指定基础强化卡当前叠加层数。
func get_boost_stacks(boost_id: StringName) -> int:
	return int(_boost_stacks.get(boost_id, 0))

## 返回供 CombatHUD 顶排渲染的遗物与强化合并只读条目列表（保持 RunState.relics 严格对齐附录 A.2）。
func get_hud_passive_entries() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if _run_state != null:
		for entry: Dictionary in _run_state.relics:
			var data_var: Variant = entry.get("data", null)
			if data_var is RelicData:
				var r: RelicData = data_var as RelicData
				items.append({
					"id": r.id,
					"title": r.display_name if not r.display_name.is_empty() else String(r.id),
					"rarity": r.rarity,
					"stacks": int(entry.get("stacks", 1)),
					"icon": PlaceholderArt.resolve_item_icon(r.id, r.rarity, r.icon),
				})
	for key_var: Variant in _boost_stacks.keys():
		var bid: StringName = StringName(key_var)
		var stacks: int = int(_boost_stacks[key_var])
		if stacks <= 0:
			continue
		var rarity: int = _find_boost_rarity(bid)
		items.append({
			"id": bid,
			"rarity": rarity,
			"stacks": stacks,
			"icon": PlaceholderArt.resolve_item_icon(bid, rarity, null),
		})
	return items

## 立即中止当前选卡流程与待选升级队列并安全释放 TimeManager 暂停句柄（用于阵亡/通关结算前清理，防止暂停泄漏）。
func cancel_draft() -> void:
	var was_open: bool = _is_draft_open
	_pending_level_ups.clear()
	_current_choices.clear()
	_is_draft_open = false
	_release_pause_if_held()
	if was_open:
		draft_closed.emit()

## 重置本局经验累计、强化叠加、升级队列与暂停句柄，并回收全部经验球。
func reset() -> void:
	_pending_level_ups.clear()
	_current_choices.clear()
	_is_draft_open = false
	_release_pause_if_held()
	_boost_stacks.clear()
	_banished_ids.clear()
	_locked_card_id = &""
	_weapon_pure_r21_miss_streak = 0
	xp_gain_multiplier = 1.0
	gold_gain_multiplier = 1.0
	event_xp_multiplier = 1.0
	event_gold_multiplier = 1.0
	fever_gold_multiplier = 1.0
	total_xp_earned = 0
	orbs_collected = 0
	rerolls_remaining = DEFAULT_REROLLS_PER_RUN
	gold_rerolls_used = 0
	banishes_remaining = DEFAULT_BANISHES_PER_RUN
	kill_heal_per_enemy = 0.0
	if _run_state != null:
		_run_state.elapsed_sec = 0.0
		_run_state.level = 1
		_run_state.exp = 0
		_run_state.gold = 0
		_run_state.relics.clear()
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx):
		_active_r07_vfx.queue_free()
	_active_r07_vfx = null
	if _active_meme_vfx != null and is_instance_valid(_active_meme_vfx):
		_active_meme_vfx.queue_free()
	_active_meme_vfx = null
	if _active_race_challenge != null and is_instance_valid(_active_race_challenge):
		_active_race_challenge.queue_free()
	_active_race_challenge = null
	PoolManager.release_all(XPOrb.POOL_KEY)
	_emit_xp_changed()
	build_changed.emit()

func _open_next_draft() -> void:
	if _pending_level_ups.is_empty():
		return
	var target_level: int = int(_pending_level_ups.pop_front())
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)
	if _player != null and is_instance_valid(_player) and is_inside_tree():
		VFXManager.spawn_level_up_pillar(_player.global_position)
	_is_draft_open = true
	_current_choices = generate_draft_choices(DRAFT_CHOICE_COUNT)
	draft_opened.emit(target_level, _current_choices.duplicate())

func _release_pause_if_held() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

func _on_orb_collected(xp_amount: int) -> void:
	orbs_collected += 1
	add_xp(xp_amount)

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, world_pos: Vector2) -> void:
	if _player != null and is_instance_valid(_player) and kill_heal_per_enemy > 0.0:
		_player.heal(kill_heal_per_enemy)
	if not auto_spawn_orbs or _player == null or not is_instance_valid(_player):
		return
	var drop_xp: int = _resolve_enemy_xp(enemy)
	var base_gold: int = 2 if enemy is EnemyKeyboardWarrior else 1
	var drop_gold: int = maxi(int(roundf(float(base_gold) * maxf(gold_gain_multiplier * event_gold_multiplier * fever_gold_multiplier, 0.1))), 1)
	if _run_state != null:
		_run_state.gold += drop_gold
	var scatter_angle: float = _rng.randf_range(0.0, TAU)
	var scatter_speed: float = _rng.randf_range(55.0, 125.0)
	spawn_xp_orb(world_pos, drop_xp, Vector2.from_angle(scatter_angle) * scatter_speed)

func _resolve_enemy_xp(enemy: Node2D) -> int:
	var base_xp: int = _DEFAULT_SLIME_XP
	var mult: float = 1.0
	if enemy is EnemyBase:
		var eb: EnemyBase = enemy as EnemyBase
		mult = maxf(eb.exp_reward_multiplier, 0.1)
		if eb.enemy_data != null and eb.enemy_data.exp_value >= _DEFAULT_SLIME_XP:
			base_xp = eb.enemy_data.exp_value
		elif enemy is EnemyKeyboardWarrior:
			base_xp = _DEFAULT_WARRIOR_XP
	elif enemy is EnemyKeyboardWarrior:
		base_xp = _DEFAULT_WARRIOR_XP
	return maxi(int(roundf(float(base_xp) * mult)), 1)

func _apply_card_effect(card: DraftCard) -> void:
	match card.kind:
		CardKind.WEAPON:
			if _weapon_controller != null and card.weapon_data != null:
				_weapon_controller.upgrade_or_add_weapon(card.weapon_data)
			if RunConfig.is_weapon_pure_mode():
				_apply_weapon_pure_upgrade_sustain()
		CardKind.RELIC:
			if card.relic_data != null:
				_add_relic_to_run_state(card.relic_data)
				_apply_relic_stat_effect(card.relic_data.id)
		CardKind.BOOST:
			var next_stacks: int = get_boost_stacks(card.id) + 1
			_boost_stacks[card.id] = next_stacks
			_apply_boost_stat_effect(card.id)
		CardKind.EVOLUTION:
			if _weapon_controller != null and card.weapon_data != null and card.weapon_data.evolved_weapon_data != null:
				_weapon_controller.evolve_weapon(card.weapon_data.id, card.weapon_data.evolved_weapon_data)
			if RunConfig.is_weapon_pure_mode():
				_apply_weapon_pure_upgrade_sustain()

## 纯粹武器模式生存补偿：每次武器升阶/进化立即回复 12% 最大生命并清除周围 140px 普通敌方弹幕。
func _apply_weapon_pure_upgrade_sustain() -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	_player.heal(_player.max_hp * WEAPON_PURE_UPGRADE_HEAL_RATIO)
	if is_inside_tree():
		var origin: Vector2 = _player.global_position
		var r_sq: float = WEAPON_PURE_UPGRADE_CLEAR_RADIUS_PX * WEAPON_PURE_UPGRADE_CLEAR_RADIUS_PX
		for h_node: Node in get_tree().get_nodes_in_group(HazardBase.HAZARD_GROUP):
			if h_node is HazardBase and is_instance_valid(h_node):
				var hz: HazardBase = h_node as HazardBase
				if hz.is_boss or hz.is_contact_hazard or not hz.visible:
					continue
				if hz.global_position.distance_squared_to(origin) <= r_sq:
					if not PoolManager.release_node(hz):
						hz.queue_free()
		VFXManager.spawn_aura_pulse(origin, WEAPON_PURE_UPGRADE_CLEAR_RADIUS_PX, Color(0.28, 0.98, 0.64, 0.92), Color(1.0, 0.88, 0.30, 0.86), 0.36)

func _add_relic_to_run_state(relic: RelicData) -> int:
	if relic != null:
		SaveManager.record_discovered_relic(relic.id, true)
	if _run_state == null:
		return 1
	var max_s: int = get_effective_relic_max_stacks(relic)
	for entry: Dictionary in _run_state.relics:
		var data_var: Variant = entry.get("data", null)
		if data_var is RelicData and (data_var as RelicData).id == relic.id:
			var updated: int = mini(int(entry.get("stacks", 1)) + 1, max_s)
			entry["stacks"] = updated
			return updated
	_run_state.relics.append({
		"data": relic,
		"stacks": 1,
	})
	return 1

func _apply_relic_stat_effect(relic_id: StringName) -> void:
	match relic_id:
		&"R07":
			if _player != null:
				_player.add_crit_chance_bonus(0.12)
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.08)
			spawn_r07_pickup_vfx(maxi(get_relic_stacks(&"R07"), 1))
		&"R01":
			if _weapon_controller != null:
				_weapon_controller.add_cooldown_reduction_ratio(0.08)
			if _player != null:
				_player.add_dash_cooldown_reduction_ratio(0.07)
		&"R02":
			if _weapon_controller != null:
				_weapon_controller.add_cooldown_reduction_ratio(0.12)
				_weapon_controller.add_damage_multiplier_bonus(0.08)
		&"R03":
			if _player != null:
				_player.add_crit_chance_bonus(0.10)
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.08)
		&"R04":
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.10)
			if _player != null:
				_player.add_move_speed_delta(15.0)
		&"R08":
			if _player != null:
				_player.add_pickup_radius_bonus(45.0)
			xp_gain_multiplier += 0.20
		&"R14":
			if _player != null:
				_player.add_max_hp(30.0, 30.0)
			kill_heal_per_enemy += 2.0
			_sync_hidden_relic_fusions()
		&"R15":
			if _player != null:
				_player.add_dash_cooldown_reduction_ratio(0.12)
				_player.add_move_speed_delta(20.0)
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.07)
		&"R16":
			xp_gain_multiplier += 0.20
			if _player != null:
				_player.add_pickup_radius_bonus(35.0)
			if _weapon_controller != null:
				_weapon_controller.add_cooldown_reduction_ratio(0.05)
		&"R17":
			if _player != null:
				_player.add_max_hp(20.0, 20.0)
				_player.add_pickup_radius_bonus(40.0)
			kill_heal_per_enemy += 1.0
		&"R18":
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.12)
			if _player != null:
				_player.add_crit_chance_bonus(0.09)
				_player.add_max_hp(-10.0, 0.0)
		&"R19":
			if _player != null:
				_player.add_crit_chance_bonus(0.08)
				_player.add_move_speed_delta(12.0)
			if _weapon_controller != null:
				_weapon_controller.set_grin_cat_stacks(get_relic_stacks(&"R19"))
		&"R20":
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.08)
				_weapon_controller.add_cooldown_reduction_ratio(0.06)
			if _player != null:
				_player.add_max_hp(12.0, 12.0)
				_player.add_move_speed_delta(10.0)
		&"R21":
			if _weapon_controller != null:
				_weapon_controller.add_bonus_projectile_count(1)
		&"R22":
			if _weapon_controller != null:
				_weapon_controller.add_projectile_size_bonus(0.25)
		&"R23":
			if _player != null:
				_player.add_max_hp(22.0, 22.0)
				_player.add_pickup_radius_bonus(15.0)
			kill_heal_per_enemy += 0.8
		&"R24":
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.10)
			if _player != null:
				_player.add_dash_cooldown_reduction_ratio(0.10)
			gold_gain_multiplier += 0.18
		&"R25":
			if _player != null:
				_player.add_move_speed_delta(22.0)
				_player.add_pickup_radius_bonus(35.0)
			if _weapon_controller != null:
				_weapon_controller.add_cooldown_reduction_ratio(0.07)
		&"R26":
			if _player != null:
				_player.add_crit_chance_bonus(0.07)
			xp_gain_multiplier += 0.12
			gold_gain_multiplier += 0.15
			if _weapon_controller != null:
				_weapon_controller.add_projectile_size_bonus(0.08)
		&"S03_DEATH_DEFY":
			if _player != null:
				_player.set_death_defy_level(get_relic_stacks(&"S03_DEATH_DEFY"))
			_sync_hidden_relic_fusions()
		&"S04_HUPOWANG":
			if _weapon_controller != null:
				_weapon_controller.set_hupowang_level(get_relic_stacks(&"S04_HUPOWANG"))
		&"S05_SUPER_PIE":
			if _weapon_controller != null:
				_weapon_controller.set_super_pie_level(get_relic_stacks(&"S05_SUPER_PIE"))
		&"S06_MEETING_PULL":
			if _weapon_controller != null:
				_weapon_controller.set_meeting_pull_level(get_relic_stacks(&"S06_MEETING_PULL"))
		&"S10_DRAGON_DANMAKU_CARP":
			if _weapon_controller != null:
				_weapon_controller.set_cyber_dragon_level(get_relic_stacks(&"S10_DRAGON_DANMAKU_CARP"))
		&"S11_COME_HERE":
			if _weapon_controller != null:
				_weapon_controller.set_come_here_level(get_relic_stacks(&"S11_COME_HERE"))
		&"S12_LOVE_MYSELF":
			if _weapon_controller != null:
				_weapon_controller.set_love_myself_level(get_relic_stacks(&"S12_LOVE_MYSELF"))
		&"S13_TIME_ALMOST_UP":
			if _weapon_controller != null:
				_weapon_controller.set_time_stop_level(get_relic_stacks(&"S13_TIME_ALMOST_UP"))
		&"S14_RUN_AWAY_BRO":
			if _weapon_controller != null:
				_weapon_controller.set_run_away_level(get_relic_stacks(&"S14_RUN_AWAY_BRO"))
		&"S15_NAH_ID_WIN":
			if _player != null:
				_player.activate_nah_id_win_split()
				_player.add_crit_chance_bonus(0.12)
				_player.add_move_speed_delta(_player.move_speed * 0.12)
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.18)
		&"S16_WINTER_IS_COMING":
			if _weapon_controller != null:
				_weapon_controller.set_winter_domain_level(get_relic_stacks(&"S16_WINTER_IS_COMING"))
		&"S17_DAIPAI":
			if _weapon_controller != null:
				_weapon_controller.set_daipai_level(get_relic_stacks(&"S17_DAIPAI"))
		&"S18_NO_SUCH_PERSON":
			if _weapon_controller != null:
				_weapon_controller.set_no_such_person_level(get_relic_stacks(&"S18_NO_SUCH_PERSON"))
		&"S21_HANDCUFF_LINK":
			if _weapon_controller != null:
				_weapon_controller.set_handcuff_link_level(get_relic_stacks(&"S21_HANDCUFF_LINK"))
		&"S22_CRAZY_THURSDAY":
			if _weapon_controller != null:
				_weapon_controller.set_crazy_thursday_level(get_relic_stacks(&"S22_CRAZY_THURSDAY"))
		&"S23_CANT_OUTRUN_ME":
			spawn_race_challenge()
		&"S24_DAYUN_TRUCK":
			if _weapon_controller != null:
				_weapon_controller.set_dayun_truck_level(get_relic_stacks(&"S24_DAYUN_TRUCK"))
		&"S25_READ_NO_REPLY":
			if _weapon_controller != null:
				_weapon_controller.set_ding_chain_level(get_relic_stacks(&"S25_READ_NO_REPLY"))
		&"S26_GAZI_STEAL_DOG":
			if _weapon_controller != null:
				_weapon_controller.set_gazi_level(get_relic_stacks(&"S26_GAZI_STEAL_DOG"))
		&"S27_FLIP_TABLE":
			if _weapon_controller != null:
				_weapon_controller.set_flip_table_level(get_relic_stacks(&"S27_FLIP_TABLE"))
		&"S28_XIONGDA_HOLD":
			if _weapon_controller != null:
				_weapon_controller.set_xiongda_level(get_relic_stacks(&"S28_XIONGDA_HOLD"))
		&"S29_JIAHAO_MASK":
			if _weapon_controller != null:
				_weapon_controller.set_jiahao_level(get_relic_stacks(&"S29_JIAHAO_MASK"))
		&"S30_CHINESE_CAN_FLY":
			if _weapon_controller != null:
				_weapon_controller.set_chinese_can_fly_level(get_relic_stacks(&"S30_CHINESE_CAN_FLY"))
		&"S31_CHUYING_GO":
			if _weapon_controller != null:
				_weapon_controller.set_chuying_level(get_relic_stacks(&"S31_CHUYING_GO"))
		&"S32_MJ_SPIDER_DROP":
			if _weapon_controller != null:
				_weapon_controller.set_mj_spider_level(get_relic_stacks(&"S32_MJ_SPIDER_DROP"))
		&"S33_FAT_COURAGE":
			if _weapon_controller != null:
				_weapon_controller.set_fat_courage_level(get_relic_stacks(&"S33_FAT_COURAGE"))
		&"S34_ZHOUXIAOQI_LOOKBACK":
			if _weapon_controller != null:
				_weapon_controller.set_zhouxiaoqi_level(get_relic_stacks(&"S34_ZHOUXIAOQI_LOOKBACK"))
	# 全部实拍/梗图被动遗物与保命秘技（排除 R07 独立节点、程序生成图 R08 及发动期自带特效的 S06/S22）在选中时立即弹出 1.5s 主题特效
	if relic_id != &"R07" and relic_id != &"S06_MEETING_PULL" and relic_id != &"S22_CRAZY_THURSDAY":
		if MemeShowcaseVFX.has_showcase_for(relic_id):
			spawn_meme_pickup_vfx(relic_id, maxi(get_relic_stacks(relic_id), 1))

## 返回当前活跃的 R07 选卡人物抠图特效节点（若已结束返回 null）。
func get_active_r07_vfx() -> RelicRedScarfVFX:
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx) and not _active_r07_vfx.is_finished():
		return _active_r07_vfx
	return null

## 返回当前活跃的选卡梗图特效节点（包含 R07 独立抠图特效或通用 MemeShowcaseVFX）。
func get_active_meme_vfx() -> Node2D:
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx) and not _active_r07_vfx.is_finished():
		return _active_r07_vfx
	if _active_meme_vfx != null and is_instance_valid(_active_meme_vfx) and not _active_meme_vfx.is_finished():
		return _active_meme_vfx
	return null

## 返回当前正在进行的 S23《你跑不过你信吗》竞速挑战实体（未激活或已释放时为 null）。
func get_active_race_challenge() -> SkillRaceChallengeEntity:
	if _active_race_challenge != null and is_instance_valid(_active_race_challenge):
		return _active_race_challenge
	return null

## 在场内生成一场 S23《你跑不过你信吗》极速竞速挑战（支持单元测试传入指定终点坐标）。
func spawn_race_challenge(
	finish_override: Vector2 = Vector2.ZERO,
	use_finish_override: bool = false
) -> SkillRaceChallengeEntity:
	if _player == null or not is_instance_valid(_player):
		return null
	if _active_race_challenge != null and is_instance_valid(_active_race_challenge):
		_active_race_challenge.queue_free()
		_active_race_challenge = null
	var race: SkillRaceChallengeEntity = SkillRaceChallengeEntity.new()
	race.name = "SkillRaceChallengeEntity"
	race.configure(_player, 1400.0, finish_override, use_finish_override)
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(race)
	_active_race_challenge = race
	race_challenge_spawned.emit(race)
	return race

## 永久增加本局全局攻击力百分比倍率（供买瓜突发事件切完 5 西瓜等奖励调用，delta_ratio = 0.10 表示 +10%）。
func grant_permanent_damage_bonus(delta_ratio: float) -> void:
	if _weapon_controller != null and delta_ratio != 0.0:
		_weapon_controller.add_damage_multiplier_bonus(delta_ratio)
		build_changed.emit()

## 选中获得 R07《热血红围巾》时，在主角身旁生成持续 1.5 秒的人物抠图特效。
func spawn_r07_pickup_vfx(stacks: int = 1) -> RelicRedScarfVFX:
	if _player == null or not is_instance_valid(_player):
		return null
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx):
		_active_r07_vfx.queue_free()
		_active_r07_vfx = null
	if _active_meme_vfx != null and is_instance_valid(_active_meme_vfx):
		_active_meme_vfx.queue_free()
		_active_meme_vfx = null
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	var vfx: RelicRedScarfVFX = RelicRedScarfVFX.new()
	vfx.configure(_player, _player.global_position, maxi(stacks, 1))
	host.add_child(vfx)
	_active_r07_vfx = vfx
	r07_pickup_vfx_spawned.emit(vfx)
	meme_pickup_vfx_spawned.emit(&"R07", vfx)
	return vfx

## 选中任意非生成图的梗图遗物/强化卡时，在主角身旁生成持续 1.5 秒的主题化梗图/抠图特效。
func spawn_meme_pickup_vfx(card_id: StringName, stacks: int = 1) -> MemeShowcaseVFX:
	if _player == null or not is_instance_valid(_player):
		return null
	if not MemeShowcaseVFX.has_showcase_for(card_id):
		return null
	if _active_r07_vfx != null and is_instance_valid(_active_r07_vfx):
		_active_r07_vfx.queue_free()
		_active_r07_vfx = null
	if _active_meme_vfx != null and is_instance_valid(_active_meme_vfx):
		_active_meme_vfx.queue_free()
		_active_meme_vfx = null
	var vfx: MemeShowcaseVFX = MemeShowcaseVFX.new()
	if not vfx.configure(card_id, _player, _player.global_position, maxi(stacks, 1), true, true):
		vfx.free()
		return null
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(vfx)
	_active_meme_vfx = vfx
	meme_pickup_vfx_spawned.emit(card_id, vfx)
	return vfx

## 检查并同步隐藏双遗物融合效果（如 S03 名刀司命 + R14 熬夜护心丸 -> 《复活甲 · 彻底疯狂》）。
func _sync_hidden_relic_fusions() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var unlocked: bool = get_relic_stacks(&"S03_DEATH_DEFY") > 0 and get_relic_stacks(&"R14") > 0
	var newly_unlocked: bool = unlocked and not _player.has_revive_armor_fusion
	_player.has_revive_armor_fusion = unlocked
	if newly_unlocked and is_inside_tree():
		VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -64.0), "隐藏融合: 复活甲·彻底疯狂!", Color(1.0, 0.88, 0.24, 1.0), 30)
		AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)

func _apply_boost_stat_effect(boost_id: StringName) -> void:
	match boost_id:
		&"boost_power", &"fb_power":
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.10)
		&"boost_charge", &"fb_charge":
			if _player != null:
				_player.add_dash_cooldown_reduction_ratio(0.08)
			if _weapon_controller != null:
				_weapon_controller.add_cooldown_reduction_ratio(0.05)
		&"boost_magnet", &"fb_magnet":
			if _player != null:
				_player.add_pickup_radius_bonus(35.0)
			xp_gain_multiplier += 0.12
		&"boost_overclock":
			if _player != null:
				_player.add_crit_chance_bonus(0.07)
				_player.add_max_hp(-10.0, 0.0)
			if _weapon_controller != null:
				_weapon_controller.add_damage_multiplier_bonus(0.10)
		&"fb_vitality":
			if _player != null:
				_player.add_max_hp(15.0, 15.0)
	if MemeShowcaseVFX.has_showcase_for(boost_id):
		spawn_meme_pickup_vfx(boost_id, maxi(get_boost_stacks(boost_id), 1))

func _build_evolution_card(base_wpn: WeaponData) -> DraftCard:
	var evo: WeaponData = base_wpn.evolved_weapon_data
	var card: DraftCard = DraftCard.new()
	card.id = evo.id
	card.kind = CardKind.EVOLUTION
	card.rarity = 3
	card.display_name = evo.display_name if not evo.display_name.is_empty() else String(evo.id)
	card.badge_text = "★ 超进化"
	card.category_label = "超进化"
	card.description_bbcode = evo.description_bbcode
	card.evolution_preview = evo.evolution_preview
	card.current_level_or_stacks = base_wpn.max_level
	card.next_level_or_stacks = evo.max_level
	card.is_upgrade = true
	card.weapon_data = base_wpn
	card.icon = PlaceholderArt.resolve_item_icon(evo.id, 3, evo.icon)
	card.card_art = PlaceholderArt.resolve_card_art(evo.id, 3, evo.card_art, evo.icon)
	return card

func _build_weapon_card(wpn: WeaponData, current_level: int) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	var next_level: int = current_level + 1
	card.id = wpn.id
	card.kind = CardKind.WEAPON
	card.rarity = 2 if next_level >= wpn.max_level else 1
	card.display_name = wpn.display_name if not wpn.display_name.is_empty() else String(wpn.id)
	card.is_upgrade = current_level > 0
	card.current_level_or_stacks = current_level
	card.next_level_or_stacks = next_level
	card.badge_text = "Lv.%d → Lv.%d" % [current_level, next_level] if card.is_upgrade else "Lv.1"
	card.category_label = "武器"
	if card.is_upgrade:
		var prev_dmg: int = int(roundf(wpn.base_damage * WeaponController.get_weapon_damage_multiplier(current_level)))
		var next_dmg: int = int(roundf(wpn.base_damage * WeaponController.get_weapon_damage_multiplier(next_level)))
		var prev_cd: float = wpn.base_cooldown * WeaponController.get_weapon_cooldown_multiplier(current_level)
		var next_cd: float = wpn.base_cooldown * WeaponController.get_weapon_cooldown_multiplier(next_level)
		var base_desc: String = wpn.description_bbcode
		var delta_line: String = "\n• 伤害：%d → [color=#4dff88]%d[/color]\n• 冷却：%.2fs → [color=#4dff88]%.2fs[/color]" % [prev_dmg, next_dmg, prev_cd, next_cd]
		card.description_bbcode = base_desc + delta_line
	else:
		card.description_bbcode = wpn.description_bbcode if not wpn.description_bbcode.is_empty() else "解锁新武器参与自动循环攻击。"
	card.evolution_preview = wpn.evolution_preview if not wpn.evolution_preview.is_empty() else "升至满级 Lv.%d 解锁高阶质变形态。" % wpn.max_level
	card.icon = PlaceholderArt.resolve_item_icon(wpn.id, card.rarity, wpn.icon)
	card.card_art = PlaceholderArt.resolve_card_art(wpn.id, card.rarity, wpn.card_art, wpn.icon)
	card.weapon_data = wpn
	return card

func _build_relic_card(relic: RelicData, current_stacks: int) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	card.id = relic.id
	card.kind = CardKind.RELIC
	card.rarity = clampi(relic.rarity, 0, 3)
	card.display_name = relic.display_name if not relic.display_name.is_empty() else String(relic.id)
	card.is_upgrade = current_stacks > 0
	card.current_level_or_stacks = current_stacks
	card.next_level_or_stacks = current_stacks + 1
	if relic.id == &"S03_DEATH_DEFY":
		card.badge_text = "×%d (Lv.%d)" % [current_stacks, current_stacks + 1]
		card.category_label = "保命秘技"
	elif relic.id == &"S15_NAH_ID_WIN":
		card.badge_text = "×1 (限选1次)"
		card.category_label = "限定梗技"
	elif relic.id == &"S23_CANT_OUTRUN_ME":
		card.badge_text = "×%d (竞速)" % current_stacks
		card.category_label = "竞速梗技"
	elif relic.id == &"S24_DAYUN_TRUCK" or relic.id == &"S25_READ_NO_REPLY":
		card.badge_text = "×%d (Lv.%d)" % [current_stacks, current_stacks + 1]
		card.category_label = "自动绝技"
	elif relic.id == &"S04_HUPOWANG" or relic.id == &"S05_SUPER_PIE" or relic.id == &"S06_MEETING_PULL" or relic.id == &"S11_COME_HERE" or relic.id == &"S12_LOVE_MYSELF" or relic.id == &"S13_TIME_ALMOST_UP" or relic.id == &"S14_RUN_AWAY_BRO" or relic.id == &"S16_WINTER_IS_COMING" or relic.id == &"S17_DAIPAI" or relic.id == &"S18_NO_SUCH_PERSON" or relic.id == &"S21_HANDCUFF_LINK" or relic.id == &"S22_CRAZY_THURSDAY" or relic.id == &"S26_GAZI_STEAL_DOG" or relic.id == &"S27_FLIP_TABLE" or relic.id == &"S28_XIONGDA_HOLD" or relic.id == &"S29_JIAHAO_MASK" or relic.id == &"S30_CHINESE_CAN_FLY" or relic.id == &"S31_CHUYING_GO" or relic.id == &"S32_MJ_SPIDER_DROP" or relic.id == &"S33_FAT_COURAGE" or relic.id == &"S34_ZHOUXIAOQI_LOOKBACK":
		card.badge_text = "×%d (Lv.%d)" % [current_stacks, current_stacks + 1]
		card.category_label = "梗图绝技"
	elif relic.id == &"S10_DRAGON_DANMAKU_CARP":
		card.badge_text = "×%d (Lv.%d)" % [current_stacks, current_stacks + 1]
		card.category_label = "炫酷绝技"
	else:
		card.badge_text = "×%d" % current_stacks
		card.category_label = "遗物"
	var desc_txt: String = relic.description_bbcode if not relic.description_bbcode.is_empty() else "获得一件可叠加遗物效果。"
	if current_stacks > 0 and relic.id == &"S24_DAYUN_TRUCK":
		var next_lv_s24: int = current_stacks + 1
		var prev_w: int = int(roundf(AutoSkillDirector.get_truck_half_width(current_stacks) * 2.0))
		var next_w: int = int(roundf(AutoSkillDirector.get_truck_half_width(next_lv_s24) * 2.0))
		desc_txt += "\n• 车宽：%dpx → [color=#4dff88]%dpx[/color]" % [prev_w, next_w]
	elif current_stacks > 0 and relic.id == &"S25_READ_NO_REPLY":
		var next_lv_s25: int = current_stacks + 1
		var prev_b: int = AutoSkillDirector.get_ding_chain_bounce_count(current_stacks, false)
		var next_b: int = AutoSkillDirector.get_ding_chain_bounce_count(next_lv_s25, next_lv_s25 >= 5)
		desc_txt += "\n• 弹射：%d 次 → [color=#4dff88]%d 次[/color]" % [prev_b, next_b]
		if next_lv_s25 >= 5:
			desc_txt += "\n• [color=#ffd84d]★ 满级觉醒：2.6s 赛博钉钉网全网引爆！[/color]"
	card.description_bbcode = desc_txt
	var eff_max_s: int = get_effective_relic_max_stacks(relic)
	if relic.id == &"R21" and RunConfig.is_weapon_pure_mode():
		card.evolution_preview = "⚔ 纯粹武器流特权：最多可叠至 ×%d 层弹幕齐射！" % eff_max_s
	else:
		card.evolution_preview = relic.evolution_preview if not relic.evolution_preview.is_empty() else "最多可叠加至 ×%d 层。" % eff_max_s
	card.icon = PlaceholderArt.resolve_item_icon(relic.id, card.rarity, relic.icon)
	card.card_art = PlaceholderArt.resolve_card_art(relic.id, card.rarity, relic.card_art, relic.icon)
	card.relic_data = relic
	return card

func _build_boost_card(spec: _BoostSpec, current_stacks: int) -> DraftCard:
	var card: DraftCard = DraftCard.new()
	card.id = spec.id
	card.kind = CardKind.BOOST
	card.rarity = clampi(spec.rarity, 0, 3)
	card.display_name = spec.display_name
	card.is_upgrade = current_stacks > 0
	card.current_level_or_stacks = current_stacks
	card.next_level_or_stacks = current_stacks + 1
	card.badge_text = "×%d" % current_stacks
	card.category_label = "强化"
	card.description_bbcode = spec.description_bbcode
	card.evolution_preview = spec.evolution_preview
	card.icon = PlaceholderArt.resolve_item_icon(spec.id, card.rarity, null)
	card.card_art = PlaceholderArt.resolve_card_art(spec.id, card.rarity, null, null)
	return card

func _build_default_boost_specs() -> void:
	_boost_specs = [
		_make_boost(&"boost_power", "算力增压", 0, _BOOST_MAX_STACKS, "• 全局武器伤害   [color=#4dff88]+10%[/color]\n直接放大太刀斩击与键帽单发威力。", "可叠加至 ×5，总计 +50% 基础伤害倍率。"),
		_make_boost(&"boost_charge", "充能加强", 0, _BOOST_MAX_STACKS, "• 冲刺冷却缩减   [color=#4dff88]-8%[/color]\n• 武器冷却缩减   [color=#4dff88]-5%[/color]", "高频冲刺与擦弹联动的核心续航强化。"),
		_make_boost(&"boost_magnet", "磁力扩容", 0, _BOOST_MAX_STACKS, "• 经验磁吸半径   [color=#4dff88]+35px[/color]\n• 经验获取倍率   [color=#4dff88]+12%[/color]", "显著扩大脚下拾取青蓝提示圈并滚雪球升级。"),
		_make_boost(&"boost_overclock", "极限摸鱼协议", 1, _BOOST_MAX_STACKS, "• 全局暴击率   [color=#4dff88]+7%[/color]\n• 全局武器伤害   [color=#4dff88]+10%[/color]\n• 最大生命值   [color=#ff5c5c]-10[/color]（最低 50）", "以脆皮风险换取高频太刀剑气与超暴击爆发。"),
	]
	_fallback_specs = [
		_make_boost(&"fb_power", "缓存超频 · 火力", 0, 999, "• 全局武器伤害   [color=#4dff88]+10%[/color]", "满池后仍可持续无限叠层强化。"),
		_make_boost(&"fb_charge", "缓存超频 · 迅捷", 0, 999, "• 冲刺冷却缩减   [color=#4dff88]-8%[/color]\n• 武器冷却缩减   [color=#4dff88]-5%[/color]", "满池后仍可持续无限叠层强化。"),
		_make_boost(&"fb_magnet", "缓存超频 · 牵引", 0, 999, "• 经验磁吸半径   [color=#4dff88]+35px[/color]\n• 经验获取倍率   [color=#4dff88]+12%[/color]", "满池后仍可持续无限叠层强化。"),
		_make_boost(&"fb_vitality", "缓存超频 · 续命", 0, 999, "• 最大生命值   [color=#4dff88]+15[/color]\n• 立即回复   [color=#4dff88]15 HP[/color]", "满池后仍可持续无限叠层强化。"),
	]

func _make_boost(
	p_id: StringName,
	p_name: String,
	p_rarity: int,
	p_max_stacks: int,
	p_desc: String,
	p_preview: String
) -> _BoostSpec:
	var spec: _BoostSpec = _BoostSpec.new()
	spec.id = p_id
	spec.display_name = p_name
	spec.rarity = p_rarity
	spec.max_stacks = p_max_stacks
	spec.description_bbcode = p_desc
	spec.evolution_preview = p_preview
	return spec

func _find_boost_rarity(boost_id: StringName) -> int:
	for spec: _BoostSpec in _boost_specs:
		if spec.id == boost_id:
			return spec.rarity
	return 0

func _weight_for_rarity(rarity: int) -> float:
	return _RARITY_WEIGHTS[clampi(rarity, 0, _RARITY_WEIGHTS.size() - 1)]

func _pick_weighted_index(weights: Array[float]) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += maxf(w, 0.01)
	var roll: float = _rng.randf_range(0.0, total)
	var acc: float = 0.0
	for i: int in range(weights.size()):
		acc += maxf(weights[i], 0.01)
		if roll <= acc:
			return i
	return weights.size() - 1

func _contains_card_id(list: Array[DraftCard], id: StringName) -> bool:
	for item: DraftCard in list:
		if item.id == id:
			return true
	return false

func _emit_xp_changed() -> void:
	if _run_state == null:
		return
	xp_changed.emit(_run_state.exp, get_required_xp(_run_state.level), _run_state.level, total_xp_earned, orbs_collected)

func _connect_event_bus() -> void:
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _disconnect_event_bus() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)

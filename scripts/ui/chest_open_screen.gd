class_name ChestOpenScreen
extends CanvasLayer
## 精英赛博宝箱霓虹老虎机开箱弹窗：
## - 经 TimeManager.push_pause(&"chest_open") 冻结战场，套用 CyberUITheme 粗黑墨边硬阴影与霓虹发光样式；
## - 随机爆率：70% 1 连 / 22% 3 连大奖（TRIPLE JACKPOT!）/ 8% 5 连神级欧皇大奖（MEGA OVERDRIVE!）；
## - 奖励优先级：满级未超进化武器第一格必出超进化，其余槽位抽取现有武器升级、高稀有度遗物/秘技（含 R21/R22/S03/S04）或 +35~60 大额金币；
## - 1.1 秒高速图标滚动 + 递增音调点击声 + 逐格定格爆闪，按 Space/Enter 或按钮可跳过并全部领取。

const PAUSE_REASON: StringName = &"chest_open"
const ANTI_MISCLICK_SEC: float = 0.30
const SPIN_DURATION_SEC: float = 1.10
const GOLD_REWARD_MIN: int = 35
const GOLD_REWARD_MAX: int = 60

signal rewards_claimed(rewards: Array[Dictionary])
signal closed()

class _SlotCardView extends RefCounted:
	var panel: PanelContainer = null
	var icon_rect: TextureRect = null
	var tag_label: Label = null
	var name_label: Label = null
	var desc_label: Label = null
	var reward: Dictionary = {}
	var lock_time: float = 0.55
	var locked: bool = false

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var tier_badge_label: Label = $Root/Center/Panel/VBox/TierBadge
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $Root/Center/Panel/VBox/SubtitleLabel
@onready var slots_row: HBoxContainer = $Root/Center/Panel/VBox/SlotsRow
@onready var action_button: Button = $Root/Center/Panel/VBox/ActionRow/ActionButton

var _weapon_controller: WeaponController = null
var _level_up_manager: LevelUpManager = null
var _run_state: RunState = null
var _is_open: bool = false
var _input_guard_remaining: float = 0.0
var _pause_handle: int = -1
var _spinning: bool = false
var _spin_elapsed: float = 0.0
var _tick_accum: float = 0.0
var _rewards_applied: bool = false
var _last_tier: int = 1
var _rolled_rewards: Array[Dictionary] = []
var _slot_views: Array[_SlotCardView] = []
var _preview_icons: Array[Texture2D] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 94
	_rng.randomize()
	root_control.visible = false
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_primary_button(action_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.GOLD_NEON)
	action_button.pressed.connect(_on_action_pressed)
	_build_preview_icons()

func _exit_tree() -> void:
	_release_pause()

func bind_systems(
	p_weapon_ctrl: WeaponController,
	p_lvl_mgr: LevelUpManager,
	p_run_state: RunState
) -> void:
	_weapon_controller = p_weapon_ctrl
	_level_up_manager = p_lvl_mgr
	_run_state = p_run_state

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func is_open() -> bool:
	return _is_open

func is_spinning() -> bool:
	return _spinning

func get_last_jackpot_tier() -> int:
	return _last_tier

func get_rolled_rewards() -> Array[Dictionary]:
	return _rolled_rewards.duplicate(true)

func _process(delta: float) -> void:
	if not _is_open:
		return
	var dt: float = minf(delta, 0.05)
	if _input_guard_remaining > 0.0:
		_input_guard_remaining = maxf(_input_guard_remaining - dt, 0.0)
	if not _spinning:
		return
	_spin_elapsed += dt
	_tick_accum += dt

	var should_cycle_icon: bool = _tick_accum >= 0.075
	if should_cycle_icon:
		_tick_accum = 0.0
		var pitch_jit: float = clampf(_spin_elapsed / SPIN_DURATION_SEC, 0.0, 1.0) * 0.22
		AudioManager.play_sfx(&"sfx_ui_click", 0.02 + pitch_jit, -2.0, 0.03)

	var all_locked: bool = true
	for i: int in range(_slot_views.size()):
		var sv: _SlotCardView = _slot_views[i]
		if sv.locked:
			continue
		if _spin_elapsed >= sv.lock_time:
			_lock_slot(sv, i)
		else:
			all_locked = false
			if should_cycle_icon and not _preview_icons.is_empty():
				var idx: int = _rng.randi_range(0, _preview_icons.size() - 1)
				sv.icon_rect.texture = _preview_icons[idx]
				sv.name_label.text = "抽取中..."
				sv.desc_label.text = ">>> 霓虹老虎机高速旋转 <<<"

	if all_locked or _spin_elapsed >= SPIN_DURATION_SEC:
		_finish_spin()

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER or k.physical_keycode == KEY_SPACE:
				if _input_guard_remaining > 0.001:
					get_viewport().set_input_as_handled()
					return
				_on_action_pressed()
				get_viewport().set_input_as_handled()

## 打开赛博宝箱老虎机并抽取 1/3/5 连奖励（forced_count=1/3/5 可用于确定性测试）。
func open_chest(forced_count: int = 0) -> Array[Dictionary]:
	if _is_open:
		return _rolled_rewards.duplicate(true)
	_is_open = true
	_input_guard_remaining = ANTI_MISCLICK_SEC
	_rewards_applied = false
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)

	var count: int = forced_count if (forced_count == 1 or forced_count == 3 or forced_count == 5) else _roll_jackpot_count()
	_last_tier = count
	_rolled_rewards = _roll_rewards(count)
	_apply_header_for_tier(count)
	_build_slot_cards(_rolled_rewards)

	_spin_elapsed = 0.0
	_tick_accum = 0.0
	_spinning = true
	action_button.text = "跳过滚动 [SPACE]"
	root_control.visible = true
	action_button.grab_focus()
	return _rolled_rewards.duplicate(true)

## 立即跳过老虎机滚动并定格展示全部奖励。
func skip_spin() -> void:
	if not _is_open or not _spinning:
		return
	for i: int in range(_slot_views.size()):
		var sv: _SlotCardView = _slot_views[i]
		if not sv.locked:
			_lock_slot(sv, i)
	_finish_spin()

## 结算发放全部抽中奖励并关闭弹窗、精准恢复 TimeManager 战斗时间域。
func claim_and_close() -> Array[Dictionary]:
	if not _is_open:
		return []
	if _spinning:
		skip_spin()
	if not _rewards_applied:
		_rewards_applied = true
		_apply_rolled_rewards(_rolled_rewards)
		rewards_claimed.emit(_rolled_rewards.duplicate(true))
	_is_open = false
	_spinning = false
	root_control.visible = false
	_release_pause()
	closed.emit()
	return _rolled_rewards.duplicate(true)

func _on_action_pressed() -> void:
	if not _is_open:
		return
	if _spinning:
		skip_spin()
	else:
		AudioManager.play_sfx(&"sfx_level_up", 0.03, 0.0, 0.03)
		claim_and_close()

func _finish_spin() -> void:
	_spinning = false
	action_button.text = "全部收入囊中 [ENTER]"
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)

func _lock_slot(sv: _SlotCardView, idx: int) -> void:
	sv.locked = true
	var rw: Dictionary = sv.reward
	var accent: Color = rw.get("accent", CyberUITheme.GOLD_NEON) as Color
	var tex: Texture2D = rw.get("icon", null) as Texture2D
	sv.icon_rect.texture = tex
	sv.tag_label.text = String(rw.get("tag", "补给"))
	sv.tag_label.add_theme_color_override(&"font_color", accent)
	sv.name_label.text = String(rw.get("title", "赛博奖励"))
	sv.desc_label.text = String(rw.get("desc", ""))
	CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.SELECTED, accent, 12)
	if is_inside_tree():
		sv.panel.pivot_offset = sv.panel.size * 0.5
		sv.panel.scale = Vector2(1.12, 0.90)
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(sv.panel, ^"scale", Vector2.ONE, 0.22)
	if idx > 0 or _slot_views.size() == 1:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 1.5, 0.02)

func _roll_jackpot_count() -> int:
	var roll: float = _rng.randf()
	if roll < 0.08:
		return 5
	if roll < 0.30:
		return 3
	return 1

func _apply_header_for_tier(tier: int) -> void:
	match tier:
		5:
			CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.MAGENTA_PRIMARY)
			tier_badge_label.text = "★★★★★  MEGA OVERDRIVE! 五连神级欧皇大奖  ★★★★★"
			tier_badge_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
			title_label.text = "欧皇附体 · 5 连终极暴走宝箱！"
			title_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
			subtitle_label.text = "8% 传说级触发！满载超进化与高稀有度构筑组件！"
		3:
			CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.GOLD_NEON)
			tier_badge_label.text = "★★★  TRIPLE JACKPOT! 三连赛博大奖  ★★★"
			tier_badge_label.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
			title_label.text = "好运连连 · 3 连精英补给箱！"
			title_label.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.42, 1.0))
			subtitle_label.text = "22% 稀有触发！一次收获 3 份高能战场奖励！"
		_:
			CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.CYAN_NEON)
			tier_badge_label.text = "◆ CYBER SUPPLY // 精英战利品宝箱 ◆"
			tier_badge_label.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
			title_label.text = "赛博精英宝箱开启！"
			title_label.add_theme_color_override(&"font_color", Color.WHITE)
			subtitle_label.text = "按 Space / Enter 跳过滚动并领取奖励"

func _roll_rewards(count: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var simulated_wpn_levels: Dictionary = {}
	var simulated_evolved: Dictionary = {}
	var simulated_relic_stacks: Dictionary = {}

	var wpn_pool: Array[WeaponData] = _level_up_manager.get_weapon_pool() if _level_up_manager != null else []
	var relic_pool: Array[RelicData] = _level_up_manager.get_relic_pool() if _level_up_manager != null else []

	if _weapon_controller != null:
		for w: WeaponData in wpn_pool:
			if w != null:
				simulated_wpn_levels[w.id] = _weapon_controller.get_weapon_level(w.id)
				simulated_evolved[w.id] = _weapon_controller.is_weapon_evolved(w.id)
	if _level_up_manager != null:
		for r: RelicData in relic_pool:
			if r != null:
				simulated_relic_stacks[r.id] = _level_up_manager.get_relic_stacks(r.id)

	# 优先级 1：第一格检查是否有满级且尚未超进化的武器 -> 优先直接触发超进化！
	if count >= 1 and _weapon_controller != null:
		for w: WeaponData in wpn_pool:
			if w == null or w.evolved_weapon_data == null:
				continue
			var cur_lv: int = int(simulated_wpn_levels.get(w.id, 0))
			var already_evo: bool = bool(simulated_evolved.get(w.id, false))
			if cur_lv >= maxi(w.max_level, 1) and not already_evo:
				simulated_evolved[w.id] = true
				var evo: WeaponData = w.evolved_weapon_data
				var evo_name: String = evo.display_name if not evo.display_name.is_empty() else String(evo.id)
				results.append({
					"type": &"evolution",
					"weapon_data": w,
					"evolved_data": evo,
					"tag": "★ 终极超进化",
					"title": evo_name,
					"desc": "满级武器直接突破超进化形态！",
					"icon": PlaceholderArt.resolve_card_art(evo.id, 3, evo.card_art, evo.icon),
					"accent": CyberUITheme.GOLD_NEON,
				})
				break

	# 其余槽位：随机抽取现有武器升级 / 高稀有度遗物与秘技（含 R21/R22/S03/S04）/ 大额金币（+35~60）
	while results.size() < count:
		var bucket_choices: Array[StringName] = []
		var upgradable_weapons: Array[WeaponData] = []
		for w: WeaponData in wpn_pool:
			if w == null:
				continue
			var cur_lv: int = int(simulated_wpn_levels.get(w.id, 0))
			if cur_lv > 0 and cur_lv < maxi(w.max_level, 1) and not bool(simulated_evolved.get(w.id, false)):
				upgradable_weapons.append(w)

		var high_relics: Array[RelicData] = []
		for r: RelicData in relic_pool:
			if r == null:
				continue
			if r.id == &"S15_NAH_ID_WIN" or r.id == &"S23_CANT_OUTRUN_ME":
				continue
			var cur_s: int = int(simulated_relic_stacks.get(r.id, 0))
			if cur_s < maxi(r.max_stacks, 1) and (r.rarity >= 1 or r.id == &"S03_DEATH_DEFY" or r.id == &"S04_HUPOWANG"):
				high_relics.append(r)

		if not upgradable_weapons.is_empty():
			bucket_choices.append(&"weapon_upgrade")
			bucket_choices.append(&"weapon_upgrade")
		if not high_relics.is_empty():
			bucket_choices.append(&"relic")
			bucket_choices.append(&"relic")
		bucket_choices.append(&"gold")

		var picked_bucket: StringName = bucket_choices[_rng.randi_range(0, bucket_choices.size() - 1)]
		match picked_bucket:
			&"weapon_upgrade":
				var w: WeaponData = upgradable_weapons[_rng.randi_range(0, upgradable_weapons.size() - 1)]
				var prev_lv: int = int(simulated_wpn_levels.get(w.id, 1))
				var next_lv: int = prev_lv + 1
				simulated_wpn_levels[w.id] = next_lv
				var w_name: String = w.display_name if not w.display_name.is_empty() else String(w.id)
				results.append({
					"type": &"weapon_upgrade",
					"weapon_data": w,
					"tag": "武器升阶",
					"title": "%s Lv.%d" % [w_name, next_lv],
					"desc": "Lv.%d → Lv.%d 火力与冷却强化" % [prev_lv, next_lv],
					"icon": PlaceholderArt.resolve_card_art(w.id, 2, w.card_art, w.icon),
					"accent": CyberUITheme.CYAN_NEON,
				})
			&"relic":
				var r: RelicData = high_relics[_rng.randi_range(0, high_relics.size() - 1)]
				var next_s: int = int(simulated_relic_stacks.get(r.id, 0)) + 1
				simulated_relic_stacks[r.id] = next_s
				var r_name: String = r.display_name if not r.display_name.is_empty() else String(r.id)
				var accent: Color = CyberUITheme.GOLD_NEON if r.rarity >= 3 else (CyberUITheme.VIOLET_NEON if r.rarity == 2 else CyberUITheme.CYAN_NEON)
				results.append({
					"type": &"relic",
					"relic_data": r,
					"tag": "高阶遗物 · ×%d" % next_s,
					"title": r_name,
					"desc": "立即生效并收录至梗王图鉴",
					"icon": PlaceholderArt.resolve_card_art(r.id, r.rarity, r.card_art, r.icon),
					"accent": accent,
				})
			_:
				var gold_amt: int = _rng.randi_range(GOLD_REWARD_MIN, GOLD_REWARD_MAX)
				results.append({
					"type": &"gold",
					"amount": gold_amt,
					"tag": "暴富补给",
					"title": "+%d 赛博金币" % gold_amt,
					"desc": "可用于黑市交易或带出局外强化",
					"icon": PlaceholderArt.get_card_art(&"BOOST_GOLD", 3),
					"accent": CyberUITheme.GOLD_NEON,
				})
	return results

func _apply_rolled_rewards(rewards: Array[Dictionary]) -> void:
	for rw: Dictionary in rewards:
		var rtype: StringName = rw.get("type", &"gold") as StringName
		match rtype:
			&"evolution":
				var base_w: WeaponData = rw.get("weapon_data", null) as WeaponData
				var evo_w: WeaponData = rw.get("evolved_data", null) as WeaponData
				if _weapon_controller != null and base_w != null and evo_w != null:
					_weapon_controller.evolve_weapon(base_w.id, evo_w)
			&"weapon_upgrade":
				var w: WeaponData = rw.get("weapon_data", null) as WeaponData
				if _weapon_controller != null and w != null:
					_weapon_controller.upgrade_or_add_weapon(w)
			&"relic":
				var r: RelicData = rw.get("relic_data", null) as RelicData
				if _level_up_manager != null and r != null:
					_level_up_manager.grant_relic_by_id(r.id)
			&"gold":
				var amt: int = int(rw.get("amount", 40))
				if _run_state != null:
					_run_state.gold += amt
	if _level_up_manager != null:
		_level_up_manager.build_changed.emit()

func _build_slot_cards(rewards: Array[Dictionary]) -> void:
	for child: Node in slots_row.get_children():
		child.queue_free()
	_slot_views.clear()

	var n: int = rewards.size()
	var card_w: float = 260.0 if n == 1 else (236.0 if n == 3 else 186.0)
	for i: int in range(n):
		var rw: Dictionary = rewards[i]
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = Vector2(card_w, 250.0)
		CyberUITheme.apply_card_style(panel, CyberUITheme.CardState.UNSELECTED, CyberUITheme.CYAN_NEON, 12)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override(&"separation", 8)
		panel.add_child(vbox)

		var tag_lbl: Label = Label.new()
		tag_lbl.text = "SLOT #%d" % (i + 1)
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.add_theme_font_size_override(&"font_size", 13)
		tag_lbl.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
		vbox.add_child(tag_lbl)

		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(card_w - 36.0, 108.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = _preview_icons[i % _preview_icons.size()] if not _preview_icons.is_empty() else null
		vbox.add_child(icon_rect)

		var name_lbl: Label = Label.new()
		name_lbl.text = "抽取中..."
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override(&"font_size", 17)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		vbox.add_child(name_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = ">>> 滚动中 <<<"
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override(&"font_size", 12)
		desc_lbl.add_theme_color_override(&"font_color", Color(0.78, 0.88, 0.98, 0.90))
		vbox.add_child(desc_lbl)

		slots_row.add_child(panel)

		var sv: _SlotCardView = _SlotCardView.new()
		sv.panel = panel
		sv.icon_rect = icon_rect
		sv.tag_label = tag_lbl
		sv.name_label = name_lbl
		sv.desc_label = desc_lbl
		sv.reward = rw
		sv.lock_time = 0.50 + float(i) * (0.55 / float(maxi(n, 1)))
		sv.locked = false
		_slot_views.append(sv)

func _build_preview_icons() -> void:
	_preview_icons = [
		PlaceholderArt.resolve_item_icon(&"W01", 1),
		PlaceholderArt.resolve_item_icon(&"W02", 1),
		PlaceholderArt.resolve_item_icon(&"W02_EVO", 3),
		PlaceholderArt.resolve_item_icon(&"S24_DAYUN_TRUCK", 2),
		PlaceholderArt.resolve_item_icon(&"S25_READ_NO_REPLY", 2),
		PlaceholderArt.resolve_item_icon(&"S03_DEATH_DEFY", 3),
		PlaceholderArt.resolve_item_icon(&"S04_HUPOWANG", 2),
	]

func _release_pause() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

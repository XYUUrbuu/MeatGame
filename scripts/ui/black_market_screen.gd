class_name BlackMarketScreen
extends CanvasLayer
## 移动黑市贩卖机紧凑二选一弹窗（消耗本局金币兑换满血护盾或高稀有度遗物，按 Esc 可随时离开）。

const PAUSE_REASON: StringName = &"black_market"
const COST_HEAL_SHIELD: int = 25
const COST_HIGH_RELIC: int = 40
const SHIELD_DURATION_SEC: float = 3.0

signal purchase_completed(summary: String)
signal closed()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var gold_label: Label = $Root/Center/Panel/VBox/HeaderRow/GoldLabel
@onready var heal_panel: PanelContainer = $Root/Center/Panel/VBox/OffersRow/OfferHealPanel
@onready var relic_panel: PanelContainer = $Root/Center/Panel/VBox/OffersRow/OfferRelicPanel
@onready var buy_heal_button: Button = $Root/Center/Panel/VBox/OffersRow/OfferHealPanel/HealVBox/BuyHealButton
@onready var buy_relic_button: Button = $Root/Center/Panel/VBox/OffersRow/OfferRelicPanel/RelicVBox/BuyRelicButton
@onready var close_button: Button = $Root/Center/Panel/VBox/FooterRow/CloseButton

var _player: PlayerController = null
var _level_up_manager: LevelUpManager = null
var _run_state: RunState = null
var _is_open: bool = false
var _pause_handle: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 94
	_rng.randomize()
	root_control.visible = false
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.VIOLET_NEON)
	CyberUITheme.apply_card_style(heal_panel, CyberUITheme.CardState.UNSELECTED, CyberUITheme.EMERALD_NEON, 12)
	CyberUITheme.apply_card_style(relic_panel, CyberUITheme.CardState.UNSELECTED, CyberUITheme.VIOLET_NEON, 12)
	CyberUITheme.apply_primary_button(buy_heal_button, Color(0.10, 0.56, 0.34, 1.0), CyberUITheme.EMERALD_NEON)
	CyberUITheme.apply_primary_button(buy_relic_button, Color(0.46, 0.16, 0.74, 1.0), CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	buy_heal_button.pressed.connect(buy_heal_and_shield)
	buy_relic_button.pressed.connect(buy_high_rarity_relic)
	close_button.pressed.connect(close_market)

func _exit_tree() -> void:
	_release_pause()

func bind_systems(
	p_player: PlayerController,
	p_lvl_mgr: LevelUpManager,
	p_run_state: RunState
) -> void:
	_player = p_player
	_level_up_manager = p_lvl_mgr
	_run_state = p_run_state

func is_open() -> bool:
	return _is_open

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			close_market()
			get_viewport().set_input_as_handled()

func open_market() -> void:
	if _is_open:
		return
	_is_open = true
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)
	_refresh_buttons()
	root_control.visible = true
	close_button.grab_focus()

func close_market() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	_release_pause()
	closed.emit()

func buy_heal_and_shield() -> bool:
	if not _is_open or _run_state == null:
		return false
	var use_voucher: bool = _run_state.black_market_free_vouchers > 0
	if not use_voucher and _run_state.gold < COST_HEAL_SHIELD:
		return false
	if use_voucher:
		_run_state.black_market_free_vouchers -= 1
	else:
		_run_state.gold -= COST_HEAL_SHIELD
	if _player != null and is_instance_valid(_player):
		_player.heal(_player.max_hp)
		_player.grant_shield_invuln(SHIELD_DURATION_SEC)
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.0, 0.04)
	var suffix: String = "（已使用黑市免单券）" if use_voucher else ""
	var msg: String = "🕶 黑市交易完成：已回满生命并获得 3.0s 霓虹无敌护盾！%s" % suffix
	purchase_completed.emit(msg)
	close_market()
	return true

func buy_high_rarity_relic() -> bool:
	if not _is_open or _run_state == null or _level_up_manager == null:
		return false
	var use_voucher: bool = _run_state.black_market_free_vouchers > 0
	if not use_voucher and _run_state.gold < COST_HIGH_RELIC:
		return false
	var candidates: Array[RelicData] = []
	for r: RelicData in _level_up_manager.get_relic_pool():
		if r == null or r.id == &"S15_NAH_ID_WIN" or r.id == &"S23_CANT_OUTRUN_ME":
			continue
		if r.rarity >= 1 and _level_up_manager.get_relic_stacks(r.id) < maxi(r.max_stacks, 1):
			candidates.append(r)
	if candidates.is_empty():
		return false
	if use_voucher:
		_run_state.black_market_free_vouchers -= 1
	else:
		_run_state.gold -= COST_HIGH_RELIC
	var picked: RelicData = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_level_up_manager.grant_relic_by_id(picked.id)
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)
	var rname: String = picked.display_name if not picked.display_name.is_empty() else String(picked.id)
	var suffix: String = "（已使用黑市免单券）" if use_voucher else ""
	var msg: String = "🕶 黑市走私成功：获得高阶遗物【%s】！%s" % [rname, suffix]
	purchase_completed.emit(msg)
	close_market()
	return true

func _refresh_buttons() -> void:
	var cur_gold: int = _run_state.gold if _run_state != null else 0
	var vouchers: int = _run_state.black_market_free_vouchers if _run_state != null else 0
	if vouchers > 0:
		gold_label.text = "💰 局内金币：%d  |  🎫 免单券：%d" % [cur_gold, vouchers]
	else:
		gold_label.text = "💰 局内金币：%d" % cur_gold
	var can_heal: bool = vouchers > 0 or cur_gold >= COST_HEAL_SHIELD
	buy_heal_button.disabled = not can_heal
	if vouchers > 0:
		buy_heal_button.text = "🎫 免单券白嫖 · 0 金币"
	elif can_heal:
		buy_heal_button.text = "购买 · %d 金币" % COST_HEAL_SHIELD
	else:
		buy_heal_button.text = "金币不足 (%d/%d)" % [cur_gold, COST_HEAL_SHIELD]

	var has_relic_cand: bool = false
	if _level_up_manager != null:
		for r: RelicData in _level_up_manager.get_relic_pool():
			if r != null and r.id != &"S15_NAH_ID_WIN" and r.id != &"S23_CANT_OUTRUN_ME" and r.rarity >= 1 and _level_up_manager.get_relic_stacks(r.id) < maxi(r.max_stacks, 1):
				has_relic_cand = true
				break
	var can_relic: bool = (vouchers > 0 or cur_gold >= COST_HIGH_RELIC) and has_relic_cand
	buy_relic_button.disabled = not can_relic
	if not has_relic_cand:
		buy_relic_button.text = "高阶遗物已全满"
	elif vouchers > 0:
		buy_relic_button.text = "🎫 免单券白嫖 · 0 金币"
	elif can_relic:
		buy_relic_button.text = "购买 · %d 金币" % COST_HIGH_RELIC
	else:
		buy_relic_button.text = "金币不足 (%d/%d)" % [cur_gold, COST_HIGH_RELIC]

func _release_pause() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

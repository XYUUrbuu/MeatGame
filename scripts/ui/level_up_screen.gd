class_name LevelUpScreen
extends CanvasLayer
## 4 选 1 票据梗卡升级界面（独立高优先级 CanvasLayer，PROCESS_MODE_ALWAYS）。
##
## 支持鼠标悬停/点击、数字键 1–4 瞬选，以及左右方向键（或 A/D）+ Enter/Space 确认；
## 打开时在 _input 阶段吞掉 1–4 按键，避免误触发验证场武器开关热键。

const _CARD_SLOT_WIDTH: float = TicketCard.CARD_WIDTH
const _CARD_SLOT_HEIGHT: float = TicketCard.CARD_HEIGHT
const _CARD_SEPARATION: float = 34.0
const _STAGGER_DELAY_SEC: float = 0.055
## 升级弹卡后的防误触保护时间（秒，仅限实时键盘/鼠标交互，不阻塞测试直调 select_card）。
const ANTI_MISCLICK_SEC: float = 0.35

## 用户通过鼠标、数字键或 Enter/Space 选定第 index（0..3）张票据卡时发出。
signal choice_selected(index: int)

@onready var backdrop: ColorRect = $Root/Backdrop
@onready var header_label: Label = $Root/HeaderLabel
@onready var cards_row: HBoxContainer = $Root/CenterWrap/CardsRow
@onready var hint_label: Label = $Root/HintLabel

var _manager: LevelUpManager = null
var _cards: Array[TicketCard] = []
var _focused_index: int = 0
var _is_open: bool = false
var _input_guard_remaining: float = 0.0
var _action_bar: HBoxContainer = null
var _lock_button: Button = null
var _reroll_button: Button = null
var _banish_button: Button = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	visible = false
	if header_label != null:
		header_label.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
		header_label.add_theme_constant_override(&"outline_size", 7)
	if hint_label != null:
		hint_label.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
		hint_label.add_theme_constant_override(&"outline_size", 4)
	_build_card_slots()
	_ensure_reroll_button()

func _exit_tree() -> void:
	_unbind_manager()

func _process(delta: float) -> void:
	if _is_open and _input_guard_remaining > 0.0:
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		_input_guard_remaining = maxf(_input_guard_remaining - clampf(dt, 0.0, 0.05), 0.0)

func _input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if _input_guard_remaining > 0.001:
			get_viewport().set_input_as_handled()
			return
		match key_event.physical_keycode:
			KEY_R:
				_on_reroll_pressed()
				get_viewport().set_input_as_handled()
			KEY_L:
				lock_focused_card()
				get_viewport().set_input_as_handled()
			KEY_B:
				banish_focused_card()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_KP_1:
				select_card(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				select_card(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				select_card(2)
				get_viewport().set_input_as_handled()
			KEY_4, KEY_KP_4:
				select_card(3)
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				_move_focus(-1)
				get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D:
				_move_focus(1)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				select_card(_focused_index)
				get_viewport().set_input_as_handled()

## 绑定 LevelUpManager 信号，实现升级自动弹卡、连升刷新与选卡结算。
func bind_manager(manager: LevelUpManager) -> void:
	_unbind_manager()
	_manager = manager
	if _manager == null:
		return
	if not _manager.draft_opened.is_connected(_on_manager_draft_opened):
		_manager.draft_opened.connect(_on_manager_draft_opened)
	if not _manager.draft_closed.is_connected(_on_manager_draft_closed):
		_manager.draft_closed.connect(_on_manager_draft_closed)
	if _manager.is_draft_open():
		show_draft(0, _manager.get_current_choices(), _manager.get_pending_level_up_count())

## 展示新一轮 4 选 1 票据卡并播放错峰弹性入场动画。
func show_draft(target_level: int, choices: Array[LevelUpManager.DraftCard], pending_after: int = 0) -> void:
	if _cards.is_empty():
		_build_card_slots()
	var queue_suffix: String = "  (待选 +%d)" % pending_after if pending_after > 0 else ""
	if target_level > 0:
		if RunConfig.is_weapon_pure_mode():
			header_label.text = "⚔ 纯粹武器流 · Lv.%d%s" % [target_level, queue_suffix]
			header_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
		else:
			header_label.text = "LEVEL UP · Lv.%d%s" % [target_level, queue_suffix]
			header_label.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON.lightened(0.20))
	else:
		header_label.text = "LEVEL UP%s" % queue_suffix
	if hint_label != null:
		hint_label.text = "点击或按 [1]-[4] 选择  |  [L] 锁定留到下次  |  [B] 本局拉黑  |  [R] 刷新卡池"

	var locked_id: StringName = _manager.get_locked_card_id() if _manager != null else &""
	var count: int = mini(choices.size(), _cards.size())
	for i: int in range(_cards.size()):
		var card: TicketCard = _cards[i]
		var slot_parent: Control = card.get_parent() as Control
		if i < count:
			slot_parent.visible = true
			card.set_card(i, choices[i])
			card.set_locked(locked_id != &"" and choices[i] != null and choices[i].id == locked_id)
			card.play_entrance(float(i) * _STAGGER_DELAY_SEC)
		else:
			slot_parent.visible = false
			card.set_locked(false)

	_is_open = true
	_input_guard_remaining = ANTI_MISCLICK_SEC
	visible = true
	_set_focus(0)
	_refresh_action_buttons()
	_fade_in_backdrop()

## 关闭升级选卡界面。
func hide_draft() -> void:
	_is_open = false
	visible = false

## 确认选择索引为 index（0..3）的票据卡（同时对接按键、点击与自动化测试）。
func select_card(index: int) -> bool:
	if not _is_open or index < 0 or index >= _cards.size():
		return false
	var card: TicketCard = _cards[index]
	var slot_parent: Control = card.get_parent() as Control
	if not slot_parent.visible:
		return false
	_set_focus(index)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	choice_selected.emit(index)
	if _manager != null:
		return _manager.apply_choice(index) != null
	hide_draft()
	return true

## 当前选卡界面是否处于打开态。
func is_open() -> bool:
	return _is_open

## 返回当前高亮聚焦的卡片索引（0..3）。
func get_focused_index() -> int:
	return _focused_index

## 返回当前初始化的票据卡槽数量。
func get_card_count() -> int:
	return _cards.size()

## 获取指定槽位的 TicketCard 实例（越界返回 null）。
func get_card_node(index: int) -> TicketCard:
	if index < 0 or index >= _cards.size():
		return null
	return _cards[index]

func _build_card_slots() -> void:
	for child: Node in cards_row.get_children():
		child.free()
	_cards.clear()
	cards_row.add_theme_constant_override(&"separation", int(_CARD_SEPARATION))

	for i: int in range(LevelUpManager.DRAFT_CHOICE_COUNT):
		var slot: Control = Control.new()
		slot.name = "CardSlot_%d" % (i + 1)
		slot.custom_minimum_size = Vector2(_CARD_SLOT_WIDTH, _CARD_SLOT_HEIGHT)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards_row.add_child(slot)

		var card: TicketCard = TicketCard.new()
		card.name = "TicketCard_%d" % (i + 1)
		card.slot_index = i
		card.hovered.connect(_on_card_hovered)
		card.pressed.connect(_on_card_pressed)
		slot.add_child(card)
		_cards.append(card)

func _move_focus(step: int) -> void:
	var visible_indices: Array[int] = []
	for i: int in range(_cards.size()):
		if (_cards[i].get_parent() as Control).visible:
			visible_indices.append(i)
	if visible_indices.is_empty():
		return
	var pos: int = visible_indices.find(_focused_index)
	var next_pos: int = posmod((pos if pos >= 0 else 0) + step, visible_indices.size())
	_set_focus(visible_indices[next_pos])

func _set_focus(index: int) -> void:
	_focused_index = clampi(index, 0, maxi(_cards.size() - 1, 0))
	for i: int in range(_cards.size()):
		_cards[i].set_selected(i == _focused_index)
	_refresh_action_buttons()

## 切换锁定当前聚焦卡片（供按钮、快捷键 L 与自动化测试调用）。
func lock_focused_card() -> bool:
	if not _is_open or _manager == null:
		return false
	var locked_now: bool = _manager.toggle_lock_choice(_focused_index)
	AudioManager.play_sfx(&"sfx_ui_click", 0.06, 0.0, 0.03)
	var locked_id: StringName = _manager.get_locked_card_id()
	for i: int in range(_cards.size()):
		var c: TicketCard = _cards[i]
		c.set_locked(locked_id != &"" and c.card_data != null and c.card_data.id == locked_id)
	_refresh_action_buttons()
	return locked_now

## 拉黑当前聚焦卡片并原地补抽一张新卡（供按钮、快捷键 B 与自动化测试调用）。
func banish_focused_card() -> bool:
	if not _is_open or _manager == null:
		return false
	if _manager.banish_choice(_focused_index):
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, -1.0, 0.03)
		_refresh_action_buttons()
		return true
	return false

func _fade_in_backdrop() -> void:
	backdrop.color = Color(0.025, 0.03, 0.05, 0.0)
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(backdrop, "color:a", 0.74, 0.16)

func _on_card_hovered(index: int) -> void:
	if index != _focused_index:
		AudioManager.play_sfx(&"sfx_ui_click", 0.10, -6.0, 0.05)
	_set_focus(index)

func _on_card_pressed(index: int) -> void:
	if _input_guard_remaining > 0.001:
		return
	select_card(index)

func _on_manager_draft_opened(target_level: int, choices: Array[LevelUpManager.DraftCard]) -> void:
	var pending: int = _manager.get_pending_level_up_count() if _manager != null else 0
	show_draft(target_level, choices, pending)

func _on_manager_draft_closed() -> void:
	hide_draft()

func _unbind_manager() -> void:
	if _manager == null or not is_instance_valid(_manager):
		_manager = null
		return
	if _manager.draft_opened.is_connected(_on_manager_draft_opened):
		_manager.draft_opened.disconnect(_on_manager_draft_opened)
	if _manager.draft_closed.is_connected(_on_manager_draft_closed):
		_manager.draft_closed.disconnect(_on_manager_draft_closed)
	_manager = null

func _ensure_reroll_button() -> void:
	if _action_bar != null and is_instance_valid(_action_bar):
		return
	var root_node: Control = get_node_or_null(^"Root") as Control
	if root_node == null:
		return
	_action_bar = HBoxContainer.new()
	_action_bar.name = "DraftActionBar"
	_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_bar.add_theme_constant_override(&"separation", 18)
	_action_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_action_bar.offset_left = -390.0
	_action_bar.offset_right = 390.0
	_action_bar.offset_top = -106.0
	_action_bar.offset_bottom = -60.0
	root_node.add_child(_action_bar)

	_lock_button = Button.new()
	_lock_button.name = "LockButton"
	_lock_button.custom_minimum_size = Vector2(210.0, 44.0)
	_lock_button.add_theme_font_size_override(&"font_size", 16)
	_lock_button.pressed.connect(lock_focused_card)
	CyberUITheme.apply_secondary_button(_lock_button, CyberUITheme.GOLD_NEON)
	_action_bar.add_child(_lock_button)

	_reroll_button = Button.new()
	_reroll_button.name = "RerollButton"
	_reroll_button.custom_minimum_size = Vector2(240.0, 44.0)
	_reroll_button.add_theme_font_size_override(&"font_size", 16)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	CyberUITheme.apply_secondary_button(_reroll_button, CyberUITheme.CYAN_NEON)
	_action_bar.add_child(_reroll_button)

	_banish_button = Button.new()
	_banish_button.name = "BanishButton"
	_banish_button.custom_minimum_size = Vector2(226.0, 44.0)
	_banish_button.add_theme_font_size_override(&"font_size", 16)
	_banish_button.pressed.connect(banish_focused_card)
	CyberUITheme.apply_secondary_button(_banish_button, CyberUITheme.CORAL_NEON)
	_action_bar.add_child(_banish_button)
	_refresh_action_buttons()

func _refresh_action_buttons() -> void:
	_refresh_reroll_button()
	if _action_bar == null:
		return
	if _manager == null:
		_action_bar.visible = false
		return
	_action_bar.visible = true
	var focused_card: LevelUpManager.DraftCard = _cards[_focused_index].card_data if (_focused_index >= 0 and _focused_index < _cards.size()) else null
	if _lock_button != null:
		var is_locked_now: bool = focused_card != null and _manager.get_locked_card_id() == focused_card.id and focused_card.id != &""
		_lock_button.text = "🔓 取消锁定 [L]" if is_locked_now else "🔒 锁定焦点卡 [L]"
		_lock_button.disabled = focused_card == null or focused_card.kind == LevelUpManager.CardKind.EVOLUTION
	if _banish_button != null:
		var left_b: int = _manager.banishes_remaining
		_banish_button.text = "🚫 拉黑焦点卡 [B] (%d)" % left_b
		_banish_button.disabled = not _manager.can_banish_choice(_focused_index)

func _refresh_reroll_button() -> void:
	if _reroll_button == null:
		return
	if _manager == null:
		_reroll_button.visible = false
		return
	var left: int = _manager.rerolls_remaining
	if left > 0:
		_reroll_button.text = "🔄 刷新卡池 [R] (剩余 %d)" % left
		_reroll_button.disabled = false
	else:
		var cost: int = _manager.get_next_gold_reroll_cost()
		_reroll_button.text = "🔄 金币刷新 [R] (%d 金币)" % cost
		_reroll_button.disabled = not _manager.can_reroll_draft()
	_reroll_button.visible = true

func _on_reroll_pressed() -> void:
	if not _is_open or _manager == null:
		return
	if _manager.reroll_current_draft():
		AudioManager.play_sfx(&"sfx_ui_click", 0.08, 0.0, 0.03)
		_refresh_action_buttons()

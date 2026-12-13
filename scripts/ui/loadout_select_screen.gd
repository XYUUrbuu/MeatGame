class_name LoadoutSelectScreen
extends CanvasLayer
## 出击准备弹窗：上方 3 张可选角色卡（支持金币解锁存档）、中间 2 张关卡卡 + 3分/10分节奏切换、底部立即出击按钮。

signal launch_requested()
signal closed()

class _CharCardView extends RefCounted:
	var char_id: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
	var char_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var panel_style: StyleBoxFlat = null
	var status_label: Label = null
	var action_button: Button = null

class _StageCardView extends RefCounted:
	var stage_id: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var stage_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var panel_style: StyleBoxFlat = null
	var status_label: Label = null
	var action_button: Button = null

@onready var root_control: Control = $Root
@onready var gold_label: Label = $Root/Center/Panel/VBox/HeaderRow/GoldPill/GoldLabel
@onready var characters_row: HBoxContainer = $Root/Center/Panel/VBox/CharactersRow
@onready var stages_row: HBoxContainer = $Root/Center/Panel/VBox/StagesRow
@onready var mode_toggle_button: Button = $Root/Center/Panel/VBox/ModeRow/ModeToggleButton
@onready var launch_button: Button = $Root/Center/Panel/VBox/FooterRow/LaunchButton
@onready var close_button: Button = $Root/Center/Panel/VBox/FooterRow/CloseButton

var _is_open: bool = false
var _char_views: Array[_CharCardView] = []
var _stage_views: Array[_StageCardView] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	mode_toggle_button.pressed.connect(_on_mode_toggled)
	launch_button.pressed.connect(_on_launch_pressed)
	close_button.pressed.connect(hide_loadout)
	if not SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.connect(refresh_view)
	_build_character_cards()
	_build_stage_cards()
	refresh_view()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.disconnect(refresh_view)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_ESCAPE:
				hide_loadout()
				get_viewport().set_input_as_handled()
			elif k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
				_on_launch_pressed()
				get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_loadout() -> void:
	_is_open = true
	_ensure_valid_selection()
	refresh_view()
	root_control.visible = true
	launch_button.grab_focus()

func hide_loadout() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func get_character_card_count() -> int:
	return _char_views.size()

func get_stage_card_count() -> int:
	return _stage_views.size()

func refresh_view() -> void:
	if gold_label == null:
		return
	gold_label.text = "金币余额：%d" % SaveManager.total_gold
	mode_toggle_button.text = "节奏模式：" + RunConfig.get_mode_label()

	for cv: _CharCardView in _char_views:
		var unlocked: bool = SaveManager.is_character_unlocked(cv.char_key)
		var selected: bool = (RunConfig.selected_character == cv.char_id) and unlocked
		if selected:
			cv.panel_style.border_color = Color(1.0, 0.88, 0.30, 1.0)
			cv.panel_style.set_border_width_all(4)
			cv.panel_style.bg_color = Color(0.12, 0.14, 0.24, 0.98)
			cv.status_label.text = "★ 当前出战"
			cv.status_label.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.34, 1.0))
			cv.action_button.text = "已选中"
			cv.action_button.disabled = true
		elif unlocked:
			cv.panel_style.border_color = Color(cv.accent.r, cv.accent.g, cv.accent.b, 0.78)
			cv.panel_style.set_border_width_all(2)
			cv.panel_style.bg_color = Color(0.09, 0.11, 0.18, 0.95)
			cv.status_label.text = "已解锁"
			cv.status_label.add_theme_color_override(&"font_color", Color(0.42, 0.96, 0.66, 1.0))
			cv.action_button.text = "选择出战"
			cv.action_button.disabled = false
		else:
			cv.panel_style.border_color = Color(0.42, 0.44, 0.54, 0.68)
			cv.panel_style.set_border_width_all(2)
			cv.panel_style.bg_color = Color(0.06, 0.07, 0.12, 0.92)
			cv.status_label.text = "未解锁"
			cv.status_label.add_theme_color_override(&"font_color", Color(0.70, 0.74, 0.84, 0.85))
			var affordable: bool = SaveManager.total_gold >= cv.unlock_cost
			cv.action_button.text = "解锁 · %d 金币" % cv.unlock_cost if affordable else "金币不足 (%d)" % cv.unlock_cost
			cv.action_button.disabled = not affordable

	for sv: _StageCardView in _stage_views:
		var unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		var selected: bool = (RunConfig.selected_stage == sv.stage_id) and unlocked
		if selected:
			sv.panel_style.border_color = Color(1.0, 0.86, 0.32, 1.0)
			sv.panel_style.set_border_width_all(4)
			sv.panel_style.bg_color = Color(0.11, 0.14, 0.24, 0.98)
			sv.status_label.text = "★ 当前目标关卡"
			sv.status_label.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.34, 1.0))
			sv.action_button.text = "已选中"
			sv.action_button.disabled = true
		elif unlocked:
			sv.panel_style.border_color = Color(sv.accent.r, sv.accent.g, sv.accent.b, 0.80)
			sv.panel_style.set_border_width_all(2)
			sv.panel_style.bg_color = Color(0.08, 0.10, 0.17, 0.95)
			sv.status_label.text = "已开放"
			sv.status_label.add_theme_color_override(&"font_color", Color(0.42, 0.96, 0.66, 1.0))
			sv.action_button.text = "选择此关卡"
			sv.action_button.disabled = false
		else:
			sv.panel_style.border_color = Color(0.42, 0.44, 0.54, 0.68)
			sv.panel_style.set_border_width_all(2)
			sv.panel_style.bg_color = Color(0.06, 0.07, 0.11, 0.92)
			sv.status_label.text = "未解锁（通关一关免费解锁）"
			sv.status_label.add_theme_color_override(&"font_color", Color(0.95, 0.56, 0.44, 0.95))
			var affordable: bool = SaveManager.total_gold >= sv.unlock_cost
			sv.action_button.text = "提前解锁 · %d 金币" % sv.unlock_cost if affordable else "需通关一关 或 %d 金币" % sv.unlock_cost
			sv.action_button.disabled = not affordable

func _build_character_cards() -> void:
	for child: Node in characters_row.get_children():
		child.queue_free()
	_char_views.clear()

	for cfg: Dictionary in RunConfig.get_all_character_configs():
		var cid: RunConfig.CharacterId = cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId
		var ckey: String = String(cfg.get("key", ""))
		var accent: Color = cfg.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var cost: int = int(cfg.get("unlock_cost", 0))

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.09, 0.11, 0.18, 0.95)
		style.border_color = accent
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		style.content_margin_left = 16.0
		style.content_margin_right = 16.0
		style.content_margin_top = 12.0
		style.content_margin_bottom = 12.0
		panel.add_theme_stylebox_override(&"panel", style)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 8)
		panel.add_child(vbox)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.add_theme_constant_override(&"separation", 12)
		vbox.add_child(top_row)

		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(78.0, 78.0)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture = PlaceholderArt.get_character_portrait(int(cid))
		top_row.add_child(tex_rect)

		var meta_col: VBoxContainer = VBoxContainer.new()
		meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_col.add_theme_constant_override(&"separation", 3)
		top_row.add_child(meta_col)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(cfg.get("name", ""))
		name_lbl.add_theme_font_size_override(&"font_size", 22)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		meta_col.add_child(name_lbl)

		var title_lbl: Label = Label.new()
		title_lbl.text = "【%s】" % String(cfg.get("title", ""))
		title_lbl.add_theme_font_size_override(&"font_size", 14)
		title_lbl.add_theme_color_override(&"font_color", accent)
		meta_col.add_child(title_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.add_theme_font_size_override(&"font_size", 14)
		meta_col.add_child(status_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = String(cfg.get("summary", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override(&"font_size", 14)
		desc_lbl.add_theme_color_override(&"font_color", Color(0.84, 0.90, 0.98, 0.94))
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.add_theme_font_size_override(&"font_size", 16)
		btn.pressed.connect(_on_character_action.bind(cid, ckey, cost))
		vbox.add_child(btn)

		characters_row.add_child(panel)

		var view: _CharCardView = _CharCardView.new()
		view.char_id = cid
		view.char_key = ckey
		view.unlock_cost = cost
		view.accent = accent
		view.panel = panel
		view.panel_style = style
		view.status_label = status_lbl
		view.action_button = btn
		_char_views.append(view)

func _build_stage_cards() -> void:
	for child: Node in stages_row.get_children():
		child.queue_free()
	_stage_views.clear()

	for cfg: Dictionary in RunConfig.get_all_stage_configs():
		var sid: RunConfig.StageId = cfg.get("id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId
		var skey: String = String(cfg.get("key", ""))
		var accent: Color = cfg.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var cost: int = int(cfg.get("unlock_cost", 0))

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(0.0, 168.0)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.10, 0.17, 0.95)
		style.border_color = accent
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		style.content_margin_left = 18.0
		style.content_margin_right = 18.0
		style.content_margin_top = 12.0
		style.content_margin_bottom = 12.0
		panel.add_theme_stylebox_override(&"panel", style)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 6)
		panel.add_child(vbox)

		var head: HBoxContainer = HBoxContainer.new()
		vbox.add_child(head)

		var name_lbl: Label = Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = String(cfg.get("name", ""))
		name_lbl.add_theme_font_size_override(&"font_size", 20)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		head.add_child(name_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.add_theme_font_size_override(&"font_size", 14)
		head.add_child(status_lbl)

		var theme_lbl: Label = Label.new()
		theme_lbl.text = String(cfg.get("theme", ""))
		theme_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		theme_lbl.add_theme_font_size_override(&"font_size", 14)
		theme_lbl.add_theme_color_override(&"font_color", Color(0.82, 0.90, 0.98, 0.92))
		vbox.add_child(theme_lbl)

		var boss_lbl: Label = Label.new()
		boss_lbl.text = "终局 Boss：%s" % String(cfg.get("boss_name", ""))
		boss_lbl.add_theme_font_size_override(&"font_size", 14)
		boss_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.56, 0.72, 1.0))
		vbox.add_child(boss_lbl)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.add_theme_font_size_override(&"font_size", 15)
		btn.pressed.connect(_on_stage_action.bind(sid, skey, cost))
		vbox.add_child(btn)

		stages_row.add_child(panel)

		var view: _StageCardView = _StageCardView.new()
		view.stage_id = sid
		view.stage_key = skey
		view.unlock_cost = cost
		view.accent = accent
		view.panel = panel
		view.panel_style = style
		view.status_label = status_lbl
		view.action_button = btn
		_stage_views.append(view)

func _on_character_action(cid: RunConfig.CharacterId, ckey: String, cost: int) -> void:
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = cid
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()
	elif SaveManager.try_unlock_character(ckey, cost):
		RunConfig.selected_character = cid
		AudioManager.play_sfx(&"sfx_level_up", 0.04, -1.0, 0.03)
		refresh_view()

func _on_stage_action(sid: RunConfig.StageId, skey: String, cost: int) -> void:
	if SaveManager.is_stage_unlocked(skey):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()
	elif SaveManager.try_unlock_stage(skey, cost):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_level_up", 0.04, -1.0, 0.03)
		refresh_view()

func _on_mode_toggled() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	RunConfig.toggle_mode()
	refresh_view()

func _on_launch_pressed() -> void:
	_ensure_valid_selection()
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	launch_requested.emit()

func _ensure_valid_selection() -> void:
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	if not SaveManager.is_stage_unlocked(RunConfig.get_stage_key(RunConfig.selected_stage)):
		RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE

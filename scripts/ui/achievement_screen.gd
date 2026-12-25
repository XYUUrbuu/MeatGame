class_name AchievementScreen
extends CanvasLayer
## 主菜单「梗王成就墙」弹窗：展示 12 项成就总进度条、累计领取金币与 2 列赛博漫画成就卡片网格。

signal closed()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var summary_label: Label = $Root/Center/Panel/VBox/HeaderRow/SummaryLabel
@onready var progress_bar: ProgressBar = $Root/Center/Panel/VBox/ProgressWrap/ProgressBar
@onready var progress_label: Label = $Root/Center/Panel/VBox/ProgressWrap/ProgressLabel
@onready var content_grid: GridContainer = $Root/Center/Panel/VBox/Scroll/ContentGrid
@onready var close_button: Button = $Root/Center/Panel/VBox/FooterRow/CloseButton

var _is_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	close_button.pressed.connect(hide_achievements)
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	_style_progress_bar()
	if not SaveManager.data_changed.is_connected(_refresh_if_open):
		SaveManager.data_changed.connect(_refresh_if_open)

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(_refresh_if_open):
		SaveManager.data_changed.disconnect(_refresh_if_open)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			hide_achievements()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_achievements() -> void:
	_is_open = true
	refresh_achievements()
	root_control.visible = true
	close_button.grab_focus()

func hide_achievements() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func get_displayed_card_count() -> int:
	return content_grid.get_child_count() if content_grid != null else 0

func refresh_achievements() -> void:
	if content_grid == null:
		return
	var defs: Array[Dictionary] = SaveManager.get_achievement_definitions()
	var total_cnt: int = defs.size()
	var unlocked_cnt: int = SaveManager.get_unlocked_achievement_count()
	var earned_gold: int = SaveManager.get_total_achievement_gold()
	if summary_label != null:
		summary_label.text = "已解锁 %d / %d   |   累计领取成就金币 %d G" % [unlocked_cnt, total_cnt, earned_gold]
	if progress_bar != null:
		progress_bar.max_value = float(maxi(total_cnt, 1))
		progress_bar.value = float(unlocked_cnt)
	if progress_label != null:
		var pct: float = (float(unlocked_cnt) / float(maxi(total_cnt, 1))) * 100.0
		progress_label.text = "成就达成率 %.0f%%（%d / %d）" % [pct, unlocked_cnt, total_cnt]

	for child: Node in content_grid.get_children():
		child.free()
	for def: Dictionary in defs:
		var aid: String = String(def.get("id", ""))
		var unlocked: bool = SaveManager.is_achievement_unlocked(aid)
		content_grid.add_child(_build_card(def, unlocked))

func _refresh_if_open() -> void:
	if _is_open:
		refresh_achievements()

func _style_progress_bar() -> void:
	if progress_bar == null:
		return
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.11, 0.12, 0.22, 0.98)
	bg.border_color = Color(1.0, 0.86, 0.28, 0.52)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = CyberUITheme.GOLD_NEON
	fill.set_corner_radius_all(6)
	progress_bar.add_theme_stylebox_override(&"background", bg)
	progress_bar.add_theme_stylebox_override(&"fill", fill)

func _build_card(def: Dictionary, unlocked: bool) -> PanelContainer:
	var accent: Color = def.get("accent", CyberUITheme.GOLD_NEON) as Color
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(520.0, 108.0)

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.10, 0.19, 0.96) if unlocked else Color(0.06, 0.07, 0.12, 0.88)
	sb.border_color = accent if unlocked else Color(0.28, 0.30, 0.40, 0.72)
	sb.border_width_left = 6 if unlocked else 3
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 4 if unlocked else 2
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_right = 4
	sb.corner_radius_bottom_left = 12
	if unlocked:
		sb.shadow_color = CyberUITheme.HARD_SHADOW
		sb.shadow_offset = Vector2(4.0, 4.0)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override(&"panel", sb)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(hbox)

	var icon_lbl: Label = Label.new()
	icon_lbl.custom_minimum_size = Vector2(52.0, 52.0)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_lbl.text = "🏆" if unlocked else "🔒"
	icon_lbl.add_theme_font_size_override(&"font_size", 30)
	icon_lbl.modulate = Color.WHITE if unlocked else Color(0.55, 0.58, 0.68, 0.78)
	hbox.add_child(icon_lbl)

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 4)
	hbox.add_child(col)

	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)

	var title_lbl: Label = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text = "《%s》" % String(def.get("title", ""))
	title_lbl.add_theme_font_size_override(&"font_size", 19)
	title_lbl.add_theme_color_override(&"font_color", Color.WHITE if unlocked else Color(0.68, 0.72, 0.80, 0.88))
	title_lbl.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
	title_lbl.add_theme_constant_override(&"outline_size", 4)
	head.add_child(title_lbl)

	var reward: int = int(def.get("reward_gold", 0))
	var stamp: Label = Label.new()
	stamp.text = "✓ 已领取 +%dG" % reward if unlocked else "🎁 奖励 +%dG" % reward
	stamp.add_theme_font_size_override(&"font_size", 14)
	stamp.add_theme_color_override(
		&"font_color",
		Color(0.36, 1.0, 0.64, 1.0) if unlocked else Color(1.0, 0.84, 0.34, 0.78)
	)
	head.add_child(stamp)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = String(def.get("desc", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override(&"font_size", 14)
	desc_lbl.add_theme_color_override(&"font_color", Color(0.84, 0.90, 0.98, 0.95) if unlocked else Color(0.58, 0.64, 0.74, 0.86))
	col.add_child(desc_lbl)
	return panel

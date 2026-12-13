class_name MetaShopScreen
extends CanvasLayer
## 赛博漫画风局外天赋强化商店（6 项职场天赋 Lv.0–5 购买、递增费用与当前/下级数值预览、一键洗点全额退款）。

signal closed()

class _TalentCardRefs extends RefCounted:
	var id: String = ""
	var def: Dictionary = {}
	var panel: PanelContainer = null
	var level_label: Label = null
	var pips: Array[ColorRect] = []
	var preview_label: RichTextLabel = null
	var buy_button: Button = null

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var gold_label: Label = $Root/Center/Panel/VBox/HeaderRow/GoldPill/GoldLabel
@onready var cards_grid: GridContainer = $Root/Center/Panel/VBox/CardsGrid
@onready var refund_button: Button = $Root/Center/Panel/VBox/FooterRow/RefundButton
@onready var close_button: Button = $Root/Center/Panel/VBox/FooterRow/CloseButton

var _is_open: bool = false
var _card_refs: Array[_TalentCardRefs] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	refund_button.pressed.connect(_on_refund_pressed)
	close_button.pressed.connect(hide_shop)
	if not SaveManager.data_changed.is_connected(refresh_shop):
		SaveManager.data_changed.connect(refresh_shop)
	_build_cards()
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(refund_button, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	refresh_shop()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(refresh_shop):
		SaveManager.data_changed.disconnect(refresh_shop)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			hide_shop()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_shop() -> void:
	_is_open = true
	refresh_shop()
	root_control.visible = true
	close_button.grab_focus()

func hide_shop() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func get_card_count() -> int:
	return _card_refs.size()

func refresh_shop() -> void:
	if gold_label == null:
		return
	gold_label.text = "金币余额：%d" % SaveManager.total_gold
	var invested: int = SaveManager.get_total_invested_gold()
	refund_button.text = "一键洗点（全额退还 %d 金币）" % invested
	refund_button.disabled = invested <= 0

	for ref: _TalentCardRefs in _card_refs:
		var lv: int = SaveManager.get_upgrade_level(ref.id)
		var max_lv: int = SaveManager.get_upgrade_max_level(ref.id)
		var cost: int = SaveManager.get_upgrade_cost(ref.id)
		var accent: Color = ref.def.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var stat_label: String = String(ref.def.get("stat_label", ""))
		var per_lv: float = float(ref.def.get("per_level", 0.0))
		var is_pct: bool = bool(ref.def.get("is_percent", false))
		var unit: String = String(ref.def.get("unit", ""))

		ref.level_label.text = "Lv.%d / %d" % [lv, max_lv]
		for i: int in range(ref.pips.size()):
			ref.pips[i].color = accent if i < lv else Color(0.18, 0.21, 0.30, 0.90)

		var cur_str: String = _format_stat_value(per_lv * float(lv), is_pct, unit)
		if lv >= max_lv or cost < 0:
			ref.preview_label.text = (
				"[color=#9ab0d4]%s：[/color][color=#ffd859]%s[/color]\n"
				+ "[color=#4dff88]★ 已达最高等级 MAX[/color]"
			) % [stat_label, cur_str]
			ref.buy_button.text = "已满级 MAX"
			ref.buy_button.disabled = true
		else:
			var next_str: String = _format_stat_value(per_lv * float(lv + 1), is_pct, unit)
			var step_str: String = _format_stat_value(per_lv, is_pct, unit)
			ref.preview_label.text = (
				"[color=#9ab0d4]%s：[/color][color=#ffffff]%s[/color] → [color=#4dff88]%s[/color]\n"
				+ "[color=#7b92b8]每级 %s[/color]"
			) % [stat_label, cur_str, next_str, step_str]
			var affordable: bool = SaveManager.total_gold >= cost
			ref.buy_button.text = "升级 · %d 金币" % cost if affordable else "金币不足 (%d)" % cost
			ref.buy_button.disabled = not affordable

func _build_cards() -> void:
	for child: Node in cards_grid.get_children():
		child.queue_free()
	_card_refs.clear()

	var defs: Array[Dictionary] = SaveManager.get_upgrade_definitions()
	for def: Dictionary in defs:
		var id: String = String(def.get("id", ""))
		var accent: Color = def.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(310.0, 224.0)

		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.11, 0.19, 0.96)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
		sb.set_border_width_all(2)
		sb.border_width_top = 5
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 18.0
		sb.content_margin_right = 18.0
		sb.content_margin_top = 14.0
		sb.content_margin_bottom = 14.0
		panel.add_theme_stylebox_override(&"panel", sb)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 10)
		panel.add_child(vbox)

		var top_row: HBoxContainer = HBoxContainer.new()
		vbox.add_child(top_row)

		var name_lbl: Label = Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = String(def.get("name", id))
		name_lbl.add_theme_font_size_override(&"font_size", 22)
		name_lbl.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
		top_row.add_child(name_lbl)

		var lv_lbl: Label = Label.new()
		lv_lbl.text = "Lv.0 / 5"
		lv_lbl.add_theme_font_size_override(&"font_size", 16)
		lv_lbl.add_theme_color_override(&"font_color", accent)
		top_row.add_child(lv_lbl)

		var sub_lbl: Label = Label.new()
		sub_lbl.text = String(def.get("subtitle", ""))
		sub_lbl.add_theme_font_size_override(&"font_size", 14)
		sub_lbl.add_theme_color_override(&"font_color", Color(0.68, 0.76, 0.92, 0.88))
		vbox.add_child(sub_lbl)

		var pips_row: HBoxContainer = HBoxContainer.new()
		pips_row.add_theme_constant_override(&"separation", 6)
		vbox.add_child(pips_row)
		var pips: Array[ColorRect] = []
		for _i: int in range(SaveManager.MAX_UPGRADE_LEVEL):
			var pip: ColorRect = ColorRect.new()
			pip.custom_minimum_size = Vector2(0.0, 8.0)
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.color = Color(0.18, 0.21, 0.30, 0.90)
			pips_row.add_child(pip)
			pips.append(pip)

		var preview: RichTextLabel = RichTextLabel.new()
		preview.bbcode_enabled = true
		preview.fit_content = false
		preview.scroll_active = false
		preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview.custom_minimum_size = Vector2(0.0, 56.0)
		preview.add_theme_font_size_override(&"normal_font_size", 16)
		vbox.add_child(preview)

		var buy_btn: Button = Button.new()
		buy_btn.custom_minimum_size = Vector2(0.0, 42.0)
		buy_btn.add_theme_font_size_override(&"font_size", 17)
		CyberUITheme.apply_secondary_button(buy_btn, accent)
		buy_btn.pressed.connect(_on_buy_pressed.bind(id))
		vbox.add_child(buy_btn)

		cards_grid.add_child(panel)

		var ref: _TalentCardRefs = _TalentCardRefs.new()
		ref.id = id
		ref.def = def
		ref.panel = panel
		ref.level_label = lv_lbl
		ref.pips = pips
		ref.preview_label = preview
		ref.buy_button = buy_btn
		_card_refs.append(ref)

func _on_buy_pressed(id: String) -> void:
	if SaveManager.try_buy_upgrade(id):
		AudioManager.play_sfx(&"sfx_level_up", 0.05, -2.0, 0.03)
		refresh_shop()
	else:
		AudioManager.play_sfx(&"sfx_ui_click", 0.02, -4.0, 0.03)

func _on_refund_pressed() -> void:
	var refunded: int = SaveManager.refund_all_upgrades()
	if refunded > 0:
		AudioManager.play_sfx(&"sfx_xp_pickup", 0.04, 0.0, 0.03)
		refresh_shop()

func _format_stat_value(val: float, is_percent: bool, unit: String) -> String:
	if is_percent:
		return "+%d%%" % int(roundf(val * 100.0))
	return "+%d %s" % [int(roundf(val)), unit]

class_name GeminiForgeModal
extends CanvasLayer
## 《Gemini AI 梗王契约工坊》弹窗：
## 允许玩家输入任意中文/英文脑洞梗词，经 Gemini Interactions API v1（gemini-4-hydrogen / gemini-3.5-flash-lite）
## 结构化锻造为数值严格钳位平衡的单局契约 + 专属 Boss 登场垃圾话，并一键装备出击。

signal contract_changed()
signal closed()

const _PRESET_PROMPTS: Array[String] = [
	"老板凌晨两点发语音改需求",
	"带薪摸鱼玻璃大炮",
	"功德无量铁桶阵",
	"极限擦弹闪电侠",
]

var _is_open: bool = false
var _is_loading: bool = false
var _preview_contract: Dictionary = {}

var _root_ctrl: Control = null
var _status_label: Label = null
var _prompt_input: LineEdit = null
var _forge_button: Button = null
var _contract_title_lbl: Label = null
var _contract_tagline_lbl: Label = null
var _contract_quote_lbl: Label = null
var _contract_stats_rtl: RichTextLabel = null
var _boss_taunt_lbl: Label = null
var _source_note_lbl: Label = null
var _equip_button: Button = null
var _unequip_button: Button = null
var _close_button: Button = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 99
	_build_ui()
	_root_ctrl.visible = false
	if not GeminiDirector.contract_forged.is_connected(_on_contract_forged):
		GeminiDirector.contract_forged.connect(_on_contract_forged)
	if not GeminiDirector.config_changed.is_connected(_refresh_header_status):
		GeminiDirector.config_changed.connect(_refresh_header_status)

func _exit_tree() -> void:
	if GeminiDirector.contract_forged.is_connected(_on_contract_forged):
		GeminiDirector.contract_forged.disconnect(_on_contract_forged)
	if GeminiDirector.config_changed.is_connected(_refresh_header_status):
		GeminiDirector.config_changed.disconnect(_refresh_header_status)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			hide_forge()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func get_preview_contract() -> Dictionary:
	return _preview_contract.duplicate(true)

func show_forge() -> void:
	_is_open = true
	_refresh_header_status()
	if RunConfig.has_gemini_contract():
		_preview_contract = RunConfig.active_gemini_contract.duplicate(true)
		_render_preview(_preview_contract, "当前已装备该契约（可随时重新锻造或卸下）")
	elif _preview_contract.is_empty():
		_preview_contract = GeminiDirector.build_local_fallback_contract(_PRESET_PROMPTS[0])
		_render_preview(_preview_contract, "点击「⚡ AI 锻造」即可生成专属契约")
	_refresh_equip_buttons()
	_root_ctrl.visible = true
	if _prompt_input != null:
		_prompt_input.grab_focus()

func hide_forge() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	_root_ctrl.visible = false
	closed.emit()

## 使用指定梗词触发一次契约锻造（供 UI 按钮与自动化测试共用）。
func forge_from_prompt(prompt_text: String) -> void:
	if _prompt_input != null:
		_prompt_input.text = prompt_text
	_is_loading = true
	if _forge_button != null:
		_forge_button.disabled = true
		_forge_button.text = "⚡ 锻造中..."
	if _source_note_lbl != null:
		_source_note_lbl.text = "⚡ 正在调用 Gemini Interactions API (%s) 锻造词条..." % GeminiDirector.get_model()
	GeminiDirector.request_forge_contract(prompt_text)

## 将当前预览的契约装备到 RunConfig。
func equip_preview_contract() -> bool:
	if _preview_contract.is_empty():
		return false
	RunConfig.set_gemini_contract(_preview_contract)
	AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.04)
	_refresh_equip_buttons()
	contract_changed.emit()
	return true

func unequip_contract() -> void:
	RunConfig.clear_gemini_contract()
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_refresh_equip_buttons()
	contract_changed.emit()

func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.name = "Root"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_ctrl)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.02, 0.06, 0.84)
	_root_ctrl.add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(820.0, 590.0)
	CyberUITheme.apply_modal_panel(panel, CyberUITheme.VIOLET_NEON)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	# 顶部标题与 Gemini 连接态
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 12)
	vbox.add_child(head_row)

	var title_lbl: Label = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text = "✨ GEMINI AI 梗王契约工坊"
	title_lbl.add_theme_font_size_override(&"font_size", 28)
	title_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.96, 1.0, 1.0))
	title_lbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.02, 0.06, 1.0))
	title_lbl.add_theme_constant_override(&"outline_size", 6)
	head_row.add_child(title_lbl)

	_status_label = Label.new()
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override(&"font_size", 13)
	_status_label.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
	head_row.add_child(_status_label)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "输入任意职场/二创脑洞梗词，Gemini 将实时锻造带平衡护栏的可玩单局契约 + Boss 专属垃圾话！"
	sub_lbl.add_theme_font_size_override(&"font_size", 14)
	sub_lbl.add_theme_color_override(&"font_color", Color(0.78, 0.84, 0.96, 0.92))
	vbox.add_child(sub_lbl)

	# 输入行
	var input_row: HBoxContainer = HBoxContainer.new()
	input_row.add_theme_constant_override(&"separation", 10)
	vbox.add_child(input_row)

	_prompt_input = LineEdit.new()
	_prompt_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_input.custom_minimum_size = Vector2(0.0, 46.0)
	_prompt_input.placeholder_text = "例如：老板凌晨两点发语音改需求 / 靠喝冰美式续命的极限暴击流..."
	_prompt_input.add_theme_font_size_override(&"font_size", 16)
	_prompt_input.text_submitted.connect(_on_prompt_submitted)
	input_row.add_child(_prompt_input)

	_forge_button = Button.new()
	_forge_button.custom_minimum_size = Vector2(180.0, 46.0)
	_forge_button.text = "⚡ AI 锻造契约"
	_forge_button.add_theme_font_size_override(&"font_size", 17)
	CyberUITheme.apply_primary_button(_forge_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.CYAN_NEON)
	_forge_button.pressed.connect(_on_forge_pressed)
	input_row.add_child(_forge_button)

	# 4 个一键灵感预设芯片
	var presets_row: HBoxContainer = HBoxContainer.new()
	presets_row.add_theme_constant_override(&"separation", 8)
	vbox.add_child(presets_row)

	var preset_hdr: Label = Label.new()
	preset_hdr.text = "快捷脑洞："
	preset_hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preset_hdr.add_theme_font_size_override(&"font_size", 13)
	preset_hdr.add_theme_color_override(&"font_color", Color(0.72, 0.78, 0.92, 0.9))
	presets_row.add_child(preset_hdr)

	for p_text: String in _PRESET_PROMPTS:
		var chip: Button = Button.new()
		chip.text = p_text
		chip.add_theme_font_size_override(&"font_size", 13)
		CyberUITheme.apply_secondary_button(chip, CyberUITheme.GOLD_NEON)
		chip.pressed.connect(_on_preset_clicked.bind(p_text))
		presets_row.add_child(chip)

	# 契约预览卡片
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = Color(0.05, 0.06, 0.13, 0.96)
	card_sb.border_color = Color(0.32, 0.90, 1.0, 0.85)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(12)
	card_sb.content_margin_left = 20.0
	card_sb.content_margin_right = 20.0
	card_sb.content_margin_top = 16.0
	card_sb.content_margin_bottom = 16.0
	card.add_theme_stylebox_override(&"panel", card_sb)
	vbox.add_child(card)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override(&"separation", 8)
	card.add_child(card_vbox)

	_contract_title_lbl = Label.new()
	_contract_title_lbl.add_theme_font_size_override(&"font_size", 24)
	_contract_title_lbl.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
	card_vbox.add_child(_contract_title_lbl)

	_contract_tagline_lbl = Label.new()
	_contract_tagline_lbl.add_theme_font_size_override(&"font_size", 15)
	_contract_tagline_lbl.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
	card_vbox.add_child(_contract_tagline_lbl)

	_contract_quote_lbl = Label.new()
	_contract_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contract_quote_lbl.add_theme_font_size_override(&"font_size", 14)
	_contract_quote_lbl.add_theme_color_override(&"font_color", Color(0.92, 0.88, 0.98, 0.92))
	card_vbox.add_child(_contract_quote_lbl)

	_contract_stats_rtl = RichTextLabel.new()
	_contract_stats_rtl.bbcode_enabled = true
	_contract_stats_rtl.scroll_active = false
	_contract_stats_rtl.custom_minimum_size = Vector2(0.0, 92.0)
	_contract_stats_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_contract_stats_rtl.add_theme_font_size_override(&"normal_font_size", 15)
	card_vbox.add_child(_contract_stats_rtl)

	_boss_taunt_lbl = Label.new()
	_boss_taunt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boss_taunt_lbl.add_theme_font_size_override(&"font_size", 14)
	_boss_taunt_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.44, 0.62, 0.98))
	card_vbox.add_child(_boss_taunt_lbl)

	_source_note_lbl = Label.new()
	_source_note_lbl.add_theme_font_size_override(&"font_size", 12)
	_source_note_lbl.add_theme_color_override(&"font_color", Color(0.60, 0.72, 0.88, 0.90))
	card_vbox.add_child(_source_note_lbl)

	# 底部操作行
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override(&"separation", 14)
	vbox.add_child(btn_row)

	_equip_button = Button.new()
	_equip_button.custom_minimum_size = Vector2(230.0, 48.0)
	_equip_button.text = "✅ 装备此契约出战"
	_equip_button.add_theme_font_size_override(&"font_size", 17)
	CyberUITheme.apply_primary_button(_equip_button, Color(0.16, 0.66, 0.42, 1.0), CyberUITheme.GOLD_NEON)
	_equip_button.pressed.connect(equip_preview_contract)
	btn_row.add_child(_equip_button)

	_unequip_button = Button.new()
	_unequip_button.custom_minimum_size = Vector2(160.0, 48.0)
	_unequip_button.text = "卸下当前契约"
	_unequip_button.add_theme_font_size_override(&"font_size", 15)
	CyberUITheme.apply_secondary_button(_unequip_button, Color(1.0, 0.42, 0.54, 1.0))
	_unequip_button.pressed.connect(unequip_contract)
	btn_row.add_child(_unequip_button)

	_close_button = Button.new()
	_close_button.custom_minimum_size = Vector2(150.0, 48.0)
	_close_button.text = "返回 (Esc)"
	_close_button.add_theme_font_size_override(&"font_size", 16)
	CyberUITheme.apply_secondary_button(_close_button, CyberUITheme.CYAN_NEON)
	_close_button.pressed.connect(hide_forge)
	btn_row.add_child(_close_button)

func _refresh_header_status() -> void:
	if _status_label != null:
		_status_label.text = GeminiDirector.get_status_label_text()

func _refresh_equip_buttons() -> void:
	if _equip_button == null or _unequip_button == null:
		return
	var is_same_equipped: bool = (
		RunConfig.has_gemini_contract()
		and String(RunConfig.active_gemini_contract.get("contract_name", "")) == String(_preview_contract.get("contract_name", ""))
	)
	_equip_button.disabled = _preview_contract.is_empty() or _is_loading
	_equip_button.text = "★ 已装备（点击更新）" if is_same_equipped else "✅ 装备此契约出战"
	_unequip_button.visible = RunConfig.has_gemini_contract()

func _render_preview(contract: Dictionary, note: String) -> void:
	if contract.is_empty():
		return
	_contract_title_lbl.text = String(contract.get("contract_name", "《未知契约》"))
	_contract_tagline_lbl.text = "流派定位：" + String(contract.get("tagline", ""))
	_contract_quote_lbl.text = String(contract.get("flavor_quote", ""))
	_contract_stats_rtl.text = _format_stats_bbcode(contract)
	_boss_taunt_lbl.text = "💬 终局 Boss 登场专属放话：「%s」" % String(contract.get("boss_taunt_line", ""))
	_source_note_lbl.text = note

func _format_stats_bbcode(c: Dictionary) -> String:
	var lines: Array[String] = []
	var dmg_pct: int = int(roundf((float(c.get("damage_mult", 1.0)) - 1.0) * 100.0))
	if dmg_pct != 0:
		lines.append(_fmt_line("全局武器伤害", dmg_pct, "%", dmg_pct > 0))
	var cd_pct: int = int(roundf((1.0 - float(c.get("cooldown_mult", 1.0))) * 100.0))
	if cd_pct != 0:
		lines.append(_fmt_line("攻击与技能速率", cd_pct, "%", cd_pct > 0))
	var spd_pct: int = int(roundf((float(c.get("move_speed_mult", 1.0)) - 1.0) * 100.0))
	if spd_pct != 0:
		lines.append(_fmt_line("基础移动速度", spd_pct, "%", spd_pct > 0))
	var hp_d: int = int(roundf(float(c.get("max_hp_delta", 0.0))))
	if hp_d != 0:
		lines.append(_fmt_line("最大生命上限", hp_d, " HP", hp_d > 0))
	var crit_pct: int = int(roundf(float(c.get("crit_bonus", 0.0)) * 100.0))
	if crit_pct != 0:
		lines.append(_fmt_line("全局暴击率", crit_pct, "%", crit_pct > 0))
	var pick_d: int = int(roundf(float(c.get("pickup_radius_bonus", 0.0))))
	if pick_d != 0:
		lines.append(_fmt_line("经验磁吸半径", pick_d, " px", pick_d > 0))
	var gold_pct: int = int(roundf((float(c.get("gold_mult", 1.0)) - 1.0) * 100.0))
	if gold_pct != 0:
		lines.append(_fmt_line("金币获取倍率", gold_pct, "%", gold_pct > 0))
	return "    ".join(lines) if not lines.is_empty() else "[color=#9ab0d4]标准均衡属性契约[/color]"

func _fmt_line(label_name: String, delta_val: int, unit: String, is_buff: bool) -> String:
	var col: String = "#4dff88" if is_buff else "#ff5c7c"
	var sign_str: String = "+" if delta_val > 0 else ""
	return "• %s [color=%s]%s%d%s[/color]" % [label_name, col, sign_str, delta_val, unit]

func _on_prompt_submitted(text: String) -> void:
	forge_from_prompt(text)

func _on_forge_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	forge_from_prompt(_prompt_input.text if _prompt_input != null else "")

func _on_preset_clicked(p_text: String) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	forge_from_prompt(p_text)

func _on_contract_forged(contract: Dictionary, from_ai: bool, status_note: String) -> void:
	_is_loading = false
	if _forge_button != null:
		_forge_button.disabled = false
		_forge_button.text = "⚡ AI 锻造契约"
	_preview_contract = contract.duplicate(true)
	var prefix: String = "⚡ " if from_ai else "ℹ "
	_render_preview(_preview_contract, prefix + status_note)
	_refresh_equip_buttons()

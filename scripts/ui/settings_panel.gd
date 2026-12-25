class_name SettingsPanel
extends CanvasLayer
## 主菜单与暂停菜单通用的系统设置弹窗（BGM/SFX 音量滑条、一键静音、全屏/窗口化切换），实时驱动 AudioManager/DisplayServer 并持久化到 SaveManager。

signal closed()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var bgm_slider: HSlider = $Root/Center/Panel/VBox/BgmRow/BgmSlider
@onready var bgm_value_label: Label = $Root/Center/Panel/VBox/BgmRow/BgmValue
@onready var sfx_slider: HSlider = $Root/Center/Panel/VBox/SfxRow/SfxSlider
@onready var sfx_value_label: Label = $Root/Center/Panel/VBox/SfxRow/SfxValue
@onready var vfx_slider: HSlider = $Root/Center/Panel/VBox/VfxOpacityRow/VfxSlider
@onready var vfx_value_label: Label = $Root/Center/Panel/VBox/VfxOpacityRow/VfxValue
@onready var shake_slider: HSlider = $Root/Center/Panel/VBox/ShakeIntensityRow/ShakeSlider
@onready var shake_value_label: Label = $Root/Center/Panel/VBox/ShakeIntensityRow/ShakeValue
@onready var mute_toggle: CheckButton = $Root/Center/Panel/VBox/MuteRow/MuteToggle
@onready var fullscreen_toggle: CheckButton = $Root/Center/Panel/VBox/FullscreenRow/FullscreenToggle
@onready var close_button: Button = $Root/Center/Panel/VBox/CloseButton

var _is_open: bool = false
var _syncing_ui: bool = false
var _gemini_status_label: Label = null
var _gemini_key_input: LineEdit = null
var _gemini_model_option: OptionButton = null
var _gemini_test_button: Button = null
var _gemini_test_result_label: Label = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 98
	root_control.visible = false
	bgm_slider.value_changed.connect(_on_bgm_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	if vfx_slider != null:
		vfx_slider.value_changed.connect(_on_vfx_opacity_changed)
	if shake_slider != null:
		shake_slider.value_changed.connect(_on_shake_intensity_changed)
	mute_toggle.toggled.connect(_on_mute_toggled)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	close_button.pressed.connect(hide_settings)
	_style_settings_ui()
	_build_gemini_settings_section()
	if not GeminiDirector.config_changed.is_connected(_sync_gemini_ui):
		GeminiDirector.config_changed.connect(_sync_gemini_ui)
	if not GeminiDirector.connection_tested.is_connected(_on_gemini_connection_tested):
		GeminiDirector.connection_tested.connect(_on_gemini_connection_tested)
	_sync_from_save()

func _exit_tree() -> void:
	if GeminiDirector.config_changed.is_connected(_sync_gemini_ui):
		GeminiDirector.config_changed.disconnect(_sync_gemini_ui)
	if GeminiDirector.connection_tested.is_connected(_on_gemini_connection_tested):
		GeminiDirector.connection_tested.disconnect(_on_gemini_connection_tested)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			hide_settings()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_settings() -> void:
	_is_open = true
	_sync_from_save()
	root_control.visible = true
	close_button.grab_focus()

func hide_settings() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func _sync_from_save() -> void:
	_syncing_ui = true
	var bgm_pct: float = roundf(SaveManager.bgm_volume * 100.0)
	var sfx_pct: float = roundf(SaveManager.sfx_volume * 100.0)
	bgm_slider.value = bgm_pct
	sfx_slider.value = sfx_pct
	bgm_value_label.text = "%d%%" % int(bgm_pct)
	sfx_value_label.text = "%d%%" % int(sfx_pct)
	if vfx_slider != null and vfx_value_label != null:
		var vfx_pct: float = roundf(SaveManager.vfx_opacity * 100.0)
		vfx_slider.value = vfx_pct
		vfx_value_label.text = "%d%%" % int(vfx_pct)
	if shake_slider != null and shake_value_label != null:
		var shake_pct: float = roundf(SaveManager.camera_shake_intensity * 100.0)
		shake_slider.value = shake_pct
		shake_value_label.text = "%d%%" % int(shake_pct)
	mute_toggle.button_pressed = SaveManager.muted
	mute_toggle.text = "已静音" if SaveManager.muted else "声音正常"
	fullscreen_toggle.button_pressed = SaveManager.fullscreen
	fullscreen_toggle.text = "全屏" if SaveManager.fullscreen else "窗口化"
	_sync_gemini_ui()
	_syncing_ui = false

func _build_gemini_settings_section() -> void:
	var vbox: VBoxContainer = close_button.get_parent() as VBoxContainer
	if vbox == null:
		return
	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)
	vbox.move_child(sep, close_button.get_index())

	var box: VBoxContainer = VBoxContainer.new()
	box.name = "GeminiSection"
	box.add_theme_constant_override(&"separation", 8)
	vbox.add_child(box)
	vbox.move_child(box, close_button.get_index())

	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 10)
	box.add_child(head_row)

	var sec_title: Label = Label.new()
	sec_title.text = "🤖 Gemini AI 引擎"
	sec_title.add_theme_font_size_override(&"font_size", 17)
	sec_title.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
	head_row.add_child(sec_title)

	_gemini_status_label = Label.new()
	_gemini_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gemini_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gemini_status_label.add_theme_font_size_override(&"font_size", 12)
	_gemini_status_label.add_theme_color_override(&"font_color", Color(0.76, 0.88, 1.0, 0.92))
	head_row.add_child(_gemini_status_label)

	var key_row: HBoxContainer = HBoxContainer.new()
	key_row.add_theme_constant_override(&"separation", 8)
	box.add_child(key_row)

	_gemini_key_input = LineEdit.new()
	_gemini_key_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gemini_key_input.custom_minimum_size = Vector2(0.0, 36.0)
	_gemini_key_input.secret = true
	_gemini_key_input.placeholder_text = "输入 GEMINI_API_KEY（仅存本地 user://）"
	_gemini_key_input.add_theme_font_size_override(&"font_size", 14)
	_style_line_edit(_gemini_key_input)
	key_row.add_child(_gemini_key_input)

	var save_btn: Button = Button.new()
	save_btn.custom_minimum_size = Vector2(74.0, 36.0)
	save_btn.text = "保存"
	save_btn.add_theme_font_size_override(&"font_size", 14)
	CyberUITheme.apply_secondary_button(save_btn, CyberUITheme.EMERALD_NEON)
	save_btn.pressed.connect(_on_gemini_save_key_pressed)
	key_row.add_child(save_btn)

	var clear_btn: Button = Button.new()
	clear_btn.custom_minimum_size = Vector2(68.0, 36.0)
	clear_btn.text = "清除"
	clear_btn.add_theme_font_size_override(&"font_size", 14)
	CyberUITheme.apply_secondary_button(clear_btn, CyberUITheme.CORAL_NEON)
	clear_btn.pressed.connect(_on_gemini_clear_key_pressed)
	key_row.add_child(clear_btn)

	var model_row: HBoxContainer = HBoxContainer.new()
	model_row.add_theme_constant_override(&"separation", 10)
	box.add_child(model_row)

	var m_lbl: Label = Label.new()
	m_lbl.text = "模型选择"
	m_lbl.add_theme_font_size_override(&"font_size", 14)
	m_lbl.add_theme_color_override(&"font_color", Color(0.84, 0.90, 1.0, 1.0))
	model_row.add_child(m_lbl)

	_gemini_model_option = OptionButton.new()
	_gemini_model_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gemini_model_option.custom_minimum_size = Vector2(0.0, 36.0)
	for m_name: String in GeminiDirector.AVAILABLE_MODELS:
		_gemini_model_option.add_item(m_name)
	_style_option_button(_gemini_model_option)
	_gemini_model_option.item_selected.connect(_on_gemini_model_selected)
	model_row.add_child(_gemini_model_option)

	_gemini_test_button = Button.new()
	_gemini_test_button.custom_minimum_size = Vector2(126.0, 36.0)
	_gemini_test_button.text = "🔗 测试连通性"
	_gemini_test_button.add_theme_font_size_override(&"font_size", 13)
	CyberUITheme.apply_secondary_button(_gemini_test_button, CyberUITheme.CYAN_NEON)
	_gemini_test_button.pressed.connect(_on_gemini_test_pressed)
	model_row.add_child(_gemini_test_button)

	_gemini_test_result_label = Label.new()
	_gemini_test_result_label.add_theme_font_size_override(&"font_size", 12)
	_gemini_test_result_label.add_theme_color_override(&"font_color", Color(0.68, 0.78, 0.94, 0.9))
	_gemini_test_result_label.text = "提示：配置后将自动启用赛后毒舌锐评与实时 AI 梗王契约锻造。"
	box.add_child(_gemini_test_result_label)

func _sync_gemini_ui() -> void:
	if _gemini_status_label != null:
		_gemini_status_label.text = GeminiDirector.get_status_label_text()
	if _gemini_key_input != null and not _gemini_key_input.has_focus():
		_gemini_key_input.text = GeminiDirector.get_local_api_key()
	if _gemini_model_option != null:
		var idx: int = GeminiDirector.AVAILABLE_MODELS.find(GeminiDirector.get_model())
		if idx >= 0:
			_gemini_model_option.select(idx)

func _on_gemini_save_key_pressed() -> void:
	if _gemini_key_input == null:
		return
	GeminiDirector.set_local_api_key(_gemini_key_input.text, true)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _gemini_test_result_label != null:
		_gemini_test_result_label.text = "已保存到本地用户配置（user://gemini_local.cfg），点击「测试连通性」验证。"
		_gemini_test_result_label.add_theme_color_override(&"font_color", Color(0.42, 0.98, 0.68, 1.0))

func _on_gemini_clear_key_pressed() -> void:
	GeminiDirector.clear_local_api_key(true)
	if _gemini_key_input != null:
		_gemini_key_input.text = ""
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _gemini_test_result_label != null:
		_gemini_test_result_label.text = "已清除本地保存的 API Key。"
		_gemini_test_result_label.add_theme_color_override(&"font_color", Color(0.96, 0.78, 0.36, 1.0))

func _on_gemini_model_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= GeminiDirector.AVAILABLE_MODELS.size():
		return
	GeminiDirector.set_model(GeminiDirector.AVAILABLE_MODELS[index], true)

func _on_gemini_test_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _gemini_test_button != null:
		_gemini_test_button.disabled = true
	if _gemini_test_result_label != null:
		_gemini_test_result_label.text = "正在向 Gemini Interactions API v1 发送测试握手..."
		_gemini_test_result_label.add_theme_color_override(&"font_color", CyberUITheme.CYAN_NEON)
	GeminiDirector.test_connection()

func _on_gemini_connection_tested(ok: bool, message: String) -> void:
	if _gemini_test_button != null:
		_gemini_test_button.disabled = false
	if _gemini_test_result_label != null:
		_gemini_test_result_label.text = ("✅ " if ok else "⚠ ") + message
		_gemini_test_result_label.add_theme_color_override(
			&"font_color",
			Color(0.38, 0.98, 0.66, 1.0) if ok else Color(1.0, 0.56, 0.44, 1.0)
		)

func _on_bgm_changed(value: float) -> void:
	bgm_value_label.text = "%d%%" % int(roundf(value))
	if _syncing_ui:
		return
	SaveManager.set_bgm_volume(value / 100.0, true)

func _on_sfx_changed(value: float) -> void:
	sfx_value_label.text = "%d%%" % int(roundf(value))
	if _syncing_ui:
		return
	SaveManager.set_sfx_volume(value / 100.0, true)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.05)

func _on_vfx_opacity_changed(value: float) -> void:
	if vfx_value_label != null:
		vfx_value_label.text = "%d%%" % int(roundf(value))
	if _syncing_ui:
		return
	SaveManager.set_vfx_opacity(value / 100.0, true)

func _on_shake_intensity_changed(value: float) -> void:
	if shake_value_label != null:
		shake_value_label.text = "%d%%" % int(roundf(value))
	if _syncing_ui:
		return
	SaveManager.set_camera_shake_intensity(value / 100.0, true)

func _on_mute_toggled(toggled_on: bool) -> void:
	mute_toggle.text = "已静音" if toggled_on else "声音正常"
	if _syncing_ui:
		return
	SaveManager.set_muted(toggled_on, true)
	if not toggled_on:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)

func _style_settings_ui() -> void:
	if main_panel != null:
		CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.CYAN_NEON)
	if close_button != null:
		CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	var sliders: Array[HSlider] = [bgm_slider, sfx_slider, vfx_slider, shake_slider]
	for sl: HSlider in sliders:
		if sl == null:
			continue
		var track: StyleBoxFlat = StyleBoxFlat.new()
		track.bg_color = Color(0.11, 0.14, 0.24, 0.96)
		track.border_color = Color(0.28, 0.62, 0.86, 0.55)
		track.set_border_width_all(1)
		track.set_corner_radius_all(4)
		track.content_margin_top = 4.0
		track.content_margin_bottom = 4.0
		var fill: StyleBoxFlat = StyleBoxFlat.new()
		fill.bg_color = CyberUITheme.CYAN_NEON
		fill.set_corner_radius_all(4)
		var fill_hi: StyleBoxFlat = StyleBoxFlat.new()
		fill_hi.bg_color = CyberUITheme.GOLD_NEON
		fill_hi.set_corner_radius_all(4)
		sl.add_theme_stylebox_override(&"slider", track)
		sl.add_theme_stylebox_override(&"grabber_area", fill)
		sl.add_theme_stylebox_override(&"grabber_area_highlight", fill_hi)

func _style_line_edit(le: LineEdit) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.18, 0.96)
	normal.border_color = Color(0.28, 0.68, 0.90, 0.68)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var focused: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focused.border_color = CyberUITheme.CYAN_NEON
	focused.bg_color = Color(0.10, 0.13, 0.24, 0.98)
	le.add_theme_stylebox_override(&"normal", normal)
	le.add_theme_stylebox_override(&"focus", focused)
	le.add_theme_color_override(&"font_color", Color(0.95, 0.98, 1.0, 1.0))
	le.add_theme_color_override(&"font_placeholder_color", Color(0.56, 0.64, 0.78, 0.80))

func _style_option_button(opt: OptionButton) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.18, 0.96)
	normal.border_color = Color(0.28, 0.68, 0.90, 0.72)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.12, 0.15, 0.27, 0.98)
	hover.border_color = CyberUITheme.CYAN_NEON
	opt.add_theme_stylebox_override(&"normal", normal)
	opt.add_theme_stylebox_override(&"hover", hover)
	opt.add_theme_stylebox_override(&"pressed", hover)
	opt.add_theme_stylebox_override(&"focus", hover)
	opt.add_theme_color_override(&"font_color", Color(0.94, 0.97, 1.0, 1.0))
	opt.add_theme_color_override(&"font_hover_color", CyberUITheme.GOLD_NEON)

func _on_fullscreen_toggled(toggled_on: bool) -> void:
	fullscreen_toggle.text = "全屏" if toggled_on else "窗口化"
	if _syncing_ui:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	SaveManager.set_fullscreen(toggled_on, true)

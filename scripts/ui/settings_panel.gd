class_name SettingsPanel
extends CanvasLayer
## 主菜单与暂停菜单通用的系统设置弹窗（BGM/SFX 音量滑条、一键静音、全屏/窗口化切换），实时驱动 AudioManager/DisplayServer 并持久化到 SaveManager。

signal closed()

@onready var root_control: Control = $Root
@onready var bgm_slider: HSlider = $Root/Center/Panel/VBox/BgmRow/BgmSlider
@onready var bgm_value_label: Label = $Root/Center/Panel/VBox/BgmRow/BgmValue
@onready var sfx_slider: HSlider = $Root/Center/Panel/VBox/SfxRow/SfxSlider
@onready var sfx_value_label: Label = $Root/Center/Panel/VBox/SfxRow/SfxValue
@onready var vfx_slider: HSlider = $Root/Center/Panel/VBox/VfxOpacityRow/VfxSlider
@onready var vfx_value_label: Label = $Root/Center/Panel/VBox/VfxOpacityRow/VfxValue
@onready var mute_toggle: CheckButton = $Root/Center/Panel/VBox/MuteRow/MuteToggle
@onready var fullscreen_toggle: CheckButton = $Root/Center/Panel/VBox/FullscreenRow/FullscreenToggle
@onready var close_button: Button = $Root/Center/Panel/VBox/CloseButton

var _is_open: bool = false
var _syncing_ui: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 98
	root_control.visible = false
	bgm_slider.value_changed.connect(_on_bgm_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	if vfx_slider != null:
		vfx_slider.value_changed.connect(_on_vfx_opacity_changed)
	mute_toggle.toggled.connect(_on_mute_toggled)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	close_button.pressed.connect(hide_settings)
	_sync_from_save()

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
	mute_toggle.button_pressed = SaveManager.muted
	mute_toggle.text = "已静音" if SaveManager.muted else "已开启"
	fullscreen_toggle.button_pressed = SaveManager.fullscreen
	fullscreen_toggle.text = "全屏" if SaveManager.fullscreen else "窗口化"
	_syncing_ui = false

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

func _on_mute_toggled(toggled_on: bool) -> void:
	mute_toggle.text = "已静音" if toggled_on else "已开启"
	if _syncing_ui:
		return
	SaveManager.set_muted(toggled_on, true)
	if not toggled_on:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)

func _on_fullscreen_toggled(toggled_on: bool) -> void:
	fullscreen_toggle.text = "全屏" if toggled_on else "窗口化"
	if _syncing_ui:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	SaveManager.set_fullscreen(toggled_on, true)

class_name PauseMenu
extends CanvasLayer
## 正式战斗暂停菜单（Esc / 右上角暂停按钮呼出，经 TimeManager 暂停态隔离，内嵌通用系统设置弹窗）。

signal resume_requested()
signal restart_requested()
signal main_menu_requested()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var resume_button: Button = $Root/Center/Panel/VBox/ResumeButton
@onready var restart_button: Button = $Root/Center/Panel/VBox/RestartButton
@onready var settings_button: Button = $Root/Center/Panel/VBox/SettingsButton
@onready var main_menu_button: Button = $Root/Center/Panel/VBox/MainMenuButton
@onready var settings_panel: SettingsPanel = $SettingsPanel

var _is_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	root_control.visible = false
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_primary_button(resume_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(restart_button, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(settings_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(main_menu_button, CyberUITheme.CORAL_NEON)
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	if settings_panel != null and not settings_panel.closed.is_connected(_on_settings_closed):
		settings_panel.closed.connect(_on_settings_closed)

func is_open() -> bool:
	return _is_open

func is_settings_open() -> bool:
	return settings_panel != null and settings_panel.is_open()

func show_menu() -> void:
	_is_open = true
	root_control.visible = true
	resume_button.grab_focus()

func hide_menu() -> void:
	_is_open = false
	if settings_panel != null and settings_panel.is_open():
		settings_panel.hide_settings()
	root_control.visible = false

func _on_resume_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	resume_requested.emit()

func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	restart_requested.emit()

func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if settings_panel != null:
		settings_panel.show_settings()

func _on_settings_closed() -> void:
	if _is_open and resume_button != null:
		resume_button.grab_focus()

func _on_main_menu_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	main_menu_requested.emit()

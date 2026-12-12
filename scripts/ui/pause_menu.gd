class_name PauseMenu
extends CanvasLayer
## 正式战斗暂停菜单（Esc / 右上角暂停按钮呼出，经 TimeManager 暂停态隔离）。

signal resume_requested()
signal restart_requested()
signal main_menu_requested()

@onready var root_control: Control = $Root
@onready var resume_button: Button = $Root/Center/Panel/VBox/ResumeButton
@onready var restart_button: Button = $Root/Center/Panel/VBox/RestartButton
@onready var mute_button: Button = $Root/Center/Panel/VBox/MuteButton
@onready var main_menu_button: Button = $Root/Center/Panel/VBox/MainMenuButton

var _is_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	root_control.visible = false
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	mute_button.pressed.connect(_on_mute_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_refresh_mute_label()

func is_open() -> bool:
	return _is_open

func show_menu() -> void:
	_is_open = true
	_refresh_mute_label()
	root_control.visible = true
	resume_button.grab_focus()

func hide_menu() -> void:
	_is_open = false
	root_control.visible = false

func _on_resume_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	resume_requested.emit()

func _on_restart_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	restart_requested.emit()

func _on_mute_pressed() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	if not AudioManager.muted:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_refresh_mute_label()

func _on_main_menu_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	main_menu_requested.emit()

func _refresh_mute_label() -> void:
	if mute_button != null:
		mute_button.text = "音频：已静音 (点击恢复)" if AudioManager.muted else "音频：已开启 (点击静音)"

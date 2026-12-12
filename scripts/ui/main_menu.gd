class_name MainMenu
extends Control
## 赛博漫画风游戏主菜单（动态暗紫斜菱形网格背景 + Q 版主角展示 + 关卡模式切换/开始上班/音频切换/退出游戏）。

const ARENA_SCENE_PATH: String = "res://scenes/main/greybox_arena.tscn"

@onready var bg_canvas: Control = $BgCanvas
@onready var mascot_rect: TextureRect = $CenterWrap/Card/VBox/HeroRow/MascotFrame/MascotRect
@onready var start_button: Button = $CenterWrap/Card/VBox/Buttons/StartButton
@onready var mode_button: Button = $CenterWrap/Card/VBox/Buttons/ModeButton
@onready var mute_button: Button = $CenterWrap/Card/VBox/Buttons/MuteButton
@onready var quit_button: Button = $CenterWrap/Card/VBox/Buttons/QuitButton

var _bg_phase: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mascot_rect.texture = PlaceholderArt.get_player_portrait()
	bg_canvas.draw.connect(_on_bg_draw)
	start_button.pressed.connect(_on_start_pressed)
	if mode_button != null:
		mode_button.pressed.connect(_on_mode_pressed)
	mute_button.pressed.connect(_on_mute_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	_refresh_mode_label()
	_refresh_mute_label()
	start_button.grab_focus()

func _process(delta: float) -> void:
	_bg_phase += delta * 24.0
	if bg_canvas != null:
		bg_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
			_on_start_pressed()
			get_viewport().set_input_as_handled()

func _on_start_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)

func _on_mode_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	RunConfig.toggle_mode()
	_refresh_mode_label()

func _on_mute_pressed() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	if not AudioManager.muted:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_refresh_mute_label()

func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	get_tree().quit()

func _refresh_mode_label() -> void:
	if mode_button != null:
		mode_button.text = "关卡模式：" + RunConfig.get_mode_label()

func _refresh_mute_label() -> void:
	if mute_button != null:
		mute_button.text = "音频：已静音 (点击恢复)" if AudioManager.muted else "音频：已开启 (点击静音)"

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	bg_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color.from_hsv(0.71, 0.24, 0.14, 1.0), true)
	var step: float = 96.0
	var offset: float = fmod(_bg_phase, step)
	var seam: Color = Color(0.32, 0.22, 0.48, 0.26)
	var x: float = -sz.y - step + offset
	while x < sz.x + sz.y + step:
		bg_canvas.draw_line(Vector2(x, 0.0), Vector2(x + sz.y, sz.y), seam, 1.8)
		bg_canvas.draw_line(Vector2(x, sz.y), Vector2(x + sz.y, 0.0), seam, 1.8)
		x += step
	# 柔和霓虹光晕装饰
	bg_canvas.draw_circle(Vector2(sz.x * 0.22, sz.y * 0.28), 260.0, Color(0.24, 0.82, 1.0, 0.06))
	bg_canvas.draw_circle(Vector2(sz.x * 0.78, sz.y * 0.74), 300.0, Color(0.92, 0.24, 0.56, 0.07))

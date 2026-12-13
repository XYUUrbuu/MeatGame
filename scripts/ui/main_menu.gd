class_name MainMenu
extends Control
## 赛博漫画风游戏主菜单（动态暗紫斜菱形网格背景 + 生涯摘要 + Q 版主角展示 + 出击准备弹窗 / 职场天赋商店 / 梗王图鉴 / 系统设置）。

const ARENA_SCENE_PATH: String = "res://scenes/main/greybox_arena.tscn"

@onready var bg_canvas: Control = $BgCanvas
@onready var career_summary_label: Label = $CareerBar/CareerSummaryLabel
@onready var mascot_rect: TextureRect = $CenterWrap/Card/VBox/HeroRow/MascotFrame/MascotRect
@onready var start_button: Button = $CenterWrap/Card/VBox/Buttons/StartButton
@onready var shop_button: Button = $CenterWrap/Card/VBox/Buttons/ShopButton
@onready var codex_button: Button = $CenterWrap/Card/VBox/Buttons/CodexButton
@onready var mode_button: Button = $CenterWrap/Card/VBox/Buttons/ModeButton
@onready var settings_button: Button = $CenterWrap/Card/VBox/Buttons/SettingsButton
@onready var quit_button: Button = $CenterWrap/Card/VBox/Buttons/QuitButton
@onready var meta_shop_screen: MetaShopScreen = $MetaShopScreen
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var loadout_select_screen: LoadoutSelectScreen = $LoadoutSelectScreen
@onready var codex_screen: CodexScreen = $CodexScreen

var _bg_phase: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bg_canvas.draw.connect(_on_bg_draw)
	start_button.pressed.connect(_on_start_pressed)
	if shop_button != null:
		shop_button.pressed.connect(_on_shop_pressed)
	if codex_button != null:
		codex_button.pressed.connect(_on_codex_pressed)
	if mode_button != null:
		mode_button.pressed.connect(_on_mode_pressed)
	if settings_button != null:
		settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	if meta_shop_screen != null and not meta_shop_screen.closed.is_connected(_on_overlay_closed):
		meta_shop_screen.closed.connect(_on_overlay_closed)
	if settings_panel != null and not settings_panel.closed.is_connected(_on_overlay_closed):
		settings_panel.closed.connect(_on_overlay_closed)
	if loadout_select_screen != null:
		if not loadout_select_screen.closed.is_connected(_on_overlay_closed):
			loadout_select_screen.closed.connect(_on_overlay_closed)
		if not loadout_select_screen.launch_requested.is_connected(_launch_arena):
			loadout_select_screen.launch_requested.connect(_launch_arena)
	if codex_screen != null and not codex_screen.closed.is_connected(_on_overlay_closed):
		codex_screen.closed.connect(_on_overlay_closed)
	if not SaveManager.data_changed.is_connected(_refresh_career_summary):
		SaveManager.data_changed.connect(_refresh_career_summary)
	_refresh_mascot_portrait()
	_refresh_mode_label()
	_refresh_career_summary()
	start_button.grab_focus()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(_refresh_career_summary):
		SaveManager.data_changed.disconnect(_refresh_career_summary)

func _process(delta: float) -> void:
	_bg_phase += delta * 24.0
	if bg_canvas != null:
		bg_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if _has_open_overlay():
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
			_launch_arena()
			get_viewport().set_input_as_handled()

func _has_open_overlay() -> bool:
	if meta_shop_screen != null and meta_shop_screen.is_open():
		return true
	if settings_panel != null and settings_panel.is_open():
		return true
	if loadout_select_screen != null and loadout_select_screen.is_open():
		return true
	if codex_screen != null and codex_screen.is_open():
		return true
	return false

func _on_start_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if loadout_select_screen != null:
		loadout_select_screen.show_loadout()
	else:
		_launch_arena()

func _launch_arena() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)

func _on_shop_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if meta_shop_screen != null:
		meta_shop_screen.show_shop()

func _on_codex_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if codex_screen != null:
		codex_screen.show_codex(CodexScreen.TabKind.WEAPONS)

func _on_mode_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	RunConfig.toggle_mode()
	_refresh_mode_label()

func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if settings_panel != null:
		settings_panel.show_settings()

func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	get_tree().quit()

func _on_overlay_closed() -> void:
	_refresh_mascot_portrait()
	_refresh_mode_label()
	_refresh_career_summary()
	if start_button != null:
		start_button.grab_focus()

func _refresh_mascot_portrait() -> void:
	if mascot_rect != null:
		mascot_rect.texture = PlaceholderArt.get_character_portrait(int(RunConfig.selected_character))

func _refresh_mode_label() -> void:
	if mode_button != null:
		mode_button.text = "关卡模式：" + RunConfig.get_mode_label()

func _refresh_career_summary() -> void:
	if career_summary_label != null:
		career_summary_label.text = "累计金币：%d  |  Boss 击破：%d  |  已出勤：%d 局" % [
			SaveManager.total_gold,
			SaveManager.boss_kills,
			SaveManager.runs_played,
		]
	if shop_button != null:
		shop_button.text = "职场天赋 · 摸鱼商店（余额 %d）" % SaveManager.total_gold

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

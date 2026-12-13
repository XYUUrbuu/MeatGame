class_name MainMenu
extends Control
## 1920×1080 宽屏双栏赛博动漫海报级主界面。
##
## - 背景：深紫→深靛对角渐变 + 透视流动斜网格 + 漂浮霓虹粒子 + 超大斜体背景装饰字；
## - 左栏：双层阴影大标题 + 倾斜 STAGE 2 READY 徽章 + 主 CTA 立体按钮 + 2×2 次级霓虹按钮 + 底部快捷提示；
## - 右栏：悬浮生涯胶囊栏 + 旋转赛博全息光环展台（280×280 浮动 Q 版立绘）+ 角色快切左右箭头与当前关卡标签。

const ARENA_SCENE_PATH: String = "res://scenes/main/greybox_arena.tscn"

@onready var bg_canvas: Control = $BgCanvas
@onready var career_summary_label: Label = $CareerBar/CareerSummaryLabel
@onready var start_button: Button = $MainSplit/LeftColumn/NavStack/StartButton
@onready var shop_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/ShopButton
@onready var codex_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/CodexButton
@onready var settings_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/SettingsButton
@onready var quit_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/QuitButton
@onready var holo_canvas: Control = $MainSplit/RightColumn/HoloStage/HoloCanvas
@onready var mascot_rect: TextureRect = $MainSplit/RightColumn/HoloStage/MascotRect
@onready var prev_char_button: Button = $MainSplit/RightColumn/CharacterSwitchRow/PrevCharButton
@onready var next_char_button: Button = $MainSplit/RightColumn/CharacterSwitchRow/NextCharButton
@onready var char_title_label: Label = $MainSplit/RightColumn/CharacterSwitchRow/CharInfoCol/CharTitleLabel
@onready var char_name_label: Label = $MainSplit/RightColumn/CharacterSwitchRow/CharInfoCol/CharNameLabel
@onready var stage_info_label: Label = $MainSplit/RightColumn/StagePill/StageInfoLabel
@onready var meta_shop_screen: MetaShopScreen = $MetaShopScreen
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var loadout_select_screen: LoadoutSelectScreen = $LoadoutSelectScreen
@onready var codex_screen: CodexScreen = $CodexScreen

var _bg_phase: float = 0.0
var _mascot_base_top: float = -170.0
var _mascot_base_bottom: float = 110.0
var _active_accent: Color = CyberUITheme.CYAN_NEON

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_cyber_styles()
	bg_canvas.draw.connect(_on_bg_draw)
	holo_canvas.draw.connect(_on_holo_draw)
	start_button.pressed.connect(_on_start_pressed)
	shop_button.pressed.connect(_on_shop_pressed)
	codex_button.pressed.connect(_on_codex_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	prev_char_button.pressed.connect(_cycle_unlocked_character.bind(-1))
	next_char_button.pressed.connect(_cycle_unlocked_character.bind(1))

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
	if not SaveManager.data_changed.is_connected(_refresh_all):
		SaveManager.data_changed.connect(_refresh_all)

	_refresh_all()
	start_button.grab_focus()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(_refresh_all):
		SaveManager.data_changed.disconnect(_refresh_all)

func _process(delta: float) -> void:
	_bg_phase += delta
	if bg_canvas != null:
		bg_canvas.queue_redraw()
	if holo_canvas != null:
		holo_canvas.queue_redraw()
	if mascot_rect != null:
		var bob: float = sin(_bg_phase * 2.4) * 9.0
		mascot_rect.offset_top = _mascot_base_top + bob
		mascot_rect.offset_bottom = _mascot_base_bottom + bob

func _input(event: InputEvent) -> void:
	if _has_open_overlay():
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
			_launch_arena()
			get_viewport().set_input_as_handled()

## 快速在已解锁角色间循环切换预览（返回切换后的 CharacterId）。
func cycle_preview_character(step: int = 1) -> RunConfig.CharacterId:
	_cycle_unlocked_character(step)
	return RunConfig.selected_character

func _apply_cyber_styles() -> void:
	CyberUITheme.apply_primary_button(start_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(shop_button, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(codex_button, CyberUITheme.VIOLET_NEON)
	CyberUITheme.apply_secondary_button(settings_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(quit_button, CyberUITheme.CORAL_NEON)
	CyberUITheme.apply_secondary_button(prev_char_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(next_char_button, CyberUITheme.CYAN_NEON)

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

func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if settings_panel != null:
		settings_panel.show_settings()

func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	get_tree().quit()

func _on_overlay_closed() -> void:
	_refresh_all()
	if start_button != null:
		start_button.grab_focus()

func _cycle_unlocked_character(step: int) -> void:
	var unlocked_ids: Array[RunConfig.CharacterId] = []
	for cfg: Dictionary in RunConfig.get_all_character_configs():
		var ckey: String = String(cfg.get("key", ""))
		if SaveManager.is_character_unlocked(ckey):
			unlocked_ids.append(cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId)
	if unlocked_ids.size() <= 1:
		return
	var cur_idx: int = unlocked_ids.find(RunConfig.selected_character)
	if cur_idx < 0:
		cur_idx = 0
	var next_idx: int = posmod(cur_idx + step, unlocked_ids.size())
	RunConfig.selected_character = unlocked_ids[next_idx]
	AudioManager.play_sfx(&"sfx_ui_click", 0.05, 0.0, 0.03)
	_refresh_character_stage()

func _refresh_all() -> void:
	_refresh_career_summary()
	_refresh_character_stage()

func _refresh_career_summary() -> void:
	var total_codex_entries: int = CodexScreen.WEAPON_CODEX_PATHS.size() + LevelUpManager.DEFAULT_RELIC_PATHS.size()
	var discovered_total: int = SaveManager.discovered_weapons.size() + SaveManager.discovered_relics.size()
	if career_summary_label != null:
		career_summary_label.text = "金币 %d  |  Boss 击破 %d  |  图鉴 %d/%d" % [
			SaveManager.total_gold,
			SaveManager.boss_kills,
			mini(discovered_total, total_codex_entries),
			total_codex_entries,
		]
	if shop_button != null:
		shop_button.text = "⚡ 职场天赋 (%d)" % SaveManager.total_gold

func _refresh_character_stage() -> void:
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	var cid: RunConfig.CharacterId = RunConfig.selected_character
	var cfg: Dictionary = RunConfig.get_character_config(cid)
	_active_accent = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	if mascot_rect != null:
		mascot_rect.texture = PlaceholderArt.get_character_sprite(int(cid), 0)
	if char_title_label != null:
		char_title_label.text = "【%s】" % String(cfg.get("title", "社畜剑客"))
		char_title_label.add_theme_color_override(&"font_color", _active_accent)
	if char_name_label != null:
		char_name_label.text = String(cfg.get("name", "林加班"))
	var stg_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	if stage_info_label != null:
		var mode_short: String = "3分极速" if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M else "10分标准"
		stage_info_label.text = "当前战区：%s  |  %s" % [String(stg_cfg.get("name", "")), mode_short]
	var unlocked_cnt: int = 0
	for c: Dictionary in RunConfig.get_all_character_configs():
		if SaveManager.is_character_unlocked(String(c.get("key", ""))):
			unlocked_cnt += 1
	if prev_char_button != null:
		prev_char_button.disabled = unlocked_cnt <= 1
	if next_char_button != null:
		next_char_button.disabled = unlocked_cnt <= 1

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	# 深紫 → 深靛对角渐变底色
	var quad_pts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(sz.x, 0.0),
		Vector2(sz.x, sz.y),
		Vector2(0.0, sz.y),
	])
	var quad_cols: PackedColorArray = PackedColorArray([
		Color(0.11, 0.06, 0.19, 1.0),
		Color(0.06, 0.09, 0.21, 1.0),
		Color(0.03, 0.06, 0.15, 1.0),
		Color(0.08, 0.05, 0.16, 1.0),
	])
	bg_canvas.draw_polygon(quad_pts, quad_cols)

	# 透视流动斜向赛博网格
	var step: float = 92.0
	var flow: float = fmod(_bg_phase * 28.0, step)
	var line_col: Color = Color(0.32, 0.26, 0.56, 0.22)
	var accent_line: Color = Color(0.24, 0.86, 1.0, 0.10)
	var x: float = -sz.y - step + flow
	var idx: int = 0
	while x < sz.x + sz.y + step:
		bg_canvas.draw_line(Vector2(x, 0.0), Vector2(x + sz.y * 0.88, sz.y), accent_line if (idx % 4) == 0 else line_col, 1.8)
		bg_canvas.draw_line(Vector2(x, sz.y), Vector2(x + sz.y * 0.88, 0.0), line_col, 1.3)
		x += step
		idx += 1

	# 左右氛围光斑
	bg_canvas.draw_circle(Vector2(sz.x * 0.18, sz.y * 0.24), 340.0, Color(0.92, 0.18, 0.54, 0.07))
	bg_canvas.draw_circle(Vector2(sz.x * 0.74, sz.y * 0.48), 380.0, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.09))

	# 24 颗漂浮霓虹光点粒子
	for i: int in range(24):
		var seed_f: float = float(i) * 1.732
		var px: float = fposmod(sin(seed_f * 13.7) * 0.5 + 0.5 + _bg_phase * (0.008 + float(i % 4) * 0.003), 1.0) * sz.x
		var py: float = fposmod(cos(seed_f * 9.3) * 0.5 + 0.5 - _bg_phase * (0.015 + float(i % 5) * 0.005), 1.0) * sz.y
		var r: float = 2.0 + float(i % 4) * 1.3
		var pulse: float = 0.45 + 0.55 * sin(_bg_phase * 2.8 + seed_f)
		var p_col: Color = CyberUITheme.CYAN_NEON if (i % 3 == 0) else (CyberUITheme.MAGENTA_PRIMARY if (i % 3 == 1) else CyberUITheme.GOLD_NEON)
		bg_canvas.draw_circle(Vector2(px, py), r * 2.2, Color(p_col.r, p_col.g, p_col.b, 0.12 * pulse))
		bg_canvas.draw_circle(Vector2(px, py), r, Color(p_col.r, p_col.g, p_col.b, 0.65 * pulse))

func _on_holo_draw() -> void:
	var sz: Vector2 = holo_canvas.size
	var cx: float = sz.x * 0.5
	var base_y: float = sz.y * 0.78
	var beam_top_y: float = sz.y * 0.12
	var a: Color = _active_accent

	# 全息垂直扫描光束梯形
	var beam_pts: PackedVector2Array = PackedVector2Array([
		Vector2(cx - 115.0, beam_top_y),
		Vector2(cx + 115.0, beam_top_y),
		Vector2(cx + 178.0, base_y),
		Vector2(cx - 178.0, base_y),
	])
	var beam_cols: PackedColorArray = PackedColorArray([
		Color(a.r, a.g, a.b, 0.02),
		Color(a.r, a.g, a.b, 0.02),
		Color(a.r, a.g, a.b, 0.22),
		Color(a.r, a.g, a.b, 0.22),
	])
	holo_canvas.draw_polygon(beam_pts, beam_cols)

	# 缓慢上下扫描细光条
	var scan_t: float = fposmod(_bg_phase * 0.32, 1.0)
	var scan_y: float = lerpf(beam_top_y + 20.0, base_y - 24.0, scan_t)
	var scan_half_w: float = lerpf(118.0, 170.0, scan_t)
	holo_canvas.draw_line(
		Vector2(cx - scan_half_w, scan_y),
		Vector2(cx + scan_half_w, scan_y),
		Color(a.r, a.g, a.b, 0.42 * sin(scan_t * PI)),
		2.2
	)

	# 透视椭圆旋转赛博全息光环底座
	holo_canvas.draw_set_transform(Vector2(cx, base_y), 0.0, Vector2(1.0, 0.32))
	holo_canvas.draw_circle(Vector2.ZERO, 186.0, Color(a.r, a.g, a.b, 0.14))
	holo_canvas.draw_circle(Vector2.ZERO, 128.0, Color(a.r, a.g, a.b, 0.20))
	holo_canvas.draw_arc(Vector2.ZERO, 182.0, 0.0, TAU, 56, Color(a.r, a.g, a.b, 0.85), 4.0, true)
	var rot: float = _bg_phase * 0.9
	for seg_i: int in range(4):
		var start_a: float = rot + float(seg_i) * (TAU * 0.25)
		holo_canvas.draw_arc(Vector2.ZERO, 206.0, start_a, start_a + 0.85, 18, Color(1.0, 0.86, 0.30, 0.86), 5.0, true)
	holo_canvas.draw_arc(Vector2.ZERO, 146.0, -rot * 1.4, -rot * 1.4 + 2.2, 24, Color(0.96, 0.24, 0.62, 0.82), 3.6, true)
	holo_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

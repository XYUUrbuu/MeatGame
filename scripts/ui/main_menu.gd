class_name MainMenu
extends Control
## 商业级 1920×1080 赛博动漫街机海报主界面（ZZZ + Persona 5 + Hades 高张力视觉风格）。
##
## - 全屏定制赛博 Shader 动态背景（透视网格 / 半调漫画网点 / CRT 扫描线 / 体积光斑）；
## - 顶部 & 底部街机霓虹跑马灯警戒胶带（持续横向滚动梗标语与操作指引）；
## - 左栏：多层错位荧光品红阴影主标题 + 倾斜 VER 0.3 潮牌标签 + 条形码装饰 + 扫光主 CTA + 2×2 定制几何图标卡片按钮；
## - 右栏：悬浮生涯胶囊栏 + 旋转科技法阵/速度线/公转初始武器全息展台（320×320 呼吸浮动 Q 版立绘）+ 潮牌名牌卡与 3 圆点快切指示器。

const ARENA_SCENE_PATH: String = "res://scenes/main/greybox_arena.tscn"
const _TOP_TICKER_TEXT: String = "  //  OVERDRIVE 996  //  赛博春节不夜城开放  //  纯粹武器流模式  //  蝴蝶忍 & 波奇参战  //  老板查岗 123木头人  //  砍一刀 0.01% 金箱  //  橘福福参战  //  暴走奶龙驾到  //  VER 1.0 READY  "
const _BOTTOM_TICKER_TEXT: String = "  WASD 移动  //  SPACE 冲刺擦弹  //  Q · E 主动技能  //  R 觉醒奥义  //  K 召唤终局Boss  //  F3 调试浮层  //  ENTER 立即出击  "

@onready var bg_shader_rect: ColorRect = $BgShaderRect
@onready var bg_canvas: Control = $BgCanvas
@onready var top_ticker_canvas: Control = $TopTickerCanvas
@onready var bottom_ticker_canvas: Control = $BottomTickerCanvas
@onready var career_summary_label: Label = $CareerBar/CareerSummaryLabel
@onready var logo_block: VBoxContainer = $MainSplit/LeftColumn/LogoBlock
@onready var barcode_canvas: Control = $MainSplit/LeftColumn/LogoBlock/BarcodeCanvas
@onready var start_button_wrap: Control = $MainSplit/LeftColumn/NavStack/StartButtonWrap
@onready var start_button: Button = $MainSplit/LeftColumn/NavStack/StartButtonWrap/StartButton
@onready var start_sheen_canvas: Control = $MainSplit/LeftColumn/NavStack/StartButtonWrap/StartButton/StartSheenCanvas
@onready var secondary_grid: GridContainer = $MainSplit/LeftColumn/NavStack/SecondaryGrid
@onready var shop_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/ShopButton
@onready var codex_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/CodexButton
@onready var settings_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/SettingsButton
@onready var quit_button: Button = $MainSplit/LeftColumn/NavStack/SecondaryGrid/QuitButton
@onready var achievements_button: Button = $MainSplit/LeftColumn/NavStack/AchievementsButton
@onready var right_column: VBoxContainer = $MainSplit/RightColumn
@onready var holo_canvas: Control = $MainSplit/RightColumn/HoloStage/HoloCanvas
@onready var mascot_rect: TextureRect = $MainSplit/RightColumn/HoloStage/MascotRect
@onready var prev_char_button: Button = $MainSplit/RightColumn/NameplateCard/NameplateVBox/CharacterSwitchRow/PrevCharButton
@onready var next_char_button: Button = $MainSplit/RightColumn/NameplateCard/NameplateVBox/CharacterSwitchRow/NextCharButton
@onready var char_title_label: Label = $MainSplit/RightColumn/NameplateCard/NameplateVBox/CharacterSwitchRow/CharInfoCol/CharTitleLabel
@onready var char_name_label: Label = $MainSplit/RightColumn/NameplateCard/NameplateVBox/CharacterSwitchRow/CharInfoCol/CharNameLabel
@onready var dots_canvas: Control = $MainSplit/RightColumn/NameplateCard/NameplateVBox/CharacterSwitchRow/CharInfoCol/DotsCanvas
@onready var stage_info_label: Label = $MainSplit/RightColumn/NameplateCard/NameplateVBox/StageInfoLabel
@onready var meta_shop_screen: MetaShopScreen = $MetaShopScreen
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var loadout_select_screen: LoadoutSelectScreen = $LoadoutSelectScreen
@onready var codex_screen: CodexScreen = $CodexScreen
@onready var achievement_screen: AchievementScreen = $AchievementScreen

var _bg_phase: float = 0.0
var _switch_flash: float = 0.0
var _mascot_base_top: float = -182.0
var _mascot_base_bottom: float = 138.0
var _active_accent: Color = CyberUITheme.CYAN_NEON
var _orbit_weapon_icons: Array[Texture2D] = []
var _bg_shader_mat: ShaderMaterial = null
var _shop_sub_label: Label = null
var _codex_sub_label: Label = null
var _settings_sub_label: Label = null
var _quit_sub_label: Label = null
var _achievements_sub_label: Label = null
var _start_slide_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_bg_shader()
	_apply_cyber_styles()
	_decorate_secondary_cards()
	_wire_start_button_slide()

	bg_canvas.draw.connect(_on_bg_draw)
	top_ticker_canvas.draw.connect(_on_top_ticker_draw)
	bottom_ticker_canvas.draw.connect(_on_bottom_ticker_draw)
	barcode_canvas.draw.connect(_on_barcode_draw)
	start_sheen_canvas.draw.connect(_on_start_sheen_draw)
	holo_canvas.draw.connect(_on_holo_draw)
	dots_canvas.draw.connect(_on_dots_draw)

	start_button.pressed.connect(_on_start_pressed)
	shop_button.pressed.connect(_on_shop_pressed)
	codex_button.pressed.connect(_on_codex_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	if achievements_button != null:
		achievements_button.pressed.connect(_on_achievements_pressed)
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
	if achievement_screen != null and not achievement_screen.closed.is_connected(_on_overlay_closed):
		achievement_screen.closed.connect(_on_overlay_closed)
	if not SaveManager.data_changed.is_connected(_refresh_all):
		SaveManager.data_changed.connect(_refresh_all)

	_refresh_all()
	_play_entrance_animations()
	start_button.grab_focus()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(_refresh_all):
		SaveManager.data_changed.disconnect(_refresh_all)

func _process(delta: float) -> void:
	_bg_phase += delta
	if _switch_flash > 0.0:
		_switch_flash = maxf(_switch_flash - delta * 2.8, 0.0)
	if bg_canvas != null:
		bg_canvas.queue_redraw()
	if top_ticker_canvas != null:
		top_ticker_canvas.queue_redraw()
	if bottom_ticker_canvas != null:
		bottom_ticker_canvas.queue_redraw()
	if start_sheen_canvas != null:
		start_sheen_canvas.queue_redraw()
	if holo_canvas != null:
		holo_canvas.queue_redraw()
	if mascot_rect != null:
		var bob: float = sin(_bg_phase * 2.5) * 9.0
		mascot_rect.offset_top = _mascot_base_top + bob
		mascot_rect.offset_bottom = _mascot_base_bottom + bob
		mascot_rect.rotation = sin(_bg_phase * 1.8) * 0.032

func _input(event: InputEvent) -> void:
	if _has_open_overlay():
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused == null or focused == start_button:
				_launch_arena()
				get_viewport().set_input_as_handled()

## 返回主界面背景所使用的 ShaderMaterial（供自动化测试校验着色器加载状态）。
func get_bg_shader_material() -> ShaderMaterial:
	return _bg_shader_mat

## 快速在已解锁角色间循环切换预览（返回切换后的 CharacterId，并播放弹性缩放与霓虹闪光动效）。
func cycle_preview_character(step: int = 1) -> RunConfig.CharacterId:
	_cycle_unlocked_character(step)
	return RunConfig.selected_character

func _setup_bg_shader() -> void:
	_bg_shader_mat = CyberUITheme.create_menu_bg_material(CyberUITheme.CYAN_NEON, CyberUITheme.MAGENTA_PRIMARY, 0.68)
	if bg_shader_rect != null and _bg_shader_mat != null:
		bg_shader_rect.material = _bg_shader_mat

func _apply_cyber_styles() -> void:
	CyberUITheme.apply_primary_button(start_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(shop_button, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_secondary_button(codex_button, CyberUITheme.VIOLET_NEON)
	CyberUITheme.apply_secondary_button(settings_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(quit_button, CyberUITheme.CORAL_NEON)
	if achievements_button != null:
		CyberUITheme.apply_secondary_button(achievements_button, CyberUITheme.EMERALD_NEON)
	CyberUITheme.apply_secondary_button(prev_char_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(next_char_button, CyberUITheme.CYAN_NEON)
	var career_bar: Control = get_node_or_null(^"CareerBar") as Control
	if career_bar != null:
		CyberUITheme.apply_glass_panel(career_bar, CyberUITheme.GOLD_NEON, 14)
	var nameplate_card: Control = get_node_or_null(^"MainSplit/RightColumn/NameplateCard") as Control
	if nameplate_card != null:
		CyberUITheme.apply_glass_panel(nameplate_card, CyberUITheme.CYAN_NEON, 14)
	for lbl: Label in [char_title_label, char_name_label, stage_info_label, career_summary_label]:
		if lbl != null:
			lbl.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
			lbl.add_theme_constant_override(&"outline_size", 5)

func _wire_start_button_slide() -> void:
	start_button.mouse_entered.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.02, -8.0, 0.04)
		_tween_start_x(10.0)
	)
	start_button.mouse_exited.connect(func() -> void:
		_tween_start_x(0.0)
	)

func _tween_start_x(target_x: float) -> void:
	if _start_slide_tween != null and _start_slide_tween.is_valid():
		_start_slide_tween.kill()
	if not is_inside_tree():
		start_button.position.x = target_x
		return
	_start_slide_tween = create_tween()
	_start_slide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_start_slide_tween.set_trans(Tween.TRANS_BACK)
	_start_slide_tween.set_ease(Tween.EASE_OUT)
	_start_slide_tween.tween_property(start_button, ^"position:x", target_x, 0.14)

func _decorate_secondary_cards() -> void:
	_shop_sub_label = _populate_card_button(shop_button, "UPGRADES", "职场天赋", "余额 0 G", CyberUITheme.GOLD_NEON, 0)
	_codex_sub_label = _populate_card_button(codex_button, "CODEX", "梗王图鉴", "已收录 0 项", CyberUITheme.VIOLET_NEON, 1)
	_settings_sub_label = _populate_card_button(settings_button, "CONFIG", "系统设置", "音量 · 画面", CyberUITheme.CYAN_NEON, 2)
	_quit_sub_label = _populate_card_button(quit_button, "EXIT", "退出游戏", "安全保存退出", CyberUITheme.CORAL_NEON, 3)
	if achievements_button != null:
		_achievements_sub_label = _populate_card_button(achievements_button, "ACHIEVEMENTS", "梗王成就墙", "已解锁 0 / 12", CyberUITheme.EMERALD_NEON, 4)

func _populate_card_button(
	btn: Button,
	eng_tag: String,
	cn_title: String,
	sub_text: String,
	accent: Color,
	icon_kind: int
) -> Label:
	btn.text = ""
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 14)
	margin.add_theme_constant_override(&"margin_right", 12)
	margin.add_theme_constant_override(&"margin_top", 10)
	margin.add_theme_constant_override(&"margin_bottom", 10)
	btn.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override(&"separation", 12)
	margin.add_child(hbox)

	var badge_icon: Control = Control.new()
	badge_icon.custom_minimum_size = Vector2(46.0, 46.0)
	badge_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_icon.draw.connect(_draw_card_geometric_icon.bind(badge_icon, icon_kind, accent))
	hbox.add_child(badge_icon)

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 2)
	hbox.add_child(col)

	var eng_lbl: Label = Label.new()
	eng_lbl.text = eng_tag
	eng_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eng_lbl.add_theme_font_size_override(&"font_size", 11)
	eng_lbl.add_theme_color_override(&"font_color", accent)
	col.add_child(eng_lbl)

	var title_lbl: Label = Label.new()
	title_lbl.text = cn_title
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override(&"font_size", 20)
	title_lbl.add_theme_color_override(&"font_color", Color.WHITE)
	title_lbl.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
	title_lbl.add_theme_constant_override(&"outline_size", 4)
	col.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = sub_text
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_font_size_override(&"font_size", 12)
	sub_lbl.add_theme_color_override(&"font_color", Color(0.76, 0.84, 0.96, 0.88))
	col.add_child(sub_lbl)

	var bracket_overlay: Control = Control.new()
	bracket_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	bracket_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bracket_overlay.draw.connect(func() -> void:
		var r: Rect2 = Rect2(Vector2(6.0, 5.0), bracket_overlay.size - Vector2(12.0, 10.0))
		CyberUITheme.draw_corner_brackets(bracket_overlay, r, Color(accent.r, accent.g, accent.b, 0.72), 9.0, 1.8)
	)
	btn.add_child(bracket_overlay)
	return sub_lbl

func _draw_card_geometric_icon(canvas: Control, kind: int, accent: Color) -> void:
	var c: Vector2 = canvas.size * 0.5
	var bg_hex: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var a: float = -PI * 0.5 + float(i) * (TAU / 6.0)
		bg_hex.append(c + Vector2.from_angle(a) * 21.0)
	canvas.draw_colored_polygon(bg_hex, Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.24, 0.95))
	var outline: PackedVector2Array = bg_hex.duplicate()
	outline.append(bg_hex[0])
	canvas.draw_polyline(outline, accent, 2.2, true)

	match kind:
		0: # 闪电徽章（职场天赋）
			var bolt: PackedVector2Array = PackedVector2Array([
				c + Vector2(2.0, -13.0),
				c + Vector2(-8.0, 1.0),
				c + Vector2(-1.0, 1.0),
				c + Vector2(-4.0, 13.0),
				c + Vector2(9.0, -2.0),
				c + Vector2(1.0, -2.0),
			])
			canvas.draw_colored_polygon(bolt, accent)
		1: # 双页书本/芯片（梗王图鉴）
			canvas.draw_rect(Rect2(c + Vector2(-11.0, -9.0), Vector2(9.0, 18.0)), accent, false, 2.2)
			canvas.draw_rect(Rect2(c + Vector2(2.0, -9.0), Vector2(9.0, 18.0)), accent, false, 2.2)
			canvas.draw_line(c + Vector2(-8.0, -3.0), c + Vector2(-4.0, -3.0), Color.WHITE, 2.0)
			canvas.draw_line(c + Vector2(5.0, -3.0), c + Vector2(9.0, -3.0), Color.WHITE, 2.0)
		2: # 机械齿轮（系统设置）
			canvas.draw_arc(c, 8.5, 0.0, TAU, 20, accent, 3.0, true)
			canvas.draw_circle(c, 3.5, Color.WHITE)
			for i: int in range(6):
				var ang: float = float(i) * (TAU / 6.0)
				canvas.draw_line(c + Vector2.from_angle(ang) * 9.5, c + Vector2.from_angle(ang) * 14.0, accent, 3.0)
		4: # 奖杯星标（梗王成就墙）
			var cup: PackedVector2Array = PackedVector2Array([
				c + Vector2(-10.0, -11.0),
				c + Vector2(10.0, -11.0),
				c + Vector2(6.0, 2.0),
				c + Vector2(-6.0, 2.0),
			])
			canvas.draw_colored_polygon(cup, accent)
			canvas.draw_line(c + Vector2(0.0, 2.0), c + Vector2(0.0, 10.0), accent, 3.2)
			canvas.draw_line(c + Vector2(-8.0, 11.0), c + Vector2(8.0, 11.0), Color.WHITE, 3.0)
		_: # 电源/退出箭标（退出游戏）
			canvas.draw_arc(c, 9.5, -PI * 0.22, PI * 1.22, 20, accent, 2.8, true)
			canvas.draw_line(c + Vector2(0.0, -13.0), c + Vector2(0.0, -2.0), Color.WHITE, 3.0)

func _play_entrance_animations() -> void:
	if not is_inside_tree():
		return
	var targets: Array[Control] = [logo_block, start_button_wrap, secondary_grid, right_column]
	for i: int in range(targets.size()):
		var ctrl: Control = targets[i]
		if ctrl == null:
			continue
		ctrl.scale = Vector2(0.95, 0.95)
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		if i > 0:
			tw.tween_interval(0.06 * float(i))
		tw.tween_property(ctrl, ^"scale", Vector2.ONE, 0.28)

func _has_open_overlay() -> bool:
	if meta_shop_screen != null and meta_shop_screen.is_open():
		return true
	if settings_panel != null and settings_panel.is_open():
		return true
	if loadout_select_screen != null and loadout_select_screen.is_open():
		return true
	if codex_screen != null and codex_screen.is_open():
		return true
	if achievement_screen != null and achievement_screen.is_open():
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
	TimeManager.reset()
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)

func _on_shop_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if meta_shop_screen != null:
		meta_shop_screen.show_shop()

func _on_codex_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if codex_screen != null:
		codex_screen.show_codex()

func _on_achievements_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if achievement_screen != null:
		achievement_screen.show_achievements()

func _on_settings_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if settings_panel != null:
		settings_panel.show_settings()

func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	SaveManager.save_now()
	get_tree().quit(0)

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
	if unlocked_ids.is_empty():
		return
	var cur_idx: int = unlocked_ids.find(RunConfig.selected_character)
	if cur_idx < 0:
		cur_idx = 0
	var next_idx: int = posmod(cur_idx + step, unlocked_ids.size())
	RunConfig.selected_character = unlocked_ids[next_idx]
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_switch_flash = 1.0
	_refresh_all()
	_play_character_switch_pop()

func _play_character_switch_pop() -> void:
	if mascot_rect == null or not is_inside_tree():
		return
	mascot_rect.scale = Vector2(0.82, 1.14)
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(mascot_rect, ^"scale", Vector2.ONE, 0.24)

func _refresh_all() -> void:
	_refresh_career_bar()
	_refresh_character_showcase()
	if dots_canvas != null:
		dots_canvas.queue_redraw()
	if barcode_canvas != null:
		barcode_canvas.queue_redraw()

func _refresh_career_bar() -> void:
	var codex_total: int = SaveManager.discovered_weapons.size() + SaveManager.discovered_relics.size()
	if career_summary_label != null:
		career_summary_label.text = "💰 金币 %d   |   👑 Boss 击破 %d   |   📖 图鉴收录 %d" % [
			SaveManager.total_gold,
			SaveManager.boss_kills,
			codex_total,
		]
	if _shop_sub_label != null:
		_shop_sub_label.text = "余额 %d 金币" % SaveManager.total_gold
	if _codex_sub_label != null:
		_codex_sub_label.text = "已点亮 %d 项" % codex_total
	if _achievements_sub_label != null:
		_achievements_sub_label.text = "已解锁 %d / %d · 领奖 %dG" % [
			SaveManager.get_unlocked_achievement_count(),
			SaveManager.ACHIEVEMENT_CATALOG.size(),
			SaveManager.get_total_achievement_gold(),
		]
	if _settings_sub_label != null:
		_settings_sub_label.text = "静音开启" if SaveManager.muted else "BGM %.0f%% · SFX %.0f%%" % [SaveManager.bgm_volume * 100.0, SaveManager.sfx_volume * 100.0]

func _refresh_character_showcase() -> void:
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	var cid: RunConfig.CharacterId = RunConfig.selected_character
	var cfg: Dictionary = RunConfig.get_character_config(cid)
	_active_accent = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	if _bg_shader_mat != null:
		_bg_shader_mat.set_shader_parameter(&"accent_cyan", _active_accent)
	var nameplate_card: Control = get_node_or_null(^"MainSplit/RightColumn/NameplateCard") as Control
	if nameplate_card != null:
		CyberUITheme.apply_glass_panel(nameplate_card, _active_accent, 14)

	if mascot_rect != null:
		mascot_rect.texture = PlaceholderArt.get_character_sprite(int(cid), 0)
	var role_blurb: String = "虫柱剑舞 · 均衡双持"
	if cid == RunConfig.CharacterId.JUAN_AQIANG:
		role_blurb = "社恐疾走 · 粉红弹幕"
	elif cid == RunConfig.CharacterId.CYBER_MONK:
		role_blurb = "厚血范围 · 功德清屏"
	elif cid == RunConfig.CharacterId.JU_FUFU:
		role_blurb = "萌虎爆发 · 虎破连击"
	if char_title_label != null:
		char_title_label.text = "【%s】 · %s" % [String(cfg.get("title", "虫柱剑士")), role_blurb]
		char_title_label.add_theme_color_override(&"font_color", _active_accent)
	if char_name_label != null:
		char_name_label.text = String(cfg.get("name", "蝴蝶忍"))

	_orbit_weapon_icons.clear()
	var start_list: Array = cfg.get("starting_weapons", []) as Array
	for item_var: Variant in start_list:
		if item_var is Dictionary:
			var wid: StringName = StringName((item_var as Dictionary).get("id", &"W01"))
			var icon_tex: Texture2D = PlaceholderArt.resolve_item_icon(wid, 1)
			if icon_tex != null:
				_orbit_weapon_icons.append(icon_tex)
	if _orbit_weapon_icons.size() == 1:
		_orbit_weapon_icons.append(_orbit_weapon_icons[0])

	var unlocked_cnt: int = 0
	for c: Dictionary in RunConfig.get_all_character_configs():
		if SaveManager.is_character_unlocked(String(c.get("key", ""))):
			unlocked_cnt += 1
	var can_cycle: bool = unlocked_cnt > 1
	if prev_char_button != null:
		prev_char_button.disabled = not can_cycle
	if next_char_button != null:
		next_char_button.disabled = not can_cycle

	var stg_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	if stage_info_label != null:
		stage_info_label.text = "当前战区：%s  |  %s" % [
			String(stg_cfg.get("name", "第一关 · 赛博加班写字楼")),
			RunConfig.get_mode_label(),
		]

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	# 左侧半透明超大斜切装饰水印
	var font: Font = ThemeDB.fallback_font
	bg_canvas.draw_set_transform(Vector2(28.0, sz.y * 0.72), -0.14, Vector2.ONE)
	bg_canvas.draw_string(font, Vector2.ZERO, "OVERDRIVE // 996", HORIZONTAL_ALIGNMENT_LEFT, -1, 132, Color(0.96, 0.20, 0.62, 0.045))
	bg_canvas.draw_string(font, Vector2(18.0, 96.0), "MEME SURVIVOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Color(0.20, 0.92, 1.0, 0.04))
	bg_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 26 个缓慢漂移的霓虹菱形微粒
	for p: int in range(26):
		var seed_f: float = float(p) * 1.732
		var px: float = fmod((seed_f * 241.0 + _bg_phase * (14.0 + float(p % 4) * 5.0)), sz.x + 80.0) - 40.0
		var py: float = fmod((seed_f * 137.0 - _bg_phase * (11.0 + float(p % 3) * 4.5) + sz.y * 2.0), sz.y)
		var r: float = 2.0 + float(p % 3) * 1.4
		var pcol: Color = CyberUITheme.CYAN_NEON if (p % 2 == 0) else CyberUITheme.MAGENTA_PRIMARY
		pcol.a = 0.22 + 0.16 * sin(_bg_phase * 2.1 + seed_f)
		bg_canvas.draw_circle(Vector2(px, py), r, pcol)

func _on_top_ticker_draw() -> void:
	var sz: Vector2 = top_ticker_canvas.size
	if sz.x <= 10.0 or sz.y <= 4.0:
		return
	top_ticker_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.02, 0.07, 0.94), true)
	# 上下黑黄街头警戒斜纹细带
	var stripe_step: float = 26.0
	var offset_s: float = fmod(_bg_phase * 38.0, stripe_step)
	var sx: float = -stripe_step + offset_s
	while sx < sz.x + stripe_step:
		top_ticker_canvas.draw_line(Vector2(sx, sz.y - 5.0), Vector2(sx + 12.0, sz.y), CyberUITheme.GOLD_NEON, 4.0)
		sx += stripe_step
	top_ticker_canvas.draw_line(Vector2(0.0, sz.y - 1.0), Vector2(sz.x, sz.y - 1.0), CyberUITheme.GOLD_NEON, 2.0)

	# 横向无限滚动梗标语跑马灯（按字体真实像素宽度计算步长，杜绝重影叠字）
	var font: Font = ThemeDB.fallback_font
	var text_w: float = font.get_string_size(_TOP_TICKER_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var chunk_w: float = maxf(text_w + 28.0, 1200.0)
	var scroll_x: float = -fmod(_bg_phase * 84.0, chunk_w)
	var reps: int = int(ceilf((sz.x + chunk_w) / chunk_w)) + 1
	for rep: int in range(reps):
		var x_pos: float = scroll_x + float(rep) * chunk_w
		top_ticker_canvas.draw_string(
			font,
			Vector2(x_pos, 25.0),
			_TOP_TICKER_TEXT,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			15,
			Color(1.0, 0.90, 0.30, 0.96)
		)

func _on_bottom_ticker_draw() -> void:
	var sz: Vector2 = bottom_ticker_canvas.size
	if sz.x <= 10.0 or sz.y <= 4.0:
		return
	bottom_ticker_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.03, 0.08, 0.92), true)
	bottom_ticker_canvas.draw_line(Vector2(0.0, 1.0), Vector2(sz.x, 1.0), Color(0.20, 0.92, 1.0, 0.72), 2.0)
	var font: Font = ThemeDB.fallback_font
	var text_w: float = font.get_string_size(_BOTTOM_TICKER_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var chunk_w: float = maxf(text_w + 32.0, 960.0)
	var scroll_x: float = fmod(_bg_phase * 56.0, chunk_w) - chunk_w
	var reps: int = int(ceilf((sz.x + chunk_w * 2.0) / chunk_w)) + 1
	for rep: int in range(reps):
		var x_pos: float = scroll_x + float(rep) * chunk_w
		bottom_ticker_canvas.draw_string(
			font,
			Vector2(x_pos, 23.0),
			_BOTTOM_TICKER_TEXT,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.76, 0.92, 1.0, 0.90)
		)

func _on_barcode_draw() -> void:
	var sz: Vector2 = barcode_canvas.size
	if sz.x <= 10.0:
		return
	# 左侧赛博条形码装饰 + 右侧副标题斜切条
	var x: float = 2.0
	var widths: Array[float] = [4.0, 2.0, 6.0, 2.0, 3.0, 5.0, 2.0, 2.0, 5.0, 3.0, 6.0, 2.0, 4.0, 2.0]
	for i: int in range(widths.size()):
		var bw: float = widths[i]
		var col: Color = CyberUITheme.CYAN_NEON if (i % 3 != 0) else CyberUITheme.GOLD_NEON
		col.a = 0.85
		barcode_canvas.draw_rect(Rect2(x, 4.0, bw, 18.0), col, true)
		x += bw + 3.0
	barcode_canvas.draw_line(Vector2(x + 8.0, 13.0), Vector2(x + 62.0, 13.0), CyberUITheme.MAGENTA_PRIMARY, 3.0)
	var font: Font = ThemeDB.fallback_font
	barcode_canvas.draw_string(
		font,
		Vector2(x + 72.0, 18.0),
		"DIMENSION OVERDRIVE // 996 SURVIVOR ARCADE",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		13,
		Color(0.84, 0.90, 1.0, 0.84)
	)

func _on_start_sheen_draw() -> void:
	var sz: Vector2 = start_sheen_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	# 周期性斜向高光扫光动效 + 四角霓虹角标括号
	var cycle: float = fmod(_bg_phase * 0.72, 2.6)
	if cycle < 0.85:
		var u: float = cycle / 0.85
		var cx: float = lerpf(-80.0, sz.x + 80.0, u)
		var sheen: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 28.0, 0.0),
			Vector2(cx + 16.0, 0.0),
			Vector2(cx - 18.0, sz.y),
			Vector2(cx - 62.0, sz.y),
		])
		start_sheen_canvas.draw_colored_polygon(sheen, Color(1.0, 0.98, 0.92, 0.28))
	CyberUITheme.draw_corner_brackets(
		start_sheen_canvas,
		Rect2(Vector2(8.0, 7.0), sz - Vector2(16.0, 14.0)),
		CyberUITheme.GOLD_NEON,
		13.0,
		2.4
	)

func _on_holo_draw() -> void:
	var sz: Vector2 = holo_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	var center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.50)
	var base_y: float = sz.y * 0.82
	var base_center: Vector2 = Vector2(sz.x * 0.5, base_y)

	# 1. 漫画爆发速度线背板（围绕角色放射）
	var ray_count: int = 22
	for r_i: int in range(ray_count):
		var ang: float = (TAU * float(r_i) / float(ray_count)) + _bg_phase * 0.14
		var inner_r: float = 112.0 + float(r_i % 3) * 16.0
		var outer_r: float = 228.0 + float((r_i + 1) % 3) * 24.0
		var ray_col: Color = _active_accent if (r_i % 2 == 0) else CyberUITheme.MAGENTA_PRIMARY
		ray_col.a = 0.14 + 0.08 * sin(_bg_phase * 3.0 + float(r_i))
		holo_canvas.draw_line(
			center + Vector2.from_angle(ang) * inner_r,
			center + Vector2.from_angle(ang) * outer_r,
			ray_col,
			2.4
		)

	# 1.5 主题色柔和背光光晕（随选中主角主题色实时呼吸联动）
	var halo_pulse: float = 0.86 + 0.14 * sin(_bg_phase * 2.2)
	holo_canvas.draw_circle(center, 186.0 * halo_pulse, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.14))
	holo_canvas.draw_circle(center, 128.0 * halo_pulse, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.18))

	# 2. 中央全息多边形魔法阵背环
	var hex_r: float = 162.0
	var hex_pts: PackedVector2Array = PackedVector2Array()
	for h_i: int in range(6):
		var ha: float = _bg_phase * 0.42 + float(h_i) * (TAU / 6.0)
		hex_pts.append(center + Vector2.from_angle(ha) * hex_r)
	holo_canvas.draw_colored_polygon(hex_pts, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.08))
	var hex_loop: PackedVector2Array = hex_pts.duplicate()
	hex_loop.append(hex_pts[0])
	holo_canvas.draw_polyline(hex_loop, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.52), 2.2, true)
	holo_canvas.draw_arc(center, hex_r + 16.0, 0.0, TAU, 56, Color(1.0, 0.86, 0.24, 0.34), 1.8, true)

	# 3. 底座透视旋转全息光环 + 上升扫描光柱
	var beam_pts: PackedVector2Array = PackedVector2Array([
		base_center + Vector2(-132.0, 0.0),
		base_center + Vector2(132.0, 0.0),
		Vector2(sz.x * 0.5 + 178.0, sz.y * 0.08),
		Vector2(sz.x * 0.5 - 178.0, sz.y * 0.08),
	])
	holo_canvas.draw_colored_polygon(beam_pts, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.08))

	holo_canvas.draw_set_transform(base_center, 0.0, Vector2(1.0, 0.32))
	holo_canvas.draw_circle(Vector2.ZERO, 180.0, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.14))
	holo_canvas.draw_arc(Vector2.ZERO, 178.0, 0.0, TAU, 56, Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.86), 3.4, true)
	holo_canvas.draw_arc(Vector2.ZERO, 134.0, 0.0, TAU, 48, Color(1.0, 0.86, 0.28, 0.72), 2.4, true)
	var spin: float = _bg_phase * 0.95
	for seg: int in range(4):
		var a0: float = spin + float(seg) * (TAU * 0.25)
		holo_canvas.draw_arc(Vector2.ZERO, 156.0, a0, a0 + 0.82, 18, Color(1.0, 1.0, 1.0, 0.88), 3.8, true)
	holo_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 环绕角色缓缓公转的初始武器徽标
	var icon_cnt: int = _orbit_weapon_icons.size()
	for i: int in range(icon_cnt):
		var tex: Texture2D = _orbit_weapon_icons[i]
		if tex == null:
			continue
		var orb_ang: float = _bg_phase * 0.85 + float(i) * (TAU / float(maxi(icon_cnt, 1)))
		var orb_pos: Vector2 = center + Vector2(cos(orb_ang) * 196.0, sin(orb_ang) * 76.0 - 16.0)
		var tile_rect: Rect2 = Rect2(orb_pos - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
		holo_canvas.draw_rect(Rect2(tile_rect.position + Vector2(4.0, 4.0), tile_rect.size), CyberUITheme.HARD_SHADOW, true)
		holo_canvas.draw_rect(tile_rect, Color(0.06, 0.07, 0.15, 0.94), true)
		holo_canvas.draw_texture_rect(tex, Rect2(orb_pos - Vector2(20.0, 20.0), Vector2(40.0, 40.0)), false)
		holo_canvas.draw_rect(tile_rect, _active_accent, false, 2.4)

	# 5. 切换角色时的霓虹闪光波环
	if _switch_flash > 0.01:
		var fr: float = lerpf(80.0, 240.0, 1.0 - _switch_flash)
		holo_canvas.draw_arc(center, fr, 0.0, TAU, 48, Color(1.0, 0.96, 0.72, _switch_flash * 0.9), 5.0 * _switch_flash, true)

func _on_dots_draw() -> void:
	var sz: Vector2 = dots_canvas.size
	var configs: Array[Dictionary] = RunConfig.get_all_character_configs()
	var count: int = configs.size()
	if count <= 0:
		return
	var spacing: float = 24.0
	var start_x: float = (sz.x - spacing * float(count - 1)) * 0.5
	var cy: float = sz.y * 0.5
	for i: int in range(count):
		var cfg: Dictionary = configs[i]
		var cid: RunConfig.CharacterId = cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId
		var ckey: String = String(cfg.get("key", ""))
		var unlocked: bool = SaveManager.is_character_unlocked(ckey)
		var is_cur: bool = (cid == RunConfig.selected_character)
		var pt: Vector2 = Vector2(start_x + float(i) * spacing, cy)
		if is_cur:
			dots_canvas.draw_circle(pt, 6.2, CyberUITheme.GOLD_NEON)
			dots_canvas.draw_arc(pt, 6.2, 0.0, TAU, 16, CyberUITheme.INK_BLACK, 1.8, true)
		elif unlocked:
			dots_canvas.draw_circle(pt, 4.4, Color(0.32, 0.88, 1.0, 0.85))
		else:
			dots_canvas.draw_arc(pt, 4.4, 0.0, TAU, 16, Color(0.48, 0.52, 0.64, 0.70), 1.8, true)

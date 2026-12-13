class_name LoadoutSelectScreen
extends CanvasLayer
## 全屏《街机选人》双区出击选择界面。
##
## - 顶部极简栏：返回主菜单、居中《出击作战简报》、高亮金币余额胶囊；
## - 左侧角色聚焦展台（40%）：180×180 Q 版立绘 + 霓虹光环背板 + 4 条可视化属性条 + 初始武器与被动亮点 + 底部 3 个干员快切头像槽；
## - 右侧关卡与节奏区（60%）：2 张大尺寸关卡主题海报卡（含 Boss 立绘预览与解锁逻辑）+ 极速/标准胶囊分段开关 + 右下角超大主 CTA。

signal launch_requested()
signal closed()

class _CharSlotView extends RefCounted:
	var char_id: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
	var char_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var portrait: TextureRect = null
	var name_label: Label = null
	var action_button: Button = null

class _StagePosterView extends RefCounted:
	var stage_id: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var stage_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var status_label: Label = null
	var boss_portrait: TextureRect = null
	var action_button: Button = null

@onready var root_control: Control = $Root
@onready var bg_canvas: Control = $Root/BgCanvas
@onready var close_button: Button = $Root/MainMargin/MainVBox/TopBar/CloseButton
@onready var gold_pill: PanelContainer = $Root/MainMargin/MainVBox/TopBar/GoldPill
@onready var gold_label: Label = $Root/MainMargin/MainVBox/TopBar/GoldPill/GoldLabel

@onready var left_stage_panel: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage
@onready var focus_halo_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/SpriteStage/FocusHaloCanvas
@onready var focus_sprite_rect: TextureRect = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/SpriteStage/FocusSpriteRect
@onready var role_pill: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/FocusMetaCol/RolePill
@onready var role_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/FocusMetaCol/RolePill/RoleLabel
@onready var focus_name_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/FocusMetaCol/FocusNameLabel
@onready var focus_status_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/FocusMetaCol/FocusStatusLabel
@onready var focus_action_button: Button = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/FocusTopRow/FocusMetaCol/FocusActionButton
@onready var stat_bars_panel: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/StatBarsPanel
@onready var stat_bars_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/StatBarsPanel/StatBarsCanvas
@onready var weapon_passive_panel: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel
@onready var start_weapon_icon: TextureRect = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/StartWeaponIcon
@onready var start_weapon_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponTextCol/StartWeaponLabel
@onready var passive_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponTextCol/PassiveLabel
@onready var characters_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/CharactersRow

@onready var stages_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/StagesRow
@onready var mode_container: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer
@onready var mode_quick_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer/ModeHBox/ModeQuickButton
@onready var mode_standard_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer/ModeHBox/ModeStandardButton
@onready var brief_hint_label: Label = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/LaunchRow/BriefHintLabel
@onready var launch_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/LaunchRow/LaunchButton

var _is_open: bool = false
var _phase: float = 0.0
var _preview_character: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
var _focus_accent: Color = CyberUITheme.CYAN_NEON
var _char_views: Array[_CharSlotView] = []
var _stage_views: Array[_StagePosterView] = []
var _stat_rows: Array[Dictionary] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	_apply_static_theme()

	bg_canvas.draw.connect(_on_bg_draw)
	focus_halo_canvas.draw.connect(_on_focus_halo_draw)
	stat_bars_canvas.draw.connect(_on_stat_bars_draw)

	close_button.pressed.connect(hide_loadout)
	launch_button.pressed.connect(_on_launch_pressed)
	focus_action_button.pressed.connect(_on_focus_action_pressed)
	mode_quick_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.QUICK_3M))
	mode_standard_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.STANDARD_10M))

	if not SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.connect(refresh_view)

	_build_character_slots()
	_build_stage_posters()
	_preview_character = RunConfig.selected_character
	refresh_view()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.disconnect(refresh_view)

func _process(delta: float) -> void:
	if not _is_open:
		return
	_phase += delta
	if focus_halo_canvas != null:
		focus_halo_canvas.queue_redraw()
	if focus_sprite_rect != null:
		var bob: float = sin(_phase * 2.8) * 5.0
		focus_sprite_rect.offset_top = -90.0 + bob
		focus_sprite_rect.offset_bottom = 90.0 + bob

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_ESCAPE:
				hide_loadout()
				get_viewport().set_input_as_handled()
			elif k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
				_on_launch_pressed()
				get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_loadout() -> void:
	_is_open = true
	_ensure_valid_selection()
	_preview_character = RunConfig.selected_character
	refresh_view()
	root_control.visible = true
	bg_canvas.queue_redraw()
	focus_halo_canvas.queue_redraw()
	stat_bars_canvas.queue_redraw()
	launch_button.grab_focus()

func hide_loadout() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func get_character_card_count() -> int:
	return _char_views.size()

func get_stage_card_count() -> int:
	return _stage_views.size()

func get_preview_character() -> RunConfig.CharacterId:
	return _preview_character

## 供外部与单元测试快速切换预览/选中角色（已解锁角色同步生效）。
func focus_character(cid: RunConfig.CharacterId) -> void:
	_preview_character = cid
	var ckey: String = RunConfig.get_character_key(cid)
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = cid
	refresh_view()

func refresh_view() -> void:
	if gold_label == null:
		return
	gold_label.text = "💰 金币余额：%d" % SaveManager.total_gold

	_refresh_focus_stage()
	_refresh_character_slots()
	_refresh_stage_posters()
	_refresh_mode_segments()
	_refresh_brief_summary()

func _apply_static_theme() -> void:
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_primary_button(launch_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_pill_badge(gold_pill, Color(0.14, 0.10, 0.04, 0.96), CyberUITheme.GOLD_NEON, 16)

	var left_sb: StyleBoxFlat = StyleBoxFlat.new()
	left_sb.bg_color = Color(0.06, 0.07, 0.14, 0.92)
	left_sb.border_color = Color(0.28, 0.88, 1.0, 0.52)
	left_sb.set_border_width_all(2)
	left_sb.set_corner_radius_all(18)
	left_sb.content_margin_left = 22.0
	left_sb.content_margin_right = 22.0
	left_sb.content_margin_top = 18.0
	left_sb.content_margin_bottom = 18.0
	left_stage_panel.add_theme_stylebox_override(&"panel", left_sb)

	var inner_sb: StyleBoxFlat = StyleBoxFlat.new()
	inner_sb.bg_color = Color(0.04, 0.05, 0.11, 0.86)
	inner_sb.border_color = Color(0.26, 0.36, 0.56, 0.45)
	inner_sb.set_border_width_all(1)
	inner_sb.set_corner_radius_all(12)
	inner_sb.content_margin_left = 14.0
	inner_sb.content_margin_right = 14.0
	inner_sb.content_margin_top = 10.0
	inner_sb.content_margin_bottom = 10.0
	stat_bars_panel.add_theme_stylebox_override(&"panel", inner_sb)
	weapon_passive_panel.add_theme_stylebox_override(&"panel", inner_sb.duplicate() as StyleBoxFlat)

	var mode_sb: StyleBoxFlat = StyleBoxFlat.new()
	mode_sb.bg_color = Color(0.06, 0.07, 0.14, 0.92)
	mode_sb.border_color = Color(0.56, 0.40, 0.96, 0.54)
	mode_sb.set_border_width_all(2)
	mode_sb.set_corner_radius_all(16)
	mode_sb.content_margin_left = 20.0
	mode_sb.content_margin_right = 20.0
	mode_sb.content_margin_top = 12.0
	mode_sb.content_margin_bottom = 12.0
	mode_container.add_theme_stylebox_override(&"panel", mode_sb)

func _refresh_focus_stage() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var cost: int = int(cfg.get("unlock_cost", 0))
	var accent: Color = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	var unlocked: bool = SaveManager.is_character_unlocked(ckey)
	var is_selected: bool = unlocked and (RunConfig.selected_character == _preview_character)
	_focus_accent = accent

	focus_sprite_rect.texture = PlaceholderArt.get_character_sprite(int(_preview_character), 0)
	focus_sprite_rect.modulate = Color.WHITE if unlocked else Color(0.56, 0.60, 0.72, 0.92)
	focus_name_label.text = String(cfg.get("name", "林加班"))
	role_label.text = "【%s】" % String(cfg.get("title", "社畜剑客"))
	role_label.add_theme_color_override(&"font_color", accent)
	CyberUITheme.apply_pill_badge(
		role_pill,
		Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.18, 0.94),
		accent,
		12
	)

	if is_selected:
		focus_status_label.text = "★ 当前出战干员"
		focus_status_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
		focus_action_button.visible = false
	elif unlocked:
		focus_status_label.text = "已解锁 · 点击立即出战"
		focus_status_label.add_theme_color_override(&"font_color", CyberUITheme.EMERALD_NEON)
		focus_action_button.visible = true
		focus_action_button.disabled = false
		focus_action_button.text = "设为出战干员"
		CyberUITheme.apply_secondary_button(focus_action_button, accent)
	else:
		focus_status_label.text = "🔒 尚未解锁（永久解锁 %d 金币）" % cost
		focus_status_label.add_theme_color_override(&"font_color", Color(1.0, 0.64, 0.44, 1.0))
		focus_action_button.visible = true
		var affordable: bool = SaveManager.total_gold >= cost
		focus_action_button.disabled = not affordable
		focus_action_button.text = "解锁干员 · %d 金币" % cost if affordable else "金币不足 (%d/%d)" % [SaveManager.total_gold, cost]
		CyberUITheme.apply_primary_button(focus_action_button, Color(0.76, 0.48, 0.08, 1.0), CyberUITheme.GOLD_NEON)

	# 初始武器徽章与核心被动亮点
	var start_weapons: Array = cfg.get("starting_weapons", []) as Array
	var first_wid: StringName = &"W01"
	if not start_weapons.is_empty():
		var first_entry: Dictionary = start_weapons[0] as Dictionary
		first_wid = StringName(first_entry.get("id", &"W01"))
	start_weapon_icon.texture = PlaceholderArt.resolve_item_icon(first_wid, 1)
	match _preview_character:
		RunConfig.CharacterId.JUAN_AQIANG:
			start_weapon_label.text = "初始武装：W02 弹幕键帽冲锋枪 (Lv.2)"
			passive_label.text = "核心被动：额外弹道 +1 · 暴击率 +10% · 移速 +12%"
		RunConfig.CharacterId.CYBER_MONK:
			start_weapon_label.text = "初始武装：W03 物理超度木鱼 (Lv.2)"
			passive_label.text = "核心被动：最大生命 +35 · 拾取半径 +35% · 投射物与范围 +20%"
		_:
			start_weapon_label.text = "初始武装：W01 折叠机械太刀 + W02 键帽冲锋枪"
			passive_label.text = "核心被动：双持近远均衡开局，零门槛畅爽割草与擦弹反击"

	_stat_rows = _build_stat_rows(_preview_character, cfg)
	stat_bars_canvas.queue_redraw()
	focus_halo_canvas.queue_redraw()

func _build_stat_rows(cid: RunConfig.CharacterId, cfg: Dictionary) -> Array[Dictionary]:
	var hp_val: float = float(cfg.get("base_hp", 100.0))
	var spd_val: float = float(cfg.get("base_speed", 280.0)) * (1.0 + float(cfg.get("move_speed_ratio", 0.0)))
	var firepower_ratio: float = 0.72
	var firepower_text: String = "双持均衡"
	var special_ratio: float = 0.68
	var special_text: String = "万金油"
	if cid == RunConfig.CharacterId.JUAN_AQIANG:
		firepower_ratio = 0.96
		firepower_text = "弹道+1 / 暴击+10%"
		special_ratio = 0.86
		special_text = "高速擦弹流"
	elif cid == RunConfig.CharacterId.CYBER_MONK:
		firepower_ratio = 0.78
		firepower_text = "范围+20% 清屏"
		special_ratio = 0.94
		special_text = "拾取+35% 坦辅"

	return [
		{
			"label": "生命",
			"ratio": clampf(hp_val / 150.0, 0.25, 1.0),
			"value": "%d HP" % int(roundf(hp_val)),
			"color": CyberUITheme.EMERALD_NEON,
		},
		{
			"label": "移速",
			"ratio": clampf(spd_val / 340.0, 0.35, 1.0),
			"value": "%d px/s" % int(roundf(spd_val)),
			"color": CyberUITheme.CYAN_NEON,
		},
		{
			"label": "火力",
			"ratio": firepower_ratio,
			"value": firepower_text,
			"color": CyberUITheme.CORAL_NEON,
		},
		{
			"label": "特殊",
			"ratio": special_ratio,
			"value": special_text,
			"color": CyberUITheme.GOLD_NEON,
		},
	]

func _build_character_slots() -> void:
	for child: Node in characters_row.get_children():
		child.queue_free()
	_char_views.clear()

	for cfg: Dictionary in RunConfig.get_all_character_configs():
		var cid: RunConfig.CharacterId = cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId
		var ckey: String = String(cfg.get("key", ""))
		var accent: Color = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
		var cost: int = int(cfg.get("unlock_cost", 0))

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override(&"separation", 6)
		panel.add_child(vbox)

		var portrait: TextureRect = TextureRect.new()
		portrait.custom_minimum_size = Vector2(68.0, 68.0)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = PlaceholderArt.get_character_portrait(int(cid))
		vbox.add_child(portrait)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(cfg.get("name", ""))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override(&"font_size", 15)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		vbox.add_child(name_lbl)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		btn.add_theme_font_size_override(&"font_size", 13)
		btn.pressed.connect(_on_character_slot_pressed.bind(cid, ckey, cost))
		vbox.add_child(btn)

		characters_row.add_child(panel)

		var view: _CharSlotView = _CharSlotView.new()
		view.char_id = cid
		view.char_key = ckey
		view.unlock_cost = cost
		view.accent = accent
		view.panel = panel
		view.portrait = portrait
		view.name_label = name_lbl
		view.action_button = btn
		_char_views.append(view)

func _refresh_character_slots() -> void:
	for cv: _CharSlotView in _char_views:
		var unlocked: bool = SaveManager.is_character_unlocked(cv.char_key)
		var is_active: bool = unlocked and (RunConfig.selected_character == cv.char_id)
		var is_previewed: bool = (_preview_character == cv.char_id)
		if is_active:
			CyberUITheme.apply_card_style(cv.panel, CyberUITheme.CardState.SELECTED, CyberUITheme.GOLD_NEON, 12)
			cv.portrait.modulate = Color.WHITE
			cv.action_button.text = "★ 已出战"
			cv.action_button.disabled = false
			CyberUITheme.apply_segment_button(cv.action_button, true, CyberUITheme.GOLD_NEON)
		elif unlocked:
			var st: CyberUITheme.CardState = CyberUITheme.CardState.SELECTED if is_previewed else CyberUITheme.CardState.UNSELECTED
			CyberUITheme.apply_card_style(cv.panel, st, cv.accent, 12)
			cv.portrait.modulate = Color.WHITE
			cv.action_button.text = "选择出战"
			cv.action_button.disabled = false
			CyberUITheme.apply_secondary_button(cv.action_button, cv.accent)
		else:
			var st_locked: CyberUITheme.CardState = CyberUITheme.CardState.SELECTED if is_previewed else CyberUITheme.CardState.LOCKED
			CyberUITheme.apply_card_style(cv.panel, st_locked, Color(0.56, 0.58, 0.70, 1.0), 12)
			cv.portrait.modulate = Color(0.52, 0.54, 0.64, 0.88)
			var affordable: bool = SaveManager.total_gold >= cv.unlock_cost
			cv.action_button.text = "🔒 %dG 解锁" % cv.unlock_cost if affordable else "🔒 %dG" % cv.unlock_cost
			cv.action_button.disabled = false
			CyberUITheme.apply_secondary_button(cv.action_button, CyberUITheme.GOLD_NEON if affordable else Color(0.45, 0.48, 0.58, 1.0))

func _build_stage_posters() -> void:
	for child: Node in stages_row.get_children():
		child.queue_free()
	_stage_views.clear()

	for cfg: Dictionary in RunConfig.get_all_stage_configs():
		var sid: RunConfig.StageId = cfg.get("id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId
		var skey: String = String(cfg.get("key", ""))
		var accent: Color = cfg.get("accent", CyberUITheme.VIOLET_NEON) as Color
		var cost: int = int(cfg.get("unlock_cost", 0))

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 12)
		panel.add_child(vbox)

		# 顶部主题色条海报横幅
		var banner: PanelContainer = PanelContainer.new()
		var banner_sb: StyleBoxFlat = StyleBoxFlat.new()
		banner_sb.bg_color = Color(accent.r * 0.20, accent.g * 0.20, accent.b * 0.24, 0.96)
		banner_sb.border_color = accent
		banner_sb.border_width_left = 5
		banner_sb.border_width_bottom = 2
		banner_sb.set_corner_radius_all(10)
		banner_sb.content_margin_left = 14.0
		banner_sb.content_margin_right = 14.0
		banner_sb.content_margin_top = 10.0
		banner_sb.content_margin_bottom = 10.0
		banner.add_theme_stylebox_override(&"panel", banner_sb)
		vbox.add_child(banner)

		var banner_row: HBoxContainer = HBoxContainer.new()
		banner.add_child(banner_row)

		var title_col: VBoxContainer = VBoxContainer.new()
		title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_col.add_theme_constant_override(&"separation", 2)
		banner_row.add_child(title_col)

		var sector_tag: Label = Label.new()
		sector_tag.text = "SECTOR 01 // CYBER OFFICE" if sid == RunConfig.StageId.STAGE1_CYBER_OFFICE else "SECTOR 02 // NEON SERVER ROOM"
		sector_tag.add_theme_font_size_override(&"font_size", 11)
		sector_tag.add_theme_color_override(&"font_color", accent.lightened(0.20))
		title_col.add_child(sector_tag)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(cfg.get("name", ""))
		name_lbl.add_theme_font_size_override(&"font_size", 22)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		name_lbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.09, 1.0))
		name_lbl.add_theme_constant_override(&"outline_size", 4)
		title_col.add_child(name_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_lbl.add_theme_font_size_override(&"font_size", 14)
		banner_row.add_child(status_lbl)

		# 中间 Boss 立绘预览区
		var boss_box: HBoxContainer = HBoxContainer.new()
		boss_box.add_theme_constant_override(&"separation", 14)
		vbox.add_child(boss_box)

		var boss_frame: PanelContainer = PanelContainer.new()
		var boss_frame_sb: StyleBoxFlat = StyleBoxFlat.new()
		boss_frame_sb.bg_color = Color(0.04, 0.05, 0.11, 0.94)
		boss_frame_sb.border_color = Color(accent.r, accent.g, accent.b, 0.62)
		boss_frame_sb.set_border_width_all(2)
		boss_frame_sb.set_corner_radius_all(12)
		boss_frame_sb.content_margin_left = 8.0
		boss_frame_sb.content_margin_right = 8.0
		boss_frame_sb.content_margin_top = 8.0
		boss_frame_sb.content_margin_bottom = 8.0
		boss_frame.add_theme_stylebox_override(&"panel", boss_frame_sb)
		boss_box.add_child(boss_frame)

		var boss_portrait: TextureRect = TextureRect.new()
		boss_portrait.custom_minimum_size = Vector2(118.0, 118.0)
		boss_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		boss_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		boss_portrait.texture = (
			PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
			if sid == RunConfig.StageId.STAGE2_SERVER_ROOM
			else PlaceholderArtEnemiesExt.get_boss_ddl_texture()
		)
		boss_frame.add_child(boss_portrait)

		var boss_info: VBoxContainer = VBoxContainer.new()
		boss_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boss_info.alignment = BoxContainer.ALIGNMENT_CENTER
		boss_info.add_theme_constant_override(&"separation", 6)
		boss_box.add_child(boss_info)

		var boss_tag: Label = Label.new()
		boss_tag.text = "终局 BOSS 预警"
		boss_tag.add_theme_font_size_override(&"font_size", 12)
		boss_tag.add_theme_color_override(&"font_color", Color(1.0, 0.42, 0.62, 1.0))
		boss_info.add_child(boss_tag)

		var boss_name_lbl: Label = Label.new()
		boss_name_lbl.text = String(cfg.get("boss_name", ""))
		boss_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boss_name_lbl.add_theme_font_size_override(&"font_size", 19)
		boss_name_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.94, 1.0))
		boss_info.add_child(boss_name_lbl)

		var mech_lbl: Label = Label.new()
		mech_lbl.text = (
			"• 暗紫霓虹写字楼地砖\n• 贩卖机能量补给与赶工潮\n• 终局直面全屏红激光裁决"
			if sid == RunConfig.StageId.STAGE1_CYBER_OFFICE
			else "• 深靛蓝青色电路板矩阵\n• 周期过热喷口（灼烧怪 / 冲刺加速+25%）\n• 旋转十字激光 + 算法追踪弹幕"
		)
		mech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mech_lbl.add_theme_font_size_override(&"font_size", 13)
		mech_lbl.add_theme_color_override(&"font_color", Color(0.80, 0.89, 0.98, 0.92))
		boss_info.add_child(mech_lbl)

		var spacer: Control = Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(spacer)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0.0, 44.0)
		btn.add_theme_font_size_override(&"font_size", 16)
		btn.pressed.connect(_on_stage_action.bind(sid, skey, cost))
		vbox.add_child(btn)

		stages_row.add_child(panel)

		var view: _StagePosterView = _StagePosterView.new()
		view.stage_id = sid
		view.stage_key = skey
		view.unlock_cost = cost
		view.accent = accent
		view.panel = panel
		view.status_label = status_lbl
		view.boss_portrait = boss_portrait
		view.action_button = btn
		_stage_views.append(view)

func _refresh_stage_posters() -> void:
	for sv: _StagePosterView in _stage_views:
		var unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		var selected: bool = unlocked and (RunConfig.selected_stage == sv.stage_id)
		if selected:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.SELECTED, CyberUITheme.GOLD_NEON, 16)
			sv.boss_portrait.modulate = Color.WHITE
			sv.status_label.text = "★ 当前目标"
			sv.status_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
			sv.action_button.text = "★ 已选定此战场"
			sv.action_button.disabled = true
			CyberUITheme.apply_segment_button(sv.action_button, true, CyberUITheme.GOLD_NEON)
		elif unlocked:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.UNSELECTED, sv.accent, 16)
			sv.boss_portrait.modulate = Color.WHITE
			sv.status_label.text = "已开放"
			sv.status_label.add_theme_color_override(&"font_color", CyberUITheme.EMERALD_NEON)
			sv.action_button.text = "切换至此关卡"
			sv.action_button.disabled = false
			CyberUITheme.apply_secondary_button(sv.action_button, sv.accent)
		else:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.LOCKED, sv.accent, 16)
			sv.boss_portrait.modulate = Color(0.48, 0.54, 0.66, 0.85)
			sv.status_label.text = "🔒 未解锁"
			sv.status_label.add_theme_color_override(&"font_color", Color(1.0, 0.56, 0.44, 0.96))
			var affordable: bool = SaveManager.total_gold >= sv.unlock_cost
			sv.action_button.text = (
				"🔓 提前解锁 · %d 金币" % sv.unlock_cost
				if affordable
				else "🔒 通关一关免费 或 %d 金币" % sv.unlock_cost
			)
			sv.action_button.disabled = not affordable
			CyberUITheme.apply_secondary_button(sv.action_button, CyberUITheme.GOLD_NEON if affordable else Color(0.44, 0.48, 0.58, 1.0))

func _refresh_mode_segments() -> void:
	var is_quick: bool = (RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M)
	CyberUITheme.apply_segment_button(mode_quick_button, is_quick, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_segment_button(mode_standard_button, not is_quick, CyberUITheme.CORAL_NEON)

func _refresh_brief_summary() -> void:
	var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	var scfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var mode_tag: String = "极速 03:00" if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M else "标准 10:00"
	brief_hint_label.text = "已就绪：%s【%s】 → %s（%s）" % [
		String(ccfg.get("name", "林加班")),
		String(ccfg.get("title", "社畜剑客")),
		String(scfg.get("name", "第一关")),
		mode_tag,
	]

func _on_character_slot_pressed(cid: RunConfig.CharacterId, ckey: String, cost: int) -> void:
	_preview_character = cid
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = cid
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	elif SaveManager.try_unlock_character(ckey, cost):
		RunConfig.selected_character = cid
		AudioManager.play_sfx(&"sfx_level_up", 0.04, -1.0, 0.03)
	else:
		AudioManager.play_sfx(&"sfx_ui_click", 0.02, -3.0, 0.03)
	refresh_view()

func _on_focus_action_pressed() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var cost: int = int(cfg.get("unlock_cost", 0))
	_on_character_slot_pressed(_preview_character, ckey, cost)

func _on_stage_action(sid: RunConfig.StageId, skey: String, cost: int) -> void:
	if SaveManager.is_stage_unlocked(skey):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()
	elif SaveManager.try_unlock_stage(skey, cost):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_level_up", 0.04, -1.0, 0.03)
		refresh_view()

func _on_mode_selected(mode: RunConfig.StageMode) -> void:
	if RunConfig.selected_mode != mode:
		RunConfig.selected_mode = mode
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()

func _on_launch_pressed() -> void:
	_ensure_valid_selection()
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	launch_requested.emit()

func _ensure_valid_selection() -> void:
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	if not SaveManager.is_stage_unlocked(RunConfig.get_stage_key(RunConfig.selected_stage)):
		RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var bands: int = 16
	for i: int in range(bands):
		var t: float = float(i) / float(bands)
		var y0: float = t * sz.y
		var h: float = sz.y / float(bands) + 1.5
		var c: Color = Color(0.05, 0.03, 0.11, 0.98).lerp(Color(0.02, 0.06, 0.13, 0.98), t)
		bg_canvas.draw_rect(Rect2(0.0, y0, sz.x, h), c)
	# 细斜向赛博扫描网格
	var line_col: Color = Color(0.24, 0.64, 0.94, 0.07)
	var step: float = 96.0
	var x: float = -sz.y * 0.4
	while x < sz.x + sz.y * 0.4:
		bg_canvas.draw_line(Vector2(x, 0.0), Vector2(x + sz.y * 0.35, sz.y), line_col, 1.5)
		x += step

func _on_focus_halo_draw() -> void:
	var sz: Vector2 = focus_halo_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var center: Vector2 = sz * 0.5
	var r_outer: float = minf(sz.x, sz.y) * 0.46
	focus_halo_canvas.draw_circle(center, r_outer, Color(_focus_accent.r, _focus_accent.g, _focus_accent.b, 0.12))
	focus_halo_canvas.draw_circle(center, r_outer * 0.72, Color(_focus_accent.r, _focus_accent.g, _focus_accent.b, 0.18))
	focus_halo_canvas.draw_arc(center, r_outer, 0.0, TAU, 48, Color(_focus_accent.r, _focus_accent.g, _focus_accent.b, 0.78), 2.5, true)
	var spin: float = _phase * 1.1
	for k: int in range(3):
		var a0: float = spin + float(k) * (TAU / 3.0)
		focus_halo_canvas.draw_arc(center, r_outer * 0.84, a0, a0 + 0.95, 20, Color(1.0, 0.92, 0.52, 0.85), 3.0, true)

func _on_stat_bars_draw() -> void:
	var sz: Vector2 = stat_bars_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0 or _stat_rows.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var row_count: int = _stat_rows.size()
	var row_h: float = sz.y / float(row_count)
	var label_w: float = 54.0
	var value_w: float = 136.0
	var bar_x: float = label_w + 8.0
	var bar_w: float = maxf(60.0, sz.x - bar_x - value_w - 8.0)

	for i: int in range(row_count):
		var row: Dictionary = _stat_rows[i]
		var lbl: String = String(row.get("label", ""))
		var ratio: float = clampf(float(row.get("ratio", 0.5)), 0.05, 1.0)
		var val_txt: String = String(row.get("value", ""))
		var col: Color = row.get("color", CyberUITheme.CYAN_NEON) as Color

		var cy: float = row_h * (float(i) + 0.5)
		stat_bars_canvas.draw_string(
			font,
			Vector2(2.0, cy + 5.0),
			lbl,
			HORIZONTAL_ALIGNMENT_LEFT,
			label_w,
			15,
			Color(0.84, 0.90, 0.98, 0.95)
		)
		var track_rect: Rect2 = Rect2(bar_x, cy - 8.0, bar_w, 16.0)
		stat_bars_canvas.draw_rect(track_rect, Color(0.10, 0.13, 0.22, 0.95), true)
		stat_bars_canvas.draw_rect(track_rect, Color(col.r, col.g, col.b, 0.36), false, 1.5)

		var fill_w: float = maxf(8.0, bar_w * ratio)
		var fill_rect: Rect2 = Rect2(bar_x + 2.0, cy - 6.0, fill_w - 4.0, 12.0)
		stat_bars_canvas.draw_rect(fill_rect, col, true)
		stat_bars_canvas.draw_rect(Rect2(bar_x + 2.0, cy - 6.0, fill_w - 4.0, 4.0), col.lightened(0.32), true)

		stat_bars_canvas.draw_string(
			font,
			Vector2(bar_x + bar_w + 10.0, cy + 5.0),
			val_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			value_w,
			14,
			col.lightened(0.22)
		)

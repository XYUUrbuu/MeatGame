class_name LoadoutSelectScreen
extends CanvasLayer
## 商业级全屏《街机选人》沉浸式出击准备界面（ZZZ + Persona 5 粗墨边硬阴影 + 漫画网点 + 迷你地图风貌预览）。
##
## - 全屏定制赛博 Shader 动态背景；
## - 左侧「特工档案展台」（42%）：220×220 Q 版动态立绘 + 发光多边形漫画背板 + 4 条带刻度霓虹属性条（Tween 丝滑过渡）+ 初始武装卡 + 3 干员快切槽；
## - 右侧「作战海域简报」（58%）：2 张海报级关卡卡（内置程序化迷你地图风貌预览 + Boss 头像 + 机制标签 + 难度星级 + 解锁按钮）+ 节奏分段切换器 + 扫光主 CTA。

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
	var minimap_canvas: Control = null
	var action_button: Button = null

@onready var root_control: Control = $Root
@onready var bg_shader_rect: ColorRect = $Root/BgShaderRect
@onready var bg_canvas: Control = $Root/BgCanvas
@onready var close_button: Button = $Root/MainMargin/MainVBox/TopBar/CloseButton
@onready var gold_pill: PanelContainer = $Root/MainMargin/MainVBox/TopBar/GoldPill
@onready var gold_label: Label = $Root/MainMargin/MainVBox/TopBar/GoldPill/GoldLabel

@onready var left_stage_panel: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage
@onready var left_vbox: VBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox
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
@onready var weapon_icon_frame: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponIconFrame
@onready var start_weapon_icon: TextureRect = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponIconFrame/StartWeaponIcon
@onready var start_weapon_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponTextCol/StartWeaponLabel
@onready var passive_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/WeaponAndPassivePanel/WeaponPassiveHBox/WeaponTextCol/PassiveLabel
@onready var characters_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftCharacterStage/LeftVBox/CharactersRow

@onready var stages_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/StagesRow
@onready var mode_container: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer
@onready var mode_quick_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer/ModeHBox/ModeQuickButton
@onready var mode_standard_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/ModeContainer/ModeHBox/ModeStandardButton
@onready var heat_container: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/HeatContainer
@onready var heat_badge_label: Label = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/HeatContainer/HeatVBox/HeatHeader/HeatBadgeLabel
@onready var heat_chips_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/HeatContainer/HeatVBox/HeatChipsRow
@onready var brief_hint_label: Label = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/LaunchRow/BriefHintLabel
@onready var launch_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/LaunchRow/LaunchButton
@onready var launch_sheen_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/RightStagePanel/LaunchRow/LaunchButton/LaunchSheenCanvas

var _is_open: bool = false
var _phase: float = 0.0
var _preview_character: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
var _focus_accent: Color = CyberUITheme.CYAN_NEON
var _char_views: Array[_CharSlotView] = []
var _stage_views: Array[_StagePosterView] = []
var _heat_buttons: Dictionary = {}
var _stat_rows: Array[Dictionary] = []
var _display_stat_ratios: Array[float] = [0.65, 0.80, 0.72, 0.68]
var _bg_shader_mat: ShaderMaterial = null
var _pose_preview_row: HBoxContainer = null
var _pose_preview_buttons: Array[Button] = []
var _ju_fufu_preview_pose: int = 0
var _gemini_forge_button: Button = null
var _gemini_forge_modal: GeminiForgeModal = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	_bg_shader_mat = CyberUITheme.create_menu_bg_material(CyberUITheme.CYAN_NEON, CyberUITheme.VIOLET_NEON, 0.56)
	if bg_shader_rect != null and _bg_shader_mat != null:
		bg_shader_rect.material = _bg_shader_mat
	_apply_static_theme()

	bg_canvas.draw.connect(_on_bg_draw)
	focus_halo_canvas.draw.connect(_on_focus_halo_draw)
	stat_bars_canvas.draw.connect(_on_stat_bars_draw)
	launch_sheen_canvas.draw.connect(_on_launch_sheen_draw)

	close_button.pressed.connect(hide_loadout)
	launch_button.pressed.connect(_on_launch_pressed)
	focus_action_button.pressed.connect(_on_focus_action_pressed)
	mode_quick_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.QUICK_3M))
	mode_standard_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.STANDARD_10M))

	if not SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.connect(refresh_view)

	_build_pose_preview_bar()
	_build_gemini_forge_entry()
	_build_character_slots()
	_build_stage_posters()
	_build_heat_chips()
	_preview_character = RunConfig.selected_character
	refresh_view()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.disconnect(refresh_view)

func _process(delta: float) -> void:
	if not _is_open:
		return
	_phase += delta
	# 平滑过渡 4 条属性进度条
	var bars_dirty: bool = false
	for i: int in range(mini(_stat_rows.size(), _display_stat_ratios.size())):
		var target_r: float = clampf(float(_stat_rows[i].get("ratio", 0.5)), 0.05, 1.0)
		var next_r: float = lerpf(_display_stat_ratios[i], target_r, clampf(delta * 12.0, 0.0, 1.0))
		if absf(next_r - _display_stat_ratios[i]) > 0.001:
			_display_stat_ratios[i] = next_r
			bars_dirty = true
	if bars_dirty and stat_bars_canvas != null:
		stat_bars_canvas.queue_redraw()

	if focus_halo_canvas != null:
		focus_halo_canvas.queue_redraw()
	if launch_sheen_canvas != null:
		launch_sheen_canvas.queue_redraw()
	for sv: _StagePosterView in _stage_views:
		if sv.minimap_canvas != null:
			sv.minimap_canvas.queue_redraw()
	if focus_sprite_rect != null:
		var bob: float = sin(_phase * 2.8) * 6.0
		focus_sprite_rect.offset_top = -110.0 + bob
		focus_sprite_rect.offset_bottom = 110.0 + bob
		focus_sprite_rect.rotation = sin(_phase * 2.0) * 0.028

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if _gemini_forge_modal != null and _gemini_forge_modal.is_open():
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

## 返回选人界面使用的动态背景 ShaderMaterial（供自动化测试校验）。
func get_bg_shader_material() -> ShaderMaterial:
	return _bg_shader_mat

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

func get_heat_chip_count() -> int:
	return _heat_buttons.size()

func get_heat_badge_text() -> String:
	return heat_badge_label.text if heat_badge_label != null else ""

func get_preview_character() -> RunConfig.CharacterId:
	return _preview_character

## 供外部与单元测试快速切换预览/选中角色（已解锁角色同步生效并触发弹性缩放）。
func focus_character(cid: RunConfig.CharacterId) -> void:
	if _preview_character != cid:
		_ju_fufu_preview_pose = 0
	_preview_character = cid
	var ckey: String = RunConfig.get_character_key(cid)
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = cid
	refresh_view()
	_pop_focus_sprite()

## 切换橘福福展台姿态预览（0=待机 / 1=奔跑 / 2=虎爪冲刺 / 3=奥义爆发）。
func set_ju_fufu_preview_pose(pose_index: int) -> void:
	_ju_fufu_preview_pose = clampi(pose_index, 0, 3)
	if _preview_character == RunConfig.CharacterId.JU_FUFU:
		_refresh_focus_stage()
		_pop_focus_sprite()

## 返回当前橘福福展台预览姿态索引（0–3）。
func get_ju_fufu_preview_pose() -> int:
	return _ju_fufu_preview_pose

## 返回橘福福姿态预览按钮数量（4 个）。
func get_pose_preview_button_count() -> int:
	return _pose_preview_buttons.size()

func refresh_view() -> void:
	if gold_label == null:
		return
	gold_label.text = "💰 金币余额：%d" % SaveManager.total_gold
	_refresh_gemini_forge_button()
	_refresh_focus_stage()
	_refresh_character_slots()
	_refresh_stage_posters()
	_refresh_mode_segments()
	_refresh_heat_chips()
	_refresh_brief_summary()

## 返回选人界面的 AI 契约工坊弹窗引用（供自动化测试调用）。
func get_gemini_forge_modal() -> GeminiForgeModal:
	return _gemini_forge_modal

func _build_gemini_forge_entry() -> void:
	var top_bar: HBoxContainer = gold_pill.get_parent() as HBoxContainer
	if top_bar == null:
		return
	_gemini_forge_button = Button.new()
	_gemini_forge_button.name = "GeminiForgeButton"
	_gemini_forge_button.custom_minimum_size = Vector2(236.0, 50.0)
	_gemini_forge_button.add_theme_font_size_override(&"font_size", 16)
	_gemini_forge_button.text = "✨ AI 契约工坊 (Gemini)"
	CyberUITheme.apply_secondary_button(_gemini_forge_button, CyberUITheme.VIOLET_NEON)
	_gemini_forge_button.pressed.connect(_on_gemini_forge_pressed)
	top_bar.add_child(_gemini_forge_button)
	top_bar.move_child(_gemini_forge_button, gold_pill.get_index())

	_gemini_forge_modal = GeminiForgeModal.new()
	_gemini_forge_modal.name = "GeminiForgeModal"
	add_child(_gemini_forge_modal)
	_gemini_forge_modal.contract_changed.connect(refresh_view)
	_gemini_forge_modal.closed.connect(_on_gemini_forge_closed)

func _refresh_gemini_forge_button() -> void:
	if _gemini_forge_button == null:
		return
	if RunConfig.has_gemini_contract():
		var cname: String = String(RunConfig.active_gemini_contract.get("contract_name", "AI契约"))
		_gemini_forge_button.text = "✨ 契约：%s" % cname.left(12)
		_gemini_forge_button.tooltip_text = RunConfig.format_contract_modifiers(RunConfig.active_gemini_contract)
		CyberUITheme.apply_primary_button(_gemini_forge_button, Color(0.42, 0.14, 0.72, 1.0), CyberUITheme.GOLD_NEON)
	else:
		_gemini_forge_button.text = "✨ AI 契约工坊 (Gemini)"
		_gemini_forge_button.tooltip_text = "用 Gemini AI 输入任意梗词锻造专属单局玩法契约与 Boss 垃圾话"
		CyberUITheme.apply_secondary_button(_gemini_forge_button, CyberUITheme.VIOLET_NEON)

func _on_gemini_forge_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _gemini_forge_modal != null:
		_gemini_forge_modal.show_forge()

func _on_gemini_forge_closed() -> void:
	refresh_view()
	if _is_open and launch_button != null:
		launch_button.grab_focus()

func _apply_static_theme() -> void:
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_primary_button(launch_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_pill_badge(gold_pill, Color(0.14, 0.10, 0.04, 0.96), CyberUITheme.GOLD_NEON, 16)
	CyberUITheme.apply_modal_panel(left_stage_panel, CyberUITheme.CYAN_NEON)

	var inner_sb: StyleBoxFlat = StyleBoxFlat.new()
	inner_sb.bg_color = Color(0.04, 0.05, 0.11, 0.92)
	inner_sb.border_color = Color(0.28, 0.42, 0.64, 0.62)
	inner_sb.set_border_width_all(2)
	inner_sb.set_corner_radius_all(10)
	inner_sb.content_margin_left = 14.0
	inner_sb.content_margin_right = 14.0
	inner_sb.content_margin_top = 10.0
	inner_sb.content_margin_bottom = 10.0
	stat_bars_panel.add_theme_stylebox_override(&"panel", inner_sb)
	weapon_passive_panel.add_theme_stylebox_override(&"panel", inner_sb.duplicate() as StyleBoxFlat)

	var icon_sb: StyleBoxFlat = StyleBoxFlat.new()
	icon_sb.bg_color = Color(0.07, 0.09, 0.17, 0.96)
	icon_sb.border_color = CyberUITheme.GOLD_NEON
	icon_sb.set_border_width_all(2)
	icon_sb.set_corner_radius_all(8)
	icon_sb.content_margin_left = 6.0
	icon_sb.content_margin_right = 6.0
	icon_sb.content_margin_top = 6.0
	icon_sb.content_margin_bottom = 6.0
	weapon_icon_frame.add_theme_stylebox_override(&"panel", icon_sb)

	var mode_sb: StyleBoxFlat = StyleBoxFlat.new()
	mode_sb.bg_color = Color(0.055, 0.065, 0.135, 0.95)
	mode_sb.border_color = CyberUITheme.VIOLET_NEON
	mode_sb.border_width_left = 4
	mode_sb.border_width_top = 2
	mode_sb.border_width_right = 2
	mode_sb.border_width_bottom = 4
	mode_sb.set_corner_radius_all(12)
	mode_sb.content_margin_left = 20.0
	mode_sb.content_margin_right = 20.0
	mode_sb.content_margin_top = 12.0
	mode_sb.content_margin_bottom = 12.0
	mode_sb.shadow_color = CyberUITheme.HARD_SHADOW
	mode_sb.shadow_size = 0
	mode_sb.shadow_offset = Vector2(5.0, 5.0)
	mode_container.add_theme_stylebox_override(&"panel", mode_sb)
	if heat_container != null:
		var heat_sb: StyleBoxFlat = mode_sb.duplicate() as StyleBoxFlat
		heat_sb.border_color = CyberUITheme.CORAL_NEON
		heat_container.add_theme_stylebox_override(&"panel", heat_sb)

func _pop_focus_sprite() -> void:
	if focus_sprite_rect == null or not is_inside_tree():
		return
	focus_sprite_rect.scale = Vector2(0.84, 1.12)
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(focus_sprite_rect, ^"scale", Vector2.ONE, 0.22)

func _refresh_focus_stage() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var cost: int = int(cfg.get("unlock_cost", 0))
	var accent: Color = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	var unlocked: bool = SaveManager.is_character_unlocked(ckey)
	var is_selected: bool = unlocked and (RunConfig.selected_character == _preview_character)
	_focus_accent = accent

	focus_sprite_rect.texture = _resolve_focus_sprite_texture(_preview_character)
	focus_sprite_rect.modulate = Color.WHITE if unlocked else Color(0.54, 0.58, 0.70, 0.92)
	_refresh_pose_preview_bar()
	focus_name_label.text = String(cfg.get("name", "林加班"))
	role_label.text = "【%s】" % String(cfg.get("title", "社畜剑客"))
	role_label.add_theme_color_override(&"font_color", accent)
	CyberUITheme.apply_pill_badge(
		role_pill,
		Color(accent.r * 0.20, accent.g * 0.20, accent.b * 0.22, 0.96),
		accent,
		10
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
		focus_status_label.add_theme_color_override(&"font_color", Color(1.0, 0.62, 0.42, 1.0))
		focus_action_button.visible = true
		var affordable: bool = SaveManager.total_gold >= cost
		focus_action_button.disabled = not affordable
		focus_action_button.text = "解锁干员 · %d 金币" % cost if affordable else "金币不足 (%d/%d)" % [SaveManager.total_gold, cost]
		CyberUITheme.apply_primary_button(focus_action_button, Color(0.80, 0.48, 0.08, 1.0), CyberUITheme.GOLD_NEON)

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
		RunConfig.CharacterId.JU_FUFU:
			start_weapon_label.text = "初始武装：W01 太刀 + W03 木鱼 + Lv.1 虎破王"
			passive_label.text = "核心被动：自带《一切献给虎破王》· 移速 +8% · 暴击率 +8% · 拾取 +10%"
		_:
			start_weapon_label.text = "初始武装：W01 折叠机械太刀 + W02 键帽冲锋枪"
			passive_label.text = "核心被动：双持近远均衡开局，零门槛畅爽割草与擦弹反击"

	_stat_rows = _build_stat_rows(_preview_character, cfg)
	if not _is_open:
		for i: int in range(mini(_stat_rows.size(), _display_stat_ratios.size())):
			_display_stat_ratios[i] = float(_stat_rows[i].get("ratio", 0.5))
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
	elif cid == RunConfig.CharacterId.JU_FUFU:
		firepower_ratio = 0.92
		firepower_text = "虎破王开局爆发"
		special_ratio = 0.90
		special_text = "暴击+8% 萌虎拳师"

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

func _build_pose_preview_bar() -> void:
	if left_vbox == null:
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "JuFufuPosePreviewRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 8)
	row.visible = false

	var tag: Label = Label.new()
	tag.text = "🐾 姿态预览"
	tag.add_theme_font_size_override(&"font_size", 13)
	tag.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
	row.add_child(tag)

	var labels: Array[String] = ["待机", "奔跑", "虎爪冲刺", "奥义爆发"]
	_pose_preview_buttons.clear()
	for idx: int in range(labels.size()):
		var btn: Button = Button.new()
		btn.text = labels[idx]
		btn.custom_minimum_size = Vector2(82.0, 30.0)
		btn.add_theme_font_size_override(&"font_size", 13)
		btn.pressed.connect(_on_pose_preview_pressed.bind(idx))
		row.add_child(btn)
		_pose_preview_buttons.append(btn)

	left_vbox.add_child(row)
	left_vbox.move_child(row, 1)
	_pose_preview_row = row

func _refresh_pose_preview_bar() -> void:
	if _pose_preview_row == null:
		return
	var show_poses: bool = (_preview_character == RunConfig.CharacterId.JU_FUFU)
	_pose_preview_row.visible = show_poses
	if not show_poses:
		return
	for idx: int in range(_pose_preview_buttons.size()):
		CyberUITheme.apply_segment_button(_pose_preview_buttons[idx], idx == _ju_fufu_preview_pose, CyberUITheme.GOLD_NEON)

func _on_pose_preview_pressed(pose_index: int) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.05, -2.0, 0.03)
	set_ju_fufu_preview_pose(pose_index)

func _resolve_focus_sprite_texture(cid: RunConfig.CharacterId) -> Texture2D:
	if cid == RunConfig.CharacterId.JU_FUFU:
		match _ju_fufu_preview_pose:
			1:
				return PlaceholderArt.get_character_sprite(int(cid), 2)
			2:
				return PlaceholderArt.get_ju_fufu_dash_texture()
			3:
				return PlaceholderArt.get_ju_fufu_ult_texture()
			_:
				return PlaceholderArt.get_character_sprite(int(cid), 0)
	return PlaceholderArt.get_character_sprite(int(cid), 0)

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
		portrait.custom_minimum_size = Vector2(60.0, 60.0)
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
		var is_s2: bool = (sid == RunConfig.StageId.STAGE2_SERVER_ROOM)
		var is_s3: bool = (sid == RunConfig.StageId.STAGE3_NAILONG_ARENA)

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 8)
		panel.add_child(vbox)

		# 1. 顶部主题色条横幅（含扇区英文标 + 难度星级）
		var banner: PanelContainer = PanelContainer.new()
		var banner_sb: StyleBoxFlat = StyleBoxFlat.new()
		banner_sb.bg_color = Color(accent.r * 0.22, accent.g * 0.20, accent.b * 0.26, 0.96)
		banner_sb.border_color = accent
		banner_sb.border_width_left = 6
		banner_sb.border_width_bottom = 3
		banner_sb.set_corner_radius_all(8)
		banner_sb.content_margin_left = 10.0
		banner_sb.content_margin_right = 10.0
		banner_sb.content_margin_top = 6.0
		banner_sb.content_margin_bottom = 6.0
		banner.add_theme_stylebox_override(&"panel", banner_sb)
		vbox.add_child(banner)

		var banner_row: HBoxContainer = HBoxContainer.new()
		banner.add_child(banner_row)

		var title_col: VBoxContainer = VBoxContainer.new()
		title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_col.add_theme_constant_override(&"separation", 2)
		banner_row.add_child(title_col)

		var sector_tag: Label = Label.new()
		if is_s3:
			sector_tag.text = "SECTOR 03 // RAINFOREST RUINS  ★★★★★+"
		elif is_s2:
			sector_tag.text = "SECTOR 02 // SERVER ROOM  ★★★★★"
		else:
			sector_tag.text = "SECTOR 01 // CYBER OFFICE  ★★★☆☆"
		sector_tag.add_theme_font_size_override(&"font_size", 10)
		sector_tag.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON if (is_s2 or is_s3) else accent.lightened(0.24))
		title_col.add_child(sector_tag)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(cfg.get("name", ""))
		name_lbl.add_theme_font_size_override(&"font_size", 17)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE)
		name_lbl.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
		name_lbl.add_theme_constant_override(&"outline_size", 4)
		title_col.add_child(name_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_lbl.add_theme_font_size_override(&"font_size", 12)
		banner_row.add_child(status_lbl)

		# 2. 中间双窗：左侧程序化迷你地图风貌预览 + 右侧高清 Boss 预览
		var visual_row: HBoxContainer = HBoxContainer.new()
		visual_row.add_theme_constant_override(&"separation", 8)
		vbox.add_child(visual_row)

		var map_frame: PanelContainer = PanelContainer.new()
		map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var map_sb: StyleBoxFlat = StyleBoxFlat.new()
		map_sb.bg_color = Color(0.03, 0.04, 0.09, 0.96)
		map_sb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
		map_sb.set_border_width_all(2)
		map_sb.set_corner_radius_all(8)
		map_sb.content_margin_left = 4.0
		map_sb.content_margin_right = 4.0
		map_sb.content_margin_top = 4.0
		map_sb.content_margin_bottom = 4.0
		map_frame.add_theme_stylebox_override(&"panel", map_sb)
		visual_row.add_child(map_frame)

		var minimap_canvas: Control = Control.new()
		minimap_canvas.custom_minimum_size = Vector2(118.0, 102.0)
		minimap_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap_canvas.draw.connect(_draw_stage_minimap.bind(minimap_canvas, sid))
		map_frame.add_child(minimap_canvas)

		var boss_frame: PanelContainer = PanelContainer.new()
		var boss_sb: StyleBoxFlat = StyleBoxFlat.new()
		boss_sb.bg_color = Color(0.05, 0.04, 0.11, 0.96)
		boss_sb.border_color = accent if is_s3 else Color(1.0, 0.30, 0.56, 0.86)
		boss_sb.set_border_width_all(2)
		boss_sb.set_corner_radius_all(10)
		boss_sb.content_margin_left = 4.0
		boss_sb.content_margin_right = 4.0
		boss_sb.content_margin_top = 4.0
		boss_sb.content_margin_bottom = 4.0
		boss_frame.add_theme_stylebox_override(&"panel", boss_sb)
		visual_row.add_child(boss_frame)

		var boss_portrait: TextureRect = TextureRect.new()
		boss_portrait.custom_minimum_size = Vector2(94.0, 94.0)
		boss_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		boss_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if is_s3:
			boss_portrait.texture = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
		elif is_s2:
			boss_portrait.texture = PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
		else:
			boss_portrait.texture = PlaceholderArtEnemiesExt.get_boss_ddl_texture()
		boss_frame.add_child(boss_portrait)

		# 3. Boss 名称与场地机制要点
		var boss_lbl: Label = Label.new()
		boss_lbl.text = "👑 %s" % String(cfg.get("boss_name", ""))
		boss_lbl.add_theme_font_size_override(&"font_size", 14)
		boss_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.84, 0.32, 1.0) if is_s3 else Color(1.0, 0.62, 0.80, 1.0))
		vbox.add_child(boss_lbl)

		var mech_lbl: Label = Label.new()
		if is_s3:
			mech_lbl.text = "• 热带雨林秘境 + 碧蓝溪流与电音蹦床破防\n• 暴走奶龙双形态切换：狂笑音波与震地重锤"
		elif is_s2:
			mech_lbl.text = "• 深靛蓝电路矩阵 + 服务器过热喷口\n• 喷口灼烧敌人 / 冲刺加速 +25% · 旋转激光"
		else:
			mech_lbl.text = "• 暗紫霓虹写字楼 + 贩卖机随机补给\n• 敌军随时间强化，终局直面 DDL 裁决机"
		mech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mech_lbl.add_theme_font_size_override(&"font_size", 12)
		mech_lbl.add_theme_color_override(&"font_color", Color(0.84, 0.91, 0.99, 0.94))
		vbox.add_child(mech_lbl)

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
		view.minimap_canvas = minimap_canvas
		view.action_button = btn
		_stage_views.append(view)

func _draw_stage_minimap(canvas: Control, sid: RunConfig.StageId) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, sz)
	if sid == RunConfig.StageId.STAGE1_CYBER_OFFICE:
		# 一关：暗紫赛博写字楼天际线剪影 + 发光菱形地板网 + 贩卖机绿标
		canvas.draw_rect(rect, Color(0.08, 0.04, 0.16, 1.0), true)
		var bldg_heights: Array[float] = [0.46, 0.62, 0.38, 0.72, 0.54, 0.66, 0.42]
		var bw: float = sz.x / float(bldg_heights.size())
		for i: int in range(bldg_heights.size()):
			var bh: float = sz.y * bldg_heights[i] * 0.62
			var bx: float = float(i) * bw
			var by: float = sz.y * 0.56 - bh
			canvas.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), Color(0.14, 0.08, 0.26, 1.0), true)
			# 霓虹窗口像素点
			var wy: float = by + 6.0
			while wy < sz.y * 0.54 - 4.0:
				var wx: float = bx + 6.0
				while wx < bx + bw - 8.0:
					var wcol: Color = Color(0.96, 0.34, 0.74, 0.85) if (int(wx + wy) % 3 == 0) else Color(0.32, 0.88, 1.0, 0.72)
					canvas.draw_rect(Rect2(wx, wy, 4.0, 3.0), wcol, true)
					wx += 8.0
				wy += 7.0
		# 菱形地砖光网
		var hy: float = sz.y * 0.56
		canvas.draw_line(Vector2(0.0, hy), Vector2(sz.x, hy), Color(0.86, 0.32, 1.0, 0.90), 2.0)
		for g: int in range(-4, 10):
			var gx: float = float(g) * 26.0 + fmod(_phase * 18.0, 26.0)
			canvas.draw_line(Vector2(gx, hy), Vector2(gx - 38.0, sz.y), Color(0.68, 0.36, 1.0, 0.36), 1.4)
			canvas.draw_line(Vector2(gx, hy), Vector2(gx + 38.0, sz.y), Color(0.68, 0.36, 1.0, 0.36), 1.4)
		canvas.draw_circle(Vector2(sz.x * 0.28, sz.y * 0.78), 5.0, CyberUITheme.EMERALD_NEON)
		canvas.draw_circle(Vector2(sz.x * 0.74, sz.y * 0.72), 5.0, CyberUITheme.MAGENTA_PRIMARY)
	elif sid == RunConfig.StageId.STAGE2_SERVER_ROOM:
		# 二关：深靛蓝服务器机柜阵列 + 青色电路总线 + 过热喷口激光警示圈
		canvas.draw_rect(rect, Color(0.03, 0.07, 0.16, 1.0), true)
		var rack_cnt: int = 5
		var rw: float = (sz.x - 24.0) / float(rack_cnt)
		for i: int in range(rack_cnt):
			var rx: float = 12.0 + float(i) * rw
			canvas.draw_rect(Rect2(rx + 2.0, 10.0, rw - 6.0, sz.y * 0.44), Color(0.07, 0.14, 0.28, 1.0), true)
			canvas.draw_rect(Rect2(rx + 2.0, 10.0, rw - 6.0, sz.y * 0.44), Color(0.20, 0.88, 1.0, 0.48), false, 1.5)
			var blink: float = 0.55 + 0.45 * sin(_phase * 4.0 + float(i) * 1.3)
			canvas.draw_circle(Vector2(rx + 8.0, 18.0), 2.5, Color(0.22, 0.98, 0.84, blink))
			canvas.draw_circle(Vector2(rx + 16.0, 18.0), 2.5, Color(1.0, 0.36, 0.44, 1.0 - blink * 0.4))
		# 电路地板与脉冲过热喷口
		var cy: float = sz.y * 0.76
		for j: int in range(3):
			var ly: float = sz.y * 0.60 + float(j) * 16.0
			canvas.draw_line(Vector2(6.0, ly), Vector2(sz.x - 6.0, ly), Color(0.18, 0.84, 1.0, 0.35), 1.5)
		var pulse_r: float = 10.0 + 4.0 * sin(_phase * 3.8)
		for vx: float in [sz.x * 0.28, sz.x * 0.72]:
			canvas.draw_circle(Vector2(vx, cy), pulse_r, Color(1.0, 0.46, 0.16, 0.36))
			canvas.draw_arc(Vector2(vx, cy), pulse_r + 3.0, 0.0, TAU, 20, Color(0.26, 0.96, 1.0, 0.92), 2.0, true)
		# 十字扫描激光线
		var lx: float = sz.x * 0.5
		canvas.draw_line(Vector2(lx - 26.0, cy - 16.0), Vector2(lx + 26.0, cy + 16.0), Color(1.0, 0.24, 0.54, 0.86), 2.2)
		canvas.draw_line(Vector2(lx + 26.0, cy - 16.0), Vector2(lx - 26.0, cy + 16.0), Color(1.0, 0.24, 0.54, 0.86), 2.2)
	else:
		# 三关：郁郁葱葱热带雨林秘境 + 蜿蜒碧蓝溪流 + 中央黄金古坛 + 四角探出的热带棕榈叶与萤火虫
		canvas.draw_rect(rect, Color(0.05, 0.14, 0.08, 1.0), true)
		# 深翠灌木与草地斑块
		canvas.draw_circle(Vector2(sz.x * 0.22, sz.y * 0.28), 26.0, Color(0.08, 0.24, 0.12, 0.88))
		canvas.draw_circle(Vector2(sz.x * 0.78, sz.y * 0.26), 24.0, Color(0.09, 0.26, 0.13, 0.85))
		canvas.draw_circle(Vector2(sz.x * 0.26, sz.y * 0.78), 28.0, Color(0.07, 0.22, 0.11, 0.85))
		# 蜿蜒碧蓝雨林溪流
		var river_pts: PackedVector2Array = PackedVector2Array()
		for ri: int in range(10):
			var u: float = float(ri) / 9.0
			var rx: float = u * sz.x
			var ry: float = sz.y * (0.28 + 0.48 * u) + sin(u * PI * 2.0 + _phase * 0.8) * 10.0
			river_pts.append(Vector2(rx, ry))
		canvas.draw_polyline(river_pts, Color(0.10, 0.48, 0.46, 0.90), 12.0, true)
		canvas.draw_polyline(river_pts, Color(0.28, 0.82, 0.76, 0.65), 4.0, true)
		# 中央古老苔藓黄金石坛
		var altar_c: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.52)
		canvas.draw_circle(altar_c, 20.0, Color(0.18, 0.20, 0.14, 0.92))
		canvas.draw_arc(altar_c, 19.0, 0.0, TAU, 24, Color(0.96, 0.80, 0.24, 0.90), 2.2, true)
		# 四角探出的迷你热带棕榈羽叶
		var sway_m: float = sin(_phase * 2.2) * 0.08
		for corner_spec: Array in [
			[Vector2(0.0, sz.y), -0.95 + sway_m],
			[Vector2(0.0, sz.y), -0.45 + sway_m],
			[Vector2(sz.x, sz.y), -2.20 - sway_m],
			[Vector2(sz.x, sz.y), -2.72 - sway_m],
			[Vector2(sz.x, 0.0), 2.35 + sway_m],
			[Vector2(0.0, 0.0), 0.72 - sway_m],
		]:
			var orig: Vector2 = corner_spec[0] as Vector2
			var ang: float = float(corner_spec[1])
			var d: Vector2 = Vector2.from_angle(ang)
			var tip: Vector2 = orig + d * 32.0
			canvas.draw_line(orig, tip, Color(0.16, 0.56, 0.24, 0.95), 4.2, true)
			canvas.draw_line(orig, tip, Color(0.42, 0.84, 0.30, 0.88), 1.8, true)
		# 暖金萤火虫闪烁点
		for fi: int in range(4):
			var fx: float = sz.x * (0.18 + float(fi) * 0.21)
			var fy: float = sz.y * (0.24 + float((fi * 3) % 4) * 0.18) + sin(_phase * 2.6 + float(fi)) * 4.0
			canvas.draw_circle(Vector2(fx, fy), 2.4, Color(1.0, 0.92, 0.36, 0.88))

func _refresh_stage_posters() -> void:
	for sv: _StagePosterView in _stage_views:
		var unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		var selected: bool = unlocked and (RunConfig.selected_stage == sv.stage_id)
		if selected:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.SELECTED, CyberUITheme.GOLD_NEON, 14)
			sv.boss_portrait.modulate = Color.WHITE
			sv.status_label.text = "★ 当前目标"
			sv.status_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
			sv.action_button.text = "★ 已选定此战场"
			sv.action_button.disabled = true
			CyberUITheme.apply_segment_button(sv.action_button, true, CyberUITheme.GOLD_NEON)
		elif unlocked:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.UNSELECTED, sv.accent, 14)
			sv.boss_portrait.modulate = Color.WHITE
			sv.status_label.text = "已开放"
			sv.status_label.add_theme_color_override(&"font_color", CyberUITheme.EMERALD_NEON)
			sv.action_button.text = "切换至此关卡"
			sv.action_button.disabled = false
			CyberUITheme.apply_secondary_button(sv.action_button, sv.accent)
		else:
			CyberUITheme.apply_card_style(sv.panel, CyberUITheme.CardState.LOCKED, sv.accent, 14)
			sv.boss_portrait.modulate = Color(0.48, 0.54, 0.66, 0.85)
			sv.status_label.text = "🔒 未解锁"
			sv.status_label.add_theme_color_override(&"font_color", Color(1.0, 0.56, 0.44, 0.96))
			var affordable: bool = SaveManager.total_gold >= sv.unlock_cost
			var prev_hint: String = "通关二关" if sv.stage_id == RunConfig.StageId.STAGE3_NAILONG_ARENA else "通关一关"
			sv.action_button.text = (
				"🔓 解锁 · %dG" % sv.unlock_cost
				if affordable
				else "🔒 %s或%dG" % [prev_hint, sv.unlock_cost]
			)
			sv.action_button.disabled = not affordable
			CyberUITheme.apply_secondary_button(sv.action_button, CyberUITheme.GOLD_NEON if affordable else Color(0.44, 0.48, 0.58, 1.0))

func _refresh_mode_segments() -> void:
	var is_quick: bool = (RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M)
	CyberUITheme.apply_segment_button(mode_quick_button, is_quick, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_segment_button(mode_standard_button, not is_quick, CyberUITheme.CORAL_NEON)

func _build_heat_chips() -> void:
	if heat_chips_row == null:
		return
	for child: Node in heat_chips_row.get_children():
		child.queue_free()
	_heat_buttons.clear()
	for def: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var hid: String = String(def.get("id", ""))
		var label_text: String = String(def.get("short_label", hid))
		var desc_text: String = String(def.get("desc", ""))
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 42.0)
		btn.text = label_text
		btn.tooltip_text = desc_text
		btn.add_theme_font_size_override(&"font_size", 14)
		btn.pressed.connect(_on_heat_chip_toggled.bind(hid))
		heat_chips_row.add_child(btn)
		_heat_buttons[hid] = btn

func _refresh_heat_chips() -> void:
	for def: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var hid: String = String(def.get("id", ""))
		var accent: Color = def.get("accent", CyberUITheme.CORAL_NEON) as Color
		if not _heat_buttons.has(hid):
			continue
		var btn: Button = _heat_buttons[hid] as Button
		var active: bool = RunConfig.has_heat_affix(hid)
		var label_text: String = String(def.get("short_label", hid))
		btn.text = ("🔥 " + label_text) if active else label_text
		CyberUITheme.apply_segment_button(btn, active, accent)
	if heat_badge_label != null:
		var lv: int = RunConfig.get_heat_level()
		var bonus_pct: int = int(roundf((RunConfig.get_heat_gold_multiplier() - 1.0) * 100.0))
		heat_badge_label.text = "HEAT Lv.%d · 金币 +%d%%" % [lv, bonus_pct]
		heat_badge_label.add_theme_color_override(
			&"font_color",
			Color(1.0, 0.34, 0.56, 1.0) if lv >= 3 else (CyberUITheme.GOLD_NEON if lv > 0 else Color(0.68, 0.78, 0.92, 0.88))
		)

func _on_heat_chip_toggled(hid: String) -> void:
	RunConfig.toggle_heat_affix(hid)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _refresh_brief_summary() -> void:
	var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	var scfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var mode_tag: String = "极速 03:00" if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M else "标准 10:00"
	var heat_lv: int = RunConfig.get_heat_level()
	var heat_suffix: String = " · 🔥 HEAT Lv.%d (金币+%d%%)" % [heat_lv, heat_lv * 25] if heat_lv > 0 else ""
	brief_hint_label.text = "出击方案：%s【%s】 → %s（%s）%s" % [
		String(ccfg.get("name", "林加班")),
		String(ccfg.get("title", "社畜剑客")),
		String(scfg.get("name", "第一关")),
		mode_tag,
		heat_suffix,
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
	_pop_focus_sprite()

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
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	var font: Font = ThemeDB.fallback_font
	bg_canvas.draw_set_transform(Vector2(26.0, sz.y - 24.0), -0.06, Vector2.ONE)
	bg_canvas.draw_string(font, Vector2.ZERO, "BRIEFING // DEPLOYMENT SELECT", HORIZONTAL_ALIGNMENT_LEFT, -1, 76, Color(0.22, 0.90, 1.0, 0.045))
	bg_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_focus_halo_draw() -> void:
	var sz: Vector2 = focus_halo_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	var center: Vector2 = sz * 0.5
	var r_outer: float = minf(sz.x, sz.y) * 0.47
	# 发光八边形漫画爆发背板
	var poly: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		var ang: float = _phase * 0.5 + float(i) * (TAU / 8.0)
		var rad: float = r_outer * (0.96 if (i % 2 == 0) else 0.80)
		poly.append(center + Vector2.from_angle(ang) * rad)
	focus_halo_canvas.draw_colored_polygon(poly, Color(_focus_accent.r, _focus_accent.g, _focus_accent.b, 0.16))
	var poly_loop: PackedVector2Array = poly.duplicate()
	poly_loop.append(poly[0])
	focus_halo_canvas.draw_polyline(poly_loop, Color(_focus_accent.r, _focus_accent.g, _focus_accent.b, 0.84), 2.6, true)

	var spin: float = -_phase * 1.1
	for k: int in range(3):
		var a0: float = spin + float(k) * (TAU / 3.0)
		focus_halo_canvas.draw_arc(center, r_outer * 0.72, a0, a0 + 0.90, 20, CyberUITheme.GOLD_NEON, 3.2, true)
	CyberUITheme.draw_corner_brackets(focus_halo_canvas, Rect2(Vector2(6.0, 6.0), sz - Vector2(12.0, 12.0)), _focus_accent, 12.0, 2.2)

func _on_stat_bars_draw() -> void:
	var sz: Vector2 = stat_bars_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0 or _stat_rows.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var row_count: int = _stat_rows.size()
	var row_h: float = sz.y / float(row_count)
	var label_w: float = 52.0
	var value_w: float = 142.0
	var bar_x: float = label_w + 8.0
	var bar_w: float = maxf(64.0, sz.x - bar_x - value_w - 8.0)

	for i: int in range(row_count):
		var row: Dictionary = _stat_rows[i]
		var lbl: String = String(row.get("label", ""))
		var ratio: float = _display_stat_ratios[i] if i < _display_stat_ratios.size() else clampf(float(row.get("ratio", 0.5)), 0.05, 1.0)
		var val_txt: String = String(row.get("value", ""))
		var col: Color = row.get("color", CyberUITheme.CYAN_NEON) as Color

		var cy: float = row_h * (float(i) + 0.5)
		stat_bars_canvas.draw_string(font, Vector2(2.0, cy + 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, label_w, 15, Color(0.88, 0.93, 1.0, 0.96))

		var track_rect: Rect2 = Rect2(bar_x, cy - 9.0, bar_w, 18.0)
		stat_bars_canvas.draw_rect(track_rect, Color(0.09, 0.11, 0.20, 0.96), true)
		var fill_w: float = maxf(8.0, (bar_w - 4.0) * clampf(ratio, 0.05, 1.0))
		stat_bars_canvas.draw_rect(Rect2(bar_x + 2.0, cy - 7.0, fill_w, 14.0), col, true)
		stat_bars_canvas.draw_rect(Rect2(bar_x + 2.0, cy - 7.0, fill_w, 5.0), col.lightened(0.36), true)

		# 8 段霓虹发光刻度线
		for seg: int in range(1, 8):
			var sx: float = bar_x + (bar_w * float(seg) / 8.0)
			stat_bars_canvas.draw_line(Vector2(sx, cy - 8.0), Vector2(sx, cy + 8.0), Color(0.03, 0.02, 0.07, 0.80), 2.0)

		stat_bars_canvas.draw_rect(track_rect, CyberUITheme.INK_BLACK, false, 2.2)
		stat_bars_canvas.draw_string(font, Vector2(bar_x + bar_w + 10.0, cy + 5.0), val_txt, HORIZONTAL_ALIGNMENT_LEFT, value_w, 14, col.lightened(0.24))

func _on_launch_sheen_draw() -> void:
	var sz: Vector2 = launch_sheen_canvas.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	var cycle: float = fmod(_phase * 0.85, 2.4)
	if cycle < 0.8:
		var u: float = cycle / 0.8
		var cx: float = lerpf(-70.0, sz.x + 70.0, u)
		var sheen: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 24.0, 0.0),
			Vector2(cx + 16.0, 0.0),
			Vector2(cx - 14.0, sz.y),
			Vector2(cx - 54.0, sz.y),
		])
		launch_sheen_canvas.draw_colored_polygon(sheen, Color(1.0, 0.98, 0.90, 0.30))
	CyberUITheme.draw_corner_brackets(launch_sheen_canvas, Rect2(Vector2(7.0, 6.0), sz - Vector2(14.0, 12.0)), CyberUITheme.GOLD_NEON, 12.0, 2.2)

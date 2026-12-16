class_name LoadoutSelectScreen
extends CanvasLayer
## 影院级极简氛围感出击准备界面：
## - 动态氛围背景着色器（随当前所选地图与干员实时呼吸切换雨夜靛蓝 / 冰青机房 / 雨林暖阳丁达尔光束）；
## - 左侧开放式英雄展台：无繁复外框，316×316 大尺寸立绘直立于柔和聚光灯与极细光环之上，搭配极简属性细条与紧凑头像快切槽；
## - 右侧半透明磨砂简报栏：3 条横幅式意境地图卡片（内置柔和生态剪影画卷与 Boss 头像）、极简节奏切换器、紧凑热度芯片与柔和扫光出击键。

signal launch_requested()
signal closed()

const _ATMOSPHERIC_BG_SHADER_PATH: String = "res://assets/shaders/atmospheric_loadout_bg.gdshader"

class _CharSlotView extends RefCounted:
	var char_id: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
	var char_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var button: Button = null
	var portrait: TextureRect = null
	var name_label: Label = null
	var lock_label: Label = null
	var indicator: ColorRect = null

class _StageStripView extends RefCounted:
	var stage_id: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var stage_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var click_button: Button = null
	var art_canvas: Control = null
	var boss_portrait: TextureRect = null
	var title_label: Label = null
	var subtitle_label: Label = null
	var status_label: Label = null
	var unlock_button: Button = null

@onready var root_control: Control = $Root
@onready var bg_shader_rect: ColorRect = $Root/BgShaderRect
@onready var bg_canvas: Control = $Root/BgCanvas
@onready var close_button: Button = $Root/MainMargin/MainVBox/TopBar/CloseButton
@onready var gold_pill: PanelContainer = $Root/MainMargin/MainVBox/TopBar/GoldPill
@onready var gold_label: Label = $Root/MainMargin/MainVBox/TopBar/GoldPill/GoldLabel

@onready var focus_halo_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroStageArea/FocusHaloCanvas
@onready var focus_sprite_rect: TextureRect = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroStageArea/FocusSpriteRect
@onready var pose_anchor: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroStageArea/PoseAnchor
@onready var role_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/NameRow/NameLeft/RoleLine/RoleLabel
@onready var focus_status_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/NameRow/NameLeft/RoleLine/FocusStatusLabel
@onready var focus_name_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/NameRow/NameLeft/FocusNameLabel
@onready var focus_action_button: Button = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/NameRow/FocusActionButton
@onready var start_weapon_icon: TextureRect = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/WeaponRow/StartWeaponIcon
@onready var start_weapon_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/WeaponRow/WeaponTextCol/StartWeaponLabel
@onready var passive_label: Label = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/WeaponRow/WeaponTextCol/PassiveLabel
@onready var stat_bars_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/HeroInfoBlock/StatBarsCanvas
@onready var characters_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/LeftHeroColumn/CharactersRow

@onready var stages_list: VBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/StagesList
@onready var mode_track: PanelContainer = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/ModeBlock/ModeTrack
@onready var mode_quick_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/ModeBlock/ModeTrack/ModeHBox/ModeQuickButton
@onready var mode_standard_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/ModeBlock/ModeTrack/ModeHBox/ModeStandardButton
@onready var heat_badge_label: Label = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/HeatBlock/HeatHeader/HeatBadgeLabel
@onready var heat_chips_row: HBoxContainer = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/HeatBlock/HeatChipsRow
@onready var brief_hint_label: Label = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/LaunchBlock/BriefHintLabel
@onready var launch_button: Button = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/LaunchBlock/LaunchButton
@onready var launch_sheen_canvas: Control = $Root/MainMargin/MainVBox/ContentSplit/RightBriefingColumn/LaunchBlock/LaunchButton/LaunchSheenCanvas

var _is_open: bool = false
var _phase: float = 0.0
var _preview_character: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
var _focus_accent: Color = Color(0.46, 0.86, 0.98, 1.0)
var _cur_bg_deep: Color = Color(0.035, 0.043, 0.078, 1.0)
var _cur_stage_tint: Color = Color(0.16, 0.24, 0.48, 1.0)
var _cur_char_accent: Color = Color(0.46, 0.86, 0.98, 1.0)
var _target_bg_deep: Color = Color(0.035, 0.043, 0.078, 1.0)
var _target_stage_tint: Color = Color(0.16, 0.24, 0.48, 1.0)
var _target_char_accent: Color = Color(0.46, 0.86, 0.98, 1.0)
var _char_views: Array[_CharSlotView] = []
var _stage_views: Array[_StageStripView] = []
var _heat_buttons: Dictionary = {}
var _stat_rows: Array[Dictionary] = []
var _display_stat_ratios: Array[float] = [0.65, 0.80, 0.72, 0.68]
var _bg_shader_mat: ShaderMaterial = null
var _pose_preview_buttons: Array[Button] = []
var _ju_fufu_preview_pose: int = 0
var _gemini_forge_button: Button = null
var _gemini_forge_modal: GeminiForgeModal = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	_init_atmospheric_shader()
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
	_build_stage_strips()
	_build_heat_chips()
	_preview_character = RunConfig.selected_character
	refresh_view()
	_snap_atmosphere_colors()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.disconnect(refresh_view)

func _process(delta: float) -> void:
	if not _is_open:
		return
	_phase += delta

	# 平滑过渡氛围色温（切地图 / 切干员时灯光像摄影棚柔光般自然渐变）
	var lerp_w: float = clampf(delta * 4.5, 0.0, 1.0)
	_cur_bg_deep = _cur_bg_deep.lerp(_target_bg_deep, lerp_w)
	_cur_stage_tint = _cur_stage_tint.lerp(_target_stage_tint, lerp_w)
	_cur_char_accent = _cur_char_accent.lerp(_target_char_accent, lerp_w)
	_push_shader_uniforms()

	# 平滑过渡 4 条极细属性条
	var bars_dirty: bool = false
	for i: int in range(mini(_stat_rows.size(), _display_stat_ratios.size())):
		var target_r: float = clampf(float(_stat_rows[i].get("ratio", 0.5)), 0.05, 1.0)
		var next_r: float = lerpf(_display_stat_ratios[i], target_r, clampf(delta * 10.0, 0.0, 1.0))
		if absf(next_r - _display_stat_ratios[i]) > 0.001:
			_display_stat_ratios[i] = next_r
			bars_dirty = true
	if bars_dirty and stat_bars_canvas != null:
		stat_bars_canvas.queue_redraw()

	if focus_halo_canvas != null:
		focus_halo_canvas.queue_redraw()
	if launch_sheen_canvas != null:
		launch_sheen_canvas.queue_redraw()
	for sv: _StageStripView in _stage_views:
		if sv.art_canvas != null:
			sv.art_canvas.queue_redraw()
	if focus_sprite_rect != null:
		var bob: float = sin(_phase * 2.1) * 5.0
		focus_sprite_rect.offset_top = -168.0 + bob
		focus_sprite_rect.offset_bottom = 148.0 + bob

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

## 返回选人界面使用的动态氛围背景 ShaderMaterial（供自动化测试校验）。
func get_bg_shader_material() -> ShaderMaterial:
	return _bg_shader_mat

func show_loadout() -> void:
	_is_open = true
	_ensure_valid_selection()
	_preview_character = RunConfig.selected_character
	refresh_view()
	_snap_atmosphere_colors()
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

## 切换预览/选中角色（已解锁角色同步生效并触发柔和弹性浮现）。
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

func get_ju_fufu_preview_pose() -> int:
	return _ju_fufu_preview_pose

func get_pose_preview_button_count() -> int:
	return _pose_preview_buttons.size()

func get_gemini_forge_modal() -> GeminiForgeModal:
	return _gemini_forge_modal

func refresh_view() -> void:
	if gold_label == null:
		return
	gold_label.text = "%d G" % SaveManager.total_gold
	_update_target_atmosphere()
	_refresh_gemini_forge_button()
	_refresh_focus_stage()
	_refresh_character_slots()
	_refresh_stage_strips()
	_refresh_mode_segments()
	_refresh_heat_chips()
	_refresh_brief_summary()
	if bg_canvas != null:
		bg_canvas.queue_redraw()

func _init_atmospheric_shader() -> void:
	if ResourceLoader.exists(_ATMOSPHERIC_BG_SHADER_PATH):
		var shd: Resource = ResourceLoader.load(_ATMOSPHERIC_BG_SHADER_PATH)
		if shd is Shader:
			_bg_shader_mat = ShaderMaterial.new()
			_bg_shader_mat.shader = shd as Shader
			if bg_shader_rect != null:
				bg_shader_rect.material = _bg_shader_mat
			_push_shader_uniforms()
			return
	_bg_shader_mat = CyberUITheme.create_menu_bg_material(CyberUITheme.CYAN_NEON, CyberUITheme.VIOLET_NEON, 0.35)
	if bg_shader_rect != null and _bg_shader_mat != null:
		bg_shader_rect.material = _bg_shader_mat

func _update_target_atmosphere() -> void:
	match RunConfig.selected_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_target_bg_deep = Color(0.025, 0.055, 0.095, 1.0)
			_target_stage_tint = Color(0.10, 0.42, 0.56, 1.0)
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			_target_bg_deep = Color(0.032, 0.068, 0.052, 1.0)
			_target_stage_tint = Color(0.18, 0.46, 0.28, 1.0)
		_:
			_target_bg_deep = Color(0.038, 0.042, 0.082, 1.0)
			_target_stage_tint = Color(0.20, 0.22, 0.48, 1.0)
	var ccfg: Dictionary = RunConfig.get_character_config(_preview_character)
	_target_char_accent = _soften_accent(ccfg.get("accent", Color(0.42, 0.86, 0.98, 1.0)) as Color)

func _snap_atmosphere_colors() -> void:
	_update_target_atmosphere()
	_cur_bg_deep = _target_bg_deep
	_cur_stage_tint = _target_stage_tint
	_cur_char_accent = _target_char_accent
	_push_shader_uniforms()

func _push_shader_uniforms() -> void:
	if _bg_shader_mat == null:
		return
	_bg_shader_mat.set_shader_parameter(&"bg_deep", _cur_bg_deep)
	_bg_shader_mat.set_shader_parameter(&"stage_tint", _cur_stage_tint)
	_bg_shader_mat.set_shader_parameter(&"char_accent", _cur_char_accent)
	_bg_shader_mat.set_shader_parameter(&"mist_intensity", 0.58)

func _soften_accent(c: Color) -> Color:
	return c.lerp(Color(0.92, 0.96, 1.0, 1.0), 0.14)

func _make_glass_style(bg: Color, border: Color, border_w: int = 1, radius: int = 10, pad_x: float = 16.0, pad_y: float = 10.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _apply_minimal_ghost_button(btn: Button, accent: Color, active: bool = false, radius: int = 10) -> void:
	if btn == null:
		return
	var bg_n: Color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.52) if active else Color(1.0, 1.0, 1.0, 0.045)
	var bd_n: Color = Color(accent.r, accent.g, accent.b, 0.78) if active else Color(1.0, 1.0, 1.0, 0.12)
	var normal: StyleBoxFlat = _make_glass_style(bg_n, bd_n, 1, radius, 16.0, 8.0)
	var hover: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.26, accent.g * 0.26, accent.b * 0.26, 0.62) if active else Color(1.0, 1.0, 1.0, 0.095),
		Color(accent.r, accent.g, accent.b, 0.88),
		1,
		radius,
		16.0,
		8.0
	)
	var pressed: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.18, 0.72),
		Color(accent.r, accent.g, accent.b, 0.95),
		1,
		radius,
		16.0,
		8.0
	)
	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.98) if active else Color(0.82, 0.87, 0.95, 0.88))
	btn.add_theme_color_override(&"font_hover_color", Color(1.0, 1.0, 1.0, 1.0))

func _apply_launch_cta_style(accent: Color) -> void:
	if launch_button == null:
		return
	var fill: Color = accent.lerp(Color(0.98, 0.99, 1.0, 1.0), 0.18)
	var normal: StyleBoxFlat = _make_glass_style(
		Color(fill.r, fill.g, fill.b, 0.92),
		Color(1.0, 1.0, 1.0, 0.45),
		1,
		12,
		24.0,
		14.0
	)
	normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
	normal.shadow_size = 18
	normal.shadow_offset = Vector2(0.0, 4.0)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(minf(fill.r + 0.08, 1.0), minf(fill.g + 0.08, 1.0), minf(fill.b + 0.08, 1.0), 0.98)
	hover.shadow_size = 24
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(fill.r * 0.82, fill.g * 0.82, fill.b * 0.82, 0.96)
	pressed.shadow_size = 8
	launch_button.add_theme_stylebox_override(&"normal", normal)
	launch_button.add_theme_stylebox_override(&"hover", hover)
	launch_button.add_theme_stylebox_override(&"pressed", pressed)
	launch_button.add_theme_stylebox_override(&"focus", hover)
	launch_button.add_theme_color_override(&"font_color", Color(0.03, 0.05, 0.09, 0.98))
	launch_button.add_theme_color_override(&"font_hover_color", Color(0.02, 0.04, 0.08, 1.0))
	launch_button.add_theme_color_override(&"font_pressed_color", Color(0.02, 0.04, 0.08, 1.0))
	launch_button.add_theme_color_override(&"font_focus_color", Color(0.02, 0.04, 0.08, 1.0))

func _apply_static_theme() -> void:
	_apply_minimal_ghost_button(close_button, Color(0.74, 0.84, 0.96, 1.0), false, 10)
	_apply_launch_cta_style(_focus_accent)
	gold_pill.add_theme_stylebox_override(&"panel", _make_glass_style(Color(1.0, 1.0, 1.0, 0.04), Color(0.98, 0.86, 0.50, 0.28), 1, 18, 18.0, 7.0))
	mode_track.add_theme_stylebox_override(&"panel", _make_glass_style(Color(0.03, 0.04, 0.08, 0.52), Color(1.0, 1.0, 1.0, 0.09), 1, 12, 6.0, 6.0))

func _build_gemini_forge_entry() -> void:
	var top_bar: HBoxContainer = gold_pill.get_parent() as HBoxContainer
	if top_bar == null:
		return
	_gemini_forge_button = Button.new()
	_gemini_forge_button.name = "GeminiForgeButton"
	_gemini_forge_button.custom_minimum_size = Vector2(158.0, 40.0)
	_gemini_forge_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gemini_forge_button.add_theme_font_size_override(&"font_size", 14)
	_gemini_forge_button.text = "AI 契约"
	_apply_minimal_ghost_button(_gemini_forge_button, Color(0.72, 0.58, 0.98, 1.0), false, 18)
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
		_gemini_forge_button.text = "契约 · %s" % cname.left(8)
		_gemini_forge_button.tooltip_text = RunConfig.format_contract_modifiers(RunConfig.active_gemini_contract)
		_apply_minimal_ghost_button(_gemini_forge_button, Color(0.95, 0.80, 0.42, 1.0), true, 18)
	else:
		_gemini_forge_button.text = "AI 契约"
		_gemini_forge_button.tooltip_text = "用 Gemini AI 输入任意梗词锻造专属单局玩法契约与 Boss 垃圾话"
		_apply_minimal_ghost_button(_gemini_forge_button, Color(0.74, 0.62, 0.98, 1.0), false, 18)

func _on_gemini_forge_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _gemini_forge_modal != null:
		_gemini_forge_modal.show_forge()

func _on_gemini_forge_closed() -> void:
	refresh_view()
	if _is_open and launch_button != null:
		launch_button.grab_focus()

func _build_pose_preview_bar() -> void:
	_pose_preview_buttons.clear()
	if pose_anchor == null:
		return
	var labels: Array[String] = ["待机", "奔跑", "冲刺", "奥义"]
	for i: int in range(labels.size()):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(68.0, 28.0)
		btn.add_theme_font_size_override(&"font_size", 12)
		btn.text = labels[i]
		btn.pressed.connect(_on_pose_preview_clicked.bind(i))
		pose_anchor.add_child(btn)
		_pose_preview_buttons.append(btn)
	pose_anchor.visible = false

func _on_pose_preview_clicked(pose_index: int) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	set_ju_fufu_preview_pose(pose_index)

func _build_character_slots() -> void:
	_char_views.clear()
	for child: Node in characters_row.get_children():
		child.free()

	for cfg: Dictionary in RunConfig.get_all_character_configs():
		var cid: RunConfig.CharacterId = cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId
		var accent: Color = _soften_accent(cfg.get("accent", Color(0.42, 0.86, 0.98, 1.0)) as Color)

		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 96.0)
		btn.clip_contents = true
		btn.pressed.connect(_on_character_slot_clicked.bind(cid))
		characters_row.add_child(btn)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 8.0
		vb.offset_right = -8.0
		vb.offset_top = 8.0
		vb.offset_bottom = -8.0
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override(&"separation", 4)
		btn.add_child(vb)

		var port: TextureRect = TextureRect.new()
		port.custom_minimum_size = Vector2(54.0, 54.0)
		port.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.texture = PlaceholderArt.get_character_portrait(cid)
		vb.add_child(port)

		var name_l: Label = Label.new()
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_font_size_override(&"font_size", 13)
		name_l.text = String(cfg.get("name", ""))
		vb.add_child(name_l)

		var lock_l: Label = Label.new()
		lock_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		lock_l.offset_left = -56.0
		lock_l.offset_right = -6.0
		lock_l.offset_top = 5.0
		lock_l.offset_bottom = 22.0
		lock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lock_l.add_theme_font_size_override(&"font_size", 11)
		lock_l.add_theme_color_override(&"font_color", Color(0.96, 0.84, 0.46, 0.90))
		btn.add_child(lock_l)

		var ind: ColorRect = ColorRect.new()
		ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ind.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		ind.offset_top = -3.0
		ind.offset_bottom = 0.0
		ind.color = accent
		btn.add_child(ind)

		var view: _CharSlotView = _CharSlotView.new()
		view.char_id = cid
		view.char_key = String(cfg.get("key", ""))
		view.unlock_cost = int(cfg.get("unlock_cost", 0))
		view.accent = accent
		view.button = btn
		view.portrait = port
		view.name_label = name_l
		view.lock_label = lock_l
		view.indicator = ind
		_char_views.append(view)

func _build_stage_strips() -> void:
	_stage_views.clear()
	for child: Node in stages_list.get_children():
		child.free()

	var stage_index: int = 0
	for cfg: Dictionary in RunConfig.get_all_stage_configs():
		stage_index += 1
		var sid: RunConfig.StageId = cfg.get("id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId
		var accent: Color = _stage_palette_accent(sid)

		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(0.0, 102.0)
		stages_list.add_child(panel)

		var root_layer: Control = Control.new()
		root_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_child(root_layer)

		var art_canvas: Control = Control.new()
		art_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_canvas.clip_contents = true
		art_canvas.draw.connect(_on_stage_art_draw.bind(art_canvas, sid, accent))
		root_layer.add_child(art_canvas)

		var click_btn: Button = Button.new()
		click_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		click_btn.flat = true
		click_btn.pressed.connect(_on_stage_clicked.bind(sid))
		root_layer.add_child(click_btn)

		var row: HBoxContainer = HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 18.0
		row.offset_right = -16.0
		row.offset_top = 12.0
		row.offset_bottom = -12.0
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 14)
		root_layer.add_child(row)

		var text_col: VBoxContainer = VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.alignment = BoxContainer.ALIGNMENT_CENTER
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_theme_constant_override(&"separation", 4)
		row.add_child(text_col)

		var head_row: HBoxContainer = HBoxContainer.new()
		head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head_row.add_theme_constant_override(&"separation", 10)
		text_col.add_child(head_row)

		var title_l: Label = Label.new()
		title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_l.add_theme_font_size_override(&"font_size", 19)
		title_l.add_theme_color_override(&"font_color", Color(0.97, 0.98, 1.0, 0.98))
		title_l.text = "0%d   %s" % [stage_index, _short_stage_name(sid, String(cfg.get("name", "")))]
		head_row.add_child(title_l)

		var status_l: Label = Label.new()
		status_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_l.add_theme_font_size_override(&"font_size", 12)
		head_row.add_child(status_l)

		var sub_l: Label = Label.new()
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_l.add_theme_font_size_override(&"font_size", 13)
		sub_l.add_theme_color_override(&"font_color", Color(0.76, 0.82, 0.92, 0.78))
		sub_l.text = "%s  ·  %s" % [String(cfg.get("boss_name", "")), _short_stage_gimmick(sid)]
		text_col.add_child(sub_l)

		var unlock_btn: Button = Button.new()
		unlock_btn.visible = false
		unlock_btn.custom_minimum_size = Vector2(118.0, 36.0)
		unlock_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		unlock_btn.add_theme_font_size_override(&"font_size", 13)
		unlock_btn.pressed.connect(_on_stage_unlock_clicked.bind(sid))
		row.add_child(unlock_btn)

		var boss_port: TextureRect = TextureRect.new()
		boss_port.custom_minimum_size = Vector2(64.0, 64.0)
		boss_port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		boss_port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boss_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		boss_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		boss_port.texture = _stage_boss_texture(sid)
		row.add_child(boss_port)

		var sv: _StageStripView = _StageStripView.new()
		sv.stage_id = sid
		sv.stage_key = String(cfg.get("key", ""))
		sv.unlock_cost = int(cfg.get("unlock_cost", 0))
		sv.accent = accent
		sv.panel = panel
		sv.click_button = click_btn
		sv.art_canvas = art_canvas
		sv.boss_portrait = boss_port
		sv.title_label = title_l
		sv.subtitle_label = sub_l
		sv.status_label = status_l
		sv.unlock_button = unlock_btn
		_stage_views.append(sv)

func _build_heat_chips() -> void:
	_heat_buttons.clear()
	if heat_chips_row == null:
		return
	for child: Node in heat_chips_row.get_children():
		child.free()
	for spec: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var aid: String = String(spec.get("id", ""))
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 36.0)
		btn.add_theme_font_size_override(&"font_size", 13)
		btn.text = String(spec.get("short_label", aid))
		btn.tooltip_text = "%s：%s" % [String(spec.get("name", aid)), String(spec.get("desc", ""))]
		btn.pressed.connect(_on_heat_chip_toggled.bind(aid))
		heat_chips_row.add_child(btn)
		_heat_buttons[aid] = btn

func _refresh_focus_stage() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var unlocked: bool = SaveManager.is_character_unlocked(ckey)
	var selected: bool = unlocked and RunConfig.selected_character == _preview_character
	_focus_accent = _soften_accent(cfg.get("accent", Color(0.42, 0.86, 0.98, 1.0)) as Color)

	if _preview_character == RunConfig.CharacterId.JU_FUFU:
		focus_sprite_rect.texture = _get_ju_fufu_pose_texture(_ju_fufu_preview_pose)
		if pose_anchor != null:
			pose_anchor.visible = true
			for i: int in range(_pose_preview_buttons.size()):
				_apply_minimal_ghost_button(_pose_preview_buttons[i], _focus_accent, i == _ju_fufu_preview_pose, 14)
	else:
		focus_sprite_rect.texture = PlaceholderArt.get_character_sprite(_preview_character, 0)
		if pose_anchor != null:
			pose_anchor.visible = false

	focus_sprite_rect.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.60, 0.64, 0.72, 0.85)
	role_label.text = String(cfg.get("title", ""))
	role_label.add_theme_color_override(&"font_color", _focus_accent)
	focus_name_label.text = String(cfg.get("name", ""))

	if selected:
		focus_status_label.text = "·  当前出战"
		focus_status_label.add_theme_color_override(&"font_color", Color(0.96, 0.88, 0.56, 0.92))
		focus_action_button.visible = false
	elif unlocked:
		focus_status_label.text = "·  已解锁"
		focus_status_label.add_theme_color_override(&"font_color", Color(0.70, 0.86, 0.96, 0.78))
		focus_action_button.visible = false
	else:
		var cost: int = int(cfg.get("unlock_cost", 0))
		focus_status_label.text = "·  未解锁"
		focus_status_label.add_theme_color_override(&"font_color", Color(0.86, 0.62, 0.66, 0.82))
		focus_action_button.visible = true
		focus_action_button.text = "解锁 · %d G" % cost
		focus_action_button.disabled = SaveManager.total_gold < cost
		_apply_minimal_ghost_button(focus_action_button, Color(0.98, 0.84, 0.44, 1.0), SaveManager.total_gold >= cost, 10)

	var weapon_meta: Dictionary = _character_weapon_meta(_preview_character)
	start_weapon_icon.texture = PlaceholderArt.resolve_item_icon(weapon_meta.get("icon_id", &"W01") as StringName, 2, null)
	start_weapon_label.text = String(weapon_meta.get("weapon_text", ""))
	passive_label.text = String(weapon_meta.get("passive_text", ""))
	_stat_rows = _character_stat_rows(_preview_character)
	_apply_launch_cta_style(_focus_accent)
	stat_bars_canvas.queue_redraw()
	focus_halo_canvas.queue_redraw()

func _refresh_character_slots() -> void:
	for view: _CharSlotView in _char_views:
		var unlocked: bool = SaveManager.is_character_unlocked(view.char_key)
		var is_preview: bool = _preview_character == view.char_id
		var is_selected: bool = unlocked and RunConfig.selected_character == view.char_id

		var bg_c: Color = Color(view.accent.r * 0.16, view.accent.g * 0.16, view.accent.b * 0.18, 0.56) if is_preview else Color(0.03, 0.04, 0.08, 0.42)
		var bd_c: Color = Color(view.accent.r, view.accent.g, view.accent.b, 0.78) if is_preview else Color(1.0, 1.0, 1.0, 0.08)
		var sb: StyleBoxFlat = _make_glass_style(bg_c, bd_c, 1, 12, 0.0, 0.0)
		var sb_h: StyleBoxFlat = _make_glass_style(
			Color(view.accent.r * 0.18, view.accent.g * 0.18, view.accent.b * 0.20, 0.62),
			Color(view.accent.r, view.accent.g, view.accent.b, 0.72),
			1,
			12,
			0.0,
			0.0
		)
		view.button.add_theme_stylebox_override(&"normal", sb)
		view.button.add_theme_stylebox_override(&"hover", sb_h)
		view.button.add_theme_stylebox_override(&"pressed", sb_h)
		view.button.add_theme_stylebox_override(&"focus", sb_h)

		view.portrait.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.46, 0.50, 0.58, 0.76)
		view.name_label.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.98) if is_preview else Color(0.76, 0.80, 0.88, 0.78))
		view.lock_label.visible = not unlocked
		view.lock_label.text = "%dG" % view.unlock_cost if not unlocked else ""
		view.indicator.visible = is_selected or is_preview
		view.indicator.color = view.accent if is_selected else Color(view.accent.r, view.accent.g, view.accent.b, 0.45)

func _refresh_stage_strips() -> void:
	for sv: _StageStripView in _stage_views:
		var unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		var selected: bool = unlocked and RunConfig.selected_stage == sv.stage_id

		var bg_c: Color = Color(sv.accent.r * 0.14, sv.accent.g * 0.16, sv.accent.b * 0.18, 0.54) if selected else Color(0.03, 0.04, 0.08, 0.46)
		var bd_c: Color = Color(sv.accent.r, sv.accent.g, sv.accent.b, 0.82) if selected else Color(1.0, 1.0, 1.0, 0.09)
		var sb: StyleBoxFlat = _make_glass_style(bg_c, bd_c, 1, 14, 0.0, 0.0)
		if selected:
			sb.border_width_left = 3
		sv.panel.add_theme_stylebox_override(&"panel", sb)

		sv.boss_portrait.modulate = Color(1.0, 1.0, 1.0, 0.98) if unlocked else Color(0.42, 0.46, 0.54, 0.65)
		if selected:
			sv.status_label.text = "已选定"
			sv.status_label.add_theme_color_override(&"font_color", sv.accent)
			sv.unlock_button.visible = false
		elif unlocked:
			sv.status_label.text = ""
			sv.unlock_button.visible = false
		else:
			sv.status_label.text = "未解锁"
			sv.status_label.add_theme_color_override(&"font_color", Color(0.84, 0.64, 0.66, 0.76))
			sv.unlock_button.visible = true
			sv.unlock_button.text = "解锁 %d G" % sv.unlock_cost
			sv.unlock_button.disabled = SaveManager.total_gold < sv.unlock_cost
			_apply_minimal_ghost_button(sv.unlock_button, Color(0.98, 0.84, 0.44, 1.0), SaveManager.total_gold >= sv.unlock_cost, 10)
		sv.art_canvas.queue_redraw()

func _refresh_mode_segments() -> void:
	var is_quick: bool = RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M
	_apply_minimal_ghost_button(mode_quick_button, _focus_accent, is_quick, 8)
	_apply_minimal_ghost_button(mode_standard_button, _focus_accent, not is_quick, 8)

func _refresh_heat_chips() -> void:
	var heat_lv: int = RunConfig.get_heat_level()
	var bonus_pct: int = int(roundf((RunConfig.get_heat_gold_multiplier() - 1.0) * 100.0))
	if heat_badge_label != null:
		heat_badge_label.text = "HEAT Lv.%d · 金币 +%d%%" % [heat_lv, bonus_pct]
		heat_badge_label.add_theme_color_override(
			&"font_color",
			Color(0.98, 0.76, 0.42, 0.96) if heat_lv > 0 else Color(0.66, 0.72, 0.82, 0.64)
		)
	for spec: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var aid: String = String(spec.get("id", ""))
		if not _heat_buttons.has(aid):
			continue
		var btn: Button = _heat_buttons[aid] as Button
		var active: bool = RunConfig.has_heat_affix(aid)
		var accent: Color = _soften_accent(spec.get("accent", Color(0.96, 0.56, 0.64, 1.0)) as Color)
		_apply_minimal_ghost_button(btn, accent, active, 8)

func _refresh_brief_summary() -> void:
	var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	var scfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var pace_str: String = "03:00" if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M else "10:00"
	var heat_lv: int = RunConfig.get_heat_level()
	var suffix: String = "  ·  HEAT Lv.%d" % heat_lv if heat_lv > 0 else ""
	if RunConfig.has_gemini_contract():
		suffix += "  ·  %s" % String(RunConfig.active_gemini_contract.get("contract_name", "AI契约")).left(8)
	brief_hint_label.text = "%s  ·  %s  ·  %s%s" % [
		String(ccfg.get("name", "林加班")),
		_short_stage_name(RunConfig.selected_stage, String(scfg.get("name", ""))),
		pace_str,
		suffix,
	]

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	# 顶部细如发丝的极简分隔线
	bg_canvas.draw_line(Vector2(68.0, 92.0), Vector2(sz.x - 68.0, 92.0), Color(1.0, 1.0, 1.0, 0.08), 1.0, true)
	# 左右两栏之间若隐若现的极细竖向中轴呼吸线
	var mid_x: float = sz.x * 0.545
	bg_canvas.draw_line(Vector2(mid_x, 128.0), Vector2(mid_x, sz.y - 54.0), Color(1.0, 1.0, 1.0, 0.06), 1.0, true)

func _on_focus_halo_draw() -> void:
	var sz: Vector2 = focus_halo_canvas.size
	var center: Vector2 = sz * 0.5
	var r_main: float = minf(sz.x, sz.y) * 0.42
	var accent: Color = _cur_char_accent
	var pulse: float = 0.5 + 0.5 * sin(_phase * 1.9)

	# 1. 极淡大号杂志编排数字水印（营造氛围与高级纵深感）
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var code: String = _character_editorial_code(_preview_character)
		focus_halo_canvas.draw_string(
			font,
			Vector2(10.0, 92.0),
			code,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			86,
			Color(accent.r, accent.g, accent.b, 0.065)
		)

	# 2. 多层羽化柔和舞台聚光背晕（彻底消除生硬圆边，与背景体积光融为一体）
	for step_i: int in range(7):
		var frac: float = float(step_i + 1) / 7.0
		var rad: float = r_main * lerpf(1.38, 0.42, frac)
		var alpha: float = (0.012 + 0.008 * frac) * (0.85 + 0.15 * pulse)
		focus_halo_canvas.draw_circle(center + Vector2(0.0, -8.0), rad, Color(accent.r, accent.g, accent.b, alpha))

	# 3. 极简细线环形轨道（1px 呼吸光环 + 缓慢漂移微光点）
	focus_halo_canvas.draw_arc(center + Vector2(0.0, -8.0), r_main * 0.96, 0.0, TAU, 72, Color(1.0, 1.0, 1.0, 0.08), 1.0, true)
	var arc_start: float = _phase * 0.35
	focus_halo_canvas.draw_arc(center + Vector2(0.0, -8.0), r_main * 0.96, arc_start, arc_start + 1.15, 28, Color(accent.r, accent.g, accent.b, 0.52), 1.8, true)
	focus_halo_canvas.draw_arc(center + Vector2(0.0, -8.0), r_main * 0.96, arc_start + PI, arc_start + PI + 0.65, 20, Color(1.0, 1.0, 1.0, 0.28), 1.4, true)

	# 4. 脚底柔和透视光面投影底座
	var base_y: float = center.y + r_main * 0.78
	focus_halo_canvas.draw_set_transform(Vector2(center.x, base_y), 0.0, Vector2(1.0, 0.24))
	focus_halo_canvas.draw_circle(Vector2.ZERO, r_main * 0.82, Color(0.0, 0.0, 0.0, 0.32))
	focus_halo_canvas.draw_arc(Vector2.ZERO, r_main * 0.84, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.34), 1.6, true)
	focus_halo_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_stat_bars_draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null or _stat_rows.is_empty():
		return
	var sz: Vector2 = stat_bars_canvas.size
	# 2×2 紧凑极简极细属性条（4px 细轨，极度清爽）
	var col_gap: float = 28.0
	var col_w: float = maxf((sz.x - col_gap) * 0.5, 120.0)
	var row_h: float = 34.0
	for i: int in range(mini(_stat_rows.size(), 4)):
		var r: int = i / 2
		var c: int = i % 2
		var x0: float = float(c) * (col_w + col_gap)
		var y0: float = float(r) * row_h + 2.0
		var row: Dictionary = _stat_rows[i]
		var label_txt: String = String(row.get("label", ""))
		var val_txt: String = String(row.get("value", ""))
		var ratio: float = _display_stat_ratios[i] if i < _display_stat_ratios.size() else float(row.get("ratio", 0.5))
		var col: Color = _soften_accent(row.get("color", _focus_accent) as Color)

		stat_bars_canvas.draw_string(font, Vector2(x0, y0 + 13.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.70, 0.76, 0.86, 0.78))
		stat_bars_canvas.draw_string(font, Vector2(x0, y0 + 13.0), val_txt, HORIZONTAL_ALIGNMENT_RIGHT, col_w, 12, Color(0.95, 0.97, 1.0, 0.94))

		var bar_y: float = y0 + 21.0
		stat_bars_canvas.draw_rect(Rect2(x0, bar_y, col_w, 3.5), Color(1.0, 1.0, 1.0, 0.09), true)
		var fill_w: float = maxf(col_w * clampf(ratio, 0.04, 1.0), 4.0)
		stat_bars_canvas.draw_rect(Rect2(x0, bar_y, fill_w, 3.5), Color(col.r, col.g, col.b, 0.88), true)
		stat_bars_canvas.draw_circle(Vector2(x0 + fill_w, bar_y + 1.75), 2.8, Color(1.0, 1.0, 1.0, 0.90))

func _on_stage_art_draw(canvas: Control, sid: RunConfig.StageId, accent: Color) -> void:
	var sz: Vector2 = canvas.size
	var is_sel: bool = RunConfig.selected_stage == sid
	var boost: float = 1.0 if is_sel else 0.55

	# 右侧多段平滑羽化氛围光幕（彻底无硬弧线边界，让文字区与右侧剪影自然融合）
	for fade_i: int in range(6):
		var f_t: float = float(fade_i) / 6.0
		var x_start: float = sz.x * lerpf(0.32, 0.78, f_t)
		canvas.draw_rect(Rect2(x_start, 0.0, sz.x - x_start, sz.y), Color(accent.r, accent.g, accent.b, 0.022 * boost), true)

	if sid == RunConfig.StageId.STAGE1_CYBER_OFFICE:
		# 雨夜都市摩天楼远景剪影 + 稀疏暖黄加班窗点
		var heights: Array[float] = [0.42, 0.68, 0.52, 0.80, 0.58, 0.72, 0.48]
		var bw: float = (sz.x * 0.48) / float(heights.size())
		var start_x: float = sz.x * 0.50
		for i: int in range(heights.size()):
			var bh: float = sz.y * heights[i]
			var bx: float = start_x + float(i) * bw
			canvas.draw_rect(Rect2(bx + 2.0, sz.y - bh, bw - 5.0, bh), Color(0.06, 0.07, 0.14, 0.55 * boost), true)
			if i % 2 == 1:
				canvas.draw_rect(Rect2(bx + 8.0, sz.y - bh + 12.0, 6.0, 3.0), Color(0.98, 0.84, 0.46, 0.42 * boost), true)
				canvas.draw_rect(Rect2(bx + 18.0, sz.y - bh + 22.0, 8.0, 3.0), Color(accent.r, accent.g, accent.b, 0.36 * boost), true)
	elif sid == RunConfig.StageId.STAGE2_SERVER_ROOM:
		# 冷冽冰青数据光流线 + 服务器机柜光柱
		for row_i: int in range(3):
			var y_line: float = sz.y * (0.28 + float(row_i) * 0.24)
			canvas.draw_line(Vector2(sz.x * 0.44, y_line), Vector2(sz.x - 12.0, y_line), Color(accent.r, accent.g, accent.b, 0.16 * boost), 1.0, true)
			var dot_x: float = sz.x * 0.46 + fmod(_phase * (46.0 + float(row_i) * 18.0) + float(row_i) * 80.0, maxf(sz.x * 0.46, 60.0))
			canvas.draw_circle(Vector2(dot_x, y_line), 2.5, Color(accent.r, accent.g, accent.b, 0.68 * boost))
	else:
		# 奶龙热带雨林：层叠青翠芭蕉叶远影 + 漂浮暖金萤火虫
		for leaf_i: int in range(4):
			var lx: float = sz.x * (0.58 + float(leaf_i) * 0.11)
			var ly: float = sz.y * (0.88 - float(leaf_i % 2) * 0.16)
			canvas.draw_circle(Vector2(lx, ly), 28.0 + float(leaf_i) * 4.0, Color(0.14, 0.42, 0.24, 0.24 * boost))
		for f_i: int in range(5):
			var fx: float = sz.x * (0.52 + float(f_i) * 0.09) + sin(_phase * 1.3 + float(f_i) * 1.9) * 8.0
			var fy: float = sz.y * (0.26 + float(f_i % 3) * 0.24) + cos(_phase * 1.1 + float(f_i)) * 5.0
			var fa: float = (0.35 + 0.55 * (0.5 + 0.5 * sin(_phase * 2.4 + float(f_i) * 2.1))) * boost
			canvas.draw_circle(Vector2(fx, fy), 2.2, Color(0.98, 0.90, 0.46, fa))

func _on_launch_sheen_draw() -> void:
	var sz: Vector2 = launch_sheen_canvas.size
	var x_pos: float = fmod(_phase * 190.0, sz.x + 260.0) - 130.0
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(x_pos, 0.0),
		Vector2(x_pos + 68.0, 0.0),
		Vector2(x_pos + 24.0, sz.y),
		Vector2(x_pos - 44.0, sz.y),
	])
	launch_sheen_canvas.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, 0.18))

func _on_character_slot_clicked(cid: RunConfig.CharacterId) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	focus_character(cid)

func _on_focus_action_pressed() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var cost: int = int(cfg.get("unlock_cost", 0))
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = _preview_character
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()
		return
	if SaveManager.try_unlock_character(ckey, cost):
		RunConfig.selected_character = _preview_character
		AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.03)
		refresh_view()
		_pop_focus_sprite()

func _on_stage_clicked(sid: RunConfig.StageId) -> void:
	var skey: String = RunConfig.get_stage_key(sid)
	if SaveManager.is_stage_unlocked(skey):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()

func _on_stage_unlock_clicked(sid: RunConfig.StageId) -> void:
	var cfg: Dictionary = RunConfig.get_stage_config(sid)
	var skey: String = String(cfg.get("key", ""))
	var cost: int = int(cfg.get("unlock_cost", 0))
	if SaveManager.try_unlock_stage(skey, cost):
		RunConfig.selected_stage = sid
		AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.03)
		refresh_view()

func _on_mode_selected(mode: RunConfig.StageMode) -> void:
	RunConfig.selected_mode = mode
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_heat_chip_toggled(affix_id: String) -> void:
	RunConfig.toggle_heat_affix(affix_id)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_launch_pressed() -> void:
	_ensure_valid_selection()
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	launch_requested.emit()

func _ensure_valid_selection() -> void:
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	if not SaveManager.is_stage_unlocked(RunConfig.get_stage_key(RunConfig.selected_stage)):
		RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE

func _pop_focus_sprite() -> void:
	if focus_sprite_rect == null or not is_inside_tree():
		return
	focus_sprite_rect.scale = Vector2(0.92, 0.92)
	focus_sprite_rect.modulate.a = 0.65
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(focus_sprite_rect, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(focus_sprite_rect, "modulate:a", 1.0, 0.22)

func _get_ju_fufu_pose_texture(pose_index: int) -> Texture2D:
	match pose_index:
		1:
			return PlaceholderArt.get_character_sprite(RunConfig.CharacterId.JU_FUFU, 2)
		2:
			return PlaceholderArt.get_ju_fufu_dash_texture()
		3:
			return PlaceholderArt.get_ju_fufu_ult_texture()
		_:
			return PlaceholderArt.get_character_sprite(RunConfig.CharacterId.JU_FUFU, 0)

func _character_editorial_code(cid: RunConfig.CharacterId) -> String:
	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			return "02 // JUAN"
		RunConfig.CharacterId.CYBER_MONK:
			return "03 // MONK"
		RunConfig.CharacterId.JU_FUFU:
			return "04 // FUFU"
		_:
			return "01 // LIN"

func _stage_palette_accent(sid: RunConfig.StageId) -> Color:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return Color(0.42, 0.86, 0.96, 1.0)
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return Color(0.58, 0.88, 0.48, 1.0)
		_:
			return Color(0.68, 0.64, 0.98, 1.0)

func _short_stage_name(sid: RunConfig.StageId, fallback: String) -> String:
	match sid:
		RunConfig.StageId.STAGE1_CYBER_OFFICE:
			return "赛博写字楼"
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return "霓虹服务器机房"
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return "奶龙雨林广场"
		_:
			return fallback

func _short_stage_gimmick(sid: RunConfig.StageId) -> String:
	match sid:
		RunConfig.StageId.STAGE1_CYBER_OFFICE:
			return "过载咖啡机爆破"
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return "热力喷口冲刺加速"
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return "热带雨林弹跳踏板"
		_:
			return ""

func _stage_boss_texture(sid: RunConfig.StageId) -> Texture2D:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
		_:
			return PlaceholderArtEnemiesExt.get_boss_ddl_texture()

func _character_weapon_meta(cid: RunConfig.CharacterId) -> Dictionary:
	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			return {
				"icon_id": &"W02",
				"weapon_text": "初始武装  弹幕键帽冲锋枪 Lv.2",
				"passive_text": "额外弹道 +1 · 暴击率 +10% · 移速 +12%",
			}
		RunConfig.CharacterId.CYBER_MONK:
			return {
				"icon_id": &"W03",
				"weapon_text": "初始武装  物理超度木鱼 Lv.2",
				"passive_text": "最大生命 +35 · 拾取半径 +35% · 范围 +20%",
			}
		RunConfig.CharacterId.JU_FUFU:
			return {
				"icon_id": &"S04_HUPOWANG",
				"weapon_text": "初始武装  太刀 + 木鱼 + 一切献给虎破王",
				"passive_text": "最大生命 115 · 移速 +8% · 暴击 +8% · 弹体 +10%",
			}
		_:
			return {
				"icon_id": &"W01",
				"weapon_text": "初始武装  折叠机械太刀 + 键帽冲锋枪",
				"passive_text": "近远双持均衡开局 · 轻松割草与极限擦弹",
			}

func _character_stat_rows(cid: RunConfig.CharacterId) -> Array[Dictionary]:
	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			return [
				{"label": "生命", "value": "85", "ratio": 0.56, "color": Color(0.52, 0.90, 0.72, 1.0)},
				{"label": "移速", "value": "314", "ratio": 0.96, "color": Color(0.46, 0.86, 0.98, 1.0)},
				{"label": "火力", "value": "弹道 +1", "ratio": 0.94, "color": Color(0.96, 0.56, 0.62, 1.0)},
				{"label": "暴击", "value": "+10%", "ratio": 0.90, "color": Color(0.96, 0.84, 0.46, 1.0)},
			]
		RunConfig.CharacterId.CYBER_MONK:
			return [
				{"label": "生命", "value": "135", "ratio": 0.98, "color": Color(0.52, 0.90, 0.72, 1.0)},
				{"label": "移速", "value": "280", "ratio": 0.76, "color": Color(0.46, 0.86, 0.98, 1.0)},
				{"label": "范围", "value": "+20%", "ratio": 0.92, "color": Color(0.46, 0.92, 0.82, 1.0)},
				{"label": "磁吸", "value": "+35%", "ratio": 0.96, "color": Color(0.96, 0.84, 0.46, 1.0)},
			]
		RunConfig.CharacterId.JU_FUFU:
			return [
				{"label": "生命", "value": "115", "ratio": 0.84, "color": Color(0.52, 0.90, 0.72, 1.0)},
				{"label": "移速", "value": "302", "ratio": 0.90, "color": Color(0.46, 0.86, 0.98, 1.0)},
				{"label": "火力", "value": "虎破王", "ratio": 0.96, "color": Color(0.98, 0.74, 0.36, 1.0)},
				{"label": "暴击", "value": "+8%", "ratio": 0.86, "color": Color(0.96, 0.84, 0.46, 1.0)},
			]
		_:
			return [
				{"label": "生命", "value": "100", "ratio": 0.72, "color": Color(0.52, 0.90, 0.72, 1.0)},
				{"label": "移速", "value": "280", "ratio": 0.78, "color": Color(0.46, 0.86, 0.98, 1.0)},
				{"label": "火力", "value": "双武器", "ratio": 0.82, "color": Color(0.76, 0.68, 0.98, 1.0)},
				{"label": "均衡", "value": "A+", "ratio": 0.84, "color": Color(0.96, 0.84, 0.46, 1.0)},
			]

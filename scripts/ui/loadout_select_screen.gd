class_name LoadoutSelectScreen
extends CanvasLayer
## 分步式影院级极简氛围感出击准备界面（独立「选择角色」界面 → 独立「选择地图」界面）：
## - 两界面均采用可左右自由拖动的 3 卡聚光轮播台（Cover-Flow）：
##   · 每次屏幕严格仅显示 3 张卡片（中卡高亮提亮、左右邻卡压暗退后），第 4 张及以上卡片隐藏于画外，拖动时平滑浮现；
##   · 支持鼠标左键按住水平拖动（带惯性吸附）、点击左右邻卡切入中心、滚轮、左右方向键与边缘轻箭头；
## - 动态氛围着色器背景随当前聚焦干员与地图实时柔和呼吸变色（雨夜靛蓝 / 冰青机房 / 雨林暖阳）。

signal launch_requested()
signal closed()
signal step_changed(step: SelectStep)

enum SelectStep {
	CHARACTER = 0,
	STAGE = 1,
}

## 选定战场后的悬浮小窗状态：无弹窗 → 模式选择小窗 → 加班热度小窗；另含本地图技能年份池配置小窗。
enum PopupStage {
	NONE = 0,
	MODE_SELECT = 1,
	HEAT_SELECT = 2,
	ERA_SELECT = 3,
}

const _ATMOSPHERIC_BG_SHADER_PATH: String = "res://assets/shaders/atmospheric_loadout_bg.gdshader"
const CHAR_CARD_SIZE: Vector2 = Vector2(304.0, 392.0)
const CHAR_CARD_SPACING: float = 342.0
const STAGE_CARD_SIZE: Vector2 = Vector2(332.0, 384.0)
const STAGE_CARD_SPACING: float = 368.0
const DRAG_CLICK_THRESHOLD_PX: float = 12.0
const SNAP_LERP_SPEED: float = 11.5
const BRIGHTNESS_ACTIVE: float = 1.06
const BRIGHTNESS_DIMMED: float = 0.50

class _CharCardView extends RefCounted:
	var index: int = 0
	var char_id: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
	var char_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var bg_art_canvas: Control = null
	var art_rect: TextureRect = null
	var code_label: Label = null
	var title_label: Label = null
	var name_label: Label = null
	var badge_label: Label = null
	var current_brightness: float = 1.0
	var current_alpha: float = 1.0

class _StageCardView extends RefCounted:
	var index: int = 0
	var stage_id: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var stage_key: String = ""
	var unlock_cost: int = 0
	var accent: Color = Color.WHITE
	var panel: PanelContainer = null
	var art_canvas: Control = null
	var boss_portrait: TextureRect = null
	var index_label: Label = null
	var title_label: Label = null
	var boss_label: Label = null
	var gimmick_label: Label = null
	var badge_label: Label = null
	var era_badge_pill: PanelContainer = null
	var era_badge_label: Label = null
	var current_brightness: float = 1.0
	var current_alpha: float = 1.0

@onready var root_control: Control = $Root
@onready var bg_shader_rect: ColorRect = $Root/BgShaderRect
@onready var bg_canvas: Control = $Root/BgCanvas
@onready var close_button: Button = $Root/MainMargin/MainVBox/TopBar/CloseButton
@onready var title_label: Label = $Root/MainMargin/MainVBox/TopBar/TitleCenter/TitleLabel
@onready var subtitle_label: Label = $Root/MainMargin/MainVBox/TopBar/TitleCenter/SubTitleLabel
@onready var gold_pill: PanelContainer = $Root/MainMargin/MainVBox/TopBar/GoldPill
@onready var gold_label: Label = $Root/MainMargin/MainVBox/TopBar/GoldPill/GoldLabel

@onready var character_screen: VBoxContainer = $Root/MainMargin/MainVBox/StepHost/CharacterScreen
@onready var char_carousel_stage: Control = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharCarouselStage
@onready var char_carousel_canvas: Control = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharCarouselStage/CharCarouselCanvas
@onready var char_cards_layer: Control = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharCarouselStage/CharCardsLayer
@onready var char_prev_button: Button = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharCarouselStage/CharPrevButton
@onready var char_next_button: Button = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharCarouselStage/CharNextButton
@onready var focus_name_label: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/CharHeadRow/FocusNameLabel
@onready var role_label: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/CharHeadRow/RoleLabel
@onready var focus_status_label: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/CharHeadRow/FocusStatusLabel
@onready var pose_anchor: HBoxContainer = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/CharHeadRow/PoseAnchor
@onready var start_weapon_icon: TextureRect = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/WeaponRow/StartWeaponIcon
@onready var start_weapon_label: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/WeaponRow/WeaponTextCol/StartWeaponLabel
@onready var passive_label: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/WeaponRow/WeaponTextCol/PassiveLabel
@onready var stat_bars_canvas: Control = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharInfoLeft/StatBarsCanvas
@onready var char_drag_hint: Label = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharActionRight/CharDragHint
@onready var char_dots_row: HBoxContainer = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharActionRight/CharDotsRow
@onready var char_primary_button: Button = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharActionRight/CharPrimaryButton
@onready var char_sheen_canvas: Control = $Root/MainMargin/MainVBox/StepHost/CharacterScreen/CharBottomDock/CharActionRight/CharPrimaryButton/CharSheenCanvas

@onready var stage_screen: VBoxContainer = $Root/MainMargin/MainVBox/StepHost/StageScreen
@onready var stage_carousel_stage: Control = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageCarouselStage
@onready var stage_carousel_canvas: Control = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageCarouselStage/StageCarouselCanvas
@onready var stage_cards_layer: Control = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageCarouselStage/StageCardsLayer
@onready var stage_prev_button: Button = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageCarouselStage/StagePrevButton
@onready var stage_next_button: Button = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageCarouselStage/StageNextButton
@onready var mode_track: PanelContainer = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageOptionsLeft/ModeAndHeatTopRow/ModeTrack
@onready var mode_quick_button: Button = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageOptionsLeft/ModeAndHeatTopRow/ModeTrack/ModeHBox/ModeQuickButton
@onready var mode_standard_button: Button = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageOptionsLeft/ModeAndHeatTopRow/ModeTrack/ModeHBox/ModeStandardButton
@onready var heat_badge_label: Label = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageOptionsLeft/ModeAndHeatTopRow/HeatBadgeLabel
@onready var heat_chips_row: HBoxContainer = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageOptionsLeft/HeatChipsRow
@onready var stage_drag_hint: Label = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageLaunchRight/StageMetaRow/StageDragHint
@onready var stage_dots_row: HBoxContainer = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageLaunchRight/StageMetaRow/StageDotsRow
@onready var brief_hint_label: Label = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageLaunchRight/BriefHintLabel
@onready var launch_button: Button = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageLaunchRight/LaunchButton
@onready var launch_sheen_canvas: Control = $Root/MainMargin/MainVBox/StepHost/StageScreen/StageBottomDock/StageLaunchRight/LaunchButton/LaunchSheenCanvas

## 始终指向当前聚焦角色卡的立绘节点（供橘福福 4 态预览与自动化测试读取纹理）。
var focus_sprite_rect: TextureRect = null

var _is_open: bool = false
var _active_step: SelectStep = SelectStep.CHARACTER
var _popup_stage: PopupStage = PopupStage.NONE
var _phase: float = 0.0
var _preview_character: RunConfig.CharacterId = RunConfig.CharacterId.LIN_JIABAN
var _preview_stage: RunConfig.StageId = RunConfig.StageId.STAGE1_CYBER_OFFICE
var _focus_accent: Color = Color(0.46, 0.86, 0.98, 1.0)

var _char_cards: Array[_CharCardView] = []
var _stage_cards: Array[_StageCardView] = []
var _char_dots: Array[ColorRect] = []
var _stage_dots: Array[ColorRect] = []

var _char_scroll: float = 0.0
var _char_target_scroll: float = 0.0
var _stage_scroll: float = 0.0
var _stage_target_scroll: float = 0.0

var _is_dragging: bool = false
var _drag_step: SelectStep = SelectStep.CHARACTER
var _drag_total_abs_dx: float = 0.0
var _drag_velocity_x: float = 0.0
var _last_drag_msec: int = 0

var _cur_bg_deep: Color = Color(0.035, 0.043, 0.078, 1.0)
var _cur_stage_tint: Color = Color(0.16, 0.24, 0.48, 1.0)
var _cur_char_accent: Color = Color(0.46, 0.86, 0.98, 1.0)
var _target_bg_deep: Color = Color(0.035, 0.043, 0.078, 1.0)
var _target_stage_tint: Color = Color(0.16, 0.24, 0.48, 1.0)
var _target_char_accent: Color = Color(0.46, 0.86, 0.98, 1.0)

var _heat_buttons: Dictionary = {}
var _stat_rows: Array[Dictionary] = []
var _display_stat_ratios: Array[float] = [0.65, 0.80, 0.72, 0.68]
var _bg_shader_mat: ShaderMaterial = null
var _pose_preview_buttons: Array[Button] = []
var _ju_fufu_preview_pose: int = 0
var _stage_confirm_button: Button = null
var _stage_confirm_sheen: Control = null
var _stage_era_button: Button = null
var _stage_info_code_label: Label = null
var _stage_info_name_label: Label = null
var _stage_info_status_label: Label = null
var _stage_info_boss_label: Label = null
var _stage_info_gimmick_label: Label = null
var _stage_info_era_label: Label = null

var _popup_backdrop: ColorRect = null
var _mode_modal_panel: PanelContainer = null
var _mode_modal_context_label: Label = null
var _mode_duration_box: HBoxContainer = null
var _mode_duration_note_label: Label = null
var _mode_normal_button: Button = null
var _mode_weapon_pure_button: Button = null
var _mode_back_button: Button = null
var _mode_era_button: Button = null
var _mode_next_button: Button = null
var _duration_card_widgets: Dictionary = {}
var _gameplay_card_widgets: Dictionary = {}

var _heat_modal_panel: PanelContainer = null
var _heat_modal_recap_label: Label = null
var _heat_modal_list: VBoxContainer = null
var _heat_back_button: Button = null
var _heat_clear_button: Button = null
var _heat_card_widgets: Dictionary = {}
var _heat_desc_label: Label = null
var _heat_badge_pill: PanelContainer = null
var _hovered_heat_id: String = ""

var _era_modal_panel: PanelContainer = null
var _era_modal_title_label: Label = null
var _era_count_pill: PanelContainer = null
var _era_count_label: Label = null
var _era_status_hint_label: Label = null
var _era_all_button: Button = null
var _era_single_buttons: Dictionary = {}
var _era_stage_switch_buttons: Dictionary = {}
var _era_card_widgets: Dictionary = {}
var _era_preview_header_label: Label = null
var _era_preview_grid: GridContainer = null
var _era_footer_overview_label: Label = null
var _era_confirm_button: Button = null
var _era_return_to_mode: bool = false
var _era_last_warning_text: String = ""
var _step_tween: Tween = null
var _popup_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	_init_atmospheric_shader()
	_apply_static_theme()

	bg_canvas.draw.connect(_on_bg_draw)
	char_carousel_canvas.draw.connect(_on_char_carousel_bg_draw)
	stage_carousel_canvas.draw.connect(_on_stage_carousel_bg_draw)
	stat_bars_canvas.draw.connect(_on_stat_bars_draw)
	char_sheen_canvas.draw.connect(_on_sheen_draw.bind(char_sheen_canvas))
	launch_sheen_canvas.draw.connect(_on_sheen_draw.bind(launch_sheen_canvas))

	char_carousel_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_carousel_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	char_carousel_stage.gui_input.connect(_on_carousel_gui_input.bind(SelectStep.CHARACTER))
	stage_carousel_stage.gui_input.connect(_on_carousel_gui_input.bind(SelectStep.STAGE))
	char_carousel_stage.resized.connect(_layout_char_cards)
	stage_carousel_stage.resized.connect(_layout_stage_cards)

	close_button.pressed.connect(_on_top_back_pressed)
	char_prev_button.pressed.connect(_step_carousel.bind(SelectStep.CHARACTER, -1))
	char_next_button.pressed.connect(_step_carousel.bind(SelectStep.CHARACTER, 1))
	char_primary_button.pressed.connect(_on_char_primary_pressed)
	stage_prev_button.pressed.connect(_step_carousel.bind(SelectStep.STAGE, -1))
	stage_next_button.pressed.connect(_step_carousel.bind(SelectStep.STAGE, 1))
	launch_button.pressed.connect(_on_stage_primary_pressed)
	mode_quick_button.pressed.connect(_on_duration_selected.bind(RunConfig.RunDuration.MIN_3))
	mode_standard_button.pressed.connect(_on_duration_selected.bind(RunConfig.RunDuration.MIN_10))
	_build_clean_stage_dock_and_popups()

	if not SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.connect(refresh_view)

	_build_pose_preview_bar()
	_build_character_cards()
	_build_stage_cards()
	_build_heat_chips()

	_preview_character = RunConfig.selected_character
	_preview_stage = RunConfig.selected_stage
	_char_scroll = float(_find_char_index(_preview_character))
	_char_target_scroll = _char_scroll
	_stage_scroll = float(_find_stage_index(_preview_stage))
	_stage_target_scroll = _stage_scroll
	_apply_step_visibility(false)
	refresh_view()
	_snap_atmosphere_colors()

func _exit_tree() -> void:
	if _step_tween != null and _step_tween.is_valid():
		_step_tween.kill()
		_step_tween = null
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
		_popup_tween = null
	if SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.disconnect(refresh_view)

func _process(delta: float) -> void:
	if not _is_open:
		return
	_phase += delta

	# 1. 柔和呼吸色温过渡
	var lerp_w: float = clampf(delta * 4.5, 0.0, 1.0)
	_cur_bg_deep = _cur_bg_deep.lerp(_target_bg_deep, lerp_w)
	_cur_stage_tint = _cur_stage_tint.lerp(_target_stage_tint, lerp_w)
	_cur_char_accent = _cur_char_accent.lerp(_target_char_accent, lerp_w)
	_push_shader_uniforms()

	# 2. 弹簧惯性平滑吸附（非拖动时向目标格丝滑靠拢）
	var snap_w: float = clampf(delta * SNAP_LERP_SPEED, 0.0, 1.0)
	if not (_is_dragging and _drag_step == SelectStep.CHARACTER):
		var prev_c: float = _char_scroll
		_char_scroll = lerpf(_char_scroll, _char_target_scroll, snap_w)
		if absf(_char_scroll - _char_target_scroll) < 0.0008:
			_char_scroll = _char_target_scroll
		if absf(_char_scroll - prev_c) > 0.0001:
			_layout_char_cards()
	if not (_is_dragging and _drag_step == SelectStep.STAGE):
		var prev_s: float = _stage_scroll
		_stage_scroll = lerpf(_stage_scroll, _stage_target_scroll, snap_w)
		if absf(_stage_scroll - _stage_target_scroll) < 0.0008:
			_stage_scroll = _stage_target_scroll
		if absf(_stage_scroll - prev_s) > 0.0001:
			_layout_stage_cards()

	# 3. 角色属性细条过渡
	var bars_dirty: bool = false
	for i: int in range(mini(_stat_rows.size(), _display_stat_ratios.size())):
		var target_r: float = clampf(float(_stat_rows[i].get("ratio", 0.5)), 0.05, 1.0)
		var next_r: float = lerpf(_display_stat_ratios[i], target_r, clampf(delta * 10.0, 0.0, 1.0))
		if absf(next_r - _display_stat_ratios[i]) > 0.001:
			_display_stat_ratios[i] = next_r
			bars_dirty = true
	if bars_dirty and stat_bars_canvas != null:
		stat_bars_canvas.queue_redraw()

	# 4. 当前步的轻度呼吸动画重绘 + 聚焦主角立绘轻柔浮空呼吸动画
	if _active_step == SelectStep.CHARACTER:
		char_carousel_canvas.queue_redraw()
		char_sheen_canvas.queue_redraw()
		for cv: _CharCardView in _char_cards:
			if cv.panel.visible and cv.bg_art_canvas != null:
				cv.bg_art_canvas.queue_redraw()
		if focus_sprite_rect != null and is_instance_valid(focus_sprite_rect):
			var breath_y: float = sin(_phase * 2.4) * 5.0
			focus_sprite_rect.position.y = breath_y
	else:
		stage_carousel_canvas.queue_redraw()
		if _stage_confirm_sheen != null:
			_stage_confirm_sheen.queue_redraw()
		launch_sheen_canvas.queue_redraw()
		for sv: _StageCardView in _stage_cards:
			if sv.panel.visible and sv.art_canvas != null:
				sv.art_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if _popup_stage == PopupStage.MODE_SELECT:
				match k.physical_keycode:
					KEY_ESCAPE:
						close_popups()
						get_viewport().set_input_as_handled()
					KEY_ENTER, KEY_KP_ENTER:
						open_heat_popup()
						get_viewport().set_input_as_handled()
				return
			if _popup_stage == PopupStage.HEAT_SELECT:
				match k.physical_keycode:
					KEY_ESCAPE:
						open_mode_popup()
						get_viewport().set_input_as_handled()
					KEY_ENTER, KEY_KP_ENTER:
						_on_stage_primary_pressed()
						get_viewport().set_input_as_handled()
				return
			if _popup_stage == PopupStage.ERA_SELECT:
				match k.physical_keycode:
					KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
						close_era_popup()
						get_viewport().set_input_as_handled()
				return
			match k.physical_keycode:
				KEY_ESCAPE:
					_on_top_back_pressed()
					get_viewport().set_input_as_handled()
				KEY_LEFT, KEY_A:
					_step_carousel(_active_step, -1)
					get_viewport().set_input_as_handled()
				KEY_RIGHT, KEY_D:
					_step_carousel(_active_step, 1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER:
					if _active_step == SelectStep.CHARACTER:
						_on_char_primary_pressed()
					else:
						_on_stage_confirm_pressed()
					get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func get_bg_shader_material() -> ShaderMaterial:
	return _bg_shader_mat

func get_active_step() -> SelectStep:
	return _active_step

## 打开出击流程（默认进入独立的「选择角色」界面）。
func show_loadout(initial_step: SelectStep = SelectStep.CHARACTER) -> void:
	_is_open = true
	_is_dragging = false
	_ensure_valid_selection()
	_preview_character = RunConfig.selected_character
	_preview_stage = RunConfig.selected_stage
	_char_scroll = float(_find_char_index(_preview_character))
	_char_target_scroll = _char_scroll
	_stage_scroll = float(_find_stage_index(_preview_stage))
	_stage_target_scroll = _stage_scroll
	_active_step = initial_step
	_set_popup_stage(PopupStage.NONE, false)
	_apply_step_visibility(false)
	refresh_view()
	_snap_atmosphere_colors()
	root_control.visible = true
	_layout_char_cards()
	_layout_stage_cards()
	bg_canvas.queue_redraw()
	if _active_step == SelectStep.CHARACTER:
		char_primary_button.grab_focus()
	elif _stage_confirm_button != null:
		_stage_confirm_button.grab_focus()

## 在「选择角色」与「选择地图」两个独立界面间平滑切换。
func show_step(step: SelectStep) -> void:
	_is_dragging = false
	_set_popup_stage(PopupStage.NONE, false)
	_active_step = step
	_apply_step_visibility(true)
	refresh_view()
	_layout_char_cards()
	_layout_stage_cards()
	step_changed.emit(_active_step)
	if _is_open:
		if _active_step == SelectStep.CHARACTER:
			char_primary_button.grab_focus()
		elif _stage_confirm_button != null:
			_stage_confirm_button.grab_focus()

func hide_loadout() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_set_popup_stage(PopupStage.NONE, false)
	_is_open = false
	_is_dragging = false
	root_control.visible = false
	closed.emit()

func get_popup_stage() -> PopupStage:
	return _popup_stage

## 弹出第一步小窗：选择对局时长（3分钟/10分钟）与玩法模式（普通/纯粹武器/BOSS模式）。
func open_mode_popup() -> void:
	_set_popup_stage(PopupStage.MODE_SELECT, true)
	refresh_view()
	if _mode_next_button != null:
		_mode_next_button.grab_focus()

## 弹出第二步小窗：自由勾选加班热度词缀并开始出击。
func open_heat_popup() -> void:
	_set_popup_stage(PopupStage.HEAT_SELECT, true)
	refresh_view()
	if launch_button != null:
		launch_button.grab_focus()

## 关闭小窗返回干净的地图选择界面。
func close_popups() -> void:
	_era_return_to_mode = false
	_era_last_warning_text = ""
	_set_popup_stage(PopupStage.NONE, false)
	refresh_view()
	if _is_open and _active_step == SelectStep.STAGE and _stage_confirm_button != null:
		_stage_confirm_button.grab_focus()

## 打开当前聚焦地图的独立「技能年份池」配置小窗。
func open_era_popup() -> void:
	_era_return_to_mode = (_popup_stage == PopupStage.MODE_SELECT)
	_era_last_warning_text = ""
	_set_popup_stage(PopupStage.ERA_SELECT, true)
	refresh_view()
	if _era_confirm_button != null:
		_era_confirm_button.grab_focus()

## 关闭「技能年份池」配置小窗（若从模式弹窗进入则退回模式弹窗，否则退回选图界面）。
func close_era_popup() -> void:
	var back_to_mode: bool = _era_return_to_mode
	_era_return_to_mode = false
	_era_last_warning_text = ""
	if back_to_mode:
		open_mode_popup()
	else:
		close_popups()

func is_era_popup_open() -> bool:
	return _popup_stage == PopupStage.ERA_SELECT

## 返回指定地图（默认当前聚焦地图）卡片上的技能年份池徽章文案。
func get_stage_era_badge_text(stage_id: int = -1) -> String:
	var target_sid: RunConfig.StageId = _preview_stage if stage_id < 0 else (stage_id as RunConfig.StageId)
	for sv: _StageCardView in _stage_cards:
		if sv.stage_id == target_sid and sv.era_badge_label != null:
			return sv.era_badge_label.text
	return ""

func get_stage_era_button() -> Button:
	return _stage_era_button

func get_era_all_button() -> Button:
	return _era_all_button

func get_era_toggle_button(era_id: StringName) -> Button:
	if _era_card_widgets.has(era_id):
		var info: Dictionary = _era_card_widgets[era_id] as Dictionary
		return info.get("btn", null) as Button
	return null

func get_era_preview_card_count() -> int:
	return _era_preview_grid.get_child_count() if _era_preview_grid != null else 0

## 切换当前聚焦地图的指定年份开关并立即持久化至 SaveManager。
func toggle_preview_stage_era(era_id: StringName) -> bool:
	var was_enabled: bool = RunConfig.is_era_enabled_for_stage(_preview_stage, era_id)
	var after_enabled: bool = RunConfig.toggle_stage_era(_preview_stage, era_id)
	if was_enabled and after_enabled:
		_era_last_warning_text = "⚠ 每张地图至少保留 1 个热梗年份，无法全部关闭！"
	else:
		_era_last_warning_text = ""
	SaveManager.set_stage_skill_eras(_preview_stage, RunConfig.get_stage_selected_eras(_preview_stage), true)
	refresh_view()
	return after_enabled

## 为当前聚焦地图一键设置为单一热梗年份并立即持久化。
func select_single_preview_stage_era(era_id: StringName) -> void:
	if not RunConfig.is_valid_meme_era(era_id):
		return
	_era_last_warning_text = ""
	var single: Array[StringName] = [era_id]
	SaveManager.set_stage_skill_eras(_preview_stage, single, true)
	refresh_view()

## 将当前聚焦地图恢复为“全年份开启”并立即持久化。
func reset_preview_stage_eras() -> void:
	_era_last_warning_text = ""
	var empty_eras: Array[StringName] = []
	SaveManager.set_stage_skill_eras(_preview_stage, empty_eras, true)
	refresh_view()

func _set_popup_stage(stage: PopupStage, animate: bool) -> void:
	_popup_stage = stage
	if _popup_backdrop == null:
		return
	var show_any: bool = (stage != PopupStage.NONE)
	_popup_backdrop.visible = show_any
	if _mode_modal_panel != null:
		_mode_modal_panel.visible = (stage == PopupStage.MODE_SELECT)
	if _heat_modal_panel != null:
		_heat_modal_panel.visible = (stage == PopupStage.HEAT_SELECT)
	if _era_modal_panel != null:
		_era_modal_panel.visible = (stage == PopupStage.ERA_SELECT)
	if animate and show_any and is_inside_tree():
		var active_panel: PanelContainer = null
		if stage == PopupStage.MODE_SELECT:
			active_panel = _mode_modal_panel
		elif stage == PopupStage.HEAT_SELECT:
			active_panel = _heat_modal_panel
		elif stage == PopupStage.ERA_SELECT:
			active_panel = _era_modal_panel
		if active_panel != null:
			if _popup_tween != null and _popup_tween.is_valid():
				_popup_tween.kill()
			active_panel.pivot_offset = active_panel.custom_minimum_size * 0.5
			active_panel.scale = Vector2(0.94, 0.94)
			active_panel.modulate.a = 0.0
			_popup_tween = create_tween()
			_popup_tween.set_parallel(true)
			_popup_tween.tween_property(active_panel, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_popup_tween.tween_property(active_panel, ^"modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func get_character_card_count() -> int:
	return _char_cards.size()

func get_stage_card_count() -> int:
	return _stage_cards.size()

## 返回当前「选择角色」界面屏幕上实际可见的卡片数（静止时严格为 3 张，多出角色需拖动浮现）。
func get_visible_character_card_count() -> int:
	var cnt: int = 0
	for cv: _CharCardView in _char_cards:
		if cv.panel != null and cv.panel.visible and cv.current_alpha > 0.05:
			cnt += 1
	return cnt

## 返回当前「选择地图」界面屏幕上实际可见的卡片数（最多 3 张）。
func get_visible_stage_card_count() -> int:
	var cnt: int = 0
	for sv: _StageCardView in _stage_cards:
		if sv.panel != null and sv.panel.visible and sv.current_alpha > 0.05:
			cnt += 1
	return cnt

## 返回指定索引角色卡的当前亮度系数（居中选中约 1.06，未选中约 0.42）。
func get_character_card_brightness(index: int) -> float:
	if index < 0 or index >= _char_cards.size():
		return 0.0
	return _char_cards[index].current_brightness

## 返回指定索引地图卡的当前亮度系数（居中选中约 1.06，未选中约 0.42）。
func get_stage_card_brightness(index: int) -> float:
	if index < 0 or index >= _stage_cards.size():
		return 0.0
	return _stage_cards[index].current_brightness

func get_heat_chip_count() -> int:
	return _heat_buttons.size()

func get_heat_badge_text() -> String:
	return heat_badge_label.text if heat_badge_label != null else ""

func get_preview_character() -> RunConfig.CharacterId:
	return _preview_character

func get_preview_stage() -> RunConfig.StageId:
	return _preview_stage

## 聚焦并立即对齐到指定角色（已解锁则同步选为出战角色）。
func focus_character(cid: RunConfig.CharacterId, instant: bool = true) -> void:
	if _preview_character != cid:
		_ju_fufu_preview_pose = 0
	_preview_character = cid
	var idx: int = _find_char_index(cid)
	var n: int = maxi(_char_cards.size(), 1)
	if instant:
		_char_scroll = float(idx)
		_char_target_scroll = float(idx)
	else:
		var delta_idx: float = _signed_wrap(float(idx) - _char_scroll, float(n))
		_char_target_scroll = _char_scroll + delta_idx
	var ckey: String = RunConfig.get_character_key(cid)
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = cid
	refresh_view()
	_layout_char_cards()

## 聚焦并对齐到指定地图（已解锁则同步选为目标战场）。
func focus_stage(sid: RunConfig.StageId, instant: bool = true) -> void:
	_preview_stage = sid
	var idx: int = _find_stage_index(sid)
	var n: int = maxi(_stage_cards.size(), 1)
	if instant:
		_stage_scroll = float(idx)
		_stage_target_scroll = float(idx)
	else:
		var delta_idx: float = _signed_wrap(float(idx) - _stage_scroll, float(n))
		_stage_target_scroll = _stage_scroll + delta_idx
	var skey: String = RunConfig.get_stage_key(sid)
	if SaveManager.is_stage_unlocked(skey):
		RunConfig.selected_stage = sid
	refresh_view()
	_layout_stage_cards()

## 模拟或执行一次水平像素拖动（左拖 delta_px < 0 拉入右侧卡片，右拖 delta_px > 0 拉入左侧卡片）。
func drag_carousel_by(delta_px: float, step_override: int = -1) -> void:
	var step: SelectStep = _active_step if step_override < 0 else (step_override as SelectStep)
	if step == SelectStep.CHARACTER:
		_char_scroll -= delta_px / CHAR_CARD_SPACING
		_char_target_scroll = _char_scroll
		_sync_preview_from_char_scroll(false)
		_layout_char_cards()
	else:
		_stage_scroll -= delta_px / STAGE_CARD_SPACING
		if _stage_cards.size() <= 2:
			_stage_scroll = clampf(_stage_scroll, -0.35, float(maxi(_stage_cards.size() - 1, 0)) + 0.35)
		_stage_target_scroll = _stage_scroll
		_sync_preview_from_stage_scroll(false)
		_layout_stage_cards()

## 结束拖动并根据滑动速度自动吸附至最近卡片（instant_snap=true 用于确定性单元测试立即落位）。
func finish_carousel_drag(velocity_px_per_sec: float = 0.0, instant_snap: bool = false, step_override: int = -1) -> void:
	var step: SelectStep = _active_step if step_override < 0 else (step_override as SelectStep)
	var vel_shift: float = clampf(-velocity_px_per_sec / 980.0, -0.46, 0.46)
	if step == SelectStep.CHARACTER:
		_char_target_scroll = roundf(_char_scroll + vel_shift)
		if instant_snap:
			_char_scroll = _char_target_scroll
		_sync_preview_from_char_scroll(true)
		_layout_char_cards()
	else:
		_stage_target_scroll = roundf(_stage_scroll + vel_shift)
		if _stage_cards.size() <= 2:
			_stage_target_scroll = clampf(_stage_target_scroll, 0.0, float(maxi(_stage_cards.size() - 1, 0)))
		if instant_snap:
			_stage_scroll = _stage_target_scroll
		_sync_preview_from_stage_scroll(true)
		_layout_stage_cards()

## 切换当前聚焦主角的展台 4 态立绘预览（0=待机 / 1=奔跑 / 2=冲刺 / 3=奥义爆发；全 4 名角色均支持）。
func set_character_preview_pose(pose_index: int) -> void:
	_ju_fufu_preview_pose = clampi(pose_index, 0, 3)
	_refresh_character_panel()

## 切换橘福福展台姿态预览（保留既有公共方法名以兼容旧测试，同步支持全 4 名角色 4 态预览）。
func set_ju_fufu_preview_pose(pose_index: int) -> void:
	set_character_preview_pose(pose_index)

func get_ju_fufu_preview_pose() -> int:
	return _ju_fufu_preview_pose

func get_pose_preview_button_count() -> int:
	return _pose_preview_buttons.size()

## 选中对局节奏模式（极速 3 分钟 / 标准 10 分钟 / 纯粹武器流），供 UI 与自动化测试共用。
func select_mode(mode: RunConfig.StageMode) -> void:
	_on_mode_selected(mode)

func select_duration(dur: RunConfig.RunDuration) -> void:
	_on_duration_selected(dur)

func select_gameplay_mode(gmode: RunConfig.GameplayMode) -> void:
	_on_gameplay_mode_selected(gmode)

func get_stage_confirm_button() -> Button:
	return _stage_confirm_button

func get_mode_next_button() -> Button:
	return _mode_next_button

func get_normal_mode_button() -> Button:
	return _mode_normal_button

func get_weapon_pure_mode_button() -> Button:
	return _mode_weapon_pure_button

func get_heat_desc_text() -> String:
	return _heat_desc_label.text if _heat_desc_label != null else ""

func refresh_view() -> void:
	if gold_label == null:
		return
	gold_label.text = "%d G" % SaveManager.total_gold
	_update_target_atmosphere()
	_refresh_header_text()
	_refresh_character_panel()
	_refresh_stage_panel()
	_refresh_mode_segments()
	_refresh_heat_chips()
	_refresh_era_modal()
	_refresh_brief_summary()
	_layout_char_cards()
	_layout_stage_cards()
	if bg_canvas != null:
		bg_canvas.queue_redraw()

func _apply_step_visibility(animate: bool) -> void:
	var is_char: bool = _active_step == SelectStep.CHARACTER
	character_screen.visible = is_char
	stage_screen.visible = not is_char
	_refresh_header_text()
	if animate and is_inside_tree():
		if _step_tween != null and _step_tween.is_valid():
			_step_tween.kill()
		var active_box: Control = character_screen if is_char else stage_screen
		active_box.modulate.a = 0.0
		_step_tween = create_tween()
		_step_tween.tween_property(active_box, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _refresh_header_text() -> void:
	if _active_step == SelectStep.CHARACTER:
		close_button.text = "←  返回"
		title_label.text = "选 择 干 员"
		subtitle_label.text = "STEP 01 / 02  ·  DRAG TO SELECT OPERATOR"
	else:
		close_button.text = "←  返回选人"
		title_label.text = "选 择 战 场"
		subtitle_label.text = "STEP 02 / 02  ·  DRAG TO SELECT SECTOR"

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
	var mood_stage: RunConfig.StageId = _preview_stage if _active_step == SelectStep.STAGE else RunConfig.selected_stage
	match mood_stage:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			_target_bg_deep = Color(0.024, 0.054, 0.094, 1.0)
			_target_stage_tint = Color(0.10, 0.44, 0.58, 1.0)
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			_target_bg_deep = Color(0.088, 0.024, 0.032, 1.0)
			_target_stage_tint = Color(0.56, 0.14, 0.12, 1.0)
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			_target_bg_deep = Color(0.030, 0.066, 0.048, 1.0)
			_target_stage_tint = Color(0.18, 0.48, 0.28, 1.0)
		_:
			_target_bg_deep = Color(0.036, 0.042, 0.082, 1.0)
			_target_stage_tint = Color(0.20, 0.24, 0.50, 1.0)

	if _active_step == SelectStep.STAGE:
		_target_char_accent = _stage_palette_accent(_preview_stage)
	else:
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

func _make_glass_style(bg: Color, border: Color, border_w: int = 1, radius: int = 12, pad_x: float = 16.0, pad_y: float = 10.0) -> StyleBoxFlat:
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
	var bg_n: Color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.54) if active else Color(1.0, 1.0, 1.0, 0.045)
	var bd_n: Color = Color(accent.r, accent.g, accent.b, 0.80) if active else Color(1.0, 1.0, 1.0, 0.12)
	var normal: StyleBoxFlat = _make_glass_style(bg_n, bd_n, 1, radius, 14.0, 7.0)
	var hover: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.64) if active else Color(1.0, 1.0, 1.0, 0.10),
		Color(accent.r, accent.g, accent.b, 0.90),
		1,
		radius,
		14.0,
		7.0
	)
	var pressed: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.18, 0.72),
		Color(accent.r, accent.g, accent.b, 0.95),
		1,
		radius,
		14.0,
		7.0
	)
	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.98) if active else Color(0.82, 0.87, 0.95, 0.88))
	btn.add_theme_color_override(&"font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override(&"font_focus_color", Color(1.0, 1.0, 1.0, 1.0))

func _apply_primary_cta_style(btn: Button, accent: Color, enabled_bright: bool = true) -> void:
	if btn == null:
		return
	if not enabled_bright:
		_apply_minimal_ghost_button(btn, Color(0.60, 0.64, 0.72, 1.0), false, 12)
		return
	var fill: Color = accent.lerp(Color(0.98, 0.99, 1.0, 1.0), 0.18)
	var normal: StyleBoxFlat = _make_glass_style(
		Color(fill.r, fill.g, fill.b, 0.94),
		Color(1.0, 1.0, 1.0, 0.45),
		1,
		12,
		22.0,
		12.0
	)
	normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
	normal.shadow_size = 18
	normal.shadow_offset = Vector2(0.0, 4.0)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(minf(fill.r + 0.07, 1.0), minf(fill.g + 0.07, 1.0), minf(fill.b + 0.07, 1.0), 0.98)
	hover.shadow_size = 24
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(fill.r * 0.84, fill.g * 0.84, fill.b * 0.84, 0.96)
	pressed.shadow_size = 8
	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_color_override(&"font_color", Color(0.03, 0.05, 0.09, 0.98))
	btn.add_theme_color_override(&"font_hover_color", Color(0.02, 0.04, 0.08, 1.0))
	btn.add_theme_color_override(&"font_pressed_color", Color(0.02, 0.04, 0.08, 1.0))
	btn.add_theme_color_override(&"font_focus_color", Color(0.02, 0.04, 0.08, 1.0))

func _apply_static_theme() -> void:
	_apply_minimal_ghost_button(close_button, Color(0.74, 0.84, 0.96, 1.0), false, 10)
	_apply_minimal_ghost_button(char_prev_button, Color(0.84, 0.90, 0.98, 1.0), false, 24)
	_apply_minimal_ghost_button(char_next_button, Color(0.84, 0.90, 0.98, 1.0), false, 24)
	_apply_minimal_ghost_button(stage_prev_button, Color(0.84, 0.90, 0.98, 1.0), false, 24)
	_apply_minimal_ghost_button(stage_next_button, Color(0.84, 0.90, 0.98, 1.0), false, 24)
	_apply_primary_cta_style(char_primary_button, _focus_accent, true)
	_apply_primary_cta_style(launch_button, _focus_accent, true)
	gold_pill.add_theme_stylebox_override(&"panel", _make_glass_style(Color(1.0, 1.0, 1.0, 0.04), Color(0.98, 0.86, 0.50, 0.28), 1, 18, 18.0, 7.0))

func _make_modal_shell_style(top_accent: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.062, 0.128, 0.96)
	sb.border_color = top_accent
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.border_width_top = 4
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 30.0
	sb.content_margin_right = 30.0
	sb.content_margin_top = 24.0
	sb.content_margin_bottom = 24.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	sb.shadow_size = 34
	sb.shadow_offset = Vector2(0.0, 12.0)
	return sb

func _build_clean_stage_dock_and_popups() -> void:
	# 1. 清空并替换为简洁大气的战场底部简报区（彻底移除左下角拥挤的模式与热度条）
	var top_row_old: Node = mode_track.get_parent()
	var options_left: VBoxContainer = top_row_old.get_parent() as VBoxContainer if top_row_old != null else null
	if top_row_old is Control:
		(top_row_old as Control).visible = false
	if heat_chips_row != null:
		heat_chips_row.visible = false

	if options_left != null:
		options_left.size_flags_stretch_ratio = 5.6
		options_left.alignment = BoxContainer.ALIGNMENT_END
		options_left.add_theme_constant_override(&"separation", 6)

		var head_r: HBoxContainer = HBoxContainer.new()
		head_r.name = "CleanStageHeadRow"
		head_r.add_theme_constant_override(&"separation", 12)
		options_left.add_child(head_r)

		_stage_info_code_label = Label.new()
		_stage_info_code_label.add_theme_font_size_override(&"font_size", 13)
		_stage_info_code_label.add_theme_color_override(&"font_color", Color(0.68, 0.64, 0.98, 0.95))
		head_r.add_child(_stage_info_code_label)

		_stage_info_name_label = Label.new()
		_stage_info_name_label.add_theme_font_size_override(&"font_size", 28)
		_stage_info_name_label.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.99))
		head_r.add_child(_stage_info_name_label)

		_stage_info_status_label = Label.new()
		_stage_info_status_label.add_theme_font_size_override(&"font_size", 14)
		head_r.add_child(_stage_info_status_label)

		_stage_info_boss_label = Label.new()
		_stage_info_boss_label.add_theme_font_size_override(&"font_size", 15)
		_stage_info_boss_label.add_theme_color_override(&"font_color", Color(1.0, 0.84, 0.44, 0.96))
		options_left.add_child(_stage_info_boss_label)

		_stage_info_gimmick_label = Label.new()
		_stage_info_gimmick_label.clip_text = true
		_stage_info_gimmick_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_stage_info_gimmick_label.add_theme_font_size_override(&"font_size", 13)
		_stage_info_gimmick_label.add_theme_color_override(&"font_color", Color(0.76, 0.84, 0.94, 0.84))
		options_left.add_child(_stage_info_gimmick_label)

		_stage_info_era_label = Label.new()
		_stage_info_era_label.name = "StageInfoEraLabel"
		_stage_info_era_label.clip_text = true
		_stage_info_era_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_stage_info_era_label.add_theme_font_size_override(&"font_size", 13)
		_stage_info_era_label.add_theme_color_override(&"font_color", Color(0.46, 0.92, 1.0, 0.94))
		options_left.add_child(_stage_info_era_label)

	# 2. 在战场界面右下角放入「🗓 本地图技能年份池」与「选定战场 · 选择模式 →」双操作按钮
	var launch_right: VBoxContainer = launch_button.get_parent() as VBoxContainer
	if launch_right != null:
		launch_right.size_flags_stretch_ratio = 4.4
		var action_row: HBoxContainer = HBoxContainer.new()
		action_row.name = "StageActionButtonsRow"
		action_row.alignment = BoxContainer.ALIGNMENT_END
		action_row.add_theme_constant_override(&"separation", 12)
		launch_right.add_child(action_row)

		_stage_era_button = Button.new()
		_stage_era_button.name = "StageEraPoolButton"
		_stage_era_button.custom_minimum_size = Vector2(218.0, 66.0)
		_stage_era_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		_stage_era_button.add_theme_font_size_override(&"font_size", 16)
		_stage_era_button.text = "🗓 本地图技能年份池"
		_stage_era_button.tooltip_text = "为当前地图独立配置可刷出的热梗年份技能池"
		_stage_era_button.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
			open_era_popup()
		)
		_apply_minimal_ghost_button(_stage_era_button, Color(0.36, 0.88, 1.0, 1.0), false, 12)
		action_row.add_child(_stage_era_button)

		_stage_confirm_button = Button.new()
		_stage_confirm_button.name = "StageConfirmButton"
		_stage_confirm_button.custom_minimum_size = Vector2(296.0, 66.0)
		_stage_confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		_stage_confirm_button.add_theme_font_size_override(&"font_size", 19)
		_stage_confirm_button.text = "选定战场 · 选择模式  →"
		_stage_confirm_button.pressed.connect(_on_stage_confirm_pressed)
		action_row.add_child(_stage_confirm_button)

		_stage_confirm_sheen = Control.new()
		_stage_confirm_sheen.name = "StageConfirmSheen"
		_stage_confirm_sheen.clip_contents = true
		_stage_confirm_sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_stage_confirm_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage_confirm_sheen.draw.connect(_on_sheen_draw.bind(_stage_confirm_sheen))
		_stage_confirm_button.add_child(_stage_confirm_sheen)

	# 3. 搭建居中半透明遮罩层，承载悬浮小窗（模式选择 / 加班热度 / 本地图技能年份池）
	_popup_backdrop = ColorRect.new()
	_popup_backdrop.name = "PopupBackdrop"
	_popup_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_backdrop.color = Color(0.02, 0.03, 0.07, 0.78)
	_popup_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup_backdrop.z_index = 100
	_popup_backdrop.visible = false
	root_control.add_child(_popup_backdrop)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.name = "PopupCenterContainer"
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_popup_backdrop.add_child(center_box)

	_build_mode_select_modal(center_box)
	_build_heat_select_modal(center_box)
	_build_era_select_modal(center_box)

func _build_mode_select_modal(parent_center: CenterContainer) -> void:
	_mode_modal_panel = PanelContainer.new()
	_mode_modal_panel.name = "ModeSelectModal"
	_mode_modal_panel.custom_minimum_size = Vector2(920.0, 0.0)
	_mode_modal_panel.add_theme_stylebox_override(&"panel", _make_modal_shell_style(Color(0.28, 0.88, 1.0, 0.94)))
	_mode_modal_panel.visible = false
	parent_center.add_child(_mode_modal_panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override(&"separation", 20)
	_mode_modal_panel.add_child(root_vb)

	# 顶栏：小窗步骤标识 + 标题 + 干员/战场胶囊
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 14)
	root_vb.add_child(head_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override(&"separation", 3)
	head_row.add_child(title_col)

	var step_tag: Label = Label.new()
	step_tag.text = "POPUP 01 / 02  ·  OPERATION CONFIG"
	step_tag.add_theme_font_size_override(&"font_size", 12)
	step_tag.add_theme_color_override(&"font_color", Color(0.38, 0.90, 1.0, 0.92))
	title_col.add_child(step_tag)

	var main_t: Label = Label.new()
	main_t.text = "选择作战模式"
	main_t.add_theme_font_size_override(&"font_size", 28)
	main_t.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
	title_col.add_child(main_t)

	var ctx_pill: PanelContainer = PanelContainer.new()
	ctx_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctx_pill.add_theme_stylebox_override(&"panel", _make_glass_style(Color(0.09, 0.13, 0.24, 0.94), Color(0.42, 0.62, 0.92, 0.65), 1, 16, 16.0, 7.0))
	head_row.add_child(ctx_pill)

	_mode_modal_context_label = Label.new()
	_mode_modal_context_label.add_theme_font_size_override(&"font_size", 14)
	_mode_modal_context_label.add_theme_color_override(&"font_color", Color(0.92, 0.96, 1.0, 0.96))
	ctx_pill.add_child(_mode_modal_context_label)

	# 分割细线
	var sep1: ColorRect = ColorRect.new()
	sep1.custom_minimum_size = Vector2(0.0, 1.0)
	sep1.color = Color(0.45, 0.62, 0.92, 0.22)
	root_vb.add_child(sep1)

	# 选项一：对局时长（3 分钟 / 10 分钟）
	var dur_sec_vb: VBoxContainer = VBoxContainer.new()
	dur_sec_vb.add_theme_constant_override(&"separation", 10)
	root_vb.add_child(dur_sec_vb)

	var dur_head: HBoxContainer = HBoxContainer.new()
	dur_sec_vb.add_child(dur_head)

	var dur_title: Label = Label.new()
	dur_title.text = "⏱  选项一 · 对局时长  //  RUN DURATION"
	dur_title.add_theme_font_size_override(&"font_size", 15)
	dur_title.add_theme_color_override(&"font_color", Color(0.56, 0.90, 1.0, 0.98))
	dur_head.add_child(dur_title)

	_mode_duration_note_label = Label.new()
	_mode_duration_note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_duration_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mode_duration_note_label.add_theme_font_size_override(&"font_size", 13)
	_mode_duration_note_label.add_theme_color_override(&"font_color", Color(0.76, 0.84, 0.96, 0.85))
	dur_head.add_child(_mode_duration_note_label)

	_mode_duration_box = HBoxContainer.new()
	_mode_duration_box.add_theme_constant_override(&"separation", 14)
	dur_sec_vb.add_child(_mode_duration_box)

	if mode_quick_button != null and mode_quick_button.get_parent() != null:
		mode_quick_button.reparent(_mode_duration_box, false)
	if mode_standard_button != null and mode_standard_button.get_parent() != null:
		mode_standard_button.reparent(_mode_duration_box, false)
	_decorate_duration_card(mode_quick_button, RunConfig.RunDuration.MIN_3, "⚡ 3 分钟极速", "03:00 爽快冲刺 · 迅速发育迎战终局 Boss", Color(0.24, 0.92, 1.0, 1.0))
	_decorate_duration_card(mode_standard_button, RunConfig.RunDuration.MIN_10, "🔥 10 分钟标准", "10:00 深度构筑 · 满编超进化与多轮黑市事件", Color(0.74, 0.50, 1.0, 1.0))

	# 选项二：玩法模式（普通模式 / 纯粹武器模式）
	var gm_sec_vb: VBoxContainer = VBoxContainer.new()
	gm_sec_vb.add_theme_constant_override(&"separation", 10)
	root_vb.add_child(gm_sec_vb)

	var gm_title: Label = Label.new()
	gm_title.text = "⚔  选项二 · 玩法模式  //  GAMEPLAY MODE"
	gm_title.add_theme_font_size_override(&"font_size", 15)
	gm_title.add_theme_color_override(&"font_color", Color(0.34, 0.96, 0.70, 0.98))
	gm_sec_vb.add_child(gm_title)

	var gm_hbox: HBoxContainer = HBoxContainer.new()
	gm_hbox.add_theme_constant_override(&"separation", 14)
	gm_sec_vb.add_child(gm_hbox)

	_mode_normal_button = Button.new()
	_mode_normal_button.name = "ModeNormalButton"
	_mode_normal_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_normal_button.pressed.connect(_on_gameplay_mode_selected.bind(RunConfig.GameplayMode.NORMAL))
	gm_hbox.add_child(_mode_normal_button)

	_mode_weapon_pure_button = Button.new()
	_mode_weapon_pure_button.name = "ModeWeaponPureButton"
	_mode_weapon_pure_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_weapon_pure_button.pressed.connect(_on_gameplay_mode_selected.bind(RunConfig.GameplayMode.WEAPON_PURE))
	gm_hbox.add_child(_mode_weapon_pure_button)

	_decorate_gameplay_card(
		_mode_normal_button,
		RunConfig.GameplayMode.NORMAL,
		"🎯 普通模式",
		"经典全卡池",
		"武器、热梗绝技与遗物自由搭配，体验完整梗王肉鸽爽感。",
		Color(0.32, 0.84, 1.0, 1.0)
	)
	_decorate_gameplay_card(
		_mode_weapon_pure_button,
		RunConfig.GameplayMode.WEAPON_PURE,
		"⚔ 纯粹武器模式",
		"武器被动 · 高率 R21",
		"主打武器升阶与被动强化（绝技限 1 槽），每抽保底 ≥2 武器且 R21 最多 3 抽必出！",
		Color(0.24, 0.96, 0.62, 1.0)
	)

	# 底部操作栏：返回选图 + 下一步 · 加班热度
	var footer_r: HBoxContainer = HBoxContainer.new()
	footer_r.add_theme_constant_override(&"separation", 16)
	root_vb.add_child(footer_r)

	_mode_back_button = Button.new()
	_mode_back_button.name = "ModeBackButton"
	_mode_back_button.custom_minimum_size = Vector2(150.0, 54.0)
	_mode_back_button.add_theme_font_size_override(&"font_size", 15)
	_mode_back_button.text = "←  返回选图"
	_mode_back_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		close_popups()
	)
	_apply_minimal_ghost_button(_mode_back_button, Color(0.74, 0.84, 0.96, 1.0), false, 12)
	footer_r.add_child(_mode_back_button)

	_mode_era_button = Button.new()
	_mode_era_button.name = "ModeEraPoolButton"
	_mode_era_button.custom_minimum_size = Vector2(236.0, 54.0)
	_mode_era_button.add_theme_font_size_override(&"font_size", 14)
	_mode_era_button.text = "🗓 技能年份池 · 全年份"
	_mode_era_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		open_era_popup()
	)
	_apply_minimal_ghost_button(_mode_era_button, Color(0.36, 0.88, 1.0, 1.0), false, 12)
	footer_r.add_child(_mode_era_button)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_r.add_child(spacer)

	_mode_next_button = Button.new()
	_mode_next_button.name = "ModeNextButton"
	_mode_next_button.custom_minimum_size = Vector2(280.0, 58.0)
	_mode_next_button.add_theme_font_size_override(&"font_size", 18)
	_mode_next_button.text = "下一步 · 加班热度  →"
	_mode_next_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		open_heat_popup()
	)
	footer_r.add_child(_mode_next_button)

func _build_heat_select_modal(parent_center: CenterContainer) -> void:
	_heat_modal_panel = PanelContainer.new()
	_heat_modal_panel.name = "HeatSelectModal"
	_heat_modal_panel.custom_minimum_size = Vector2(920.0, 0.0)
	_heat_modal_panel.add_theme_stylebox_override(&"panel", _make_modal_shell_style(Color(1.0, 0.62, 0.24, 0.96)))
	_heat_modal_panel.visible = false
	parent_center.add_child(_heat_modal_panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override(&"separation", 16)
	_heat_modal_panel.add_child(root_vb)

	# 顶栏：步骤标识 + 加班热度主标题 + 发光 HEAT 金币加成胶囊
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 16)
	root_vb.add_child(head_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override(&"separation", 3)
	head_row.add_child(title_col)

	var step_tag: Label = Label.new()
	step_tag.text = "POPUP 02 / 02  ·  HEAT OVERCLOCK"
	step_tag.add_theme_font_size_override(&"font_size", 12)
	step_tag.add_theme_color_override(&"font_color", Color(1.0, 0.74, 0.34, 0.96))
	title_col.add_child(step_tag)

	var main_t: Label = Label.new()
	main_t.text = "🔥 加班热度加压"
	main_t.add_theme_font_size_override(&"font_size", 28)
	main_t.add_theme_color_override(&"font_color", Color(0.99, 0.99, 1.0, 1.0))
	title_col.add_child(main_t)

	_heat_modal_recap_label = Label.new()
	_heat_modal_recap_label.add_theme_font_size_override(&"font_size", 13)
	_heat_modal_recap_label.add_theme_color_override(&"font_color", Color(0.76, 0.86, 0.98, 0.90))
	title_col.add_child(_heat_modal_recap_label)

	_heat_badge_pill = PanelContainer.new()
	_heat_badge_pill.name = "HeatBadgePill"
	_heat_badge_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(_heat_badge_pill)
	if heat_badge_label != null and heat_badge_label.get_parent() != null:
		heat_badge_label.reparent(_heat_badge_pill, false)
		heat_badge_label.add_theme_font_size_override(&"font_size", 17)

	# 提示行（同时兼容 get_heat_desc_text()）
	_heat_desc_label = Label.new()
	_heat_desc_label.add_theme_font_size_override(&"font_size", 13)
	_heat_desc_label.add_theme_color_override(&"font_color", Color(0.84, 0.90, 1.0, 0.90))
	_heat_desc_label.text = "点击下方词缀自由叠加挑战难度（可不选直接开打）· 每启用 1 项结算金币额外 +25%"
	root_vb.add_child(_heat_desc_label)

	# 5 条全宽大字词缀卡片列表
	_heat_modal_list = VBoxContainer.new()
	_heat_modal_list.name = "HeatModalList"
	_heat_modal_list.add_theme_constant_override(&"separation", 10)
	root_vb.add_child(_heat_modal_list)

	# 底部栏：返回重选模式 + 清空词缀 + 开始出击（复用的 launch_button）
	var footer_r: HBoxContainer = HBoxContainer.new()
	footer_r.add_theme_constant_override(&"separation", 12)
	root_vb.add_child(footer_r)

	_heat_back_button = Button.new()
	_heat_back_button.name = "HeatBackButton"
	_heat_back_button.custom_minimum_size = Vector2(168.0, 56.0)
	_heat_back_button.add_theme_font_size_override(&"font_size", 15)
	_heat_back_button.text = "←  重选模式"
	_heat_back_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		open_mode_popup()
	)
	_apply_minimal_ghost_button(_heat_back_button, Color(0.74, 0.84, 0.96, 1.0), false, 12)
	footer_r.add_child(_heat_back_button)

	_heat_clear_button = Button.new()
	_heat_clear_button.name = "HeatClearButton"
	_heat_clear_button.custom_minimum_size = Vector2(128.0, 56.0)
	_heat_clear_button.add_theme_font_size_override(&"font_size", 14)
	_heat_clear_button.text = "↺ 清空词缀"
	_heat_clear_button.pressed.connect(func() -> void:
		RunConfig.clear_heat_affixes()
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		refresh_view()
	)
	_apply_minimal_ghost_button(_heat_clear_button, Color(1.0, 0.62, 0.32, 1.0), false, 12)
	footer_r.add_child(_heat_clear_button)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_r.add_child(spacer)

	if launch_button != null and launch_button.get_parent() != null:
		launch_button.reparent(footer_r, false)
		launch_button.custom_minimum_size = Vector2(290.0, 62.0)
		launch_button.add_theme_font_size_override(&"font_size", 20)

func _build_era_select_modal(parent_center: CenterContainer) -> void:
	_era_modal_panel = PanelContainer.new()
	_era_modal_panel.name = "EraSelectModal"
	_era_modal_panel.custom_minimum_size = Vector2(1260.0, 820.0)
	_era_modal_panel.add_theme_stylebox_override(&"panel", _make_modal_shell_style(Color(0.32, 0.90, 1.0, 0.96)))
	_era_modal_panel.visible = false
	parent_center.add_child(_era_modal_panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override(&"separation", 14)
	_era_modal_panel.add_child(root_vb)

	# 1. 顶栏：当前配置地图标题 + 3 地图快捷切换胶囊 + 生效技能总数徽章
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 12)
	root_vb.add_child(head_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override(&"separation", 3)
	head_row.add_child(title_col)

	var step_tag: Label = Label.new()
	step_tag.text = "PER-MAP SKILL POOL  ·  独立地图技能年份池设置"
	step_tag.add_theme_font_size_override(&"font_size", 12)
	step_tag.add_theme_color_override(&"font_color", Color(0.42, 0.92, 1.0, 0.94))
	title_col.add_child(step_tag)

	_era_modal_title_label = Label.new()
	_era_modal_title_label.name = "EraModalTitleLabel"
	_era_modal_title_label.text = "🗓 赛博写字楼 · 技能年份池设置"
	_era_modal_title_label.add_theme_font_size_override(&"font_size", 26)
	_era_modal_title_label.add_theme_color_override(&"font_color", Color(0.99, 0.99, 1.0, 1.0))
	title_col.add_child(_era_modal_title_label)

	var map_switch_row: HBoxContainer = HBoxContainer.new()
	map_switch_row.name = "EraMapSwitchRow"
	map_switch_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	map_switch_row.add_theme_constant_override(&"separation", 6)
	head_row.add_child(map_switch_row)

	_era_stage_switch_buttons.clear()
	var map_short_titles: Dictionary = {
		int(RunConfig.StageId.STAGE1_CYBER_OFFICE): "01 写字楼",
		int(RunConfig.StageId.STAGE2_SERVER_ROOM): "02 机房",
		int(RunConfig.StageId.STAGE3_NEW_YEAR_CITY): "03 春节城",
	}
	for sid: RunConfig.StageId in RunConfig.ALL_PLAYABLE_STAGE_IDS:
		var sw_btn: Button = Button.new()
		sw_btn.custom_minimum_size = Vector2(106.0, 36.0)
		sw_btn.add_theme_font_size_override(&"font_size", 13)
		sw_btn.text = String(map_short_titles.get(int(sid), "地图"))
		sw_btn.pressed.connect(_on_era_modal_switch_stage.bind(sid))
		map_switch_row.add_child(sw_btn)
		_era_stage_switch_buttons[int(sid)] = sw_btn

	_era_count_pill = PanelContainer.new()
	_era_count_pill.name = "EraCountPill"
	_era_count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(_era_count_pill)

	_era_count_label = Label.new()
	_era_count_label.name = "EraCountLabel"
	_era_count_label.add_theme_font_size_override(&"font_size", 15)
	_era_count_label.text = "已启用 46 / 46 技能"
	_era_count_pill.add_child(_era_count_label)

	# 分割细线
	var sep_top: ColorRect = ColorRect.new()
	sep_top.custom_minimum_size = Vector2(0.0, 1.0)
	sep_top.color = Color(0.45, 0.65, 0.96, 0.24)
	root_vb.add_child(sep_top)

	# 2. 快捷操作栏：说明提示 + 「全年份开启」 + 「只选单年份」快捷按钮
	var quick_row: HBoxContainer = HBoxContainer.new()
	quick_row.name = "EraQuickActionRow"
	quick_row.add_theme_constant_override(&"separation", 8)
	root_vb.add_child(quick_row)

	_era_status_hint_label = Label.new()
	_era_status_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_era_status_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_era_status_hint_label.clip_text = true
	_era_status_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_era_status_hint_label.add_theme_font_size_override(&"font_size", 13)
	_era_status_hint_label.add_theme_color_override(&"font_color", Color(0.78, 0.86, 0.98, 0.90))
	_era_status_hint_label.text = "点击下方年份卡片多选组合（各图独立保存，主武器不受限制）"
	quick_row.add_child(_era_status_hint_label)

	_era_all_button = Button.new()
	_era_all_button.name = "EraEnableAllButton"
	_era_all_button.custom_minimum_size = Vector2(126.0, 34.0)
	_era_all_button.add_theme_font_size_override(&"font_size", 13)
	_era_all_button.text = "✦ 全年份开启"
	_era_all_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		reset_preview_stage_eras()
	)
	quick_row.add_child(_era_all_button)

	var single_tag: Label = Label.new()
	single_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	single_tag.add_theme_font_size_override(&"font_size", 12)
	single_tag.add_theme_color_override(&"font_color", Color(0.68, 0.76, 0.90, 0.85))
	single_tag.text = "只选单年份："
	quick_row.add_child(single_tag)

	_era_single_buttons.clear()
	for spec: Dictionary in RunConfig.MEME_ERA_CATALOG:
		var era_id: StringName = spec.get("id", &"") as StringName
		var s_btn: Button = Button.new()
		s_btn.name = "EraSingle_%s" % String(era_id)
		s_btn.custom_minimum_size = Vector2(88.0, 34.0)
		s_btn.add_theme_font_size_override(&"font_size", 12)
		s_btn.text = String(spec.get("short_label", ""))
		s_btn.pressed.connect(_on_era_single_clicked.bind(era_id))
		quick_row.add_child(s_btn)
		_era_single_buttons[era_id] = s_btn

	# 3. 4 张霓虹年份切换大卡
	var era_cards_row: HBoxContainer = HBoxContainer.new()
	era_cards_row.name = "EraToggleCardsRow"
	era_cards_row.add_theme_constant_override(&"separation", 14)
	root_vb.add_child(era_cards_row)

	_era_card_widgets.clear()
	for spec: Dictionary in RunConfig.MEME_ERA_CATALOG:
		var era_id: StringName = spec.get("id", &"") as StringName
		var accent: Color = spec.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var range_txt: String = String(spec.get("year_range", ""))
		var title_txt: String = String(spec.get("label", ""))
		var desc_txt: String = String(spec.get("desc", ""))
		var count_in_era: int = LevelUpManager.get_relics_for_era(era_id).size()

		var btn: Button = Button.new()
		btn.name = "EraToggle_%s" % String(era_id)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 128.0)
		btn.clip_contents = true
		btn.text = ""
		btn.pressed.connect(_on_era_card_clicked.bind(era_id))
		era_cards_row.add_child(btn)

		var stripe: ColorRect = ColorRect.new()
		stripe.anchor_bottom = 1.0
		stripe.offset_right = 6.0
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.color = accent
		btn.add_child(stripe)

		var mg: MarginContainer = MarginContainer.new()
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override(&"margin_left", 16)
		mg.add_theme_constant_override(&"margin_right", 12)
		mg.add_theme_constant_override(&"margin_top", 10)
		mg.add_theme_constant_override(&"margin_bottom", 10)
		btn.add_child(mg)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 4)
		mg.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_r)

		var range_l: Label = Label.new()
		range_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		range_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		range_l.add_theme_font_size_override(&"font_size", 19)
		range_l.text = range_txt
		top_r.add_child(range_l)

		var state_l: Label = Label.new()
		state_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		state_l.add_theme_font_size_override(&"font_size", 12)
		state_l.text = "✓ 已启用"
		top_r.add_child(state_l)

		var label_l: Label = Label.new()
		label_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_l.add_theme_font_size_override(&"font_size", 14)
		label_l.text = title_txt
		vb.add_child(label_l)

		var desc_l: Label = Label.new()
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.add_theme_font_size_override(&"font_size", 11)
		desc_l.text = desc_txt
		vb.add_child(desc_l)

		var cnt_l: Label = Label.new()
		cnt_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt_l.add_theme_font_size_override(&"font_size", 12)
		cnt_l.text = "含 %d 项技能/遗物" % count_in_era
		vb.add_child(cnt_l)

		_era_card_widgets[era_id] = {
			"btn": btn,
			"stripe": stripe,
			"range": range_l,
			"state": state_l,
			"title": label_l,
			"desc": desc_l,
			"count": cnt_l,
			"accent": accent,
		}

	# 4. 实时技能/遗物预览网格区
	var preview_head: HBoxContainer = HBoxContainer.new()
	preview_head.add_theme_constant_override(&"separation", 12)
	root_vb.add_child(preview_head)

	_era_preview_header_label = Label.new()
	_era_preview_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_era_preview_header_label.add_theme_font_size_override(&"font_size", 14)
	_era_preview_header_label.add_theme_color_override(&"font_color", Color(0.86, 0.94, 1.0, 0.96))
	_era_preview_header_label.text = "🎴 本地图生效技能预览"
	preview_head.add_child(_era_preview_header_label)

	var preview_tip: Label = Label.new()
	preview_tip.add_theme_font_size_override(&"font_size", 12)
	preview_tip.add_theme_color_override(&"font_color", Color(0.66, 0.76, 0.92, 0.82))
	preview_tip.text = "局内升级 4 选 1 仅从此年份池中抽取技能与遗物"
	preview_head.add_child(preview_tip)

	var preview_frame: PanelContainer = PanelContainer.new()
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_theme_stylebox_override(
		&"panel",
		_make_glass_style(Color(0.026, 0.036, 0.078, 0.94), Color(0.32, 0.48, 0.78, 0.42), 1, 12, 12.0, 10.0)
	)
	root_vb.add_child(preview_frame)

	var preview_scroll: ScrollContainer = ScrollContainer.new()
	preview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preview_frame.add_child(preview_scroll)

	_era_preview_grid = GridContainer.new()
	_era_preview_grid.name = "EraPreviewGrid"
	_era_preview_grid.columns = 4
	_era_preview_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_era_preview_grid.add_theme_constant_override(&"h_separation", 10)
	_era_preview_grid.add_theme_constant_override(&"v_separation", 10)
	preview_scroll.add_child(_era_preview_grid)

	# 5. 底栏：三张地图当前独立配置总览 + 确认返回按钮
	var footer_r: HBoxContainer = HBoxContainer.new()
	footer_r.add_theme_constant_override(&"separation", 16)
	root_vb.add_child(footer_r)

	var overview_pill: PanelContainer = PanelContainer.new()
	overview_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overview_pill.add_theme_stylebox_override(
		&"panel",
		_make_glass_style(Color(0.08, 0.11, 0.21, 0.90), Color(0.36, 0.52, 0.80, 0.45), 1, 10, 14.0, 8.0)
	)
	footer_r.add_child(overview_pill)

	_era_footer_overview_label = Label.new()
	_era_footer_overview_label.clip_text = true
	_era_footer_overview_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_era_footer_overview_label.add_theme_font_size_override(&"font_size", 13)
	_era_footer_overview_label.add_theme_color_override(&"font_color", Color(0.84, 0.90, 1.0, 0.92))
	overview_pill.add_child(_era_footer_overview_label)

	_era_confirm_button = Button.new()
	_era_confirm_button.name = "EraConfirmButton"
	_era_confirm_button.custom_minimum_size = Vector2(228.0, 52.0)
	_era_confirm_button.add_theme_font_size_override(&"font_size", 17)
	_era_confirm_button.text = "✓  完成并返回"
	_era_confirm_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		close_era_popup()
	)
	footer_r.add_child(_era_confirm_button)

func _decorate_duration_card(btn: Button, dur: RunConfig.RunDuration, title_txt: String, sub_txt: String, accent: Color) -> void:
	if btn == null:
		return
	btn.text = ""
	btn.clip_contents = true
	btn.custom_minimum_size = Vector2(0.0, 82.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stripe: ColorRect = ColorRect.new()
	stripe.anchor_bottom = 1.0
	stripe.offset_right = 6.0
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.color = accent
	btn.add_child(stripe)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 18)
	margin.add_theme_constant_override(&"margin_right", 14)
	margin.add_theme_constant_override(&"margin_top", 10)
	margin.add_theme_constant_override(&"margin_bottom", 10)
	btn.add_child(margin)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override(&"separation", 5)
	margin.add_child(vb)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_r)

	var t_lbl: Label = Label.new()
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override(&"font_size", 19)
	t_lbl.text = title_txt
	top_r.add_child(t_lbl)

	var pill_l: Label = Label.new()
	pill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_l.add_theme_font_size_override(&"font_size", 13)
	pill_l.text = "● 已选"
	top_r.add_child(pill_l)

	var s_lbl: Label = Label.new()
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override(&"font_size", 13)
	s_lbl.text = sub_txt
	vb.add_child(s_lbl)

	_duration_card_widgets[int(dur)] = {
		"btn": btn,
		"stripe": stripe,
		"title": t_lbl,
		"sub": s_lbl,
		"pill": pill_l,
		"accent": accent,
	}

func _decorate_gameplay_card(btn: Button, gmode: RunConfig.GameplayMode, title_txt: String, tag_txt: String, desc_txt: String, accent: Color) -> void:
	if btn == null:
		return
	btn.text = ""
	btn.clip_contents = true
	btn.custom_minimum_size = Vector2(0.0, 128.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stripe: ColorRect = ColorRect.new()
	stripe.anchor_bottom = 1.0
	stripe.offset_right = 6.0
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.color = accent
	btn.add_child(stripe)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 16)
	margin.add_theme_constant_override(&"margin_right", 14)
	margin.add_theme_constant_override(&"margin_top", 12)
	margin.add_theme_constant_override(&"margin_bottom", 12)
	btn.add_child(margin)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override(&"separation", 6)
	margin.add_child(vb)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_r)

	var t_lbl: Label = Label.new()
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override(&"font_size", 18)
	t_lbl.text = title_txt
	top_r.add_child(t_lbl)

	var pill_l: Label = Label.new()
	pill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_l.add_theme_font_size_override(&"font_size", 12)
	pill_l.text = "● 已选"
	top_r.add_child(pill_l)

	var tag_l: Label = Label.new()
	tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_l.add_theme_font_size_override(&"font_size", 12)
	tag_l.text = tag_txt
	vb.add_child(tag_l)

	var d_lbl: Label = Label.new()
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override(&"font_size", 12)
	d_lbl.text = desc_txt
	vb.add_child(d_lbl)

	_gameplay_card_widgets[int(gmode)] = {
		"btn": btn,
		"stripe": stripe,
		"title": t_lbl,
		"tag": tag_l,
		"desc": d_lbl,
		"pill": pill_l,
		"accent": accent,
	}

func _apply_tactical_card_button_style(btn: Button, accent: Color, active: bool, radius: int = 11) -> void:
	if btn == null:
		return
	var bg_n: Color = Color(accent.r * 0.28 + 0.06, accent.g * 0.28 + 0.07, accent.b * 0.32 + 0.12, 0.96) if active else Color(0.115, 0.155, 0.270, 0.96)
	var bd_n: Color = Color(accent.r, accent.g, accent.b, 1.0) if active else Color(0.36, 0.48, 0.74, 0.92)
	var normal: StyleBoxFlat = _make_glass_style(bg_n, bd_n, 2 if active else 1, radius, 0.0, 0.0)
	if active:
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.42)
		normal.shadow_size = 16
		normal.shadow_offset = Vector2(0.0, 2.0)
	var hover: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.34 + 0.08, accent.g * 0.34 + 0.09, accent.b * 0.38 + 0.14, 0.98) if active else Color(0.16, 0.215, 0.36, 0.98),
		Color(minf(accent.r + 0.14, 1.0), minf(accent.g + 0.14, 1.0), minf(accent.b + 0.14, 1.0), 1.0),
		2,
		radius,
		0.0,
		0.0
	)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
	hover.shadow_size = 12
	var pressed: StyleBoxFlat = _make_glass_style(
		Color(accent.r * 0.20 + 0.04, accent.g * 0.20 + 0.05, accent.b * 0.24 + 0.08, 0.98),
		Color(accent.r, accent.g, accent.b, 1.0),
		2,
		radius,
		0.0,
		0.0
	)
	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)

func _build_pose_preview_bar() -> void:
	_pose_preview_buttons.clear()
	if pose_anchor == null:
		return
	var labels: Array[String] = ["待机", "奔跑", "冲刺", "奥义"]
	for i: int in range(labels.size()):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(58.0, 26.0)
		btn.add_theme_font_size_override(&"font_size", 11)
		btn.text = labels[i]
		btn.pressed.connect(_on_pose_preview_clicked.bind(i))
		pose_anchor.add_child(btn)
		_pose_preview_buttons.append(btn)
	pose_anchor.visible = false

func _on_pose_preview_clicked(pose_index: int) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	set_ju_fufu_preview_pose(pose_index)

func _build_character_cards() -> void:
	_char_cards.clear()
	_char_dots.clear()
	for child: Node in char_cards_layer.get_children():
		child.free()
	for child: Node in char_dots_row.get_children():
		child.free()

	var configs: Array[Dictionary] = RunConfig.get_all_character_configs()
	for i: int in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var cid: RunConfig.CharacterId = cfg.get("id", RunConfig.CharacterId.LIN_JIABAN) as RunConfig.CharacterId
		var accent: Color = _soften_accent(cfg.get("accent", Color(0.42, 0.86, 0.98, 1.0)) as Color)

		var panel: PanelContainer = PanelContainer.new()
		panel.size = CHAR_CARD_SIZE
		panel.pivot_offset = CHAR_CARD_SIZE * 0.5
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.clip_contents = true
		char_cards_layer.add_child(panel)

		var root_c: Control = Control.new()
		root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(root_c)

		var bg_art: Control = Control.new()
		bg_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_art.draw.connect(_on_char_card_art_draw.bind(bg_art, cid, accent))
		root_c.add_child(bg_art)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 18.0
		vb.offset_right = -18.0
		vb.offset_top = 16.0
		vb.offset_bottom = -18.0
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 8)
		root_c.add_child(vb)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_row)

		var code_l: Label = Label.new()
		code_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		code_l.add_theme_font_size_override(&"font_size", 11)
		code_l.add_theme_color_override(&"font_color", Color(0.76, 0.82, 0.92, 0.55))
		code_l.text = _character_editorial_code(cid)
		top_row.add_child(code_l)

		var badge_l: Label = Label.new()
		badge_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_l.add_theme_font_size_override(&"font_size", 11)
		top_row.add_child(badge_l)

		var art_rect: TextureRect = TextureRect.new()
		art_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art_rect.texture = PlaceholderArt.get_character_sprite(cid, 0)
		vb.add_child(art_rect)

		var title_l: Label = Label.new()
		title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_l.add_theme_font_size_override(&"font_size", 12)
		title_l.add_theme_color_override(&"font_color", accent)
		title_l.text = String(cfg.get("title", ""))
		vb.add_child(title_l)

		var name_l: Label = Label.new()
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_font_size_override(&"font_size", 24)
		name_l.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.98))
		name_l.text = String(cfg.get("name", ""))
		vb.add_child(name_l)

		var cv: _CharCardView = _CharCardView.new()
		cv.index = i
		cv.char_id = cid
		cv.char_key = String(cfg.get("key", ""))
		cv.unlock_cost = int(cfg.get("unlock_cost", 0))
		cv.accent = accent
		cv.panel = panel
		cv.bg_art_canvas = bg_art
		cv.art_rect = art_rect
		cv.code_label = code_l
		cv.title_label = title_l
		cv.name_label = name_l
		cv.badge_label = badge_l
		_char_cards.append(cv)

		var dot: ColorRect = ColorRect.new()
		dot.custom_minimum_size = Vector2(18.0, 3.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = Color(1.0, 1.0, 1.0, 0.20)
		char_dots_row.add_child(dot)
		_char_dots.append(dot)

	if not _char_cards.is_empty():
		focus_sprite_rect = _char_cards[0].art_rect

func _build_stage_cards() -> void:
	_stage_cards.clear()
	_stage_dots.clear()
	for child: Node in stage_cards_layer.get_children():
		child.free()
	for child: Node in stage_dots_row.get_children():
		child.free()

	var configs: Array[Dictionary] = RunConfig.get_all_stage_configs()
	for i: int in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var sid: RunConfig.StageId = cfg.get("id", RunConfig.StageId.STAGE1_CYBER_OFFICE) as RunConfig.StageId
		var accent: Color = _stage_palette_accent(sid)

		var panel: PanelContainer = PanelContainer.new()
		panel.size = STAGE_CARD_SIZE
		panel.pivot_offset = STAGE_CARD_SIZE * 0.5
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.clip_contents = true
		stage_cards_layer.add_child(panel)

		var root_c: Control = Control.new()
		root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(root_c)

		var art_canvas: Control = Control.new()
		art_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_canvas.draw.connect(_on_stage_card_art_draw.bind(art_canvas, sid, accent))
		root_c.add_child(art_canvas)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 20.0
		vb.offset_right = -20.0
		vb.offset_top = 16.0
		vb.offset_bottom = -16.0
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 6)
		root_c.add_child(vb)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_row)

		var idx_l: Label = Label.new()
		idx_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		idx_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		idx_l.add_theme_font_size_override(&"font_size", 12)
		idx_l.add_theme_color_override(&"font_color", Color(0.80, 0.86, 0.94, 0.64))
		idx_l.text = "SECTOR 0%d" % (i + 1)
		top_row.add_child(idx_l)

		var badge_l: Label = Label.new()
		badge_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_l.add_theme_font_size_override(&"font_size", 12)
		top_row.add_child(badge_l)

		var boss_port: TextureRect = TextureRect.new()
		boss_port.size_flags_vertical = Control.SIZE_EXPAND_FILL
		boss_port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boss_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		boss_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		boss_port.texture = _stage_boss_texture(sid)
		vb.add_child(boss_port)

		var title_l: Label = Label.new()
		title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_l.add_theme_font_size_override(&"font_size", 24)
		title_l.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 0.98))
		title_l.text = _short_stage_name(sid, String(cfg.get("name", "")))
		vb.add_child(title_l)

		var boss_l: Label = Label.new()
		boss_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boss_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boss_l.add_theme_font_size_override(&"font_size", 13)
		boss_l.add_theme_color_override(&"font_color", accent)
		boss_l.text = String(cfg.get("boss_name", ""))
		vb.add_child(boss_l)

		var gimmick_l: Label = Label.new()
		gimmick_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gimmick_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gimmick_l.add_theme_font_size_override(&"font_size", 12)
		gimmick_l.add_theme_color_override(&"font_color", Color(0.76, 0.82, 0.90, 0.78))
		gimmick_l.text = _short_stage_gimmick(sid)
		vb.add_child(gimmick_l)

		var era_pill: PanelContainer = PanelContainer.new()
		era_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		era_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(era_pill)

		var era_l: Label = Label.new()
		era_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		era_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		era_l.clip_text = true
		era_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		era_l.add_theme_font_size_override(&"font_size", 12)
		era_pill.add_child(era_l)

		var sv: _StageCardView = _StageCardView.new()
		sv.index = i
		sv.stage_id = sid
		sv.stage_key = String(cfg.get("key", ""))
		sv.unlock_cost = int(cfg.get("unlock_cost", 0))
		sv.accent = accent
		sv.panel = panel
		sv.art_canvas = art_canvas
		sv.boss_portrait = boss_port
		sv.index_label = idx_l
		sv.title_label = title_l
		sv.boss_label = boss_l
		sv.gimmick_label = gimmick_l
		sv.badge_label = badge_l
		sv.era_badge_pill = era_pill
		sv.era_badge_label = era_l
		_stage_cards.append(sv)

		var dot: ColorRect = ColorRect.new()
		dot.custom_minimum_size = Vector2(18.0, 3.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = Color(1.0, 1.0, 1.0, 0.20)
		stage_dots_row.add_child(dot)
		_stage_dots.append(dot)

func _build_heat_chips() -> void:
	_heat_buttons.clear()
	_heat_card_widgets.clear()
	var target_parent: Node = _heat_modal_list if _heat_modal_list != null else heat_chips_row
	if target_parent == null:
		return
	for child: Node in target_parent.get_children():
		child.free()
	var icons: Dictionary = {
		"swarm_overload": "👾",
		"overclock_speed": "⚡",
		"double_supervisor": "👔",
		"high_kpi": "📈",
		"boss_frenzy": "💀",
	}
	for spec: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var aid: String = String(spec.get("id", ""))
		var accent: Color = spec.get("accent", Color(1.0, 0.56, 0.36, 1.0)) as Color
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 58.0)
		btn.clip_contents = true
		btn.text = ""
		btn.tooltip_text = "%s：%s" % [String(spec.get("name", aid)), String(spec.get("desc", ""))]
		btn.pressed.connect(_on_heat_chip_toggled.bind(aid))
		btn.mouse_entered.connect(_on_heat_chip_hovered.bind(aid))
		btn.mouse_exited.connect(_on_heat_chip_unhovered.bind(aid))

		var stripe: ColorRect = ColorRect.new()
		stripe.anchor_bottom = 1.0
		stripe.offset_left = 0.0
		stripe.offset_top = 0.0
		stripe.offset_right = 5.0
		stripe.offset_bottom = 0.0
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.color = accent
		btn.add_child(stripe)

		var mg: MarginContainer = MarginContainer.new()
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override(&"margin_left", 18)
		mg.add_theme_constant_override(&"margin_right", 16)
		mg.add_theme_constant_override(&"margin_top", 8)
		mg.add_theme_constant_override(&"margin_bottom", 8)
		btn.add_child(mg)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 16)
		mg.add_child(row)

		var name_l: Label = Label.new()
		name_l.custom_minimum_size = Vector2(150.0, 0.0)
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.add_theme_font_size_override(&"font_size", 16)
		name_l.text = "%s  %s" % [String(icons.get(aid, "🔥")), String(spec.get("name", aid))]
		row.add_child(name_l)

		var desc_l: Label = Label.new()
		desc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_l.add_theme_font_size_override(&"font_size", 14)
		var raw_desc: String = String(spec.get("desc", ""))
		desc_l.text = raw_desc.replace("（结算金币 +25%）", "")
		row.add_child(desc_l)

		var sub_l: Label = Label.new()
		sub_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_l.add_theme_font_size_override(&"font_size", 13)
		sub_l.text = "+25% 金币"
		row.add_child(sub_l)

		var dot_l: Label = Label.new()
		dot_l.custom_minimum_size = Vector2(82.0, 0.0)
		dot_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dot_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_l.add_theme_font_size_override(&"font_size", 13)
		dot_l.text = "○ 未启用"
		row.add_child(dot_l)

		target_parent.add_child(btn)
		_heat_buttons[aid] = btn
		_heat_card_widgets[aid] = {
			"btn": btn,
			"stripe": stripe,
			"name": name_l,
			"desc_label": desc_l,
			"dot": dot_l,
			"sub": sub_l,
			"accent": accent,
			"desc": "%s：%s" % [String(spec.get("name", aid)), raw_desc],
		}

func _layout_char_cards() -> void:
	if _char_cards.is_empty() or char_carousel_stage == null:
		return
	var stage_sz: Vector2 = char_carousel_stage.size
	if stage_sz.x < 10.0 or stage_sz.y < 10.0:
		stage_sz = Vector2(1144.0, 440.0)
	var center_pt: Vector2 = Vector2(stage_sz.x * 0.5, stage_sz.y * 0.50)
	var n_f: float = float(_char_cards.size())

	for cv: _CharCardView in _char_cards:
		var offset: float = _signed_wrap(float(cv.index) - _char_scroll, n_f)
		var abs_off: float = absf(offset)
		var alpha: float = _carousel_slot_alpha(abs_off)
		cv.current_alpha = alpha
		if alpha <= 0.01:
			cv.panel.visible = false
			cv.current_brightness = 0.0
			continue

		cv.panel.visible = true
		var focus_t: float = clampf(1.0 - abs_off, 0.0, 1.0)
		var scale_val: float = lerpf(0.82, 1.05, focus_t)
		var brightness: float = lerpf(BRIGHTNESS_DIMMED, BRIGHTNESS_ACTIVE, focus_t)
		var unlocked: bool = SaveManager.is_character_unlocked(cv.char_key)
		if not unlocked:
			brightness *= 0.86
		cv.current_brightness = brightness

		var pos_x: float = center_pt.x + offset * CHAR_CARD_SPACING - CHAR_CARD_SIZE.x * 0.5
		var pos_y: float = center_pt.y + (1.0 - focus_t) * 18.0 - CHAR_CARD_SIZE.y * 0.5
		cv.panel.position = Vector2(pos_x, pos_y)
		cv.panel.scale = Vector2(scale_val, scale_val)
		cv.panel.z_index = int(roundf(focus_t * 20.0))
		cv.panel.modulate = Color(brightness, brightness, brightness, alpha)

		var bg_c: Color = Color(cv.accent.r * 0.14, cv.accent.g * 0.16, cv.accent.b * 0.20, lerpf(0.46, 0.64, focus_t))
		var bd_c: Color = Color(cv.accent.r, cv.accent.g, cv.accent.b, lerpf(0.14, 0.88, focus_t))
		var sb: StyleBoxFlat = _make_glass_style(bg_c, bd_c, 2 if focus_t > 0.7 else 1, 18, 0.0, 0.0)
		if focus_t > 0.65:
			sb.shadow_color = Color(cv.accent.r, cv.accent.g, cv.accent.b, 0.26 * focus_t)
			sb.shadow_size = 24
			sb.shadow_offset = Vector2(0.0, 8.0)
		cv.panel.add_theme_stylebox_override(&"panel", sb)

func _layout_stage_cards() -> void:
	if _stage_cards.is_empty() or stage_carousel_stage == null:
		return
	var stage_sz: Vector2 = stage_carousel_stage.size
	if stage_sz.x < 10.0 or stage_sz.y < 10.0:
		stage_sz = Vector2(1144.0, 440.0)
	var center_pt: Vector2 = Vector2(stage_sz.x * 0.5, stage_sz.y * 0.50)
	var n_f: float = float(_stage_cards.size())
	var use_linear: bool = _stage_cards.size() <= 2

	for sv: _StageCardView in _stage_cards:
		var offset: float = (float(sv.index) - _stage_scroll) if use_linear else _signed_wrap(float(sv.index) - _stage_scroll, n_f)
		var abs_off: float = absf(offset)
		var alpha: float = _carousel_slot_alpha(abs_off)
		sv.current_alpha = alpha
		if alpha <= 0.01:
			sv.panel.visible = false
			sv.current_brightness = 0.0
			continue

		sv.panel.visible = true
		var focus_t: float = clampf(1.0 - abs_off, 0.0, 1.0)
		var scale_val: float = lerpf(0.82, 1.05, focus_t)
		var brightness: float = lerpf(BRIGHTNESS_DIMMED, BRIGHTNESS_ACTIVE, focus_t)
		var unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		if not unlocked:
			brightness *= 0.86
		sv.current_brightness = brightness

		var pos_x: float = center_pt.x + offset * STAGE_CARD_SPACING - STAGE_CARD_SIZE.x * 0.5
		var pos_y: float = center_pt.y + (1.0 - focus_t) * 18.0 - STAGE_CARD_SIZE.y * 0.5
		sv.panel.position = Vector2(pos_x, pos_y)
		sv.panel.scale = Vector2(scale_val, scale_val)
		sv.panel.z_index = int(roundf(focus_t * 20.0))
		sv.panel.modulate = Color(brightness, brightness, brightness, alpha)

		var bg_c: Color = Color(sv.accent.r * 0.13, sv.accent.g * 0.15, sv.accent.b * 0.18, lerpf(0.46, 0.64, focus_t))
		var bd_c: Color = Color(sv.accent.r, sv.accent.g, sv.accent.b, lerpf(0.14, 0.88, focus_t))
		var sb: StyleBoxFlat = _make_glass_style(bg_c, bd_c, 2 if focus_t > 0.7 else 1, 18, 0.0, 0.0)
		if focus_t > 0.65:
			sb.shadow_color = Color(sv.accent.r, sv.accent.g, sv.accent.b, 0.26 * focus_t)
			sb.shadow_size = 24
			sb.shadow_offset = Vector2(0.0, 8.0)
		sv.panel.add_theme_stylebox_override(&"panel", sb)

func _carousel_slot_alpha(abs_off: float) -> float:
	if abs_off <= 1.0:
		return lerpf(1.0, 0.90, abs_off)
	if abs_off >= 1.46:
		return 0.0
	var t: float = clampf((abs_off - 1.0) / 0.46, 0.0, 1.0)
	var smooth: float = t * t * (3.0 - 2.0 * t)
	return 0.90 * (1.0 - smooth)

func _signed_wrap(diff: float, count: float) -> float:
	if count <= 0.5:
		return 0.0
	var half: float = count * 0.5
	var w: float = fposmod(diff + half, count) - half
	return w

func _refresh_character_panel() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	var unlocked: bool = SaveManager.is_character_unlocked(ckey)
	_focus_accent = _soften_accent(cfg.get("accent", Color(0.42, 0.86, 0.98, 1.0)) as Color)

	var active_idx: int = _find_char_index(_preview_character)
	for cv: _CharCardView in _char_cards:
		var c_unlocked: bool = SaveManager.is_character_unlocked(cv.char_key)
		var pose_idx: int = _ju_fufu_preview_pose if cv.index == active_idx else 0
		cv.art_rect.texture = _get_character_pose_texture(cv.char_id, pose_idx)
		if cv.index == active_idx:
			focus_sprite_rect = cv.art_rect
		else:
			cv.art_rect.position.y = 0.0
		if c_unlocked:
			cv.badge_label.text = "已选" if RunConfig.selected_character == cv.char_id else "已解锁"
			cv.badge_label.add_theme_color_override(&"font_color", cv.accent if RunConfig.selected_character == cv.char_id else Color(0.72, 0.78, 0.88, 0.55))
		else:
			cv.badge_label.text = "%d G" % cv.unlock_cost
			cv.badge_label.add_theme_color_override(&"font_color", Color(0.98, 0.84, 0.44, 0.92))

	if pose_anchor != null:
		pose_anchor.visible = false
		for i: int in range(_pose_preview_buttons.size()):
			_apply_minimal_ghost_button(_pose_preview_buttons[i], _focus_accent, i == _ju_fufu_preview_pose, 12)

	role_label.text = String(cfg.get("title", ""))
	role_label.add_theme_color_override(&"font_color", _focus_accent)
	focus_name_label.text = String(cfg.get("name", ""))
	if unlocked:
		focus_status_label.text = "·  已就绪"
		focus_status_label.add_theme_color_override(&"font_color", Color(0.96, 0.88, 0.54, 0.90))
		char_primary_button.text = "下一步 · 选择地图  →"
		char_primary_button.disabled = false
		_apply_primary_cta_style(char_primary_button, _focus_accent, true)
	else:
		var cost: int = int(cfg.get("unlock_cost", 0))
		var can_buy: bool = SaveManager.total_gold >= cost
		focus_status_label.text = "·  未解锁（需 %d G）" % cost
		focus_status_label.add_theme_color_override(&"font_color", Color(0.90, 0.62, 0.66, 0.86))
		char_primary_button.text = "解锁干员 · %d G" % cost
		char_primary_button.disabled = not can_buy
		_apply_primary_cta_style(char_primary_button, Color(0.98, 0.82, 0.36, 1.0), can_buy)

	var weapon_meta: Dictionary = _character_weapon_meta(_preview_character)
	start_weapon_icon.texture = PlaceholderArt.resolve_item_icon(weapon_meta.get("icon_id", &"W01") as StringName, 2, null)
	start_weapon_label.text = String(weapon_meta.get("weapon_text", ""))
	passive_label.text = String(weapon_meta.get("passive_text", ""))
	_stat_rows = _character_stat_rows(_preview_character)
	stat_bars_canvas.queue_redraw()

	char_drag_hint.text = "←  左右拖动切换干员（%d / %d）  →" % [active_idx + 1, _char_cards.size()]
	for i: int in range(_char_dots.size()):
		var is_cur: bool = i == active_idx
		_char_dots[i].custom_minimum_size = Vector2(28.0 if is_cur else 12.0, 3.0)
		_char_dots[i].color = _focus_accent if is_cur else Color(1.0, 1.0, 1.0, 0.20)

func _refresh_stage_panel() -> void:
	var active_idx: int = _find_stage_index(_preview_stage)
	var stage_accent: Color = _stage_palette_accent(_preview_stage)
	var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
	for sv: _StageCardView in _stage_cards:
		var s_unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		if s_unlocked:
			sv.badge_label.text = "已选定" if RunConfig.selected_stage == sv.stage_id else "已解锁"
			sv.badge_label.add_theme_color_override(&"font_color", sv.accent if RunConfig.selected_stage == sv.stage_id else Color(0.72, 0.78, 0.88, 0.55))
		else:
			sv.badge_label.text = "解锁 %d G" % sv.unlock_cost
			sv.badge_label.add_theme_color_override(&"font_color", Color(0.98, 0.84, 0.44, 0.92))
		var sv_all_eras: bool = RunConfig.is_stage_all_eras_enabled(sv.stage_id)
		var sv_summary: String = RunConfig.get_stage_era_summary(sv.stage_id)
		var sv_allowed_cnt: int = LevelUpManager.get_allowed_relics_for_stage(sv.stage_id).size()
		if sv.era_badge_label != null:
			sv.era_badge_label.text = "🗓 %s · %d 技能" % [sv_summary, sv_allowed_cnt]
			sv.era_badge_label.add_theme_color_override(
				&"font_color",
				Color(1.0, 0.92, 0.52, 0.98) if not sv_all_eras else Color(0.78, 0.92, 1.0, 0.90)
			)
		if sv.era_badge_pill != null:
			var pill_bg: Color = Color(0.28, 0.16, 0.06, 0.86) if not sv_all_eras else Color(0.08, 0.14, 0.24, 0.72)
			var pill_bd: Color = Color(1.0, 0.76, 0.28, 0.92) if not sv_all_eras else Color(sv.accent.r, sv.accent.g, sv.accent.b, 0.44)
			sv.era_badge_pill.add_theme_stylebox_override(&"panel", _make_glass_style(pill_bg, pill_bd, 1, 10, 10.0, 4.0))

	var cur_key: String = RunConfig.get_stage_key(_preview_stage)
	var cur_unlocked: bool = SaveManager.is_stage_unlocked(cur_key)
	var cur_all_eras: bool = RunConfig.is_stage_all_eras_enabled(_preview_stage)
	var cur_era_summary: String = RunConfig.get_stage_era_summary(_preview_stage)
	var cur_allowed_cnt: int = LevelUpManager.get_allowed_relics_for_stage(_preview_stage).size()

	# 刷新战场页左下角极简地图简报
	if _stage_info_code_label != null:
		_stage_info_code_label.text = "SECTOR 0%d" % (active_idx + 1)
		_stage_info_code_label.add_theme_color_override(&"font_color", stage_accent)
	if _stage_info_name_label != null:
		_stage_info_name_label.text = _short_stage_name(_preview_stage, String(scfg.get("name", "")))
	if _stage_info_status_label != null:
		if cur_unlocked:
			_stage_info_status_label.text = "·  已就绪"
			_stage_info_status_label.add_theme_color_override(&"font_color", Color(0.96, 0.88, 0.54, 0.92))
		else:
			_stage_info_status_label.text = "·  未解锁（需 %d G）" % int(scfg.get("unlock_cost", 0))
			_stage_info_status_label.add_theme_color_override(&"font_color", Color(0.96, 0.62, 0.66, 0.90))
	if _stage_info_boss_label != null:
		_stage_info_boss_label.text = "终局 Boss：%s" % String(scfg.get("boss_name", ""))
	if _stage_info_gimmick_label != null:
		_stage_info_gimmick_label.text = "战场特性：%s" % String(scfg.get("theme", _short_stage_gimmick(_preview_stage)))
	if _stage_info_era_label != null:
		_stage_info_era_label.text = "🗓 本地图技能年份池：%s（共 %d 项技能与遗物）" % [cur_era_summary, cur_allowed_cnt]
		_stage_info_era_label.add_theme_color_override(
			&"font_color",
			Color(1.0, 0.88, 0.42, 0.98) if not cur_all_eras else Color(0.46, 0.92, 1.0, 0.94)
		)
	if _stage_era_button != null:
		var era_btn_accent: Color = Color(1.0, 0.74, 0.28, 1.0) if not cur_all_eras else stage_accent
		_stage_era_button.text = "🗓 本地图技能年份池"
		_apply_minimal_ghost_button(_stage_era_button, era_btn_accent, not cur_all_eras, 12)

	# 刷新战场页主确认按钮（选定地图 → 弹出模式小窗；未解锁则先解锁）
	if _stage_confirm_button != null:
		if cur_unlocked:
			_stage_confirm_button.text = "选定战场 · 选择模式  →"
			_stage_confirm_button.disabled = false
			_apply_primary_cta_style(_stage_confirm_button, stage_accent, true)
		else:
			var cost: int = int(scfg.get("unlock_cost", 0))
			var can_buy: bool = SaveManager.total_gold >= cost
			_stage_confirm_button.text = "解锁战场 · %d G" % cost
			_stage_confirm_button.disabled = not can_buy
			_apply_primary_cta_style(_stage_confirm_button, Color(0.98, 0.82, 0.36, 1.0), can_buy)

	# 刷新小窗 2 的最终出击按钮样式
	if RunConfig.is_weapon_pure_mode():
		launch_button.text = "⚔ 武器流空降出击"
		launch_button.disabled = false
		_apply_primary_cta_style(launch_button, Color(0.28, 0.96, 0.66, 1.0), true)
	else:
		launch_button.text = "⚡ 开 始 出 击"
		launch_button.disabled = false
		_apply_primary_cta_style(launch_button, stage_accent, true)

	stage_drag_hint.text = "←  左右拖动或点击战场卡片选择（%d / %d）  →" % [active_idx + 1, _stage_cards.size()]
	for i: int in range(_stage_dots.size()):
		var is_cur: bool = i == active_idx
		_stage_dots[i].custom_minimum_size = Vector2(28.0 if is_cur else 12.0, 3.0)
		_stage_dots[i].color = stage_accent if is_cur else Color(1.0, 1.0, 1.0, 0.20)

func _refresh_mode_segments() -> void:
	var gmode: RunConfig.GameplayMode = RunConfig.get_gameplay_mode()
	var is_10m: bool = RunConfig.is_10m_duration()

	if _mode_modal_context_label != null:
		var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
		var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
		_mode_modal_context_label.text = "%s  ·  %s" % [
			String(ccfg.get("name", "蝴蝶忍")),
			_short_stage_name(_preview_stage, String(scfg.get("name", ""))),
		]

	if _mode_duration_note_label != null:
		_mode_duration_note_label.text = "当前时长：%s · 适用于普通模式与纯粹武器模式" % RunConfig.get_duration_short_label()
		_mode_duration_note_label.add_theme_color_override(&"font_color", Color(0.76, 0.86, 0.98, 0.88))

	if _mode_duration_box != null:
		_mode_duration_box.modulate.a = 1.0

	for dur_k: Variant in _duration_card_widgets.keys():
		var d_int: int = int(dur_k)
		var info: Dictionary = _duration_card_widgets[d_int] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var t_lbl: Label = info.get("title", null) as Label
		var s_lbl: Label = info.get("sub", null) as Label
		var pill_l: Label = info.get("pill", null) as Label
		var accent: Color = info.get("accent", Color(0.24, 0.92, 1.0, 1.0)) as Color
		var active: bool = (d_int == int(RunConfig.RunDuration.MIN_10)) == is_10m
		_apply_tactical_card_button_style(btn, accent, active, 12)
		if stripe != null:
			stripe.color = accent if active else Color(accent.r, accent.g, accent.b, 0.46)
		if t_lbl != null:
			t_lbl.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.88, 0.93, 1.0, 0.90))
		if s_lbl != null:
			s_lbl.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.35) if active else Color(0.72, 0.80, 0.92, 0.86))
		if pill_l != null:
			pill_l.visible = active
			pill_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.25))

	var next_accent: Color = Color(0.32, 0.84, 1.0, 1.0)
	for gm_k: Variant in _gameplay_card_widgets.keys():
		var g_int: int = int(gm_k)
		var info: Dictionary = _gameplay_card_widgets[g_int] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var t_lbl: Label = info.get("title", null) as Label
		var tag_l: Label = info.get("tag", null) as Label
		var d_lbl: Label = info.get("desc", null) as Label
		var pill_l: Label = info.get("pill", null) as Label
		var accent: Color = info.get("accent", Color(0.32, 0.84, 1.0, 1.0)) as Color
		var active: bool = (g_int == int(gmode))
		if active:
			next_accent = accent
		_apply_tactical_card_button_style(btn, accent, active, 12)
		if stripe != null:
			stripe.color = accent if active else Color(accent.r, accent.g, accent.b, 0.48)
		if t_lbl != null:
			t_lbl.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.90, 0.94, 1.0, 0.92))
		if tag_l != null:
			tag_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.22) if active else Color(accent.r, accent.g, accent.b, 0.82))
		if d_lbl != null:
			d_lbl.add_theme_color_override(&"font_color", Color(0.94, 0.97, 1.0, 0.94) if active else Color(0.74, 0.80, 0.92, 0.84))
		if pill_l != null:
			pill_l.visible = active
			pill_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.25))

	if _mode_era_button != null:
		var m_all: bool = RunConfig.is_stage_all_eras_enabled(_preview_stage)
		var m_sum: String = RunConfig.get_stage_era_summary(_preview_stage)
		_mode_era_button.text = "🗓 技能年份池 · %s" % m_sum
		_apply_minimal_ghost_button(_mode_era_button, Color(1.0, 0.76, 0.28, 1.0) if not m_all else Color(0.36, 0.88, 1.0, 1.0), not m_all, 12)

	if _mode_next_button != null:
		_apply_primary_cta_style(_mode_next_button, next_accent, true)

func _refresh_heat_chips() -> void:
	var heat_lv: int = RunConfig.get_heat_level()
	var bonus_pct: int = int(roundf((RunConfig.get_heat_gold_multiplier() - 1.0) * 100.0))
	if heat_badge_label != null:
		heat_badge_label.text = "🔥 HEAT Lv.%d · 金币 +%d%%" % [heat_lv, bonus_pct]
		heat_badge_label.add_theme_color_override(
			&"font_color",
			Color(1.0, 0.92, 0.50, 1.0) if heat_lv > 0 else Color(0.86, 0.92, 1.0, 0.95)
		)
	if _heat_badge_pill != null:
		var pill_bg: Color = Color(0.32, 0.12, 0.08, 0.96) if heat_lv > 0 else Color(0.09, 0.13, 0.24, 0.94)
		var pill_bd: Color = Color(1.0, 0.64, 0.20, 0.98) if heat_lv > 0 else Color(0.42, 0.56, 0.82, 0.75)
		var pill_sb: StyleBoxFlat = _make_glass_style(pill_bg, pill_bd, 2 if heat_lv > 0 else 1, 16, 16.0, 6.0)
		if heat_lv > 0:
			pill_sb.shadow_color = Color(1.0, 0.50, 0.14, 0.44)
			pill_sb.shadow_size = 14
		_heat_badge_pill.add_theme_stylebox_override(&"panel", pill_sb)

	if _heat_modal_recap_label != null:
		var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
		var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
		var mode_part: String = "%s · %s" % [RunConfig.get_duration_short_label(), RunConfig.get_gameplay_mode_short_label()]
		_heat_modal_recap_label.text = "已选配置：%s  ·  %s  ·  %s" % [
			String(ccfg.get("name", "蝴蝶忍")),
			_short_stage_name(_preview_stage, String(scfg.get("name", ""))),
			mode_part,
		]

	if _heat_clear_button != null:
		_heat_clear_button.disabled = (heat_lv == 0)
		_heat_clear_button.modulate.a = 1.0 if heat_lv > 0 else 0.45

	for spec: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var aid: String = String(spec.get("id", ""))
		if not _heat_card_widgets.has(aid):
			continue
		var info: Dictionary = _heat_card_widgets[aid] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var name_l: Label = info.get("name", null) as Label
		var desc_l: Label = info.get("desc_label", null) as Label
		var dot_l: Label = info.get("dot", null) as Label
		var sub_l: Label = info.get("sub", null) as Label
		var accent: Color = info.get("accent", Color(1.0, 0.56, 0.36, 1.0)) as Color
		var active: bool = RunConfig.has_heat_affix(aid)
		_apply_tactical_card_button_style(btn, accent, active, 11)
		if stripe != null:
			stripe.color = accent if active else Color(accent.r, accent.g, accent.b, 0.46)
		if name_l != null:
			name_l.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.92, 0.96, 1.0, 0.96))
		if desc_l != null:
			desc_l.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 0.96) if active else Color(0.76, 0.83, 0.95, 0.88))
		if dot_l != null:
			dot_l.text = "✓ 已启用" if active else "○ 未启用"
			dot_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.25) if active else Color(0.58, 0.66, 0.82, 0.78))
		if sub_l != null:
			sub_l.text = "+25% 金币"
			sub_l.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.42, 1.0) if active else Color(0.84, 0.82, 0.68, 0.82))
	_refresh_heat_desc_label()

func _refresh_heat_desc_label() -> void:
	if _heat_desc_label == null:
		return
	if not _hovered_heat_id.is_empty() and _heat_card_widgets.has(_hovered_heat_id):
		var hinfo: Dictionary = _heat_card_widgets[_hovered_heat_id] as Dictionary
		_heat_desc_label.text = String(hinfo.get("desc", ""))
		_heat_desc_label.add_theme_color_override(&"font_color", Color(1.0, 0.93, 0.68, 1.0))
		return
	var heat_lv: int = RunConfig.get_heat_level()
	if heat_lv > 0:
		var last_id: String = RunConfig.selected_heat_affixes[RunConfig.selected_heat_affixes.size() - 1]
		if _heat_card_widgets.has(last_id):
			var linfo: Dictionary = _heat_card_widgets[last_id] as Dictionary
			_heat_desc_label.text = "已激活 %d 项词缀 · %s" % [heat_lv, String(linfo.get("desc", ""))]
			_heat_desc_label.add_theme_color_override(&"font_color", Color(1.0, 0.84, 0.56, 0.96))
			return
	_heat_desc_label.text = "点击下方词缀自由叠加挑战难度（可不选直接开打）· 每启用 1 项结算金币额外 +25%"
	_heat_desc_label.add_theme_color_override(&"font_color", Color(0.78, 0.85, 0.96, 0.88))

func _on_heat_chip_hovered(affix_id: String) -> void:
	_hovered_heat_id = affix_id
	_refresh_heat_desc_label()

func _on_heat_chip_unhovered(affix_id: String) -> void:
	if _hovered_heat_id == affix_id:
		_hovered_heat_id = ""
		_refresh_heat_desc_label()

func _refresh_brief_summary() -> void:
	var ccfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
	var heat_lv: int = RunConfig.get_heat_level()
	var era_suffix: String = "  ·  🗓 %s" % RunConfig.get_stage_era_summary(_preview_stage)
	var heat_suffix: String = "  ·  HEAT Lv.%d" % heat_lv if heat_lv > 0 else ""
	brief_hint_label.text = "%s  ·  %s  ·  %s · %s%s%s" % [
		String(ccfg.get("name", "蝴蝶忍")),
		_short_stage_name(_preview_stage, String(scfg.get("name", ""))),
		RunConfig.get_duration_short_label(),
		RunConfig.get_gameplay_mode_short_label(),
		era_suffix,
		heat_suffix,
	]

func _refresh_era_modal() -> void:
	if _era_modal_panel == null:
		return
	var stage_accent: Color = _stage_palette_accent(_preview_stage)
	var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
	var stage_name: String = _short_stage_name(_preview_stage, String(scfg.get("name", "")))
	var all_relics_total: int = LevelUpManager.get_default_relics().size()
	var allowed_relics: Array[RelicData] = LevelUpManager.get_allowed_relics_for_stage(_preview_stage)
	var is_all_eras: bool = RunConfig.is_stage_all_eras_enabled(_preview_stage)
	var selected_eras: Array[StringName] = RunConfig.get_stage_selected_eras(_preview_stage)

	_era_modal_panel.add_theme_stylebox_override(&"panel", _make_modal_shell_style(stage_accent))
	if _era_modal_title_label != null:
		_era_modal_title_label.text = "🗓 %s · 技能年份池设置" % stage_name

	# 顶部三地图快捷切换胶囊
	for sid: RunConfig.StageId in RunConfig.ALL_PLAYABLE_STAGE_IDS:
		if not _era_stage_switch_buttons.has(int(sid)):
			continue
		var sw_btn: Button = _era_stage_switch_buttons[int(sid)] as Button
		var is_cur_map: bool = (sid == _preview_stage)
		var map_custom: bool = not RunConfig.is_stage_all_eras_enabled(sid)
		var base_name: String = "01 写字楼"
		if sid == RunConfig.StageId.STAGE2_SERVER_ROOM:
			base_name = "02 机房"
		elif sid == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			base_name = "03 春节城"
		sw_btn.text = ("%s ●" % base_name) if map_custom else base_name
		_apply_minimal_ghost_button(sw_btn, _stage_palette_accent(sid), is_cur_map, 10)

	# 生效技能数胶囊
	if _era_count_label != null:
		_era_count_label.text = "已启用 %d / %d 技能" % [allowed_relics.size(), all_relics_total]
		_era_count_label.add_theme_color_override(
			&"font_color",
			Color(1.0, 0.92, 0.46, 1.0) if not is_all_eras else Color(0.56, 0.96, 1.0, 1.0)
		)
	if _era_count_pill != null:
		var p_bg: Color = Color(0.28, 0.16, 0.06, 0.95) if not is_all_eras else Color(0.08, 0.14, 0.26, 0.94)
		var p_bd: Color = Color(1.0, 0.76, 0.28, 0.96) if not is_all_eras else Color(0.38, 0.84, 1.0, 0.80)
		_era_count_pill.add_theme_stylebox_override(&"panel", _make_glass_style(p_bg, p_bd, 2 if not is_all_eras else 1, 14, 14.0, 6.0))

	# 提示文字与快捷按钮状态
	if _era_status_hint_label != null:
		if not _era_last_warning_text.is_empty():
			_era_status_hint_label.text = _era_last_warning_text
			_era_status_hint_label.add_theme_color_override(&"font_color", Color(1.0, 0.74, 0.34, 1.0))
		else:
			_era_status_hint_label.text = "当前地图：%s（%s）· 各图独立保存，点击年份卡自由开关" % [stage_name, RunConfig.get_stage_era_summary(_preview_stage)]
			_era_status_hint_label.add_theme_color_override(&"font_color", Color(0.78, 0.88, 0.98, 0.92))

	if _era_all_button != null:
		_apply_minimal_ghost_button(_era_all_button, Color(0.36, 0.92, 1.0, 1.0), is_all_eras, 10)

	for spec: Dictionary in RunConfig.MEME_ERA_CATALOG:
		var era_id: StringName = spec.get("id", &"") as StringName
		var accent: Color = spec.get("accent", Color(0.36, 0.88, 1.0, 1.0)) as Color
		var is_single_active: bool = (selected_eras.size() == 1 and selected_eras[0] == era_id)
		if _era_single_buttons.has(era_id):
			var s_btn: Button = _era_single_buttons[era_id] as Button
			_apply_minimal_ghost_button(s_btn, accent, is_single_active, 9)

		if not _era_card_widgets.has(era_id):
			continue
		var enabled: bool = RunConfig.is_era_enabled_for_stage(_preview_stage, era_id)
		var info: Dictionary = _era_card_widgets[era_id] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var range_l: Label = info.get("range", null) as Label
		var state_l: Label = info.get("state", null) as Label
		var title_l: Label = info.get("title", null) as Label
		var desc_l: Label = info.get("desc", null) as Label
		var cnt_l: Label = info.get("count", null) as Label
		_apply_tactical_card_button_style(btn, accent, enabled, 12)
		if stripe != null:
			stripe.color = accent if enabled else Color(accent.r, accent.g, accent.b, 0.30)
		if range_l != null:
			range_l.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if enabled else Color(0.64, 0.70, 0.82, 0.76))
		if state_l != null:
			state_l.text = "✓ 已启用" if enabled else "○ 已关闭"
			state_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.25) if enabled else Color(0.54, 0.60, 0.74, 0.72))
		if title_l != null:
			title_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.28) if enabled else Color(0.60, 0.66, 0.78, 0.74))
		if desc_l != null:
			desc_l.add_theme_color_override(&"font_color", Color(0.90, 0.95, 1.0, 0.90) if enabled else Color(0.56, 0.62, 0.74, 0.68))
		if cnt_l != null:
			cnt_l.add_theme_color_override(&"font_color", Color(1.0, 0.90, 0.48, 0.98) if enabled else Color(0.56, 0.62, 0.74, 0.68))

	# 底栏三图配置总览与确认按钮
	if _era_footer_overview_label != null:
		var parts: PackedStringArray = PackedStringArray()
		parts.append("写字楼: %s" % RunConfig.get_stage_era_summary(RunConfig.StageId.STAGE1_CYBER_OFFICE))
		parts.append("机房: %s" % RunConfig.get_stage_era_summary(RunConfig.StageId.STAGE2_SERVER_ROOM))
		parts.append("春节城: %s" % RunConfig.get_stage_era_summary(RunConfig.StageId.STAGE3_NEW_YEAR_CITY))
		_era_footer_overview_label.text = "各地图独立池  |  " + "   ·   ".join(parts)
	if _era_confirm_button != null:
		_apply_primary_cta_style(_era_confirm_button, stage_accent, true)

	# 仅当弹窗处于打开态时重建实时技能预览卡片网格，避免选图滑动时无谓创建节点
	if _popup_stage == PopupStage.ERA_SELECT:
		_rebuild_era_preview_grid(allowed_relics)

func _rebuild_era_preview_grid(allowed_relics: Array[RelicData]) -> void:
	if _era_preview_grid == null:
		return
	for child: Node in _era_preview_grid.get_children():
		child.free()

	var skill_cnt: int = 0
	var passive_cnt: int = 0
	var sorted_items: Array[RelicData] = allowed_relics.duplicate()
	sorted_items.sort_custom(_compare_preview_relics)

	for r: RelicData in sorted_items:
		var is_skill: bool = String(r.id).begins_with("S")
		if is_skill:
			skill_cnt += 1
		else:
			passive_cnt += 1
		_era_preview_grid.add_child(_make_era_preview_card(r, is_skill))

	if _era_preview_header_label != null:
		_era_preview_header_label.text = "🎴 本地图生效技能预览（绝技 %d · 遗物 %d · 共 %d 项）" % [skill_cnt, passive_cnt, sorted_items.size()]

func _compare_preview_relics(a: RelicData, b: RelicData) -> bool:
	var a_skill: int = 0 if String(a.id).begins_with("S") else 1
	var b_skill: int = 0 if String(b.id).begins_with("S") else 1
	if a_skill != b_skill:
		return a_skill < b_skill
	if a.meme_year != b.meme_year:
		return a.meme_year > b.meme_year
	return String(a.id) < String(b.id)

func _make_era_preview_card(r: RelicData, is_skill: bool) -> PanelContainer:
	var era_info: Dictionary = RunConfig.get_meme_era_info(r.meme_era)
	var era_accent: Color = era_info.get("accent", Color(0.46, 0.86, 1.0, 1.0)) as Color

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(0.0, 64.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		&"panel",
		_make_glass_style(Color(0.075, 0.098, 0.185, 0.96), Color(era_accent.r, era_accent.g, era_accent.b, 0.42), 1, 10, 8.0, 6.0)
	)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 9)
	card.add_child(hbox)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(48.0, 48.0)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_frame.add_theme_stylebox_override(
		&"panel",
		_make_glass_style(Color(0.04, 0.05, 0.10, 0.96), Color(era_accent.r, era_accent.g, era_accent.b, 0.65), 1, 8, 2.0, 2.0)
	)
	hbox.add_child(icon_frame)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(42.0, 42.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = PlaceholderArt.resolve_item_icon(r.id, r.rarity, r.icon)
	icon_frame.add_child(icon_rect)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override(&"separation", 3)
	hbox.add_child(text_col)

	var tag_row: HBoxContainer = HBoxContainer.new()
	tag_row.add_theme_constant_override(&"separation", 6)
	text_col.add_child(tag_row)

	var year_lbl: Label = Label.new()
	year_lbl.text = "[%d]" % r.meme_year if r.meme_year > 0 else "[通用]"
	year_lbl.add_theme_font_size_override(&"font_size", 11)
	year_lbl.add_theme_color_override(&"font_color", era_accent.lerp(Color.WHITE, 0.18))
	tag_row.add_child(year_lbl)

	var kind_lbl: Label = Label.new()
	kind_lbl.text = "自动绝技" if is_skill else "梗图遗物"
	kind_lbl.add_theme_font_size_override(&"font_size", 11)
	kind_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.36, 0.92) if is_skill else Color(0.76, 0.66, 1.0, 0.90))
	tag_row.add_child(kind_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.text = r.display_name if not r.display_name.is_empty() else String(r.id)
	name_lbl.add_theme_font_size_override(&"font_size", 13)
	name_lbl.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 0.98))
	text_col.add_child(name_lbl)

	return card

func _on_era_card_clicked(era_id: StringName) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	toggle_preview_stage_era(era_id)

func _on_era_single_clicked(era_id: StringName) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	select_single_preview_stage_era(era_id)

func _on_era_modal_switch_stage(sid: RunConfig.StageId) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_era_last_warning_text = ""
	focus_stage(sid, false)

func _on_carousel_gui_input(event: InputEvent, step: SelectStep) -> void:
	if not _is_open or step != _active_step or _popup_stage != PopupStage.NONE:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_step_carousel(step, -1)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_step_carousel(step, 1)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_step = step
				_drag_total_abs_dx = 0.0
				_drag_velocity_x = 0.0
				_last_drag_msec = Time.get_ticks_msec()
			elif _is_dragging and _drag_step == step:
				_is_dragging = false
				if _drag_total_abs_dx < DRAG_CLICK_THRESHOLD_PX:
					var stage_ctrl: Control = char_carousel_stage if step == SelectStep.CHARACTER else stage_carousel_stage
					var card_w: float = CHAR_CARD_SIZE.x if step == SelectStep.CHARACTER else STAGE_CARD_SIZE.x
					var dx_center: float = mb.position.x - stage_ctrl.size.x * 0.5
					if dx_center < -card_w * 0.52:
						_step_carousel(step, -1)
					elif dx_center > card_w * 0.52:
						_step_carousel(step, 1)
					elif step == SelectStep.STAGE:
						_on_stage_confirm_pressed()
				else:
					finish_carousel_drag(_drag_velocity_x, false, int(step))
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _is_dragging and _drag_step == step:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var now_ms: int = Time.get_ticks_msec()
		var dt_s: float = maxf(float(now_ms - _last_drag_msec) * 0.001, 0.004)
		_last_drag_msec = now_ms
		_drag_total_abs_dx += absf(mm.relative.x)
		_drag_velocity_x = lerpf(_drag_velocity_x, mm.relative.x / dt_s, 0.45)
		drag_carousel_by(mm.relative.x, int(step))
		get_viewport().set_input_as_handled()

func _step_carousel(step: SelectStep, delta_dir: int) -> void:
	if delta_dir == 0:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if step == SelectStep.CHARACTER:
		_char_target_scroll = roundf(_char_target_scroll) + float(delta_dir)
		_sync_preview_from_char_scroll(true)
	else:
		if _stage_cards.size() <= 2:
			var next_idx: int = posmod(int(roundf(_stage_target_scroll)) + delta_dir, maxi(_stage_cards.size(), 1))
			_stage_target_scroll = float(next_idx)
		else:
			_stage_target_scroll = roundf(_stage_target_scroll) + float(delta_dir)
		_sync_preview_from_stage_scroll(true)

func _sync_preview_from_char_scroll(use_target: bool) -> void:
	if _char_cards.is_empty():
		return
	var n: int = _char_cards.size()
	var ref_val: float = _char_target_scroll if use_target else _char_scroll
	var idx: int = posmod(int(roundf(ref_val)), n)
	var cid: RunConfig.CharacterId = _char_cards[idx].char_id
	if _preview_character != cid:
		_ju_fufu_preview_pose = 0
		_preview_character = cid
		var ckey: String = RunConfig.get_character_key(cid)
		if SaveManager.is_character_unlocked(ckey):
			RunConfig.selected_character = cid
		refresh_view()

func _sync_preview_from_stage_scroll(use_target: bool) -> void:
	if _stage_cards.is_empty():
		return
	var n: int = _stage_cards.size()
	var ref_val: float = _stage_target_scroll if use_target else _stage_scroll
	var idx: int = posmod(int(roundf(ref_val)), n)
	var sid: RunConfig.StageId = _stage_cards[idx].stage_id
	if _preview_stage != sid:
		_preview_stage = sid
		var skey: String = RunConfig.get_stage_key(sid)
		if SaveManager.is_stage_unlocked(skey):
			RunConfig.selected_stage = sid
		refresh_view()

func _on_top_back_pressed() -> void:
	if _popup_stage == PopupStage.ERA_SELECT:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		close_era_popup()
	elif _popup_stage == PopupStage.HEAT_SELECT:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		open_mode_popup()
	elif _popup_stage == PopupStage.MODE_SELECT:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		close_popups()
	elif _active_step == SelectStep.STAGE:
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		show_step(SelectStep.CHARACTER)
	else:
		hide_loadout()

func _on_char_primary_pressed() -> void:
	var cfg: Dictionary = RunConfig.get_character_config(_preview_character)
	var ckey: String = String(cfg.get("key", ""))
	if SaveManager.is_character_unlocked(ckey):
		RunConfig.selected_character = _preview_character
		AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
		show_step(SelectStep.STAGE)
		return
	var cost: int = int(cfg.get("unlock_cost", 0))
	if SaveManager.try_unlock_character(ckey, cost):
		RunConfig.selected_character = _preview_character
		AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.03)
		refresh_view()

func _on_stage_confirm_pressed() -> void:
	var skey: String = RunConfig.get_stage_key(_preview_stage)
	if not SaveManager.is_stage_unlocked(skey):
		var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
		var cost: int = int(scfg.get("unlock_cost", 0))
		if SaveManager.try_unlock_stage(skey, cost):
			RunConfig.selected_stage = _preview_stage
			AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.03)
			refresh_view()
		return
	RunConfig.selected_stage = _preview_stage
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	open_mode_popup()

func _on_stage_primary_pressed() -> void:
	var skey: String = RunConfig.get_stage_key(_preview_stage)
	if not SaveManager.is_stage_unlocked(skey):
		var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
		var cost: int = int(scfg.get("unlock_cost", 0))
		if SaveManager.try_unlock_stage(skey, cost):
			RunConfig.selected_stage = _preview_stage
			AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.0, 0.03)
			refresh_view()
		return
	RunConfig.selected_stage = _preview_stage
	_ensure_valid_selection()
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.0, 0.03)
	_set_popup_stage(PopupStage.NONE, false)
	_is_open = false
	_is_dragging = false
	root_control.visible = false
	launch_requested.emit()

func _on_duration_selected(dur: RunConfig.RunDuration) -> void:
	RunConfig.set_duration(dur)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_gameplay_mode_selected(gmode: RunConfig.GameplayMode) -> void:
	RunConfig.set_gameplay_mode(gmode)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_mode_selected(mode: RunConfig.StageMode) -> void:
	RunConfig.set_mode(mode)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_heat_chip_toggled(affix_id: String) -> void:
	RunConfig.toggle_heat_affix(affix_id)
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	refresh_view()

func _on_bg_draw() -> void:
	var sz: Vector2 = bg_canvas.size
	bg_canvas.draw_line(Vector2(68.0, 88.0), Vector2(sz.x - 68.0, 88.0), Color(1.0, 1.0, 1.0, 0.08), 1.0, true)

func _on_char_carousel_bg_draw() -> void:
	_draw_stage_spotlight(char_carousel_canvas, _cur_char_accent)

func _on_stage_carousel_bg_draw() -> void:
	_draw_stage_spotlight(stage_carousel_canvas, _stage_palette_accent(_preview_stage))

func _draw_stage_spotlight(canvas: Control, accent: Color) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.50)
	var pulse: float = 0.5 + 0.5 * sin(_phase * 1.8)
	for step_i: int in range(6):
		var frac: float = float(step_i + 1) / 6.0
		var rx: float = lerpf(280.0, 95.0, frac)
		var alpha: float = (0.011 + 0.008 * frac) * (0.88 + 0.12 * pulse)
		canvas.draw_circle(center, rx, Color(accent.r, accent.g, accent.b, alpha))
	# 中央卡脚底柔和椭圆形舞台倒影光环
	var base_y: float = sz.y * 0.91
	canvas.draw_set_transform(Vector2(center.x, base_y), 0.0, Vector2(1.0, 0.16))
	canvas.draw_circle(Vector2.ZERO, 210.0, Color(0.0, 0.0, 0.0, 0.28))
	canvas.draw_arc(Vector2.ZERO, 215.0, 0.0, TAU, 56, Color(accent.r, accent.g, accent.b, 0.28), 1.4, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_char_card_art_draw(canvas: Control, cid: RunConfig.CharacterId, accent: Color) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.45)
	var is_focus: bool = cid == _preview_character
	var boost: float = 1.0 if is_focus else 0.40
	for s_i: int in range(5):
		var t: float = float(s_i + 1) / 5.0
		canvas.draw_circle(center, lerpf(145.0, 48.0, t), Color(accent.r, accent.g, accent.b, 0.024 * boost))
	canvas.draw_arc(center, 112.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.06 * boost), 1.0, true)
	if is_focus:
		var a0: float = _phase * 0.42
		canvas.draw_arc(center, 112.0, a0, a0 + 1.10, 24, Color(accent.r, accent.g, accent.b, 0.55), 1.8, true)

func _on_stage_card_art_draw(canvas: Control, sid: RunConfig.StageId, accent: Color) -> void:
	var sz: Vector2 = canvas.size
	var is_focus: bool = sid == _preview_stage
	var boost: float = 1.0 if is_focus else 0.45
	# 顶部柔和氛围色光晕
	for s_i: int in range(5):
		var t: float = float(s_i + 1) / 5.0
		canvas.draw_circle(Vector2(sz.x * 0.5, sz.y * 0.36), lerpf(185.0, 56.0, t), Color(accent.r, accent.g, accent.b, 0.026 * boost))

	if sid == RunConfig.StageId.STAGE1_CYBER_OFFICE:
		var heights: Array[float] = [0.34, 0.56, 0.42, 0.68, 0.48, 0.60, 0.38]
		var bw: float = (sz.x - 32.0) / float(heights.size())
		for i: int in range(heights.size()):
			var bh: float = sz.y * 0.44 * heights[i]
			var bx: float = 16.0 + float(i) * bw
			canvas.draw_rect(Rect2(bx + 2.0, sz.y * 0.66 - bh, bw - 5.0, bh), Color(0.05, 0.06, 0.13, 0.58 * boost), true)
			if i % 2 == 1:
				canvas.draw_rect(Rect2(bx + 8.0, sz.y * 0.66 - bh + 12.0, 7.0, 3.0), Color(0.98, 0.84, 0.44, 0.44 * boost), true)
	elif sid == RunConfig.StageId.STAGE2_SERVER_ROOM:
		for r_i: int in range(4):
			var ly: float = sz.y * (0.24 + float(r_i) * 0.13)
			canvas.draw_line(Vector2(20.0, ly), Vector2(sz.x - 20.0, ly), Color(accent.r, accent.g, accent.b, 0.16 * boost), 1.0, true)
			var dx: float = 24.0 + fmod(_phase * (52.0 + float(r_i) * 16.0) + float(r_i) * 65.0, maxf(sz.x - 48.0, 40.0))
			canvas.draw_circle(Vector2(dx, ly), 2.6, Color(accent.r, accent.g, accent.b, 0.72 * boost))
	elif sid == RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
		# 赛博春节牌楼剪影 + 双侧红灯笼 + 漂浮暖金烟火光斑
		var roof_pts: PackedVector2Array = PackedVector2Array([
			Vector2(24.0, sz.y * 0.62),
			Vector2(48.0, sz.y * 0.48),
			Vector2(sz.x - 48.0, sz.y * 0.48),
			Vector2(sz.x - 24.0, sz.y * 0.62),
		])
		canvas.draw_colored_polygon(roof_pts, Color(0.24, 0.05, 0.06, 0.62 * boost))
		canvas.draw_line(Vector2(34.0, sz.y * 0.54), Vector2(sz.x - 34.0, sz.y * 0.54), Color(1.0, 0.82, 0.26, 0.55 * boost), 2.2, true)
		for lx_f: float in [0.18, 0.82]:
			var sway: float = sin(_phase * 1.9 + lx_f * 5.0) * 3.5
			var lc: Vector2 = Vector2(sz.x * lx_f + sway, sz.y * 0.26)
			canvas.draw_line(Vector2(sz.x * lx_f, 10.0), lc + Vector2(0.0, -14.0), Color(1.0, 0.82, 0.26, 0.58 * boost), 1.6, true)
			canvas.draw_circle(lc, 24.0, Color(1.0, 0.44, 0.16, 0.16 * boost))
			canvas.draw_circle(lc, 12.0, Color(0.92, 0.14, 0.16, 0.82 * boost))
			canvas.draw_arc(lc, 12.0, 0.0, TAU, 16, Color(1.0, 0.82, 0.26, 0.72 * boost), 1.6, true)
		for f_i: int in range(6):
			var fx: float = sz.x * (0.14 + float(f_i) * 0.145) + sin(_phase * 1.4 + float(f_i) * 1.9) * 8.0
			var fy: float = sz.y * (0.20 + float(f_i % 3) * 0.15) + cos(_phase * 1.2 + float(f_i)) * 6.0
			var fa: float = (0.38 + 0.54 * (0.5 + 0.5 * sin(_phase * 2.5 + float(f_i) * 1.7))) * boost
			canvas.draw_circle(Vector2(fx, fy), 2.6, Color(1.0, 0.86, 0.34, fa))
	else:
		for l_i: int in range(5):
			var lx: float = sz.x * (0.14 + float(l_i) * 0.18)
			var ly: float = sz.y * (0.64 - float(l_i % 2) * 0.08)
			canvas.draw_circle(Vector2(lx, ly), 34.0, Color(0.14, 0.44, 0.24, 0.22 * boost))
		for f_i: int in range(6):
			var fx: float = sz.x * (0.15 + float(f_i) * 0.14) + sin(_phase * 1.3 + float(f_i) * 1.8) * 9.0
			var fy: float = sz.y * (0.24 + float(f_i % 3) * 0.15) + cos(_phase * 1.1 + float(f_i)) * 6.0
			var fa: float = (0.36 + 0.56 * (0.5 + 0.5 * sin(_phase * 2.3 + float(f_i) * 2.0))) * boost
			canvas.draw_circle(Vector2(fx, fy), 2.4, Color(0.98, 0.90, 0.46, fa))

func _on_stat_bars_draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null or _stat_rows.is_empty():
		return
	var sz: Vector2 = stat_bars_canvas.size
	var col_gap: float = 26.0
	var col_w: float = maxf((sz.x - col_gap) * 0.5, 120.0)
	var row_h: float = 32.0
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

		stat_bars_canvas.draw_string(font, Vector2(x0, y0 + 12.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.70, 0.76, 0.86, 0.78))
		stat_bars_canvas.draw_string(font, Vector2(x0, y0 + 12.0), val_txt, HORIZONTAL_ALIGNMENT_RIGHT, col_w, 12, Color(0.95, 0.97, 1.0, 0.94))

		var bar_y: float = y0 + 20.0
		stat_bars_canvas.draw_rect(Rect2(x0, bar_y, col_w, 3.5), Color(1.0, 1.0, 1.0, 0.09), true)
		var fill_w: float = maxf(col_w * clampf(ratio, 0.04, 1.0), 4.0)
		stat_bars_canvas.draw_rect(Rect2(x0, bar_y, fill_w, 3.5), Color(col.r, col.g, col.b, 0.88), true)
		stat_bars_canvas.draw_circle(Vector2(x0 + fill_w, bar_y + 1.75), 2.6, Color(1.0, 1.0, 1.0, 0.90))

func _on_sheen_draw(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var x_pos: float = fmod(_phase * 185.0, sz.x + 240.0) - 120.0
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(x_pos, 0.0),
		Vector2(x_pos + 62.0, 0.0),
		Vector2(x_pos + 22.0, sz.y),
		Vector2(x_pos - 40.0, sz.y),
	])
	canvas.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, 0.18))

func _ensure_valid_selection() -> void:
	RunConfig.sanitize_selected_stage()
	if not SaveManager.is_character_unlocked(RunConfig.get_character_key(RunConfig.selected_character)):
		RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	if not SaveManager.is_stage_unlocked(RunConfig.get_stage_key(RunConfig.selected_stage)):
		RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE

func _find_char_index(cid: RunConfig.CharacterId) -> int:
	for cv: _CharCardView in _char_cards:
		if cv.char_id == cid:
			return cv.index
	return 0

func _find_stage_index(sid: RunConfig.StageId) -> int:
	for sv: _StageCardView in _stage_cards:
		if sv.stage_id == sid:
			return sv.index
	return 0

func _get_character_pose_texture(cid: RunConfig.CharacterId, pose_index: int) -> Texture2D:
	match pose_index:
		1:
			return PlaceholderArt.get_character_sprite(int(cid), 2)
		2:
			return PlaceholderArt.get_character_dash_texture(int(cid))
		3:
			return PlaceholderArt.get_character_ult_texture(int(cid))
		_:
			return PlaceholderArt.get_character_sprite(int(cid), 0)

func _get_ju_fufu_pose_texture(pose_index: int) -> Texture2D:
	return _get_character_pose_texture(RunConfig.CharacterId.JU_FUFU, pose_index)

func _character_editorial_code(cid: RunConfig.CharacterId) -> String:
	match cid:
		RunConfig.CharacterId.JUAN_AQIANG:
			return "02 // BOCCHI"
		RunConfig.CharacterId.CYBER_MONK:
			return "03 // HOSHINO"
		RunConfig.CharacterId.JU_FUFU:
			return "04 // FUFU"
		_:
			return "01 // SHINOBU"

func _stage_palette_accent(sid: RunConfig.StageId) -> Color:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return Color(0.42, 0.86, 0.96, 1.0)
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			return Color(1.0, 0.40, 0.30, 1.0)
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
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			return "赛博春节不夜城"
		RunConfig.StageId.STAGE3_NAILONG_ARENA:
			return "奶龙雨林广场"
		_:
			return fallback

func _short_stage_gimmick(sid: RunConfig.StageId) -> String:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return "量子超频塔 · 光纤传送门 · 热力喷口"
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			return "6大新春建筑 · 赛博舞龙 · 孔明灯许愿"
		_:
			return "996打卡连签 · 咖啡爆破 · 弹跳踏板"

func _stage_boss_texture(sid: RunConfig.StageId) -> Texture2D:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
		RunConfig.StageId.STAGE3_NEW_YEAR_CITY:
			return PlaceholderArtEnemiesExt.get_boss_nian_texture()
		_:
			return PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()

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
				"icon_id": &"W01",
				"weapon_text": "初始武装  折叠机械太刀 Lv.2",
				"passive_text": "最大生命 +35 · 拾取半径 +35% · 范围 +20%",
			}
		RunConfig.CharacterId.JU_FUFU:
			return {
				"icon_id": &"S04_HUPOWANG",
				"weapon_text": "初始武装  折叠机械太刀 Lv.2 + 一切献给虎破王",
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
				{"label": "移速", "value": "280", "ratio": 0.76, "color": Color(0.46, 0.84, 1.0, 1.0)},
				{"label": "范围", "value": "+20%", "ratio": 0.92, "color": Color(1.0, 0.64, 0.82, 1.0)},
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

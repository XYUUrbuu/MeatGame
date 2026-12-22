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
var _gemini_forge_button: Button = null
var _gemini_forge_modal: GeminiForgeModal = null
var _mode_weapon_pure_button: Button = null
var _mode_boss_rush_button: Button = null
var _mode_card_widgets: Dictionary = {}
var _heat_card_widgets: Dictionary = {}
var _mode_desc_label: Label = null
var _heat_desc_label: Label = null
var _heat_badge_pill: PanelContainer = null
var _hovered_heat_id: String = ""
var _step_tween: Tween = null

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
	mode_quick_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.QUICK_3M))
	mode_standard_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.STANDARD_10M))
	_build_extra_mode_buttons()
	_upgrade_tactical_command_dock()

	if not SaveManager.data_changed.is_connected(refresh_view):
		SaveManager.data_changed.connect(refresh_view)

	_build_pose_preview_bar()
	_build_gemini_forge_entry()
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

	# 4. 当前步的轻度呼吸动画重绘
	if _active_step == SelectStep.CHARACTER:
		char_carousel_canvas.queue_redraw()
		char_sheen_canvas.queue_redraw()
		for cv: _CharCardView in _char_cards:
			if cv.panel.visible and cv.bg_art_canvas != null:
				cv.bg_art_canvas.queue_redraw()
	else:
		stage_carousel_canvas.queue_redraw()
		launch_sheen_canvas.queue_redraw()
		for sv: _StageCardView in _stage_cards:
			if sv.panel.visible and sv.art_canvas != null:
				sv.art_canvas.queue_redraw()

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if _gemini_forge_modal != null and _gemini_forge_modal.is_open():
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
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
						_on_stage_primary_pressed()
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
	_apply_step_visibility(false)
	refresh_view()
	_snap_atmosphere_colors()
	root_control.visible = true
	_layout_char_cards()
	_layout_stage_cards()
	bg_canvas.queue_redraw()
	if _active_step == SelectStep.CHARACTER:
		char_primary_button.grab_focus()
	else:
		launch_button.grab_focus()

## 在「选择角色」与「选择地图」两个独立界面间平滑切换。
func show_step(step: SelectStep) -> void:
	_is_dragging = false
	_active_step = step
	_apply_step_visibility(true)
	refresh_view()
	_layout_char_cards()
	_layout_stage_cards()
	step_changed.emit(_active_step)
	if _is_open:
		if _active_step == SelectStep.CHARACTER:
			char_primary_button.grab_focus()
		else:
			launch_button.grab_focus()

func hide_loadout() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	_is_dragging = false
	root_control.visible = false
	closed.emit()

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

## 切换橘福福展台姿态预览（0=待机 / 1=奔跑 / 2=虎爪冲刺 / 3=奥义爆发）。
func set_ju_fufu_preview_pose(pose_index: int) -> void:
	_ju_fufu_preview_pose = clampi(pose_index, 0, 3)
	if _preview_character == RunConfig.CharacterId.JU_FUFU:
		_refresh_character_panel()

func get_ju_fufu_preview_pose() -> int:
	return _ju_fufu_preview_pose

func get_pose_preview_button_count() -> int:
	return _pose_preview_buttons.size()

func get_gemini_forge_modal() -> GeminiForgeModal:
	return _gemini_forge_modal

## 选中对局节奏模式（极速 3 分钟 / 标准 10 分钟 / 纯粹武器流 / 年终述职 Boss Rush），供 UI 与自动化测试共用。
func select_mode(mode: RunConfig.StageMode) -> void:
	_on_mode_selected(mode)

func get_boss_rush_mode_button() -> Button:
	return _mode_boss_rush_button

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
	_refresh_gemini_forge_button()
	_refresh_character_panel()
	_refresh_stage_panel()
	_refresh_mode_segments()
	_refresh_heat_chips()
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
	var dock_sb: StyleBoxFlat = StyleBoxFlat.new()
	dock_sb.bg_color = Color(0.045, 0.062, 0.125, 0.90)
	dock_sb.border_color = Color(0.32, 0.52, 0.86, 0.48)
	dock_sb.border_width_left = 1
	dock_sb.border_width_right = 1
	dock_sb.border_width_bottom = 1
	dock_sb.border_width_top = 2
	dock_sb.set_corner_radius_all(14)
	dock_sb.content_margin_left = 12.0
	dock_sb.content_margin_right = 12.0
	dock_sb.content_margin_top = 10.0
	dock_sb.content_margin_bottom = 10.0
	dock_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	dock_sb.shadow_size = 18
	dock_sb.shadow_offset = Vector2(0.0, 6.0)
	mode_track.add_theme_stylebox_override(&"panel", dock_sb)

func _build_extra_mode_buttons() -> void:
	if mode_quick_button == null:
		return
	var mode_hbox: HBoxContainer = mode_quick_button.get_parent() as HBoxContainer
	if mode_hbox == null:
		return
	_mode_weapon_pure_button = Button.new()
	_mode_weapon_pure_button.name = "ModeWeaponPureButton"
	_mode_weapon_pure_button.custom_minimum_size = Vector2(0.0, 68.0)
	_mode_weapon_pure_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_weapon_pure_button.text = ""
	_mode_weapon_pure_button.tooltip_text = "以武器与被动强化为主（绝技限 1 槽）！R21 子弹数+1 出现率大幅提升且上限升至 ×4 层！"
	_mode_weapon_pure_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.WEAPON_PURE))
	mode_hbox.add_child(_mode_weapon_pure_button)

	_mode_boss_rush_button = Button.new()
	_mode_boss_rush_button.name = "ModeBossRushButton"
	_mode_boss_rush_button.custom_minimum_size = Vector2(0.0, 68.0)
	_mode_boss_rush_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_boss_rush_button.text = ""
	_mode_boss_rush_button.tooltip_text = "开局武器 Lv.3 + 5 连精选抽 + 120 金币！连战强化版三王（DDL → AI核心 → 暴走奶龙）冲击 SSS 绩效评级！"
	_mode_boss_rush_button.pressed.connect(_on_mode_selected.bind(RunConfig.StageMode.BOSS_RUSH))
	mode_hbox.add_child(_mode_boss_rush_button)

func _upgrade_tactical_command_dock() -> void:
	var options_left: VBoxContainer = mode_track.get_parent().get_parent() as VBoxContainer
	if options_left == null:
		return
	# 1. 在 ModeTrack 上方插入清晰的「作战模式 // OPERATION MODE」战术标题栏与动态模式说明
	var mode_header_row: HBoxContainer = HBoxContainer.new()
	mode_header_row.name = "ModeSectionHeader"
	mode_header_row.add_theme_constant_override(&"separation", 12)
	var mode_title_l: Label = Label.new()
	mode_title_l.text = "⚔  作战模式  //  OPERATION MODE"
	mode_title_l.add_theme_font_size_override(&"font_size", 14)
	mode_title_l.add_theme_color_override(&"font_color", Color(0.58, 0.90, 1.0, 0.98))
	mode_header_row.add_child(mode_title_l)

	_mode_desc_label = Label.new()
	_mode_desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mode_desc_label.add_theme_font_size_override(&"font_size", 13)
	_mode_desc_label.add_theme_color_override(&"font_color", Color(0.84, 0.90, 1.0, 0.90))
	mode_header_row.add_child(_mode_desc_label)
	options_left.add_child(mode_header_row)
	options_left.move_child(mode_header_row, 0)

	# 2. 将 4 张模式按钮装潢成大气双行霓虹战术卡片（带左侧彩条 + 大字标题 + 副标 + 选中亮徽章）
	_decorate_mode_card(mode_quick_button, RunConfig.StageMode.QUICK_3M, "⚡ 极速试玩", "03:00  爽快直面Boss", Color(0.24, 0.92, 1.0, 1.0))
	_decorate_mode_card(mode_standard_button, RunConfig.StageMode.STANDARD_10M, "🔥 标准完整", "10:00  深度构筑发育", Color(0.74, 0.50, 1.0, 1.0))
	_decorate_mode_card(_mode_weapon_pure_button, RunConfig.StageMode.WEAPON_PURE, "⚔ 纯粹武器流", "04:00  武器被动·高率R21", Color(0.24, 0.96, 0.62, 1.0))
	_decorate_mode_card(_mode_boss_rush_button, RunConfig.StageMode.BOSS_RUSH, "👑 年终述职", "Boss Rush  三王车轮", Color(1.0, 0.80, 0.24, 1.0))

	# 3. 将 HeatBadgeLabel 搬迁到专属高对比「加班热度」战术头栏，并附带悬停/激活实时词缀效果解读条
	var heat_header_row: HBoxContainer = HBoxContainer.new()
	heat_header_row.name = "HeatSectionHeader"
	heat_header_row.add_theme_constant_override(&"separation", 12)

	var heat_title_l: Label = Label.new()
	heat_title_l.text = "🔥  加班热度  //  HEAT OVERCLOCK"
	heat_title_l.add_theme_font_size_override(&"font_size", 14)
	heat_title_l.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.34, 0.98))
	heat_header_row.add_child(heat_title_l)

	_heat_desc_label = Label.new()
	_heat_desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heat_desc_label.clip_text = true
	_heat_desc_label.add_theme_font_size_override(&"font_size", 13)
	_heat_desc_label.add_theme_color_override(&"font_color", Color(0.86, 0.91, 1.0, 0.88))
	_heat_desc_label.text = "点击下方词缀叠加挑战难度 · 每启用 1 项结算金币 +25%"
	heat_header_row.add_child(_heat_desc_label)

	_heat_badge_pill = PanelContainer.new()
	_heat_badge_pill.name = "HeatBadgePill"
	heat_header_row.add_child(_heat_badge_pill)
	if heat_badge_label != null and heat_badge_label.get_parent() != null:
		heat_badge_label.reparent(_heat_badge_pill, false)
	options_left.add_child(heat_header_row)
	options_left.move_child(heat_header_row, heat_chips_row.get_index())

	# 4. 为 HeatChipsRow 套上与 ModeTrack 呼应的深邃战术底框（暖琥珀顶边），让底部指挥台整体大气浑然一体
	var heat_track: PanelContainer = PanelContainer.new()
	heat_track.name = "HeatTrack"
	var heat_sb: StyleBoxFlat = StyleBoxFlat.new()
	heat_sb.bg_color = Color(0.048, 0.060, 0.120, 0.90)
	heat_sb.border_color = Color(0.92, 0.56, 0.24, 0.48)
	heat_sb.border_width_left = 1
	heat_sb.border_width_right = 1
	heat_sb.border_width_bottom = 1
	heat_sb.border_width_top = 2
	heat_sb.set_corner_radius_all(14)
	heat_sb.content_margin_left = 12.0
	heat_sb.content_margin_right = 12.0
	heat_sb.content_margin_top = 10.0
	heat_sb.content_margin_bottom = 10.0
	heat_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	heat_sb.shadow_size = 16
	heat_sb.shadow_offset = Vector2(0.0, 5.0)
	heat_track.add_theme_stylebox_override(&"panel", heat_sb)
	var heat_idx: int = heat_chips_row.get_index()
	options_left.add_child(heat_track)
	options_left.move_child(heat_track, heat_idx)
	heat_chips_row.reparent(heat_track, false)

func _decorate_mode_card(btn: Button, mode: RunConfig.StageMode, title_txt: String, sub_txt: String, accent: Color) -> void:
	if btn == null:
		return
	btn.text = ""
	btn.clip_contents = true
	btn.custom_minimum_size = Vector2(0.0, 68.0)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 14)
	margin.add_theme_constant_override(&"margin_right", 10)
	margin.add_theme_constant_override(&"margin_top", 8)
	margin.add_theme_constant_override(&"margin_bottom", 8)
	btn.add_child(margin)

	var stripe: ColorRect = ColorRect.new()
	stripe.anchor_bottom = 1.0
	stripe.offset_left = 0.0
	stripe.offset_top = 0.0
	stripe.offset_right = 5.0
	stripe.offset_bottom = 0.0
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.color = accent
	btn.add_child(stripe)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override(&"separation", 3)
	margin.add_child(vb)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_r)

	var t_lbl: Label = Label.new()
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override(&"font_size", 16)
	t_lbl.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
	t_lbl.text = title_txt
	top_r.add_child(t_lbl)

	var pill_l: Label = Label.new()
	pill_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_l.add_theme_font_size_override(&"font_size", 11)
	pill_l.text = "● 已选"
	top_r.add_child(pill_l)

	var s_lbl: Label = Label.new()
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override(&"font_size", 12)
	s_lbl.text = sub_txt
	vb.add_child(s_lbl)

	_mode_card_widgets[int(mode)] = {
		"btn": btn,
		"stripe": stripe,
		"title": t_lbl,
		"sub": s_lbl,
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

func _build_gemini_forge_entry() -> void:
	var top_bar: HBoxContainer = gold_pill.get_parent() as HBoxContainer
	if top_bar == null:
		return
	_gemini_forge_button = Button.new()
	_gemini_forge_button.name = "GeminiForgeButton"
	_gemini_forge_button.custom_minimum_size = Vector2(150.0, 40.0)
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
	if _is_open:
		if _active_step == SelectStep.CHARACTER:
			char_primary_button.grab_focus()
		else:
			launch_button.grab_focus()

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
		vb.offset_top = 18.0
		vb.offset_bottom = -20.0
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override(&"separation", 8)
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
	if heat_chips_row == null:
		return
	for child: Node in heat_chips_row.get_children():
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
		btn.custom_minimum_size = Vector2(0.0, 56.0)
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
		stripe.offset_right = 4.0
		stripe.offset_bottom = 0.0
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.color = accent
		btn.add_child(stripe)

		var mg: MarginContainer = MarginContainer.new()
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override(&"margin_left", 12)
		mg.add_theme_constant_override(&"margin_right", 10)
		mg.add_theme_constant_override(&"margin_top", 6)
		mg.add_theme_constant_override(&"margin_bottom", 6)
		btn.add_child(mg)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override(&"separation", 2)
		mg.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_r)

		var name_l: Label = Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.add_theme_font_size_override(&"font_size", 14)
		name_l.text = "%s %s" % [String(icons.get(aid, "🔥")), String(spec.get("short_label", aid))]
		top_r.add_child(name_l)

		var dot_l: Label = Label.new()
		dot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_l.add_theme_font_size_override(&"font_size", 12)
		dot_l.text = "○"
		top_r.add_child(dot_l)

		var sub_l: Label = Label.new()
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_l.add_theme_font_size_override(&"font_size", 11)
		sub_l.text = "+25% 金币"
		vb.add_child(sub_l)

		heat_chips_row.add_child(btn)
		_heat_buttons[aid] = btn
		_heat_card_widgets[aid] = {
			"btn": btn,
			"stripe": stripe,
			"name": name_l,
			"dot": dot_l,
			"sub": sub_l,
			"accent": accent,
			"desc": "%s：%s" % [String(spec.get("name", aid)), String(spec.get("desc", ""))],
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
		if cv.char_id == RunConfig.CharacterId.JU_FUFU:
			cv.art_rect.texture = _get_ju_fufu_pose_texture(_ju_fufu_preview_pose if cv.index == active_idx else 0)
		else:
			cv.art_rect.texture = PlaceholderArt.get_character_sprite(cv.char_id, 0)
		if cv.index == active_idx:
			focus_sprite_rect = cv.art_rect
		if c_unlocked:
			cv.badge_label.text = "已选" if RunConfig.selected_character == cv.char_id else "已解锁"
			cv.badge_label.add_theme_color_override(&"font_color", cv.accent if RunConfig.selected_character == cv.char_id else Color(0.72, 0.78, 0.88, 0.55))
		else:
			cv.badge_label.text = "%d G" % cv.unlock_cost
			cv.badge_label.add_theme_color_override(&"font_color", Color(0.98, 0.84, 0.44, 0.92))

	if _preview_character == RunConfig.CharacterId.JU_FUFU:
		pose_anchor.visible = true
		for i: int in range(_pose_preview_buttons.size()):
			_apply_minimal_ghost_button(_pose_preview_buttons[i], _focus_accent, i == _ju_fufu_preview_pose, 12)
	else:
		pose_anchor.visible = false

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
	for sv: _StageCardView in _stage_cards:
		var s_unlocked: bool = SaveManager.is_stage_unlocked(sv.stage_key)
		if s_unlocked:
			sv.badge_label.text = "已选定" if RunConfig.selected_stage == sv.stage_id else "已解锁"
			sv.badge_label.add_theme_color_override(&"font_color", sv.accent if RunConfig.selected_stage == sv.stage_id else Color(0.72, 0.78, 0.88, 0.55))
		else:
			sv.badge_label.text = "解锁 %d G" % sv.unlock_cost
			sv.badge_label.add_theme_color_override(&"font_color", Color(0.98, 0.84, 0.44, 0.92))

	var cur_key: String = RunConfig.get_stage_key(_preview_stage)
	var cur_unlocked: bool = SaveManager.is_stage_unlocked(cur_key)
	if RunConfig.is_boss_rush_mode():
		launch_button.text = "👑 迎 战 三 王 述 职"
		launch_button.disabled = false
		_apply_primary_cta_style(launch_button, Color(1.0, 0.82, 0.26, 1.0), true)
	elif RunConfig.is_weapon_pure_mode() and cur_unlocked:
		launch_button.text = "⚔ 武器流空降出击"
		launch_button.disabled = false
		_apply_primary_cta_style(launch_button, Color(0.28, 0.96, 0.66, 1.0), true)
	elif cur_unlocked:
		launch_button.text = "开 始 出 击"
		launch_button.disabled = false
		_apply_primary_cta_style(launch_button, stage_accent, true)
	else:
		var scfg: Dictionary = RunConfig.get_stage_config(_preview_stage)
		var cost: int = int(scfg.get("unlock_cost", 0))
		var can_buy: bool = SaveManager.total_gold >= cost
		launch_button.text = "解锁战场 · %d G" % cost
		launch_button.disabled = not can_buy
		_apply_primary_cta_style(launch_button, Color(0.98, 0.82, 0.36, 1.0), can_buy)

	stage_drag_hint.text = "←  左右拖动切换战场（%d / %d）  →" % [active_idx + 1, _stage_cards.size()]
	for i: int in range(_stage_dots.size()):
		var is_cur: bool = i == active_idx
		_stage_dots[i].custom_minimum_size = Vector2(28.0 if is_cur else 12.0, 3.0)
		_stage_dots[i].color = stage_accent if is_cur else Color(1.0, 1.0, 1.0, 0.20)

func _refresh_mode_segments() -> void:
	var mode_descs: Dictionary = {
		int(RunConfig.StageMode.QUICK_3M): "3 分钟紧凑快节奏 · 迅速成长迎战关卡终局 Boss",
		int(RunConfig.StageMode.STANDARD_10M): "10 分钟完整成长曲线 · 体验满编超进化与多轮黑市事件",
		int(RunConfig.StageMode.WEAPON_PURE): "武器与被动主导（自动绝技限 1 槽）· R21 子弹+1 爆率大增且可叠至 ×4 层！",
		int(RunConfig.StageMode.BOSS_RUSH): "起手武器 Lv.3 + 5 连抽 + 120G · 车轮连战强化版三王冲击 SSS 评级！",
	}
	if _mode_desc_label != null:
		_mode_desc_label.text = String(mode_descs.get(int(RunConfig.selected_mode), ""))
	for mode_k: Variant in _mode_card_widgets.keys():
		var m_int: int = int(mode_k)
		var info: Dictionary = _mode_card_widgets[m_int] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var t_lbl: Label = info.get("title", null) as Label
		var s_lbl: Label = info.get("sub", null) as Label
		var pill_l: Label = info.get("pill", null) as Label
		var accent: Color = info.get("accent", Color(0.32, 0.88, 1.0, 1.0)) as Color
		var active: bool = (int(RunConfig.selected_mode) == m_int)
		_apply_tactical_card_button_style(btn, accent, active, 11)
		if stripe != null:
			stripe.color = accent if active else Color(accent.r, accent.g, accent.b, 0.48)
		if t_lbl != null:
			t_lbl.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.90, 0.94, 1.0, 0.92))
		if s_lbl != null:
			s_lbl.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.35) if active else Color(0.72, 0.78, 0.90, 0.86))
		if pill_l != null:
			pill_l.visible = active
			pill_l.add_theme_color_override(&"font_color", accent.lerp(Color.WHITE, 0.25))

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
		var pill_sb: StyleBoxFlat = _make_glass_style(pill_bg, pill_bd, 2 if heat_lv > 0 else 1, 14, 14.0, 4.0)
		if heat_lv > 0:
			pill_sb.shadow_color = Color(1.0, 0.50, 0.14, 0.42)
			pill_sb.shadow_size = 12
		_heat_badge_pill.add_theme_stylebox_override(&"panel", pill_sb)

	for spec: Dictionary in RunConfig.HEAT_AFFIX_CATALOG:
		var aid: String = String(spec.get("id", ""))
		if not _heat_card_widgets.has(aid):
			continue
		var info: Dictionary = _heat_card_widgets[aid] as Dictionary
		var btn: Button = info.get("btn", null) as Button
		var stripe: ColorRect = info.get("stripe", null) as ColorRect
		var name_l: Label = info.get("name", null) as Label
		var dot_l: Label = info.get("dot", null) as Label
		var sub_l: Label = info.get("sub", null) as Label
		var accent: Color = info.get("accent", Color(1.0, 0.56, 0.36, 1.0)) as Color
		var active: bool = RunConfig.has_heat_affix(aid)
		_apply_tactical_card_button_style(btn, accent, active, 10)
		if stripe != null:
			stripe.color = accent if active else Color(accent.r, accent.g, accent.b, 0.44)
		if name_l != null:
			name_l.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.88, 0.93, 1.0, 0.94))
		if dot_l != null:
			dot_l.text = "●" if active else "○"
			dot_l.add_theme_color_override(&"font_color", accent if active else Color(0.54, 0.62, 0.78, 0.70))
		if sub_l != null:
			sub_l.text = "✓ 已启用 · +25%G" if active else "+25% 金币"
			sub_l.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.42, 1.0) if active else Color(0.76, 0.82, 0.92, 0.78))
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
	_heat_desc_label.text = "点击下方词缀自由加压 · 每启用 1 项结算金币 +25%"
	_heat_desc_label.add_theme_color_override(&"font_color", Color(0.78, 0.85, 0.96, 0.84))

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
	var suffix: String = "  ·  HEAT Lv.%d" % heat_lv if heat_lv > 0 else ""
	if RunConfig.has_gemini_contract():
		suffix += "  ·  %s" % String(RunConfig.active_gemini_contract.get("contract_name", "AI契约")).left(8)
	if RunConfig.is_boss_rush_mode():
		var best_str: String = ""
		if SaveManager.best_boss_rush_sec > 0.0:
			var b_sec: int = int(roundf(SaveManager.best_boss_rush_sec))
			best_str = "  ·  最快纪录 %02d:%02d" % [b_sec / 60, b_sec % 60]
		brief_hint_label.text = "%s  ·  年终述职三王车轮战（武器Lv.3+5连抽 · 切图+中场黑市）%s%s" % [
			String(ccfg.get("name", "林加班")),
			best_str,
			suffix,
		]
		return
	var pace_str: String = "10:00"
	if RunConfig.selected_mode == RunConfig.StageMode.QUICK_3M:
		pace_str = "03:00"
	elif RunConfig.selected_mode == RunConfig.StageMode.WEAPON_PURE:
		pace_str = "纯粹武器流 04:00"
	brief_hint_label.text = "%s  ·  %s  ·  %s%s" % [
		String(ccfg.get("name", "林加班")),
		_short_stage_name(_preview_stage, String(scfg.get("name", ""))),
		pace_str,
		suffix,
	]

func _on_carousel_gui_input(event: InputEvent, step: SelectStep) -> void:
	if not _is_open or step != _active_step:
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
	if _active_step == SelectStep.STAGE:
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

func _on_stage_primary_pressed() -> void:
	if not RunConfig.is_boss_rush_mode():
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
	_is_open = false
	_is_dragging = false
	root_control.visible = false
	launch_requested.emit()

func _on_mode_selected(mode: RunConfig.StageMode) -> void:
	RunConfig.selected_mode = mode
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
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return "热力喷口冲刺加速 · 光纤传送门"
		_:
			return "过载咖啡机爆破 · 弹跳踏板"

func _stage_boss_texture(sid: RunConfig.StageId) -> Texture2D:
	match sid:
		RunConfig.StageId.STAGE2_SERVER_ROOM:
			return PlaceholderArtEnemiesExt.get_boss_ai_core_texture()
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

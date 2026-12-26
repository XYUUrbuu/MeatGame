class_name RunResultScreen
extends CanvasLayer
## 单局阵亡 / Boss 击破胜利结算弹窗（经 TimeManager.push_pause 冻结战场，极简暗夜卡片布局，详细战报与 AI 锐评按需展开）。

const PAUSE_REASON: StringName = &"run_result"
## 阵亡/结算弹窗防误触保护时间（秒，避免按住冲刺 Space 阵亡瞬间直接重开跳过战报）。
const ANTI_MISCLICK_SEC: float = 0.45

const _DPS_BAR_COLORS: Array[Color] = [
	Color(0.32, 0.82, 0.96, 1.0),
	Color(0.94, 0.36, 0.56, 1.0),
	Color(0.96, 0.78, 0.28, 1.0),
	Color(0.32, 0.88, 0.62, 1.0),
]

signal restart_requested()
signal main_menu_requested()
signal endless_requested()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $Root/Center/Panel/VBox/SubtitleLabel
@onready var stats_label: RichTextLabel = $Root/Center/Panel/VBox/StatsLabel
@onready var dps_panel: PanelContainer = $Root/Center/Panel/VBox/DpsPanel
@onready var dps_rows_box: VBoxContainer = $Root/Center/Panel/VBox/DpsPanel/DpsVBox/DpsRowsBox
@onready var endless_button: Button = $Root/Center/Panel/VBox/Buttons/EndlessButton
@onready var restart_button: Button = $Root/Center/Panel/VBox/Buttons/RestartButton
@onready var main_menu_button: Button = $Root/Center/Panel/VBox/Buttons/MainMenuButton

var _is_open: bool = false
var _input_guard_remaining: float = 0.0
var _pause_handle: int = -1
var _last_is_victory: bool = false
var _last_recorded_summary: Dictionary = {}
var _displayed_dps_rows: int = 0
var _details_expanded: bool = false
var _last_review_telemetry: Dictionary = {}

var _kpi_time_value: Label = null
var _kpi_kills_value: Label = null
var _kpi_level_value: Label = null
var _kpi_gold_value: Label = null
var _details_toggle_button: Button = null
var _gemini_review_panel: PanelContainer = null
var _ai_review_rtl: RichTextLabel = null
var _ai_status_label: Label = null
var _ai_reroll_button: Button = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	root_control.visible = false
	_apply_clean_modal_style(Color(0.96, 0.34, 0.44, 1.0))
	_apply_clean_card_style(dps_panel)
	_apply_clean_button_style(endless_button, Color(0.84, 0.62, 0.16, 1.0), true)
	_apply_clean_button_style(restart_button, Color(0.88, 0.24, 0.38, 1.0), true)
	_apply_clean_button_style(main_menu_button, Color(0.14, 0.16, 0.23, 1.0), false)
	_build_kpi_strip()
	_build_details_toggle()
	_build_gemini_review_panel()
	_set_details_expanded(false)

	if not GeminiDirector.run_review_completed.is_connected(_on_gemini_review_completed):
		GeminiDirector.run_review_completed.connect(_on_gemini_review_completed)
	if not endless_button.pressed.is_connected(_on_endless_pressed):
		endless_button.pressed.connect(_on_endless_pressed)
	if not restart_button.pressed.is_connected(_on_restart_pressed):
		restart_button.pressed.connect(_on_restart_pressed)
	if main_menu_button != null and not main_menu_button.pressed.is_connected(_on_main_menu_pressed):
		main_menu_button.pressed.connect(_on_main_menu_pressed)

func _exit_tree() -> void:
	if GeminiDirector.run_review_completed.is_connected(_on_gemini_review_completed):
		GeminiDirector.run_review_completed.disconnect(_on_gemini_review_completed)
	_release_pause()

func _process(delta: float) -> void:
	if _is_open and _input_guard_remaining > 0.0:
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		_input_guard_remaining = maxf(_input_guard_remaining - clampf(dt, 0.0, 0.05), 0.0)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER or k.physical_keycode == KEY_SPACE):
			if _input_guard_remaining > 0.001:
				get_viewport().set_input_as_handled()
				return
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused is Button and focused != restart_button and (focused as Button).visible and not (focused as Button).disabled:
				(focused as Button).pressed.emit()
			else:
				_on_restart_pressed()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func was_victory() -> bool:
	return _last_is_victory

func get_last_recorded_summary() -> Dictionary:
	return _last_recorded_summary.duplicate()

## 返回当前「本局输出战报」渲染的伤害条数量（供单元测试校验）。
func get_displayed_dps_row_count() -> int:
	return _displayed_dps_rows

## 弹出结算界面并压入 TimeManager 暂停态。
func show_result(
	is_victory: bool,
	run_state: RunState,
	kill_count: int,
	elite_kills: int,
	wave_title: String,
	boss_defeated: bool = false,
	stage_progress_pct: float = 0.0,
	already_in_endless: bool = false,
	gold_to_credit: int = -1
) -> void:
	if _is_open:
		return
	_is_open = true
	_input_guard_remaining = ANTI_MISCLICK_SEC
	_last_is_victory = is_victory
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)

	var stage_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var boss_title: String = String(stage_cfg.get("boss_name", EnemyBossDDL.BOSS_DISPLAY_NAME))
	var elapsed_i: int = int(floorf(run_state.elapsed_sec)) if run_state != null else 0
	var mins: int = elapsed_i / 60
	var secs: int = elapsed_i % 60

	if is_victory and boss_defeated:
		title_label.text = "Boss 已击破"
	elif is_victory:
		title_label.text = "挑战通关"
	elif already_in_endless:
		title_label.text = "无尽止步"
	else:
		title_label.text = "挑战失败"

	var accent_col: Color = Color(0.96, 0.78, 0.26, 1.0) if (is_victory and boss_defeated) else (Color(0.28, 0.90, 0.62, 1.0) if is_victory else Color(0.96, 0.36, 0.44, 1.0))
	_apply_clean_modal_style(accent_col)
	_apply_clean_button_style(restart_button, Color(0.18, 0.68, 0.48, 1.0) if is_victory else Color(0.86, 0.24, 0.36, 1.0), true)
	title_label.add_theme_color_override(&"font_color", accent_col)

	var can_enter_endless: bool = is_victory and boss_defeated and (not already_in_endless)
	endless_button.visible = can_enter_endless
	if can_enter_endless:
		subtitle_label.text = "击败 %s · 可继续挑战无尽模式" % boss_title
	elif is_victory:
		subtitle_label.text = "已通关 %s" % wave_title
	elif already_in_endless:
		subtitle_label.text = "止步 %s" % wave_title
	else:
		subtitle_label.text = "止步 %s · 进度 %.0f%%" % [wave_title, clampf(stage_progress_pct, 0.0, 100.0)]

	var graze_cnt: int = int(run_state.telemetry.get("graze_count", 0)) if run_state != null else 0
	var lv: int = run_state.level if run_state != null else 1
	var total_run_gold: int = run_state.gold if run_state != null else 0
	var base_credit_gold: int = gold_to_credit if gold_to_credit >= 0 else total_run_gold
	var heat_level: int = RunConfig.get_heat_level()
	var heat_gold_mult: float = RunConfig.get_heat_gold_multiplier()
	var credit_gold: int = int(roundf(float(base_credit_gold) * heat_gold_mult))
	var elapsed_sec: float = run_state.elapsed_sec if run_state != null else 0.0
	var stage_key: String = RunConfig.get_stage_key(RunConfig.selected_stage)
	_last_recorded_summary = SaveManager.record_run_result(credit_gold, kill_count, elapsed_sec, boss_defeated, stage_key)
	var total_balance: int = int(_last_recorded_summary.get("total_gold", SaveManager.total_gold))

	if _kpi_time_value != null:
		_kpi_time_value.text = "%02d:%02d" % [mins, secs]
	if _kpi_kills_value != null:
		_kpi_kills_value.text = "%d" % kill_count if elite_kills <= 0 else "%d (精英 %d)" % [kill_count, elite_kills]
	if _kpi_level_value != null:
		_kpi_level_value.text = "Lv.%d" % lv
	if _kpi_gold_value != null:
		_kpi_gold_value.text = "+%d" % credit_gold

	var lines: Array[String] = []
	var gold_line: String = "[center][color=#9aa8bf]本局带出金币：+%d（当前总余额 %d）[/color]" % [credit_gold, total_balance]
	if heat_level > 0:
		gold_line += "  [color=#ff7b90]· 热度 Lv.%d (×%.2f)[/color]" % [heat_level, heat_gold_mult]
	gold_line += "[/center]"
	lines.append(gold_line)

	if bool(_last_recorded_summary.get("unlocked_stage2", false)):
		lines.append("[center][color=#4ce699]已解锁新关卡：第二关 · 霓虹服务器机房[/color][/center]")

	var death_recap_line: String = _build_death_recap_bbcode(is_victory, run_state)
	if not death_recap_line.is_empty():
		lines.append(death_recap_line)

	stats_label.text = "\n".join(lines)

	_render_dps_report(run_state)
	_trigger_gemini_run_review(is_victory, boss_defeated, run_state, kill_count, graze_cnt, heat_level, stage_cfg)
	_set_details_expanded(false)

	root_control.visible = true
	if can_enter_endless:
		endless_button.grab_focus()
	else:
		restart_button.grab_focus()

func hide_result() -> void:
	_is_open = false
	root_control.visible = false
	_release_pause()

func trigger_restart() -> void:
	_on_restart_pressed()

func trigger_endless() -> void:
	_on_endless_pressed()

func _apply_clean_modal_style(top_accent: Color) -> void:
	if main_panel == null:
		return
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.063, 0.098, 0.96)
	sb.border_color = Color(top_accent.r, top_accent.g, top_accent.b, 0.85)
	sb.border_width_left = 1
	sb.border_width_top = 3
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 32.0
	sb.content_margin_top = 26.0
	sb.content_margin_right = 32.0
	sb.content_margin_bottom = 24.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0.0, 12.0)
	main_panel.add_theme_stylebox_override(&"panel", sb)

func _apply_clean_card_style(panel: PanelContainer) -> void:
	if panel == null:
		return
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.082, 0.094, 0.142, 0.92)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override(&"panel", sb)

func _apply_clean_button_style(btn: Button, bg: Color, is_primary: bool) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = Color(1.0, 1.0, 1.0, 0.14) if not is_primary else Color(bg.r, bg.g, bg.b, 0.0)
	normal.set_border_width_all(1 if not is_primary else 0)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	if not is_primary:
		hover.border_color = Color(1.0, 1.0, 1.0, 0.26)

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.12)

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_pressed_color", Color(0.92, 0.95, 1.0, 1.0))
	btn.add_theme_constant_override(&"outline_size", 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _build_kpi_strip() -> void:
	var vbox: VBoxContainer = stats_label.get_parent() as VBoxContainer
	if vbox == null:
		return
	var grid: HBoxContainer = HBoxContainer.new()
	grid.name = "KpiStrip"
	grid.add_theme_constant_override(&"separation", 10)
	vbox.add_child(grid)
	vbox.move_child(grid, stats_label.get_index())

	_kpi_time_value = _create_kpi_tile(grid, "存活时间", Color(0.95, 0.97, 1.0, 1.0))
	_kpi_kills_value = _create_kpi_tile(grid, "击杀", Color(0.42, 0.92, 0.68, 1.0))
	_kpi_level_value = _create_kpi_tile(grid, "等级", Color(0.54, 0.86, 1.0, 1.0))
	_kpi_gold_value = _create_kpi_tile(grid, "金币", Color(0.98, 0.82, 0.34, 1.0))

func _create_kpi_tile(parent: HBoxContainer, caption: String, val_color: Color) -> Label:
	var tile: PanelContainer = PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.082, 0.094, 0.142, 0.90)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.07)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	tile.add_theme_stylebox_override(&"panel", sb)
	parent.add_child(tile)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	tile.add_child(col)

	var cap_lbl: Label = Label.new()
	cap_lbl.text = caption
	cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap_lbl.add_theme_font_size_override(&"font_size", 12)
	cap_lbl.add_theme_color_override(&"font_color", Color(0.55, 0.62, 0.74, 0.92))
	col.add_child(cap_lbl)

	var val_lbl: Label = Label.new()
	val_lbl.text = "--"
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.add_theme_font_size_override(&"font_size", 20)
	val_lbl.add_theme_color_override(&"font_color", val_color)
	col.add_child(val_lbl)
	return val_lbl

func _build_details_toggle() -> void:
	var vbox: VBoxContainer = stats_label.get_parent() as VBoxContainer
	if vbox == null or dps_panel == null:
		return
	var wrap: HBoxContainer = HBoxContainer.new()
	wrap.name = "DetailsToggleRow"
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(wrap)
	vbox.move_child(wrap, dps_panel.get_index())

	_details_toggle_button = Button.new()
	_details_toggle_button.text = "展开详细战报 ▾"
	_details_toggle_button.custom_minimum_size = Vector2(148.0, 30.0)
	_details_toggle_button.add_theme_font_size_override(&"font_size", 13)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(15)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	var sb_hover: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(1.0, 1.0, 1.0, 0.10)
	_details_toggle_button.add_theme_stylebox_override(&"normal", sb)
	_details_toggle_button.add_theme_stylebox_override(&"hover", sb_hover)
	_details_toggle_button.add_theme_stylebox_override(&"pressed", sb_hover)
	_details_toggle_button.add_theme_stylebox_override(&"focus", sb_hover)
	_details_toggle_button.add_theme_color_override(&"font_color", Color(0.70, 0.78, 0.90, 0.92))
	_details_toggle_button.add_theme_color_override(&"font_hover_color", Color.WHITE)
	_details_toggle_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_details_toggle_button.pressed.connect(_on_details_toggle_pressed)
	wrap.add_child(_details_toggle_button)

func _on_details_toggle_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_set_details_expanded(not _details_expanded)

func _set_details_expanded(expanded: bool) -> void:
	_details_expanded = expanded
	if dps_panel != null:
		dps_panel.visible = expanded
	if _gemini_review_panel != null:
		_gemini_review_panel.visible = expanded
	if _details_toggle_button != null:
		_details_toggle_button.text = "收起详细战报 ▴" if expanded else "展开详细战报 ▾"

func _render_dps_report(run_state: RunState) -> void:
	for child: Node in dps_rows_box.get_children():
		child.queue_free()
	_displayed_dps_rows = 0

	var top_rows: Array[Dictionary] = run_state.get_top_damage_sources(4) if run_state != null else []
	if top_rows.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "暂无伤害记录"
		empty_lbl.add_theme_font_size_override(&"font_size", 13)
		empty_lbl.add_theme_color_override(&"font_color", Color(0.56, 0.63, 0.74, 0.85))
		dps_rows_box.add_child(empty_lbl)
		return

	var max_dmg: float = maxf(float(top_rows[0].get("damage", 1.0)), 1.0)
	for i: int in range(top_rows.size()):
		var entry: Dictionary = top_rows[i]
		var sid: StringName = entry.get("source_id", &"unknown") as StringName
		var dmg: float = float(entry.get("damage", 0.0))
		var share_pct: float = clampf(float(entry.get("share", 0.0)) * 100.0, 0.0, 100.0)
		var bar_ratio: float = clampf(dmg / max_dmg, 0.04, 1.0)
		var bar_col: Color = _DPS_BAR_COLORS[i % _DPS_BAR_COLORS.size()]

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)

		var name_lbl: Label = Label.new()
		name_lbl.custom_minimum_size = Vector2(160.0, 20.0)
		name_lbl.text = "%d. %s" % [i + 1, _resolve_source_display_name(sid)]
		name_lbl.add_theme_font_size_override(&"font_size", 13)
		name_lbl.add_theme_color_override(&"font_color", Color(0.88, 0.92, 0.98, 1.0))
		row.add_child(name_lbl)

		var bar: ProgressBar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(140.0, 8.0)
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = bar_ratio * 100.0
		bar.show_percentage = false
		var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
		bg_sb.bg_color = Color(1.0, 1.0, 1.0, 0.07)
		bg_sb.set_corner_radius_all(4)
		var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
		fill_sb.bg_color = bar_col
		fill_sb.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(&"background", bg_sb)
		bar.add_theme_stylebox_override(&"fill", fill_sb)
		row.add_child(bar)

		var val_lbl: Label = Label.new()
		val_lbl.custom_minimum_size = Vector2(124.0, 20.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.text = "%d (%.1f%%)" % [int(roundf(dmg)), share_pct]
		val_lbl.add_theme_font_size_override(&"font_size", 13)
		val_lbl.add_theme_color_override(&"font_color", Color(0.76, 0.83, 0.93, 0.96))
		row.add_child(val_lbl)

		dps_rows_box.add_child(row)
		_displayed_dps_rows += 1

func _build_death_recap_bbcode(is_victory: bool, run_state: RunState) -> String:
	if is_victory or run_state == null or run_state.recent_damage_log.is_empty():
		return ""
	var fatal: Dictionary = run_state.get_fatal_hit()
	if fatal.is_empty():
		return ""
	var fatal_sid: StringName = fatal.get("source_id", &"unknown") as StringName
	var fatal_amt: int = int(roundf(float(fatal.get("amount", 0.0))))
	return "[center][color=#ff6f84]致死元凶：%s (-%d HP)[/color][/center]" % [
		_resolve_source_display_name(fatal_sid),
		fatal_amt,
	]

## 返回结算面板当前统计富文本（供致死复盘等自动化测试断言）。
func get_stats_text() -> String:
	return stats_label.text if stats_label != null else ""

## 返回当前「Gemini AI 毒舌绩效评审」卡片文本（供自动化测试断言）。
func get_ai_review_text() -> String:
	return _ai_review_rtl.text if _ai_review_rtl != null else ""

func _build_gemini_review_panel() -> void:
	var vbox: VBoxContainer = stats_label.get_parent() as VBoxContainer
	var btns: Node = endless_button.get_parent()
	if vbox == null or btns == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "GeminiReviewPanel"
	_apply_clean_card_style(panel)
	vbox.add_child(panel)
	vbox.move_child(panel, btns.get_index())
	_gemini_review_panel = panel

	var rvbox: VBoxContainer = VBoxContainer.new()
	rvbox.add_theme_constant_override(&"separation", 6)
	panel.add_child(rvbox)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	rvbox.add_child(head)

	var h_title: Label = Label.new()
	h_title.text = "AI 绩效评审"
	h_title.add_theme_font_size_override(&"font_size", 13)
	h_title.add_theme_color_override(&"font_color", Color(0.68, 0.76, 0.88, 0.95))
	head.add_child(h_title)

	_ai_status_label = Label.new()
	_ai_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ai_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ai_status_label.add_theme_font_size_override(&"font_size", 12)
	_ai_status_label.add_theme_color_override(&"font_color", Color(0.52, 0.60, 0.72, 0.90))
	head.add_child(_ai_status_label)

	_ai_reroll_button = Button.new()
	_ai_reroll_button.custom_minimum_size = Vector2(68.0, 24.0)
	_ai_reroll_button.text = "换一条"
	_ai_reroll_button.add_theme_font_size_override(&"font_size", 12)
	_apply_clean_button_style(_ai_reroll_button, Color(0.14, 0.16, 0.24, 1.0), false)
	_ai_reroll_button.pressed.connect(_on_ai_reroll_pressed)
	head.add_child(_ai_reroll_button)

	_ai_review_rtl = RichTextLabel.new()
	_ai_review_rtl.bbcode_enabled = true
	_ai_review_rtl.scroll_active = false
	_ai_review_rtl.fit_content = true
	_ai_review_rtl.add_theme_font_size_override(&"normal_font_size", 13)
	rvbox.add_child(_ai_review_rtl)

func _trigger_gemini_run_review(
	is_victory: bool,
	boss_defeated: bool,
	run_state: RunState,
	kill_count: int,
	graze_cnt: int,
	heat_level: int,
	stage_cfg: Dictionary
) -> void:
	if _ai_review_rtl == null:
		return
	var char_cfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	var top_sources: Array[Dictionary] = run_state.get_top_damage_sources(1) if run_state != null else []
	var top_dps_name: String = "基础武装"
	if not top_sources.is_empty():
		var sid: StringName = top_sources[0].get("source_id", &"unknown") as StringName
		top_dps_name = _resolve_source_display_name(sid)
	var fatal_name: String = ""
	if not is_victory and run_state != null:
		var fatal: Dictionary = run_state.get_fatal_hit()
		if not fatal.is_empty():
			fatal_name = _resolve_source_display_name(fatal.get("source_id", &"unknown") as StringName)

	_last_review_telemetry = {
		"character": String(char_cfg.get("name", "蝴蝶忍")),
		"stage": String(stage_cfg.get("name", "赛博写字楼")),
		"is_victory": is_victory,
		"boss_defeated": boss_defeated,
		"elapsed_sec": int(roundf(run_state.elapsed_sec)) if run_state != null else 0,
		"level": run_state.level if run_state != null else 1,
		"kills": kill_count,
		"graze_count": graze_cnt,
		"heat_level": heat_level,
		"top_dps_source": top_dps_name,
		"fatal_source": fatal_name,
		"active_contract": String(RunConfig.active_gemini_contract.get("contract_name", "")),
	}
	if _ai_status_label != null:
		_ai_status_label.text = "生成中..."
	_ai_review_rtl.text = "[color=#7b8ba6]正在生成本局评审...[/color]"
	GeminiDirector.request_run_review(_last_review_telemetry)

func _on_ai_reroll_pressed() -> void:
	if _last_review_telemetry.is_empty():
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _ai_status_label != null:
		_ai_status_label.text = "生成中..."
	GeminiDirector.request_run_review(_last_review_telemetry)

func _on_gemini_review_completed(review: Dictionary, _from_ai: bool, status_note: String) -> void:
	if _ai_review_rtl == null:
		return
	var grade: String = String(review.get("grade", "A"))
	var meme_title: String = String(review.get("meme_title", "《赛博打工人》"))
	var roast: String = String(review.get("roast_comment", ""))
	var advice: String = String(review.get("build_advice", ""))
	var grade_col: String = "#ffd86b" if (grade.begins_with("S")) else ("#4ce699" if grade == "A" else "#ff6f84")
	_ai_review_rtl.text = (
		"[color=%s][b]绩效评级：%s[/b][/color]  [color=#f2f6ff]%s[/color]\n"
		+ "[color=#c5d1e6]%s[/color]\n"
		+ "[color=#7cccf5]构筑建议：%s[/color]"
	) % [grade_col, grade, meme_title, roast, advice]
	if _ai_status_label != null:
		_ai_status_label.text = status_note

func _resolve_source_display_name(sid: StringName) -> String:
	match sid:
		&"W01":
			return "折叠机械太刀"
		&"W01_EVO":
			return "终焉加班刃"
		&"W02":
			return "键帽冲锋枪"
		&"W03":
			return "物理超度木鱼"
		&"W03_EVO":
			return "赛博功德钟 · 大超度"
		&"W04":
			return "次元大运卡车"
		&"W05":
			return "已读不回 · 夺命连环钉"
		&"W05_EVO":
			return "全员已读 · 赛博群轰炸"
		&"ULT_LIN_JIABAN":
			return "觉醒奥义·虫之呼吸·蝶舞斩"
		&"ULT_JUAN_AQIANG":
			return "觉醒奥义·社恐过载·粉红电音风暴"
		&"ULT_CYBER_MONK":
			return "觉醒奥义·赛博佛光普度"
		&"ULT_JU_FUFU":
			return "觉醒奥义·烈焰虎爪狂舞"
		&"S04_HUPOWANG":
			return "一切献给虎破王"
		&"S05_SUPER_PIE":
			return "画个超级大饼"
		&"S06_MEETING_PULL":
			return "拉群开会·全员对齐"
		&"S10_DRAGON_DANMAKU_CARP":
			return "野生狗奶"
		&"S11_COME_HERE":
			return "你过来啊！"
		&"S12_LOVE_MYSELF":
			return "爱你老己"
		&"S13_TIME_ALMOST_UP":
			return "时间差不多咯"
		&"S14_RUN_AWAY_BRO":
			return "跑路了兄弟！"
		&"S15_NAH_ID_WIN":
			return "会赢的！"
		&"S16_WINTER_IS_COMING":
			return "凛冬将至"
		&"S17_DAIPAI":
			return "带派不老铁"
		&"S18_NO_SUCH_PERSON":
			return "查无此人"
		&"S21_HANDCUFF_LINK":
			return "你小子真刑 · 电子手铐"
		&"S22_CRAZY_THURSDAY":
			return "疯狂星期四 · V 我 50"
		&"R19_grin_cat":
			return "咧嘴暴击猫"
		&"S03_REVIVE_FUSION":
			return "复活甲·彻底疯狂"
		&"proc_chain_lightning":
			return "暴击感电连锁"
		&"proc_corpse_pop":
			return "连环尸爆"
		&"proc_execute":
			return "超暴击优化处决"
		&"graze_reflect":
			return "擦弹反击·已读不回"
		&"prop_coffee_bomb":
			return "过载咖啡机爆破"
		&"prop_bounce_pad":
			return "奶龙弹跳震荡波"
		&"prop_firecracker_shrine":
			return "天雷烟花炮楼齐射"
		&"prop_dumpling_stall":
			return "九宫格火锅沸汤"
		&"prop_lion_drum":
			return "醒狮战鼓三连震波"
		&"prop_dragon_parade":
			return "赛博金龙巡游龙火"
		&"prop_overclock_tower":
			return "量子超频散热链雷"
		&"stage3_lantern_tether":
			return "新春彩灯庙会连线"
		&"evt_new_year_firecrackers":
			return "万响鞭炮闹新春"
		&"stage2_thermal_vent":
			return "服务器过热喷口"
		&"overflow_merged":
			return "高频派生合并伤害"
		&"enemy_slime", &"slime":
			return "摸鱼史莱姆冲撞"
		&"enemy_keyboard_warrior", &"keyboard_warrior":
			return "暴走键盘侠突袭"
		&"enemy_danmaku", &"enemy_turret_bullet", &"danmaku_turret":
			return "弹幕喷子炮台射击"
		&"enemy_popup_explode", &"popup_bomber":
			return "404 弹窗自爆"
		&"enemy_ppt_boomerang", &"ppt_spinner":
			return "PPT 画饼师回旋大饼"
		&"enemy_laser_beam", &"laser_drone":
			return "需求激光扫描仪光束"
		&"enemy_vortex_pulse", &"vortex_leech":
			return "内卷漩涡怪脉冲爆裂"
		&"enemy_elite_kpi", &"elite_kpi":
			return "精英 KPI 监工"
		&"boss_ddl", &"boss_ddl_bullet", &"boss_ddl_mine":
			return "DDL 裁决机"
		&"boss_ai_core", &"boss_ai_laser", &"boss_ai_bullet":
			return "AI 降本增效核心"
		&"boss_nailong", &"boss_nailong_laugh", &"boss_nailong_belly", &"boss_nailong_stomp":
			return "暴走奶龙·摸鱼大帝"
		&"boss_nian", &"boss_nian_firework", &"boss_nian_ingot", &"boss_nian_leap", &"boss_nian_firecracker":
			return "年兽机甲·岁末裁决者"
		_:
			return String(sid)

func _on_endless_pressed() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.0, 0.03)
	hide_result()
	endless_requested.emit()

func _on_restart_pressed() -> void:
	hide_result()
	restart_requested.emit()

func _release_pause() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

func _on_main_menu_pressed() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	hide_result()
	main_menu_requested.emit()

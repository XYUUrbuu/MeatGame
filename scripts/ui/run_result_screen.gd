class_name RunResultScreen
extends CanvasLayer
## 单局阵亡 / Boss 击破胜利结算弹窗（经 TimeManager.push_pause 冻结战场，展示构筑、本局输出战报与无尽加班入口）。

const PAUSE_REASON: StringName = &"run_result"

const _DPS_BAR_COLORS: Array[Color] = [
	CyberUITheme.CYAN_NEON,
	CyberUITheme.MAGENTA_PRIMARY,
	CyberUITheme.GOLD_NEON,
	CyberUITheme.EMERALD_NEON,
]

signal restart_requested()
signal main_menu_requested()
signal endless_requested()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $Root/Center/Panel/VBox/SubtitleLabel
@onready var stats_label: RichTextLabel = $Root/Center/Panel/VBox/StatsLabel
@onready var dps_rows_box: VBoxContainer = $Root/Center/Panel/VBox/DpsPanel/DpsVBox/DpsRowsBox
@onready var endless_button: Button = $Root/Center/Panel/VBox/Buttons/EndlessButton
@onready var restart_button: Button = $Root/Center/Panel/VBox/Buttons/RestartButton
@onready var main_menu_button: Button = $Root/Center/Panel/VBox/Buttons/MainMenuButton

var _is_open: bool = false
var _pause_handle: int = -1
var _last_is_victory: bool = false
var _last_recorded_summary: Dictionary = {}
var _displayed_dps_rows: int = 0
var _last_review_telemetry: Dictionary = {}
var _ai_review_rtl: RichTextLabel = null
var _ai_status_label: Label = null
var _ai_reroll_button: Button = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	root_control.visible = false
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_primary_button(endless_button, Color(0.68, 0.16, 0.86, 1.0), CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_primary_button(restart_button, CyberUITheme.MAGENTA_PRIMARY, CyberUITheme.CYAN_NEON)
	CyberUITheme.apply_secondary_button(main_menu_button, CyberUITheme.CYAN_NEON)
	_build_gemini_review_panel()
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

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER or k.physical_keycode == KEY_SPACE):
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
	gold_to_credit: int = -1,
	boss_rush_new_record: bool = false,
	boss_rush_report: Dictionary = {}
) -> void:
	if _is_open:
		return
	_is_open = true
	_last_is_victory = is_victory
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)

	var stage_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var boss_title: String = String(stage_cfg.get("boss_name", EnemyBossDDL.BOSS_DISPLAY_NAME))
	var is_boss_rush: bool = RunConfig.is_boss_rush_mode()
	var elapsed_i: int = int(floorf(run_state.elapsed_sec)) if run_state != null else 0
	var mins: int = elapsed_i / 60
	var secs: int = elapsed_i % 60
	if is_boss_rush and is_victory and boss_defeated:
		var br_title: String = String(boss_rush_report.get("title", "👑 年终述职 S 级通过 · 三王全破！"))
		title_label.text = br_title
	elif is_victory and boss_defeated:
		title_label.text = "终局 Boss 已击破 · 准点下班！"
	elif is_victory:
		title_label.text = "今日需求已交付 · 试玩通关！"
	elif is_boss_rush:
		title_label.text = "述职答辩未通过 · 强制休整"
	elif already_in_endless:
		title_label.text = "无尽加班力竭 · 载誉下线"
	else:
		title_label.text = "加班过劳 · 强制下线"
	title_label.add_theme_color_override(&"font_color", Color(0.32, 0.98, 0.66, 1.0) if is_victory else Color(1.0, 0.34, 0.42, 1.0))

	var can_enter_endless: bool = is_victory and boss_defeated and (not already_in_endless) and (not is_boss_rush)
	endless_button.visible = can_enter_endless
	if is_boss_rush and is_victory and boss_defeated:
		subtitle_label.text = "三王车轮战完美通关（暴走奶龙 → AI 核心 → 年兽机甲）· 用时 %02d:%02d" % [mins, secs]
	elif can_enter_endless:
		subtitle_label.text = "成功斩杀【%s】— 可选择「自愿加班」挑战无尽模式，或直接再来一局" % boss_title
	elif is_victory:
		subtitle_label.text = "已撑过当前阶段波次（%s）" % wave_title
	elif is_boss_rush:
		subtitle_label.text = "止步【%s】— 按 Enter 重新挑战三王车轮战" % wave_title
	elif already_in_endless:
		subtitle_label.text = "止步【%s】— 按 Enter 立刻开启新一轮加班" % wave_title
	else:
		subtitle_label.text = "止步【%s】（关卡进度 %.0f%%）— 按 Enter 立刻重开" % [wave_title, clampf(stage_progress_pct, 0.0, 100.0)]

	var graze_cnt: int = int(run_state.telemetry.get("graze_count", 0)) if run_state != null else 0
	var dash_cnt: int = int(run_state.telemetry.get("dash_count", 0)) if run_state != null else 0
	var graze_pct: float = (float(graze_cnt) / float(maxi(dash_cnt, 1))) * 100.0 if dash_cnt > 0 else 0.0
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
	var unlock_note: String = ""
	if bool(_last_recorded_summary.get("unlocked_stage2", false)):
		unlock_note += "\n[color=#4dff88]🎉 已自动解锁新关卡：第二关 · 霓虹服务器机房！[/color]"
	if bool(_last_recorded_summary.get("unlocked_stage3", false)):
		unlock_note += "\n[color=#4dff88]🌴 已自动解锁新关卡：第三关 · 奶龙热带雨林秘境！[/color]"
	if is_boss_rush and is_victory and boss_defeated:
		var br_grade: String = String(boss_rush_report.get("grade", "S"))
		var br_col: String = String(boss_rush_report.get("color", "#ffd859"))
		var br_bonus: int = int(boss_rush_report.get("bonus_gold", RunConfig.BOSS_RUSH_CLEAR_BONUS_GOLD))
		var br_sk: int = int(boss_rush_report.get("speed_kills", 0))
		var br_hits: int = int(boss_rush_report.get("hits_taken", 0))
		var r_times: Array = boss_rush_report.get("round_times", []) as Array
		var r_parts: Array[String] = []
		for ri: int in range(r_times.size()):
			r_parts.append("R%d %.1fs" % [ri + 1, float(r_times[ri])])
		var r_str: String = ("  |  " + " · ".join(r_parts)) if not r_parts.is_empty() else ""
		unlock_note += "\n[color=%s]👑 年终述职绩效【%s】· 速杀 %d/3 · 受击 %d 次 · 年终奖 +%d 金币%s[/color]" % [
			br_col,
			br_grade,
			br_sk,
			br_hits,
			br_bonus,
			r_str,
		]
		if boss_rush_new_record:
			unlock_note += "\n[color=#4dff88]✨ 刷新最快年终述职纪录：%02d:%02d！[/color]" % [mins, secs]
	if heat_level > 0:
		unlock_note += "\n[color=#ff6482]🔥 加班热度 Lv.%d（结算金币 ×%.2f，额外 +%d）[/color]" % [
			heat_level,
			heat_gold_mult,
			maxi(credit_gold - base_credit_gold, 0),
		]

	var wpn_parts: Array[String] = []
	if run_state != null:
		for entry: Dictionary in run_state.weapons:
			var w: WeaponData = entry.get("data", null) as WeaponData
			if w != null:
				var w_name: String = w.display_name if not w.display_name.is_empty() else String(w.id)
				wpn_parts.append("%s Lv.%d" % [w_name, int(entry.get("level", 1))])
	var relic_parts: Array[String] = []
	if run_state != null:
		for entry: Dictionary in run_state.relics:
			var r: RelicData = entry.get("data", null) as RelicData
			if r != null:
				var r_name: String = r.display_name if not r.display_name.is_empty() else String(r.id)
				relic_parts.append("%s ×%d" % [r_name, int(entry.get("stacks", 1))])

	var wpn_line: String = "、".join(wpn_parts) if not wpn_parts.is_empty() else "无"
	var relic_line: String = "、".join(relic_parts) if not relic_parts.is_empty() else "无"
	var boss_line: String = "[color=#ffd859]已击破！[/color]" if boss_defeated else ("[color=#d28cff]无尽加班中[/color]" if already_in_endless else ("[color=#ff6482]进度 %.0f%%[/color]" % clampf(stage_progress_pct, 0.0, 100.0)))
	var death_recap_line: String = _build_death_recap_bbcode(is_victory, run_state)

	stats_label.text = (
		"[color=#9ab0d4]存活时间：[/color][color=#ffffff]%02d:%02d[/color]    "
		+ "[color=#9ab0d4]达到等级：[/color][color=#ffd859]Lv.%d[/color]    "
		+ "[color=#9ab0d4]终局 Boss：[/color]%s\n"
		+ "[color=#9ab0d4]击杀总数：[/color][color=#4dff88]%d[/color]（含精英 [color=#ff6482]%d[/color]）    "
		+ "[color=#9ab0d4]极限擦弹：[/color][color=#52f0ff]%d 次[/color]（%.1f%%）\n"
		+ "[color=#ffd859]本局带出金币：+%d（当前总余额 %d）[/color]%s%s\n"
		+ "[color=#9ab0d4]最终武器：[/color]%s\n"
		+ "[color=#9ab0d4]持有遗物：[/color]%s"
	) % [mins, secs, lv, boss_line, kill_count, elite_kills, graze_cnt, graze_pct, credit_gold, total_balance, unlock_note, death_recap_line, wpn_line, relic_line]

	_render_dps_report(run_state)
	_trigger_gemini_run_review(is_victory, boss_defeated, run_state, kill_count, graze_cnt, heat_level, stage_cfg)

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

func _render_dps_report(run_state: RunState) -> void:
	for child: Node in dps_rows_box.get_children():
		child.queue_free()
	_displayed_dps_rows = 0

	var top_rows: Array[Dictionary] = run_state.get_top_damage_sources(4) if run_state != null else []
	if top_rows.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "本局暂无有效伤害记录"
		empty_lbl.add_theme_font_size_override(&"font_size", 14)
		empty_lbl.add_theme_color_override(&"font_color", Color(0.62, 0.70, 0.84, 0.85))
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
		row.add_theme_constant_override(&"separation", 12)

		var name_lbl: Label = Label.new()
		name_lbl.custom_minimum_size = Vector2(180.0, 22.0)
		name_lbl.text = "%d. %s" % [i + 1, _resolve_source_display_name(sid)]
		name_lbl.add_theme_font_size_override(&"font_size", 14)
		name_lbl.add_theme_color_override(&"font_color", Color(0.92, 0.96, 1.0, 1.0))
		row.add_child(name_lbl)

		var bar: ProgressBar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(220.0, 16.0)
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = bar_ratio * 100.0
		bar.show_percentage = false
		var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.10, 0.13, 0.22, 0.96)
		bg_sb.set_corner_radius_all(6)
		var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
		fill_sb.bg_color = bar_col
		fill_sb.set_corner_radius_all(6)
		bar.add_theme_stylebox_override(&"background", bg_sb)
		bar.add_theme_stylebox_override(&"fill", fill_sb)
		row.add_child(bar)

		var val_lbl: Label = Label.new()
		val_lbl.custom_minimum_size = Vector2(148.0, 22.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.text = "%d  (%.1f%%)" % [int(roundf(dmg)), share_pct]
		val_lbl.add_theme_font_size_override(&"font_size", 14)
		val_lbl.add_theme_color_override(&"font_color", bar_col.lightened(0.22))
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
	var recent_parts: Array[String] = []
	var total_entries: int = run_state.recent_damage_log.size()
	var start_idx: int = maxi(total_entries - 3, 0)
	for i: int in range(start_idx, total_entries):
		var hit: Dictionary = run_state.recent_damage_log[i]
		var h_sid: StringName = hit.get("source_id", &"unknown") as StringName
		var h_amt: int = int(roundf(float(hit.get("amount", 0.0))))
		recent_parts.append("%s(-%d)" % [_resolve_source_display_name(h_sid), h_amt])
	return "\n[color=#ff5c7c]💀 致死元凶：【%s】-%d HP  |  近3击：%s[/color]" % [
		_resolve_source_display_name(fatal_sid),
		fatal_amt,
		" → ".join(recent_parts),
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
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.12, 0.94)
	sb.border_color = Color(0.84, 0.34, 1.0, 0.78)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override(&"panel", sb)
	vbox.add_child(panel)
	vbox.move_child(panel, btns.get_index())

	var rvbox: VBoxContainer = VBoxContainer.new()
	rvbox.add_theme_constant_override(&"separation", 6)
	panel.add_child(rvbox)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	rvbox.add_child(head)

	var h_title: Label = Label.new()
	h_title.text = "🤖 GEMINI AI 毒舌绩效评审"
	h_title.add_theme_font_size_override(&"font_size", 15)
	h_title.add_theme_color_override(&"font_color", Color(0.88, 0.56, 1.0, 1.0))
	head.add_child(h_title)

	_ai_status_label = Label.new()
	_ai_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ai_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ai_status_label.add_theme_font_size_override(&"font_size", 12)
	_ai_status_label.add_theme_color_override(&"font_color", Color(0.58, 0.78, 0.96, 0.92))
	head.add_child(_ai_status_label)

	_ai_reroll_button = Button.new()
	_ai_reroll_button.custom_minimum_size = Vector2(118.0, 26.0)
	_ai_reroll_button.text = "🔄 换个角度锐评"
	_ai_reroll_button.add_theme_font_size_override(&"font_size", 12)
	CyberUITheme.apply_secondary_button(_ai_reroll_button, CyberUITheme.VIOLET_NEON)
	_ai_reroll_button.pressed.connect(_on_ai_reroll_pressed)
	head.add_child(_ai_reroll_button)

	_ai_review_rtl = RichTextLabel.new()
	_ai_review_rtl.bbcode_enabled = true
	_ai_review_rtl.scroll_active = false
	_ai_review_rtl.fit_content = true
	_ai_review_rtl.custom_minimum_size = Vector2(0.0, 74.0)
	_ai_review_rtl.add_theme_font_size_override(&"normal_font_size", 14)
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
		"character": String(char_cfg.get("name", "林加班")),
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
		_ai_status_label.text = "⚡ Gemini 审阅战报中..."
	_ai_review_rtl.text = "[color=#7fd8ff]⚡ 正在连接 Gemini AI 毒舌评审官审阅你的本局表现...[/color]"
	GeminiDirector.request_run_review(_last_review_telemetry)

func _on_ai_reroll_pressed() -> void:
	if _last_review_telemetry.is_empty():
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	if _ai_status_label != null:
		_ai_status_label.text = "⚡ 正在换个角度锐评..."
	GeminiDirector.request_run_review(_last_review_telemetry)

func _on_gemini_review_completed(review: Dictionary, from_ai: bool, status_note: String) -> void:
	if _ai_review_rtl == null:
		return
	var grade: String = String(review.get("grade", "A"))
	var meme_title: String = String(review.get("meme_title", "《赛博打工人》"))
	var roast: String = String(review.get("roast_comment", ""))
	var advice: String = String(review.get("build_advice", ""))
	var grade_col: String = "#ffd859" if (grade.begins_with("S")) else ("#4dff88" if grade == "A" else "#ff5c7c")
	_ai_review_rtl.text = (
		"[color=%s][b]【绩效评级：%s】[/b][/color]  [color=#ffffff][b]%s[/b][/color]\n"
		+ "[color=#dce8ff]%s[/color]\n"
		+ "[color=#52f0ff]💡 构筑建议：%s[/color]"
	) % [grade_col, grade, meme_title, roast, advice]
	if _ai_status_label != null:
		_ai_status_label.text = ("⚡ " if from_ai else "ℹ ") + status_note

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
			return "觉醒奥义·绝命截稿"
		&"ULT_JUAN_AQIANG":
			return "觉醒奥义·超频雷霆风暴"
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

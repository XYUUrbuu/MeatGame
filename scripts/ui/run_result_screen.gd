class_name RunResultScreen
extends CanvasLayer
## 单局阵亡 / Boss 击破胜利结算弹窗（经 TimeManager.push_pause 冻结战场，展示本局构筑、关卡进度与遥测统计）。

const PAUSE_REASON: StringName = &"run_result"

signal restart_requested()
signal main_menu_requested()

@onready var root_control: Control = $Root
@onready var title_label: Label = $Root/Center/Panel/VBox/TitleLabel
@onready var subtitle_label: Label = $Root/Center/Panel/VBox/SubtitleLabel
@onready var stats_label: RichTextLabel = $Root/Center/Panel/VBox/StatsLabel
@onready var restart_button: Button = $Root/Center/Panel/VBox/Buttons/RestartButton
@onready var main_menu_button: Button = $Root/Center/Panel/VBox/Buttons/MainMenuButton

var _is_open: bool = false
var _pause_handle: int = -1
var _last_is_victory: bool = false
var _last_recorded_summary: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	root_control.visible = false
	if not restart_button.pressed.is_connected(_on_restart_pressed):
		restart_button.pressed.connect(_on_restart_pressed)
	if main_menu_button != null and not main_menu_button.pressed.is_connected(_on_main_menu_pressed):
		main_menu_button.pressed.connect(_on_main_menu_pressed)

func _exit_tree() -> void:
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

## 弹出结算界面并压入 TimeManager 暂停态。
func show_result(
	is_victory: bool,
	run_state: RunState,
	kill_count: int,
	elite_kills: int,
	wave_title: String,
	boss_defeated: bool = false,
	stage_progress_pct: float = 0.0
) -> void:
	if _is_open:
		return
	_is_open = true
	_last_is_victory = is_victory
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)

	var stage_cfg: Dictionary = RunConfig.get_stage_config(RunConfig.selected_stage)
	var boss_title: String = String(stage_cfg.get("boss_name", EnemyBossDDL.BOSS_DISPLAY_NAME))
	title_label.text = "终局 Boss 已击破 · 准点下班！" if (is_victory and boss_defeated) else ("今日需求已交付 · 试玩通关！" if is_victory else "加班过劳 · 强制下线")
	title_label.add_theme_color_override(&"font_color", Color(0.32, 0.98, 0.66, 1.0) if is_victory else Color(1.0, 0.34, 0.42, 1.0))
	if is_victory and boss_defeated:
		subtitle_label.text = "成功斩杀【%s】— 按 Enter 或点击按钮再来一局" % boss_title
	elif is_victory:
		subtitle_label.text = "已撑过当前阶段波次（%s）" % wave_title
	else:
		subtitle_label.text = "止步【%s】（关卡进度 %.0f%%）— 按 Enter 立刻重开" % [wave_title, clampf(stage_progress_pct, 0.0, 100.0)]

	var elapsed_i: int = int(floorf(run_state.elapsed_sec)) if run_state != null else 0
	var mins: int = elapsed_i / 60
	var secs: int = elapsed_i % 60
	var graze_cnt: int = int(run_state.telemetry.get("graze_count", 0)) if run_state != null else 0
	var dash_cnt: int = int(run_state.telemetry.get("dash_count", 0)) if run_state != null else 0
	var graze_pct: float = (float(graze_cnt) / float(maxi(dash_cnt, 1))) * 100.0 if dash_cnt > 0 else 0.0
	var lv: int = run_state.level if run_state != null else 1
	var gold: int = run_state.gold if run_state != null else 0
	var elapsed_sec: float = run_state.elapsed_sec if run_state != null else 0.0
	var stage_key: String = RunConfig.get_stage_key(RunConfig.selected_stage)
	_last_recorded_summary = SaveManager.record_run_result(gold, kill_count, elapsed_sec, boss_defeated, stage_key)
	var total_balance: int = int(_last_recorded_summary.get("total_gold", SaveManager.total_gold))
	var unlock_note: String = "\n[color=#4dff88]🎉 已自动解锁新关卡：第二关 · 霓虹服务器机房！[/color]" if bool(_last_recorded_summary.get("unlocked_stage2", false)) else ""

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
	var boss_line: String = "[color=#ffd859]已击破！[/color]" if boss_defeated else ("[color=#ff6482]进度 %.0f%%[/color]" % clampf(stage_progress_pct, 0.0, 100.0))

	stats_label.text = (
		"[color=#9ab0d4]存活时间：[/color][color=#ffffff]%02d:%02d[/color]    "
		+ "[color=#9ab0d4]达到等级：[/color][color=#ffd859]Lv.%d[/color]    "
		+ "[color=#9ab0d4]终局 Boss：[/color]%s\n"
		+ "[color=#9ab0d4]击杀总数：[/color][color=#4dff88]%d[/color]（含精英 [color=#ff6482]%d[/color]）    "
		+ "[color=#9ab0d4]极限擦弹：[/color][color=#52f0ff]%d 次[/color]（%.1f%%）\n"
		+ "[color=#ffd859]本局带出金币：+%d（当前总余额 %d）[/color]%s\n\n"
		+ "[color=#9ab0d4]最终武器：[/color]%s\n"
		+ "[color=#9ab0d4]持有遗物：[/color]%s"
	) % [mins, secs, lv, boss_line, kill_count, elite_kills, graze_cnt, graze_pct, gold, total_balance, unlock_note, wpn_line, relic_line]

	root_control.visible = true
	restart_button.grab_focus()

func hide_result() -> void:
	_is_open = false
	root_control.visible = false
	_release_pause()

func trigger_restart() -> void:
	_on_restart_pressed()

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

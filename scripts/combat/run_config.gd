class_name RunConfig
extends RefCounted
## 单局关卡模式与节奏配置（支持主菜单切换 3 分钟极速试玩 / 10 分钟标准完整局）。

enum StageMode {
	QUICK_3M = 0,
	STANDARD_10M = 1,
}

## 当前选中的关卡模式（默认 3 分钟极速试玩，方便快速体验完整构筑到 Boss 决战）。
static var selected_mode: StageMode = StageMode.QUICK_3M

## 返回当前模式下 Boss 降临的目标时间（秒）。
static func get_boss_spawn_sec() -> float:
	return 180.0 if selected_mode == StageMode.QUICK_3M else 600.0

## 返回当前模式的中文展示名称。
static func get_mode_label() -> String:
	if selected_mode == StageMode.QUICK_3M:
		return "极速试玩 (03:00 降临Boss)"
	return "标准完整 (10:00 降临Boss)"

## 在极速试玩与标准完整局之间切换，并返回切换后的模式。
static func toggle_mode() -> StageMode:
	selected_mode = StageMode.STANDARD_10M if selected_mode == StageMode.QUICK_3M else StageMode.QUICK_3M
	return selected_mode

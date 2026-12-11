class_name Log
extends RefCounted
## 统一结构化日志工具（禁止在业务热循环中直接使用裸 print）。
##
## 输出格式：[HH:MM:SS.mmm] [LEVEL] [module] message

## 日志输出等级枚举。
enum Level {
	INFO = 0,
	WARN = 1,
	ERROR = 2,
	SILENT = 3,
}

## 当前生效的最低输出等级。
static var min_level: Level = Level.INFO

## 输出信息级日志。
static func info(module: String, msg: String) -> void:
	if min_level > Level.INFO:
		return
	print(_format("INFO", module, msg))

## 输出警告级日志，并同步上报 Godot 警告通道。
static func warn(module: String, msg: String) -> void:
	if min_level > Level.WARN:
		return
	var line: String = _format("WARN", module, msg)
	print(line)
	push_warning(line)

## 输出错误级日志，并上报 Godot 错误通道。
static func error(module: String, msg: String) -> void:
	if min_level > Level.ERROR:
		return
	var line: String = _format("ERROR", module, msg)
	push_error(line)

static func _format(level_label: String, module: String, msg: String) -> String:
	var total_ms: int = Time.get_ticks_msec()
	var ms: int = total_ms % 1000
	var total_sec: int = total_ms / 1000
	var sec: int = total_sec % 60
	var total_min: int = total_sec / 60
	var minute: int = total_min % 60
	var hour: int = total_min / 60
	return "[%02d:%02d:%02d.%03d] [%s] [%s] %s" % [hour, minute, sec, ms, level_label, module, msg]

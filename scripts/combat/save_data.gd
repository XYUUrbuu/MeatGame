class_name SaveData
extends Resource
## 局外持久化存档数据结构（支持 Resource 与 JSON 字典互转，严格对齐 GDD v2.1 附录 A.2）。

## 当前存档结构版本号。
@export var schema_version: int = 1
## 局外通用货币“缓存碎片”数量。
@export var cache_shards: int = 0
## 已解锁内容 ID 列表（角色、武器、遗物、地图等）。
@export var unlocked_ids: Array[String] = []
## 局外轻度成长升级等级字典。
@export var meta_upgrades: Dictionary = {}
## 历史最佳战绩记录列表。
@export var best_runs: Array[Dictionary] = []
## 玩家画面、音频、操控与无障碍设置字典。
@export var settings: Dictionary = {}

## 序列化为可用于 JSON.stringify 的纯字典结构。
func to_dict() -> Dictionary:
	var unlocked_copy: Array[String] = unlocked_ids.duplicate()
	var runs_copy: Array[Dictionary] = []
	for entry: Dictionary in best_runs:
		runs_copy.append(entry.duplicate(true))
	return {
		"schema_version": schema_version,
		"cache_shards": cache_shards,
		"unlocked_ids": unlocked_copy,
		"meta_upgrades": meta_upgrades.duplicate(true),
		"best_runs": runs_copy,
		"settings": settings.duplicate(true),
	}

## 从反序列化后的 JSON 字典构建强类型 SaveData 实例。
static func from_dict(raw: Dictionary) -> SaveData:
	var data: SaveData = SaveData.new()
	data.schema_version = int(raw.get("schema_version", 1))
	data.cache_shards = int(raw.get("cache_shards", 0))

	var raw_unlocked: Variant = raw.get("unlocked_ids", [])
	if raw_unlocked is Array:
		for item: Variant in raw_unlocked:
			data.unlocked_ids.append(str(item))

	var raw_upgrades: Variant = raw.get("meta_upgrades", {})
	if raw_upgrades is Dictionary:
		data.meta_upgrades = (raw_upgrades as Dictionary).duplicate(true)

	var raw_runs: Variant = raw.get("best_runs", [])
	if raw_runs is Array:
		for item: Variant in raw_runs:
			if item is Dictionary:
				data.best_runs.append((item as Dictionary).duplicate(true))

	var raw_settings: Variant = raw.get("settings", {})
	if raw_settings is Dictionary:
		data.settings = (raw_settings as Dictionary).duplicate(true)

	return data

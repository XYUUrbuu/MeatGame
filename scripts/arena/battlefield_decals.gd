class_name BattlefieldDecals
extends Node2D
## 战场地面留痕层（z_index = -30，严格位于地板之上、实体与弹幕之下）。
##
## 监听 EventBus.enemy_killed 在击杀位置留下低饱和暗红泼墨/果冻残渍/电路焦痕，
## 采用上限 140 块的环形缓存与平滑淡出机制，还原预览图战斗地面层次感且零性能泄漏。

const MAX_DECALS: int = 85
const HOLD_SEC: float = 18.0
const FADE_SEC: float = 16.0
const _FADE_REDRAW_INTERVAL_SEC: float = 0.10

class _DecalEntry extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var color: Color = Color(0.36, 0.04, 0.09, 0.56)
	var age: float = 0.0
	var blobs: Array[Vector3] = [] # (offset_x, offset_y, radius)

var _entries: Array[_DecalEntry] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fade_redraw_accum: float = 0.0
var _pending_spawn_redraw: bool = false

func _ready() -> void:
	z_index = -30
	_rng.randomize()
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)

func _exit_tree() -> void:
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)

func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	var fading_any: bool = false
	var removed_any: bool = false
	for i: int in range(_entries.size() - 1, -1, -1):
		var e: _DecalEntry = _entries[i]
		e.age += dt
		if e.age >= HOLD_SEC:
			fading_any = true
		if e.age >= HOLD_SEC + FADE_SEC:
			_entries.remove_at(i)
			removed_any = true
	_fade_redraw_accum += dt
	if removed_any or _pending_spawn_redraw or (fading_any and _fade_redraw_accum >= _FADE_REDRAW_INTERVAL_SEC):
		_fade_redraw_accum = 0.0
		_pending_spawn_redraw = false
		queue_redraw()

## 手动在世界坐标生成一块多点有机泼墨/焦痕留痕。
func spawn_splatter(world_pos: Vector2, base_color: Color, radius_px: float = 28.0) -> void:
	var entry: _DecalEntry = _DecalEntry.new()
	entry.pos = world_pos
	entry.color = base_color
	var count: int = _rng.randi_range(3, 5)
	entry.blobs.append(Vector3(0.0, 0.0, radius_px * _rng.randf_range(0.72, 1.05)))
	for _i: int in range(count):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = radius_px * _rng.randf_range(0.45, 1.38)
		var r: float = radius_px * _rng.randf_range(0.22, 0.58)
		entry.blobs.append(Vector3(cos(ang) * dist, sin(ang) * dist, r))
	_entries.append(entry)
	while _entries.size() > MAX_DECALS:
		_entries.pop_front()
	_pending_spawn_redraw = true

## 清空全部地面留痕（单局重开时调用）。
func clear_all() -> void:
	_entries.clear()
	queue_redraw()

## 返回当前活跃地面留痕数量。
func get_decal_count() -> int:
	return _entries.size()

func _on_enemy_killed(enemy: Node2D, _ctx: AttackContext, world_pos: Vector2) -> void:
	var col: Color = Color(0.38, 0.05, 0.10, 0.54)
	var rad: float = 26.0
	if enemy is EnemyEliteKPI:
		col = Color(0.56, 0.06, 0.16, 0.68)
		rad = 46.0
	elif enemy is EnemySlime:
		col = Color(0.36, 0.06, 0.14, 0.52)
		rad = 26.0
	elif enemy is EnemyPopupBomber:
		col = Color(0.14, 0.08, 0.18, 0.62)
		rad = 34.0
	spawn_splatter(world_pos, col, rad)

func _draw() -> void:
	for e: _DecalEntry in _entries:
		var alpha_mul: float = 1.0
		if e.age > HOLD_SEC:
			alpha_mul = clampf(1.0 - (e.age - HOLD_SEC) / FADE_SEC, 0.0, 1.0)
		if alpha_mul <= 0.01:
			continue
		var c: Color = Color(e.color.r, e.color.g, e.color.b, e.color.a * alpha_mul)
		for b: Vector3 in e.blobs:
			draw_circle(e.pos + Vector2(b.x, b.y), b.z, c)

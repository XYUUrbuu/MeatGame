class_name FieldPickup
extends Node2D
## 场内特殊掉落互动道具（全图经验磁铁 / 能量补给），由精英怪击杀或事件掉落。

enum PickupKind {
	MAGNET = 0,
	HEAL_PACK = 1,
}

const COLLECT_RADIUS_PX: float = 56.0

signal collected(kind: PickupKind, world_pos: Vector2)

var kind: PickupKind = PickupKind.MAGNET
var _player: PlayerController = null
var _collected: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	z_index = 46

func setup(p_kind: PickupKind, p_player: PlayerController) -> void:
	kind = p_kind
	_player = p_player
	queue_redraw()

func is_collected() -> bool:
	return _collected

func _process(delta: float) -> void:
	if _collected:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	_pulse += dt * 6.0
	queue_redraw()
	if _player != null and is_instance_valid(_player) and not _player.is_dead:
		if global_position.distance_squared_to(_player.global_position) <= COLLECT_RADIUS_PX * COLLECT_RADIUS_PX:
			trigger_collect()

func trigger_collect() -> bool:
	if _collected:
		return false
	_collected = true
	AudioManager.play_sfx(&"sfx_level_up", 0.08, -2.0, 0.04)
	VFXManager.spawn_hit_spark(global_position, Color(0.32, 1.0, 0.82, 1.0), 1.5)
	collected.emit(kind, global_position)
	queue_free()
	return true

func _draw() -> void:
	var bob: float = sin(_pulse) * 4.0
	var ring_r: float = 20.0 + sin(_pulse * 1.4) * 4.0
	var col: Color = Color(0.28, 0.96, 0.92, 1.0) if kind == PickupKind.MAGNET else Color(0.36, 1.0, 0.56, 1.0)
	draw_arc(Vector2(0.0, bob), ring_r, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.65), 2.4, true)
	draw_circle(Vector2(0.0, bob), 14.0, Color(0.06, 0.08, 0.13, 0.96))
	if kind == PickupKind.MAGNET:
		# U 型强力磁铁图标
		draw_arc(Vector2(0.0, bob - 1.0), 8.5, 0.0, PI, 16, col, 4.5, true)
		draw_line(Vector2(-8.5, bob - 1.0), Vector2(-8.5, bob - 8.0), Color(1.0, 0.28, 0.42, 1.0), 4.5)
		draw_line(Vector2(8.5, bob - 1.0), Vector2(8.5, bob - 8.0), Color(0.32, 0.86, 1.0, 1.0), 4.5)
	else:
		# 绿色十字回血包
		draw_rect(Rect2(-9.0, bob - 3.0, 18.0, 6.0), col, true)
		draw_rect(Rect2(-3.0, bob - 9.0, 6.0, 18.0), col, true)

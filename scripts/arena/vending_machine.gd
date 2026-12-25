class_name VendingMachine
extends Node2D
## 路边赛博能量贩卖机互动机关（对齐 GDD 7.1）。
##
## 玩家靠近（<= 76px）即可自动“踢一脚”触发补给：回复 25% 最大生命 + 获得 15 金币并弹出字效与粒子反馈。

const INTERACT_RADIUS_PX: float = 76.0
const HEAL_RATIO: float = 0.25
const REWARD_GOLD: int = 15

signal interacted(world_pos: Vector2, heal_amount: float, gold_amount: int)

var _player: PlayerController = null
var _run_state: RunState = null
var _consumed: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	z_index = 42

func setup(p_player: PlayerController, p_run_state: RunState) -> void:
	_player = p_player
	_run_state = p_run_state

func is_consumed() -> bool:
	return _consumed

func _process(delta: float) -> void:
	if _consumed:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	_pulse += dt * 4.5
	queue_redraw()
	if _player != null and is_instance_valid(_player) and not _player.is_dead:
		if global_position.distance_squared_to(_player.global_position) <= INTERACT_RADIUS_PX * INTERACT_RADIUS_PX:
			trigger_interact()

## 触发贩卖机补给结算（可由玩家靠近自动触发或测试/脚本直接触发）。
func trigger_interact() -> bool:
	if _consumed:
		return false
	_consumed = true
	var healed: float = 0.0
	if _player != null and is_instance_valid(_player):
		healed = _player.heal(_player.max_hp * HEAL_RATIO)
	if _run_state != null:
		_run_state.gold += REWARD_GOLD
	AudioManager.play_sfx(&"sfx_skill_coffee", 0.06, -1.0, 0.04)
	VFXManager.spawn_hit_spark(global_position, Color(0.32, 0.96, 1.0, 1.0), 1.4)
	interacted.emit(global_position, healed, REWARD_GOLD)
	queue_free()
	return true

const _VENDING_TEX_PATH: String = "res://assets/art/prop_vending_machine.png"
const _SPRITE_SIZE_PX: float = 96.0

var _vending_tex: Texture2D = null

func _draw() -> void:
	if _vending_tex == null:
		_vending_tex = PlaceholderArt.get_prewarmed_vfx_texture(_VENDING_TEX_PATH)
	var pulse: float = 0.5 + 0.5 * sin(_pulse * 0.85)
	# 写实接地阴影与克制的交互提示细环（无刺眼霓虹光污染）
	draw_set_transform(Vector2(0.0, 22.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, 38.0, Color(0.02, 0.03, 0.06, 0.48))
	draw_circle(Vector2.ZERO, 30.0, Color(0.18, 0.28, 0.36, 0.28))
	draw_arc(Vector2.ZERO, INTERACT_RADIUS_PX * 0.56, 0.0, TAU, 36, Color(0.48, 0.88, 0.96, 0.34 + 0.16 * pulse), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bob: float = sin(_pulse * 0.7) * 1.2
	if _vending_tex != null:
		var half: float = _SPRITE_SIZE_PX * 0.5
		draw_texture_rect(_vending_tex, Rect2(-half, -half - 14.0 + bob, _SPRITE_SIZE_PX, _SPRITE_SIZE_PX), false, Color(1.24, 1.25, 1.28, 1.0))
	else:
		draw_rect(Rect2(-20.0, -38.0 + bob, 40.0, 56.0), Color(0.20, 0.24, 0.32, 1.0), true)
		draw_rect(Rect2(-20.0, -38.0 + bob, 40.0, 56.0), Color(0.08, 0.10, 0.14, 1.0), false, 2.0)

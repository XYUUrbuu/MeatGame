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

func _draw() -> void:
	var glow_a: float = 0.34 + 0.18 * sin(_pulse)
	# 地面交互光环
	draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 36.0, Color(0.04, 0.06, 0.10, 0.55))
	draw_arc(Vector2.ZERO, INTERACT_RADIUS_PX * 0.55, 0.0, TAU, 36, Color(0.28, 0.92, 1.0, glow_a), 2.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bob: float = sin(_pulse * 0.8) * 1.5
	# 粗黑描边外壳
	draw_rect(Rect2(-22.0, -40.0 + bob, 44.0, 60.0), Color(0.06, 0.07, 0.12, 1.0), true)
	# 深蓝紫机身
	draw_rect(Rect2(-19.0, -37.0 + bob, 38.0, 54.0), Color(0.18, 0.22, 0.36, 1.0), true)
	# 顶部霓虹灯条
	draw_rect(Rect2(-17.0, -35.0 + bob, 34.0, 7.0), Color(1.0, 0.26, 0.46, 1.0), true)
	# 发光饮料展示窗
	draw_rect(Rect2(-15.0, -25.0 + bob, 22.0, 26.0), Color(0.24, 0.88, 1.0, 0.92), true)
	# 窗内小饮料瓶剪影
	draw_rect(Rect2(-12.0, -22.0 + bob, 5.0, 9.0), Color(1.0, 0.82, 0.24, 1.0), true)
	draw_rect(Rect2(-4.0, -22.0 + bob, 5.0, 9.0), Color(0.32, 0.98, 0.58, 1.0), true)
	draw_rect(Rect2(-12.0, -10.0 + bob, 5.0, 9.0), Color(1.0, 0.34, 0.52, 1.0), true)
	draw_rect(Rect2(-4.0, -10.0 + bob, 5.0, 9.0), Color(0.76, 0.46, 1.0, 1.0), true)
	# 右侧投币按键区
	draw_rect(Rect2(9.0, -22.0 + bob, 7.0, 14.0), Color(0.09, 0.11, 0.18, 1.0), true)
	draw_rect(Rect2(11.0, -19.0 + bob, 3.0, 3.0), Color(0.38, 1.0, 0.64, 1.0), true)
	# 底部取货口
	draw_rect(Rect2(-14.0, 5.0 + bob, 28.0, 9.0), Color(0.07, 0.08, 0.13, 1.0), true)

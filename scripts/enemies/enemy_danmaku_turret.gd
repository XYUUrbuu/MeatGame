class_name EnemyDanmakuTurret
extends EnemyBase
## 弹幕喷子炮台（远程弹幕型：保持中远距射程环 → 0.45s 红光蓄力 → 3 连发高对比度红弹，专门为玩家提供擦弹窗口）。

const ART_PATH_TURRET: String = "res://assets/art/spr_enemy_danmaku_turret.png"
const PREFERRED_MIN_RANGE_PX: float = 280.0
const PREFERRED_MAX_RANGE_PX: float = 430.0
const WINDUP_DURATION_SEC: float = 0.45
const FIRE_COOLDOWN_SEC: float = 2.10
const BULLET_SPEED_PX: float = 295.0
const BULLET_RADIUS_PX: float = 9.0
const BULLET_DAMAGE: float = 11.0
const BULLET_LIFETIME_SEC: float = 6.5
const SPREAD_STEP_RAD: float = 0.24

enum BehaviorState {
	REPOSITION = 0,
	WINDUP = 1,
	COOLDOWN = 2,
}

## 敌方弹幕发射容器（未显式设置时自动尝试父场景的 HazardsContainer 或自身父节点）。
var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.REPOSITION
var locked_aim_dir: Vector2 = Vector2.RIGHT

var _state_timer: float = 0.65
var _shots_fired_total: int = 0

func _init() -> void:
	max_hp = 145.0
	move_speed = 92.0
	contact_damage = 15.0
	hit_radius_px = 21.0
	separation_radius_px = 54.0
	separation_strength = 135.0
	knockback_resistance = 0.35

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_shots_fired_total() -> int:
	return _shots_fired_total

func _update_behavior(dt: float, separation: Vector2) -> void:
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	if body_sprite != null and absf(dir_to_target.x) > 0.08:
		body_sprite.flip_h = dir_to_target.x < 0.0

	match state:
		BehaviorState.REPOSITION:
			_state_timer = maxf(_state_timer - dt, 0.0)
			var desired: Vector2 = Vector2.ZERO
			if dist > PREFERRED_MAX_RANGE_PX:
				desired = dir_to_target * move_speed
			elif dist < PREFERRED_MIN_RANGE_PX:
				desired = -dir_to_target * (move_speed * 0.72)
			else:
				var strafe: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x)
				desired = strafe * (move_speed * 0.35)
			ai_velocity = ai_velocity.move_toward(desired + separation, move_speed * 5.5 * dt)
			if _state_timer <= 0.00001 and dist <= PREFERRED_MAX_RANGE_PX + 90.0:
				locked_aim_dir = dir_to_target
				state = BehaviorState.WINDUP
				_state_timer = WINDUP_DURATION_SEC
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.16, 0.86))
				queue_redraw()

		BehaviorState.WINDUP:
			ai_velocity = separation * 0.2
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_fire_spread_volley()
				state = BehaviorState.COOLDOWN
				_state_timer = FIRE_COOLDOWN_SEC * ability_cooldown_multiplier
				trigger_squash(Vector2(0.84, 1.18))
				queue_redraw()

		BehaviorState.COOLDOWN:
			_state_timer = maxf(_state_timer - dt, 0.0)
			var drift: Vector2 = Vector2.ZERO
			if dist > PREFERRED_MAX_RANGE_PX:
				drift = dir_to_target * (move_speed * 0.55)
			elif dist < PREFERRED_MIN_RANGE_PX * 0.85:
				drift = -dir_to_target * (move_speed * 0.55)
			ai_velocity = ai_velocity.move_toward(drift + separation, move_speed * 4.5 * dt)
			if _state_timer <= 0.00001:
				state = BehaviorState.REPOSITION
				_state_timer = 0.25

func _fire_spread_volley() -> void:
	var container: Node = _resolve_hazards_container()
	if container == null:
		return
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		16,
		true
	)
	var base_angle: float = locked_aim_dir.angle()
	var offsets: Array[float] = [-SPREAD_STEP_RAD, 0.0, SPREAD_STEP_RAD]
	var bullet_dmg: float = maxf(BULLET_DAMAGE * ranged_damage_multiplier, 1.0)
	for offset_rad: float in offsets:
		if not WaveDirector.can_spawn_ordinary_enemy_bullet(container):
			break
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var shot_dir: Vector2 = Vector2.from_angle(base_angle + offset_rad)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 8.0)
		hazard.configure(false, bullet_dmg, &"enemy_danmaku_turret", shot_dir * (BULLET_SPEED_PX * projectile_speed_multiplier), BULLET_RADIUS_PX, BULLET_LIFETIME_SEC)
		_shots_fired_total += 1

func _resolve_hazards_container() -> Node:
	if hazards_container != null and is_instance_valid(hazards_container):
		return hazards_container
	var p: Node = get_parent()
	if p != null and p.get_parent() != null:
		var found: Node = p.get_parent().get_node_or_null("HazardsContainer")
		if found != null:
			return found
	return p

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	if _flash_material != null:
		if state == BehaviorState.WINDUP:
			var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.95, 0.22, 0.36, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.20, 0.72, ratio))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_turret_enemy_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_TURRET

func _get_hazard_source_id() -> StringName:
	return &"enemy_danmaku_turret"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.REPOSITION
	locked_aim_dir = Vector2.RIGHT
	_state_timer = 0.65
	_shots_fired_total = 0

func _draw() -> void:
	if state == BehaviorState.WINDUP and not is_dead:
		var ratio: float = 1.0 - clampf(_state_timer / WINDUP_DURATION_SEC, 0.0, 1.0)
		var col: Color = Color(1.95, 0.20, 0.35, lerpf(0.45, 0.95, ratio))
		var base_angle: float = locked_aim_dir.angle()
		for offset_rad: float in [-SPREAD_STEP_RAD, 0.0, SPREAD_STEP_RAD]:
			var d: Vector2 = Vector2.from_angle(base_angle + offset_rad)
			draw_dashed_line(Vector2.ZERO, d * 115.0, col, 2.2, 10.0, true, true)
	super._draw()

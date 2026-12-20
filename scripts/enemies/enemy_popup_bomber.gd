class_name EnemyPopupBomber
extends EnemyBase
## 404 自爆弹窗（高速贴脸 → 进入 105px 触发 0.75s 红色扩张预警圈 → 倒计时归零自爆造成范围伤害；预警期内击杀可打断自爆）。

const ART_PATH_POPUP: String = "res://assets/art/spr_enemy_popup_bomber.png"
const ARM_TRIGGER_RANGE_PX: float = 105.0
const ARM_DURATION_SEC: float = 0.75
const BLAST_RADIUS_PX: float = 112.0
const BLAST_DAMAGE: float = 27.5

enum BehaviorState {
	CHASE = 0,
	ARMING = 1,
	DETONATED = 2,
}

signal detonated(world_pos: Vector2, radius: float, hit_player: bool)

var state: BehaviorState = BehaviorState.CHASE
var _arm_timer: float = 0.0
var _wobble_phase: float = 0.0

func _init() -> void:
	max_hp = 62.0
	move_speed = 182.0
	contact_damage = 14.0
	hit_radius_px = 19.0
	separation_radius_px = 42.0
	separation_strength = 125.0
	knockback_resistance = 0.10

func get_arm_timer_remaining() -> float:
	return _arm_timer

func _update_behavior(dt: float, separation: Vector2) -> void:
	_wobble_phase += dt * 16.0
	match state:
		BehaviorState.CHASE:
			if _target == null or not is_instance_valid(_target):
				ai_velocity = separation
				return
			var to_target: Vector2 = _target.global_position - global_position
			var dist: float = to_target.length()
			if dist <= ARM_TRIGGER_RANGE_PX:
				state = BehaviorState.ARMING
				_arm_timer = ARM_DURATION_SEC
				ai_velocity = Vector2.ZERO
				trigger_squash(Vector2(1.25, 0.80))
				queue_redraw()
				return
			var dir: Vector2 = to_target / maxf(dist, 0.001)
			ai_velocity = ai_velocity.move_toward(dir * move_speed + separation, move_speed * 7.5 * dt)
			if body_sprite != null and absf(dir.x) > 0.08:
				body_sprite.flip_h = dir.x < 0.0

		BehaviorState.ARMING:
			ai_velocity = Vector2.ZERO
			_arm_timer = maxf(_arm_timer - dt, 0.0)
			queue_redraw()
			if _arm_timer <= 0.00001:
				_trigger_detonation()

		BehaviorState.DETONATED:
			ai_velocity = Vector2.ZERO

func _trigger_detonation() -> void:
	if is_dead or state == BehaviorState.DETONATED:
		return
	state = BehaviorState.DETONATED
	is_dead = true
	current_hp = 0.0
	if contact_hazard != null:
		contact_hazard.monitorable = false
	remove_from_group(ENEMY_GROUP)
	remove_from_group(PlayerController.AIM_TARGET_GROUP)

	var hit_player: bool = false
	if _target != null and is_instance_valid(_target) and _target is PlayerController:
		var p: PlayerController = _target as PlayerController
		var dist: float = global_position.distance_to(p.global_position)
		if dist <= BLAST_RADIUS_PX:
			hit_player = p.take_damage(BLAST_DAMAGE, &"enemy_popup_bomber_blast")

	VFXManager.spawn_hit_spark(global_position, Color(2.05, 0.24, 0.34, 1.0), 1.0)
	VFXManager.add_camera_trauma(0.32)
	detonated.emit(global_position, BLAST_RADIUS_PX, hit_player)
	call_deferred(&"_despawn_self")

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	var shake: Vector2 = Vector2.ZERO
	if state == BehaviorState.ARMING:
		var progress: float = 1.0 - clampf(_arm_timer / ARM_DURATION_SEC, 0.0, 1.0)
		var amp: float = lerpf(1.5, 5.0, progress)
		shake = Vector2(sin(_wobble_phase * 2.5) * amp, cos(_wobble_phase * 3.0) * amp * 0.5)
		var pulse_scale: float = 1.0 + sin(progress * PI * 8.0) * 0.10 + progress * 0.18
		body_sprite.scale = Vector2(pulse_scale, pulse_scale) * _sprite_base_scale
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_color", Color(2.2, 0.16, 0.28, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.25, 0.90, progress))
	else:
		body_sprite.scale = _squash_scale * _sprite_base_scale
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	body_sprite.offset = _base_sprite_offset + shake

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_popup_bomber_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_POPUP

func _get_hazard_source_id() -> StringName:
	return &"enemy_popup_bomber"

func _reset_subclass_for_pool() -> void:
	state = BehaviorState.CHASE
	_arm_timer = 0.0
	_wobble_phase = 0.0

func _draw() -> void:
	if state == BehaviorState.ARMING and not is_dead:
		var progress: float = 1.0 - clampf(_arm_timer / ARM_DURATION_SEC, 0.0, 1.0)
		draw_circle(Vector2.ZERO, BLAST_RADIUS_PX, Color(1.60, 0.12, 0.24, lerpf(0.10, 0.26, progress)))
		draw_circle(Vector2.ZERO, BLAST_RADIUS_PX * progress, Color(2.00, 0.20, 0.34, 0.24))
		draw_arc(Vector2.ZERO, BLAST_RADIUS_PX, 0.0, TAU, 48, Color(2.10, 0.22, 0.34, 0.92), 2.8, true)
	super._draw()

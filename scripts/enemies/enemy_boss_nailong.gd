class_name EnemyBossNailong
extends EnemyBase
## 第三关终局 Boss：《暴走奶龙 · 摸鱼大帝》
##
## 特色双形态立绘切换：
## - 常态/追击：使用 BOSS1.png 无白边抠图（spr_boss_nailong_idle.png）；
## - 蓄力/攻击期间：实时切换为 BOSS2.png 魔性大笑攻击态无白边抠图（spr_boss_nailong_attack.png）；
## 两阶段（<=50% HP 进入 P2 狂笑暴走）三招循环：
## - 招式 A（魔性狂笑音波）：连发多波金品红 HDR Boss 弹幕（is_boss = true，冲刺擦弹 +12 奥义能量）；
## - 招式 B（肚皮泰山压顶）：预警走廊后高速冲撞并释放环形震荡波；
## - 招式 C（奶龙震地重锤）：主角周围生成延迟金红震地圈，引爆并召唤小怪。

const BOSS_DISPLAY_NAME: String = "暴走奶龙 · 摸鱼大帝"
const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 1.95
const ABILITY_COOLDOWN_P2: float = 1.35

const LAUGH_WINDUP_SEC: float = 0.50
const LAUGH_WAVE_INTERVAL_SEC: float = 0.34
const LAUGH_WAVE_COUNT_P1: int = 3
const LAUGH_WAVE_COUNT_P2: int = 4
const LAUGH_BULLET_SPEED_PX: float = 280.0
const LAUGH_BULLET_RADIUS_PX: float = 13.0
const LAUGH_BULLET_DAMAGE: float = 28.0

const BELLY_WINDUP_SEC: float = 0.72
const BELLY_DURATION_SEC: float = 0.46
const BELLY_SPEED_PX: float = 540.0

const STOMP_WINDUP_SEC: float = 1.00
const STOMP_RADIUS_PX: float = 84.0
const STOMP_DAMAGE: float = 35.0

enum BehaviorState {
	CHASE = 0,
	LAUGH_WINDUP = 1,
	LAUGH_FIRING = 2,
	BELLY_WINDUP = 3,
	BELLY_LUNGE = 4,
	STOMP_WINDUP = 5,
}

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var locked_dir: Vector2 = Vector2.RIGHT

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _attack_pose_active: bool = false
var _ability_timer: float = 1.25
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _laugh_waves_left: int = 0
var _laugh_angle_offset: float = 0.0
var _lunges_left: int = 0
var _stomp_targets: Array[Vector2] = []
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 20500.0
	move_speed = 98.0
	contact_damage = 48.0
	hit_radius_px = 56.0
	separation_radius_px = 115.0
	separation_strength = 40.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	_idle_tex = PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()
	_attack_tex = PlaceholderArtEnemiesExt.get_boss_nailong_attack_texture()
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(168.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 1.28, 0.16, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)
	_set_attack_pose(false)
	_ensure_boss_badge()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

## 返回当前是否正处于 BOSS2.png 攻击态贴图（供自动化测试断言）。
func is_attack_sprite_active() -> bool:
	return _attack_pose_active

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if not killed and not is_dead and phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
		_enter_phase_2()
	return killed

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, ctx: AttackContext = null) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	if knockback != Vector2.ZERO:
		apply_knockback(knockback)
	var hp_before: float = current_hp
	var eff_ctx: AttackContext = ctx if ctx != null else AttackContext.new()
	_bypass_boss_armor_once = true
	var killed: bool = apply_damage(amount, eff_ctx)
	_bypass_boss_armor_once = false
	var dealt: float = maxf(hp_before - current_hp, 0.0)
	if killed:
		EventBus.enemy_killed.emit(self, eff_ctx, global_position)
	return dealt

func _enter_phase_2() -> void:
	phase = 2
	move_speed = 118.0
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(2.35, 0.28, 0.62, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.0)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.35, 1.75, 0.24, 1.0), 1.65)
		VFXManager.add_camera_trauma(0.45)
	phase_changed.emit(2)
	queue_redraw()

## 发射一波魔性狂笑 Boss 弹幕（is_boss = true，冲刺擦弹 +12 奥义能量）。
func fire_laugh_ring() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		24,
		true
	)
	var bullet_count: int = 14 if phase >= 2 else 10
	var speed: float = LAUGH_BULLET_SPEED_PX * (1.15 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var spawned: int = 0
	for i: int in range(bullet_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var ang: float = _laugh_angle_offset + (TAU * float(i) / float(bullet_count))
		var shot_dir: Vector2 = Vector2.from_angle(ang)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 14.0)
		hazard.configure(true, LAUGH_BULLET_DAMAGE, &"boss_nailong_laugh", shot_dir * speed, LAUGH_BULLET_RADIUS_PX, 7.8)
		spawned += 1
	_laugh_angle_offset = wrapf(_laugh_angle_offset + (0.30 if phase >= 2 else 0.24), 0.0, TAU)
	return spawned

func _set_attack_pose(active: bool) -> void:
	_attack_pose_active = active
	if body_sprite == null:
		return
	var target_tex: Texture2D = _attack_tex if active else _idle_tex
	if target_tex != null and target_tex.get_width() > 0 and body_sprite.texture != target_tex:
		body_sprite.texture = target_tex
		_sprite_base_scale = clampf(168.0 / float(target_tex.get_width()), 0.15, 1.5)

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (11.5 if phase >= 2 else 7.5)
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.5 * dt)
			if body_sprite != null and absf(dir_to_target.x) > 0.08:
				body_sprite.flip_h = dir_to_target.x < 0.0
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.LAUGH_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.LAUGH_FIRING
				_laugh_waves_left = LAUGH_WAVE_COUNT_P2 if phase >= 2 else LAUGH_WAVE_COUNT_P1
				_state_timer = 0.0

		BehaviorState.LAUGH_FIRING:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				fire_laugh_ring()
				trigger_squash(Vector2(1.22, 0.82))
				_laugh_waves_left -= 1
				if _laugh_waves_left <= 0:
					_finish_attack()
				else:
					_state_timer = LAUGH_WAVE_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)

		BehaviorState.BELLY_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.BELLY_LUNGE
				_state_timer = BELLY_DURATION_SEC
				if contact_hazard != null:
					contact_hazard.reassign_hazard_id()
				trigger_squash(Vector2(1.38, 0.70))
				queue_redraw()

		BehaviorState.BELLY_LUNGE:
			_set_attack_pose(true)
			var dash_spd: float = BELLY_SPEED_PX * (1.14 if phase >= 2 else 1.0)
			ai_velocity = locked_dir * dash_spd
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				if is_inside_tree():
					VFXManager.spawn_aura_pulse(global_position, 130.0, Color(2.35, 1.72, 0.24, 0.92), Color(2.25, 0.36, 0.56, 0.86), 0.34)
					VFXManager.add_camera_trauma(0.22)
				_lunges_left -= 1
				if _lunges_left > 0:
					locked_dir = dir_to_target
					state = BehaviorState.BELLY_WINDUP
					_state_timer = BELLY_WINDUP_SEC * 0.72
					ai_velocity = Vector2.ZERO
					queue_redraw()
				else:
					_finish_attack()

		BehaviorState.STOMP_WINDUP:
			_set_attack_pose(true)
			ai_velocity = dir_to_target * (move_speed * 0.32)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_detonate_stomps()
				_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	locked_dir = dir_to_target
	ai_velocity = Vector2.ZERO
	_set_attack_pose(true)
	trigger_squash(Vector2(1.26, 0.78))

	match idx:
		0:
			state = BehaviorState.LAUGH_WINDUP
			_state_timer = LAUGH_WINDUP_SEC
			_laugh_angle_offset = dir_to_target.angle()
			boss_telegraph.emit("暴走奶龙：魔性狂笑音波！")
		1:
			state = BehaviorState.BELLY_WINDUP
			_state_timer = BELLY_WINDUP_SEC
			_lunges_left = 2 if phase >= 2 else 1
			boss_telegraph.emit("暴走奶龙：肚皮泰山压顶！")
		_:
			state = BehaviorState.STOMP_WINDUP
			_state_timer = STOMP_WINDUP_SEC
			_plan_stomp_targets()
			boss_telegraph.emit("暴走奶龙：震地重锤！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	_set_attack_pose(false)
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	_stomp_targets.clear()
	queue_redraw()

func _plan_stomp_targets() -> void:
	_stomp_targets.clear()
	var center: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	_stomp_targets.append(center)
	var extra_count: int = 5 if phase >= 2 else 3
	for i: int in range(extra_count):
		var ang: float = (TAU * float(i) / float(extra_count)) + _rng.randf_range(-0.32, 0.32)
		var r: float = _rng.randf_range(120.0, 260.0)
		_stomp_targets.append(center + Vector2.from_angle(ang) * r)

func _detonate_stomps() -> void:
	var hit_player: bool = false
	for pos: Vector2 in _stomp_targets:
		if is_inside_tree():
			VFXManager.spawn_hit_spark(pos, Color(2.35, 1.72, 0.24, 1.0), 1.45)
			VFXManager.spawn_aura_pulse(pos, STOMP_RADIUS_PX, Color(2.35, 1.72, 0.24, 0.90), Color(2.25, 0.34, 0.48, 0.85), 0.36)
		if not hit_player and _target is PlayerController and is_instance_valid(_target):
			var p: PlayerController = _target as PlayerController
			if p.global_position.distance_to(pos) <= STOMP_RADIUS_PX + 10.0:
				hit_player = p.take_damage(STOMP_DAMAGE, &"boss_nailong_stomp")
	if is_inside_tree():
		VFXManager.add_camera_trauma(0.32)
	if phase >= 2:
		summon_requested.emit(global_position, 3)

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
		if _attack_pose_active:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.8)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.35, 1.65, 0.22, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.08, 0.34, pulse))
		elif phase >= 2:
			var p2_pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.25, 0.32, 0.52, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.06, 0.22, p2_pulse))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_pulse_phase * (1.2 if _attack_pose_active else 0.55)) * (6.0 if _attack_pose_active else 4.0)
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)

func _get_default_placeholder_texture() -> Texture2D:
	return _idle_tex if _idle_tex != null else PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture()

func _get_drop_in_art_path() -> String:
	return ""

func _get_hazard_source_id() -> StringName:
	return &"boss_nailong"

func _draw() -> void:
	var aura_col: Color = Color(2.35, 0.32, 0.72, 0.90) if phase >= 2 else Color(2.25, 1.72, 0.22, 0.85)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0, 0.0, TAU, 48, aura_col, 3.4, true)
	if state == BehaviorState.BELLY_WINDUP and not is_dead:
		var lane_len: float = BELLY_SPEED_PX * BELLY_DURATION_SEC * (1.14 if phase >= 2 else 1.0)
		var perp: Vector2 = Vector2(-locked_dir.y, locked_dir.x) * (hit_radius_px * 0.74)
		var poly: PackedVector2Array = PackedVector2Array([
			-perp,
			perp,
			locked_dir * lane_len + perp,
			locked_dir * lane_len - perp,
		])
		draw_colored_polygon(poly, Color(1.0, 0.72, 0.14, 0.22))
		draw_dashed_line(Vector2.ZERO, locked_dir * lane_len, Color(2.35, 1.78, 0.24, 0.96), 5.0, 16.0, true, true)
	if state == BehaviorState.STOMP_WINDUP and not is_dead:
		var progress: float = clampf(1.0 - (_state_timer / STOMP_WINDUP_SEC), 0.0, 1.0)
		for world_pos: Vector2 in _stomp_targets:
			var lp: Vector2 = to_local(world_pos)
			draw_circle(lp, STOMP_RADIUS_PX, Color(1.0, 0.72, 0.14, 0.16 + 0.18 * progress))
			draw_arc(lp, STOMP_RADIUS_PX, 0.0, TAU, 36, Color(2.35, 1.72, 0.24, 0.95), 3.2, true)
			draw_arc(lp, STOMP_RADIUS_PX * maxf(1.0 - progress, 0.06), 0.0, TAU, 32, Color(2.30, 0.28, 0.45, 0.92), 2.4, true)

	draw_set_transform(Vector2(0.0, 38.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.15, Color(0.02, 0.03, 0.06, 0.72))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_boss_anti_melt_shield()

func _ensure_boss_badge() -> void:
	if get_node_or_null(^"BossBadge") != null:
		return
	var badge: Label = Label.new()
	badge.name = "BossBadge"
	badge.text = "🦖 奶龙 BOSS"
	badge.position = Vector2(-58.0, -104.0)
	badge.size = Vector2(116.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.26, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.10, 0.04, 0.02, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

class_name EnemyBossDDL
extends EnemyBase
## 阶段一终局 Boss：《终极甲方 · DDL 裁决机》
##
## 两阶段三招式循环：
## - 招式 A（需求螺旋弹幕）：连续发射旋转品红 HDR 弹幕（is_boss = true，冲刺擦弹 +12 奥义能量）；
## - 招式 B（紧急加塞冲锋）：地面 0.75s 红色预警走廊后高速冲撞，P2 狂暴升级为连续 2 段折返冲锋；
## - 招式 C（全员加班雷区）：在主角周围生成延迟红圈雷区（1.05s 收缩预警后引爆），P2 附带召唤小怪。

const BOSS_DISPLAY_NAME: String = "终极甲方 · DDL 裁决机"
const ART_PATH_BOSS_DDL: String = "res://assets/art/spr_enemy_boss_ddl.png"

const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 2.10
const ABILITY_COOLDOWN_P2: float = 1.45

const SPIRAL_WINDUP_SEC: float = 0.55
const SPIRAL_WAVE_INTERVAL_SEC: float = 0.34
const SPIRAL_WAVE_COUNT: int = 3
const SPIRAL_BULLET_SPEED_PX: float = 265.0
const SPIRAL_BULLET_RADIUS_PX: float = 13.0
const SPIRAL_BULLET_DAMAGE: float = 24.0

const DASH_WINDUP_SEC: float = 0.75
const DASH_DURATION_SEC: float = 0.48
const DASH_SPEED_PX: float = 520.0

const MINE_WINDUP_SEC: float = 1.05
const MINE_RADIUS_PX: float = 78.0
const MINE_DAMAGE: float = 30.0

enum BehaviorState {
	CHASE = 0,
	SPIRAL_WINDUP = 1,
	SPIRAL_FIRING = 2,
	DASH_WINDUP = 3,
	DASHING = 4,
	MINE_WINDUP = 5,
}

## Boss 切换阶段时发出（1 -> 2）。
signal phase_changed(new_phase: int)
## Boss 释放大招预警时发出（供 HUD 播报）。
signal boss_telegraph(label: String)
## Boss P2 阶段请求召唤小怪助阵时发出。
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var locked_dir: Vector2 = Vector2.RIGHT

var _ability_timer: float = 1.35
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _spiral_waves_left: int = 0
var _spiral_angle_offset: float = 0.0
var _dashes_left: int = 0
var _mine_targets: Array[Vector2] = []
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 13500.0
	move_speed = 96.0
	contact_damage = 40.0
	hit_radius_px = 52.0
	separation_radius_px = 110.0
	separation_strength = 40.0
	knockback_resistance = 0.92
	is_boss_enemy = true

func _ready() -> void:
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and body_sprite.texture != null and body_sprite.texture.get_width() > 0:
		_sprite_base_scale = clampf(152.0 / float(body_sprite.texture.get_width()), 0.35, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.95, 0.16, 0.56, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.6)
	_ensure_boss_badge()

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if not killed and not is_dead and phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
		_enter_phase_2()
	return killed

## 供自动化测试或脚本直接扣血的便捷入口（自动处理击退、P2 切换与致死击杀事件）。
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
		_flash_material.set_shader_parameter(&"outline_color", Color(2.35, 0.20, 0.92, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.2)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.2, 0.28, 1.45, 1.0), 1.6)
		VFXManager.add_camera_trauma(0.45)
	phase_changed.emit(2)
	queue_redraw()

## 供自动化测试或脚本直接触发一次螺旋弹幕发射。
func fire_spiral_wave() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null:
		return 0
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		24,
		true
	)
	var bullet_count: int = 14 if phase >= 2 else 10
	var speed: float = SPIRAL_BULLET_SPEED_PX * (1.14 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var spawned: int = 0
	for i: int in range(bullet_count):
		var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
		if not (node is HazardBase):
			continue
		var hazard: HazardBase = node as HazardBase
		var ang: float = _spiral_angle_offset + (TAU * float(i) / float(bullet_count))
		var shot_dir: Vector2 = Vector2.from_angle(ang)
		hazard.visible = true
		hazard.is_contact_hazard = false
		hazard.global_position = global_position + shot_dir * (hit_radius_px + 12.0)
		hazard.configure(true, SPIRAL_BULLET_DAMAGE, &"boss_ddl_spiral", shot_dir * speed, SPIRAL_BULLET_RADIUS_PX, 8.0)
		spawned += 1
	_spiral_angle_offset = wrapf(_spiral_angle_offset + (0.28 if phase >= 2 else 0.22), 0.0, TAU)
	return spawned

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (11.0 if phase >= 2 else 7.5)
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	match state:
		BehaviorState.CHASE:
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.5 * dt)
			if body_sprite != null and absf(dir_to_target.x) > 0.08:
				body_sprite.flip_h = dir_to_target.x < 0.0
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.SPIRAL_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.SPIRAL_FIRING
				_spiral_waves_left = SPIRAL_WAVE_COUNT + (1 if phase >= 2 else 0)
				_state_timer = 0.0

		BehaviorState.SPIRAL_FIRING:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				fire_spiral_wave()
				trigger_squash(Vector2(1.18, 0.86))
				_spiral_waves_left -= 1
				if _spiral_waves_left <= 0:
					_finish_attack()
				else:
					_state_timer = SPIRAL_WAVE_INTERVAL_SEC * (0.85 if phase >= 2 else 1.0)

		BehaviorState.DASH_WINDUP:
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.DASHING
				_state_timer = DASH_DURATION_SEC
				if contact_hazard != null:
					contact_hazard.reassign_hazard_id()
				trigger_squash(Vector2(1.38, 0.70))
				queue_redraw()

		BehaviorState.DASHING:
			var dash_spd: float = DASH_SPEED_PX * (1.15 if phase >= 2 else 1.0)
			ai_velocity = locked_dir * dash_spd
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				_dashes_left -= 1
				if _dashes_left > 0:
					locked_dir = dir_to_target
					state = BehaviorState.DASH_WINDUP
					_state_timer = DASH_WINDUP_SEC * 0.72
					ai_velocity = Vector2.ZERO
					queue_redraw()
				else:
					_finish_attack()

		BehaviorState.MINE_WINDUP:
			ai_velocity = dir_to_target * (move_speed * 0.35)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_detonate_mines()
				_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	locked_dir = dir_to_target
	ai_velocity = Vector2.ZERO
	trigger_squash(Vector2(1.24, 0.80))

	match idx:
		0:
			state = BehaviorState.SPIRAL_WINDUP
			_state_timer = SPIRAL_WINDUP_SEC
			_spiral_angle_offset = dir_to_target.angle()
			boss_telegraph.emit("Boss 施放：需求螺旋弹幕！")
		1:
			state = BehaviorState.DASH_WINDUP
			_state_timer = DASH_WINDUP_SEC
			_dashes_left = 2 if phase >= 2 else 1
			boss_telegraph.emit("Boss 施放：紧急加塞冲锋！" if phase == 1 else "Boss 二段折返冲锋！")
		_:
			state = BehaviorState.MINE_WINDUP
			_state_timer = MINE_WINDUP_SEC
			_plan_mine_targets()
			boss_telegraph.emit("Boss 施放：全员加班雷区！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	_mine_targets.clear()
	queue_redraw()

func _plan_mine_targets() -> void:
	_mine_targets.clear()
	var center: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	_mine_targets.append(center)
	var extra_count: int = 5 if phase >= 2 else 3
	for i: int in range(extra_count):
		var ang: float = (TAU * float(i) / float(extra_count)) + _rng.randf_range(-0.35, 0.35)
		var r: float = _rng.randf_range(120.0, 260.0)
		_mine_targets.append(center + Vector2.from_angle(ang) * r)

func _detonate_mines() -> void:
	var hit_player: bool = false
	for pos: Vector2 in _mine_targets:
		if is_inside_tree():
			VFXManager.spawn_hit_spark(pos, Color(2.15, 0.24, 0.44, 1.0), 1.35)
		if not hit_player and _target is PlayerController and is_instance_valid(_target):
			var p: PlayerController = _target as PlayerController
			if p.global_position.distance_to(pos) <= MINE_RADIUS_PX + 10.0:
				hit_player = p.take_damage(MINE_DAMAGE, &"boss_ddl_mine")
	if is_inside_tree():
		VFXManager.add_camera_trauma(0.28)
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
		if state == BehaviorState.SPIRAL_WINDUP or state == BehaviorState.DASH_WINDUP or state == BehaviorState.MINE_WINDUP:
			var pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 2.6)
			_flash_material.set_shader_parameter(&"tint_color", Color(2.25, 0.18, 0.92, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.18, 0.68, pulse))
		elif phase >= 2:
			var p2_pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
			_flash_material.set_shader_parameter(&"tint_color", Color(1.95, 0.16, 0.42, 1.0))
			_flash_material.set_shader_parameter(&"tint_mix", lerpf(0.06, 0.22, p2_pulse))
		else:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
	var bob: float = sin(_pulse_phase * 0.5) * 4.5
	body_sprite.scale = _squash_scale * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, bob)

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_boss_ddl_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_BOSS_DDL

func _get_hazard_source_id() -> StringName:
	return &"boss_ddl"

func _draw() -> void:
	# 脚下威压光环
	var aura_col: Color = Color(2.15, 0.18, 0.85, 0.90) if phase >= 2 else Color(1.85, 0.18, 0.36, 0.78)
	draw_arc(Vector2.ZERO, hit_radius_px + 10.0, 0.0, TAU, 48, aura_col, 3.2, true)
	if phase >= 2:
		var r2: float = hit_radius_px + 18.0 + sin(_pulse_phase) * 4.0
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 48, Color(2.25, 0.36, 1.15, 0.55), 2.0, true)

	# 冲锋预警走廊
	if state == BehaviorState.DASH_WINDUP and not is_dead:
		var lane_len: float = DASH_SPEED_PX * DASH_DURATION_SEC * (1.15 if phase >= 2 else 1.0)
		var perp: Vector2 = Vector2(-locked_dir.y, locked_dir.x) * (hit_radius_px * 0.72)
		var poly: PackedVector2Array = PackedVector2Array([
			-perp,
			perp,
			locked_dir * lane_len + perp,
			locked_dir * lane_len - perp,
		])
		draw_colored_polygon(poly, Color(1.0, 0.14, 0.32, 0.22))
		draw_dashed_line(Vector2.ZERO, locked_dir * lane_len, Color(2.25, 0.22, 0.45, 0.96), 5.0, 16.0, true, true)

	# 延迟雷区预警红圈（世界坐标转局部坐标绘制）
	if state == BehaviorState.MINE_WINDUP and not is_dead:
		var progress: float = clampf(1.0 - (_state_timer / MINE_WINDUP_SEC), 0.0, 1.0)
		for world_pos: Vector2 in _mine_targets:
			var lp: Vector2 = to_local(world_pos)
			draw_circle(lp, MINE_RADIUS_PX, Color(1.0, 0.14, 0.30, 0.16 + 0.16 * progress))
			draw_arc(lp, MINE_RADIUS_PX, 0.0, TAU, 36, Color(2.15, 0.22, 0.38, 0.94), 3.0, true)
			draw_arc(lp, MINE_RADIUS_PX * maxf(1.0 - progress, 0.06), 0.0, TAU, 32, Color(1.0, 0.86, 0.32, 0.92), 2.4, true)

	# 接地阴影
	draw_set_transform(Vector2(0.0, 32.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.15, Color(0.02, 0.03, 0.06, 0.70))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_boss_anti_melt_shield()

func _ensure_boss_badge() -> void:
	if get_node_or_null(^"BossBadge") != null:
		return
	var badge: Label = Label.new()
	badge.name = "BossBadge"
	badge.text = "👑 BOSS"
	badge.position = Vector2(-46.0, -96.0)
	badge.size = Vector2(92.0, 24.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override(&"font_size", 16)
	badge.add_theme_color_override(&"font_color", Color(1.0, 0.84, 0.28, 1.0))
	badge.add_theme_color_override(&"font_outline_color", Color(0.08, 0.02, 0.06, 1.0))
	badge.add_theme_constant_override(&"outline_size", 5)
	badge.z_index = 25
	add_child(badge)

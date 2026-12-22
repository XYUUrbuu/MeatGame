class_name EnemyBossDDL
extends EnemyBase
## Boss Rush 一审终局 Boss：《终极甲方 · DDL 裁决机》
##
## 两阶段三大独特压制机制（告别千篇一律的直线冲撞与普通圆环）：
## - 招式 A（正弦波浪 KPI 弹幕帘）：左右摆扫的高密度正弦品红/金边 Boss 弹幕墙（is_boss = true，冲刺擦弹 +12 奥义能量）；
## - 招式 B（截稿倒计时收缩牢笼）：以主角为中心降下留有 2 处青蓝逃生缺口的收缩红圈牢笼（320px -> 70px），迫使走位穿缺口或极限冲刺破笼；
## - 招式 C（紧急需求「改！」批注轰炸）：沿主角走位轨迹依次盖下 4/6 张红色「改！」批注方框，按多米诺顺序连环引爆并溅射四向弹幕。

const BOSS_DISPLAY_NAME: String = "终极甲方 · DDL 裁决机"
const ART_PATH_BOSS_DDL: String = "res://assets/art/spr_enemy_boss_ddl.png"

const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 2.05
const ABILITY_COOLDOWN_P2: float = 1.40

const SPIRAL_WINDUP_SEC: float = 0.52
const SPIRAL_WAVE_INTERVAL_SEC: float = 0.28
const SPIRAL_WAVE_COUNT: int = 4
const SPIRAL_BULLET_SPEED_PX: float = 270.0
const SPIRAL_BULLET_RADIUS_PX: float = 13.0
const SPIRAL_BULLET_DAMAGE: float = 24.0

const CAGE_WINDUP_SEC: float = 0.72
const CAGE_DURATION_SEC: float = 1.45
const CAGE_START_RADIUS_PX: float = 325.0
const CAGE_END_RADIUS_PX: float = 68.0
const CAGE_GAP_HALF_RAD: float = 0.44
const CAGE_DAMAGE: float = 28.0

const STAMP_WINDUP_SEC: float = 0.85
const STAMP_STAGGER_SEC: float = 0.22
const STAMP_HALF_SIZE: Vector2 = Vector2(72.0, 44.0)
const STAMP_DAMAGE: float = 30.0

enum BehaviorState {
	CHASE = 0,
	SPIRAL_WINDUP = 1,
	SPIRAL_FIRING = 2,
	DASH_WINDUP = 3,    # 截稿收缩牢笼部署预警
	DASHING = 4,        # 牢笼倒计时收缩 + 终结破笼冲击波
	MINE_WINDUP = 5,    # 「改！」需求批注多米诺连环轰炸
}

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1
var locked_dir: Vector2 = Vector2.RIGHT

var _ability_timer: float = 1.35
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _spiral_waves_left: int = 0
var _spiral_wave_step: int = 0
var _spiral_base_angle: float = 0.0
var _cage_center: Vector2 = Vector2.ZERO
var _cage_radius: float = CAGE_START_RADIUS_PX
var _cage_gap_angle: float = 0.0
var _cage_hit_cooldown: float = 0.0
var _mine_targets: Array[Vector2] = []
var _stamp_next_idx: int = 0
var _stamp_stagger_timer: float = 0.0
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

## 返回当前是否处于截稿收缩牢笼激活阶段（供测试观测）。
func is_deadline_cage_active() -> bool:
	return state == BehaviorState.DASH_WINDUP or state == BehaviorState.DASHING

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
		_flash_material.set_shader_parameter(&"outline_color", Color(2.35, 0.20, 0.92, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.2)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.2, 0.28, 1.45, 1.0), 1.6)
		VFXManager.add_camera_trauma(0.32)
	phase_changed.emit(2)
	queue_redraw()

## 发射一波正弦波浪 KPI 弹幕帘（is_boss = true，支持擦弹 +12 奥义能量，保留旧方法名兼容所有测试）。
func fire_spiral_wave() -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	_ensure_hazard_pool()
	var bullet_count: int = 12 if phase >= 2 else 9
	var speed: float = SPIRAL_BULLET_SPEED_PX * (1.14 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var sway: float = sin(float(_spiral_wave_step) * 1.15) * 0.42
	var spread: float = 1.85 if phase >= 2 else 1.55
	var spawned: int = 0
	for i: int in range(bullet_count):
		var ratio: float = (float(i) / float(maxi(bullet_count - 1, 1))) - 0.5
		var ang: float = _spiral_base_angle + sway + ratio * spread
		# 交替速度营造起伏正弦波浪形态
		var wave_spd: float = speed * (1.0 + 0.16 * sin(float(i) * 1.3 + float(_spiral_wave_step)))
		if _spawn_boss_bullet(container, global_position + Vector2.from_angle(ang) * (hit_radius_px + 12.0), ang, wave_spd, SPIRAL_BULLET_DAMAGE, SPIRAL_BULLET_RADIUS_PX, &"boss_ddl_sine_curtain", 7.5):
			spawned += 1
	_spiral_wave_step += 1
	return spawned

func _ensure_hazard_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		24,
		true
	)

func _spawn_boss_bullet(
	container: Node,
	origin: Vector2,
	ang: float,
	speed: float,
	dmg: float,
	radius_px: float,
	source_id: StringName,
	lifetime: float
) -> bool:
	var node: Node = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, container)
	if not (node is HazardBase):
		return false
	var hazard: HazardBase = node as HazardBase
	var shot_dir: Vector2 = Vector2.from_angle(ang)
	hazard.visible = true
	hazard.is_contact_hazard = false
	hazard.global_position = origin
	hazard.configure(true, dmg, source_id, shot_dir * speed, radius_px, lifetime)
	return true

func _update_behavior(dt: float, separation: Vector2) -> void:
	_pulse_phase += dt * (11.0 if phase >= 2 else 7.5)
	if _cage_hit_cooldown > 0.0:
		_cage_hit_cooldown = maxf(_cage_hit_cooldown - dt, 0.0)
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
				_spiral_wave_step = 0
				_state_timer = 0.0

		BehaviorState.SPIRAL_FIRING:
			ai_velocity = dir_to_target * (move_speed * 0.20)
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
			# 截稿收缩牢笼部署预警
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.DASHING
				_state_timer = CAGE_DURATION_SEC
				_cage_radius = CAGE_START_RADIUS_PX
				trigger_squash(Vector2(1.30, 0.76))
				queue_redraw()

		BehaviorState.DASHING:
			# 牢笼平滑收缩，玩家穿过两个青色安全缺口或冲刺脱出
			ai_velocity = dir_to_target * (move_speed * 0.30)
			_state_timer = maxf(_state_timer - dt, 0.0)
			var shrink_prog: float = clampf(1.0 - (_state_timer / CAGE_DURATION_SEC), 0.0, 1.0)
			_cage_radius = lerpf(CAGE_START_RADIUS_PX, CAGE_END_RADIUS_PX, shrink_prog)
			_cage_gap_angle = wrapf(_cage_gap_angle + (0.65 if phase >= 2 else 0.38) * dt, 0.0, TAU)
			_check_deadline_cage_hit()
			queue_redraw()
			if _state_timer <= 0.00001:
				_burst_cage_collapse()
				_finish_attack()

		BehaviorState.MINE_WINDUP:
			# 「改！」需求批注方框按多米诺顺序连环引爆
			ai_velocity = dir_to_target * (move_speed * 0.25)
			if _stamp_next_idx == 0 and _state_timer > 0.0:
				_state_timer = maxf(_state_timer - dt, 0.0)
				queue_redraw()
				if _state_timer <= 0.00001:
					_detonate_single_stamp(0)
					_stamp_next_idx = 1
					_stamp_stagger_timer = STAMP_STAGGER_SEC
			else:
				_stamp_stagger_timer = maxf(_stamp_stagger_timer - dt, 0.0)
				queue_redraw()
				if _stamp_stagger_timer <= 0.00001:
					if _stamp_next_idx < _mine_targets.size():
						_detonate_single_stamp(_stamp_next_idx)
						_stamp_next_idx += 1
						_stamp_stagger_timer = STAMP_STAGGER_SEC
					else:
						if phase >= 2:
							summon_requested.emit(global_position, 3)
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
			_spiral_base_angle = dir_to_target.angle()
			boss_telegraph.emit("DDL 裁决机：正弦波浪 KPI 弹幕帘！")
		1:
			state = BehaviorState.DASH_WINDUP
			_state_timer = CAGE_WINDUP_SEC
			_cage_center = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
			_cage_radius = CAGE_START_RADIUS_PX
			_cage_gap_angle = _rng.randf_range(0.0, TAU)
			boss_telegraph.emit("DDL 裁决机：截稿倒计时收缩牢笼！（找青色缺口突围）")
		_:
			state = BehaviorState.MINE_WINDUP
			_state_timer = STAMP_WINDUP_SEC
			_stamp_next_idx = 0
			_stamp_stagger_timer = 0.0
			_plan_revision_stamps()
			boss_telegraph.emit("DDL 裁决机：紧急需求「改！」批注连环轰炸！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	_mine_targets.clear()
	_stamp_next_idx = 0
	queue_redraw()

func _check_deadline_cage_hit() -> void:
	if _cage_hit_cooldown > 0.0 or not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var p: PlayerController = _target as PlayerController
	if p.is_dashing:
		return
	var offset: Vector2 = p.global_position - _cage_center
	var dist: float = offset.length()
	if absf(dist - _cage_radius) > 18.0:
		return
	var ang: float = offset.angle()
	var diff_a: float = absf(angle_difference(ang, _cage_gap_angle))
	var diff_b: float = absf(angle_difference(ang, _cage_gap_angle + PI))
	if diff_a <= CAGE_GAP_HALF_RAD or diff_b <= CAGE_GAP_HALF_RAD:
		return
	if p.take_damage(CAGE_DAMAGE, &"boss_ddl_cage"):
		_cage_hit_cooldown = 0.45

func _burst_cage_collapse() -> void:
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(_cage_center, 145.0, Color(2.30, 0.24, 0.62, 0.94), Color(1.0, 0.84, 0.24, 0.88), 0.36)
		VFXManager.add_camera_trauma(0.20)
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return
	_ensure_hazard_pool()
	var burst_cnt: int = 10 if phase >= 2 else 8
	for i: int in range(burst_cnt):
		var ang: float = _cage_gap_angle + (TAU * float(i) / float(burst_cnt))
		_spawn_boss_bullet(container, _cage_center, ang, 245.0 * projectile_speed_multiplier, SPIRAL_BULLET_DAMAGE, 12.0, &"boss_ddl_cage_burst", 6.0)

func _plan_revision_stamps() -> void:
	_mine_targets.clear()
	var origin: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	var lead_dir: Vector2 = locked_dir
	if _target is PlayerController and is_instance_valid(_target):
		var pv: Vector2 = (_target as PlayerController).velocity
		if pv.length_squared() > 25.0:
			lead_dir = pv.normalized()
	var count: int = 6 if phase >= 2 else 4
	for i: int in range(count):
		var perp: Vector2 = Vector2(-lead_dir.y, lead_dir.x)
		var lateral: float = (1.0 if (i % 2 == 0) else -1.0) * (36.0 if i > 0 else 0.0)
		var pos: Vector2 = origin + lead_dir * (float(i) * 92.0) + perp * lateral
		pos.x = clampf(pos.x, -1240.0, 1240.0)
		pos.y = clampf(pos.y, -1240.0, 1240.0)
		_mine_targets.append(pos)

func _detonate_single_stamp(idx: int) -> void:
	if idx < 0 or idx >= _mine_targets.size():
		return
	var pos: Vector2 = _mine_targets[idx]
	if is_inside_tree():
		VFXManager.spawn_hit_spark(pos, Color(2.35, 0.22, 0.44, 1.0), 1.40)
		VFXManager.add_camera_trauma(0.14)
	if _target is PlayerController and is_instance_valid(_target):
		var p: PlayerController = _target as PlayerController
		var dx: float = absf(p.global_position.x - pos.x)
		var dy: float = absf(p.global_position.y - pos.y)
		if dx <= STAMP_HALF_SIZE.x + 10.0 and dy <= STAMP_HALF_SIZE.y + 10.0:
			p.take_damage(STAMP_DAMAGE, &"boss_ddl_revision_stamp")
	var container: Node = _resolve_hazards_container()
	if container != null and is_instance_valid(container):
		_ensure_hazard_pool()
		for k: int in range(4):
			var ang: float = PI * 0.25 + float(k) * (PI * 0.5)
			_spawn_boss_bullet(container, pos, ang, 230.0 * projectile_speed_multiplier, SPIRAL_BULLET_DAMAGE * 0.85, 11.0, &"boss_ddl_stamp_shard", 5.2)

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
	var font: Font = ThemeDB.fallback_font
	var aura_col: Color = Color(2.15, 0.18, 0.85, 0.90) if phase >= 2 else Color(1.85, 0.18, 0.36, 0.78)
	draw_arc(Vector2.ZERO, hit_radius_px + 10.0, 0.0, TAU, 48, aura_col, 3.2, true)
	if phase >= 2:
		var r2: float = hit_radius_px + 18.0 + sin(_pulse_phase) * 4.0
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 48, Color(2.25, 0.36, 1.15, 0.55), 2.0, true)

	# 1. 截稿收缩牢笼（双青色逃生缺口 + 红品红闭合壁）
	if (state == BehaviorState.DASH_WINDUP or state == BehaviorState.DASHING) and not is_dead:
		var clp: Vector2 = to_local(_cage_center)
		var is_active: bool = state == BehaviorState.DASHING
		var wall_col: Color = Color(2.40, 0.20, 0.46, 0.95) if is_active else Color(2.15, 0.22, 0.48, 0.52)
		var wall_w: float = 8.0 if is_active else 4.0
		var a1_start: float = _cage_gap_angle + CAGE_GAP_HALF_RAD
		var a1_end: float = _cage_gap_angle + PI - CAGE_GAP_HALF_RAD
		var a2_start: float = _cage_gap_angle + PI + CAGE_GAP_HALF_RAD
		var a2_end: float = _cage_gap_angle + TAU - CAGE_GAP_HALF_RAD
		draw_arc(clp, _cage_radius, a1_start, a1_end, 28, wall_col, wall_w, true)
		draw_arc(clp, _cage_radius, a2_start, a2_end, 28, wall_col, wall_w, true)
		# 青色高亮逃生门框提示
		draw_arc(clp, _cage_radius, _cage_gap_angle - CAGE_GAP_HALF_RAD, _cage_gap_angle + CAGE_GAP_HALF_RAD, 12, Color(0.28, 2.05, 2.35, 0.85), 3.0, true)
		draw_arc(clp, _cage_radius, _cage_gap_angle + PI - CAGE_GAP_HALF_RAD, _cage_gap_angle + PI + CAGE_GAP_HALF_RAD, 12, Color(0.28, 2.05, 2.35, 0.85), 3.0, true)

	# 2. 「改！」需求批注矩形连环轰炸区
	if state == BehaviorState.MINE_WINDUP and not is_dead:
		for s_idx: int in range(_stamp_next_idx, _mine_targets.size()):
			var lp: Vector2 = to_local(_mine_targets[s_idx])
			var is_next: bool = (s_idx == _stamp_next_idx)
			var box: Rect2 = Rect2(lp - STAMP_HALF_SIZE, STAMP_HALF_SIZE * 2.0)
			draw_rect(box, Color(1.0, 0.14, 0.30, 0.30 if is_next else 0.14), true)
			draw_rect(box, Color(2.35, 0.26, 0.46, 0.96 if is_next else 0.62), false, 3.6 if is_next else 2.2)
			draw_rect(box.grow(-6.0), Color(1.0, 0.84, 0.28, 0.85 if is_next else 0.40), false, 1.8)
			if font != null:
				draw_string(font, lp + Vector2(-28.0, 8.0), "改！ #%d" % (s_idx + 1), HORIZONTAL_ALIGNMENT_CENTER, 56.0, 18, Color(1.0, 0.94, 0.62, 0.96 if is_next else 0.68))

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

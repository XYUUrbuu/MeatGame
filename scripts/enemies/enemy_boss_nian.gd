class_name EnemyBossNian
extends EnemyBase
## 第三关《赛博春节不夜城》终局 Boss：《圆头耄耋 · 哈气猫爹》
##
## 两阶段（<=50% HP 进入 P2 哈气狂暴态）三大新春专属特色机制（常态为冷漠飞机耳 C2，蓄力/施技切换尖牙哈气 A2）：
## - 招式 A（怒哈烟花弹幕 · 全屏炸毛）：发射 3/5 枚冲天赛博烟花火箭，落地后盛放 10 向缤纷 HDR 菊花 Boss 弹环（可冲刺擦弹 +12 能量）；
## - 招式 B（天降猫粮元宝雨 · 红包陷阱）：在主角周围依次标定 5/8 处金元宝轰炸区，躲开砸击后地面会留下可拾取招财金元宝（+5 金 / +4 奥义 / +4 血）；
## - 招式 C（飞机耳暴走三连扑 · 震地鞭炮）：2/3 段高速折线扑跃，每次落地激起 155px 震荡波并沿途撒下延迟引爆的串联红鞭炮（P2 末跳额外召唤 3 名护卫）。

const BOSS_DISPLAY_NAME: String = "圆头耄耋 · 哈气猫爹"
const ART_PATH_BOSS_NIAN: String = "res://assets/art/spr_enemy_boss_nian.png"

const PHASE2_HP_RATIO: float = 0.50
const ABILITY_COOLDOWN_P1: float = 2.05
const ABILITY_COOLDOWN_P2: float = 1.45

# 招式 A：冲天烟花火箭
const FIREWORK_WINDUP_SEC: float = 0.65
const ROCKET_FLIGHT_SEC: float = 0.68
const ROCKET_BURST_BULLETS_P1: int = 10
const ROCKET_BURST_BULLETS_P2: int = 12
const FIREWORK_BULLET_SPEED_PX: float = 255.0
const FIREWORK_BULLET_RADIUS_PX: float = 12.0
const FIREWORK_BULLET_DAMAGE: float = 24.0

# 招式 B：天降元宝雨 + 地面可拾取招财金元宝
const INGOT_WINDUP_SEC: float = 0.78
const INGOT_DROP_RADIUS_PX: float = 78.0
const INGOT_DROP_DAMAGE: float = 28.0
const LUCKY_INGOT_LIFETIME_SEC: float = 6.50
const LUCKY_INGOT_PICKUP_RADIUS_PX: float = 46.0
const LUCKY_INGOT_GOLD_REWARD: int = 5
const LUCKY_INGOT_ULT_REWARD: float = 4.0
const LUCKY_INGOT_HEAL_REWARD: float = 4.0

# 招式 C：醒狮爆竹莲步 + 延迟红鞭炮串
const LEAP_WINDUP_SEC: float = 0.42
const LEAP_DASH_SEC: float = 0.34
const LEAP_SPEED_P1: float = 560.0
const LEAP_SPEED_P2: float = 670.0
const LEAP_SHOCKWAVE_RADIUS_PX: float = 155.0
const LEAP_SHOCKWAVE_DAMAGE: float = 26.0
const FIRECRACKER_FUSE_SEC: float = 0.70
const FIRECRACKER_BLAST_RADIUS_PX: float = 76.0
const FIRECRACKER_BLAST_DAMAGE: float = 22.0

enum BehaviorState {
	CHASE = 0,
	FIREWORK_WINDUP = 1,
	INGOT_WINDUP = 2,
	LION_LEAP_WINDUP = 3,
	LION_LEAP_DASH = 4,
}

class _FireworkRocket extends RefCounted:
	var start_pos: Vector2 = Vector2.ZERO
	var target_pos: Vector2 = Vector2.ZERO
	var current_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var duration: float = 0.68
	var color: Color = Color(1.0, 0.30, 0.24, 1.0)

class _IngotZone extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var delay: float = 0.78
	var detonated: bool = false

class _LuckyIngot extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var remaining: float = 6.50

class _TrailFirecracker extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var fuse: float = 0.70

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _attack_pose_active: bool = false
var _ability_timer: float = 1.25
var _state_timer: float = 0.0
var _pattern_cursor: int = 0
var _rockets: Array[_FireworkRocket] = []
var _ingot_zones: Array[_IngotZone] = []
var _lucky_ingots: Array[_LuckyIngot] = []
var _trail_firecrackers: Array[_TrailFirecracker] = []
var _collected_lucky_ingots: int = 0
var _leaps_left: int = 0
var _leap_dir: Vector2 = Vector2.RIGHT
var _leap_cracker_tick: float = 0.0
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 21500.0
	move_speed = 96.0
	contact_damage = 44.0
	hit_radius_px = 56.0
	separation_radius_px = 118.0
	separation_strength = 42.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	_idle_tex = PlaceholderArtEnemiesExt.get_boss_nian_texture()
	_attack_tex = PlaceholderArtEnemiesExt.get_boss_nian_attack_texture()
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(184.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(2.35, 0.38, 0.22, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.4)
	_set_attack_pose(false)
	_ensure_boss_badge()

## 查询当前是否处于圆头耄耋尖牙哈气攻击态立绘（供自动化测试与视觉同步校验）。
func is_attack_sprite_active() -> bool:
	return _attack_pose_active

func _set_attack_pose(active: bool) -> void:
	_attack_pose_active = active
	if body_sprite == null:
		return
	var target_tex: Texture2D = _attack_tex if active else _idle_tex
	if target_tex != null and target_tex.get_width() > 0 and body_sprite.texture != target_tex:
		body_sprite.texture = target_tex
		_sprite_base_scale = clampf(184.0 / float(target_tex.get_width()), 0.15, 1.5)

func set_hazards_container(container: Node2D) -> void:
	hazards_container = container

func get_boss_display_name() -> String:
	return BOSS_DISPLAY_NAME

func get_phase() -> int:
	return phase

func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)

func get_active_rocket_count() -> int:
	return _rockets.size()

func get_active_ingot_count() -> int:
	return _ingot_zones.size() + _lucky_ingots.size()

func get_active_firecracker_count() -> int:
	return _trail_firecrackers.size()

func get_collected_lucky_ingots() -> int:
	return _collected_lucky_ingots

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
	move_speed = 114.0
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(2.45, 1.82, 0.24, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.4)
	trigger_squash(Vector2(1.36, 0.72))
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.45, 1.80, 0.26, 1.0), 1.8)
		VFXManager.spawn_aura_pulse(global_position, 240.0, Color(2.40, 0.34, 0.22, 0.96), Color(2.45, 1.92, 0.28, 0.94), 0.48)
		VFXManager.add_camera_trauma(0.32)
	phase_changed.emit(2)
	queue_redraw()

## 立即齐射一轮菊花烟花 Boss 弹环（is_boss = true，冲刺擦弹 +12 奥义能量，兼容自动化测试直调）。
func fire_firework_salvo(origin_override: Vector2 = Vector2(INF, INF)) -> int:
	var container: Node = _resolve_hazards_container()
	if container == null or not is_instance_valid(container):
		return 0
	_ensure_hazard_pool()
	var origin: Vector2 = global_position if is_inf(origin_override.x) else origin_override
	var count: int = ROCKET_BURST_BULLETS_P2 if phase >= 2 else ROCKET_BURST_BULLETS_P1
	var speed: float = FIREWORK_BULLET_SPEED_PX * (1.12 if phase >= 2 else 1.0) * projectile_speed_multiplier
	var base_ang: float = _rng.randf_range(0.0, TAU)
	var spawned: int = 0
	for i: int in range(count):
		var ang: float = base_ang + (TAU * float(i) / float(count))
		if _spawn_boss_bullet(container, origin, ang, speed, FIREWORK_BULLET_DAMAGE, FIREWORK_BULLET_RADIUS_PX, &"boss_nian_firework", 6.2):
			spawned += 1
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
	_pulse_phase += dt * (12.0 if phase >= 2 else 8.5)
	_tick_rockets(dt)
	_tick_ingot_zones(dt)
	_tick_lucky_ingots(dt)
	_tick_trail_firecrackers(dt)

	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT
	if body_sprite != null and absf(dir_to_target.x) > 0.12:
		body_sprite.flip_h = dir_to_target.x < 0.0

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.2 * dt)
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_start_next_attack(dir_to_target)

		BehaviorState.FIREWORK_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_launch_firework_rockets()
				trigger_squash(Vector2(1.24, 0.78))
				_finish_attack()

		BehaviorState.INGOT_WINDUP:
			ai_velocity = dir_to_target * (move_speed * 0.28)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_finish_attack()

		BehaviorState.LION_LEAP_WINDUP:
			ai_velocity = Vector2.ZERO
			_leap_dir = dir_to_target
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				state = BehaviorState.LION_LEAP_DASH
				_state_timer = LEAP_DASH_SEC
				_leap_cracker_tick = 0.08
				trigger_squash(Vector2(1.30, 0.74))
				if is_inside_tree():
					AudioManager.play_sfx(&"sfx_dash", 0.06, 0.5, 0.04)

		BehaviorState.LION_LEAP_DASH:
			var leap_spd: float = LEAP_SPEED_P2 if phase >= 2 else LEAP_SPEED_P1
			ai_velocity = _leap_dir * leap_spd
			_leap_cracker_tick -= dt
			if _leap_cracker_tick <= 0.0:
				_leap_cracker_tick = 0.11
				var fc: _TrailFirecracker = _TrailFirecracker.new()
				fc.pos = global_position
				fc.fuse = FIRECRACKER_FUSE_SEC
				_trail_firecrackers.append(fc)
			_state_timer = maxf(_state_timer - dt, 0.0)
			queue_redraw()
			if _state_timer <= 0.00001:
				_emit_leap_shockwave()
				_leaps_left -= 1
				if _leaps_left > 0:
					state = BehaviorState.LION_LEAP_WINDUP
					_state_timer = LEAP_WINDUP_SEC * 0.75
				else:
					if phase >= 2:
						summon_requested.emit(global_position, 3)
					_finish_attack()

func _start_next_attack(dir_to_target: Vector2) -> void:
	var idx: int = _pattern_cursor % 3
	_pattern_cursor += 1
	ai_velocity = Vector2.ZERO
	_set_attack_pose(true)
	trigger_squash(Vector2(1.22, 0.80))

	match idx:
		0:
			state = BehaviorState.FIREWORK_WINDUP
			_state_timer = FIREWORK_WINDUP_SEC
			boss_telegraph.emit("圆头耄耋：怒哈烟花弹幕 · 全屏炸毛！")
		1:
			state = BehaviorState.INGOT_WINDUP
			_state_timer = INGOT_WINDUP_SEC + 0.35
			_spawn_ingot_rain_zones()
			boss_telegraph.emit("圆头耄耋：天降猫粮元宝雨 · 躲开砸击捡红包！")
		_:
			state = BehaviorState.LION_LEAP_WINDUP
			_state_timer = LEAP_WINDUP_SEC
			_leaps_left = 3 if phase >= 2 else 2
			_leap_dir = dir_to_target
			boss_telegraph.emit("圆头耄耋：飞机耳暴走三连扑 · 震地鞭炮！")
	queue_redraw()

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	_set_attack_pose(false)
	var base_cd: float = ABILITY_COOLDOWN_P2 if phase >= 2 else ABILITY_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.55)
	queue_redraw()

func _launch_firework_rockets() -> void:
	var count: int = 5 if phase >= 2 else 3
	var anchor: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	var palette: Array[Color] = [
		Color(1.0, 0.28, 0.24, 1.0),
		Color(1.0, 0.84, 0.24, 1.0),
		Color(1.0, 0.32, 0.78, 1.0),
		Color(0.28, 0.96, 1.0, 1.0),
		Color(1.0, 0.54, 0.20, 1.0),
	]
	for i: int in range(count):
		var ang: float = (TAU * float(i) / float(count)) + _rng.randf_range(-0.24, 0.24)
		var dist: float = _rng.randf_range(165.0, 310.0)
		var dst: Vector2 = anchor + Vector2.from_angle(ang) * dist
		dst.x = clampf(dst.x, -1260.0, 1260.0)
		dst.y = clampf(dst.y, -1260.0, 1260.0)
		var r: _FireworkRocket = _FireworkRocket.new()
		r.start_pos = global_position
		r.current_pos = global_position
		r.target_pos = dst
		r.duration = ROCKET_FLIGHT_SEC + float(i) * 0.08
		r.color = palette[i % palette.size()]
		_rockets.append(r)

func _tick_rockets(dt: float) -> void:
	if _rockets.is_empty():
		return
	var remain: Array[_FireworkRocket] = []
	for r: _FireworkRocket in _rockets:
		r.elapsed += dt
		var u: float = clampf(r.elapsed / maxf(r.duration, 0.05), 0.0, 1.0)
		r.current_pos = r.start_pos.lerp(r.target_pos, u) + Vector2(0.0, -sin(u * PI) * 68.0)
		if u >= 1.0:
			fire_firework_salvo(r.target_pos)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(r.target_pos, r.color * 1.9, 1.55)
				VFXManager.spawn_aura_pulse(r.target_pos, 118.0, r.color, Color(1.0, 0.86, 0.28, 0.94), 0.36)
				AudioManager.play_sfx(&"sfx_hit_crit", 0.08, -1.0, 0.04)
		else:
			remain.append(r)
	_rockets = remain
	queue_redraw()

func _spawn_ingot_rain_zones() -> void:
	var count: int = 8 if phase >= 2 else 5
	var anchor: Vector2 = _target.global_position if (_target != null and is_instance_valid(_target)) else global_position
	for i: int in range(count):
		var ang: float = (TAU * float(i) / float(count)) + _rng.randf_range(-0.22, 0.22)
		var dist: float = 0.0 if i == 0 else _rng.randf_range(120.0, 320.0)
		var pos: Vector2 = anchor + Vector2.from_angle(ang) * dist
		pos.x = clampf(pos.x, -1260.0, 1260.0)
		pos.y = clampf(pos.y, -1260.0, 1260.0)
		var z: _IngotZone = _IngotZone.new()
		z.pos = pos
		z.delay = INGOT_WINDUP_SEC + float(i) * 0.07
		_ingot_zones.append(z)

func _tick_ingot_zones(dt: float) -> void:
	if _ingot_zones.is_empty():
		return
	var remain: Array[_IngotZone] = []
	for z: _IngotZone in _ingot_zones:
		z.elapsed += dt
		if z.elapsed >= z.delay:
			if _target is PlayerController and is_instance_valid(_target):
				var p: PlayerController = _target as PlayerController
				if p.global_position.distance_to(z.pos) <= INGOT_DROP_RADIUS_PX:
					p.take_damage(INGOT_DROP_DAMAGE, &"boss_nian_ingot")
			var lucky: _LuckyIngot = _LuckyIngot.new()
			lucky.pos = z.pos
			lucky.remaining = LUCKY_INGOT_LIFETIME_SEC
			_lucky_ingots.append(lucky)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(z.pos, Color(2.40, 1.92, 0.30, 1.0), 1.2)
				VFXManager.spawn_aura_pulse(z.pos, INGOT_DROP_RADIUS_PX, Color(2.35, 1.88, 0.26, 0.92), Color(2.20, 0.32, 0.24, 0.84), 0.32)
		else:
			remain.append(z)
	_ingot_zones = remain
	queue_redraw()

func _tick_lucky_ingots(dt: float) -> void:
	if _lucky_ingots.is_empty():
		return
	var remain: Array[_LuckyIngot] = []
	for li: _LuckyIngot in _lucky_ingots:
		li.remaining -= dt
		if li.remaining <= 0.0:
			continue
		if _target is PlayerController and is_instance_valid(_target):
			var p: PlayerController = _target as PlayerController
			if not p.is_dead and p.global_position.distance_to(li.pos) <= LUCKY_INGOT_PICKUP_RADIUS_PX:
				_collected_lucky_ingots += 1
				if p.run_state != null:
					p.run_state.gold += LUCKY_INGOT_GOLD_REWARD
					p.run_state.ult_energy = minf(p.run_state.ult_energy + LUCKY_INGOT_ULT_REWARD, 100.0)
				p.heal(LUCKY_INGOT_HEAL_REWARD)
				if is_inside_tree():
					VFXManager.spawn_comic_pop(li.pos + Vector2(0.0, -24.0), "招财元宝 +%dG" % LUCKY_INGOT_GOLD_REWARD, Color(1.0, 0.88, 0.26, 1.0), 20)
					AudioManager.play_sfx(&"sfx_xp_pickup", 0.08, -2.0, 0.04)
				continue
		remain.append(li)
	_lucky_ingots = remain
	queue_redraw()

func _emit_leap_shockwave() -> void:
	if _target is PlayerController and is_instance_valid(_target):
		var p: PlayerController = _target as PlayerController
		if p.global_position.distance_to(global_position) <= LEAP_SHOCKWAVE_RADIUS_PX:
			p.take_damage(LEAP_SHOCKWAVE_DAMAGE, &"boss_nian_leap")
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(global_position, LEAP_SHOCKWAVE_RADIUS_PX, Color(2.40, 1.76, 0.24, 0.96), Color(2.30, 0.26, 0.22, 0.90), 0.36)
		VFXManager.add_camera_trauma(0.18)

func _tick_trail_firecrackers(dt: float) -> void:
	if _trail_firecrackers.is_empty():
		return
	var container: Node = _resolve_hazards_container()
	var remain: Array[_TrailFirecracker] = []
	for fc: _TrailFirecracker in _trail_firecrackers:
		fc.fuse -= dt
		if fc.fuse <= 0.0:
			if _target is PlayerController and is_instance_valid(_target):
				var p: PlayerController = _target as PlayerController
				if p.global_position.distance_to(fc.pos) <= FIRECRACKER_BLAST_RADIUS_PX:
					p.take_damage(FIRECRACKER_BLAST_DAMAGE, &"boss_nian_firecracker")
			if container != null and is_instance_valid(container):
				_ensure_hazard_pool()
				for k: int in range(4):
					var ang: float = PI * 0.25 + float(k) * (PI * 0.5)
					_spawn_boss_bullet(container, fc.pos, ang, 215.0 * projectile_speed_multiplier, 18.0, 10.0, &"boss_nian_firecracker", 4.2)
			if is_inside_tree():
				VFXManager.spawn_hit_spark(fc.pos, Color(2.45, 0.42, 0.22, 1.0), 1.15)
				VFXManager.spawn_aura_pulse(fc.pos, FIRECRACKER_BLAST_RADIUS_PX, Color(2.35, 0.28, 0.20, 0.95), Color(2.45, 1.88, 0.28, 0.90), 0.26)
		else:
			remain.append(fc)
	_trail_firecrackers = remain
	queue_redraw()

func _resolve_hazards_container() -> Node:
	if hazards_container != null and is_instance_valid(hazards_container):
		return hazards_container
	return get_parent()

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArtEnemiesExt.get_boss_nian_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_BOSS_NIAN

func _get_hazard_source_id() -> StringName:
	return &"boss_nian"

## 圆头耄耋 512×512 高清立绘保持整洁轮廓，无需叠加通用几何围巾块以免遮挡表情细节。
func refresh_new_year_scarf() -> void:
	_new_year_scarf_visible = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	if _new_year_scarf_overlay != null:
		_new_year_scarf_overlay.visible = false

func is_new_year_scarf_visible() -> bool:
	return RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY

func _ensure_boss_badge() -> void:
	var existing: Node = get_node_or_null("BossBadgeLabel")
	if existing != null:
		return
	var lbl: Label = Label.new()
	lbl.name = "BossBadgeLabel"
	lbl.text = "😾 圆头耄耋"
	lbl.position = Vector2(-58.0, -96.0)
	lbl.custom_minimum_size = Vector2(116.0, 22.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override(&"font_size", 14)
	lbl.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.30, 1.0))
	lbl.add_theme_color_override(&"font_outline_color", Color(0.14, 0.02, 0.03, 1.0))
	lbl.add_theme_constant_override(&"outline_size", 4)
	add_child(lbl)

func _draw() -> void:
	super._draw()
	if is_dead:
		return
	_draw_boss_anti_melt_shield()
	var pulse: float = 0.5 + 0.5 * sin(_pulse_phase)

	# 1. 本体喜庆红金光环
	var aura_col: Color = Color(2.35, 1.82, 0.24, 0.72) if phase >= 2 else Color(2.25, 0.32, 0.22, 0.62)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0 + pulse * 4.0, 0.0, TAU, 40, aura_col, 3.0, true)

	# 2. 醒狮扑跃方向预警线
	if state == BehaviorState.LION_LEAP_WINDUP:
		var end_p: Vector2 = _leap_dir * 320.0
		draw_line(Vector2.ZERO, end_p, Color(2.35, 0.36, 0.20, 0.90), 5.0, true)
		draw_arc(end_p, LEAP_SHOCKWAVE_RADIUS_PX * 0.45, 0.0, TAU, 24, Color(1.0, 0.84, 0.24, 0.82), 2.4, true)

	# 3. 飞行中的冲天烟花火箭与落地爆点圈
	for r: _FireworkRocket in _rockets:
		var loc_t: Vector2 = to_local(r.target_pos)
		var loc_c: Vector2 = to_local(r.current_pos)
		var u: float = clampf(r.elapsed / maxf(r.duration, 0.05), 0.0, 1.0)
		draw_arc(loc_t, 52.0 * (1.0 - 0.35 * u), 0.0, TAU, 24, Color(r.color.r, r.color.g, r.color.b, 0.85), 2.6, true)
		draw_line(loc_c, loc_c - (r.target_pos - r.start_pos).normalized() * 24.0, Color(1.0, 0.88, 0.34, 0.92), 4.0, true)
		draw_circle(loc_c, 9.0, r.color)
		draw_circle(loc_c, 4.5, Color.WHITE)

	# 4. 天降元宝雨预警区
	for z: _IngotZone in _ingot_zones:
		var loc_z: Vector2 = to_local(z.pos)
		var prog: float = clampf(z.elapsed / maxf(z.delay, 0.05), 0.0, 1.0)
		draw_circle(loc_z, INGOT_DROP_RADIUS_PX * prog, Color(1.0, 0.78, 0.18, 0.22 + 0.20 * prog))
		draw_arc(loc_z, INGOT_DROP_RADIUS_PX, 0.0, TAU, 32, Color(2.40, 1.84, 0.26, 0.94), 3.0, true)
		var drop_y: float = lerpf(-130.0, -8.0, prog)
		draw_circle(loc_z + Vector2(0.0, drop_y), 14.0, Color(1.0, 0.86, 0.24, 0.96))

	# 5. 地面可拾取招财金元宝
	for li: _LuckyIngot in _lucky_ingots:
		var loc_l: Vector2 = to_local(li.pos)
		var bob: float = sin(_pulse_phase * 1.4 + li.pos.x * 0.05) * 4.0
		draw_circle(loc_l + Vector2(0.0, bob), 18.0, Color(1.0, 0.84, 0.22, 0.26))
		draw_arc(loc_l + Vector2(0.0, bob), 16.0, 0.0, TAU, 20, Color(1.0, 0.90, 0.32, 0.92), 2.2, true)
		draw_rect(Rect2(loc_l + Vector2(-10.0, -6.0 + bob), Vector2(20.0, 12.0)), Color(1.0, 0.82, 0.20, 1.0), true)
		draw_circle(loc_l + Vector2(0.0, -7.0 + bob), 6.0, Color(1.0, 0.95, 0.56, 1.0))

	# 6. 醒狮沿途撒下的延迟引爆红鞭炮串
	for fc: _TrailFirecracker in _trail_firecrackers:
		var loc_f: Vector2 = to_local(fc.pos)
		var prog_f: float = clampf(1.0 - fc.fuse / FIRECRACKER_FUSE_SEC, 0.0, 1.0)
		draw_circle(loc_f, FIRECRACKER_BLAST_RADIUS_PX * prog_f, Color(1.0, 0.22, 0.16, 0.24))
		draw_arc(loc_f, FIRECRACKER_BLAST_RADIUS_PX, 0.0, TAU, 24, Color(2.35, 0.34, 0.20, 0.92), 2.4, true)
		draw_rect(Rect2(loc_f + Vector2(-7.0, -10.0), Vector2(14.0, 20.0)), Color(0.96, 0.14, 0.14, 1.0), true)
		draw_circle(loc_f + Vector2(0.0, -12.0), 4.5 + pulse * 2.5, Color(2.45, 2.0, 0.36, 1.0))

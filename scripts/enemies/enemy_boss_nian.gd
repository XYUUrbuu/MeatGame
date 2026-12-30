class_name EnemyBossNian
extends EnemyBase
## 第三关《赛博春节不夜城》终局 Boss：《圆头耄耋 · 哈气猫爹》
##
## 常态为冷漠飞机耳 C2 立绘，蓄力吸气与哈气施技期间无缝切换尖牙哈气 A2 立绘：
## - 招牌机制（哈气剧毒追踪雾）：蓄力吸气后从尖牙大嘴正面哈出一团体积庞大的紫色毒气云；
##   毒气自嘴部喷涌而出并迅速膨胀至巨型尺寸，随后持续追踪主角且在 Boss 存活期间永不消失；
## - 群体防叠与过载狂暴：多团毒气之间带有柔和排斥力以形成包夹阵型，避免重合成单点；
##   达到同屏永久上限（P1: 6 团 / P2: 8 团）后，后续每次哈气绝不销毁旧毒雾，而是令全场毒雾进入 1.8s 暴走加速并从嘴部喷吐短程毒息；
## - 公平判定与生命周期：所有毒气共享 0.45s 受击冷却并尊重主角冲刺/受击无敌帧；Boss 击杀退场瞬间清空全部毒雾，零残留、零泄漏。

const BOSS_DISPLAY_NAME: String = "圆头耄耋 · 哈气猫爹"
const ART_PATH_BOSS_NIAN: String = "res://assets/art/spr_enemy_boss_nian.png"
const ART_PATH_POISON_GAS: String = "res://assets/art/vfx_boss_maodie_poison_gas.png"

const PHASE2_HP_RATIO: float = 0.50
const INITIAL_ATTACK_DELAY_SEC: float = 1.05
const POISON_COOLDOWN_P1: float = 2.35
const POISON_COOLDOWN_P2: float = 1.65
const POISON_WINDUP_P1_SEC: float = 0.52
const POISON_WINDUP_P2_SEC: float = 0.40
const POISON_EXHALE_SEC: float = 0.44
const EXHALE_PLUME_SEC: float = 0.40

## 尖牙哈气 A2 立绘（512×512，渲染宽度 184px，offset.y=-14）张大嘴部中心相对本体的偏移坐标。
const MOUTH_OFFSET_X: float = 4.0
const MOUTH_OFFSET_Y: float = 22.0

## 紫色追踪毒气云动力学与体积参数（巨型体积 + 永不消失 + 智能包夹追踪，压迫感对标三关终局 Boss）。
const CLOUD_LAUNCH_SCALE: float = 0.42
const CLOUD_LAUNCH_SPEED_P1_PX: float = 540.0
const CLOUD_LAUNCH_SPEED_P2_PX: float = 620.0
const CLOUD_BLOOM_SEC: float = 0.30
const CLOUD_VISUAL_DIAMETER_P1_PX: float = 256.0
const CLOUD_VISUAL_DIAMETER_P2_PX: float = 286.0
const CLOUD_HIT_RADIUS_P1_PX: float = 88.0
const CLOUD_HIT_RADIUS_P2_PX: float = 98.0
const CLOUD_HOMING_SPEED_P1_PX: float = 162.0
const CLOUD_HOMING_SPEED_P2_PX: float = 192.0
const CLOUD_STEER_ACCEL_PX: float = 460.0
const CLOUD_ARENA_LIMIT_PX: float = 1280.0
const CLOUD_REPULSION_DIST_PX: float = 188.0
const CLOUD_REPULSION_STRENGTH_PX: float = 210.0
const CLOUD_BOSS_CLEARANCE_PX: float = 115.0
const CLOUD_LEAD_TIME_SEC: float = 0.44
const CLOUD_FLANK_ANGLE_RAD: float = 0.48
const MAX_POISON_CLOUDS_P1: int = 6
const MAX_POISON_CLOUDS_P2: int = 8
const CLOUD_SURGE_DURATION_SEC: float = 1.80
const CLOUD_SURGE_SPEED_MULT: float = 1.46
const CLOUD_SURGE_SCALE_MULT: float = 1.12
const CLOUD_TRAIL_MAX_POINTS: int = 3
const CLOUD_TRAIL_SAMPLE_SEC: float = 0.11

## 满上限过载哈气时的短程喷吐毒息参数（不计入永久毒雾上限，持续 0.55s）。
const BREATH_PUFF_DURATION_SEC: float = 0.55
const BREATH_PUFF_SPEED_PX: float = 520.0
const BREATH_PUFF_VISUAL_DIAMETER_PX: float = 196.0
const BREATH_PUFF_HIT_RADIUS_PX: float = 74.0

## 毒气持续伤害（跨全部毒雾共享 0.42s 命中冷却，杜绝单帧多团叠伤瞬秒；冲刺穿过毒雾可触发 Boss 级擦弹 +12 奥义）。
const POISON_DAMAGE_P1: float = 18.0
const POISON_DAMAGE_P2: float = 24.0
const POISON_HIT_COOLDOWN_SEC: float = 0.42

## 兼容旧版擦弹测试的菊花烟花弹环参数（仅通过 fire_firework_salvo() 公开辅助接口调用）。
const ROCKET_BURST_BULLETS_P1: int = 10
const ROCKET_BURST_BULLETS_P2: int = 12
const FIREWORK_BULLET_SPEED_PX: float = 255.0
const FIREWORK_BULLET_RADIUS_PX: float = 12.0
const FIREWORK_BULLET_DAMAGE: float = 24.0

## 毒雾图层绝对渲染层级（位于地面之上、主角 z=50 与 Boss z=56 之下）；嘴部吐息层位于 Boss 脸部正前方。
const POISON_LAYER_Z_INDEX: int = 46
const MOUTH_VFX_LAYER_Z_INDEX: int = 58

enum BehaviorState {
	CHASE = 0,
	POISON_WINDUP = 1,
	POISON_EXHALE = 2,
}

class _PoisonGasCloud extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var visual_diameter: float = CLOUD_VISUAL_DIAMETER_P1_PX
	var base_hit_radius: float = CLOUD_HIT_RADIUS_P1_PX
	var bloom_elapsed: float = 0.0
	var bloom_scale: float = CLOUD_LAUNCH_SCALE
	var age: float = 0.0
	var empowered_timer: float = 0.0
	var rotation: float = 0.0
	var rot_speed: float = 0.36
	var phase_seed: float = 0.0
	var trail_tick: float = 0.0
	var trail: Array[Vector2] = []
	var flank_role: int = 0   # 0=预判截击, +1=左翼包夹, -1=右翼包夹
	var graze_id: int = 0

	func get_surge_scale() -> float:
		if empowered_timer <= 0.0:
			return 1.0
		var w: float = clampf(empowered_timer / CLOUD_SURGE_DURATION_SEC, 0.0, 1.0)
		return 1.0 + (CLOUD_SURGE_SCALE_MULT - 1.0) * sin(w * PI)

	func get_effective_radius() -> float:
		return base_hit_radius * bloom_scale * get_surge_scale()

class _BreathPuff extends RefCounted:
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var duration: float = BREATH_PUFF_DURATION_SEC
	var rotation: float = 0.0
	var rot_speed: float = 0.85

signal phase_changed(new_phase: int)
signal boss_telegraph(label: String)
@warning_ignore("unused_signal")
signal summon_requested(world_pos: Vector2, count: int)

var hazards_container: Node2D = null
var state: BehaviorState = BehaviorState.CHASE
var phase: int = 1

var _idle_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _poison_gas_tex: Texture2D = null
var _attack_pose_active: bool = false
var _ability_timer: float = INITIAL_ATTACK_DELAY_SEC
var _state_timer: float = 0.0
var _windup_duration: float = POISON_WINDUP_P1_SEC
var _exhale_dir: Vector2 = Vector2.RIGHT
var _exhale_plume_timer: float = 0.0
var _poison_hit_cooldown: float = 0.0
var _poison_clouds: Array[_PoisonGasCloud] = []
var _breath_puffs: Array[_BreathPuff] = []
var _poison_layer: Node2D = null
var _mouth_vfx_layer: Node2D = null
var _poison_graze_proxy: HazardBase = null
var _prev_target_pos: Vector2 = Vector2.INF
var _target_vel_est: Vector2 = Vector2.ZERO
var _pulse_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	max_hp = 21500.0
	move_speed = 102.0
	contact_damage = 30.0
	hit_radius_px = 56.0
	separation_radius_px = 118.0
	separation_strength = 42.0
	knockback_resistance = 0.94
	is_boss_enemy = true

func _ready() -> void:
	_idle_tex = PlaceholderArtEnemiesExt.get_boss_nian_texture()
	_attack_tex = PlaceholderArtEnemiesExt.get_boss_nian_attack_texture()
	_poison_gas_tex = _load_poison_gas_texture()
	super._ready()
	_rng.randomize()
	z_index = ENEMY_Z_INDEX + 8
	if body_sprite != null and _idle_tex != null and _idle_tex.get_width() > 0:
		body_sprite.texture = _idle_tex
		_sprite_base_scale = clampf(184.0 / float(_idle_tex.get_width()), 0.15, 1.5)
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(1.65, 0.42, 2.05, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 3.2)
	_set_attack_pose(false)
	_ensure_vfx_layers()
	_ensure_poison_graze_proxy()
	_ensure_boss_badge()
	if not stagger_broken.is_connected(_on_stagger_broken):
		stagger_broken.connect(_on_stagger_broken)

func _exit_tree() -> void:
	if stagger_broken.is_connected(_on_stagger_broken):
		stagger_broken.disconnect(_on_stagger_broken)
	_clear_poison_clouds()
	_poison_gas_tex = null

func _on_stagger_broken(_duration_sec: float) -> void:
	if state == BehaviorState.POISON_WINDUP or state == BehaviorState.POISON_EXHALE:
		state = BehaviorState.CHASE
		_state_timer = 0.0
		_set_attack_pose(false)
		var base_cd: float = POISON_COOLDOWN_P2 if phase >= 2 else POISON_COOLDOWN_P1
		_ability_timer = maxf(base_cd * 0.65 * ability_cooldown_multiplier, 0.85)
	_exhale_plume_timer = 0.0
	# 破防瞬间气浪驱散贴身毒雾，为近战流让出干净的 4 秒破防爆发窗口
	for c: _PoisonGasCloud in _poison_clouds:
		var away: Vector2 = c.pos - global_position
		var d: float = away.length()
		if d < 280.0:
			var push_dir: Vector2 = (away / d) if d > 1.0 else Vector2.from_angle(c.phase_seed)
			c.pos = (c.pos + push_dir * (280.0 - d + 40.0)).clamp(
				Vector2(-CLOUD_ARENA_LIMIT_PX, -CLOUD_ARENA_LIMIT_PX),
				Vector2(CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)
			)
			c.vel = push_dir * 160.0
	_queue_all_visual_redraws()

func _ensure_poison_graze_proxy() -> void:
	if _poison_graze_proxy != null and is_instance_valid(_poison_graze_proxy):
		return
	_poison_graze_proxy = HazardBase.new()
	_poison_graze_proxy.name = "PoisonGrazeProxy"
	add_child(_poison_graze_proxy)
	_poison_graze_proxy.visible = false
	_poison_graze_proxy.monitorable = false
	_poison_graze_proxy.monitoring = false
	_poison_graze_proxy.collision_layer = 0
	_poison_graze_proxy.collision_mask = 0
	_poison_graze_proxy.is_boss = true
	_poison_graze_proxy.is_contact_hazard = false
	_poison_graze_proxy.damage = 0.0
	_poison_graze_proxy.source_id = &"boss_nian_poison"
	if _poison_graze_proxy.is_in_group(HazardBase.HAZARD_GROUP):
		_poison_graze_proxy.remove_from_group(HazardBase.HAZARD_GROUP)

func _ensure_vfx_layers() -> void:
	if _poison_layer == null:
		_poison_layer = Node2D.new()
		_poison_layer.name = "PoisonGasLayer"
		_poison_layer.z_as_relative = false
		_poison_layer.z_index = POISON_LAYER_Z_INDEX
		_poison_layer.draw.connect(_on_poison_layer_draw)
		add_child(_poison_layer)
	if _mouth_vfx_layer == null:
		_mouth_vfx_layer = Node2D.new()
		_mouth_vfx_layer.name = "MouthBreathVfxLayer"
		_mouth_vfx_layer.z_as_relative = false
		_mouth_vfx_layer.z_index = MOUTH_VFX_LAYER_Z_INDEX
		_mouth_vfx_layer.draw.connect(_on_mouth_vfx_layer_draw)
		add_child(_mouth_vfx_layer)

func _load_poison_gas_texture() -> Texture2D:
	if _poison_gas_tex != null:
		return _poison_gas_tex
	if ResourceLoader.exists(ART_PATH_POISON_GAS):
		var loaded: Resource = ResourceLoader.load(ART_PATH_POISON_GAS)
		if loaded is Texture2D:
			var tex: Texture2D = loaded as Texture2D
			if tex.get_width() > 0 and tex.get_height() > 0:
				_poison_gas_tex = tex
				return _poison_gas_tex
	var abs_path: String = ProjectSettings.globalize_path(ART_PATH_POISON_GAS)
	if FileAccess.file_exists(abs_path):
		var disk_img: Image = Image.load_from_file(abs_path)
		if disk_img != null and not disk_img.is_empty() and disk_img.get_width() > 0:
			_poison_gas_tex = ImageTexture.create_from_image(disk_img)
			return _poison_gas_tex
	return null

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

## 返回当前场上存活的永久追踪毒气云数量（供自动化测试与视觉审查）。
func get_active_poison_cloud_count() -> int:
	return _poison_clouds.size()

## 返回当前全部追踪毒气云的实时状态快照（pos / radius / age / empowered）。
func get_poison_clouds_snapshot() -> Array[Dictionary]:
	var snap: Array[Dictionary] = []
	for c: _PoisonGasCloud in _poison_clouds:
		snap.append({
			"pos": c.pos,
			"radius": c.get_effective_radius(),
			"age": c.age,
			"empowered": c.empowered_timer > 0.0,
		})
	return snap

## 返回当前阶段允许存在的最大永久毒气云数量（P1: 6 / P2: 8）。
func get_max_poison_clouds() -> int:
	return MAX_POISON_CLOUDS_P2 if phase >= 2 else MAX_POISON_CLOUDS_P1

## 返回尖牙哈气立绘张大嘴部的实时世界坐标（供发射点对齐校验与自动化测试）。
func get_mouth_world_position() -> Vector2:
	var flip_sign: float = -1.0 if (body_sprite != null and body_sprite.flip_h) else 1.0
	return global_position + Vector2(flip_sign * MOUTH_OFFSET_X, MOUTH_OFFSET_Y)

## 查询当前是否已成功加载正式紫色毒气云贴图资源。
func has_poison_gas_texture() -> bool:
	return _poison_gas_tex != null

func apply_damage(amount: float, ctx: AttackContext) -> bool:
	var killed: bool = super.apply_damage(amount, ctx)
	if killed or is_dead:
		_clear_poison_clouds()
	elif phase == 1 and get_hp_ratio() <= PHASE2_HP_RATIO:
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

func _despawn_self() -> void:
	_clear_poison_clouds()
	super._despawn_self()

func on_pool_released() -> void:
	_clear_poison_clouds()
	super.on_pool_released()

func _reset_subclass_for_pool() -> void:
	phase = 1
	move_speed = 102.0
	state = BehaviorState.CHASE
	_ability_timer = INITIAL_ATTACK_DELAY_SEC
	_state_timer = 0.0
	_windup_duration = POISON_WINDUP_P1_SEC
	_exhale_dir = Vector2.RIGHT
	_prev_target_pos = Vector2.INF
	_target_vel_est = Vector2.ZERO
	_pulse_phase = 0.0
	_clear_poison_clouds()
	_set_attack_pose(false)

func _clear_poison_clouds() -> void:
	_poison_clouds.clear()
	_breath_puffs.clear()
	_exhale_plume_timer = 0.0
	_poison_hit_cooldown = 0.0
	_queue_all_visual_redraws()

func _enter_phase_2() -> void:
	phase = 2
	move_speed = 120.0
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"outline_color", Color(2.15, 0.42, 2.35, 1.0))
		_flash_material.set_shader_parameter(&"outline_width", 4.2)
	trigger_squash(Vector2(1.36, 0.72))
	if not _poison_clouds.is_empty():
		_trigger_cloud_surge()
	if is_inside_tree():
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_skill_escape_smoke", 0.05, 1.0, 0.08)
	phase_changed.emit(2)
	_queue_all_visual_redraws()

## 立即齐射一轮菊花烟花 Boss 弹环（is_boss = true，冲刺擦弹 +12 奥义能量，保留作为兼容擦弹测试公开接口）。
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
	_pulse_phase += dt * (9.5 if phase >= 2 else 7.2)
	if _poison_hit_cooldown > 0.0:
		_poison_hit_cooldown = maxf(_poison_hit_cooldown - dt, 0.0)
	if _exhale_plume_timer > 0.0:
		_exhale_plume_timer = maxf(_exhale_plume_timer - dt, 0.0)

	_tick_poison_clouds(dt)
	_tick_breath_puffs(dt)

	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		_queue_all_visual_redraws()
		return

	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir_to_target: Vector2 = (to_target / dist) if dist > 0.001 else Vector2.RIGHT

	if state != BehaviorState.POISON_EXHALE and body_sprite != null and absf(dir_to_target.x) > 0.12:
		body_sprite.flip_h = dir_to_target.x < 0.0

	match state:
		BehaviorState.CHASE:
			_set_attack_pose(false)
			ai_velocity = ai_velocity.move_toward(dir_to_target * move_speed + separation * 0.25, move_speed * 4.2 * dt)
			_ability_timer = maxf(_ability_timer - dt, 0.0)
			if _ability_timer <= 0.00001:
				_begin_poison_windup(dir_to_target)

		BehaviorState.POISON_WINDUP:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_exhale_dir = dir_to_target
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				_execute_poison_exhale()

		BehaviorState.POISON_EXHALE:
			_set_attack_pose(true)
			ai_velocity = Vector2.ZERO
			_state_timer = maxf(_state_timer - dt, 0.0)
			if _state_timer <= 0.00001:
				_finish_attack()

	_queue_all_visual_redraws()

func _begin_poison_windup(dir_to_target: Vector2) -> void:
	state = BehaviorState.POISON_WINDUP
	_windup_duration = POISON_WINDUP_P2_SEC if phase >= 2 else POISON_WINDUP_P1_SEC
	_state_timer = _windup_duration
	_exhale_dir = dir_to_target
	ai_velocity = Vector2.ZERO
	_set_attack_pose(true)
	trigger_squash(Vector2(1.18, 0.84))
	var at_cap: bool = _poison_clouds.size() >= get_max_poison_clouds()
	if at_cap:
		if phase >= 2:
			boss_telegraph.emit("圆头耄耋：P2 毒雾过载狂哈 · 全场紫毒暴走加速！")
		else:
			boss_telegraph.emit("圆头耄耋：毒雾过载狂哈 · 追踪紫毒暴走加速！")
	else:
		if phase >= 2:
			boss_telegraph.emit("圆头耄耋：P2 狂哈剧毒 · 毒雾暴走加速！")
		else:
			boss_telegraph.emit("圆头耄耋：哈气毒雾 · 追踪紫毒来袭！")
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_skill_taunt_pull", 0.06, -1.0, 0.08)
	_queue_all_visual_redraws()

func _execute_poison_exhale() -> void:
	state = BehaviorState.POISON_EXHALE
	_state_timer = POISON_EXHALE_SEC
	_exhale_plume_timer = EXHALE_PLUME_SEC
	_set_attack_pose(true)
	trigger_squash(Vector2(1.28, 0.76))

	var mouth_pos: Vector2 = get_mouth_world_position()
	var launch_dir: Vector2 = _exhale_dir.normalized() if _exhale_dir.length_squared() > 0.001 else Vector2.RIGHT
	if _target != null and is_instance_valid(_target):
		var from_mouth: Vector2 = _target.global_position - mouth_pos
		if from_mouth.length_squared() > 16.0:
			launch_dir = from_mouth.normalized()
	_exhale_dir = launch_dir
	if body_sprite != null and absf(launch_dir.x) > 0.12:
		body_sprite.flip_h = launch_dir.x < 0.0

	if _poison_clouds.size() < get_max_poison_clouds():
		_spawn_poison_cloud(mouth_pos, launch_dir)
	else:
		# 达到永久上限时绝不删除旧毒雾：触发全场毒雾暴走加速 + 从嘴部喷吐短程剧毒哈气
		_trigger_cloud_surge()
		_spawn_breath_puff(mouth_pos, launch_dir)

	if is_inside_tree():
		VFXManager.add_camera_trauma(0.10)
		var vol_db: float = 1.0 if _poison_clouds.size() >= get_max_poison_clouds() else 0.4
		AudioManager.play_sfx(&"sfx_skill_escape_smoke", 0.07, vol_db, 0.06)
	_queue_all_visual_redraws()

func _spawn_poison_cloud(mouth_pos: Vector2, launch_dir: Vector2) -> void:
	var cloud: _PoisonGasCloud = _PoisonGasCloud.new()
	var launch_spd: float = CLOUD_LAUNCH_SPEED_P2_PX if phase >= 2 else CLOUD_LAUNCH_SPEED_P1_PX
	cloud.pos = mouth_pos
	cloud.vel = launch_dir * launch_spd
	cloud.visual_diameter = CLOUD_VISUAL_DIAMETER_P2_PX if phase >= 2 else CLOUD_VISUAL_DIAMETER_P1_PX
	cloud.base_hit_radius = CLOUD_HIT_RADIUS_P2_PX if phase >= 2 else CLOUD_HIT_RADIUS_P1_PX
	cloud.bloom_elapsed = 0.0
	cloud.bloom_scale = CLOUD_LAUNCH_SCALE
	cloud.age = 0.0
	cloud.empowered_timer = 0.0
	cloud.rotation = _rng.randf_range(0.0, TAU)
	var idx: int = _poison_clouds.size()
	var spin_dir: float = 1.0 if ((idx & 1) == 0) else -1.0
	cloud.rot_speed = spin_dir * _rng.randf_range(0.30, 0.44)
	cloud.phase_seed = _rng.randf_range(0.0, TAU)
	var roles: Array[int] = [0, 1, -1]
	cloud.flank_role = roles[idx % roles.size()]
	_ensure_poison_graze_proxy()
	if _poison_graze_proxy != null:
		cloud.graze_id = _poison_graze_proxy.reassign_hazard_id()
	_poison_clouds.append(cloud)

func _trigger_cloud_surge() -> void:
	_ensure_poison_graze_proxy()
	for c: _PoisonGasCloud in _poison_clouds:
		c.empowered_timer = maxf(c.empowered_timer, CLOUD_SURGE_DURATION_SEC)
		if _poison_graze_proxy != null:
			c.graze_id = _poison_graze_proxy.reassign_hazard_id()

func _spawn_breath_puff(mouth_pos: Vector2, launch_dir: Vector2) -> void:
	var puff: _BreathPuff = _BreathPuff.new()
	puff.pos = mouth_pos
	puff.vel = launch_dir * BREATH_PUFF_SPEED_PX
	puff.elapsed = 0.0
	puff.duration = BREATH_PUFF_DURATION_SEC
	puff.rotation = _rng.randf_range(0.0, TAU)
	puff.rot_speed = 0.90 if _rng.randf() >= 0.5 else -0.90
	_breath_puffs.append(puff)

func _finish_attack() -> void:
	state = BehaviorState.CHASE
	_set_attack_pose(false)
	var base_cd: float = POISON_COOLDOWN_P2 if phase >= 2 else POISON_COOLDOWN_P1
	_ability_timer = maxf(base_cd * ability_cooldown_multiplier, 0.85)
	_queue_all_visual_redraws()

func _tick_poison_clouds(dt: float) -> void:
	if _poison_clouds.is_empty():
		return
	var cloud_count: int = _poison_clouds.size()
	var has_target: bool = _target != null and is_instance_valid(_target)
	var target_pos: Vector2 = _target.global_position if has_target else global_position
	if has_target and dt > 0.0001:
		if _prev_target_pos.is_finite():
			var raw_v: Vector2 = (target_pos - _prev_target_pos) / dt
			_target_vel_est = _target_vel_est.lerp(raw_v.limit_length(420.0), clampf(dt * 8.0, 0.0, 1.0))
		_prev_target_pos = target_pos
	else:
		_target_vel_est = Vector2.ZERO
	var base_homing_spd: float = CLOUD_HOMING_SPEED_P2_PX if phase >= 2 else CLOUD_HOMING_SPEED_P1_PX
	var repulse_dist_sq: float = CLOUD_REPULSION_DIST_PX * CLOUD_REPULSION_DIST_PX

	for i: int in range(cloud_count):
		var c: _PoisonGasCloud = _poison_clouds[i]
		c.age += dt
		if c.empowered_timer > 0.0:
			c.empowered_timer = maxf(c.empowered_timer - dt, 0.0)
		var rot_mult: float = 1.65 if c.empowered_timer > 0.0 else 1.0
		c.rotation = wrapf(c.rotation + c.rot_speed * rot_mult * dt, -TAU, TAU)

		# 1. 出嘴平滑膨胀曲线（0.28 -> 1.0 over 0.42s）
		if c.bloom_elapsed < CLOUD_BLOOM_SEC:
			c.bloom_elapsed = minf(c.bloom_elapsed + dt, CLOUD_BLOOM_SEC)
			var u: float = clampf(c.bloom_elapsed / CLOUD_BLOOM_SEC, 0.0, 1.0)
			var ease_u: float = 1.0 - pow(1.0 - u, 3.0)
			c.bloom_scale = lerpf(CLOUD_LAUNCH_SCALE, 1.0, ease_u)
		else:
			c.bloom_scale = 1.0

		# 2. 云团间柔性防叠排斥力（保证多团毒气散开包夹，永不塌缩成同一像素点）
		var repulse: Vector2 = Vector2.ZERO
		for j: int in range(cloud_count):
			if i == j:
				continue
			var other: _PoisonGasCloud = _poison_clouds[j]
			var diff: Vector2 = c.pos - other.pos
			var d_sq: float = diff.length_squared()
			if d_sq >= repulse_dist_sq:
				continue
			if d_sq <= 0.0001:
				var fallback_ang: float = (TAU * float(i) / float(maxi(cloud_count, 1))) + 0.37
				repulse += Vector2.from_angle(fallback_ang)
			else:
				var d: float = sqrt(d_sq)
				var weight: float = (CLOUD_REPULSION_DIST_PX - d) / CLOUD_REPULSION_DIST_PX
				repulse += (diff / d) * weight
		if repulse.length_squared() > 1.96:
			repulse = repulse.normalized() * 1.4

		# 2b. 成熟毒雾轻度避开 Boss 本体中心，防止常驻盖住 Boss 导致近战完全无法贴身输出
		if c.age > 0.90:
			var from_boss: Vector2 = c.pos - global_position
			var db: float = from_boss.length()
			if db > 0.01 and db < CLOUD_BOSS_CLEARANCE_PX:
				repulse += (from_boss / db) * ((CLOUD_BOSS_CLEARANCE_PX - db) / CLOUD_BOSS_CLEARANCE_PX) * 0.85

		# 3. 智能包夹与预判追踪融合（0=预判截击，±1=左右翼包夹，近身 <200px 收拢直扑，杜绝直线排队跟在屁股后）
		var eff_speed: float = base_homing_spd * (CLOUD_SURGE_SPEED_MULT if c.empowered_timer > 0.0 else 1.0)
		var homing_dir: Vector2 = Vector2.ZERO
		if has_target:
			var to_p: Vector2 = target_pos - c.pos
			var dist_p: float = to_p.length()
			if dist_p > 4.0:
				if c.flank_role == 0 and dist_p > 170.0 and _target_vel_est.length_squared() > 400.0:
					var lead_pt: Vector2 = (target_pos + _target_vel_est * CLOUD_LEAD_TIME_SEC).clamp(
						Vector2(-CLOUD_ARENA_LIMIT_PX, -CLOUD_ARENA_LIMIT_PX),
						Vector2(CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)
					)
					var to_lead: Vector2 = lead_pt - c.pos
					homing_dir = to_lead.normalized() if to_lead.length_squared() > 4.0 else (to_p / dist_p)
				elif c.flank_role != 0 and dist_p > 205.0:
					var flank_blend: float = clampf((dist_p - 205.0) / 180.0, 0.0, 1.0)
					homing_dir = (to_p / dist_p).rotated(float(c.flank_role) * CLOUD_FLANK_ANGLE_RAD * flank_blend)
				else:
					homing_dir = to_p / dist_p
		var desired_vel: Vector2 = homing_dir * eff_speed + repulse * CLOUD_REPULSION_STRENGTH_PX
		desired_vel = desired_vel.limit_length(eff_speed * 1.40)

		var bloom_u: float = clampf(c.bloom_elapsed / CLOUD_BLOOM_SEC, 0.0, 1.0)
		var steer_accel: float = CLOUD_STEER_ACCEL_PX * lerpf(0.25, 1.0, bloom_u)
		c.vel = c.vel.move_toward(desired_vel, steer_accel * dt)
		c.pos += c.vel * dt
		c.pos.x = clampf(c.pos.x, -CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)
		c.pos.y = clampf(c.pos.y, -CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)

		# 4. 轻量尾迹烟丝采样（最多 3 个柔雾点）
		if c.bloom_elapsed >= 0.16:
			c.trail_tick += dt
			if c.trail_tick >= CLOUD_TRAIL_SAMPLE_SEC:
				c.trail_tick = 0.0
				c.trail.append(c.pos)
				if c.trail.size() > CLOUD_TRAIL_MAX_POINTS:
					c.trail.remove_at(0)

	# 5. 冲刺穿毒极限擦弹（+12 奥义 / +40% 暴击专注 / 0.15s 慢动作）+ 公平持续毒伤判定
	_check_poison_cloud_graze()
	_apply_poison_damage_check()

func _check_poison_cloud_graze() -> void:
	if _poison_graze_proxy == null or not is_instance_valid(_poison_graze_proxy):
		return
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	if player.is_dead or not player.is_in_dash_iframes() or player.graze_system.has_grazed_this_dash:
		return
	var p_pos: Vector2 = player.global_position
	var ring_pad: float = GrazeSystem.GRAZE_RING_RADIUS_PX
	for c: _PoisonGasCloud in _poison_clouds:
		if c.graze_id <= 0:
			continue
		var graze_r: float = c.get_effective_radius() + ring_pad
		if p_pos.distance_squared_to(c.pos) <= graze_r * graze_r:
			_poison_graze_proxy.hazard_id = c.graze_id
			_poison_graze_proxy.global_position = c.pos
			var gres: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(_poison_graze_proxy)
			if gres.outcome == GrazeSystem.GrazeOutcome.SUCCESS:
				return

func _tick_breath_puffs(dt: float) -> void:
	if _breath_puffs.is_empty():
		return
	var remain: Array[_BreathPuff] = []
	for p: _BreathPuff in _breath_puffs:
		p.elapsed += dt
		if p.elapsed >= p.duration:
			continue
		var drag: float = exp(-3.6 * dt)
		p.vel *= drag
		p.pos += p.vel * dt
		p.pos.x = clampf(p.pos.x, -CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)
		p.pos.y = clampf(p.pos.y, -CLOUD_ARENA_LIMIT_PX, CLOUD_ARENA_LIMIT_PX)
		p.rotation = wrapf(p.rotation + p.rot_speed * dt, -TAU, TAU)
		remain.append(p)
	_breath_puffs = remain
	if not _breath_puffs.is_empty():
		_apply_breath_puff_damage_check()

func _apply_poison_damage_check() -> void:
	if _poison_hit_cooldown > 0.0:
		return
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	if player.is_dead or player.is_invulnerable():
		return
	var p_pos: Vector2 = player.global_position
	var dmg: float = POISON_DAMAGE_P2 if phase >= 2 else POISON_DAMAGE_P1
	for c: _PoisonGasCloud in _poison_clouds:
		var hit_r: float = c.get_effective_radius()
		if p_pos.distance_squared_to(c.pos) <= hit_r * hit_r:
			_deal_poison_hit_to_player(player, dmg)
			break

func _apply_breath_puff_damage_check() -> void:
	if _poison_hit_cooldown > 0.0:
		return
	if not (_target is PlayerController) or not is_instance_valid(_target):
		return
	var player: PlayerController = _target as PlayerController
	if player.is_dead or player.is_invulnerable():
		return
	var p_pos: Vector2 = player.global_position
	var dmg: float = POISON_DAMAGE_P2 if phase >= 2 else POISON_DAMAGE_P1
	for puff: _BreathPuff in _breath_puffs:
		var u: float = clampf(puff.elapsed / maxf(puff.duration, 0.05), 0.0, 1.0)
		var r: float = BREATH_PUFF_HIT_RADIUS_PX * lerpf(0.45, 1.0, minf(u * 2.2, 1.0))
		if p_pos.distance_squared_to(puff.pos) <= r * r:
			_deal_poison_hit_to_player(player, dmg)
			break

func _deal_poison_hit_to_player(player: PlayerController, dmg: float) -> void:
	var dealt: bool = player.take_damage(dmg, &"boss_nian_poison")
	if dealt or player.is_invulnerable():
		_poison_hit_cooldown = POISON_HIT_COOLDOWN_SEC
		if is_inside_tree():
			VFXManager.spawn_hit_spark(player.global_position, Color(1.05, 0.36, 1.55, 1.0), 0.78)

func _update_visuals(dt: float) -> void:
	super._update_visuals(dt)
	if not _poison_clouds.is_empty() or not _breath_puffs.is_empty() or _exhale_plume_timer > 0.0 or state != BehaviorState.CHASE:
		if _poison_layer != null and is_instance_valid(_poison_layer):
			_poison_layer.queue_redraw()
		if _mouth_vfx_layer != null and is_instance_valid(_mouth_vfx_layer):
			_mouth_vfx_layer.queue_redraw()

func _queue_all_visual_redraws() -> void:
	queue_redraw()
	if _poison_layer != null and is_instance_valid(_poison_layer):
		_poison_layer.queue_redraw()
	if _mouth_vfx_layer != null and is_instance_valid(_mouth_vfx_layer):
		_mouth_vfx_layer.queue_redraw()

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
	var is_poison_active: bool = state == BehaviorState.POISON_WINDUP or state == BehaviorState.POISON_EXHALE
	var aura_col: Color
	if is_poison_active:
		aura_col = Color(1.38, 0.42, 1.82, 0.76) if phase >= 2 else Color(1.05, 0.34, 1.48, 0.66)
	elif phase >= 2:
		aura_col = Color(1.68, 0.52, 1.95, 0.66)
	else:
		aura_col = Color(1.35, 0.36, 0.58, 0.52)
	draw_arc(Vector2.ZERO, hit_radius_px + 12.0 + pulse * 3.5, 0.0, TAU, 40, aura_col, 2.8, true)

## 在独立世界空间图层（z_index=46，位于地面之上、主角与 Boss 之下）渲染全部永久追踪毒气云与过载毒息。
func _on_poison_layer_draw() -> void:
	if is_dead or _poison_layer == null:
		return
	var tex: Texture2D = _poison_gas_tex

	# 1. 渲染永久追踪紫色毒气云
	for c: _PoisonGasCloud in _poison_clouds:
		var loc: Vector2 = _poison_layer.to_local(c.pos)
		var surge_scale: float = c.get_surge_scale()
		var breath: float = 1.0 + sin(_pulse_phase * 0.46 + c.phase_seed) * 0.055
		var vis_diam: float = c.visual_diameter * c.bloom_scale * surge_scale * breath
		var hit_r: float = c.get_effective_radius()
		var is_surging: bool = c.empowered_timer > 0.0
		var surge_w: float = clampf(c.empowered_timer / CLOUD_SURGE_DURATION_SEC, 0.0, 1.0)

		# 1a. 轻量柔雾尾迹（位于主云团后方，直观体现追踪流向且不杂乱）
		var t_cnt: int = c.trail.size()
		for ti: int in range(t_cnt):
			var frac: float = float(ti + 1) / float(t_cnt + 1)
			var wisp_loc: Vector2 = _poison_layer.to_local(c.trail[ti])
			var wisp_diam: float = vis_diam * lerpf(0.32, 0.54, frac)
			var wisp_alpha: float = lerpf(0.11, 0.24, frac) * c.bloom_scale
			var wisp_tint: Color = Color(0.88, 0.54, 1.0, wisp_alpha) if not is_surging else Color(1.05, 0.46, 1.05, wisp_alpha * 1.15)
			_draw_cloud_sprite_or_fallback(_poison_layer, tex, wisp_loc, wisp_diam, c.rotation * 0.6 + float(ti) * 0.7, wisp_tint)

		# 1b. 柔和紫色底辉（收束于云团真实伤害半径内，在深红暗底与金砖上自然托出体积感，杜绝硬线框）
		var rim_pulse: float = 0.5 + 0.5 * sin(_pulse_phase * 0.75 + c.phase_seed)
		if is_surging:
			_poison_layer.draw_circle(loc, hit_r * (0.90 + 0.08 * rim_pulse), Color(0.95, 0.24, 0.88, 0.22 * surge_w * c.bloom_scale))
			_poison_layer.draw_circle(loc, hit_r * 0.68, Color(1.18, 0.42, 1.05, 0.14 * surge_w * c.bloom_scale))
		else:
			_poison_layer.draw_circle(loc, hit_r * 0.82, Color(0.56, 0.16, 0.92, 0.18 * c.bloom_scale))

		# 1c. 主体积紫色毒气贴图 + 轻柔逆旋内雾层（自然翻涌呼吸感，无生硬线条勾绘）
		var main_tint: Color = Color(1.08, 0.98, 1.12, 0.96)
		var inner_tint: Color = Color(1.04, 0.86, 1.12, 0.18)
		if is_surging:
			main_tint = main_tint.lerp(Color(1.26, 0.84, 1.30, 0.98), 0.55 + 0.45 * sin(surge_w * PI))
			inner_tint = Color(1.24, 0.68, 1.22, 0.24)
		_draw_cloud_sprite_or_fallback(_poison_layer, tex, loc, vis_diam, c.rotation, main_tint)
		_draw_cloud_sprite_or_fallback(_poison_layer, tex, loc, vis_diam * 0.78, -c.rotation * 0.65 + c.phase_seed, inner_tint)

	# 2. 渲染满上限过载时的短程嘴部毒息
	for puff: _BreathPuff in _breath_puffs:
		var u: float = clampf(puff.elapsed / maxf(puff.duration, 0.05), 0.0, 1.0)
		var fade: float = clampf(u / 0.14, 0.0, 1.0) * (1.0 - smoothstep(0.45, 1.0, u))
		var p_loc: Vector2 = _poison_layer.to_local(puff.pos)
		var p_diam: float = BREATH_PUFF_VISUAL_DIAMETER_PX * lerpf(0.42, 1.08, minf(u * 1.9, 1.0))
		_draw_cloud_sprite_or_fallback(_poison_layer, tex, p_loc, p_diam, puff.rotation, Color(1.16, 0.88, 1.24, 0.84 * fade))

## 在 Boss 脸部正前方（z_index=58）渲染嘴部吸气紫雾涡旋与哈气喷吐过渡流，让毒气清晰可见地自尖牙嘴中哈出。
func _on_mouth_vfx_layer_draw() -> void:
	if is_dead or _mouth_vfx_layer == null:
		return
	var tex: Texture2D = _poison_gas_tex
	var m_loc: Vector2 = _mouth_vfx_layer.to_local(get_mouth_world_position())

	# 1. 蓄力吸气（POISON_WINDUP）：3 缕柔和紫雾云团旋吸入尖牙张嘴正中（破防晕眩期间隐藏，无硬点线）
	if state == BehaviorState.POISON_WINDUP and not is_stagger_broken():
		var u: float = clampf(1.0 - _state_timer / maxf(_windup_duration, 0.05), 0.0, 1.0)
		var swirl_diam: float = lerpf(92.0, 44.0, u)
		var swirl_alpha: float = lerpf(0.32, 0.84, u)
		_draw_cloud_sprite_or_fallback(
			_mouth_vfx_layer,
			tex,
			m_loc,
			swirl_diam,
			_pulse_phase * 0.9,
			Color(1.14, 0.92, 1.24, swirl_alpha)
		)
		for k: int in range(3):
			var base_a: float = _pulse_phase * 0.85 + float(k) * (TAU / 3.0)
			var rad: float = lerpf(56.0, 6.0, u)
			var puff_pos: Vector2 = m_loc + Vector2(cos(base_a) * rad, sin(base_a) * rad * 0.82)
			var puff_diam: float = lerpf(54.0, 32.0, u)
			_draw_cloud_sprite_or_fallback(
				_mouth_vfx_layer,
				tex,
				puff_pos,
				puff_diam,
				-base_a * 0.7,
				Color(1.12, 0.86, 1.22, lerpf(0.30, 0.62, u))
			)

	# 2. 哈气喷吐过渡流（EXHALE_PLUME_SEC=0.42s）：平滑连接张嘴尖牙与喷出的巨型毒云
	if _exhale_plume_timer > 0.0 and not is_stagger_broken():
		var t: float = clampf(1.0 - (_exhale_plume_timer / EXHALE_PLUME_SEC), 0.0, 1.0)
		var env: float = clampf(t / 0.14, 0.0, 1.0) * (1.0 - smoothstep(0.32, 1.0, t))
		if env > 0.01:
			var dir: Vector2 = _exhale_dir.normalized() if _exhale_dir.length_squared() > 0.001 else Vector2.RIGHT
			var p1: Vector2 = m_loc + dir * lerpf(6.0, 38.0, t)
			var p2: Vector2 = m_loc + dir * lerpf(20.0, 88.0, t)
			_draw_cloud_sprite_or_fallback(
				_mouth_vfx_layer,
				tex,
				p1,
				lerpf(56.0, 110.0, t),
				_pulse_phase * 0.45,
				Color(1.12, 0.94, 1.20, 0.80 * env)
			)
			_draw_cloud_sprite_or_fallback(
				_mouth_vfx_layer,
				tex,
				p2,
				lerpf(82.0, 168.0, t),
				-_pulse_phase * 0.35 + 1.1,
				Color(1.08, 0.96, 1.16, 0.72 * env)
			)

func _draw_cloud_sprite_or_fallback(
	canvas: Node2D,
	tex: Texture2D,
	loc: Vector2,
	diam: float,
	rot_rad: float,
	tint: Color
) -> void:
	if diam <= 1.0 or tint.a <= 0.005:
		return
	if tex != null:
		canvas.draw_set_transform(loc, rot_rad, Vector2.ONE)
		var half: float = diam * 0.5
		canvas.draw_texture_rect(tex, Rect2(-half, -half, diam, diam), false, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# 贴图尚未导出时的柔和体积云回退渲染（多层柔光云团，非线条勾绘）
	var r: float = diam * 0.5
	var a: float = tint.a
	canvas.draw_circle(loc, r * 0.94, Color(0.28 * tint.r, 0.08 * tint.g, 0.44 * tint.b, 0.34 * a))
	for i: int in range(6):
		var ang: float = rot_rad + float(i) * (TAU / 6.0)
		var lobe_pos: Vector2 = loc + Vector2(cos(ang), sin(ang)) * (r * 0.34)
		var lobe_r: float = r * (0.50 if (i & 1) == 0 else 0.44)
		canvas.draw_circle(lobe_pos, lobe_r, Color(0.46 * tint.r, 0.14 * tint.g, 0.72 * tint.b, 0.42 * a))
	canvas.draw_circle(loc, r * 0.54, Color(0.62 * tint.r, 0.24 * tint.g, 0.88 * tint.b, 0.48 * a))
	canvas.draw_circle(loc + Vector2(-r * 0.12, -r * 0.10), r * 0.28, Color(0.84 * tint.r, 0.52 * tint.g, 0.98 * tint.b, 0.36 * a))

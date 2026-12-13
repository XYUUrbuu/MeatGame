class_name EnemyBase
extends CharacterBody2D
## 敌人通用基类（Layer 2: enemy_body，统一 2.5px 外描边闪白材质、分离力、击退与受击形变）。
##
## 遵循 TimeManager.get_entity_delta 局部顿帧与慢动作缩放；
## 身体贴图采用标准 Sprite2D 美术槽位，2 方向（朝右绘制 + flip_h 镜像）。

const LAYER_ENEMY_BODY: int = 1 << 1
const LAYER_ENVIRONMENT: int = 1 << 6
const ENEMY_Z_INDEX: int = 48
const ENEMY_GROUP: StringName = &"enemies"

const _KNOCKBACK_DECAY: float = 920.0
const _SQUASH_RECOVER_SPEED: float = 15.0
const _EPSILON: float = 1e-6

## 可选静态配置资源（留空时使用子类的导出默认值）。
@export var enemy_data: EnemyData = null
## 零代码美术替换槽位（放图到 res://assets/art/ 对应路径或直接在 Inspector 指定）。
@export var custom_sprite_texture: Texture2D = null
## 基础最大生命值。
@export var max_hp: float = 50.0
## 基础追踪移动速度（px/s）。
@export var move_speed: float = 95.0
## 接触玩家时造成的伤害。
@export var contact_damage: float = 10.0
## 圆形受击与碰撞半径（px）。
@export var hit_radius_px: float = 20.0
## 邻居群体分离检测半径（px）。
@export var separation_radius_px: float = 46.0
## 邻居群体分离推力强度（px/s）。
@export var separation_strength: float = 145.0
## 击退抗性（0.0 = 吃满击退，1.0 = 完全免疫）。
@export_range(0.0, 1.0, 0.05) var knockback_resistance: float = 0.0

## 当前剩余生命值。
var current_hp: float = 50.0
## 是否已死亡等待清理。
var is_dead: bool = false
## 是否为 Boss 实体（Boss 不受 S02 静音结界普通减速影响）。
var is_boss_enemy: bool = false
## 外部领域/状态施加的临时移速倍率（如 S02 静音结界内为 0.50）。
var external_speed_multiplier: float = 1.0
## 动态难度曲线赋予的经验值奖励倍率（默认 1.0）。
var exp_reward_multiplier: float = 1.0
## 加班热度词缀赋予的弹幕速度倍率（默认 1.0，连轴冲刺时为 1.15）。
var projectile_speed_multiplier: float = 1.0
## 加班热度词缀赋予的 Boss/精英技能冷却倍率（默认 1.0，终局狂暴时为 0.80）。
var ability_cooldown_multiplier: float = 1.0
## 当前主逻辑移动速度向量（不含击退速度）。
var ai_velocity: Vector2 = Vector2.ZERO
## 当前残余击退速度向量。
var knockback_velocity: Vector2 = Vector2.ZERO

@onready var body_sprite: Sprite2D = $BodySprite
@onready var contact_hazard: HazardBase = $ContactHazard

var _target: Node2D = null
var _flash_material: ShaderMaterial = null
var _squash_scale: Vector2 = Vector2.ONE
var _base_sprite_offset: Vector2 = Vector2(0.0, -8.0)
var _sprite_base_scale: float = 0.5
var _walk_wobble_phase: float = 0.0

func _ready() -> void:
	collision_layer = LAYER_ENEMY_BODY
	collision_mask = LAYER_ENVIRONMENT
	z_index = ENEMY_Z_INDEX
	add_to_group(ENEMY_GROUP)
	add_to_group(PlayerController.AIM_TARGET_GROUP)
	_apply_enemy_data()
	_setup_visual_slot()
	_setup_contact_hazard()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
	if entity_delta <= 0.0:
		return
	step_ai(entity_delta, [], false, delta)

## 绑定追击目标（通常为主角节点）。
func set_target(target_node: Node2D) -> void:
	_target = target_node

## 返回当前追击目标节点。
func get_target() -> Node2D:
	return _target

## 返回是否仍然存活。
func is_alive() -> bool:
	return not is_dead and current_hp > 0.0

## 返回用于近战/弹道扫掠判定的受击半径（px）。
func get_hit_radius_px() -> float:
	return hit_radius_px

## 返回独立实例化的 2.5px 外描边 + 受击闪白 ShaderMaterial（供 VFXManager 调用）。
func get_hit_flash_material() -> ShaderMaterial:
	return _flash_material

## 设置外部临时移速倍率（例如领域减速 0.50，离开领域或领域结束时恢复 1.0）。
func set_external_speed_multiplier(mult: float) -> void:
	external_speed_multiplier = clampf(mult, 0.1, 3.0)

## 按 WaveDirector 动态时间成长曲线缩放本敌人的生命、移速、接触伤害与经验奖励。
func apply_difficulty_scaling(
	hp_mult: float,
	speed_mult: float,
	damage_mult: float,
	xp_mult: float = 1.0
) -> void:
	max_hp = maxf(max_hp * maxf(hp_mult, 0.1), 1.0)
	current_hp = max_hp
	move_speed = maxf(move_speed * maxf(speed_mult, 0.1), 10.0)
	contact_damage = maxf(contact_damage * maxf(damage_mult, 0.1), 1.0)
	exp_reward_multiplier = maxf(xp_mult, 0.1)
	if contact_hazard != null:
		contact_hazard.damage = contact_damage

## 施加击退冲量（受 knockback_resistance 折减）。
func apply_knockback(impulse: Vector2) -> void:
	var factor: float = clampf(1.0 - knockback_resistance, 0.0, 1.0)
	if factor <= 0.0:
		return
	knockback_velocity += impulse * factor

## 触发弹性挤压拉伸瞬时形变。
func trigger_squash(target_scale: Vector2) -> void:
	_squash_scale = target_scale

## 接收来自 DamagePipeline 的伤害结算；若本击致死返回 true。
func apply_damage(amount: float, _ctx: AttackContext) -> bool:
	if is_dead or amount <= 0.0:
		return false
	current_hp = maxf(current_hp - amount, 0.0)
	_on_damaged_feedback()
	queue_redraw()
	if current_hp <= _EPSILON:
		current_hp = 0.0
		is_dead = true
		ai_velocity = Vector2.ZERO
		if contact_hazard != null:
			contact_hazard.monitorable = false
		remove_from_group(ENEMY_GROUP)
		remove_from_group(PlayerController.AIM_TARGET_GROUP)
		call_deferred(&"queue_free")
		return true
	return false

## 计算针对相邻敌人的简易群体分离力，防止集群追击时完全重叠为一点。
func compute_separation_force(neighbors: Array[Node2D] = [], use_override: bool = false) -> Vector2:
	var list: Array[Node2D] = neighbors
	if not use_override:
		list = []
		if is_inside_tree():
			for node: Node in get_tree().get_nodes_in_group(ENEMY_GROUP):
				if node is Node2D:
					list.append(node as Node2D)
	if separation_radius_px <= _EPSILON or separation_strength <= _EPSILON:
		return Vector2.ZERO

	var radius_sq: float = separation_radius_px * separation_radius_px
	var push_sum: Vector2 = Vector2.ZERO
	for other: Node2D in list:
		if other == null or other == self or not is_instance_valid(other):
			continue
		var diff: Vector2 = global_position - other.global_position
		var dist_sq: float = diff.length_squared()
		if dist_sq >= radius_sq:
			continue
		if dist_sq <= _EPSILON:
			var angle: float = float((get_instance_id() * 97) % 360) * PI / 180.0
			push_sum += Vector2.from_angle(angle)
		else:
			var dist: float = sqrt(dist_sq)
			var weight: float = (separation_radius_px - dist) / separation_radius_px
			push_sum += (diff / dist) * weight
	if push_sum.length() > 1.5:
		push_sum = push_sum.normalized() * 1.5
	return push_sum * separation_strength

## 按实体有效时间步长推进 AI 行为、分离力、击退衰减与视觉形变（实机与测试共用）。
func step_ai(
	entity_delta: float,
	neighbors: Array[Node2D] = [],
	use_override_neighbors: bool = false,
	physics_base_delta: float = -1.0
) -> void:
	var dt: float = maxf(entity_delta, 0.0)
	if is_dead or dt <= 0.0:
		return
	var separation: Vector2 = compute_separation_force(neighbors, use_override_neighbors)
	_update_behavior(dt, separation)
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, _KNOCKBACK_DECAY * dt)
	_integrate_motion((ai_velocity * external_speed_multiplier + knockback_velocity), dt, physics_base_delta)

	var recover_w: float = clampf(1.0 - exp(-_SQUASH_RECOVER_SPEED * dt), 0.0, 1.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, recover_w)
	_update_visuals(dt)

func _update_behavior(dt: float, separation: Vector2) -> void:
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var desired: Vector2 = to_target.normalized() * move_speed if to_target.length_squared() > _EPSILON else Vector2.ZERO
	ai_velocity = ai_velocity.move_toward(desired + separation, move_speed * 6.0 * dt)
	if body_sprite != null and absf(desired.x) > 4.0:
		body_sprite.flip_h = desired.x < 0.0

func _update_visuals(dt: float) -> void:
	if body_sprite != null:
		var moving: bool = ai_velocity.length_squared() > 25.0
		if moving:
			_walk_wobble_phase += dt * 11.0
		var wobble: float = sin(_walk_wobble_phase) * 0.05 if moving else sin(_walk_wobble_phase * 0.5) * 0.02
		var hop_y: float = -absf(sin(_walk_wobble_phase)) * 3.0 if moving else 0.0
		body_sprite.scale = _squash_scale * Vector2(1.0 + wobble, 1.0 - wobble) * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset + Vector2(0.0, hop_y)

func _on_damaged_feedback() -> void:
	trigger_squash(Vector2(1.28, 0.74))

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArt.get_slime_texture()

func _get_drop_in_art_path() -> String:
	return ""

func _get_hazard_source_id() -> StringName:
	return enemy_data.id if enemy_data != null and enemy_data.id != &"" else &"enemy_contact"

func _apply_enemy_data() -> void:
	if enemy_data != null:
		max_hp = enemy_data.max_hp
		move_speed = enemy_data.move_speed
		contact_damage = enemy_data.contact_damage
	current_hp = max_hp

func _setup_visual_slot() -> void:
	if body_sprite == null:
		return
	_flash_material = PlaceholderArt.create_outlined_flash_material()
	body_sprite.material = _flash_material
	body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body_sprite.texture = PlaceholderArt.load_slot_or_fallback(
		custom_sprite_texture,
		_get_drop_in_art_path(),
		_get_default_placeholder_texture()
	)
	_base_sprite_offset = body_sprite.offset
	if body_sprite.texture != null and body_sprite.texture.get_width() > 0:
		var target_px: float = 96.0 if (enemy_data != null and enemy_data.is_elite) or hit_radius_px >= 30.0 else 64.0
		_sprite_base_scale = clampf(target_px / float(body_sprite.texture.get_width()), 0.25, 1.5)
	body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)

func _setup_contact_hazard() -> void:
	if contact_hazard == null:
		return
	contact_hazard.visible = false
	contact_hazard.is_contact_hazard = true
	contact_hazard.configure(false, contact_damage, _get_hazard_source_id(), Vector2.ZERO, hit_radius_px * 0.85, 0.0)

func _integrate_motion(total_velocity: Vector2, entity_delta: float, physics_base_delta: float) -> void:
	var displacement: Vector2 = total_velocity * entity_delta
	var base_dt: float = physics_base_delta if physics_base_delta > _EPSILON else get_physics_process_delta_time()
	if Engine.is_in_physics_frame() and is_inside_tree() and base_dt > _EPSILON:
		var scale_ratio: float = entity_delta / base_dt
		velocity = total_velocity * scale_ratio
		move_and_slide()
	elif is_inside_tree():
		if displacement != Vector2.ZERO:
			var col: KinematicCollision2D = move_and_collide(displacement)
			if col != null:
				move_and_collide(col.get_remainder().slide(col.get_normal()))
	else:
		position += displacement

func _draw() -> void:
	# 接地椭圆阴影
	draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.02, Color(0.03, 0.05, 0.09, 0.56))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 仅在受伤后展示极简头顶/脚下微型血条
	if current_hp < max_hp and not is_dead:
		var bar_w: float = 34.0
		var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, 18.0, bar_w, 4.0), Color(0.05, 0.07, 0.11, 0.86), true)
		draw_rect(Rect2(-bar_w * 0.5, 18.0, bar_w * ratio, 4.0), Color(0.98, 0.32, 0.42, 0.96), true)

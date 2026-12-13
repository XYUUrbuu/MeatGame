class_name MemeThrowProjectile
extends Node2D
## 《一切献给虎破王》抠图人物抛物线投掷物：
## - 飞行阶段：从主角位置沿抛物线高速旋转飞向敌群目标，地面显示品红/金色落点预警圈，伴随缩放起伏与霓虹拖尾；
## - 落地阶段：触发漫画定格弹跳放大 + 霓虹冲击波环 + 火花 + 镜头微震 + 音效，对半径内敌群造成高额 AoE 伤害与击退，
##   并通过 DamagePipeline 记录到 RunState.damage_by_source（source_id = &"S04_HUPOWANG"）。

const SOURCE_ID: StringName = &"S04_HUPOWANG"
const ACTOR_TEXTURE_PATH: String = "res://assets/art/vfx_meme_throw_actor.png"
const FLIGHT_DURATION_SEC: float = 0.56
const IMPACT_FADE_SEC: float = 0.24
const ARC_HEIGHT_PX: float = 152.0
const ACTOR_DISPLAY_PX: float = 78.0
const SPIN_RAD_PER_SEC: float = 11.5
const KNOCKBACK_FORCE: float = 265.0

signal detonated(world_pos: Vector2, hit_count: int, total_damage: float)

static var _actor_tex_cache: Texture2D = null

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var explosion_radius: float = 155.0
var base_damage: float = 58.0
var crit_chance: float = 0.10
var crit_multiplier: float = DamagePipeline.DEFAULT_CRIT_MULTIPLIER

var _elapsed: float = 0.0
var _detonated: bool = false
var _impact_timer: float = 0.0
var _sprite: Sprite2D = null
var _base_scale: float = 0.32
var _trail_offsets: Array[Vector2] = []

## 加载并缓存 `assets/art/vfx_meme_throw_actor.png` 抠图人物透明 PNG 纹理（支持未导入磁盘文件直读）。
static func get_actor_texture() -> Texture2D:
	if _actor_tex_cache != null:
		return _actor_tex_cache
	if ResourceLoader.exists(ACTOR_TEXTURE_PATH):
		var res: Resource = ResourceLoader.load(ACTOR_TEXTURE_PATH)
		if res is Texture2D:
			_actor_tex_cache = res as Texture2D
			return _actor_tex_cache
	var abs_p: String = ProjectSettings.globalize_path(ACTOR_TEXTURE_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			_actor_tex_cache = ImageTexture.create_from_image(img)
			return _actor_tex_cache
	return PlaceholderArt.get_card_art(SOURCE_ID, 2)

func configure(
	p_start: Vector2,
	p_target: Vector2,
	p_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.10,
	p_crit_mult: float = DamagePipeline.DEFAULT_CRIT_MULTIPLIER
) -> void:
	start_pos = p_start
	target_pos = p_target
	base_damage = maxf(p_damage, 1.0)
	explosion_radius = maxf(p_radius, 48.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	crit_multiplier = maxf(p_crit_mult, 1.0)
	global_position = p_start
	z_index = 68

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex: Texture2D = get_actor_texture()
	_sprite.texture = tex
	if tex != null and tex.get_width() > 0:
		_base_scale = ACTOR_DISPLAY_PX / float(maxi(tex.get_width(), tex.get_height()))
	_sprite.scale = Vector2(_base_scale * 0.78, _base_scale * 0.78)
	_sprite.z_index = 4
	add_child(_sprite)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_flight(combat_delta)

## 按战斗逻辑时间步长推进抛物线飞行与落地引爆（实机与单元测试共用）；在引爆当帧返回 true。
func step_flight(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false

	if not _detonated:
		_elapsed += dt
		var u: float = clampf(_elapsed / FLIGHT_DURATION_SEC, 0.0, 1.0)
		var ground_pos: Vector2 = start_pos.lerp(target_pos, u)
		var arc_y: float = -ARC_HEIGHT_PX * 4.0 * u * (1.0 - u)
		global_position = ground_pos

		if _sprite != null:
			_sprite.position = Vector2(0.0, arc_y)
			_sprite.rotation += SPIN_RAD_PER_SEC * dt
			var arc_scale: float = 0.78 + 0.50 * sin(u * PI)
			_sprite.scale = Vector2(_base_scale * arc_scale, _base_scale * arc_scale)

		_trail_offsets.append(ground_pos + Vector2(0.0, arc_y))
		if _trail_offsets.size() > 9:
			_trail_offsets.pop_front()
		queue_redraw()

		if u >= 1.0:
			_detonate()
			return true
		return false

	# 落地漫画定格弹跳与淡出收尾
	_impact_timer -= dt
	if _sprite != null:
		var fade_u: float = clampf(_impact_timer / IMPACT_FADE_SEC, 0.0, 1.0)
		var pop_s: float = lerpf(1.62, 1.24, fade_u)
		_sprite.position = Vector2(0.0, -8.0 * fade_u)
		_sprite.scale = Vector2(_base_scale * pop_s, _base_scale * pop_s)
		_sprite.modulate = Color(1.45, 1.28, 0.95, fade_u)
	queue_redraw()
	if _impact_timer <= 0.0:
		queue_free()
	return false

func is_detonated() -> bool:
	return _detonated

func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	_impact_timer = IMPACT_FADE_SEC
	global_position = target_pos
	_trail_offsets.clear()

	if _sprite != null:
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0
		_sprite.scale = Vector2(_base_scale * 1.48, _base_scale * 1.48)

	var hit_count: int = 0
	var total_dmg: float = 0.0
	if is_inside_tree():
		var enemies: Array[Node] = get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP)
		for node: Node in enemies:
			if node is EnemyBase and (node as EnemyBase).is_alive():
				var e: EnemyBase = node as EnemyBase
				var dist: float = target_pos.distance_to(e.global_position)
				if dist <= explosion_radius + e.get_hit_radius_px():
					var ctx: AttackContext = DamagePipeline.create_primary_context(
						SOURCE_ID,
						base_damage,
						crit_chance,
						crit_multiplier,
						true
					)
					var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, e)
					if res.accepted:
						hit_count += 1
						total_dmg += res.final_damage
						var dir: Vector2 = (e.global_position - target_pos)
						if dir.length_squared() < 1.0:
							dir = Vector2.RIGHT
						else:
							dir = dir.normalized()
						e.apply_knockback(dir * KNOCKBACK_FORCE)

		VFXManager.spawn_aura_pulse(
			target_pos,
			explosion_radius,
			Color(1.0, 0.24, 0.64, 0.95),
			Color(1.0, 0.88, 0.24, 0.98),
			0.36
		)
		VFXManager.spawn_hit_spark(target_pos, Color(1.45, 1.18, 0.34, 1.0), 1.0)
		VFXManager.spawn_comic_pop(target_pos + Vector2(0.0, -48.0), "虎破王降临!", Color(1.0, 0.86, 0.24, 1.0), 28)
		VFXManager.add_camera_trauma(0.22)
		AudioManager.play_sfx(&"sfx_muyu_hit", 0.06, 1.5, 0.04)

	detonated.emit(target_pos, hit_count, total_dmg)
	queue_redraw()

func _draw() -> void:
	if not _detonated:
		var u: float = clampf(_elapsed / FLIGHT_DURATION_SEC, 0.0, 1.0)
		var local_target: Vector2 = target_pos - global_position
		# 1. 地面品红/金色落点预警圈（随飞行逼近向内收束填充）
		draw_circle(local_target, explosion_radius, Color(1.0, 0.18, 0.56, 0.10 + 0.14 * u))
		draw_circle(local_target, explosion_radius * u, Color(1.0, 0.84, 0.20, 0.16))
		draw_arc(local_target, explosion_radius, 0.0, TAU, 44, Color(1.0, 0.28, 0.64, 0.88), 2.8, true)
		draw_arc(local_target, explosion_radius * maxf(1.0 - u, 0.08), 0.0, TAU, 36, Color(1.0, 0.90, 0.30, 0.92), 2.2, true)
		# 2. 地面投影椭圆
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 24.0 * (1.0 - 0.35 * sin(u * PI)), Color(0.02, 0.02, 0.06, 0.52))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 3. 飞行霓虹拖尾残影点
		for i: int in range(_trail_offsets.size()):
			var tp: Vector2 = _trail_offsets[i] - global_position
			var ratio: float = float(i + 1) / float(maxi(_trail_offsets.size(), 1))
			var tcol: Color = Color(1.0, 0.84, 0.24, ratio * 0.52) if (i % 2 == 0) else Color(1.0, 0.24, 0.64, ratio * 0.48)
			draw_circle(tp, 14.0 * ratio, tcol)
	else:
		# 落地冲击残留光波
		var fade_u: float = clampf(_impact_timer / IMPACT_FADE_SEC, 0.0, 1.0)
		var wave_r: float = explosion_radius * (1.18 - 0.24 * fade_u)
		draw_circle(Vector2.ZERO, explosion_radius * fade_u, Color(1.0, 0.86, 0.26, 0.22 * fade_u))
		draw_arc(Vector2.ZERO, wave_r, 0.0, TAU, 48, Color(1.0, 0.26, 0.68, 0.92 * fade_u), 4.5 * fade_u, true)

class_name WatermelonTarget
extends EnemyBase
## 买瓜突发事件可切西瓜目标（继承 EnemyBase，天然兼容全部武器/弹道/技能劈砍，也支持主角冲刺/贴脸一刀切开）。
##
## 静止且无接触伤害；被任意武器命中或主角贴身/冲刺掠过即劈成两半飞溅，触发 watermelon_sliced 信号。

const DEFAULT_HITS_REQUIRED: int = 1

signal watermelon_sliced(melon: WatermelonTarget, world_pos: Vector2)

var melon_index: int = 1
var hits_required: int = DEFAULT_HITS_REQUIRED
var hits_remaining: int = DEFAULT_HITS_REQUIRED

var _pulse_phase: float = 0.0
var _hit_flash_timer: float = 0.0

func _init() -> void:
	max_hp = float(DEFAULT_HITS_REQUIRED)
	current_hp = float(DEFAULT_HITS_REQUIRED)
	move_speed = 0.0
	contact_damage = 0.0
	hit_radius_px = 42.0
	separation_radius_px = 0.0
	separation_strength = 0.0
	knockback_resistance = 1.0
	var bs: Sprite2D = Sprite2D.new()
	bs.name = "BodySprite"
	bs.visible = false
	add_child(bs)
	var ch: HazardBase = HazardBase.new()
	ch.name = "ContactHazard"
	ch.is_contact_hazard = true
	ch.damage = 0.0
	ch.monitorable = false
	ch.monitoring = false
	add_child(ch)

func _ready() -> void:
	super._ready()
	max_hp = float(maxi(hits_required, 1))
	hits_remaining = maxi(hits_required, 1)
	current_hp = float(hits_remaining)
	contact_damage = 0.0
	knockback_resistance = 1.0
	if body_sprite != null:
		body_sprite.visible = false
	if contact_hazard != null:
		contact_hazard.damage = 0.0
		contact_hazard.monitorable = false
		contact_hazard.monitoring = false
	z_index = ENEMY_Z_INDEX + 3
	queue_redraw()

func configure_melon(p_index: int, p_hits_required: int = DEFAULT_HITS_REQUIRED) -> void:
	melon_index = maxi(p_index, 1)
	hits_required = maxi(p_hits_required, 1)
	hits_remaining = hits_required
	max_hp = float(hits_required)
	current_hp = float(hits_remaining)
	queue_redraw()

func step_ai(dt: float, _neighbors: Array = [], _use_move_and_slide: bool = false, _raw_delta: float = -1.0) -> void:
	if is_dead:
		return
	var step_dt: float = maxf(dt, 0.0)
	_pulse_phase += step_dt * 6.0
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - step_dt, 0.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(step_dt * 14.0, 0.0, 1.0))
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	queue_redraw()

## 供主角贴脸掠过/冲刺切瓜时直接劈开。
func slice_now() -> bool:
	if is_dead:
		return false
	return apply_damage(float(maxi(hits_remaining, 1)), null)

func apply_damage(amount: float, _ctx: AttackContext) -> bool:
	if is_dead or amount <= 0.0:
		return false
	hits_remaining = maxi(hits_remaining - 1, 0)
	current_hp = float(hits_remaining)
	_hit_flash_timer = 0.10
	trigger_squash(Vector2(1.25, 0.78))
	if hits_remaining > 0:
		queue_redraw()
		return false

	current_hp = 0.0
	is_dead = true
	ai_velocity = Vector2.ZERO
	remove_from_group(ENEMY_GROUP)
	remove_from_group(PlayerController.AIM_TARGET_GROUP)
	_spatial_grid_frame = -1
	var split_pos: Vector2 = global_position
	if is_inside_tree():
		_spawn_split_halves_vfx(split_pos)
		VFXManager.spawn_hit_spark(split_pos + Vector2(0.0, -8.0), Color(2.30, 0.32, 0.36, 1.0), 1.35)
		AudioManager.play_sfx(&"sfx_wpn_katana", 0.10, -1.0, 0.04)
	watermelon_sliced.emit(self, split_pos)
	call_deferred(&"queue_free")
	return true

func _spawn_split_halves_vfx(world_pos: Vector2) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	for side_sgn: float in [-1.0, 1.0]:
		var half: Node2D = Node2D.new()
		half.position = world_pos + Vector2(side_sgn * 6.0, -12.0)
		half.z_index = ENEMY_Z_INDEX + 8
		half.draw.connect(func() -> void:
			# 鲜红瓜瓤半圆 + 翠绿瓜皮外弧 + 黑色西瓜籽
			var rind_pts: PackedVector2Array = PackedVector2Array()
			var flesh_pts: PackedVector2Array = PackedVector2Array()
			var start_a: float = 0.0 if side_sgn < 0.0 else PI
			var end_a: float = PI if side_sgn < 0.0 else TAU
			for k: int in range(13):
				var ang: float = lerpf(start_a, end_a, float(k) / 12.0)
				rind_pts.append(Vector2.from_angle(ang) * 26.0)
				flesh_pts.append(Vector2.from_angle(ang) * 21.0)
			half.draw_colored_polygon(rind_pts, Color(0.14, 0.68, 0.24, 1.0))
			half.draw_colored_polygon(flesh_pts, Color(1.0, 0.24, 0.30, 1.0))
			for seed_off: Vector2 in [Vector2(-7.0, 8.0), Vector2(0.0, 11.0), Vector2(7.0, 8.0)]:
				var sp: Vector2 = seed_off if side_sgn < 0.0 else Vector2(seed_off.x, -seed_off.y)
				half.draw_circle(sp, 2.2, Color(0.06, 0.04, 0.06, 0.95))
		)
		host.add_child(half)
		half.queue_redraw()
		var tw: Tween = half.create_tween()
		tw.set_parallel(true)
		tw.tween_property(half, "position", half.position + Vector2(side_sgn * 56.0, -28.0), 0.42).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "rotation", side_sgn * 1.45, 0.42).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "modulate:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(half.queue_free)

func _draw() -> void:
	if is_dead:
		return
	var pulse: float = 0.55 + 0.45 * sin(_pulse_phase + float(melon_index))
	var bob: float = sin(_pulse_phase * 0.8 + float(melon_index) * 1.3) * 3.5

	# 冲天翠绿红芯信标光柱，确保全图 5 个西瓜远距离一眼辨识
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-22.0, 12.0),
		Vector2(22.0, 12.0),
		Vector2(42.0, -280.0),
		Vector2(-42.0, -280.0),
	])
	draw_colored_polygon(beam, Color(0.22, 0.96, 0.46, 0.16 + 0.10 * pulse))

	# 地面双层目标环
	draw_set_transform(Vector2(0.0, 18.0), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.05, Color(0.18, 0.92, 0.42, 0.16 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, hit_radius_px * 1.08, 0.0, TAU, 36, Color(0.28, 1.0, 0.52, 0.96), 3.6, true)
	draw_arc(Vector2.ZERO, hit_radius_px * (0.72 + 0.18 * pulse), 0.0, TAU, 28, Color(1.0, 0.28, 0.36, 0.90), 2.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 卡通高饱和大西瓜本体（深绿底 + 亮绿条纹 + 瓜蒂 + 高光）
	var center: Vector2 = Vector2(0.0, -14.0 + bob)
	var flash_mul: Color = Color(1.65, 1.65, 1.65, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE
	draw_set_transform(center, 0.0, _squash_scale)
	# 粗黑卡通描边
	draw_circle(Vector2.ZERO, 31.0, Color(0.04, 0.06, 0.04, 0.98))
	# 亮绿主瓜皮
	draw_circle(Vector2.ZERO, 27.5, Color(0.26, 0.84, 0.34, 1.0) * flash_mul)
	# 深墨绿经典西瓜花纹竖条
	for sx: float in [-16.0, -6.0, 6.0, 16.0]:
		var stripe: PackedVector2Array = PackedVector2Array([
			Vector2(sx * 0.55, -24.0),
			Vector2(sx + 3.5, -9.0),
			Vector2(sx - 2.0, 0.0),
			Vector2(sx + 3.0, 10.0),
			Vector2(sx * 0.55, 24.0),
		])
		draw_polyline(stripe, Color(0.06, 0.36, 0.14, 0.96), 4.6, true)
	# 顶部卷曲小瓜蒂
	draw_polyline(
		PackedVector2Array([Vector2(0.0, -27.0), Vector2(3.0, -35.0), Vector2(10.0, -37.0), Vector2(13.0, -32.0)]),
		Color(0.32, 0.78, 0.22, 1.0),
		4.0,
		true
	)
	# 顶部高光反光点
	draw_circle(Vector2(-9.5, -11.5), 6.2, Color(0.86, 1.0, 0.88, 0.62))
	draw_circle(Vector2(-13.5, -4.0), 2.8, Color(0.86, 1.0, 0.88, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-64.0, -56.0 + bob), "🍉 西瓜 #%d" % melon_index, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 16, Color(0.45, 1.0, 0.62, 1.0))

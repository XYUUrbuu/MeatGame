class_name WatermelonTarget
extends EnemyBase
## 买瓜突发事件可切西瓜目标（继承 EnemyBase，天然兼容全部武器/弹道/技能劈砍，也支持主角冲刺/贴脸一刀切开）。
##
## 使用高清赛璐璐透明底西瓜立绘（vfx_evt_melon_prop.png）与多汁半瓜切面（vfx_evt_melon_half.png）；
## 静止且无接触伤害，被任意武器命中或主角贴身/冲刺掠过即劈成两半飞溅，触发 watermelon_sliced 信号。

const DEFAULT_HITS_REQUIRED: int = 1
const WHOLE_TEX_PATH: String = "res://assets/art/vfx_evt_melon_prop.png"
const HALF_TEX_PATH: String = "res://assets/art/vfx_evt_melon_half.png"
const DISPLAY_SIZE_PX: float = 82.0

static var _cached_whole_tex: Texture2D = null
static var _cached_half_tex: Texture2D = null

signal watermelon_sliced(melon: WatermelonTarget, world_pos: Vector2)

var melon_index: int = 1
var hits_required: int = DEFAULT_HITS_REQUIRED
var hits_remaining: int = DEFAULT_HITS_REQUIRED

var _whole_tex: Texture2D = null
var _half_tex: Texture2D = null
var _pulse_phase: float = 0.0
var _hit_flash_timer: float = 0.0

static func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func get_whole_texture() -> Texture2D:
	if _cached_whole_tex == null:
		_cached_whole_tex = _load_tex_safe(WHOLE_TEX_PATH)
	return _cached_whole_tex

static func get_half_texture() -> Texture2D:
	if _cached_half_tex == null:
		_cached_half_tex = _load_tex_safe(HALF_TEX_PATH)
	return _cached_half_tex

static func clear_texture_cache() -> void:
	_cached_whole_tex = null
	_cached_half_tex = null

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
	_whole_tex = get_whole_texture()
	_half_tex = get_half_texture()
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
	if _whole_tex == null:
		_whole_tex = get_whole_texture()
	if _half_tex == null:
		_half_tex = get_half_texture()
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
	var half_tex: Texture2D = _half_tex if _half_tex != null else get_half_texture()
	for side_sgn: float in [-1.0, 1.0]:
		var half: Node2D = Node2D.new()
		half.position = world_pos + Vector2(side_sgn * 8.0, -16.0)
		half.z_index = ENEMY_Z_INDEX + 8
		if half_tex != null:
			var spr: Sprite2D = Sprite2D.new()
			spr.texture = half_tex
			var scale_val: float = 64.0 / float(maxi(half_tex.get_width(), 1))
			spr.scale = Vector2(scale_val, scale_val)
			spr.rotation = -0.35 if side_sgn < 0.0 else (PI + 0.35)
			half.add_child(spr)
		else:
			half.draw.connect(func() -> void:
				half.draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.24, 0.30, 1.0))
			)
			half.queue_redraw()
		host.add_child(half)
		var tw: Tween = half.create_tween()
		tw.set_parallel(true)
		tw.tween_property(half, "position", half.position + Vector2(side_sgn * 62.0, -34.0), 0.48).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "rotation", side_sgn * 1.65, 0.48).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "modulate:a", 0.0, 0.48).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(half.queue_free)

func _draw() -> void:
	if is_dead:
		return
	var pulse: float = 0.55 + 0.45 * sin(_pulse_phase + float(melon_index))
	var bob: float = sin(_pulse_phase * 0.8 + float(melon_index) * 1.3) * 4.0

	# 冲天翠绿信标光柱，确保全图 5 个西瓜远距离一眼辨识
	var beam: PackedVector2Array = PackedVector2Array([
		Vector2(-24.0, 14.0),
		Vector2(24.0, 14.0),
		Vector2(44.0, -280.0),
		Vector2(-44.0, -280.0),
	])
	draw_colored_polygon(beam, Color(0.24, 0.98, 0.48, 0.14 + 0.09 * pulse))

	# 地面双层目标脉冲环 + 柔和接地阴影
	draw_set_transform(Vector2(0.0, 20.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.12, Color(0.18, 0.92, 0.42, 0.15 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, hit_radius_px * 1.14, 0.0, TAU, 36, Color(0.28, 1.0, 0.52, 0.96), 3.6, true)
	draw_arc(Vector2.ZERO, hit_radius_px * (0.76 + 0.16 * pulse), 0.0, TAU, 28, Color(1.0, 0.30, 0.38, 0.88), 2.4, true)
	draw_circle(Vector2.ZERO, 28.0, Color(0.02, 0.04, 0.03, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 高清透明底赛璐璐大西瓜精灵本体（带微幅晃动 + 受击闪白 + 柔光描影）
	var center: Vector2 = Vector2(0.0, -18.0 + bob)
	var sway_rot: float = sin(_pulse_phase * 0.65 + float(melon_index)) * 0.06
	var flash_mul: Color = Color(1.65, 1.65, 1.65, 1.0) if _hit_flash_timer > 0.0 else Color(1.05, 1.06, 1.04, 1.0)
	draw_set_transform(center, sway_rot, _squash_scale)
	var tex: Texture2D = _whole_tex if _whole_tex != null else get_whole_texture()
	if tex != null:
		var half_sz: float = DISPLAY_SIZE_PX * 0.5
		var glow_sz: float = DISPLAY_SIZE_PX * 1.08
		draw_texture_rect(
			tex,
			Rect2(-glow_sz * 0.5, -glow_sz * 0.5, glow_sz, glow_sz),
			false,
			Color(0.32, 1.85, 0.62, 0.28 + 0.14 * pulse)
		)
		draw_texture_rect(tex, Rect2(-half_sz, -half_sz, DISPLAY_SIZE_PX, DISPLAY_SIZE_PX), false, flash_mul)
	else:
		draw_circle(Vector2.ZERO, 28.0, Color(0.26, 0.84, 0.34, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-64.0, -64.0 + bob), "🍉 西瓜 #%d" % melon_index, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 16, Color(0.48, 1.0, 0.64, 1.0))

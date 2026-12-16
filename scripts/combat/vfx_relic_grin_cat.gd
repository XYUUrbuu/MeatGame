class_name RelicGrinCatVFX
extends Node2D
## 《咧嘴暴击猫》（R19）暴击触发时的实战梗图显现特效：
## - 在暴击命中位置上方大幅弹性弹出仅含中央猫头的透明抠图 vfx_r19_grin_cat.png（无背景框，配漫画放射星芒与金光描影）；
## - 同步扩散 112px 暴击猫扑金橙冲击环与「桀桀桀!」漂浮字样，让 R19 在混战中极具冲击力。

const DURATION_SEC: float = 0.85
const SPLASH_RADIUS_PX: float = 112.0
const BASE_CAT_SIZE_PX: float = 164.0
const CAT_CUTOUT_PATH: String = "res://assets/art/vfx_r19_grin_cat.png"

static var _cached_cat_tex: Texture2D = null

var _card_tex: Texture2D = null
var _elapsed: float = 0.0
var _tilt_rad: float = 0.0
var _stacks: int = 1
var _is_super_crit: bool = false

static func get_cat_cutout_texture() -> Texture2D:
	if _cached_cat_tex != null:
		return _cached_cat_tex
	if ResourceLoader.exists(CAT_CUTOUT_PATH):
		var loaded: Resource = ResourceLoader.load(CAT_CUTOUT_PATH)
		if loaded is Texture2D:
			_cached_cat_tex = loaded as Texture2D
			return _cached_cat_tex
	var abs_path: String = ProjectSettings.globalize_path(CAT_CUTOUT_PATH)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.new()
		if img.load(abs_path) == OK and not img.is_empty():
			_cached_cat_tex = ImageTexture.create_from_image(img)
			return _cached_cat_tex
	_cached_cat_tex = PlaceholderArt.resolve_card_art(&"R19", 1, null, null)
	return _cached_cat_tex

func configure(p_world_pos: Vector2, p_stacks: int = 1, p_is_super_crit: bool = false) -> void:
	global_position = p_world_pos
	_stacks = maxi(p_stacks, 1)
	_is_super_crit = p_is_super_crit
	_tilt_rad = 0.11 if (int(p_world_pos.x + p_world_pos.y) % 2 == 0) else -0.11
	z_index = 68
	_card_tex = get_cat_cutout_texture()

func _ready() -> void:
	if _card_tex == null:
		_card_tex = get_cat_cutout_texture()
	if is_inside_tree():
		var label_txt: String = "桀桀桀!" if _is_super_crit else "暴击猫!"
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -24.0),
			label_txt,
			Color(1.45, 1.08, 0.24, 1.0),
			26 if _is_super_crit else 22
		)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_vfx(dt)

## 按战斗逻辑时间推进咧嘴猫弹出与淡出动画；结束后返回 true 并自动释放。
func step_vfx(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_elapsed += dt
	queue_redraw()
	if _elapsed >= DURATION_SEC:
		queue_free()
		return true
	return false

func get_card_texture() -> Texture2D:
	return _card_tex

func get_display_size_px() -> float:
	var stack_boost: float = 1.0 + float(mini(_stacks - 1, 2)) * 0.10 + (0.14 if _is_super_crit else 0.0)
	return BASE_CAT_SIZE_PX * stack_boost

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var u: float = clampf(_elapsed / DURATION_SEC, 0.0, 1.0)
	var inv_u: float = 1.0 - u

	# 1. 地面 112px 嚣张暴击猫扑金橙冲击环
	var ring_r: float = lerpf(28.0, SPLASH_RADIUS_PX, 1.0 - pow(inv_u, 2.2))
	draw_circle(Vector2.ZERO, ring_r * 0.68, Color(1.0, 0.72, 0.16, 0.16 * inv_u * alpha_scale))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(2.25, 1.68, 0.26, 0.90 * inv_u * alpha_scale), 3.6 * inv_u, true)

	# 2. 咧嘴暴击猫纯猫头透明抠图（放大显示，无背景卡片边框，配放射星芒与柔和金光外影）
	var pop_scale: float = 1.0
	if u < 0.16:
		pop_scale = lerpf(0.24, 1.22, u / 0.16)
	elif u < 0.30:
		pop_scale = lerpf(1.22, 1.02, (u - 0.16) / 0.14)
	var cat_alpha: float = 1.0 if u < 0.62 else clampf(1.0 - (u - 0.62) / 0.38, 0.0, 1.0)
	cat_alpha *= 0.98 * alpha_scale

	var cat_size: float = get_display_size_px() * pop_scale
	var rise_y: float = -84.0 - u * 26.0
	var wiggle: float = _tilt_rad + sin(_elapsed * 26.0) * 0.065

	draw_set_transform(Vector2(0.0, rise_y), wiggle, Vector2.ONE)
	# 背后柔和金光光晕 + 10 道金橙漫画爆发射线
	draw_circle(Vector2.ZERO, cat_size * 0.56, Color(1.35, 0.95, 0.18, 0.22 * cat_alpha))
	for ray_i: int in range(10):
		var a: float = float(ray_i) * (TAU / 10.0) + _elapsed * 1.4
		var dv: Vector2 = Vector2.from_angle(a)
		draw_line(
			dv * (cat_size * 0.42),
			dv * (cat_size * 0.72),
			Color(2.25, 1.78, 0.30, 0.76 * cat_alpha),
			3.0,
			true
		)
	if _card_tex != null:
		var rect: Rect2 = Rect2(-cat_size * 0.5, -cat_size * 0.5, cat_size, cat_size)
		# 轻微偏移暗影 + 金色轮廓微光，确保猫头在暗/亮地板上均立体醒目
		var shadow_rect: Rect2 = Rect2(rect.position + Vector2(4.0, 5.0), rect.size)
		draw_texture_rect(_card_tex, shadow_rect, false, Color(0.04, 0.02, 0.08, 0.52 * cat_alpha))
		var glow_size: float = cat_size * 1.05
		var glow_rect: Rect2 = Rect2(-glow_size * 0.5, -glow_size * 0.5, glow_size, glow_size)
		draw_texture_rect(_card_tex, glow_rect, false, Color(2.10, 1.58, 0.24, 0.36 * cat_alpha))
		draw_texture_rect(_card_tex, rect, false, Color(1.16, 1.14, 1.10, cat_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

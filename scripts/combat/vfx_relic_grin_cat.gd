class_name RelicGrinCatVFX
extends Node2D
## 《咧嘴暴击猫》（R19）暴击触发时的实战梗图显现特效：
## - 在暴击命中位置上方弹性弹出清晰的 R19.png 咧嘴橘猫梗图（带金橙粗边与漫画放射爆发星芒）；
## - 同步扩散 112px 暴击猫扑金橙冲击环与「桀桀桀!」漂浮字样，让 R19 在混战中一眼可见。

const DURATION_SEC: float = 0.72
const SPLASH_RADIUS_PX: float = 112.0

var _card_tex: Texture2D = null
var _elapsed: float = 0.0
var _tilt_rad: float = 0.0
var _stacks: int = 1
var _is_super_crit: bool = false

func configure(p_world_pos: Vector2, p_stacks: int = 1, p_is_super_crit: bool = false) -> void:
	global_position = p_world_pos
	_stacks = maxi(p_stacks, 1)
	_is_super_crit = p_is_super_crit
	_tilt_rad = 0.12 if (int(p_world_pos.x + p_world_pos.y) % 2 == 0) else -0.12
	z_index = 68
	_card_tex = PlaceholderArt.resolve_card_art(&"R19", 1, null, null)

func _ready() -> void:
	if _card_tex == null:
		_card_tex = PlaceholderArt.resolve_card_art(&"R19", 1, null, null)
	if is_inside_tree():
		var label_txt: String = "桀桀桀!" if _is_super_crit else "暴击猫!"
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -14.0),
			label_txt,
			Color(1.42, 1.06, 0.24, 1.0),
			24 if _is_super_crit else 20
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

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var u: float = clampf(_elapsed / DURATION_SEC, 0.0, 1.0)
	var inv_u: float = 1.0 - u

	# 1. 地面 112px 嚣张暴击猫扑金橙冲击环
	var ring_r: float = lerpf(24.0, SPLASH_RADIUS_PX, 1.0 - pow(inv_u, 2.2))
	draw_circle(Vector2.ZERO, ring_r * 0.65, Color(1.0, 0.72, 0.16, 0.16 * inv_u * alpha_scale))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(2.25, 1.68, 0.26, 0.88 * inv_u * alpha_scale), 3.4 * inv_u, true)

	# 2. 咧嘴暴击猫实体卡片（居中悬浮于暴击目标上方，带漫画放射星芒与轻度摇晃）
	var pop_scale: float = 1.0
	if u < 0.18:
		pop_scale = lerpf(0.28, 1.20, u / 0.18)
	elif u < 0.34:
		pop_scale = lerpf(1.20, 1.02, (u - 0.18) / 0.16)
	var card_alpha: float = 1.0 if u < 0.58 else clampf(1.0 - (u - 0.58) / 0.42, 0.0, 1.0)
	card_alpha *= 0.96 * alpha_scale

	var stack_boost: float = 1.0 + float(mini(_stacks - 1, 2)) * 0.10 + (0.14 if _is_super_crit else 0.0)
	var cw: float = 96.0 * pop_scale * stack_boost
	var ch: float = 52.0 * pop_scale * stack_boost
	var rise_y: float = -62.0 - u * 22.0
	var wiggle: float = _tilt_rad + sin(_elapsed * 26.0) * 0.06

	draw_set_transform(Vector2(0.0, rise_y), wiggle, Vector2.ONE)
	# 背后 8 道金橙漫画爆发射线
	for ray_i: int in range(8):
		var a: float = float(ray_i) * (TAU / 8.0) + _elapsed * 1.4
		var dv: Vector2 = Vector2.from_angle(a)
		draw_line(
			dv * (ch * 0.46),
			dv * (cw * 0.76),
			Color(2.25, 1.78, 0.30, 0.78 * card_alpha),
			2.6,
			true
		)
	var rect: Rect2 = Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
	draw_rect(rect.grow(4.2), Color(0.05, 0.04, 0.08, 0.90 * card_alpha), true)
	draw_rect(rect.grow(2.2), Color(2.30, 1.76, 0.24, 0.98 * card_alpha), false, 2.6)
	if _card_tex != null:
		draw_texture_rect(_card_tex, rect, false, Color(1.0, 1.0, 1.0, card_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

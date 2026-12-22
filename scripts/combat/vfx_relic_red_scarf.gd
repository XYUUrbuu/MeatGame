class_name RelicRedScarfVFX
extends Node2D
## 《热血红围巾》（R07）选卡获得时的 1.5 秒人物抠图登场特效：
## - 选中 R07 后，在主角身旁弹出透明底抠图人物 vfx_r07_red_scarf.png（保留斗笠与震惊表情，去除背景与水印）；
## - 跟随主角移动并持续完整 1.50 秒（受 TimeManager.combat_scale 控制，暂停选卡结束后完整播放）；
## - 配以红金热血光环扩散、旋转漫画冲击射线、上升火星粒子与弹性缩放淡出演出。

const DURATION_SEC: float = 1.50
const BASE_DISPLAY_SIZE_PX: float = 176.0
const CUTOUT_PATH: String = "res://assets/art/vfx_r07_red_scarf.png"

static var _cached_cutout_tex: Texture2D = null

signal finished()

var _anchor_player: PlayerController = null
var _cutout_tex: Texture2D = null
var _elapsed: float = 0.0
var _stacks: int = 1
var _is_finished: bool = false
var _spark_phases: PackedFloat32Array = PackedFloat32Array()
var _spark_radii: PackedFloat32Array = PackedFloat32Array()

## 加载并缓存 R07 透明底抠图人物贴图（兼容编辑器 .import 资源与 headless 文件直读）。
static func get_cutout_texture() -> Texture2D:
	if _cached_cutout_tex != null:
		return _cached_cutout_tex
	if ResourceLoader.exists(CUTOUT_PATH):
		var loaded: Resource = ResourceLoader.load(CUTOUT_PATH)
		if loaded is Texture2D:
			_cached_cutout_tex = loaded as Texture2D
			return _cached_cutout_tex
	var abs_path: String = ProjectSettings.globalize_path(CUTOUT_PATH)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.new()
		if img.load(abs_path) == OK and not img.is_empty():
			_cached_cutout_tex = ImageTexture.create_from_image(img)
			return _cached_cutout_tex
	_cached_cutout_tex = PlaceholderArt.resolve_card_art(&"R07", 1, null, null)
	return _cached_cutout_tex

## 清空静态缓存（便于资源热替换或测试重置）。
static func clear_texture_cache() -> void:
	_cached_cutout_tex = null

func configure(p_player: PlayerController, p_world_pos: Vector2, p_stacks: int = 1) -> void:
	_anchor_player = p_player
	global_position = p_player.global_position if (p_player != null and is_instance_valid(p_player)) else p_world_pos
	_stacks = maxi(p_stacks, 1)
	_elapsed = 0.0
	_is_finished = false
	z_index = 70
	_cutout_tex = get_cutout_texture()
	_init_sparks()

func _init_sparks() -> void:
	_spark_phases.clear()
	_spark_radii.clear()
	for i: int in range(12):
		_spark_phases.append(float(i) * (TAU / 12.0))
		_spark_radii.append(36.0 + float((i * 19) % 54))

func _ready() -> void:
	if _cutout_tex == null:
		_cutout_tex = get_cutout_texture()
	if _spark_phases.is_empty():
		_init_sparks()
	if is_inside_tree():
		var pop_label: String = "热血沸腾!" if _stacks <= 1 else "热血沸腾 ×%d!" % _stacks
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -148.0),
			pop_label,
			Color(2.25, 0.42, 0.36, 1.0),
			28
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			132.0,
			Color(2.25, 0.34, 0.42, 0.92),
			Color(2.30, 1.78, 0.28, 0.88),
			0.42
		)
		AudioManager.play_sfx(&"sfx_level_up", 0.06, -1.5, 0.05)
	queue_redraw()

func _exit_tree() -> void:
	_anchor_player = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_vfx(dt)

## 按战斗逻辑时间推进 1.5 秒人物特效；计时结束时自动释放并返回 true。
func step_vfx(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if _is_finished or dt <= 0.0:
		return _is_finished
	_elapsed += dt
	if _anchor_player != null and is_instance_valid(_anchor_player) and not _anchor_player.is_dead:
		global_position = _anchor_player.global_position
	queue_redraw()
	if _elapsed >= DURATION_SEC:
		_is_finished = true
		finished.emit()
		queue_free()
		return true
	return false

func get_elapsed() -> float:
	return _elapsed

func get_duration() -> float:
	return DURATION_SEC

func get_stacks() -> int:
	return _stacks

func is_finished() -> bool:
	return _is_finished

func get_display_size_px() -> float:
	return BASE_DISPLAY_SIZE_PX * (1.0 + float(mini(_stacks - 1, 2)) * 0.09)

func get_rendered_texture() -> Texture2D:
	return _cutout_tex

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if alpha_scale <= 0.01:
		return
	var u: float = clampf(_elapsed / DURATION_SEC, 0.0, 1.0)
	var inv_u: float = 1.0 - u

	# 1. 脚下双层热血红金脉冲光环（0 -> 1.5s 持续呼吸扩张）
	var ring_r: float = lerpf(42.0, 118.0, 1.0 - pow(inv_u, 2.0))
	var pulse: float = 0.72 + 0.28 * sin(_elapsed * 12.0)
	draw_circle(Vector2.ZERO, ring_r * 0.65, Color(1.0, 0.22, 0.30, 0.14 * inv_u * alpha_scale))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 44, Color(2.25, 0.32, 0.42, 0.85 * inv_u * pulse * alpha_scale), 3.4, true)
	draw_arc(Vector2.ZERO, ring_r * 0.76, 0.0, TAU, 36, Color(2.35, 1.80, 0.28, 0.72 * inv_u * alpha_scale), 2.2, true)

	# 2. 围绕主角上升的热血红金火星粒子
	for i: int in range(_spark_phases.size()):
		var ang: float = _spark_phases[i] + _elapsed * 2.1
		var rad: float = _spark_radii[i] * (0.75 + 0.35 * u)
		var rise: float = fmod(_elapsed * 78.0 + float(i) * 17.0, 140.0)
		var sp_pos: Vector2 = Vector2(cos(ang) * rad, -10.0 - rise)
		var sp_a: float = clampf(1.0 - rise / 140.0, 0.0, 1.0) * inv_u * alpha_scale
		var sp_col: Color = Color(2.35, 0.44, 0.34, 0.92 * sp_a) if (i & 1) == 0 else Color(2.40, 1.90, 0.32, 0.92 * sp_a)
		draw_circle(sp_pos, 3.6 + 1.8 * sp_a, sp_col)

	# 3. 人物透明抠图本体：弹性冲入（0~0.18s）-> 悬浮震颤（0.18~1.18s）-> 优雅上浮淡出（1.18~1.50s）
	var pop_scale: float = 1.0
	if u < 0.12:
		pop_scale = lerpf(0.24, 1.24, u / 0.12)
	elif u < 0.22:
		pop_scale = lerpf(1.24, 1.0, (u - 0.12) / 0.10)
	else:
		pop_scale = 1.0 + sin(_elapsed * 9.0) * 0.032

	var fig_alpha: float = 1.0
	if u < 0.08:
		fig_alpha = u / 0.08
	elif u > 0.78:
		fig_alpha = clampf(1.0 - (u - 0.78) / 0.22, 0.0, 1.0)
	fig_alpha *= 0.98 * alpha_scale

	var fig_size: float = get_display_size_px() * pop_scale
	var hover_y: float = -108.0 - u * 28.0 + sin(_elapsed * 7.5) * 4.5
	var wobble_rot: float = sin(_elapsed * 16.0) * (0.075 if u < 0.30 else 0.035)

	draw_set_transform(Vector2(0.0, hover_y), wobble_rot, Vector2.ONE)
	# 背后红金气场与 12 道旋转漫画爆发冲击射线
	draw_circle(Vector2.ZERO, fig_size * 0.50, Color(1.45, 0.26, 0.34, 0.22 * fig_alpha))
	for ray_i: int in range(12):
		var a: float = float(ray_i) * (TAU / 12.0) + _elapsed * 1.15
		var dv: Vector2 = Vector2.from_angle(a)
		var ray_col: Color = Color(2.35, 0.42, 0.36, 0.72 * fig_alpha) if (ray_i & 1) == 0 else Color(2.40, 1.85, 0.30, 0.68 * fig_alpha)
		draw_line(dv * (fig_size * 0.38), dv * (fig_size * 0.68), ray_col, 3.0, true)

	if _cutout_tex != null:
		var rect: Rect2 = Rect2(-fig_size * 0.5, -fig_size * 0.5, fig_size, fig_size)
		# 深色轮廓投影 + 热血红金外发光描影 + 高清人物本体
		var shadow_rect: Rect2 = Rect2(rect.position + Vector2(4.0, 6.0), rect.size)
		draw_texture_rect(_cutout_tex, shadow_rect, false, Color(0.05, 0.02, 0.08, 0.50 * fig_alpha))
		var glow_size: float = fig_size * 1.05
		var glow_rect: Rect2 = Rect2(-glow_size * 0.5, -glow_size * 0.5, glow_size, glow_size)
		draw_texture_rect(_cutout_tex, glow_rect, false, Color(2.25, 0.48, 0.34, 0.38 * fig_alpha))
		draw_texture_rect(_cutout_tex, rect, false, Color(1.08, 1.06, 1.04, fig_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

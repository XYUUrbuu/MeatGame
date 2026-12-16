class_name SkillNahIdWinLowerBody
extends Node2D
## 《会赢的！》（S15_NAH_ID_WIN）选中后分离并直接长腿跑走的角色下半身实体：
## - 0.00~0.28s：腰斩银青横切剑光闪过，下半身微停顿并弹出「下半身润了!」漫画字；
## - 0.28~4.20s：下半身掉头疯狂迈步狂奔（高频弹跳摇晃 + 脚底烟尘 + 速度线 + 「我先溜了!」气泡），加速跑出战场画面并销毁。

const SLICE_BEAT_SEC: float = 0.28
const MAX_LIFETIME_SEC: float = 4.20
const MAX_ESCAPE_DISTANCE_PX: float = 1280.0
const START_RUN_SPEED_PX: float = 290.0
const MAX_RUN_SPEED_PX: float = 640.0

var _lower_tex: Texture2D = null
var _sprite_scale: float = 0.5
var _sprite_offset: Vector2 = Vector2(0.0, -14.0)
var _flip_h: bool = false
var _escape_dir: Vector2 = Vector2.RIGHT
var _start_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _distance_traveled: float = 0.0
var _dust_puffs: Array[Dictionary] = []
var _dust_timer: float = 0.0
var _speech_text: String = "我先溜了!"
var _speech_font: Font = null

func configure(
	p_lower_tex: Texture2D,
	p_start_pos: Vector2,
	p_sprite_scale: float,
	p_sprite_offset: Vector2,
	p_flip_h: bool,
	p_escape_dir: Vector2 = Vector2.RIGHT
) -> void:
	_lower_tex = p_lower_tex
	_start_pos = p_start_pos
	global_position = p_start_pos
	_sprite_scale = maxf(p_sprite_scale, 0.05)
	_sprite_offset = p_sprite_offset
	_flip_h = p_flip_h
	_escape_dir = p_escape_dir.normalized() if p_escape_dir.length_squared() > 0.001 else Vector2(0.95, 0.22).normalized()
	_speech_text = "我先溜了!" if int(absf(p_start_pos.x)) % 2 == 0 else "你自己赢吧!"
	z_index = 51

func _ready() -> void:
	_speech_font = ThemeDB.fallback_font
	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(56.0, 16.0),
			"下半身润了!",
			Color(1.0, 1.48, 1.68, 1.0),
			22
		)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_runaway(dt)

## 按战斗逻辑时间推进腰斩停顿与下半身狂奔逃离动画；跑出战场后返回 true 并自动释放。
func step_runaway(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_elapsed += dt
	if _elapsed > SLICE_BEAT_SEC:
		var run_t: float = _elapsed - SLICE_BEAT_SEC
		var speed_u: float = clampf(run_t / 0.85, 0.0, 1.0)
		var spd: float = lerpf(START_RUN_SPEED_PX, MAX_RUN_SPEED_PX, speed_u)
		var step_vec: Vector2 = _escape_dir * (spd * dt)
		global_position += step_vec
		_distance_traveled += step_vec.length()
		_flip_h = _escape_dir.x < 0.0
		_dust_timer -= dt
		if _dust_timer <= 0.0:
			_dust_timer = 0.055
			_dust_puffs.append({
				"world_pos": global_position + Vector2(0.0, 14.0) - _escape_dir * 12.0,
				"age": 0.0,
				"radius": 10.0 + float(_dust_puffs.size() % 3) * 3.0,
			})

	var next_puffs: Array[Dictionary] = []
	for p: Dictionary in _dust_puffs:
		var age: float = float(p.get("age", 0.0)) + dt
		if age < 0.42:
			p["age"] = age
			next_puffs.append(p)
	_dust_puffs = next_puffs

	queue_redraw()
	if _elapsed >= MAX_LIFETIME_SEC or _distance_traveled >= MAX_ESCAPE_DISTANCE_PX:
		queue_free()
		return true
	return false

func get_lower_texture() -> Texture2D:
	return _lower_tex

func get_distance_traveled() -> float:
	return _distance_traveled

func is_running_away() -> bool:
	return _elapsed > SLICE_BEAT_SEC

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_out: float = 1.0
	if _elapsed > MAX_LIFETIME_SEC - 0.55:
		fade_out = clampf((MAX_LIFETIME_SEC - _elapsed) / 0.55, 0.0, 1.0)
	var draw_alpha: float = fade_out * alpha_scale

	# 1. 脚底逃跑烟尘云团
	for p: Dictionary in _dust_puffs:
		var age: float = float(p.get("age", 0.0))
		var u_p: float = clampf(age / 0.42, 0.0, 1.0)
		var local_p: Vector2 = (p.get("world_pos", global_position) as Vector2) - global_position
		var rad: float = float(p.get("radius", 10.0)) * (0.7 + 0.85 * u_p)
		draw_circle(local_p, rad, Color(0.86, 0.94, 1.0, (1.0 - u_p) * 0.45 * draw_alpha))

	# 2. 0.0~0.38s 腰斩银白青光切线
	if _elapsed < 0.38:
		var su: float = clampf(_elapsed / 0.38, 0.0, 1.0)
		var sinv: float = 1.0 - su
		var slash_half: float = lerpf(40.0, 138.0, clampf(su * 2.4, 0.0, 1.0))
		draw_line(
			Vector2(-slash_half, -4.0),
			Vector2(slash_half, -4.0),
			Color(1.85, 2.45, 2.65, 0.95 * sinv * alpha_scale),
			5.5 * sinv,
			true
		)
		draw_line(
			Vector2(-slash_half * 0.85, -4.0),
			Vector2(slash_half * 0.85, -4.0),
			Color(2.5, 2.5, 2.5, sinv * alpha_scale),
			2.4 * sinv,
			true
		)

	# 3. 脚底接地椭圆阴影
	var run_active: bool = _elapsed > SLICE_BEAT_SEC
	var run_t: float = maxf(_elapsed - SLICE_BEAT_SEC, 0.0)
	var hop_y: float = -absf(sin(run_t * 28.0)) * 9.5 if run_active else 0.0
	var tilt_rad: float = 0.0
	if run_active:
		var lean: float = -0.22 if _flip_h else 0.22
		tilt_rad = lean + sin(run_t * 26.0) * 0.16

	draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, 16.0, Color(0.03, 0.04, 0.08, 0.52 * draw_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 狂奔速度线（身后拉出 3 道急跑流线）
	if run_active:
		var back_dir: Vector2 = -_escape_dir
		for i: int in range(3):
			var off_y: float = -2.0 + float(i) * 8.0
			var len_px: float = 28.0 + float((i + int(run_t * 18.0)) % 3) * 14.0
			var start_p: Vector2 = Vector2(0.0, off_y) + back_dir * 16.0
			draw_line(start_p, start_p + back_dir * len_px, Color(0.85, 1.95, 2.35, 0.72 * draw_alpha), 2.2, true)

	# 5. 绘制真实裁切出来的角色下半身贴图（保留原角色画风，奔跑时略微放大 1.15x 增强辨识度）
	if _lower_tex != null:
		var tex_sz: Vector2 = Vector2(float(_lower_tex.get_width()), float(_lower_tex.get_height()))
		var vis_scale: float = _sprite_scale * (1.16 if run_active else 1.0)
		var sx: float = -vis_scale if _flip_h else vis_scale
		var sy: float = vis_scale
		if run_active:
			var stride_sq: float = sin(run_t * 28.0) * 0.08
			sx *= (1.0 + stride_sq)
			sy *= (1.0 - stride_sq)
		draw_set_transform(Vector2(0.0, hop_y), tilt_rad, Vector2(sx, sy))
		var dst: Rect2 = Rect2(-tex_sz * 0.5 + _sprite_offset, tex_sz)
		draw_texture_rect(_lower_tex, dst, false, Color(1.0, 1.0, 1.0, draw_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. 下半身头顶搞笑逃跑台词气泡（「我先溜了!」）
	if run_active and _speech_font != null and run_t < 3.2:
		var bubble_pos: Vector2 = Vector2(0.0, -28.0 + hop_y * 0.5)
		var bubble_rect: Rect2 = Rect2(bubble_pos.x - 42.0, bubble_pos.y - 16.0, 84.0, 22.0)
		draw_rect(bubble_rect, Color(0.06, 0.09, 0.16, 0.86 * draw_alpha), true)
		draw_rect(bubble_rect, Color(0.55, 1.85, 2.25, 0.92 * draw_alpha), false, 1.6)
		draw_string(
			_speech_font,
			Vector2(bubble_pos.x - 36.0, bubble_pos.y),
			_speech_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			72.0,
			13,
			Color(0.95, 0.98, 1.0, draw_alpha)
		)

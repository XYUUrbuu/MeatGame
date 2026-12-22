class_name MemeShowcaseVFX
extends Node2D
## 统一梗图技能/遗物选择与发动特效演出节点（覆盖全部实拍/梗图卡面，明确排除程序生成占位图）。
##
## 特性：
## - 默认持续 1.50 秒（受 TimeManager.combat_scale 控制，暂停选卡结束后完整播放）；
## - 支持两种形态：透明底人物/道具抠图（is_cutout=true，悬空发光轮廓）与漫画潮酷浮卡（is_cutout=false，粗墨边+硬投影+霓虹光环）；
## - 内置 8 种主题化次级动效（显卡扇叶、电弧闪电、功德佛光、重卡冲击、烈焰红温、影分身残影、金币雨、漫画爆发射线）。

const DEFAULT_DURATION_SEC: float = 1.50
const DEFAULT_CUTOUT_SIZE_PX: float = 166.0
const DEFAULT_CARD_WIDTH_PX: float = 186.0

## 明确排除的「我方程序/AI 生成图」技能与强化 ID（不触发梗图浮现特效）。
const EXCLUDED_GENERATED_IDS: Array[StringName] = [
	&"R08",
	&"W03_EVO",
	&"boost_power",
	&"boost_charge",
	&"boost_magnet",
	&"fb_power",
	&"fb_charge",
	&"fb_magnet",
	&"fb_vitality",
]

enum EffectStyle {
	MANGA_BURST = 0,
	TECH_FAN = 1,
	ELECTRIC_ARC = 2,
	MERIT_HALO = 3,
	TRUCK_IMPACT = 4,
	FLAME_AURA = 5,
	CLONE_ECHO = 6,
	GOLD_SHOWER = 7,
}

static var _tex_cache: Dictionary = {}

signal finished(card_id: StringName)

var card_id: StringName = &""
var duration_sec: float = DEFAULT_DURATION_SEC
var stacks: int = 1

var _anchor_node: Node2D = null
var _follow_anchor: bool = true
var _tex: Texture2D = null
var _is_cutout: bool = false
var _style: EffectStyle = EffectStyle.MANGA_BURST
var _primary_col: Color = Color(2.25, 0.42, 0.56, 1.0)
var _secondary_col: Color = Color(2.30, 1.82, 0.30, 1.0)
var _shout_text: String = ""
var _emit_shout: bool = true
var _hover_offset_y: float = -106.0
var _elapsed: float = 0.0
var _is_finished: bool = false
var _particle_angles: PackedFloat32Array = PackedFloat32Array()
var _particle_radii: PackedFloat32Array = PackedFloat32Array()

## 查询某 ID 是否属于明确排除的程序/生成图技能。
static func is_generated_art_excluded(p_id: StringName) -> bool:
	return EXCLUDED_GENERATED_IDS.has(p_id)

## 查询指定技能/遗物 ID 是否已配置实拍/梗图展示特效。
static func has_showcase_for(p_id: StringName) -> bool:
	if p_id == &"" or is_generated_art_excluded(p_id):
		return false
	return not _get_spec(p_id).is_empty()

## 返回全部已注册实拍/梗图特效 ID 列表（供自动化覆盖率测试校验）。
static func get_supported_ids() -> Array[StringName]:
	return [
		&"R01", &"R02", &"R03", &"R04",
		&"R14", &"R15", &"R16", &"R17", &"R18", &"R19",
		&"R20", &"R21", &"R22", &"R23", &"R24", &"R25", &"R26",
		&"boost_overclock",
		&"S01", &"S02", &"S03_DEATH_DEFY",
		&"S06_MEETING_PULL", &"S22_CRAZY_THURSDAY",
	]

## 清空贴图静态缓存（供资源热更新与单元测试隔离）。
static func clear_texture_cache() -> void:
	_tex_cache.clear()

## 加载指定 ID 对应的抠图/卡面贴图（优先 res://assets/art/vfx_*.png 透明抠图，其次外置卡面图）。
static func resolve_showcase_texture(p_id: StringName) -> Texture2D:
	if _tex_cache.has(p_id):
		return _tex_cache[p_id] as Texture2D
	var spec: Dictionary = _get_spec(p_id)
	var vfx_path: String = String(spec.get("vfx_path", ""))
	var tex: Texture2D = null
	if not vfx_path.is_empty():
		tex = _load_texture_direct(vfx_path)
	if tex == null:
		tex = PlaceholderArt.find_drop_in_card_texture(p_id)
	if tex == null:
		tex = PlaceholderArt.resolve_card_art(p_id, 1, null, null)
	if tex != null:
		_tex_cache[p_id] = tex
	return tex

static func _load_texture_direct(res_path: String) -> Texture2D:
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

static func _get_spec(p_id: StringName) -> Dictionary:
	match p_id:
		&"R01":
			return {
				"vfx_path": "res://assets/art/vfx_r01_gpu_cooler.png",
				"is_cutout": true,
				"style": EffectStyle.TECH_FAN,
				"shout": "RTX 4090 超频!",
				"primary": Color(0.32, 2.20, 1.52, 1.0),
				"secondary": Color(0.36, 1.92, 2.45, 1.0),
				"duration": 1.50,
			}
		&"R02":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.ELECTRIC_ARC,
				"shout": "高压电弧!",
				"primary": Color(0.38, 1.68, 2.55, 1.0),
				"secondary": Color(1.95, 2.25, 2.55, 1.0),
				"duration": 1.50,
			}
		&"R03":
			return {
				"vfx_path": "res://assets/art/vfx_r03_cyber_beads.png",
				"is_cutout": true,
				"style": EffectStyle.MERIT_HALO,
				"shout": "功德 +99999!",
				"primary": Color(2.35, 1.92, 0.34, 1.0),
				"secondary": Color(0.45, 2.25, 1.85, 1.0),
				"duration": 1.50,
			}
		&"R04":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.TRUCK_IMPACT,
				"shout": "你要撞大运咯!",
				"primary": Color(2.35, 0.36, 0.42, 1.0),
				"secondary": Color(2.40, 1.88, 0.28, 1.0),
				"duration": 1.50,
			}
		&"R14":
			return {
				"vfx_path": "res://assets/art/vfx_r14_night_pill.png",
				"is_cutout": true,
				"style": EffectStyle.FLAME_AURA,
				"shout": "对我使用炎拳吧!",
				"primary": Color(2.40, 0.62, 0.22, 1.0),
				"secondary": Color(2.45, 1.75, 0.32, 1.0),
				"duration": 1.50,
			}
		&"R15":
			return {
				"vfx_path": "res://assets/art/vfx_r15_iron_shoulder.png",
				"is_cutout": true,
				"style": EffectStyle.MANGA_BURST,
				"shout": "铁山靠!",
				"primary": Color(0.42, 2.05, 2.45, 1.0),
				"secondary": Color(2.25, 2.25, 2.40, 1.0),
				"duration": 1.50,
			}
		&"R16":
			return {
				"vfx_path": "res://assets/art/vfx_r16_wisdom_siphon.png",
				"is_cutout": true,
				"style": EffectStyle.MERIT_HALO,
				"shout": "智慧虹吸!",
				"primary": Color(0.54, 2.28, 0.72, 1.0),
				"secondary": Color(2.20, 2.15, 0.56, 1.0),
				"duration": 1.50,
			}
		&"R17":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.MANGA_BURST,
				"shout": "应急食品!",
				"primary": Color(2.35, 1.86, 0.46, 1.0),
				"secondary": Color(2.25, 0.72, 1.48, 1.0),
				"duration": 1.50,
			}
		&"R18":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.FLAME_AURA,
				"shout": "憋住别笑!",
				"primary": Color(2.35, 0.38, 0.48, 1.0),
				"secondary": Color(2.40, 1.32, 0.38, 1.0),
				"duration": 1.50,
			}
		&"R19":
			return {
				"vfx_path": "res://assets/art/vfx_r19_grin_cat.png",
				"is_cutout": true,
				"style": EffectStyle.MANGA_BURST,
				"shout": "桀桀桀!",
				"primary": Color(2.30, 1.72, 0.28, 1.0),
				"secondary": Color(2.20, 0.68, 0.24, 1.0),
				"duration": 1.50,
			}
		&"R20":
			return {
				"vfx_path": "res://assets/art/vfx_r20_nailong_stare.png",
				"is_cutout": true,
				"style": EffectStyle.MANGA_BURST,
				"shout": "盯——!",
				"primary": Color(2.40, 1.98, 0.24, 1.0),
				"secondary": Color(0.48, 2.12, 2.45, 1.0),
				"duration": 1.50,
			}
		&"R21":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.CLONE_ECHO,
				"shout": "影分身齐射!",
				"primary": Color(2.35, 1.85, 0.34, 1.0),
				"secondary": Color(0.36, 2.08, 2.50, 1.0),
				"duration": 1.50,
			}
		&"R22":
			return {
				"vfx_path": "res://assets/art/vfx_r22_big_light.png",
				"is_cutout": true,
				"style": EffectStyle.MANGA_BURST,
				"shout": "放大灯!",
				"primary": Color(2.35, 0.42, 0.56, 1.0),
				"secondary": Color(2.45, 2.10, 0.44, 1.0),
				"duration": 1.50,
			}
		&"R23":
			return {
				"vfx_path": "res://assets/art/vfx_r23_capybara.png",
				"is_cutout": true,
				"style": EffectStyle.MERIT_HALO,
				"shout": "情绪稳定~",
				"primary": Color(2.28, 1.58, 0.42, 1.0),
				"secondary": Color(0.56, 2.22, 1.38, 1.0),
				"duration": 1.50,
			}
		&"R24":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.FLAME_AURA,
				"shout": "吗喽也要上班!",
				"primary": Color(2.05, 0.38, 2.35, 1.0),
				"secondary": Color(2.35, 0.44, 0.52, 1.0),
				"duration": 1.50,
			}
		&"R25":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.MANGA_BURST,
				"shout": "曼波~!",
				"primary": Color(2.35, 0.62, 1.48, 1.0),
				"secondary": Color(0.42, 2.15, 2.48, 1.0),
				"duration": 1.50,
			}
		&"R26":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.GOLD_SHOWER,
				"shout": "别吵我在赚大钱!",
				"primary": Color(2.45, 1.94, 0.28, 1.0),
				"secondary": Color(0.46, 2.25, 1.18, 1.0),
				"duration": 1.50,
			}
		&"boost_overclock":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.ELECTRIC_ARC,
				"shout": "极限摸鱼超频!",
				"primary": Color(0.45, 1.85, 2.50, 1.0),
				"secondary": Color(2.35, 0.42, 0.68, 1.0),
				"duration": 1.50,
			}
		&"S01":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.MERIT_HALO,
				"shout": "续命输液!",
				"primary": Color(2.38, 1.72, 0.32, 1.0),
				"secondary": Color(0.46, 2.25, 1.25, 1.0),
				"duration": 1.50,
			}
		&"S02":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.FLAME_AURA,
				"shout": "这家伙在说什么呢?",
				"primary": Color(1.65, 0.38, 2.45, 1.0),
				"secondary": Color(2.35, 0.28, 0.46, 1.0),
				"duration": 1.50,
			}
		&"S03_DEATH_DEFY":
			return {
				"vfx_path": "",
				"is_cutout": false,
				"style": EffectStyle.MERIT_HALO,
				"shout": "名刀司命就绪!",
				"primary": Color(2.40, 1.92, 0.32, 1.0),
				"secondary": Color(0.42, 2.15, 2.50, 1.0),
				"duration": 1.50,
			}
		&"S06_MEETING_PULL":
			return {
				"vfx_path": "res://assets/art/vfx_s06_meeting_pull.png",
				"is_cutout": true,
				"style": EffectStyle.MANGA_BURST,
				"shout": "公司的福气!",
				"primary": Color(2.30, 0.36, 0.68, 1.0),
				"secondary": Color(2.38, 1.88, 0.34, 1.0),
				"duration": 1.35,
			}
		&"S22_CRAZY_THURSDAY":
			return {
				"vfx_path": "res://assets/art/vfx_s22_crazy_thursday.png",
				"is_cutout": true,
				"style": EffectStyle.GOLD_SHOWER,
				"shout": "V我50!",
				"primary": Color(2.38, 0.34, 0.36, 1.0),
				"secondary": Color(2.45, 1.92, 0.28, 1.0),
				"duration": 1.50,
			}
		_:
			return {}

func configure(
	p_card_id: StringName,
	p_anchor: Node2D,
	p_world_pos: Vector2,
	p_stacks: int = 1,
	p_follow_anchor: bool = true,
	p_emit_shout: bool = true
) -> bool:
	var spec: Dictionary = _get_spec(p_card_id)
	if spec.is_empty():
		return false
	card_id = p_card_id
	_anchor_node = p_anchor
	_follow_anchor = p_follow_anchor
	global_position = p_anchor.global_position if (p_follow_anchor and p_anchor != null and is_instance_valid(p_anchor)) else p_world_pos
	stacks = maxi(p_stacks, 1)
	duration_sec = float(spec.get("duration", DEFAULT_DURATION_SEC))
	_is_cutout = bool(spec.get("is_cutout", false))
	_style = int(spec.get("style", EffectStyle.MANGA_BURST)) as EffectStyle
	_primary_col = spec.get("primary", Color(2.25, 0.42, 0.56, 1.0)) as Color
	_secondary_col = spec.get("secondary", Color(2.30, 1.82, 0.30, 1.0)) as Color
	_shout_text = String(spec.get("shout", ""))
	_emit_shout = p_emit_shout
	_hover_offset_y = -106.0 if p_follow_anchor else -68.0
	_elapsed = 0.0
	_is_finished = false
	z_index = 70
	_tex = resolve_showcase_texture(p_card_id)
	_init_particles()
	return true

func _init_particles() -> void:
	_particle_angles.clear()
	_particle_radii.clear()
	for i: int in range(12):
		_particle_angles.append(float(i) * (TAU / 12.0))
		_particle_radii.append(36.0 + float((i * 23) % 58))

func _ready() -> void:
	if _tex == null and card_id != &"":
		_tex = resolve_showcase_texture(card_id)
	if _particle_angles.is_empty():
		_init_particles()
	if is_inside_tree():
		if _emit_shout and not _shout_text.is_empty():
			var label: String = _shout_text if stacks <= 1 else "%s ×%d" % [_shout_text, stacks]
			VFXManager.spawn_comic_pop(
				global_position + Vector2(0.0, _hover_offset_y - 44.0),
				label,
				_primary_col,
				26
			)
		VFXManager.spawn_aura_pulse(global_position, 118.0, _primary_col, _secondary_col, 0.38)
	queue_redraw()

func _exit_tree() -> void:
	_anchor_node = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_vfx(dt)

## 按战斗逻辑时间推进特效；计时结束时发出 finished 信号并自动释放，返回 true。
func step_vfx(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if _is_finished or dt <= 0.0:
		return _is_finished
	_elapsed += dt
	if _follow_anchor and _anchor_node != null and is_instance_valid(_anchor_node):
		if not (_anchor_node is PlayerController and (_anchor_node as PlayerController).is_dead):
			global_position = _anchor_node.global_position
	queue_redraw()
	if _elapsed >= duration_sec:
		_is_finished = true
		finished.emit(card_id)
		queue_free()
		return true
	return false

func get_elapsed() -> float:
	return _elapsed

func get_duration() -> float:
	return duration_sec

func is_finished() -> bool:
	return _is_finished

func is_cutout_mode() -> bool:
	return _is_cutout

func get_rendered_texture() -> Texture2D:
	return _tex

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if alpha_scale <= 0.01:
		return
	var u: float = clampf(_elapsed / maxf(duration_sec, 0.01), 0.0, 1.0)
	var inv_u: float = 1.0 - u

	# 1. 脚下主题化光环与专属次级动效
	_draw_ground_and_style_fx(u, inv_u, alpha_scale)

	# 2. 弹性登场缩放曲线与平滑淡出
	var pop_scale: float = 1.0
	if u < 0.12:
		pop_scale = lerpf(0.24, 1.22, u / 0.12)
	elif u < 0.22:
		pop_scale = lerpf(1.22, 1.0, (u - 0.12) / 0.10)
	else:
		pop_scale = 1.0 + sin(_elapsed * 8.5) * 0.030

	var fig_alpha: float = 1.0
	if u < 0.08:
		fig_alpha = u / 0.08
	elif u > 0.78:
		fig_alpha = clampf(1.0 - (u - 0.78) / 0.22, 0.0, 1.0)
	fig_alpha *= 0.98 * alpha_scale

	var stack_boost: float = 1.0 + float(mini(stacks - 1, 2)) * 0.07
	var hover_y: float = _hover_offset_y - u * 26.0 + sin(_elapsed * 7.0) * 4.0
	var wobble_rot: float = sin(_elapsed * 14.0) * (0.065 if u < 0.30 else 0.030)

	# R21 影分身专属：在主图左右滑出两道青/金半透明残影分身
	if _style == EffectStyle.CLONE_ECHO and _tex != null:
		var spread_x: float = lerpf(18.0, 96.0, 1.0 - pow(inv_u, 2.2))
		for sgn: float in [-1.0, 1.0]:
			var echo_col: Color = _secondary_col if sgn < 0.0 else _primary_col
			draw_set_transform(Vector2(sgn * spread_x, hover_y + 8.0), sgn * 0.09, Vector2(0.84, 0.84))
			_draw_card_plaque(DEFAULT_CARD_WIDTH_PX * pop_scale * stack_boost, fig_alpha * 0.46, echo_col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_set_transform(Vector2(0.0, hover_y), wobble_rot, Vector2.ONE)
	# 背后漫画爆发射线与柔和气场
	var aura_r: float = 82.0 * pop_scale * stack_boost
	draw_circle(Vector2.ZERO, aura_r, Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.18 * fig_alpha))
	var ray_count: int = 10
	for ri: int in range(ray_count):
		var a: float = float(ri) * (TAU / float(ray_count)) + _elapsed * 1.1
		var dv: Vector2 = Vector2.from_angle(a)
		var rcol: Color = _primary_col if (ri & 1) == 0 else _secondary_col
		draw_line(dv * (aura_r * 0.72), dv * (aura_r * 1.32), Color(rcol.r, rcol.g, rcol.b, 0.64 * fig_alpha), 2.8, true)

	if _tex != null:
		if _is_cutout:
			var sz: float = DEFAULT_CUTOUT_SIZE_PX * pop_scale * stack_boost
			var rect: Rect2 = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
			var shadow_rect: Rect2 = Rect2(rect.position + Vector2(4.0, 6.0), rect.size)
			draw_texture_rect(_tex, shadow_rect, false, Color(0.04, 0.02, 0.08, 0.48 * fig_alpha))
			var glow_rect: Rect2 = rect.grow(4.5)
			draw_texture_rect(_tex, glow_rect, false, Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.36 * fig_alpha))
			draw_texture_rect(_tex, rect, false, Color(1.08, 1.06, 1.04, fig_alpha))
		else:
			_draw_card_plaque(DEFAULT_CARD_WIDTH_PX * pop_scale * stack_boost, fig_alpha, _primary_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_card_plaque(card_w: float, alpha: float, border_col: Color) -> void:
	if _tex == null or alpha <= 0.01:
		return
	var aspect: float = 268.0 / 512.0
	if _tex.get_width() > 0:
		aspect = clampf(float(_tex.get_height()) / float(_tex.get_width()), 0.48, 0.90)
	var card_h: float = card_w * aspect
	var rect: Rect2 = Rect2(-card_w * 0.5, -card_h * 0.5, card_w, card_h)
	# 硬漫画黑投影 + 霓虹发光底框 + 粗黑墨边 + 梗图本体 + 四角亮白高光括号
	draw_rect(Rect2(rect.position + Vector2(6.0, 7.0), rect.size), Color(0.03, 0.02, 0.06, 0.72 * alpha), true)
	draw_rect(rect.grow(5.5), Color(border_col.r, border_col.g, border_col.b, 0.38 * alpha), true)
	draw_rect(rect.grow(2.5), Color(0.05, 0.04, 0.09, 0.96 * alpha), true)
	draw_texture_rect(_tex, rect, false, Color(1.05, 1.04, 1.02, alpha))
	draw_rect(rect.grow(2.5), Color(border_col.r, border_col.g, border_col.b, 0.92 * alpha), false, 2.6, true)
	var c_len: float = 13.0
	var b_col: Color = Color(_secondary_col.r, _secondary_col.g, _secondary_col.b, 0.94 * alpha)
	var x0: float = rect.position.x - 4.0
	var y0: float = rect.position.y - 4.0
	var x1: float = rect.end.x + 4.0
	var y1: float = rect.end.y + 4.0
	draw_line(Vector2(x0, y0), Vector2(x0 + c_len, y0), b_col, 2.6, true)
	draw_line(Vector2(x0, y0), Vector2(x0, y0 + c_len), b_col, 2.6, true)
	draw_line(Vector2(x1, y0), Vector2(x1 - c_len, y0), b_col, 2.6, true)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + c_len), b_col, 2.6, true)
	draw_line(Vector2(x0, y1), Vector2(x0 + c_len, y1), b_col, 2.6, true)
	draw_line(Vector2(x0, y1), Vector2(x0, y1 - c_len), b_col, 2.6, true)
	draw_line(Vector2(x1, y1), Vector2(x1 - c_len, y1), b_col, 2.6, true)
	draw_line(Vector2(x1, y1), Vector2(x1, y1 - c_len), b_col, 2.6, true)

func _draw_ground_and_style_fx(u: float, inv_u: float, alpha_scale: float) -> void:
	var ring_r: float = lerpf(38.0, 114.0, 1.0 - pow(inv_u, 2.0))
	var pulse: float = 0.72 + 0.28 * sin(_elapsed * 12.0)
	draw_circle(Vector2.ZERO, ring_r * 0.62, Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.11 * inv_u * alpha_scale))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 40, Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.80 * inv_u * pulse * alpha_scale), 3.2, true)
	draw_arc(Vector2.ZERO, ring_r * 0.72, 0.0, TAU, 32, Color(_secondary_col.r, _secondary_col.g, _secondary_col.b, 0.66 * inv_u * alpha_scale), 2.0, true)

	match _style:
		EffectStyle.TECH_FAN:
			# 旋转 6 叶显卡涡轮气流弧
			var spin: float = _elapsed * 8.5
			for i: int in range(6):
				var a0: float = spin + float(i) * (TAU / 6.0)
				draw_arc(Vector2.ZERO, ring_r * 0.88, a0, a0 + 0.55, 10, Color(_secondary_col.r, _secondary_col.g, _secondary_col.b, 0.85 * inv_u * alpha_scale), 3.0, true)
		EffectStyle.ELECTRIC_ARC:
			# 锯齿状跳动高压电弧
			for b_i: int in range(4):
				var base_a: float = float(b_i) * (TAU * 0.25) + floorf(_elapsed * 18.0) * 0.45
				var d: Vector2 = Vector2.from_angle(base_a)
				var p: Vector2 = d.orthogonal()
				var p0: Vector2 = d * 24.0
				var p1: Vector2 = d * 56.0 + p * (14.0 if (b_i & 1) == 0 else -14.0)
				var p2: Vector2 = d * 88.0 - p * (10.0 if (b_i & 1) == 0 else -10.0)
				var p3: Vector2 = d * (ring_r * 1.05)
				draw_polyline(PackedVector2Array([p0, p1, p2, p3]), Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.90 * inv_u * alpha_scale), 3.4, true)
				draw_polyline(PackedVector2Array([p0, p1, p2, p3]), Color(2.2, 2.4, 2.55, 0.85 * inv_u * alpha_scale), 1.4, true)
		EffectStyle.MERIT_HALO:
			# 功德/神圣双环 + 缓慢升腾光环
			for k: int in range(3):
				var rise: float = fmod(_elapsed * 58.0 + float(k) * 42.0, 126.0)
				var ra: float = clampf(1.0 - rise / 126.0, 0.0, 1.0) * inv_u * alpha_scale
				draw_set_transform(Vector2(0.0, -rise), 0.0, Vector2(1.0, 0.36))
				draw_arc(Vector2.ZERO, 48.0 + rise * 0.25, 0.0, TAU, 28, Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.78 * ra), 2.4, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		EffectStyle.TRUCK_IMPACT:
			# 警示冲击放射线 + 地面双条胎痕感红金线
			for s_i: int in range(8):
				var ang: float = float(s_i) * (TAU / 8.0)
				var dv: Vector2 = Vector2.from_angle(ang)
				draw_line(dv * (ring_r * 0.45), dv * (ring_r * 1.18), Color(_secondary_col.r, _secondary_col.g, _secondary_col.b, 0.82 * inv_u * alpha_scale), 3.2, true)
		EffectStyle.GOLD_SHOWER:
			# 旋转下落的金色硬币与星芒
			for i: int in range(_particle_angles.size()):
				var x_off: float = cos(_particle_angles[i] * 1.7) * (_particle_radii[i] * 1.15)
				var y_drop: float = -168.0 + fmod(_elapsed * 140.0 + float(i) * 29.0, 185.0)
				var ca: float = inv_u * alpha_scale
				var coin_w: float = maxf(2.0, absf(cos(_elapsed * 10.0 + float(i))) * 6.5)
				draw_set_transform(Vector2(x_off, y_drop), 0.0, Vector2(coin_w / 6.5, 1.0))
				draw_circle(Vector2.ZERO, 6.2, Color(2.45, 1.95, 0.28, 0.92 * ca))
				draw_circle(Vector2.ZERO, 2.8, Color(2.55, 2.45, 1.75, 0.90 * ca))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_:
			# FLAME_AURA / MANGA_BURST / CLONE_ECHO：上升主题火星/星尘粒子
			for i: int in range(_particle_angles.size()):
				var ang: float = _particle_angles[i] + _elapsed * 2.0
				var rad: float = _particle_radii[i] * (0.75 + 0.35 * u)
				var rise: float = fmod(_elapsed * 76.0 + float(i) * 19.0, 138.0)
				var sp_pos: Vector2 = Vector2(cos(ang) * rad, -8.0 - rise)
				var sp_a: float = clampf(1.0 - rise / 138.0, 0.0, 1.0) * inv_u * alpha_scale
				var col: Color = _primary_col if (i & 1) == 0 else _secondary_col
				draw_circle(sp_pos, 3.4 + 1.8 * sp_a, Color(col.r, col.g, col.b, 0.90 * sp_a))

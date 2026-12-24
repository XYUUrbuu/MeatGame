class_name CyberUITheme
extends RefCounted
## 商业级赛博动漫街机 UI 样式工厂（ZZZ + Persona 5 + Hades 粗墨边 + 硬阴影 + 霓虹角标统一语言）。
##
## 提供：
## - 动态背景 ShaderMaterial 加载工厂（cyber_menu_bg.gdshader）；
## - 主 CTA 立体按钮（粗黑墨边 + 6px 硬投影 + 悬停微右滑/缩放 Tween + 音效反馈）；
## - 次级左霓虹竖条玻璃卡片按钮；
## - 选中/未选/锁定三态卡片、分段高亮胶囊开关、统一模态框面板；
## - 自定义绘制工具（霓虹角标括号 ┌ ┐ └ ┘、半调漫画网点）。

enum CardState {
	UNSELECTED = 0,
	SELECTED = 1,
	LOCKED = 2,
}

const MENU_BG_SHADER_PATH: String = "res://assets/shaders/cyber_menu_bg.gdshader"

const MAGENTA_PRIMARY: Color = Color(0.92, 0.12, 0.52, 1.0)
const ORANGE_ACCENT: Color = Color(1.0, 0.46, 0.14, 1.0)
const CYAN_NEON: Color = Color(0.20, 0.92, 1.0, 1.0)
const GOLD_NEON: Color = Color(1.0, 0.86, 0.18, 1.0)
const VIOLET_NEON: Color = Color(0.68, 0.34, 1.0, 1.0)
const CORAL_NEON: Color = Color(1.0, 0.28, 0.44, 1.0)
const EMERALD_NEON: Color = Color(0.22, 0.98, 0.60, 1.0)
const INK_BLACK: Color = Color(0.03, 0.02, 0.06, 1.0)
const HARD_SHADOW: Color = Color(0.02, 0.01, 0.05, 0.92)

const _META_HOVER_WIRED: StringName = &"cyber_hover_wired"
const _META_TWEEN_REF: StringName = &"cyber_hover_tween"

static var _menu_bg_shader_cache: Shader = null

## 创建全屏赛博动态背景 ShaderMaterial（自动缓存 shader 资源，容错返回）。
static func create_menu_bg_material(
	accent_cyan_col: Color = CYAN_NEON,
	accent_magenta_col: Color = MAGENTA_PRIMARY,
	scroll_speed: float = 0.68
) -> ShaderMaterial:
	if _menu_bg_shader_cache == null and ResourceLoader.exists(MENU_BG_SHADER_PATH):
		var res: Resource = ResourceLoader.load(MENU_BG_SHADER_PATH)
		if res is Shader:
			_menu_bg_shader_cache = res as Shader
	if _menu_bg_shader_cache == null:
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _menu_bg_shader_cache
	mat.set_shader_parameter(&"accent_cyan", accent_cyan_col)
	mat.set_shader_parameter(&"accent_magenta", accent_magenta_col)
	mat.set_shader_parameter(&"scroll_speed", scroll_speed)
	return mat

## 主 CTA 按钮：高饱和填充 + 3px 粗墨边 + 右下 6px 街机硬投影 + 悬停微放大提亮。
static func apply_primary_button(
	btn: Button,
	fill_accent: Color = MAGENTA_PRIMARY,
	highlight_border: Color = GOLD_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = fill_accent
	normal.border_color = INK_BLACK
	normal.border_width_left = 3
	normal.border_width_top = 3
	normal.border_width_right = 3
	normal.border_width_bottom = 6
	normal.corner_radius_top_left = 4
	normal.corner_radius_top_right = 14
	normal.corner_radius_bottom_right = 4
	normal.corner_radius_bottom_left = 14
	normal.content_margin_left = 24.0
	normal.content_margin_right = 24.0
	normal.content_margin_top = 12.0
	normal.content_margin_bottom = 14.0
	normal.shadow_color = Color(highlight_border.r, highlight_border.g, highlight_border.b, 0.85)
	normal.shadow_size = 0
	normal.shadow_offset = Vector2(6.0, 6.0)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill_accent.lightened(0.14)
	hover.border_color = highlight_border
	hover.shadow_color = Color(CYAN_NEON.r, CYAN_NEON.g, CYAN_NEON.b, 0.92) if highlight_border == GOLD_NEON else Color(GOLD_NEON.r, GOLD_NEON.g, GOLD_NEON.b, 0.92)
	hover.shadow_offset = Vector2(8.0, 7.0)

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill_accent.darkened(0.16)
	pressed.border_width_bottom = 3
	pressed.content_margin_top = 15.0
	pressed.content_margin_bottom = 11.0
	pressed.shadow_offset = Vector2(2.0, 2.0)

	var disabled: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.18, 0.16, 0.24, 0.78)
	disabled.border_color = Color(0.36, 0.36, 0.46, 0.68)
	disabled.shadow_color = Color(0.02, 0.02, 0.04, 0.55)
	disabled.shadow_offset = Vector2(3.0, 3.0)

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", disabled)
	btn.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color(1.0, 0.99, 0.88, 1.0))
	btn.add_theme_color_override(&"font_pressed_color", GOLD_NEON)
	btn.add_theme_color_override(&"font_disabled_color", Color(0.62, 0.64, 0.72, 0.84))
	btn.add_theme_color_override(&"font_outline_color", INK_BLACK)
	btn.add_theme_constant_override(&"outline_size", 6)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_hover_scale_tween(btn, 1.03)

## 次级功能按钮：深靛玻璃底 + 左侧 6px 霓虹色条 + 3px 粗墨边 + 右下硬投影。
static func apply_secondary_button(
	btn: Button,
	accent: Color = CYAN_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.07, 0.08, 0.17, 0.95)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.90)
	normal.border_width_left = 6
	normal.border_width_top = 2
	normal.border_width_right = 2
	normal.border_width_bottom = 3
	normal.corner_radius_top_left = 3
	normal.corner_radius_top_right = 10
	normal.corner_radius_bottom_right = 3
	normal.corner_radius_bottom_left = 10
	normal.content_margin_left = 18.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	normal.shadow_color = HARD_SHADOW
	normal.shadow_size = 0
	normal.shadow_offset = Vector2(5.0, 5.0)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(
		lerpf(0.11, accent.r, 0.14),
		lerpf(0.13, accent.g, 0.14),
		lerpf(0.24, accent.b, 0.14),
		0.98
	)
	hover.border_color = accent.lightened(0.18)
	hover.border_width_top = 3
	hover.border_width_right = 3
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.56)
	hover.shadow_offset = Vector2(6.0, 6.0)

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.05, 0.06, 0.13, 0.98)
	pressed.border_width_left = 8
	pressed.shadow_offset = Vector2(2.0, 2.0)

	var disabled: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.06, 0.07, 0.12, 0.72)
	disabled.border_color = Color(0.34, 0.38, 0.48, 0.52)
	disabled.shadow_offset = Vector2(2.0, 2.0)

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", disabled)
	btn.add_theme_color_override(&"font_color", Color(0.94, 0.97, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_pressed_color", accent.lightened(0.24))
	btn.add_theme_color_override(&"font_disabled_color", Color(0.54, 0.58, 0.68, 0.80))
	btn.add_theme_color_override(&"font_outline_color", INK_BLACK)
	btn.add_theme_constant_override(&"outline_size", 4)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_hover_scale_tween(btn, 1.022)

## 分段开关 / 胶囊页签按钮：选中态高饱和高亮 + 硬投影，未选中态深蓝低饱和。
static func apply_segment_button(
	btn: Button,
	selected: bool,
	accent: Color = CYAN_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.corner_radius_top_left = 6
	normal.corner_radius_top_right = 18
	normal.corner_radius_bottom_right = 6
	normal.corner_radius_bottom_left = 18
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 9.0
	normal.content_margin_bottom = 9.0
	if selected:
		normal.bg_color = Color(accent.r * 0.36, accent.g * 0.36, accent.b * 0.36, 0.98)
		normal.border_color = accent
		normal.set_border_width_all(3)
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.55)
		normal.shadow_size = 0
		normal.shadow_offset = Vector2(4.0, 4.0)
	else:
		normal.bg_color = Color(0.06, 0.08, 0.15, 0.90)
		normal.border_color = Color(0.32, 0.40, 0.56, 0.68)
		normal.set_border_width_all(2)
		normal.shadow_color = HARD_SHADOW
		normal.shadow_size = 0
		normal.shadow_offset = Vector2(3.0, 3.0)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.12)
	hover.border_color = accent

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", hover)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", normal)
	var text_col: Color = Color.WHITE if selected else Color(0.76, 0.84, 0.96, 0.92)
	btn.add_theme_color_override(&"font_color", text_col)
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_disabled_color", Color.WHITE if selected else Color(0.56, 0.62, 0.72, 0.78))
	btn.add_theme_color_override(&"font_outline_color", INK_BLACK)
	btn.add_theme_constant_override(&"outline_size", 3)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## 三态卡片容器样式工厂（SELECTED 粗霓虹框+硬投影 / UNSELECTED 深靛墨框 / LOCKED 暗灰半透明）。
static func apply_card_style(
	panel: PanelContainer,
	state: CardState,
	accent: Color = CYAN_NEON,
	corner_radius: int = 12
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.corner_radius_top_left = maxi(corner_radius - 6, 3)
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_right = maxi(corner_radius - 6, 3)
	sb.corner_radius_bottom_left = corner_radius
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	match state:
		CardState.SELECTED:
			sb.bg_color = Color(
				lerpf(0.08, accent.r, 0.16),
				lerpf(0.09, accent.g, 0.16),
				lerpf(0.18, accent.b, 0.16),
				0.98
			)
			sb.border_color = accent
			sb.set_border_width_all(3)
			sb.border_width_bottom = 5
			sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.62)
			sb.shadow_size = 0
			sb.shadow_offset = Vector2(6.0, 6.0)
		CardState.LOCKED:
			sb.bg_color = Color(0.05, 0.06, 0.10, 0.88)
			sb.border_color = Color(0.32, 0.35, 0.44, 0.68)
			sb.set_border_width_all(2)
			sb.shadow_color = HARD_SHADOW
			sb.shadow_size = 0
			sb.shadow_offset = Vector2(4.0, 4.0)
		_:
			sb.bg_color = Color(0.07, 0.09, 0.17, 0.94)
			sb.border_color = Color(accent.r, accent.g, accent.b, 0.56)
			sb.set_border_width_all(2)
			sb.border_width_bottom = 4
			sb.shadow_color = HARD_SHADOW
			sb.shadow_size = 0
			sb.shadow_offset = Vector2(5.0, 5.0)
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

## 统一模态框外壳（粗霓虹墨边 + 8px 硬阴影，供商店 / 图鉴 / 暂停 / 结算共用）。
static func apply_modal_panel(
	panel: PanelContainer,
	border_accent: Color = CYAN_NEON
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.062, 0.125, 0.97)
	sb.border_color = border_accent
	sb.border_width_left = 4
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 6
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_right = 6
	sb.corner_radius_bottom_left = 18
	sb.content_margin_left = 30.0
	sb.content_margin_top = 24.0
	sb.content_margin_right = 30.0
	sb.content_margin_bottom = 24.0
	sb.shadow_color = Color(border_accent.r * 0.55, border_accent.g * 0.55, border_accent.b * 0.55, 0.65)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(8.0, 8.0)
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

## 悬浮胶囊徽章（金币余额、生涯摘要、潮牌标签等，带粗墨边硬阴影）。
static func apply_pill_badge(
	panel: PanelContainer,
	bg_col: Color,
	border_col: Color,
	corner_radius: int = 14
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.corner_radius_top_left = maxi(corner_radius - 6, 3)
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_right = maxi(corner_radius - 6, 3)
	sb.corner_radius_bottom_left = corner_radius
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	sb.shadow_color = HARD_SHADOW
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(4.0, 4.0)
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

## 暗夜玻璃态斜切面板（深邃暗夜半透明底 + 高亮霓虹斜切边框 + 轻微外发光，统一消除灰框感）。
static func apply_glass_panel(
	panel: Control,
	accent: Color = CYAN_NEON,
	corner_radius: int = 12
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.056, 0.118, 0.88)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.92)
	sb.border_width_left = 3
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 4
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_right = 4
	sb.corner_radius_bottom_left = corner_radius
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.42)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 4.0)
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

## 绘制流光斜向扫光条（供选中态卡片、主按钮、进化槽与标题栏复用）。
static func draw_neon_sheen(
	canvas: CanvasItem,
	rect: Rect2,
	phase: float,
	color: Color = Color(1.0, 0.98, 0.92, 0.22),
	period: float = 2.4
) -> void:
	if canvas == null or rect.size.x <= 8.0 or rect.size.y <= 4.0:
		return
	var cycle: float = fmod(maxf(phase, 0.0), maxf(period, 0.4))
	var active_span: float = period * 0.36
	if cycle > active_span:
		return
	var u: float = cycle / active_span
	var sweep_w: float = clampf(rect.size.x * 0.16, 22.0, 64.0)
	var cx: float = lerpf(rect.position.x - sweep_w, rect.end.x + sweep_w * 1.4, u)
	var skew: float = minf(rect.size.y * 0.34, 48.0)
	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(cx - sweep_w * 0.5, rect.position.y),
		Vector2(cx + sweep_w * 0.5, rect.position.y),
		Vector2(cx + sweep_w * 0.5 - skew, rect.end.y),
		Vector2(cx - sweep_w * 0.5 - skew, rect.end.y),
	])
	canvas.draw_colored_polygon(poly, color)

## 在任意 Control 画布上绘制赛博四角角标括号（┌ ┐ └ ┘）。
static func draw_corner_brackets(
	canvas: CanvasItem,
	rect: Rect2,
	color: Color,
	leg_len: float = 12.0,
	line_w: float = 2.4
) -> void:
	if canvas == null or rect.size.x <= 4.0 or rect.size.y <= 4.0:
		return
	var l: float = minf(leg_len, minf(rect.size.x, rect.size.y) * 0.35)
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	canvas.draw_line(Vector2(x0, y0 + l), Vector2(x0, y0), color, line_w, true)
	canvas.draw_line(Vector2(x0, y0), Vector2(x0 + l, y0), color, line_w, true)
	canvas.draw_line(Vector2(x1 - l, y0), Vector2(x1, y0), color, line_w, true)
	canvas.draw_line(Vector2(x1, y0), Vector2(x1, y0 + l), color, line_w, true)
	canvas.draw_line(Vector2(x0, y1 - l), Vector2(x0, y1), color, line_w, true)
	canvas.draw_line(Vector2(x0, y1), Vector2(x0 + l, y1), color, line_w, true)
	canvas.draw_line(Vector2(x1 - l, y1), Vector2(x1, y1), color, line_w, true)
	canvas.draw_line(Vector2(x1, y1 - l), Vector2(x1, y1), color, line_w, true)

static func _attach_hover_scale_tween(btn: Button, hover_scale: float) -> void:
	if btn.has_meta(_META_HOVER_WIRED):
		return
	btn.set_meta(_META_HOVER_WIRED, true)
	btn.pivot_offset = btn.size * 0.5
	btn.resized.connect(func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5
	)
	btn.mouse_entered.connect(func() -> void:
		if is_instance_valid(btn) and not btn.disabled and btn.is_inside_tree():
			_tween_button_scale(btn, Vector2(hover_scale, hover_scale))
	)
	btn.mouse_exited.connect(func() -> void:
		if is_instance_valid(btn) and btn.is_inside_tree():
			_tween_button_scale(btn, Vector2.ONE)
	)

static func _tween_button_scale(btn: Button, target: Vector2) -> void:
	if btn.has_meta(_META_TWEEN_REF):
		var old_tw: Variant = btn.get_meta(_META_TWEEN_REF)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw: Tween = btn.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, ^"scale", target, 0.13)
	btn.set_meta(_META_TWEEN_REF, tw)

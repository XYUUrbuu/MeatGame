class_name CyberUITheme
extends RefCounted
## 统一高对比度赛博动漫风 UI 样式工厂（彻底淘汰 Godot 默认灰按钮）。
##
## 提供主 CTA 街机立体按钮（含悬停提亮与 Tween 微缩放）、次级左霓虹竖条玻璃按钮、
## 选中/未选/锁定三态卡片、分段高亮胶囊开关及统一霓虹边框弹窗样式。

enum CardState {
	UNSELECTED = 0,
	SELECTED = 1,
	LOCKED = 2,
}

const MAGENTA_PRIMARY: Color = Color(0.86, 0.14, 0.54, 1.0)
const CYAN_NEON: Color = Color(0.24, 0.92, 1.0, 1.0)
const GOLD_NEON: Color = Color(1.0, 0.84, 0.24, 1.0)
const VIOLET_NEON: Color = Color(0.68, 0.36, 1.0, 1.0)
const CORAL_NEON: Color = Color(1.0, 0.30, 0.46, 1.0)
const EMERALD_NEON: Color = Color(0.24, 0.96, 0.62, 1.0)

const _META_HOVER_WIRED: StringName = &"cyber_hover_wired"
const _META_TWEEN_REF: StringName = &"cyber_hover_tween"

## 主 CTA 按钮：品红/电光粉紫填充 + 底部 5px 暗色街机立体底边 + 亮青/亮黄高光边框 + 悬停提亮微缩放。
static func apply_primary_button(
	btn: Button,
	fill_accent: Color = MAGENTA_PRIMARY,
	highlight_border: Color = CYAN_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = fill_accent
	normal.border_color = highlight_border
	normal.border_width_left = 2
	normal.border_width_top = 2
	normal.border_width_right = 2
	normal.border_width_bottom = 5
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 22.0
	normal.content_margin_right = 22.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 12.0
	normal.shadow_color = Color(fill_accent.r, fill_accent.g, fill_accent.b, 0.45)
	normal.shadow_size = 10
	normal.shadow_offset = Vector2(0.0, 4.0)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill_accent.lightened(0.16)
	hover.border_color = GOLD_NEON if highlight_border == CYAN_NEON else Color.WHITE
	hover.shadow_color = Color(highlight_border.r, highlight_border.g, highlight_border.b, 0.58)
	hover.shadow_size = 14

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill_accent.darkened(0.18)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 13.0
	pressed.content_margin_bottom = 9.0
	pressed.shadow_size = 4
	pressed.shadow_offset = Vector2(0.0, 1.0)

	var disabled: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.20, 0.16, 0.24, 0.72)
	disabled.border_color = Color(0.42, 0.38, 0.50, 0.55)
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", disabled)
	btn.add_theme_color_override(&"font_color", Color(0.99, 0.99, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_pressed_color", Color(1.0, 0.95, 0.80, 1.0))
	btn.add_theme_color_override(&"font_disabled_color", Color(0.62, 0.62, 0.70, 0.82))
	btn.add_theme_color_override(&"font_outline_color", Color(0.06, 0.02, 0.09, 1.0))
	btn.add_theme_constant_override(&"outline_size", 5)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_hover_scale_tween(btn, 1.03)

## 次级功能按钮：深靛半透明玻璃底 + 左侧 5px 霓虹色条（青/金/紫区分功能）+ 细腻亮边。
static func apply_secondary_button(
	btn: Button,
	accent: Color = CYAN_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.19, 0.92)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.86)
	normal.border_width_left = 5
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 2
	normal.set_corner_radius_all(9)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.13, 0.16, 0.29, 0.98)
	hover.border_color = accent.lightened(0.14)
	hover.border_width_top = 2
	hover.border_width_right = 2
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.40)
	hover.shadow_size = 8

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.06, 0.08, 0.16, 0.98)
	pressed.border_width_left = 7
	pressed.shadow_size = 2

	var disabled: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.07, 0.08, 0.13, 0.68)
	disabled.border_color = Color(0.36, 0.40, 0.50, 0.45)

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", disabled)
	btn.add_theme_color_override(&"font_color", Color(0.90, 0.95, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_pressed_color", accent.lightened(0.20))
	btn.add_theme_color_override(&"font_disabled_color", Color(0.54, 0.58, 0.68, 0.78))
	btn.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.08, 1.0))
	btn.add_theme_constant_override(&"outline_size", 3)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_hover_scale_tween(btn, 1.018)

## 分段开关 / 胶囊页签按钮：选中态高饱和霓虹高亮，未选中态深蓝玻璃低饱和。
static func apply_segment_button(
	btn: Button,
	selected: bool,
	accent: Color = CYAN_NEON
) -> void:
	if btn == null:
		return
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.set_corner_radius_all(20)
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	if selected:
		normal.bg_color = Color(accent.r * 0.34, accent.g * 0.34, accent.b * 0.34, 0.96)
		normal.border_color = accent
		normal.set_border_width_all(3)
		normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.45)
		normal.shadow_size = 8
	else:
		normal.bg_color = Color(0.07, 0.09, 0.16, 0.88)
		normal.border_color = Color(0.34, 0.42, 0.58, 0.62)
		normal.set_border_width_all(2)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.10)
	hover.border_color = accent

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", hover)
	btn.add_theme_stylebox_override(&"focus", hover)
	btn.add_theme_stylebox_override(&"disabled", normal)
	var text_col: Color = Color.WHITE if selected else Color(0.74, 0.82, 0.94, 0.90)
	btn.add_theme_color_override(&"font_color", text_col)
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_disabled_color", Color.WHITE if selected else Color(0.54, 0.60, 0.70, 0.75))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## 三态卡片容器样式工厂（SELECTED 霓虹外框+微光 / UNSELECTED 深蓝低饱和 / LOCKED 暗灰半透明）。
static func apply_card_style(
	panel: PanelContainer,
	state: CardState,
	accent: Color = CYAN_NEON,
	corner_radius: int = 14
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	match state:
		CardState.SELECTED:
			sb.bg_color = Color(
				lerpf(0.09, accent.r, 0.14),
				lerpf(0.11, accent.g, 0.14),
				lerpf(0.20, accent.b, 0.14),
				0.98
			)
			sb.border_color = accent
			sb.set_border_width_all(3)
			sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.44)
			sb.shadow_size = 12
		CardState.LOCKED:
			sb.bg_color = Color(0.06, 0.07, 0.11, 0.86)
			sb.border_color = Color(0.36, 0.39, 0.48, 0.62)
			sb.set_border_width_all(2)
		_:
			sb.bg_color = Color(0.08, 0.10, 0.18, 0.92)
			sb.border_color = Color(accent.r, accent.g, accent.b, 0.50)
			sb.set_border_width_all(2)
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

## 悬浮胶囊徽章（金币余额、生涯摘要、标签徽章等）。
static func apply_pill_badge(
	panel: PanelContainer,
	bg_col: Color,
	border_col: Color,
	corner_radius: int = 16
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	sb.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.24)
	sb.shadow_size = 6
	if panel != null:
		panel.add_theme_stylebox_override(&"panel", sb)
	return sb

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
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, ^"scale", target, 0.11)
	btn.set_meta(_META_TWEEN_REF, tw)

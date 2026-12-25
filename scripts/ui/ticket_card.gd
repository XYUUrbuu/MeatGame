class_name TicketCard
extends Control
## 自定义绘制的街机票据风 4 选 1 梗卡组件（复刻预览图凹角 + 双侧半圆缺口 + 霓虹外发光质感）。
##
## 布局自上而下 5 段：
## 1. 顶部胶囊徽章（Lv.X / Lv.1 → Lv.2 / ×N）；
## 2. 上部圆角梗图画框（优先 card_art / res://assets/art/cards/<id>.png / icon / PlaceholderArt）；
## 3. 深色横幅标题栏；
## 4. RichTextLabel BBCode 效果描述区（绿字增益 / 红字代价）；
## 5. 双侧半圆票据缺口下方的“质变效果”区 + 最底部居中暗色分类标签（武器 / 遗物 / 强化）。

## 卡片逻辑基准尺寸（适配 1920×1080 横排 4 张留白居中）。
const CARD_WIDTH: float = 304.0
const CARD_HEIGHT: float = 612.0
const KEYCAP_SIZE: Vector2 = Vector2(44.0, 44.0)
const KEYCAP_GAP_Y: float = 16.0
const CORNER_NOTCH_RADIUS: float = 22.0
const SIDE_NOTCH_RADIUS: float = 12.0
const SIDE_NOTCH_RATIO_Y: float = 0.725
const FOOTER_TAB_WIDTH: float = 126.0
const FOOTER_TAB_HEIGHT: float = 30.0
const HOVER_LIFT_PX: float = 10.0
const HOVER_SCALE: float = 1.04

const _ARC_SEGMENTS: int = 8

## 鼠标移入或获得焦点时发出。
signal hovered(card_index: int)
## 点击确认选择该卡片时发出。
signal pressed(card_index: int)

## 当前槽位序号（0–3，对应快捷键 [1]–[4]）。
var slot_index: int = 0
## 当前绑定的候选卡数据。
var card_data: LevelUpManager.DraftCard = null
## 当前是否处于悬停/键盘选中高亮态。
var is_selected: bool = false
## 当前是否已被玩家锁定（锁定后下次刷新/升级必出）。
var is_locked: bool = false

var _keycap_label: Label = null
var _badge_panel: PanelContainer = null
var _badge_label: Label = null
var _lock_badge: Label = null
var _art_frame: PanelContainer = null
var _art_rect: TextureRect = null
var _title_label: Label = null
var _desc_label: RichTextLabel = null
var _evo_label: Label = null
var _category_label: Label = null

var _hover_blend: float = 0.0
var _sheen_phase: float = 0.0
var _intro_offset_y: float = 0.0
var _intro_scale: float = 1.0
var _intro_alpha: float = 1.0
var _intro_delay: float = 0.0
var _intro_elapsed: float = 0.0
var _intro_duration: float = 0.28
var _intro_active: bool = false

var _fill_top: Color = Color(0.35, 0.38, 0.42, 1.0)
var _fill_bottom: Color = Color(0.24, 0.26, 0.30, 1.0)
var _banner_color: Color = Color(0.22, 0.24, 0.28, 0.96)
var _glow_color: Color = Color(0.76, 0.82, 0.88, 1.0)
var _rim_color: Color = Color(0.56, 0.62, 0.68, 0.85)
var _use_hex_pattern: bool = false

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	custom_minimum_size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	pivot_offset = Vector2(CARD_WIDTH * 0.5, CARD_HEIGHT * 0.5)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false

func _ready() -> void:
	_build_children()
	mouse_entered.connect(_on_mouse_entered)
	gui_input.connect(_on_gui_input)
	if card_data != null:
		_refresh_visuals()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	dt = clampf(dt, 0.0, 0.05)

	if _intro_active:
		if _intro_delay > 0.0:
			_intro_delay = maxf(_intro_delay - dt, 0.0)
		else:
			_intro_elapsed = minf(_intro_elapsed + dt, _intro_duration)
			var p: float = clampf(_intro_elapsed / maxf(_intro_duration, 0.01), 0.0, 1.0)
			var back_out: float = _ease_out_back(p)
			_intro_offset_y = lerpf(48.0, 0.0, back_out)
			_intro_scale = lerpf(0.88, 1.0, back_out)
			_intro_alpha = clampf(p * 1.45, 0.0, 1.0)
			if p >= 1.0:
				_intro_active = false
				_intro_offset_y = 0.0
				_intro_scale = 1.0
				_intro_alpha = 1.0

	var target_blend: float = 1.0 if is_selected else 0.0
	var prev_blend: float = _hover_blend
	_hover_blend = lerpf(_hover_blend, target_blend, clampf(1.0 - exp(-18.0 * dt), 0.0, 1.0))
	if is_selected or (card_data != null and card_data.rarity >= 3):
		_sheen_phase += dt
		queue_redraw()

	var lift_y: float = -HOVER_LIFT_PX * _hover_blend
	var final_scale: float = _intro_scale * lerpf(1.0, HOVER_SCALE, _hover_blend)
	position = Vector2(0.0, _intro_offset_y + lift_y)
	scale = Vector2(final_scale, final_scale)
	modulate = Color(1.0, 1.0, 1.0, _intro_alpha)
	if absf(prev_blend - _hover_blend) > 0.002:
		queue_redraw()

## 绑定候选卡数据与槽位号（0..3）并刷新票据配色与 5 段内容。
func set_card(p_index: int, p_data: LevelUpManager.DraftCard) -> void:
	slot_index = p_index
	card_data = p_data
	if is_node_ready():
		_refresh_visuals()

## 设置当前卡片是否处于锁定态并刷新右上角金色锁标。
func set_locked(locked: bool) -> void:
	is_locked = locked
	if _lock_badge != null:
		_lock_badge.visible = locked
	queue_redraw()

## 设置当前卡片是否处于悬停/键盘聚焦高亮态。
func set_selected(selected: bool) -> void:
	if is_selected == selected:
		return
	is_selected = selected
	z_index = 10 if selected else 1
	queue_redraw()

## 启动错峰弹性入场动画（在 SceneTree 暂停状态下正常播放）。
func play_entrance(delay_sec: float) -> void:
	_intro_delay = maxf(delay_sec, 0.0)
	_intro_elapsed = 0.0
	_intro_offset_y = 48.0
	_intro_scale = 0.88
	_intro_alpha = 0.0
	_intro_active = true
	position = Vector2(0.0, _intro_offset_y)
	scale = Vector2(_intro_scale, _intro_scale)
	modulate = Color(1.0, 1.0, 1.0, 0.0)

## 返回顶部胶囊显示文本（便于测试断言）。
func get_badge_text() -> String:
	return _badge_label.text if _badge_label != null else ""

## 返回标题栏显示文本（便于测试断言）。
func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""

func _on_mouse_entered() -> void:
	hovered.emit(slot_index)

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pressed.emit(slot_index)
			accept_event()

func _build_children() -> void:
	# 卡片正上方悬浮小方形快捷键徽章 [1]-[4]
	_keycap_label = Label.new()
	_keycap_label.name = "KeycapLabel"
	_keycap_label.position = Vector2((CARD_WIDTH - KEYCAP_SIZE.x) * 0.5, -(KEYCAP_SIZE.y + KEYCAP_GAP_Y))
	_keycap_label.size = KEYCAP_SIZE
	_keycap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keycap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_keycap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keycap_label.add_theme_font_size_override(&"font_size", 20)
	_keycap_label.add_theme_color_override(&"font_color", Color(0.10, 0.12, 0.16, 1.0))
	add_child(_keycap_label)

	# 1. 顶部居中胶囊徽章（Lv.X / ×N）
	_badge_panel = PanelContainer.new()
	_badge_panel.name = "BadgePanel"
	_badge_panel.position = Vector2(74.0, 12.0)
	_badge_panel.size = Vector2(CARD_WIDTH - 148.0, 28.0)
	_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style: StyleBoxFlat = StyleBoxFlat.new()
	badge_style.bg_color = Color(0.10, 0.12, 0.16, 0.96)
	badge_style.border_color = Color(0.84, 0.90, 0.96, 0.85)
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(13)
	badge_style.content_margin_left = 10.0
	badge_style.content_margin_right = 10.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	_badge_panel.add_theme_stylebox_override(&"panel", badge_style)
	add_child(_badge_panel)

	_badge_label = Label.new()
	_badge_label.name = "BadgeLabel"
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label.add_theme_font_size_override(&"font_size", 15)
	_badge_label.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 1.0))
	_badge_panel.add_child(_badge_label)

	# 2. 上部圆角梗图插画画框
	_art_frame = PanelContainer.new()
	_art_frame.name = "ArtFrame"
	_art_frame.position = Vector2(24.0, 48.0)
	_art_frame.size = Vector2(CARD_WIDTH - 48.0, 134.0)
	_art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_style: StyleBoxFlat = StyleBoxFlat.new()
	art_style.bg_color = Color(0.08, 0.10, 0.14, 1.0)
	art_style.set_corner_radius_all(10)
	_art_frame.add_theme_stylebox_override(&"panel", art_style)
	add_child(_art_frame)

	_art_rect = TextureRect.new()
	_art_rect.name = "ArtTexture"
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_frame.add_child(_art_rect)

	# 3. 深色横幅标题栏文本
	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.position = Vector2(14.0, 192.0)
	_title_label.size = Vector2(CARD_WIDTH - 28.0, 56.0)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_font_size_override(&"font_size", 24)
	_title_label.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
	_title_label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.08, 1.0))
	_title_label.add_theme_constant_override(&"outline_size", 6)
	add_child(_title_label)

	# 4. RichTextLabel BBCode 效果描述区（留足纵向余量并自适应字号，杜绝长描述底部裁切）
	_desc_label = RichTextLabel.new()
	_desc_label.name = "DescriptionLabel"
	_desc_label.position = Vector2(20.0, 258.0)
	_desc_label.size = Vector2(CARD_WIDTH - 40.0, 178.0)
	_desc_label.bbcode_enabled = true
	_desc_label.scroll_active = false
	_desc_label.fit_content = false
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_label.add_theme_font_size_override(&"normal_font_size", 15)
	_desc_label.add_theme_color_override(&"default_color", Color(0.96, 0.98, 1.0, 1.0))
	_desc_label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.09, 1.0))
	_desc_label.add_theme_constant_override(&"outline_size", 4)
	_desc_label.add_theme_constant_override(&"line_separation", 3)
	add_child(_desc_label)

	# 5. 双侧票据半圆缺口下方的“质变效果”区
	var notch_y: float = CARD_HEIGHT * SIDE_NOTCH_RATIO_Y
	_evo_label = Label.new()
	_evo_label.name = "EvolutionLabel"
	_evo_label.position = Vector2(22.0, notch_y + 20.0)
	_evo_label.size = Vector2(CARD_WIDTH - 44.0, 114.0)
	_evo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_evo_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_evo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_evo_label.add_theme_font_size_override(&"font_size", 15)
	_evo_label.add_theme_color_override(&"font_color", Color(0.92, 0.96, 1.0, 0.96))
	_evo_label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.08, 1.0))
	_evo_label.add_theme_constant_override(&"outline_size", 4)
	add_child(_evo_label)

	# 最底部居中暗色分类标签（武器 / 遗物 / 强化）
	_category_label = Label.new()
	_category_label.name = "CategoryLabel"
	_category_label.position = Vector2((CARD_WIDTH - FOOTER_TAB_WIDTH) * 0.5, CARD_HEIGHT - 14.0)
	_category_label.size = Vector2(FOOTER_TAB_WIDTH, FOOTER_TAB_HEIGHT)
	_category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_category_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_category_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_category_label.add_theme_font_size_override(&"font_size", 15)
	_category_label.add_theme_color_override(&"font_color", Color(0.92, 0.95, 1.0, 1.0))
	_category_label.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.05, 1.0))
	_category_label.add_theme_constant_override(&"outline_size", 4)
	add_child(_category_label)

	_lock_badge = Label.new()
	_lock_badge.name = "LockBadge"
	_lock_badge.text = "🔒 已锁定"
	_lock_badge.position = Vector2(CARD_WIDTH - 102.0, 18.0)
	_lock_badge.size = Vector2(88.0, 24.0)
	_lock_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_badge.add_theme_font_size_override(&"font_size", 13)
	_lock_badge.add_theme_color_override(&"font_color", Color(1.0, 0.90, 0.30, 1.0))
	_lock_badge.add_theme_color_override(&"font_outline_color", Color(0.04, 0.04, 0.08, 1.0))
	_lock_badge.add_theme_constant_override(&"outline_size", 4)
	_lock_badge.visible = is_locked
	add_child(_lock_badge)

func _refresh_visuals() -> void:
	if card_data == null:
		return
	_apply_rarity_palette(card_data.rarity)
	_use_hex_pattern = card_data.kind == LevelUpManager.CardKind.BOOST
	_keycap_label.text = str(slot_index + 1)
	_badge_label.text = card_data.badge_text
	_art_rect.texture = card_data.card_art
	_title_label.text = card_data.display_name
	_desc_label.add_theme_font_size_override(&"normal_font_size", 15)
	_desc_label.text = card_data.description_bbcode
	if _desc_label.get_content_height() > int(_desc_label.size.y) - 2:
		_desc_label.add_theme_font_size_override(&"normal_font_size", 14)
	_evo_label.text = "质变效果：%s" % card_data.evolution_preview if not card_data.evolution_preview.is_empty() else ""
	_category_label.text = card_data.category_label
	queue_redraw()

func _apply_rarity_palette(rarity: int) -> void:
	match rarity:
		1: # 稀有青蓝
			_fill_top = Color(0.08, 0.52, 0.72, 1.0)
			_fill_bottom = Color(0.04, 0.31, 0.48, 1.0)
			_banner_color = Color(0.05, 0.42, 0.60, 0.96)
			_glow_color = Color(0.18, 0.82, 1.0, 1.0)
			_rim_color = Color(0.45, 0.92, 1.0, 0.90)
		2: # 史诗紫
			_fill_top = Color(0.47, 0.21, 0.72, 1.0)
			_fill_bottom = Color(0.27, 0.10, 0.46, 1.0)
			_banner_color = Color(0.36, 0.14, 0.58, 0.96)
			_glow_color = Color(0.80, 0.40, 1.0, 1.0)
			_rim_color = Color(0.90, 0.66, 1.0, 0.92)
		3: # 传说金
			_fill_top = Color(0.74, 0.50, 0.11, 1.0)
			_fill_bottom = Color(0.46, 0.27, 0.05, 1.0)
			_banner_color = Color(0.60, 0.37, 0.07, 0.96)
			_glow_color = Color(1.0, 0.82, 0.26, 1.0)
			_rim_color = Color(1.0, 0.92, 0.58, 0.95)
		_: # 普通灰
			_fill_top = Color(0.40, 0.43, 0.47, 1.0)
			_fill_bottom = Color(0.26, 0.28, 0.32, 1.0)
			_banner_color = Color(0.31, 0.34, 0.38, 0.96)
			_glow_color = Color(0.76, 0.82, 0.90, 1.0)
			_rim_color = Color(0.70, 0.75, 0.80, 0.82)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var notch_y: float = h * SIDE_NOTCH_RATIO_Y
	var body_poly: PackedVector2Array = _build_ticket_polygon(w, h, CORNER_NOTCH_RADIUS, SIDE_NOTCH_RADIUS, notch_y, 0.0)
	var closed_poly: PackedVector2Array = _close_polygon(body_poly)

	# 1. 多层柔和稀有度霓虹外发光（悬停/选中时明显放大提亮）
	var base_glow_alpha: float = 0.09 if (card_data != null and card_data.rarity == 0) else 0.18
	var boost_alpha: float = lerpf(base_glow_alpha, 0.34, _hover_blend)
	var halo_widths: Array[float] = [34.0, 22.0, 12.0]
	var halo_scales: Array[float] = [0.28, 0.56, 1.0]
	for i: int in range(halo_widths.size()):
		var hw: float = halo_widths[i] * lerpf(1.0, 1.32, _hover_blend)
		var hc: Color = Color(_glow_color.r, _glow_color.g, _glow_color.b, boost_alpha * halo_scales[i])
		draw_polyline(closed_poly, hc, hw, true)

	# 2. 顶部悬浮快捷键方形键帽 [1]-[4]
	_draw_keycap_badge()

	# 3. 底部暗色凸出分类尾签（武器 / 遗物 / 强化）
	var tab_rect: Rect2 = Rect2((w - FOOTER_TAB_WIDTH) * 0.5, h - 18.0, FOOTER_TAB_WIDTH, FOOTER_TAB_HEIGHT + 4.0)
	var tab_glow: StyleBoxFlat = StyleBoxFlat.new()
	tab_glow.bg_color = Color(0.05, 0.06, 0.09, 0.98)
	tab_glow.border_color = Color(_glow_color.r, _glow_color.g, _glow_color.b, lerpf(0.32, 0.92, _hover_blend))
	tab_glow.set_border_width_all(2)
	tab_glow.corner_radius_bottom_left = 10
	tab_glow.corner_radius_bottom_right = 10
	draw_style_box(tab_glow, tab_rect)

	# 4. 票据主体纵向渐变填充
	var vert_colors: PackedColorArray = PackedColorArray()
	vert_colors.resize(body_poly.size())
	for i: int in range(body_poly.size()):
		var ty: float = clampf(body_poly[i].y / maxf(h, 1.0), 0.0, 1.0)
		var col: Color = _fill_top.lerp(_fill_bottom, ty)
		if _hover_blend > 0.01:
			col = col.lightened(0.09 * _hover_blend)
		vert_colors[i] = col
	draw_polygon(body_poly, vert_colors)

	# 5. 卡片内部淡几何底纹（武器/遗物用斜向菱形点阵，强化卡用六边形网格）
	_draw_interior_pattern(w, h)

	# 6. 深色横幅标题条 + 上下立体暗色分隔线
	var banner_rect: Rect2 = Rect2(6.0, 191.0, w - 12.0, 58.0)
	draw_rect(banner_rect, _banner_color.lightened(0.07 * _hover_blend), true)
	draw_rect(Rect2(6.0, 191.0, w - 12.0, 3.0), Color(1.0, 1.0, 1.0, 0.16), true)
	draw_rect(Rect2(6.0, 188.0, w - 12.0, 4.0), Color(0.07, 0.09, 0.13, 0.94), true)
	draw_rect(Rect2(6.0, 248.0, w - 12.0, 5.0), Color(0.07, 0.09, 0.13, 0.94), true)
	draw_rect(Rect2(6.0, 253.0, w - 12.0, 8.0), Color(0.0, 0.0, 0.0, 0.16), true)

	# 7. 画框外部深色描边轮廓
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	frame_style.border_color = Color(0.07, 0.09, 0.13, 0.96)
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(11)
	draw_style_box(frame_style, Rect2(22.0, 46.0, w - 44.0, 138.0))

	# 8. 双侧半圆票据缺口之间的折痕阴影与虚线撕票线
	var seam_left: float = SIDE_NOTCH_RADIUS + 4.0
	var seam_right: float = w - SIDE_NOTCH_RADIUS - 4.0
	draw_rect(Rect2(seam_left, notch_y - 4.0, seam_right - seam_left, 8.0), Color(0.0, 0.0, 0.0, 0.24), true)
	draw_dashed_line(
		Vector2(seam_left + 4.0, notch_y),
		Vector2(seam_right - 4.0, notch_y),
		Color(1.0, 1.0, 1.0, 0.22),
		2.0,
		9.0,
		true,
		true
	)

	# 9. 外层粗炭黑票据边框 + 稀有度霓虹内亮边
	var inner_poly: PackedVector2Array = _close_polygon(_build_ticket_polygon(w, h, CORNER_NOTCH_RADIUS + 1.5, SIDE_NOTCH_RADIUS + 1.5, notch_y, 4.0))
	draw_polyline(closed_poly, Color(0.05, 0.06, 0.09, 1.0), 7.5, true)
	var rim_alpha: float = lerpf(0.45, 1.0, _hover_blend)
	var rim_draw: Color = Color(_rim_color.r, _rim_color.g, _rim_color.b, rim_alpha)
	draw_polyline(inner_poly, rim_draw, lerpf(1.8, 3.0, _hover_blend), true)
	if is_selected or (card_data != null and card_data.rarity >= 3):
		var sheen_col: Color = Color(1.0, 0.94, 0.62, 0.24) if (card_data != null and card_data.rarity >= 3) else Color(1.0, 1.0, 1.0, 0.16)
		CyberUITheme.draw_neon_sheen(self, Rect2(14.0, 44.0, w - 28.0, 144.0), _sheen_phase, sheen_col, 2.2)

func _draw_keycap_badge() -> void:
	var rect: Rect2 = Rect2((size.x - KEYCAP_SIZE.x) * 0.5, -(KEYCAP_SIZE.y + KEYCAP_GAP_Y), KEYCAP_SIZE.x, KEYCAP_SIZE.y)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.84, 0.87, 0.91, 1.0).lerp(Color(1.0, 0.94, 0.68, 1.0), _hover_blend)
	style.border_color = Color(0.06, 0.08, 0.11, 1.0).lerp(_glow_color, _hover_blend * 0.85)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 5
	style.set_corner_radius_all(6)
	draw_style_box(style, rect)

func _draw_interior_pattern(w: float, h: float) -> void:
	var left_x: float = 16.0
	var right_x: float = w - 16.0
	var top_y: float = 258.0
	var bot_y: float = h - 22.0
	if _use_hex_pattern:
		var line_col: Color = Color(0.0, 0.0, 0.0, 0.13)
		var r: float = 19.0
		var dx: float = r * 1.732
		var dy: float = r * 1.5
		var row: int = 0
		var cy: float = top_y + r
		while cy < bot_y - 6.0:
			var cx: float = left_x + r + (dx * 0.5 if (row % 2) == 1 else 0.0)
			while cx < right_x - r * 0.5:
				var pts: PackedVector2Array = PackedVector2Array()
				for k: int in range(7):
					var ang: float = PI / 6.0 + float(k) * TAU / 6.0
					pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
				draw_polyline(pts, line_col, 1.2, true)
				cx += dx
			cy += dy
			row += 1
	else:
		var dot_col: Color = Color(0.0, 0.0, 0.0, 0.14)
		var step: float = 18.0
		var row: int = 0
		var py: float = top_y + 12.0
		while py < bot_y:
			var px: float = left_x + 10.0 + (step * 0.5 if (row % 2) == 1 else 0.0)
			while px < right_x - 8.0:
				var d: PackedVector2Array = PackedVector2Array([
					Vector2(px, py - 3.6),
					Vector2(px + 3.6, py),
					Vector2(px, py + 3.6),
					Vector2(px - 3.6, py),
				])
				draw_colored_polygon(d, dot_col)
				px += step
			py += step * 0.78
			row += 1

func _build_ticket_polygon(
	w: float,
	h: float,
	corner_r: float,
	side_r: float,
	notch_y: float,
	inset: float
) -> PackedVector2Array:
	var x0: float = inset
	var y0: float = inset
	var x1: float = w - inset
	var y1: float = h - inset
	var cr: float = maxf(corner_r - inset * 0.35, 6.0)
	var sr: float = maxf(side_r - inset * 0.25, 4.0)
	var pts: PackedVector2Array = PackedVector2Array()

	# 顶边 -> 右上内凹角
	pts.append(Vector2(x0 + cr, y0))
	pts.append(Vector2(x1 - cr, y0))
	_append_arc(pts, Vector2(x1, y0), cr, PI, PI * 0.5)
	# 右边上半 -> 右侧半圆票据缺口 -> 右边下半
	pts.append(Vector2(x1, notch_y - sr))
	_append_arc(pts, Vector2(x1, notch_y), sr, -PI * 0.5, -PI * 1.5)
	pts.append(Vector2(x1, y1 - cr))
	# 右下内凹角 -> 底边 -> 左下内凹角
	_append_arc(pts, Vector2(x1, y1), cr, -PI * 0.5, -PI)
	pts.append(Vector2(x0 + cr, y1))
	_append_arc(pts, Vector2(x0, y1), cr, 0.0, -PI * 0.5)
	# 左边下半 -> 左侧半圆票据缺口 -> 左边上半 -> 左上内凹角
	pts.append(Vector2(x0, notch_y + sr))
	_append_arc(pts, Vector2(x0, notch_y), sr, PI * 0.5, -PI * 0.5)
	pts.append(Vector2(x0, y0 + cr))
	_append_arc(pts, Vector2(x0, y0), cr, PI * 0.5, 0.0)
	return pts

func _append_arc(target: PackedVector2Array, center: Vector2, radius: float, start_ang: float, end_ang: float) -> void:
	for i: int in range(_ARC_SEGMENTS + 1):
		var t: float = float(i) / float(_ARC_SEGMENTS)
		var ang: float = lerpf(start_ang, end_ang, t)
		target.append(center + Vector2(cos(ang), sin(ang)) * radius)

func _close_polygon(pts: PackedVector2Array) -> PackedVector2Array:
	var closed: PackedVector2Array = pts.duplicate()
	if not closed.is_empty():
		closed.append(closed[0])
	return closed

func _ease_out_back(t: float) -> float:
	const C1: float = 1.70158
	const C3: float = C1 + 1.0
	return 1.0 + C3 * pow(t - 1.0, 3.0) + C1 * pow(t - 1.0, 2.0)

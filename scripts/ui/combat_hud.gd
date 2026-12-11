class_name CombatHUD
extends CanvasLayer
## 紧凑街机风正式战斗 HUD（对齐预览图 战斗.png 布局，默认显示；F3 调试浮层由验证场独立开关）。
##
## - 左上角：武器（罗马数字 I–V）与遗物/强化（×N）小图标横排 + 方形头像框 + 绿血/黄分段能量/紫经验三连条 + 方形 SPACE 冲刺槽；
## - 右上角：粗体白描边局内计时器 MM:SS + 圆形暂停按钮 II；
## - 左下角：紧凑纵向资源栏（经验存量、翠绿经验球拾取数、金币数）。

const _ROMAN_NUMERALS: Array[String] = ["I", "II", "III", "IV", "V", "VI"]
const _RARITY_BORDERS: Array[Color] = [
	Color(0.76, 0.80, 0.86, 0.92),
	Color(0.24, 0.84, 1.0, 0.96),
	Color(0.82, 0.44, 1.0, 0.98),
	Color(1.0, 0.84, 0.28, 1.0),
]

## 点击右上角圆形暂停按钮时发出。
signal pause_button_pressed()

@onready var item_strip: HBoxContainer = $Root/TopLeft/ItemStrip
@onready var portrait_texture: TextureRect = $Root/TopLeft/MainRow/PortraitBox/PortraitTexture
@onready var portrait_name_label: Label = $Root/TopLeft/MainRow/PortraitBox/NameLabel
@onready var bars_canvas: Control = $Root/TopLeft/MainRow/BarsCanvas
@onready var hp_label: Label = $Root/TopLeft/MainRow/BarsCanvas/HPLabel
@onready var xp_label: Label = $Root/TopLeft/MainRow/BarsCanvas/XPLabel
@onready var dash_charge_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/ChargeLabel
@onready var dash_glyph_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/GlyphLabel
@onready var dash_cd_mask: ColorRect = $Root/TopLeft/MainRow/DashWrap/DashSlot/CooldownMask
@onready var dash_cd_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/CooldownLabel
@onready var timer_label: Label = $Root/TopRight/TimerLabel
@onready var pause_button: Button = $Root/TopRight/PauseButton
@onready var total_exp_label: Label = $Root/BottomLeft/TotalExpLabel
@onready var orb_icon_canvas: Control = $Root/BottomLeft/OrbRow/OrbIcon
@onready var orb_count_label: Label = $Root/BottomLeft/OrbRow/OrbCountLabel
@onready var coin_icon_canvas: Control = $Root/BottomLeft/CoinRow/CoinIcon
@onready var coin_count_label: Label = $Root/BottomLeft/CoinRow/CoinCountLabel

var _player: PlayerController = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null

var _hp_ratio: float = 1.0
var _dash_ratio: float = 1.0
var _dash_segments: int = 1
var _ult_ratio: float = 0.0
var _xp_ratio: float = 0.0
var _weapon_slot_count: int = 0
var _passive_slot_count: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	portrait_texture.texture = PlaceholderArt.get_player_portrait()
	portrait_name_label.text = "林加班"
	bars_canvas.draw.connect(_on_bars_canvas_draw)
	orb_icon_canvas.draw.connect(_on_orb_icon_draw)
	coin_icon_canvas.draw.connect(_on_coin_icon_draw)
	pause_button.pressed.connect(_on_pause_pressed)
	bars_canvas.queue_redraw()
	orb_icon_canvas.queue_redraw()
	coin_icon_canvas.queue_redraw()

func _exit_tree() -> void:
	_unbind_manager()

func _process(_delta: float) -> void:
	refresh_status()

## 绑定主角、单局运行态与 LevelUpManager，并立即同步状态条与左上角构筑图标排。
func bind(p_player: PlayerController, p_run_state: RunState, p_level_up_manager: LevelUpManager) -> void:
	_unbind_manager()
	_player = p_player
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager
	if _level_up_manager != null:
		if not _level_up_manager.build_changed.is_connected(refresh_build_icons):
			_level_up_manager.build_changed.connect(refresh_build_icons)
		if not _level_up_manager.xp_changed.is_connected(_on_xp_changed):
			_level_up_manager.xp_changed.connect(_on_xp_changed)
	refresh_build_icons()
	refresh_status()

## 按 RunState 与 LevelUpManager 重建左上角武器（I–V）与遗物/强化（×N）小图标排。
func refresh_build_icons() -> void:
	if item_strip == null:
		return
	for child: Node in item_strip.get_children():
		child.free()
	_weapon_slot_count = 0
	_passive_slot_count = 0

	if _run_state != null:
		for entry: Dictionary in _run_state.weapons:
			var data_var: Variant = entry.get("data", null)
			if not (data_var is WeaponData):
				continue
			var wpn: WeaponData = data_var as WeaponData
			var lv: int = maxi(int(entry.get("level", 1)), 1)
			var evolved: bool = bool(entry.get("evolved", false))
			var rarity: int = 3 if evolved else (2 if lv >= wpn.max_level else 1)
			var icon_tex: Texture2D = PlaceholderArt.resolve_item_icon(wpn.id, rarity, wpn.icon)
			var badge: String = _to_roman(lv)
			item_strip.add_child(_create_icon_tile(icon_tex, badge, rarity, 36))
			_weapon_slot_count += 1

	if _level_up_manager != null:
		var passives: Array[Dictionary] = _level_up_manager.get_hud_passive_entries()
		for item: Dictionary in passives:
			var icon_tex: Texture2D = item.get("icon", null) as Texture2D
			var stacks: int = int(item.get("stacks", 1))
			var rarity: int = int(item.get("rarity", 0))
			item_strip.add_child(_create_icon_tile(icon_tex, "×%d" % stacks, rarity, 34))
			_passive_slot_count += 1

## 刷新血条、黄分段冲刺/奥义条、经验条、冲刺槽遮罩、右上计时器与左下资源数字。
func refresh_status() -> void:
	if bars_canvas == null:
		return
	if _player != null and is_instance_valid(_player):
		var max_hp: float = maxf(_player.max_hp, 1.0)
		_hp_ratio = clampf(_player.current_hp / max_hp, 0.0, 1.0)
		hp_label.text = "%d/%d" % [int(ceilf(_player.current_hp)), int(roundf(max_hp))]

		_dash_segments = maxi(_player.max_dash_charges, 1)
		var eff_cd: float = maxf(_player.get_effective_dash_cooldown(), 0.01)
		var partial_charge: float = 0.0
		if _player.current_dash_charges < _dash_segments:
			partial_charge = clampf(1.0 - (_player.dash_cooldown_remaining / eff_cd), 0.0, 1.0)
		_dash_ratio = clampf((float(_player.current_dash_charges) + partial_charge) / float(_dash_segments), 0.0, 1.0)

		dash_charge_label.text = str(_player.current_dash_charges)
		if _player.current_dash_charges <= 0:
			var cd_ratio: float = clampf(_player.dash_cooldown_remaining / eff_cd, 0.0, 1.0)
			dash_cd_mask.visible = true
			dash_cd_mask.anchor_top = 1.0 - cd_ratio
			dash_cd_mask.anchor_bottom = 1.0
			dash_cd_label.visible = true
			dash_cd_label.text = "%.1fs" % _player.dash_cooldown_remaining
			dash_glyph_label.modulate = Color(0.58, 0.62, 0.70, 0.85)
		else:
			dash_cd_mask.visible = false
			dash_cd_label.visible = false
			dash_glyph_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _run_state != null:
		_ult_ratio = clampf(_run_state.ult_energy / GrazeSystem.MAX_ULT_ENERGY, 0.0, 1.0)
		var req_xp: int = maxi(LevelUpManager.get_required_xp(_run_state.level), 1)
		_xp_ratio = clampf(float(_run_state.exp) / float(req_xp), 0.0, 1.0)
		xp_label.text = "Lv.%d  %d/%d" % [_run_state.level, _run_state.exp, req_xp]

		var total_sec: int = maxi(int(floorf(_run_state.elapsed_sec)), 0)
		var minutes: int = total_sec / 60
		var seconds: int = total_sec % 60
		timer_label.text = "%02d:%02d" % [minutes, seconds]
		coin_count_label.text = "×%d" % _run_state.gold

	if _level_up_manager != null:
		total_exp_label.text = "经验存量 %d" % _level_up_manager.total_xp_earned
		orb_count_label.text = "×%d" % _level_up_manager.orbs_collected

	pause_button.text = "▶" if TimeManager.is_paused() else "II"
	bars_canvas.queue_redraw()

## 返回当前顶排渲染的武器图标数量（供测试校验）。
func get_displayed_weapon_count() -> int:
	return _weapon_slot_count

## 返回当前顶排渲染的遗物与强化图标数量（供测试校验）。
func get_displayed_passive_count() -> int:
	return _passive_slot_count

func _create_icon_tile(icon_tex: Texture2D, badge_text: String, rarity: int, tile_size: int) -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(float(tile_size), float(tile_size))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.17, 0.94)
	style.border_color = _RARITY_BORDERS[clampi(rarity, 0, _RARITY_BORDERS.size() - 1)]
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	frame.add_theme_stylebox_override(&"panel", style)

	var inner: Control = Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.clip_contents = true
	frame.add_child(inner)

	var rect: TextureRect = TextureRect.new()
	rect.texture = icon_tex
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(rect)

	var badge: Label = Label.new()
	badge.text = badge_text
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -28.0
	badge.offset_top = -17.0
	badge.offset_right = -1.0
	badge.offset_bottom = 1.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override(&"font_size", 12)
	badge.add_theme_color_override(&"font_color", Color.WHITE)
	badge.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.06, 1.0))
	badge.add_theme_constant_override(&"outline_size", 4)
	inner.add_child(badge)
	return frame

func _to_roman(level: int) -> String:
	var idx: int = clampi(level - 1, 0, _ROMAN_NUMERALS.size() - 1)
	return _ROMAN_NUMERALS[idx]

func _on_bars_canvas_draw() -> void:
	var w: float = bars_canvas.size.x
	# 1. 顶部粗亮绿 HP 血条
	var hp_rect: Rect2 = Rect2(0.0, 2.0, w, 30.0)
	_draw_bar(hp_rect, _hp_ratio, Color(0.18, 0.21, 0.25, 0.94), Color(0.58, 0.91, 0.21, 1.0), Color(0.75, 0.98, 0.42, 0.65), 3.0)

	# 2. 中间黄色分段冲刺充能 / 奥义能量条
	var energy_rect: Rect2 = Rect2(0.0, 39.0, w - 6.0, 15.0)
	_draw_bar(energy_rect, _dash_ratio, Color(0.19, 0.17, 0.11, 0.94), Color(1.0, 0.88, 0.22, 1.0), Color(1.0, 0.96, 0.60, 0.65), 2.5)
	if _ult_ratio > 0.005:
		var ult_w: float = (energy_rect.size.x - 4.0) * _ult_ratio
		bars_canvas.draw_rect(Rect2(energy_rect.position.x + 2.0, energy_rect.end.y - 5.0, ult_w, 3.0), Color(1.0, 0.48, 0.12, 0.98), true)
	var tick_count: int = maxi(_dash_segments * 5, 5)
	for i: int in range(1, tick_count):
		var tx: float = energy_rect.position.x + (energy_rect.size.x * float(i) / float(tick_count))
		var is_major: bool = (i % 5) == 0
		bars_canvas.draw_line(
			Vector2(tx, energy_rect.position.y + 1.0),
			Vector2(tx, energy_rect.end.y - 1.0),
			Color(0.05, 0.06, 0.09, 0.92 if is_major else 0.36),
			2.4 if is_major else 1.1
		)

	# 3. 底部霓虹紫色 XP 经验条
	var xp_rect: Rect2 = Rect2(0.0, 60.0, w - 12.0, 14.0)
	_draw_bar(xp_rect, _xp_ratio, Color(0.15, 0.11, 0.20, 0.94), Color(0.75, 0.28, 1.0, 1.0), Color(0.89, 0.58, 1.0, 0.60), 2.5)

func _draw_bar(
	rect: Rect2,
	ratio: float,
	bg_col: Color,
	fill_col: Color,
	hi_col: Color,
	border_w: float
) -> void:
	bars_canvas.draw_rect(rect, bg_col, true)
	var inner_w: float = maxf(rect.size.x - 4.0, 0.0) * clampf(ratio, 0.0, 1.0)
	if inner_w > 0.5:
		var fill_rect: Rect2 = Rect2(rect.position.x + 2.0, rect.position.y + 2.0, inner_w, rect.size.y - 4.0)
		bars_canvas.draw_rect(fill_rect, fill_col, true)
		var hi_rect: Rect2 = Rect2(fill_rect.position.x, fill_rect.position.y, fill_rect.size.x, fill_rect.size.y * 0.36)
		bars_canvas.draw_rect(hi_rect, hi_col, true)
	bars_canvas.draw_rect(rect, Color(0.04, 0.05, 0.08, 1.0), false, border_w)

func _on_orb_icon_draw() -> void:
	var c: Vector2 = orb_icon_canvas.size * 0.5
	orb_icon_canvas.draw_circle(c, 8.5, Color(0.18, 0.96, 0.58, 0.32))
	var diamond: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -7.0),
		c + Vector2(7.0, 0.0),
		c + Vector2(0.0, 7.0),
		c + Vector2(-7.0, 0.0),
	])
	orb_icon_canvas.draw_colored_polygon(diamond, Color(0.24, 0.96, 0.58, 1.0))
	orb_icon_canvas.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(0.04, 0.10, 0.07, 1.0), 1.8, true)
	orb_icon_canvas.draw_circle(c, 2.6, Color.WHITE)

func _on_coin_icon_draw() -> void:
	var c: Vector2 = coin_icon_canvas.size * 0.5
	var gem: PackedVector2Array = PackedVector2Array([
		c + Vector2(-5.5, -5.5),
		c + Vector2(5.5, -5.5),
		c + Vector2(7.5, -1.0),
		c + Vector2(0.0, 7.5),
		c + Vector2(-7.5, -1.0),
	])
	coin_icon_canvas.draw_colored_polygon(gem, Color(0.28, 0.78, 1.0, 1.0))
	coin_icon_canvas.draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[4], gem[0]]), Color(0.05, 0.09, 0.14, 1.0), 1.8, true)
	coin_icon_canvas.draw_circle(c + Vector2(-1.5, -2.0), 2.0, Color(0.92, 0.98, 1.0, 1.0))

func _on_xp_changed(_cur: int, _req: int, _lv: int, _total: int, _orbs: int) -> void:
	refresh_status()

func _on_pause_pressed() -> void:
	pause_button_pressed.emit()

func _unbind_manager() -> void:
	if _level_up_manager == null or not is_instance_valid(_level_up_manager):
		_level_up_manager = null
		return
	if _level_up_manager.build_changed.is_connected(refresh_build_icons):
		_level_up_manager.build_changed.disconnect(refresh_build_icons)
	if _level_up_manager.xp_changed.is_connected(_on_xp_changed):
		_level_up_manager.xp_changed.disconnect(_on_xp_changed)
	_level_up_manager = null

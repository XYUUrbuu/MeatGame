class_name CodexScreen
extends CanvasLayer
## 主菜单「梗王图鉴」弹窗：4 页签展示主武器与超进化、自动绝技/技能（含 S03–S34）、梗图遗物（R02–R26）及怪物与 Boss 档案（含累计击杀数）。

enum TabKind {
	WEAPONS = 0,
	RELICS = 1,
	ENEMIES = 2,
	SKILLS = 3,
}

const WEAPON_CODEX_PATHS: Array[String] = [
	"res://data/weapons/res_wpn_w01_katana.tres",
	"res://data/weapons/res_wpn_w01_evo.tres",
	"res://data/weapons/res_wpn_w02_keycap_smg.tres",
	"res://data/weapons/res_wpn_w02_evo_gatling.tres",
]

signal closed()

@onready var root_control: Control = $Root
@onready var main_panel: PanelContainer = $Root/Center/Panel
@onready var summary_label: Label = $Root/Center/Panel/VBox/HeaderRow/SummaryLabel
@onready var weapons_tab_btn: Button = $Root/Center/Panel/VBox/TabRow/WeaponsTabButton
@onready var skills_tab_btn: Button = $Root/Center/Panel/VBox/TabRow/SkillsTabButton
@onready var relics_tab_btn: Button = $Root/Center/Panel/VBox/TabRow/RelicsTabButton
@onready var enemies_tab_btn: Button = $Root/Center/Panel/VBox/TabRow/EnemiesTabButton
@onready var content_grid: GridContainer = $Root/Center/Panel/VBox/Scroll/ContentGrid
@onready var close_button: Button = $Root/Center/Panel/VBox/FooterRow/CloseButton

var _is_open: bool = false
var _active_tab: TabKind = TabKind.WEAPONS
var _selected_era_filter: StringName = &""
var _era_filter_bar: HBoxContainer = null
var _era_filter_buttons: Dictionary = {}
var _era_filter_count_label: Label = null
var _weapons_cache: Array[WeaponData] = []
var _relics_cache: Array[RelicData] = []
var _skills_cache: Array[RelicData] = []
var _passive_relics_cache: Array[RelicData] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 96
	root_control.visible = false
	weapons_tab_btn.pressed.connect(_select_tab.bind(TabKind.WEAPONS))
	if skills_tab_btn != null:
		skills_tab_btn.pressed.connect(_select_tab.bind(TabKind.SKILLS))
	relics_tab_btn.pressed.connect(_select_tab.bind(TabKind.RELICS))
	enemies_tab_btn.pressed.connect(_select_tab.bind(TabKind.ENEMIES))
	close_button.pressed.connect(hide_codex)
	CyberUITheme.apply_modal_panel(main_panel, CyberUITheme.VIOLET_NEON)
	CyberUITheme.apply_secondary_button(close_button, CyberUITheme.CYAN_NEON)
	_build_era_filter_bar()
	if not SaveManager.data_changed.is_connected(_refresh_if_open):
		SaveManager.data_changed.connect(_refresh_if_open)
	_load_catalogs()

func _exit_tree() -> void:
	if SaveManager.data_changed.is_connected(_refresh_if_open):
		SaveManager.data_changed.disconnect(_refresh_if_open)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			hide_codex()
			get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func show_codex(initial_tab: TabKind = TabKind.WEAPONS) -> void:
	_is_open = true
	_active_tab = initial_tab
	_selected_era_filter = &""
	refresh_codex()
	root_control.visible = true
	close_button.grab_focus()

func hide_codex() -> void:
	if not _is_open:
		return
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	_is_open = false
	root_control.visible = false
	closed.emit()

func select_tab(tab: TabKind) -> void:
	_active_tab = tab
	refresh_codex()

## 切换图鉴的年份筛选条件（&"" 表示全部年份，或传入 RunConfig.ERA_* 常量）。
func select_era_filter(era_id: StringName) -> void:
	if era_id != &"" and not RunConfig.is_valid_meme_era(era_id):
		return
	_selected_era_filter = era_id
	refresh_codex()

func get_selected_era_filter() -> StringName:
	return _selected_era_filter

func get_era_filter_button(era_id: StringName) -> Button:
	if _era_filter_buttons.has(era_id):
		return _era_filter_buttons[era_id] as Button
	return null

func is_era_filter_bar_visible() -> bool:
	return _era_filter_bar != null and _era_filter_bar.visible

func get_displayed_entry_count() -> int:
	return content_grid.get_child_count() if content_grid != null else 0

func get_weapon_catalog_count() -> int:
	return _weapons_cache.size()

func get_relic_catalog_count() -> int:
	return _relics_cache.size()

func get_skill_catalog_count() -> int:
	return _skills_cache.size()

func get_passive_relic_catalog_count() -> int:
	return _passive_relics_cache.size()

func refresh_codex() -> void:
	if content_grid == null:
		return
	_update_summary()
	_update_tab_highlights()
	_update_era_filter_bar()
	for child: Node in content_grid.get_children():
		child.free()

	match _active_tab:
		TabKind.WEAPONS:
			content_grid.columns = 2
			_populate_weapons()
		TabKind.SKILLS:
			content_grid.columns = 3
			_populate_relic_list(_skills_cache, true)
		TabKind.RELICS:
			content_grid.columns = 3
			_populate_relic_list(_passive_relics_cache, false)
		TabKind.ENEMIES:
			content_grid.columns = 2
			_populate_enemies()

func _build_era_filter_bar() -> void:
	var tab_row: Node = weapons_tab_btn.get_parent() if weapons_tab_btn != null else null
	var vbox: Node = tab_row.get_parent() if tab_row != null else null
	if vbox == null:
		return
	_era_filter_bar = HBoxContainer.new()
	_era_filter_bar.name = "EraFilterBar"
	_era_filter_bar.add_theme_constant_override(&"separation", 8)
	_era_filter_bar.visible = false
	vbox.add_child(_era_filter_bar)
	vbox.move_child(_era_filter_bar, tab_row.get_index() + 1)

	var lead_lbl: Label = Label.new()
	lead_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lead_lbl.add_theme_font_size_override(&"font_size", 13)
	lead_lbl.add_theme_color_override(&"font_color", Color(0.56, 0.90, 1.0, 0.95))
	lead_lbl.text = "🗓 年份筛选："
	_era_filter_bar.add_child(lead_lbl)

	_era_filter_buttons.clear()
	var all_btn: Button = _make_era_filter_button(&"", "全部")
	_era_filter_bar.add_child(all_btn)
	_era_filter_buttons[&""] = all_btn

	for spec: Dictionary in RunConfig.MEME_ERA_CATALOG:
		var era_id: StringName = spec.get("id", &"") as StringName
		var short_lbl: String = String(spec.get("short_label", String(era_id)))
		var btn: Button = _make_era_filter_button(era_id, short_lbl)
		_era_filter_bar.add_child(btn)
		_era_filter_buttons[era_id] = btn

	_era_filter_count_label = Label.new()
	_era_filter_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_era_filter_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_era_filter_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_era_filter_count_label.add_theme_font_size_override(&"font_size", 12)
	_era_filter_count_label.add_theme_color_override(&"font_color", Color(0.76, 0.84, 0.96, 0.88))
	_era_filter_bar.add_child(_era_filter_count_label)

func _make_era_filter_button(era_id: StringName, text_label: String) -> Button:
	var btn: Button = Button.new()
	btn.name = "EraFilter_%s" % ("all" if era_id == &"" else String(era_id))
	btn.custom_minimum_size = Vector2(110.0, 34.0)
	btn.add_theme_font_size_override(&"font_size", 13)
	btn.text = text_label
	btn.pressed.connect(_on_era_filter_clicked.bind(era_id))
	return btn

func _on_era_filter_clicked(era_id: StringName) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	select_era_filter(era_id)

func _update_era_filter_bar() -> void:
	if _era_filter_bar == null:
		return
	var show_bar: bool = (_active_tab == TabKind.SKILLS or _active_tab == TabKind.RELICS)
	_era_filter_bar.visible = show_bar
	if not show_bar:
		return
	var source_list: Array[RelicData] = _skills_cache if _active_tab == TabKind.SKILLS else _passive_relics_cache
	var total_cnt: int = source_list.size()
	var shown_cnt: int = total_cnt

	if _era_filter_buttons.has(&""):
		var all_btn: Button = _era_filter_buttons[&""] as Button
		all_btn.text = "全部 (%d)" % total_cnt
		_apply_compact_era_pill(all_btn, _selected_era_filter == &"", CyberUITheme.CYAN_NEON)

	for spec: Dictionary in RunConfig.MEME_ERA_CATALOG:
		var era_id: StringName = spec.get("id", &"") as StringName
		if not _era_filter_buttons.has(era_id):
			continue
		var era_cnt: int = 0
		for item: RelicData in source_list:
			if item.meme_era == era_id:
				era_cnt += 1
		if _selected_era_filter == era_id:
			shown_cnt = era_cnt
		var btn: Button = _era_filter_buttons[era_id] as Button
		var short_lbl: String = String(spec.get("short_label", String(era_id)))
		var accent: Color = spec.get("accent", CyberUITheme.CYAN_NEON) as Color
		btn.text = "%s (%d)" % [short_lbl, era_cnt]
		_apply_compact_era_pill(btn, _selected_era_filter == era_id, accent)

	if _era_filter_count_label != null:
		_era_filter_count_label.text = "当前显示 %d / %d 项" % [shown_cnt, total_cnt]

func _apply_compact_era_pill(btn: Button, selected: bool, accent: Color) -> void:
	if btn == null:
		return
	CyberUITheme.apply_segment_button(btn, selected, accent)
	for sb_key: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		if btn.has_theme_stylebox_override(sb_key):
			var sb: StyleBox = btn.get_theme_stylebox(sb_key)
			if sb is StyleBoxFlat:
				var flat: StyleBoxFlat = sb as StyleBoxFlat
				flat.content_margin_left = 12.0
				flat.content_margin_right = 12.0
				flat.content_margin_top = 5.0
				flat.content_margin_bottom = 5.0

func _select_tab(tab: TabKind) -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.04, 0.0, 0.03)
	select_tab(tab)

func _refresh_if_open() -> void:
	if _is_open:
		refresh_codex()

func _load_catalogs() -> void:
	_weapons_cache.clear()
	for p: String in WEAPON_CODEX_PATHS:
		if ResourceLoader.exists(p):
			var r: Resource = ResourceLoader.load(p)
			if r is WeaponData:
				_weapons_cache.append(r as WeaponData)
	_relics_cache.clear()
	_skills_cache.clear()
	_passive_relics_cache.clear()
	for p: String in LevelUpManager.DEFAULT_RELIC_PATHS:
		if ResourceLoader.exists(p):
			var r: Resource = ResourceLoader.load(p)
			if r is RelicData:
				var rd: RelicData = r as RelicData
				_relics_cache.append(rd)
				if String(rd.id).begins_with("S"):
					_skills_cache.append(rd)
				else:
					_passive_relics_cache.append(rd)

func _update_summary() -> void:
	if summary_label == null:
		return
	var w_found: int = 0
	for w: WeaponData in _weapons_cache:
		if SaveManager.is_weapon_discovered(w.id):
			w_found += 1
	var s_found: int = 0
	for s: RelicData in _skills_cache:
		if SaveManager.is_relic_discovered(s.id):
			s_found += 1
	var r_found: int = 0
	for r: RelicData in _passive_relics_cache:
		if SaveManager.is_relic_discovered(r.id):
			r_found += 1
	summary_label.text = "已收录：武器 %d/%d  |  绝技 %d/%d  |  遗物 %d/%d  |  历史总击杀 %d" % [
		w_found,
		_weapons_cache.size(),
		s_found,
		_skills_cache.size(),
		r_found,
		_passive_relics_cache.size(),
		SaveManager.total_kills,
	]

func _update_tab_highlights() -> void:
	weapons_tab_btn.disabled = (_active_tab == TabKind.WEAPONS)
	if skills_tab_btn != null:
		skills_tab_btn.disabled = (_active_tab == TabKind.SKILLS)
	relics_tab_btn.disabled = (_active_tab == TabKind.RELICS)
	enemies_tab_btn.disabled = (_active_tab == TabKind.ENEMIES)
	CyberUITheme.apply_segment_button(weapons_tab_btn, _active_tab == TabKind.WEAPONS, CyberUITheme.CYAN_NEON)
	if skills_tab_btn != null:
		CyberUITheme.apply_segment_button(skills_tab_btn, _active_tab == TabKind.SKILLS, CyberUITheme.GOLD_NEON)
	CyberUITheme.apply_segment_button(relics_tab_btn, _active_tab == TabKind.RELICS, CyberUITheme.VIOLET_NEON)
	CyberUITheme.apply_segment_button(enemies_tab_btn, _active_tab == TabKind.ENEMIES, CyberUITheme.CORAL_NEON)

func _populate_weapons() -> void:
	for w: WeaponData in _weapons_cache:
		var discovered: bool = SaveManager.is_weapon_discovered(w.id)
		var is_evo: bool = String(w.id).ends_with("_EVO")
		var rarity: int = 3 if is_evo else 1
		var icon: Texture2D = PlaceholderArt.resolve_item_icon(w.id, rarity, w.icon)
		var w_name: String = w.display_name if not w.display_name.is_empty() else String(w.id)
		var tag_text: String = "超进化终极" if is_evo else "基础武器"
		var desc: String = w.description_bbcode if not w.description_bbcode.is_empty() else "自动循环攻击武器。"
		var extra: String = "基础伤害 %.0f · 冷却 %.2fs · 射程 %.0fpx" % [w.base_damage, w.base_cooldown, w.range_px]
		if not w.evolution_preview.is_empty():
			extra += "\n" + w.evolution_preview
		content_grid.add_child(_make_horizontal_entry_card(icon, w_name, tag_text, desc, extra, discovered, Color(1.0, 0.84, 0.28, 1.0) if is_evo else Color(0.30, 0.88, 1.0, 1.0), 182.0))

func _populate_relic_list(list: Array[RelicData], is_skill_tab: bool) -> void:
	for r: RelicData in list:
		if _selected_era_filter != &"" and r.meme_era != _selected_era_filter:
			continue
		var discovered: bool = SaveManager.is_relic_discovered(r.id)
		var art: Texture2D = PlaceholderArt.resolve_card_art(r.id, r.rarity, r.card_art, r.icon)
		var r_name: String = r.display_name if not r.display_name.is_empty() else String(r.id)
		var accent: Color = _rarity_color(r.rarity)
		var era_info: Dictionary = RunConfig.get_meme_era_info(r.meme_era)
		var era_accent: Color = era_info.get("accent", CyberUITheme.CYAN_NEON) as Color
		var panel: PanelContainer = _make_card_shell(accent if discovered else Color(0.32, 0.34, 0.42, 0.72), discovered)
		panel.custom_minimum_size = Vector2(340.0, 296.0)
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 6)
		panel.add_child(vbox)

		var art_rect: TextureRect = TextureRect.new()
		art_rect.custom_minimum_size = Vector2(0.0, 114.0)
		art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_rect.texture = art
		if not discovered:
			art_rect.modulate = Color(0.28, 0.30, 0.36, 0.80)
		vbox.add_child(art_rect)

		var head: HBoxContainer = HBoxContainer.new()
		head.add_theme_constant_override(&"separation", 6)
		vbox.add_child(head)

		if r.meme_year > 0:
			var year_pill: PanelContainer = PanelContainer.new()
			year_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var year_sb: StyleBoxFlat = StyleBoxFlat.new()
			year_sb.bg_color = Color(era_accent.r * 0.22, era_accent.g * 0.22, era_accent.b * 0.22, 0.92) if discovered else Color(0.14, 0.16, 0.22, 0.86)
			year_sb.border_color = Color(era_accent.r, era_accent.g, era_accent.b, 0.85) if discovered else Color(0.42, 0.46, 0.56, 0.65)
			year_sb.set_border_width_all(1)
			year_sb.set_corner_radius_all(6)
			year_sb.content_margin_left = 5.0
			year_sb.content_margin_right = 5.0
			year_sb.content_margin_top = 1.0
			year_sb.content_margin_bottom = 1.0
			year_pill.add_theme_stylebox_override(&"panel", year_sb)
			head.add_child(year_pill)

			var year_lbl: Label = Label.new()
			year_lbl.text = "[%d]" % r.meme_year
			year_lbl.add_theme_font_size_override(&"font_size", 11)
			year_lbl.add_theme_color_override(&"font_color", era_accent.lerp(Color.WHITE, 0.20) if discovered else Color(0.68, 0.72, 0.82, 0.88))
			year_pill.add_child(year_lbl)

		var name_lbl: Label = Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.text = "%s (%s)" % [r_name, String(r.id)]
		name_lbl.add_theme_font_size_override(&"font_size", 15)
		name_lbl.add_theme_color_override(&"font_color", Color.WHITE if discovered else Color(0.62, 0.66, 0.74, 0.90))
		head.add_child(name_lbl)

		var state_lbl: Label = Label.new()
		var kind_prefix: String = "绝技 · " if is_skill_tab else ""
		state_lbl.text = kind_prefix + ("已收录" if discovered else "未发现")
		state_lbl.add_theme_font_size_override(&"font_size", 12)
		state_lbl.add_theme_color_override(&"font_color", Color(0.42, 0.96, 0.66, 1.0) if discovered else Color(0.62, 0.64, 0.72, 0.85))
		head.add_child(state_lbl)

		var desc_lbl: RichTextLabel = RichTextLabel.new()
		desc_lbl.bbcode_enabled = true
		desc_lbl.fit_content = true
		desc_lbl.scroll_active = false
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override(&"normal_font_size", 13)
		var locked_hint: String = "[color=#7b8296]局内习得此绝技后点亮高清彩图与完整图鉴。[/color]" if is_skill_tab else "[color=#7b8296]局内拾取此遗物后点亮高清彩图与完整图鉴。[/color]"
		desc_lbl.text = r.description_bbcode if discovered else locked_hint
		vbox.add_child(desc_lbl)

		content_grid.add_child(panel)

func _populate_enemies() -> void:
	var roster: Array[Dictionary] = [
		{
			"id": &"slime",
			"name": "摸鱼史莱姆",
			"role": "普通小怪",
			"tex": PlaceholderArt.get_slime_texture(),
			"bio": "成群结队蠕动逼近的荧光果冻怪，擅长人海合围，击杀稳定掉落翠绿经验晶体。",
			"accent": Color(0.32, 0.94, 0.78, 1.0),
		},
		{
			"id": &"keyboard_warrior",
			"name": "暴走键盘侠",
			"role": "突进小怪",
			"tex": PlaceholderArt.get_keyboard_warrior_texture(),
			"bio": "亮红蓄力 0.55s 后发起高速折线冲锋，注意看地面虚线走廊并利用冲刺擦弹反打。",
			"accent": Color(1.0, 0.44, 0.36, 1.0),
		},
		{
			"id": &"danmaku_turret",
			"name": "弹幕喷子炮台",
			"role": "远程小怪",
			"tex": PlaceholderArtEnemiesExt.get_turret_enemy_texture(),
			"bio": "保持中距离并周期发射 3 连红光扇形弹幕，可借助静音结界或极限冲刺穿过弹幕充能。",
			"accent": Color(0.84, 0.46, 1.0, 1.0),
		},
		{
			"id": &"popup_bomber",
			"name": "404 自爆弹窗",
			"role": "自爆小怪",
			"tex": PlaceholderArtEnemiesExt.get_popup_bomber_texture(),
			"bio": "贴近主角即刻亮红倒计时引爆，击杀或引诱自爆时保持安全距离。",
			"accent": Color(1.0, 0.28, 0.42, 1.0),
		},
		{
			"id": &"ppt_spinner",
			"name": "PPT 画饼师",
			"role": "回旋远程怪",
			"tex": PlaceholderArtEnemiesExt.get_ppt_spinner_texture(),
			"bio": "中距游走蓄力后投掷 380px 折返霓虹饼图回旋镖，命中造成伤害与短暂减速，可极限擦弹。",
			"accent": Color(0.24, 0.98, 0.56, 1.0),
		},
		{
			"id": &"laser_drone",
			"name": "需求激光扫描仪",
			"role": "狙击激光怪",
			"tex": PlaceholderArtEnemiesExt.get_laser_drone_texture(),
			"bio": "悬停绘制 0.85s 锁定方向闪烁红线预警，随后瞬发 560px 品红穿透激光束。",
			"accent": Color(1.0, 0.22, 0.68, 1.0),
		},
		{
			"id": &"vortex_leech",
			"name": "内卷漩涡怪",
			"role": "引力控场怪",
			"tex": PlaceholderArtEnemiesExt.get_vortex_leech_texture(),
			"bio": "逼近展开 1.6s 紫色引力漩涡轻度牵引主角，蓄力结束引爆 155px 脉冲冲击波。",
			"accent": Color(0.76, 0.34, 1.0, 1.0),
		},
		{
			"id": &"elite_kpi",
			"name": "精英 · KPI 监工",
			"role": "精英 Boss",
			"tex": PlaceholderArtEnemiesExt.get_elite_kpi_texture(),
			"bio": "按波次节点巡场的重装西装机甲，发射品红 Boss 弹幕；击杀必掉全图经验磁铁、赛博宝箱与高额金币。",
			"accent": Color(1.0, 0.74, 0.24, 1.0),
		},
		{
			"id": &"elite_penguin",
			"name": "精英 · 高雅企鹅视察官",
			"role": "二/三关精英",
			"tex": PlaceholderArtEnemiesExt.get_elite_penguin_texture(),
			"bio": "头戴黑礼帽与墨镜的绅士决斗者：0.65s 红线预警伞剑高速突刺，并会撑开黑伞正面减伤 50% 后散射 6 枚慢速擦弹音符弹；击杀掉落精英赛博宝箱。",
			"accent": Color(0.86, 0.46, 1.0, 1.0),
		},
		{
			"id": &"boss_nailong",
			"name": "暴走奶龙 · 摸鱼大帝",
			"role": "一关终局 Boss",
			"tex": PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture(),
			"bio": "第一关终局 Boss：常态摸肚皮巡场，施技切入魔性大笑态！招牌三绝技：双旋火球龙卷、天降陨石连跳+灼热熔岩池、吃货旋风吸盘接暴食分裂弹。",
			"accent": Color(1.0, 0.80, 0.20, 1.0),
		},
		{
			"id": &"boss_ai_core",
			"name": "月半猫 · 蓝胖大帝",
			"role": "二关终局 Boss",
			"tex": PlaceholderArtEnemiesExt.get_boss_ai_core_texture(),
			"bio": "第二关终局 Boss：常态戴黑框眼镜淡定巡场，起手瞬间切换怒目圆瞪态！招牌机制：超远距离宽幅红区预警高速冲撞（蓄力前段追踪、末段红白强闪锁死方向，冷却极短、威慑力拉满），半血二阶段狂暴升级为高速折返二连冲与撞墙重型震荡波！",
			"accent": Color(0.24, 0.94, 1.0, 1.0),
		},
		{
			"id": &"boss_nian",
			"name": "圆头耄耋 · 哈气猫爹",
			"role": "三关新春 Boss",
			"tex": PlaceholderArtEnemiesExt.get_boss_nian_texture(),
			"bio": "第三关《赛博春节不夜城》终局 Boss：常态冷漠飞机耳圆头压迫感拉满，攻击瞬间秒切尖牙哈气暴走态！招牌机制：从尖牙大嘴正面哈出巨型紫色追踪毒气云，毒雾在 Boss 存活期间永不消失并持续包夹追击主角；满上限或进入二阶段后再次哈气将触发全场紫毒暴走加速与短程剧毒喷吐！",
			"accent": Color(1.0, 0.30, 0.24, 1.0),
		},
		{
			"id": &"boss_ddl",
			"name": "终极甲方 · DDL 裁决机",
			"role": "隐藏考核 Boss",
			"tex": PlaceholderArtEnemiesExt.get_boss_ddl_texture(),
			"bio": "经典初代甲方大 Boss：正弦波浪 KPI 弹幕墙、截稿倒计时收缩逃生牢笼、以及预判封路的「改！」批注印章连环轰炸。",
			"accent": Color(1.0, 0.22, 0.62, 1.0),
		},
	]
	for item: Dictionary in roster:
		var eid: StringName = item.get("id", &"slime") as StringName
		var kills: int = SaveManager.get_enemy_kill_count(eid)
		var tex: Texture2D = item.get("tex", null) as Texture2D
		var accent: Color = item.get("accent", Color.WHITE) as Color
		var extra: String = "累计击杀：%d" % kills
		content_grid.add_child(_make_horizontal_entry_card(
			tex,
			String(item.get("name", "")),
			String(item.get("role", "")),
			String(item.get("bio", "")),
			extra,
			kills > 0,
			accent,
			162.0
		))

func _make_horizontal_entry_card(
	tex: Texture2D,
	title: String,
	badge_text: String,
	desc_bbcode: String,
	footer_text: String,
	discovered: bool,
	accent: Color,
	min_height: float = 162.0
) -> PanelContainer:
	var panel: PanelContainer = _make_card_shell(accent if discovered else Color(0.32, 0.34, 0.42, 0.72), discovered)
	panel.custom_minimum_size = Vector2(530.0, min_height)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(hbox)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(104.0, 104.0)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_sb: StyleBoxFlat = StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.15, 0.17, 0.28, 0.92) if discovered else Color(0.10, 0.11, 0.17, 0.86)
	frame_sb.border_color = Color(accent.r, accent.g, accent.b, 0.55) if discovered else Color(0.30, 0.32, 0.42, 0.50)
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(10)
	frame_sb.content_margin_left = 4.0
	frame_sb.content_margin_right = 4.0
	frame_sb.content_margin_top = 4.0
	frame_sb.content_margin_bottom = 4.0
	icon_frame.add_theme_stylebox_override(&"panel", frame_sb)
	hbox.add_child(icon_frame)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(92.0, 92.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = tex
	if not discovered:
		icon_rect.modulate = Color(0.38, 0.40, 0.48, 0.84)
	icon_frame.add_child(icon_rect)

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 4)
	hbox.add_child(col)

	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)

	var title_lbl: Label = Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text = title
	title_lbl.add_theme_font_size_override(&"font_size", 19)
	title_lbl.add_theme_color_override(&"font_color", Color.WHITE if discovered else Color(0.68, 0.72, 0.80, 0.90))
	head.add_child(title_lbl)

	var badge_lbl: Label = Label.new()
	badge_lbl.text = "%s · %s" % [badge_text, "已解锁" if discovered else "未遭遇"]
	badge_lbl.add_theme_font_size_override(&"font_size", 13)
	badge_lbl.add_theme_color_override(&"font_color", accent if discovered else Color(0.60, 0.64, 0.72, 0.85))
	head.add_child(badge_lbl)

	var desc_lbl: RichTextLabel = RichTextLabel.new()
	desc_lbl.bbcode_enabled = true
	desc_lbl.scroll_active = false
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override(&"normal_font_size", 14)
	desc_lbl.text = desc_bbcode
	col.add_child(desc_lbl)

	var foot_lbl: Label = Label.new()
	foot_lbl.text = footer_text
	foot_lbl.add_theme_font_size_override(&"font_size", 13)
	foot_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.36, 0.96) if discovered else Color(0.62, 0.66, 0.76, 0.85))
	col.add_child(foot_lbl)
	return panel

func _make_card_shell(border_col: Color, discovered: bool) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.11, 0.19, 0.96) if discovered else Color(0.07, 0.08, 0.12, 0.92)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override(&"panel", sb)
	return panel

func _rarity_color(rarity: int) -> Color:
	match rarity:
		1:
			return Color(0.28, 0.86, 1.0, 1.0)
		2:
			return Color(0.82, 0.44, 1.0, 1.0)
		3:
			return Color(1.0, 0.84, 0.28, 1.0)
		_:
			return Color(0.76, 0.80, 0.86, 1.0)

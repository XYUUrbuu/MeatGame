class_name CombatHUD
extends CanvasLayer
## 紧凑街机风正式战斗 HUD（对齐预览图 战斗.png 布局，默认显示；F3 调试浮层由验证场独立开关）。
##
## - 左上角：武器（罗马数字 I–V）与遗物/强化（×N）小图标横排 + 方形头像框 + 绿血/黄分段能量/紫经验三连条 + 方形 SPACE 冲刺槽；
## - 顶部居中：关卡进度轨道（精英菱形节点 + 终局 Boss 标记），Boss 登场时切换为专属 Boss 血条（白条残影 + P1/P2 狂暴态）；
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
## 点击右上角 1× / 2× 倍速切换按钮时发出。
signal speed_button_pressed(new_multiplier: float)

@onready var item_strip: HBoxContainer = $Root/TopLeft/ItemStrip
@onready var portrait_texture: TextureRect = $Root/TopLeft/MainRow/PortraitWrap/PortraitBox/PortraitTexture
@onready var portrait_name_label: Label = $Root/TopLeft/MainRow/PortraitWrap/NameLabel
@onready var bars_canvas: Control = $Root/TopLeft/MainRow/BarsCanvas
@onready var hp_label: Label = $Root/TopLeft/MainRow/BarsCanvas/HPLabel
@onready var xp_label: Label = $Root/TopLeft/MainRow/BarsCanvas/XPLabel
@onready var dash_charge_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/ChargeLabel
@onready var dash_glyph_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/GlyphLabel
@onready var dash_cd_mask: ColorRect = $Root/TopLeft/MainRow/DashWrap/DashSlot/CooldownMask
@onready var dash_cd_label: Label = $Root/TopLeft/MainRow/DashWrap/DashSlot/CooldownLabel
@onready var skill_slots_row: HBoxContainer = $Root/TopLeft/MainRow/SkillSlotsRow
@onready var timer_label: Label = $Root/TopRight/TimerLabel
@onready var speed_button: Button = $Root/TopRight/SpeedButton
@onready var pause_button: Button = $Root/TopRight/PauseButton
@onready var total_exp_label: Label = $Root/BottomLeft/TotalExpLabel
@onready var orb_icon_canvas: Control = $Root/BottomLeft/OrbRow/OrbIcon
@onready var orb_count_label: Label = $Root/BottomLeft/OrbRow/OrbCountLabel
@onready var coin_icon_canvas: Control = $Root/BottomLeft/CoinRow/CoinIcon
@onready var coin_count_label: Label = $Root/BottomLeft/CoinRow/CoinCountLabel

class _SkillSlotView extends RefCounted:
	var slot_index: int = 0
	var panel: Panel = null
	var panel_style: StyleBoxFlat = null
	var title_label: Label = null
	var icon_rect: TextureRect = null
	var key_label: Label = null
	var active_bar: ColorRect = null
	var active_label: Label = null
	var cd_mask: ColorRect = null
	var cd_label: Label = null

var _player: PlayerController = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null
var _skill_controller: SkillController = null
var _weapon_controller: WeaponController = null
var _synergy_manager: SynergyManager = null
var _wave_director: WaveDirector = null
var _event_director: ArenaEventDirector = null
var _fever_system: FeverSystem = null
var _active_boss: EnemyBase = null

var _tooltip_panel: PanelContainer = null
var _tooltip_label: Label = null
var _ult_ready_badge: Label = null
var _synergy_label: Label = null
var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _banner_timer: float = 0.0
var _event_panel: PanelContainer = null
var _event_label: Label = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_title_label: Label = null
var _toast_reward_label: Label = null
var _toast_desc_label: Label = null
var _toast_queue: Array[Dictionary] = []
var _toast_timer: float = 0.0
var _toast_active: bool = false
var _voucher_label: Label = null
var _hud_pulse: float = 0.0
var _skill_slot_views: Array[_SkillSlotView] = []

# 顶部关卡进度轨道控件
var _stage_panel: PanelContainer = null
var _stage_panel_style: StyleBoxFlat = null
var _stage_title_label: Label = null
var _stage_pct_label: Label = null
var _stage_threat_label: Label = null
var _stage_canvas: Control = null

# 顶部 Boss 血条与失衡条控件
var _boss_panel: PanelContainer = null
var _boss_name_label: Label = null
var _boss_phase_label: Label = null
var _boss_hp_canvas: Control = null
var _boss_hp_text_label: Label = null
var _boss_stagger_canvas: Control = null
var _boss_stagger_label: Label = null
var _boss_hp_ratio: float = 1.0
var _boss_hp_trail: float = 1.0

# 狂热时间（Fever Time）热度条与屏幕霓虹脉冲边缘框
var _fever_panel: PanelContainer = null
var _fever_panel_style: StyleBoxFlat = null
var _fever_label: Label = null
var _fever_canvas: Control = null
var _fever_border_canvas: Control = null

# 左上角关键自动绝技 / 名刀司命实时冷却胶囊行（零每帧节点分配）
var _auto_skill_cd_row: HBoxContainer = null
var _auto_skill_cd_chips: Array[Dictionary] = []
var _auto_skill_cd_visible_count: int = 0

var _hp_ratio: float = 1.0
var _hp_trail: float = 1.0
var _shield_ratio: float = 0.0
var _hp_hit_flash: float = 0.0
var _portrait_accent: Color = CyberUITheme.CYAN_NEON
var _portrait_box_style: StyleBoxFlat = null
var _dash_ratio: float = 1.0
var _dash_segments: int = 1
var _ult_ratio: float = 0.0
var _xp_ratio: float = 0.0
var _weapon_slot_count: int = 0
var _passive_slot_count: int = 0
var _status_refresh_accum: float = 0.0
var _last_stage_progress_drawn: float = -1.0
var _last_fever_ratio_drawn: float = -1.0
const _STATUS_REFRESH_INTERVAL_SEC: float = 0.05

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	portrait_texture.texture = PlaceholderArt.get_player_portrait()
	portrait_name_label.text = "蝴蝶忍"
	_style_arcade_hud_frames()
	bars_canvas.draw.connect(_on_bars_canvas_draw)
	orb_icon_canvas.draw.connect(_on_orb_icon_draw)
	coin_icon_canvas.draw.connect(_on_coin_icon_draw)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(_on_pause_pressed)
	if speed_button != null:
		speed_button.focus_mode = Control.FOCUS_NONE
		speed_button.pressed.connect(_on_speed_pressed)
	if not TimeManager.speed_multiplier_changed.is_connected(_on_speed_multiplier_changed):
		TimeManager.speed_multiplier_changed.connect(_on_speed_multiplier_changed)
	if not EventBus.player_damaged.is_connected(_on_player_damaged_hud):
		EventBus.player_damaged.connect(_on_player_damaged_hud)
	refresh_speed_button()
	bars_canvas.queue_redraw()
	orb_icon_canvas.queue_redraw()
	coin_icon_canvas.queue_redraw()
	_build_overlay_widgets()
	if not SaveManager.achievement_unlocked.is_connected(_on_achievement_unlocked):
		SaveManager.achievement_unlocked.connect(_on_achievement_unlocked)

func _exit_tree() -> void:
	_unbind_manager()
	_unbind_skill_controller()
	_unbind_wave_director()
	if SaveManager.achievement_unlocked.is_connected(_on_achievement_unlocked):
		SaveManager.achievement_unlocked.disconnect(_on_achievement_unlocked)
	if TimeManager.speed_multiplier_changed.is_connected(_on_speed_multiplier_changed):
		TimeManager.speed_multiplier_changed.disconnect(_on_speed_multiplier_changed)
	if EventBus.player_damaged.is_connected(_on_player_damaged_hud):
		EventBus.player_damaged.disconnect(_on_player_damaged_hud)

func _process(delta: float) -> void:
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	dt = clampf(dt, 0.0, 0.05)
	_hud_pulse += dt * 6.5
	if _hp_hit_flash > 0.0:
		_hp_hit_flash = maxf(_hp_hit_flash - dt * 3.8, 0.0)
	if _hp_trail > _hp_ratio:
		_hp_trail = maxf(_hp_trail - dt * 0.55, _hp_ratio)
	else:
		_hp_trail = _hp_ratio
	if _portrait_box_style != null:
		if _hp_hit_flash > 0.02:
			_portrait_box_style.border_color = _portrait_accent.lerp(Color(1.0, 0.22, 0.34, 1.0), _hp_hit_flash)
		elif _ult_ratio >= 0.999:
			var gp: float = 0.55 + 0.45 * sin(_hud_pulse * 1.4)
			_portrait_box_style.border_color = _portrait_accent.lerp(CyberUITheme.GOLD_NEON, gp)
		else:
			_portrait_box_style.border_color = _portrait_accent
	if _banner_timer > 0.0 and _banner_panel != null:
		_banner_timer = maxf(_banner_timer - dt, 0.0)
		var alpha: float = clampf(_banner_timer / 0.45, 0.0, 1.0) if _banner_timer < 0.45 else 1.0
		_banner_panel.modulate.a = alpha
		if _banner_timer <= 0.001:
			_banner_panel.visible = false
			_layout_top_center_bars()
	_tick_achievement_toast(dt)
	if _boss_hp_trail > _boss_hp_ratio:
		_boss_hp_trail = maxf(_boss_hp_trail - dt * 0.45, _boss_hp_ratio)
	else:
		_boss_hp_trail = _boss_hp_ratio
	_status_refresh_accum += dt
	var need_fast_refresh: bool = (
		_hp_hit_flash > 0.01
		or absf(_hp_trail - _hp_ratio) > 0.002
		or absf(_boss_hp_trail - _boss_hp_ratio) > 0.002
	)
	if need_fast_refresh or _status_refresh_accum >= _STATUS_REFRESH_INTERVAL_SEC:
		_status_refresh_accum = 0.0
		refresh_status()

## 绑定主角、单局运行态、LevelUpManager 与可选的 SkillController，并立即同步状态条、构筑图标与主动技能槽。
func bind(
	p_player: PlayerController,
	p_run_state: RunState,
	p_level_up_manager: LevelUpManager,
	p_skill_controller: SkillController = null
) -> void:
	_unbind_manager()
	_player = p_player
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager
	if _level_up_manager != null:
		if not _level_up_manager.build_changed.is_connected(refresh_build_icons):
			_level_up_manager.build_changed.connect(refresh_build_icons)
		if not _level_up_manager.xp_changed.is_connected(_on_xp_changed):
			_level_up_manager.xp_changed.connect(_on_xp_changed)
	bind_skill_controller(p_skill_controller)
	refresh_build_icons()
	refresh_status()

## 单独绑定或更换主动技能控制器并重建 Q / E 技能槽显示。
func bind_skill_controller(p_skill_controller: SkillController) -> void:
	_unbind_skill_controller()
	_skill_controller = p_skill_controller
	if _skill_controller != null:
		if not _skill_controller.skills_changed.is_connected(refresh_skill_slots):
			_skill_controller.skills_changed.connect(refresh_skill_slots)
	refresh_skill_slots()

## 绑定波次导演，用于渲染顶部关卡进度条、阶段名称、精英节点标记并订阅怪潮包提醒。
func bind_wave_director(p_wave_director: WaveDirector) -> void:
	_unbind_wave_director()
	_wave_director = p_wave_director
	if _wave_director != null and not _wave_director.swarm_wave_triggered.is_connected(_on_swarm_wave_triggered):
		_wave_director.swarm_wave_triggered.connect(_on_swarm_wave_triggered)
	_refresh_stage_and_boss_bars()

## 返回当前右上角成就解锁 Toast 是否可见（供测试验证）。
func is_achievement_toast_visible() -> bool:
	return _toast_active and _toast_panel != null and _toast_panel.visible

## 返回成就 Toast 队列中尚未展示的数量（供测试验证）。
func get_achievement_toast_queue_size() -> int:
	return _toast_queue.size()

## 绑定局内突发事件导演，实时在顶部展示当前随机事件进度与倒计时。
func bind_event_director(p_event_director: ArenaEventDirector) -> void:
	_event_director = p_event_director
	_refresh_stage_and_boss_bars()

## 绑定狂热时间系统（FeverSystem），渲染左下/左上狂热热度条与 Fever 霓虹边缘框。
func bind_fever_system(p_fever: FeverSystem) -> void:
	_fever_system = p_fever
	_refresh_stage_and_boss_bars()

## 绑定武器控制器，用于在左上角紧凑展示已持有关键自动绝技与 S03 名刀司命的实时冷却状态。
func bind_weapon_controller(p_weapon_controller: WeaponController) -> void:
	_weapon_controller = p_weapon_controller
	_refresh_auto_skill_cd_strip()

## 返回当前左上角展示的自动绝技冷却胶囊数量（供单元测试验证）。
func get_auto_skill_cd_count() -> int:
	return _auto_skill_cd_visible_count

## 返回当前 Fever 状态标签文本（供测试验证）。
func get_fever_label_text() -> String:
	return _fever_label.text if _fever_label != null else ""

## 返回当前 Boss 失衡条标签文本（供测试验证）。
func get_boss_stagger_text() -> String:
	return _boss_stagger_label.text if _boss_stagger_label != null else ""

## 更新左上角当前出战角色的头像、名称与霓虹主题边框颜色（兼容多角色切换）。
func set_character_identity(portrait: Texture2D, display_name: String) -> void:
	if portrait_texture != null and portrait != null:
		portrait_texture.texture = portrait
	if portrait_name_label != null and not display_name.is_empty():
		portrait_name_label.text = display_name
	var cfg: Dictionary = RunConfig.get_character_config(RunConfig.selected_character)
	_portrait_accent = cfg.get("accent", CyberUITheme.CYAN_NEON) as Color
	if _portrait_box_style != null:
		_portrait_box_style.border_color = _portrait_accent

func _style_arcade_hud_frames() -> void:
	var portrait_box: Panel = get_node_or_null(^"Root/TopLeft/MainRow/PortraitWrap/PortraitBox") as Panel
	if portrait_box != null:
		var psb: StyleBoxFlat = StyleBoxFlat.new()
		psb.bg_color = Color(0.05, 0.06, 0.13, 0.94)
		psb.border_color = _portrait_accent
		psb.border_width_left = 3
		psb.border_width_top = 3
		psb.border_width_right = 3
		psb.border_width_bottom = 5
		psb.corner_radius_top_left = 4
		psb.corner_radius_top_right = 14
		psb.corner_radius_bottom_right = 4
		psb.corner_radius_bottom_left = 14
		psb.shadow_color = Color(0.02, 0.02, 0.05, 0.85)
		psb.shadow_size = 4
		psb.shadow_offset = Vector2(3.0, 3.0)
		_portrait_box_style = psb
		portrait_box.add_theme_stylebox_override(&"panel", psb)
	var dash_slot: Panel = get_node_or_null(^"Root/TopLeft/MainRow/DashWrap/DashSlot") as Panel
	if dash_slot != null:
		var dsb: StyleBoxFlat = StyleBoxFlat.new()
		dsb.bg_color = Color(0.05, 0.07, 0.14, 0.94)
		dsb.border_color = Color(0.28, 0.90, 1.0, 0.92)
		dsb.set_border_width_all(2)
		dsb.border_width_bottom = 4
		dsb.corner_radius_top_left = 4
		dsb.corner_radius_top_right = 10
		dsb.corner_radius_bottom_right = 4
		dsb.corner_radius_bottom_left = 10
		dash_slot.add_theme_stylebox_override(&"panel", dsb)

func _on_player_damaged_hud(_amount: float, _remaining_hp: float, _source_id: StringName) -> void:
	_hp_hit_flash = 1.0
	if bars_canvas != null:
		bars_canvas.queue_redraw()

## 设置当前存活的终局 Boss（支持一关暴走奶龙 / DDL、二关月半猫与三关圆头耄耋；传 null 隐藏 Boss 血条）。
func set_active_boss(boss: EnemyBase) -> void:
	_active_boss = boss
	if _active_boss != null and is_instance_valid(_active_boss):
		_boss_hp_ratio = _query_boss_hp_ratio(_active_boss)
		_boss_hp_trail = _boss_hp_ratio
		if _boss_name_label != null:
			_boss_name_label.text = "👑 " + _query_boss_display_name(_active_boss)
	else:
		_boss_hp_ratio = 0.0
		_boss_hp_trail = 0.0
	_refresh_stage_and_boss_bars()

## 重建左上角冲刺框右侧的主动战术技能槽（Q / E，自动复用 res://assets/art/cards/ 梗图）。
func refresh_skill_slots() -> void:
	if skill_slots_row == null:
		return
	for child: Node in skill_slots_row.get_children():
		child.free()
	_skill_slot_views.clear()
	if _skill_controller == null:
		return
	var count: int = _skill_controller.get_slot_count()
	for i: int in range(count):
		var snap: Dictionary = _skill_controller.get_slot_snapshot(i)
		if snap.is_empty():
			continue
		var view: _SkillSlotView = _create_skill_slot_view(i, snap)
		_skill_slot_views.append(view)
	_refresh_skill_slot_states()
	_refresh_ult_and_synergies()

## 返回当前左上角已渲染的主动技能槽数量（不含冲刺槽，正常为 2：Q / E）。
func get_displayed_skill_slot_count() -> int:
	return _skill_slot_views.size()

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
			var badge: String = ("★" + _to_roman(lv)) if evolved else _to_roman(lv)
			var w_title: String = wpn.display_name if not wpn.display_name.is_empty() else String(wpn.id)
			var evo_tag: String = " [已超进化]" if evolved else (" [满级可超进化]" if lv >= wpn.max_level else "")
			var tip: String = "%s  Lv.%d%s" % [w_title, lv, evo_tag]
			item_strip.add_child(_create_icon_tile(icon_tex, badge, rarity, 36, tip, evolved))
			_weapon_slot_count += 1

	if _level_up_manager != null:
		var passives: Array[Dictionary] = _level_up_manager.get_hud_passive_entries()
		for item: Dictionary in passives:
			var icon_tex: Texture2D = item.get("icon", null) as Texture2D
			var stacks: int = int(item.get("stacks", 1))
			var rarity: int = int(item.get("rarity", 0))
			var p_name: String = String(item.get("title", String(item.get("id", "遗物"))))
			var tip: String = "%s  ×%d" % [p_name, stacks]
			item_strip.add_child(_create_icon_tile(icon_tex, "×%d" % stacks, rarity, 34, tip))
			_passive_slot_count += 1

func _set_label_text(lbl: Label, txt: String) -> void:
	if lbl != null and lbl.text != txt:
		lbl.text = txt

## 刷新血条、黄分段冲刺/奥义条、经验条、冲刺槽遮罩、右上计时器、左下资源数字与顶部进度/Boss 血条。
func refresh_status() -> void:
	if bars_canvas == null:
		return
	if _player != null and is_instance_valid(_player):
		var max_hp: float = maxf(_player.max_hp, 1.0)
		_hp_ratio = clampf(_player.current_hp / max_hp, 0.0, 1.0)
		_shield_ratio = clampf(_player.temp_shield_hp / max_hp, 0.0, 0.70)
		if _player.temp_shield_hp > 0.5:
			_set_label_text(hp_label, "%d/%d (+%d)" % [int(ceilf(_player.current_hp)), int(roundf(max_hp)), int(roundf(_player.temp_shield_hp))])
		else:
			_set_label_text(hp_label, "%d/%d" % [int(ceilf(_player.current_hp)), int(roundf(max_hp))])

		_dash_segments = maxi(_player.max_dash_charges, 1)
		var eff_cd: float = maxf(_player.get_effective_dash_cooldown(), 0.01)
		var partial_charge: float = 0.0
		if _player.current_dash_charges < _dash_segments:
			partial_charge = clampf(1.0 - (_player.dash_cooldown_remaining / eff_cd), 0.0, 1.0)
		_dash_ratio = clampf((float(_player.current_dash_charges) + partial_charge) / float(_dash_segments), 0.0, 1.0)

		_set_label_text(dash_charge_label, str(_player.current_dash_charges))
		if _player.current_dash_charges <= 0:
			var cd_ratio: float = clampf(_player.dash_cooldown_remaining / eff_cd, 0.0, 1.0)
			dash_cd_mask.visible = true
			dash_cd_mask.anchor_top = 1.0 - cd_ratio
			dash_cd_mask.anchor_bottom = 1.0
			dash_cd_label.visible = true
			_set_label_text(dash_cd_label, "%.1fs" % _player.dash_cooldown_remaining)
			dash_glyph_label.modulate = Color(0.58, 0.62, 0.70, 0.85)
		else:
			dash_cd_mask.visible = false
			dash_cd_label.visible = false
			dash_glyph_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if _run_state != null:
		_ult_ratio = clampf(_run_state.ult_energy / GrazeSystem.MAX_ULT_ENERGY, 0.0, 1.0)
		var req_xp: int = maxi(LevelUpManager.get_required_xp(_run_state.level), 1)
		_xp_ratio = clampf(float(_run_state.exp) / float(req_xp), 0.0, 1.0)
		_set_label_text(xp_label, "Lv.%d  %d/%d" % [_run_state.level, _run_state.exp, req_xp])

		var total_sec: int = maxi(int(floorf(_run_state.elapsed_sec)), 0)
		var minutes: int = total_sec / 60
		var seconds: int = total_sec % 60
		_set_label_text(timer_label, "%02d:%02d" % [minutes, seconds])
		_set_label_text(coin_count_label, "×%d" % _run_state.gold)
		if _voucher_label != null:
			var v_cnt: int = _run_state.black_market_free_vouchers
			_voucher_label.visible = v_cnt > 0
			if v_cnt > 0:
				_set_label_text(_voucher_label, "  🎫×%d" % v_cnt)

	if _level_up_manager != null:
		_set_label_text(total_exp_label, "经验存量 %d" % _level_up_manager.total_xp_earned)
		_set_label_text(orb_count_label, "×%d" % _level_up_manager.orbs_collected)

	_refresh_skill_slot_states()
	_refresh_ult_and_synergies()
	_refresh_auto_skill_cd_strip()
	_refresh_stage_and_boss_bars()
	var pause_txt: String = "▶" if TimeManager.is_paused() else "II"
	if pause_button.text != pause_txt:
		pause_button.text = pause_txt
	bars_canvas.queue_redraw()

## 返回当前顶排渲染的武器图标数量（供测试校验）。
func get_displayed_weapon_count() -> int:
	return _weapon_slot_count

## 返回当前顶排渲染的遗物与强化图标数量（供测试校验）。
func get_displayed_passive_count() -> int:
	return _passive_slot_count

## 返回左下角黑市免单券徽章当前文本（未持有时返回空串，供测试校验）。
func get_voucher_badge_text() -> String:
	if _voucher_label != null and _voucher_label.visible:
		return _voucher_label.text.strip_edges()
	return ""

## 返回成就解锁 Toast 的顶部偏移像素（供测试校验与事件滑入条无重叠）。
func get_achievement_toast_top_offset() -> float:
	return _toast_panel.offset_top if _toast_panel != null else 0.0

func _create_icon_tile(icon_tex: Texture2D, badge_text: String, rarity: int, tile_size: int, tooltip_text: String = "", is_evolved: bool = false) -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(float(tile_size), float(tile_size))
	frame.mouse_filter = Control.MOUSE_FILTER_PASS if not tooltip_text.is_empty() else Control.MOUSE_FILTER_IGNORE
	if not tooltip_text.is_empty():
		frame.mouse_entered.connect(func() -> void: _show_tooltip(tooltip_text, frame.global_position + Vector2(0.0, float(tile_size) + 8.0)))
		frame.mouse_exited.connect(_hide_tooltip)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.11, 0.06, 0.96) if is_evolved else Color(0.07, 0.09, 0.16, 0.95)
	style.border_color = Color(1.0, 0.88, 0.24, 1.0) if is_evolved else _RARITY_BORDERS[clampi(rarity, 0, _RARITY_BORDERS.size() - 1)]
	style.set_border_width_all(3 if is_evolved else 2)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 7
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 7
	if is_evolved:
		style.shadow_color = Color(1.0, 0.82, 0.20, 0.65)
		style.shadow_size = 5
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
	# 1. 顶部赛博霓虹渐变 HP 血条 + 白色扣血残影 + 受击红闪 + 粉青护盾叠层
	var hp_rect: Rect2 = Rect2(0.0, 2.0, w, 30.0)
	bars_canvas.draw_rect(hp_rect, Color(0.08, 0.10, 0.16, 0.94), true)
	var hp_inner_w: float = maxf(hp_rect.size.x - 4.0, 0.0)
	if _hp_trail > _hp_ratio + 0.004:
		var trail_w: float = hp_inner_w * clampf(_hp_trail, 0.0, 1.0)
		bars_canvas.draw_rect(Rect2(hp_rect.position.x + 2.0, hp_rect.position.y + 2.0, trail_w, hp_rect.size.y - 4.0), Color(1.0, 0.92, 0.90, 0.84), true)
	var hp_base_col: Color = Color(0.24, 0.94, 0.56, 1.0) if _hp_ratio > 0.35 else Color(1.0, 0.30, 0.36, 1.0)
	var hp_hi_col: Color = Color(0.56, 1.0, 0.82, 0.68) if _hp_ratio > 0.35 else Color(1.0, 0.68, 0.56, 0.68)
	if _hp_hit_flash > 0.02:
		hp_base_col = hp_base_col.lerp(Color(1.0, 0.24, 0.34, 1.0), _hp_hit_flash)
		hp_hi_col = hp_hi_col.lerp(Color(1.0, 0.95, 0.95, 0.92), _hp_hit_flash)
	_draw_bar(hp_rect, _hp_ratio, Color(0.0, 0.0, 0.0, 0.0), hp_base_col, hp_hi_col, 3.0)
	if _hp_ratio > 0.05:
		var fill_sub: Rect2 = Rect2(hp_rect.position.x + 2.0, hp_rect.position.y + 2.0, hp_inner_w * _hp_ratio, hp_rect.size.y - 4.0)
		CyberUITheme.draw_neon_sheen(bars_canvas, fill_sub, _hud_pulse * 0.35, Color(1.0, 1.0, 1.0, 0.20), 2.8)
	# 临时护盾能量条（亮青粉玻璃覆盖于血条下缘/右侧）
	if _shield_ratio > 0.005:
		var sh_w: float = hp_inner_w * clampf(_shield_ratio, 0.0, 1.0)
		var sh_rect: Rect2 = Rect2(hp_rect.position.x + 2.0, hp_rect.position.y + 2.0, sh_w, 6.0)
		bars_canvas.draw_rect(sh_rect, Color(0.36, 0.94, 1.0, 0.92), true)
		bars_canvas.draw_rect(Rect2(hp_rect.position.x + 2.0, hp_rect.end.y - 7.0, sh_w, 4.0), Color(1.0, 0.42, 0.84, 0.88), true)
	if _hp_hit_flash > 0.02:
		bars_canvas.draw_rect(hp_rect, Color(1.0, 0.26, 0.36, _hp_hit_flash), false, 3.5)

	# 2. 中间黄色分段冲刺充能 / 奥义能量条（满能时金色脉冲边框呼吸）
	var energy_rect: Rect2 = Rect2(0.0, 39.0, w - 6.0, 15.0)
	var ult_full: bool = _ult_ratio >= 0.999
	var energy_fill: Color = Color(1.0, 0.88, 0.22, 1.0)
	if ult_full:
		var pulse_g: float = 0.5 + 0.5 * sin(_hud_pulse * 1.6)
		energy_fill = energy_fill.lerp(Color(1.0, 0.98, 0.62, 1.0), pulse_g * 0.65)
	_draw_bar(energy_rect, _dash_ratio, Color(0.14, 0.12, 0.08, 0.94), energy_fill, Color(1.0, 0.96, 0.68, 0.72), 2.5)
	if _ult_ratio > 0.005:
		var ult_w: float = (energy_rect.size.x - 4.0) * _ult_ratio
		var ult_col: Color = Color(1.0, 0.92, 0.24, 1.0) if ult_full else Color(1.0, 0.48, 0.14, 0.98)
		bars_canvas.draw_rect(Rect2(energy_rect.position.x + 2.0, energy_rect.end.y - 5.5, ult_w, 3.5), ult_col, true)
	if ult_full:
		var glow_a: float = 0.55 + 0.45 * sin(_hud_pulse * 1.8)
		bars_canvas.draw_rect(energy_rect.grow(1.5), Color(1.0, 0.88, 0.24, glow_a), false, 2.8)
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
	_draw_bar(xp_rect, _xp_ratio, Color(0.10, 0.07, 0.17, 0.94), Color(0.75, 0.28, 1.0, 1.0), Color(0.92, 0.64, 1.0, 0.66), 2.5)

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

func _on_speed_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_click", 0.05, -1.0, 0.03)
	var next_mult: float = TimeManager.toggle_double_speed()
	refresh_speed_button()
	if next_mult >= 1.99:
		show_banner("⚡ 已开启 2× 二倍速战斗模式（按 X 或点击按钮恢复）", Color(1.0, 0.84, 0.24, 1.0), 1.8)
	else:
		show_banner("▶ 已恢复 1× 标准战斗速度", Color(0.32, 0.94, 1.0, 1.0), 1.5)
	speed_button_pressed.emit(next_mult)

func _on_speed_multiplier_changed(_new_mult: float) -> void:
	refresh_speed_button()

## 同步右上角 1× / ⚡2× 倍速切换按钮的文字与赛博霓虹高亮样式。
func refresh_speed_button() -> void:
	if speed_button == null:
		return
	var is_fast: bool = TimeManager.is_double_speed()
	speed_button.text = "⚡2×" if is_fast else "1×"
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.set_corner_radius_all(12)
	normal_sb.set_border_width_all(2)
	normal_sb.border_width_bottom = 4
	if is_fast:
		normal_sb.bg_color = Color(0.96, 0.56, 0.08, 0.96)
		normal_sb.border_color = Color(1.0, 0.94, 0.42, 1.0)
		speed_button.add_theme_color_override(&"font_color", Color(0.06, 0.04, 0.02, 1.0))
	else:
		normal_sb.bg_color = Color(0.08, 0.11, 0.20, 0.90)
		normal_sb.border_color = Color(0.34, 0.88, 1.0, 0.90)
		speed_button.add_theme_color_override(&"font_color", Color(0.94, 0.98, 1.0, 1.0))
	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = normal_sb.bg_color.lightened(0.16)
	speed_button.add_theme_stylebox_override(&"normal", normal_sb)
	speed_button.add_theme_stylebox_override(&"hover", hover_sb)
	speed_button.add_theme_stylebox_override(&"pressed", hover_sb)

## 返回右上角 1× / 2× 倍速按钮引用（供测试验证）。
func get_speed_button() -> Button:
	return speed_button

func _create_skill_slot_view(slot_index: int, snap: Dictionary) -> _SkillSlotView:
	var wrap: Control = Control.new()
	wrap.name = "SkillWrap_%d" % (slot_index + 1)
	wrap.custom_minimum_size = Vector2(76.0, 76.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_slots_row.add_child(wrap)

	var title_lbl: Label = Label.new()
	title_lbl.position = Vector2(-4.0, -15.0)
	title_lbl.size = Vector2(84.0, 16.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = str(snap.get("title", ""))
	title_lbl.add_theme_font_size_override(&"font_size", 11)
	title_lbl.add_theme_color_override(&"font_color", Color(0.94, 0.97, 1.0, 0.96))
	title_lbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.06, 1.0))
	title_lbl.add_theme_constant_override(&"outline_size", 3)
	wrap.add_child(title_lbl)

	var panel: Panel = Panel.new()
	panel.name = "SkillSlot_%s" % str(snap.get("id", slot_index))
	panel.position = Vector2.ZERO
	panel.size = Vector2(76.0, 76.0)
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.14, 0.95)
	style.border_color = Color(0.86, 0.91, 0.98, 0.90)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override(&"panel", style)
	wrap.add_child(panel)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 3.0
	icon_rect.offset_top = 3.0
	icon_rect.offset_right = -3.0
	icon_rect.offset_bottom = -18.0
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = snap.get("icon", null) as Texture2D
	panel.add_child(icon_rect)

	var key_bg: ColorRect = ColorRect.new()
	key_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	key_bg.offset_top = -18.0
	key_bg.color = Color(0.05, 0.06, 0.10, 0.92)
	key_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(key_bg)

	var key_lbl: Label = Label.new()
	key_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	key_lbl.offset_top = -18.0
	key_lbl.offset_bottom = -1.0
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_lbl.text = str(snap.get("key_label", ""))
	key_lbl.add_theme_font_size_override(&"font_size", 12)
	key_lbl.add_theme_color_override(&"font_color", Color(0.95, 0.97, 1.0, 0.96))
	panel.add_child(key_lbl)

	var cd_mask: ColorRect = ColorRect.new()
	cd_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_mask.color = Color(0.03, 0.04, 0.08, 0.72)
	cd_mask.visible = false
	cd_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(cd_mask)

	var active_bar: ColorRect = ColorRect.new()
	active_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	active_bar.offset_left = 2.0
	active_bar.offset_top = 2.0
	active_bar.offset_right = -2.0
	active_bar.offset_bottom = 7.0
	active_bar.visible = false
	active_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(active_bar)

	var active_lbl: Label = Label.new()
	active_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_lbl.offset_bottom = -16.0
	active_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	active_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	active_lbl.visible = false
	active_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_lbl.add_theme_font_size_override(&"font_size", 18)
	active_lbl.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.05, 1.0))
	active_lbl.add_theme_constant_override(&"outline_size", 5)
	panel.add_child(active_lbl)

	var cd_lbl: Label = Label.new()
	cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_lbl.offset_bottom = -14.0
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.visible = false
	cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_lbl.add_theme_font_size_override(&"font_size", 18)
	cd_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.95, 0.68, 1.0))
	cd_lbl.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.05, 1.0))
	cd_lbl.add_theme_constant_override(&"outline_size", 5)
	panel.add_child(cd_lbl)

	var view: _SkillSlotView = _SkillSlotView.new()
	view.slot_index = slot_index
	view.panel = panel
	view.panel_style = style
	view.title_label = title_lbl
	view.icon_rect = icon_rect
	view.key_label = key_lbl
	view.active_bar = active_bar
	view.active_label = active_lbl
	view.cd_mask = cd_mask
	view.cd_label = cd_lbl
	return view

func _refresh_skill_slot_states() -> void:
	if _skill_controller == null:
		return
	for view: _SkillSlotView in _skill_slot_views:
		var snap: Dictionary = _skill_controller.get_slot_snapshot(view.slot_index)
		if snap.is_empty():
			continue
		var accent: Color = snap.get("accent_color", Color.WHITE) as Color
		var is_active: bool = bool(snap.get("is_active", false))
		var cd_rem: float = float(snap.get("cooldown_remaining", 0.0))
		var cd_total: float = maxf(float(snap.get("cooldown", 1.0)), 0.01)
		var dur_rem: float = float(snap.get("duration_remaining", 0.0))
		var dur_total: float = maxf(float(snap.get("duration", 1.0)), 0.01)

		if is_active:
			view.panel_style.border_color = accent
			view.panel_style.set_border_width_all(3)
			view.icon_rect.modulate = Color(1.18, 1.18, 1.18, 1.0)
			view.active_bar.visible = true
			view.active_bar.color = accent
			view.active_bar.anchor_right = clampf(dur_rem / dur_total, 0.0, 1.0)
			view.active_label.visible = true
			view.active_label.text = "%.1fs" % dur_rem
			view.active_label.add_theme_color_override(&"font_color", accent.lightened(0.25))
			view.cd_mask.visible = false
			view.cd_label.visible = false
		elif cd_rem > 0.001:
			view.panel_style.border_color = Color(0.45, 0.50, 0.58, 0.85)
			view.panel_style.set_border_width_all(2)
			view.icon_rect.modulate = Color(0.48, 0.52, 0.58, 0.90)
			view.active_bar.visible = false
			view.active_label.visible = false
			view.cd_mask.visible = true
			view.cd_mask.anchor_top = 1.0 - clampf(cd_rem / cd_total, 0.0, 1.0)
			view.cd_mask.anchor_bottom = 1.0
			view.cd_label.visible = true
			view.cd_label.text = "%.1fs" % cd_rem
		else:
			view.panel_style.border_color = Color(0.86, 0.91, 0.98, 0.92)
			view.panel_style.set_border_width_all(2)
			view.icon_rect.modulate = Color.WHITE
			view.active_bar.visible = false
			view.active_label.visible = false
			view.cd_mask.visible = false
			view.cd_label.visible = false

func _unbind_skill_controller() -> void:
	if _skill_controller == null or not is_instance_valid(_skill_controller):
		_skill_controller = null
		return
	if _skill_controller.skills_changed.is_connected(refresh_skill_slots):
		_skill_controller.skills_changed.disconnect(refresh_skill_slots)
	_skill_controller = null

func _unbind_manager() -> void:
	if _level_up_manager == null or not is_instance_valid(_level_up_manager):
		_level_up_manager = null
		return
	if _level_up_manager.build_changed.is_connected(refresh_build_icons):
		_level_up_manager.build_changed.disconnect(refresh_build_icons)
	if _level_up_manager.xp_changed.is_connected(_on_xp_changed):
		_level_up_manager.xp_changed.disconnect(_on_xp_changed)
	_level_up_manager = null

func _unbind_wave_director() -> void:
	if _wave_director == null or not is_instance_valid(_wave_director):
		_wave_director = null
		return
	if _wave_director.swarm_wave_triggered.is_connected(_on_swarm_wave_triggered):
		_wave_director.swarm_wave_triggered.disconnect(_on_swarm_wave_triggered)
	_wave_director = null

func _on_swarm_wave_triggered(title: String, count: int) -> void:
	show_banner("⚡ 怪潮来袭 · %s ×%d" % [title, count], Color(1.0, 0.34, 0.72, 1.0), 2.0)

## 绑定羁绊管理器以在左上角实时展示已激活羁绊。
func bind_synergy_manager(p_synergy_manager: SynergyManager) -> void:
	_synergy_manager = p_synergy_manager
	_refresh_ult_and_synergies()

## 顶部弹出非模态赛博事件播报横幅（波次切换/怪潮包/精英登场/Boss 预警/贩卖机/全图磁铁）。
func show_banner(text: String, accent: Color = Color(0.32, 0.96, 1.0, 1.0), duration_sec: float = 2.4) -> void:
	if _banner_panel == null or _banner_label == null:
		return
	_banner_label.text = text
	var style: StyleBoxFlat = _banner_panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	if style != null:
		style.border_color = accent
	_banner_label.add_theme_color_override(&"font_color", accent.lightened(0.35))
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	_banner_timer = maxf(duration_sec, 0.5)
	_layout_top_center_bars()

func _build_overlay_widgets() -> void:
	var root_node: Control = get_node_or_null(^"Root") as Control
	if root_node == null:
		return

	# 1. 武器/遗物悬停 Tooltip
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "ItemTooltip"
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.z_index = 40
	var tip_style: StyleBoxFlat = StyleBoxFlat.new()
	tip_style.bg_color = Color(0.06, 0.08, 0.14, 0.95)
	tip_style.border_color = Color(0.32, 0.88, 1.0, 0.90)
	tip_style.set_border_width_all(2)
	tip_style.set_corner_radius_all(6)
	tip_style.content_margin_left = 10.0
	tip_style.content_margin_right = 10.0
	tip_style.content_margin_top = 6.0
	tip_style.content_margin_bottom = 6.0
	_tooltip_panel.add_theme_stylebox_override(&"panel", tip_style)
	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override(&"font_size", 14)
	_tooltip_label.add_theme_color_override(&"font_color", Color(0.95, 0.98, 1.0, 1.0))
	_tooltip_panel.add_child(_tooltip_label)
	root_node.add_child(_tooltip_panel)

	# 2. 奥义满槽呼吸提示（左上角状态栏下方）
	_ult_ready_badge = Label.new()
	_ult_ready_badge.name = "UltReadyBadge"
	_ult_ready_badge.visible = false
	_ult_ready_badge.position = Vector2(22.0, 162.0)
	_ult_ready_badge.text = "⚡ [R] 觉醒奥义已就绪！"
	_ult_ready_badge.add_theme_font_size_override(&"font_size", 16)
	_ult_ready_badge.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.28, 1.0))
	_ult_ready_badge.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.02, 1.0))
	_ult_ready_badge.add_theme_constant_override(&"outline_size", 4)
	root_node.add_child(_ult_ready_badge)

	# 3. 激活羁绊紧凑提示
	_synergy_label = Label.new()
	_synergy_label.name = "SynergyLabel"
	_synergy_label.visible = false
	_synergy_label.position = Vector2(22.0, 188.0)
	_synergy_label.add_theme_font_size_override(&"font_size", 13)
	_synergy_label.add_theme_color_override(&"font_color", Color(0.64, 0.94, 1.0, 0.94))
	_synergy_label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.05, 0.09, 1.0))
	_synergy_label.add_theme_constant_override(&"outline_size", 3)
	root_node.add_child(_synergy_label)

	# 4. 顶部居中：关卡进度轨道（精英节点 + Boss 终点）
	_stage_panel = PanelContainer.new()
	_stage_panel.name = "StageProgressPanel"
	_stage_panel.visible = false
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage_panel.offset_left = -275.0
	_stage_panel.offset_right = 275.0
	_stage_panel.offset_top = 12.0
	_stage_panel.offset_bottom = 68.0
	var st_style: StyleBoxFlat = StyleBoxFlat.new()
	st_style.bg_color = Color(0.06, 0.07, 0.13, 0.84)
	st_style.border_color = Color(0.32, 0.78, 0.96, 0.76)
	st_style.set_border_width_all(2)
	st_style.set_corner_radius_all(8)
	st_style.content_margin_left = 12.0
	st_style.content_margin_right = 12.0
	st_style.content_margin_top = 5.0
	st_style.content_margin_bottom = 6.0
	_stage_panel_style = st_style
	_stage_panel.add_theme_stylebox_override(&"panel", st_style)
	var st_vbox: VBoxContainer = VBoxContainer.new()
	st_vbox.add_theme_constant_override(&"separation", 4)
	st_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_panel.add_child(st_vbox)

	var st_header: HBoxContainer = HBoxContainer.new()
	st_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vbox.add_child(st_header)
	_stage_title_label = Label.new()
	_stage_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_title_label.add_theme_font_size_override(&"font_size", 13)
	_stage_title_label.add_theme_color_override(&"font_color", Color(0.92, 0.97, 1.0, 0.98))
	_stage_title_label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.06, 1.0))
	_stage_title_label.add_theme_constant_override(&"outline_size", 3)
	st_header.add_child(_stage_title_label)
	_stage_pct_label = Label.new()
	_stage_pct_label.add_theme_font_size_override(&"font_size", 13)
	_stage_pct_label.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.36, 1.0))
	_stage_pct_label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.06, 1.0))
	_stage_pct_label.add_theme_constant_override(&"outline_size", 3)
	st_header.add_child(_stage_pct_label)

	_stage_threat_label = Label.new()
	_stage_threat_label.add_theme_font_size_override(&"font_size", 13)
	_stage_threat_label.add_theme_color_override(&"font_color", Color(0.28, 0.94, 1.0, 1.0))
	_stage_threat_label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.06, 1.0))
	_stage_threat_label.add_theme_constant_override(&"outline_size", 3)
	_stage_threat_label.text = " | 威胁 Lv.1 (x1.00)"
	st_header.add_child(_stage_threat_label)

	_stage_canvas = Control.new()
	_stage_canvas.custom_minimum_size = Vector2(510.0, 18.0)
	_stage_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_canvas.draw.connect(_on_stage_canvas_draw)
	st_vbox.add_child(_stage_canvas)
	root_node.add_child(_stage_panel)

	# 5. 顶部居中：终局 Boss 专属血条
	_boss_panel = PanelContainer.new()
	_boss_panel.name = "BossBarPanel"
	_boss_panel.visible = false
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -280.0
	_boss_panel.offset_right = 280.0
	_boss_panel.offset_top = 10.0
	_boss_panel.offset_bottom = 106.0
	var boss_style: StyleBoxFlat = StyleBoxFlat.new()
	boss_style.bg_color = Color(0.11, 0.04, 0.10, 0.92)
	boss_style.border_color = Color(1.0, 0.24, 0.56, 0.96)
	boss_style.set_border_width_all(2)
	boss_style.set_corner_radius_all(8)
	boss_style.content_margin_left = 14.0
	boss_style.content_margin_right = 14.0
	boss_style.content_margin_top = 6.0
	boss_style.content_margin_bottom = 8.0
	_boss_panel.add_theme_stylebox_override(&"panel", boss_style)
	var b_vbox: VBoxContainer = VBoxContainer.new()
	b_vbox.add_theme_constant_override(&"separation", 4)
	b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(b_vbox)

	var b_header: HBoxContainer = HBoxContainer.new()
	b_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vbox.add_child(b_header)
	_boss_name_label = Label.new()
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_label.text = "👑 " + EnemyBossDDL.BOSS_DISPLAY_NAME
	_boss_name_label.add_theme_font_size_override(&"font_size", 16)
	_boss_name_label.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.36, 1.0))
	_boss_name_label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.02, 0.05, 1.0))
	_boss_name_label.add_theme_constant_override(&"outline_size", 4)
	b_header.add_child(_boss_name_label)
	_boss_phase_label = Label.new()
	_boss_phase_label.text = "P1 审核中"
	_boss_phase_label.add_theme_font_size_override(&"font_size", 14)
	_boss_phase_label.add_theme_color_override(&"font_color", Color(1.0, 0.45, 0.66, 1.0))
	_boss_phase_label.add_theme_color_override(&"font_outline_color", Color(0.06, 0.02, 0.05, 1.0))
	_boss_phase_label.add_theme_constant_override(&"outline_size", 4)
	b_header.add_child(_boss_phase_label)

	_boss_hp_canvas = Control.new()
	_boss_hp_canvas.custom_minimum_size = Vector2(520.0, 24.0)
	_boss_hp_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hp_canvas.draw.connect(_on_boss_hp_canvas_draw)
	b_vbox.add_child(_boss_hp_canvas)

	_boss_hp_text_label = Label.new()
	_boss_hp_text_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hp_text_label.add_theme_font_size_override(&"font_size", 13)
	_boss_hp_text_label.add_theme_color_override(&"font_color", Color.WHITE)
	_boss_hp_text_label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.02, 0.05, 1.0))
	_boss_hp_text_label.add_theme_constant_override(&"outline_size", 4)
	_boss_hp_canvas.add_child(_boss_hp_text_label)

	# ZZZ 风格 Boss 失衡破防条（黄色蓄满 -> 4.0s 1.4× 易伤爆发窗口）
	_boss_stagger_canvas = Control.new()
	_boss_stagger_canvas.custom_minimum_size = Vector2(520.0, 14.0)
	_boss_stagger_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_stagger_canvas.draw.connect(_on_boss_stagger_canvas_draw)
	b_vbox.add_child(_boss_stagger_canvas)

	_boss_stagger_label = Label.new()
	_boss_stagger_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_stagger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_stagger_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_stagger_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_stagger_label.add_theme_font_size_override(&"font_size", 11)
	_boss_stagger_label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.72, 1.0))
	_boss_stagger_label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.03, 0.02, 1.0))
	_boss_stagger_label.add_theme_constant_override(&"outline_size", 3)
	_boss_stagger_canvas.add_child(_boss_stagger_label)
	root_node.add_child(_boss_panel)

	# 5b. 狂热时间（Fever Time）紧凑热度条（左上角状态区下方）与全屏脉冲霓虹边
	_fever_border_canvas = Control.new()
	_fever_border_canvas.name = "FeverScreenBorder"
	_fever_border_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fever_border_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fever_border_canvas.visible = false
	_fever_border_canvas.draw.connect(_on_fever_border_draw)
	root_node.add_child(_fever_border_canvas)

	_fever_panel = PanelContainer.new()
	_fever_panel.name = "FeverMeterPanel"
	_fever_panel.visible = false
	_fever_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fever_panel.position = Vector2(22.0, 212.0)
	_fever_panel.custom_minimum_size = Vector2(238.0, 34.0)
	_fever_panel_style = StyleBoxFlat.new()
	_fever_panel_style.bg_color = Color(0.07, 0.05, 0.13, 0.86)
	_fever_panel_style.border_color = Color(1.0, 0.56, 0.18, 0.88)
	_fever_panel_style.set_border_width_all(2)
	_fever_panel_style.set_corner_radius_all(6)
	_fever_panel_style.content_margin_left = 8.0
	_fever_panel_style.content_margin_right = 8.0
	_fever_panel_style.content_margin_top = 4.0
	_fever_panel_style.content_margin_bottom = 4.0
	_fever_panel.add_theme_stylebox_override(&"panel", _fever_panel_style)
	var f_vbox: VBoxContainer = VBoxContainer.new()
	f_vbox.add_theme_constant_override(&"separation", 3)
	f_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fever_panel.add_child(f_vbox)

	_fever_label = Label.new()
	_fever_label.text = "🔥 FEVER 热度  0%"
	_fever_label.add_theme_font_size_override(&"font_size", 11)
	_fever_label.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.42, 1.0))
	_fever_label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.02, 0.04, 1.0))
	_fever_label.add_theme_constant_override(&"outline_size", 3)
	f_vbox.add_child(_fever_label)

	_fever_canvas = Control.new()
	_fever_canvas.custom_minimum_size = Vector2(218.0, 8.0)
	_fever_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fever_canvas.draw.connect(_on_fever_canvas_draw)
	f_vbox.add_child(_fever_canvas)
	root_node.add_child(_fever_panel)

	# 5c. 关键自动绝技与 S03 名刀司命实时冷却胶囊条（位于 Fever 条下方，最多紧凑展示 6 枚）
	_auto_skill_cd_row = HBoxContainer.new()
	_auto_skill_cd_row.name = "AutoSkillCooldownRow"
	_auto_skill_cd_row.visible = false
	_auto_skill_cd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_auto_skill_cd_row.position = Vector2(22.0, 254.0)
	_auto_skill_cd_row.add_theme_constant_override(&"separation", 6)
	root_node.add_child(_auto_skill_cd_row)
	_auto_skill_cd_chips.clear()
	for _ci: int in range(6):
		var chip: PanelContainer = PanelContainer.new()
		chip.visible = false
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csb: StyleBoxFlat = StyleBoxFlat.new()
		csb.bg_color = Color(0.06, 0.08, 0.14, 0.88)
		csb.border_color = Color(0.32, 0.90, 1.0, 0.90)
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(6)
		csb.content_margin_left = 7.0
		csb.content_margin_right = 7.0
		csb.content_margin_top = 3.0
		csb.content_margin_bottom = 3.0
		chip.add_theme_stylebox_override(&"panel", csb)
		var clbl: Label = Label.new()
		clbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clbl.add_theme_font_size_override(&"font_size", 11)
		clbl.add_theme_color_override(&"font_color", Color.WHITE)
		clbl.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.07, 1.0))
		clbl.add_theme_constant_override(&"outline_size", 3)
		chip.add_child(clbl)
		_auto_skill_cd_row.add_child(chip)
		_auto_skill_cd_chips.append({"panel": chip, "style": csb, "label": clbl})

	# 6. 顶部居中非模态播报横幅
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "EventBanner"
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.offset_left = -250.0
	_banner_panel.offset_right = 250.0
	_banner_panel.offset_top = 78.0
	_banner_panel.offset_bottom = 120.0
	var b_style: StyleBoxFlat = StyleBoxFlat.new()
	b_style.bg_color = Color(0.06, 0.07, 0.13, 0.90)
	b_style.border_color = Color(0.32, 0.96, 1.0, 0.95)
	b_style.set_border_width_all(2)
	b_style.set_corner_radius_all(10)
	b_style.content_margin_left = 18.0
	b_style.content_margin_right = 18.0
	b_style.content_margin_top = 6.0
	b_style.content_margin_bottom = 6.0
	_banner_panel.add_theme_stylebox_override(&"panel", b_style)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override(&"font_size", 18)
	_banner_label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.07, 1.0))
	_banner_label.add_theme_constant_override(&"outline_size", 4)
	_banner_panel.add_child(_banner_label)
	root_node.add_child(_banner_panel)

	# 7. 顶部突发随机事件状态与倒计时浮条
	_event_panel = PanelContainer.new()
	_event_panel.name = "ArenaEventPanel"
	_event_panel.visible = false
	_event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event_panel.offset_left = -260.0
	_event_panel.offset_right = 260.0
	_event_panel.offset_top = 124.0
	_event_panel.offset_bottom = 158.0
	var ev_style: StyleBoxFlat = StyleBoxFlat.new()
	ev_style.bg_color = Color(0.09, 0.05, 0.16, 0.90)
	ev_style.border_color = Color(1.0, 0.84, 0.24, 0.94)
	ev_style.set_border_width_all(2)
	ev_style.set_corner_radius_all(8)
	ev_style.content_margin_left = 14.0
	ev_style.content_margin_right = 14.0
	ev_style.content_margin_top = 4.0
	ev_style.content_margin_bottom = 4.0
	_event_panel.add_theme_stylebox_override(&"panel", ev_style)
	_event_label = Label.new()
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_event_label.add_theme_font_size_override(&"font_size", 14)
	_event_label.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.42, 1.0))
	_event_label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.02, 0.06, 1.0))
	_event_label.add_theme_constant_override(&"outline_size", 3)
	_event_panel.add_child(_event_label)
	root_node.add_child(_event_panel)

	# 8. 右上角赛博漫画风成就解锁 Toast 弹窗（支持排队展示）
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "AchievementToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.z_index = 45
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_panel.offset_left = -396.0
	_toast_panel.offset_right = -24.0
	# 下移避开 ArenaEventDirector 右侧滑入事件条（offset_top = 86..174）
	_toast_panel.offset_top = 186.0
	_toast_panel.offset_bottom = 268.0
	_toast_style = StyleBoxFlat.new()
	_toast_style.bg_color = Color(0.06, 0.05, 0.14, 0.95)
	_toast_style.border_color = CyberUITheme.GOLD_NEON
	_toast_style.border_width_left = 6
	_toast_style.border_width_top = 3
	_toast_style.border_width_right = 3
	_toast_style.border_width_bottom = 4
	_toast_style.corner_radius_top_left = 4
	_toast_style.corner_radius_top_right = 12
	_toast_style.corner_radius_bottom_right = 4
	_toast_style.corner_radius_bottom_left = 12
	_toast_style.shadow_color = CyberUITheme.HARD_SHADOW
	_toast_style.shadow_offset = Vector2(5.0, 5.0)
	_toast_style.content_margin_left = 14.0
	_toast_style.content_margin_right = 14.0
	_toast_style.content_margin_top = 8.0
	_toast_style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override(&"panel", _toast_style)

	var toast_vbox: VBoxContainer = VBoxContainer.new()
	toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_theme_constant_override(&"separation", 3)
	_toast_panel.add_child(toast_vbox)

	var toast_head: HBoxContainer = HBoxContainer.new()
	toast_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.add_child(toast_head)

	var toast_tag: Label = Label.new()
	toast_tag.text = "🏆 成就解锁"
	toast_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast_tag.add_theme_font_size_override(&"font_size", 12)
	toast_tag.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
	toast_head.add_child(toast_tag)

	_toast_reward_label = Label.new()
	_toast_reward_label.text = "+50 金币"
	_toast_reward_label.add_theme_font_size_override(&"font_size", 13)
	_toast_reward_label.add_theme_color_override(&"font_color", Color(0.36, 1.0, 0.64, 1.0))
	toast_head.add_child(_toast_reward_label)

	_toast_title_label = Label.new()
	_toast_title_label.text = "成就标题"
	_toast_title_label.add_theme_font_size_override(&"font_size", 18)
	_toast_title_label.add_theme_color_override(&"font_color", Color.WHITE)
	_toast_title_label.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
	_toast_title_label.add_theme_constant_override(&"outline_size", 4)
	toast_vbox.add_child(_toast_title_label)

	_toast_desc_label = Label.new()
	_toast_desc_label.text = "解锁说明"
	_toast_desc_label.add_theme_font_size_override(&"font_size", 12)
	_toast_desc_label.add_theme_color_override(&"font_color", Color(0.78, 0.86, 0.96, 0.92))
	toast_vbox.add_child(_toast_desc_label)
	root_node.add_child(_toast_panel)

	# 9. 左下角金币旁紧凑黑市免单券常驻徽章（持有免单券时自动显现）
	var coin_row: HBoxContainer = get_node_or_null(^"Root/BottomLeft/CoinRow") as HBoxContainer
	if coin_row != null:
		_voucher_label = Label.new()
		_voucher_label.name = "VoucherCountLabel"
		_voucher_label.visible = false
		_voucher_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_voucher_label.add_theme_font_size_override(&"font_size", 15)
		_voucher_label.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
		_voucher_label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.03, 0.02, 1.0))
		_voucher_label.add_theme_constant_override(&"outline_size", 5)
		coin_row.add_child(_voucher_label)

func _on_achievement_unlocked(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_toast_queue.append(entry)
	if not _toast_active:
		_pop_next_achievement_toast()

func _pop_next_achievement_toast() -> void:
	if _toast_queue.is_empty() or _toast_panel == null:
		_toast_active = false
		if _toast_panel != null:
			_toast_panel.visible = false
		return
	var entry: Dictionary = _toast_queue.pop_front() as Dictionary
	_toast_active = true
	_toast_timer = 3.45
	var accent: Color = entry.get("accent", CyberUITheme.GOLD_NEON) as Color
	if _toast_style != null:
		_toast_style.border_color = accent
	if _toast_title_label != null:
		_toast_title_label.text = "《%s》" % String(entry.get("title", "未知成就"))
	if _toast_reward_label != null:
		_toast_reward_label.text = "+%d 金币" % int(entry.get("reward_gold", 0))
	if _toast_desc_label != null:
		_toast_desc_label.text = String(entry.get("desc", ""))
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_panel.offset_left = -24.0
	_toast_panel.offset_right = 348.0
	AudioManager.play_sfx(&"sfx_level_up", 0.04, -2.0, 0.04)

func _tick_achievement_toast(dt: float) -> void:
	if not _toast_active or _toast_panel == null:
		return
	_toast_timer = maxf(_toast_timer - dt, 0.0)
	var total: float = 3.45
	var elapsed: float = total - _toast_timer
	var slide_t: float = 1.0
	if elapsed < 0.22:
		var u: float = clampf(elapsed / 0.22, 0.0, 1.0)
		slide_t = 1.0 - pow(1.0 - u, 3.0)
		_toast_panel.modulate.a = u
	elif _toast_timer < 0.23:
		var u_out: float = clampf(_toast_timer / 0.23, 0.0, 1.0)
		slide_t = u_out
		_toast_panel.modulate.a = u_out
	else:
		slide_t = 1.0
		_toast_panel.modulate.a = 1.0
	var x_off: float = lerpf(380.0, 0.0, slide_t)
	_toast_panel.offset_left = -396.0 + x_off
	_toast_panel.offset_right = -24.0 + x_off
	if _toast_timer <= 0.0001:
		_pop_next_achievement_toast()

func _refresh_stage_and_boss_bars() -> void:
	var boss_alive: bool = _active_boss != null and is_instance_valid(_active_boss) and _active_boss.is_alive()
	if _boss_panel != null:
		_boss_panel.visible = boss_alive
	if _stage_panel != null:
		_stage_panel.visible = (not boss_alive) and (_wave_director != null and is_instance_valid(_wave_director))
	if _event_panel != null and _event_label != null:
		var ev_txt: String = ""
		if _event_director != null and is_instance_valid(_event_director):
			# 老板查岗已有专属带头像的监控警示框（_boss_monitor_panel），避免在顶部重复堆叠相同文案
			if _event_director.get_active_event_kind() != ArenaEventDirector.EventKind.BOSS_INSPECTION:
				ev_txt = _event_director.get_active_event_hud_text()
		var race_txt: String = ""
		if _level_up_manager != null and is_instance_valid(_level_up_manager):
			var active_race: SkillRaceChallengeEntity = _level_up_manager.get_active_race_challenge()
			if active_race != null and is_instance_valid(active_race):
				race_txt = active_race.get_hud_status_text()
		var combined_txt: String = ev_txt
		if not race_txt.is_empty():
			combined_txt = race_txt if combined_txt.is_empty() else ("%s   |   %s" % [combined_txt, race_txt])
		_event_panel.visible = not combined_txt.is_empty()
		if _event_panel.visible:
			_event_label.text = combined_txt
	_layout_top_center_bars()

	if boss_alive:
		_boss_hp_ratio = _query_boss_hp_ratio(_active_boss)
		var p: int = _query_boss_phase(_active_boss)
		if _boss_name_label != null:
			_boss_name_label.text = "👑 " + _query_boss_display_name(_active_boss)
		if _boss_phase_label != null:
			_boss_phase_label.text = "🔥 P2 过载狂暴！" if p >= 2 else "P1 警戒中"
			_boss_phase_label.add_theme_color_override(
				&"font_color",
				Color(1.0, 0.30, 0.92, 1.0) if p >= 2 else Color(1.0, 0.56, 0.72, 1.0)
			)
		if _boss_hp_text_label != null:
			_boss_hp_text_label.text = "%d / %d" % [int(ceilf(_active_boss.current_hp)), int(roundf(_active_boss.max_hp))]
		if _boss_hp_canvas != null:
			_boss_hp_canvas.queue_redraw()
		if _boss_stagger_label != null and _boss_stagger_canvas != null:
			if _active_boss.is_stagger_broken():
				_boss_stagger_label.text = "💥 失衡破防 %.1fs · 1.4× 易伤爆发！" % _active_boss.stagger_broken_timer
				_boss_stagger_label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.34, 1.0))
			else:
				var st_pct: int = int(roundf(_active_boss.get_stagger_ratio() * 100.0))
				_boss_stagger_label.text = "失衡值 %d%%（满槽破防 1.4× 易伤）" % st_pct
				_boss_stagger_label.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.66, 0.96))
			_boss_stagger_canvas.queue_redraw()
	elif _stage_panel != null and _stage_panel.visible and _wave_director != null:
		if _wave_director.is_endless_mode():
			if _stage_panel_style != null:
				_stage_panel_style.bg_color = Color(0.11, 0.05, 0.18, 0.90)
				_stage_panel_style.border_color = Color(0.76, 0.30, 1.0, 0.96)
			if _stage_title_label != null:
				_stage_title_label.text = "∞ 无尽加班 · 第 %d 分钟（倍率 x%.2f）" % [
					_wave_director.get_endless_minute(),
					_wave_director.get_endless_hp_multiplier(),
				]
				_stage_title_label.add_theme_color_override(&"font_color", Color(0.90, 0.68, 1.0, 1.0))
			if _stage_pct_label != null:
				_stage_pct_label.text = "金币 x%.2f" % _wave_director.get_endless_gold_multiplier()
				_stage_pct_label.add_theme_color_override(&"font_color", Color(1.0, 0.88, 0.36, 1.0))
		else:
			var prog: float = _wave_director.get_stage_progress()
			if _stage_panel_style != null:
				_stage_panel_style.bg_color = Color(0.06, 0.07, 0.13, 0.84)
				_stage_panel_style.border_color = Color(0.32, 0.78, 0.96, 0.76)
			if _stage_title_label != null:
				var dur_short: String = "10分" if RunConfig.is_10m_duration() else "3分"
				var mode_short: String = "%s·纯粹武器" % dur_short if RunConfig.is_weapon_pure_mode() else ("%s标准" % dur_short if RunConfig.is_10m_duration() else "%s极速" % dur_short)
				_stage_title_label.text = "%s  [%s]" % [_wave_director.get_current_wave_title(), mode_short]
				_stage_title_label.add_theme_color_override(&"font_color", Color(0.92, 0.97, 1.0, 0.98))
			if _stage_pct_label != null:
				_stage_pct_label.text = "BOSS %.0f%%" % (prog * 100.0)
				_stage_pct_label.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.36, 1.0))
		if _stage_threat_label != null:
			var t_mult: float = _wave_director.get_enemy_threat_multiplier()
			var t_lv: int = _wave_director.get_enemy_threat_level()
			_stage_threat_label.text = "  |  威胁 Lv.%d (x%.2f)" % [t_lv, t_mult]
			var t_col: Color = Color(0.26, 0.94, 1.0, 1.0)
			if t_mult >= 4.5:
				t_col = Color(1.0, 0.18, 0.34, 1.0)
			elif t_mult >= 2.5:
				t_col = Color(1.0, 0.24, 0.68, 1.0)
			elif t_mult >= 1.6:
				t_col = Color(1.0, 0.60, 0.20, 1.0)
			_stage_threat_label.add_theme_color_override(&"font_color", t_col)
		if _stage_canvas != null:
			var cur_prog: float = 1.0 if _wave_director.is_endless_mode() else _wave_director.get_stage_progress()
			if _wave_director.is_endless_mode() or absf(cur_prog - _last_stage_progress_drawn) >= 0.0015:
				_last_stage_progress_drawn = cur_prog
				_stage_canvas.queue_redraw()

	# 刷新狂热时间（Fever Time）热度条与屏幕霓虹边缘
	if _fever_panel != null and _fever_system != null and is_instance_valid(_fever_system):
		_fever_panel.visible = true
		var is_fev: bool = _fever_system.is_fever_active
		if _fever_label != null:
			if is_fev:
				_set_label_text(_fever_label, "⚡ FEVER TIME! %.1fs · CD-25%% 金币×2" % _fever_system.fever_remaining_sec)
				_fever_label.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.28, 1.0))
			else:
				_set_label_text(_fever_label, "🔥 FEVER 热度  %d%%" % int(roundf(_fever_system.get_meter_ratio() * 100.0)))
				_fever_label.add_theme_color_override(&"font_color", Color(1.0, 0.78, 0.42, 0.96))
		if _fever_panel_style != null:
			_fever_panel_style.border_color = Color(1.0, 0.22, 0.72, 1.0) if is_fev else Color(1.0, 0.56, 0.18, 0.85)
		if _fever_canvas != null:
			var cur_fev_r: float = _fever_system.get_meter_ratio()
			if is_fev or absf(cur_fev_r - _last_fever_ratio_drawn) >= 0.004:
				_last_fever_ratio_drawn = cur_fev_r
				_fever_canvas.queue_redraw()
		if _fever_border_canvas != null:
			_fever_border_canvas.visible = is_fev
			if is_fev:
				_fever_border_canvas.queue_redraw()
	elif _fever_panel != null:
		_fever_panel.visible = false
		if _fever_border_canvas != null:
			_fever_border_canvas.visible = false

func _refresh_auto_skill_cd_strip() -> void:
	if _auto_skill_cd_row == null:
		return
	var entries: Array[Dictionary] = []
	if _player != null and is_instance_valid(_player) and _player.death_defy_level > 0:
		entries.append({
			"id": &"S03_DEATH_DEFY",
			"label": "名刀",
			"remaining": _player.get_death_defy_cooldown_remaining(),
			"total": _player.get_death_defy_cooldown_duration(),
			"accent": Color(1.0, 0.86, 0.24, 1.0),
		})
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		for snap: Dictionary in _weapon_controller.get_auto_skill_hud_snapshots():
			entries.append(snap)
	var shown: int = mini(entries.size(), _auto_skill_cd_chips.size())
	_auto_skill_cd_visible_count = shown
	_auto_skill_cd_row.visible = shown > 0
	for i: int in range(_auto_skill_cd_chips.size()):
		var slot: Dictionary = _auto_skill_cd_chips[i]
		var chip: PanelContainer = slot["panel"] as PanelContainer
		if i >= shown:
			chip.visible = false
			continue
		chip.visible = true
		var item: Dictionary = entries[i]
		var lbl_name: String = String(item.get("label", "绝技"))
		var rem: float = float(item.get("remaining", 0.0))
		var accent: Color = item.get("accent", CyberUITheme.CYAN_NEON) as Color
		var csb: StyleBoxFlat = slot["style"] as StyleBoxFlat
		var clbl: Label = slot["label"] as Label
		if rem > 0.05:
			clbl.text = "%s %.1fs" % [lbl_name, rem]
			clbl.add_theme_color_override(&"font_color", Color(0.76, 0.82, 0.90, 0.92))
			csb.border_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.72)
			csb.bg_color = Color(0.05, 0.06, 0.11, 0.82)
		else:
			clbl.text = "%s 就绪" % lbl_name
			clbl.add_theme_color_override(&"font_color", accent.lightened(0.32))
			csb.border_color = accent
			csb.bg_color = Color(accent.r * 0.16, accent.g * 0.16, accent.b * 0.18, 0.92)

## 返回顶部关卡/无尽进度条当前显示的标题文本（供测试验证）。
func get_stage_title_text() -> String:
	return _stage_title_label.text if _stage_title_label != null else ""

## 返回顶部动态威胁等级标签文本（供测试验证）。
func get_threat_label_text() -> String:
	return _stage_threat_label.text if _stage_threat_label != null else ""

## 统一垂直排布顶部居中进度条/Boss血条、播报横幅与事件倒计时条，彻底杜绝任何垂直叠压。
func _layout_top_center_bars() -> void:
	var cursor_y: float = 16.0
	if _boss_panel != null and _boss_panel.visible:
		cursor_y = _boss_panel.offset_bottom + 8.0
	elif _stage_panel != null and _stage_panel.visible:
		cursor_y = _stage_panel.offset_bottom + 8.0
	if _banner_panel != null and _banner_panel.visible:
		_banner_panel.offset_top = cursor_y
		_banner_panel.offset_bottom = cursor_y + 42.0
		cursor_y = _banner_panel.offset_bottom + 6.0
	if _event_panel != null and _event_panel.visible:
		_event_panel.offset_top = cursor_y
		_event_panel.offset_bottom = cursor_y + 34.0

## 返回播报横幅的垂直区间（供自动化回归测试验证无叠压）。
func get_banner_rect() -> Rect2:
	if _banner_panel == null or not _banner_panel.visible:
		return Rect2()
	return Rect2(_banner_panel.offset_left, _banner_panel.offset_top, _banner_panel.offset_right - _banner_panel.offset_left, _banner_panel.offset_bottom - _banner_panel.offset_top)

## 返回顶部突发事件条的垂直区间（供自动化回归测试验证无叠压）。
func get_event_panel_rect() -> Rect2:
	if _event_panel == null or not _event_panel.visible:
		return Rect2()
	return Rect2(_event_panel.offset_left, _event_panel.offset_top, _event_panel.offset_right - _event_panel.offset_left, _event_panel.offset_bottom - _event_panel.offset_top)

func _on_stage_canvas_draw() -> void:
	if _stage_canvas == null or _wave_director == null or not is_instance_valid(_wave_director):
		return
	var w: float = _stage_canvas.size.x
	var h: float = _stage_canvas.size.y
	var bar_y: float = (h - 10.0) * 0.5
	var track_rect: Rect2 = Rect2(4.0, bar_y, w - 20.0, 10.0)
	_stage_canvas.draw_rect(track_rect, Color(0.11, 0.14, 0.22, 0.96), true)

	if _wave_director.is_endless_mode():
		var pulse: float = 0.78 + 0.22 * sin(_hud_pulse)
		var sub_prog: float = clampf(fmod(_wave_director.get_endless_elapsed_sec(), WaveDirector.ENDLESS_TIER_INTERVAL_SEC) / WaveDirector.ENDLESS_TIER_INTERVAL_SEC, 0.0, 1.0)
		var inner_rect: Rect2 = Rect2(track_rect.position.x + 1.0, track_rect.position.y + 1.0, track_rect.size.x - 2.0, track_rect.size.y - 2.0)
		_stage_canvas.draw_rect(inner_rect, Color(0.46, 0.18, 0.78, 0.85), true)
		var sweep_w: float = inner_rect.size.x * maxf(sub_prog, 0.08)
		_stage_canvas.draw_rect(Rect2(inner_rect.position.x, inner_rect.position.y, sweep_w, inner_rect.size.y), Color(0.84, 0.36, 1.0, pulse), true)
		_stage_canvas.draw_rect(track_rect, Color(0.05, 0.02, 0.09, 1.0), false, 2.0)
		var cy_end: float = track_rect.position.y + track_rect.size.y * 0.5
		var bx_end: float = track_rect.end.x + 6.0
		_stage_canvas.draw_circle(Vector2(bx_end, cy_end), 7.5, Color(0.16, 0.05, 0.24, 1.0))
		_stage_canvas.draw_circle(Vector2(bx_end, cy_end), 5.5, Color(0.84, 0.36, 1.0, 1.0))
		_stage_canvas.draw_arc(Vector2(bx_end, cy_end), 7.5, 0.0, TAU, 20, Color(1.0, 0.88, 0.34, 1.0), 1.6, true)
		return

	var prog: float = _wave_director.get_stage_progress()
	var fill_w: float = (track_rect.size.x - 2.0) * prog
	if fill_w > 0.5:
		var fill_col: Color = Color(1.0, 0.28, 0.56, 1.0) if prog >= 0.98 else Color(0.28, 0.88, 1.0, 1.0)
		_stage_canvas.draw_rect(Rect2(track_rect.position.x + 1.0, track_rect.position.y + 1.0, fill_w, track_rect.size.y - 2.0), fill_col, true)
	_stage_canvas.draw_rect(track_rect, Color(0.03, 0.04, 0.07, 1.0), false, 2.0)

	# 精英节点菱形标记
	var markers: Array[float] = _wave_director.get_elite_progress_markers()
	var cy: float = track_rect.position.y + track_rect.size.y * 0.5
	for m: float in markers:
		var mx: float = track_rect.position.x + track_rect.size.x * m
		var passed: bool = prog >= m
		var col: Color = Color(1.0, 0.84, 0.30, 1.0) if passed else Color(1.0, 0.32, 0.48, 0.95)
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(mx, cy - 6.0),
			Vector2(mx + 5.5, cy),
			Vector2(mx, cy + 6.0),
			Vector2(mx - 5.5, cy),
		])
		_stage_canvas.draw_colored_polygon(pts, col)
		_stage_canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.05, 0.03, 0.06, 1.0), 1.4, true)

	# 终点 Boss 徽标
	var bx: float = track_rect.end.x + 6.0
	_stage_canvas.draw_circle(Vector2(bx, cy), 7.5, Color(0.18, 0.04, 0.14, 1.0))
	_stage_canvas.draw_circle(Vector2(bx, cy), 5.5, Color(1.0, 0.22, 0.56, 1.0))
	_stage_canvas.draw_arc(Vector2(bx, cy), 7.5, 0.0, TAU, 20, Color(1.0, 0.86, 0.32, 1.0), 1.6, true)

func _on_boss_hp_canvas_draw() -> void:
	if _boss_hp_canvas == null:
		return
	var w: float = _boss_hp_canvas.size.x
	var h: float = _boss_hp_canvas.size.y
	var rect: Rect2 = Rect2(0.0, 2.0, w, h - 4.0)
	_boss_hp_canvas.draw_rect(rect, Color(0.14, 0.06, 0.12, 0.96), true)

	# 白色延迟扣血残影条
	var inner_w: float = maxf(rect.size.x - 4.0, 0.0)
	var trail_w: float = inner_w * clampf(_boss_hp_trail, 0.0, 1.0)
	if trail_w > 0.5:
		_boss_hp_canvas.draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, trail_w, rect.size.y - 4.0), Color(1.0, 0.92, 0.88, 0.86), true)

	# 实际血量填充（P2 狂暴变品红霓虹）
	var is_p2: bool = _active_boss != null and is_instance_valid(_active_boss) and _query_boss_phase(_active_boss) >= 2
	var fill_col: Color = Color(0.95, 0.16, 0.68, 1.0) if is_p2 else Color(0.94, 0.18, 0.34, 1.0)
	var hi_col: Color = Color(1.0, 0.54, 0.86, 0.68) if is_p2 else Color(1.0, 0.56, 0.62, 0.62)
	var fill_w: float = inner_w * clampf(_boss_hp_ratio, 0.0, 1.0)
	if fill_w > 0.5:
		var frect: Rect2 = Rect2(rect.position.x + 2.0, rect.position.y + 2.0, fill_w, rect.size.y - 4.0)
		_boss_hp_canvas.draw_rect(frect, fill_col, true)
		_boss_hp_canvas.draw_rect(Rect2(frect.position.x, frect.position.y, frect.size.x, frect.size.y * 0.38), hi_col, true)

	# 50% P2 狂暴阈值刻度线
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	_boss_hp_canvas.draw_line(Vector2(mid_x, rect.position.y + 1.0), Vector2(mid_x, rect.end.y - 1.0), Color(1.0, 0.88, 0.34, 0.90), 2.2)
	_boss_hp_canvas.draw_rect(rect, Color(0.05, 0.02, 0.06, 1.0), false, 2.5)

func _on_boss_stagger_canvas_draw() -> void:
	if _boss_stagger_canvas == null or _active_boss == null or not is_instance_valid(_active_boss):
		return
	var w: float = _boss_stagger_canvas.size.x
	var h: float = _boss_stagger_canvas.size.y
	var rect: Rect2 = Rect2(0.0, 1.0, w, h - 2.0)
	_boss_stagger_canvas.draw_rect(rect, Color(0.11, 0.09, 0.06, 0.94), true)
	var ratio: float = _active_boss.get_stagger_ratio()
	var broken: bool = _active_boss.is_stagger_broken()
	var fill_w: float = maxf(rect.size.x - 4.0, 0.0) * ratio
	if fill_w > 0.5:
		var pulse: float = 0.72 + 0.28 * sin(_hud_pulse * 2.2)
		var fill_col: Color = Color(1.0, 0.36 + 0.50 * pulse, 0.14, 1.0) if broken else Color(1.0, 0.80, 0.16, 0.96)
		_boss_stagger_canvas.draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, fill_w, rect.size.y - 4.0), fill_col, true)
	_boss_stagger_canvas.draw_rect(rect, Color(0.06, 0.04, 0.03, 1.0), false, 1.8)

func _on_fever_canvas_draw() -> void:
	if _fever_canvas == null or _fever_system == null or not is_instance_valid(_fever_system):
		return
	var w: float = _fever_canvas.size.x
	var h: float = _fever_canvas.size.y
	var rect: Rect2 = Rect2(0.0, 0.0, w, h)
	_fever_canvas.draw_rect(rect, Color(0.14, 0.10, 0.20, 0.95), true)
	var is_fev: bool = _fever_system.is_fever_active
	var ratio: float = clampf(_fever_system.fever_remaining_sec / FeverSystem.FEVER_DURATION_SEC, 0.0, 1.0) if is_fev else _fever_system.get_meter_ratio()
	var fill_w: float = maxf(w - 2.0, 0.0) * clampf(ratio, 0.0, 1.0)
	if fill_w > 0.5:
		var pulse: float = 0.78 + 0.22 * sin(_hud_pulse * 2.0)
		var col: Color = Color(1.0, 0.28, 0.74, pulse) if is_fev else Color(1.0, 0.68, 0.18, 0.96)
		_fever_canvas.draw_rect(Rect2(1.0, 1.0, fill_w, h - 2.0), col, true)
	_fever_canvas.draw_rect(rect, Color(0.04, 0.02, 0.07, 1.0), false, 1.5)

func _on_fever_border_draw() -> void:
	if _fever_border_canvas == null:
		return
	var sz: Vector2 = _fever_border_canvas.size
	var pulse: float = 0.5 + 0.5 * sin(_hud_pulse * 1.8)
	var alpha: float = (0.16 + 0.14 * pulse) * (VFXManager.player_vfx_opacity if VFXManager != null else 1.0)
	var edge: float = 10.0
	var col_a: Color = Color(1.0, 0.22, 0.74, alpha)
	var col_b: Color = Color(1.0, 0.84, 0.22, alpha)
	_fever_border_canvas.draw_rect(Rect2(0.0, 0.0, sz.x, edge), col_a, true)
	_fever_border_canvas.draw_rect(Rect2(0.0, sz.y - edge, sz.x, edge), col_b, true)
	_fever_border_canvas.draw_rect(Rect2(0.0, 0.0, edge, sz.y), col_b, true)
	_fever_border_canvas.draw_rect(Rect2(sz.x - edge, 0.0, edge, sz.y), col_a, true)

func _query_boss_hp_ratio(boss: EnemyBase) -> float:
	if boss.has_method(&"get_hp_ratio"):
		return float(boss.call(&"get_hp_ratio"))
	return clampf(boss.current_hp / maxf(boss.max_hp, 1.0), 0.0, 1.0)

func _query_boss_phase(boss: EnemyBase) -> int:
	if boss.has_method(&"get_phase"):
		return int(boss.call(&"get_phase"))
	return 1

func _query_boss_display_name(boss: EnemyBase) -> String:
	if boss.has_method(&"get_boss_display_name"):
		return String(boss.call(&"get_boss_display_name"))
	if boss is EnemyBossNailong:
		return EnemyBossNailong.BOSS_DISPLAY_NAME
	if boss is EnemyBossAICore:
		return EnemyBossAICore.BOSS_DISPLAY_NAME
	if boss is EnemyBossDDL:
		return EnemyBossDDL.BOSS_DISPLAY_NAME
	return "终局 Boss"

func _show_tooltip(text: String, pos: Vector2) -> void:
	if _tooltip_panel == null or _tooltip_label == null:
		return
	_tooltip_label.text = text
	_tooltip_panel.position = pos
	_tooltip_panel.visible = true

func _hide_tooltip() -> void:
	if _tooltip_panel != null:
		_tooltip_panel.visible = false

func _refresh_ult_and_synergies() -> void:
	if _ult_ready_badge != null:
		var ready: bool = _ult_ratio >= 0.999
		_ult_ready_badge.visible = ready
		if ready:
			var a: float = 0.68 + 0.32 * sin(_hud_pulse)
			_ult_ready_badge.modulate = Color(1.0, 1.0, 1.0, a)
	if _synergy_label != null and _synergy_manager != null and is_instance_valid(_synergy_manager):
		var summary: String = _synergy_manager.get_active_summary_text()
		if summary.is_empty() or summary == "无":
			_synergy_label.visible = false
		else:
			_synergy_label.visible = true
			_synergy_label.text = "激活羁绊：" + summary

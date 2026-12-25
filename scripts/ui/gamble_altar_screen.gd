class_name GambleAltarScreen
extends CanvasLayer
## 局内高风险高回报《资本家赌命祭坛》三选一弹窗：
## - 打开时经 TimeManager.push_pause(&"gamble_altar") 暂停战斗，关闭后精准释放；
## - 契约 1【血祭内卷】：扣 45% 当前生命（至少留 10 HP）→ 立即获得随机高稀有度遗物 + 现有武器 Lv+1；
## - 契约 2【双倍加班】：场内立刷 2 只精英 KPI 监工 → 立即送 1 只黄金赛博宝箱 + 60 金币；
## - 契约 3【全额梭哈】：清空当前本局金币（需 >=20 金币）→ 永久武器冷却 -12% + 回血 50%。

const PAUSE_REASON: StringName = &"gamble_altar"
const ANTI_MISCLICK_SEC: float = 0.35
const MIN_GOLD_FOR_ALL_IN: int = 20

signal pact_chosen(pact_id: StringName, summary: String)
signal closed()

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _level_up_manager: LevelUpManager = null
var _wave_director: WaveDirector = null
var _run_state: RunState = null
var _spawn_chest_cb: Callable = Callable()

var _root: Control = null
var _subtitle_label: Label = null
var _btn_blood: Button = null
var _btn_overtime: Button = null
var _btn_all_in: Button = null
var _btn_cancel: Button = null

var _is_open: bool = false
var _input_guard_remaining: float = 0.0
var _pause_handle: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	_rng.randomize()
	_build_ui()

func _exit_tree() -> void:
	_release_pause()

func setup(
	p_player: PlayerController,
	p_weapon_ctrl: WeaponController,
	p_lvl_mgr: LevelUpManager,
	p_wave_dir: WaveDirector,
	p_run_state: RunState,
	p_spawn_chest_cb: Callable = Callable()
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_ctrl
	_level_up_manager = p_lvl_mgr
	_wave_director = p_wave_dir
	_run_state = p_run_state
	_spawn_chest_cb = p_spawn_chest_cb

func _process(delta: float) -> void:
	if _is_open and _input_guard_remaining > 0.0:
		var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		_input_guard_remaining = maxf(_input_guard_remaining - clampf(dt, 0.0, 0.05), 0.0)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.physical_keycode == KEY_ESCAPE:
				close_altar()
				get_viewport().set_input_as_handled()
			elif _input_guard_remaining > 0.001:
				if k.physical_keycode == KEY_1 or k.physical_keycode == KEY_2 or k.physical_keycode == KEY_3:
					get_viewport().set_input_as_handled()
			elif k.physical_keycode == KEY_1:
				choose_pact(0)
				get_viewport().set_input_as_handled()
			elif k.physical_keycode == KEY_2:
				choose_pact(1)
				get_viewport().set_input_as_handled()
			elif k.physical_keycode == KEY_3:
				choose_pact(2)
				get_viewport().set_input_as_handled()

func is_open() -> bool:
	return _is_open

func open_altar() -> void:
	if _is_open:
		return
	_is_open = true
	_input_guard_remaining = ANTI_MISCLICK_SEC
	if _pause_handle < 0:
		_pause_handle = TimeManager.push_pause(PAUSE_REASON)
	_refresh_ui()
	if _root != null:
		_root.visible = true
	AudioManager.play_sfx(&"sfx_ui_click", 0.05, 0.0, 0.03)

func close_altar() -> void:
	if not _is_open:
		return
	_is_open = false
	if _root != null:
		_root.visible = false
	_release_pause()
	closed.emit()

## 签署第 index（0=血祭内卷 / 1=双倍加班 / 2=全额梭哈）号契约并关闭祭坛（实机与测试共用）。
func choose_pact(index: int) -> bool:
	if not _is_open:
		return false
	match index:
		0:
			return _execute_blood_pact()
		1:
			return _execute_double_overtime()
		2:
			return _execute_all_in_gold()
	return false

func _execute_blood_pact() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var hp_cost: float = maxf(_player.current_hp * 0.45, 0.0)
	_player.current_hp = maxf(_player.current_hp - hp_cost, 10.0)
	var reward_parts: Array[String] = []
	if _level_up_manager != null:
		var relics: Array[RelicData] = _level_up_manager.get_relic_pool()
		var high_relics: Array[RelicData] = []
		for r: RelicData in relics:
			if r != null and r.rarity >= 1 and _level_up_manager.get_relic_stacks(r.id) < maxi(r.max_stacks, 1):
				high_relics.append(r)
		if not high_relics.is_empty():
			var picked_r: RelicData = high_relics[_rng.randi_range(0, high_relics.size() - 1)]
			_level_up_manager.grant_relic_by_id(picked_r.id)
			reward_parts.append("遗物《%s》" % (picked_r.display_name if not picked_r.display_name.is_empty() else String(picked_r.id)))
	if _weapon_controller != null and _level_up_manager != null:
		var wpns: Array[WeaponData] = _level_up_manager.get_weapon_pool()
		var upgradable: Array[WeaponData] = []
		for w: WeaponData in wpns:
			if w != null and _weapon_controller.has_weapon(w.id) and _weapon_controller.get_weapon_level(w.id) < maxi(w.max_level, 1):
				upgradable.append(w)
		if not upgradable.is_empty():
			var picked_w: WeaponData = upgradable[_rng.randi_range(0, upgradable.size() - 1)]
			var new_lv: int = _weapon_controller.upgrade_or_add_weapon(picked_w)
			reward_parts.append("%s → Lv.%d" % [picked_w.display_name, new_lv])
	var summary: String = "🩸 血祭契约生效！扣除 %.0f HP → 获得 %s" % [hp_cost, " + ".join(reward_parts) if not reward_parts.is_empty() else "暗影强化"]
	AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.5, 0.04)
	close_altar()
	pact_chosen.emit(&"blood_pact", summary)
	return true

func _execute_double_overtime() -> bool:
	if _run_state != null:
		_run_state.gold += 60
	if _wave_director != null and _player != null and is_instance_valid(_player):
		for _i: int in range(2):
			_wave_director.spawn_elite_now()
	if _spawn_chest_cb.is_valid() and _player != null and is_instance_valid(_player):
		_spawn_chest_cb.call(_player.global_position + Vector2(88.0, 0.0))
	var summary: String = "🔥 双倍加班赌局！已空降 2 只 KPI 精英 → 立刻入账 +60 金币 & 黄金赛博宝箱！"
	AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.8, 0.04)
	close_altar()
	pact_chosen.emit(&"double_overtime", summary)
	return true

func _execute_all_in_gold() -> bool:
	if _run_state == null or _run_state.gold < MIN_GOLD_FOR_ALL_IN:
		return false
	var spent: int = _run_state.gold
	_run_state.gold = 0
	if _weapon_controller != null:
		_weapon_controller.add_cooldown_reduction_ratio(0.12)
	if _player != null and is_instance_valid(_player):
		_player.heal(_player.max_hp * 0.50)
	var summary: String = "💰 全额梭哈（-%d 金币）！永久武器冷却 -12% & 回复 50% 最大生命！" % spent
	AudioManager.play_sfx(&"sfx_level_up", 0.05, 0.5, 0.04)
	close_altar()
	pact_chosen.emit(&"all_in_gold", summary)
	return true

func _refresh_ui() -> void:
	var hp_cur: int = int(roundf(_player.current_hp)) if (_player != null and is_instance_valid(_player)) else 100
	var hp_cost: int = int(roundf(float(hp_cur) * 0.45))
	var gold_cur: int = _run_state.gold if _run_state != null else 0
	if _subtitle_label != null:
		_subtitle_label.text = "当前生命：%d HP   |   本局金币：%d   |   风险越大，收益越离谱！" % [hp_cur, gold_cur]
	if _btn_blood != null:
		_btn_blood.text = "[1] 🩸 血祭内卷契约\n代价：扣除 %d HP（最低留 10）  →  收益：随机高稀有遗物 + 现有武器 Lv+1" % hp_cost
	if _btn_overtime != null:
		_btn_overtime.text = "[2] 🔥 双倍加班赌局\n代价：立刻空降 2 只精英 KPI 监工  →  收益：立刻送 +60 金币 + 黄金赛博宝箱"
	if _btn_all_in != null:
		var can_afford: bool = gold_cur >= MIN_GOLD_FOR_ALL_IN
		_btn_all_in.disabled = not can_afford
		if can_afford:
			_btn_all_in.text = "[3] 💰 全额梭哈加薪\n代价：清空全部 %d 金币  →  收益：永久武器冷却 -12%% + 回复 50%% 生命" % gold_cur
		else:
			_btn_all_in.text = "[3] 💰 全额梭哈加薪（金币不足，需至少 %d 金币）" % MIN_GOLD_FOR_ALL_IN

func _release_pause() -> void:
	if _pause_handle >= 0:
		TimeManager.release_request(_pause_handle)
		_pause_handle = -1

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "GambleAltarRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.01, 0.06, 0.72)
	_root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 440.0)
	CyberUITheme.apply_modal_panel(panel, Color(1.0, 0.24, 0.42, 1.0))
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "⚖ 资本家赌命祭坛 // HIGH RISK · HIGH REWARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 26)
	title.add_theme_color_override(&"font_color", CyberUITheme.GOLD_NEON)
	title.add_theme_color_override(&"font_outline_color", CyberUITheme.INK_BLACK)
	title.add_theme_constant_override(&"outline_size", 5)
	vbox.add_child(title)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override(&"font_size", 15)
	_subtitle_label.add_theme_color_override(&"font_color", Color(0.88, 0.92, 1.0, 0.95))
	vbox.add_child(_subtitle_label)

	_btn_blood = Button.new()
	_btn_blood.custom_minimum_size = Vector2(0.0, 74.0)
	_btn_blood.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CyberUITheme.apply_secondary_button(_btn_blood, Color(1.0, 0.26, 0.44, 1.0))
	_btn_blood.pressed.connect(func() -> void: choose_pact(0))
	vbox.add_child(_btn_blood)

	_btn_overtime = Button.new()
	_btn_overtime.custom_minimum_size = Vector2(0.0, 74.0)
	_btn_overtime.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CyberUITheme.apply_secondary_button(_btn_overtime, CyberUITheme.GOLD_NEON)
	_btn_overtime.pressed.connect(func() -> void: choose_pact(1))
	vbox.add_child(_btn_overtime)

	_btn_all_in = Button.new()
	_btn_all_in.custom_minimum_size = Vector2(0.0, 74.0)
	_btn_all_in.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CyberUITheme.apply_secondary_button(_btn_all_in, CyberUITheme.CYAN_NEON)
	_btn_all_in.pressed.connect(func() -> void: choose_pact(2))
	vbox.add_child(_btn_all_in)

	_btn_cancel = Button.new()
	_btn_cancel.text = "🚪 拒绝签约 · 离开祭坛 (ESC)"
	_btn_cancel.custom_minimum_size = Vector2(280.0, 44.0)
	_btn_cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CyberUITheme.apply_secondary_button(_btn_cancel, Color(0.62, 0.68, 0.80, 1.0))
	_btn_cancel.pressed.connect(close_altar)
	vbox.add_child(_btn_cancel)

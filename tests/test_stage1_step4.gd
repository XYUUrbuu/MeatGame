extends Node
## 阶段一 · 第四步自动化验证测试套件（支持 Godot 4.7.2-stable headless 直接运行或编辑器 F6 运行）。
##
## 运行命令示例：
## Godot_v4.7.2-stable_win64.exe --headless --path d:\MeatGame res://tests/test_stage1_step4.tscn

const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _LEVEL_UP_SCREEN_SCENE: PackedScene = preload("res://scenes/ui/level_up_screen.tscn")
const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _W02_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _R07_DATA: RelicData = preload("res://data/relics/res_relic_r07_red_scarf.tres")
const _R08_DATA: RelicData = preload("res://data/relics/res_relic_r08_magnet_snack.tres")
const _R14_DATA: RelicData = preload("res://data/relics/res_relic_r14_night_pill.tres")
const _LOG_MODULE: String = "TestStage1Step4"

var _passed_cases: int = 0
var _failed_cases: int = 0
var _current_case_failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第四步经验吸附/4选1票据升级/战斗HUD验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("XP_Orb_Drop_And_Magnet: 击杀掉落池化经验球、140px 磁吸加速与回收加经验", _test_xp_orb_drop_and_magnet)
	_run_case("LevelUp_Queue_And_Pause_Stack: 升级暂停栈隔离、恢复 1.0 与超额经验连升队列", _test_levelup_queue_and_pause_stack)
	_run_case("Draft_4Cards_And_Unique_Pool: 稳定生成 4 张不重复票据卡及完整 UI 字段", _test_draft_4cards_and_unique_pool)
	_run_case("Weapon_Upgrade_And_Relic_Apply: 选卡驱动武器升阶/伤害冷却生效与遗物强化叠加", _test_weapon_upgrade_and_relic_apply)
	_run_case("CombatHUD_And_Arena_Integration: greybox_arena 集成 HUD、LevelUpScreen 与 F3 调试开关", _test_combat_hud_and_arena_integration)

	_cleanup_singletons()
	Log.info(
		_LOG_MODULE,
		"========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed_cases, _failed_cases]
	)
	get_tree().quit(0 if _failed_cases == 0 else 1)

func _cleanup_singletons() -> void:
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	PoolManager.release_all_pools()
	HazardBase.reset_id_counter(1)

func _run_case(case_name: String, fn: Callable) -> void:
	_current_case_failures.clear()
	_cleanup_singletons()
	VFXManager.ensure_pools_ready()
	var start_usec: int = Time.get_ticks_usec()
	fn.call()
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	if _current_case_failures.is_empty():
		_passed_cases += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.3f ms)" % [case_name, elapsed_ms])
	else:
		_failed_cases += 1
		Log.error(_LOG_MODULE, "[FAIL] %s (%.3f ms)" % [case_name, elapsed_ms])
		for detail: String in _current_case_failures:
			Log.error(_LOG_MODULE, "       -> %s" % detail)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_current_case_failures.append(message)

func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		_current_case_failures.append("%s (expected=%s, actual=%s)" % [message, str(expected), str(actual)])

func _expect_approx(actual: float, expected: float, tolerance: float, message: String) -> void:
	if is_nan(actual) or is_inf(actual) or absf(actual - expected) > tolerance:
		_current_case_failures.append(
			"%s (expected=%.5f, actual=%s, tol=%.5f)" % [message, expected, str(actual), tolerance]
		)

func _find_active_xp_orb(container: Node) -> XPOrb:
	for child: Node in container.get_children():
		if child is XPOrb and (child as CanvasItem).visible:
			return child as XPOrb
	return null

func _test_xp_orb_drop_and_magnet() -> void:
	var run_state: RunState = RunState.new()
	var orb_container: Node2D = Node2D.new()
	add_child(orb_container)

	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	add_child(player)
	player.bind_run_state(run_state)
	_expect_approx(player.get_pickup_radius_px(), 140.0, 0.01, "主角基础磁吸拾取半径应为 140 px")

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)

	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.setup(player, weapons, run_state, orb_container, true)
	_expect_eq(PoolManager.get_max_size(XPOrb.POOL_KEY), 250, "经验球对象池 &" + "xp_orbs 上限必须为 250")

	# 击杀远端史莱姆（x = 260），验证通过 EventBus.enemy_killed 自动生成池化经验球
	var slime: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	slime.position = Vector2(260.0, 0.0)
	add_child(slime)
	var lethal_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 999.0, 0.0, 1.5, true)
	DamagePipeline.process_damage(lethal_ctx, slime)

	_expect_eq(PoolManager.get_active_count(XPOrb.POOL_KEY), 1, "击杀敌人后应从 PoolManager 借出 1 颗经验球")
	var orb: XPOrb = _find_active_xp_orb(orb_container)
	_expect(orb != null, "应在经验球容器中找到活跃 XPOrb")
	if orb != null:
		_expect(orb.z_index > -80 and orb.z_index < 48, "经验球 z_index 必须位于地面之上、角色与敌人之下")
		# 固定在磁吸圈外（x = 300 > 140），步进不应吸附
		orb.global_position = Vector2(300.0, 0.0)
		orb.step_orb(0.05)
		_expect(not orb.is_magnetized, "位于 140 px 磁吸圈外时经验球不应触发磁吸")

		# 移动主角至距离 110 px（<= 140 px），经验球应启动加速吸附并回收加经验
		player.global_position = Vector2(190.0, 0.0)
		var collected: bool = false
		for _i: int in range(40):
			if orb.step_orb(0.02):
				collected = true
				break
		_expect(collected, "进入 140 px 磁吸半径后经验球应自动飞向主角并完成拾取")
		_expect_eq(PoolManager.get_active_count(XPOrb.POOL_KEY), 0, "拾取后经验球必须立即回收到 PoolManager")
		_expect_eq(run_state.exp, 5, "拾取史莱姆经验球后 RunState.exp 应增加 5")
		_expect_eq(manager.orbs_collected, 1, "orbs_collected 应累计为 1")

	manager.free()
	weapons.free()
	player.free()
	orb_container.free()
	if is_instance_valid(slime):
		slime.free()

func _test_levelup_queue_and_pause_stack() -> void:
	_expect_eq(LevelUpManager.get_required_xp(1), 35, "Lv.1 升级阈值应为 35")
	_expect_eq(LevelUpManager.get_required_xp(2), 70, "Lv.2 升级阈值应为 70")
	_expect_eq(LevelUpManager.get_required_xp(3), 130, "Lv.3 升级阈值应为 130")
	_expect_eq(LevelUpManager.get_required_xp(10), 1325, "Lv.10 升级阈值应为 1325")
	var d12: int = LevelUpManager.get_required_xp(2) - LevelUpManager.get_required_xp(1)
	var d23: int = LevelUpManager.get_required_xp(3) - LevelUpManager.get_required_xp(2)
	var d910: int = LevelUpManager.get_required_xp(10) - LevelUpManager.get_required_xp(9)
	_expect(d12 < d23 and d23 < d910, "经验升级增量必须逐级陡增（越到后面越难升级）")

	var run_state: RunState = RunState.new()
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)
	player.bind_run_state(run_state)
	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.add_weapon(_W01_DATA, true)

	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.set_rng_seed(1024)
	manager.setup(player, weapons, run_state, null, true)

	var opened_levels: Array[int] = []
	var closed_count: Array[int] = [0]
	manager.draft_opened.connect(func(lv: int, _choices: Array[LevelUpManager.DraftCard]) -> void:
		opened_levels.append(lv)
	)
	manager.draft_closed.connect(func() -> void:
		closed_count[0] += 1
	)

	# 单次灌入 110 XP：35 (Lv.1->2) + 70 (Lv.2->3) + 余量 5
	manager.add_xp(110)
	_expect_eq(run_state.level, 3, "110 XP 应连升两级到达 Lv.3")
	_expect_eq(run_state.exp, 5, "连升后必须准确保留余量经验 5，不得吞经验")
	_expect(manager.is_draft_open(), "升级后必须打开首轮选卡")
	_expect_eq(manager.get_pending_level_up_count(), 1, "连升两级时队列中应剩余 1 轮待选")
	_expect(TimeManager.is_paused(), "选卡期间 TimeManager 必须处于暂停状态")
	_expect_approx(TimeManager.combat_scale, 0.0, 0.0001, "选卡期间 combat_scale 必须为 0.0")

	# 选择第 1 轮卡片后应无缝切入 Lv.3 选卡，暂停保持不抖动
	_expect(manager.apply_choice(0) != null, "第一轮选卡应成功结算")
	_expect(manager.is_draft_open(), "队列尚有第 2 轮升级时应继续保持选卡打开")
	_expect_eq(manager.get_pending_level_up_count(), 0, "进入第 2 轮后待选队列应为 0")
	_expect_approx(TimeManager.combat_scale, 0.0, 0.0001, "连续升级衔接期间 combat_scale 应保持 0.0")

	# 选择第 2 轮卡片后彻底解除暂停并恢复 combat_scale = 1.0
	_expect(manager.apply_choice(0) != null, "第二轮选卡应成功结算")
	_expect(not manager.is_draft_open(), "全部排队升级选完后应关闭选卡")
	_expect(not TimeManager.is_paused(), "选卡结束后必须释放 level_up_draft 暂停句柄")
	_expect_approx(TimeManager.combat_scale, 1.0, 0.0001, "选卡结束后 combat_scale 必须精准恢复为 1.0")
	_expect_eq(opened_levels, [2, 3], "连续升级应按 [2, 3] 顺序弹出")
	_expect_eq(closed_count[0], 1, "连续升级全部完成后应发出 1 次 draft_closed")
	_expect_eq(run_state.exp, 5, "选卡结算后余量经验仍应保持 5")

	manager.free()
	weapons.free()
	player.free()

func _test_draft_4cards_and_unique_pool() -> void:
	var run_state: RunState = RunState.new()
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)
	player.bind_run_state(run_state)
	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.add_weapon(_W01_DATA, true) # W01 已持有（显示 Lv.1 → Lv.2），W02 未持有（显示 Lv.1）

	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.setup(player, weapons, run_state, null, true)

	var saw_weapon_upgrade: bool = false
	var saw_weapon_new: bool = false
	var saw_stack_badge: bool = false

	for seed_idx: int in range(1, 13):
		manager.set_rng_seed(seed_idx * 97)
		var choices: Array[LevelUpManager.DraftCard] = manager.generate_draft_choices(4)
		_expect_eq(choices.size(), 4, "seed=%d 必须稳定生成 4 张候选卡" % seed_idx)
		var seen: Dictionary = {}
		for card: LevelUpManager.DraftCard in choices:
			_expect(not seen.has(card.id), "seed=%d 候选卡出现重复 ID: %s" % [seed_idx, String(card.id)])
			seen[card.id] = true
			_expect(not card.display_name.is_empty(), "卡片 display_name 不得为空")
			_expect(not card.description_bbcode.is_empty(), "卡片 description_bbcode 不得为空")
			_expect(not card.evolution_preview.is_empty(), "卡片 evolution_preview 不得为空")
			_expect(not card.category_label.is_empty(), "卡片 category_label 不得为空")
			_expect(card.icon != null and card.card_art != null, "卡片 icon 与 card_art 占位/正式图均不得为空")
			if card.id == &"W01":
				_expect_eq(card.badge_text, "Lv.1 → Lv.2", "已持有 W01 徽章应显示 Lv.1 → Lv.2")
				saw_weapon_upgrade = true
			elif card.kind == LevelUpManager.CardKind.WEAPON:
				_expect_eq(card.badge_text, "Lv.1", "未解锁武器 %s 徽章应显示 Lv.1" % String(card.id))
				if card.id == &"W02":
					saw_weapon_new = true
			else:
				_expect(card.badge_text.begins_with("×"), "遗物/强化徽章必须为 ×N 格式 (actual=%s)" % card.badge_text)
				saw_stack_badge = true

	_expect(saw_weapon_upgrade, "多轮抽取应覆盖已拥有武器升阶卡 W01")
	_expect(saw_weapon_new, "多轮抽取应覆盖未解锁武器获取卡 W02")
	_expect(saw_stack_badge, "多轮抽取应覆盖遗物/强化 ×N 卡片")

	# 满池兜底测试：空武器与遗物池时仍应返回 4 张不重复强化卡
	manager.set_card_pools([], [])
	var fallback_choices: Array[LevelUpManager.DraftCard] = manager.generate_draft_choices(4)
	_expect_eq(fallback_choices.size(), 4, "武器/遗物池耗尽时仍应稳定产出 4 张不重复候选卡")

	manager.free()
	weapons.free()
	player.free()

func _test_weapon_upgrade_and_relic_apply() -> void:
	var run_state: RunState = RunState.new()
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	add_child(player)
	player.bind_run_state(run_state)
	player.update_aim(0.016, true, Vector2.RIGHT)

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.bind_run_state(run_state)
	_expect_eq(weapons.upgrade_or_add_weapon(_W01_DATA), 1, "首次加入 W01 应返回 Lv.1")
	_expect_eq(run_state.weapons.size(), 1, "RunState.weapons 应同步为 1 把武器")

	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.set_card_pools([_W01_DATA, _W02_DATA], [_R07_DATA, _R08_DATA, _R14_DATA])
	manager.setup(player, weapons, run_state, null, false)

	var screen: LevelUpScreen = _LEVEL_UP_SCREEN_SCENE.instantiate() as LevelUpScreen
	add_child(screen)
	screen.bind_manager(manager)

	var base_w01_dmg: float = weapons.get_effective_weapon_damage(&"W01")
	var base_w01_cd: float = weapons.get_effective_weapon_cooldown(&"W01")
	var base_crit: float = player.get_base_crit_chance()
	var base_pickup: float = player.get_pickup_radius_px()
	var base_hp: float = player.max_hp

	# 连续升级并用 LevelUpScreen.select_card([0..3]) 验证 W01 升阶、W02 解锁与遗物叠加
	var upgraded_w01: bool = false
	var unlocked_w02: bool = false
	var picked_r07: bool = false
	var picked_r08: bool = false
	var picked_r14: bool = false

	for step_i: int in range(18):
		if upgraded_w01 and unlocked_w02 and picked_r07 and picked_r08 and picked_r14:
			break
		manager.set_rng_seed(300 + step_i)
		manager.add_xp(LevelUpManager.get_required_xp(run_state.level))
		var choices: Array[LevelUpManager.DraftCard] = manager.get_current_choices()
		var target_idx: int = 0
		for idx: int in range(choices.size()):
			var cid: StringName = choices[idx].id
			if cid == &"W01" and not upgraded_w01:
				target_idx = idx
				upgraded_w01 = true
				break
			if cid == &"W02" and not unlocked_w02:
				target_idx = idx
				unlocked_w02 = true
				break
			if cid == &"R07" and not picked_r07:
				target_idx = idx
				picked_r07 = true
				break
			if cid == &"R08" and not picked_r08:
				target_idx = idx
				picked_r08 = true
				break
			if cid == &"R14" and not picked_r14:
				target_idx = idx
				picked_r14 = true
				break
		_expect(screen.select_card(target_idx), "通过 LevelUpScreen.select_card(%d) 选卡应成功" % target_idx)

	_expect(upgraded_w01, "应通过选卡界面选中并升级 W01")
	_expect(weapons.get_weapon_level(&"W01") >= 2, "W01 等级应至少升至 Lv.2")
	var synced_w01_lv: int = 0
	for entry: Dictionary in run_state.weapons:
		var d: Variant = entry.get("data", null)
		if d is WeaponData and (d as WeaponData).id == &"W01":
			synced_w01_lv = int(entry.get("level", 0))
	_expect_eq(synced_w01_lv, weapons.get_weapon_level(&"W01"), "RunState.weapons 中 W01 等级必须与 WeaponController 一致")
	_expect(weapons.get_effective_weapon_damage(&"W01") > base_w01_dmg, "W01 升级后有效伤害必须实打实提升")
	_expect(weapons.get_effective_weapon_cooldown(&"W01") < base_w01_cd, "W01 升级后有效冷却必须缩短")

	# 实际挥砍靶子史莱姆验证 DamagePipeline 按升阶后伤害扣血
	var expected_hit_dmg: float = weapons.get_effective_weapon_damage(&"W01")
	var dummy_slime: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	dummy_slime.position = Vector2(90.0, 0.0)
	add_child(dummy_slime)
	dummy_slime.max_hp = 500.0
	dummy_slime.current_hp = 500.0
	player.graze_system.focus_buff_remaining = 0.0
	weapons.fire_weapon_now(&"W01", 0.99, 0.99, [dummy_slime], true)
	_expect_approx(500.0 - dummy_slime.current_hp, expected_hit_dmg, 0.05, "W01 实战挥砍扣血必须等于升阶后的有效伤害")

	if picked_r07:
		_expect(manager.get_relic_stacks(&"R07") >= 1, "R07 遗物层数应 >= 1")
		_expect(player.get_base_crit_chance() >= base_crit + 0.12 - 0.001, "R07 应提升至少 +12% 常驻暴击率")
	if picked_r08:
		_expect(manager.get_relic_stacks(&"R08") >= 1, "R08 遗物层数应 >= 1")
		_expect(player.get_pickup_radius_px() >= base_pickup + 45.0 - 0.01, "R08 应提升至少 +45px 拾取磁吸半径")
		_expect(manager.xp_gain_multiplier >= 1.20 - 0.001, "R08 应提升至少 +20% 经验获取倍率")
	if picked_r14:
		_expect(manager.get_relic_stacks(&"R14") >= 1, "R14 遗物层数应 >= 1")
		_expect(manager.kill_heal_per_enemy >= 2.0 - 0.001, "R14 应提供至少 +2 HP 击杀回复")
	_expect(unlocked_w02 or weapons.upgrade_or_add_weapon(_W02_DATA) == 1, "新武器 W02 应可正常添加至 WeaponController")
	_expect(run_state.relics.size() >= 1, "RunState.relics 应记录已拾取遗物条目")
	_expect(base_hp > 0.0, "基础最大生命值有效")

	Log.info(
		_LOG_MODULE,
		"升级实测明细: W01=Lv.%d (dmg %.1f->%.1f, cd %.2fs->%.2fs), relics=%d, pickup=%.0fpx"
		% [weapons.get_weapon_level(&"W01"), base_w01_dmg, expected_hit_dmg, base_w01_cd, weapons.get_effective_weapon_cooldown(&"W01"), run_state.relics.size(), player.get_pickup_radius_px()]
	)

	dummy_slime.free()
	screen.free()
	manager.free()
	weapons.free()
	player.free()

func _test_combat_hud_and_arena_integration() -> void:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)

	var hud: CombatHUD = arena.get_node_or_null(^"CombatHUD") as CombatHUD
	var screen: LevelUpScreen = arena.get_node_or_null(^"LevelUpScreen") as LevelUpScreen
	var manager: LevelUpManager = arena.get_node_or_null(^"LevelUpManager") as LevelUpManager
	var debug_margin: MarginContainer = arena.get_node_or_null(^"DebugHUD/Margin") as MarginContainer

	_expect(hud != null, "greybox_arena 必须包含 CombatHUD 节点")
	_expect(screen != null, "greybox_arena 必须包含 LevelUpScreen 节点")
	_expect(manager != null, "greybox_arena 必须包含 LevelUpManager 节点")
	_expect(debug_margin != null and not debug_margin.visible, "详细调试浮层默认应隐藏（按 F3 开关）")

	if debug_margin != null:
		_expect(bool(arena.call(&"toggle_debug_overlay")), "首次调用 F3 开关应显示调试浮层")
		_expect(not bool(arena.call(&"toggle_debug_overlay")), "再次调用 F3 开关应隐藏调试浮层")

	if hud != null and screen != null and manager != null:
		_expect_eq(hud.get_displayed_weapon_count(), 2, "初始 CombatHUD 顶排应显示 W01 与 W02 共 2 个武器图标")
		_expect_eq(screen.get_card_count(), 4, "LevelUpScreen 必须预置 4 张票据卡槽")
		_expect(not screen.is_open(), "初始进入验证场时选卡界面应处于关闭态")

		var state: RunState = arena.call(&"get_run_state") as RunState
		state.elapsed_sec = 125.0
		hud.refresh_status()
		_expect_eq(hud.timer_label.text, "02:05", "右上角计时器应正确格式化 RunState.elapsed_sec")

		manager.add_xp(LevelUpManager.get_required_xp(1))
		_expect(screen.is_open() and screen.visible, "达到 Lv.1 经验阈值时 greybox_arena 中的 LevelUpScreen 应自动弹出")
		_expect(TimeManager.is_paused(), "选卡弹出时 TimeManager 必须暂停战斗域")
		_expect(screen.select_card(1), "在集成场景中通过 1–4 选卡接口选择第 2 张卡应成功")
		_expect(not screen.is_open() and not screen.visible, "选卡后 LevelUpScreen 应自动关闭")
		_expect_approx(TimeManager.combat_scale, 1.0, 0.0001, "选卡关闭后 combat_scale 必须回归 1.0")

	arena.free()

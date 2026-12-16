extends Node
## 阶段一 · 画面/建模/界面/场内互动精修自动化验证套件（5 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _PAUSE_MENU_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestVisualPolish", "========== 开始执行画面/建模/界面/互动精修验证 ==========")
	_run_case("HighRes_Chibi_And_Enemy_Sprites", _test_highres_sprites)
	_run_case("Battlefield_Decals_And_Cap", _test_battlefield_decals)
	_run_case("MainMenu_And_PauseMenu_Instantiation", _test_menus)
	_run_case("LevelUp_Reroll_And_Magnet_All", _test_reroll_and_magnet)
	_run_case("VendingMachine_And_FieldPickup_Interactions", _test_arena_interactions)
	Log.info("TestVisualPolish", "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info("TestVisualPolish", "[PASS] %s (%.3f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error("TestVisualPolish", "[FAIL] %s -> %s" % [label, err])

func _test_highres_sprites() -> String:
	var p_down: ImageTexture = PlaceholderArt.get_player_texture(0)
	var p_up: ImageTexture = PlaceholderArt.get_player_texture(1)
	var p_side: ImageTexture = PlaceholderArt.get_player_texture(2)
	var portrait: Texture2D = PlaceholderArt.get_player_portrait()
	if p_down.get_width() != 128 or p_up.get_width() != 128 or p_side.get_width() != 128:
		return "主角 Q 版贴图尺寸应为 128×128"
	if portrait == null or portrait.get_width() < 64:
		return "主角头像贴图异常"
	if PlaceholderArt.get_slime_texture().get_width() != 128:
		return "史莱姆贴图应升级为 128×128"
	if PlaceholderArt.get_keyboard_warrior_texture().get_width() != 128:
		return "键盘侠贴图应升级为 128×128"
	if PlaceholderArtEnemiesExt.get_turret_enemy_texture().get_width() != 128:
		return "炮台贴图应升级为 128×128"
	if PlaceholderArtEnemiesExt.get_popup_bomber_texture().get_width() != 128:
		return "自爆弹窗贴图应升级为 128×128"
	if PlaceholderArtEnemiesExt.get_elite_kpi_texture().get_width() != 160:
		return "精英怪 KPI 监工贴图应升级为 160×160"
	return ""

func _test_battlefield_decals() -> String:
	var decals: BattlefieldDecals = BattlefieldDecals.new()
	add_child(decals)
	for i: int in range(160):
		decals.spawn_splatter(Vector2(float(i), 0.0), Color(0.4, 0.05, 0.1, 0.5), 24.0)
	var cnt: int = decals.get_decal_count()
	decals.clear_all()
	var after_clear: int = decals.get_decal_count()
	decals.queue_free()
	if cnt != BattlefieldDecals.MAX_DECALS:
		return "地面留痕上限截断异常: %d != %d" % [cnt, BattlefieldDecals.MAX_DECALS]
	if after_clear != 0:
		return "clear_all 后留痕数应为 0"
	return ""

func _test_menus() -> String:
	var mm: Control = _MAIN_MENU_SCENE.instantiate() as Control
	var pm: PauseMenu = _PAUSE_MENU_SCENE.instantiate() as PauseMenu
	if mm == null or pm == null:
		return "MainMenu 或 PauseMenu 场景实例化失败"
	add_child(mm)
	add_child(pm)
	pm.show_menu()
	var opened: bool = pm.is_open()
	pm.hide_menu()
	var closed: bool = not pm.is_open()
	mm.queue_free()
	pm.queue_free()
	if not opened or not closed:
		return "PauseMenu 开关状态切换失败"
	return ""

func _test_reroll_and_magnet() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var screen: LevelUpScreen = arena.get_node("LevelUpScreen") as LevelUpScreen
	lum.spawn_xp_orb(Vector2(420.0, 0.0), 5, Vector2.ZERO)
	var mag_count: int = lum.magnetize_all_orbs()
	lum.add_xp(LevelUpManager.get_required_xp(1) + 5)
	var before_rerolls: int = lum.rerolls_remaining
	var rerolled: bool = lum.reroll_current_draft()
	var after_rerolls: int = lum.rerolls_remaining
	var picked: bool = screen.select_card(0)
	arena.queue_free()
	TimeManager.reset()
	if mag_count < 1:
		return "magnetize_all_orbs 未吸到活跃经验球"
	if not rerolled or after_rerolls != before_rerolls - 1:
		return "reroll_current_draft 刷新次数扣减失败"
	if not picked:
		return "刷新后选卡失败"
	return ""

func _test_arena_interactions() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var run_state: RunState = arena.call("get_run_state") as RunState
	var gold_before: int = run_state.gold
	player.current_hp = player.max_hp * 0.5
	var vm: VendingMachine = arena.call("spawn_vending_machine", Vector2(200.0, 0.0)) as VendingMachine
	var ok_vm: bool = vm.trigger_interact()
	var hp_after: float = player.current_hp
	var gold_after: int = run_state.gold
	var fp: FieldPickup = arena.call("spawn_field_pickup", FieldPickup.PickupKind.MAGNET, Vector2(250.0, 0.0)) as FieldPickup
	var ok_fp: bool = fp.trigger_collect()
	arena.queue_free()
	TimeManager.reset()
	if not ok_vm or hp_after <= player.max_hp * 0.5 or gold_after != gold_before + VendingMachine.REWARD_GOLD:
		return "赛博贩卖机补给交互结算异常"
	if not ok_fp:
		return "全图磁铁掉落拾取交互失败"
	return ""

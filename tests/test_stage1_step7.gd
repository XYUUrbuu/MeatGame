extends Node
## 阶段一 · 第七步自动化验收测试（武器 Lv.5 超进化 + 3 大构筑羁绊 + 觉醒奥义 Cut-in 全屏清算）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _W02_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _R02_DATA: RelicData = preload("res://data/relics/res_relic_r02_arc_coil.tres")
const _R03_DATA: RelicData = preload("res://data/relics/res_relic_r03_cyber_beads.tres")
const _R04_DATA: RelicData = preload("res://data/relics/res_relic_r04_isekai_form.tres")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")

const _LOG_MODULE: String = "TestStage1Step7"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第七步超进化/流派羁绊/奥义Cut-in验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("Weapon_Evolution_Draft_And_Apply", _test_weapon_evolution_draft)
	_run_case("Evolved_Weapons_Combat_Mechanics", _test_evolved_weapons_combat)
	_run_case("SynergyManager_3_Builds_And_Delta_Safety", _test_synergy_manager)
	_run_case("Ultimate_CutIn_TimeStack_And_ScreenClear", _test_ultimate_cutin)
	_run_case("Arena_Step7_Full_Integration", _test_arena_step7_integration)

	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(case_name: String, fn: Callable) -> void:
	TimeManager.reset()
	DamagePipeline.reset()
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	PoolManager.release_all(XPOrb.POOL_KEY)
	var start_us: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_us) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.3f ms)" % [case_name, elapsed_ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s (%.3f ms)" % [case_name, err, elapsed_ms])

func _test_weapon_evolution_draft() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var run_state: RunState = arena.call(&"get_run_state") as RunState

	# 将 W01 升至 Lv.5 并赋予钥匙遗物 R03
	for _i: int in range(4):
		wc.upgrade_or_add_weapon(_W01_DATA)
	run_state.relics.append({"data": _R03_DATA, "stacks": 1})

	var evolved_events: Array[StringName] = []
	var cb: Callable = func(_old_id: StringName, new_id: StringName) -> void: evolved_events.append(new_id)
	EventBus.weapon_evolved.connect(cb)

	var choices: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var found_evo: bool = false
	var evo_idx: int = -1
	for i: int in range(choices.size()):
		if choices[i].kind == LevelUpManager.CardKind.EVOLUTION and choices[i].id == &"W01_EVO":
			found_evo = true
			evo_idx = i
			break

	if not found_evo:
		EventBus.weapon_evolved.disconnect(cb)
		arena.queue_free()
		return "W01 Lv.5 + 钥匙遗物 R03 时，4 选 1 应刷出 W01_EVO 超进化卡"

	# 直接通过升级流程选中该超进化卡
	lum.add_xp(LevelUpManager.get_required_xp(run_state.level))
	var current_choices: Array[LevelUpManager.DraftCard] = lum.get_current_choices()
	var pick_i: int = -1
	for j: int in range(current_choices.size()):
		if current_choices[j].kind == LevelUpManager.CardKind.EVOLUTION and current_choices[j].id == &"W01_EVO":
			pick_i = j
			break
	if pick_i >= 0:
		lum.apply_choice(pick_i)

	var is_evo: bool = wc.is_weapon_evolved(&"W01_EVO")

	# 再验证 W02 升至 Lv.5 + 钥匙遗物 R02 -> 刷出并进化为 W02_EVO
	for _k: int in range(4):
		wc.upgrade_or_add_weapon(_W02_DATA)
	run_state.relics.append({"data": _R02_DATA, "stacks": 1})
	var choices_w02: Array[LevelUpManager.DraftCard] = lum.generate_draft_choices(4)
	var found_w02_evo: bool = false
	for c2: LevelUpManager.DraftCard in choices_w02:
		if c2.kind == LevelUpManager.CardKind.EVOLUTION and c2.id == &"W02_EVO":
			found_w02_evo = true
			break
	lum.add_xp(LevelUpManager.get_required_xp(run_state.level))
	var cur2: Array[LevelUpManager.DraftCard] = lum.get_current_choices()
	var pick_w02: int = -1
	for j2: int in range(cur2.size()):
		if cur2[j2].kind == LevelUpManager.CardKind.EVOLUTION and cur2[j2].id == &"W02_EVO":
			pick_w02 = j2
			break
	if pick_w02 >= 0:
		lum.apply_choice(pick_w02)
	var is_w02_evo: bool = wc.is_weapon_evolved(&"W02_EVO")

	EventBus.weapon_evolved.disconnect(cb)
	arena.queue_free()

	if not is_evo or not evolved_events.has(&"W01_EVO") or evo_idx < 0:
		return "选中超进化卡后应进化为 W01_EVO 并触发 EventBus.weapon_evolved"
	if not found_w02_evo or not is_w02_evo or not evolved_events.has(&"W02_EVO"):
		return "W02 Lv.5 + R02 超进化为 W02_EVO 失败 (found=%s, evo=%s)" % [str(found_w02_evo), str(is_w02_evo)]
	return ""

func _test_evolved_weapons_combat() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D

	lum.grant_relic_by_id(&"S24_DAYUN_TRUCK")
	wc.evolve_weapon(&"W01", _W01_DATA.evolved_weapon_data)
	wc.evolve_weapon(&"W02", _W02_DATA.evolved_weapon_data)

	var dummy: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	dummy.max_hp = 2000.0
	dummy.current_hp = 2000.0
	dummy.position = player.position + Vector2(110.0, 0.0)
	enemies_box.add_child(dummy)

	var wave_spawns: Array[int] = [0]
	var truck_spawns: Array[int] = [0]
	wc.crit_sword_wave_spawned.connect(func(_p: PlayerProjectile, _c: AttackContext) -> void: wave_spawns[0] += 1)
	wc.truck_spawned.connect(func(_p: PlayerProjectile, _c: AttackContext) -> void: truck_spawns[0] += 1)

	var override_enemies: Array[Node2D] = [dummy]
	player.aim_direction = Vector2.RIGHT
	wc.fire_weapon_now(&"W01_EVO", 0.01, -1.0, override_enemies, true)
	var w02_evo_ok: bool = wc.fire_weapon_now(&"W02_EVO", 0.01, 0.99, override_enemies, true)
	wc.trigger_dayun_truck_cast(0.50, -1.0, override_enemies, true)

	var hp_after: float = dummy.current_hp
	arena.queue_free()

	if wave_spawns[0] < 2:
		return "W01_EVO 应必发 2 道穿透剑气，实际 %d" % wave_spawns[0]
	if not w02_evo_ok:
		return "W02_EVO 超进化加特林实机发射失败"
	if truck_spawns[0] < 1:
		return "S24 大运卡车绝技应召唤次元裂隙大运卡车，实际 %d" % truck_spawns[0]
	if hp_after >= 2000.0:
		return "超进化武器实机释放应对目标造成有效伤害"
	return ""

func _test_synergy_manager() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var sm: SynergyManager = arena.get_node("SynergyManager") as SynergyManager
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var run_state: RunState = arena.call(&"get_run_state") as RunState

	# 堆叠 martial/crit 标签至 >= 4（W01 已有 1 + R03 ×3 = 4）
	run_state.relics.append({"data": _R03_DATA, "stacks": 3})
	run_state.relics.append({"data": _R02_DATA, "stacks": 2})
	run_state.relics.append({"data": _R04_DATA, "stacks": 2})
	var res: Dictionary = sm.recompute()
	var dmg_once: float = wc.bonus_damage_multiplier
	# 重复调用 recompute 不应二次叠加属性
	sm.recompute()
	var dmg_twice: float = wc.bonus_damage_multiplier

	arena.queue_free()

	if int(res.get(SynergyManager.SYNERGY_CRIT_BLADE, 0)) != 2:
		return "暴击剑圣流应达到 2 阶，实际 %d" % int(res.get(SynergyManager.SYNERGY_CRIT_BLADE, 0))
	if int(res.get(SynergyManager.SYNERGY_THUNDER_BARRAGE, 0)) < 1:
		return "雷霆弹幕流应至少达到 1 阶"
	if int(res.get(SynergyManager.SYNERGY_MEME_SUSTAIN, 0)) < 1:
		return "整活续航流应至少达到 1 阶"
	if not is_equal_approx(dmg_once, dmg_twice):
		return "SynergyManager.recompute 重复调用不应重复叠加伤害倍率 (%.3f vs %.3f)" % [dmg_once, dmg_twice]
	return ""

func _test_ultimate_cutin() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var ult: UltimateController = arena.get_node("UltimateController") as UltimateController
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	var enemies_box: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var run_state: RunState = arena.call(&"get_run_state") as RunState

	# 放置 1 个普通敌弹与 1 只小怪
	var h: HazardBase = HazardBase.new()
	h.configure(false, 10.0, &"test_orb", Vector2.ZERO, 10.0, 10.0)
	h.position = player.position + Vector2(120.0, 0.0)
	hazards.add_child(h)

	var slime: EnemyBase = _SLIME_SCENE.instantiate() as EnemyBase
	slime.position = player.position + Vector2(160.0, 0.0)
	enemies_box.add_child(slime)

	var cast_emitted: Array[bool] = [false]
	var cb: Callable = func(_cid: StringName) -> void: cast_emitted[0] = true
	EventBus.ultimate_cast.connect(cb)

	ult.add_energy(100.0)
	var started: bool = ult.try_cast_ultimate()
	var cutin_active: bool = TimeManager.is_cutin_active()
	var invuln_during: bool = player.is_invulnerable()

	var impact_stats: Array[int] = [0, 0]
	ult.ultimate_impact_executed.connect(func(hits: int, cleared: int) -> void:
		impact_stats[0] = hits
		impact_stats[1] = cleared
	)
	ult.finish_cutin_now()

	var cutin_after: bool = TimeManager.is_cutin_active()
	var energy_after: float = run_state.ult_energy
	var cast_count: int = int(run_state.telemetry.get("ult_cast_count", 0))

	EventBus.ultimate_cast.disconnect(cb)
	arena.queue_free()

	if not started or not cast_emitted[0]:
		return "满 100 能量应成功释放觉醒奥义并发射 EventBus.ultimate_cast"
	if not cutin_active or not invuln_during:
		return "奥义 Cut-in 期间应激活 TimeManager.CUT_IN 且主角处于无敌态"
	if cutin_after or energy_after > 0.01 or cast_count < 1:
		return "Cut-in 结束后应解除冻结、清空能量并记录 ult_cast_count"
	if impact_stats[0] < 1 or impact_stats[1] < 1:
		return "奥义清算应命中全屏敌人并清除普通弹幕 (hits=%d, cleared=%d)" % [impact_stats[0], impact_stats[1]]
	return ""

func _test_arena_step7_integration() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var sm: Node = arena.get_node_or_null("SynergyManager")
	var ult: Node = arena.get_node_or_null("UltimateController")
	var overlay: Node = arena.get_node_or_null("UltimateCutinOverlay")
	arena.queue_free()
	if sm == null or ult == null or overlay == null:
		return "greybox_arena 缺少 Step 7 核心节点 (SynergyManager/UltimateController/UltimateCutinOverlay)"
	return ""

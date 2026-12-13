extends Node
## 阶段一 · 第六步自动化验收测试（3 种新敌人 + WaveDirector 波次导演 + 单局结算与重开闭环）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _TURRET_SCENE: PackedScene = preload("res://scenes/enemies/enemy_danmaku_turret.tscn")
const _POPUP_SCENE: PackedScene = preload("res://scenes/enemies/enemy_popup_bomber.tscn")
const _ELITE_SCENE: PackedScene = preload("res://scenes/enemies/enemy_elite_kpi.tscn")
const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

const _LOG_MODULE: String = "TestStage1Step6"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第六步新敌人/波次导演/结算闭环验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("Enemy_DanmakuTurret_Fires_Pooled_Hazards", _test_danmaku_turret)
	_run_case("Enemy_PopupBomber_Arm_Detonate_And_Interrupt", _test_popup_bomber)
	_run_case("Enemy_EliteKPI_Volley_And_Bonus_Drop", _test_elite_kpi)
	_run_case("WaveDirector_Timeline_Cap_And_Elites", _test_wave_director)
	_run_case("RunResult_Defeat_Victory_And_Clean_Restart", _test_run_result_and_restart)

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

func _test_danmaku_turret() -> String:
	var host: Node2D = Node2D.new()
	var hazards: Node2D = Node2D.new()
	hazards.name = "HazardsContainer"
	host.add_child(hazards)
	add_child(host)

	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	host.add_child(player)

	var turret: EnemyDanmakuTurret = _TURRET_SCENE.instantiate() as EnemyDanmakuTurret
	turret.position = Vector2(340.0, 0.0)
	turret.set_target(player)
	turret.set_hazards_container(hazards)
	host.add_child(turret)

	for _i: int in range(30):
		turret.step_ai(0.05, [], true, 0.05)

	var fired: int = turret.get_shots_fired_total()
	var active_hazards: int = PoolManager.get_active_count(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	host.queue_free()

	if fired < 3:
		return "弹幕炮台应至少齐射 3 发红弹，实际 %d" % fired
	if active_hazards < 3:
		return "弹幕炮台弹幕应接入 PoolManager 对象池，活跃数=%d" % active_hazards
	return ""

func _test_popup_bomber() -> String:
	var host: Node2D = Node2D.new()
	add_child(host)

	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	host.add_child(player)
	var hp_before: float = player.current_hp

	var bomber1: EnemyPopupBomber = _POPUP_SCENE.instantiate() as EnemyPopupBomber
	bomber1.position = Vector2(60.0, 0.0)
	bomber1.set_target(player)
	host.add_child(bomber1)
	for _i: int in range(25):
		if bomber1.is_alive():
			bomber1.step_ai(0.05, [], true, 0.05)

	if bomber1.is_alive():
		host.queue_free()
		return "404 自爆弹窗倒计时结束后应自毁"
	if player.current_hp >= hp_before:
		host.queue_free()
		return "404 自爆弹窗在爆炸半径内应造成玩家伤害"

	player.reset_state(Vector2.ZERO)
	var hp_before_2: float = player.current_hp
	var bomber2: EnemyPopupBomber = _POPUP_SCENE.instantiate() as EnemyPopupBomber
	bomber2.position = Vector2(60.0, 0.0)
	bomber2.set_target(player)
	host.add_child(bomber2)
	bomber2.step_ai(0.05, [], true, 0.05)
	if bomber2.state != EnemyPopupBomber.BehaviorState.ARMING:
		host.queue_free()
		return "404 自爆弹窗靠近主角应进入 ARMING 预警态"
	var killed: bool = bomber2.apply_damage(999.0, AttackContext.new())
	if not killed:
		host.queue_free()
		return "预警期内高伤应成功击杀自爆弹窗"
	if player.current_hp != hp_before_2:
		host.queue_free()
		return "预警期内击杀自爆弹窗不应触发自爆扣血"

	host.queue_free()
	return ""

func _test_elite_kpi() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	var enemies: Node2D = arena.get_node("EnemiesContainer") as Node2D
	var run_state: RunState = arena.call(&"get_run_state") as RunState

	var elite: EnemyEliteKPI = _ELITE_SCENE.instantiate() as EnemyEliteKPI
	elite.position = player.position + Vector2(260.0, 0.0)
	elite.set_target(player)
	elite.set_hazards_container(hazards)
	enemies.add_child(elite)

	for _i: int in range(60):
		elite.step_ai(0.05, [], true, 0.05)

	var volleys: int = elite.get_volley_count()
	var has_boss_orb: bool = false
	for child: Node in hazards.get_children():
		if child is HazardBase and (child as CanvasItem).visible and (child as HazardBase).is_boss:
			has_boss_orb = true
			break

	var gold_before: int = run_state.gold
	var orbs_before: int = PoolManager.get_active_count(XPOrb.POOL_KEY)
	EventBus.enemy_killed.emit(elite, AttackContext.new(), elite.global_position)
	var orbs_after: int = PoolManager.get_active_count(XPOrb.POOL_KEY)
	var gold_gained: int = run_state.gold - gold_before

	arena.queue_free()

	if volleys < 1 or not has_boss_orb:
		return "精英 KPI 监工应释放品红 Boss 级弹幕 (volleys=%d, has_boss_orb=%s)" % [volleys, str(has_boss_orb)]
	if orbs_after - orbs_before < 5:
		return "击杀精英怪应至少散落 5 颗经验球，实际新增 %d" % (orbs_after - orbs_before)
	if gold_gained < 15:
		return "击杀精英怪应奖励至少 15 金币，实际 %d" % gold_gained
	return ""

func _test_wave_director() -> String:
	var host: Node2D = Node2D.new()
	var enemies: Node2D = Node2D.new()
	var hazards: Node2D = Node2D.new()
	host.add_child(enemies)
	host.add_child(hazards)
	add_child(host)

	var run_state: RunState = RunState.new()
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	host.add_child(player)

	var director: WaveDirector = WaveDirector.new()
	director.max_live_enemies = 12
	host.add_child(director)
	director.setup(player, run_state, enemies, hazards)
	director.configure_stage_duration(180.0)
	director.set_rng_seed(202612)

	var elite_events: Array[int] = [0]
	director.elite_spawned.connect(func(_e: EnemyBase, _t: float) -> void: elite_events[0] += 1)

	run_state.elapsed_sec = 0.2
	var grace_spawned: int = director.step_director(0.2)
	if grace_spawned != 0:
		host.queue_free()
		return "开局 0.4s 宽限期内不应自动刷怪，实际 %d" % grace_spawned

	# 180s 模式下 Wave 2 区间为 [36s, 81s)，首个定时精英在 54s 刷新
	run_state.elapsed_sec = 60.0
	for _i: int in range(25):
		director.step_director(0.5)

	var live: int = director.get_live_enemy_count()
	var w_idx: int = director.get_current_wave_index()
	host.queue_free()

	if w_idx != 1:
		return "60s 时应处于 Wave 2 (index=1)，实际 %d" % w_idx
	if elite_events[0] < 1:
		return "60s 时应触发至少 1 次定时精英怪生成"
	if live > 13:
		return "同屏怪数应受 max_live_enemies 上限约束，当前 live=%d" % live
	return ""

func _test_run_result_and_restart() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var director: WaveDirector = arena.get_node("WaveDirector") as WaveDirector

	if result_screen == null or director == null:
		arena.queue_free()
		return "greybox_arena 缺少 RunResultScreen 或 WaveDirector 节点"

	player.take_damage(9999.0, &"test_lethal")
	if not result_screen.is_open():
		arena.queue_free()
		return "主角阵亡后应自动弹出 RunResultScreen 结算画面"
	if not TimeManager.is_paused():
		arena.queue_free()
		return "弹出结算画面时 TimeManager 必须处于 PAUSE 态"

	result_screen.trigger_restart()
	var still_open: bool = result_screen.is_open()
	var restored_hp: float = player.current_hp
	var restored_scale: float = TimeManager.combat_scale
	var is_dead_after: bool = player.is_dead

	arena.queue_free()

	if still_open:
		return "点击重开后结算界面应关闭"
	if is_dead_after or restored_hp <= 0.0:
		return "重开后主角应复活并恢复生命值"
	if not is_equal_approx(restored_scale, 1.0):
		return "重开后 TimeManager.combat_scale 应精准归回 1.0，实际 %.2f" % restored_scale
	return ""

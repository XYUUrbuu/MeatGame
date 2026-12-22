extends Node
## 阶段一 · 终局 Boss 与关卡进度系统自动化验证套件（5 组用例）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _BOSS_DATA: EnemyData = preload("res://data/enemies/res_enemy_boss_ddl.tres")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestBossProgression", "========== 开始执行 Boss 与关卡进度系统验证 ==========")
	_run_case("Boss_Texture_And_Resource_Load", _test_boss_assets)
	_run_case("Stage_Progress_And_Mode_Scaling", _test_stage_progression)
	_run_case("Boss_Spawn_And_Phase2_Transition", _test_boss_phase2)
	_run_case("Boss_Spiral_Danmaku_IsBoss_Graze_Link", _test_boss_danmaku_graze)
	_run_case("Boss_Defeat_Triggers_Victory_Result", _test_boss_defeat_victory)
	Log.info("TestBossProgression", "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	var err: String = String(fn.call())
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info("TestBossProgression", "[PASS] %s (%.3f ms)" % [label, ms])
	else:
		_failed += 1
		Log.error("TestBossProgression", "[FAIL] %s -> %s" % [label, err])

func _test_boss_assets() -> String:
	var tex: ImageTexture = PlaceholderArtEnemiesExt.get_boss_ddl_texture()
	if tex == null or tex.get_width() != 220 or tex.get_height() != 220:
		return "Boss 贴图应为 220×220"
	if _BOSS_DATA == null or _BOSS_DATA.scene == null or _BOSS_DATA.max_hp < 1000.0:
		return "Boss EnemyData 资源配置异常"
	return ""

func _test_stage_progression() -> String:
	var prev_mode: RunConfig.StageMode = RunConfig.selected_mode
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	var quick_sec: float = RunConfig.get_boss_spawn_sec()
	RunConfig.toggle_mode()
	var std_sec: float = RunConfig.get_boss_spawn_sec()
	RunConfig.selected_mode = prev_mode
	if not is_equal_approx(quick_sec, 180.0) or not is_equal_approx(std_sec, 600.0):
		return "RunConfig 双模式时长异常: %.1f / %.1f" % [quick_sec, std_sec]

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rs: RunState = arena.call("get_run_state") as RunState
	wd.configure_stage_duration(180.0)
	rs.elapsed_sec = 90.0
	var prog: float = wd.get_stage_progress()
	var markers: Array[float] = wd.get_elite_progress_markers()
	arena.queue_free()
	TimeManager.reset()
	if not is_equal_approx(prog, 0.5):
		return "关卡进度计算异常: %.2f" % prog
	if markers.size() < 2:
		return "精英进度节点数量不足"
	return ""

func _test_boss_phase2() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var boss: EnemyBossNailong = wd.force_spawn_boss() as EnemyBossNailong
	if boss == null:
		arena.queue_free()
		return "force_spawn_boss 未在第一关返回 EnemyBossNailong"
	var p1: int = boss.get_phase()
	var phase_sig: Array[int] = []
	boss.phase_changed.connect(func(np: int) -> void: phase_sig.append(np))
	boss.take_damage(boss.max_hp * 0.55)
	var p2: int = boss.get_phase()
	arena.queue_free()
	TimeManager.reset()
	if p1 != 1 or p2 != 2 or phase_sig.is_empty() or phase_sig[0] != 2:
		return "Boss P1->P2 半血阶段切换异常: p1=%d p2=%d" % [p1, p2]
	return ""

func _test_boss_danmaku_graze() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var rs: RunState = arena.call("get_run_state") as RunState
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	var boss: EnemyBossNailong = wd.force_spawn_boss() as EnemyBossNailong
	var count: int = boss.fire_laugh_ring() if boss != null else 0
	var boss_bullet: HazardBase = null
	for child: Node in hazards.get_children():
		if child is HazardBase and (child as CanvasItem).visible and (child as HazardBase).is_boss:
			boss_bullet = child as HazardBase
			break
	var energy_before: float = rs.ult_energy
	var graze_ok: bool = false
	if boss_bullet != null:
		player.try_start_dash(Vector2.RIGHT)
		var res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(boss_bullet)
		graze_ok = (res.outcome == GrazeSystem.GrazeOutcome.SUCCESS) and (rs.ult_energy >= energy_before + 11.9)
	arena.queue_free()
	TimeManager.reset()
	if count < 10 or boss_bullet == null:
		return "Boss 螺旋弹幕未生成带 is_boss=true 的弹幕"
	if not graze_ok:
		return "Boss 弹幕擦弹未正确增加 +12 奥义能量"
	return ""

func _test_boss_defeat_victory() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var result_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var boss: EnemyBossNailong = wd.force_spawn_boss() as EnemyBossNailong
	if boss == null:
		arena.queue_free()
		return "第一关 force_spawn_boss 未返回 EnemyBossNailong"
	boss.take_damage(boss.max_hp + 500.0)
	var defeated: bool = wd.is_boss_defeated()
	var opened: bool = result_screen.is_open()
	var victory: bool = result_screen.was_victory()
	arena.queue_free()
	TimeManager.reset()
	if not defeated:
		return "击杀 Boss 后 WaveDirector.is_boss_defeated 应为 true"
	if not opened or not victory:
		return "击杀 Boss 后未弹出胜利结算界面"
	return ""

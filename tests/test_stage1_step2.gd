extends Node
## 阶段一 · 第二步自动化验证测试套件（支持 Godot 4.7.2-stable headless 直接运行或编辑器 F6 运行）。
##
## 运行命令示例：
## Godot_v4.7.2-stable_win64.exe --headless --path d:\MeatGame res://tests/test_stage1_step2.tscn

const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOG_MODULE: String = "TestStage1Step2"

var _passed_cases: int = 0
var _failed_cases: int = 0
var _current_case_failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第二步移动/冲刺/擦弹/摄像机验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("Move_And_Facing: 8 向移动速率、combat_scale 缩放、4 向滞回死区与 WeaponPivot 分层", _test_move_and_facing)
	_run_case("Dash_And_IFrames: 冲刺持续/无敌帧/冷却下限 0.8s 与受击 0.65s 无敌保护", _test_dash_and_iframes)
	_run_case("Graze_Rules: 5 条防刷铁律、+8/+12 能量、原地衰减 50%、25% CD 返还与 +40% 暴击 Buff", _test_graze_rules)
	_run_case("Graze_Telemetry: RunState.telemetry 统计字段准确累计", _test_graze_telemetry)
	_run_case("Camera_Trauma: Trauma 平方衰减震屏、外部强度缩放、暂停冻结与无 NaN/越界", _test_camera_trauma)
	_run_case("GreyboxArena_Load: 灰盒验证场场景实例与 Layer 7 边界加载", _test_greybox_arena_load)

	TimeManager.reset()
	DamagePipeline.reset()
	HazardBase.reset_id_counter(1)

	Log.info(
		_LOG_MODULE,
		"========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed_cases, _failed_cases]
	)
	get_tree().quit(0 if _failed_cases == 0 else 1)

func _run_case(case_name: String, fn: Callable) -> void:
	_current_case_failures.clear()
	TimeManager.reset()
	DamagePipeline.reset()
	HazardBase.reset_id_counter(1)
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

func _spawn_player(run_state: RunState = null) -> PlayerController:
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)
	if run_state != null:
		player.bind_run_state(run_state)
	return player

func _spawn_hazard(is_boss: bool, damage: float = 10.0) -> HazardBase:
	var hazard: HazardBase = HazardBase.new()
	hazard.configure(is_boss, damage, &"test_boss_shot" if is_boss else &"test_shot", Vector2.ZERO, 10.0, 0.0)
	add_child(hazard)
	return hazard

func _test_move_and_facing() -> void:
	var player: PlayerController = _spawn_player()
	var directions: Array[Vector2] = [
		Vector2.RIGHT,
		Vector2.LEFT,
		Vector2.UP,
		Vector2.DOWN,
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
		Vector2(1.0, -1.0),
		Vector2(-1.0, -1.0),
	]

	for raw_dir: Vector2 in directions:
		player.reset_state(Vector2.ZERO)
		# 半程加速 0.02s -> 130 px/s（第三步默认导出移速调优为 260 px/s）
		player.step_simulation(0.02, raw_dir)
		_expect_approx(player.move_velocity.length(), 130.0, 0.1, "方向 %s 加速 0.02s 应达半速 130 px/s" % str(raw_dir))
		# 完整加速 0.04s -> 260 px/s（8 向一致，斜向不超速）
		player.step_simulation(0.02, raw_dir)
		_expect_approx(player.move_velocity.length(), 260.0, 0.1, "方向 %s 加速 0.04s 应达满速 260 px/s" % str(raw_dir))
		var expected_unit: Vector2 = raw_dir.normalized()
		_expect_approx(player.move_velocity.normalized().dot(expected_unit), 1.0, 0.001, "方向 %s 速度向量应归一化对齐" % str(raw_dir))
		# 松手刹停 0.03s -> 0 px/s
		player.step_simulation(0.03, Vector2.ZERO)
		_expect_approx(player.move_velocity.length(), 0.0, 0.1, "方向 %s 刹停 0.03s 应归零" % str(raw_dir))

	# 验证位移跟随 TimeManager.combat_scale（0.40）
	player.reset_state(Vector2.ZERO)
	player.step_simulation(0.04, Vector2.RIGHT)
	var start_normal_x: float = player.position.x
	player.step_simulation(TimeManager.get_entity_delta(player, 0.10), Vector2.RIGHT)
	var dist_normal: float = player.position.x - start_normal_x

	TimeManager.request_slowmo(0.15, 0.40, 10, &"test_move_scale")
	var start_slow_x: float = player.position.x
	player.step_simulation(TimeManager.get_entity_delta(player, 0.10), Vector2.RIGHT)
	var dist_slow: float = player.position.x - start_slow_x
	TimeManager.reset()
	_expect_approx(dist_normal, 26.0, 0.2, "常速 0.10s 位移应为 26 px")
	_expect_approx(dist_slow, 10.4, 0.2, "0.40 倍慢动作下 0.10s 真实时间位移应为 10.4 px")

	# 4 方向与 1.15 滞回死区验证 + flip_h + WeaponPivot.z_index
	player.update_facing_from_direction(Vector2.LEFT)
	_expect_eq(player.facing, PlayerController.FacingDirection.SIDE, "朝左应为 SIDE 视觉态")
	_expect_eq(player.body_sprite.flip_h, true, "朝左必须设置 flip_h = true")
	_expect_eq(player.weapon_pivot.z_index, 1, "侧向时 WeaponPivot.z_index 必须为 +1")

	player.update_facing_from_direction(Vector2.UP)
	_expect_eq(player.facing, PlayerController.FacingDirection.UP, "朝上应为 UP 视觉态")
	_expect_eq(player.body_sprite.flip_h, false, "朝上必须强制 flip_h = false")
	_expect_eq(player.weapon_pivot.z_index, -1, "朝上时 WeaponPivot.z_index 必须为 -1")

	player.update_facing_from_direction(Vector2.DOWN)
	_expect_eq(player.facing, PlayerController.FacingDirection.DOWN, "朝下应为 DOWN 视觉态")
	_expect_eq(player.body_sprite.flip_h, false, "朝下必须强制 flip_h = false")
	_expect_eq(player.weapon_pivot.z_index, 1, "朝下时 WeaponPivot.z_index 必须为 +1")

	player.update_facing_from_direction(Vector2(1.0, 1.14).normalized())
	_expect_eq(player.facing, PlayerController.FacingDirection.SIDE, "|y| <= |x| * 1.15 时应保持 SIDE 防止斜向抖动")
	_expect_eq(player.body_sprite.flip_h, false, "朝右下 SIDE 必须 flip_h = false")

	player.update_facing_from_direction(Vector2(1.0, 1.16).normalized())
	_expect_eq(player.facing, PlayerController.FacingDirection.DOWN, "|y| > |x| * 1.15 且 y>0 时应切入 DOWN")
	_expect_eq(player.body_sprite.flip_h, false, "切入 DOWN 必须强制 flip_h = false")

	player.update_facing_from_direction(Vector2(-1.0, -1.14).normalized())
	_expect_eq(player.facing, PlayerController.FacingDirection.SIDE, "朝左上且比值 1.14 应进入 SIDE")
	_expect_eq(player.body_sprite.flip_h, true, "朝左上 SIDE 必须 flip_h = true")

	player.update_facing_from_direction(Vector2(-1.0, -1.16).normalized())
	_expect_eq(player.facing, PlayerController.FacingDirection.UP, "朝左上且比值 1.16 应切入 UP")
	_expect_eq(player.body_sprite.flip_h, false, "切入 UP 必须强制 flip_h = false")

	# WeaponPivot 手动瞄准立即锁定、左侧 flip_v、松开 0.25s 缓冲后平滑切回最近自动索敌目标
	var near_target: Node2D = Node2D.new()
	near_target.position = Vector2(200.0, 6.0)
	var far_target: Node2D = Node2D.new()
	far_target.position = Vector2(0.0, 420.0)
	add_child(near_target)
	add_child(far_target)
	player.reset_state(Vector2.ZERO)
	player.set_auto_aim_targets([far_target, near_target])

	player.update_aim(0.016, true, Vector2.LEFT)
	_expect(player.is_manual_aim_active, "手动瞄准输入时应立即进入手动锁定向态")
	_expect_eq(player.weapon_sprite.flip_v, true, "瞄准左侧（180°）时武器贴图必须 flip_v = true")

	player.update_aim(0.20, false, Vector2.ZERO)
	_expect(player.is_manual_aim_active, "松开手动瞄准 0.20s 内仍应保持手动方向（< 0.25s）")
	_expect_eq(player.weapon_sprite.flip_v, true, "0.25s 缓冲期内武器朝向不应提前跳回")

	# 走完剩余 0.05s 缓冲后再推进自动索敌平滑旋转
	player.update_aim(0.05, false, Vector2.ZERO)
	_expect(not player.is_manual_aim_active, "松开满 0.25s 后应切回自动索敌")
	for _i: int in range(25):
		player.update_aim(0.02, false, Vector2.ZERO)
	_expect_approx(player.aim_direction.dot(Vector2.RIGHT), 1.0, 0.01, "自动索敌应平滑指向更近目标（右侧）")
	_expect_eq(player.weapon_sprite.flip_v, false, "瞄准右侧（0°）时武器贴图必须 flip_v = false")

	# 动作态优先级：Death > UltCutIn > Dash > Move > Idle
	player.reset_state(Vector2.ZERO)
	_expect_eq(player.action_state, PlayerController.ActionState.IDLE, "静止初始态应为 IDLE")
	player.step_simulation(0.02, Vector2.RIGHT)
	_expect_eq(player.action_state, PlayerController.ActionState.MOVE, "移动态应优先于 IDLE")
	player.try_start_dash(Vector2.RIGHT)
	_expect_eq(player.action_state, PlayerController.ActionState.DASH, "冲刺态应优先于 MOVE")
	player.set_ult_cutin_active(true)
	_expect_eq(player.action_state, PlayerController.ActionState.ULT_CUT_IN, "CutIn 态应优先于 DASH")
	player.set_ult_cutin_active(false)
	player.step_simulation(0.25, Vector2.ZERO)
	player.take_damage(999.0, &"lethal_test")
	player.set_ult_cutin_active(true)
	_expect_eq(player.action_state, PlayerController.ActionState.DEATH, "DEATH 态必须拥有最高优先级")

	near_target.free()
	far_target.free()
	player.free()

func _test_dash_and_iframes() -> void:
	var player: PlayerController = _spawn_player()

	# 校验 Hurtbox（Layer 1, 20×24 椭圆胶囊）与 GrazeRing（Layer 6, 仅检 Layer 4, 半径 44 px）
	_expect_eq(player.hurtbox.collision_layer, 1, "Hurtbox 必须位于 Layer 1 (player_hurtbox)")
	var hurt_shape_node: CollisionShape2D = player.hurtbox.get_node("CollisionShape2D") as CollisionShape2D
	_expect(hurt_shape_node.shape is CapsuleShape2D, "Hurtbox 应使用非缩放 CapsuleShape2D 表示 20×24 椭圆")
	if hurt_shape_node.shape is CapsuleShape2D:
		var cap: CapsuleShape2D = hurt_shape_node.shape as CapsuleShape2D
		_expect_approx(cap.radius * 2.0, 20.0, 0.001, "Hurtbox 宽度必须为 20 px")
		_expect_approx(cap.height, 24.0, 0.001, "Hurtbox 高度必须为 24 px")

	_expect_eq(player.graze_ring.collision_layer, 32, "GrazeRing 必须位于 Layer 6 (graze_ring)")
	_expect_eq(player.graze_ring.collision_mask, 8, "GrazeRing 必须仅检测 Layer 4 (enemy_hazard)")
	var graze_shape_node: CollisionShape2D = player.graze_ring.get_node("CollisionShape2D") as CollisionShape2D
	if graze_shape_node.shape is CircleShape2D:
		_expect_approx((graze_shape_node.shape as CircleShape2D).radius, 44.0, 0.001, "GrazeRing 半径必须为 44 px")

	# 校验冲刺默认冷却 2.2s 与硬下限 0.8s
	_expect_approx(player.get_effective_dash_cooldown(), 2.2, 0.001, "默认冲刺冷却必须为 2.2s")
	player.dash_cooldown_multiplier = 0.10
	player.dash_cooldown_flat_reduction = 5.0
	_expect_approx(player.get_effective_dash_cooldown(), 0.8, 0.001, "任何减冷却均不得低于下限 0.8s")
	player.dash_cooldown_multiplier = 1.0
	player.dash_cooldown_flat_reduction = 0.0

	# 冲刺持续 0.18s / Ease-Out 爆发曲线 / 无敌帧 0.22s
	_expect(player.try_start_dash(Vector2.RIGHT), "首次冲刺应成功触发")
	_expect(not player.try_start_dash(Vector2.LEFT), "冲刺进行中禁止重复起手")
	_expect_approx(player.move_velocity.length(), player.sample_dash_speed(0.0), 0.1, "冲刺起手速度必须对齐 Ease-Out 峰值")
	_expect(player.is_dashing() and player.is_in_dash_iframes(), "起手瞬间应同时处于冲刺位移与无敌帧")
	_expect(not player.take_damage(20.0, &"during_dash"), "冲刺无敌帧内必须免疫伤害")

	player.step_simulation(0.10, Vector2.LEFT)
	_expect(player.is_dashing(), "0.10s 时仍应处于冲刺中（持续 0.18s）")
	_expect(player.move_velocity.x > 0.0, "冲刺方向应优先于普通反向移动输入")

	player.step_simulation(0.08, Vector2.ZERO)
	_expect(not player.is_dashing(), "满 0.18s 后冲刺位移阶段必须结束")
	_expect(player.is_in_dash_iframes(), "0.18s 时冲刺无敌帧（0.22s）仍应剩余 0.04s")
	_expect(not player.take_damage(20.0, &"late_dash_iframe"), "0.18s–0.22s 容错无敌帧内仍须免疫伤害")

	player.step_simulation(0.04, Vector2.ZERO)
	_expect(not player.is_in_dash_iframes(), "满 0.22s 后冲刺无敌帧必须结束")

	# 受击 0.65s 无敌保护与 EventBus.player_damaged 信号校验
	var damaged_events: Array[Dictionary] = []
	var on_damaged: Callable = func(amount: float, remaining_hp: float, source_id: StringName) -> void:
		damaged_events.append({"amount": amount, "hp": remaining_hp, "src": source_id})
	EventBus.player_damaged.connect(on_damaged)

	_expect(player.take_damage(15.0, &"test_laser"), "非无敌态受击必须生效")
	_expect_eq(damaged_events.size(), 1, "受击必须发射 EventBus.player_damaged")
	if damaged_events.size() == 1:
		_expect_approx(float(damaged_events[0]["amount"]), 15.0, 0.001, "player_damaged amount 参数")
		_expect_approx(float(damaged_events[0]["hp"]), 95.0, 0.001, "player_damaged remaining_hp 参数")
		_expect_eq(damaged_events[0]["src"], &"test_laser", "player_damaged source_id 参数")

	_expect(player.is_in_hurt_iframes(), "受击后应进入 0.65s 无敌保护")
	# 受击无敌帧不能用来触发极限擦弹
	var stray_hazard: HazardBase = _spawn_hazard(false)
	var hurt_graze: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(stray_hazard)
	_expect_eq(hurt_graze.outcome, GrazeSystem.GrazeOutcome.IGNORED_NOT_INVULNERABLE, "受击保护无敌帧不得触发擦弹奖励")

	player.step_simulation(0.60, Vector2.ZERO)
	_expect(not player.take_damage(10.0, &"spam_hit"), "受击后 0.60s 仍处于保护期内应拒绝重复伤害")
	player.step_simulation(0.05, Vector2.ZERO)
	_expect(not player.is_in_hurt_iframes(), "满 0.65s 后受击无敌保护应解除")
	_expect(player.take_damage(10.0, &"after_iframe"), "保护期解除后应可再次受击")
	_expect_approx(player.current_hp, 85.0, 0.001, "第二次受击后剩余血量应为 85.0")

	EventBus.player_damaged.disconnect(on_damaged)
	stray_hazard.free()
	player.free()

func _test_graze_rules() -> void:
	var state: RunState = RunState.new()
	var player: PlayerController = _spawn_player(state)
	player.dash_cooldown_multiplier = 0.0 # 测试多轮连续冲刺时钳制为下限 0.8s

	var h1: HazardBase = _spawn_hazard(false)
	var h2: HazardBase = _spawn_hazard(false)
	var h3: HazardBase = _spawn_hazard(false)
	var h_boss: HazardBase = _spawn_hazard(true)
	var h_stat_normal: HazardBase = _spawn_hazard(false)
	var h_stat_boss: HazardBase = _spawn_hazard(true)
	var h_recovered: HazardBase = _spawn_hazard(false)
	var h_cap: HazardBase = _spawn_hazard(true)

	_expect(h1.hazard_id < h2.hazard_id and h2.hazard_id < h_boss.hazard_id, "HazardBase.hazard_id 必须全局唯一严格递增")

	var graze_events: Array[Dictionary] = []
	var spark_count: Array[int] = [0]
	var on_graze: Callable = func(hid: int, is_boss: bool, energy: float, _pos: Vector2) -> void:
		graze_events.append({"id": hid, "boss": is_boss, "energy": energy})
	var on_spark: Callable = func(_pos: Vector2) -> void:
		spark_count[0] += 1
	EventBus.graze_success.connect(on_graze)
	player.graze_system.graze_spark_triggered.connect(on_spark)

	# 1. 非冲刺无敌态忽略
	var out_of_dash: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h1)
	_expect_eq(out_of_dash.outcome, GrazeSystem.GrazeOutcome.IGNORED_NOT_INVULNERABLE, "未冲刺时应忽略擦弹")

	# 2. 正常移动中擦过普通弹：+8 能量、0.15s @ 0.40 慢动作、返还 25% 剩余 CD、+40% 暴击 Buff (2.0s)
	player.base_dash_cooldown = 2.2
	player.dash_cooldown_multiplier = 1.0
	player.try_start_dash(Vector2.RIGHT)
	player.step_simulation(0.02, Vector2.RIGHT)
	var cd_before: float = player.dash_cooldown_remaining
	var r1: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h1)
	_expect_eq(r1.outcome, GrazeSystem.GrazeOutcome.SUCCESS, "首次有效擦弹应成功")
	_expect_approx(r1.energy_gained, 8.0, 0.001, "普通弹擦弹应回复 +8 能量")
	_expect_approx(state.ult_energy, 8.0, 0.001, "RunState.ult_energy 应更新为 8.0")
	_expect_approx(r1.dash_cd_refunded_sec, cd_before * 0.25, 0.001, "应返还当前冲刺剩余冷却的 25%")
	_expect_approx(player.dash_cooldown_remaining, cd_before * 0.75, 0.001, "玩家剩余冲刺 CD 应同步扣除 25%")
	_expect_approx(TimeManager.combat_scale, 0.40, 0.001, "擦弹成功应请求 TimeManager 切至 0.40 慢动作")
	_expect_approx(Engine.time_scale, 1.0, 0.001, "擦弹慢动作严禁修改全局 Engine.time_scale")
	_expect_approx(player.graze_system.get_active_focus_crit_bonus(), 0.40, 0.001, "应激活 +40% 暴击专注 Buff")
	_expect_approx(player.graze_system.focus_buff_remaining, 2.0, 0.001, "专注 Buff 持续时长应为 2.0s")
	_expect_approx(player.graze_system.consume_focus_crit_bonus(), 0.40, 0.001, "下次攻击消费专注 Buff 应返回 +0.40")
	_expect_approx(player.graze_system.get_active_focus_crit_bonus(), 0.0, 0.001, "消费后专注 Buff 应清空")
	_expect_eq(graze_events.size(), 1, "应发射 EventBus.graze_success")

	# 3. 单次冲刺上限 1 次（即使紧接着擦过不同 hazard）
	var same_dash_second: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h2)
	_expect_eq(same_dash_second.outcome, GrazeSystem.GrazeOutcome.IGNORED_ALREADY_GRAZED_THIS_DASH, "单次冲刺最多结算 1 次擦弹奖励")

	# 4. 全局 0.80s 冷却期内再次冲刺擦弹：仅播火花，不给能量与慢动作
	TimeManager.step(0.15)
	_expect_approx(TimeManager.combat_scale, 1.0, 0.001, "0.15s 后擦弹慢动作应自动归回 1.0")
	player.step_simulation(0.30, Vector2.ZERO) # 全局 CD 剩余 0.50s
	player.current_dash_charges = 1
	player.dash_cooldown_remaining = 0.0
	player.try_start_dash(Vector2.RIGHT)
	var cd_spark_before: float = player.dash_cooldown_remaining
	var spark_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h3)
	_expect_eq(spark_res.outcome, GrazeSystem.GrazeOutcome.SPARK_ONLY_GLOBAL_COOLDOWN, "0.80s 全局冷却内应仅返回 SPARK_ONLY_GLOBAL_COOLDOWN")
	_expect_eq(spark_count[0], 1, "全局冷却内擦弹应触发 1 次轻量火花信号")
	_expect_approx(state.ult_energy, 8.0, 0.001, "全局冷却内不得增加奥义能量")
	_expect_approx(player.dash_cooldown_remaining, cd_spark_before, 0.001, "全局冷却内不得返还冲刺冷却")
	_expect_approx(TimeManager.combat_scale, 1.0, 0.001, "全局冷却内不得触发慢动作")

	# 5. 等待全局 CD 走完，校验同 hazard_id 终身防重复 & Boss 弹 +12 能量（保证位移 >= 64px）
	player.step_simulation(0.60, Vector2.RIGHT) # 累计自首次擦弹已过 0.90s >= 0.80s
	player.current_dash_charges = 1
	player.dash_cooldown_remaining = 0.0
	player.try_start_dash(Vector2.RIGHT)
	var dup_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h1)
	_expect_eq(dup_res.outcome, GrazeSystem.GrazeOutcome.IGNORED_DUPLICATE_HAZARD, "同一 hazard_id 终身不可重复擦弹")

	var boss_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h_boss)
	_expect_eq(boss_res.outcome, GrazeSystem.GrazeOutcome.SUCCESS, "有效 Boss 弹擦弹应成功")
	_expect_approx(boss_res.energy_gained, 12.0, 0.001, "Boss 弹擦弹应回复 +12 能量")
	_expect_approx(state.ult_energy, 20.0, 0.001, "累计奥义能量应为 20.0")
	# 验证专注 Buff 经过 2.0s 自动过期
	player.step_simulation(2.0, Vector2.ZERO)
	_expect_approx(player.graze_system.get_active_focus_crit_bonus(), 0.0, 0.001, "专注 Buff 满 2.0s 应自然失效")

	# 6. 反原地刷分：在原地停驻满 4.0s（净位移 < 64px），能量衰减 50%（普通 +4 / Boss +6）
	var anchor: Vector2 = Vector2(500.0, 500.0)
	player.global_position = anchor
	player.graze_system.step(0.0, anchor)
	for _step_i: int in range(21):
		player.global_position = anchor + Vector2(18.0, 0.0)
		player.graze_system.step(0.20, player.global_position)
	_expect(player.graze_system.is_stationary_penalty_active(), "4.0s 内净位移 18 px (<64 px) 必须触发原地衰减")

	player.current_dash_charges = 1
	player.try_start_dash(Vector2.RIGHT)
	var stat_n: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h_stat_normal)
	_expect(stat_n.stationary_penalty_applied, "普通弹原地擦弹应标记 stationary_penalty_applied")
	_expect_approx(stat_n.energy_gained, 4.0, 0.001, "原地衰减下普通弹能量应为 8 * 50% = +4")

	player.step_simulation(0.25, Vector2.ZERO)
	player.global_position = anchor + Vector2(24.0, 0.0)
	player.graze_system.step(0.60, player.global_position)
	player.current_dash_charges = 1
	_expect(player.try_start_dash(Vector2.RIGHT), "原地 Boss 弹测试冲刺应成功起手")
	var stat_b: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h_stat_boss)
	_expect(stat_b.stationary_penalty_applied, "Boss 弹原地擦弹应标记 stationary_penalty_applied")
	_expect_approx(stat_b.energy_gained, 6.0, 0.001, "原地衰减下 Boss 弹能量应为 12 * 50% = +6")

	# 恢复有效走位（位移 >= 64 px）后取消衰减
	player.step_simulation(0.25, Vector2.ZERO)
	player.global_position = anchor + Vector2(260.0, 0.0)
	player.graze_system.step(0.60, player.global_position)
	_expect(not player.graze_system.is_stationary_penalty_active(), "净位移恢复至 >= 64 px 后必须解除原地衰减")
	player.current_dash_charges = 1
	_expect(player.try_start_dash(Vector2.RIGHT), "解除衰减后的测试冲刺应成功起手")
	var rec_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h_recovered)
	_expect(not rec_res.stationary_penalty_applied, "解除衰减后不应再标记原地衰减")
	_expect_approx(rec_res.energy_gained, 8.0, 0.001, "解除衰减后普通弹能量应恢复 +8")

	# 7. 奥义能量上限 100 钳制校验
	state.ult_energy = 95.0
	player.step_simulation(0.25, Vector2.ZERO)
	player.global_position = anchor + Vector2(460.0, 0.0)
	player.graze_system.step(0.60, player.global_position)
	player.current_dash_charges = 1
	_expect(player.try_start_dash(Vector2.RIGHT), "能量上限测试冲刺应成功起手")
	var cap_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(h_cap)
	_expect_approx(state.ult_energy, 100.0, 0.001, "奥义能量不得超过上限 100.0")
	_expect_approx(cap_res.energy_gained, 5.0, 0.001, "达到上限时实际新增能量应为 5.0")

	Log.info(
		_LOG_MODULE,
		"Graze_Rules 明细: events=%d, sparks=%d, final_ult=%.1f" % [graze_events.size(), spark_count[0], state.ult_energy]
	)

	EventBus.graze_success.disconnect(on_graze)
	for h: HazardBase in [h1, h2, h3, h_boss, h_stat_normal, h_stat_boss, h_recovered, h_cap]:
		h.free()
	player.free()

func _test_graze_telemetry() -> void:
	var state: RunState = RunState.new()
	var player: PlayerController = _spawn_player(state)
	var h_normal: HazardBase = _spawn_hazard(false)
	var h_boss: HazardBase = _spawn_hazard(true)

	# 第 1 次冲刺：普通弹擦弹成功 (+8)
	player.try_start_dash(Vector2.RIGHT)
	player.evaluate_graze_hazard(h_normal)
	player.step_simulation(0.85, Vector2.RIGHT)

	# 第 2 次冲刺：Boss 弹擦弹成功 (+12)
	player.current_dash_charges = 1
	player.try_start_dash(Vector2.RIGHT)
	player.evaluate_graze_hazard(h_boss)
	player.step_simulation(0.85, Vector2.RIGHT)

	# 第 3 次冲刺：重复 hazard 失败
	player.current_dash_charges = 1
	player.try_start_dash(Vector2.RIGHT)
	player.evaluate_graze_hazard(h_normal)
	player.step_simulation(0.85, Vector2.RIGHT)

	# 第 4 次冲刺：空冲刺失败
	player.current_dash_charges = 1
	player.try_start_dash(Vector2.RIGHT)

	_expect_eq(int(state.telemetry.get("dash_count", -1)), 4, "telemetry.dash_count 应准确累计为 4")
	_expect_eq(int(state.telemetry.get("graze_count", -1)), 2, "telemetry.graze_count 应准确累计为 2")
	_expect_approx(float(state.telemetry.get("graze_success_rate", -1.0)), 0.5, 0.0001, "telemetry.graze_success_rate 应为 2/4 = 0.5")
	_expect_approx(state.ult_energy, 20.0, 0.001, "RunState.ult_energy 应累计为 20.0")

	Log.info(_LOG_MODULE, "Graze_Telemetry 明细: %s" % str(state.telemetry))
	h_normal.free()
	h_boss.free()
	player.free()

func _test_camera_trauma() -> void:
	var target: Node2D = Node2D.new()
	target.position = Vector2(300.0, -180.0)
	add_child(target)

	var cam: CameraController = CameraController.new()
	cam.position = Vector2.ZERO
	cam.set_noise_seed(777)
	add_child(cam)
	cam.set_follow_target(target, false)

	# 非法输入与钳制校验
	_expect_approx(cam.add_trauma(-0.5), 0.0, 0.0001, "负数 Trauma 应被忽略")
	_expect_approx(cam.add_trauma(NAN), 0.0, 0.0001, "NaN Trauma 应被忽略")
	_expect_approx(cam.add_trauma(INF), 0.0, 0.0001, "Inf Trauma 应被忽略")
	_expect_approx(cam.add_trauma(0.6), 0.6, 0.0001, "add_trauma(0.6) 后 trauma 应为 0.6")
	_expect_approx(cam.get_shake_amount(), 0.36, 0.0001, "震幅倍率必须满足 trauma^2 平方衰减关系")
	_expect_approx(cam.add_trauma(2.0), 1.0, 0.0001, "trauma 上限必须严格钳制在 1.0")

	var saw_nonzero_shake: bool = false
	for _i: int in range(15):
		cam.step_camera(0.016)
		_expect(is_finite(cam.offset.x) and is_finite(cam.offset.y) and is_finite(cam.rotation), "摄像机偏移与旋转不得出现 NaN/Inf")
		_expect(is_finite(cam.global_position.x) and is_finite(cam.global_position.y), "摄像机位置不得出现 NaN/Inf")
		_expect(absf(cam.offset.x) <= cam.max_offset_px.x + 0.001, "offset.x 不得超出 max_offset_px.x")
		_expect(absf(cam.offset.y) <= cam.max_offset_px.y + 0.001, "offset.y 不得超出 max_offset_px.y")
		_expect(absf(cam.rotation) <= cam.max_rotation_rad + 0.0001, "rotation 不得超出 max_rotation_rad")
		if cam.offset.length() > 0.01 or absf(cam.rotation) > 0.0001:
			saw_nonzero_shake = true
	_expect(saw_nonzero_shake, "高 Trauma 期间应产生非零噪声抖动偏移或旋转")
	_expect(cam.global_position.distance_to(target.position) < Vector2.ZERO.distance_to(target.position), "摄像机应朝跟随目标平滑逼近")

	# 无障碍震屏强度缩放为 0 时立即归零偏移
	cam.set_shake_intensity(0.0)
	_expect_eq(cam.offset, Vector2.ZERO, "shake_intensity=0 时 offset 必须立即归零")
	_expect_approx(cam.rotation, 0.0, 0.0001, "shake_intensity=0 时 rotation 必须立即归零")
	cam.set_shake_intensity(1.0)

	# 暂停期间冻结 Trauma 衰减
	var trauma_before_pause: float = cam.get_trauma()
	var pause_id: int = TimeManager.push_pause(&"cam_pause_test")
	cam.step_camera(2.0)
	_expect_approx(cam.get_trauma(), trauma_before_pause, 0.0001, "暂停期间 Trauma 不得衰减")
	TimeManager.pop_pause(pause_id)

	# 恢复后持续衰减至严格归零，且跟随收敛到目标点
	for _i: int in range(80):
		cam.step_camera(0.02)
	_expect_approx(cam.get_trauma(), 0.0, 0.0001, "衰减结束后 trauma 必须归零")
	_expect_eq(cam.offset, Vector2.ZERO, "衰减结束后 offset 必须归零")
	_expect_approx(cam.rotation, 0.0, 0.0001, "衰减结束后 rotation 必须归零")
	_expect(cam.global_position.distance_to(target.position) < 0.1, "平滑跟随应在充分时间后收敛至目标坐标")

	# EventBus 受击/擦弹反馈订阅验证
	EventBus.graze_success.emit(1, false, 8.0, Vector2.ZERO)
	_expect_approx(cam.get_trauma(), cam.graze_trauma, 0.0001, "graze_success 应注入轻度震屏 Trauma")
	EventBus.player_damaged.emit(10.0, 100.0, &"test")
	_expect_approx(cam.get_trauma(), clampf(cam.graze_trauma + cam.damage_trauma, 0.0, 1.0), 0.0001, "player_damaged 应叠加受击震屏 Trauma")

	cam.free()
	target.free()

func _test_greybox_arena_load() -> void:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var walls: StaticBody2D = arena.get_node("BoundaryWalls") as StaticBody2D
	_expect_eq(walls.collision_layer, 64, "灰盒竞技场边界碰撞必须位于 Layer 7 (environment)")
	var turret: Node2D = arena.get_node("TestTurret") as Node2D
	_expect(turret.is_in_group(PlayerController.AIM_TARGET_GROUP), "固定测试发弹塔应加入 aim_targets 分组便于验自动索敌")
	var arena_player: PlayerController = arena.get_node("Player") as PlayerController
	_expect(arena_player.run_state != null, "灰盒验证场主角必须绑定有效 RunState")
	arena.free()

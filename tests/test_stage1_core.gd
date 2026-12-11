extends Node
## 阶段一 · 第一步自动化验证测试套件（支持 Godot 4.7.2-stable headless 直接运行或编辑器 F6 运行）。
##
## 运行命令示例：
## Godot_v4.7.2-stable_win64.exe --headless --path d:\MeatGame res://tests/test_stage1_core.tscn

const _LOG_MODULE: String = "TestStage1"

## 仅用于测试伤害接收与击杀回报的轻量靶子节点（不涉及任何敌人 AI 或美术）。
class MockTarget extends Node2D:
	var hp: float = 10000.0
	var hit_count: int = 0
	var total_damage_taken: float = 0.0

	func apply_damage(amount: float, _ctx: AttackContext) -> bool:
		hit_count += 1
		total_damage_taken += amount
		var was_alive: bool = hp > 0.0
		hp -= amount
		return was_alive and hp <= 0.0

var _passed_cases: int = 0
var _failed_cases: int = 0
var _current_case_failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第一步核心底层验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("Config_And_Schema: 工程配置、碰撞层、输入映射、信号与 10 大数据类", _test_config_and_schema)
	_run_case("TC-01: 感电 + 落雷递归链在自触发/深度 3/连锁 6 处截断", _test_tc01_shock_lightning_chain)
	_run_case("TC-01b: 独立效果深度 3 封顶、四类白名单、超暴击与规则 12 硬上限", _test_tc01b_depth_whitelist_and_caps)
	_run_case("TC-02: 双遗物 A/B 互锁死循环经 visited_relic_ids 截断", _test_tc02_relic_cycle_guard)
	_run_case("TC-03: 同帧 60 次触发经单遗物 ICD、单目标 0.5s 上限 4 与每帧上限 24 节流", _test_tc03_same_frame_throttling)
	_run_case("TimeManager-A: 0.15s 慢动作中途暂停 5s 再恢复后精准归回 1.0", _test_time_manager_slowmo_pause_resume)
	_run_case("TimeManager-B: Pause > CutIn > SlowMo 状态栈优先级与叠加恢复", _test_time_manager_stack_precedence)
	_run_case("TimeManager-C: 局部受击顿帧 max 覆盖且不改写 Engine.time_scale", _test_time_manager_local_hitstop)

	TimeManager.reset()
	DamagePipeline.reset()

	Log.info(
		_LOG_MODULE,
		"========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed_cases, _failed_cases]
	)
	get_tree().quit(0 if _failed_cases == 0 else 1)

func _run_case(case_name: String, fn: Callable) -> void:
	_current_case_failures.clear()
	TimeManager.reset()
	DamagePipeline.reset()
	DamagePipeline.set_rng_seed(20261210)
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
	if absf(actual - expected) > tolerance:
		_current_case_failures.append(
			"%s (expected=%.5f, actual=%.5f, tol=%.5f)" % [message, expected, actual, tolerance]
		)

func _spawn_targets(count: int, hp: float = 10000.0) -> Array[MockTarget]:
	var list: Array[MockTarget] = []
	for i: int in range(count):
		var target: MockTarget = MockTarget.new()
		target.hp = hp
		target.position = Vector2(float(i) * 32.0, 0.0)
		add_child(target)
		list.append(target)
	return list

func _free_targets(targets: Array[MockTarget]) -> void:
	for target: MockTarget in targets:
		if is_instance_valid(target):
			target.free()

func _action_has_key(action: StringName, physical_key: Key) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == physical_key:
			return true
	return false

func _action_has_mouse(action: StringName, button_index: MouseButton) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == button_index:
			return true
	return false

func _action_has_joy_button(action: StringName, button_index: JoyButton) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button_index:
			return true
	return false

func _action_has_joy_axis(action: StringName, axis: JoyAxis, expected_sign: float) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var motion: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if motion.axis == axis and is_equal_approx(signf(motion.axis_value), signf(expected_sign)):
				return true
	return false

func _test_config_and_schema() -> void:
	_expect_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "forward_plus", "渲染器必须为 forward_plus")
	_expect_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920, "视口宽度必须为 1920")
	_expect_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080, "视口高度必须为 1080")
	_expect_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items", "stretch mode 必须为 canvas_items")
	_expect_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand", "stretch aspect 必须为 expand")

	var expected_layers: Array[String] = [
		"player_hurtbox",
		"enemy_body",
		"player_hitbox",
		"enemy_hazard",
		"pickup",
		"graze_ring",
		"environment",
	]
	for i: int in range(expected_layers.size()):
		var key: String = "layer_names/2d_physics/layer_%d" % (i + 1)
		_expect_eq(ProjectSettings.get_setting(key), expected_layers[i], "碰撞层 %d 名称不匹配" % (i + 1))

	var required_actions: Array[StringName] = [
		&"move_up",
		&"move_down",
		&"move_left",
		&"move_right",
		&"dash",
		&"skill_primary",
		&"skill_secondary",
		&"ultimate",
		&"manual_aim",
		&"pause",
	]
	for action: StringName in required_actions:
		_expect(InputMap.has_action(action), "缺少输入动作: %s" % String(action))

	_expect(_action_has_key(&"move_up", KEY_W) and _action_has_key(&"move_up", KEY_UP) and _action_has_joy_axis(&"move_up", JOY_AXIS_LEFT_Y, -1.0), "move_up 键位不完整")
	_expect(_action_has_key(&"move_down", KEY_S) and _action_has_key(&"move_down", KEY_DOWN) and _action_has_joy_axis(&"move_down", JOY_AXIS_LEFT_Y, 1.0), "move_down 键位不完整")
	_expect(_action_has_key(&"move_left", KEY_A) and _action_has_key(&"move_left", KEY_LEFT) and _action_has_joy_axis(&"move_left", JOY_AXIS_LEFT_X, -1.0), "move_left 键位不完整")
	_expect(_action_has_key(&"move_right", KEY_D) and _action_has_key(&"move_right", KEY_RIGHT) and _action_has_joy_axis(&"move_right", JOY_AXIS_LEFT_X, 1.0), "move_right 键位不完整")
	_expect(_action_has_key(&"dash", KEY_SPACE) and _action_has_mouse(&"dash", MOUSE_BUTTON_RIGHT) and _action_has_joy_button(&"dash", JOY_BUTTON_A), "dash 键位不完整")
	_expect(_action_has_key(&"skill_primary", KEY_SHIFT) and _action_has_joy_button(&"skill_primary", JOY_BUTTON_LEFT_SHOULDER), "skill_primary 键位不完整")
	_expect(_action_has_key(&"skill_secondary", KEY_E) and _action_has_joy_axis(&"skill_secondary", JOY_AXIS_TRIGGER_LEFT, 1.0), "skill_secondary 键位不完整")
	_expect(_action_has_key(&"ultimate", KEY_Q) and _action_has_key(&"ultimate", KEY_R) and _action_has_joy_button(&"ultimate", JOY_BUTTON_RIGHT_SHOULDER), "ultimate 键位不完整")
	_expect(_action_has_mouse(&"manual_aim", MOUSE_BUTTON_LEFT) and _action_has_joy_axis(&"manual_aim", JOY_AXIS_RIGHT_X, 1.0) and _action_has_joy_axis(&"manual_aim", JOY_AXIS_RIGHT_Y, 1.0), "manual_aim 键位不完整")
	_expect(_action_has_key(&"pause", KEY_ESCAPE) and _action_has_joy_button(&"pause", JOY_BUTTON_START), "pause 键位不完整")

	var expected_signals: Dictionary = {
		"enemy_hit": 4,
		"enemy_killed": 3,
		"weapon_cast": 3,
		"weapon_hit": 3,
		"crit_triggered": 3,
		"graze_success": 4,
		"ultimate_cast": 1,
		"player_damaged": 3,
		"relic_triggered": 2,
		"weapon_evolved": 2,
	}
	var signal_map: Dictionary = {}
	for sig_info: Dictionary in EventBus.get_signal_list():
		var sig_name: String = str(sig_info.get("name", ""))
		var sig_args: Variant = sig_info.get("args", [])
		if sig_args is Array:
			signal_map[sig_name] = (sig_args as Array).size()
	for sig_name: Variant in expected_signals.keys():
		var name_str: String = str(sig_name)
		_expect(signal_map.has(name_str), "EventBus 缺少信号: %s" % name_str)
		if signal_map.has(name_str):
			_expect_eq(signal_map[name_str], expected_signals[sig_name], "EventBus 信号参数数量不匹配: %s" % name_str)

	var char_data: CharacterData = CharacterData.new()
	_expect_approx(char_data.max_hp, 110.0, 0.001, "CharacterData.max_hp 默认值")
	_expect_approx(char_data.move_speed, 220.0, 0.001, "CharacterData.move_speed 默认值")
	_expect_approx(char_data.base_crit_chance, 0.10, 0.001, "CharacterData.base_crit_chance 默认值")
	_expect_eq(char_data.dash_charges, 1, "CharacterData.dash_charges 默认值")
	_expect_approx(char_data.dash_cooldown, 2.2, 0.001, "CharacterData.dash_cooldown 默认值")

	var weapon_data: WeaponData = WeaponData.new()
	_expect_eq(weapon_data.max_level, 5, "WeaponData.max_level 默认值")

	var relic_data: RelicData = RelicData.new()
	_expect_eq(relic_data.max_stacks, 1, "RelicData.max_stacks 默认值")
	_expect_approx(relic_data.internal_cooldown, 0.10, 0.001, "RelicData.internal_cooldown 默认值")

	var enemy_data: EnemyData = EnemyData.new()
	_expect_eq(enemy_data.is_elite, false, "EnemyData.is_elite 默认值")

	var boss_data: BossData = BossData.new()
	_expect(boss_data is EnemyData, "BossData 必须继承 EnemyData")
	_expect_approx(boss_data.phase_two_hp_ratio, 0.55, 0.001, "BossData.phase_two_hp_ratio 默认值")
	_expect_approx(boss_data.enrage_hp_ratio, 0.20, 0.001, "BossData.enrage_hp_ratio 默认值")

	var skill_data: SkillData = SkillData.new()
	_expect_eq(skill_data.id, &"", "SkillData.id 默认值")

	var wave_data: WaveData = WaveData.new()
	_expect(wave_data.enemy_weights.is_empty(), "WaveData.enemy_weights 默认为空字典")

	var run_state: RunState = RunState.new()
	_expect_eq(run_state.level, 1, "RunState.level 默认值")
	_expect_eq(run_state.exp, 0, "RunState.exp 默认值")
	_expect_eq(run_state.telemetry.get("graze_count"), 0, "RunState.telemetry.graze_count 默认值")

	var save_data: SaveData = SaveData.new()
	save_data.cache_shards = 320
	save_data.unlocked_ids = ["lin_jiaban", "W01"]
	save_data.meta_upgrades = {"hp_lv": 2}
	save_data.best_runs = [{"duration_sec": 845.0, "kills": 1420}]
	save_data.settings = {"vfx_opacity": 0.8}
	var restored: SaveData = SaveData.from_dict(save_data.to_dict())
	_expect_eq(restored.schema_version, 1, "SaveData.schema_version")
	_expect_eq(restored.cache_shards, 320, "SaveData.cache_shards 往返一致")
	_expect_eq(restored.unlocked_ids.size(), 2, "SaveData.unlocked_ids 往返一致")
	_expect_eq(int(restored.meta_upgrades.get("hp_lv", 0)), 2, "SaveData.meta_upgrades 往返一致")
	_expect_eq(restored.best_runs.size(), 1, "SaveData.best_runs 往返一致")

func _test_tc01_shock_lightning_chain() -> void:
	var targets: Array[MockTarget] = _spawn_targets(5)
	var shock_hits: Array[int] = []
	var lightning_hits: Array[int] = []
	var self_or_cycle_blocks: Array[int] = []
	var chain_cap_blocks: Array[int] = []
	var max_depth_observed: Array[int] = [0]

	var on_crit: Callable = func(hit_target: Node2D, ctx: AttackContext, _is_super_crit: bool) -> void:
		if not DamagePipeline.can_context_trigger_on_crit(ctx, true):
			return
		# 模拟导电咖啡：暴击后向 5 只密集怪中的目标尝试挂感电传导（这里显式设 ICD=0 以充分压测自触发与连锁上限）
		for candidate: MockTarget in targets:
			if candidate == hit_target and ctx.trigger_depth == 0:
				continue
			var shock_dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx,
				candidate,
				&"R09_shock_coffee",
				6.0,
				&"shock_conduction",
				-1,
				0.0,
				0.0,
				1.5,
				true,
				1
			)
			if shock_dispatch.allowed:
				shock_hits.append(shock_dispatch.context.trigger_depth)
				max_depth_observed[0] = maxi(max_depth_observed[0], shock_dispatch.context.trigger_depth)
				DamagePipeline.process_damage(shock_dispatch.context, candidate, 0.99, 0.99)
			elif shock_dispatch.block_reason == DamagePipeline.BlockReason.SELF_TRIGGER:
				self_or_cycle_blocks.append(shock_dispatch.block_reason)
			elif shock_dispatch.block_reason == DamagePipeline.BlockReason.MAX_CHAIN_REACHED:
				chain_cap_blocks.append(shock_dispatch.block_reason)

	var on_hit: Callable = func(hit_target: Node2D, ctx: AttackContext, _damage: float, _is_crit: bool) -> void:
		if not DamagePipeline.can_context_trigger_on_hit(ctx):
			return
		# 模拟雷云核心：感电命中后召唤可必暴的落雷，同时验证落雷自身无法再次触发落雷
		if ctx.source_id == &"R09_shock_coffee" or ctx.source_id == &"R10_thunder_cloud":
			var lightning_dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx,
				hit_target,
				&"R10_thunder_cloud",
				18.0,
				&"lightning_strike",
				-1,
				0.0,
				1.0,
				1.5,
				true,
				1
			)
			if lightning_dispatch.allowed:
				lightning_hits.append(lightning_dispatch.context.trigger_depth)
				max_depth_observed[0] = maxi(max_depth_observed[0], lightning_dispatch.context.trigger_depth)
				DamagePipeline.process_damage(lightning_dispatch.context, hit_target, 0.0, 0.99)
			elif lightning_dispatch.block_reason == DamagePipeline.BlockReason.SELF_TRIGGER:
				self_or_cycle_blocks.append(lightning_dispatch.block_reason)
			elif lightning_dispatch.block_reason == DamagePipeline.BlockReason.MAX_CHAIN_REACHED:
				chain_cap_blocks.append(lightning_dispatch.block_reason)

	EventBus.enemy_hit.connect(on_hit)
	EventBus.crit_triggered.connect(on_crit)

	var primary: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
	var start_usec: int = Time.get_ticks_usec()
	DamagePipeline.process_damage(primary, targets[0], 0.0, 0.99)
	var chain_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0

	EventBus.enemy_hit.disconnect(on_hit)
	EventBus.crit_triggered.disconnect(on_crit)

	var total_chain: int = DamagePipeline.get_chain_count(primary.root_attack_id)
	Log.info(
		_LOG_MODULE,
		"TC-01 明细: shock=%d, lightning=%d, total_chain=%d/%d, max_depth=%d, self_blocks=%d, chain_blocks=%d, elapsed=%.3f ms"
		% [shock_hits.size(), lightning_hits.size(), total_chain, DamagePipeline.MAX_CHAIN_COUNT, max_depth_observed[0], self_or_cycle_blocks.size(), chain_cap_blocks.size(), chain_ms]
	)

	_expect(shock_hits.size() == 3, "TC-01 应产生 3 次深度 1 感电传导（与 3 次落雷共占满 6 次连锁上限）")
	_expect(lightning_hits.size() == 3, "TC-01 应产生 3 次深度 2 落雷")
	_expect_eq(total_chain, DamagePipeline.MAX_CHAIN_COUNT, "TC-01 单次根攻击连锁总数必须封顶为 6")
	_expect(max_depth_observed[0] <= DamagePipeline.MAX_TRIGGER_DEPTH, "TC-01 触发深度不得超过 MAX_TRIGGER_DEPTH=3")
	_expect(self_or_cycle_blocks.size() > 0, "TC-01 落雷暴击试图再触发感电/落雷必须被 SELF_TRIGGER 截断")
	_expect(chain_cap_blocks.size() > 0, "TC-01 超出第 6 次连锁目标必须被 MAX_CHAIN_REACHED 截断")

	_free_targets(targets)

func _test_tc01b_depth_whitelist_and_caps() -> void:
	var targets: Array[MockTarget] = _spawn_targets(2, 100.0)
	var target: MockTarget = targets[0]

	# 验证不同效果名的严格深度边界：0 -> 1 -> 2 -> 3 放行，3 -> 4 必须被 MAX_DEPTH_REACHED 拦截
	var current: AttackContext = DamagePipeline.create_primary_context(&"W01", 28.0, 0.0, 1.5, true)
	for depth: int in range(1, DamagePipeline.MAX_TRIGGER_DEPTH + 1):
		var effect_name: StringName = StringName("chain_eff_%d" % depth)
		var step_res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			current, target, effect_name, 5.0, effect_name, -1, 0.0, 0.0, 1.5, true, 1
		)
		_expect(step_res.allowed, "深度 %d 的非重复派生应放行" % depth)
		_expect_eq(step_res.context.trigger_depth, depth, "派生深度应递增为 %d" % depth)
		current = step_res.context

	_expect(not DamagePipeline.can_context_trigger_on_hit(current), "深度 3 的 DERIVED 禁止再触发 OnHit")
	var depth4: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		current, target, &"chain_eff_4", 5.0, &"chain_eff_4", -1, 0.0, 0.0, 1.5, true, 1
	)
	_expect(not depth4.allowed, "深度 3 -> 4 必须被拦截")
	_expect_eq(depth4.block_reason, DamagePipeline.BlockReason.MAX_DEPTH_REACHED, "深度 4 拦截原因必须为 MAX_DEPTH_REACHED")

	# 验证 can_trigger_procs = false
	var primary: AttackContext = DamagePipeline.create_primary_context(&"W01", 20.0, 0.0, 1.5, true)
	var no_proc: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		primary, target, &"eff_no_proc", 5.0, &"eff_no_proc", -1, 0.0, 0.0, 1.5, false, 1
	)
	_expect(no_proc.allowed, "非递归派生本身应放行")
	var blocked_no_proc: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		no_proc.context, target, &"eff_after_no_proc", 5.0, &"eff_after_no_proc", -1, 0.0, 0.0, 1.5, false, 1
	)
	_expect_eq(blocked_no_proc.block_reason, DamagePipeline.BlockReason.PROCS_DISABLED, "can_trigger_procs=false 禁止二次派生")

	# 验证 DOT 与 ENVIRONMENTAL 白名单（禁 OnHit/OnCrit，允许 OnKill）
	var dot_ctx: AttackContext = DamagePipeline.create_dot_context(&"burn", 10.0)
	var env_ctx: AttackContext = DamagePipeline.create_environmental_context(&"crosswalk_truck", 500.0)
	_expect_eq(
		DamagePipeline.try_create_derived_context(dot_ctx, target, &"proc_from_dot", 5.0).block_reason,
		DamagePipeline.BlockReason.CATEGORY_DISALLOWED,
		"DOT 禁止触发 OnHit 派生"
	)
	_expect_eq(
		DamagePipeline.try_create_derived_context(env_ctx, target, &"proc_from_env", 5.0).block_reason,
		DamagePipeline.BlockReason.CATEGORY_DISALLOWED,
		"ENVIRONMENTAL 禁止触发 OnHit 派生"
	)
	var kill_signals: Array[StringName] = []
	var on_kill: Callable = func(_enemy: Node2D, ctx: AttackContext, _pos: Vector2) -> void:
		kill_signals.append(ctx.source_id)
	EventBus.enemy_killed.connect(on_kill)
	var env_kill: DamagePipeline.DamageResult = DamagePipeline.process_damage(env_ctx, target)
	EventBus.enemy_killed.disconnect(on_kill)
	_expect(env_kill.is_kill and env_kill.can_trigger_on_kill, "ENVIRONMENTAL 击杀仍须允许 OnKill")
	_expect_eq(kill_signals.size(), 1, "ENVIRONMENTAL 击杀须发射 enemy_killed 信号")
	var on_kill_derived: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		env_ctx, targets[1], &"death_burst", 15.0, &"death_burst", -1, 0.0, 0.0, 1.5, false, 1, true
	)
	_expect(on_kill_derived.allowed, "ENVIRONMENTAL 在 OnKill 事件中允许触发派生效果")

	# 验证超暴击溢出（140% 暴击率 -> 必暴且 40% 概率 2.5x 超暴击）
	var super_ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 100.0, 1.4, 1.5, true)
	var super_res: DamagePipeline.DamageResult = DamagePipeline.process_damage(super_ctx, targets[1], 0.95, 0.25)
	_expect(super_res.is_crit and super_res.is_super_crit, "140% 暴击率在 super_roll=0.25 时必须触发超暴击")
	_expect_approx(super_res.final_damage, 250.0, 0.001, "超暴击伤害应为 250%")

	# 验证规则 12：攻速上限 12/s（1:1 溢出转伤害倍率）与召唤物上限 8（+25%/个）
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(18.0)
	_expect_approx(aps_cap.effective_value, 12.0, 0.001, "攻速上限必须锁死 12.0 次/秒")
	_expect_approx(aps_cap.overflow_damage_multiplier, 1.5, 0.001, "18/s 溢出攻速应转化为 1.5x 伤害倍率")

	var summon_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_summon_cap(10)
	_expect_approx(summon_cap.effective_value, 8.0, 0.001, "玩家召唤物硬上限必须锁死 8 个")
	_expect_approx(summon_cap.overflow_damage_multiplier, 1.5, 0.001, "溢出 2 个召唤物应转化为 1.5x 伤害倍率")

	_free_targets(targets)

func _test_tc02_relic_cycle_guard() -> void:
	const RELIC_A_ID: int = 101
	const RELIC_B_ID: int = 102
	var targets: Array[MockTarget] = _spawn_targets(1)
	var target: MockTarget = targets[0]
	var trace: Array[String] = []
	var cycle_block_reasons: Array[int] = []
	var recorded_visited_a: Array[int] = []
	var recorded_visited_b: Array[int] = []

	var on_hit: Callable = func(hit_target: Node2D, ctx: AttackContext, _damage: float, _is_crit: bool) -> void:
		if ctx.category == AttackContext.DamageCategory.PRIMARY:
			trace.append("PRIMARY")
			var dispatch_a: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx, hit_target, &"relic_a", 10.0, &"spark_a", RELIC_A_ID, 0.0, 0.0, 1.5, true, 1
			)
			if dispatch_a.allowed:
				for rid: int in dispatch_a.context.visited_relic_ids:
					recorded_visited_a.append(rid)
				DamagePipeline.process_damage(dispatch_a.context, hit_target)
		elif ctx.source_id == &"relic_a":
			trace.append("RELIC_A")
			var dispatch_b: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx, hit_target, &"relic_b", 10.0, &"wave_b", RELIC_B_ID, 0.0, 0.0, 1.5, true, 1
			)
			if dispatch_b.allowed:
				for rid: int in dispatch_b.context.visited_relic_ids:
					recorded_visited_b.append(rid)
				DamagePipeline.process_damage(dispatch_b.context, hit_target)
		elif ctx.source_id == &"relic_b":
			trace.append("RELIC_B")
			# 故意使用全新 effect_id（&"spark_a_return"），确保本次截断精确命中规则 11 的 visited_relic_ids
			var loop_back_a: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
				ctx, hit_target, &"relic_a", 10.0, &"spark_a_return", RELIC_A_ID, 0.0, 0.0, 1.5, true, 1
			)
			if loop_back_a.allowed:
				DamagePipeline.process_damage(loop_back_a.context, hit_target)
			else:
				cycle_block_reasons.append(loop_back_a.block_reason)

	EventBus.enemy_hit.connect(on_hit)
	var primary: AttackContext = DamagePipeline.create_primary_context(&"W01", 28.0, 0.0, 1.5, true)
	DamagePipeline.process_damage(primary, target)
	EventBus.enemy_hit.disconnect(on_hit)

	_expect_eq(trace, ["PRIMARY", "RELIC_A", "RELIC_B"], "TC-02 执行链必须严格为 Primary -> A -> B 后终止")
	_expect_eq(PackedInt32Array(recorded_visited_a), PackedInt32Array([RELIC_A_ID]), "TC-02 触发 A 后 visited_relic_ids 必须为 [101]")
	_expect_eq(PackedInt32Array(recorded_visited_b), PackedInt32Array([RELIC_A_ID, RELIC_B_ID]), "TC-02 触发 B 后 visited_relic_ids 必须依次记录 [101, 102]")
	_expect_eq(cycle_block_reasons, [DamagePipeline.BlockReason.RELIC_CYCLE], "TC-02 回呼遗物 A 必须被 RELIC_CYCLE 拦截")

	# 补充验证 StringName 遗物 ID 映射辅助入口
	var p2: AttackContext = DamagePipeline.create_primary_context(&"W01", 28.0, 0.0, 1.5, true)
	var r_a: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_relic_derived_context(
		p2, target, &"R_TEST_A", 5.0, &"eff_ra", 0.0, 0.0, 1.5, true, 1
	)
	var r_b: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_relic_derived_context(
		r_a.context, target, &"R_TEST_B", 5.0, &"eff_rb", 0.0, 0.0, 1.5, true, 1
	)
	var r_loop: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_relic_derived_context(
		r_b.context, target, &"R_TEST_A", 5.0, &"eff_ra_2", 0.0, 0.0, 1.5, true, 1
	)
	_expect_eq(r_loop.block_reason, DamagePipeline.BlockReason.RELIC_CYCLE, "StringName 映射入口同样须被 RELIC_CYCLE 拦截")

	Log.info(_LOG_MODULE, "TC-02 明细: trace=%s, visited_relic_ids=%s" % [str(trace), str(recorded_visited_b)])
	_free_targets(targets)

func _test_tc03_same_frame_throttling() -> void:
	var targets: Array[MockTarget] = _spawn_targets(40)

	# 子验证 A：单遗物 ICD = 0.08s（同帧 60 次请求仅放行 1 次，其余 59 次被 RELIC_ICD 拦截）
	var icd_allowed: int = 0
	var icd_blocked: int = 0
	var relic_r10_id: int = DamagePipeline.get_relic_runtime_id(&"R10")
	for i: int in range(60):
		var bullet: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
		var res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			bullet, targets[i % 40], &"R10", 20.0, &"lightning_strike", relic_r10_id, 0.08
		)
		if res.allowed:
			icd_allowed += 1
		elif res.block_reason == DamagePipeline.BlockReason.RELIC_ICD:
			icd_blocked += 1

	_expect_eq(icd_allowed, 1, "TC-03a 同帧单遗物 ICD=0.08s 仅应放行 1 次")
	_expect_eq(icd_blocked, 59, "TC-03a 同帧其余 59 次必须被 RELIC_ICD 拦截")

	DamagePipeline.advance_clock(0.04)
	var mid_icd_bullet: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
	var mid_icd_res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		mid_icd_bullet, targets[1], &"R10", 20.0, &"lightning_strike", relic_r10_id, 0.08
	)
	_expect_eq(mid_icd_res.block_reason, DamagePipeline.BlockReason.RELIC_ICD, "TC-03a 经过 0.04s 仍应处于 ICD 中")

	DamagePipeline.advance_clock(0.04)
	var after_icd_bullet: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
	var after_icd_res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		after_icd_bullet, targets[2], &"R10", 20.0, &"lightning_strike", relic_r10_id, 0.08
	)
	_expect(after_icd_res.allowed, "TC-03a 经过 0.08s 后 ICD 必须解除")

	# 子验证 B：单目标 0.5s 滑动窗口内同效果最多命中 4 次
	DamagePipeline.reset()
	var single_target: MockTarget = targets[0]
	var window_allowed: int = 0
	var window_blocked: int = 0
	for i: int in range(10):
		var bullet: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
		var res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			bullet, single_target, &"R10", 20.0, &"lightning_strike", -1, 0.0
		)
		if res.allowed:
			window_allowed += 1
		elif res.block_reason == DamagePipeline.BlockReason.TARGET_WINDOW_CAP:
			window_blocked += 1

	_expect_eq(window_allowed, DamagePipeline.MAX_SAME_EFFECT_HITS_PER_TARGET, "TC-03b 单目标 0.5s 窗口内仅应放行 4 次")
	_expect_eq(window_blocked, 6, "TC-03b 单目标超出 4 次后的 6 次请求必须被 TARGET_WINDOW_CAP 拦截")

	DamagePipeline.advance_clock(0.30)
	var mid_win_res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true),
		single_target, &"R10", 20.0, &"lightning_strike", -1, 0.0
	)
	_expect_eq(mid_win_res.block_reason, DamagePipeline.BlockReason.TARGET_WINDOW_CAP, "TC-03b 经过 0.30s 仍应受 0.5s 窗口限制")

	DamagePipeline.advance_clock(0.20)
	var after_win_res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true),
		single_target, &"R10", 20.0, &"lightning_strike", -1, 0.0
	)
	_expect(after_win_res.allowed, "TC-03b 滑出 0.50s 窗口后应恢复放行")

	# 子验证 C：同帧 60 次跨 40 个目标的派生请求命中每帧全局上限 24，其余 36 次跳过 VFX 并按 70% 合并结算
	DamagePipeline.reset()
	var frame_allowed: int = 0
	var frame_vfx_count: int = 0
	var frame_degraded: int = 0
	var overflow_expected_total: float = 0.0
	for i: int in range(60):
		var target: MockTarget = targets[i % 40]
		var bullet: AttackContext = DamagePipeline.create_primary_context(&"W02", 11.0, 1.0, 1.5, true)
		var res: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
			bullet, target, &"R10", 20.0, &"lightning_strike", -1, 0.0
		)
		if res.allowed:
			frame_allowed += 1
			if res.spawn_vfx:
				frame_vfx_count += 1
		elif res.block_reason == DamagePipeline.BlockReason.FRAME_TRIGGER_CAP:
			_expect(not res.spawn_vfx and res.degraded_by_frame_cap, "TC-03c 超限请求必须关闭特效并标记降级")
			frame_degraded += 1
			overflow_expected_total += res.merged_overflow_damage

	_expect_eq(frame_allowed, DamagePipeline.MAX_TRIGGERS_PER_FRAME, "TC-03c 每帧全局放行上限必须精确为 24")
	_expect_eq(frame_vfx_count, DamagePipeline.MAX_TRIGGERS_PER_FRAME, "TC-03c 每帧最多生成 24 道落雷特效")
	_expect_eq(frame_degraded, 36, "TC-03c 剩余 36 次请求必须进入 FRAME_TRIGGER_CAP 降级合并")
	_expect_eq(DamagePipeline.get_frame_trigger_count(), 24, "TC-03c get_frame_trigger_count 应为 24")
	_expect_approx(overflow_expected_total, 36.0 * 20.0 * 0.70, 0.001, "TC-03c 合并溢出伤害总额必须等于 36 * 20 * 0.70")

	var flushed: Array[Dictionary] = DamagePipeline.flush_overflow_damage()
	var flushed_sum: float = 0.0
	for record: Dictionary in flushed:
		flushed_sum += float(record.get("damage", 0.0))
	_expect_approx(flushed_sum, 504.0, 0.001, "TC-03c flush_overflow_damage 实际结算伤害应为 504.0")
	_expect_approx(DamagePipeline.get_pending_overflow_damage(targets[24]), 0.0, 0.001, "TC-03c 结算后待合并伤害应清零")

	DamagePipeline.begin_new_frame(0.016)
	_expect_eq(DamagePipeline.get_frame_trigger_count(), 0, "TC-03c 切入新帧后触发计数必须清零")

	Log.info(
		_LOG_MODULE,
		"TC-03 明细: ICD(pass=%d, block=%d), TargetWindow(pass=%d, block=%d), FrameCap(pass=%d, degraded=%d, merged_dmg=%.1f)"
		% [icd_allowed, icd_blocked, window_allowed, window_blocked, frame_allowed, frame_degraded, flushed_sum]
	)
	_free_targets(targets)

func _test_time_manager_slowmo_pause_resume() -> void:
	var lowpass_events: Array[bool] = []
	var on_lowpass: Callable = func(enabled: bool, _cutoff: float, _vol_db: float) -> void:
		lowpass_events.append(enabled)
	TimeManager.audio_lowpass_changed.connect(on_lowpass)

	var slowmo_id: int = TimeManager.request_slowmo(0.15, 0.40, 10, &"graze")
	_expect(slowmo_id > 0, "慢动作请求必须返回有效句柄")
	_expect_approx(TimeManager.combat_scale, 0.40, 0.0001, "慢动作生效时 combat_scale 应为 0.40")
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.SLOW_MO, "当前状态应为 SLOW_MO")
	_expect(TimeManager.is_audio_lowpass_active, "慢动作期间音频域低通应开启")
	_expect_approx(Engine.time_scale, 1.0, 0.0001, "慢动作严禁修改全局 Engine.time_scale")

	# 推进 0.075s（进行到一半）
	TimeManager.step(0.075)
	_expect_approx(TimeManager.combat_scale, 0.40, 0.0001, "慢动作中途 combat_scale 仍应为 0.40")
	_expect_approx(TimeManager.get_remaining_time(slowmo_id), 0.075, 0.0001, "慢动作剩余时间应为 0.075s")

	# 暂停并模拟停留在暂停界面 5.0 秒
	var pause_id: int = TimeManager.push_pause(&"esc_menu")
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.PAUSE, "暂停后状态应切换为 PAUSE")
	_expect_approx(TimeManager.combat_scale, 0.0, 0.0001, "暂停期间 combat_scale 应为 0.0")
	_expect(get_tree().paused, "暂停期间 SceneTree.paused 必须为 true")
	_expect_approx(Engine.time_scale, 1.0, 0.0001, "暂停严禁修改全局 Engine.time_scale")

	TimeManager.step(5.0)
	_expect_approx(TimeManager.get_remaining_time(slowmo_id), 0.075, 0.0001, "暂停 5 秒期间慢动作剩余时间必须完全冻结")

	# 恢复运行
	_expect(TimeManager.pop_pause(pause_id), "pop_pause 应成功释放对应句柄")
	_expect(not get_tree().paused, "恢复后 SceneTree.paused 必须回到 false")
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.SLOW_MO, "恢复后应精准回到被挂起的 SLOW_MO")
	_expect_approx(TimeManager.combat_scale, 0.40, 0.0001, "恢复瞬间 combat_scale 应仍为 0.40")

	TimeManager.step(0.04)
	_expect_approx(TimeManager.combat_scale, 0.40, 0.0001, "恢复后经过 0.04s（剩余 0.035s）应保持 0.40")

	TimeManager.step(0.035)
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.NORMAL, "慢动作走完后状态应归回 NORMAL")
	_expect_approx(TimeManager.combat_scale, 1.0, 0.0001, "慢动作走完后 combat_scale 必须归回 1.0")
	_expect(not TimeManager.is_audio_lowpass_active, "恢复正常后音频域低通应关闭")
	_expect_approx(Engine.time_scale, 1.0, 0.0001, "全程 Engine.time_scale 必须始终保持 1.0")
	_expect(lowpass_events.size() >= 2 and lowpass_events[0] == true and lowpass_events[lowpass_events.size() - 1] == false, "音频低通信号应正确开关")

	TimeManager.audio_lowpass_changed.disconnect(on_lowpass)

func _test_time_manager_stack_precedence() -> void:
	var low_slow: int = TimeManager.request_slowmo(0.15, 0.40, 5, &"graze")
	var high_slow: int = TimeManager.request_slowmo(0.10, 0.25, 20, &"boss_finisher")
	_expect_approx(TimeManager.combat_scale, 0.25, 0.0001, "同层更高优先级慢动作应生效")

	var cutin_id: int = TimeManager.request_cutin(0.02, 0.45, 0, &"ult_cutin")
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.CUT_IN, "CutIn 优先级必须高于 SlowMo")
	_expect_approx(TimeManager.combat_scale, 0.02, 0.0001, "CutIn 倍率应为 0.02")

	TimeManager.step(0.20)
	_expect_approx(TimeManager.get_remaining_time(cutin_id), 0.25, 0.0001, "CutIn 自身计时应推进")
	_expect_approx(TimeManager.get_remaining_time(high_slow), 0.10, 0.0001, "CutIn 期间下层 SlowMo 计时必须挂起")
	_expect_approx(TimeManager.get_remaining_time(low_slow), 0.15, 0.0001, "CutIn 期间下层 SlowMo 计时必须挂起")

	var p_esc: int = TimeManager.push_pause(&"esc_menu")
	var p_lvl: int = TimeManager.push_pause(&"level_up")
	_expect(TimeManager.is_paused() and get_tree().paused, "双层 Pause 压入后必须暂停")
	TimeManager.release_request(p_esc)
	_expect(TimeManager.is_paused() and get_tree().paused, "仅释放一层 Pause 时仍须保持暂停")
	TimeManager.release_request(p_lvl)
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.CUT_IN, "两层 Pause 全部释放后应回到 CUT_IN")

	TimeManager.step(0.25)
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.SLOW_MO, "CutIn 结束后应回到挂起的 SLOW_MO")
	_expect_approx(TimeManager.combat_scale, 0.25, 0.0001, "应恢复高优先级慢动作 0.25")

	TimeManager.step(0.10)
	_expect_approx(TimeManager.combat_scale, 0.40, 0.0001, "高优先级慢动作结束后应落回 0.40")

	TimeManager.step(0.05)
	_expect_eq(TimeManager.get_active_state(), TimeManager.TimeState.NORMAL, "全部请求结束后应归回 NORMAL")
	_expect_approx(TimeManager.combat_scale, 1.0, 0.0001, "最终 combat_scale 必须为 1.0")
	_expect_eq(TimeManager.get_stack_depth(), 0, "最终状态栈深度必须为 0")

func _test_time_manager_local_hitstop() -> void:
	var targets: Array[MockTarget] = _spawn_targets(2)
	var entity_a: MockTarget = targets[0]
	var entity_b: MockTarget = targets[1]

	TimeManager.apply_hitstop(entity_a, 0.04)
	_expect_approx(Engine.time_scale, 1.0, 0.0001, "局部顿帧严禁修改全局 Engine.time_scale")
	_expect_approx(TimeManager.combat_scale, 1.0, 0.0001, "局部顿帧严禁修改 combat_scale")
	_expect_approx(TimeManager.get_entity_delta(entity_a, 0.016), 0.0, 0.0001, "受顿帧实体 delta 必须为 0.0")
	_expect_approx(TimeManager.get_entity_delta(entity_b, 0.016), 0.016, 0.0001, "未受顿帧实体 delta 不得受影响")

	# 连续触发取最大值 max(current, new)，严禁无限叠加
	TimeManager.apply_hitstop(entity_a, 0.03)
	_expect_approx(TimeManager.get_hitstop_remaining(entity_a), 0.04, 0.0001, "更短顿帧不得缩短已有顿帧")
	TimeManager.apply_hitstop(entity_a, 0.05)
	_expect_approx(TimeManager.get_hitstop_remaining(entity_a), 0.05, 0.0001, "更长顿帧应覆盖而非叠加")

	var pause_id: int = TimeManager.push_pause(&"esc_menu")
	TimeManager.step(1.0)
	_expect_approx(TimeManager.get_hitstop_remaining(entity_a), 0.05, 0.0001, "暂停期间局部顿帧剩余时间必须冻结")
	TimeManager.pop_pause(pause_id)

	TimeManager.step(0.05)
	_expect(not TimeManager.is_in_hitstop(entity_a), "经过 0.05s 后局部顿帧必须解除")
	_expect_approx(TimeManager.get_entity_delta(entity_a, 0.016), 0.016, 0.0001, "解除后实体 delta 恢复正常")

	_free_targets(targets)

extends Node
## 阶段一 · 第三步自动化验证测试套件（支持 Godot 4.7.2-stable headless 直接运行或编辑器 F6 运行）。
##
## 运行命令示例：
## Godot_v4.7.2-stable_win64.exe --headless --path d:\MeatGame res://tests/test_stage1_step3.tscn

const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _KEYBOARD_SCENE: PackedScene = preload("res://scenes/enemies/enemy_keyboard_warrior.tscn")
const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _W02_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _LOG_MODULE: String = "TestStage1Step3"

var _passed_cases: int = 0
var _failed_cases: int = 0
var _current_case_failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第三步手感/对象池/VFX/武器/小怪验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("PoolManager_Lifecycle_And_Caps: 借出/归还无泄漏、防重复归还与硬上限校验", _test_pool_manager)
	_run_case("Dash_Buffer_Curve_And_Feedback: 0.12s 冲刺缓冲、Ease-Out 曲线、残影与速度线/擦弹特效", _test_dash_buffer_and_feedback)
	_run_case("Weapons_And_VFX_Loop: W01/W02 经 DamagePipeline 扣血、暴击剑气、擦弹暴击加成与闪白/顿帧", _test_weapons_and_vfx)
	_run_case("Enemies_Separation_And_StateMachine: 史莱姆分离力弹性压扁与键盘侠预警冲锋状态机", _test_enemies_ai)
	_run_case("Arena_HDR_And_Wave_Spawn: HDR Glow 环境配置、武器开关与一键刷 15 只测试怪潮", _test_arena_hdr_and_wave)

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

func _test_pool_manager() -> void:
	const STRICT_KEY: StringName = &"test_strict_pool"
	const RING_KEY: StringName = &"test_ring_pool"
	PoolManager.clear_pool(STRICT_KEY)
	PoolManager.clear_pool(RING_KEY)

	var created_count: Array[int] = [0]
	var ok_strict: bool = PoolManager.register_factory_pool(
		STRICT_KEY,
		func() -> Node:
			created_count[0] += 1
			return Node2D.new(),
		4,
		2,
		false
	)
	_expect(ok_strict, "严格上限池应注册成功")
	_expect_eq(created_count[0], 2, "prewarm=2 应恰好预分配 2 个节点")
	_expect_eq(PoolManager.get_available_count(STRICT_KEY), 2, "初始闲置数应为 2")
	_expect_eq(PoolManager.get_active_count(STRICT_KEY), 0, "初始活跃数应为 0")

	var borrowed: Array[Node] = []
	for _i: int in range(4):
		var n: Node = PoolManager.acquire(STRICT_KEY)
		_expect(n != null, "上限 4 内借出不应为空")
		if n != null:
			borrowed.append(n)
	_expect_eq(PoolManager.acquire(STRICT_KEY), null, "严格模式达到上限 4 时第 5 次借出必须返回 null")
	_expect_eq(created_count[0], 4, "总实例化数不得超过 max_size=4")

	# 归还与防重复归还
	_expect(PoolManager.release_node(borrowed[0]), "release_node 首次归还应成功")
	_expect(not PoolManager.release_node(borrowed[0]), "重复归还同一节点必须被拦截返回 false")
	_expect_eq(PoolManager.get_active_count(STRICT_KEY), 3, "归还 1 个后活跃数应为 3")
	_expect_eq(PoolManager.get_available_count(STRICT_KEY), 1, "归还 1 个后闲置数应为 1")

	var reused: Node = PoolManager.acquire(STRICT_KEY)
	_expect(reused == borrowed[0], "再次借出应复用已归还实例而非新建")
	_expect_eq(created_count[0], 4, "复用后总分配数仍应为 4")

	PoolManager.release_all(STRICT_KEY)
	_expect_eq(PoolManager.get_active_count(STRICT_KEY), 0, "release_all 后活跃数必须为 0")
	_expect_eq(PoolManager.get_total_count(STRICT_KEY), 4, "release_all 不应丢失池内节点")

	# recycle_oldest 复用最旧节点模式
	PoolManager.register_factory_pool(RING_KEY, func() -> Node: return Node2D.new(), 3, 0, true)
	var r0: Node = PoolManager.acquire(RING_KEY)
	var _r1: Node = PoolManager.acquire(RING_KEY)
	var _r2: Node = PoolManager.acquire(RING_KEY)
	var r3: Node = PoolManager.acquire(RING_KEY)
	_expect(r3 == r0, "recycle_oldest 达上限时应优先复用最早借出的节点")
	_expect_eq(PoolManager.get_total_count(RING_KEY), 3, "recycle_oldest 总节点数不得突破上限 3")

	# 验证伤害跳字对象池严格遵守 SSOT 上限 120
	_expect_eq(PoolManager.get_max_size(PoolManager.KEY_DAMAGE_NUMBER), 120, "伤害跳字对象池上限必须为 120")
	for i: int in range(150):
		VFXManager.spawn_damage_number(Vector2(float(i), 0.0), 15.0, false, false)
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER), 120, "连刷 150 个跳字后活跃数必须钳制为 120")
	_expect_eq(PoolManager.get_total_count(PoolManager.KEY_DAMAGE_NUMBER), 120, "连刷 150 个跳字后总分配数必须钳制为 120")

	PoolManager.clear_pool(STRICT_KEY)
	PoolManager.clear_pool(RING_KEY)
	_expect(not PoolManager.has_pool(STRICT_KEY), "clear_pool 后应注销该池")

func _test_dash_buffer_and_feedback() -> void:
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)

	# 默认移速为 260 px/s，绑定附录 A.2 CharacterData 时仍尊重其 220 px/s
	_expect_approx(player.move_speed, 260.0, 0.01, "PlayerController 默认导出移速应为 260 px/s")
	var default_char: CharacterData = CharacterData.new()
	player.apply_character_data(default_char)
	_expect_approx(player.move_speed, 220.0, 0.01, "显式绑定默认 CharacterData 时应使用 220 px/s")
	player.character_data = null
	player.apply_character_data()
	_expect_approx(player.move_speed, 260.0, 0.01, "清空 CharacterData 后应恢复 260 px/s")

	# Ease-Out 冲刺曲线校验：前 40% 高速爆发，后 60% 顺滑收尾至约 260 px/s
	var s0: float = player.sample_dash_speed(0.0)
	var s_mid: float = player.sample_dash_speed(0.40)
	var s_late: float = player.sample_dash_speed(0.75)
	var s_end: float = player.sample_dash_speed(1.0)
	_expect(s0 > s_mid and s_mid > s_late and s_late > s_end, "冲刺速度曲线必须严格单调 Ease-Out 衰减")
	_expect_approx(s_end, 260.4, 1.0, "冲刺末尾速度应顺滑衔接 260 px/s 奔跑速度")

	# 冲刺残影（0.03s 间隔）与速度线（0.18s 淡出）
	_expect(player.try_start_dash(Vector2.RIGHT), "初次冲刺应成功起手")
	_expect(VFXManager.get_speedlines_intensity() > 0.4, "冲刺起手应立即触发全屏极坐标速度线")
	for _i: int in range(6):
		player.step_simulation(0.03, Vector2.RIGHT)
	var ghost_active: int = PoolManager.get_active_count(PoolManager.KEY_GHOST_TRAIL)
	_expect(ghost_active >= 6, "0.18s 冲刺每 0.03s 生成残影，活跃残影数应 >= 6 (actual=%d)" % ghost_active)
	VFXManager.step_vfx(0.18)
	_expect_approx(VFXManager.get_speedlines_intensity(), 0.0, 0.001, "速度线 0.18s 后应平滑归零")

	# 冲刺输入缓冲：剩余冷却 0.10s（<= 0.12s）时按下，归零瞬间自动沿缓冲方向触发冲刺
	player.current_dash_charges = 0
	player.dash_cooldown_remaining = 0.10
	player.step_simulation(0.02, Vector2.UP, true)
	_expect(not player.is_dashing(), "冷却未归零时缓冲按键不应提前偷跑冲刺")
	_expect(player.get_dash_buffer_remaining() > 0.0, "冷却期内按下冲刺应写入输入缓冲")
	player.step_simulation(0.08, Vector2.ZERO, false)
	_expect(player.is_dashing(), "冷却剩余 0.10s 归零瞬间必须自动触发已缓冲的冲刺")
	_expect_approx(player.dash_direction.dot(Vector2.UP), 1.0, 0.01, "自动触发的缓冲冲刺应保留按键时的方向")

	# 冲刺输入缓冲边界：剩余冷却恰好 0.12s 应触发
	player.reset_state(Vector2.ZERO)
	player.current_dash_charges = 0
	player.dash_cooldown_remaining = 0.12
	player.step_simulation(0.12, Vector2.LEFT, true)
	_expect(player.is_dashing(), "冷却恰好剩余 0.12s 时按下冲刺应命中缓冲触发")

	# 冲刺输入缓冲负例：剩余冷却 0.15s（> 0.12s）不应在冷却归零时误触发
	player.reset_state(Vector2.ZERO)
	player.current_dash_charges = 0
	player.dash_cooldown_remaining = 0.15
	player.step_simulation(0.05, Vector2.RIGHT, true)
	player.step_simulation(0.12, Vector2.RIGHT, false)
	_expect(not player.is_dashing(), "冷却剩余 0.15s（超过 0.12s 缓冲窗口）时不应自动触发冲刺")

	# 擦弹成功触发漫画字效“唰！”、青白扩散环与高强度速度线
	VFXManager.reset()
	player.reset_state(Vector2.ZERO)
	var hazard: HazardBase = HazardBase.new()
	hazard.configure(false, 10.0, &"test_orb", Vector2.ZERO, 10.0, 0.0)
	add_child(hazard)
	player.try_start_dash(Vector2.RIGHT)
	var graze_res: GrazeSystem.GrazeResult = player.evaluate_graze_hazard(hazard)
	_expect_eq(graze_res.outcome, GrazeSystem.GrazeOutcome.SUCCESS, "擦弹应成功触发特效")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_COMIC_TEXT), 1, "擦弹成功应弹出 1 个“唰！”漫画字效")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_GRAZE_RING), 1, "擦弹成功应生成 1 个扩散发光环")
	_expect_approx(VFXManager.get_speedlines_intensity(), 0.95, 0.01, "擦弹成功应将速度线抬升至 0.95 峰值")

	Log.info(_LOG_MODULE, "Dash 曲线采样: t0=%.1f, t0.4=%.1f, t0.75=%.1f, t1.0=%.1f, ghosts=%d" % [s0, s_mid, s_late, s_end, ghost_active])
	hazard.free()
	player.free()

func _test_weapons_and_vfx() -> void:
	_expect_eq(_W01_DATA.id, &"W01", "W01 资源 ID 应为 W01")
	_expect_approx(_W01_DATA.base_damage, 34.0, 0.001, "W01 基础伤害应为 34")
	_expect_approx(_W01_DATA.base_cooldown, 0.90, 0.001, "W01 基础冷却应为 0.90s")
	_expect_approx(_W01_DATA.range_px, 140.0, 0.001, "W01 范围应为 140px")
	_expect_eq(_W02_DATA.id, &"W02", "W02 资源 ID 应为 W02")
	_expect_approx(_W02_DATA.base_damage, 11.0, 0.001, "W02 基础伤害应为 11")
	_expect_approx(_W02_DATA.base_cooldown, 0.28, 0.001, "W02 基础冷却应为 0.28s")
	_expect_approx(_W02_DATA.range_px, 520.0, 0.001, "W02 射程应为 520px")

	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)
	player.reset_state(Vector2.ZERO)
	player.update_aim(0.016, true, Vector2.RIGHT)

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	_expect(weapons.add_weapon(_W01_DATA, true), "应成功装载 W01")
	_expect(weapons.add_weapon(_W02_DATA, true), "应成功装载 W02")

	var slime_near: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	var slime_far: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	slime_near.position = Vector2(96.0, 6.0)
	slime_far.position = Vector2(280.0, 6.0)
	add_child(slime_near)
	add_child(slime_far)
	slime_near.max_hp = 200.0
	slime_near.current_hp = 200.0
	slime_far.max_hp = 200.0
	slime_far.current_hp = 200.0

	var cast_ids: Array[StringName] = []
	var spawned_waves: Array[PlayerProjectile] = []
	var on_cast: Callable = func(wid: StringName, _origin: Vector2, _dir: Vector2) -> void:
		cast_ids.append(wid)
	var on_wave: Callable = func(proj: PlayerProjectile, _parent_ctx: AttackContext) -> void:
		spawned_waves.append(proj)
	EventBus.weapon_cast.connect(on_cast)
	weapons.crit_sword_wave_spawned.connect(on_wave)

	# W01 普通斩击：命中近处史莱姆扣 34、远处不受伤、触发 0.07s 受击闪白与局部顿帧（不改全局 Engine.time_scale）
	_expect(weapons.fire_weapon_now(&"W01", 0.99, 0.99, [slime_near, slime_far], true), "W01 普通挥斩应成功")
	_expect_approx(slime_near.current_hp, 166.0, 0.01, "W01 普通斩击应扣血 34（200 -> 166）")
	_expect_approx(slime_far.current_hp, 200.0, 0.01, "W01 超出 140px 的目标不应被直接挥斩命中")
	_expect_eq(spawned_waves.size(), 0, "W01 未暴击时不应派生穿透剑气")
	_expect_eq(cast_ids.size(), 1, "W01 释放应发射 EventBus.weapon_cast")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_SLASH_ARC), 1, "W01 应从对象池生成 1 道溶解刀光")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_DAMAGE_NUMBER), 1, "受击应生成 1 个弹性伤害跳字")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_HIT_SPARK), 1, "受击应生成 1 个受击火花粒子")

	var slime_mat: ShaderMaterial = slime_near.get_hit_flash_material()
	_expect(slime_mat != null, "敌人必须挂载统一外描边 + 受击全身爆红材质")
	if slime_mat != null:
		var fc: Color = slime_mat.get_shader_parameter(&"flash_color") as Color
		_expect(fc.r > 1.8 and fc.g < 0.35 and fc.b < 0.35, "受击瞬间 flash_color 必须为鲜明全身炽红 (actual=%s)" % str(fc))
		_expect_approx(float(slime_mat.get_shader_parameter(&"flash_mix")), 1.0, 0.01, "受击瞬间 flash_mix 必须置为 1.0")
		_expect(slime_near.is_hit_jitter_active(), "受击瞬间敌人应进入高频受击微震打击感状态")
		VFXManager.step_vfx(0.07)
		_expect_approx(float(slime_mat.get_shader_parameter(&"flash_mix")), 0.0, 0.01, "0.07s 后 flash_mix 必须回落至 0.0")

	_expect(TimeManager.is_in_hitstop(slime_near), "主攻击命中后目标应进入局部受击顿帧")
	_expect(TimeManager.get_hitstop_remaining(slime_near) >= 0.035, "局部顿帧时长应 >= 0.035s")
	_expect(not TimeManager.is_in_hitstop(slime_far), "未受击敌人不应被局部顿帧冻结")
	_expect_approx(Engine.time_scale, 1.0, 0.0001, "受击局部顿帧严禁改写全局 Engine.time_scale")

	# W01 吃满擦弹 +40% 暴击 Buff（基础 0.10 + 0.40 = 0.50 -> roll=0.45 必暴）并派生穿透剑气贯穿两只怪
	player.graze_system.focus_buff_remaining = GrazeSystem.FOCUS_BUFF_DURATION_SEC
	_expect(weapons.fire_weapon_now(&"W01", 0.45, 0.99, [slime_near, slime_far], true), "携带擦弹专注 Buff 挥斩应成功")
	_expect_approx(player.graze_system.get_active_focus_crit_bonus(), 0.0, 0.001, "挥斩后应消费掉【擦弹专注】Buff")
	_expect_approx(slime_near.current_hp, 115.0, 0.01, "W01 暴击应扣血 51（166 -> 115）")
	_expect_eq(spawned_waves.size(), 1, "W01 暴击必须额外发射 1 道穿透剑气")

	if spawned_waves.size() == 1:
		var wave: PlayerProjectile = spawned_waves[0]
		_expect_eq(wave.attack_context.category, AttackContext.DamageCategory.DERIVED, "暴击剑气必须标记为 DERIVED 派生类别")
		_expect(not wave.attack_context.can_trigger_procs, "暴击剑气必须关闭二次递归派生")
		var wave_hits: int = 0
		for _s: int in range(25):
			wave_hits += wave.step_projectile(0.02, [slime_near, slime_far], true)
		_expect_eq(wave_hits, 2, "暴击剑气必须穿透并依次命中前后两只史莱姆")
		_expect_approx(slime_near.current_hp, 89.5, 0.01, "近处史莱姆应再受 25.5 点剑气派生伤害")
		_expect_approx(slime_far.current_hp, 174.5, 0.01, "远处史莱姆应受 25.5 点剑气穿透伤害")

	# W02 发射池化 RGB 键帽弹道，命中扣除 11 点并回收回对象池
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	var before_proj_count: int = PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE)
	_expect(weapons.fire_weapon_now(&"W02", 0.99, 0.99), "W02 开火应成功借出池化键帽")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), before_proj_count + 1, "W02 开火后活跃投射物应 +1")
	var bullet: PlayerProjectile = null
	for child: Node in PoolManager.get_node("Pool_player_projectile").get_children():
		if child is PlayerProjectile and (child as CanvasItem).visible:
			bullet = child as PlayerProjectile
			break
	_expect(bullet != null, "应能在玩家投射物对象池容器中找到刚发射的键帽")
	if bullet != null:
		var smg_hits: int = 0
		for _s: int in range(15):
			smg_hits += bullet.step_projectile(0.02, [slime_near], true)
			if smg_hits > 0:
				break
		_expect_eq(smg_hits, 1, "W02 键帽应准确命中目标")
		_expect_approx(slime_near.current_hp, 78.5, 0.01, "W02 普通命中应扣血 11（89.5 -> 78.5）")
		_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), 0, "非穿透键帽命中后必须立即回收到 PoolManager")

	EventBus.weapon_cast.disconnect(on_cast)
	weapons.crit_sword_wave_spawned.disconnect(on_wave)
	slime_near.free()
	slime_far.free()
	weapons.free()
	player.free()

func _test_enemies_ai() -> void:
	var dummy_player: Node2D = Node2D.new()
	dummy_player.position = Vector2(600.0, 0.0)
	add_child(dummy_player)

	# 1. 摸鱼史莱姆：近距重叠产生反向分离力 + 受击压扁弹性形变与击退
	var s1: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	var s2: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	s1.position = Vector2(0.0, 0.0)
	s2.position = Vector2(10.0, 0.0)
	add_child(s1)
	add_child(s2)
	s1.set_target(dummy_player)
	s2.set_target(dummy_player)

	var sep1: Vector2 = s1.compute_separation_force([s1, s2], true)
	var sep2: Vector2 = s2.compute_separation_force([s1, s2], true)
	_expect(sep1.x < -10.0 and sep2.x > 10.0, "重叠史莱姆必须产生彼此推开的反向分离力")

	var ctx: AttackContext = DamagePipeline.create_primary_context(&"W01", 10.0, 0.0, 1.5, true)
	s1.apply_knockback(Vector2(-180.0, 0.0))
	s1.apply_damage(10.0, ctx)
	s1.step_ai(0.016, [], true)
	_expect(s1.body_sprite.scale.x > s1.body_sprite.scale.y, "史莱姆受击应产生横向压扁弹性形变")
	_expect(s1.position.x < 0.0, "史莱姆受击施加向左击退后应向左产生位移")

	# 2. 暴走键盘侠状态机：CHASE -> WINDUP (0.55s) -> CHARGE (0.42s) -> RECOVER (0.60s) -> CHASE
	var kw: EnemyKeyboardWarrior = _KEYBOARD_SCENE.instantiate() as EnemyKeyboardWarrior
	kw.position = Vector2(0.0, 0.0)
	add_child(kw)
	kw.set_target(dummy_player)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.CHASE, "键盘侠初始状态应为 CHASE")
	kw.step_ai(0.10, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.CHASE, "距离 600 px (>260 px) 应维持 CHASE")

	dummy_player.position = kw.position + Vector2(200.0, 0.0)
	kw.step_ai(0.016, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.WINDUP, "进入 260 px 触发距离后应切入 WINDUP 预警")
	_expect_approx(kw.get_state_timer_remaining(), 0.55, 0.001, "WINDUP 预警时长必须为 0.55s")

	kw.step_ai(0.50, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.WINDUP, "经过 0.50s 仍应保持 WINDUP")
	kw.step_ai(0.05, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.CHARGE, "满 0.55s 预警后必须切入 CHARGE 冲锋")

	var x_before_charge: float = kw.position.x
	kw.step_ai(0.20, [], true)
	_expect(kw.position.x - x_before_charge > 65.0, "CHARGE 阶段应沿锁定方向高速冲锋")
	kw.step_ai(0.22, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.RECOVER, "满 0.42s 冲锋后必须切入 RECOVER 硬直")
	_expect_approx(kw.get_state_timer_remaining(), 0.60, 0.001, "RECOVER 硬直时长必须为 0.60s")

	kw.step_ai(0.60, [], true)
	_expect_eq(kw.state, EnemyKeyboardWarrior.BehaviorState.CHASE, "满 0.60s 硬直后应恢复 CHASE 状态")

	kw.free()
	s1.free()
	s2.free()
	dummy_player.free()

func _test_arena_hdr_and_wave() -> void:
	_expect_eq(ProjectSettings.get_setting("rendering/viewport/hdr_2d"), true, "project.godot 必须开启 rendering/viewport/hdr_2d")
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var world_env: WorldEnvironment = arena.get_node("WorldEnvironment") as WorldEnvironment
	_expect(world_env != null and world_env.environment != null, "greybox_arena 必须挂载 WorldEnvironment 与 Environment")
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		_expect_eq(env.background_mode, Environment.BG_CANVAS, "2D HDR Glow 必须设置 background_mode = BG_CANVAS")
		_expect(env.glow_enabled, "WorldEnvironment 必须启用 glow_enabled")
		_expect_approx(env.glow_hdr_threshold, 1.05, 0.001, "glow_hdr_threshold 必须为 1.05")
		_expect_eq(env.glow_blend_mode, Environment.GLOW_BLEND_MODE_SCREEN, "glow_blend_mode 必须为 SCREEN")

	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	_expect(wc.is_weapon_enabled(&"W01") and wc.is_weapon_enabled(&"W02"), "验证场默认应同时开启 W01 与 W02")
	_expect(not wc.toggle_weapon(&"W01"), "按开关应可单独关闭 W01")
	_expect(wc.is_weapon_enabled(&"W02"), "关闭 W01 不得影响 W02")

	var spawned: int = int(arena.call(&"spawn_test_wave", 15))
	_expect_eq(spawned, 15, "一键刷怪应精确生成 15 只测试怪")
	var slimes: int = 0
	var warriors: int = 0
	for child: Node in arena.get_node("EnemiesContainer").get_children():
		if child is EnemySlime:
			slimes += 1
		elif child is EnemyKeyboardWarrior:
			warriors += 1
	_expect_eq(slimes, 10, "15 只测试怪潮应包含 10 只摸鱼史莱姆")
	_expect_eq(warriors, 5, "15 只测试怪潮应包含 5 只暴走键盘侠")
	Log.info(_LOG_MODULE, "Arena 明细: HDR Glow OK, wave=%d (slime=%d, keyboard=%d)" % [spawned, slimes, warriors])
	arena.free()

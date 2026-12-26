extends Node
## 阶段一 · 第五步自动化验证测试套件（支持 Godot 4.7.2-stable headless 直接运行或编辑器 F6 运行）。
##
## 运行命令示例：
## Godot_v4.7.2-stable_win64.exe --headless --path d:\MeatGame res://tests/test_stage1_step5.tscn

const _PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const _SLIME_SCENE: PackedScene = preload("res://scenes/enemies/enemy_slime.tscn")
const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _W01_DATA: WeaponData = preload("res://data/weapons/res_wpn_w01_katana.tres")
const _W02_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_keycap_smg.tres")
const _W02_EVO_DATA: WeaponData = preload("res://data/weapons/res_wpn_w02_evo_gatling.tres")
const _S01_DATA: SkillData = preload("res://data/skills/res_skill_s01_coffee.tres")
const _S02_DATA: SkillData = preload("res://data/skills/res_skill_s02_mute_domain.tres")
const _README_PATH: String = "res://assets/art/cards/README_梗图投放指南.md"
const _LOG_MODULE: String = "TestStage1Step5"

var _passed_cases: int = 0
var _failed_cases: int = 0
var _current_case_failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Log.info(_LOG_MODULE, "========== 开始执行阶段一 · 第五步梗图投放区/W02_EVO/S24大运/S01/S02验证 ==========")
	Log.info(_LOG_MODULE, "Godot 版本: %s" % Engine.get_version_info().get("string", "unknown"))

	_run_case("Card_Art_DropIn_And_Fallback: 投放指南、多格式大小写查找、一图复用与占位回退", _test_card_art_dropin_and_fallback)
	_run_case("Weapon_W02_Evo_Gatling_MultiStream_And_CritBurst: W02_EVO 三联高穿青轴加特林与暴击派生电爆", _test_weapon_w02_evo_gatling)
	_run_case("Skill_S24_Dayun_Truck_Pierce_And_Pool: S24 大运卡车自动绝技高速穿透碾压与 PoolManager 回收无泄漏", _test_skill_s24_dayun_truck)
	_run_case("Active_Skills_S01_S02_Effects: S01 回血增幅还原、S02 减速清弹与暂停冻结", _test_active_skills_s01_s02)
	_run_case("Arena_Full_Kit_And_HUD_Sync: greybox_arena 主武器 W01/W02、S24/S25 技能与 HUD 联动", _test_arena_full_kit_and_hud)
	_run_case("Meme_Assets_And_New_Relics_R15_R20: 9 张精裁梗图 512x268 与 6 件新遗物 R15–R20 效果校验", _test_meme_assets_and_new_relics)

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
	PlaceholderArt.clear_drop_in_cache()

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

func _test_card_art_dropin_and_fallback() -> void:
	_expect(FileAccess.file_exists(_README_PATH), "缺少 res://assets/art/cards/README_梗图投放指南.md")
	if FileAccess.file_exists(_README_PATH):
		var guide: String = FileAccess.get_file_as_string(_README_PATH)
		for token: String in [
			"W01", "W02", "W01_EVO", "W02_EVO",
			"S24_DAYUN_TRUCK", "S25_READ_NO_REPLY",
			"S01", "S02",
			"R01", "R07", "R08", "R14",
			"boost_power", "boost_charge", "boost_magnet", "boost_overclock",
		]:
			_expect(guide.contains(token), "README_梗图投放指南.md 缺少条目对照: %s" % token)

	var tmp_dir: String = "user://test_cards_dropin_step5/"
	var abs_dir: String = ProjectSettings.globalize_path(tmp_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var green_img: Image = Image.create(40, 24, false, Image.FORMAT_RGBA8)
	green_img.fill(Color(0.10, 0.92, 0.25, 1.0))
	_expect_eq(green_img.save_png(abs_dir.path_join("w02_evo.png")), OK, "写入临时测试 w02_evo.png 应成功")

	var gold_img: Image = Image.create(48, 30, false, Image.FORMAT_RGB8)
	gold_img.fill(Color(0.96, 0.78, 0.12, 1.0))
	_expect_eq(gold_img.save_jpg(abs_dir.path_join("S24_DAYUN_TRUCK.jpg")), OK, "写入临时测试 S24_DAYUN_TRUCK.jpg 应成功")

	var cyan_img: Image = Image.create(36, 24, false, Image.FORMAT_RGBA8)
	cyan_img.fill(Color(0.12, 0.85, 0.98, 1.0))
	_expect_eq(cyan_img.save_webp(abs_dir.path_join("s01.webp")), OK, "写入临时测试 s01.webp 应成功")

	PlaceholderArt.clear_drop_in_cache()
	_expect(PlaceholderArt.find_drop_in_card_path(&"W02_EVO", tmp_dir).ends_with("w02_evo.png"), "W02_EVO 应命中全小写 w02_evo.png")
	_expect(PlaceholderArt.find_drop_in_card_path(&"S24_DAYUN_TRUCK", tmp_dir).ends_with("S24_DAYUN_TRUCK.jpg"), "S24_DAYUN_TRUCK 应命中 S24_DAYUN_TRUCK.jpg")
	_expect(PlaceholderArt.find_drop_in_card_path(&"S01", tmp_dir).ends_with("s01.webp"), "S01 应命中全小写 s01.webp")

	var evo_card: Texture2D = PlaceholderArt.resolve_card_art(&"W02_EVO", 3, null, null, tmp_dir)
	_expect(evo_card != null and evo_card.get_width() == 40 and evo_card.get_height() == 24, "resolve_card_art 应返回外部投放图 w02_evo.png")
	var evo_icon: Texture2D = PlaceholderArt.resolve_item_icon(&"W02_EVO", 3, null, tmp_dir)
	_expect(evo_icon != null and evo_icon.get_width() == PlaceholderArt.REUSED_ICON_SIZE_PX and evo_icon.get_height() == PlaceholderArt.REUSED_ICON_SIZE_PX, "resolve_item_icon 应一图复用并裁切缩放为 64×64 正方形")
	if evo_icon != null:
		var px: Color = evo_icon.get_image().get_pixel(32, 32)
		_expect(px.g > 0.8 and px.r < 0.3, "复用裁切后的 HUD 图标像素应源自投放图 w02_evo.png")

	var s24_card: Texture2D = PlaceholderArt.resolve_card_art(&"S24_DAYUN_TRUCK", 2, null, null, tmp_dir)
	_expect(s24_card != null and s24_card.get_width() == 48, "resolve_card_art 应支持 JPG 格式")
	var s01_card: Texture2D = PlaceholderArt.resolve_card_art(&"S01", 3, null, null, tmp_dir)
	_expect(s01_card != null and s01_card.get_width() == 36, "resolve_card_art 应支持 WEBP 格式")

	# 缺失文件时无缝回退至程序赛博占位图
	for fallback_id: StringName in [&"W02_EVO", &"S24_DAYUN_TRUCK", &"S25_READ_NO_REPLY", &"S01", &"S02", &"NONEXISTENT_ID"]:
		var fb_card: Texture2D = PlaceholderArt.resolve_card_art(fallback_id, 1, null, null, "user://empty_cards_dir_step5/")
		var fb_icon: Texture2D = PlaceholderArt.resolve_item_icon(fallback_id, 1, null, "user://empty_cards_dir_step5/")
		_expect(fb_card != null and fb_card.get_width() > 0, "%s 卡面回退纹理不得为空" % String(fallback_id))
		_expect(fb_icon != null and fb_icon.get_width() > 0, "%s 图标回退纹理不得为空" % String(fallback_id))

	DirAccess.remove_absolute(abs_dir.path_join("w02_evo.png"))
	DirAccess.remove_absolute(abs_dir.path_join("S24_DAYUN_TRUCK.jpg"))
	DirAccess.remove_absolute(abs_dir.path_join("s01.webp"))
	DirAccess.remove_absolute(abs_dir)

func _test_weapon_w02_evo_gatling() -> void:
	_expect_eq(_W02_EVO_DATA.id, &"W02_EVO", "W02_EVO ID 应为 W02_EVO")
	_expect_eq(_W02_DATA.evolved_weapon_data, _W02_EVO_DATA, "W02 evolved_weapon_data 应指向 W02_EVO")
	_expect_eq(_W02_DATA.evolution_key_relic_id, &"R02", "W02 主进化钥匙应为 R02")

	var run_state: RunState = RunState.new()
	DamagePipeline.bind_run_state(run_state)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	add_child(player)
	player.bind_run_state(run_state)
	player.update_aim(0.016, true, Vector2.RIGHT)

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.bind_run_state(run_state)
	for _i: int in range(5):
		weapons.upgrade_or_add_weapon(_W02_DATA)
	_expect(weapons.evolve_weapon(&"W02", _W02_EVO_DATA), "W02 超进化为 W02_EVO 应成功")
	_expect(weapons.is_weapon_evolved(&"W02_EVO"), "W02_EVO 应标记为已超进化")

	var s_front: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	var s_mid: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	var s_splash: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	s_front.position = Vector2(120.0, 0.0)
	s_mid.position = Vector2(210.0, 0.0)
	s_splash.position = Vector2(120.0, 58.0)
	for s: EnemySlime in [s_front, s_mid, s_splash]:
		add_child(s)
		s.max_hp = 2000.0
		s.current_hp = 2000.0

	var derived_burst_hits: Array[int] = [0]
	var on_hit: Callable = func(_e: Node2D, ctx: AttackContext, _dmg: float, _crit: bool) -> void:
		if ctx != null and ctx.source_id == &"W02_EVO_crit_burst" and ctx.category == AttackContext.DamageCategory.DERIVED:
			derived_burst_hits[0] += 1
	EventBus.enemy_hit.connect(on_hit)

	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	_expect(weapons.fire_weapon_now(&"W02_EVO", 0.01, 0.99, [s_front, s_mid, s_splash], true), "W02_EVO 开火应成功")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), 3, "W02_EVO 基础齐射应发射 3 道青品高穿键帽流")

	var pool_box: Node = PoolManager.get_node_or_null("Pool_" + String(PoolManager.KEY_PLAYER_PROJECTILE))
	var projs: Array[PlayerProjectile] = []
	if pool_box != null:
		for c: Node in pool_box.get_children():
			if c is PlayerProjectile and (c as CanvasItem).visible:
				projs.append(c as PlayerProjectile)
	for p: PlayerProjectile in projs:
		_expect_eq(p.mode, PlayerProjectile.Mode.KEYCAP_EVO, "W02_EVO 投射物模式应为 KEYCAP_EVO")
		_expect(p.pierce_remaining >= 3, "W02_EVO 键帽穿透数应 >= 3")
		for _step_i: int in range(30):
			p.step_projectile(0.016, [s_front, s_mid, s_splash], true)

	EventBus.enemy_hit.disconnect(on_hit)
	_expect(s_front.current_hp < 2000.0 and s_mid.current_hp < 2000.0, "W02_EVO 高穿弹幕应穿透命中前后排目标")
	_expect(derived_burst_hits[0] >= 1 and s_splash.current_hp < 2000.0, "W02_EVO 暴击应经 DamagePipeline DERIVED 触发青轴电爆波及邻近目标")
	_expect(float(run_state.damage_by_source.get(&"W02_EVO", 0.0)) > 0.0, "RunState.damage_by_source 应归并记录 W02_EVO 输出")

	for s: EnemySlime in [s_front, s_mid, s_splash]:
		s.free()
	weapons.free()
	player.free()

func _test_skill_s24_dayun_truck() -> void:
	var run_state: RunState = RunState.new()
	DamagePipeline.bind_run_state(run_state)
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	add_child(player)
	player.bind_run_state(run_state)
	player.update_aim(0.016, true, Vector2.RIGHT)

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.bind_run_state(run_state)
	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.setup(player, weapons, run_state, null, true)
	_expect_eq(manager.grant_relic_by_id(&"S24_DAYUN_TRUCK"), 1, "首次习得 S24 大运卡车技能应返回 Lv.1")
	_expect_eq(weapons.get_dayun_truck_level(), 1, "WeaponController 应同步 S24 大运卡车 Lv.1")

	var enemies: Array[Node2D] = []
	for x_pos: float in [140.0, 240.0, 340.0]:
		var s: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
		s.position = Vector2(x_pos, 0.0)
		add_child(s)
		s.max_hp = 300.0
		s.current_hp = 300.0
		enemies.append(s)

	var spawned: Array[PlayerProjectile] = []
	weapons.truck_spawned.connect(func(proj: PlayerProjectile, _ctx: AttackContext) -> void:
		spawned.append(proj)
	)

	var dmg_lv1: float = weapons.get_dayun_truck_damage()
	_expect(weapons.trigger_dayun_truck_cast(0.99, 0.99, enemies, true), "S24 召唤大运卡车应成功")
	_expect_eq(spawned.size(), 1, "应发射 truck_spawned 信号")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), 1, "大运卡车应从 PoolManager 借出")

	if spawned.size() == 1:
		var truck: PlayerProjectile = spawned[0]
		_expect_eq(truck.mode, PlayerProjectile.Mode.TRUCK, "投射物模式必须为 TRUCK")
		_expect_eq(truck.z_index, PlayerProjectile.TRUCK_Z_INDEX, "卡车渲染层级必须为 Z=20 低于敌弹")
		var total_hits: int = 0
		for _step_i: int in range(95):
			total_hits += truck.step_projectile(0.02, enemies, true)
		_expect_eq(total_hits, 3, "大运卡车必须全穿透命中同线全部 3 只敌人（每只仅 1 次）")
		for node: Node2D in enemies:
			var s: EnemySlime = node as EnemySlime
			_expect_approx(s.current_hp, 300.0 - dmg_lv1, 0.05, "每只被碾压敌人应扣血 68")
			_expect(s.knockback_velocity.x > 300.0, "大运卡车应施加高额击退冲量")
		_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), 0, "卡车驶出射程后必须自动回收到 PoolManager 无泄漏")
		_expect(float(run_state.damage_by_source.get(&"S24_DAYUN_TRUCK", 0.0)) > 0.0, "RunState 应记录 S24_DAYUN_TRUCK 输出")

	var cd_lv1: float = weapons.get_dayun_truck_cooldown()
	var w_lv1: float = WeaponController.get_truck_half_width(1)
	var spd_lv1: float = WeaponController.get_truck_speed(1)
	_expect_eq(manager.grant_relic_by_id(&"S24_DAYUN_TRUCK"), 2, "S24 升阶应返回 Lv.2")
	_expect(weapons.get_dayun_truck_damage() > dmg_lv1, "S24 升级后伤害应提升")
	_expect(weapons.get_dayun_truck_cooldown() < cd_lv1, "S24 升级后冷却应缩短")
	_expect(WeaponController.get_truck_half_width(2) > w_lv1 and WeaponController.get_truck_speed(2) > spd_lv1, "S24 升级后车宽与速度均应提升")

	for node: Node2D in enemies:
		node.free()
	manager.free()
	weapons.free()
	player.free()

func _test_active_skills_s01_s02() -> void:
	_expect(InputMap.has_action(&"skill_1"), "project.godot 必须注册输入动作 skill_1 (Q)")
	_expect(InputMap.has_action(&"skill_2"), "project.godot 必须注册输入动作 skill_2 (E)")
	_expect_approx(_S01_DATA.cooldown, 12.0, 0.001, "S01 冷却应为 12.0s")
	_expect_approx(_S01_DATA.duration, 6.0, 0.001, "S01 持续应为 6.0s")
	_expect_approx(_S02_DATA.cooldown, 16.0, 0.001, "S02 冷却应为 16.0s")
	_expect_approx(_S02_DATA.duration, 5.0, 0.001, "S02 持续应为 5.0s")

	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	player.position = Vector2.ZERO
	add_child(player)
	player.current_hp = 70.0 # max_hp = 110.0, 10% = 11.0

	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.add_weapon(_W01_DATA, true)

	var hazards_box: Node2D = Node2D.new()
	add_child(hazards_box)
	var skills: SkillController = SkillController.new()
	add_child(skills)
	skills.setup(player, weapons, hazards_box, true)

	# 1. S01 紧急加班咖啡：回血 10%、移速 +25%、武器冷却 -20% 及结束精准还原
	var base_speed: float = player.get_effective_move_speed()
	var base_cd: float = weapons.get_effective_weapon_cooldown(&"W01")
	_expect(skills.activate_skill(0), "首次激活 S01 应成功")
	_expect(not skills.activate_skill(0), "S01 冷却中不得重复激活")
	_expect_approx(player.current_hp, 81.0, 0.01, "S01 应立即回复 10% 最大生命（70 + 11.0 = 81.0）")
	_expect_approx(player.get_effective_move_speed(), base_speed * 1.25, 0.05, "S01 期间有效移速应提升 +25%")
	_expect(player.coffee_aura_active, "S01 期间主角暖金提神光晕应激活")
	_expect_approx(weapons.get_effective_weapon_cooldown(&"W01"), base_cd * 0.80, 0.002, "S01 期间武器冷却应缩减 20%")

	skills.step_skills(6.0, [], true, [], true)
	_expect(not skills.is_skill_active(&"S01"), "经过 6.0s 后 S01 应自动结束")
	_expect_approx(player.get_effective_move_speed(), base_speed, 0.01, "S01 结束后移速必须精准还原")
	_expect(not player.coffee_aura_active, "S01 结束后暖金光晕应关闭")
	_expect_approx(weapons.get_effective_weapon_cooldown(&"W01"), base_cd, 0.001, "S01 结束后武器冷却必须精准还原")
	_expect_approx(skills.get_cooldown_remaining(&"S01"), 6.0, 0.01, "S01 剩余冷却应为 12 - 6 = 6.0s")

	# 2. S02 领域展开·静音结界：普通怪减速 50%、清除非 Boss 普通弹幕（保留 Boss 弹与圈外弹）
	var enemy_in: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	var enemy_out: EnemySlime = _SLIME_SCENE.instantiate() as EnemySlime
	enemy_in.position = Vector2(140.0, 0.0)
	enemy_out.position = Vector2(420.0, 0.0)
	add_child(enemy_in)
	add_child(enemy_out)

	PoolManager.register_factory_pool(
		PoolManager.KEY_ENEMY_HAZARD,
		func() -> Node: return HazardBase.new(),
		PoolManager.DEFAULT_MAX_ENEMY_HAZARDS,
		4,
		true
	)
	var b_in_normal: HazardBase = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, hazards_box) as HazardBase
	b_in_normal.position = Vector2(120.0, 0.0)
	b_in_normal.configure(false, 10.0, &"orb_n", Vector2.LEFT, 10.0, 5.0)
	var b_out_normal: HazardBase = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, hazards_box) as HazardBase
	b_out_normal.position = Vector2(400.0, 0.0)
	b_out_normal.configure(false, 10.0, &"orb_out", Vector2.LEFT, 10.0, 5.0)
	var b_in_boss: HazardBase = PoolManager.acquire(PoolManager.KEY_ENEMY_HAZARD, hazards_box) as HazardBase
	b_in_boss.position = Vector2(130.0, 0.0)
	b_in_boss.configure(true, 16.0, &"orb_boss", Vector2.LEFT, 14.0, 5.0)

	_expect(skills.activate_skill(1), "首次激活 S02 静音结界应成功")
	var cleared: int = skills.step_skills(0.10, [enemy_in, enemy_out], true, [b_in_normal, b_out_normal, b_in_boss], true)
	_expect_eq(cleared, 1, "S02 应仅清除圈内 1 颗非 Boss 普通弹幕")
	_expect(not b_in_normal.visible, "被清除的圈内普通弹幕应已回池隐藏")
	_expect(b_out_normal.visible, "圈外普通弹幕不应被清除")
	_expect(b_in_boss.visible, "圈内 Boss 弹幕不得被普通静音结界清除")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_ENEMY_HAZARD), 2, "对象池活跃敌弹应从 3 降至 2")
	_expect_approx(enemy_in.external_speed_multiplier, 0.62, 0.001, "结界内普通敌人移速倍率必须为 0.62")
	_expect_approx(enemy_out.external_speed_multiplier, 1.0, 0.001, "结界外普通敌人移速倍率应保持 1.0")

	# 3. 冷却与持续时长受 TimeManager 暂停严格冻结
	var s01_cd_before: float = skills.get_cooldown_remaining(&"S01")
	var s02_cd_before: float = skills.get_cooldown_remaining(&"S02")
	var s02_dur_before: float = skills.get_duration_remaining(&"S02")
	var pause_handle: int = TimeManager.push_pause(&"test_skill_pause")
	skills.step_skills(4.0, [enemy_in, enemy_out], true, [], true)
	_expect_approx(skills.get_cooldown_remaining(&"S01"), s01_cd_before, 0.0001, "暂停期间 S01 冷却必须冻结")
	_expect_approx(skills.get_cooldown_remaining(&"S02"), s02_cd_before, 0.0001, "暂停期间 S02 冷却必须冻结")
	_expect_approx(skills.get_duration_remaining(&"S02"), s02_dur_before, 0.0001, "暂停期间 S02 持续时长必须冻结")
	TimeManager.release_request(pause_handle)

	# 4. 恢复并走完剩余 4.90s 后，领域关闭且敌人移速恢复 1.0
	skills.step_skills(4.90, [enemy_in, enemy_out], true, [], true)
	_expect(not skills.is_skill_active(&"S02"), "满 5.0s 后 S02 静音结界应自动结束")
	_expect_approx(enemy_in.external_speed_multiplier, 1.0, 0.001, "S02 结束后敌人移速倍率必须精准还原为 1.0")

	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	enemy_in.free()
	enemy_out.free()
	skills.free()
	hazards_box.free()
	weapons.free()
	player.free()

func _test_arena_full_kit_and_hud() -> void:
	_expect_eq(LevelUpManager.DEFAULT_WEAPON_PATHS.size(), 2, "LevelUpManager 默认主武器池应仅包含 W01/W02 共 2 把主武器")
	_expect_eq(WeaponController.DEFAULT_WEAPON_PATHS.size(), 2, "WeaponController 默认主武器目录应仅包含 W01/W02 共 2 把主武器")

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)

	var wc: WeaponController = arena.get_node_or_null(^"WeaponController") as WeaponController
	var sc: SkillController = arena.get_node_or_null(^"SkillController") as SkillController
	var lum: LevelUpManager = arena.get_node_or_null(^"LevelUpManager") as LevelUpManager
	var hud: CombatHUD = arena.get_node_or_null(^"CombatHUD") as CombatHUD
	_expect(wc != null and sc != null and lum != null and hud != null, "greybox_arena 必须完整挂载 WeaponController / SkillController / LevelUpManager / CombatHUD")

	if wc != null and sc != null and lum != null and hud != null:
		_expect_eq(hud.get_displayed_weapon_count(), 2, "初始 CombatHUD 顶排显示 W01/W02 共 2 把主武器")
		_expect_eq(sc.get_slot_count(), 2, "SkillController 应装配 S01/S02 共 2 个主动技槽位")
		_expect_eq(hud.get_displayed_skill_slot_count(), 2, "CombatHUD 应渲染 Q/E 共 2 个主动技能槽")

		_expect_eq(lum.grant_relic_by_id(&"S24_DAYUN_TRUCK"), 1, "S24 大运卡车应作为自动绝技正常习得")
		_expect_eq(lum.grant_relic_by_id(&"S25_READ_NO_REPLY"), 1, "S25 夺命连环钉应作为自动绝技正常习得")
		_expect_eq(wc.get_weapon_count(), 2, "习得 S24/S25 后主武器栏仍严格维持 W01/W02 共 2 槽")
		_expect_eq(hud.get_displayed_passive_count(), 2, "CombatHUD 技能/遗物排应同步显示 S24 与 S25 图标")
		_expect(not bool(arena.call(&"toggle_or_unlock_test_weapon", &"W02")), "按测试键 2 应可切换关闭 W02")
		_expect(bool(arena.call(&"toggle_or_unlock_test_weapon", &"W02")), "再次按测试键 2 应重新开启 W02")

		_expect(sc.activate_skill(0), "验证场中激活 S01 应成功")
		_expect(sc.activate_skill(1), "验证场中激活 S02 应成功")
		hud.refresh_status()
		Log.info(_LOG_MODULE, "Arena 全套件明细: weapons=%d, skills=%d, hud_skill_slots=%d, passives=%d" % [wc.get_weapon_count(), sc.get_slot_count(), hud.get_displayed_skill_slot_count(), hud.get_displayed_passive_count()])

	arena.free()

func _test_meme_assets_and_new_relics() -> void:
	# 1. 校验 9 张实装精裁梗图均可从默认目录加载且精确为 512×268，HUD 复用图标为 64×64
	PlaceholderArt.clear_drop_in_cache()
	var installed_ids: Array[StringName] = [
		&"boost_overclock", &"S02", &"R14",
		&"R15", &"R16", &"R17", &"R18", &"R19", &"R20",
		&"R21", &"R22",
	]
	for cid: StringName in installed_ids:
		var found: String = PlaceholderArt.find_drop_in_card_path(cid)
		_expect(found.ends_with(".png"), "实装梗图 %s 必须在 assets/art/cards/ 下命中 .png" % String(cid))
		var card_tex: Texture2D = PlaceholderArt.resolve_card_art(cid, 2)
		_expect(card_tex != null and card_tex.get_width() == 512 and card_tex.get_height() == 268,
			"实装梗图 %s 必须为 512×268 (actual=%s)" % [String(cid), str(card_tex.get_size()) if card_tex != null else "null"])
		var icon_tex: Texture2D = PlaceholderArt.resolve_item_icon(cid, 2)
		_expect(icon_tex != null and icon_tex.get_width() == 64 and icon_tex.get_height() == 64,
			"实装梗图 %s 复用 HUD 图标必须为 64×64" % String(cid))

	# 2. 校验 6 件新遗物 R15–R20 均已注册在 DEFAULT_RELIC_PATHS 且选中后产生真实数值加成
	_expect(LevelUpManager.DEFAULT_RELIC_PATHS.size() >= 10, "DEFAULT_RELIC_PATHS 应至少包含 R01/R07/R08/R14 与 R15–R20 共 10 件遗物 (actual=%d)" % LevelUpManager.DEFAULT_RELIC_PATHS.size())
	var new_relic_paths: Array[String] = [
		"res://data/relics/res_relic_r15_iron_shoulder.tres",
		"res://data/relics/res_relic_r16_wisdom_siphon.tres",
		"res://data/relics/res_relic_r17_emergency_food.tres",
		"res://data/relics/res_relic_r18_hold_laugh.tres",
		"res://data/relics/res_relic_r19_grin_cat.tres",
		"res://data/relics/res_relic_r20_nailong_stare.tres",
		"res://data/relics/res_relic_r21_shadow_clone.tres",
		"res://data/relics/res_relic_r22_big_light.tres",
	]
	var run_state: RunState = RunState.new()
	var player: PlayerController = _PLAYER_SCENE.instantiate() as PlayerController
	add_child(player)
	player.bind_run_state(run_state)
	var weapons: WeaponController = WeaponController.new()
	add_child(weapons)
	weapons.setup(player)
	weapons.bind_run_state(run_state)
	weapons.add_weapon(_W01_DATA, true)

	var manager: LevelUpManager = LevelUpManager.new()
	add_child(manager)
	manager.setup(player, weapons, run_state, null, true)
	manager.set_rng_seed(2026)

	var init_speed: float = player.get_effective_move_speed()
	var init_crit: float = player.get_base_crit_chance()
	var init_pickup: float = player.get_pickup_radius_px()
	var init_dmg: float = weapons.get_effective_weapon_damage(&"W01")
	var init_cd: float = weapons.get_effective_weapon_cooldown(&"W01")

	for rpath: String in new_relic_paths:
		var res: Resource = ResourceLoader.load(rpath)
		_expect(res is RelicData, "新遗物资源加载失败: %s" % rpath)
		if res is RelicData:
			var r: RelicData = res as RelicData
			manager.set_card_pools([], [r])
			var chosen_seed: int = -1
			for seed_try: int in range(1, 200):
				manager.set_rng_seed(seed_try * 31)
				var preview: Array[LevelUpManager.DraftCard] = manager.generate_draft_choices(4)
				for pc: LevelUpManager.DraftCard in preview:
					if pc.id == r.id:
						chosen_seed = seed_try * 31
						break
				if chosen_seed >= 0:
					break
			_expect(chosen_seed >= 0, "升级候选池应能稳定刷出新遗物 %s" % String(r.id))
			if chosen_seed >= 0:
				manager.set_rng_seed(chosen_seed)
				manager.add_xp(manager.get_required_xp(run_state.level))
				var choices: Array[LevelUpManager.DraftCard] = manager.get_current_choices()
				var target_idx: int = -1
				for i: int in range(choices.size()):
					if choices[i].id == r.id:
						target_idx = i
						break
				_expect(target_idx >= 0, "固定种子触发升级后应包含新遗物 %s" % String(r.id))
				if target_idx >= 0:
					manager.apply_choice(target_idx)
					_expect_eq(manager.get_relic_stacks(r.id), 1, "选中新遗物 %s 后层数应为 1" % String(r.id))

	_expect(player.get_effective_move_speed() > init_speed + 38.0, "R15+R19+R20 应显著提升基础移速 (+42 px/s)")
	_expect(player.get_base_crit_chance() > init_crit + 0.16, "R18+R19 应显著提升暴击率 (+17%)")
	_expect(player.get_pickup_radius_px() > init_pickup + 70.0, "R16+R17 应显著提升磁吸半径 (+75px)")
	_expect(manager.xp_gain_multiplier >= 1.20 - 0.001, "R16 应提升经验倍率至至少 1.20x")
	_expect(manager.kill_heal_per_enemy >= 1.0 - 0.001, "R17 应提供击杀回血 +1 HP")
	_expect(weapons.get_effective_weapon_damage(&"W01") > init_dmg * 1.25, "R15+R18+R20 应提升全局武器伤害 (+27%)")
	_expect(weapons.get_effective_weapon_cooldown(&"W01") < init_cd * 0.90, "R16+R20 应缩短全局武器冷却 (-11%)")
	_expect_eq(weapons.bonus_projectile_count, 1, "R21 影分身连射应使 bonus_projectile_count +1")
	_expect_approx(weapons.bonus_projectile_size_multiplier, 1.25, 0.001, "R22 哆啦放大灯应使子弹体积倍率变为 1.25x")

	# 实射 W02 验证 R21（单次 2 发子弹）与 R22（判定半径由 9.0px 放大至 11.25px）
	weapons.add_weapon(_W02_DATA, true)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	_expect(weapons.fire_weapon_now(&"W02", 0.99, 0.99, [], true), "附加 R21/R22 后释放 W02 应成功")
	_expect_eq(PoolManager.get_active_count(PoolManager.KEY_PLAYER_PROJECTILE), 2, "R21 生效后 W02 单次齐射应发射 2 发子弹")
	var enlarged_ok: bool = false
	var pool_container: Node = PoolManager.get_node_or_null("Pool_" + String(PoolManager.KEY_PLAYER_PROJECTILE))
	if pool_container != null:
		for child: Node in pool_container.get_children():
			if child is PlayerProjectile and (child as CanvasItem).visible:
				var p: PlayerProjectile = child as PlayerProjectile
				if absf(p.hit_radius_px - 11.25) <= 0.05:
					enlarged_ok = true
					break
	_expect(enlarged_ok, "R22 生效后发射的键帽弹幕半径必须放大至 11.25px (9.0 * 1.25)")
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	_expect(not TimeManager.is_paused(), "全部新遗物测试选卡结束后应恢复非暂停态")

	manager.free()
	weapons.free()
	player.free()

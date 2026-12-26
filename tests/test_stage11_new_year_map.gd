extends Node
## Stage 11 自动化回归测试：
## 1. 新春主题地图《赛博春节不夜城》零卡顿配置、默认解锁、踩踏特效与轻量化视口红灯笼层；
## 2. 全部小怪/精英/Boss 佩戴喜庆红围巾（含对象池跨图复用正确同步显隐）；
## 3. 四大新春特色功能建筑（迎春炮仗坊、财神聚宝阁、团圆饺子铺、醒狮战鼓台）完整交互效果；
## 4. 新春终局 Boss《年兽机甲 · 岁末裁决者》三大特色技能、擦弹回能、P2 阶段与通关成就；
## 5. 新春突发随机活动（万响鞭炮闹新春 + 天降新春红包雨）全流程结算验证。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _DATA_SLIME: EnemyData = preload("res://data/enemies/res_enemy_slime.tres")
const _DATA_WARRIOR: EnemyData = preload("res://data/enemies/res_enemy_keyboard_warrior.tres")
const _DATA_PPT: EnemyData = preload("res://data/enemies/res_enemy_ppt_spinner.tres")
const _DATA_TURRET: EnemyData = preload("res://data/enemies/res_enemy_danmaku_turret.tres")
const _DATA_ELITE_KPI: EnemyData = preload("res://data/enemies/res_enemy_elite_kpi.tres")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	call_deferred(&"_run_all")

func _run_all() -> void:
	if OS.get_environment("MEAT_CAPTURE_NEW_YEAR") == "1" and DisplayServer.get_name() != "headless":
		await _capture_visual_screenshots()
		get_tree().quit(0)
		return

	await _run_case("NewYear_Stage_Config_And_ZeroLag_Render", _test_stage_config_and_zero_lag)
	await _run_case("Enemy_Red_Scarf_And_Pool_Sync", _test_enemy_red_scarf_and_pool_sync)
	await _run_case("Six_NewYear_Buildings_Dragon_Wish_And_Tether", _test_four_new_year_buildings)
	await _run_case("Stage1_PunchClock_And_Stage2_Overclock_Anchors", _test_stage1_and_stage2_new_anchors)
	await _run_case("Nian_Boss_Signature_Kit_And_Victory", _test_nian_boss_kit_and_victory)
	await _run_case("NewYear_Firecrackers_And_Red_Envelope_Events", _test_new_year_random_events)

	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.clear_heat_affixes()
	TimeManager.reset()
	Log.info("TestStage11", "===== Stage 11 新春地图测试汇总：通过 %d，失败 %d =====" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(name: String, fn: Callable) -> void:
	TimeManager.reset()
	DamagePipeline.reset()
	RunConfig.clear_heat_affixes()
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	var err: String = await fn.call()
	if err.is_empty():
		_passed += 1
		Log.info("TestStage11", "[PASS] %s" % name)
	else:
		_failed += 1
		Log.error("TestStage11", "[FAIL] %s -> %s" % [name, err])

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_stage_config_and_zero_lag() -> String:
	var all_stages: Array[Dictionary] = RunConfig.get_all_stage_configs()
	if all_stages.size() != 3:
		return "可选地图数量应为 3，实际=%d" % all_stages.size()
	var cfg: Dictionary = RunConfig.get_stage_config(RunConfig.StageId.STAGE3_NEW_YEAR_CITY)
	if String(cfg.get("boss_id", "")) != "boss_nian" or not String(cfg.get("name", "")).contains("赛博春节不夜城"):
		return "第三关新春地图配置异常: %s" % str(cfg)
	if not SaveManager.is_stage_unlocked(RunConfig.STAGE_KEY_NEW_YEAR):
		return "赛博春节不夜城应默认开放"

	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	await get_tree().process_frame

	var rf_node: Node = arena.get_node_or_null("RainforestFloorRect")
	var vfl: StageViewportFrameLayer = arena.get_node_or_null("StageViewportFrameLayer") as StageViewportFrameLayer
	var canopy_cnt: int = vfl.get_canopy_element_count() if vfl != null else 0
	var player: PlayerController = arena.get_node("Player") as PlayerController
	player.position = Vector2(180.0, 120.0)
	await get_tree().process_frame
	var trail_cnt: int = int(arena.call(&"get_step_trail_count"))
	await _dispose_node(arena)

	# 验证选图轮播可无缝聚焦到第三关并加载年兽立绘
	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout(LoadoutSelectScreen.SelectStep.STAGE)
	ls.focus_stage(RunConfig.StageId.STAGE3_NEW_YEAR_CITY, true)
	await get_tree().process_frame
	var preview_ok: bool = ls.get_preview_stage() == RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var vis_ok: bool = ls.get_visible_stage_card_count() == 3
	await _dispose_node(ls)

	if rf_node != null or canopy_cnt != 8 or trail_cnt < 1:
		return "零卡顿新春地图渲染或踩踏特效异常 (rf=%s canopy=%d trail=%d)" % [str(rf_node != null), canopy_cnt, trail_cnt]
	if not preview_ok or not vis_ok:
		return "选图界面未能正确聚焦赛博春节不夜城 (preview_ok=%s vis_ok=%s)" % [str(preview_ok), str(vis_ok)]
	return ""

func _test_enemy_red_scarf_and_pool_sync() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	wc.clear_weapons()
	wd.enabled = false

	var slime: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, Vector2(220.0, 0.0))
	var ppt: EnemyBase = wd.spawn_enemy_data(_DATA_PPT, Vector2(-220.0, 0.0))
	var elite: EnemyBase = wd.spawn_enemy_data(_DATA_ELITE_KPI, Vector2(0.0, -240.0))
	var boss: EnemyBase = wd.force_spawn_boss()
	await get_tree().process_frame

	var s3_slime: bool = slime != null and slime.is_new_year_scarf_visible()
	var s3_ppt: bool = ppt != null and ppt.is_new_year_scarf_visible()
	var s3_elite: bool = elite != null and elite.is_new_year_scarf_visible()
	var s3_boss: bool = boss != null and boss.is_new_year_scarf_visible()

	# 归还对象池后切回第一关复用，确保非新春地图不残留红围巾
	if slime != null:
		PoolManager.release_node(slime)
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var reused_slime: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, Vector2(260.0, 0.0))
	var s1_hidden: bool = reused_slime != null and (not reused_slime.is_new_year_scarf_visible())
	await _dispose_node(arena)

	if not (s3_slime and s3_ppt and s3_elite and s3_boss and s1_hidden):
		return "怪物红围巾佩戴或跨图复用同步异常 (slime=%s ppt=%s elite=%s boss=%s s1_hidden=%s)" % [
			str(s3_slime), str(s3_ppt), str(s3_elite), str(s3_boss), str(s1_hidden)
		]
	return ""

func _test_four_new_year_buildings() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wc.clear_weapons()
	wd.enabled = false

	var initial_props: Array[StageInteractiveProp] = arena.call(&"get_stage_interactive_props") as Array[StageInteractiveProp]
	if not initial_props.is_empty():
		await _dispose_node(arena)
		return "赛博春节不夜城开局 t=0 不应堆放固定建筑，实际=%d" % initial_props.size()

	var shrine: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FIRECRACKER_SHRINE)) as StageInteractiveProp
	var pagoda: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FORTUNE_PAGODA)) as StageInteractiveProp
	var dumpling: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.DUMPLING_STALL)) as StageInteractiveProp
	var drum: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.LION_DRUM_STAGE)) as StageInteractiveProp
	var dragon_p: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.DRAGON_PARADE_ANCHOR)) as StageInteractiveProp
	var wish_a: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.WISH_LANTERN_ANCHOR)) as StageInteractiveProp
	var props: Array[StageInteractiveProp] = [shrine, pagoda, dumpling, drum, dragon_p, wish_a]
	for p: StageInteractiveProp in props:
		if p == null:
			await _dispose_node(arena)
			return "六大新春特色建筑/锚点动态生成失败"
		var tex: Texture2D = StageInteractiveProp.get_prop_texture(p.kind)
		if tex == null or tex.get_width() < 256:
			await _dispose_node(arena)
			return "新春特色建筑缺少高清定制立绘 (kind=%d)" % int(p.kind)
		if StageWallObstacle.is_point_blocked_by_wall(p.global_position, 40.0):
			await _dispose_node(arena)
			return "新春特色建筑落点与不可通行墙体重叠 (kind=%d pos=%s)" % [int(p.kind), str(p.global_position)]

	# 1. 天雷烟花炮楼：重创敌人 + 清弹幕 + 发射 3 枚自导烟花火箭
	var e1: EnemyBase = wd.spawn_enemy_data(_DATA_SLIME, shrine.global_position + Vector2(60.0, 0.0))
	e1.max_hp = 500.0
	e1.current_hp = 500.0
	var bullet: HazardBase = HazardBase.new()
	bullet.global_position = shrine.global_position + Vector2(80.0, 0.0)
	bullet.is_contact_hazard = false
	hazards.add_child(bullet)
	bullet.configure(false, 12.0, &"test_b", Vector2.ZERO, 10.0, 10.0)
	player.global_position = shrine.global_position
	var shrine_trig: bool = shrine.step_prop(0.05)
	var shrine_rockets: int = shrine.get_active_rocket_count()
	var shrine_dmg_ok: bool = e1.current_hp < 500.0
	var shrine_clear_ok: bool = (not is_instance_valid(bullet)) or bullet.is_queued_for_deletion() or not bullet.visible

	# 2. 赛博财神摇钱树：加金币 + 全图吸经验 + 6s 增伤 +30% + 与炮楼形成彩灯庙会连线!
	var gold_before: int = rs.gold
	lum.spawn_xp_orb(Vector2(600.0, 600.0), 10, Vector2.ZERO)
	player.global_position = pagoda.global_position
	var pagoda_trig: bool = pagoda.step_prop(0.05)
	var tether_cnt: int = int(arena.call(&"get_active_lantern_tether_count"))
	var pagoda_ok: bool = pagoda_trig and rs.gold >= gold_before + StageInteractiveProp.FORTUNE_PAGODA_GOLD and wc.get_temp_damage_multiplier() >= 1.29 and tether_cnt >= 1

	# 3. 九宫格火锅饺子摊：回血 + 2.5s 无敌护盾 + 5.5s 麻辣沸汤灼烧结界
	player.current_hp = 40.0
	player.global_position = dumpling.global_position
	var dump_trig: bool = dumpling.step_prop(0.05)
	var dump_ok: bool = dump_trig and player.current_hp > 40.0 and player.is_invulnerable() and dumpling.is_hotpot_broth_active()

	# 4. 醒狮战鼓台：对精英/Boss 造成巨额失衡 + 移速/攻速双 +25%
	var elite: EnemyBase = wd.spawn_enemy_data(_DATA_ELITE_KPI, drum.global_position + Vector2(120.0, 0.0))
	player.global_position = drum.global_position
	var drum_trig: bool = drum.step_prop(0.05)
	var drum_ok: bool = drum_trig and elite.stagger_current > 50.0 and player.vent_speed_multiplier >= 1.24 and wc.get_temp_attack_speed_cooldown_multiplier() < 0.85

	# 5. 赛博舞龙巡游柱：唤醒 10 节发光金龙环绕巡游
	player.global_position = dragon_p.global_position
	var dragon_trig: bool = dragon_p.step_prop(0.05)
	var dragon_segs: int = dragon_p.get_active_dragon_segment_count()
	var dragon_ok: bool = dragon_trig and dragon_segs == StageInteractiveProp.DRAGON_PARADE_SEGMENTS

	# 6. 孔明灯祈福许愿坛：站圈累计 2.2s 放飞孔明灯并抽取新春上上签运
	var dmg_before_wish: float = wc.bonus_damage_multiplier
	player.global_position = wish_a.global_position
	var wish_trig: bool = false
	for _w: int in range(30):
		if wish_a.step_prop(0.10):
			wish_trig = true
			break
	var wish_ok: bool = wish_trig and (not wish_a.get_last_wish_fortune().is_empty()) and wc.bonus_damage_multiplier > dmg_before_wish + 0.04

	await _dispose_node(arena)
	if not (shrine_trig and shrine_dmg_ok and shrine_clear_ok and shrine_rockets == 3):
		return "天雷烟花炮楼异常 (trig=%s dmg=%s clear=%s rockets=%d)" % [str(shrine_trig), str(shrine_dmg_ok), str(shrine_clear_ok), shrine_rockets]
	if not pagoda_ok or not dump_ok or not drum_ok:
		return "摇钱树/火锅摊/醒狮鼓或彩灯连线异常 (pagoda=%s tethers=%d dump=%s drum=%s)" % [str(pagoda_ok), tether_cnt, str(dump_ok), str(drum_ok)]
	if not dragon_ok or not wish_ok:
		return "赛博舞龙柱或孔明灯许愿坛异常 (dragon=%s segs=%d wish=%s fortune=%s)" % [str(dragon_ok), dragon_segs, str(wish_ok), wish_a.get_last_wish_fortune()]
	return ""

func _test_stage1_and_stage2_new_anchors() -> String:
	# 1. 一关 996 打卡考勤锚点：打卡连签 + 金币 + 暴击增幅
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	var a1: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a1)
	var p1: PlayerController = a1.get_node("Player") as PlayerController
	var rs1: RunState = a1.call(&"get_run_state") as RunState
	var punch: StageInteractiveProp = a1.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.PUNCH_CLOCK_ANCHOR)) as StageInteractiveProp
	var s1_ok: bool = false
	if punch != null and StageInteractiveProp.get_prop_texture(punch.kind) != null:
		var g0: int = rs1.gold
		p1.global_position = punch.global_position
		var trig1: bool = punch.step_prop(0.05)
		s1_ok = trig1 and punch.get_punch_streak() >= 1 and rs1.gold > g0 and p1.get_temp_crit_bonus() >= 0.17
	await _dispose_node(a1)
	if not s1_ok:
		return "一关 996 打卡考勤锚点未正确触发连签金币与暴击增幅"

	# 2. 二关 量子超频散热锚点：站圈高频攻速 + 满热液氮泄压波
	RunConfig.selected_stage = RunConfig.StageId.STAGE2_SERVER_ROOM
	var a2: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(a2)
	var p2: PlayerController = a2.get_node("Player") as PlayerController
	var wc2: WeaponController = a2.get_node("WeaponController") as WeaponController
	var wd2: WaveDirector = a2.get_node("WaveDirector") as WaveDirector
	wc2.clear_weapons()
	wd2.enabled = false
	var tower: StageInteractiveProp = a2.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.OVERCLOCK_TOWER_ANCHOR)) as StageInteractiveProp
	var s2_ok: bool = false
	if tower != null and StageInteractiveProp.get_prop_texture(tower.kind) != null:
		var target_e: EnemyBase = wd2.spawn_enemy_data(_DATA_SLIME, tower.global_position + Vector2(95.0, 0.0))
		target_e.max_hp = 800.0
		target_e.current_hp = 800.0
		p2.global_position = tower.global_position
		var vented: bool = false
		var boosted_atk: bool = false
		for _step: int in range(60):
			if tower.step_prop(0.10):
				vented = true
				break
			if wc2.get_temp_attack_speed_cooldown_multiplier() < 0.80:
				boosted_atk = true
		s2_ok = boosted_atk and vented and target_e.current_hp < 800.0
	await _dispose_node(a2)
	if not s2_ok:
		return "二关量子超频散热锚点未正确赋予攻速增幅或触发满热液氮泄压"
	return ""

func _test_nian_boss_kit_and_victory() -> String:
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path("user://test_stage11_nian_tmp.json", false)
	SaveManager.reset_save()

	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var res_screen: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	wc.clear_weapons()
	wd.enabled = false
	player.max_hp = 9999.0
	player.current_hp = 9999.0

	var boss_raw: EnemyBase = wd.force_spawn_boss()
	if not (boss_raw is EnemyBossNian):
		await _dispose_node(arena)
		SaveManager.set_save_path(orig_path, true)
		return "第三关新春地图终局 Boss 应为 EnemyBossNian"
	var nian: EnemyBossNian = boss_raw as EnemyBossNian

	# 验证烟花 Boss 弹环发射 is_boss = true
	var salvo_cnt: int = nian.fire_firework_salvo()
	var saw_boss_bullet: bool = false
	for h: Node in hazards.get_children():
		if h is HazardBase and (h as HazardBase).visible and (h as HazardBase).is_boss:
			saw_boss_bullet = true
			break

	# 步进 AI，观测三大招牌机制：烟花火箭、天降元宝雨、醒狮爆竹莲步
	var saw_rocket: bool = false
	var saw_ingot: bool = false
	var saw_firecracker: bool = false
	for _i: int in range(340):
		nian.step_ai(0.05)
		if nian.get_active_rocket_count() > 0:
			saw_rocket = true
		if nian.get_active_ingot_count() > 0:
			saw_ingot = true
		if nian.get_active_firecracker_count() > 0:
			saw_firecracker = true

	# 半血进入 P2，随后击杀触发通关与驱逐年兽成就
	nian.take_damage(nian.max_hp * 0.55)
	var entered_p2: bool = nian.get_phase() == 2
	nian.take_damage(nian.max_hp * 2.0)
	var victory_open: bool = res_screen.is_open() and res_screen.was_victory()
	var ach_ok: bool = SaveManager.is_achievement_unlocked("boss_nian_slayer")

	await _dispose_node(arena)
	var abs_tmp: String = ProjectSettings.globalize_path("user://test_stage11_nian_tmp.json")
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	SaveManager.set_save_path(orig_path, true)

	if salvo_cnt < 10 or not saw_boss_bullet:
		return "年兽烟花 Boss 弹环异常 (cnt=%d is_boss=%s)" % [salvo_cnt, str(saw_boss_bullet)]
	if not (saw_rocket and saw_ingot and saw_firecracker):
		return "年兽三大新春招牌技未完整触发 (rocket=%s ingot=%s cracker=%s)" % [str(saw_rocket), str(saw_ingot), str(saw_firecracker)]
	if not (entered_p2 and victory_open and ach_ok):
		return "年兽 P2 或击杀通关成就异常 (p2=%s victory=%s ach=%s)" % [str(entered_p2), str(victory_open), str(ach_ok)]
	return ""

func _test_new_year_random_events() -> String:
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	var rs: RunState = arena.call(&"get_run_state") as RunState
	wc.clear_weapons()
	wd.enabled = false

	# 1. 万响鞭炮闹新春：5 串鞭炮全部引爆 -> 奖励 +45G 与 +10% 永久伤害加成
	var fc_completed: Array[bool] = [false]
	ed.event_completed.connect(func(k: ArenaEventDirector.EventKind, _s: String) -> void:
		if k == ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS:
			fc_completed[0] = true
	)
	var gold_0: int = rs.gold
	var dmg_0: float = wc.bonus_damage_multiplier
	ed.trigger_event(ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS)
	var fc_nodes: Array[Node2D] = ed.get_firecracker_nodes()
	if fc_nodes.size() != ArenaEventDirector.FIRECRACKER_STRING_COUNT:
		await _dispose_node(arena)
		return "万响鞭炮活动应刷出 5 串鞭炮，实际=%d" % fc_nodes.size()
	for fc: Node2D in fc_nodes:
		if is_instance_valid(fc):
			player.global_position = fc.global_position
			ed.step_events(0.05)
	var fc_ok: bool = fc_completed[0] and rs.gold >= gold_0 + ArenaEventDirector.FIRECRACKER_FINALE_GOLD and wc.bonus_damage_multiplier > dmg_0 + 0.08

	# 2. 天降新春红包雨：收集 6 个红包 -> 回复生命 + 充能奥义 + 金币大奖
	var env_completed: Array[bool] = [false]
	ed.event_completed.connect(func(k: ArenaEventDirector.EventKind, _s: String) -> void:
		if k == ArenaEventDirector.EventKind.NEW_YEAR_RED_ENVELOPE_RAIN:
			env_completed[0] = true
	)
	player.current_hp = 50.0
	rs.ult_energy = 0.0
	var gold_1: int = rs.gold
	ed.trigger_event(ArenaEventDirector.EventKind.NEW_YEAR_RED_ENVELOPE_RAIN)
	for _step: int in range(60):
		var envs: Array[Node2D] = ed.get_red_envelope_nodes()
		if not envs.is_empty():
			player.global_position = envs[0].global_position
		ed.step_events(0.20)
		if env_completed[0]:
			break
	var env_ok: bool = (
		env_completed[0]
		and player.current_hp > 50.0
		and rs.ult_energy >= 40.0
		and rs.gold >= gold_1 + ArenaEventDirector.RED_ENVELOPE_JACKPOT_GOLD + ArenaEventDirector.RED_ENVELOPE_GOLD_EACH * 6
	)
	await _dispose_node(arena)

	if not fc_ok:
		return "万响鞭炮闹新春全引爆奖励异常 (completed=%s gold_delta=%d dmg=%.2f->%.2f)" % [str(fc_completed[0]), rs.gold - gold_0, dmg_0, wc.bonus_damage_multiplier]
	if not env_ok:
		return "天降新春红包雨收集与压岁大奖结算异常 (completed=%s hp=%.1f ult=%.1f gold_delta=%d)" % [str(env_completed[0]), player.current_hp, rs.ult_energy, rs.gold - gold_1]
	return ""

func _capture_visual_screenshots() -> void:
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_SERVER, false)
	SaveManager.add_gold(888)

	# 1. 战场选择轮播页（聚焦展示第三关《赛博春节不夜城》+ 其余两关）
	var ls: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(ls)
	ls.show_loadout(LoadoutSelectScreen.SelectStep.STAGE)
	ls.focus_stage(RunConfig.StageId.STAGE3_NEW_YEAR_CITY, true)
	for _i: int in range(24):
		await get_tree().process_frame
	_save_viewport_png("D:/MeatGame/docs/screenshots/03_stage_select.png")
	await _dispose_node(ls)

	# 2. 新春地图实机混战（红围巾怪群 + 四大功能建筑 + 万响鞭炮串 + 年兽机甲烟花）
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	RunConfig.set_mode(RunConfig.StageMode.QUICK_3M)
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	for _k: int in range(8):
		await get_tree().process_frame

	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var ed: ArenaEventDirector = arena.get_node("ArenaEventDirector") as ArenaEventDirector
	wd.enabled = false
	player.max_hp = 9999.0
	player.current_hp = 9999.0

	player.position = Vector2(-170.0, 56.0)
	await get_tree().process_frame
	player.position = Vector2(-105.0, 28.0)
	await get_tree().process_frame
	player.position = Vector2(-40.0, 12.0)
	await get_tree().process_frame

	var mob_specs: Array[Array] = [
		[_DATA_SLIME, Vector2(-235.0, -135.0)],
		[_DATA_SLIME, Vector2(-180.0, 175.0)],
		[_DATA_WARRIOR, Vector2(-275.0, 120.0)],
		[_DATA_WARRIOR, Vector2(185.0, 205.0)],
		[_DATA_PPT, Vector2(-190.0, -245.0)],
		[_DATA_TURRET, Vector2(260.0, 155.0)],
		[_DATA_ELITE_KPI, Vector2(-335.0, -190.0)],
	]
	for spec: Array in mob_specs:
		wd.spawn_enemy_data(spec[0] as EnemyData, spec[1] as Vector2)

	ed.trigger_event(ArenaEventDirector.EventKind.NEW_YEAR_FIRECRACKERS)

	# 动态生成 3 座新春建筑并激活舞龙与彩灯连线，呈现自然散布的动态建筑、舞龙、墙体与年兽机甲！
	var sh_node: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FIRECRACKER_SHRINE)) as StageInteractiveProp
	var pa_node: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.FORTUNE_PAGODA)) as StageInteractiveProp
	var dp_node: StageInteractiveProp = arena.call(&"spawn_random_stage_building", int(StageInteractiveProp.PropKind.DRAGON_PARADE_ANCHOR)) as StageInteractiveProp
	for b_node: StageInteractiveProp in [sh_node, pa_node, dp_node]:
		if b_node != null:
			b_node.dynamic_lifecycle_enabled = false
			b_node.scale = Vector2.ONE
			b_node.modulate = Color.WHITE
	if sh_node != null and pa_node != null:
		player.position = sh_node.global_position
		sh_node.step_prop(0.05)
		sh_node.cooldown_remaining = 0.0
		player.position = pa_node.global_position
		pa_node.step_prop(0.05)
		pa_node.cooldown_remaining = 0.0
	if dp_node != null:
		player.position = dp_node.global_position
		dp_node.step_prop(0.05)
		dp_node.cooldown_remaining = 0.0

	var nian: EnemyBossNian = wd.force_spawn_boss() as EnemyBossNian
	# 等待实机警报条完整退场（1.65s），再摆拍清晰无遮挡的新春广场混战特写
	await get_tree().create_timer(1.65).timeout
	player.position = Vector2(-55.0, 22.0)
	if nian != null and is_instance_valid(nian):
		nian.position = Vector2(215.0, -45.0)
		nian.fire_firework_salvo(Vector2(285.0, -155.0))
		for _s: int in range(20):
			nian.step_ai(0.05)

	for _f: int in range(14):
		await get_tree().process_frame
	_save_viewport_png("D:/MeatGame/docs/screenshots/08_new_year_map.png")
	await _dispose_node(arena)

func _save_viewport_png(abs_path: String) -> void:
	var tex: Texture2D = get_viewport().get_texture()
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		img.save_png(abs_path)

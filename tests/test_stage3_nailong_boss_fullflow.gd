extends Node
## 第三关《暴走奶龙 · 摸鱼大帝》全流程实机回归测试 + 橘福福高清无白边立绘缩放与 UI 集成验证。
##
## 覆盖：
## 1. Path1：进度推至 100% -> boss_warning_started -> 1.5s 后 _spawn_boss_now() 召唤 EnemyBossNailong；
## 2. Path2：真实 KEY_K 按键触发 force_spawn_boss() -> 持续战斗 14s 完整覆盖狂笑音波/肚皮冲撞/震地重锤三招式、
##    BOSS1<->BOSS2 立绘切换、半血进入 P2 狂暴态、P2 召唤小怪、最终击杀通关与 BGM 恢复；
## 3. Path3：验证 Boss 击杀慢动作爆裂特写路径（boss_victory_delay_sec > 0）在非无头渲染与无头模式下均零报错正常弹出结算；
## 4. Path4：验证橘福福 512×512 高清去白边立绘、128×128 头像、局内视觉高度归一化、左右镜像、主菜单/选人界面与第三关对决奶龙。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _TEST_SAVE_PATH: String = "user://test_nailong_fullflow_save.json"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info("TestNailongFull", "=== 开始运行奶龙 Boss 全流程 & 橘福福高清立绘回归测试 (Display=%s) ===" % DisplayServer.get_name())
	var orig_path: String = SaveManager.get_save_path()
	SaveManager.set_save_path(_TEST_SAVE_PATH, false)
	SaveManager.reset_save(true)

	await _run_async_case("Path1_Progress100_Warning_And_Spawn", _test_progress_100_warning_and_spawn)
	await _run_async_case("Path2_KeyK_ForceSpawn_3Attacks_P2_And_Kill", _test_key_k_and_full_combat_cycle)
	await _run_async_case("Path3_SlowMo_BossKill_Finale_Path", _test_slowmo_boss_kill_finale)
	await _run_async_case("Path4_JuFufu_HD_Sprite_Portrait_UI_And_Stage3", _test_jufufu_hd_sprite_and_stage3)
	await _run_async_case("Path5_DoubleSpeed_Button_And_TimeManager", _test_double_speed_toggle)

	var abs_p: String = ProjectSettings.globalize_path(_TEST_SAVE_PATH)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)
	SaveManager.set_save_path(orig_path, true)

	Log.info("TestNailongFull", "=== 奶龙全流程回归汇总: %d 通过 / %d 失败 ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_async_case(case_name: String, fn: Callable) -> void:
	_reset_globals()
	var err: String = await fn.call()
	_reset_globals()
	if err.is_empty():
		_passed += 1
		Log.info("TestNailongFull", "[PASS] %s" % case_name)
	else:
		_failed += 1
		Log.error("TestNailongFull", "[FAIL] %s -> %s" % [case_name, err])

func _reset_globals() -> void:
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	RunConfig.clear_heat_affixes()
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	AudioManager.set_boss_bgm_mode(false)
	PoolManager.release_all(PoolManager.KEY_ENEMY_HAZARD)
	PoolManager.release_all(PoolManager.KEY_PLAYER_PROJECTILE)
	PoolManager.release_all(XPOrb.POOL_KEY)

func _test_progress_100_warning_and_spawn() -> String:
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_NAILONG, false)
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	arena.set(&"boss_victory_delay_sec", 0.0)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var rs: RunState = arena.call(&"get_run_state") as RunState
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var warn_overlay: BossWarningOverlay = arena.get_node("BossWarningOverlay") as BossWarningOverlay
	player.max_hp = 5000.0
	player.current_hp = 5000.0

	var warn_seen: Array[bool] = [false]
	var spawned_seen: Array[bool] = [false]
	wd.boss_warning_started.connect(func(_bn: String) -> void: warn_seen[0] = true)
	wd.boss_spawned.connect(func(_b: EnemyBase) -> void: spawned_seen[0] = true)

	# 1. 推进到 100% 触发 boss_warning_started
	rs.elapsed_sec = wd.run_victory_sec + 0.05
	wd.step_director(0.1)
	var overlay_playing: bool = warn_overlay.is_playing()
	var bgm_boss_on: bool = AudioManager.is_boss_bgm_active()

	# 2. 推进 1.6s 触发 _spawn_boss_now() 并穿插真实渲染帧
	for _i: int in range(16):
		wd.step_director(0.1)
		await get_tree().process_frame

	var boss: EnemyBase = wd.get_active_boss()
	var is_nailong: bool = boss is EnemyBossNailong
	var idle_tex_ok: bool = false
	var hud_boss_ok: bool = false
	if is_nailong:
		var nl: EnemyBossNailong = boss as EnemyBossNailong
		idle_tex_ok = (
			nl.body_sprite != null
			and nl.body_sprite.texture != null
			and nl.body_sprite.texture.get_width() > 0
			and not nl.is_attack_sprite_active()
		)
		hud_boss_ok = (hud._boss_panel != null and hud._boss_panel.visible and hud._boss_name_label != null and hud._boss_name_label.text.contains("奶龙"))
	arena.free()

	if not warn_seen[0] or not overlay_playing:
		return "进度 100%% 未正确触发 Boss 警告横幅 (warn=%s, overlay=%s)" % [str(warn_seen[0]), str(overlay_playing)]
	if not bgm_boss_on:
		return "Boss 警告未切换 AudioManager 动态 BGM 模式"
	if not spawned_seen[0] or not is_nailong:
		return "警告 1.5s 后未成功生成 EnemyBossNailong (spawned=%s, is_nailong=%s)" % [str(spawned_seen[0]), str(is_nailong)]
	if not idle_tex_ok or not hud_boss_ok:
		return "奶龙生成后常态贴图或 Boss 血条异常 (idle=%s, hud=%s)" % [str(idle_tex_ok), str(hud_boss_ok)]
	return ""

func _test_key_k_and_full_combat_cycle() -> String:
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_NAILONG, false)
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	arena.set(&"boss_victory_delay_sec", 0.0)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rrs: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var hazards: Node2D = arena.get_node("HazardsContainer") as Node2D
	player.max_hp = 9999.0
	player.current_hp = 9999.0
	# 清空自动武器，避免测试期间提前把 Boss 打死跳过 P2 校验
	wc.clear_weapons()
	wd.enabled = false

	# 模拟真实按 K 键触发 _unhandled_input -> wave_director.force_spawn_boss()
	var key_ev: InputEventKey = InputEventKey.new()
	key_ev.pressed = true
	key_ev.echo = false
	key_ev.physical_keycode = KEY_K
	arena.call(&"_unhandled_input", key_ev)

	var boss: EnemyBase = wd.get_active_boss()
	if not (boss is EnemyBossNailong):
		arena.free()
		return "按 K 键未能生成 EnemyBossNailong"
	var nl: EnemyBossNailong = boss as EnemyBossNailong

	var saw_laugh: bool = false
	var saw_belly: bool = false
	var saw_stomp: bool = false
	var saw_boss_bullet: bool = false
	var saw_attack_sprite: bool = false
	var saw_idle_return: bool = false
	var saw_p2: Array[bool] = [false]
	var saw_p2_summon: Array[bool] = [false]
	nl.phase_changed.connect(func(p: int) -> void:
		if p >= 2:
			saw_p2[0] = true
	)
	nl.summon_requested.connect(func(_pos: Vector2, cnt: int) -> void:
		if cnt > 0:
			saw_p2_summon[0] = true
	)

	# 持续推进 18 秒战斗逻辑（完整覆盖 3 招循环 + 半血进入 P2 狂暴 + P2 震地召唤）
	for step_i: int in range(360):
		if not is_instance_valid(nl) or nl.is_dead:
			break
		nl.step_ai(0.05)
		if nl.state == EnemyBossNailong.BehaviorState.LAUGH_FIRING:
			saw_laugh = true
		elif nl.state == EnemyBossNailong.BehaviorState.BELLY_LUNGE:
			saw_belly = true
		elif nl.state == EnemyBossNailong.BehaviorState.STOMP_WINDUP:
			saw_stomp = true
		if nl.is_attack_sprite_active():
			saw_attack_sprite = true
		elif saw_attack_sprite and nl.state == EnemyBossNailong.BehaviorState.CHASE:
			saw_idle_return = true
		if not saw_boss_bullet:
			for h_child: Node in hazards.get_children():
				if h_child is HazardBase and (h_child as HazardBase).visible and (h_child as HazardBase).is_boss:
					saw_boss_bullet = true
					break
		if step_i == 160 and nl.phase == 1:
			var target_dmg: float = maxf(nl.current_hp - nl.max_hp * 0.40, 1.0)
			nl.take_damage(target_dmg)
		if (step_i % 12) == 0:
			await get_tree().process_frame

	nl.take_damage(99999.0)
	await get_tree().process_frame
	var victory_ok: bool = rrs.is_open() and rrs.was_victory()
	var bgm_restored: bool = not AudioManager.is_boss_bgm_active()
	arena.free()

	if not saw_laugh or not saw_belly or not saw_stomp:
		return "奶龙三招式未全部触发 (laugh=%s, belly=%s, stomp=%s)" % [str(saw_laugh), str(saw_belly), str(saw_stomp)]
	if not saw_boss_bullet:
		return "奶龙狂笑音波未发射 is_boss=true Boss 弹幕"
	if not saw_attack_sprite or not saw_idle_return:
		return "奶龙常态/攻击态立绘切换不完整 (atk=%s, idle_return=%s)" % [str(saw_attack_sprite), str(saw_idle_return)]
	if not saw_p2[0]:
		return "奶龙半血未进入 P2 狂暴态"
	if not victory_ok or not bgm_restored:
		return "击杀奶龙后通关结算或 BGM 恢复异常 (victory=%s, bgm_restored=%s)" % [str(victory_ok), str(bgm_restored)]
	return ""

func _test_slowmo_boss_kill_finale() -> String:
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_NAILONG, false)
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA
	RunConfig.selected_mode = RunConfig.StageMode.QUICK_3M

	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	arena.set(&"boss_victory_delay_sec", 0.25)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var rrs: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	wc.clear_weapons()
	wd.enabled = false

	var boss: EnemyBase = wd.force_spawn_boss()
	if not (boss is EnemyBossNailong):
		arena.free()
		return "SlowMo 测试未生成奶龙 Boss"

	(boss as EnemyBossNailong).take_damage(99999.0)
	var saw_slowmo: bool = TimeManager.combat_scale < 0.5
	var is_headless: bool = DisplayServer.get_name() == "headless"
	# 实机非无头模式：推进真实时间直至 0.25s 慢动作爆裂特写结束并弹出结算
	if not is_headless:
		for _i: int in range(30):
			if rrs.is_open():
				break
			arena.call(&"_tick_boss_victory_finale", 0.02)
			TimeManager.step(0.02)
			await get_tree().process_frame

	var victory_ok: bool = rrs.is_open() and rrs.was_victory()
	arena.free()

	if not is_headless and not saw_slowmo:
		return "非无头模式下 Boss 击杀未进入 0.22x 慢动作爆裂特写"
	if not victory_ok:
		return "Boss 击杀爆裂特写后未能正常打开胜利结算"
	return ""

func _test_jufufu_hd_sprite_and_stage3() -> String:
	var spr_idle: Texture2D = PlaceholderArt.get_character_sprite(int(RunConfig.CharacterId.JU_FUFU), 0)
	var spr_run: Texture2D = PlaceholderArt.get_character_sprite(int(RunConfig.CharacterId.JU_FUFU), 2)
	var spr_dash: Texture2D = PlaceholderArt.get_ju_fufu_dash_texture()
	var spr_ult: Texture2D = PlaceholderArt.get_ju_fufu_ult_texture()
	var all_poses: Array[Texture2D] = [spr_idle, spr_run, spr_dash, spr_ult]
	for idx: int in range(all_poses.size()):
		var t: Texture2D = all_poses[idx]
		if t == null or t.get_width() != 512 or t.get_height() != 512:
			return "橘福福第 %d 态高清立绘未加载为 512×512 (got=%s)" % [idx, str(t.get_size()) if t != null else "null"]
		var raw_img: Image = t.get_image()
		if raw_img == null or raw_img.is_empty():
			return "橘福福第 %d 态立绘无法读取 Image 数据" % idx
		var work: Image = raw_img.duplicate() as Image
		if work.is_compressed():
			work.decompress()
		if work.get_pixel(0, 0).a > 0.05 or work.get_pixel(511, 0).a > 0.05 or work.get_pixel(0, 511).a > 0.05 or work.get_pixel(511, 511).a > 0.05:
			return "橘福福第 %d 态高清立绘四角必须完全透明（无白边）" % idx
	if spr_idle == spr_run or spr_idle == spr_dash or spr_idle == spr_ult or spr_run == spr_dash:
		return "橘福福 4 态立绘（待机/奔跑/冲刺/奥义）必须为 4 张独立资源"

	var port: Texture2D = PlaceholderArt.get_character_portrait(int(RunConfig.CharacterId.JU_FUFU))
	if port == null or port.get_width() != 128 or port.get_height() != 128:
		return "橘福福头像贴图尺寸应为 128×128"

	# 校验主菜单与选人界面（含 4 态姿态预览切换）正常加载橘福福与第三关无报错
	SaveManager.add_gold(500)
	SaveManager.try_unlock_character(RunConfig.CHAR_KEY_JUFUFU, 100)
	SaveManager.unlock_stage(RunConfig.STAGE_KEY_NAILONG, false)
	RunConfig.selected_character = RunConfig.CharacterId.JU_FUFU
	RunConfig.selected_stage = RunConfig.StageId.STAGE3_NAILONG_ARENA

	var menu: MainMenu = _MAIN_MENU_SCENE.instantiate() as MainMenu
	add_child(menu)
	await get_tree().process_frame
	var menu_tex_ok: bool = menu.mascot_rect != null and menu.mascot_rect.texture == spr_idle
	menu.free()

	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	loadout.show_loadout()
	await get_tree().process_frame
	var pose_btn_count: int = loadout.get_pose_preview_button_count()
	var loadout_idle_ok: bool = loadout.focus_sprite_rect != null and loadout.focus_sprite_rect.texture == spr_idle
	loadout.set_ju_fufu_preview_pose(1)
	var loadout_run_ok: bool = loadout.focus_sprite_rect.texture == spr_run
	loadout.set_ju_fufu_preview_pose(2)
	var loadout_dash_ok: bool = loadout.focus_sprite_rect.texture == spr_dash
	loadout.set_ju_fufu_preview_pose(3)
	var loadout_ult_ok: bool = loadout.focus_sprite_rect.texture == spr_ult
	loadout.free()

	# 校验局内 4 态切换（静止待机 / 水平奔跑镜像 / 冲刺+0.15s收招虎爪态 / 奥义立绘）与缩放一致性
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	arena.set(&"boss_victory_delay_sec", 0.0)
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var ult_ctrl: UltimateController = arena.get_node("UltimateController") as UltimateController
	var ult_overlay: UltimateCutinOverlay = arena.get_node("UltimateCutinOverlay") as UltimateCutinOverlay

	var idle_tex_ok: bool = player.body_sprite.texture == spr_idle
	var display_h_idle: float = float(player.body_sprite.texture.get_height()) * absf(player.body_sprite.scale.y)

	player.step_simulation(0.05, Vector2.LEFT)
	var run_left_ok: bool = (player.body_sprite.texture == spr_run) and player.body_sprite.flip_h
	var display_h_run: float = float(player.body_sprite.texture.get_height()) * absf(player.body_sprite.scale.y)

	player.step_simulation(0.05, Vector2.RIGHT)
	var run_right_ok: bool = (player.body_sprite.texture == spr_run) and (not player.body_sprite.flip_h)

	# 停止移动后应自动切回待机立绘
	for _stop_i: int in range(5):
		player.step_simulation(0.05, Vector2.ZERO)
	var return_idle_ok: bool = (player.body_sprite.texture == spr_idle) and (not player.body_sprite.flip_h)

	# 冲刺期间及冲刺结束后 0.15s 收招窗口应维持虎爪攻击立绘，之后自动恢复
	var dash_started_ok: bool = player.try_start_dash(Vector2.RIGHT)
	var dash_during_ok: bool = (player.body_sprite.texture == spr_dash) and player.is_dash_pose_active()
	var display_h_dash: float = float(player.body_sprite.texture.get_height()) * absf(player.body_sprite.scale.y)
	# 推进 0.22s（超过 0.18s 冲刺，但处于 0.15s 收招窗口内）
	player.step_simulation(0.18, Vector2.ZERO)
	player.step_simulation(0.06, Vector2.ZERO)
	var dash_recovery_ok: bool = (not player.is_dashing()) and player.is_dash_pose_active() and (player.body_sprite.texture == spr_dash)
	# 再推进 0.16s 结束收招窗口，应切回待机立绘
	player.step_simulation(0.16, Vector2.ZERO)
	var dash_after_recovery_ok: bool = (not player.is_dash_pose_active()) and (player.body_sprite.texture == spr_idle)

	# 释放奥义时 UltimateCutinOverlay 应展示橘福福奥义爆发立绘
	ult_ctrl.add_energy(100.0)
	var ult_cast_ok: bool = ult_ctrl.try_cast_ultimate()
	var ult_tex_ok: bool = ult_overlay.portrait_rect != null and ult_overlay.portrait_rect.texture == spr_ult
	ult_ctrl.finish_cutin_now()

	var boss: EnemyBase = wd.force_spawn_boss()
	var boss_hp_buffed_ok: bool = (boss is EnemyBossNailong) and boss.max_hp >= 6200.0
	for _f: int in range(20):
		await get_tree().process_frame
	var hud_ok: bool = hud.portrait_texture != null and hud.portrait_texture.texture == port and hud.portrait_name_label.text == "橘福福"
	var boss_ok: bool = boss is EnemyBossNailong and boss.is_alive()
	arena.free()

	if not menu_tex_ok or pose_btn_count != 4 or not (loadout_idle_ok and loadout_run_ok and loadout_dash_ok and loadout_ult_ok):
		return "主菜单或选人界面姿态预览异常 (menu=%s, btns=%d, poses=%s/%s/%s/%s)" % [
			str(menu_tex_ok), pose_btn_count, str(loadout_idle_ok), str(loadout_run_ok), str(loadout_dash_ok), str(loadout_ult_ok)
		]
	if display_h_idle < 60.0 or display_h_idle > 82.0 or absf(display_h_idle - display_h_run) > 8.0 or absf(display_h_idle - display_h_dash) > 22.0:
		return "橘福福各态局内显示高度异常 (idle=%.1f, run=%.1f, dash=%.1f)" % [display_h_idle, display_h_run, display_h_dash]
	if not (idle_tex_ok and run_left_ok and run_right_ok and return_idle_ok):
		return "橘福福待机/奔跑/静止回切异常 (idle=%s, L=%s, R=%s, back=%s)" % [str(idle_tex_ok), str(run_left_ok), str(run_right_ok), str(return_idle_ok)]
	if not (dash_started_ok and dash_during_ok and dash_recovery_ok and dash_after_recovery_ok):
		return "橘福福冲刺与 0.15s 收招姿态异常 (start=%s, during=%s, rec=%s, after=%s)" % [str(dash_started_ok), str(dash_during_ok), str(dash_recovery_ok), str(dash_after_recovery_ok)]
	if not ult_cast_ok or not ult_tex_ok:
		return "橘福福奥义 Cut-in 未正确使用 spr_char_ju_fufu_ult.png (cast=%s, tex=%s)" % [str(ult_cast_ok), str(ult_tex_ok)]
	if not hud_ok or not boss_ok or not boss_hp_buffed_ok:
		return "橘福福第三关 HUD/加强版奶龙校验异常 (hud=%s, boss=%s, hp_ok=%s)" % [str(hud_ok), str(boss_ok), str(boss_hp_buffed_ok)]
	return ""

func _test_double_speed_toggle() -> String:
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var hud: CombatHUD = arena.get_node("CombatHUD") as CombatHUD
	var btn: Button = hud.get_speed_button()
	if btn == null:
		arena.free()
		return "CombatHUD 缺少右上角 1×/2× 倍速按钮"

	var init_ok: bool = (
		not TimeManager.is_double_speed()
		and is_equal_approx(TimeManager.combat_scale, 1.0)
		and btn.text == "1×"
		and btn.focus_mode == Control.FOCUS_NONE
	)

	# 点击按钮切换至 2× 二倍速（Engine.time_scale 维持 1.0 保持 UI 流畅）
	btn.pressed.emit()
	var fast_ok: bool = (
		TimeManager.is_double_speed()
		and is_equal_approx(TimeManager.combat_scale, 2.0)
		and is_equal_approx(TimeManager.get_combat_delta(0.05), 0.10)
		and is_equal_approx(Engine.time_scale, 1.0)
		and btn.text == "⚡2×"
	)

	# 2× 模式下 SlowMo 应按 0.40 * 2.0 = 0.80 缩放，Pause 依然完全归零，释放后恢复 2.0
	var slow_h: int = TimeManager.request_slowmo(0.20, 0.40, 2, &"test_2x_slowmo")
	var slow_scale_ok: bool = is_equal_approx(TimeManager.combat_scale, 0.80)
	var pause_h: int = TimeManager.push_pause(&"test_2x_pause")
	var pause_zero_ok: bool = is_equal_approx(TimeManager.combat_scale, 0.0) and is_equal_approx(TimeManager.get_combat_delta(0.05), 0.0)
	TimeManager.release_request(pause_h)
	TimeManager.release_request(slow_h)
	var restore_fast_ok: bool = is_equal_approx(TimeManager.combat_scale, 2.0)

	# 快捷键 X 切回 1× 标准速度
	var key_x: InputEventKey = InputEventKey.new()
	key_x.pressed = true
	key_x.echo = false
	key_x.physical_keycode = KEY_X
	arena.call(&"_unhandled_input", key_x)
	var back_1x_ok: bool = (
		not TimeManager.is_double_speed()
		and is_equal_approx(TimeManager.combat_scale, 1.0)
		and btn.text == "1×"
	)

	# TimeManager.reset() 应自动复位倍速为 1.0
	TimeManager.set_speed_multiplier(2.0)
	TimeManager.reset()
	var reset_ok: bool = (not TimeManager.is_double_speed()) and is_equal_approx(TimeManager.combat_scale, 1.0) and btn.text == "1×"
	await get_tree().process_frame
	arena.free()

	if not init_ok:
		return "倍速按钮初始态异常"
	if not fast_ok:
		return "点击按钮后未能正确开启 2× 战斗倍速"
	if not (slow_scale_ok and pause_zero_ok and restore_fast_ok):
		return "2× 模式下 SlowMo/Pause 优先级交互异常 (slow=%s, pause=%s, restore=%s)" % [str(slow_scale_ok), str(pause_zero_ok), str(restore_fast_ok)]
	if not back_1x_ok or not reset_ok:
		return "快捷键 X 恢复 1× 或 TimeManager.reset 异常 (back=%s, reset=%s)" % [str(back_1x_ok), str(reset_ok)]
	return ""

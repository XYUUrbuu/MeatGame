extends Node
## Gemini API 集成全链路自动化验收套件（5 组用例）：
## 1. Interactions API v1 请求体构造（model/store/response_format JSON Schema）与多步骤 steps[].model_output 解析器；
## 2. AI 契约数值安全钳位与恶意异常值（超界/NaN）防护护栏；
## 3. 本地配置文件读写隔离（user:// 临时路径保存 Key 与切换 gemini-4-hydrogen / gemini-3.5-flash-lite）；
## 4. LoadoutSelectScreen AI 契约工坊锻造 → 装备 → GreyboxArena 真实属性生效 & Boss 专属垃圾话读取；
## 5. RunResultScreen 毒舌绩效评审卡片与 SettingsPanel Gemini 引擎配置区零报错集成（支持 Vulkan 实机截图）。

const _ARENA_SCENE: PackedScene = preload("res://scenes/main/greybox_arena.tscn")
const _LOADOUT_SCENE: PackedScene = preload("res://scenes/ui/loadout_select_screen.tscn")
const _SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/settings_panel.tscn")
const _TMP_SAVE_PATH: String = "user://test_gemini_save.json"
const _TMP_GEMINI_CFG: String = "user://test_gemini_local.cfg"
const _LOG_MODULE: String = "TestGeminiDirector"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	Log.info(_LOG_MODULE, "========== 开始执行 Gemini API 毒舌总监与契约工坊验收 ==========")
	var prev_save: String = SaveManager.get_save_path()
	var prev_cfg: String = GeminiDirector.get_config_path()
	var prev_char: RunConfig.CharacterId = RunConfig.selected_character
	var prev_stage: RunConfig.StageId = RunConfig.selected_stage

	SaveManager.set_save_path(_TMP_SAVE_PATH, false)
	SaveManager.reset_save(true)
	GeminiDirector.set_config_path(_TMP_GEMINI_CFG, false)
	GeminiDirector.clear_local_api_key(true)
	RunConfig.clear_gemini_contract()

	await _run_case("Interactions_V1_Payload_And_Steps_Parser", _test_payload_and_parser)
	await _run_case("Contract_Sanitization_And_Balance_Clamps", _test_contract_clamps)
	await _run_case("Local_Config_Persistence_And_Model_Switch", _test_local_config_persistence)
	await _run_case("Forge_Modal_Contract_And_Arena_Stat_Apply", _test_forge_and_arena_apply)
	await _run_case("RunResultScreen_Gemini_Review_And_Settings_UI", _test_result_review_and_settings)

	RunConfig.clear_gemini_contract()
	RunConfig.selected_character = prev_char
	RunConfig.selected_stage = prev_stage
	_cleanup_tmp_files()
	GeminiDirector.set_config_path(prev_cfg, true)
	SaveManager.set_save_path(prev_save, true)
	TimeManager.reset()
	DamagePipeline.reset()
	Log.info(_LOG_MODULE, "========== 验证汇总: %d 通过 / %d 失败 ==========" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_case(label: String, fn: Callable) -> void:
	SaveManager.reset_save(true)
	RunConfig.clear_gemini_contract()
	RunConfig.clear_heat_affixes()
	RunConfig.selected_character = RunConfig.CharacterId.LIN_JIABAN
	RunConfig.selected_stage = RunConfig.StageId.STAGE1_CYBER_OFFICE
	TimeManager.reset()
	DamagePipeline.reset()
	VFXManager.reset()
	var t0: int = Time.get_ticks_usec()
	var err: String = String(await fn.call())
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if err.is_empty():
		_passed += 1
		Log.info(_LOG_MODULE, "[PASS] %s (%.1f ms)" % [label, elapsed_ms])
	else:
		_failed += 1
		Log.error(_LOG_MODULE, "[FAIL] %s -> %s (%.1f ms)" % [label, err, elapsed_ms])

func _cleanup_tmp_files() -> void:
	for p: String in [_TMP_SAVE_PATH, _TMP_GEMINI_CFG]:
		var abs_p: String = ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)

func _test_payload_and_parser() -> String:
	var schema: Dictionary = {
		"type": "object",
		"properties": {"grade": {"type": "string"}},
		"required": ["grade"],
	}
	var payload: Dictionary = GeminiDirector.build_interaction_payload(
		GeminiDirector.DEFAULT_MODEL,
		"你是测试评审官",
		"点评本局",
		schema,
		0.75
	)
	if String(payload.get("model", "")) != "gemini-4-hydrogen":
		return "默认模型应为 gemini-4-hydrogen，实际为: %s" % String(payload.get("model", ""))
	if bool(payload.get("store", true)) != false:
		return "隐私安全约束要求 store 应为 false"
	var rf: Dictionary = payload.get("response_format", {}) as Dictionary
	if String(rf.get("type", "")) != "text" or String(rf.get("mime_type", "")) != "application/json":
		return "Interactions API v1 response_format 必须使用 {type:'text', mime_type:'application/json', schema:...}"
	if not (rf.get("schema", null) is Dictionary):
		return "response_format 缺少 schema 字段"

	# 验证 steps[] 解析器能够跳过 thought 步骤并精确提取末尾 model_output 文本
	var mock_response: Dictionary = {
		"id": "int_mock_001",
		"status": "completed",
		"steps": [
			{
				"type": "thought",
				"signature": "sig_123",
				"summary": [{"type": "text", "text": "内部思考内容不应泄漏"}],
			},
			{
				"type": "model_output",
				"content": [
					{"type": "text", "text": "{\"grade\":\"S+\","},
					{"type": "text", "text": "\"meme_title\":\"《摸鱼天尊》\"}"},
				],
			},
		],
	}
	var extracted: String = GeminiDirector.extract_output_text(mock_response)
	if extracted.contains("内部思考") or not extracted.contains("S+") or not extracted.contains("摸鱼天尊"):
		return "steps[].model_output 文本提取异常: %s" % extracted
	return ""

func _test_contract_clamps() -> String:
	var extreme_raw: Dictionary = {
		"contract_name": "《一个超级长超级长超级长超级长超级长超级长超过限制的契约名称测试》",
		"damage_mult": 999.0,
		"cooldown_mult": 0.001,
		"move_speed_mult": -5.0,
		"max_hp_delta": -9999.0,
		"crit_bonus": 4.2,
		"pickup_radius_bonus": 8888.0,
		"gold_mult": NAN,
	}
	var clean: Dictionary = GeminiDirector.sanitize_and_clamp_contract(extreme_raw, "极端压力测试")
	if not is_equal_approx(float(clean["damage_mult"]), GeminiDirector.DAMAGE_MULT_MAX):
		return "damage_mult 未钳位至上限 %.2f (actual=%.2f)" % [GeminiDirector.DAMAGE_MULT_MAX, float(clean["damage_mult"])]
	if not is_equal_approx(float(clean["cooldown_mult"]), GeminiDirector.COOLDOWN_MULT_MIN):
		return "cooldown_mult 未钳位至下限 %.2f" % GeminiDirector.COOLDOWN_MULT_MIN
	if not is_equal_approx(float(clean["move_speed_mult"]), GeminiDirector.MOVE_SPEED_MULT_MIN):
		return "move_speed_mult 未钳位至下限 %.2f" % GeminiDirector.MOVE_SPEED_MULT_MIN
	if not is_equal_approx(float(clean["max_hp_delta"]), GeminiDirector.MAX_HP_DELTA_MIN):
		return "max_hp_delta 未钳位至下限 %.1f" % GeminiDirector.MAX_HP_DELTA_MIN
	if not is_equal_approx(float(clean["crit_bonus"]), GeminiDirector.CRIT_BONUS_MAX):
		return "crit_bonus 未钳位至上限 %.2f" % GeminiDirector.CRIT_BONUS_MAX
	if not is_equal_approx(float(clean["pickup_radius_bonus"]), GeminiDirector.PICKUP_BONUS_MAX):
		return "pickup_radius_bonus 未钳位至上限 %.1f" % GeminiDirector.PICKUP_BONUS_MAX
	if is_nan(float(clean["gold_mult"])) or not is_equal_approx(float(clean["gold_mult"]), 1.0):
		return "NaN gold_mult 未安全回退到 1.0 (actual=%s)" % str(clean["gold_mult"])
	if String(clean["contract_name"]).length() > 26:
		return "契约名称长度未截断"
	return ""

func _test_local_config_persistence() -> String:
	GeminiDirector.set_local_api_key("test_dummy_key_12345", true)
	GeminiDirector.set_model(GeminiDirector.FAST_MODEL, true)
	GeminiDirector.load_config()
	if GeminiDirector.get_local_api_key() != "test_dummy_key_12345":
		return "本地 API Key 持久化重载失败"
	if GeminiDirector.get_model() != GeminiDirector.FAST_MODEL:
		return "模型切换持久化重载失败: %s" % GeminiDirector.get_model()

	GeminiDirector.clear_local_api_key(true)
	GeminiDirector.set_model(GeminiDirector.DEFAULT_MODEL, true)
	GeminiDirector.load_config()
	if not GeminiDirector.get_local_api_key().is_empty():
		return "清除本地 API Key 未生效"
	return ""

func _test_forge_and_arena_apply() -> String:
	var loadout: LoadoutSelectScreen = _LOADOUT_SCENE.instantiate() as LoadoutSelectScreen
	add_child(loadout)
	loadout.show_loadout()
	var forge: GeminiForgeModal = loadout.get_gemini_forge_modal()
	if forge == null:
		loadout.queue_free()
		return "LoadoutSelectScreen 未挂载 GeminiForgeModal"

	forge.show_forge()
	forge.forge_from_prompt("带薪摸鱼玻璃大炮")
	await get_tree().process_frame
	var preview: Dictionary = forge.get_preview_contract()
	if preview.is_empty() or not String(preview.get("contract_name", "")).contains("玻璃大炮"):
		loadout.queue_free()
		return "契约工坊未按主题锻造出有效契约: %s" % str(preview)

	var equipped: bool = forge.equip_preview_contract()
	if not equipped or not RunConfig.has_gemini_contract():
		loadout.queue_free()
		return "装备契约未写入 RunConfig.active_gemini_contract"

	var cap_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR")
	if not cap_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await get_tree().process_frame
		var img_f: Image = get_viewport().get_texture().get_image()
		if img_f != null:
			img_f.save_png(cap_dir.path_join("preview_gemini_forge.png"))

	forge.hide_forge()
	loadout.queue_free()
	await get_tree().process_frame

	# 进入战斗场验证契约属性（玻璃大炮：伤害 +38%、血量 -30、暴击 +16%、金币 +35%）与 Boss 垃圾话
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var player: PlayerController = arena.get_node("Player") as PlayerController
	var wc: WeaponController = arena.get_node("WeaponController") as WeaponController
	var lum: LevelUpManager = arena.get_node("LevelUpManager") as LevelUpManager
	var wd: WaveDirector = arena.get_node("WaveDirector") as WaveDirector

	var hp_reduced: bool = player.max_hp < 95.0
	var dmg_boosted: bool = wc.bonus_damage_multiplier > 1.30
	var crit_boosted: bool = player.get_base_crit_chance() >= 0.24
	var gold_boosted: bool = lum.gold_gain_multiplier > 1.25
	var boss_taunt: String = String(arena.call(&"get_active_contract_boss_taunt"))
	var boss: EnemyBase = wd.force_spawn_boss()
	var boss_ok: bool = (boss != null and not boss_taunt.is_empty())

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	if not (hp_reduced and dmg_boosted and crit_boosted and gold_boosted):
		return "AI 契约属性未真实生效于局内（hp=%.1f dmg=%.2f crit=%.2f gold=%.2f）" % [
			player.max_hp, wc.bonus_damage_multiplier, player.get_base_crit_chance(), lum.gold_gain_multiplier
		]
	if not boss_ok:
		return "Boss 召唤或专属 AI 垃圾话读取失败"
	return ""

func _test_result_review_and_settings() -> String:
	# 1. 验证 SettingsPanel 的 Gemini 引擎配置区无报错构建
	var settings: SettingsPanel = _SETTINGS_SCENE.instantiate() as SettingsPanel
	add_child(settings)
	settings.show_settings()
	await get_tree().process_frame
	var has_section: bool = settings.get_node_or_null("Root/Center/Panel/VBox/GeminiSection") != null
	settings.hide_settings()
	settings.queue_free()
	await get_tree().process_frame
	if not has_section:
		return "SettingsPanel 缺少 GeminiSection 配置区"

	# 2. 验证 RunResultScreen 弹出时自动渲染 Gemini AI 毒舌绩效评审卡片
	var arena: Node2D = _ARENA_SCENE.instantiate() as Node2D
	add_child(arena)
	var rs: RunState = arena.call(&"get_run_state") as RunState
	rs.elapsed_sec = 142.0
	rs.level = 9
	rs.gold = 88
	rs.telemetry["graze_count"] = 12
	rs.telemetry["dash_count"] = 20
	rs.record_damage(&"S08_ORBITAL_PPT_BEAM", 1280.0)
	rs.record_damage(&"S10_DRAGON_DANMAKU_CARP", 840.0)
	rs.record_damage(&"S07_BLACK_HOLE_EXCEL", 560.0)
	var result_ui: RunResultScreen = arena.get_node("RunResultScreen") as RunResultScreen
	result_ui.show_result(true, rs, 186, 3, "终局决战", true, 100.0, false)
	await get_tree().process_frame

	var review_text: String = result_ui.get_ai_review_text()
	var cap_dir: String = OS.get_environment("MEATGAME_CAPTURE_DIR")
	if not cap_dir.is_empty() and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		var img_r: Image = get_viewport().get_texture().get_image()
		if img_r != null:
			img_r.save_png(cap_dir.path_join("preview_gemini_result.png"))

	result_ui.hide_result()
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	if not review_text.contains("绩效评级") or not review_text.contains("天基卫星炮") or not review_text.contains("构筑建议"):
		return "RunResultScreen 未正确展示基于单局遥测的 Gemini AI 毒舌绩效评审: %s" % review_text
	return ""

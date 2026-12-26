extends Node
## Gemini AI 毒舌总监与梗王契约工坊底层（Autoload，基于 Gemini Interactions API v1）。
##
## 能力概览：
## 1. 严格对接官方 Interactions API v1（POST https://generativelanguage.googleapis.com/v1/interactions），
##    使用当前旗舰高效模型 `gemini-4-hydrogen`（可选 `gemini-3.5-flash-lite`）与顶层 `response_format` JSON Schema 结构化输出；
## 2. 赛后《Gemini AI 毒舌绩效评审》：根据单局构筑、DPS 占比、擦弹率与致死元凶，生成带评级、梗称号与构筑建议的毒舌战报；
## 3. 出击前《AI 梗王契约工坊》：将玩家输入的任意脑洞梗词转化为数值严格钳位平衡的可玩单局契约 + 专属 Boss 登场垃圾话；
## 4. 密钥安全与离线优雅降级：优先读取环境变量 `GEMINI_API_KEY`，其次读取仅存于 `user://gemini_local.cfg` 的本地用户配置
##    （绝不写入仓库目录）；未配置密钥或无网络时自动回退至高质量本地遥测规则引擎，确保零卡死、零阻塞。

const _LOG_MODULE: String = "GeminiDirector"

## 官方 Gemini Interactions API v1 端点。
const INTERACTIONS_ENDPOINT: String = "https://generativelanguage.googleapis.com/v1/interactions"
## 当前默认模型（平衡速度与创意文案能力）。
const DEFAULT_MODEL: String = "gemini-4-hydrogen"
## 当前极速轻量模型（超低延迟）。
const FAST_MODEL: String = "gemini-3.5-flash-lite"
## 设置面板可供玩家切换的受支持模型列表。
const AVAILABLE_MODELS: Array[String] = [
	DEFAULT_MODEL,
	FAST_MODEL,
]
## 仅存于用户本地目录的私钥与模型配置文件（绝不进入 res:// 或 Git）。
const DEFAULT_CONFIG_PATH: String = "user://gemini_local.cfg"
const REQUEST_TIMEOUT_SEC: float = 18.0

## 契约属性平衡安全钳位区间（防止 AI 返回离谱或 NaN 破坏游戏平衡）。
const DAMAGE_MULT_MIN: float = 0.78
const DAMAGE_MULT_MAX: float = 1.45
const COOLDOWN_MULT_MIN: float = 0.74
const COOLDOWN_MULT_MAX: float = 1.25
const MOVE_SPEED_MULT_MIN: float = 0.85
const MOVE_SPEED_MULT_MAX: float = 1.35
const MAX_HP_DELTA_MIN: float = -35.0
const MAX_HP_DELTA_MAX: float = 50.0
const CRIT_BONUS_MIN: float = -0.05
const CRIT_BONUS_MAX: float = 0.25
const PICKUP_BONUS_MIN: float = -20.0
const PICKUP_BONUS_MAX: float = 120.0
const GOLD_MULT_MIN: float = 0.90
const GOLD_MULT_MAX: float = 1.60

signal config_changed()
signal run_review_completed(review: Dictionary, from_ai: bool, status_note: String)
signal contract_forged(contract: Dictionary, from_ai: bool, status_note: String)
signal connection_tested(ok: bool, message: String)

var _config_path: String = DEFAULT_CONFIG_PATH
var _local_api_key: String = ""
var _selected_model: String = DEFAULT_MODEL
var _review_http: HTTPRequest = null
var _forge_http: HTTPRequest = null
var _ping_http: HTTPRequest = null
var _pending_review_telemetry: Dictionary = {}
var _pending_forge_prompt: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_config()
	_review_http = _create_http_node("GeminiReviewHTTP", _on_review_http_completed)
	_forge_http = _create_http_node("GeminiForgeHTTP", _on_forge_http_completed)
	_ping_http = _create_http_node("GeminiPingHTTP", _on_ping_http_completed)

func _create_http_node(node_name: String, callback: Callable) -> HTTPRequest:
	var req: HTTPRequest = HTTPRequest.new()
	req.name = node_name
	req.timeout = REQUEST_TIMEOUT_SEC
	req.use_threads = false
	add_child(req)
	req.request_completed.connect(callback)
	return req

## 切换本地配置文件路径（供单元测试隔离使用，避免污染玩家真实配置）。
func set_config_path(path: String, reload_now: bool = true) -> void:
	if path.is_empty():
		return
	_config_path = path
	if reload_now:
		load_config()

func get_config_path() -> String:
	return _config_path

## 从本地用户目录读取已保存的 API Key 与模型偏好。
func load_config() -> void:
	_local_api_key = ""
	_selected_model = DEFAULT_MODEL
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(_config_path)
	if err != OK:
		return
	_local_api_key = String(cfg.get_value("gemini", "api_key", "")).strip_edges()
	var saved_model: String = String(cfg.get_value("gemini", "model", DEFAULT_MODEL)).strip_edges()
	if AVAILABLE_MODELS.has(saved_model):
		_selected_model = saved_model

func save_config() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("gemini", "api_key", _local_api_key)
	cfg.set_value("gemini", "model", _selected_model)
	var err: Error = cfg.save(_config_path)
	if err != OK:
		Log.warn(_LOG_MODULE, "保存 Gemini 本地配置失败 (err=%d)" % int(err))
		return false
	return true

## 解析当前生效的 API Key：环境变量 GEMINI_API_KEY 优先，其次本地配置。
func get_api_key() -> String:
	var env_key: String = OS.get_environment("GEMINI_API_KEY").strip_edges()
	if not env_key.is_empty():
		return env_key
	return _local_api_key

func get_local_api_key() -> String:
	return _local_api_key

## 返回密钥来源标识："env" | "local" | "none"。
func get_api_key_source() -> String:
	if not OS.get_environment("GEMINI_API_KEY").strip_edges().is_empty():
		return "env"
	if not _local_api_key.is_empty():
		return "local"
	return "none"

func has_api_key() -> bool:
	return not get_api_key().is_empty()

func get_status_label_text() -> String:
	match get_api_key_source():
		"env":
			return "环境变量 GEMINI_API_KEY 已就绪 · %s" % _selected_model
		"local":
			return "本地 API Key 已就绪 · %s" % _selected_model
		_:
			return "未配置 API Key（当前使用离线梗库演示）"

func set_local_api_key(key: String, save_now: bool = true) -> void:
	_local_api_key = key.strip_edges()
	if save_now:
		save_config()
	config_changed.emit()

func clear_local_api_key(save_now: bool = true) -> void:
	_local_api_key = ""
	if save_now:
		save_config()
	config_changed.emit()

func get_model() -> String:
	return _selected_model

func set_model(model_name: String, save_now: bool = true) -> void:
	var trimmed: String = model_name.strip_edges()
	if not AVAILABLE_MODELS.has(trimmed):
		trimmed = DEFAULT_MODEL
	_selected_model = trimmed
	if save_now:
		save_config()
	config_changed.emit()

## 构建符合 Gemini Interactions API v1 规范的 JSON 请求体。
static func build_interaction_payload(
	model_name: String,
	system_instruction: String,
	prompt_text: String,
	json_schema: Dictionary = {},
	temperature: float = 0.85
) -> Dictionary:
	var body: Dictionary = {
		"model": model_name if not model_name.is_empty() else DEFAULT_MODEL,
		"input": prompt_text,
		"store": false,
		"generation_config": {
			"temperature": clampf(temperature, 0.0, 2.0),
		},
	}
	if not system_instruction.is_empty():
		body["system_instruction"] = system_instruction
	if not json_schema.is_empty():
		body["response_format"] = {
			"type": "text",
			"mime_type": "application/json",
			"schema": json_schema,
		}
	return body

## 从 Interactions API v1 响应体（steps[] -> model_output -> content[]）提取最终模型文本。
static func extract_output_text(response_dict: Dictionary) -> String:
	var steps_var: Variant = response_dict.get("steps", [])
	if not (steps_var is Array):
		return ""
	var steps: Array = steps_var as Array
	var collected: Array[String] = []
	var found_trailing_output: bool = false
	# 模拟 SDK `interaction.output_text` 行为：取末尾连续的 model_output 文本块
	for idx: int in range(steps.size() - 1, -1, -1):
		var step_var: Variant = steps[idx]
		if not (step_var is Dictionary):
			continue
		var step: Dictionary = step_var as Dictionary
		var step_type: String = String(step.get("type", ""))
		if step_type == "model_output":
			found_trailing_output = true
			var content_var: Variant = step.get("content", [])
			if content_var is Array:
				var parts_in_step: Array[String] = []
				for part_var: Variant in (content_var as Array):
					if part_var is Dictionary:
						var part: Dictionary = part_var as Dictionary
						if String(part.get("type", "")) == "text":
							parts_in_step.append(String(part.get("text", "")))
				if not parts_in_step.is_empty():
					collected.push_front("".join(parts_in_step))
		elif found_trailing_output:
			break
	return "".join(collected).strip_edges()

## 对 AI 或本地生成的单局契约执行严格数值钳位与字段清洗，保障游戏绝对稳定。
static func sanitize_and_clamp_contract(raw: Dictionary, source_prompt: String = "") -> Dictionary:
	var name_str: String = String(raw.get("contract_name", "")).strip_edges()
	if name_str.is_empty():
		name_str = "《匿名紧急需求协议》"
	if name_str.length() > 26:
		name_str = name_str.substr(0, 26)

	var tagline: String = String(raw.get("tagline", "")).strip_edges()
	if tagline.is_empty():
		tagline = "高风险高回报的赛博打工人特化构筑"
	if tagline.length() > 48:
		tagline = tagline.substr(0, 48)

	var quote: String = String(raw.get("flavor_quote", "")).strip_edges()
	if quote.is_empty():
		quote = "“这需求很简单，下班前顺手改一下就好。”"
	if quote.length() > 72:
		quote = quote.substr(0, 72)

	var boss_taunt: String = String(raw.get("boss_taunt_line", "")).strip_edges()
	if boss_taunt.is_empty():
		boss_taunt = "签了这种离谱契约也敢来见我？今天你的绩效归零！"
	if boss_taunt.length() > 78:
		boss_taunt = boss_taunt.substr(0, 78)

	var dmg_m: float = _safe_clampf(raw.get("damage_mult", 1.0), DAMAGE_MULT_MIN, DAMAGE_MULT_MAX, 1.0)
	var cd_m: float = _safe_clampf(raw.get("cooldown_mult", 1.0), COOLDOWN_MULT_MIN, COOLDOWN_MULT_MAX, 1.0)
	var spd_m: float = _safe_clampf(raw.get("move_speed_mult", 1.0), MOVE_SPEED_MULT_MIN, MOVE_SPEED_MULT_MAX, 1.0)
	var hp_d: float = _safe_clampf(raw.get("max_hp_delta", 0.0), MAX_HP_DELTA_MIN, MAX_HP_DELTA_MAX, 0.0)
	var crit_b: float = _safe_clampf(raw.get("crit_bonus", 0.0), CRIT_BONUS_MIN, CRIT_BONUS_MAX, 0.0)
	var pick_b: float = _safe_clampf(raw.get("pickup_radius_bonus", 0.0), PICKUP_BONUS_MIN, PICKUP_BONUS_MAX, 0.0)
	var gold_m: float = _safe_clampf(raw.get("gold_mult", 1.0), GOLD_MULT_MIN, GOLD_MULT_MAX, 1.0)

	return {
		"contract_name": name_str,
		"tagline": tagline,
		"flavor_quote": quote,
		"boss_taunt_line": boss_taunt,
		"source_prompt": source_prompt.strip_edges(),
		"damage_mult": snappedf(dmg_m, 0.01),
		"cooldown_mult": snappedf(cd_m, 0.01),
		"move_speed_mult": snappedf(spd_m, 0.01),
		"max_hp_delta": snappedf(hp_d, 1.0),
		"crit_bonus": snappedf(crit_b, 0.01),
		"pickup_radius_bonus": snappedf(pick_b, 1.0),
		"gold_mult": snappedf(gold_m, 0.01),
	}

## 清洗并兜底赛后绩效评审结构。
static func sanitize_review(raw: Dictionary) -> Dictionary:
	var grade: String = String(raw.get("grade", "A")).strip_edges()
	if grade.is_empty() or grade.length() > 10:
		grade = "A"
	var meme_title: String = String(raw.get("meme_title", "《赛博全勤战士》")).strip_edges()
	if meme_title.is_empty():
		meme_title = "《赛博全勤战士》"
	var roast: String = String(raw.get("roast_comment", "")).strip_edges()
	if roast.is_empty():
		roast = "这波操作颇有凌晨三点盲改线上代码的风范，下次记得多利用冲刺擦弹攒奥义。"
	var advice: String = String(raw.get("build_advice", "")).strip_edges()
	if advice.is_empty():
		advice = "优先凑齐 1 把满级超进化武器搭配 S07/S08 高爆发绝技，Boss 破防效率将翻倍。"
	return {
		"grade": grade,
		"meme_title": meme_title,
		"roast_comment": roast,
		"build_advice": advice,
	}

## 触发赛后《Gemini AI 毒舌绩效评审》（无 Key 或离线时立即同步返回本地遥测锐评）。
func request_run_review(telemetry: Dictionary) -> void:
	_pending_review_telemetry = telemetry.duplicate(true)
	if not has_api_key() or DisplayServer.get_name() == "headless" or _review_http == null:
		var fb: Dictionary = build_local_fallback_review(telemetry)
		var note: String = "离线梗库锐评（在设置中填入 Gemini API Key 可解锁实时 AI 毒舌评审）"
		run_review_completed.emit(fb, false, note)
		return

	_review_http.cancel_request()
	var schema: Dictionary = _get_review_json_schema()
	var sys_inst: String = (
		"你是《次元暴走：梗王肉鸽》里的毒舌赛博甲方评审官，擅长结合互联网职场热梗与肉鸽动作游戏术语，"
		+ "用幽默犀利但不低俗的简体中文点评玩家本局战报。严格按 JSON Schema 返回。"
	)
	var prompt: String = "请根据以下本局真实遥测数据生成毒舌绩效评审：\n%s" % JSON.stringify(telemetry)
	var payload: Dictionary = build_interaction_payload(_selected_model, sys_inst, prompt, schema, 0.92)
	var err: Error = _send_interaction_request(_review_http, payload)
	if err != OK:
		var fb_err: Dictionary = build_local_fallback_review(telemetry)
		run_review_completed.emit(fb_err, false, "网络请求发起失败（已切换离线锐评）")

## 触发《AI 梗王契约工坊》：将任意脑洞梗词转化为带平衡护栏的单局契约。
func request_forge_contract(player_prompt: String) -> void:
	var clean_prompt: String = player_prompt.strip_edges()
	if clean_prompt.is_empty():
		clean_prompt = "老板凌晨两点发语音改需求"
	_pending_forge_prompt = clean_prompt

	if not has_api_key() or DisplayServer.get_name() == "headless" or _forge_http == null:
		var fb: Dictionary = build_local_fallback_contract(clean_prompt)
		var note: String = "离线演示锻造（在系统设置配置 Gemini API Key 即可解锁无限脑洞实时生成）"
		contract_forged.emit(fb, false, note)
		return

	_forge_http.cancel_request()
	var schema: Dictionary = _get_contract_json_schema()
	var sys_inst: String = (
		"你是《次元暴走：梗王肉鸽》的 AI 肉鸽词条设计师。请将玩家输入的中文/英文梗词，"
		+ "设计成一份【风险与收益并存、风味极强】的单局游玩契约，严格按 JSON Schema 输出简体中文文案与合理数值：\n"
		+ "- damage_mult: 0.78~1.45（1.0为默认）\n"
		+ "- cooldown_mult: 0.74~1.25（<1.0 表示攻速/冷却更快）\n"
		+ "- move_speed_mult: 0.85~1.35\n"
		+ "- max_hp_delta: -35~50\n"
		+ "- crit_bonus: -0.05~0.25\n"
		+ "- pickup_radius_bonus: -20~120\n"
		+ "- gold_mult: 0.90~1.60\n"
		+ "切记不要全正或全负，至少有 1 项明显优势和 1 项风味代价！"
	)
	var prompt: String = "玩家输入的梗词主题：「%s」。请锻造专属肉鸽契约与 Boss 针对该契约的登场垃圾话。" % clean_prompt
	var payload: Dictionary = build_interaction_payload(_selected_model, sys_inst, prompt, schema, 0.95)
	var err: Error = _send_interaction_request(_forge_http, payload)
	if err != OK:
		var fb_err: Dictionary = build_local_fallback_contract(clean_prompt)
		contract_forged.emit(fb_err, false, "网络连接异常，已由本地锻造炉兜底生成")

## 测试当前 API Key 与 Gemini Interactions API v1 的真实连通性。
func test_connection() -> void:
	if not has_api_key():
		connection_tested.emit(false, "请先填入 GEMINI_API_KEY 或配置环境变量")
		return
	if DisplayServer.get_name() == "headless" or _ping_http == null:
		connection_tested.emit(false, "无头测试模式跳过外部网络探测")
		return
	_ping_http.cancel_request()
	var payload: Dictionary = build_interaction_payload(
		_selected_model,
		"Reply with a single short greeting in Chinese (<=10 chars).",
		"连接测试",
		{},
		0.2
	)
	var err: Error = _send_interaction_request(_ping_http, payload)
	if err != OK:
		connection_tested.emit(false, "HTTPRequest 启动失败 (err=%d)" % int(err))

func _send_interaction_request(http: HTTPRequest, payload: Dictionary) -> Error:
	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"x-goog-api-key: %s" % get_api_key(),
	])
	var json_body: String = JSON.stringify(payload)
	return http.request(INTERACTIONS_ENDPOINT, headers, HTTPClient.METHOD_POST, json_body)

func _on_review_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		var fb: Dictionary = build_local_fallback_review(_pending_review_telemetry)
		run_review_completed.emit(fb, false, "Gemini 接口返回 HTTP %d（已切换离线锐评）" % response_code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		var fb2: Dictionary = build_local_fallback_review(_pending_review_telemetry)
		run_review_completed.emit(fb2, false, "Gemini 响应解析异常（已切换离线锐评）")
		return
	var text: String = extract_output_text(parsed as Dictionary)
	var inner: Variant = JSON.parse_string(text)
	if inner is Dictionary:
		run_review_completed.emit(sanitize_review(inner as Dictionary), true, "由 Gemini (%s) 实时生成" % _selected_model)
		return
	var fb3: Dictionary = build_local_fallback_review(_pending_review_telemetry)
	run_review_completed.emit(fb3, false, "Gemini JSON 结构校验失败（已切换离线锐评）")

func _on_forge_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		var fb: Dictionary = build_local_fallback_contract(_pending_forge_prompt)
		contract_forged.emit(fb, false, "Gemini 接口返回 HTTP %d（已切换本地锻造）" % response_code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		var fb2: Dictionary = build_local_fallback_contract(_pending_forge_prompt)
		contract_forged.emit(fb2, false, "Gemini 响应解析异常（已切换本地锻造）")
		return
	var text: String = extract_output_text(parsed as Dictionary)
	var inner: Variant = JSON.parse_string(text)
	if inner is Dictionary:
		var clean: Dictionary = sanitize_and_clamp_contract(inner as Dictionary, _pending_forge_prompt)
		contract_forged.emit(clean, true, "由 Gemini (%s) 实时锻造" % _selected_model)
		return
	var fb3: Dictionary = build_local_fallback_contract(_pending_forge_prompt)
	contract_forged.emit(fb3, false, "Gemini 契约 JSON 校验失败（已切换本地锻造）")

func _on_ping_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		connection_tested.emit(false, "网络请求失败（请检查代理或网络连接，code=%d）" % result)
		return
	if response_code < 200 or response_code >= 300:
		var err_preview: String = body.get_string_from_utf8().left(90).replace("\n", " ")
		connection_tested.emit(false, "鉴权或模型报错 HTTP %d：%s" % [response_code, err_preview])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var reply: String = extract_output_text(parsed as Dictionary) if parsed is Dictionary else ""
	if reply.is_empty():
		reply = "握手成功"
	connection_tested.emit(true, "连通成功 (%s)：「%s」" % [_selected_model, reply.left(28)])

## 高质量本地遥测锐评兜底（未配置 Key 或无网时仍能精准呼应玩家构筑与致死元凶）。
static func build_local_fallback_review(telemetry: Dictionary) -> Dictionary:
	var is_victory: bool = bool(telemetry.get("is_victory", false))
	var boss_defeated: bool = bool(telemetry.get("boss_defeated", false))
	var kills: int = int(telemetry.get("kills", 0))
	var graze: int = int(telemetry.get("graze_count", 0))
	var char_name: String = String(telemetry.get("character", "蝴蝶忍"))
	var top_weapon: String = String(telemetry.get("top_dps_source", "基础武装"))
	var fatal_cause: String = String(telemetry.get("fatal_source", ""))
	var heat_lv: int = int(telemetry.get("heat_level", 0))

	var grade: String = "B"
	if boss_defeated and heat_lv >= 2:
		grade = "S+"
	elif boss_defeated or is_victory:
		grade = "S"
	elif kills >= 120 or graze >= 8:
		grade = "A"
	elif kills < 25:
		grade = "优化警告"

	var title: String = "《准点打卡的赛博卷王》"
	if boss_defeated:
		title = "《一刀劈碎甲方的%s》" % char_name
	elif graze >= 10:
		title = "《刀尖跳舞的极限擦弹侠》"
	elif not fatal_cause.is_empty():
		title = "《惨遭%s背刺的加班人》" % fatal_cause.left(8)

	var roast: String = ""
	if boss_defeated:
		roast = "用【%s】狂砍 %d 杀直接把终局 Boss 送进回收站，连 HR 都不敢找你谈绩效！全场 %d 次极限擦弹，属于带薪摸鱼界的绝对天花板。" % [top_weapon, kills, graze]
	elif not fatal_cause.is_empty():
		roast = "【%s】打得虎虎生风，结果转身被【%s】一发带走强制下班。累计 %d 杀 / %d 次擦弹，离转正只差那么一点走位！" % [top_weapon, fatal_cause, kills, graze]
	else:
		roast = "本局【%s】扛起大旗拿下 %d 杀，擦弹 %d 次。虽然中途工位过热被迫离线，但加班精神已经写进企业文化了。" % [top_weapon, kills, graze]

	var advice: String = "建议下局优先抢【天基卫星炮】或【赛博黑洞表格】配合主武器超进化，同时多用 Space 贴弹擦弹攒满奥义清屏！"
	if graze < 3:
		advice = "本局擦弹仅 %d 次：冲刺贴近红弹可触发 0.4x 子弹时间 + 返还 CD + 下次攻击 +40%% 暴击，Boss 战收益极高！" % graze

	return {
		"grade": grade,
		"meme_title": title,
		"roast_comment": roast,
		"build_advice": advice,
	}

## 高质量本地梗词锻造炉兜底（按关键词特征匹配 + 哈希扰动，确保离线也能立即体验可玩契约）。
static func build_local_fallback_contract(prompt: String) -> Dictionary:
	var p: String = prompt.strip_edges()
	var lower: String = p.to_lower()

	if p.contains("玻璃") or p.contains("核弹") or p.contains("秒杀") or lower.contains("glass"):
		return sanitize_and_clamp_contract({
			"contract_name": "《玻璃大炮 · 一键删库》",
			"tagline": "极致火力换取纸片身板，不秒怪就被秒",
			"flavor_quote": "“只要我输出够快，生产环境就追不上我。”",
			"boss_taunt_line": "区区脆皮也敢签删库协议？我轻轻一碰你就蓝屏！",
			"damage_mult": 1.38,
			"cooldown_mult": 0.88,
			"move_speed_mult": 1.08,
			"max_hp_delta": -30.0,
			"crit_bonus": 0.16,
			"pickup_radius_bonus": 20.0,
			"gold_mult": 1.35,
		}, p)

	if p.contains("摸鱼") or p.contains("带薪") or p.contains("躺") or p.contains("拉屎"):
		return sanitize_and_clamp_contract({
			"contract_name": "《带薪摸鱼 · 磁力白嫖协议》",
			"tagline": "超大磁吸 + 高额金币，但武器节奏慵懒慢半拍",
			"flavor_quote": "“上班如上坟，摸鱼如回春，经验金币自己往兜里跑。”",
			"boss_taunt_line": "监控拍到你带薪摸鱼十分钟了！今天绩效直接扣光！",
			"damage_mult": 0.92,
			"cooldown_mult": 1.12,
			"move_speed_mult": 1.14,
			"max_hp_delta": 20.0,
			"crit_bonus": 0.04,
			"pickup_radius_bonus": 105.0,
			"gold_mult": 1.50,
		}, p)

	if p.contains("擦弹") or p.contains("闪电") or p.contains("疾风") or p.contains("跑"):
		return sanitize_and_clamp_contract({
			"contract_name": "《闪电侠 · 准点冲刺契约》",
			"tagline": "超高移速与暴击率，在弹幕缝隙里疯狂收割",
			"flavor_quote": "“只要我跑得够快，临时加班通知就永远追不上我！”",
			"boss_taunt_line": "跑这么快是想准点下班吗？尝尝全屏弹幕封锁！",
			"damage_mult": 1.08,
			"cooldown_mult": 0.86,
			"move_speed_mult": 1.28,
			"max_hp_delta": -18.0,
			"crit_bonus": 0.20,
			"pickup_radius_bonus": 35.0,
			"gold_mult": 1.25,
		}, p)

	if p.contains("功德") or p.contains("肉") or p.contains("坦") or p.contains("铁桶"):
		return sanitize_and_clamp_contract({
			"contract_name": "《功德铁桶 · 佛系抗压协议》",
			"tagline": "厚血稳健续航，硬扛需求风波不动如山",
			"flavor_quote": "“任甲方千变万化，我自敲木鱼功德加一。”",
			"boss_taunt_line": "血厚就以为能熬过今天的评审会？让你见识什么叫降本增效！",
			"damage_mult": 0.94,
			"cooldown_mult": 0.96,
			"move_speed_mult": 0.92,
			"max_hp_delta": 45.0,
			"crit_bonus": 0.0,
			"pickup_radius_bonus": 55.0,
			"gold_mult": 1.15,
		}, p)

	# 通用脑洞哈希锻造（根据玩家任意输入生成稳定差异化风味契约）
	var h: int = absi(p.hash())
	var dmg: float = 1.12 + float(h % 24) * 0.01
	var cd: float = 0.84 + float((h >> 3) % 16) * 0.01
	var hp_pen: float = -float(10 + (h >> 6) % 22)
	var spd: float = 1.04 + float((h >> 9) % 18) * 0.01
	var crit: float = 0.06 + float((h >> 12) % 14) * 0.01
	var short_theme: String = p.left(10)
	return sanitize_and_clamp_contract({
		"contract_name": "《%s · 暴走契约》" % short_theme,
		"tagline": "由主题「%s」凝炼的高压爆发流派" % short_theme,
		"flavor_quote": "“既然避不开「%s」，那就把它变成我的必杀技！”" % short_theme,
		"boss_taunt_line": "就凭「%s」这种临时拼凑的方案也想通关？给我回去重写！" % short_theme,
		"damage_mult": dmg,
		"cooldown_mult": cd,
		"move_speed_mult": spd,
		"max_hp_delta": hp_pen,
		"crit_bonus": crit,
		"pickup_radius_bonus": 30.0,
		"gold_mult": 1.30,
	}, p)

static func _get_review_json_schema() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"grade": {
				"type": "string",
				"description": "绩效评级，例如 S+、S、A、B、C 或 优化警告",
			},
			"meme_title": {
				"type": "string",
				"description": "用《》包裹的搞笑中文梗称号，14字以内",
			},
			"roast_comment": {
				"type": "string",
				"description": "2-3句犀利有趣的职场+肉鸽毒舌点评，点出具体武器/擦弹/致死原因，90字以内",
			},
			"build_advice": {
				"type": "string",
				"description": "1句具体实用的下局构筑或操作建议，45字以内",
			},
		},
		"required": ["grade", "meme_title", "roast_comment", "build_advice"],
	}

static func _get_contract_json_schema() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"contract_name": {"type": "string", "description": "带《》的中文契约名称，14字以内"},
			"tagline": {"type": "string", "description": "一句话流派特色，26字以内"},
			"flavor_quote": {"type": "string", "description": "一句带引号的中二职场梗台词，36字以内"},
			"boss_taunt_line": {"type": "string", "description": "终局 Boss 登场时针对本契约喊出的专属挑衅台词，36字以内"},
			"damage_mult": {"type": "number", "description": "伤害倍率 0.78 到 1.45"},
			"cooldown_mult": {"type": "number", "description": "冷却倍率 0.74 到 1.25（越小越快）"},
			"move_speed_mult": {"type": "number", "description": "移速倍率 0.85 到 1.35"},
			"max_hp_delta": {"type": "number", "description": "最大生命变化 -35 到 50"},
			"crit_bonus": {"type": "number", "description": "暴击率修正 -0.05 到 0.25"},
			"pickup_radius_bonus": {"type": "number", "description": "拾取半径变化 -20 到 120"},
			"gold_mult": {"type": "number", "description": "金币收益倍率 0.90 到 1.60"},
		},
		"required": [
			"contract_name",
			"tagline",
			"flavor_quote",
			"boss_taunt_line",
			"damage_mult",
			"cooldown_mult",
			"move_speed_mult",
			"max_hp_delta",
			"crit_bonus",
			"pickup_radius_bonus",
			"gold_mult",
		],
	}

static func _safe_clampf(val: Variant, min_v: float, max_v: float, default_v: float) -> float:
	if typeof(val) != TYPE_FLOAT and typeof(val) != TYPE_INT:
		return default_v
	var f: float = float(val)
	if is_nan(f) or is_inf(f):
		return default_v
	return clampf(f, min_v, max_v)

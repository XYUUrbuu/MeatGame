class_name AudioManagerNode
extends Node
## 全局音效与 BGM 播放器（支持 res://assets/audio/ 自动热加载 + 12 通道复音池 + 节流防爆音）。
##
## 已在 project.godot 注册为 Autoload `AudioManager`，自动响应 EventBus 全部打击/武器/擦弹/奥义事件。

const SFX_DIR: String = "res://assets/audio/sfx/"
const BGM_DIR: String = "res://assets/audio/bgm/"
const MAX_SFX_CHANNELS: int = 12
const DEFAULT_THROTTLE_SEC: float = 0.045

const BGM_CANDIDATES: Array[String] = [
	"bgm_battle_cyberpunk.ogg",
	"bgm_battle_synth.wav",
]
const STAGE3_BGM_CANDIDATES: Array[String] = [
	"bgm_stage3_rainforest.ogg",
	"bgm_stage3_rainforest.wav",
]
const STAGE3_NEW_YEAR_BGM_CANDIDATES: Array[String] = [
	"bgm_stage3_new_year.ogg",
	"bgm_stage3_new_year.wav",
]
const BOSS_BGM_CANDIDATES: Array[String] = [
	"bgm_boss_cyberpunk.ogg",
	"bgm_boss_battle.wav",
]
const BOSS_BGM_PITCH_SCALE: float = 1.12
const BOSS_BGM_VOLUME_BOOST_DB: float = 1.5
## 连续拾取经验球的多巴胺大调升调音阶（0.65s 连击窗口内越捡越清脆）。
const XP_COMBO_PITCH_LADDER: Array[float] = [0.94, 1.02, 1.10, 1.18, 1.28, 1.38, 1.50, 1.62]
const XP_COMBO_RESET_MSEC: int = 650

var sfx_volume_db: float = -4.0
var bgm_volume_db: float = -10.0
var bgm_volume_linear: float = 0.70
var sfx_volume_linear: float = 0.80
var muted: bool = false

var _sfx_players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _stream_cache: Dictionary = {}
var _last_play_msec: Dictionary = {}
var _boss_bgm_active: bool = false
var _using_dedicated_boss_track: bool = false
var _current_stage_id: int = 0
var _current_bgm_key: String = ""
var _slowmo_volume_offset_db: float = 0.0
var _xp_combo_step: int = 0
var _xp_last_pickup_msec: int = -99999
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i: int in range(MAX_SFX_CHANNELS):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxChannel_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	_connect_event_bus()
	if not TimeManager.audio_lowpass_changed.is_connected(_on_audio_lowpass_changed):
		TimeManager.audio_lowpass_changed.connect(_on_audio_lowpass_changed)
	if DisplayServer.get_name() != "headless":
		play_default_bgm()

func _exit_tree() -> void:
	_disconnect_event_bus()
	if TimeManager.audio_lowpass_changed.is_connected(_on_audio_lowpass_changed):
		TimeManager.audio_lowpass_changed.disconnect(_on_audio_lowpass_changed)

func play_sfx(
	sfx_id: StringName,
	pitch_jitter: float = 0.06,
	volume_offset_db: float = 0.0,
	throttle_sec: float = DEFAULT_THROTTLE_SEC
) -> bool:
	if muted or sfx_id == &"" or DisplayServer.get_name() == "headless":
		return false
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_msec.get(sfx_id, -99999))
	if throttle_sec > 0.0 and float(now_ms - prev_ms) < throttle_sec * 1000.0:
		return false
	var stream: AudioStream = _resolve_sfx_stream(sfx_id)
	if stream == null:
		return false
	var player: AudioStreamPlayer = _acquire_channel()
	if player == null:
		return false
	_last_play_msec[sfx_id] = now_ms
	player.stream = stream
	player.volume_db = sfx_volume_db + volume_offset_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()
	return true

## 播放带多巴胺升调音阶的经验球拾取音效（连捡时音高阶梯上升，断档 0.65s 后自动归位）。
func play_xp_combo_sfx(is_mega: bool = false) -> bool:
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _xp_last_pickup_msec) <= XP_COMBO_RESET_MSEC:
		_xp_combo_step = mini(_xp_combo_step + 1, XP_COMBO_PITCH_LADDER.size() - 1)
	else:
		_xp_combo_step = 0
	_xp_last_pickup_msec = now_ms
	if muted or DisplayServer.get_name() == "headless":
		return false
	var stream: AudioStream = _resolve_sfx_stream(&"sfx_level_up" if is_mega else &"sfx_xp_pickup")
	if stream == null:
		return false
	var ch: AudioStreamPlayer = _acquire_channel()
	if ch == null:
		return false
	ch.stream = stream
	ch.volume_db = sfx_volume_db + (1.0 if is_mega else -3.0)
	ch.pitch_scale = 1.12 if is_mega else XP_COMBO_PITCH_LADDER[_xp_combo_step]
	ch.play()
	return true

## 返回当前经验球连击音阶索引（供单元测试验证升调阶梯逻辑）。
func get_xp_combo_step() -> int:
	return _xp_combo_step

func play_default_bgm() -> bool:
	for filename: String in BGM_CANDIDATES:
		var stream: AudioStream = _load_audio_file(BGM_DIR + filename)
		if stream != null:
			_current_bgm_key = filename
			if DisplayServer.get_name() == "headless":
				return true
			return play_bgm(stream)
	return false

## 按关卡 ID 切换分场景战斗 BGM（兼容三关赛博春节不夜城与各常规关卡，零卡顿）。
func play_stage_bgm(stage_id: int) -> bool:
	_current_stage_id = stage_id
	if _boss_bgm_active:
		return true
	var candidates: Array[String] = []
	if stage_id == int(RunConfig.StageId.STAGE3_NEW_YEAR_CITY):
		for f: String in STAGE3_NEW_YEAR_BGM_CANDIDATES:
			candidates.append(f)
	elif stage_id == int(RunConfig.StageId.STAGE3_NAILONG_ARENA):
		for f: String in STAGE3_BGM_CANDIDATES:
			candidates.append(f)
	for f: String in BGM_CANDIDATES:
		candidates.append(f)
	for filename: String in candidates:
		var stream: AudioStream = _load_audio_file(BGM_DIR + filename)
		if stream != null:
			_current_bgm_key = filename
			if DisplayServer.get_name() == "headless":
				return true
			if _bgm_player != null and _bgm_player.stream == stream and _bgm_player.playing:
				_apply_current_bgm_params()
				return true
			return play_bgm(stream)
	return false

## 返回当前逻辑选定的 BGM 文件名（用于实机与无头单元测试校验曲目切换）。
func get_current_bgm_key() -> String:
	return _current_bgm_key

## 检查指定音效 ID 是否能在 assets/audio/sfx/ 解析出有效音频流。
func has_sfx(sfx_id: StringName) -> bool:
	return _resolve_sfx_stream(sfx_id) != null

func play_bgm(stream: AudioStream) -> bool:
	if _bgm_player == null or stream == null:
		return false
	_bgm_player.stream = stream
	_bgm_player.volume_db = -80.0 if muted else bgm_volume_db
	_bgm_player.play()
	return true

func stop_bgm() -> void:
	if _bgm_player != null:
		_bgm_player.stop()

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_apply_current_bgm_params()
	if not muted and DisplayServer.get_name() != "headless" and _bgm_player != null and _bgm_player.stream != null and not _bgm_player.playing:
		_bgm_player.play()

## 按 0.0~1.0 线性比例设置 BGM 音量并实时生效。
func set_bgm_volume(linear_0_to_1: float) -> void:
	bgm_volume_linear = clampf(linear_0_to_1, 0.0, 1.0)
	bgm_volume_db = -80.0 if bgm_volume_linear <= 0.001 else (linear_to_db(bgm_volume_linear) - 6.0)
	_apply_current_bgm_params()

## 切换 Boss 战动态 BGM 模式（存在独立 Boss 曲目时切换，否则加速当前战斗 BGM 至 1.12x 并微增能量感）。
func set_boss_bgm_mode(active: bool) -> void:
	_boss_bgm_active = active
	if _bgm_player == null or not is_instance_valid(_bgm_player):
		return
	if active:
		var boss_stream: AudioStream = null
		var boss_filename: String = ""
		for filename: String in BOSS_BGM_CANDIDATES:
			boss_stream = _load_audio_file(BGM_DIR + filename)
			if boss_stream != null:
				boss_filename = filename
				break
		if boss_stream != null:
			_current_bgm_key = boss_filename
			_using_dedicated_boss_track = true
			if DisplayServer.get_name() != "headless":
				if _bgm_player.stream != boss_stream or not _bgm_player.playing:
					_bgm_player.stream = boss_stream
					_bgm_player.play()
		else:
			_using_dedicated_boss_track = false
		_bgm_player.pitch_scale = BOSS_BGM_PITCH_SCALE
	else:
		_bgm_player.pitch_scale = 1.0
		if _using_dedicated_boss_track:
			_using_dedicated_boss_track = false
			play_stage_bgm(_current_stage_id)
	_apply_current_bgm_params()

func is_boss_bgm_active() -> bool:
	return _boss_bgm_active

func get_bgm_pitch_scale() -> float:
	if _bgm_player != null:
		return _bgm_player.pitch_scale
	return BOSS_BGM_PITCH_SCALE if _boss_bgm_active else 1.0

func _apply_current_bgm_params() -> void:
	if _bgm_player == null:
		return
	if muted:
		_bgm_player.volume_db = -80.0
	else:
		var boost: float = BOSS_BGM_VOLUME_BOOST_DB if _boss_bgm_active else 0.0
		_bgm_player.volume_db = bgm_volume_db + boost + _slowmo_volume_offset_db

func _on_audio_lowpass_changed(enabled: bool, _cutoff_hz: float, volume_offset_db: float) -> void:
	_slowmo_volume_offset_db = volume_offset_db if enabled else 0.0
	_apply_current_bgm_params()

## 按 0.0~1.0 线性比例设置 SFX 音量并实时作用于活跃通道。
func set_sfx_volume(linear_0_to_1: float) -> void:
	sfx_volume_linear = clampf(linear_0_to_1, 0.0, 1.0)
	sfx_volume_db = -80.0 if sfx_volume_linear <= 0.001 else (linear_to_db(sfx_volume_linear) - 2.0)
	for p: AudioStreamPlayer in _sfx_players:
		if p != null and p.playing:
			p.volume_db = -80.0 if muted else sfx_volume_db

## 批量应用来自 SaveManager 的音频设置。
func apply_settings(bgm_vol: float, sfx_vol: float, is_muted: bool) -> void:
	set_bgm_volume(bgm_vol)
	set_sfx_volume(sfx_vol)
	set_muted(is_muted)

func _on_bgm_finished() -> void:
	if _bgm_player != null and _bgm_player.stream != null and not muted:
		_bgm_player.play()

func _acquire_channel() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0] if not _sfx_players.is_empty() else null

func _resolve_sfx_stream(sfx_id: StringName) -> AudioStream:
	if _stream_cache.has(sfx_id):
		return _stream_cache[sfx_id] as AudioStream
	var base: String = SFX_DIR + String(sfx_id)
	for ext: String in [".wav", ".ogg", ".mp3"]:
		var loaded: AudioStream = _load_audio_file(base + ext)
		if loaded != null:
			_stream_cache[sfx_id] = loaded
			return loaded
	_stream_cache[sfx_id] = null
	return null

func _load_audio_file(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			return res as AudioStream
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	if res_path.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(abs_path)
	if res_path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(abs_path)
	return null

func _connect_event_bus() -> void:
	if not EventBus.weapon_cast.is_connected(_on_weapon_cast):
		EventBus.weapon_cast.connect(_on_weapon_cast)
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	if not EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.connect(_on_crit_triggered)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)
	if not EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.connect(_on_player_damaged)
	if not EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.connect(_on_graze_success)
	if not EventBus.weapon_evolved.is_connected(_on_weapon_evolved):
		EventBus.weapon_evolved.connect(_on_weapon_evolved)
	if not EventBus.ultimate_cast.is_connected(_on_ultimate_cast):
		EventBus.ultimate_cast.connect(_on_ultimate_cast)

func _disconnect_event_bus() -> void:
	if EventBus.weapon_cast.is_connected(_on_weapon_cast):
		EventBus.weapon_cast.disconnect(_on_weapon_cast)
	if EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.disconnect(_on_enemy_hit)
	if EventBus.crit_triggered.is_connected(_on_crit_triggered):
		EventBus.crit_triggered.disconnect(_on_crit_triggered)
	if EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.disconnect(_on_enemy_killed)
	if EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.disconnect(_on_player_damaged)
	if EventBus.graze_success.is_connected(_on_graze_success):
		EventBus.graze_success.disconnect(_on_graze_success)
	if EventBus.weapon_evolved.is_connected(_on_weapon_evolved):
		EventBus.weapon_evolved.disconnect(_on_weapon_evolved)
	if EventBus.ultimate_cast.is_connected(_on_ultimate_cast):
		EventBus.ultimate_cast.disconnect(_on_ultimate_cast)

func _on_weapon_cast(weapon_id: StringName, _origin: Vector2, _direction: Vector2) -> void:
	match weapon_id:
		&"W01", &"W01_EVO":
			play_sfx(&"sfx_wpn_katana", 0.08, -2.0, 0.06)
		&"W02":
			play_sfx(&"sfx_wpn_keycap", 0.12, -5.0, 0.05)
		&"W02_EVO":
			play_sfx(&"sfx_wpn_keycap", 0.18, -3.5, 0.035)
		&"S24_DAYUN_TRUCK":
			play_sfx(&"sfx_wpn_truck", 0.05, 0.0, 0.15)
		&"S25_READ_NO_REPLY":
			if not play_sfx(&"sfx_wpn_ding", 0.06, -1.5, 0.06):
				play_sfx(&"sfx_wpn_keycap", 0.08, -2.0, 0.06)

func _on_enemy_hit(_enemy: Node2D, _ctx: AttackContext, _final_damage: float, is_crit: bool) -> void:
	if not is_crit:
		play_sfx(&"sfx_hit_normal", 0.10, -4.0, 0.045)

func _on_crit_triggered(_target: Node2D, _ctx: AttackContext, is_super_crit: bool) -> void:
	if is_super_crit:
		play_sfx(&"sfx_hit_super_crit", 0.05, 1.5, 0.07)
	else:
		play_sfx(&"sfx_hit_crit", 0.08, 0.0, 0.055)

func _on_enemy_killed(_enemy: Node2D, _ctx: AttackContext, _world_pos: Vector2) -> void:
	play_sfx(&"sfx_enemy_kill", 0.12, -3.5, 0.055)

func _on_player_damaged(_amount: float, _remaining_hp: float, _source_id: StringName) -> void:
	play_sfx(&"sfx_player_hurt", 0.04, 1.0, 0.10)

func _on_graze_success(_hazard_id: int, _is_boss: bool, _energy_gained: float, _world_pos: Vector2) -> void:
	play_sfx(&"sfx_graze", 0.06, 0.5, 0.06)

func _on_weapon_evolved(_old_weapon_id: StringName, _new_weapon_id: StringName) -> void:
	play_sfx(&"sfx_weapon_evolve", 0.0, 2.0, 0.15)

func _on_ultimate_cast(_character_id: StringName) -> void:
	play_sfx(&"sfx_ult_cutin", 0.0, 2.5, 0.25)

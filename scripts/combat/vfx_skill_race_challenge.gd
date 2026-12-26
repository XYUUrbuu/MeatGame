class_name SkillRaceChallengeEntity
extends Node2D
## 《你跑不过你信吗》（S23_CANT_OUTRUN_ME）极速竞速挑战实体：
## - 选完技能立即在主角身旁召唤采用新素材2透明抠图（vfx_s23_race_rival.png）的极速对手，并在地图随机位置生成终点；
## - 0.90s 发令倒计时后双方同时冲向终点（对手不会伤害主角亦不受武器秒杀，确保竞速公平完整）；
## - 主角率先冲线：永久移速 +10%（add_permanent_speed_ratio(+0.10)）；
## - 对手率先冲线：持续 10 秒的短暂喘气减速 -15%（apply_brief_slow(0.85, 10.0)，避免一次失误永久毁档）。

const SOURCE_ID: StringName = &"S23_CANT_OUTRUN_ME"
const RIVAL_CUTOUT_PATH: String = "res://assets/art/vfx_s23_race_rival.png"
const SPEED_WIN_DELTA_RATIO: float = 0.10
const SPEED_LOSE_DELTA_RATIO: float = -0.15
const SPEED_LOSE_TEMP_SLOW_MULT: float = 0.85
const SPEED_LOSE_TEMP_SLOW_SEC: float = 10.0
const COUNTDOWN_SEC: float = 0.90
const FINISH_RADIUS_PX: float = 68.0
const RIVAL_DISPLAY_SIZE_PX: float = 96.0
const RACE_MIN_DIST_PX: float = 640.0
const RACE_MAX_DIST_PX: float = 920.0
const SETTLE_HOLD_SEC: float = 2.40
const SETTLE_SOLID_SEC: float = 1.65
const MAX_RACE_DURATION_SEC: float = 35.0
const ECHO_MAX_COUNT: int = 5

static var _cached_rival_tex: Texture2D = null

signal race_started(finish_pos: Vector2, rival_start_pos: Vector2)
signal race_finished(player_won: bool, speed_delta_ratio: float)

var _player: PlayerController = null
var _arena_half_px: float = 1400.0
var _rival_tex: Texture2D = null
var _rival_pos: Vector2 = Vector2.ZERO
var _rival_start_pos: Vector2 = Vector2.ZERO
var _finish_pos: Vector2 = Vector2.ZERO
var _rival_speed: float = 250.0
var _rival_dir: Vector2 = Vector2.RIGHT
var _countdown_left: float = COUNTDOWN_SEC
var _race_elapsed: float = 0.0
var _phase: float = 0.0
var _settled: bool = false
var _player_won: bool = false
var _settle_timer: float = 0.0
var _afterimages: Array[Vector2] = []
var _afterimage_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## 加载并缓存新素材2（极速竞速对手）透明底抠图贴图。
static func get_rival_cutout_texture() -> Texture2D:
	if _cached_rival_tex != null:
		return _cached_rival_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(RIVAL_CUTOUT_PATH)
	if prewarmed != null:
		_cached_rival_tex = prewarmed
		return _cached_rival_tex
	_cached_rival_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_rival_tex

## 清空静态贴图缓存（供资源热更新或测试重置使用）。
static func clear_texture_cache() -> void:
	_cached_rival_tex = null

func configure(
	p_player: PlayerController,
	p_arena_half_px: float = 1400.0,
	p_finish_override: Vector2 = Vector2.ZERO,
	p_use_finish_override: bool = false
) -> void:
	_rng.randomize()
	_player = p_player
	_arena_half_px = maxf(p_arena_half_px, 420.0)
	_rival_tex = get_rival_cutout_texture()
	global_position = Vector2.ZERO
	z_index = 66

	var start_origin: Vector2 = p_player.global_position if (p_player != null and is_instance_valid(p_player)) else Vector2.ZERO
	if p_use_finish_override:
		_finish_pos = _clamp_inside_arena(p_finish_override)
	else:
		_finish_pos = _pick_random_finish_pos(start_origin)

	# 让对手站在主角侧方垂直偏移处，确保双方距离终点完全相等（公平起跑）
	var to_finish: Vector2 = _finish_pos - start_origin
	var forward: Vector2 = to_finish.normalized() if to_finish.length_squared() > 1.0 else Vector2.RIGHT
	var side_perp: Vector2 = Vector2(-forward.y, forward.x)
	_rival_start_pos = _clamp_inside_arena(start_origin + side_perp * 66.0)
	_rival_pos = _rival_start_pos
	_rival_dir = (_finish_pos - _rival_pos).normalized() if _finish_pos.distance_squared_to(_rival_pos) > 1.0 else Vector2.RIGHT

	var player_spd: float = p_player.get_effective_move_speed() if (p_player != null and is_instance_valid(p_player)) else 260.0
	# 对手移速设为主角当前移速的 95%：认真跑+冲刺能稳赢，分心犹豫必被反超
	_rival_speed = clampf(player_spd * 0.95, 220.0, 420.0)
	_countdown_left = COUNTDOWN_SEC
	_race_elapsed = 0.0
	_phase = 0.0
	_settled = false
	_player_won = false
	_settle_timer = 0.0
	_afterimages.clear()
	_afterimage_timer = 0.0

func _ready() -> void:
	if _rival_tex == null:
		_rival_tex = get_rival_cutout_texture()
	if is_inside_tree():
		var origin: Vector2 = _player.global_position if (_player != null and is_instance_valid(_player)) else _rival_pos
		VFXManager.spawn_comic_pop(origin + Vector2(0.0, -78.0), "你跑不过我你信吗! 终点见!", Color(0.32, 1.95, 2.35, 1.0), 30)
		VFXManager.spawn_aura_pulse(_rival_pos, 118.0, Color(0.28, 1.85, 2.40, 0.96), Color(1.0, 0.92, 0.28, 0.90), 0.40)
		VFXManager.spawn_aura_pulse(_finish_pos, 145.0, Color(1.0, 0.90, 0.24, 0.96), Color(0.28, 0.96, 1.0, 0.92), 0.55)
		AudioManager.play_sfx(&"sfx_level_up", 0.06, 0.4, 0.04)
	race_started.emit(_finish_pos, _rival_start_pos)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_race(dt)

## 按战斗逻辑时间推进竞速挑战（实机与单元测试共用）；结算完成当帧或已结算时返回 true。
func step_race(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return _settled
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		queue_free()
		return true

	_phase += dt * 7.0

	if _settled:
		_settle_timer += dt
		queue_redraw()
		if _settle_timer >= SETTLE_HOLD_SEC:
			queue_free()
		return true

	# 检查主角是否已抵达终点（即便在倒计时内被极速冲刺/测试直达也立即判胜）
	var player_dist: float = _player.global_position.distance_to(_finish_pos)
	if player_dist <= FINISH_RADIUS_PX:
		_settle_race(true)
		return true

	if _countdown_left > 0.0:
		var prev_cd: float = _countdown_left
		_countdown_left = maxf(_countdown_left - dt, 0.0)
		if prev_cd > 0.0 and _countdown_left <= 0.0 and is_inside_tree():
			VFXManager.spawn_comic_pop(_rival_pos + Vector2(0.0, -72.0), "⚡ 开跑!", Color(0.32, 2.25, 2.55, 1.0), 30)
			AudioManager.play_sfx(&"sfx_dash", 0.06, 0.2, 0.04)
		queue_redraw()
		return false

	_race_elapsed += dt

	# 推进竞速对手向终点高速冲刺
	var to_finish: Vector2 = _finish_pos - _rival_pos
	var rival_dist_before: float = to_finish.length()
	var step_move: float = _rival_speed * dt
	if rival_dist_before > 1.0:
		_rival_dir = to_finish / rival_dist_before
	if rival_dist_before <= step_move + FINISH_RADIUS_PX * 0.55:
		_rival_pos = _finish_pos
	else:
		_rival_pos += _rival_dir * step_move

	# 记录电光残影队列
	_afterimage_timer += dt
	if _afterimage_timer >= 0.045:
		_afterimage_timer = 0.0
		_afterimages.push_front(_rival_pos)
		if _afterimages.size() > ECHO_MAX_COUNT:
			_afterimages.resize(ECHO_MAX_COUNT)

	var rival_dist_after: float = _rival_pos.distance_to(_finish_pos)
	if player_dist <= FINISH_RADIUS_PX:
		_settle_race(true)
		return true
	if rival_dist_after <= FINISH_RADIUS_PX or _race_elapsed >= MAX_RACE_DURATION_SEC:
		_settle_race(false)
		return true

	queue_redraw()
	return false

func _settle_race(player_won: bool) -> void:
	if _settled:
		return
	_settled = true
	_player_won = player_won
	_settle_timer = 0.0

	var delta_ratio: float = SPEED_WIN_DELTA_RATIO if player_won else SPEED_LOSE_DELTA_RATIO
	if _player != null and is_instance_valid(_player):
		if player_won:
			_player.add_permanent_speed_ratio(SPEED_WIN_DELTA_RATIO)
		else:
			_player.apply_brief_slow(SPEED_LOSE_TEMP_SLOW_MULT, SPEED_LOSE_TEMP_SLOW_SEC)

	if is_inside_tree():
		if player_won:
			VFXManager.spawn_aura_pulse(_finish_pos, 220.0, Color(0.28, 1.0, 0.72, 0.98), Color(1.0, 0.90, 0.26, 0.96), 0.55)
			VFXManager.spawn_hit_spark(_finish_pos, Color(1.85, 2.15, 0.45, 1.0), 1.8)
			VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -86.0), "🏆 跑赢了! 永久移速 +10%!", Color(0.32, 1.0, 0.68, 1.0), 34)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)
		else:
			VFXManager.spawn_aura_pulse(_finish_pos, 210.0, Color(0.30, 0.85, 2.35, 0.96), Color(1.0, 0.52, 0.32, 0.94), 0.52)
			VFXManager.spawn_hit_spark(_rival_pos, Color(0.42, 1.85, 2.40, 1.0), 1.6)
			VFXManager.spawn_comic_pop(_player.global_position + Vector2(0.0, -86.0), "😮‍💨 跑岔气了! 喘气减速 10s (-15%)", Color(1.0, 0.64, 0.34, 1.0), 32)
			VFXManager.add_camera_trauma(0.18)
			AudioManager.play_sfx(&"sfx_hit_crit", 0.05, 0.6, 0.04)

	queue_redraw()
	race_finished.emit(player_won, delta_ratio)

func get_finish_position() -> Vector2:
	return _finish_pos

func get_rival_position() -> Vector2:
	return _rival_pos

func get_rival_texture() -> Texture2D:
	return _rival_tex

func get_rival_speed() -> float:
	return _rival_speed

func is_settled() -> bool:
	return _settled

func did_player_win() -> bool:
	return _player_won

func get_hud_status_text() -> String:
	if _settled:
		return "🏆 竞速胜利！永久移速 +10%" if _player_won else "😮‍💨 竞速落败！喘气减速 10s (-15%)"
	if _player == null or not is_instance_valid(_player):
		return ""
	var p_dist: int = int(roundf(_player.global_position.distance_to(_finish_pos)))
	var r_dist: int = int(roundf(_rival_pos.distance_to(_finish_pos)))
	if _countdown_left > 0.0:
		return "🏁 你跑不过你信吗 · 即将开跑 %.1fs | 终点距离 %dm" % [_countdown_left, p_dist]
	var state_tag: String = "领先!" if p_dist <= r_dist else "落后!"
	return "🏁 极速竞速(%s) · 你 %dm vs 对手 %dm（赢永久+10%%/输喘气10s）" % [state_tag, p_dist, r_dist]

func _clamp_inside_arena(pos: Vector2) -> Vector2:
	var limit: float = maxf(_arena_half_px - 200.0, 220.0)
	return Vector2(clampf(pos.x, -limit, limit), clampf(pos.y, -limit, limit))

func _pick_random_finish_pos(origin: Vector2) -> Vector2:
	var limit: float = maxf(_arena_half_px - 200.0, 220.0)
	var best_pos: Vector2 = origin + Vector2(RACE_MIN_DIST_PX, 0.0)
	var best_dist: float = 0.0
	for _attempt: int in range(28):
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(RACE_MIN_DIST_PX, RACE_MAX_DIST_PX)
		var cand: Vector2 = _clamp_inside_arena(origin + Vector2.from_angle(ang) * dist)
		if StageWallObstacle.is_point_blocked_by_wall(cand, FINISH_RADIUS_PX + 16.0):
			continue
		var real_d: float = cand.distance_to(origin)
		if real_d >= RACE_MIN_DIST_PX * 0.88:
			return cand
		if real_d > best_dist:
			best_dist = real_d
			best_pos = cand
	# 贴角兜底：向场地反方向奔跑并确保终点不落在不可通行墙体内
	var fallback_dir: Vector2 = (-origin).normalized() if origin.length_squared() > 16.0 else Vector2.RIGHT
	var fb: Vector2 = _clamp_inside_arena(origin + fallback_dir * RACE_MIN_DIST_PX)
	var chosen: Vector2 = fb if fb.distance_to(origin) >= best_dist else best_pos
	return StageWallObstacle.find_safe_open_position(chosen, FINISH_RADIUS_PX + 16.0, origin, limit)

func _draw() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var fade: float = 1.0 if (not _settled or _settle_timer <= SETTLE_SOLID_SEC) else clampf(1.0 - (_settle_timer - SETTLE_SOLID_SEC) / maxf(SETTLE_HOLD_SEC - SETTLE_SOLID_SEC, 0.01), 0.0, 1.0)
	if fade <= 0.01:
		return
	var pulse: float = 0.55 + 0.45 * sin(_phase * 1.4)
	var font: Font = ThemeDB.fallback_font

	# 1. 终点冲天霓虹信标光柱 + 棋盘格终点大门 + 地面到达圈
	var fpos: Vector2 = _finish_pos
	var beam: PackedVector2Array = PackedVector2Array([
		fpos + Vector2(-34.0, 10.0),
		fpos + Vector2(34.0, 10.0),
		fpos + Vector2(62.0, -340.0),
		fpos + Vector2(-62.0, -340.0),
	])
	draw_colored_polygon(beam, Color(0.24, 0.94, 1.0, (0.16 + 0.10 * pulse) * fade))
	draw_circle(fpos, FINISH_RADIUS_PX, Color(1.0, 0.90, 0.24, (0.14 + 0.08 * pulse) * fade))
	draw_arc(fpos, FINISH_RADIUS_PX, 0.0, TAU, 48, Color(1.0, 0.90, 0.24, 0.96 * fade), 4.4, true)
	draw_arc(fpos, FINISH_RADIUS_PX * (0.76 + 0.08 * pulse), 0.0, TAU, 36, Color(0.26, 0.96, 1.0, 0.92 * fade), 2.8, true)

	# 终点黑白棋盘格门梁（双立柱 + 棋盘格横幅）
	draw_line(fpos + Vector2(-56.0, 12.0), fpos + Vector2(-56.0, -96.0), Color(0.95, 0.98, 1.0, 0.95 * fade), 5.0)
	draw_line(fpos + Vector2(56.0, 12.0), fpos + Vector2(56.0, -96.0), Color(0.95, 0.98, 1.0, 0.95 * fade), 5.0)
	var cell_w: float = 14.0
	var cell_h: float = 11.0
	for row_i: int in range(2):
		for col_i: int in range(8):
			var is_white: bool = ((row_i + col_i) & 1) == 0
			var c_col: Color = Color(1.0, 1.0, 1.0, 0.98 * fade) if is_white else Color(0.06, 0.05, 0.10, 0.98 * fade)
			draw_rect(
				Rect2(fpos + Vector2(-56.0 + float(col_i) * cell_w, -98.0 + float(row_i) * cell_h), Vector2(cell_w, cell_h)),
				c_col,
				true
			)
	draw_rect(Rect2(fpos + Vector2(-56.0, -98.0), Vector2(112.0, 22.0)), Color(1.0, 0.88, 0.24, 0.96 * fade), false, 2.2)
	draw_string(font, fpos + Vector2(-72.0, -108.0), "🏁 终点 FINISH", HORIZONTAL_ALIGNMENT_CENTER, 144.0, 18, Color(1.0, 0.96, 0.42, fade))

	# 2. 虚线赛道指引线（从对手位置指向终点）
	var seg_vec: Vector2 = fpos - _rival_pos
	var seg_len: float = seg_vec.length()
	if seg_len > 24.0:
		var seg_dir: Vector2 = seg_vec / seg_len
		var dash_step: float = 36.0
		var offset_d: float = fmod(_phase * 22.0, dash_step)
		var d_cur: float = offset_d
		while d_cur < seg_len - 20.0:
			var p0: Vector2 = _rival_pos + seg_dir * d_cur
			var p1: Vector2 = _rival_pos + seg_dir * minf(d_cur + 16.0, seg_len)
			draw_line(p0, p1, Color(0.28, 0.92, 1.0, 0.34 * fade), 3.0, true)
			d_cur += dash_step

	# 3. 竞速对手（新素材2 透明抠图 + 电光蓝残影 + 疾驰闪电环）
	var rpos: Vector2 = _rival_pos
	var bounce_y: float = -absf(sin(_phase * 2.2)) * 9.0 if (_countdown_left <= 0.0 and not _settled) else sin(_phase) * 2.5
	var lean_rot: float = clampf(_rival_dir.x * 0.14, -0.16, 0.16) if (_countdown_left <= 0.0 and not _settled) else 0.0
	var flip_x: float = -1.0 if _rival_dir.x < -0.15 else 1.0

	# 电光残影队列
	if _rival_tex != null:
		for ei: int in range(_afterimages.size()):
			var ef: float = 1.0 - float(ei + 1) / float(ECHO_MAX_COUNT + 1)
			var epos: Vector2 = _afterimages[ei] + Vector2(0.0, -34.0)
			var esz: float = RIVAL_DISPLAY_SIZE_PX * (0.86 + 0.10 * ef)
			draw_set_transform(epos, lean_rot * 0.6, Vector2(flip_x, 1.0))
			draw_texture_rect(
				_rival_tex,
				Rect2(-esz * 0.5, -esz * 0.5, esz, esz),
				false,
				Color(0.28, 1.55, 2.30, 0.32 * ef * fade)
			)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 对手脚下电光脉冲环
	draw_set_transform(rpos + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, 38.0, Color(0.22, 0.86, 1.0, 0.24 * fade))
	draw_arc(Vector2.ZERO, 40.0 + 4.0 * pulse, 0.0, TAU, 32, Color(0.32, 1.90, 2.40, 0.96 * fade), 3.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 对手抠图本体
	var body_center: Vector2 = rpos + Vector2(0.0, -34.0 + bounce_y)
	draw_set_transform(body_center, lean_rot, Vector2(flip_x, 1.0))
	if _rival_tex != null:
		var rect: Rect2 = Rect2(-RIVAL_DISPLAY_SIZE_PX * 0.5, -RIVAL_DISPLAY_SIZE_PX * 0.5, RIVAL_DISPLAY_SIZE_PX, RIVAL_DISPLAY_SIZE_PX)
		var glow_sz: float = RIVAL_DISPLAY_SIZE_PX * 1.07
		draw_texture_rect(
			_rival_tex,
			Rect2(-glow_sz * 0.5, -glow_sz * 0.5, glow_sz, glow_sz),
			false,
			Color(0.30, 1.75, 2.40, 0.45 * fade)
		)
		draw_texture_rect(_rival_tex, rect, false, Color(1.05, 1.06, 1.08, fade))
	else:
		draw_circle(Vector2.ZERO, 28.0, Color(0.24, 0.88, 1.0, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var r_dist_int: int = int(roundf(rpos.distance_to(fpos)))
	var rival_tag: String = "⚡ 开跑 %.1fs" % _countdown_left if _countdown_left > 0.0 else "⚡ 极速对手 · 距终点 %dm" % r_dist_int
	draw_string(font, rpos + Vector2(-95.0, -92.0), rival_tag, HORIZONTAL_ALIGNMENT_CENTER, 190.0, 16, Color(0.45, 0.96, 1.0, fade))

	# 4. 主角脚边高显眼终点指引箭头（未结算且距终点 > 110px 时显示）
	if not _settled:
		var p_to_f: Vector2 = fpos - _player.global_position
		var p_dist: float = p_to_f.length()
		if p_dist > 110.0:
			var pdir: Vector2 = p_to_f / p_dist
			var orbit_r: float = 96.0 + 10.0 * pulse
			var tip: Vector2 = _player.global_position + pdir * (orbit_r + 20.0)
			var base_pt: Vector2 = _player.global_position + pdir * (orbit_r - 6.0)
			var perp_v: Vector2 = Vector2(-pdir.y, pdir.x) * 14.0
			var arrow_col: Color = Color(0.28, 1.0, 0.72, 0.98 * fade) if p_dist <= rpos.distance_to(fpos) else Color(1.0, 0.86, 0.22, 0.98 * fade)
			draw_colored_polygon(PackedVector2Array([tip, base_pt + perp_v, base_pt - perp_v]), arrow_col)
			draw_polyline(PackedVector2Array([tip, base_pt + perp_v, base_pt - perp_v, tip]), Color(0.04, 0.02, 0.08, 0.95 * fade), 2.6, true)
			var lead_txt: String = "领先" if p_dist <= rpos.distance_to(fpos) else "落后"
			draw_string(
				font,
				_player.global_position + pdir * (orbit_r + 36.0) + Vector2(-68.0, 5.0),
				"🏁 终点 %dm (%s)" % [int(roundf(p_dist)), lead_txt],
				HORIZONTAL_ALIGNMENT_CENTER,
				136.0,
				15,
				arrow_col
			)

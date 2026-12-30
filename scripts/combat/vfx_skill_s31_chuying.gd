class_name SkillChuyingGoEntity
extends Node2D
## 《老叟戏顽童》（S31_CHUYING_GO）褚赢水墨赛博棋局聚拢劫杀绝技实体：
## - 在密集敌群脚下展开 19×19 水墨青金棋盘，褚赢魔性比嘘抠图悬浮天元上方；
## - 0.34s 黑白棋子落盘锁阵：将非 Boss 敌群向天元温和聚拢，造成高额劫杀爆发伤害 + 3.0s +18% 易伤 + 失衡削减；
## - Lv.3 起 0.78s 触发黑白二连劫杀（+38% 追加伤害）；Lv.5 棋局扩大 22% 并附加 1.6s 缓速定身。

const SOURCE_ID: StringName = &"S31_CHUYING_GO"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s31_chuying.png"
const SNAP_TIME_SEC: float = 0.34
const FOLLOWUP_TIME_SEC: float = 0.78
const FADE_START_SEC: float = 1.45
const TOTAL_DURATION_SEC: float = 1.95
const VULN_MULT: float = 1.18
const VULN_DURATION_SEC: float = 3.0
const STAGGER_DAMAGE: float = 26.0
const FOLLOWUP_RATIO: float = 0.34

static var _cached_vfx_tex: Texture2D = null

static func get_chuying_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_vfx_tex

signal snapped(hit_count: int, is_followup: bool)
signal completed(total_hits: int)

var skill_level: int = 1
var burst_damage: float = 52.0
var board_radius_px: float = 195.0
var crit_chance: float = 0.14

var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _primary_snapped: bool = false
var _followup_snapped: bool = false
var _finished: bool = false
var _total_hits: int = 0
var _stone_offsets: Array[Vector2] = []

func configure(
	p_center: Vector2,
	p_level: int,
	p_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.14
) -> void:
	global_position = p_center
	skill_level = clampi(p_level, 1, 5)
	burst_damage = maxf(p_damage, 20.0)
	board_radius_px = maxf(p_radius, 150.0) * (1.22 if skill_level >= 5 else 1.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 64
	_vfx_tex = get_chuying_vfx_texture()
	_init_stones()

func _init_stones() -> void:
	_stone_offsets.clear()
	# 将 12 枚黑白围棋子精准对齐 8×8 棋盘交叉星位，落子观感更具真实国风围棋韵味！
	var half: float = board_radius_px * 0.84
	var cell: float = (half * 2.0) / 8.0
	var grid_coords: Array[Vector2i] = [
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1),
		Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0),
		Vector2i(-3, -2), Vector2i(3, -2), Vector2i(3, 2), Vector2i(-3, 2),
	]
	for gc: Vector2i in grid_coords:
		_stone_offsets.append(Vector2(float(gc.x) * cell, float(gc.y) * cell))

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_chuying_vfx_texture()
	if _stone_offsets.is_empty():
		_init_stones()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -182.0), "老叟戏顽童!", Color(1.0, 0.88, 0.42, 1.0), 30)
		AudioManager.play_sfx(&"sfx_wpn_ding", 0.06, 0.0, 0.05)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_go_board(dt)

func step_go_board(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	if not _primary_snapped and _elapsed >= SNAP_TIME_SEC:
		_execute_snap(false)
	if skill_level >= 3 and _primary_snapped and not _followup_snapped and _elapsed >= FOLLOWUP_TIME_SEC:
		_execute_snap(true)
	if _elapsed >= TOTAL_DURATION_SEC:
		_finished = true
		completed.emit(_total_hits)
		queue_free()
		return true
	queue_redraw()
	return false

func has_snapped() -> bool:
	return _primary_snapped

func has_followup_snapped() -> bool:
	return _followup_snapped

func get_total_hits() -> int:
	return _total_hits

func _execute_snap(is_followup: bool) -> void:
	if is_followup:
		_followup_snapped = true
	else:
		_primary_snapped = true
	var hits: int = 0
	if is_inside_tree():
		var dmg: float = burst_damage * (FOLLOWUP_RATIO if is_followup else 1.0)
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, board_radius_px + 42.0):
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			if global_position.distance_to(eb.global_position) > board_radius_px + eb.get_hit_radius_px():
				continue
			if not is_followup and not eb.is_boss_enemy:
				var offset_v: Vector2 = eb.global_position - global_position
				var pulled: Vector2 = global_position + offset_v * 0.48
				eb.global_position = eb.global_position.lerp(pulled, 0.72)
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				hits += 1
				eb.apply_vulnerability(VULN_MULT, VULN_DURATION_SEC)
				if skill_level >= 5:
					eb.apply_frost_slow(0.45, 1.6)
				if eb.stagger_enabled:
					eb.add_stagger_damage(STAGGER_DAMAGE * (0.5 if is_followup else 1.0))
		VFXManager.spawn_aura_pulse(
			global_position,
			board_radius_px,
			Color(0.42, 1.54, 1.58, 0.86),
			Color(1.66, 1.42, 0.46, 0.84),
			0.32
		)
		AudioManager.play_sfx(&"sfx_skill_stamp_erase", 0.05, -0.5, 0.06)
	_total_hits += hits
	snapped.emit(hits, is_followup)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_in: float = clampf(_elapsed / 0.18, 0.0, 1.0)
	var fade_out: float = 1.0 if _elapsed < FADE_START_SEC else clampf(1.0 - (_elapsed - FADE_START_SEC) / (TOTAL_DURATION_SEC - FADE_START_SEC), 0.0, 1.0)
	var a: float = minf(fade_in, fade_out) * op
	if a <= 0.01:
		return

	# 1. 水墨玉金棋盘底韵（深墨半透底板 + 暖金淡青细纵横线 + 四角古风雕花折角，彻底告别僵硬亮青线框！）
	var half: float = board_radius_px * 0.84
	var board_rect: Rect2 = Rect2(-half, -half, half * 2.0, half * 2.0)
	draw_rect(board_rect, Color(0.07, 0.08, 0.12, 0.44 * a), true)
	draw_rect(board_rect, Color(0.76, 0.64, 0.34, 0.42 * a), false, 2.0)
	var lines: int = 8
	var step: float = (half * 2.0) / float(lines)
	for idx: int in range(1, lines):
		var off: float = -half + float(idx) * step
		draw_line(Vector2(off, -half), Vector2(off, half), Color(0.46, 0.88, 0.92, 0.24 * a), 1.2)
		draw_line(Vector2(-half, off), Vector2(half, off), Color(0.46, 0.88, 0.92, 0.24 * a), 1.2)
	# 四角玉金折角压边
	var b_len: float = 34.0
	var b_col: Color = Color(1.58, 1.36, 0.56, 0.84 * a)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cp: Vector2 = Vector2(sx * (half + 3.0), sy * (half + 3.0))
			draw_line(cp, cp + Vector2(-sx * b_len, 0.0), b_col, 3.2, true)
			draw_line(cp, cp + Vector2(0.0, -sy * b_len), b_col, 3.2, true)
	# 9 处棋盘星位与天元金点
	for sx_i: int in [-2, 0, 2]:
		for sy_i: int in [-2, 0, 2]:
			var sp_dot: Vector2 = Vector2(float(sx_i) * step, float(sy_i) * step)
			var is_center: bool = sx_i == 0 and sy_i == 0
			draw_circle(sp_dot, 5.2 if is_center else 3.2, Color(1.66, 1.42, 0.50, (0.90 if is_center else 0.56) * a))

	# 2. 聚拢蓄势旋转水墨黑白太极气涡（0.00–0.34s 向天元聚拢收束！）
	var swirl_rot: float = _elapsed * 3.2
	var pull_r: float = board_radius_px * (lerpf(0.95, 0.42, clampf(_elapsed / SNAP_TIME_SEC, 0.0, 1.0)) if not _primary_snapped else 0.72)
	draw_arc(Vector2.ZERO, pull_r, swirl_rot, swirl_rot + PI * 0.82, 24, Color(0.96, 0.98, 1.0, 0.58 * a), 3.4, true)
	draw_arc(Vector2.ZERO, pull_r, swirl_rot + PI, swirl_rot + PI * 1.82, 24, Color(0.38, 1.48, 1.56, 0.56 * a), 3.4, true)

	# 3. 落盘后的动态砸落黑白云子 + 水墨冲击涟漪（逐颗错峰砸落棋盘交叉点！）
	if _primary_snapped:
		var since_snap: float = maxf(_elapsed - SNAP_TIME_SEC, 0.0)
		var snap_u: float = clampf(since_snap / 0.34, 0.0, 1.0)
		draw_arc(Vector2.ZERO, board_radius_px * (0.24 + 0.84 * snap_u), 0.0, TAU, 36, Color(1.64, 1.40, 0.48, (1.0 - snap_u) * 0.82 * op), 4.2, true)
		for i: int in range(_stone_offsets.size()):
			var sp: Vector2 = _stone_offsets[i]
			var is_white: bool = (i & 1) == 0
			var st_delay: float = float(i) * 0.018
			var st_t: float = clampf((since_snap - st_delay) / 0.14, 0.0, 1.0)
			if st_t <= 0.01:
				continue
			var drop_y: float = -lerpf(42.0, 0.0, 1.0 - pow(1.0 - st_t, 3.0))
			var stone_p: Vector2 = sp + Vector2(0.0, drop_y)
			# 落子水墨波纹
			if st_t > 0.65:
				var rip_u: float = clampf((since_snap - st_delay - 0.09) / 0.28, 0.0, 1.0)
				if rip_u < 1.0:
					draw_arc(sp, lerpf(10.0, 32.0, rip_u), 0.0, TAU, 16, Color(0.52, 1.54, 1.62, (1.0 - rip_u) * 0.64 * a), 1.8, true)
			# 棋子底影 + 立体白玉/乌玉棋子 + 高光点
			draw_circle(sp + Vector2(2.0, 4.0), 10.5, Color(0.02, 0.02, 0.04, 0.48 * a))
			draw_circle(stone_p, 11.2, Color(0.95, 0.96, 0.98, 0.96 * a) if is_white else Color(0.10, 0.12, 0.18, 0.96 * a))
			draw_arc(stone_p, 11.2, 0.0, TAU, 18, Color(0.46, 1.44, 1.56, 0.72 * a) if is_white else Color(1.56, 1.32, 0.48, 0.78 * a), 1.8, true)
			draw_circle(stone_p + Vector2(-3.2, -3.2), 3.0, Color(1.0, 1.0, 1.0, (0.85 if is_white else 0.45) * a))

	# 4. 褚赢魔性比嘘透明抠图（高位悬浮于水墨折扇背光前，完全不被弹字遮脸！）
	if _vfx_tex != null:
		var hover_y: float = -100.0 + sin(_elapsed * 5.0) * 5.0
		var sz: float = 132.0
		var dst: Rect2 = Rect2(-sz * 0.5, hover_y - sz * 0.5, sz, sz)
		draw_circle(Vector2(0.0, hover_y), sz * 0.46, Color(0.12, 0.16, 0.22, 0.40 * a))
		draw_arc(Vector2(0.0, hover_y), sz * 0.48, -PI * 0.85, -PI * 0.15, 20, Color(1.62, 1.38, 0.52, 0.66 * a), 2.8, true)
		draw_texture_rect(_vfx_tex, dst.grow(3.2), false, Color(1.60, 1.34, 0.48, 0.40 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.08, 1.05, 1.02, 0.96 * a))

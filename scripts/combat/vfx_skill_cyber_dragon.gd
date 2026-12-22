class_name SkillCyberDragonEntity
extends Node2D
## 《赛博锦鲤龙魂 · 游龙斩》（S10_DRAGON_DANMAKU_CARP）多节运动学游龙实体：
## - 召唤 1 条（Lv.4+ 召唤炽金 + 青紫双生龙魂）由 14 节运动学骨骼链驱动的透明抠图飞驰实体，持续 4.5 秒；
## - 核心领衔主体采用新素材1透明底抠图（vfx_s10_cyber_dragon.png），沿 14 节运动学轨迹拖曳星河奶浪光带与渐隐幻影残身；
## - 智能穿敌追踪 + 正弦游动摆尾穿刺撞击（附带 +15% 暴击加成、单目标 0.55s 间隔与 Boss 破防失衡）。

const SOURCE_ID: StringName = &"S10_DRAGON_DANMAKU_CARP"
const VFX_CUTOUT_PATH: String = "res://assets/art/vfx_s10_cyber_dragon.png"
const HEAD_DISPLAY_SIZE_PX: float = 80.0
const DURATION_SEC: float = 4.50
const SEGMENT_COUNT: int = 14
const SEGMENT_SPACING_PX: float = 15.5
const SPEED_PX: float = 560.0
const TURN_RATE_RAD: float = 6.8
const HIT_RADIUS_PX: float = 34.0
const PER_TARGET_ICD_SEC: float = 0.55
const BONUS_CRIT_CHANCE: float = 0.15
const TRAIL_POINT_COUNT: int = 22
const ECHO_SEGMENT_INDICES: Array[int] = [11, 8, 5, 2]

static var _cached_vfx_tex: Texture2D = null

signal dragon_finished(total_hits: int, total_damage: float)

var bite_damage: float = 38.0
var crit_chance: float = 0.10
var palette_variant: int = 0 # 0=星海金奶流光, 1=青紫电光双生流光

var _vfx_tex: Texture2D = null
var _heading: Vector2 = Vector2.RIGHT
var _segments: Array[Vector2] = []
var _trail_points: Array[Vector2] = []
var _target_icds: Dictionary = {} # instance_id (int) -> remaining_sec (float)
var _elapsed: float = 0.0
var _hit_pulse_timer: float = 0.0
var _total_hits: int = 0
var _total_damage: float = 0.0
var _finished: bool = false

## 加载并缓存 S10 新素材1透明底抠图贴图（兼容编辑器 .import 资源与 headless 文件直读）。
static func get_vfx_cutout_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	if ResourceLoader.exists(VFX_CUTOUT_PATH):
		var loaded: Resource = ResourceLoader.load(VFX_CUTOUT_PATH)
		if loaded is Texture2D:
			_cached_vfx_tex = loaded as Texture2D
			return _cached_vfx_tex
	var abs_p: String = ProjectSettings.globalize_path(VFX_CUTOUT_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_vfx_tex = ImageTexture.create_from_image(img)
			return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 3, null, null)
	return _cached_vfx_tex

## 清空静态贴图缓存（供资源热更新或测试隔离使用）。
static func clear_texture_cache() -> void:
	_cached_vfx_tex = null

func configure(
	p_spawn_pos: Vector2,
	p_initial_dir: Vector2,
	p_bite_damage: float,
	p_crit_chance: float = 0.10,
	p_palette_variant: int = 0
) -> void:
	global_position = p_spawn_pos
	_heading = p_initial_dir.normalized() if p_initial_dir.length_squared() > 0.001 else Vector2.RIGHT
	bite_damage = maxf(p_bite_damage, 6.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	palette_variant = p_palette_variant % 2
	_vfx_tex = get_vfx_cutout_texture()
	_hit_pulse_timer = 0.0

	_segments.clear()
	_trail_points.clear()
	for i: int in range(SEGMENT_COUNT):
		var seg_pos: Vector2 = p_spawn_pos - _heading * (float(i) * SEGMENT_SPACING_PX * 0.65)
		_segments.append(seg_pos)
	_trail_points.append(p_spawn_pos)
	z_index = 68

func _ready() -> void:
	if _segments.is_empty():
		configure(global_position, Vector2.RIGHT, bite_damage, crit_chance, palette_variant)
	elif _vfx_tex == null:
		_vfx_tex = get_vfx_cutout_texture()
	if is_inside_tree():
		AudioManager.play_sfx(&"sfx_wpn_katana", 0.14, -2.0, 0.05)
		if palette_variant == 0:
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -52.0), "100% 野生狗奶!", Color(2.35, 1.85, 0.32, 1.0), 27)
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_dragon(dt)

## 按战斗逻辑时间推进游龙骨骼链穿敌追踪与撕咬判定（实机与测试共用）；游龙结束当帧返回 true。
func step_dragon(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or _finished:
		return false

	_elapsed += dt
	_hit_pulse_timer = maxf(_hit_pulse_timer - dt, 0.0)
	_tick_target_icds(dt)

	# 1. 智能选敌转向 + 正弦游动摆动
	var desired_dir: Vector2 = _compute_desired_heading()
	var slither_angle: float = sin(_elapsed * 10.5 + float(palette_variant) * PI) * 0.28
	var target_angle: float = desired_dir.angle() + slither_angle
	var cur_angle: float = _heading.angle()
	var angle_diff: float = wrapf(target_angle - cur_angle, -PI, PI)
	var max_step: float = TURN_RATE_RAD * dt
	var next_angle: float = cur_angle + clampf(angle_diff, -max_step, max_step)
	_heading = Vector2.from_angle(next_angle)

	# 2. 推进龙头并求解 14 节运动学骨骼链
	var next_head: Vector2 = _segments[0] + _heading * (SPEED_PX * dt)
	_segments[0] = next_head
	global_position = next_head

	for i: int in range(1, SEGMENT_COUNT):
		var prev: Vector2 = _segments[i - 1]
		var cur: Vector2 = _segments[i]
		var diff: Vector2 = cur - prev
		var dist: float = diff.length()
		if dist > 0.001:
			_segments[i] = prev + (diff / dist) * SEGMENT_SPACING_PX
		else:
			_segments[i] = prev - _heading * SEGMENT_SPACING_PX

	# 记录星尘流光轨迹点
	if _trail_points.is_empty() or _trail_points[0].distance_squared_to(next_head) >= 196.0:
		_trail_points.push_front(next_head)
		if _trail_points.size() > TRAIL_POINT_COUNT:
			_trail_points.resize(TRAIL_POINT_COUNT)

	# 3. 龙头与颈部高速撕咬伤害判定
	_check_dragon_bites()

	queue_redraw()
	if _elapsed >= DURATION_SEC:
		_finished = true
		if is_inside_tree():
			var burst_col: Color = Color(2.35, 1.85, 0.34, 0.95) if palette_variant == 0 else Color(0.35, 2.25, 2.55, 0.95)
			VFXManager.spawn_aura_pulse(global_position, 96.0, burst_col, Color(1.0, 0.42, 0.26, 0.92), 0.30)
		dragon_finished.emit(_total_hits, _total_damage)
		queue_free()
		return true
	return false

func get_total_hits() -> int:
	return _total_hits

func get_segment_count() -> int:
	return _segments.size()

func get_rendered_texture() -> Texture2D:
	return _vfx_tex

func _tick_target_icds(dt: float) -> void:
	if _target_icds.is_empty():
		return
	var expired_keys: Array[int] = []
	for key_var: Variant in _target_icds.keys():
		var tid: int = int(key_var)
		var rem: float = float(_target_icds[tid]) - dt
		if rem <= 0.0:
			expired_keys.append(tid)
		else:
			_target_icds[tid] = rem
	for tid: int in expired_keys:
		_target_icds.erase(tid)

func _compute_desired_heading() -> Vector2:
	if not is_inside_tree():
		return _heading
	var head: Vector2 = _segments[0]
	var best_ready: EnemyBase = null
	var best_ready_dist_sq: float = 950.0 * 950.0
	var fallback_enemy: EnemyBase = null
	var fallback_dist_sq: float = 950.0 * 950.0

	for enemy: EnemyBase in EnemyBase.get_all_alive_enemies(get_tree()):
		var d_sq: float = head.distance_squared_to(enemy.global_position)
		if not _target_icds.has(enemy.get_instance_id()):
			if d_sq < best_ready_dist_sq:
				best_ready_dist_sq = d_sq
				best_ready = enemy
		if d_sq < fallback_dist_sq:
			fallback_dist_sq = d_sq
			fallback_enemy = enemy

	if best_ready != null:
		var to_t: Vector2 = best_ready.global_position - head
		if to_t.length_squared() > 4.0:
			return to_t.normalized()
	elif fallback_enemy != null:
		# 周围敌人均处于 0.35s 咬合冷却时，向外侧优雅绕弧盘旋后再度俯冲
		var to_fb: Vector2 = fallback_enemy.global_position - head
		var dist: float = to_fb.length()
		if dist < 130.0:
			var perp_sign: float = 1.0 if palette_variant == 0 else -1.0
			var tangent: Vector2 = Vector2(-to_fb.y, to_fb.x).normalized() * perp_sign
			return (tangent * 0.85 - to_fb.normalized() * 0.35).normalized()
		return to_fb.normalized()

	# 场上无敌时沿顺畅大弧线盘旋
	return _heading.rotated((0.85 if palette_variant == 0 else -0.85) * 0.18)

func _check_dragon_bites() -> void:
	if not is_inside_tree() or _segments.size() < 3:
		return
	var head_pt: Vector2 = _segments[0]
	var neck_pt: Vector2 = _segments[2]
	var spark_col: Color = Color(2.35, 1.90, 0.36, 1.0) if palette_variant == 0 else Color(0.40, 2.25, 2.55, 1.0)

	var mid_pt: Vector2 = (head_pt + neck_pt) * 0.5
	var query_r: float = HIT_RADIUS_PX + head_pt.distance_to(neck_pt) * 0.5 + 32.0
	for enemy: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), mid_pt, query_r):
		if not enemy.is_alive():
			continue
		var tid: int = enemy.get_instance_id()
		if _target_icds.has(tid):
			continue

		var hit_r: float = HIT_RADIUS_PX + enemy.get_hit_radius_px()
		var hit_r_sq: float = hit_r * hit_r
		if enemy.global_position.distance_squared_to(head_pt) > hit_r_sq and enemy.global_position.distance_squared_to(neck_pt) > hit_r_sq:
			continue

		_target_icds[tid] = PER_TARGET_ICD_SEC
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			bite_damage,
			clampf(crit_chance + BONUS_CRIT_CHANCE, 0.0, 1.0),
			1.85,
			true
		)
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, enemy)
		if res.accepted and res.final_damage > 0.0:
			if enemy.stagger_enabled:
				enemy.add_stagger_damage(14.0)
			if not enemy.is_boss_enemy:
				enemy.apply_knockback(_heading * 140.0)
			_total_hits += 1
			_total_damage += res.final_damage
			_hit_pulse_timer = 0.16
			VFXManager.spawn_hit_spark(enemy.global_position, spark_col, 1.05 if res.is_crit else 0.78)

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if alpha_scale <= 0.01 or _segments.size() < 2:
		return

	var spawn_in: float = clampf(_elapsed / 0.18, 0.0, 1.0)
	var fade_out: float = clampf((DURATION_SEC - _elapsed) / 0.35, 0.0, 1.0)
	var vis: float = spawn_in * fade_out
	var a_vis: float = vis * alpha_scale
	if a_vis <= 0.01:
		return

	# 配色方案：0=星海金蓝奶浪流光，1=电光青紫双生流光（双龙时高辨识度区分）
	var primary_col: Color = Color(0.36, 1.48, 2.15, 1.0) if palette_variant == 0 else Color(0.32, 1.72, 2.20, 1.0)
	var accent_col: Color = Color(2.10, 1.56, 0.36, 1.0) if palette_variant == 0 else Color(1.68, 0.42, 2.05, 1.0)
	var core_col: Color = Color(1.92, 1.96, 2.05, 0.96) if palette_variant == 0 else Color(1.62, 1.98, 2.18, 0.96)

	# 1. 星河奶浪流光拖尾带 + 闪烁星尘粒
	if _trail_points.size() >= 2:
		for t: int in range(_trail_points.size() - 1):
			var frac: float = 1.0 - float(t) / float(_trail_points.size())
			var lp0: Vector2 = _trail_points[t] - global_position
			var lp1: Vector2 = _trail_points[t + 1] - global_position
			draw_line(lp0, lp1, Color(primary_col.r, primary_col.g, primary_col.b, 0.32 * frac * a_vis), 22.0 * frac, true)
			draw_line(lp0, lp1, Color(core_col.r, core_col.g, core_col.b, 0.48 * frac * a_vis), 8.5 * frac, true)
			if t % 2 == 0:
				var star_off: Vector2 = Vector2(
					sin(_elapsed * 7.4 + float(t) * 2.1),
					cos(_elapsed * 6.2 + float(t) * 1.7)
				) * (13.0 * frac)
				var sp: Vector2 = lp0 + star_off
				var sr: float = 3.2 * frac
				var star_col: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.88 * frac * a_vis)
				draw_circle(sp, sr, star_col)
				draw_line(sp + Vector2(-sr * 2.1, 0.0), sp + Vector2(sr * 2.1, 0.0), star_col, 1.3, true)
				draw_line(sp + Vector2(0.0, -sr * 2.1), sp + Vector2(0.0, sr * 2.1), star_col, 1.3, true)

	# 2. 沿 14 节运动学脊线绘制流动能量连弧与微光珠点（体现游龙般灵动 S 形游走轨迹）
	var tail_idx: int = _segments.size() - 1
	for i: int in range(tail_idx, 0, -1):
		var u: float = float(i) / float(tail_idx)
		var seg_local: Vector2 = _segments[i] - global_position
		var prev_local: Vector2 = _segments[i - 1] - global_position
		var inv_u: float = 1.0 - u
		draw_line(
			seg_local,
			prev_local,
			Color(accent_col.r, accent_col.g, accent_col.b, 0.36 * inv_u * a_vis),
			lerpf(11.0, 2.8, u) * vis,
			true
		)
		if i % 2 == 1:
			draw_circle(
				seg_local,
				lerpf(6.0, 2.2, u) * vis,
				Color(core_col.r, core_col.g, core_col.b, 0.58 * inv_u * a_vis)
			)

	# 3. 沿运动学链节绘制 4 层渐隐幻影抠图残身（从尾到头由小到大，形成高速游弋的透明抠图飞龙列队）
	var tex: Texture2D = _vfx_tex
	if tex != null:
		for idx_pos: int in range(ECHO_SEGMENT_INDICES.size()):
			var seg_i: int = ECHO_SEGMENT_INDICES[idx_pos]
			if seg_i >= _segments.size():
				continue
			var frac_e: float = float(idx_pos + 1) / float(ECHO_SEGMENT_INDICES.size() + 1) # 0.2 -> 0.8
			var echo_pos: Vector2 = _segments[seg_i] - global_position
			var echo_size: float = HEAD_DISPLAY_SIZE_PX * lerpf(0.38, 0.74, frac_e) * vis
			var echo_rot: float = clampf(_heading.x * 0.18, -0.22, 0.22) + sin(_elapsed * 12.0 - float(seg_i) * 0.55) * 0.14
			var echo_alpha: float = lerpf(0.16, 0.44, frac_e) * a_vis
			var echo_tint: Color = Color(
				lerpf(primary_col.r, 1.15, 0.48),
				lerpf(primary_col.g, 1.12, 0.48),
				lerpf(primary_col.b, 1.20, 0.48),
				echo_alpha
			)
			draw_set_transform(echo_pos, echo_rot, Vector2.ONE)
			var e_rect: Rect2 = Rect2(-echo_size * 0.5, -echo_size * 0.5, echo_size, echo_size)
			draw_texture_rect(tex, e_rect, false, echo_tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 领衔核心：新素材1高清透明底抠图本体（保持正向可读 + 动感冲刺倾角 + 撞击弹性缩放）
	var pop_scale: float = 1.0
	if spawn_in < 1.0:
		pop_scale = lerpf(0.32, 1.16, spawn_in)
	var hit_ratio: float = clampf(_hit_pulse_timer / 0.16, 0.0, 1.0)
	var hit_scale: float = 1.0 + hit_ratio * 0.24
	var head_size: float = HEAD_DISPLAY_SIZE_PX * vis * pop_scale * hit_scale
	var head_tilt: float = clampf(_heading.x * 0.22, -0.25, 0.25) + sin(_elapsed * 13.0 + float(palette_variant) * PI) * 0.08

	# 核心背后星辉光晕 + 6 道旋转光芒射线 + 命中冲击波环
	var halo_r: float = head_size * 0.56
	draw_circle(Vector2.ZERO, halo_r, Color(primary_col.r, primary_col.g, primary_col.b, 0.26 * a_vis))
	draw_arc(Vector2.ZERO, halo_r * 0.88, 0.0, TAU, 36, Color(accent_col.r, accent_col.g, accent_col.b, 0.72 * a_vis), 2.4 * vis, true)
	for ray_i: int in range(6):
		var ray_ang: float = float(ray_i) * (TAU / 6.0) + _elapsed * (2.6 if palette_variant == 0 else -2.6)
		var dv: Vector2 = Vector2.from_angle(ray_ang)
		var ray_c: Color = accent_col if (ray_i & 1) == 0 else primary_col
		draw_line(
			dv * (halo_r * 0.58),
			dv * (halo_r * 1.15),
			Color(ray_c.r, ray_c.g, ray_c.b, 0.62 * a_vis),
			2.4 * vis,
			true
		)
	if hit_ratio > 0.01:
		var shock_r: float = head_size * (0.55 + (1.0 - hit_ratio) * 0.65)
		draw_arc(
			Vector2.ZERO,
			shock_r,
			0.0,
			TAU,
			32,
			Color(core_col.r, core_col.g, core_col.b, 0.90 * hit_ratio * a_vis),
			3.2 * hit_ratio,
			true
		)

	draw_set_transform(Vector2.ZERO, head_tilt, Vector2.ONE)
	if tex != null:
		var rect: Rect2 = Rect2(-head_size * 0.5, -head_size * 0.5, head_size, head_size)
		# 深空投影 + HDR 外发光轮廓 + 锐利高清透明抠图本体
		var shadow_rect: Rect2 = Rect2(rect.position + Vector2(3.5, 5.5), rect.size)
		draw_texture_rect(tex, shadow_rect, false, Color(0.04, 0.02, 0.10, 0.50 * a_vis))
		var glow_size: float = head_size * 1.08
		var glow_rect: Rect2 = Rect2(-glow_size * 0.5, -glow_size * 0.5, glow_size, glow_size)
		var rim_col: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.36 * a_vis) if palette_variant == 0 else Color(primary_col.r, primary_col.g, primary_col.b, 0.44 * a_vis)
		draw_texture_rect(tex, glow_rect, false, rim_col)
		var body_tint: Color = Color(1.06, 1.06, 1.06, a_vis) if palette_variant == 0 else Color(0.96, 1.08, 1.16, a_vis)
		draw_texture_rect(tex, rect, false, body_tint)
	else:
		draw_circle(Vector2.ZERO, head_size * 0.32, Color(primary_col.r, primary_col.g, primary_col.b, 0.95 * a_vis))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class_name SkillJiahaoMaskEntity
extends Node2D
## 《厕所口罩嘉豪》（S29_JIAHAO_MASK）暗紫电音独处领域绝技实体：
## - 在敌群核心展开 4.0s 暗紫电音【嘉豪结界】（半径 215→275px），蹲姿口罩嘉豪抠图坐镇中央；
## - 圈内敌人持续受 -40% 缓速，每 0.65s 承受电音共振脉冲伤害；主角身处圈内获得 +18%（Lv.3+ 为 +25%）暴击率加成；
## - Lv.5 质变：结界消散瞬间触发全范围暗紫重低音终结冲击。

const SOURCE_ID: StringName = &"S29_JIAHAO_MASK"
const VFX_TEXTURE_PATH: String = "res://assets/art/vfx_s29_jiahao.png"
const DURATION_SEC: float = 4.0
const PULSE_INTERVAL_SEC: float = 0.65
const SLOW_MULTIPLIER: float = 0.60
const SLOW_DURATION_SEC: float = 0.95

static var _cached_vfx_tex: Texture2D = null

static func get_jiahao_vfx_texture() -> Texture2D:
	if _cached_vfx_tex != null:
		return _cached_vfx_tex
	var prewarmed: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(VFX_TEXTURE_PATH)
	if prewarmed != null:
		_cached_vfx_tex = prewarmed
		return _cached_vfx_tex
	_cached_vfx_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 1, null, null)
	return _cached_vfx_tex

signal pulse_fired(hit_count: int)
signal completed(total_hits: int)

var skill_level: int = 1
var pulse_damage: float = 18.0
var zone_radius_px: float = 215.0
var crit_chance: float = 0.14

var _player: PlayerController = null
var _vfx_tex: Texture2D = null
var _elapsed: float = 0.0
var _pulse_accum: float = 0.45
var _pulse_flash: float = 0.0
var _total_hits: int = 0
var _buffed_player: bool = false
var _finished: bool = false

func configure(
	p_center: Vector2,
	p_player: PlayerController,
	p_level: int,
	p_pulse_damage: float,
	p_radius: float,
	p_crit_chance: float = 0.14
) -> void:
	global_position = p_center
	_player = p_player
	skill_level = clampi(p_level, 1, 5)
	pulse_damage = maxf(p_pulse_damage, 10.0)
	zone_radius_px = maxf(p_radius, 160.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 48
	_vfx_tex = get_jiahao_vfx_texture()

func _ready() -> void:
	if _vfx_tex == null:
		_vfx_tex = get_jiahao_vfx_texture()
	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -96.0), "质疑嘉豪·成为嘉豪!", Color(0.84, 0.46, 1.0, 1.0), 26)
		AudioManager.play_sfx(&"sfx_skill_mute", 0.06, -1.0, 0.06)
	queue_redraw()

func _exit_tree() -> void:
	_player = null

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_jiahao(dt)

func step_jiahao(dt: float) -> bool:
	if _finished or dt <= 0.0:
		return _finished
	_elapsed += dt
	_pulse_accum += dt
	if _pulse_flash > 0.0:
		_pulse_flash = maxf(_pulse_flash - dt * 2.8, 0.0)
	_check_player_aura()
	while _pulse_accum >= PULSE_INTERVAL_SEC and _elapsed < DURATION_SEC:
		_pulse_accum -= PULSE_INTERVAL_SEC
		_emit_bass_pulse(1.0)
	if _elapsed >= DURATION_SEC:
		if skill_level >= 5:
			_emit_bass_pulse(1.30)
		_finished = true
		completed.emit(_total_hits)
		queue_free()
		return true
	queue_redraw()
	return false

func get_total_hits() -> int:
	return _total_hits

func did_buff_player() -> bool:
	return _buffed_player

func _check_player_aura() -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	if global_position.distance_squared_to(_player.global_position) <= zone_radius_px * zone_radius_px:
		var crit_bonus: float = 0.25 if skill_level >= 3 else 0.18
		_player.apply_temp_crit_boost(crit_bonus, 0.85)
		_buffed_player = true

func _emit_bass_pulse(dmg_mult: float) -> void:
	_pulse_flash = 1.0
	if not is_inside_tree():
		return
	var hits: int = 0
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		pulse_damage * dmg_mult,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	for eb: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, zone_radius_px + 34.0):
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		if global_position.distance_to(eb.global_position) > zone_radius_px + eb.get_hit_radius_px():
			continue
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			hits += 1
			eb.apply_frost_slow(SLOW_MULTIPLIER, SLOW_DURATION_SEC)
	_total_hits += hits
	pulse_fired.emit(hits)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var fade_in: float = clampf(_elapsed / 0.22, 0.0, 1.0)
	var fade_out: float = clampf((DURATION_SEC - _elapsed) / 0.45, 0.0, 1.0)
	var a: float = minf(fade_in, fade_out) * op
	if a <= 0.01:
		return

	# 1. 暗紫电音地板领域 + 双层旋转霓虹声浪弧 + 重低音扩散脉冲波
	draw_circle(Vector2.ZERO, zone_radius_px, Color(0.28, 0.07, 0.52, (0.14 + 0.07 * _pulse_flash) * a))
	draw_arc(Vector2.ZERO, zone_radius_px, 0.0, TAU, 44, Color(1.48, 0.44, 1.82, (0.78 + 0.18 * _pulse_flash) * a), 3.4, true)
	draw_arc(Vector2.ZERO, zone_radius_px * 0.74, _elapsed * 1.2, _elapsed * 1.2 + PI * 0.78, 24, Color(0.42, 1.56, 1.84, 0.52 * a), 2.4, true)
	draw_arc(Vector2.ZERO, zone_radius_px * 0.74, _elapsed * 1.2 + PI, _elapsed * 1.2 + PI * 1.78, 24, Color(1.58, 0.44, 1.66, 0.52 * a), 2.4, true)
	var ring_r: float = zone_radius_px * (0.24 + 0.76 * (1.0 - _pulse_flash))
	if _pulse_flash > 0.04:
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 40, Color(0.46, 1.66, 1.88, 0.84 * _pulse_flash * a), 4.0, true)
		draw_arc(Vector2.ZERO, ring_r * 0.86, 0.0, TAU, 32, Color(1.62, 0.48, 1.82, 0.62 * _pulse_flash * a), 2.4, true)

	# 2. 24 根高频霓虹频谱均衡柱（随鼓点剧烈弹跳，电紫/电青交替！）
	for i: int in range(24):
		var ang: float = float(i) * (TAU / 24.0) + _elapsed * 0.45
		var wave_v: float = absf(sin(_elapsed * 8.2 + float(i) * 0.72))
		var bar_h: float = 12.0 + (22.0 + 18.0 * _pulse_flash) * wave_v
		var dir: Vector2 = Vector2.from_angle(ang)
		var bar_col: Color = Color(1.56, 0.46, 1.84, 0.76 * a) if (i % 2 == 0) else Color(0.44, 1.60, 1.85, 0.74 * a)
		draw_line(dir * (zone_radius_px - bar_h), dir * (zone_radius_px - 2.0), bar_col, 4.2, true)

	# 3. 亮霓虹舞台聚光底盘（彻底解决黑卫衣嘉豪在深色地板上几乎隐形的问题！）
	var spot_r: float = 78.0 + 10.0 * _pulse_flash
	draw_circle(Vector2.ZERO, spot_r, Color(0.56, 0.22, 0.94, 0.34 * a))
	draw_circle(Vector2.ZERO, spot_r * 0.66, Color(0.76, 0.56, 1.0, 0.32 * a))
	draw_arc(Vector2.ZERO, spot_r, 0.0, TAU, 28, Color(0.52, 1.66, 1.88, 0.72 * a), 2.2, true)

	# 4. 中央蹲姿口罩嘉豪抠图（亮紫白轮廓光背衬 + 鼓点弹性缩放，一眼清晰！）
	if _vfx_tex != null:
		var beat: float = 1.0 + 0.07 * _pulse_flash
		var sz: float = 132.0 * beat
		var dst: Rect2 = Rect2(-sz * 0.5, -sz * 0.54, sz, sz)
		draw_texture_rect(_vfx_tex, dst.grow(5.0), false, Color(1.52, 0.88, 1.88, 0.64 * a))
		draw_texture_rect(_vfx_tex, dst.grow(2.2), false, Color(0.58, 1.68, 1.88, 0.52 * a))
		draw_texture_rect(_vfx_tex, dst, false, Color(1.24, 1.18, 1.28, 0.96 * a))

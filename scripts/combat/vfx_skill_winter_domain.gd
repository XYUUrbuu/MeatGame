class_name SkillWinterDomainEntity
extends Node2D
## 《凛冬将至》（S16_WINTER_IS_COMING）雪王镇守极寒领域实体：
## - 选中技能瞬间在主角当时站立的世界坐标生成雪王抠图人物（vfx_s16_snow_king.png）永久驻场；
## - 以雪王为中心展开大范围冰霜法阵圆环（360 -> 480px），持续对范围内所有敌人造成冰霜伤害并大幅减速（-45% -> -60%）。

const SNOW_KING_PATH: String = "res://assets/art/vfx_s16_snow_king.png"
const TICK_INTERVAL_SEC: float = 0.45
const ACTOR_DISPLAY_PX: float = 104.0
const _LEVEL_RADII: Array[float] = [360.0, 390.0, 420.0, 450.0, 480.0]
const _LEVEL_DAMAGES: Array[float] = [18.0, 25.0, 33.0, 42.0, 52.0]
const _LEVEL_SLOW_MULTS: Array[float] = [0.55, 0.50, 0.46, 0.43, 0.40]

static var _cached_snow_king_tex: Texture2D = null
static var _active_domains: Array[SkillWinterDomainEntity] = []

var _level: int = 1
var _damage_mult: float = 1.0
var _crit_chance: float = 0.10
var _radius_px: float = 360.0
var _tick_damage: float = 24.0
var _slow_mult: float = 0.55
var _tick_timer: float = 0.0
var _elapsed: float = 0.0
var _pulse_age: float = 0.0
var _snow_king_tex: Texture2D = null
var _actor_layer: _SnowKingActorLayer = null
var _flakes: Array[Dictionary] = []

class _SnowKingActorLayer extends Node2D:
	var owner_domain: SkillWinterDomainEntity = null

	func _draw() -> void:
		if owner_domain != null:
			owner_domain._draw_actor_foreground(self)

static func get_snow_king_cutout_texture() -> Texture2D:
	if _cached_snow_king_tex != null:
		return _cached_snow_king_tex
	if ResourceLoader.exists(SNOW_KING_PATH):
		var loaded: Resource = ResourceLoader.load(SNOW_KING_PATH)
		if loaded is Texture2D:
			_cached_snow_king_tex = loaded as Texture2D
			return _cached_snow_king_tex
	var abs_p: String = ProjectSettings.globalize_path(SNOW_KING_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_snow_king_tex = ImageTexture.create_from_image(img)
			return _cached_snow_king_tex
	_cached_snow_king_tex = PlaceholderArt.resolve_card_art(&"S16_WINTER_IS_COMING", 2, null, null)
	return _cached_snow_king_tex

func configure(
	p_world_pos: Vector2,
	p_level: int = 1,
	p_damage_mult: float = 1.0,
	p_crit_chance: float = 0.10
) -> void:
	global_position = p_world_pos
	z_index = -8
	_snow_king_tex = get_snow_king_cutout_texture()
	upgrade_level(p_level, p_damage_mult, p_crit_chance)
	_init_snowflakes()

func upgrade_level(p_level: int, p_damage_mult: float = 1.0, p_crit_chance: float = 0.10) -> void:
	_level = clampi(p_level, 1, _LEVEL_RADII.size())
	_damage_mult = maxf(p_damage_mult, 0.1)
	_crit_chance = clampf(p_crit_chance, 0.0, 2.0)
	var idx: int = _level - 1
	_radius_px = _LEVEL_RADII[idx]
	_tick_damage = _LEVEL_DAMAGES[idx] * _damage_mult
	_slow_mult = _LEVEL_SLOW_MULTS[idx]
	queue_redraw()
	if _actor_layer != null:
		_actor_layer.queue_redraw()

func _ready() -> void:
	if not _active_domains.has(self):
		_active_domains.append(self)
	if _snow_king_tex == null:
		_snow_king_tex = get_snow_king_cutout_texture()
	if _flakes.is_empty():
		_init_snowflakes()
	_actor_layer = _SnowKingActorLayer.new()
	_actor_layer.owner_domain = self
	_actor_layer.z_as_relative = false
	_actor_layer.z_index = 49
	add_child(_actor_layer)

	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -76.0),
			"凛冬将至!",
			Color(0.82, 2.25, 2.60, 1.0),
			32
		)
		VFXManager.spawn_aura_pulse(
			global_position,
			_radius_px * 0.72,
			Color(0.88, 2.15, 2.55, 0.92),
			Color(0.32, 1.15, 2.25, 0.85),
			0.45
		)
		AudioManager.play_sfx(&"sfx_skill_frost_domain", 0.05, 0.8, 0.08)
	# 落地首帧立即触发一次寒气震荡与减速，让玩家选完卡瞬间就能看到冰域生效
	_tick_timer = 0.0
	queue_redraw()
	_actor_layer.queue_redraw()

func _exit_tree() -> void:
	_active_domains.erase(self)

func _is_covered_by_earlier_domain(eb: EnemyBase) -> bool:
	for other: SkillWinterDomainEntity in _active_domains:
		if other == self:
			return false
		if not is_instance_valid(other) or not other.is_inside_tree():
			continue
		if other.global_position.distance_squared_to(eb.global_position) <= other._radius_px * other._radius_px:
			return true
	return false

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_domain(dt)

## 按战斗逻辑时间推进极寒领域动画、范围敌人减速与周期冰霜伤害；返回本步命中的敌人数量。
func step_domain(
	combat_delta: float,
	override_enemies: Array[Node2D] = [],
	use_override: bool = false
) -> int:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return 0
	_elapsed += dt
	_pulse_age += dt
	_tick_timer -= dt

	var targets: Array[EnemyBase] = _collect_enemies_in_radius(override_enemies, use_override)
	for eb: EnemyBase in targets:
		eb.apply_frost_slow(_slow_mult, 0.45)

	var hits: int = 0
	if _tick_timer <= 0.0:
		_tick_timer = TICK_INTERVAL_SEC
		_pulse_age = 0.0
		for eb: EnemyBase in targets:
			if not is_instance_valid(eb) or not eb.is_alive():
				continue
			if _is_covered_by_earlier_domain(eb):
				continue
			var ctx: AttackContext = DamagePipeline.create_primary_context(
				&"S16_WINTER_IS_COMING",
				_tick_damage,
				_crit_chance,
				DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
				true
			)
			DamagePipeline.process_damage(ctx, eb, 1.0, 1.0)
			hits += 1

	queue_redraw()
	if _actor_layer != null:
		_actor_layer.queue_redraw()
	return hits

func get_radius_px() -> float:
	return _radius_px

func get_tick_damage() -> float:
	return _tick_damage

func get_slow_multiplier() -> float:
	return _slow_mult

func get_snow_king_texture() -> Texture2D:
	return _snow_king_tex

func _collect_enemies_in_radius(override_enemies: Array[Node2D], use_override: bool) -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	var source: Array[Node] = []
	if use_override:
		for n: Node2D in override_enemies:
			source.append(n)
	elif is_inside_tree():
		for eb_q: EnemyBase in EnemyBase.query_nearby_enemies(get_tree(), global_position, _radius_px):
			source.append(eb_q)
	for node: Node in source:
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var eb: EnemyBase = node as EnemyBase
		if not eb.is_alive():
			continue
		var eff_r: float = _radius_px + eb.get_hit_radius_px()
		if global_position.distance_squared_to(eb.global_position) <= eff_r * eff_r:
			out.append(eb)
	return out

func _init_snowflakes() -> void:
	_flakes.clear()
	for i: int in range(28):
		var a: float = float(i) * (TAU / 28.0) + float((i * 17) % 11) * 0.09
		var r_frac: float = 0.14 + float((i * 23) % 82) / 100.0
		_flakes.append({
			"angle": a,
			"r_frac": r_frac,
			"speed": 0.24 + float(i % 5) * 0.08,
			"size": 2.4 + float(i % 4) * 1.1,
		})

func _draw() -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var appear: float = clampf(_elapsed / 0.28, 0.0, 1.0)
	var ease_r: float = _radius_px * lerpf(0.28, 1.0, 1.0 - pow(1.0 - appear, 3.0))

	# 1. 大范围冰霜地面薄雾填充 + 同心霜纹圆环
	draw_circle(Vector2.ZERO, ease_r, Color(0.24, 0.72, 1.0, 0.14 * alpha_scale))
	draw_circle(Vector2.ZERO, ease_r * 0.62, Color(0.45, 0.88, 1.0, 0.10 * alpha_scale))
	draw_circle(Vector2.ZERO, ease_r * 0.26, Color(0.72, 0.96, 1.0, 0.14 * alpha_scale))

	# 2. 周期扩散的寒冰脉冲波（与 0.45s 伤害节拍同步）
	var pulse_u: float = clampf(_pulse_age / TICK_INTERVAL_SEC, 0.0, 1.0)
	var pulse_r: float = lerpf(42.0, ease_r, pulse_u)
	draw_arc(
		Vector2.ZERO,
		pulse_r,
		0.0,
		TAU,
		56,
		Color(1.05, 2.25, 2.65, (1.0 - pulse_u) * 0.56 * alpha_scale),
		3.2 * (1.0 - pulse_u * 0.5),
		true
	)

	# 3. 醒目外圈大圆边界（双层 HDR 极寒冰环 + 旋转六芒冰晶辐条）
	draw_arc(Vector2.ZERO, ease_r, 0.0, TAU, 72, Color(0.85, 2.05, 2.55, 0.92 * alpha_scale), 3.4, true)
	draw_arc(Vector2.ZERO, ease_r - 7.0, 0.0, TAU, 64, Color(0.55, 1.48, 2.25, 0.52 * alpha_scale), 1.6, true)

	var spin: float = _elapsed * 0.35
	for i: int in range(8):
		var a: float = spin + float(i) * (TAU / 8.0)
		var dv: Vector2 = Vector2.from_angle(a)
		draw_line(
			dv * (ease_r * 0.78),
			dv * (ease_r - 2.0),
			Color(1.25, 2.25, 2.55, 0.62 * alpha_scale),
			2.2,
			true
		)
		# 外圈旋转冰弧分段
		draw_arc(
			Vector2.ZERO,
			ease_r + 5.5,
			a - 0.14,
			a + 0.14,
			10,
			Color(1.40, 2.35, 2.60, 0.85 * alpha_scale),
			2.4,
			true
		)

	# 4. 圈内持续旋转飘飞的暴风雪花粒子
	for f: Dictionary in _flakes:
		var ang: float = float(f.get("angle", 0.0)) + _elapsed * float(f.get("speed", 0.3))
		var rr: float = ease_r * float(f.get("r_frac", 0.5))
		var sz: float = float(f.get("size", 3.0))
		var fp: Vector2 = Vector2.from_angle(ang) * rr
		draw_circle(fp, sz, Color(0.92, 0.98, 1.0, 0.72 * alpha_scale))
		if sz > 3.8:
			draw_line(fp + Vector2(-sz * 1.4, 0.0), fp + Vector2(sz * 1.4, 0.0), Color(0.85, 1.95, 2.45, 0.65 * alpha_scale), 1.3)
			draw_line(fp + Vector2(0.0, -sz * 1.4), fp + Vector2(0.0, sz * 1.4), Color(0.85, 1.95, 2.45, 0.65 * alpha_scale), 1.3)

func _draw_actor_foreground(layer: Node2D) -> void:
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	var appear: float = clampf(_elapsed / 0.22, 0.0, 1.0)
	var pop_s: float = lerpf(0.35, 1.12, clampf(appear * 1.4, 0.0, 1.0))
	if appear > 0.7:
		pop_s = lerpf(1.12, 1.0, (appear - 0.7) / 0.3)
	var bob: float = sin(_elapsed * 3.8) * 3.2
	var breath_x: float = 1.0 + sin(_elapsed * 3.8) * 0.028
	var breath_y: float = 1.0 - sin(_elapsed * 3.8) * 0.028

	# 雪王脚下冰霜基座阴影与极寒王座光环
	layer.draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.44))
	layer.draw_circle(Vector2.ZERO, 36.0, Color(0.05, 0.14, 0.26, 0.58 * alpha_scale))
	layer.draw_arc(Vector2.ZERO, 38.0, 0.0, TAU, 32, Color(1.05, 2.25, 2.65, 0.92 * alpha_scale), 2.8, true)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 清晰立于大圆正中央的雪王人物抠图（脚底对齐原点，向上站立）
	if _snow_king_tex != null:
		var draw_w: float = ACTOR_DISPLAY_PX * pop_s * breath_x
		var draw_h: float = ACTOR_DISPLAY_PX * pop_s * breath_y
		var dst: Rect2 = Rect2(-draw_w * 0.5, -draw_h + 14.0 + bob, draw_w, draw_h)
		# 背后极寒蓝白辉光轮廓，提升雪王在暗色地板上的存在感
		var glow_dst: Rect2 = dst.grow(3.0)
		layer.draw_texture_rect(_snow_king_tex, glow_dst, false, Color(0.75, 1.95, 2.55, 0.32 * alpha_scale))
		layer.draw_texture_rect(_snow_king_tex, dst, false, Color(1.0, 1.0, 1.0, 0.98 * alpha_scale))

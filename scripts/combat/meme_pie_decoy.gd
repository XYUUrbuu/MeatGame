class_name MemePieDecoy
extends Node2D
## 《画个超级大饼》（S05_SUPER_PIE）场内嘲讽诱饵实体：
## - 持续 2.6 秒在战场旋转发光黄金饼图，每 0.2s 强制嘲讽 260px 内普通小怪向大饼聚拢；
## - 到期后引爆 195px 黄金品红冲击波，通过 DamagePipeline 结算高额 AoE 伤害（source_id = &"S05_SUPER_PIE"）。

const SOURCE_ID: StringName = &"S05_SUPER_PIE"
const PIE_VFX_PATH: String = "res://assets/art/vfx_s05_super_pie.png"
const DURATION_SEC: float = 2.6
const TAUNT_RADIUS_PX: float = 260.0
const EXPLOSION_RADIUS_PX: float = 195.0
const TAUNT_TICK_SEC: float = 0.20
const KNOCKBACK_FORCE: float = 240.0

static var _cached_pie_tex: Texture2D = null

signal detonated(world_pos: Vector2, hit_count: int, total_damage: float)

static func get_pie_vfx_texture() -> Texture2D:
	if _cached_pie_tex != null:
		return _cached_pie_tex
	if ResourceLoader.exists(PIE_VFX_PATH):
		var loaded: Resource = ResourceLoader.load(PIE_VFX_PATH)
		if loaded is Texture2D:
			_cached_pie_tex = loaded as Texture2D
			return _cached_pie_tex
	var abs_p: String = ProjectSettings.globalize_path(PIE_VFX_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			_cached_pie_tex = ImageTexture.create_from_image(img)
			return _cached_pie_tex
	_cached_pie_tex = PlaceholderArt.resolve_card_art(SOURCE_ID, 2, null, null)
	return _cached_pie_tex

var base_damage: float = 65.0
var taunt_radius: float = TAUNT_RADIUS_PX
var explosion_radius: float = EXPLOSION_RADIUS_PX
var crit_chance: float = 0.12
var crit_multiplier: float = DamagePipeline.DEFAULT_CRIT_MULTIPLIER

var _elapsed: float = 0.0
var _taunt_tick: float = 0.0
var _spin_angle: float = 0.0
var _detonated: bool = false
var _taunted_count: int = 0

func configure(
	p_pos: Vector2,
	p_damage: float,
	p_taunt_radius: float = TAUNT_RADIUS_PX,
	p_explosion_radius: float = EXPLOSION_RADIUS_PX,
	p_crit_chance: float = 0.12
) -> void:
	global_position = p_pos
	base_damage = maxf(p_damage, 1.0)
	taunt_radius = maxf(p_taunt_radius, 80.0)
	explosion_radius = maxf(p_explosion_radius, 80.0)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 42

func _ready() -> void:
	_pulse_taunt()
	queue_redraw()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	step_decoy(combat_delta)

## 按战斗逻辑时间步长推进诱饵嘲讽与引爆倒计时（实机与测试共用）；在引爆当帧返回 true。
func step_decoy(combat_delta: float) -> bool:
	if _detonated:
		return false
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_elapsed += dt
	_spin_angle += dt * (2.6 + 4.8 * clampf(_elapsed / DURATION_SEC, 0.0, 1.0))
	_taunt_tick += dt
	if _taunt_tick >= TAUNT_TICK_SEC:
		_taunt_tick = 0.0
		_pulse_taunt()
	queue_redraw()
	if _elapsed >= DURATION_SEC:
		_detonate()
		return true
	return false

func is_detonated() -> bool:
	return _detonated

func get_taunted_count() -> int:
	return _taunted_count

func _pulse_taunt() -> void:
	if not is_inside_tree():
		return
	var r_sq: float = taunt_radius * taunt_radius
	var count: int = 0
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node):
			var e: EnemyBase = node as EnemyBase
			if not e.is_alive() or e.is_boss_enemy:
				continue
			if global_position.distance_squared_to(e.global_position) <= r_sq:
				e.apply_taunt(global_position, 0.48)
				count += 1
	_taunted_count = maxi(_taunted_count, count)

func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	var hit_count: int = 0
	var total_dmg: float = 0.0
	if is_inside_tree():
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			base_damage,
			crit_chance,
			crit_multiplier,
			true
		)
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if node is EnemyBase and is_instance_valid(node):
				var e: EnemyBase = node as EnemyBase
				if not e.is_alive():
					continue
				if global_position.distance_to(e.global_position) <= explosion_radius + e.get_hit_radius_px():
					var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, e)
					if res.accepted:
						hit_count += 1
						total_dmg += res.final_damage
						var push: Vector2 = e.global_position - global_position
						push = push.normalized() if push.length_squared() > 1.0 else Vector2.RIGHT
						e.apply_knockback(push * KNOCKBACK_FORCE)
						if e.stagger_enabled:
							e.add_stagger_damage(45.0)
		VFXManager.spawn_aura_pulse(
			global_position,
			explosion_radius,
			Color(1.0, 0.84, 0.22, 0.96),
			Color(1.0, 0.34, 0.62, 0.96),
			0.40
		)
		VFXManager.spawn_hit_spark(global_position, Color(1.65, 1.32, 0.32, 1.0), 1.15)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "大饼炸裂!", Color(1.0, 0.88, 0.24, 1.0), 30)
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_muyu_hit", 0.05, 1.8, 0.04)
	detonated.emit(global_position, hit_count, total_dmg)
	queue_free()

func _draw() -> void:
	var prog: float = clampf(_elapsed / DURATION_SEC, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * (8.0 + 16.0 * prog))
	var alpha_scale: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0

	# 1. 外圈嘲讽提示光环（简洁柔和，不遮挡敌方弹幕）
	var taunt_col: Color = Color(1.0, 0.84, 0.24, (0.14 + 0.08 * pulse) * alpha_scale)
	draw_circle(Vector2.ZERO, taunt_radius, Color(1.0, 0.80, 0.18, 0.035 * alpha_scale))
	draw_arc(Vector2.ZERO, taunt_radius, 0.0, TAU, 56, taunt_col, 1.8, true)
	var shrink_r: float = lerpf(taunt_radius, 42.0, fmod(_elapsed * 1.05, 1.0))
	draw_arc(Vector2.ZERO, shrink_r, 0.0, TAU, 40, Color(1.0, 0.88, 0.36, 0.30 * alpha_scale), 1.6, true)

	# 2. 爆炸半径倒计时弧线
	draw_circle(Vector2.ZERO, explosion_radius * prog, Color(1.0, 0.34, 0.52, (0.05 + 0.09 * prog) * alpha_scale))
	draw_arc(Vector2.ZERO, explosion_radius, -PI * 0.5, -PI * 0.5 + TAU * prog, 44, Color(1.0, 0.42, 0.62, 0.82 * alpha_scale), 2.8, true)

	# 3. 老板画大饼实图透明抠图本体（巨型芝麻大饼 + 流汗打工人，蓄力抖动膨胀待爆）
	var pie_sz: float = 108.0 * (1.0 + 0.24 * prog + 0.07 * pulse)
	var wobble_rad: float = sin(_elapsed * (6.0 + 18.0 * prog)) * (0.08 + 0.08 * prog)
	var hop_y: float = -absf(sin(_elapsed * (4.5 + 8.0 * prog))) * 6.0
	draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.40))
	draw_circle(Vector2.ZERO, pie_sz * 0.42, Color(0.02, 0.03, 0.06, 0.48 * alpha_scale))
	draw_set_transform(Vector2(0.0, hop_y - 10.0), wobble_rad, Vector2.ONE)
	var pie_tex: Texture2D = get_pie_vfx_texture()
	if pie_tex != null:
		var dst: Rect2 = Rect2(-pie_sz * 0.5, -pie_sz * 0.5, pie_sz, pie_sz)
		var rim_col: Color = Color(1.95, 1.55, 0.26, (0.34 + 0.24 * prog) * alpha_scale)
		if prog > 0.72:
			rim_col = Color(2.25, 0.48, 0.58, (0.48 + 0.26 * pulse) * alpha_scale)
		draw_texture_rect(pie_tex, dst.grow(3.5), false, rim_col)
		draw_texture_rect(pie_tex, dst, false, Color(1.06, 1.04, 1.02, 0.98 * alpha_scale))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

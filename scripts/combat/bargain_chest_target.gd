class_name BargainChestTarget
extends EnemyBase
## 「砍一刀宝箱（0.01% 血条）」可受击巨型金箱目标（继承 EnemyBase，天然兼容全部武器/弹道/W05/技能命中）。
##
## 每次受到玩家任意武器或技能命中均削减 1 刀（与单次伤害数值无关），进度从 99.99% 一路砍到 100.00% 砍爆。
## 宝箱静止且无接触伤害，不会推挤或伤害贴脸连击的玩家。

const _CHEST_TEX_PATH: String = "res://assets/art/vfx_evt_bargain_chest.svg"
const DEFAULT_HITS_REQUIRED: int = 18

signal chest_cracked(world_pos: Vector2)
signal chest_hit(hits_done: int, hits_required: int)

var hits_required: int = DEFAULT_HITS_REQUIRED
var hits_remaining: int = DEFAULT_HITS_REQUIRED
var time_left_sec: float = 15.0

var _chest_tex: Texture2D = null
var _pulse_phase: float = 0.0
var _hit_shake_timer: float = 0.0
var _hit_flash_timer: float = 0.0

func _init() -> void:
	max_hp = float(DEFAULT_HITS_REQUIRED)
	current_hp = float(DEFAULT_HITS_REQUIRED)
	move_speed = 0.0
	contact_damage = 0.0
	hit_radius_px = 48.0
	separation_radius_px = 0.0
	separation_strength = 0.0
	knockback_resistance = 1.0
	# 预置 EnemyBase 期望的子节点，确保纯代码实例零报错
	var bs: Sprite2D = Sprite2D.new()
	bs.name = "BodySprite"
	bs.visible = false
	add_child(bs)
	var ch: HazardBase = HazardBase.new()
	ch.name = "ContactHazard"
	ch.is_contact_hazard = true
	ch.damage = 0.0
	ch.monitorable = false
	ch.monitoring = false
	add_child(ch)

func _ready() -> void:
	super._ready()
	max_hp = float(maxi(hits_required, 1))
	hits_remaining = maxi(hits_required, 1)
	current_hp = float(hits_remaining)
	contact_damage = 0.0
	knockback_resistance = 1.0
	if body_sprite != null:
		body_sprite.visible = false
	if contact_hazard != null:
		contact_hazard.damage = 0.0
		contact_hazard.monitorable = false
		contact_hazard.monitoring = false
	if ResourceLoader.exists(_CHEST_TEX_PATH):
		_chest_tex = load(_CHEST_TEX_PATH) as Texture2D
	z_index = ENEMY_Z_INDEX + 4
	queue_redraw()

## 配置砍爆所需连击刀数与倒计时上限。
func configure_chest(p_hits_required: int, p_lifetime_sec: float) -> void:
	hits_required = maxi(p_hits_required, 1)
	hits_remaining = hits_required
	max_hp = float(hits_required)
	current_hp = float(hits_remaining)
	time_left_sec = maxf(p_lifetime_sec, 1.0)
	queue_redraw()

## 返回已砍刀数。
func get_hits_done() -> int:
	return clampi(hits_required - hits_remaining, 0, hits_required)

## 返回极具“拼夕夕”味儿的 99.99% -> 100.00% 进度文本。
func get_bargain_percent_text() -> String:
	if hits_remaining <= 0:
		return "100.00%"
	var done: int = get_hits_done()
	var ratio: float = clampf(float(done) / float(maxi(hits_required, 1)), 0.0, 1.0)
	if ratio < 0.60:
		var pct: float = 99.990 + ratio * 0.012
		return "%.3f%%" % minf(pct, 99.998)
	if ratio < 0.85:
		var pct4: float = 99.9980 + ((ratio - 0.60) / 0.25) * 0.0018
		return "%.4f%%" % minf(pct4, 99.9998)
	return "99.9999%"

func step_ai(dt: float, _neighbors: Array = [], _use_move_and_slide: bool = false, _raw_delta: float = -1.0) -> void:
	if is_dead:
		return
	var step_dt: float = maxf(dt, 0.0)
	_pulse_phase += step_dt * 6.5
	if _hit_shake_timer > 0.0:
		_hit_shake_timer = maxf(_hit_shake_timer - step_dt, 0.0)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - step_dt, 0.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(step_dt * 14.0, 0.0, 1.0))
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	queue_redraw()

func apply_damage(amount: float, _ctx: AttackContext) -> bool:
	if is_dead or amount <= 0.0:
		return false
	hits_remaining = maxi(hits_remaining - 1, 0)
	current_hp = float(hits_remaining)
	_hit_shake_timer = 0.14
	_hit_flash_timer = 0.10
	trigger_squash(Vector2(1.22, 0.82))
	var done: int = get_hits_done()
	chest_hit.emit(done, hits_required)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position + Vector2(0.0, -14.0), Color(1.95, 1.55, 0.35, 1.0), 1.05)
		if done % 5 == 0 and hits_remaining > 0:
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -68.0), "还差0.001%!", Color(1.0, 0.88, 0.28, 1.0), 22)
		AudioManager.play_sfx(&"sfx_hit_normal", 0.08, 0.0, 0.03)
	queue_redraw()
	if hits_remaining <= 0:
		current_hp = 0.0
		is_dead = true
		ai_velocity = Vector2.ZERO
		remove_from_group(ENEMY_GROUP)
		remove_from_group(PlayerController.AIM_TARGET_GROUP)
		_spatial_grid_frame = -1
		var crack_pos: Vector2 = global_position
		chest_cracked.emit(crack_pos)
		call_deferred(&"queue_free")
		return true
	return false

func _draw() -> void:
	if is_dead:
		return
	var pulse: float = 0.55 + 0.45 * sin(_pulse_phase)
	var shake_x: float = sin(_pulse_phase * 14.0) * 7.0 * (_hit_shake_timer / 0.14) if _hit_shake_timer > 0.0 else 0.0
	var bob: float = sin(_pulse_phase * 0.7) * 4.0

	# 冲天双层金红光柱（超远视野一眼可见）
	var outer_beam: PackedVector2Array = PackedVector2Array([
		Vector2(-44.0, 14.0),
		Vector2(44.0, 14.0),
		Vector2(78.0, -360.0),
		Vector2(-78.0, -360.0),
	])
	draw_colored_polygon(outer_beam, Color(1.0, 0.80, 0.16, 0.22 + 0.12 * pulse))
	var inner_beam: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, 10.0),
		Vector2(18.0, 10.0),
		Vector2(30.0, -340.0),
		Vector2(-30.0, -340.0),
	])
	draw_colored_polygon(inner_beam, Color(1.0, 0.96, 0.62, 0.30 + 0.12 * pulse))

	# 地面双层扩散黄金受击脉冲环
	draw_set_transform(Vector2(0.0, 24.0), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.35, Color(1.0, 0.82, 0.16, 0.14 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, hit_radius_px * 1.35, 0.0, TAU, 44, Color(1.0, 0.88, 0.22, 0.96), 4.2, true)
	draw_arc(Vector2.ZERO, hit_radius_px * (0.85 + 0.25 * pulse), 0.0, TAU, 36, Color(1.0, 0.24, 0.38, 0.92), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 背后旋转金色放射光芒
	var center: Vector2 = Vector2(shake_x, -20.0 + bob)
	var ray_count: int = 8
	for i: int in range(ray_count):
		var a0: float = _pulse_phase * 0.32 + (TAU * float(i) / float(ray_count))
		var a1: float = a0 + 0.22
		var tri: PackedVector2Array = PackedVector2Array([
			center,
			center + Vector2.from_angle(a0) * (74.0 + 12.0 * pulse),
			center + Vector2.from_angle(a1) * (74.0 + 12.0 * pulse),
		])
		draw_colored_polygon(tri, Color(1.0, 0.90, 0.28, 0.22 + 0.10 * pulse))

	# 巨型金箱主体（放大至 116×116，存在感拉满）
	var flash_col: Color = Color(1.75, 1.65, 1.40, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE
	draw_set_transform(center, 0.0, _squash_scale)
	if _chest_tex != null:
		draw_texture_rect(_chest_tex, Rect2(-58.0, -58.0, 116.0, 116.0), false, flash_col)
	else:
		draw_rect(Rect2(-42.0, -30.0, 84.0, 60.0), Color(0.98, 0.74, 0.16, 1.0) * flash_col, true)
		draw_rect(Rect2(-42.0, -30.0, 84.0, 60.0), Color(0.12, 0.05, 0.02, 1.0), false, 4.0)
		draw_circle(Vector2.ZERO, 16.0, Color(0.92, 0.16, 0.32, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 头顶超大 99.99% 极窄红金血条 + 剩余刀数醒目标签
	var bar_w: float = 140.0
	var bar_h: float = 16.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -92.0)
	draw_rect(Rect2(bar_pos - Vector2(3.0, 3.0), Vector2(bar_w + 6.0, bar_h + 6.0)), Color(0.04, 0.02, 0.07, 0.96), true)
	draw_rect(Rect2(bar_pos - Vector2(3.0, 3.0), Vector2(bar_w + 6.0, bar_h + 6.0)), Color(1.0, 0.86, 0.24, 0.96), false, 2.2)
	var rem_ratio: float = clampf(float(hits_remaining) / float(maxi(hits_required, 1)), 0.0, 1.0)
	var fill_w: float = bar_w * (0.86 + 0.14 * (1.0 - rem_ratio))
	draw_rect(Rect2(bar_pos, Vector2(fill_w, bar_h)), Color(1.0, 0.82, 0.18, 1.0), true)
	draw_rect(Rect2(bar_pos + Vector2(fill_w, 0.0), Vector2(maxf(bar_w - fill_w, 3.0), bar_h)), Color(1.0, 0.14, 0.30, 1.0), true)
	var font: Font = ThemeDB.fallback_font
	var label_txt: String = "🪓 %s (剩 %d 刀)" % [get_bargain_percent_text(), hits_remaining]
	draw_string(font, Vector2(-100.0, -102.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 17, Color(1.0, 0.96, 0.44, 1.0))

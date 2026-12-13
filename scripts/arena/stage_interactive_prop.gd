class_name StageInteractiveProp
extends Node2D
## 三关差异化可交互战术场地机关（打破大平地纯绕圈，赋予每张地图独特战术博弈）：
## - 一关 COFFEE_BOMB（过载咖啡机）：靠近触发 0.65s 过载预警 -> 爆出 190px 滚烫火圈重创敌群，20s 后刷新；
## - 二关 FIBER_PORTAL（成对光纤传送门）：踩入瞬移至配对传送门 + 1.3s 移速 +25% + 0.35s 传送无敌，3.5s 冷却；
## - 三关 BOUNCE_PAD（电音弹跳蹦床）：踩上 0.45s 凌空无敌越弹幕 + 落地猛砸 185px 炽金冲击波并大幅削减 Boss 心态条！

enum PropKind {
	COFFEE_BOMB = 0,
	FIBER_PORTAL = 1,
	BOUNCE_PAD = 2,
}

const COFFEE_TRIGGER_RADIUS_PX: float = 78.0
const COFFEE_BLAST_RADIUS_PX: float = 190.0
const COFFEE_BLAST_DAMAGE: float = 95.0
const COFFEE_WINDUP_SEC: float = 0.65
const COFFEE_RESPAWN_SEC: float = 20.0

const PORTAL_TRIGGER_RADIUS_PX: float = 58.0
const PORTAL_COOLDOWN_SEC: float = 3.5

const BOUNCE_TRIGGER_RADIUS_PX: float = 62.0
const BOUNCE_BLAST_RADIUS_PX: float = 185.0
const BOUNCE_BLAST_DAMAGE: float = 85.0
const BOUNCE_COOLDOWN_SEC: float = 5.5

signal prop_triggered(prop: StageInteractiveProp, summary: String)

var kind: PropKind = PropKind.COFFEE_BOMB
var paired_portal: StageInteractiveProp = null
var cooldown_remaining: float = 0.0
var windup_remaining: float = 0.0
var portal_accent: Color = Color(0.24, 0.94, 1.0, 1.0)

var _player: PlayerController = null
var _enemies_container: Node2D = null
var _phase: float = 0.0

func _ready() -> void:
	z_index = 20
	queue_redraw()

func setup(
	p_kind: PropKind,
	p_player: PlayerController,
	p_enemies_container: Node2D,
	p_accent: Color = Color(0.24, 0.94, 1.0, 1.0)
) -> void:
	kind = p_kind
	_player = p_player
	_enemies_container = p_enemies_container
	portal_accent = p_accent
	cooldown_remaining = 0.0
	windup_remaining = 0.0
	queue_redraw()

func is_ready() -> bool:
	return cooldown_remaining <= 0.001 and windup_remaining <= 0.001

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_prop(dt)

## 按战斗逻辑时间步长推进机关状态与交互判定（实机与测试共用）。
func step_prop(combat_delta: float) -> bool:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0:
		return false
	_phase += dt * 4.5
	var triggered_now: bool = false

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(cooldown_remaining - dt, 0.0)
		queue_redraw()
		return false

	if kind == PropKind.COFFEE_BOMB and windup_remaining > 0.0:
		windup_remaining = maxf(windup_remaining - dt, 0.0)
		queue_redraw()
		if windup_remaining <= 0.001:
			_detonate_coffee_bomb()
			triggered_now = true
		return triggered_now

	if _player != null and is_instance_valid(_player) and not _player.is_dead:
		var dist: float = _player.global_position.distance_to(global_position)
		match kind:
			PropKind.COFFEE_BOMB:
				if dist <= COFFEE_TRIGGER_RADIUS_PX:
					windup_remaining = COFFEE_WINDUP_SEC
					AudioManager.play_sfx(&"sfx_ui_click", 0.08, 0.0, 0.04)
					queue_redraw()
			PropKind.FIBER_PORTAL:
				if dist <= PORTAL_TRIGGER_RADIUS_PX and paired_portal != null and is_instance_valid(paired_portal):
					_trigger_portal_warp()
					triggered_now = true
			PropKind.BOUNCE_PAD:
				if dist <= BOUNCE_TRIGGER_RADIUS_PX:
					_trigger_bounce_slam()
					triggered_now = true

	queue_redraw()
	return triggered_now

func _detonate_coffee_bomb() -> void:
	cooldown_remaining = COFFEE_RESPAWN_SEC
	var hits: int = _deal_aoe_damage(&"prop_coffee_bomb", COFFEE_BLAST_RADIUS_PX, COFFEE_BLAST_DAMAGE, 320.0, 40.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.2, 0.92, 0.24, 1.0), 1.55)
		VFXManager.spawn_aura_pulse(global_position, COFFEE_BLAST_RADIUS_PX, Color(2.25, 0.88, 0.20, 0.96), Color(2.1, 0.34, 0.16, 0.90), 0.42)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -34.0), "咖啡过载!", Color(1.0, 0.78, 0.24, 1.0), 26)
		VFXManager.add_camera_trauma(0.32)
		AudioManager.play_sfx(&"sfx_wpn_truck", 0.08, -2.0, 0.06)
	prop_triggered.emit(self, "☕ 引爆过载咖啡机！滚烫咖啡波重创 %d 名敌人！" % hits)

func _trigger_portal_warp() -> void:
	cooldown_remaining = PORTAL_COOLDOWN_SEC
	paired_portal.cooldown_remaining = PORTAL_COOLDOWN_SEC
	var origin: Vector2 = _player.global_position
	var dest: Vector2 = paired_portal.global_position + Vector2(0.0, 12.0)
	_player.global_position = dest
	_player.grant_shield_invuln(0.35)
	_player.apply_vent_speed_boost(1.25, 1.30)
	if is_inside_tree():
		VFXManager.spawn_aura_pulse(origin, 96.0, portal_accent, Color(0.82, 0.42, 1.0, 0.90), 0.32)
		VFXManager.spawn_aura_pulse(dest, 112.0, portal_accent, Color(0.36, 1.0, 0.88, 0.94), 0.36)
		VFXManager.spawn_comic_pop(dest + Vector2(0.0, -40.0), "光纤闪现!", portal_accent, 24)
		AudioManager.play_sfx(&"sfx_dash", 0.08, 1.0, 0.04)
	prop_triggered.emit(self, "🌀 穿越光纤传送门！获得短暂无敌与移速 +25%！")

func _trigger_bounce_slam() -> void:
	cooldown_remaining = BOUNCE_COOLDOWN_SEC
	_player.grant_shield_invuln(0.45)
	_player.apply_vent_speed_boost(1.20, 1.40)
	var hits: int = _deal_aoe_damage(&"prop_bounce_pad", BOUNCE_BLAST_RADIUS_PX, BOUNCE_BLAST_DAMAGE, 420.0, 55.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.35, 1.82, 0.24, 1.0), 1.50)
		VFXManager.spawn_aura_pulse(global_position, BOUNCE_BLAST_RADIUS_PX, Color(2.35, 1.85, 0.26, 0.96), Color(2.25, 0.36, 0.78, 0.90), 0.40)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -42.0), "蹦床重砸!", Color(1.0, 0.90, 0.28, 1.0), 28)
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 1.5, 0.05)
	prop_triggered.emit(self, "🎪 触发电音蹦床跃起震荡！击飞 %d 名敌人并削减 Boss 心态！" % hits)

func _deal_aoe_damage(source_id: StringName, radius_px: float, dmg: float, knockback: float, stagger_bonus: float) -> int:
	if _enemies_container == null or not is_instance_valid(_enemies_container):
		return 0
	var hits: int = 0
	for child: Node in _enemies_container.get_children():
		if child is EnemyBase and (child as EnemyBase).is_alive():
			var e: EnemyBase = child as EnemyBase
			var diff: Vector2 = e.global_position - global_position
			var dist: float = diff.length()
			if dist <= radius_px + e.get_hit_radius_px():
				var ctx: AttackContext = DamagePipeline.create_environmental_context(source_id, dmg)
				DamagePipeline.process_damage(ctx, e, 1.0, 1.0)
				if e.is_alive():
					var dir: Vector2 = (diff / dist) if dist > 0.01 else Vector2.RIGHT
					e.apply_knockback(dir * knockback)
					if stagger_bonus > 0.0:
						e.add_stagger_damage(stagger_bonus)
				hits += 1
	return hits

func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_phase)
	match kind:
		PropKind.COFFEE_BOMB:
			if cooldown_remaining > 0.0:
				var ratio: float = clampf(1.0 - cooldown_remaining / COFFEE_RESPAWN_SEC, 0.0, 1.0)
				draw_circle(Vector2.ZERO, 28.0, Color(0.10, 0.08, 0.14, 0.45))
				draw_arc(Vector2.ZERO, 28.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.95, 0.58, 0.20, 0.55), 3.0, true)
				return
			if windup_remaining > 0.0:
				var u: float = clampf(1.0 - windup_remaining / COFFEE_WINDUP_SEC, 0.0, 1.0)
				draw_circle(Vector2.ZERO, COFFEE_BLAST_RADIUS_PX * u, Color(1.0, 0.44, 0.14, 0.24 + 0.16 * u))
				draw_arc(Vector2.ZERO, COFFEE_BLAST_RADIUS_PX, 0.0, TAU, 44, Color(2.2, 0.62, 0.18, 0.96), 3.6, true)
			draw_circle(Vector2.ZERO, 34.0, Color(0.18, 0.10, 0.06, 0.86))
			draw_arc(Vector2.ZERO, 34.0 + pulse * 3.0, 0.0, TAU, 32, Color(1.0, 0.60, 0.20, 0.88), 2.8, true)
			draw_rect(Rect2(-16.0, -18.0, 32.0, 34.0), Color(0.28, 0.18, 0.16, 0.96), true)
			draw_rect(Rect2(-16.0, -18.0, 32.0, 34.0), Color(1.0, 0.72, 0.24, 0.95), false, 2.2)
			draw_rect(Rect2(-10.0, -12.0, 20.0, 10.0), Color(1.0, 0.36, 0.16, 0.92), true)
			var f1: Font = ThemeDB.fallback_font
			draw_string(f1, Vector2(-34.0, 48.0), "☕ 过载咖啡机", HORIZONTAL_ALIGNMENT_CENTER, 68.0, 11, Color(1.0, 0.82, 0.42, 0.92))

		PropKind.FIBER_PORTAL:
			var ready_now: bool = cooldown_remaining <= 0.001
			var col: Color = portal_accent if ready_now else Color(0.32, 0.42, 0.56, 0.55)
			draw_circle(Vector2.ZERO, 48.0, Color(col.r * 0.18, col.g * 0.24, col.b * 0.32, 0.52 if ready_now else 0.26))
			draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 36, col, 3.6 if ready_now else 2.2, true)
			if ready_now:
				draw_arc(Vector2.ZERO, 32.0, _phase * 1.4, _phase * 1.4 + PI * 1.3, 24, Color(1.0, 1.0, 1.0, 0.85), 2.6, true)
				draw_arc(Vector2.ZERO, 20.0, -_phase * 1.8, -_phase * 1.8 + PI * 1.2, 20, col.lightened(0.28), 2.2, true)
			else:
				var pr: float = clampf(1.0 - cooldown_remaining / PORTAL_COOLDOWN_SEC, 0.0, 1.0)
				draw_arc(Vector2.ZERO, 34.0, -PI * 0.5, -PI * 0.5 + TAU * pr, 28, portal_accent, 3.2, true)
			var f2: Font = ThemeDB.fallback_font
			draw_string(f2, Vector2(-34.0, 62.0), "🌀 光纤传送门", HORIZONTAL_ALIGNMENT_CENTER, 68.0, 11, Color(0.68, 0.96, 1.0, 0.90))

		PropKind.BOUNCE_PAD:
			var ready_b: bool = cooldown_remaining <= 0.001
			var bcol: Color = Color(1.0, 0.82, 0.22, 0.96) if ready_b else Color(0.46, 0.38, 0.24, 0.52)
			draw_circle(Vector2.ZERO, 48.0, Color(0.24, 0.16, 0.04, 0.62 if ready_b else 0.28))
			draw_arc(Vector2.ZERO, 46.0 + (pulse * 4.0 if ready_b else 0.0), 0.0, TAU, 36, bcol, 3.8 if ready_b else 2.0, true)
			draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, Color(1.0, 0.34, 0.72, 0.85 if ready_b else 0.32), 2.6, true)
			if not ready_b:
				var br: float = clampf(1.0 - cooldown_remaining / BOUNCE_COOLDOWN_SEC, 0.0, 1.0)
				draw_arc(Vector2.ZERO, 38.0, -PI * 0.5, -PI * 0.5 + TAU * br, 28, Color(1.0, 0.84, 0.24, 0.82), 3.0, true)
			var f3: Font = ThemeDB.fallback_font
			draw_string(f3, Vector2(-34.0, 62.0), "🎪 电音蹦床", HORIZONTAL_ALIGNMENT_CENTER, 68.0, 11, Color(1.0, 0.90, 0.42, 0.94))

class_name StageInteractiveProp
extends Node2D
## 三关差异化可交互战术场地机关与功能建筑（打破大平地纯绕圈，赋予每张地图独特战术博弈）：
## - 一关 COFFEE_BOMB（过载咖啡机）：靠近触发 0.65s 过载预警 -> 爆出 190px 滚烫火圈重创敌群，20s 后刷新；
## - 二关 FIBER_PORTAL（成对光纤传送门）：踩入瞬移至配对传送门 + 1.3s 移速 +25% + 0.35s 传送无敌，3.5s 冷却；
## - 一关 BOUNCE_PAD（电音弹跳蹦床）：踩上 0.45s 凌空无敌越弹幕 + 落地猛砸 185px 炽金冲击波并大幅削减 Boss 心态条；
## - 三关《赛博春节不夜城》四大特色功能建筑：
##   * FIRECRACKER_SHRINE（🏮 迎春炮仗坊）：点燃 340px 连环震天鞭炮，清屏敌方弹幕 + 高额爆炸与击退（12s CD）；
##   * FORTUNE_PAGODA（⛩ 财神聚宝阁）：赐福 +22 金币 + 全图经验磁吸 + 6s 武器伤害 +30%（16s CD）；
##   * DUMPLING_STALL（🥟 团圆饺子铺）：恢复 28% 生命 + 2.5s 护盾无敌 + 热气推开四周小怪（18s CD）；
##   * LION_DRUM_STAGE（🥁 醒狮战鼓台）：420px 震天鼓浪重击 Boss/精英失衡条 + 6s 移速/攻速双 +25%（15s CD）。

enum PropKind {
	COFFEE_BOMB = 0,
	FIBER_PORTAL = 1,
	BOUNCE_PAD = 2,
	FIRECRACKER_SHRINE = 3,
	FORTUNE_PAGODA = 4,
	DUMPLING_STALL = 5,
	LION_DRUM_STAGE = 6,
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

const NEW_YEAR_TRIGGER_RADIUS_PX: float = 76.0
const FIRECRACKER_SHRINE_BLAST_RADIUS_PX: float = 340.0
const FIRECRACKER_SHRINE_DAMAGE: float = 145.0
const FIRECRACKER_SHRINE_COOLDOWN_SEC: float = 12.0

const FORTUNE_PAGODA_GOLD: int = 22
const FORTUNE_PAGODA_DMG_BONUS: float = 0.30
const FORTUNE_PAGODA_BUFF_SEC: float = 6.0
const FORTUNE_PAGODA_COOLDOWN_SEC: float = 16.0

const DUMPLING_STALL_HEAL_RATIO: float = 0.28
const DUMPLING_STALL_SHIELD_SEC: float = 2.5
const DUMPLING_STALL_STEAM_RADIUS_PX: float = 185.0
const DUMPLING_STALL_COOLDOWN_SEC: float = 18.0

const LION_DRUM_RADIUS_PX: float = 420.0
const LION_DRUM_DAMAGE: float = 92.0
const LION_DRUM_STAGGER: float = 95.0
const LION_DRUM_BUFF_SEC: float = 6.0
const LION_DRUM_COOLDOWN_SEC: float = 15.0

signal prop_triggered(prop: StageInteractiveProp, summary: String)

var kind: PropKind = PropKind.COFFEE_BOMB
var paired_portal: StageInteractiveProp = null
var cooldown_remaining: float = 0.0
var windup_remaining: float = 0.0
var portal_accent: Color = Color(0.24, 0.94, 1.0, 1.0)

var _player: PlayerController = null
var _enemies_container: Node2D = null
var _run_state: RunState = null
var _level_up_manager: LevelUpManager = null
var _weapon_controller: WeaponController = null
var _hazards_container: Node2D = null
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

## 绑定单局经济、升级磁吸、武器增幅与弹幕容器服务（供春节不夜城四大特色功能建筑联动）。
func bind_arena_services(
	p_run_state: RunState,
	p_level_up_manager: LevelUpManager,
	p_weapon_controller: WeaponController,
	p_hazards_container: Node2D
) -> void:
	_run_state = p_run_state
	_level_up_manager = p_level_up_manager
	_weapon_controller = p_weapon_controller
	_hazards_container = p_hazards_container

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
			PropKind.FIRECRACKER_SHRINE:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_firecracker_shrine()
					triggered_now = true
			PropKind.FORTUNE_PAGODA:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_fortune_pagoda()
					triggered_now = true
			PropKind.DUMPLING_STALL:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_dumpling_stall()
					triggered_now = true
			PropKind.LION_DRUM_STAGE:
				if dist <= NEW_YEAR_TRIGGER_RADIUS_PX:
					_trigger_lion_drum_stage()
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

func _trigger_firecracker_shrine() -> void:
	cooldown_remaining = FIRECRACKER_SHRINE_COOLDOWN_SEC
	var hits: int = _deal_aoe_damage(&"prop_firecracker_shrine", FIRECRACKER_SHRINE_BLAST_RADIUS_PX, FIRECRACKER_SHRINE_DAMAGE, 440.0, 65.0)
	var cleared_bullets: int = _clear_enemy_bullets_in_radius(FIRECRACKER_SHRINE_BLAST_RADIUS_PX)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.45, 0.56, 0.22, 1.0), 1.85)
		VFXManager.spawn_aura_pulse(global_position, FIRECRACKER_SHRINE_BLAST_RADIUS_PX, Color(2.35, 0.34, 0.22, 0.96), Color(2.40, 1.88, 0.32, 0.92), 0.46)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "噼里啪啦! 岁岁平安!", Color(1.0, 0.84, 0.26, 1.0), 28)
		VFXManager.add_camera_trauma(0.28)
		AudioManager.play_sfx(&"sfx_hit_super_crit", 0.08, 0.5, 0.05)
	prop_triggered.emit(self, "🏮 点燃迎春炮仗坊！连环炮震创 %d 名敌人并震碎 %d 枚弹幕！" % [hits, cleared_bullets])

func _trigger_fortune_pagoda() -> void:
	cooldown_remaining = FORTUNE_PAGODA_COOLDOWN_SEC
	var gold_gain: int = FORTUNE_PAGODA_GOLD
	if _level_up_manager != null:
		gold_gain = maxi(int(roundf(float(FORTUNE_PAGODA_GOLD) * maxf(_level_up_manager.gold_gain_multiplier, 0.1))), FORTUNE_PAGODA_GOLD)
	if _run_state != null:
		_run_state.gold += gold_gain
	var pulled: int = _level_up_manager.magnetize_all_orbs() if _level_up_manager != null else 0
	if _weapon_controller != null:
		_weapon_controller.apply_temp_damage_boost(FORTUNE_PAGODA_DMG_BONUS, FORTUNE_PAGODA_BUFF_SEC)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.40, 1.98, 0.36, 1.0), 1.65)
		VFXManager.spawn_aura_pulse(global_position, 240.0, Color(2.45, 1.96, 0.32, 0.96), Color(2.20, 0.42, 0.24, 0.86), 0.44)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "恭喜发财! +%dG" % gold_gain, Color(1.0, 0.90, 0.30, 1.0), 28)
		AudioManager.play_sfx(&"sfx_level_up", 0.06, 0.2, 0.04)
	prop_triggered.emit(self, "⛩ 财神聚宝阁赐福！+%d 金币 · 磁吸 %d 颗经验 · 6s 伤害 +30%%！" % [gold_gain, pulled])

func _trigger_dumpling_stall() -> void:
	cooldown_remaining = DUMPLING_STALL_COOLDOWN_SEC
	var heal_amt: float = _player.max_hp * DUMPLING_STALL_HEAL_RATIO
	_player.heal(heal_amt)
	_player.grant_shield_invuln(DUMPLING_STALL_SHIELD_SEC)
	var pushed: int = _deal_aoe_damage(&"prop_dumpling_stall", DUMPLING_STALL_STEAM_RADIUS_PX, 28.0, 380.0, 20.0)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(1.45, 2.25, 1.25, 1.0), 1.45)
		VFXManager.spawn_aura_pulse(global_position, DUMPLING_STALL_STEAM_RADIUS_PX, Color(0.45, 2.15, 1.12, 0.92), Color(2.40, 1.95, 0.65, 0.88), 0.42)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "吃饺子回血! 无敌2.5s", Color(0.42, 1.0, 0.68, 1.0), 26)
		AudioManager.play_sfx(&"sfx_level_up", 0.08, -1.0, 0.04)
	prop_triggered.emit(self, "🥟 团圆饺子铺开锅！回复 %.0f HP + 2.5s 暖气护盾（推开 %d 怪）！" % [heal_amt, pushed])

func _trigger_lion_drum_stage() -> void:
	cooldown_remaining = LION_DRUM_COOLDOWN_SEC
	var hits: int = _deal_aoe_damage(&"prop_lion_drum", LION_DRUM_RADIUS_PX, LION_DRUM_DAMAGE, 460.0, LION_DRUM_STAGGER)
	_player.apply_vent_speed_boost(1.25, LION_DRUM_BUFF_SEC)
	if _weapon_controller != null:
		_weapon_controller.apply_temp_attack_speed_boost(0.25, LION_DRUM_BUFF_SEC)
	if is_inside_tree():
		VFXManager.spawn_hit_spark(global_position, Color(2.45, 1.62, 0.24, 1.0), 1.75)
		VFXManager.spawn_aura_pulse(global_position, LION_DRUM_RADIUS_PX, Color(2.40, 1.76, 0.26, 0.96), Color(2.30, 0.28, 0.24, 0.92), 0.48)
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "咚咚锵! 醒狮振奋!", Color(1.0, 0.84, 0.24, 1.0), 28)
		VFXManager.add_camera_trauma(0.26)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 1.5, 0.05)
	prop_triggered.emit(self, "🥁 擂响醒狮战鼓台！震退 %d 怪重创 Boss 失衡 + 6s 移速/攻速双 +25%%！" % hits)

func _clear_enemy_bullets_in_radius(radius_px: float) -> int:
	var cleared: int = 0
	var r_sq: float = radius_px * radius_px
	if _hazards_container != null and is_instance_valid(_hazards_container):
		var snapshot: Array[Node] = _hazards_container.get_children()
		for child: Node in snapshot:
			if child is HazardBase and is_instance_valid(child):
				var hz: HazardBase = child as HazardBase
				if hz.is_contact_hazard or not hz.visible:
					continue
				if hz.global_position.distance_squared_to(global_position) <= r_sq:
					cleared += 1
					if PoolManager.is_managed_node(hz):
						PoolManager.release_node(hz)
					else:
						hz.queue_free()
	return cleared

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

		PropKind.FIRECRACKER_SHRINE:
			_draw_new_year_building(
				pulse,
				FIRECRACKER_SHRINE_COOLDOWN_SEC,
				Color(1.0, 0.28, 0.20, 1.0),
				Color(1.0, 0.82, 0.26, 1.0),
				"【迎春炮仗坊】",
				"清弹幕 · 连环爆破"
			)

		PropKind.FORTUNE_PAGODA:
			_draw_new_year_building(
				pulse,
				FORTUNE_PAGODA_COOLDOWN_SEC,
				Color(1.0, 0.84, 0.24, 1.0),
				Color(1.0, 0.32, 0.24, 1.0),
				"【财神聚宝阁】",
				"+金币 · 吸经验 · +30%伤"
			)

		PropKind.DUMPLING_STALL:
			_draw_new_year_building(
				pulse,
				DUMPLING_STALL_COOLDOWN_SEC,
				Color(0.36, 0.98, 0.62, 1.0),
				Color(1.0, 0.86, 0.36, 1.0),
				"【团圆饺子铺】",
				"+28%血 · 2.5s无敌"
			)

		PropKind.LION_DRUM_STAGE:
			_draw_new_year_building(
				pulse,
				LION_DRUM_COOLDOWN_SEC,
				Color(1.0, 0.56, 0.20, 1.0),
				Color(1.0, 0.86, 0.28, 1.0),
				"【醒狮战鼓台】",
				"破防鼓浪 · 双速+25%"
			)

func _draw_new_year_building(
	pulse: float,
	max_cd: float,
	primary_col: Color,
	trim_col: Color,
	title_txt: String,
	sub_txt: String
) -> void:
	var ready_now: bool = cooldown_remaining <= 0.001
	var alpha: float = 1.0 if ready_now else 0.48
	var font: Font = ThemeDB.fallback_font

	# 地面基座与发光交互圆环
	draw_circle(Vector2.ZERO, 52.0, Color(0.16, 0.04, 0.05, 0.72 * alpha))
	draw_arc(Vector2.ZERO, 52.0 + (pulse * 3.5 if ready_now else 0.0), 0.0, TAU, 36, Color(primary_col.r, primary_col.g, primary_col.b, 0.92 * alpha), 3.4 if ready_now else 2.0, true)
	if not ready_now:
		var prog: float = clampf(1.0 - cooldown_remaining / maxf(max_cd, 0.1), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 42.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, trim_col, 3.6, true)

	# 建筑本体（朱漆亭台 + 飞檐琉璃顶 + 专属图标）
	draw_rect(Rect2(-24.0, -24.0, 48.0, 36.0), Color(0.28, 0.06, 0.08, 0.95 * alpha), true)
	draw_rect(Rect2(-24.0, -24.0, 48.0, 36.0), Color(trim_col.r, trim_col.g, trim_col.b, 0.92 * alpha), false, 2.2)
	# 飞檐顶盖
	var roof: PackedVector2Array = PackedVector2Array([
		Vector2(-34.0, -22.0),
		Vector2(-18.0, -38.0),
		Vector2(18.0, -38.0),
		Vector2(34.0, -22.0),
	])
	draw_colored_polygon(roof, Color(primary_col.r * 0.72, primary_col.g * 0.34, primary_col.b * 0.24, 0.96 * alpha))
	var roof_edge: PackedVector2Array = roof.duplicate()
	roof_edge.append(roof[0])
	draw_polyline(roof_edge, Color(trim_col.r, trim_col.g, trim_col.b, 0.96 * alpha), 2.2, true)

	# 各建筑中心辨识纹章
	match kind:
		PropKind.FIRECRACKER_SHRINE:
			for fx: float in [-9.0, 0.0, 9.0]:
				draw_rect(Rect2(fx - 3.0, -16.0, 6.0, 22.0), Color(1.0, 0.22, 0.18, alpha), true)
				draw_rect(Rect2(fx - 3.0, -16.0, 6.0, 3.5), Color(1.0, 0.86, 0.28, alpha), true)
		PropKind.FORTUNE_PAGODA:
			draw_circle(Vector2(0.0, -5.0), 12.0, Color(1.0, 0.84, 0.24, alpha))
			draw_rect(Rect2(-4.0, -9.0, 8.0, 8.0), Color(0.28, 0.06, 0.08, alpha), true)
		PropKind.DUMPLING_STALL:
			draw_circle(Vector2(0.0, -4.0), 13.0, Color(0.96, 0.94, 0.84, alpha))
			draw_arc(Vector2(0.0, -4.0), 13.0, PI, TAU, 14, Color(0.34, 0.98, 0.62, alpha), 2.4, true)
		PropKind.LION_DRUM_STAGE:
			draw_circle(Vector2(0.0, -5.0), 14.0, Color(0.92, 0.18, 0.16, alpha))
			draw_circle(Vector2(0.0, -5.0), 9.5, Color(1.0, 0.90, 0.66, alpha))
			draw_arc(Vector2(0.0, -5.0), 14.0, 0.0, TAU, 18, Color(1.0, 0.84, 0.26, alpha), 2.2, true)

	# 建筑文字底座暗条，提升战斗中清晰可读性
	draw_rect(Rect2(-64.0, 44.0, 128.0, 32.0), Color(0.08, 0.02, 0.03, 0.78 * alpha), true)
	draw_string(font, Vector2(-64.0, 57.0), title_txt, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 13, Color(trim_col.r, trim_col.g, trim_col.b, 0.99 * alpha))
	var bottom_txt: String = sub_txt if ready_now else ("充能 %.0fs" % ceilf(cooldown_remaining))
	draw_string(font, Vector2(-72.0, 72.0), bottom_txt, HORIZONTAL_ALIGNMENT_CENTER, 144.0, 11, Color(0.98, 0.96, 0.90, 0.92 * alpha))

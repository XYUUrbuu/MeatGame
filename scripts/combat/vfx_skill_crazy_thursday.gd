class_name SkillCrazyThursdayEntity
extends Node2D
## 《疯狂星期四 · V 我 50》（S22_CRAZY_THURSDAY）空投全家桶交互箱与四大狂欢奖励实体：
## - 停留 18s、拾取半径 88px，场上最多同时存在 1 个；
## - 主角触碰且金币 ≥ 50：扣除 50 金币，随机触发 1 项强力大奖（炸鸡流星雨 / 全家桶续命 / 疯狂暴击时刻 / 白嫖盲盒）；
## - 主角触碰且金币 < 50：不扣金币，触发「穷鬼免单」安慰小爆炸（击退 + 中等伤害 + 掉落 25 金币）。

const SOURCE_ID: StringName = &"S22_CRAZY_THURSDAY"
const GOLD_COST: int = 50
const CONSOLATION_GOLD: int = 25
const LIFETIME_SEC: float = 18.0
const PICKUP_RADIUS_PX: float = 88.0
const CONSOLATION_RADIUS_PX: float = 185.0
const CONSOLATION_DAMAGE: float = 48.0
const CONSOLATION_KNOCKBACK: float = 280.0
const METEOR_RADIUS_PX: float = 115.0
const METEOR_BASE_DAMAGE: float = 38.0
const METEOR_INTERVAL_SEC: float = 0.08
const CRIT_BUFF_BONUS: float = 0.35
const ATTACK_SPEED_BUFF_BONUS: float = 0.25
const CRIT_BUFF_DURATION_SEC: float = 6.5
const HEAL_RATIO: float = 0.35
const SHIELD_DURATION_SEC: float = 8.0

enum RewardKind {
	NONE = -1,
	CHICKEN_METEOR = 0,
	BUCKET_HEAL = 1,
	CRAZY_CRIT = 2,
	FREE_RELIC = 3,
	CONSOLATION_FREEBIE = 4,
}

signal picked_up(reward_kind: int, gold_spent: int, banner_text: String)
signal meteor_impacted(pos: Vector2, hit_count: int)
signal expired()

var skill_level: int = 1
var meteor_count: int = 12
var shield_amount: float = 30.0
var damage_multiplier: float = 1.0
var crit_chance: float = 0.10

var _player: PlayerController = null
var _weapon_controller: Node = null
var _level_up_manager: Node = null
var _run_state: RunState = null
var _elapsed: float = 0.0
var _crate_active: bool = true
var _triggered_reward: int = RewardKind.NONE
var _meteors_remaining: int = 0
var _meteor_timer: float = 0.0
var _meteor_hits_total: int = 0
var _meteor_bursts: Array[Dictionary] = []
var _post_fx_timer: float = 0.0
var _finished: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func configure(
	p_world_pos: Vector2,
	p_player: PlayerController,
	p_weapon_controller: Node,
	p_level_up_manager: Node,
	p_run_state: RunState,
	p_level: int,
	p_meteor_count: int,
	p_shield_amount: float,
	p_damage_multiplier: float = 1.0,
	p_crit_chance: float = 0.10
) -> void:
	global_position = p_world_pos
	_player = p_player
	_weapon_controller = p_weapon_controller
	_level_up_manager = p_level_up_manager
	_run_state = p_run_state
	skill_level = clampi(p_level, 1, 3)
	meteor_count = clampi(p_meteor_count, 8, 24)
	shield_amount = maxf(p_shield_amount, 20.0)
	damage_multiplier = maxf(p_damage_multiplier, 0.1)
	crit_chance = maxf(p_crit_chance, 0.0)
	z_index = 60
	_rng.randomize()

func set_rng_seed(seed_val: int) -> void:
	_rng.seed = seed_val

func _ready() -> void:
	if is_inside_tree():
		VFXManager.spawn_comic_pop(
			global_position + Vector2(0.0, -52.0),
			"V我50 全家桶空投!",
			Color(1.0, 0.86, 0.24, 1.0),
			24
		)
	queue_redraw()

func _exit_tree() -> void:
	_player = null
	_weapon_controller = null
	_level_up_manager = null
	_run_state = null
	_meteor_bursts.clear()

func _process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var dt: float = TimeManager.get_combat_delta(real_delta)
	if dt <= 0.0:
		return
	step_crazy_thursday(dt)

## 推进空投停留检测、主角触碰拾取与炸鸡流星雨结算（实机与单测共用）。
func step_crazy_thursday(dt: float) -> void:
	if _finished or dt <= 0.0:
		return
	_elapsed += dt

	# 刷新炸鸡流星爆炸视觉残留
	var next_bursts: Array[Dictionary] = []
	for b: Dictionary in _meteor_bursts:
		var rem: float = float(b["rem"]) - dt
		if rem > 0.0:
			b["rem"] = rem
			next_bursts.append(b)
	_meteor_bursts = next_bursts

	if _crate_active:
		if _player != null and is_instance_valid(_player) and not _player.is_dead:
			if global_position.distance_to(_player.global_position) <= PICKUP_RADIUS_PX:
				trigger_pickup(-1)
				return
		if _elapsed >= LIFETIME_SEC:
			_crate_active = false
			_finished = true
			expired.emit()
			queue_free()
			return
		queue_redraw()
		return

	# 空投已拾取：处理炸鸡流星雨分帧轰炸与收尾淡出
	if _meteors_remaining > 0:
		_meteor_timer -= dt
		while _meteors_remaining > 0 and _meteor_timer <= 0.0:
			_drop_one_chicken_meteor()
			_meteors_remaining -= 1
			_meteor_timer += METEOR_INTERVAL_SEC
		queue_redraw()
		return

	_post_fx_timer -= dt
	if _post_fx_timer <= 0.0 and _meteor_bursts.is_empty():
		_finished = true
		queue_free()
		return
	queue_redraw()

## 立即结算空投箱拾取（forced_reward_index 0..3 用于确定性单测；默认 -1 随机抽取）。
func trigger_pickup(forced_reward_index: int = -1) -> int:
	if not _crate_active:
		return _triggered_reward
	_crate_active = false
	var current_gold: int = _run_state.gold if _run_state != null else 0

	if current_gold >= GOLD_COST:
		if _run_state != null:
			_run_state.gold -= GOLD_COST
		var reward_idx: int = forced_reward_index if (forced_reward_index >= 0 and forced_reward_index <= 3) else _rng.randi_range(0, 3)
		_triggered_reward = reward_idx
		var banner_text: String = _execute_paid_reward(reward_idx)
		_show_banner_or_pop(banner_text, Color(1.0, 0.86, 0.24, 1.0))
		picked_up.emit(reward_idx, GOLD_COST, banner_text)
	else:
		_triggered_reward = RewardKind.CONSOLATION_FREEBIE
		var banner_text: String = _execute_consolation_freebie()
		_show_banner_or_pop(banner_text, Color(0.58, 0.92, 1.0, 1.0))
		picked_up.emit(RewardKind.CONSOLATION_FREEBIE, 0, banner_text)

	if _meteors_remaining <= 0:
		_post_fx_timer = 0.35
	else:
		_post_fx_timer = 0.45
	if is_inside_tree():
		var kfc_vfx: MemeShowcaseVFX = MemeShowcaseVFX.new()
		var anchor_pos: Vector2 = _player.global_position if (_player != null and is_instance_valid(_player)) else global_position
		if kfc_vfx.configure(&"S22_CRAZY_THURSDAY", _player, anchor_pos, skill_level, _player != null and is_instance_valid(_player), false):
			var host: Node = get_parent() if get_parent() != null else self
			host.add_child(kfc_vfx)
		else:
			kfc_vfx.free()
	queue_redraw()
	return _triggered_reward

func is_crate_active() -> bool:
	return _crate_active

func get_triggered_reward() -> int:
	return _triggered_reward

func get_meteors_remaining() -> int:
	return _meteors_remaining

func get_meteor_hits_total() -> int:
	return _meteor_hits_total

func _execute_paid_reward(reward_idx: int) -> String:
	match reward_idx:
		RewardKind.CHICKEN_METEOR:
			_meteors_remaining = meteor_count
			_meteor_timer = 0.0
			# 立即落下首波 1 发，保证反馈零延迟
			if _meteors_remaining > 0:
				_drop_one_chicken_meteor()
				_meteors_remaining -= 1
				_meteor_timer = METEOR_INTERVAL_SEC
			return "🍗 疯狂星期四 · 炸鸡流星雨！%d 发高伤轰炸降临！" % meteor_count
		RewardKind.BUCKET_HEAL:
			var healed: float = 0.0
			if _player != null and is_instance_valid(_player) and not _player.is_dead:
				healed = _player.heal(_player.max_hp * HEAL_RATIO)
				_player.add_temp_shield(shield_amount, SHIELD_DURATION_SEC)
			if is_inside_tree():
				VFXManager.spawn_aura_pulse(global_position, 140.0, Color(0.36, 2.15, 0.92, 0.94), Color(2.25, 1.88, 0.34, 0.90), 0.40)
				AudioManager.play_sfx(&"sfx_skill_love_shield", 0.05, 0.5, 0.06)
			return "🍗 全家桶续命！回复 %.0f 生命 + %.0f 临时护盾！" % [healed, shield_amount]
		RewardKind.CRAZY_CRIT:
			if _player != null and is_instance_valid(_player) and not _player.is_dead:
				_player.apply_temp_crit_boost(CRIT_BUFF_BONUS, CRIT_BUFF_DURATION_SEC)
			if _weapon_controller != null and is_instance_valid(_weapon_controller) and _weapon_controller.has_method(&"apply_temp_attack_speed_boost"):
				_weapon_controller.call(&"apply_temp_attack_speed_boost", ATTACK_SPEED_BUFF_BONUS, CRIT_BUFF_DURATION_SEC)
			if is_inside_tree():
				VFXManager.spawn_aura_pulse(global_position, 155.0, Color(2.25, 0.36, 0.68, 0.94), Color(2.35, 1.82, 0.28, 0.90), 0.42)
				AudioManager.play_sfx(&"sfx_weapon_evolve", 0.04, 0.5, 0.08)
			return "🔥 疯狂暴击时刻！6.5 秒暴击率 +35% · 攻速 +25%！"
		RewardKind.FREE_RELIC:
			var granted_name: String = _grant_random_normal_relic()
			if is_inside_tree():
				VFXManager.spawn_aura_pulse(global_position, 150.0, Color(0.36, 1.98, 2.35, 0.94), Color(2.25, 1.88, 0.32, 0.90), 0.42)
				AudioManager.play_sfx(&"sfx_level_up", 0.04, 0.5, 0.06)
			if granted_name.is_empty():
				if _run_state != null:
					_run_state.gold += 80
				return "🎁 白嫖盲盒：全遗物已满级，折现 +80 金币！"
			return "🎁 白嫖盲盒开出遗物：【%s】！" % granted_name
	return "🍗 疯狂星期四 V 我 50！"

func _execute_consolation_freebie() -> String:
	var blast_pos: Vector2 = _player.global_position if (_player != null and is_instance_valid(_player)) else global_position
	var dmg: float = CONSOLATION_DAMAGE * damage_multiplier
	if is_inside_tree():
		var ctx: AttackContext = DamagePipeline.create_primary_context(
			SOURCE_ID,
			dmg,
			crit_chance,
			DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
			true
		)
		var nearby: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), blast_pos, CONSOLATION_RADIUS_PX + 36.0)
		for eb: EnemyBase in nearby:
			if eb == null or not is_instance_valid(eb) or not eb.is_alive():
				continue
			var delta_v: Vector2 = eb.global_position - blast_pos
			var dist: float = delta_v.length()
			if dist > CONSOLATION_RADIUS_PX + eb.get_hit_radius_px():
				continue
			var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
			if res.accepted:
				var push_dir: Vector2 = (delta_v / dist) if dist > 1.0 else Vector2.RIGHT
				eb.apply_knockback(push_dir * CONSOLATION_KNOCKBACK)
		VFXManager.spawn_aura_pulse(blast_pos, CONSOLATION_RADIUS_PX, Color(1.95, 1.56, 0.36, 0.90), Color(0.42, 1.85, 2.25, 0.86), 0.36)
		AudioManager.play_sfx(&"sfx_wpn_muyu", 0.06, 0.0, 0.06)
	if _run_state != null:
		_run_state.gold += CONSOLATION_GOLD
	return "💸 穷鬼免单！安慰小爆破并掉落 +%d 金币！" % CONSOLATION_GOLD

func _drop_one_chicken_meteor() -> void:
	if not is_inside_tree():
		return
	var anchor: Vector2 = _player.global_position if (_player != null and is_instance_valid(_player)) else global_position
	var candidates: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), anchor, 720.0)
	var impact_pos: Vector2 = anchor + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(90.0, 340.0)
	if not candidates.is_empty():
		var picked_enemy: EnemyBase = candidates[_rng.randi_range(0, candidates.size() - 1)]
		if picked_enemy != null and is_instance_valid(picked_enemy):
			impact_pos = picked_enemy.global_position + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-24.0, 24.0))

	var dmg: float = METEOR_BASE_DAMAGE * damage_multiplier
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		SOURCE_ID,
		dmg,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var targets: Array[EnemyBase] = EnemyBase.query_nearby_enemies(get_tree(), impact_pos, METEOR_RADIUS_PX + 36.0)
	var hits: int = 0
	for eb: EnemyBase in targets:
		if eb == null or not is_instance_valid(eb) or not eb.is_alive():
			continue
		if impact_pos.distance_to(eb.global_position) > METEOR_RADIUS_PX + eb.get_hit_radius_px():
			continue
		var res: DamagePipeline.DamageResult = DamagePipeline.process_damage(ctx, eb)
		if res.accepted:
			hits += 1
	_meteor_hits_total += hits
	_meteor_bursts.append({
		"pos": impact_pos,
		"rem": 0.34,
	})
	VFXManager.spawn_hit_spark(impact_pos, Color(2.25, 1.42, 0.24, 1.0), 1.25)
	VFXManager.spawn_aura_pulse(impact_pos, METEOR_RADIUS_PX, Color(2.25, 1.18, 0.22, 0.88), Color(2.15, 0.36, 0.28, 0.84), 0.28)
	meteor_impacted.emit(impact_pos, hits)

func _grant_random_normal_relic() -> String:
	if _level_up_manager == null or not is_instance_valid(_level_up_manager):
		return ""
	if not _level_up_manager.has_method(&"get_relic_pool"):
		return ""
	var pool_var: Variant = _level_up_manager.call(&"get_relic_pool")
	if not (pool_var is Array):
		return ""
	var eligible: Array[RelicData] = []
	for item_var: Variant in (pool_var as Array):
		if not (item_var is RelicData):
			continue
		var r: RelicData = item_var as RelicData
		if r == null or r.id == &"":
			continue
		var id_str: String = String(r.id)
		# 普通遗物以 R 开头（排除 S* 自动绝技）
		if not id_str.begins_with("R"):
			continue
		var cur_s: int = int(_level_up_manager.call(&"get_relic_stacks", r.id))
		if cur_s < maxi(r.max_stacks, 1):
			eligible.append(r)
	if eligible.is_empty():
		return ""
	var chosen: RelicData = eligible[_rng.randi_range(0, eligible.size() - 1)]
	_level_up_manager.call(&"grant_relic_by_id", chosen.id)
	return chosen.display_name if not chosen.display_name.is_empty() else String(chosen.id)

func _show_banner_or_pop(text: String, accent: Color) -> void:
	if not is_inside_tree():
		return
	var pop_pos: Vector2 = (_player.global_position if (_player != null and is_instance_valid(_player)) else global_position) + Vector2(0.0, -76.0)
	VFXManager.spawn_comic_pop(pop_pos, text, accent, 26)
	var parent_node: Node = get_parent()
	if parent_node != null:
		var hud: Node = parent_node.get_node_or_null("CombatHUD")
		if hud != null and hud.has_method(&"show_banner"):
			hud.call(&"show_banner", text, accent, 2.8)

func _draw() -> void:
	var op: float = VFXManager.player_vfx_opacity if VFXManager != null else 1.0
	if op <= 0.01:
		return

	# 1. 空投全家桶交互箱（霓虹金红发光桶 + 拾取范围提示圈）
	if _crate_active:
		var pulse: float = 0.5 + 0.5 * sin(_elapsed * 6.5)
		var bob_y: float = sin(_elapsed * 4.2) * 5.0
		var expire_blink: float = 1.0
		if _elapsed > LIFETIME_SEC - 3.5:
			expire_blink = 0.45 + 0.55 * absf(sin(_elapsed * 14.0))
		var a: float = op * expire_blink

		# 88px 拾取半径虚线光环
		draw_circle(Vector2.ZERO, PICKUP_RADIUS_PX, Color(1.0, 0.72, 0.18, 0.08 * a))
		draw_arc(Vector2.ZERO, PICKUP_RADIUS_PX, 0.0, TAU, 36, Color(2.15, 1.62, 0.28, (0.48 + 0.30 * pulse) * a), 2.4, true)

		# 地面阴影
		draw_set_transform(Vector2(0.0, 20.0), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 24.0, Color(0.04, 0.02, 0.06, 0.45 * a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 霓虹红白条纹「V我50」全家桶梯形桶身
		var y0: float = -22.0 + bob_y
		var y1: float = 16.0 + bob_y
		var bucket_poly: PackedVector2Array = PackedVector2Array([
			Vector2(-22.0, y0),
			Vector2(22.0, y0),
			Vector2(16.0, y1),
			Vector2(-16.0, y1),
		])
		draw_colored_polygon(bucket_poly, Color(0.96, 0.18, 0.24, 0.96 * a))
		# 白色竖条纹装饰
		draw_rect(Rect2(-12.0, y0 + 2.0, 6.0, y1 - y0 - 4.0), Color(0.98, 0.96, 0.92, 0.92 * a))
		draw_rect(Rect2(6.0, y0 + 2.0, 6.0, y1 - y0 - 4.0), Color(0.98, 0.96, 0.92, 0.92 * a))
		# 顶部金黄炸鸡堆与高亮边框
		draw_circle(Vector2(-8.0, y0 - 4.0), 9.0, Color(1.95, 1.32, 0.24, 0.96 * a))
		draw_circle(Vector2(6.0, y0 - 6.0), 10.0, Color(2.15, 1.48, 0.28, 0.96 * a))
		draw_circle(Vector2(0.0, y0 - 2.0), 8.5, Color(1.85, 1.18, 0.20, 0.96 * a))
		draw_polyline(PackedVector2Array([
			Vector2(-22.0, y0), Vector2(22.0, y0), Vector2(16.0, y1), Vector2(-16.0, y1), Vector2(-22.0, y0)
		]), Color(2.45, 2.05, 0.48, 0.96 * a), 2.6, true)
		# 全家桶上方悬浮 KFC「V我50」透明贴纸标志
		var kfc_tex: Texture2D = MemeShowcaseVFX.resolve_showcase_texture(&"S22_CRAZY_THURSDAY")
		if kfc_tex != null:
			var k_sz: float = 82.0
			var k_rect: Rect2 = Rect2(-k_sz * 0.5, y0 - k_sz * 0.88, k_sz, k_sz)
			draw_texture_rect(kfc_tex, k_rect, false, Color(1.06, 1.04, 1.02, 0.96 * a))

	# 2. 炸鸡流星雨落点爆破光环
	for b: Dictionary in _meteor_bursts:
		var u: float = clampf(float(b["rem"]) / 0.34, 0.0, 1.0)
		var lp: Vector2 = (b["pos"] as Vector2) - global_position
		draw_circle(lp, METEOR_RADIUS_PX * (1.0 - 0.35 * u), Color(2.15, 1.28, 0.22, 0.22 * u * op))
		draw_arc(lp, METEOR_RADIUS_PX * (1.15 - 0.55 * u), 0.0, TAU, 28, Color(2.35, 1.56, 0.28, 0.90 * u * op), 4.0 * u, true)

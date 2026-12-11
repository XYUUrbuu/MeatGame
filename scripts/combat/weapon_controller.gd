class_name WeaponController
extends Node
## 武器栏位自动循环、手动/自动瞄准衔接与 W01/W02 释放调度器（对齐 GDD v2.1 附录 A.1）。
##
## - W01【折叠机械太刀】：近战 135° 扇形弧光斩 + UV 溶解 HDR 刀光，暴击时发射 1 道高速穿透剑气；
## - W02【弹幕键帽冲锋枪】：高频发光 RGB 键帽弹道 + 轻量拖尾 + 枪身后坐力；
## - 所有伤害均通过 DamagePipeline 结算，自动吃满 GrazeSystem 提供的 +40% 暴击专注 Buff。

## 最大同时装备武器栏位数。
const MAX_WEAPON_SLOTS: int = 4
## 武器 ID 常量。
const WEAPON_ID_KATANA: StringName = &"W01"
const WEAPON_ID_KEYCAP_SMG: StringName = &"W02"

const _KATANA_HALF_ARC_RAD: float = 1.18
const _KATANA_POINT_BLANK_PX: float = 34.0
const _KATANA_KNOCKBACK: float = 230.0
const _KATANA_WAVE_SPEED: float = 840.0
const _KATANA_WAVE_RANGE: float = 420.0
const _KATANA_WAVE_RADIUS: float = 34.0
const _KATANA_WAVE_DAMAGE_RATIO: float = 0.75
const _KATANA_WAVE_KNOCKBACK: float = 175.0
const _SMG_BULLET_SPEED: float = 760.0
const _SMG_BULLET_RADIUS: float = 9.0
const _SMG_KNOCKBACK: float = 115.0
const _SMG_SPREAD_RAD: float = 0.035

## W02 键帽 HDR 霓虹配色轮播（避开敌方独占纯红/品红）。
const _KEYCAP_COLORS: Array[Color] = [
	Color(0.42, 2.08, 2.45, 1.0),
	Color(0.48, 2.12, 1.28, 1.0),
	Color(2.08, 1.64, 0.34, 1.0),
	Color(1.06, 0.78, 2.30, 1.0),
]

class _WeaponSlot extends RefCounted:
	var data: WeaponData = null
	var enabled: bool = true
	var cooldown_remaining: float = 0.0

## W01 暴击派生出穿透剑气时发出的本地信号（便于特效扩展与测试断言）。
signal crit_sword_wave_spawned(projectile: PlayerProjectile, parent_ctx: AttackContext)

var _player: PlayerController = null
var _slots: Array[_WeaponSlot] = []
var _katana_swing_sign: float = 1.0
var _keycap_color_index: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	ensure_projectile_pool()

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_entity_delta(_player, real_delta)
	if combat_delta <= 0.0:
		return
	step_weapons(combat_delta)

## 绑定所属主角控制器并确保玩家投射物对象池就绪。
func setup(p_player: PlayerController) -> void:
	_player = p_player
	ensure_projectile_pool()

## 确保 PoolManager 中已注册玩家投射物对象池（上限 250，对齐 SSOT）。
func ensure_projectile_pool() -> void:
	PoolManager.register_factory_pool(
		PoolManager.KEY_PLAYER_PROJECTILE,
		func() -> Node: return PlayerProjectile.new(),
		PoolManager.DEFAULT_MAX_PLAYER_PROJECTILES,
		48,
		false
	)

## 向武器栏位添加一把武器配置；超出 4 槽或重复 ID 时返回 false。
func add_weapon(data: WeaponData, enabled: bool = true) -> bool:
	if data == null or data.id == &"" or _slots.size() >= MAX_WEAPON_SLOTS:
		return false
	if _find_slot(data.id) != null:
		return false
	var slot: _WeaponSlot = _WeaponSlot.new()
	slot.data = data
	slot.enabled = enabled
	slot.cooldown_remaining = 0.0
	_slots.append(slot)
	if enabled and _player != null:
		_sync_player_held_sprite(data.id)
	return true

## 设置指定武器的启停状态（不卸载栏位，便于灰盒场按 1/2 自由组合开关）。
func set_weapon_enabled(weapon_id: StringName, enabled: bool) -> void:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null:
		return
	slot.enabled = enabled
	if enabled:
		slot.cooldown_remaining = minf(slot.cooldown_remaining, 0.05)
		_sync_player_held_sprite(weapon_id)
	else:
		var active_ids: Array[StringName] = get_enabled_weapon_ids()
		if not active_ids.is_empty():
			_sync_player_held_sprite(active_ids[0])

## 切换指定武器的开关状态并返回切换后的布尔值。
func toggle_weapon(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null:
		return false
	set_weapon_enabled(weapon_id, not slot.enabled)
	return slot.enabled

## 查询指定武器当前是否启用。
func is_weapon_enabled(weapon_id: StringName) -> bool:
	var slot: _WeaponSlot = _find_slot(weapon_id)
	return slot != null and slot.enabled

## 返回当前全部已启用武器 ID 列表。
func get_enabled_weapon_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot: _WeaponSlot in _slots:
		if slot.enabled and slot.data != null:
			ids.append(slot.data.id)
	return ids

## 复位全部已装备武器的冷却计时器。
func reset_cooldowns() -> void:
	for slot: _WeaponSlot in _slots:
		slot.cooldown_remaining = 0.0

## 按战斗逻辑时间步长推进武器冷却并自动循环触发射程内攻击（手动瞄准时支持空挥/连射）。
func step_weapons(
	combat_delta: float,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> int:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return 0
	var dt: float = maxf(combat_delta, 0.0)
	var fired_count: int = 0
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)

	for slot: _WeaponSlot in _slots:
		if not slot.enabled or slot.data == null:
			continue
		if slot.cooldown_remaining > 0.0:
			slot.cooldown_remaining = maxf(slot.cooldown_remaining - dt, 0.0)
		if slot.cooldown_remaining > 0.00001:
			continue
		if not _player.is_manual_aim_active and not _has_enemy_in_range(enemies, slot.data.range_px + 28.0):
			continue
		if _execute_slot(slot, enemies, -1.0, -1.0):
			fired_count += 1
	return fired_count

## 立即按指定武器 ID 强制释放一次（支持传入确定性暴击掷骰供单元测试验收）。
func fire_weapon_now(
	weapon_id: StringName,
	forced_crit_roll: float = -1.0,
	forced_super_crit_roll: float = -1.0,
	candidate_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false
) -> bool:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return false
	var slot: _WeaponSlot = _find_slot(weapon_id)
	if slot == null or slot.data == null:
		return false
	var enemies: Array[Node2D] = _gather_enemies(candidate_enemies, use_override_enemies)
	return _execute_slot(slot, enemies, forced_crit_roll, forced_super_crit_roll)

func _execute_slot(
	slot: _WeaponSlot,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	ensure_projectile_pool()
	var data: WeaponData = slot.data
	var raw_aps: float = 1.0 / maxf(data.base_cooldown, 0.01)
	var aps_cap: DamagePipeline.CapResolution = DamagePipeline.resolve_attack_speed_cap(raw_aps)
	var effective_cooldown: float = 1.0 / maxf(aps_cap.effective_value, 0.01)
	var scaled_damage: float = data.base_damage * aps_cap.overflow_damage_multiplier
	slot.cooldown_remaining = effective_cooldown

	var focus_bonus: float = _player.graze_system.consume_focus_crit_bonus()
	var total_crit: float = _player.get_base_crit_chance() + focus_bonus
	var origin: Vector2 = _player.weapon_pivot.global_position
	var aim_dir: Vector2 = _player.aim_direction.normalized() if _player.aim_direction.length_squared() > 0.0001 else Vector2.RIGHT

	_sync_player_held_sprite(data.id)
	if data.archetype == 0 or data.id == WEAPON_ID_KATANA:
		return _cast_katana(data, scaled_damage, total_crit, origin, aim_dir, enemies, forced_crit_roll, forced_super_crit_roll)
	return _cast_keycap_smg(data, scaled_damage, total_crit, origin, aim_dir, forced_crit_roll, forced_super_crit_roll)

func _cast_katana(
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	enemies: Array[Node2D],
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		data.id,
		damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var swing_sign: float = _katana_swing_sign
	_katana_swing_sign = -_katana_swing_sign
	var aim_angle: float = aim_dir.angle()

	if is_inside_tree():
		VFXManager.spawn_slash_arc(
			origin,
			aim_angle,
			data.range_px,
			swing_sign,
			0.19,
			_player,
			_player.weapon_pivot.position,
			ctx.attack_id
		)
		EventBus.weapon_cast.emit(data.id, origin, aim_dir)
	_player.apply_weapon_recoil(7.0, swing_sign * 1.18)

	var first_crit_target: Node2D = null
	var min_dot: float = cos(_KATANA_HALF_ARC_RAD)
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var enemy_radius: float = float(enemy.call(&"get_hit_radius_px")) if enemy.has_method(&"get_hit_radius_px") else 18.0
		var to_enemy: Vector2 = enemy.global_position - origin
		var dist: float = to_enemy.length()
		if dist > data.range_px + enemy_radius:
			continue
		if dist > _KATANA_POINT_BLANK_PX and aim_dir.dot(to_enemy / dist) < min_dot:
			continue

		var push_dir: Vector2 = (to_enemy / dist) if dist > 0.001 else aim_dir
		if enemy.has_method(&"apply_knockback"):
			enemy.call(&"apply_knockback", push_dir * _KATANA_KNOCKBACK)
		var dmg_res: DamagePipeline.DamageResult = DamagePipeline.process_damage(
			ctx,
			enemy,
			forced_crit_roll,
			forced_super_crit_roll
		)
		if dmg_res.is_crit and first_crit_target == null:
			first_crit_target = enemy

	if first_crit_target != null:
		_spawn_crit_sword_wave(ctx, first_crit_target, damage * _KATANA_WAVE_DAMAGE_RATIO, origin, aim_dir)
	return true

func _spawn_crit_sword_wave(
	parent_ctx: AttackContext,
	crit_target: Node2D,
	wave_damage: float,
	origin: Vector2,
	aim_dir: Vector2
) -> void:
	var dispatch: DamagePipeline.DerivedDispatchResult = DamagePipeline.try_create_derived_context(
		parent_ctx,
		crit_target,
		&"W01_sword_wave",
		wave_damage,
		&"w01_crit_wave",
		-1,
		0.0,
		0.0,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		false,
		1
	)
	if not dispatch.allowed or dispatch.context == null:
		return
	var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
	if not (node is PlayerProjectile):
		return
	var wave: PlayerProjectile = node as PlayerProjectile
	wave.launch(
		PlayerProjectile.Mode.SWORD_WAVE,
		origin + aim_dir * 26.0,
		aim_dir,
		_KATANA_WAVE_SPEED,
		_KATANA_WAVE_RANGE,
		_KATANA_WAVE_RADIUS,
		999,
		_KATANA_WAVE_KNOCKBACK,
		Color(0.38, 2.15, 2.55, 1.0),
		dispatch.context
	)
	crit_sword_wave_spawned.emit(wave, parent_ctx)

func _cast_keycap_smg(
	data: WeaponData,
	damage: float,
	crit_chance: float,
	origin: Vector2,
	aim_dir: Vector2,
	forced_crit_roll: float,
	forced_super_crit_roll: float
) -> bool:
	var node: Node = PoolManager.acquire(PoolManager.KEY_PLAYER_PROJECTILE)
	if not (node is PlayerProjectile):
		return false
	var spread: float = 0.0 if forced_crit_roll >= 0.0 else _rng.randf_range(-_SMG_SPREAD_RAD, _SMG_SPREAD_RAD)
	var shot_dir: Vector2 = aim_dir.rotated(spread)
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		data.id,
		damage,
		crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		true
	)
	var color: Color = _KEYCAP_COLORS[_keycap_color_index % _KEYCAP_COLORS.size()]
	_keycap_color_index += 1
	var proj: PlayerProjectile = node as PlayerProjectile
	proj.launch(
		PlayerProjectile.Mode.KEYCAP,
		origin + shot_dir * 26.0,
		shot_dir,
		_SMG_BULLET_SPEED,
		data.range_px,
		_SMG_BULLET_RADIUS,
		0,
		_SMG_KNOCKBACK,
		color,
		ctx,
		forced_crit_roll,
		forced_super_crit_roll
	)
	_player.apply_weapon_recoil(-6.5, 0.0)
	if is_inside_tree():
		EventBus.weapon_cast.emit(data.id, origin, shot_dir)
	return true

func _gather_enemies(candidate_enemies: Array[Node2D], use_override_enemies: bool) -> Array[Node2D]:
	if use_override_enemies:
		return candidate_enemies
	var list: Array[Node2D] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if node is Node2D and is_instance_valid(node):
				list.append(node as Node2D)
	return list

func _has_enemy_in_range(enemies: Array[Node2D], max_range: float) -> bool:
	var origin: Vector2 = _player.weapon_pivot.global_position
	var limit_sq: float = max_range * max_range
	for enemy: Node2D in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) <= limit_sq:
			return true
	return false

func _find_slot(weapon_id: StringName) -> _WeaponSlot:
	for slot: _WeaponSlot in _slots:
		if slot.data != null and slot.data.id == weapon_id:
			return slot
	return null

func _sync_player_held_sprite(weapon_id: StringName) -> void:
	if _player == null:
		return
	var drop_in: String = "res://assets/art/tex_wpn_w02.png" if weapon_id == WEAPON_ID_KEYCAP_SMG else PlayerController.ART_PATH_WEAPON_W01
	var tex: Texture2D = PlaceholderArt.load_slot_or_fallback(
		null,
		drop_in,
		PlaceholderArt.get_weapon_texture(weapon_id)
	)
	_player.set_weapon_visual(tex)

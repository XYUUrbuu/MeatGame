class_name SkillController
extends Node
## 主动战术技能控制器（承载 S01【紧急加班咖啡】与 S02【领域展开·静音结界】）。
##
## - 通过输入动作 skill_1（默认 Q）与 skill_2（默认 E）触发，完全遵循 TimeManager.combat_scale；
## - Pause 期间冻结输入触发、生效持续倒计时与冷却恢复；
## - S01 结束时精准还原移速与武器冷却倍率；S02 结束或敌人离开 260px 结界时精准还原敌人移速倍率。

## 标准主动技能 ID 常量。
const SKILL_ID_COFFEE: StringName = &"S01"
const SKILL_ID_MUTE_DOMAIN: StringName = &"S02"
## 默认主动技能资源路径。
const PATH_SKILL_S01: String = "res://data/skills/res_skill_s01_coffee.tres"
const PATH_SKILL_S02: String = "res://data/skills/res_skill_s02_mute_domain.tres"
const _SKILL_S01_RES: SkillData = preload("res://data/skills/res_skill_s01_coffee.tres")
const _SKILL_S02_RES: SkillData = preload("res://data/skills/res_skill_s02_mute_domain.tres")

## S01【紧急加班咖啡】数值参数（CD 18s / 持续 6s 定义于 .tres）。
const COFFEE_HEAL_RATIO: float = 0.10
const COFFEE_SPEED_MULTIPLIER: float = 1.25
const COFFEE_COOLDOWN_MULTIPLIER: float = 0.80

## S02【领域展开·静音结界】数值参数（CD 24s / 持续 5s 定义于 .tres）。
const DOMAIN_RADIUS_PX: float = 220.0
const DOMAIN_ENEMY_SPEED_MULTIPLIER: float = 0.62

const _EPSILON: float = 1e-6

class _SkillSlot extends RefCounted:
	var data: SkillData = null
	var action_name: StringName = &""
	var key_label: String = ""
	var short_title: String = ""
	var accent_color: Color = Color(1.0, 0.84, 0.28, 1.0)
	var rarity: int = 1
	var cooldown_remaining: float = 0.0
	var duration_remaining: float = 0.0
	var is_active: bool = false

## S02 静音结界青紫赛博光幕节点（z_index = 18，中心低 Alpha 避免遮挡高危 Boss 弹幕）。
class _MuteDomainVisual extends Node2D:
	var radius_px: float = DOMAIN_RADIUS_PX
	var phase: float = 0.0
	var remaining_ratio: float = 1.0

	func _init() -> void:
		z_index = 18
		visible = false

	func update_visual(center: Vector2, p_radius: float, dt: float, ratio: float) -> void:
		global_position = center
		radius_px = p_radius
		phase = fposmod(phase + dt * 1.45, TAU)
		remaining_ratio = clampf(ratio, 0.0, 1.0)
		visible = true
		queue_redraw()

	func _draw() -> void:
		var fade: float = clampf(remaining_ratio / 0.15, 0.0, 1.0)
		var fill_col: Color = Color(0.24, 0.14, 0.48, 0.16 * fade)
		var ring_outer: Color = Color(0.38, 1.85, 2.35, 0.90 * fade)
		var ring_inner: Color = Color(1.18, 0.46, 2.25, 0.74 * fade)
		draw_circle(Vector2.ZERO, radius_px, fill_col)
		draw_arc(Vector2.ZERO, radius_px, 0.0, TAU, 72, ring_outer, 4.2, true)
		draw_arc(Vector2.ZERO, radius_px - 10.0, 0.0, TAU, 64, ring_inner, 2.0, true)

		# 缓慢旋转的 8 段赛博结界弧刻度
		for i: int in range(8):
			var base_a: float = phase + float(i) * TAU / 8.0
			draw_arc(Vector2.ZERO, radius_px + 6.0, base_a, base_a + 0.36, 10, ring_inner, 2.5, true)
			var p0: Vector2 = Vector2.from_angle(-phase * 0.7 + float(i) * TAU / 8.0) * (radius_px - 22.0)
			var p1: Vector2 = Vector2.from_angle(-phase * 0.7 + float(i) * TAU / 8.0) * (radius_px - 4.0)
			draw_line(p0, p1, ring_outer, 2.0, true)

		# 中心淡色静音斜杠菱环装饰
		var mid_r: float = 52.0
		draw_arc(Vector2.ZERO, mid_r, 0.0, TAU, 36, Color(0.56, 1.38, 2.15, 0.24 * fade), 2.0, true)
		draw_line(Vector2(-30.0, 30.0), Vector2(30.0, -30.0), Color(1.25, 0.62, 2.15, 0.28 * fade), 3.0, true)

## 主动技能成功释放时发出。
signal skill_activated(skill_id: StringName, duration_sec: float)
## 主动技能持续效果结束并还原属性后发出。
signal skill_ended(skill_id: StringName)
## 技能槽位装配变化时发出（通知 CombatHUD 重建技能按钮）。
signal skills_changed()

var _player: PlayerController = null
var _weapon_controller: WeaponController = null
var _hazards_container: Node = null
var _slots: Array[_SkillSlot] = []
var _slowed_enemies: Dictionary = {}
var _domain_visual: _MuteDomainVisual = null
var _active_skill_meme_vfx: MemeShowcaseVFX = null

func _ready() -> void:
	_ensure_domain_visual()

func _exit_tree() -> void:
	_restore_all_slowed_enemies()
	if _active_skill_meme_vfx != null and is_instance_valid(_active_skill_meme_vfx):
		_active_skill_meme_vfx.queue_free()
	_active_skill_meme_vfx = null

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_combat_delta(real_delta)
	if combat_delta <= 0.0:
		return
	for i: int in range(_slots.size()):
		var slot: _SkillSlot = _slots[i]
		if slot.action_name != &"" and InputMap.has_action(slot.action_name) and Input.is_action_just_pressed(slot.action_name):
			activate_skill(i)
	step_skills(combat_delta)

## 绑定主角、武器控制器与敌方弹幕容器，默认自动装配 S01（Q）与 S02（E）。
func setup(
	p_player: PlayerController,
	p_weapon_controller: WeaponController,
	p_hazards_container: Node = null,
	load_defaults: bool = true
) -> void:
	_player = p_player
	_weapon_controller = p_weapon_controller
	_hazards_container = p_hazards_container
	_ensure_domain_visual()
	if load_defaults and _slots.is_empty():
		load_default_skills()

## 从 res://data/skills/ 加载默认主动战术技能 S01（Q）与 S02（E）。
func load_default_skills() -> void:
	_slots.clear()
	if _SKILL_S01_RES != null:
		set_skill(0, _SKILL_S01_RES, &"skill_1", "Q", "加班咖啡", Color(1.0, 0.82, 0.24, 1.0), 3)
	if _SKILL_S02_RES != null:
		set_skill(1, _SKILL_S02_RES, &"skill_2", "E", "静音结界", Color(0.42, 0.88, 1.0, 1.0), 2)
	skills_changed.emit()

## 为指定槽位配置 SkillData 与快捷键显示元数据。
func set_skill(
	slot_index: int,
	data: SkillData,
	action_name: StringName,
	key_label: String,
	short_title: String = "",
	accent_color: Color = Color(1.0, 0.84, 0.28, 1.0),
	rarity: int = 1
) -> void:
	if slot_index < 0 or data == null:
		return
	while _slots.size() <= slot_index:
		_slots.append(_SkillSlot.new())
	var slot: _SkillSlot = _slots[slot_index]
	slot.data = data
	slot.action_name = action_name
	slot.key_label = key_label
	slot.short_title = short_title if not short_title.is_empty() else (data.display_name if not data.display_name.is_empty() else String(data.id))
	slot.accent_color = accent_color
	slot.rarity = rarity
	slot.cooldown_remaining = 0.0
	slot.duration_remaining = 0.0
	slot.is_active = false
	skills_changed.emit()

## 按槽位序号（0=Q/S01, 1=E/S02）尝试触发主动技能；冷却中或暂停/死亡时返回 false。
func activate_skill(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _slots.size():
		return false
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		return false
	if TimeManager.is_paused():
		return false
	var slot: _SkillSlot = _slots[slot_index]
	if slot.data == null or slot.cooldown_remaining > _EPSILON:
		return false

	slot.cooldown_remaining = maxf(slot.data.cooldown, 0.0)
	slot.duration_remaining = maxf(slot.data.duration, 0.0)
	slot.is_active = slot.duration_remaining > _EPSILON
	_begin_skill_effect(slot)
	skill_activated.emit(slot.data.id, slot.duration_remaining)
	return true

## 按技能 ID（如 &"S01" / &"S02"）尝试触发主动技能。
func activate_skill_by_id(skill_id: StringName) -> bool:
	for i: int in range(_slots.size()):
		if _slots[i].data != null and _slots[i].data.id == skill_id:
			return activate_skill(i)
	return false

## 按战斗逻辑时间步长推进所有技能冷却、持续倒计时与 S02 领域减速/清弹效果；返回本步清除的普通敌弹数量。
func step_skills(
	combat_delta: float,
	override_enemies: Array[Node2D] = [],
	use_override_enemies: bool = false,
	override_hazards: Array[HazardBase] = [],
	use_override_hazards: bool = false
) -> int:
	var dt: float = maxf(combat_delta, 0.0)
	if dt <= 0.0 or TimeManager.is_paused():
		return 0

	var cleared_bullets: int = 0
	for slot: _SkillSlot in _slots:
		if slot.data == null:
			continue
		if slot.cooldown_remaining > 0.0:
			slot.cooldown_remaining = maxf(slot.cooldown_remaining - dt, 0.0)
			if slot.cooldown_remaining <= _EPSILON:
				slot.cooldown_remaining = 0.0

		if slot.is_active:
			if slot.data.id == SKILL_ID_MUTE_DOMAIN:
				cleared_bullets += _apply_mute_domain_tick(
					dt,
					slot.duration_remaining / maxf(slot.data.duration, 0.01),
					override_enemies,
					use_override_enemies,
					override_hazards,
					use_override_hazards
				)
			slot.duration_remaining = maxf(slot.duration_remaining - dt, 0.0)
			if slot.duration_remaining <= _EPSILON:
				slot.duration_remaining = 0.0
				slot.is_active = false
				_end_skill_effect(slot)
				skill_ended.emit(slot.data.id)
	return cleared_bullets

## 查询指定 ID 的主动技能当前是否处于持续生效态。
func is_skill_active(skill_id: StringName) -> bool:
	var slot: _SkillSlot = _find_slot(skill_id)
	return slot != null and slot.is_active

## 查询指定 ID 的主动技能剩余冷却时长（秒）。
func get_cooldown_remaining(skill_id: StringName) -> float:
	var slot: _SkillSlot = _find_slot(skill_id)
	return slot.cooldown_remaining if slot != null else 0.0

## 查询指定 ID 的主动技能剩余持续时长（秒）。
func get_duration_remaining(skill_id: StringName) -> float:
	var slot: _SkillSlot = _find_slot(skill_id)
	return slot.duration_remaining if slot != null else 0.0

## 返回已配置的主动技能槽位总数。
func get_slot_count() -> int:
	return _slots.size()

## 导出指定技能槽位的强类型显示快照字典（供 CombatHUD 渲染）。
func get_slot_snapshot(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= _slots.size() or _slots[slot_index].data == null:
		return {}
	var slot: _SkillSlot = _slots[slot_index]
	return {
		"id": slot.data.id,
		"title": slot.short_title,
		"display_name": slot.data.display_name,
		"key_label": slot.key_label,
		"cooldown": slot.data.cooldown,
		"cooldown_remaining": slot.cooldown_remaining,
		"duration": slot.data.duration,
		"duration_remaining": slot.duration_remaining,
		"is_active": slot.is_active,
		"accent_color": slot.accent_color,
		"icon": PlaceholderArt.resolve_item_icon(slot.data.id, slot.rarity, slot.data.icon),
	}

## 结束全部进行中的技能效果、还原所有属性倍率并清空冷却（用于场景复位与测试隔离）。
func reset() -> void:
	for slot: _SkillSlot in _slots:
		if slot.is_active:
			slot.is_active = false
			_end_skill_effect(slot)
		slot.cooldown_remaining = 0.0
		slot.duration_remaining = 0.0
	_restore_all_slowed_enemies()
	if _domain_visual != null:
		_domain_visual.visible = false
	if _active_skill_meme_vfx != null and is_instance_valid(_active_skill_meme_vfx):
		_active_skill_meme_vfx.queue_free()
	_active_skill_meme_vfx = null
	if _player != null and is_instance_valid(_player):
		_player.skill_speed_multiplier = 1.0
		_player.set_coffee_aura_active(false)
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		_weapon_controller.skill_cooldown_multiplier = 1.0

func _begin_skill_effect(slot: _SkillSlot) -> void:
	if slot.data == null:
		return
	match slot.data.id:
		SKILL_ID_COFFEE:
			if _player != null and is_instance_valid(_player):
				_player.heal(_player.max_hp * COFFEE_HEAL_RATIO)
				_player.skill_speed_multiplier = COFFEE_SPEED_MULTIPLIER
				_player.set_coffee_aura_active(true)
			if _weapon_controller != null and is_instance_valid(_weapon_controller):
				_weapon_controller.skill_cooldown_multiplier = COFFEE_COOLDOWN_MULTIPLIER
			if is_inside_tree() and _player != null:
				AudioManager.play_sfx(&"sfx_skill_coffee", 0.04, 0.5, 0.05)
				VFXManager.spawn_aura_pulse(
					_player.global_position,
					96.0,
					Color(2.05, 1.56, 0.32, 1.0),
					Color(1.45, 0.92, 0.18, 1.0),
					0.32
				)
				VFXManager.spawn_comic_pop(
					_player.global_position + Vector2(0.0, -48.0),
					"续命提神!",
					Color(2.0, 1.62, 0.36, 1.0),
					22
				)
			_spawn_skill_meme_vfx(SKILL_ID_COFFEE)
		SKILL_ID_MUTE_DOMAIN:
			_ensure_domain_visual()
			if _player != null and _domain_visual != null:
				_domain_visual.update_visual(_player.global_position, DOMAIN_RADIUS_PX, 0.0, 1.0)
			if is_inside_tree() and _player != null:
				AudioManager.play_sfx(&"sfx_skill_mute", 0.04, 0.5, 0.05)
				VFXManager.spawn_aura_pulse(
					_player.global_position,
					DOMAIN_RADIUS_PX,
					Color(0.42, 1.95, 2.45, 1.0),
					Color(1.22, 0.48, 2.25, 1.0),
					0.36
				)
				VFXManager.spawn_comic_pop(
					_player.global_position + Vector2(0.0, -52.0),
					"全员静音!",
					Color(0.68, 2.08, 2.55, 1.0),
					24
				)
			_spawn_skill_meme_vfx(SKILL_ID_MUTE_DOMAIN)

## 返回当前活跃的主动技能发动梗图特效（S01 奶茶输液 / S02 佐助静音）。
func get_active_skill_meme_vfx() -> MemeShowcaseVFX:
	if _active_skill_meme_vfx != null and is_instance_valid(_active_skill_meme_vfx) and not _active_skill_meme_vfx.is_finished():
		return _active_skill_meme_vfx
	return null

func _spawn_skill_meme_vfx(skill_id: StringName) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if not MemeShowcaseVFX.has_showcase_for(skill_id):
		return
	if _active_skill_meme_vfx != null and is_instance_valid(_active_skill_meme_vfx):
		_active_skill_meme_vfx.queue_free()
		_active_skill_meme_vfx = null
	var vfx: MemeShowcaseVFX = MemeShowcaseVFX.new()
	if not vfx.configure(skill_id, _player, _player.global_position, 1, true, false):
		vfx.free()
		return
	var host: Node = _player.get_parent() if _player.get_parent() != null else self
	host.add_child(vfx)
	_active_skill_meme_vfx = vfx

func _end_skill_effect(slot: _SkillSlot) -> void:
	if slot.data == null:
		return
	match slot.data.id:
		SKILL_ID_COFFEE:
			if _player != null and is_instance_valid(_player):
				_player.skill_speed_multiplier = 1.0
				_player.set_coffee_aura_active(false)
			if _weapon_controller != null and is_instance_valid(_weapon_controller):
				_weapon_controller.skill_cooldown_multiplier = 1.0
		SKILL_ID_MUTE_DOMAIN:
			_restore_all_slowed_enemies()
			if _domain_visual != null:
				_domain_visual.visible = false

func _apply_mute_domain_tick(
	dt: float,
	remaining_ratio: float,
	override_enemies: Array[Node2D],
	use_override_enemies: bool,
	override_hazards: Array[HazardBase],
	use_override_hazards: bool
) -> int:
	if _player == null or not is_instance_valid(_player):
		return 0
	var center: Vector2 = _player.global_position
	var radius_sq: float = DOMAIN_RADIUS_PX * DOMAIN_RADIUS_PX
	if _domain_visual != null:
		_domain_visual.update_visual(center, DOMAIN_RADIUS_PX, dt, remaining_ratio)

	# 1. 普通敌人进圈减速 50%，离圈立即恢复 1.0
	var currently_inside: Dictionary = {}
	var enemies: Array[Node2D] = _gather_enemies(override_enemies, use_override_enemies)
	for node: Node2D in enemies:
		if not (node is EnemyBase) or not is_instance_valid(node):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if enemy.is_dead or enemy.is_boss_enemy:
			continue
		if center.distance_squared_to(enemy.global_position) <= radius_sq:
			var eid: int = enemy.get_instance_id()
			currently_inside[eid] = enemy
			enemy.set_external_speed_multiplier(DOMAIN_ENEMY_SPEED_MULTIPLIER)
			_slowed_enemies[eid] = enemy

	var to_restore: Array[int] = []
	for key_var: Variant in _slowed_enemies.keys():
		var eid: int = int(key_var)
		if not currently_inside.has(eid):
			var enemy_var: Variant = _slowed_enemies[eid]
			if is_instance_valid(enemy_var) and enemy_var is EnemyBase:
				(enemy_var as EnemyBase).set_external_speed_multiplier(1.0)
			to_restore.append(eid)
	for eid: int in to_restore:
		_slowed_enemies.erase(eid)

	# 2. 持续清除进入结界的非 Boss 普通敌方弹幕（忽略敌人近战本体接触体）
	var cleared: int = 0
	var hazards: Array[HazardBase] = _gather_hazards(override_hazards, use_override_hazards)
	for hazard: HazardBase in hazards:
		if hazard == null or not is_instance_valid(hazard):
			continue
		if not hazard.visible or not hazard.monitorable:
			continue
		if hazard.is_boss or hazard.is_contact_hazard:
			continue
		if center.distance_squared_to(hazard.global_position) <= radius_sq:
			var h_pos: Vector2 = hazard.global_position
			if PoolManager.is_managed_node(hazard):
				PoolManager.release_node(hazard)
			else:
				hazard.visible = false
				hazard.monitorable = false
				hazard.queue_free()
			if is_inside_tree():
				VFXManager.spawn_hit_spark(h_pos, Color(0.56, 1.88, 2.48, 1.0), 0.35)
			cleared += 1
	return cleared

func _restore_all_slowed_enemies() -> void:
	for key_var: Variant in _slowed_enemies.keys():
		var enemy_var: Variant = _slowed_enemies[key_var]
		if is_instance_valid(enemy_var) and enemy_var is EnemyBase:
			(enemy_var as EnemyBase).set_external_speed_multiplier(1.0)
	_slowed_enemies.clear()

func _gather_enemies(override_enemies: Array[Node2D], use_override: bool) -> Array[Node2D]:
	if use_override:
		return override_enemies
	var list: Array[Node2D] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
			if node is Node2D and is_instance_valid(node):
				list.append(node as Node2D)
	return list

func _gather_hazards(override_hazards: Array[HazardBase], use_override: bool) -> Array[HazardBase]:
	if use_override:
		return override_hazards
	var list: Array[HazardBase] = []
	if _hazards_container != null and is_instance_valid(_hazards_container):
		for child: Node in _hazards_container.get_children():
			if child is HazardBase:
				list.append(child as HazardBase)
	var pool_container: Node = PoolManager.get_node_or_null("Pool_%s" % String(PoolManager.KEY_ENEMY_HAZARD))
	if pool_container != null and pool_container != _hazards_container:
		for child: Node in pool_container.get_children():
			if child is HazardBase and not list.has(child as HazardBase):
				list.append(child as HazardBase)
	return list

func _ensure_domain_visual() -> void:
	if _domain_visual != null and is_instance_valid(_domain_visual):
		return
	_domain_visual = _MuteDomainVisual.new()
	_domain_visual.name = "MuteDomainVisual"
	add_child(_domain_visual)

func _find_slot(skill_id: StringName) -> _SkillSlot:
	for slot: _SkillSlot in _slots:
		if slot.data != null and slot.data.id == skill_id:
			return slot
	return null

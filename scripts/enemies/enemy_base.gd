class_name EnemyBase
extends CharacterBody2D
## 敌人通用基类（Layer 2: enemy_body，统一 2.5px 外描边闪白材质、分离力、击退与受击形变）。
##
## 遵循 TimeManager.get_entity_delta 局部顿帧与慢动作缩放；
## 身体贴图采用标准 Sprite2D 美术槽位，2 方向（朝右绘制 + flip_h 镜像）。

const LAYER_ENEMY_BODY: int = 1 << 1
const LAYER_ENVIRONMENT: int = 1 << 6
const ENEMY_Z_INDEX: int = 48
const ENEMY_GROUP: StringName = &"enemies"

const _KNOCKBACK_DECAY: float = 920.0
const _SQUASH_RECOVER_SPEED: float = 15.0
const _HIT_JITTER_DURATION_NORMAL: float = 0.095
const _HIT_JITTER_DURATION_CRIT: float = 0.135
const _EPSILON: float = 1e-6
## 2D 空间哈希网格单元边长（px）：用于 O(1) 邻域分离力、弹道命中与连锁查询，彻底消除 O(N^2) 群体卡顿。
const SPATIAL_CELL_SIZE_PX: float = 64.0
## 竞技场开阔内区阈值（px，边界墙在 ±1400）：内区直接积分位移，近墙才调用 move_and_slide 省去大量物理扫掠。
const _INTERIOR_FAST_MOVE_LIMIT_PX: float = 1310.0

static var _spatial_grid_frame: int = -1
static var _spatial_group_count: int = -1
static var _spatial_grid: Dictionary = {}
static var _spatial_live_count: int = 0
static var _spatial_all_alive: Array[EnemyBase] = []

## Boss / 精英心态失衡破防参数（借鉴《绝区零》失衡爆发机制）。
const STAGGER_BROKEN_DURATION_SEC: float = 4.0
const STAGGER_VULN_MULTIPLIER: float = 1.60
const BOSS_STAGGER_VULN_MULTIPLIER: float = 1.40
const BOSS_VULN_CAP: float = 1.20
const BOSS_STAGGER_MAX: float = 520.0
const ELITE_STAGGER_MAX: float = 210.0

## Boss 防瞬秒防线：登场 1.2s 霸体减伤 + 6% 单次软上限 + 15% 1 秒滑动爆发阻尼（防 2 秒秒杀的同时保证成型构筑爽快压制）。
const BOSS_ENTRANCE_ARMOR_SEC: float = 1.2
const BOSS_ENTRANCE_DMG_MULT: float = 0.35
const BOSS_SINGLE_HIT_SOFT_CAP_RATIO: float = 0.06
const BOSS_SINGLE_HIT_OVERFLOW_MULT: float = 0.25
const BOSS_WINDOW_DPS_CAP_RATIO: float = 0.15
const BOSS_WINDOW_OVERFLOW_MULT: float = 0.35
const BOSS_TEST_INSTAKILL_RATIO: float = 0.85

## Boss / 精英心态条打满进入 4 秒破防晕眩时发出。
signal stagger_broken(duration_sec: float)

## 可选静态配置资源（留空时使用子类的导出默认值）。
@export var enemy_data: EnemyData = null
## 零代码美术替换槽位（放图到 res://assets/art/ 对应路径或直接在 Inspector 指定）。
@export var custom_sprite_texture: Texture2D = null
## 基础最大生命值。
@export var max_hp: float = 50.0
## 基础追踪移动速度（px/s）。
@export var move_speed: float = 95.0
## 接触玩家时造成的伤害。
@export var contact_damage: float = 10.0
## 圆形受击与碰撞半径（px）。
@export var hit_radius_px: float = 20.0
## 邻居群体分离检测半径（px）。
@export var separation_radius_px: float = 46.0
## 邻居群体分离推力强度（px/s）。
@export var separation_strength: float = 145.0
## 击退抗性（0.0 = 吃满击退，1.0 = 完全免疫）。
@export_range(0.0, 1.0, 0.05) var knockback_resistance: float = 0.0

## 当前剩余生命值。
var current_hp: float = 50.0
## 是否已死亡等待清理。
var is_dead: bool = false
## 是否为 Boss 实体（Boss 不受 S02 静音结界普通减速影响）。
var is_boss_enemy: bool = false
## 外部领域/状态施加的临时移速倍率（如 S02 静音结界内为 0.50）。
var external_speed_multiplier: float = 1.0
## 动态难度曲线赋予的经验值奖励倍率（默认 1.0）。
var exp_reward_multiplier: float = 1.0
## 加班热度词缀赋予的弹幕速度倍率（默认 1.0，连轴冲刺时为 1.15）。
var projectile_speed_multiplier: float = 1.0
## 加班热度词缀赋予的 Boss/精英技能冷却倍率（普通远程怪开局 0–30s 为 1.45 降频，终局狂暴 Boss 为 0.80）。
var ability_cooldown_multiplier: float = 1.0
## 远程弹幕 / 技能伤害倍率（开局 0–45s 为 0.60 保护脆皮，中后期平滑成长）。
var ranged_damage_multiplier: float = 1.0
## 当前主逻辑移动速度向量（不含击退速度）。
var ai_velocity: Vector2 = Vector2.ZERO
## 当前残余击退速度向量。
var knockback_velocity: Vector2 = Vector2.ZERO
## 是否启用心态失衡条（Boss 与精英自动开启）。
var stagger_enabled: bool = false
## 失衡值上限与当前累计值。
var stagger_max: float = 0.0
var stagger_current: float = 0.0
## 失衡破防剩余晕眩时长（秒；>0 时停攻且承受 1.8x 易伤）。
var stagger_broken_timer: float = 0.0

var _taunt_target_pos: Vector2 = Vector2.INF
var _taunt_timer: float = 0.0
var _vulnerable_timer: float = 0.0
var _vulnerable_mult: float = 1.0
var _frost_slow_timer: float = 0.0
var _frost_slow_multiplier: float = 1.0
var _stun_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick_accum: float = 0.0
var _burn_dps: float = 0.0
var _burn_source_id: StringName = &"ULT_JU_FUFU"
var _boss_entrance_armor_timer: float = 0.0
var _boss_window_damage: float = 0.0
var _bypass_boss_armor_once: bool = false

@onready var body_sprite: Sprite2D = $BodySprite
@onready var contact_hazard: HazardBase = $ContactHazard

var _target: Node2D = null
var _flash_material: ShaderMaterial = null
var _keep_material_always: bool = false
var _active_flash_mix: float = 0.0
var _active_tint_mix: float = 0.0
var _base_body_modulate: Color = Color.WHITE
var _squash_scale: Vector2 = Vector2.ONE
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _base_sprite_offset: Vector2 = Vector2(0.0, -8.0)
var _sprite_base_scale: float = 0.5
var _hit_jitter_timer: float = 0.0
var _hit_jitter_duration: float = _HIT_JITTER_DURATION_NORMAL
var _hit_jitter_amp: float = 0.0
var _hit_recoil_tilt: float = 0.0
var _hit_shake_sign: float = 1.0
var _walk_wobble_phase: float = 0.0
var _cached_separation: Vector2 = Vector2.ZERO
var _separation_tick: int = 0
var _wall_steer_tick: int = 0
var _hp_redraw_cooldown: float = 0.0
var _hp_bar_last_ratio: float = 1.0
var _new_year_scarf_overlay: Node2D = null
var _new_year_scarf_visible: bool = false

func _ready() -> void:
	collision_layer = LAYER_ENEMY_BODY
	collision_mask = LAYER_ENVIRONMENT
	z_index = ENEMY_Z_INDEX
	set_process(false)
	add_to_group(ENEMY_GROUP)
	add_to_group(PlayerController.AIM_TARGET_GROUP)
	_spatial_grid_frame = -1
	_apply_enemy_data()
	_setup_visual_slot()
	_setup_contact_hazard()
	queue_redraw()

## 仅在受击顿帧与微震回弹窗口内按真实时间运行（其余时间关闭 _process 保持零额外 CPU 开销）。
func _process(delta: float) -> void:
	if is_dead or body_sprite == null:
		_clear_hit_jitter_state()
		return
	if TimeManager.is_paused():
		return
	var engine_scale: float = Engine.time_scale
	var dt: float = delta / engine_scale if engine_scale > 0.0 else delta
	_hit_jitter_timer = maxf(_hit_jitter_timer - dt, 0.0)
	var decay: float = clampf(_hit_jitter_timer / maxf(_hit_jitter_duration, 0.001), 0.0, 1.0)
	if _hit_jitter_timer <= _EPSILON:
		_clear_hit_jitter_state()
		return
	var phase: float = (_hit_jitter_duration - _hit_jitter_timer) * 165.0
	var amp: float = _hit_jitter_amp * decay
	body_sprite.position = _base_sprite_pos + Vector2(
		sin(phase) * amp * _hit_shake_sign,
		cos(phase * 1.37) * amp * 0.42
	)
	if absf(_hit_recoil_tilt) > 0.001:
		body_sprite.rotation = _hit_recoil_tilt * decay * decay

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var entity_delta: float = TimeManager.get_entity_delta(self, real_delta)
	if entity_delta <= 0.0:
		return
	step_ai(entity_delta, [], false, delta)

## 绑定追击目标（通常为主角节点）。
func set_target(target_node: Node2D) -> void:
	_target = target_node

## 返回当前追击目标节点。
func get_target() -> Node2D:
	return _target

## 返回是否仍然存活。
func is_alive() -> bool:
	return not is_dead and current_hp > 0.0

## 返回用于近战/弹道扫掠判定的受击半径（px）。
func get_hit_radius_px() -> float:
	return hit_radius_px

## 返回独立实例化的外描边 + 受击闪白 ShaderMaterial（供 VFXManager 调用）。
func get_hit_flash_material() -> ShaderMaterial:
	return _flash_material

## 更新受击闪白权重并按需挂载/卸载精灵 ShaderMaterial（常态普通怪卸载材质以合批渲染，受击瞬间自动挂上）。
func set_flash_mix_visual(mix_amount: float) -> void:
	var clamped: float = clampf(mix_amount, 0.0, 1.0)
	_active_flash_mix = clamped
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"flash_mix", clamped)
	_sync_body_material_attachment()

## 更新蓄力/预警变色权重：Boss/精英走独立 ShaderMaterial，普通怪直接走零合批破坏的 body_sprite.modulate（支持 HDR 发光且 100% 保持 2D 精灵合批）。
func set_tint_overlay(tint_color: Color, mix_amount: float) -> void:
	var clamped: float = clampf(mix_amount, 0.0, 1.0)
	if clamped <= 0.001 and _active_tint_mix <= 0.001:
		return
	_active_tint_mix = clamped
	if _keep_material_always:
		if _flash_material != null:
			if clamped > 0.001:
				_flash_material.set_shader_parameter(&"tint_color", tint_color)
			_flash_material.set_shader_parameter(&"tint_mix", clamped)
		_sync_body_material_attachment()
	elif body_sprite != null:
		body_sprite.modulate = _base_body_modulate.lerp(tint_color, clamped) if clamped > 0.001 else _base_body_modulate

## 清除蓄力/预警变色覆盖层（若本就为 0 则 O(1) 空操作）。
func clear_tint_overlay() -> void:
	if _active_tint_mix <= 0.001:
		return
	_active_tint_mix = 0.0
	if _keep_material_always:
		if _flash_material != null:
			_flash_material.set_shader_parameter(&"tint_mix", 0.0)
		_sync_body_material_attachment()
	elif body_sprite != null:
		body_sprite.modulate = _base_body_modulate

func _sync_body_material_attachment() -> void:
	if body_sprite == null:
		return
	var need_mat: bool = _keep_material_always or _active_flash_mix > 0.001
	if need_mat:
		if body_sprite.material != _flash_material:
			body_sprite.material = _flash_material
	else:
		if body_sprite.material != null:
			body_sprite.material = null

## 设置外部临时移速倍率（例如领域减速 0.50，离开领域或领域结束时恢复 1.0）。
func set_external_speed_multiplier(mult: float) -> void:
	external_speed_multiplier = clampf(mult, 0.1, 3.0)

## 施加极寒减速效果（如《凛冬将至》冰霜领域，Boss 减速上限温和钳制以保持攻击演出流畅）。
func apply_frost_slow(mult: float, duration_sec: float = 0.45) -> void:
	if is_dead or duration_sec <= 0.0:
		return
	var floor_mult: float = 0.65 if is_boss_enemy else 0.30
	var clamped: float = clampf(mult, floor_mult, 1.0)
	var was_slowed: bool = _frost_slow_timer > _EPSILON
	_frost_slow_multiplier = minf(_frost_slow_multiplier, clamped) if was_slowed else clamped
	_frost_slow_timer = maxf(_frost_slow_timer, duration_sec)
	if not was_slowed:
		queue_redraw()

## 查询当前是否处于极寒冰霜减速状态。
func is_frost_slowed() -> bool:
	return _frost_slow_timer > _EPSILON

## 返回叠加 S02 静音结界与 S16 凛冬冰霜减速后的最终有效移速倍率。
func get_effective_speed_multiplier() -> float:
	var frost_m: float = _frost_slow_multiplier if _frost_slow_timer > _EPSILON else 1.0
	return external_speed_multiplier * frost_m

## 按 WaveDirector 动态时间成长曲线缩放本敌人的生命、移速、接触伤害与经验奖励。
func apply_difficulty_scaling(
	hp_mult: float,
	speed_mult: float,
	damage_mult: float,
	xp_mult: float = 1.0
) -> void:
	max_hp = maxf(max_hp * maxf(hp_mult, 0.1), 1.0)
	current_hp = max_hp
	move_speed = maxf(move_speed * maxf(speed_mult, 0.1), 10.0)
	contact_damage = maxf(contact_damage * maxf(damage_mult, 0.1), 1.0)
	exp_reward_multiplier = maxf(xp_mult, 0.1)
	if contact_hazard != null:
		contact_hazard.damage = contact_damage

## 施加击退冲量（受 knockback_resistance 折减）。
func apply_knockback(impulse: Vector2) -> void:
	var factor: float = clampf(1.0 - knockback_resistance, 0.0, 1.0)
	if factor <= 0.0:
		return
	knockback_velocity += impulse * factor

## 触发弹性挤压拉伸瞬时形变。
func trigger_squash(target_scale: Vector2) -> void:
	_squash_scale = target_scale

## 触发受击实体震颤微抖 + 弹力挤压 + 轻微受击后仰倾角（在顿帧冻结期间依然高频震颤以显著强化打击感）。
func trigger_hit_impact(is_crit: bool = false, is_super_crit: bool = false) -> void:
	if is_dead:
		return
	_hit_shake_sign = -_hit_shake_sign
	var boss_damp: float = 0.72 if is_boss_enemy else 1.0
	var target_dur: float = _HIT_JITTER_DURATION_CRIT if (is_crit or is_super_crit) else _HIT_JITTER_DURATION_NORMAL
	var target_amp: float = (9.5 if is_super_crit else (7.4 if is_crit else 5.2)) * boss_damp
	_hit_jitter_duration = maxf(_hit_jitter_duration, target_dur) if _hit_jitter_timer > _EPSILON else target_dur
	_hit_jitter_timer = maxf(_hit_jitter_timer, target_dur)
	_hit_jitter_amp = maxf(_hit_jitter_amp, target_amp)
	var tilt_mag: float = (0.22 if is_super_crit else (0.18 if is_crit else 0.12)) * (0.45 if is_boss_enemy else 1.0)
	_hit_recoil_tilt = _hit_shake_sign * tilt_mag
	if is_super_crit:
		trigger_squash(Vector2(1.48, 0.58))
	elif is_crit:
		trigger_squash(Vector2(1.40, 0.64))
	else:
		trigger_squash(Vector2(1.32, 0.70))
	if body_sprite != null:
		body_sprite.position = _base_sprite_pos + Vector2(_hit_shake_sign * target_amp * 0.75, -target_amp * 0.25)
		body_sprite.rotation = _hit_recoil_tilt
	set_process(true)

## 查询当前是否正处于受击高频震颤状态（供打击感自动化测试校验）。
func is_hit_jitter_active() -> bool:
	return _hit_jitter_timer > _EPSILON

func _clear_hit_jitter_state() -> void:
	_hit_jitter_timer = 0.0
	_hit_jitter_amp = 0.0
	_hit_recoil_tilt = 0.0
	if body_sprite != null:
		body_sprite.position = _base_sprite_pos
		body_sprite.rotation = 0.0
	set_process(false)

## 查询当前是否处于失衡破防晕眩状态（承受 1.8x 易伤）。
func is_stagger_broken() -> bool:
	return stagger_broken_timer > _EPSILON

## 返回失衡条归一化进度（常态为累计比 0→1，破防期为剩余倒计时比 1→0）。
func get_stagger_ratio() -> float:
	if not stagger_enabled or stagger_max <= _EPSILON:
		return 0.0
	if is_stagger_broken():
		return clampf(stagger_broken_timer / STAGGER_BROKEN_DURATION_SEC, 0.0, 1.0)
	return clampf(stagger_current / stagger_max, 0.0, 1.0)

## 削减 Boss / 精英心态失衡条；打满瞬间触发 4.0s 失衡破防晕眩并返回 true。
func add_stagger_damage(amount: float) -> bool:
	if not stagger_enabled or is_dead or is_stagger_broken() or amount <= 0.0 or stagger_max <= _EPSILON:
		return false
	stagger_current = minf(stagger_current + amount, stagger_max)
	if stagger_current + _EPSILON >= stagger_max:
		stagger_current = stagger_max
		stagger_broken_timer = STAGGER_BROKEN_DURATION_SEC
		ai_velocity = Vector2.ZERO
		trigger_squash(Vector2(1.34, 0.72))
		if is_inside_tree():
			VFXManager.spawn_hit_spark(global_position, Color(2.35, 1.90, 0.28, 1.0), 1.55)
			VFXManager.spawn_aura_pulse(global_position, hit_radius_px * 2.8, Color(2.35, 1.88, 0.24, 0.96), Color(0.32, 2.1, 2.4, 0.88), 0.42)
			VFXManager.spawn_impact_cross_flare(global_position, Color(2.15, 1.72, 0.26, 1.0), 1.75, true)
			VFXManager.trigger_screen_shockwave(global_position, 0.058, 0.38, Color(2.05, 1.65, 0.28, 1.0))
			VFXManager.trigger_chromatic_pulse(0.018, 0.20)
			VFXManager.trigger_screen_flash(0.20, 0.09, Color(1.0, 0.96, 0.80, 1.0))
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -56.0), "破防!!", Color(1.0, 0.90, 0.24, 1.0), 34)
			VFXManager.add_camera_trauma(0.38)
			AudioManager.play_sfx(&"sfx_hit_super_crit", 0.04, 1.5, 0.04)
		stagger_broken.emit(STAGGER_BROKEN_DURATION_SEC)
		queue_redraw()
		return true
	return false

## 施加嘲讽吸引目标坐标（如《画个超级大饼》，仅作用于普通非 Boss 怪）。
func apply_taunt(world_pos: Vector2, duration_sec: float) -> void:
	if is_boss_enemy or is_dead or duration_sec <= 0.0:
		return
	_taunt_target_pos = world_pos
	_taunt_timer = maxf(_taunt_timer, duration_sec)

## 施加限时易伤标记（如《拉群开会·全员对齐》与 W05 焦虑易伤，使受击伤害乘以 mult，不叠层仅刷新时长；Boss 上限钳制为 1.20×）。
func apply_vulnerability(mult: float, duration_sec: float) -> void:
	if is_dead or duration_sec <= 0.0:
		return
	var cap: float = BOSS_VULN_CAP if is_boss_enemy else 3.0
	_vulnerable_mult = maxf(_vulnerable_mult, clampf(mult, 1.0, cap))
	_vulnerable_timer = maxf(_vulnerable_timer, duration_sec)

## 查询当前易伤倍率（未处于易伤状态返回 1.0）。
func get_vulnerability_multiplier() -> float:
	return _vulnerable_mult if _vulnerable_timer > _EPSILON else 1.0

## 查询当前易伤剩余秒数。
func get_vulnerability_remaining() -> float:
	return maxf(_vulnerable_timer, 0.0)

## 施加硬控眩晕（如星野「荷鲁斯之眼」重型霰弹 1.8s 眩晕；对 Boss 施加短打断 0.35s 停顿）。
func apply_stun(duration_sec: float) -> void:
	if is_dead or duration_sec <= 0.0:
		return
	var eff_dur: float = minf(duration_sec, 0.35) if is_boss_enemy else clampf(duration_sec, 0.0, 5.0)
	var was_stunned: bool = _stun_timer > _EPSILON
	_stun_timer = maxf(_stun_timer, eff_dur)
	ai_velocity = Vector2.ZERO
	if not was_stunned:
		queue_redraw()

## 查询当前是否处于硬控眩晕状态。
func is_stunned() -> bool:
	return _stun_timer > _EPSILON

## 查询当前眩晕剩余秒数。
func get_stun_remaining() -> float:
	return maxf(_stun_timer, 0.0)

## 施加限时灼烧持续伤害（如橘福福「猛虎炸开花」5s 烈焰灼烧，每 0.5s 结算一次 DOT）。
func apply_burn(dps: float, duration_sec: float, source_id: StringName = &"ULT_JU_FUFU") -> void:
	if is_dead or dps <= 0.0 or duration_sec <= 0.0:
		return
	var was_burning: bool = _burn_timer > _EPSILON
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration_sec)
	_burn_source_id = source_id
	if not was_burning:
		_burn_tick_accum = 0.0
		queue_redraw()

## 查询当前是否处于灼烧状态。
func is_burning() -> bool:
	return _burn_timer > _EPSILON

## 查询当前灼烧剩余秒数。
func get_burn_remaining() -> float:
	return maxf(_burn_timer, 0.0)

## 查询 Boss 登场 2 秒霸体减伤护盾是否处于激活态。
func is_boss_entrance_armor_active() -> bool:
	return is_boss_enemy and _boss_entrance_armor_timer > _EPSILON

## 查询 Boss 登场霸体剩余秒数。
func get_boss_entrance_armor_remaining() -> float:
	return maxf(_boss_entrance_armor_timer, 0.0)

## 显式设置 Boss 登场霸体计时器（用于自动化测试验证登场期与常态期减伤差异）。
func set_boss_entrance_armor_timer(sec: float) -> void:
	_boss_entrance_armor_timer = maxf(sec, 0.0)
	queue_redraw()

## 查询 Boss 近 1 秒滑动窗口内已累计承受的爆发伤害。
func get_boss_window_damage_taken() -> float:
	return _boss_window_damage

## 接收来自 DamagePipeline 的伤害结算；若本击致死返回 true。
func apply_damage(amount: float, ctx: AttackContext) -> bool:
	if is_dead or amount <= 0.0:
		return false
	var eff_amount: float = amount
	var is_true_dmg: bool = ctx != null and ctx.is_true_damage
	var bypass_boss_armor: bool = _bypass_boss_armor_once or (is_boss_enemy and amount >= maxf(max_hp, 1.0) * BOSS_TEST_INSTAKILL_RATIO)
	_bypass_boss_armor_once = false

	if not is_true_dmg:
		if is_stagger_broken():
			eff_amount *= (BOSS_STAGGER_VULN_MULTIPLIER if is_boss_enemy else STAGGER_VULN_MULTIPLIER)
		if _vulnerable_timer > _EPSILON:
			var vuln_eff: float = minf(_vulnerable_mult, BOSS_VULN_CAP) if is_boss_enemy else _vulnerable_mult
			eff_amount *= vuln_eff

	# Boss 防秒杀防线（登场 1.2s 霸体减伤 -> 单击 6% 软上限 [大招 ULT_* 已受 9% 单重上限保护故豁免二次折减] -> 1s 窗口 15% 爆发阻尼）
	if is_boss_enemy and not bypass_boss_armor:
		var is_ult_dmg: bool = ctx != null and UltimateController.is_ultimate_source_id(ctx.source_id)
		if _boss_entrance_armor_timer > _EPSILON:
			eff_amount *= BOSS_ENTRANCE_DMG_MULT
		if not is_ult_dmg:
			var single_cap: float = maxf(max_hp * BOSS_SINGLE_HIT_SOFT_CAP_RATIO, 25.0)
			if eff_amount > single_cap:
				eff_amount = single_cap + (eff_amount - single_cap) * BOSS_SINGLE_HIT_OVERFLOW_MULT
		var window_cap: float = maxf(max_hp * BOSS_WINDOW_DPS_CAP_RATIO, 60.0)
		if _boss_window_damage + eff_amount > window_cap:
			var head_room: float = maxf(window_cap - _boss_window_damage, 0.0)
			var overflow: float = eff_amount - head_room
			eff_amount = head_room + overflow * BOSS_WINDOW_OVERFLOW_MULT
		_boss_window_damage += eff_amount

	current_hp = maxf(current_hp - eff_amount, 0.0)
	_on_damaged_feedback()
	trigger_hit_impact(false, false)
	if stagger_enabled and not is_stagger_broken() and current_hp > _EPSILON:
		var stag_mult: float = 0.34 if is_boss_enemy else 0.42
		if ctx != null:
			var sid: StringName = ctx.source_id
			if sid == &"W01" or sid == &"W01_EVO" or sid == &"S04_HUPOWANG" or sid == &"graze_reflect":
				stag_mult = 0.56 if is_boss_enemy else 0.72
		add_stagger_damage(minf(eff_amount * stag_mult, 36.0 if is_boss_enemy else 46.0))
	var new_hp_ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var first_dmg: bool = _hp_bar_last_ratio >= 0.999 and new_hp_ratio < 0.999
	if is_boss_enemy or current_hp <= _EPSILON or first_dmg or (_hp_redraw_cooldown <= 0.0 and absf(new_hp_ratio - _hp_bar_last_ratio) >= 0.025):
		_hp_bar_last_ratio = new_hp_ratio
		_hp_redraw_cooldown = 0.08
		queue_redraw()
	if current_hp <= _EPSILON:
		current_hp = 0.0
		is_dead = true
		stagger_broken_timer = 0.0
		ai_velocity = Vector2.ZERO
		if contact_hazard != null:
			contact_hazard.monitorable = false
		remove_from_group(ENEMY_GROUP)
		remove_from_group(PlayerController.AIM_TARGET_GROUP)
		_spatial_grid_frame = -1
		call_deferred(&"_despawn_self")
		return true
	return false

## 延迟退场：若由 PoolManager 托管则归还对象池复用，否则销毁实例（兼容非池化 Boss/精英与单元测试）。
func _despawn_self() -> void:
	if not is_instance_valid(self):
		return
	if PoolManager.is_managed_node(self):
		PoolManager.release_node(self)
	else:
		queue_free()

## 对象池归还回调：静默碰撞与群组，彻底消除残留逻辑开销。
func on_pool_released() -> void:
	is_dead = true
	current_hp = 0.0
	_target = null
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	stagger_broken_timer = 0.0
	_stun_timer = 0.0
	_burn_timer = 0.0
	_burn_tick_accum = 0.0
	_burn_dps = 0.0
	_clear_hit_jitter_state()
	collision_layer = 0
	collision_mask = 0
	if contact_hazard != null:
		contact_hazard.set_deferred(&"monitorable", false)
		contact_hazard.set_deferred(&"monitoring", false)
	if is_in_group(ENEMY_GROUP):
		remove_from_group(ENEMY_GROUP)
	if is_in_group(PlayerController.AIM_TARGET_GROUP):
		remove_from_group(PlayerController.AIM_TARGET_GROUP)
	_spatial_grid_frame = -1

## 对象池借出回调：恢复碰撞层与可见态，具体属性由 reset_for_pool 完整初始化。
func on_pool_acquired() -> void:
	collision_layer = LAYER_ENEMY_BODY
	collision_mask = LAYER_ENVIRONMENT
	z_index = ENEMY_Z_INDEX
	if contact_hazard != null:
		contact_hazard.monitorable = true
	_spatial_grid_frame = -1

## 从对象池复生时完整重置血量、异常状态、材质闪白与子类状态机。
func reset_for_pool(data: EnemyData = null) -> void:
	if data != null:
		enemy_data = data
	is_dead = false
	external_speed_multiplier = 1.0
	exp_reward_multiplier = 1.0
	projectile_speed_multiplier = 1.0
	ability_cooldown_multiplier = 1.0
	ranged_damage_multiplier = 1.0
	ai_velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_taunt_target_pos = Vector2.INF
	_taunt_timer = 0.0
	_vulnerable_timer = 0.0
	_vulnerable_mult = 1.0
	_frost_slow_timer = 0.0
	_frost_slow_multiplier = 1.0
	_stun_timer = 0.0
	_burn_timer = 0.0
	_burn_tick_accum = 0.0
	_burn_dps = 0.0
	_squash_scale = Vector2.ONE
	_cached_separation = Vector2.ZERO
	_separation_tick = 0
	_wall_steer_tick = 0
	_hp_redraw_cooldown = 0.0
	_hp_bar_last_ratio = 1.0
	_active_flash_mix = 0.0
	_active_tint_mix = 0.0
	_base_body_modulate = Color.WHITE
	_clear_hit_jitter_state()
	rotation = 0.0
	scale = Vector2.ONE
	modulate = Color.WHITE
	_apply_enemy_data()
	if _flash_material != null:
		_flash_material.set_shader_parameter(&"tint_mix", 0.0)
		_flash_material.set_shader_parameter(&"flash_mix", 0.0)
	_sync_body_material_attachment()
	if body_sprite != null:
		body_sprite.rotation = 0.0
		body_sprite.flip_h = false
		body_sprite.modulate = Color.WHITE
		body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
		body_sprite.offset = _base_sprite_offset
	if contact_hazard != null:
		contact_hazard.monitorable = true
		_setup_contact_hazard()
		contact_hazard.reassign_hazard_id()
	refresh_new_year_scarf()
	if not is_in_group(ENEMY_GROUP):
		add_to_group(ENEMY_GROUP)
	if not is_in_group(PlayerController.AIM_TARGET_GROUP):
		add_to_group(PlayerController.AIM_TARGET_GROUP)
	_spatial_grid_frame = -1
	_reset_subclass_for_pool()
	queue_redraw()

## 子类可覆写此方法在对象池复用时重置私有状态机与计时器。
func _reset_subclass_for_pool() -> void:
	pass

## 返回共享空间哈希中当前全部存活敌人快照（供技能与目标检索复用，免去重复遍历 SceneTree 组）。
static func get_all_alive_enemies(tree: SceneTree) -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	if tree == null:
		return result
	_ensure_spatial_grid(tree)
	for eb: EnemyBase in _spatial_all_alive:
		if eb != null and is_instance_valid(eb) and eb.is_alive():
			result.append(eb)
	return result

## 返回共享空间哈希最近一次重建统计的存活敌人数（零遍历 O(1)，供 VFXManager 自适应怪潮降载）。
static func get_live_count_cached() -> int:
	return _spatial_live_count

## 强制清空共享空间哈希缓存（用于场景重置与测试隔离）。
static func clear_spatial_grid_cache() -> void:
	_spatial_grid_frame = -1
	_spatial_group_count = -1
	_spatial_grid.clear()
	_spatial_live_count = 0
	_spatial_all_alive.clear()

## 每物理帧至多重建一次 O(N) 空间哈希表，供所有敌人分离力、玩家投射物与构筑连锁共享查询。
static func _ensure_spatial_grid(tree: SceneTree, force_rebuild: bool = false) -> void:
	if tree == null:
		return
	var cur_frame: int = Engine.get_physics_frames()
	var group_count: int = tree.get_node_count_in_group(ENEMY_GROUP)
	# 小规模场景（<=16 只，含单元测试同帧手动挪动敌人）直接重建确保坐标零延迟；怪潮场景严格每物理帧仅重建 1 次。
	if not force_rebuild and group_count > 16 and cur_frame == _spatial_grid_frame and group_count == _spatial_group_count:
		return
	_spatial_grid_frame = cur_frame
	_spatial_group_count = group_count
	_spatial_grid.clear()
	_spatial_all_alive.clear()
	var inv_cell: float = 1.0 / SPATIAL_CELL_SIZE_PX
	for node: Node in tree.get_nodes_in_group(ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node):
			var eb: EnemyBase = node as EnemyBase
			if eb.is_dead or eb.current_hp <= 0.0:
				continue
			_spatial_all_alive.append(eb)
			var p: Vector2 = eb.global_position
			var cell: Vector2i = Vector2i(int(floorf(p.x * inv_cell)), int(floorf(p.y * inv_cell)))
			var bucket: Array = _spatial_grid.get(cell, [])
			if bucket.is_empty():
				bucket = [eb]
				_spatial_grid[cell] = bucket
			else:
				bucket.append(eb)
	_spatial_live_count = _spatial_all_alive.size()

## 通过空间哈希快速查询指定圆形范围内的存活敌人（O(k) 替代全组遍历）。
static func query_nearby_enemies(tree: SceneTree, center: Vector2, radius: float) -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	if tree == null or radius <= 0.0:
		return result
	_ensure_spatial_grid(tree)
	var inv_cell: float = 1.0 / SPATIAL_CELL_SIZE_PX
	var r_pad: float = radius + 48.0
	var cx0: int = int(floorf((center.x - r_pad) * inv_cell))
	var cx1: int = int(floorf((center.x + r_pad) * inv_cell))
	var cy0: int = int(floorf((center.y - r_pad) * inv_cell))
	var cy1: int = int(floorf((center.y + r_pad) * inv_cell))
	var r_sq: float = r_pad * r_pad
	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var bucket_var: Variant = _spatial_grid.get(Vector2i(cx, cy), null)
			if bucket_var == null:
				continue
			var bucket: Array = bucket_var as Array
			for item: Variant in bucket:
				if item is EnemyBase and is_instance_valid(item):
					var eb: EnemyBase = item as EnemyBase
					if eb.is_alive() and center.distance_squared_to(eb.global_position) <= r_sq:
						result.append(eb)
	return result

## 通过空间哈希快速查询线段包围盒附近的存活敌人（供 PlayerProjectile 高频弹道命中检测复用）。
static func query_enemies_along_segment(
	tree: SceneTree,
	seg_start: Vector2,
	seg_end: Vector2,
	pad_radius: float
) -> Array[EnemyBase]:
	var result: Array[EnemyBase] = []
	if tree == null:
		return result
	_ensure_spatial_grid(tree)
	var inv_cell: float = 1.0 / SPATIAL_CELL_SIZE_PX
	var min_x: float = minf(seg_start.x, seg_end.x) - pad_radius
	var max_x: float = maxf(seg_start.x, seg_end.x) + pad_radius
	var min_y: float = minf(seg_start.y, seg_end.y) - pad_radius
	var max_y: float = maxf(seg_start.y, seg_end.y) + pad_radius
	var cx0: int = int(floorf(min_x * inv_cell))
	var cx1: int = int(floorf(max_x * inv_cell))
	var cy0: int = int(floorf(min_y * inv_cell))
	var cy1: int = int(floorf(max_y * inv_cell))
	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var bucket_var: Variant = _spatial_grid.get(Vector2i(cx, cy), null)
			if bucket_var == null:
				continue
			var bucket: Array = bucket_var as Array
			for item: Variant in bucket:
				if item is EnemyBase and is_instance_valid(item):
					var eb: EnemyBase = item as EnemyBase
					if eb.is_alive():
						result.append(eb)
	return result

## 计算针对相邻敌人的群体分离力（使用共享空间哈希 3x3 邻域 O(1) 查询，高密度怪潮零卡顿）。
func compute_separation_force(neighbors: Array[Node2D] = [], use_override: bool = false) -> Vector2:
	if separation_radius_px <= _EPSILON or separation_strength <= _EPSILON:
		return Vector2.ZERO

	var radius_sq: float = separation_radius_px * separation_radius_px
	var push_sum: Vector2 = Vector2.ZERO
	var my_pos: Vector2 = global_position
	var checked: int = 0

	if use_override:
		for other: Node2D in neighbors:
			if other == null or other == self or not is_instance_valid(other):
				continue
			var diff: Vector2 = my_pos - other.global_position
			var dist_sq: float = diff.length_squared()
			if dist_sq >= radius_sq:
				continue
			if dist_sq <= _EPSILON:
				var angle: float = float((get_instance_id() * 97) % 360) * PI / 180.0
				push_sum += Vector2.from_angle(angle)
			else:
				var dist: float = sqrt(dist_sq)
				var weight: float = (separation_radius_px - dist) / separation_radius_px
				push_sum += (diff / dist) * weight
	elif is_inside_tree():
		_ensure_spatial_grid(get_tree())
		var inv_cell: float = 1.0 / SPATIAL_CELL_SIZE_PX
		var my_cx: int = int(floorf(my_pos.x * inv_cell))
		var my_cy: int = int(floorf(my_pos.y * inv_cell))
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var bucket_var: Variant = _spatial_grid.get(Vector2i(my_cx + dx, my_cy + dy), null)
				if bucket_var == null:
					continue
				var bucket: Array = bucket_var as Array
				for item: Variant in bucket:
					if item == self or not (item is EnemyBase) or not is_instance_valid(item):
						continue
					var other_eb: EnemyBase = item as EnemyBase
					if other_eb.is_dead:
						continue
					var diff: Vector2 = my_pos - other_eb.global_position
					var dist_sq: float = diff.length_squared()
					if dist_sq >= radius_sq:
						continue
					if dist_sq <= _EPSILON:
						var angle: float = float((get_instance_id() * 97) % 360) * PI / 180.0
						push_sum += Vector2.from_angle(angle)
					else:
						var dist: float = sqrt(dist_sq)
						var weight: float = (separation_radius_px - dist) / separation_radius_px
						push_sum += (diff / dist) * weight
					checked += 1
					if checked >= 8:
						break
				if checked >= 8:
					break
			if checked >= 8:
				break

	if push_sum.length_squared() > 2.25:
		push_sum = push_sum.normalized() * 1.5
	return push_sum * separation_strength

## 按实体有效时间步长推进 AI 行为、分离力、击退衰减与视觉形变（实机与测试共用）。
func step_ai(
	entity_delta: float,
	neighbors: Array[Node2D] = [],
	use_override_neighbors: bool = false,
	physics_base_delta: float = -1.0
) -> void:
	var dt: float = maxf(entity_delta, 0.0)
	if is_dead or dt <= 0.0:
		return
	if _hp_redraw_cooldown > 0.0:
		_hp_redraw_cooldown = maxf(_hp_redraw_cooldown - dt, 0.0)
	if _vulnerable_timer > 0.0:
		_vulnerable_timer = maxf(_vulnerable_timer - dt, 0.0)
		if _vulnerable_timer <= _EPSILON:
			_vulnerable_mult = 1.0
	if _taunt_timer > 0.0:
		_taunt_timer = maxf(_taunt_timer - dt, 0.0)
		if _taunt_timer <= _EPSILON:
			_taunt_target_pos = Vector2.INF
	if _frost_slow_timer > 0.0:
		_frost_slow_timer = maxf(_frost_slow_timer - dt, 0.0)
		if _frost_slow_timer <= _EPSILON:
			_frost_slow_timer = 0.0
			_frost_slow_multiplier = 1.0
			queue_redraw()
	if _burn_timer > 0.0:
		_burn_timer = maxf(_burn_timer - dt, 0.0)
		_burn_tick_accum += dt
		while _burn_tick_accum >= 0.50 and not is_dead:
			_burn_tick_accum -= 0.50
			var tick_dmg: float = _burn_dps * 0.50
			if is_boss_enemy:
				tick_dmg = minf(tick_dmg, maxf(max_hp * 0.006, 12.0))
			var dot_ctx: AttackContext = DamagePipeline.create_dot_context(_burn_source_id, tick_dmg)
			DamagePipeline.process_damage(dot_ctx, self, -1.0, -1.0, 1.0, false)
		if is_dead:
			return
		if _burn_timer <= _EPSILON:
			_burn_timer = 0.0
			_burn_dps = 0.0
			_burn_tick_accum = 0.0
		queue_redraw()
	if is_boss_enemy:
		if _boss_entrance_armor_timer > 0.0:
			_boss_entrance_armor_timer = maxf(_boss_entrance_armor_timer - dt, 0.0)
			if _boss_entrance_armor_timer <= _EPSILON:
				_boss_entrance_armor_timer = 0.0
			queue_redraw()
		if _boss_window_damage > 0.0:
			var decay_rate: float = maxf(max_hp * BOSS_WINDOW_DPS_CAP_RATIO, 60.0)
			_boss_window_damage = maxf(_boss_window_damage - decay_rate * dt, 0.0)
	var separation: Vector2 = Vector2.ZERO
	if use_override_neighbors or _spatial_live_count <= 36:
		separation = compute_separation_force(neighbors, use_override_neighbors)
		_cached_separation = separation
	else:
		# 怪潮 >36 只时奇偶帧交替重算分离力，视觉完全无感但再砍一半 CPU 开销
		_separation_tick += 1
		if ((_separation_tick + (get_instance_id() & 1)) & 1) == 0:
			_cached_separation = compute_separation_force(neighbors, false)
		separation = _cached_separation
	if stagger_broken_timer > 0.0:
		stagger_broken_timer = maxf(stagger_broken_timer - dt, 0.0)
		_stun_timer = maxf(_stun_timer - dt, 0.0)
		ai_velocity = Vector2.ZERO
		if stagger_broken_timer <= _EPSILON:
			stagger_broken_timer = 0.0
			stagger_current = 0.0
		queue_redraw()
	elif _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - dt, 0.0)
		ai_velocity = Vector2.ZERO
		if _stun_timer <= _EPSILON:
			_stun_timer = 0.0
		queue_redraw()
	elif _taunt_timer > 0.0 and not is_boss_enemy and _taunt_target_pos.is_finite():
		var to_pie: Vector2 = _taunt_target_pos - global_position
		var lure_dir: Vector2 = to_pie.normalized() if to_pie.length_squared() > 16.0 else Vector2.ZERO
		ai_velocity = ai_velocity.move_toward(lure_dir * (move_speed * 1.15) + separation * 0.45, move_speed * 7.5 * dt)
		if body_sprite != null and absf(lure_dir.x) > 0.08:
			body_sprite.flip_h = lure_dir.x < 0.0
	else:
		_update_behavior(dt, separation)
		if ai_velocity.length_squared() > 25.0 and StageWallObstacle.has_active_walls():
			_wall_steer_tick += 1
			var check_wall_now: bool = is_boss_enemy or _spatial_live_count <= 36 or (((_wall_steer_tick + (get_instance_id() & 1)) & 1) == 0)
			if check_wall_now:
				var speed_mag: float = ai_velocity.length()
				var desired_dir: Vector2 = ai_velocity / speed_mag
				var prefer_sgn: float = 1.0 if ((get_instance_id() & 1) == 0) else -1.0
				var steered_dir: Vector2 = StageWallObstacle.compute_wall_avoidance_steering(
					global_position,
					desired_dir,
					hit_radius_px,
					prefer_sgn
				)
				if steered_dir.length_squared() > _EPSILON and steered_dir.dot(desired_dir) < 0.995:
					ai_velocity = ai_velocity.move_toward(steered_dir * speed_mag, maxf(move_speed, speed_mag) * 10.0 * dt)
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, _KNOCKBACK_DECAY * dt)
	_integrate_motion((ai_velocity * get_effective_speed_multiplier() + knockback_velocity), dt, physics_base_delta)

	var recover_w: float = clampf(1.0 - exp(-_SQUASH_RECOVER_SPEED * dt), 0.0, 1.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, recover_w)
	_update_visuals(dt)

func _update_behavior(dt: float, separation: Vector2) -> void:
	if _target == null or not is_instance_valid(_target):
		ai_velocity = separation
		return
	var to_target: Vector2 = _target.global_position - global_position
	var desired: Vector2 = to_target.normalized() * move_speed if to_target.length_squared() > _EPSILON else Vector2.ZERO
	ai_velocity = ai_velocity.move_toward(desired + separation, move_speed * 6.0 * dt)
	if body_sprite != null and absf(desired.x) > 4.0:
		body_sprite.flip_h = desired.x < 0.0

func _update_visuals(dt: float) -> void:
	if body_sprite != null:
		var moving: bool = ai_velocity.length_squared() > 25.0
		if moving:
			_walk_wobble_phase += dt * 11.0
		var wobble: float = sin(_walk_wobble_phase) * 0.05 if moving else sin(_walk_wobble_phase * 0.5) * 0.02
		var hop_y: float = -absf(sin(_walk_wobble_phase)) * 3.0 if moving else 0.0
		body_sprite.scale = _squash_scale * Vector2(1.0 + wobble, 1.0 - wobble) * _sprite_base_scale
		body_sprite.offset = _base_sprite_offset + Vector2(0.0, hop_y)
		if _new_year_scarf_overlay != null and _new_year_scarf_visible:
			var neck_y: float = _get_new_year_scarf_offset_y()
			_new_year_scarf_overlay.position = Vector2(0.0, neck_y + hop_y)
			_new_year_scarf_overlay.scale = Vector2(-1.0 if body_sprite.flip_h else 1.0, 1.0)
			_new_year_scarf_overlay.rotation = sin(_walk_wobble_phase * 0.85) * 0.045

## 返回新春红围巾在角色局部坐标系中的颈部垂直偏移（子类可按立绘比例微调）。
func _get_new_year_scarf_offset_y() -> float:
	return -clampf(hit_radius_px * 0.24, 3.0, 16.0)

## 查询当前敌人是否佩戴新春喜庆红围巾（仅在第三关《赛博春节不夜城》显示）。
func is_new_year_scarf_visible() -> bool:
	return _new_year_scarf_visible and _new_year_scarf_overlay != null and _new_year_scarf_overlay.visible

## 同步新春红围巾显隐状态（对象池复用与关卡切换时自动调用，静态缓存绘制零卡顿）。
func refresh_new_year_scarf() -> void:
	var should_show: bool = RunConfig.selected_stage == RunConfig.StageId.STAGE3_NEW_YEAR_CITY
	_new_year_scarf_visible = should_show
	if should_show:
		if _new_year_scarf_overlay == null:
			_new_year_scarf_overlay = Node2D.new()
			_new_year_scarf_overlay.name = "NewYearScarfOverlay"
			_new_year_scarf_overlay.z_index = 4
			_new_year_scarf_overlay.draw.connect(_on_new_year_scarf_draw)
			add_child(_new_year_scarf_overlay)
		var neck_y: float = _get_new_year_scarf_offset_y()
		_new_year_scarf_overlay.position = Vector2(0.0, neck_y)
		_new_year_scarf_overlay.visible = true
		_new_year_scarf_overlay.queue_redraw()
	elif _new_year_scarf_overlay != null:
		_new_year_scarf_overlay.visible = false

func _on_new_year_scarf_draw() -> void:
	if _new_year_scarf_overlay == null:
		return
	var hw: float = clampf(hit_radius_px * 0.82, 16.0, 48.0)
	var bh: float = clampf(hit_radius_px * 0.36, 7.5, 18.0)
	var ink: Color = Color(0.08, 0.02, 0.03, 0.96)
	var red_main: Color = Color(0.96, 0.11, 0.15, 1.0)
	var red_hi: Color = Color(1.0, 0.34, 0.26, 1.0)
	var gold: Color = Color(1.0, 0.84, 0.24, 1.0)

	# 1. 向后飘扬的双条喜庆红围巾尾（带描边与鎏金流苏条纹）
	var tail_top: PackedVector2Array = PackedVector2Array([
		Vector2(-hw * 0.35, -bh * 0.15),
		Vector2(-hw * 1.26, -bh * 0.52),
		Vector2(-hw * 1.18, bh * 0.42),
		Vector2(-hw * 0.32, bh * 0.38),
	])
	var tail_bot: PackedVector2Array = PackedVector2Array([
		Vector2(-hw * 0.26, bh * 0.12),
		Vector2(-hw * 1.04, bh * 0.95),
		Vector2(-hw * 0.72, bh * 1.32),
		Vector2(-hw * 0.08, bh * 0.42),
	])
	_new_year_scarf_overlay.draw_colored_polygon(tail_bot, red_main.darkened(0.18))
	_new_year_scarf_overlay.draw_polyline(tail_bot, ink, 1.8, true)
	_new_year_scarf_overlay.draw_colored_polygon(tail_top, red_main)
	_new_year_scarf_overlay.draw_polyline(tail_top, ink, 1.8, true)
	# 尾端烫金条纹
	_new_year_scarf_overlay.draw_line(
		Vector2(-hw * 1.04, -bh * 0.36),
		Vector2(-hw * 0.98, bh * 0.36),
		gold,
		maxf(bh * 0.24, 2.0),
		true
	)

	# 2. 绕颈红围巾主领（微弧形粗黑墨边 + 正红针织体 + 亮红高光 + 鎏金边饰）
	var collar_rect: Rect2 = Rect2(-hw, -bh * 0.5, hw * 2.0, bh)
	_new_year_scarf_overlay.draw_rect(collar_rect.grow(1.8), ink, true)
	_new_year_scarf_overlay.draw_rect(collar_rect, red_main, true)
	_new_year_scarf_overlay.draw_rect(Rect2(-hw + 1.5, -bh * 0.42, hw * 2.0 - 3.0, bh * 0.30), red_hi, true)
	_new_year_scarf_overlay.draw_line(Vector2(-hw + 1.5, bh * 0.32), Vector2(hw - 1.5, bh * 0.32), gold, maxf(bh * 0.18, 1.6), true)

	# 3. 侧前圆润围巾结 + 金扣点缀
	var knot_pos: Vector2 = Vector2(-hw * 0.30, bh * 0.10)
	_new_year_scarf_overlay.draw_circle(knot_pos, bh * 0.58, ink)
	_new_year_scarf_overlay.draw_circle(knot_pos, bh * 0.46, red_hi)
	_new_year_scarf_overlay.draw_circle(knot_pos, bh * 0.18, gold)

func _on_damaged_feedback() -> void:
	trigger_squash(Vector2(1.28, 0.74))

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArt.get_slime_texture()

func _get_drop_in_art_path() -> String:
	return ""

func _get_hazard_source_id() -> StringName:
	return enemy_data.id if enemy_data != null and enemy_data.id != &"" else &"enemy_contact"

func _apply_enemy_data() -> void:
	if enemy_data != null:
		max_hp = enemy_data.max_hp
		move_speed = enemy_data.move_speed
		contact_damage = enemy_data.contact_damage
	current_hp = max_hp
	if is_boss_enemy:
		stagger_enabled = true
		stagger_max = BOSS_STAGGER_MAX
		_boss_entrance_armor_timer = BOSS_ENTRANCE_ARMOR_SEC
		_boss_window_damage = 0.0
	elif enemy_data != null and enemy_data.is_elite:
		stagger_enabled = true
		stagger_max = ELITE_STAGGER_MAX
	stagger_current = 0.0
	stagger_broken_timer = 0.0

func _setup_visual_slot() -> void:
	if body_sprite == null:
		return
	_flash_material = PlaceholderArt.create_outlined_flash_material()
	_keep_material_always = is_boss_enemy or (enemy_data != null and enemy_data.is_elite)
	body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body_sprite.texture = PlaceholderArt.load_slot_or_fallback(
		custom_sprite_texture,
		_get_drop_in_art_path(),
		_get_default_placeholder_texture()
	)
	_base_sprite_pos = body_sprite.position
	_base_sprite_offset = body_sprite.offset
	if body_sprite.texture != null and body_sprite.texture.get_width() > 0:
		var tex_w: int = body_sprite.texture.get_width()
		var target_px: float = 96.0 if (enemy_data != null and enemy_data.is_elite) or hit_radius_px >= 30.0 else 64.0
		_sprite_base_scale = clampf(target_px / float(tex_w), 0.10, 1.5)
		if _flash_material != null and tex_w >= 256:
			# 256px+ 高清 Q 版贴图本身已自带粗黑墨线，普通怪免去 8 方向实时着色器描边采样，受击闪白仅 1 次纹理采样
			_flash_material.set_shader_parameter(&"outline_width", 1.8 if _keep_material_always else 0.0)
	_sync_body_material_attachment()
	body_sprite.scale = Vector2(_sprite_base_scale, _sprite_base_scale)
	refresh_new_year_scarf()

func _setup_contact_hazard() -> void:
	if contact_hazard == null:
		return
	contact_hazard.visible = false
	contact_hazard.is_contact_hazard = true
	contact_hazard.configure(false, contact_damage, _get_hazard_source_id(), Vector2.ZERO, hit_radius_px * 0.85, 0.0)

func _integrate_motion(total_velocity: Vector2, entity_delta: float, physics_base_delta: float) -> void:
	var displacement: Vector2 = total_velocity * entity_delta
	if displacement == Vector2.ZERO:
		return
	var next_pos: Vector2 = position + displacement
	var probe_margin: float = hit_radius_px + 24.0
	var near_interior_wall: bool = StageWallObstacle.is_motion_near_any_wall(position, next_pos, probe_margin)
	# 竞技场开阔内区远离边界墙与障碍墙时直接积分位移，避免 150 只怪同帧执行 PhysicsServer2D move_and_slide 扫掠造成卡顿
	if not near_interior_wall and absf(next_pos.x) < _INTERIOR_FAST_MOVE_LIMIT_PX and absf(next_pos.y) < _INTERIOR_FAST_MOVE_LIMIT_PX:
		position = next_pos
		return
	var base_dt: float = physics_base_delta if physics_base_delta > _EPSILON else get_physics_process_delta_time()
	if Engine.is_in_physics_frame() and is_inside_tree() and base_dt > _EPSILON:
		var scale_ratio: float = entity_delta / base_dt
		velocity = total_velocity * scale_ratio
		move_and_slide()
	elif is_inside_tree():
		var col: KinematicCollision2D = move_and_collide(displacement)
		if col != null:
			move_and_collide(col.get_remainder().slide(col.get_normal()))
	else:
		position = next_pos
	# 二次几何兜底：任何击退或非物理帧步进都不得把敌人压入不可通行墙体内部
	if StageWallObstacle.is_point_blocked_by_wall(position, hit_radius_px - 1.0):
		position = StageWallObstacle.resolve_circle_collision(position, hit_radius_px)

func _draw() -> void:
	# 接地椭圆阴影
	draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, hit_radius_px * 1.02, Color(0.03, 0.05, 0.09, 0.56))
	if is_frost_slowed() and not is_dead:
		draw_circle(Vector2.ZERO, hit_radius_px * 1.24, Color(0.42, 0.88, 1.0, 0.28))
		draw_arc(Vector2.ZERO, hit_radius_px * 1.26, 0.0, TAU, 24, Color(0.85, 1.95, 2.45, 0.92), 2.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 仅在受伤后展示极简头顶/脚下微型血条
	if current_hp < max_hp and not is_dead:
		var bar_w: float = 34.0
		var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, 18.0, bar_w, 4.0), Color(0.05, 0.07, 0.11, 0.86), true)
		draw_rect(Rect2(-bar_w * 0.5, 18.0, bar_w * ratio, 4.0), Color(0.98, 0.32, 0.42, 0.96), true)
	# 精英怪脚下紧凑黄色失衡心态条
	if stagger_enabled and not is_boss_enemy and not is_dead and (stagger_current > 0.5 or is_stagger_broken()):
		var sb_w: float = 42.0
		var sr: float = get_stagger_ratio()
		draw_rect(Rect2(-sb_w * 0.5, 24.0, sb_w, 3.5), Color(0.06, 0.05, 0.09, 0.88), true)
		var scol: Color = Color(1.0, 0.44, 0.18, 1.0) if is_stagger_broken() else Color(1.0, 0.86, 0.24, 0.96)
		draw_rect(Rect2(-sb_w * 0.5, 24.0, sb_w * sr, 3.5), scol, true)
	# 失衡破防或硬控眩晕期：头顶旋转星星提示（眩晕为天青金星，破防为亮金星）
	if (is_stagger_broken() or is_stunned()) and not is_dead:
		var t_spin: float = float(Time.get_ticks_msec()) * 0.009
		var star_y: float = -(hit_radius_px + 26.0)
		var outer_col: Color = Color(2.2, 1.88, 0.30, 0.98) if is_stagger_broken() else Color(0.55, 2.10, 2.45, 0.96)
		for si: int in range(3):
			var a: float = t_spin + float(si) * (TAU / 3.0)
			var sp: Vector2 = Vector2(cos(a) * 24.0, star_y + sin(a) * 7.5)
			draw_circle(sp, 4.8, outer_col)
			draw_circle(sp, 2.2, Color(1.0, 1.0, 1.0, 1.0))
	# 烈焰灼烧期：周身跳动橙红火苗提示
	if is_burning() and not is_dead:
		var t_burn: float = float(Time.get_ticks_msec()) * 0.012
		for fi: int in range(3):
			var phase: float = t_burn + float(fi) * 2.09
			var fx: float = cos(phase * 0.85) * (hit_radius_px * 0.65)
			var fy: float = -4.0 - fmod(phase * 10.0, hit_radius_px * 1.15)
			var fr: float = lerpf(6.5, 2.2, clampf(-fy / maxf(hit_radius_px * 1.2, 16.0), 0.0, 1.0))
			draw_circle(Vector2(fx, fy), fr, Color(2.25, 0.72, 0.16, 0.82))
			draw_circle(Vector2(fx, fy), fr * 0.50, Color(2.45, 2.08, 0.72, 0.92))

## 绘制 Boss 登场霸体护盾与高频爆发自适应减伤光环（供各 Boss 子类 _draw 统一调用）。
func _draw_boss_anti_melt_shield() -> void:
	if not is_boss_enemy or is_dead:
		return
	var t_now: float = float(Time.get_ticks_msec()) * 0.006
	if _boss_entrance_armor_timer > _EPSILON:
		var u: float = clampf(_boss_entrance_armor_timer / BOSS_ENTRANCE_ARMOR_SEC, 0.0, 1.0)
		var shield_r: float = hit_radius_px + 26.0
		draw_circle(Vector2.ZERO, shield_r, Color(0.28, 0.88, 1.0, 0.14 * u))
		draw_arc(Vector2.ZERO, shield_r, 0.0, TAU, 48, Color(0.45, 2.15, 2.55, 0.88 * u), 3.6, true)
		for i: int in range(4):
			var a0: float = t_now + float(i) * (TAU * 0.25)
			draw_arc(Vector2.ZERO, shield_r + 6.0, a0, a0 + 0.72, 12, Color(2.25, 1.86, 0.34, 0.92 * u), 2.8, true)
	elif _boss_window_damage > maxf(max_hp * BOSS_WINDOW_DPS_CAP_RATIO, 60.0):
		var pulse: float = 0.55 + 0.45 * sin(t_now * 2.4)
		var shield_r2: float = hit_radius_px + 22.0
		draw_arc(Vector2.ZERO, shield_r2, t_now, t_now + 2.2, 24, Color(2.15, 1.42, 0.26, 0.72 * pulse), 2.8, true)
		draw_arc(Vector2.ZERO, shield_r2, t_now + PI, t_now + PI + 2.2, 24, Color(2.15, 1.42, 0.26, 0.72 * pulse), 2.8, true)

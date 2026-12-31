class_name PlayerController
extends CharacterBody2D
## 阶段一主角控制器（集成手感调优、Ease-Out 冲刺曲线、0.12s 输入缓冲、残影与标准美术槽位）。
##
## 职责范围：
## - 8 方向平滑无惯性移动（default_move_speed 默认 260 px/s 可在 Inspector 微调，0.04s 加速，0.03s 刹停）；
## - 冲刺（0.18s Ease-Out 前 40% 高速爆发 / 后 60% 顺滑收尾、0.22s 无敌帧、2.2s 冷却下限 0.8s、0.12s 输入缓冲）；
## - 挤压拉伸动画（Squash & Stretch）、冲刺 0.03s 青蓝残影与 0.18s 全屏极坐标速度线反馈；
## - 4 方向身体朝向状态机（Down / Up / Side + flip_h，1.15 滞回死区防抖）与统一 2.5px 深炭色外描边材质；
## - 严格动作态优先级：Death > UltCutIn > Dash > Move > Idle（HurtFlash 仅视觉叠加，不打断动作态）；
## - 独立 WeaponPivot 360° 旋转、默认自动索敌、轻量手动瞄准（松开 0.25s 后平滑切回）、左侧 flip_v 与朝上 z_index = -1；
## - 驱动 GrazeRing（Layer 6，半径 44 px，仅检 Layer 4）与 GrazeSystem 结算。

## 物理层位掩码常量（对齐 project.godot）。
const LAYER_PLAYER_HURTBOX: int = 1 << 0
const LAYER_ENEMY_BODY: int = 1 << 1
const LAYER_ENEMY_HAZARD: int = 1 << 3
const LAYER_GRAZE_RING: int = 1 << 5
const LAYER_ENVIRONMENT: int = 1 << 6

## 实机手感调优后的默认基础移动速度（px/s；绑定 CharacterData 时仍优先读取其配置）。
const DEFAULT_MOVE_SPEED: float = 260.0
## 起步加速至满速耗时（秒）。
const ACCEL_TIME_SEC: float = 0.04
## 松手刹停至静止耗时（秒）。
const DECEL_TIME_SEC: float = 0.03
## 真实受击盒尺寸（px，使用 CapsuleShape2D(radius=10, height=24) 实现非缩放 20×24 椭圆胶囊）。
const HURTBOX_WIDTH_PX: float = 20.0
const HURTBOX_HEIGHT_PX: float = 24.0
## 受击后无敌保护时长（秒）。
const HURT_IFRAMES_SEC: float = 0.65
## 冲刺位移持续时长（秒）。
const DASH_DURATION_SEC: float = 0.18
## 冲刺曲线基准速度（px/s）。
const DASH_SPEED: float = 620.0
## Ease-Out 爆发曲线拐点（前 40% 高速爆发，后 60% 顺滑收尾）。
const DASH_BURST_SPLIT: float = 0.40
## 冲刺起手峰值速度倍率（620 * 1.55 = 961 px/s）。
const DASH_PEAK_SPEED_MULT: float = 1.55
## 冲刺 40% 拐点速度倍率（620 * 1.25 = 775 px/s）。
const DASH_MID_SPEED_MULT: float = 1.25
## 冲刺收尾速度倍率（620 * 0.42 = 260.4 px/s，无缝衔接 260 px/s 常规奔跑）。
const DASH_END_SPEED_MULT: float = 0.42
## 冲刺输入缓冲窗口时长（秒）：冷却剩余 <= 0.12s 时按键会在归零瞬间自动冲刺。
const DASH_INPUT_BUFFER_SEC: float = 0.12
## 冲刺无敌帧时长（秒）。
const DASH_IFRAMES_SEC: float = 0.22
## 默认冲刺基础冷却时间（秒）。
const DEFAULT_DASH_COOLDOWN_SEC: float = 2.2
## 冲刺有效冷却绝对下限（秒，任何减冷却均不得低于此值）。
const MIN_DASH_COOLDOWN_SEC: float = 0.8
## 冲刺期间残影生成间隔（秒）。
const GHOST_TRAIL_INTERVAL_SEC: float = 0.03
## 冲刺触发全屏极坐标速度线的峰值强度与时长。
const DASH_SPEEDLINES_DURATION_SEC: float = 0.18
const DASH_SPEEDLINES_INTENSITY: float = 0.52
## 身体 4 方向切换滞回比（abs(y) > abs(x) * 1.15 时切为 Up/Down）。
const FACING_HYSTERESIS_RATIO: float = 1.15
## 手动瞄准松开后切回自动索敌的平滑延迟（秒）。
const MANUAL_AIM_RELEASE_DELAY_SEC: float = 0.25
## 默认智能索敌射程（px）。
const AUTO_AIM_RANGE_PX: float = 520.0
## 自动索敌平滑回转角速度（rad/s）。
const AUTO_AIM_RETURN_TURN_SPEED: float = 14.0
## 手柄右摇杆切入手动瞄准的死区阈值。
const RIGHT_STICK_DEADZONE: float = 0.25
## 武器节点朝向渲染层级（相对 Player）。
const WEAPON_Z_BEHIND: int = -1
const WEAPON_Z_FRONT: int = 1
## 默认自动索敌节点分组名。
const AIM_TARGET_GROUP: StringName = &"aim_targets"
## 默认经验球磁吸拾取半径（px，对齐阶段一第四步基线）。
const DEFAULT_PICKUP_RADIUS_PX: float = 140.0
## 负面代价词条扣减最大生命时的安全下限。
const MIN_MAX_HP_FLOOR: float = 50.0
## 负面代价词条扣减移速时的安全下限（px/s）。
const MIN_MOVE_SPEED_FLOOR: float = 140.0
## 绝境锁血《他出了一个名刀司命》无敌持续时长（秒）与 Lv.1–Lv.3 冷却表。
const DEATH_DEFY_INVULN_DURATION_SEC: float = 1.0
const DEATH_DEFY_COOLDOWNS: Array[float] = [55.0, 44.0, 34.0]
const DEATH_DEFY_OVERLAY_TARGET_PX: float = 112.0
## 橘福福等多态角色冲刺结束后维持攻击立绘的收招窗口时长（秒）。
const DASH_POSE_RECOVERY_SEC: float = 0.15
## 局内待机/移动呼吸缩放动画参数（让单张 Q 版立绘在地图中自然起伏放大缩小，保持鲜活动态感）。
const BREATH_IDLE_SPEED_RAD: float = 3.8
const BREATH_MOVE_SPEED_RAD: float = 5.4
const BREATH_AMP_X: float = 0.068
const BREATH_AMP_Y: float = 0.088
const RUN_LEAN_MAX_RAD: float = 0.085
## 《会赢的！》腰斩上下半身分离比例（保留顶部 54% 头部与上半身，底部 46% 下半身长腿跑走）与受击盒缩小倍率。
const NAH_ID_WIN_SPLIT_RATIO: float = 0.54
const NAH_ID_WIN_HURTBOX_SCALE: float = 0.70

## 零代码美术替换约定的默认贴图路径（将正式 2.5 头身 PNG 放入 res://assets/art/ 即可生效）。
const ART_PATH_DOWN: String = "res://assets/art/spr_char_player_down.png"
const ART_PATH_UP: String = "res://assets/art/spr_char_player_up.png"
const ART_PATH_SIDE: String = "res://assets/art/spr_char_player_side.png"
const ART_PATH_WEAPON_W01: String = "res://assets/art/tex_wpn_w01.png"

const _HURT_FLASH_DURATION_SEC: float = 0.10
const _GRAZE_SPARK_FLASH_SEC: float = 0.14
const _GRAZE_SUCCESS_FLASH_SEC: float = 0.24
const _SQUASH_RECOVER_SPEED: float = 18.0
const _WEAPON_SWING_RECOVER_SPEED: float = 16.0
const _WEAPON_RECOIL_RECOVER_PX_PER_SEC: float = 54.0
const _BODY_BASE_OFFSET: Vector2 = Vector2(0.0, -14.0)
const _EPSILON: float = 1e-6

## 仅有的 3 套身体视觉朝向态（朝左由 SIDE + flip_h = true 镜像实现）。
enum FacingDirection {
	DOWN = 0,
	UP = 1,
	SIDE = 2,
}

## 动作状态机（数值越大优先级越高：Death > UltCutIn > Dash > Move > Idle）。
enum ActionState {
	IDLE = 0,
	MOVE = 1,
	DASH = 2,
	ULT_CUT_IN = 3,
	DEATH = 4,
}

class _ManualAimInput extends RefCounted:
	var active: bool = false
	var direction: Vector2 = Vector2.ZERO

## 成功起手冲刺时发出的本地信号。
signal dash_started(direction: Vector2)
## 身体朝向或镜像状态变更时发出的本地信号。
signal facing_changed(facing: FacingDirection, flipped_h: bool)
## 主动作状态变更时发出的本地信号。
signal action_state_changed(new_state: ActionState)
## 触发《他出了一个名刀司命》绝境锁血时发出的信号（供 HUD 播报与测试断言）。
signal death_defy_triggered(cooldown_sec: float)
## 触发《会赢的！》下半身分离逃跑时发出的信号（携带独立逃跑的下半身实体）。
signal body_split_triggered(lower_body: Node2D)

## 可选角色静态配置（留空时采用下方导出默认值与第十八章 SSOT 常量）。
@export var character_data: CharacterData = null
## 无 CharacterData 覆盖时的基础移动速度（px/s，可在 Inspector 直接微调手感）。
@export var default_move_speed: float = DEFAULT_MOVE_SPEED:
	set(value):
		default_move_speed = maxf(value, 1.0)
		if character_data == null:
			move_speed = default_move_speed
## 自动索敌检测半径（px）。
@export var auto_aim_range_px: float = AUTO_AIM_RANGE_PX
## 基础经验球拾取磁吸半径（px）。
@export var base_pickup_radius_px: float = DEFAULT_PICKUP_RADIUS_PX
## 冲刺冷却乘法修正系数（例如 0.8 表示 -20%，最终结果仍受 0.8s 下限钳制）。
@export var dash_cooldown_multiplier: float = 1.0
## 冲刺冷却固定缩减秒数（最终结果仍受 0.8s 下限钳制）。
@export var dash_cooldown_flat_reduction: float = 0.0
## 零代码美术替换槽位：朝下/朝上/侧向身体精灵与默认武器贴图。
@export_group("Art Slots")
@export var custom_texture_down: Texture2D = null
@export var custom_texture_up: Texture2D = null
@export var custom_texture_side: Texture2D = null
@export var custom_weapon_texture: Texture2D = null

## 最大生命值。
var max_hp: float = 110.0
## 当前生命值。
var current_hp: float = 110.0
## 当前基础移动速度（px/s）。
var move_speed: float = DEFAULT_MOVE_SPEED
## 主动战术技能（如 S01 紧急加班咖啡）提供的临时移速倍率（结束精准归回 1.0）。
var skill_speed_multiplier: float = 1.0
## 场地机关（如二关服务器过热喷口冲刺穿过）提供的临时移速倍率。
var vent_speed_multiplier: float = 1.0
## 敌方减速效果（如 PPT 画饼师回旋大饼命中）施加的临时移速倍率（默认 1.0）。
var slow_speed_multiplier: float = 1.0
## 狂热时间（Fever Time）提供的临时移速倍率（常规 1.0，Fever 期间 1.15）。
var fever_speed_multiplier: float = 1.0
## 局内永久移速倍率修正（如 S23《你跑不过你信吗》竞速赢 +10% / 输 -10%，持续整局不衰减）。
var permanent_speed_multiplier: float = 1.0
## 隐藏双遗物融合《复活甲 · 彻底疯狂》（同时持有 S03 名刀司命 + R14 熬夜护心丸激活）。
var has_revive_armor_fusion: bool = false
## 是否显示 S01 紧急加班咖啡暖金提神光晕 VFX。
var coffee_aura_active: bool = false
## 基础暴击率（默认 0.10 = 10%）。
var base_crit_chance: float = 0.10
## 当前生效的经验球磁吸拾取半径（px）。
var pickup_radius_px: float = DEFAULT_PICKUP_RADIUS_PX
## 是否在脚下绘制淡青蓝拾取范围细线提示圈。
var show_pickup_radius_ring: bool = true
## 《他出了一个名刀司命》技能等级（0=未拥有，1..3=Lv.1..Lv.3）。
var death_defy_level: int = 0
var _death_defy_invuln_timer: float = 0.0
var _death_defy_cooldown_timer: float = 0.0
var _death_defy_overlay_sprite: Sprite2D = null
var _death_defy_overlay_timer: float = 0.0
var _death_defy_overlay_base_scale: float = 0.22
## 是否绘制调试用受击椭圆线框（正常游戏默认关闭，按 F3 调试时开启）。
@export var show_debug_hurtbox: bool = false
## 临时粉金护盾值（如 S12《爱你老己》溢出治疗转化的护盾，优先吸收受击伤害）。
var temp_shield_hp: float = 0.0
var _temp_shield_timer: float = 0.0
var _temp_crit_bonus: float = 0.0
var _temp_crit_timer: float = 0.0
var _weifeng_timer: float = 0.0
var _weifeng_duration: float = 5.0
var _weifeng_crit_dmg_bonus: float = 0.0
var _weifeng_dmg_reduction: float = 0.0
## 最大冲刺充能次数。
var max_dash_charges: int = 1
## 当前可用冲刺充能次数。
var current_dash_charges: int = 1
## 基础冲刺冷却（秒，未叠加修正前）。
var base_dash_cooldown: float = DEFAULT_DASH_COOLDOWN_SEC
## 当前冲刺充能剩余冷却（秒）。
var dash_cooldown_remaining: float = 0.0
## 逻辑战斗速度向量（单位为未缩放战斗时间下的 px/s）。
var move_velocity: Vector2 = Vector2.ZERO
## 当前冲刺锁定方向（单位向量）。
var dash_direction: Vector2 = Vector2.RIGHT
## 当前身体视觉朝向（DOWN / UP / SIDE）。
var facing: FacingDirection = FacingDirection.DOWN
## 身体精灵是否水平镜像（仅 SIDE 且朝左时为 true）。
var body_flip_h: bool = false
## 当前最高优先级动作状态。
var action_state: ActionState = ActionState.IDLE
## 当前武器瞄准角度（弧度）。
var aim_angle: float = 0.0
## 当前武器瞄准单位向量。
var aim_direction: Vector2 = Vector2.RIGHT
## 当前是否仍处于手动瞄准锁定态（含松开后 0.25s 缓冲期）。
var is_manual_aim_active: bool = false
## 是否已触发《会赢的！》上下半身分离态（本局余下战斗永久仅保留上半身悬浮作战）。
var is_upper_body_only: bool = false
var _body_halves_cache: Dictionary = {}
## 是否已死亡。
var is_dead: bool = false
## 绑定的单局运行状态（若外部未注入，自动创建独立实例供擦弹遥测使用）。
var run_state: RunState = null

@onready var body_sprite: Sprite2D = $BodySprite
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_sprite: Sprite2D = $WeaponPivot/WeaponSprite
@onready var hurtbox: Area2D = $Hurtbox
@onready var graze_ring: Area2D = $GrazeRing
@onready var graze_system: GrazeSystem = $GrazeSystem

var _dash_timer: float = 0.0
var _dash_iframes_timer: float = 0.0
var _dash_buffer_timer: float = 0.0
var _buffered_dash_dir: Vector2 = Vector2.ZERO
var _ghost_spawn_timer: float = 0.0
var _hurt_iframes_timer: float = 0.0
var _vanish_phase_timer: float = 0.0
var _vent_speed_timer: float = 0.0
var _slow_timer: float = 0.0
var _external_pull_velocity: Vector2 = Vector2.ZERO
var _hurt_flash_timer: float = 0.0
var _graze_spark_timer: float = 0.0
var _graze_success_timer: float = 0.0
var _manual_aim_release_timer: float = 0.0
var _move_bob_phase: float = 0.0
var _breath_phase: float = 0.0
var _body_tilt_rad: float = 0.0
var _squash_scale: Vector2 = Vector2.ONE
var _body_base_scale: float = 0.5
var _body_offset_base: Vector2 = _BODY_BASE_OFFSET
var _body_bob_scale: float = 1.0
var _weapon_recoil_px: float = 0.0
var _weapon_swing_rad: float = 0.0
var _was_dashing: bool = false
var _was_moving: bool = false
var _was_draw_animated: bool = false
var _is_ult_cutin_active: bool = false
var _last_input_dir: Vector2 = Vector2.ZERO
var _override_aim_targets: Array[Node2D] = []
var _has_override_aim_targets: bool = false
var _body_material: ShaderMaterial = null
var _tex_down: Texture2D = null
var _tex_up: Texture2D = null
var _tex_side: Texture2D = null
var _tex_dash: Texture2D = null
var _use_idle_when_stopped: bool = false
var _dash_pose_timer: float = 0.0
var _dash_pose_flip_h: bool = false
var _tex_weapon: Texture2D = null

func _ready() -> void:
	_configure_collision_contracts()
	_apply_character_data()
	if run_state == null:
		run_state = RunState.new()
	graze_system.setup(graze_ring, run_state, global_position)
	if not graze_system.graze_spark_triggered.is_connected(_on_graze_spark_triggered):
		graze_system.graze_spark_triggered.connect(_on_graze_spark_triggered)
	_build_visual_slots()
	_sync_facing_visuals()
	_sync_weapon_visuals()
	_sync_state_visuals()
	queue_redraw()

func _physics_process(delta: float) -> void:
	var engine_scale: float = Engine.time_scale
	var real_delta: float = delta / engine_scale if engine_scale > 0.0 else delta
	var combat_delta: float = TimeManager.get_entity_delta(self, real_delta)
	var raw_input: Vector2 = _read_move_input()
	var dash_pressed: bool = Input.is_action_just_pressed(&"dash")
	var manual_aim: _ManualAimInput = _read_manual_aim_input()
	step_simulation(combat_delta, raw_input, dash_pressed, manual_aim.active, manual_aim.direction, delta)

## 返回身体精灵绑定的统一外描边 + 受击闪白材质（供 VFXManager 调用）。
func get_hit_flash_material() -> ShaderMaterial:
	return _body_material

## 返回主角当前基础暴击率（不含临时擦弹专注加成）。
func get_base_crit_chance() -> float:
	return base_crit_chance + (_temp_crit_bonus if _temp_crit_timer > _EPSILON else 0.0)

## 返回当前生效的经验球磁吸拾取半径（px）。
func get_pickup_radius_px() -> float:
	return pickup_radius_px

## 返回叠加主动技能、喷口加速、狂热时间、永久竞速修正与敌方短暂减速后的当前有效移动速度上限（px/s）。
func get_effective_move_speed() -> float:
	return move_speed * clampf(permanent_speed_multiplier, 0.40, 3.0) * maxf(skill_speed_multiplier, 0.1) * maxf(vent_speed_multiplier, 0.1) * maxf(fever_speed_multiplier, 0.1) * clampf(slow_speed_multiplier, 0.45, 1.0)

## 施加短暂轻度减速（例如 PPT 画饼师回旋镖命中，默认 0.78x 持续 1.2s）。
func apply_brief_slow(mult: float = 0.78, duration_sec: float = 1.2) -> void:
	if is_weifeng_active():
		return
	slow_speed_multiplier = minf(slow_speed_multiplier, clampf(mult, 0.55, 1.0))
	_slow_timer = maxf(_slow_timer, maxf(duration_sec, 0.1))

## 施加外部温和牵引速度（如内卷漩涡怪引力环，冲刺时自动免疫且不锁死操作）。
func apply_external_pull(pull_velocity: Vector2) -> void:
	if is_dead or is_dashing() or _is_ult_cutin_active or is_weifeng_active():
		return
	_external_pull_velocity += pull_velocity

## 触发二关服务器过热喷口冲刺加速 Buff（持续 duration_sec 秒，刷新取最大值）。
func apply_vent_speed_boost(mult: float = 1.25, duration_sec: float = 2.5) -> void:
	vent_speed_multiplier = maxf(vent_speed_multiplier, clampf(mult, 1.0, 2.5))
	_vent_speed_timer = maxf(_vent_speed_timer, maxf(duration_sec, 0.1))

## 赋予临时霓虹无敌护盾（如黑市购买满血+护盾，刷新取最大剩余无敌时长）。
func grant_shield_invuln(duration_sec: float = 3.0) -> void:
	_hurt_iframes_timer = maxf(_hurt_iframes_timer, maxf(duration_sec, 0.1))
	queue_redraw()

## 替换当前角色的三向身体贴图并立即重算缩放与刷新显示（用于多角色与高分辨率立绘切换）。
func set_character_sprites(tex_down: Texture2D, tex_up: Texture2D, tex_side: Texture2D) -> void:
	if tex_down != null:
		_tex_down = tex_down
	if tex_up != null:
		_tex_up = tex_up
	if tex_side != null:
		_tex_side = tex_side
	_recompute_body_scale()
	_sync_facing_visuals()
	_sync_state_visuals()

## 配置角色专属冲刺攻击姿态贴图与静止自动切回待机立绘策略（用于橘福福 4 态立绘联动）。
func set_character_action_sprites(tex_dash: Texture2D, use_idle_when_stopped: bool = false) -> void:
	_tex_dash = tex_dash
	_use_idle_when_stopped = use_idle_when_stopped
	_dash_pose_timer = 0.0
	_sync_facing_visuals()
	_sync_state_visuals()

## 查询当前是否处于专属冲刺/收招攻击姿态（供动画校验与自动化测试使用）。
func is_dash_pose_active() -> bool:
	return _tex_dash != null and (is_dashing() or _dash_pose_timer > _EPSILON)

## 开关 S01 紧急加班咖啡暖金提神光晕可视化效果。
func set_coffee_aura_active(active: bool) -> void:
	if coffee_aura_active == active:
		return
	coffee_aura_active = active
	queue_redraw()

## 增加经验球磁吸拾取半径并刷新脚下提示圈。
func add_pickup_radius_bonus(delta_px: float) -> void:
	pickup_radius_px = maxf(pickup_radius_px + delta_px, 24.0)
	queue_redraw()

## 增加全局常驻暴击率加成（与擦弹专注 Buff 叠加）。
func add_crit_chance_bonus(delta_crit: float) -> void:
	base_crit_chance = maxf(base_crit_chance + delta_crit, 0.0)

## 赋予限时暴击率增益（如 S22 疯狂暴击时刻：8.0s 暴击率 +60%）。
func apply_temp_crit_boost(bonus_crit: float, duration_sec: float) -> void:
	if is_dead or bonus_crit <= 0.0 or duration_sec <= 0.0:
		return
	_temp_crit_bonus = maxf(_temp_crit_bonus, bonus_crit)
	_temp_crit_timer = maxf(_temp_crit_timer, duration_sec)

## 查询当前限时暴击率增益。
func get_temp_crit_bonus() -> float:
	return _temp_crit_bonus if _temp_crit_timer > _EPSILON else 0.0

## 赋予橘福福专属【威风】强化态（5s 霸体免疫减速与牵引 + 减伤 + 暴伤加成）。
func apply_weifeng_buff(duration_sec: float = 5.0, crit_dmg_bonus: float = 0.45, dmg_reduction: float = 0.35) -> void:
	if is_dead or duration_sec <= 0.0:
		return
	_weifeng_duration = maxf(duration_sec, 0.1)
	_weifeng_timer = maxf(_weifeng_timer, _weifeng_duration)
	_weifeng_crit_dmg_bonus = maxf(_weifeng_crit_dmg_bonus, clampf(crit_dmg_bonus, 0.0, 2.0))
	_weifeng_dmg_reduction = maxf(_weifeng_dmg_reduction, clampf(dmg_reduction, 0.0, 0.70))
	slow_speed_multiplier = 1.0
	_slow_timer = 0.0
	DamagePipeline.set_bonus_crit_damage_multiplier(_weifeng_crit_dmg_bonus)
	queue_redraw()

## 查询当前是否处于【威风】霸体/暴伤强化态。
func is_weifeng_active() -> bool:
	return _weifeng_timer > _EPSILON

## 查询【威风】剩余秒数。
func get_weifeng_remaining() -> float:
	return maxf(_weifeng_timer, 0.0)

## 查询【威风】当前暴伤加成倍率。
func get_weifeng_crit_damage_bonus() -> float:
	return _weifeng_crit_dmg_bonus if _weifeng_timer > _EPSILON else 0.0

## 立即清除【威风】状态及全局 DamagePipeline 暴伤加成（死亡、重置、离树时调用，杜绝跨局状态泄漏）。
func _clear_weifeng_buff() -> void:
	_weifeng_timer = 0.0
	_weifeng_crit_dmg_bonus = 0.0
	_weifeng_dmg_reduction = 0.0
	DamagePipeline.set_bonus_crit_damage_multiplier(0.0)

## 调整最大生命值（最低保留 MIN_MAX_HP_FLOOR），可选同步回复指定生命值。
func add_max_hp(delta_hp: float, heal_amount: float = 0.0) -> void:
	max_hp = maxf(max_hp + delta_hp, MIN_MAX_HP_FLOOR)
	if heal_amount > 0.0 and not is_dead:
		current_hp = minf(current_hp + heal_amount, max_hp)
	else:
		current_hp = minf(current_hp, max_hp)

## 溢出治疗转化为临时护盾的比例（由「整活续航 2 阶」羁绊赋予 0.60，默认 0.0）。
var overheal_to_shield_ratio: float = 0.0

## 回复主角生命值（不超过 max_hp；若启用溢出转护盾，多余治疗按比例转为临时护盾）。
func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var before: float = current_hp
	current_hp = minf(current_hp + amount, max_hp)
	var gained: float = current_hp - before
	var overflow: float = maxf(amount - gained, 0.0)
	if overflow > 0.01 and overheal_to_shield_ratio > 0.0:
		add_temp_shield(overflow * overheal_to_shield_ratio, 6.0)
	return gained

## 赋予临时护盾（上限为 max_hp * 0.65，优先抵挡受击伤害，到期自动消散）。
func add_temp_shield(amount: float, duration_sec: float = 5.0) -> float:
	if is_dead or amount <= 0.0 or duration_sec <= 0.0:
		return temp_shield_hp
	var cap: float = maxf(max_hp * 0.65, 40.0)
	temp_shield_hp = minf(temp_shield_hp + amount, cap)
	_temp_shield_timer = maxf(_temp_shield_timer, duration_sec)
	queue_redraw()
	return temp_shield_hp

## 返回当前临时护盾值。
func get_temp_shield_hp() -> float:
	return temp_shield_hp

## 返还一定比例的冲刺剩余冷却（例如 S12《爱你老己》提神回充）。
func refund_dash_cooldown_ratio(ratio: float) -> void:
	if ratio <= 0.0:
		return
	if current_dash_charges < max_dash_charges and dash_cooldown_remaining > 0.0:
		dash_cooldown_remaining = maxf(dash_cooldown_remaining * (1.0 - clampf(ratio, 0.0, 1.0)), 0.0)
		if dash_cooldown_remaining <= _EPSILON:
			current_dash_charges = mini(current_dash_charges + 1, max_dash_charges)
			dash_cooldown_remaining = get_effective_dash_cooldown() if current_dash_charges < max_dash_charges else 0.0

## 乘法缩减冲刺冷却（ratio = 0.10 表示 -10%，最终有效冷却仍由 0.8s 下限保护）。
func add_dash_cooldown_reduction_ratio(ratio: float) -> void:
	var factor: float = clampf(1.0 - ratio, 0.1, 2.0)
	dash_cooldown_multiplier = maxf(dash_cooldown_multiplier * factor, 0.05)

## 增量调整当前基础移动速度（最低保留 MIN_MOVE_SPEED_FLOOR）。
func add_move_speed_delta(delta_speed: float) -> void:
	move_speed = maxf(move_speed + delta_speed, MIN_MOVE_SPEED_FLOOR)

## 永久按百分比调整移动速度倍率（delta_ratio = +0.10 表示永久 +10%，-0.10 表示永久 -10%，保底 0.40×）。
func add_permanent_speed_ratio(delta_ratio: float) -> float:
	permanent_speed_multiplier = clampf(permanent_speed_multiplier + delta_ratio, 0.40, 3.0)
	return permanent_speed_multiplier

## 返回当前永久移速倍率修正（默认 1.0）。
func get_permanent_speed_multiplier() -> float:
	return permanent_speed_multiplier

## 恢复角色全部局内遗物/强化属性修正至初始默认值。
func reset_stat_modifiers() -> void:
	dash_cooldown_multiplier = 1.0
	dash_cooldown_flat_reduction = 0.0
	skill_speed_multiplier = 1.0
	vent_speed_multiplier = 1.0
	_vent_speed_timer = 0.0
	slow_speed_multiplier = 1.0
	_slow_timer = 0.0
	fever_speed_multiplier = 1.0
	permanent_speed_multiplier = 1.0
	has_revive_armor_fusion = false
	overheal_to_shield_ratio = 0.0
	_external_pull_velocity = Vector2.ZERO
	coffee_aura_active = false
	temp_shield_hp = 0.0
	_temp_shield_timer = 0.0
	_temp_crit_bonus = 0.0
	_temp_crit_timer = 0.0
	_weifeng_timer = 0.0
	_weifeng_crit_dmg_bonus = 0.0
	_weifeng_dmg_reduction = 0.0
	DamagePipeline.set_bonus_crit_damage_multiplier(0.0)
	death_defy_level = 0
	_death_defy_invuln_timer = 0.0
	_death_defy_cooldown_timer = 0.0
	_clear_death_defy_overlay()
	is_upper_body_only = false
	if hurtbox != null:
		hurtbox.scale = Vector2.ONE
	pickup_radius_px = base_pickup_radius_px
	_apply_character_data()
	_sync_facing_visuals()
	queue_redraw()

## 设置《他出了一个名刀司命》保命技能等级（0..3；Lv.1=40s / Lv.2=30s / Lv.3=22s 冷却）。
func set_death_defy_level(lv: int) -> void:
	death_defy_level = clampi(lv, 0, DEATH_DEFY_COOLDOWNS.size())
	if death_defy_level > 0:
		_death_defy_cooldown_timer = minf(_death_defy_cooldown_timer, get_death_defy_cooldown_duration())

## 返回当前等级对应的名刀司命冷却时长（秒）。
func get_death_defy_cooldown_duration() -> float:
	if death_defy_level <= 0:
		return 0.0
	var idx: int = clampi(death_defy_level - 1, 0, DEATH_DEFY_COOLDOWNS.size() - 1)
	return DEATH_DEFY_COOLDOWNS[idx]

## 返回名刀司命剩余冷却时间（秒）。
func get_death_defy_cooldown_remaining() -> float:
	return _death_defy_cooldown_timer

## 当前是否处于名刀司命 1.0 秒绝对无敌锁血状态。
func is_death_defy_invulnerable() -> bool:
	return _death_defy_invuln_timer > _EPSILON

## 返回角色身上正在播放的名刀司命素材1淡出 Sprite2D（无播放时返回 null）。
func get_death_defy_overlay_sprite() -> Sprite2D:
	if _death_defy_overlay_sprite != null and is_instance_valid(_death_defy_overlay_sprite):
		return _death_defy_overlay_sprite
	return null

## 激活《会赢的！》2.5 腰斩形态：下半身分离并直接长腿跑离战场，本局余下时间永久只保留上半身悬浮作战。
func activate_nah_id_win_split(escape_dir: Vector2 = Vector2.ZERO) -> SkillNahIdWinLowerBody:
	if is_upper_body_only:
		return null
	var base_tex: Texture2D = body_sprite.texture if body_sprite != null and body_sprite.texture != null else _tex_down
	var halves: Dictionary = _get_body_halves(base_tex)
	var lower_tex: Texture2D = halves.get("lower", null) as Texture2D
	is_upper_body_only = true
	if hurtbox != null:
		hurtbox.scale = Vector2(NAH_ID_WIN_HURTBOX_SCALE, NAH_ID_WIN_HURTBOX_SCALE)
	_sync_facing_visuals()
	_sync_state_visuals()

	var resolved_dir: Vector2 = escape_dir.normalized() if escape_dir.length_squared() > _EPSILON else Vector2.ZERO
	if resolved_dir == Vector2.ZERO:
		var face_v: Vector2 = _facing_to_vector()
		resolved_dir = Vector2(-face_v.x if absf(face_v.x) > 0.2 else 1.0, 0.24).normalized()

	var legs: SkillNahIdWinLowerBody = SkillNahIdWinLowerBody.new()
	legs.configure(
		lower_tex,
		global_position,
		_body_base_scale,
		_body_offset_base,
		body_sprite.flip_h if body_sprite != null else false,
		resolved_dir
	)
	var host: Node = get_parent() if get_parent() != null else self
	host.add_child(legs)

	if is_inside_tree():
		VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -68.0), "会赢的!", Color(0.82, 1.42, 1.68, 1.0), 32)
		VFXManager.spawn_aura_pulse(global_position, 96.0, Color(0.95, 1.65, 1.95, 0.82), Color(0.28, 0.95, 1.65, 0.72), 0.30)
		VFXManager.trigger_screen_flash(0.16, 0.08, Color(0.86, 0.96, 1.0, 1.0))
		VFXManager.add_camera_trauma(0.24)
		AudioManager.play_sfx(&"sfx_skill_body_split", 0.04, 1.0, 0.08)

	body_split_triggered.emit(legs)
	queue_redraw()
	return legs

## 查询当前受击盒缩放系数（正常为 1.0，《会赢的！》仅剩上半身后缩至 0.70）。
func get_hurtbox_scale_factor() -> float:
	return hurtbox.scale.x if hurtbox != null else 1.0

func _get_body_halves(tex: Texture2D) -> Dictionary:
	if tex == null:
		return {}
	var key: int = tex.get_instance_id()
	if _body_halves_cache.has(key):
		return _body_halves_cache[key] as Dictionary
	var src: Image = tex.get_image()
	if src == null or src.is_empty():
		return {}
	var work: Image = src.duplicate() as Image
	if work.is_compressed():
		work.decompress()
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)
	var w: int = work.get_width()
	var h: int = work.get_height()
	var y_min: int = h
	var y_max: int = 0
	var step_x: int = maxi(int(floorf(float(w) / 32.0)), 1)
	for y: int in range(h):
		var row_opaque: bool = false
		var x: int = 0
		while x < w:
			if work.get_pixel(x, y).a > 0.12:
				row_opaque = true
				break
			x += step_x
		if row_opaque:
			if y < y_min:
				y_min = y
			if y > y_max:
				y_max = y
	if y_min >= y_max:
		y_min = 0
		y_max = h - 1
	var split_y: int = clampi(int(roundf(float(y_min) + float(y_max - y_min) * NAH_ID_WIN_SPLIT_RATIO)), 1, maxi(h - 1, 1))
	var upper_img: Image = work.duplicate() as Image
	upper_img.fill_rect(Rect2i(0, split_y, w, h - split_y), Color(0.0, 0.0, 0.0, 0.0))
	var lower_img: Image = work.duplicate() as Image
	lower_img.fill_rect(Rect2i(0, 0, w, split_y), Color(0.0, 0.0, 0.0, 0.0))
	var entry: Dictionary = {
		"upper": ImageTexture.create_from_image(upper_img),
		"lower": ImageTexture.create_from_image(lower_img),
		"split_y": split_y,
	}
	_body_halves_cache[key] = entry
	return entry

## 替换手持武器显示贴图（用于 W01/W02 切换反馈）。
func set_weapon_visual(tex: Texture2D) -> void:
	if tex == null:
		return
	_tex_weapon = tex
	if weapon_sprite != null:
		weapon_sprite.texture = tex

## 施加武器挥斩摆角或射击后坐位移脉冲，表现层自动弹性复位。
func apply_weapon_recoil(kick_px: float, swing_rad: float = 0.0) -> void:
	_weapon_recoil_px = kick_px
	if not is_zero_approx(swing_rad):
		_weapon_swing_rad = swing_rad
	_sync_weapon_visuals()

## 重新从 character_data 与导出默认值同步基础属性（方便在运行时注入 CharacterData）。
func apply_character_data(data: CharacterData = null) -> void:
	if data != null:
		character_data = data
	_apply_character_data()

## 采样冲刺 Ease-Out 爆发位移速度（前 40% 高速爆发，后 60% 顺滑收尾至常规跑速）。
func sample_dash_speed(normalized_progress: float) -> float:
	var t: float = clampf(normalized_progress, 0.0, 1.0)
	var mult: float = DASH_END_SPEED_MULT
	if t <= DASH_BURST_SPLIT:
		var local_t: float = t / DASH_BURST_SPLIT
		var eased_front: float = 1.0 - pow(1.0 - local_t, 2.0)
		mult = lerpf(DASH_PEAK_SPEED_MULT, DASH_MID_SPEED_MULT, eased_front)
	else:
		var local_t: float = (t - DASH_BURST_SPLIT) / (1.0 - DASH_BURST_SPLIT)
		var eased_tail: float = 1.0 - pow(1.0 - local_t, 2.4)
		mult = lerpf(DASH_MID_SPEED_MULT, DASH_END_SPEED_MULT, eased_tail)
	return DASH_SPEED * mult

## 绑定外部 RunState 并同步重置擦弹系统的位移追踪起点。
func bind_run_state(p_run_state: RunState) -> void:
	run_state = p_run_state
	if is_node_ready():
		graze_system.setup(graze_ring, run_state, global_position)

## 显式注入自动索敌候选目标列表（传入后优先生效于 aim_targets 分组）。
func set_auto_aim_targets(targets: Array[Node2D]) -> void:
	_override_aim_targets = targets
	_has_override_aim_targets = true

## 清除显式注入的自动索敌列表，恢复读取 aim_targets 分组。
func clear_auto_aim_targets_override() -> void:
	_override_aim_targets.clear()
	_has_override_aim_targets = false

## 设置觉醒奥义 Cut-in 锁定位移与无敌态（优先级仅次于 Death）。
func set_ult_cutin_active(active: bool) -> void:
	_is_ult_cutin_active = active
	if active:
		move_velocity = Vector2.ZERO
		_dash_buffer_timer = 0.0
	_sync_action_state(_last_input_dir)
	_sync_state_visuals()

## 按指定战斗逻辑时间步长推进移动、冲刺缓冲、朝向、瞄准、擦弹与受击检测（实机与测试共用）。
func step_simulation(
	combat_delta: float,
	raw_input: Vector2,
	dash_pressed: bool = false,
	manual_aim_active: bool = false,
	manual_aim_dir: Vector2 = Vector2.ZERO,
	physics_base_delta: float = -1.0
) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	var move_dir: Vector2 = raw_input.normalized() if raw_input.length_squared() > _EPSILON else Vector2.ZERO
	_last_input_dir = move_dir

	if dash_pressed and not is_dead and not _is_ult_cutin_active:
		if not try_start_dash(move_dir):
			_dash_buffer_timer = DASH_INPUT_BUFFER_SEC
			_buffered_dash_dir = move_dir

	if dt <= 0.0:
		_sync_action_state(move_dir)
		_sync_state_visuals()
		queue_redraw()
		return

	if _vent_speed_timer > 0.0:
		_vent_speed_timer = maxf(_vent_speed_timer - dt, 0.0)
		if _vent_speed_timer <= 0.00001:
			vent_speed_multiplier = 1.0
	if _slow_timer > 0.0:
		_slow_timer = maxf(_slow_timer - dt, 0.0)
		if _slow_timer <= 0.00001:
			slow_speed_multiplier = 1.0

	if is_dead:
		move_velocity = Vector2.ZERO
		_was_moving = false
	elif _is_ult_cutin_active:
		move_velocity = Vector2.ZERO
		_was_moving = false
	elif is_dashing():
		var progress: float = clampf(1.0 - (_dash_timer / DASH_DURATION_SEC), 0.0, 1.0)
		move_velocity = dash_direction * sample_dash_speed(progress)
	else:
		var eff_move_speed: float = get_effective_move_speed()
		if move_dir != Vector2.ZERO:
			if not _was_moving:
				_squash_scale = Vector2(0.92, 1.08)
			_was_moving = true
			var accel_rate: float = eff_move_speed / ACCEL_TIME_SEC
			move_velocity = move_velocity.move_toward(move_dir * eff_move_speed, accel_rate * dt)
			update_facing_from_direction(move_dir)
			_move_bob_phase += dt * 17.5
		else:
			_was_moving = false
			var decel_rate: float = eff_move_speed / DECEL_TIME_SEC
			move_velocity = move_velocity.move_toward(Vector2.ZERO, decel_rate * dt)
			_move_bob_phase = 0.0

	_integrate_motion(dt, physics_base_delta)
	var cd_before_tick: float = dash_cooldown_remaining
	var charges_before_tick: int = current_dash_charges
	var dash_before_tick: float = _dash_timer
	_tick_timers(dt)
	_try_consume_buffered_dash(dt, move_dir, cd_before_tick, charges_before_tick, dash_before_tick)

	var currently_dashing: bool = is_dashing()
	var dash_just_ended: bool = _was_dashing and not currently_dashing
	if dash_just_ended:
		_squash_scale = Vector2(1.16, 0.86)
		_dash_pose_timer = DASH_POSE_RECOVERY_SEC
	_was_dashing = currently_dashing

	if currently_dashing:
		_dash_pose_timer = DASH_POSE_RECOVERY_SEC
		_ghost_spawn_timer -= dt
		while _ghost_spawn_timer <= _EPSILON:
			_ghost_spawn_timer += GHOST_TRAIL_INTERVAL_SEC
			_emit_ghost_trail()
	elif not dash_just_ended and _dash_pose_timer > 0.0:
		_dash_pose_timer = maxf(_dash_pose_timer - dt, 0.0)

	graze_system.step(dt, global_position)

	if not is_dead:
		update_aim(dt, manual_aim_active, manual_aim_dir)
		if move_dir == Vector2.ZERO and not currently_dashing and is_manual_aim_active and facing == FacingDirection.SIDE:
			if aim_direction.x < -0.1:
				_set_facing(FacingDirection.SIDE, true)
			elif aim_direction.x > 0.1:
				_set_facing(FacingDirection.SIDE, false)

	if is_inside_tree() and not is_dead:
		_check_graze_overlaps()
		_check_hurtbox_overlaps()

	var squash_weight: float = clampf(1.0 - exp(-_SQUASH_RECOVER_SPEED * dt), 0.0, 1.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, squash_weight)
	if not is_dead and not _is_ult_cutin_active:
		var breath_speed: float = BREATH_MOVE_SPEED_RAD if _was_moving else BREATH_IDLE_SPEED_RAD
		_breath_phase = fmod(_breath_phase + dt * breath_speed, TAU)
	var target_tilt: float = 0.0
	if not is_dead and not _is_ult_cutin_active:
		if currently_dashing:
			target_tilt = clampf(dash_direction.x * 0.14, -0.14, 0.14)
		elif _was_moving:
			target_tilt = clampf(move_dir.x * RUN_LEAN_MAX_RAD, -RUN_LEAN_MAX_RAD, RUN_LEAN_MAX_RAD)
	_body_tilt_rad = lerpf(_body_tilt_rad, target_tilt, clampf(1.0 - exp(-14.0 * dt), 0.0, 1.0))
	_weapon_recoil_px = move_toward(_weapon_recoil_px, 0.0, _WEAPON_RECOIL_RECOVER_PX_PER_SEC * dt)
	var swing_weight: float = clampf(1.0 - exp(-_WEAPON_SWING_RECOVER_SPEED * dt), 0.0, 1.0)
	_weapon_swing_rad = lerpf(_weapon_swing_rad, 0.0, swing_weight)

	_sync_action_state(move_dir)
	_sync_facing_visuals()
	_sync_weapon_visuals()
	_sync_state_visuals()
	var draw_animated: bool = (
		coffee_aura_active
		or is_weifeng_active()
		or temp_shield_hp > 0.5
		or is_upper_body_only
		or _graze_success_timer > _EPSILON
		or _graze_spark_timer > _EPSILON
		or is_in_dash_iframes()
		or is_in_hurt_iframes()
		or (graze_system != null and graze_system.focus_buff_remaining > _EPSILON)
	)
	if draw_animated or _was_draw_animated:
		queue_redraw()
	_was_draw_animated = draw_animated

## 尝试立即起手冲刺；若处于死亡、Cut-in、冲刺中或无充能则返回 false。
func try_start_dash(raw_dir: Vector2 = Vector2.ZERO) -> bool:
	if is_dead or _is_ult_cutin_active or is_dashing() or current_dash_charges <= 0:
		return false
	dash_direction = raw_dir.normalized() if raw_dir.length_squared() > _EPSILON else _facing_to_vector()
	current_dash_charges -= 1
	if current_dash_charges < max_dash_charges and dash_cooldown_remaining <= _EPSILON:
		dash_cooldown_remaining = get_effective_dash_cooldown()
	_dash_timer = DASH_DURATION_SEC
	_dash_iframes_timer = DASH_IFRAMES_SEC
	_dash_buffer_timer = 0.0
	_dash_pose_timer = DASH_POSE_RECOVERY_SEC
	if dash_direction.x < -0.05:
		_dash_pose_flip_h = true
	elif dash_direction.x > 0.05:
		_dash_pose_flip_h = false
	else:
		_dash_pose_flip_h = body_flip_h
	_ghost_spawn_timer = GHOST_TRAIL_INTERVAL_SEC
	_was_dashing = true
	move_velocity = dash_direction * sample_dash_speed(0.0)
	if absf(dash_direction.x) >= absf(dash_direction.y):
		_squash_scale = Vector2(1.30, 0.76)
	else:
		_squash_scale = Vector2(0.78, 1.28)
	update_facing_from_direction(dash_direction)
	graze_system.on_dash_started()
	_sync_action_state(dash_direction)
	_sync_facing_visuals()
	_emit_ghost_trail()
	if is_inside_tree():
		VFXManager.flash_speedlines(DASH_SPEEDLINES_DURATION_SEC, DASH_SPEEDLINES_INTENSITY)
	dash_started.emit(dash_direction)
	return true

## 对单个敌方威胁执行极限擦弹判定，并在成功时返还 25% 当前冲刺剩余冷却。
func evaluate_graze_hazard(hazard: HazardBase) -> GrazeSystem.GrazeResult:
	var result: GrazeSystem.GrazeResult = graze_system.try_graze(
		hazard,
		is_in_dash_iframes(),
		global_position,
		dash_cooldown_remaining
	)
	if result.outcome == GrazeSystem.GrazeOutcome.SUCCESS:
		dash_cooldown_remaining = maxf(dash_cooldown_remaining - result.dash_cd_refunded_sec, 0.0)
		_graze_success_timer = _GRAZE_SUCCESS_FLASH_SEC
		_squash_scale = Vector2(1.18, 0.86)
		queue_redraw()
	return result

## 严格按 GDD v2.1 第三章 3.2 规则更新 4 方向身体视觉态（abs(y) > abs(x) * 1.15）。
func update_facing_from_direction(dir: Vector2) -> void:
	if dir.length_squared() <= _EPSILON:
		return
	var abs_x: float = absf(dir.x)
	var abs_y: float = absf(dir.y)
	if abs_y > abs_x * FACING_HYSTERESIS_RATIO:
		if dir.y < 0.0:
			_set_facing(FacingDirection.UP, false)
		else:
			_set_facing(FacingDirection.DOWN, false)
	else:
		var next_flip: bool = body_flip_h
		if dir.x < 0.0:
			next_flip = true
		elif dir.x > 0.0:
			next_flip = false
		_set_facing(FacingDirection.SIDE, next_flip)

## 更新 WeaponPivot 360° 瞄准角度、左侧垂直翻转（90°–270°）与前后层级。
func update_aim(combat_delta: float, manual_active: bool, manual_dir: Vector2) -> void:
	var dt: float = maxf(combat_delta, 0.0)
	if manual_active and manual_dir.length_squared() > _EPSILON:
		aim_direction = manual_dir.normalized()
		aim_angle = aim_direction.angle()
		is_manual_aim_active = true
		_manual_aim_release_timer = MANUAL_AIM_RELEASE_DELAY_SEC
	else:
		if _manual_aim_release_timer > _EPSILON:
			_manual_aim_release_timer = maxf(_manual_aim_release_timer - dt, 0.0)
			if _manual_aim_release_timer <= _EPSILON:
				_manual_aim_release_timer = 0.0
				is_manual_aim_active = false
		else:
			is_manual_aim_active = false
			var desired_dir: Vector2 = _resolve_auto_aim_direction()
			var desired_angle: float = desired_dir.angle()
			aim_angle = rotate_toward(aim_angle, desired_angle, AUTO_AIM_RETURN_TURN_SPEED * dt)
			aim_direction = Vector2.from_angle(aim_angle)
	_sync_weapon_visuals()

## 对玩家施加伤害；若处于无敌帧、Cut-in、名刀锁血无敌或已死亡则忽略并返回 false。
func take_damage(amount: float, source_id: StringName = &"unknown") -> bool:
	if is_death_defy_invulnerable():
		current_hp = maxf(current_hp, 1.0)
		return false
	if is_dead or amount <= 0.0 or is_invulnerable():
		return false
	if is_weifeng_active() and _weifeng_dmg_reduction > _EPSILON:
		amount = maxf(amount * (1.0 - _weifeng_dmg_reduction), 1.0)
	if temp_shield_hp > _EPSILON:
		var absorbed: float = minf(temp_shield_hp, amount)
		temp_shield_hp = maxf(temp_shield_hp - absorbed, 0.0)
		amount = maxf(amount - absorbed, 0.0)
		if temp_shield_hp <= _EPSILON:
			temp_shield_hp = 0.0
			_temp_shield_timer = 0.0
		if amount <= _EPSILON:
			_hurt_iframes_timer = maxf(_hurt_iframes_timer, 0.35)
			_squash_scale = Vector2(1.18, 0.84)
			if is_inside_tree():
				VFXManager.spawn_aura_pulse(global_position, 58.0, Color(1.75, 0.62, 1.25, 1.0), Color(2.05, 1.72, 0.56, 1.0), 0.28)
				VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -48.0), "老己护盾!", Color(1.48, 0.64, 1.12, 1.0), 22)
				AudioManager.play_sfx(&"sfx_graze", 0.05, 0.0, 0.04)
			queue_redraw()
			return true
	if (current_hp - amount) <= _EPSILON and death_defy_level > 0 and _death_defy_cooldown_timer <= _EPSILON:
		if has_revive_armor_fusion:
			current_hp = maxf(1.0, max_hp * 0.30)
		else:
			current_hp = maxf(1.0, minf(current_hp, 1.0))
		is_dead = false
		_death_defy_invuln_timer = DEATH_DEFY_INVULN_DURATION_SEC
		_death_defy_cooldown_timer = get_death_defy_cooldown_duration()
		_hurt_iframes_timer = maxf(_hurt_iframes_timer, DEATH_DEFY_INVULN_DURATION_SEC)
		_hurt_flash_timer = _HURT_FLASH_DURATION_SEC
		_squash_scale = Vector2(1.30, 0.76)
		_spawn_death_defy_overlay()
		if is_inside_tree():
			VFXManager.trigger_hit_flash(self, _HURT_FLASH_DURATION_SEC)
			if has_revive_armor_fusion:
				_trigger_revive_armor_blast()
				VFXManager.spawn_aura_pulse(global_position, 260.0, Color(1.0, 0.28, 0.56, 0.96), Color(1.0, 0.92, 0.28, 0.98), 0.56)
				VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -68.0), "复活甲·彻底疯狂!", Color(1.0, 0.92, 0.28, 1.0), 36)
				VFXManager.add_camera_trauma(0.45)
			else:
				VFXManager.spawn_aura_pulse(global_position, 132.0, Color(1.0, 0.86, 0.22, 0.96), Color(1.0, 0.98, 0.70, 0.96), 0.48)
				VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -64.0), "名刀司命!", Color(1.0, 0.90, 0.24, 1.0), 34)
				VFXManager.add_camera_trauma(0.32)
			AudioManager.play_sfx(&"sfx_level_up", 0.04, 1.0, 0.04)
			EventBus.player_damaged.emit(amount, current_hp, source_id)
		death_defy_triggered.emit(_death_defy_cooldown_timer)
		_sync_action_state(_last_input_dir)
		_sync_state_visuals()
		queue_redraw()
		return true
	current_hp = maxf(current_hp - amount, 0.0)
	if source_id == &"enemy_ppt_boomerang" and current_hp > _EPSILON:
		apply_brief_slow(0.78, 1.15)
	_hurt_iframes_timer = HURT_IFRAMES_SEC
	_hurt_flash_timer = _HURT_FLASH_DURATION_SEC
	_squash_scale = Vector2(1.26, 0.78)
	if is_inside_tree():
		VFXManager.trigger_hit_flash(self, _HURT_FLASH_DURATION_SEC)
	if current_hp <= _EPSILON:
		current_hp = 0.0
		is_dead = true
		move_velocity = Vector2.ZERO
		_dash_timer = 0.0
		_dash_buffer_timer = 0.0
		_clear_weifeng_buff()
	_sync_action_state(_last_input_dir)
	_sync_state_visuals()
	queue_redraw()
	if is_inside_tree():
		EventBus.player_damaged.emit(amount, current_hp, source_id)
	return true

## 施加不可靠闪避/普通受击无敌帧逃课的突发事件百分比扣血惩罚（如 40% 最大生命；仍尊重 S03 名刀司命致死保护）。
func apply_event_hp_penalty(hp_ratio: float, source_id: StringName = &"event_penalty") -> float:
	if is_dead or hp_ratio <= 0.0:
		return 0.0
	var prev_hp: float = current_hp
	var dmg: float = maxf(max_hp * clampf(hp_ratio, 0.0, 1.0), 1.0)
	if (current_hp - dmg) <= _EPSILON and death_defy_level > 0 and _death_defy_cooldown_timer <= _EPSILON:
		current_hp = maxf(1.0, max_hp * 0.30) if has_revive_armor_fusion else 1.0
		is_dead = false
		_death_defy_invuln_timer = DEATH_DEFY_INVULN_DURATION_SEC
		_death_defy_cooldown_timer = get_death_defy_cooldown_duration()
		_hurt_iframes_timer = maxf(_hurt_iframes_timer, DEATH_DEFY_INVULN_DURATION_SEC)
		_hurt_flash_timer = _HURT_FLASH_DURATION_SEC
		_squash_scale = Vector2(1.30, 0.76)
		_spawn_death_defy_overlay()
		if is_inside_tree():
			VFXManager.trigger_hit_flash(self, _HURT_FLASH_DURATION_SEC)
			VFXManager.spawn_comic_pop(global_position + Vector2(0.0, -64.0), "名刀司命!", Color(1.0, 0.90, 0.24, 1.0), 34)
			EventBus.player_damaged.emit(maxf(prev_hp - current_hp, 0.0), current_hp, source_id)
		death_defy_triggered.emit(_death_defy_cooldown_timer)
		_sync_action_state(_last_input_dir)
		_sync_state_visuals()
		queue_redraw()
		return maxf(prev_hp - current_hp, 0.0)
	current_hp = maxf(current_hp - dmg, 0.0)
	_hurt_iframes_timer = maxf(_hurt_iframes_timer, HURT_IFRAMES_SEC)
	_hurt_flash_timer = _HURT_FLASH_DURATION_SEC
	_squash_scale = Vector2(1.30, 0.74)
	if is_inside_tree():
		VFXManager.trigger_hit_flash(self, _HURT_FLASH_DURATION_SEC)
	if current_hp <= _EPSILON:
		current_hp = 0.0
		is_dead = true
		move_velocity = Vector2.ZERO
		_dash_timer = 0.0
		_dash_buffer_timer = 0.0
		_clear_weifeng_buff()
	_sync_action_state(_last_input_dir)
	_sync_state_visuals()
	queue_redraw()
	var actual_loss: float = maxf(prev_hp - current_hp, 0.0)
	if is_inside_tree():
		EventBus.player_damaged.emit(actual_loss, current_hp, source_id)
	return actual_loss

## 施加非致死的当前生命百分比扣除（如买瓜超时扣 15% 当前生命，最低保底留 1 HP 绝不直接暴毙）。
func apply_non_lethal_current_hp_penalty(hp_ratio: float, source_id: StringName = &"event_penalty") -> float:
	if is_dead or hp_ratio <= 0.0:
		return 0.0
	var prev_hp: float = current_hp
	var raw_loss: float = current_hp * clampf(hp_ratio, 0.0, 1.0)
	var next_hp: float = maxf(current_hp - raw_loss, 1.0)
	current_hp = next_hp
	_hurt_iframes_timer = maxf(_hurt_iframes_timer, HURT_IFRAMES_SEC)
	_hurt_flash_timer = _HURT_FLASH_DURATION_SEC
	_squash_scale = Vector2(1.24, 0.78)
	if is_inside_tree():
		VFXManager.trigger_hit_flash(self, _HURT_FLASH_DURATION_SEC)
	_sync_action_state(_last_input_dir)
	_sync_state_visuals()
	queue_redraw()
	var actual_loss: float = maxf(prev_hp - current_hp, 0.0)
	if is_inside_tree() and actual_loss > 0.0:
		EventBus.player_damaged.emit(actual_loss, current_hp, source_id)
	return actual_loss

## 隐藏融合《复活甲 · 彻底疯狂》触发时的 260px 震退反击冲击波。
func _trigger_revive_armor_blast() -> void:
	if not is_inside_tree():
		return
	var ctx: AttackContext = DamagePipeline.create_primary_context(
		&"S03_REVIVE_FUSION",
		85.0,
		base_crit_chance,
		DamagePipeline.DEFAULT_CRIT_MULTIPLIER,
		false
	)
	for node: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if node is EnemyBase and is_instance_valid(node):
			var e: EnemyBase = node as EnemyBase
			if not e.is_alive():
				continue
			var delta_v: Vector2 = e.global_position - global_position
			var dist: float = delta_v.length()
			if dist <= 260.0 + e.get_hit_radius_px():
				DamagePipeline.process_damage(ctx, e)
				var dir: Vector2 = (delta_v / dist) if dist > 1.0 else Vector2.RIGHT
				e.apply_knockback(dir * 380.0)
				if e.stagger_enabled:
					e.add_stagger_damage(65.0)

## 计算叠加所有减冷却修正后的有效冲刺冷却时长（严格钳制 >= 0.8s）。
func get_effective_dash_cooldown() -> float:
	var raw_cd: float = base_dash_cooldown * maxf(dash_cooldown_multiplier, 0.0) - maxf(dash_cooldown_flat_reduction, 0.0)
	return maxf(raw_cd, MIN_DASH_COOLDOWN_SEC)

## 当前是否处于冲刺位移阶段（0.18s）。
func is_dashing() -> bool:
	return _dash_timer > _EPSILON

## 当前是否处于冲刺无敌帧阶段（0.22s，用于极限擦弹判定）。
func is_in_dash_iframes() -> bool:
	return _dash_iframes_timer > _EPSILON

## 当前是否处于受击后无敌保护阶段（0.65s）。
func is_in_hurt_iframes() -> bool:
	return _hurt_iframes_timer > _EPSILON

## 赋予主角短暂「查无此人」隐匿无敌相位（免疫伤害 + 移速提升 + 半透明故障剪影）。
func apply_vanish_phase(duration_sec: float, speed_mult: float = 1.22) -> void:
	if is_dead or duration_sec <= 0.0:
		return
	_vanish_phase_timer = maxf(_vanish_phase_timer, duration_sec)
	apply_vent_speed_boost(speed_mult, duration_sec)
	_sync_state_visuals()
	queue_redraw()

## 查询当前是否处于「查无此人」隐匿无敌相位。
func is_vanish_phased() -> bool:
	return _vanish_phase_timer > _EPSILON

## 查询剩余「查无此人」隐匿无敌时长（秒）。
func get_vanish_phase_remaining() -> float:
	return _vanish_phase_timer

## 当前是否对伤害免疫（冲刺无敌、受击无敌、名刀锁血无敌、隐匿相位或奥义 Cut-in）。
func is_invulnerable() -> bool:
	return is_in_dash_iframes() or is_in_hurt_iframes() or is_death_defy_invulnerable() or is_vanish_phased() or _is_ult_cutin_active

## 查询剩余冲刺输入缓冲时间（秒）。
func get_dash_buffer_remaining() -> float:
	return _dash_buffer_timer

## 查询剩余冲刺位移时间（秒）。
func get_dash_timer_remaining() -> float:
	return _dash_timer

## 查询剩余冲刺无敌帧时间（秒）。
func get_dash_iframes_remaining() -> float:
	return _dash_iframes_timer

## 查询剩余受击无敌保护时间（秒）。
func get_hurt_iframes_remaining() -> float:
	return _hurt_iframes_timer

## 查询当前是否处于受击闪白叠加态（不打断动作态）。
func is_hurt_flashing() -> bool:
	return _hurt_flash_timer > _EPSILON

## 查询剩余手动瞄准松手缓冲时间（秒）。
func get_manual_aim_release_remaining() -> float:
	return _manual_aim_release_timer

## 重置主角生命、冲刺、缓冲、形变、状态机与擦弹系统（用于灰盒验证场一键复位）。
func reset_state(spawn_position: Vector2 = Vector2.ZERO) -> void:
	global_position = spawn_position
	current_hp = max_hp
	current_dash_charges = max_dash_charges
	dash_cooldown_remaining = 0.0
	pickup_radius_px = base_pickup_radius_px
	move_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_dash_timer = 0.0
	_dash_iframes_timer = 0.0
	_dash_buffer_timer = 0.0
	_dash_pose_timer = 0.0
	_dash_pose_flip_h = false
	_buffered_dash_dir = Vector2.ZERO
	_ghost_spawn_timer = 0.0
	_hurt_iframes_timer = 0.0
	_vanish_phase_timer = 0.0
	_hurt_flash_timer = 0.0
	_death_defy_invuln_timer = 0.0
	_death_defy_cooldown_timer = 0.0
	_clear_death_defy_overlay()
	is_upper_body_only = false
	if hurtbox != null:
		hurtbox.scale = Vector2.ONE
	_graze_spark_timer = 0.0
	_graze_success_timer = 0.0
	_manual_aim_release_timer = 0.0
	_move_bob_phase = 0.0
	_breath_phase = 0.0
	_body_tilt_rad = 0.0
	_squash_scale = Vector2.ONE
	_weapon_recoil_px = 0.0
	_weapon_swing_rad = 0.0
	_was_dashing = false
	_was_moving = false
	_is_ult_cutin_active = false
	is_manual_aim_active = false
	is_dead = false
	if _body_material != null:
		_body_material.set_shader_parameter(&"flash_mix", 0.0)
		_body_material.set_shader_parameter(&"tint_mix", 0.0)
	_set_facing(FacingDirection.DOWN, false)
	aim_direction = Vector2.DOWN
	aim_angle = aim_direction.angle()
	graze_system.reset(spawn_position)
	_sync_action_state(Vector2.ZERO)
	_sync_weapon_visuals()
	_sync_state_visuals()
	queue_redraw()

## 返回便于调试浮层显示的方向文本。
func get_facing_label() -> String:
	match facing:
		FacingDirection.DOWN:
			return "DOWN"
		FacingDirection.UP:
			return "UP"
		FacingDirection.SIDE:
			return "SIDE (LEFT)" if body_flip_h else "SIDE (RIGHT)"
	return "UNKNOWN"

## 返回便于调试浮层显示的动作状态文本。
func get_action_state_label() -> String:
	match action_state:
		ActionState.IDLE:
			return "IDLE"
		ActionState.MOVE:
			return "MOVE"
		ActionState.DASH:
			return "DASH"
		ActionState.ULT_CUT_IN:
			return "ULT_CUT_IN"
		ActionState.DEATH:
			return "DEATH"
	return "UNKNOWN"

func _configure_collision_contracts() -> void:
	collision_layer = 0
	collision_mask = LAYER_ENVIRONMENT
	z_index = 50
	hurtbox.collision_layer = LAYER_PLAYER_HURTBOX
	hurtbox.collision_mask = LAYER_ENEMY_HAZARD | LAYER_ENEMY_BODY
	graze_ring.collision_layer = LAYER_GRAZE_RING
	graze_ring.collision_mask = LAYER_ENEMY_HAZARD

func _apply_character_data() -> void:
	if character_data != null:
		max_hp = character_data.max_hp
		move_speed = character_data.move_speed
		base_crit_chance = character_data.base_crit_chance
		max_dash_charges = maxi(character_data.dash_charges, 1)
		base_dash_cooldown = character_data.dash_cooldown
	else:
		max_hp = 110.0
		move_speed = default_move_speed
		base_crit_chance = 0.10
		max_dash_charges = 1
		base_dash_cooldown = DEFAULT_DASH_COOLDOWN_SEC
	current_hp = max_hp
	current_dash_charges = max_dash_charges
	dash_cooldown_remaining = 0.0
	pickup_radius_px = base_pickup_radius_px

func _integrate_motion(combat_delta: float, physics_base_delta: float) -> void:
	var pull_vel: Vector2 = Vector2.ZERO if is_dashing() else _external_pull_velocity
	_external_pull_velocity = Vector2.ZERO
	var total_vel: Vector2 = move_velocity + pull_vel
	var displacement: Vector2 = total_vel * combat_delta
	var base_dt: float = physics_base_delta if physics_base_delta > _EPSILON else get_physics_process_delta_time()
	if Engine.is_in_physics_frame() and is_inside_tree() and base_dt > _EPSILON:
		var scale_ratio: float = combat_delta / base_dt
		velocity = total_vel * scale_ratio
		move_and_slide()
		if scale_ratio > _EPSILON:
			move_velocity = (velocity / scale_ratio) - pull_vel
	elif is_inside_tree():
		if displacement != Vector2.ZERO:
			var collision: KinematicCollision2D = move_and_collide(displacement)
			if collision != null:
				var remainder: Vector2 = collision.get_remainder().slide(collision.get_normal())
				move_and_collide(remainder)
	else:
		position += displacement

func _tick_timers(dt: float) -> void:
	if _dash_timer > 0.0:
		_dash_timer = _decrement_timer(_dash_timer, dt)
	if _dash_iframes_timer > 0.0:
		_dash_iframes_timer = _decrement_timer(_dash_iframes_timer, dt)
	if _hurt_iframes_timer > 0.0:
		_hurt_iframes_timer = _decrement_timer(_hurt_iframes_timer, dt)
	if _vanish_phase_timer > 0.0:
		_vanish_phase_timer = _decrement_timer(_vanish_phase_timer, dt)
	if _temp_shield_timer > 0.0:
		_temp_shield_timer = _decrement_timer(_temp_shield_timer, dt)
		if _temp_shield_timer <= _EPSILON:
			temp_shield_hp = 0.0
	if _temp_crit_timer > 0.0:
		_temp_crit_timer = _decrement_timer(_temp_crit_timer, dt)
		if _temp_crit_timer <= _EPSILON:
			_temp_crit_bonus = 0.0
	if _weifeng_timer > 0.0:
		_weifeng_timer = _decrement_timer(_weifeng_timer, dt)
		if _weifeng_timer <= _EPSILON:
			_weifeng_timer = 0.0
			_weifeng_crit_dmg_bonus = 0.0
			_weifeng_dmg_reduction = 0.0
			DamagePipeline.set_bonus_crit_damage_multiplier(0.0)
	if _death_defy_invuln_timer > 0.0:
		_death_defy_invuln_timer = _decrement_timer(_death_defy_invuln_timer, dt)
		current_hp = maxf(current_hp, 1.0)
	if _death_defy_cooldown_timer > 0.0:
		_death_defy_cooldown_timer = _decrement_timer(_death_defy_cooldown_timer, dt)
	_tick_death_defy_overlay(dt)
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = _decrement_timer(_hurt_flash_timer, dt)
	if _graze_spark_timer > 0.0:
		_graze_spark_timer = _decrement_timer(_graze_spark_timer, dt)
	if _graze_success_timer > 0.0:
		_graze_success_timer = _decrement_timer(_graze_success_timer, dt)

	if current_dash_charges < max_dash_charges:
		dash_cooldown_remaining = _decrement_timer(dash_cooldown_remaining, dt)
		if dash_cooldown_remaining <= 0.0:
			current_dash_charges += 1
			if current_dash_charges < max_dash_charges:
				dash_cooldown_remaining = get_effective_dash_cooldown()

func _try_consume_buffered_dash(
	dt: float,
	live_move_dir: Vector2,
	cd_before_tick: float,
	charges_before_tick: int,
	dash_before_tick: float
) -> void:
	if _dash_buffer_timer <= _EPSILON:
		return
	var wait_for_charge: float = cd_before_tick if charges_before_tick <= 0 else 0.0
	var wait_needed: float = maxf(wait_for_charge, dash_before_tick)
	var ready_within_buffer: bool = (
		not is_dead
		and not _is_ult_cutin_active
		and current_dash_charges > 0
		and not is_dashing()
		and wait_needed <= _dash_buffer_timer + _EPSILON
	)
	if ready_within_buffer:
		var chosen_dir: Vector2 = live_move_dir if live_move_dir != Vector2.ZERO else _buffered_dash_dir
		if try_start_dash(chosen_dir):
			_dash_buffer_timer = 0.0
			return
	_dash_buffer_timer = _decrement_timer(_dash_buffer_timer, dt)

func _emit_ghost_trail() -> void:
	if not is_inside_tree() or body_sprite == null or body_sprite.texture == null:
		return
	VFXManager.spawn_ghost_trail(
		body_sprite.texture,
		global_position,
		body_sprite.offset,
		body_sprite.flip_h,
		_squash_scale * _body_base_scale,
		z_index - 2,
		VFXManager.GHOST_TRAIL_DURATION_SEC
	)

func _decrement_timer(current: float, dt: float) -> float:
	var remaining: float = current - dt
	return 0.0 if remaining <= _EPSILON else remaining

func _spawn_death_defy_overlay() -> void:
	_clear_death_defy_overlay()
	var tex: Texture2D = PlaceholderArt.resolve_card_art(&"S03_DEATH_DEFY", 3)
	if tex == null:
		return
	var spr: Sprite2D = Sprite2D.new()
	spr.name = "DeathDefyOverlaySprite"
	spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	spr.position = Vector2(0.0, -24.0)
	spr.z_index = 26
	var max_dim: float = float(maxi(maxi(tex.get_width(), tex.get_height()), 1))
	_death_defy_overlay_base_scale = DEATH_DEFY_OVERLAY_TARGET_PX / max_dim
	spr.scale = Vector2(_death_defy_overlay_base_scale * 1.18, _death_defy_overlay_base_scale * 1.18)
	spr.modulate = Color(1.0, 1.0, 1.0, 1.0)
	add_child(spr)
	_death_defy_overlay_sprite = spr
	_death_defy_overlay_timer = DEATH_DEFY_INVULN_DURATION_SEC

func _tick_death_defy_overlay(dt: float) -> void:
	if _death_defy_overlay_sprite == null or not is_instance_valid(_death_defy_overlay_sprite):
		_death_defy_overlay_sprite = null
		_death_defy_overlay_timer = 0.0
		return
	_death_defy_overlay_timer = maxf(_death_defy_overlay_timer - dt, 0.0)
	var ratio: float = clampf(_death_defy_overlay_timer / DEATH_DEFY_INVULN_DURATION_SEC, 0.0, 1.0)
	var elapsed_u: float = 1.0 - ratio
	var pop_mult: float = lerpf(1.18, 1.0, clampf(elapsed_u * 3.5, 0.0, 1.0))
	_death_defy_overlay_sprite.scale = Vector2(_death_defy_overlay_base_scale * pop_mult, _death_defy_overlay_base_scale * pop_mult)
	var hold_alpha: float = pow(ratio, 0.45)
	_death_defy_overlay_sprite.modulate = Color(1.0, 1.0, 1.0, hold_alpha)
	if _death_defy_overlay_timer <= _EPSILON:
		_clear_death_defy_overlay()

func _clear_death_defy_overlay() -> void:
	_death_defy_overlay_timer = 0.0
	if _death_defy_overlay_sprite != null and is_instance_valid(_death_defy_overlay_sprite):
		_death_defy_overlay_sprite.queue_free()
	_death_defy_overlay_sprite = null

func _check_graze_overlaps() -> void:
	if not is_in_dash_iframes() or graze_system.has_grazed_this_dash:
		return
	var result: GrazeSystem.GrazeResult = graze_system.scan_overlapping_hazards(
		true,
		global_position,
		dash_cooldown_remaining
	)
	if result.outcome == GrazeSystem.GrazeOutcome.SUCCESS:
		dash_cooldown_remaining = maxf(dash_cooldown_remaining - result.dash_cd_refunded_sec, 0.0)
		_graze_success_timer = _GRAZE_SUCCESS_FLASH_SEC
		_squash_scale = Vector2(1.18, 0.86)

func _check_hurtbox_overlaps() -> void:
	if is_invulnerable():
		return
	for area: Area2D in hurtbox.get_overlapping_areas():
		if area is HazardBase:
			var hazard: HazardBase = area as HazardBase
			if take_damage(hazard.damage, hazard.source_id):
				return

func _on_graze_spark_triggered(_world_pos: Vector2) -> void:
	_graze_spark_timer = _GRAZE_SPARK_FLASH_SEC
	queue_redraw()

func _set_facing(next_facing: FacingDirection, next_flip_h: bool) -> void:
	var normalized_flip: bool = next_flip_h if next_facing == FacingDirection.SIDE else false
	if facing == next_facing and body_flip_h == normalized_flip:
		return
	facing = next_facing
	body_flip_h = normalized_flip
	_sync_facing_visuals()
	_sync_weapon_visuals()
	facing_changed.emit(facing, body_flip_h)

func _sync_action_state(move_dir: Vector2) -> void:
	var next_state: ActionState = ActionState.IDLE
	if is_dead:
		next_state = ActionState.DEATH
	elif _is_ult_cutin_active:
		next_state = ActionState.ULT_CUT_IN
	elif is_dashing():
		next_state = ActionState.DASH
	elif move_dir != Vector2.ZERO or move_velocity.length_squared() > 1.0:
		next_state = ActionState.MOVE
	if next_state != action_state:
		action_state = next_state
		action_state_changed.emit(action_state)

func _sync_facing_visuals() -> void:
	if body_sprite == null:
		return
	var chosen_tex: Texture2D = null
	var chosen_flip: bool = body_flip_h
	if _tex_dash != null and (is_dashing() or _dash_pose_timer > _EPSILON):
		chosen_tex = _tex_dash
		chosen_flip = _dash_pose_flip_h
	elif _use_idle_when_stopped and action_state == ActionState.IDLE:
		chosen_tex = _tex_down
		chosen_flip = false
	else:
		match facing:
			FacingDirection.DOWN:
				chosen_tex = _tex_down
			FacingDirection.UP:
				chosen_tex = _tex_up
			FacingDirection.SIDE:
				chosen_tex = _tex_side
		chosen_flip = body_flip_h
	if is_upper_body_only and chosen_tex != null:
		var halves: Dictionary = _get_body_halves(chosen_tex)
		var upper_tex: Texture2D = halves.get("upper", null) as Texture2D
		if upper_tex != null:
			chosen_tex = upper_tex
	body_sprite.texture = chosen_tex
	body_sprite.flip_h = chosen_flip

func _sync_weapon_visuals() -> void:
	if weapon_pivot == null or weapon_sprite == null:
		return
	var wrapped_aim: float = wrapf(aim_angle, -PI, PI)
	weapon_pivot.rotation = wrapf(aim_angle + _weapon_swing_rad, -PI, PI)
	weapon_sprite.position = Vector2(_weapon_recoil_px, 0.0)
	weapon_sprite.flip_v = absf(wrapped_aim) > (PI * 0.5)
	weapon_pivot.z_index = WEAPON_Z_BEHIND if facing == FacingDirection.UP else WEAPON_Z_FRONT

## 返回当前局内动态呼吸缩放倍率（待机与移动均像呼吸一样自然放大/缩小）。
func get_breath_scale_multiplier() -> Vector2:
	if is_dead or _is_ult_cutin_active:
		return Vector2.ONE
	var breath_wave: float = sin(_breath_phase)
	return Vector2(
		1.0 + breath_wave * BREATH_AMP_X,
		1.0 + breath_wave * BREATH_AMP_Y
	)

func _sync_state_visuals() -> void:
	if body_sprite == null:
		return
	var breath_scale: Vector2 = get_breath_scale_multiplier()
	var breath_lift_y: float = -maxf(sin(_breath_phase), 0.0) * 1.6 if (not is_dead and not _is_ult_cutin_active) else 0.0
	var bob_y: float = (-absf(sin(_move_bob_phase)) * 4.8) if action_state == ActionState.MOVE else breath_lift_y
	if is_upper_body_only:
		var hover_t: float = float(Time.get_ticks_msec()) * 0.007
		bob_y = -6.0 + sin(hover_t) * 4.0
	body_sprite.offset = _body_offset_base + Vector2(0.0, bob_y * _body_bob_scale)
	var run_tilt_scale: Vector2 = Vector2.ONE
	if action_state == ActionState.MOVE:
		var pulse_run: float = sin(_move_bob_phase * 2.0) * 0.045
		run_tilt_scale = Vector2(1.0 - pulse_run, 1.0 + pulse_run)
	body_sprite.scale = _squash_scale * breath_scale * run_tilt_scale * _body_base_scale
	body_sprite.rotation = _body_tilt_rad if (not is_dead and not _is_ult_cutin_active) else 0.0

	var tint: Color = Color.WHITE
	match action_state:
		ActionState.IDLE, ActionState.MOVE:
			tint = Color.WHITE
		ActionState.DASH:
			tint = Color(0.82, 1.38, 1.55, 0.84)
		ActionState.ULT_CUT_IN:
			tint = Color(1.45, 1.25, 0.55, 1.0)
		ActionState.DEATH:
			tint = Color(0.32, 0.34, 0.40, 0.85)

	if is_in_dash_iframes() and action_state != ActionState.DASH:
		tint.a = 0.84
	if is_vanish_phased() and not is_dead:
		var ghost_pulse: float = 0.42 + 0.14 * sin(float(Time.get_ticks_msec()) * 0.024)
		tint = Color(0.72, 0.96, 1.38, ghost_pulse)
	body_sprite.modulate = tint

	if _body_material != null:
		if is_in_hurt_iframes() and not is_dead:
			var pulse: float = 0.50 + 0.50 * sin(_hurt_iframes_timer * 42.0)
			_body_material.set_shader_parameter(&"tint_color", Color(1.45, 0.22, 0.32, 1.0))
			_body_material.set_shader_parameter(&"tint_mix", pulse * 0.55)
		else:
			_body_material.set_shader_parameter(&"tint_mix", 0.0)

func _resolve_auto_aim_direction() -> Vector2:
	var origin: Vector2 = weapon_pivot.global_position if weapon_pivot != null else global_position
	var max_dist_sq: float = auto_aim_range_px * auto_aim_range_px
	var best_dist_sq: float = max_dist_sq
	var best_target: Node2D = null

	if _has_override_aim_targets:
		for candidate: Node2D in _override_aim_targets:
			if candidate == null or not is_instance_valid(candidate):
				continue
			var dist_sq: float = origin.distance_squared_to(candidate.global_position)
			if dist_sq <= best_dist_sq:
				best_dist_sq = dist_sq
				best_target = candidate
	elif is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree.get_node_count_in_group(EnemyBase.ENEMY_GROUP) >= 20:
			for eb: EnemyBase in EnemyBase.query_nearby_enemies(tree, origin, auto_aim_range_px):
				var dist_sq: float = origin.distance_squared_to(eb.global_position)
				if dist_sq <= best_dist_sq:
					best_dist_sq = dist_sq
					best_target = eb
		else:
			for node: Node in tree.get_nodes_in_group(AIM_TARGET_GROUP):
				if node is Node2D and is_instance_valid(node):
					var candidate: Node2D = node as Node2D
					var dist_sq: float = origin.distance_squared_to(candidate.global_position)
					if dist_sq <= best_dist_sq:
						best_dist_sq = dist_sq
						best_target = candidate

	if best_target != null:
		var delta_vec: Vector2 = best_target.global_position - origin
		if delta_vec.length_squared() > _EPSILON:
			return delta_vec.normalized()
	return _facing_to_vector()

func _facing_to_vector() -> Vector2:
	match facing:
		FacingDirection.UP:
			return Vector2.UP
		FacingDirection.DOWN:
			return Vector2.DOWN
		FacingDirection.SIDE:
			return Vector2.LEFT if body_flip_h else Vector2.RIGHT
	return Vector2.DOWN

func _read_move_input() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")

func _read_manual_aim_input() -> _ManualAimInput:
	var state: _ManualAimInput = _ManualAimInput.new()
	for device_id: int in Input.get_connected_joypads():
		var stick: Vector2 = Vector2(
			Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_Y)
		)
		if stick.length() >= RIGHT_STICK_DEADZONE:
			state.active = true
			state.direction = stick.normalized()
			return state

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed(&"manual_aim"):
		var origin: Vector2 = weapon_pivot.global_position if weapon_pivot != null else global_position
		var to_mouse: Vector2 = get_global_mouse_position() - origin
		if to_mouse.length_squared() > _EPSILON:
			state.active = true
			state.direction = to_mouse.normalized()
	return state

func _build_visual_slots() -> void:
	_body_material = PlaceholderArt.create_outlined_flash_material()
	body_sprite.material = _body_material
	body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_tex_down = PlaceholderArt.load_slot_or_fallback(
		custom_texture_down,
		ART_PATH_DOWN,
		PlaceholderArt.get_player_texture(FacingDirection.DOWN)
	)
	_tex_up = PlaceholderArt.load_slot_or_fallback(
		custom_texture_up,
		ART_PATH_UP,
		PlaceholderArt.get_player_texture(FacingDirection.UP)
	)
	_tex_side = PlaceholderArt.load_slot_or_fallback(
		custom_texture_side,
		ART_PATH_SIDE,
		PlaceholderArt.get_player_texture(FacingDirection.SIDE)
	)
	_tex_weapon = PlaceholderArt.load_slot_or_fallback(
		custom_weapon_texture,
		ART_PATH_WEAPON_W01,
		PlaceholderArt.get_weapon_texture(&"W01")
	)
	weapon_sprite.texture = _tex_weapon
	weapon_sprite.offset = Vector2(20.0, 0.0)
	_recompute_body_scale()

func _recompute_body_scale() -> void:
	var ref_tex: Texture2D = _tex_down if _tex_down != null else (body_sprite.texture if body_sprite != null else null)
	if ref_tex == null or ref_tex.get_width() <= 0 or ref_tex.get_height() <= 0:
		return
	var max_dim: int = maxi(ref_tex.get_width(), ref_tex.get_height())
	if max_dim >= 256:
		# 高清外部立绘（如 512×512 橘福福）：稳定缩至 ~72px 显示高度，双脚贴合脚底青光阴影环
		_body_base_scale = clampf(72.0 / float(max_dim), 0.05, 1.5)
		_body_offset_base = Vector2(0.0, -float(max_dim) * 0.235)
		_body_bob_scale = clampf(0.46875 / maxf(_body_base_scale, 0.05), 1.0, 4.5)
		if _body_material != null:
			_body_material.set_shader_parameter(&"outline_width", 1.6)
	else:
		_body_base_scale = clampf(60.0 / float(ref_tex.get_width()), 0.25, 1.5)
		_body_offset_base = _BODY_BASE_OFFSET
		_body_bob_scale = 1.0
		if _body_material != null:
			_body_material.set_shader_parameter(&"outline_width", PlaceholderArt.OUTLINE_WIDTH_PX)

func _draw() -> void:
	# 经验球拾取磁吸范围淡青蓝细线提示圈（对齐参考战斗视图）
	if show_pickup_radius_ring and pickup_radius_px > 0.0:
		draw_arc(Vector2.ZERO, pickup_radius_px, 0.0, TAU, 96, Color(0.46, 0.80, 1.0, 0.34), 1.5, true)

	# S01 紧急加班咖啡暖金提神光晕 VFX
	if coffee_aura_active:
		var pulse_c: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.014)
		var aura_r: float = lerpf(32.0, 40.0, pulse_c)
		draw_circle(Vector2(0.0, -6.0), aura_r, Color(1.65, 1.18, 0.24, lerpf(0.16, 0.28, pulse_c)))
		draw_arc(Vector2(0.0, -6.0), aura_r, 0.0, TAU, 36, Color(2.05, 1.56, 0.34, lerpf(0.68, 0.96, pulse_c)), 3.0, true)

	# 橘福福【威风】霸体+暴伤强化态烈焰虎威光环 VFX
	if is_weifeng_active():
		var tw: float = float(Time.get_ticks_msec()) * 0.010
		var pulse_w: float = 0.5 + 0.5 * sin(tw * 1.6)
		var wr: float = lerpf(38.0, 44.0, pulse_w)
		draw_circle(Vector2(0.0, -6.0), wr, Color(1.95, 0.78, 0.14, 0.15 + 0.07 * pulse_w))
		draw_arc(Vector2(0.0, -6.0), wr, 0.0, TAU, 40, Color(2.35, 1.38, 0.24, 0.82 + 0.14 * pulse_w), 3.0, true)
		draw_arc(Vector2(0.0, -6.0), wr + 5.0, tw, tw + PI * 0.65, 20, Color(2.45, 0.58, 0.16, 0.88), 2.4, true)
		draw_arc(Vector2(0.0, -6.0), wr + 5.0, tw + PI, tw + PI * 1.65, 20, Color(2.45, 1.98, 0.42, 0.88), 2.4, true)
		var w_ratio: float = clampf(_weifeng_timer / maxf(_weifeng_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(-24.0, 34.0, 48.0, 4.5), Color(0.10, 0.05, 0.03, 0.88), true)
		draw_rect(Rect2(-24.0, 34.0, 48.0 * w_ratio, 4.5), Color(2.25, 1.28, 0.22, 1.0), true)

	# S12《爱你老己》粉金护盾泡泡 VFX
	if temp_shield_hp > 0.5:
		var t_s: float = float(Time.get_ticks_msec()) * 0.008
		var pulse_s: float = 0.5 + 0.5 * sin(t_s * 1.4)
		var shield_r: float = lerpf(35.0, 39.5, pulse_s)
		draw_circle(Vector2(0.0, -6.0), shield_r, Color(1.0, 0.48, 0.78, 0.14 + 0.06 * pulse_s))
		draw_arc(Vector2(0.0, -6.0), shield_r, 0.0, TAU, 40, Color(1.95, 0.72, 1.38, 0.78 + 0.18 * pulse_s), 2.6, true)
		draw_arc(Vector2(0.0, -6.0), shield_r - 3.5, t_s, t_s + PI * 0.7, 18, Color(2.10, 1.82, 0.62, 0.82), 2.0, true)

	# 脚底柔和接地阴影与赛博青光定位环（仅剩上半身时追加悬浮青光腰环，凸显下半身已跑走）
	draw_set_transform(Vector2(0.0, 17.0), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, 22.0, Color(0.03, 0.05, 0.09, 0.48 if is_upper_body_only else 0.62))
	draw_arc(Vector2.ZERO, 20.5, 0.0, TAU, 32, Color(0.32, 1.25, 1.48, 0.52), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_upper_body_only:
		var t_lev: float = float(Time.get_ticks_msec()) * 0.008
		var lev_y: float = 2.0 + sin(t_lev) * 2.5
		draw_set_transform(Vector2(0.0, lev_y), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 18.0, Color(0.55, 1.65, 2.25, 0.22))
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 28, Color(1.45, 2.35, 2.55, 0.90), 2.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 擦弹环（半径 44 px）参考圈（平时克制，冲刺无敌与擦弹成功时 HDR 高亮）
	var ring_color: Color = Color(0.32, 0.88, 1.0, 0.22)
	var ring_width: float = 1.4
	if _graze_success_timer > _EPSILON:
		ring_color = Color(1.55, 2.35, 2.55, 0.96)
		ring_width = 3.5
	elif _graze_spark_timer > _EPSILON:
		ring_color = Color(1.35, 1.55, 1.75, 0.78)
		ring_width = 2.4
	elif is_in_dash_iframes():
		ring_color = Color(0.45, 1.85, 2.15, 0.88)
		ring_width = 2.6
	draw_arc(Vector2.ZERO, GrazeSystem.GRAZE_RING_RADIUS_PX, 0.0, TAU, 48, ring_color, ring_width, true)

	# 真实 20×24 px 受击盒提示（正常游戏隐藏以保持画面干净，仅受击无敌期或 F3 调试时显示）
	if show_debug_hurtbox or is_in_hurt_iframes():
		var hurt_color: Color = Color(1.75, 0.28, 0.38, 0.88) if is_in_hurt_iframes() else Color(0.38, 1.0, 0.66, 0.34)
		draw_arc(Vector2(0.0, -2.0), 10.0, PI, TAU, 16, hurt_color, 1.3, true)
		draw_arc(Vector2(0.0, 2.0), 10.0, 0.0, PI, 16, hurt_color, 1.3, true)
		draw_line(Vector2(-10.0, -2.0), Vector2(-10.0, 2.0), hurt_color, 1.3, true)
		draw_line(Vector2(10.0, -2.0), Vector2(10.0, 2.0), hurt_color, 1.3, true)

	# 【擦弹专注】Buff（+40% 暴击）脚下金色剩余时长条
	if graze_system != null and graze_system.focus_buff_remaining > _EPSILON:
		var ratio: float = clampf(graze_system.focus_buff_remaining / GrazeSystem.FOCUS_BUFF_DURATION_SEC, 0.0, 1.0)
		draw_rect(Rect2(-22.0, 28.0, 44.0, 4.5), Color(0.06, 0.08, 0.13, 0.88), true)
		draw_rect(Rect2(-22.0, 28.0, 44.0 * ratio, 4.5), Color(1.65, 1.32, 0.28, 1.0), true)

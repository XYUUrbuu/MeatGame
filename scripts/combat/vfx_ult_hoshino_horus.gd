class_name VfxUltHoshinoHorus
extends Node2D
const VfxCraft2D: GDScript = preload("res://scripts/combat/vfx_craft_2d.gd")
## 临战星野专属奥义【战术镇压 ·「荷鲁斯之眼」纯枪械三连轰】（美术监修重构版）：
## - 仅保留纯枪械部分特效（无盾牌、无全向蓝圈、无头顶光环）；
## - 双层混合架构：主节点 MIX（z_index=24）绘制枪身、冷枪灰硝烟云团与金铜粉壳弹壳；
##   子层 ADD（z_index=25，均严格低于角色 z_index=50）绘制柔光爆发、有机动漫火瓣、收尖压力月牙、菱形曳光弹簇与第 3 发荷鲁斯之眼笔触纹印。
## - 严格遵循阿拜多斯樱粉 + 冰青点缀 + 香槟金 + 白热核心 + 冷枪灰硝烟色阶，彻底摒弃火柴棒直线与量角器线框。

const SHOTGUN_TEX_PATH: String = "res://assets/art/vfx_ult_hoshino_shotgun.png"
const TOTAL_DUR: float = 1.24
const BLAST_TIMES: Array[float] = [0.14, 0.36, 0.58]
## 640×256 荷鲁斯之眼贴图去除透明留白后的紧密有效区域
const SHOTGUN_CROP_RECT: Rect2 = Rect2(128.0, 84.0, 404.0, 102.0)

const COL_IVORY: Color = Color(1.0, 0.99, 0.94, 1.0)
const COL_CHAMPAGNE: Color = Color(1.0, 0.87, 0.62, 1.0)
const COL_SAKURA: Color = Color(1.0, 0.49, 0.66, 1.0)
const COL_ROSE: Color = Color(0.84, 0.27, 0.47, 1.0)
const COL_ICE_CYAN: Color = Color(0.43, 0.92, 1.0, 1.0)
const COL_SMOKE_COOL: Color = Color(0.36, 0.40, 0.50, 1.0)
const COL_SMOKE_LIT: Color = Color(0.86, 0.64, 0.72, 1.0)

var age: float = 0.0
var center_angle: float = 0.0
var cone_radius: float = 700.0
var cone_half_arc: float = deg_to_rad(52.0)
var follow_target: Node2D = null
var on_blast_callback: Callable = Callable()
var shotgun_tex: Texture2D = null
var _blast_triggered: Array[bool] = [false, false, false]
var _released: bool = false

var _add_layer: _AddOverlayProxy = null
var streaks: Array[Array] = []
var petals: Array[Array] = []
var micro_sparks: Array[Array] = []
var shells: Array[Dictionary] = []
var smoke_puffs: Array[Dictionary] = []


class _AddOverlayProxy extends Node2D:
	var owner_vfx: Node2D = null
	func _draw() -> void:
		if owner_vfx != null and owner_vfx.has_method("_draw_additive_overlay"):
			owner_vfx.call("_draw_additive_overlay", self)


func _init() -> void:
	z_as_relative = false
	z_index = 24


func _ensure_add_layer() -> void:
	if _add_layer != null and is_instance_valid(_add_layer):
		return
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer = _AddOverlayProxy.new()
	_add_layer.name = "AdditiveGunLayer"
	_add_layer.owner_vfx = self
	_add_layer.z_as_relative = false
	_add_layer.z_index = 25
	_add_layer.material = mat
	add_child(_add_layer)


func _queue_redraw_all() -> void:
	queue_redraw()
	if _add_layer != null and is_instance_valid(_add_layer):
		_add_layer.queue_redraw()


func _load_tex(path: String) -> Texture2D:
	var tex: Texture2D = PlaceholderArt.get_prewarmed_vfx_texture(path)
	if tex == null and ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	return tex


func _ensure_textures() -> void:
	if shotgun_tex == null:
		shotgun_tex = _load_tex(SHOTGUN_TEX_PATH)


func activate(
	origin: Vector2,
	p_cone_radius: float = 700.0,
	p_center_angle: float = 0.0,
	p_half_arc: float = deg_to_rad(52.0),
	p_follow: Node2D = null,
	p_on_blast: Callable = Callable(),
	seed_val: int = 101
) -> void:
	_ensure_add_layer()
	global_position = origin
	cone_radius = clampf(p_cone_radius, 360.0, 760.0)
	center_angle = p_center_angle
	cone_half_arc = clampf(p_half_arc, 0.55, 1.10)
	follow_target = p_follow
	on_blast_callback = p_on_blast
	age = 0.0
	_released = false
	_blast_triggered = [false, false, false]
	_ensure_textures()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	streaks.clear()
	petals.clear()
	micro_sparks.clear()
	shells.clear()
	smoke_puffs.clear()

	var facing_left: bool = cos(center_angle) < -0.05
	var eject_sign: float = 1.0 if facing_left else -1.0
	var streak_counts: Array[int] = [9, 12, 16]
	var smoke_counts: Array[int] = [3, 5, 7]

	for b_idx: int in range(3):
		var shot_scale: float = 0.86 if b_idx == 0 else (1.0 if b_idx == 1 else 1.22)
		# 1. 非均匀三簇菱形曳光弹丸（打破等距量角器射线感）
		var s_list: Array = []
		var sc: int = streak_counts[b_idx]
		for si: int in range(sc):
			var cluster: int = si % 3
			var base_off: float = 0.0
			if cluster == 0:
				base_off = rng.randf_range(-0.28, 0.28) * cone_half_arc
			elif cluster == 1:
				base_off = rng.randf_range(0.32, 0.94) * cone_half_arc
			else:
				base_off = rng.randf_range(-0.94, -0.32) * cone_half_arc
			var tint_kind: int = 0 if (si % 5 == 0) else (1 if (si % 2 == 0) else 2) # 0=cyan, 1=sakura, 2=champagne
			s_list.append({
				"ang_off": base_off,
				"delay": rng.randf_range(0.0, 0.042),
				"dist_ratio": rng.randf_range(0.68, 1.04),
				"len": rng.randf_range(85.0, 155.0) * shot_scale,
				"w": rng.randf_range(4.2, 8.6) * shot_scale,
				"tint": tint_kind,
			})
		streaks.append(s_list)

		# 2. 非对称有机动漫枪口火瓣（每发随机微调，不重复印章感）
		var p_list: Array = [
			{"ang": rng.randf_range(-0.06, 0.06), "len": rng.randf_range(78.0, 96.0) * shot_scale, "w": rng.randf_range(34.0, 44.0) * shot_scale, "curl": rng.randf_range(-0.25, 0.25)},
			{"ang": rng.randf_range(0.28, 0.56), "len": rng.randf_range(52.0, 74.0) * shot_scale, "w": rng.randf_range(22.0, 32.0) * shot_scale, "curl": 0.45},
			{"ang": rng.randf_range(-0.56, -0.28), "len": rng.randf_range(50.0, 72.0) * shot_scale, "w": rng.randf_range(22.0, 32.0) * shot_scale, "curl": -0.45},
			{"ang": rng.randf_range(0.68, 0.94), "len": rng.randf_range(36.0, 52.0) * shot_scale, "w": rng.randf_range(16.0, 24.0) * shot_scale, "curl": 0.60},
			{"ang": rng.randf_range(-0.94, -0.68), "len": rng.randf_range(36.0, 52.0) * shot_scale, "w": rng.randf_range(16.0, 24.0) * shot_scale, "curl": -0.60},
		]
		petals.append(p_list)

		# 3. 高速锐利微火星细丝（无圆点）
		var sp_list: Array = []
		for k: int in range(8 + b_idx * 2):
			sp_list.append({
				"ang_off": rng.randf_range(-cone_half_arc * 1.05, cone_half_arc * 1.05),
				"speed": rng.randf_range(360.0, 820.0) * shot_scale,
				"len": rng.randf_range(16.0, 36.0),
				"w": rng.randf_range(2.2, 4.0),
				"dur": rng.randf_range(0.16, 0.30),
				"cyan": (k % 4 == 0),
			})
		micro_sparks.append(sp_list)

		# 4. 抛壳窗弹出的金铜+樱粉 12 号霰弹壳（每发 2 枚）
		for sh_i: int in range(2):
			shells.append({
				"spawn_t": BLAST_TIMES[b_idx] + float(sh_i) * 0.018,
				"vx": eject_sign * rng.randf_range(85.0, 160.0) + rng.randf_range(-18.0, 18.0),
				"vy": -rng.randf_range(170.0, 250.0),
				"spin": rng.randf_range(-18.0, 18.0),
				"rot0": rng.randf_range(0.0, TAU),
				"floor_y": rng.randf_range(28.0, 48.0),
			})

		# 5. 冷枪灰体积硝烟云团（带枪口初照暖灰 -> 冷却枪灰过渡）
		var smc: int = smoke_counts[b_idx]
		for sm_i: int in range(smc):
			var sm_ang: float = center_angle + rng.randf_range(-0.55, 0.55) * cone_half_arc
			var is_vent: bool = (sm_i >= smc - 2 and b_idx >= 1)
			if is_vent:
				sm_ang = center_angle + (1.0 if sm_i % 2 == 0 else -1.0) * deg_to_rad(rng.randf_range(68.0, 84.0))
			smoke_puffs.append({
				"spawn_t": BLAST_TIMES[b_idx] + rng.randf_range(0.0, 0.03),
				"vx": cos(sm_ang) * rng.randf_range(90.0, 220.0 if not is_vent else 120.0),
				"vy": sin(sm_ang) * rng.randf_range(75.0, 180.0 if not is_vent else 110.0) - rng.randf_range(20.0, 42.0),
				"sz0": rng.randf_range(38.0, 58.0) * shot_scale,
				"sz1": rng.randf_range(95.0, 152.0) * shot_scale,
				"rot": rng.randf_range(0.0, TAU),
				"spin": rng.randf_range(-1.4, 1.4),
				"dur": rng.randf_range(0.42, 0.62),
			})

	_queue_redraw_all()


func on_pool_released() -> void:
	_released = true
	follow_target = null
	on_blast_callback = Callable()


func cancel_and_free() -> void:
	if _released:
		return
	on_pool_released()
	if not PoolManager.release_node(self):
		queue_free()


func _process(delta: float) -> void:
	if _released or TimeManager.is_paused():
		return
	var dt: float = delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	age += clampf(dt, 0.0, 0.05)
	if follow_target != null and is_instance_valid(follow_target):
		global_position = follow_target.global_position
	for b_idx: int in range(3):
		if not _blast_triggered[b_idx] and age >= BLAST_TIMES[b_idx]:
			_blast_triggered[b_idx] = true
			AudioManager.play_sfx(&"sfx_hit_super_crit" if b_idx == 2 else &"sfx_wpn_smg", 0.04, 1.8 if b_idx == 2 else 1.0, 0.02)
			VFXManager.add_camera_trauma(0.25 if b_idx == 2 else 0.16)
			if b_idx == 2:
				VFXManager.trigger_screen_shockwave(global_position, 0.038, 0.28, Color(1.0, 0.49, 0.66, 1.0))
			if b_idx >= 1 and on_blast_callback.is_valid() and is_instance_valid(on_blast_callback.get_object()):
				on_blast_callback.call(b_idx)
	if age >= TOTAL_DUR:
		cancel_and_free()
		return
	_queue_redraw_all()


## 计算当前枪身位置、后坐力、枪口与抛壳窗坐标（枪托严格前置在星野身前，绝不遮挡角色）
func _compute_gun_pose() -> Dictionary:
	var aim_dir: Vector2 = Vector2.from_angle(center_angle)
	var facing_left: bool = cos(center_angle) < -0.05
	var recoil_kick: float = 0.0
	var muzzle_pitch: float = 0.0
	var shot_flash: float = 0.0
	var shot3_squash: float = 0.0
	for b_idx: int in range(3):
		var dt_b: float = age - BLAST_TIMES[b_idx]
		if dt_b >= 0.0 and dt_b < 0.28:
			var kick_env: float = exp(-dt_b * 16.0)
			var k_px: float = 14.0 if b_idx == 0 else (19.0 if b_idx == 1 else 26.0)
			var k_ang: float = deg_to_rad(2.5 if b_idx == 0 else (4.0 if b_idx == 1 else 6.0))
			recoil_kick += k_px * kick_env
			muzzle_pitch += (-k_ang if not facing_left else k_ang) * kick_env
			if dt_b < 0.065:
				shot_flash = maxf(shot_flash, 1.0 - dt_b / 0.065)
			if b_idx == 2 and dt_b < 0.055:
				shot3_squash = 1.0 - dt_b / 0.055

	var gun_in: float = clampf(age / 0.11, 0.0, 1.0)
	var gun_scale: float = lerpf(0.68, 1.0, 1.0 - pow(1.0 - gun_in, 3.0))
	var gun_len: float = 248.0 * gun_scale
	var gun_h: float = gun_len * (SHOTGUN_CROP_RECT.size.y / SHOTGUN_CROP_RECT.size.x)
	var gun_pos: Vector2 = aim_dir * (54.0 - recoil_kick * 0.42) + Vector2(0.0, 4.0)
	var gun_rot: float = center_angle + muzzle_pitch
	var gun_dir: Vector2 = Vector2.from_angle(gun_rot)
	var muzzle_origin: Vector2 = gun_pos + gun_dir * (gun_len * 0.96)
	var eject_origin: Vector2 = gun_pos + gun_dir * (gun_len * 0.36)
	return {
		"aim_dir": aim_dir,
		"facing_left": facing_left,
		"gun_in": gun_in,
		"gun_len": gun_len,
		"gun_h": gun_h,
		"gun_pos": gun_pos,
		"gun_rot": gun_rot,
		"gun_dir": gun_dir,
		"muzzle": muzzle_origin,
		"eject": eject_origin,
		"shot_flash": shot_flash,
		"shot3_squash": shot3_squash,
	}


## 主层绘制（BLEND_MODE_MIX，z_index=24）：冷枪灰体积硝烟、荷鲁斯之眼霰弹枪本体、金铜粉壳抛壳
func _draw() -> void:
	_ensure_add_layer()
	_ensure_textures()
	var op: float = VFXManager.player_vfx_opacity
	var env_fade: float = 1.0 - clampf((age - 0.94) / 0.30, 0.0, 1.0)
	if env_fade <= 0.01:
		return
	var pose: Dictionary = _compute_gun_pose()
	var muzzle: Vector2 = pose["muzzle"] as Vector2
	var eject: Vector2 = pose["eject"] as Vector2
	var smoke_tex: Texture2D = VfxCraft2D.get_smoke_puff()

	# === 1. 冷枪灰体积硝烟云团（提供暗色价值对比，托起上层樱粉香槟金火光）===
	for sm: Dictionary in smoke_puffs:
		var st: float = age - float(sm["spawn_t"])
		var sdur: float = float(sm["dur"])
		if st < 0.0 or st > sdur:
			continue
		var su: float = st / sdur
		var sf: float = clampf(su / 0.12, 0.0, 1.0) * (1.0 - pow(su, 1.4)) * op
		var drag: float = 1.0 - exp(-st * 4.8)
		var sp: Vector2 = muzzle + Vector2(float(sm["vx"]) * drag * 0.44, float(sm["vy"]) * drag * 0.44 - st * 22.0)
		var ssz: float = lerpf(float(sm["sz0"]), float(sm["sz1"]), pow(su, 0.72))
		var srot: float = float(sm["rot"]) + float(sm["spin"]) * st
		var lit_t: float = clampf(1.0 - st / 0.12, 0.0, 1.0)
		var scol: Color = COL_SMOKE_COOL.lerp(COL_SMOKE_LIT, lit_t)
		scol.a = 0.50 * sf
		VfxCraft2D.draw_soft_tex(self, smoke_tex, sp, Vector2(ssz, ssz * 0.88), srot, scol)

	# === 2. 粉色「荷鲁斯之眼」泵动式霰弹枪本体（前置不遮挡星野）===
	if shotgun_tex != null:
		var facing_left: bool = bool(pose["facing_left"])
		var gun_sy: float = -1.0 if facing_left else 1.0
		var gun_len: float = float(pose["gun_len"])
		var gun_h: float = float(pose["gun_h"])
		var gun_in: float = float(pose["gun_in"])
		var sq: float = float(pose["shot3_squash"])
		var sx: float = 1.0 - 0.08 * sq
		var sy: float = gun_sy * (1.0 + 0.07 * sq)
		var tex_sz: Vector2 = shotgun_tex.get_size()
		var use_crop: bool = (tex_sz.x >= 600.0 and tex_sz.y >= 240.0)
		var dst_rect: Rect2 = Rect2(0.0, -gun_h * 0.5, gun_len, gun_h)
		draw_set_transform(pose["gun_pos"] as Vector2, float(pose["gun_rot"]), Vector2(sx, sy))
		if use_crop:
			draw_texture_rect_region(shotgun_tex, dst_rect, SHOTGUN_CROP_RECT, Color(1.04, 1.02, 1.04, gun_in * env_fade))
		else:
			draw_texture_rect(shotgun_tex, dst_rect, false, Color(1.04, 1.02, 1.04, gun_in * env_fade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# === 3. 金铜 + 樱粉 12 号霰弹壳抛壳（带一次地面弹跳）===
	for sh: Dictionary in shells:
		var st: float = age - float(sh["spawn_t"])
		if st < 0.0 or st > 0.62:
			continue
		var sf: float = 1.0 - clampf((st - 0.36) / 0.26, 0.0, 1.0)
		var vx: float = float(sh["vx"])
		var vy: float = float(sh["vy"])
		var fy: float = eject.y + float(sh["floor_y"])
		var sx_p: float = eject.x + vx * st
		var sy_raw: float = eject.y - 6.0 + vy * st + 540.0 * st * st
		var sy_p: float = sy_raw
		if sy_raw > fy:
			var over: float = sy_raw - fy
			sy_p = fy - absf(sin(over * 0.09)) * minf(over * 0.38, 18.0)
		var s_rot: float = float(sh["rot0"]) + float(sh["spin"]) * st
		draw_set_transform(Vector2(sx_p, sy_p), s_rot, Vector2.ONE)
		draw_rect(Rect2(-6.5, -3.0, 13.0, 6.0), Color(0.12, 0.06, 0.09, 0.72 * sf), true)
		draw_rect(Rect2(-5.5, -2.2, 7.6, 4.4), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.96 * sf), true)
		draw_rect(Rect2(2.1, -2.2, 3.6, 4.4), Color(0.88, 0.71, 0.36, 0.98 * sf), true)
		draw_rect(Rect2(4.4, -2.2, 1.3, 4.4), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.85 * sf), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 笔触风格荷鲁斯之眼轻盈能量纹印（仅第 3 发枪口前方 0.58–0.92s 绽放，变宽收尖笔触）
func _draw_horus_flourish(ci: CanvasItem, center: Vector2, rot: float, scale_r: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	ci.draw_set_transform(center, rot, Vector2.ONE)
	var upper: PackedVector2Array = PackedVector2Array()
	var lower: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var t: float = float(i) / 12.0
		var x: float = lerpf(-scale_r, scale_r, t)
		var arch: float = sin(t * PI)
		upper.append(Vector2(x, -arch * scale_r * 0.44))
		lower.append(Vector2(x, arch * scale_r * 0.36))
	VfxCraft2D.draw_tapered_ribbon(ci, upper, 7.2, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.88 * alpha), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.78 * alpha), 0, 0.75)
	VfxCraft2D.draw_tapered_ribbon(ci, lower, 5.4, Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.82 * alpha), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.72 * alpha), 0, 0.75)
	# 锐利四角星芒瞳孔 + 优雅弯泪线
	VfxCraft2D.draw_star_flare(ci, Vector2.ZERO, scale_r * 0.34, scale_r * 0.10, 0.0, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * alpha), Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.0))
	var tear: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, scale_r * 0.36),
		Vector2(-scale_r * 0.04, scale_r * 0.62),
		Vector2(0.0, scale_r * 0.86),
	])
	var curl_wing: PackedVector2Array = PackedVector2Array([
		Vector2(scale_r * 0.24, scale_r * 0.32),
		Vector2(scale_r * 0.50, scale_r * 0.52),
		Vector2(scale_r * 0.66, scale_r * 0.72),
	])
	VfxCraft2D.draw_tapered_ribbon(ci, tear, 5.2, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.84 * alpha), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0), 1, 0.9)
	VfxCraft2D.draw_tapered_ribbon(ci, curl_wing, 4.4, Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.78 * alpha), Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.0), 1, 0.9)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 叠加发光层（BLEND_MODE_ADD，z_index=25）：柔光扇晕、收尖压力月牙、动漫火瓣、菱形曳光弹簇与荷鲁斯纹印
func _draw_additive_overlay(ci: CanvasItem) -> void:
	var op: float = VFXManager.player_vfx_opacity
	var env_fade: float = 1.0 - clampf((age - 0.94) / 0.30, 0.0, 1.0)
	if env_fade <= 0.01:
		return
	var pose: Dictionary = _compute_gun_pose()
	var aim_dir: Vector2 = pose["aim_dir"] as Vector2
	var gun_dir: Vector2 = pose["gun_dir"] as Vector2
	var gun_rot: float = float(pose["gun_rot"])
	var muzzle: Vector2 = pose["muzzle"] as Vector2
	var effective_r: float = maxf(cone_radius - 220.0, 340.0)
	var glow_tex: Texture2D = VfxCraft2D.get_soft_glow()
	var flare_tex: Texture2D = VfxCraft2D.get_flare_streak()

	# 0.10–0.14s 预击发枪口微小星芒闪点
	if age >= 0.09 and age < BLAST_TIMES[0]:
		var pre_u: float = (age - 0.09) / (BLAST_TIMES[0] - 0.09)
		var pre_a: float = sin(pre_u * PI) * op
		VfxCraft2D.draw_star_flare(ci, muzzle, 26.0 * pre_u, 5.0 * pre_u, gun_rot, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * pre_a), Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.0))

	# 枪口反光轻扫枪管前缘
	var sf_gun: float = float(pose["shot_flash"])
	if sf_gun > 0.02:
		VfxCraft2D.draw_soft_tex(ci, flare_tex, muzzle - gun_dir * 42.0, Vector2(140.0, 42.0), gun_rot, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.45 * sf_gun * op))

	for b_idx: int in range(3):
		var dt_b: float = age - BLAST_TIMES[b_idx]
		if dt_b < 0.0 or dt_b > 0.36:
			continue
		var shot_scale: float = 0.86 if b_idx == 0 else (1.0 if b_idx == 1 else 1.22)
		var wave_dur: float = 0.20 if b_idx < 2 else 0.28

		# === 1. 柔和前向椭圆柔光（替代生硬量角器扇形填色）===
		var bloom_dur: float = 0.16 if b_idx < 2 else 0.24
		if dt_b < bloom_dur:
			var bu: float = dt_b / bloom_dur
			var bf: float = (1.0 - pow(bu, 1.35)) * op
			var bloom_c: Vector2 = muzzle + aim_dir * (effective_r * 0.24 * (0.65 + 0.35 * bu))
			VfxCraft2D.draw_soft_tex(ci, glow_tex, bloom_c, Vector2(effective_r * 0.92 * shot_scale, effective_r * 0.62 * shot_scale), center_angle, Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.34 * bf))
			VfxCraft2D.draw_soft_tex(ci, glow_tex, muzzle + aim_dir * 48.0, Vector2(210.0 * shot_scale, 145.0 * shot_scale), center_angle, Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.46 * bf))
			if b_idx >= 1:
				VfxCraft2D.draw_soft_tex(ci, glow_tex, muzzle + aim_dir * (effective_r * 0.32), Vector2(effective_r * 0.72, effective_r * 0.48), center_angle, Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.14 * bf))

		# === 2. 收尖前凸压力月牙冲击波（中间厚、两端收尖为 0，无任何 CAD 直线边框）===
		if dt_b < wave_dur:
			var wu: float = dt_b / wave_dur
			var we: float = 1.0 - pow(2.0, -9.0 * wu)
			var wf: float = (1.0 - pow(wu, 1.45)) * op
			var span: float = cone_half_arc * (0.86 if b_idx == 0 else (0.95 if b_idx == 1 else 1.04))
			var wr: float = lerpf(62.0, effective_r * (0.92 if b_idx < 2 else 1.05), we)
			# 外层樱粉收尖月牙 + 内缘冰青白热锋芒
			VfxCraft2D.draw_tapered_arc(ci, muzzle, wr, center_angle - span, center_angle + span, lerpf(28.0, 7.0, wu) * shot_scale, Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.72 * wf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.88 * wf), 26, 0.82, 0.58, 1.0, 0.14)
			VfxCraft2D.draw_tapered_arc(ci, muzzle, wr * 1.02, center_angle - span * 0.90, center_angle + span * 0.90, lerpf(10.0, 2.2, wu) * shot_scale, Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.76 * wf), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * wf), 24, 0.85, 0.40, 1.0, 0.14)
			# 第 3 发双层滞后空气压缩月牙
			if b_idx == 2 and dt_b > 0.045:
				var wu2: float = clampf((dt_b - 0.045) / 0.23, 0.0, 1.0)
				var we2: float = 1.0 - pow(2.0, -8.0 * wu2)
				var wf2: float = (1.0 - wu2) * 0.68 * op
				var wr2: float = lerpf(54.0, effective_r * 0.84, we2)
				VfxCraft2D.draw_tapered_arc(ci, muzzle, wr2, center_angle - span * 1.06, center_angle + span * 1.06, lerpf(14.0, 3.0, wu2), Color(COL_ICE_CYAN.r, COL_ICE_CYAN.g, COL_ICE_CYAN.b, 0.62 * wf2), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.78 * wf2), 24, 0.85, 0.45, 1.0, 0.12)

		# === 3. 非均匀三簇菱形曳光弹丸（尖头+长渐隐运动模糊尾，无圆点火柴棒）===
		var s_list: Array = streaks[b_idx]
		for sv: Variant in s_list:
			var sd: Dictionary = sv as Dictionary
			var st: float = dt_b - float(sd["delay"])
			var sdur: float = 0.22 if b_idx < 2 else 0.28
			if st < 0.0 or st > sdur:
				continue
			var su: float = st / sdur
			var se: float = 1.0 - pow(1.0 - su, 2.8)
			var sf: float = (1.0 - pow(su, 1.6)) * op
			var p_ang: float = center_angle + float(sd["ang_off"])
			var p_dir: Vector2 = Vector2.from_angle(p_ang)
			var travel: float = lerpf(34.0, effective_r * float(sd["dist_ratio"]) * (1.04 if b_idx == 2 else 0.94), se)
			var slen: float = float(sd["len"]) * (1.08 - su * 0.62)
			var sw: float = float(sd["w"]) * (1.0 - su * 0.55)
			var tint_kind: int = int(sd["tint"])
			var c_mid: Color = COL_ICE_CYAN if tint_kind == 0 else (COL_SAKURA if tint_kind == 1 else COL_CHAMPAGNE)
			var c_tail: Color = COL_ICE_CYAN if tint_kind == 0 else COL_ROSE
			VfxCraft2D.draw_velocity_streak(
				ci, muzzle + p_dir * travel, p_dir, slen, sw,
				Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.96 * sf),
				Color(c_mid.r, c_mid.g, c_mid.b, 0.86 * sf),
				Color(c_tail.r, c_tail.g, c_tail.b, 0.0),
				0.16
			)

		# === 4. 有机动漫花瓣枪口爆焰 + ±76° 制退侧喷 + 四角星芒核心（0.00–0.14s）===
		if dt_b < 0.145:
			var mu: float = dt_b / 0.145
			var mf: float = (1.0 - pow(mu, 1.4)) * op
			var pinch_w: float = 1.0 - mu * 0.65
			var p_list: Array = petals[b_idx]
			for pv: Variant in p_list:
				var pd: Dictionary = pv as Dictionary
				var pdir: Vector2 = Vector2.from_angle(gun_rot + float(pd["ang"]))
				var plen: float = float(pd["len"]) * (0.95 + 0.25 * sin(mu * PI))
				var pw: float = float(pd["w"]) * pinch_w
				var curl: float = float(pd["curl"])
				# 外层樱粉火瓣 + 内层香槟白热火芯
				VfxCraft2D.draw_flame_tongue(ci, muzzle, pdir, plen, pw, Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.86 * mf), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.72 * mf), Color(COL_ROSE.r, COL_ROSE.g, COL_ROSE.b, 0.0), curl)
				VfxCraft2D.draw_flame_tongue(ci, muzzle, pdir, plen * 0.66, pw * 0.56, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.94 * mf), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.76 * mf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0), curl * 0.7)
			# 左右 ±76° 制退器侧喷翼焰
			for side_v: float in [-1.0, 1.0]:
				var vdir: Vector2 = Vector2.from_angle(gun_rot + side_v * deg_to_rad(76.0))
				VfxCraft2D.draw_flame_tongue(ci, muzzle - gun_dir * 8.0, vdir, 46.0 * shot_scale * (1.0 - mu * 0.35), 16.0 * shot_scale * pinch_w, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.88 * mf), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.74 * mf), Color(COL_SAKURA.r, COL_SAKURA.g, COL_SAKURA.b, 0.0), side_v * 0.35)
			# 枪口喉部白热柔光 + 锐利四角星芒
			VfxCraft2D.draw_soft_tex(ci, glow_tex, muzzle + gun_dir * 10.0, Vector2(96.0 * shot_scale, 86.0 * shot_scale), gun_rot, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.76 * mf))
			VfxCraft2D.draw_star_flare(ci, muzzle + gun_dir * 6.0, 56.0 * shot_scale * (1.0 - mu * 0.4), 10.0 * shot_scale * pinch_w, gun_rot + 0.12, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.96 * mf), Color(COL_CHAMPAGNE.r, COL_CHAMPAGNE.g, COL_CHAMPAGNE.b, 0.0))

		# === 5. 高速微火星细丝 ===
		var sp_list: Array = micro_sparks[b_idx]
		for spv: Variant in sp_list:
			var spd_d: Dictionary = spv as Dictionary
			var sp_dur: float = float(spd_d["dur"])
			if dt_b > sp_dur:
				continue
			var sp_u: float = dt_b / sp_dur
			var sp_f: float = (1.0 - sp_u * sp_u) * op
			var sp_dir: Vector2 = Vector2.from_angle(center_angle + float(spd_d["ang_off"]))
			var sp_pos: Vector2 = muzzle + sp_dir * (float(spd_d["speed"]) * dt_b * (1.0 - 0.32 * sp_u))
			var sp_col: Color = COL_ICE_CYAN if bool(spd_d["cyan"]) else COL_CHAMPAGNE
			VfxCraft2D.draw_velocity_streak(ci, sp_pos, sp_dir, float(spd_d["len"]) * (1.0 - sp_u * 0.5), float(spd_d["w"]) * (1.0 - sp_u * 0.5), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92 * sp_f), Color(sp_col.r, sp_col.g, sp_col.b, 0.78 * sp_f), Color(sp_col.r, sp_col.g, sp_col.b, 0.0))

	# === 6. 第 3 发专属：笔触感「荷鲁斯之眼」轻盈纹印（枪口前方 0.58–0.92s）===
	var dt3: float = age - BLAST_TIMES[2]
	if dt3 >= 0.015 and dt3 < 0.34:
		var eu: float = (dt3 - 0.015) / 0.325
		var ee: float = 1.0 - pow(1.0 - minf(eu * 3.0, 1.0), 3.0)
		var ea: float = clampf(eu / 0.14, 0.0, 1.0) * (1.0 - pow(eu, 1.6)) * 0.94 * op
		var eye_pos: Vector2 = muzzle + aim_dir * (lerpf(96.0, 168.0, ee))
		var eye_r: float = lerpf(58.0, 98.0, ee)
		_draw_horus_flourish(ci, eye_pos, center_angle, eye_r, ea)


static func spawn(origin: Vector2, p_center_angle: float, p_cone_radius: float = 700.0, p_cone_half_arc: float = 0.91, p_follow_target: Node2D = null, p_on_blast: Callable = Callable(), host_parent: Node = null) -> Node2D:
	var node := new()
	var parent_node: Node = host_parent if host_parent != null else VFXManager
	if parent_node != null:
		parent_node.add_child(node)
	node.activate(origin, p_cone_radius, p_center_angle, p_cone_half_arc, p_follow_target, p_on_blast, int(Time.get_ticks_usec() % 100000))
	VFXManager.register_external_vfx(node)
	return node

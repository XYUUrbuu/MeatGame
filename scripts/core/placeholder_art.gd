class_name PlaceholderArt
extends RefCounted
## 程序生成精致日系赛博风占位贴图与统一外描边闪白材质工厂（全项目静态缓存，零重复分配）。
##
## 所有角色/怪物精灵四周均预留透明边距，配合 shd_hit_flash.gdshader 稳定输出 2.5px 深炭色外描边。
## 后续将正式 2.5 头身赛璐璐 PNG 放入 res://assets/art/ 对应槽位即可零代码替换。

## 统一外描边 + 受击闪白着色器资源。
const HIT_FLASH_SHADER: Shader = preload("res://assets/vfx/shaders/shd_hit_flash.gdshader")
## 角色与怪物统一赛璐璐外描边像素宽度。
const OUTLINE_WIDTH_PX: float = 2.5
## 角色与怪物统一深炭色外描边。
const OUTLINE_COLOR: Color = Color(0.08, 0.09, 0.13, 1.0)
## 四大主角高清无白边多态立绘槽位（512×512 透明底 PNG：待机 / 奔跑 / 冲刺攻击 / 奥义爆发）。
const CHAR_LIN_JIABAN_ART_PATH: String = "res://assets/art/spr_char_lin_jiaban.png"
const CHAR_LIN_JIABAN_RUN_ART_PATH: String = "res://assets/art/spr_char_lin_jiaban_run.png"
const CHAR_LIN_JIABAN_DASH_ART_PATH: String = "res://assets/art/spr_char_lin_jiaban_dash.png"
const CHAR_LIN_JIABAN_ULT_ART_PATH: String = "res://assets/art/spr_char_lin_jiaban_ult.png"
const CHAR_JUAN_AQIANG_ART_PATH: String = "res://assets/art/spr_char_juan_aqiang.png"
const CHAR_JUAN_AQIANG_RUN_ART_PATH: String = "res://assets/art/spr_char_juan_aqiang_run.png"
const CHAR_JUAN_AQIANG_DASH_ART_PATH: String = "res://assets/art/spr_char_juan_aqiang_dash.png"
const CHAR_JUAN_AQIANG_ULT_ART_PATH: String = "res://assets/art/spr_char_juan_aqiang_ult.png"
const CHAR_CYBER_MONK_ART_PATH: String = "res://assets/art/spr_char_cyber_monk.png"
const CHAR_CYBER_MONK_RUN_ART_PATH: String = "res://assets/art/spr_char_cyber_monk_run.png"
const CHAR_CYBER_MONK_DASH_ART_PATH: String = "res://assets/art/spr_char_cyber_monk_dash.png"
const CHAR_CYBER_MONK_ULT_ART_PATH: String = "res://assets/art/spr_char_cyber_monk_ult.png"
const CHAR_JU_FUFU_ART_PATH: String = "res://assets/art/spr_char_ju_fufu.png"
const CHAR_JU_FUFU_RUN_ART_PATH: String = "res://assets/art/spr_char_ju_fufu_run.png"
const CHAR_JU_FUFU_DASH_ART_PATH: String = "res://assets/art/spr_char_ju_fufu_dash.png"
const CHAR_JU_FUFU_ULT_ART_PATH: String = "res://assets/art/spr_char_ju_fufu_ult.png"
## 基础普通怪高清透明贴图槽位（256×256 RGBA）。
const ENEMY_SLIME_ART_PATH: String = "res://assets/art/spr_enemy_slime.png"
const ENEMY_KEYBOARD_ART_PATH: String = "res://assets/art/spr_enemy_keyboard_warrior.png"
## 唯一统一的武器/技能/遗物/强化卡梗图投放目录。
const CARDS_DROP_IN_DIR: String = "res://assets/art/cards/"
## 独立小图标优先查找目录（未投放时自动复用 CARDS_DROP_IN_DIR 中的梗图）。
const DEDICATED_ICON_DIR: String = "res://assets/art/"
## 支持零代码热加载的图片后缀（按优先级排序）。
const SUPPORTED_IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
## 从梗图裁切复用到 HUD 图标时的统一输出边长（px）。
const REUSED_ICON_SIZE_PX: int = 64

static var _player_cache: Dictionary = {}
static var _char_sprite_cache: Dictionary = {}
static var _char_dash_cache: Dictionary = {}
static var _char_ult_cache: Dictionary = {}
static var _char_portrait_cache: Dictionary = {}
static var _weapon_cache: Dictionary = {}
static var _slime_tex: Texture2D = null
static var _keyboard_tex: Texture2D = null
static var _spark_tex: ImageTexture = null
static var _unit_white_tex: ImageTexture = null
static var _portrait_tex: Texture2D = null
static var _card_art_cache: Dictionary = {}
static var _item_icon_cache: Dictionary = {}
static var _drop_in_tex_cache: Dictionary = {}
static var _prewarmed_vfx_textures: Dictionary = {}
static var _common_textures_prewarmed: bool = false

## 常用高分辨率透明抠图特效 PNG 清单（竞技场初始化时一次性预热解码，消除首次触发绝技/事件 200ms–350ms 单帧卡顿）。
const PREWARM_VFX_ART_PATHS: Array[String] = [
	"res://assets/art/vfx_w04_dayun_truck.png",
	"res://assets/art/vfx_w05_ding_chain.png",
	"res://assets/art/vfx_r03_cyber_beads.png",
	"res://assets/art/vfx_r07_red_scarf.png",
	"res://assets/art/vfx_r14_night_pill.png",
	"res://assets/art/vfx_r15_iron_shoulder.png",
	"res://assets/art/vfx_r16_wisdom_siphon.png",
	"res://assets/art/vfx_r19_grin_cat.png",
	"res://assets/art/vfx_r20_nailong_stare.png",
	"res://assets/art/vfx_r22_big_light.png",
	"res://assets/art/vfx_r23_capybara.png",
	"res://assets/art/vfx_meme_throw_actor.png",
	"res://assets/art/vfx_s05_super_pie.png",
	"res://assets/art/vfx_s06_meeting_pull.png",
	"res://assets/art/vfx_s10_cyber_dragon.png",
	"res://assets/art/vfx_s11_come_here.png",
	"res://assets/art/vfx_s12_love_myself.png",
	"res://assets/art/vfx_s14_running_man.png",
	"res://assets/art/vfx_s16_snow_king.png",
	"res://assets/art/vfx_s17_daipai.png",
	"res://assets/art/vfx_s18_no_such_person.png",
	"res://assets/art/vfx_s22_crazy_thursday.png",
	"res://assets/art/vfx_s23_race_rival.png",
	"res://assets/art/vfx_s26_gazi.png",
	"res://assets/art/vfx_s27_flip_table.png",
	"res://assets/art/vfx_s28_xiongda.png",
	"res://assets/art/vfx_s29_jiahao.png",
	"res://assets/art/vfx_s30_fly.png",
	"res://assets/art/vfx_s31_chuying.png",
	"res://assets/art/vfx_s32_mj.png",
	"res://assets/art/vfx_s33_feidudu.png",
	"res://assets/art/vfx_s34_zhouxiaoqi.png",
	"res://assets/art/vfx_evt_boss_inspect_watch.png",
	"res://assets/art/vfx_evt_boss_inspect_angry.png",
	"res://assets/art/vfx_evt_melon_start.png",
	"res://assets/art/vfx_evt_melon_prop.png",
	"res://assets/art/vfx_evt_melon_half.png",
	"res://assets/art/vfx_evt_melon_win.png",
	"res://assets/art/vfx_evt_melon_attack.png",
	"res://assets/art/vfx_evt_bargain_chest.png",
	"res://assets/art/vfx_evt_boss_cam.svg",
	"res://assets/art/vfx_evt_pantry_coffee.png",
	"res://assets/art/vfx_evt_ny_firecracker.png",
	"res://assets/art/vfx_evt_ny_red_envelope.png",
	"res://assets/art/evt_black_market_booth.png",
	"res://assets/art/evt_gamble_altar.png",
	"res://assets/art/evt_airdrop_crate.png",
	"res://assets/art/prop_vending_machine.png",
	"res://assets/art/prop_cyber_chest.png",
	"res://assets/art/bld_s1_coffee_bomb.png",
	"res://assets/art/bld_s1_bounce_pad.png",
	"res://assets/art/bld_s2_fiber_portal.png",
	"res://assets/art/vfx_boss_maodie_poison_gas.png",
	"res://assets/art/vfx_ult_bocchi_guitar.png",
	"res://assets/art/vfx_ult_shinobu_katana.png",
	"res://assets/art/vfx_ult_shinobu_butterfly.png",
	"res://assets/art/vfx_ult_shinobu_wisteria_mist.png",
	"res://assets/art/vfx_ult_shinobu_slash.png",
	"res://assets/art/vfx_ult_shinobu_wings.png",
	"res://assets/art/vfx_ult_hoshino_shield.png",
	"res://assets/art/vfx_ult_hoshino_shotgun.png",
	"res://assets/art/vfx_ult_hoshino_wave.png",
	"res://assets/art/vfx_ult_hoshino_halo.png",
	"res://assets/art/vfx_ult_jufufu_huwei.png",
	"res://assets/art/vfx_ult_jufufu_claw_slash.png",
	"res://assets/art/vfx_ult_jufufu_fire_cloud.png",
	"res://assets/art/vfx_ult_jufufu_tiger_spirit.png",
]

## 三名重做主角专属奥义的 13 张高清分层绘风透明特效贴图清单（供竞技场预热与自动化回归测试共用）。
const PREWARM_ULTIMATE_VFX_PATHS: Array[String] = [
	"res://assets/art/vfx_ult_shinobu_katana.png",
	"res://assets/art/vfx_ult_shinobu_butterfly.png",
	"res://assets/art/vfx_ult_shinobu_wisteria_mist.png",
	"res://assets/art/vfx_ult_shinobu_slash.png",
	"res://assets/art/vfx_ult_shinobu_wings.png",
	"res://assets/art/vfx_ult_hoshino_shield.png",
	"res://assets/art/vfx_ult_hoshino_shotgun.png",
	"res://assets/art/vfx_ult_hoshino_wave.png",
	"res://assets/art/vfx_ult_hoshino_halo.png",
	"res://assets/art/vfx_ult_jufufu_huwei.png",
	"res://assets/art/vfx_ult_jufufu_claw_slash.png",
	"res://assets/art/vfx_ult_jufufu_fire_cloud.png",
	"res://assets/art/vfx_ult_jufufu_tiger_spirit.png",
]

## 创建一份配置好 2.5px 深炭色外描边的独立 ShaderMaterial（每个实体一份，避免闪白串联）。
static func create_outlined_flash_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = HIT_FLASH_SHADER
	mat.set_shader_parameter(&"outline_color", OUTLINE_COLOR)
	mat.set_shader_parameter(&"outline_width", OUTLINE_WIDTH_PX)
	mat.set_shader_parameter(&"flash_mix", 0.0)
	mat.set_shader_parameter(&"tint_mix", 0.0)
	return mat

## 尝试从 res://assets/art/ 加载外部替换贴图；未放置文件时返回 fallback。
static func load_slot_or_fallback(
	explicit_override: Texture2D,
	drop_in_path: String,
	fallback: Texture2D
) -> Texture2D:
	if explicit_override != null:
		return explicit_override
	if not drop_in_path.is_empty() and ResourceLoader.exists(drop_in_path):
		var loaded: Resource = ResourceLoader.load(drop_in_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return fallback

## 获取默认角色（蝴蝶忍）精灵（全朝向共用单张 512×512 高清 Q 版立绘，跑动不切换额外跑动图）。
static func get_player_texture(facing_index: int) -> Texture2D:
	if _player_cache.has(facing_index):
		return _player_cache[facing_index] as Texture2D
	var tex: Texture2D = _load_texture_any(CHAR_LIN_JIABAN_ART_PATH)
	if tex == null:
		tex = _build_player_texture(facing_index)
	_player_cache[facing_index] = tex
	return tex

## 按角色 ID 与朝向（0=DOWN, 1=UP, 2=SIDE）获取全 4 名角色单张高清 Q 版立绘（跑动与待机共用同一立绘，配合呼吸缩放与镜像动效）。
static func get_character_sprite(char_id: int, facing_index: int = 0) -> Texture2D:
	if char_id == RunConfig.CharacterId.LIN_JIABAN:
		return get_player_texture(facing_index)
	var key: String = "%d:%d" % [char_id, facing_index]
	if _char_sprite_cache.has(key):
		return _char_sprite_cache[key] as Texture2D
	var tex: Texture2D = null
	if char_id == RunConfig.CharacterId.JUAN_AQIANG:
		tex = _load_texture_any(CHAR_JUAN_AQIANG_ART_PATH)
		if tex == null:
			tex = _build_juan_aqiang_texture(facing_index)
	elif char_id == RunConfig.CharacterId.CYBER_MONK:
		tex = _load_texture_any(CHAR_CYBER_MONK_ART_PATH)
		if tex == null:
			tex = _build_cyber_monk_texture(facing_index)
	elif char_id == RunConfig.CharacterId.JU_FUFU:
		tex = _load_texture_any(CHAR_JU_FUFU_ART_PATH)
		if tex == null:
			tex = _build_ju_fufu_texture(facing_index)
	else:
		tex = get_player_texture(facing_index)
	_char_sprite_cache[key] = tex
	return tex

## 按角色 ID 获取冲刺攻击态高清立绘（全 4 名主角统一 512×512，缺失时安全回退待机立绘）。
static func get_character_dash_texture(char_id: int) -> Texture2D:
	if _char_dash_cache.has(char_id):
		return _char_dash_cache[char_id] as Texture2D
	var path: String = CHAR_LIN_JIABAN_DASH_ART_PATH
	match char_id:
		RunConfig.CharacterId.JUAN_AQIANG:
			path = CHAR_JUAN_AQIANG_DASH_ART_PATH
		RunConfig.CharacterId.CYBER_MONK:
			path = CHAR_CYBER_MONK_DASH_ART_PATH
		RunConfig.CharacterId.JU_FUFU:
			path = CHAR_JU_FUFU_DASH_ART_PATH
		_:
			path = CHAR_LIN_JIABAN_DASH_ART_PATH
	var tex: Texture2D = _load_texture_any(path)
	if tex == null:
		tex = get_character_sprite(char_id, 0)
	_char_dash_cache[char_id] = tex
	return tex

## 按角色 ID 获取觉醒奥义 Cut-in 专属高清立绘（全 4 名主角统一 512×512，缺失时安全回退待机立绘）。
static func get_character_ult_texture(char_id: int) -> Texture2D:
	if _char_ult_cache.has(char_id):
		return _char_ult_cache[char_id] as Texture2D
	var path: String = CHAR_LIN_JIABAN_ULT_ART_PATH
	match char_id:
		RunConfig.CharacterId.JUAN_AQIANG:
			path = CHAR_JUAN_AQIANG_ULT_ART_PATH
		RunConfig.CharacterId.CYBER_MONK:
			path = CHAR_CYBER_MONK_ULT_ART_PATH
		RunConfig.CharacterId.JU_FUFU:
			path = CHAR_JU_FUFU_ULT_ART_PATH
		_:
			path = CHAR_LIN_JIABAN_ULT_ART_PATH
	var tex: Texture2D = _load_texture_any(path)
	if tex == null:
		tex = get_character_sprite(char_id, 0)
	_char_ult_cache[char_id] = tex
	return tex

## 获取橘福福冲刺 / 机械虎爪攻击态高清立绘（保留旧公开接口向后兼容）。
static func get_ju_fufu_dash_texture() -> Texture2D:
	return get_character_dash_texture(RunConfig.CharacterId.JU_FUFU)

## 获取橘福福奥义爆发 / 胜利态高清立绘（保留旧公开接口向后兼容）。
static func get_ju_fufu_ult_texture() -> Texture2D:
	return get_character_ult_texture(RunConfig.CharacterId.JU_FUFU)

## 按角色 ID 获取左上角 HUD / 选人卡专用高清正方形头像贴图（128×128，兼容 CompressedTexture2D 解压与居中不裁头缩放）。
static func get_character_portrait(char_id: int) -> Texture2D:
	if _char_portrait_cache.has(char_id):
		return _char_portrait_cache[char_id] as Texture2D
	var base: Texture2D = get_character_sprite(char_id, 0)
	if base == null:
		return _build_player_portrait()
	var src_raw: Image = base.get_image()
	if src_raw == null or src_raw.is_empty():
		_char_portrait_cache[char_id] = base
		return base
	var src: Image = src_raw.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)

	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var bg_col: Color = Color(0.11, 0.08, 0.20, 1.0)
	var ring_col: Color = Color(0.76, 0.56, 1.0, 0.36)
	if char_id == RunConfig.CharacterId.JUAN_AQIANG:
		bg_col = Color(0.19, 0.09, 0.16, 1.0)
		ring_col = Color(1.0, 0.56, 0.78, 0.38)
	elif char_id == RunConfig.CharacterId.CYBER_MONK:
		bg_col = Color(0.09, 0.13, 0.22, 1.0)
		ring_col = Color(0.46, 0.84, 1.0, 0.40)
	elif char_id == RunConfig.CharacterId.JU_FUFU:
		bg_col = Color(0.20, 0.14, 0.06, 1.0)
		ring_col = Color(1.0, 0.80, 0.22, 0.36)
	img.fill(bg_col)
	_fill_aa_circle(img, 64.0, 64.0, 56.0, ring_col)

	var sw: int = src.get_width()
	var sh: int = src.get_height()
	if sw > 140 or sh > 140:
		# 高清全身立绘（512×512）：取上半身正方形特写并 Lanczos 缩至 124×124，确保头饰与全脸完整不裁头
		var crop_side: int = maxi(int(roundf(float(mini(sw, sh)) * 0.72)), 1)
		var crop_x: int = clampi((sw - crop_side) / 2, 0, maxi(sw - crop_side, 0))
		var crop_y: int = clampi(int(roundf(float(sh) * 0.01)), 0, maxi(sh - crop_side, 0))
		var region: Image = src.get_region(Rect2i(crop_x, crop_y, crop_side, crop_side))
		region.resize(124, 124, Image.INTERPOLATE_LANCZOS)
		img.blend_rect(region, Rect2i(0, 0, 124, 124), Vector2i(2, 2))
	else:
		img.blend_rect(src, Rect2i(0, 0, sw, sh), Vector2i(0, 4))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_char_portrait_cache[char_id] = tex
	return tex

## 获取武器占位贴图（&"W01" 太刀 / &"W02" 键帽冲锋枪 / &"W02_EVO" 青轴加特林）。
static func get_weapon_texture(weapon_id: StringName) -> ImageTexture:
	var key: StringName = weapon_id
	if key != &"W02" and key != &"W02_EVO":
		key = &"W01"
	if _weapon_cache.has(key):
		return _weapon_cache[key] as ImageTexture
	var tex: ImageTexture = null
	match key:
		&"W02":
			tex = _build_keycap_smg_texture()
		&"W02_EVO":
			tex = _build_keycap_gatling_evo_texture()
		_:
			tex = _build_katana_texture()
	_weapon_cache[key] = tex
	return tex

## 获取摸鱼史莱姆高清贴图（优先加载 spr_enemy_slime.png 256×256，缺失时回退程序占位）。
static func get_slime_texture() -> Texture2D:
	if _slime_tex != null:
		return _slime_tex
	_slime_tex = _load_texture_any(ENEMY_SLIME_ART_PATH)
	if _slime_tex == null:
		_slime_tex = _build_slime_texture()
	return _slime_tex

## 获取暴走键盘侠高清贴图（优先加载 spr_enemy_keyboard_warrior.png 256×256，缺失时回退程序占位）。
static func get_keyboard_warrior_texture() -> Texture2D:
	if _keyboard_tex != null:
		return _keyboard_tex
	_keyboard_tex = _load_texture_any(ENEMY_KEYBOARD_ART_PATH)
	if _keyboard_tex == null:
		_keyboard_tex = _build_keyboard_warrior_texture()
	return _keyboard_tex

## 获取细长渐变受击火花粒子贴图。
static func get_spark_texture() -> ImageTexture:
	if _spark_tex != null:
		return _spark_tex
	var w: int = 24
	var h: int = 8
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in range(h):
		var dy: float = absf((float(y) + 0.5) / float(h) * 2.0 - 1.0)
		for x: int in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var taper: float = sin(u * PI)
			var alpha: float = clampf((1.0 - dy / maxf(taper, 0.05)) * 1.4, 0.0, 1.0) * pow(u, 0.35)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex

## 获取供全程序 Shader Sprite2D 使用的 4×4 纯白贴图。
static func get_unit_white_texture() -> ImageTexture:
	if _unit_white_tex != null:
		return _unit_white_tex
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_unit_white_tex = ImageTexture.create_from_image(img)
	return _unit_white_tex

## 获取左上角 HUD 方形主角头像（支持 res://assets/art/art_char_player_avatar.png 零代码替换，默认使用林加班高清立绘裁剪）。
static func get_player_portrait() -> Texture2D:
	if _portrait_tex == null:
		_portrait_tex = get_character_portrait(RunConfig.CharacterId.LIN_JIABAN)
	return load_slot_or_fallback(null, "res://assets/art/art_char_player_avatar.png", _portrait_tex)

## 清空外部梗图与复用图标缓存（在运行时替换投放图或单元测试后调用）。
static func clear_drop_in_cache() -> void:
	_drop_in_tex_cache.clear()
	_item_icon_cache.clear()

## 按多格式（png/jpg/jpeg/webp）与大小写（原样优先、全小写兜底）在指定目录查找梗图路径；未找到返回空串。
static func find_drop_in_card_path(card_id: StringName, drop_in_dir: String = CARDS_DROP_IN_DIR) -> String:
	var raw_id: String = String(card_id).strip_edges()
	if raw_id.is_empty():
		return ""
	var normalized_dir: String = drop_in_dir if drop_in_dir.ends_with("/") else (drop_in_dir + "/")
	var stems: Array[String] = [raw_id]
	var lower_id: String = raw_id.to_lower()
	if lower_id != raw_id:
		stems.append(lower_id)
	var upper_id: String = raw_id.to_upper()
	if upper_id != raw_id and upper_id != lower_id:
		stems.append(upper_id)
	var abs_dir: String = ProjectSettings.globalize_path(normalized_dir)
	var disk_files: PackedStringArray = PackedStringArray()
	var exact_lookup: Dictionary = {}
	var lower_lookup: Dictionary = {}
	if DirAccess.dir_exists_absolute(abs_dir):
		disk_files = DirAccess.get_files_at(abs_dir)
		for file_name: String in disk_files:
			exact_lookup[file_name] = true
			var lower_name: String = file_name.to_lower()
			if not lower_lookup.has(lower_name):
				lower_lookup[lower_name] = file_name
	for ext: String in SUPPORTED_IMAGE_EXTENSIONS:
		for stem: String in stems:
			var file_candidate: String = "%s.%s" % [stem, ext]
			if exact_lookup.has(file_candidate):
				return normalized_dir + file_candidate
		var lower_candidate: String = "%s.%s" % [lower_id, ext]
		if lower_lookup.has(lower_candidate):
			return normalized_dir + String(lower_lookup[lower_candidate])
		if normalized_dir.begins_with("res://"):
			for stem: String in stems:
				var res_candidate: String = "%s%s.%s" % [normalized_dir, stem, ext]
				if ResourceLoader.exists(res_candidate):
					return res_candidate
	return ""

## 从统一梗图投放目录加载对应纹理（支持已导入资源与刚拖入磁盘的未导入 PNG/JPG/JPEG/WEBP）。
static func find_drop_in_card_texture(card_id: StringName, drop_in_dir: String = CARDS_DROP_IN_DIR) -> Texture2D:
	var normalized_dir: String = drop_in_dir if drop_in_dir.ends_with("/") else (drop_in_dir + "/")
	var cache_key: String = "%s|%s" % [normalized_dir, String(card_id)]
	if _drop_in_tex_cache.has(cache_key):
		var cached: Variant = _drop_in_tex_cache[cache_key]
		return cached as Texture2D if cached is Texture2D else null
	var found_path: String = find_drop_in_card_path(card_id, normalized_dir)
	var loaded: Texture2D = _load_texture_any(found_path) if not found_path.is_empty() else null
	if loaded != null:
		_drop_in_tex_cache[cache_key] = loaded
	return loaded

## 获取 4 选 1 票据卡/技能卡梗图（优先 explicit_art -> assets/art/cards/<id>.* -> explicit_icon -> 程序占位图）。
static func resolve_card_art(
	card_id: StringName,
	rarity: int,
	explicit_art: Texture2D = null,
	explicit_icon: Texture2D = null,
	drop_in_dir: String = CARDS_DROP_IN_DIR
) -> Texture2D:
	if explicit_art != null:
		return explicit_art
	var drop_in_tex: Texture2D = find_drop_in_card_texture(card_id, drop_in_dir)
	if drop_in_tex != null:
		return drop_in_tex
	if explicit_icon != null:
		return explicit_icon
	return get_card_art(card_id, rarity)

## 获取按 ID 与稀有度缓存的程序宽幅赛博梗风占位卡面（240×136）。
static func get_card_art(card_id: StringName, rarity: int = 0) -> ImageTexture:
	var cache_key: String = "%s:%d" % [String(card_id), rarity]
	if _card_art_cache.has(cache_key):
		return _card_art_cache[cache_key] as ImageTexture
	var tex: ImageTexture = _build_card_art(card_id, rarity)
	_card_art_cache[cache_key] = tex
	return tex

## 获取左上角 HUD 武器/技能/遗物/强化小图标（优先 explicit_icon -> assets/art/ico_<id>.* -> 一图复用 cards/<id>.* 自动居中裁切缩放 -> 程序占位图）。
static func resolve_item_icon(
	item_id: StringName,
	rarity: int = 0,
	explicit_icon: Texture2D = null,
	drop_in_dir: String = CARDS_DROP_IN_DIR
) -> Texture2D:
	if explicit_icon != null:
		return explicit_icon
	var normalized_dir: String = drop_in_dir if drop_in_dir.ends_with("/") else (drop_in_dir + "/")
	var cache_key: String = "%s|%s:%d" % [normalized_dir, String(item_id), rarity]
	if _item_icon_cache.has(cache_key):
		return _item_icon_cache[cache_key] as Texture2D

	var raw_id: String = String(item_id).strip_edges()
	if not raw_id.is_empty():
		var dedicated_key: StringName = StringName("ico_%s" % raw_id.to_lower())
		var dedicated_path: String = find_drop_in_card_path(dedicated_key, DEDICATED_ICON_DIR)
		if not dedicated_path.is_empty():
			var dedicated_tex: Texture2D = _load_texture_any(dedicated_path)
			if dedicated_tex != null:
				_item_icon_cache[cache_key] = dedicated_tex
				return dedicated_tex

	var source_card: Texture2D = find_drop_in_card_texture(item_id, normalized_dir)
	if source_card == null:
		source_card = get_card_art(item_id, rarity)
	var icon_tex: Texture2D = _crop_square_icon(source_card, REUSED_ICON_SIZE_PX)
	_item_icon_cache[cache_key] = icon_tex
	return icon_tex

static func _load_texture_any(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			var loaded_tex: Texture2D = res as Texture2D
			if loaded_tex.get_width() > 0 and loaded_tex.get_height() > 0:
				return loaded_tex
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func _crop_square_icon(source_tex: Texture2D, target_size: int) -> Texture2D:
	if source_tex == null:
		return get_unit_white_texture()
	var img: Image = source_tex.get_image()
	if img == null or img.is_empty():
		return source_tex
	if img.is_compressed():
		img = img.duplicate() as Image
		img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var side: int = mini(w, h)
	if side <= 0:
		return source_tex
	var crop_x: int = (w - side) / 2
	var crop_y: int = (h - side) / 2
	var cropped: Image = img.get_region(Rect2i(crop_x, crop_y, side, side))
	cropped.resize(target_size, target_size, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(cropped)

static func _build_player_texture(facing_index: int) -> ImageTexture:
	# 128×128 高清 Q 版赛博小电视主角（对齐预览图简约萌系风格，配合 Sprite 0.5x 显示呈 2x 超采样抗锯齿）。
	var w: int = 128
	var h: int = 128
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var ink: Color = Color(0.08, 0.09, 0.14, 1.0)
	var shell_hi: Color = Color(0.98, 0.99, 1.0, 1.0)
	var shell_mid: Color = Color(0.88, 0.92, 0.97, 1.0)
	var shell_sh: Color = Color(0.74, 0.80, 0.89, 1.0)
	var screen_bg: Color = Color(0.96, 0.98, 1.0, 1.0)
	var screen_tint: Color = Color(0.86, 0.93, 0.99, 1.0)
	var cyan: Color = Color(0.24, 0.92, 1.0, 1.0)
	var tie: Color = Color(0.96, 0.22, 0.36, 1.0)
	var tie_hi: Color = Color(1.0, 0.48, 0.56, 1.0)
	var blush: Color = Color(1.0, 0.54, 0.68, 0.65)
	var shoe: Color = Color(0.16, 0.18, 0.28, 1.0)

	# 顶部双呆毛小天线（带圆头）
	var ant_l_base: Vector2 = Vector2(52.0, 30.0) if facing_index != 2 else Vector2(56.0, 30.0)
	var ant_l_tip: Vector2 = Vector2(38.0, 14.0) if facing_index != 2 else Vector2(44.0, 14.0)
	var ant_r_base: Vector2 = Vector2(76.0, 30.0) if facing_index != 2 else Vector2(74.0, 30.0)
	var ant_r_tip: Vector2 = Vector2(90.0, 14.0) if facing_index != 2 else Vector2(88.0, 16.0)
	_draw_segment(img, ant_l_base, ant_l_tip, 6.0, ink)
	_draw_segment(img, ant_r_base, ant_r_tip, 6.0, ink)
	_draw_segment(img, ant_l_base, ant_l_tip, 2.8, shell_mid)
	_draw_segment(img, ant_r_base, ant_r_tip, 2.8, shell_mid)
	_fill_aa_circle(img, ant_l_tip.x, ant_l_tip.y, 5.5, ink)
	_fill_aa_circle(img, ant_l_tip.x, ant_l_tip.y, 3.2, cyan)
	_fill_aa_circle(img, ant_r_tip.x, ant_r_tip.y, 5.5, ink)
	_fill_aa_circle(img, ant_r_tip.x, ant_r_tip.y, 3.2, tie)

	# Q 版小短腿（居中或侧身跨步）
	if facing_index == 2:
		_fill_aa_round_rect(img, 46.0, 96.0, 16.0, 20.0, 6.0, ink)
		_fill_aa_round_rect(img, 49.0, 99.0, 10.0, 14.0, 4.0, shoe)
		_fill_aa_round_rect(img, 68.0, 94.0, 18.0, 20.0, 6.0, ink)
		_fill_aa_round_rect(img, 71.0, 97.0, 12.0, 14.0, 4.0, shoe)
	else:
		_fill_aa_round_rect(img, 44.0, 96.0, 16.0, 20.0, 6.0, ink)
		_fill_aa_round_rect(img, 47.0, 99.0, 10.0, 14.0, 4.0, shoe)
		_fill_aa_round_rect(img, 68.0, 96.0, 16.0, 20.0, 6.0, ink)
		_fill_aa_round_rect(img, 71.0, 99.0, 10.0, 14.0, 4.0, shoe)

	# 迷你社畜小身体 + 绯红领带
	_fill_aa_round_rect(img, 40.0, 82.0, 48.0, 22.0, 10.0, ink)
	_fill_aa_round_rect(img, 44.0, 85.0, 40.0, 16.0, 7.0, Color(0.20, 0.24, 0.36, 1.0))
	if facing_index != 1:
		var tie_x: float = 61.0 if facing_index == 0 else 70.0
		_fill_aa_round_rect(img, tie_x - 3.0, 84.0, 12.0, 16.0, 4.0, shell_hi)
		_fill_aa_round_rect(img, tie_x, 86.0, 6.0, 15.0, 3.0, tie)
		_fill_aa_round_rect(img, tie_x + 1.0, 87.0, 2.5, 6.0, 1.0, tie_hi)

	# Q 版大圆角小电视头外壳（粗黑描边 + 赛璐璐明暗）
	_fill_aa_round_rect(img, 20.0, 26.0, 88.0, 64.0, 18.0, ink)
	_fill_aa_round_rect(img, 25.0, 31.0, 78.0, 54.0, 14.0, shell_sh)
	_fill_aa_round_rect(img, 25.0, 31.0, 78.0, 48.0, 14.0, shell_hi)

	if facing_index == 1:
		# 背面：散热格栅 + 青色电源指示灯
		_fill_aa_round_rect(img, 36.0, 40.0, 56.0, 34.0, 8.0, shell_mid)
		for row: int in range(3):
			_fill_aa_round_rect(img, 44.0, 46.0 + float(row) * 8.0, 40.0, 4.0, 2.0, Color(0.42, 0.48, 0.58, 1.0))
		_fill_aa_circle(img, 84.0, 76.0, 4.0, cyan)
	else:
		# 正面 / 侧面屏幕脸
		var sx: float = 31.0 if facing_index == 0 else 36.0
		var sw: float = 66.0 if facing_index == 0 else 62.0
		_fill_aa_round_rect(img, sx - 2.0, 36.0, sw + 4.0, 42.0, 10.0, Color(0.24, 0.28, 0.38, 1.0))
		_fill_aa_round_rect(img, sx, 38.0, sw, 38.0, 8.0, screen_bg)
		_fill_aa_round_rect(img, sx + 2.0, 40.0, sw - 4.0, 10.0, 5.0, screen_tint)

		# 俏皮 ^ω^ 颜文字表情 + 腮红（呼应预览图小电视萌感）
		var cx: float = 64.0 if facing_index == 0 else 70.0
		var eye_span: float = 16.0 if facing_index == 0 else 13.0
		# 左眼 ^
		_draw_segment(img, Vector2(cx - eye_span - 6.0, 56.0), Vector2(cx - eye_span, 49.0), 3.6, ink)
		_draw_segment(img, Vector2(cx - eye_span, 49.0), Vector2(cx - eye_span + 6.0, 56.0), 3.6, ink)
		# 右眼 ^
		_draw_segment(img, Vector2(cx + eye_span - 6.0, 56.0), Vector2(cx + eye_span, 49.0), 3.6, ink)
		_draw_segment(img, Vector2(cx + eye_span, 49.0), Vector2(cx + eye_span + 6.0, 56.0), 3.6, ink)
		# 猫嘴 ω
		_draw_segment(img, Vector2(cx - 7.0, 61.0), Vector2(cx - 3.5, 65.0), 3.0, ink)
		_draw_segment(img, Vector2(cx - 3.5, 65.0), Vector2(cx, 61.0), 3.0, ink)
		_draw_segment(img, Vector2(cx, 61.0), Vector2(cx + 3.5, 65.0), 3.0, ink)
		_draw_segment(img, Vector2(cx + 3.5, 65.0), Vector2(cx + 7.0, 61.0), 3.0, ink)
		# 腮红
		_fill_aa_ellipse(img, cx - eye_span - 3.0, 62.0, 6.0, 3.6, blush)
		_fill_aa_ellipse(img, cx + eye_span + 3.0, 62.0, 6.0, 3.6, blush)

	return ImageTexture.create_from_image(img)

## 卷王阿强（弹幕狂魔）：128×128 红黑赛博兜帽 + 霓虹青红发光护目镜 + 疾风冲刺围巾 Q 版造型。
static func _build_juan_aqiang_texture(facing_index: int) -> ImageTexture:
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.06, 0.05, 0.09, 1.0)
	var hood_dark: Color = Color(0.14, 0.13, 0.20, 1.0)
	var hood_hi: Color = Color(0.26, 0.22, 0.34, 1.0)
	var crimson: Color = Color(0.98, 0.18, 0.36, 1.0)
	var crimson_hi: Color = Color(1.0, 0.48, 0.58, 1.0)
	var cyan: Color = Color(0.28, 0.96, 1.0, 1.0)
	var skin: Color = Color(0.98, 0.86, 0.78, 1.0)

	# 漂浮红色冲刺短披风/围巾尾摆
	if facing_index == 2:
		_draw_segment(img, Vector2(44.0, 84.0), Vector2(16.0, 96.0), 14.0, ink)
		_draw_segment(img, Vector2(44.0, 84.0), Vector2(18.0, 95.0), 8.5, crimson)
	else:
		_draw_segment(img, Vector2(36.0, 86.0), Vector2(22.0, 102.0), 12.0, ink)
		_draw_segment(img, Vector2(36.0, 86.0), Vector2(24.0, 100.0), 7.0, crimson)

	# 赛博跑鞋小短腿
	_fill_aa_round_rect(img, 44.0, 96.0, 16.0, 20.0, 6.0, ink)
	_fill_aa_round_rect(img, 47.0, 99.0, 10.0, 14.0, 4.0, crimson)
	_fill_aa_round_rect(img, 68.0, 96.0, 16.0, 20.0, 6.0, ink)
	_fill_aa_round_rect(img, 71.0, 99.0, 10.0, 14.0, 4.0, crimson)

	# 红黑战术卫衣躯干 + 胸口闪电条
	_fill_aa_round_rect(img, 38.0, 78.0, 52.0, 26.0, 10.0, ink)
	_fill_aa_round_rect(img, 42.0, 82.0, 44.0, 18.0, 7.0, hood_dark)
	_fill_aa_round_rect(img, 44.0, 84.0, 10.0, 14.0, 4.0, crimson)
	_fill_aa_round_rect(img, 74.0, 84.0, 10.0, 14.0, 4.0, crimson)
	if facing_index != 1:
		_fill_aa_round_rect(img, 59.0, 84.0, 10.0, 14.0, 3.0, cyan)

	# 顶部尖角赛博兜帽外壳
	_fill_aa_ellipse(img, 64.0, 52.0, 42.0, 38.0, ink)
	_fill_aa_ellipse(img, 64.0, 52.0, 37.0, 33.0, hood_dark)
	_fill_aa_ellipse(img, 62.0, 42.0, 30.0, 20.0, hood_hi)
	# 兜帽双红霓虹边线
	_draw_segment(img, Vector2(32.0, 34.0), Vector2(48.0, 18.0), 8.0, ink)
	_draw_segment(img, Vector2(32.0, 34.0), Vector2(48.0, 18.0), 4.0, crimson)
	_draw_segment(img, Vector2(96.0, 34.0), Vector2(80.0, 18.0), 8.0, ink)
	_draw_segment(img, Vector2(96.0, 34.0), Vector2(80.0, 18.0), 4.0, crimson)

	if facing_index == 1:
		# 背面：红黑兜帽折纹 + 发光闪电徽章
		_fill_aa_round_rect(img, 48.0, 40.0, 32.0, 28.0, 8.0, Color(0.18, 0.16, 0.26, 1.0))
		_draw_segment(img, Vector2(68.0, 44.0), Vector2(58.0, 54.0), 4.5, crimson_hi)
		_draw_segment(img, Vector2(58.0, 54.0), Vector2(70.0, 56.0), 4.5, crimson_hi)
		_draw_segment(img, Vector2(70.0, 56.0), Vector2(60.0, 66.0), 4.5, cyan)
	else:
		# 正面 / 侧面兜帽阴影下的脸 + 超燃霓虹护目镜
		var fx: float = 64.0 if facing_index == 0 else 70.0
		_fill_aa_ellipse(img, fx, 58.0, 26.0, 20.0, skin)
		# 炫酷红边青芯发光护目镜
		_fill_aa_round_rect(img, fx - 27.0, 42.0, 54.0, 20.0, 8.0, ink)
		_fill_aa_round_rect(img, fx - 23.0, 45.0, 46.0, 14.0, 6.0, crimson)
		_fill_aa_round_rect(img, fx - 18.0, 47.0, 36.0, 10.0, 4.0, cyan)
		_fill_aa_round_rect(img, fx - 12.0, 49.0, 18.0, 4.0, 2.0, Color.WHITE)
		# 自信嚣张咧嘴笑
		_draw_segment(img, Vector2(fx - 9.0, 68.0), Vector2(fx + 10.0, 66.0), 3.2, ink)
		_draw_segment(img, Vector2(fx + 4.0, 66.0), Vector2(fx + 11.0, 63.0), 2.8, ink)
	return ImageTexture.create_from_image(img)

## 星野（阿拜多斯大叔）：128×128 兜底 Q 版立绘（粉发呆毛 + 白色几何光环 + 异色瞳 + 白衬衫天青领带；优先加载 512×512 高清立绘）。
static func _build_cyber_monk_texture(facing_index: int) -> ImageTexture:
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.08, 0.08, 0.12, 1.0)
	var hair_pink: Color = Color(1.0, 0.82, 0.88, 1.0)
	var hair_hi: Color = Color(1.0, 0.92, 0.95, 1.0)
	var shirt_w: Color = Color(0.97, 0.98, 1.0, 1.0)
	var tie_cyan: Color = Color(0.40, 0.86, 1.0, 1.0)
	var skirt_dark: Color = Color(0.20, 0.22, 0.28, 1.0)
	var skin: Color = Color(1.0, 0.92, 0.88, 1.0)

	# 顶部阿拜多斯白色几何光环
	_fill_aa_ellipse(img, 64.0, 16.0, 32.0, 8.0, Color(0.96, 0.98, 1.0, 0.95))
	_fill_aa_ellipse(img, 64.0, 16.0, 20.0, 4.5, Color(0.0, 0.0, 0.0, 0.0))

	# 披肩长粉发背影 + 白衬衫与百褶裙
	_fill_aa_round_rect(img, 32.0, 56.0, 64.0, 58.0, 16.0, ink)
	_fill_aa_round_rect(img, 36.0, 60.0, 56.0, 50.0, 12.0, hair_pink)
	_fill_aa_round_rect(img, 44.0, 74.0, 40.0, 22.0, 6.0, ink)
	_fill_aa_round_rect(img, 47.0, 77.0, 34.0, 16.0, 4.0, shirt_w)
	_fill_aa_round_rect(img, 42.0, 94.0, 44.0, 18.0, 5.0, ink)
	_fill_aa_round_rect(img, 45.0, 96.0, 38.0, 14.0, 4.0, skirt_dark)
	if facing_index != 1:
		_draw_segment(img, Vector2(64.0, 79.0), Vector2(64.0, 99.0), 6.0, tie_cyan)

	# 头部与粉色刘海
	_fill_aa_circle(img, 64.0, 52.0, 30.0, ink)
	_fill_aa_circle(img, 64.0, 52.0, 26.0, skin)
	_fill_aa_ellipse(img, 64.0, 38.0, 29.0, 16.0, hair_pink)
	_fill_aa_ellipse(img, 58.0, 34.0, 14.0, 6.0, hair_hi)

	if facing_index != 1:
		var cx: float = 64.0 if facing_index == 0 else 68.0
		# 金蓝异色瞳 + 慵懒微笑
		_fill_aa_circle(img, cx - 11.0, 54.0, 6.0, ink)
		_fill_aa_circle(img, cx - 11.0, 54.0, 4.4, Color(0.98, 0.78, 0.34, 1.0))
		_fill_aa_circle(img, cx + 11.0, 54.0, 6.0, ink)
		_fill_aa_circle(img, cx + 11.0, 54.0, 4.4, Color(0.42, 0.82, 1.0, 1.0))
		_draw_segment(img, Vector2(cx - 5.0, 65.0), Vector2(cx + 5.0, 65.0), 2.8, ink)
	return ImageTexture.create_from_image(img)

## 橘福福（虎破拳师）：128×128 Q 版萌虎少女（黑白条纹虎耳 + 金黄虎纹刘海长发 + 藏蓝衬衫木牌 + 亮黄短褂红绳盘扣 + 黑短裤虎尾）。
static func _build_ju_fufu_texture(facing_index: int) -> ImageTexture:
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.09, 0.07, 0.09, 1.0)
	var hair_gold: Color = Color(0.98, 0.81, 0.22, 1.0)
	var hair_hi: Color = Color(1.0, 0.92, 0.50, 1.0)
	var hair_sh: Color = Color(0.86, 0.64, 0.14, 1.0)
	var hair_inner: Color = Color(0.91, 0.92, 0.97, 1.0)
	var stripe_dark: Color = Color(0.18, 0.14, 0.14, 1.0)
	var skin: Color = Color(0.99, 0.90, 0.85, 1.0)
	var blush: Color = Color(1.0, 0.62, 0.68, 0.60)
	var navy_shirt: Color = Color(0.29, 0.31, 0.49, 1.0)
	var jacket_gold: Color = Color(0.96, 0.74, 0.18, 1.0)
	var jacket_dark: Color = Color(0.15, 0.16, 0.20, 1.0)
	var red_knot: Color = Color(0.94, 0.22, 0.24, 1.0)
	var wood_tag: Color = Color(0.76, 0.50, 0.22, 1.0)
	var eye_gold: Color = Color(0.98, 0.82, 0.24, 1.0)
	var eye_slate: Color = Color(0.24, 0.30, 0.42, 1.0)

	# 背后蓬松金黄虎尾（带黑色虎纹）
	var tail_start: Vector2 = Vector2(44.0, 96.0) if facing_index == 2 else Vector2(88.0, 96.0)
	var tail_mid: Vector2 = Vector2(20.0, 92.0) if facing_index == 2 else Vector2(106.0, 90.0)
	var tail_tip: Vector2 = Vector2(14.0, 76.0) if facing_index == 2 else Vector2(112.0, 74.0)
	_draw_segment(img, tail_start, tail_mid, 13.0, ink)
	_draw_segment(img, tail_mid, tail_tip, 12.0, ink)
	_draw_segment(img, tail_start, tail_mid, 8.2, hair_gold)
	_draw_segment(img, tail_mid, tail_tip, 7.6, hair_gold)
	_fill_aa_circle(img, tail_tip.x, tail_tip.y, 4.4, hair_inner)
	_draw_segment(img, tail_mid + Vector2(-2.0, -3.0), tail_mid + Vector2(3.0, 3.0), 3.0, stripe_dark)

	# 后发底摆（白灰内衬 + 金黄外发尾）
	_fill_aa_ellipse(img, 64.0, 66.0, 40.0, 34.0, ink)
	_fill_aa_ellipse(img, 64.0, 66.0, 35.5, 30.0, hair_gold)
	if facing_index != 1:
		_fill_aa_ellipse(img, 64.0, 72.0, 29.0, 22.0, hair_inner)

	# Q 版双腿与黑色短靴
	if facing_index == 2:
		_fill_aa_round_rect(img, 48.0, 98.0, 14.0, 19.0, 5.0, ink)
		_fill_aa_round_rect(img, 51.0, 100.0, 8.0, 9.0, 3.0, skin)
		_fill_aa_round_rect(img, 50.0, 107.0, 10.0, 8.0, 3.0, jacket_dark)
		_fill_aa_round_rect(img, 67.0, 96.0, 15.0, 20.0, 5.0, ink)
		_fill_aa_round_rect(img, 70.0, 98.0, 9.0, 9.0, 3.0, skin)
		_fill_aa_round_rect(img, 69.0, 106.0, 11.0, 8.0, 3.0, jacket_dark)
	else:
		_fill_aa_round_rect(img, 46.0, 98.0, 14.0, 19.0, 5.0, ink)
		_fill_aa_round_rect(img, 49.0, 100.0, 8.0, 8.0, 3.0, skin)
		_fill_aa_round_rect(img, 48.0, 107.0, 10.0, 8.0, 3.0, jacket_dark)
		_fill_aa_round_rect(img, 68.0, 98.0, 14.0, 19.0, 5.0, ink)
		_fill_aa_round_rect(img, 71.0, 100.0, 8.0, 8.0, 3.0, skin)
		_fill_aa_round_rect(img, 70.0, 107.0, 10.0, 8.0, 3.0, jacket_dark)

	# 黑色武道短裤 + 银色虎头腰带扣 + 白色虎纹印花
	_fill_aa_round_rect(img, 42.0, 89.0, 44.0, 16.0, 6.0, ink)
	_fill_aa_round_rect(img, 45.0, 91.0, 38.0, 12.0, 4.0, jacket_dark)
	_fill_aa_circle(img, 64.0, 93.0, 3.8, Color(0.84, 0.88, 0.94, 1.0))
	_fill_aa_round_rect(img, 70.0, 96.0, 9.0, 4.0, 2.0, Color(0.95, 0.96, 1.0, 0.88))

	# 上身：藏蓝衬衫 + 亮黄短武侠外套 + 黑色宽袖口与红头中国结盘扣
	_fill_aa_round_rect(img, 36.0, 74.0, 56.0, 22.0, 9.0, ink)
	_fill_aa_round_rect(img, 40.0, 77.0, 48.0, 16.0, 6.0, jacket_gold)
	# 左右黑色露指袖套 + 红点盘扣
	_fill_aa_round_rect(img, 33.0, 79.0, 12.0, 14.0, 4.0, ink)
	_fill_aa_round_rect(img, 35.0, 81.0, 8.0, 10.0, 3.0, jacket_dark)
	_fill_aa_circle(img, 41.0, 81.0, 2.4, red_knot)
	_fill_aa_round_rect(img, 83.0, 79.0, 12.0, 14.0, 4.0, ink)
	_fill_aa_round_rect(img, 85.0, 81.0, 8.0, 10.0, 3.0, jacket_dark)
	_fill_aa_circle(img, 87.0, 81.0, 2.4, red_knot)
	if facing_index != 1:
		var chest_x: float = 64.0 if facing_index == 0 else 68.0
		_fill_aa_round_rect(img, chest_x - 11.0, 76.0, 22.0, 17.0, 4.0, navy_shirt)
		_fill_aa_circle(img, chest_x, 82.0, 1.6, ink)
		_fill_aa_circle(img, chest_x, 87.0, 1.6, ink)
		# 胸前标志性木制小腰牌（斜挂）
		_draw_segment(img, Vector2(chest_x - 13.0, 81.0), Vector2(chest_x - 2.0, 83.5), 7.5, ink)
		_draw_segment(img, Vector2(chest_x - 12.0, 81.2), Vector2(chest_x - 3.0, 83.3), 4.6, wood_tag)

	# 顶部一对圆滚滚黑白虎耳（黑外缘 + 金耳基 + 蓬松白绒毛内耳）
	var ear_l: Vector2 = Vector2(39.0, 23.0) if facing_index != 2 else Vector2(43.0, 23.0)
	var ear_r: Vector2 = Vector2(89.0, 23.0) if facing_index != 2 else Vector2(86.0, 23.0)
	for ear_pt: Vector2 in [ear_l, ear_r]:
		_fill_aa_circle(img, ear_pt.x, ear_pt.y, 13.5, ink)
		_fill_aa_circle(img, ear_pt.x, ear_pt.y, 10.6, stripe_dark)
		_fill_aa_ellipse(img, ear_pt.x, ear_pt.y + 4.5, 9.2, 6.2, hair_gold)
		if facing_index != 1:
			_fill_aa_circle(img, ear_pt.x, ear_pt.y + 1.5, 6.6, Color(0.97, 0.96, 0.97, 1.0))
			_fill_aa_circle(img, ear_pt.x, ear_pt.y + 3.0, 3.6, Color(1.0, 0.80, 0.80, 0.80))

	# 圆润大头轮廓（金黄长发包裹）
	_fill_aa_ellipse(img, 64.0, 49.0, 34.0, 31.0, ink)
	_fill_aa_ellipse(img, 64.0, 49.0, 30.0, 27.0, hair_gold)
	_fill_aa_ellipse(img, 60.0, 34.0, 22.0, 12.0, hair_hi)

	if facing_index == 1:
		# 背面：垂顺金黄长发 + 黑色虎纹横条 + 底部柔和暗影
		_fill_aa_ellipse(img, 64.0, 62.0, 30.0, 24.0, hair_sh)
		_fill_aa_ellipse(img, 64.0, 52.0, 28.0, 22.0, hair_gold)
		_fill_aa_ellipse(img, 62.0, 37.0, 20.0, 10.0, hair_hi)
		_draw_segment(img, Vector2(40.0, 56.0), Vector2(49.0, 54.0), 3.4, stripe_dark)
		_draw_segment(img, Vector2(79.0, 54.0), Vector2(88.0, 56.0), 3.4, stripe_dark)
		_draw_segment(img, Vector2(42.0, 64.0), Vector2(51.0, 62.0), 3.0, stripe_dark)
		_draw_segment(img, Vector2(77.0, 62.0), Vector2(86.0, 64.0), 3.0, stripe_dark)
	else:
		# 正面 / 侧面萌脸
		var fx: float = 64.0 if facing_index == 0 else 69.0
		_fill_aa_ellipse(img, fx, 55.0, 23.0, 20.5, skin)
		# 齐刘海（带发缝与高光）
		_fill_aa_round_rect(img, fx - 23.0, 30.0, 46.0, 17.0, 7.0, hair_gold)
		_fill_aa_round_rect(img, fx - 18.0, 32.0, 36.0, 6.0, 3.0, hair_hi)
		_draw_segment(img, Vector2(fx - 9.0, 39.0), Vector2(fx - 8.0, 47.0), 2.2, hair_sh)
		_draw_segment(img, Vector2(fx + 2.0, 39.0), Vector2(fx + 2.0, 47.0), 2.2, hair_sh)
		_draw_segment(img, Vector2(fx + 11.0, 39.0), Vector2(fx + 10.0, 47.0), 2.2, hair_sh)

		# 垂落双侧鬓发（金黄渐白尖 + 标志性小虎纹）
		var side_l_x: float = fx - 25.0
		var side_r_x: float = fx + 24.0
		_draw_segment(img, Vector2(side_l_x, 42.0), Vector2(side_l_x - 3.0, 78.0), 11.0, ink)
		_draw_segment(img, Vector2(side_l_x, 42.0), Vector2(side_l_x - 3.0, 77.0), 7.2, hair_gold)
		_draw_segment(img, Vector2(side_l_x - 1.5, 65.0), Vector2(side_l_x - 3.0, 77.0), 5.6, hair_inner)
		_draw_segment(img, Vector2(side_l_x - 4.0, 56.0), Vector2(side_l_x + 2.0, 55.0), 2.6, stripe_dark)

		_draw_segment(img, Vector2(side_r_x, 42.0), Vector2(side_r_x + 3.0, 78.0), 11.0, ink)
		_draw_segment(img, Vector2(side_r_x, 42.0), Vector2(side_r_x + 3.0, 77.0), 7.2, hair_gold)
		_draw_segment(img, Vector2(side_r_x + 1.5, 65.0), Vector2(side_r_x + 3.0, 77.0), 5.6, hair_inner)
		_draw_segment(img, Vector2(side_r_x - 2.0, 55.0), Vector2(side_r_x + 4.0, 56.0), 2.6, stripe_dark)

		# 亮晶晶蓝金渐变动漫大眼
		var eye_span: float = 11.5 if facing_index == 0 else 9.5
		for side_sign: float in [-1.0, 1.0]:
			var ex: float = fx + side_sign * eye_span
			var ey: float = 54.0
			_fill_aa_ellipse(img, ex, ey, 5.8, 6.2, ink)
			_fill_aa_ellipse(img, ex, ey + 0.5, 4.6, 5.0, eye_slate)
			_fill_aa_ellipse(img, ex, ey + 2.0, 3.8, 3.0, eye_gold)
			_fill_aa_circle(img, ex - 1.5, ey - 1.5, 1.8, Color.WHITE)
			_fill_aa_circle(img, ex + 1.6, ey + 1.4, 1.1, Color(1.0, 0.98, 0.82, 1.0))

		# 柔粉腮红与带虎牙元气笑脸
		_fill_aa_ellipse(img, fx - eye_span - 3.5, 61.5, 4.8, 2.8, blush)
		_fill_aa_ellipse(img, fx + eye_span + 3.5, 61.5, 4.8, 2.8, blush)
		_draw_segment(img, Vector2(fx - 4.5, 64.5), Vector2(fx, 66.5), 2.4, ink)
		_draw_segment(img, Vector2(fx, 66.5), Vector2(fx + 4.8, 64.2), 2.4, ink)
		_fill_aa_circle(img, fx + 3.2, 65.4, 1.4, Color.WHITE)

	return ImageTexture.create_from_image(img)

static func _build_katana_texture() -> ImageTexture:
	var img: Image = Image.create(64, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var handle: Color = Color(0.14, 0.16, 0.22, 1.0)
	var guard: Color = Color(0.95, 0.24, 0.42, 1.0)
	var blade: Color = Color(0.84, 0.96, 1.0, 1.0)
	var edge: Color = Color(0.32, 0.96, 1.0, 1.0)

	_fill_aa_round_rect(img, 2.0, 9.0, 16.0, 6.0, 2.5, handle)
	_fill_rect(img, 5, 10, 2, 4, guard)
	_fill_rect(img, 10, 10, 2, 4, guard)
	_fill_aa_round_rect(img, 17.0, 5.0, 4.0, 14.0, 1.5, guard)
	_fill_aa_round_rect(img, 21.0, 8.0, 37.0, 7.0, 2.5, blade)
	_fill_rect(img, 21, 8, 39, 2, edge)
	_draw_segment(img, Vector2(56.0, 9.0), Vector2(62.0, 12.0), 2.8, edge)
	return ImageTexture.create_from_image(img)

static func _build_keycap_smg_texture() -> ImageTexture:
	var img: Image = Image.create(56, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var body: Color = Color(0.16, 0.19, 0.28, 1.0)
	var top_hi: Color = Color(0.28, 0.34, 0.46, 1.0)
	var cyan: Color = Color(0.32, 0.94, 1.0, 1.0)
	var accent: Color = Color(0.95, 0.26, 0.44, 1.0)

	_fill_aa_round_rect(img, 6.0, 7.0, 32.0, 12.0, 4.0, body)
	_fill_aa_round_rect(img, 8.0, 7.0, 28.0, 4.0, 2.0, top_hi)
	_fill_aa_round_rect(img, 36.0, 10.0, 15.0, 6.0, 2.0, Color(0.22, 0.27, 0.38, 1.0))
	_fill_rect(img, 49, 10, 4, 6, cyan)
	_fill_rect(img, 11, 10, 5, 4, cyan)
	_fill_rect(img, 18, 10, 5, 4, accent)
	_fill_rect(img, 25, 10, 5, 4, cyan)
	_fill_aa_round_rect(img, 12.0, 18.0, 6.0, 8.0, 2.0, body)
	_fill_aa_round_rect(img, 26.0, 18.0, 6.0, 7.0, 2.0, Color(0.20, 0.25, 0.36, 1.0))
	return ImageTexture.create_from_image(img)

static func _build_keycap_gatling_evo_texture() -> ImageTexture:
	var img: Image = Image.create(64, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var body: Color = Color(0.10, 0.12, 0.22, 1.0)
	var hi: Color = Color(0.28, 0.34, 0.50, 1.0)
	var cyan: Color = Color(0.22, 0.96, 1.0, 1.0)
	var magenta: Color = Color(0.98, 0.30, 0.84, 1.0)
	var gold: Color = Color(1.0, 0.84, 0.26, 1.0)
	_fill_aa_round_rect(img, 4.0, 8.0, 26.0, 15.0, 4.0, body)
	_fill_aa_round_rect(img, 6.0, 8.0, 22.0, 4.0, 2.0, hi)
	_fill_rect(img, 9, 13, 16, 4, cyan)
	# RGB 键帽弹鼓
	_fill_aa_round_rect(img, 10.0, 22.0, 16.0, 10.0, 3.0, body)
	_fill_rect(img, 12, 24, 3, 3, cyan)
	_fill_rect(img, 16, 24, 3, 3, gold)
	_fill_rect(img, 20, 24, 3, 3, magenta)
	_fill_rect(img, 12, 28, 3, 2, magenta)
	_fill_rect(img, 16, 28, 3, 2, cyan)
	_fill_rect(img, 20, 28, 3, 2, gold)
	# 三联旋转霓虹加特林枪管 + 金色箍环
	for by: int in [10, 15, 20]:
		var bcol: Color = cyan if by != 15 else magenta
		_fill_rect(img, 29, by - 1, 30, 3, Color(0.18, 0.22, 0.34, 1.0))
		_fill_rect(img, 31, by, 28, 1, bcol)
	_fill_rect(img, 39, 8, 4, 15, gold)
	_fill_rect(img, 51, 8, 4, 15, gold)
	_fill_aa_circle(img, 60.0, 15.0, 3.5, cyan)
	return ImageTexture.create_from_image(img)

static func _build_slime_texture() -> ImageTexture:
	# 128×128 圆润赛璐璐摸鱼史莱姆（深梅紫/果冻光泽 + 粗黑描边 + 俏皮表情 + 体内橙色小鱼）
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var ink: Color = Color(0.08, 0.07, 0.13, 1.0)
	var body_dark: Color = Color(0.30, 0.22, 0.38, 1.0)
	var body_mid: Color = Color(0.44, 0.33, 0.54, 1.0)
	var body_hi: Color = Color(0.66, 0.56, 0.78, 0.82)
	var gloss: Color = Color(0.92, 0.88, 1.0, 0.85)
	var fish: Color = Color(1.0, 0.58, 0.20, 0.96)
	var fish_hi: Color = Color(1.0, 0.84, 0.42, 0.96)
	var cheek: Color = Color(0.96, 0.34, 0.48, 0.72)

	# 粗黑外轮廓 + 圆润果冻体
	_fill_aa_ellipse(img, 64.0, 74.0, 48.0, 40.0, ink)
	_fill_aa_ellipse(img, 64.0, 74.0, 42.5, 34.5, body_dark)
	_fill_aa_ellipse(img, 62.0, 68.0, 38.0, 29.0, body_mid)
	_fill_aa_ellipse(img, 54.0, 56.0, 24.0, 14.0, body_hi)

	# 顶部萌系小花/贴纸点缀（呼应预览图史莱姆辨识度）
	_fill_aa_circle(img, 42.0, 44.0, 8.5, ink)
	_fill_aa_circle(img, 42.0, 44.0, 5.5, Color(0.95, 0.34, 0.54, 1.0))
	_fill_aa_circle(img, 42.0, 44.0, 2.2, Color(1.0, 0.90, 0.44, 1.0))

	# 体内游动的橙色摸鱼小鱼剪影
	_fill_aa_ellipse(img, 76.0, 84.0, 12.0, 6.5, fish)
	_fill_aa_ellipse(img, 74.0, 82.0, 7.0, 3.2, fish_hi)
	_draw_segment(img, Vector2(86.0, 84.0), Vector2(94.0, 78.0), 4.0, fish)
	_draw_segment(img, Vector2(86.0, 84.0), Vector2(94.0, 90.0), 4.0, fish)
	_fill_aa_circle(img, 69.0, 83.0, 1.8, ink)

	# 顶部玻璃高光点
	_fill_aa_ellipse(img, 48.0, 52.0, 9.0, 4.5, gloss)
	_fill_aa_circle(img, 37.0, 58.0, 3.2, gloss)

	# 搞怪瞌睡眯眼 + 小咧嘴 + 腮红
	_draw_segment(img, Vector2(44.0, 67.0), Vector2(56.0, 69.0), 4.5, ink)
	_draw_segment(img, Vector2(72.0, 69.0), Vector2(84.0, 67.0), 4.5, ink)
	_fill_aa_ellipse(img, 64.0, 76.0, 7.5, 4.0, Color(0.20, 0.08, 0.14, 1.0))
	_fill_aa_ellipse(img, 64.0, 77.5, 4.5, 2.0, Color(0.96, 0.36, 0.46, 1.0))
	_fill_aa_ellipse(img, 43.0, 74.0, 5.5, 3.2, cheek)
	_fill_aa_ellipse(img, 85.0, 74.0, 5.5, 3.2, cheek)

	return ImageTexture.create_from_image(img)

static func _build_keyboard_warrior_texture() -> ImageTexture:
	# 128×128 立体赛博键帽蜘蛛怪（粗黑描边 + RGB 发光键位 + 愤怒红眼）
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var ink: Color = Color(0.07, 0.08, 0.13, 1.0)
	var leg_col: Color = Color(0.24, 0.28, 0.38, 1.0)
	var leg_joint: Color = Color(0.96, 0.24, 0.44, 1.0)
	var chassis: Color = Color(0.18, 0.21, 0.30, 1.0)
	var cap_top: Color = Color(0.32, 0.38, 0.52, 1.0)
	var cap_hi: Color = Color(0.46, 0.54, 0.70, 1.0)
	var rgb_cyan: Color = Color(0.24, 0.96, 1.0, 1.0)
	var rgb_pink: Color = Color(1.0, 0.24, 0.52, 1.0)
	var eye_red: Color = Color(1.0, 0.22, 0.30, 1.0)

	# 4 条机械蜘蛛腿（先画粗黑底再画金属骨架）
	var legs: Array = [
		[Vector2(34.0, 74.0), Vector2(16.0, 62.0), Vector2(12.0, 96.0)],
		[Vector2(42.0, 86.0), Vector2(26.0, 96.0), Vector2(28.0, 114.0)],
		[Vector2(94.0, 74.0), Vector2(112.0, 62.0), Vector2(116.0, 96.0)],
		[Vector2(86.0, 86.0), Vector2(102.0, 96.0), Vector2(100.0, 114.0)],
	]
	for leg: Array in legs:
		var p0: Vector2 = leg[0]
		var p1: Vector2 = leg[1]
		var p2: Vector2 = leg[2]
		_draw_segment(img, p0, p1, 11.0, ink)
		_draw_segment(img, p1, p2, 10.0, ink)
		_draw_segment(img, p0, p1, 5.5, leg_col)
		_draw_segment(img, p1, p2, 5.0, leg_col)
		_fill_aa_circle(img, p1.x, p1.y, 4.5, leg_joint)

	# 立体机械键帽机身
	_fill_aa_round_rect(img, 24.0, 28.0, 80.0, 68.0, 16.0, ink)
	_fill_aa_round_rect(img, 29.0, 33.0, 70.0, 58.0, 12.0, chassis)
	# RGB 底灯带
	_fill_aa_round_rect(img, 32.0, 82.0, 32.0, 6.0, 3.0, rgb_cyan)
	_fill_aa_round_rect(img, 64.0, 82.0, 32.0, 6.0, 3.0, rgb_pink)
	# 键帽顶面斜面
	_fill_aa_round_rect(img, 34.0, 36.0, 60.0, 42.0, 10.0, cap_top)
	_fill_aa_round_rect(img, 38.0, 39.0, 52.0, 12.0, 6.0, cap_hi)

	# 顶部怒气符号 + 发光愤怒双目
	_draw_segment(img, Vector2(44.0, 55.0), Vector2(58.0, 62.0), 5.0, ink)
	_draw_segment(img, Vector2(84.0, 55.0), Vector2(70.0, 62.0), 5.0, ink)
	_fill_aa_ellipse(img, 51.0, 65.0, 7.5, 5.0, eye_red)
	_fill_aa_ellipse(img, 77.0, 65.0, 7.5, 5.0, eye_red)
	_fill_aa_circle(img, 50.0, 64.0, 2.2, Color(1.0, 0.94, 0.92, 1.0))
	_fill_aa_circle(img, 76.0, 64.0, 2.2, Color(1.0, 0.94, 0.92, 1.0))

	# 键帽侧角小霓虹灯点
	_fill_aa_round_rect(img, 44.0, 43.0, 12.0, 5.0, 2.0, rgb_cyan)
	_fill_aa_round_rect(img, 72.0, 43.0, 12.0, 5.0, 2.0, rgb_pink)

	return ImageTexture.create_from_image(img)

static func _fill_rect(img: Image, x: int, y: int, rw: int, rh: int, color: Color) -> void:
	var rect: Rect2i = Rect2i(x, y, rw, rh).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	img.fill_rect(rect, color)

static func _blend_pixel(img: Image, px: int, py: int, color: Color, cov: float) -> void:
	var a: float = color.a * clampf(cov, 0.0, 1.0)
	if a <= 0.002:
		return
	var src: Color = Color(color.r, color.g, color.b, a)
	if a >= 0.998:
		img.set_pixel(px, py, src)
	else:
		var dst: Color = img.get_pixel(px, py)
		img.set_pixel(px, py, dst.blend(src))

static func _fill_aa_circle(img: Image, cx: float, cy: float, r: float, color: Color) -> void:
	_fill_aa_ellipse(img, cx, cy, r, r, color)

static func _fill_aa_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var min_x: int = maxi(int(floorf(cx - rx - 1.5)), 0)
	var max_x: int = mini(int(ceilf(cx + rx + 1.5)), img.get_width() - 1)
	var min_y: int = maxi(int(floorf(cy - ry - 1.5)), 0)
	var max_y: int = mini(int(ceilf(cy + ry + 1.5)), img.get_height() - 1)
	var inv_rx: float = 1.0 / maxf(rx, 0.001)
	var inv_ry: float = 1.0 / maxf(ry, 0.001)
	var avg_r: float = maxf((rx + ry) * 0.5, 1.0)
	var feather: float = 1.25 / avg_r
	for py: int in range(min_y, max_y + 1):
		var ny: float = (float(py) + 0.5 - cy) * inv_ry
		for px: int in range(min_x, max_x + 1):
			var nx: float = (float(px) + 0.5 - cx) * inv_rx
			var d: float = sqrt(nx * nx + ny * ny)
			if d <= 1.0 + feather:
				var cov: float = clampf((1.0 + feather * 0.5 - d) / feather, 0.0, 1.0)
				_blend_pixel(img, px, py, color, cov)

static func _fill_aa_round_rect(img: Image, x: float, y: float, rw: float, rh: float, radius: float, color: Color) -> void:
	var r: float = minf(radius, minf(rw, rh) * 0.5)
	var cx: float = x + rw * 0.5
	var cy: float = y + rh * 0.5
	var hx: float = rw * 0.5 - r
	var hy: float = rh * 0.5 - r
	var min_x: int = maxi(int(floorf(x - 1.5)), 0)
	var max_x: int = mini(int(ceilf(x + rw + 1.5)), img.get_width() - 1)
	var min_y: int = maxi(int(floorf(y - 1.5)), 0)
	var max_y: int = mini(int(ceilf(y + rh + 1.5)), img.get_height() - 1)
	for py: int in range(min_y, max_y + 1):
		var qy: float = absf(float(py) + 0.5 - cy) - hy
		for px: int in range(min_x, max_x + 1):
			var qx: float = absf(float(px) + 0.5 - cx) - hx
			var outside: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length()
			var inside: float = minf(maxf(qx, qy), 0.0)
			var sdf: float = outside + inside - r
			if sdf <= 1.0:
				var cov: float = clampf(0.5 - sdf, 0.0, 1.0)
				_blend_pixel(img, px, py, color, cov)

static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	_fill_aa_ellipse(img, cx, cy, rx, ry, color)

static func _draw_segment(img: Image, a: Vector2, b: Vector2, thickness: float, color: Color) -> void:
	var half_t: float = maxf(thickness * 0.5, 0.5)
	var min_x: int = maxi(int(floorf(minf(a.x, b.x) - half_t - 1.5)), 0)
	var max_x: int = mini(int(ceilf(maxf(a.x, b.x) + half_t + 1.5)), img.get_width() - 1)
	var min_y: int = maxi(int(floorf(minf(a.y, b.y) - half_t - 1.5)), 0)
	var max_y: int = mini(int(ceilf(maxf(a.y, b.y) + half_t + 1.5)), img.get_height() - 1)
	for py: int in range(min_y, max_y + 1):
		for px: int in range(min_x, max_x + 1):
			var p: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5)
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
			var dist: float = p.distance_to(closest)
			if dist <= half_t + 1.0:
				var cov: float = clampf(half_t + 0.5 - dist, 0.0, 1.0)
				_blend_pixel(img, px, py, color, cov)

static func _fill_bg_gradient(img: Image, top_col: Color, bottom_col: Color, glow_col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var center: Vector2 = Vector2(float(w) * 0.5, float(h) * 0.52)
	var max_r: float = float(w) * 0.56
	for y: int in range(h):
		var ty: float = float(y) / maxf(float(h - 1), 1.0)
		var base_col: Color = top_col.lerp(bottom_col, ty)
		for x: int in range(w):
			var d: float = Vector2(float(x), float(y)).distance_to(center) / max_r
			var radial: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8) * glow_col.a
			var stripe: float = 0.04 if ((x / 10 + y / 10) % 2) == 0 else 0.0
			var c: Color = Color(
				clampf(base_col.r + glow_col.r * radial + stripe, 0.0, 1.0),
				clampf(base_col.g + glow_col.g * radial + stripe, 0.0, 1.0),
				clampf(base_col.b + glow_col.b * radial + stripe, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)

static func _build_player_portrait() -> ImageTexture:
	# 128×128 与场内 Q 版小电视主角完全统一的头像
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	_fill_bg_gradient(img, Color(0.14, 0.13, 0.24), Color(0.07, 0.07, 0.13), Color(0.32, 0.84, 1.0, 0.36))
	var ink: Color = Color(0.08, 0.09, 0.14, 1.0)
	var shell_hi: Color = Color(0.98, 0.99, 1.0, 1.0)
	var screen_bg: Color = Color(0.96, 0.98, 1.0, 1.0)
	var cyan: Color = Color(0.24, 0.92, 1.0, 1.0)
	var tie: Color = Color(0.96, 0.22, 0.36, 1.0)
	var blush: Color = Color(1.0, 0.54, 0.68, 0.65)

	# 小天线
	_draw_segment(img, Vector2(50.0, 32.0), Vector2(36.0, 14.0), 6.0, ink)
	_draw_segment(img, Vector2(78.0, 32.0), Vector2(92.0, 14.0), 6.0, ink)
	_fill_aa_circle(img, 36.0, 14.0, 5.5, ink)
	_fill_aa_circle(img, 36.0, 14.0, 3.2, cyan)
	_fill_aa_circle(img, 92.0, 14.0, 5.5, ink)
	_fill_aa_circle(img, 92.0, 14.0, 3.2, tie)

	# 领口与绯红领带
	_fill_aa_round_rect(img, 30.0, 96.0, 68.0, 34.0, 16.0, Color(0.18, 0.22, 0.34, 1.0))
	_fill_aa_round_rect(img, 54.0, 98.0, 20.0, 30.0, 6.0, shell_hi)
	_fill_aa_round_rect(img, 60.0, 100.0, 8.0, 28.0, 3.0, tie)

	# Q 版大头电视框
	_fill_aa_round_rect(img, 14.0, 28.0, 100.0, 74.0, 20.0, ink)
	_fill_aa_round_rect(img, 20.0, 34.0, 88.0, 62.0, 15.0, shell_hi)
	_fill_aa_round_rect(img, 26.0, 40.0, 76.0, 50.0, 10.0, Color(0.24, 0.28, 0.38, 1.0))
	_fill_aa_round_rect(img, 29.0, 43.0, 70.0, 44.0, 8.0, screen_bg)

	# ^ω^ 萌系表情
	_draw_segment(img, Vector2(39.0, 64.0), Vector2(47.0, 56.0), 4.2, ink)
	_draw_segment(img, Vector2(47.0, 56.0), Vector2(55.0, 64.0), 4.2, ink)
	_draw_segment(img, Vector2(73.0, 64.0), Vector2(81.0, 56.0), 4.2, ink)
	_draw_segment(img, Vector2(81.0, 56.0), Vector2(89.0, 64.0), 4.2, ink)
	_draw_segment(img, Vector2(56.0, 71.0), Vector2(60.0, 76.0), 3.4, ink)
	_draw_segment(img, Vector2(60.0, 76.0), Vector2(64.0, 71.0), 3.4, ink)
	_draw_segment(img, Vector2(64.0, 71.0), Vector2(68.0, 76.0), 3.4, ink)
	_draw_segment(img, Vector2(68.0, 76.0), Vector2(72.0, 71.0), 3.4, ink)
	_fill_aa_ellipse(img, 42.0, 72.0, 7.0, 4.0, blush)
	_fill_aa_ellipse(img, 86.0, 72.0, 7.0, 4.0, blush)
	return ImageTexture.create_from_image(img)

static func _build_card_art(card_id: StringName, rarity: int) -> ImageTexture:
	var w: int = 240
	var h: int = 136
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)

	var top_col: Color = Color(0.16, 0.19, 0.24)
	var bot_col: Color = Color(0.09, 0.11, 0.15)
	var glow_col: Color = Color(0.42, 0.56, 0.68, 0.45)
	match rarity:
		1:
			top_col = Color(0.06, 0.26, 0.39)
			bot_col = Color(0.04, 0.12, 0.22)
			glow_col = Color(0.18, 0.84, 1.0, 0.55)
		2:
			top_col = Color(0.26, 0.11, 0.40)
			bot_col = Color(0.11, 0.05, 0.20)
			glow_col = Color(0.84, 0.32, 1.0, 0.58)
		3:
			top_col = Color(0.40, 0.22, 0.05)
			bot_col = Color(0.18, 0.08, 0.03)
			glow_col = Color(1.0, 0.80, 0.22, 0.62)

	_fill_bg_gradient(img, top_col, bot_col, glow_col)

	match card_id:
		&"W01":
			# 高燃青红新月太刀斩
			_fill_ellipse(img, 122.0, 74.0, 78.0, 46.0, Color(0.95, 0.18, 0.38, 0.55))
			_fill_ellipse(img, 114.0, 82.0, 70.0, 40.0, bot_col)
			_draw_segment(img, Vector2(40.0, 108.0), Vector2(204.0, 26.0), 14.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(78.0, 89.0), Vector2(202.0, 27.0), 8.5, Color(0.32, 0.96, 1.0))
			_draw_segment(img, Vector2(88.0, 82.0), Vector2(202.0, 25.0), 3.6, Color(0.94, 1.0, 1.0))
			_draw_segment(img, Vector2(42.0, 107.0), Vector2(78.0, 89.0), 9.0, Color(0.92, 0.20, 0.36))
			_draw_segment(img, Vector2(71.0, 77.0), Vector2(86.0, 101.0), 6.0, Color(1.0, 0.84, 0.28))
		&"W02":
			# RGB 弹幕键帽狂潮
			var caps: Array[Vector2] = [
				Vector2(42.0, 34.0), Vector2(96.0, 26.0), Vector2(154.0, 38.0),
				Vector2(66.0, 76.0), Vector2(128.0, 68.0), Vector2(186.0, 72.0),
			]
			var cols: Array[Color] = [
				Color(0.28, 0.95, 1.0), Color(0.36, 0.98, 0.62), Color(1.0, 0.84, 0.26),
				Color(0.68, 0.52, 1.0), Color(0.28, 0.95, 1.0), Color(1.0, 0.84, 0.26),
			]
			for i: int in range(caps.size()):
				var p: Vector2 = caps[i]
				_draw_segment(img, p - Vector2(36.0, -8.0), p, 6.0, Color(cols[i].r, cols[i].g, cols[i].b, 0.40))
				_fill_rect(img, int(p.x) - 18, int(p.y) - 15, 36, 30, OUTLINE_COLOR)
				_fill_rect(img, int(p.x) - 15, int(p.y) - 12, 30, 24, cols[i])
				_fill_rect(img, int(p.x) - 10, int(p.y) - 8, 20, 14, Color(0.92, 0.98, 1.0))
		&"W02_EVO":
			# 全键无冲·赛博青轴加特林：青品双色多管转轮 + 键帽弹幕暴雨
			_fill_ellipse(img, 122.0, 68.0, 82.0, 46.0, Color(0.24, 0.94, 1.0, 0.30))
			_fill_ellipse(img, 152.0, 64.0, 56.0, 40.0, Color(0.98, 0.28, 0.84, 0.32))
			_fill_rect(img, 34, 48, 76, 36, OUTLINE_COLOR)
			_fill_rect(img, 38, 52, 68, 28, Color(0.20, 0.24, 0.38))
			_fill_rect(img, 46, 60, 52, 10, Color(0.24, 0.96, 1.0))
			for by: int in [52, 64, 76]:
				_fill_rect(img, 108, by - 3, 66, 7, OUTLINE_COLOR)
				_fill_rect(img, 110, by - 1, 62, 3, Color(0.28, 0.96, 1.0) if by != 64 else Color(1.0, 0.32, 0.84))
			_fill_rect(img, 130, 47, 10, 36, Color(1.0, 0.84, 0.24))
			_fill_rect(img, 158, 47, 10, 36, Color(1.0, 0.84, 0.24))
			for kp: Vector2 in [Vector2(194.0, 36.0), Vector2(212.0, 66.0), Vector2(194.0, 96.0)]:
				_fill_rect(img, int(kp.x) - 13, int(kp.y) - 11, 26, 22, OUTLINE_COLOR)
				_fill_rect(img, int(kp.x) - 10, int(kp.y) - 8, 20, 16, Color(0.28, 0.96, 1.0) if kp.y < 60.0 else Color(1.0, 0.34, 0.84))
				_fill_rect(img, int(kp.x) - 6, int(kp.y) - 5, 12, 9, Color(0.94, 0.99, 1.0))
		&"S24_DAYUN_TRUCK":
			# 次元裂隙高速大运卡车 + 霓虹车灯光束
			_fill_ellipse(img, 42.0, 72.0, 28.0, 56.0, Color(0.26, 0.92, 1.0, 0.48))
			_draw_segment(img, Vector2(182.0, 82.0), Vector2(236.0, 62.0), 18.0, Color(0.42, 0.98, 1.0, 0.45))
			_draw_segment(img, Vector2(182.0, 86.0), Vector2(236.0, 102.0), 18.0, Color(1.0, 0.92, 0.42, 0.40))
			_fill_rect(img, 44, 34, 96, 62, OUTLINE_COLOR)
			_fill_rect(img, 49, 39, 86, 52, Color(0.22, 0.78, 0.96))
			_fill_rect(img, 55, 48, 74, 14, Color(0.92, 0.98, 1.0))
			_fill_rect(img, 55, 70, 74, 10, Color(1.0, 0.82, 0.22))
			_fill_rect(img, 138, 48, 52, 48, OUTLINE_COLOR)
			_fill_rect(img, 142, 53, 43, 38, Color(0.94, 0.96, 1.0))
			_fill_rect(img, 158, 57, 23, 18, Color(0.14, 0.86, 1.0))
			_fill_rect(img, 178, 79, 8, 8, Color(1.0, 0.95, 0.45))
			for wx: float in [74.0, 118.0, 164.0]:
				_fill_ellipse(img, wx, 98.0, 13.0, 13.0, OUTLINE_COLOR)
				_fill_ellipse(img, wx, 98.0, 6.0, 6.0, Color(0.36, 0.96, 1.0))
		&"S25_READ_NO_REPLY":
			# 已读不回·夺命连环钉：高亮未读红气泡 + 连锁电线
			_draw_segment(img, Vector2(46.0, 96.0), Vector2(120.0, 66.0), 6.0, Color(1.0, 0.26, 0.40))
			_draw_segment(img, Vector2(120.0, 66.0), Vector2(196.0, 40.0), 6.0, Color(1.0, 0.26, 0.40))
			for bp: Vector2 in [Vector2(56.0, 92.0), Vector2(120.0, 66.0), Vector2(186.0, 42.0)]:
				_fill_rect(img, int(bp.x) - 24, int(bp.y) - 16, 48, 32, OUTLINE_COLOR)
				_fill_rect(img, int(bp.x) - 20, int(bp.y) - 12, 40, 24, Color(0.20, 0.62, 1.0))
				_fill_ellipse(img, bp.x + 18.0, bp.y - 12.0, 9.0, 9.0, Color(1.0, 0.22, 0.30))
		&"S01":
			# 紧急加班咖啡：暖金发光能量热杯 + 提神闪电蒸汽
			_fill_ellipse(img, 120.0, 76.0, 64.0, 50.0, Color(1.0, 0.74, 0.18, 0.46))
			_draw_segment(img, Vector2(96.0, 38.0), Vector2(106.0, 18.0), 5.0, Color(1.0, 0.92, 0.56))
			_draw_segment(img, Vector2(120.0, 34.0), Vector2(126.0, 12.0), 5.0, Color(1.0, 0.96, 0.74))
			_draw_segment(img, Vector2(142.0, 38.0), Vector2(150.0, 20.0), 5.0, Color(1.0, 0.88, 0.44))
			_fill_ellipse(img, 158.0, 78.0, 18.0, 18.0, OUTLINE_COLOR)
			_fill_ellipse(img, 158.0, 78.0, 11.0, 11.0, Color(1.0, 0.78, 0.24))
			_fill_ellipse(img, 158.0, 78.0, 6.0, 6.0, bot_col)
			_fill_rect(img, 78, 44, 78, 68, OUTLINE_COLOR)
			_fill_rect(img, 84, 50, 66, 56, Color(0.95, 0.92, 0.86))
			_fill_rect(img, 84, 62, 66, 26, Color(0.98, 0.70, 0.16))
			_fill_rect(img, 74, 38, 86, 12, OUTLINE_COLOR)
			_fill_rect(img, 78, 41, 78, 6, Color(1.0, 0.86, 0.34))
			_draw_segment(img, Vector2(122.0, 56.0), Vector2(109.0, 76.0), 5.0, Color.WHITE)
			_draw_segment(img, Vector2(109.0, 76.0), Vector2(127.0, 76.0), 5.0, Color.WHITE)
			_draw_segment(img, Vector2(127.0, 76.0), Vector2(114.0, 96.0), 5.0, Color.WHITE)
		&"S02":
			# 领域展开·静音结界：青紫同心结界法阵 + 斜杠静音扬声器
			_fill_ellipse(img, 120.0, 68.0, 58.0, 58.0, Color(0.58, 0.28, 0.98, 0.46))
			_fill_ellipse(img, 120.0, 68.0, 48.0, 48.0, Color(0.18, 0.86, 1.0, 0.55))
			_fill_ellipse(img, 120.0, 68.0, 40.0, 40.0, bot_col)
			_fill_rect(img, 90, 56, 16, 24, Color(0.94, 0.98, 1.0))
			_draw_segment(img, Vector2(106.0, 58.0), Vector2(128.0, 42.0), 10.0, Color(0.34, 0.96, 1.0))
			_draw_segment(img, Vector2(106.0, 78.0), Vector2(128.0, 94.0), 10.0, Color(0.34, 0.96, 1.0))
			_fill_rect(img, 122, 42, 10, 52, Color(0.34, 0.96, 1.0))
			_draw_segment(img, Vector2(142.0, 56.0), Vector2(160.0, 80.0), 6.0, Color(0.86, 0.48, 1.0))
			_draw_segment(img, Vector2(160.0, 56.0), Vector2(142.0, 80.0), 6.0, Color(0.86, 0.48, 1.0))
			_draw_segment(img, Vector2(78.0, 108.0), Vector2(162.0, 28.0), 6.0, Color(0.96, 0.99, 1.0))
		&"S05_SUPER_PIE":
			# 画个超级大饼：发光黄金四色饼图 + 嘲讽爆发光环
			_fill_ellipse(img, 120.0, 68.0, 64.0, 58.0, Color(1.0, 0.82, 0.22, 0.34))
			_fill_ellipse(img, 120.0, 68.0, 46.0, 46.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 68.0, 40.0, 40.0, Color(1.0, 0.84, 0.22))
			_fill_rect(img, 120, 28, 40, 40, Color(1.0, 0.32, 0.58))
			_fill_rect(img, 80, 68, 40, 40, Color(0.28, 0.94, 1.0))
			_fill_ellipse(img, 120.0, 68.0, 40.0, 40.0, Color(1.0, 0.84, 0.22, 0.18))
			_draw_segment(img, Vector2(120.0, 26.0), Vector2(120.0, 110.0), 5.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(78.0, 68.0), Vector2(162.0, 68.0), 5.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 68.0, 11.0, 11.0, Color(1.0, 0.98, 0.88))
		&"S06_MEETING_PULL":
			# 拉群开会·全员对齐：猩红牵引射线向中央会议核心汇聚
			_fill_ellipse(img, 120.0, 68.0, 62.0, 54.0, Color(1.0, 0.24, 0.48, 0.28))
			for sp: Vector2 in [
				Vector2(42.0, 28.0), Vector2(198.0, 28.0),
				Vector2(36.0, 96.0), Vector2(204.0, 96.0),
				Vector2(120.0, 16.0), Vector2(120.0, 120.0),
			]:
				_draw_segment(img, sp, Vector2(120.0, 68.0), 6.0, OUTLINE_COLOR)
				_draw_segment(img, sp, Vector2(120.0, 68.0), 3.4, Color(1.0, 0.28, 0.52))
				_fill_ellipse(img, sp.x, sp.y, 9.0, 9.0, Color(0.30, 0.96, 1.0))
			_fill_ellipse(img, 120.0, 68.0, 24.0, 24.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 68.0, 18.0, 18.0, Color(1.0, 0.86, 0.24))
			_fill_ellipse(img, 120.0, 68.0, 8.0, 8.0, Color(1.0, 0.24, 0.48))
		&"S10_DRAGON_DANMAKU_CARP":
			# 赛博锦鲤龙魂·游龙斩：S 形盘旋炽金红霓虹游龙 + 电光龙须
			var d_pts: Array[Vector2] = [
				Vector2(44.0, 102.0), Vector2(68.0, 84.0), Vector2(96.0, 96.0),
				Vector2(126.0, 74.0), Vector2(150.0, 46.0), Vector2(180.0, 56.0),
			]
			for di: int in range(d_pts.size()):
				var dp: Vector2 = d_pts[di]
				var dr: float = 10.0 + float(di) * 2.4
				_fill_ellipse(img, dp.x, dp.y, dr + 4.0, dr + 4.0, OUTLINE_COLOR)
				var dc: Color = Color(1.0, 0.78, 0.18) if di % 2 == 0 else Color(0.98, 0.32, 0.24)
				_fill_ellipse(img, dp.x, dp.y, dr, dr, dc)
				_fill_ellipse(img, dp.x + 2.0, dp.y - 2.0, dr * 0.42, dr * 0.42, Color(1.0, 0.96, 0.74))
			# 龙角 + 电青龙须 + 炽亮龙睛
			var hp: Vector2 = d_pts[d_pts.size() - 1]
			_draw_segment(img, hp + Vector2(-8.0, -14.0), hp + Vector2(-24.0, -32.0), 4.5, Color(1.0, 0.96, 0.72))
			_draw_segment(img, hp + Vector2(6.0, -14.0), hp + Vector2(18.0, -32.0), 4.5, Color(1.0, 0.96, 0.72))
			_draw_segment(img, hp + Vector2(14.0, 6.0), hp + Vector2(46.0, 26.0), 3.2, Color(0.32, 0.98, 1.0))
			_draw_segment(img, hp + Vector2(12.0, -4.0), hp + Vector2(44.0, -14.0), 3.2, Color(0.32, 0.98, 1.0))
			_fill_ellipse(img, hp.x + 8.0, hp.y - 4.0, 5.5, 5.5, OUTLINE_COLOR)
			_fill_ellipse(img, hp.x + 8.0, hp.y - 4.0, 3.2, 3.2, Color(0.92, 1.0, 1.0))
		&"R07":
			# 热血飘扬红围巾
			_draw_segment(img, Vector2(34.0, 96.0), Vector2(114.0, 60.0), 26.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(114.0, 60.0), Vector2(204.0, 36.0), 22.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(38.0, 94.0), Vector2(114.0, 60.0), 20.0, Color(0.94, 0.16, 0.30))
			_draw_segment(img, Vector2(114.0, 60.0), Vector2(200.0, 38.0), 16.0, Color(1.0, 0.26, 0.38))
			_draw_segment(img, Vector2(112.0, 66.0), Vector2(186.0, 88.0), 18.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(114.0, 66.0), Vector2(182.0, 86.0), 12.0, Color(0.84, 0.12, 0.26))
			_fill_ellipse(img, 114.0, 58.0, 26.0, 20.0, OUTLINE_COLOR)
			_fill_ellipse(img, 114.0, 58.0, 21.0, 15.0, Color(1.0, 0.28, 0.40))
			_fill_rect(img, 98, 52, 32, 4, Color(1.0, 0.82, 0.34))
		&"R08":
			# 电子榨菜磁盒 + 被吸附的翠绿经验粒
			_fill_rect(img, 80, 28, 80, 82, OUTLINE_COLOR)
			_fill_rect(img, 86, 34, 68, 70, Color(0.18, 0.72, 0.56))
			_fill_rect(img, 86, 34, 68, 16, Color(0.98, 0.78, 0.24))
			_fill_rect(img, 98, 58, 44, 34, Color(0.95, 0.98, 0.96))
			_fill_ellipse(img, 120.0, 75.0, 12.0, 10.0, Color(0.22, 0.94, 0.56))
			for orb_p: Vector2 in [Vector2(44.0, 44.0), Vector2(54.0, 92.0), Vector2(194.0, 48.0), Vector2(184.0, 96.0)]:
				_draw_segment(img, orb_p, Vector2(120.0, 68.0), 2.5, Color(0.36, 1.0, 0.70, 0.55))
				_fill_ellipse(img, orb_p.x, orb_p.y, 9.0, 9.0, Color(0.24, 0.98, 0.58))
				_fill_ellipse(img, orb_p.x, orb_p.y, 4.0, 4.0, Color(0.94, 1.0, 0.96))
		&"R14":
			# 发光金翠护心能量胶囊 + 心电折线
			_fill_ellipse(img, 96.0, 68.0, 28.0, 28.0, OUTLINE_COLOR)
			_fill_ellipse(img, 144.0, 68.0, 28.0, 28.0, OUTLINE_COLOR)
			_fill_rect(img, 96, 40, 48, 56, OUTLINE_COLOR)
			_fill_ellipse(img, 96.0, 68.0, 23.0, 23.0, Color(1.0, 0.78, 0.22))
			_fill_rect(img, 96, 45, 24, 46, Color(1.0, 0.78, 0.22))
			_fill_ellipse(img, 144.0, 68.0, 23.0, 23.0, Color(0.28, 0.96, 0.58))
			_fill_rect(img, 120, 45, 24, 46, Color(0.28, 0.96, 0.58))
			_draw_segment(img, Vector2(52.0, 68.0), Vector2(96.0, 68.0), 4.0, Color.WHITE)
			_draw_segment(img, Vector2(96.0, 68.0), Vector2(110.0, 44.0), 4.0, Color.WHITE)
			_draw_segment(img, Vector2(110.0, 44.0), Vector2(126.0, 92.0), 4.0, Color.WHITE)
			_draw_segment(img, Vector2(126.0, 92.0), Vector2(140.0, 68.0), 4.0, Color.WHITE)
			_draw_segment(img, Vector2(140.0, 68.0), Vector2(188.0, 68.0), 4.0, Color.WHITE)
		&"boost_charge":
			# 霓虹充能电池 + 金色闪电
			_fill_ellipse(img, 120.0, 68.0, 52.0, 52.0, Color(1.0, 0.45, 0.10, 0.58))
			_fill_rect(img, 94, 24, 52, 88, OUTLINE_COLOR)
			_fill_rect(img, 108, 16, 24, 10, OUTLINE_COLOR)
			_fill_rect(img, 111, 18, 18, 6, Color(0.95, 0.96, 0.98))
			_fill_rect(img, 99, 29, 42, 28, Color(1.0, 0.80, 0.20))
			_fill_rect(img, 99, 57, 42, 50, Color(0.16, 0.18, 0.24))
			_draw_segment(img, Vector2(126.0, 44.0), Vector2(110.0, 70.0), 6.0, Color(1.0, 0.92, 0.36))
			_draw_segment(img, Vector2(110.0, 70.0), Vector2(130.0, 70.0), 6.0, Color(1.0, 0.92, 0.36))
			_draw_segment(img, Vector2(130.0, 70.0), Vector2(114.0, 96.0), 6.0, Color(1.0, 0.92, 0.36))
		&"boost_magnet":
			# 霓虹 U 型强磁铁
			_fill_ellipse(img, 120.0, 72.0, 44.0, 42.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 72.0, 38.0, 36.0, Color(0.24, 0.78, 1.0))
			_fill_ellipse(img, 120.0, 72.0, 20.0, 20.0, bot_col)
			_fill_rect(img, 76, 28, 24, 44, Color(0.24, 0.78, 1.0))
			_fill_rect(img, 140, 28, 24, 44, Color(0.24, 0.78, 1.0))
			_fill_rect(img, 76, 26, 24, 14, Color(0.94, 0.98, 1.0))
			_fill_rect(img, 140, 26, 24, 14, Color(0.32, 1.0, 0.62))
		&"boost_overclock":
			# 高风险红青超频仪表盘
			_fill_ellipse(img, 120.0, 82.0, 58.0, 52.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 82.0, 51.0, 45.0, Color(0.14, 0.16, 0.22))
			_fill_rect(img, 58, 86, 124, 50, bot_col)
			_draw_segment(img, Vector2(82.0, 80.0), Vector2(96.0, 50.0), 7.0, Color(0.30, 0.98, 0.56))
			_draw_segment(img, Vector2(96.0, 50.0), Vector2(144.0, 50.0), 7.0, Color(1.0, 0.84, 0.26))
			_draw_segment(img, Vector2(144.0, 50.0), Vector2(158.0, 80.0), 7.0, Color(1.0, 0.26, 0.34))
			_draw_segment(img, Vector2(120.0, 84.0), Vector2(156.0, 48.0), 6.0, Color(1.0, 0.34, 0.42))
			_fill_ellipse(img, 120.0, 84.0, 9.0, 9.0, Color.WHITE)
		_:
			# 通用算力增压上升能量箭头
			_fill_rect(img, 64, 78, 22, 34, Color(0.30, 0.82, 0.98))
			_fill_rect(img, 98, 58, 22, 54, Color(0.30, 0.96, 0.64))
			_fill_rect(img, 132, 38, 22, 74, Color(1.0, 0.84, 0.28))
			_draw_segment(img, Vector2(54.0, 74.0), Vector2(174.0, 26.0), 7.0, Color.WHITE)
			_draw_segment(img, Vector2(150.0, 24.0), Vector2(176.0, 26.0), 6.0, Color.WHITE)
			_draw_segment(img, Vector2(168.0, 48.0), Vector2(176.0, 26.0), 6.0, Color.WHITE)

	return ImageTexture.create_from_image(img)

## 查询全仓高频战斗透明抠图与角色/怪物/建筑纹理是否已完成初始化预热。
static func is_common_textures_prewarmed() -> bool:
	return _common_textures_prewarmed

## 返回已预热缓存的指定特效纹理（未预热时按需加载并缓存）。
static func get_prewarmed_vfx_texture(res_path: String) -> Texture2D:
	if _prewarmed_vfx_textures.has(res_path):
		return _prewarmed_vfx_textures[res_path] as Texture2D
	var tex: Texture2D = _load_texture_any(res_path)
	if tex != null:
		_prewarmed_vfx_textures[res_path] = tex
	return tex

## 在竞技场初始化阶段一次性预热常用透明抠图纹理、角色多态立绘、怪物/Boss 精灵与 8 大特色建筑立绘，消除首次触发同步 PNG 解码尖峰。
static func prewarm_common_textures() -> int:
	if _common_textures_prewarmed:
		return _prewarmed_vfx_textures.size()
	_common_textures_prewarmed = true
	var loaded_count: int = 0

	# 1. 预热 4 名角色的四态高清立绘（待机 / 奔跑 / 冲刺 / 奥义）与头像
	for cid: int in [
		RunConfig.CharacterId.LIN_JIABAN,
		RunConfig.CharacterId.JUAN_AQIANG,
		RunConfig.CharacterId.CYBER_MONK,
		RunConfig.CharacterId.JU_FUFU,
	]:
		for facing: int in range(3):
			if get_character_sprite(cid, facing) != null:
				loaded_count += 1
		if get_character_dash_texture(cid) != null:
			loaded_count += 1
		if get_character_ult_texture(cid) != null:
			loaded_count += 1
		if get_character_portrait(cid) != null:
			loaded_count += 1

	# 2. 预热基础敌人、精英与终局 Boss 双形态精灵（含奶龙、月半猫与圆头耄耋 512×512 PNG）
	if get_slime_texture() != null:
		loaded_count += 1
	if get_keyboard_warrior_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_turret_enemy_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_popup_bomber_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_elite_kpi_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_elite_penguin_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_ppt_spinner_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_laser_drone_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_vortex_leech_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_ddl_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_ai_core_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_ai_core_attack_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_nailong_idle_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_nailong_attack_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_nian_texture() != null:
		loaded_count += 1
	if PlaceholderArtEnemiesExt.get_boss_nian_attack_texture() != null:
		loaded_count += 1

	# 3. 预热三张地图 8 座高清立绘建筑/战略锚点 PNG
	for pk: StageInteractiveProp.PropKind in [
		StageInteractiveProp.PropKind.FIRECRACKER_SHRINE,
		StageInteractiveProp.PropKind.FORTUNE_PAGODA,
		StageInteractiveProp.PropKind.DUMPLING_STALL,
		StageInteractiveProp.PropKind.LION_DRUM_STAGE,
		StageInteractiveProp.PropKind.DRAGON_PARADE_ANCHOR,
		StageInteractiveProp.PropKind.WISH_LANTERN_ANCHOR,
		StageInteractiveProp.PropKind.PUNCH_CLOCK_ANCHOR,
		StageInteractiveProp.PropKind.OVERCLOCK_TOWER_ANCHOR,
	]:
		if StageInteractiveProp.get_prop_texture(pk) != null:
			loaded_count += 1

	# 4. 预热全部常用透明抠图与事件特效纹理
	for p: String in PREWARM_VFX_ART_PATHS:
		var tex: Texture2D = _load_texture_any(p)
		if tex != null:
			_prewarmed_vfx_textures[p] = tex
			loaded_count += 1

	# 5. 预热选卡/触发时展示的梗图特效贴图与武器/核心技能卡面（消除首次 4 选 1 与绝技触发同步 PNG 解码尖峰）
	loaded_count += MemeShowcaseVFX.prewarm_all_showcase_textures()
	for w_id: StringName in [&"W01", &"W02", &"W01_EVO", &"W02_EVO", &"S24_DAYUN_TRUCK", &"S25_READ_NO_REPLY"]:
		if find_drop_in_card_texture(w_id) != null:
			loaded_count += 1

	return loaded_count

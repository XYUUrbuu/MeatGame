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
## 唯一统一的武器/技能/遗物/强化卡梗图投放目录。
const CARDS_DROP_IN_DIR: String = "res://assets/art/cards/"
## 独立小图标优先查找目录（未投放时自动复用 CARDS_DROP_IN_DIR 中的梗图）。
const DEDICATED_ICON_DIR: String = "res://assets/art/"
## 支持零代码热加载的图片后缀（按优先级排序）。
const SUPPORTED_IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
## 从梗图裁切复用到 HUD 图标时的统一输出边长（px）。
const REUSED_ICON_SIZE_PX: int = 64

static var _player_cache: Dictionary = {}
static var _weapon_cache: Dictionary = {}
static var _slime_tex: ImageTexture = null
static var _keyboard_tex: ImageTexture = null
static var _spark_tex: ImageTexture = null
static var _unit_white_tex: ImageTexture = null
static var _portrait_tex: ImageTexture = null
static var _card_art_cache: Dictionary = {}
static var _item_icon_cache: Dictionary = {}
static var _drop_in_tex_cache: Dictionary = {}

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

## 获取主角 4 向占位精灵（0=DOWN, 1=UP, 2=SIDE 朝右镜像用），带黑发、赛博护目与绯红领带。
static func get_player_texture(facing_index: int) -> ImageTexture:
	if _player_cache.has(facing_index):
		return _player_cache[facing_index] as ImageTexture
	var tex: ImageTexture = _build_player_texture(facing_index)
	_player_cache[facing_index] = tex
	return tex

## 获取武器占位贴图（&"W01" 太刀 / &"W02" 键帽冲锋枪 / &"W03" 物理木鱼 / &"W04" 大运遥控器）。
static func get_weapon_texture(weapon_id: StringName) -> ImageTexture:
	var key: StringName = weapon_id
	if key != &"W02" and key != &"W03" and key != &"W04":
		key = &"W01"
	if _weapon_cache.has(key):
		return _weapon_cache[key] as ImageTexture
	var tex: ImageTexture = null
	match key:
		&"W02":
			tex = _build_keycap_smg_texture()
		&"W03":
			tex = _build_muyu_held_texture()
		&"W04":
			tex = _build_truck_remote_texture()
		_:
			tex = _build_katana_texture()
	_weapon_cache[key] = tex
	return tex

## 获取摸鱼史莱姆占位贴图（荧光青蓝半透明感果冻 + 高光 + 内嵌橙色小鱼 + 瞌睡眼）。
static func get_slime_texture() -> ImageTexture:
	if _slime_tex != null:
		return _slime_tex
	_slime_tex = _build_slime_texture()
	return _slime_tex

## 获取暴走键盘侠占位贴图（机械蜘蛛脚 + 倾斜发光机械键帽底座 + 愤怒灯目）。
static func get_keyboard_warrior_texture() -> ImageTexture:
	if _keyboard_tex != null:
		return _keyboard_tex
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

## 获取左上角 HUD 方形主角头像（支持 res://assets/art/art_char_player_avatar.png 零代码替换）。
static func get_player_portrait() -> Texture2D:
	if _portrait_tex == null:
		_portrait_tex = _build_player_portrait()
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
			return res as Texture2D
	if FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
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
	var w: int = 64
	var h: int = 72
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var hair: Color = Color(0.11, 0.14, 0.22, 1.0)
	var hair_hi: Color = Color(0.24, 0.52, 0.72, 1.0)
	var skin: Color = Color(0.98, 0.87, 0.80, 1.0)
	var skin_sh: Color = Color(0.86, 0.70, 0.64, 1.0)
	var suit: Color = Color(0.18, 0.23, 0.34, 1.0)
	var suit_sh: Color = Color(0.12, 0.15, 0.24, 1.0)
	var shirt: Color = Color(0.92, 0.96, 1.0, 1.0)
	var tie: Color = Color(0.96, 0.21, 0.36, 1.0)
	var tie_hi: Color = Color(1.0, 0.48, 0.58, 1.0)
	var cyan: Color = Color(0.32, 0.96, 1.0, 1.0)
	var cyan_core: Color = Color(0.86, 1.0, 1.0, 1.0)
	var pack: Color = Color(0.22, 0.27, 0.38, 1.0)
	var boot: Color = Color(0.13, 0.16, 0.22, 1.0)

	# 腿部与战术靴
	if facing_index == 2:
		_fill_rect(img, 24, 52, 8, 12, suit_sh)
		_fill_rect(img, 33, 51, 9, 13, suit)
		_fill_rect(img, 23, 60, 9, 5, boot)
		_fill_rect(img, 33, 60, 11, 5, boot)
		_fill_rect(img, 39, 62, 4, 2, cyan)
	else:
		_fill_rect(img, 22, 52, 8, 12, suit_sh)
		_fill_rect(img, 34, 52, 8, 12, suit)
		_fill_rect(img, 21, 60, 9, 5, boot)
		_fill_rect(img, 34, 60, 9, 5, boot)
		_fill_rect(img, 23, 62, 5, 2, cyan)
		_fill_rect(img, 36, 62, 5, 2, cyan)

	# 躯干（敞开西装 + 战术马甲青色滚边 + 绯红领带）
	if facing_index == 0: # DOWN
		_fill_rect(img, 18, 35, 28, 19, suit)
		_fill_rect(img, 18, 46, 28, 8, suit_sh)
		_fill_rect(img, 16, 37, 5, 14, suit_sh)
		_fill_rect(img, 43, 37, 5, 14, suit)
		_fill_rect(img, 26, 35, 12, 17, shirt)
		_fill_rect(img, 25, 36, 2, 15, cyan)
		_fill_rect(img, 37, 36, 2, 15, cyan)
		_fill_rect(img, 30, 36, 4, 14, tie)
		_fill_rect(img, 29, 46, 6, 4, tie)
		_fill_rect(img, 31, 38, 2, 7, tie_hi)
		_fill_rect(img, 20, 49, 24, 3, Color(0.14, 0.18, 0.26, 1.0))
		_fill_rect(img, 29, 49, 6, 3, cyan_core)
	elif facing_index == 1: # UP
		_fill_rect(img, 17, 35, 30, 19, suit)
		_fill_rect(img, 17, 47, 30, 7, suit_sh)
		_fill_rect(img, 21, 37, 22, 13, pack)
		_fill_rect(img, 23, 39, 18, 3, suit_sh)
		_fill_rect(img, 29, 43, 6, 3, cyan)
		_fill_rect(img, 31, 44, 2, 1, cyan_core)
		_fill_rect(img, 18, 35, 28, 3, cyan)
	else: # SIDE (面向右侧)
		# 向后飘起的领带尾与西装衣摆，强化速度感
		_fill_rect(img, 13, 42, 9, 4, tie)
		_fill_rect(img, 10, 44, 5, 3, tie_hi)
		_fill_rect(img, 18, 36, 8, 14, pack)
		_fill_rect(img, 19, 41, 3, 5, cyan)
		_fill_rect(img, 23, 35, 18, 19, suit)
		_fill_rect(img, 23, 47, 18, 7, suit_sh)
		_fill_rect(img, 34, 36, 7, 15, shirt)
		_fill_rect(img, 33, 36, 2, 15, cyan)
		_fill_rect(img, 38, 37, 4, 13, tie)
		_fill_rect(img, 39, 39, 2, 7, tie_hi)

	# 头部圆润 2.5 头身轮廓
	_fill_ellipse(img, 32.0, 23.5, 14.0, 13.0, hair)
	# 呆毛与凌乱社畜发刺
	_fill_rect(img, 30, 6, 3, 6, hair)
	_fill_rect(img, 33, 5, 4, 3, hair)
	_fill_rect(img, 16, 21, 5, 7, hair)
	_fill_rect(img, 43, 21, 5, 7, hair)
	_fill_rect(img, 20, 11, 6, 4, hair)
	_fill_rect(img, 38, 11, 6, 4, hair)
	# 赛璐璐天使环发丝高光
	_fill_rect(img, 22, 14, 7, 2, hair_hi)
	_fill_rect(img, 34, 14, 7, 2, hair_hi)

	if facing_index == 0: # DOWN 脸部 + 发光赛博护目镜
		_fill_ellipse(img, 32.0, 26.5, 11.2, 9.2, skin)
		_fill_rect(img, 22, 18, 20, 4, skin_sh)
		# 刘海锯齿垂落
		_fill_rect(img, 20, 15, 24, 5, hair)
		_fill_rect(img, 23, 19, 4, 4, hair)
		_fill_rect(img, 30, 19, 4, 5, hair)
		_fill_rect(img, 37, 19, 4, 4, hair)
		# 青色发光战术护目镜
		_fill_rect(img, 21, 23, 22, 6, Color(0.08, 0.16, 0.24, 1.0))
		_fill_rect(img, 22, 24, 8, 4, cyan)
		_fill_rect(img, 34, 24, 8, 4, cyan)
		_fill_rect(img, 23, 24, 4, 2, cyan_core)
		_fill_rect(img, 35, 24, 4, 2, cyan_core)
	elif facing_index == 1: # UP 后脑勺层次阴影与发尾
		_fill_ellipse(img, 32.0, 25.5, 13.5, 11.2, hair)
		_fill_rect(img, 21, 15, 22, 3, hair_hi)
		_fill_rect(img, 21, 30, 5, 5, hair)
		_fill_rect(img, 29, 31, 6, 5, hair)
		_fill_rect(img, 38, 30, 5, 5, hair)
		_fill_rect(img, 28, 34, 8, 2, skin_sh)
	else: # SIDE 侧脸 + 朝右护目镜 + 飘动后发
		_fill_rect(img, 14, 18, 6, 9, hair)
		_fill_ellipse(img, 35.5, 26.5, 9.8, 9.0, skin)
		_fill_rect(img, 20, 15, 16, 17, hair)
		_fill_rect(img, 26, 15, 18, 5, hair)
		_fill_rect(img, 36, 19, 5, 4, hair)
		_fill_rect(img, 22, 14, 12, 2, hair_hi)
		_fill_rect(img, 31, 23, 14, 6, Color(0.08, 0.16, 0.24, 1.0))
		_fill_rect(img, 33, 24, 11, 4, cyan)
		_fill_rect(img, 37, 24, 6, 2, cyan_core)

	return ImageTexture.create_from_image(img)

static func _build_katana_texture() -> ImageTexture:
	var w: int = 58
	var h: int = 16
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_rect(img, 1, 4, 54, 8, OUTLINE_COLOR)
	# 绯红缠柄 + 金色刀镡
	_fill_rect(img, 3, 6, 11, 4, Color(0.88, 0.18, 0.34, 1.0))
	_fill_rect(img, 5, 6, 2, 4, Color(0.14, 0.16, 0.22, 1.0))
	_fill_rect(img, 9, 6, 2, 4, Color(0.14, 0.16, 0.22, 1.0))
	_fill_rect(img, 13, 2, 4, 12, OUTLINE_COLOR)
	_fill_rect(img, 14, 3, 2, 10, Color(1.0, 0.84, 0.28, 1.0))
	# 上刀背深钢色 + 下刀刃发光等离子青白边
	_fill_rect(img, 17, 5, 34, 3, Color(0.24, 0.30, 0.42, 1.0))
	_fill_rect(img, 17, 8, 36, 3, Color(0.36, 0.96, 1.0, 1.0))
	_fill_rect(img, 24, 9, 28, 1, Color(0.92, 1.0, 1.0, 1.0))
	_fill_rect(img, 51, 6, 5, 3, Color(0.82, 0.99, 1.0, 1.0))
	return ImageTexture.create_from_image(img)

static func _build_keycap_smg_texture() -> ImageTexture:
	var w: int = 46
	var h: int = 20
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_rect(img, 2, 4, 36, 11, OUTLINE_COLOR)
	_fill_rect(img, 7, 13, 8, 6, OUTLINE_COLOR)
	_fill_rect(img, 23, 13, 6, 6, OUTLINE_COLOR)
	_fill_rect(img, 4, 6, 32, 7, Color(0.24, 0.29, 0.40, 1.0))
	_fill_rect(img, 9, 14, 4, 4, Color(0.16, 0.20, 0.28, 1.0))
	_fill_rect(img, 24, 14, 4, 4, Color(0.32, 0.92, 1.0, 1.0))
	# 顶部机械 RGB 键帽排（便于 flip_v 辨识）
	_fill_rect(img, 7, 2, 5, 4, Color(1.0, 0.84, 0.26, 1.0))
	_fill_rect(img, 14, 2, 5, 4, Color(0.30, 0.96, 1.0, 1.0))
	_fill_rect(img, 21, 2, 5, 4, Color(0.45, 1.0, 0.68, 1.0))
	_fill_rect(img, 28, 2, 5, 4, Color(0.68, 0.56, 1.0, 1.0))
	# 枪口发光环
	_fill_rect(img, 38, 6, 6, 6, Color(0.38, 0.98, 1.0, 1.0))
	_fill_rect(img, 41, 7, 3, 4, Color(0.92, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)

static func _build_muyu_held_texture() -> ImageTexture:
	var w: int = 40
	var h: int = 24
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_ellipse(img, 24.0, 12.0, 13.0, 10.0, OUTLINE_COLOR)
	_fill_ellipse(img, 24.0, 12.0, 10.5, 7.8, Color(0.92, 0.72, 0.22, 1.0))
	_fill_rect(img, 20, 10, 15, 3, Color(0.14, 0.12, 0.10, 1.0))
	_fill_ellipse(img, 20.0, 11.5, 3.0, 3.0, Color(0.32, 0.98, 0.88, 1.0))
	_draw_segment(img, Vector2(3.0, 18.0), Vector2(18.0, 4.0), 4.0, OUTLINE_COLOR)
	_draw_segment(img, Vector2(4.0, 17.0), Vector2(17.0, 5.0), 2.2, Color(0.35, 0.96, 1.0, 1.0))
	return ImageTexture.create_from_image(img)

static func _build_truck_remote_texture() -> ImageTexture:
	var w: int = 38
	var h: int = 22
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_fill_rect(img, 4, 4, 24, 14, OUTLINE_COLOR)
	_fill_rect(img, 6, 6, 20, 10, Color(0.24, 0.30, 0.42, 1.0))
	_fill_rect(img, 28, 9, 8, 4, Color(0.34, 0.96, 1.0, 1.0))
	_fill_ellipse(img, 16.0, 11.0, 4.2, 4.2, Color(1.0, 0.80, 0.20, 1.0))
	return ImageTexture.create_from_image(img)

static func _build_slime_texture() -> ImageTexture:
	var w: int = 58
	var h: int = 50
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var body: Color = Color(0.19, 0.86, 0.84, 0.92)
	var body_sh: Color = Color(0.09, 0.54, 0.62, 0.96)
	var body_hi: Color = Color(0.68, 1.0, 0.98, 0.96)
	var fish: Color = Color(1.0, 0.58, 0.18, 0.95)
	var fish_hi: Color = Color(1.0, 0.82, 0.42, 0.95)
	var eye: Color = Color(0.08, 0.14, 0.22, 1.0)

	# 果冻半球主体与底部弹性压平边缘
	_fill_ellipse(img, 29.0, 29.0, 20.5, 15.0, body)
	_fill_ellipse(img, 29.0, 35.5, 21.5, 8.5, body_sh)
	_fill_ellipse(img, 29.0, 28.0, 18.5, 12.0, body)
	# 内嵌摸鱼小橙鱼剪影
	_fill_ellipse(img, 30.0, 31.0, 7.2, 4.2, fish)
	_fill_rect(img, 19, 28, 4, 6, fish)
	_fill_rect(img, 21, 29, 3, 4, fish_hi)
	_fill_rect(img, 27, 29, 5, 2, fish_hi)
	_fill_rect(img, 34, 30, 2, 2, eye)
	# 顶部赛璐璐水润高光
	_fill_ellipse(img, 22.0, 21.0, 5.2, 2.7, body_hi)
	_fill_rect(img, 29, 18, 3, 2, body_hi)
	# 朝右微偏的慵懒“摸鱼眼”
	_fill_rect(img, 28, 22, 6, 2, eye)
	_fill_rect(img, 38, 22, 6, 2, eye)
	_fill_rect(img, 34, 25, 4, 2, Color(0.09, 0.42, 0.50, 1.0))

	return ImageTexture.create_from_image(img)

static func _build_keyboard_warrior_texture() -> ImageTexture:
	var w: int = 64
	var h: int = 56
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var leg: Color = Color(0.22, 0.25, 0.34, 1.0)
	var leg_joint: Color = Color(1.0, 0.36, 0.24, 1.0)
	var deck: Color = Color(0.25, 0.29, 0.40, 1.0)
	var deck_sh: Color = Color(0.14, 0.17, 0.25, 1.0)
	var cap_light: Color = Color(0.84, 0.89, 0.96, 1.0)
	var cap_esc: Color = Color(1.0, 0.24, 0.34, 1.0)
	var cap_glow: Color = Color(1.0, 0.72, 0.22, 1.0)
	var visor: Color = Color(0.09, 0.11, 0.16, 1.0)

	# 4 条机械蜘蛛腿
	_fill_rect(img, 8, 34, 9, 4, leg)
	_fill_rect(img, 7, 37, 4, 12, leg)
	_fill_rect(img, 14, 34, 3, 3, leg_joint)
	_fill_rect(img, 16, 38, 7, 4, leg)
	_fill_rect(img, 16, 41, 4, 10, leg)

	_fill_rect(img, 47, 34, 9, 4, leg)
	_fill_rect(img, 53, 37, 4, 12, leg)
	_fill_rect(img, 47, 34, 3, 3, leg_joint)
	_fill_rect(img, 41, 38, 7, 4, leg)
	_fill_rect(img, 44, 41, 4, 10, leg)

	# 发光机械键盘主体外壳
	_fill_rect(img, 11, 14, 42, 26, deck_sh)
	_fill_rect(img, 11, 12, 42, 22, deck)
	# 两排立体发光键帽
	_fill_rect(img, 14, 15, 6, 5, cap_esc)
	_fill_rect(img, 22, 15, 6, 5, cap_light)
	_fill_rect(img, 30, 15, 6, 5, cap_glow)
	_fill_rect(img, 38, 15, 6, 5, cap_light)
	_fill_rect(img, 46, 15, 5, 5, cap_glow)

	_fill_rect(img, 14, 22, 8, 4, cap_glow)
	_fill_rect(img, 24, 22, 16, 4, cap_light)
	_fill_rect(img, 42, 22, 9, 4, cap_esc)

	# 前沿暴走电子愤怒眼槽
	_fill_rect(img, 15, 29, 34, 8, visor)
	_fill_rect(img, 20, 31, 7, 2, cap_esc)
	_fill_rect(img, 24, 33, 5, 2, cap_glow)
	_fill_rect(img, 37, 31, 7, 2, cap_esc)
	_fill_rect(img, 35, 33, 5, 2, cap_glow)

	return ImageTexture.create_from_image(img)

static func _fill_rect(img: Image, x: int, y: int, rw: int, rh: int, color: Color) -> void:
	var rect: Rect2i = Rect2i(x, y, rw, rh).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	img.fill_rect(rect, color)

static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var min_x: int = maxi(int(floorf(cx - rx)), 0)
	var max_x: int = mini(int(ceilf(cx + rx)), img.get_width() - 1)
	var min_y: int = maxi(int(floorf(cy - ry)), 0)
	var max_y: int = mini(int(ceilf(cy + ry)), img.get_height() - 1)
	for py: int in range(min_y, max_y + 1):
		var ny: float = (float(py) + 0.5 - cy) / maxf(ry, 0.001)
		var ny2: float = ny * ny
		if ny2 > 1.0:
			continue
		for px: int in range(min_x, max_x + 1):
			var nx: float = (float(px) + 0.5 - cx) / maxf(rx, 0.001)
			if nx * nx + ny2 <= 1.0:
				img.set_pixel(px, py, color)

static func _draw_segment(img: Image, a: Vector2, b: Vector2, thickness: float, color: Color) -> void:
	var half_t: float = maxf(thickness * 0.5, 0.5)
	var min_x: int = maxi(int(floorf(minf(a.x, b.x) - half_t)), 0)
	var max_x: int = mini(int(ceilf(maxf(a.x, b.x) + half_t)), img.get_width() - 1)
	var min_y: int = maxi(int(floorf(minf(a.y, b.y) - half_t)), 0)
	var max_y: int = mini(int(ceilf(maxf(a.y, b.y) + half_t)), img.get_height() - 1)
	var half_t_sq: float = half_t * half_t
	for py: int in range(min_y, max_y + 1):
		for px: int in range(min_x, max_x + 1):
			var p: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5)
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_squared_to(closest) <= half_t_sq:
				var dst: Color = img.get_pixel(px, py)
				img.set_pixel(px, py, dst.blend(color) if color.a < 0.999 else color)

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
	var w: int = 64
	var h: int = 64
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_fill_bg_gradient(img, Color(0.11, 0.16, 0.24), Color(0.06, 0.09, 0.14), Color(0.20, 0.78, 0.92, 0.40))
	var hair: Color = Color(0.10, 0.13, 0.21, 1.0)
	var hair_hi: Color = Color(0.28, 0.66, 0.88, 1.0)
	var skin: Color = Color(0.98, 0.87, 0.80, 1.0)
	var suit: Color = Color(0.18, 0.23, 0.34, 1.0)
	var shirt: Color = Color(0.93, 0.97, 1.0, 1.0)
	var tie: Color = Color(0.96, 0.22, 0.37, 1.0)
	var cyan: Color = Color(0.32, 0.96, 1.0, 1.0)

	# 领口与西装肩部
	_fill_ellipse(img, 32.0, 62.0, 26.0, 16.0, suit)
	_fill_rect(img, 24, 48, 16, 16, shirt)
	_fill_rect(img, 29, 49, 6, 15, tie)
	_fill_rect(img, 22, 48, 3, 16, cyan)
	_fill_rect(img, 39, 48, 3, 16, cyan)

	# 头像脸部与社畜黑发呆毛
	_fill_ellipse(img, 32.0, 30.0, 21.0, 19.5, OUTLINE_COLOR)
	_fill_ellipse(img, 32.0, 30.0, 19.0, 17.5, hair)
	_fill_rect(img, 29, 4, 4, 9, hair)
	_fill_rect(img, 33, 3, 7, 4, hair)
	_fill_ellipse(img, 32.0, 34.0, 15.5, 13.0, skin)
	_fill_rect(img, 16, 18, 32, 8, hair)
	_fill_rect(img, 20, 24, 5, 5, hair)
	_fill_rect(img, 29, 24, 6, 6, hair)
	_fill_rect(img, 39, 24, 5, 5, hair)
	_fill_rect(img, 19, 17, 10, 3, hair_hi)
	_fill_rect(img, 35, 17, 10, 3, hair_hi)

	# 青光战术护目镜与自信嘴角
	_fill_rect(img, 17, 29, 30, 9, Color(0.07, 0.14, 0.22, 1.0))
	_fill_rect(img, 19, 31, 11, 5, cyan)
	_fill_rect(img, 34, 31, 11, 5, cyan)
	_fill_rect(img, 21, 31, 5, 2, Color(0.90, 1.0, 1.0, 1.0))
	_fill_rect(img, 36, 31, 5, 2, Color(0.90, 1.0, 1.0, 1.0))
	_draw_segment(img, Vector2(28.0, 42.0), Vector2(36.0, 41.0), 2.2, Color(0.24, 0.16, 0.18, 1.0))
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
		&"W03":
			# 青金发光物理超度木鱼 + 敲击声波环
			_fill_ellipse(img, 120.0, 76.0, 82.0, 48.0, Color(0.26, 0.96, 0.84, 0.26))
			_fill_ellipse(img, 120.0, 76.0, 62.0, 38.0, Color(1.0, 0.84, 0.28, 0.34))
			_fill_ellipse(img, 120.0, 78.0, 48.0, 34.0, OUTLINE_COLOR)
			_fill_ellipse(img, 120.0, 78.0, 42.0, 28.0, Color(0.92, 0.68, 0.18))
			_fill_ellipse(img, 114.0, 67.0, 26.0, 12.0, Color(1.0, 0.88, 0.46))
			_fill_rect(img, 108, 75, 52, 9, OUTLINE_COLOR)
			_fill_ellipse(img, 108.0, 79.5, 9.0, 9.0, Color(0.30, 0.98, 0.88))
			_draw_segment(img, Vector2(50.0, 24.0), Vector2(118.0, 52.0), 12.0, OUTLINE_COLOR)
			_draw_segment(img, Vector2(52.0, 25.0), Vector2(114.0, 50.0), 6.0, Color(0.32, 0.96, 1.0))
			_fill_ellipse(img, 120.0, 52.0, 11.0, 11.0, Color(0.96, 1.0, 0.92))
		&"W04":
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
		&"R01":
			# 双风扇祖传显卡散热器
			_fill_rect(img, 36, 30, 168, 76, OUTLINE_COLOR)
			_fill_rect(img, 42, 36, 156, 64, Color(0.24, 0.29, 0.38))
			_fill_rect(img, 42, 36, 156, 6, Color(0.30, 0.95, 1.0))
			for fx: float in [86.0, 154.0]:
				_fill_ellipse(img, fx, 70.0, 26.0, 26.0, OUTLINE_COLOR)
				_fill_ellipse(img, fx, 70.0, 22.0, 22.0, Color(0.11, 0.18, 0.28))
				for k: int in range(6):
					var ang: float = float(k) * TAU / 6.0 + 0.35
					_draw_segment(img, Vector2(fx, 70.0), Vector2(fx, 70.0) + Vector2.from_angle(ang) * 19.0, 5.5, Color(0.34, 0.94, 1.0))
				_fill_ellipse(img, fx, 70.0, 7.0, 7.0, Color(0.92, 0.98, 1.0))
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

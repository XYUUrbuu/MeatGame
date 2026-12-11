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

static var _player_cache: Dictionary = {}
static var _weapon_cache: Dictionary = {}
static var _slime_tex: ImageTexture = null
static var _keyboard_tex: ImageTexture = null
static var _spark_tex: ImageTexture = null
static var _unit_white_tex: ImageTexture = null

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

## 获取武器占位贴图（&"W01" 折叠机械太刀 / &"W02" 弹幕键帽冲锋枪）。
static func get_weapon_texture(weapon_id: StringName) -> ImageTexture:
	var key: StringName = weapon_id if weapon_id == &"W02" else &"W01"
	if _weapon_cache.has(key):
		return _weapon_cache[key] as ImageTexture
	var tex: ImageTexture = _build_keycap_smg_texture() if key == &"W02" else _build_katana_texture()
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

class_name PlaceholderArtEnemiesExt
extends RefCounted
## 高清赛璐璐敌人贴图扩展（弹幕喷子炮台 128×128、404 自爆弹窗 128×128、精英怪 KPI 监工 160×160、终局 Boss 220×220）。

static var _turret_enemy_tex: Texture2D = null
static var _popup_bomber_tex: Texture2D = null
static var _elite_kpi_tex: Texture2D = null
static var _elite_penguin_tex: Texture2D = null
static var _boss_ddl_tex: ImageTexture = null
static var _boss_ai_core_tex: Texture2D = null
static var _boss_ai_core_attack_tex: Texture2D = null
static var _ppt_spinner_tex: Texture2D = null
static var _laser_drone_tex: Texture2D = null
static var _vortex_leech_tex: Texture2D = null
static var _boss_nailong_idle_tex: Texture2D = null
static var _boss_nailong_attack_tex: Texture2D = null
static var _boss_nian_tex: Texture2D = null
static var _boss_nian_attack_tex: Texture2D = null

const ENEMY_TURRET_PATH: String = "res://assets/art/spr_enemy_danmaku_turret.png"
const ENEMY_POPUP_PATH: String = "res://assets/art/spr_enemy_popup_bomber.png"
const ENEMY_PPT_SPINNER_PATH: String = "res://assets/art/spr_enemy_ppt_spinner.png"
const ENEMY_LASER_DRONE_PATH: String = "res://assets/art/spr_enemy_laser_drone.png"
const ENEMY_VORTEX_LEECH_PATH: String = "res://assets/art/spr_enemy_vortex_leech.png"
const ENEMY_ELITE_KPI_PATH: String = "res://assets/art/spr_enemy_elite_kpi.png"
const ELITE_PENGUIN_PATH: String = "res://assets/art/spr_enemy_elite_penguin.png"
const ELITE_PENGUIN_LEGACY_PATH: String = "res://assets/art/spr_elite_penguin.png"
const BOSS_NAILONG_IDLE_PATH: String = "res://assets/art/spr_boss_nailong_idle.png"
const BOSS_NAILONG_ATTACK_PATH: String = "res://assets/art/spr_boss_nailong_attack.png"
const BOSS_AI_CORE_PATH: String = "res://assets/art/spr_enemy_boss_ai_core.png"
const BOSS_AI_CORE_ATTACK_PATH: String = "res://assets/art/spr_enemy_boss_ai_core_attack.png"
const BOSS_NIAN_PATH: String = "res://assets/art/spr_enemy_boss_nian.png"
const BOSS_NIAN_ATTACK_PATH: String = "res://assets/art/spr_enemy_boss_nian_attack.png"

static func _try_load_external_png(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			var loaded: Texture2D = res as Texture2D
			if loaded.get_width() > 0 and loaded.get_height() > 0:
				return loaded
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var disk_img: Image = Image.load_from_file(abs_p)
		if disk_img != null and not disk_img.is_empty() and disk_img.get_width() > 0:
			return ImageTexture.create_from_image(disk_img)
	return null

## 获取弹幕喷子炮台高清贴图（优先加载 spr_enemy_danmaku_turret.png 256×256，缺失时回退程序绘制）。
static func get_turret_enemy_texture() -> Texture2D:
	if _turret_enemy_tex != null:
		return _turret_enemy_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_TURRET_PATH)
	if ext != null:
		_turret_enemy_tex = ext
		return _turret_enemy_tex
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.07, 0.08, 0.13, 1.0)
	var leg: Color = Color(0.24, 0.28, 0.38, 1.0)
	var body: Color = Color(0.26, 0.20, 0.40, 1.0)
	var body_hi: Color = Color(0.42, 0.32, 0.62, 1.0)
	var red_core: Color = Color(1.0, 0.22, 0.38, 1.0)

	# 粗黑描边三脚支架
	for end_pt: Vector2 in [Vector2(26.0, 108.0), Vector2(102.0, 108.0), Vector2(64.0, 114.0)]:
		PlaceholderArt._draw_segment(img, Vector2(64.0, 72.0), end_pt, 14.0, ink)
		PlaceholderArt._draw_segment(img, Vector2(64.0, 72.0), end_pt, 7.5, leg)
		PlaceholderArt._fill_aa_circle(img, end_pt.x, end_pt.y, 7.0, ink)
		PlaceholderArt._fill_aa_circle(img, end_pt.x, end_pt.y, 4.0, Color(0.36, 0.42, 0.56, 1.0))

	# 炮管（朝右）
	PlaceholderArt._fill_aa_round_rect(img, 76.0, 44.0, 42.0, 26.0, 8.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 79.0, 48.0, 34.0, 18.0, 5.0, Color(0.20, 0.24, 0.34, 1.0))
	PlaceholderArt._fill_aa_round_rect(img, 104.0, 50.0, 10.0, 14.0, 3.0, red_core)

	# 主炮塔圆甲
	PlaceholderArt._fill_aa_ellipse(img, 62.0, 58.0, 36.0, 32.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 62.0, 58.0, 31.0, 27.0, body)
	PlaceholderArt._fill_aa_ellipse(img, 58.0, 48.0, 24.0, 16.0, body_hi)
	# 核心发光红眼
	PlaceholderArt._fill_aa_circle(img, 66.0, 58.0, 14.5, ink)
	PlaceholderArt._fill_aa_circle(img, 66.0, 58.0, 11.0, red_core)
	PlaceholderArt._fill_aa_circle(img, 63.0, 55.0, 4.5, Color(1.0, 0.94, 0.96, 1.0))
	_turret_enemy_tex = ImageTexture.create_from_image(img)
	return _turret_enemy_tex

## 获取 404 自爆弹窗高清贴图（优先加载 spr_enemy_popup_bomber.png 256×256，缺失时回退程序绘制）。
static func get_popup_bomber_texture() -> Texture2D:
	if _popup_bomber_tex != null:
		return _popup_bomber_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_POPUP_PATH)
	if ext != null:
		_popup_bomber_tex = ext
		return _popup_bomber_tex
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.07, 0.08, 0.13, 1.0)
	var red_bar: Color = Color(0.96, 0.20, 0.34, 1.0)
	var win_bg: Color = Color(0.94, 0.96, 1.0, 1.0)

	# 外框粗黑描边
	PlaceholderArt._fill_aa_round_rect(img, 14.0, 22.0, 100.0, 84.0, 12.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 19.0, 27.0, 90.0, 74.0, 8.0, win_bg)
	# 顶部亮红标题栏 + 右上角关闭按钮 ×
	PlaceholderArt._fill_aa_round_rect(img, 19.0, 27.0, 90.0, 22.0, 6.0, red_bar)
	PlaceholderArt._fill_rect(img, 19, 41, 90, 8, red_bar)
	PlaceholderArt._fill_aa_round_rect(img, 90.0, 31.0, 14.0, 14.0, 3.0, Color(1.0, 0.92, 0.94, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(94.0, 35.0), Vector2(100.0, 41.0), 2.4, red_bar)
	PlaceholderArt._draw_segment(img, Vector2(100.0, 35.0), Vector2(94.0, 41.0), 2.4, red_bar)
	# 标题栏左侧装饰三点
	PlaceholderArt._fill_aa_circle(img, 29.0, 38.0, 3.0, Color(1.0, 0.88, 0.36, 1.0))
	PlaceholderArt._fill_aa_circle(img, 39.0, 38.0, 3.0, Color(1.0, 0.88, 0.36, 1.0))
	# 中央红色警示圆标 + 感叹号
	PlaceholderArt._fill_aa_circle(img, 64.0, 74.0, 20.0, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 74.0, 16.5, red_bar)
	PlaceholderArt._fill_aa_round_rect(img, 60.5, 62.0, 7.0, 15.0, 3.0, Color.WHITE)
	PlaceholderArt._fill_aa_circle(img, 64.0, 83.0, 3.6, Color.WHITE)
	_popup_bomber_tex = ImageTexture.create_from_image(img)
	return _popup_bomber_tex

## 获取精英怪 KPI 监工高清贴图（优先加载 spr_enemy_elite_kpi.png 320×320，缺失时回退程序绘制）。
static func get_elite_kpi_texture() -> Texture2D:
	if _elite_kpi_tex != null:
		return _elite_kpi_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_ELITE_KPI_PATH)
	if ext != null:
		_elite_kpi_tex = ext
		return _elite_kpi_tex
	var img: Image = Image.create(160, 160, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.07, 0.06, 0.12, 1.0)
	var suit: Color = Color(0.22, 0.15, 0.34, 1.0)
	var suit_hi: Color = Color(0.36, 0.24, 0.52, 1.0)
	var armor_red: Color = Color(0.92, 0.18, 0.34, 1.0)
	var gold: Color = Color(1.0, 0.78, 0.24, 1.0)
	var visor: Color = Color(1.0, 0.20, 0.40, 1.0)

	# 宽大西装机甲躯干
	PlaceholderArt._fill_aa_ellipse(img, 80.0, 96.0, 52.0, 44.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 80.0, 96.0, 46.0, 38.0, suit)
	PlaceholderArt._fill_aa_ellipse(img, 76.0, 86.0, 34.0, 22.0, suit_hi)

	# 左右红金重型肩甲
	PlaceholderArt._fill_aa_round_rect(img, 24.0, 56.0, 32.0, 32.0, 10.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 28.0, 60.0, 24.0, 24.0, 7.0, armor_red)
	PlaceholderArt._fill_aa_round_rect(img, 32.0, 63.0, 16.0, 5.0, 2.0, gold)

	PlaceholderArt._fill_aa_round_rect(img, 104.0, 56.0, 32.0, 32.0, 10.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 108.0, 60.0, 24.0, 24.0, 7.0, armor_red)
	PlaceholderArt._fill_aa_round_rect(img, 112.0, 63.0, 16.0, 5.0, 2.0, gold)

	# 亮红领带 + 白领口
	PlaceholderArt._fill_aa_round_rect(img, 68.0, 74.0, 24.0, 18.0, 5.0, Color(0.94, 0.96, 1.0, 1.0))
	PlaceholderArt._fill_aa_round_rect(img, 74.0, 76.0, 12.0, 46.0, 5.0, armor_red)
	PlaceholderArt._fill_aa_round_rect(img, 77.0, 80.0, 4.0, 20.0, 2.0, gold)

	# 头部 + 霸气红光墨镜护目 + 顶冠红条
	PlaceholderArt._fill_aa_ellipse(img, 80.0, 46.0, 32.0, 28.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 80.0, 46.0, 27.0, 23.0, Color(0.30, 0.24, 0.44, 1.0))
	PlaceholderArt._fill_aa_round_rect(img, 64.0, 20.0, 32.0, 10.0, 4.0, gold)
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 38.0, 52.0, 16.0, 6.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 58.0, 41.0, 44.0, 10.0, 4.0, visor)
	PlaceholderArt._fill_aa_round_rect(img, 64.0, 43.0, 28.0, 4.0, 2.0, Color(1.0, 0.94, 0.96, 1.0))

	_elite_kpi_tex = ImageTexture.create_from_image(img)
	return _elite_kpi_tex

## 获取终局 Boss《终极甲方 · DDL 裁决机》高清贴图（220×220 赛博巨型主机 + 皇冠天线 + 愤怒液晶屏 + 双侧肩炮）。
static func get_boss_ddl_texture() -> ImageTexture:
	if _boss_ddl_tex != null:
		return _boss_ddl_tex
	var img: Image = Image.create(220, 220, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.06, 0.05, 0.11, 1.0)
	var chassis: Color = Color(0.18, 0.13, 0.30, 1.0)
	var chassis_hi: Color = Color(0.32, 0.22, 0.50, 1.0)
	var crimson: Color = Color(0.96, 0.16, 0.38, 1.0)
	var magenta: Color = Color(1.0, 0.22, 0.72, 1.0)
	var gold: Color = Color(1.0, 0.80, 0.24, 1.0)
	var screen_bg: Color = Color(0.08, 0.05, 0.14, 1.0)

	# 顶部黄金皇冠 + 双侧高压天线
	PlaceholderArt._draw_segment(img, Vector2(74.0, 54.0), Vector2(46.0, 22.0), 8.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(74.0, 54.0), Vector2(46.0, 22.0), 4.0, gold)
	PlaceholderArt._fill_aa_circle(img, 46.0, 22.0, 9.0, ink)
	PlaceholderArt._fill_aa_circle(img, 46.0, 22.0, 6.0, magenta)

	PlaceholderArt._draw_segment(img, Vector2(146.0, 54.0), Vector2(174.0, 22.0), 8.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(146.0, 54.0), Vector2(174.0, 22.0), 4.0, gold)
	PlaceholderArt._fill_aa_circle(img, 174.0, 22.0, 9.0, ink)
	PlaceholderArt._fill_aa_circle(img, 174.0, 22.0, 6.0, magenta)

	PlaceholderArt._fill_aa_round_rect(img, 80.0, 24.0, 60.0, 28.0, 6.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 85.0, 29.0, 50.0, 20.0, 4.0, gold)
	PlaceholderArt._fill_aa_circle(img, 110.0, 38.0, 6.0, crimson)

	# 左右悬浮重装肩炮
	PlaceholderArt._fill_aa_round_rect(img, 14.0, 74.0, 42.0, 68.0, 12.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 19.0, 79.0, 32.0, 58.0, 8.0, crimson)
	PlaceholderArt._fill_aa_round_rect(img, 24.0, 86.0, 22.0, 12.0, 4.0, gold)
	PlaceholderArt._fill_aa_circle(img, 35.0, 118.0, 9.0, Color(1.0, 0.90, 0.94, 1.0))

	PlaceholderArt._fill_aa_round_rect(img, 164.0, 74.0, 42.0, 68.0, 12.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 169.0, 79.0, 32.0, 58.0, 8.0, crimson)
	PlaceholderArt._fill_aa_round_rect(img, 174.0, 86.0, 22.0, 12.0, 4.0, gold)
	PlaceholderArt._fill_aa_circle(img, 185.0, 118.0, 9.0, Color(1.0, 0.90, 0.94, 1.0))

	# 巨型主机机身
	PlaceholderArt._fill_aa_round_rect(img, 44.0, 48.0, 132.0, 126.0, 22.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 50.0, 54.0, 120.0, 114.0, 18.0, chassis)
	PlaceholderArt._fill_aa_round_rect(img, 56.0, 60.0, 108.0, 40.0, 12.0, chassis_hi)

	# 中央超大愤怒显示屏 (>皿<)
	PlaceholderArt._fill_aa_round_rect(img, 62.0, 68.0, 96.0, 66.0, 10.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 66.0, 72.0, 88.0, 58.0, 8.0, screen_bg)
	# 左怒眼 >
	PlaceholderArt._draw_segment(img, Vector2(78.0, 88.0), Vector2(96.0, 96.0), 5.5, crimson)
	PlaceholderArt._draw_segment(img, Vector2(96.0, 96.0), Vector2(78.0, 104.0), 5.5, crimson)
	# 右怒眼 <
	PlaceholderArt._draw_segment(img, Vector2(142.0, 88.0), Vector2(124.0, 96.0), 5.5, crimson)
	PlaceholderArt._draw_segment(img, Vector2(124.0, 96.0), Vector2(142.0, 104.0), 5.5, crimson)
	# 愤怒咬牙锯齿嘴
	PlaceholderArt._fill_aa_round_rect(img, 92.0, 110.0, 36.0, 12.0, 4.0, magenta)
	PlaceholderArt._fill_aa_round_rect(img, 97.0, 113.0, 26.0, 6.0, 2.0, Color(1.0, 0.95, 0.98, 1.0))

	# 底部金色领带与推进底座
	PlaceholderArt._fill_aa_round_rect(img, 88.0, 144.0, 44.0, 18.0, 6.0, gold)
	PlaceholderArt._fill_aa_round_rect(img, 98.0, 148.0, 24.0, 44.0, 6.0, crimson)
	PlaceholderArt._fill_aa_round_rect(img, 62.0, 174.0, 30.0, 24.0, 8.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 66.0, 178.0, 22.0, 16.0, 5.0, chassis_hi)
	PlaceholderArt._fill_aa_round_rect(img, 128.0, 174.0, 30.0, 24.0, 8.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 132.0, 178.0, 22.0, 16.0, 5.0, chassis_hi)

	_boss_ddl_tex = ImageTexture.create_from_image(img)
	return _boss_ddl_tex

## 获取第二关终局 Boss《月半猫 · 蓝胖大帝》常态高清贴图（优先加载 spr_enemy_boss_ai_core.png 512×512，戴黑框眼镜 A2）。
static func get_boss_ai_core_texture() -> Texture2D:
	if _boss_ai_core_tex != null:
		return _boss_ai_core_tex
	var ext: Texture2D = _try_load_external_png(BOSS_AI_CORE_PATH)
	if ext != null:
		_boss_ai_core_tex = ext
		return _boss_ai_core_tex
	var img: Image = Image.create(220, 220, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.04, 0.06, 0.12, 1.0)
	var outer_ring: Color = Color(0.18, 0.24, 0.44, 1.0)
	var cyan: Color = Color(0.24, 0.94, 1.0, 1.0)
	var violet: Color = Color(0.62, 0.28, 0.98, 1.0)
	var core_dark: Color = Color(0.10, 0.14, 0.28, 1.0)
	var red_eye: Color = Color(1.0, 0.18, 0.36, 1.0)

	# 外围 4 组悬浮机械光环扇片（上下左右）
	for ang_deg: float in [0.0, 90.0, 180.0, 270.0]:
		var rad: float = deg_to_rad(ang_deg)
		var dir: Vector2 = Vector2.from_angle(rad)
		var p_in: Vector2 = Vector2(110.0, 110.0) + dir * 64.0
		var p_out: Vector2 = Vector2(110.0, 110.0) + dir * 96.0
		PlaceholderArt._draw_segment(img, p_in, p_out, 22.0, ink)
		PlaceholderArt._draw_segment(img, p_in, p_out, 14.0, outer_ring)
		PlaceholderArt._fill_aa_circle(img, p_out.x, p_out.y, 10.0, ink)
		PlaceholderArt._fill_aa_circle(img, p_out.x, p_out.y, 6.5, cyan)

	# 对角 4 根青紫数据棱柱
	for ang_deg: float in [45.0, 135.0, 225.0, 315.0]:
		var rad: float = deg_to_rad(ang_deg)
		var dir: Vector2 = Vector2.from_angle(rad)
		var p1: Vector2 = Vector2(110.0, 110.0) + dir * 48.0
		var p2: Vector2 = Vector2(110.0, 110.0) + dir * 86.0
		PlaceholderArt._draw_segment(img, p1, p2, 14.0, ink)
		PlaceholderArt._draw_segment(img, p1, p2, 8.0, violet)
		PlaceholderArt._fill_aa_circle(img, p2.x, p2.y, 6.0, cyan)

	# 中央赛博旋转机械光环
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 68.0, ink)
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 62.0, outer_ring)
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 52.0, cyan)
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 46.0, ink)

	# 中央青紫棱镜核心菱面
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 110.0, 42.0, 42.0, core_dark)
	PlaceholderArt._fill_aa_round_rect(img, 76.0, 76.0, 68.0, 68.0, 16.0, violet)
	PlaceholderArt._fill_aa_round_rect(img, 83.0, 83.0, 54.0, 54.0, 12.0, core_dark)

	# 扫描红眼（中心高危激光瞳孔 + 横向扫描线）
	PlaceholderArt._fill_aa_round_rect(img, 82.0, 102.0, 56.0, 16.0, 6.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 86.0, 106.0, 48.0, 8.0, 4.0, Color(0.96, 0.22, 0.44, 0.72))
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 19.0, ink)
	PlaceholderArt._fill_aa_circle(img, 110.0, 110.0, 15.0, red_eye)
	PlaceholderArt._fill_aa_circle(img, 105.0, 105.0, 5.5, Color(1.0, 0.94, 0.96, 1.0))

	_boss_ai_core_tex = ImageTexture.create_from_image(img)
	return _boss_ai_core_tex

## 获取第二关终局 Boss《月半猫 · 蓝胖大帝》怒目攻击态高清贴图（512×512 A4，缺失时安全回退常态贴图）。
static func get_boss_ai_core_attack_texture() -> Texture2D:
	if _boss_ai_core_attack_tex != null:
		return _boss_ai_core_attack_tex
	var ext: Texture2D = _try_load_external_png(BOSS_AI_CORE_ATTACK_PATH)
	_boss_ai_core_attack_tex = ext if ext != null else get_boss_ai_core_texture()
	return _boss_ai_core_attack_tex

## 获取《PPT 画饼师》高清贴图（优先加载 spr_enemy_ppt_spinner.png 256×256，缺失时回退程序绘制）。
static func get_ppt_spinner_texture() -> Texture2D:
	if _ppt_spinner_tex != null:
		return _ppt_spinner_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_PPT_SPINNER_PATH)
	if ext != null:
		_ppt_spinner_tex = ext
		return _ppt_spinner_tex
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.06, 0.07, 0.12, 1.0)
	var suit: Color = Color(0.18, 0.22, 0.36, 1.0)
	var suit_hi: Color = Color(0.30, 0.36, 0.54, 1.0)
	var shirt: Color = Color(0.95, 0.97, 1.0, 1.0)
	var gold: Color = Color(1.0, 0.80, 0.20, 1.0)
	var laser_green: Color = Color(0.22, 1.0, 0.46, 1.0)
	var cyan: Color = Color(0.24, 0.92, 1.0, 1.0)
	var magenta: Color = Color(1.0, 0.26, 0.68, 1.0)
	var skin: Color = Color(0.96, 0.87, 0.78, 1.0)

	# 头顶悬浮三色饼图光环
	PlaceholderArt._fill_aa_ellipse(img, 58.0, 18.0, 28.0, 10.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 58.0, 18.0, 23.0, 7.2, gold)
	PlaceholderArt._fill_aa_ellipse(img, 67.0, 18.0, 12.0, 5.5, cyan)
	PlaceholderArt._fill_aa_ellipse(img, 49.0, 19.0, 10.0, 4.8, magenta)
	PlaceholderArt._fill_aa_ellipse(img, 58.0, 18.0, 9.0, 3.0, Color(0.0, 0.0, 0.0, 0.0))

	# 漂浮西装躯干 + 发光金色领带
	PlaceholderArt._fill_aa_round_rect(img, 28.0, 68.0, 58.0, 44.0, 14.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 33.0, 72.0, 48.0, 36.0, 10.0, suit)
	PlaceholderArt._fill_aa_round_rect(img, 36.0, 74.0, 42.0, 14.0, 6.0, suit_hi)
	PlaceholderArt._fill_aa_round_rect(img, 48.0, 72.0, 18.0, 14.0, 4.0, shirt)
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 75.0, 7.0, 26.0, 3.0, gold)

	# 头部 + 荧光绿激光笔墨镜 + 自信画饼邪笑
	PlaceholderArt._fill_aa_circle(img, 57.0, 48.0, 24.0, ink)
	PlaceholderArt._fill_aa_circle(img, 57.0, 48.0, 19.8, skin)
	# 油亮大背头
	PlaceholderArt._fill_aa_ellipse(img, 57.0, 33.0, 21.0, 10.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 55.0, 31.0, 15.0, 5.0, Color(0.28, 0.34, 0.50, 1.0))
	# 荧光绿激光墨镜
	PlaceholderArt._fill_aa_round_rect(img, 37.0, 41.0, 41.0, 13.0, 5.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 40.0, 43.5, 16.0, 8.0, 3.0, laser_green)
	PlaceholderArt._fill_aa_round_rect(img, 59.0, 43.5, 16.0, 8.0, 3.0, laser_green)
	PlaceholderArt._fill_aa_round_rect(img, 42.0, 45.0, 8.0, 2.6, 1.0, Color.WHITE)
	PlaceholderArt._fill_aa_round_rect(img, 61.0, 45.0, 8.0, 2.6, 1.0, Color.WHITE)
	PlaceholderArt._draw_segment(img, Vector2(50.0, 60.0), Vector2(64.0, 58.0), 3.0, ink)

	# 右手托举旋转 3D 霓虹大饼（扇区配色鲜明）
	PlaceholderArt._draw_segment(img, Vector2(76.0, 84.0), Vector2(94.0, 68.0), 10.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(76.0, 84.0), Vector2(94.0, 68.0), 5.5, suit_hi)
	PlaceholderArt._fill_aa_circle(img, 98.0, 58.0, 22.0, ink)
	PlaceholderArt._fill_aa_circle(img, 98.0, 58.0, 18.0, gold)
	# 用像素角度切出饼图三扇区
	for py: int in range(38, 79):
		for px: int in range(78, 119):
			var dx: float = float(px) - 98.0
			var dy: float = float(py) - 58.0
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 17.5:
				var ang: float = atan2(dy, dx)
				if ang >= -PI * 0.5 and ang < PI * 0.2:
					img.set_pixel(px, py, cyan)
				elif ang >= PI * 0.2 and ang < PI * 0.78:
					img.set_pixel(px, py, magenta)
				elif d > 13.5:
					img.set_pixel(px, py, Color(1.0, 0.90, 0.42, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(98.0, 58.0), Vector2(98.0, 41.0), 2.4, ink)
	PlaceholderArt._draw_segment(img, Vector2(98.0, 58.0), Vector2(112.0, 68.0), 2.4, ink)
	PlaceholderArt._draw_segment(img, Vector2(98.0, 58.0), Vector2(85.0, 69.0), 2.4, ink)
	PlaceholderArt._fill_aa_circle(img, 98.0, 58.0, 3.6, Color.WHITE)

	_ppt_spinner_tex = ImageTexture.create_from_image(img)
	return _ppt_spinner_tex

## 获取《需求激光扫描仪》高清贴图（优先加载 spr_enemy_laser_drone.png 256×256，缺失时回退程序绘制）。
static func get_laser_drone_texture() -> Texture2D:
	if _laser_drone_tex != null:
		return _laser_drone_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_LASER_DRONE_PATH)
	if ext != null:
		_laser_drone_tex = ext
		return _laser_drone_tex
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.05, 0.06, 0.11, 1.0)
	var hull_dark: Color = Color(0.16, 0.20, 0.32, 1.0)
	var hull_hi: Color = Color(0.30, 0.38, 0.56, 1.0)
	var cyan: Color = Color(0.22, 0.96, 1.0, 1.0)
	var magenta: Color = Color(1.0, 0.18, 0.56, 1.0)

	# 连接双侧翼臂
	PlaceholderArt._draw_segment(img, Vector2(20.0, 56.0), Vector2(108.0, 56.0), 16.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(22.0, 56.0), Vector2(106.0, 56.0), 9.0, hull_dark)

	# 左右双旋转推进翼
	for wing_x: float in [20.0, 108.0]:
		PlaceholderArt._fill_aa_ellipse(img, wing_x, 54.0, 16.0, 26.0, ink)
		PlaceholderArt._fill_aa_ellipse(img, wing_x, 54.0, 12.0, 21.0, hull_hi)
		PlaceholderArt._fill_aa_ellipse(img, wing_x, 54.0, 7.5, 15.0, cyan)
		PlaceholderArt._fill_aa_ellipse(img, wing_x, 54.0, 4.0, 8.0, hull_dark)

	# 顶部传感器天线 + 底部扫描挂架
	PlaceholderArt._draw_segment(img, Vector2(64.0, 32.0), Vector2(64.0, 16.0), 7.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(64.0, 32.0), Vector2(64.0, 16.0), 3.4, cyan)
	PlaceholderArt._fill_aa_circle(img, 64.0, 16.0, 5.2, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 16.0, 3.0, magenta)
	PlaceholderArt._fill_aa_round_rect(img, 48.0, 86.0, 32.0, 16.0, 6.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 52.0, 89.0, 24.0, 10.0, 4.0, hull_hi)
	PlaceholderArt._fill_aa_round_rect(img, 56.0, 92.0, 16.0, 4.0, 2.0, magenta)

	# 中央棱角装甲机身
	PlaceholderArt._fill_aa_round_rect(img, 32.0, 30.0, 64.0, 62.0, 18.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 37.0, 35.0, 54.0, 52.0, 14.0, hull_dark)
	PlaceholderArt._fill_aa_round_rect(img, 42.0, 39.0, 44.0, 16.0, 8.0, hull_hi)
	# 电青装甲边框条
	PlaceholderArt._draw_segment(img, Vector2(40.0, 48.0), Vector2(46.0, 48.0), 3.5, cyan)
	PlaceholderArt._draw_segment(img, Vector2(82.0, 48.0), Vector2(88.0, 48.0), 3.5, cyan)

	# 中央品红/电青高能棱镜眼
	PlaceholderArt._fill_aa_circle(img, 64.0, 62.0, 20.0, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 62.0, 16.5, cyan)
	PlaceholderArt._fill_aa_circle(img, 64.0, 62.0, 13.0, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 62.0, 10.2, magenta)
	PlaceholderArt._fill_aa_circle(img, 61.0, 59.0, 4.2, Color.WHITE)

	_laser_drone_tex = ImageTexture.create_from_image(img)
	return _laser_drone_tex

## 获取《内卷漩涡怪》高清贴图（优先加载 spr_enemy_vortex_leech.png 256×256，缺失时回退程序绘制）。
static func get_vortex_leech_texture() -> Texture2D:
	if _vortex_leech_tex != null:
		return _vortex_leech_tex
	var ext: Texture2D = _try_load_external_png(ENEMY_VORTEX_LEECH_PATH)
	if ext != null:
		_vortex_leech_tex = ext
		return _vortex_leech_tex
	var img: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.06, 0.04, 0.11, 1.0)
	var core_dark: Color = Color(0.16, 0.09, 0.28, 1.0)
	var violet: Color = Color(0.62, 0.24, 0.98, 1.0)
	var magenta: Color = Color(1.0, 0.22, 0.72, 1.0)
	var cyan: Color = Color(0.32, 0.94, 1.0, 1.0)

	# 6 条旋涡状发光数据触手
	for i: int in range(6):
		var ang0: float = float(i) * (TAU / 6.0)
		var ang1: float = ang0 + 0.45
		var p_in: Vector2 = Vector2(64.0, 64.0) + Vector2.from_angle(ang0) * 24.0
		var p_mid: Vector2 = Vector2(64.0, 64.0) + Vector2.from_angle(ang0 + 0.22) * 44.0
		var p_out: Vector2 = Vector2(64.0, 64.0) + Vector2.from_angle(ang1) * 56.0
		PlaceholderArt._draw_segment(img, p_in, p_mid, 13.0, ink)
		PlaceholderArt._draw_segment(img, p_mid, p_out, 9.5, ink)
		var tentacle_col: Color = magenta if (i % 2 == 0) else violet
		PlaceholderArt._draw_segment(img, p_in, p_mid, 7.5, tentacle_col)
		PlaceholderArt._draw_segment(img, p_mid, p_out, 5.0, cyan if (i % 2 == 0) else magenta)
		PlaceholderArt._fill_aa_circle(img, p_out.x, p_out.y, 4.2, Color.WHITE)

	# 外层紫红脉冲涡轮环
	PlaceholderArt._fill_aa_circle(img, 64.0, 64.0, 39.0, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 64.0, 34.0, violet)
	PlaceholderArt._fill_aa_circle(img, 64.0, 64.0, 29.0, ink)
	PlaceholderArt._fill_aa_circle(img, 64.0, 64.0, 25.0, core_dark)

	# 漩涡内核与凶恶发光双眼
	PlaceholderArt._fill_aa_circle(img, 64.0, 64.0, 16.0, Color(0.36, 0.14, 0.62, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(49.0, 56.0), Vector2(60.0, 62.0), 5.0, magenta)
	PlaceholderArt._draw_segment(img, Vector2(79.0, 56.0), Vector2(68.0, 62.0), 5.0, magenta)
	PlaceholderArt._fill_aa_circle(img, 55.0, 60.0, 3.0, Color.WHITE)
	PlaceholderArt._fill_aa_circle(img, 73.0, 60.0, 3.0, Color.WHITE)
	# 下方涡轮锯齿口
	PlaceholderArt._fill_aa_round_rect(img, 53.0, 71.0, 22.0, 7.0, 3.0, cyan)

	_vortex_leech_tex = ImageTexture.create_from_image(img)
	return _vortex_leech_tex

## 获取新热梗精英怪《高雅企鹅 · 视察官》立绘（优先加载 spr_enemy_elite_penguin.png 320×320，兼容旧路径）。
static func get_elite_penguin_texture() -> Texture2D:
	if _elite_penguin_tex != null:
		return _elite_penguin_tex
	var ext: Texture2D = _try_load_external_png(ELITE_PENGUIN_PATH)
	if ext == null:
		ext = _try_load_external_png(ELITE_PENGUIN_LEGACY_PATH)
	if ext != null:
		_elite_penguin_tex = ext
		return _elite_penguin_tex

	var img: Image = Image.create(160, 160, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ink: Color = Color(0.05, 0.05, 0.09, 1.0)
	var coat: Color = Color(0.12, 0.14, 0.21, 1.0)
	var coat_hi: Color = Color(0.24, 0.28, 0.38, 1.0)
	var belly: Color = Color(0.95, 0.96, 0.99, 1.0)
	var beak: Color = Color(1.0, 0.64, 0.16, 1.0)
	var tie_red: Color = Color(0.92, 0.18, 0.34, 1.0)
	var gold: Color = Color(0.98, 0.80, 0.28, 1.0)

	# 橙黄小脚蹼
	PlaceholderArt._fill_aa_ellipse(img, 54.0, 141.0, 15.0, 7.5, ink)
	PlaceholderArt._fill_aa_ellipse(img, 54.0, 141.0, 11.5, 4.8, beak)
	PlaceholderArt._fill_aa_ellipse(img, 86.0, 141.0, 15.0, 7.5, ink)
	PlaceholderArt._fill_aa_ellipse(img, 86.0, 141.0, 11.5, 4.8, beak)

	# 企鹅圆润黑背燕尾服躯干 + 洁白肚皮
	PlaceholderArt._fill_aa_ellipse(img, 70.0, 96.0, 42.0, 47.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 70.0, 96.0, 37.0, 42.0, coat)
	PlaceholderArt._fill_aa_ellipse(img, 62.0, 88.0, 22.0, 28.0, coat_hi)
	PlaceholderArt._fill_aa_ellipse(img, 74.0, 102.0, 25.0, 34.0, belly)

	# 左侧企鹅翅翼
	PlaceholderArt._draw_segment(img, Vector2(36.0, 86.0), Vector2(24.0, 114.0), 16.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(36.0, 86.0), Vector2(24.0, 114.0), 10.5, coat)

	# 精致猩红领带 + 金色领带夹
	PlaceholderArt._draw_segment(img, Vector2(74.0, 78.0), Vector2(74.0, 116.0), 11.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(74.0, 79.0), Vector2(74.0, 114.0), 6.5, tie_red)
	PlaceholderArt._fill_aa_circle(img, 74.0, 80.0, 5.5, tie_red)
	PlaceholderArt._fill_aa_round_rect(img, 69.0, 94.0, 10.0, 3.5, 1.5, gold)

	# 圆企鹅头部 + 尖嘴
	PlaceholderArt._fill_aa_circle(img, 70.0, 58.0, 28.0, ink)
	PlaceholderArt._fill_aa_circle(img, 70.0, 58.0, 24.0, coat)
	PlaceholderArt._fill_aa_ellipse(img, 75.0, 64.0, 16.0, 12.0, belly)
	PlaceholderArt._draw_segment(img, Vector2(84.0, 62.0), Vector2(99.0, 65.0), 10.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(84.0, 62.0), Vector2(96.0, 65.0), 6.2, beak)

	# 酷炫黑墨镜 + 青白反光高光斜条
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 48.0, 36.0, 14.0, 4.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 57.0, 50.0, 13.0, 10.0, 2.5, Color(0.08, 0.10, 0.16, 1.0))
	PlaceholderArt._fill_aa_round_rect(img, 74.0, 50.0, 13.0, 10.0, 2.5, Color(0.08, 0.10, 0.16, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(59.0, 58.0), Vector2(65.0, 51.0), 2.4, Color(0.62, 0.96, 1.0, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(76.0, 58.0), Vector2(82.0, 51.0), 2.4, Color(0.62, 0.96, 1.0, 1.0))

	# 高雅绅士黑礼帽 + 猩红金边帽带
	PlaceholderArt._fill_aa_round_rect(img, 42.0, 31.0, 56.0, 9.0, 4.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 45.0, 33.0, 50.0, 5.0, 2.5, coat_hi)
	PlaceholderArt._fill_aa_round_rect(img, 50.0, 8.0, 40.0, 27.0, 5.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 11.0, 32.0, 22.0, 3.5, coat)
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 26.0, 32.0, 6.0, 2.0, tie_red)
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 25.0, 32.0, 2.0, 1.0, gold)

	# 右侧持握黑色雨伞细剑（水平斜指前方，银白剑尖闪光）
	PlaceholderArt._draw_segment(img, Vector2(92.0, 96.0), Vector2(148.0, 74.0), 12.0, ink)
	PlaceholderArt._draw_segment(img, Vector2(96.0, 94.0), Vector2(138.0, 78.0), 7.5, Color(0.14, 0.15, 0.22, 1.0))
	PlaceholderArt._draw_segment(img, Vector2(136.0, 79.0), Vector2(151.0, 73.0), 4.2, Color(0.92, 0.96, 1.0, 1.0))
	# 金色伞柄弯钩
	PlaceholderArt._draw_segment(img, Vector2(88.0, 98.0), Vector2(98.0, 94.0), 6.0, gold)

	_elite_penguin_tex = ImageTexture.create_from_image(img)
	return _elite_penguin_tex

## 获取新 Boss《暴走奶龙 · 摸鱼大帝》常态无白边抠图贴图（来自 BOSS1.png）。
static func get_boss_nailong_idle_texture() -> Texture2D:
	if _boss_nailong_idle_tex != null:
		return _boss_nailong_idle_tex
	_boss_nailong_idle_tex = _load_cutout_or_fallback(BOSS_NAILONG_IDLE_PATH, false)
	return _boss_nailong_idle_tex

## 获取新 Boss《暴走奶龙 · 摸鱼大帝》攻击态无白边抠图贴图（来自 BOSS2.png）。
static func get_boss_nailong_attack_texture() -> Texture2D:
	if _boss_nailong_attack_tex != null:
		return _boss_nailong_attack_tex
	_boss_nailong_attack_tex = _load_cutout_or_fallback(BOSS_NAILONG_ATTACK_PATH, true)
	return _boss_nailong_attack_tex

## 获取第三关终局 Boss《圆头耄耋 · 哈气猫爹》常态高清立绘（优先加载 spr_enemy_boss_nian.png 512×512 C2，缺省程序绘制）。
static func get_boss_nian_texture() -> Texture2D:
	if _boss_nian_tex != null:
		return _boss_nian_tex
	if ResourceLoader.exists(BOSS_NIAN_PATH):
		var loaded: Resource = ResourceLoader.load(BOSS_NIAN_PATH)
		if loaded is Texture2D and (loaded as Texture2D).get_width() > 0:
			_boss_nian_tex = loaded as Texture2D
			return _boss_nian_tex
	var abs_p: String = ProjectSettings.globalize_path(BOSS_NIAN_PATH)
	if FileAccess.file_exists(abs_p):
		var disk_img: Image = Image.load_from_file(abs_p)
		if disk_img != null and not disk_img.is_empty():
			_boss_nian_tex = ImageTexture.create_from_image(disk_img)
			return _boss_nian_tex

	var img: Image = Image.create(220, 220, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var ink: Color = Color(0.07, 0.02, 0.03, 1.0)
	var lacquer_dark: Color = Color(0.56, 0.07, 0.10, 1.0)
	var crimson: Color = Color(0.88, 0.13, 0.16, 1.0)
	var crimson_hi: Color = Color(1.0, 0.34, 0.24, 1.0)
	var gold_dark: Color = Color(0.76, 0.52, 0.10, 1.0)
	var gold: Color = Color(1.0, 0.82, 0.22, 1.0)
	var gold_hi: Color = Color(1.0, 0.96, 0.62, 1.0)
	var ivory: Color = Color(0.98, 0.95, 0.86, 1.0)
	var amber_eye: Color = Color(1.0, 0.90, 0.24, 1.0)
	var cyan_core: Color = Color(0.28, 0.96, 1.0, 1.0)

	# 1. 左右悬浮鞭炮/元宝肩甲炮舱
	for side: float in [-1.0, 1.0]:
		var px: float = 110.0 + side * 78.0
		PlaceholderArt._fill_aa_circle(img, px, 114.0, 24.0, ink)
		PlaceholderArt._fill_aa_circle(img, px, 114.0, 19.0, lacquer_dark)
		PlaceholderArt._fill_aa_circle(img, px, 114.0, 12.0, gold)
		PlaceholderArt._fill_aa_circle(img, px, 114.0, 6.0, crimson_hi)

	# 2. 外圈盛放金红醒狮鬃毛刺瓣（12 枚环绕狮首）
	for mi: int in range(12):
		var ma: float = (TAU * float(mi) / 12.0) - PI * 0.5
		var tip: Vector2 = Vector2(110.0, 108.0) + Vector2.from_angle(ma) * 78.0
		var base_p: Vector2 = Vector2(110.0, 108.0) + Vector2.from_angle(ma) * 46.0
		PlaceholderArt._draw_segment(img, base_p, tip, 24.0, ink)
		PlaceholderArt._draw_segment(img, base_p, tip, 16.0, gold if (mi % 2 == 0) else crimson_hi)
		PlaceholderArt._draw_segment(img, base_p, tip, 8.0, gold_hi if (mi % 2 == 0) else gold)

	# 3. 顶部双支赛博金角（弯曲上扬，镶嵌青色能量纹）
	for side: float in [-1.0, 1.0]:
		var h0: Vector2 = Vector2(110.0 + side * 26.0, 56.0)
		var h1: Vector2 = Vector2(110.0 + side * 52.0, 26.0)
		var h2: Vector2 = Vector2(110.0 + side * 40.0, 12.0)
		PlaceholderArt._draw_segment(img, h0, h1, 20.0, ink)
		PlaceholderArt._draw_segment(img, h1, h2, 14.0, ink)
		PlaceholderArt._draw_segment(img, h0, h1, 13.0, gold_dark)
		PlaceholderArt._draw_segment(img, h1, h2, 8.5, gold)
		PlaceholderArt._draw_segment(img, h0.lerp(h1, 0.35), h1, 4.5, gold_hi)
		PlaceholderArt._fill_aa_circle(img, h1.x, h1.y, 4.5, cyan_core)

	# 4. 朱漆鎏金狮王装甲头部主体
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 108.0, 62.0, 56.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 108.0, 56.0, 50.0, crimson)
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 96.0, 44.0, 32.0, crimson_hi)

	# 额头赛博金冠与青光核
	PlaceholderArt._fill_aa_round_rect(img, 84.0, 58.0, 52.0, 24.0, 7.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 88.0, 61.0, 44.0, 18.0, 5.0, gold)
	PlaceholderArt._fill_aa_circle(img, 110.0, 70.0, 7.5, ink)
	PlaceholderArt._fill_aa_circle(img, 110.0, 70.0, 5.2, cyan_core)

	# 5. 怒眉与炽金赛博狮目
	for side: float in [-1.0, 1.0]:
		var ex: float = 110.0 + side * 24.0
		PlaceholderArt._draw_segment(img, Vector2(ex - side * 14.0, 88.0), Vector2(ex + side * 14.0, 80.0), 10.0, ink)
		PlaceholderArt._draw_segment(img, Vector2(ex - side * 12.0, 88.0), Vector2(ex + side * 12.0, 81.0), 5.5, gold_hi)
		PlaceholderArt._fill_aa_ellipse(img, ex, 98.0, 14.0, 11.5, ink)
		PlaceholderArt._fill_aa_ellipse(img, ex, 98.0, 10.5, 8.2, amber_eye)
		PlaceholderArt._fill_aa_circle(img, ex - side * 2.0, 98.0, 4.4, Color(0.95, 0.14, 0.14, 1.0))
		PlaceholderArt._fill_aa_circle(img, ex + side * 3.0, 95.0, 2.5, Color.WHITE)

	# 6. 金鼻梁、鼻环与威风狮口獠牙
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 114.0, 17.0, 11.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 113.0, 13.0, 8.0, gold)
	PlaceholderArt._fill_aa_round_rect(img, 76.0, 124.0, 68.0, 28.0, 12.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 80.0, 128.0, 60.0, 20.0, 9.0, Color(0.24, 0.03, 0.05, 1.0))
	for side: float in [-1.0, 1.0]:
		var fx: float = 110.0 + side * 22.0
		PlaceholderArt._draw_segment(img, Vector2(fx, 129.0), Vector2(fx - side * 3.0, 144.0), 8.5, ivory)
	PlaceholderArt._fill_aa_round_rect(img, 96.0, 129.0, 28.0, 7.5, 3.0, ivory)
	PlaceholderArt._draw_segment(img, Vector2(104.0, 122.0), Vector2(116.0, 122.0), 5.0, gold_hi)

	# 7. 下颔朱红喜庆围巾襟与鎏金元宝胸徽
	PlaceholderArt._fill_aa_round_rect(img, 54.0, 152.0, 112.0, 28.0, 10.0, ink)
	PlaceholderArt._fill_aa_round_rect(img, 58.0, 156.0, 104.0, 20.0, 8.0, crimson)
	PlaceholderArt._fill_aa_round_rect(img, 62.0, 169.0, 96.0, 5.0, 2.0, gold)
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 178.0, 22.0, 15.0, ink)
	PlaceholderArt._fill_aa_ellipse(img, 110.0, 178.0, 17.0, 11.0, gold)
	PlaceholderArt._fill_aa_circle(img, 110.0, 178.0, 7.0, crimson_hi)

	_boss_nian_tex = ImageTexture.create_from_image(img)
	return _boss_nian_tex

## 获取第三关终局 Boss《圆头耄耋 · 哈气猫爹》尖牙哈气攻击态高清立绘（512×512 A2，缺失时安全回退常态立绘）。
static func get_boss_nian_attack_texture() -> Texture2D:
	if _boss_nian_attack_tex != null:
		return _boss_nian_attack_tex
	var ext: Texture2D = _try_load_external_png(BOSS_NIAN_ATTACK_PATH)
	_boss_nian_attack_tex = ext if ext != null else get_boss_nian_texture()
	return _boss_nian_attack_tex

static func _load_cutout_or_fallback(res_path: String, attack_pose: bool) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			var loaded_tex: Texture2D = res as Texture2D
			if loaded_tex.get_width() > 0 and loaded_tex.get_height() > 0:
				return loaded_tex
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty() and img.get_width() > 0 and img.get_height() > 0:
			return ImageTexture.create_from_image(img)
	# 兜底程序贴图（仅在磁盘抠图缺失时触发）
	var fallback: Image = Image.create(220, 220, false, Image.FORMAT_RGBA8)
	fallback.fill(Color(0.0, 0.0, 0.0, 0.0))
	PlaceholderArt._fill_aa_circle(fallback, 110.0, 116.0, 74.0, Color(0.98, 0.80, 0.24, 1.0))
	PlaceholderArt._fill_aa_circle(fallback, 110.0, 128.0, 44.0, Color(1.0, 0.96, 0.78, 1.0))
	if attack_pose:
		PlaceholderArt._fill_aa_ellipse(fallback, 110.0, 90.0, 32.0, 20.0, Color(0.82, 0.20, 0.28, 1.0))
	return ImageTexture.create_from_image(fallback)

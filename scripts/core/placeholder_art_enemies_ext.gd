class_name PlaceholderArtEnemiesExt
extends RefCounted
## 高清赛璐璐敌人贴图扩展（弹幕喷子炮台 128×128、404 自爆弹窗 128×128、精英怪 KPI 监工 160×160、终局 Boss 220×220）。

static var _turret_enemy_tex: ImageTexture = null
static var _popup_bomber_tex: ImageTexture = null
static var _elite_kpi_tex: ImageTexture = null
static var _boss_ddl_tex: ImageTexture = null
static var _boss_ai_core_tex: ImageTexture = null

## 获取弹幕喷子炮台高清贴图（机械三脚重炮 + 双环暗紫装甲 + 荧光红炮口与发光准星）。
static func get_turret_enemy_texture() -> ImageTexture:
	if _turret_enemy_tex != null:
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

## 获取 404 自爆弹窗高清贴图（复古操作系统报错窗 + 亮红标题栏 × + 居中感叹号警报）。
static func get_popup_bomber_texture() -> ImageTexture:
	if _popup_bomber_tex != null:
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

## 获取精英怪 KPI 监工高清贴图（160×160 重装暗紫西装机甲 + 红金警示肩甲 + 发光红镜片）。
static func get_elite_kpi_texture() -> ImageTexture:
	if _elite_kpi_tex != null:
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

## 获取第二关终局 Boss《AI 降本增效核心》高清贴图（220×220 青紫悬浮赛博棱镜核心 + 机械光环 + 扫描红眼）。
static func get_boss_ai_core_texture() -> ImageTexture:
	if _boss_ai_core_tex != null:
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

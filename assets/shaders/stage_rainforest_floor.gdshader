shader_type canvas_item;
// 第三关《奶龙热带雨林秘境》全地形程序化着色器（2800x2800 无缝雨林林地 + 碧蓝溪流 + 苔藓古石广场 + 斑驳阳光）：
// 严格控明度（V <= 0.34），既具浓郁热带雨林氛围感，又确保敌方纯红/品红弹幕、经验球与奶龙 Boss 清晰高亮。

uniform float arena_size_px = 2800.0;
uniform float time_sec = 0.0;
uniform sampler2D map_tex : filter_linear;
uniform bool use_map_tex = false;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	// 五次埃尔米特平滑插值，彻底消除低频网格边界条纹，呈现丝滑有机雨林地貌
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	// 初始斜向旋转打破世界 XY 轴对齐，确保草皮与斑驳光影完全自然有机
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	p = rot * p;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.03 + vec2(11.3, 7.1);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	// 优先使用高清手绘热带雨林竞技场地图贴图，并叠加轻度动态阳光微光与战斗可读性明度平衡
	if (use_map_tex) {
		vec3 tex_col = texture(map_tex, UV).rgb;
		vec2 wpos = (UV - vec2(0.5)) * arena_size_px;
		float d_center = length(wpos);
		// 柔和移动林间斑驳光影（不喧宾夺主）
		float sun_wave = 0.5 + 0.5 * sin(wpos.x * 0.0042 + wpos.y * 0.0028 + time_sec * 0.65);
		float sun_dapple = smoothstep(0.55, 0.96, sun_wave) * 0.065;
		// 碧蓝护城溪流轻微流动水光（以青蓝通道识别水体区域）
		float water_mask = clamp((tex_col.b - tex_col.r) * 2.2, 0.0, 1.0) * smoothstep(0.18, 0.48, tex_col.g);
		float shimmer = pow(0.5 + 0.5 * sin(wpos.x * 0.028 - wpos.y * 0.022 + time_sec * 2.4), 4.0) * 0.14 * water_mask;
		// 战斗区适度压暗 14% 保留浓郁色彩同时确保亮红弹幕与角色清晰醒目
		float edge_vignette = mix(1.0, 0.84, smoothstep(980.0, 1420.0, d_center));
		vec3 final_col = tex_col * (0.86 * edge_vignette) + vec3(0.95, 0.86, 0.55) * sun_dapple + vec3(0.45, 0.92, 1.0) * shimmer;
		COLOR = vec4(clamp(final_col, vec3(0.0), vec3(1.0)), 1.0);
		return;
	}

	// 转换到以竞技场原点为中心的世界像素坐标（-1400 .. +1400）
	vec2 world_pos = (UV - vec2(0.5)) * arena_size_px;
	float dist_center = length(world_pos);
	float t = time_sec;

	// 1. 多层 FBM 热带雨林林地基底（深墨绿苔藓 / 翡翠蕨草 / 暖湿林间泥土）
	float n_large = fbm(world_pos * 0.0024 + vec2(3.1, 5.7));
	float n_mid = fbm(world_pos * 0.0092 + vec2(19.4, 2.8));
	float n_fine = value_noise(world_pos * 0.055);
	float grass_grain = value_noise(world_pos * 0.16);

	vec3 col_deep_moss = vec3(0.050, 0.118, 0.078);
	vec3 col_lush_fern = vec3(0.088, 0.205, 0.116);
	vec3 col_sun_turf  = vec3(0.132, 0.260, 0.128);
	vec3 col_jungle_soil = vec3(0.162, 0.132, 0.092);

	vec3 ground = mix(col_deep_moss, col_lush_fern, smoothstep(0.28, 0.72, n_large));
	ground = mix(ground, col_sun_turf, smoothstep(0.56, 0.84, n_mid) * 0.58);

	// 自然林间踩踏泥土小径（从中央广场向四方曲折延伸）
	float path_angle = atan(world_pos.y, world_pos.x);
	float path_wave = sin(path_angle * 4.0 + sin(dist_center * 0.0045) * 1.4);
	float path_mask = smoothstep(0.84, 0.98, abs(path_wave)) * smoothstep(260.0, 420.0, dist_center);
	float soil_patch = smoothstep(0.62, 0.82, n_large * 0.7 + n_mid * 0.3) * 0.45;
	ground = mix(ground, col_jungle_soil, clamp(path_mask * 0.55 + soil_patch * 0.35, 0.0, 0.68));
	ground *= mix(0.92, 1.07, n_fine * 0.65 + grass_grain * 0.35);

	// 2. 蜿蜒热带碧蓝雨林溪流（斜向 S 型穿过场地，在中央古坛处优雅绕行）
	float river_curve = sin(world_pos.x * 0.0026 + 0.6) * 290.0 + cos(world_pos.x * 0.0062) * 58.0;
	// 让溪流主道略偏向场地右下方/左上方，避开原点正中石坛中心
	float river_y = world_pos.x * 0.38 + river_curve + 245.0;
	float river_dist = abs(world_pos.y - river_y) + (n_mid - 0.5) * 38.0;
	// 中央石坛区域自然收窄成地下暗渠/小桥过渡
	float plaza_cut = smoothstep(240.0, 390.0, dist_center);
	float river_half_w = mix(38.0, 88.0, plaza_cut);

	float bank_mask = 1.0 - smoothstep(river_half_w - 6.0, river_half_w + 46.0, river_dist);
	float water_mask = 1.0 - smoothstep(river_half_w - 18.0, river_half_w + 4.0, river_dist);
	float deep_water = 1.0 - smoothstep(river_half_w * 0.35, river_half_w * 0.85, river_dist);

	// 鹅卵石湿润河滩
	vec3 bank_col = mix(vec3(0.185, 0.165, 0.125), vec3(0.105, 0.185, 0.145), n_fine);
	float pebbles = smoothstep(0.68, 0.88, value_noise(world_pos * 0.085));
	bank_col += vec3(0.055, 0.052, 0.042) * pebbles;
	ground = mix(ground, bank_col, bank_mask * 0.78);

	// 流动碧蓝热带溪水 + 阳光折射水波纹
	vec2 flow_uv = vec2(world_pos.x * 0.015 - t * 0.85, world_pos.y * 0.022 + t * 0.35);
	float ripple1 = value_noise(flow_uv);
	float ripple2 = value_noise(flow_uv * 1.9 + vec2(-t * 0.55, t * 0.45));
	float caustic = smoothstep(0.64, 0.90, ripple1 * 0.55 + ripple2 * 0.45);
	vec3 shallow_water = vec3(0.075, 0.295, 0.285);
	vec3 deep_teal = vec3(0.038, 0.175, 0.215);
	vec3 water_col = mix(shallow_water, deep_teal, deep_water);
	water_col += vec3(0.16, 0.38, 0.34) * caustic * 0.55;
	// 岸边浅水白色水沫细线
	float foam = smoothstep(0.08, 0.45, water_mask) * (1.0 - smoothstep(0.45, 0.92, water_mask));
	water_col += vec3(0.20, 0.36, 0.34) * foam * (0.45 + 0.35 * ripple1);
	ground = mix(ground, water_col, water_mask);

	// 3. 中央古老苔藓石砖祭坛广场（radius ~320px，青苔缝隙 + 淡暖石块）
	float plaza_edge = 315.0 + (n_mid - 0.5) * 44.0;
	float plaza_mask = 1.0 - smoothstep(plaza_edge - 26.0, plaza_edge + 18.0, dist_center);
	if (plaza_mask > 0.005) {
		float radial_ring = fract(dist_center / 54.0);
		float spoke_cnt = dist_center < 140.0 ? 8.0 : 16.0;
		float ang_cell = fract((path_angle + 3.14159265) / 6.2831853 * spoke_cnt);
		float seam_r = 1.0 - smoothstep(0.04, 0.11, min(radial_ring, 1.0 - radial_ring));
		float seam_a = 1.0 - smoothstep(0.03, 0.08, min(ang_cell, 1.0 - ang_cell));
		float stone_seam = clamp(max(seam_r, seam_a), 0.0, 1.0);
		vec3 stone_base = mix(vec3(0.145, 0.168, 0.135), vec3(0.195, 0.205, 0.160), n_fine);
		vec3 seam_moss = vec3(0.068, 0.165, 0.095);
		vec3 plaza_col = mix(stone_base, seam_moss, stone_seam * 0.78);
		// 外缘自然苔藓侵蚀
		float moss_creep = smoothstep(0.38, 0.78, n_mid) * smoothstep(140.0, 310.0, dist_center);
		plaza_col = mix(plaza_col, col_lush_fern, moss_creep * 0.62);
		ground = mix(ground, plaza_col, plaza_mask * 0.90);
	}

	// 4. 热带雨林林冠斑驳阳光（Dappled Canopy Sunlight，随风缓慢摇曳）
	vec2 wind_shift = vec2(sin(t * 0.42) * 32.0, cos(t * 0.34) * 24.0);
	float canopy_light = fbm((world_pos + wind_shift) * 0.0036 + vec2(8.2, 13.7));
	float sun_dapple = smoothstep(0.56, 0.80, canopy_light);
	float deep_shade = smoothstep(0.42, 0.18, canopy_light);
	ground += vec3(0.068, 0.092, 0.032) * sun_dapple * (1.0 - water_mask * 0.4);
	ground *= mix(1.0, 0.76, deep_shade * 0.65);

	// 5. 四周深林密荫压暗（与外围雨林树冠墙自然融合）
	float edge_dist = max(abs(world_pos.x), abs(world_pos.y));
	float outer_shade = smoothstep(1060.0, 1390.0, edge_dist);
	ground *= mix(1.0, 0.42, outer_shade);

	COLOR = vec4(clamp(ground, 0.0, 1.0), 1.0);
}

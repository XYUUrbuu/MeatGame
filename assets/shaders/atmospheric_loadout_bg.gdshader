shader_type canvas_item;

// 极简影院级氛围感选人/选图背景着色器：
// 柔和体积聚光灯 + 缓缓飘移的雾气层 + 悬浮光尘粒子 + 细腻电影暗角与颗粒质感，无杂乱网格与漫画网点。

uniform vec4 bg_deep : source_color = vec4(0.035, 0.043, 0.078, 1.0);
uniform vec4 stage_tint : source_color = vec4(0.16, 0.24, 0.48, 1.0);
uniform vec4 char_accent : source_color = vec4(0.30, 0.86, 0.98, 1.0);
uniform float mist_intensity : hint_range(0.0, 1.0) = 0.55;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * noise2d(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// 1. 深邃丝滑底色渐变（自左上向右下过渡，留出大面积沉浸暗部）
	float diag = clamp(uv.x * 0.55 + uv.y * 0.72, 0.0, 1.0);
	vec3 col = mix(bg_deep.rgb * 1.35, bg_deep.rgb * 0.65, diag);

	// 2. 左侧英雄展台柔和体积聚光灯（随当前角色色调呼吸）
	vec2 hero_focus = vec2(0.27, 0.44) + vec2(sin(t * 0.28) * 0.018, cos(t * 0.22) * 0.014);
	vec2 d_hero = (uv - hero_focus) * vec2(1.15, 1.0);
	float hero_glow = exp(-dot(d_hero, d_hero) * 4.2);
	col += char_accent.rgb * hero_glow * 0.22;

	// 3. 右上环境极光氛围光晕（随所选地图生态氛围切换）
	vec2 env_focus = vec2(0.80, 0.24) + vec2(cos(t * 0.19) * 0.03, sin(t * 0.25) * 0.025);
	vec2 d_env = (uv - env_focus) * vec2(0.95, 1.15);
	float env_glow = exp(-dot(d_env, d_env) * 2.6);
	col += stage_tint.rgb * env_glow * 0.46;

	// 4. 柔和斜向丁达尔光束（仅在左上角微弱倾泻）
	float beam_coord = (uv.x * 0.92 - uv.y * 0.46) - 0.04;
	float beam_band = exp(-beam_coord * beam_coord * 28.0) * smoothstep(0.95, 0.05, uv.y);
	float beam_wave = 0.78 + 0.22 * sin(t * 0.45 + uv.y * 3.0);
	col += mix(stage_tint.rgb, char_accent.rgb, 0.45) * beam_band * beam_wave * 0.11;

	// 5. 低频流动薄雾层次
	float m1 = fbm(uv * vec2(2.6, 1.9) + vec2(t * 0.032, -t * 0.015));
	float m2 = fbm(uv * vec2(4.4, 3.1) - vec2(t * 0.024, t * 0.018));
	float mist = smoothstep(0.32, 0.84, m1 * 0.65 + m2 * 0.35);
	float floor_mist = smoothstep(0.42, 1.0, uv.y) * mist;
	col += mix(stage_tint.rgb, char_accent.rgb, 0.28) * floor_mist * 0.19 * mist_intensity;

	// 6. 极细腻地平线反射微光带
	float horizon = exp(-pow((uv.y - 0.76) * 18.0, 2.0)) * smoothstep(0.75, 0.12, uv.x);
	col += char_accent.rgb * horizon * 0.07;

	// 7. 柔和慢速漂浮光尘 / 萤火微粒
	vec2 p_grid = uv * vec2(18.0, 10.0) + vec2(0.0, t * 0.14);
	vec2 cell = floor(p_grid);
	vec2 local = fract(p_grid) - 0.5;
	float rnd = hash21(cell);
	if (rnd > 0.84) {
		vec2 drift = vec2(sin(t * 0.7 + rnd * 19.0) * 0.18, cos(t * 0.5 + rnd * 31.0) * 0.14);
		float d_pt = length(local - drift);
		float spark = smoothstep(0.11, 0.0, d_pt) * (0.45 + 0.55 * sin(t * 1.9 + rnd * 40.0));
		col += mix(vec3(1.0, 0.96, 0.88), char_accent.rgb, 0.55) * spark * 0.36;
	}

	// 8. 影院暗角与微弱胶片颗粒（提升高级质感）
	vec2 vig_uv = (uv - 0.5) * vec2(1.18, 1.06);
	float vignette = smoothstep(0.95, 0.22, length(vig_uv));
	col *= mix(0.46, 1.0, vignette);
	float grain = (hash21(uv * 900.0 + fract(t) * 13.0) - 0.5) * 0.014;
	col += vec3(grain);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}

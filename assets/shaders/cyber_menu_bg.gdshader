shader_type canvas_item;
// 商业级赛博动漫街机动态背景着色器（ZZZ + Persona 5 + Hades 高张力视觉基调）：
// - 深黑紫 -> 暗霓虹靛蓝径向暗角渐变
// - 底部透视流动赛博地板网格 + 霓虹地平线光带
// - 漫画半调网点（Halftone Dots）四角装饰
// - 细微 CRT 扫描线 + 胶片微噪点
// - 3 团缓慢漂移的电光青 / 赛博品红 / 暗紫体积光斑（Bokeh Glow）

uniform vec4 color_top_left : source_color = vec4(0.045, 0.020, 0.105, 1.0);
uniform vec4 color_bottom_right : source_color = vec4(0.025, 0.055, 0.145, 1.0);
uniform vec4 accent_cyan : source_color = vec4(0.16, 0.88, 1.0, 1.0);
uniform vec4 accent_magenta : source_color = vec4(0.96, 0.14, 0.56, 1.0);
uniform vec4 accent_violet : source_color = vec4(0.56, 0.24, 1.0, 1.0);
uniform float scroll_speed : hint_range(0.1, 3.0) = 0.65;
uniform float grid_density : hint_range(4.0, 24.0) = 11.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * scroll_speed;

	// 1. 深黑紫 -> 暗霓虹靛蓝对角底色 + 径向暗角
	float diag = clamp(uv.x * 0.55 + uv.y * 0.65, 0.0, 1.0);
	vec3 col = mix(color_top_left.rgb, color_bottom_right.rgb, diag);
	vec2 centered = (uv - vec2(0.5)) * vec2(1.777, 1.0);
	float vig = 1.0 - smoothstep(0.35, 1.18, length(centered));
	col *= mix(0.62, 1.12, vig);

	// 2. 漂移体积光斑（Bokeh Glow）
	vec2 b1 = vec2(0.22 + sin(t * 0.37) * 0.11, 0.28 + cos(t * 0.29) * 0.09);
	vec2 b2 = vec2(0.76 + cos(t * 0.31) * 0.10, 0.44 + sin(t * 0.41) * 0.11);
	vec2 b3 = vec2(0.52 + sin(t * 0.23 + 1.4) * 0.14, 0.82 + cos(t * 0.33) * 0.07);
	float g1 = exp(-dot((uv - b1) * vec2(1.6, 1.0), (uv - b1) * vec2(1.6, 1.0)) * 7.5);
	float g2 = exp(-dot((uv - b2) * vec2(1.6, 1.0), (uv - b2) * vec2(1.6, 1.0)) * 5.8);
	float g3 = exp(-dot((uv - b3) * vec2(1.6, 1.0), (uv - b3) * vec2(1.6, 1.0)) * 8.5);
	col += accent_magenta.rgb * g1 * 0.26;
	col += accent_cyan.rgb * g2 * 0.24;
	col += accent_violet.rgb * g3 * 0.22;

	// 3. 底部透视赛博地板网格 + 霓虹地平线
	float horizon = 0.54;
	float horizon_glow = exp(-abs(uv.y - horizon) * 32.0);
	col += mix(accent_magenta.rgb, accent_cyan.rgb, uv.x) * horizon_glow * 0.22;

	if (uv.y > horizon) {
		float dy = max(uv.y - horizon, 0.004);
		float depth = 0.46 / dy;
		vec2 p_uv = vec2((uv.x - 0.5) * depth * 1.45, depth * 0.55 - t * 1.15);
		vec2 cell = abs(fract(p_uv * (grid_density * 0.25)) - 0.5);
		float line_x = 1.0 - smoothstep(0.455, 0.495, cell.x);
		float line_y = 1.0 - smoothstep(0.455, 0.495, cell.y);
		float grid_mask = clamp(max(line_x, line_y), 0.0, 1.0);
		float fade = smoothstep(0.0, 0.18, dy) * (1.0 - smoothstep(0.28, 0.52, dy) * 0.22);
		vec3 grid_col = mix(accent_magenta.rgb, accent_cyan.rgb, clamp(uv.x * 1.15, 0.0, 1.0));
		col += grid_col * grid_mask * fade * 0.32;
	}

	// 4. 漫画半调网点（Halftone Dots，集中于左上与右下角增强潮酷印刷感）
	vec2 dot_uv = uv * vec2(96.0, 54.0);
	vec2 dot_local = fract(dot_uv) - 0.5;
	float corner_a = smoothstep(0.55, 0.0, length(uv - vec2(0.06, 0.10)));
	float corner_b = smoothstep(0.52, 0.0, length(uv - vec2(0.95, 0.92)));
	float corner_w = max(corner_a, corner_b);
	float dot_r = corner_w * 0.34;
	float dot_mask = 1.0 - smoothstep(dot_r - 0.04, dot_r + 0.02, length(dot_local));
	col += mix(accent_magenta.rgb, accent_cyan.rgb, uv.x) * dot_mask * corner_w * 0.16;

	// 5. CRT 扫描线 + 极微弱胶片噪点
	float scan = sin(uv.y * 540.0 + t * 2.4) * 0.5 + 0.5;
	col *= mix(0.94, 1.02, scan);
	float grain = (hash21(uv * 512.0 + vec2(floor(TIME * 24.0))) - 0.5) * 0.026;
	col += vec3(grain);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}

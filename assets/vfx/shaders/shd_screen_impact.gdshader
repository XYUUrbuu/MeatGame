shader_type canvas_item;
// 全屏赛博动漫打击后处理 Shader：
// 1. RGB 色差分离脉冲（Chromatic Aberration，暴击/擦弹/奥义瞬间撕裂感）；
// 2. 径向空间折射冲击波环（Shockwave Ring，黑洞坍缩/天基炮/奥义真实扭曲背景像素）；
// 3. 瞬时高燃白青闪帧（Impact Flash）与 Fever Time 狂热霓虹燃边（Fever Rim Glow）。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float chroma_strength : hint_range(0.0, 0.04) = 0.0;
uniform vec2 shockwave_center = vec2(0.5, 0.5);
uniform float shockwave_radius : hint_range(0.0, 1.8) = 0.0;
uniform float shockwave_width : hint_range(0.01, 0.35) = 0.11;
uniform float shockwave_strength : hint_range(0.0, 0.12) = 0.0;
uniform float shockwave_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shockwave_color : source_color = vec4(0.35, 1.95, 2.35, 1.0);
uniform float flash_alpha : hint_range(0.0, 0.65) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float fever_glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (chroma_strength <= 0.0002 && shockwave_alpha <= 0.001 && flash_alpha <= 0.001 && fever_glow <= 0.001) {
		discard;
	}

	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);
	vec2 dir_c = uv - shockwave_center;
	vec2 aspect_vec = vec2(dir_c.x * aspect, dir_c.y);
	float dist = length(aspect_vec);
	vec2 norm_dir = dist > 0.0001 ? (dir_c / dist) : vec2(0.0);

	// 1. 径向空间扭曲冲击波偏移
	float ring_delta = dist - shockwave_radius;
	float ring_band = exp(-pow(ring_delta / max(shockwave_width, 0.01), 2.0) * 6.5) * shockwave_alpha;
	vec2 distort_uv = uv - norm_dir * (ring_band * shockwave_strength * sin(ring_delta * 26.0));

	// 2. RGB 三通道色差分离采样
	float ca = chroma_strength + ring_band * 0.012;
	vec2 ca_vec = (uv - vec2(0.5)) * ca;
	float r_ch = texture(screen_tex, clamp(distort_uv + ca_vec, vec2(0.001), vec2(0.999))).r;
	float g_ch = texture(screen_tex, clamp(distort_uv, vec2(0.001), vec2(0.999))).g;
	float b_ch = texture(screen_tex, clamp(distort_uv - ca_vec, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r_ch, g_ch, b_ch);

	// 3. 冲击波霓虹亮边高光
	float rim = smoothstep(0.32, 0.95, ring_band);
	col += shockwave_color.rgb * rim * 0.42;

	// 4. Fever Time 狂热模式四角炽金/品红脉冲燃边（中心完全透明绝不遮挡弹幕）
	if (fever_glow > 0.001) {
		vec2 edge_d = abs(uv - vec2(0.5)) * 2.0;
		float edge_mask = smoothstep(0.66, 1.04, max(edge_d.x, edge_d.y));
		float pulse = 0.72 + 0.28 * sin(TIME * 9.5 + uv.x * 5.0 - uv.y * 4.0);
		vec3 fever_col = mix(vec3(1.0, 0.22, 0.62), vec3(1.0, 0.84, 0.22), 0.5 + 0.5 * sin(TIME * 4.0 + uv.x * 3.14));
		col += fever_col * edge_mask * pulse * fever_glow * 0.46;
	}

	// 5. 瞬时打击高光白闪
	col = mix(col, flash_color.rgb, clamp(flash_alpha, 0.0, 0.55));
	COLOR = vec4(col, 1.0);
}

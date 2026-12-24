shader_type canvas_item;
// W01【折叠机械太刀】次时代日漫 HDR 弧形刀光 Shader：
// 青白炽烈刃峰 + 绯红残焰拖尾 + 双层电弧裂纹 + 刀锋火星飞溅 + 锐利漫画黑边（Comic Ink Rim）。

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float arc_span_rad : hint_range(0.5, 4.5) = 2.58;
uniform float flip_dir : hint_range(-1.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.95, 2.45, 2.65, 1.0);
uniform vec4 mid_color : source_color = vec4(0.32, 1.88, 2.38, 1.0);
uniform vec4 edge_color : source_color = vec4(2.15, 0.28, 0.66, 1.0);
uniform vec4 spark_color : source_color = vec4(2.15, 1.72, 0.34, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	float half_span = arc_span_rad * 0.5;
	float angle = atan(p.y * sign(flip_dir == 0.0 ? 1.0 : flip_dir), p.x);
	float along = (angle + half_span) / max(arc_span_rad, 0.001);

	if (along < 0.0 || along > 1.0 || r > 1.0 || r < 0.22) {
		COLOR = vec4(0.0);
	} else {
		// 刀锋高速扫过前沿 + 后段锐利溶解拖尾
		float head = clamp(progress * 1.75, 0.0, 1.28);
		float tail = clamp((progress - 0.12) * 1.25, 0.0, 1.05);
		float head_mask = 1.0 - smoothstep(head - 0.13, head, along);
		float tail_mask = smoothstep(tail, tail + 0.36, along);
		float arc_taper = sin(clamp(along, 0.0, 1.0) * PI);
		float thickness = mix(0.08, 0.44, pow(arc_taper, 0.68)) * (1.0 - progress * 0.34);

		float outer_r = 0.95 - (1.0 - arc_taper) * 0.06;
		float inner_r = outer_r - thickness;
		float radial_band = smoothstep(inner_r - 0.035, inner_r + 0.075, r) * (1.0 - smoothstep(outer_r - 0.03, outer_r + 0.018, r));
		float radial_pos = clamp((r - inner_r) / max(thickness, 0.001), 0.0, 1.0);

		// 极坐标高速流纹 + 锯齿闪电纹
		vec2 noise_uv = vec2(along * 9.5 - progress * 6.0, r * 6.5);
		float n = value_noise(noise_uv) * 0.62 + value_noise(noise_uv * 2.4 + vec2(3.1, -1.7)) * 0.38;
		float streak_line = value_noise(vec2(along * 4.5 - progress * 5.2, r * 26.0));
		float arc_bolt = abs(radial_pos - (0.58 + 0.22 * sin(along * 24.0 - progress * 18.0) * (n - 0.45)));
		float lightning_ribbon = (1.0 - smoothstep(0.015, 0.065, arc_bolt)) * head_mask * tail_mask * radial_band;

		// 飞溅炽金火星微粒
		float spark_cell = hash21(floor(vec2(along * 34.0 - progress * 14.0, r * 26.0)));
		float sparks = smoothstep(0.935, 0.99, spark_cell) * head_mask * tail_mask * smoothstep(inner_r - 0.08, outer_r + 0.03, r);

		// 双层发光新月斩残影（次层滞后半拍偏移，营造高速连斩残影层次感）
		float echo_head = clamp((progress - 0.09) * 1.68, 0.0, 1.24);
		float echo_tail = clamp((progress - 0.24) * 1.18, 0.0, 1.02);
		float echo_head_mask = 1.0 - smoothstep(echo_head - 0.14, echo_head, along);
		float echo_tail_mask = smoothstep(echo_tail, echo_tail + 0.34, along);
		float echo_r_outer = outer_r - 0.11;
		float echo_r_inner = echo_r_outer - thickness * 0.62;
		float echo_band = smoothstep(echo_r_inner - 0.03, echo_r_inner + 0.05, r) * (1.0 - smoothstep(echo_r_outer - 0.025, echo_r_outer + 0.015, r));
		float afterimage_arc = echo_band * echo_head_mask * echo_tail_mask * (0.65 + 0.35 * n);

		float energy = radial_band * head_mask * tail_mask;
		float dissolve_cutoff = smoothstep(0.08, 0.95, progress) * 0.76 + (1.0 - radial_pos) * 0.30;
		float dissolved = smoothstep(dissolve_cutoff - 0.12, dissolve_cutoff + 0.08, n * 0.72 + streak_line * 0.28 + radial_pos * 0.44);
		float blade_core = smoothstep(0.70, 0.93, radial_pos) * head_mask * smoothstep(tail + 0.05, tail + 0.26, along);

		// 漫画外黑墨边（刀弧最外锋一丝暗线衬托极亮刃峰）
		float comic_ink = smoothstep(outer_r - 0.015, outer_r + 0.004, r) * (1.0 - smoothstep(outer_r + 0.004, outer_r + 0.024, r)) * head_mask * tail_mask;

		vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.16, 0.64, radial_pos));
		col = mix(col, edge_color.rgb * 0.95 + mid_color.rgb * 0.45, afterimage_arc * 0.48);
		col = mix(col, core_color.rgb, clamp(blade_core * 1.15 + lightning_ribbon * 0.85, 0.0, 1.0));
		col += spark_color.rgb * sparks * 1.25;
		col = mix(col, vec3(0.04, 0.02, 0.09), comic_ink * 0.75);

		float fade_out = 1.0 - smoothstep(0.78, 1.0, progress);
		float main_a = max(max(energy * dissolved * 0.72, blade_core * 0.92), max(lightning_ribbon * 0.84, max(sparks, comic_ink * 0.82)));
		float alpha = clamp(max(main_a, afterimage_arc * 0.46), 0.0, 0.92) * fade_out;
		COLOR = vec4(col, alpha);
	}
}

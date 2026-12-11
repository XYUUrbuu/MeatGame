shader_type canvas_item;
// 全屏极坐标日漫速度线 Shader（中心挖空保证角色与高危弹幕 100% 可读）。

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius : hint_range(0.1, 0.85) = 0.36;
uniform float outer_radius : hint_range(0.3, 1.5) = 0.92;
uniform float line_density : hint_range(16.0, 160.0) = 84.0;
uniform float scroll_speed : hint_range(1.0, 40.0) = 20.0;
uniform vec4 line_color : source_color = vec4(1.35, 1.95, 2.35, 1.0);
uniform vec4 accent_color : source_color = vec4(1.85, 2.25, 2.5, 1.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 centered = UV - vec2(0.5);
		float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);
		vec2 polar_xy = vec2(centered.x * aspect * 0.62, centered.y);
		float dist = length(polar_xy) * 1.45;
		float angle = atan(polar_xy.y, polar_xy.x);

		float stepped_t = floor(TIME * scroll_speed);
		float sector = floor((angle + PI) / TAU * line_density);
		float sector_f = fract((angle + PI) / TAU * line_density);

		float seed_a = hash12(vec2(sector, stepped_t));
		float seed_b = hash12(vec2(sector + 37.0, stepped_t * 0.5));
		float radial_jitter = mix(0.0, 0.22, seed_b);
		float radial_mask = smoothstep(inner_radius + radial_jitter, outer_radius, dist);

		float width = mix(0.08, 0.34, seed_a * intensity);
		float streak = 1.0 - smoothstep(0.0, width, abs(sector_f - 0.5));
		float gate = step(0.46 - intensity * 0.18, seed_a);

		float alpha = streak * gate * radial_mask * intensity * 0.82;
		vec3 rgb = mix(line_color.rgb, accent_color.rgb, step(0.78, seed_a));
		COLOR = vec4(rgb, alpha);
	}
}

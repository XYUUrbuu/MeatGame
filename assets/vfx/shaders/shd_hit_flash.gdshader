shader_type canvas_item;
// 统一角色与怪物材质：2.5px 深炭色赛璐璐外描边 + 状态预警染色 + 高对比全身爆红受击闪烁。
// 后续替换 res://assets/art/ 中的正式 2.5 头身赛璐璐 PNG（四周预留 >= 4px 透明边）即可直接复用。

uniform vec4 outline_color : source_color = vec4(0.08, 0.09, 0.13, 1.0);
uniform float outline_width : hint_range(0.0, 6.0) = 2.5;
uniform vec4 tint_color : source_color = vec4(1.4, 0.18, 0.28, 1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(2.15, 0.12, 0.10, 1.0);
uniform float flash_mix : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float in_bounds(vec2 uv) {
	return step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;

	if (base.a < 0.15 && outline_width > 0.01) {
		vec2 diag = px * 0.70710678;
		vec2 uv0 = UV + vec2(px.x, 0.0);
		vec2 uv1 = UV + vec2(-px.x, 0.0);
		vec2 uv2 = UV + vec2(0.0, px.y);
		vec2 uv3 = UV + vec2(0.0, -px.y);
		vec2 uv4 = UV + vec2(diag.x, diag.y);
		vec2 uv5 = UV + vec2(-diag.x, diag.y);
		vec2 uv6 = UV + vec2(diag.x, -diag.y);
		vec2 uv7 = UV + vec2(-diag.x, -diag.y);

		float max_a = 0.0;
		max_a = max(max_a, texture(TEXTURE, uv0).a * in_bounds(uv0));
		max_a = max(max_a, texture(TEXTURE, uv1).a * in_bounds(uv1));
		max_a = max(max_a, texture(TEXTURE, uv2).a * in_bounds(uv2));
		max_a = max(max_a, texture(TEXTURE, uv3).a * in_bounds(uv3));
		max_a = max(max_a, texture(TEXTURE, uv4).a * in_bounds(uv4));
		max_a = max(max_a, texture(TEXTURE, uv5).a * in_bounds(uv5));
		max_a = max(max_a, texture(TEXTURE, uv6).a * in_bounds(uv6));
		max_a = max(max_a, texture(TEXTURE, uv7).a * in_bounds(uv7));

		if (max_a >= 0.35) {
			vec3 edge_rgb = mix(outline_color.rgb, flash_color.rgb, flash_mix * 0.90);
			COLOR = vec4(edge_rgb, outline_color.a * v_modulate.a);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		vec3 rgb = base.rgb * v_modulate.rgb;
		rgb = mix(rgb, tint_color.rgb, tint_mix);
		// 全身受击炽红染色：保留 20% 原始明暗轮廓立体感，让整个受击剪影清晰爆红不糊屏
		float luma = clamp(dot(base.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
		vec3 hit_body = flash_color.rgb * mix(0.74, 1.16, luma);
		rgb = mix(rgb, hit_body, flash_mix);
		COLOR = vec4(rgb, base.a * v_modulate.a);
	}
}

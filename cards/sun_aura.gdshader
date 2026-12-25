shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

// 太阳牌的脚下日轮：外圈一道亮边，外围一圈木刻式的尖角光芒慢慢转
uniform vec4 tint : source_color = vec4(1.0, 0.81, 0.25, 1.0);
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * 0.35;
	float ring = smoothstep(0.035, 0.0, abs(r - 0.80));
	float ring2 = smoothstep(0.015, 0.0, abs(r - 0.70)) * 0.6;
	float k = a / 6.2831853 * 24.0;
	float tooth = abs(fract(k) - 0.5) * 2.0;
	float len = mod(floor(k), 2.0) < 0.5 ? 0.99 : 0.91; // 长短相间的光芒
	float ray = step(0.83, r) * step(r, mix(0.62, len, 1.0 - tooth)) * 0.8;
	float fill = smoothstep(0.80, 0.1, r) * 0.05 + smoothstep(0.45, 0.80, r) * step(r, 0.80) * 0.13;
	float v = ring + ring2 + ray + fill * (1.0 + pulse * 3.0);
	ALBEDO = tint.rgb * (0.9 + pulse * 1.2);
	ALPHA = clamp(v * (0.55 + 0.45 * pulse), 0.0, 1.0) * tint.a;
}

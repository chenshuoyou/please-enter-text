shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 静水：几圈细水纹慢慢往外走，外圈一道稳定的边（出了边就不减速）
uniform vec3 tint : source_color = vec3(0.55, 0.80, 0.86);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = fwidth(r);
	float a = atan(p.y, p.x);
	float f = fract(r * 3.2 - TIME * 0.55 + 0.02 * sin(a * 5.0 + TIME));
	float ln = smoothstep(0.05, 0.0, abs(f - 0.5) - 0.02) * (1.0 - r) * 0.8;
	float edge = smoothstep(w * 2.5, w, abs(r - 0.985));
	float al = max(max(ln, edge * 0.9), 0.13) * step(r, 1.0);
	ALBEDO = mix(tint, vec3(0.95, 1.0, 1.0), max(ln, edge) * 0.6);
	ALPHA = al;
}

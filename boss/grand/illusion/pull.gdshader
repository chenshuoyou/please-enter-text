shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 催眠漩涡：往中间收
uniform float roll = 0.0;
uniform float show = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), a = atan(p.y, p.x) / 6.2831853;
	float f = fract(a * 3.0 + log(max(r, 0.02)) * 1.1 + roll);
	float aw = clamp(0.012 / max(r, 0.03), 0.02, 0.4);
	float w = smoothstep(0.5 - aw, 0.5 + aw, abs(f - 0.5) * 2.0);
	vec3 c = mix(vec3(0.008, 0.006, 0.012), vec3(0.97), w);
	float al = mix(0.62, 0.40, w) * (1.0 - smoothstep(0.80, 1.0, r));
	ALBEDO = c;
	ALPHA = al * show;
}

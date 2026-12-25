shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
float h(vec2 p) { p = fract(p * vec2(123.3, 456.2)); p += dot(p, p + 45.3); return fract(p.x * p.y); }
void fragment() {
	float x = UV.x + sin(UV.y * 60.0 + TIME * 20.0) * 0.02;
	float k = floor(x * 5.0);
	vec3 c = k < 1.0 ? vec3(1.0, 0.29, 0.24) : (k < 2.0 ? vec3(1.0, 0.72, 0.18) : (k < 3.0 ? vec3(1.0, 1.0, 0.85) : (k < 4.0 ? vec3(0.31, 0.76, 0.42) : vec3(0.25, 0.62, 1.0))));
	float g = h(floor(UV * vec2(30.0, 420.0) + vec2(0.0, floor(TIME * 20.0) * 7.0)));
	ALBEDO = pow(c, vec3(2.2)) * 1.25;
	ALPHA = smoothstep(0.0, 0.05, x) * smoothstep(1.0, 0.95, x) * mix(0.72, 1.0, step(0.25, g));
}

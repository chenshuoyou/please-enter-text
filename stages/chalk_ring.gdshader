shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.5);
float h(vec2 p) { p = fract(p * vec2(123.3, 456.2)); p += dot(p, p + 45.3); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 p = (UV - 0.5) * 6.4;
	float a = atan(p.y, p.x);
	float r = length(p) + (n(vec2(a * 3.0, 1.0)) - 0.5) * 0.14;
	float grain = smoothstep(0.18, 0.6, n(p * 22.0));
	float ring = 1.0 - smoothstep(0.05, 0.11, abs(r - 3.0));
	float ring2 = (1.0 - smoothstep(0.03, 0.07, abs(r - 2.72))) * step(0.5, fract(a * 4.0 + TIME * 0.4));
	float fill = (1.0 - smoothstep(2.6, 3.0, r)) * 0.10;
	ALBEDO = tint;
	ALPHA = clamp((ring + ring2 * 0.8) * grain + fill, 0.0, 1.0);
}

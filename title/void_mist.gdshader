shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 tint : source_color;
uniform float seed = 0.0;
uniform float alpha = 0.2;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
// 每一层都转个角度，不然看得出方格
float fbm(vec2 p) { mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)); float s = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = m * p + 3.7; a *= 0.5; } return s; }
void fragment() {
	vec2 q = UV * vec2(4.4, 3.4) + vec2(TIME * 0.018 + seed, seed * 0.7);
	float f = fbm(q + fbm(q * 0.8 + TIME * 0.01) * 1.2);
	float e = smoothstep(0.0, 0.32, UV.y) * smoothstep(1.0, 0.68, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	ALBEDO = tint;
	ALPHA = smoothstep(0.38, 0.85, f) * e * alpha;
}

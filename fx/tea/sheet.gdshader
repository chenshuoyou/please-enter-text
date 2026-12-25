shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 泼出去的一片冰红茶：扇形往外甩，前沿是一条条水舌，落下来时破成洞
uniform float radius = 6.0;
uniform float tall = 1.6;
uniform float front = 0.0;  // 甩出去多远
uniform float life = 0.0;   // 破了多少
uniform float tongues = 9.0;
uniform float seed = 0.0;
uniform vec3 deep : source_color = vec3(0.36, 0.13, 0.03);
uniform vec3 mid : source_color = vec3(0.74, 0.33, 0.06);
uniform vec3 lite : source_color = vec3(1.0, 0.72, 0.26);
uniform vec3 foam : source_color = vec3(1.0, 0.95, 0.76);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	float r = mix(0.12, 1.0, UV.y) * radius * max(front, 0.05);
	float y = tall * sin(clamp(UV.y * 0.92 + 0.10, 0.0, 1.0) * PI) * front * (1.0 - life * 0.8);
	VERTEX = vec3(NORMAL.x * r, y + 0.08 + 0.12 * vn(vec2(UV.x * tongues * 2.0, UV.y * 4.0 + seed)), NORMAL.z * r);
}
void fragment() {
	float a = UV.x * tongues; float u = UV.y;
	float len = 0.60 + 0.40 * vn(vec2(a + seed, 1.0)) - 0.16 * vn(vec2(a * 3.0, 4.0));
	float hole = vn(vec2(a * 1.6, u * 6.0 - front * 2.0) + seed) * 0.7 + vn(vec2(a * 4.0, u * 13.0) + seed) * 0.3;
	if (u > len || hole < life * 1.15 - 0.10) discard;
	float s = vn(vec2(a * 3.2 + seed, u * 2.4 - front * 3.0));
	vec3 c = mix(deep, mid, step(0.34, s));
	c = mix(c, lite, step(0.62, s));
	c = mix(c, foam, step(len - 0.055, u));
	c = mix(c, foam, step(0.80, s) * step(0.35, u));
	c = mix(c, deep * 0.6, step(hole, life * 1.15 - 0.04) * step(0.05, life));
	ALBEDO = c;
	ALPHA = 0.97;
}

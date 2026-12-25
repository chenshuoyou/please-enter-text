shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 戳出去的一瞬间：绕着笔尖的一圈锥形速度线，往后刮，很快散掉
uniform float k = 0.0;
uniform float seed = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.96, 0.84);
uniform vec3 lead : source_color = vec3(0.13, 0.13, 0.16);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float ang = UV.x * 14.0;
	float n = noise(vec2(ang + seed, UV.y * 2.2 + k * 7.0));
	float cut = mix(0.40, 1.05, k) + (1.0 - UV.y) * 0.30; // UV.y 1 = 笔尖
	if (n < cut) discard;
	ALBEDO = n > cut + 0.10 ? hot : lead;
	ALPHA = 0.95;
}

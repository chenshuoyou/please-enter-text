shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 从地上那圈线里冲起来的一堵粉墙：底下密、顶上碎，冲起来以后从上往下散
uniform float k = 0.0;
uniform float seed = 0.0;
uniform vec3 main : source_color = vec3(0.957, 0.965, 0.933);
uniform vec3 deep : source_color = vec3(0.62, 0.70, 0.66);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float up = 1.0 - UV.y; float x = UV.x * 46.0;
	float n = noise(vec2(x, up * 1.6 - k * 4.0 + seed)) * 0.65 + noise(vec2(x * 2.7, up * 4.0 - k * 7.0 + seed)) * 0.35;
	float cut = up * 0.72 + k * k * 1.05;
	if (n < cut) discard;
	ALBEDO = n > cut + 0.13 ? main : deep;
	ALPHA = 0.94;
}

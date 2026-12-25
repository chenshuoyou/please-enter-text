shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 粉笔圆：像圆规一样从一点绕一圈画出来，有粉笔的颗粒和深浅；擦掉时一块块掉粉
uniform float size = 4.0;    // 平面边长的一半（米）
uniform float r = 3.0;
uniform float width = 0.20;
uniform float draw = 1.0;
uniform float erase = 0.0;
uniform float start = 0.0;
uniform float seed = 0.0;
uniform vec3 chalk : source_color = vec3(0.957, 0.965, 0.933);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * size;
	float a = fract((atan(p.y, p.x) - start) / 6.28318);
	float d = abs(length(p) - r - (noise(vec2(a * 40.0, seed)) - 0.5) * 0.07);
	float w = width * (0.6 + 0.55 * noise(vec2(a * 26.0, seed + 4.0)));
	if (a > draw || d > w) discard;
	float press = 1.0 - smoothstep(w * 0.4, w, d);
	float g = noise(wp.xz * 13.0) * 0.5 + noise(wp.xz * 37.0) * 0.5;
	if (press < g * 0.85 + erase * 1.1) discard;
	ALBEDO = chalk;
	ALPHA = 0.95;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 浪过之后地上的泡沫花边：花纹钉在地上不动，离浪越远越细，最后自己断开消失
uniform float fade = 1.0;
uniform float ring = 0.0;   // >0：圆形泡沫，值是当前半径
uniform vec3 foam : source_color = vec3(0.985, 0.955, 0.875);
uniform vec3 sea : source_color = vec3(0.17, 0.42, 0.66);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec2 cells(vec2 p, float t) {
	vec2 i = floor(p); vec2 f = fract(p); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 o = vec2(hash(i + g), hash(i + g + 31.7)); o = 0.5 + 0.38 * sin(t + 6.283 * o);
		float d = length(g + o - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return vec2(a, b - a);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float k; // 1 刚过 0 过了很久
	if (ring > 0.0) { float d = length(UV - 0.5) * 2.0; if (d > 1.0) discard; k = fade * (0.40 + 0.42 * d) * smoothstep(1.0, 0.86, d + noise(wp.xz * 1.3) * 0.12); }
	else { k = UV.x * fade; }
	// 先把坐标揉歪，再叠大小两层格子，缝才像撕开的泡沫而不是瓷砖
	vec2 w = wp.xz + vec2(noise(wp.xz * 1.7), noise(wp.xz * 1.7 + 9.0)) * 0.95 + vec2(noise(wp.xz * 5.0), noise(wp.xz * 5.0 + 5.0)) * 0.26;
	vec2 c = cells(w * vec2(0.62, 1.05), TIME * 0.7);
	vec2 c2 = cells(w * 2.1 + 4.0, TIME * 1.1);
	float brk = noise(wp.xz * 0.9 + 3.0);
	float a = step(c.y, (0.03 + 0.30 * k * k) * smoothstep(0.10, 0.55, brk + k * 0.7));
	a = max(a, step(c2.y, 0.10 * smoothstep(0.55, 0.95, k + brk * 0.3)));
	a = max(a, step(0.93 - 0.10 * brk, k));
	float wash = step(0.66 - 0.22 * brk, k) * 0.50; // 紧跟浪后面还有一层薄水
	if (a < 0.5 && wash < 0.1) discard;
	ALBEDO = a > 0.5 ? foam : sea;
	ALPHA = a > 0.5 ? smoothstep(0.0, 0.12, k) : wash;
}

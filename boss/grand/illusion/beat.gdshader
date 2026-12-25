shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一拍一换：橙色的那一半马上要翻脸，另一半是安全的。mode 0 一圈一圈 / 1 大风车
uniform int mode = 0;
uniform vec2 mid = vec2(0.0);
uniform float w = 3.0;      // 圈宽
uniform float n = 8.0;      // 几条臂
uniform float twist = 0.16;
uniform float rot = 0.0;
uniform float odd = 0.0;    // 这一拍危险的是单还是双
uniform float k = 0.0;
uniform float hit = 0.0;
uniform float show = 1.0;
uniform vec2 half_size = vec2(18.0, 13.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 d = wp.xz - mid;
	float r = length(d), a = atan(d.y, d.x) / 6.2831853;
	float u = mode == 0 ? r / w : a * n + r * twist + rot;
	float aw = mode == 0 ? 0.06 / w : 0.06 * n / (6.2831853 * max(r, 0.6));
	float f = fract(u);
	float bad = 1.0 - step(0.5, abs(mod(floor(u), 2.0) - odd));
	float edge = 1.0 - smoothstep(aw, aw * 2.2, min(f, 1.0 - f));
	// 底下晃眼的细纹：每圈斜着拧，看着像在转其实没动
	float tw = mode == 0 ? fract(a * floor(u + 1.0) * 14.0 + f * (mod(floor(u), 2.0) < 0.5 ? 1.2 : -1.2) + TIME * 0.12) : fract(r * 0.9 - TIME * 0.5 + f * 0.8);
	float thin = smoothstep(0.42, 0.50, abs(tw - 0.5) * 2.0) - smoothstep(0.92, 1.0, abs(tw - 0.5) * 2.0);
	vec3 white = vec3(0.98, 0.97, 0.94), ink = vec3(0.008, 0.006, 0.012), hot = vec3(1.0, 0.26, 0.08);
	vec3 c = mix(white, ink, thin * 0.22);
	float al = 0.42;
	float fill = 1.0 - smoothstep(k - 0.02, k, f);
	vec3 b = mix(ink, hot, fill * 0.95 + 0.05);
	float ba = 0.55 + 0.30 * fill;
	b = mix(b, ink, thin * 0.35);
	c = mix(c, b, bad);
	al = mix(al, ba, bad);
	c = mix(c, hot, edge);
	al = max(al, edge * 0.95);
	c = mix(c, mix(ink, white, thin), hit * bad);
	al = mix(al, 0.98, hit * bad);
	vec2 e = half_size - abs(wp.xz);
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0) * show * step(0.0, min(e.x, e.y));
}

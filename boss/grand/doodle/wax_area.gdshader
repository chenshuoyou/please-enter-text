shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 地上一大片蜡笔。kind 0：几条竖带子，各涂到各的进度；kind 1：框外面全涂满，框可以越收越小
uniform int kind = 0;
uniform vec4 box = vec4(0.0, 0.0, 10.0, 7.0); // 框：中心 xz、半宽、半深
uniform float x0 = -18.0;
uniform float band = 6.0;
uniform vec2 zr = vec2(-13.0, 2.0);
uniform float fill[6];
uniform vec3 col : source_color = vec3(0.6, 0.2, 0.7);
uniform float fade = 1.0;
varying vec3 wp;
float hs(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float ns(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec2 q = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	float st = ns(vec2(q.x * 0.55, q.y * 4.2)) * 0.6 + ns(vec2(q.x * 2.0, q.y * 12.0)) * 0.4;
	float cover = smoothstep(0.24, 0.50, st + (ns(p * 26.0) - 0.5) * 0.35);
	float on = 0.0;
	if (kind == 0) {
		float f = (p.x - x0) / band;
		int b = int(floor(f));
		if (b >= 0 && b < 6) {
			float u = fract(f);
			float k = (p.y - zr.x) / (zr.y - zr.x);
			// 一道一道来回涂下来
			float n = 9.0;
			float row = floor(k * n);
			float along = mod(row, 2.0) < 0.5 ? u : 1.0 - u;
			float edge = min(u, 1.0 - u) * band - 0.10 - ns(vec2(p.y * 1.7, float(b))) * 0.22;
			on = step((row + along) / n, fill[b]) * step(0.0, k) * step(k, 1.0) * smoothstep(0.0, 0.08, edge);
		}
	} else {
		float beat = floor(TIME * 7.0);
		vec2 d2 = abs(p - box.xy) - box.zw;
		float d = max(d2.x, d2.y) + (ns(p * 1.6 + beat) - 0.5) * 0.35;
		on = smoothstep(0.0, 0.08, d);
		cover = max(cover, 1.0 - smoothstep(0.10, 0.34, d)); // 贴着框的那一圈是实的，一眼看清边在哪
	}
	ALBEDO = col * mix(0.72, 1.05, st);
	ALPHA = on * mix(0.12, 0.92, cover) * fade;
}

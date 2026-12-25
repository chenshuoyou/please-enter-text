shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 赶稿：擂台变成一页漫画，斜着分成六格；一格一格画满速度线，然后撕掉
uniform float prog[6];
uniform float torn[6];
uniform vec2 half_size = vec2(18.0, 13.0);
uniform float show = 0.0;
uniform vec3 paper : source_color = vec3(0.98, 0.96, 0.92);
uniform vec3 ink : source_color = vec3(0.09, 0.07, 0.13);
uniform vec3 hot : source_color = vec3(1.0, 0.22, 0.40);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(float n) { return rnd1(n * 12.9898); }
float n1(float x, float s) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i + s), h(i + 1.0 + s), f); }
void fragment() {
	vec2 p = wp.xz;
	float dv = p.x * 0.075; // 中间那条斜缝
	bool low = p.y > dv;
	float a = low ? -5.5 - p.y * 0.20 : -6.0 + p.y * 0.18;
	float b = low ? 6.6 + p.y * 0.14 : 5.8 - p.y * 0.17;
	int c = p.x < a ? 0 : (p.x < b ? 1 : 2);
	int id = c + (low ? 3 : 0);
	float d = abs(p.y - dv);
	d = min(d, min(abs(p.x - a), abs(p.x - b)));
	d = min(d, min(half_size.x - abs(p.x), half_size.y - abs(p.y)));
	float gutter = 0.34;
	vec2 cen = vec2(c == 0 ? (-half_size.x + a) * 0.5 : (c == 1 ? (a + b) * 0.5 : (b + half_size.x) * 0.5), low ? 6.6 : -6.6);
	vec2 q = p - cen;
	float ang = atan(q.y, q.x) * 26.0;
	float k = prog[id];
	// 速度线从格子边往里画，k 越大离中心越近
	float reach = k * 5.2 * (0.45 + 0.75 * h(floor(ang) + float(id) * 7.0));
	float line = step(d, gutter + reach) * step(abs(fract(ang) - 0.5) * 2.0, 0.62 * (1.0 - d / max(gutter + reach, 0.01)) + 0.10) * step(0.001, k);
	vec2 dt = abs(fract(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p * 1.5) - 0.5);
	float dots = (1.0 - smoothstep(0.17, 0.22, length(dt))) * 0.10;
	vec3 col = mix(paper, ink, dots);
	col = mix(col, hot, sqrt(k) * 0.55);
	col = mix(col, ink, line);
	float frame = smoothstep(gutter, gutter + 0.04, d) * (1.0 - smoothstep(gutter + 0.20, gutter + 0.26, d));
	col = mix(col, ink, frame);
	float white = 1.0 - smoothstep(gutter - 0.03, gutter + 0.02, d);
	col = mix(col, vec3(1.0), white);
	// 撕掉：毛边 + 黑洞
	float jag = gutter + 0.35 + (n1((p.x + p.y * 0.4) * 1.7, 3.0) + n1((p.y - p.x * 0.3) * 1.9, 9.0) - 1.0) * 0.9;
	float t = torn[id];
	float gone = smoothstep(jag, jag + 0.05, d) * step(0.5, t);
	float fiber = smoothstep(jag - 0.22, jag - 0.17, d) * step(0.5, t) * (1.0 - gone);
	col = mix(col, vec3(1.0, 0.99, 0.96) * 0.93, fiber);
	vec2 g = abs(fract(p / 1.4) - 0.5);
	vec3 hole = ink * 0.45 + vec3(0.10, 0.05, 0.14) * (1.0 - smoothstep(0.02, 0.05, min(g.x, g.y)));
	hole = mix(hole, ink * 0.2, 1.0 - smoothstep(jag, jag + 1.5, d));
	col = mix(col, hole, gone);
	ALBEDO = col;
	float wipe = step(length(p) , show * 26.0);
	ALPHA = wipe;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 一条速度线：横着飞的黑白线，eyes=1 时中间是一双大特写的眼睛
uniform vec2 size = vec2(3.0, 20.0);
uniform float k = 0.0;     // 画到哪（沿长度）
uniform float fade = 1.0;
uniform float eyes = 0.0;
uniform float glare = 0.0; // 瞪大
uniform vec3 paper : source_color = vec3(0.99, 0.97, 0.93);
uniform vec3 ink : source_color = vec3(0.09, 0.07, 0.13);
uniform vec3 hot : source_color = vec3(1.0, 0.22, 0.40);
float h(float n) { return rnd1(n * 12.9898); }
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (UV.y - 0.5) * size.y);
	float row = floor(p.x * 5.0);
	float run = fract(UV.y * (1.5 + h(row) * 2.0) - TIME * (2.0 + 3.0 * h(row + 5.0)) + h(row + 9.0));
	float th = 0.5 * h(row + 3.0);
	float line = step(abs(fract(p.x * 5.0) - 0.5), 0.08 + th * 0.55) * step(run, 0.62);
	float mid = smoothstep(0.30, 0.95, abs(p.x) / (size.x * 0.5));
	line *= mix(step(0.55, h(row + 21.0)), 1.0, mid);
	vec3 col = mix(paper, ink, line);
	if (eyes > 0.5) {
		// 斜框：上下各一条粗墨线，中间两只眼
		vec2 e = vec2(p.y, -p.x); // 横过来
		e.x = abs(e.x) - 5.0;
		float open = 1.25 + glare * 0.75;
		float lid = e.y - 0.38 * e.x * 0.5; // 眼角往中间压：凶
		float eye = length(vec2(e.x / 3.0, e.y / open));
		float top = step(lid, open * 0.55);
		float w = (1.0 - smoothstep(0.97, 1.0, eye)) * top;
		float rimk = (1.0 - smoothstep(1.13, 1.17, eye)) * (1.0 - w);
		float pu = 1.0 - smoothstep(0.62 - glare * 0.25, 0.66 - glare * 0.25, length(vec2(e.x + 0.4, e.y * 1.05)));
		float ir = 1.0 - smoothstep(1.0, 1.05, length(vec2(e.x + 0.4, e.y)));
		float brow = step(abs(lid - open * 0.55 - 0.55), 0.30) * step(abs(e.x), 3.3);
		float zone = smoothstep(4.6, 3.6, length(vec2(e.x * 0.8, e.y * 1.3)));
		col = mix(col, paper, zone);
		col = mix(col, ink, max(rimk, brow));
		col = mix(col, vec3(1.0), w);
		col = mix(col, hot, ir * w);
		col = mix(col, ink, pu * w);
	}
	float ed = size.x * 0.5 - abs(p.x);
	col = mix(ink, col, step(0.16, ed));
	ALBEDO = col;
	ALPHA = step(UV.y, k) * fade;
}

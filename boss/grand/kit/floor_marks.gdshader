shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 贴地的几种图形。mode：0 带缺口的圈  1 表盘（只有指针指的那一格安全）  2 圈外全是危险  3 被擦白的一块地  4 棋盘格（一半格子危险）  5 投票：两半场  6 只剩一块岛没被擦
uniform int mode = 0;
uniform vec3 col : source_color = vec3(1.0, 0.35, 0.24);
uniform vec3 col2 : source_color = vec3(1.0, 0.95, 0.8);
uniform float r = 3.0;
uniform float w = 1.0;
uniform float gap_a = 0.0;
uniform float gap_h = 0.4;
uniform float k = 1.0;
uniform float fade = 1.0;
uniform float boom = 0.0;
uniform vec2 at = vec2(0.0);
uniform vec2 half_box = vec2(4.0);
varying vec2 p;
void vertex() { p = VERTEX.xz; }
float wrap_a(float a) { return abs(mod(a + 3.14159265, 6.2831853) - 3.14159265); }
float h1(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d = length(p);
	float a = atan(p.x, p.y);
	if (mode == 0) {
		float off = wrap_a(a - gap_a);
		float in_gap = gap_h > 0.0 ? smoothstep(-0.02, 0.02, gap_h - off) : 0.0;
		float wob = sin(a * 46.0) * 0.12;
		float e = abs(d - r - wob);
		float band = 1.0 - smoothstep(w * 0.5 - 0.08, w * 0.5, e);
		float core = 1.0 - smoothstep(w * 0.18, w * 0.24, e);
		float post = gap_h > 0.0 ? (1.0 - smoothstep(0.10, 0.18, abs(off - gap_h) * d)) * (1.0 - smoothstep(w * 0.7, w * 0.8, abs(d - r))) : 0.0;
		ALBEDO = mix(mix(col, col2, core), vec3(0.45, 1.0, 0.55), post);
		ALPHA = clamp(band * (1.0 - in_gap) + post, 0.0, 1.0) * fade * 0.95;
	} else if (mode == 1) {
		float off = wrap_a(a - gap_a);
		float safe = smoothstep(-0.012, 0.012, gap_h - off) * step(2.6, d);
		float seg = abs(fract(a / 6.2831853 * 12.0 + 0.5) - 0.5) / 12.0 * 6.2831853 * d;
		float tick = (1.0 - smoothstep(0.05, 0.12, seg)) * step(2.6, d);
		float hatch = step(0.5, fract((p.x + p.y) * 0.45));
		vec3 c = mix(col * mix(0.80, 1.0, hatch), col2, tick * 0.6);
		c = mix(c, vec3(1.0, 0.98, 0.9), boom);
		float edge = 1.0 - smoothstep(0.06, 0.14, abs(off - gap_h) * d);
		c = mix(c, vec3(0.45, 1.0, 0.55), edge);
		ALBEDO = c;
		ALPHA = clamp(mix(mix(0.12, 0.55, k) + tick * 0.2, 0.0, safe) + edge * step(2.6, d) + boom * 0.4 * (1.0 - safe), 0.0, 0.92) * fade;
	} else if (mode == 2) {
		float q = distance(p, at);
		float outk = smoothstep(r - 0.05, r + 0.05, q);
		float hatch = step(0.5, fract((p.x - p.y) * 0.32 - TIME * 0.6));
		float ring = 1.0 - smoothstep(0.10, 0.20, abs(q - r));
		ALBEDO = mix(col * mix(0.78, 1.0, hatch), col2, ring);
		ALPHA = clamp(outk * mix(0.30, 0.62, k) + ring, 0.0, 1.0) * fade;
	} else if (mode == 4) {
		vec2 c = floor((p + vec2(18.0, 13.0)) / half_box);
		float bad = step(0.5, abs(mod(c.x + c.y, 2.0) - gap_a));
		bad = 1.0 - bad;
		vec2 f = abs(fract((p + vec2(18.0, 13.0)) / half_box) - 0.5) * half_box;
		float edge = min(half_box.x * 0.5 - f.x, half_box.y * 0.5 - f.y);
		float line = 1.0 - smoothstep(0.08, 0.16, abs(edge - 0.22));
		float fill = step(0.0, k * max(half_box.x, half_box.y) * 0.5 - max(f.x, f.y));
		ALBEDO = mix(mix(col, col2, line), vec3(1.0, 0.98, 0.9), boom);
		ALPHA = bad * step(0.18, edge) * clamp(0.16 + 0.34 * fill + line * 0.7 + boom * 0.4, 0.0, 0.95) * fade;
	} else if (mode == 5) {
		float q = gap_a < 0.5 ? p.x : p.y;
		float s = q > 0.0 ? 1.0 : 0.0;
		float lose = 1.0 - step(0.5, abs(s - r)); // r 是输的那半场，-1 = 还没定
		float hatch = step(0.5, fract((p.x + p.y) * 0.32 - TIME * 0.7));
		vec3 c = s > 0.5 ? col2 : col;
		c = mix(c, vec3(0.93, 0.16, 0.20) * mix(0.8, 1.0, hatch), lose);
		c = mix(c, vec3(1.0, 0.98, 0.9), boom * lose);
		float mid = 1.0 - smoothstep(0.10, 0.18, abs(q));
		ALBEDO = mix(c, vec3(1.0), mid);
		ALPHA = clamp(mix(0.20, 0.30 + 0.32 * k, lose) + mid + boom * lose * 0.5, 0.0, 0.95) * fade;
	} else if (mode == 6) {
		float ang = atan(p.y - at.y, p.x - at.x);
		float q = distance(p, at) + sin(ang * 9.0) * 0.16 + sin(ang * 23.0) * 0.06;
		float q2 = distance(p, half_box);
		q = min(q - r, q2 - w);
		float outk = smoothstep(-0.05, 0.05, q);
		vec2 g = abs(fract(p * 0.8) - 0.5) / 0.8;
		float grid = 1.0 - smoothstep(0.02, 0.05, min(g.x, g.y));
		vec3 c = mix(vec3(0.95, 0.94, 0.91), vec3(0.72, 0.80, 0.90), grid * 0.55);
		float dash = (1.0 - smoothstep(0.09, 0.17, abs(q))) * step(0.3, fract(ang * 5.0 + TIME * 0.5));
		float swipe = step(abs(fract(p.y * 0.4) - 0.5) * 0.5 + (p.x + 18.0) / 36.0 * 0.6, k * 1.2);
		ALBEDO = mix(c, col, dash);
		ALPHA = max(outk * swipe * 0.96, dash) * fade;
	} else {
		vec2 wob = vec2(sin(p.y * 2.3) + sin(p.y * 5.1) * 0.5, sin(p.x * 2.0) + sin(p.x * 4.7) * 0.5) * 0.10;
		vec2 q = abs(p + wob) - half_box;
		float inside = -max(q.x, q.y);
		float wipe = (p.x + half_box.x) / (half_box.x * 2.0) * 0.7 + abs(fract(p.y * 0.55) - 0.5) * 0.6; // 来回擦出来的
		float on = step(wipe, k * 1.35) * smoothstep(0.0, 0.05, inside);
		vec2 g = abs(fract(p * 0.8) - 0.5) / 0.8;
		float grid = 1.0 - smoothstep(0.02, 0.05, min(g.x, g.y));
		float dash = (1.0 - smoothstep(0.05, 0.10, abs(inside - 0.12))) * step(0.35, fract((p.x + p.y) * 0.9));
		vec3 c = mix(vec3(0.95, 0.94, 0.91), vec3(0.72, 0.80, 0.90), grid * 0.55);
		c = mix(c, col, dash);
		float dust = step(0.985, h1(floor(p * 9.0))) * 0.5;
		ALBEDO = mix(c, col * 0.9, dust);
		ALPHA = max(on * 0.97, dash * 0.9 * step(0.0, inside)) * fade;
	}
}

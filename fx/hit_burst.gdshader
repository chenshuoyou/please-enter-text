shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// 命中的那一下。UV 的 +x 是力的方向：往前炸得远，往后只有一点点。全是硬边平涂，按画风换 style。
uniform int style = 0;
uniform float p = 0.0;      // 0→1 的寿命
uniform float seed = 0.0;
uniform float heavy = 0.0;  // 0 轻 0.5 中 1 重
uniform vec3 c1 : source_color = vec3(1.0, 0.95, 0.84); // 芯
uniform vec3 c2 : source_color = vec3(0.83, 0.07, 0.16); // 主色
uniform vec3 c3 : source_color = vec3(0.03, 0.02, 0.03); // 描边

float h1(float n) { return fract(sin(n * 12.9898 + 4.1) * 43758.5453); }
float h2(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float reach(float a) { return mix(0.34, 1.0, pow(cos(a) * 0.5 + 0.5, 2.2)); }
vec2 rot(vec2 v, float a) { float s = sin(a); float c = cos(a); return vec2(c * v.x - s * v.y, s * v.x + c * v.y); }

// 尖刺星：返回该角度的边界半径
float star(float a, float n, float deep) {
	float u = (a + PI) / TAU * n;
	float id = mod(floor(u), n);
	float l = abs(fract(u) * 2.0 - 1.0);
	float peak = mix(0.55, 1.0, h1(id + seed));
	return reach(a) * mix(peak, deep, l);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	q.y = -q.y;
	if (style == 5) { q = (floor(q * 15.0) + 0.5) / 15.0; }
	float r = length(q);
	float a = atan(q.y, q.x);
	float grow = mix(0.82, 1.0, smoothstep(0.0, 0.25, p));
	float gone = smoothstep(0.38, 1.0, p);
	vec3 col = c2;
	float al = 0.0;

	if (style == 0 || style == 5 || style == 7) {
		float n = mix(11.0, 17.0, heavy);
		float R = star(a, n, 0.36) * grow;
		float k = r / max(R, 0.01);
		if (style == 7) {
			// 套色网点：两块版错开一点点
			vec2 g = rot(q, 0.52) * 8.0;
			vec2 g2 = rot(q + vec2(0.05, -0.04), 1.05) * 8.0;
			float rad = 0.74 * (1.0 - k * 0.62) * (1.0 - gone);
			float d1 = step(length(fract(g) - 0.5), rad);
			float d2 = step(length(fract(g2) - 0.5), rad * 0.95);
			float solid = step(k, 0.42 * (1.0 - gone));
			al = step(k, 1.0) * max(max(d1, d2), solid);
			col = mix(mix(c2, c3, d2 * (1.0 - d1)), c2 * c3 * 1.2, d1 * d2);
			col = mix(col, c1, solid);
		} else {
			al = step(r, R) * step(gone * 1.08, k);
			col = k < 0.52 ? c1 : c2;
			if (style == 5) {
				vec2 px = floor((UV) * 30.0 * 0.5 + 0.01);
				col = k < 0.55 ? c1 : (mod(px.x + px.y, 2.0) < 0.5 ? c1 : c3);
				if (k > 0.70) { col = k > 0.86 ? c1 : c3; }
			} else if (R - r < 0.05 || (gone > 0.02 && k - gone * 1.08 < 0.10)) { col = c3; }
		}
	} else if (style == 1 || style == 4) {
		// 1 泼墨 / 4 浪沫：不规则团块加飞点
		float lob = style == 1 ? (vn(vec2(a * 3.2 + seed, 1.0)) * 0.55 + vn(vec2(a * 11.0 + seed, 3.0)) * 0.25 + 0.25) : (0.62 + 0.20 * abs(sin(a * 5.0 + seed)));
		float R = reach(a) * lob * grow;
		float hole = gone * R * 1.05;
		if (r < R && r > hole) {
			al = 1.0;
			if (style == 1) { col = r < R * 0.30 ? c2 : c3; }
			else { col = R - r < 0.045 || r - hole < 0.03 * step(0.02, gone) ? c3 : (r > R * 0.62 ? c1 : c2); }
		}
		for (int i = 0; i < 11; i++) {
			float f = float(i);
			float an = (h1(f + seed) - 0.5) * 2.2;
			float far = mix(0.35, 1.0, h1(f * 3.1 + seed)) * mix(0.55, 1.0, sqrt(p));
			vec2 c = vec2(cos(an), sin(an)) * far * mix(0.7, 1.0, cos(an));
			float rr = mix(0.025, 0.075, h1(f * 7.7 + seed)) * (1.0 - gone);
			vec2 d = rot(q - c, -an); d.x *= 0.55;
			float dd = length(d);
			if (dd < rr) { al = 1.0; col = style == 1 ? (i == 3 ? c2 : c3) : (dd > rr - 0.018 ? c3 : c1); }
		}
	} else if (style == 2 || style == 9 || style == 10 || style == 3) {
		// 2 方块 / 9 纸片三角 / 10 细胞 / 3 短笔触：一把碎块顺着力飞
		int n = int(mix(12.0, 22.0, heavy));
		for (int i = 0; i < n; i++) {
			float f = float(i);
			float an = (h1(f + seed) - 0.5) * (h1(f * 5.0 + seed) < 0.22 ? 5.6 : 2.0);
			float far = mix(0.16, 0.95, h1(f * 3.1 + seed)) * reach(an) * mix(0.62, 1.05, sqrt(p));
			vec2 c = vec2(cos(an), sin(an)) * far;
			float sz = mix(0.06, 0.15, h1(f * 7.7 + seed)) * (1.0 - gone * 0.95) * mix(1.25, 0.8, far);
			vec2 d = q - c;
			float s = 1.0;
			if (style == 2) { vec2 b = abs(d) / vec2(1.0, mix(0.55, 1.0, h1(f * 2.2))); s = max(b.x, b.y) - sz; }
			else if (style == 9) { d = rot(d, -an + p * 3.0 * (h1(f) - 0.5)); s = max(-d.x - sz * 0.6, abs(d.y) * 1.5 + d.x * 0.8 - sz * 0.8); }
			else if (style == 10) { s = length(d) - sz; }
			else { d = rot(d, -an); d.y += d.x * d.x * 1.6; sz *= 1.35; s = max(abs(d.x) - sz * 1.5, abs(d.y) - sz * 0.56 * (0.75 + 0.5 * vn(d * 30.0))); }
			if (s < 0.0) {
				al = 1.0;
				float pick = h1(f * 9.3 + seed);
				col = pick < 0.40 ? c2 : (pick < 0.75 ? c1 : (style == 3 ? c3 : mix(c2, c1, 0.5)));
				if (style != 3 && s > -0.018) { col = c3; }
				if (style == 10 && length(d) < sz * 0.32) { col = c3; }
			}
		}
	} else if (style == 6) {
		// 蜡笔、粉笔：一把粗糙的放射线
		int n = int(mix(9.0, 15.0, heavy));
		for (int i = 0; i < n; i++) {
			float f = float(i);
			float an = (f + 0.5) / float(n) * TAU - PI + (h1(f + seed) - 0.5) * 0.35;
			vec2 d = rot(q, -an);
			float R = reach(an) * mix(0.7, 1.0, h1(f * 3.0 + seed)) * grow;
			float w = mix(0.045, 0.085, h1(f * 5.0)) * (1.0 + heavy * 0.3);
			float wob = (vn(vec2(d.x * 9.0 + f, seed)) - 0.5) * 0.05;
			if (d.x > mix(0.16, R, gone) && d.x < R && abs(d.y + wob) < w && vn(q * 46.0 + seed) > 0.20) {
				al = 1.0;
				col = mod(f, 3.0) < 1.0 ? c1 : c2;
			}
		}
	} else if (style == 8) {
		// 等高线、错视：一圈圈往外推
		vec2 c = q - vec2(0.18 * p, 0.0);
		float rr = length(c * vec2(mix(1.25, 0.85, step(0.0, c.x)), 1.0)) + (vn(vec2(a * 1.6 + seed, r * 3.0)) - 0.5) * 0.16;
		float R = mix(0.55, 1.0, sqrt(p));
		float band = fract(rr * mix(5.0, 7.0, heavy) - p * 1.6);
		if (rr < R && rr > gone) {
			al = step(band, 0.42) * step(rr, R);
			col = rr < R * 0.45 ? c2 : c3;
			if (rr < 0.13 * (1.0 - gone)) { al = 1.0; col = c1; }
		}
	} else if (style == 11) {
		// 霓虹：细亮线加一圈光
		float g = 0.0; float g2 = 0.0;
		int n = int(mix(9.0, 14.0, heavy));
		for (int i = 0; i < n; i++) {
			float f = float(i);
			float an = (h1(f + seed) - 0.5) * (h1(f * 5.0 + seed) < 0.3 ? 6.0 : 1.9);
			vec2 d = rot(q, -an);
			float R = reach(an) * mix(0.55, 1.0, h1(f * 3.0 + seed));
			float s0 = mix(0.05, R, sqrt(p) * 0.85);
			float dx = max(s0 - d.x, d.x - R);
			float dist = length(vec2(max(dx, 0.0), d.y));
			float gl = 0.012 / (dist + 0.010) - 0.10;
			if (mod(f, 2.0) < 1.0) { g = max(g, gl); } else { g2 = max(g2, gl); }
		}
		float ring = 0.010 / (abs(r - mix(0.2, 0.62, sqrt(p))) + 0.010) - 0.12;
		g = max(g, ring);
		float core = smoothstep(0.26, 0.0, r) * (1.0 - smoothstep(0.0, 0.4, p));
		float tot = clamp(max(max(g, g2), core * 1.4), 0.0, 1.0);
		col = mix(g > g2 ? c2 : c3, c1, smoothstep(0.55, 1.0, max(tot, core)));
		col *= 1.5;
		al = tot * (1.0 - gone) * smoothstep(1.0, 0.85, r);
	} else if (style == 13) {
		// 打实的一下：一把长短不齐的光针顺着力飞，中间一颗白芯，不描边
		int n = int(mix(8.0, 14.0, heavy));
		float far = mix(0.55, 1.0, sqrt(min(p * 2.2, 1.0)));
		for (int i = 0; i < n; i++) {
			float f = float(i);
			bool back = h1(f * 5.0 + seed) < 0.30;
			float an = back ? h1(f * 2.3 + seed) * TAU : (h1(f + seed) - 0.5) * 1.7;
			vec2 d = rot(q, -an);
			float R = (back ? 0.46 : 1.0) * mix(0.50, 1.0, h1(f * 3.0 + seed)) * far;
			float s0 = R * gone * 0.96;
			float u = (d.x - s0) / max(R - s0, 0.001);
			if (u > 0.0 && u < 1.0) {
				float w = mix(0.030, 0.062, h1(f * 7.0 + seed)) * (0.8 + heavy * 0.5) * (1.0 - u) * smoothstep(0.0, 0.18, u + 0.05) * (1.0 - gone * 0.5);
				float e = abs(d.y);
				if (e < w && al < 2.0) { al = e < w * 0.55 ? 2.0 : max(al, 1.0); col = e < w * 0.55 ? c1 * 1.4 : c2; }
			}
		}
		al = min(al, 1.0);
		float cr = 0.21 * (1.0 - smoothstep(0.05, 0.55, p));
		if (r < cr) { al = 1.0; col = r < cr * 0.72 ? c1 * 1.5 : c2; }
		float ring = mix(0.16, 0.60, sqrt(p));
		if (abs(r - ring) < 0.018 * (1.0 - p) && a > -1.9 && a < 1.9) { al = 1.0; col = c1 * 1.2; }
	} else {
		// 12 柔光：没有线，只有一团往前推的光
		float R = reach(a) * mix(0.75, 1.0, sqrt(p));
		float k = r / R;
		float wave = exp(-pow((k - mix(0.25, 0.85, p)) * 4.0, 2.0));
		col = mix(c1, c2, smoothstep(0.1, 0.7, k));
		al = clamp(smoothstep(1.0, 0.0, k) * (1.0 - p) * 1.35 + wave * 0.55 * (1.0 - gone), 0.0, 1.0) * smoothstep(1.0, 0.8, k);
	}
	if (al < 0.01) { discard; }
	ALBEDO = col;
	ALPHA = al;
}

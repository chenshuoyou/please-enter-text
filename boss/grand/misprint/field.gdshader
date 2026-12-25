shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 地上的三色套印：每种墨各印各的花样，三种都盖到的地方发黑——只有黑的地方要命
uniform vec4 pat[3];   // 种类 周期 宽度 相位
uniform vec2 org[3];   // 方向或圆心
uniform float cov[3];  // 这一版刷到哪了
uniform vec4 cir[12];  // 每种墨四个圆 x z r
uniform vec4 rct[6];   // 每种墨两条轨道
uniform float half_w = 1.5;
uniform float press[4]; // 每组圆压下去的闪
uniform float slam = 0.0; // 整版压下去
uniform float ready = 0.0; // 快压了：黑块描一圈
uniform float fade = 1.0;
uniform vec2 half_size = vec2(18.0, 13.0);
const vec3 INK[3] = { vec3(1.0, 0.09, 0.16), vec3(1.0, 0.64, 0.047), vec3(0.022, 0.147, 0.508) };
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / max(dot(e, e), 0.001), 0.0, 1.0)); }
float band(float v, float per, float duty) { float f = fract(v); return (min(f, duty - f)) * per; } // 正 = 在墨里，单位米
float field(int i, vec2 p) {
	int k = int(pat[i].x + 0.5);
	float per = pat[i].y, duty = pat[i].z, ph = pat[i].w;
	if (k == 1) return band(dot(p, org[i]) / per + ph, per, duty);
	if (k == 2) return band(length(p - org[i]) / per + ph, per, duty);
	if (k == 3) { vec2 q = p - org[i]; return band(atan(q.y, q.x) / 6.2831853 * per + ph, max(length(q), 0.5) * 6.2831853 / per, duty); }
	if (k == 4) { float c = cos(ph), s = sin(ph); vec2 q = mat2(vec2(c, s), vec2(-s, c)) * (p - org[i]) / per; return duty * per - length(fract(q + 0.5) - 0.5) * per; }
	return -9.0;
}
void fragment() {
	vec2 p = wp.xz;
	vec3 c = vec3(1.0);
	float all = 9.0, any = 0.0, group = 0.0, gp = 0.0;
	float aw = max(fwidth(p.x), fwidth(p.y)) * 1.2;
	for (int i = 0; i < 3; i++) {
		float d = field(i, p);
		if ((p.x + half_size.x) / (half_size.x * 2.0) > cov[i]) d = -9.0;
		all = min(all, d);
		for (int j = 0; j < 4; j++) d = max(d, cir[i * 4 + j].z - distance(p, cir[i * 4 + j].xy));
		for (int j = 0; j < 2; j++) if (rct[i * 2 + j] != vec4(0.0)) d = max(d, half_w - seg(p, rct[i * 2 + j].xy, rct[i * 2 + j].zw));
		float m = smoothstep(-aw, aw, d);
		// 油墨颗粒：里面不是死平的一块
		float g = fract(sin(dot(floor(p * 14.0) + float(i) * 7.0, vec2(12.9898, 78.233))) * 43758.5453);
		m *= 0.90 + 0.10 * step(0.12, g);
		c *= mix(vec3(1.0), INK[i], m);
		any = max(any, m);
	}
	float zone = all;
	for (int j = 0; j < 4; j++) {
		float d = 9.0;
		for (int i = 0; i < 3; i++) d = min(d, cir[i * 4 + j].z - distance(p, cir[i * 4 + j].xy));
		zone = max(zone, d);
		gp = max(gp, press[j] * smoothstep(-aw, aw, d));
	}
	float black = smoothstep(-aw, aw, zone);
	// 不疼的颜色往浅里退，黑的才跳得出来
	c = mix(c, vec3(0.95, 0.91, 0.80), (0.30 + 0.38 * ready) * (1.0 - black));
	float edge = black * (1.0 - smoothstep(0.12, 0.12 + aw * 2.0, zone));
	c = mix(c, vec3(0.012, 0.008, 0.02), black);
	c = mix(c, vec3(1.0, 0.09, 0.16), edge * ready);
	float hit = max(gp, slam * smoothstep(-aw, aw, all));
	c = mix(c, vec3(1.0, 0.95, 0.85), hit);
	ALBEDO = mix(vec3(0.95, 0.91, 0.80), c, any);
	ALPHA = clamp(any * 0.94, 0.0, 1.0) * fade * step(abs(p.x), half_size.x) * step(abs(p.y), half_size.y);
}

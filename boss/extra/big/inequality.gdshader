shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 数学课本·不等式：坐标轴、曲线，曲线一侧从线边往外涂满，满了就炸
uniform int kind = 0;
uniform vec2 org = vec2(0.0);
uniform float flip = 1.0;
uniform float k = 0.0; // 涂到哪了 0~1
uniform float draw = 0.0; // 曲线画出来多少
uniform float boom = 0.0;
uniform float fade = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.18, 0.29);
uniform vec3 chalk : source_color = vec3(1.0, 0.96, 0.86);
varying vec3 wp;
float hs(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float ns(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 大于 0 的一边会炸
float f(vec2 p) {
	if (kind == 0) return p.y - 3.0 * sin(p.x * 0.62);
	if (kind == 1) return abs(p.x) * 0.9 - 3.0 - p.y;
	if (kind == 2) return length(p) - 4.2;
	if (kind == 3) return sign(p.x * p.y) * min(abs(p.x), abs(p.y));
	if (kind == 4) return p.y - p.x * p.x * 0.16 + 3.0;
	return sin(p.x * 0.72) * sin(p.y * 0.72) * 2.2;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(wp.x - org.x, -(wp.z - org.y));
	vec2 e = vec2(0.02, 0.0);
	float v = f(p) * flip;
	float g = max(length(vec2(f(p + e.xy) - f(p - e.xy), f(p + e.yx) - f(p - e.yx)) / 0.04), 0.35);
	float d = v / g; // 离曲线大概多少米
	float grain = ns(p * 9.0) * 0.5 + ns(p * 23.0) * 0.5;
	float in_ = smoothstep(0.0, 0.05, d);
	float reach = k * 26.0;
	float fill = in_ * (1.0 - smoothstep(reach - 0.6, reach, d + grain * 0.8));
	float hatch = smoothstep(0.35, 0.65, ns(vec2((p.x + p.y) * 3.2, (p.x - p.y) * 0.35)));
	float a = fill * mix(0.20, 0.42, hatch);
	vec3 c = tint;
	a = mix(a, in_ * mix(0.55, 0.95, hatch), boom);
	c = mix(c, vec3(1.0, 0.95, 0.86), boom * 0.75);
	// 坐标轴和刻度
	float far = step(max(abs(p.x), abs(p.y)), draw * 30.0);
	float ax = min(abs(p.x), abs(p.y));
	float tick = min(abs(fract(p.x * 0.5 + 0.5) - 0.5) * 2.0 + step(0.22, abs(p.y)) * 9.0, abs(fract(p.y * 0.5 + 0.5) - 0.5) * 2.0 + step(0.22, abs(p.x)) * 9.0);
	float ink = max((1.0 - smoothstep(0.03, 0.07, ax)) * 0.85, (1.0 - smoothstep(0.03, 0.07, tick)) * 0.85);
	// 曲线
	float shown = step(p.x, mix(-32.0, 32.0, draw));
	ink = max(ink, (1.0 - smoothstep(0.10, 0.17, abs(d))) * shown);
	ink *= far * smoothstep(0.12, 0.42, grain + 0.18);
	// 粉笔线外面压一圈深色，浅色地上也看得见
	float rim = max((1.0 - smoothstep(0.17, 0.30, abs(d))) * shown, (1.0 - smoothstep(0.07, 0.15, ax)) * 0.6) * far;
	c = mix(c, vec3(0.07, 0.06, 0.09), rim * 0.8);
	a = max(a, rim * 0.7);
	ALBEDO = mix(c, chalk, ink);
	ALPHA = max(a, ink) * fade;
}

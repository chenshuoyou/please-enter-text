shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 智者的地面大招，一张圆盘几种画法：0 扫过的面积 1 引力井 2 时钟 3 坐标网 4 冲击圈 5 磁力线 6 黑板圆
uniform int mode = 0;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.2);
uniform vec3 deep : source_color = vec3(0.12, 0.08, 0.16);
uniform float k = 0.0;           // 进度 0~1
uniform float fade = 1.0;
uniform float radius = 8.0;      // 米
uniform float half_ang = 1.2;    // 扇形半角
uniform float inner = 0.0;       // 0~1
uniform float t0 = 0.0;
float band(float d, float w) { float f = fwidth(d); return 1.0 - smoothstep(w - f, w + f, abs(d)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;     // 朝前是 +y（世界里节点的 +Z）
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.x, p.y);
	vec3 c = tint; float al = 0.0;
	float t = TIME - t0;
	if (mode == 0) {             // 从 -half 扫到 +half，扫过的地方一条条矩形铺满（积分）
		float cur = mix(-half_ang, half_ang, min(k, 1.0));
		float in_a = step(-half_ang, a) * step(a, cur) * step(inner, r);
		float lag = clamp((cur - a) / (half_ang * 1.6), 0.0, 1.0);
		float bars = step(0.5, fract(a * 9.0));
		float edge = band(r - 0.975, 0.02) + band(r - inner, 0.012);
		float lead = 1.0 - smoothstep(0.0, 0.16, cur - a);
		c = mix(tint, vec3(1.0, 0.98, 0.9), max(lead * 0.9, clamp(edge, 0.0, 1.0) * 0.7));
		c = mix(c, deep, (1.0 - bars) * 0.55 * (1.0 - lead));
		al = in_a * mix(0.92, 0.0, floor(pow(lag, 1.3) * 5.0) / 5.0) * (0.35 + 0.65 * smoothstep(inner, 1.0, r));
		al = max(al, in_a * clamp(edge, 0.0, 1.0) * (1.0 - lag));
	} else if (mode == 1) {      // 往里卷的空间网
		float well = 1.0 / (r + 0.18);
		float rr = r * 7.0 + t * 2.4;
		float swirl = a + well * 0.55 + t * 0.7;
		float rings = band(fract(rr * 0.7) - 0.5, 0.020);
		float arms = band(fract(swirl * 10.0 / 6.28318) - 0.5, 0.026 + 0.018 * (1.0 - r));
		float ln = clamp(rings + arms, 0.0, 1.0);
		float dk = floor((1.0 - r) * 5.0 + 0.5) / 5.0;
		c = mix(deep, tint, ln);
		al = max(ln * (0.30 + 0.55 * (1.0 - r)), 0.08 + 0.72 * dk * dk + 0.12 * dk) * smoothstep(1.0, 0.985, r); // 越靠中心越黑，外圈只剩细线
		c = mix(c, vec3(1.0), band(r - 0.985, 0.012));
	} else if (mode == 2) {      // 走得越来越慢的钟（k 直接当秒数用）
		t = k;
		float tick = band(fract(a / 6.28318 * 12.0 + 0.5) - 0.5, 0.05) * step(0.82, r) * step(r, 0.95);
		tick += band(fract(a / 6.28318 * 60.0 + 0.5) - 0.5, 0.12) * step(0.89, r) * step(r, 0.95);
		float slow = 6.0 * log(1.0 + t * 1.6);
		float a1 = slow; float a2 = slow * 0.2 + 1.0;
		vec2 h1 = vec2(sin(a1), cos(a1)); vec2 h2 = vec2(sin(a2), cos(a2));
		float hd1 = step(abs(dot(p, vec2(h1.y, -h1.x))), 0.018) * step(0.0, dot(p, h1)) * step(dot(p, h1), 0.78);
		float hd2 = step(abs(dot(p, vec2(h2.y, -h2.x))), 0.032) * step(0.0, dot(p, h2)) * step(dot(p, h2), 0.5);
		float trail = (1.0 - fract((a1 - a) / 6.28318)) * 0.0 + smoothstep(0.75, 1.0, 1.0 - fract((a1 - a) / 6.28318)) * step(r, 0.78);
		float rim = band(r - 0.975, 0.018) + band(r - 0.8, 0.006);
		float ripple = band(fract(r * 4.0 - t * 0.35) - 0.5, 0.035) * step(r, 0.8);
		float ln = clamp(tick + hd1 + hd2 + rim + ripple * 0.35 + step(r, 0.05), 0.0, 1.0);
		c = mix(deep, tint, clamp(ln + trail * 0.45, 0.0, 1.0));
		c = mix(c, vec3(1.0), clamp(hd1 + hd2 + step(r, 0.05), 0.0, 1.0));
		al = max(ln, 0.52) * smoothstep(1.0, 0.99, r);
	} else if (mode == 3) {      // 坐标网，从原点往外长
		vec2 m = p * radius;
		float g = max(band(fract(m.x / 2.0 + 0.5) - 0.5, 0.018), band(fract(m.y / 2.0 + 0.5) - 0.5, 0.018));
		float ax = max(step(abs(m.x), 0.10), step(abs(m.y), 0.10));
		float tk = max(step(abs(m.x), 0.32) * band(fract(m.y / 2.0 + 0.5) - 0.5, 0.03), step(abs(m.y), 0.32) * band(fract(m.x / 2.0 + 0.5) - 0.5, 0.03));
		float cr = band(m.x - 2.4 * sin(m.y * 0.55), 0.09);
		float on = step(max(abs(p.x), abs(p.y)), k * 1.1) * step(max(abs(p.x), abs(p.y)), 0.72);
		c = mix(tint, vec3(1.0), clamp(ax + tk, 0.0, 1.0) * 0.8);
		c = mix(c, vec3(1.0, 0.78, 0.2), cr);
		al = on * max(max(g * 0.55, max(ax, tk) * 0.95), max(cr * 0.9, 0.10));
	} else if (mode == 4) {      // 冲出去的圈：前沿亮，后面拖着几层
		float f = k;
		float d = f - r;
		float bodyr = step(0.0, d) * (1.0 - smoothstep(0.0, 0.42, d));
		float st = floor(bodyr * 4.0 + 0.5) / 4.0;
		c = mix(tint, vec3(1.0, 0.98, 0.92), step(d, 0.035) * step(0.0, d));
		c = mix(deep, c, step(0.35, st));
		float spk = step(0.35, fract(a * 11.0 / 3.14159 + sin(r * 20.0) * 0.12));
		al = st * mix(spk, 1.0, step(d, 0.13)) * (1.0 - smoothstep(0.7, 1.0, k));
	} else if (mode == 5) {      // 磁力线，一直在流
		vec2 q = p * vec2(1.0, 1.0);
		float s = abs(q.x) / max(dot(q, q), 0.002);
		float ln = band(fract(log(s + 0.001) * 3.2) - 0.5, 0.07);
		float flow = step(0.42, fract(atan(q.y, q.x) * 3.0 + t * 1.8));
		c = mix(tint, vec3(1.0), ln * flow * 0.7);
		al = ln * mix(0.35, 1.0, flow) * smoothstep(1.0, 0.9, r) * step(r, k * 1.05);
		al = max(al, 0.16 * step(r, k));
	} else {                     // 纸页圆
		c = tint; al = 0.8 * smoothstep(1.0, 0.99, r);
	}
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0) * fade;
}

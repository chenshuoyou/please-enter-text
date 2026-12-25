shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// kind 0 贴地冲击环  1 立起来的一圈火苗  2 声浪壳  3 地上的影子圈  4 烧着的扇面  5 烧着的一滩
#include "res://fx/hero/light.gdshaderinc"
uniform int kind = 0;
uniform float progress = 0.0;
uniform float half_angle = 3.2;
uniform float thick = 0.34;
uniform float cells = 13.0;

void fragment() {
	vec3 col = pal[2];
	float a = 0.0;
	float p = progress;
	float t = beat(TIME);
	if (kind == 0) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float an = atan(q.y, q.x);
		if (abs(an) > half_angle || r > 1.0) { discard; }
		float a01 = an / TAU + 0.5;
		float d = 0.985 + (noise(vec2(a01 * 34.0, seed)) - 0.5) * 0.03 - r;
		if (d < 0.0) { discard; }
		// 往圆心甩出来的一道道尖，越到后面越细
		float ray = noise(vec2(a01 * 110.0, seed)) * 0.55 + noise(vec2(a01 * 38.0, seed + 3.0)) * 0.45;
		float w = thick * (0.25 + 1.15 * ray * ray * 1.6) * (1.0 - smoothstep(0.20, 1.0, p)) + 0.004;
		if (half_angle < 3.15) { w *= 1.0 - smoothstep(half_angle - 0.22, half_angle, abs(an)); }
		float k = 1.0 - d / w;
		if (k < 0.0) { discard; }
		a = 1.0;
		col = d < 0.010 ? pal[0] : bands(k * (1.05 - p * 0.45));
		if (k < 0.07) { col = pal[0]; }
	} else if (kind == 1) {
		float u = UV.x * cells;
		float h = (1.0 - UV.y) / max(smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.30, 1.0, p) * 0.75), 0.02);
		if (h > 1.05) { discard; }
		float f = -1.0;
		for (int c = -1; c <= 1; c++) {
			float cell = floor(u) + float(c);
			float sd = hash(vec2(mod(cell, cells), seed));
			f = max(f, flame(vec2((fract(u) - 0.5 - float(c)) * 1.45, h / mix(0.62, 1.0, sd)), sd * 9.0, t + sd));
		}
		f -= smoothstep(0.35, 1.0, p) * 0.26;
		if (f < 0.0) { discard; }
		a = 1.0;
		float k = f / 0.26 + (0.42 - h) * 0.6 - p * 0.30;
		if (k > mix(2.6, 0.35, smoothstep(0.55, 1.0, p))) { discard; }
		col = f < 0.036 ? pal[0] : bands(clamp(k, 0.0, 1.0));
	} else if (kind == 2) {
		float x = abs(UV.x - 0.5) * 2.0;                    // 两边收尖
		float y = UV.y;                                      // 0 下 1 上
		float side = half_angle > 3.15 ? 1.0 : 1.0 - smoothstep(0.55, 1.0, x + (noise(vec2(y * 7.0, seed)) - 0.5) * 0.25);
		float line = noise(vec2(UV.x * 5.0 + seed, y * 15.0));
		float gone = smoothstep(0.30, 1.0, p);
		float keep = step(0.42 + gone * 0.5, line + (y - 0.4) * 0.35) * step(0.10, y);
		float rim = smoothstep(0.86, 0.88, y);
		a = max(keep * 0.92, rim * (1.0 - gone)) * step(0.35, side);
		col = bands(clamp((line - 0.40 - gone * 0.4) * 2.6 + rim * 0.9, 0.0, 1.0));
		if (y > 0.97 || (side < 0.42 && y > 0.5)) { col = pal[0]; }
	} else if (kind == 4) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float an = atan(q.y, q.x);
		float st = noise(vec2(an * 9.0 + seed, r * 3.2 - t * 5.0)) * 0.6 + noise(vec2(an * 24.0 - seed, r * 6.0 - t * 9.0)) * 0.4;
		float f = min((half_angle - abs(an)) * (0.35 + r) * 2.4, (0.99 - r) * 2.2) - (1.0 - st) * 0.24;
		if (f < 0.0) { discard; }
		a = 1.0;
		col = f < 0.030 ? pal[0] : bands(clamp(f * 0.9 + (st - 0.5) * 0.95 + (0.6 - r) * 0.35, 0.0, 0.90));
		if (st < 0.30 && f > 0.05) { discard; }          // 撕开的口子，看得见地面
	} else if (kind == 5) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float an = atan(q.y, q.x);
		float ed = 0.90 + (noise(vec2(an * 3.0 + seed, 1.0)) - 0.5) * 0.18 + (noise(vec2(an * 9.0, t * 3.0 + seed)) - 0.5) * 0.10;
		float f = ed * p - r;
		if (f < 0.0) { discard; }
		float st = noise(q * 3.4 + vec2(seed, t * 1.6));
		a = 1.0;
		col = f < 0.035 ? pal[0] : (f < 0.10 ? pal[3] : (st > 0.62 ? pal[2] : (st > 0.34 ? pal[1] : pal[0])));
	} else {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float lead = smoothstep(0.92, 0.94, r) * (1.0 - smoothstep(0.985, 1.0, r));
		a = (1.0 - smoothstep(0.55, 1.0, r)) * (mode == 0 ? 0.42 : 0.0) * p;
		col = mix(vec3(0.04, 0.03, 0.05), r > 0.968 ? pal[0] : pal[3], step(0.5, lead));
		a = max(a, lead * p);
	}
	a = finish(a, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 挥击刀光。UV.x 沿挥动方向 0→1，UV.y 从内圈到外圈。
// 最外沿一道烫白的刃光，里面是顺着刀走的风纹，越往里越透；刀头先走，尾巴追上来吹散。
#include "res://fx/hero/light.gdshaderinc"
uniform float progress = 0.0;
uniform float heavy = 0.0;
uniform float tilt = 0.30;   // 起手高、收手低
uniform float bow = 0.22;    // 弧面中间拱起
uniform float thick = 1.0;
uniform float rough = 0.10;  // 外沿抖不抖
uniform float teeth = 0.0;   // 电锯
uniform float lines = 14.0;  // 风纹多密
uniform float hair = 0.0;    // 快刀：里侧多两道发丝细线
uniform float ball = 0.0;    // 链锤：刀头是一颗烫球
uniform float chalk = 0.0;

void vertex() {
	float u = UV.x;
	VERTEX.y += tilt * (0.55 - u) * (0.35 + 0.65 * UV.y) + bow * sin(UV.y * 3.14159) * (0.3 + 0.7 * sin(u * 3.14159));
}

void fragment() {
	float t = UV.x;
	float v = UV.y;
	float head = min(progress * 2.6, 1.0);
	float tail = clamp((progress - 0.34) / 0.66, 0.0, 1.0);
	tail = tail * tail * (3.0 - 2.0 * tail);
	if (t > head) { discard; }
	float along = t / max(head, 0.001);   // 0 尾 1 头
	v += (noise(vec2(t * 13.0 + seed, 0.5)) - 0.5) * rough * 0.45;
	if (teeth > 0.5) { v += 0.07 * abs(fract(t * 24.0 - progress * 9.0) - 0.5) * 2.0; }
	float d = 1.0 - v;                     // 离外沿多远
	if (d < 0.0) { discard; }
	float w = clamp(pow(along, 0.62) * (1.0 - smoothstep(0.90, 1.0, along) * 0.8) * mix(0.88, 1.02, heavy) * thick, 0.012, 1.0);
	float k = d / w;
	float streak = noise(vec2(t * 2.4 + seed, v * lines)) * 0.7 + noise(vec2(t * 5.0 - seed, v * lines * 2.3)) * 0.3;
	// 从刃往里：白芯 黄 橙 红 紫，顺着风纹撕成一条条
	float lay = 1.0 - k + (streak - 0.5) * 0.55;
	float a = k < 1.0 ? step(0.16 + 0.42 * k * k, streak + (1.0 - k) * 0.55 + along * 0.10) : 0.0;
	vec3 col = lay > 0.86 ? pal[4] : (lay > 0.66 ? pal[3] : (lay > 0.36 ? pal[2] : pal[1]));
	float taper = pow(along, 0.7) * (1.0 - smoothstep(0.93, 1.0, along) * 0.6);
	float core = step(0.026, d) * (1.0 - step(0.085 * max(taper, 0.05), d - 0.026));
	float rim = step(d, 0.026) * step(0.15, along);
	col = mix(col, pal[0], rim);
	col = mix(col, pal[5] * glow, core);
	a = max(a, max(core, rim) * smoothstep(0.02, 0.2, along));
	if (hair > 0.5) {
		for (int i = 0; i < 2; i++) {
			float c = 0.26 + 0.15 * float(i);
			float hh = 1.0 - smoothstep(0.004, 0.012, abs(d - c * (0.6 + 0.4 * along)));
			hh *= smoothstep(0.25 + 0.15 * float(i), 0.6, along);
			col = mix(col, pal[4], hh);
			a = max(a, hh);
		}
	}
	if (ball > 0.5) {
		float bl = length(vec2((head - t) * 3.4 - 0.06, d - 0.10));
		float hot = 1.0 - smoothstep(0.10, 0.12, bl);
		hot *= 1.0 - smoothstep(0.42, 0.55, progress);
		col = mix(col, bl > 0.085 ? pal[3] : pal[5] * (glow + 0.3), hot);
		a = max(a, hot);
	}
	a *= smoothstep(tail * 1.35 - 0.14, tail * 1.35 + 0.02, along * 0.9 + (streak - 0.5) * 0.45 + v * 0.10);
	if (chalk > 0.5 && noise(vec2(t * 210.0, v * 46.0 + seed)) * 0.6 + noise(vec2(t * 34.0 + seed, v * 60.0)) * 0.5 < 0.40 + 0.22 * (1.0 - v)) { discard; }
	a = chalk > 0.5 ? step(0.35, a) : finish(a, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

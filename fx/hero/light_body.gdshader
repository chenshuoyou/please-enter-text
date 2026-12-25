shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
// 巨掌、拳头、龙、火鸟。底色沿着身体一段段换（grad），再叠漫画的明暗：
// 暗部往紫里偏、亮部往黄里偏，交界处是网点，缝里压墨，背光边有一道冷光。尾巴烧成火苗
#include "res://fx/hero/light.gdshaderinc"
uniform vec3 grad[6] : source_color;
uniform vec3 axis = vec3(0.0, 0.0, 1.0); // 沿哪个方向换色（x 取绝对值）
uniform float horny = 1.0;       // 1 = 中间调的部件单独上角的颜色，0 = 也跟着渐变
uniform float g_from = -0.6;
uniform float g_to = 1.1;
uniform float wob = 0.9;         // 换色的边界多像火苗
uniform vec3 horn : source_color = vec3(1.0, 0.75, 0.15);
uniform vec3 eye : source_color = vec3(1.0, 1.0, 0.9);
uniform vec3 cool : source_color = vec3(0.25, 0.85, 1.0);
uniform float alpha = 1.0;
uniform float dissolve = 0.0;    // 0 完整 1 烧没
uniform float tail_from = 90.0;  // 模型 +Z 方向从这里开始烧掉
uniform float tail_to = 91.0;
uniform float hot = 0.0;         // 整体烧白：出手和命中那一下
varying vec3 op;

void vertex() { op = VERTEX; }

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = dot(n, normalize(vec3(-0.50, 0.80, 0.30)));
	float rim = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float tone = COLOR.r;
	float occ = smoothstep(0.42, 0.92, UV.x);
	float t = beat(TIME);
	float around = atan(op.y, op.x);

	float g = clamp((dot(vec3(abs(op.x), op.y, op.z), axis) - g_from) / (g_to - g_from), 0.0, 1.0) * 5.0;
	float lick = noise(axis.x > 0.01 ? vec2(op.x * 7.0 + seed, op.z * 3.0 - t * 4.0) : vec2(around * 2.6 + seed, op.z * 3.2 - t * 4.0));
	vec3 base = grad[int(clamp(floor(g + 0.5 + (lick - 0.5) * 2.0 * wob), 0.0, 5.0))];
	if (tone > 0.12 && horny > 0.5) { base = horn; }
	if (tone > 0.70) { base = eye; }

	vec3 dk = base * vec3(0.60, 0.26, 0.46) + vec3(0.03, 0.0, 0.05);
	vec3 lt = mix(base * 1.25, vec3(1.0, 0.92, 0.30), 0.40);
	vec2 hp = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / (VIEWPORT_SIZE.y * 0.0085);
	float dot_ = length(fract(hp) - 0.5) * 1.42 - 0.5;
	float k = up * 0.72 + occ * 0.46 - 0.30;
	vec3 col = mix(dk, base, step(0.0, k + dot_ * 0.20));
	col = mix(col, lt, step(0.62, k + dot_ * 0.06));
	col = mix(col, pal[5] * glow, step(0.97, up) * step(0.6, occ));
	col = mix(col, pal[0], step(occ, 0.18) * step(tone, 0.7) * step(op.z, tail_from + 0.05));
	if (up < 0.05) { col = mix(col, cool * 1.1, step(0.74, rim) * step(rim, 0.93)); }
	col = mix(col, pal[5] * (glow + 0.25), step(1.0 - hot, 0.35 + 0.65 * lick) * step(0.02, hot));

	// 尾巴：烧成火苗，断口一圈亮
	float tt = clamp((op.z - tail_from) / max(tail_to - tail_from, 0.001), 0.0, 1.0);
	float nn = noise(vec2(around * 3.4 + seed, op.z * 5.0 - t * 5.0)) * 0.65 + noise(vec2(around * 7.0, op.z * 9.0 - t * 9.0)) * 0.35;
	float left = 0.12 + nn * 0.95 - tt;
	float d2 = 1.2 - dissolve * 1.45 - (1.0 - (noise(op.xy * 6.0 + seed) * 0.5 + noise(op.zx * 8.0 - t * 2.0) * 0.5));
	if (dissolve > 0.001) { left = min(left, d2); }
	if (left < 0.0) { discard; }
	if (left < 0.07) { col = pal[0]; }
	else if (left < 0.14) { col = pal[2]; }
	else if (left < 0.22) { col = pal[4]; }
	float a = finish(alpha, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

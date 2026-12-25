shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
// 漫画原画披在立体模型上：明暗、笔触、排线都是画出来的，这里只让它活起来。
// 线条每拍轻轻一抖，身上有一道火光往后流，出手烧白，收场从紫里烧掉
#include "res://fx/hero/light.gdshaderinc"
#include "res://fx/hero/paint_move.gdshaderinc"
#include "res://fx/hero/hero_window.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha = 1.0;
uniform float dissolve = 0.0;
uniform float tail_from = 90.0;
uniform float tail_to = 91.0;
uniform float tail_down = 0.0; // 1 = 从下往上烧（龙的脖子），0 = 从后往前烧
uniform float hot = 0.0;
uniform float flow = 0.55;       // 流光多明显
uniform vec3 cool : source_color = vec3(0.25, 0.85, 1.0); // 背光边
varying vec3 op;

void vertex() {
	op = VERTEX;
	VERTEX = move_it(VERTEX, beat(TIME));
	wclip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	whole = window_v(PROJECTION_MATRIX * VIEW_MATRIX, PROJECTION_MATRIX[1][1]);
}

void fragment() {
	float t = beat(TIME);
	vec2 boil = (vec2(noise(op.xz * 9.0 + t * 37.0), noise(op.zx * 9.0 - t * 53.0)) - 0.5) * 0.0035;
	vec3 c = texture(tex, UV + boil).rgb;
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	vec3 col = max(mix(vec3(l), c, 1.08), 0.0);
	// 流光：只提亮有颜色的地方，墨线不动
	float body = smoothstep(0.10, 0.24, l);
	float run = noise(vec2(atan(op.y, op.x) * 2.0 + seed, op.z * 3.4 - t * 5.5));
	float band = step(0.64, run) * flow;
	col = mix(col, col * 1.30 + vec3(0.16, 0.10, 0.0), band * body);
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	col = mix(col, cool * 1.1, step(0.80, rim) * step(rim, 0.95) * step(NORMAL.y, 0.0));
	float lick = noise(op.xz * 5.0 + vec2(seed, -t * 4.0));
	col = mix(col, mix(col * 1.35, pal[4] * (glow + 0.15), 0.62), hot * mix(0.15, 0.95, body)); // 发亮：整体提成金色，画上去的线条还在

	float around = atan(op.y, op.x);
	float tt = clamp((mix(op.z, -op.y, tail_down) - tail_from) / max(tail_to - tail_from, 0.001), 0.0, 1.0);
	float nn = noise(vec2(around * 3.4 + seed, op.z * 5.0 - t * 5.0)) * 0.65 + noise(vec2(around * 7.0, op.z * 9.0 - t * 9.0)) * 0.35;
	float left = 0.12 + nn * 0.95 - tt;
	float d2 = 1.2 - dissolve * 1.45 - (1.0 - (noise(op.xy * 6.0 + seed) * 0.5 + noise(op.zx * 8.0 - t * 2.0) * 0.5));
	if (dissolve > 0.001) { left = min(left, d2); col = mix(col, pal[1] * (0.4 + l * 1.6), smoothstep(0.35, 0.9, dissolve) * 0.75); }
	left = min(left, window_f(wclip, whole, VIEWPORT_SIZE, nn));
	if (left < 0.0) { discard; }
	if (left < 0.07) { col = pal[0]; }
	else if (left < 0.14) { col = pal[2]; }
	else if (left < 0.22) { col = pal[4]; }
	float a = finish(alpha, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

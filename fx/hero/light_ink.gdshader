shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
// 外面那道墨线：把模型撑大一圈只画背面，线有粗细、逐帧微微抖。跟着主体一起烧掉
#include "res://fx/hero/light.gdshaderinc"
#include "res://fx/hero/paint_move.gdshaderinc"
#include "res://fx/hero/hero_window.gdshaderinc"
uniform float alpha = 1.0;
uniform float dissolve = 0.0;
uniform float tail_from = 90.0;
uniform float tail_to = 91.0;
uniform float tail_down = 0.0; // 1 = 从下往上烧（龙的脖子），0 = 从后往前烧
uniform float hot = 0.0;
uniform float ink = 3.4;  // 线宽，像素（按 1080 高）
varying vec3 op;

void vertex() {
	op = VERTEX;
	vec4 c = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(move_it(VERTEX, beat(TIME)), 1.0);
	vec2 n = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy;
	n.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	float w = ink * (0.65 + 0.75 * noise(VERTEX.xz * 5.0 + beat(TIME) * 3.0));
	n = normalize(n + vec2(0.00001)) * w / 540.0;
	n.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	c.xy += n * c.w;
	POSITION = c;
	wclip = c;
	whole = window_v(PROJECTION_MATRIX * VIEW_MATRIX, PROJECTION_MATRIX[1][1]);
}

void fragment() {
	float t = beat(TIME);
	float around = atan(op.y, op.x);
	float tt = clamp((mix(op.z, -op.y, tail_down) - tail_from) / max(tail_to - tail_from, 0.001), 0.0, 1.0);
	float nn = noise(vec2(around * 3.4 + seed, op.z * 5.0 - t * 5.0)) * 0.65 + noise(vec2(around * 7.0, op.z * 9.0 - t * 9.0)) * 0.35;
	float left = 0.12 + nn * 0.95 - tt;
	if (dissolve > 0.001) { left = min(left, 1.2 - dissolve * 1.45 - (1.0 - (noise(op.xy * 6.0 + seed) * 0.5 + noise(op.zx * 8.0 - t * 2.0) * 0.5))); }
	left = min(left, window_f(wclip, whole, VIEWPORT_SIZE, nn));
	if (left < 0.0) { discard; }
	float a = finish(alpha, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = pal[0];
	ALPHA = a;
}

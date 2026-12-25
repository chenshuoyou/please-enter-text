shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 漫天飞的书页：一张纸上几行字
varying float id;
void vertex() { id = float(INSTANCE_ID); }
void fragment() {
	vec2 q = UV;
	float e = min(min(q.x, 1.0 - q.x) * 0.75, min(q.y, 1.0 - q.y));
	vec3 c = COLOR.rgb;
	float row = fract(q.y * 6.0);
	float w = 0.45 + 0.45 * rnd1(floor(q.y * 6.0) * 12.9 + id * 3.7);
	float ln = step(0.35, row) * step(row, 0.62) * step(0.14, q.x) * step(q.x, 0.14 + w * 0.8) * step(0.1, q.y) * step(q.y, 0.9);
	c = mix(c, floor(q.y * 6.0) == 0.0 ? vec3(0.62, 0.02, 0.06) : vec3(0.08, 0.06, 0.09), ln * 0.85);
	c *= FRONT_FACING ? 1.0 : 0.82;
	c = mix(vec3(0.06, 0.04, 0.05), c, step(0.05, e));
	ALBEDO = c;
	ALPHA = 1.0;
}

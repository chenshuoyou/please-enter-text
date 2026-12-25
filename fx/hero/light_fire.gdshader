shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 漫画火苗，一片一簇。INSTANCE_CUSTOM：x 种子 y 年龄 0..1
#include "res://fx/hero/light.gdshaderinc"
varying flat vec2 who;

void vertex() { who = INSTANCE_CUSTOM.xy; }

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float age = who.y;
	float f = flame(p, who.x, beat(TIME) + who.x) - pow(age, 1.6) * 0.30;
	if (f < 0.0) { discard; }
	float k = f / 0.24 + (0.42 - p.y) * 0.55 - age * 0.25;
	// 快灭的时候从里面烧空
	if (k > mix(2.6, 0.30, smoothstep(0.55, 1.0, age))) { discard; }
	vec3 col = f < 0.036 ? pal[0] : bands(clamp(k, 0.0, 1.0));
	float a = finish(1.0, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled;
#include "res://fx/sea/sea_body.gdshaderinc"
uniform vec3 ink : source_color = vec3(0.06, 0.12, 0.22);
uniform float thick = 0.055;
void vertex() {
	vec3 v = VERTEX; vec3 n = NORMAL; vec2 qq;
	sea_vertex(MODEL_MATRIX, UV, UV2, v, n, thick * (1.0 - gone), qq);
	VERTEX = v; NORMAL = n;
}
void fragment() {
	if (gone > 0.35) discard;
	ALBEDO = ink; ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
#include "res://boss/grand/dragon/spine.gdshaderinc"
void vertex() {
	vec3 o, s, u;
	frame(VERTEX.y, o, s, u);
	VERTEX = o + (s * VERTEX.x + u * VERTEX.z) * (girth(UV.x) + 0.055);
}
void fragment() { ALBEDO = vec3(0.008, 0.006, 0.010); ALPHA = 1.0; }

shader_type spatial;
render_mode unshaded, cull_front, depth_prepass_alpha, shadows_disabled;
uniform vec3 col : source_color = vec3(0.17, 0.11, 0.09);
uniform float grow = 0.055;
void vertex() { VERTEX += normalize(vec3(NORMAL.x, NORMAL.y * 0.6, NORMAL.z)) * grow; }
void fragment() { ALBEDO = col; ALPHA = 1.0; }

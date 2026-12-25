shader_type spatial;
render_mode unshaded, cull_front, depth_prepass_alpha, shadows_disabled;
// 方块的描边：从中心往外撑，棱角不会断开
uniform vec3 col : source_color = vec3(0.16, 0.13, 0.12);
uniform float grow = 0.05;
void vertex() { VERTEX += sign(VERTEX) * grow; }
void fragment() { ALBEDO = col; ALPHA = 1.0; }

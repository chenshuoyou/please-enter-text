shader_type spatial;
render_mode unshaded, cull_front, depth_prepass_alpha, shadows_disabled;
// 描边：COLOR 里存的是圆滑过的法线，棱角不会断开
uniform vec3 col : source_color = vec3(0.08, 0.07, 0.10);
uniform float grow = 0.05;
uniform float fade = 1.0;
void vertex() { VERTEX += normalize(COLOR.rgb * 2.0 - 1.0 + vec3(1e-4)) * grow; }
void fragment() { ALBEDO = col; ALPHA = fade; }

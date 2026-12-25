shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
// 背鳍：一簇一簇往后倒的火苗。UV.x 沿身子，UV.y 0 根 1 尖
#include "res://boss/grand/dragon/spine.gdshaderinc"
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float awake = 0.0;
void vertex() {
	vec3 o, s, u;
	float sway = sin(TIME * 5.0 + UV.x * 30.0) * 0.16 * UV.y;
	frame(UV.x + UV.y * 0.030, o, s, u);
	VERTEX = o + u * (girth(UV.x) * 0.86 + VERTEX.y * 0.86 * mix(1.0, 0.45, UV.x)) + s * sway;
}
void fragment() {
	float e = 1.0 - abs(UV2.x) ; // 0 在边上 1 在中线
	vec3 c = mix(vec3(0.05, 0.045, 0.055), vec3(0.62, 0.61, 0.60), smoothstep(0.30, 0.42, e) * (1.0 - UV.y * 0.6));
	c = mix(c, mix(vec3(0.05, 0.02, 0.03), vec3(0.80, 0.10, 0.08), smoothstep(0.26, 0.38, e)), awake);
	ALBEDO = mix(pow(c, vec3(2.2)), flash.rgb, flash.a);
	ALPHA = 1.0;
}

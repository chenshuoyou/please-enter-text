shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// 水珠：上半米白、下半浅蓝、边上一圈墨线
uniform vec3 foam : source_color = vec3(0.985, 0.955, 0.875);
uniform vec3 pale : source_color = vec3(0.62, 0.78, 0.86);
uniform vec3 ink : source_color = vec3(0.06, 0.12, 0.22);
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 c = mix(pale, foam, step(-0.25, n.y - n.x * 0.4));
	ALBEDO = mix(c, ink, step(n.z, 0.52));
	ALPHA = 1.0;
}

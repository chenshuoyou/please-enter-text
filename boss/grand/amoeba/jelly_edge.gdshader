shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(0.05, 0.10, 0.10);
uniform vec4 lobe[6];
uniform float wob = 0.06;
uniform float grow = 0.07;
uniform float fade = 1.0;
void vertex() {
	float b = 0.0;
	for (int i = 0; i < 6; i++) b += lobe[i].w * pow(max(dot(NORMAL, lobe[i].xyz), 0.0), 5.0);
	b += wob * sin(VERTEX.x * 3.1 + TIME * 4.2) * sin(VERTEX.y * 2.7 - TIME * 3.1) + wob * 0.6 * sin(VERTEX.z * 4.3 + TIME * 5.0);
	VERTEX += NORMAL * (b + grow);
}
void fragment() { ALBEDO = col; ALPHA = fade; }

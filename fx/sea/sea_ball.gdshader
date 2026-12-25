shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// 翻滚的泡沫团：鼓包在顶点里动，靠下是海蓝，边上墨线
uniform vec3 foam : source_color = vec3(0.985, 0.955, 0.875);
uniform vec3 mid : source_color = vec3(0.17, 0.42, 0.66);
uniform vec3 pale : source_color = vec3(0.62, 0.78, 0.86);
uniform vec3 ink : source_color = vec3(0.06, 0.12, 0.22);
varying float bump;
void vertex() {
	vec3 d = normalize(VERTEX); float t = TIME * 9.0 + MODEL_MATRIX[3].z * 3.0;
	bump = sin(d.x * 6.0 + t) * sin(d.y * 7.0 - t * 0.8) * sin(d.z * 6.0 + t * 0.6);
	VERTEX *= 1.0 + bump * 0.30;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	float s = n.y * 0.8 - n.x * 0.35 + bump * 0.7;
	vec3 c = s > -0.05 ? foam : (s > -0.45 ? pale : mid);
	ALBEDO = mix(c, ink, step(n.z, 0.42));
	ALPHA = 1.0;
}

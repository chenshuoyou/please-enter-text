shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// 镜头上的闪光星：长短相间的尖角
uniform float spin = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.985, 0.93);
uniform vec3 dark : source_color = vec3(0.078, 0.094, 0.110);
void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x) + spin;
	float w = a / 6.28318 * 10.0; float id = mod(floor(w), 2.0);
	float t = abs(fract(w) - 0.5) * 2.0;             // 尖角：中间长两边短
	float lim = mix(0.20, id > 0.5 ? 0.62 : 0.97, pow(t, 3.2) * 0.0 + pow(1.0 - t, 2.6));
	if (r > lim) discard;
	ALBEDO = r > lim - 0.045 ? dark : hot;
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, depth_prepass_alpha;
uniform float px = 2.0;          // 屏幕像素宽（1080p）
uniform vec3 line_col : source_color = vec3(0.09, 0.05, 0.07);
uniform float push = 0.0;        // 外圈描边往后推，避免压住本体
uniform float use_width = 1.0;
uniform float alpha = 1.0;
uniform float lean = 0.0;
varying float thick;
void vertex() {
	thick = mix(1.0, COLOR.a, use_width);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * (max(VERTEX.y, 0.0) * lean - push), 1.0);
	cp.z = c2.z / c2.w * cp.w;
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	d = d / max(length(d * VIEWPORT_SIZE), 0.0001) * VIEWPORT_SIZE;
	cp.xy += normalize(d + vec2(1e-6)) * px * thick * (VIEWPORT_SIZE.y / 1080.0) / VIEWPORT_SIZE * 2.0 * cp.w;
	POSITION = cp;
}
void fragment() { if (thick < 0.05) discard; ALBEDO = line_col; ALPHA = alpha; }

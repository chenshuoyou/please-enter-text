shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
uniform float px = 2.0;          // 屏幕像素宽（1080p）
uniform vec3 line_col : source_color = vec3(0.09, 0.05, 0.07);
uniform float push = 0.0;        // 外圈描边往后推，避免压住本体
uniform float use_width = 1.0;
uniform float alpha = 1.0;
uniform float lean = 0.0;
uniform float bias = 0.0;        // 深度整体往镜头挪几米：身子后仰时脚跟不会陷进地里
varying float thick;
varying float toward;            // 顶点法线朝不朝镜头
uniform vec3 hole = vec3(0.0);   // 主角被挡住时，在他身边开个小窗（世界坐标）
uniform float hole_k = 0.0;
uniform float cut = 0.0;         // 1 只留左半边，-1 只留右半边（对半哥掰开）
varying vec2 rest;
varying vec4 vclip;
varying vec3 vhole;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void vertex() {
	rest = UV2;
	thick = mix(1.0, COLOR.a, use_width);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * (max(VERTEX.y, 0.0) * lean + bias - push), 1.0);
	cp.z = c2.z / c2.w * cp.w;
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	toward = dot(vn, normalize(-v.xyz));
	vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	d = d / max(length(d * VIEWPORT_SIZE), 0.0001) * VIEWPORT_SIZE;
	cp.xy += normalize(d + vec2(1e-6)) * px * thick * (VIEWPORT_SIZE.y / 1080.0) / VIEWPORT_SIZE * 2.0 * cp.w;
	vclip = cp;
	vec4 hc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hole, 1.0);
	vhole = vec3(hc.xy / max(hc.w, 0.001), 1.25 * abs(PROJECTION_MATRIX[1][1]) / max(hc.w, 0.001));
	POSITION = cp;
}
void fragment() {
	float jag = rest.x - 0.5 + 0.016 * (abs(fract(rest.y * 9.0) - 0.5) * 4.0 - 1.0) + 0.007 * (abs(fract(rest.y * 23.0) - 0.5) * 4.0 - 1.0);
	if (jag * cut < 0.0) discard;
	if (abs(cut) > 0.5 && toward < -0.42) discard; // 切口里面不要被描边糊黑
	if (hole_k > 0.01) {
		vec2 hq = vclip.xy / vclip.w - vhole.xy;
		hq.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		if (bayer(FRAGCOORD.xy) < hole_k * 0.85 * (1.0 - smoothstep(vhole.z * 0.62, vhole.z * 1.2, length(hq)))) discard;
	}
	if (toward > 0.30) discard; // 模型上少数翻了面的小三角，不然会露成一个个小点
	if (thick < 0.05 || (alpha < 0.99 && bayer(FRAGCOORD.xy) > alpha)) discard;
	ALBEDO = line_col;
	ALPHA = 1.0; // 和本体一起画在画风滤镜上面
}

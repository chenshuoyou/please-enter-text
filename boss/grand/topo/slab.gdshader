shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled; // 走透明通道：画风滤镜就不会来改色
// 等高线模型的一层：上面是平的、边上一圈白线，侧面压暗。COLOR.r = 离边多近
uniform vec3 col : source_color = vec3(0.6, 0.7, 0.5);
uniform vec3 rim : source_color = vec3(1.0, 0.98, 0.9);
uniform float flash = 0.0;
uniform float heat = 0.0;
varying float up;
varying float side_l;
varying float ly;
void vertex() { up = NORMAL.y; ly = VERTEX.y; vec3 n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; side_l = dot(normalize(n + vec3(0.0001)), normalize(vec3(-0.6, 0.25, 0.75))); }
void fragment() {
	float top = step(0.5, up);
	float e = COLOR.r;
	float line = smoothstep(0.80, 0.83, e) * (1.0 - smoothstep(0.88, 0.91, e));
	vec3 c = mix(col * mix(0.52, 0.80, clamp(side_l * 0.5 + 0.5, 0.0, 1.0)), mix(col, rim, line * 0.75), top);
	c = mix(c, vec3(1.6, 0.62, 0.16) * (0.85 + 0.25 * sin(TIME * 4.0)), heat * (1.0 - top) * (1.0 - smoothstep(0.10, 0.15, ly + 0.03 * sin(e + side_l * 40.0))));
	ALBEDO = mix(c, vec3(1.25, 1.2, 1.1), flash);
	ALPHA = 1.0;
}

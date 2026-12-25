shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// 远处的画：白边黑线都在这里画，背面是白纸；每张自己轻轻翻
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 glow : source_color;
uniform vec3 mid : source_color;
void vertex() {
	float a = sin(TIME * 0.30 + float(INSTANCE_ID) * 2.7) * 0.5;
	VERTEX = vec3(VERTEX.x * cos(a), VERTEX.y, VERTEX.x * sin(a));
}
void fragment() {
	vec2 e = min(UV, 1.0 - UV) * vec2(1.0, 1.5);
	float m = min(e.x, e.y);
	vec3 paper = vec3(0.96, 0.92, 0.82);
	vec3 c = FRONT_FACING ? texture(tex, (UV - 0.5) * 1.12 + 0.5).rgb : paper * 0.86;
	c = mix(paper, c, step(0.055, m));
	c = mix(vec3(0.012, 0.009, 0.010), c, step(0.016, m));
	float d = -VERTEX.z;
	c = mix(c * 0.9, mid, smoothstep(24.0, 90.0, d) * 0.62);
	ALBEDO = mix(c, glow, smoothstep(62.0, 128.0, d)); // 最远的化进光里
}

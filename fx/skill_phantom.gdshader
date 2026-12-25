shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 招式贴图（龙头、火隼、拳头、巨掌……）：显形和消散都用噪声啃边，边上一圈米白
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float dissolve = 0.0; // 0 完整 1 没了
uniform float seed = 0.0;
uniform float boost = 1.35;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0); // a = 染色比例
uniform float wave = 0.0; // 尾部抖动幅度（越靠左越大）
uniform vec3 edge_col : source_color = vec3(1.0, 0.94, 0.80);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	uv.y += sin(uv.x * 14.0 + TIME * 26.0 + seed) * wave * (1.0 - uv.x);
	vec4 c = texture(tex, uv);
	if (c.a < 0.08) {
		discard;
	}
	float n = noise(UV * 9.0 + seed) * 0.65 + noise(UV * 23.0 - seed) * 0.35;
	float lim = dissolve * 1.12 - 0.06;
	if (n < lim) {
		discard;
	}
	vec3 col = mix(c.rgb, tint.rgb, tint.a) * boost;
	if (dissolve > 0.001) {
		col = mix(col, edge_col * 1.8, 1.0 - smoothstep(0.0, 0.07, n - lim));
	}
	ALBEDO = col;
	ALPHA = smoothstep(0.08, 0.75, c.a);
}

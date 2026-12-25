shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 填空题那张大书页：中间挖一个空格（hole：中心 uv、半宽 uv）。shade 是倒下来时的明暗，burn 是最后碎掉
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 hole = vec4(0.5, 0.5, 0.1, 0.13);
uniform float shade = 1.0;
uniform float burn = 0.0;
uniform float aspect = 1.44;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 q = abs(UV - hole.xy) - hole.zw;
	float d = max(q.x * aspect, q.y);
	if (d < 0.0) discard;
	if (h(floor(UV * vec2(22.0, 15.0))) < burn * 1.05) discard;
	vec3 c = texture(tex, FRONT_FACING ? UV : vec2(UV.x, 1.0 - UV.y)).rgb; // 立着时看见的是背面，字也要正着
	float dash = step(0.5, fract((UV.x * aspect + UV.y) * 16.0));
	c = mix(vec3(0.78, 0.07, 0.14), c, step(0.016, d));
	c = mix(c, vec3(0.07, 0.06, 0.07), step(0.016, d) * step(d, 0.022));
	ALBEDO = (FRONT_FACING ? c : c * vec3(0.93, 0.89, 0.80)) * shade;
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled;
// 错版：贴图的 R G B 是粉、黄、蓝三块版，A 是纸。每块版各自歪一点，叠在一起变色
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 o0 = vec2(0.0);
uniform vec2 o1 = vec2(0.0);
uniform vec2 o2 = vec2(0.0);
uniform vec3 mask = vec3(1.0);
uniform float flash = 0.0;
uniform float fade = 1.0;
const vec3 PINK = vec3(1.0, 0.09, 0.16);
const vec3 YELL = vec3(1.0, 0.64, 0.047);
const vec3 BLUE = vec3(0.022, 0.147, 0.508);
float lin(float v) { return pow(v, 0.4545); }
void fragment() {
	float p = lin(texture(tex, UV + o0).r) * mask.r;
	float y = lin(texture(tex, UV + o1).g) * mask.g;
	float b = lin(texture(tex, UV + o2).b) * mask.b;
	float a = texture(tex, UV).a;
	vec3 c = vec3(0.97, 0.94, 0.86);
	c *= mix(vec3(1.0), PINK, p) * mix(vec3(1.0), YELL, y) * mix(vec3(1.0), BLUE, b);
	ALBEDO = mix(c, vec3(1.3, 1.1, 1.0), flash);
	ALPHA = max(a, max(p, max(y, b))) * fade;
}

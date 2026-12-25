shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 公式法阵：外圈公式和中间图形往两个方向转，从中心往外画出来
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.2);
uniform vec3 ink : source_color = vec3(0.05, 0.035, 0.06);
uniform float draw = 1.0;
uniform float fade = 1.0;
uniform float spin = 0.35;
uniform float body = 0.42;       // 底下垫多深的一层
float take(vec2 p, float a) { float c = cos(a); float s = sin(a); return textureLod(tex, clamp(mat2(vec2(c, s), vec2(-s, c)) * p * 0.5 + 0.5, 0.0, 1.0), 0.6).a; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = r > 0.82 ? TIME * spin : (r > 0.69 ? -TIME * spin * 1.6 : TIME * spin * 0.5);
	float m = take(p, a);
	float wide = max(max(take(p + vec2(0.006, 0.0), a), take(p - vec2(0.006, 0.0), a)), max(take(p + vec2(0.0, 0.006), a), take(p - vec2(0.0, 0.006), a)));
	float ang = fract(atan(p.y, p.x) / 6.28318 + 0.25);
	float on = step(ang, draw * 1.02) * step(r, 0.3 + draw * 0.8);
	vec3 c = mix(ink, tint, smoothstep(0.35, 0.65, m));
	c = mix(c, vec3(1.0), 0.45 * smoothstep(0.7, 1.0, m) * (0.5 + 0.5 * sin(TIME * 5.0 - r * 9.0)));
	float al = max(smoothstep(0.3, 0.6, wide), body * (r > 0.69 ? 1.0 : 0.55));
	ALBEDO = c;
	ALPHA = al * on * fade;
}

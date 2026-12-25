shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// 皇帝圈的地：木刻风的金圈，内沿一圈齿，外圈按剩余时间缺一段；站进来时里面铺一层淡金
uniform float left : hint_range(0.0, 1.0) = 1.0;
uniform float inside : hint_range(0.0, 1.0) = 1.0;
uniform vec4 gold : source_color = vec4(0.88, 0.62, 0.12, 1.0);
uniform vec4 ink : source_color = vec4(0.08, 0.06, 0.05, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.x, -p.y) / TAU + 0.5;
	float aa = fwidth(r) * 1.2;
	float run = step(a, left);
	float band = smoothstep(0.80 - aa, 0.80, r) * smoothstep(0.90 + aa, 0.90, r);
	float edge = band - smoothstep(0.82 - aa, 0.82, r) * smoothstep(0.88 + aa, 0.88, r);
	float tooth = abs(fract(a * 40.0) - 0.5) * 2.0;
	float ray = step(0.68 + 0.10 * tooth, r) * step(r, 0.80);
	float star = step(r, 0.30 + 0.16 * pow(abs(cos(a * TAU * 4.0)), 6.0)) * step(0.27, r);
	float fill = step(r, 0.80) * mix(0.05, 0.20, inside);
	vec3 col = mix(gold.rgb, ink.rgb, clamp(edge, 0.0, 1.0));
	float v = band * mix(0.28, 1.0, run) + ray * 0.7 + star * 0.35 + fill;
	ALBEDO = col * (1.0 + 0.25 * inside);
	ALPHA = clamp(v, 0.0, 1.0);
}

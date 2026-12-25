shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// 吸尘器的吸力：一道道弧线往中间收，越往里越亮。full=1 是整圈（黑洞、进化版），0 是身前的扇形
uniform float full : hint_range(0.0, 1.0) = 0.0;
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float wide = 0.64; // 扇形半角的余弦
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float a = atan(p.x, -p.y); // 0 = 正前方
	float lim = acos(clamp(wide, -1.0, 1.0));
	float inside = mix(smoothstep(lim, lim - 0.05, abs(a)), 1.0, full);
	float swirl = full * a * 0.48;
	float wave = fract(d * 3.2 + TIME * mix(1.5, 1.9, fill) + swirl);
	float arc = smoothstep(0.0, 0.05, wave) * smoothstep(0.24, 0.14, wave);
	// 弧线断成几截，像漫画里的吸力线
	float seg = step(0.16, fract(a * mix(3.4, 2.2, full) + floor(d * 3.2 + TIME * mix(1.5, 1.9, fill) + swirl) * 0.37));
	float edge = (1.0 - full) * smoothstep(0.045, 0.0, abs(abs(a) - lim)) * 0.5;
	float body = smoothstep(1.0, 0.86, d) * smoothstep(0.1, 0.22, d);
	// 自己的范围只要隐约看得见，清楚的线条都留给敌人的预警
	float al = (arc * seg * 0.15 + edge * 0.10 + 0.01 + 0.05 * fill) * inside * body * mix(1.0, 0.5, d);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.72, 0.3), fill * 0.75 * (1.0 - full));
	ALPHA = clamp(al, 0.0, 0.9);
}

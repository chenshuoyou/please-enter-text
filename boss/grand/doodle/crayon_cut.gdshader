shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 蜡笔剪纸：一张图贴在一块板上，一秒重画七次（线条自己在抖），可以像正在画一样一笔一笔涂出来。
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform float boil = 0.005;
uniform float aspect = 1.0;
uniform float fade = 1.0;
uniform float draw = 1.0;
uniform float hatch = 0.0; // 1 = 原本不是蜡笔画的图，硬涂成蜡笔的
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float rep = 1.0; // 手臂：竖着重复几遍
uniform bool tiled = false;
uniform bool flip = false;

float hs(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float ns(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float beat = floor(TIME * 7.0);
	vec2 q = UV * vec2(aspect, rep);
	vec2 w = vec2(ns(q * 9.0 + beat * 7.3), ns(q * 9.0 + beat * 3.1 + 40.0)) - 0.5;
	vec2 uv = UV + w * boil * vec2(1.0 / aspect, 1.0 / rep);
	if (flip) { uv.x = 1.0 - uv.x; }
	uv.x = clamp(uv.x, 0.002, 0.998);
	uv.y = tiled ? uv.y * rep : clamp(uv.y, 0.002, 0.998);
	vec4 c = texture(tex, uv);
	// 正在画：来回涂的一道道斜线往下推
	float zig = abs(fract(q.x * 1.6 + UV.y * 5.0) * 2.0 - 1.0) * 0.16 + (ns(q * 26.0) - 0.5) * 0.05;
	c.a *= draw >= 1.0 ? 1.0 : step(UV.y * 0.86 + zig, draw);
	if (hatch > 0.0) {
		vec2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * q * 7.0;
		float st = ns(vec2(r.x * 0.9, r.y * 7.0)) * 0.6 + ns(vec2(r.x * 3.0, r.y * 19.0)) * 0.4;
		float gap = 1.0 - smoothstep(0.26, 0.46, st + (ns(q * 90.0) - 0.5) * 0.3);
		float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec3 wax = clamp(mix(vec3(l), c.rgb, 1.5), 0.0, 1.0);
		wax = mix(wax, vec3(0.99, 0.96, 0.88), gap * smoothstep(0.02, 0.25, l + 0.08) * 0.85);
		c.rgb = mix(c.rgb, wax, hatch);
	}
	ALBEDO = mix(c.rgb, flash.rgb, flash.a);
	ALPHA = c.a * fade;
}

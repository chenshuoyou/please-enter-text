shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 纸被撕掉一截：撕口参差不齐、露着白茬，外面是封面那种空空的虚空。strip = 掉下去的那一截纸本身
uniform float line_z = 2.2;
uniform float open = 1.0;
uniform bool strip = false;
uniform float fade = 1.0;
uniform vec3 paper : source_color = vec3(0.98, 0.93, 0.76);
varying vec2 lp;
float hs(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float ns(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { lp = VERTEX.xz; }
void fragment() {
	float jag = (ns(vec2(lp.x * 0.55, 3.0)) - 0.5) * 1.5 + (ns(vec2(lp.x * 2.6, 9.0)) - 0.5) * 0.45 + (ns(vec2(lp.x * 11.0, 1.0)) - 0.5) * 0.12;
	float d = lp.y - line_z - jag;
	float torn = step(lp.x, mix(-70.0, 70.0, open));
	if (strip) {
		float st = ns(vec2(lp.x * 0.7 + lp.y * 0.4, lp.y * 5.0));
		ALBEDO = mix(paper, vec3(1.0), smoothstep(0.45, 0.0, d)) * mix(0.90, 1.0, st);
		ALPHA = step(0.0, d) * fade;
	} else {
		float rim = 0.30 + ns(vec2(lp.x * 3.0, 20.0)) * 0.30;
		float deep = smoothstep(0.0, 16.0, d);
		vec3 sky = mix(vec3(0.20, 0.28, 0.36), vec3(0.035, 0.05, 0.085), deep);
		sky += vec3(0.05, 0.06, 0.07) * ns(lp * vec2(0.13, 0.22) + vec2(TIME * 0.05, 0.0));
		vec2 c = floor(lp * 1.3 + vec2(TIME * 0.12, 0.0));
		float spark = step(0.965, hs(c)) * smoothstep(0.16, 0.05, length(fract(lp * 1.3 + vec2(TIME * 0.12, 0.0)) - 0.5));
		sky += vec3(0.8, 0.85, 0.8) * spark * 0.5;
		vec3 white = vec3(1.0, 0.99, 0.96) * mix(0.86, 1.0, ns(lp * vec2(6.0, 14.0)));
		sky *= mix(0.45, 1.0, smoothstep(rim, rim + 1.6, d)); // 纸的影子
		ALBEDO = d < rim ? white : sky;
		ALPHA = step(0.0, d) * torn * fade;
	}
}

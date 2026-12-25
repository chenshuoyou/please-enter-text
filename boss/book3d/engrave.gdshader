shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// 课本插图里走出来的人：手工上色的铜版画。暗面不是压暗，而是一条条顺着身体弯的刻线
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float alpha = 1.0;
uniform float freq = 13.0;       // 每米几条线
uniform float lines = 1.0;
uniform float paper = 0.0;       // 1 = 还是没上色的纸片
uniform vec3 glow : source_color = vec3(0.0);
uniform float lit = 0.0;         // 施法时从下往上打的光
varying vec3 vp;
void vertex() { vp = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	float l = dot(n, normalize(vec3(-0.45, 0.62, 0.64)));
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float flat_part = step(COLOR.a, 0.5);
	base = mix(base, vec3(0.90, 0.83, 0.68) * (0.55 + 0.45 * dot(base, vec3(0.333)) * 2.0), paper);
	vec3 ink = mix(base * vec3(0.20, 0.17, 0.24), vec3(0.05, 0.035, 0.05), 0.35);
	vec3 c = base * mix(vec3(0.78, 0.74, 0.82), vec3(1.0), step(0.20, l));
	c = mix(c, base * 1.18 + 0.03, step(0.86, l));
	float s = vp.y * freq + sin(vp.x * 5.0 + vp.z * 3.0) * 0.22;
	float fw = fwidth(s);
	float k = clamp((0.62 - l) * 0.62, 0.0, 0.62);
	float d = abs(fract(s) - 0.5) * 2.0;
	float ln = 1.0 - smoothstep(k - fw, k + fw, d);
	ln = mix(ln, k, smoothstep(0.45, 0.9, fw)) * step(0.001, k);
	float s2 = (vp.x + vp.z * 0.6) * freq * 1.1 + vp.y * freq * 0.7;
	float fw2 = fwidth(s2);
	float k2 = clamp((0.02 - l) * 0.7, 0.0, 0.5);
	float d2 = abs(fract(s2) - 0.5) * 2.0;
	float ln2 = mix(1.0 - smoothstep(k2 - fw2, k2 + fw2, d2), k2, smoothstep(0.45, 0.9, fw2)) * step(0.001, k2);
	c = mix(c, ink, max(ln, ln2) * lines * (1.0 - flat_part));
	c = mix(c, base, flat_part);
	c += glow * lit * smoothstep(0.35, -0.6, n.y) * 0.7 * smoothstep(2.0, 0.0, vp.y); // 只打亮下摆，脸不染色
	ALBEDO = mix(c, flash.rgb, flash.a);
	ALPHA = alpha;
}

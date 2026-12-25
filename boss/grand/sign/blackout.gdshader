shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 整条街停电：地全黑，只有漏电的线偶尔亮一下。w = 线段 (x0,z0,x1,z1)
uniform vec4 w[6];
uniform int n = 0;
uniform float dark = 0.0;
uniform float show = 0.0;   // 线亮出来
uniform float boom = 0.0;   // 放电
uniform float half_w = 1.7;
uniform vec2 me = vec2(0.0);
uniform vec3 col : source_color = vec3(1.0, 0.25, 0.55);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
void fragment() {
	float d = 99.0;
	for (int i = 0; i < n; i++) d = min(d, seg(wp.xz, w[i].xy, w[i].zw));
	float jag = d + (sin(wp.x * 7.0 + TIME * 60.0) + sin(wp.z * 9.0 - TIME * 47.0)) * 0.05 * boom;
	float wire = 1.0 - smoothstep(0.08, 0.16, d);
	float area = 1.0 - smoothstep(half_w - 0.06, half_w, d);
	float rim = 1.0 - smoothstep(0.04, 0.10, abs(d - half_w));
	float me_k = exp(-pow(distance(wp.xz, me) / 2.6, 2.0));
	vec2 g = abs(fract(wp.xz / 3.0 + 0.5) - 0.5) * 3.0;
	float grid = (1.0 - smoothstep(0.01, 0.05, min(g.x, g.y))) * 0.10;
	vec3 c = vec3(0.0022, 0.0015, 0.007) + vec3(0.20, 0.14, 0.46) * (grid * 0.5 + me_k * 0.10);
	float a = dark * mix(0.985, 0.86, me_k);
	float on = max(show, 0.10 * dark);
	c = mix(c, col, clamp(area * show * 0.42 + rim * on + wire * on, 0.0, 1.0));
	c = mix(c, vec3(1.25, 1.10, 1.2), clamp(wire * show + area * boom * (0.55 + 0.45 * sin(jag * 22.0 - TIME * 50.0)), 0.0, 1.0));
	ALBEDO = c;
	ALPHA = clamp(max(a, area * max(show * 0.5, boom)), 0.0, 1.0);
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 热成像画面：越热越亮。脚印是热的，水坑是冷的
uniform vec4 feet[24]; // x z 热度 大小
uniform vec4 cold[4];  // x z 半径
uniform vec2 me = vec2(0.0);
uniform float me_hot = 1.0;
uniform vec2 him = vec2(0.0);
uniform float dark = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float ns(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec3 ramp(float t) {
	vec3 c = mix(vec3(0.010, 0.006, 0.045), vec3(0.085, 0.012, 0.22), smoothstep(0.0, 0.28, t));
	c = mix(c, vec3(0.62, 0.02, 0.26), smoothstep(0.25, 0.52, t));
	c = mix(c, vec3(1.0, 0.24, 0.02), smoothstep(0.50, 0.72, t));
	c = mix(c, vec3(1.0, 0.78, 0.10), smoothstep(0.72, 0.90, t));
	return mix(c, vec3(1.2, 1.15, 0.95), smoothstep(0.90, 1.05, t));
}
void fragment() {
	vec2 p = floor(wp.xz * 9.0) / 9.0; // 热像仪的大颗粒
	float t = 0.05 + 0.16 * ns(p * 0.35 + 4.0) + 0.05 * ns(p * 1.7);
	for (int i = 0; i < 24; i++) t += feet[i].z * exp(-pow(distance(p, feet[i].xy) / feet[i].w, 2.0));
	t += me_hot * 0.75 * exp(-pow(distance(p, me) / 1.15, 2.0));
	t += 0.22 * exp(-pow(distance(p, him) / 1.8, 2.0));
	vec3 c = ramp(t);
	for (int i = 0; i < 4; i++) {
		if (cold[i].z <= 0.05) continue;
		float d = distance(wp.xz, cold[i].xy) + (ns(wp.xz * 2.2) - 0.5) * 0.5;
		float in_ = 1.0 - smoothstep(cold[i].z - 0.08, cold[i].z, d);
		vec3 ice = mix(vec3(0.02, 0.30, 0.42), vec3(0.10, 0.75, 0.90), smoothstep(0.4, 1.0, d / cold[i].z));
		ice = mix(ice, vec3(0.75, 1.1, 1.15), step(0.80, ns(wp.xz * 3.0 + TIME * 0.3)) * 0.6);
		c = mix(c, ice, in_);
		c = mix(c, vec3(0.8, 1.2, 1.2), 1.0 - smoothstep(0.06, 0.14, abs(d - cold[i].z)));
	}
	c *= 0.90 + 0.10 * step(0.5, fract(wp.z * 2.2));
	vec2 g = abs(fract(wp.xz / 6.0 + 0.5) - 0.5) * 6.0;
	c += vec3(0.05, 0.10, 0.12) * (1.0 - smoothstep(0.02, 0.06, min(g.x, g.y)));
	ALBEDO = c;
	ALPHA = dark;
}

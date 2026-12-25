shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 涨潮：地图上鼓起几座山（只画等高线和颜色），水从最低处往上淹。粗红线是海拔五十米
uniform vec4 hills[4]; // x z 高 半径
uniform float level = 0.0;
uniform float k = 0.0;
uniform float boom = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float height(vec2 p) {
	p += vec2(sin(p.y * 0.9 + 1.0), cos(p.x * 0.8)) * 0.16;
	float h = 0.0;
	for (int i = 0; i < 4; i++) { vec2 d = p - hills[i].xy; h = max(h, hills[i].z * exp(-dot(d, d) / max(hills[i].w * hills[i].w, 0.01))); }
	return h;
}
float iso(float f, float w) { float l = abs(fract(f - 0.5) - 0.5) / max(fwidth(f), 0.0001); return 1.0 - smoothstep(w, w + 1.0, l); }
void fragment() {
	float h = height(wp.xz);
	float b = floor(h * 10.0) / 10.0;
	vec3 land = mix(vec3(0.63, 0.76, 0.50), vec3(0.93, 0.80, 0.52), smoothstep(0.15, 0.45, b));
	land = mix(land, vec3(0.74, 0.47, 0.30), smoothstep(0.45, 0.72, b));
	land = mix(land, vec3(1.0, 0.99, 0.95), step(0.79, b));
	float e = 0.12;
	vec2 g = vec2(height(wp.xz + vec2(e, 0.0)) - h, height(wp.xz + vec2(0.0, e)) - h) / e;
	land *= clamp(1.0 + dot(g, vec2(1.1, 0.9)) * 0.9, 0.72, 1.18);
	land = mix(land, vec3(0.42, 0.24, 0.16), iso(h * 10.0, 0.7) * step(0.06, h) * 0.8);
	float a_land = smoothstep(0.07, 0.10, h);
	float red = 1.0 - smoothstep(0.012, 0.020, abs(h - 0.5) / max(length(g), 0.12) * 0.18);
	land = mix(land, vec3(0.86, 0.20, 0.14), red);
	// 水
	float under = 1.0 - smoothstep(level - 0.004, level + 0.004, h);
	float deep = clamp((level - h) / 0.5, 0.0, 1.0);
	vec3 water = mix(vec3(0.47, 0.76, 0.86), vec3(0.13, 0.36, 0.56), deep);
	float wav = iso((level - h) * 14.0 - TIME * 0.6, 0.4) * 0.35 + iso(wp.z * 0.5 + sin(wp.x * 0.7 + TIME * 1.4) * 0.35, 0.3) * 0.18;
	water = mix(water, vec3(0.92, 0.98, 1.0), clamp(wav + boom * 0.85, 0.0, 1.0));
	float foam = 1.0 - smoothstep(0.010, 0.022, abs(h - level));
	float a_w = under * smoothstep(0.0, 0.06, level) * 0.90;
	vec3 c = mix(land, water, a_w > 0.0 ? under * smoothstep(0.0, 0.05, level) : 0.0);
	c = mix(c, vec3(1.0), foam * step(0.02, level));
	ALBEDO = c;
	ALPHA = clamp(max(a_land * 0.96, max(a_w, foam * step(0.02, level))), 0.0, 1.0) * k;
}

shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
// 实心的光：芯白、中间主色、边上深色，一层一层硬边；最后从中间烂开
uniform vec3 core : source_color = vec3(1.0, 0.98, 0.90);
uniform vec3 tint : source_color = vec3(0.98, 0.80, 0.36);
uniform vec3 rim : source_color = vec3(0.48, 0.24, 0.66);
uniform float k = 0.0;     // 0 刚出来 → 1 散掉
uniform float freq = 3.0;
varying vec3 vo;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { vo = VERTEX; }
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = vn(vec2(UV.x * 14.0, UV.y * freq - TIME * 5.0));
	f += (n - 0.5) * 0.22;
	if (vn(vec2(UV.x * 18.0, UV.y * freq * 2.0 + 3.0)) < (k - 0.45) * 1.9) discard;
	vec3 c = mix(rim, tint, step(0.24, f));
	c = mix(c, core, step(0.62, f));
	ALBEDO = c;
	ALPHA = 1.0;
}

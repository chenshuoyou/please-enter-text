shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 盖玻片压下来：越压越白，出现一圈圈牛顿环；气泡底下是空的
uniform vec4 bub[4]; // x z 半径
uniform float k = 0.0;     // 压到几成
uniform float hit = 0.0;
uniform float show = 0.0;
uniform vec2 him = vec2(0.0);
uniform vec2 half_size = vec2(18.0, 13.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float d = 99.0;
	for (int i = 0; i < 4; i++) if (bub[i].z > 0.05) d = min(d, distance(p, bub[i].xy) - bub[i].z);
	float out_ = smoothstep(0.0, 0.06, d);
	float r = distance(p, him);
	float ring = 0.5 + 0.5 * sin(r * r * 0.10 + (1.0 - k) * 26.0);
	vec3 tint = mix(vec3(0.55, 0.80, 0.84), vec3(0.92, 0.60, 0.66), smoothstep(0.35, 0.65, ring));
	tint = mix(tint, vec3(0.93, 0.88, 0.62), smoothstep(0.75, 0.95, ring));
	float a = (0.10 + 0.46 * k + 0.12 * k * ring) * out_;
	vec3 c = tint;
	vec2 g = abs(fract(p / 3.0 + 0.5) - 0.5) * 3.0; // 载玻片上的刻度
	float grid = (1.0 - smoothstep(0.02, 0.05, min(g.x, g.y))) * out_;
	c = mix(c, vec3(1.0), grid * 0.6);
	a = max(a, grid * 0.30);
	// 气泡边：外黑里亮，像显微镜下的真气泡
	float rim = (1.0 - smoothstep(0.20, 0.26, abs(d + 0.05)));
	c = mix(c, vec3(0.01, 0.05, 0.06), rim);
	a = max(a, rim * 0.95);
	float lit = (1.0 - smoothstep(0.05, 0.11, abs(d + 0.42)));
	c = mix(c, vec3(0.95, 1.1, 1.05), lit);
	a = max(a, lit * 0.9);
	c = mix(c, vec3(1.25), hit * out_);
	a = max(a, hit * out_ * 0.95);
	vec2 e = half_size - abs(p);
	float bord = 1.0 - smoothstep(0.10, 0.16, min(e.x, e.y));
	c = mix(c, vec3(1.0), bord);
	a = max(a, bord * 0.8);
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * show * step(0.0, min(e.x, e.y));
}

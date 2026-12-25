shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 火焰拖尾：UV.x 0 尾 1 头，UV.y 横向。三层平涂 + 墨线，边缘是往后飘的火舌
uniform float life = 1.0; // 1 满 0 没了
uniform float seed = 0.0;
uniform float len = 6.0; // 长度（米），保证火舌大小不随长度变
uniform vec3 rim_col : source_color = vec3(0.78, 0.05, 0.10);
uniform vec3 mid_col : source_color = vec3(1.0, 0.52, 0.10);
uniform vec3 core_col : source_color = vec3(1.0, 0.94, 0.78);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float x = UV.x;
	float y = abs(UV.y - 0.5) * 2.0;
	float t = TIME * 9.0;
	float n = noise(vec2(x * len * 1.3 + t, UV.y * 5.0 + seed)) * 0.65 + noise(vec2(x * len * 3.1 + t * 1.6, UV.y * 9.0 - seed)) * 0.35;
	float w = pow(x, 0.55) * life;              // 越靠头越宽
	float d = w * (0.55 + 0.75 * n) - y;
	if (d < 0.0 || n * 0.55 + x < (1.0 - life) * 1.2) {
		discard;
	}
	vec3 col = rim_col;
	col = mix(col, mid_col * 1.5, step(0.20, d));
	col = mix(col, core_col * 1.9, step(0.46, d + x * 0.10));
	col = mix(col, vec3(0.025, 0.018, 0.02), step(d, 0.045));
	ALBEDO = col;
}

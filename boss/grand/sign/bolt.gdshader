shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 两块招牌之间蹿过去的电
uniform vec2 size = vec2(2.6, 8.0);
uniform vec3 col : source_color = vec3(0.35, 0.95, 1.0);
uniform float power = 0.0; // 0.2 只是滋滋冒火花，1 打过去
uniform float seed = 0.0;
float h(float n) { return rnd1(n); }
float zig(float y, float s) { float i = floor(y), f = fract(y); return mix(h(i + s), h(i + 1.0 + s), f) - 0.5; }
void fragment() {
	float y = UV.y * size.y, x = (UV.x - 0.5) * size.x, s = floor(TIME * 24.0) + seed;
	float pin = sin(UV.y * 3.14159);
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float q = zig(y * 1.3, s + float(i) * 17.0) * 1.5 + zig(y * 3.7, s * 1.7 + float(i) * 5.0) * 0.6;
		float d = abs(x - q * pin * size.x * 0.42);
		a += (1.0 - smoothstep(0.03, 0.10, d)) + exp(-d * 6.0) * 0.45;
	}
	float gate = mix(step(0.62, h(s * 0.37)), 1.0, step(0.6, power));
	ALBEDO = mix(col, vec3(1.3), clamp(a - 0.6, 0.0, 1.0));
	ALPHA = clamp(a * mix(0.35, 1.0, power), 0.0, 1.0) * gate * step(0.01, power);
}

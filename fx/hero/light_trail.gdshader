shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 拖尾和光针。UV.x 0 尾 1 头，UV.y 横向。拖尾是往后撕开的一条火
#include "res://fx/hero/light.gdshaderinc"
uniform float life = 1.0;
uniform float len = 4.0;
uniform float needle = 0.0;   // 1 = 两头尖的光针
uniform float soft = 1.0;     // 整条多实（冲刺的风调低）

void fragment() {
	float x = UV.x;
	float y = abs(UV.y - 0.5) * 2.0;
	float lf = life * (needle > 0.5 ? COLOR.a : 1.0);
	float a = 1.0;
	vec3 col;
	if (needle > 0.5) {
		float k = 1.0 - y / max(sin(pow(x, 0.7) * 3.14159) * lf, 0.001);
		if (k < 0.0) { discard; }
		col = k < 0.20 ? pal[0] : (k < 0.38 ? pal[2] : (k < 0.56 ? pal[4] : pal[5] * glow));
	} else {
		float t = beat(TIME);
		float n = noise(vec2(x * len * 0.8 - t * 5.0, UV.y * 5.0 + seed));
		float n2 = noise(vec2(x * len * 0.30 - t * 2.5, UV.y * 13.0 - seed));
		float w = pow(x, 0.5) * (1.0 - smoothstep(0.92, 1.0, x) * 0.75) * lf;
		float f = w * (0.62 + 0.60 * n) - y - (1.0 - smoothstep(0.0, 0.75, x)) * (0.75 - n2) * 0.9;
		if (f < 0.0) { discard; }
		float k = f * 0.95 + x * 0.38 - 0.10 + (n2 - 0.5) * 0.25;
		col = f < 0.075 ? pal[0] : bands(clamp(k, 0.0, 1.0));
		a = soft * step(0.03, lf);
	}
	a = finish(a, FRAGCOORD.xy);
	if (a < 0.02) { discard; }
	ALBEDO = col;
	ALPHA = a;
}

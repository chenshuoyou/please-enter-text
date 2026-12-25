shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 闪光灯射出来的一扇光：一条一条的光芒，按网点散掉
uniform float k = 1.0;
uniform float seed = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.985, 0.93);
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
float hash(float p) { return rnd1(p * 127.1 + seed); }
void fragment() {
	float x = UV.x * 26.0; float i = floor(x);
	float ray = mix(0.25, 1.0, hash(i)) * smoothstep(0.5, 0.25, abs(fract(x) - 0.5) * (0.4 + hash(i + 9.0)));
	float a = k * ray * (1.0 - 0.75 * UV.y) * smoothstep(0.0, 0.05, min(UV.x, 1.0 - UV.x));
	if (a < bayer(FRAGCOORD.xy / 2.0) * 0.8) discard;
	ALBEDO = hot;
	ALPHA = 0.92;
}

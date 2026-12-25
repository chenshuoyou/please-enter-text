shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"
// 地上的一根霓虹灯管：on 0 灭 1 亮；dead 坏掉的那一笔，一抽一抽；surge 全亮那一下
uniform vec2 size = vec2(4.0, 10.0);
uniform vec3 col : source_color = vec3(1.0, 0.28, 0.62);
uniform float on = 0.0;
uniform float dead = 0.0;
uniform float surge = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float half_l = size.y * 0.5 - size.x * 0.5;
	float d = length(vec2(p.x, max(abs(p.y) - half_l, 0.0)));
	float r = 0.30;
	float buzz = 0.90 + 0.10 * sin(TIME * 61.0 + seed);
	float broke = step(0.72, rnd1(floor(TIME * 13.0 + seed))) * 0.35;
	float k = mix(on * buzz, broke, dead);
	float glass = 1.0 - smoothstep(r - 0.03, r + 0.03, d);
	float core = 1.0 - smoothstep(r * 0.35, r * 0.75, d);
	float halo = exp(-max(d - r, 0.0) * mix(2.6, 1.1, surge)) * (0.45 + 0.55 * surge);
	vec3 off_c = vec3(0.30, 0.27, 0.42);
	vec3 c = mix(off_c, col * 1.15, clamp(k * 1.4, 0.0, 1.0));
	c = mix(c, vec3(1.25, 1.15, 1.20), core * k);
	c = mix(c, col * 1.3, (1.0 - glass) * clamp(k * 2.0, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = clamp(glass * mix(0.75, 1.0, k) + halo * k * (1.0 - glass), 0.0, 1.0) * fade * smoothstep(size.x * 0.5, size.x * 0.5 - 0.3, d);
}

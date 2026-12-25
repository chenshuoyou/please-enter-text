shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://fx/rand.gdshaderinc"

// 音响的一拍：外圈是一排均衡器小柱子，重拍更粗更高
uniform float k : hint_range(0.0, 1.0) = 0.0;
uniform float heavy : hint_range(0.0, 1.0) = 0.0;
uniform float spin = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

float hash(float n) { return rnd1(n * 91.7); }

void fragment() {
	vec2 p = (UV - 0.5) * 2.2;
	float d = length(p);
	float a = atan(p.y, p.x) + spin;
	float bars = mix(36.0, 28.0, heavy);
	float slot = floor((a / TAU) * bars);
	float f = fract((a / TAU) * bars);
	float tall = (0.08 + 0.18 * hash(slot + floor(k * 3.0) * 17.0)) * mix(0.7, 1.5, heavy) * (1.0 - k * 0.6);
	float front = k * 1.0;
	float bar = step(0.16, f) * step(f, 0.84) * step(front - tall, d) * step(d, front);
	float line = smoothstep(0.03 + 0.03 * heavy, 0.0, abs(d - front));
	float fade = 1.0 - smoothstep(0.7, 1.0, k);
	// 自己打出去的范围淡淡一圈就够，抢眼的留给敌人的预警
	float al = max(bar * 0.26, line * 0.4) * fade;
	al += heavy * (1.0 - k) * 0.05 * step(d, front);
	float rim = step(front - 0.018 - 0.014 * heavy, d) * step(d, front + 0.012);
	al = max(al, rim * fade * 0.35);
	ALBEDO = mix(tint.rgb, vec3(0.12, 0.05, 0.08), rim);
	ALPHA = clamp(al, 0.0, 1.0);
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled;
// 地图的折页：背面是白的，印着图例格子和折痕
void fragment() {
	vec2 p = vec2(UV.x * 15.5, UV.y * 27.6);
	vec3 paper = vec3(0.965, 0.935, 0.85);
	vec2 g = abs(fract(p / 2.6 - 0.5) - 0.5) / fwidth(p / 2.6);
	paper = mix(paper, vec3(0.62, 0.74, 0.80), (1.0 - smoothstep(0.6, 1.6, min(g.x, g.y))) * 0.7);
	vec2 q = p - vec2(7.7, 13.8);
	float r = length(q * vec2(1.0, 0.8) + vec2(sin(q.y * 0.7), cos(q.x * 0.6)) * 0.7);
	float l = abs(fract(r * 0.62) - 0.5) / fwidth(r * 0.62);
	paper = mix(paper, vec3(0.80, 0.50, 0.38), (1.0 - smoothstep(0.7, 1.8, abs(fract(r * 0.62 - 0.5) - 0.5) / fwidth(r * 0.62))) * 0.55);
	vec2 b = min(p, vec2(15.5, 27.6) - p);
	float bd = min(b.x, b.y);
	paper = mix(paper, vec3(0.30, 0.22, 0.20), (1.0 - smoothstep(0.10, 0.16, abs(bd - 0.55))) * 0.9);
	paper = mix(paper, vec3(0.30, 0.22, 0.20), 1.0 - smoothstep(0.03, 0.08, bd));
	ALBEDO = paper * (FRONT_FACING ? 1.0 : 0.93);
	ALPHA = 1.0;
}

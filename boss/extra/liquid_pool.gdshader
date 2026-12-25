shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 地上的水洼：不规则边缘、深色描边、会动的高光；burn=1 时变成火焰

uniform vec4 tint : source_color = vec4(0.55, 0.24, 0.05, 0.8);
uniform float seed = 0.0;
uniform float burn = 0.0;
uniform float fade = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wob = 0.07 * sin(a * 3.0 + seed) + 0.05 * sin(a * 5.0 + seed * 2.3) + 0.03 * sin(a * 8.0 - seed + TIME * 1.2);
	float d = r - (0.84 + wob);
	float inside = 1.0 - smoothstep(-0.015, 0.015, d);
	float rim = smoothstep(-0.13, -0.09, d) * inside;
	float n = noise(p * 3.2 + vec2(TIME * 0.35, seed));
	float shine = smoothstep(0.76, 0.80, noise(p * 3.6 + vec2(seed, -TIME * 0.22)));
	vec3 col = tint.rgb * (0.85 + 0.3 * n);
	col = mix(col, tint.rgb * 0.35, rim);
	col = mix(col, vec3(1.0, 0.95, 0.82), shine * 0.45 * (1.0 - rim));
	float fl = noise(p * 4.0 + vec2(seed, -TIME * 2.4));
	vec3 fire = mix(vec3(0.85, 0.06, 0.01), vec3(1.0, 0.45, 0.04) * 1.5, smoothstep(0.25, 0.55, fl));
	fire = mix(fire, vec3(1.0, 0.9, 0.45) * 1.7, smoothstep(0.62, 0.72, fl) * (1.0 - r * 0.6));
	col = mix(col, fire, burn);
	ALBEDO = col;
	ALPHA = inside * fade * mix(tint.a + rim * 0.15, 0.9, burn);
}

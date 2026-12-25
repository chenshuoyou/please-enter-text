shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// 地上的一滩：水渍（边缘不规则、有高光）或者火（会翻滚的两色火苗），都是平涂硬边
uniform float fire : hint_range(0.0, 1.0) = 0.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x);
	float d = length(p);
	vec2 ring = vec2(cos(a), sin(a));
	float grow = smoothstep(0.0, 0.25, life);
	if (fire > 0.5) {
		float lick = noise(ring * 3.4 + vec2(seed, TIME * 2.6)) * 0.5 + noise(ring * 7.0 + vec2(TIME * 3.4, seed)) * 0.22;
		float edge = (0.52 + 0.46 * lick) * grow;
		float body = step(d, edge);
		float n = noise(p * 5.0 + vec2(seed, -TIME * 1.8)) * 0.6 + noise(p * 11.0 - vec2(TIME * 1.4, seed)) * 0.4;
		vec3 col = mix(vec3(0.93, 0.24, 0.07), vec3(1.0, 0.55, 0.10), step(0.42, n));
		col = mix(col, vec3(1.0, 0.86, 0.35), step(0.60, n) * step(d, edge * 0.78));
		col = mix(col, vec3(0.42, 0.07, 0.04), step(edge - 0.05, d));
		ALBEDO = col;
		ALPHA = body * 0.86;
	} else {
		float edge = (0.66 + 0.3 * noise(ring * 1.8 + vec2(seed, 0.0))) * grow;
		float body = step(d, edge);
		float rim = step(edge - 0.07, d);
		float shine = step(0.62, noise(vec2(p.x * 2.2 + p.y * 2.2 + seed, p.y * 0.7 - p.x * 0.7) * 2.0)) * step(d, edge * 0.8);
		ALBEDO = mix(mix(vec3(0.48, 0.76, 0.92), vec3(0.24, 0.52, 0.74), rim), vec3(0.95, 0.99, 1.0), shine);
		ALPHA = body * mix(0.46, 0.8, max(rim, shine));
	}
}

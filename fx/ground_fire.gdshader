shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

// 地上的一滩火：噪声火舌往上窜，硬分层上色；fade 从 1 到 0 时火从边缘往里熄灭
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = p * 2.6 + seed;
	float n = noise2(q + vec2(0.0, TIME * 1.9)) * 0.6 + noise2(q * 2.3 + vec2(3.1, TIME * 3.4)) * 0.4;
	float body = 1.0 - length(p) - (1.0 - fade) * 0.9;
	float h = body + (n - 0.5) * 0.95;
	if (h < 0.06) {
		discard;
	}
	vec3 c = vec3(0.62, 0.09, 0.04) * 1.1;
	c = mix(c, vec3(1.0, 0.40, 0.07) * 1.6, step(0.22, h));
	c = mix(c, vec3(1.0, 0.82, 0.36) * 2.1, step(0.52, h));
	ALBEDO = c;
	ALPHA = 0.92;
}

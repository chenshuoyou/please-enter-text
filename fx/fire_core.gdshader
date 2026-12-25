shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

// 爆炸中心的大火球：t 从 0 到 1 = 白热 -> 橙 -> 赤红，后半段被噪声啃碎
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

varying vec3 obj;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = normalize(VERTEX) * 2.3 + seed;
	VERTEX *= 0.80 + 0.40 * noise3(obj + vec3(0.0, -t * 1.6, 0.0));
}

void fragment() {
	float n = noise3(obj * 1.5 + vec3(0.0, -t * 2.5, 0.0)) * 0.6 + noise3(obj * 3.6) * 0.4;
	if (n < (t - 0.35) * 1.45) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float heat = facing * 0.75 + (n - 0.5) * 0.9 + 0.45 - t * 1.15;
	vec3 c = vec3(0.75, 0.12, 0.05) * 1.2;
	c = mix(c, vec3(1.0, 0.44, 0.08) * 1.8, step(0.30, heat));
	c = mix(c, vec3(1.0, 0.90, 0.55) * 2.8, step(0.66, heat));
	ALBEDO = c;
}

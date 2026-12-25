shader_type canvas_item;
// Lv.数字 顶部燃烧火舌着色器（猩红 -> 橙 -> 米白），噪声向上飘动

uniform float time_sec = 0.0;
uniform float intensity : hint_range(0.5, 2.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.y = 0 在火焰顶端，UV.y = 1 在字的中上沿基线
	float t = time_sec;
	// 左右软包络（火焰集中在文字宽度范围内，左右不切硬边）
	float x_env = smoothstep(0.02, 0.22, UV.x) * smoothstep(0.98, 0.78, UV.x);
	// 火焰从底部往上衰减，高度随 intensity 变化
	float h_inv = 1.0 - UV.y; // 0 在底，1 在顶
	float sway = sin(UV.y * 7.0 - t * 9.0 + UV.x * 6.0) * 0.08 * h_inv;
	vec2 np = vec2((UV.x + sway) * 5.8, UV.y * 3.8 + t * 3.6);
	float n1 = fbm(np);
	float n2 = vnoise(vec2(UV.x * 11.5 - t * 1.4, UV.y * 6.0 + t * 6.2));
	float n = n1 * 0.72 + n2 * 0.28;

	// 火舌形状场（顶部加柔收，保证火尖在顶端自然收尖而不被裁平）
	float flame_reach = clamp(0.66 + (intensity - 1.0) * 0.22, 0.54, 0.88);
	float base_fade = smoothstep(1.0, 0.78, UV.y);
	float top_taper = smoothstep(0.04, 0.34, UV.y);
	float field = (1.0 - h_inv / flame_reach) * 0.58 + n * 0.76;
	field *= x_env * mix(0.68, 1.0, base_fade) * top_taper;

	// 漫画分阶火舌：黑描边 -> 猩红 -> 亮橙 -> 米白核心
	float edge_mask = smoothstep(0.42, 0.48, field);
	float red_mask = smoothstep(0.48, 0.55, field);
	float orange_mask = smoothstep(0.60, 0.69, field);
	float core_mask = smoothstep(0.74, 0.84, field);

	vec3 col = vec3(0.06, 0.04, 0.05);
	col = mix(col, vec3(0.84, 0.07, 0.16), red_mask);
	col = mix(col, vec3(1.0, 0.48, 0.09), orange_mask);
	col = mix(col, vec3(0.98, 0.92, 0.76), core_mask);

	float alpha = edge_mask * smoothstep(0.02, 0.14, UV.y);
	COLOR = vec4(col, alpha * 0.95);
}

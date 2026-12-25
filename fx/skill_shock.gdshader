shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 招式冲击波。mode=0 贴地的撕裂环（UV 是方形平面），mode=1 立起来的浪冠（UV.x 绕一圈，UV.y 0 顶 1 底）。
// 和主角刀光同一套画法：米白亮边、主色、墨线，消失时从内往外撕碎，不做整体变透明。

uniform int mode = 0;
uniform float progress = 0.0;
uniform float seed = 0.0;
uniform float half_angle = 3.2; // 只画朝 +X 的扇形时用（弧度），>=3.15 是整圈
uniform float thick = 0.34;
uniform float spikes = 26.0;
uniform vec3 main_col : source_color = vec3(0.80, 0.05, 0.12);
uniform vec3 edge_col : source_color = vec3(1.0, 0.94, 0.80);
uniform float glow = 1.5;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 绕一圈首尾相接的尖刺，0~1
float spike(float a01, float cnt, float s) {
	float x = a01 * cnt;
	float id = floor(x);
	float f = abs(fract(x) - 0.5) * 2.0;
	return (1.0 - f) * (0.35 + 0.65 * hash(vec2(mod(id, cnt), s)));
}

void fragment() {
	vec3 ink = vec3(0.025, 0.018, 0.02);
	vec3 col = main_col;
	if (mode == 0) {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		if (abs(a) > half_angle) {
			discard;
		}
		float a01 = a / TAU + 0.5;
		float sp = spike(a01, spikes, seed);
		float outer = 0.985 - (1.0 - sp) * 0.07;
		float w = thick * (1.0 - progress * 0.72) * (0.75 + 0.5 * noise(vec2(a01 * 9.0, seed)));
		float inner = outer - w - sp * 0.05;
		if (r > outer || r < inner) {
			discard;
		}
		float k = (r - inner) / max(outer - inner, 0.001); // 0 内 1 外
		float tear = noise(vec2(a01 * spikes * 1.7 + seed, r * 7.0 - progress * 3.0));
		if (k * 0.75 + tear * 0.55 < smoothstep(0.35, 1.0, progress) * 1.35) {
			discard;
		}
		col *= 0.9 + 0.35 * step(0.5, tear);
		col = mix(col, edge_col * glow, step(0.62, k));
		col = mix(col, ink, max(step(k, 0.07), step(0.955, k)));
		float side = half_angle < 3.15 ? smoothstep(half_angle - 0.03, half_angle - 0.02, abs(a)) : 0.0;
		col = mix(col, ink, side);
	} else {
		float a01 = UV.x;
		float h = 1.0 - UV.y;
		float sp = spike(a01, spikes, seed);
		float sp2 = spike(fract(a01 + 0.013), spikes * 2.0, seed + 3.0);
		float top = (0.30 + 0.70 * sp) * (0.8 + 0.2 * sp2);
		top *= smoothstep(0.0, 0.16, progress) * (1.0 - smoothstep(0.45, 1.0, progress) * 0.75);
		if (h > top) {
			discard;
		}
		float k = h / max(top, 0.001);
		float tear = noise(vec2(a01 * spikes * 1.5, h * 4.0 - progress * 5.0 + seed));
		if ((1.0 - k) * 0.6 + tear * 0.7 < smoothstep(0.30, 1.0, progress) * 1.4) {
			discard;
		}
		col = mix(edge_col * glow, main_col * (0.9 + 0.3 * step(0.5, tear)), step(0.30 + tear * 0.18, k));
		col = mix(col, ink, step(0.88, k));
	}
	ALBEDO = col;
}

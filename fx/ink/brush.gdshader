shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一笔毛笔字：起笔饱满，越往后越干（飞白），head 从 0 走到 1 就是写出来
uniform vec3 col : source_color = vec3(0.055, 0.06, 0.085);
uniform vec3 hot : source_color = vec3(1.0, 0.98, 0.90);
uniform float head = 1.0;
uniform float fade = 1.0;
uniform float burst = 0.0;  // 1 = 整笔翻白（收刀那一下）
uniform float ratio = 6.0;  // 长是宽的几倍
uniform float seed = 0.0;
uniform float dry = 0.62;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	float u = UV.x; float v = UV.y * 2.0 - 1.0;
	float hair = 0.65 * vn(vec2(u * ratio * 0.55 + seed, v * 9.0 + seed * 3.0)) + 0.35 * vn(vec2(u * ratio * 1.3, v * 21.0 + seed));
	float rag = 0.16 * vn(vec2(u * ratio * 2.2 + seed, sign(v) * 3.0)) + 0.05 * vn(vec2(u * ratio * 9.0, sign(v) * 5.0 + seed));
	float body = step(abs(v), 1.0 - rag);
	float worn = smoothstep(0.30, 1.0, u) * dry * (0.55 + 0.45 * abs(v));
	float ink = body * step(worn, hair + 0.12);
	float tip = step(u, head - 0.03 * hair);
	ALBEDO = mix(mix(col, col * 2.4 + 0.02, step(0.62, hair) * 0.6), hot, burst);
	ALPHA = ink * tip * step(1.0 - fade, 0.02 + 0.98 * vn(vec2(u * ratio * 3.0, v * 5.0 + seed)));
}

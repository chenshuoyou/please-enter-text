shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// 荧光笔划过的一道：从头刷到尾，边缘毛糙、中间有笔头拖出来的细丝，颜色叠在地上还看得见地面
uniform float progress = 0.0;   // 刷到哪了
uniform float alpha = 0.0;
uniform float seed = 0.0;
uniform float len = 13.0;
uniform vec3 col : source_color = vec3(1.0, 0.86, 0.16);
uniform vec3 edge : source_color = vec3(0.86, 0.52, 0.05);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;                       // 0 起笔 1 收笔
	float head = progress * 1.06 - (n(vec2(UV.x * 9.0, seed)) - 0.5) * 0.05;
	if (y > head) { discard; }
	float side = 0.90 + (n(vec2(y * len * 1.7, seed + step(0.5, UV.x) * 9.0)) - 0.5) * 0.16;
	if (x > side) { discard; }
	float hair = n(vec2(UV.x * 34.0 + seed, y * len * 0.35)); // 笔头的细丝
	float dry = smoothstep(0.70, 1.0, y) * 0.45 + 0.12;
	if (hair < dry * 0.75) { discard; }
	float rim = step(side - 0.10, x);
	ALBEDO = mix(col, edge, rim * 0.75 + step(0.80, hair) * 0.22);
	ALPHA = alpha * (0.80 + 0.20 * rim);
}

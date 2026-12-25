shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 箭头灯道：一串 > > > 往前跑；go 一道亮光冲过去
uniform vec2 size = vec2(4.4, 36.0);
uniform vec3 col : source_color = vec3(1.0, 0.85, 0.25);
uniform float k = 0.0;    // 预热
uniform float go = -1.0;  // 0→1 光头跑到哪
uniform float fade = 1.0;
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float f = p.y + abs(p.x) * 0.9 - TIME * 7.0;
	float u = fract(f / 2.4);
	float edge = smoothstep(size.x * 0.5, size.x * 0.5 - 0.25, abs(p.x));
	float chev = smoothstep(0.02, 0.08, u) * (1.0 - smoothstep(0.42, 0.48, u)) * step(abs(p.x), size.x * 0.40);
	vec2 b = vec2(abs(p.x) - size.x * 0.46, (fract(p.y / 0.9) - 0.5) * 0.9);
	float bulb = (1.0 - smoothstep(0.10, 0.17, length(b))) * step(0.5, fract(floor(p.y / 0.9) * 0.5 - TIME * 5.0 * 0.5));
	float hit = 0.0;
	if (go >= 0.0) { float h = go * size.y * 1.25; hit = smoothstep(h - 9.0, h, p.y) * step(p.y, h); }
	vec3 c = mix(col, vec3(1.25, 1.15, 0.95), max(bulb, hit * 0.75));
	ALBEDO = c;
	ALPHA = clamp(chev * (0.16 + 0.50 * k) + bulb * (0.35 + 0.65 * k) + hit * 0.95, 0.0, 1.0) * edge * fade;
}

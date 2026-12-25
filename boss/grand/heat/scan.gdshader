shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 动作探测：一道光墙扫过去，后面拖着网格。扫到的时候在动就挨打
uniform vec2 size = vec2(26.0, 36.0);
uniform float at = 0.0; // 0→1 扫到哪
uniform float half_w = 1.1;
uniform float bad = 0.0;
uniform float fade = 1.0;
uniform vec3 col : source_color = vec3(0.90, 0.16, 0.30);
void fragment() {
	float y = UV.y * size.y, x = (UV.x - 0.5) * size.x;
	float h = mix(-2.0, size.y + 2.0, at);
	float d = y - h;
	float band = 1.0 - smoothstep(half_w - 0.05, half_w, abs(d));
	float edge = 1.0 - smoothstep(0.05, 0.12, abs(abs(d) - half_w));
	float tail = smoothstep(-9.0, 0.0, d) * step(d, 0.0);
	vec2 g = abs(fract(vec2(x, y) / 1.2) - 0.5) * 1.2;
	float grid = 1.0 - smoothstep(0.015, 0.05, min(g.x, g.y));
	float ahead = smoothstep(6.0, 0.0, d) * step(0.0, d) * step(0.5, fract((y - TIME * 6.0) / 1.2)) * step(abs(abs(x) - size.x * 0.5 + 0.4), 0.18);
	vec3 c = mix(col, vec3(1.25, 0.95, 0.9), clamp(edge + bad, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = clamp(band * 0.42 + edge + tail * grid * 0.55 + tail * 0.08 + ahead, 0.0, 1.0) * fade;
}

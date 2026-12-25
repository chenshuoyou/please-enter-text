shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 往外扩的等高线：断口处写着海拔数字——真地图就是这样，从写数字的地方钻过去
uniform float r = 1.0;      // 主线半径（米）
uniform float size = 30.0;  // 这块板多大
uniform float gap_a = 0.0;
uniform float gap_w = 1.7;  // 断口半宽（米）
uniform vec3 col : source_color = vec3(0.78, 0.28, 0.17);
uniform float fade = 1.0;
varying vec2 lp;
void vertex() { lp = (UV - 0.5) * size; }
float band(float d, float w) { return 1.0 - smoothstep(w, w + 0.07, abs(d)); }
void fragment() {
	float a = atan(lp.y, lp.x);
	float wob = sin(a * 5.0 + 1.3) * 0.10 + sin(a * 9.0) * 0.05;
	float d = length(lp) - r - wob;
	float da = abs(mod(a - gap_a + PI, TAU) - PI) * r;
	float open = smoothstep(gap_w - 0.12, gap_w + 0.02, da);
	float main = band(d, 0.20) * open;
	float thin = (band(d + 0.85, 0.045) + band(d + 1.45, 0.035) * 0.7) * open;
	float fill = smoothstep(-2.3, -0.2, d) * (1.0 - smoothstep(-0.2, 0.0, d)) * open * 0.28;
	float edge = band(d, 0.32) * open;
	ALBEDO = mix(mix(vec3(0.98, 0.93, 0.80), col, max(fill * 2.0, thin)), col, main);
	ALPHA = clamp(max(max(edge, thin), fill), 0.0, 1.0) * fade * step(length(lp), size * 0.5);
}

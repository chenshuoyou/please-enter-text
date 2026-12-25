shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 红笔圈：k 0→1 一笔画出来；cut 0→1 圈里被抠掉，露出黑洞；fade 收尾
uniform float r = 3.0;
uniform float size = 8.0;
uniform float k = 0.0;
uniform float a0 = 0.0;
uniform float cut = 0.0;
uniform float fade = 1.0;
uniform vec3 pen : source_color = vec3(0.84, 0.20, 0.12);
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float a = atan(p.y, p.x);
	float d = length(p) + 0.09 * sin(a * 3.0 + a0) + 0.05 * sin(a * 7.0);
	float turn = fract((a - a0) / 6.2831853);
	float on = step(turn, k * 1.02);
	float w = 0.13 + 0.035 * sin(a * 5.0 + 2.0);
	float line = (1.0 - smoothstep(w - 0.03, w + 0.03, abs(d - r))) * on;
	float in_hole = 1.0 - smoothstep(r - 0.06, r, d);
	// 洞：靠上的一边露出纸的厚度
	float lip = in_hole * (1.0 - smoothstep(r - 0.42, r - 0.36, length(p - vec2(0.0, 0.36)) ));
	vec3 hole = mix(vec3(0.78, 0.74, 0.68), vec3(0.23, 0.17, 0.13), lip);
	vec3 c = mix(hole, pen, line);
	ALBEDO = c;
	ALPHA = max(line, in_hole * cut) * fade;
}

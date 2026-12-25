shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 填空题的地面提示：红框是书页要盖住的地方，里面那个空格留白，边上一圈虚线
uniform vec4 hole = vec4(0.5, 0.5, 0.1, 0.13);
uniform float aspect = 1.44;
uniform float progress = 0.0;
uniform float fade = 1.0;
void fragment() {
	vec2 q = abs(UV - hole.xy) - hole.zw;
	float d = max(q.x * aspect, q.y);
	vec2 b = min(UV, 1.0 - UV) * vec2(aspect, 1.0);
	float e = min(b.x, b.y);
	vec3 red = vec3(0.86, 0.10, 0.16);
	float a = 0.13 + 0.22 * step(UV.y, progress);
	a = max(a, 0.9 * step(e, 0.010));
	vec3 c = red;
	float ang = (UV.x * aspect + UV.y) * 14.0 + TIME * 1.2;
	float rim = step(abs(d), 0.013);
	if (d < 0.013) { c = vec3(1.0, 0.98, 0.90); a = 0.34; }
	if (rim > 0.5) { c = mix(vec3(0.10, 0.62, 0.32), vec3(1.0), step(0.62, fract(ang))); a = 1.0; }
	ALBEDO = c;
	ALPHA = a * fade;
}

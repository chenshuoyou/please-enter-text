shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 重力往哪边：地上一排排箭头顺着那个方向流
uniform vec2 dir = vec2(1.0, 0.0);
uniform vec3 col : source_color = vec3(1.0, 0.94, 0.80);
uniform float fade = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float u = dot(p, dir);
	float v = dot(p, vec2(-dir.y, dir.x));
	float lane = floor(v / 3.4);
	float w = (fract(v / 3.4) - 0.5) * 3.4;
	float s = fract((u - TIME * 9.0) / 5.0 + fract(lane * 0.37)) * 5.0;
	// 箭头：两条斜边
	float d = abs(abs(w) - (2.6 - s) * 0.75);
	float a = (1.0 - smoothstep(0.10, 0.20, d)) * step(1.4, s) * step(s, 2.6);
	// 杆
	a = max(a, (1.0 - smoothstep(0.07, 0.15, abs(w))) * step(0.3, s) * step(s, 2.5));
	// 外面一圈深色边：深的浅的地上都看得清
	float b = (1.0 - smoothstep(0.22, 0.34, d)) * step(1.28, s) * step(s, 2.7);
	b = max(b, (1.0 - smoothstep(0.18, 0.28, abs(w))) * step(0.2, s) * step(s, 2.6));
	ALBEDO = mix(vec3(0.05, 0.04, 0.10), col, a);
	ALPHA = max(a * 0.42, b * 0.26) * fade;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一滩溅开的墨：边上带尖，周围几颗小墨点
uniform vec3 col : source_color = vec3(0.055, 0.06, 0.085);
uniform float grow = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(vec2(mod(i, 14.0), seed)), h(vec2(mod(i + 1.0, 14.0), seed)), f); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float a = atan(q.y, q.x) / 6.2832 + 0.5;
	float r = length(q);
	float k = vn(a * 14.0);
	float edge = 0.40 + 0.12 * vn(a * 14.0 + 5.0) + 0.42 * pow(k, 5.0);
	float ink = step(r, edge * grow);
	for (int i = 0; i < 7; i++) {
		float t = 6.2832 * h(vec2(float(i), seed + 2.0)); float d = mix(0.55, 0.92, h(vec2(float(i), seed + 7.0))) * grow;
		ink = max(ink, step(length(q - vec2(cos(t), sin(t)) * d), 0.03 + 0.05 * h(vec2(float(i), seed + 9.0))));
	}
	ALBEDO = mix(col * 1.9 + 0.02, col, smoothstep(0.0, 0.35, r));
	ALPHA = ink * fade;
}

shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// 道具和碎块：顶点色 × 染色，两档明暗；hatch > 0 时暗面用铅笔斜线排出来
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.74, 0.70, 0.76);
uniform float hatch = 0.0;
uniform vec3 lead : source_color = vec3(0.17, 0.17, 0.20);
uniform float bias = 0.0;
uniform vec3 hole = vec3(0.0);   // 主角被挡住时，在他身边开个小窗（世界坐标）
uniform float hole_k = 0.0;
varying vec4 vclip;
varying vec3 vhole;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * bias, 1.0);
	cp.z = c2.z / c2.w * cp.w;
	vclip = cp;
	vec4 hc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hole, 1.0);
	vhole = vec3(hc.xy / max(hc.w, 0.001), 1.25 * abs(PROJECTION_MATRIX[1][1]) / max(hc.w, 0.001));
	POSITION = cp;
}
void fragment() {
	if (hole_k > 0.01) {
		vec2 hq = vclip.xy / vclip.w - vhole.xy;
		hq.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		if (bayer(FRAGCOORD.xy) < hole_k * 0.85 * (1.0 - smoothstep(vhole.z * 0.62, vhole.z * 1.2, length(hq)))) discard;
	}
	vec3 n = normalize(NORMAL);
	float l = dot(n, normalize(vec3(-0.45, 0.62, 0.64)));
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * tint;
	vec3 c = base * mix(shade, vec3(1.0), step(0.22, l));
	if (hatch > 0.0) {
		float a = abs(fract((FRAGCOORD.x + FRAGCOORD.y) / 9.0) - 0.5) * 2.0;
		float b = abs(fract((FRAGCOORD.x - FRAGCOORD.y) / 9.0) - 0.5) * 2.0;
		float k = step(a, (0.62 - l) * 0.75) + step(b, (0.10 - l) * 0.8);
		c = mix(c, lead, clamp(k, 0.0, 1.0) * hatch);
	}
	ALBEDO = c;
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled;
// 会转的催眠螺旋脸
uniform float roll = 0.0;
uniform float mad = 0.0; // 0 黑白 1 橙
uniform float rad = 0.82;
uniform float flash = 0.0;
uniform float fade = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float r = length(lp.xz) / rad;
	float a = atan(lp.z, lp.x) / 6.2831853;
	float f = fract(a * 2.0 + r * 1.9 - roll);
	float aw = clamp(0.035 / max(r, 0.05), 0.03, 0.3);
	float w = smoothstep(0.5 - aw, 0.5 + aw, abs(f - 0.5) * 2.0);
	vec3 c = mix(vec3(0.006, 0.005, 0.008), mix(vec3(0.97, 0.96, 0.93), vec3(1.0, 0.42, 0.22), mad), w);
	c = mix(c, vec3(1.0, 0.30, 0.12), 1.0 - smoothstep(0.20, 0.225, r));
	c = mix(c, vec3(0.006, 0.005, 0.008), 1.0 - smoothstep(0.095, 0.115, r));
	ALBEDO = mix(c, vec3(1.35, 1.14, 1.02), flash);
	ALPHA = fade;
}

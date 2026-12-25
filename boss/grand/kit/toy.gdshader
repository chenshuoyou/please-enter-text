shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled; // 走透明通道：画风滤镜就不会来改色
// 六个新 Boss 共用的卡通材质。pat：0 平涂 1 漫画网点 2 黑白条纹（会转） 3 孔版颗粒 4 发光灯箱
uniform vec3 col : source_color = vec3(0.9);
uniform vec3 dark : source_color = vec3(0.0); // 暗面颜色；全黑 = 自动压暗
uniform vec3 col2 : source_color = vec3(0.08, 0.08, 0.10);
uniform int pat = 0;
uniform float scale = 4.0;
uniform float roll = 0.0;
uniform float lit = 1.0;
uniform float rim = 0.0;
uniform vec3 rim_col : source_color = vec3(1.0);
uniform float flash = 0.0;
uniform float fade = 1.0;
varying vec3 wn;
varying vec3 lp;
void vertex() { lp = VERTEX; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(1e-5)); }
void fragment() {
	float l = dot(normalize(wn), normalize(vec3(-0.5, 0.78, 0.46)));
	vec3 dk = dot(dark, vec3(1.0)) < 0.01 ? col * vec3(0.52, 0.50, 0.62) : dark;
	float k = smoothstep(-0.02, 0.06, l);
	vec3 c = col;
	if (pat == 1) {
		vec2 q = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / 7.0;
		float r = clamp((0.42 - l) * 0.95, 0.0, 0.75);
		c = mix(col, dk, 1.0 - smoothstep(r - 0.08, r + 0.08, length(fract(q) - 0.5)));
	} else if (pat == 2) {
		float a = atan(lp.z, lp.x) / 6.2831853;
		float f = fract(lp.y * scale + a * 2.0 + roll);
		float aw = clamp(fwidth(lp.y * scale) * 1.3, 0.01, 0.4);
		c = mix(col2, col, smoothstep(0.5 - aw, 0.5 + aw, abs(f - 0.5) * 2.0));
		c *= mix(0.72, 1.04, k);
	} else if (pat == 4) {
		c = mix(col * 0.16 + vec3(0.03, 0.02, 0.05), col * 1.18, lit);
	} else {
		c = mix(dk, col, k) * mix(0.96, 1.07, smoothstep(0.55, 0.95, l));
	}
	float rm = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6) * rim;
	c = mix(c, rim_col, clamp(rm, 0.0, 1.0));
	ALBEDO = mix(c, vec3(1.35, 1.14, 1.02), flash);
	ALPHA = fade;
}

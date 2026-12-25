shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha, shadows_disabled; // 走透明通道：画风滤镜就不会来改色
// 卡纸：按朝向压明暗，win > 0 时侧面刻一排排小窗
uniform vec3 col : source_color = vec3(0.95, 0.94, 0.91);
uniform float win = 0.0;
uniform float flash = 0.0;
uniform float fade = 1.0;
varying vec3 ln;
varying vec3 lp;
varying vec3 wn;
void vertex() {
	ln = NORMAL;
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(1e-5));
}
void fragment() {
	float l = dot(normalize(wn), normalize(vec3(-0.5, 0.82, 0.42)));
	vec3 c = col * mix(0.58, 1.04, smoothstep(-0.55, 0.92, l));
	if (win > 0.0 && abs(ln.y) < 0.5) {
		vec2 u = vec2(abs(ln.x) > 0.5 ? lp.z : lp.x, lp.y) / win;
		vec2 f = fract(u);
		c *= 1.0 - 0.24 * step(0.24, f.x) * step(f.x, 0.76) * step(0.28, f.y) * step(f.y, 0.80);
	}
	ALBEDO = mix(c, vec3(1.35, 1.12, 1.0), flash);
	ALPHA = fade;
}

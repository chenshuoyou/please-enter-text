shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// 果冻一样的细胞：半透明，边缘亮，lobe 是往外鼓的伪足方向
uniform vec3 col : source_color = vec3(0.78, 0.93, 0.31);
uniform vec3 deep : source_color = vec3(0.24, 0.45, 0.16);
uniform vec4 lobe[6]; // xyz 方向 w 鼓多少
uniform float wob = 0.06;
uniform float flash = 0.0;
uniform float fade = 1.0;
varying vec3 wn;
varying vec3 lp;
void vertex() {
	float b = 0.0;
	for (int i = 0; i < 6; i++) b += lobe[i].w * pow(max(dot(NORMAL, lobe[i].xyz), 0.0), 5.0);
	b += wob * sin(VERTEX.x * 3.1 + TIME * 4.2) * sin(VERTEX.y * 2.7 - TIME * 3.1) + wob * 0.6 * sin(VERTEX.z * 4.3 + TIME * 5.0);
	VERTEX += NORMAL * b;
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float l = dot(normalize(wn), normalize(vec3(-0.5, 0.78, 0.46)));
	vec3 c = mix(col, deep, smoothstep(0.35, -0.25, l) * 0.75);
	c = mix(c, col * 1.35 + vec3(0.10), smoothstep(0.62, 0.90, f)); // 边缘透光
	float spec = smoothstep(0.965, 0.972, l) + 0.35 * smoothstep(0.955, 0.962, dot(normalize(wn), normalize(vec3(-0.85, 0.30, 0.42))));
	c = mix(c, vec3(1.15), clamp(spec, 0.0, 1.0));
	vec3 q = floor(lp * 7.0); // 里面的小颗粒
	float g = step(0.86, fract(sin(dot(q, vec3(12.9, 78.2, 37.7))) * 43758.5)) * 0.07;
	c -= g * (1.0 - f);
	ALBEDO = mix(c, vec3(1.35, 1.14, 1.02), flash);
	ALPHA = clamp(mix(0.50, 0.94, smoothstep(0.25, 0.80, f)) + spec + flash, 0.0, 1.0) * fade;
}

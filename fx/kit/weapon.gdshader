shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;
// 主角武器：偏写实的三渲二。UV.x 里存着材质号：0 哑光 1 金属 2 发光 3 木头 4 缠布；颜色在顶点色里
uniform float bias = 0.0;
uniform float alpha = 1.0;
uniform vec4 flash = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 glow : source_color = vec3(1.0, 0.30, 0.20);
uniform float heat = 1.0;      // 发光有多亮，挥的时候顶上去
varying vec3 op;
varying float vm;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}
void vertex() {
	op = VERTEX; vm = UV.x * 8.0;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * bias, 1.0);
	cp.z = c2.z / c2.w * cp.w;
	POSITION = cp;
}
void fragment() {
	int mat = int(vm);
	vec3 n = normalize(NORMAL);
	vec3 L = normalize(vec3(-0.45, 0.62, 0.64));
	float l = dot(n, L);
	vec3 base = COLOR.rgb;   // glb 里的顶点色已经是线性的
	vec3 cool = vec3(0.40, 0.36, 0.47);
	float edge = smoothstep(0.35, 1.1, length(fwidth(n)));   // 棱角：磨得发亮
	vec3 c;
	if (mat == 1) {
		vec3 r = reflect(-normalize(VIEW), n);
		float s = r.y * 0.62 + r.x * -0.28 + (noise(op * vec3(60.0, 9.0, 60.0)) - 0.5) * 0.22;
		float k = mix(0.42, 0.80, smoothstep(-0.30, -0.18, s));
		k = mix(k, 1.12, smoothstep(0.22, 0.30, s));
		k = mix(k, 2.1, smoothstep(0.60, 0.66, s) * (1.0 - smoothstep(0.80, 0.86, s)));
		c = base * mix(vec3(0.86, 0.88, 1.05), vec3(1.0, 0.98, 0.95), clamp(k, 0.0, 1.0)) * k;
		c += base * edge * 0.9;
		c *= 1.0 - 0.35 * step(0.80, noise(op * vec3(22.0, 90.0, 22.0)));   // 划痕和污渍
	} else if (mat == 2) {
		c = glow * (1.2 + 1.6 * heat);
	} else {
		if (mat == 3) base *= mix(0.72, 1.12, smoothstep(0.35, 0.62, noise(vec3(op.x * 46.0, op.y * 5.0, op.z * 46.0))));
		if (mat == 4) base *= mix(0.80, 1.10, step(0.5, fract((op.y + (op.x + op.z) * 0.35) * 95.0)));
		float hi = smoothstep(0.66, 0.72, l);
		c = base * mix(cool, vec3(1.0), smoothstep(0.06, 0.14, l)) * (1.0 + 0.30 * hi) + base * edge * 0.45;
	}
	float rim = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0) * step(0.0, n.x * -0.4 + n.y);
	c += vec3(0.34, 0.36, 0.46) * smoothstep(0.35, 0.5, rim) * 0.35;
	ALBEDO = mix(c, flash.rgb, flash.a);
	ALPHA = alpha;
}

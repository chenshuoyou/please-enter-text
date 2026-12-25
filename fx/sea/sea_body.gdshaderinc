// 立体浪的公共部分：形状在顶点里算，本体和描边两遍共用，所以两遍永远对得上。
// 网格约定：VERTEX.x/y = 浪的截面（宽 1、高 1），UV.x = 沿浪长方向 0..1，UV.y = 沿截面 0..1（背脚→浪尖→唇→前脚），UV2.x = 泡沫手指量，UV2.y = 1 表示截面封口
uniform float grow = 1.0;    // 0 没起来 1 立起来
uniform float gone = 0.0;    // 0 完整 1 塌成泡沫
uniform float len = 2.6;     // 直浪的长度（米）
uniform float ring = 0.0;    // >0 时绕成一圈，值是半径（米）
uniform float tall = 2.7;
uniform float wide = 2.4;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 返回离最近点的距离和到格子边的距离，画泡沫花边用
vec2 cells(vec2 p, float t) {
	vec2 i = floor(p); vec2 f = fract(p); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 o = vec2(hash(i + g), hash(i + g + 31.7)); o = 0.5 + 0.38 * sin(t + 6.283 * o);
		float d = length(g + o - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return vec2(a, b - a);
}

void sea_vertex(mat4 model, vec2 uv, vec2 uv2, inout vec3 v, inout vec3 n, float push, out vec2 q) { // q：沿浪方向的花纹坐标（直浪用世界坐标，几段拼起来看不出缝）
	float along; float ang = uv.x * 6.28318;
	if (ring > 0.0) { q = vec2(cos(ang), sin(ang)) * 3.2 + seed; along = ang * 2.0; }
	else { along = (model * vec4(0.0, 0.0, (uv.x - 0.5) * len, 1.0)).z; q = vec2(along, seed); }
	// 浪头高低起伏，一直在动
	float swell = noise(q * 0.55 + vec2(TIME * 0.7, 0.0)) * 0.34 + noise(q * 1.7 - vec2(0.0, TIME * 1.1)) * 0.14;
	float h = tall * (0.80 + swell) * grow * mix(1.0, 0.10, gone);
	float w = wide * mix(1.35, 1.0, grow) * mix(1.0, 1.35, gone);
	vec2 p = v.xy;
	// 泡沫手指：唇边伸出去一爪一爪的，长短不一
	float ph = along * (ring > 0.0 ? 4.0 : 2.6) + noise(q * 1.3 + seed) * 2.2;
	float claw = pow(abs(sin(ph)), 0.55) * (0.55 + 0.6 * noise(q * 2.1 + vec2(TIME * 1.6, 3.0)));
	p += vec2(0.30, -0.26) * uv2.x * claw * (1.0 - gone);
	p.x += 0.10 * sin(TIME * 5.0 + along * 1.4) * smoothstep(0.55, 1.0, p.y);
	vec3 o; vec3 nn;
	if (ring > 0.0) {
		vec2 c = vec2(cos(ang), sin(ang)); float r = max(ring + p.x * w * min(1.0, ring * 0.5), 0.02);
		o = vec3(c.x * r, p.y * h, c.y * r); nn = vec3(c.x * n.x, n.y, c.y * n.x);
	} else { o = vec3(p.x * w, p.y * h, v.z * len); nn = n; }
	nn = normalize(nn + vec3(0.0001));
	v = o + nn * push; n = nn;
}

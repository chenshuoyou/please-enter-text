// 主角特效的公共画法：漫画的分层平涂。pal 从外到里 = 墨线 深 主 次 亮 芯，主角自带颜色，不跟世界走。
// mode 只管边缘质感：0 普通 1 硬边 2 黑白网点世界里打点 3 粉笔蜡笔的毛边
uniform int mode = 0;
uniform float seed = 0.0;
uniform vec3 pal[6] : source_color;
uniform float glow = 1.15;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}
// 透明度按画风收口：硬边的世界里没有半透明
float finish(float a, vec2 frag) {
	if (mode == 1) { return step(0.40, a); }
	if (mode == 2) { return step(bayer4(floor(frag / 2.0)), a); }
	if (mode == 3) { return step(0.62 - a * 0.75, noise(frag * 0.55) * 0.6 + noise(frag * 0.13) * 0.4) * step(0.04, a); }
	return a;
}
// 逐帧画的节奏：一秒十二张
float beat(float t) { return floor(t * 12.0) / 12.0; }
// k 从边到心 0→1，硬切成五层
vec3 bands(float k) {
	if (k < 0.16) { return pal[1]; }
	if (k < 0.40) { return pal[2]; }
	if (k < 0.62) { return pal[3]; }
	if (k < 0.84) { return pal[4] * 1.05; }
	return pal[5] * glow;
}
// 一簇漫画火苗：四根弯舌头加两滴飞出去的火星。p.x -1..1，p.y 0 底 1 顶；返回离边多远，正数在里面
float flame(vec2 p, float sd, float t) {
	float best = -1.0;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float r = hash(vec2(sd, fi * 3.1));
		float h = (i == 0 ? 0.98 : mix(0.46, 0.80, r)) * (0.93 + 0.09 * sin(t * 9.0 + fi * 2.1 + sd));
		float cx = (i == 0 ? 0.0 : (i == 1 ? -0.42 : (i == 2 ? 0.44 : -0.16))) + (r - 0.5) * 0.16;
		float w = i == 0 ? 0.36 : mix(0.20, 0.28, r);
		float y = p.y / h;
		if (y > 1.0) { continue; }
		y = max(y, 0.0);
		float c = cx * (1.0 - 0.45 * y) + 0.30 * y * sin(y * 4.4 - t * 8.0 + fi * 1.9 + sd * 6.0);
		best = max(best, w * pow(1.0 - y, 0.85) * (0.70 + 1.25 * y * (1.0 - y)) - abs(p.x - c));
	}
	best -= smoothstep(0.20, 0.0, p.y) * smoothstep(0.0, 0.9, abs(p.x)) * 0.5 + smoothstep(0.07, 0.0, p.y) * 0.4;
	for (int j = 0; j < 2; j++) {
		float fj = float(j);
		float ph = fract(t * 1.1 + hash(vec2(sd + 5.0, fj)));
		vec2 q = p - vec2((hash(vec2(sd, fj + 9.0)) - 0.5) * 0.9, mix(0.50, 1.0, ph));
		best = max(best, 0.085 * (1.0 - ph) - length(q * vec2(1.0, 0.55)));
	}
	return best;
}

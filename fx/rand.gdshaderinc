#ifndef SAFE_RAND
#define SAFE_RAND
// 随机数，出 0～1。以前用 fract(sin(很大的数) * 43758)，手机显卡算不准大数的 sin，会整片变成 0，
// 巨手、狮子、龙头在手机上就成了一整块红色。这里全用整数算，手机和电脑一个结果。新着色器一律用这个，别再写 sin 那种
float rnd2(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p * 1024.0 + 0.5)));
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.x ^= v.x >> 16u;
	return float(v.x >> 8u) / 16777216.0;
}
float rnd1(float n) { return rnd2(vec2(n, 17.0)); }
float rnd3(vec3 p) { return rnd2(vec2(p.x + 31.0 * rnd2(p.yz), p.z)); }
#endif

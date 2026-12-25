// 墨龙的身子：一根管子沿着头走过的路弯过去
const int COUNT = 14;
uniform vec3 pts[14];
uniform float fat = 0.80;
vec3 path(float u) {
	float f = clamp(u, 0.0, 0.9999) * float(COUNT - 1);
	int i = int(f);
	float k = f - float(i);
	vec3 a = pts[max(i - 1, 0)], b = pts[i], c = pts[min(i + 1, COUNT - 1)], d = pts[min(i + 2, COUNT - 1)];
	return 0.5 * ((2.0 * b) + (c - a) * k + (2.0 * a - 5.0 * b + 4.0 * c - d) * k * k + (3.0 * b - a - 3.0 * c + d) * k * k * k);
}
void frame(float u, out vec3 o, out vec3 side, out vec3 up) {
	o = path(u);
	vec3 t = path(min(u + 0.012, 0.9999)) - path(max(u - 0.012, 0.0));
	t = normalize(t + vec3(1e-5, 0.0, 0.0));
	side = cross(t, vec3(0.0, 1.0, 0.0));
	side = normalize(mix(vec3(0.0, 0.0, 1.0), side, clamp(length(side) * 3.0, 0.02, 1.0)) + vec3(1e-5));
	up = normalize(cross(side, t));
}
float girth(float u) { return fat * mix(0.72, 1.0, smoothstep(0.0, 0.22, u)) * mix(1.0, 0.24, smoothstep(0.40, 1.0, u)); }

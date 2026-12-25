shader_type sky;
// 虚空：深处一团柔光，往外一层层沉下去
uniform vec3 glow : source_color;
uniform vec3 mid : source_color;
uniform vec3 deep : source_color;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
// 每一层都转个角度，不然看得出方格
float fbm(vec2 p) { mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)); float s = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = m * p + 3.7; a *= 0.5; } return s; }
void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 p = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0)));
	float n = fbm(p * 5.0 + fbm(p * 4.0) * 1.5);
	float r = length(p * vec2(0.80, 1.25) - vec2(0.0, 0.02)) + (n - 0.5) * 0.16;
	vec3 c = mix(glow, mid, smoothstep(0.03, 0.27, r));
	c = mix(c, deep, smoothstep(0.17, 0.60, r));
	COLOR = c + (hash(p * 913.0) - 0.5) / 255.0;
}

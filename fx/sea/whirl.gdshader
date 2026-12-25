shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 浮世绘漩涡：三条浪臂往中间拧，臂与臂之间露出沙地；边上一圈泡沫花边，中心是深色的眼
uniform float grow = 0.0;  // 0 没有 1 转满
uniform float gone = 0.0;
uniform float fast = 1.0;  // 快要炸开时转得更快
uniform vec3 deep : source_color = vec3(0.10, 0.25, 0.46);
uniform vec3 mid : source_color = vec3(0.17, 0.42, 0.66);
uniform vec3 pale : source_color = vec3(0.55, 0.75, 0.86);
uniform vec3 foam : source_color = vec3(0.985, 0.955, 0.875);
uniform vec3 ink : source_color = vec3(0.07, 0.12, 0.22);
uniform float phase = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p); float a = atan(p.y, p.x);
	vec2 c = vec2(cos(a), sin(a));
	float edge = (0.90 + 0.045 * sin(a * 11.0 + phase * 2.0) + 0.05 * (noise(c * 5.0 + phase * 0.5) - 0.5)) * grow;
	if (r > edge) discard;
	float s = fract(a / 6.28318 * 3.0 + log(r + 0.07) * 1.15 + phase + 0.05 * noise(p * 9.0));
	float rim = smoothstep(edge - 0.10 * grow, edge - 0.07 * grow, r);
	float gap = mix(0.0, 0.34, smoothstep(0.16, 0.75, r)); // 越往外臂越分得开
	if (s < gap && rim < 0.5) discard;
	float u = (s - gap) / (1.0 - gap);
	vec3 col = u < 0.30 ? deep : (u < 0.60 ? mid : (u < 0.78 ? pale : foam));
	float line = min(min(abs(u - 0.30), abs(u - 0.60)), abs(u - 0.78));
	if (line * (0.3 + r) < 0.012 || (u < 0.05 || u > 0.965)) col = ink;
	if (rim > 0.5) col = r > edge - 0.012 ? ink : foam;
	float eye = 0.15 + 0.012 * sin(a * 5.0 - phase * 9.0);
	if (r < eye) col = r > eye - 0.02 ? foam : ink;
	if (gone > 0.0 && noise(p * 14.0) * 0.6 + (1.0 - r) * 0.4 < gone) discard;
	ALBEDO = col;
	ALPHA = 1.0;
}

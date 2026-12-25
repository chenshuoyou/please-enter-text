shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
// 刚拍下来的照片：先是一片白，再显影成负片，再翻成正片；最后从一角烧没
uniform sampler2D shot : source_color, filter_linear, repeat_disable;
uniform float dev = 0.0;  // 0 全白 1 显影完
uniform float burn = 0.0;
uniform float seed = 0.0;
uniform vec3 pale : source_color = vec3(0.937, 0.910, 0.824);
uniform vec3 dark : source_color = vec3(0.078, 0.094, 0.110);
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 u = UV;
	float edge = noise(u * 7.0 + seed) * 0.35 + (u.x + 1.0 - u.y) * 0.5;
	float left = edge - burn * 1.5;
	if (left < 0.0) discard;
	vec2 p = (u - vec2(0.055, 0.07)) / vec2(0.89, 0.74); // 下面留宽边
	vec3 c = pale;
	if (min(min(u.x, 1.0 - u.x), min(u.y, 1.0 - u.y)) < 0.014) c = dark;
	if (p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0) {
		vec2 px = vec2(132.0, 88.0);
		vec2 q = (floor(p * px) + 0.5) / px;
		float l = dot(texture(shot, q).rgb, vec3(0.3, 0.59, 0.11));
		l = smoothstep(0.02, 0.55, l);
		float flip = step(0.55, dev);
		l = mix(1.0 - l, l, flip);
		l = mix(1.0, l, clamp(dev * 2.4, 0.0, 1.0));
		c = l > bayer(p * px) * 0.85 + 0.08 ? pale : dark;
	}
	if (burn > 0.0 && left < 0.07) c = dark;
	ALBEDO = c;
	ALPHA = 1.0;
}

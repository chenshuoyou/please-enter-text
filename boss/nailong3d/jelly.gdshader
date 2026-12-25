shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
// 奶龙：同一批模型换九种颜色。贴图里的黄皮和白肚皮各自换色，眼睛手脚不动；两档明暗加一块硬高光，像果冻
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 skin : source_color = vec3(0.98, 0.78, 0.22);
uniform vec3 belly : source_color = vec3(0.98, 0.90, 0.74);
uniform vec3 deep : source_color = vec3(0.80, 0.42, 0.20);
uniform float recol = 1.0;
uniform float mono = 0.0;        // 1 = 不管贴图颜色，整个用皮肤色
uniform float stone = 0.0;       // 石化
uniform float metal = 0.0;       // 金身
uniform float gloss = 1.0;
uniform float hand_top = 0.48;   // 脏黑换色只管到这个高度，再往上是眼睛和嘴
uniform float mir = 1.0;         // 左右镜像时是 -1：双面材质在镜像下法线会反，要翻回来
uniform float clean = 9.0;        // 高过这条线的脏点抹掉（倒爬那张肚皮上有几个黑点）
uniform vec3 key = vec3(-0.45, 0.62, 0.64);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float alpha = 1.0;
uniform float bias = 0.9;
uniform vec3 hole = vec3(0.0);   // 主角被挡住时，在他身边开个小窗
uniform float hole_k = 0.0;
#include "res://boss/nailong3d/jelly_move.gdshaderinc"
varying vec4 vclip;
varying vec3 vhole;
varying vec3 vo;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	vo = VERTEX;
	jelly(VERTEX, NORMAL);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * bias, 1.0);
	cp.z = c2.z / c2.w * cp.w;
	vclip = cp;
	vec4 hc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hole, 1.0);
	vhole = vec3(hc.xy / max(hc.w, 0.001), 1.25 * abs(PROJECTION_MATRIX[1][1]) / max(hc.w, 0.001));
	POSITION = cp;
}
void fragment() {
	if (hole_k > 0.01) {
		vec2 hq = vclip.xy / vclip.w - vhole.xy;
		hq.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		if (bayer(FRAGCOORD.xy) < hole_k * 0.85 * (1.0 - smoothstep(vhole.z * 0.62, vhole.z * 1.2, length(hq)))) discard;
	}
	if (alpha < 0.99 && bayer(FRAGCOORD.xy) > alpha) discard;
	vec3 s = texture(tex, UV).rgb;
	float mx = max(s.r, max(s.g, s.b));
	float mn = min(s.r, min(s.g, s.b));
	float d = max(mx - mn, 0.0001);
	float sat = d / max(mx, 0.001);
	float hue = (mx == s.r) ? (s.g - s.b) / d / 6.0 : ((mx == s.g) ? (2.0 + (s.b - s.r) / d) / 6.0 : (4.0 + (s.r - s.g) / d) / 6.0);
	float warm = smoothstep(0.02, 0.07, hue) * (1.0 - smoothstep(0.20, 0.25, hue));
	float ks = warm * smoothstep(0.24, 0.38, sat) * smoothstep(0.30, 0.46, mx);
	float kb = (1.0 - smoothstep(0.24, 0.38, sat)) * smoothstep(0.58, 0.72, mx) * step(s.b, s.r + 0.02);
	float cl = step(clean, (vo.y - org.y) / tall) * (1.0 - ks) * (1.0 - kb);
	ks = max(ks, cl);
	mx = mix(mx, 0.93, cl);
	vec3 base = pow(s, vec3(2.2));
	base = mix(base, skin * mix(1.0, pow(clamp(mx / 0.95, 0.0, 1.1), 1.6), 0.70), ks * recol);
	base = mix(base, belly * mix(1.0, pow(clamp(mx / 0.93, 0.0, 1.1), 1.8), 0.75), kb * recol);
	base = mix(base, skin * (0.62 + 0.48 * mx), mono);
	float kd = (1.0 - ks) * (1.0 - kb) * (1.0 - smoothstep(0.42, 0.56, mx)) * (1.0 - smoothstep(hand_top - 0.04, hand_top + 0.04, (vo.y - org.y) / tall)) * recol; // 手脚那几块脏黑，换成同色系的深色
	base = mix(base, mix(deep, skin, 0.35) * (0.72 + 0.4 * mx), kd * 0.92);
	vec3 n = normalize(NORMAL) * mir;
	float l = dot(n, normalize(key));
	float lit = smoothstep(-0.05, 0.01, l);
	vec3 dark = base * mix(vec3(0.62, 0.50, 0.56), deep, 0.45 * max(ks, mono));
	if (stone > 0.001) {
		float a = n3(vo * 6.0); float b = n3(vo * 21.0);
		float crack = 1.0 - smoothstep(0.012, 0.035, abs(n3(vo * 3.1 + 7.0) - 0.5));
		vec3 st = mix(vec3(0.22, 0.225, 0.24), vec3(0.42, 0.42, 0.41), step(0.42, a * 0.7 + b * 0.3)) * (0.55 + 0.5 * mx);
		st = mix(st, vec3(0.05), crack * 0.85);
		base = mix(base, st, stone);
		dark = mix(dark, st * 0.45, stone);
	}
	if (metal > 0.001) {
		float band = n.y * 0.6 + n.x * 0.35 + 0.15 * sin(n.y * 9.0);
		vec3 g = mix(skin * 0.42, skin, step(-0.05, band));
		g = mix(g, vec3(1.0, 0.86, 0.45), step(0.42, band));
		g *= 0.62 + 0.42 * mx;
		base = mix(base, g, metal * step(0.12, mx));
		dark = mix(dark, base * 0.45, metal);
	}
	vec3 c = mix(dark, base, lit);
	float fr = 1.0 - abs(n.z);
	c = mix(c, base * 1.25 + vec3(0.03), smoothstep(0.62, 0.70, fr) * smoothstep(0.25, 0.40, l) * 0.65); // 边上透光
	float gs = gloss * (1.0 - stone);
	c = mix(c, vec3(1.0, 0.98, 0.92), smoothstep(0.962, 0.972, dot(n, normalize(vec3(-0.42, 0.52, 0.74)))) * 0.62 * gs);
	c = mix(c, vec3(1.0, 0.98, 0.92), smoothstep(0.989, 0.993, dot(n, normalize(vec3(-0.10, 0.62, 0.78)))) * 0.50 * gs);
	ALBEDO = mix(c, flash.rgb, flash.a);
	ALPHA = 1.0;
}

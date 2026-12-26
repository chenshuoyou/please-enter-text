shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 全游戏唯一的一种地面预警：一圈细线 + 从里往外涨满的淡底色，涨满就是打下来的那一刻。
// 不闪、不发光、没有斜纹箭头。形状和伤害判定用同一组尺寸。

uniform int shape = 0; // 0 圆 1 长条 2 扇形 3 圆环
uniform vec2 plane_size = vec2(4.0);
uniform float radius = 2.0;
uniform float inner = 0.0;
uniform float half_angle = 0.6;
uniform vec2 rect_size = vec2(2.0, 6.0);
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float focus = 1.0; // 1 = 马上要落、又在你身边；越小越淡，只剩一圈线
uniform vec3 tint : source_color = vec3(0.9, 0.05, 0.1);
uniform float ink = 0.0; // 大于 0 = 印刷版（1 = 半个场子的大色块，永远最清楚；0.5 = 小块，照样分主次）：一出来就是实色大色块加黑框，网点越印越大，连成一片就落下来。给半个场子那么大、地面又很亮的招用
uniform vec3 dots : source_color = vec3(0.1, 0.0, 0.1);

void fragment() {
	vec2 p = (UV - 0.5) * plane_size;
	float r = length(p);
	float d;
	float t;
	if (shape == 1) {
		d = max(abs(p.x) - rect_size.x * 0.5, abs(p.y) - rect_size.y * 0.5);
		t = 0.5 - p.y / rect_size.y; // 前方是 -Z
	} else if (shape == 2) {
		float a = abs(atan(p.x, -p.y));
		float side = (a - half_angle) * max(r, 0.001);
		d = max(r - radius, side);
		t = r / radius;
	} else if (shape == 3) {
		d = max(r - radius, inner - r);
		t = (r - inner) / max(radius - inner, 0.01);
	} else {
		d = r - radius;
		t = r / radius;
	}
	float inside = 1.0 - smoothstep(-0.02, 0.02, d);
	float late = smoothstep(0.72, 1.0, progress);
	float w = mix(0.075, 0.13, late);
	float line = smoothstep(-w - 0.025, -w, d) * inside;
	float filled = 1.0 - smoothstep(progress - 0.012, progress + 0.012, t);
	float a = 0.045 + filled * mix(0.15, 0.34, late);
	a *= 1.0 + 1.5 * smoothstep(0.08, 0.03, dot(tint, vec3(0.2126, 0.7152, 0.0722))); // 深色预警叠在亮地上容易看不出来，加重一点
	a *= mix(1.0, 0.5, smoothstep(5.0, 13.0, shape == 1 ? min(rect_size.x, rect_size.y) : radius)); // 半个场子那么大的，底色再淡一半
	a = mix(a * mix(0.3, 1.0, focus), mix(0.32, 0.95, focus), line);
	vec3 col = mix(tint, vec3(1.0, 0.95, 0.88), line * late * 0.45);
	// 线外面一道细暗边：地面和预警同色的画里也分得出来
	float shade = smoothstep(0.07, 0.03, d) * (1.0 - inside);
	col = mix(col, vec3(0.05, 0.03, 0.04), shade);
	ALBEDO = col;
	ALPHA = max(a * inside, shade * 0.42 * focus) * fade;
	if (ink > 0.01) {
		bool big = ink > 0.9;
		vec2 g = vec2(p.x + p.y, p.x - p.y) * 0.62; // 斜 45 度排的网点
		float far = length(fract(g) - 0.5);
		float dot_k = 1.0 - smoothstep(-0.03, 0.03, far - mix(0.16, 0.74, progress * progress));
		float fw = big ? 0.34 : 0.14;
		float frame = smoothstep(-fw - 0.03, -fw, d);
		ALBEDO = mix(mix(tint, dots, dot_k), vec3(0.03, 0.02, 0.04), frame);
		ALPHA = mix(0.86 + 0.08 * dot_k, 1.0, frame) * inside * fade * (big ? 1.0 : mix(0.4, 0.92, focus));
	}
}

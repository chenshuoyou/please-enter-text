shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
// 浮世绘的浪：靛蓝底、浅蓝条纹顺着浪往上流、米白泡沫爪子。没有贴图，全是算出来的。
#include "res://fx/sea/sea_body.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.10, 0.23, 0.42);
uniform vec3 mid : source_color = vec3(0.17, 0.42, 0.66);
uniform vec3 pale : source_color = vec3(0.62, 0.78, 0.86);
uniform vec3 foam : source_color = vec3(0.985, 0.955, 0.875);
uniform vec3 ink : source_color = vec3(0.06, 0.12, 0.22);
varying vec2 q;
varying vec2 uv_;
varying vec2 kind_;
void vertex() {
	vec3 v = VERTEX; vec3 n = NORMAL; vec2 qq;
	uv_ = UV; kind_ = UV2;
	sea_vertex(MODEL_MATRIX, UV, UV2, v, n, 0.0, qq);
	q = qq;
	VERTEX = v; NORMAL = n;
}
void fragment() {
	float u = uv_.y;
	float s = q.x + q.y;
	float flow = u * 5.0 - TIME * 2.4;
	// 条纹：顺着浪往上流，粗细不匀
	float wob = noise(vec2(s * 1.4, flow)) * 0.9;
	float st = fract(s * 1.15 + wob * 0.45 + sin(u * 4.0) * 0.18);
	vec3 col = mix(deep, mid, step(0.42, st));
	col = mix(col, pale, step(0.42, st) * (1.0 - step(0.56, st)));
	if (kind_.y > 0.5) { // 截面封口：一圈一圈的浪纹
		float rr = fract(length(vec2(uv_.x - 0.62, (u - 0.62) * 1.05)) * 5.5 - TIME * 1.3 + noise(vec2(uv_.x, u) * 5.0) * 0.35);
		col = mix(deep, mid, step(0.40, rr)); col = mix(col, pale, step(0.40, rr) * (1.0 - step(0.55, rr)));
		float edge = smoothstep(0.70, 0.74, u + noise(vec2(uv_.x * 9.0, TIME * 2.0)) * 0.20);
		col = mix(col, foam, edge);
	} else {
		// 泡沫：浪尖到唇边整片白，边缘是一格一格的花边，下面还飘几粒
		float lace = cells(vec2(s * 2.3, u * 9.0 - TIME * 1.2), TIME * 1.5).x;
		float top = smoothstep(0.30, 0.58, u) * (1.0 - smoothstep(0.70, 0.80, u));
		float f = top * 1.25 + (0.55 - lace) * 0.75;
		f = max(f, kind_.x * 2.0);
		f = mix(f, f + 1.2, smoothstep(0.0, 0.5, gone));
		float body = step(0.62, f);
		float line = step(0.50, f) * (1.0 - body);
		col = mix(col, ink, line * 0.9);
		// 泡沫背光那面压一点淡蓝，不至于一片死白
		vec3 fo = mix(foam, pale, step(0.66, u) * 0.55 * (1.0 - kind_.x));
		fo = mix(fo, pale, step(lace, 0.16) * 0.6);
		col = mix(col, fo, body);
	}
	if (gone > 0.0) {
		float hole = cells(vec2(s * 1.6, u * 6.0), TIME).x + noise(vec2(s, u) * 6.0) * 0.25;
		if (hole < gone * 1.15) discard;
	}
	ALBEDO = pow(col, vec3(1.0));
	ALPHA = 1.0; // 进半透明队列：画在画风滤镜上面
}

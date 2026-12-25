shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一圈圈往外推的黑环，每圈有两个缺口
uniform vec2 mid = vec2(0.0);
uniform vec4 ring[6]; // 半径 缺口角度 厚度 半个缺口多宽
uniform vec2 half_size = vec2(18.0, 13.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 d = wp.xz - mid;
	float r = length(d), a = atan(d.y, d.x);
	vec3 c = vec3(0.0);
	float al = 0.0;
	for (int i = 0; i < 6; i++) {
		if (ring[i].x <= 0.1) continue;
		float g = abs(mod(a - ring[i].y + 1.5707963, 3.14159265) - 1.5707963); // 到最近缺口的角度
		float side = (g - ring[i].w) * r;      // >0 在环上
		float t = abs(r - ring[i].x) - ring[i].z;
		float in_ = max(t, -side);
		float body = 1.0 - smoothstep(-0.04, 0.02, in_);
		float ln = 1.0 - smoothstep(0.08, 0.14, abs(in_ + 0.06));
		float st = step(0.5, fract(a * 22.0 / 6.2831853 + r * 0.6));
		vec3 q = mix(vec3(0.008, 0.006, 0.012), vec3(0.95), st * 0.85);
		q = mix(q, vec3(1.0, 0.26, 0.08), ln);
		c = mix(c, q, max(body, ln));
		al = max(al, max(body, ln) * 0.95);
	}
	vec2 e = half_size - abs(wp.xz);
	ALBEDO = c;
	ALPHA = al * step(0.0, min(e.x, e.y));
}

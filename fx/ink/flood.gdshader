shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 墨染江湖：墨从四周漫进来，只剩几个圆是留白。墨里带一道道淡墨水纹
uniform vec2 spots[3];
uniform float spot_r = 2.8;
uniform vec2 mid;
uniform float reach = 15.0;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float boom = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.1 + 7.0) * 0.30 + vn(p * 4.3 + 3.0) * 0.15; }
void fragment() {
	vec2 p = wp.xz;
	float d = 999.0; vec2 c = vec2(0.0);
	for (int i = 0; i < 3; i++) { float k = distance(p, spots[i]); if (k < d) { d = k; c = p - spots[i]; } }
	float a = atan(c.y, c.x);
	float r = spot_r + 0.16 * sin(a * 7.0 + 1.0) * vn(vec2(a * 2.0, 3.0)) ;
	float out_k = step(r, d);
	float n = fbm(p * 0.42 + vec2(TIME * 0.10, 0.0));
	float rim = length(p - mid) / reach;           // 外面先黑
	float wet = step(1.12 - progress * 1.28, 0.62 * rim + 0.50 * n) * step(rim, 1.0 - 0.10 * n);
	float wave = fbm(p * vec2(0.35, 1.3) + vec2(n * 2.0 + TIME * 0.25, TIME * 0.12));
	float line = smoothstep(0.035, 0.0, abs(fract(wave * 5.0) - 0.5) - 0.02);
	vec3 ink = mix(vec3(0.012, 0.014, 0.024), vec3(0.055, 0.065, 0.10), smoothstep(0.35, 0.7, wave));
	ink = mix(ink, vec3(0.30, 0.34, 0.42), line * 0.55);
	ink = mix(ink, vec3(1.0, 0.97, 0.88), boom);
	float ring = step(abs(d - r - 0.10), 0.10 + 0.10 * vn(vec2(a * 5.0, 1.0)));
	vec3 col = mix(vec3(0.97, 0.95, 0.88), ink, out_k);
	col = mix(col, vec3(0.02, 0.022, 0.03), ring);
	ALBEDO = col;
	ALPHA = max(wet * out_k * 0.97, max(ring, (1.0 - out_k) * 0.55) * smoothstep(0.0, 0.15, progress)) * step(1.0 - fade, 0.02 + 0.98 * n);
}

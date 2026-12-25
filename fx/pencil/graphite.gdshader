shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 铅笔线：几条并排的线从起点画到终点，有轻有重、有纸的颗粒；消失时像被橡皮一点点擦掉，不是整块变淡
uniform vec2 size = vec2(2.0, 10.0);
uniform float draw = 1.0;
uniform float erase = 0.0;
uniform float lines = 5.0;
uniform float seed = 0.0;
uniform float heavy = 1.0;
uniform vec3 lead : source_color = vec3(0.13, 0.13, 0.16);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = 1.0 - UV.y;                 // 0 起点 1 终点
	float along = s * size.y;
	float x = UV.x * lines + (noise(vec2(along * 0.22, seed)) - 0.5) * 0.7;
	float id = floor(x);
	float f = fract(x) - 0.5;
	float r = hash(vec2(id, seed));
	f += (noise(vec2(along * 0.5, id * 7.3 + seed)) - 0.5) * 0.55;
	float a0 = r * 0.05;
	float a1 = 1.0 - hash(vec2(id + 3.0, seed)) * 0.07;
	float head = mix(a0, a1, clamp(draw * 1.3 - r * 0.3, 0.0, 1.0));
	if (s < a0 || s > head || id < 0.0 || id >= lines) discard;
	float taper = smoothstep(0.0, 0.8, (s - a0) * size.y) * smoothstep(0.0, 1.6, (head - s) * size.y + step(0.999, draw) * 0.4);
	float w = (0.20 + 0.16 * noise(vec2(along * 1.1, id * 3.1 + seed))) * mix(0.35, 1.0, taper) * heavy;
	float press = 1.0 - smoothstep(w * 0.35, w, abs(f));
	float grain = noise(wp.xz * 11.0) * 0.45 + noise(wp.xz * 31.0) * 0.55;
	if (press < grain * 0.75 + erase * 1.05) discard;
	ALBEDO = lead;
	ALPHA = 0.88;
}

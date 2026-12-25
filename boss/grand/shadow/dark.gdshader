shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 关灯：整块地黑下来，只剩灯底下一圈亮；黑里有眼睛在眨，影子的指头往亮处伸
uniform vec2 lamp = vec2(0.0);
uniform float r = 4.6;
uniform float k = 0.0;       // 黑到几成
uniform float reach = 0.0;   // 指头伸进来多少（快要扑过来时）
uniform float snap = 0.0;    // 扑过来那一下
varying vec3 wp;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 v = wp.xz - lamp;
	float d = length(v), a = atan(v.y, v.x);
	float f = pow(abs(sin(a * 7.0 + sin(TIME * 1.3 + a * 2.0) * 0.4)), 5.0) * (0.35 + reach * 0.95);
	float edge = r - f;
	float out_k = smoothstep(edge - 0.10, edge + 0.22, d);
	float ring = (1.0 - smoothstep(0.05, 0.16, abs(d - r))) * (0.35 + 0.65 * reach);
	// 眼睛
	vec2 c = floor(wp.xz / 3.4), q = (fract(wp.xz / 3.4) - 0.5) * 3.4;
	float s = h1(c), blink = step(0.12, fract(TIME * (0.16 + s * 0.2) + s * 7.0)) * step(0.52, s);
	q -= (vec2(h1(c + 3.1), h1(c + 7.7)) - 0.5) * 1.5;
	float tall = mix(1.0, 1.7, reach);
	float ey = min(length((q - vec2(-0.20, 0.0)) * vec2(1.0, 0.8 / tall)), length((q - vec2(0.20, 0.0)) * vec2(1.0, 0.8 / tall)));
	float eyes = (1.0 - smoothstep(0.075, 0.11, ey)) * blink * out_k * smoothstep(0.7, 1.0, k);
	vec3 dark = mix(vec3(0.075, 0.060, 0.175), vec3(0.36, 0.30, 0.72), snap);
	ALBEDO = mix(mix(dark, vec3(1.0, 0.74, 0.48), eyes), vec3(1.0, 0.90, 0.66), ring * (1.0 - snap));
	ALPHA = clamp(max(out_k * k * 0.96, max(eyes, ring * k)), 0.0, 1.0);
}

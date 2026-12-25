shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 全场大招：整块擂台慢慢变满，只有几个圆圈里是安全的。kind 0 涨水 1 曝光
uniform int kind = 0;
uniform vec2 spots[3];
uniform float spot_r = 2.9;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float boom = 0.0;
uniform sampler2D water_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = 999.0;
	vec2 at = vec2(0.0);
	for (int i = 0; i < 3; i++) { float k = distance(wp.xz, spots[i]); if (k < d) { d = k; at = wp.xz - spots[i]; } }
	float out_k = smoothstep(spot_r - 0.05, spot_r + 0.05, d);
	float ring = 1.0 - smoothstep(0.06, 0.16, abs(d - spot_r));
	if (kind == 0) {
		// 池面顺着水纹慢慢晃，越涨越深
		vec2 sway = vec2(sin(wp.z * 1.1 + TIME * 1.6), cos(wp.x * 0.9 + TIME * 1.2)) * 0.035;
		vec3 water = texture(water_tex, wp.xz / 7.0 + sway + vec2(0.0, TIME * 0.05)).rgb;
		water = mix(water * vec3(0.62, 0.72, 0.95), vec3(0.95, 0.98, 1.0), boom * 0.8);
		vec4 leaf = texture(leaf_tex, at / (spot_r * 2.0) + 0.5);
		float on_leaf = leaf.a * (1.0 - out_k);
		ALBEDO = mix(mix(water, leaf.rgb * 1.1, on_leaf), vec3(1.0, 0.93, 0.62), ring);
		ALPHA = clamp(max(mix(0.25, 0.95, progress), on_leaf) + ring, 0.0, 1.0) * fade;
	} else {
		vec2 c = floor(wp.xz * 7.0);
		float chk = mod(c.x + c.y, 2.0);
		float on = step(fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453), progress * 0.92 + boom);
		vec3 lit = vec3(0.90, 0.85, 0.68);
		ALBEDO = mix(vec3(0.015, 0.02, 0.025), lit, max(out_k * on, ring));
		ALPHA = clamp(mix(0.94, max(on * 0.96, 0.18 * chk), out_k) + ring, 0.0, 1.0) * fade;
	}
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
// 一张会弯的书页：网格沿 +X 铺开（书脊在 x=0），bend 是翻动时弯多少，两面可以是不同的字
uniform sampler2D front : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back : source_color, filter_linear_mipmap_anisotropic;
uniform float bend = 0.0;
uniform float wide = 2.7;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dim = 1.0;
varying float sh;
void vertex() {
	float u = VERTEX.x / wide;
	float a = bend * u;
	vec3 p = VERTEX;
	p.x = VERTEX.x * cos(a);
	p.z = VERTEX.z + VERTEX.x * sin(a) * 0.8;
	VERTEX = p;
	sh = 1.0 - 0.20 * abs(bend) * u - 0.10 * smoothstep(0.16, 0.0, u);
}
void fragment() {
	vec3 c = FRONT_FACING ? texture(front, UV).rgb : texture(back, vec2(1.0 - UV.x, UV.y)).rgb;
	float e = min(min(UV.x, 1.0 - UV.x) * 0.72, min(UV.y, 1.0 - UV.y));
	c = mix(vec3(0.045, 0.03, 0.04), c * step(0.0, 1.0), step(0.007, e));
	c *= mix(1.0, floor(sh * 6.0 + 0.5) / 6.0, 0.8) * dim;
	ALBEDO = mix(c, flash.rgb, flash.a);
	ALPHA = 1.0;
}

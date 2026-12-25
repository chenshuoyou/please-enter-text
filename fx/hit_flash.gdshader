shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 剪影闪：不管原图多黑多白，整个人盖成一个纯色。原来的“调亮”对黑衣服没用。
uniform sampler2D tex : source_color, filter_linear;
uniform vec4 col : source_color = vec4(1.0);

void vertex() {
	VERTEX.z += 0.015;
}

void fragment() {
	float a = texture(tex, UV).a;
	ALBEDO = col.rgb;
	ALPHA = smoothstep(0.35, 0.6, a) * col.a;
}

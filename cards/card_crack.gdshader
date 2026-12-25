shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 牌面裂纹：从敲击点一路裂到牌边
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);

void fragment() {
	if (UV.x > amount * 1.15 - 0.02) {
		discard;
	}
	ALBEDO = line_color.rgb * mix(1.6, 2.6, amount);
}

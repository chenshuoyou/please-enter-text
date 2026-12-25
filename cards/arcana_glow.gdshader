shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

// 光柱：底部最亮，往上渐隐，竖向流动的光纹
uniform vec4 tint : source_color = vec4(1.0, 0.94, 0.7, 1.0);
uniform float strength = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float up = pow(clamp(UV.y, 0.0, 1.0), 1.4);
	float streak = 0.72 + 0.28 * sin(UV.x * 75.0 + sin(UV.y * 9.0 + TIME * 9.0) * 1.2);
	ALBEDO = tint.rgb * strength;
	ALPHA = clamp(up * streak * fade * 0.8, 0.0, 1.0);
}

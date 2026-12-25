shader_type canvas_item;
// 头像贴纸描边：内圈偏黄米白，外圈细黑线；另带挨打闪白、泛红
uniform float flash = 0.0;
uniform float red = 0.0;
uniform vec4 outline_color : source_color = vec4(0.95, 0.89, 0.74, 1.0);
uniform vec4 edge_color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
uniform float outline_uv = 0.032;
uniform float edge_uv = 0.013;
// 身体部分（UV.y 大于 side_clip_from_y）超出框左右边的像素裁掉，头部可以冲出框
uniform vec2 side_clip = vec2(0.0, 1.0);
uniform float side_clip_from_y = 2.0;
uniform float bottom_clip = 2.0; // UV.y 超过它的像素裁掉（框的下边）

void fragment() {
	if (UV.y > bottom_clip || (UV.y > side_clip_from_y && (UV.x < side_clip.x || UV.x > side_clip.y))) {
		discard;
	}
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	c.rgb = mix(c.rgb, vec3(0.86, 0.16, 0.2), red);
	if (c.a < 0.5) {
		float inner = 0.0;
		float outer = 0.0;
		for (int i = 0; i < 16; i++) {
			float ang = float(i) * 6.2831853 / 16.0;
			vec2 d = vec2(cos(ang), sin(ang));
			inner = max(inner, texture(TEXTURE, clamp(UV + d * outline_uv, 0.0, 1.0)).a);
			inner = max(inner, texture(TEXTURE, clamp(UV + d * outline_uv * 0.5, 0.0, 1.0)).a);
			outer = max(outer, texture(TEXTURE, clamp(UV + d * (outline_uv + edge_uv), 0.0, 1.0)).a);
		}
		vec4 o = vec4(0.0);
		if (inner > 0.5) {
			o = outline_color;
		} else if (outer > 0.5) {
			o = edge_color;
		}
		c = mix(o, c, c.a);
	}
	COLOR = c; // 注意：Godot 4 里 COLOR 已经乘过贴图透明度，再乘会把描边乘没
}

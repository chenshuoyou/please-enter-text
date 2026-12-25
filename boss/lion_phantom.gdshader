shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D lion_tex : source_color, filter_linear_mipmap;
uniform float opacity : hint_range(0.0, 1.0) = 0.65;
uniform float rage_level : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wave_strength : hint_range(0.0, 0.12) = 0.028;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// 仅绕 Y 轴朝向镜头（立牌式 billboard，不随相机俯角歪倒）
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = cam_pos - world_origin;
	to_cam.y = 0.0;
	if (length(to_cam) < 0.001) {
		to_cam = vec3(0.0, 0.0, 1.0);
	}
	vec3 z_axis = normalize(to_cam);
	vec3 y_axis = vec3(0.0, 1.0, 0.0);
	vec3 x_axis = normalize(cross(y_axis, z_axis));

	vec3 scale_v = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	mat4 bb = mat4(
		vec4(x_axis * scale_v.x, 0.0),
		vec4(y_axis * scale_v.y, 0.0),
		vec4(z_axis * scale_v.z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	float t = TIME * mix(2.8, 4.4, rage_level);
	vec2 uv = UV;

	// 火焰状扰动：仅顶部鬃毛与最外缘轻幅摇曳，狮脸与轮廓始终清晰锐利
	float top_w = clamp(1.0 - uv.y, 0.0, 1.0);
	float edge_w = smoothstep(0.26, 0.52, length(uv - vec2(0.5, 0.46)));
	float wob_mask = clamp(top_w * 0.45 + edge_w * 0.72, 0.0, 1.0);

	float n1 = noise2(vec2(uv.x * 5.0, uv.y * 5.0 + t * 1.35)) - 0.5;
	float n2 = noise2(vec2(uv.x * 11.0 - t * 0.6, uv.y * 9.0 + t * 2.2)) - 0.5;
	float amp = wave_strength * mix(0.70, 1.15, rage_level) * wob_mask;

	vec2 warped_uv = uv + vec2(n1 * amp + n2 * amp * 0.50, (n2 * 0.50 - 0.16) * amp);
	vec4 tex = texture(lion_tex, clamp(warped_uv, vec2(0.002), vec2(0.998)));
	if (tex.a < 0.05) {
		discard;
	}

	// 底部仅极短渐隐，保持狮头、鬃毛与双爪整体清晰饱满
	float bottom_fade = smoothstep(1.00, 0.86, uv.y + n1 * 0.06);

	// 保留 P5 剪纸黑描边轮廓清晰度，同时强化红金火焰发光
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float is_outline = 1.0 - smoothstep(0.08, 0.24, lum);
	float flame_pulse = 0.92 + 0.10 * sin(t * 3.1 + uv.y * 8.0);
	float gold_mask = smoothstep(0.42, 0.82, tex.r * 0.55 + tex.g * 0.45 - tex.b * 0.4);
	vec3 spirit_tint = mix(vec3(1.24, 0.22, 0.20), vec3(1.42, 0.96, 0.30), gold_mask);
	vec3 col = mix(tex.rgb, tex.rgb * spirit_tint, (0.48 + 0.34 * rage_level) * (1.0 - is_outline * 0.75)) * flame_pulse;

	// 二阶段与咆哮闪光提亮
	col += vec3(0.46, 0.16, 0.04) * rage_level * (0.30 + 0.70 * gold_mask) * (1.0 - is_outline * 0.85);
	col = mix(col, vec3(1.4, 1.15, 0.65), flash_amount * 0.72);

	ALBEDO = col;
	// 轮廓线略提高不透明度，让一阶段半透明时也一眼轮廓分明，二阶段更加凝实
	float alpha_boost = mix(1.0, 1.18, is_outline);
	ALPHA = clamp(tex.a * opacity * alpha_boost * mix(0.72, 1.0, bottom_fade), 0.0, 1.0);
}

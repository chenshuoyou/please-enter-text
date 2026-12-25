shader_type canvas_item;

uniform float heat_level : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}

	// 猫脸中心区域红温最浓，向身子与边缘平滑递减
	vec2 face_delta = (UV - vec2(0.50, 0.45)) / vec2(0.38, 0.36);
	float face_d = length(face_delta);
	float face_mask = 1.0 - smoothstep(0.32, 1.38, face_d);

	// 保护最外圈纯黑描边与高亮低饱和米白贴纸边（橘猫毛饱和度 > 0.30，米白边饱和度 < 0.24）
	float max_c = max(tex.r, max(tex.g, tex.b));
	float min_c = min(tex.r, min(tex.g, tex.b));
	float sat = (max_c > 0.001) ? ((max_c - min_c) / max_c) : 0.0;
	float is_sticker_rim = smoothstep(0.84, 0.94, max_c) * (1.0 - smoothstep(0.14, 0.25, sat));
	float is_dark_line = 1.0 - smoothstep(0.05, 0.14, max_c);
	float fur_keep = (1.0 - is_sticker_rim * 0.82) * (1.0 - is_dark_line * 0.85);

	float pulse = 0.92 + 0.08 * sin(time_sec * 18.0);
	float h = clamp(heat_level * pulse, 0.0, 1.0);
	float weight = h * mix(0.42, 0.96, face_mask) * fur_keep;

	// 强对比红温滤镜：压低绿蓝通道、拉高红通道，让猫脸明显涨成灼热番茄红/猩红，五官依然锐利
	vec3 flushed = vec3(
		min(1.0, tex.r * 1.18 + 0.24 * h),
		tex.g * mix(1.0, 0.22, weight),
		tex.b * mix(1.0, 0.18, weight)
	);
	vec3 hot_tint = mix(tex.rgb, flushed, clamp(weight * 1.15, 0.0, 1.0));

	COLOR = vec4(clamp(hot_tint, 0.0, 1.0), tex.a) * COLOR;
}

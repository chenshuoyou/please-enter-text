shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// 外扩反面壳（Inverted Hull）三渲二黑描边着色器：
// - 与 toon_paper.gdshader 共享完全一致的 crumple 顶点变形
// - 屏幕空间自适应像素宽度（默认 3px），纯色 #141012
// - 支持从顶点 COLOR 读取平滑外扩法线，避免平直着色棱边在反面外扩时裂开

uniform vec4 outline_color : source_color = vec4(0.0784, 0.0627, 0.0706, 1.0); // #141012
uniform float outline_px : hint_range(0.0, 12.0) = 3.0;
uniform bool use_smooth_normal_from_color = true;

uniform float crumple : hint_range(0.0, 1.0) = 0.0;
uniform float crumple_seed = 0.0;
uniform float card_half_w = 0.89;
uniform float card_half_h = 1.24;


vec3 apply_crumple(vec3 p, float c, float seed, float hw, float hh) {
	if (c <= 0.0001) {
		return p;
	}
	float u = clamp(p.x / max(hw, 0.01), -1.0, 1.0);
	float v = clamp(p.y / max(hh, 0.01), -1.0, 1.0);

	float s1 = seed * 3.17;
	float s2 = seed * 5.73 + 1.4;
	float f1 = abs(sin((u * 3.4 + v * 2.1) + s1)) * 2.0 - 1.0;
	float f2 = abs(sin((u * 2.2 - v * 3.9) + s2)) * 2.0 - 1.0;
	float f3 = cos((u * 5.6 + v * 4.7) + s1 * 1.7) * 0.55;
	float ridge = f1 * 0.48 + f2 * 0.36 + f3 * 0.16;

	float r2 = u * u + v * v;
	float edge_fold = smoothstep(0.18, 1.45, r2);

	float squeeze = mix(1.0, 0.32, c * c);
	vec2 xy_fold = p.xy * squeeze;
	xy_fold -= vec2(u, v) * edge_fold * c * 0.22 * vec2(hw, hh);
	xy_fold += vec2(f2, -f1) * sin(c * 3.14159265) * 0.16;

	float z_buckle = ridge * sin(c * 2.90) * 0.52 + (edge_fold - 0.45) * c * 0.40;
	float z_out = p.z * mix(1.0, 0.35, c) + z_buckle;
	vec3 folded = vec3(xy_fold, z_out);

	float z_sign = p.z >= 0.0 ? 1.0 : -1.0;
	vec3 raw_dir = vec3(u * 0.90 + f2 * 0.35, v * 0.95 - f1 * 0.35, z_sign * 0.55 + ridge * 1.15);
	vec3 ball_dir = normalize(raw_dir + vec3(0.0, 0.0, 0.01));
	float ball_r = 0.32 + 0.075 * ridge;
	vec3 ball_pos = ball_dir * ball_r;

	return mix(folded, ball_pos, smoothstep(0.60, 1.0, c));
}


void vertex() {
	vec3 pos = VERTEX;
	vec3 ext_n = use_smooth_normal_from_color ? normalize(COLOR.rgb * 2.0 - 1.0) : normalize(NORMAL);

	if (crumple > 0.0001) {
		pos = apply_crumple(VERTEX, crumple, crumple_seed, card_half_w, card_half_h);
		// 揉纸团收拢到后期时，沿径向平稳外扩避免内折穿透
		vec3 radial_n = normalize(pos + vec3(0.0, 0.0, 0.001));
		ext_n = normalize(mix(ext_n, radial_n, smoothstep(0.20, 0.75, crumple)));
	}

	vec4 view_pos = MODELVIEW_MATRIX * vec4(pos, 1.0);
	vec3 view_n = normalize(MODELVIEW_NORMAL_MATRIX * ext_n);

	// 依据相机深度与投影焦距计算 1 像素对应的视图空间尺寸（Vulkan 下 PROJECTION_MATRIX[1][1] 为负，必须取 abs）
	float dist = max(0.5, -view_pos.z);
	float px_world = (2.0 * dist) / (max(0.1, abs(PROJECTION_MATRIX[1][1])) * max(1.0, VIEWPORT_SIZE.y));
	view_pos.xyz += view_n * (outline_px * px_world);

	POSITION = PROJECTION_MATRIX * view_pos;
}


void fragment() {
	ALBEDO = outline_color.rgb;
}

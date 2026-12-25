shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_disabled, ambient_light_disabled;

// 三渲二平涂纸张着色器：
// - 2 档硬阶卡通光照（亮面 = 贴图原色，暗面 = 贴图色 × shadow_mult），无高光、无菲涅尔、无渐变
// - 暗面叠加轻微屏幕空间网点（P5 印刷质感）
// - 顶点 crumple（0->1）噪声折痕收拢变形，配合平直法线在 2 档光照下形成明暗块面

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_texture = true;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_alpha_scissor = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;

uniform float shadow_mult : hint_range(0.1, 1.0) = 0.72;
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.24;
uniform float dim_factor : hint_range(0.2, 1.0) = 1.0;

uniform bool flat_shading = false;
uniform bool enable_halftone = true;
uniform float halftone_strength : hint_range(0.0, 0.35) = 0.14;
uniform float halftone_cell_px : hint_range(3.0, 16.0) = 6.5;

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
	if (crumple > 0.0001) {
		vec3 p0 = apply_crumple(VERTEX, crumple, crumple_seed, card_half_w, card_half_h);
		float eps = 0.04;
		vec3 px = apply_crumple(VERTEX + vec3(eps, 0.0, 0.0), crumple, crumple_seed, card_half_w, card_half_h);
		vec3 py = apply_crumple(VERTEX + vec3(0.0, eps, 0.0), crumple, crumple_seed, card_half_w, card_half_h);
		vec3 raw_n = cross(px - p0, py - p0);
		float len_n = length(raw_n);
		if (len_n > 1e-5) {
			vec3 cr_n = raw_n / len_n;
			if (dot(cr_n, NORMAL) < 0.0) {
				cr_n = -cr_n;
			}
			NORMAL = normalize(mix(NORMAL, cr_n, clamp(crumple * 1.6, 0.0, 1.0)));
		}
		VERTEX = p0;
	}
}


void fragment() {
	vec4 tex = use_texture ? texture(albedo_tex, UV) : vec4(1.0);
	if (use_alpha_scissor && tex.a < alpha_scissor) {
		discard;
	}

	// 线性空间中做感知一致的压暗（pow 2.2）
	float dim_lin = pow(clamp(dim_factor, 0.05, 1.0), 2.2);
	ALBEDO = tex.rgb * base_color.rgb * dim_lin;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;

	// 平直着色或揉纸团时用视图空间三角面片法线，产生干脆的折痕块面
	if (flat_shading || crumple > 0.04) {
		vec3 raw_fn = cross(dFdx(VERTEX), dFdy(VERTEX));
		float fn_len = length(raw_fn);
		if (fn_len > 1e-6) {
			vec3 face_n = raw_fn / fn_len;
			if (dot(face_n, NORMAL) < 0.0) {
				face_n = -face_n;
			}
			float blend_f = flat_shading ? 1.0 : smoothstep(0.04, 0.20, crumple);
			NORMAL = normalize(mix(NORMAL, face_n, blend_f));
		}
	}
}


void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = step(shadow_threshold, ndl);

	// 亮面 = 1.0（原色），暗面 = pow(shadow_mult, 2.2)（sRGB 感知严格等于 0.72 倍）
	float dark_lin = pow(clamp(shadow_mult, 0.1, 1.0), 2.2);
	float shade = mix(dark_lin, 1.0, lit);

	if (enable_halftone && lit < 0.5) {
		// 屏幕空间 30° 旋转圆点阈值网点，仅叠加在暗面
		vec2 p = FRAGCOORD.xy;
		vec2 rp = vec2(0.8660254 * p.x - 0.5 * p.y, 0.5 * p.x + 0.8660254 * p.y);
		vec2 cell = fract(rp / halftone_cell_px) - 0.5;
		float dot_mask = step(length(cell), 0.25);
		shade *= mix(1.0, 1.0 - halftone_strength, dot_mask);
	}

	DIFFUSE_LIGHT += ALBEDO * shade * ATTENUATION;
}

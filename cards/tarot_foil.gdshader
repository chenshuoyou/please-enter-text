shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// 3D 全息塔罗牌着色器：
// - 插画保持平涂木刻感；箔光、金属感只出现在 foil_mask 标出的边框（紫卡、金卡）
// - 视线与法线夹角驱动彩虹色相偏移（全息箔衍射感）
// - 金线与徽章区域（foil_mask.r）镜面高光
// - 周期性斜向光带扫过 + 四角星点闪光
// - 逆位泛红光边晕

uniform sampler2D albedo_tex : source_color, filter_linear;
uniform sampler2D foil_mask_tex : filter_linear;

uniform int rarity = 0;
uniform float holo_strength : hint_range(0.0, 1.5) = 0.0;
uniform float gold_strength : hint_range(0.0, 1.5) = 0.0;
uniform float sweep_strength : hint_range(0.0, 1.5) = 0.0;
uniform float sparkle_strength : hint_range(0.0, 1.5) = 0.0;
uniform float reversed_tint : hint_range(0.0, 1.0) = 0.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float u_time = 0.0;
uniform vec4 accent_color : source_color = vec4(0.91, 0.77, 0.41, 1.0);
uniform vec4 reversed_color : source_color = vec4(1.0, 0.21, 0.27, 1.0);

vec3 hsv_to_rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}


float star_sparkle(vec2 uv, vec2 center, float size_scale, float phase) {
	vec2 d = (uv - center) * vec2(1.0, 1.666);
	float pulse = pow(0.5 + 0.5 * sin(u_time * 6.2 + phase), 3.0);
	float cross_h = exp(-abs(d.y) * 95.0 / size_scale) * exp(-abs(d.x) * 16.0 / size_scale);
	float cross_v = exp(-abs(d.x) * 95.0 / size_scale) * exp(-abs(d.y) * 16.0 / size_scale);
	float core = exp(-length(d) * 32.0 / size_scale);
	return (cross_h + cross_v + core * 0.9) * pulse;
}

void fragment() {
	vec4 tex_col = texture(albedo_tex, UV);
	vec4 mask_col = texture(foil_mask_tex, UV);
	float gold_mask = clamp(mask_col.r, 0.0, 1.0);
	float foil_area = clamp(mask_col.g, 0.0, 1.0);

	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float ndotv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);

	vec3 base_col = tex_col.rgb;
	vec3 emit_col = vec3(0.0);

	// 素纸白卡细腻纸纹
	float paper_grain = (hash21(floor(UV * vec2(180.0, 300.0))) - 0.5) * 0.045;
	if (rarity == 0) {
		base_col += vec3(paper_grain);
	}

	// 金卡底纹铺满暖金金属质感
	if (rarity >= 4) {
		vec3 gold_base = vec3(1.0, 0.84, 0.36);
		float micro_foil = 0.5 + 0.5 * sin((UV.x * 48.0 + UV.y * 74.0) + ndotv * 14.0);
		base_col = mix(base_col, base_col * gold_base * 1.25 + gold_base * 0.16, foil_area * 0.52);
		emit_col += gold_base * foil_area * (0.14 + 0.16 * micro_foil);
	}

	// 1. 全息箔：视线与法线夹角 + 斜向 UV + 衍射细纹驱动彩虹色相偏移
	if (holo_strength > 0.01) {
		float view_tilt = (1.0 - ndotv) * 2.2 + (V.x * 0.65 + V.y * 0.45);
		float micro_grating = sin(UV.x * 110.0 - UV.y * 90.0) * 0.04;
		float hue = fract(view_tilt * 0.85 + UV.x * 0.55 + UV.y * 0.42 + u_time * 0.14 + micro_grating);
		vec3 rainbow = hsv_to_rgb(vec3(hue, 0.84, 1.0));
		float holo_w = holo_strength * foil_area * (0.35 + 0.65 * fresnel);
		float foil_blend = clamp(holo_w * (0.32 + 0.48 * foil_area), 0.0, 0.82);
		base_col = mix(base_col, base_col * 0.55 + rainbow * 0.85, foil_blend);
		emit_col += rainbow * holo_strength * (0.28 + 0.55 * fresnel) * foil_area;
	}

	// 2. 金线镜面高光（跟随角度闪耀的金属反光）
	if (gold_strength > 0.01) {
		vec3 L = normalize(vec3(0.55 * sin(u_time * 2.1), 0.50, 0.85));
		vec3 H = normalize(L + V);
		float spec = pow(max(dot(N, H), 0.0), 36.0);
		vec3 L2 = normalize(vec3(-0.48 * cos(u_time * 1.7), -0.35, 0.82));
		vec3 H2 = normalize(L2 + V);
		float spec2 = pow(max(dot(N, H2), 0.0), 28.0);
		vec3 gold_hi = vec3(1.0, 0.92, 0.62);
		float g_shine = (spec * 1.35 + spec2 * 0.75 + 0.22) * gold_mask * gold_strength;
		base_col = mix(base_col, gold_hi, clamp(g_shine * 0.55, 0.0, 0.85));
		emit_col += gold_hi * g_shine * 0.85;
	}

	// 3. 周期性斜向光带扫过
	if (sweep_strength > 0.01) {
		float sweep_speed = (rarity >= 4) ? 0.95 : 0.72;
		float sweep_pos = fract(u_time * sweep_speed) * 2.4 - 0.7;
		float diag = UV.x * 0.72 + UV.y * 0.52;
		float band_w = (rarity >= 4) ? 0.14 : 0.085;
		float band = exp(-pow((diag - sweep_pos) / band_w, 2.0));
		float band_thin = exp(-pow((diag - (sweep_pos - 0.11)) / (band_w * 0.45), 2.0)) * 0.55;
		vec3 sweep_col = (rarity >= 4) ? vec3(1.0, 0.94, 0.68) : mix(vec3(1.0), accent_color.rgb, 0.35);
		emit_col += sweep_col * (band + band_thin) * sweep_strength * (0.10 + 0.90 * gold_mask);
	}

	// 4. 四角星点闪光
	if (sparkle_strength > 0.01) {
		float sp = 0.0;
		float sc = (rarity >= 4) ? 1.25 : 0.92;
		sp += star_sparkle(UV, vec2(0.10, 0.08), sc, 0.0);
		sp += star_sparkle(UV, vec2(0.90, 0.08), sc, 1.7);
		sp += star_sparkle(UV, vec2(0.10, 0.92), sc, 3.3);
		sp += star_sparkle(UV, vec2(0.90, 0.92), sc, 4.9);
		if (rarity >= 3) {
			sp += star_sparkle(UV, vec2(0.50, 0.16), sc * 0.85, 2.4);
			sp += star_sparkle(UV, vec2(0.50, 0.84), sc * 0.85, 5.6);
		}
		vec3 sp_col = (rarity >= 4) ? vec3(1.0, 0.97, 0.78) : vec3(0.95, 0.98, 1.0);
		emit_col += sp_col * sp * sparkle_strength * 0.55;
	}

	// 5. 逆位泛红光（边框血红菲涅耳 + 脉冲红光）
	if (reversed_tint > 0.01) {
		float rev_pulse = 0.72 + 0.28 * sin(u_time * 7.5);
		float edge_box = max(smoothstep(0.36, 0.50, abs(UV.x - 0.5)), smoothstep(0.38, 0.50, abs(UV.y - 0.5)));
		float red_rim = clamp(fresnel * 0.85 + edge_box * 0.95, 0.0, 1.0) * reversed_tint;
		base_col = mix(base_col, reversed_color.rgb * 0.65, reversed_tint * 0.10);
		emit_col += reversed_color.rgb * (red_rim * 1.35 + 0.04 * reversed_tint) * rev_pulse;
	}

	// 牌面主要自己发光、少吃灯光：米色纸和木刻色块才不会被打成一片白
	ALBEDO = base_col * mix(0.16, 0.7, foil_area);
	EMISSION = emit_col + base_col * mix(base_col, vec3(1.0), 0.3) * mix(0.66, 0.2, foil_area);
	METALLIC = clamp(gold_mask * gold_strength * 0.88 + ((rarity >= 4) ? 0.35 * foil_area : 0.0), 0.0, 0.95);
	ROUGHNESS = clamp(0.86 - gold_mask * gold_strength * 0.62 - holo_strength * foil_area * 0.38, 0.12, 0.92);
	SPECULAR = 0.65;
	ALPHA = fade_alpha;
}

shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#include "res://fx/rand.gdshaderinc"

// 通用 3D 局部空间受损叠加着色器：
// pattern_mode = 0: Voronoi 裂纹（木头沿木纹拉伸 / 布料内侧露棉絮 / 电器机身深色细裂纹）
// pattern_mode = 1: 星形与蛛网裂纹（玻璃亮白发光裂纹 / 电视屏幕白色蛛网）
// pattern_mode = 2: 金属定向浅色划痕（冰箱沿挥击方向细长划痕，不出裂纹）
// pattern_mode = 3: 砖墙沿砖缝阶梯裂纹（顺着交错砖缝展开的深色裂缝）

uniform int hit_count = 0;
uniform vec3 hit_points[8];
uniform float hit_radii[8];
uniform vec3 hit_dirs[8];
uniform float damage : hint_range(0.0, 1.0) = 0.0;

uniform vec4 crack_color : source_color = vec4(0.165, 0.133, 0.200, 1.0);
uniform vec4 inner_color : source_color = vec4(0.961, 0.941, 0.902, 1.0);
uniform bool has_inner_edge = false;
uniform float inner_edge_width : hint_range(0.0, 1.0) = 0.55;

uniform float crack_width = 0.06;
uniform float crack_scale = 5.0;
uniform vec3 grain_stretch = vec3(1.0, 1.0, 1.0);
uniform float emission_strength = 0.0;
uniform int pattern_mode = 0;
uniform float surface_offset = 0.0015;

uniform mat4 root_inv_transform;
uniform bool use_root_inv = true;

varying vec3 v_local_pos;
varying vec3 v_local_normal;

float hash31(vec3 p) {
	return rnd3(p);
}

vec3 hash33(vec3 p) {
	vec3 q = vec3(
		dot(p, vec3(127.1, 311.7, 74.7)),
		dot(p, vec3(269.5, 183.3, 246.1)),
		dot(p, vec3(113.5, 271.9, 124.6))
	);
	return vec3(rnd2(q.xy), rnd2(q.yz + 7.0), rnd2(q.zx + 19.0));
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

// 返回 vec2(F2 - F1, F1)，其中 (F2 - F1) 在细胞边界处为 0
vec2 voronoi3d(vec3 x) {
	vec3 n = floor(x);
	vec3 f = fract(x);
	float md1 = 8.0;
	float md2 = 8.0;

	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 o = 0.15 + 0.70 * hash33(n + g);
				vec3 r = g + o - f;
				float d = dot(r, r);
				if (d < md1) {
					md2 = md1;
					md1 = d;
				} else if (d < md2) {
					md2 = d;
				}
			}
		}
	}
	return vec2(sqrt(md2) - sqrt(md1), sqrt(md1));
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (use_root_inv) {
		v_local_pos = (root_inv_transform * vec4(world_pos, 1.0)).xyz;
		vec3 world_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 root_n = (root_inv_transform * vec4(world_n, 0.0)).xyz;
		v_local_normal = (length(root_n) > 0.0001) ? normalize(root_n) : NORMAL;
	} else {
		v_local_pos = VERTEX;
		v_local_normal = NORMAL;
	}
	VERTEX += NORMAL * surface_offset;
}

void fragment() {
	if (hit_count <= 0 || damage <= 0.001) {
		discard;
	}

	vec3 n = (length(v_local_normal) > 0.0001) ? normalize(v_local_normal) : vec3(0.0, 0.0, 1.0);
	float edge_noise = (noise3d(v_local_pos * 4.2) - 0.5) * 0.46 + (noise3d(v_local_pos * 9.8) - 0.5) * 0.22;

	// === 模式 3：砖墙顺砖缝阶梯裂纹 ===
	if (pattern_mode == 3) {
		float hit_mask = 0.0;
		float core_prox = 0.0;

		for (int i = 0; i < 8; i++) {
			if (i >= hit_count) {
				break;
			}
			float r_i = hit_radii[i];
			if (r_i <= 0.001) {
				continue;
			}
			vec3 diff = v_local_pos - hit_points[i];
			float dist = length(diff);
			float noisy_r = r_i * (1.0 + edge_noise * 0.75);
			float m = 1.0 - smoothstep(noisy_r * 0.40, noisy_r, dist);
			hit_mask = max(hit_mask, m);
			float c = 1.0 - smoothstep(0.0, noisy_r * 0.42, dist);
			core_prox = max(core_prox, c);
		}

		if (hit_mask <= 0.005) {
			discard;
		}

		// 砖层网格（高 0.16m、宽 0.27m，奇偶行交错半砖）
		float horiz_u = (abs(n.x) > 0.5) ? v_local_pos.z : v_local_pos.x;
		float row_f = v_local_pos.y / 0.16;
		float row_idx = floor(row_f);
		float row_frac = fract(row_f);
		float stagger = mod(row_idx, 2.0) * 0.5;
		float col_f = horiz_u / 0.27 + stagger;
		float col_frac = fract(col_f);

		float h_seam = min(row_frac, 1.0 - row_frac);
		float v_seam = min(col_frac, 1.0 - col_frac);

		// 用大尺度 Voronoi 选出“沿着裂开的主通道”，只在该通道附近把砖缝裂开
		vec2 path_v = voronoi3d(v_local_pos * 2.1 + vec3(3.1, 1.7, 5.3));
		float path_gate = 1.0 - smoothstep(0.10, 0.36 + 0.26 * damage, path_v.x);
		float w_seam = crack_width * (0.55 + 0.85 * damage) * (0.8 + 0.45 * core_prox);
		float h_crack = (1.0 - smoothstep(w_seam * 0.25, w_seam, h_seam)) * max(path_gate, core_prox * 0.9);
		float v_crack = (1.0 - smoothstep(w_seam * 0.30, w_seam * 1.15, v_seam)) * max(path_gate, core_prox * 0.85);

		// 高损伤时少量穿砖细裂
		float micro_crack = 0.0;
		if (damage > 0.40) {
			vec2 mv = voronoi3d(v_local_pos * 5.2 + vec3(7.1, 2.3, 9.5));
			float mw = 0.055 * damage;
			micro_crack = (1.0 - smoothstep(mw * 0.3, mw, mv.x)) * smoothstep(0.40, 0.95, damage) * 0.72;
		}

		float crack_alpha = clamp(max(max(h_crack, v_crack), micro_crack) * hit_mask, 0.0, 1.0);
		if (crack_alpha <= 0.01) {
			discard;
		}

		vec3 out_col = crack_color.rgb;
		if (has_inner_edge) {
			out_col = mix(crack_color.rgb, inner_color.rgb, clamp(core_prox * 0.45, 0.0, 0.6));
		}
		ALBEDO = out_col;
		ALPHA = crack_alpha;
		ROUGHNESS = 0.94;
		EMISSION = out_col * emission_strength * crack_alpha;
	}
	// === 模式 2：金属沿挥击方向的细长浅色划痕（不出裂纹） ===
	else if (pattern_mode == 2) {
		float scratch_alpha = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i >= hit_count) {
				break;
			}
			float r_i = hit_radii[i];
			if (r_i <= 0.001) {
				continue;
			}
			vec3 d_vec = v_local_pos - hit_points[i];
			if (dot(d_vec, d_vec) > (r_i * 1.4) * (r_i * 1.4)) {
				continue;
			}
			vec3 s_dir = hit_dirs[i];
			vec3 proj_dir = s_dir - n * dot(s_dir, n);
			if (length(proj_dir) < 0.08) {
				vec3 ref_axis = (abs(n.y) < 0.9) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
				proj_dir = cross(ref_axis, n);
			}
			vec3 along_dir = normalize(proj_dir);
			vec3 across_dir = normalize(cross(n, along_dir));

			float u_along = dot(d_vec, along_dir);
			float u_across = dot(d_vec, across_dir);
			float dist_n = abs(dot(d_vec, n));
			float depth_fade = 1.0 - smoothstep(r_i * 0.35, r_i * 0.85, dist_n);

			for (int s = 0; s < 3; s++) {
				float fs = float(s) - 1.0;
				float off_y = fs * (0.042 + 0.022 * hash31(vec3(float(i), float(s), 1.7)));
				float skew = (hash31(vec3(float(i), float(s), 7.3)) - 0.5) * 0.16;
				float local_across = u_across - off_y - u_along * skew;
				float len_var = 0.72 + 0.42 * hash31(vec3(float(i), float(s), 3.9));
				float len_mask = 1.0 - smoothstep(r_i * 0.32 * len_var, r_i * 1.08 * len_var, abs(u_along));
				float w_s = crack_width * (0.65 + 0.35 * damage) * ((s == 1) ? 1.25 : 0.78);
				float chatter = 0.62 + 0.38 * noise3d(v_local_pos * 22.0 + vec3(float(s) * 4.1));
				float line = (1.0 - smoothstep(w_s * 0.25, w_s, abs(local_across))) * len_mask * depth_fade * chatter;
				scratch_alpha = max(scratch_alpha, line);
			}
		}

		if (scratch_alpha <= 0.01) {
			discard;
		}
		float final_alpha = clamp(scratch_alpha * 0.90, 0.0, 0.92);
		ALBEDO = crack_color.rgb;
		ALPHA = final_alpha;
		ROUGHNESS = 0.16;
		METALLIC = 0.75;
		EMISSION = crack_color.rgb * emission_strength * final_alpha;
	}
	// === 模式 1：星形 / 蛛网裂纹（玻璃与电视屏幕） ===
	else if (pattern_mode == 1) {
		float hit_mask = 0.0;
		float web_alpha = 0.0;
		float web_core = 0.0;

		vec3 up_ref = (abs(n.y) < 0.9) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 tan_u = normalize(cross(up_ref, n));
		vec3 tan_v = cross(n, tan_u);

		for (int i = 0; i < 8; i++) {
			if (i >= hit_count) {
				break;
			}
			float r_i = hit_radii[i];
			if (r_i <= 0.001) {
				continue;
			}
			vec3 d_vec = v_local_pos - hit_points[i];
			float dist3 = length(d_vec);
			float noisy_r = r_i * (1.0 + edge_noise);
			if (dist3 > noisy_r * 1.05) {
				continue;
			}

			float rad_mask = 1.0 - smoothstep(noisy_r * 0.50, noisy_r, dist3);
			hit_mask = max(hit_mask, rad_mask);

			vec2 p2d = vec2(dot(d_vec, tan_u), dot(d_vec, tan_v));
			float dist2 = length(p2d);
			float ang = (dist2 > 0.0001) ? atan(p2d.y, p2d.x) : 0.0;

			// 放射状折线主裂纹
			float spoke_count = mix(7.0, 13.0, damage);
			float jig = (noise3d(v_local_pos * 11.5 + vec3(float(i) * 3.7)) - 0.5) * 0.42;
			float phase = ang * spoke_count / 6.2831853 + float(i) * 0.37 + jig;
			float spoke_frac = abs(fract(phase) - 0.5) * 2.0;
			float metric_spoke = spoke_frac * (dist2 + 0.045) * (3.1415926 / spoke_count);
			float line_w = crack_width * (0.75 + 0.85 * damage);
			float line_in_w = max(line_w * inner_edge_width, 0.0005);
			float spoke = (1.0 - smoothstep(line_w * 0.35, line_w, metric_spoke)) * rad_mask;
			float spoke_in = (1.0 - smoothstep(line_in_w * 0.35, line_in_w, metric_spoke)) * rad_mask;

			// 同心蛛网环纹（随损伤加密）
			float ring_freq = mix(5.5, 10.5, damage);
			float ring_jig = (noise3d(v_local_pos * 8.5 + vec3(float(i) * 5.3)) - 0.5) * 0.36;
			float ring_frac = abs(fract(dist2 * ring_freq + ring_jig) - 0.5) * 2.0;
			float ring_metric = ring_frac / ring_freq;
			float ring_w = crack_width * (0.65 + 0.65 * damage);
			float ring_in_w = max(ring_w * inner_edge_width, 0.0005);
			float ring_appear = smoothstep(0.18, 0.72, damage) * (1.0 - smoothstep(noisy_r * 0.35, noisy_r * 0.88, dist3));
			float ring = (1.0 - smoothstep(ring_w * 0.30, ring_w, ring_metric)) * ring_appear;
			float ring_in = (1.0 - smoothstep(ring_in_w * 0.30, ring_in_w, ring_metric)) * ring_appear;

			// 命中中心小白星碎点
			float impact_core = (1.0 - smoothstep(0.012, 0.042 + 0.025 * damage, dist3)) * rad_mask;

			web_alpha = max(web_alpha, max(max(spoke, ring), impact_core));
			web_core = max(web_core, max(max(spoke_in, ring_in), impact_core));
		}

		if (hit_mask <= 0.005) {
			discard;
		}

		// 高损伤时叠加一层细碎 Voronoi 网纹，呈现“快碎了”的密裂感
		if (damage > 0.32) {
			vec3 wp = v_local_pos * crack_scale;
			vec3 warp = vec3(
				noise3d(v_local_pos * 8.2 + vec3(2.1, 4.3, 1.5)),
				noise3d(v_local_pos * 8.2 + vec3(6.7, 1.9, 8.1)),
				noise3d(v_local_pos * 8.2 + vec3(3.4, 7.5, 5.2))
			) - 0.5;
			vec2 v_shatter = voronoi3d(wp + warp * 0.38);
			float w_v = 0.045 + 0.055 * damage;
			float w_v_in = max(w_v * inner_edge_width, 0.0005);
			float v_weight = smoothstep(0.32, 0.92, damage);
			float v_line = (1.0 - smoothstep(w_v * 0.35, w_v, v_shatter.x)) * hit_mask * v_weight * 0.92;
			float v_in = (1.0 - smoothstep(w_v_in * 0.35, w_v_in, v_shatter.x)) * hit_mask * v_weight * 0.92;
			web_alpha = max(web_alpha, v_line);
			web_core = max(web_core, v_in);
		}

		if (web_alpha <= 0.01) {
			discard;
		}

		vec3 out_col = crack_color.rgb;
		if (has_inner_edge) {
			out_col = mix(crack_color.rgb, inner_color.rgb, clamp(web_core, 0.0, 1.0));
		}
		float final_alpha = clamp(web_alpha, 0.0, 1.0);
		ALBEDO = out_col;
		ALPHA = final_alpha;
		ROUGHNESS = 0.08;
		EMISSION = out_col * emission_strength * final_alpha;
	}
	// === 模式 0：3D Voronoi 裂缝（木头沿木纹拉伸 / 布料露棉絮 / 电器机身细裂） ===
	else {
		float hit_mask = 0.0;
		float core_prox = 0.0;

		for (int i = 0; i < 8; i++) {
			if (i >= hit_count) {
				break;
			}
			float r_i = hit_radii[i];
			if (r_i <= 0.001) {
				continue;
			}
			vec3 diff = (v_local_pos - hit_points[i]) * grain_stretch;
			float dist = length(diff);
			float noisy_r = r_i * (1.0 + edge_noise);
			float m = 1.0 - smoothstep(noisy_r * 0.42, noisy_r, dist);
			hit_mask = max(hit_mask, m);
			float c = 1.0 - smoothstep(0.0, noisy_r * 0.38, dist);
			core_prox = max(core_prox, c);
		}

		if (hit_mask <= 0.005) {
			discard;
		}

		vec3 sample_p = v_local_pos * grain_stretch * crack_scale;
		vec3 warp = vec3(
			noise3d(v_local_pos * 7.3 + vec3(1.7, 3.1, 5.2)),
			noise3d(v_local_pos * 7.3 + vec3(8.3, 2.8, 1.4)),
			noise3d(v_local_pos * 7.3 + vec3(4.1, 9.2, 6.7))
		) - 0.5;
		sample_p += warp * 0.45;

		vec2 v1 = voronoi3d(sample_p);
		float w1 = crack_width * (0.65 + 0.95 * damage) * (0.78 + 0.52 * core_prox);
		float main_crack = (1.0 - smoothstep(w1 * 0.42, w1, v1.x)) * hit_mask;

		float sec_crack = 0.0;
		float sec_inner = 0.0;
		if (damage > 0.22) {
			vec2 v2 = voronoi3d(sample_p * 2.15 + vec3(13.7, 7.3, 19.1));
			float w2 = crack_width * (0.48 + 0.65 * damage);
			float sec_weight = smoothstep(0.22, 0.85, damage);
			sec_crack = (1.0 - smoothstep(w2 * 0.40, w2, v2.x)) * hit_mask * sec_weight * 0.90;
			if (has_inner_edge) {
				float iw2 = w2 * inner_edge_width * 0.78;
				sec_inner = (1.0 - smoothstep(iw2 * 0.30, iw2, v2.x)) * hit_mask * sec_weight * 0.85;
			}
		}

		float crack_alpha = clamp(max(main_crack, sec_crack), 0.0, 1.0);
		if (crack_alpha <= 0.01) {
			discard;
		}

		vec3 out_col = crack_color.rgb;
		if (has_inner_edge) {
			float iw1 = w1 * inner_edge_width;
			float inner_mask = (1.0 - smoothstep(iw1 * 0.32, iw1, v1.x)) * hit_mask;
			out_col = mix(crack_color.rgb, inner_color.rgb, clamp(max(inner_mask, sec_inner), 0.0, 1.0));
		}

		ALBEDO = out_col;
		ALPHA = crack_alpha;
		ROUGHNESS = 0.90;
		EMISSION = out_col * emission_strength * crack_alpha;
	}
}

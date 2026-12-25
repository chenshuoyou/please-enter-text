shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// 现代画风的滤镜（编号从 20 起，见 WorldSamples.IDS）：一整块贴在镜头前的面，在所有半透明东西之前画。
// 所以只有街道和房子会变画风，主角、敌人、Boss、特效都画在它上面，颜色不变、看得清。

#include "res://stages/world_post_head.gdshaderinc"

	float tm = TIME;
	bool road = flat_ground && road_sd(wp.xz) < 0.0;
	bool plz = flat_ground && max(abs(wp.x) - plaza.x, abs(wp.z) - plaza.y) < 0.0;
	float rsd = road_sd(wp.xz);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	bool side = abs(n.x) > abs(n.z);

	if (style == 20) {
		// 孔版：粉、蓝、黄三块版各印一遍，没对齐；油墨是颗粒，不是平的
		vec2 o1 = vec2(3.2, 1.4) * texel * px;
		vec3 a = pow(clamp(texture(screen_tex, uv + o1).rgb, 0.0, 1.0), vec3(1.0 / 2.2));
		vec3 b = pow(clamp(texture(screen_tex, uv - o1 * 0.6).rgb, 0.0, 1.0), vec3(1.0 / 2.2));
		float k_pink = clamp((a.r - a.g) * 1.9, 0.0, 1.0);
		float k_blue = clamp((0.93 - luma(b)) * 1.05 + (b.b - b.r) * 0.9, 0.0, 1.0);
		float k_yel = clamp((min(c.r, c.g) - c.b) * 1.7, 0.0, 1.0);
		float g1 = noise(p2 * 38.0) * 0.55 + noise(p2 * 83.0) * 0.45;
		float g2 = noise(p2 * 35.0 + 40.0) * 0.55 + noise(p2 * 77.0 + 9.0) * 0.45;
		k_pink = smoothstep(g1 * 0.52, g1 * 0.52 + 0.55, k_pink);
		k_blue = smoothstep(g2 * 0.50, g2 * 0.50 + 0.52, k_blue);
		vec3 pp = vec3(0.957, 0.937, 0.898) - (fbm(p2 * 7.0) - 0.5) * 0.035;
		outc = pp * mix(vec3(1.0), vec3(1.0, 0.80, 0.30), k_yel * 0.9);
		outc *= mix(vec3(1.0), vec3(0.96, 0.40, 0.42), k_pink * 0.95);
		outc *= mix(vec3(1.0), vec3(0.17, 0.33, 0.52), k_blue * 0.92);
		outc = mix(outc, vec3(0.13, 0.22, 0.38), edge * 0.8 * smoothstep(0.1, 0.4, g1));
	} else if (style == 21) {
		// 红外胶片：植物反射红外线，拍出来全是粉的；其他东西偏青
		float green = smoothstep(0.03, 0.16, c.g - 0.5 * (c.r + c.b));
		green = max(green, smoothstep(0.16, 0.30, 0.5 * (c.r + c.g) - c.b) * smoothstep(0.52, 0.62, c.g / max(c.r, 0.01)) * (flat_ground ? 0.0 : 1.0));
		float leaf = fbm(p2 * 0.55) * 0.6 + noise(p2 * vec2(5.0, 9.0)) * 0.4;
		vec3 pink = mix(vec3(0.46, 0.08, 0.24), vec3(1.0, 0.68, 0.72), clamp(L * 1.45 + (leaf - 0.5) * 0.65, 0.0, 1.0));
		pink = mix(pink, vec3(0.93, 0.36, 0.34), smoothstep(0.55, 0.72, fbm(p2 * 0.16 + 3.0)) * 0.45);
		vec3 cool = mix(vec3(0.05, 0.13, 0.18), vec3(0.93, 0.96, 0.92), pow(L, 0.95));
		cool = mix(cool, c * vec3(0.86, 1.02, 1.05), 0.45);
		outc = mix(cool, pink, green);
		outc += (hash(floor(FRAGCOORD.xy / max(px, 0.5)) + floor(tm * 12.0) * 17.0) - 0.5) * 0.055;
		outc = mix(outc, outc * vec3(0.45, 0.30, 0.38), edge * 0.45);
		outc *= 1.0 - dot(uv - 0.5, uv - 0.5) * 0.55;
	} else if (style == 22) {
		// 等高线地图：地面有起伏的分层设色，房子按高度一圈圈往上
		float hh;
		float gr;
		if (flat_ground) {
			vec2 q = wp.xz * 0.050;
			hh = fbm(q) * 9.0;
			gr = length(vec2(fbm(q + vec2(0.02, 0.0)) - fbm(q - vec2(0.02, 0.0)), fbm(q + vec2(0.0, 0.02)) - fbm(q - vec2(0.0, 0.02)))) * 9.0 / 0.04 * 0.050;
			float lit = (fbm(q + vec2(0.03, 0.03)) - fbm(q - vec2(0.03, 0.03))) * 1.6;
			vec3 lo = vec3(0.62, 0.74, 0.62);
			vec3 mi = vec3(0.90, 0.88, 0.74);
			vec3 hi = vec3(0.84, 0.70, 0.54);
			float k = hh / 9.0;
			outc = k < 0.5 ? mix(lo, mi, smoothstep(0.25, 0.5, k)) : mix(mi, hi, smoothstep(0.5, 0.75, k));
			outc *= 1.0 + clamp(lit, -0.16, 0.12);
			float f = hh * 2.0;
			float dl = abs(fract(f + 0.5) - 0.5) / 2.0 / max(gr, 0.02);
			float major = mod(floor(f + 0.5), 5.0) < 0.5 ? 1.0 : 0.0;
			outc = mix(outc, vec3(0.60, 0.40, 0.27), (1.0 - smoothstep(0.02 + major * 0.03, 0.06 + major * 0.045, dl)) * (0.55 + major * 0.35));
			if (road) outc = mix(vec3(0.97, 0.80, 0.46), vec3(1.0, 0.97, 0.90), smoothstep(-0.55, -0.75, rsd) * smoothstep(-road_w + 0.55, -road_w + 0.75, rsd) * 0.72);
			if (road && L > 0.84) outc = vec3(0.80, 0.46, 0.30);
			outc = mix(outc, vec3(0.42, 0.36, 0.33), 1.0 - smoothstep(0.05, 0.11, abs(rsd)));
			if (plz) {
				vec2 g = abs(fract(wp.xz / 3.0 + 0.5) - 0.5) * 3.0;
				outc = mix(outc, vec3(0.97, 0.95, 0.88), 0.55);
				outc = mix(outc, vec3(0.36, 0.55, 0.68), (1.0 - smoothstep(0.015, 0.05, min(g.x, g.y))) * 0.55);
			}
			outc *= mix(vec3(0.66, 0.68, 0.80), vec3(1.0), smoothstep(0.30, 0.62, L));
		} else {
			float k = clamp(wp.y / 5.5, 0.0, 1.0);
			outc = k < 0.5 ? mix(vec3(0.93, 0.90, 0.78), vec3(0.88, 0.70, 0.52), k * 2.0) : mix(vec3(0.88, 0.70, 0.52), vec3(0.72, 0.42, 0.34), k * 2.0 - 1.0);
			if (sat > 0.27) outc = mix(outc, saturate_col(c, 0.75) + 0.12, 0.72);
			outc *= n.y > 0.7 ? 1.05 : (n.z > 0.5 ? 0.92 : 0.80);
			outc *= mix(vec3(0.72, 0.72, 0.84), vec3(1.0), smoothstep(0.16, 0.5, L));
			if (n.y < 0.9) {
				float f = wp.y / 0.42;
				float dl = abs(fract(f + 0.5) - 0.5) * 0.42;
				outc = mix(outc, vec3(0.50, 0.30, 0.22), (1.0 - smoothstep(0.015, 0.05, dl)) * 0.65);
			}
			outc = mix(outc, vec3(0.30, 0.22, 0.20), edge * 0.85);
		}
		outc -= (noise(p2 * 30.0) - 0.5) * 0.02;
	} else if (style == 23) {
		// 霓虹夜：东西都沉在暗紫里，只有边和灯是亮的
		vec3 hot = vec3(1.0, 0.28, 0.62);
		vec3 ice = vec3(0.22, 0.86, 0.98);
		outc = mix(vec3(0.050, 0.038, 0.115), vec3(0.24, 0.16, 0.40), clamp(L * 1.1, 0.0, 1.0));
		float glow = smoothstep(0.42, 0.72, max(c.r, max(c.g, c.b))) * smoothstep(0.22, 0.45, sat);
		outc = mix(outc, saturate_col(c, 1.35), glow);
		if (flat_ground) {
			float cell = road ? 1.0 : 3.0;
			vec2 g = abs(fract(wp.xz / cell + 0.5) - 0.5) * cell;
			float d = min(g.x, g.y);
			vec3 lc = road ? ice : hot;
			float pulse = 0.75 + 0.25 * sin(length(wp.xz) * 0.35 - tm * 1.6);
			outc += lc * ((1.0 - smoothstep(0.012, 0.045, d)) * (road ? 0.16 : 0.34) + exp(-d * 9.0) * 0.07) * pulse;
			outc += hot * (exp(-abs(rsd) * 3.2) * 0.30 + (1.0 - smoothstep(0.03, 0.09, abs(rsd))) * 0.75);
			// 湿地面：远处灯光拖下来的倒影
			outc += mix(hot, ice, noise(wp.xz * 0.18)) * smoothstep(0.60, 0.85, noise(wp.xz * vec2(1.4, 0.20))) * 0.10;
		} else {
			float pick = step(0.5, noise(floor(wp.xz / 9.0) * 3.7));
			vec3 lc = mix(hot, ice, pick);
			outc += lc * exp(-max(wp.y, 0.0) * 1.3) * 0.13;
			outc = mix(outc, lc * 1.12, edge * 0.92);
		}
	} else if (style == 24) {
		// 电子显微镜：边缘亮、中间暗，伪彩，表面全是细小的颗粒
		vec3 vn = normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
		float nv = clamp(dot(vn, -normalize(v.xyz)), 0.0, 1.0);
		float rim = pow(1.0 - nv, 1.5);
		float bump = fbm(p2 * 3.2) * 0.6 + noise(p2 * 13.0) * 0.4;
		float val;
		if (flat_ground) {
			float sc = road ? 0.55 : 1.15;
			vec2 q = wp.xz * sc + (vec2(noise(wp.xz * 0.9), noise(wp.xz * 0.9 + 13.0)) - 0.5) * 0.7;
			vec2 ci = floor(q);
			float d1 = 9.0;
			float d2 = 9.0;
			for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
				vec2 g = ci + vec2(float(i), float(j));
				float dd = distance(g + vec2(hash(g), hash(g + 91.0)), q);
				if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
			}
			float ridge = 1.0 - smoothstep(0.0, 0.26, d2 - d1);
			val = road ? 0.10 + ridge * 0.16 : 0.17 + ridge * 0.34 + (0.5 - d1) * 0.16;
			val *= 0.55 + 0.6 * L;
			val += exp(-abs(rsd) * 3.0) * 0.22;
		} else {
			val = 0.16 + rim * 0.75 + L * 0.42 + (bump - 0.5) * 0.36;
			val = mix(val, 0.96, edge * 0.75);
		}
		val = clamp(val + (hash(floor(FRAGCOORD.xy / max(px, 0.5)) + floor(tm * 10.0) * 7.0) - 0.5) * 0.045, 0.0, 1.0);
		vec3 k0 = vec3(0.055, 0.095, 0.125);
		vec3 k1 = vec3(0.20, 0.42, 0.45);
		vec3 k2 = vec3(0.80, 0.67, 0.46);
		vec3 k3 = vec3(0.98, 0.95, 0.88);
		if (sat > 0.30 && !flat_ground) k2 = vec3(0.88, 0.44, 0.38);
		outc = val < 0.34 ? mix(k0, k1, val / 0.34) : (val < 0.68 ? mix(k1, k2, (val - 0.34) / 0.34) : mix(k2, k3, (val - 0.68) / 0.32));
	} else if (style == 25) {
		// 光之房间：没有线，没有材质，只有颜色慢慢过渡；光从缝里漏出来
		float t = clamp(wp.z / 70.0 + 0.5 + sin(tm * 0.10 + wp.x * 0.025) * 0.12, 0.0, 1.0);
		vec3 warm = mix(vec3(0.97, 0.70, 0.58), vec3(0.93, 0.58, 0.66), t);
		vec3 cold = mix(vec3(0.52, 0.55, 0.84), vec3(0.42, 0.66, 0.82), t);
		float sh = smoothstep(0.22, 0.70, L);
		if (flat_ground) {
			outc = road ? mix(vec3(0.34, 0.33, 0.62), cold, 0.35) : mix(cold, vec3(0.80, 0.70, 0.90), 0.55);
			if (plz) outc = mix(warm, vec3(1.0, 0.88, 0.80), 0.45);
			outc += vec3(1.0, 0.72, 0.52) * exp(-abs(rsd) * 1.15) * (road ? 0.42 : 0.20);
			outc *= mix(vec3(0.72, 0.68, 0.90), vec3(1.0), sh);
		} else {
			float hgt = clamp(wp.y / 5.0, 0.0, 1.0);
			vec3 top = mix(vec3(1.0, 0.90, 0.82), vec3(1.0, 0.80, 0.76), hgt);
			vec3 fr = mix(vec3(1.0, 0.64, 0.50), vec3(0.88, 0.52, 0.66), hgt);
			vec3 sd = mix(vec3(0.62, 0.50, 0.82), vec3(0.46, 0.50, 0.82), hgt);
			outc = normalize(max(n, 0.0) + 0.02).y * top + 0.0;
			float wy = max(n.y, 0.0);
			float wz = max(n.z, 0.0);
			float wx = abs(n.x) + max(-n.z, 0.0);
			outc = (top * wy * wy + fr * wz * wz + sd * wx * wx) / max(wy * wy + wz * wz + wx * wx, 0.001);
			if (sat > 0.25) outc = mix(outc, saturate_col(c, 0.8) * 0.6 + 0.35, 0.5);
			outc += vec3(1.0, 0.75, 0.50) * exp(-max(wp.y, 0.0) * 1.8) * 0.22;
			outc *= mix(vec3(0.80, 0.76, 0.94), vec3(1.0), sh);
		}
		outc += (hash(FRAGCOORD.xy) - 0.5) * 0.012;
	} else if (style == 26) {
		// 欧普：全是条纹，靠疏密让平地鼓起来。地面对比放低，免得晃眼
		vec3 ink = vec3(0.10, 0.12, 0.20);
		vec3 cream = vec3(0.955, 0.940, 0.900);
		float f;
		float con;
		if (flat_ground) {
			vec2 q = wp.xz;
			vec2 b = floor(q / 14.0 + 0.5) * 14.0;
			float r = length(q - b);
			float bulge = smoothstep(6.6, 0.0, r);
			f = (q.y + sin(q.x * 0.35) * 0.9) * 1.25 + bulge * (q.y - b.y) * -0.75 + bulge * 2.2;
			con = 0.30;
			if (road) { f = (q.x + q.y) * 0.9; con = 0.85; }
			if (plz) { f = length(q / vec2(1.25, 1.0)) * 1.05 - tm * 0.10; con = 0.34; }
		} else {
			f = n.y > 0.35 ? (wp.x + sin(wp.z * 0.9) * 0.45) * 1.9 : (wp.y + sin((side ? wp.z : wp.x) * 1.3) * 0.22) * 2.6;
			con = 1.0;
		}
		float aw = clamp(fwidth(f) * 1.2, 0.01, 0.5);
		float s = abs(fract(f) - 0.5) * 2.0;
		float bar = smoothstep(0.5 - aw * 1.5, 0.5 + aw * 1.5, s);
		if (road) outc = mix(mix(ink, vec3(0.20, 0.25, 0.42), 0.5), mix(ink, vec3(0.20, 0.25, 0.42), 0.5) * 1.55, bar);
		else outc = mix(cream, mix(cream, ink, con), bar);
		if (sat > 0.28 && !flat_ground) outc = mix(vec3(0.93, 0.36, 0.20), vec3(0.98, 0.62, 0.42), bar);
		outc *= mix(vec3(0.70, 0.72, 0.82), vec3(1.0), smoothstep(0.25, 0.6, L));
		outc = mix(outc, ink, max(edge, flat_ground ? 1.0 - smoothstep(0.08, 0.15, abs(rsd)) : 0.0));
	} else if (style == 27) {
		// 建筑沙盘：白卡纸、椴木片、软木地，铅笔细线
		float sh = smoothstep(0.18, 0.72, L);
		vec3 card = vec3(0.970, 0.958, 0.930);
		vec2 wq = side || n.y > 0.6 ? p2.yx : p2;
		float gn = noise(vec2(wq.x * 0.7, wq.y * 13.0)) * 0.6 + noise(vec2(wq.x * 2.0, wq.y * 34.0)) * 0.4;
		vec3 wood = mix(vec3(0.80, 0.65, 0.46), vec3(0.90, 0.78, 0.60), gn);
		if (flat_ground) {
			float ck = noise(p2 * 9.0) * 0.5 + noise(p2 * 21.0) * 0.5;
			outc = mix(vec3(0.75, 0.61, 0.44), vec3(0.83, 0.70, 0.53), ck);
			outc = mix(outc, vec3(0.42, 0.30, 0.20), smoothstep(0.80, 0.90, noise(p2 * 17.0 + 5.0)) * 0.30);
			if (road) outc = vec3(0.74, 0.73, 0.70) + (noise(p2 * 24.0) - 0.5) * 0.03;
			if (plz || (rsd > 0.0 && rsd < 1.9)) outc = card;
			if (plz) {
				vec2 g = abs(fract(wp.xz / 2.0 + 0.5) - 0.5) * 2.0;
				outc = mix(outc, vec3(0.70, 0.67, 0.62), (1.0 - smoothstep(0.01, 0.035, min(g.x, g.y))) * 0.7);
			}
			outc = mix(outc, vec3(0.45, 0.40, 0.36), (1.0 - smoothstep(0.02, 0.06, abs(rsd))) * 0.7);
		} else {
			outc = sat > 0.17 ? wood : card;
			outc *= n.y > 0.7 ? 1.02 : (n.z > 0.5 ? 0.93 : 0.82);
		}
		outc *= mix(vec3(0.60, 0.585, 0.62), vec3(1.0), sh);
		outc = mix(outc, vec3(0.36, 0.33, 0.32), edge * 0.62);
	} else if (style == 28) {
		// 潮漫：三档颜色，暗处是网点和斜线，边上红蓝没对齐
		vec2 o2 = (uv - 0.5) * 0.0075;
		vec3 rr = pow(clamp(texture(screen_tex, uv + o2).rgb, 0.0, 1.5), vec3(1.0 / 2.2));
		vec3 bb = pow(clamp(texture(screen_tex, uv - o2).rgb, 0.0, 1.5), vec3(1.0 / 2.2));
		vec3 cc = vec3(rr.r, c.g, bb.b);
		vec3 hue = saturate_col(cc, 1.45);
		float l3 = luma(cc);
		vec3 lit = hue * vec3(1.12, 1.02, 0.98) + vec3(0.05, 0.02, 0.04);
		vec3 midt = mix(hue * vec3(0.80, 0.62, 0.98), vec3(0.50, 0.22, 0.62), 0.32);
		vec3 dark = mix(hue * 0.25, vec3(0.13, 0.08, 0.32), 0.72);
		vec2 dq = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p2 * 4.6;
		float dd = length(fract(dq) - 0.5);
		float r1 = clamp((0.60 - l3) * 1.6, 0.0, 0.62);
		outc = mix(lit, midt, 1.0 - smoothstep(r1 - 0.05, r1 + 0.05, dd));
		float ha = abs(fract((p2.x - p2.y) * 2.4) - 0.5) * 2.0;
		outc = mix(outc, dark, smoothstep(0.34, 0.24, l3) * smoothstep(0.30, 0.40, ha + 0.12));
		outc = mix(outc, vec3(0.06, 0.03, 0.13), edge);
	}
#include "res://stages/world_post_tail.gdshaderinc"

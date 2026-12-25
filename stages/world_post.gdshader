shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// 画中世界的画风滤镜：一整块贴在镜头前的面，在所有半透明东西之前画。
// 所以只有街道和房子会变画风，主角、敌人、Boss、特效都画在它上面，颜色不变、看得清。

#include "res://stages/world_post_head.gdshaderinc"
	vec3 gcol = vec3(0.7);
	float gsh = 1.0;
	float rsd = 9.0;
	bool in_plaza = false;
	if (painted && flat_ground) {
		vec2 gp = wp.xz;
		float wob = style == 8 ? 0.10 : 0.55;
		vec2 wp2 = gp + (vec2(noise(gp * 1.3), noise(gp * 1.3 + 17.0)) - 0.5) * wob;
		rsd = road_sd(wp2);
		vec2 aq = abs(wp2) - plaza;
		in_plaza = max(aq.x, aq.y) < 0.0;
		float alt = style == 7 ? smoothstep(0.42, 0.58, noise(gp * 0.16 + 3.0)) : 0.0;
		float patchy = smoothstep(0.56, 0.62, fbm(gp * 0.10 + 9.0));
		float rim = max(aq.x, aq.y) - road_w; // 马路外沿往外多少米
		if (rsd < 0.0) {
			vec2 flow = style == 4 ? vec2(TIME * 0.06, 0.0) : vec2(sin(TIME * 0.35) * 0.18, TIME * 0.05);
			gcol = style == 4 ? tile2(gt2, gp, 9.0, alt) : texture(gt2, (gp + flow) / 8.0 + (noise(gp * 0.8 + TIME * 0.25) - 0.5) * 0.012).rgb;
		} else if (in_plaza) {
			gcol = tile2(gt0, gp, 8.0, alt);
			if (style == 8 && max(aq.x, aq.y) > -2.6) gcol = tile2(gt3, gp, 6.0, 0.0);
			if (style == 7 && max(aq.x, aq.y) > -1.9) gcol = tile2(gt3, gp, 7.0, alt);
		} else if (rim < 2.0) {
			gcol = style == 8 ? tile2(gt3, gp, 6.0, 0.0) : tile2(gt0, gp, 8.0, alt);
		} else {
			gcol = tile2(gt1, gp, 8.0, alt);
			if (style != 8) gcol = mix(gcol, tile2(gt3, gp, 7.0, alt), patchy);
		}
		gsh = clamp(L / 0.74, 0.30, 1.12);
	}

	if (style == 0) {
		outc = saturate_col(c, 1.12);
		outc = mix(outc, outc * vec3(0.16, 0.13, 0.20), edge * 0.8);
	} else if (style == 1) {
		vec3 q = floor(saturate_col(c, 1.12) * 7.0 + 0.5) / 7.0;
		// 暗部用网点盖一层深色，越暗点越大
		vec2 g = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p2 * 2.4;
		float r = length(fract(g) - 0.5);
		float shade = clamp(1.05 - L * 1.25, 0.0, 1.0);
		float dotm = smoothstep(0.05, -0.02, r - shade * 0.52);
		outc = mix(q, q * vec3(0.55, 0.22, 0.62), dotm * 0.62);
		if (flat_ground) {
			// 地上印一层网点，一片大一片小，像旧漫画纸
			vec2 g2 = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p2 * 1.5;
			float rr = 0.40 * smoothstep(0.30, 0.75, fbm(p2 * 0.09 + 2.0));
			outc = mix(outc, outc * vec3(0.90, 0.80, 0.82), smoothstep(0.03, -0.03, length(fract(g2) - 0.5) - rr));
		}
		outc = mix(outc, vec3(0.05, 0.03, 0.08), edge);
	} else if (style == 2) {
		float wash = fbm(p2 * 0.32) * 0.26 + noise(p2 * 1.7) * 0.08;
		float t = clamp(1.0 - L + (wash - 0.17), 0.0, 1.0);
		t = mix(t, floor(t * 5.0 + 0.5) / 5.0, 0.55);
		if (flat_ground) t = max(t, smoothstep(0.52, 0.78, fbm(p2 * 0.11 + 4.0)) * 0.42 + smoothstep(0.60, 0.74, noise(p2 * vec2(0.5, 3.2))) * 0.10);
		vec3 inkc = mix(vec3(0.20, 0.21, 0.23), vec3(0.07, 0.07, 0.08), t);
		outc = mix(paper, inkc, smoothstep(0.10, 1.0, t) * 0.95);
		float dry = smoothstep(0.20, 0.55, noise(p2 * vec2(9.0, 5.0)));
		outc = mix(outc, vec3(0.08), edge * mix(0.55, 1.0, dry));
		float red = clamp((c.r - max(c.g, c.b)) * 2.6 - 0.25, 0.0, 1.0);
		outc = mix(outc, vec3(0.76, 0.16, 0.11) * (0.75 + L * 0.5), red);
		// 画的边上留白起雾
		vec2 m = abs(wp.xz) / map_half;
		float mist = smoothstep(0.72, 1.02, max(m.x, m.y) + (fbm(p2 * 0.12) - 0.5) * 0.35);
		outc = mix(outc, paper, mist * 0.8);
	} else if (style == 3) {
		if (flat_ground) {
			vec2 cp = wp.xz / 4.0;
			ivec2 ci = ivec2(floor(cp));
			vec2 cf = fract(cp);
			int k = cell_color(ci);
			outc = cell_rgb(k);
			float line = 0.0;
			float lw = 0.034;
			ivec2 nx = ci + ivec2(cf.x < 0.5 ? -1 : 1, 0);
			ivec2 nz = ci + ivec2(0, cf.y < 0.5 ? -1 : 1);
			float ex = min(cf.x, 1.0 - cf.x);
			float ez = min(cf.y, 1.0 - cf.y);
			float aa = fwidth(cp.y) * 1.2;
			if (k > 0 || cell_color(nx) != k) line = max(line, 1.0 - smoothstep(lw, lw + aa, ex));
			if (k > 0 || cell_color(nz) != k) line = max(line, 1.0 - smoothstep(lw, lw + aa, ez));
			float sh = smoothstep(0.40, 0.62, L);
			outc *= mix(0.80, 1.0, sh);
			outc = mix(outc, vec3(0.06), line);
		} else {
			vec3 best = vec3(0.96, 0.95, 0.91);
			float bd = 9.0;
			vec3 cs = saturate_col(c, 1.7);
			vec3 pal[6] = {vec3(0.96, 0.95, 0.91), vec3(0.86, 0.13, 0.10), vec3(0.98, 0.80, 0.06), vec3(0.10, 0.27, 0.70), vec3(0.72, 0.72, 0.70), vec3(0.14, 0.14, 0.15)};
			for (int i = 0; i < 6; i++) {
				float dd = distance(cs, pal[i]);
				if (dd < bd) { bd = dd; best = pal[i]; }
			}
			float lit = n.y > 0.7 ? 1.0 : (abs(n.x) > 0.6 ? 0.80 : 0.90);
			outc = best * lit;
		}
		outc = mix(outc, vec3(0.05), edge);
	} else if (style == 4) {
		// 顺着流场抹开颜色 + 流场方向的厚涂笔触
		vec2 fp = p2 * 0.10;
		float eps = 0.05;
		float a0 = fbm(fp + vec2(0.0, eps)) - fbm(fp - vec2(0.0, eps));
		float a1 = fbm(fp + vec2(eps, 0.0)) - fbm(fp - vec2(eps, 0.0));
		vec2 dir = normalize(vec2(a0, -a1) + vec2(0.0001));
		float lic = 0.0;
		vec3 smear = vec3(0.0);
		vec2 sdir = vec2(dir.x, abs(n.y) > 0.6 ? dir.y * 0.8 : -dir.y);
		for (int i = -5; i <= 5; i++) {
			float s = float(i);
			lic += noise((p2 + dir * s * 0.17) * 4.2);
			smear += texture(screen_tex, uv + sdir * s * 1.7 * px * texel).rgb;
		}
		lic = smoothstep(0.34, 0.66, lic / 11.0);
		c = pow(smear / 11.0, vec3(1.0 / 2.2));
		L = luma(c);
		vec3 night = mix(vec3(0.05, 0.09, 0.30), vec3(0.16, 0.36, 0.72), smoothstep(0.05, 0.5, L));
		night = mix(night, vec3(0.98, 0.84, 0.36), smoothstep(0.58, 1.0, L));
		outc = mix(saturate_col(c, 1.15), night, 0.40) * 0.88;
		outc *= mix(0.88, 1.12, lic);
		outc += vec3(0.10, 0.12, 0.05) * smoothstep(0.86, 1.0, lic);
		outc = mix(outc, vec3(0.03, 0.05, 0.18), edge * 0.85);
		if (painted && flat_ground) {
			outc = saturate_col(gcol, 1.05) * mix(vec3(0.42, 0.48, 0.80), vec3(1.0), smoothstep(0.35, 0.95, gsh)) * mix(0.93, 1.08, lic);
			// 路边一圈被灯照亮的厚涂
			outc = mix(outc, vec3(0.86, 0.68, 0.26), (1.0 - smoothstep(0.10, 0.26, abs(rsd))) * smoothstep(0.25, 0.6, noise(p2 * vec2(2.2, 2.2))) * 0.75);
		}
	} else if (style == 7) {
		// 莲池：一小笔一小笔点上去，每一笔只有一个颜色，没有描边，影子是紫的
		vec2 k7 = flat_ground ? vec2(3.4, 6.2) : vec2(6.5, 11.0);
		vec2 q = p2 * k7;
		vec2 ci = floor(q);
		vec2 bestc = q;
		float bd = 9.0;
		for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
			vec2 g = ci + vec2(float(i), float(j));
			vec2 o = g + vec2(hash(g), hash(g + 91.0)) * 0.8 + 0.1;
			float dd = distance(o, q);
			if (dd < bd) { bd = dd; bestc = o; }
		}
		vec2 cell = floor(bestc);
		if (painted && flat_ground) {
			outc = saturate_col(gcol, 1.08) * mix(vec3(0.62, 0.60, 0.86), vec3(1.0), smoothstep(0.40, 0.95, gsh));
			// 水边一圈亮笔触
			outc = mix(outc, vec3(0.95, 0.90, 0.80), (1.0 - smoothstep(0.08, 0.30, abs(rsd))) * step(0.42, hash(cell + 5.0)) * 0.8);
			// 水面反光，慢慢闪
			if (rsd < 0.0) outc += vec3(0.20, 0.17, 0.12) * smoothstep(0.90, 0.98, hash(cell + floor(TIME * 1.5 + hash(cell) * 7.0)));
		} else {
			vec2 dp = (bestc - q) / k7;
			vec3 wc = wp + (abs(n.y) > 0.6 ? vec3(dp.x, 0.0, dp.y) : (abs(n.x) > abs(n.z) ? vec3(0.0, dp.y, dp.x) : vec3(dp.x, dp.y, 0.0)));
			vec4 cp = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wc, 1.0);
			vec2 suv = clamp(cp.xy / cp.w * 0.5 + 0.5, vec2(0.001), vec2(0.999));
			vec3 sc = pow(clamp(texture(screen_tex, suv).rgb, 0.0, 4.0), vec3(1.0 / 2.2));
			float sl = luma(sc);
			vec3 tint = mix(vec3(0.55, 0.52, 0.80), vec3(1.0, 0.95, 0.84), smoothstep(0.15, 0.75, sl));
			// 墙和瓦自己就是画出来的，笔触只轻轻盖一层
			outc = mix(saturate_col(mix(sc, c, 0.55), 1.30), tint, 0.10) * 0.97;
			outc *= 0.94 + 0.12 * hash(cell + 13.0);
			outc += (vec3(hash(cell + 1.0), hash(cell + 2.0), hash(cell + 3.0)) - 0.5) * 0.06;
			outc = mix(outc, outc * vec3(0.48, 0.44, 0.70), edge * 0.75);
		}
		outc *= 0.97 + 0.06 * noise(p2 * vec2(9.0, 26.0));
	} else if (style == 8) {
		// 浮世：平涂三个色阶，靛蓝线，木纹和纸纹
		vec3 indigo = vec3(0.09, 0.17, 0.30);
		vec3 paperc = vec3(0.95, 0.90, 0.78);
		if (painted && flat_ground) {
			outc = mix(gcol, gcol * vec3(0.55, 0.62, 0.78), 1.0 - smoothstep(0.55, 0.62, gsh));
			float shore = rsd + sin(TIME * 0.9 + (wp.x + wp.z) * 0.5) * 0.10;
			if (rsd < 0.0) outc = mix(outc, paperc, 1.0 - smoothstep(0.34, 0.40, -shore + noise(wp.xz * 2.4) * 0.35 - 0.2));
			outc = mix(outc, indigo, 1.0 - smoothstep(0.045, 0.085, abs(rsd)));
		} else {
			vec3 sc = saturate_col(c, 1.15);
			float tone = L > 0.60 ? 1.0 : (L > 0.34 ? 0.78 : 0.52);
			vec3 hue = sc / max(max(sc.r, max(sc.g, sc.b)), 0.05);
			outc = mix(hue, paperc, 0.24) * tone;
			outc = mix(outc, indigo * 1.4, (1.0 - tone) * 0.55);
			// 墙面底下一道晕染
			if (abs(n.y) < 0.5) outc = mix(outc, indigo * 1.7, smoothstep(1.5, 0.0, wp.y) * 0.35);
		}
		outc *= 0.955 + 0.075 * noise(vec2(p2.x * 1.4, p2.y * 17.0) + noise(p2 * 0.8) * 3.0);
		outc = mix(outc, indigo * 0.6, edge);
	} else if (style == 9) {
		// 黑白点阵：先算出明暗，再用固定在地上的网点变成两种颜色
		float v = 0.0;
		if (flat_ground) {
			float sh = smoothstep(0.10, 0.45, L / max(0.30, 0.1));
			float zsd = road_sd(wp.xz);
			vec2 aq = abs(wp.xz) - plaza;
			if (zsd < 0.0) {
				float wl = sin(wp.z * 7.0 + sin(wp.x * 0.9 + TIME * 0.5) * 1.6 + noise(wp.xz * 0.7) * 5.0);
				v = 0.05 + 0.42 * smoothstep(0.80, 0.98, wl) * step(0.45, noise(wp.xz * vec2(0.8, 3.0) + TIME * 0.15));
			} else if (max(aq.x, aq.y) < 0.0) {
				float row = floor(wp.z / 1.1);
				float seam = min(abs(fract(wp.z / 1.1) - 0.5), 9.0);
				float butt = abs(fract((wp.x + hash(vec2(row, 3.0)) * 5.0) / 5.0) - 0.5);
				v = 0.07 + 0.07 * hash(vec2(row, floor((wp.x + hash(vec2(row, 3.0)) * 5.0) / 5.0)));
				v = mix(v, 0.0, step(0.462, seam) + step(0.492, butt));
			} else {
				v = 0.05 + 0.16 * smoothstep(0.45, 0.75, fbm(wp.xz * 0.35)) + 0.5 * step(0.985, noise(wp.xz * vec2(9.0, 2.6)));
			}
			v = mix(v * 0.25, v, sh);
			v = max(v, 1.0 - smoothstep(0.05, 0.10, abs(zsd)));
		} else {
			v = smoothstep(0.06, 0.72, L);
			v *= n.y > 0.7 ? 1.0 : (abs(n.x) > 0.6 ? 0.62 : 0.80);
		}
		v = clamp(v, 0.0, 1.0);
		float cells = 24.0;
		float bw = step(bayer(ivec2(floor(p2 * cells + 4096.0))), v);
		// 物体边上勾白线，亮面旁边勾黑线
		bw = mix(bw, v > 0.62 ? 0.0 : 1.0, step(0.45, edge));
		outc = mix(vec3(0.085, 0.10, 0.115), vec3(0.90, 0.875, 0.78), bw);
	} else if (style == 5) {
		vec3 board = vec3(0.115, 0.225, 0.185);
		float dust = fbm(p2 * 0.5) * 0.10 + noise(p2 * vec2(2.0, 14.0)) * 0.035;
		outc = board + dust * 0.75;
		vec3 hue = c / max(max(c.r, max(c.g, c.b)), 0.05);
		vec3 pastel = mix(vec3(0.92, 0.95, 0.92), hue, 0.62);
		float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		float grain = noise(p2 * 34.0);
		if (!flat_ground) {
			float hatch = abs(fract((p2.x + p2.y) * 2.6) - 0.5) * 2.0;
			float fill = smoothstep(0.52, 0.80, hatch) * smoothstep(0.25, 0.7, grain + 0.18);
			float slope = step(0.2, n.y) * step(n.y, 0.97); // 坡屋顶涂得实一点
			outc = mix(outc, pastel, fill * (0.30 + sat * 0.45 + slope * 0.25) * smoothstep(0.15, 0.6, L));
			outc = mix(outc, pastel, smoothstep(0.62, 0.85, L) * smoothstep(0.1, 0.5, grain) * 0.75);
			outc = mix(outc, pastel, slope * 0.16);
		} else {
			outc = mix(outc, pastel, smoothstep(0.66, 0.95, L) * smoothstep(0.2, 0.6, grain) * 0.75);
			// 淡淡的坐标格
			vec2 gr = abs(fract(wp.xz / 4.0 + 0.5) - 0.5) * 4.0;
			float gl = 1.0 - smoothstep(0.02, 0.07, min(gr.x, gr.y));
			outc = mix(outc, vec3(0.8, 0.88, 0.82), gl * 0.13 * step(0.4, grain));
		}
		outc = mix(outc, mix(vec3(0.95, 0.97, 0.93), pastel, 0.35), edge * smoothstep(0.10, 0.5, grain + 0.12));
	} else if (style == 6) {
		vec3 wax = saturate_col(c, 1.45);
		wax = mix(wax, vec3(1.0), 0.10);
		vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p2;
		q.y += (noise(q * 0.7) - 0.5) * 0.5;
		float st = noise(vec2(q.x * 0.9, q.y * 7.0)) * 0.6 + noise(vec2(q.x * 3.0, q.y * 21.0)) * 0.4;
		float grain = noise(p2 * 30.0);
		float cover = smoothstep(0.20, 0.50, st + (grain - 0.5) * 0.35);
		outc = mix(vec3(0.995, 0.985, 0.95), wax, mix(0.42, 0.98, cover));
		outc *= mix(1.0, 0.88, smoothstep(0.55, 0.8, st));
		outc = mix(outc, vec3(0.26, 0.17, 0.22), edge * smoothstep(0.12, 0.55, grain + 0.1) * 0.92);
	}
#include "res://stages/world_post_tail.gdshaderinc"

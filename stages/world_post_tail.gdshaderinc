// 画风滤镜共用的后半：天空、擂台压暗、画布慢慢画出来
	if (sky) {
		outc = mix(outc, bg, style == 9 ? 0.92 : (style == 5 || style == 4 ? 0.35 : 0.75));
	}

	// --- 场景退后一步：颜色收一点，离主角越远越暗一点，眼睛自然落在人身上（人物和预警画在滤镜之上，不受影响） ---
	if (!sky && style != 9) {
		outc = mix(vec3(dot(outc, vec3(0.299, 0.587, 0.114))), outc, 0.84);
		outc *= 1.0 - 0.17 * smoothstep(7.0, 17.0, distance(wp.xz, hero));
	}

	// --- 擂台外压暗 ---
	if (arena_k > 0.001) {
		vec2 q = abs(wp.xz - arena.xy) - arena.zw;
		float out_d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
		float k = smoothstep(0.2, 7.0, out_d) * arena_k;
		outc = mix(outc, outc * 0.22, k);
	}

	// --- 画还没画到的地方是白画布，边上是铅笔稿 ---
	if (reveal < 200.0) {
		float rd = distance(wp.xz, reveal_center) + (fbm(p2 * 0.45) - 0.5) * 7.0;
		float un = smoothstep(reveal - 0.7, reveal + 0.7, rd);
		float weave = (sin(p2.x * 42.0) + sin(p2.y * 42.0)) * 0.012;
		vec3 canvas = mix(vec3(0.94, 0.92, 0.87) + weave, vec3(0.45, 0.43, 0.42), edge * 0.6);
		outc = mix(outc, canvas, un);
	}
	ALBEDO = g2l(clamp(outc, 0.0, 1.35));
}

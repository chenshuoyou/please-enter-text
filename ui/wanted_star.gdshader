shader_type canvas_item;
// 通缉星星液态容器着色器：标准五角星外轮廓 + 粗黑描边 + 不规则波浪液面从底往上涨

const vec2 K1 = vec2(0.809016994375, -0.587785252292);
const vec2 K2 = vec2(-0.809016994375, -0.587785252292);

uniform float fill_amount : hint_range(0.0, 1.0) = 0.0;
uniform float color_progress : hint_range(0.0, 1.0) = 0.0;
uniform float phase_seed = 0.0;
uniform float time_sec = 0.0;

float sd_star5(vec2 p, float r, float rf) {
	p.x = abs(p.x);
	p -= 2.0 * max(dot(K1, p), 0.0) * K1;
	p -= 2.0 * max(dot(K2, p), 0.0) * K2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-K1.y, K1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	// 居中并让 +Y 朝上，使五角星单尖正指上方
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	float r = 0.76;
	float rf = 0.44;
	float d = sd_star5(p, r, rf);

	float aa = 0.055;
	float outline_w = 0.17;

	// 星形内部遮罩与粗黑描边遮罩
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float outer = 1.0 - smoothstep(outline_w - aa, outline_w + aa, d);

	if (outer <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		// 星形内部纵坐标归一化（从底尖 -0.62 到顶尖 +0.76）
		float y_norm = clamp((p.y + 0.62) / 1.38, 0.0, 1.0);

		// 多频率/不同相位正弦叠加，制造每颗星独立的不规则波浪
		float t = time_sec;
		float ph = phase_seed;
		float w1 = sin(p.x * 8.5 + t * 4.1 + ph * 6.2831);
		float w2 = sin(p.x * 15.7 - t * 6.4 + ph * 13.37) * 0.58;
		float w3 = sin(p.x * 24.3 + t * 9.2 + ph * 21.91) * 0.34;
		float w4 = sin(p.x * 4.7 - t * 2.7 + ph * 4.19) * 0.42;
		float wave = (w1 + w2 + w3 + w4) / 2.34;

		// 空星与满星时收平波幅，保证 0% 全空、100% 实心
		float amp = 0.095 * smoothstep(0.0, 0.08, fill_amount) * smoothstep(1.0, 0.91, fill_amount);
		float surface = fill_amount + wave * amp;

		float liq_mask = 1.0 - smoothstep(surface - 0.045, surface + 0.045, y_norm);
		if (fill_amount <= 0.002) {
			liq_mask = 0.0;
		} else if (fill_amount >= 0.998) {
			liq_mask = 1.0;
		}

		// 液体颜色随整体通缉进度从米白/浅色逐渐变猩红
		vec3 col_cream = vec3(0.96, 0.90, 0.75);
		vec3 col_mid = vec3(0.95, 0.38, 0.28);
		vec3 col_crimson = vec3(0.86, 0.06, 0.16);
		vec3 liq_base = color_progress < 0.5
			? mix(col_cream, col_mid, color_progress * 2.0)
			: mix(col_mid, col_crimson, (color_progress - 0.5) * 2.0);
		// 液内微纵深渐变 + 液面高光边线
		vec3 liq_col = liq_base * mix(0.82, 1.08, y_norm);
		float foam = (1.0 - smoothstep(0.0, 0.085, abs(y_norm - surface)))
			* smoothstep(0.02, 0.10, fill_amount) * smoothstep(0.98, 0.90, fill_amount);
		liq_col = mix(liq_col, vec3(0.99, 0.96, 0.90), foam * 0.65);

		// 空星内部为深色半透明，带一点中心暗光泽
		vec4 empty_col = vec4(0.11, 0.09, 0.10, 0.80);
		vec4 fill_col = vec4(liq_col, 1.0);
		vec4 inner_col = mix(empty_col, fill_col, liq_mask);

		// 粗黑 P5 描边
		vec4 outline_col = vec4(0.05, 0.04, 0.05, 1.0);
		vec4 final_col = mix(outline_col, inner_col, inside);
		final_col.a *= outer;
		COLOR = final_col;
	}
}

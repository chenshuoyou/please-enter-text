shader_type canvas_item;
// 界面跟着画风换皮：原来的红、黑、米白三种颜色分别换成这幅画的主色、深色、纸色，
// 再盖一层这幅画的笔触。图标等别的颜色不动（黑白世界除外，它只剩两种颜色）
uniform int style = 0;
uniform vec3 accent : source_color = vec3(0.78, 0.06, 0.15);
uniform vec3 dark : source_color = vec3(0.06, 0.05, 0.06);
uniform vec3 paper : source_color = vec3(0.95, 0.89, 0.74);
uniform bool has_pattern = false;
uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float bayer(vec2 c) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 k = ivec2(int(mod(c.x, 4.0)), int(mod(c.y, 4.0)));
	return (float(m[k.y * 4 + k.x]) + 0.5) / 16.0;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 p = SCREEN_UV * vec2(1280.0, 720.0);
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));

	// 三种颜色各占多少
	float is_red = smoothstep(0.18, 0.34, c.r - max(c.g, c.b)) * (1.0 - smoothstep(0.10, 0.22, abs(c.g - c.b)));
	float is_dark = (1.0 - smoothstep(0.16, 0.30, mx)) * (1.0 - is_red);
	float is_paper = smoothstep(0.62, 0.80, mn / 0.9 + 0.10) * (1.0 - smoothstep(0.26, 0.40, sat));

	// 左上横幅和头像底下两大块，直接铺这幅画的花纹
	bool big = (p.y + p.x * 0.30 < 160.0) || (p.x < 192.0 && p.y > 530.0);
	vec3 a = accent;
	if (big) {
		if (has_pattern) {
			a = texture(pattern, p / 230.0).rgb;
			a = style == 4 ? a * 1.25 : a;
		} else if (style == 1) {
			vec2 q = mat2(vec2(0.7, 0.7), vec2(-0.7, 0.7)) * p / 11.0;
			a = mix(accent, vec3(1.0, 0.84, 0.24), step(length(fract(q) - 0.5), 0.30));
		} else if (style == 2) {
			float w = noise(p * 0.012 + noise(p * 0.03) * 1.5) * 0.7 + noise(p * vec2(0.02, 0.35)) * 0.3;
			a = mix(vec3(0.16, 0.16, 0.15), vec3(0.62, 0.60, 0.55), smoothstep(0.25, 0.75, w));
		} else if (style == 3) {
			vec2 g = p / vec2(74.0, 58.0);
			float id = hash(floor(g + vec2(0.0, 0.37 * floor(g.x))));
			vec2 f = fract(g + vec2(0.0, 0.37 * floor(g.x)));
			a = id < 0.30 ? vec3(0.84, 0.16, 0.10) : (id < 0.52 ? vec3(0.96, 0.78, 0.15) : (id < 0.72 ? vec3(0.12, 0.30, 0.62) : vec3(0.95, 0.93, 0.87)));
			a = mix(a, dark, step(min(f.x * 74.0, f.y * 58.0), 6.0));
		} else if (style == 5) {
			float h = smoothstep(0.70, 0.92, abs(sin((p.x + p.y) * 0.32 + noise(p * 0.05) * 3.0)));
			a = mix(dark * 1.25, accent, h * (0.35 + 0.65 * noise(p * 0.5)));
		} else if (style == 6) {
			float h = 0.5 + 0.5 * sin((p.x * 0.8 + p.y) * 0.55 + noise(p * 0.04) * 6.0);
			a = mix(accent, vec3(1.0, 0.80, 0.30), h * 0.55) * (0.90 + 0.14 * noise(p * 1.2));
		}
	}
	// 原图红色里的明暗（网点、描边）留着
	vec3 red_to = a * (big ? mix(0.72, 1.0, smoothstep(0.35, 0.72, c.r)) : clamp(c.r / 0.80, 0.0, 1.18));
	red_to = mix(red_to, paper, clamp(min(c.g, c.b) * 1.1 - 0.12, 0.0, 1.0));

	vec3 o = c;
	o = mix(o, dark + c * 0.35, is_dark);
	o = mix(o, paper * clamp(lum / 0.90, 0.75, 1.06), is_paper);
	o = mix(o, red_to, is_red);

	float al = COLOR.a;
	if (style == 2) {
		o *= 0.93 + 0.10 * noise(p * vec2(0.5, 1.6));
	} else if (style == 4 || style == 7) {
		// 厚涂：斜着的短笔触
		vec2 q = mat2(vec2(0.86, 0.5), vec2(-0.5, 0.86)) * p;
		o *= 0.90 + 0.18 * noise(q * vec2(0.16, 0.75));
	} else if (style == 5) {
		// 粉笔：一粒一粒掉粉
		o *= 0.84 + 0.22 * noise(p * 1.7);
		al *= 0.90 + 0.10 * step(0.18, noise(p * 1.3 + 7.0));
	} else if (style == 6) {
		o *= 0.88 + 0.18 * noise(vec2(p.x + p.y, p.x - p.y) * vec2(0.9, 0.12));
	} else if (style == 8) {
		// 木纹
		o *= 0.93 + 0.11 * noise(vec2(p.x * 0.05 + noise(p * 0.02) * 2.0, p.y * 0.9));
	} else if (style == 9) {
		float v = is_red > 0.5 ? (big ? 0.10 + 0.42 * smoothstep(0.0, 540.0, p.x + p.y * 0.6) : 0.55) : smoothstep(0.10, 0.85, lum);
		o = mix(dark, paper, step(bayer(floor(p / 1.5)), v));
	}
	COLOR = vec4(o, al);
}

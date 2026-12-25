shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
// 贴图版三渲二：底色来自模型贴图；光向固定在镜头空间，只压一层干净的影子，皮肤不压影
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lift = 0.0;        // 贴图若整体提亮过，这里压回去
uniform float sat = 1.12;
uniform vec3 key = vec3(-0.45, 0.62, 0.64);
uniform float t1 = -0.02;
uniform float w1 = 0.03;
uniform vec3 shade_tint : source_color = vec3(0.70, 0.60, 0.76);
uniform float rim_amt = 0.5;
uniform vec3 rim_col : source_color = vec3(0.0);  // 高光偏色（主角头发的红光）
uniform float rim_from = 0.62;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float alpha = 1.0;
uniform float gain = 1.0;        // 只提亮深色（头发、大衣），脸不动，免得过曝
uniform float lean = 0.0;
uniform float bias = 0.0;        // 深度整体往镜头挪几米：身子后仰时脚跟不会陷进地里
uniform float skin_flat = 1.0;
uniform float nega = 0.0;        // 1 = 明暗翻转成负片（底片先生二阶段）
// 半透明用网点，免得露出模型里面叠着的面
uniform vec3 hole = vec3(0.0);   // 主角被挡住时，在他身边开个小窗（世界坐标）
uniform float hole_k = 0.0;
uniform float cut = 0.0;         // 1 只留左半边，-1 只留右半边（对半哥掰开）
varying vec2 rest;
uniform vec3 cut_col : source_color = vec3(0.93, 0.86, 0.72);
varying vec4 vclip;
varying vec3 vhole;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void vertex() {
	rest = UV2;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * (max(VERTEX.y, 0.0) * lean + bias), 1.0);
	cp.z = c2.z / c2.w * cp.w;
	vclip = cp;
	vec4 hc = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hole, 1.0);
	vhole = vec3(hc.xy / max(hc.w, 0.001), 1.25 * abs(PROJECTION_MATRIX[1][1]) / max(hc.w, 0.001));
	POSITION = cp;
}
void fragment() {
	float jag = rest.x - 0.5 + 0.016 * (abs(fract(rest.y * 9.0) - 0.5) * 4.0 - 1.0) + 0.007 * (abs(fract(rest.y * 23.0) - 0.5) * 4.0 - 1.0);
	if (jag * cut < 0.0) discard;
	if (hole_k > 0.01) {
		vec2 hq = vclip.xy / vclip.w - vhole.xy;
		hq.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		if (bayer(FRAGCOORD.xy) < hole_k * 0.85 * (1.0 - smoothstep(vhole.z * 0.62, vhole.z * 1.2, length(hq)))) discard;
	}
	if (alpha < 0.99 && bayer(FRAGCOORD.xy) > alpha) discard;
	vec3 n = normalize(NORMAL);
	float l = dot(n, normalize(key));
	vec3 s = clamp((texture(tex, UV).rgb - lift) / (1.0 - lift), 0.0, 1.0);
	float g = dot(s, vec3(0.3, 0.59, 0.11));
	s = clamp(mix(vec3(g), s, sat), 0.0, 1.0);
	s = mix(s, mix(vec3(0.94, 0.91, 0.83), vec3(0.08, 0.095, 0.11), smoothstep(0.15, 0.75, g)), step(fract(sin(dot(floor(FRAGCOORD.xy / 3.0), vec2(12.9898, 78.233))) * 43758.5453) + 0.001, nega));
	vec3 base = pow(s, vec3(2.2));
	float skin = smoothstep(0.72, 0.82, s.r) * smoothstep(0.55, 0.66, s.g) * skin_flat;
	float lit = max(smoothstep(t1 - w1, t1 + w1, l), skin);
	vec3 c = mix(base * shade_tint * 0.86, base, lit);
	float rim = smoothstep(rim_from, rim_from + 0.06, 1.0 - abs(n.z)) * smoothstep(0.25, 0.35, l) * (1.0 - skin);
	c += (base + vec3(0.012)) * rim * rim_amt;
	c += rim_col * rim * (1.0 - smoothstep(0.10, 0.25, g));
	if (abs(cut) > 0.5 && !FRONT_FACING) { // 从切口看进去：一圈圈石头纹，不是空心的
		float band = step(0.5, fract(rest.y * 14.0 + sin(rest.y * 31.0) * 0.35));
		c = pow(mix(cut_col, cut_col * 0.80, band), vec3(2.2));
	}
	ALBEDO = mix(c * mix(gain, 1.0, smoothstep(0.18, 0.45, g)), flash.rgb, flash.a);
	ALPHA = 1.0; // 进半透明队列：画在画风滤镜上面，不被染色、不被勾线
}

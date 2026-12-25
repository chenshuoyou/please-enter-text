shader_type canvas_item;
render_mode unshaded;
// 底片效果：把画面里某块地方（按地面位置算）整个翻成负片，人和 Boss 也一起翻。先白闪一下，再是负片，最后按网点退掉
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec3 cam;
uniform mat3 basis_;
uniform vec2 lens;
uniform int count = 0;
uniform vec4 at[6];    // x z 朝向x 朝向z
uniform vec4 shape[6]; // 种类(0 扇形 1 长条 2 全场 3 圆) 宽或半角 长或半径 —
uniform vec2 power[6]; // 负片强度 白闪强度
uniform vec3 pale : source_color = vec3(0.937, 0.910, 0.824);
uniform vec3 dark : source_color = vec3(0.078, 0.094, 0.110);
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void fragment() {
	vec2 ndc = SCREEN_UV * 2.0 - 1.0; ndc.y = -ndc.y;
	vec3 d = basis_ * vec3(ndc * lens, -1.0);
	vec2 g = cam.xz + d.xz * (cam.y / max(-d.y, 0.0001));
	float neg = 0.0; float white = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 v = g - at[i].xy; vec2 f = at[i].zw; bool in_ = false;
		float fw = dot(v, f); float sd = abs(v.x * f.y - v.y * f.x);
		if (shape[i].x < 0.5) in_ = length(v) < shape[i].z && (fw > cos(shape[i].y) * length(v));
		else if (shape[i].x < 1.5) in_ = fw > 0.0 && fw < shape[i].z && sd < shape[i].y;
		else if (shape[i].x < 2.5) in_ = true;
		else in_ = length(v) < shape[i].z;
		if (in_) { neg = max(neg, power[i].x); white = max(white, power[i].y); }
	}
	if (neg <= 0.0 && white <= 0.0) discard;
	float b = bayer(FRAGCOORD.xy / 3.0);
	// 退场：一格格圆网点从满缩到没（像印刷网点），不用细密的抖动点，免得和地面花纹打架出摩尔纹
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy * SCREEN_PIXEL_SIZE.y * 58.0;
	float dotr = length(fract(q) - 0.5) * 1.4142;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float t = smoothstep(0.12, 0.80, 1.0 - l);
	t = floor(t * 3.0 + b * 0.9) / 3.0;
	if (white > b) COLOR = vec4(1.0, 0.985, 0.93, 1.0);
	else if (neg * 1.02 > dotr) COLOR = vec4(mix(dark, pale, clamp(t, 0.0, 1.0)), 1.0);
	else discard;
}

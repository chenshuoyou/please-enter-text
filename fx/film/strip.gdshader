shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
// 一条真的胶片：齿孔是镂空的，甩出去时带着波浪和扭转，然后落平、抽走
uniform float len = 15.0;
uniform float width = 1.7;
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float wave = 0.0;
uniform float seed = 0.0;
uniform int look = 2; // 0 干净灰格 1 强对比画面 2 灰格加淡影（现用）
uniform vec3 pale : source_color = vec3(0.937, 0.910, 0.824);
uniform vec3 dark : source_color = vec3(0.078, 0.094, 0.110);
varying float along;
varying float tilt;
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void vertex() {
	float s = VERTEX.z;
	float z = mix(tail, head, s) * len;
	along = z - head * len; // 花纹跟着片头走，看着是被抽出来的
	float ph = z * 1.15 - TIME * 26.0 + seed;
	float amp = wave * smoothstep(0.0, 2.0, z) * (0.35 + 0.65 * z / len);
	float y = 0.10 + amp * (1.05 + sin(ph)) * 0.75;
	float th = amp * 0.75 * sin(ph * 0.62 + 1.0);
	float side = VERTEX.x * width;
	tilt = cos(ph) * amp;
	VERTEX = vec3(cos(th) * side + amp * 0.42 * sin(ph * 0.55), y + sin(th) * side, z);
}
void fragment() {
	float u = UV.x; float v = along / 1.45;
	float e = min(u, 1.0 - u);
	float h = fract(v * 6.0);
	if (e > 0.045 && e < 0.115 && h > 0.28 && h < 0.74) discard;
	float f = fract(v);
	bool win = e > 0.17 && f > 0.07 && f < 0.93;
	float b = bayer(FRAGCOORD.xy / 2.0);
	vec3 c = win ? pale : dark;
	vec2 p = vec2((u - 0.17) / 0.66, (f - 0.07) / 0.86);
	float id = floor(v);
	if (win && look == 0) {          // 干净灰格
		c = mix(pale, dark, step(b, 0.55));
	} else if (win && look == 1) {   // 强对比画面
		if (p.x < 0.30 + 0.16 * sin(p.y * 6.0 + id * 2.1)) c = dark;
		if (distance(p, vec2(0.72, 0.30 + 0.4 * fract(id * 0.37))) < 0.13) c = dark;
	} else if (win) {                // 格子最醒目，画面只是淡影：远看是胶片，近看有内容，一格接一格在动
		float ink = 0.20;
		float hill = 0.26 + 0.10 * sin(p.y * 5.0 + 0.6) + 0.05 * sin(p.y * 13.0);
		if (p.x < hill) ink = 0.62;
		float k = fract(id * 0.125);
		if (distance(vec2(p.x * 0.80, p.y), vec2(0.80 * (0.52 + 0.26 * sin(k * 3.14159)), 0.12 + 0.76 * k)) < 0.12) ink = 0.62;
		c = mix(pale, dark, step(b, ink));
	}
	ALBEDO = c;
	ALPHA = 1.0;
}

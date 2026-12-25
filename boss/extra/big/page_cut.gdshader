shader_type canvas_item;
// 一刀把整张画切成好几块：每块沿着刀口各自滑开，露出底下的白纸，再合上
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 cuts[8]; // xy 经过的点（0~1），zw 方向
uniform int n = 0;
uniform float amp = 0.0; // 滑开多少（屏高的几分之几）
uniform float line_w = 0.0; // 刀口多宽
uniform float gray = 0.0;
uniform float aspect = 1.777;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = vec2(0.0);
	float gap = 0.0;
	for (int i = 0; i < n; i++) {
		vec2 q = (uv - cuts[i].xy) * vec2(aspect, 1.0);
		vec2 d = cuts[i].zw;
		float s = q.x * d.y - q.y * d.x;
		off += (d * 0.8 + vec2(d.y, -d.x) * 0.6) * sign(s) * amp * (1.0 - 0.10 * float(i));
		gap = max(gap, 1.0 - smoothstep(line_w * 0.7, line_w, abs(s)));
	}
	vec3 c = texture(screen, clamp(uv - off / vec2(aspect, 1.0), vec2(0.001), vec2(0.999))).rgb;
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(c, vec3(l) * vec3(0.98, 0.96, 0.90), gray);
	c = mix(c, vec3(0.97, 0.95, 0.88), line_w > 0.0001 ? gap : 0.0);
	COLOR = vec4(c, 1.0);
}

shader_type canvas_item;
// 次元斩：画面先沉下去，收刀那一下沿着几道大口子错开，再合上
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 cuts[4];        // xy 经过的点（0~1），zw 方向
uniform int n = 0;
uniform float amp = 0.0;     // 错开多少（屏高的几分之几）
uniform float dark = 0.0;
uniform float aspect = 1.777;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = vec2(0.0);
	for (int i = 0; i < n; i++) {
		vec2 q = (uv - cuts[i].xy) * vec2(aspect, 1.0);
		vec2 d = cuts[i].zw;
		off += d * sign(q.x * d.y - q.y * d.x) * amp * (1.0 - 0.18 * float(i));
	}
	vec3 c = texture(screen, clamp(uv - off / vec2(aspect, 1.0), vec2(0.001), vec2(0.999))).rgb;
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	COLOR = vec4(mix(c, vec3(l) * 0.42, dark), 1.0);
}

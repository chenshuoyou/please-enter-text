shader_type canvas_item;
render_mode unshaded;
// 收刀那一下：整个画面变成一张水墨画（纸白、三层墨、只留红色），再一格格退回来
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float k = 0.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 p = FRAGCOORD.xy * SCREEN_PIXEL_SIZE.y;
	float n = vn(p * 5.0 + seed) * 0.6 + vn(p * 13.0 + seed) * 0.4;
	if (n > k * 1.05) discard;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114)) + (n - 0.5) * 0.10;
	vec3 o = mix(vec3(0.05, 0.055, 0.075), vec3(0.40, 0.42, 0.45), step(0.16, l));
	o = mix(o, vec3(0.72, 0.72, 0.70), step(0.36, l));
	o = mix(o, vec3(0.965, 0.945, 0.885), step(0.56, l));
	float red = smoothstep(0.16, 0.26, c.r - max(c.g, c.b)) ;
	o = mix(o, vec3(0.78, 0.12, 0.10), red);
	COLOR = vec4(o, 1.0);
}

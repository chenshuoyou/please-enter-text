// 主角身边留一小块空当：再大的特效也不盖住人。边缘照样是烧开的样子
global uniform vec3 hero_at;
uniform float window = 1.0;  // 0 = 不留（比如 Boss 自己的东西）
varying vec4 wclip;
varying vec3 whole;
vec3 window_v(mat4 pv, float p11) {
	vec4 hc = pv * vec4(hero_at, 1.0);
	return vec3(hc.xy / max(hc.w, 0.001), 0.95 * abs(p11) / max(hc.w, 0.001));
}
float window_f(vec4 clip, vec3 at, vec2 vp, float n) {
	vec2 q = clip.xy / clip.w - at.xy;
	q.x *= vp.x / vp.y;
	return mix(9.0, (length(q) / max(at.z, 0.0001) - 1.0) * 0.9 + (n - 0.5) * 0.35, step(0.5, window));
}

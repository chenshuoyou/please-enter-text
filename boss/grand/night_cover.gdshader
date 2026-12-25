shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 永夜：整块地变黑，只有灯下是亮的。画在哪黑就打在哪。
uniform vec2 lamps[3];
uniform float lamp_r = 2.9;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float boom = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = 999.0;
	for (int i = 0; i < 3; i++) d = min(d, distance(wp.xz, lamps[i]));
	float dark = smoothstep(lamp_r - 0.05, lamp_r + 0.05, d);
	float swirl = sin(length(wp.xz) * 2.4 - TIME * 5.0 + atan(wp.z, wp.x) * 3.0) * 0.5 + 0.5;
	vec3 night = mix(vec3(0.01, 0.01, 0.05), vec3(0.06, 0.09, 0.32), swirl * 0.6);
	night = mix(night, vec3(1.0, 0.75, 0.2), boom * 0.9);
	float ring = 1.0 - smoothstep(0.06, 0.16, abs(d - lamp_r));
	vec3 lamp = vec3(1.0, 0.86, 0.35);
	ALBEDO = mix(mix(lamp, night, dark), lamp * 1.3, ring);
	ALPHA = clamp(mix(0.22, mix(0.35, 0.94, progress), dark) + ring, 0.0, 1.0) * fade;
}

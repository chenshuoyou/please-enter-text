shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always;
#include "res://boss/grand/dragon/spine.gdshaderinc"
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float awake = 0.0;
varying vec3 vn;
void vertex() {
	vec3 o, s, u;
	frame(VERTEX.y, o, s, u);
	vec3 r = s * VERTEX.x + u * VERTEX.z;
	NORMAL = r;
	vn = r;
	VERTEX = o + r * girth(UV.x);
}
void fragment() {
	// 鱼鳞：一片压着一片，靠头的压在上面
	vec2 q = vec2(UV.x * 40.0, UV.y * 12.0);
	float lum = 0.35;
	float ink = 0.0;
	for (int j = 0; j < 3; j++) {
		float r = floor(q.x) - 1.0 + float(j);
		float od = 0.5 * mod(r, 2.0);
		vec2 c = vec2(r, floor(q.y - od) + 0.5 + od);
		vec2 d = q - c;
		float l = length(d * vec2(0.80, 1.25));
		if (l < 0.80 && d.x > -0.2) {
			lum = mix(0.52, 0.97, smoothstep(0.1, 1.0, d.x + 0.25)) - 0.10 * smoothstep(0.25, 0.6, abs(d.y));
			ink = smoothstep(0.68, 0.75, l);
			break;
		}
	}
	float belly = smoothstep(0.62, 0.68, -vn.y);
	float band = abs(fract(UV.x * 34.0) - 0.5) * 2.0;
	lum = mix(lum, 0.93, belly);
	ink = mix(ink, smoothstep(0.80, 0.90, band), belly);
	float k = smoothstep(-0.05, 0.05, dot(normalize(NORMAL), normalize(vec3(-0.45, 0.62, 0.64))));
	vec3 c = vec3(0.96, 0.95, 0.92) * lum;
	c = mix(c, vec3(0.06, 0.055, 0.065), ink * 0.92);
	c = mix(c, c * vec3(1.0, 0.66, 0.58), awake * 0.75);
	c *= mix(vec3(0.50, 0.49, 0.56), vec3(1.0), k);
	ALBEDO = mix(pow(c, vec3(2.2)), flash.rgb, flash.a);
	ALPHA = 1.0;
}

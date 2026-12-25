shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, depth_prepass_alpha;
// 三渲二：光向固定在镜头空间，不受场景灯光影响；一个 shader 换参数就换画风
uniform sampler2D face_tex : source_color, filter_linear_mipmap;
uniform bool is_face = false;
uniform float face_cell = 0.0;
uniform vec3 key = vec3(-0.45, 0.62, 0.64);
uniform float t1 = 0.10;
uniform float w1 = 0.02;
uniform vec3 shade_tint : source_color = vec3(0.70, 0.58, 0.74);
uniform float ring = 1.0;
uniform vec3 ring_col : source_color = vec3(0.80, 0.24, 0.34);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float alpha = 1.0;
uniform float gain = 1.0;
uniform float lean = 0.0; // 人物向后仰着摆放，深度按“直立”算，头才不会插进身后的墙
varying vec3 vcol;
varying float part;
void vertex() { vcol = pow(COLOR.rgb, vec3(2.2)); part = UV2.x * 8.0;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 cp = PROJECTION_MATRIX * v;
	vec4 c2 = PROJECTION_MATRIX * vec4(v.xyz - normalize(v.xyz) * max(VERTEX.y, 0.0) * lean, 1.0);
	cp.z = c2.z / c2.w * cp.w;
	POSITION = cp;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	float l = dot(n, normalize(key));
	float lit = smoothstep(t1 - w1, t1 + w1, l);
	vec3 base = vcol;
	bool hair = part > 0.5 && part < 1.5;
	if (is_face) {
		vec2 u = vec2(clamp(UV.x, 0.004, 0.996), clamp(UV.y, 0.004, 0.996));
		base = texture(face_tex, vec2((u.x + face_cell) * 0.25, 1.0 - u.y)).rgb;
		// 刘海投影 + 脸颊边缘阴影
		lit = smoothstep(-0.52, -0.48, l) * (1.0 - smoothstep(0.500, 0.515, u.y + 0.02 * sin(u.x * 40.0)));
	}
	vec3 dark = base * shade_tint * 0.86;
	if (is_face || (part > 1.5 && part < 2.5)) dark = base * vec3(0.90, 0.62, 0.60);
	vec3 c = mix(dark, base, lit);
	if (hair) {
		// 每缕两侧压一道暗线，发束才分得开
		float e = abs(cos(UV.x * 6.28318));
		c = mix(c, base * vec3(0.42, 0.34, 0.42), smoothstep(0.86, 0.90, e) * 0.85 * step(0.06, UV.y));
		// 头发高光：一圈断开的亮带
		float v = UV.y + 0.03 * sin(UV.x * 6.283);
		float band = smoothstep(0.17, 0.19, v) * (1.0 - smoothstep(0.25, 0.27, v)) * smoothstep(0.35, 0.40, l);
		c = mix(c, pow(ring_col, vec3(1.0)), band * ring * 0.75);
	}
	if (part > 2.5 && part < 3.5) c += vec3(0.10, 0.08, 0.08) * smoothstep(0.86, 0.89, l);
	if (part > 3.5) c = mix(c, vec3(1.0), smoothstep(0.7, 0.74, l));
	// 边缘冷光，只在受光侧
	float rim = smoothstep(0.62, 0.68, 1.0 - abs(n.z)) * smoothstep(0.25, 0.35, l);
	c += base * rim * 0.55;
	ALBEDO = mix(c * gain, flash.rgb, flash.a);
	ALPHA = alpha;
}

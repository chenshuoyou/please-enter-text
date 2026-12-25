shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 贴在地上的影子：离脚越远越宽、边缘越糊（真影子就是这样）。贴图 A=剪影 R=发亮的眼睛
uniform sampler2D tex_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_disable;
uniform float mix_k = 0.0;
uniform vec3 col : source_color = vec3(0.29, 0.26, 0.56);
uniform vec3 eye : source_color = vec3(1.0, 0.72, 0.45);
uniform float alpha = 0.90;
uniform float flare = 0.0;   // 头那头比脚那头宽多少
uniform float soft = 2.2;    // 最远处糊几级
uniform float wob = 0.012;
uniform float glow = 1.0;
void vertex() { VERTEX.x *= mix(1.0, 1.0 + flare, 1.0 - UV.y); }
void fragment() {
	vec2 uv = UV;
	float far = 1.0 - uv.y;
	uv.x += sin(uv.y * 17.0 + TIME * 5.0) * wob * far;
	float lod = 1.0 + soft * far;
	vec4 a = textureLod(tex_a, uv, lod);
	vec4 b = textureLod(tex_b, uv, lod);
	vec4 t = mix(a, b, mix_k);
	float e = smoothstep(0.25, 0.7, mix(textureLod(tex_a, uv, 1.0).r, textureLod(tex_b, uv, 1.0).r, mix_k)) * glow;
	ALBEDO = mix(mix(col, col * 0.72, far), eye * 1.25, e);
	ALPHA = clamp(t.a * alpha * mix(1.0, 0.86, far) + e * t.a, 0.0, 1.0);
}

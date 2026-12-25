shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
varying float tw;
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 o = vec3(sin(TIME * 0.13 + id), sin(TIME * 0.10 + id * 1.7) + 0.0, cos(TIME * 0.09 + id * 2.3)) * 0.5;
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + o, 1.0);
	float s = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.xy * s, 0.0, 0.0));
	tw = 0.45 + 0.55 * sin(TIME * (0.6 + fract(id * 0.37)) + id * 3.1);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.97, 0.90);
	ALPHA = pow(max(1.0 - d, 0.0), 1.8) * 0.55 * max(tw, 0.0);
}

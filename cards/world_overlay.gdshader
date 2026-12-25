shader_type canvas_item;

// 世界牌：时间放慢时全屏褪色，四周压一圈暗青，中间扩散一道钟面波纹
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float ripple : hint_range(0.0, 2.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.25, 0.88, 0.82, 1.0);

void fragment() {
	vec2 c = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(c);
	float wave = smoothstep(0.06, 0.0, abs(r - ripple)) * amount;
	vec2 uv = SCREEN_UV - normalize(c + vec2(0.0001)) * wave * 0.02;
	vec3 col = texture(screen_tex, uv).rgb;
	float g = dot(col, vec3(0.3, 0.59, 0.11));
	vec3 cold = mix(vec3(g), vec3(g) * tint.rgb * 1.25, 0.45);
	col = mix(col, cold, amount * 0.72);
	col *= 1.0 - smoothstep(0.45, 0.95, r) * 0.45 * amount;
	col += tint.rgb * wave * 0.5;
	COLOR = vec4(col, 1.0);
}

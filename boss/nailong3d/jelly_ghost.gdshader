shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always;
// 冲过去留下的影子：一个纯色剪影，网点淡掉
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float alpha = 0.6;
#include "res://boss/nailong3d/jelly_move.gdshaderinc"
float bayer(vec2 p) { ivec2 i = ivec2(mod(p, 4.0)); int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0; }
void vertex() { jelly(VERTEX, NORMAL); }
void fragment() {
	if (bayer(floor(FRAGCOORD.xy / 2.0)) > alpha) discard;
	ALBEDO = mix(col.rgb * 0.7, col.rgb, step(0.2, NORMAL.y));
	ALPHA = 1.0;
}

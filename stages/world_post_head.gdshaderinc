// 画风滤镜共用的前半：取深度、世界坐标、描边。到「outc = c」为止，后面接各画风自己的分支
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#if CURRENT_RENDERER == RENDERER_MOBILE
// 手机渲染器没有法线缓冲，从深度现算（vpos 是某个像素在镜头前的位置）
vec3 vpos(vec2 uv, mat4 ip) {
	vec4 q = ip * vec4(uv * 2.0 - 1.0, max(texture(depth_tex, uv).r, 0.000001), 1.0);
	return q.xyz / q.w;
}
#else
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;
#endif
uniform int style = 0; // 0 现实 1 波普 2 水墨 3 格子 4 星夜 5 黑板 6 蜡笔 7 莲池 8 浮世 9 黑白点阵
uniform vec3 bg : source_color = vec3(0.9);
uniform vec2 reveal_center = vec2(0.0);
uniform float reveal = 999.0; // 从这一点往外多少米已经画好了，外面是白画布
uniform vec4 arena = vec4(0.0, 0.0, 18.0, 13.0); // 中心 xz + 半宽半深
uniform vec2 hero = vec2(0.0); // 主角位置 xz
uniform float arena_k = 0.0; // Boss 战时把擂台外压暗
uniform vec2 map_half = vec2(48.0, 39.0);
// 手绘地面：0 广场 1 院子 2 马路 3 点缀。马路、院子原色都是同一种灰，好从亮度里取出影子
uniform bool painted = false;
uniform vec2 plaza = vec2(18.0, 13.0);
uniform vec4 rooms[16]; // 每栋楼的地面范围 x0 z0 x1 z1
uniform int room_n = 0;
uniform float road_w = 7.0;
uniform sampler2D gt0 : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gt1 : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gt2 : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gt3 : repeat_enable, filter_linear_mipmap_anisotropic;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float hash(vec2 p) {
	// 整数哈希：小数哈希在格子交界处会算出两个值，留下硬边
	uvec2 q = uvec2(ivec2(round(p))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.03 + 7.1) * 0.29 + noise(p * 4.1 + 3.7) * 0.16;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 saturate_col(vec3 c, float k) {
	return max(mix(vec3(luma(c)), c, k), vec3(0.0));
}

vec3 g2l(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

// 和 WorldDefs.cell_color 必须一致
int cell_color(ivec2 c) {
	int h = abs((c.x * 73856093) ^ (c.y * 19349663)) % 100;
	return h < 13 ? 1 : (h < 26 ? 2 : (h < 39 ? 3 : 0));
}

vec3 cell_rgb(int k) {
	if (k == 1) return vec3(0.76, 0.20, 0.15);
	if (k == 2) return vec3(0.91, 0.73, 0.24);
	if (k == 3) return vec3(0.16, 0.30, 0.52);
	return vec3(0.93, 0.91, 0.85);
}

// 同一张贴图错位叠两次，看不出一格一格的重复
vec3 tile2(sampler2D t, vec2 p, float size, float k) {
	vec2 a = p / size;
	vec2 b = mat2(vec2(0.0, 1.0), vec2(-1.0, 0.0)) * p / size + vec2(0.37, 0.61);
	return mix(texture(t, a).rgb, texture(t, b).rgb, k);
}

// 到马路环的有符号距离：负的在马路里
float road_sd(vec2 p) {
	vec2 q = abs(p) - plaza;
	float inn = max(q.x, q.y);
	return max(-inn, inn - road_w);
}

float bayer(ivec2 c) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[(c.y & 3) * 4 + (c.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float px = VIEWPORT_SIZE.y / 1080.0;
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	float d0 = texture(depth_tex, uv).r;
	bool sky = d0 <= 0.0000001;
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d0, 1.0);
	v.xyz /= v.w;
	float lin = -v.z;
	vec3 wp = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
#if CURRENT_RENDERER == RENDERER_MOBILE
	vec3 nl = vpos(uv - vec2(texel.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 nr = vpos(uv + vec2(texel.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 nu = vpos(uv - vec2(0.0, texel.y), INV_PROJECTION_MATRIX);
	vec3 nd = vpos(uv + vec2(0.0, texel.y), INV_PROJECTION_MATRIX);
	vec3 ndx = abs(nr.z - v.z) < abs(v.z - nl.z) ? nr - v.xyz : v.xyz - nl; // 取离得近的那边，物体边上才不会算歪
	vec3 ndy = abs(nd.z - v.z) < abs(v.z - nu.z) ? nd - v.xyz : v.xyz - nu;
	vec3 vnorm = normalize(cross(ndx, ndy) + vec3(0.0, 0.0, 0.0000001));
	if (dot(vnorm, v.xyz) > 0.0) vnorm = -vnorm;
#else
	vec3 vnorm = texture(normal_tex, uv).xyz * 2.0 - 1.0;
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vnorm, 0.0)).xyz);
	if (sky) {
		// 地图外面：沿着视线和地面求交，纸纹才跟着地面走
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 far_p = (INV_VIEW_MATRIX * vec4(normalize(v.xyz), 0.0)).xyz;
		wp = cam + far_p * (cam.y / max(-far_p.y, 0.05));
		n = vec3(0.0, 1.0, 0.0);
		lin = 200.0;
	}
	// 图案贴在物体表面，不会随镜头滑动
	vec2 p2 = abs(n.y) > 0.6 ? wp.xz : (abs(n.x) > abs(n.z) ? wp.zy : wp.xy);
	bool flat_ground = n.y > 0.8 && wp.y < 0.12;
	if (painted && flat_ground) {
		// 屋里是地板，不能长出外面的草
		for (int i = 0; i < room_n; i++) {
			if (wp.x > rooms[i].x && wp.z > rooms[i].y && wp.x < rooms[i].z && wp.z < rooms[i].w) flat_ground = false;
		}
	}

	// --- 描边 ---
	float w = 1.6;
	if (style == 1 || style == 3) w = 2.6;
	if (style == 5) w = 1.5;
	if (style == 8) w = 2.2;
	if (style == 9) w = 1.3;
	if (style == 6 || style == 2) w = 2.0;
	vec2 euv = uv;
	if (style == 6 || style == 2 || style == 5) {
		euv += (vec2(noise(p2 * 2.6), noise(p2 * 2.6 + 31.0)) - 0.5) * texel * px * (style == 6 ? 7.0 : 4.0);
	}
	float e_d = 0.0;
	float e_n = 0.0;
#if CURRENT_RENDERER == RENDERER_MOBILE
	vec3 pc = vpos(euv, INV_PROJECTION_MATRIX);
	vec3 pq[4];
#else
	vec3 n0 = texture(normal_tex, euv).xyz;
#endif
	float dc = texture(depth_tex, euv).r;
	vec2 offs[4] = {vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0)};
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = euv + offs[i] * texel * px * w;
		sum += texture(depth_tex, o).r;
#if CURRENT_RENDERER == RENDERER_MOBILE
		pq[i] = vpos(o, INV_PROJECTION_MATRIX);
#else
		e_n = max(e_n, distance(n0, texture(normal_tex, o).xyz));
#endif
	}
#if CURRENT_RENDERER == RENDERER_MOBILE
	// 左中右三点折了多少、上中下三点折了多少，就是棱
	e_n = 0.62 * max(distance(normalize(pq[0] - pc), normalize(pc - pq[1])), distance(normalize(pq[2] - pc), normalize(pc - pq[3])));
#endif
	e_d = abs(sum - 4.0 * dc) / max(dc, 0.00001);
	float edge = max(smoothstep(0.045, 0.11, e_d), smoothstep(0.35, 0.75, e_n) * 0.85);

	vec3 src = texture(screen_tex, uv).rgb;
	vec3 c = pow(clamp(src, 0.0, 4.0), vec3(1.0 / 2.2)); // 在显示空间里调色
	float L = luma(c);
	vec3 paper = vec3(0.96, 0.94, 0.89);
	vec3 outc = c;


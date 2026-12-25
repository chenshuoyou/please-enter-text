shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

// 卡通烟火团（爆炸火球、黑烟、灰尘共用）：
// 球体顶点揉成不规则团块，颜色硬分层（像漫画上色），消失时被噪声啃碎，而不是整团变透明。
// 粒子颜色的 alpha = 还剩多少没被啃掉。
uniform bool is_fire = false;
uniform float glow = 0.0; // 黑烟刚冒出来时底部映的火光
uniform vec4 core_col : source_color = vec4(1.0, 0.93, 0.62, 1.0);
uniform vec4 mid_col : source_color = vec4(1.0, 0.50, 0.10, 1.0);
uniform vec4 rim_col : source_color = vec4(0.80, 0.13, 0.06, 1.0);

varying vec3 obj;
varying float age;
varying vec3 wnormal;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 n = normalize(VERTEX);
	obj = n * 1.7 + vec3(float(INSTANCE_ID) * 3.17, float(INSTANCE_ID) * 1.31, 0.0) + 20.0;
	VERTEX *= 0.66 + 0.42 * noise3(obj * 1.15) + 0.28 * noise3(obj * 2.6);
	age = INSTANCE_CUSTOM.y;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float n = noise3(obj * 1.9) * 0.62 + noise3(obj * 4.3) * 0.38;
	if (n > COLOR.a * 1.12) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = smoothstep(0.0, 0.10, COLOR.a * 1.12 - n); // 被啃开的边缘
	if (is_fire) {
		float heat = facing + (n - 0.5) * 0.55 - age * 0.75;
		vec3 c = rim_col.rgb * 1.25;
		c = mix(c, mid_col.rgb * 1.75, step(0.34, heat));
		c = mix(c, core_col.rgb * 2.6, step(0.68, heat));
		ALBEDO = mix(rim_col.rgb * 0.9, c, step(0.5, edge));
	} else {
		float lit = dot(normalize(wnormal), normalize(vec3(-0.35, 0.80, 0.48))) + (n - 0.5) * 0.5;
		float tone = 0.62;
		tone = mix(tone, 0.92, step(-0.05, lit));
		tone = mix(tone, 1.22, step(0.52, lit));
		vec3 c = pow(COLOR.rgb, vec3(2.2)) * tone; // 粒子颜色是 sRGB，先转成线性
		float under = (1.0 - step(-0.05, lit)) + 0.5 * (1.0 - step(0.52, lit));
		c = mix(c, vec3(1.7, 0.55, 0.10), clamp(glow * under * (1.0 - age * 4.5), 0.0, 1.0));
		ALBEDO = c;
	}
}

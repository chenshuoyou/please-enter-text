// 漫画实体的活动：翅膀扇、尾巴甩、手指张合、下巴开合。主体和墨线共用，保证线不离体
uniform float flap = 0.0;                    // 翅膀幅度
uniform float flap_t = 0.0;                  // 扇到哪了（弧度）
uniform float wave = 0.0;                    // 尾巴、布条、鬃毛甩多大
uniform float wave_from = 0.2;               // 从身体哪一段开始甩
uniform float curl = 0.0;                    // 手指：正数往下抓，负数往后张
uniform float jaw = 0.0;                     // 下巴合上多少（弧度），原画是张开的
uniform vec3 jaw_at = vec3(0.0, 0.0, 0.0);   // 下巴的轴心
uniform vec2 jaw_low = vec2(0.0, -9.0);      // 脖子线：低于它的是脖子，不跟着张嘴
uniform vec2 jaw_line = vec2(0.0, 0.0);      // 嘴缝：y = 轴心 y + (z - 轴心 z) * x + y，低于它的算下巴

vec3 move_it(vec3 v, float t) {
	float a = abs(v.x);
	// 翅尖比翅根慢半拍，才像羽毛不像门板
	v.y += flap * (sin(flap_t - a * 1.9) * pow(a, 1.35) + 0.18 * sin(flap_t) * -1.0);
	v.x -= sign(v.x) * flap * 0.16 * a * a * (0.5 + 0.5 * sin(flap_t - a * 1.9 + 1.2));
	float b = max(v.z - wave_from, 0.0);
	v.x += wave * b * sin(v.z * 5.5 - t * 13.0 + seed);
	v.y += wave * 0.7 * b * sin(v.z * 4.3 - t * 10.0 + seed * 1.7 + v.x * 2.0);
	float c = max(-v.z - 0.10, 0.0);
	v.y -= curl * c * c * 1.6;
	v.z += abs(curl) * c * c * 0.35;
	if (jaw > 0.001 && v.z < jaw_at.z) {
		float edge = jaw_at.y + (v.z - jaw_at.z) * jaw_line.x + jaw_line.y;
		float w = smoothstep(0.02, -0.04, v.y - edge) * smoothstep(0.0, -0.10, v.z - jaw_at.z);
		w *= smoothstep(-0.03, 0.05, v.y - (jaw_at.y + (v.z - jaw_at.z) * jaw_low.x + jaw_low.y));
		float r = jaw * w;
		vec2 q = v.yz - jaw_at.yz;
		v.yz = jaw_at.yz + vec2(q.x * cos(r) - q.y * sin(r), q.x * sin(r) + q.y * cos(r));
	}
	return v;
}

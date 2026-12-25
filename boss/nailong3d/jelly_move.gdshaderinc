// 奶龙的果冻身子：整块模型靠顶点变形动起来。主体、墨线、残影共用
uniform vec3 org = vec3(0.0);    // 模型脚底中心
uniform float tall = 2.0;
uniform float wide = 0.9;
uniform float lean_fwd = 0.0;    // 往前弯
uniform float twist = 0.0;
uniform float arm_l = 0.0;
uniform float arm_r = 0.0;
uniform float arm_free = 1.0;    // 0 = 没有能抬的胳膊
uniform float squash = 0.0;      // 压扁（负数是拉长），体积不变
uniform float puff = 0.0;        // 肚子鼓起来
uniform vec2 wob = vec2(0.0);    // 上半身慢半拍甩过去
uniform vec2 wob2 = vec2(0.0);   // 肚子自己晃
uniform float wave_a = 0.0;      // 扭成 S 形
uniform float wave_p = 0.0;
uniform float leg_a = 0.0;       // 倒爬时手脚交替
uniform float leg_p = 0.0;
uniform float rip = 0.0;         // 挨打后皮肤上的一圈圈波
uniform float rip_t = 0.0;
uniform float inflate = 0.0;

vec2 jt(vec2 q, float a) { return vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)); }
void jelly(inout vec3 v, inout vec3 n) {
	v -= org;
	float h = clamp(v.y / tall, 0.0, 1.0);
	v += n * inflate * tall;
	float g = exp(-pow((h - 0.40) / 0.26, 2.0));
	v.xz *= 1.0 + puff * g;
	v += n * rip * 0.030 * tall * sin(h * 17.0 - rip_t * 24.0) * exp(-rip_t * 3.0);
	float w = smoothstep(0.52, 0.74, abs(v.x) / wide) * smoothstep(0.12, 0.26, h) * (1.0 - smoothstep(0.68, 0.82, h)) * arm_free;
	float a = (v.x > 0.0 ? arm_l : arm_r) * w;
	vec2 q = jt(vec2(v.y - 0.62 * tall, v.z), a);
	v.y = q.x + 0.62 * tall;
	v.z = q.y;
	n.yz = jt(n.yz, a);
	float low = 1.0 - smoothstep(0.0, 0.55, h);
	float lg = sin(leg_p + sign(v.x) * 1.5708 + sign(v.z) * 0.9);
	v.x += leg_a * low * lg * 0.16 * tall;
	v.y += leg_a * low * max(cos(leg_p + sign(v.x) * 1.5708 + sign(v.z) * 0.9), 0.0) * 0.12 * tall;
	float up = smoothstep(0.06, 1.0, h);
	float tw = twist * up;
	v.xz = jt(v.xz, -tw);
	n.xz = jt(n.xz, -tw);
	float le = lean_fwd * up;
	vec2 p = jt(vec2(v.y - 0.12 * tall, v.z), le);
	v.y = p.x + 0.12 * tall;
	v.z = p.y;
	n.yz = jt(n.yz, le);
	v.x += wave_a * tall * sin(h * 5.4 + wave_p) * smoothstep(0.0, 0.25, h);
	v.xz += (wob * pow(h, 1.5) + wob2 * g * 0.8) * tall;
	float s = clamp(squash, -0.6, 0.94);
	v.y *= 1.0 - s;
	v.xz *= min(inversesqrt(1.0 - s), 1.75);
}

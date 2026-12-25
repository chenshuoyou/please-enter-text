// 一整块模型的动作：弯腰、拧身、抬手、压扁。主体和墨线共用
uniform float tall = 2.0;
uniform float wide = 0.9;
uniform float lean_fwd = 0.0;
uniform float twist = 0.0;
uniform float arm_l = 0.0;
uniform float arm_r = 0.0;
uniform float squash = 0.0;
uniform float shoulder = 0.62;   // 肩膀在身高的几成
uniform float arm_from = 0.52;   // 从半宽的几成往外算胳膊
uniform float arm_free = 1.0;    // 0 = 没有能抬的胳膊

vec2 turn2(vec2 q, float a) { return vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)); }
void doll(inout vec3 v, inout vec3 n) {
	float h = v.y / tall;
	// 胳膊绕肩膀往前抬：离身子越远、越靠下的手掌跟得越多
	float side = sign(v.x);
	float w = smoothstep(arm_from, arm_from + 0.22, abs(v.x) / wide) * smoothstep(0.12, 0.26, h) * (1.0 - smoothstep(shoulder + 0.06, shoulder + 0.20, h)) * arm_free;
	float a = (v.x > 0.0 ? arm_l : arm_r) * w;
	vec2 q = turn2(vec2(v.y - shoulder * tall, v.z), a);
	v.y = q.x + shoulder * tall;
	v.z = q.y;
	n.yz = turn2(n.yz, a);
	// 脚不动，越往上弯得越多
	float up = smoothstep(0.10, 1.0, h);
	float tw = twist * up;
	v.xz = turn2(v.xz, -tw);
	n.xz = turn2(n.xz, -tw);
	float le = lean_fwd * up;
	vec2 p = turn2(vec2(v.y - 0.16 * tall, v.z), le);
	v.y = mix(v.y, p.x + 0.16 * tall, step(0.0, h));
	v.z = p.y;
	n.yz = turn2(n.yz, le);
	v.y *= 1.0 - squash;
	v.xz *= 1.0 + squash * 0.55;
}

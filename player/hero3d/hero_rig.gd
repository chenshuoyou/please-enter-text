class_name HeroRig
extends Node3D
## 三渲二主角：骨骼用代码摆姿势；动作之间按时间平滑过渡，头发、围巾、衣摆是弹簧跟随
## step_fps 大于 0 时按这个帧率降帧，0 = 每帧都摆
var _cur: Dictionary = {} # 骨头 -> 当前角度和角速度，用弹簧追目标：手和头会晚半拍、会甩过头一点
var _vel: Dictionary = {}
var _hip: Vector3 = Vector3.ZERO
var _hip_v: Vector3 = Vector3.ZERO
var _step: float = 0.0
## 游戏里每帧喂进来：往前走多快（倒退为负，米/秒）、刹车有多狠 0..1、人物放大几倍
var speed: float = 0.0
var brake: float = 0.0
var size_k: float = 2.17
var twist: float = 0.0 # 腿朝着跑的方向、上身侧向镜头：两者差多少（弧度）
var _tw: float = 0.0
var away: float = 0.0 # 背对镜头跑的程度：武器扛到肩上、头往镜头这边偏一点、身子晃得更开
var _aw: float = 0.0
var gait: float = 0.0 # 走到第几圈（左右各一步算一圈），小数 0 = 左脚落地
var _go: float = 0.0
var _brk: float = 0.0
var carry: float = 0.0 # 武器有多大比重听 carry_dir 的（拖在身后 / 扛在肩上），其余听手
var carry_dir: Vector3 = Vector3(-0.4, 0.2, -0.9)
## 每块骨头：[跟手快慢, 阻尼]
const FOLLOW: Dictionary = {"hips": [40.0, 0.85], "chest": [26.0, 0.62], "head": [17.0, 0.50], "arm1L": [28.0, 0.62], "arm2L": [22.0, 0.52], "handL": [18.0, 0.45], "arm1R": [22.0, 0.60], "arm2R": [20.0, 0.55], "handR": [18.0, 0.50],
	"leg1L": [62.0, 0.95], "leg1R": [62.0, 0.95], "leg2L": [58.0, 0.90], "leg2R": [58.0, 0.90], "footL": [48.0, 0.80], "footR": [48.0, 0.80]}
var sk: Skeleton3D
var mesh: MeshInstance3D
var body: ShaderMaterial
var face: ShaderMaterial
var line: ShaderMaterial
var halo: ShaderMaterial
var weapon: Node3D
var _rg: Array[Basis] = []
var _rl: Array[Basis] = []
var _rp: Array[Vector3] = []
var _want: Dictionary = {}
var _spring: Dictionary = {}
var anim: String = "idle"
var t: float = 0.0
var step_fps: float = 12.0
var _acc: float = 0.0
var look_up: float = 0.0
var in_game: bool = false
var weapon_axis: Vector3 = Vector3(0, 0.35, 0.94) # 站立姿势下武器指向（手坐标）
var run_rate: float = 1.75
var run_phase: float = 0.0
var swing_p: float = -1.0 # 外部给挥击进度 0..1；负数时用自己的时间
var wind: Vector3 = Vector3.ZERO # 角色自身坐标下的迎风方向（跑动时 = 身后）

static func load_glb(path: String) -> Node3D:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	d.append_from_file(path, s)
	return d.generate_scene(s) as Node3D

func setup(root: Node3D, toon: Shader, ln: Shader, face_tex: Texture2D) -> void:
	add_child(root)
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	mesh = root.find_children("*", "MeshInstance3D", true, false)[0]
	body = ShaderMaterial.new(); body.shader = toon
	face = ShaderMaterial.new(); face.shader = toon
	face.set_shader_parameter("is_face", true); face.set_shader_parameter("face_tex", face_tex)
	line = ShaderMaterial.new(); line.shader = ln
	halo = ShaderMaterial.new(); halo.shader = ln
	halo.set_shader_parameter("px", 5.0); halo.set_shader_parameter("line_col", Color("#f3e6c8")); halo.set_shader_parameter("push", 0.45); halo.set_shader_parameter("use_width", 0.0)
	body.next_pass = line; face.next_pass = line; line.next_pass = halo
	for i: int in range(mesh.mesh.get_surface_count()):
		mesh.set_surface_override_material(i, face if mesh.mesh.surface_get_material(i).resource_name == "face" else body)
	for i: int in range(sk.get_bone_count()):
		_rg.append(sk.get_bone_global_rest(i).basis.orthonormalized()); _rl.append(sk.get_bone_rest(i).basis.orthonormalized()); _rp.append(sk.get_bone_rest(i).origin)
	for b: String in ["hairB1","hairB2","hairL","hairR","scT1","scT2","scT3","scT4","scF","coatB","coatL","coatR"]:
		_spring[b] = [Vector2.ZERO, Vector2.ZERO]
	_pose()

func rot(b: String, x: float, y: float = 0.0, z: float = 0.0) -> void:
	_want[b] = Vector3(x, y, z)

func _apply() -> void:
	for i: int in range(sk.get_bone_count()):
		var n: String = sk.get_bone_name(i)
		var goal: Vector3 = _want.get(n, Vector3.ZERO)
		if step_fps > 0.0 or not _cur.has(n):
			_cur[n] = goal; _vel[n] = Vector3.ZERO
		elif _spring.has(n): # 头发围巾自己已经是弹簧了
			_cur[n] = goal
		else:
			var q: Array = FOLLOW.get(n, [30.0, 0.8])
			var om: float = q[0]; var z: float = q[1]
			if anim == "swing": om = 75.0; z = 0.92
			elif anim in ["dash", "hurt"]: om = maxf(om, 40.0)
			elif _go < 0.3: om = minf(om, 24.0)
			var r: Array = BossRig.spring(_cur[n], _vel[n], goal, om, z, maxf(_step, 0.0001))
			_cur[n] = r[0]; _vel[n] = r[1]
		sk.set_bone_pose_rotation(i, (_rl[i] * (_rg[i].inverse() * Basis.from_euler(_cur[n]) * _rg[i])).get_rotation_quaternion())
		if n == "hips":
			sk.set_bone_pose_position(i, _rp[i] + _hip)

func hips(off: Vector3) -> void:
	if step_fps > 0.0 or _step <= 0.0:
		_hip = off; return
	var r: Array = BossRig.spring(_hip, _hip_v, off, 46.0, 0.72, _step)
	_hip = r[0]; _hip_v = r[1]

func play(a: String) -> void:
	if a != anim:
		anim = a; t = 0.0; _acc = 1.0

func tick(dt: float) -> void:
	t += dt; _acc += dt; run_phase += dt * run_rate
	_step = dt
	if not in_game: speed = 6.0 if anim == "run" else 0.0
	_go = move_toward(_go, clampf(absf(speed) / 3.5, 0.0, 1.0), dt * 7.0)
	_brk = move_toward(_brk, brake, dt * (14.0 if brake > _brk else 4.5))
	_tw = lerpf(_tw, twist, 1.0 - exp(-12.0 * dt))
	_aw = lerpf(_aw, away, 1.0 - exp(-9.0 * dt))
	# 脚踩在地上那段往后蹬的距离，正好等于身子往前走的距离，脚才不打滑
	if absf(speed) > 0.2:
		gait += dt * signf(speed) * clampf(absf(speed) * _duty() / (2.0 * 0.232 * size_k * sin(_amp())), 0.9, 3.0)
	else:
		gait = lerpf(gait, snappedf(gait, 0.5) + 0.12, 1.0 - exp(-10.0 * dt))
	_springs(dt)
	if step_fps <= 0.0:
		_pose()
	elif _acc >= 1.0 / step_fps:
		_acc = fmod(_acc, 1.0 / step_fps)
		_pose()

func _springs(dt: float) -> void:
	# x：前后摆（正=往身后飘），y：左右摆
	var target := Vector2(-wind.z - clampf(_hip_v.y * 1.1, -0.5, 0.5), wind.x + 0.75 * cos((gait - 0.08) * TAU) * _go) # 身子往下落，头发衣摆就往上飘；一步一步左右甩
	for b: String in _spring:
		var s: Array = _spring[b]
		var k: float = 60.0 if b.begins_with("sc") else 90.0
		var ph: float = float(b.hash() % 100) * 0.06
		var goal: Vector2 = target + Vector2(sin(t * 5.0 + ph), cos(t * 3.7 + ph)) * (0.05 + 0.10 * target.length())
		s[1] += ((goal - s[0]) * k - s[1] * 9.0) * dt; s[0] += s[1] * dt

func set_param(k: String, v: Variant) -> void:
	for m: ShaderMaterial in [body, face, line, halo]: m.set_shader_parameter(k, v)

func _soft() -> void:
	var g := func(b: String) -> Vector2: return _spring[b][0]
	for b: String in ["hairL", "hairR"]:
		var v: Vector2 = g.call(b); rot(b, v.x * 0.55, 0.0, v.y * 0.4 + (0.10 if b == "hairL" else -0.10) * v.x)
	var h1: Vector2 = g.call("hairB1"); var h2: Vector2 = g.call("hairB2")
	rot("hairB1", h1.x * 0.45, 0.0, h1.y * 0.34); rot("hairB2", h2.x * 0.60, 0.0, h2.y * 0.50)
	for i: int in range(1, 5):
		var v: Vector2 = g.call("scT%d" % i)
		rot("scT%d" % i, -0.30 + v.x * 0.24 + sin(t * 7.0 - i * 1.1) * 0.10 * (0.4 + absf(v.x)), sin(t * 6.0 - i) * 0.10, v.y * 0.3)
	var f: Vector2 = g.call("scF"); rot("scF", clampf(f.x * 0.30, -0.1, 0.2), 0.0, f.y * 0.4)
	var cb: Vector2 = g.call("coatB")
	var ll: float = (_cur.get("leg1L", Vector3.ZERO) as Vector3).x; var lr: float = (_cur.get("leg1R", Vector3.ZERO) as Vector3).x
	rot("coatB", cb.x * 0.45 + 0.35 * maxf(0.0, maxf(ll, lr)), 0.0, cb.y * 0.3) # 后腿往后踢，后摆跟着被顶起来
	rot("coatL", cb.x * 0.25 + 0.30 * ll, 0.0, 0.06 + absf(cb.x) * 0.10); rot("coatR", cb.x * 0.25 + 0.30 * lr, 0.0, -0.06 - absf(cb.x) * 0.10)

func _duty() -> float: # 一圈里一只脚踩在地上的比例：走得慢多踩一会儿，跑起来两脚都离地
	return lerpf(0.52, 0.30, clampf(absf(speed) / 6.0, 0.0, 1.0))

func _amp() -> float: # 大腿摆多开
	return lerpf(0.55, 1.0, clampf(absf(speed) / 6.5, 0.0, 1.0))

## 一条腿：u 是这条腿走到第几圈，0 = 脚落地。返回 [大腿, 膝盖, 脚]
func _leg(u: float) -> Vector3:
	u = fposmod(u, 1.0)
	var d: float = _duty(); var am: float = _amp(); var run: float = clampf(absf(speed) / 6.0, 0.0, 1.0)
	if u < d: # 踩地：先屈膝把力吃住，再蹬直
		var k: float = u / d
		var a: float = asin(lerpf(-1.0, 1.0, k) * sin(am))
		return Vector3(a - 0.18 * sin(k * PI), 0.12 + 0.42 * sin(pow(k, 0.7) * PI) * run, -a * 0.8 - 0.1 + 0.55 * smoothstep(0.6, 1.0, k))
	var s: float = (u - d) / (1.0 - d) # 离地：脚跟先往后上方踢，再提膝往前送，落地前伸开
	var th: float = lerpf(am, -am, smoothstep(0.12, 0.88, s)) - 0.42 * run * pow(sin(clampf((s - 0.25) / 0.75, 0.0, 1.0) * PI), 1.5)
	return Vector3(th, 0.14 + lerpf(0.9, 1.50, run) * pow(sin(pow(s, 0.8) * PI), 1.3), lerpf(0.55, -0.25, smoothstep(0.2, 1.0, s)))

func _put_leg(s: String, v: Vector3, w: float, out: float) -> void:
	for q: Array in [["leg1" + s, Vector3(v.x, 0, 0)], ["leg2" + s, Vector3(v.y, 0, 0)], ["foot" + s, Vector3(v.z, 0, 0)]]:
		_want[q[0]] = (_want.get(q[0], Vector3(0, 0, out) if q[0].begins_with("leg1") else Vector3.ZERO) as Vector3).lerp(q[1], w)

func _mix(b: String, x: float, y: float, z: float, w: float) -> void:
	_want[b] = (_want.get(b, Vector3.ZERO) as Vector3).lerp(Vector3(x, y, z), w)

## 站着、走、跑是同一套动作，按速度慢慢过渡；急停再叠一个刹车
func _loco() -> void:
	# 站着：重心在两脚之间换来换去，喘气，隔一会儿左右看看；武器扛在肩上
	var b: float = sin(t * 2.6)
	var sw: float = sin(t * 0.95); sw = signf(sw) * pow(absf(sw), 0.6)
	var peek: float = smoothstep(0.0, 0.10, fmod(t, 5.2) / 5.2 - 0.42) * (1.0 - smoothstep(0.0, 0.08, fmod(t, 5.2) / 5.2 - 0.70)) * (1.0 if fmod(t, 10.4) < 5.2 else -1.0)
	var off := Vector3(0.020 * sw, -0.006 + 0.004 * b, 0.0)
	rot("hips", 0.0, 0.08 * sw, 0.11 * sw); rot("chest", 0.03 + 0.035 * b, 0.10 - 0.12 * sw, -0.14 * sw); rot("head", 0.02 - 0.03 * b, -0.10 + 0.45 * peek, 0.05 * sw)
	rot("arm1L", 0.10 + 0.03 * b, 0.0, 0.20 + 0.03 * b); rot("arm2L", -0.30 - 0.04 * b)
	rot("arm1R", -0.35 + 0.03 * b, 0.0, -0.42); rot("arm2R", -1.75 + 0.05 * b); rot("handR", 0.0)
	rot("leg1L", -0.06 - 0.05 * maxf(-sw, 0.0), 0.0, 0.07 - 0.07 * sw); rot("leg1R", 0.04 - 0.05 * maxf(sw, 0.0), 0.0, -0.07 - 0.07 * sw)
	rot("leg2L", 0.05 + 0.16 * maxf(-sw, 0.0)); rot("leg2R", 0.05 + 0.16 * maxf(sw, 0.0))
	carry = 1.0; carry_dir = Vector3(-0.30, 0.66 + 0.02 * b, -0.72).lerp(Vector3(-0.30, 0.62, -0.74).lerp(Vector3(-0.62, 0.72, -0.34), _aw), _go)
	if _go > 0.001:
		var run: float = clampf(absf(speed) / 6.0, 0.0, 1.0)
		var u: float = fposmod(gait, 1.0)
		var s: float = cos((u + 0.03) * TAU) # 左腿在前 = 1
		var d2: float = 2.0 * _duty()
		var v: float = fposmod(u * 2.0, 1.0)
		var y: float
		if v < d2 or d2 >= 1.0:
			y = -0.040 * sin(pow(minf(v / minf(d2, 1.0), 1.0), 0.75) * PI) - 0.012
		else:
			var f: float = (v - d2) / (1.0 - d2)
			y = 0.060 * run * 4.0 * f * (1.0 - f) - 0.012
		var press: float = sin(clampf(v / minf(d2, 1.0), 0.0, 1.0) * PI) # 踩实那一下
		var on: float = 1.0 if u < 0.5 else -1.0 # 哪只脚踩着
		off = off.lerp(Vector3(0.024 * on * press, y, 0.0), _go)
		_mix("hips", 0.10 + 0.14 * run, -0.26 * s + _tw * 0.75, 0.15 * on * press, _go)
		_mix("chest", 0.10 + 0.13 * run + 0.10 * press, 0.46 * s - _tw * 0.75, (-0.22 + 0.14 * _aw) * on * press, _go)
		_mix("head", -0.30 - 0.20 * run - 0.05 * press, -0.22 * s * (1.0 - 0.6 * _aw) - signf(_tw) * 0.28 * _aw, (0.05 - 0.10 * _aw) * on * press, _go)
		_mix("arm1L", 0.22 + 0.86 * s * (0.6 + 0.4 * run), 0.0, 0.42 - 0.12 * s, _go)
		_mix("arm2L", -1.75 + 0.30 * s, 0.0, 0.0, _go); _mix("handL", -0.2 * s, 0.0, 0.0, _go)
		_mix("arm1R", -0.12 - 0.26 * s, 0.0, -0.46, _go); _mix("arm2R", -1.80 + 0.10 * s, 0.0, 0.0, _go); _mix("handR", 0.0, 0.0, 0.0, _go)
		_mix("arm1R", -0.45 - 0.22 * s, 0.0, -0.62, _go * _aw); _mix("arm2R", -1.85, 0.0, 0.0, _go * _aw)
		_put_leg("L", _leg(u), _go, 0.05); _put_leg("R", _leg(u + 0.5), _go, -0.05)
		carry_dir = (carry_dir + Vector3(0.10 * s, 0.07 * press - 0.03, 0.0) * _go).normalized()
	if _brk > 0.01: # 急停：身子后坐、前脚蹬住、手张开，然后弹回来
		off = off.lerp(Vector3(0, -0.045, -0.02), _brk)
		_mix("hips", -0.22, 0.25, 0.0, _brk); _mix("chest", 0.22, 0.10, 0.0, _brk); _mix("head", 0.10, -0.25, 0.0, _brk)
		_put_leg("R", Vector3(-0.85, 0.35, -0.10), _brk, -0.05); _put_leg("L", Vector3(0.10, 0.95, 0.35), _brk, 0.05)
		_mix("arm1L", -0.55, 0.0, 0.95, _brk); _mix("arm2L", -0.7, 0.0, 0.0, _brk); _mix("arm1R", 0.35, 0.0, -0.95, _brk)
	hips(off)

## eases：每一段的快慢，s 两头慢、o 先快后慢、i 先慢后快
func _key(keys: Array, x: float, eases: String = "") -> Array:
	for i: int in range(keys.size() - 1):
		if x <= keys[i + 1][0]:
			var k: float = clampf((x - keys[i][0]) / maxf(keys[i + 1][0] - keys[i][0], 0.0001), 0.0, 1.0)
			match eases[i] if i < eases.length() else "s":
				"s": k = k * k * (3.0 - 2.0 * k)
				"o": k = 1.0 - pow(1.0 - k, 3.0)
				"i": k = k * k
			var r: Array = []
			for j: int in range(1, keys[i].size()): r.append(lerpf(keys[i][j], keys[i + 1][j], k))
			return r
	return keys[-1].slice(1)

func _pose() -> void:
	_want.clear()
	_soft()
	carry = 0.0
	match anim:
		"idle", "run":
			_loco()
		"swing":
			# 时间 0..1：[t, 胸转, 胯转, 右肩x, 右肩y, 右肩z, 右肘, 腕, 前倾, 下沉]
			var k: Array = _key([[0.0, 0.0, 0.0, 0.2, 0.0, -0.3, -0.6, 0.0, 0.0, 0.0], [0.22, -0.95, -0.35, -0.9, -0.9, -1.1, -1.3, 0.6, -0.05, -0.03], [0.34, -1.05, -0.4, -1.0, -1.0, -1.2, -1.2, 0.7, -0.05, -0.035],
				[0.46, 0.35, 0.15, -1.35, 0.1, -0.5, -0.15, -0.2, 0.20, -0.05], [0.60, 1.05, 0.45, -1.35, 1.1, 0.1, -0.35, -0.5, 0.24, -0.05], [0.80, 0.95, 0.4, -1.1, 1.1, 0.1, -0.6, -0.4, 0.18, -0.03], [1.0, 0.0, 0.0, 0.1, 0.0, -0.2, -0.4, 0.0, 0.0, 0.0]], clampf(swing_p if swing_p >= 0.0 else t / 0.42, 0.0, 1.0), "osioss")
			hips(Vector3(0, k[8], 0)); rot("hips", 0.05, k[1]); rot("chest", k[7], k[0]); rot("head", -k[7] * 0.6, -(k[0] + k[1]) * 0.75)
			rot("arm1R", k[2], k[3], k[4]); rot("arm2R", k[5]); rot("handR", k[6])
			rot("arm1L", -0.5, 0.0, 0.7 - k[0] * 0.3); rot("arm2L", -0.9)
			rot("leg1L", -0.50, 0.0, 0.16); rot("leg2L", 0.45); rot("leg1R", 0.38, 0.0, -0.16); rot("leg2R", 0.30)
			if _go > 0.05: # 边跑边打：腿照样迈步
				_put_leg("L", _leg(gait), _go, 0.10); _put_leg("R", _leg(gait + 0.5), _go, -0.10)
		"dash":
			hips(Vector3(0, -0.07, 0)); rot("hips", 0.55, 0.25); rot("chest", 0.35, -0.2); rot("head", -0.75, 0.0)
			rot("leg1L", -1.35); rot("leg2L", 1.5); rot("leg1R", 0.55); rot("leg2R", 0.35); rot("arm1L", 0.95, 0.0, 0.35); rot("arm2L", -0.35); rot("arm1R", 1.05, 0.0, -0.35); rot("arm2R", -0.35)
		"hurt":
			hips(Vector3(0, -0.02, -0.02)); rot("hips", -0.15); rot("chest", -0.28, 0.2); rot("head", -0.15, 0.2, 0.12)
			rot("arm1L", -0.9, 0.0, 0.9); rot("arm2L", -0.7); rot("arm1R", -0.7, 0.0, -0.9); rot("arm2R", -0.7); rot("leg1L", -0.45, 0, 0.1); rot("leg2L", 0.5); rot("leg1R", 0.15, 0, -0.1)
	# 俯视镜头：头统一抬一点，脸才看得见
	_want["head"] = (_want.get("head", Vector3.ZERO) as Vector3) - Vector3(look_up, 0, 0)
	var cell: float = 0.0
	if anim == "hurt": cell = 3.0
	elif anim in ["swing", "dash"]: cell = 2.0
	elif fmod(t, 3.4) > 3.24: cell = 1.0
	face.set_shader_parameter("face_cell", cell)
	_apply()

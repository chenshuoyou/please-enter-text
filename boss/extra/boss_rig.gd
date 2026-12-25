class_name BossRig
extends Node3D
## 立体 Boss：AI 出的带贴图模型 + 骨骼。只认姿势名（待机/爪/砸/狂暴…），动作全用关键帧代码摆，三渲二着色。
## 目前默认关闭，启动参数 --boss3d 才启用。

const TILT: float = 0.42 # 往后仰一点，俯视镜头下脸才露得出来
var sk: Skeleton3D
var mesh: MeshInstance3D
var body: ShaderMaterial
var line: ShaderMaterial
var halo: ShaderMaterial = null
var height: float = 5.0
var pose: String = "idle"
var t: float = 0.0
var yaw: float = 0.0
var walk: float = 0.0
var _rg: Array[Basis] = []
var _rl: Array[Basis] = []
var _rp: Array[Vector3] = []
var _cur: Dictionary = {} # 骨头 -> 当前角度，用弹簧追目标角度
var _vel: Dictionary = {} # 骨头 -> 角速度（弹簧要用；换招时速度接着走，不会断一下）
var _yaw_v: float = 0.0
var _look: float = 0.0
var _twist: float = 0.0 # 转身有多快：布料会落在后面
var _wind: Vector2 = Vector2.ZERO # 往前走多快、往下落多快：布料靠它拖尾
var _gaze: float = 0.0
var _go: float = 0.0 # 站着 0 … 走起来 1，起步停步慢慢过渡
var _last_y: float = 0.0
var _fall: float = 0.0
## 越靠末端跟得越慢、越容易甩过头：身子先动，手和头后到（跟随与重叠）。[跟手倍率, 阻尼]
const FOLLOW: Dictionary = {"hips": [1.2, 0.9], "chest": [1.15, 0.72], "claL": [1.1, 0.75], "claR": [1.1, 0.75], "head": [0.62, 0.58], "arm1L": [1.0, 0.66], "arm1R": [1.0, 0.66], "arm2L": [0.80, 0.58], "arm2R": [0.80, 0.58], "handL": [0.62, 0.48], "handR": [0.62, 0.48]}
## 布料：[弹簧快慢, 阻尼, 迎风拖多少]。第二节更慢，所以会像鞭子一样一节节甩过去
const SOFT: Dictionary = {"tail1": [9.0, 0.55, 0.030], "tail2": [7.5, 0.42, 0.050], "tail3": [6.0, 0.32, 0.070], "capL": [9.0, 0.34, 0.040], "capR": [9.0, 0.34, 0.040], "hat": [10.0, 0.40, 0.020], "coat1L": [11.0, 0.36, 0.028], "coat1R": [11.0, 0.36, 0.028], "coat2L": [8.0, 0.30, 0.040], "coat2R": [8.0, 0.30, 0.040], "coatB1": [10.0, 0.36, 0.060], "coatB2": [7.5, 0.28, 0.085], "cloL": [8.5, 0.32, 0.045], "cloR": [8.5, 0.32, 0.045], "cloB1": [8.5, 0.34, 0.060], "cloB2": [6.5, 0.27, 0.090]}
var _hip: Vector3 = Vector3.ZERO
var _claw_side: float = 1.0
var kind: String = "wave"
var prop: Node3D # 手里的铅笔、闪光灯，位置跟着右手，朝向由动作表给
var _prop_dir: Vector3 = Vector3.UP
var _prop_k: float = 0.0
var prop2: Node3D # 左手的（镰刀）
var _prop2_dir: Vector3 = Vector3.UP
var _spin: float = 0.0 # 动作自己加的转身（圆规旋风、拧着走）
var _nega: float = 0.0
var _shift: Dictionary = {} # 骨头 -> 现在挪开多少（跟着动作表的 move 走）
var _ball_k: float = 0.0
var _ball_at: Vector3 = Vector3.ZERO
var _loose: Array[String] = [] # 不在这具身上的零件（飞出去的球、斗笠）


static func enabled() -> bool:
	return BossTry.solid if BossTry.active else (OS.has_feature("template") or OS.get_cmdline_user_args().has("--boss3d"))


func setup(scene: PackedScene, h: float, lift: float, p_kind: String = "wave") -> void:
	height = h
	kind = p_kind
	var root: Node3D = scene.instantiate() as Node3D
	add_child(root)
	sk = root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	mesh = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	body = ShaderMaterial.new()
	body.shader = load("res://player/hero3d/toon_tex.gdshader") as Shader
	body.set_shader_parameter("tex", (mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	body.set_shader_parameter("lift", lift)
	body.set_shader_parameter("skin_flat", 0.0)
	line = ShaderMaterial.new()
	line.shader = load("res://player/hero3d/line_tex.gdshader") as Shader
	line.set_shader_parameter("use_width", 0.0)
	line.set_shader_parameter("px", 3.0)
	body.next_pass = line
	set_param("bias", 0.9)
	mesh.material_override = body
	if kind in ["negative", "compass"]: # 黑衣服站在黑地上：外面再套一圈浅色，剪影才跳得出来
		halo = ShaderMaterial.new()
		halo.shader = line.shader
		halo.set_shader_parameter("use_width", 0.0)
		halo.set_shader_parameter("px", 5.5)
		halo.set_shader_parameter("push", 0.5)
		halo.set_shader_parameter("line_col", Color("#efe8d2"))
		halo.set_shader_parameter("bias", 0.9)
		line.next_pass = halo
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 4.0
	if kind == "baller":
		_make_ball()
	prop = BossMoves.make_prop(kind, h)
	prop2 = BossMoves.make_prop2(kind)
	for pr: Node3D in [prop, prop2]:
		if pr == null:
			continue
		add_child(pr)
		for q: Node in ([pr] if pr is MeshInstance3D else []) + pr.find_children("*", "MeshInstance3D", true, false):
			((q as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("bias", 0.9)
			((q as MeshInstance3D).material_override.next_pass as ShaderMaterial).set_shader_parameter("bias", 0.9)
	if kind != "wave":
		line.set_shader_parameter("px", 2.4 if kind in ["plaster", "half", "daxia", "baller"] else 2.0)
	for i: int in range(sk.get_bone_count()):
		_rg.append(sk.get_bone_global_rest(i).basis.orthonormalized())
		_rl.append(sk.get_bone_rest(i).basis.orthonormalized())
		_rp.append(sk.get_bone_rest(i).origin)


func set_param(k: String, v: Variant) -> void:
	body.set_shader_parameter(k, v)
	line.set_shader_parameter(k, v)
	if halo != null:
		halo.set_shader_parameter(k, v)


func play(p: String) -> void:
	if p != pose or not p in ["idle", "run", "rage", "hop"]:
		t = 0.0
		if p == "claw":
			_claw_side = -_claw_side
	pose = p


## 时间表：[秒, 数值…]。eases 每段一个字：s 两头慢，o 先快后慢（抬手蓄力），h 匀速慢爬（蓄住那一下别僵死），i 先慢后快（出招）
static func _key(keys: Array, x: float, eases: String = "") -> Array:
	for i: int in range(keys.size() - 1):
		var b: Array = keys[i + 1]
		if x <= float(b[0]):
			var a: Array = keys[i]
			var k: float = clampf((x - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			match eases[i] if i < eases.length() else "s":
				"s":
					k = k * k * (3.0 - 2.0 * k)
				"o":
					k = 1.0 - pow(1.0 - k, 3.0)
				"i":
					k = k * k
			var r: Array = []
			for j: int in range(1, a.size()):
				r.append(lerpf(float(a[j]), float(b[j]), k))
			return r
	return (keys[-1] as Array).slice(1)


## gaze：下半身偏了多少，上半身就拧回来多少（侧着走还盯着人）；speed 为负 = 倒着退
func tick(dt: float, speed: float, face: float, gaze: float = 0.0) -> void:
	t += dt
	_gaze = gaze
	var turn: float = wrapf(face - yaw, -PI, PI)
	var yq: Array = spring(yaw, _yaw_v, yaw + turn, 9.0, 0.8, dt)
	yaw = yq[0]
	_yaw_v = yq[1]
	_look = clampf(turn * 0.6, -0.5, 0.5) # 转身时头先看过去，身子再跟
	walk += dt * speed / BossMoves.stride(kind, height) # 走一个循环的步子正好等于走过的路，脚不打滑
	var w: Dictionary = {}
	var hip := Vector3.ZERO
	var b: float = sin(t * 2.2)
	var fast: float = 30.0
	_go = move_toward(_go, clampf(absf(speed) / 2.0, 0.0, 1.0), dt * 4.5)
	var y: float = global_position.y if is_inside_tree() else 0.0
	_fall = lerpf(_fall, clampf((_last_y - y) / maxf(dt, 0.001), -8.0, 8.0), 0.3)
	_last_y = y
	_wind = Vector2(speed, _fall)
	var mv: Dictionary = BossMoves.pose(kind, pose, t, walk, _go)
	if not mv.is_empty():
		var was: float = _spin
		_spin = float(mv["spin"]) if mv.has("spin") else lerp_angle(wrapf(_spin, -PI, PI), float(mv.get("yaw", 0.0)), 1.0 - exp(-(20.0 if _go > 0.5 else 9.0) * dt))
		_twist = lerpf(_twist, clampf(wrapf(_spin - was, -PI, PI) / maxf(dt, 0.001) + _yaw_v, -16.0, 16.0), 0.25)
		var want: Dictionary = mv.get("move", {})
		for n: String in want:
			if not _shift.has(n):
				_shift[n] = Vector3.ZERO
		for n: String in _shift:
			_shift[n] = (_shift[n] as Vector3).lerp(want.get(n, Vector3.ZERO), 1.0 - exp(-float(mv["fast"]) * dt))
		_apply(mv["w"], mv["hip"], mv["fast"], dt)
		if ball != null:
			var bq: Array = mv.get("ball", ["handR", Vector3.ZERO, 0.0])
			_ball_k = move_toward(_ball_k, float(bq[2]), dt * 9.0)
			if float(bq[2]) > 0.0:
				_ball_at = bq[1]
			_carry(bq[0], _ball_at, _ball_k)
		if mv.has("mid"):
			_two_hands(mv["dir"], float(mv["mid"]), dt)
		_tick_prop(mv, dt)
		return
	match pose:
		"claw": # 0.75 秒抬手蓄力，然后一爪横扫
			var k: Array = _key([[0.0, 0.0, 0.0, 0.3, 0.0, 0.0], [0.45, -2.1, 0.7, 0.9, -0.65, -0.12], [0.72, -2.3, 0.85, 1.0, -0.75, -0.15], [0.86, -0.9, -0.9, 0.2, 0.75, 0.42], [1.15, -0.5, -1.1, 0.3, 0.85, 0.46], [1.7, 0.0, 0.0, 0.3, 0.0, 0.0]], t, "ohios")
			var s: float = _claw_side
			var r: String = "R" if s > 0.0 else "L"
			var o: String = "L" if s > 0.0 else "R"
			w = {"arm1" + r: Vector3(k[0], k[1] * s, -0.25 * s), "arm2" + r: Vector3(-k[2], 0, 0), "hand" + r: Vector3(-k[2] * 0.5, 0, 0), "arm1" + o: Vector3(0.35, 0, 0.35 * s), "arm2" + o: Vector3(-0.5, 0, 0),
				"chest": Vector3(k[4], k[3] * s, 0), "head": Vector3(-k[4] * 0.8, -k[3] * s * 0.7, 0), "leg1" + r: Vector3(0.25, 0, 0), "leg1" + o: Vector3(-0.35, 0, 0), "leg2" + o: Vector3(0.35, 0, 0)}
			BossMoves.steps(w, BossMoves.leg(walk, 0.62, 0.9), BossMoves.leg(walk + 0.5, 0.62, 0.9), _go)
			hip.y = -0.03
		"crash": # 蹲下 → 举双臂跳 → 砸地
			var k2: Array = _key([[0.0, 0.0, 0.0, 0.0, 0.0], [0.38, 0.5, 0.25, 0.4, -0.08], [0.6, -2.5, -0.3, 0.2, 0.0], [0.93, -2.8, -0.35, 0.3, 0.0], [1.04, -0.75, 0.55, 0.9, -0.12], [1.5, -0.6, 0.45, 0.8, -0.1], [2.2, 0.0, 0.0, 0.0, 0.0]], t, "oohihs")
			w = {"arm1L": Vector3(k2[0], 0, 0.25), "arm1R": Vector3(k2[0], 0, -0.25), "arm2L": Vector3(-0.4, 0, 0), "arm2R": Vector3(-0.4, 0, 0), "chest": Vector3(k2[1], 0, 0), "head": Vector3(-k2[1] * 0.7, 0, 0),
				"leg1L": Vector3(-k2[2], 0, 0.1), "leg1R": Vector3(-k2[2], 0, -0.1), "leg2L": Vector3(k2[2] * 1.5, 0, 0), "leg2R": Vector3(k2[2] * 1.5, 0, 0)}
			hip.y = k2[3]
		_:
			var mad: float = 1.0 if pose == "rage" else 0.0
			var go: float = _go
			var gl: Array = BossMoves.leg(walk, 0.62, 0.9)
			var gr: Array = BossMoves.leg(walk + 0.5, 0.62, 0.9)
			var st: float = cos(walk * TAU)
			var shake: float = sin(t * 21.0) * 0.03 * mad
			w = {"chest": Vector3(0.06 + 0.04 * b + 0.10 * go, 0.14 * st * go + shake, 0.03 * sin(t * 1.3)), "head": Vector3(-0.08 - 0.03 * b, -0.10 * st * go, shake), "hips": Vector3(0, -0.16 * st * go, 0.07 * sin(walk * TAU) * go),
				"arm1L": Vector3(-0.5 * mad + 0.45 * st * go + 0.05 * b, 0, 0.10 + 0.05 * b + 0.45 * mad), "arm1R": Vector3(-0.5 * mad - 0.45 * st * go + 0.05 * b, 0, -0.10 - 0.05 * b - 0.45 * mad),
				"arm2L": Vector3(-0.25 - 0.08 * b - 0.6 * mad, 0, 0), "arm2R": Vector3(-0.25 - 0.08 * b - 0.6 * mad, 0, 0), "handL": Vector3(-0.15 * b, 0, 0), "handR": Vector3(0.15 * b, 0, 0),
				"leg1L": Vector3(gl[0] * go, 0, 0), "leg1R": Vector3(gr[0] * go, 0, 0), "leg2L": Vector3(gl[1] * go, 0, 0), "leg2R": Vector3(gr[1] * go, 0, 0), "footL": Vector3(gl[2] * go, 0, 0), "footR": Vector3(gr[2] * go, 0, 0)}
			hip.y = -0.008 + 0.006 * b - 0.27 * (1.0 - cos(minf(absf(gl[0]) if gl[3] else 9.0, absf(gr[0]) if gr[3] else 9.0))) * go
			fast = lerpf(12.0, 26.0, go)
	_apply(w, hip, fast, dt)


## 阻尼弹簧的精确解（不怕帧率波动）：返回 [位置, 速度]。w 越大越跟手，z 小于 1 会冲过头再弹回来
static func spring(x: Variant, v: Variant, goal: Variant, w: float, z: float, dt: float) -> Array:
	var wd: float = w * sqrt(maxf(1.0 - z * z, 0.0001))
	var e: float = exp(-z * w * dt)
	var c: float = cos(wd * dt)
	var s: float = sin(wd * dt)
	var a: Variant = x - goal
	var b: Variant = (v + a * (z * w)) / wd
	return [goal + (a * c + b * s) * e, ((b * wd - a * (z * w)) * c - (a * wd + b * (z * w)) * s) * e]


func _apply(w: Dictionary, hip: Vector3, fast: float, dt: float) -> void:
	_hip = _hip.lerp(hip, 1.0 - exp(-fast * dt))
	for s: String in ["L", "R"]: # 抬手：锁骨先带起三成，剩下的才是上臂
		var up: Vector3 = w.get("arm1" + s, Vector3.ZERO)
		var cl: Vector3 = (up * 0.3).clamp(Vector3(-0.55, -0.3, -0.55), Vector3(0.3, 0.3, 0.55))
		w["cla" + s] = cl
		w["arm1" + s] = up - cl
	w["head"] = (w.get("head", Vector3.ZERO) as Vector3) + Vector3(0, _look + _gaze * 0.45, 0)
	w["chest"] = (w.get("chest", Vector3.ZERO) as Vector3) + Vector3(0, _gaze * 0.5, 0)
	for i: int in range(sk.get_bone_count()):
		var n: String = sk.get_bone_name(i)
		var goal: Vector3 = w.get(n, Vector3.ZERO)
		var om: float = fast * 1.3
		var z: float = 0.85
		if SOFT.has(n):
			var q: Array = SOFT[n]
			om = q[0]
			z = q[1]
			var side: float = 1.0 if n.ends_with("L") else (-1.0 if n.ends_with("R") else 0.0)
			goal += Vector3(_wind.x * q[2] + maxf(_wind.y, 0.0) * 0.06 * (1.0 - absf(side)), -_twist * 0.030, side * (absf(_wind.y) * 0.05 + absf(_twist) * 0.030))
		elif FOLLOW.has(n):
			om *= float(FOLLOW[n][0])
			z = FOLLOW[n][1]
		var r: Array = spring(_cur.get(n, Vector3.ZERO), _vel.get(n, Vector3.ZERO), goal, om, z, dt)
		_cur[n] = r[0]
		_vel[n] = r[1]
		sk.set_bone_pose_rotation(i, (_rl[i] * (_rg[i].inverse() * Basis.from_euler(r[0]) * _rg[i])).get_rotation_quaternion())
		if n == "hips":
			sk.set_bone_pose_position(i, _rp[i] + _hip)
		elif _shift.has(n):
			sk.set_bone_pose_position(i, _rp[i] + (_shift[n] as Vector3))


## 零件先藏起来（球扔出去了、斗笠飞走了），再叫一次 on=true 就长回来
func show_part(n: String, on: bool) -> void:
	if n == "ball" and ball != null:
		ball.visible = on
		return
	var i: int = sk.find_bone(n)
	if i < 0:
		return
	sk.set_bone_pose_scale(i, Vector3.ONE if on else Vector3.ONE * 0.001)
	_loose.erase(n)
	if not on:
		_loose.append(n)


const BALL_REST := Vector3(-0.320, 0.285, 0.020) # 球在右手里时的位置（模型坐标）
var ball: MeshInstance3D = null # 冰茶哥的篮球：单独一颗，能离手


func _make_ball() -> void:
	var s := SphereMesh.new()
	s.radius = 0.112
	s.height = 0.224
	s.radial_segments = 24
	s.rings = 14
	ball = MeshInstance3D.new()
	ball.mesh = s
	var m := ShaderMaterial.new()
	m.shader = body.shader
	m.set_shader_parameter("tex", SkillFadeaway.get_basketball_texture())
	m.set_shader_parameter("skin_flat", 0.0)
	m.set_shader_parameter("bias", 0.9)
	var l: ShaderMaterial = line.duplicate() as ShaderMaterial
	m.next_pass = l
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)


## 篮球：k=0 跟在手上，k=1 放到 at（模型坐标，身高算 1）；跟着落点滚
func _carry(hand: String, at: Vector3, k: float) -> void:
	var h: int = sk.find_bone(hand)
	if h < 0 or ball == null:
		return
	var held: Vector3 = sk.get_bone_global_pose(h) * (sk.get_bone_global_rest(h).affine_inverse() * BALL_REST)
	var was: Vector3 = ball.position
	ball.position = held.lerp(at, k)
	ball.rotate_x((ball.position.y - was.y) * -5.0)


## 双手握同一根杆子：两只手各自贴到杆子上（两节手臂反算角度），不会一只手悬空
func _two_hands(dir: Vector3, k: float, dt: float) -> void:
	_prop_dir = _aim(_prop_dir, dir, 1.0 - exp(-14.0 * dt))
	var off := Vector3(0, -0.055, 0)
	var mid: Vector3 = (bone_at("handL", off) + bone_at("handR", off)) * 0.5
	var ax: Vector3 = _prop_dir
	_reach("L", mid + ax * 0.12, off, k)
	_reach("R", mid - ax * 0.12, off, k)


func _reach(s: String, goal: Vector3, off: Vector3, k: float) -> void:
	var i1: int = sk.find_bone("arm1" + s)
	var i2: int = sk.find_bone("arm2" + s)
	var ih: int = sk.find_bone("hand" + s)
	var g1: Transform3D = sk.get_bone_global_pose(i1)
	var g2: Transform3D = sk.get_bone_global_pose(i2)
	var h: Vector3 = sk.get_bone_global_pose(ih) * off
	var to: Vector3 = h.lerp(goal, k)
	var a: float = g1.origin.distance_to(g2.origin)
	var b: float = g2.origin.distance_to(h)
	var d: Vector3 = to - g1.origin
	var len: float = clampf(d.length(), absf(a - b) + 0.005, a + b - 0.005)
	d = d.normalized()
	var pole: Vector3 = g2.origin - g1.origin
	pole = (pole - d * pole.dot(d))
	if pole.length() < 0.001:
		return
	var along: float = (a * a - b * b + len * len) / (2.0 * len)
	var elbow: Vector3 = g1.origin + d * along + pole.normalized() * sqrt(maxf(a * a - along * along, 0.0))
	var q1 := Quaternion((g2.origin - g1.origin).normalized(), (elbow - g1.origin).normalized())
	var n1: Basis = Basis(q1) * g1.basis
	sk.set_bone_pose_rotation(i1, (sk.get_bone_global_pose(sk.get_bone_parent(i1)).basis.inverse() * n1).get_rotation_quaternion())
	var q2 := Quaternion((Basis(q1) * (h - g2.origin)).normalized(), (g1.origin + d * len - elbow).normalized())
	sk.set_bone_pose_rotation(i2, (n1.inverse() * (Basis(q2) * Basis(q1) * g2.basis)).get_rotation_quaternion())


## 骨头现在在哪（本节点坐标）
func bone_at(n: String, local: Vector3 = Vector3.ZERO) -> Vector3:
	var i: int = sk.find_bone(n)
	if i < 0:
		return Vector3.UP * 0.5
	var g: Transform3D = sk.get_bone_global_pose(i)
	return global_transform.affine_inverse() * (sk.global_transform * (g * local))


func _tick_prop(mv: Dictionary, dt: float) -> void:
	if prop2 != null and kind == "daxia": # 刀拿在尾巴尖上
		_prop2_dir = _aim(_prop2_dir, mv["dir2"], 1.0 - exp(-float(mv["fast"]) * dt))
		_put(prop2, bone_at("tail3", Vector3(0.0, 0.10, 0.0)), _prop2_dir, Vector3(1.6, 1.0, 1.0) * height * 0.92, 1.0)
	if prop == null:
		return
	_prop_k = move_toward(_prop_k, float(mv["prop"]), dt * 7.0)
	prop.visible = _prop_k > 0.02
	if not mv.has("mid"):
		_prop_dir = _aim(_prop_dir, mv["dir"], 1.0 - exp(-float(mv["fast"]) * 0.8 * dt))
	var at: Vector3 = bone_at("handR", Vector3(0, -0.055, 0.0))
	if mv.has("mid"): # 双手一起握：放在两手中间
		at = at.lerp(bone_at("handL", Vector3(0, -0.055, 0.0)), 0.5 * float(mv["mid"]))
	if prop2 != null:
		_prop2_dir = _aim(_prop2_dir, mv["dir2"], 1.0 - exp(-float(mv["fast"]) * dt))
		_put(prop2, bone_at("handL", Vector3(0.02, -0.05, 0.0)), _prop2_dir, Vector3.ONE * height * 1.02, 1.0)
	var long: float = 0.86 * height
	var size := Vector3.ONE * height * 0.2
	if kind == "plaster":
		size = Vector3(long * 1.15, long * 1.15, long)
	elif kind == "compass":
		size = Vector3.ONE * height * 0.24
	elif kind == "baller":
		size = Vector3.ONE * height * 0.56
	_put(prop, at, _prop_dir, size, maxf(_prop_k, 0.01), float(mv["grip"]) * long)


## 朝向慢慢转过去；正好相反时往旁边绕一下，不会卡住
static func _aim(a: Vector3, b: Vector3, k: float) -> Vector3:
	var g: Vector3 = b.normalized()
	if a.dot(g) < -0.95:
		a = (a + Vector3(0.21, 0.13, 0.17)).normalized()
	return a.lerp(g, k).normalized()


func _put(node: Node3D, at: Vector3, dir: Vector3, size: Vector3, show_: float, grip: float = 0.0) -> void:
	# 本节点整体缩放过（身高、纵向拉长），道具按世界尺寸摆，所以先除掉
	var sc: Vector3 = basis.get_scale()
	var bz: Vector3 = dir
	var bx: Vector3 = (Vector3.UP if absf(bz.y) < 0.9 else Vector3.BACK).cross(bz).normalized()
	var by: Vector3 = bz.cross(bx)
	var k: float = show_ / maxf(sc.x, 0.001)
	node.transform = Transform3D(Basis(bx * size.x * k, by * size.y * k, bz * size.z * k), at + dir * grip * k)


## 每帧由 Boss 调：摆到镜头里（往后仰、朝向、受击歪一下），颜色跟着受击走
func place(roll: float, flash: Color, alpha: float, mad: bool, hole: Vector3 = Vector3.ZERO) -> void:
	basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -TILT) * Basis.from_scale(Vector3(1.0, 1.12, 1.0) * height) * Basis(Vector3.UP, yaw + _spin)
	# 挡住主角时不整个变淡，只在主角身边开一个柔边的窗
	set_param("hole", hole)
	set_param("hole_k", (1.0 - alpha) * 2.0)
	for q: Node3D in [prop, prop2]:
		if q != null and q.visible:
			for g: Node in q.find_children("*", "GeometryInstance3D", true, false):
				var pm: ShaderMaterial = (g as GeometryInstance3D).material_override as ShaderMaterial
				while pm != null:
					pm.set_shader_parameter("hole", hole)
					pm.set_shader_parameter("hole_k", (1.0 - alpha) * 2.0)
					pm = pm.next_pass as ShaderMaterial
	flash.a *= 0.55 # 整块变色太跳，命中的爆点已经够清楚
	body.set_shader_parameter("flash", flash)
	if kind == "negative": # 二阶段整个人翻成负片：黑西装变白西装
		_nega = move_toward(_nega, 1.0 if mad else 0.0, 0.05)
		body.set_shader_parameter("nega", _nega)
		body.set_shader_parameter("shade_tint", Color(0.78, 0.74, 0.66))
		return
	body.set_shader_parameter("shade_tint", Color(0.86, 0.52, 0.60) if mad else (Color(0.70, 0.64, 0.82) if kind == "wave" else Color(0.80, 0.76, 0.82)))

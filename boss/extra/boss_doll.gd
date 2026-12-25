class_name BossDoll
extends BossRig
## 一整块的立体老 Boss：没有骨头，靠着色器把身子弯、拧、压、抬手。
## 接口和 BossRig 一样，Boss 代码不用改。动作分三段：往回缩着蓄力、往前拉长出招、弹回来。

const POSE := { # 招式名 → [前倾, 拧身, 左手抬, 右手抬, 压扁, 蓄力秒, 出招秒]
	"idle": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "run": [0.22, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	"talk": [-0.05, 0.18, 0.0, 0.5, 0.0, 0.10, 0.20], "emo": [0.30, 0.0, -0.2, -0.2, 0.10, 0.10, 0.25],
	"drink": [-0.20, 0.10, 0.0, 1.5, 0.0, 0.10, 0.18], "gourd": [-0.20, 0.10, 0.0, 1.4, 0.0, 0.10, 0.18],
	"shoot": [-0.05, 0.0, 1.5, 1.7, 0.0, 0.18, 0.12], "throw": [0.28, -0.50, 0.3, 1.3, 0.0, 0.16, 0.10],
	"dunk": [0.35, 0.2, 0.9, 1.9, 0.0, 0.14, 0.12], "hammer": [0.42, 0.0, 1.2, 1.2, 0.10, 0.22, 0.10],
	"slam": [0.45, 0.0, 1.0, 1.0, 0.16, 0.22, 0.10], "chop": [0.38, -0.55, 0.2, 1.4, 0.0, 0.18, 0.09],
	"whip": [0.25, 0.75, 1.2, 0.3, 0.0, 0.18, 0.10], "draw": [0.34, -0.70, 0.4, 0.9, 0.06, 0.16, 0.07],
	"split": [0.0, 0.0, 1.1, 1.1, 0.0, 0.16, 0.12],
	"scream": [-0.30, 0.0, 0.9, 0.9, -0.05, 0.20, 0.22], "rage": [0.16, 0.0, 0.8, 0.8, -0.04, 0.18, 0.18],
	"inhale": [-0.26, 0.0, 0.4, 0.4, -0.08, 0.10, 0.30], "slash": [0.34, -0.85, 0.2, 1.1, 0.0, 0.18, 0.10],
	"rise": [-0.18, 0.0, 0.9, 0.9, -0.12, 0.20, 0.24], "sweep": [0.20, -0.95, 0.9, 0.3, 0.0, 0.20, 0.12],
}
const SHADER: String = "res://boss/extra/doll.gdshader"
var _dc: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _dv: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _root: Node3D
var _hop: float = 0.0
var _mad: BossDoll = null
var turn_lim: float = 1.35 # 最多侧过去多少
var tip: float = 0.14 # 比有骨头的再多仰一点：戴斗笠、爆炸头的，不仰看不见脸


func setup(scene: PackedScene, h: float, _lift: float, p_kind: String = "doll") -> void:
	height = h
	kind = p_kind
	_root = scene.instantiate() as Node3D
	add_child(_root)
	mesh = _root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box: AABB = mesh.get_aabb()
	_root.scale = Vector3.ONE * h / box.size.y
	body = ShaderMaterial.new()
	body.shader = load(SHADER) as Shader
	body.set_shader_parameter("tex", (mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	line = ShaderMaterial.new()
	line.shader = load("res://boss/extra/doll_line.gdshader") as Shader
	body.next_pass = line
	set_param("tall", box.size.y)
	set_param("wide", box.size.x * 0.5)
	set_param("bias", 0.9)
	mesh.material_override = body
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 4.0


## 发狂时换的另一套模型：和自己并排挂着，谁上场谁露面
func add_mad(scene: PackedScene, h: float) -> void:
	_mad = BossDoll.new()
	get_parent().add_child(_mad)
	_mad.setup(scene, h, 0.0, kind)
	_mad.mesh.visible = false
	_mad.turn_lim = turn_lim


func play(p: String) -> void:
	if p != pose:
		t = 0.0
	pose = p
	if _mad != null:
		_mad.play(p)


func tick(dt: float, speed: float, face: float, _gaze_off: float = 0.0) -> void:
	t += dt
	if _mad != null:
		_mad.tick(dt, speed, face)
	var turn: float = wrapf(face - yaw, -PI, PI)
	var yq: Array = spring(yaw, _yaw_v, yaw + turn, 9.0, 0.8, dt)
	yaw = yq[0]
	_yaw_v = yq[1]
	var g: Array = POSE.get(pose, POSE["idle"])
	var goal: Array = [g[0], g[1], g[2], g[3], g[4]]
	var quick: float = 11.0
	if float(g[5]) > 0.0:
		if t < float(g[5]): # 蓄力：先往反方向缩
			goal = [-0.55 * float(g[0]), -0.75 * float(g[1]), float(g[2]) * 1.15, float(g[3]) * 1.15, 0.12]
			quick = 15.0
		elif t < float(g[5]) + float(g[6]): # 出招：猛地拉长
			goal[4] = -0.16
			quick = 30.0
	var run: float = clampf(absf(speed) / 4.0, 0.0, 1.0)
	_hop += dt * (5.0 + 5.0 * run)
	var sw: float = sin(_hop)
	if pose in ["idle", "run"]:
		goal[0] = float(goal[0]) + 0.10 * run * signf(speed)
		goal[2] = 0.30 * run * sw + 0.05 * sin(t * 2.1)
		goal[3] = -0.30 * run * sw + 0.05 * sin(t * 2.1 + 0.6)
		goal[1] = 0.16 * run * sw
		goal[4] = 0.05 * run * cos(_hop * 2.0) + 0.018 * sin(t * 2.4)
	for i: int in range(5):
		var s: Array = spring(_dc[i], _dv[i], float(goal[i]), quick, 0.52, dt)
		_dc[i] = s[0]
		_dv[i] = s[1]
	set_param("lean_fwd", _dc[0])
	set_param("twist", _dc[1])
	set_param("arm_l", _dc[2])
	set_param("arm_r", _dc[3])
	set_param("squash", _dc[4])
	_root.position.y = absf(sw) * 0.10 * run * height * 0.3
	_root.rotation = Vector3(0.0, clampf(wrapf(yaw, -PI, PI), -turn_lim, turn_lim), 0.0) # 不拿后脑勺对着镜头


func place(roll: float, flash: Color, alpha: float, mad: bool, hole: Vector3 = Vector3.ZERO) -> void:
	# 镜头从上往下看：整个人往镜头仰，脸才露得出来
	basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -TILT - tip) * Basis.from_scale(Vector3(1.0, 1.12, 1.0))
	set_param("hole", hole)
	set_param("hole_k", (1.0 - alpha) * 2.0)
	flash.a *= 0.40
	body.set_shader_parameter("flash", flash)
	body.set_shader_parameter("mad", 1.0 if mad else 0.0)
	if _mad != null:
		var on: bool = mad or pose in ["rage", "rise", "sweep", "slash", "inhale"]
		if on == mesh.visible: # 刚换：胀一下再弹回来，看不出是换了个人
			_mad._dv[4] = -7.0
			_dv[4] = 5.0
		mesh.visible = not on
		_mad.mesh.visible = on
		_mad.position = position
		_mad.place(roll, Color(flash, flash.a * 2.5), alpha, false, hole)


func bone_at(_n: String, local: Vector3 = Vector3.ZERO) -> Vector3:
	return _root.global_transform * (Vector3(0.0, height * 0.6 / _root.scale.y, 0.0) + local)

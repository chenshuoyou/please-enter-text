class_name ToyBody
extends Node3D
## 用零件搭出来的 Boss 身子：关节名 → 姿势角度，切姿势时带弹性。子类写 _build() 和 _anim()。

var look: Vector3 = Vector3.BACK
var speed: float = 0.0 # 走多快（米/秒），Boss 每帧写进来
var turn_max: float = 0.85 # 最多侧过去多少：脸总要让镜头看见
var stiff: float = 190.0
var damp: float = 17.0
var poses: Dictionary = {} # 姿势 → {关节: Vector3 角度} 或 {关节: [角度, 位移]}
var joints: Dictionary = {}
var mats: Array[ShaderMaterial] = []
var t: float = 0.0
var yaw: float = 0.0
var spin: float = 0.0 # 额外自转
var lean_back: float = 0.0 # 往后仰一点，脸朝着镜头
var _pose: String = "stand"
var _home: Dictionary = {}
var _rot: Dictionary = {}
var _rv: Dictionary = {}
var _off: Dictionary = {}
var _ov: Dictionary = {}
var _hot: float = 0.0


func _ready() -> void:
	_build()
	snap("stand")


func _build() -> void:
	pass


func _anim(_delta: float) -> void:
	pass


func joint(id: String, at: Vector3, to: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = at
	(to if to != null else self).add_child(n)
	joints[id] = n
	_home[id] = at
	_rot[id] = Vector3.ZERO
	_rv[id] = Vector3.ZERO
	_off[id] = Vector3.ZERO
	_ov[id] = Vector3.ZERO
	return n


func paint(col: Color, line: float = 0.05, p: Dictionary = {}, line_col: Color = ToyKit.INKC) -> ShaderMaterial:
	var m: ShaderMaterial = ToyKit.mat(col, line, p, line_col)
	mats.append(m)
	return m


func add(mesh: Mesh, m: Material, at: Vector3, to: Node3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = ToyKit.part(mesh, m, at, to)
	mi.rotation = rot
	return mi


func pose(p: String) -> void:
	_pose = p


func now() -> String:
	return _pose


func snap(p: String) -> void:
	_pose = p
	for id: String in joints:
		var q: Array = _want(id)
		_rot[id] = q[0]
		_off[id] = q[1]
		_rv[id] = Vector3.ZERO
		_ov[id] = Vector3.ZERO
		_apply(id)


func _want(id: String) -> Array:
	var d: Dictionary = poses.get(_pose, {})
	if not d.has(id):
		return [Vector3.ZERO, Vector3.ZERO]
	return d[id] if d[id] is Array else [d[id], Vector3.ZERO]


func _apply(id: String) -> void:
	var n: Node3D = joints[id]
	n.rotation = _rot[id]
	n.position = (_home[id] as Vector3) + (_off[id] as Vector3)


## 给某个关节踹一脚，让它自己晃回来
func kick(id: String, v: Vector3) -> void:
	if _rv.has(id):
		_rv[id] = (_rv[id] as Vector3) + v


func tick(delta: float) -> void:
	var dt: float = minf(delta, 0.034)
	t += dt
	for id: String in joints:
		var q: Array = _want(id)
		_rv[id] = (_rv[id] as Vector3) + (((q[0] as Vector3) - (_rot[id] as Vector3)) * stiff - (_rv[id] as Vector3) * damp) * dt
		_rot[id] = (_rot[id] as Vector3) + (_rv[id] as Vector3) * dt
		_ov[id] = (_ov[id] as Vector3) + (((q[1] as Vector3) - (_off[id] as Vector3)) * stiff - (_ov[id] as Vector3) * damp) * dt
		_off[id] = (_off[id] as Vector3) + (_ov[id] as Vector3) * dt
		_apply(id)
	var want: float = clampf(atan2(look.x, look.z), -turn_max, turn_max) if look.z > -0.2 or turn_max >= PI else signf(look.x) * turn_max
	yaw = lerp_angle(yaw, want, 1.0 - exp(-9.0 * dt))
	basis = Basis(Vector3.RIGHT, -lean_back) * Basis(Vector3.UP, yaw + spin)
	_anim(dt)


func set_flash(on: bool) -> void:
	var k: float = 1.0 if on else 0.0
	if k == _hot:
		return
	_hot = k
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("flash", k * 0.85)


func set_fade(k: float) -> void:
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("fade", k)
		if m.next_pass is ShaderMaterial:
			(m.next_pass as ShaderMaterial).set_shader_parameter("fade", k)

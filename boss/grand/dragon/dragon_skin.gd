class_name DragonSkin
extends Node3D
## 墨龙的立体皮（--boss3d）：身子是一整根弯着的管子，头、尾巴、四只爪子是模型。
## 贴图那套照样在算位置，只是藏起来；这里照着它们摆。

const DIR := "res://boss/art_boss/dragon/"
const RINGS := 72
const SIDES := 14
const TILT := 0.42

var _mats: Array[ShaderMaterial] = []
var _tint: Array[ShaderMaterial] = []
var _head: Node3D
var _head2: Node3D
var _tail: Node3D
var _claws: Array[Node3D] = []
var _yaw: float = 0.0
var _t: float = 0.0


static func ready_art() -> bool:
	return BossRig.enabled() and ResourceLoader.exists(DIR + "head_open.glb") and ResourceLoader.exists(DIR + "tail.glb")


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in range(RINGS + 1):
		for i: int in range(SIDES + 1):
			var a: float = TAU * i / SIDES
			st.set_uv(Vector2(float(r) / RINGS, float(i) / SIDES))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(sin(a), float(r) / RINGS, cos(a)))
	for r: int in range(RINGS):
		for i: int in range(SIDES):
			var p: int = r * (SIDES + 1) + i
			for q: int in [p, p + SIDES + 1, p + 1, p + 1, p + SIDES + 1, p + SIDES + 2]:
				st.add_index(q)
	var body: ShaderMaterial = _mat("spine")
	var ln: ShaderMaterial = _mat("spine_line")
	body.next_pass = ln
	_add(st.commit(), body)
	var fin := SurfaceTool.new()
	fin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 34
	for i: int in range(n):
		var u: float = 0.03 + 0.93 * i / n
		var tall: float = 1.0 if i % 3 == 0 else (0.62 if i % 3 == 1 else 0.80)
		for v: Array in [[u, 0.0, -1.0], [u + 0.036, 0.0, 1.0], [u + 0.018, 1.0, 0.0]]:
			fin.set_uv(Vector2(v[0], v[1]))
			fin.set_uv2(Vector2(v[2], 0.0))
			fin.add_vertex(Vector3(0.0, float(v[1]) * tall, 0.0))
	_add(fin.commit(), _mat("spine_fin"))
	_head = _model("head_open", 3.2)
	_head2 = _model("head_awake", 3.6)
	_tail = _model("tail", 1.5)
	for i: int in range(4):
		_claws.append(_model("claw", 1.75))


func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://boss/grand/dragon/%s.gdshader" % n) as Shader
	m.render_priority = 5
	_mats.append(m)
	return m


func _add(mesh: Mesh, m: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 30, 120))
	add_child(mi)


func _model(n: String, tall: float) -> Node3D:
	var hold := Node3D.new()
	add_child(hold)
	if not ResourceLoader.exists(DIR + n + ".glb"):
		return hold
	var root: Node3D = (load(DIR + n + ".glb") as PackedScene).instantiate() as Node3D
	hold.add_child(root)
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box: AABB = mi.get_aabb()
	var s: float = tall / box.size.y
	root.scale = Vector3.ONE * s
	root.position = -box.get_center() * s
	hold.set_meta(&"half", box.size.x * s * 0.5)
	var m := ShaderMaterial.new()
	m.shader = load(BossDoll.SHADER) as Shader
	m.set_shader_parameter("tex", (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	m.set_shader_parameter("arm_free", 0.0)
	m.render_priority = 6
	var l := ShaderMaterial.new()
	l.shader = load("res://boss/extra/doll_line.gdshader") as Shader
	l.set_shader_parameter("arm_free", 0.0)
	l.render_priority = 6
	m.next_pass = l
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint.append(m)
	return hold


## 模型都是侧面朝镜头、鼻子朝 +x 画的
static func _aim(dir: Vector3, roll: float = 0.0) -> Basis:
	var x: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT
	var z: Vector3 = x.cross(Vector3.UP)
	z = z.normalized() if z.length_squared() > 0.01 else Vector3.BACK
	return Basis(Vector3.RIGHT, -TILT) * Basis(x, z.cross(x), z) * Basis(Vector3.RIGHT, roll)


func follow(pts: Array[Vector3], look: Vector3, awake: bool, mouth: float, flash: float, dt: float) -> void:
	_t += dt
	var arr := PackedVector3Array(pts)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("pts", arr)
		m.set_shader_parameter("awake", 1.0 if awake else 0.0)
		m.set_shader_parameter("flash", Color(1.0, 0.93, 0.86, 0.75 if flash > 0.0 else 0.0))
	for m: ShaderMaterial in _tint:
		m.set_shader_parameter("flash", Color(1.0, 0.93, 0.86, 0.6 if flash > 0.0 else 0.0))
	# 头：正对或背对镜头时往侧面偏一点，脸才看得见
	var want: float = atan2(-look.z, look.x)
	want -= 0.42 * sin(2.0 * want)
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-10.0 * dt))
	var dir := Vector3(cos(_yaw), clampf(look.y / maxf(look.length(), 0.01), -0.8, 0.8) * 0.8 + 0.06 * sin(_t * 2.3), -sin(_yaw))
	var hb: Basis = _aim(dir)
	var on: Node3D = _head2 if awake else _head
	(_head if awake else _head2).visible = false
	on.visible = true
	on.transform = Transform3D(hb.scaled(Vector3.ONE * (1.0 + 0.10 * clampf(mouth, 0.0, 1.0))), pts[0] + dir.normalized() * float(on.get_meta(&"half", 1.5)) * 0.42 + Vector3.UP * 0.25)
	var e: int = pts.size() - 1
	var back: Vector3 = pts[e - 1] - pts[e]
	_tail.transform = Transform3D(_aim(back, sin(_t * 4.0) * 0.25), pts[e] - back.normalized() * float(_tail.get_meta(&"half", 1.0)) * 0.75)
	for i: int in range(4):
		var k: int = 3 if i < 2 else 8
		var d: Vector3 = pts[k - 1] - pts[k]
		var side: Vector3 = d.cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
		var sw: float = sin(_t * 4.5 + PI * (i % 2) + k)
		d.y = 0.0
		_claws[i].transform = Transform3D(_aim(d) * Basis(Vector3.BACK, sw * 0.35), pts[k] + side * 0.72 + Vector3.DOWN * 0.85 + d.normalized() * sw * 0.25)

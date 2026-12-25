class_name ChunkBurst
extends MultiMeshInstance3D
## 崩出去的实体碎块：真的会飞、会落地弹一下、最后缩没。一次爆开只占一个节点。
## slabs() 是另一种：地上一圈石板被冲击波掀起来再落回去。

const TOON: Shader = preload("res://fx/kit/prop_toon.gdshader")
const LINE: Shader = preload("res://player/hero3d/line_tex.gdshader")
static var _rock: ArrayMesh
static var _slab: BoxMesh

var _p: PackedVector3Array
var _v: PackedVector3Array
var _ax: PackedVector3Array
var _r: PackedFloat32Array # 转速
var _a: PackedFloat32Array
var _s: PackedFloat32Array
var _t: float = 0.0
var _sec: float = 1.0
var _floor: float = 0.0
var _slabs: bool = false
var _hop: float = 1.0


static func toon(hatch: float = 0.0, px: float = 2.2, tint: Color = Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.render_priority = 4
	m.set_shader_parameter("hatch", hatch)
	m.set_shader_parameter("tint", tint)
	var l := ShaderMaterial.new()
	l.shader = LINE
	l.render_priority = 4
	l.set_shader_parameter("use_width", 0.0)
	l.set_shader_parameter("px", px)
	m.next_pass = l
	return m


# 不规则的小石块：压扁的二十面体，平面着色
static func _rock_mesh() -> ArrayMesh:
	if _rock != null:
		return _rock
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var g: float = (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for q: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		v.append(q.normalized() * rng.randf_range(0.36, 0.62) * Vector3(1.0, 0.72, 0.9))
	var f: Array = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(0, f.size(), 3):
		var a: Vector3 = v[f[i]]
		var b: Vector3 = v[f[i + 1]]
		var c: Vector3 = v[f[i + 2]]
		var n: Vector3 = (c - a).cross(b - a).normalized()
		for q: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.set_color(Color.WHITE)
			st.add_vertex(q)
	_rock = st.commit()
	return _rock


func _setup(mesh_: Mesh, n: int, cols: Array, mat: ShaderMaterial) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh_
	multimesh.instance_count = n
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-14, -2, -14), Vector3(28, 16, 28))
	for i: int in range(n):
		multimesh.set_instance_color(i, cols[randi() % cols.size()])
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))


## 从 at 炸开 n 块。r0 = 起点散在多大一圈里，speed = 水平速度，up = 往上的速度
static func burst(parent: Node3D, at: Vector3, n: int, cols: Array, size: float = 0.42, speed: float = 6.0, up: float = 8.0, r0: float = 0.6, sec: float = 1.0, hatch: float = 0.0, lean: Vector3 = Vector3.ZERO) -> void:
	if parent == null:
		return
	var c := ChunkBurst.new()
	c._setup(_rock_mesh(), n, cols, toon(hatch, 1.8))
	c._sec = sec
	for i: int in range(n):
		var a: float = TAU * (i + randf() * 0.8) / n
		var d := Vector3(cos(a), 0.0, sin(a))
		var big: float = 1.0 if i % 4 == 0 else randf_range(0.35, 0.7)
		c._p.append(d * r0 * randf_range(0.4, 1.0) + Vector3.UP * randf_range(0.1, 0.5))
		c._v.append(d * speed * randf_range(0.45, 1.0) * (1.35 - big * 0.5) + Vector3.UP * up * randf_range(0.55, 1.0) + lean)
		c._ax.append(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized())
		c._r.append(randf_range(-14.0, 14.0))
		c._a.append(randf() * TAU)
		c._s.append(size * big)
	parent.add_child(c)
	c.global_position = at
	c._floor = 0.04 - minf(at.y, 0.0)


## 半径 radius 的一圈石板依次掀起来再落下，像冲击波从地底下拱过去
static func slabs(parent: Node3D, at: Vector3, radius: float, cols: Array, hop: float = 1.0, sec: float = 0.5, hatch: float = 0.0) -> void:
	if parent == null:
		return
	if _slab == null:
		_slab = BoxMesh.new()
		_slab.size = Vector3(1.0, 0.30, 0.78)
	var c := ChunkBurst.new()
	var n: int = clampi(int(TAU * radius / 1.12), 8, 52)
	c._setup(_slab, n, cols, toon(hatch, 1.8))
	c._sec = sec
	c._slabs = true
	c._hop = hop
	for i: int in range(n):
		var a: float = TAU * i / n
		c._p.append(Vector3(cos(a), 0.0, sin(a)) * radius * randf_range(0.84, 1.07))
		c._a.append(a)
		c._r.append(randf_range(0.0, 0.22)) # 起跳先后
		c._s.append(randf_range(0.72, 1.15))
	parent.add_child(c)
	c.global_position = at
	c._pose_slabs()


func _process(delta: float) -> void:
	_t += delta
	if _slabs:
		_pose_slabs()
		if _t > _sec * 1.25:
			queue_free()
		return
	var shrink: float = clampf((_sec - _t) / (_sec * 0.3), 0.0, 1.0)
	for i: int in range(_p.size()):
		_v[i] += Vector3.DOWN * 30.0 * delta
		_p[i] += _v[i] * delta
		var low: float = _floor + _s[i] * 0.3
		if _p[i].y < low and _v[i].y < 0.0:
			_p[i].y = low
			_v[i] = Vector3(_v[i].x * 0.45, -_v[i].y * 0.32, _v[i].z * 0.45)
			_r[i] *= 0.4
		_a[i] += _r[i] * delta
		multimesh.set_instance_transform(i, Transform3D(Basis(_ax[i], _a[i]).scaled(Vector3.ONE * maxf(_s[i] * shrink, 0.001)), _p[i]))
	if _t >= _sec:
		queue_free()


func _pose_slabs() -> void:
	for i: int in range(_p.size()):
		var k: float = clampf(_t / _sec - _r[i], 0.0, 1.0)
		var y: float = sin(pow(k, 0.62) * PI) * _hop * _s[i]
		var show_: float = clampf(k * 9.0, 0.0, 1.0) * clampf((1.0 - k) * 6.0, 0.0, 1.0)
		var b := Basis(Vector3.UP, -_a[i] + PI * 0.5) * Basis(Vector3.RIGHT, -0.75 * sin(k * PI)) # 外沿翘起来
		multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * maxf(_s[i] * show_, 0.001)), _p[i] + Vector3.UP * (y - 0.12)))

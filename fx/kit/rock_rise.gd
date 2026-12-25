class_name RockRise
extends MultiMeshInstance3D
## 从地里顶出来的石刺：一片扇形或一条线，由近到远依次冒出，站一会儿再缩回去。一次只占一个节点。

static var _spike: ArrayMesh

var _at: PackedVector3Array
var _h: PackedFloat32Array
var _w: PackedFloat32Array
var _delay: PackedFloat32Array
var _rot: Array[Basis] = []
var _t: float = 0.0
var _hold: float = 0.4


## 五棱石刺，底宽头尖，底在 0、尖在 1
static func _mesh_() -> ArrayMesh:
	if _spike != null:
		return _spike
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for i: int in range(5):
		var a: float = TAU * i / 5.0
		lo.append(Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.42, 0.56))
		hi.append(Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.24, 0.36) + Vector3(0.05, rng.randf_range(0.52, 0.74), 0.02))
	var top := Vector3(0.12, 1.0, 0.04)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(5):
		var j: int = (i + 1) % 5
		for tri: Array in [[lo[i], hi[i], lo[j]], [lo[j], hi[i], hi[j]], [hi[i], top, hi[j]]]:
			var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			if n.dot(Vector3((tri[0] as Vector3).x, 0.1, (tri[0] as Vector3).z)) < 0.0:
				n = -n
			for v: Vector3 in tri:
				st.set_normal(n)
				st.set_color(Color.WHITE.darkened(0.30 * (1.0 - v.y)))
				st.add_vertex(v)
	_spike = st.commit()
	return _spike


## 扇形：at 朝 dir 左右各 half 弧度，r0~r1 米，n 根
static func fan(parent: Node3D, at: Vector3, dir: Vector3, half: float, r0: float, r1: float, n: int, cols: Array, h: float = 1.7, hold: float = 0.4) -> void:
	var p: PackedVector3Array = []
	var d: PackedFloat32Array = []
	var gold: float = 2.399963
	for i: int in range(n): # 向日葵排法，撒得匀
		var k: float = (i + 0.5) / n
		var r: float = sqrt(lerpf(r0 * r0, r1 * r1, k))
		var a: float = (fposmod(i * gold, TAU) / TAU * 2.0 - 1.0) * half
		p.append(dir.rotated(Vector3.UP, a) * r)
		d.append(0.13 * (r - r0) / maxf(r1 - r0, 0.1))
	_make(parent, at, p, d, cols, h, hold)


## 一条线
static func row(parent: Node3D, at: Vector3, dir: Vector3, length: float, n: int, cols: Array, h: float = 1.1, wide: float = 0.5, hold: float = 0.35) -> void:
	var p: PackedVector3Array = []
	var d: PackedFloat32Array = []
	var side := Vector3(-dir.z, 0, dir.x)
	for i: int in range(n):
		p.append(dir * length * (i + 0.6) / n + side * randf_range(-wide, wide))
		d.append(0.10 * i / n)
	_make(parent, at, p, d, cols, h, hold)


static func _make(parent: Node3D, at: Vector3, p: PackedVector3Array, d: PackedFloat32Array, cols: Array, h: float, hold: float) -> void:
	if parent == null:
		return
	var c := RockRise.new()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = _mesh_()
	m.instance_count = p.size()
	c.multimesh = m
	c.material_override = ChunkBurst.toon(0.0, 1.8)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.custom_aabb = AABB(Vector3(-18, -3, -18), Vector3(36, 8, 36))
	c._hold = hold
	c._at = p
	c._delay = d
	for i: int in range(p.size()):
		c._h.append(h * randf_range(0.65, 1.2))
		c._w.append(h * randf_range(0.42, 0.62))
		var out: Vector3 = p[i].normalized() if p[i].length() > 0.1 else Vector3.RIGHT
		c._rot.append(Basis(Vector3(out.z, 0, -out.x), randf_range(0.10, 0.42)) * Basis(Vector3.UP, randf() * TAU)) # 尖往外倒
		m.set_instance_color(i, cols[randi() % cols.size()])
		m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
	parent.add_child(c)
	c.global_position = Vector3(at.x, FX.sample_ground_y(at, at.y) + 0.02, at.z)


func _process(delta: float) -> void:
	_t += delta
	var alive: bool = false
	for i: int in range(_at.size()):
		var u: float = _t - _delay[i]
		var k: float = 0.0
		if u > 0.0:
			var up: float = clampf(u / 0.09, 0.0, 1.0)
			k = up * (1.0 + 0.22 * sin(clampf((u - 0.05) / 0.16, 0.0, 1.0) * PI))
			k *= 1.0 - smoothstep(_hold, _hold + 0.22, u)
		if u < _hold + 0.24:
			alive = true
		multimesh.set_instance_transform(i, Transform3D(_rot[i].scaled_local(Vector3(_w[i], maxf(_h[i] * k, 0.001), _w[i])), _at[i] + Vector3.DOWN * (0.02 if k > 0.01 else 3.0)))
	if not alive:
		queue_free()

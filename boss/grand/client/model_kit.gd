class_name ModelKit
extends RefCounted
## 白卡纸小楼：给甲方搬来搬去的。网格和材质都共用，一次摆几十栋也不费劲。

const WHITE := Color("#f3f0e8")
const EDGE := Color("#5a534b")
const ACCENT := Color("#dc6a3c")
static var _box: Dictionary = {}
static var _mats: Dictionary = {}


static func mat(col: Color, win: float = 0.0, line: Color = EDGE, grow: float = 0.045) -> ShaderMaterial:
	var key: String = "%s_%.2f_%s_%.3f" % [col.to_html(), win, line.to_html(), grow]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/client/paper.gdshader")
	m.render_priority = 4
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("win", win)
	var e := ShaderMaterial.new()
	e.shader = preload("res://boss/grand/client/edge_box.gdshader")
	e.render_priority = 4
	e.set_shader_parameter("col", line)
	e.set_shader_parameter("grow", grow)
	m.next_pass = e
	_mats[key] = m
	return m


static func box(size: Vector3, col: Color, at: Vector3, win: float = 0.0) -> MeshInstance3D:
	var s := Vector3(snappedf(size.x, 0.1), snappedf(size.y, 0.1), snappedf(size.z, 0.1))
	if not _box.has(s):
		var b := BoxMesh.new()
		b.size = s
		_box[s] = b
	var mi := MeshInstance3D.new()
	mi.mesh = _box[s]
	mi.material_override = mat(col, win)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 一栋楼，底面中心在原点。kind：0 方盒子 1 退台 2 带烟囱的矮房 3 细高塔
static func house(w: float, d: float, h: float, kind: int, accent: bool = false) -> Node3D:
	var root := Node3D.new()
	var top: Color = ACCENT if accent else WHITE
	root.add_child(box(Vector3(w, h, d), WHITE, Vector3(0, h * 0.5, 0), 0.62))
	match kind:
		1:
			var h2: float = h * 0.55
			root.add_child(box(Vector3(w * 0.62, h2, d * 0.62), top, Vector3(-w * 0.12, h + h2 * 0.5, -d * 0.10), 0.62))
		2:
			root.add_child(box(Vector3(0.4, 0.5, 0.4), top, Vector3(w * 0.26, h + 0.25, -d * 0.2)))
		3:
			root.add_child(box(Vector3(w * 0.45, h * 0.9, d * 0.45), top, Vector3(w * 0.16, h * 1.45, -d * 0.16), 0.62))
		_:
			root.add_child(box(Vector3(w * 0.8, 0.1, d * 0.8), top, Vector3(0, h + 0.05, 0)))
	return root


## 把一块地铺满小楼（大招的方案图用）；楼都不高，不挡人
static func fill(r: Rect2, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var nx: int = maxi(1, roundi(r.size.x / 3.4))
	var nz: int = maxi(1, roundi(r.size.y / 3.4))
	var cw: float = r.size.x / nx
	var cd: float = r.size.y / nz
	for x: int in range(nx):
		for z: int in range(nz):
			var b: Node3D = house(cw - 0.35, cd - 0.35, rng.randf_range(0.7, 1.3), rng.randi_range(0, 3) % 3, rng.randf() < 0.13)
			b.position = Vector3(r.position.x + (x + 0.5) * cw, 0, r.position.y + (z + 0.5) * cd)
			root.add_child(b)
	return root


## 揉成一团的稿纸
static func paper_ball(r: float) -> MeshInstance3D:
	var key: String = "ball%.2f" % r
	if not _box.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 7
		s.rings = 4
		var arr: Array = s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(0, idx.size(), 3):
			var t: Array[Vector3] = []
			for j: int in range(3):
				var p: Vector3 = v[idx[i + j]]
				t.append(p * (1.0 + 0.16 * sin(p.x * 21.0 / r + p.y * 13.0 / r) + 0.10 * cos(p.z * 17.0 / r)))
			var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
			if n.length_squared() < 1e-9:
				continue
			for p: Vector3 in t:
				st.set_normal(n.normalized())
				st.add_vertex(p)
		_box[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _box[key]
	mi.material_override = mat(Color("#fbf8f0"), 0.0, Color("#3a342e"), 0.05)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

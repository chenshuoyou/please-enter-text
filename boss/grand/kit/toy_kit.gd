class_name ToyKit
extends RefCounted
## 关底 Boss 用代码搭身子的零件箱：车削、拉伸、球、方块，统一的卡通材质和描边。网格按名字存着，不重复算。

const INKC := Color("#17131c")
static var _mesh: Dictionary = {}


static func mat(col: Color, line: float = 0.05, p: Dictionary = {}, line_col: Color = INKC) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/kit/toy.gdshader")
	m.render_priority = int(p.get("order", 4))
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("flash", 0.0)
	m.set_shader_parameter("fade", 1.0)
	for k: String in p:
		if k != "order":
			m.set_shader_parameter(k, p[k])
	if line > 0.0:
		var e := ShaderMaterial.new()
		e.shader = preload("res://boss/grand/kit/toy_edge.gdshader")
		e.render_priority = m.render_priority
		e.set_shader_parameter("col", line_col)
		e.set_shader_parameter("grow", line)
		m.next_pass = e
	return m


static func part(mesh: Mesh, m: Material, at: Vector3, to: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if to != null:
		to.add_child(mi)
	return mi


## 一堆三角形 → 网格。夹角小于 crease 的面之间抹平；COLOR 存全抹平的法线，给描边用
static func solid(key: String, tris: PackedVector3Array, crease: float = 42.0) -> ArrayMesh:
	var at: Dictionary = {}
	var ns: Array[Vector3] = []
	for i: int in range(0, tris.size(), 3):
		var n: Vector3 = (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i])
		ns.append(n)
		for j: int in range(3):
			var k: Vector3i = Vector3i((tris[i + j] * 500.0).round())
			if not at.has(k):
				at[k] = []
			(at[k] as Array).append(n)
	var lim: float = cos(deg_to_rad(crease))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(0, tris.size(), 3):
		var n0: Vector3 = ns[i / 3]
		if n0.length_squared() < 1e-14:
			continue
		n0 = n0.normalized()
		for j: int in range(3):
			var sum := Vector3.ZERO
			var all := Vector3.ZERO
			for q: Vector3 in at[Vector3i((tris[i + j] * 500.0).round())]:
				if q.length_squared() < 1e-14:
					continue
				all += q.normalized()
				if q.normalized().dot(n0) >= lim:
					sum += q
			all = all.normalized() if all.length_squared() > 1e-6 else n0
			st.set_color(Color(all.x * 0.5 + 0.5, all.y * 0.5 + 0.5, all.z * 0.5 + 0.5))
			st.set_normal(sum.normalized() if sum.length_squared() > 1e-14 else n0)
			st.add_vertex(tris[i + j])
	var m: ArrayMesh = st.commit()
	_mesh[key] = m
	return m


## 车削：profile 是 (半径, 高度)，从上往下写
static func lathe(profile: PackedVector2Array, sides: int = 18, crease: float = 42.0) -> ArrayMesh:
	var key: String = "L%s_%d_%d" % [profile, sides, int(crease)]
	if _mesh.has(key):
		return _mesh[key]
	var t := PackedVector3Array()
	for i: int in range(profile.size() - 1):
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for s: int in range(sides):
			var u0 := Vector3(cos(TAU * s / sides), 0, sin(TAU * s / sides))
			var u1 := Vector3(cos(TAU * (s + 1) / sides), 0, sin(TAU * (s + 1) / sides))
			var a0: Vector3 = u0 * a.x + Vector3.UP * a.y
			var a1: Vector3 = u1 * a.x + Vector3.UP * a.y
			var b0: Vector3 = u0 * b.x + Vector3.UP * b.y
			var b1: Vector3 = u1 * b.x + Vector3.UP * b.y
			if a.x > 0.0005:
				t.append_array([a0, b1, a1])
			if b.x > 0.0005:
				t.append_array([a0, b0, b1])
	return solid(key, t, crease)


static func tube(r_top: float, r_low: float, h: float, sides: int = 14) -> ArrayMesh:
	return lathe(PackedVector2Array([Vector2(0, h * 0.5), Vector2(r_top, h * 0.5), Vector2(r_low, -h * 0.5), Vector2(0, -h * 0.5)]), sides)


static func ball(r: float, tall: float = 1.0, sides: int = 16) -> ArrayMesh:
	var p := PackedVector2Array()
	var n: int = maxi(6, sides / 2)
	for i: int in range(n + 1):
		var a: float = PI * i / n
		p.append(Vector2(r * sin(a), r * cos(a) * tall))
	return lathe(p, sides, 80.0)


## 平面图形拉出厚度，正面朝 +Z；多边形写成顺时针或逆时针都行
static func extrude(poly: PackedVector2Array, depth: float) -> ArrayMesh:
	var key: String = "E%s_%.2f" % [poly, depth]
	if _mesh.has(key):
		return _mesh[key]
	var pts: PackedVector2Array = poly.duplicate()
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	var t := PackedVector3Array()
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var z: float = depth * 0.5
	for i: int in range(0, idx.size(), 3):
		var a: Vector2 = pts[idx[i]]
		var b: Vector2 = pts[idx[i + 1]]
		var c: Vector2 = pts[idx[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var q: Vector2 = b
			b = c
			c = q
		t.append_array([Vector3(a.x, a.y, z), Vector3(c.x, c.y, z), Vector3(b.x, b.y, z)])
		t.append_array([Vector3(a.x, a.y, -z), Vector3(b.x, b.y, -z), Vector3(c.x, c.y, -z)])
	for i: int in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		t.append_array([Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, -z)])
		t.append_array([Vector3(a.x, a.y, z), Vector3(b.x, b.y, -z), Vector3(a.x, a.y, -z)])
	return solid(key, t, 30.0)


static func box(w: float, h: float, d: float, cut: float = 0.0) -> ArrayMesh:
	var x: float = w * 0.5
	var y: float = h * 0.5
	var c: float = minf(cut, minf(x, y) * 0.9)
	if c <= 0.001:
		return extrude(PackedVector2Array([Vector2(-x, -y), Vector2(x, -y), Vector2(x, y), Vector2(-x, y)]), d)
	return extrude(PackedVector2Array([Vector2(-x + c, -y), Vector2(x - c, -y), Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y), Vector2(-x + c, y), Vector2(-x, y - c), Vector2(-x, -y + c)]), d)


## 细管子连在两点之间（腿、线、触手）：mi 用 tube(r, r, 1) 的网格
static func link(mi: Node3D, a: Vector3, b: Vector3, thick: float = 1.0) -> void:
	var v: Vector3 = b - a
	var l: float = maxf(v.length(), 0.01)
	var y: Vector3 = v / l
	var x: Vector3 = y.cross(Vector3.BACK)
	x = x.normalized() if x.length_squared() > 1e-5 else Vector3.RIGHT
	mi.transform = Transform3D(Basis(x * thick, y * l, x.cross(y) * thick), (a + b) * 0.5)


static func text(s: String, tall: float, col: Color, halo: Color = Color.TRANSPARENT, order: int = 6) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = P5Theme.heavy_font()
	l.font_size = 160
	l.pixel_size = tall / 200.0
	l.modulate = col
	l.outline_size = 0 if halo.a <= 0.0 else 34
	l.outline_modulate = halo
	l.shaded = false
	l.double_sided = false
	l.line_spacing = -34.0
	l.render_priority = order
	l.outline_render_priority = order - 1
	return l


## 贴地的一大块，自己写着色器用
static func floor_quad(shader: Shader, size: Vector2, order: int, to: Node, at: Vector3) -> ShaderMaterial:
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = order
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	mi.global_position = at
	m.set_meta("node", mi)
	return m


## 新声音还没做好时先用旧的顶着
static func snd(id: String, alt: String, vol: float = 0.0, pitch: float = 1.0) -> void:
	if SFX.has_sound(id): # 专属声音本来就是按这一招调好的（还跟着音乐的调），音量音高只留一点点变化
		SFX.play(id, clampf(vol, -6.0, 3.0) * 0.4, 1.0 + (pitch - 1.0) * 0.12)
	else:
		SFX.play(alt, vol, pitch)

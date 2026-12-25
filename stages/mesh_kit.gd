class_name MeshKit
extends RefCounted
## 用代码捏模型的小工具：所有零件并进同一个网格，颜色存在顶点上，一棵树只画一次。

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _init(seed_val: int = 1) -> void:
	rng.seed = seed_val
	_noise.seed = seed_val
	_noise.frequency = 1.0


func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func material(unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## 三角形：绕向按法线自动摆正
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		_v.append_array([a, c, b])
		_n.append_array([na, nc, nb])
		_c.append_array([ca, cc, cb])
	else:
		_v.append_array([a, b, c])
		_n.append_array([na, nb, nc])
		_c.append_array([ca, cb, cc])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	tri(a, b, c, n, n, n, col, col, col)
	tri(a, c, d, n, n, n, col, col, col)


## 团块：球面加起伏。flat = 切面石头感，lo/hi 从下到上渐变
func blob(at: Vector3, r: Vector3, lo: Color, hi: Color, bump: float = 0.12, freq: float = 1.6, seg: int = 12, flat: bool = false) -> void:
	var rings: int = maxi(3, seg / 2)
	var off := Vector3(rng.randf(), rng.randf(), rng.randf()) * 50.0
	var p: Array = []
	for j: int in range(rings + 1):
		var row: Array = []
		var th: float = PI * j / rings
		for i: int in range(seg):
			var ph: float = TAU * (i + (0.5 if j % 2 == 1 else 0.0)) / seg
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var k: float = 1.0 + bump * _noise.get_noise_3dv(d * freq + off) * 2.0
			row.append([at + d * r * k, (d / r).normalized(), lo.lerp(hi, clampf(d.y * 0.5 + 0.5 + _noise.get_noise_3dv(d * 3.0 + off) * 0.18, 0.0, 1.0))])
		p.append(row)
	for j: int in range(rings):
		for i: int in range(seg):
			var q: Array = [p[j][i], p[j][(i + 1) % seg], p[j + 1][i], p[j + 1][(i + 1) % seg]]
			var ts: Array = [[0, 1, 2], [1, 3, 2]] if j % 2 == 0 else [[0, 1, 3], [0, 3, 2]]
			for t: Array in ts:
				var a: Array = q[t[0]]
				var b: Array = q[t[1]]
				var c: Array = q[t[2]]
				if flat:
					var fn: Vector3 = (b[0] - a[0]).cross(c[0] - a[0])
					if fn.length_squared() < 0.0000001:
						continue
					fn = fn.normalized()
					if fn.dot(a[1] + b[1] + c[1]) < 0.0:
						fn = -fn
					var fc: Color = lo.lerp(hi, clampf(fn.y * 0.5 + 0.5 + rng.randf_range(-0.08, 0.08), 0.0, 1.0))
					tri(a[0], b[0], c[0], fn, fn, fn, fc, fc, fc)
				else:
					tri(a[0], b[0], c[0], a[1], b[1], c[1], a[2], b[2], c[2])


## 沿一串点拉管子：树干、枝条、灯杆
func tube(pts: Array, radii: Array, c0: Color, c1: Color, seg: int = 7, capped: bool = true) -> void:
	var prev: Array = []
	var side := Vector3.RIGHT
	for i: int in range(pts.size()):
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		side = (side - d * side.dot(d))
		if side.length() < 0.05:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var up: Vector3 = d.cross(side)
		var ring: Array = []
		var col: Color = c0.lerp(c1, float(i) / maxi(1, pts.size() - 1))
		for k: int in range(seg):
			var a: float = TAU * k / seg
			var nn: Vector3 = side * cos(a) + up * sin(a)
			ring.append([(pts[i] as Vector3) + nn * float(radii[i]), nn, col])
		if not prev.is_empty():
			for k: int in range(seg):
				var a: Array = prev[k]
				var b: Array = prev[(k + 1) % seg]
				var e: Array = ring[k]
				var f: Array = ring[(k + 1) % seg]
				tri(a[0], b[0], e[0], a[1], b[1], e[1], a[2], b[2], e[2])
				tri(b[0], f[0], e[0], b[1], f[1], e[1], b[2], f[2], e[2])
		if capped and i == pts.size() - 1 and float(radii[i]) > 0.012:
			for k: int in range(seg):
				tri(ring[k][0], ring[(k + 1) % seg][0], pts[i], d, d, d, col, col, col)
		prev = ring


## 圆台，带上下盖
func frustum(at: Vector3, r0: float, r1: float, h: float, side: Color, top: Color, seg: int = 16, ripple: float = 0.0, waves: int = 0) -> void:
	var sl: float = (r0 - r1) / maxf(h, 0.01)
	for k: int in range(seg):
		var a: float = TAU * k / seg
		var b: float = TAU * (k + 1) / seg
		var ka: float = 1.0 + ripple * cos(a * waves)
		var kb: float = 1.0 + ripple * cos(b * waves)
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var na: Vector3 = (da + Vector3.UP * sl).normalized()
		var nb: Vector3 = (db + Vector3.UP * sl).normalized()
		var p0: Vector3 = at + da * r0 * ka
		var p1: Vector3 = at + db * r0 * kb
		var q0: Vector3 = at + da * r1 * ka + Vector3.UP * h
		var q1: Vector3 = at + db * r1 * kb + Vector3.UP * h
		var lo: Color = side.darkened(0.16)
		tri(p0, p1, q0, na, nb, na, lo, lo, side)
		tri(p1, q1, q0, nb, nb, na, lo, side, side)
		if r1 > 0.01:
			tri(q0, q1, at + Vector3.UP * h, Vector3.UP, Vector3.UP, Vector3.UP, top, top, top)


func box(at: Vector3, s: Vector3, col: Color, b: Basis = Basis.IDENTITY) -> void:
	var h: Vector3 = s * 0.5
	for ax: int in range(3):
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var w := Vector3.ZERO
			w[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o: Vector3 = n * h[ax]
			quad(at + b * (o - u - w), at + b * (o + u - w), at + b * (o + u + w), at + b * (o - u + w), b * n, col)


## 一片叶子：菱形，正反各画一次，法线跟着树冠走，光照才不花
func leaf(at: Vector3, dir: Vector3, side: Vector3, n: Vector3, l: float, w: float, col: Color, tip: Color, bend: float = 0.0) -> void:
	var m: Vector3 = at + dir * l * 0.42 + Vector3.UP * bend * l * 0.25
	var e: Vector3 = at + dir * l - Vector3.UP * bend * l * 0.35
	for t: Array in [[at, m - side * w, m + side * w, col, col, tip], [m - side * w, e, m + side * w, col, tip, tip]]:
		for nn: Vector3 in [n, -n]:
			if (t[1] - t[0]).cross(t[2] - t[0]).dot(nn) > 0.0:
				_v.append_array([t[0], t[2], t[1]])
				_c.append_array([t[3], t[5], t[4]])
			else:
				_v.append_array([t[0], t[1], t[2]])
				_c.append_array([t[3], t[4], t[5]])
			_n.append_array([n, n, n])


## 在椭球表面铺叶子
func leaves(at: Vector3, r: Vector3, count: int, l: float, w: float, lo: Color, hi: Color, droop: float = 0.0) -> void:
	for i: int in range(count):
		var y: float = 1.0 - 2.0 * (i + 0.5) / count
		var a: float = i * 2.39996 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if d.y < -0.75:
			continue
		var t: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized().rotated(d, rng.randf() * TAU)
		var dir: Vector3 = (d * rng.randf_range(0.35, 0.9) + t + Vector3.DOWN * droop).normalized()
		var col: Color = lo.lerp(hi, clampf(d.y * 0.45 + 0.5 + rng.randf_range(-0.34, 0.34), 0.0, 1.0))
		leaf(at + d * r * 0.93, dir, dir.cross(d).normalized(), (d / r).normalized(), l * rng.randf_range(0.7, 1.25), w, col.darkened(0.08), col)


## 平面轮廓拉厚：b 决定朝向，轮廓在 xy 平面
func plate(pts: PackedVector2Array, depth: float, at: Vector3, b: Basis, face: Color, rim: Color) -> void:
	var ids: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	for s: float in [1.0, -1.0]:
		var n: Vector3 = b * Vector3(0, 0, s)
		for i: int in range(0, ids.size(), 3):
			var q: Array = []
			for k: int in range(3):
				q.append(at + b * Vector3(pts[ids[i + k]].x, pts[ids[i + k]].y, depth * 0.5 * s))
			tri(q[0], q[1], q[2], n, n, n, face, face, face)
	var cw: float = 1.0 if Geometry2D.is_polygon_clockwise(pts) else -1.0
	for i: int in range(pts.size()):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		var n: Vector3 = b * Vector3(-(q - p).y * cw, (q - p).x * cw, 0.0).normalized()
		var z: Vector3 = b * Vector3(0, 0, depth * 0.5)
		var p3: Vector3 = at + b * Vector3(p.x, p.y, 0)
		var q3: Vector3 = at + b * Vector3(q.x, q.y, 0)
		quad(p3 - z, q3 - z, q3 + z, p3 + z, n, rim)


static func circle(r: float, n: int = 24, squash: float = 1.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i: int in range(n):
		o.append(Vector2.from_angle(TAU * i / n) * Vector2(r, r * squash))
	return o


## 光滑的旋转体：prof 是 [半径, 高度] 一串
func lathe(at: Vector3, prof: Array, cols: Array, seg: int = 20, twist: float = 0.0, waves: int = 0, amp: float = 0.0) -> void:
	var rows: Array = []
	for j: int in range(prof.size()):
		var a: Array = prof[maxi(j - 1, 0)]
		var b: Array = prof[mini(j + 1, prof.size() - 1)]
		var sl := Vector2(float(b[1]) - float(a[1]), float(a[0]) - float(b[0])).normalized()
		var row: Array = []
		for i: int in range(seg):
			var an: float = TAU * i / seg
			var w: float = 1.0 + amp * cos(an * waves + twist * j)
			var d := Vector3(cos(an), 0, sin(an))
			var tn := Vector3(-d.z, 0, d.x) * amp * waves * sin(an * waves + twist * j)
			row.append([at + d * float(prof[j][0]) * w + Vector3.UP * float(prof[j][1]), (d * sl.x + tn * sl.x + Vector3.UP * sl.y).normalized(), (cols[mini(j, cols.size() - 1)] as Color).darkened(clampf(-(w - 1.0) * 1.6, 0.0, 0.45))])
		rows.append(row)
	for j: int in range(rows.size() - 1):
		for i: int in range(seg):
			var a: Array = rows[j][i]
			var b: Array = rows[j][(i + 1) % seg]
			var c: Array = rows[j + 1][i]
			var d: Array = rows[j + 1][(i + 1) % seg]
			tri(a[0], b[0], c[0], a[1], b[1], c[1], a[2], b[2], c[2])
			tri(b[0], d[0], c[0], b[1], d[1], c[1], b[2], d[2], c[2])


## 圆环管（霓虹灯管、甜甜圈）
func hoop(at: Vector3, r: float, thick: float, b: Basis, col: Color, n: int = 28, arc: float = TAU) -> void:
	var pts: Array = []
	var rs: Array = []
	for i: int in range(n + 1):
		var a: float = arc * i / n
		pts.append(at + b * Vector3(cos(a) * r, sin(a) * r, 0))
		rs.append(thick)
	tube(pts, rs, col, col, 6, arc < TAU)

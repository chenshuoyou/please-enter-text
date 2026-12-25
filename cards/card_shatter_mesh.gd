class_name CardShatterMesh

# 把一张矩形牌按“玻璃被敲碎”的样子切开：从敲击点放射出一圈裂纹，每一瓣再斜着断一两次。
# 所有碎片都是凸多边形，拼起来正好是整张牌；裂纹线就是碎片的边，所以先裂后飞能对上。


## 返回 {hit: 敲击点, pieces: Array[PackedVector2Array]}，坐标以牌中心为原点，y 朝上，顶点逆时针
static func cut(w: float, h: float) -> Dictionary:
	var hx: float = w * 0.5
	var hy: float = h * 0.5
	var hit := Vector2(randf_range(-0.22, 0.22) * w, randf_range(-0.16, 0.22) * h)
	var rect := PackedVector2Array([Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)])
	var rays: int = randi_range(9, 11)
	var angs: Array[float] = []
	var base: float = randf() * TAU
	for i: int in range(rays):
		angs.append(base + (float(i) + randf_range(-0.34, 0.34)) * TAU / float(rays))
	var pieces: Array[PackedVector2Array] = []
	for i: int in range(rays):
		var d0 := Vector2.from_angle(angs[i])
		var d1 := Vector2.from_angle(angs[(i + 1) % rays])
		var wedge: PackedVector2Array = _clip(_clip(rect, hit, d0.orthogonal() * -1.0), hit, d1.orthogonal())
		if wedge.size() < 3:
			continue
		# 每瓣在离敲击点不同远近处斜着断开；近处断得碎，远处留大块
		var mid := (d0 + d1).normalized()
		var reach: float = 0.0
		for p: Vector2 in wedge:
			reach = maxf(reach, (p - hit).dot(mid))
		var rest: PackedVector2Array = wedge
		var at: float = randf_range(0.14, 0.34) * reach
		while at < reach * 0.82:
			var nrm: Vector2 = mid.rotated(randf_range(-0.75, 0.75))
			var inner: PackedVector2Array = _clip(rest, hit + mid * at, -nrm)
			var outer: PackedVector2Array = _clip(rest, hit + mid * at, nrm)
			if inner.size() < 3 or outer.size() < 3 or _area(inner) < 0.004 * w * h or _area(outer) < 0.008 * w * h:
				break
			pieces.append(inner)
			rest = outer
			at += randf_range(0.34, 0.62) * reach
		pieces.append(rest)
	return {"hit": hit, "pieces": pieces}


# 保留 (p - origin)·nrm >= 0 的一侧
static func _clip(poly: PackedVector2Array, origin: Vector2, nrm: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var da: float = (a - origin).dot(nrm)
		var db: float = (b - origin).dot(nrm)
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


static func _area(poly: PackedVector2Array) -> float:
	var s: float = 0.0
	for i: int in range(poly.size()):
		s += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(s) * 0.5


static func centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p: Vector2 in poly:
		c += p
	return c / float(poly.size())


## 有厚度的碎片。三个面组：0 牌面 1 牌背 2 断口
static func build_piece(poly: PackedVector2Array, w: float, h: float, thick: float) -> ArrayMesh:
	var c: Vector2 = centroid(poly)
	var n: int = poly.size()
	var hz: float = thick * 0.5
	var mesh := ArrayMesh.new()
	for side: int in range(2):
		var v := PackedVector3Array()
		var nm := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for p: Vector2 in poly:
			v.append(Vector3(p.x - c.x, p.y - c.y, hz if side == 0 else -hz))
			nm.append(Vector3(0.0, 0.0, 1.0 if side == 0 else -1.0))
			var u: float = p.x / w + 0.5
			uv.append(Vector2(u if side == 0 else 1.0 - u, 0.5 - p.y / h))
		for i: int in range(1, n - 1):
			idx.append_array(PackedInt32Array([0, i + 1, i]) if side == 0 else PackedInt32Array([0, i, i + 1]))
		_commit(mesh, v, nm, uv, idx)
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var su := PackedVector2Array()
	var si := PackedInt32Array()
	for i: int in range(n):
		var a: Vector2 = poly[i] - c
		var b: Vector2 = poly[(i + 1) % n] - c
		var out_n := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized()
		var k: int = sv.size()
		sv.append_array(PackedVector3Array([Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, -hz)]))
		for _j: int in range(4):
			sn.append(out_n)
			su.append(Vector2.ZERO)
		si.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	_commit(mesh, sv, sn, su, si)
	return mesh


## 裂纹线：沿碎片的内边铺细长条，UV.x = 离敲击点多远（0..1），着色器按它一路裂出去
static func build_cracks(pieces: Array[PackedVector2Array], hit: Vector2, w: float, h: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var far: float = Vector2(w, h).length() * 0.62
	for poly: PackedVector2Array in pieces:
		for i: int in range(poly.size()):
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % poly.size()]
			var m: Vector2 = (a + b) * 0.5
			if absf(m.x) > w * 0.498 or absf(m.y) > h * 0.498:
				continue # 牌的外框不算裂纹
			var side: Vector2 = (b - a).normalized().orthogonal()
			var k: int = v.size()
			for p: Vector2 in [a, b]:
				var t: float = clampf(p.distance_to(hit) / far, 0.0, 1.0)
				var hw: float = lerpf(0.013, 0.005, t)
				for s: float in [1.0, -1.0]:
					v.append(Vector3(p.x + side.x * hw * s, p.y + side.y * hw * s, 0.0))
					nm.append(Vector3(0.0, 0.0, 1.0))
					uv.append(Vector2(t, 0.0))
			idx.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))
	var mesh := ArrayMesh.new()
	_commit(mesh, v, nm, uv, idx)
	return mesh


static func _commit(mesh: ArrayMesh, v: PackedVector3Array, nm: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> void:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

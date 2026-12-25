class_name ChalkFx
## 圆规死神的特效零件：画出来的粉笔圆、冲起来的粉墙、三角板、大黑板擦。启动参数 --fx-old 换回旧的。

const RING: Shader = preload("res://fx/chalk/ring.gdshader")
const WALL: Shader = preload("res://fx/chalk/wall.gdshader")
const CHALK := Color("#f4f6ee")
static var _tube: ArrayMesh
static var _square: ArrayMesh


static func _mi(parent: Node3D, mesh: Mesh, shader: Shader, priority: int) -> MeshInstance3D:
	return FilmFx._mi(parent, mesh, shader, priority)


## draw 秒里绕一圈画出来（正好当预告），再 hold 秒后擦掉
static func circle(parent: Node3D, at: Vector3, r: float, draw: float, hold: float, col: Color = CHALK) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * (r + 0.5) * 2.0
	var mi: MeshInstance3D = _mi(parent, pm, RING, 3)
	mi.global_position = Vector3(at.x, 0.09, at.z)
	var a0: float = randf() * TAU
	for q: Array in [["size", r + 0.5], ["r", r], ["draw", 0.0], ["start", a0], ["chalk", col]]:
		FilmFx._p(mi, q[0], q[1])
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: FilmFx._p(mi, "draw", k), 0.0, 1.001, draw).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(hold)
	tw.tween_method(func(k: float) -> void: FilmFx._p(mi, "erase", k), 0.0, 1.0, 0.35)
	tw.tween_callback(mi.queue_free)


## 沿半径 r 的圆冲起来一圈墙
static func wall(parent: Node3D, at: Vector3, r: float, height: float, sec: float = 0.4, main: Color = CHALK, deep: Color = Color("#9eb3a8")) -> void:
	if _tube == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(64):
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (i + int(q[0])) / 64.0
				var v: float = float(q[1])
				st.set_uv(Vector2(float(i + int(q[0])) / 64.0, 1.0 - v))
				st.add_vertex(Vector3(cos(a) * (1.0 + 0.10 * v), v, sin(a) * (1.0 + 0.10 * v)))
		_tube = st.commit()
	var mi: MeshInstance3D = _mi(parent, _tube, WALL, 5)
	mi.global_position = Vector3(at.x, 0.05, at.z)
	mi.scale = Vector3(r, height * 0.3, r)
	FilmFx._p(mi, "main", main)
	FilmFx._p(mi, "deep", deep)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r * 1.05, height, r * 1.05), sec * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tw.tween_method(func(k: float) -> void: FilmFx._p(mi, "k", k), 0.0, 1.0, sec)
	tw.chain().tween_callback(mi.queue_free)


## 中间镂空的三角板，平躺着，有厚度
static func set_square(size: float, col: Color) -> Node3D:
	if _square == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var o: Array[Vector2] = [Vector2(-0.62, -0.62), Vector2(-0.62, 0.92), Vector2(0.92, -0.62)]
		var h: Array[Vector2] = [Vector2(-0.36, -0.36), Vector2(-0.36, 0.30), Vector2(0.30, -0.36)]
		var t: float = 0.10
		var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
			for v: Vector3 in [a, b, c, a, c, d]:
				st.set_normal(n)
				st.set_color(Color.WHITE)
				st.add_vertex(v)
		for i: int in range(3):
			var j: int = (i + 1) % 3
			var A := Vector3(o[i].x, t, o[i].y)
			var B := Vector3(o[j].x, t, o[j].y)
			var C := Vector3(h[j].x, t, h[j].y)
			var D := Vector3(h[i].x, t, h[i].y)
			var dn := Vector3(0, -2.0 * t, 0)
			quad.call(A, D, C, B, Vector3.UP)
			quad.call(A + dn, B + dn, C + dn, D + dn, Vector3.DOWN)
			quad.call(A, B, B + dn, A + dn, (B - A).cross(Vector3.UP).normalized() * -1.0)
			quad.call(D, D + dn, C + dn, C, (B - A).cross(Vector3.UP).normalized())
		_square = st.commit()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _square
	var m: ShaderMaterial = ChunkBurst.toon(0.0, 2.4, col)
	mi.material_override = m
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


## 大黑板擦：上面木头、下面毛毡
static func eraser(size: Vector3) -> Node3D:
	var root := Node3D.new()
	for q: Array in [[0.45, 0.28, Color("#2c3532")], [0.55, -0.22, Color("#f3e3ac")]]:
		var b := BoxMesh.new()
		b.size = Vector3(size.x, size.y * float(q[0]), size.z)
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.material_override = ChunkBurst.toon(0.0, 2.6, q[2])
		mi.position.y = size.y * float(q[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## 镰刀挥过去的弧光：粉笔颗粒、从高往低劈
static func slash(parent: Node3D, at: Vector3, dir: Vector3, radius: float, side: float) -> void:
	var s := SlashArc.new()
	parent.add_child(s)
	var yaw: float = atan2(-dir.x, -dir.z)
	var show := func(k: float) -> void:
		s.update_arc("slash_heavy", k, radius, yaw, side, false, "sledgehammer")
		s.global_position = at + Vector3.UP * 0.9
	show.call(0.0)
	s.tint(Color("#dfe6dc"), Color("#ffffff"), 1.0)
	var tw: Tween = s.create_tween()
	tw.tween_method(show, 0.0, 1.0, 0.34)
	tw.tween_callback(s.queue_free)


## 镰刀：长柄沿 +Z（刀头在 +Z 端），刀刃往 +X 弯出去；长 1
static func scythe() -> Node3D:
	var root := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.022
	c.bottom_radius = 0.022
	c.height = 1.0
	c.radial_segments = 8
	var pole := MeshInstance3D.new()
	pole.mesh = c
	pole.rotation.x = PI * 0.5
	pole.material_override = ChunkBurst.toon(0.0, 2.4, Color("#e9ebe4"))
	root.add_child(pole)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i: int in range(13):
		var u: float = i / 12.0
		var mid := Vector2(0.50 * u, 0.47 - 0.34 * u * u)
		var w: float = 0.075 * (1.0 - u) + 0.004
		var n := Vector2(0.68 * u, 1.0).normalized()
		pts.append([mid + n * w * 0.6, mid - n * w])
	for i: int in range(12):
		for side: float in [1.0, -1.0]:
			var a: Vector2 = pts[i][0]
			var b: Vector2 = pts[i + 1][0]
			var d: Vector2 = pts[i + 1][1]
			var e: Vector2 = pts[i][1]
			var y: float = 0.010 * side
			var v: Array[Vector3] = [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(d.x, y, d.y), Vector3(e.x, y, e.y)]
			for id: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(Vector3(0, side, 0))
				st.set_color(Color.WHITE)
				st.add_vertex(v[id])
	var blade := MeshInstance3D.new()
	blade.mesh = st.commit()
	blade.material_override = ChunkBurst.toon(0.0, 2.4, Color("#f4f6ee"))
	root.add_child(blade)
	for q: Node in root.get_children():
		(q as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

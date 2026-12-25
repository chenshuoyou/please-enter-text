class_name PencilFx
## 石膏大卫的特效零件：立体铅笔、铅笔排线、戳刺锥、素描几何体。启动参数 --fx-old 换回旧的。

const GRAPHITE: Shader = preload("res://fx/pencil/graphite.gdshader")
const THRUST: Shader = preload("res://fx/pencil/thrust.gdshader")
const PLASTER: Array = [Color("#f3efe5"), Color("#e4ded0"), Color("#cfc8b9")]
static var _pencil: ArrayMesh
static var _cone: ArrayMesh


## 六棱铅笔，长 1，笔尖朝 +Z，手握在原点（笔身中间偏后）
static func pencil(length: float) -> MeshInstance3D:
	if _pencil == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# z, 半径, 颜色（到下一段为止）
		var seg: Array = [[-0.50, 0.050, Color("#e88f97")], [-0.42, 0.052, Color("#a9adb2")], [-0.39, 0.058, Color("#cfd2d6")], [-0.36, 0.052, Color("#a9adb2")], [-0.33, 0.055, Color("#f2c21a")], [0.30, 0.055, Color("#e9c79a")], [0.44, 0.016, Color("#33343a")], [0.50, 0.0, Color.BLACK]]
		for i: int in range(seg.size() - 1):
			var a: Array = seg[i]
			var b: Array = seg[i + 1]
			for k: int in range(6):
				var c0 := Vector2.from_angle(TAU * k / 6.0)
				var c1 := Vector2.from_angle(TAU * (k + 1) / 6.0)
				var q: Array[Vector3] = [Vector3(c0.x * a[1], c0.y * a[1], a[0]), Vector3(c1.x * a[1], c1.y * a[1], a[0]), Vector3(c1.x * b[1], c1.y * b[1], b[0]), Vector3(c0.x * b[1], c0.y * b[1], b[0])]
				var n := Vector3(c0.x + c1.x, c0.y + c1.y, 0.0).normalized()
				# 木头和黄漆交界做成锯齿：棱上长一点
				var col: Color = a[2]
				if i == 4:
					col = col.darkened(0.14 * (k % 2))
				for id: int in [0, 2, 1, 0, 3, 2]:
					st.set_color(col)
					st.set_normal(n)
					st.add_vertex(q[id])
		for k: int in range(6): # 橡皮头封口
			for id: Variant in [null, k, k + 1]:
				var p := Vector2.ZERO if id == null else Vector2.from_angle(TAU * int(id) / 6.0) * 0.05
				st.set_color(Color("#e88f97"))
				st.set_normal(Vector3.BACK * -1.0)
				st.add_vertex(Vector3(p.x, p.y, -0.50))
		_pencil = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _pencil
	var m: ShaderMaterial = ChunkBurst.toon(0.0, 2.6)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(length * 1.15, length * 1.15, length)
	return mi


## 贴地画一组铅笔线：draw 秒画完，停 hold 秒，再被擦掉
static func lines(parent: Node3D, from: Vector3, dir: Vector3, length: float, width: float, count: int, draw: float, hold: float, heavy: float = 1.0, col: Color = Color("#212129")) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, length)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GRAPHITE
	m.render_priority = 1
	m.set_shader_parameter("size", Vector2(width, length))
	m.set_shader_parameter("lines", float(count))
	m.set_shader_parameter("seed", randf() * 60.0)
	m.set_shader_parameter("heavy", heavy)
	m.set_shader_parameter("lead", col)
	m.set_shader_parameter("draw", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(from.x, 0.06, from.z) + dir * length * 0.5
	mi.rotation.y = atan2(-dir.x, -dir.z)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("draw", k), 0.0, 1.0, draw)
	tw.tween_interval(hold)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("erase", k), 0.0, 1.0, 0.45)
	tw.tween_callback(mi.queue_free)


## 一支铅笔贴着地冲过去，后面留下一组线
static func swipe(parent: Node3D, from: Vector3, dir: Vector3, length: float, width: float, count: int, sec: float, hold: float) -> void:
	lines(parent, from, dir, length, width, count, sec, hold)
	var p: MeshInstance3D = pencil(4.2)
	parent.add_child(p)
	p.global_position = Vector3(from.x, 1.5, from.z)
	p.rotation = Vector3(0.62, atan2(dir.x, dir.z), 0.0) # 笔尖朝前下方
	var tw: Tween = p.create_tween()
	tw.tween_property(p, "global_position", Vector3(from.x, 1.5, from.z) + dir * (length - 1.0), sec)
	tw.tween_property(p, "scale", Vector3.ONE * 0.01, 0.08)
	tw.tween_callback(p.queue_free)


## 戳刺：一个细长的速度锥
static func thrust(parent: Node3D, from: Vector3, dir: Vector3, length: float, radius: float) -> void:
	if _cone == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in range(28):
			for r: int in range(6):
				for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var u: float = float(k + int(q[0])) / 28.0
					var v: float = float(r + int(q[1])) / 6.0
					var rr: float = pow(1.0 - v, 0.7)
					st.set_uv(Vector2(u, v))
					st.add_vertex(Vector3(cos(TAU * u) * rr, sin(TAU * u) * rr, v))
		_cone = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _cone
	var m := ShaderMaterial.new()
	m.shader = THRUST
	m.render_priority = 5
	m.set_shader_parameter("seed", randf() * 30.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = from + Vector3.UP * 1.1
	mi.rotation.y = atan2(dir.x, dir.z)
	mi.scale = Vector3(radius, radius, length * 0.55)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "global_position", mi.global_position + dir * length * 0.45, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 0.0, 1.0, 0.26)
	tw.chain().tween_callback(mi.queue_free)


## 素描几何体：白石膏 + 铅笔排线的暗面 + 墨线
static func solid(mesh: Mesh, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ChunkBurst.toon(0.75, 2.6, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

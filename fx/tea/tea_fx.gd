class_name TeaFx
extends RefCounted
## 冰茶哥的特效：泼出去的茶、篮球、地板上的球场线、冰块。

const SHEET: Shader = preload("res://fx/tea/sheet.gdshader")
const CREAM := Color("#fff1cf")
const ORANGE := Color("#ff7a1a")
const DARK := Color("#7a2f0c")
const DROPS: Array[Color] = [Color("#b5601a"), Color("#e08a2a"), Color("#ffd27a"), Color("#7a3a10")]


## 一片茶：half=PI 就是一整圈水冠
static func sheet(parent: Node3D, at: Vector3, dir: Vector3, half: float, radius: float, tall: float, sec: float = 0.55) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na: int = clampi(int(half * 24.0), 14, 64)
	var nr: int = 10
	for i: int in range(na):
		for j: int in range(nr):
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = float(i + q.x) / na
				var ang: float = lerpf(-half, half, u)
				st.set_uv(Vector2(u, float(j + q.y) / nr))
				st.set_normal(Vector3(sin(ang), 0, cos(ang)))
				st.add_vertex(Vector3(sin(ang), 0, cos(ang)))
	var m := ShaderMaterial.new()
	m.shader = SHEET
	m.render_priority = 5
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("tongues", maxf(half * 6.0, 4.0))
	m.set_shader_parameter("seed", randf() * 9.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-radius, -1, -radius), Vector3(radius * 2.0, tall + 3.0, radius * 2.0))
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, FX.sample_ground_y(at, at.y), at.z)
	mi.rotation.y = atan2(dir.x, dir.z)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("front", k), 0.12, 1.0, sec * 0.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("life", k), 0.0, 1.0, sec * 0.64).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


static func splash(parent: Node3D, at: Vector3, n: int, speed: float = 5.0, lean: Vector3 = Vector3.ZERO) -> void:
	ChunkBurst.burst(parent, at, n, DROPS, 0.20, speed, 7.5, 0.3, 0.7, 0.0, lean)


static func ball(r: float) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 28
	s.rings = 16
	var mi := MeshInstance3D.new()
	mi.mesh = s
	var m := ShaderMaterial.new()
	m.shader = preload("res://player/hero3d/toon_tex.gdshader")
	m.set_shader_parameter("tex", SkillFadeaway.get_basketball_texture())
	m.set_shader_parameter("skin_flat", 0.0)
	var l := ShaderMaterial.new()
	l.shader = preload("res://player/hero3d/line_tex.gdshader")
	l.set_shader_parameter("use_width", 0.0)
	l.set_shader_parameter("px", 2.4)
	m.next_pass = l
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func ice(size: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._bx(Vector3.ONE * size), Transform3D.IDENTITY, Color("#a9e2ff"))
	for s: Vector3 in [Vector3(0.24, 0.51, 0.18), Vector3(-0.51, 0.2, 0.22), Vector3(0.2, 0.22, 0.51)]: # 几块反光
		OldMoves._part(st, OldMoves._bx(Vector3(0.36, 0.36, 0.36) * size * (Vector3.ONE - Vector3(absf(s.x) if absf(s.x) > 0.4 else 0.0, absf(s.y) if absf(s.y) > 0.4 else 0.0, absf(s.z) if absf(s.z) > 0.4 else 0.0) * 1.9)), Transform3D(Basis.IDENTITY, s * size), Color("#f2fcff"))
	var root := Node3D.new()
	root.add_child(OldMoves._solid(st, 2.2))
	return root


## 地板上的球场线：以 at 为圆心的一圈，加一条罚球区的框
static func court(parent: Node3D, at: Vector3, r: float, dir: Vector3, hold: float, col: Color = Color("#ff7a1a")) -> Node3D:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = 0.09
	for i: int in range(64):
		for q: Vector2 in [Vector2(0, -w), Vector2(1, -w), Vector2(1, w), Vector2(0, -w), Vector2(1, w), Vector2(0, w)]:
			var a: float = TAU * (i + q.x) / 64.0
			im.surface_set_color(col)
			im.surface_add_vertex(Vector3(cos(a), 0, sin(a)) * (r + q.y))
	for l: Array in [[Vector2(-r * 0.5, -r * 1.25), Vector2(-r * 0.5, r * 0.2)], [Vector2(r * 0.5, -r * 1.25), Vector2(r * 0.5, r * 0.2)], [Vector2(-r * 0.5, r * 0.2), Vector2(r * 0.5, r * 0.2)], [Vector2(-r * 1.3, -r * 1.25), Vector2(r * 1.3, -r * 1.25)]]:
		var p: Vector2 = l[0]
		var e: Vector2 = l[1]
		var n: Vector2 = (e - p).normalized().orthogonal() * w
		for q: Vector2 in [p - n, e - n, e + n, p - n, e + n, p + n]:
			im.surface_set_color(col)
			im.surface_add_vertex(Vector3(q.x, 0, q.y))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m: StandardMaterial3D = TearFx._paint(0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, FX.sample_ground_y(at, at.y) + 0.052, at.z)
	mi.rotation.y = atan2(dir.x, dir.z)
	mi.scale = Vector3(0.4, 1, 0.4)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(mi.queue_free)
	return mi

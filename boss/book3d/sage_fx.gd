class_name SageFx
extends RefCounted
## 课本里的人用的特效：立体公式字、公式法阵、地面大招、漫天书页、斜塔。颜色跟着每位智者走。

const CIRCLE: Shader = preload("res://boss/book3d/circle.gdshader")
const SPELL: Shader = preload("res://boss/book3d/spell.gdshader")
const PAPER: Shader = preload("res://boss/book3d/paper.gdshader")
const CREAM := Color("#faf5e8")
static var _glyphs: Dictionary = {}


static func layer() -> Node3D:
	return FX.get_vfx_layer()


static func ground(at: Vector3, lift: float = 0.05) -> Vector3:
	return Vector3(at.x, FX.sample_ground_y(at, Tuning.BLOCK_ROAD_Y) + lift, at.z)


## 有厚度的公式字（1 米高），带描边。同一个字只算一次网格
static func glyph(text: String, col: Color, size: float = 1.0, depth: float = 0.22, px: float = 3.0) -> MeshInstance3D:
	if not _glyphs.has(text):
		_glyphs[text] = _glyph_mesh(text, depth)
	var mi := MeshInstance3D.new()
	mi.mesh = _glyphs[text]
	mi.material_override = ChunkBurst.toon(0.0, px, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size
	return mi


static func _glyph_mesh(text: String, depth: float) -> ArrayMesh:
	const EM := 1.2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = 0.0
	for ch: String in text:
		w += float((GlyphData.DATA.get(ch, [0.5]) as Array)[0])
	var x: float = -w * 0.5
	for ch: String in text:
		var g: Array = GlyphData.DATA.get(ch, [0.5, [], [], []])
		var v: Array = g[1]
		var at := func(i: int, z: float) -> Vector3: return Vector3((x + float(v[i * 2])) * EM, (float(v[i * 2 + 1]) - 0.36) * EM, z)
		st.set_color(Color.WHITE)
		st.set_normal(Vector3.BACK)
		for i: int in (g[2] as Array):
			st.add_vertex(at.call(i, depth * 0.5))
		st.set_color(Color(0.62, 0.62, 0.62))
		var e: Array = g[3]
		for i: int in range(0, e.size(), 2):
			var a: Vector3 = at.call(int(e[i]), depth * 0.5)
			var b: Vector3 = at.call(int(e[i + 1]), depth * 0.5)
			var back := Vector3(0, 0, -depth)
			st.set_normal(Vector3(a.y - b.y, b.x - a.x, 0).normalized())
			for p: Vector3 in [a, a + back, b + back, a, b + back, b]:
				st.add_vertex(p)
		x += float(g[0])
	return st.commit()


## 朝着镜头立着的角度（镜头固定从南边 58° 往下看）
static func face_cam(yaw: float = 0.0) -> Basis:
	return Basis(Vector3.RIGHT, -0.86) * Basis(Vector3.UP, yaw)


static func toon_mesh(mesh: Mesh, col: Color, px: float = 2.4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ChunkBurst.toon(0.0, px, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box(size: Vector3, col: Color, px: float = 2.4) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return toon_mesh(b, col, px)


static func ball(r: float, col: Color, px: float = 2.4) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 12
	return toon_mesh(s, col, px)


static func _plate(r: float, m: ShaderMaterial, prio: int) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * r * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	m.render_priority = prio
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 公式法阵：hold 秒后淡掉；hold < 0 就一直在，由外面 circle_out
static func circle(parent: Node3D, sid: String, r: float, hold: float, draw: float = 0.35) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = CIRCLE
	m.set_shader_parameter("tex", load("res://boss/book3d/circle_%s.png" % sid))
	m.set_shader_parameter("tint", Color((SageRig.SPEC[sid] as Dictionary)["accent"] as String))
	m.set_shader_parameter("draw", 0.0)
	m.set_shader_parameter("fade", 1.0)
	var mi: MeshInstance3D = _plate(r, m, 1)
	parent.add_child(mi)
	mi.scale = Vector3(0.55, 1, 0.55)
	var tw: Tween = mi.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("draw", k), 0.0, 1.0, draw)
	tw.tween_property(mi, "scale", Vector3.ONE, draw * 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hold >= 0.0:
		circle_out(mi, hold)
	return mi


static func circle_out(mi: MeshInstance3D, wait: float = 0.0, sec: float = 0.3) -> void:
	if not is_instance_valid(mi):
		return
	var m: ShaderMaterial = mi.material_override as ShaderMaterial
	var tw: Tween = mi.create_tween()
	if wait > 0.0:
		tw.tween_interval(wait)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, sec)
	tw.tween_callback(mi.queue_free)


## 地面大招的圆盘（mode 看 spell.gdshader），进度由调用的人推
static func spell(parent: Node3D, mode: int, r: float, col: Color, deep: Color = Color("#1c1526"), prio: int = 2) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = SPELL
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("deep", deep)
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("fade", 1.0)
	m.set_shader_parameter("k", 0.0)
	var mi: MeshInstance3D = _plate(r, m, prio)
	parent.add_child(mi)
	return mi


static func setp(mi: MeshInstance3D, key: String, v: Variant) -> void:
	if is_instance_valid(mi):
		(mi.material_override as ShaderMaterial).set_shader_parameter(key, v)


static func run(mi: MeshInstance3D, key: String, a: float, b: float, sec: float, kill: bool = false, wait: float = 0.0) -> void:
	var m: ShaderMaterial = mi.material_override as ShaderMaterial
	var tw: Tween = mi.create_tween()
	if wait > 0.0:
		tw.tween_interval(wait)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter(key, k), a, b, sec)
	if kill:
		tw.tween_callback(mi.queue_free)


## 一圈冲击波
static func shock(at: Vector3, r: float, col: Color, sec: float = 0.45) -> void:
	var mi: MeshInstance3D = spell(layer(), 4, r, col)
	mi.global_position = ground(at, 0.07)
	run(mi, "k", 0.05, 1.0, sec, true)


## 抡出去的一道弧：half 半角，sign 往哪边抡
static func swoosh(at: Vector3, dir: Vector3, r: float, half: float, side: float, col: Color, y: float = 1.1, sec: float = 0.16) -> void:
	var mi: MeshInstance3D = spell(layer(), 0, r, col, col.darkened(0.35), 6)
	mi.global_position = at + Vector3.UP * y
	mi.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis.from_scale(Vector3(side, 1, 1))
	setp(mi, "half_ang", half)
	setp(mi, "inner", 0.46)
	run(mi, "k", 0.0, 1.0, sec)
	run(mi, "fade", 1.0, 0.0, 0.16, true, sec)


## 一个躺在地上的立体积分号：根在原点，朝 +Z 伸出去 len 米。中间粗、两头卷起来收成圆点
static func integral(length: float, col: Color) -> MeshInstance3D:
	var r: float = length * 0.115
	var pts: Array[Vector2] = []
	for i: int in range(11):
		var a: float = deg_to_rad(lerpf(195.0, 360.0, i / 10.0))
		pts.append(Vector2(-r + cos(a) * r, r + sin(a) * r))
	for i: int in range(1, 8):
		var t: float = i / 8.0
		pts.append(Vector2(0.0, lerpf(r, length - r, t)))
	for i: int in range(11):
		var a: float = deg_to_rad(lerpf(180.0, 15.0, i / 10.0))
		pts.append(Vector2(r + cos(a) * r, length - r + sin(a) * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = pts.size()
	var lft: Array[Vector3] = []
	var rgt: Array[Vector3] = []
	for i: int in range(n):
		var d: Vector2 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var w: float = length * (0.022 + 0.040 * pow(sin(PI * i / float(n - 1)), 1.4))
		var o: Vector2 = Vector2(-d.y, d.x) * w
		lft.append(Vector3(pts[i].x + o.x, 0, pts[i].y + o.y))
		rgt.append(Vector3(pts[i].x - o.x, 0, pts[i].y - o.y))
	var h: float = length * 0.030
	var up := Vector3.UP * h
	var hi: Color = col.lerp(Color.WHITE, 0.55)
	for i: int in range(n - 1): # 顶面中间起一道棱，刀刃一样
		var m0: Vector3 = (lft[i] + rgt[i]) * 0.5 + up * 1.9
		var m1: Vector3 = (lft[i + 1] + rgt[i + 1]) * 0.5 + up * 1.9
		for q: Array in [[lft[i], lft[i + 1], m1, m0, hi], [m0, m1, rgt[i + 1], rgt[i], col], [rgt[i], rgt[i + 1], rgt[i + 1] - up, rgt[i] - up, col.darkened(0.35)], [lft[i] - up, lft[i + 1] - up, lft[i + 1], lft[i], col.darkened(0.35)]]:
			var nn: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
			var mid: Vector3 = (lft[i] + rgt[i]) * 0.5 - up * 2.0
			var out: bool = nn.dot((q[0] as Vector3) - mid) > 0.0
			if not out:
				nn = -nn
			for k: int in ([2, 1, 0, 3, 2, 0] if out else [0, 1, 2, 0, 2, 3]): # Godot 顺时针那面才是正面
				st.set_color(q[4])
				st.set_normal(nn)
				st.add_vertex(q[k])
	for e: Vector2 in [pts[0], pts[n - 1]]:
		var b := SphereMesh.new()
		b.radius = length * 0.046
		b.height = b.radius * 2.0
		b.radial_segments = 14
		b.rings = 8
		OldMoves._part(st, b, Transform3D(Basis.from_scale(Vector3(1, 0.7, 1)), Vector3(e.x, h * 0.5, e.y)), col)
	var mi: MeshInstance3D = OldMoves._solid(st, 3.4)
	return mi


## 漫天书页
static func pages(at: Vector3, n: int, power: float = 6.0, lean: Vector3 = Vector3.ZERO, tint: Color = CREAM, up: float = 5.0) -> void:
	var l: Node3D = layer()
	if is_instance_valid(l):
		PageStorm.make(l, at, n, power, lean, tint, up)


class PageStorm extends MultiMeshInstance3D:
	var _p: PackedVector3Array
	var _v: PackedVector3Array
	var _r: PackedVector3Array
	var _s: PackedFloat32Array
	var _life: PackedFloat32Array
	var _t: float = 0.0
	var _floor: float = 0.0
	static var _quad: QuadMesh
	static var _mat: ShaderMaterial

	static func make(parent: Node3D, at: Vector3, n: int, power: float, lean: Vector3, tint: Color, up: float) -> void:
		if _quad == null:
			_quad = QuadMesh.new()
			_quad.size = Vector2(0.62, 0.84)
			_mat = ShaderMaterial.new()
			_mat.shader = SageFx.PAPER
			_mat.render_priority = 6
		var s := PageStorm.new()
		s.multimesh = MultiMesh.new()
		s.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		s.multimesh.use_colors = true
		s.multimesh.mesh = _quad
		s.multimesh.instance_count = n
		s.material_override = _mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 30, 60))
		parent.add_child(s)
		s.global_position = Vector3.ZERO
		s._floor = FX.sample_ground_y(at, Tuning.BLOCK_ROAD_Y) + 0.06
		for i: int in range(n):
			var a: float = randf() * TAU
			s._p.append(at + Vector3(cos(a), randf_range(-0.2, 0.3), sin(a)) * 0.3)
			s._v.append(Vector3(cos(a), 0, sin(a)) * power * randf_range(0.35, 1.0) + Vector3.UP * up * randf_range(0.4, 1.2) + lean * randf_range(0.6, 1.2))
			s._r.append(Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7)))
			s._s.append(randf_range(0.75, 1.3))
			s._life.append(randf_range(0.8, 1.7))
			s.multimesh.set_instance_color(i, tint if i % 4 != 0 else tint.lerp(Color("#e8d8b0"), 0.7))
		s._process(0.0)

	func _process(delta: float) -> void:
		_t += delta
		var alive: bool = false
		for i: int in range(_p.size()):
			var k: float = _t / _life[i]
			if k < 1.0:
				alive = true
				_v[i] = _v[i].lerp(Vector3(sin(_t * 4.0 + i) * 1.6, -1.7, cos(_t * 3.3 + i * 2.0) * 1.2), 1.0 - exp(-delta * 2.8)) # 纸很快就被空气托住，晃着往下飘
				_p[i] += _v[i] * delta
				_p[i].y = maxf(_p[i].y, _floor)
			var sc: float = _s[i] * clampf((1.0 - k) * 4.0, 0.0, 1.0)
			var b := Basis.from_euler(_r[i] * (0.35 + _t * 0.55) if _p[i].y > _floor + 0.01 else Vector3(-PI * 0.5, _r[i].y, 0))
			multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * maxf(sc, 0.001)), _p[i]))
		if not alive:
			queue_free()


## 伽利略的斜塔：六层小拱廊，歪着
static func tower() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: int in range(6):
		var r: float = 1.15 if f < 5 else 0.85
		var y: float = f * 1.12
		OldMoves._part(st, OldMoves._cyl(r * 0.80, r * 0.80, 1.05, 16), Transform3D(Basis.IDENTITY, Vector3(0, y + 0.52, 0)), Color("#c9b48c"))
		OldMoves._part(st, OldMoves._cyl(r * 1.06, r * 1.06, 0.16, 20), Transform3D(Basis.IDENTITY, Vector3(0, y + 1.06, 0)), Color("#fff6e0"))
		for i: int in range(10):
			var a: float = TAU * i / 10.0
			OldMoves._part(st, OldMoves._cyl(0.075, 0.075, 0.92, 6), Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, y + 0.50, sin(a) * r)), Color("#f6ead0"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.6))
	return g


## 石拱桥
static func bridge(col: Color) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(7):
		var k: float = (i - 3) / 3.0
		OldMoves._part(st, OldMoves._bx(Vector3(1.6, 0.20, 0.50)), Transform3D(Basis(Vector3.RIGHT, k * 0.42), Vector3(0, 0.34 - 0.30 * k * k, k * 1.35)), Color("#efe6d2") if i % 2 == 0 else Color("#d6cab0"))
		for s: float in [-1.0, 1.0]:
			OldMoves._part(st, OldMoves._bx(Vector3(0.14, 0.34, 0.16)), Transform3D(Basis.IDENTITY, Vector3(s * 0.80, 0.56 - 0.30 * k * k, k * 1.35)), col)
	for s: float in [-1.0, 1.0]:
		OldMoves._part(st, OldMoves._bx(Vector3(0.10, 0.10, 1.2)), Transform3D(Basis.IDENTITY, Vector3(s * 0.80, 0.76, 0)), col)
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.2))
	return g


## 木箱（薛定谔）
static func crate() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._bx(Vector3(1.10, 0.95, 1.10)), Transform3D.IDENTITY, Color("#b07a44"))
	for s: float in [-1.0, 1.0]:
		OldMoves._part(st, OldMoves._bx(Vector3(1.20, 0.16, 1.20)), Transform3D(Basis.IDENTITY, Vector3(0, s * 0.42, 0)), Color("#d9a868"))
		OldMoves._part(st, OldMoves._bx(Vector3(0.16, 0.9, 0.05)), Transform3D(Basis.IDENTITY, Vector3(s * 0.45, 0, 0.56)), Color("#d9a868"))
		OldMoves._part(st, OldMoves._cyl(0.13, 0.0, 0.26, 4), Transform3D(Basis(Vector3.BACK, -s * 0.15), Vector3(s * 0.26, 0.60, 0.1)), Color("#4a3a52")) # 露出来的猫耳朵
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.4))
	return g


## 羽毛笔，笔尖在原点
static func quill(col: Color) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._cyl(0.0, 0.06, 0.4, 6), Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), Color("#2a2228"))
	OldMoves._part(st, OldMoves._cyl(0.05, 0.03, 2.4, 6), Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Color("#fff6e0"))
	for i: int in range(8):
		var k: float = i / 7.0
		OldMoves._part(st, OldMoves._bx(Vector3(0.62 * sin(0.5 + k * 2.4), 0.26, 0.05)), Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.10, 1.0 + k * 1.7, 0)), col if i % 2 == 0 else col.lightened(0.35))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.2))
	return g


## 天上劈下来的雷柱
static func bolt(at: Vector3, col: Color, tall: float = 9.0) -> void:
	var l: Node3D = layer()
	var mi := MeshInstance3D.new()
	mi.mesh = TextbookAttacks.zigzag(tall, 1.5, 7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 7
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.add_child(mi)
	mi.global_position = ground(at) + Vector3.UP * tall * 0.5
	mi.rotation.x = PI * 0.5
	shock(at, 2.4, col, 0.3)
	var tw: Tween = mi.create_tween()
	tw.tween_interval(0.09)
	tw.tween_property(mi, "scale", Vector3(0.15, 1, 1), 0.12)
	tw.tween_callback(mi.queue_free)

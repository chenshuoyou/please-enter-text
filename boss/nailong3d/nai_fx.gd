class_name NaiFx
extends RefCounted
## 奶龙的特效：牛奶皇冠、一圈蹦出去的“哈”、奶滴、奶渍、果冻巨掌、爱心、念头云、光柱。
## 全是实心带墨线的立体东西，跟身子一个画法。

const BEAM: Shader = preload("res://boss/nailong3d/nai_beam.gdshader")
const POOL: Shader = preload("res://boss/extra/liquid_pool.gdshader")
const SHEET: Shader = preload("res://fx/tea/sheet.gdshader")
const MILK := [Color("#e2b777"), Color("#f7e2b4"), Color("#fff6de"), Color("#ffffff")]
const TEAR := [Color("#1f4f96"), Color("#4f95d8"), Color("#a5d6f2"), Color("#ffffff")]
const HOT := [Color("#7a1410"), Color("#e2401f"), Color("#ff9a2a"), Color("#ffe6a0")]
const TEA := [Color("#5a2408"), Color("#b5601a"), Color("#f0b04a"), Color("#fff1cf")]
static var _drop: ArrayMesh
static var _heart: ArrayMesh
static var _petal: ArrayMesh


static func on() -> bool:
	return NaiSkin.on()


## 奶和茶的暗面要偏暖，用道具那套灰紫色暗面看着像水泥
static func _toon(hatch: float = 0.0, px: float = 2.2, tint: Color = Color.WHITE) -> ShaderMaterial:
	var m: ShaderMaterial = ChunkBurst.toon(hatch, px, tint)
	m.set_shader_parameter("shade", Color(0.95, 0.85, 0.66))
	return m


static func layer() -> Node3D:
	return FX.get_vfx_layer()


static func ground(at: Vector3, lift: float = 0.05) -> Vector3:
	return SageFx.ground(at, lift)


## 牛奶皇冠：奶滴砸进杯子里溅起来的那一圈
static func crown(at: Vector3, radius: float, tall: float, cols: Array = MILK, dir: Vector3 = Vector3.BACK, half: float = PI, sec: float = 0.55) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var n: int = l.get_child_count()
	TeaFx.sheet(l, at, dir, half, radius, tall, sec)
	if l.get_child_count() > n:
		var m: ShaderMaterial = (l.get_child(l.get_child_count() - 1) as MeshInstance3D).material_override as ShaderMaterial
		m.set_shader_parameter("deep", cols[0])
		m.set_shader_parameter("mid", cols[1])
		m.set_shader_parameter("lite", cols[2])
		m.set_shader_parameter("foam", cols[3])
	ChunkBurst.burst(l, ground(at, 0.2), clampi(int(radius * 3.0 * half / PI), 4, 14), [cols[1], cols[2], cols[3]], 0.24, 2.0 + radius * 0.9, 5.0 + tall * 1.4, radius * 0.4, 0.75)


## 重物落地：石板掀一圈、裂纹、奶花
static func slam(at: Vector3, r: float, cols: Array = MILK) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var g: Vector3 = ground(at, 0.0)
	ChunkBurst.slabs(l, g, r * 0.92, HeroFx.stone(), 0.55 + r * 0.12, 0.42)
	HeroFx.crack(l, g, r * 0.85, 4.0)
	crown(at, r * 0.56, 0.8 + r * 0.10, cols, Vector3.BACK, PI, 0.46)


## 落地小奶花（走路蹦一下用，很小，不抢戏）
static func plop(at: Vector3, r: float = 1.0, cols: Array = MILK) -> void:
	var l: Node3D = layer()
	if on() and is_instance_valid(l):
		ChunkBurst.burst(l, ground(at, 0.1), 5, [cols[1], cols[2]], 0.17, 2.6 * r, 3.2, 0.9 * r, 0.42)


# ---- 一圈蹦着往外跑的“哈” ----

class HaRing extends MultiMeshInstance3D:
	var src: MaodieAttacks.RoarShockwaveRing
	var n: int = 12
	var _t: float = 0.0
	var _off: float = 0.0

	static func make(p_src: MaodieAttacks.RoarShockwaveRing, cols: Array) -> void:
		var h := HaRing.new()
		h.src = p_src
		h._off = randf() * TAU
		h.multimesh = MultiMesh.new()
		h.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		h.multimesh.use_colors = true
		h.multimesh.mesh = SageFx._glyph_mesh("哈", 0.24)
		h.multimesh.instance_count = h.n
		for i: int in range(h.n):
			h.multimesh.set_instance_color(i, cols[i % cols.size()])
			h.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
		h.material_override = NaiFx._toon(0.0, 3.0)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.custom_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 8, 28))
		p_src.add_child(h)

	func _process(delta: float) -> void:
		if not is_instance_valid(src):
			return
		_t += delta
		var r: float = src._radius
		var left: float = clampf((src._max_radius - r) / 1.4, 0.0, 1.0)
		for i: int in range(n):
			var a: float = _off + TAU * i / n + _t * 0.35
			var hop: float = absf(sin(_t * 9.0 + i * 1.9))
			var s: float = clampf(r * 0.30, 0.45, 1.45) * left
			var sq: float = 0.72 + 0.42 * hop
			multimesh.set_instance_transform(i, Transform3D(SageFx.face_cam() * Basis(Vector3.BACK, 0.22 * sin(_t * 7.0 + i * 2.3)) * Basis.from_scale(Vector3(s / sqrt(sq), s * sq, s) * 1.0 + Vector3.ONE * 0.001), Vector3(cos(a) * r, 0.55 * s + hop * 0.75, sin(a) * r)))


static func ha_ring(ring: MaodieAttacks.RoarShockwaveRing, col: Color) -> void:
	if not on():
		return
	if ring._crown != null:
		ring._crown.visible = false
	HaRing.make(ring, [Color("#ffc21f"), Color("#fff1cf")] if col.g > 0.5 else [Color("#e2401f"), Color("#ffd27a")])


## 头顶蹦出来的一个大字，弹一下就收
static func shout(at: Vector3, text: String, col: Color, size: float = 2.0, sec: float = 0.55) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var g: MeshInstance3D = SageFx.glyph(text, col, size, 0.28, 3.6)
	l.add_child(g)
	g.global_position = at
	var b: Basis = SageFx.face_cam() * Basis(Vector3.BACK, randf_range(-0.28, 0.28))
	g.basis = b.scaled(Vector3.ONE * 0.01)
	var tw: Tween = g.create_tween()
	tw.tween_method(func(k: float) -> void: g.basis = b.scaled(Vector3.ONE * size * k), 0.05, 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(g, "global_position", at + Vector3(randf_range(-0.8, 0.8), 1.1, 0.2), sec).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void: g.basis = b.scaled(Vector3.ONE * size * k), 1.0, 0.01, 0.14)
	tw.tween_callback(g.queue_free)


# ---- 奶滴 ----

static func drop_mesh() -> ArrayMesh:
	if _drop != null:
		return _drop
	var prof: Array[Vector2] = [] # 半径, z：前头圆，后头拖一条尖尾巴（-Z 是飞的方向）
	for i: int in range(9):
		var a: float = PI * 0.5 * i / 8.0
		prof.append(Vector2(sin(a), -cos(a)))
	for q: Vector2 in [Vector2(0.94, 0.35), Vector2(0.74, 0.85), Vector2(0.46, 1.45), Vector2(0.22, 2.05), Vector2(0.0, 2.7)]:
		prof.append(q)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: int = 12
	for i: int in range(prof.size() - 1):
		var t: Vector2 = prof[i + 1] - prof[i]
		var nn := Vector2(t.y, -t.x).normalized()
		for j: int in range(seg):
			var a0: float = TAU * j / seg
			var a1: float = TAU * (j + 1) / seg
			for q: Array in [[i, a0], [i, a1], [i + 1, a1], [i, a0], [i + 1, a1], [i + 1, a0]]:
				var pr: Vector2 = prof[q[0]]
				st.set_color(Color.WHITE)
				st.set_normal(Vector3(cos(q[1]) * nn.x, sin(q[1]) * nn.x, nn.y))
				st.add_vertex(Vector3(cos(q[1]) * pr.x, sin(q[1]) * pr.x, pr.y))
	_drop = st.commit()
	return _drop


static func drop(r: float, col: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = SageFx.toon_mesh(drop_mesh(), col, 2.6)
	mi.scale = Vector3.ONE * r
	return mi


# ---- 地上的奶渍 ----

static func pool(parent: Node3D, r: float, col: Color, burn: bool, sec: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = POOL
	m.set_shader_parameter("tint", Color(col, 0.94))
	m.set_shader_parameter("seed", randf() * 9.0)
	m.set_shader_parameter("burn", 1.0 if burn else 0.0)
	m.set_shader_parameter("fade", 1.0)
	m.render_priority = 1
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * r * 2.0 / 0.88
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.05
	mi.rotation.y = randf() * TAU
	parent.add_child(mi)
	mi.scale = Vector3(0.1, 1, 0.1)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(sec - 0.6, 0.1))
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.34)
	if burn:
		var f: HeroFx.Flames = HeroFx.Flames.make(layer(), 14, "fire", 5)
		f.hold = parent
		var t2: Tween = mi.create_tween().set_loops(maxi(1, int((sec - 0.3) / 0.12)))
		t2.tween_callback(func() -> void:
			if is_instance_valid(f):
				var a: float = randf() * TAU
				f.add(parent.global_position + Vector3(cos(a), 0, sin(a)) * r * sqrt(randf()) * 0.72 + Vector3.UP * 0.08, Vector3(0, 2.2, 0), 0.75, 0.42))
		t2.tween_interval(0.12)


# ---- 爱心 ----

static func heart_mesh() -> ArrayMesh:
	if _heart != null:
		return _heart
	var pts := PackedVector2Array()
	for i: int in range(28):
		var t: float = TAU * i / 28.0
		pts.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 32.0)
	_heart = _extrude(pts, 0.30, 0.10)
	return _heart


## 平面轮廓 → 中间鼓起来的厚片
static func _extrude(pts: PackedVector2Array, depth: float, puff: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var c := Vector2.ZERO
	for p: Vector2 in pts:
		c += p / pts.size()
	var n: int = pts.size()
	for i: int in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var ai: Vector2 = a.lerp(c, 0.30)
		var bi: Vector2 = b.lerp(c, 0.30)
		var z0: float = depth * 0.5
		var z1: float = z0 + puff
		var e: Vector2 = (b - a).normalized()
		var o := Vector3(-e.y, e.x, 0.0)
		if o.dot(Vector3((a - c).x, (a - c).y, 0.0)) < 0.0:
			o = -o
		var quads: Array = [
			[Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(bi.x, bi.y, z1), Vector3(ai.x, ai.y, z1), (o + Vector3(0, 0, 1.2)).normalized()],
			[Vector3(a.x, a.y, -z0), Vector3(b.x, b.y, -z0), Vector3(b.x, b.y, z0), Vector3(a.x, a.y, z0), o],
		]
		for q: Array in quads:
			_quad(st, q[0], q[1], q[2], q[3], q[4])
		_tri(st, Vector3(ai.x, ai.y, z1), Vector3(bi.x, bi.y, z1), Vector3(c.x, c.y, z1 + puff * 0.3), Vector3.BACK)
		_tri(st, Vector3(a.x, a.y, -z0), Vector3(b.x, b.y, -z0), Vector3(c.x, c.y, -z0 - puff * 0.5), Vector3.FORWARD) # 背面也要有，花瓣摊开时看到的是背面
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var f: Vector3 = (c - a).cross(b - a)
	for v: Vector3 in ([a, b, c] if f.dot(n) > 0.0 else [a, c, b]):
		st.set_normal(n)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


static func heart(at: Vector3, size: float, sec: float = 0.8, to: Vector3 = Vector3.INF) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var h: MeshInstance3D = SageFx.toon_mesh(heart_mesh(), Color("#ee4f78"), 2.6)
	l.add_child(h)
	h.global_position = at
	var b: Basis = SageFx.face_cam() * Basis(Vector3.BACK, randf_range(-0.3, 0.3))
	h.basis = b.scaled(Vector3.ONE * 0.02)
	var goal: Vector3 = to if to != Vector3.INF else at + Vector3(randf_range(-0.7, 0.7), 1.8, 0)
	var tw: Tween = h.create_tween()
	tw.tween_method(func(k: float) -> void:
		h.global_position = at.lerp(goal, k)
		var beat: float = 1.0 + 0.16 * absf(sin(k * 9.0))
		h.basis = b.scaled(Vector3.ONE * size * beat * minf(k * 6.0, 1.0) * clampf((1.0 - k) * 5.0, 0.01, 1.0)), 0.0, 1.0, sec)
	tw.tween_callback(h.queue_free)


# ---- 念头云：几个圆叠一朵，里面一个问号 ----

static func cloud(size: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[0.0, 0.0, 0.52], [-0.48, -0.06, 0.38], [0.48, -0.04, 0.40], [-0.22, 0.30, 0.36], [0.26, 0.30, 0.38]]:
		var s := SphereMesh.new()
		s.radius = q[2]
		s.height = float(q[2]) * 2.0
		s.radial_segments = 16
		s.rings = 9
		OldMoves._part(st, s, Transform3D(Basis.IDENTITY, Vector3(q[0], q[1], 0)), Color("#f6f3ea"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 3.0))
	var m: MeshInstance3D = SageFx.glyph("?", Color("#3f6fb5"), 0.62, 0.2, 2.2)
	m.position = Vector3(0, 0.06, 0.56)
	g.add_child(m)
	g.basis = SageFx.face_cam().scaled(Vector3.ONE * size)
	return g


# ---- 光柱、十字光 ----

static func beam(mesh: Mesh, at: Vector3, cols: Array, sec: float, freq: float = 3.0, grow: Vector3 = Vector3(0.1, 1, 0.1)) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.render_priority = 4
	m.set_shader_parameter("core", cols[0])
	m.set_shader_parameter("tint", cols[1])
	m.set_shader_parameter("rim", cols[2])
	m.set_shader_parameter("freq", freq)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.add_child(mi)
	mi.global_position = at
	mi.scale = grow
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, sec * 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(sec * 0.24)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 0.0, 1.0, sec * 0.6)
	tw.parallel().tween_property(mi, "scale", Vector3(lerpf(1.0, grow.x, 0.35), lerpf(1.0, grow.y, 0.35), lerpf(1.0, grow.z, 0.35)), sec * 0.6)
	tw.tween_callback(mi.queue_free)


const HOLY := [Color("#fffdf2"), Color("#ffd766"), Color("#8a4fc4")]


static func pillar(at: Vector3, r: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.62
	c.bottom_radius = r * 0.80
	c.height = 9.0
	c.radial_segments = 28
	c.cap_top = false
	c.cap_bottom = false
	beam(c, ground(at) + Vector3.UP * 4.5, HOLY, 0.50)
	if on():
		slam(at, r, [Color("#8a4fc4"), Color("#ffd766"), Color("#fff3c4"), Color("#ffffff")])


static func cross(at: Vector3, w: float, half: float) -> void:
	for ax: int in range(2):
		var c := CylinderMesh.new() # 压扁的长筒躺在地上，两头收尖
		c.top_radius = w * 0.5
		c.bottom_radius = w * 0.5
		c.height = half * 2.0
		c.radial_segments = 20
		var am := ArrayMesh.new()
		var arr: Array = c.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var rot := Basis(Vector3.BACK, PI * 0.5) if ax == 0 else Basis(Vector3.RIGHT, PI * 0.5)
		for i: int in range(vs.size()):
			vs[i] = rot * vs[i] * Vector3(1, 0.62, 1)
			ns[i] = rot * ns[i]
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		beam(am, ground(at, 0.3), HOLY, 0.70, 9.0, Vector3(1, 0.05, 0.15) if ax == 0 else Vector3(0.15, 0.05, 1))


# ---- 果冻巨掌 ----

static func palm(size: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = NaiSkin.BODY
	m.set_shader_parameter("mono", 1.0)
	m.set_shader_parameter("skin", Color("#7cc3d6"))
	m.set_shader_parameter("deep", Color("#2f7f9c"))
	m.set_shader_parameter("arm_free", 0.0)
	m.set_shader_parameter("tex", preload("res://boss/nailong3d/white.png"))
	var ln := ShaderMaterial.new()
	ln.shader = NaiSkin.LINE
	ln.set_shader_parameter("line_col", Color("#0f2f3d"))
	ln.set_shader_parameter("arm_free", 0.0)
	m.next_pass = ln
	var mi := MeshInstance3D.new()
	mi.mesh = HeroFx.glb("palm")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	mi.scale = Vector3.ONE * size
	return mi


# ---- 莲花座：花瓣从地里合着长出来，再摊开 ----

static func lotus(at: Vector3, r: float) -> Node3D:
	if _petal == null:
		var pts := PackedVector2Array()
		for i: int in range(13):
			var t: float = i / 12.0
			pts.append(Vector2(0.34 * sin(PI * pow(t, 0.72)), t))
		for i: int in range(11, 0, -1):
			var t: float = i / 12.0
			pts.append(Vector2(-0.34 * sin(PI * pow(t, 0.72)), t))
		_petal = _extrude(pts, 0.05, 0.07)
	var root := Node3D.new()
	var ps: Array[MeshInstance3D] = []
	for i: int in range(14):
		var ring: int = i % 2
		var p: MeshInstance3D = SageFx.toon_mesh(_petal, Color("#cfeaf0") if ring == 0 else Color("#7fbccb"), 2.4)
		p.set_meta("a", TAU * i / 14.0)
		p.set_meta("r", ring)
		root.add_child(p)
		ps.append(p)
	var pose := func(k: float) -> void:
		for p: MeshInstance3D in ps:
			var a: float = p.get_meta("a")
			var rr: int = p.get_meta("r")
			var open: float = lerpf(-0.35, 0.75 + 0.35 * rr, k)
			p.transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, open) * Basis.from_scale(Vector3(1.25, 1.0, 1.0) * r * (0.62 + 0.14 * rr) * clampf(k * 3.0, 0.02, 1.0)), Vector3(sin(a), 0.02, cos(a)) * r * (0.42 + 0.16 * rr))
	pose.call(0.0)
	layer().add_child(root)
	root.global_position = ground(at)
	var tw: Tween = root.create_tween()
	tw.tween_method(pose, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


# ---- 从奶瓶流到嘴里的一串奶滴 ----

class Stream extends MultiMeshInstance3D:
	var a: Vector3
	var b: Vector3
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		var n: int = multimesh.instance_count
		for i: int in range(n):
			var k: float = fposmod(float(i) / n + _t * 0.75, 1.0)
			var p: Vector3 = a.lerp(b, k) + Vector3.UP * sin(k * PI) * 1.3
			var q: Vector3 = a.lerp(b, k + 0.02) + Vector3.UP * sin((k + 0.02) * PI) * 1.3
			var s: float = (0.20 + 0.07 * sin(i * 2.4)) * smoothstep(0.0, 0.1, k) * smoothstep(1.0, 0.92, k) + 0.001
			multimesh.set_instance_transform(i, Transform3D(Basis.looking_at((q - p).normalized(), Vector3.UP).scaled(Vector3.ONE * s), p))


static func stream(from: Vector3, to: Vector3) -> Node3D:
	var s := Stream.new()
	s.a = from
	s.b = to
	s.multimesh = MultiMesh.new()
	s.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	s.multimesh.use_colors = true
	s.multimesh.mesh = drop_mesh()
	s.multimesh.instance_count = 11
	for i: int in range(11):
		s.multimesh.set_instance_color(i, Color("#fff6de") if i % 3 != 0 else Color("#8fdc9a"))
		s.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), from))
	s.material_override = _toon(0.0, 2.2)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	layer().add_child(s)
	s.global_transform = Transform3D.IDENTITY
	return s


## 一口火：一团团火从嘴里往扇形里推
static func breath(from: Vector3, dir: Vector3, r: float, half: float) -> void:
	var l: Node3D = layer()
	if not on() or not is_instance_valid(l):
		return
	var f: HeroFx.Flames = HeroFx.Flames.make(l, 90, "fire", 6)
	f.hold = l
	var tw: Tween = f.create_tween()
	for w: int in range(7):
		tw.tween_callback(func() -> void:
			for i: int in range(12):
				var a: float = lerpf(-half, half, (i + randf()) / 12.0)
				var d: Vector3 = dir.rotated(Vector3.UP, a)
				f.add(from + d * 0.9 + Vector3.UP * randf_range(0.2, 1.4), d * r / 0.42 * randf_range(0.7, 1.05), 1.5 + 0.12 * w, 0.42))
		tw.tween_interval(0.045)
	tw.tween_callback(func() -> void: f.stop = true)

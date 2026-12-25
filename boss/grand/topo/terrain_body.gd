class_name TerrainBody
extends Node3D
## 一层层叠起来的等高线模型，就是山神的身子。
## 每一层各自跟着走（上面的慢半拍），所以会晃、会塌、会摊平成地上的等高线，也能被一层层敲飞。

const TH := 0.47
const LOWER := 3 # 嘴巴在这一层和上一层之间
const EYES := 5
const R := [2.55, 2.36, 2.14, 1.92, 1.74, 1.55, 1.28, 0.98, 0.62]
const COOL := ["#7fa36a", "#9dbb78", "#c9cf8e", "#ecd79c", "#ddb478", "#c98f5c", "#a8694a", "#fffaf0", "#ffffff"]
const HOT := ["#3b3034", "#473a3c", "#544344", "#5f4a48", "#6b504a", "#775449", "#84503f", "#c8502c", "#ffb23e"]
const PEEL := [2, 6, 1, 7] # 被敲掉的先后；脸和底座留着

var flat: float = 1.0 # 1 摊在地上 0 站起来
var open: float = 0.0 # 张嘴
var cascade: float = 0.0 # 滑坡时每层晚多少秒
var look: Vector3 = Vector3.FORWARD
var angry: float = 0.0
var hot: float = 0.0
var hands: Array[Dictionary] = []
var rows: Array[Dictionary] = []
var _hist: PackedVector3Array = []
var _gullet: MeshInstance3D
var _pupils: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _trees: Array[Node3D] = []
var _face: Node3D
var _t: float = 0.0
var _yaw: float = 0.0
static var _cache: Dictionary = {}


static func slab(r: float, h: float, sd: int) -> ArrayMesh:
	var key: String = "%.2f_%.2f_%d" % [r, h, sd]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 77 + 5
	var ph: Array[float] = [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var n: int = 56
	var ring: PackedVector2Array = []
	for i: int in range(n):
		var a: float = TAU * i / n
		var rr: float = r * (1.0 + 0.055 * sin(2.0 * a + ph[0]) + 0.045 * sin(3.0 * a + ph[1]) + 0.022 * sin(7.0 * a + ph[2]))
		ring.append(Vector2(cos(a), sin(a)) * rr)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(n):
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % n]
		st.set_normal(Vector3.UP)
		for v: Array in [[Vector2.ZERO, 0.0], [p, 1.0], [q, 1.0]]:
			st.set_color(Color(v[1], 0, 0))
			st.add_vertex(Vector3((v[0] as Vector2).x, h, (v[0] as Vector2).y))
		var np := Vector3(p.x, 0, p.y).normalized()
		var nq := Vector3(q.x, 0, q.y).normalized()
		for v: Array in [[p, h, np], [p, 0.0, np], [q, 0.0, nq], [p, h, np], [q, 0.0, nq], [q, h, nq]]:
			st.set_normal(v[2])
			st.set_color(Color(1, 0, 0))
			st.add_vertex(Vector3((v[0] as Vector2).x, v[1], (v[0] as Vector2).y))
	_cache[key] = st.commit()
	return _cache[key]


static func slab_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/topo/slab.gdshader")
	m.render_priority = 4
	m.set_shader_parameter("col", col)
	var e := ShaderMaterial.new()
	e.shader = preload("res://boss/grand/topo/edge.gdshader")
	e.render_priority = 4
	m.next_pass = e
	return m


static func piece(mesh: Mesh, col: Color, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.albedo_color = col
	m.render_priority = 4
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ready() -> void:
	for i: int in range(R.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = slab(R[i], TH, i)
		mi.material_override = slab_mat(Color(COOL[i]))
		add_child(mi)
		rows.append({"n": mi, "y": 0.0, "vy": 0.0, "on": true, "m": mi.material_override})
	# 树：几摞小圆片
	for d: Array in [[0, 0.5, 2.15], [0, 2.7, 2.2], [0, 3.6, 2.25], [1, 0.05, 2.05], [2, 2.95, 1.85], [6, 0.35, 1.05]]:
		var a: float = d[1]
		var tree := Node3D.new()
		for j: int in range(3):
			var c := CylinderMesh.new()
			c.top_radius = 0.30 - 0.09 * j
			c.bottom_radius = 0.30 - 0.09 * j
			c.height = 0.13
			c.radial_segments = 14
			tree.add_child(piece(c, [Color("#4f8a63"), Color("#6aa572"), Color("#a9c98a")][j], Vector3(0, 0.16 + 0.20 * j, 0)))
		(rows[d[0]]["n"] as Node3D).add_child(tree)
		_trees.append(tree)
		tree.position = Vector3(cos(a) * float(d[2]), TH, sin(a) * float(d[2]))
	# 嘴里
	var g := CylinderMesh.new()
	g.top_radius = R[LOWER + 1] * 0.90
	g.bottom_radius = R[LOWER] * 0.90
	g.height = 1.0
	_gullet = piece(g, Color("#5a1c1a"))
	add_child(_gullet)
	for j: int in range(5): # 上牙
		var a: float = PI * 0.5 + (j - 2) * 0.24
		var b := BoxMesh.new()
		b.size = Vector3(0.22, 0.20, 0.10)
		var t: MeshInstance3D = piece(b, Color("#fff8e8"), Vector3(cos(a), 0, sin(a)) * float(R[LOWER + 1]) * 0.93 + Vector3.UP * -0.08)
		t.rotation.y = PI * 0.5 - a
		(rows[LOWER + 1]["n"] as Node3D).add_child(t)
	# 眼睛和眉毛
	_face = Node3D.new()
	(rows[EYES]["n"] as Node3D).add_child(_face)
	for s: float in [-1.0, 1.0]:
		var a: float = PI * 0.5 - s * 0.42
		var at := Vector3(cos(a), 0, sin(a)) * float(R[EYES]) * 1.02 + Vector3.UP * 0.34
		var ball := SphereMesh.new()
		ball.radius = 0.40
		ball.height = 0.80
		var back: MeshInstance3D = piece(ball, Color("#2b1c17"), at)
		back.scale = Vector3(1.14, 1.14, 0.55)
		_face.add_child(back)
		var eye: MeshInstance3D = piece(ball, Color("#fffaf0"), at + Vector3(0, 0, 0.10))
		eye.scale = Vector3(1.0, 1.0, 0.55)
		_face.add_child(eye)
		var pb := SphereMesh.new()
		pb.radius = 0.16
		pb.height = 0.32
		var pu: MeshInstance3D = piece(pb, Color("#1c1210"), at + Vector3(0, 0, 0.30))
		pu.set_meta("home", pu.position)
		_face.add_child(pu)
		_pupils.append(pu)
		var bb := BoxMesh.new()
		bb.size = Vector3(0.92, 0.24, 0.26)
		var br: MeshInstance3D = piece(bb, Color("#4a2c20"), at + Vector3(0, 0.46, 0.20))
		br.set_meta("s", s)
		_face.add_child(br)
		_brows.append(br)
	# 两只石头拳头
	for s: float in [-1.0, 1.0]:
		var h := Node3D.new()
		add_child(h)
		for j: int in range(3):
			var mi := MeshInstance3D.new()
			mi.mesh = slab([0.82, 0.74, 0.56][j], 0.36, 20 + j)
			mi.material_override = slab_mat(Color(["#c98f5c", "#ddb478", "#ecd79c"][j]))
			mi.position.y = -0.55 + 0.36 * j
			h.add_child(mi)
			mi.set_meta("cool", Color(["#c98f5c", "#ddb478", "#ecd79c"][j]))
			mi.set_meta("hot", Color(["#3b3034", "#544344", "#c8502c"][j]))
		hands.append({"n": h, "s": s, "to": Vector3.ZERO, "use": 0.0})


func alive() -> int:
	var c: int = 0
	for r: Dictionary in rows:
		c += int(r["on"])
	return c


func tall() -> float:
	return TH * alive() * (1.0 - flat)


## 敲掉一层：那层自己飞出去，上面的掉下来
func peel(dir: Vector3) -> bool:
	for i: int in PEEL:
		if not bool(rows[i]["on"]):
			continue
		rows[i]["on"] = false
		var n: MeshInstance3D = rows[i]["n"]
		n.visible = false
		var fly := MeshInstance3D.new()
		fly.mesh = n.mesh
		fly.material_override = n.material_override
		get_tree().current_scene.add_child(fly)
		fly.global_transform = n.global_transform
		var d := Vector3(dir.x, 0, dir.z).normalized() if dir.length() > 0.1 else Vector3.RIGHT
		var from: Vector3 = fly.global_position
		var tw: Tween = fly.create_tween()
		tw.tween_method(func(k: float) -> void:
			fly.global_position = from + d * 9.0 * k + Vector3.UP * (4.0 * k * (1.0 - k) * 2.6 - from.y * k * 0.8)
			fly.rotation = Vector3(d.z, 0, -d.x) * k * 7.0
			fly.scale = Vector3.ONE * (1.0 - maxf(0.0, k - 0.75) * 3.6), 0.0, 1.0, 0.75)
		tw.tween_callback(fly.queue_free)
		return true
	return false


func rebuild() -> void:
	for i: int in range(rows.size()):
		if not bool(rows[i]["on"]):
			rows[i]["on"] = true
			(rows[i]["n"] as Node3D).visible = true
			rows[i]["y"] = TH * i + 5.0 + i


func hand(side: int, to: Vector3, use: float) -> void:
	hands[side]["to"] = to
	hands[side]["use"] = use


func set_flash(on: bool) -> void:
	for r: Dictionary in rows:
		(r["m"] as ShaderMaterial).set_shader_parameter("flash", 0.8 if on else 0.0)


func tick(delta: float, at: Vector3) -> void:
	_t += delta
	_hist.append(at)
	if _hist.size() > 90:
		_hist = _hist.slice(_hist.size() - 60)
	_yaw = lerp_angle(_yaw, clampf(atan2(look.x, maxf(look.z, 0.35)), -0.75, 0.75), 1.0 - exp(-6.0 * delta))
	var rank: int = 0
	var lag: float = 0.014 + cascade
	var up: float = 1.0 - flat
	for i: int in range(rows.size()):
		var r: Dictionary = rows[i]
		if not bool(r["on"]):
			continue
		var want: float = TH * rank * lerpf(1.0, 0.085, flat) + (open * 0.62 * up if i > LOWER else 0.0)
		# 弹一下再站稳
		var acc: float = (want - float(r["y"])) * 260.0 - float(r["vy"]) * (17.0 - i * 0.6)
		r["vy"] = float(r["vy"]) + acc * minf(delta, 0.03)
		r["y"] = maxf(float(r["y"]) + float(r["vy"]) * minf(delta, 0.03), 0.0)
		var back: float = lag * rank / maxf(delta, 0.001)
		var hi: float = _hist.size() - 1 - back
		var a: Vector3 = _hist[clampi(int(floor(hi)), 0, _hist.size() - 1)]
		var b: Vector3 = _hist[clampi(int(ceil(hi)), 0, _hist.size() - 1)]
		var off: Vector3 = a.lerp(b, hi - floor(hi)) - at
		var n: Node3D = r["n"]
		n.position = Vector3(off.x + sin(_t * 1.6 + i * 0.5) * 0.012 * i * up, float(r["y"]), off.z)
		n.rotation.y = _yaw * (float(i) / rows.size()) * up * 1.3
		n.scale = Vector3(1.0 + 0.10 * flat, lerpf(1.0, 0.075, flat), 1.0 + 0.10 * flat)
		var m: ShaderMaterial = r["m"]
		m.set_shader_parameter("col", Color(COOL[i]).lerp(Color(HOT[i]), hot))
		m.set_shader_parameter("heat", hot)
		rank += 1
	# 嘴
	var lo: Node3D = rows[LOWER]["n"]
	var hi2: Node3D = rows[LOWER + 1]["n"]
	var gap: float = hi2.position.y - lo.position.y - TH * lo.scale.y
	_gullet.visible = gap > 0.03
	_gullet.scale = Vector3(1, maxf(gap, 0.01), 1)
	_gullet.position = lo.position + Vector3.UP * (TH * lo.scale.y + gap * 0.5)
	(_gullet.material_override as StandardMaterial3D).albedo_color = Color("#5a1c1a").lerp(Color(1.7, 0.7, 0.2), hot)
	_face.scale = Vector3(1, maxf(up, 0.05), 1)
	_face.visible = flat < 0.7
	var l2 := Vector2(clampf(look.x * 0.13, -0.15, 0.15), clampf(-look.z * 0.06 + 0.02, -0.13, 0.10))
	var blink: float = 0.12 if fmod(_t, 3.4) < 0.11 else 1.0
	for p: Node3D in _pupils:
		p.position = (p.get_meta("home") as Vector3) + Vector3(l2.x, l2.y, 0)
		p.scale.y = blink
	for b2: Node3D in _brows:
		b2.rotation.z = float(b2.get_meta("s")) * lerpf(0.02, 0.42, angry)
	for h: Dictionary in hands:
		var n: Node3D = h["n"]
		var s: float = h["s"]
		var rest := Vector3(s * 3.25, 1.15 + sin(_t * 2.0 + s) * 0.12, 0.75)
		var to: Vector3 = rest.lerp(h["to"], h["use"])
		to = to.lerp(Vector3(s * 1.6, 0.1, 0.3), flat)
		n.position = n.position.lerp(to, 1.0 - exp(-14.0 * delta))
		n.scale = Vector3.ONE * maxf(1.0 - flat, 0.01)
		for c: Node in n.get_children():
			var m: ShaderMaterial = (c as MeshInstance3D).material_override
			m.set_shader_parameter("col", (c.get_meta("cool") as Color).lerp(c.get_meta("hot"), hot))
			m.set_shader_parameter("heat", hot)
	for t: Node3D in _trees: # 火山醒了，树就没了
		t.scale = Vector3.ONE * maxf(1.0 - hot, 0.01)

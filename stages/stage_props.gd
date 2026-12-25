class_name StageProps
extends RefCounted
## 每幅画自己的地标和道具，全部用代码拼。都套在 Breakable 上，照样能砸、能爆、能掉钱。

## 每个世界：地标 + 散在广场和院子里的道具
const SETS := {
	"real": ["fountain", ["stall", "stall_b", "planter"]],
	"pop": ["soup", ["lipstick", "bubble", "burger", "banana"]],
	"ink": ["pavilion", ["lantern", "rock", "bamboo"]],
	"grid": ["cubes", ["tower_r", "tower_b", "tower_y"]],
	"star": ["windmill", ["sunflower", "hay", "star_lamp"]],
	"chalk": ["globe", ["chalks", "eraser", "books", "triangle"]],
	"monet": ["bridge", ["easel", "lilypot", "parasol", "arch"]],
	"ukiyo": ["torii", ["barrels", "paperlamp", "koi", "boat"]],
	"onebit": ["mast", ["keg", "anchor", "chest", "beacon"]],
	"riso": ["cubes", ["lipstick", "banana", "triangle", "parasol"]],
	"infra": ["bridge", ["arch", "easel", "hay", "rock"]],
	"topo": ["windmill", ["beacon", "arch", "rock", "tower_r"]],
	"neon": ["mast", ["lipstick", "star_lamp", "beacon", "tower_b"]],
	"micro": ["globe", ["mushroom", "lolly", "rock", "lilypot"]],
	"light": ["torii", ["arch", "rock", "lolly", "beacon"]],
	"op": ["globe", ["tower_r", "beacon", "mushroom", "lolly"]],
	"model": ["cubes", ["arch", "triangle", "tower_y", "beacon"]],
	"comic": ["soup", ["bubble", "burger", "lipstick", "banana"]],
	"crayon": ["castle", ["crayon", "mushroom", "blocks", "lolly"]],
}

## 尺寸、血量、打击音、碎裂音
const SPEC := {
	"fountain": [Vector3(5.0, 3.4, 5.0), 34, "glass_hit", "wall_break"],
	"soup": [Vector3(3.8, 5.0, 3.8), 34, "metal_hit", "metal_break"],
	"pavilion": [Vector3(4.8, 4.2, 4.8), 34, "wood_hit", "wood_break"],
	"cubes": [Vector3(4.4, 4.6, 4.4), 34, "wood_hit", "wood_break"],
	"windmill": [Vector3(3.6, 5.6, 3.6), 34, "wood_hit", "wood_break"],
	"globe": [Vector3(3.8, 4.8, 3.8), 34, "metal_hit", "metal_break"],
	"castle": [Vector3(5.2, 4.8, 4.2), 34, "wood_hit", "wood_break"],
	"bridge": [Vector3(5.4, 2.8, 4.4), 34, "wood_hit", "wood_break"], "torii": [Vector3(5.0, 5.0, 1.8), 34, "wood_hit", "wood_break"], "mast": [Vector3(3.6, 6.4, 3.6), 34, "wood_hit", "wood_break"],
	"easel": [Vector3(1.6, 2.4, 1.2), 4, "wood_hit", "wood_break"], "lilypot": [Vector3(1.9, 1.2, 1.9), 5, "glass_hit", "wall_break"], "parasol": [Vector3(2.2, 2.5, 2.2), 3, "wood_hit", "wood_break"], "arch": [Vector3(2.4, 2.6, 0.7), 4, "wood_hit", "wood_break"],
	"barrels": [Vector3(2.2, 2.0, 1.3), 5, "wood_hit", "wood_break"], "paperlamp": [Vector3(0.9, 2.4, 0.9), 3, "wood_hit", "wood_break"], "koi": [Vector3(1.8, 3.8, 0.8), 4, "wood_hit", "wood_break"], "boat": [Vector3(3.2, 1.0, 1.2), 5, "wood_hit", "wood_break"],
	"keg": [Vector3(1.3, 1.6, 1.3), 5, "wood_hit", "wood_break"], "anchor": [Vector3(2.0, 2.4, 0.5), 6, "metal_hit", "metal_break"], "chest": [Vector3(1.8, 1.3, 1.1), 5, "wood_hit", "wood_break"], "beacon": [Vector3(1.1, 2.9, 1.1), 5, "glass_hit", "glass_break"],
	"stall": [Vector3(2.4, 2.3, 1.5), 5, "wood_hit", "wood_break"], "stall_b": [Vector3(2.4, 2.3, 1.5), 5, "wood_hit", "wood_break"],
	"planter": [Vector3(1.8, 1.1, 1.0), 4, "wood_hit", "wood_break"],
	"lipstick": [Vector3(1.0, 2.6, 1.0), 5, "metal_hit", "metal_break"], "bubble": [Vector3(2.4, 2.2, 0.5), 4, "wood_hit", "wood_break"],
	"burger": [Vector3(1.9, 1.4, 1.9), 5, "wood_hit", "wood_break"], "banana": [Vector3(2.0, 1.4, 0.7), 4, "wood_hit", "wood_break"],
	"lantern": [Vector3(1.0, 1.9, 1.0), 5, "glass_hit", "wall_break"], "rock": [Vector3(1.9, 1.7, 1.4), 6, "glass_hit", "wall_break"],
	"bamboo": [Vector3(1.3, 3.0, 1.1), 3, "wood_hit", "wood_break"],
	"tower_r": [Vector3(1.4, 2.4, 1.4), 5, "wood_hit", "wood_break"], "tower_b": [Vector3(2.0, 1.4, 1.2), 5, "wood_hit", "wood_break"], "tower_y": [Vector3(1.2, 1.8, 1.8), 5, "wood_hit", "wood_break"],
	"sunflower": [Vector3(1.3, 2.4, 1.3), 4, "glass_hit", "glass_break"], "hay": [Vector3(1.9, 1.6, 1.9), 4, "wood_hit", "wood_break"], "star_lamp": [Vector3(0.9, 2.9, 0.9), 4, "glass_hit", "glass_break"],
	"chalks": [Vector3(1.6, 2.0, 1.2), 4, "glass_hit", "glass_break"], "eraser": [Vector3(2.0, 0.9, 1.0), 5, "wood_hit", "wood_break"], "books": [Vector3(1.6, 1.5, 1.2), 4, "wood_hit", "wood_break"], "triangle": [Vector3(2.2, 2.0, 0.4), 4, "wood_hit", "wood_break"],
	"crayon": [Vector3(0.9, 2.8, 0.9), 4, "wood_hit", "wood_break"], "mushroom": [Vector3(1.9, 1.8, 1.9), 4, "wood_hit", "wood_break"], "blocks": [Vector3(1.8, 2.0, 1.2), 5, "wood_hit", "wood_break"], "lolly": [Vector3(1.3, 2.6, 0.6), 3, "glass_hit", "glass_break"],
}

static var _mats: Dictionary = {}


static func size_of(skin: String) -> Vector3:
	return SPEC[skin][0]


static func is_landmark(skin: String) -> bool:
	return int(SPEC[skin][1]) > 20


## 把一个普通箱子换成这件道具
static func dress(b: Breakable, skin: String, variant: int) -> void:
	var sp: Array = SPEC[skin]
	b.max_hp = int(sp[1])
	b.hp = b.max_hp
	b.hit_sfx = sp[2]
	b.break_sfx = sp[3]
	b.is_big = true
	b.break_coins = 2600 if is_landmark(skin) else 180
	b.mass = 60.0 if is_landmark(skin) else 3.5
	b.set_meta(&"skin", skin)
	if is_landmark(skin):
		b.freeze = true
		b.add_to_group(&"stage_landmark")
	var root: Node3D = b.get("_visual_root")
	for c: Node in root.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
	var v := Node3D.new()
	v.position.y = -(sp[0] as Vector3).y * 0.5
	root.add_child(v)
	_build(v, skin, variant)


static func _m(col: String, emis: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.1f" % [col, emis]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = 0.85
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = emis
	_mats[key] = m
	return m


static func _add(p: Node3D, mesh: Mesh, pos: Vector3, col: String, rot: Vector3 = Vector3.ZERO, emis: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = _m(col, emis)
	p.add_child(mi)
	return mi


static func _box(p: Node3D, s: Vector3, pos: Vector3, col: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _add(p, b, pos, col, rot)


static func _cyl(p: Node3D, r0: float, r1: float, h: float, pos: Vector3, col: String, seg: int = 16, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _add(p, c, pos, col, rot)


static func _ball(p: Node3D, r: Vector3, pos: Vector3, col: String, emis: float = 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 10
	var mi: MeshInstance3D = _add(p, s, pos, col, Vector3.ZERO, emis)
	mi.scale = r
	return mi


static func _prism(p: Node3D, s: Vector3, pos: Vector3, col: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = s
	return _add(p, m, pos, col, rot)


static func _torus(p: Node3D, inner: float, outer: float, pos: Vector3, col: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 28
	t.ring_segments = 8
	return _add(p, t, pos, col, rot)


static func _star(p: Node3D, r: float, depth: float, pos: Vector3, col: String, points: int = 5, emis: float = 0.0, inner: float = 0.45) -> MeshInstance3D:
	var pts := PackedVector2Array()
	for i: int in range(points * 2):
		pts.append(Vector2.from_angle(-PI * 0.5 + PI * i / points) * (r if i % 2 == 0 else r * inner) * Vector2(1, -1))
	return _poly(p, pts, depth, pos, col, emis)


## 平面轮廓拉出厚度
static func _poly(p: Node3D, pts: PackedVector2Array, depth: float, pos: Vector3, col: String, emis: float = 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	for side: float in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, side))
		for i: int in range(0, tri.size(), 3):
			var o: Array = [tri[i], tri[i + 1], tri[i + 2]]
			var a: Vector2 = pts[o[1]] - pts[o[0]]
			var b: Vector2 = pts[o[2]] - pts[o[0]]
			if (a.cross(b) > 0.0) == (side > 0.0):
				o.reverse()
			for k: int in o:
				st.add_vertex(Vector3(pts[k].x, pts[k].y, depth * 0.5 * side))
	for i: int in range(pts.size()):
		var q0: Vector2 = pts[i]
		var q1: Vector2 = pts[(i + 1) % pts.size()]
		var nn := Vector3((q1 - q0).y, -(q1 - q0).x, 0.0).normalized()
		if Geometry2D.is_polygon_clockwise(pts):
			nn = -nn
		st.set_normal(nn)
		var a0 := Vector3(q0.x, q0.y, depth * 0.5)
		var a1 := Vector3(q1.x, q1.y, depth * 0.5)
		var z := Vector3(0, 0, -depth)
		for v: Vector3 in ([a0, a1, a1 + z, a0, a1 + z, a0 + z] if Geometry2D.is_polygon_clockwise(pts) else [a1, a0, a0 + z, a1, a0 + z, a1 + z]):
			st.add_vertex(v)
	return _add(p, st.commit(), pos, col, Vector3.ZERO, emis)


static func _text(p: Node3D, s: String, pos: Vector3, fs: int, col: String, rot: Vector3 = Vector3.ZERO) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = P5Theme.heavy_font()
	l.font_size = fs
	l.pixel_size = 0.008
	l.modulate = Color(col)
	l.outline_size = 0
	l.position = pos
	l.rotation = rot
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	p.add_child(l)


static func _build(v: Node3D, skin: String, k: int) -> void:
	match skin:
		# --- 现实 ---
		"fountain":
			_cyl(v, 2.5, 2.5, 0.7, Vector3(0, 0.35, 0), "#b9bcc4", 24)
			_cyl(v, 2.2, 2.2, 0.1, Vector3(0, 0.72, 0), "#4fb3e0", 24)
			_torus(v, 2.15, 2.6, Vector3(0, 0.72, 0), "#d9dbe0")
			_cyl(v, 0.45, 0.35, 1.5, Vector3(0, 1.3, 0), "#c9ccd2", 12)
			_cyl(v, 0.5, 1.3, 0.4, Vector3(0, 2.0, 0), "#d9dbe0", 20)
			_cyl(v, 1.15, 1.15, 0.06, Vector3(0, 2.2, 0), "#6cc6ec", 20)
			_cyl(v, 0.22, 0.16, 0.7, Vector3(0, 2.5, 0), "#c9ccd2", 10)
			_ball(v, Vector3(0.38, 0.38, 0.38), Vector3(0, 3.0, 0), "#e2b84a")
			for i: int in range(8):
				var a: float = TAU * i / 8.0
				_cyl(v, 0.05, 0.05, 1.5, Vector3(cos(a) * 1.35, 1.45, sin(a) * 1.35), "#bfe8fa", 6, Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12))
		"stall", "stall_b":
			var c: Array = [["#e0483e", "#f6f2ea"], ["#3f8fd6", "#f6f2ea"]][0 if skin == "stall" else 1]
			_box(v, Vector3(2.2, 0.9, 1.1), Vector3(0, 0.45, 0), "#a9743f")
			_box(v, Vector3(2.35, 0.1, 1.25), Vector3(0, 0.93, 0), "#d8b07a")
			for i: int in range(3):
				_box(v, Vector3(0.6, 0.22, 0.8), Vector3(-0.7 + i * 0.7, 1.05, 0), "#7c5228")
				for j: int in range(5):
					_ball(v, Vector3.ONE * 0.14, Vector3(-0.86 + i * 0.7 + (j % 3) * 0.16, 1.2, -0.2 + (j / 2) * 0.2), [["#e23b2e", "#f39a2b", "#7bbf3a"], ["#f3c22b", "#8a4fc0", "#e86a8a"]][0 if skin == "stall" else 1][i])
			for x: float in [-1.05, 1.05]:
				_box(v, Vector3(0.1, 2.0, 0.1), Vector3(x, 1.0, -0.55), "#8a5a2c")
				_box(v, Vector3(0.1, 1.75, 0.1), Vector3(x, 0.9, 0.55), "#8a5a2c")
			for i: int in range(6):
				_box(v, Vector3(0.42, 0.08, 1.6), Vector3(-1.05 + i * 0.42, 2.02, 0.05), c[i % 2], Vector3(0.2, 0, 0))
				_box(v, Vector3(0.42, 0.24, 0.06), Vector3(-1.05 + i * 0.42, 1.78, 0.84), c[i % 2])
		"planter":
			_box(v, Vector3(1.8, 0.55, 0.9), Vector3(0, 0.28, 0), "#b5653f")
			_box(v, Vector3(1.9, 0.1, 1.0), Vector3(0, 0.55, 0), "#d58a5c")
			for i: int in range(5):
				_ball(v, Vector3(0.3, 0.26, 0.3), Vector3(-0.68 + i * 0.34, 0.72, 0.1 * (i % 2)), "#4f9a45")
				_ball(v, Vector3.ONE * 0.13, Vector3(-0.68 + i * 0.34, 0.98, 0.12 * (i % 2)), ["#ff6f8f", "#ffd23f", "#ffffff"][(i + k) % 3])
		# --- 波普 ---
		"soup":
			_cyl(v, 1.8, 1.8, 4.6, Vector3(0, 2.3, 0), "#ffffff", 28)
			_cyl(v, 1.83, 1.83, 2.2, Vector3(0, 3.35, 0), "#ff1f3d", 28)
			_cyl(v, 1.86, 1.86, 0.16, Vector3(0, 2.25, 0), "#ffd400", 28)
			for y: float in [0.1, 4.62]:
				_torus(v, 1.66, 1.92, Vector3(0, y, 0), "#b8bcc8")
			_cyl(v, 1.7, 1.7, 0.06, Vector3(0, 4.62, 0), "#d8dbe4", 28)
			_text(v, "番茄汤", Vector3(0, 3.35, 1.88), 130, "#ffffff")
			_text(v, "ZÁ!", Vector3(0, 1.3, 1.85), 150, "#111111")
			_ball(v, Vector3(0.5, 0.5, 0.1), Vector3(0, 2.25, 1.84), "#ffd400")
		"lipstick":
			_cyl(v, 0.5, 0.5, 1.1, Vector3(0, 0.55, 0), "#151018", 18)
			_cyl(v, 0.4, 0.4, 0.5, Vector3(0, 1.3, 0), "#ffd400", 18)
			_cyl(v, 0.32, 0.32, 0.6, Vector3(0, 1.85, 0), "#ff1f6e", 18)
			_ball(v, Vector3(0.32, 0.45, 0.32), Vector3(0, 2.15, 0), "#ff1f6e")
		"bubble":
			_star(v, 1.25, 0.4, Vector3(0, 1.2, 0), ["#ffffff", "#ffe100", "#28d2f2"][k % 3], 11, 0.0, 0.72)
			_text(v, ["WOW!", "BAM!", "NO!"][k % 3], Vector3(0, 1.2, 0.22), 95, "#ff1f3d" if k % 3 != 1 else "#1b1bd0")
			_cyl(v, 0.12, 0.12, 0.5, Vector3(0, 0.2, 0), "#151018", 8)
		"burger":
			_cyl(v, 0.85, 0.95, 0.35, Vector3(0, 0.18, 0), "#f0a63a", 20)
			_cyl(v, 1.0, 1.0, 0.14, Vector3(0, 0.42, 0), "#38c24a", 9)
			_cyl(v, 0.93, 0.93, 0.24, Vector3(0, 0.6, 0), "#6b2d1a", 20)
			_box(v, Vector3(1.5, 0.08, 1.5), Vector3(0, 0.76, 0), "#ffdf00", Vector3(0, 0.6, 0))
			_ball(v, Vector3(0.98, 0.62, 0.98), Vector3(0, 0.78, 0), "#f5ae42")
		"banana":
			for i: int in range(7):
				var a: float = lerpf(PI * 1.08, PI * 1.92, i / 6.0)
				var r: float = [0.14, 0.24, 0.3, 0.32, 0.3, 0.24, 0.13][i]
				_ball(v, Vector3(0.26, r, r), Vector3(cos(a) * 0.95, 1.2 + sin(a) * 0.95, 0), "#ffe100")
			_cyl(v, 0.1, 0.08, 0.3, Vector3(0.98, 1.2, 0), "#1c1410", 8)
		# --- 水墨 ---
		"pavilion":
			_cyl(v, 2.4, 2.4, 0.35, Vector3(0, 0.18, 0), "#b7b0a0", 6)
			for i: int in range(6):
				var a: float = TAU * i / 6.0
				_cyl(v, 0.12, 0.12, 2.3, Vector3(cos(a) * 1.8, 1.5, sin(a) * 1.8), "#a8322a", 10)
			_cyl(v, 2.65, 0.9, 0.75, Vector3(0, 2.95, 0), "#3c3c3f", 6)
			_cyl(v, 2.75, 2.65, 0.12, Vector3(0, 2.56, 0), "#1f1f21", 6)
			_cyl(v, 1.2, 0.1, 0.75, Vector3(0, 3.6, 0), "#3c3c3f", 6)
			_ball(v, Vector3.ONE * 0.2, Vector3(0, 4.05, 0), "#c4281e")
			_cyl(v, 0.6, 0.6, 0.1, Vector3(0, 0.95, 0), "#8b857a", 12)
			_cyl(v, 0.18, 0.25, 0.6, Vector3(0, 0.65, 0), "#8b857a", 8)
		"lantern":
			_box(v, Vector3(0.8, 0.2, 0.8), Vector3(0, 0.1, 0), "#8e897e")
			_cyl(v, 0.2, 0.17, 0.8, Vector3(0, 0.6, 0), "#a39d90", 6)
			_box(v, Vector3(0.62, 0.42, 0.62), Vector3(0, 1.2, 0), "#b8b2a4")
			_box(v, Vector3(0.3, 0.26, 0.66), Vector3(0, 1.2, 0), "#c4281e")
			_cyl(v, 0.68, 0.16, 0.32, Vector3(0, 1.57, 0), "#4a4a4c", 4, Vector3(0, PI * 0.25, 0))
			_ball(v, Vector3.ONE * 0.1, Vector3(0, 1.78, 0), "#4a4a4c")
		"rock":
			for d: Array in [[Vector3(0.0, 0.75, 0.0), Vector3(0.5, 0.95, 0.42)], [Vector3(-0.55, 0.45, 0.15), Vector3(0.42, 0.55, 0.42)], [Vector3(0.55, 0.38, 0.1), Vector3(0.45, 0.45, 0.4)]]:
				var s := SphereMesh.new()
				s.radius = 1.0
				s.height = 2.0
				s.radial_segments = 7
				s.rings = 3
				var mi: MeshInstance3D = _add(v, s, d[0], "#6f6c66", Vector3(0.2, k * 0.8, 0.15))
				mi.scale = d[1]
		"bamboo":
			for i: int in range(5):
				var x: float = -0.45 + i * 0.22
				var h: float = 2.2 + 0.7 * absf(sin(i * 2.1 + k))
				_cyl(v, 0.07, 0.055, h, Vector3(x, h * 0.5, 0.25 * sin(i * 1.7)), "#5d6a58", 6, Vector3(0, 0, 0.05 * (i - 2)))
				for j: int in range(3):
					_prism(v, Vector3(0.16, 0.75, 0.02), Vector3(x + 0.25 * (1.0 if j % 2 == 0 else -1.0), h * (0.6 + 0.16 * j), 0.25 * sin(i * 1.7)), "#3f4a3c", Vector3(0, 0, (2.1 if j % 2 == 0 else -2.1)))
		# --- 三色格子 ---
		"cubes":
			_box(v, Vector3(4.2, 1.2, 4.2), Vector3(0, 0.6, 0), "#f4f1e8")
			_box(v, Vector3(2.4, 1.6, 2.6), Vector3(-0.7, 2.0, 0.4), "#e2231a")
			_box(v, Vector3(1.5, 1.0, 3.2), Vector3(1.2, 1.7, -0.2), "#1f49b6")
			_box(v, Vector3(1.8, 1.0, 1.4), Vector3(0.4, 3.3, 0.2), "#f7c900")
			_box(v, Vector3(0.8, 0.8, 0.8), Vector3(0.0, 4.2, 0.2), "#141414")
			_box(v, Vector3(4.4, 0.16, 0.2), Vector3(0, 1.2, 2.1), "#141414")
		"tower_r":
			_box(v, Vector3(1.4, 1.2, 1.4), Vector3(0, 0.6, 0), "#e2231a")
			_box(v, Vector3(0.9, 0.7, 0.9), Vector3(0.1, 1.55, 0), "#f4f1e8")
			_box(v, Vector3(0.6, 0.5, 0.6), Vector3(-0.1, 2.15, 0), "#1f49b6")
		"tower_b":
			_box(v, Vector3(2.0, 0.8, 1.2), Vector3(0, 0.4, 0), "#1f49b6")
			_box(v, Vector3(0.9, 0.6, 1.0), Vector3(-0.4, 1.1, 0), "#f7c900")
		"tower_y":
			_box(v, Vector3(1.2, 1.0, 1.8), Vector3(0, 0.5, 0), "#f7c900")
			_box(v, Vector3(0.9, 0.8, 0.9), Vector3(0, 1.4, -0.3), "#e2231a")
		# --- 星夜 ---
		"windmill":
			_cyl(v, 1.6, 1.0, 3.6, Vector3(0, 1.8, 0), "#c98f4a", 8)
			_cyl(v, 1.25, 0.1, 1.2, Vector3(0, 4.2, 0), "#2f4fa0", 8)
			_box(v, Vector3(0.7, 1.2, 0.3), Vector3(0, 0.6, 1.45), "#5a3a22")
			var w: MeshInstance3D = _add(v, SphereMesh.new(), Vector3(0, 1.9, 1.2), "#ffd84a", Vector3.ZERO, 1.2)
			w.scale = Vector3(0.6, 0.7, 0.3)
			var hub := StageSpinner.new()
			hub.position = Vector3(0, 3.7, 1.25)
			v.add_child(hub)
			_cyl(hub, 0.2, 0.2, 0.4, Vector3.ZERO, "#5a3a22", 10, Vector3(PI * 0.5, 0, 0))
			for i: int in range(4):
				var arm := Node3D.new()
				arm.rotation.z = PI * 0.5 * i + 0.4
				hub.add_child(arm)
				_box(arm, Vector3(0.12, 2.4, 0.1), Vector3(0, 1.2, 0.1), "#5a3a22")
				_box(arm, Vector3(0.62, 1.8, 0.05), Vector3(0.32, 1.4, 0.1), "#f3e2b0")
		"sunflower":
			_cyl(v, 0.32, 0.45, 0.8, Vector3(0, 0.4, 0), "#d9a23a", 14)
			for i: int in range(4):
				var a: float = TAU * i / 4.0 + 0.5
				var h: float = 1.7 + 0.35 * (i % 2)
				_cyl(v, 0.05, 0.05, 1.2, Vector3(cos(a) * 0.22, 1.1, sin(a) * 0.22), "#4c7a3c", 6)
				var head := Node3D.new()
				head.position = Vector3(cos(a) * 0.42, h, sin(a) * 0.42 + 0.1)
				head.rotation.x = -0.5
				v.add_child(head)
				_star(head, 0.42, 0.08, Vector3.ZERO, "#ffc21f", 9, 0.15, 0.62)
				_cyl(head, 0.18, 0.18, 0.14, Vector3(0, 0, 0.04), "#6b3a18", 12, Vector3(PI * 0.5, 0, 0))
		"hay":
			_ball(v, Vector3(0.95, 0.85, 0.95), Vector3(0, 0.6, 0), "#e0a93a")
			_cyl(v, 0.95, 0.12, 0.9, Vector3(0, 1.15, 0), "#efc458", 14)
		"star_lamp":
			_cyl(v, 0.3, 0.2, 0.25, Vector3(0, 0.12, 0), "#1d2c66", 8)
			_cyl(v, 0.07, 0.07, 2.1, Vector3(0, 1.1, 0), "#1d2c66", 8)
			_star(v, 0.5, 0.25, Vector3(0, 2.45, 0), "#ffe27a", 5, 1.6)
			for i: int in range(3):
				_torus(v, 0.62 + i * 0.0, 0.68, Vector3(0, 2.45, 0), "#7fb2ff", Vector3(PI * 0.5, 0, 0))
		# --- 黑板 ---
		"globe":
			_cyl(v, 1.3, 1.1, 0.35, Vector3(0, 0.18, 0), "#e8c27a", 20)
			_cyl(v, 0.18, 0.18, 0.9, Vector3(0, 0.75, 0), "#e8c27a", 10)
			_ball(v, Vector3.ONE * 1.65, Vector3(0, 2.85, 0), "#8ac6e8")
			for d: Array in [[Vector3(-0.5, 0.7, 1.2), Vector3(0.75, 0.55, 0.4)], [Vector3(0.75, -0.2, 1.15), Vector3(0.5, 0.7, 0.4)], [Vector3(-0.8, -0.7, 1.0), Vector3(0.4, 0.35, 0.35)], [Vector3(0.3, 1.25, 0.6), Vector3(0.6, 0.3, 0.5)]]:
				_ball(v, d[1], Vector3(0, 2.85, 0) + (d[0] as Vector3), "#9ad6a4")
			_torus(v, 1.8, 1.95, Vector3(0, 2.85, 0), "#ffe98a", Vector3(PI * 0.5, 0, 0.4))
		"chalks":
			for i: int in range(4):
				_cyl(v, 0.24, 0.2, 1.3 + 0.35 * (i % 2), Vector3(-0.5 + i * 0.35, 0.75, 0.2 * sin(i * 2.0)), ["#ffffff", "#ffd4de", "#ffe98a", "#bfe4ff"][i], 12, Vector3(0.12 * sin(i * 3.0), 0, 0.16 * (i - 1.5) * -0.6))
			_box(v, Vector3(1.6, 0.5, 1.0), Vector3(0, 0.25, 0), "#e58ba0")
		"eraser":
			_box(v, Vector3(2.0, 0.45, 1.0), Vector3(0, 0.62, 0), "#c98f4a")
			_box(v, Vector3(1.95, 0.42, 0.95), Vector3(0, 0.21, 0), "#f2f2ee")
			_text(v, "值日生", Vector3(0, 0.63, 0.51), 44, "#ffffff")
		"books":
			var ys: float = 0.0
			for i: int in range(5):
				_box(v, Vector3(1.5 - 0.1 * (i % 2), 0.27, 1.05), Vector3(0.08 * sin(i * 2.6 + k), ys + 0.14, 0), ["#e58ba0", "#8ac6e8", "#efd56a", "#9ad6a4", "#f0a868"][(i + k) % 5], Vector3(0, 0.2 * sin(i * 1.9 + k), 0))
				ys += 0.29
		"triangle":
			var out := PackedVector2Array([Vector2(-1.05, 0.0), Vector2(1.05, 0.0), Vector2(-1.05, 1.9)])
			_poly(v, out, 0.14, Vector3(0, 0.05, 0), "#ffe98a")
			_prism(v, Vector3(0.7, 0.7, 0.17), Vector3(-0.45, 0.62, 0), "#28503f")
		# --- 蜡笔 ---
		"castle":
			_box(v, Vector3(3.4, 2.2, 2.4), Vector3(0, 1.1, 0), "#ffb3c8")
			for i: int in range(5):
				_box(v, Vector3(0.4, 0.4, 0.4), Vector3(-1.4 + i * 0.7, 2.4, 1.0), "#ff8fae")
			for x: float in [-1.9, 1.9]:
				_cyl(v, 0.72, 0.72, 3.1, Vector3(x, 1.55, 0.7), "#ffe08a", 14)
				_cyl(v, 0.95, 0.05, 1.3, Vector3(x, 3.75, 0.7), "#5aa9ff", 14)
				_box(v, Vector3(0.3, 0.5, 0.1), Vector3(x, 2.2, 1.42), "#7a4b8c")
			_cyl(v, 0.9, 0.9, 1.4, Vector3(0, 2.9, -0.4), "#c9a0ff", 14)
			_cyl(v, 1.15, 0.05, 1.3, Vector3(0, 4.2, -0.4), "#ff5a4f", 14)
			_cyl(v, 0.55, 0.55, 0.2, Vector3(0, 1.0, 1.2), "#8a5a3c", 16, Vector3(PI * 0.5, 0, 0))
			_box(v, Vector3(1.1, 1.0, 0.2), Vector3(0, 0.5, 1.2), "#8a5a3c")
		"crayon":
			var cc: String = ["#ff5a4f", "#4aa8ff", "#4fc36a", "#ffb72e", "#a46bff"][k % 5]
			_cyl(v, 0.42, 0.42, 2.0, Vector3(0, 1.0, 0), cc, 16)
			_cyl(v, 0.44, 0.44, 1.2, Vector3(0, 1.0, 0), "#fff3da", 16)
			_cyl(v, 0.45, 0.45, 0.16, Vector3(0, 1.35, 0), cc, 16)
			_cyl(v, 0.45, 0.45, 0.16, Vector3(0, 0.65, 0), cc, 16)
			_cyl(v, 0.36, 0.1, 0.7, Vector3(0, 2.35, 0), cc, 16)
		"mushroom":
			_cyl(v, 0.42, 0.32, 0.95, Vector3(0, 0.48, 0), "#fff3da", 14)
			_ball(v, Vector3(0.98, 0.72, 0.98), Vector3(0, 1.0, 0), ["#ff5a4f", "#a46bff", "#ff8fc0"][k % 3])
			for i: int in range(5):
				var a: float = TAU * i / 5.0
				_ball(v, Vector3(0.17, 0.12, 0.17), Vector3(cos(a) * 0.62, 1.52, sin(a) * 0.62), "#ffffff")
			_ball(v, Vector3(0.2, 0.12, 0.2), Vector3(0, 1.7, 0), "#ffffff")
		"blocks":
			_box(v, Vector3(0.85, 0.85, 0.85), Vector3(-0.46, 0.43, 0), "#4aa8ff")
			_box(v, Vector3(0.85, 0.85, 0.85), Vector3(0.46, 0.43, 0), "#ffb72e")
			_prism(v, Vector3(1.0, 0.7, 0.8), Vector3(0, 1.62, 0), "#ff5a4f")
			_box(v, Vector3(0.85, 0.42, 0.85), Vector3(0, 1.07, 0), "#4fc36a")
			_text(v, "A", Vector3(-0.46, 0.43, 0.44), 80, "#ffffff")
			_text(v, "B", Vector3(0.46, 0.43, 0.44), 80, "#ffffff")
		"lolly":
			_cyl(v, 0.07, 0.07, 1.8, Vector3(0, 0.9, 0), "#fff3da", 8)
			_cyl(v, 0.62, 0.62, 0.22, Vector3(0, 2.0, 0), ["#ff7ab0", "#5fd0c0", "#ffb72e"][k % 3], 24, Vector3(PI * 0.5, 0, 0))
			_torus(v, 0.3, 0.42, Vector3(0, 2.0, 0.1), "#ffffff", Vector3(PI * 0.5, 0, 0))
		# --- 莲池 ---
		"bridge":
			_cyl(v, 2.5, 2.5, 0.16, Vector3(0, 0.08, 0), "#6fa3b0", 26)
			_torus(v, 2.35, 2.62, Vector3(0, 0.12, 0), "#cfc3b4")
			for i: int in range(9):
				var a: float = lerpf(PI * 0.90, PI * 0.10, i / 8.0)
				var at := Vector3(cos(a) * 2.5, sin(a) * 1.9 - 0.35, 0)
				_box(v, Vector3(0.72, 0.14, 1.5), at, "#8fb79a", Vector3(0, 0, a - PI * 0.5))
				for z: float in [-0.72, 0.72]:
					_box(v, Vector3(0.09, 0.75, 0.09), at + Vector3(0, 0.42, z), "#7aa88c")
					_box(v, Vector3(0.72, 0.09, 0.1), at + Vector3(0, 0.8, z), "#a9cdb0", Vector3(0, 0, a - PI * 0.5))
			for i: int in range(7):
				var a: float = TAU * i / 7.0 + 0.3
				_cyl(v, 0.36, 0.36, 0.05, Vector3(cos(a) * 1.8, 0.2, sin(a) * 1.75), "#6d9a62", 12)
				if i % 2 == 0:
					_ball(v, Vector3(0.17, 0.15, 0.17), Vector3(cos(a) * 1.8, 0.32, sin(a) * 1.75), "#f3a9bf")
		"easel":
			for x: float in [-0.5, 0.5]:
				_cyl(v, 0.05, 0.05, 2.3, Vector3(x, 1.1, 0.12), "#8a6040", 6, Vector3(-0.14, 0, -x * 0.28))
			_cyl(v, 0.05, 0.05, 2.2, Vector3(0, 1.05, -0.35), "#8a6040", 6, Vector3(0.34, 0, 0))
			_box(v, Vector3(1.4, 1.05, 0.08), Vector3(0, 1.5, 0.22), "#f6efe2", Vector3(-0.14, 0, 0))
			for i: int in range(6):
				_box(v, Vector3(0.36, 0.2, 0.04), Vector3(-0.44 + (i % 3) * 0.44, 1.32 + (i / 3) * 0.36, 0.28), ["#7fb0c4", "#e58fa8", "#9cbf86", "#e9c98a", "#a99bd0", "#6d9aa8"][(i + k) % 6], Vector3(-0.14, 0, 0))
			_box(v, Vector3(1.5, 0.08, 0.2), Vector3(0, 0.93, 0.34), "#8a6040")
		"lilypot":
			_cyl(v, 0.7, 0.95, 0.75, Vector3(0, 0.38, 0), "#7f9fb8", 18)
			_cyl(v, 0.88, 0.88, 0.06, Vector3(0, 0.76, 0), "#5f93a0", 18)
			for i: int in range(4):
				var a: float = TAU * i / 4.0 + k
				_cyl(v, 0.3, 0.3, 0.05, Vector3(cos(a) * 0.5, 0.82, sin(a) * 0.5), "#7daa6a", 10)
			for i: int in range(6):
				var a: float = TAU * i / 6.0
				_ball(v, Vector3(0.12, 0.24, 0.12), Vector3(cos(a) * 0.16, 0.98, sin(a) * 0.16), ["#f29ab6", "#ffffff", "#c9a5dc"][k % 3])
		"parasol":
			_cyl(v, 0.45, 0.45, 0.14, Vector3(0, 0.07, 0), "#d8cdbc", 12)
			_cyl(v, 0.05, 0.05, 2.2, Vector3(0, 1.1, 0), "#f1e6d4", 6)
			_cyl(v, 1.15, 0.05, 0.6, Vector3(0, 2.15, 0), ["#f0b6c4", "#bcd6c8", "#d3c2e4"][k % 3], 10)
			_cyl(v, 1.2, 1.15, 0.12, Vector3(0, 1.82, 0), "#fbf3e6", 10)
		"arch":
			for i: int in range(13):
				var a: float = PI * i / 12.0
				var at := Vector3(cos(a) * 1.0, 1.4 + sin(a) * 1.0, 0)
				_ball(v, Vector3(0.3, 0.3, 0.28), at, "#7fa877")
				_ball(v, Vector3.ONE * 0.15, at + Vector3(0.1 * sin(i * 3.0), 0.08, 0.25), ["#ef8fab", "#fff4ea", "#c79ad8"][(i + k) % 3])
			for x: float in [-1.0, 1.0]:
				for i: int in range(3):
					_ball(v, Vector3(0.28, 0.3, 0.26), Vector3(x, 0.3 + i * 0.42, 0), "#7fa877")
					_ball(v, Vector3.ONE * 0.13, Vector3(x, 0.4 + i * 0.42, 0.24), "#ef8fab")
		# --- 浮世 ---
		"torii":
			for x: float in [-1.7, 1.7]:
				_cyl(v, 0.42, 0.42, 0.4, Vector3(x, 0.2, 0), "#2a2f3a", 12)
				_cyl(v, 0.28, 0.24, 4.1, Vector3(x, 2.2, 0), "#d8432e", 12, Vector3(0, 0, x * 0.02))
			_box(v, Vector3(4.2, 0.3, 0.32), Vector3(0, 3.2, 0), "#d8432e")
			_box(v, Vector3(4.7, 0.34, 0.5), Vector3(0, 4.15, 0), "#d8432e")
			_box(v, Vector3(5.0, 0.22, 0.7), Vector3(0, 4.42, 0), "#23303f")
			for x: float in [-2.35, 2.35]:
				_box(v, Vector3(0.6, 0.2, 0.68), Vector3(x, 4.52, 0), "#23303f", Vector3(0, 0, x * 0.12))
			_box(v, Vector3(0.6, 0.7, 0.36), Vector3(0, 3.68, 0), "#23303f")
			_cyl(v, 0.14, 0.14, 3.4, Vector3(0, 2.75, 0.12), "#e9dcb4", 8, Vector3(0, 0, PI * 0.5))
			for i: int in range(4):
				_prism(v, Vector3(0.3, 0.6, 0.04), Vector3(-1.05 + i * 0.7, 2.35, 0.2), "#fbf5e4", Vector3(0, 0, PI))
		"barrels":
			for d: Array in [[-0.55, 0.5], [0.55, 0.5], [0.0, 1.45]]:
				_cyl(v, 0.5, 0.5, 0.9, Vector3(d[0], d[1], 0), "#efe3c4", 16)
				for y: float in [-0.36, 0.36]:
					_cyl(v, 0.53, 0.53, 0.1, Vector3(d[0], d[1] + y, 0), "#b98f4e", 16)
				_ball(v, Vector3(0.2, 0.2, 0.05), Vector3(d[0], d[1], 0.5), ["#d8432e", "#27507c"][k % 2])
		"paperlamp":
			_box(v, Vector3(0.6, 0.2, 0.6), Vector3(0, 0.1, 0), "#2a2f3a")
			_cyl(v, 0.07, 0.07, 1.2, Vector3(0, 0.7, 0), "#2a2f3a", 8)
			for i: int in range(4):
				_cyl(v, 0.36 if i in [0, 3] else 0.42, 0.42 if i in [0, 3] else 0.42, 0.25, Vector3(0, 1.35 + i * 0.25, 0), "#fbeecb" if k % 2 == 0 else "#e0563f", 14)
			_cyl(v, 0.3, 0.3, 0.08, Vector3(0, 2.28, 0), "#2a2f3a", 14)
		"koi":
			_cyl(v, 0.06, 0.05, 3.7, Vector3(-0.7, 1.85, 0), "#3a2c22", 8)
			_ball(v, Vector3.ONE * 0.14, Vector3(-0.7, 3.75, 0), "#e9b93c")
			for j: int in range(2):
				var c: String = ["#27507c", "#d8432e"][(j + k) % 2]
				var y: float = 3.2 - j * 1.05
				_ball(v, Vector3(0.75, 0.32, 0.26), Vector3(0.1, y, 0), c)
				_prism(v, Vector3(0.6, 0.5, 0.1), Vector3(0.95, y, 0), c, Vector3(0, 0, PI * 0.5))
				_ball(v, Vector3.ONE * 0.12, Vector3(-0.38, y + 0.08, 0.2), "#ffffff")
				_ball(v, Vector3.ONE * 0.06, Vector3(-0.41, y + 0.08, 0.31), "#14202e")
		"boat":
			var hull := PackedVector2Array([Vector2(-1.55, 0.75), Vector2(-1.1, 0.05), Vector2(1.1, 0.05), Vector2(1.55, 0.95), Vector2(1.2, 0.6), Vector2(-1.2, 0.6)])
			_poly(v, hull, 1.0, Vector3.ZERO, "#b98f5a")
			_box(v, Vector3(2.2, 0.1, 0.8), Vector3(0, 0.62, 0), "#8a6238")
			_cyl(v, 0.05, 0.05, 2.4, Vector3(0.2, 0.85, 0.3), "#5c4228", 6, Vector3(0, 0.3, PI * 0.5))
		# --- 黑白旧档案 ---
		"mast":
			_cyl(v, 1.7, 1.7, 0.5, Vector3(0, 0.25, 0), "#8a8a8a", 10)
			_cyl(v, 0.24, 0.16, 6.0, Vector3(0, 3.1, 0), "#d8d8d8", 10)
			for d: Array in [[2.4, 3.0, 1.2], [4.2, 2.4, 1.0]]:
				_cyl(v, 0.08, 0.08, float(d[1]) + 0.3, Vector3(0, float(d[0]) + float(d[2]) * 0.5, 0.18), "#d8d8d8", 8, Vector3(0, 0, PI * 0.5))
				var sail: MeshInstance3D = _ball(v, Vector3(float(d[1]) * 0.5, float(d[2]) * 0.62, 0.42), Vector3(0, float(d[0]), 0.24), "#f4f4f4")
				sail.rotation.x = 0.1
			_cyl(v, 0.5, 0.62, 0.5, Vector3(0, 5.5, 0), "#5a5a5a", 10)
			for i: int in range(4):
				var a: float = TAU * i / 4.0 + PI * 0.25
				_cyl(v, 0.03, 0.03, 5.2, Vector3(cos(a) * 0.85, 2.7, sin(a) * 0.85), "#ffffff", 4, Vector3(sin(a) * -0.3, 0, cos(a) * 0.3))
		"keg":
			_cyl(v, 0.52, 0.64, 0.8, Vector3(0, 0.4, 0), "#9a9a9a", 14)
			_cyl(v, 0.64, 0.52, 0.8, Vector3(0, 1.2, 0), "#9a9a9a", 14)
			for y: float in [0.25, 0.8, 1.35]:
				_cyl(v, 0.66, 0.66, 0.1, Vector3(0, y, 0), "#f4f4f4", 14)
		"anchor":
			_cyl(v, 0.12, 0.12, 1.9, Vector3(0, 1.2, 0), "#e8e8e8", 8)
			_torus(v, 0.16, 0.32, Vector3(0, 2.2, 0), "#e8e8e8", Vector3(PI * 0.5, 0, 0))
			_cyl(v, 0.09, 0.09, 1.1, Vector3(0, 1.75, 0), "#e8e8e8", 8, Vector3(0, 0, PI * 0.5))
			for i: int in range(9):
				var a: float = lerpf(PI * 1.08, PI * 1.92, i / 8.0)
				_ball(v, Vector3(0.17, 0.17, 0.14), Vector3(cos(a) * 0.85, 1.05 + sin(a) * 0.85, 0), "#e8e8e8")
			for x: float in [-1.0, 1.0]:
				_prism(v, Vector3(0.45, 0.5, 0.14), Vector3(x * 0.88, 0.95, 0), "#e8e8e8")
		"chest":
			_box(v, Vector3(1.7, 0.75, 1.0), Vector3(0, 0.38, 0), "#7a7a7a")
			_cyl(v, 0.5, 0.5, 1.7, Vector3(0, 0.75, 0), "#8a8a8a", 14, Vector3(0, 0, PI * 0.5))
			for x: float in [-0.6, 0.6]:
				_cyl(v, 0.53, 0.53, 0.16, Vector3(x, 0.75, 0), "#f4f4f4", 14, Vector3(0, 0, PI * 0.5))
				_box(v, Vector3(0.16, 0.75, 1.05), Vector3(x, 0.38, 0), "#f4f4f4")
			_box(v, Vector3(0.3, 0.34, 0.1), Vector3(0, 0.72, 0.53), "#ffffff")
		"beacon":
			_cyl(v, 0.5, 0.36, 1.7, Vector3(0, 0.85, 0), "#f0f0f0", 12)
			_cyl(v, 0.46, 0.42, 0.36, Vector3(0, 0.95, 0), "#3a3a3a", 12)
			_cyl(v, 0.55, 0.55, 0.12, Vector3(0, 1.75, 0), "#3a3a3a", 12)
			_cyl(v, 0.3, 0.3, 0.55, Vector3(0, 2.08, 0), "#ffffff", 10, Vector3.ZERO)
			_cyl(v, 0.48, 0.06, 0.4, Vector3(0, 2.55, 0), "#5a5a5a", 12)

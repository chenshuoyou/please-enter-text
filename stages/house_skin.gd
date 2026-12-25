class_name HouseSkin
extends RefCounted
## 画中世界的房子：墙面换成这幅画的手绘立面，屋顶按画风另盖一种。
## 只换样子：墙的血量、碰撞、怎么塌都不动。现实世界不走这里。

## form 屋顶盖法：tile 翘檐瓦顶  cottage 花园小屋  gables 一排山墙朝街的尖顶  stepped 阶梯山墙  flat_pop 平顶加大招牌  planes 错开的色板  toy 小孩画的尖顶
## tints 每栋轮着用的屋顶色（乘在瓦片贴图上），trim 檐口和屋脊，win 窗里的光，bits 碎块的颜色
const HOUSES := {
	"ink": {"form": "tile", "curve": 0.55, "up": 0.85, "rise": 0.42, "tints": ["#a9a7a4", "#94928f", "#b4b2ae"], "trim": "#2a2a2c", "win": "#d9cfb8", "plain": "#f1eee6", "bits": ["#efece4", "#4a4a4d"]},
	"ukiyo": {"form": "tile", "curve": 0.35, "up": 0.45, "rise": 0.46, "tints": ["#ffffff", "#ffffff", "#e8f0ff"], "trim": "#1d3350", "win": "#ffdf9a", "plain": "#f0e4c6", "bits": ["#efe2c2", "#5b4030"]},
	"monet": {"form": "cottage", "curve": 0.12, "up": 0.0, "rise": 0.62, "tints": ["#ffffff", "#ffe9ee", "#ffffff"], "trim": "#f3ece2", "win": "#fff0c0", "plain": "#f2e2de", "bits": ["#f0cfcb", "#8fae8c"]},
	"star": {"form": "gables", "lit": 1.6, "glow": 1.7, "curve": 0.10, "up": 0.0, "rise": 1.25, "crooked": true, "tints": ["#ffffff", "#ffffff", "#fff0d0"], "trim": "#1a2a5e", "win": "#ffd84a", "plain": "#c9a55a", "bits": ["#d9a63c", "#28468c"]},
	"riso": {"form": "gables", "curve": 0.0, "up": 0.0, "rise": 0.9, "tints": ["#ffffff"], "trim": "#f6f0e2", "win": "#ffd66a", "plain": "#f6f0e2", "bits": ["#f3a79e", "#3a5f8a"]},
	"infra": {"form": "cottage", "villa": true, "curve": 0.0, "up": 0.0, "rise": 0.60, "tints": ["#ffffff", "#dfe8ea", "#c4d2d6"], "trim": "#e4e6e2", "win": "#f0e6cc", "plain": "#dcdeda", "bits": ["#dcdeda", "#5e7078"]},
	"comic": {"form": "cottage", "villa": true, "curve": 0.0, "up": 0.0, "rise": 0.64, "tints": ["#ffffff", "#ff9ac0", "#ffe08a"], "trim": "#ffe8c4", "win": "#ffe04a", "plain": "#ffe0b4", "bits": ["#ffe0b4", "#ff7a1e"]},
	"topo": {"form": "terrace", "tints": ["#ffffff"], "trim": "#c9c4b4", "win": "#8fb4c4", "plain": "#e8e2d0", "bits": ["#dcc39c", "#a8694c"]},
	"neon": {"form": "planes", "cols": ["#2c2050", "#33265e", "#241a44"], "white": "#2a2048", "tints": ["#ffffff"], "trim": "#ff4a9e", "win": "#38dcff", "glow": 1.4, "plain": "#2a2048", "bits": ["#3a2c66", "#ff4a9e"]},
	"micro": {"form": "domes", "tints": ["#ffffff"], "trim": "#b8b8b8", "win": "#2a2a2a", "plain": "#a0a0a0", "bits": ["#c9b48a", "#3f6b6c"]},
	"light": {"form": "domes", "tints": ["#ffffff"], "trim": "#dcdcdc", "win": "#ffe0a0", "glow": 1.3, "plain": "#dcdcdc", "bits": ["#ffb096", "#8f8fd8"]},
	"op": {"form": "terrace", "tints": ["#ffffff"], "trim": "#d8d8d8", "win": "#ee5c33", "plain": "#d8d8d8", "bits": ["#f3efe5", "#1a1f33"]},
	"model": {"form": "planes", "cols": ["#e8e6e0", "#d0a56c", "#e8e6e0"], "white": "#f2f0ea", "tints": ["#ffffff"], "trim": "#cfa56e", "win": "#e2e6e6", "plain": "#f2f0ea", "bits": ["#f4f0e6", "#cfa874"]},
	"onebit": {"form": "stepped", "curve": 0.0, "up": 0.0, "rise": 1.15, "tints": ["#ffffff", "#cfcfcf", "#ffffff"], "trim": "#f2f2f2", "win": "#15181c", "plain": "#8a8a8a", "bits": ["#d8d8d8", "#5a5a5a"]},
	"pop": {"form": "flat_pop", "tints": ["#e0526e", "#2f9ea6", "#f2bf3c", "#5b4a9c"], "trim": "#fff3d6", "win": "#fff3b0", "plain": "#fbeccb", "bits": ["#f4d9c0", "#d8506a"]},
	"grid": {"form": "planes", "tints": ["#ffffff"], "trim": "#141414", "win": "#f5f1e4", "plain": "#f5f2ea", "bits": ["#f5f2ea", "#dc2119"]},
	"chalk": {"form": "gables", "curve": 0.0, "up": 0.0, "rise": 0.95, "tints": ["#ffb3b8", "#a9d6ff", "#ffe9a0"], "trim": "#ffffff", "win": "#ffe9a0", "plain": "#5c7a6c", "bits": ["#e8efe6", "#9fc4b0"]},
	"crayon": {"form": "toy", "curve": 0.0, "up": 0.0, "rise": 1.15, "tints": ["#ffffff"], "trim": "#ffffff", "win": "#ffe36e", "plain": "#fff0b8", "bits": ["#ffd84a", "#e8604a"]},
}
## 现实街区（只在闯关里）：住宅和板房换成彩色瓦的尖顶小楼，墙和窗还是原来的
const REAL := {"form": "gables", "curve": 0.06, "up": 0.0, "rise": 0.95, "tints": ["#e0573c", "#3f7fce", "#2fa093", "#e59a34"], "trim": "#f6ead0", "win": "#ffdf9a", "plain": "#f3e2c0", "bits": ["#f3e2c0", "#b04a34"]}
const REAL_FORMS := {"garage": "cottage", "boss_house": "cottage", "site_shack": "gables", "apartment": "gables"}
const TILE := 2.6 # 立面贴图一张正好一层楼高

static var _tex: Dictionary = {}
static var _means: Dictionary = {}

var _id: String
var _def: Dictionary
var _root: Node3D
var _mats: Array[StandardMaterial3D] = []
var _meshes: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _trim: StandardMaterial3D
var _wall_up: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


static func active() -> bool:
	return StageRun.active and HOUSES.has(StageRun.skin()) and tex(StageRun.skin(), "wall_a") != null


static func tiled(cfg: Dictionary) -> bool:
	return StageRun.active and StageRun.skin() == "real" and REAL_FORMS.has(String(cfg.get("template", "")))


static func tex(world_id: String, part: String) -> Texture2D:
	var p: String = "res://stages/house/%s_%s.png" % [world_id, part]
	if not _tex.has(p):
		_tex[p] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[p]


## 碎墙块的颜色：dark 是另一种深一点的
static func bit(def_col: Color, dark: bool = false) -> Color:
	return Color(HOUSES[StageRun.skin()]["bits"][1 if dark else 0]) if active() else def_col


## 共用的墙材质整套换掉
static func apply_walls(m: Dictionary) -> void:
	var w: String = StageRun.skin()
	var d: Dictionary = HOUSES[w]
	for k: String in ["brick", "plaster", "concrete"]:
		var part: String = "wall_a" if k == "brick" else "wall_b"
		for sub: String in ["_wall", "_lintel"]:
			_facade(m[k + sub] as StandardMaterial3D, tex(w, part))
		(m[k + "_top"] as StandardMaterial3D).albedo_color = Color(d["trim"])
	for sub: String in ["_wall", "_lintel"]:
		var mt := m["metal" + sub] as StandardMaterial3D
		mt.albedo_color = Color(d["bits"][1]).lightened(0.25)
		mt.metallic = 0.0
		mt.roughness = 0.9
	(m["metal_top"] as StandardMaterial3D).albedo_color = Color(d["trim"])
	(m["metal_top"] as StandardMaterial3D).metallic = 0.0
	(m["pillar_cap"] as StandardMaterial3D).albedo_color = Color(d["trim"])


## 能砸的窗：玻璃改成不透明的，画风滤镜才管得到它
static func apply_window(frame: StandardMaterial3D, glass: StandardMaterial3D) -> void:
	var d: Dictionary = HOUSES[StageRun.skin()]
	frame.albedo_color = Color(d["trim"])
	glass.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	glass.albedo_color = Color(d["win"]).darkened(0.55) # 玻璃贴图偏蓝，底色压暗，靠自发光出颜色
	glass.emission = Color(d["win"])
	glass.emission_energy_multiplier = 0.7 * float(d.get("glow", 1.0))
	glass.metallic = 0.0
	glass.roughness = 1.0


## 按世界坐标贴，几块墙板拼起来是一整面画，门窗上方也对得上
static func _facade(mat: StandardMaterial3D, t: Texture2D) -> void:
	mat.albedo_texture = t
	var k: float = (HOUSES.get(StageRun.skin(), REAL) as Dictionary).get("lit", 1.0)
	mat.albedo_color = Color(k, k * 0.97, k * 0.9) if k > 1.0 else Color.WHITE
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 60.0
	mat.uv1_scale = Vector3.ONE / TILE
	mat.roughness = 1.0
	mat.metallic = 0.0


func build(parent: Node3D, cfg: Dictionary, wb: Rect2, base_y: float) -> Dictionary:
	_id = StageRun.skin()
	_def = HOUSES.get(_id, REAL)
	var bid: String = String(cfg.get("id", "building"))
	_rng.seed = hash(bid + _id)
	_root = Node3D.new()
	_root.name = "Roof_%s" % bid
	parent.add_child(_root)
	var y0: float = base_y + Tuning.WALL_HEIGHT
	var tints: Array = _def["tints"]
	var tint := Color(tints[_rng.randi() % tints.size()])
	var main: StandardMaterial3D = _roof_mat(tint)
	_trim = _flat(Color(_def["trim"]))
	_wall_up = _flat(Color.WHITE)
	_facade(_wall_up, tex(_id, "wall_up"))
	var c := Vector3(wb.get_center().x, y0, wb.get_center().y)
	var tall: bool = String(cfg.get("template", "")) in ["library", "school_building", "apartment"]
	var top: float = y0
	match String(REAL_FORMS.get(String(cfg.get("template", "")), "gables")) if _id == "real" else String(_def["form"]):
		"tile":
			top = _form_tile(c, wb.size, main, tall)
		"cottage":
			top = _form_cottage(c, wb.size, main, tall)
		"gables", "stepped", "toy":
			top = _form_gables(c, wb.size, tall)
		"flat_pop":
			top = _form_pop(c, wb.size, main, tall)
		"planes":
			top = _form_planes(c, wb.size, tall)
		"terrace":
			top = _form_terrace(c, wb.size, tall)
		"domes":
			top = _form_domes(c, wb.size, tall)
	main.set_meta("bit", _mean(main.albedo_texture) * tint)
	return {
		"root": _root, "materials": _mats, "meshes": _meshes, "labels": _labels,
		"aabb": AABB(Vector3(wb.position.x - 0.4, base_y, wb.position.y - 0.4), Vector3(wb.size.x + 0.8, top - base_y, wb.size.y + 0.8)),
	}


## 贴图的平均色：屋顶塌下来的大块用它
static func _mean(t: Texture2D) -> Color:
	if t == null:
		return Color.WHITE
	if not _means.has(t):
		var img: Image = t.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		_means[t] = Color(img.get_pixel(0, 0), 1.0)
	return _means[t]


# === 材质和小零件 ===
func _flat(col: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats.append(m)
	return m


func _roof_mat(tint: Color, which: String = "") -> StandardMaterial3D:
	var m: StandardMaterial3D = _flat(tint)
	m.albedo_texture = tex(_id, which if which != "" else ("roof_a" if _rng.randf() < 0.62 else "roof_b"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	_root.add_child(mi)
	_meshes.append(mi)
	return mi


func _box(s: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _add(b, mat, pos, rot)


func _cyl(r0: float, r1: float, h: float, pos: Vector3, mat: Material, seg: int = 14, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := CylinderMesh.new()
	b.bottom_radius = r0
	b.top_radius = r1
	b.height = h
	b.radial_segments = seg
	b.rings = 1
	return _add(b, mat, pos, rot)


func _ball(r: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := SphereMesh.new()
	b.radius = 1.0
	b.height = 2.0
	b.radial_segments = 14
	b.rings = 7
	var mi: MeshInstance3D = _add(b, mat, pos)
	mi.scale = r
	return mi


func _text(s: String, pos: Vector3, fs: int, col: Color, rot: Vector3) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = P5Theme.heavy_font()
	l.font_size = fs
	l.pixel_size = 0.012
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.position = pos
	l.rotation = rot
	_root.add_child(l)
	_labels.append(l)


## 一扇朝南的窗：外框、窗格、里面透光
func _window(pos: Vector3, w: float, h: float, round_top: bool = false) -> void:
	var glow: StandardMaterial3D = _flat(Color(_def["win"]), 0.55 * float(_def.get("glow", 1.0)))
	if round_top:
		_cyl(w * 0.62, w * 0.62, 0.12, pos, _trim, 18, Vector3(PI * 0.5, 0, 0))
		_cyl(w * 0.48, w * 0.48, 0.16, pos, glow, 18, Vector3(PI * 0.5, 0, 0))
	else:
		_box(Vector3(w + 0.24, h + 0.24, 0.12), pos, _trim)
		_box(Vector3(w, h, 0.16), pos, glow)
	_box(Vector3(0.08, h, 0.2), pos, _trim)
	_box(Vector3(w, 0.08, 0.2), pos, _trim)


func _chimney(pos: Vector3, h: float, lean: float = 0.0) -> void:
	_box(Vector3(0.7, h, 0.7), pos + Vector3(0, h * 0.5, 0), _wall_up, Vector3(0, 0, lean))
	_box(Vector3(0.95, 0.2, 0.95), pos + Vector3(-sin(lean) * h, h, 0), _trim, Vector3(0, 0, lean))


# === 屋面：屋脊沿 x，前后两个坡 ===
## hip 0 是两头直上直下的山墙，大于 0 两头下半截也是坡。curve 越大坡越往里凹，up 是四角翘起多高
func _slopes(w: float, d: float, rise: float, curve: float, up: float, hip: float, mat: StandardMaterial3D, tile: float = 3.0) -> MeshInstance3D:
	var nx: int = clampi(ceili(w / 0.8), 6, 36)
	var nz: int = 12
	var hf := func(x: float, z: float) -> float:
		var tz: float = 1.0 - absf(z) / (d * 0.5)
		var t: float = tz
		if hip > 0.0:
			var tx: float = (w * 0.5 - absf(x)) / (d * 0.5)
			if tx < hip:
				t = minf(tz, tx)
		var y: float = rise * pow(maxf(t, 0.0), 1.0 + curve)
		return y + up * pow(absf(x) / (w * 0.5), 5.0) * pow(absf(z) / (d * 0.5), 3.0)
	# 山花的断面要落在网格线上，不然锯齿
	var xs: Array[float] = []
	for i: int in range(nx + 1):
		xs.append(-w * 0.5 + w * i / nx)
	if hip > 0.0:
		var cut: float = w * 0.5 - hip * d * 0.5
		for s: float in [-1.0, 1.0]:
			xs.append(s * cut)
			xs.append(s * (cut + 0.03))
	xs.sort()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(xs.size() - 1):
		for k: int in range(nz):
			var z0: float = -d * 0.5 + d * k / nz
			var z1: float = -d * 0.5 + d * (k + 1) / nz
			var p: Array[Vector3] = [
				Vector3(xs[i], hf.call(xs[i], z0), z0), Vector3(xs[i + 1], hf.call(xs[i + 1], z0), z0),
				Vector3(xs[i + 1], hf.call(xs[i + 1], z1), z1), Vector3(xs[i], hf.call(xs[i], z1), z1)]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var n: Vector3 = (p[tri[2]] - p[tri[0]]).cross(p[tri[1]] - p[tri[0]]).normalized()
				var side: int = (1 if n.x > 0.0 else 2) if absf(n.x) > absf(n.z) else (3 if n.z > 0.0 else 4)
				st.set_smooth_group(side)
				for v: int in tri:
					var q: Vector3 = p[v]
					var along: float = q.z if side <= 2 else q.x
					var down: float = (absf(q.x) - w * 0.5) if side <= 2 else (absf(q.z) - d * 0.5)
					st.set_uv(Vector2(along / tile, down * 1.18 / tile))
					st.add_vertex(q)
	# 檐口一圈厚度
	var ring: Array[Vector2] = []
	for x: float in xs:
		ring.append(Vector2(x, -d * 0.5))
	for k: int in range(1, nz + 1):
		ring.append(Vector2(w * 0.5, -d * 0.5 + d * k / nz))
	for i: int in range(xs.size() - 2, -1, -1):
		ring.append(Vector2(xs[i], d * 0.5))
	for k: int in range(nz - 1, 0, -1):
		ring.append(Vector2(-w * 0.5, -d * 0.5 + d * k / nz))
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(ring.size()):
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var a1 := Vector3(a.x, hf.call(a.x, a.y), a.y)
		var b1 := Vector3(b.x, hf.call(b.x, b.y), b.y)
		var a0: Vector3 = a1 - Vector3(0, 0.22, 0)
		var b0: Vector3 = b1 - Vector3(0, 0.22, 0)
		for v: Vector3 in [a1, a0, b0, a1, b0, b1]:
			edge.add_vertex(v)
	st.generate_normals()
	edge.generate_normals()
	var tm: StandardMaterial3D = _trim
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi: MeshInstance3D = _add(st.commit(), mat, Vector3.ZERO)
	var em := MeshInstance3D.new()
	em.mesh = edge.commit()
	em.material_override = tm
	mi.add_child(em)
	_meshes.append(em)
	return mi


## 三角山墙（朝南 +z）；steps 大于 0 是一级一级的阶梯
func _gable(w: float, h: float, depth: float, steps: int, mat: Material) -> MeshInstance3D:
	var pts := PackedVector2Array()
	if steps <= 0:
		pts = PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(0, h)])
	else:
		pts.append(Vector2(-w * 0.5, 0))
		pts.append(Vector2(w * 0.5, 0))
		for i: int in range(steps):
			var x: float = w * 0.5 * (1.0 - float(i) / steps)
			pts.append(Vector2(x, h * (i + 1.0) / steps))
			pts.append(Vector2(w * 0.5 * (1.0 - (i + 1.0) / steps) if i < steps - 1 else 0.0, h * (i + 1.0) / steps))
		for i: int in range(steps - 1, -1, -1):
			var x: float = w * 0.5 * (1.0 - float(i) / steps)
			if i < steps - 1:
				pts.append(Vector2(-w * 0.5 * (1.0 - (i + 1.0) / steps), h * (i + 1.0) / steps))
			pts.append(Vector2(-x, h * (i + 1.0) / steps))
	var tmp := Node3D.new()
	var src: MeshInstance3D = StageProps._poly(tmp, pts, depth, Vector3.ZERO, "#ffffff")
	var mesh: Mesh = src.mesh
	tmp.free()
	return _add(mesh, mat, Vector3.ZERO)


## 二楼：往里收一圈的一层墙，朝南开一排窗。返回二楼顶的高度
func _storey(c: Vector3, sz: Vector2, h: float) -> float:
	_box(Vector3(sz.x, h, sz.y), c + Vector3(0, h * 0.5, 0), _wall_up)
	var n: int = maxi(2, floori(sz.x / 3.2))
	for i: int in range(n):
		_window(c + Vector3(lerpf(-sz.x * 0.5, sz.x * 0.5, (i + 0.5) / n), h * 0.52, sz.y * 0.5 + 0.03), 1.2, 1.0)
	return c.y + h


# === 各种盖法 ===
func _form_tile(c: Vector3, sz: Vector2, main: StandardMaterial3D, tall: bool) -> float:
	var ov: float = 0.95
	var at: Vector3 = c
	var s: Vector2 = sz
	var curve: float = _def["curve"]
	var up: float = _def["up"]
	if tall:
		# 楼阁：下面一圈腰檐，上面再起一层小的
		_eave(c, sz, main, ov, 1.05, up * 0.8)
		s = sz - Vector2(4.4, 4.0)
		at = Vector3(c.x, _storey(c + Vector3(0, 0.75, 0), s, 2.0), c.z)
	var along_x: bool = s.x >= s.y
	var w: float = (s.x if along_x else s.y) + ov * 2.0
	var d: float = (s.y if along_x else s.x) + ov * 2.0
	var rise: float = clampf(d * 0.5 * float(_def["rise"]), 1.5, 3.0)
	var r: MeshInstance3D = _slopes(w, d, rise, curve, up, 0.42, main)
	r.position = at + Vector3(0, 0.12, 0)
	r.rotation.y = 0.0 if along_x else PI * 0.5
	# 正脊、两头的鸱吻、四条垂脊
	var half: float = w * 0.5 - 0.42 * d * 0.5
	_ridge(r, half * 2.0 + 0.3, rise)
	for sx: float in [-1.0, 1.0]:
		_child_box(r, Vector3(0.34, 0.75, 0.36), Vector3(sx * (half + 0.1), rise + 0.34, 0), Vector3(0, 0, sx * -0.35))
		if _id == "ukiyo":
			var g := StageProps._ball(r, Vector3(0.3, 0.3, 0.1), Vector3(sx * (half - 1.2), rise * 0.74, 0.0), "#d9a63c")
			g.visible = false
	if _id == "ink" and not tall:
		# 徽派马头墙：两头各一道白墙黑檐，一级一级
		for sx: float in [-1.0, 1.0]:
			for i: int in range(3):
				var hh: float = 0.75 + i * 0.62
				var len: float = d * (0.86 - 0.29 * i)
				_child_box(r, Vector3(0.34, hh, len), Vector3(sx * (w * 0.5 - 0.75), hh * 0.5 - 0.1, 0), Vector3.ZERO, _flat(Color(_def["plain"])))
				_child_box(r, Vector3(0.62, 0.14, len + 0.4), Vector3(sx * (w * 0.5 - 0.75), hh - 0.05, 0), Vector3.ZERO)
	return at.y + rise + 0.8


## 腰檐：一圈往外斜的瓦，中间是平的
func _eave(c: Vector3, sz: Vector2, main: StandardMaterial3D, ov: float, rise: float, up: float) -> void:
	var o := Vector2(sz.x * 0.5 + ov, sz.y * 0.5 + ov)
	var inn := Vector2(sz.x * 0.5 - 2.1, sz.y * 0.5 - 1.9)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cor: Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var seg: int = 14
	for e: int in range(4):
		var a: Vector2 = cor[e]
		var b: Vector2 = cor[(e + 1) % 4]
		st.set_smooth_group(e)
		for i: int in range(seg):
			var t0: float = float(i) / seg
			var t1: float = float(i + 1) / seg
			var pt := func(t: float, outer: bool) -> Vector3:
				var k: Vector2 = a.lerp(b, t) * (o if outer else inn)
				return Vector3(k.x, up * pow(absf(t * 2.0 - 1.0), 5.0) if outer else rise, k.y)
			var q: Array[Vector3] = [pt.call(t0, true), pt.call(t1, true), pt.call(t1, false), pt.call(t0, false)]
			for v: int in [0, 1, 2, 0, 2, 3]:
				var along: float = q[v].x if e % 2 == 0 else q[v].z
				st.set_uv(Vector2(along / 3.0, 0.0 if v < 2 else 1.05))
				st.add_vertex(q[v])
	st.generate_normals()
	_add(st.commit(), main, c + Vector3(0, 0.1, 0))
	_box(Vector3(o.x * 2.0 - 0.1, 0.16, o.y * 2.0 - 0.1), c + Vector3(0, 0.05, 0), _trim)


func _ridge(r: MeshInstance3D, len: float, rise: float, th: float = 0.34) -> void:
	_child_box(r, Vector3(len, 0.32, th), Vector3(0, rise + 0.1, 0), Vector3.ZERO)


func _child_box(r: Node3D, s: Vector3, pos: Vector3, rot: Vector3, mat: Material = null) -> void:
	var mi: MeshInstance3D = _box(s, Vector3.ZERO, mat if mat != null else _trim)
	mi.reparent(r, false)
	mi.position = pos
	mi.rotation = rot


func _form_cottage(c: Vector3, sz: Vector2, main: StandardMaterial3D, tall: bool) -> float:
	var villa: bool = _def.get("villa", false)
	var at: Vector3 = c
	if tall:
		at.y = _storey(c, sz - Vector2(0.2, 0.2), 2.1)
	var ov: float = 0.65
	# 宽房子拆成两截高低不一的小屋
	var parts: Array = [[0.0, sz.x, 1.0]]
	if sz.x > 12.0:
		var k: float = _rng.randf_range(0.42, 0.58)
		parts = [[-sz.x * 0.5 + sz.x * k * 0.5, sz.x * k, 1.0], [sz.x * 0.5 - sz.x * (1.0 - k) * 0.5, sz.x * (1.0 - k), 0.76]]
	var top: float = 0.0
	var idx: int = 0
	for p: Array in parts:
		var w: float = float(p[1]) + ov * 2.0
		var d: float = sz.y + ov * 2.0
		var rise: float = clampf(d * 0.5 * float(_def["rise"]), 2.2, 3.4) * float(p[2])
		var m: StandardMaterial3D = main if idx == 0 else _roof_mat(Color(_def["tints"][0]))
		var r: MeshInstance3D = _slopes(w, d, rise, _def["curve"], 0.0, 0.5 if idx == 0 else 0.0, m)
		var x: float = at.x + float(p[0])
		r.position = Vector3(x, at.y + 0.12 + idx * 0.03, at.z)
		if idx > 0:
			for sx: float in [-1.0, 1.0]:
				var g: MeshInstance3D = _gable(sz.y, rise * sz.y / d, 0.2, 0, _wall_up)
				g.position = Vector3(x + sx * (float(p[1]) * 0.5 - 0.1), at.y + 0.1, at.z)
				g.rotation.y = PI * 0.5
		_ridge(r, w - (0.5 * d if idx == 0 else 0.0), rise, 0.28)
		# 朝南的老虎窗，小尖顶
		var n: int = maxi(1, floori(w / 5.5)) if not villa else (1 if idx == 0 and w > 9.0 else 0)
		for i: int in range(n):
			var dx: float = lerpf(-w * 0.5, w * 0.5, (i + 0.5) / n) * 0.8
			var dz: float = d * 0.27
			var dy: float = rise * 0.42
			_box(Vector3(1.6, 1.5, 1.9), Vector3(x + dx, at.y + dy + 0.35, at.z + dz), _wall_up)
			_window(Vector3(x + dx, at.y + dy + 0.55, at.z + dz + 0.98), 0.8, 0.8)
			var dr: MeshInstance3D = _slopes(2.4, 2.2, 0.85, 0.0, 0.0, 0.0, m, 2.2)
			dr.rotation.y = PI * 0.5
			dr.position = Vector3(x + dx, at.y + dy + 1.12, at.z + dz)
			var g2: MeshInstance3D = _gable(1.7, 0.72, 0.1, 0, _wall_up)
			g2.position = Vector3(x + dx, at.y + dy + 1.08, at.z + dz + 0.94)
		if idx == 0 or _rng.randf() < 0.5:
			_chimney(Vector3(x - w * 0.22, at.y + rise * 0.55, at.z - d * 0.12), rise * 0.75)
		if villa: # 檐下一条厚木边
			for s: float in [-1.0, 1.0]:
				_box(Vector3(float(p[1]) + ov * 1.6, 0.16, 0.16), Vector3(x, at.y + 0.02, at.z + s * (sz.y * 0.5 + ov * 0.8)), _flat(Color(_def["bits"][1]).darkened(0.45)))
		top = maxf(top, at.y + rise)
		idx += 1
	if villa or _id == "real":
		return top + 0.6
	# 檐下一排花：绿叶团里冒粉、白、紫
	var leaf: StandardMaterial3D = _flat(Color("#7fa877"))
	var fl: Array = [_flat(Color("#ef8fab")), _flat(Color("#fff1ea")), _flat(Color("#b9a0dc"))]
	var cnt: int = int(sz.x / 1.3)
	for i: int in range(cnt):
		var x: float = c.x + lerpf(-sz.x * 0.5, sz.x * 0.5, (i + 0.5) / cnt) + _rng.randf_range(-0.2, 0.2)
		if _rng.randf() < 0.3:
			continue
		var p := Vector3(x, c.y + _rng.randf_range(-0.35, 0.1), c.z + sz.y * 0.5 + 0.55)
		_ball(Vector3(0.62, 0.36, 0.34), p, leaf)
		for k: int in range(3):
			_ball(Vector3.ONE * 0.17, p + Vector3(_rng.randf_range(-0.42, 0.42), _rng.randf_range(0.02, 0.26), 0.24), fl[_rng.randi() % 3])
	return top + 0.6


## 一排山墙朝街的房子：宽房子隔成几户，每户一个尖顶
func _form_gables(c: Vector3, sz: Vector2, tall: bool) -> float:
	var form: String = _def["form"]
	var crooked: bool = _def.get("crooked", false)
	var n: int = maxi(1, roundi(sz.x / (7.0 if form == "toy" else 5.4)))
	var uw: float = sz.x / n
	var top: float = 0.0
	var tints: Array = _def["tints"]
	var off: int = _rng.randi() % 7
	for i: int in range(n):
		var x: float = c.x - sz.x * 0.5 + uw * (i + 0.5)
		var y: float = c.y
		var up_h: float = 0.0
		if tall:
			up_h = 1.7
		elif n > 1 and (i + off) % 2 == 0:
			up_h = _rng.randf_range(0.5, 1.1)
		if up_h > 0.0:
			_box(Vector3(uw - 0.02, up_h, sz.y), Vector3(x, y + up_h * 0.5, c.z), _wall_up)
			if up_h > 1.5:
				for wx: float in [-0.25, 0.25]:
					_window(Vector3(x + wx * uw, y + up_h * 0.5, c.z + sz.y * 0.5 + 0.03), 0.9, 0.9)
			y += up_h
		var rise: float = uw * 0.5 * float(_def["rise"]) * (_rng.randf_range(0.88, 1.18) if crooked else 1.0)
		var ov: float = 0.42
		var m: StandardMaterial3D = _roof_mat(Color(tints[(i + off) % tints.size()]), "roof_a" if (i + off) % 2 == 0 else "roof_b")
		var stepped: bool = form == "stepped"
		var r: MeshInstance3D = _slopes(sz.y + (0.0 if stepped else 1.1), uw + (0.0 if stepped else ov * 1.2), rise, _def["curve"], 0.0, 0.0, m, 2.6)
		r.rotation.y = PI * 0.5
		r.position = Vector3(x, y + 0.08 + 0.02 * (i % 2), c.z)
		if crooked:
			r.rotation.z = 0.0
			r.rotation.x = _rng.randf_range(-0.05, 0.05)
		_ridge(r, sz.y + (-0.6 if stepped else 0.9), rise, 0.26)
		var gm: Material = _wall_up
		if stepped:
			for s: float in [-1.0, 1.0]:
				var g: MeshInstance3D = _gable(uw - 0.1, rise + 0.75, 0.4, 5, gm)
				g.position = Vector3(x, y, c.z + s * (sz.y * 0.5 - 0.1))
			# 山墙每一级压一块顶石
			for k: int in range(5):
				for s: float in ([-1.0, 1.0] if k < 4 else [0.0]):
					var sx: float = (uw - 0.1) * 0.5 * (1.0 - (k + 0.5) / 5.0) * s
					_box(Vector3((uw - 0.1) * 0.1 + 0.12 if k < 4 else (uw * 0.2 + 0.12), 0.14, 0.62), Vector3(x + sx, y + (rise + 0.75) * (k + 1.0) / 5.0 + 0.05, c.z + sz.y * 0.5 - 0.1), _trim)
		else:
			var g: MeshInstance3D = _gable(uw, rise, 0.16, 0, gm)
			g.position = Vector3(x, y + 0.06, c.z + sz.y * 0.5 - 0.06)
			# 沿山墙两条白边
			var ang: float = atan2(rise, uw * 0.5)
			var len: float = Vector2(rise, uw * 0.5).length() + 0.3
			for s: float in [-1.0, 1.0]:
				_box(Vector3(len, 0.24, 0.2), Vector3(x + s * uw * 0.27, y + rise * 0.47 + 0.05, c.z + sz.y * 0.5 + 0.52), _trim, Vector3(0, 0, -s * ang))
		_window(Vector3(x, y + rise * 0.36, c.z + sz.y * 0.5 + (0.12 if stepped else 0.06)), minf(uw * 0.2, 1.1), minf(rise * 0.3, 1.1), form != "stepped")
		if (i + off) % 2 == 0 or n == 1:
			var cp := Vector3(x + uw * 0.24, y + rise * 0.35, c.z - sz.y * 0.16)
			_chimney(cp, rise * 0.75, _rng.randf_range(-0.12, 0.12) if crooked else 0.0)
			if form == "toy":
				# 小孩画的烟：一圈一圈
				var sm: StandardMaterial3D = _flat(Color("#9aa4b8"))
				for k: int in range(3):
					var t := TorusMesh.new()
					t.inner_radius = 0.2 + 0.13 * k
					t.outer_radius = 0.32 + 0.15 * k
					t.rings = 18
					t.ring_segments = 6
					_add(t, sm, cp + Vector3(0.25 * k, rise * 0.75 + 0.6 + 0.75 * k, 0.1), Vector3(PI * 0.35, 0, 0))
		if form == "toy":
			var heart: StandardMaterial3D = _flat(Color(["#ff5d73", "#ffd23f", "#4aa8e0"][(i + off) % 3]))
			_ball(Vector3(0.42, 0.42, 0.42), Vector3(x, y + rise + 0.42, c.z + sz.y * 0.5 + 0.3), heart)
		top = maxf(top, y + rise)
	if _id == "chalk":
		_chalk_note(c, sz, top)
	return top + 0.6


## 黑板世界：房前地上写一条算式
func _chalk_note(c: Vector3, sz: Vector2, _top: float) -> void:
	var f: Array = ["S = ½ab·sinC", "a² + b² = c²", "F = ma", "y = kx + b", "E = mc²", "sin²x + cos²x = 1"]
	_text(f[_rng.randi() % f.size()], Vector3(c.x + sz.x * 0.2, c.y + 0.06 - Tuning.WALL_HEIGHT, c.z + sz.y * 0.5 + 1.5), 110 if sz.x > 12.0 else 72, Color(0.95, 0.97, 0.93, 0.7), Vector3(-PI * 0.5, 0, 0))


func _form_pop(c: Vector3, sz: Vector2, main: StandardMaterial3D, tall: bool) -> float:
	var at: Vector3 = c
	if tall:
		at.y = _storey(c, sz - Vector2(0.4, 0.4), 2.1)
	main.uv1_triplanar = true
	main.uv1_world_triplanar = true
	main.uv1_scale = Vector3.ONE / 3.2
	_box(Vector3(sz.x + 0.7, 0.3, sz.y + 0.7), at + Vector3(0, 0.15, 0), main)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(sz.x + 0.9, 0.5, 0.32), at + Vector3(0, 0.36, s * (sz.y * 0.5 + 0.3)), _trim)
		_box(Vector3(0.32, 0.5, sz.y + 0.9), at + Vector3(s * (sz.x * 0.5 + 0.3), 0.36, 0), _trim)
	# 朝街的条纹雨棚
	var a: StandardMaterial3D = _flat(Color(main.albedo_color))
	var n: int = roundi(sz.x / 0.9)
	for i: int in range(n):
		var x: float = lerpf(-sz.x * 0.5, sz.x * 0.5, (i + 0.5) / n)
		_box(Vector3(sz.x / n, 0.1, 0.85), c + Vector3(x, -0.16, sz.y * 0.5 + 0.62), a if i % 2 == 0 else _trim, Vector3(0.42, 0, 0))
	# 屋顶上一个大得离谱的东西
	var p: Vector3 = at + Vector3(sz.x * _rng.randf_range(-0.16, 0.16), 0.3, 0.0)
	var k: float = clampf(minf(sz.x, sz.y) / 7.5, 0.95, 1.5)
	match _rng.randi() % 4:
		0:
			var bun: StandardMaterial3D = _flat(Color("#e2a045"))
			_cyl(1.5 * k, 1.6 * k, 0.6 * k, p + Vector3(0, 0.3 * k, 0), bun, 24)
			_cyl(1.75 * k, 1.75 * k, 0.22 * k, p + Vector3(0, 0.7 * k, 0), _flat(Color("#6fae4a")), 12)
			_cyl(1.62 * k, 1.62 * k, 0.36 * k, p + Vector3(0, 0.98 * k, 0), _flat(Color("#6b3a26")), 24)
			_box(Vector3(2.7, 0.1, 2.7) * k, p + Vector3(0, 1.2 * k, 0), _flat(Color("#ffcf3a")), Vector3(0, 0.6, 0))
			_ball(Vector3(1.65, 0.95, 1.65) * k, p + Vector3(0, 1.3 * k, 0), bun)
			for i: int in range(9):
				var g: float = TAU * i / 9.0
				_ball(Vector3(0.13, 0.08, 0.13) * k, p + Vector3(cos(g) * 0.85, 2.05 + 0.08 * (i % 2), sin(g) * 0.85) * k, _trim)
		1:
			_cyl(0.12, 0.12, 1.0, p + Vector3(0, 0.4, 0), _trim)
			var t := TorusMesh.new()
			t.inner_radius = 0.75 * k
			t.outer_radius = 1.9 * k
			t.rings = 26
			t.ring_segments = 12
			_add(t, _flat(Color("#e9a4b6")), p + Vector3(0, 1.7 * k, 0), Vector3(0.75, 0, 0))
			for i: int in range(14):
				var g: float = TAU * i / 14.0
				var q := Vector3(cos(g) * (1.15 + 0.35 * (i % 2)), 0.6, sin(g) * (1.15 + 0.35 * (i % 2))) * k
				_box(Vector3(0.36, 0.12, 0.12) * k, p + Vector3(0, 1.7 * k, 0) + q.rotated(Vector3.RIGHT, 0.75), _flat(Color(["#2f9ea6", "#f2bf3c", "#fff3d6"][i % 3])), Vector3(0.75, g * 2.0, 0))
		2:
			_cyl(0.95 * k, 0.95 * k, 2.6 * k, p + Vector3(0, 1.4 * k, 0), _flat(Color("#d8404a")), 24)
			_cyl(0.97 * k, 0.97 * k, 0.75 * k, p + Vector3(0, 1.45 * k, 0), _trim, 24)
			_cyl(0.95 * k, 0.75 * k, 0.24 * k, p + Vector3(0, 2.82 * k, 0), _flat(Color("#b9c2c8")), 24)
			_text("POP", p + Vector3(0, 1.45 * k, 1.05 * k), int(76 * k), Color("#1c2358"), Vector3(-0.2, 0, 0))
		3:
			var tmp := Node3D.new()
			var star: Mesh = StageProps._star(tmp, 2.5 * k, 0.4, Vector3.ZERO, "#ffffff", 12, 0.0, 0.68).mesh
			var star2: Mesh = StageProps._star(tmp, 2.1 * k, 0.55, Vector3.ZERO, "#ffffff", 12, 0.0, 0.68).mesh
			tmp.free()
			_add(star, _flat(Color("#1c2358")), p + Vector3(0, 1.7 * k, 0), Vector3(-0.45, 0, 0))
			_add(star2, _flat(Color("#f2bf3c")), p + Vector3(0, 1.7 * k, 0), Vector3(-0.45, 0, 0))
			_text(["WOW", "POW", "SALE", "ZAP"][_rng.randi() % 4], p + Vector3(0, 1.85 * k, 0.4), int(112 * k), Color("#d8404a"), Vector3(-0.45, 0, 0))
	return at.y + 3.2 * k


## 三色格子：几块色板高高低低错开，黑线撑着
func _form_planes(c: Vector3, sz: Vector2, tall: bool) -> float:
	var white: StandardMaterial3D = _flat(Color(String(_def.get("white", "#f4f1e8"))))
	var cols: Array = []
	for h: String in _def.get("cols", ["#dc2119", "#facc0f", "#1a45b2"]):
		cols.append(_flat(Color(h)))
	var y: float = c.y
	if tall:
		y = _storey(c + Vector3(sz.x * 0.08, 0, -sz.y * 0.06), sz * 0.8, 2.0)
		_box(Vector3(sz.x + 0.6, 0.26, sz.y + 0.6), c + Vector3(0, 0.13, 0), white)
	_box(Vector3(sz.x * (0.86 if tall else 1.0) + 0.7, 0.3, sz.y * (0.86 if tall else 1.0) + 0.7), Vector3(c.x + (sz.x * 0.08 if tall else 0.0), y + 0.15, c.z - (sz.y * 0.06 if tall else 0.0)), white)
	# 屋面上划几道黑线，分出大小不一的格子
	var w: float = sz.x * (0.86 if tall else 1.0)
	var d: float = sz.y * (0.86 if tall else 1.0)
	var o := Vector3(c.x + (sz.x * 0.08 if tall else 0.0), y + 0.3, c.z - (sz.y * 0.06 if tall else 0.0))
	var fx: float = _rng.randf_range(-0.22, 0.22)
	var fz: float = _rng.randf_range(-0.2, 0.2)
	_box(Vector3(0.24, 0.1, d + 0.7), o + Vector3(fx * w, 0.03, 0), _trim)
	_box(Vector3(w + 0.7, 0.1, 0.24), o + Vector3(0, 0.03, fz * d), _trim)
	var off: int = _rng.randi() % 3
	var qs: Array = [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
	var top: float = y
	for i: int in range(3):
		var q: Array = qs[(i + off) % 4]
		var x0: float = fx * w
		var x1: float = float(q[0]) * w * 0.5
		var z0: float = fz * d
		var z1: float = float(q[1]) * d * 0.5
		var h: float = [0.22, 1.05, 1.9][(i + off) % 3]
		var bx := Vector3(absf(x1 - x0) * (0.96 if i == 0 else 0.74), h, absf(z1 - z0) * (0.96 if i != 1 else 0.7))
		_box(bx, o + Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), cols[(i + off) % 3])
		if h > 1.0:
			# 高出来的那块，顶上再盖一片白板，伸出去一截
			_box(Vector3(bx.x + 1.3, 0.2, bx.z * 0.7), o + Vector3((x0 + x1) * 0.5 + 0.4, h + 0.12, (z0 + z1) * 0.5), white)
			_box(Vector3(bx.x * 0.55, h * 0.45, 0.12), o + Vector3((x0 + x1) * 0.5, h * 0.55, (z0 + z1) * 0.5 + bx.z * 0.5 + 0.04), _trim)
		top = maxf(top, o.y + h)
	# 门前两根细黑柱，撑起一片外伸的檐板
	_box(Vector3(sz.x * 0.42, 0.18, 1.7), c + Vector3(-sz.x * 0.2, -0.1, sz.y * 0.5 + 0.8), cols[(off + 1) % 3])
	for s: float in [-0.39, -0.01]:
		_box(Vector3(0.14, Tuning.WALL_HEIGHT - 0.1, 0.14), c + Vector3(sz.x * s, -Tuning.WALL_HEIGHT * 0.5 - 0.1, sz.y * 0.5 + 1.5), _trim)
	return top + 0.4


## 一层一层往上收的台子，收的方向每栋不一样
func _form_terrace(c: Vector3, sz: Vector2, tall: bool) -> float:
	var y: float = c.y
	var n: int = 7 if tall else 5
	var s: Vector2 = sz + Vector2(0.7, 0.7)
	var o := Vector2.ZERO
	var lean := Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.2))
	var m: StandardMaterial3D = _flat(Color(_def["plain"]))
	for i: int in range(n):
		_box(Vector3(s.x, 0.42, s.y), Vector3(c.x + o.x, y + 0.21, c.z + o.y), m)
		y += 0.42
		var cut: Vector2 = s * _rng.randf_range(0.13, 0.20)
		o += lean * cut * 0.5
		s -= cut
	return y + 0.4


## 大大小小的圆顶挤在一起
func _form_domes(c: Vector3, sz: Vector2, tall: bool) -> float:
	var m: StandardMaterial3D = _flat(Color(_def["plain"]))
	_box(Vector3(sz.x + 0.6, 0.3, sz.y + 0.6), c + Vector3(0, 0.15, 0), m)
	var sky: StandardMaterial3D = _flat(Color(_def["win"]), 0.6 * float(_def.get("glow", 1.0)))
	var r: float = minf(sz.x, sz.y) * 0.46
	var n: int = maxi(1, roundi(sz.x / (r * 2.1)))
	var top: float = 0.0
	for i: int in range(n):
		var k: float = _rng.randf_range(0.86, 1.0) if (i + n) % 2 == 0 else _rng.randf_range(0.52, 0.68)
		var p := Vector3(c.x + lerpf(-sz.x * 0.5, sz.x * 0.5, (i + 0.5) / n), c.y + 0.3, c.z + _rng.randf_range(-0.55, 0.55) * sz.y * (1.0 - k))
		var h: float = r * k * (1.05 if tall else 0.72)
		_cyl(r * k * 1.04, r * k * 1.04, 0.35, p + Vector3(0, 0.1, 0), m, 32)
		var b := SphereMesh.new()
		b.radius = 1.0
		b.height = 2.0
		b.radial_segments = 36
		b.rings = 18
		_add(b, m, p + Vector3(0, 0.2, 0)).scale = Vector3(r * k, h, r * k)
		# 顶上开一个大圆天窗，光从里面漏出来
		_cyl(r * k * 0.56, r * k * 0.52, 0.5, p + Vector3(0, h * 0.86 + 0.2, 0), _trim, 32)
		_cyl(r * k * 0.42, r * k * 0.42, 0.56, p + Vector3(0, h * 0.86 + 0.22, 0), sky, 32)
		top = maxf(top, p.y + h)
	if _id == "micro":
		# 长满一屋顶的小孢子
		for i: int in range(int(sz.x * sz.y / 9.0)):
			var q: float = _rng.randf_range(0.25, 0.85)
			_ball(Vector3.ONE * q, c + Vector3(_rng.randf_range(-0.47, 0.47) * sz.x, 0.3 + q * 0.4, _rng.randf_range(-0.47, 0.47) * sz.y), m)
		return top + 0.5
	# 四角的小圆顶
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_ball(Vector3(0.9, 0.8, 0.9), c + Vector3(sx * (sz.x * 0.5 - 0.6), 0.3, sy * (sz.y * 0.5 - 0.6)), m)
	return top + 0.5

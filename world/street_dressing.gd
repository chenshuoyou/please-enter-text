class_name StreetDressing
extends RefCounted

# 街景细节：草丛、野花、灌木、石头、路口斑马线、停车位线、井盖、补丁。
# 全部是不带碰撞的装饰，用 MultiMesh 合批画，不影响寻路和帧率；位置由城市种子决定，每局同图同景。
# 树在 levels/city_generator.gd 里当成可以砸断的道具生成。

const _PAL = preload("res://config/palette.gd")

static var _tuft_mesh: ArrayMesh = null
static var _flower_mesh: ArrayMesh = null


static func build(parent: Node3D, city: Dictionary, road_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(city.get("seed", 1)) * 7919 + 17
	var blocked: Array[Rect2] = []
	blocked.assign(city.get("building_rects", []))
	var world_id: String = String(city.get("world", ""))
	if StageRun.active and NatureSkin.WORLDS.has(world_id):
		NatureSkin.dress(parent, city, rng)
		StreetSkin.dress(parent, city, road_y, rng)
		_dress_roads(parent, city, road_y, rng, world_id)
		return
	if world_id in ["pop", "grid", "chalk"]:
		return # 这几幅画的地面要干净
	for y: Dictionary in city.get("yards", []):
		_dress_yard(parent, y["rect"] as Rect2, String(y.get("kind", "grass")), blocked, rng)
	_dress_roads(parent, city, road_y, rng, world_id)


static func _free(p: Vector2, blocked: Array[Rect2], margin: float) -> bool:
	for r: Rect2 in blocked:
		if r.grow(margin).has_point(p):
			return false
	return true


static func _mat(col: Color, vertex_col: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = vertex_col
	m.vertex_color_is_srgb = vertex_col
	return m


static func _batch(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], cols: Array[Color] = [], shadow: bool = false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


# === 院子 ===

static func _dress_yard(parent: Node3D, r: Rect2, kind: String, blocked: Array[Rect2], rng: RandomNumberGenerator) -> void:
	var is_grass: bool = kind != "dirt"
	var area: float = r.size.x * r.size.y
	var tufts: Array[Transform3D] = []
	var tuft_cols: Array[Color] = []
	var flowers: Array[Transform3D] = []
	var flower_cols: Array[Color] = []
	var bushes: Array[Transform3D] = []
	var bush_cols: Array[Color] = []
	var rocks: Array[Transform3D] = []
	var petal: Array[Color] = [Color("#f4efe2"), Color("#f2c53d"), Color("#e2574c"), Color("#c792e0")]
	# 草丛成片长，不要均匀撒点
	for _c: int in range(int(area / (16.0 if is_grass else 70.0))):
		var c := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var patch_flowers: bool = is_grass and rng.randf() < 0.22
		var pcol: Color = petal[rng.randi() % petal.size()]
		for _i: int in range(rng.randi_range(4, 9)):
			var p := c + Vector2(rng.randfn(0.0, 0.55), rng.randfn(0.0, 0.55))
			if not r.grow(-0.15).has_point(p) or not _free(p, blocked, 0.1):
				continue
			var s: float = rng.randf_range(0.7, 1.35)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
			if patch_flowers and rng.randf() < 0.55:
				flowers.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
				flower_cols.append(pcol)
			else:
				tufts.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
				tuft_cols.append((Color("#5f9a4e") if is_grass else Color("#9a9a52")).lerp(Color("#86b85a") if is_grass else Color("#b7a863"), rng.randf()))
	# 灌木靠墙根和院子边缘
	for _k: int in range(int(area / (55.0 if is_grass else 160.0))):
		var p := Vector2(rng.randf_range(r.position.x + 0.6, r.end.x - 0.6), rng.randf_range(r.position.y + 0.6, r.end.y - 0.6))
		if rng.randf() < 0.6:
			if rng.randf() < 0.5:
				p.x = r.position.x + 0.6 if rng.randf() < 0.5 else r.end.x - 0.6
			else:
				p.y = r.position.y + 0.6 if rng.randf() < 0.5 else r.end.y - 0.6
		if not _free(p, blocked, 0.7):
			continue
		var g: Color = Color("#3f7a44").lerp(Color("#5c9a4a"), rng.randf())
		for j: int in range(3):
			var s: float = rng.randf_range(0.34, 0.52) * (1.0 if j == 0 else 0.72)
			var o := Vector2.ZERO if j == 0 else Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.3, 0.3))
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.82, s)), Vector3(p.x + o.x, s * 0.45, p.y + o.y)))
			bush_cols.append(g.lightened(0.06 * float(j)))
	for _k: int in range(int(area / (150.0 if is_grass else 60.0))):
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		if not _free(p, blocked, 0.4):
			continue
		var s: float = rng.randf_range(0.10, 0.26)
		rocks.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(s * 1.3, s * 0.7, s)), Vector3(p.x, s * 0.25, p.y)))

	_batch(parent, "Tufts", _get_tuft_mesh(), _mat(Color.WHITE, true), tufts, tuft_cols)
	_batch(parent, "Flowers", _get_flower_mesh(), _mat(Color.WHITE, true), flowers, flower_cols)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 5
	var bush_mat: StandardMaterial3D = _mat(Color.WHITE, true)
	_batch(parent, "Bushes", ball, bush_mat, bushes, bush_cols, true)
	var stone := SphereMesh.new()
	stone.radius = 1.0
	stone.height = 2.0
	stone.radial_segments = 6
	stone.rings = 3
	_batch(parent, "Rocks", stone, _mat(Color("#8e8a86")), rocks, [], true)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cc: Color) -> void:
	# 草叶法线朝上，光照才和地面一致，不会一片黑
	# 正反两面各画一次：双面材质会把背面法线翻到朝下，看着就是黑的
	for pair: Array in [[a, ca], [b, ca], [c, cc], [b, ca], [a, ca], [c, cc]]:
		st.set_normal(Vector3.UP)
		st.set_color(pair[1])
		st.add_vertex(pair[0])


static func _get_tuft_mesh() -> ArrayMesh:
	if _tuft_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(5):
			var a: float = TAU * float(i) / 5.0 + 0.3
			var d := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-d.z, 0.0, d.x) * 0.035
			var base: Vector3 = d * 0.03
			_tri(st, base - side, base + side, d * 0.15 + Vector3(0.0, 0.24 + 0.05 * float(i % 3), 0.0), Color(0.62, 0.62, 0.62), Color(1.0, 1.0, 1.0))
		_tuft_mesh = st.commit()
	return _tuft_mesh


static func _get_flower_mesh() -> ArrayMesh:
	if _flower_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c := Vector3(0.0, 0.22, 0.0)
		for i: int in range(5):
			var a: float = TAU * float(i) / 5.0
			var l := c + Vector3(cos(a - 0.45), 0.12, sin(a - 0.45)) * 0.11
			var rr := c + Vector3(cos(a + 0.45), 0.12, sin(a + 0.45)) * 0.11
			_tri(st, l, rr, c, Color.WHITE, Color(0.75, 0.75, 0.75))
		_flower_mesh = st.commit()
	return _flower_mesh


# === 马路 ===

static func _dress_roads(parent: Node3D, city: Dictionary, road_y: float, rng: RandomNumberGenerator, world_id: String = "") -> void:
	var white: Array[Transform3D] = []
	var bay: Array[Transform3D] = []
	var patch: Array[Transform3D] = []
	var holes: Array[Transform3D] = []
	var y: float = road_y + 0.010
	var flat := func(cx: float, cz: float, sx: float, sz: float, yy: float) -> Transform3D:
		return Transform3D(Basis.from_scale(Vector3(sx, 1.0, sz)), Vector3(cx, yy, cz))
	# 四个大路口：四面斑马线 + 停止线
	var cross: Array = [] if city.has("stage") else [-35.0, 35.0]
	for ix: float in cross:
		for iz: float in [-25.0, 25.0]:
			for s: float in [-1.0, 1.0]:
				for k: int in range(7):
					var o: float = -3.6 + 1.2 * float(k)
					white.append(flat.call(ix + s * 6.0, iz + o, 2.2, 0.55, y))
					white.append(flat.call(ix + o, iz + s * 6.0, 0.55, 2.2, y))
				white.append(flat.call(ix + s * 7.7, iz + s * 2.1, 0.28, 3.8, y))
				white.append(flat.call(ix - s * 2.1, iz + s * 7.7, 3.8, 0.28, y))
	# 路边停车位白线
	for p: Dictionary in city.get("outdoor_props", []):
		if int(p["type"]) != BreakableMaterials.Type.CAR:
			continue
		var c: Vector2 = p["pos"] as Vector2
		for s: float in [-1.0, 1.0]:
			bay.append(flat.call(c.x + s * 2.4, c.y, 0.10, 2.4, y))
		var inner: float = 1.2 if sin(float(p.get("rot_y", 0.0))) > 0.0 else -1.2
		bay.append(flat.call(c.x, c.y + inner, 4.9, 0.10, y))
	# 沥青补丁和井盖
	for r_info: Dictionary in city.get("roads", []):
		if world_id != "" and world_id != "real":
			break
		var r: Rect2 = r_info["rect"] as Rect2
		for _i: int in range(int(r.size.x * r.size.y / 60.0)):
			patch.append(flat.call(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), rng.randf_range(r.position.y + 0.8, r.end.y - 0.8), rng.randf_range(0.6, 2.4), rng.randf_range(0.5, 1.5), road_y + 0.004))
		for _i: int in range(int(r.size.x * r.size.y / 170.0)):
			holes.append(Transform3D(Basis(), Vector3(rng.randf_range(r.position.x + 1.5, r.end.x - 1.5), road_y + 0.006, rng.randf_range(r.position.y + 1.5, r.end.y - 1.5))))
	var unit := PlaneMesh.new()
	unit.size = Vector2.ONE
	_batch(parent, "RoadPaint", unit, _mat(_PAL.ROAD_CROSSWALK), white)
	_batch(parent, "ParkingLines", unit, _mat(_PAL.ROAD_CROSSWALK.darkened(0.12)), bay)
	_batch(parent, "RoadPatches", unit, _mat(Color("#2f2d30")), patch)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.36
	disc.bottom_radius = 0.36
	disc.height = 0.012
	disc.radial_segments = 18
	_batch(parent, "Manholes", disc, _mat(Color("#57545a")), holes)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.30
	rim.outer_radius = 0.40
	rim.rings = 18
	rim.ring_segments = 4
	var rim_x: Array[Transform3D] = []
	for h: Transform3D in holes:
		rim_x.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.18, 1.0)), h.origin))
	_batch(parent, "ManholeRims", rim, _mat(Color("#232125")), rim_x)

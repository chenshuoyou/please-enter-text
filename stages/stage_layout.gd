class_name StageLayout
extends RefCounted
## 小地图生成：中间一块空广场当擂台，外面一圈马路，再外面一圈房子。
## 输出和 CityGenerator.generate() 同样的字典，其他系统不用改。

const HALF_W := 48.0
const HALF_D := 39.0
const PLAZA := Rect2(-18.0, -13.0, 36.0, 26.0) # 广场，也是 Boss 战擂台
const ROAD_W := 7.0
const ROAD_Y := -0.10
const SPAWN := Vector3(0.0, 0.0, 6.0)

## 每种布局：[北, 南, 西, 东] 各放哪些房子
const PLANS := {
	"street": [["convenience_store", "apartment", "garage"], ["gas_station", "warehouse", "site_shack"], ["convenience_store", "garage"], ["warehouse", "convenience_store"]],
	"shops": [["convenience_store", "convenience_store", "gas_station", "convenience_store"], ["convenience_store", "gas_station", "convenience_store", "garage"], ["convenience_store", "convenience_store"], ["garage", "convenience_store"]],
	"village": [["garage", "site_shack", "library", "garage"], ["site_shack", "garage", "garage", "convenience_store"], ["garage", "garage"], ["garage", "site_shack"]],
	"grid": [["garage", "warehouse", "garage", "garage"], ["garage", "garage", "convenience_store", "garage"], ["garage", "garage"], ["garage", "garage"]],
	"school": [["school_building", "library", "garage"], ["library", "convenience_store", "school_building"], ["convenience_store", "garage"], ["garage", "convenience_store"]],
	"toy": [["garage", "convenience_store", "garage", "garage"], ["garage", "site_shack", "garage", "garage"], ["garage", "garage"], ["garage", "garage"]],
}


static func generate(seed_val: int, world_id: String) -> Dictionary:
	var def: Dictionary = WorldDefs.get_def(world_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cw: float = HALF_W * 2.0 / 3.0
	var cd: float = HALF_D * 2.0 / 3.0
	var chunks: Array[Dictionary] = []
	for cz: int in range(3):
		for cx: int in range(3):
			chunks.append({"idx": cz * 3 + cx, "cx": cx, "cz": cz, "name": "画块(%d,%d)" % [cx, cz], "rect": Rect2(-HALF_W + cw * cx, -HALF_D + cd * cz, cw, cd)})

	var p: Rect2 = PLAZA
	var o: Rect2 = p.grow(ROAD_W) # 环路外边
	var roads: Array[Dictionary] = [
		{"id": "ring_n", "rect": Rect2(o.position.x, o.position.y, o.size.x, ROAD_W), "lane_z": o.position.y + ROAD_W * 0.5},
		{"id": "ring_s", "rect": Rect2(o.position.x, p.end.y, o.size.x, ROAD_W), "lane_z": p.end.y + ROAD_W * 0.5},
		{"id": "ring_w", "rect": Rect2(o.position.x, p.position.y, ROAD_W, p.size.y), "lane_x": o.position.x + ROAD_W * 0.5},
		{"id": "ring_e", "rect": Rect2(p.end.x, p.position.y, ROAD_W, p.size.y), "lane_x": p.end.x + ROAD_W * 0.5},
	]
	# 地块：广场 + 外圈四条，全部比马路高 0.1 米
	var zones: Array = [
		["plaza", p, true, true, true, true],
		["north", Rect2(-HALF_W, -HALF_D, HALF_W * 2.0, o.position.y + HALF_D), false, true, false, false],
		["south", Rect2(-HALF_W, o.end.y, HALF_W * 2.0, HALF_D - o.end.y), true, false, false, false],
		["west", Rect2(-HALF_W, o.position.y, o.position.x + HALF_W, o.size.y), false, false, false, true],
		["east", Rect2(o.end.x, o.position.y, HALF_W - o.end.x, o.size.y), false, false, true, false],
	]
	var slabs: Array[Dictionary] = []
	var sidewalks: Array[Rect2] = []
	var yards: Array[Dictionary] = []
	for z: Array in zones:
		var r: Rect2 = z[1]
		# 物理地块按分块切开，导航才接得上
		for ch: Dictionary in chunks:
			var part: Rect2 = r.intersection(ch["rect"] as Rect2)
			if part.size.x < 0.05 or part.size.y < 0.05:
				continue
			slabs.append({
				"tag": "%s_%d" % [z[0], ch["idx"]], "chunk_idx": ch["idx"], "cx": ch["cx"], "cz": ch["cz"],
				"is_center_quad": z[0] == "plaza", "rect": part, "yard_kind": "grass",
				"has_curb_n": z[2] and is_equal_approx(part.position.y, r.position.y),
				"has_curb_s": z[3] and is_equal_approx(part.end.y, r.end.y),
				"has_curb_w": z[4] and is_equal_approx(part.position.x, r.position.x),
				"has_curb_e": z[5] and is_equal_approx(part.end.x, r.end.x),
			})
		if z[0] == "plaza":
			sidewalks.append(r)
			continue
		var s := 2.0
		var inner: Rect2 = r
		if z[2]:
			sidewalks.append(Rect2(o.position.x, r.position.y, o.size.x, s))
			inner = Rect2(inner.position.x, inner.position.y + s, inner.size.x, inner.size.y - s)
		if z[3]:
			sidewalks.append(Rect2(o.position.x, r.end.y - s, o.size.x, s))
			inner = Rect2(inner.position.x, inner.position.y, inner.size.x, inner.size.y - s)
		if z[4]:
			sidewalks.append(Rect2(r.position.x, r.position.y, s, r.size.y))
			inner = Rect2(inner.position.x + s, inner.position.y, inner.size.x - s, inner.size.y)
		if z[5]:
			sidewalks.append(Rect2(r.end.x - s, r.position.y, s, r.size.y))
			inner = Rect2(inner.position.x, inner.position.y, inner.size.x - s, inner.size.y)
		yards.append({"rect": r, "kind": "dirt" if z[0] == "south" and rng.randf() < 0.5 else "grass"})

	var buildings: Array[Dictionary] = []
	var rects: Array[Rect2] = []
	var plan: Array = PLANS.get(String(def["layout"]), PLANS["street"])
	var roofs: Array = def.get("roofs", [])
	var seq: Array[int] = [0]
	_row(plan[0], Rect2(-HALF_W + 1.5, -HALF_D + 1.0, HALF_W * 2.0 - 3.0, o.position.y + HALF_D - 3.4), true, rng, chunks, buildings, rects, seq)
	_row(plan[1], Rect2(-HALF_W + 1.5, o.end.y + 2.6, HALF_W * 2.0 - 3.0, HALF_D - o.end.y - 3.6), true, rng, chunks, buildings, rects, seq)
	_row(plan[2], Rect2(-HALF_W + 1.0, o.position.y + 1.0, o.position.x + HALF_W - 3.4, o.size.y - 2.0), false, rng, chunks, buildings, rects, seq)
	_row(plan[3], Rect2(o.end.x + 2.4, o.position.y + 1.0, HALF_W - o.end.x - 3.4, o.size.y - 2.0), false, rng, chunks, buildings, rects, seq)
	for i: int in range(buildings.size()):
		if not roofs.is_empty():
			var rc: Color = roofs[(i * 2 + i / 3) % roofs.size()]
			buildings[i]["roof_color"] = rc
			buildings[i]["roof_trim_color"] = rc.darkened(0.35)

	var props: Array[Dictionary] = []
	var pts: Array[Vector2] = []
	var doors: Array[Vector2] = []
	var paths: Array[Vector4] = []
	for b: Dictionary in buildings:
		for d: Dictionary in StreetSkin.doors_of(b):
			doors.append(d["pos"])
			paths.append(Vector4(d["pos"].x, d["pos"].y, d["dir"].x, d["dir"].y))
	if StreetSkin.SETS.has(world_id):
		for d: Dictionary in StreetSkin.outline(o, rects, doors, paths, rng):
			props.append(d)
			pts.append(d["pos"])
	for b: Dictionary in buildings: # 门前小路留出来，不种树不摆东西
		for d: Dictionary in StreetSkin.doors_of(b):
			for i: int in range(3):
				pts.append((d["pos"] as Vector2) + (d["dir"] as Vector2) * (1.2 + 3.4 * i))
	_props(rng, String(def["layout"]), rects, props, pts, o, world_id)
	return {
		"seed": seed_val, "name": String(def["name"]), "stage": true, "world": world_id,
		"bounds": Rect2(-HALF_W, -HALF_D, HALF_W * 2.0, HALF_D * 2.0), "road_y": ROAD_Y, "player_spawn": SPAWN,
		"chunks": chunks, "roads": roads, "land_slabs": slabs, "sidewalks": sidewalks, "yards": yards,
		"buildings": buildings, "building_rects": rects, "outdoor_props": props, "street_cameras": [],
		"road_spawn_spots": _spots(p, o), "outdoor_patrol_points": _patrol(o),
	}


## 把一排房子按顺序摆进长条里，放不下的跳过
static func _row(names: Array, strip: Rect2, horizontal: bool, rng: RandomNumberGenerator, chunks: Array[Dictionary], out: Array[Dictionary], rects: Array[Rect2], seq: Array[int]) -> void:
	var total: float = 0.0
	var sizes: Array[Vector2] = []
	var use: Array[String] = []
	var room: float = strip.size.x if horizontal else strip.size.y
	var depth: float = strip.size.y if horizontal else strip.size.x
	for n: String in names:
		var sz: Vector2 = BuildingTemplates.get_template_meta(n)["size"] as Vector2
		var along: float = sz.x if horizontal else sz.y
		var across: float = sz.y if horizontal else sz.x
		if across > depth or total + along + 2.6 * float(use.size()) > room:
			continue
		total += along
		sizes.append(sz)
		use.append(n)
	if use.is_empty():
		return
	var gap: float = (room - total) / float(use.size() + 1)
	var at: float = (strip.position.x if horizontal else strip.position.y) + gap
	for i: int in range(use.size()):
		var sz: Vector2 = sizes[i]
		var along: float = sz.x if horizontal else sz.y
		var slack: float = maxf(0.0, depth - (sz.y if horizontal else sz.x)) * 0.5
		var mid: float = (strip.get_center().y if horizontal else strip.get_center().x) + rng.randf_range(-slack, slack) * 0.7
		var c := Vector2(at + along * 0.5, mid) if horizontal else Vector2(mid, at + along * 0.5)
		at += along + gap
		var rect := Rect2(c - sz * 0.5, sz)
		seq[0] += 1
		var ci: int = 0
		for ch: Dictionary in chunks:
			if (ch["rect"] as Rect2).has_point(c):
				ci = int(ch["idx"])
		rects.append(rect)
		out.append(BuildingTemplates.build_building_config(use[i], "%s_%d" % [use[i], seq[0]], Vector3(c.x, 0.0, c.y), ci))


static func _put(props: Array[Dictionary], pts: Array[Vector2], rects: Array[Rect2], pos: Vector2, gap: float, extra: Dictionary) -> bool:
	for r: Rect2 in rects:
		if r.grow(1.3).has_point(pos):
			return false
	for q: Vector2 in pts:
		if q.distance_to(pos) < gap:
			return false
	if pos.distance_to(Vector2(SPAWN.x, SPAWN.z)) < 4.0:
		return false
	pts.append(pos)
	var d: Dictionary = {"pos": pos, "ground_y": 0.0, "rot_y": 0.0}
	d.merge(extra, true)
	props.append(d)
	return true


static func _props(rng: RandomNumberGenerator, layout: String, rects: Array[Rect2], props: Array[Dictionary], pts: Array[Vector2], o: Rect2, world_id: String) -> void:
	var T := BreakableMaterials.Type
	var p: Rect2 = PLAZA
	# 正中一座地标，两边摆这幅画自己的道具，像集市一样左右对着
	var skins: Array = StageProps.SETS.get(world_id, StageProps.SETS["real"])
	props.append({"type": T.WOOD_CRATE, "pos": Vector2(0.0, -3.5), "ground_y": 0.0, "size": StageProps.size_of(skins[0]), "skin": skins[0]})
	pts.append(Vector2(0.0, -3.5))
	var small: Array = skins[1]
	var n: int = 0
	for spot: Vector2 in [Vector2(-7, -7), Vector2(7, -7), Vector2(-11, -2.5), Vector2(11, -2.5), Vector2(-7, 2.5), Vector2(7, 2.5), Vector2(-11.5, 6.5), Vector2(11.5, 6.5), Vector2(-5, 8.5), Vector2(5, 8.5)]:
		var sk: String = small[n % small.size()]
		n += 1
		_put(props, pts, rects, spot + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.6, 0.6)), 2.0, {"type": T.WOOD_CRATE, "size": StageProps.size_of(sk), "skin": sk})
	# 广场一圈：花箱一样排得整整齐齐，中间留空
	for i: int in range(6):
		var x: float = lerpf(p.position.x + 3.0, p.end.x - 3.0, float(i) / 5.0)
		_put(props, pts, rects, Vector2(x, p.position.y + 1.6), 2.0, {"type": T.STREET_LAMP if i % 3 == 1 else T.BENCH})
		_put(props, pts, rects, Vector2(x, p.end.y - 1.6), 2.0, {"type": T.TRASH_CAN if i % 3 == 0 else T.BENCH})
	for z: float in [-6.0, 6.0]:
		_put(props, pts, rects, Vector2(p.position.x + 1.8, z), 2.0, {"type": T.VENDING_MACHINE, "rot_y": PI * 0.5})
		_put(props, pts, rects, Vector2(p.end.x - 1.8, z), 2.0, {"type": T.VENDING_MACHINE, "rot_y": -PI * 0.5})
	# 车停在环路外侧
	var cars: int = {"street": 7, "shops": 8, "village": 2, "grid": 6, "school": 4, "toy": 5}.get(layout, 5)
	var cols: Array[Color] = [Color("#c9463d"), Color("#3b6ea5"), Color("#d9a938"), Color("#e4e7ec"), Color("#3d9d6c")]
	for i: int in range(cars * 3):
		if cars <= 0:
			break
		var north: bool = rng.randf() < 0.5
		var pos := Vector2(rng.randf_range(o.position.x + 6.0, o.end.x - 6.0), (o.position.y + 1.4) if north else (o.end.y - 1.4))
		if _put(props, pts, rects, pos, 5.6, {"type": T.CAR, "ground_y": ROAD_Y, "rot_y": PI * 0.5 * (-1.0 if north else 1.0), "color": cols[rng.randi() % cols.size()]}):
			cars -= 1
	# 院子：树和杂物。村子和水墨多树，格子街全是整齐的栅栏
	var trees: int = {"street": 16, "shops": 6, "village": 34, "grid": 10, "school": 16, "toy": 22}.get(layout, 14)
	for i: int in range(trees * 4):
		if trees <= 0:
			break
		var pos := Vector2(rng.randf_range(-HALF_W + 1.5, HALF_W - 1.5), rng.randf_range(-HALF_D + 1.5, HALF_D - 1.5))
		if o.grow(1.0).has_point(pos):
			continue
		if _put(props, pts, rects, pos, 3.0, {"type": T.FENCE, "tree": true, "size": Vector3(0.44, rng.randf_range(2.7, 3.6), 0.44), "rot_y": rng.randf() * TAU, "color": NatureSkin.leaf_col(world_id, rng.randf())}):
			trees -= 1
	var misc: Array[int] = [T.FENCE, T.TRASH_CAN, T.BENCH, T.MAILBOX, T.VENDING_MACHINE]
	for i: int in range(60):
		var pos := Vector2(rng.randf_range(-HALF_W + 1.5, HALF_W - 1.5), rng.randf_range(-HALF_D + 1.5, HALF_D - 1.5))
		if o.has_point(pos):
			continue
		if i % 2 == 0:
			var sk: String = small[rng.randi() % small.size()]
			_put(props, pts, rects, pos, 3.4, {"type": T.WOOD_CRATE, "size": StageProps.size_of(sk), "skin": sk})
			continue
		_put(props, pts, rects, pos, 3.2, {"type": misc[rng.randi() % misc.size()], "rot_y": float(rng.randi() % 2) * PI * 0.5})


static func _spots(p: Rect2, o: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: float in [-14.0, -5.0, 5.0, 14.0]:
		for north: bool in [true, false]:
			var z: float = (p.position.y - ROAD_W * 0.5) if north else (p.end.y + ROAD_W * 0.5)
			var d: float = 1.0 if north else -1.0
			out.append({"side": "west" if north else "east", "stop_pos": Vector3(x, ROAD_Y, z), "spawn_pos": Vector3(clampf(x - d * 12.0, o.position.x + 2.5, o.end.x - 2.5), ROAD_Y, z), "rot_y": PI * 0.5 * d, "exit_offset": Vector3(0.0, 0.0, 2.1 if north else -2.1)})
	for z: float in [-8.0, 0.0, 8.0]:
		for west: bool in [true, false]:
			var x: float = (p.position.x - ROAD_W * 0.5) if west else (p.end.x + ROAD_W * 0.5)
			var d: float = 1.0 if west else -1.0
			out.append({"side": "north" if west else "south", "stop_pos": Vector3(x, ROAD_Y, z), "spawn_pos": Vector3(x, ROAD_Y, clampf(z - d * 9.0, o.position.y + 2.5, o.end.y - 2.5)), "rot_y": 0.0 if west else PI, "exit_offset": Vector3(2.1 if west else -2.1, 0.0, 0.0)})
	return out


static func _patrol(o: Rect2) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3.ZERO]
	for x: float in [o.position.x + 3.0, 0.0, o.end.x - 3.0]:
		for z: float in [o.position.y + 3.0, o.end.y - 3.0]:
			out.append(Vector3(x, ROAD_Y, z))
	return out


## 其他系统读的地图尺寸都在 Tuning 里，换图时一起改
static func apply_tuning(small: bool) -> void:
	var t: Node = (Engine.get_main_loop() as SceneTree).root.get_node("Tuning")
	t.CITY_HALF_WIDTH = HALF_W if small else 105.0
	t.CITY_HALF_DEPTH = HALF_D if small else 75.0
	t.CITY_CHUNK_WIDTH = t.CITY_HALF_WIDTH * 2.0 / 3.0
	t.CITY_CHUNK_DEPTH = t.CITY_HALF_DEPTH * 2.0 / 3.0
	t.CITY_CAMERA_CLAMP_X = HALF_W - 10.0 if small else 95.0
	t.CITY_CAMERA_CLAMP_Z = HALF_D - 6.0 if small else 65.0

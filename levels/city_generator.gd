class_name CityGenerator
extends RefCounted

# 210m × 150m 开放大地图程序化生成器（M4-1）：
# - 3×3 街区分块（每块 70m × 50m），十字主干道交错 + 中央十字路口（玩家出生在 (0, -0.10, 0)）
# - 纯本地 RandomNumberGenerator，支持 --seed=数字 精确复现
# - 每个街区随机生成 1~3 栋不重叠建筑（老板的房子全图恰 1 栋，加油站/公寓/仓库全图保底各 ≥1 栋，中央街区必含加油站）
# - 自动铺设柏油路、车道线、斑马线、路沿斜坡、人行道、草地/沙土地块、路边停放车辆、街头物件、电线杆摄像头与全图马路刷警点
# 注意：所有方法均为 static func，不直接按全局名访问 Autoload

const _PAL = preload("res://config/palette.gd")

const HALF_W: float = 105.0
const HALF_D: float = 75.0
const CHUNK_W: float = 70.0
const CHUNK_D: float = 50.0
const ROAD_Y: float = -0.10
const MAIN_ROAD_W: float = 9.0
const MAIN_ROAD_HALF: float = 4.5
const CENTER_ROAD_W: float = 7.5
const CENTER_ROAD_HALF: float = 3.75


static func generate(seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# 1. 构建 3×3 分块定义
	var chunks: Array[Dictionary] = []
	for cz: int in range(3):
		for cx: int in range(3):
			var x0: float = -HALF_W + float(cx) * CHUNK_W
			var z0: float = -HALF_D + float(cz) * CHUNK_D
			chunks.append({
				"idx": cz * 3 + cx,
				"cx": cx,
				"cz": cz,
				"name": "街区(%d,%d)" % [cx, cz],
				"rect": Rect2(x0, z0, CHUNK_W, CHUNK_D),
			})

	# 2. 十字主干道 + 中央街区十字路口
	var roads: Array[Dictionary] = [
		{"id": "main_h_n", "rect": Rect2(-HALF_W, -25.0 - MAIN_ROAD_HALF, HALF_W * 2.0, MAIN_ROAD_W), "lane_z": -25.0},
		{"id": "main_h_s", "rect": Rect2(-HALF_W, 25.0 - MAIN_ROAD_HALF, HALF_W * 2.0, MAIN_ROAD_W), "lane_z": 25.0},
		{"id": "main_v_w", "rect": Rect2(-35.0 - MAIN_ROAD_HALF, -HALF_D, MAIN_ROAD_W, HALF_D * 2.0), "lane_x": -35.0},
		{"id": "main_v_e", "rect": Rect2(35.0 - MAIN_ROAD_HALF, -HALF_D, MAIN_ROAD_W, HALF_D * 2.0), "lane_x": 35.0},
		{"id": "center_h", "rect": Rect2(-30.5, -CENTER_ROAD_HALF, 61.0, CENTER_ROAD_W), "lane_z": 0.0},
		{"id": "center_v", "rect": Rect2(-CENTER_ROAD_HALF, -20.5, CENTER_ROAD_W, 41.0), "lane_x": 0.0},
	]

	# 3. 12 块抬高 0.1m 的地块（8 个外圈街区 + 4 个中央象限）
	var land_slabs: Array[Dictionary] = _build_land_slabs(rng)

	# 4. 人行道与院子草地/沙地视觉区域
	var sidewalks: Array[Rect2] = []
	var yards: Array[Dictionary] = []
	for slab: Dictionary in land_slabs:
		var r: Rect2 = slab["rect"] as Rect2
		var has_n: bool = bool(slab["has_curb_n"])
		var has_s: bool = bool(slab["has_curb_s"])
		var has_w: bool = bool(slab["has_curb_w"])
		var has_e: bool = bool(slab["has_curb_e"])
		var sw_w: float = 2.0
		var ix0: float = r.position.x + (sw_w if has_w else 0.0)
		var iz0: float = r.position.y + (sw_w if has_n else 0.0)
		var ix1: float = r.end.x - (sw_w if has_e else 0.0)
		var iz1: float = r.end.y - (sw_w if has_s else 0.0)
		if has_n:
			sidewalks.append(Rect2(r.position.x, r.position.y, r.size.x, sw_w))
		if has_s:
			sidewalks.append(Rect2(r.position.x, r.end.y - sw_w, r.size.x, sw_w))
		if has_w:
			sidewalks.append(Rect2(r.position.x, iz0, sw_w, maxf(0.1, iz1 - iz0)))
		if has_e:
			sidewalks.append(Rect2(r.end.x - sw_w, iz0, sw_w, maxf(0.1, iz1 - iz0)))
		yards.append({
			"rect": Rect2(ix0, iz0, maxf(1.0, ix1 - ix0), maxf(1.0, iz1 - iz0)),
			"kind": String(slab["yard_kind"]),
		})

	# 5. 在 9 个街区生成建筑（每块 1~3 栋，零重叠，保底 7 种模板全出现，老板的房子恰 1 栋）
	var buildings: Array[Dictionary] = []
	var building_rects: Array[Rect2] = []
	_generate_buildings(rng, land_slabs, buildings, building_rects)

	# 6. 生成室外道具（停放车辆、栅栏、路灯、自动售货机、垃圾桶、长椅、邮筒）与街头电线杆摄像头
	var outdoor_props: Array[Dictionary] = []
	var street_cameras: Array[Dictionary] = []
	var placed_prop_points: Array[Vector2] = []
	_generate_outdoor_props_and_cameras(
		rng,
		land_slabs,
		building_rects,
		outdoor_props,
		street_cameras,
		placed_prop_points
	)

	# 6b. 行道树和院子里的树（用独立随机数，不改变原来的布局）
	_generate_trees(seed_val, land_slabs, building_rects, outdoor_props, placed_prop_points)

	# 7. 全图马路刷警点（供 PoliceDirector 在玩家 28~40m 视野外动态刷警车与 Boss）
	var road_spawn_spots: Array[Dictionary] = _generate_road_spawn_spots(outdoor_props)

	# 8. 全图室外巡逻点
	var outdoor_patrol_points: Array[Vector3] = _generate_patrol_points()

	return {
		"seed": seed_val,
		"name": "开放城区 #%d" % seed_val,
		"bounds": Rect2(-HALF_W, -HALF_D, HALF_W * 2.0, HALF_D * 2.0),
		"road_y": ROAD_Y,
		"player_spawn": Vector3(0.0, ROAD_Y, 0.0),
		"chunks": chunks,
		"roads": roads,
		"land_slabs": land_slabs,
		"sidewalks": sidewalks,
		"yards": yards,
		"buildings": buildings,
		"outdoor_props": outdoor_props,
		"building_rects": building_rects,
		"street_cameras": street_cameras,
		"road_spawn_spots": road_spawn_spots,
		"outdoor_patrol_points": outdoor_patrol_points,
	}


static func _build_land_slabs(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var slabs: Array[Dictionary] = []
	var x_ranges: Array[Vector2] = [
		Vector2(-HALF_W, -35.0 - MAIN_ROAD_HALF), # cx=0: [-105, -39.5] (65.5m)
		Vector2(-35.0 + MAIN_ROAD_HALF, 35.0 - MAIN_ROAD_HALF), # cx=1: [-30.5, 30.5] (61.0m)
		Vector2(35.0 + MAIN_ROAD_HALF, HALF_W), # cx=2: [39.5, 105] (65.5m)
	]
	var z_ranges: Array[Vector2] = [
		Vector2(-HALF_D, -25.0 - MAIN_ROAD_HALF), # cz=0: [-75, -29.5] (45.5m)
		Vector2(-25.0 + MAIN_ROAD_HALF, 25.0 - MAIN_ROAD_HALF), # cz=1: [-20.5, 20.5] (41.0m)
		Vector2(25.0 + MAIN_ROAD_HALF, HALF_D), # cz=2: [29.5, 75] (45.5m)
	]

	for cz: int in range(3):
		for cx: int in range(3):
			var chunk_idx: int = cz * 3 + cx
			if cx == 1 and cz == 1:
				# 中央街区切分为 4 个象限，每块 26.75m × 16.75m，四面均临路
				var quads: Array[Dictionary] = [
					{"tag": "center_nw", "rect": Rect2(-30.5, -20.5, 26.75, 16.75)},
					{"tag": "center_ne", "rect": Rect2(3.75, -20.5, 26.75, 16.75)},
					{"tag": "center_sw", "rect": Rect2(-30.5, 3.75, 26.75, 16.75)},
					{"tag": "center_se", "rect": Rect2(3.75, 3.75, 26.75, 16.75)},
				]
				for q: Dictionary in quads:
					slabs.append({
						"tag": String(q["tag"]),
						"chunk_idx": chunk_idx,
						"cx": cx,
						"cz": cz,
						"is_center_quad": true,
						"rect": q["rect"],
						"yard_kind": "dirt" if rng.randf() < 0.25 else "grass",
						"has_curb_n": true,
						"has_curb_s": true,
						"has_curb_w": true,
						"has_curb_e": true,
					})
			else:
				var xr: Vector2 = x_ranges[cx]
				var zr: Vector2 = z_ranges[cz]
				var r := Rect2(xr.x, zr.x, xr.y - xr.x, zr.y - zr.x)
				slabs.append({
					"tag": "block_%d_%d" % [cx, cz],
					"chunk_idx": chunk_idx,
					"cx": cx,
					"cz": cz,
					"is_center_quad": false,
					"rect": r,
					"yard_kind": "dirt" if rng.randf() < 0.30 else "grass",
					"has_curb_n": cz > 0,
					"has_curb_s": cz < 2,
					"has_curb_w": cx > 0,
					"has_curb_e": cx < 2,
				})
	return slabs


static func _generate_buildings(
	rng: RandomNumberGenerator,
	land_slabs: Array[Dictionary],
	buildings_out: Array[Dictionary],
	rects_out: Array[Rect2]
) -> void:
	var seq: int = 0
	var center_slabs: Array[Dictionary] = []
	var outer_slabs: Array[Dictionary] = []
	for s: Dictionary in land_slabs:
		if bool(s["is_center_quad"]):
			center_slabs.append(s)
		else:
			outer_slabs.append(s)

	# --- A. 中央街区 (1,1)：4 个象限里选 3 个放楼（保底 1 座加油站，留 1 个象限作开阔街头广场） ---
	var quad_order: Array[int] = [0, 1, 2, 3]
	_shuffle_ints(rng, quad_order)
	var center_pool: Array[String] = ["convenience_store", "site_shack", "garage", "warehouse"]
	var center_templates: Array[String] = ["gas_station"]
	for _k: int in range(2):
		center_templates.append(center_pool[rng.randi() % center_pool.size()])

	for i: int in range(3):
		var slab: Dictionary = center_slabs[quad_order[i]]
		var tmpl: String = center_templates[i]
		var r: Rect2 = slab["rect"] as Rect2
		var usable: Rect2 = r.grow(-2.1)
		var center_pos := Vector2(usable.position.x + usable.size.x * 0.5, usable.position.y + usable.size.y * 0.5)
		seq += 1
		_try_place_building(tmpl, "%s_%d" % [tmpl, seq], center_pos, int(slab["chunk_idx"]), usable, buildings_out, rects_out)

	# --- B. 8 个外圈街区：分配保底建筑（恰 1 栋 boss_house、至少 1 栋 apartment/warehouse/gas_station/library/school_building） ---
	var outer_order: Array[int] = []
	for i: int in range(outer_slabs.size()):
		outer_order.append(i)
	_shuffle_ints(rng, outer_order)

	var boss_slab_idx: int = outer_order[0]
	var apt_slab_idx: int = outer_order[1]
	var wh_slab_idx: int = outer_order[2]
	var gas2_slab_idx: int = outer_order[3]
	var lib_slab_idx: int = outer_order[4]
	var school_slab_idx: int = outer_order[5]

	var general_pool: Array[String] = [
		"convenience_store",
		"site_shack",
		"garage",
		"apartment",
		"gas_station",
		"warehouse",
		"library",
		"school_building",
	]
	var compact_pool: Array[String] = [
		"convenience_store",
		"site_shack",
		"garage",
		"gas_station",
		"warehouse",
	]

	for i: int in range(outer_slabs.size()):
		var slab: Dictionary = outer_slabs[i]
		var r: Rect2 = slab["rect"] as Rect2
		var chunk_idx: int = int(slab["chunk_idx"])
		var m_n: float = 3.2 if bool(slab["has_curb_n"]) else 4.0
		var m_s: float = 3.2 if bool(slab["has_curb_s"]) else 4.0
		var m_w: float = 3.2 if bool(slab["has_curb_w"]) else 4.0
		var m_e: float = 3.2 if bool(slab["has_curb_e"]) else 4.0
		var usable := Rect2(r.position.x + m_w, r.position.y + m_n, r.size.x - m_w - m_e, r.size.y - m_n - m_s)

		if i == boss_slab_idx:
			# 老板的房子（30×20）+ 侧翼 1 栋中小型建筑（共 2 栋）
			var boss_on_left: bool = rng.randf() < 0.5
			var side_tmpl: String = compact_pool[rng.randi() % compact_pool.size()]
			if side_tmpl == "warehouse" or side_tmpl == "site_shack":
				side_tmpl = "garage" if rng.randf() < 0.5 else "convenience_store"
			var boss_slot: Rect2
			var side_slot: Rect2
			if boss_on_left:
				boss_slot = Rect2(usable.position.x, usable.position.y, 33.5, usable.size.y)
				side_slot = Rect2(usable.position.x + 36.5, usable.position.y, usable.size.x - 36.5, usable.size.y)
			else:
				side_slot = Rect2(usable.position.x, usable.position.y, usable.size.x - 36.5, usable.size.y)
				boss_slot = Rect2(usable.end.x - 33.5, usable.position.y, 33.5, usable.size.y)

			seq += 1
			var boss_c := _jitter_center_in_slot(rng, boss_slot, Vector2(30.0, 20.0))
			_try_place_building("boss_house", "boss_house", boss_c, chunk_idx, boss_slot, buildings_out, rects_out)

			seq += 1
			var side_meta: Dictionary = BuildingTemplates.get_template_meta(side_tmpl)
			var side_sz: Vector2 = side_meta["size"] as Vector2
			if side_sz.x <= side_slot.size.x - 0.5 and side_sz.y <= side_slot.size.y - 0.5:
				var side_c := _jitter_center_in_slot(rng, side_slot, side_sz)
				_try_place_building(side_tmpl, "%s_%d" % [side_tmpl, seq], side_c, chunk_idx, side_slot, buildings_out, rects_out)
			continue

		# 其余外圈街区：随机放 1~3 栋建筑（多数 2~3 栋，保证街区内容丰富）
		var roll: float = rng.randf()
		var target_count: int = 2
		if roll < 0.18:
			target_count = 1
		elif roll > 0.58:
			target_count = 3

		var required_first: String = ""
		if i == apt_slab_idx:
			required_first = "apartment"
		elif i == wh_slab_idx:
			required_first = "warehouse"
		elif i == gas2_slab_idx:
			required_first = "gas_station"
		elif i == lib_slab_idx:
			required_first = "library"
		elif i == school_slab_idx:
			required_first = "school_building"

		if target_count == 1:
			var t1: String = required_first if not required_first.is_empty() else general_pool[rng.randi() % general_pool.size()]
			var sz1: Vector2 = BuildingTemplates.get_template_meta(t1)["size"] as Vector2
			seq += 1
			_try_place_building(t1, "%s_%d" % [t1, seq], _jitter_center_in_slot(rng, usable, sz1), chunk_idx, usable, buildings_out, rects_out)
		elif target_count == 2:
			var half_w: float = (usable.size.x - 3.6) * 0.5
			var slot_w := Rect2(usable.position.x, usable.position.y, half_w, usable.size.y)
			var slot_e := Rect2(usable.position.x + half_w + 3.6, usable.position.y, half_w, usable.size.y)
			var t_w: String = required_first if not required_first.is_empty() else general_pool[rng.randi() % general_pool.size()]
			var t_e: String = general_pool[rng.randi() % general_pool.size()]
			seq += 1
			var sz_w: Vector2 = BuildingTemplates.get_template_meta(t_w)["size"] as Vector2
			_try_place_building(t_w, "%s_%d" % [t_w, seq], _jitter_center_in_slot(rng, slot_w, sz_w), chunk_idx, slot_w, buildings_out, rects_out)
			seq += 1
			var sz_e: Vector2 = BuildingTemplates.get_template_meta(t_e)["size"] as Vector2
			_try_place_building(t_e, "%s_%d" % [t_e, seq], _jitter_center_in_slot(rng, slot_e, sz_e), chunk_idx, slot_e, buildings_out, rects_out)
		else:
			# 3 栋：一侧放 1 栋大/中楼，另一侧上下各放 1 栋（每格 ≥25m × 15.2m，足够放任意非 boss 模板）
			var big_on_left: bool = rng.randf() < 0.5
			var half_w: float = (usable.size.x - 3.6) * 0.5
			var half_h: float = (usable.size.y - 3.2) * 0.5
			var big_slot: Rect2
			var sub_n: Rect2
			var sub_s: Rect2
			if big_on_left:
				big_slot = Rect2(usable.position.x, usable.position.y, half_w, usable.size.y)
				var sx: float = usable.position.x + half_w + 3.6
				sub_n = Rect2(sx, usable.position.y, half_w, half_h)
				sub_s = Rect2(sx, usable.position.y + half_h + 3.2, half_w, half_h)
			else:
				var bx: float = usable.position.x + half_w + 3.6
				big_slot = Rect2(bx, usable.position.y, half_w, usable.size.y)
				sub_n = Rect2(usable.position.x, usable.position.y, half_w, half_h)
				sub_s = Rect2(usable.position.x, usable.position.y + half_h + 3.2, half_w, half_h)

			var t_big: String = required_first if not required_first.is_empty() else general_pool[rng.randi() % general_pool.size()]
			var t_n: String = compact_pool[rng.randi() % compact_pool.size()]
			var t_s: String = compact_pool[rng.randi() % compact_pool.size()]

			seq += 1
			var sz_big: Vector2 = BuildingTemplates.get_template_meta(t_big)["size"] as Vector2
			_try_place_building(t_big, "%s_%d" % [t_big, seq], _jitter_center_in_slot(rng, big_slot, sz_big), chunk_idx, big_slot, buildings_out, rects_out)

			seq += 1
			var sz_n: Vector2 = BuildingTemplates.get_template_meta(t_n)["size"] as Vector2
			_try_place_building(t_n, "%s_%d" % [t_n, seq], _jitter_center_in_slot(rng, sub_n, sz_n), chunk_idx, sub_n, buildings_out, rects_out)

			seq += 1
			var sz_s: Vector2 = BuildingTemplates.get_template_meta(t_s)["size"] as Vector2
			_try_place_building(t_s, "%s_%d" % [t_s, seq], _jitter_center_in_slot(rng, sub_s, sz_s), chunk_idx, sub_s, buildings_out, rects_out)


static func _jitter_center_in_slot(rng: RandomNumberGenerator, slot: Rect2, b_size: Vector2) -> Vector2:
	var slack_x: float = maxf(0.0, (slot.size.x - b_size.x) * 0.35)
	var slack_z: float = maxf(0.0, (slot.size.y - b_size.y) * 0.35)
	var cx: float = slot.position.x + slot.size.x * 0.5 + rng.randf_range(-slack_x, slack_x)
	var cz: float = slot.position.y + slot.size.y * 0.5 + rng.randf_range(-slack_z, slack_z)
	return Vector2(cx, cz)


static func _try_place_building(
	tmpl: String,
	unique_id: String,
	center_xz: Vector2,
	chunk_idx: int,
	slot_rect: Rect2,
	buildings_out: Array[Dictionary],
	rects_out: Array[Rect2]
) -> bool:
	var meta: Dictionary = BuildingTemplates.get_template_meta(tmpl)
	var sz: Vector2 = meta["size"] as Vector2
	var clamped_x: float = clampf(center_xz.x, slot_rect.position.x + sz.x * 0.5, slot_rect.end.x - sz.x * 0.5)
	var clamped_z: float = clampf(center_xz.y, slot_rect.position.y + sz.y * 0.5, slot_rect.end.y - sz.y * 0.5)
	var cand := Rect2(clamped_x - sz.x * 0.5, clamped_z - sz.y * 0.5, sz.x, sz.y)
	var padded: Rect2 = cand.grow(1.8)
	for existing: Rect2 in rects_out:
		if padded.intersects(existing):
			return false
	rects_out.append(cand)
	var cfg: Dictionary = BuildingTemplates.build_building_config(tmpl, unique_id, Vector3(clamped_x, 0.0, clamped_z), chunk_idx)
	buildings_out.append(cfg)
	return true


static func _generate_outdoor_props_and_cameras(
	rng: RandomNumberGenerator,
	land_slabs: Array[Dictionary],
	building_rects: Array[Rect2],
	props_out: Array[Dictionary],
	cams_out: Array[Dictionary],
	placed_pts: Array[Vector2]
) -> void:
	var car_colors: Array[Color] = [
		_PAL.CAR_RED,
		_PAL.CAR_BLUE,
		_PAL.CAR_YELLOW,
		_PAL.CAR_WHITE,
		_PAL.CAR_GREEN,
	]
	var car_seq: int = 0
	var cam_seq: int = 0

	for slab: Dictionary in land_slabs:
		var r: Rect2 = slab["rect"] as Rect2
		var is_quad: bool = bool(slab["is_center_quad"])
		var has_n: bool = bool(slab["has_curb_n"])
		var has_s: bool = bool(slab["has_curb_s"])
		var has_w: bool = bool(slab["has_curb_w"])
		var has_e: bool = bool(slab["has_curb_e"])

		# 1. 路边停放车辆（停在马路边缘，避开路口 ±9m 保持道路通畅）
		if has_s and rng.randf() < (0.72 if is_quad else 0.85):
			var car_count: int = 1 if is_quad else (2 if rng.randf() < 0.55 else 1)
			var base_x: float = rng.randf_range(r.position.x + 8.5, maxf(r.position.x + 9.0, r.end.x - 12.0))
			for ci: int in range(car_count):
				var cx: float = base_x + float(ci) * 4.8
				if cx > r.end.x - 7.0:
					break
				var pos2 := Vector2(cx, r.end.y + 1.45)
				if _can_place_prop(pos2, 2.4, building_rects, placed_pts):
					car_seq += 1
					placed_pts.append(pos2)
					props_out.append({
						"id": "city_car_%d" % car_seq,
						"type": BreakableMaterials.Type.CAR,
						"pos": pos2,
						"ground_y": ROAD_Y,
						"rot_y": PI * 0.5,
						"color": car_colors[rng.randi() % car_colors.size()],
					})

		if has_n and not is_quad and rng.randf() < 0.55:
			var cx: float = rng.randf_range(r.position.x + 9.0, maxf(r.position.x + 9.5, r.end.x - 9.0))
			var pos2 := Vector2(cx, r.position.y - 1.45)
			if _can_place_prop(pos2, 2.4, building_rects, placed_pts):
				car_seq += 1
				placed_pts.append(pos2)
				props_out.append({
					"id": "city_car_%d" % car_seq,
					"type": BreakableMaterials.Type.CAR,
					"pos": pos2,
					"ground_y": ROAD_Y,
					"rot_y": -PI * 0.5,
					"color": car_colors[rng.randi() % car_colors.size()],
				})

		# 2. 路灯（沿人行道内侧均匀点缀）
		var lamp_edges: Array[Vector2] = []
		if has_s:
			lamp_edges.append(Vector2(r.position.x + r.size.x * 0.28, r.end.y - 0.65))
			if not is_quad:
				lamp_edges.append(Vector2(r.position.x + r.size.x * 0.72, r.end.y - 0.65))
		if has_n:
			lamp_edges.append(Vector2(r.position.x + r.size.x * 0.50, r.position.y + 0.65))
		for lp: Vector2 in lamp_edges:
			if _can_place_prop(lp, 1.8, building_rects, placed_pts):
				placed_pts.append(lp)
				props_out.append({
					"type": BreakableMaterials.Type.STREET_LAMP,
					"pos": lp,
					"ground_y": 0.0,
					"rot_y": 0.0 if lp.y > r.position.y + r.size.y * 0.5 else PI,
				})

		# 3. 街边电线杆摄像头（每块外圈或中央象限按概率放 1 根，全图约 10~12 个）
		if rng.randf() < (0.65 if is_quad else 0.80):
			var cam_edge_s: bool = has_s and (not has_n or rng.randf() < 0.6)
			var cam_x: float = r.position.x + r.size.x * rng.randf_range(0.25, 0.75)
			var pole_z: float = (r.end.y - 0.8) if cam_edge_s else (r.position.y + 0.8)
			var pole_2d := Vector2(cam_x, pole_z)
			if _can_place_prop(pole_2d, 2.2, building_rects, placed_pts):
				cam_seq += 1
				placed_pts.append(pole_2d)
				var look_dir: float = 1.0 if cam_edge_s else -1.0
				cams_out.append({
					"id": "street_cam_%d" % cam_seq,
					"pole_pos": Vector3(pole_2d.x, 0.0, pole_2d.y),
					"cam_pos": Vector3(pole_2d.x, 2.15, pole_2d.y + look_dir * 0.30),
					"rot_y": (0.0 if cam_edge_s else PI) + rng.randf_range(-0.25, 0.25),
				})

		# 4. 自动售货机（砸开掉钱 + 补给，放在人行道旁）
		if rng.randf() < 0.78:
			var vm_edge_s: bool = has_s
			var vm_x: float = r.position.x + r.size.x * rng.randf_range(0.18, 0.82)
			var vm_z: float = (r.end.y - 1.55) if vm_edge_s else (r.position.y + 1.55)
			var vm_2d := Vector2(vm_x, vm_z)
			if _can_place_prop(vm_2d, 2.0, building_rects, placed_pts):
				placed_pts.append(vm_2d)
				props_out.append({
					"type": BreakableMaterials.Type.VENDING_MACHINE,
					"pos": vm_2d,
					"ground_y": 0.0,
					"rot_y": 0.0 if vm_edge_s else PI,
				})

		# 5. 垃圾桶、长椅、邮筒、木栅栏（随机散布在人行道与院子空地）
		var misc_attempts: int = 4 if is_quad else 8
		for _m: int in range(misc_attempts):
			var px: float = rng.randf_range(r.position.x + 1.4, r.end.x - 1.4)
			var pz: float = rng.randf_range(r.position.y + 1.4, r.end.y - 1.4)
			var p2 := Vector2(px, pz)
			if not _can_place_prop(p2, 2.0, building_rects, placed_pts):
				continue
			placed_pts.append(p2)
			var pick: float = rng.randf()
			var m_type: int = BreakableMaterials.Type.TRASH_CAN
			var m_rot: float = 0.0
			if pick < 0.34:
				m_type = BreakableMaterials.Type.FENCE
				m_rot = 0.0 if rng.randf() < 0.5 else PI * 0.5
			elif pick < 0.58:
				m_type = BreakableMaterials.Type.TRASH_CAN
			elif pick < 0.80:
				m_type = BreakableMaterials.Type.BENCH
				m_rot = 0.0 if rng.randf() < 0.5 else PI * 0.5
			else:
				m_type = BreakableMaterials.Type.MAILBOX
			props_out.append({
				"type": m_type,
				"pos": p2,
				"ground_y": 0.0,
				"rot_y": m_rot,
			})


static func _generate_trees(seed_val: int, land_slabs: Array[Dictionary], building_rects: Array[Rect2], props_out: Array[Dictionary], placed_pts: Array[Vector2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 104729 + 5
	var greens: Array[Color] = [Color("#4f8a45"), Color("#5f9c4a"), Color("#3f7a4a"), Color("#e79ab0"), Color("#d98a3a")]
	for slab: Dictionary in land_slabs:
		var r: Rect2 = slab["rect"] as Rect2
		var pts: Array[Vector2] = []
		# 临路一侧隔一段种一棵
		for side: Array in [["has_curb_s", r.end.y - 2.7], ["has_curb_n", r.position.y + 2.7]]:
			if not bool(slab[side[0]]):
				continue
			var x: float = r.position.x + rng.randf_range(4.0, 7.0)
			while x < r.end.x - 3.5:
				pts.append(Vector2(x, float(side[1])))
				x += rng.randf_range(7.5, 12.0)
		for _i: int in range(2 if bool(slab["is_center_quad"]) else 7):
			pts.append(Vector2(rng.randf_range(r.position.x + 3.0, r.end.x - 3.0), rng.randf_range(r.position.y + 3.0, r.end.y - 3.0)))
		# 一个街区以一种颜色为主
		var main_col: Color = greens[rng.randi() % greens.size()]
		for p: Vector2 in pts:
			if p.length() < 9.0 or not _can_place_prop(p, 2.6, building_rects, placed_pts):
				continue
			placed_pts.append(p)
			props_out.append({
				"type": BreakableMaterials.Type.FENCE,
				"tree": true,
				"size": Vector3(0.44, rng.randf_range(2.7, 3.5), 0.44),
				"pos": p,
				"ground_y": 0.0,
				"rot_y": rng.randf() * TAU,
				"color": main_col if rng.randf() < 0.75 else greens[rng.randi() % 3],
			})


static func _can_place_prop(
	pos: Vector2,
	min_spacing: float,
	building_rects: Array[Rect2],
	placed_pts: Array[Vector2]
) -> bool:
	for br: Rect2 in building_rects:
		if br.grow(2.0).has_point(pos):
			return false
	var min_sq: float = min_spacing * min_spacing
	for pt: Vector2 in placed_pts:
		if pt.distance_squared_to(pos) < min_sq:
			return false
	return true


static func _generate_road_spawn_spots(outdoor_props: Array[Dictionary]) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var car_pts: Array[Vector2] = []
	for p: Dictionary in outdoor_props:
		if int(p.get("type", -1)) == BreakableMaterials.Type.CAR:
			car_pts.append(p["pos"] as Vector2)

	# 两条主干横道（Z = -25, Z = +25）
	for road_z: float in [-25.0, 25.0]:
		var x: float = -92.0
		while x <= 92.0:
			# 避开与两条主干竖道及中央竖道的交叉口
			if absf(x - (-35.0)) > 8.5 and absf(x - 35.0) > 8.5 and absf(x) > 7.5:
				for dir_sign: float in [-1.0, 1.0]:
					var lane_z: float = road_z + (2.0 if dir_sign < 0.0 else -2.0)
					var stop_2d := Vector2(x, lane_z)
					if not _near_any_point(stop_2d, car_pts, 4.2):
						var spawn_x: float = clampf(x - dir_sign * 10.0, -HALF_W + 2.5, HALF_W - 2.5)
						spots.append({
							"side": "east" if dir_sign < 0.0 else "west",
							"stop_pos": Vector3(x, ROAD_Y, lane_z),
							"spawn_pos": Vector3(spawn_x, ROAD_Y, lane_z),
							"rot_y": -PI * 0.5 if dir_sign < 0.0 else PI * 0.5,
							"exit_offset": Vector3(0.0, 0.0, 2.1 if lane_z > road_z else -2.1),
						})
			x += 16.0

	# 两条主干竖道（X = -35, X = +35）
	for road_x: float in [-35.0, 35.0]:
		var z: float = -64.0
		while z <= 64.0:
			if absf(z - (-25.0)) > 8.5 and absf(z - 25.0) > 8.5 and absf(z) > 7.5:
				for dir_sign: float in [-1.0, 1.0]:
					var lane_x: float = road_x + (2.0 if dir_sign > 0.0 else -2.0)
					var stop_2d := Vector2(lane_x, z)
					if not _near_any_point(stop_2d, car_pts, 4.2):
						var spawn_z: float = clampf(z - dir_sign * 10.0, -HALF_D + 2.5, HALF_D - 2.5)
						spots.append({
							"side": "north" if dir_sign > 0.0 else "south",
							"stop_pos": Vector3(lane_x, ROAD_Y, z),
							"spawn_pos": Vector3(lane_x, ROAD_Y, spawn_z),
							"rot_y": 0.0 if dir_sign > 0.0 else PI,
							"exit_offset": Vector3(2.1 if lane_x > road_x else -2.1, 0.0, 0.0),
						})
			z += 15.0

	# 中央十字路口（Z = 0, X = 0）各放 4 个靠近中心的接应位
	for cx_pos: float in [-18.0, 18.0]:
		var dir_s: float = -1.0 if cx_pos > 0.0 else 1.0
		spots.append({
			"side": "center_h",
			"stop_pos": Vector3(cx_pos, ROAD_Y, 1.4 * dir_s),
			"spawn_pos": Vector3(cx_pos - dir_s * 9.0, ROAD_Y, 1.4 * dir_s),
			"rot_y": PI * 0.5 * dir_s,
			"exit_offset": Vector3(0.0, 0.0, 2.0 * dir_s),
		})
	for cz_pos: float in [-13.0, 13.0]:
		var dir_s: float = -1.0 if cz_pos > 0.0 else 1.0
		spots.append({
			"side": "center_v",
			"stop_pos": Vector3(1.4 * dir_s, ROAD_Y, cz_pos),
			"spawn_pos": Vector3(1.4 * dir_s, ROAD_Y, cz_pos - dir_s * 7.0),
			"rot_y": 0.0 if dir_s > 0.0 else PI,
			"exit_offset": Vector3(2.0 * dir_s, 0.0, 0.0),
		})

	return spots


static func _near_any_point(p: Vector2, pts: Array[Vector2], radius: float) -> bool:
	var r2: float = radius * radius
	for q: Vector2 in pts:
		if p.distance_squared_to(q) <= r2:
			return true
	return false


static func _generate_patrol_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for x: float in [-70.0, -35.0, 0.0, 35.0, 70.0]:
		for z: float in [-50.0, -25.0, 0.0, 25.0, 50.0]:
			pts.append(Vector3(x, ROAD_Y, z))
	return pts


static func _shuffle_ints(rng: RandomNumberGenerator, arr: Array[int]) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

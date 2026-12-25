class_name BuildingBuilder
extends RefCounted

# 可复用建楼器（一栋楼 = 一份局部数据 + 一个世界坐标偏移）：
# 负责按数据搭建房间地板、地毯、室内顶灯、可破坏墙板（石膏/红砖/金属卷帘门）、
# 门洞与可砸玻璃窗、室内家具、墙面监控摄像头、剖面墙注册以及可淡出屋顶

const _BreakableScript = preload("res://breakables/breakable.gd")
const _WallPanelScript = preload("res://world/wall_panel.gd")
const _PAL = preload("res://config/palette.gd")


func create_shared_wall_materials() -> Dictionary:
	var plaster_wall := StandardMaterial3D.new()
	plaster_wall.albedo_color = Color.WHITE
	plaster_wall.albedo_texture = ProcTextures.get_plaster_wall_texture()
	plaster_wall.roughness = 0.88

	var plaster_lintel: StandardMaterial3D = plaster_wall.duplicate() as StandardMaterial3D
	plaster_lintel.uv1_scale = Vector3(1.0, 0.24, 1.0)

	var plaster_top := StandardMaterial3D.new()
	plaster_top.albedo_color = _PAL.WALL_PLASTER_TOP
	plaster_top.roughness = 0.80

	var brick_wall := StandardMaterial3D.new()
	brick_wall.albedo_color = Color.WHITE
	brick_wall.albedo_texture = ProcTextures.get_brick_wall_texture()
	brick_wall.roughness = 0.90

	var brick_lintel: StandardMaterial3D = brick_wall.duplicate() as StandardMaterial3D
	brick_lintel.uv1_scale = Vector3(1.0, 0.24, 1.0)

	var brick_top := StandardMaterial3D.new()
	brick_top.albedo_color = _PAL.WALL_BRICK_TOP
	brick_top.roughness = 0.82

	var metal_wall := StandardMaterial3D.new()
	metal_wall.albedo_color = Color.WHITE
	metal_wall.albedo_texture = ProcTextures.get_shutter_wall_texture()
	metal_wall.metallic = 0.48
	metal_wall.roughness = 0.38

	var metal_lintel: StandardMaterial3D = metal_wall.duplicate() as StandardMaterial3D
	metal_lintel.uv1_scale = Vector3(1.0, 0.24, 1.0)

	var metal_top := StandardMaterial3D.new()
	metal_top.albedo_color = _PAL.WALL_METAL_TOP
	metal_top.metallic = 0.45
	metal_top.roughness = 0.40

	var concrete_wall := StandardMaterial3D.new()
	concrete_wall.albedo_color = Color.WHITE
	concrete_wall.albedo_texture = ProcTextures.get_concrete_wall_texture()
	concrete_wall.roughness = 0.92

	var concrete_lintel: StandardMaterial3D = concrete_wall.duplicate() as StandardMaterial3D
	concrete_lintel.uv1_scale = Vector3(1.0, 0.24, 1.0)

	var concrete_top := StandardMaterial3D.new()
	concrete_top.albedo_color = _PAL.WALL_CONCRETE_TOP
	concrete_top.roughness = 0.84

	var pillar_cap := StandardMaterial3D.new()
	pillar_cap.albedo_color = _PAL.PILLAR_CAP
	pillar_cap.metallic = 0.35
	pillar_cap.roughness = 0.65

	return {
		"plaster_wall": plaster_wall,
		"plaster_lintel": plaster_lintel,
		"plaster_top": plaster_top,
		"brick_wall": brick_wall,
		"brick_lintel": brick_lintel,
		"brick_top": brick_top,
		"metal_wall": metal_wall,
		"metal_lintel": metal_lintel,
		"metal_top": metal_top,
		"concrete_wall": concrete_wall,
		"concrete_lintel": concrete_lintel,
		"concrete_top": concrete_top,
		"pillar_cap": pillar_cap,
	}


func build_building(
	building_cfg: Dictionary,
	data: Dictionary,
	world_offset: Vector3,
	context: Dictionary
) -> Dictionary:
	var building_id: String = String(building_cfg.get("id", "building"))
	var building_name: String = String(building_cfg.get("name", data.get("name", building_id)))
	var reinforce_level: int = clampi(int(building_cfg.get("reinforce_level", 0)), 0, Tuning.REBUILD_MAX_REINFORCE_LEVEL)
	var furn_value_mult: float = pow(Tuning.REBUILD_FURNITURE_VALUE_MULT_PER_LEVEL, float(reinforce_level))
	var local_bounds: Rect2 = data["bounds"]
	var world_bounds := Rect2(
		local_bounds.position.x + world_offset.x,
		local_bounds.position.y + world_offset.z,
		local_bounds.size.x,
		local_bounds.size.y
	)

	var visuals_layer: Node3D = context["visuals_layer"] as Node3D
	var breakables_layer: Node3D = context["breakables_layer"] as Node3D
	var nav_region: NavigationRegion3D = context["nav_region"] as NavigationRegion3D
	var cutaway_walls: CutawayWalls = context["cutaway_walls"] as CutawayWalls
	var lights_parent: Node3D = context["lights_parent"] as Node3D
	var shadow_budget: Array = context["shadow_lamps_remaining"] as Array
	var shared_mats: Dictionary = context["shared_mats"] as Dictionary
	var on_panel_broken: Callable = context["on_panel_broken"] as Callable
	var on_panel_damaged: Callable = context.get("on_panel_damaged", Callable()) as Callable
	var on_window_broken: Callable = context["on_window_broken"] as Callable
	var on_car_alarm: Callable = context.get("on_car_alarm", Callable()) as Callable

	var b_visual_root := Node3D.new()
	b_visual_root.name = "Building_%s" % building_id
	visuals_layer.add_child(b_visual_root)

	var panels: Array = []
	var pillars: Array = []
	var furniture_nodes: Array[Breakable] = []
	var cameras: Array[Breakable] = []
	var panel_cameras: Dictionary = {}
	var window_records: Dictionary = {}
	var room_centers: Array[Vector3] = []
	var lamps: Array[OmniLight3D] = []

	# 1. 室内地板与暖色顶灯（略高于室外草地 0.004m，防止 z-fighting）
	var rooms: Array = data.get("rooms", [])
	for room_var: Variant in rooms:
		if not (room_var is Dictionary):
			continue
		var room: Dictionary = room_var as Dictionary
		var rect: Rect2 = room["rect"]
		var cx: float = rect.position.x + rect.size.x * 0.5 + world_offset.x
		var cz: float = rect.position.y + rect.size.y * 0.5 + world_offset.z
		room_centers.append(Vector3(cx, world_offset.y, cz))

		_build_room_floor(b_visual_root, building_id, room, world_offset)

		var want_shadow: bool = bool(room.get("light_shadow", false))
		var use_shadow: bool = false
		if want_shadow and not shadow_budget.is_empty() and int(shadow_budget[0]) > 0:
			use_shadow = true
			shadow_budget[0] = int(shadow_budget[0]) - 1
		var lamp_range: float = maxf(Tuning.HOUSE_LAMP_RANGE, maxf(rect.size.x, rect.size.y) * 0.85)
		var lamp: OmniLight3D = EnvironmentBuilder.add_room_lamp(
			lights_parent,
			"Lamp_%s_%s" % [building_id, String(room["id"])],
			Vector3(cx, world_offset.y + Tuning.CEILING_LIGHT_HEIGHT, cz),
			use_shadow,
			Tuning.HOUSE_LAMP_ENERGY * 0.85,
			lamp_range
		)
		if lamp != null:
			lamps.append(lamp)

	# 2. 室内装饰地毯
	var rugs: Array = data.get("rugs", [])
	for rug_var: Variant in rugs:
		if not (rug_var is Dictionary):
			continue
		var rug_info: Dictionary = rug_var as Dictionary
		var rug_inst := MeshInstance3D.new()
		rug_inst.name = "Rug_%s" % building_id
		var rug_mesh := PlaneMesh.new()
		rug_mesh.size = rug_info["size"]
		rug_inst.mesh = rug_mesh
		var c: Vector3 = rug_info["center"]
		rug_inst.position = Vector3(c.x + world_offset.x, world_offset.y + 0.010, c.z + world_offset.z)
		rug_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rug_mat := StandardMaterial3D.new()
		rug_mat.albedo_texture = ProcTextures.get_rug_texture()
		rug_mat.roughness = 0.96
		rug_inst.material_override = rug_mat
		b_visual_root.add_child(rug_inst)

	# 3. 墙板、门洞横梁、金属卷帘门与玻璃窗（按加固等级升级材质）
	var walls: Array = data.get("walls", [])
	for wall_var: Variant in walls:
		if not (wall_var is Dictionary):
			continue
		var wall_def: Dictionary = wall_var as Dictionary
		_build_wall(
			building_id,
			wall_def,
			world_offset,
			reinforce_level,
			b_visual_root,
			breakables_layer,
			nav_region,
			cutaway_walls,
			shared_mats,
			on_panel_broken,
			on_panel_damaged,
			on_window_broken,
			panels,
			furniture_nodes,
			window_records
		)

	# 3.5 每个房间转角一根可破坏承重方柱（砖或混凝土，血量高于墙板）
	_build_corner_pillars(
		building_id,
		String(building_cfg.get("template", "")),
		data,
		local_bounds,
		world_offset,
		reinforce_level,
		nav_region,
		cutaway_walls,
		shared_mats,
		on_panel_broken,
		on_panel_damaged,
		panels,
		pillars
	)

	# 4. 室内家具与物件（加固后家具价值 ×1.5/级）
	var furniture_list: Array = data.get("furniture", [])
	for item_var: Variant in furniture_list:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var mat_type: int = int(item["type"])
		var spec: Dictionary = BreakableMaterials.get_spec(mat_type)
		var size_override: Vector3 = item.get("size", Vector3.ZERO)
		var actual_size: Vector3 = size_override if size_override != Vector3.ZERO else (spec["size"] as Vector3)
		var pos_2d: Vector2 = item["pos"]
		var color_ov: Color = item.get("color", Color.TRANSPARENT)

		var b: Breakable = _BreakableScript.new()
		b.building_id = building_id
		if item.has("id"):
			b.custom_id = String(item["id"])
			b.name = "Item_%s_%s" % [building_id, b.custom_id]
		else:
			b.name = "Item_%s_%d" % [building_id, breakables_layer.get_child_count()]
		b.position = Vector3(pos_2d.x + world_offset.x, world_offset.y + actual_size.y * 0.5, pos_2d.y + world_offset.z)
		b.rotation.y = float(item.get("rot_y", 0.0))
		b.init_material(mat_type, size_override, color_ov)
		b.set_value_mult(furn_value_mult)
		if mat_type == BreakableMaterials.Type.CAR and on_car_alarm.is_valid():
			b.car_alarm_triggered.connect(on_car_alarm)
		breakables_layer.add_child(b)
		furniture_nodes.append(b)

	# 5. 室内墙面监控摄像头（绑定到同栋楼最近墙板，墙碎随落）
	var cameras_list: Array = data.get("cameras", [])
	for cam_var: Variant in cameras_list:
		if not (cam_var is Dictionary):
			continue
		var cam_info: Dictionary = cam_var as Dictionary
		var cam_b: Breakable = _BreakableScript.new()
		cam_b.building_id = building_id
		var cid: String = String(cam_info.get("id", "cam"))
		cam_b.custom_id = "%s_%s" % [building_id, cid]
		cam_b.name = "Camera_%s" % cam_b.custom_id
		var c_pos: Vector3 = cam_info["pos"]
		cam_b.position = c_pos + world_offset
		cam_b.rotation.y = float(cam_info.get("rot_y", 0.0))
		cam_b.init_material(BreakableMaterials.Type.CAMERA)
		breakables_layer.add_child(cam_b)
		cameras.append(cam_b)
		_bind_camera_to_nearest_panel(cam_b, panels, panel_cameras)

	# 6. 建筑屋顶（每栋不同颜色和造型，进楼时 0.25s 淡出）；画中世界按画风另盖
	var skinned: bool = HouseSkin.active()
	var roof_info: Dictionary = HouseSkin.new().build(b_visual_root, building_cfg, world_bounds, world_offset.y) if skinned or HouseSkin.tiled(building_cfg) else _build_roof(b_visual_root, building_cfg, world_bounds, world_offset.y)

	# 6.5 特定建筑的地面层门口装饰（图书馆门口台阶+石柱、教学楼门口台阶+旗杆）
	var template_name: String = String(building_cfg.get("template", ""))
	if skinned:
		pass
	elif template_name == "library":
		_build_library_exterior(b_visual_root, world_bounds, world_offset.y)
	elif template_name == "school_building":
		_build_school_exterior(b_visual_root, world_bounds, world_offset.y)

	# 7. 若已加固，在外墙南立面挂“加固 Lv.X”金属牌子
	var reinforce_sign: Node3D = null
	if reinforce_level > 0:
		reinforce_sign = _build_reinforce_sign(b_visual_root, building_id, reinforce_level, world_bounds, world_offset.y)

	var load_bearing_total: int = 0
	for p_v: Variant in panels:
		if p_v is WallPanel and (p_v as WallPanel).is_load_bearing:
			load_bearing_total += 1

	return {
		"id": building_id,
		"template": String(building_cfg.get("template", "")),
		"name": building_name,
		"chunk_idx": int(building_cfg.get("chunk_idx", 0)),
		"reinforce_level": reinforce_level,
		"world_offset": world_offset,
		"world_bounds": world_bounds,
		"building_cfg": building_cfg,
		"data": data,
		"visual_root": b_visual_root,
		"roof_root": roof_info["root"],
		"roof_materials": roof_info["materials"],
		"roof_meshes": roof_info["meshes"],
		"roof_labels": roof_info.get("labels", []),
		"roof_aabb": roof_info["aabb"],
		"roof_alpha": 1.0,
		"reinforce_sign": reinforce_sign,
		"panels": panels,
		"pillars": pillars,
		"load_bearing_total": maxi(1, load_bearing_total),
		"furniture_nodes": furniture_nodes,
		"cameras": cameras,
		"panel_cameras": panel_cameras,
		"window_records": window_records,
		"room_centers": room_centers,
		"lamps": lamps,
	}


func _build_room_floor(parent: Node3D, building_id: String, room: Dictionary, world_offset: Vector3) -> void:
	var rect: Rect2 = room["rect"]
	var floor_type: String = String(room.get("floor_type", "wood"))
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "Floor_%s_%s" % [building_id, String(room["id"])]
	var plane := PlaneMesh.new()
	plane.size = rect.size
	floor_inst.mesh = plane
	floor_inst.position = Vector3(
		rect.position.x + rect.size.x * 0.5 + world_offset.x,
		world_offset.y + 0.004,
		rect.position.y + rect.size.y * 0.5 + world_offset.z
	)

	var mat := StandardMaterial3D.new()
	match floor_type:
		"tile":
			mat.albedo_texture = ProcTextures.get_tile_floor_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.42, rect.size.y * 0.42, 1.0)
			mat.roughness = 0.45
		"carpet_wood":
			mat.albedo_texture = ProcTextures.get_carpet_wood_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.32, rect.size.y * 0.32, 1.0)
			mat.roughness = 0.82
		"concrete":
			mat.albedo_texture = ProcTextures.get_sidewalk_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.35, rect.size.y * 0.35, 1.0)
			mat.roughness = 0.85
		"dirt":
			mat.albedo_texture = ProcTextures.get_dirt_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.35, rect.size.y * 0.35, 1.0)
			mat.roughness = 0.94
		_:
			mat.albedo_texture = ProcTextures.get_floor_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.32, rect.size.y * 0.32, 1.0)
			mat.roughness = 0.72

	floor_inst.material_override = mat
	parent.add_child(floor_inst)


func _build_wall(
	building_id: String,
	wall_def: Dictionary,
	world_offset: Vector3,
	reinforce_level: int,
	b_visual_root: Node3D,
	breakables_layer: Node3D,
	nav_region: NavigationRegion3D,
	cutaway_walls: CutawayWalls,
	shared_mats: Dictionary,
	on_panel_broken: Callable,
	on_panel_damaged: Callable,
	on_window_broken: Callable,
	panels_out: Array,
	furniture_out: Array[Breakable],
	window_records_out: Dictionary
) -> void:
	var wt: float = float(wall_def.get("thickness", Tuning.WALL_THICKNESS))
	var wh: float = float(wall_def.get("height", Tuning.WALL_HEIGHT))
	var top_t: float = Tuning.WALL_TOP_THICKNESS
	var local_wall_id: String = String(wall_def.get("id", "wall"))
	var wall_id: String = "%s_%s" % [building_id, local_wall_id]
	var is_outer: bool = bool(wall_def.get("is_outer", local_wall_id.begins_with("outer_")))
	var is_horiz: bool = String(wall_def["orientation"]) == "horizontal"
	var orient_int: int = CutawayWalls.Orientation.HORIZONTAL if is_horiz else CutawayWalls.Orientation.VERTICAL
	var axis_offset: float = world_offset.z if is_horiz else world_offset.x
	var span_offset: float = world_offset.x if is_horiz else world_offset.z
	var axis_pos: float = float(wall_def["pos"]) + axis_offset
	var raw_from: float = float(wall_def["from"]) + span_offset
	var raw_to: float = float(wall_def["to"]) + span_offset
	var always_low: bool = bool(wall_def.get("always_low", false))

	var wall_mat_name: String = String(wall_def.get("wall_mat", "brick" if is_outer else "plaster"))
	var mat_type: int = _upgrade_wall_mat(_mat_name_to_type(wall_mat_name), reinforce_level)

	var outward_dir: Vector3 = wall_def.get("outward_dir", Vector3.ZERO)
	if is_outer and outward_dir.length_squared() < 0.01:
		var local_pos: float = float(wall_def["pos"])
		if is_horiz:
			outward_dir = Vector3(0.0, 0.0, -1.0 if local_pos < 0.0 else 1.0)
		else:
			outward_dir = Vector3(-1.0 if local_pos < 0.0 else 1.0, 0.0, 0.0)

	var span_start: float = raw_from
	var span_end: float = raw_to
	if bool(wall_def.get("extend_ends", false)):
		span_start -= wt * 0.5
		span_end += wt * 0.5
	elif bool(wall_def.get("inset_ends", false)):
		span_start += wt * 0.5
		span_end -= wt * 0.5

	var openings_raw: Array = wall_def.get("openings", [])
	var openings: Array[Dictionary] = []
	for op_var: Variant in openings_raw:
		if op_var is Dictionary:
			openings.append(op_var as Dictionary)
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["center"]) < float(b["center"]))

	var cursor: float = span_start
	for op: Dictionary in openings:
		var op_center: float = float(op["center"]) + span_offset
		var op_w: float = float(op["width"])
		var op_start: float = op_center - op_w * 0.5
		var op_end: float = op_center + op_w * 0.5

		if op_start > cursor + 0.02:
			_emit_wall_panels(
				building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
				axis_pos, cursor, op_start, 0.0, wh, wt, top_t, always_low, false,
				b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
			)

		_build_opening(
			building_id, op, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
			axis_pos, op_center, op_w, wh, wt, top_t, always_low,
			b_visual_root, breakables_layer, nav_region, cutaway_walls, shared_mats,
			on_panel_broken, on_panel_damaged, on_window_broken, panels_out, furniture_out, window_records_out
		)
		cursor = maxf(cursor, op_end)

	if span_end > cursor + 0.02:
		_emit_wall_panels(
			building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
			axis_pos, cursor, span_end, 0.0, wh, wt, top_t, always_low, false,
			b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
		)


func _upgrade_wall_mat(base_mat: int, reinforce_level: int) -> int:
	if reinforce_level <= 0:
		return base_mat
	var cur: int = base_mat
	for _lv: int in range(reinforce_level):
		if cur == BreakableMaterials.Type.WALL_PLASTER:
			cur = BreakableMaterials.Type.WALL_BRICK
		elif cur == BreakableMaterials.Type.WALL_BRICK or cur == BreakableMaterials.Type.WALL_METAL:
			cur = BreakableMaterials.Type.WALL_CONCRETE
	return cur


func _mat_name_to_type(mat_name: String) -> int:
	match mat_name:
		"brick":
			return BreakableMaterials.Type.WALL_BRICK
		"metal":
			return BreakableMaterials.Type.WALL_METAL
		"concrete":
			return BreakableMaterials.Type.WALL_CONCRETE
		_:
			return BreakableMaterials.Type.WALL_PLASTER


func _emit_wall_panels(
	building_id: String,
	wall_id: String,
	mat_type: int,
	reinforce_level: int,
	is_outer: bool,
	outward_dir: Vector3,
	is_horiz: bool,
	orient_int: int,
	axis_pos: float,
	seg_start: float,
	seg_end: float,
	base_y: float,
	wh: float,
	wt: float,
	top_t: float,
	always_low: bool,
	is_lintel: bool,
	b_visual_root: Node3D,
	nav_region: NavigationRegion3D,
	cutaway_walls: CutawayWalls,
	shared_mats: Dictionary,
	on_panel_broken: Callable,
	on_panel_damaged: Callable,
	panels_out: Array
) -> void:
	var total_len: float = seg_end - seg_start
	if total_len <= 0.04:
		return
	var target_w: float = maxf(Tuning.WALL_PANEL_TARGET_WIDTH, 0.5)
	var splits: int = maxi(1, int(roundf(total_len / target_w)))
	var step: float = total_len / float(splits)
	for i: int in range(splits):
		var a: float = seg_start + step * float(i)
		var b: float = seg_start + step * float(i + 1)
		_create_wall_panel(
			building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
			axis_pos, a, b, base_y, wh, wt, top_t, always_low, is_lintel,
			b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
		)


func _create_wall_panel(
	building_id: String,
	wall_id: String,
	mat_type: int,
	reinforce_level: int,
	is_outer: bool,
	outward_dir: Vector3,
	is_horiz: bool,
	orient_int: int,
	axis_pos: float,
	a: float,
	b: float,
	base_y: float,
	wh: float,
	wt: float,
	top_t: float,
	always_low: bool,
	is_lintel: bool,
	b_visual_root: Node3D,
	nav_region: NavigationRegion3D,
	cutaway_walls: CutawayWalls,
	shared_mats: Dictionary,
	on_panel_broken: Callable,
	on_panel_damaged: Callable,
	panels_out: Array
) -> WallPanel:
	var mid: float = (a + b) * 0.5
	var base_xz: Vector3 = Vector3(mid, 0.0, axis_pos) if is_horiz else Vector3(axis_pos, 0.0, mid)

	var body_mat: StandardMaterial3D
	var cap_mat: StandardMaterial3D
	if mat_type == BreakableMaterials.Type.WALL_CONCRETE:
		body_mat = (shared_mats["concrete_lintel"] if is_lintel else shared_mats["concrete_wall"]) as StandardMaterial3D
		cap_mat = shared_mats["concrete_top"] as StandardMaterial3D
	elif mat_type == BreakableMaterials.Type.WALL_BRICK:
		body_mat = (shared_mats["brick_lintel"] if is_lintel else shared_mats["brick_wall"]) as StandardMaterial3D
		cap_mat = shared_mats["brick_top"] as StandardMaterial3D
	elif mat_type == BreakableMaterials.Type.WALL_METAL:
		body_mat = (shared_mats["metal_lintel"] if is_lintel else shared_mats["metal_wall"]) as StandardMaterial3D
		cap_mat = shared_mats["metal_top"] as StandardMaterial3D
	else:
		body_mat = (shared_mats["plaster_lintel"] if is_lintel else shared_mats["plaster_wall"]) as StandardMaterial3D
		cap_mat = shared_mats["plaster_top"] as StandardMaterial3D

	var panel: WallPanel = _WallPanelScript.new()
	panel.name = "WallPanel_%s_%d" % [wall_id, panels_out.size()]
	panel.position = base_xz
	panel.setup_panel({
		"building_id": building_id,
		"wall_id": wall_id,
		"mat_type": mat_type,
		"reinforce_level": reinforce_level,
		"is_outer": is_outer,
		"is_horiz": is_horiz,
		"is_lintel": is_lintel,
		"is_pillar": false,
		"is_load_bearing": is_outer or is_lintel,
		"axis_pos": axis_pos,
		"span_a": a,
		"span_b": b,
		"outward_dir": outward_dir,
		"base_y": base_y,
		"full_height": wh,
		"top_thickness": top_t,
		"thickness": wt,
	}, body_mat, cap_mat)
	if on_panel_broken.is_valid():
		panel.broken.connect(on_panel_broken)
	if on_panel_damaged.is_valid():
		panel.damaged.connect(on_panel_damaged)

	if is_lintel:
		b_visual_root.add_child(panel)
		var lintel_nodes: Array[Node3D] = [panel.get_lintel_visual()]
		panel.cutaway_seg_id = cutaway_walls.register_segment(
			orient_int, base_xz, null, null, wh, top_t, always_low, lintel_nodes, building_id
		)
	else:
		nav_region.add_child(panel)
		panel.cutaway_seg_id = cutaway_walls.register_segment(
			orient_int, base_xz, panel.get_body_mesh(), panel.get_cap_mesh(), wh, top_t, always_low, [], building_id
		)

	panels_out.append(panel)
	return panel


func _build_corner_pillars(
	building_id: String,
	template_name: String,
	data: Dictionary,
	local_bounds: Rect2,
	world_offset: Vector3,
	reinforce_level: int,
	nav_region: NavigationRegion3D,
	cutaway_walls: CutawayWalls,
	shared_mats: Dictionary,
	on_panel_broken: Callable,
	on_panel_damaged: Callable,
	panels_out: Array,
	pillars_out: Array
) -> void:
	var corners: Array[Vector2] = []
	var rooms: Array = data.get("rooms", [])
	for r_var: Variant in rooms:
		if not (r_var is Dictionary):
			continue
		var rect: Rect2 = (r_var as Dictionary)["rect"] as Rect2
		for pt: Vector2 in [
			Vector2(rect.position.x, rect.position.y),
			Vector2(rect.end.x, rect.position.y),
			Vector2(rect.position.x, rect.end.y),
			Vector2(rect.end.x, rect.end.y),
		]:
			_append_unique_corner(corners, pt, 0.50)

	# 加油站前坪补齐两根南侧雨棚立柱（真承重柱）
	if template_name == "gas_station":
		_append_unique_corner(corners, Vector2(-local_bounds.size.x * 0.44, local_bounds.end.y - 0.45), 0.50)
		_append_unique_corner(corners, Vector2(local_bounds.size.x * 0.44, local_bounds.end.y - 0.45), 0.50)

	var walls: Array = data.get("walls", [])
	var pillar_mat: int = BreakableMaterials.Type.WALL_CONCRETE if reinforce_level >= 1 else BreakableMaterials.Type.WALL_BRICK
	var body_mat: StandardMaterial3D = (shared_mats["concrete_wall"] if pillar_mat == BreakableMaterials.Type.WALL_CONCRETE else shared_mats["brick_wall"]) as StandardMaterial3D
	var cap_mat: StandardMaterial3D = shared_mats["pillar_cap"] as StandardMaterial3D
	var wh: float = Tuning.WALL_HEIGHT
	var top_t: float = Tuning.WALL_TOP_THICKNESS + 0.04
	var p_size: float = Tuning.PILLAR_SIZE_XZ

	for c_idx: int in range(corners.size()):
		var pt: Vector2 = corners[c_idx]
		if _point_inside_wall_opening(pt, walls):
			continue
		var world_pos := Vector3(pt.x + world_offset.x, world_offset.y, pt.y + world_offset.z)
		var out_v := Vector3(pt.x, 0.0, pt.y)
		var out_dir: Vector3 = out_v.normalized() if out_v.length_squared() > 0.01 else Vector3(0.0, 0.0, 1.0)
		var on_south: bool = absf(pt.y - local_bounds.end.y) <= 0.65

		var pillar: WallPanel = _WallPanelScript.new()
		pillar.name = "Pillar_%s_%d" % [building_id, c_idx]
		pillar.position = world_pos
		pillar.setup_panel({
			"building_id": building_id,
			"wall_id": "%s_pillar_%d" % [building_id, c_idx],
			"mat_type": pillar_mat,
			"reinforce_level": reinforce_level,
			"is_outer": true,
			"is_horiz": true,
			"is_lintel": false,
			"is_pillar": true,
			"is_load_bearing": true,
			"pillar_size": p_size,
			"axis_pos": world_pos.z,
			"span_a": world_pos.x - p_size * 0.5,
			"span_b": world_pos.x + p_size * 0.5,
			"outward_dir": out_dir,
			"base_y": 0.0,
			"full_height": wh,
			"top_thickness": top_t,
			"thickness": p_size,
		}, body_mat, cap_mat)
		if on_panel_broken.is_valid():
			pillar.broken.connect(on_panel_broken)
		if on_panel_damaged.is_valid():
			pillar.damaged.connect(on_panel_damaged)

		nav_region.add_child(pillar)
		pillar.cutaway_seg_id = cutaway_walls.register_segment(
			CutawayWalls.Orientation.HORIZONTAL,
			world_pos,
			pillar.get_body_mesh(),
			pillar.get_cap_mesh(),
			wh,
			top_t,
			on_south,
			[],
			building_id
		)
		panels_out.append(pillar)
		pillars_out.append(pillar)


func _append_unique_corner(arr: Array[Vector2], pt: Vector2, min_dist: float) -> void:
	var min_sq: float = min_dist * min_dist
	for existing: Vector2 in arr:
		if existing.distance_squared_to(pt) < min_sq:
			return
	arr.append(pt)


func _point_inside_wall_opening(pt: Vector2, walls: Array) -> bool:
	for w_var: Variant in walls:
		if not (w_var is Dictionary):
			continue
		var wd: Dictionary = w_var as Dictionary
		var is_h: bool = String(wd["orientation"]) == "horizontal"
		var wpos: float = float(wd["pos"])
		var perp_dist: float = absf(pt.y - wpos) if is_h else absf(pt.x - wpos)
		if perp_dist > 0.55:
			continue
		var along: float = pt.x if is_h else pt.y
		for op_v: Variant in wd.get("openings", []):
			if not (op_v is Dictionary):
				continue
			var op: Dictionary = op_v as Dictionary
			var oc: float = float(op["center"])
			var ow: float = float(op["width"])
			if along > oc - ow * 0.5 + 0.12 and along < oc + ow * 0.5 - 0.12:
				return true
	return false


func _build_reinforce_sign(
	parent: Node3D,
	building_id: String,
	reinforce_level: int,
	world_bounds: Rect2,
	base_y: float
) -> Node3D:
	var sign_root := Node3D.new()
	sign_root.name = "ReinforceSign_%s" % building_id
	var cx: float = world_bounds.position.x + world_bounds.size.x * 0.5
	var sz: float = world_bounds.end.y + 0.34
	sign_root.position = Vector3(cx, base_y + Tuning.WALL_HEIGHT - 0.10, sz)
	parent.add_child(sign_root)

	var board := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(3.1, 0.78, 0.14)
	board.mesh = b_box
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = _PAL.REINFORCE_BADGE_BG
	b_mat.metallic = 0.45
	b_mat.roughness = 0.38
	ProcTextures.apply_outline(b_mat)
	board.material_override = b_mat
	sign_root.add_child(board)

	var trim := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(3.18, 0.08, 0.16)
	trim.mesh = t_box
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = _PAL.REINFORCE_BADGE_GOLD
	t_mat.emission_enabled = true
	t_mat.emission = _PAL.REINFORCE_BADGE_GOLD
	t_mat.emission_energy_multiplier = 1.2
	trim.material_override = t_mat
	trim.position = Vector3(0.0, 0.36, 0.0)
	sign_root.add_child(trim)

	var lbl := Label3D.new()
	lbl.text = "加固 Lv.%d" % reinforce_level
	lbl.font = FX.get_ui_font()
	lbl.font_size = 56
	lbl.outline_size = 10
	lbl.pixel_size = 0.011
	lbl.position = Vector3(0.0, -0.02, 0.09)
	lbl.modulate = _PAL.REINFORCE_BADGE_GOLD
	lbl.outline_modulate = _PAL.OUTLINE
	lbl.shaded = false
	sign_root.add_child(lbl)

	return sign_root


func _build_opening(
	building_id: String,
	op: Dictionary,
	wall_id: String,
	mat_type: int,
	reinforce_level: int,
	is_outer: bool,
	outward_dir: Vector3,
	is_horiz: bool,
	orient_int: int,
	axis_pos: float,
	op_center: float,
	op_w: float,
	wh: float,
	wt: float,
	top_t: float,
	always_low: bool,
	b_visual_root: Node3D,
	breakables_layer: Node3D,
	nav_region: NavigationRegion3D,
	cutaway_walls: CutawayWalls,
	shared_mats: Dictionary,
	on_panel_broken: Callable,
	on_panel_damaged: Callable,
	on_window_broken: Callable,
	panels_out: Array,
	furniture_out: Array[Breakable],
	window_records_out: Dictionary
) -> void:
	var local_op_id: String = String(op.get("id", "op"))
	var unique_op_id: String = "%s_%s" % [building_id, local_op_id]
	var kind: String = String(op.get("kind", "door"))
	var op_start: float = op_center - op_w * 0.5
	var op_end: float = op_center + op_w * 0.5
	var base_xz: Vector3 = Vector3(op_center, 0.0, axis_pos) if is_horiz else Vector3(axis_pos, 0.0, op_center)

	if kind == "door":
		if wh - Tuning.DOOR_HEIGHT > 0.12:
			_emit_wall_panels(
				building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
				axis_pos, op_start, op_end, Tuning.DOOR_HEIGHT, wh, wt, top_t, always_low, true,
				b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
			)
		return

	if kind == "shutter":
		# 车库金属卷帘门：下方为可凹陷的金属墙板（加固后升混凝土），上方保留原墙体横梁
		var shutter_h: float = float(op.get("height", 2.15))
		var shutter_mat: int = _upgrade_wall_mat(BreakableMaterials.Type.WALL_METAL, reinforce_level)
		_emit_wall_panels(
			building_id, "%s_shutter" % wall_id, shutter_mat, reinforce_level, is_outer, outward_dir,
			is_horiz, orient_int, axis_pos, op_start, op_end, 0.0, shutter_h, minf(wt, 0.34), top_t, always_low, false,
			b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
		)
		if wh - shutter_h > 0.12:
			_emit_wall_panels(
				building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
				axis_pos, op_start, op_end, shutter_h, wh, wt, top_t, always_low, true,
				b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
			)
		return

	if kind == "window":
		var win_h: float = float(op.get("height", Tuning.WINDOW_HEIGHT))
		if wh - win_h > 0.12:
			_emit_wall_panels(
				building_id, wall_id, mat_type, reinforce_level, is_outer, outward_dir, is_horiz, orient_int,
				axis_pos, op_start, op_end, win_h, wh, wt, top_t, always_low, true,
				b_visual_root, nav_region, cutaway_walls, shared_mats, on_panel_broken, on_panel_damaged, panels_out
			)

		var win_b: Breakable = _BreakableScript.new()
		win_b.building_id = building_id
		win_b.name = "Window_%s" % unique_op_id
		win_b.custom_id = unique_op_id
		win_b.position = base_xz + Vector3(0.0, win_h * 0.5, 0.0)
		win_b.rotation.y = 0.0 if is_horiz else PI * 0.5
		win_b.init_material(BreakableMaterials.Type.WINDOW, Vector3(op_w, win_h, 0.16))
		if on_window_broken.is_valid():
			win_b.window_broken.connect(on_window_broken)
		breakables_layer.add_child(win_b)
		furniture_out.append(win_b)

		var blocker := StaticBody3D.new()
		blocker.name = "WindowNavBlocker_%s" % unique_op_id
		blocker.collision_layer = 1
		blocker.collision_mask = 0
		var b_col := CollisionShape3D.new()
		var b_shape := BoxShape3D.new()
		b_shape.size = Vector3(op_w, wh, 0.18) if is_horiz else Vector3(0.18, wh, op_w)
		b_col.shape = b_shape
		b_col.position = base_xz + Vector3(0.0, wh * 0.5, 0.0)
		blocker.add_child(b_col)
		nav_region.add_child(blocker)

		window_records_out[unique_op_id] = {
			"blocker": blocker,
			"building_id": building_id,
		}


func _bind_camera_to_nearest_panel(cam_b: Breakable, panels: Array, panel_cameras_out: Dictionary) -> void:
	var best_panel: WallPanel = null
	var best_dist: float = 1.25
	var cp: Vector3 = cam_b.position
	for p_var: Variant in panels:
		if not is_instance_valid(p_var) or not (p_var is WallPanel):
			continue
		var panel: WallPanel = p_var as WallPanel
		if panel.is_lintel:
			continue
		var closest: Vector3 = panel.get_closest_point_to(cp)
		var d: float = Vector2(closest.x - cp.x, closest.z - cp.z).length()
		if d < best_dist:
			best_dist = d
			best_panel = panel
	if best_panel != null:
		var pid: int = best_panel.get_instance_id()
		if not panel_cameras_out.has(pid):
			panel_cameras_out[pid] = []
		(panel_cameras_out[pid] as Array).append(cam_b)


func _build_roof(
	parent: Node3D,
	building_cfg: Dictionary,
	world_bounds: Rect2,
	base_y: float
) -> Dictionary:
	var building_id: String = String(building_cfg.get("id", "building"))
	var roof_style: String = String(building_cfg.get("roof_style", "flat"))
	var roof_col: Color = building_cfg.get("roof_color", _PAL.ROOF_GARAGE)
	var trim_col: Color = building_cfg.get("roof_trim_color", roof_col.darkened(0.25))

	var roof_root := Node3D.new()
	roof_root.name = "Roof_%s" % building_id
	parent.add_child(roof_root)

	var main_mat := StandardMaterial3D.new()
	main_mat.albedo_color = roof_col
	main_mat.roughness = 0.82

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.roughness = 0.72

	var mats: Array[StandardMaterial3D] = [main_mat, trim_mat]
	var meshes: Array[MeshInstance3D] = []
	var labels: Array[Label3D] = []

	var cx: float = world_bounds.position.x + world_bounds.size.x * 0.5
	var cz: float = world_bounds.position.y + world_bounds.size.y * 0.5
	var bw: float = world_bounds.size.x
	var bd: float = world_bounds.size.y
	var wh: float = Tuning.WALL_HEIGHT
	var roof_top_y: float = base_y + wh + 0.65

	if roof_style == "pitched":
		# 阶梯式坡顶（老板的房子）：宽檐底盘 + 逐级收窄坡顶 + 屋脊，易辨认且立影好看
		var ov: float = 0.55
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.24, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.12, cz), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 1.2, 0.42, bd - 1.4), Vector3(cx, base_y + wh + 0.45, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 4.0, 0.44, bd - 4.4), Vector3(cx, base_y + wh + 0.88, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 7.0, 0.34, bd - 7.8), Vector3(cx, base_y + wh + 1.27, cz), trim_mat))
		roof_top_y = base_y + wh + 1.45
	elif roof_style == "flat_store":
		# 便利店平顶 + 南立面彩色招牌檐口与空调外机
		var ov: float = 0.42
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.28, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.14, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0 + 0.10, 0.32, 0.38), Vector3(cx, base_y + wh + 0.38, world_bounds.end.y + ov - 0.12), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(1.6, 0.65, 1.2), Vector3(cx - bw * 0.28, base_y + wh + 0.56, cz - bd * 0.18), trim_mat))
		roof_top_y = base_y + wh + 0.72
	elif roof_style == "flat_shack":
		# 工地板房铁皮微坡平顶 + 顶部肋条
		var ov: float = 0.35
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.22, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.11, cz), main_mat))
		for rx_i: int in range(5):
			var frac: float = float(rx_i) / 4.0
			var rx: float = lerpf(world_bounds.position.x + 0.6, world_bounds.end.x - 0.6, frac)
			meshes.append(_add_roof_box(roof_root, Vector3(0.28, 0.14, bd + ov * 2.0), Vector3(rx, base_y + wh + 0.28, cz), trim_mat))
		roof_top_y = base_y + wh + 0.40
	elif roof_style == "flat_apartment":
		# 居民公寓平顶 + 女儿墙 + 顶部楼梯间小房与空调外机
		var ov: float = 0.38
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.28, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.14, cz), main_mat))
		var rim_h: float = 0.36
		var rim_y: float = base_y + wh + 0.28 + rim_h * 0.5
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, rim_h, 0.30), Vector3(cx, rim_y, world_bounds.position.y - ov + 0.15), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, rim_h, 0.30), Vector3(cx, rim_y, world_bounds.end.y + ov - 0.15), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.30, rim_h, bd + ov * 2.0), Vector3(world_bounds.position.x - ov + 0.15, rim_y, cz), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.30, rim_h, bd + ov * 2.0), Vector3(world_bounds.end.x + ov - 0.15, rim_y, cz), trim_mat))
		# 楼梯间屋顶小间与两台水箱/空调外机
		meshes.append(_add_roof_box(roof_root, Vector3(4.2, 1.05, 3.2), Vector3(cx - bw * 0.22, base_y + wh + 0.80, cz - bd * 0.12), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(1.5, 0.72, 1.2), Vector3(cx + bw * 0.24, base_y + wh + 0.64, cz + bd * 0.10), main_mat))
		roof_top_y = base_y + wh + 1.35
	elif roof_style == "canopy_gas":
		# 加油站高大亮红招牌雨棚 + 亮黄饰条（前坪立柱已升级为可破坏真承重柱）
		var ov: float = 0.50
		var canopy_y: float = base_y + wh + 0.26
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.34, bd + ov * 2.0), Vector3(cx, canopy_y, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0 + 0.12, 0.18, bd + ov * 2.0 + 0.12), Vector3(cx, canopy_y + 0.24, cz), trim_mat))
		roof_top_y = canopy_y + 0.45
	elif roof_style == "flat_warehouse":
		# 金属仓库大跨度铁皮顶 + 横向钢梁与采光带
		var ov: float = 0.40
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.26, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.13, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 1.2, 0.32, bd - 2.4), Vector3(cx, base_y + wh + 0.42, cz), main_mat))
		for rx_i: int in range(4):
			var frac: float = (float(rx_i) + 0.5) / 4.0
			var rx: float = lerpf(world_bounds.position.x + 1.0, world_bounds.end.x - 1.0, frac)
			meshes.append(_add_roof_box(roof_root, Vector3(0.32, 0.18, bd + ov * 2.0), Vector3(rx, base_y + wh + 0.62, cz), trim_mat))
		roof_top_y = base_y + wh + 0.78
	elif roof_style == "library_classic":
		# 图书馆古典檐口 + 阶梯式深蓝屋顶 + 天窗 + 南立面“图书馆”招牌
		var ov: float = 0.52
		# 古典米白石质宽檐
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.28, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.14, cz), trim_mat))
		# 主屋顶两级坡顶
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 0.8, 0.48, bd - 0.8), Vector3(cx, base_y + wh + 0.52, cz), main_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 3.6, 0.44, bd - 3.6), Vector3(cx, base_y + wh + 0.96, cz), main_mat))
		# 顶部采光天窗（暖白玻璃感）
		var sky_mat := StandardMaterial3D.new()
		sky_mat.albedo_color = _PAL.WINDOW
		sky_mat.emission_enabled = true
		sky_mat.emission = _PAL.WINDOW
		sky_mat.emission_energy_multiplier = 0.75
		sky_mat.roughness = 0.25
		mats.append(sky_mat)
		meshes.append(_add_roof_box(roof_root, Vector3(bw * 0.42, 0.26, bd * 0.26), Vector3(cx, base_y + wh + 1.28, cz), sky_mat))
		# 南侧古典门廊山花与“图书馆”招牌
		var sign_bg_mat := StandardMaterial3D.new()
		sign_bg_mat.albedo_color = _PAL.LIBRARY_SIGN_BG
		sign_bg_mat.roughness = 0.55
		mats.append(sign_bg_mat)
		var sign_z: float = world_bounds.end.y + ov - 0.04
		meshes.append(_add_roof_box(roof_root, Vector3(5.6, 1.05, 0.24), Vector3(cx, base_y + wh + 0.68, sign_z), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(5.2, 0.82, 0.28), Vector3(cx, base_y + wh + 0.68, sign_z + 0.04), sign_bg_mat))
		var lib_lbl := Label3D.new()
		lib_lbl.text = "图 书 馆"
		lib_lbl.font = FX.get_ui_font()
		lib_lbl.font_size = 76
		lib_lbl.outline_size = 12
		lib_lbl.pixel_size = 0.011
		lib_lbl.position = Vector3(cx, base_y + wh + 0.68, sign_z + 0.20)
		lib_lbl.modulate = _PAL.ROOF_LIBRARY_TRIM
		lib_lbl.outline_modulate = _PAL.OUTLINE
		lib_lbl.shaded = false
		roof_root.add_child(lib_lbl)
		labels.append(lib_lbl)
		roof_top_y = base_y + wh + 1.55
	elif roof_style == "school_multistory":
		# 教学楼多层结构（二楼外墙 + 整齐双排窗户 + 屋顶钟楼 + “教学楼”大招牌；进楼时整套平滑淡出）
		var ov: float = 0.36
		var upper_h: float = 2.15
		var upper_y: float = base_y + wh + 0.16 + upper_h * 0.5
		var upper_wall_mat := StandardMaterial3D.new()
		upper_wall_mat.albedo_color = _PAL.SCHOOL_UPPER_WALL
		upper_wall_mat.roughness = 0.88
		var win_mat := StandardMaterial3D.new()
		win_mat.albedo_color = _PAL.SCHOOL_WIN_GLOW
		win_mat.emission_enabled = true
		win_mat.emission = _PAL.SCHOOL_WIN_GLOW
		win_mat.emission_energy_multiplier = 0.65
		win_mat.roughness = 0.22
		var sign_mat := StandardMaterial3D.new()
		sign_mat.albedo_color = _PAL.SCHOOL_SIGN_BG
		sign_mat.roughness = 0.55
		var clock_mat := StandardMaterial3D.new()
		clock_mat.albedo_color = _PAL.SCHOOL_CLOCK_FACE
		clock_mat.roughness = 0.45
		var hand_mat := StandardMaterial3D.new()
		hand_mat.albedo_color = _PAL.OUTLINE
		hand_mat.roughness = 0.5
		mats.append(upper_wall_mat)
		mats.append(win_mat)
		mats.append(sign_mat)
		mats.append(clock_mat)
		mats.append(hand_mat)

		# 一二层之间的米白层间线脚板
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.24, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.12, cz), trim_mat))
		# 二层主体墙体方块
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 0.12, upper_h, bd - 0.12), Vector3(cx, upper_y, cz), upper_wall_mat))
		# 二层南立面 6 扇整齐教室窗户（带米白窗台）
		var win_xs: Array[float] = [-8.4, -5.2, -2.0, 2.0, 5.2, 8.4]
		for wx: float in win_xs:
			meshes.append(_add_roof_box(roof_root, Vector3(1.85, 1.15, 0.14), Vector3(cx + wx, upper_y + 0.05, world_bounds.end.y + 0.02), win_mat))
			meshes.append(_add_roof_box(roof_root, Vector3(2.05, 0.14, 0.22), Vector3(cx + wx, upper_y - 0.56, world_bounds.end.y + 0.05), trim_mat))
		# 二层东西立面各 3 扇整齐窗户
		for wz: float in [-4.0, 0.0, 4.0]:
			meshes.append(_add_roof_box(roof_root, Vector3(0.14, 1.15, 2.0), Vector3(world_bounds.position.x - 0.02, upper_y + 0.05, cz + wz), win_mat))
			meshes.append(_add_roof_box(roof_root, Vector3(0.14, 1.15, 2.0), Vector3(world_bounds.end.x + 0.02, upper_y + 0.05, cz + wz), win_mat))

		# 顶部檐口与红瓦平坡屋顶
		var top_base_y: float = base_y + wh + 0.16 + upper_h
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.26, bd + ov * 2.0), Vector3(cx, top_base_y + 0.13, cz), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw - 0.8, 0.44, bd - 0.8), Vector3(cx, top_base_y + 0.46, cz), main_mat))

		# 屋顶中央小钟楼（白色钟面 + 指针）
		var tower_y: float = top_base_y + 1.15
		meshes.append(_add_roof_box(roof_root, Vector3(3.4, 1.45, 2.6), Vector3(cx, tower_y, cz + bd * 0.22), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(3.8, 0.30, 3.0), Vector3(cx, tower_y + 0.82, cz + bd * 0.22), main_mat))
		var clock_z: float = cz + bd * 0.22 + 1.33
		meshes.append(_add_roof_box(roof_root, Vector3(1.15, 1.15, 0.12), Vector3(cx, tower_y + 0.05, clock_z), clock_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.08, 0.44, 0.08), Vector3(cx, tower_y + 0.22, clock_z + 0.07), hand_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.36, 0.08, 0.08), Vector3(cx + 0.14, tower_y + 0.05, clock_z + 0.07), hand_mat))

		# 南立面“教学楼”招牌
		var sign_z: float = world_bounds.end.y + ov - 0.02
		meshes.append(_add_roof_box(roof_root, Vector3(5.8, 1.02, 0.24), Vector3(cx, base_y + wh + 0.18, sign_z), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(5.4, 0.80, 0.28), Vector3(cx, base_y + wh + 0.18, sign_z + 0.04), sign_mat))
		var sch_lbl := Label3D.new()
		sch_lbl.text = "教 学 楼"
		sch_lbl.font = FX.get_ui_font()
		sch_lbl.font_size = 76
		sch_lbl.outline_size = 12
		sch_lbl.pixel_size = 0.011
		sch_lbl.position = Vector3(cx, base_y + wh + 0.18, sign_z + 0.20)
		sch_lbl.modulate = _PAL.UI_TEXT
		sch_lbl.outline_modulate = _PAL.OUTLINE
		sch_lbl.shaded = false
		roof_root.add_child(sch_lbl)
		labels.append(sch_lbl)
		roof_top_y = tower_y + 1.10
	else:
		# 车库平顶 + 四周女儿墙边框
		var ov: float = 0.32
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, 0.24, bd + ov * 2.0), Vector3(cx, base_y + wh + 0.12, cz), main_mat))
		var rim_h: float = 0.30
		var rim_y: float = base_y + wh + 0.24 + rim_h * 0.5
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, rim_h, 0.26), Vector3(cx, rim_y, world_bounds.position.y - ov + 0.13), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(bw + ov * 2.0, rim_h, 0.26), Vector3(cx, rim_y, world_bounds.end.y + ov - 0.13), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.26, rim_h, bd + ov * 2.0), Vector3(world_bounds.position.x - ov + 0.13, rim_y, cz), trim_mat))
		meshes.append(_add_roof_box(roof_root, Vector3(0.26, rim_h, bd + ov * 2.0), Vector3(world_bounds.end.x + ov - 0.13, rim_y, cz), trim_mat))
		roof_top_y = base_y + wh + 0.56

	_add_roof_details(roof_root, meshes, mats, roof_style, building_id, Vector3(cx, base_y + wh, cz), bw, bd)

	if StageRun.active and StageRun.skin() == "real": # 闯关的现实街区：雨篷、女儿墙顶花园、风帽
		var deco := MeshInstance3D.new()
		deco.mesh = StreetSkin.roof_mesh(roof_style, Vector2(bw, bd))
		var deco_mat: StandardMaterial3D = MeshKit.material()
		deco.material_override = deco_mat
		deco.position = Vector3(cx, base_y + wh, cz)
		roof_root.add_child(deco)
		mats.append(deco_mat)
		meshes.append(deco)

	# 用于遮挡射线检测（判定玩家是否被楼体/屋顶挡住）的紧凑包围盒
	var aabb_pos := Vector3(world_bounds.position.x - 0.4, base_y, world_bounds.position.y - 0.4)
	var aabb_size := Vector3(world_bounds.size.x + 0.8, roof_top_y - base_y, world_bounds.size.y + 0.8)

	return {
		"root": roof_root,
		"materials": mats,
		"meshes": meshes,
		"labels": labels,
		"aabb": AABB(aabb_pos, aabb_size),
	}


func _add_roof_details(root: Node3D, meshes: Array[MeshInstance3D], mats: Array[StandardMaterial3D], style: String, building_id: String, top: Vector3, bw: float, bd: float) -> void:
	# 平屋顶上的空调外机、排气管、太阳能板、水箱、天窗；随屋顶一起淡出和塌掉
	var y: float = 0.0
	match style:
		"flat_store", "flat_apartment":
			y = 0.28
		"flat_warehouse":
			y = 0.58
		"canopy_gas":
			y = 0.59
		"pitched", "flat_shack", "library_classic", "school_multistory":
			return
		_:
			y = 0.24
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(building_id)
	var mk := func(col: Color, rough: float, metal: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		mats.append(m)
		return m
	var light: StandardMaterial3D = mk.call(Color("#b9bcc0"), 0.55, 0.25)
	var dark: StandardMaterial3D = mk.call(Color("#33343a"), 0.7, 0.1)
	var box := func(sz: Vector3, x: float, yy: float, z: float, m: StandardMaterial3D) -> void:
		meshes.append(_add_roof_box(root, sz, top + Vector3(x, y + yy, z), m))
	var cyl := func(r: float, h: float, x: float, yy: float, z: float, m: StandardMaterial3D) -> void:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 14
		mi.mesh = c
		mi.material_override = m
		root.add_child(mi)
		mi.position = top + Vector3(x, y + yy, z)
		meshes.append(mi)
	if style == "canopy_gas":
		# 雨棚顶：一圈红边框 + 中间大油滴标志，远看就知道是加油站
		var red: StandardMaterial3D = mk.call(Color("#c8322e"), 0.6, 0.0)
		box.call(Vector3(bw * 0.86, 0.03, 0.35), 0.0, 0.0, -bd * 0.40, red)
		box.call(Vector3(bw * 0.86, 0.03, 0.35), 0.0, 0.0, bd * 0.40, red)
		cyl.call(minf(bw, bd) * 0.20, 0.03, 0.0, 0.01, 0.0, red)
		cyl.call(minf(bw, bd) * 0.155, 0.04, 0.0, 0.02, 0.0, light)
		box.call(Vector3(0.45, 0.05, minf(bw, bd) * 0.20), 0.0, 0.03, 0.0, red)
		return
	# 空调外机：机箱 + 风扇
	var spots: Array[Vector2] = [Vector2(0.30, -0.30), Vector2(0.30, 0.02), Vector2(-0.32, 0.30), Vector2(0.05, -0.34)]
	for i: int in range(mini(4, 2 + int(bw * bd / 120.0))):
		var p: Vector2 = spots[i] * Vector2(bw, bd) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3))
		box.call(Vector3(1.25, 0.62, 1.0), p.x, 0.31, p.y, light)
		cyl.call(0.38, 0.05, p.x, 0.64, p.y, dark)
		cyl.call(0.10, 0.09, p.x, 0.65, p.y, light)
	# 排气管一排 + 横管
	var px: float = -bw * 0.06
	var pz: float = bd * 0.28
	for i: int in range(3):
		cyl.call(0.13, 0.62, px + 0.55 * float(i), 0.31, pz, light)
		cyl.call(0.19, 0.08, px + 0.55 * float(i), 0.64, pz, dark)
	box.call(Vector3(bw * 0.34, 0.12, 0.12), bw * 0.12, 0.10, -bd * 0.16, light)
	if bw > 9.0 and bd > 8.0:
		# 太阳能板两排，或者天窗
		if rng.randf() < 0.6:
			var panel: StandardMaterial3D = mk.call(Color("#23406e"), 0.25, 0.4)
			for i: int in range(3):
				for k: int in range(2):
					box.call(Vector3(1.5, 0.07, 1.0), -bw * 0.02 + 1.65 * float(i) - 1.6, 0.18, bd * 0.02 + 1.15 * float(k), panel)
		else:
			var glass: StandardMaterial3D = mk.call(Color("#8fc7dc"), 0.2, 0.1)
			box.call(Vector3(2.9, 0.20, 1.9), 0.0, 0.10, bd * 0.06, light)
			box.call(Vector3(2.6, 0.24, 1.6), 0.0, 0.12, bd * 0.06, glass)


func _build_library_exterior(parent: Node3D, world_bounds: Rect2, base_y: float) -> void:
	# 图书馆门口石阶（2 级低矮石台阶，纯视觉不阻挡行走）+ 门口一对古典石柱
	var cx: float = world_bounds.position.x + world_bounds.size.x * 0.5
	var south_z: float = world_bounds.end.y
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = _PAL.LIBRARY_STEP_STONE
	step_mat.roughness = 0.84
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = _PAL.ROOF_LIBRARY_TRIM
	trim_mat.roughness = 0.78

	_add_roof_box(parent, Vector3(4.6, 0.14, 1.35), Vector3(cx, base_y + 0.07, south_z + 0.70), step_mat)
	_add_roof_box(parent, Vector3(5.2, 0.08, 1.95), Vector3(cx, base_y + 0.04, south_z + 1.00), step_mat)
	# 入口两侧古典矮柱装饰
	for side_s: float in [-1.0, 1.0]:
		var px: float = cx + side_s * 1.95
		_add_roof_box(parent, Vector3(0.42, 0.24, 0.42), Vector3(px, base_y + 0.20, south_z + 0.78), trim_mat)
		_add_roof_box(parent, Vector3(0.30, Tuning.WALL_HEIGHT - 0.15, 0.30), Vector3(px, base_y + (Tuning.WALL_HEIGHT - 0.15) * 0.5 + 0.12, south_z + 0.78), trim_mat)


func _build_school_exterior(parent: Node3D, world_bounds: Rect2, base_y: float) -> void:
	# 教学楼门口台阶 + 右前方校园旗杆（带飘扬红旗，纯视觉挂楼体根节点，随楼倒塌一起清理）
	var cx: float = world_bounds.position.x + world_bounds.size.x * 0.5
	var south_z: float = world_bounds.end.y
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = _PAL.LIBRARY_STEP_STONE
	step_mat.roughness = 0.85
	_add_roof_box(parent, Vector3(4.8, 0.12, 1.30), Vector3(cx, base_y + 0.06, south_z + 0.65), step_mat)
	_add_roof_box(parent, Vector3(5.4, 0.07, 1.85), Vector3(cx, base_y + 0.035, south_z + 0.92), step_mat)

	# 校园旗杆底座 + 银灰旗杆 + 红旗
	var pole_x: float = world_bounds.end.x - 2.4
	var pole_z: float = south_z + 1.65
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = _PAL.ROOF_SCHOOL_TRIM
	base_mat.roughness = 0.80
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = _PAL.METAL
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.35
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = _PAL.SCHOOL_FLAG_RED
	flag_mat.roughness = 0.65
	_add_roof_box(parent, Vector3(0.85, 0.32, 0.85), Vector3(pole_x, base_y + 0.16, pole_z), base_mat)
	_add_roof_box(parent, Vector3(0.10, 4.4, 0.10), Vector3(pole_x, base_y + 2.35, pole_z), pole_mat)
	_add_roof_box(parent, Vector3(1.50, 0.90, 0.08), Vector3(pole_x + 0.78, base_y + 4.05, pole_z), flag_mat)


func _add_roof_box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	inst.mesh = box
	inst.position = pos
	inst.material_override = mat
	parent.add_child(inst)
	return inst


func update_roof_fade(b_rec: Dictionary, target_alpha: float, real_dt: float) -> void:
	var cur_alpha: float = float(b_rec.get("roof_alpha", 1.0))
	if is_equal_approx(cur_alpha, target_alpha):
		return
	var step: float = real_dt / maxf(Tuning.ROOF_FADE_DURATION, 0.01)
	var next_alpha: float = move_toward(cur_alpha, target_alpha, step)
	b_rec["roof_alpha"] = next_alpha
	apply_roof_alpha(b_rec, next_alpha)


func apply_roof_alpha(b_rec: Dictionary, alpha: float) -> void:
	var roof_root: Node3D = b_rec.get("roof_root") as Node3D
	if not is_instance_valid(roof_root):
		return
	if alpha <= 0.005:
		roof_root.visible = false
		return
	roof_root.visible = true
	var opaque: bool = alpha >= 0.995
	var mats: Array = b_rec.get("roof_materials", [])
	for m_var: Variant in mats:
		if m_var is StandardMaterial3D:
			var mat: StandardMaterial3D = m_var as StandardMaterial3D
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if opaque else BaseMaterial3D.TRANSPARENCY_ALPHA
			var c: Color = mat.albedo_color
			mat.albedo_color = Color(c.r, c.g, c.b, 1.0 if opaque else alpha)
	var meshes: Array = b_rec.get("roof_meshes", [])
	var shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if opaque else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi_var: Variant in meshes:
		if is_instance_valid(mi_var) and mi_var is MeshInstance3D:
			(mi_var as MeshInstance3D).cast_shadow = shadow_mode
	var labels: Array = b_rec.get("roof_labels", [])
	for lbl_var: Variant in labels:
		if is_instance_valid(lbl_var) and lbl_var is Label3D:
			var l3d: Label3D = lbl_var as Label3D
			var mc: Color = l3d.modulate
			var oc: Color = l3d.outline_modulate
			l3d.modulate = Color(mc.r, mc.g, mc.b, 1.0 if opaque else alpha)
			l3d.outline_modulate = Color(oc.r, oc.g, oc.b, 1.0 if opaque else alpha)

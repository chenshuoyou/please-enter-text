extends Node3D

# 多房间房子主场景（数据驱动）：
# 按 levels/house_01.gd 数据搭建整栋房子、地板材质、动态剖面墙、导航网格、家具/保险柜/窗户/监控、出口区域与结算流程

const BreakableScript = preload("res://breakables/breakable.gd")
const CutawayWallsScript = preload("res://world/cutaway_walls.gd")
const WallPanelScript = preload("res://world/wall_panel.gd")
const ExitZoneScript = preload("res://world/exit_zone.gd")
const ResultScreenScript = preload("res://ui/result_screen.gd")
const AutoplayScript = preload("res://tools/autoplay.gd")
const PoliceDirectorScript = preload("res://police/police_director.gd")

signal wall_panel_broken(panel: WallPanelScript, hole_pos: Vector3, is_outer: bool)
signal outer_breach_exit_created(exit_pos: Vector3, zone: ExitZone)

@onready var player: Player = $Player
@onready var camera: Camera3D = $Camera3D
@onready var hud: CanvasLayer = $HUD

var _house_data: Dictionary = {}

var _marks_layer: Node3D = null
var _debris_layer: Node3D = null
var _vfx_layer: Node3D = null
var _breakables_layer: Node3D = null
var _popup_layer: Node3D = null
var _visuals_layer: Node3D = null
var _exits_layer: Node3D = null
var _police_layer: Node3D = null

var _nav_region: NavigationRegion3D = null
var _nav_colliders: StaticBody3D = null
var _nav_rebake_dirty: bool = false
var _nav_rebake_cooldown: float = 0.0
var nav_rebake_count: int = 0

var _cutaway_walls: CutawayWalls = null
var _result_screen: ResultScreen = null
var _police_director: PoliceDirector = null

var _plaster_wall_mat: StandardMaterial3D = null
var _plaster_lintel_mat: StandardMaterial3D = null
var _plaster_top_mat: StandardMaterial3D = null
var _brick_wall_mat: StandardMaterial3D = null
var _brick_lintel_mat: StandardMaterial3D = null
var _brick_top_mat: StandardMaterial3D = null

var _wall_panels: Array[WallPanelScript] = []
var _panel_cameras: Dictionary = {} # panel_instance_id -> Array[Breakable]
var _all_cameras: Array[Breakable] = []
var _broken_wall_holes: Array[Dictionary] = []
var _wall_breach_exits: Array[Dictionary] = []
var _breach_exit_seq: int = 0
var broken_wall_count: int = 0

var _window_records: Dictionary = {} # window_id -> {"blocker": StaticBody3D, "exit_pos": Vector3, "exit_label": String}
var _occupied_exits: Array[ExitZone] = []
var _front_exit_pos: Vector3 = Vector3(-8.0, 0.0, 12.0)

var _cam_focus: Vector3 = Vector3.ZERO
var _cam_lookahead: Vector3 = Vector3.ZERO
var _cam_offset: Vector3 = Vector3.ZERO
var _cam_pitch_rad: float = 0.0
var _cam_current_dist: float = 20.5
var _caught_sequence_active: bool = false
var _last_tick_usec: int = 0


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	_house_data = House01.get_data()

	FX.reset_state()
	RunState.start_new_run()
	Investigation.reset_for_run(_house_data["player_spawn"])

	_build_layers()
	_build_environment_and_lights()
	_build_house_geometry()
	_bake_navigation()
	_spawn_furniture_and_cameras()
	_place_player_at_spawn()
	_setup_police_director()
	_setup_camera()
	_setup_ui_and_signals()

	FX.register_scene_refs(camera, _marks_layer, _debris_layer, _vfx_layer, _popup_layer)
	if _cutaway_walls != null:
		_cutaway_walls.set_target(player)
		_cutaway_walls.snap_to_target()

	_check_autoplay_args()


func _exit_tree() -> void:
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)


func _build_layers() -> void:
	_visuals_layer = Node3D.new()
	_visuals_layer.name = "HouseVisuals"
	add_child(_visuals_layer)

	_marks_layer = Node3D.new()
	_marks_layer.name = "MarksLayer"
	add_child(_marks_layer)

	_debris_layer = Node3D.new()
	_debris_layer.name = "DebrisLayer"
	add_child(_debris_layer)

	_vfx_layer = Node3D.new()
	_vfx_layer.name = "VFXLayer"
	add_child(_vfx_layer)

	_breakables_layer = Node3D.new()
	_breakables_layer.name = "BreakablesLayer"
	add_child(_breakables_layer)

	_exits_layer = Node3D.new()
	_exits_layer.name = "ExitsLayer"
	add_child(_exits_layer)

	_police_layer = Node3D.new()
	_police_layer.name = "PoliceLayer"
	add_child(_police_layer)

	_popup_layer = Node3D.new()
	_popup_layer.name = "PopupLayer"
	add_child(_popup_layer)

	_cutaway_walls = CutawayWallsScript.new()
	_cutaway_walls.name = "CutawayWalls"
	add_child(_cutaway_walls)

	# 导航区域及其静态几何体容器（只放入地板、墙与未破窗阻挡体，绝不放家具）
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "NavigationRegion3D"
	add_child(_nav_region)
	_nav_region.bake_finished.connect(_on_nav_bake_finished)

	_nav_colliders = StaticBody3D.new()
	_nav_colliders.name = "HouseColliders"
	_nav_colliders.collision_layer = 1
	_nav_colliders.collision_mask = 0
	var room_phys := PhysicsMaterial.new()
	room_phys.friction = 0.55
	room_phys.bounce = 0.15
	_nav_colliders.physics_material_override = room_phys
	_nav_region.add_child(_nav_colliders)


func _build_environment_and_lights() -> void:
	EnvironmentBuilder.build_base_environment(self, Palette.VOID_BG, Tuning.HOUSE_SUN_SHADOW_DISTANCE)

	var rooms: Array = _house_data["rooms"]
	var shadow_lamps_used: int = 0
	for room: Dictionary in rooms:
		var rect: Rect2 = room["rect"]
		var center_x: float = rect.position.x + rect.size.x * 0.5
		var center_z: float = rect.position.y + rect.size.y * 0.5
		var want_shadow: bool = bool(room.get("light_shadow", false))
		var use_shadow: bool = want_shadow and shadow_lamps_used < Tuning.HOUSE_MAX_SHADOW_LAMPS
		if use_shadow:
			shadow_lamps_used += 1
		var lamp_range: float = maxf(Tuning.HOUSE_LAMP_RANGE, maxf(rect.size.x, rect.size.y) * 0.85)
		EnvironmentBuilder.add_room_lamp(
			self,
			"Lamp_%s" % String(room["id"]),
			Vector3(center_x, Tuning.CEILING_LIGHT_HEIGHT, center_z),
			use_shadow,
			Tuning.HOUSE_LAMP_ENERGY,
			lamp_range
		)


func _build_house_geometry() -> void:
	var bounds: Rect2 = _house_data["bounds"]
	var margin: float = float(_house_data.get("outdoor_margin", Tuning.HOUSE_OUTDOOR_MARGIN))
	var outer_w: float = bounds.size.x + margin * 2.0
	var outer_d: float = bounds.size.y + margin * 2.0
	var outer_cx: float = bounds.position.x + bounds.size.x * 0.5
	var outer_cz: float = bounds.position.y + bounds.size.y * 0.5

	# 1. 户外 4m 围边地面（略低于室内地板 0.006m，避免接缝闪烁）+ 整片地板碰撞体
	var outdoor_inst := MeshInstance3D.new()
	outdoor_inst.name = "OutdoorGround"
	var outdoor_plane := PlaneMesh.new()
	outdoor_plane.size = Vector2(outer_w, outer_d)
	outdoor_inst.mesh = outdoor_plane
	outdoor_inst.position = Vector3(outer_cx, -0.006, outer_cz)
	var outdoor_mat := StandardMaterial3D.new()
	outdoor_mat.albedo_texture = ProcTextures.get_outdoor_ground_texture()
	outdoor_mat.uv1_scale = Vector3(outer_w * 0.25, outer_d * 0.25, 1.0)
	outdoor_mat.roughness = 0.94
	outdoor_inst.material_override = outdoor_mat
	_visuals_layer.add_child(outdoor_inst)

	_add_collider(_nav_colliders, Vector3(outer_w, 1.0, outer_d), Vector3(outer_cx, -0.5, outer_cz))

	# 户外最外圈空气墙（防玩家或碎块掉出户外地面）
	var boundary_h: float = 3.0
	var boundary_t: float = 0.5
	_add_collider(_nav_colliders, Vector3(outer_w + boundary_t * 2.0, boundary_h, boundary_t), Vector3(outer_cx, boundary_h * 0.5, outer_cz - outer_d * 0.5 - boundary_t * 0.5))
	_add_collider(_nav_colliders, Vector3(outer_w + boundary_t * 2.0, boundary_h, boundary_t), Vector3(outer_cx, boundary_h * 0.5, outer_cz + outer_d * 0.5 + boundary_t * 0.5))
	_add_collider(_nav_colliders, Vector3(boundary_t, boundary_h, outer_d), Vector3(outer_cx - outer_w * 0.5 - boundary_t * 0.5, boundary_h * 0.5, outer_cz))
	_add_collider(_nav_colliders, Vector3(boundary_t, boundary_h, outer_d), Vector3(outer_cx + outer_w * 0.5 + boundary_t * 0.5, boundary_h * 0.5, outer_cz))

	# 2. 按房间铺设差异化地板（木地板 / 瓷砖 / 地毯色木地板）
	var rooms: Array = _house_data["rooms"]
	for room: Dictionary in rooms:
		_build_room_floor(room)

	# 3. 装饰地毯
	var rugs: Array = _house_data.get("rugs", [])
	for rug_info: Dictionary in rugs:
		var rug_inst := MeshInstance3D.new()
		rug_inst.name = "RoomRug"
		var rug_mesh := PlaneMesh.new()
		rug_mesh.size = rug_info["size"]
		rug_inst.mesh = rug_mesh
		var c: Vector3 = rug_info["center"]
		rug_inst.position = Vector3(c.x, 0.008, c.z)
		rug_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rug_mat := StandardMaterial3D.new()
		rug_mat.albedo_texture = ProcTextures.get_rug_texture()
		rug_mat.roughness = 0.96
		rug_inst.material_override = rug_mat
		_visuals_layer.add_child(rug_inst)

	# 4. 可破坏墙板（内墙石膏板 / 外墙红砖墙）、门洞与横梁、可砸碎窗户与固定出口区域
	_plaster_wall_mat = StandardMaterial3D.new()
	_plaster_wall_mat.albedo_color = Color.WHITE
	_plaster_wall_mat.albedo_texture = ProcTextures.get_plaster_wall_texture()
	_plaster_wall_mat.roughness = 0.88

	_plaster_lintel_mat = _plaster_wall_mat.duplicate() as StandardMaterial3D
	_plaster_lintel_mat.uv1_scale = Vector3(1.0, 0.24, 1.0)

	_plaster_top_mat = StandardMaterial3D.new()
	_plaster_top_mat.albedo_color = Palette.WALL_PLASTER_TOP
	_plaster_top_mat.roughness = 0.80

	_brick_wall_mat = StandardMaterial3D.new()
	_brick_wall_mat.albedo_color = Color.WHITE
	_brick_wall_mat.albedo_texture = ProcTextures.get_brick_wall_texture()
	_brick_wall_mat.roughness = 0.90

	_brick_lintel_mat = _brick_wall_mat.duplicate() as StandardMaterial3D
	_brick_lintel_mat.uv1_scale = Vector3(1.0, 0.24, 1.0)

	_brick_top_mat = StandardMaterial3D.new()
	_brick_top_mat.albedo_color = Palette.WALL_BRICK_TOP
	_brick_top_mat.roughness = 0.82

	var walls: Array = _house_data["walls"]
	for wall_def: Dictionary in walls:
		_build_wall_from_data(wall_def)


func _build_room_floor(room: Dictionary) -> void:
	var rect: Rect2 = room["rect"]
	var floor_type: String = String(room.get("floor_type", "wood"))
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "Floor_%s" % String(room["id"])
	var plane := PlaneMesh.new()
	plane.size = rect.size
	floor_inst.mesh = plane
	floor_inst.position = Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y + rect.size.y * 0.5)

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
		_:
			mat.albedo_texture = ProcTextures.get_floor_texture()
			mat.uv1_scale = Vector3(rect.size.x * 0.32, rect.size.y * 0.32, 1.0)
			mat.roughness = 0.72

	floor_inst.material_override = mat
	_visuals_layer.add_child(floor_inst)


func _build_wall_from_data(wall_def: Dictionary) -> void:
	var wt: float = Tuning.WALL_THICKNESS
	var wh: float = Tuning.WALL_HEIGHT
	var top_t: float = Tuning.WALL_TOP_THICKNESS
	var wall_id: String = String(wall_def.get("id", ""))
	var is_outer: bool = bool(wall_def.get("is_outer", wall_id.begins_with("outer_")))
	var is_horiz: bool = String(wall_def["orientation"]) == "horizontal"
	var orient_int: int = CutawayWalls.Orientation.HORIZONTAL if is_horiz else CutawayWalls.Orientation.VERTICAL
	var axis_pos: float = float(wall_def["pos"])
	var raw_from: float = float(wall_def["from"])
	var raw_to: float = float(wall_def["to"])
	var always_low: bool = bool(wall_def.get("always_low", false))

	var outward_dir: Vector3 = wall_def.get("outward_dir", Vector3.ZERO)
	if is_outer and outward_dir.length_squared() < 0.01:
		if is_horiz:
			outward_dir = Vector3(0.0, 0.0, -1.0 if axis_pos < 0.0 else 1.0)
		else:
			outward_dir = Vector3(-1.0 if axis_pos < 0.0 else 1.0, 0.0, 0.0)

	var span_start: float = raw_from
	var span_end: float = raw_to
	if bool(wall_def.get("extend_ends", false)):
		span_start -= wt * 0.5
		span_end += wt * 0.5
	elif bool(wall_def.get("inset_ends", false)):
		span_start += wt * 0.5
		span_end -= wt * 0.5

	# 按中心位置对门窗开口排序，再切出实心墙板段
	var openings_raw: Array = wall_def.get("openings", [])
	var openings: Array[Dictionary] = []
	for op: Variant in openings_raw:
		if op is Dictionary:
			openings.append(op as Dictionary)
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["center"]) < float(b["center"]))

	var cursor: float = span_start
	for op: Dictionary in openings:
		var op_center: float = float(op["center"])
		var op_w: float = float(op["width"])
		var op_start: float = op_center - op_w * 0.5
		var op_end: float = op_center + op_w * 0.5

		if op_start > cursor + 0.02:
			_emit_wall_panels(wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, cursor, op_start, 0.0, wh, wt, top_t, always_low, false)

		_build_opening(op, wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, wh, wt, top_t, always_low)
		cursor = maxf(cursor, op_end)

	if span_end > cursor + 0.02:
		_emit_wall_panels(wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, cursor, span_end, 0.0, wh, wt, top_t, always_low, false)


func _emit_wall_panels(
	wall_id: String,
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
	is_lintel: bool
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
		_create_wall_panel(wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, a, b, base_y, wh, wt, top_t, always_low, is_lintel)


func _create_wall_panel(
	wall_id: String,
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
	is_lintel: bool
) -> WallPanelScript:
	var mid: float = (a + b) * 0.5
	var base_xz: Vector3 = Vector3(mid, 0.0, axis_pos) if is_horiz else Vector3(axis_pos, 0.0, mid)
	var mat_type: int = BreakableMaterials.Type.WALL_BRICK if is_outer else BreakableMaterials.Type.WALL_PLASTER
	var body_mat: StandardMaterial3D
	if is_outer:
		body_mat = _brick_lintel_mat if is_lintel else _brick_wall_mat
	else:
		body_mat = _plaster_lintel_mat if is_lintel else _plaster_wall_mat
	var cap_mat: StandardMaterial3D = _brick_top_mat if is_outer else _plaster_top_mat

	var panel: WallPanelScript = WallPanelScript.new()
	panel.name = "WallPanel_%s_%d" % [wall_id, _wall_panels.size()]
	panel.position = base_xz
	panel.setup_panel({
		"wall_id": wall_id,
		"mat_type": mat_type,
		"is_outer": is_outer,
		"is_horiz": is_horiz,
		"is_lintel": is_lintel,
		"axis_pos": axis_pos,
		"span_a": a,
		"span_b": b,
		"outward_dir": outward_dir,
		"base_y": base_y,
		"full_height": wh,
		"top_thickness": top_t,
		"thickness": wt,
	}, body_mat, cap_mat)
	panel.broken.connect(_on_wall_panel_broken)

	# 落地墙板直接挂入 NavigationRegion3D，自动参与静态导航网格烘焙；碎掉时移除即可开通路径
	if is_lintel:
		_visuals_layer.add_child(panel)
		var lintel_nodes: Array[Node3D] = [panel.get_lintel_visual()]
		panel.cutaway_seg_id = _cutaway_walls.register_segment(orient_int, base_xz, null, null, wh, top_t, always_low, lintel_nodes)
	else:
		_nav_region.add_child(panel)
		panel.cutaway_seg_id = _cutaway_walls.register_segment(orient_int, base_xz, panel.get_body_mesh(), panel.get_cap_mesh(), wh, top_t, always_low)

	_wall_panels.append(panel)
	return panel


func _build_opening(
	op: Dictionary,
	wall_id: String,
	is_outer: bool,
	outward_dir: Vector3,
	is_horiz: bool,
	orient_int: int,
	axis_pos: float,
	wh: float,
	wt: float,
	top_t: float,
	always_low: bool
) -> void:
	var op_id: String = String(op.get("id", ""))
	var kind: String = String(op.get("kind", "door"))
	var op_center: float = float(op["center"])
	var op_w: float = float(op["width"])
	var op_start: float = op_center - op_w * 0.5
	var op_end: float = op_center + op_w * 0.5
	var base_xz: Vector3 = Vector3(op_center, 0.0, axis_pos) if is_horiz else Vector3(axis_pos, 0.0, op_center)

	if kind == "door":
		# 门洞上方横梁同样作为可砸墙板生成（不阻挡下方门洞通行）
		if wh - Tuning.DOOR_HEIGHT > 0.12:
			_emit_wall_panels(wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, op_start, op_end, Tuning.DOOR_HEIGHT, wh, wt, top_t, always_low, true)
		if bool(op.get("has_exit", false)):
			var exit_pos: Vector3 = op["exit_pos"]
			var exit_label: String = String(op.get("exit_label", "出口"))
			_spawn_exit_zone(op_id, exit_label, exit_pos)
			if op_id == "front_door":
				_front_exit_pos = exit_pos
		return

	if kind == "window":
		var win_h: float = Tuning.WINDOW_HEIGHT

		# 窗洞上方的过梁与帽檐改用可砸横梁墙板（注册进剖面墙，降矮时一并隐藏）
		if wh - win_h > 0.12:
			_emit_wall_panels(wall_id, is_outer, outward_dir, is_horiz, orient_int, axis_pos, op_start, op_end, win_h, wh, wt, top_t, always_low, true)

		# 可破坏玻璃窗 Breakable（2 下就碎，碎前挡住窗洞，保持原逻辑不变）
		var win_b: Breakable = BreakableScript.new()
		win_b.name = "Window_%s" % op_id
		win_b.custom_id = op_id
		win_b.position = base_xz + Vector3(0.0, win_h * 0.5, 0.0)
		win_b.rotation.y = 0.0 if is_horiz else PI * 0.5
		win_b.init_material(BreakableMaterials.Type.WINDOW, Vector3(op_w, win_h, 0.16))
		win_b.window_broken.connect(_on_window_broken)
		_breakables_layer.add_child(win_b)

		# 导航网格用的窗洞静态阻挡体（碎掉之前禁止寻路从完好窗户穿行；碎掉后立刻移除并重烘焙）
		var blocker := StaticBody3D.new()
		blocker.name = "WindowNavBlocker_%s" % op_id
		blocker.collision_layer = 1
		blocker.collision_mask = 0
		var b_col := CollisionShape3D.new()
		var b_shape := BoxShape3D.new()
		b_shape.size = Vector3(op_w, wh, 0.18) if is_horiz else Vector3(0.18, wh, op_w)
		b_col.shape = b_shape
		b_col.position = base_xz + Vector3(0.0, wh * 0.5, 0.0)
		blocker.add_child(b_col)
		_nav_region.add_child(blocker)

		_window_records[op_id] = {
			"blocker": blocker,
			"exit_pos": op["exit_pos"],
			"exit_label": String(op.get("exit_label", "窗外出口")),
		}


func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = Tuning.NAV_AGENT_RADIUS
	nav_mesh.agent_height = Tuning.PLAYER_HEIGHT
	nav_mesh.agent_max_climb = 0.3 # 取 cell_height 的整数倍，避免精度警告
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = Tuning.NAV_CELL_SIZE
	nav_mesh.cell_height = Tuning.NAV_CELL_HEIGHT
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.geometry_collision_mask = 1
	_nav_region.navigation_mesh = nav_mesh
	# 开局同步烘焙，保证导航网格立即可用
	_nav_region.bake_navigation_mesh(false)


func _request_nav_rebake() -> void:
	if not is_instance_valid(_nav_region):
		return
	if _nav_rebake_cooldown <= 0.0 and not _nav_region.is_baking():
		_trigger_nav_rebake_now()
	else:
		_nav_rebake_dirty = true


func _trigger_nav_rebake_now() -> void:
	if not is_instance_valid(_nav_region) or _nav_region.is_baking():
		_nav_rebake_dirty = true
		return
	_nav_rebake_dirty = false
	_nav_rebake_cooldown = Tuning.NAV_REBAKE_THROTTLE
	nav_rebake_count += 1
	_nav_region.bake_navigation_mesh(true)


func _on_nav_bake_finished() -> void:
	if _nav_rebake_dirty and _nav_rebake_cooldown <= 0.0:
		_trigger_nav_rebake_now()


func _on_wall_panel_broken(panel: WallPanelScript, hit_dir: Vector3, _from_dash: bool) -> void:
	if not is_instance_valid(panel):
		return
	var hole_pos: Vector3 = panel.global_position
	var pid: int = panel.get_instance_id()

	if _cutaway_walls != null:
		_cutaway_walls.unregister_segment(panel.cutaway_seg_id)

	var p_idx: int = _wall_panels.find(panel)
	if p_idx >= 0:
		_wall_panels.remove_at(p_idx)

	# 挂在这块墙板上的监控摄像头随之掉落并损坏
	if _panel_cameras.has(pid):
		var cams: Array = _panel_cameras[pid]
		_panel_cameras.erase(pid)
		for cam_var: Variant in cams:
			if is_instance_valid(cam_var) and cam_var is Breakable:
				var cam_b: Breakable = cam_var as Breakable
				if not cam_b.is_broken():
					cam_b.detach_from_wall_and_break(hit_dir)

	broken_wall_count += 1

	# 立即从 NavigationRegion3D 移除，确保下一次节流导航重烘焙不会把已碎墙板算进去
	if panel.get_parent() != null:
		panel.get_parent().remove_child(panel)

	if not panel.is_lintel:
		_broken_wall_holes.append({
			"pos": hole_pos,
			"wall_id": panel.wall_id,
			"is_horiz": panel.is_horiz,
			"axis_pos": panel.axis_pos,
			"span_a": panel.span_a,
			"span_b": panel.span_b,
			"is_outer": panel.is_outer,
		})
		_request_nav_rebake()
		if panel.is_outer:
			_handle_outer_wall_breach_exit(panel)

	# 刷新其余完好摄像头的视野锥，使光线能够穿过新墙洞
	for cam_b: Breakable in _all_cameras:
		if is_instance_valid(cam_b) and not cam_b.is_broken():
			cam_b.call_deferred("refresh_camera_vision_cone")

	wall_panel_broken.emit(panel, hole_pos, panel.is_outer)


func _handle_outer_wall_breach_exit(panel: WallPanelScript) -> void:
	var gap: float = Tuning.WALL_BREACH_MERGE_GAP
	var matched_indices: Array[int] = []
	for i: int in range(_wall_breach_exits.size()):
		var rec: Dictionary = _wall_breach_exits[i]
		if String(rec["wall_id"]) != panel.wall_id:
			continue
		var ra: float = float(rec["span_a"])
		var rb: float = float(rec["span_b"])
		if ra <= panel.span_b + gap and panel.span_a <= rb + gap:
			matched_indices.append(i)

	if matched_indices.is_empty():
		_breach_exit_seq += 1
		var mid: float = (panel.span_a + panel.span_b) * 0.5
		var wall_pt: Vector3 = Vector3(mid, 0.0, panel.axis_pos) if panel.is_horiz else Vector3(panel.axis_pos, 0.0, mid)
		var exit_pos: Vector3 = wall_pt + panel.outward_dir * Tuning.WALL_OUTER_EXIT_OFFSET
		var zone: ExitZone = _spawn_exit_zone("wall_breach_%d" % _breach_exit_seq, "破墙出口", exit_pos)
		_wall_breach_exits.append({
			"wall_id": panel.wall_id,
			"is_horiz": panel.is_horiz,
			"axis_pos": panel.axis_pos,
			"outward_dir": panel.outward_dir,
			"span_a": panel.span_a,
			"span_b": panel.span_b,
			"zone": zone,
		})
		outer_breach_exit_created.emit(exit_pos, zone)
		return

	# 同一段外墙相邻的洞合并成一个出口区域
	var merged_a: float = panel.span_a
	var merged_b: float = panel.span_b
	for idx: int in matched_indices:
		var rec: Dictionary = _wall_breach_exits[idx]
		merged_a = minf(merged_a, float(rec["span_a"]))
		merged_b = maxf(merged_b, float(rec["span_b"]))

	var keep_idx: int = matched_indices[0]
	var keep_rec: Dictionary = _wall_breach_exits[keep_idx]
	keep_rec["span_a"] = merged_a
	keep_rec["span_b"] = merged_b

	# 移除多余的相邻旧出口（倒序删除避免下标错乱）
	for m: int in range(matched_indices.size() - 1, 0, -1):
		var drop_idx: int = matched_indices[m]
		var drop_zone: ExitZone = _wall_breach_exits[drop_idx]["zone"] as ExitZone
		if is_instance_valid(drop_zone):
			var occ_i: int = _occupied_exits.find(drop_zone)
			if occ_i >= 0:
				_occupied_exits.remove_at(occ_i)
			drop_zone.queue_free()
		_wall_breach_exits.remove_at(drop_idx)

	var keep_zone: ExitZone = keep_rec["zone"] as ExitZone
	var merged_mid: float = (merged_a + merged_b) * 0.5
	var merged_len: float = merged_b - merged_a
	var merged_wall_pt: Vector3 = Vector3(merged_mid, 0.0, panel.axis_pos) if panel.is_horiz else Vector3(panel.axis_pos, 0.0, merged_mid)
	var merged_exit_pos: Vector3 = merged_wall_pt + panel.outward_dir * Tuning.WALL_OUTER_EXIT_OFFSET
	if is_instance_valid(keep_zone):
		keep_zone.position = merged_exit_pos
		var base_sz: Vector2 = Tuning.EXIT_ZONE_SIZE
		var new_sz: Vector2 = Vector2(maxf(base_sz.x, merged_len + 0.8), base_sz.y) if panel.is_horiz else Vector2(base_sz.x, maxf(base_sz.y, merged_len + 0.8))
		keep_zone.resize_zone(new_sz)
	_sync_exit_prompt()


func _on_window_broken(_world_pos: Vector3, window_id: String) -> void:
	if not _window_records.has(window_id):
		return
	var rec: Dictionary = _window_records[window_id]
	_window_records.erase(window_id)

	var blocker: StaticBody3D = rec["blocker"] as StaticBody3D
	if is_instance_valid(blocker):
		if blocker.get_parent() != null:
			blocker.get_parent().remove_child(blocker)
		blocker.queue_free()

	var exit_pos: Vector3 = rec["exit_pos"]
	var exit_label: String = String(rec["exit_label"])
	_spawn_exit_zone("exit_%s" % window_id, exit_label, exit_pos)
	_request_nav_rebake()


func _spawn_exit_zone(exit_id: String, exit_label: String, world_pos: Vector3) -> ExitZone:
	var zone: ExitZone = ExitZoneScript.new()
	zone.name = "ExitZone_%s" % exit_id
	zone.position = world_pos
	zone.setup(exit_id, exit_label)
	zone.player_entered_exit.connect(_on_player_entered_exit)
	zone.player_exited_exit.connect(_on_player_exited_exit)
	_exits_layer.add_child(zone)
	return zone


func _spawn_furniture_and_cameras() -> void:
	var furniture_list: Array = _house_data["furniture"]
	for item: Dictionary in furniture_list:
		var mat_type: int = int(item["type"])
		var spec: Dictionary = BreakableMaterials.get_spec(mat_type)
		var size_override: Vector3 = item.get("size", Vector3.ZERO)
		var actual_size: Vector3 = size_override if size_override != Vector3.ZERO else (spec["size"] as Vector3)
		var pos_2d: Vector2 = item["pos"]

		var b: Breakable = BreakableScript.new()
		if item.has("id"):
			b.custom_id = String(item["id"])
			b.name = "Item_%s" % b.custom_id
		b.position = Vector3(pos_2d.x, actual_size.y * 0.5, pos_2d.y)
		b.rotation.y = float(item.get("rot_y", 0.0))
		b.init_material(mat_type, size_override)
		_breakables_layer.add_child(b)

	_all_cameras.clear()
	_panel_cameras.clear()
	var cameras_list: Array = _house_data.get("cameras", [])
	for cam_info: Dictionary in cameras_list:
		var cam_b: Breakable = BreakableScript.new()
		cam_b.custom_id = String(cam_info.get("id", ""))
		cam_b.name = "Camera_%s" % cam_b.custom_id
		cam_b.position = cam_info["pos"]
		cam_b.rotation.y = float(cam_info.get("rot_y", 0.0))
		cam_b.init_material(BreakableMaterials.Type.CAMERA)
		_breakables_layer.add_child(cam_b)
		_all_cameras.append(cam_b)
		_bind_camera_to_nearest_wall_panel(cam_b)


func _bind_camera_to_nearest_wall_panel(cam_b: Breakable) -> void:
	var best_panel: WallPanelScript = null
	var best_dist: float = 1.25
	var cp: Vector3 = cam_b.position
	for panel: WallPanelScript in _wall_panels:
		if not is_instance_valid(panel) or panel.is_lintel:
			continue
		var closest: Vector3 = panel.get_closest_point_to(cp)
		var d: float = Vector2(closest.x - cp.x, closest.z - cp.z).length()
		if d < best_dist:
			best_dist = d
			best_panel = panel
	if best_panel != null:
		var pid: int = best_panel.get_instance_id()
		if not _panel_cameras.has(pid):
			_panel_cameras[pid] = []
		(_panel_cameras[pid] as Array).append(cam_b)


func _place_player_at_spawn() -> void:
	if is_instance_valid(player):
		player.global_position = _house_data["player_spawn"]
		player.input_locked = false


func _setup_police_director() -> void:
	_police_director = PoliceDirectorScript.new()
	_police_director.name = "PoliceDirector"
	_police_director.setup(_police_layer, player, _house_data)
	add_child(_police_director)


func get_police_director() -> PoliceDirector:
	return _police_director


func _setup_camera() -> void:
	_cam_pitch_rad = deg_to_rad(Tuning.CAMERA_PITCH_DEG)
	_cam_current_dist = Tuning.CAMERA_DISTANCE
	_cam_offset = Vector3(
		0.0,
		sin(_cam_pitch_rad) * _cam_current_dist,
		cos(_cam_pitch_rad) * _cam_current_dist
	)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = Tuning.CAMERA_FOV
	camera.near = 0.2
	camera.far = 110.0
	camera.rotation = Vector3(-_cam_pitch_rad, 0.0, 0.0)
	_cam_focus = _clamped_focus(player.global_position)
	camera.position = _cam_focus + _cam_offset
	camera.make_current()


func _clamped_focus(target_pos: Vector3) -> Vector3:
	return Vector3(
		clampf(target_pos.x, -Tuning.HOUSE_CAMERA_CLAMP_X, Tuning.HOUSE_CAMERA_CLAMP_X),
		Tuning.CAMERA_FOCUS_HEIGHT,
		clampf(target_pos.z, -Tuning.HOUSE_CAMERA_CLAMP_Z, Tuning.HOUSE_CAMERA_CLAMP_Z)
	)


func _setup_ui_and_signals() -> void:
	if is_instance_valid(hud) and hud.has_method("set_tracking_refs"):
		hud.call("set_tracking_refs", player, camera)
		hud.call("set_exit_prompt_active", false)
	if is_instance_valid(hud) and hud.has_method("set_police_director"):
		hud.call("set_police_director", _police_director)

	_result_screen = ResultScreenScript.new()
	_result_screen.name = "ResultScreen"
	add_child(_result_screen)

	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)
	if is_instance_valid(player) and not player.player_caught.is_connected(_on_player_caught):
		player.player_caught.connect(_on_player_caught)


func _on_player_caught() -> void:
	if _caught_sequence_active or RunState.run_ended:
		return
	_caught_sequence_active = true
	Investigation.set_paused(true)

	SFX.play("caught_thud")
	FX.set_time_scale_override(true, Tuning.CAUGHT_SLOWMO_SCALE)
	FX.add_trauma(0.72)

	if is_instance_valid(player):
		var p_pos: Vector3 = player.global_position
		FX.spawn_fluff(p_pos + Vector3(0.0, 0.5, 0.0), Vector3.UP, 24, Vector3(0.5, 0.3, 0.5))
		FX.spawn_sparks(p_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 18, Palette.COIN)
		if is_instance_valid(_police_director):
			_police_director.trigger_caught_pile_on(p_pos)

	if is_instance_valid(hud) and hud.has_method("show_caught_banner"):
		hud.call("show_caught_banner")

	_finish_caught_after_delay()


func _finish_caught_after_delay() -> void:
	await get_tree().create_timer(Tuning.CAUGHT_RESULT_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	FX.set_time_scale_override(false, 1.0)
	if is_instance_valid(hud) and hud.has_method("hide_caught_banner"):
		hud.call("hide_caught_banner")
	if not RunState.run_ended:
		RunState.end_run(false)


func _on_player_entered_exit(zone: ExitZone) -> void:
	if not _occupied_exits.has(zone):
		_occupied_exits.append(zone)
	_sync_exit_prompt()


func _on_player_exited_exit(zone: ExitZone) -> void:
	var idx: int = _occupied_exits.find(zone)
	if idx >= 0:
		_occupied_exits.remove_at(idx)
	_sync_exit_prompt()


func _sync_exit_prompt() -> void:
	var active: bool = (not _occupied_exits.is_empty()) and RunState.run_active and not RunState.run_ended
	if is_instance_valid(hud) and hud.has_method("set_exit_prompt_active"):
		hud.call("set_exit_prompt_active", active)


func is_player_in_exit() -> bool:
	return not _occupied_exits.is_empty()


func get_front_exit_position() -> Vector3:
	return _front_exit_pos


func get_north_zone_z() -> float:
	return float(_house_data.get("north_zone_z", -2.0))


func get_broken_wall_holes() -> Array[Dictionary]:
	return _broken_wall_holes


func get_wall_breach_exit_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for rec: Dictionary in _wall_breach_exits:
		var zone: ExitZone = rec["zone"] as ExitZone
		if is_instance_valid(zone):
			out.append(zone.global_position)
	return out


func get_broken_wall_count() -> int:
	return broken_wall_count


func get_nav_rebake_count() -> int:
	return nav_rebake_count


func get_wall_panels() -> Array[WallPanelScript]:
	return _wall_panels


func try_extract() -> bool:
	if _caught_sequence_active or not RunState.run_active or RunState.run_ended:
		return false
	if _occupied_exits.is_empty():
		return false
	RunState.end_run(true)
	return true


func _on_run_finished(summary: Dictionary) -> void:
	if is_instance_valid(player):
		player.input_locked = true
		player.external_move_dir = Vector3.ZERO
		player.external_attack = false
		player.external_dash = false
	_sync_exit_prompt()
	if is_instance_valid(_result_screen):
		_result_screen.show_summary(summary)


func _check_autoplay_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	var enable_autoplay: bool = false
	var autoplay_mode: String = "m22"
	var shot_dir: String = ""
	for arg: String in args:
		if arg == "--autoplay":
			enable_autoplay = true
			autoplay_mode = "m22"
		elif arg.begins_with("--autoplay="):
			enable_autoplay = true
			autoplay_mode = arg.substr("--autoplay=".length()).strip_edges().to_lower()
		elif arg.begins_with("--shot="):
			shot_dir = arg.substr("--shot=".length()).strip_edges()
	if enable_autoplay:
		var auto_node: Node = AutoplayScript.new()
		auto_node.name = "Autoplay"
		add_child(auto_node)
		auto_node.call("setup", player, shot_dir, self, autoplay_mode)


func _add_box_mesh(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	inst.mesh = box
	inst.position = pos
	inst.material_override = mat
	parent.add_child(inst)
	return inst


func _add_collider(parent: StaticBody3D, box_size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = pos
	parent.add_child(col)


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	# 导航重烘焙节流计时（0.5 秒内多次碎墙合并为一次重烘焙）
	if _nav_rebake_cooldown > 0.0:
		_nav_rebake_cooldown = maxf(0.0, _nav_rebake_cooldown - real_dt)
	if _nav_rebake_dirty and _nav_rebake_cooldown <= 0.0 and is_instance_valid(_nav_region) and not _nav_region.is_baking():
		_trigger_nav_rebake_now()

	if is_instance_valid(player) and is_instance_valid(camera):
		var target_dist: float = Tuning.CAUGHT_CAMERA_DISTANCE if _caught_sequence_active else Tuning.CAMERA_DISTANCE
		var dist_t: float = 1.0 - exp(-5.5 * real_dt)
		_cam_current_dist = lerpf(_cam_current_dist, target_dist, dist_t)
		_cam_offset = Vector3(
			0.0,
			sin(_cam_pitch_rad) * _cam_current_dist,
			cos(_cam_pitch_rad) * _cam_current_dist
		)

		var target_focus: Vector3
		if _caught_sequence_active:
			_cam_lookahead = _cam_lookahead.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * real_dt))
			target_focus = Vector3(player.global_position.x, Tuning.CAMERA_FOCUS_HEIGHT, player.global_position.z)
		else:
			# 镜头前探：焦点在玩家与鼠标指向点之间平滑偏移，最多偏 2.5m
			var aim_p: Vector3 = player.get_aim_world_pos()
			var to_aim := Vector3(aim_p.x - player.global_position.x, 0.0, aim_p.z - player.global_position.z)
			var desired_la: Vector3 = to_aim * Tuning.CAMERA_LOOKAHEAD_RATIO
			var max_la: float = Tuning.CAMERA_LOOKAHEAD_MAX
			if desired_la.length() > max_la:
				desired_la = desired_la.normalized() * max_la
			_cam_lookahead = _cam_lookahead.lerp(desired_la, 1.0 - exp(-Tuning.CAMERA_LOOKAHEAD_SMOOTH * real_dt))
			target_focus = _clamped_focus(player.global_position + _cam_lookahead)

		var t: float = 1.0 - exp(-Tuning.CAMERA_SMOOTH_SPEED * real_dt)
		_cam_focus = _cam_focus.lerp(target_focus, t)
		camera.position = _cam_focus + _cam_offset


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.physical_keycode == KEY_E:
				if try_extract():
					get_viewport().set_input_as_handled()
			elif key_event.physical_keycode == KEY_R:
				FX.reset_state()
				get_tree().reload_current_scene()
			elif key_event.physical_keycode == KEY_ESCAPE:
				get_tree().quit()

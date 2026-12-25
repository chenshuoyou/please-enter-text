extends Node3D

# 3D 主房间场景：
# 18m×11m 木地板 + 中央地毯 + 剖面墙（含后墙发光窗与挂画）+ 光影/后期 + 7 件家具 + 平滑限位 3D 镜头 + R 重置/Esc 退出

const BreakableScript = preload("res://breakables/breakable.gd")
const AutoplayScript = preload("res://tools/autoplay.gd")

@onready var player: Player = $Player
@onready var camera: Camera3D = $Camera3D

var _marks_layer: Node3D = null
var _debris_layer: Node3D = null
var _vfx_layer: Node3D = null
var _breakables_layer: Node3D = null
var _popup_layer: Node3D = null

var _cam_focus: Vector3 = Vector3.ZERO
var _cam_offset: Vector3 = Vector3.ZERO
var _last_tick_usec: int = 0


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	FX.reset_state()

	_build_layers()
	_build_environment_and_lights()
	_build_room_geometry()
	_setup_camera()
	_spawn_furniture()
	FX.register_scene_refs(camera, _marks_layer, _debris_layer, _vfx_layer, _popup_layer)
	_check_autoplay_args()


func _build_layers() -> void:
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

	_popup_layer = Node3D.new()
	_popup_layer.name = "PopupLayer"
	add_child(_popup_layer)


func _build_environment_and_lights() -> void:
	EnvironmentBuilder.build_base_environment(self, Palette.AMBIENT.darkened(0.68), 38.0)
	EnvironmentBuilder.add_room_lamp(
		self,
		"CeilingLight",
		Vector3(0.0, Tuning.CEILING_LIGHT_HEIGHT, 0.0),
		true
	)


func _build_room_geometry() -> void:
	var rw: float = Tuning.ROOM_WIDTH
	var rd: float = Tuning.ROOM_DEPTH
	var wh: float = Tuning.WALL_HEIGHT
	var fwh: float = Tuning.FRONT_WALL_HEIGHT
	var wt: float = Tuning.WALL_THICKNESS
	var top_t: float = Tuning.WALL_TOP_THICKNESS
	var hw: float = rw * 0.5
	var hd: float = rd * 0.5

	var room_body := StaticBody3D.new()
	room_body.name = "RoomStructure"
	room_body.collision_layer = 1
	room_body.collision_mask = 0
	var room_phys := PhysicsMaterial.new()
	room_phys.friction = 0.55
	room_phys.bounce = 0.15
	room_body.physics_material_override = room_phys
	add_child(room_body)

	# 1. 木地板（视觉平面 + 物理厚盒）
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "WoodFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(rw + wt * 2.0, rd + wt * 2.0)
	floor_inst.mesh = floor_mesh
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = ProcTextures.get_floor_texture()
	floor_mat.uv1_scale = Vector3(6.0, 3.8, 1.0)
	floor_mat.roughness = 0.72
	floor_inst.material_override = floor_mat
	room_body.add_child(floor_inst)

	_add_collider(room_body, Vector3(rw + wt * 4.0, 1.0, rd + wt * 4.0), Vector3(0.0, -0.5, 0.0))

	# 2. 中央地毯（RUG 主色 + RUG_EDGE 边缘）
	var rug_inst := MeshInstance3D.new()
	rug_inst.name = "CenterRug"
	var rug_mesh := PlaneMesh.new()
	rug_mesh.size = Vector2(Tuning.RUG_WIDTH, Tuning.RUG_DEPTH)
	rug_inst.mesh = rug_mesh
	rug_inst.position = Vector3(0.0, 0.008, Tuning.RUG_CENTER_Z)
	rug_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_texture = ProcTextures.get_rug_texture()
	rug_mat.roughness = 0.96
	rug_inst.material_override = rug_mat
	room_body.add_child(rug_inst)

	# 3. 墙体材质（墙面与墙顶分两种颜色）
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Palette.WALL
	wall_mat.roughness = 0.88

	var wall_top_mat := StandardMaterial3D.new()
	wall_top_mat.albedo_color = Palette.WALL_TOP
	wall_top_mat.roughness = 0.80

	# 左右侧墙（高 2.6m）
	var side_len: float = rd + wt * 2.0
	_add_wall_block(room_body, Vector3(wt, wh - top_t, side_len), Vector3(-hw - wt * 0.5, (wh - top_t) * 0.5, 0.0), wall_mat)
	_add_wall_block(room_body, Vector3(wt, top_t, side_len), Vector3(-hw - wt * 0.5, wh - top_t * 0.5, 0.0), wall_top_mat)
	_add_collider(room_body, Vector3(wt, wh + 1.0, side_len), Vector3(-hw - wt * 0.5, (wh + 1.0) * 0.5, 0.0))

	_add_wall_block(room_body, Vector3(wt, wh - top_t, side_len), Vector3(hw + wt * 0.5, (wh - top_t) * 0.5, 0.0), wall_mat)
	_add_wall_block(room_body, Vector3(wt, top_t, side_len), Vector3(hw + wt * 0.5, wh - top_t * 0.5, 0.0), wall_top_mat)
	_add_collider(room_body, Vector3(wt, wh + 1.0, side_len), Vector3(hw + wt * 0.5, (wh + 1.0) * 0.5, 0.0))

	# 靠镜头的前墙：剖面 0.3m 踢脚线（视觉不挡视线），物理隐形护栏防止家具飞出房间
	var front_body_h: float = maxf(fwh - top_t, 0.05)
	_add_wall_block(room_body, Vector3(rw, front_body_h, wt), Vector3(0.0, front_body_h * 0.5, hd + wt * 0.5), wall_mat)
	_add_wall_block(room_body, Vector3(rw, top_t, wt), Vector3(0.0, front_body_h + top_t * 0.5, hd + wt * 0.5), wall_top_mat)
	_add_collider(room_body, Vector3(rw + wt * 2.0, wh + 1.0, wt), Vector3(0.0, (wh + 1.0) * 0.5, hd + wt * 0.5))

	# 后墙（高 2.6m，中间偏左开一扇真窗洞，方便阳光斜射进屋）
	var win_cx: float = -2.4
	var win_w: float = 3.4
	var win_y0: float = 0.85
	var win_y1: float = 2.25
	var win_left: float = win_cx - win_w * 0.5
	var win_right: float = win_cx + win_w * 0.5
	var back_z: float = -hd - wt * 0.5
	var body_h: float = wh - top_t

	# 后墙窗左侧整段
	var left_seg_w: float = win_left - (-hw)
	_add_wall_block(room_body, Vector3(left_seg_w, body_h, wt), Vector3(-hw + left_seg_w * 0.5, body_h * 0.5, back_z), wall_mat)
	# 后墙窗右侧整段
	var right_seg_w: float = hw - win_right
	_add_wall_block(room_body, Vector3(right_seg_w, body_h, wt), Vector3(win_right + right_seg_w * 0.5, body_h * 0.5, back_z), wall_mat)
	# 窗下方矮墙段
	_add_wall_block(room_body, Vector3(win_w, win_y0, wt), Vector3(win_cx, win_y0 * 0.5, back_z), wall_mat)
	# 窗上方过梁段
	var lintel_h: float = body_h - win_y1
	if lintel_h > 0.01:
		_add_wall_block(room_body, Vector3(win_w, lintel_h, wt), Vector3(win_cx, win_y1 + lintel_h * 0.5, back_z), wall_mat)
	# 后墙整条异色墙顶帽檐
	_add_wall_block(room_body, Vector3(rw, top_t, wt), Vector3(0.0, wh - top_t * 0.5, back_z), wall_top_mat)
	# 后墙整段物理碰撞盒
	_add_collider(room_body, Vector3(rw + wt * 2.0, wh + 1.0, wt), Vector3(0.0, (wh + 1.0) * 0.5, back_z))

	# 4. 后墙窗户（WINDOW 自发光玻璃 + 窗框与十字窗棂）
	_build_back_window(room_body, win_cx, win_w, win_y0, win_y1, -hd)

	# 5. 后墙装饰名画（画框 FRAME + 两个色块 PAINTING_A / PAINTING_B，避开后墙书架）
	_build_wall_painting(room_body, Vector3(4.6, 1.55, -hd + 0.04))


func _build_back_window(parent: Node3D, cx: float, w: float, y0: float, y1: float, inner_z: float) -> void:
	var cy: float = (y0 + y1) * 0.5
	var h: float = y1 - y0
	var frame_t: float = 0.10
	var frame_d: float = 0.22
	var frame_z: float = inner_z - 0.12

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Palette.WOOD_DARK
	frame_mat.roughness = 0.72
	ProcTextures.apply_outline(frame_mat, true)

	# 上下左右窗框 + 十字窗棂（保留阴影投射，让阳光在地上投出窗格感）
	_add_wall_block(parent, Vector3(w + 0.08, frame_t, frame_d), Vector3(cx, y1 - frame_t * 0.5, frame_z), frame_mat)
	_add_wall_block(parent, Vector3(w + 0.14, frame_t * 1.1, frame_d + 0.08), Vector3(cx, y0 + frame_t * 0.5, frame_z + 0.04), frame_mat)
	_add_wall_block(parent, Vector3(frame_t, h, frame_d), Vector3(cx - w * 0.5 + frame_t * 0.5, cy, frame_z), frame_mat)
	_add_wall_block(parent, Vector3(frame_t, h, frame_d), Vector3(cx + w * 0.5 - frame_t * 0.5, cy, frame_z), frame_mat)
	_add_wall_block(parent, Vector3(0.06, h - frame_t * 2.0, 0.06), Vector3(cx, cy, frame_z), frame_mat)
	_add_wall_block(parent, Vector3(w - frame_t * 2.0, 0.06, 0.06), Vector3(cx, cy, frame_z), frame_mat)

	# 发光窗玻璃（不投射阴影，以免挡住窗外阳光）
	var glass_inst := MeshInstance3D.new()
	glass_inst.name = "WindowGlass"
	var quad := QuadMesh.new()
	quad.size = Vector2(w - frame_t * 1.6, h - frame_t * 1.6)
	glass_inst.mesh = quad
	glass_inst.position = Vector3(cx, cy, frame_z - 0.04)
	glass_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Palette.WINDOW
	win_mat.emission_enabled = true
	win_mat.emission = Palette.WINDOW
	win_mat.emission_energy_multiplier = Tuning.WINDOW_EMISSION_ENERGY
	win_mat.roughness = 0.15
	glass_inst.material_override = win_mat
	parent.add_child(glass_inst)


func _build_wall_painting(parent: Node3D, pos: Vector3) -> void:
	var pw: float = 1.85
	var ph: float = 1.25
	var border: float = 0.11

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Palette.FRAME
	frame_mat.metallic = 0.45
	frame_mat.roughness = 0.38
	ProcTextures.apply_outline(frame_mat, true)

	var block_a_mat := StandardMaterial3D.new()
	block_a_mat.albedo_color = Palette.PAINTING_A
	block_a_mat.roughness = 0.78

	var block_b_mat := StandardMaterial3D.new()
	block_b_mat.albedo_color = Palette.PAINTING_B
	block_b_mat.roughness = 0.78

	# 外画框底板
	_add_wall_block(parent, Vector3(pw, ph, 0.07), pos, frame_mat)
	# 画芯两个色块（蓝底 + 金色几何块，后续可扩展为"名画"）
	var inner_w: float = pw - border * 2.0
	var inner_h: float = ph - border * 2.0
	_add_wall_block(parent, Vector3(inner_w, inner_h, 0.02), pos + Vector3(0.0, 0.0, 0.032), block_a_mat)
	_add_wall_block(parent, Vector3(inner_w * 0.46, inner_h * 0.62, 0.025), pos + Vector3(inner_w * 0.18, -inner_h * 0.08, 0.04), block_b_mat)


func _add_wall_block(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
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


func _setup_camera() -> void:
	var pitch_rad: float = deg_to_rad(Tuning.CAMERA_PITCH_DEG)
	_cam_offset = Vector3(
		0.0,
		sin(pitch_rad) * Tuning.CAMERA_DISTANCE,
		cos(pitch_rad) * Tuning.CAMERA_DISTANCE
	)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = Tuning.CAMERA_FOV
	camera.near = 0.2
	camera.far = 85.0
	camera.rotation = Vector3(-pitch_rad, 0.0, 0.0)
	_cam_focus = _clamped_focus(player.global_position)
	camera.position = _cam_focus + _cam_offset
	camera.make_current()


func _clamped_focus(target_pos: Vector3) -> Vector3:
	return Vector3(
		clampf(target_pos.x, -Tuning.CAMERA_CLAMP_X, Tuning.CAMERA_CLAMP_X),
		Tuning.CAMERA_FOCUS_HEIGHT,
		clampf(target_pos.z, -Tuning.CAMERA_CLAMP_Z, Tuning.CAMERA_CLAMP_Z)
	)


func _spawn_furniture() -> void:
	# 7 件家具摆放：书架靠后墙、冰箱靠左墙、电视柜靠右墙、沙发在地毯上、两玻璃柜与第二个书架散在中间偏两侧
	# 书架与玻璃柜间距约 1.8m（小于书架高度 2.0m），被打倒时会顺势砸中玻璃柜触发连锁
	var layout: Array[Dictionary] = [
		{"type": BreakableMaterials.Type.WOOD, "pos": Vector3(1.8, 1.0, -4.6), "rot_y": 0.0},
		{"type": BreakableMaterials.Type.GLASS, "pos": Vector3(1.5, 0.6, -2.7), "rot_y": -0.10},
		{"type": BreakableMaterials.Type.METAL, "pos": Vector3(-7.4, 0.9, -0.8), "rot_y": PI * 0.5},
		{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector3(7.3, 0.55, -0.4), "rot_y": -PI * 0.5},
		{"type": BreakableMaterials.Type.CLOTH, "pos": Vector3(0.0, 0.4, 0.4), "rot_y": 0.04},
		{"type": BreakableMaterials.Type.WOOD, "pos": Vector3(-4.2, 1.0, -1.6), "rot_y": 0.20},
		{"type": BreakableMaterials.Type.GLASS, "pos": Vector3(-3.8, 0.6, 0.3), "rot_y": 0.12},
	]
	for item: Dictionary in layout:
		var b: Breakable = BreakableScript.new()
		b.position = item["pos"]
		b.rotation.y = float(item["rot_y"])
		b.init_material(item["type"])
		_breakables_layer.add_child(b)


func _check_autoplay_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	var enable_autoplay: bool = false
	var shot_dir: String = ""
	for arg: String in args:
		if arg == "--autoplay":
			enable_autoplay = true
		elif arg.begins_with("--shot="):
			shot_dir = arg.substr("--shot=".length()).strip_edges()
	if enable_autoplay:
		var auto_node: Node = AutoplayScript.new()
		auto_node.name = "Autoplay"
		add_child(auto_node)
		auto_node.call("setup", player, shot_dir)


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	if is_instance_valid(player) and is_instance_valid(camera):
		var target_focus: Vector3 = _clamped_focus(player.global_position)
		var t: float = 1.0 - exp(-Tuning.CAMERA_SMOOTH_SPEED * real_dt)
		_cam_focus = _cam_focus.lerp(target_focus, t)
		camera.position = _cam_focus + _cam_offset


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.physical_keycode == KEY_R:
				FX.reset_state()
				get_tree().reload_current_scene()
			elif key_event.physical_keycode == KEY_ESCAPE:
				get_tree().quit()

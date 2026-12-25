class_name ExitZone
extends Area3D

# 撤离出口区域（前门外、后门外、每扇被砸碎的窗外）：
# 玩家进入后发出信号提示“按 E 撤离”，同时加入组 exit_zones 供屏幕边缘指示器定位

signal player_entered_exit(zone: ExitZone)
signal player_exited_exit(zone: ExitZone)

var exit_id: String = ""
var exit_label: String = "出口"
var zone_size: Vector2 = Vector2(2.6, 2.6)
var is_player_inside: bool = false

var _pad_mat: StandardMaterial3D = null
var _col_shape: CollisionShape3D = null
var _pad_mesh: MeshInstance3D = null
var _border_meshes: Array[MeshInstance3D] = []
var _pulse_time: float = 0.0
var _built: bool = false


func setup(p_id: String, p_label: String = "出口", p_size: Vector2 = Vector2.ZERO) -> void:
	exit_id = p_id
	exit_label = p_label
	zone_size = Tuning.EXIT_ZONE_SIZE if p_size == Vector2.ZERO else p_size
	if is_inside_tree() and not _built:
		_build_zone()


func _ready() -> void:
	add_to_group(&"exit_zones")
	collision_layer = 0
	collision_mask = 2 # 仅检测第 2 层玩家
	monitoring = true
	monitorable = false

	if not _built:
		_build_zone()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func _build_zone() -> void:
	_built = true

	_col_shape = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(zone_size.x, 2.4, zone_size.y)
	_col_shape.shape = shape
	_col_shape.position = Vector3(0.0, 1.2, 0.0)
	add_child(_col_shape)

	# 地面绿色半透明高亮垫
	_pad_mesh = MeshInstance3D.new()
	_pad_mesh.name = "ExitPad"
	var plane := PlaneMesh.new()
	plane.size = zone_size
	_pad_mesh.mesh = plane
	_pad_mesh.position = Vector3(0.0, 0.025, 0.0)
	_pad_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_pad_mat = StandardMaterial3D.new()
	_pad_mat.albedo_color = Color(Palette.EXIT_GLOW.r, Palette.EXIT_GLOW.g, Palette.EXIT_GLOW.b, 0.28)
	_pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pad_mat.emission_enabled = true
	_pad_mat.emission = Palette.EXIT_GLOW
	_pad_mat.emission_energy_multiplier = 1.15
	_pad_mat.roughness = 0.4
	_pad_mesh.material_override = _pad_mat
	add_child(_pad_mesh)

	# 四周边框亮条，增强辨识度
	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Palette.EXIT_GLOW
	border_mat.emission_enabled = true
	border_mat.emission = Palette.EXIT_GLOW
	border_mat.emission_energy_multiplier = 1.6
	border_mat.roughness = 0.3

	_border_meshes.clear()
	var bw: float = 0.09
	var bh: float = 0.03
	var hx: float = zone_size.x * 0.5
	var hz: float = zone_size.y * 0.5
	_border_meshes.append(_add_border(Vector3(zone_size.x, bh, bw), Vector3(0.0, 0.03, -hz + bw * 0.5), border_mat))
	_border_meshes.append(_add_border(Vector3(zone_size.x, bh, bw), Vector3(0.0, 0.03, hz - bw * 0.5), border_mat))
	_border_meshes.append(_add_border(Vector3(bw, bh, zone_size.y), Vector3(-hx + bw * 0.5, 0.03, 0.0), border_mat))
	_border_meshes.append(_add_border(Vector3(bw, bh, zone_size.y), Vector3(hx - bw * 0.5, 0.03, 0.0), border_mat))

	# 悬浮“出口”标记文字
	var lbl := Label3D.new()
	lbl.name = "ExitLabel"
	lbl.text = exit_label
	lbl.font = FX.get_ui_font()
	lbl.font_size = 36
	lbl.outline_size = 8
	lbl.pixel_size = 0.011
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.modulate = Palette.EXIT_GLOW
	lbl.outline_modulate = Palette.OUTLINE
	lbl.position = Vector3(0.0, 0.65, 0.0)
	add_child(lbl)


func resize_zone(new_size: Vector2) -> void:
	zone_size = Vector2(maxf(new_size.x, 1.5), maxf(new_size.y, 1.5))
	if not _built:
		return
	if is_instance_valid(_col_shape) and _col_shape.shape is BoxShape3D:
		(_col_shape.shape as BoxShape3D).size = Vector3(zone_size.x, 2.4, zone_size.y)
	if is_instance_valid(_pad_mesh) and _pad_mesh.mesh is PlaneMesh:
		(_pad_mesh.mesh as PlaneMesh).size = zone_size
	if _border_meshes.size() == 4:
		var bw: float = 0.09
		var bh: float = 0.03
		var hx: float = zone_size.x * 0.5
		var hz: float = zone_size.y * 0.5
		var specs: Array[Dictionary] = [
			{"size": Vector3(zone_size.x, bh, bw), "pos": Vector3(0.0, 0.03, -hz + bw * 0.5)},
			{"size": Vector3(zone_size.x, bh, bw), "pos": Vector3(0.0, 0.03, hz - bw * 0.5)},
			{"size": Vector3(bw, bh, zone_size.y), "pos": Vector3(-hx + bw * 0.5, 0.03, 0.0)},
			{"size": Vector3(bw, bh, zone_size.y), "pos": Vector3(hx - bw * 0.5, 0.03, 0.0)},
		]
		for i: int in range(4):
			var bm: MeshInstance3D = _border_meshes[i]
			if is_instance_valid(bm) and bm.mesh is BoxMesh:
				(bm.mesh as BoxMesh).size = specs[i]["size"]
				bm.position = specs[i]["pos"]


func _add_border(box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	inst.mesh = box
	inst.position = pos
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst


func _process(delta: float) -> void:
	_pulse_time += delta * 2.8
	if _pad_mat != null:
		var wave: float = 0.5 + 0.5 * sin(_pulse_time)
		var base_alpha: float = 0.42 if is_player_inside else 0.24
		_pad_mat.albedo_color = Color(Palette.EXIT_GLOW.r, Palette.EXIT_GLOW.g, Palette.EXIT_GLOW.b, base_alpha + wave * 0.14)
		_pad_mat.emission_energy_multiplier = (1.65 if is_player_inside else 1.0) + wave * 0.45


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		if not is_player_inside:
			is_player_inside = true
			player_entered_exit.emit(self)


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		if is_player_inside:
			is_player_inside = false
			player_exited_exit.emit(self)

class_name VisionCone3D
extends MeshInstance3D

# 3D 地面视野锥/手电筒光锥可视化与视线遮挡检测工具：
# 沿本地 +Z 方向铺设贴地半透明扇形网格，并通过射线裁剪墙体（第 1 层），避免光锥穿墙

var _range: float = 6.5
var _half_angle_rad: float = deg_to_rad(35.0)
var _base_color: Color = Color.WHITE
var _alert_color: Color = Color.RED
var _base_alpha: float = 0.22
var _emission_energy: float = 0.45
var _segments: int = 16
var _ray_height: float = 1.0
var _is_alert: bool = false

var _arr_mesh: ArrayMesh = null
var _mat: StandardMaterial3D = null


func setup(
	p_range: float,
	p_half_angle_deg: float,
	p_base_color: Color,
	p_alert_color: Color,
	p_base_alpha: float = 0.22,
	p_emission_energy: float = 0.45,
	p_segments: int = 16,
	p_ray_height: float = 1.0
) -> void:
	_range = maxf(p_range, 0.5)
	_half_angle_rad = deg_to_rad(clampf(p_half_angle_deg, 5.0, 85.0))
	_base_color = p_base_color
	_alert_color = p_alert_color
	_base_alpha = clampf(p_base_alpha, 0.02, 0.95)
	_emission_energy = maxf(p_emission_energy, 0.0)
	_segments = maxi(p_segments, 6)
	_ray_height = p_ray_height

	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_arr_mesh = ArrayMesh.new()
	mesh = _arr_mesh

	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.roughness = 0.5
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat.emission_enabled = _emission_energy > 0.01
	_mat.emission = _base_color
	_mat.emission_energy_multiplier = _emission_energy
	_mat.albedo_color = Color(_base_color.r, _base_color.g, _base_color.b, _base_alpha)
	material_override = _mat

	rebuild_mesh(false)


func set_alert(alert: bool) -> void:
	if _is_alert == alert or _mat == null:
		return
	_is_alert = alert
	var col: Color = _alert_color if _is_alert else _base_color
	var alpha: float = minf(_base_alpha + 0.14, 0.65) if _is_alert else _base_alpha
	_mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	if _mat.emission_enabled:
		_mat.emission = col
		_mat.emission_energy_multiplier = _emission_energy * (1.45 if _is_alert else 1.0)


func rebuild_mesh(clip_walls: bool = true) -> void:
	if _arr_mesh == null:
		return

	var space_state: PhysicsDirectSpaceState3D = null
	if clip_walls and is_inside_tree():
		var world: World3D = get_world_3d()
		if world != null:
			space_state = world.direct_space_state

	var origin_xz := Vector3(global_position.x, _ray_height, global_position.z) if is_inside_tree() else Vector3.ZERO
	var basis_world: Basis = global_transform.basis if is_inside_tree() else Basis.IDENTITY

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	verts.append(Vector3.ZERO)
	norms.append(Vector3.UP)
	colors.append(Color(1.0, 1.0, 1.0, 1.0))

	for i: int in range(_segments + 1):
		var t: float = float(i) / float(_segments)
		var ang: float = lerpf(-_half_angle_rad, _half_angle_rad, t)
		var local_dir := Vector3(sin(ang), 0.0, cos(ang))
		var dist: float = _range

		if space_state != null:
			var world_dir: Vector3 = basis_world * local_dir
			world_dir.y = 0.0
			if world_dir.length_squared() > 0.0001:
				world_dir = world_dir.normalized()
				var query := PhysicsRayQueryParameters3D.create(
					origin_xz,
					origin_xz + world_dir * _range,
					1
				)
				query.collide_with_areas = false
				query.collide_with_bodies = true
				var hit: Dictionary = space_state.intersect_ray(query)
				if not hit.is_empty():
					var hp: Vector3 = hit["position"]
					dist = clampf(Vector2(hp.x - origin_xz.x, hp.z - origin_xz.z).length(), 0.12, _range)

		verts.append(local_dir * dist)
		norms.append(Vector3.UP)
		# 外边缘逐渐变淡，光锥过渡柔和
		colors.append(Color(1.0, 1.0, 1.0, 0.22))

	for i: int in range(_segments):
		indices.append(0)
		indices.append(i + 1)
		indices.append(i + 2)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	_arr_mesh.clear_surfaces()
	_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func has_line_of_sight(
	space_state: PhysicsDirectSpaceState3D,
	from_pos: Vector3,
	to_pos: Vector3,
	wall_mask: int = 1
) -> bool:
	if space_state == null:
		return false
	if from_pos.distance_squared_to(to_pos) < 0.0004:
		return true
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, wall_mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()


static func can_see_target(
	space_state: PhysicsDirectSpaceState3D,
	origin_eye: Vector3,
	forward_xz: Vector3,
	target_pos: Vector3,
	max_range: float,
	half_angle_rad: float,
	wall_mask: int = 1
) -> bool:
	if space_state == null:
		return false
	var flat := Vector3(target_pos.x - origin_eye.x, 0.0, target_pos.z - origin_eye.z)
	var dist: float = flat.length()
	if dist > max_range:
		return false
	if dist > 0.08:
		var fwd := Vector3(forward_xz.x, 0.0, forward_xz.z)
		if fwd.length_squared() > 0.0001:
			fwd = fwd.normalized()
			var ang: float = fwd.angle_to(flat / dist)
			if ang > half_angle_rad:
				return false
	return has_line_of_sight(space_state, origin_eye, target_pos, wall_mask)

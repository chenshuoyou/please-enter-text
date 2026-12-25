class_name TearGasCloud
extends Node3D

# 催泪弹投掷物 + 落地毒雾（警察兵种第二批 - 催泪弹兵）：
# - 阶段 0（抛物线飞行）：从催泪弹兵飞向预判落点
# - 阶段 1（毒雾扩散，持续 6 秒，半径 3.5m）：
#   * 生成瞬间沿 8 个水平方向进行物理射线（墙体）+ 废墟检测，被墙板或废墟挡住的方向立刻截断不扩散
#   * 视觉仅在未截断扇区内生成灰绿色半透明毒雾云团
#   * 玩家在毒雾内：屏幕边缘灰绿色暗角 + 每秒掉少量血 + 移速 ×0.7
#   * 警察戴防毒面具，不受影响

signal cloud_deployed(cloud: TearGasCloud, origin: Vector3)

const STATE_FLIGHT: int = 0
const STATE_CLOUD: int = 1

var _state: int = STATE_FLIGHT
var _origin: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _player: Node3D = null
var _world_ref: Node = null
var _flight_dur: float = 0.78
var _cloud_dur: float = 6.0
var _radius: float = 3.5
var _age: float = 0.0
var _cloud_age: float = 0.0
var _dps_accum: float = 0.0
var _fx_timer: float = 0.0
var _damage_mult: float = 1.0

# 8 方向截断后的最大扩散半径（索引 0..7 对应角度 0, 45°, 90°, ...）
var sector_radii: PackedFloat32Array = PackedFloat32Array()
var sector_blocked: Array[bool] = []

var _canister_root: Node3D = null
var _cloud_root: Node3D = null
var _puff_nodes: Array[MeshInstance3D] = []
var _puff_mats: Array[StandardMaterial3D] = []
var _ground_mat: StandardMaterial3D = null


func setup(origin_pos: Vector3, target_pos: Vector3, player_node: Node3D, world_ref: Node = null, dmg_mult: float = 1.0) -> void:
	_origin = origin_pos
	var gy: float = FX.sample_ground_y(target_pos, Tuning.BLOCK_ROAD_Y)
	_target_pos = Vector3(target_pos.x, gy + 0.04, target_pos.z)
	_player = player_node
	_world_ref = world_ref
	_damage_mult = maxf(dmg_mult, 1.0)
	_flight_dur = Tuning.TROOP_GAS_FLIGHT_SEC
	_cloud_dur = Tuning.TROOP_GAS_DURATION
	_radius = Tuning.TROOP_GAS_RADIUS
	global_position = _origin
	_build_flight_visual()


func _ready() -> void:
	add_to_group(&"tear_gas_clouds")


func _exit_tree() -> void:
	if is_in_group(&"tear_gas_clouds"):
		remove_from_group(&"tear_gas_clouds")


func is_deployed() -> bool:
	return _state == STATE_CLOUD


func force_deploy_now() -> void:
	if _state == STATE_CLOUD:
		return
	_deploy_cloud()


func _build_flight_visual() -> void:
	_canister_root = TroopModels.build_tear_gas_canister_mesh(self)


func _physics_process(delta: float) -> void:
	if RunState.run_ended:
		queue_free()
		return
	if _state == STATE_FLIGHT:
		_age += delta
		var t: float = clampf(_age / maxf(_flight_dur, 0.08), 0.0, 1.0)
		var horiz: Vector3 = _origin.lerp(_target_pos, t)
		var arc_y: float = 4.0 * 3.1 * t * (1.0 - t)
		global_position = Vector3(horiz.x, lerpf(_origin.y, _target_pos.y, t) + arc_y, horiz.z)
		if is_instance_valid(_canister_root):
			_canister_root.rotation.x += delta * 11.0
			_canister_root.rotation.z += delta * 7.5
		if t >= 1.0:
			_deploy_cloud()
		return

	# STATE_CLOUD
	_cloud_age += delta
	if _cloud_age >= _cloud_dur:
		queue_free()
		return

	var fade_in: float = clampf(_cloud_age / 0.35, 0.0, 1.0)
	var fade_out: float = clampf((_cloud_dur - _cloud_age) / 0.85, 0.0, 1.0)
	var vis_alpha: float = minf(fade_in, fade_out)

	# 毒雾轻缓翻涌
	for i: int in range(_puff_nodes.size()):
		var pn: MeshInstance3D = _puff_nodes[i]
		if not is_instance_valid(pn):
			continue
		var bob: float = 0.08 * sin(_cloud_age * 2.4 + float(i) * 1.1)
		var base_y: float = float(pn.get_meta("base_y", 0.75))
		var base_sc: float = float(pn.get_meta("base_sc", 1.0))
		pn.position.y = base_y + bob
		pn.scale = Vector3.ONE * (base_sc * lerpf(0.45, 1.0, fade_in) * (0.94 + 0.08 * sin(_cloud_age * 1.9 + float(i))))
	for m: StandardMaterial3D in _puff_mats:
		if m != null:
			var base_a: float = float(m.get_meta("base_alpha", 0.42))
			m.albedo_color.a = base_a * vis_alpha
	if _ground_mat != null:
		_ground_mat.albedo_color.a = 0.34 * vis_alpha

	_fx_timer -= delta
	if _fx_timer <= 0.0 and vis_alpha > 0.3:
		_fx_timer = 0.38
		var dir_idx: int = randi() % maxi(sector_radii.size(), 1)
		var max_r: float = sector_radii[dir_idx] if dir_idx < sector_radii.size() else _radius
		if max_r > 0.45:
			var ang: float = TAU * float(dir_idx) / float(maxi(sector_radii.size(), 1))
			var d: float = randf_range(0.15, max_r * 0.82)
			FX.spawn_smoke(global_position + Vector3(cos(ang) * d, 0.35, sin(ang) * d), 1)

	# 检测玩家是否在毒雾内（警察戴防毒面具免疫）
	if is_instance_valid(_player) and _player.has_method("apply_tear_gas_effect"):
		if contains_point(_player.global_position):
			_dps_accum += Tuning.TROOP_GAS_DPS * delta
			var dmg_now: int = int(floorf(_dps_accum))
			if dmg_now > 0:
				_dps_accum -= float(dmg_now)
			_player.call("apply_tear_gas_effect", dmg_now, global_position)
		else:
			_dps_accum = minf(_dps_accum, 0.5)


func _deploy_cloud() -> void:
	_state = STATE_CLOUD
	_cloud_age = 0.0
	global_position = _target_pos
	if is_instance_valid(_canister_root):
		_canister_root.queue_free()
		_canister_root = null
	_compute_sector_occlusion()
	_build_cloud_visual()
	SFX.play("glass_break", -2.5, 1.18)
	SFX.play("air_wind", 1.0, 0.85)
	FX.spawn_dust(_target_pos + Vector3(0.0, 0.25, 0.0), Vector3.UP, 10, Color(0.56, 0.72, 0.52), Vector3(0.9, 0.3, 0.9))
	cloud_deployed.emit(self, _target_pos)


func _compute_sector_occlusion() -> void:
	var n_dirs: int = maxi(8, Tuning.TROOP_GAS_RAY_DIRS)
	sector_radii.resize(n_dirs)
	sector_blocked.resize(n_dirs)

	var space: PhysicsDirectSpaceState3D = null
	var w3d: World3D = get_world_3d()
	if w3d != null:
		space = w3d.direct_space_state

	var bl: Node = null
	if is_instance_valid(_world_ref) and _world_ref.has_method("get_building_lifecycle"):
		bl = _world_ref.call("get_building_lifecycle") as Node
	elif is_inside_tree():
		var cs: Node = get_tree().current_scene
		if is_instance_valid(cs) and cs.has_method("get_building_lifecycle"):
			bl = cs.call("get_building_lifecycle") as Node

	var ray_from: Vector3 = _target_pos + Vector3(0.0, 0.85, 0.0)
	for i: int in range(n_dirs):
		var ang: float = TAU * float(i) / float(n_dirs)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var max_r: float = _radius
		var blocked: bool = false

		# 1. 物理射线检测墙板与静态建筑遮挡（layer 1）
		if space != null:
			var hit: Dictionary = _wall_ray(space, ray_from, ray_from + dir * _radius)
			if not hit.is_empty():
				if true:
					var hit_pos: Vector3 = hit["position"] as Vector3
					var d_wall: float = Vector2(hit_pos.x - _target_pos.x, hit_pos.z - _target_pos.z).length()
					max_r = minf(max_r, maxf(0.25, d_wall - 0.18))
					blocked = true

		# 2. 沿该方向步进检测建筑废墟（rubble）遮挡
		if is_instance_valid(bl) and bl.has_method("is_pos_in_rubble"):
			var step_count: int = 8
			# 落点本身就在废墟上时，先走出这片废墟再算遮挡，不然整团雾会缩成一个点（Claude 修）
			var left_start_rubble: bool = not bool(bl.call("is_pos_in_rubble", _target_pos))
			for s: int in range(1, step_count + 1):
				var sample_d: float = (max_r * float(s)) / float(step_count)
				var sample_pt: Vector3 = _target_pos + dir * sample_d
				var in_rubble: bool = bool(bl.call("is_pos_in_rubble", sample_pt))
				if not left_start_rubble:
					if not in_rubble:
						left_start_rubble = true
					continue
				if in_rubble:
					max_r = minf(max_r, maxf(0.25, sample_d - 0.25))
					blocked = true
					break

		sector_radii[i] = max_r
		sector_blocked[i] = blocked


# 只把墙、建筑这类静止物当遮挡；警察、玩家、车、电驴、掉落物这些会动的东西跳过继续往前找（Claude 加，修单测偶发失败）
func _wall_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var excl: Array[RID] = []
	for _i in range(8):
		var q := PhysicsRayQueryParameters3D.create(from, to, 1, excl)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var col: Object = hit.get("collider")
		var skip: bool = col == null or not is_instance_valid(col) or not (col is Node) or (col as Node).name == "WorldGroundPhysics"
		if not skip and (col is CharacterBody3D or col is RigidBody3D or col is VehicleBody3D or (col as Node).is_in_group("police") or (col as Node).is_in_group("player")):
			skip = true
		if not skip:
			return hit
		excl.append(hit["rid"] as RID)
	return {}


func get_sector_radius(dir_idx: int) -> float:
	if sector_radii.is_empty():
		return _radius
	var idx: int = posmod(dir_idx, sector_radii.size())
	return sector_radii[idx]


func contains_point(world_pos: Vector3) -> bool:
	if _state != STATE_CLOUD:
		return false
	if absf(world_pos.y - _target_pos.y) > 2.6:
		return false
	var dx: float = world_pos.x - _target_pos.x
	var dz: float = world_pos.z - _target_pos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	if dist > _radius + 0.15:
		return false
	if dist <= 0.35:
		return true
	var n_dirs: int = sector_radii.size()
	if n_dirs == 0:
		return dist <= _radius
	var ang: float = atan2(dz, dx)
	if ang < 0.0:
		ang += TAU
	var f_idx: float = (ang / TAU) * float(n_dirs)
	var i0: int = int(floorf(f_idx)) % n_dirs
	var i1: int = (i0 + 1) % n_dirs
	var frac: float = f_idx - floorf(f_idx)
	# 保守截断：如果相邻扇区任意一侧被墙挡住，取较小半径避免拐角穿墙
	var allowed_r: float = minf(sector_radii[i0], sector_radii[i1]) if (sector_blocked[i0] or sector_blocked[i1]) else lerpf(sector_radii[i0], sector_radii[i1], frac)
	if dist > allowed_r:
		return false
	# 额外直线墙体遮挡校验，保证墙后点绝不误判
	var w3d: World3D = get_world_3d()
	if w3d != null:
		var hit: Dictionary = _wall_ray(w3d.direct_space_state, _target_pos + Vector3(0.0, 0.85, 0.0), Vector3(world_pos.x, _target_pos.y + 0.85, world_pos.z))
		if not hit.is_empty():
			return false
	return true


func _build_cloud_visual() -> void:
	_cloud_root = Node3D.new()
	_cloud_root.name = "TearGasCloudVisual"
	add_child(_cloud_root)
	_puff_nodes.clear()
	_puff_mats.clear()

	# 用按 8 方向截断的多边形贴地雾面（只画未截断的区域，墙后完全无雾）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_dirs: int = sector_radii.size()
	var center_v := Vector3(0.0, 0.05, 0.0)
	for i: int in range(n_dirs):
		var ni: int = (i + 1) % n_dirs
		var a0: float = TAU * float(i) / float(n_dirs)
		var a1: float = TAU * float(ni) / float(n_dirs)
		var r0: float = sector_radii[i]
		var r1: float = sector_radii[ni]
		var p0 := Vector3(cos(a0) * r0, 0.05, sin(a0) * r0)
		var p1 := Vector3(cos(a1) * r1, 0.05, sin(a1) * r1)
		st.set_normal(Vector3.UP)
		st.add_vertex(center_v)
		st.set_normal(Vector3.UP)
		st.add_vertex(p1)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0)
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.mesh = st.commit()
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_mat = StandardMaterial3D.new()
	_ground_mat.albedo_color = Color(0.42, 0.64, 0.36, 0.34)
	_ground_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ground_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ground_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ground_mesh.material_override = _ground_mat
	_cloud_root.add_child(ground_mesh)

	# 中心与各未遮挡方向的半透明灰绿色低模云球（平涂半透明风）
	var puff_mat_core := StandardMaterial3D.new()
	puff_mat_core.albedo_color = Color(0.48, 0.68, 0.42, 0.44)
	puff_mat_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat_core.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	puff_mat_core.set_meta("base_alpha", 0.44)
	_puff_mats.append(puff_mat_core)

	var puff_mat_outer := StandardMaterial3D.new()
	puff_mat_outer.albedo_color = Color(0.60, 0.76, 0.50, 0.34)
	puff_mat_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat_outer.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	puff_mat_outer.set_meta("base_alpha", 0.34)
	_puff_mats.append(puff_mat_outer)

	var sphere := SphereMesh.new()
	sphere.radius = 0.85
	sphere.height = 1.45
	sphere.radial_segments = 10
	sphere.rings = 6

	# 中心两团
	_spawn_puff(sphere, puff_mat_core, Vector3(0.0, 0.72, 0.0), 1.18)
	_spawn_puff(sphere, puff_mat_outer, Vector3(0.22, 1.12, -0.18), 0.92)

	# 按 8 个方向未截断距离放置外围毒雾球（严格落在允许半径内，不越墙）
	for i: int in range(n_dirs):
		var r_dir: float = sector_radii[i]
		if r_dir < 0.75:
			continue
		var ang: float = TAU * float(i) / float(n_dirs)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var inner_d: float = minf(r_dir * 0.48, r_dir - 0.35)
		if inner_d > 0.35:
			_spawn_puff(sphere, puff_mat_core, dir * inner_d + Vector3(0.0, 0.68 + float(i % 2) * 0.22, 0.0), clampf(r_dir / _radius, 0.55, 1.05))
		var outer_d: float = r_dir - 0.62
		if outer_d > 0.95:
			_spawn_puff(sphere, puff_mat_outer, dir * outer_d + Vector3(0.0, 0.58, 0.0), clampf((r_dir - 0.4) / _radius, 0.50, 0.92))


func _spawn_puff(mesh_res: SphereMesh, mat: StandardMaterial3D, pos: Vector3, sc: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("base_y", pos.y)
	mi.set_meta("base_sc", sc)
	_cloud_root.add_child(mi)
	_puff_nodes.append(mi)

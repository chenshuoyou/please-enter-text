class_name WallPanel
extends StaticBody3D

# 可破坏墙板（StaticBody3D，约 1m 宽 × 2.6m 高，或门窗上方横梁）：
# - 平时使用共享材质且关闭 _process 保持高性能（整栋房子 150~200 块）
# - 首次受击才克隆独立材质并挂载裂纹着色器（石膏板 Voronoi / 砖墙顺砖缝阶梯裂纹）
# - 碰撞高度始终保持全高，降矮后照样可被命中；碎掉时同步禁用碰撞并通知主场景重烘焙导航

signal broken(panel: WallPanel, hit_dir: Vector3, from_dash: bool)
signal damaged(panel: WallPanel, remaining_hp: int, is_pillar: bool)

const _CRACK_SHADER: Shader = preload("res://fx/crack_overlay.gdshader")
const _MAX_CRACK_HITS: int = 8

var wall_id: String = ""
var building_id: String = ""
var mat_type: int = BreakableMaterials.Type.WALL_PLASTER
var is_outer: bool = false
var is_horiz: bool = true
var is_lintel: bool = false
var is_pillar: bool = false
var is_load_bearing: bool = false
var reinforce_level: int = 0
var axis_pos: float = 0.0
var span_a: float = 0.0
var span_b: float = 0.0
var outward_dir: Vector3 = Vector3.ZERO
var panel_size: Vector3 = Vector3(1.08, 2.6, 0.45)
var base_y: float = 0.0
var full_height: float = 2.6
var top_thickness: float = 0.08
var cutaway_seg_id: int = -1

var max_hp: int = 2
var hp: int = 2
var break_coins: int = 15
var noise_hit: float = 10.0
var noise_break: float = 32.0
var hit_sfx: String = "wall_plaster_hit"
var break_sfx: String = "wall_plaster_break"

var _is_broken: bool = false
var _visual_root: Node3D = null
var _body_mesh: MeshInstance3D = null
var _metal_array_mesh: ArrayMesh = null
var _cap_mesh: MeshInstance3D = null
var _plinth_mesh: MeshInstance3D = null
var _col_shape: CollisionShape3D = null

var _shared_body_mat: StandardMaterial3D = null
var _shared_cap_mat: StandardMaterial3D = null
var _unique_body_mat: StandardMaterial3D = null
var _unique_cap_mat: StandardMaterial3D = null
var _crack_mat: ShaderMaterial = null
var _crack_hit_points: PackedVector3Array = PackedVector3Array()
var _crack_hit_radii: PackedFloat32Array = PackedFloat32Array()
var _crack_hit_dirs: PackedVector3Array = PackedVector3Array()
var _crack_active_hits: int = 0
var _crack_tweens: Array[Tween] = []

var _flash_timer: float = 0.0
var _jitter_timer: float = 0.0
var _jitter_dir: Vector3 = Vector3.ZERO
var _body_base_x: float = 0.0
var _body_base_z: float = 0.0
var _cap_base_x: float = 0.0
var _cap_base_z: float = 0.0
var _dust_color: Color = Palette.WALL_PLASTER_DUST


func setup_panel(cfg: Dictionary, shared_body_mat: StandardMaterial3D, shared_cap_mat: StandardMaterial3D) -> void:
	wall_id = String(cfg.get("wall_id", ""))
	building_id = String(cfg.get("building_id", ""))
	mat_type = int(cfg.get("mat_type", BreakableMaterials.Type.WALL_PLASTER))
	is_outer = bool(cfg.get("is_outer", false))
	is_horiz = bool(cfg.get("is_horiz", true))
	is_lintel = bool(cfg.get("is_lintel", false))
	is_pillar = bool(cfg.get("is_pillar", false))
	is_load_bearing = bool(cfg.get("is_load_bearing", is_outer or is_pillar))
	reinforce_level = int(cfg.get("reinforce_level", 0))
	axis_pos = float(cfg.get("axis_pos", 0.0))
	span_a = float(cfg.get("span_a", 0.0))
	span_b = float(cfg.get("span_b", 1.0))
	outward_dir = cfg.get("outward_dir", Vector3.ZERO)
	base_y = float(cfg.get("base_y", 0.0))
	full_height = float(cfg.get("full_height", Tuning.WALL_HEIGHT))
	top_thickness = float(cfg.get("top_thickness", Tuning.WALL_TOP_THICKNESS))
	var wt: float = float(cfg.get("thickness", Tuning.WALL_THICKNESS))
	var seg_len: float = maxf(span_b - span_a, 0.2)
	var actual_h: float = maxf(full_height - base_y, 0.2)
	if is_pillar:
		var ps: float = float(cfg.get("pillar_size", Tuning.PILLAR_SIZE_XZ))
		panel_size = Vector3(ps, actual_h, ps)
	else:
		panel_size = Vector3(seg_len, actual_h, wt) if is_horiz else Vector3(wt, actual_h, seg_len)

	_shared_body_mat = shared_body_mat
	_shared_cap_mat = shared_cap_mat

	var spec: Dictionary = BreakableMaterials.get_spec(mat_type)
	hit_sfx = String(spec.get("hit_sfx", "wall_plaster_hit"))
	break_sfx = String(spec.get("break_sfx", "wall_plaster_break"))
	if mat_type == BreakableMaterials.Type.WALL_CONCRETE:
		max_hp = Tuning.WALL_CONCRETE_HP
		break_coins = Tuning.WALL_CONCRETE_LOSS
		noise_hit = Tuning.WALL_CONCRETE_NOISE_HIT
		noise_break = Tuning.WALL_CONCRETE_NOISE_BREAK
		_dust_color = HouseSkin.bit(Palette.WALL_CONCRETE_DUST)
	elif mat_type == BreakableMaterials.Type.WALL_BRICK:
		max_hp = Tuning.WALL_BRICK_HP
		break_coins = Tuning.WALL_BRICK_LOSS
		noise_hit = Tuning.WALL_BRICK_NOISE_HIT
		noise_break = Tuning.WALL_BRICK_NOISE_BREAK
		_dust_color = HouseSkin.bit(Palette.WALL_BRICK_DUST)
	elif mat_type == BreakableMaterials.Type.WALL_METAL:
		max_hp = Tuning.WALL_METAL_HP
		break_coins = Tuning.WALL_METAL_LOSS
		noise_hit = Tuning.WALL_METAL_NOISE_HIT
		noise_break = Tuning.WALL_METAL_NOISE_BREAK
		_dust_color = HouseSkin.bit(Palette.METAL)
	else:
		max_hp = Tuning.WALL_PLASTER_HP
		break_coins = Tuning.WALL_PLASTER_LOSS
		noise_hit = Tuning.WALL_PLASTER_NOISE_HIT
		noise_break = Tuning.WALL_PLASTER_NOISE_BREAK
		_dust_color = HouseSkin.bit(Palette.WALL_PLASTER_DUST)

	if is_pillar:
		if mat_type == BreakableMaterials.Type.WALL_CONCRETE:
			max_hp = Tuning.PILLAR_CONCRETE_HP
			break_coins = Tuning.PILLAR_CONCRETE_LOSS
		else:
			max_hp = Tuning.PILLAR_BRICK_HP
			break_coins = Tuning.PILLAR_BRICK_LOSS
	if reinforce_level > 0:
		break_coins = int(roundf(float(break_coins) * pow(Tuning.REBUILD_FURNITURE_VALUE_MULT_PER_LEVEL, float(reinforce_level))))
	hp = max_hp

	# 落地墙板位于第 1 层参与玩家/警察/视线/导航碰撞；门窗高处横梁不放第 1 层以免干扰门洞导航，仍可通过 wall_panels 组被挥击命中
	collision_layer = 0 if is_lintel else 1
	collision_mask = 0

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 0.55
	phys_mat.bounce = 0.15
	physics_material_override = phys_mat

	_build_geometry()
	set_process(false)


func _ready() -> void:
	add_to_group(&"wall_panels")
	if is_pillar:
		add_to_group(&"pillars")
	set_process(false)


func _build_geometry() -> void:
	var sx: float = panel_size.x
	var sz: float = panel_size.z
	var cap_h: float = minf(top_thickness, maxf(full_height - base_y - 0.05, 0.04))
	var body_h: float = maxf(full_height - base_y - cap_h, 0.05)

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(sx, body_h, sz)
	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "WallBody"
	if mat_type == BreakableMaterials.Type.WALL_METAL and not is_lintel:
		# 金属卷帘门墙板使用细分 ArrayMesh，受击时真实向内凹陷
		body_mesh.subdivide_width = 6 if is_horiz else 2
		body_mesh.subdivide_height = 8
		body_mesh.subdivide_depth = 2 if is_horiz else 6
		_metal_array_mesh = ArrayMesh.new()
		_metal_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_mesh.get_mesh_arrays())
		_body_mesh.mesh = _metal_array_mesh
		_body_mesh.set_surface_override_material(0, _shared_body_mat)
	else:
		_body_mesh.mesh = body_mesh
		_body_mesh.material_override = _shared_body_mat

	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(sx, cap_h, sz)
	_cap_mesh = MeshInstance3D.new()
	_cap_mesh.name = "WallCap"
	_cap_mesh.mesh = cap_mesh
	_cap_mesh.material_override = _shared_cap_mat

	if is_lintel:
		_visual_root = Node3D.new()
		_visual_root.name = "LintelVisual"
		add_child(_visual_root)
		_body_mesh.position = Vector3(0.0, base_y + body_h * 0.5, 0.0)
		_cap_mesh.position = Vector3(0.0, full_height - cap_h * 0.5, 0.0)
		_visual_root.add_child(_body_mesh)
		_visual_root.add_child(_cap_mesh)
	else:
		_body_mesh.position = Vector3(0.0, body_h * 0.5, 0.0)
		_cap_mesh.position = Vector3(0.0, full_height - cap_h * 0.5, 0.0)
		add_child(_body_mesh)
		add_child(_cap_mesh)
		if is_pillar:
			var plinth_box := BoxMesh.new()
			plinth_box.size = Vector3(sx + 0.14, 0.24, sz + 0.14)
			_plinth_mesh = MeshInstance3D.new()
			_plinth_mesh.name = "PillarPlinth"
			_plinth_mesh.mesh = plinth_box
			_plinth_mesh.material_override = _shared_cap_mat
			_plinth_mesh.position = Vector3(0.0, 0.12, 0.0)
			add_child(_plinth_mesh)

	_body_base_x = _body_mesh.position.x
	_body_base_z = _body_mesh.position.z
	_cap_base_x = _cap_mesh.position.x
	_cap_base_z = _cap_mesh.position.z

	_col_shape = CollisionShape3D.new()
	_col_shape.name = "WallCollider"
	var box_shape := BoxShape3D.new()
	# 碰撞高度与真实墙高一致（2.6m），确保玩家炸弹跳飞过 2.6m 时可越墙而过，低于 2.6m 照常被挡
	var col_h: float = full_height - base_y
	box_shape.size = Vector3(sx, col_h, sz)
	_col_shape.shape = box_shape
	_col_shape.position = Vector3(0.0, base_y + col_h * 0.5, 0.0)
	add_child(_col_shape)


func get_body_mesh() -> MeshInstance3D:
	return _body_mesh


func get_cap_mesh() -> MeshInstance3D:
	return _cap_mesh


func get_lintel_visual() -> Node3D:
	return _visual_root


func is_broken() -> bool:
	return _is_broken


func collapse_remove() -> void:
	if _is_broken:
		return
	_is_broken = true
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_col_shape):
		_col_shape.disabled = true
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func get_world_center() -> Vector3:
	return global_position + Vector3(0.0, base_y + (full_height - base_y) * 0.5, 0.0)


func get_closest_point_to(world_point: Vector3) -> Vector3:
	# 命中判定以完整碰撞高度为准（墙板被剖面墙降矮后依然可以正常挥中/撞中）
	var half_x: float = panel_size.x * 0.5
	var half_z: float = panel_size.z * 0.5
	var cx: float = clampf(world_point.x, global_position.x - half_x, global_position.x + half_x)
	var cy: float = clampf(world_point.y, global_position.y + base_y, global_position.y + full_height)
	var cz: float = clampf(world_point.z, global_position.z - half_z, global_position.z + half_z)
	return Vector3(cx, cy, cz)


func take_hit(damage: int, hit_dir: Vector3, hit_world_pos: Vector3, from_dash: bool = false, suppress_feedback: bool = false, is_heavy: bool = false) -> bool:
	if _is_broken or damage <= 0:
		return _is_broken

	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	var dir: Vector3 = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	# 拆迁队道具：对墙板伤害 ×3
	var eff_damage: int = damage
	if RunState.build != null and RunState.build.has_item("demolition_crew"):
		eff_damage *= RunState.build.get_wall_damage_mult()
		RunState.build.notify_item_triggered("demolition_crew", hit_world_pos)

	# 混凝土承重墙对普通球棒轻击具有高抗性（单次仅刮 1 点），炸弹/重型冲击可照常重创
	if mat_type == BreakableMaterials.Type.WALL_CONCRETE and not is_heavy and eff_damage < Tuning.WALL_CONCRETE_HEAVY_THRESHOLD:
		eff_damage = mini(eff_damage, Tuning.WALL_CONCRETE_LIGHT_HIT_CAP)

	hp -= eff_damage
	damaged.emit(self, maxi(hp, 0), is_pillar)
	if hp <= 0:
		_break(dir, hit_world_pos, from_dash, suppress_feedback)
		return true

	_ensure_damage_materials()
	_register_crack_hit(hit_world_pos, dir)
	_flash_timer = Tuning.BREAKABLE_FLASH_DURATION
	_jitter_timer = 0.10
	_jitter_dir = global_basis.inverse() * dir
	_set_flash(true)
	set_process(true)

	if not suppress_feedback:
		SFX.hit(hit_sfx, HitFeel.HEAVY if is_heavy else HitFeel.tier_of(damage, max_hp, false, false), 1.0)
		if not from_dash:
			HitFeel.kick(HitFeel.HEAVY if is_heavy else HitFeel.MID, dir)
	FX.spawn_dust(hit_world_pos, -dir, Tuning.WALL_HIT_DUST_COUNT, _dust_color, Vector3(0.32, 0.38, 0.32))

	# 混凝土/砖墙/金属卷帘门/石膏板受击反馈
	if mat_type == BreakableMaterials.Type.WALL_CONCRETE:
		FX.spawn_sparks(hit_world_pos, -dir, 5, Palette.SPARK)
		for _i: int in range(3):
			FX.spawn_debris(
				hit_world_pos + Vector3(randf_range(-0.18, 0.18), randf_range(-0.2, 0.25), randf_range(-0.18, 0.18)),
				Debris3D.Kind.BRICK,
				Vector3(randf_range(0.08, 0.14), randf_range(0.06, 0.09), randf_range(0.07, 0.12)),
				HouseSkin.bit(Palette.WALL_CONCRETE) if randf() < 0.6 else HouseSkin.bit(Palette.WALL_CONCRETE_DARK, true),
				_rand_debris_vel(-dir, 0.68, 65.0),
				_rand_spin()
			)
	elif mat_type == BreakableMaterials.Type.WALL_METAL:
		_dent_metal_panel(hit_world_pos, dir)
		FX.spawn_sparks(hit_world_pos, -dir, randi_range(Tuning.METAL_HIT_SPARKS_MIN, Tuning.METAL_HIT_SPARKS_MAX), Palette.SPARK)
	elif mat_type == BreakableMaterials.Type.WALL_BRICK:
		for _i: int in range(3):
			FX.spawn_debris(
				hit_world_pos + Vector3(randf_range(-0.18, 0.18), randf_range(-0.2, 0.25), randf_range(-0.18, 0.18)),
				Debris3D.Kind.BRICK,
				Vector3(randf_range(0.08, 0.14), randf_range(0.05, 0.08), randf_range(0.07, 0.11)),
				HouseSkin.bit(Palette.WALL_BRICK) if randf() < 0.65 else HouseSkin.bit(Palette.WALL_BRICK_DARK, true),
				_rand_debris_vel(-dir, 0.65, 65.0),
				_rand_spin()
			)
	else:
		for _i: int in range(2):
			FX.spawn_debris(
				hit_world_pos + Vector3(randf_range(-0.18, 0.18), randf_range(-0.2, 0.25), randf_range(-0.18, 0.18)),
				Debris3D.Kind.PLASTER_CHUNK,
				Vector3(randf_range(0.14, 0.24), 0.045, randf_range(0.12, 0.22)),
				HouseSkin.bit(Palette.WALL_PLASTER),
				_rand_debris_vel(-dir, 0.60, 70.0),
				_rand_spin()
			)

	RunState.emit_noise(noise_hit, hit_world_pos)
	return false


func _ensure_damage_materials() -> void:
	if _unique_body_mat != null:
		return

	_unique_body_mat = _shared_body_mat.duplicate() as StandardMaterial3D
	_unique_cap_mat = _shared_cap_mat.duplicate() as StandardMaterial3D

	_crack_mat = ShaderMaterial.new()
	_crack_mat.shader = _CRACK_SHADER
	var is_brick: bool = (mat_type == BreakableMaterials.Type.WALL_BRICK)
	var is_metal: bool = (mat_type == BreakableMaterials.Type.WALL_METAL)
	var is_concrete: bool = (mat_type == BreakableMaterials.Type.WALL_CONCRETE)
	var p_mode: int = 3 if is_brick else (2 if is_metal else 0)
	_crack_mat.set_shader_parameter("pattern_mode", p_mode)
	_crack_mat.set_shader_parameter("hit_count", 0)
	_crack_mat.set_shader_parameter("damage", 0.0)
	_crack_mat.set_shader_parameter("crack_color", Palette.GLASS_HI if is_metal else Palette.OUTLINE)
	var inner_c: Color = HouseSkin.bit(Palette.WALL_CONCRETE_DUST) if is_concrete else (Palette.WALL_BRICK_MORTAR if is_brick else (Palette.UI_TEXT if is_metal else HouseSkin.bit(Palette.WALL_PLASTER_DUST)))
	_crack_mat.set_shader_parameter("inner_color", inner_c)
	_crack_mat.set_shader_parameter("has_inner_edge", not is_metal)
	_crack_mat.set_shader_parameter("inner_edge_width", 0.44 if (is_brick or is_concrete) else 0.36)
	_crack_mat.set_shader_parameter("crack_width", Tuning.METAL_SCRATCH_WIDTH if is_metal else (Tuning.WALL_CRACK_WIDTH_BRICK if (is_brick or is_concrete) else Tuning.WALL_CRACK_WIDTH_PLASTER))
	_crack_mat.set_shader_parameter("crack_scale", 5.0 if is_metal else (3.4 if is_concrete else (3.2 if is_brick else Tuning.WALL_CRACK_SCALE_PLASTER)))
	_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
	_crack_mat.set_shader_parameter("emission_strength", 0.0)
	_crack_mat.set_shader_parameter("surface_offset", Tuning.CRACK_SURFACE_OFFSET)
	_crack_mat.set_shader_parameter("use_root_inv", false)

	_crack_active_hits = 0
	_crack_hit_points.resize(_MAX_CRACK_HITS)
	_crack_hit_radii.resize(_MAX_CRACK_HITS)
	_crack_hit_dirs.resize(_MAX_CRACK_HITS)
	_crack_tweens.resize(_MAX_CRACK_HITS)
	for i: int in range(_MAX_CRACK_HITS):
		_crack_hit_points[i] = Vector3.ZERO
		_crack_hit_radii[i] = 0.0
		_crack_hit_dirs[i] = Vector3.FORWARD
		_crack_tweens[i] = null

	_crack_mat.set_shader_parameter("hit_points", _crack_hit_points)
	_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)
	_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)

	if _unique_body_mat.next_pass != null:
		_crack_mat.next_pass = _unique_body_mat.next_pass
	_unique_body_mat.next_pass = _crack_mat

	if is_instance_valid(_body_mesh):
		if _metal_array_mesh != null:
			_body_mesh.set_surface_override_material(0, _unique_body_mat)
		else:
			_body_mesh.material_override = _unique_body_mat
	if is_instance_valid(_cap_mesh):
		_cap_mesh.material_override = _unique_cap_mat


func dent_from_explosion(hit_world_pos: Vector3, world_dir: Vector3, depth_mult: float = 2.0) -> void:
	if _is_broken or mat_type != BreakableMaterials.Type.WALL_METAL:
		return
	_ensure_damage_materials()
	_dent_metal_panel(hit_world_pos, world_dir, depth_mult)


func _dent_metal_panel(hit_world_pos: Vector3, world_dir: Vector3, depth_mult: float = 1.0) -> void:
	if _metal_array_mesh == null or not is_instance_valid(_body_mesh):
		return
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(_metal_array_mesh, 0) != OK:
		return
	var local_hit: Vector3 = _body_mesh.to_local(hit_world_pos)
	var local_dir: Vector3 = (_body_mesh.global_transform.basis.inverse() * world_dir).normalized()
	var radius: float = Tuning.WALL_METAL_DENT_RADIUS * maxf(1.0, sqrt(depth_mult))
	var depth: float = Tuning.WALL_METAL_DENT_DEPTH * maxf(0.5, depth_mult)
	var changed: bool = false
	for i: int in range(mdt.get_vertex_count()):
		var v: Vector3 = mdt.get_vertex(i)
		var d: float = v.distance_to(local_hit)
		if d < radius:
			var falloff: float = 1.0 - (d / radius)
			falloff = falloff * falloff
			var new_v: Vector3 = v + local_dir * (depth * falloff)
			mdt.set_vertex(i, new_v)
			changed = true
	if changed:
		for i: int in range(mdt.get_vertex_count()):
			var faces: PackedInt32Array = mdt.get_vertex_faces(i)
			if faces.is_empty():
				continue
			var n := Vector3.ZERO
			for f: int in faces:
				n += mdt.get_face_normal(f)
			if n.length_squared() > 0.0001:
				mdt.set_vertex_normal(i, n.normalized())
		_metal_array_mesh.clear_surfaces()
		mdt.commit_to_surface(_metal_array_mesh)
		var mat_to_apply: StandardMaterial3D = _unique_body_mat if _unique_body_mat != null else _shared_body_mat
		if mat_to_apply != null:
			_body_mesh.set_surface_override_material(0, mat_to_apply)


func _register_crack_hit(hit_world_pos: Vector3, dir_xz: Vector3) -> void:
	if _crack_mat == null or not is_instance_valid(_body_mesh):
		return

	var local_hit: Vector3 = _body_mesh.to_local(hit_world_pos)
	var box: BoxMesh = _body_mesh.mesh as BoxMesh
	var half_s: Vector3 = (box.size * 0.5) if box != null else Vector3(0.5, 1.2, 0.22)
	local_hit = Vector3(
		clampf(local_hit.x, -half_s.x, half_s.x),
		clampf(local_hit.y, -half_s.y, half_s.y),
		clampf(local_hit.z, -half_s.z, half_s.z)
	)

	var max_survivable: int = maxi(max_hp - 1, 1)
	var hits_taken: int = clampi(max_hp - maxi(hp, 0), 1, max_survivable)
	var visual_damage: float = 1.0 if max_survivable == 1 else lerpf(0.32, 1.0, float(hits_taken - 1) / float(max_survivable - 1))
	var ref_extent: float = maxf(panel_size.x, maxf(panel_size.y, panel_size.z))

	var slot_idx: int = -1
	var best_dist: float = 0.35
	for i: int in range(_crack_active_hits):
		var d: float = _crack_hit_points[i].distance_to(local_hit)
		if d < best_dist:
			best_dist = d
			slot_idx = i

	var target_r: float = ref_extent * lerpf(0.28, 0.72, visual_damage)
	if slot_idx >= 0:
		_crack_hit_points[slot_idx] = _crack_hit_points[slot_idx].lerp(local_hit, 0.35)
		_crack_hit_dirs[slot_idx] = dir_xz
		target_r = minf(maxf(_crack_hit_radii[slot_idx] + ref_extent * 0.16, target_r), ref_extent * 0.95)
	elif _crack_active_hits < _MAX_CRACK_HITS:
		slot_idx = _crack_active_hits
		_crack_active_hits += 1
		_crack_hit_points[slot_idx] = local_hit
		_crack_hit_dirs[slot_idx] = dir_xz
		_crack_hit_radii[slot_idx] = 0.0
	else:
		slot_idx = 0
		_crack_hit_dirs[slot_idx] = dir_xz
		target_r = ref_extent * 0.92

	_crack_mat.set_shader_parameter("hit_count", _crack_active_hits)
	_crack_mat.set_shader_parameter("hit_points", _crack_hit_points)
	_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)
	_crack_mat.set_shader_parameter("damage", visual_damage)

	if _crack_tweens[slot_idx] != null and _crack_tweens[slot_idx].is_valid():
		_crack_tweens[slot_idx].kill()
	var start_r: float = _crack_hit_radii[slot_idx]
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_crack_radius.bind(slot_idx), start_r, target_r, Tuning.CRACK_GROW_DURATION)
	_crack_tweens[slot_idx] = tw


func _set_crack_radius(val: float, slot_idx: int) -> void:
	if _is_broken or _crack_mat == null:
		return
	_crack_hit_radii[slot_idx] = val
	_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)


func _set_flash(active: bool) -> void:
	if _unique_body_mat != null:
		_unique_body_mat.emission_enabled = active
		if active:
			_unique_body_mat.emission = Palette.UI_TEXT
			_unique_body_mat.emission_energy_multiplier = 0.22 # 整面墙刷白太刺眼，轻轻亮一下就行
	if _unique_cap_mat != null:
		_unique_cap_mat.emission_enabled = active
		if active:
			_unique_cap_mat.emission = Palette.UI_TEXT
			_unique_cap_mat.emission_energy_multiplier = 0.28


func _process(delta: float) -> void:
	var keep_active: bool = false
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_flash(false)
		else:
			keep_active = true

	if _jitter_timer > 0.0:
		_jitter_timer = maxf(0.0, _jitter_timer - delta)
		if _jitter_timer > 0.0:
			keep_active = true
			var s: float = 0.032 * (_jitter_timer / 0.10)
			# 顺着挨打的方向前后弹，不是乱抖
			var w: float = sin(_jitter_timer * 95.0) * s * 2.0
			var ox: float = _jitter_dir.x * w + randf_range(-s, s) * 0.3
			var oz: float = _jitter_dir.z * w + randf_range(-s, s) * 0.3
			if is_instance_valid(_body_mesh):
				_body_mesh.position.x = _body_base_x + ox
				_body_mesh.position.z = _body_base_z + oz
			if is_instance_valid(_cap_mesh):
				_cap_mesh.position.x = _cap_base_x + ox
				_cap_mesh.position.z = _cap_base_z + oz
		else:
			if is_instance_valid(_body_mesh):
				_body_mesh.position.x = _body_base_x
				_body_mesh.position.z = _body_base_z
			if is_instance_valid(_cap_mesh):
				_cap_mesh.position.x = _cap_base_x
				_cap_mesh.position.z = _cap_base_z

	if not keep_active:
		set_process(false)


func _break(dir: Vector3, hit_world_pos: Vector3, from_dash: bool, suppress_feedback: bool = false) -> void:
	_is_broken = true
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_col_shape):
		_col_shape.disabled = true
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()

	var center_pos: Vector3 = get_world_center()
	var speed_boost: float = 1.38 if from_dash else 1.0

	if not is_lintel:
		FX.spawn_debris_mark(global_position, Vector2(panel_size.x, panel_size.z), false)

	if mat_type == BreakableMaterials.Type.WALL_CONCRETE:
		var c_cnt: int = randi_range(Tuning.WALL_CONCRETE_DEBRIS_MIN, Tuning.WALL_CONCRETE_DEBRIS_MAX)
		for i: int in range(c_cnt):
			var off := Vector3(
				randf_range(-panel_size.x * 0.45, panel_size.x * 0.45),
				randf_range(-panel_size.y * 0.42, panel_size.y * 0.42),
				randf_range(-panel_size.z * 0.45, panel_size.z * 0.45)
			)
			var ccol: Color = HouseSkin.bit(Palette.WALL_CONCRETE) if (i % 3 != 0) else HouseSkin.bit(Palette.WALL_CONCRETE_DARK, true)
			FX.spawn_debris(
				center_pos + off,
				Debris3D.Kind.BRICK,
				Vector3(randf_range(0.24, 0.40), randf_range(0.12, 0.22), randf_range(0.18, 0.30)),
				ccol,
				_rand_debris_vel(dir, 1.02 * speed_boost, 72.0),
				_rand_spin() * 1.1
			)
		FX.spawn_sparks(center_pos, dir, 14, Palette.SPARK)
		FX.spawn_dust(center_pos, dir, Tuning.WALL_BREAK_DUST_COUNT + 4, HouseSkin.bit(Palette.WALL_CONCRETE_DUST), Vector3(panel_size.x * 0.5, panel_size.y * 0.45, panel_size.z * 0.5))
	elif mat_type == BreakableMaterials.Type.WALL_METAL:
		for i: int in range(8):
			var off := Vector3(
				randf_range(-panel_size.x * 0.45, panel_size.x * 0.45),
				randf_range(-panel_size.y * 0.42, panel_size.y * 0.42),
				randf_range(-panel_size.z * 0.45, panel_size.z * 0.45)
			)
			FX.spawn_debris(
				center_pos + off,
				Debris3D.Kind.PLASTER_CHUNK,
				Vector3(randf_range(0.36, 0.62), 0.06, randf_range(0.28, 0.46)),
				HouseSkin.bit(Palette.WALL_METAL) if i % 2 == 0 else HouseSkin.bit(Palette.WALL_METAL_DARK, true),
				_rand_debris_vel(dir, 1.12 * speed_boost, 72.0),
				_rand_spin() * 1.15
			)
		for _s: int in range(8):
			FX.spawn_debris(
				center_pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.6, 0.6), randf_range(-0.2, 0.2)),
				Debris3D.Kind.METAL_SCREW,
				Vector3(0.06, 0.12, 0.06),
				Palette.METAL_DARK,
				_rand_debris_vel(dir, 1.2 * speed_boost, 120.0),
				_rand_spin() * 1.4
			)
		FX.spawn_sparks(center_pos, dir, 26, Palette.SPARK)
		FX.spawn_dust(center_pos, dir, Tuning.WALL_BREAK_DUST_COUNT, Palette.METAL, Vector3(panel_size.x * 0.45, panel_size.y * 0.4, panel_size.z * 0.45))
	elif mat_type == BreakableMaterials.Type.WALL_BRICK:
		var brick_cnt: int = randi_range(Tuning.WALL_BRICK_DEBRIS_MIN, Tuning.WALL_BRICK_DEBRIS_MAX)
		for i: int in range(brick_cnt):
			var off := Vector3(
				randf_range(-panel_size.x * 0.45, panel_size.x * 0.45),
				randf_range(-panel_size.y * 0.42, panel_size.y * 0.42),
				randf_range(-panel_size.z * 0.45, panel_size.z * 0.45)
			)
			var bcol: Color = HouseSkin.bit(Palette.WALL_BRICK) if (i % 3 != 0) else HouseSkin.bit(Palette.WALL_BRICK_DARK, true)
			FX.spawn_debris(
				center_pos + off,
				Debris3D.Kind.BRICK,
				Vector3(randf_range(0.20, 0.28), randf_range(0.09, 0.13), randf_range(0.11, 0.15)),
				bcol,
				_rand_debris_vel(dir, 1.05 * speed_boost, 68.0),
				_rand_spin() * 1.15
			)
		FX.spawn_dust(center_pos, dir, Tuning.WALL_BREAK_DUST_COUNT, HouseSkin.bit(Palette.WALL_BRICK_DUST), Vector3(panel_size.x * 0.48, panel_size.y * 0.42, panel_size.z * 0.48))
	else:
		var chunk_cnt: int = randi_range(Tuning.WALL_PLASTER_DEBRIS_MIN, Tuning.WALL_PLASTER_DEBRIS_MAX)
		for i: int in range(chunk_cnt):
			var off := Vector3(
				randf_range(-panel_size.x * 0.45, panel_size.x * 0.45),
				randf_range(-panel_size.y * 0.42, panel_size.y * 0.42),
				randf_range(-panel_size.z * 0.42, panel_size.z * 0.42)
			)
			var pcol: Color = HouseSkin.bit(Palette.WALL_PLASTER) if (i % 3 != 0) else HouseSkin.bit(Palette.WALL_PLASTER_TOP, true)
			FX.spawn_debris(
				center_pos + off,
				Debris3D.Kind.PLASTER_CHUNK,
				Vector3(randf_range(0.32, 0.56), randf_range(0.05, 0.09), randf_range(0.28, 0.48)),
				pcol,
				_rand_debris_vel(dir, 1.15 * speed_boost, 64.0),
				_rand_spin()
			)
		FX.spawn_dust(center_pos, dir, Tuning.WALL_BREAK_DUST_COUNT, HouseSkin.bit(Palette.WALL_PLASTER_DUST), Vector3(panel_size.x * 0.48, panel_size.y * 0.42, panel_size.z * 0.48))

	if not suppress_feedback:
		SFX.play(break_sfx)
		FX.trigger_hitstop(Tuning.HITSTOP_DASH_HIT_DURATION if from_dash else Tuning.HITSTOP_BREAK_DURATION * 0.72)
		FX.add_trauma(Tuning.SHAKE_TRAUMA_BREAK * (0.85 if mat_type == BreakableMaterials.Type.WALL_PLASTER else 1.1))
		FX.add_camera_push(dir, Tuning.CAMERA_BREAK_PUSH)
	RunState.emit_noise(noise_break, center_pos)
	RunState.record_item_broken(false, center_pos)

	# 碎钞机道具：每碎一块墙板额外 +该墙板破坏损失的 15%
	var reward_coins: int = break_coins
	if RunState.build != null and RunState.build.has_item("cash_shredder"):
		reward_coins += maxi(1, int(roundf(float(break_coins) * Tuning.ITEM_CASH_SHREDDER_RATIO)))
		RunState.build.notify_item_triggered("cash_shredder", center_pos)
	FX.register_hit_reward(reward_coins, hit_world_pos + Vector3(0.0, 0.25, 0.0), true, false)

	# 墙板破碎按概率掉落 0 愚者卡牌碎片
	var shard_mult: float = RunState.build.get_shard_drop_rate_mult() if RunState.build != null else 1.0
	var shard_chance: float = Tuning.SHARD_DROP_CHANCE_WALL * shard_mult
	var shard_cnt: int = int(floorf(shard_chance))
	if randf() < (shard_chance - float(shard_cnt)):
		shard_cnt += 1
	for _sc: int in range(shard_cnt):
		var s_ang: float = atan2(dir.z, dir.x) + deg_to_rad(randf_range(-110.0, 110.0))
		var s_vel := Vector3(cos(s_ang) * randf_range(2.2, 4.0), randf_range(3.0, 4.4), sin(s_ang) * randf_range(2.2, 4.0))
		FX.spawn_card_shard(center_pos, ArcanaDefs.FOOL, s_vel)

	if is_instance_valid(ArcanaRuntime.current):
		ArcanaRuntime.current.on_wall_broken(center_pos)
	broken.emit(self, dir, from_dash)
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func _rand_debris_vel(base_dir: Vector3, speed_mult: float = 1.0, spread_deg: float = 62.0) -> Vector3:
	var base_ang: float = atan2(base_dir.z, base_dir.x)
	var ang: float = base_ang + deg_to_rad(randf_range(-spread_deg, spread_deg))
	var spd: float = randf_range(Tuning.DEBRIS_SPEED_MIN, Tuning.DEBRIS_SPEED_MAX) * speed_mult
	var vy: float = randf_range(Tuning.DEBRIS_UP_SPEED_MIN, Tuning.DEBRIS_UP_SPEED_MAX) * minf(speed_mult, 1.25)
	return Vector3(cos(ang) * spd, vy, sin(ang) * spd)


func _rand_spin() -> Vector3:
	var m: float = Tuning.DEBRIS_SPIN_MAX
	return Vector3(randf_range(-m, m), randf_range(-m, m), randf_range(-m, m))

class_name PoliceProjectile
extends Node3D

# 敌方可见慢速弹、巡警电击网与坦克炮弹（均支持弹反 / 完美弹反）：
# - KIND_BULLET：特警步枪弹 / 直升机机枪弹，12 m/s，带发光尾迹；弹反后变金、速度 ×1.8、穿透多目标
# - KIND_SHELL：装甲车炮弹，14 m/s，落地半径 2.5m 爆炸；同样可弹反打回装甲车（-35）
# - KIND_NET：巡警电击网（宽 1.2m，11 m/s），命中扣血并禁用冲刺 2.0s + 减速 40%；可近战弹反

const KIND_BULLET: int = 0
const KIND_SHELL: int = 1
const KIND_NET: int = 2

var kind: int = KIND_BULLET
var velocity: Vector3 = Vector3.ZERO
var parried: bool = false
var perfect_parry: bool = false
var source_is_heli: bool = false
var source_is_mech: bool = false
var source_is_sniper: bool = false
var custom_damage: int = -1
var custom_blast_radius: float = -1.0
var is_arc_missile: bool = false
var _arc_start: Vector3 = Vector3.ZERO
var _arc_ctrl: Vector3 = Vector3.ZERO
var _arc_duration: float = 1.2
var _arc_elapsed: float = 0.0
var shooter_id: int = 0

var target_pos: Vector3 = Vector3.ZERO
var has_target_pos: bool = false
var warning_ring: Node3D = null

var _age: float = 0.0
var _max_lifetime: float = 3.2
var _traveled: float = 0.0
var _whiz_played: bool = false
var _consumed: bool = false
var _trail_fx_timer: float = 0.0
var _hit_ids: Dictionary = {}
var _aimed_at_heli: bool = false

var _core_mesh: MeshInstance3D = null
var _core_mat: StandardMaterial3D = null
var _tail_mesh: MeshInstance3D = null
var _tail_mat: StandardMaterial3D = null
var _net_mesh_root: Node3D = null
var _net_bar_mats: Array[StandardMaterial3D] = []
var _glow_light: OmniLight3D = null
var _built: bool = false


func _ready() -> void:
	add_to_group(&"projectiles")
	if not _built:
		_build_visuals()


func _exit_tree() -> void:
	_clear_warning_ring()


func setup_bullet(
	start_pos: Vector3,
	dir_3d: Vector3,
	p_speed: float,
	p_shooter: Node = null,
	p_from_heli: bool = false
) -> void:
	kind = KIND_BULLET
	parried = false
	perfect_parry = false
	source_is_heli = p_from_heli
	source_is_mech = false
	custom_damage = -1
	custom_blast_radius = -1.0
	is_arc_missile = false
	shooter_id = p_shooter.get_instance_id() if is_instance_valid(p_shooter) else 0
	has_target_pos = false
	_max_lifetime = Tuning.BULLET_LIFETIME
	_age = 0.0
	_traveled = 0.0
	_hit_ids.clear()

	var d: Vector3 = dir_3d.normalized() if dir_3d.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	velocity = d * maxf(p_speed, 1.0)
	global_position = start_pos
	if not _built:
		_build_visuals()
	_apply_visual_style()
	_orient_along_velocity()


func setup_mech_bullet(
	start_pos: Vector3,
	dir_3d: Vector3,
	p_speed: float,
	p_damage: int,
	p_shooter: Node = null
) -> void:
	setup_bullet(start_pos, dir_3d, p_speed, p_shooter, false)
	source_is_mech = true
	custom_damage = maxi(1, p_damage)
	_max_lifetime = 2.0


func setup_sniper_bullet(
	start_pos: Vector3,
	dir_3d: Vector3,
	p_speed: float,
	p_damage: int,
	p_shooter: Node = null
) -> void:
	setup_bullet(start_pos, dir_3d, p_speed, p_shooter, false)
	source_is_sniper = true
	custom_damage = maxi(1, p_damage)
	_max_lifetime = 2.5
	if _core_mesh != null:
		_core_mesh.scale = Vector3(0.95, 0.95, 2.2)
	if _tail_mesh != null:
		_tail_mesh.scale = Vector3(0.65, 2.2, 0.65)
	if _core_mat != null:
		_core_mat.albedo_color = Color(1.0, 0.16, 0.16)
		_core_mat.emission = Color(1.0, 0.12, 0.12)
		_core_mat.emission_energy_multiplier = 7.5


func setup_mech_missile(
	start_pos: Vector3,
	p_target_pos: Vector3,
	p_flight_sec: float,
	p_blast_radius: float,
	p_damage: int,
	p_shooter: Node = null,
	p_warning_ring: Node3D = null
) -> void:
	kind = KIND_SHELL
	parried = false
	perfect_parry = false
	source_is_heli = false
	source_is_mech = true
	custom_damage = maxi(1, p_damage)
	custom_blast_radius = maxf(p_blast_radius, 0.8)
	is_arc_missile = true
	_arc_start = start_pos
	_arc_duration = maxf(p_flight_sec, 0.35)
	_arc_elapsed = 0.0
	var mid_xz: Vector3 = (start_pos + p_target_pos) * 0.5
	_arc_ctrl = Vector3(mid_xz.x, maxf(start_pos.y, p_target_pos.y) + 6.5, mid_xz.z)
	shooter_id = p_shooter.get_instance_id() if is_instance_valid(p_shooter) else 0
	target_pos = p_target_pos
	has_target_pos = true
	warning_ring = p_warning_ring
	_max_lifetime = _arc_duration + 0.8
	_age = 0.0
	_traveled = 0.0
	_hit_ids.clear()

	var init_dir: Vector3 = (_arc_ctrl - _arc_start).normalized()
	velocity = init_dir * maxf(Tuning.TANK_SHELL_SPEED, 12.0)
	global_position = start_pos
	if not _built:
		_build_visuals()
	_apply_visual_style()
	_orient_along_velocity()


func setup_shell(
	start_pos: Vector3,
	p_target_pos: Vector3,
	p_speed: float,
	p_shooter: Node = null,
	p_warning_ring: Node3D = null
) -> void:
	kind = KIND_SHELL
	parried = false
	perfect_parry = false
	source_is_heli = false
	shooter_id = p_shooter.get_instance_id() if is_instance_valid(p_shooter) else 0
	target_pos = p_target_pos
	has_target_pos = true
	warning_ring = p_warning_ring
	_max_lifetime = 4.5
	_age = 0.0
	_traveled = 0.0
	_hit_ids.clear()

	var to_t: Vector3 = target_pos - start_pos
	var d: Vector3 = to_t.normalized() if to_t.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	velocity = d * maxf(p_speed, 2.0)
	global_position = start_pos
	if not _built:
		_build_visuals()
	_apply_visual_style()
	_orient_along_velocity()


func setup_net(
	start_pos: Vector3,
	dir_xz: Vector3,
	p_speed: float,
	p_shooter: Node = null
) -> void:
	kind = KIND_NET
	parried = false
	perfect_parry = false
	source_is_heli = false
	shooter_id = p_shooter.get_instance_id() if is_instance_valid(p_shooter) else 0
	has_target_pos = false
	_max_lifetime = Tuning.PATROL_NET_LIFETIME
	_age = 0.0
	_traveled = 0.0
	_hit_ids.clear()

	var d := Vector3(dir_xz.x, 0.0, dir_xz.z)
	d = d.normalized() if d.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	velocity = d * maxf(p_speed, 2.0)
	global_position = start_pos
	if not _built:
		_build_visuals()
	_apply_visual_style()
	_orient_along_velocity()


func is_parried() -> bool:
	return parried


func is_shell() -> bool:
	return kind == KIND_SHELL


func is_net() -> bool:
	return kind == KIND_NET


func get_shell_impact_time_left() -> float:
	if kind != KIND_SHELL or parried or _consumed or not has_target_pos:
		return -1.0
	if is_arc_missile:
		return maxf(0.0, _arc_duration - _arc_elapsed)
	var spd: float = maxf(velocity.length(), 1.0)
	return global_position.distance_to(target_pos) / spd


func parry(aim_dir_xz: Vector3, _aim_world_pos: Vector3, is_perfect: bool, _player_node: Node3D = null) -> void:
	if parried or _consumed:
		return
	parried = true
	perfect_parry = is_perfect
	_age = 0.0
	_max_lifetime = Tuning.BULLET_LIFETIME
	_hit_ids.clear()
	_aimed_at_heli = false
	has_target_pos = false
	is_arc_missile = false
	_clear_warning_ring()

	var dir_xz := Vector3(aim_dir_xz.x, 0.0, aim_dir_xz.z)
	if dir_xz.length_squared() < 0.0001:
		dir_xz = Vector3(-velocity.x, 0.0, -velocity.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	var reflect_dir: Vector3 = dir_xz

	# 若玩家瞄准方向指向空中直升机（或来自直升机的子弹且大致朝直升机挥回），自动抬高弹道击中 5m 高处的直升机
	var best_heli: Node3D = null
	var best_heli_ang: float = deg_to_rad(42.0 if source_is_heli else 24.0)
	if is_inside_tree():
		for h_node: Node in get_tree().get_nodes_in_group(&"helicopters"):
			if not is_instance_valid(h_node) or not (h_node is Node3D):
				continue
			if h_node.has_method("is_destroyed") and bool(h_node.call("is_destroyed")):
				continue
			var h3d: Node3D = h_node as Node3D
			var to_h_xz := Vector3(h3d.global_position.x - global_position.x, 0.0, h3d.global_position.z - global_position.z)
			if to_h_xz.length_squared() < 0.04:
				best_heli = h3d
				best_heli_ang = 0.0
				break
			var ang_h: float = dir_xz.angle_to(to_h_xz.normalized())
			if ang_h < best_heli_ang:
				best_heli_ang = ang_h
				best_heli = h3d

	if best_heli != null:
		var to_heli_3d: Vector3 = best_heli.global_position - global_position
		if to_heli_3d.length_squared() > 0.01:
			reflect_dir = to_heli_3d.normalized()
			_aimed_at_heli = true
	elif kind == KIND_SHELL and is_inside_tree():
		# 弹反坦克炮弹或机甲导弹时，若朝向装甲车/警用机甲方向内则微调高度精准命中本体
		var best_heavy: Node3D = null
		var best_heavy_y: float = 1.1
		var best_heavy_ang: float = deg_to_rad(42.0 if source_is_mech else 28.0)
		for t_node: Node in get_tree().get_nodes_in_group(&"tanks"):
			if not is_instance_valid(t_node) or not (t_node is Node3D):
				continue
			if t_node.has_method("is_destroyed") and bool(t_node.call("is_destroyed")):
				continue
			var t3d: Node3D = t_node as Node3D
			var to_t_xz := Vector3(t3d.global_position.x - global_position.x, 0.0, t3d.global_position.z - global_position.z)
			if to_t_xz.length_squared() > 0.04:
				var ang_t: float = dir_xz.angle_to(to_t_xz.normalized())
				if ang_t < best_heavy_ang:
					best_heavy_ang = ang_t
					best_heavy = t3d
					best_heavy_y = 1.1
		for mc_node: Node in get_tree().get_nodes_in_group(&"police_mechs"):
			if not is_instance_valid(mc_node) or not (mc_node is Node3D):
				continue
			if mc_node.has_method("is_defeated") and bool(mc_node.call("is_defeated")):
				continue
			var mc3d: Node3D = mc_node as Node3D
			var to_m_xz := Vector3(mc3d.global_position.x - global_position.x, 0.0, mc3d.global_position.z - global_position.z)
			if to_m_xz.length_squared() > 0.04:
				var ang_m: float = dir_xz.angle_to(to_m_xz.normalized())
				if ang_m < best_heavy_ang:
					best_heavy_ang = ang_m
					best_heavy = mc3d
					best_heavy_y = 2.2
		if best_heavy != null:
			var to_h3d: Vector3 = (best_heavy.global_position + Vector3(0.0, best_heavy_y, 0.0)) - global_position
			if to_h3d.length_squared() > 0.01:
				reflect_dir = to_h3d.normalized()
	else:
		# 普通弹反子弹保持在胸口水平面，方便穿透沿途多个警察和家具
		global_position.y = clampf(global_position.y, 0.95, 1.25)

	var base_spd: float = Tuning.TANK_SHELL_SPEED if kind == KIND_SHELL else (Tuning.PATROL_NET_SPEED if kind == KIND_NET else Tuning.BULLET_SPEED)
	velocity = reflect_dir * (base_spd * Tuning.PARRY_SPEED_MULT)
	_apply_visual_style()
	_orient_along_velocity()


func _build_visuals() -> void:
	_built = true

	_core_mesh = MeshInstance3D.new()
	_core_mesh.name = "CoreMesh"
	_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	sph.radial_segments = 12
	sph.rings = 6
	_core_mesh.mesh = sph

	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.emission_enabled = true
	_core_mat.albedo_color = Palette.BULLET_ENEMY
	_core_mat.emission = Palette.BULLET_ENEMY
	_core_mat.emission_energy_multiplier = 4.5
	_core_mesh.material_override = _core_mat
	add_child(_core_mesh)

	# 拖尾光锥（沿本地 +Z 拖在弹头后方，配合 -Z 朝向飞行）
	_tail_mesh = MeshInstance3D.new()
	_tail_mesh.name = "TrailMesh"
	_tail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.015
	cyl.bottom_radius = 0.11
	cyl.height = 1.05
	cyl.radial_segments = 8
	_tail_mesh.mesh = cyl
	_tail_mesh.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_tail_mesh.position = Vector3(0.0, 0.0, 0.56)

	_tail_mat = StandardMaterial3D.new()
	_tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tail_mat.emission_enabled = true
	_tail_mat.albedo_color = Color(Palette.BULLET_ENEMY_TRAIL.r, Palette.BULLET_ENEMY_TRAIL.g, Palette.BULLET_ENEMY_TRAIL.b, 0.78)
	_tail_mat.emission = Palette.BULLET_ENEMY_TRAIL
	_tail_mat.emission_energy_multiplier = 3.2
	_tail_mesh.material_override = _tail_mat
	add_child(_tail_mesh)

	_glow_light = OmniLight3D.new()
	_glow_light.name = "GlowLight"
	_glow_light.omni_range = 3.2
	_glow_light.light_energy = 1.8
	_glow_light.shadow_enabled = false
	_glow_light.light_color = Palette.BULLET_ENEMY
	add_child(_glow_light)

	# 巡警电击网宽幅网格体（沿 X 方向张开 1.2m）
	_net_mesh_root = Node3D.new()
	_net_mesh_root.name = "ElectricNetRoot"
	_net_mesh_root.visible = false
	add_child(_net_mesh_root)
	_net_bar_mats.clear()

	var net_w: float = Tuning.PATROL_NET_WIDTH
	var wire_mat := StandardMaterial3D.new()
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wire_mat.emission_enabled = true
	wire_mat.albedo_color = Palette.NET_LASER_GREEN
	wire_mat.emission = Palette.NET_LASER_GREEN
	wire_mat.emission_energy_multiplier = 4.6
	_net_bar_mats.append(wire_mat)

	var node_mat := StandardMaterial3D.new()
	node_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node_mat.emission_enabled = true
	node_mat.albedo_color = Palette.NET_ELECTRIC_CORE
	node_mat.emission = Palette.NET_ELECTRIC_CORE
	node_mat.emission_energy_multiplier = 5.4
	_net_bar_mats.append(node_mat)

	# 3 条横向弧形网丝
	for hi: int in range(3):
		var y_off: float = (float(hi) - 1.0) * 0.22
		var bar := MeshInstance3D.new()
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bm := BoxMesh.new()
		bm.size = Vector3(net_w, 0.045, 0.055)
		bar.mesh = bm
		bar.position = Vector3(0.0, y_off, 0.0)
		bar.material_override = wire_mat
		_net_mesh_root.add_child(bar)

	# 5 条纵向网格线
	for vi: int in range(5):
		var x_off: float = lerpf(-net_w * 0.5, net_w * 0.5, float(vi) / 4.0)
		var vbar := MeshInstance3D.new()
		vbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var vm := BoxMesh.new()
		vm.size = Vector3(0.045, 0.52, 0.055)
		vbar.mesh = vm
		vbar.position = Vector3(x_off, 0.0, 0.04 * absf(x_off))
		vbar.material_override = wire_mat
		_net_mesh_root.add_child(vbar)

	# 四个配重发射锚球
	var anchor_sph := SphereMesh.new()
	anchor_sph.radius = 0.085
	anchor_sph.height = 0.17
	anchor_sph.radial_segments = 8
	anchor_sph.rings = 4
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var anc := MeshInstance3D.new()
			anc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			anc.mesh = anchor_sph
			anc.position = Vector3(sx * net_w * 0.5, sy * 0.24, 0.06)
			anc.material_override = node_mat
			_net_mesh_root.add_child(anc)


func _apply_visual_style() -> void:
	if _core_mesh == null or _core_mat == null or _tail_mesh == null or _tail_mat == null:
		return

	if kind == KIND_NET:
		_core_mesh.visible = false
		_tail_mesh.visible = false
		if _net_mesh_root != null:
			_net_mesh_root.visible = true
			var sc: float = 1.15 if parried else 1.0
			_net_mesh_root.scale = Vector3(sc, sc, sc)
		var main_col: Color = (Palette.PARRY_PERFECT_GOLD if perfect_parry else Palette.PARRY_GOLD) if parried else Palette.NET_LASER_GREEN
		var core_col: Color = Palette.PARRY_PERFECT_GOLD if parried else Palette.NET_ELECTRIC_CORE
		if _net_bar_mats.size() >= 2:
			_net_bar_mats[0].albedo_color = main_col
			_net_bar_mats[0].emission = main_col
			_net_bar_mats[0].emission_energy_multiplier = 5.6 if parried else 4.6
			_net_bar_mats[1].albedo_color = core_col
			_net_bar_mats[1].emission = core_col
			_net_bar_mats[1].emission_energy_multiplier = 6.2 if parried else 5.2
		if _glow_light != null:
			_glow_light.light_color = main_col
			_glow_light.light_energy = 2.6 if parried else 2.2
			_glow_light.omni_range = 4.2
		return

	_core_mesh.visible = true
	_tail_mesh.visible = true
	if _net_mesh_root != null:
		_net_mesh_root.visible = false

	var core_sc: float = 1.85 if kind == KIND_SHELL else 1.0
	var tail_sc_z: float = 1.45 if kind == KIND_SHELL else 1.0
	if parried:
		core_sc *= 1.35 if perfect_parry else 1.18
		tail_sc_z *= 1.75 if perfect_parry else 1.45

	_core_mesh.scale = Vector3(core_sc, core_sc, core_sc * 1.25)
	_tail_mesh.scale = Vector3(core_sc * 0.92, tail_sc_z, core_sc * 0.92)
	_tail_mesh.position = Vector3(0.0, 0.0, 0.56 * tail_sc_z)

	if parried:
		var main_col: Color = Palette.PARRY_PERFECT_GOLD if perfect_parry else Palette.PARRY_GOLD
		_core_mat.albedo_color = main_col
		_core_mat.emission = main_col
		_core_mat.emission_energy_multiplier = 6.2 if perfect_parry else 5.2
		_tail_mat.albedo_color = Color(Palette.PARRY_GOLD.r, Palette.PARRY_GOLD.g, Palette.PARRY_GOLD.b, 0.88)
		_tail_mat.emission = Palette.PARRY_GOLD
		_tail_mat.emission_energy_multiplier = 4.6
		if _glow_light != null:
			_glow_light.light_color = Palette.PARRY_GOLD
			_glow_light.light_energy = 3.2 if perfect_parry else 2.4
			_glow_light.omni_range = 4.6
	elif kind == KIND_SHELL:
		_core_mat.albedo_color = Palette.TANK_SHELL_CORE
		_core_mat.emission = Palette.TANK_SHELL_CORE
		_core_mat.emission_energy_multiplier = 5.4
		_tail_mat.albedo_color = Color(Palette.EXPLOSION_FIRE.r, Palette.EXPLOSION_FIRE.g, Palette.EXPLOSION_FIRE.b, 0.84)
		_tail_mat.emission = Palette.EXPLOSION_FIRE
		_tail_mat.emission_energy_multiplier = 3.8
		if _glow_light != null:
			_glow_light.light_color = Palette.EXPLOSION_FIRE
			_glow_light.light_energy = 2.8
			_glow_light.omni_range = 4.2
	else:
		_core_mat.albedo_color = Palette.BULLET_ENEMY
		_core_mat.emission = Palette.BULLET_ENEMY
		_core_mat.emission_energy_multiplier = 4.6
		_tail_mat.albedo_color = Color(Palette.BULLET_ENEMY_TRAIL.r, Palette.BULLET_ENEMY_TRAIL.g, Palette.BULLET_ENEMY_TRAIL.b, 0.78)
		_tail_mat.emission = Palette.BULLET_ENEMY_TRAIL
		_tail_mat.emission_energy_multiplier = 3.2
		if _glow_light != null:
			_glow_light.light_color = Palette.BULLET_ENEMY
			_glow_light.light_energy = 1.8
			_glow_light.omni_range = 3.2


func _orient_along_velocity() -> void:
	if not is_inside_tree() or velocity.length_squared() < 0.0001:
		return
	var fwd: Vector3 = velocity.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.96 else Vector3.FORWARD
	look_at(global_position + fwd, up_ref)


func _clear_warning_ring() -> void:
	if is_instance_valid(warning_ring):
		warning_ring.queue_free()
	warning_ring = null


func _physics_process(delta: float) -> void:
	var milk_boss := get_tree().get_first_node_in_group("nailong_boss")
	if is_instance_valid(milk_boss) and milk_boss.get("form") == 1:
		delta *= Tuning.NAILONG_CALM_MULT
	if _consumed or RunState.run_ended:
		if RunState.run_ended and not _consumed:
			_consumed = true
			_clear_warning_ring()
			queue_free()
		return

	_age += delta
	if _age >= _max_lifetime:
		if kind == KIND_SHELL and not parried:
			_detonate_shell(global_position, false)
		else:
			_consumed = true
			_clear_warning_ring()
			queue_free()
		return

	var prev_pos: Vector3 = global_position
	var next_pos: Vector3
	var step_len: float = 0.0
	if is_arc_missile and not parried:
		_arc_elapsed += delta
		var u: float = clampf(_arc_elapsed / maxf(_arc_duration, 0.1), 0.0, 1.0)
		var inv_u: float = 1.0 - u
		next_pos = inv_u * inv_u * _arc_start + 2.0 * inv_u * u * _arc_ctrl + u * u * target_pos
		var step_v: Vector3 = next_pos - prev_pos
		step_len = step_v.length()
		if delta > 0.0001 and step_len > 0.0001:
			velocity = step_v / delta
		_traveled += step_len
	else:
		var step_vec: Vector3 = velocity * delta
		step_len = step_vec.length()
		next_pos = prev_pos + step_vec
		_traveled += step_len

	_trail_fx_timer -= delta
	if _trail_fx_timer <= 0.0:
		if parried:
			_trail_fx_timer = 0.045
			FX.spawn_sparks(global_position, -velocity.normalized(), 3, Palette.PARRY_GOLD)
		elif kind == KIND_SHELL:
			_trail_fx_timer = 0.055
			FX.spawn_smoke(global_position, 2)

	if parried:
		_step_parried(prev_pos, next_pos)
	else:
		_step_enemy(prev_pos, next_pos)

	if not _consumed:
		global_position = next_pos
		_orient_along_velocity()
		if absf(global_position.x) > Tuning.CITY_HALF_WIDTH + 4.0 or absf(global_position.z) > Tuning.CITY_HALF_DEPTH + 4.0 or global_position.y < -0.6 or global_position.y > 16.0:
			if kind == KIND_SHELL and not parried:
				_detonate_shell(global_position, false)
			else:
				_consumed = true
				_clear_warning_ring()
				queue_free()


func _step_enemy(prev_pos: Vector3, next_pos: Vector3) -> void:
	var dir_xz := Vector3(velocity.x, 0.0, velocity.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)

	# 0.5 幻影 T2 替身草人吸引弹丸拦截
	for dec_v: Variant in get_tree().get_nodes_in_group(&"dodge_decoys"):
		if not is_instance_valid(dec_v) or not (dec_v is Node3D):
			continue
		if dec_v.has_method("is_exploded") and bool(dec_v.call("is_exploded")):
			continue
		var dec3d: Node3D = dec_v as Node3D
		var d_center: Vector3 = dec3d.global_position + Vector3(0.0, 0.95, 0.0)
		var seg_d: Vector3 = _closest_point_on_seg(d_center, prev_pos, next_pos)
		var d_xz_dec: float = Vector2(seg_d.x - d_center.x, seg_d.z - d_center.z).length()
		var dy_dec: float = absf(seg_d.y - d_center.y)
		var dec_hit_r: float = (Tuning.PATROL_NET_WIDTH * 0.5 + 0.55) if kind == KIND_NET else 0.65
		if d_xz_dec <= dec_hit_r and dy_dec <= 1.25:
			if dec3d.has_method("take_damage"):
				var dec_dmg: int = Tuning.PATROL_NET_DAMAGE if kind == KIND_NET else Tuning.SWAT_BULLET_DAMAGE
				dec3d.call("take_damage", dec_dmg)
			FX.spawn_sparks(seg_d, -dir_xz, 10, Palette.NET_LASER_GREEN if kind == KIND_NET else Palette.DODGE_DECOY_CYAN)
			if kind == KIND_SHELL:
				_detonate_shell(seg_d, false)
			else:
				_consumed = true
				queue_free()
			return

	# 1. 子弹贴近玩家耳边时播放“嗖”声
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	for pl_node: Node in players:
		if not is_instance_valid(pl_node) or not (pl_node is Node3D):
			continue
		var pl: Node3D = pl_node as Node3D
		if pl.has_method("is_driving") and bool(pl.call("is_driving")):
			if pl.has_method("get_driven_vehicle"):
				var car_v: Variant = pl.call("get_driven_vehicle")
				if is_instance_valid(car_v) and car_v is Node3D:
					var car3d: Node3D = car_v as Node3D
					var seg_c: Vector3 = _closest_point_on_seg(car3d.global_position, prev_pos, next_pos)
					var surf_c: Vector3 = car3d.call("get_closest_point_to", seg_c) as Vector3 if car3d.has_method("get_closest_point_to") else car3d.global_position
					var d_car_xz: float = Vector2(seg_c.x - surf_c.x, seg_c.z - surf_c.z).length()
					if d_car_xz <= 0.45 and absf(seg_c.y - surf_c.y) <= 1.25:
						if kind == KIND_SHELL:
							_detonate_shell(seg_c, false)
							return
						var dmg_mult_c: float = (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * Investigation.get_police_damage_mult()
						var dmg_c: int = maxi(1, int(roundf(float(Tuning.PATROL_NET_DAMAGE if kind == KIND_NET else Tuning.SWAT_BULLET_DAMAGE) * dmg_mult_c)))
						pl.call("take_damage", dmg_c, prev_pos, 0.0, 0.0, 1.0, true, "swat_bullet")
						FX.spawn_sparks(surf_c, -dir_xz, 12, Palette.BULLET_ENEMY)
						_consumed = true
						queue_free()
						return
			continue
		var p_center: Vector3 = pl.global_position + Vector3(0.0, 0.95, 0.0)
		var seg_pt: Vector3 = _closest_point_on_seg(p_center, prev_pos, next_pos)
		var d_xz: float = Vector2(seg_pt.x - p_center.x, seg_pt.z - p_center.z).length()
		var dy: float = absf(seg_pt.y - p_center.y)

		if not _whiz_played and d_xz <= 2.6 and dy <= 1.6:
			_whiz_played = true
			SFX.play("bullet_whiz", -2.5)

		if kind == KIND_BULLET:
			if d_xz <= Tuning.PLAYER_RADIUS + 0.24 and dy <= 1.05:
				if pl.has_method("take_damage"):
					var dmg_mult: float = (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * Investigation.get_police_damage_mult()
					var base_b_dmg: int = custom_damage if custom_damage > 0 else Tuning.SWAT_BULLET_DAMAGE
					var final_dmg: int = maxi(1, int(roundf(float(base_b_dmg) * (1.0 if source_is_mech else dmg_mult))))
					var src_k: String = "mech_gun" if source_is_mech else ("sniper_bullet" if source_is_sniper else ("heli_bullet" if source_is_heli else "swat_bullet"))
					pl.call("take_damage", final_dmg, prev_pos, 0.0, 0.0, 1.0, true, src_k)
				FX.spawn_sparks(seg_pt, -dir_xz, 10, Palette.BULLET_ENEMY)
				_consumed = true
				queue_free()
				return
		elif kind == KIND_NET:
			var net_hit_r: float = Tuning.PATROL_NET_WIDTH * 0.5 + Tuning.PLAYER_RADIUS
			if d_xz <= net_hit_r and dy <= 1.25:
				var dmg_mult_n: float = (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * Investigation.get_police_damage_mult()
				var final_dmg_n: int = maxi(1, int(roundf(float(Tuning.PATROL_NET_DAMAGE) * dmg_mult_n)))
				var applied_net: bool = false
				if pl.has_method("take_damage"):
					var res: Variant = pl.call("take_damage", final_dmg_n, prev_pos, 0.0, 0.0, 1.0, true, "patrol_net")
					applied_net = (res is bool and bool(res))
				if applied_net and pl.has_method("apply_net_snare"):
					pl.call("apply_net_snare", Tuning.PATROL_NET_ROOT_DASH_SEC, Tuning.PATROL_NET_SLOW_MULT)
				FX.spawn_sparks(seg_pt, -dir_xz, 16, Palette.NET_LASER_GREEN)
				_consumed = true
				queue_free()
				return
		else:
			if d_xz <= Tuning.PLAYER_RADIUS + 0.36 and dy <= 1.15:
				_detonate_shell(seg_pt, false)
				return

	# 2. 坦克炮弹或机甲导弹飞抵地面预警圈中心时爆炸
	if kind == KIND_SHELL and has_target_pos:
		if is_arc_missile:
			if _arc_elapsed >= _arc_duration:
				_detonate_shell(target_pos, false)
				return
		else:
			var dist_to_t: float = _closest_point_on_seg(target_pos, prev_pos, next_pos).distance_to(target_pos)
			if dist_to_t <= 0.42 or next_pos.y <= target_pos.y + 0.12:
				_detonate_shell(target_pos, false)
				return

	# 3. 物理射线检测墙板与家具（砸坏的家具/墙板收益依然算玩家的，且产生动静）
	var world: World3D = get_world_3d()
	if world != null and prev_pos.distance_squared_to(next_pos) > 0.00001:
		var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 1 | 4)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var collider: Object = hit["collider"]
			var hit_pos: Vector3 = hit["position"] as Vector3
			if kind == KIND_SHELL:
				if not is_arc_missile and _traveled >= 1.6:
					_detonate_shell(hit_pos, false)
					return
			elif kind == KIND_NET:
				FX.spawn_sparks(hit_pos, -dir_xz, 10, Palette.NET_LASER_GREEN)
				_consumed = true
				queue_free()
				return
			else:
				if collider is Node:
					var c_node: Node = collider as Node
					if c_node.is_in_group(&"wall_panels") and c_node.has_method("take_hit"):
						c_node.call("take_hit", Tuning.BULLET_WALL_DAMAGE, dir_xz, hit_pos, false)
					elif c_node.is_in_group(&"breakables") and c_node.has_method("take_hit"):
						c_node.call("take_hit", Tuning.BULLET_BREAKABLE_DAMAGE, dir_xz, hit_pos, false)
				FX.spawn_sparks(hit_pos, -dir_xz, 8, Palette.BULLET_ENEMY_TRAIL)
				if source_is_mech:
					FX.spawn_dust(hit_pos, -dir_xz, 6, Palette.WALL_BRICK_DUST, Vector3(0.22, 0.22, 0.22))
					FX.spawn_debris(
						hit_pos,
						Debris3D.Kind.PLASTER_CHUNK,
						Vector3(0.10, 0.08, 0.10),
						Palette.WALL_CONCRETE,
						-dir_xz * randf_range(1.8, 4.2) + Vector3(randf_range(-1.2, 1.2), randf_range(1.5, 3.2), randf_range(-1.2, 1.2)),
						Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
					)
				_consumed = true
				queue_free()
				return


func _step_parried(prev_pos: Vector3, next_pos: Vector3) -> void:
	var dir_xz := Vector3(velocity.x, 0.0, velocity.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	# 1. 命中空中直升机（-10 / 炮弹 -35）
	for h_node: Node in get_tree().get_nodes_in_group(&"helicopters"):
		if not is_instance_valid(h_node) or not (h_node is Node3D):
			continue
		if h_node.has_method("is_destroyed") and bool(h_node.call("is_destroyed")):
			continue
		var hid: int = h_node.get_instance_id()
		if _hit_ids.has(hid):
			continue
		var h3d: Node3D = h_node as Node3D
		var seg_pt: Vector3 = _closest_point_on_seg(h3d.global_position, prev_pos, next_pos)
		var d3: float = seg_pt.distance_to(h3d.global_position)
		var d_xz: float = Vector2(seg_pt.x - h3d.global_position.x, seg_pt.z - h3d.global_position.z).length()
		var hit_heli: bool = (d3 <= 2.55) or (_aimed_at_heli and d_xz <= 2.35 and seg_pt.y >= 2.2)
		if hit_heli:
			_hit_ids[hid] = true
			var h_dmg: int = Tuning.TANK_PARRY_SHELL_DAMAGE if kind == KIND_SHELL else Tuning.HELI_PARRY_BULLET_DAMAGE
			if h_node.has_method("take_damage"):
				h_node.call("take_damage", h_dmg, "弹反", seg_pt)
			FX.spawn_sparks(seg_pt, -dir_xz, 20, Palette.PARRY_GOLD)
			if kind == KIND_SHELL:
				_detonate_shell(seg_pt, true)
			else:
				_consumed = true
				queue_free()
			return

	# 2. 命中装甲车（炮弹 -35 并爆炸；普通弹反子弹弹开冒火星）
	for m_node: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
		if not is_instance_valid(m_node) or not (m_node is Node3D):
			continue
		if m_node.has_method("is_defeated") and bool(m_node.call("is_defeated")):
			continue
		var mid_b: int = m_node.get_instance_id()
		if _hit_ids.has(mid_b):
			continue
		var m3d: Node3D = m_node as Node3D
		var seg_m: Vector3 = _closest_point_on_seg(m3d.global_position + Vector3(0.0, 1.5, 0.0), prev_pos, next_pos)
		if Vector2(seg_m.x - m3d.global_position.x, seg_m.z - m3d.global_position.z).length() <= Tuning.MAODIE_HIT_RADIUS + 0.55:
			_hit_ids[mid_b] = true
			var md_dmg: int = Tuning.TANK_PARRY_SHELL_DAMAGE if kind == KIND_SHELL else Tuning.MAODIE_FUR_PARRY_DAMAGE
			if m_node.has_method("take_damage"):
				m_node.call("take_damage", md_dmg, dir_xz, seg_m, "弹反", perfect_parry)
			FX.spawn_sparks(seg_m, -dir_xz, 20, Palette.PARRY_GOLD)
			if kind == KIND_SHELL:
				_detonate_shell(seg_m, true)
			else:
				_consumed = true
				queue_free()
			return

	for t_node: Node in get_tree().get_nodes_in_group(&"tanks"):
		if not is_instance_valid(t_node) or not (t_node is Node3D):
			continue
		if t_node.has_method("is_destroyed") and bool(t_node.call("is_destroyed")):
			continue
		var tid: int = t_node.get_instance_id()
		if _hit_ids.has(tid):
			continue
		var t3d: Node3D = t_node as Node3D
		var t_center: Vector3 = t3d.global_position + Vector3(0.0, 1.1, 0.0)
		var seg_pt: Vector3 = _closest_point_on_seg(t_center, prev_pos, next_pos)
		var d_xz: float = Vector2(seg_pt.x - t_center.x, seg_pt.z - t_center.z).length()
		if d_xz <= 2.15 and seg_pt.y <= t3d.global_position.y + 2.8:
			_hit_ids[tid] = true
			if kind == KIND_SHELL:
				if t_node.has_method("take_heavy_damage"):
					t_node.call("take_heavy_damage", Tuning.TANK_PARRY_SHELL_DAMAGE, "弹反炮弹", seg_pt)
				_detonate_shell(seg_pt, true)
				return
			else:
				if t_node.has_method("on_deflect_melee"):
					t_node.call("on_deflect_melee", seg_pt, dir_xz)
				_consumed = true
				queue_free()
				return

	# 2.5 命中警用机甲 Boss（弹反导弹/炮弹造成重创并削减装甲；普通弹反子弹在破甲时造成伤害）
	for mc_node: Node in get_tree().get_nodes_in_group(&"police_mechs"):
		if not is_instance_valid(mc_node) or not (mc_node is Node3D):
			continue
		if mc_node.has_method("is_defeated") and bool(mc_node.call("is_defeated")):
			continue
		var mcid: int = mc_node.get_instance_id()
		if _hit_ids.has(mcid):
			continue
		var mc3d: Node3D = mc_node as Node3D
		var mc_center: Vector3 = mc3d.global_position + Vector3(0.0, 2.2, 0.0)
		var seg_mc: Vector3 = _closest_point_on_seg(mc_center, prev_pos, next_pos)
		var d_mc_xz: float = Vector2(seg_mc.x - mc_center.x, seg_mc.z - mc_center.z).length()
		if d_mc_xz <= Tuning.MECH_BODY_RADIUS + 0.65 and seg_mc.y <= mc3d.global_position.y + 5.6:
			_hit_ids[mcid] = true
			if kind == KIND_SHELL:
				if mc_node.has_method("take_heavy_damage"):
					var parry_lbl: String = "弹反导弹" if source_is_mech else "弹反炮弹"
					mc_node.call("take_heavy_damage", Tuning.MECH_PARRY_MISSILE_DAMAGE, parry_lbl, seg_mc, true)
				_detonate_shell(seg_mc, true)
				return
			else:
				if mc_node.has_method("has_armor") and bool(mc_node.call("has_armor")):
					if mc_node.has_method("on_deflect_melee"):
						mc_node.call("on_deflect_melee", seg_mc, dir_xz)
				elif mc_node.has_method("take_melee_damage"):
					mc_node.call("take_melee_damage", 16, "弹反子弹", seg_mc, dir_xz)
				_consumed = true
				queue_free()
				return

	# 3. 穿透命中多个警察（击飞 + 眩晕 2.5s，且穿透防暴盾！）
	var police_snap: Array = get_tree().get_nodes_in_group(&"police").duplicate()
	for p_v: Variant in police_snap:
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop_id: int = (p_v as Node).get_instance_id()
		if _hit_ids.has(cop_id):
			continue
		var cop3d: Node3D = p_v as Node3D
		if cop3d.has_method("is_dead") and bool(cop3d.call("is_dead")):
			continue
		if cop3d.has_method("is_in_caught_pile") and bool(cop3d.call("is_in_caught_pile")):
			continue
		var c_pos: Vector3 = cop3d.global_position + Vector3(0.0, 0.9, 0.0)
		var seg_pt: Vector3 = _closest_point_on_seg(c_pos, prev_pos, next_pos)
		var d_xz: float = Vector2(seg_pt.x - c_pos.x, seg_pt.z - c_pos.z).length()
		var dy: float = absf(seg_pt.y - c_pos.y)
		var cop_hit_r: float = (Tuning.PATROL_NET_WIDTH * 0.5 + 0.55) if kind == KIND_NET else 0.82
		if d_xz <= cop_hit_r and dy <= 1.35:
			_hit_ids[cop_id] = true
			if cop3d.has_method("take_parried_bullet_hit"):
				cop3d.call("take_parried_bullet_hit", dir_xz, seg_pt)
			FX.spawn_sparks(seg_pt, dir_xz, 16, Palette.PARRY_GOLD)

	# 4. 穿透命中家具（造成大伤害）
	var near_p: Dictionary = SpatialQuery.segment_targets(get_world_3d(), prev_pos, next_pos, 1.0)
	var breakables_snap: Array = near_p["breakables"]
	for b_v: Variant in breakables_snap:
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var bid: int = (b_v as Node).get_instance_id()
		if _hit_ids.has(bid):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		if not b3d.has_method("get_closest_point_to"):
			continue
		var mid_pt: Vector3 = (prev_pos + next_pos) * 0.5
		var closest: Vector3 = b3d.call("get_closest_point_to", mid_pt) as Vector3
		var seg_pt: Vector3 = _closest_point_on_seg(closest, prev_pos, next_pos)
		if seg_pt.distance_to(closest) <= 0.52:
			_hit_ids[bid] = true
			if b3d.has_method("take_hit"):
				b3d.call("take_hit", Tuning.PARRY_BREAKABLE_DAMAGE, dir_xz, closest, false, 2.2)
			FX.spawn_sparks(closest, dir_xz, 12, Palette.PARRY_GOLD)

	# 5. 穿透命中墙板（造成大伤害）
	var walls_snap: Array = near_p["wall_panels"]
	for w_v: Variant in walls_snap:
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wid: int = (w_v as Node).get_instance_id()
		if _hit_ids.has(wid):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if not wp.has_method("get_closest_point_to"):
			continue
		var mid_pt: Vector3 = (prev_pos + next_pos) * 0.5
		var closest_w: Vector3 = wp.call("get_closest_point_to", mid_pt) as Vector3
		var seg_pt: Vector3 = _closest_point_on_seg(closest_w, prev_pos, next_pos)
		if seg_pt.distance_to(closest_w) <= 0.52:
			_hit_ids[wid] = true
			if wp.has_method("take_hit"):
				wp.call("take_hit", Tuning.PARRY_WALL_DAMAGE, dir_xz, closest_w, false)
			FX.spawn_sparks(closest_w, dir_xz, 12, Palette.PARRY_GOLD)


func _detonate_shell(blast_pos: Vector3, is_parried_blast: bool) -> void:
	if _consumed:
		return
	_consumed = true
	_clear_warning_ring()

	var blast_r: float = custom_blast_radius if custom_blast_radius > 0.0 else Tuning.TANK_SHELL_BLAST_RADIUS
	# 敌方炮弹/导弹炸中半径内玩家：扣血 + 击飞（不触发炸弹跳）
	if not is_parried_blast and is_inside_tree():
		for pl_node: Node in get_tree().get_nodes_in_group(&"player"):
			if not is_instance_valid(pl_node) or not (pl_node is Node3D):
				continue
			var pl: Node3D = pl_node as Node3D
			var d_xz: float = Vector2(pl.global_position.x - blast_pos.x, pl.global_position.z - blast_pos.z).length()
			if d_xz <= blast_r and absf(pl.global_position.y - blast_pos.y) <= 2.2:
				if pl.has_method("take_damage"):
					var dmg_mult: float = (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * Investigation.get_police_damage_mult()
					var base_s_dmg: int = custom_damage if custom_damage > 0 else Tuning.TANK_SHELL_PLAYER_DAMAGE
					var final_dmg: int = base_s_dmg if source_is_mech else mini(Tuning.TANK_SHELL_DAMAGE_CAP, maxi(1, int(roundf(float(base_s_dmg) * dmg_mult))))
					var src_k: String = "mech_missile" if source_is_mech else "tank_shell"
					pl.call("take_damage", final_dmg, blast_pos, 0.0, 0.0, 1.0, true, src_k)
				if pl.has_method("apply_external_knockback"):
					var out_v := Vector3(pl.global_position.x - blast_pos.x, 0.0, pl.global_position.z - blast_pos.z)
					var out_d: Vector3 = out_v.normalized() if out_v.length_squared() > 0.001 else Vector3.RIGHT
					pl.call("apply_external_knockback", out_d, 2.2, 0.22)

	var tree: SceneTree = get_tree()
	if tree != null:
		# source_node 传 self，ExplosionSystem 识别炮弹来源，避免敌方炮弹误伤装甲车自身或重复扣血
		ExplosionSystem.detonate(tree, blast_pos, blast_r, false, self, true, false)

	if is_parried_blast:
		FX.spawn_sparks(blast_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 28, Palette.PARRY_GOLD)
	queue_free()


static func _closest_point_on_seg(pt: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.000001:
		return a
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t

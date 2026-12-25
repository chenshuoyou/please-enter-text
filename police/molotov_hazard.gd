class_name MolotovHazard
extends Node3D

# 特警燃烧瓶投掷物 + 地面预警圈 + 持续火焰池：
# - 阶段 1（1.0s）：燃烧瓶沿抛物线飞向落点，地面出现橙红色预警圈（可被完美闪避）
# - 阶段 2（4.5s）：落地炸裂，点燃半径 2.6m 火焰池，每秒 6 点持续伤害（可引燃附近易碎物）
# - 场上同时存在上限由 Tuning.SWAT_MOLOTOV_MAX_POOLS 控制，超限时移除最早的一滩

signal ignited(hazard: MolotovHazard, target_pos: Vector3)
signal player_burned(hazard: MolotovHazard, damage: int)

const STATE_WARNING: int = 0
const STATE_BURNING: int = 1

var _state: int = STATE_WARNING
var _age: float = 0.0
var _burn_age: float = 0.0
var _warn_duration: float = 1.0
var _burn_duration: float = 4.5
var _radius: float = 2.6
var _damage_mult: float = 1.0
var _throw_origin: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _player: Node3D = null
var _built: bool = false

var _tick_timer: float = 0.0
var _fx_timer: float = 0.0
var _created_msec: int = 0

var _warn_root: Node3D = null
var _warn_ring_mat: StandardMaterial3D = null
var _warn_disc: MeshInstance3D = null
var _warn_disc_mat: StandardMaterial3D = null
var _bottle_root: Node3D = null

var _pool_root: Node3D = null
var _pool_glow_mat: ShaderMaterial = null
var _flame_nodes: Array[MeshInstance3D] = []


func setup(origin_pos: Vector3, target_pos: Vector3, player_node: Node3D, dmg_mult: float = 1.0) -> void:
	_throw_origin = origin_pos
	var gy: float = FX.sample_ground_y(target_pos, 0.0)
	_target_pos = Vector3(target_pos.x, gy + 0.03, target_pos.z)
	_player = player_node
	_damage_mult = maxf(dmg_mult, 1.0)
	_warn_duration = Tuning.SWAT_MOLOTOV_WARN_SEC
	_burn_duration = Tuning.SWAT_MOLOTOV_POOL_SEC
	_radius = Tuning.SWAT_MOLOTOV_RADIUS
	_created_msec = Time.get_ticks_msec()
	global_position = _target_pos
	if is_inside_tree() and not _built:
		_build_warning_visuals()


func _ready() -> void:
	add_to_group(&"molotov_warnings")
	if _created_msec == 0:
		_created_msec = Time.get_ticks_msec()
	if not _built:
		_build_warning_visuals()
	_enforce_hazard_cap()


func _exit_tree() -> void:
	if is_in_group(&"molotov_warnings"):
		remove_from_group(&"molotov_warnings")
	if is_in_group(&"molotov_pools"):
		remove_from_group(&"molotov_pools")


func get_warning_info() -> Dictionary:
	return {
		"active": _state == STATE_WARNING,
		"pos": _target_pos,
		"time_left": maxf(0.0, _warn_duration - _age),
		"radius": _radius,
	}


func get_created_msec() -> int:
	return _created_msec


func is_burning() -> bool:
	return _state == STATE_BURNING


func _enforce_hazard_cap() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var all_hazards: Array[MolotovHazard] = []
	for g_name: StringName in [&"molotov_pools", &"molotov_warnings"]:
		for n: Node in tree.get_nodes_in_group(g_name):
			if not is_instance_valid(n) or not (n is MolotovHazard):
				continue
			var mh: MolotovHazard = n as MolotovHazard
			if mh != self and not all_hazards.has(mh):
				all_hazards.append(mh)
	var max_other: int = maxi(0, Tuning.SWAT_MOLOTOV_MAX_POOLS - 1)
	if all_hazards.size() <= max_other:
		return
	all_hazards.sort_custom(func(a: MolotovHazard, b: MolotovHazard) -> bool:
		return a.get_created_msec() < b.get_created_msec()
	)
	var to_remove: int = all_hazards.size() - max_other
	for i: int in range(to_remove):
		if is_instance_valid(all_hazards[i]):
			all_hazards[i].queue_free()


func _build_warning_visuals() -> void:
	_built = true

	_warn_root = Node3D.new()
	add_child(_warn_root)

	# 外圈橙红警示环
	var ring_inst := MeshInstance3D.new()
	ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(_radius * 2.12, _radius * 2.12)
	ring_inst.mesh = ring_plane
	_warn_ring_mat = StandardMaterial3D.new()
	_warn_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_warn_ring_mat.albedo_color = Color(Palette.MOLOTOV_WARN_ORANGE.r, Palette.MOLOTOV_WARN_ORANGE.g, Palette.MOLOTOV_WARN_ORANGE.b, 0.94)
	_warn_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warn_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_ring_mat.emission_enabled = true
	_warn_ring_mat.emission = Palette.MOLOTOV_WARN_ORANGE
	_warn_ring_mat.emission_energy_multiplier = 3.0
	_warn_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_inst.material_override = _warn_ring_mat
	_warn_root.add_child(ring_inst)

	# 内部扩张倒计时填充盘
	_warn_disc = MeshInstance3D.new()
	_warn_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc_cyl := CylinderMesh.new()
	disc_cyl.top_radius = _radius
	disc_cyl.bottom_radius = _radius
	disc_cyl.height = 0.02
	disc_cyl.radial_segments = 20
	_warn_disc.mesh = disc_cyl
	_warn_disc.position = Vector3(0.0, 0.015, 0.0)
	_warn_disc_mat = StandardMaterial3D.new()
	_warn_disc_mat.albedo_color = Color(Palette.MOLOTOV_WARN_ORANGE.r, Palette.MOLOTOV_WARN_ORANGE.g, Palette.MOLOTOV_WARN_ORANGE.b, 0.24)
	_warn_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warn_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_disc_mat.emission_enabled = true
	_warn_disc_mat.emission = Palette.MOLOTOV_WARN_ORANGE
	_warn_disc_mat.emission_energy_multiplier = 1.6
	_warn_disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_warn_disc.material_override = _warn_disc_mat
	_warn_disc.scale = Vector3(0.15, 1.0, 0.15)
	_warn_root.add_child(_warn_disc)

	# 空中旋转飞行的燃烧瓶
	_bottle_root = Node3D.new()
	var bottle_mat := StandardMaterial3D.new()
	bottle_mat.albedo_color = Palette.MOLOTOV_BOTTLE
	bottle_mat.roughness = 0.22
	var body_inst := MeshInstance3D.new()
	var body_cyl := CylinderMesh.new()
	body_cyl.top_radius = 0.09
	body_cyl.bottom_radius = 0.11
	body_cyl.height = 0.34
	body_cyl.radial_segments = 8
	body_inst.mesh = body_cyl
	body_inst.material_override = bottle_mat
	_bottle_root.add_child(body_inst)

	var wick_inst := MeshInstance3D.new()
	var wick_sph := SphereMesh.new()
	wick_sph.radius = 0.12
	wick_sph.height = 0.24
	wick_sph.radial_segments = 8
	wick_sph.rings = 4
	wick_inst.mesh = wick_sph
	wick_inst.position = Vector3(0.0, 0.22, 0.0)
	var wick_mat := StandardMaterial3D.new()
	wick_mat.albedo_color = Palette.MOLOTOV_POOL_FIRE
	wick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wick_mat.emission_enabled = true
	wick_mat.emission = Palette.EXPLOSION_CORE
	wick_mat.emission_energy_multiplier = 4.2
	wick_inst.material_override = wick_mat
	_bottle_root.add_child(wick_inst)
	add_child(_bottle_root)
	_update_bottle_arc(0.0)


func _update_bottle_arc(t_norm: float) -> void:
	if not is_instance_valid(_bottle_root):
		return
	var local_start: Vector3 = _throw_origin - _target_pos
	var p: Vector3 = local_start.lerp(Vector3(0.0, 0.12, 0.0), t_norm)
	p.y += sin(t_norm * PI) * 2.8
	_bottle_root.position = p
	_bottle_root.rotation = Vector3(t_norm * TAU * 2.5, t_norm * TAU * 1.4, t_norm * PI * 3.0)


func _ignite_pool() -> void:
	_state = STATE_BURNING
	_burn_age = 0.0
	_tick_timer = 0.08 # 落地瞬间短延迟即可开始灼烧
	_fx_timer = 0.0

	if is_in_group(&"molotov_warnings"):
		remove_from_group(&"molotov_warnings")
	add_to_group(&"molotov_pools")

	if is_instance_valid(_warn_root):
		_warn_root.queue_free()
		_warn_root = null
	if is_instance_valid(_bottle_root):
		_bottle_root.queue_free()
		_bottle_root = null

	SFX.play("glass_break", 0.35)
	SFX.play("flame_whoosh", 0.55)
	FX.add_trauma(0.16)
	FX.spawn_fire_puff(_target_pos + Vector3(0.0, 0.22, 0.0), 1.35)
	FX.spawn_sparks(_target_pos + Vector3(0.0, 0.2, 0.0), Vector3.UP, 14, Palette.MOLOTOV_POOL_FIRE)

	_build_pool_visuals()
	_scorch_nearby_breakables()
	ignited.emit(self, _target_pos)


func _build_pool_visuals() -> void:
	_pool_root = Node3D.new()
	add_child(_pool_root)

	# 焦黑+炙热橙红火池底盘
	var disc := MeshInstance3D.new()
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * _radius * 2.7
	quad.orientation = PlaneMesh.FACE_Y
	disc.mesh = quad
	disc.position = Vector3(0.0, 0.02, 0.0)
	_pool_glow_mat = ShaderMaterial.new()
	_pool_glow_mat.shader = preload("res://fx/ground_fire.gdshader")
	_pool_glow_mat.set_shader_parameter("seed", randf() * 50.0)
	_pool_glow_mat.set_shader_parameter("fade", 1.0)
	disc.material_override = _pool_glow_mat
	_pool_root.add_child(disc)

	# 边缘火环
	var ring := MeshInstance3D.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(_radius * 2.08, _radius * 2.08)
	ring.mesh = plane
	ring.position = Vector3(0.0, 0.028, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	ring_mat.albedo_color = Color(Palette.EXPLOSION_CORE.r, Palette.EXPLOSION_CORE.g, Palette.EXPLOSION_CORE.b, 0.85)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.emission_enabled = true
	ring_mat.emission = Palette.MOLOTOV_POOL_FIRE
	ring_mat.emission_energy_multiplier = 3.2
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = ring_mat
	_pool_root.add_child(ring)

	# 池面多簇跳动立体火舌
	_flame_nodes.clear()
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(Palette.EXPLOSION_CORE.r, Palette.EXPLOSION_CORE.g, Palette.EXPLOSION_CORE.b, 0.88)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.emission_enabled = true
	flame_mat.emission = Palette.MOLOTOV_POOL_FIRE
	flame_mat.emission_energy_multiplier = 3.4
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.04
	flame_mesh.bottom_radius = 0.28
	flame_mesh.height = 0.72
	flame_mesh.radial_segments = 6

	for i: int in range(7):
		var fi := MeshInstance3D.new()
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fi.mesh = flame_mesh
		fi.material_override = flame_mat
		var ang: float = float(i) * (TAU / 7.0)
		var dist: float = 0.0 if i == 0 else _radius * (0.48 if i % 2 == 0 else 0.76)
		fi.position = Vector3(cos(ang) * dist, 0.36, sin(ang) * dist)
		_pool_root.add_child(fi)
		_flame_nodes.append(fi)


func _scorch_nearby_breakables() -> void:
	if not is_inside_tree() or get_world_3d() == null:
		return
	var near: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), _target_pos, _radius, _radius)
	var breakables: Array = near["breakables"]
	for b_v: Variant in breakables:
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		var d: float = Vector2(b3d.global_position.x - _target_pos.x, b3d.global_position.z - _target_pos.z).length()
		if d <= _radius:
			var push_d: Vector3 = (b3d.global_position - _target_pos).normalized()
			if push_d.length_squared() < 0.001:
				push_d = Vector3.UP
			b3d.call("take_hit", 2, push_d, b3d.global_position, false, 0.6, true)


func _process(delta: float) -> void:
	if RunState.run_ended:
		queue_free()
		return

	if _state == STATE_WARNING:
		_age += delta
		var p: float = clampf(_age / _warn_duration, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(_age * (16.0 + p * 28.0))
		if is_instance_valid(_warn_disc):
			var sc: float = lerpf(0.15, 1.0, p)
			_warn_disc.scale = Vector3(sc, 1.0, sc)
		if _warn_disc_mat != null:
			_warn_disc_mat.albedo_color = Color(Palette.MOLOTOV_WARN_ORANGE.r, Palette.MOLOTOV_WARN_ORANGE.g, Palette.MOLOTOV_WARN_ORANGE.b, lerpf(0.18, 0.46, p) + pulse * 0.10)
			_warn_disc_mat.emission_energy_multiplier = lerpf(1.4, 3.6, p) + pulse * 1.1
		if _warn_ring_mat != null:
			_warn_ring_mat.emission_energy_multiplier = 2.6 + pulse * 2.5
		_update_bottle_arc(p)
		if _age >= _warn_duration:
			_ignite_pool()
		return

	# STATE_BURNING
	_burn_age += delta
	if _burn_age >= _burn_duration:
		queue_free()
		return

	var fade: float = clampf((_burn_duration - _burn_age) / 0.65, 0.0, 1.0)
	var flicker: float = 0.85 + 0.25 * sin(_burn_age * 22.0)
	if _pool_glow_mat != null:
		_pool_glow_mat.set_shader_parameter("fade", fade)

	for i: int in range(_flame_nodes.size()):
		var fn: MeshInstance3D = _flame_nodes[i]
		if not is_instance_valid(fn):
			continue
		var wave: float = 0.72 + 0.42 * sin(_burn_age * 16.0 + float(i) * 1.9)
		fn.scale = Vector3(0.9 * fade, wave * fade, 0.9 * fade)
		fn.position.y = 0.34 * wave * fade

	# 复用现有火焰粒子
	_fx_timer -= delta
	if _fx_timer <= 0.0 and fade > 0.25:
		_fx_timer = 0.28
		var rx: float = randf_range(-_radius * 0.75, _radius * 0.75)
		var rz: float = randf_range(-_radius * 0.75, _radius * 0.75)
		if Vector2(rx, rz).length() <= _radius * 0.88:
			FX.spawn_fire_puff(_target_pos + Vector3(rx, 0.16, rz), 0.78 * fade)

	# 周期性灼烧玩家
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = Tuning.SWAT_MOLOTOV_TICK_SEC
		_tick_burn_player()


func _tick_burn_player() -> void:
	if not is_instance_valid(_player):
		return
	if _player.has_method("is_airborne") and bool(_player.call("is_airborne")):
		return
	var d_xz: float = Vector2(_player.global_position.x - _target_pos.x, _player.global_position.z - _target_pos.z).length()
	if d_xz > _radius + Tuning.PLAYER_RADIUS * 0.4:
		return
	var dmg: int = maxi(1, int(roundf(Tuning.SWAT_MOLOTOV_DPS * Tuning.SWAT_MOLOTOV_TICK_SEC * _damage_mult)))
	if _player.has_method("take_damage"):
		var applied: Variant = _player.call("take_damage", dmg, _target_pos, 0.0, 0.0, 1.0, false, "swat_molotov")
		if applied is bool and bool(applied):
			player_burned.emit(self, dmg)
			FX.spawn_fire_puff(_player.global_position + Vector3(0.0, 0.65, 0.0), 0.75)


func extinguish() -> void:
	queue_free()

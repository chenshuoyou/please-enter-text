class_name DodgeFirePatch
extends Node3D

# 机动 T3「烈火战车」地面燃烧火带：
# - 持续 3.5s，每 0.5s 对范围内警察造成燃烧伤（2 DPS）并用 SpatialQuery 点燃附近家具
# - 全场数量上限保护，确保连闪火海不掉帧

const MAX_ACTIVE_PATCHES: int = 28
static var s_active_patches: Array = []

var _duration: float = 3.5
var _age: float = 0.0
var _dps: int = 2
var _radius: float = 0.95
var _tick_timer: float = 0.15
var _fx_timer: float = 0.0
var _expired: bool = false

var _disc_mesh: MeshInstance3D = null
var _disc_mat: ShaderMaterial = null


func setup_patch(world_pos: Vector3, duration: float, dps: int, radius: float) -> void:
	var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
	global_position = Vector3(world_pos.x, gy + 0.04, world_pos.z)
	_duration = maxf(duration, 0.4)
	_dps = maxi(1, dps)
	_radius = maxf(radius, 0.4)
	_age = 0.0
	_tick_timer = 0.12
	_fx_timer = 0.0
	_expired = false

	var alive: Array = []
	for p_v: Variant in s_active_patches:
		if is_instance_valid(p_v) and not (p_v as DodgeFirePatch)._expired:
			alive.append(p_v)
	s_active_patches = alive
	while s_active_patches.size() >= MAX_ACTIVE_PATCHES:
		var oldest: DodgeFirePatch = s_active_patches.pop_front() as DodgeFirePatch
		if is_instance_valid(oldest):
			oldest._expired = true
			oldest.queue_free()
	s_active_patches.append(self)

	_build_visuals()


func _exit_tree() -> void:
	var idx: int = s_active_patches.find(self)
	if idx >= 0:
		s_active_patches.remove_at(idx)


func _build_visuals() -> void:
	_disc_mesh = MeshInstance3D.new()
	_disc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * _radius * 2.9
	quad.orientation = PlaneMesh.FACE_Y
	_disc_mesh.mesh = quad
	_disc_mat = ShaderMaterial.new()
	_disc_mat.shader = preload("res://fx/ground_fire.gdshader")
	_disc_mat.set_shader_parameter("seed", randf() * 50.0)
	_disc_mesh.material_override = _disc_mat
	_disc_mesh.rotation.y = randf() * TAU
	add_child(_disc_mesh)


func _physics_process(delta: float) -> void:
	if _expired:
		return
	if RunState.run_ended:
		_expired = true
		queue_free()
		return

	_age += delta
	if _age >= _duration:
		_expired = true
		queue_free()
		return

	var remain_ratio: float = clampf(1.0 - _age / _duration, 0.0, 1.0)
	if _disc_mat != null:
		_disc_mat.set_shader_parameter("fade", minf(remain_ratio * 2.2, 1.0) * minf(_age * 6.0, 1.0))

	_fx_timer -= delta
	if _fx_timer <= 0.0:
		_fx_timer = 0.34
		FX.spawn_fire_puff(global_position + Vector3(randf_range(-0.28, 0.28), 0.16, randf_range(-0.28, 0.28)), 0.58)

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = 0.50
		_apply_burn_tick()


func _apply_burn_tick() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var tick_dmg: int = maxi(1, int(roundf(float(_dps) * Tuning.WEAPON_FLAME_BURN_TICK)))
	var r2: float = (_radius + 0.35) * (_radius + 0.35)

	# 1. 灼烧火带上的警察（只走燃烧掉血，不施加击退/眩晕）
	for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var dx: float = cop.global_position.x - global_position.x
		var dz: float = cop.global_position.z - global_position.z
		if dx * dx + dz * dz <= r2:
			cop.apply_burn(tick_dmg, 1.1, false, false, "")

	# 2. 用 SpatialQuery 点燃火带旁家具（绝不遍历全图 breakables）
	var world: World3D = get_world_3d()
	if world != null:
		var near_t: Dictionary = SpatialQuery.nearby_targets(world, global_position, _radius + 0.45, _radius + 0.45)
		var breakables: Array = near_t["breakables"] as Array
		for b_v: Variant in breakables:
			if not is_instance_valid(b_v) or not (b_v is Breakable):
				continue
			var b: Breakable = b_v as Breakable
			if b.is_broken() or b.is_on_fire() or b.mat_type == BreakableMaterials.Type.CAMERA:
				continue
			b.ignite_fire(2.4, 1, Tuning.WEAPON_FLAME_SPREAD_RADIUS, false)


func extinguish() -> void:
	if _expired:
		return
	_expired = true
	var idx: int = s_active_patches.find(self)
	if idx >= 0:
		s_active_patches.remove_at(idx)
	queue_free()

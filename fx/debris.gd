class_name Debris3D
extends RigidBody3D

# 3D 物理碎块（RigidBody3D）：
# 只与地面/墙体/家具碰撞（碎块之间不互撞以保性能）；睡眠 3 秒后冻结；地上保留 20 秒后慢慢沉地消失

enum Kind {
	GLASS_PRISM,
	WOOD_PLANK,
	WOOD_CHIP,
	BOOK,
	METAL_SCREW,
	CLOTH_PATCH,
	GOLD_COIN,
	CUSTOM_MESH,
	PLASTER_CHUNK,
	BRICK,
	DRINK_CAN,
	GOODS_BOX,
}

var _age: float = 0.0
var _sleep_timer: float = 0.0
var _frozen_by_sleep: bool = false
var _sinking: bool = false
var _sink_elapsed: float = 0.0
var _sink_start_y: float = 0.0


func _ready() -> void:
	add_to_group(&"debris")


static var _keep: Dictionary = {} # 每种碎块的材质留一份常驻：最后一块消失后着色器会跟着释放，下次又要重新编译（玻璃一次近 20 毫秒）


func setup(
	kind: int,
	p_size: Vector3,
	p_color: Color,
	p_vel: Vector3,
	p_ang_vel: Vector3,
	custom_mesh: Mesh = null,
	custom_material: Material = null
) -> void:
	# 碰撞层：第 4 层（8），仅与世界（1）和家具（4）碰撞，碎块之间及玩家互不碰撞
	collision_layer = 8
	collision_mask = 1 | 4
	mass = _mass_for_kind(kind)
	linear_damp = 0.55 if kind != Kind.CLOTH_PATCH else 1.8
	angular_damp = 0.65
	can_sleep = true

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.42 if kind == Kind.GOLD_COIN else (0.34 if kind == Kind.GLASS_PRISM or kind == Kind.METAL_SCREW else 0.18)
	phys.friction = 0.6
	physics_material_override = phys

	var mesh_inst := MeshInstance3D.new()
	var col := CollisionShape3D.new()

	match kind:
		Kind.GLASS_PRISM:
			var prism := PrismMesh.new()
			prism.size = p_size
			mesh_inst.mesh = prism
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(p_color.r, p_color.g, p_color.b, 0.72)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.08
			mat.metallic = 0.15
			mat.emission_enabled = true
			mat.emission = Palette.GLASS_HI
			mat.emission_energy_multiplier = 0.35
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(maxf(p_size.x, 0.05), maxf(p_size.y, 0.03), maxf(p_size.z, 0.05))
			col.shape = box_shape

		Kind.WOOD_PLANK, Kind.WOOD_CHIP:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.albedo_texture = ProcTextures.get_wood_texture(p_color, Palette.WOOD_DARK, true)
			mat.roughness = 0.78
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = p_size
			col.shape = box_shape

		Kind.BOOK:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.roughness = 0.72
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = p_size
			col.shape = box_shape

		Kind.METAL_SCREW:
			var cyl := CylinderMesh.new()
			cyl.top_radius = p_size.x * 0.5
			cyl.bottom_radius = p_size.x * 0.38
			cyl.height = p_size.y
			cyl.radial_segments = 8
			mesh_inst.mesh = cyl
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.metallic = 0.4
			mat.roughness = 0.25
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = maxf(p_size.x * 0.5, 0.03)
			cyl_shape.height = maxf(p_size.y, 0.05)
			col.shape = cyl_shape

		Kind.CLOTH_PATCH:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.albedo_texture = ProcTextures.get_cloth_texture()
			mat.roughness = 0.92
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(p_size.x, maxf(p_size.y, 0.04), p_size.z)
			col.shape = box_shape

		Kind.GOLD_COIN:
			var cyl := CylinderMesh.new()
			cyl.top_radius = p_size.x * 0.5
			cyl.bottom_radius = p_size.x * 0.5
			cyl.height = p_size.y
			cyl.radial_segments = 10
			mesh_inst.mesh = cyl
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.metallic = 0.82
			mat.roughness = 0.20
			mat.emission_enabled = true
			mat.emission = p_color
			mat.emission_energy_multiplier = 0.55
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = maxf(p_size.x * 0.5, 0.04)
			cyl_shape.height = maxf(p_size.y, 0.025)
			col.shape = cyl_shape

		Kind.CUSTOM_MESH:
			mesh_inst.mesh = custom_mesh
			if custom_material != null:
				mesh_inst.material_override = custom_material
			var box_shape := BoxShape3D.new()
			box_shape.size = p_size
			col.shape = box_shape

		Kind.PLASTER_CHUNK:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.roughness = 0.92
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(p_size.x, maxf(p_size.y, 0.045), p_size.z)
			col.shape = box_shape

		Kind.BRICK:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.roughness = 0.88
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = p_size
			col.shape = box_shape

		Kind.DRINK_CAN:
			var cyl := CylinderMesh.new()
			cyl.top_radius = p_size.x * 0.5
			cyl.bottom_radius = p_size.x * 0.5
			cyl.height = p_size.y
			cyl.radial_segments = 10
			mesh_inst.mesh = cyl
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.metallic = 0.55
			mat.roughness = 0.24
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = maxf(p_size.x * 0.5, 0.04)
			cyl_shape.height = maxf(p_size.y, 0.09)
			col.shape = cyl_shape

		Kind.GOODS_BOX:
			var box := BoxMesh.new()
			box.size = p_size
			mesh_inst.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = p_color
			mat.roughness = 0.62
			ProcTextures.apply_outline(mat, true)
			mesh_inst.material_override = mat
			var box_shape := BoxShape3D.new()
			box_shape.size = p_size
			col.shape = box_shape

	add_child(mesh_inst)
	if not _keep.has(kind) and mesh_inst.material_override != null:
		_keep[kind] = mesh_inst.material_override
	add_child(col)

	linear_velocity = p_vel
	angular_velocity = p_ang_vel


func _mass_for_kind(kind: int) -> float:
	match kind:
		Kind.GLASS_PRISM:
			return 0.12
		Kind.WOOD_CHIP:
			return 0.15
		Kind.WOOD_PLANK:
			return 0.55
		Kind.BOOK:
			return 0.35
		Kind.METAL_SCREW:
			return 0.18
		Kind.CLOTH_PATCH:
			return 0.22
		Kind.GOLD_COIN:
			return 0.08
		Kind.CUSTOM_MESH:
			return 1.8
		Kind.PLASTER_CHUNK:
			return 0.32
		Kind.BRICK:
			return 0.72
		Kind.DRINK_CAN:
			return 0.14
		Kind.GOODS_BOX:
			return 0.18
	return 0.25


func _process(delta: float) -> void:
	_age += delta

	# 1. 睡眠 3 秒后冻结物理并关闭碰撞以省性能
	if not _frozen_by_sleep and not _sinking:
		var is_calm: bool = sleeping or (linear_velocity.length_squared() < 0.01 and angular_velocity.length_squared() < 0.04)
		if is_calm:
			_sleep_timer += delta
			if _sleep_timer >= Tuning.DEBRIS_SLEEP_FREEZE_TIME:
				_frozen_by_sleep = true
				freeze = true
				collision_layer = 0
				collision_mask = 0
		else:
			_sleep_timer = 0.0

	# 2. 地上停留满 20 秒后慢慢沉进地面消失
	if not _sinking and _age >= (4.5 if StageRun.active else Tuning.DEBRIS_GROUND_LIFETIME): # 画中世界：碎块蹦完就收，不留一地
		_sinking = true
		_sink_elapsed = 0.0
		_sink_start_y = global_position.y
		freeze = true
		collision_layer = 0
		collision_mask = 0

	if _sinking:
		_sink_elapsed += delta
		var t: float = clampf(_sink_elapsed / maxf(Tuning.DEBRIS_SINK_DURATION, 0.05), 0.0, 1.0)
		global_position.y = _sink_start_y - Tuning.DEBRIS_SINK_DEPTH * (t * t)
		if t >= 1.0:
			queue_free()

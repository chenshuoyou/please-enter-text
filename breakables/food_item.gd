class_name FoodItem
extends RigidBody3D

# 冰箱破碎掉落的食物（鸡腿、面包、奶酪）：
# 留在地上不消失、加入组 food（供 M2-2 警犬吸引），玩家走近可将其踢飞滚动

enum FoodKind {
	DRUMSTICK,
	BREAD,
	CHEESE,
}

var food_kind: FoodKind = FoodKind.DRUMSTICK
var _kick_cooldown: float = 0.0
var _built: bool = false


func setup(p_kind: int, initial_vel: Vector3, initial_spin: Vector3) -> void:
	food_kind = p_kind as FoodKind
	# 第 5 层（16），与世界（1）、家具（4）及其他食物（16）碰撞；玩家靠近时主动施力踢动而不卡脚
	collision_layer = 16
	collision_mask = 1 | 4 | 16
	mass = 0.35
	linear_damp = 1.4
	angular_damp = 1.2
	can_sleep = true

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.28
	phys.friction = 0.65
	physics_material_override = phys

	if not _built:
		_build_visual_and_collider()
	linear_velocity = initial_vel
	angular_velocity = initial_spin


func _ready() -> void:
	add_to_group(&"food")
	if not _built:
		_build_visual_and_collider()


func _build_visual_and_collider() -> void:
	_built = true
	var visual := Node3D.new()
	visual.name = "FoodVisual"
	add_child(visual)

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()

	match food_kind:
		FoodKind.DRUMSTICK:
			# 鸡腿：肉块 + 小白骨头
			var meat_mat := _make_mat(Palette.FOOD_MEAT, 0.72)
			var bone_mat := _make_mat(Palette.FOOD_BONE, 0.65)
			_add_box(visual, Vector3(0.24, 0.14, 0.16), Vector3(-0.04, 0.0, 0.0), meat_mat)
			_add_box(visual, Vector3(0.14, 0.06, 0.06), Vector3(0.12, 0.0, 0.0), bone_mat)
			_add_box(visual, Vector3(0.05, 0.09, 0.09), Vector3(0.19, 0.0, 0.0), bone_mat)
			box_shape.size = Vector3(0.38, 0.15, 0.17)

		FoodKind.BREAD:
			# 面包：金黄长方主体 + 浅色斜切面包顶
			var bread_mat := _make_mat(Palette.FOOD_BREAD, 0.82)
			var crust_mat := _make_mat(Palette.FOOD_BONE, 0.85)
			_add_box(visual, Vector3(0.32, 0.14, 0.18), Vector3.ZERO, bread_mat)
			_add_box(visual, Vector3(0.26, 0.04, 0.14), Vector3(0.0, 0.075, 0.0), crust_mat)
			box_shape.size = Vector3(0.34, 0.18, 0.20)

		FoodKind.CHEESE:
			# 芝士块：亮黄主体 + 浅色切片边
			var cheese_mat := _make_mat(Palette.COIN, 0.60)
			var rim_mat := _make_mat(Palette.FOOD_BREAD, 0.75)
			_add_box(visual, Vector3(0.24, 0.14, 0.22), Vector3.ZERO, cheese_mat)
			_add_box(visual, Vector3(0.26, 0.03, 0.24), Vector3(0.0, -0.06, 0.0), rim_mat)
			box_shape.size = Vector3(0.26, 0.16, 0.24)

	col.shape = box_shape
	add_child(col)


func _make_mat(col: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	ProcTextures.apply_outline(mat, true)
	return mat


func _add_box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	inst.mesh = box
	inst.position = pos
	inst.material_override = mat
	parent.add_child(inst)


func _physics_process(delta: float) -> void:
	if _kick_cooldown > 0.0:
		_kick_cooldown = maxf(0.0, _kick_cooldown - delta)
		return

	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	for node: Node in players:
		if not (node is CharacterBody3D):
			continue
		var p: CharacterBody3D = node as CharacterBody3D
		var diff_xz := Vector3(global_position.x - p.global_position.x, 0.0, global_position.z - p.global_position.z)
		var kick_radius: float = Tuning.PLAYER_RADIUS + 0.28
		if diff_xz.length_squared() <= kick_radius * kick_radius and absf(global_position.y - p.global_position.y) < 1.0:
			var p_vel_xz := Vector3(p.velocity.x, 0.0, p.velocity.z)
			if p_vel_xz.length_squared() < 0.09 and linear_velocity.length_squared() > 1.0:
				continue
			var push_dir: Vector3 = diff_xz.normalized() if diff_xz.length_squared() > 0.0004 else Vector3.RIGHT
			if p_vel_xz.length_squared() > 0.25:
				push_dir = (push_dir * 0.55 + p_vel_xz.normalized() * 0.45).normalized()
			sleeping = false
			apply_central_impulse(push_dir * Tuning.FOOD_KICK_IMPULSE + Vector3(0.0, Tuning.FOOD_KICK_UP_IMPULSE, 0.0))
			angular_velocity += Vector3(randf_range(-6.0, 6.0), randf_range(-8.0, 8.0), randf_range(-6.0, 6.0))
			_kick_cooldown = Tuning.FOOD_KICK_COOLDOWN
			break

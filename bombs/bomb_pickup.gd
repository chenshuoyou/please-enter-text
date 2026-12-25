class_name BombPickup
extends RigidBody3D

# 炸弹补给掉落物（炸药箱 / 煤气罐架子 / 自动售货机砸开掉落）：
# 落地后轻微悬浮自转，玩家靠近且未满 5 颗时自动吸附拾取

var _age: float = 0.0
var _magnetizing: bool = false
var _collected: bool = false
var _visual_root: Node3D = null
var _built: bool = false


func _ready() -> void:
	add_to_group(&"bomb_pickups")
	add_to_group(&"supply_pickups")
	add_to_group(&"pickups")
	if not _built:
		_build_visual()


func setup(initial_vel: Vector3) -> void:
	# 第 7 层（64），只与地面/墙体（1）碰撞，不受爆炸破坏
	collision_layer = 64
	collision_mask = 1
	mass = 0.35
	linear_damp = 1.6
	angular_damp = 2.0
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.32
	phys.friction = 0.6
	physics_material_override = phys
	if not _built:
		_build_visual()
	linear_velocity = initial_vel
	angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-6.0, 6.0), randf_range(-4.0, 4.0))


func _build_visual() -> void:
	_built = true
	_visual_root = Node3D.new()
	_visual_root.name = "PickupVisual"
	add_child(_visual_root)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Palette.BOMB_BODY
	body_mat.metallic = 0.55
	body_mat.roughness = 0.32
	ProcTextures.apply_outline(body_mat, true)

	var sph_inst := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	sph.radial_segments = 12
	sph.rings = 6
	sph_inst.mesh = sph
	sph_inst.material_override = body_mat
	_visual_root.add_child(sph_inst)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Palette.EXPLOSION_FIRE
	glow_mat.emission_enabled = true
	glow_mat.emission = Palette.EXPLOSION_FIRE
	glow_mat.emission_energy_multiplier = 3.2
	glow_mat.roughness = 0.15

	var led_inst := MeshInstance3D.new()
	var led := SphereMesh.new()
	led.radius = 0.065
	led.height = 0.13
	led.radial_segments = 8
	led.rings = 5
	led_inst.mesh = led
	led_inst.position = Vector3(0.0, 0.18, 0.0)
	led_inst.material_override = glow_mat
	_visual_root.add_child(led_inst)

	# 底部醒目发光提示圈
	var ring_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.72, 0.72)
	ring_inst.mesh = plane
	ring_inst.position = Vector3(0.0, -0.14, 0.0)
	ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	ring_mat.albedo_color = Color(Palette.EXPLOSION_FIRE.r, Palette.EXPLOSION_FIRE.g, Palette.EXPLOSION_FIRE.b, 0.85)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.emission_enabled = true
	ring_mat.emission = Palette.EXPLOSION_FIRE
	ring_mat.emission_energy_multiplier = 2.0
	ring_inst.material_override = ring_mat
	_visual_root.add_child(ring_inst)

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.16
	col.shape = shape
	add_child(col)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if _visual_root != null:
		_visual_root.rotation.y += delta * 2.8

	if not _magnetizing and FX.is_out(global_position, 0.2): # 飞出画框的拉回来，不然捡不到
		global_position = FX.keep_in(global_position, 1.0)
		linear_velocity = Vector3(0.0, linear_velocity.y, 0.0)
	# 生成后 0.16s 起即可被玩家吸附拾取
	if _age < 0.16:
		return

	var target_player: Node3D = null
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	for node: Node in players:
		if is_instance_valid(node) and node is Node3D:
			target_player = node as Node3D
			break
	if target_player == null:
		return
	if target_player.has_method("can_add_bomb") and not bool(target_player.call("can_add_bomb")):
		return

	var p_center: Vector3 = target_player.global_position + Vector3(0.0, 0.85, 0.0)
	var to_p: Vector3 = p_center - global_position
	var dist: float = to_p.length()

	var magnet_mult: float = RunState.build.get_magnet_mult() if RunState.build != null else 1.0
	if dist <= Tuning.BOMB_PICKUP_MAGNET_RADIUS * magnet_mult:
		_magnetizing = true

	if _magnetizing:
		freeze = true
		collision_layer = 0
		collision_mask = 0
		var step: float = 16.0 * delta
		if dist <= step + 0.45:
			_collect(target_player)
		else:
			global_position += to_p.normalized() * step


func _collect(player_node: Node3D) -> void:
	if _collected:
		return
	_collected = true
	var added: int = 0
	if player_node.has_method("add_bombs"):
		added = int(player_node.call("add_bombs", 1))
	if added > 0:
		SFX.play("bomb_pickup")
		FX.spawn_popup(player_node.global_position + Vector3(0.0, 1.8, 0.0), "+1 炸弹", false, Palette.EXPLOSION_SHOCKWAVE)
	queue_free()

class_name PickupItem
extends RigidBody3D

# 通用可拾取掉落物（M4-1）：
# - KIND_CASH：警察掉落的钞票/金币，靠近自动吸附加钱（吃命运之轮加成）
# - KIND_MEDKIT：急救包（回 20 血），玩家未满血且靠近时自动吸附
# - KIND_BOMB：炸弹补给（+1），玩家未满炸弹上限且靠近时自动吸附

const KIND_CASH: int = 0
const KIND_MEDKIT: int = 1
const KIND_BOMB: int = 2
const KIND_FRUIT: int = 3 # 皇后的石榴：回血，满血时吃涨血量上限

var kind: int = KIND_CASH
var cash_value: int = 50

var _age: float = 0.0
var _hover_phase: float = 0.0
var _landed: bool = false
var _magnetizing: bool = false
var _pull: float = 12.0
var _collected: bool = false
var _visual_root: Node3D = null
var _built: bool = false


func is_magnetizing() -> bool:
	return _magnetizing or _collected


func _ready() -> void:
	add_to_group(&"pickups")
	_register_kind_groups()
	if not _built:
		_build_visual()


func setup(p_kind: int, initial_vel: Vector3, p_cash_value: int = 50) -> void:
	kind = p_kind
	cash_value = maxi(p_cash_value, 1)
	_hover_phase = randf_range(0.0, TAU)
	# 第 7 层（64），只与地面/墙体（1）碰撞
	collision_layer = 64
	collision_mask = 1
	mass = 0.25
	linear_damp = 1.8
	angular_damp = 2.4
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.34
	phys.friction = 0.65
	physics_material_override = phys

	if is_inside_tree():
		_register_kind_groups()
	if not _built:
		_build_visual()
	linear_velocity = initial_vel
	angular_velocity = Vector3(randf_range(-4.5, 4.5), randf_range(-6.5, 6.5), randf_range(-4.5, 4.5))


func _register_kind_groups() -> void:
	if kind == KIND_CASH:
		add_to_group(&"cash_pickups")
	elif kind == KIND_MEDKIT:
		add_to_group(&"supply_pickups")
		add_to_group(&"medkit_pickups")
	elif kind == KIND_BOMB:
		add_to_group(&"supply_pickups")
		add_to_group(&"bomb_pickups")


func _build_visual() -> void:
	_built = true
	_visual_root = Node3D.new()
	_visual_root.name = "PickupVisual"
	add_child(_visual_root)

	var ring_col: Color = Palette.COIN
	if kind == KIND_CASH:
		ring_col = Palette.COIN
		# 钞票捆 + 金色束带
		var bill_mat := StandardMaterial3D.new()
		bill_mat.albedo_color = Palette.CASH_BUNDLE_GREEN
		bill_mat.emission_enabled = true
		bill_mat.emission = Palette.CASH_BUNDLE_GREEN
		bill_mat.emission_energy_multiplier = 0.75
		bill_mat.roughness = 0.45
		ProcTextures.apply_outline(bill_mat, true)

		var bill := MeshInstance3D.new()
		var b_box := BoxMesh.new()
		b_box.size = Vector3(0.36, 0.14, 0.20)
		bill.mesh = b_box
		bill.material_override = bill_mat
		_visual_root.add_child(bill)

		var band_mat := StandardMaterial3D.new()
		band_mat.albedo_color = Palette.COIN
		band_mat.emission_enabled = true
		band_mat.emission = Palette.COIN
		band_mat.emission_energy_multiplier = 2.2
		band_mat.roughness = 0.25

		var band := MeshInstance3D.new()
		var band_box := BoxMesh.new()
		band_box.size = Vector3(0.09, 0.155, 0.215)
		band.mesh = band_box
		band.material_override = band_mat
		_visual_root.add_child(band)
	elif kind == KIND_MEDKIT:
		ring_col = Palette.MEDKIT_CROSS
		# 白色急救盒 + 醒目绿十字
		var box_mat := StandardMaterial3D.new()
		box_mat.albedo_color = Palette.MEDKIT_WHITE
		box_mat.roughness = 0.35
		ProcTextures.apply_outline(box_mat, true)

		var kit := MeshInstance3D.new()
		var k_box := BoxMesh.new()
		k_box.size = Vector3(0.38, 0.24, 0.28)
		kit.mesh = k_box
		kit.material_override = box_mat
		_visual_root.add_child(kit)

		var cross_mat := StandardMaterial3D.new()
		cross_mat.albedo_color = Palette.MEDKIT_CROSS
		cross_mat.emission_enabled = true
		cross_mat.emission = Palette.MEDKIT_CROSS
		cross_mat.emission_energy_multiplier = 2.4
		cross_mat.roughness = 0.20

		var c_h := MeshInstance3D.new()
		var ch_box := BoxMesh.new()
		ch_box.size = Vector3(0.22, 0.04, 0.07)
		c_h.mesh = ch_box
		c_h.position = Vector3(0.0, 0.125, 0.0)
		c_h.material_override = cross_mat
		_visual_root.add_child(c_h)

		var c_v := MeshInstance3D.new()
		var cv_box := BoxMesh.new()
		cv_box.size = Vector3(0.07, 0.04, 0.18)
		c_v.mesh = cv_box
		c_v.position = Vector3(0.0, 0.125, 0.0)
		c_v.material_override = cross_mat
		_visual_root.add_child(c_v)

		var cf_h := MeshInstance3D.new()
		var cfh_box := BoxMesh.new()
		cfh_box.size = Vector3(0.18, 0.055, 0.03)
		cf_h.mesh = cfh_box
		cf_h.position = Vector3(0.0, 0.0, 0.145)
		cf_h.material_override = cross_mat
		_visual_root.add_child(cf_h)

		var cf_v := MeshInstance3D.new()
		var cfv_box := BoxMesh.new()
		cfv_box.size = Vector3(0.055, 0.16, 0.03)
		cf_v.mesh = cfv_box
		cf_v.position = Vector3(0.0, 0.0, 0.145)
		cf_v.material_override = cross_mat
		_visual_root.add_child(cf_v)
	elif kind == KIND_FRUIT:
		ring_col = Color("#e2434b")
		var fr_mat := StandardMaterial3D.new()
		fr_mat.albedo_color = Color("#c8202b")
		fr_mat.emission_enabled = true
		fr_mat.emission = Color("#c8202b")
		fr_mat.emission_energy_multiplier = 0.5
		ProcTextures.apply_outline(fr_mat, true)
		var fruit := MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.2
		fs.height = 0.36
		fs.radial_segments = 12
		fs.rings = 6
		fruit.mesh = fs
		fruit.material_override = fr_mat
		_visual_root.add_child(fruit)
		var cr_mat := StandardMaterial3D.new()
		cr_mat.albedo_color = Color("#d9a63c")
		var crown := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.1
		cc.bottom_radius = 0.05
		cc.height = 0.1
		cc.radial_segments = 6
		crown.mesh = cc
		crown.material_override = cr_mat
		crown.position.y = 0.2
		_visual_root.add_child(crown)
	else:
		ring_col = Palette.EXPLOSION_FIRE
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
	ring_inst.position = Vector3(0.0, -0.13, 0.0)
	ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	ring_mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.84)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.emission_enabled = true
	ring_mat.emission = ring_col
	ring_mat.emission_energy_multiplier = 1.9
	ring_inst.material_override = ring_mat
	_visual_root.add_child(ring_inst)

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.16
	col.shape = shape
	add_child(col)


func merge_cash(other: PickupItem) -> bool:
	if other == self or kind != KIND_CASH or other.kind != KIND_CASH:
		return false
	if not _landed or not other._landed or is_magnetizing() or other.is_magnetizing():
		return false
	if is_queued_for_deletion() or other.is_queued_for_deletion() or has_meta("auto_collect") or other.has_meta("auto_collect"):
		return false
	if global_position.distance_squared_to(other.global_position) > Tuning.CASH_MERGE_RADIUS ** 2:
		return false
	cash_value += other.cash_value
	_age = minf(_age, other._age)
	other._collected = true
	other.queue_free()
	if not _visual_root.has_node("钱袋"):
		_visual_root.scale = Vector3.ONE * Tuning.CASH_MERGED_SCALE
		var bag := MeshInstance3D.new()
		bag.name = "钱袋"
		var mesh := SphereMesh.new()
		mesh.radius = Tuning.CASH_BAG_RADIUS
		mesh.height = Tuning.CASH_BAG_HEIGHT
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Palette.COIN
		mesh.material = mat
		bag.mesh = mesh
		bag.position.y = Tuning.CASH_BAG_RADIUS
		_visual_root.add_child(bag)
		var mark := Label3D.new()
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.text = "¥"
		mark.position.y = Tuning.CASH_BAG_HEIGHT
		bag.add_child(mark)
	return true


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	var keep_medkit_forever: bool = (kind == KIND_MEDKIT and RunState.build != null and RunState.build.has_item("meme_wild_dog_milk"))
	if not keep_medkit_forever and _age > 45.0:
		queue_free()
		return

	if not _magnetizing and FX.is_out(global_position, 0.2): # 飞出画框的拉回来，不然捡不到
		global_position = FX.keep_in(global_position, 1.0)
		linear_velocity = Vector3(0.0, linear_velocity.y, 0.0)
	if not _landed and not _magnetizing and _age > 0.30 and linear_velocity.length_squared() < 0.18:
		_landed = true
		freeze = true
		rotation = Vector3.ZERO
		var gy: float = FX.sample_ground_y(global_position, 0.0)
		global_position.y = maxf(global_position.y, gy + 0.22)
		if kind == KIND_CASH:
			for candidate in get_tree().get_nodes_in_group("cash_pickups"):
				if candidate is PickupItem and candidate.merge_cash(self):
					return

	if _visual_root != null:
		if _landed and not _magnetizing:
			_visual_root.rotation.y += delta * 2.4
			_visual_root.position.y = sin(_age * 3.6 + _hover_phase) * 0.07
		elif _magnetizing:
			_visual_root.rotation.y += delta * 9.0
			_visual_root.position.y = 0.0
		else:
			_visual_root.rotation.y += delta * 2.8

	if _age < 0.18:
		return

	var target_player: Node3D = null
	for node: Node in get_tree().get_nodes_in_group(&"player"):
		if is_instance_valid(node) and node is Node3D:
			target_player = node as Node3D
			break
	if target_player == null:
		return

	var p_center: Vector3 = target_player.global_position + Vector3(0.0, 0.85, 0.0)
	var to_p: Vector3 = p_center - global_position
	var dist: float = to_p.length()
	if not keep_medkit_forever and dist > 85.0:
		queue_free()
		return

	if kind == KIND_MEDKIT:
		if target_player.has_method("can_heal") and not bool(target_player.call("can_heal")):
			return
	elif kind == KIND_BOMB:
		if target_player.has_method("can_add_bomb") and not bool(target_player.call("can_add_bomb")):
			return

	var magnet_mult: float = RunState.build.get_magnet_mult() if RunState.build != null else 1.0
	if dist <= Tuning.PICKUP_MAGNET_RADIUS * magnet_mult:
		_magnetizing = true

	if _magnetizing:
		freeze = true
		collision_layer = 0
		collision_mask = 0
		_pull = minf(_pull + 60.0 * delta, 42.0) # 越飞越快，冲刺着跑也追得上
		var step: float = _pull * delta
		if dist <= step + 0.45:
			_collect(target_player)
		else:
			global_position += to_p.normalized() * step


func _collect(player_node: Node3D) -> void:
	if _collected:
		return
	_collected = true
	if kind == KIND_FRUIT:
		if is_instance_valid(FateRuntime.current):
			FateRuntime.current.eat_fruit()
		queue_free()
		return
	if kind == KIND_CASH:
		var mult: float = RunState.build.get_coin_mult(false) if RunState.build != null else 1.0
		var earned: int = maxi(1, int(roundf(float(cash_value) * mult)))
		RunState.add_cash(earned)
		SFX.play("shard_pickup", -2.0, 1.25)
		FX.spawn_popup(player_node.global_position + Vector3(0.0, 1.75, 0.0), "+¥%d" % earned, false, Palette.COIN)
	elif kind == KIND_MEDKIT:
		var healed: int = 0
		var has_dog_milk: bool = (RunState.build != null and RunState.build.has_item("meme_wild_dog_milk"))
		var milk_mult: float = Tuning.MEME_WILD_DOG_MILK_HEAL_MULT if has_dog_milk else 1.0
		if player_node.has_method("heal"):
			healed = int(player_node.call("heal", roundi(Tuning.MEDKIT_HEAL_AMOUNT * float(player_node.get_meta("nailong_food_heal", 1.0)) * milk_mult)))
		if healed > 0:
			SFX.play("bomb_pickup", 0.0, 1.22)
			FX.spawn_sparks(player_node.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 12, Palette.MEDKIT_CROSS)
			FX.spawn_popup(player_node.global_position + Vector3(0.0, 1.9, 0.0), "+%d HP" % healed, true, Palette.MEDKIT_CROSS)
			if has_dog_milk:
				FX.spawn_popup(player_node.global_position + Vector3(0.0, 2.35, 0.0), "保质期：永久", true, Color(1.0, 0.96, 0.72))
				RunState.build.notify_meme_triggered("wild_dog_milk", player_node.global_position)
	else:
		var added: int = 0
		if player_node.has_method("add_bombs"):
			added = int(player_node.call("add_bombs", 1))
		if added > 0:
			SFX.play("bomb_pickup")
			FX.spawn_popup(player_node.global_position + Vector3(0.0, 1.8, 0.0), "+1 炸弹", false, Palette.EXPLOSION_SHOCKWAVE)
	queue_free()

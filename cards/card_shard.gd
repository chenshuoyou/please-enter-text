class_name CardShard
extends RigidBody3D

# 3D 卡牌碎片掉落物：
# 一小片发光薄片，砸碎家具/墙板时按材质弹出落地，落地后轻微上下浮动、自转
# 玩家进入 3m（磁铁道具为 6m）范围内自动加速飞向玩家并吸收

var arcana_id: int = ArcanaDefs.TOWER
var _age: float = 0.0
var _hover_phase: float = 0.0
var _landed: bool = false
var _magnetizing: bool = false
var _pull: float = 12.0
var _collected: bool = false
var _magnet_triggered_far: bool = false
var _visual_root: Node3D = null
var _card_mat: StandardMaterial3D = null
var _ring_mat: StandardMaterial3D = null
var _built: bool = false


func is_magnetizing() -> bool:
	return _magnetizing or _collected


func _ready() -> void:
	add_to_group(&"card_shards")
	if not _built:
		_build_visual()


func setup(p_arcana_id: int, initial_vel: Vector3) -> void:
	arcana_id = clampi(p_arcana_id, 0, ArcanaDefs.ARCANA_COUNT - 1)
	_hover_phase = randf_range(0.0, TAU)
	# 第 7 层（64），只与地面/墙体（1）碰撞，不阻挡玩家或警察
	collision_layer = 64
	collision_mask = 1
	mass = 0.20
	linear_damp = 1.8
	angular_damp = 2.6
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.36
	phys.friction = 0.65
	physics_material_override = phys

	if not _built:
		_build_visual()
	else:
		_apply_arcana_color()
	linear_velocity = initial_vel
	angular_velocity = Vector3(randf_range(-5.0, 5.0), randf_range(-7.0, 7.0), randf_range(-5.0, 5.0))


static var _keep: Array[Material] = [] # 三种材质各留一份常驻：最后一张碎卡被捡走后着色器会跟着释放，下一张掉出来又要重新编译，每次都卡一下


func _build_visual() -> void:
	_built = true
	var col: Color = ArcanaDefs.get_arcana_color(arcana_id)

	_visual_root = Node3D.new()
	_visual_root.name = "ShardVisual"
	add_child(_visual_root)

	# 发光卡片薄片本体（微倾立起，旋转时闪耀）
	var card_inst := MeshInstance3D.new()
	var card_box := BoxMesh.new()
	card_box.size = Vector3(0.24, 0.34, 0.026)
	card_inst.mesh = card_box
	card_inst.rotation = Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(10.0))
	card_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_card_mat = StandardMaterial3D.new()
	_card_mat.albedo_color = col
	_card_mat.metallic = 0.55
	_card_mat.roughness = 0.22
	_card_mat.emission_enabled = true
	_card_mat.emission = col
	_card_mat.emission_energy_multiplier = 2.1
	card_inst.material_override = _card_mat
	_visual_root.add_child(card_inst)

	# 中心金色菱形核心微标
	var core_inst := MeshInstance3D.new()
	var core_box := BoxMesh.new()
	core_box.size = Vector3(0.11, 0.11, 0.034)
	core_inst.mesh = core_box
	core_inst.rotation = Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(55.0))
	core_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Palette.TAROT_GOLD_BRIGHT
	gold_mat.emission_enabled = true
	gold_mat.emission = Palette.TAROT_GOLD_LINE
	gold_mat.emission_energy_multiplier = 2.6
	gold_mat.roughness = 0.18
	core_inst.material_override = gold_mat
	_visual_root.add_child(core_inst)

	# 底部微弱光圈便于在地面碎块堆中辨认
	var glow_plane := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.56, 0.56)
	glow_plane.mesh = plane
	glow_plane.position = Vector3(0.0, -0.14, 0.0)
	glow_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.emission_enabled = true
	_ring_mat.emission = col
	_ring_mat.emission_energy_multiplier = 1.6
	glow_plane.material_override = _ring_mat
	_visual_root.add_child(glow_plane)
	if _keep.is_empty():
		_keep = [_card_mat, gold_mat, _ring_mat]

	var col_shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.16
	col_shape.shape = sph
	add_child(col_shape)


func _apply_arcana_color() -> void:
	var col: Color = ArcanaDefs.get_arcana_color(arcana_id)
	if _card_mat != null:
		_card_mat.albedo_color = col
		_card_mat.emission = col
	if _ring_mat != null:
		_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
		_ring_mat.emission = col


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta

	# 落地停稳后改为轻微悬浮与自转
	if not _landed and not _magnetizing and _age > 0.32 and linear_velocity.length_squared() < 0.18:
		_landed = true
		freeze = true
		rotation = Vector3.ZERO
		var gy: float = FX.sample_ground_y(global_position, 0.0)
		global_position.y = maxf(global_position.y, gy + 0.24)

	if _visual_root != null:
		if _landed and not _magnetizing:
			_visual_root.rotation.y += delta * 2.6
			_visual_root.position.y = sin(_age * 3.8 + _hover_phase) * 0.09
		elif _magnetizing:
			_visual_root.rotation.y += delta * 9.5
			_visual_root.position.y = 0.0
		else:
			_visual_root.rotation.y += delta * 3.2

	# 生成 0.18s 后可被玩家吸附
	if _age < 0.18:
		return

	var target_player: Node3D = null
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	for node: Node in players:
		if is_instance_valid(node) and node is Node3D:
			target_player = node as Node3D
			break
	if target_player == null:
		return

	var p_center: Vector3 = target_player.global_position + Vector3(0.0, 0.85, 0.0)
	var to_p: Vector3 = p_center - global_position
	var dist: float = to_p.length()

	var base_r: float = Tuning.SHARD_MAGNET_RADIUS
	var magnet_r: float = base_r * RunState.build.get_magnet_mult()
	if dist <= magnet_r:
		if not _magnetizing and dist > base_r and RunState.build.has_item("magnet"):
			_magnet_triggered_far = true
		_magnetizing = true

	if _magnetizing:
		freeze = true
		collision_layer = 0
		collision_mask = 0
		_pull = minf(_pull + 60.0 * delta, 42.0)
		var pull_spd: float = _pull
		var step: float = pull_spd * delta
		if dist <= step + 0.42:
			_collect(target_player)
		else:
			global_position += to_p.normalized() * step


func _collect(player_node: Node3D) -> void:
	if _collected:
		return
	_collected = true
	var pitch: float = RunState.build.collect_shard(arcana_id)
	SFX.play("shard_pickup", -1.5, pitch)
	var col: Color = ArcanaDefs.get_arcana_color(arcana_id)
	FX.spawn_sparks(player_node.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 6, col)
	if _magnet_triggered_far:
		RunState.build.notify_item_triggered("magnet", player_node.global_position)
	queue_free()

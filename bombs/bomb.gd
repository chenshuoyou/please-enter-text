class_name Bomb
extends RigidBody3D

# 投掷 / 脚下放置炸弹：
# - 右键投掷：抛物线飞到鼠标落点（最远 9m），落地弹一两下并滚动，落地发"咚"，引信 1.5s
# - Q 键脚下放置：落在移动方向身后 0.4m，引信 0.7s（专用于炸弹跳）
# - 顶部红灯越闪越快，引信滴滴声越来越急；受其他爆炸波及时 0.1~0.2s 连锁引爆

signal detonated(world_pos: Vector3)

var fuse_total: float = 1.5
var fuse_left: float = 1.5
var is_jump_bomb: bool = false
var blast_radius_override: float = -1.0
var no_self_damage: bool = false
var is_cluster_child: bool = false
var air_thrown: bool = false

var _detonated: bool = false
var _defusing_by: Node = null
var _beep_timer: float = 0.0
var _led_on_timer: float = 0.0
var _bounce_sfx_cd: float = 0.0
var _has_landed: bool = false

var _led_mat: StandardMaterial3D = null
var _body_mat: StandardMaterial3D = null
var _visual_root: Node3D = null
var _built: bool = false


func _ready() -> void:
	add_to_group(&"bombs")
	if not _built:
		_build_bomb_mesh()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func setup_throw(start_pos: Vector3, target_pos: Vector3, p_fuse: float) -> void:
	fuse_total = maxf(p_fuse, 0.15)
	fuse_left = fuse_total
	is_jump_bomb = false
	_configure_physics()
	global_position = start_pos

	# 计算抛物线初速度，使炸弹精准落在目标点附近再弹一两下
	var dx: float = target_pos.x - start_pos.x
	var dz: float = target_pos.z - start_pos.z
	var flat_dist: float = sqrt(dx * dx + dz * dz)
	var clamped_dist: float = minf(flat_dist, Tuning.BOMB_THROW_MAX_DIST)
	if flat_dist > 0.001 and flat_dist > clamped_dist:
		var ratio: float = clamped_dist / flat_dist
		dx *= ratio
		dz *= ratio
	var dy: float = (target_pos.y + 0.18) - start_pos.y
	var g: float = 9.8 * Tuning.BOMB_GRAVITY_SCALE
	var flight_t: float = clampf(0.28 + clamped_dist * 0.055, 0.28, 0.78)
	if target_pos.y >= 2.2:
		flight_t = clampf(0.18 + clamped_dist * 0.042, 0.18, 0.56)
	var vx: float = dx / flight_t
	var vz: float = dz / flight_t
	var vy: float = (dy + 0.5 * g * flight_t * flight_t) / flight_t
	linear_velocity = Vector3(vx, vy, vz)
	angular_velocity = Vector3(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0), randf_range(-8.0, 8.0))
	_beep_timer = 0.12


func setup_drop(drop_pos: Vector3, p_fuse: float) -> void:
	fuse_total = maxf(p_fuse, 0.15)
	fuse_left = fuse_total
	is_jump_bomb = true
	_configure_physics()
	global_position = drop_pos
	linear_velocity = Vector3(0.0, -0.4, 0.0)
	angular_velocity = Vector3.ZERO
	linear_damp = 2.8
	angular_damp = 3.0
	_beep_timer = 0.04


func _configure_physics() -> void:
	# 第 7 层（64），只与地面/墙体（1）和家具（4）碰撞，不卡住玩家或警察
	collision_layer = 64
	collision_mask = 1 | 4
	mass = 0.85
	gravity_scale = Tuning.BOMB_GRAVITY_SCALE
	linear_damp = 0.65
	angular_damp = 0.85
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true

	var phys := PhysicsMaterial.new()
	phys.bounce = Tuning.BOMB_BOUNCE
	phys.friction = 0.55
	physics_material_override = phys

	if not _built:
		_build_bomb_mesh()


func _build_bomb_mesh() -> void:
	_built = true
	_visual_root = Node3D.new()
	_visual_root.name = "BombVisual"
	add_child(_visual_root)

	# 铁球主体
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Palette.BOMB_BODY
	_body_mat.metallic = 0.55
	_body_mat.roughness = 0.36
	ProcTextures.apply_outline(_body_mat, true)

	var body := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.19
	sph.height = 0.38
	sph.radial_segments = 14
	sph.rings = 8
	body.mesh = sph
	body.material_override = _body_mat
	_visual_root.add_child(body)

	# 顶部金属座与引信管
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Palette.BOMB_CAP
	cap_mat.metallic = 0.65
	cap_mat.roughness = 0.28
	ProcTextures.apply_outline(cap_mat, true)

	var cap := MeshInstance3D.new()
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.075
	cap_cyl.bottom_radius = 0.095
	cap_cyl.height = 0.09
	cap_cyl.radial_segments = 10
	cap.mesh = cap_cyl
	cap.position = Vector3(0.0, 0.18, 0.0)
	cap.material_override = cap_mat
	_visual_root.add_child(cap)

	# 闪烁红灯（越接近引爆越快）
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Palette.BOMB_LED_ON
	_led_mat.emission_enabled = true
	_led_mat.emission = Palette.BOMB_LED_ON
	_led_mat.emission_energy_multiplier = 3.2
	_led_mat.roughness = 0.15

	var led := MeshInstance3D.new()
	var led_sph := SphereMesh.new()
	led_sph.radius = 0.068
	led_sph.height = 0.136
	led_sph.radial_segments = 10
	led_sph.rings = 6
	led.mesh = led_sph
	led.position = Vector3(0.0, 0.24, 0.0)
	led.material_override = _led_mat
	_visual_root.add_child(led)

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.19
	col.shape = shape
	add_child(col)


func trigger_chain_detonate(delay_sec: float) -> void:
	if _detonated:
		return
	var clamped_d: float = clampf(delay_sec, 0.08, 0.25)
	if fuse_left > clamped_d:
		fuse_left = clamped_d
	_beep_timer = 0.0


func is_in_air() -> bool:
	return not _has_landed and global_position.y > 0.35


func is_detonated() -> bool:
	return _detonated


func set_defusing(active: bool, defuser: Node = null) -> void:
	_defusing_by = defuser if active else null


func get_defuser() -> Node:
	return _defusing_by if is_instance_valid(_defusing_by) else null


func force_detonate_now() -> void:
	_defusing_by = null
	_detonate_now()


func defuse_as_dud() -> void:
	if _detonated:
		return
	_detonated = true
	_defusing_by = null
	FX.spawn_smoke(global_position + Vector3(0.0, 0.25, 0.0), 6)
	queue_free()


func _on_body_entered(_body: Node) -> void:
	if _detonated:
		return
	_has_landed = true
	if _bounce_sfx_cd <= 0.0 and linear_velocity.length() > 1.1:
		_bounce_sfx_cd = 0.14
		SFX.play("bomb_bounce", -2.0)


func _process(delta: float) -> void:
	if _detonated:
		return

	if _bounce_sfx_cd > 0.0:
		_bounce_sfx_cd = maxf(0.0, _bounce_sfx_cd - delta)

	# 正在被拆弹专家拆弹时，暂停引信倒计时，闪烁青色提示灯
	if is_instance_valid(_defusing_by):
		if _led_mat != null:
			var blink_d: bool = sin(float(Time.get_ticks_msec()) * 0.03) > 0.0
			_led_mat.albedo_color = Color(0.2, 0.95, 1.0) if blink_d else Palette.BOMB_LED_OFF
			_led_mat.emission = Color(0.2, 0.95, 1.0)
			_led_mat.emission_energy_multiplier = 3.5 if blink_d else 0.2
		return

	fuse_left -= delta
	if fuse_left <= 0.0:
		_detonate_now()
		return

	# 空中扔出的炸弹飞近直升机时自动近炸引爆，命中直升机（-30）
	if not is_jump_bomb and is_inside_tree():
		for h_node: Node in get_tree().get_nodes_in_group(&"helicopters"):
			if not is_instance_valid(h_node) or not (h_node is Node3D):
				continue
			if h_node.has_method("is_destroyed") and bool(h_node.call("is_destroyed")):
				continue
			var h3d: Node3D = h_node as Node3D
			if global_position.distance_to(h3d.global_position) <= 2.45:
				_detonate_now()
				return

	# 引信越短，滴滴声间隔越短、音调越高、红灯闪得越急
	var urgency: float = clampf(1.0 - (fuse_left / maxf(fuse_total, 0.1)), 0.0, 1.0)
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		var next_interval: float = lerpf(0.36 if not is_jump_bomb else 0.20, 0.065, urgency * urgency)
		_beep_timer = next_interval
		_led_on_timer = minf(next_interval * 0.55, 0.075)
		var pitch: float = lerpf(1.0, 1.62, urgency)
		SFX.play("bomb_beep", -3.0, pitch)

	if _led_on_timer > 0.0:
		_led_on_timer = maxf(0.0, _led_on_timer - delta)

	var led_lit: bool = (_led_on_timer > 0.0) or (fuse_left < 0.12)
	if _led_mat != null:
		_led_mat.albedo_color = Palette.BOMB_LED_ON if led_lit else Palette.BOMB_LED_OFF
		_led_mat.emission_energy_multiplier = (4.8 if fuse_left < 0.25 else 3.2) if led_lit else 0.15

	# 临近爆炸轻微膨胀脉冲，增强读秒紧张感
	if _visual_root != null:
		var base_sc: float = 0.68 if is_cluster_child else 1.0
		var pulse: float = base_sc * (1.0 + (0.14 if led_lit else 0.0) * (0.4 + 0.6 * urgency))
		_visual_root.scale = Vector3(pulse, pulse, pulse)


func _detonate_now() -> void:
	if _detonated:
		return
	_detonated = true
	var blast_pos: Vector3 = global_position
	detonated.emit(blast_pos)

	var base_r: float = blast_radius_override
	if base_r <= 0.0:
		var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
		base_r = Tuning.BOMB_BLAST_RADIUS * rad_mult

	var tree: SceneTree = get_tree()
	if tree != null:
		ExplosionSystem.detonate(tree, blast_pos, base_r, false, self, no_self_damage, true)

	# 黎曼之柱由街区统一在「有东西爆炸」时生成（block._on_explosion_occurred），这里不再多造一排

	# 集束炸弹道具：主炸弹爆炸后再分裂出 3 颗半径减半的小炸弹
	if not is_cluster_child and RunState.build != null and RunState.build.has_item("cluster_bomb"):
		_spawn_cluster_children(blast_pos, base_r * Tuning.ITEM_CLUSTER_RADIUS_MULT)
		RunState.build.notify_item_triggered("cluster_bomb", blast_pos)
	# 16 号梗卡『依托答辩』：玩家炸弹爆炸处留下一坨答辩 5 秒（警察踩上减速 50%）
	if not is_cluster_child and RunState.build != null and RunState.build.has_item("meme_yituo") and tree != null:
		var pl: Node = tree.get_first_node_in_group(&"player")
		if is_instance_valid(pl) and pl.has_method("get_meme_runtime"):
			var mr: Node = pl.call("get_meme_runtime") as Node
			if is_instance_valid(mr) and mr.has_method("spawn_yituo_patch"):
				mr.call("spawn_yituo_patch", blast_pos)
	queue_free()


func _spawn_cluster_children(origin: Vector3, child_radius: float) -> void:
	var target_layer: Node3D = FX.get_bombs_layer()
	if not is_instance_valid(target_layer):
		return
	var bomb_script: GDScript = get_script() as GDScript
	if bomb_script == null:
		return
	var cnt: int = maxi(1, Tuning.ITEM_CLUSTER_COUNT)
	var base_ang: float = randf_range(0.0, TAU)
	for i: int in range(cnt):
		var ang: float = base_ang + TAU * float(i) / float(cnt) + randf_range(-0.28, 0.28)
		var dist: float = randf_range(2.2, 3.3)
		var start_p: Vector3 = origin + Vector3(cos(ang) * 0.25, 0.35, sin(ang) * 0.25)
		var land_p: Vector3 = origin + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		land_p.y = FX.sample_ground_y(land_p, 0.0)
		var child: Bomb = bomb_script.new() as Bomb
		child.name = "Bomb_Cluster_%d_%d" % [Time.get_ticks_msec(), i]
		child.is_cluster_child = true
		child.blast_radius_override = maxf(child_radius, 0.8)
		child.no_self_damage = no_self_damage
		target_layer.add_child(child)
		child.setup_throw(start_p, land_p, Tuning.ITEM_CLUSTER_FUSE + randf_range(0.0, 0.14))

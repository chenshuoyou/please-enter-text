class_name Breakable
extends RigidBody3D

const MAX_BURNING: int = 18 # 全图同时燃烧家具上限
static var s_burning_list: Array = []

# 3D 可破坏家具：支持原有 5 种材质 + 保险柜/窗户/监控摄像头，支持尺寸变体、动静信号、食物掉落

signal window_broken(world_pos: Vector3, window_id: String)
signal camera_destroyed(pos: Vector3)
signal car_alarm_triggered(car: Breakable, world_pos: Vector3)
signal news_van_destroyed(van: Breakable, world_pos: Vector3)
signal car_hp_depleted_while_driven(car: Breakable)
signal car_hp_depleted_while_bomb(car: Breakable)

var mat_type: int = BreakableMaterials.Type.GLASS
var custom_id: String = ""
var building_id: String = ""
var value_mult: float = 1.0
var size: Vector3 = Vector3(0.9, 1.2, 0.5)
var max_hp: int = 3
var hp: int = 3
var hit_coins: int = 5
var break_coins: int = 60
var is_big: bool = false
var lock_tilt: bool = true
var hit_sfx: String = "glass_hit"
var break_sfx: String = "glass_break"
var noise_hit: float = 8.0
var noise_break: float = 25.0

var _initialized: bool = false
var _is_broken: bool = false
var _visual_root: Node3D = null
var _flash_materials: Array[StandardMaterial3D] = []
var _flash_orig_states: Array[Dictionary] = []
var _flash_timer: float = 0.0
var _visual_scale: Vector3 = Vector3.ONE
var _jitter_timer: float = 0.0
var _collision_cooldown: float = 0.0
var _prev_velocity: Vector3 = Vector3.ZERO
var _prev_ang_velocity: Vector3 = Vector3.ZERO

# 材质专属动态引用
const _MAX_CRACK_HITS: int = 8
const _VisionConeScript = preload("res://world/vision_cone.gd")

var _cam_vision_cone: VisionCone3D = null
var _cam_sight_timer: float = 0.0

var _glass_image: Image = null
var _glass_texture: ImageTexture = null
var _glass_hit_uvs: Array[Vector2] = []
var _cloth_image: Image = null
var _cloth_texture: ImageTexture = null
var _metal_mesh_inst: MeshInstance3D = null
var _metal_mesh: ArrayMesh = null
var _leaf_color: Color = Color("#4f8a45") # 树叶颜色（只有树用）
var _metal_material: StandardMaterial3D = null
var _metal_seam_inst: MeshInstance3D = null
var _metal_handles: Array[Dictionary] = []
var _metal_handles_detached: int = 0
var _metal_hit_count: int = 0
var _metal_base_scale_y: float = 1.0
var _metal_base_scale_xz: float = 1.0
var _metal_anim_scale_y: float = 1.0
var _metal_anim_scale_xz: float = 1.0
var _metal_target_tilt: Vector2 = Vector2.ZERO
var _metal_anim_tilt: Vector2 = Vector2.ZERO
var _metal_squash_tween: Tween = null
var _tv_screen_mat: ShaderMaterial = null
var _tv_screen_crack_mat: ShaderMaterial = null
var _tv_screen_center: Vector3 = Vector3.ZERO
var _tv_screen_size: Vector2 = Vector2.ZERO
var _tv_damaged: bool = false
var _bookshelf_books: Array[Dictionary] = []
var _safe_door_root: Node3D = null
var _safe_door_mat: StandardMaterial3D = null
var _collision_shapes: Array[CollisionShape3D] = []

# M3-1 车辆警报 & 警车进场状态
var _car_headlight_mat: StandardMaterial3D = null
var _car_taillight_mat: StandardMaterial3D = null
var _siren_red_mat: StandardMaterial3D = null
var _siren_blue_mat: StandardMaterial3D = null
var _news_dish_pivot: Node3D = null
var _car_alarm_triggered: bool = false
var _car_alarm_timer: float = 0.0
var _car_alarm_pulse_timer: float = 0.0
var _car_flash_phase: float = 0.0
var _police_drive_active: bool = false
var _police_drive_start: Vector3 = Vector3.ZERO
var _police_drive_end: Vector3 = Vector3.ZERO
var _police_drive_elapsed: float = 0.0
var _police_drive_duration: float = 1.25
var _police_drive_callback: Callable = Callable()

# M3-2 汽车着火爆炸 & 煤气罐/炸药箱连锁引爆状态
var _car_burning: bool = false
var _car_burn_timer: float = 0.0
var _car_burn_fx_timer: float = 0.0
var _car_burn_sfx_timer: float = 0.0
var _car_burn_light: OmniLight3D = null
var _car_burn_dir: Vector3 = Vector3.RIGHT
var _explosive_fuse_active: bool = false
var _explosive_fuse_timer: float = 0.0
var _explosive_fuse_fx_timer: float = 0.0
var _explosive_dir: Vector3 = Vector3.RIGHT
var _supply_dropped: bool = false

# 玩家开车 & 跳车炸弹运行时状态
var _driven_by_player: bool = false
var _car_bomb_active: bool = false
var _car_low_hp_fx_timer: float = 0.0
var _car_low_hp_sfx_timer: float = 0.0
var _car_low_hp_light: OmniLight3D = null
var _car_hp_bar_root: Node3D = null
var _car_hp_bar_sprite: Sprite3D = null
var _car_hp_bar_img: Image = null
var _car_hp_bar_tex: ImageTexture = null
var _car_prompt_root: Node3D = null
var _car_prompt_bg: Sprite3D = null
var _car_prompt_label: Label3D = null
var _car_warn_label: Label3D = null

# M4-3 喷火器燃烧与家具传火状态
var _fire_active: bool = false
var _fire_timer: float = 0.0
var _fire_tick_timer: float = 0.0
var _fire_fx_timer: float = 0.0
var _fire_spread_timer: float = 0.0
var _fire_dmg_per_tick: int = 1
var _fire_spread_radius: float = 2.5
var _fire_double_cash: bool = false

# 通用 3D 裂纹/划痕叠加层状态
var _crack_mat: ShaderMaterial = null
var _crack_hit_points: PackedVector3Array = PackedVector3Array()
var _tv_screen_hit_points: PackedVector3Array = PackedVector3Array()
var _crack_hit_radii: PackedFloat32Array = PackedFloat32Array()
var _crack_target_radii: PackedFloat32Array = PackedFloat32Array()
var _crack_hit_dirs: PackedVector3Array = PackedVector3Array()
var _crack_active_hits: int = 0
var _crack_tweens: Array[Tween] = []


func init_material(p_mat_type: int, size_override: Vector3 = Vector3.ZERO, color_override: Color = Color.TRANSPARENT) -> void:
	mat_type = p_mat_type
	if color_override.a > 0.0:
		_leaf_color = color_override
	var spec: Dictionary = BreakableMaterials.get_spec(mat_type)
	size = size_override if size_override != Vector3.ZERO else (spec["size"] as Vector3)
	max_hp = int(spec["max_hp"])
	hit_coins = int(spec["hit_coins"])
	break_coins = int(spec["break_coins"])
	is_big = bool(spec["is_big"])
	mass = float(spec["mass"])
	lock_tilt = bool(spec["lock_tilt"])
	hit_sfx = String(spec["hit_sfx"])
	break_sfx = String(spec["break_sfx"])
	noise_hit = float(spec.get("noise_hit", 8.0))
	noise_break = float(spec.get("noise_break", 25.0))

	if mat_type == BreakableMaterials.Type.SAFE:
		max_hp = Tuning.SAFE_MAX_HP
		hit_coins = Tuning.SAFE_HIT_COINS
		break_coins = Tuning.SAFE_BREAK_COINS
		mass = Tuning.SAFE_MASS
	elif mat_type == BreakableMaterials.Type.WINDOW:
		max_hp = Tuning.WINDOW_MAX_HP
	elif mat_type == BreakableMaterials.Type.CAMERA:
		max_hp = Tuning.CAMERA_MAX_HP
	elif mat_type == BreakableMaterials.Type.CAR:
		max_hp = Tuning.CAR_MAX_HP
		mass = Tuning.CAR_MASS
		break_coins = Tuning.CAR_LOSS
		hit_coins = maxi(hit_coins, 120)
	elif mat_type == BreakableMaterials.Type.POLICE_CAR:
		max_hp = Tuning.POLICE_CAR_MAX_HP
		mass = Tuning.CAR_MASS
		break_coins = Tuning.POLICE_CAR_LOSS
		hit_coins = maxi(hit_coins, 180)
	elif mat_type == BreakableMaterials.Type.NEWS_VAN:
		max_hp = Tuning.NEWS_VAN_MAX_HP
		mass = Tuning.CAR_MASS * 1.15
		break_coins = Tuning.NEWS_VAN_LOSS
		hit_coins = maxi(hit_coins, 260)
		add_to_group(&"news_vans")
	elif mat_type == BreakableMaterials.Type.MOTO:
		max_hp = Tuning.TROOP_MOTO_VEHICLE_HP
		mass = 9.5
		break_coins = Tuning.TROOP_MOTO_VEHICLE_LOSS
		hit_coins = maxi(hit_coins, 120)
	elif mat_type == BreakableMaterials.Type.FENCE:
		max_hp = Tuning.FENCE_MAX_HP
	elif mat_type == BreakableMaterials.Type.GAS_CANISTER:
		max_hp = Tuning.GAS_CANISTER_MAX_HP
	elif mat_type == BreakableMaterials.Type.DYNAMITE_CRATE:
		max_hp = Tuning.DYNAMITE_CRATE_MAX_HP
	elif mat_type == BreakableMaterials.Type.FUEL_PUMP:
		max_hp = Tuning.FUEL_PUMP_MAX_HP
	elif mat_type == BreakableMaterials.Type.WOOD_CRATE:
		max_hp = Tuning.WOOD_CRATE_MAX_HP

	if mat_type != BreakableMaterials.Type.CAR and mat_type != BreakableMaterials.Type.POLICE_CAR and mat_type != BreakableMaterials.Type.NEWS_VAN and mat_type != BreakableMaterials.Type.MOTO:
		break_coins = maxi(10, int(roundf(float(break_coins) * Tuning.LOSS_FURNITURE_MULT)))
		if hit_coins > 0:
			hit_coins = maxi(5, int(roundf(float(hit_coins) * Tuning.LOSS_FURNITURE_MULT * 0.5)))
	hp = max_hp

	# 碰撞层：家具第 3 层（4），与世界（1）、玩家（2）、其他家具（4）碰撞
	if mat_type == BreakableMaterials.Type.WINDOW:
		collision_layer = 4
		collision_mask = 0
		freeze = true
		contact_monitor = false
	elif mat_type == BreakableMaterials.Type.CAMERA:
		collision_layer = 0
		collision_mask = 0
		freeze = true
		contact_monitor = false
	else:
		collision_layer = 4
		collision_mask = 1 | 2 | 4 | 32
		freeze = false
		contact_monitor = true
		max_contacts_reported = 8

	linear_damp = Tuning.BREAKABLE_LINEAR_DAMP
	angular_damp = Tuning.BREAKABLE_ANGULAR_DAMP if lock_tilt else Tuning.BREAKABLE_WOOD_ANGULAR_DAMP
	axis_lock_angular_x = lock_tilt
	axis_lock_angular_z = lock_tilt

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = Tuning.BREAKABLE_BOUNCE
	phys_mat.friction = Tuning.BREAKABLE_FRICTION
	physics_material_override = phys_mat

	# 构建 3D 外观与碰撞盒
	var built: Dictionary = FurnitureBuilder.build_furniture(mat_type, size, Tuning.ELECTRIC_SCREEN_EMISSION, color_override)
	_visual_root = built["visual_root"] as Node3D
	add_child(_visual_root)

	_flash_materials.assign(built["flash_materials"])
	_flash_orig_states.clear()
	for m: StandardMaterial3D in _flash_materials:
		_flash_orig_states.append({
			"enabled": m.emission_enabled,
			"color": m.emission,
			"energy": m.emission_energy_multiplier,
		})

	_glass_image = built["glass_image"] as Image
	_glass_texture = built["glass_texture"] as ImageTexture
	_glass_hit_uvs.clear()
	_cloth_image = built["cloth_image"] as Image
	_cloth_texture = built["cloth_texture"] as ImageTexture
	_metal_mesh_inst = built["metal_mesh_inst"] as MeshInstance3D
	_metal_mesh = built["metal_mesh"] as ArrayMesh
	_metal_material = built["metal_material"] as StandardMaterial3D
	_metal_seam_inst = built["metal_seam_inst"] as MeshInstance3D
	_metal_handles.assign(built["metal_handles"])
	_metal_handles_detached = 0
	_metal_hit_count = 0
	_metal_base_scale_y = 1.0
	_metal_base_scale_xz = 1.0
	_metal_anim_scale_y = 1.0
	_metal_anim_scale_xz = 1.0
	_metal_target_tilt = Vector2.ZERO
	_metal_anim_tilt = Vector2.ZERO
	_tv_screen_mat = built["tv_screen_mat"] as ShaderMaterial
	_tv_screen_crack_mat = built["tv_screen_crack_mat"] as ShaderMaterial
	_tv_screen_center = built["tv_screen_center"]
	_tv_screen_size = built["tv_screen_size"]
	_crack_mat = built["crack_mat"] as ShaderMaterial
	_bookshelf_books.assign(built["bookshelf_books"])
	_safe_door_root = built["safe_door_root"] as Node3D
	_safe_door_mat = built["safe_door_mat"] as StandardMaterial3D
	_car_headlight_mat = built["car_headlight_mat"] as StandardMaterial3D
	_car_taillight_mat = built["car_taillight_mat"] as StandardMaterial3D
	_siren_red_mat = built["siren_red_mat"] as StandardMaterial3D
	_siren_blue_mat = built["siren_blue_mat"] as StandardMaterial3D
	_news_dish_pivot = built.get("news_dish_pivot", null) as Node3D
	var news_live_lbl: Label3D = built.get("news_live_label", null) as Label3D
	if news_live_lbl != null:
		news_live_lbl.font = FX.get_ui_font()

	_init_crack_buffers()
	_configure_crack_materials()

	_collision_shapes.clear()
	var shapes: Array = built["collision_shapes"]
	for s_info: Dictionary in shapes:
		var col := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = s_info["size"]
		col.shape = box_shape
		col.position = s_info["offset"]
		add_child(col)
		_collision_shapes.append(col)

	_initialized = true


func _ready() -> void:
	add_to_group(&"breakables")
	if not _initialized:
		init_material(mat_type)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if mat_type == BreakableMaterials.Type.CAMERA:
		_setup_camera_vision_cone()
	_sync_crack_transform()


func _setup_camera_vision_cone() -> void:
	if _cam_vision_cone != null:
		return
	_cam_vision_cone = _VisionConeScript.new()
	_cam_vision_cone.name = "CameraVisionCone"
	# 摄像头挂在墙面高处，地面视野锥贴在正下方地面 y=0.038 处，沿摄像头镜头本地 +Z 展开
	_cam_vision_cone.position = Vector3(0.0, -global_position.y + 0.038, 0.0)
	add_child(_cam_vision_cone)
	_cam_vision_cone.setup(
		Tuning.CAMERA_VISION_RANGE,
		Tuning.CAMERA_VISION_HALF_ANGLE_DEG,
		Palette.CAMERA_CONE,
		Palette.CAMERA_CONE_ALERT,
		0.22,
		0.55,
		16,
		1.0
	)
	_cam_vision_cone.visible = not StageRun.active # 画中世界不讲潜行，墙上的监控不用再铺一块扇形
	call_deferred("refresh_camera_vision_cone")


func refresh_camera_vision_cone() -> void:
	if is_instance_valid(_cam_vision_cone) and not _is_broken:
		_cam_vision_cone.position.y = -global_position.y + 0.038
		_cam_vision_cone.rebuild_mesh(true)


func _init_crack_buffers() -> void:
	_crack_active_hits = 0
	_crack_hit_points.resize(_MAX_CRACK_HITS)
	_tv_screen_hit_points.resize(_MAX_CRACK_HITS)
	_crack_hit_radii.resize(_MAX_CRACK_HITS)
	_crack_target_radii.resize(_MAX_CRACK_HITS)
	_crack_hit_dirs.resize(_MAX_CRACK_HITS)
	_crack_tweens.resize(_MAX_CRACK_HITS)
	for i: int in range(_MAX_CRACK_HITS):
		_crack_hit_points[i] = Vector3.ZERO
		_tv_screen_hit_points[i] = Vector3.ZERO
		_crack_hit_radii[i] = 0.0
		_crack_target_radii[i] = 0.0
		_crack_hit_dirs[i] = Vector3.FORWARD
		_crack_tweens[i] = null


func _configure_crack_materials() -> void:
	if _crack_mat != null:
		_crack_mat.set_shader_parameter("hit_points", _crack_hit_points)
		_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)
		_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)
		_crack_mat.set_shader_parameter("hit_count", 0)
		_crack_mat.set_shader_parameter("damage", 0.0)
		_crack_mat.set_shader_parameter("surface_offset", Tuning.CRACK_SURFACE_OFFSET)
		match mat_type:
			BreakableMaterials.Type.GLASS, BreakableMaterials.Type.WINDOW:
				_crack_mat.set_shader_parameter("crack_width", Tuning.GLASS_CRACK_WIDTH)
				_crack_mat.set_shader_parameter("crack_scale", 6.0)
				_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
				_crack_mat.set_shader_parameter("emission_strength", Tuning.GLASS_CRACK_EMISSION)
				_crack_mat.set_shader_parameter("inner_edge_width", 0.48)
			BreakableMaterials.Type.WOOD, BreakableMaterials.Type.SHELF, BreakableMaterials.Type.BENCH, BreakableMaterials.Type.BLUEPRINT_TABLE, BreakableMaterials.Type.REGISTER, BreakableMaterials.Type.DYNAMITE_CRATE, BreakableMaterials.Type.WOOD_CRATE:
				_crack_mat.set_shader_parameter("crack_width", Tuning.WOOD_CRACK_WIDTH)
				_crack_mat.set_shader_parameter("crack_scale", Tuning.WOOD_CRACK_SCALE)
				_crack_mat.set_shader_parameter("grain_stretch", Vector3(Tuning.WOOD_GRAIN_STRETCH, 1.0, Tuning.WOOD_GRAIN_STRETCH))
				_crack_mat.set_shader_parameter("emission_strength", 0.0)
			BreakableMaterials.Type.CLOTH:
				_crack_mat.set_shader_parameter("crack_width", Tuning.CLOTH_CRACK_WIDTH)
				_crack_mat.set_shader_parameter("crack_scale", Tuning.CLOTH_CRACK_SCALE)
				_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
				_crack_mat.set_shader_parameter("inner_edge_width", Tuning.CLOTH_FLUFF_INNER_RATIO)
				_crack_mat.set_shader_parameter("emission_strength", 0.0)
			BreakableMaterials.Type.ELECTRIC:
				_crack_mat.set_shader_parameter("crack_width", Tuning.ELECTRIC_BODY_CRACK_WIDTH)
				_crack_mat.set_shader_parameter("crack_scale", Tuning.ELECTRIC_BODY_CRACK_SCALE)
				_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
				_crack_mat.set_shader_parameter("emission_strength", 0.0)
			BreakableMaterials.Type.METAL, BreakableMaterials.Type.SAFE, BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.VENDING_MACHINE, BreakableMaterials.Type.TRASH_CAN, BreakableMaterials.Type.MAILBOX, BreakableMaterials.Type.FUEL_PUMP:
				_crack_mat.set_shader_parameter("crack_width", Tuning.METAL_SCRATCH_WIDTH)
				_crack_mat.set_shader_parameter("crack_scale", 5.0)
				_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
				_crack_mat.set_shader_parameter("emission_strength", 0.0)

	if _tv_screen_crack_mat != null:
		_tv_screen_crack_mat.set_shader_parameter("hit_points", _tv_screen_hit_points)
		_tv_screen_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)
		_tv_screen_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)
		_tv_screen_crack_mat.set_shader_parameter("hit_count", 0)
		_tv_screen_crack_mat.set_shader_parameter("damage", 0.0)
		_tv_screen_crack_mat.set_shader_parameter("surface_offset", Tuning.CRACK_SURFACE_OFFSET)
		_tv_screen_crack_mat.set_shader_parameter("crack_width", Tuning.ELECTRIC_SCREEN_CRACK_WIDTH)
		_tv_screen_crack_mat.set_shader_parameter("crack_scale", 7.5)
		_tv_screen_crack_mat.set_shader_parameter("grain_stretch", Vector3.ONE)
		_tv_screen_crack_mat.set_shader_parameter("emission_strength", Tuning.ELECTRIC_SCREEN_CRACK_EMISSION)
		_tv_screen_crack_mat.set_shader_parameter("inner_edge_width", 0.45)


func _physics_process(delta: float) -> void:
	if _collision_cooldown > 0.0:
		_collision_cooldown = maxf(0.0, _collision_cooldown - delta)
	if not sleeping:
		_prev_velocity = linear_velocity
		_prev_ang_velocity = angular_velocity

	# 活着的监控摄像头持续检测视野锥内的玩家（先做 20m 粗距裁剪保帧率）
	if mat_type == BreakableMaterials.Type.CAMERA and not _is_broken and RunState.run_active and not RunState.run_ended:
		_cam_sight_timer -= delta
		if _cam_sight_timer <= 0.0:
			var step: float = 0.12
			_cam_sight_timer = step
			_check_camera_vision(step)


func _check_camera_vision(step_dt: float) -> void:
	var spotted: bool = false
	var world: World3D = get_world_3d()
	if world != null:
		var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
		for node: Node in players:
			if not (node is Node3D):
				continue
			var p: Node3D = node as Node3D
			var d_sq: float = global_position.distance_squared_to(p.global_position)
			if d_sq > 18.0 * 18.0:
				continue
			var target_pos: Vector3 = p.global_position + Vector3(0.0, 1.0, 0.0)
			var fwd_xz: Vector3 = global_transform.basis.z
			fwd_xz.y = 0.0
			if VisionCone3D.can_see_target(
				world.direct_space_state,
				global_position,
				fwd_xz,
				target_pos,
				Tuning.CAMERA_VISION_RANGE,
				deg_to_rad(Tuning.CAMERA_VISION_HALF_ANGLE_DEG),
				1
			):
				spotted = true
				Investigation.report_player_seen(p.global_position, Tuning.INVESTIGATION_CAMERA_SIGHT_RATE, step_dt)
				break
	if is_instance_valid(_cam_vision_cone):
		_cam_vision_cone.set_alert(spotted)


func _process(delta: float) -> void:
	if _visual_root == null:
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_flash(false)

	# 警车进场平稳滑行到停靠点，到达后解除冻结并回调生成警察
	if _police_drive_active:
		_police_drive_elapsed += delta
		var p: float = clampf(_police_drive_elapsed / maxf(_police_drive_duration, 0.05), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - p, 3.0)
		global_position = _police_drive_start.lerp(_police_drive_end, eased)
		if p >= 1.0:
			_police_drive_active = false
			freeze = false
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			if _police_drive_callback.is_valid():
				_police_drive_callback.call(self)
				_police_drive_callback = Callable()

	# 警车车顶红蓝警灯持续交替闪烁
	if (mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.MOTO) and not _is_broken and _flash_timer <= 0.0:
		_car_flash_phase += delta * Tuning.POLICE_CAR_SIREN_FREQ * TAU
		var red_on: bool = sin(_car_flash_phase) >= 0.0
		if _siren_red_mat != null:
			_siren_red_mat.emission_enabled = true
			_siren_red_mat.emission = Palette.SIREN_RED
			_siren_red_mat.emission_energy_multiplier = 3.8 if red_on else 0.18
		if _siren_blue_mat != null:
			_siren_blue_mat.emission_enabled = true
			_siren_blue_mat.emission = Palette.SIREN_BLUE
			_siren_blue_mat.emission_energy_multiplier = 0.18 if red_on else 3.8

	# 新闻采访车车顶卫星锅缓慢旋转 + LIVE 红色信号灯闪烁
	if mat_type == BreakableMaterials.Type.NEWS_VAN and not _is_broken:
		if is_instance_valid(_news_dish_pivot):
			_news_dish_pivot.rotation.y += delta * 1.15
		if _flash_timer <= 0.0 and _siren_red_mat != null:
			_car_flash_phase += delta * 2.8 * TAU
			var beacon_on: bool = sin(_car_flash_phase) >= 0.0
			_siren_red_mat.emission_enabled = true
			_siren_red_mat.emission = Palette.REPORTER_REC_RED
			_siren_red_mat.emission_energy_multiplier = 4.6 if beacon_on else 0.45

	# 停放车辆触发警报后：持续 6 秒车灯闪烁 + 报警声 + 大动静脉冲
	if _car_alarm_timer > 0.0 and not _is_broken:
		_car_alarm_timer = maxf(0.0, _car_alarm_timer - delta)
		_car_flash_phase += delta * Tuning.CAR_ALARM_FLASH_FREQ * TAU
		var blink_on: bool = sin(_car_flash_phase) >= 0.0
		if _flash_timer <= 0.0:
			if _car_headlight_mat != null:
				_car_headlight_mat.emission_enabled = true
				_car_headlight_mat.emission = Palette.CAR_HEADLIGHT
				_car_headlight_mat.emission_energy_multiplier = 4.2 if blink_on else 0.15
			if _car_taillight_mat != null:
				_car_taillight_mat.emission_enabled = true
				_car_taillight_mat.emission = Palette.CAR_TAILLIGHT
				_car_taillight_mat.emission_energy_multiplier = 4.0 if blink_on else 0.15
		_car_alarm_pulse_timer -= delta
		if _car_alarm_pulse_timer <= 0.0 and _car_alarm_timer > 0.05:
			_car_alarm_pulse_timer = Tuning.CAR_ALARM_PULSE_INTERVAL
			SFX.play("car_alarm", -1.5)
			RunState.emit_noise(Tuning.CAR_ALARM_NOISE_PULSE, global_position)
		if _car_alarm_timer <= 0.0:
			if _car_headlight_mat != null:
				_car_headlight_mat.emission_energy_multiplier = 0.12
			if _car_taillight_mat != null:
				_car_taillight_mat.emission_energy_multiplier = 0.15

	# M3-2 汽车 0 血冒烟着火 2 秒后大爆炸（车身翻飞）
	if _car_burning and not _is_broken:
		_car_burn_timer -= delta
		_car_burn_fx_timer -= delta
		_car_burn_sfx_timer -= delta
		if _car_burn_fx_timer <= 0.0:
			_car_burn_fx_timer = 0.13
			var hood_pos: Vector3 = global_position + Vector3(randf_range(-0.55, 0.55), size.y * 0.42, randf_range(-0.95, 0.95))
			FX.spawn_fire_puff(hood_pos, 1.15)
			FX.spawn_smoke(hood_pos + Vector3(0.0, 0.35, 0.0), 5)
		if _car_burn_sfx_timer <= 0.0:
			_car_burn_sfx_timer = 0.48
			SFX.play("car_fire", -3.0)
		var flick: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.038)
		if is_instance_valid(_car_burn_light):
			_car_burn_light.light_energy = lerpf(2.8, 6.2, flick)
		if _flash_timer <= 0.0 and _metal_material != null:
			_metal_material.emission_enabled = true
			_metal_material.emission = Palette.EXPLOSION_FIRE
			_metal_material.emission_energy_multiplier = lerpf(0.25, 1.45, flick)
		if _car_burn_timer <= 0.0:
			_detonate_car(_car_burn_dir)
			return

	# 玩家开车：血量 <= 25% 冒黑烟+着火并闪烁"快跳车！"警告；跳车炸弹态车灯高频爆闪
	if (mat_type == BreakableMaterials.Type.CAR or mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.MOTO) and not _is_broken and not _car_burning:
		var hp_ratio: float = float(maxi(hp, 0)) / float(maxi(max_hp, 1))
		var is_low_hp: bool = hp > 0 and hp_ratio <= Tuning.DRIVE_LOW_HP_RATIO
		if is_low_hp:
			_car_low_hp_fx_timer -= delta
			_car_low_hp_sfx_timer -= delta
			if _car_low_hp_fx_timer <= 0.0:
				_car_low_hp_fx_timer = 0.16
				var hood_world: Vector3 = global_position + global_transform.basis.z * (size.z * 0.32) + Vector3(randf_range(-0.35, 0.35), size.y * 0.35, randf_range(-0.35, 0.35))
				FX.spawn_fire_puff(hood_world, 0.92)
				FX.spawn_smoke(hood_world + Vector3(0.0, 0.32, 0.0), 4)
			if _car_low_hp_sfx_timer <= 0.0:
				_car_low_hp_sfx_timer = 0.65
				SFX.play("car_fire", -5.0)
			if _car_low_hp_light == null:
				_car_low_hp_light = OmniLight3D.new()
				_car_low_hp_light.light_color = Palette.EXPLOSION_FIRE
				_car_low_hp_light.omni_range = 5.0
				_car_low_hp_light.shadow_enabled = false
				_car_low_hp_light.position = Vector3(0.0, size.y * 0.55, size.z * 0.32)
				add_child(_car_low_hp_light)
			if is_instance_valid(_car_low_hp_light):
				_car_low_hp_light.light_energy = lerpf(1.6, 4.2, 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.032))
			if _driven_by_player:
				_ensure_car_warn_label()
				if is_instance_valid(_car_warn_label):
					_car_warn_label.visible = true
					var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.024)
					_car_warn_label.modulate = Palette.POLICE_ALERT_RED.lerp(Palette.COIN, pulse * 0.45)
					_car_warn_label.position.y = size.y * 0.5 + 1.12 + sin(float(Time.get_ticks_msec()) * 0.016) * 0.07
			elif is_instance_valid(_car_warn_label):
				_car_warn_label.visible = false
		else:
			if is_instance_valid(_car_warn_label):
				_car_warn_label.visible = false
		if _car_bomb_active and _flash_timer <= 0.0:
			var bomb_blink: bool = sin(float(Time.get_ticks_msec()) * 0.055) >= 0.0
			if _car_headlight_mat != null:
				_car_headlight_mat.emission_enabled = true
				_car_headlight_mat.emission = Palette.EXPLOSION_FIRE if bomb_blink else Palette.CAR_HEADLIGHT
				_car_headlight_mat.emission_energy_multiplier = 5.0 if bomb_blink else 1.2
			if _car_taillight_mat != null:
				_car_taillight_mat.emission_enabled = true
				_car_taillight_mat.emission = Palette.POLICE_ALERT_RED
				_car_taillight_mat.emission_energy_multiplier = 4.8 if not bomb_blink else 0.6

	# M3-2 煤气罐/炸药箱引信倒计时 -> 爆炸
	if _explosive_fuse_active and not _is_broken:
		_explosive_fuse_timer -= delta
		_explosive_fuse_fx_timer -= delta
		if _explosive_fuse_fx_timer <= 0.0:
			_explosive_fuse_fx_timer = 0.10
			FX.spawn_fire_puff(global_position + Vector3(0.0, size.y * 0.35, 0.0), 0.75)
			FX.spawn_sparks(global_position + Vector3(0.0, size.y * 0.4, 0.0), Vector3.UP, 8, Palette.EXPLOSION_CORE)
		var flash_on: bool = sin(float(Time.get_ticks_msec()) * 0.065) >= 0.0
		for m: StandardMaterial3D in _flash_materials:
			m.emission_enabled = true
			m.emission = Palette.EXPLOSION_FIRE if flash_on else Palette.BOMB_LED_ON
			m.emission_energy_multiplier = 2.6 if flash_on else 0.7
		if _explosive_fuse_timer <= 0.0:
			_detonate_explosive_prop(_explosive_dir)
			return

	# M4-3 喷火器点燃家具：持续燃烧掉血、冒火焰粒子并传火给相邻家具
	if _fire_active and not _is_broken:
		_fire_timer -= delta
		_fire_fx_timer -= delta
		_fire_tick_timer -= delta
		_fire_spread_timer -= delta
		if _fire_fx_timer <= 0.0:
			_fire_fx_timer = 0.24
			FX.spawn_fire_puff(global_position + Vector3(randf_range(-0.25, 0.25), size.y * 0.32, randf_range(-0.25, 0.25)), 0.78)
		if _fire_spread_timer <= 0.0 and is_inside_tree():
			_fire_spread_timer = Tuning.WEAPON_FLAME_SPREAD_INTERVAL
			_spread_furniture_fire()
		if _fire_tick_timer <= 0.0:
			_fire_tick_timer = Tuning.WEAPON_FLAME_BURN_TICK
			var burn_dealt: int = mini(hp, _fire_dmg_per_tick)
			if RunState.build != null and burn_dealt > 0:
				RunState.build.record_weapon_damage("flamethrower", burn_dealt)
			take_hit(_fire_dmg_per_tick, Vector3.UP, global_position + Vector3(0.0, size.y * 0.3, 0.0), true, 0.05, true)
			if _is_broken:
				return
		if _fire_timer <= 0.0:
			_fire_active = false

	if mat_type == BreakableMaterials.Type.METAL:
		_apply_metal_visual_transform()
	else:
		if not _visual_scale.is_equal_approx(Vector3.ONE):
			_visual_scale = _visual_scale.lerp(Vector3.ONE, 1.0 - exp(-Tuning.BREAKABLE_SQUASH_RECOVER_SPEED * delta))
			if _visual_scale.distance_to(Vector3.ONE) < 0.004:
				_visual_scale = Vector3.ONE
			_visual_root.scale = _visual_scale

		if _jitter_timer > 0.0:
			_jitter_timer = maxf(0.0, _jitter_timer - delta)
			if _jitter_timer > 0.0:
				var s: float = Tuning.BREAKABLE_JITTER_STRENGTH * (_jitter_timer / maxf(Tuning.BREAKABLE_JITTER_DURATION, 0.001))
				_visual_root.position = Vector3(randf_range(-s, s), 0.0, randf_range(-s, s))
			else:
				_visual_root.position = Vector3.ZERO

	_sync_crack_transform()


func _apply_metal_visual_transform() -> void:
	if _visual_root == null:
		return
	_visual_root.scale = Vector3(_metal_anim_scale_xz, _metal_anim_scale_y, _metal_anim_scale_xz)
	_visual_root.rotation = Vector3(_metal_anim_tilt.x, 0.0, _metal_anim_tilt.y)
	# 底部与碰撞盒底面对齐，猛压与回弹时底座稳踩地面不浮空
	var col_bottom_y: float = -0.5 * size.y * _metal_base_scale_y
	_visual_root.position = Vector3(0.0, col_bottom_y + 0.5 * size.y * _metal_anim_scale_y, 0.0)


func _sync_crack_transform() -> void:
	if _visual_root == null or not is_inside_tree():
		return
	if _crack_active_hits <= 0:
		return
	var inv_xform: Transform3D = _visual_root.global_transform.affine_inverse()
	if _crack_mat != null:
		_crack_mat.set_shader_parameter("root_inv_transform", inv_xform)
	if _tv_screen_crack_mat != null:
		_tv_screen_crack_mat.set_shader_parameter("root_inv_transform", inv_xform)


func start_police_drive_in(target_pos: Vector3, duration: float, arrived_cb: Callable = Callable()) -> void:
	_police_drive_active = true
	_police_drive_start = global_position
	_police_drive_end = target_pos
	_police_drive_elapsed = 0.0
	_police_drive_duration = maxf(duration, 0.1)
	_police_drive_callback = arrived_cb
	freeze = true


func is_car_alarm_active() -> bool:
	return _car_alarm_timer > 0.0


func is_car_burning() -> bool:
	return _car_burning


func is_drivable_car() -> bool:
	if mat_type != BreakableMaterials.Type.CAR and mat_type != BreakableMaterials.Type.POLICE_CAR and mat_type != BreakableMaterials.Type.MOTO:
		return false
	return (not _is_broken) and (not _car_burning) and (not _police_drive_active) and (not _driven_by_player) and (not _car_bomb_active) and hp > 0


func is_being_driven() -> bool:
	return _driven_by_player


func is_car_bomb_active() -> bool:
	return _car_bomb_active


func set_driven_state(active: bool) -> void:
	_driven_by_player = active
	if active:
		_car_bomb_active = false
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		set_enter_prompt_visible(false)
		if _car_headlight_mat != null:
			_car_headlight_mat.emission_enabled = true
			_car_headlight_mat.emission = Palette.CAR_HEADLIGHT
			_car_headlight_mat.emission_energy_multiplier = 2.6
		if _car_taillight_mat != null:
			_car_taillight_mat.emission_enabled = true
			_car_taillight_mat.emission = Palette.CAR_TAILLIGHT
			_car_taillight_mat.emission_energy_multiplier = 1.4
		_refresh_car_hp_bar()
	else:
		if not _car_bomb_active and not _is_broken:
			freeze = false
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			if _car_headlight_mat != null:
				_car_headlight_mat.emission_energy_multiplier = 0.35 if mat_type == BreakableMaterials.Type.POLICE_CAR else 0.12
			if _car_taillight_mat != null:
				_car_taillight_mat.emission_energy_multiplier = 0.35 if mat_type == BreakableMaterials.Type.POLICE_CAR else 0.15
		if is_instance_valid(_car_warn_label):
			_car_warn_label.visible = false
		_refresh_car_hp_bar()


func set_car_bomb_state(active: bool) -> void:
	_car_bomb_active = active
	if active:
		_driven_by_player = false
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		set_enter_prompt_visible(false)
		if is_instance_valid(_car_warn_label):
			_car_warn_label.visible = false
		_refresh_car_hp_bar()


func set_enter_prompt_visible(show: bool) -> void:
	if show and not is_drivable_car():
		show = false
	if show:
		_ensure_car_prompt()
		_car_prompt_label.text = _car_prompt_text()
	if is_instance_valid(_car_prompt_root):
		_car_prompt_root.visible = show


func _car_prompt_text() -> String:
	return Keys.text("car") + ("  骑车" if mat_type == BreakableMaterials.Type.MOTO else "  上车")


func _ensure_car_prompt() -> void:
	if is_instance_valid(_car_prompt_root):
		return
	_car_prompt_root = Node3D.new()
	_car_prompt_root.name = "CarEnterPrompt"
	_car_prompt_root.position = Vector3(0.0, size.y * 0.5 + 0.92, 0.0)
	_car_prompt_root.visible = false
	add_child(_car_prompt_root)

	# P5 风格斜切红黑小字条底板（米白错位阴影 + 黑色粗边 + 绯红填充）
	var w: int = 160
	var h: int = 44
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var slant_px: float = 12.0
	for py: int in range(h):
		var t: float = float(py) / float(maxi(h - 1, 1))
		var row_shift: float = (1.0 - t) * slant_px
		for px: int in range(w):
			# 错位米白阴影
			var sx0: float = 4.0 + row_shift + 4.0
			var sx1: float = float(w) - 18.0 + row_shift + 4.0
			if py >= 6 and py <= h - 2 and float(px) >= sx0 and float(px) <= sx1:
				img.set_pixel(px, py, P5Theme.CREAM)
			# 黑色粗边
			var bx0: float = 4.0 + row_shift
			var bx1: float = float(w) - 18.0 + row_shift
			if py >= 2 and py <= h - 6 and float(px) >= bx0 and float(px) <= bx1:
				img.set_pixel(px, py, P5Theme.BLACK)
			# 内部填充（经典 P5 绯红内框 + 深黑字底，斜切动感统一）
			var ix0: float = 8.0 + row_shift
			var ix1: float = float(w) - 22.0 + row_shift
			if py >= 6 and py <= h - 10 and float(px) >= ix0 and float(px) <= ix1:
				var in_inner: bool = py >= 9 and py <= h - 13 and float(px) >= ix0 + 3.0 and float(px) <= ix1 - 3.0
				img.set_pixel(px, py, P5Theme.BLACK if in_inner else P5Theme.RED)
	var bg_tex := ImageTexture.create_from_image(img)
	_car_prompt_bg = Sprite3D.new()
	_car_prompt_bg.texture = bg_tex
	_car_prompt_bg.pixel_size = 0.0095
	_car_prompt_bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_car_prompt_bg.no_depth_test = true
	_car_prompt_bg.shaded = false
	_car_prompt_bg.render_priority = 24
	_car_prompt_root.add_child(_car_prompt_bg)

	_car_prompt_label = Label3D.new()
	_car_prompt_label.text = _car_prompt_text()
	_car_prompt_label.font = P5Theme.heavy_font()
	_car_prompt_label.font_size = 36
	_car_prompt_label.outline_size = 8
	_car_prompt_label.pixel_size = 0.0085
	_car_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_car_prompt_label.no_depth_test = true
	_car_prompt_label.shaded = false
	_car_prompt_label.render_priority = 26
	_car_prompt_label.outline_render_priority = 25
	_car_prompt_label.modulate = P5Theme.WHITE
	_car_prompt_label.outline_modulate = P5Theme.BLACK
	_car_prompt_label.position = Vector3(0.0, 0.02, 0.0)
	_car_prompt_root.add_child(_car_prompt_label)


func _ensure_car_warn_label() -> void:
	if is_instance_valid(_car_warn_label):
		return
	_car_warn_label = Label3D.new()
	_car_warn_label.name = "CarLowHpWarn"
	_car_warn_label.text = "快跳车！"
	_car_warn_label.font = P5Theme.heavy_font()
	_car_warn_label.font_size = 44
	_car_warn_label.outline_size = 10
	_car_warn_label.pixel_size = 0.0095
	_car_warn_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_car_warn_label.no_depth_test = true
	_car_warn_label.shaded = false
	_car_warn_label.render_priority = 27
	_car_warn_label.outline_render_priority = 26
	_car_warn_label.modulate = Palette.POLICE_ALERT_RED
	_car_warn_label.outline_modulate = P5Theme.BLACK
	_car_warn_label.position = Vector3(0.0, size.y * 0.5 + 1.12, 0.0)
	_car_warn_label.visible = false
	add_child(_car_warn_label)


func _ensure_car_hp_bar() -> void:
	if is_instance_valid(_car_hp_bar_root):
		return
	_car_hp_bar_root = Node3D.new()
	_car_hp_bar_root.name = "CarHPBar"
	var bar_y_off: float = 1.65 if mat_type == BreakableMaterials.Type.MOTO else 0.55
	_car_hp_bar_root.position = Vector3(0.0, size.y * 0.5 + bar_y_off, 0.0)
	_car_hp_bar_root.visible = false
	add_child(_car_hp_bar_root)

	_car_hp_bar_img = Image.create_empty(80, 12, false, Image.FORMAT_RGBA8)
	_car_hp_bar_tex = ImageTexture.create_from_image(_car_hp_bar_img)
	_car_hp_bar_sprite = Sprite3D.new()
	_car_hp_bar_sprite.texture = _car_hp_bar_tex
	_car_hp_bar_sprite.pixel_size = 0.016
	_car_hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_car_hp_bar_sprite.no_depth_test = true
	_car_hp_bar_sprite.shaded = false
	_car_hp_bar_sprite.render_priority = 24
	_car_hp_bar_root.add_child(_car_hp_bar_sprite)


func _refresh_car_hp_bar() -> void:
	if mat_type != BreakableMaterials.Type.CAR and mat_type != BreakableMaterials.Type.POLICE_CAR and mat_type != BreakableMaterials.Type.MOTO:
		return
	var should_show: bool = (not _is_broken) and (not _car_burning) and hp > 0 and (_driven_by_player or hp < max_hp)
	if not should_show:
		if is_instance_valid(_car_hp_bar_root):
			_car_hp_bar_root.visible = false
		return
	_ensure_car_hp_bar()
	if not is_instance_valid(_car_hp_bar_root) or _car_hp_bar_img == null or _car_hp_bar_tex == null:
		return
	_car_hp_bar_root.visible = true
	var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_car_hp_bar_img.fill(Palette.OUTLINE)
	_car_hp_bar_img.fill_rect(Rect2i(1, 1, 78, 10), Palette.HP_BAR_BG)
	var fill_w: int = maxi(1, int(roundf(78.0 * ratio)))
	var fill_col: Color = Palette.POLICE_ALERT_RED if ratio <= Tuning.DRIVE_LOW_HP_RATIO else (Palette.INV_ACTIVE_FILL if ratio <= 0.6 else Palette.HP_BAR_GREEN)
	_car_hp_bar_img.fill_rect(Rect2i(1, 1, fill_w, 10), fill_col)
	_car_hp_bar_tex.update(_car_hp_bar_img)


func setup_as_tree() -> void:
	# 树借用木栅栏的材质规则（木头碎片、碎屑、会着火），但要立得稳、多挨两下
	max_hp = Tuning.TREE_MAX_HP
	hp = max_hp
	mass = 60.0
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	break_coins = Tuning.TREE_LOSS


func _shatter_tree(dir: Vector3) -> void:
	var leaf: Color = _leaf_color
	var top: Vector3 = global_position + Vector3(0.0, size.y * 0.30, 0.0)
	for i: int in range(5):
		FX.spawn_debris(global_position + Vector3(0.0, randf_range(-0.8, 0.6), 0.0), Debris3D.Kind.WOOD_PLANK, Vector3(randf_range(0.35, 0.8), 0.13, 0.15), Palette.WOOD_DARK, _rand_debris_vel(dir, 1.15, 105.0), _rand_spin())
	for i: int in range(16):
		FX.spawn_debris(top + Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.6), randf_range(-0.8, 0.8)), Debris3D.Kind.CLOTH_PATCH, Vector3(randf_range(0.16, 0.30), 0.02, randf_range(0.14, 0.24)), leaf.lightened(randf_range(-0.1, 0.18)), _rand_debris_vel(dir, 0.75, 130.0), _rand_spin())
	FX.spawn_dust(top, dir, 14, leaf, Vector3(0.7, 0.5, 0.7))


func is_on_fire() -> bool:
	return _fire_active or _car_burning


func extinguish_fire() -> bool:
	if not _fire_active and not _car_burning:
		return false
	_fire_active = false
	_fire_timer = 0.0
	var idx: int = s_burning_list.find(self)
	if idx >= 0:
		s_burning_list.remove_at(idx)
	if _car_burning:
		_car_burning = false
		_car_burn_timer = 0.0
		if hp <= 0:
			hp = 1
		if is_instance_valid(_car_burn_light):
			_car_burn_light.queue_free()
			_car_burn_light = null
	return true


func ignite_fire(duration: float, dmg_per_tick: int = 1, spread_radius: float = 2.5, double_cash: bool = false) -> void:
	if _is_broken or mat_type == BreakableMaterials.Type.CAMERA:
		return
	if mat_type == BreakableMaterials.Type.GAS_CANISTER or mat_type == BreakableMaterials.Type.DYNAMITE_CRATE or mat_type == BreakableMaterials.Type.FUEL_PUMP:
		_start_explosive_fuse(Vector3.UP, 0.35, false)
		return
	if not _fire_active:
		# 全图同时燃烧的家具数量上限，防止火势蔓延全图拖垮帧率（Claude 加）
		var alive: Array = []
		for b_v: Variant in s_burning_list:
			if is_instance_valid(b_v) and (b_v as Breakable)._fire_active and not (b_v as Breakable)._is_broken:
				alive.append(b_v)
		s_burning_list = alive
		if s_burning_list.size() >= MAX_BURNING:
			return
		s_burning_list.append(self)
	_fire_active = true
	_fire_timer = maxf(_fire_timer, duration)
	_fire_dmg_per_tick = maxi(_fire_dmg_per_tick, maxi(1, dmg_per_tick))
	_fire_spread_radius = maxf(_fire_spread_radius, spread_radius)
	_fire_double_cash = _fire_double_cash or double_cash
	if _fire_tick_timer <= 0.0:
		_fire_tick_timer = Tuning.WEAPON_FLAME_BURN_TICK
	if _fire_spread_timer <= 0.0:
		_fire_spread_timer = Tuning.WEAPON_FLAME_SPREAD_INTERVAL
	FX.spawn_fire_puff(global_position + Vector3(0.0, size.y * 0.32, 0.0), 0.82)


func _spread_furniture_fire() -> void:
	# 用物理球形查询找附近家具，代替遍历全图所有家具（原写法全图着火时掉到个位数帧率）
	var r2: float = _fire_spread_radius * _fire_spread_radius
	var spread_cnt: int = 0
	var sphere := SphereShape3D.new()
	sphere.radius = _fire_spread_radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, global_position)
	q.collision_mask = 4
	q.exclude = [get_rid()]
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(q, 8)
	for hit: Dictionary in hits:
		if spread_cnt >= 2:
			break
		var node_v: Variant = hit.get("collider")
		if not is_instance_valid(node_v) or not (node_v is Breakable) or node_v == self:
			continue
		var other: Breakable = node_v as Breakable
		if other.is_broken() or other.is_on_fire() or other.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		if other.global_position.distance_squared_to(global_position) <= r2:
			other.ignite_fire(maxf(2.0, _fire_timer * 0.82), _fire_dmg_per_tick, _fire_spread_radius, _fire_double_cash)
			spread_cnt += 1


func trigger_chain_explosion(delay_sec: float, blast_dir: Vector3) -> void:
	if _is_broken:
		return
	var d: float = clampf(delay_sec, 0.08, 0.25)
	if mat_type == BreakableMaterials.Type.CAR or mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.NEWS_VAN or mat_type == BreakableMaterials.Type.MOTO:
		if _driven_by_player:
			take_hit(maxi(4, int(ceilf(float(max_hp) * 0.5))), blast_dir, global_position, false, 1.0, true)
			return
		if _car_bomb_active:
			hp = 0
			car_hp_depleted_while_bomb.emit(self)
			return
		_start_car_burn(blast_dir, d, true)
	elif mat_type == BreakableMaterials.Type.GAS_CANISTER or mat_type == BreakableMaterials.Type.DYNAMITE_CRATE or mat_type == BreakableMaterials.Type.FUEL_PUMP:
		_start_explosive_fuse(blast_dir, d, true)


func _start_car_burn(dir: Vector3, burn_time: float, from_chain: bool = false) -> void:
	hp = 0
	_car_burn_dir = dir
	if _car_burning:
		_car_burn_timer = minf(_car_burn_timer, burn_time)
		return
	_car_burning = true
	_car_burn_timer = maxf(burn_time, 0.08)
	_car_burn_fx_timer = 0.0
	_car_burn_sfx_timer = 0.0
	if mat_type == BreakableMaterials.Type.CAR and not _car_alarm_triggered:
		_trigger_car_alarm()
	if _car_burn_light == null:
		_car_burn_light = OmniLight3D.new()
		_car_burn_light.light_color = Palette.EXPLOSION_FIRE
		_car_burn_light.light_energy = 4.5
		_car_burn_light.omni_range = 6.5
		_car_burn_light.shadow_enabled = false
		_car_burn_light.position = Vector3(0.0, size.y * 0.65, 0.0)
		add_child(_car_burn_light)
	if not from_chain:
		FX.spawn_popup(global_position + Vector3(0.0, size.y * 0.78, 0.0), "着火了!", true, Palette.EXPLOSION_FIRE)
		SFX.play("car_fire", -1.5)


func _start_explosive_fuse(dir: Vector3, fuse_time: float, from_chain: bool) -> void:
	hp = 0
	_explosive_dir = dir
	_drop_explosive_supply(dir)
	if _explosive_fuse_active:
		_explosive_fuse_timer = minf(_explosive_fuse_timer, fuse_time)
		return
	_explosive_fuse_active = true
	_explosive_fuse_timer = maxf(fuse_time, 0.08)
	_explosive_fuse_fx_timer = 0.0
	if not from_chain:
		SFX.play("car_fire", -2.0)
		FX.spawn_popup(global_position + Vector3(0.0, size.y * 0.75, 0.0), "引爆!", false, Palette.EXPLOSION_FIRE)


func _drop_explosive_supply(dir: Vector3) -> void:
	if _supply_dropped:
		return
	if mat_type != BreakableMaterials.Type.GAS_CANISTER and mat_type != BreakableMaterials.Type.DYNAMITE_CRATE:
		return
	_supply_dropped = true
	var count: int = randi_range(1, 2)
	_spawn_bomb_supply(count, dir)


func _spawn_bomb_supply(count: int, dir: Vector3) -> void:
	for i: int in range(count):
		var ang: float = atan2(dir.z, dir.x) + deg_to_rad(randf_range(-110.0, 110.0)) + float(i) * 1.4
		var vel := Vector3(cos(ang) * randf_range(2.2, 4.2), randf_range(3.6, 5.2), sin(ang) * randf_range(2.2, 4.2))
		FX.spawn_bomb_pickup(global_position + Vector3(0.0, size.y * 0.35 + 0.15, 0.0), vel)


func _spawn_medkit_supply(dir: Vector3) -> void:
	var ang: float = atan2(dir.z, dir.x) + deg_to_rad(randf_range(-120.0, 120.0))
	var vel := Vector3(cos(ang) * randf_range(2.0, 3.8), randf_range(3.4, 4.8), sin(ang) * randf_range(2.0, 3.8))
	FX.spawn_pickup_item(global_position + Vector3(0.0, size.y * 0.35 + 0.18, 0.0), PickupItem.KIND_MEDKIT, vel)


func _detonate_car(dir: Vector3) -> void:
	var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
	detonate_custom_car_blast(dir, Tuning.CAR_EXPLODE_RADIUS * rad_mult, 1.0, true)


func detonate_custom_car_blast(dir: Vector3, custom_radius: float, dmg_mult: float = 1.0, allow_player_blast: bool = true) -> void:
	if _is_broken:
		return
	_is_broken = true
	_car_burning = false
	_driven_by_player = false
	_car_bomb_active = false
	_set_flash(false)
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	if is_instance_valid(_car_burn_light):
		_car_burn_light.queue_free()
	if is_instance_valid(_car_low_hp_light):
		_car_low_hp_light.queue_free()
	if is_instance_valid(_car_hp_bar_root):
		_car_hp_bar_root.visible = false
	if is_instance_valid(_car_prompt_root):
		_car_prompt_root.visible = false
	if is_instance_valid(_car_warn_label):
		_car_warn_label.visible = false

	var blast_pos: Vector3 = global_position
	# 翻飞起来的焦黑车身残骸（肉眼可见整台车翻起滚落）
	var hull_box := BoxMesh.new()
	hull_box.size = Vector3(size.x * 0.96, size.y * 0.52, size.z * 0.94)
	var hull_mat := StandardMaterial3D.new()
	var orig_col: Color = _metal_material.albedo_color if _metal_material != null else Palette.CAR_RED
	hull_mat.albedo_color = orig_col.lerp(Palette.SCORCH_MARK, 0.68)
	hull_mat.metallic = 0.28
	hull_mat.roughness = 0.78
	ProcTextures.apply_outline(hull_mat)
	var flip_vel := Vector3(
		dir.x * 3.8 + randf_range(-2.2, 2.2),
		Tuning.CAR_FLIP_UP_SPEED + randf_range(0.0, 2.2),
		dir.z * 3.8 + randf_range(-2.2, 2.2)
	)
	var flip_spin := Vector3(
		randf_range(4.5, 7.5) * (-1.0 if randf() < 0.5 else 1.0),
		randf_range(-4.5, 4.5),
		randf_range(5.5, 9.0) * (-1.0 if randf() < 0.5 else 1.0)
	)
	var hull_debris: Node3D = FX.spawn_debris(
		blast_pos + Vector3(0.0, 0.45, 0.0),
		Debris3D.Kind.CUSTOM_MESH,
		hull_box.size,
		hull_mat.albedo_color,
		flip_vel,
		flip_spin,
		hull_box,
		hull_mat
	)
	if hull_debris != null:
		hull_debris.global_rotation = global_rotation
		if hull_debris is RigidBody3D:
			(hull_debris as RigidBody3D).mass = 4.5

	_on_material_break(dir, blast_pos)
	_maybe_spawn_card_shard(dir, blast_pos)
	RunState.record_item_broken(false, blast_pos)
	RunState.record_car_destroyed(mat_type == BreakableMaterials.Type.POLICE_CAR)
	if mat_type == BreakableMaterials.Type.NEWS_VAN:
		FX.spawn_popup(blast_pos + Vector3(0.0, size.y + 0.55, 0.0), "炸毁采访车! +¥%d" % break_coins, true, Palette.COIN)
		news_van_destroyed.emit(self, blast_pos)
	var prev_exp: bool = RunState.build.in_explosion_damage if RunState.build != null else false
	if RunState.build != null:
		RunState.build.in_explosion_damage = true
	FX.register_hit_reward(break_coins, blast_pos + Vector3(0.0, size.y * 0.45, 0.0), true, true)
	if RunState.build != null:
		RunState.build.in_explosion_damage = prev_exp

	var tree: SceneTree = get_tree()
	if tree != null:
		ExplosionSystem.detonate(tree, blast_pos, maxf(custom_radius, 1.2), true, self, false, allow_player_blast, dmg_mult)
	queue_free()


func _detonate_explosive_prop(dir: Vector3) -> void:
	if _is_broken:
		return
	_is_broken = true
	_explosive_fuse_active = false
	_set_flash(false)
	_drop_explosive_supply(dir)
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()

	var blast_pos: Vector3 = global_position
	_on_material_break(dir, blast_pos)
	_maybe_spawn_card_shard(dir, blast_pos)
	RunState.record_item_broken(false, blast_pos)
	RunState.record_car_destroyed(mat_type == BreakableMaterials.Type.POLICE_CAR)
	if mat_type == BreakableMaterials.Type.NEWS_VAN:
		FX.spawn_popup(blast_pos + Vector3(0.0, size.y + 0.55, 0.0), "炸毁采访车! +¥%d" % break_coins, true, Palette.COIN)
		news_van_destroyed.emit(self, blast_pos)
	var prev_exp: bool = RunState.build.in_explosion_damage if RunState.build != null else false
	if RunState.build != null:
		RunState.build.in_explosion_damage = true
	FX.register_hit_reward(break_coins, blast_pos + Vector3(0.0, size.y * 0.35, 0.0), true, false)
	if RunState.build != null:
		RunState.build.in_explosion_damage = prev_exp

	var tree: SceneTree = get_tree()
	if tree != null:
		var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
		var is_fuel: bool = mat_type == BreakableMaterials.Type.FUEL_PUMP
		var base_rad: float = Tuning.FUEL_PUMP_EXPLODE_RADIUS if is_fuel else Tuning.BOMB_BLAST_RADIUS
		ExplosionSystem.detonate(tree, blast_pos, base_rad * rad_mult, is_fuel, self)
	queue_free()


func _trigger_car_alarm() -> void:
	if _car_alarm_triggered:
		return
	_car_alarm_triggered = true
	_car_alarm_timer = Tuning.CAR_ALARM_DURATION
	_car_alarm_pulse_timer = Tuning.CAR_ALARM_PULSE_INTERVAL
	_car_flash_phase = 0.0
	SFX.play("car_alarm")
	RunState.emit_noise(Tuning.CAR_ALARM_NOISE_BURST, global_position)
	FX.spawn_popup(global_position + Vector3(0.0, size.y * 0.65, 0.0), "车辆警报!", true, Palette.POLICE_ALERT_RED)
	car_alarm_triggered.emit(self, global_position)


func _is_metal_scratch_type() -> bool:
	return mat_type == BreakableMaterials.Type.METAL \
		or mat_type == BreakableMaterials.Type.SAFE \
		or mat_type == BreakableMaterials.Type.CAR \
		or mat_type == BreakableMaterials.Type.POLICE_CAR \
		or mat_type == BreakableMaterials.Type.NEWS_VAN \
		or mat_type == BreakableMaterials.Type.VENDING_MACHINE \
		or mat_type == BreakableMaterials.Type.TRASH_CAN \
		or mat_type == BreakableMaterials.Type.MAILBOX \
		or mat_type == BreakableMaterials.Type.FUEL_PUMP


func is_broken() -> bool:
	return _is_broken


func set_value_mult(mult: float) -> void:
	var eff: float = maxf(mult, 0.1)
	if is_equal_approx(eff, value_mult):
		return
	var ratio: float = eff / maxf(value_mult, 0.1)
	value_mult = eff
	break_coins = maxi(10, int(roundf(float(break_coins) * ratio)))
	if hit_coins > 0:
		hit_coins = maxi(5, int(roundf(float(hit_coins) * ratio)))


func collapse_crush(drop_cash_ratio: float = 0.25) -> int:
	# 整栋楼倒塌时，楼内尚未砸碎的家具统一算作砸碎：计入损失、掉一部分钱和碎片，不刷海量小碎块保帧率
	if _is_broken:
		return 0
	if _driven_by_player:
		hp = 0
		car_hp_depleted_while_driven.emit(self)
		return 0
	_is_broken = true
	_car_burning = false
	_explosive_fuse_active = false
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	if _metal_squash_tween != null and _metal_squash_tween.is_valid():
		_metal_squash_tween.kill()
	if is_instance_valid(_car_burn_light):
		_car_burn_light.queue_free()

	var pos: Vector3 = global_position
	var earned: int = FX.register_hit_reward(break_coins, pos + Vector3(0.0, 0.5, 0.0), true, false)
	RunState.record_item_broken(mat_type == BreakableMaterials.Type.SAFE, pos)
	if mat_type == BreakableMaterials.Type.CAR or mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.NEWS_VAN:
		RunState.record_car_destroyed(mat_type == BreakableMaterials.Type.POLICE_CAR)
	if mat_type == BreakableMaterials.Type.NEWS_VAN:
		news_van_destroyed.emit(self, pos)

	# 掉一部分地面可捡的钱与碎片（适量控制数量，不造成满地卡顿）
	if mat_type != BreakableMaterials.Type.CAMERA and mat_type != BreakableMaterials.Type.WINDOW:
		var drop_cash: int = int(roundf(float(break_coins) * clampf(drop_cash_ratio, 0.0, 1.0)))
		if drop_cash >= 60 and randf() < 0.45:
			var ang: float = randf_range(0.0, TAU)
			var vel := Vector3(cos(ang) * randf_range(1.6, 3.6), randf_range(3.0, 4.8), sin(ang) * randf_range(1.6, 3.6))
			FX.spawn_pickup_item(pos + Vector3(0.0, 0.55, 0.0), PickupItem.KIND_CASH, vel, drop_cash)
		if randf() < 0.35:
			var arc_id: int = ArcanaDefs.material_to_arcana(mat_type)
			var s_ang: float = randf_range(0.0, TAU)
			var s_vel := Vector3(cos(s_ang) * randf_range(2.0, 4.0), randf_range(3.2, 4.6), sin(s_ang) * randf_range(2.0, 4.0))
			FX.spawn_card_shard(pos + Vector3(0.0, 0.5, 0.0), arc_id, s_vel)

	if mat_type == BreakableMaterials.Type.WINDOW:
		window_broken.emit(pos, custom_id)
	elif mat_type == BreakableMaterials.Type.CAMERA:
		camera_destroyed.emit(pos)
		RunState.notify_camera_destroyed(pos)

	queue_free()
	return earned


func get_closest_point_to(world_point: Vector3) -> Vector3:
	var local_p: Vector3 = to_local(world_point)
	var half: Vector3 = size * 0.5
	if mat_type == BreakableMaterials.Type.METAL:
		half = Vector3(half.x * _metal_base_scale_xz, half.y * _metal_base_scale_y, half.z * _metal_base_scale_xz)
	var clamped := Vector3(
		clampf(local_p.x, -half.x, half.x),
		clampf(local_p.y, -half.y, half.y),
		clampf(local_p.z, -half.z, half.z)
	)
	return to_global(clamped)


func _set_flash(active: bool) -> void:
	for i: int in range(_flash_materials.size()):
		var m: StandardMaterial3D = _flash_materials[i]
		if active:
			m.emission_enabled = true
			m.emission = Palette.UI_TEXT
			m.emission_energy_multiplier = Tuning.BREAKABLE_FLASH_EMISSION
		else:
			var orig: Dictionary = _flash_orig_states[i]
			m.emission_enabled = bool(orig["enabled"])
			m.emission = orig["color"]
			m.emission_energy_multiplier = float(orig["energy"])
	if _tv_screen_mat != null:
		_tv_screen_mat.set_shader_parameter("flash_amount", 1.0 if active else 0.0)


func take_hit(
	damage: int,
	hit_dir: Vector3,
	hit_world_pos: Vector3,
	from_collision: bool = false,
	impulse_mult: float = 1.0,
	suppress_feedback: bool = false
) -> void:
	if _is_broken or _explosive_fuse_active:
		return
	if _car_burning:
		_flash_timer = Tuning.BREAKABLE_FLASH_DURATION
		_set_flash(true)
		FX.spawn_sparks(hit_world_pos, Vector3.UP, 6, Palette.EXPLOSION_FIRE)
		return
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	var dir: Vector3 = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	# 在叠加瞬时挤压形变之前计算物体局部命中点与局部挥击方向
	var local_hit: Vector3 = _visual_root.to_local(hit_world_pos) if (_visual_root != null and is_inside_tree()) else to_local(hit_world_pos)
	var half_lim: Vector3 = size * 0.55
	local_hit = Vector3(
		clampf(local_hit.x, -half_lim.x, half_lim.x),
		clampf(local_hit.y, -half_lim.y, half_lim.y),
		clampf(local_hit.z, -half_lim.z, half_lim.z)
	)
	var raw_local_dir: Vector3 = (_visual_root.global_transform.basis.inverse() * dir) if (_visual_root != null and is_inside_tree()) else (global_transform.basis.inverse() * dir)
	var local_dir: Vector3 = raw_local_dir.normalized() if raw_local_dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	hp -= damage

	# 受击整体闪白 0.06s + 挤压回弹（冰箱改由专属打扁补间驱动，保险柜/窗户/车辆不压扁）
	_flash_timer = Tuning.BREAKABLE_FLASH_DURATION
	_set_flash(true)
	if mat_type != BreakableMaterials.Type.METAL and mat_type != BreakableMaterials.Type.SAFE and mat_type != BreakableMaterials.Type.WINDOW and mat_type != BreakableMaterials.Type.CAR and mat_type != BreakableMaterials.Type.POLICE_CAR and mat_type != BreakableMaterials.Type.NEWS_VAN:
		_visual_scale = Vector3(Tuning.BREAKABLE_SQUASH_XZ, Tuning.BREAKABLE_SQUASH_Y, Tuning.BREAKABLE_SQUASH_XZ)
		if _visual_root != null:
			_visual_root.scale = _visual_scale

	# 停放车辆第一次受击立刻响起 6 秒车辆警报
	if mat_type == BreakableMaterials.Type.CAR and not _car_alarm_triggered:
		_trigger_car_alarm()

	# 拦路警车被玩家踹/砸/撞/炸时翻滚飞出 4~6 米并压倒沿途警察
	if not from_collision and has_meta("roadblock_controller"):
		var rb_ctrl: Variant = get_meta("roadblock_controller")
		if is_instance_valid(rb_ctrl) and rb_ctrl.has_method("trigger_flip"):
			rb_ctrl.call("trigger_flip", dir)

	# 施加击退水平冲量 + 轻微向上冲量（吃 VIII 力量击退加成；书架施力偏高以触发真实翻倒）
	if not from_collision and not freeze:
		var kb_mult: float = RunState.build.get_knockback_mult() if RunState.build != null else 1.0
		var eff_mult: float = maxf(impulse_mult * kb_mult, 0.1)
		if mat_type == BreakableMaterials.Type.SAFE:
			var tiny_imp: Vector3 = dir * (Tuning.BREAKABLE_HIT_IMPULSE * Tuning.SAFE_HIT_IMPULSE_SCALE * eff_mult)
			apply_central_impulse(tiny_imp)
		elif mat_type == BreakableMaterials.Type.CAR or mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.NEWS_VAN or mat_type == BreakableMaterials.Type.MOTO:
			var car_imp: Vector3 = dir * (Tuning.BREAKABLE_HIT_IMPULSE * sqrt(mass) * Tuning.CAR_HIT_IMPULSE_SCALE * eff_mult)
			apply_central_impulse(car_imp)
		else:
			var scale_m: float = sqrt(mass)
			var horiz_imp: Vector3 = dir * (Tuning.BREAKABLE_HIT_IMPULSE * scale_m * eff_mult)
			var up_imp := Vector3(0.0, Tuning.BREAKABLE_HIT_UP_IMPULSE * scale_m * lerpf(1.0, eff_mult, 0.5), 0.0)
			if not lock_tilt:
				# 书架/货架/路灯受击点抬高，产生强烈倾倒力矩
				var offset_world: Vector3 = global_transform.basis.y * (size.y * Tuning.BREAKABLE_WOOD_TOPPLE_HEIGHT_RATIO)
				apply_impulse(horiz_imp + up_imp * 0.5, offset_world)
			else:
				apply_central_impulse(horiz_imp + up_imp)
				angular_velocity.y += randf_range(-Tuning.BREAKABLE_HIT_SPIN, Tuning.BREAKABLE_HIT_SPIN) * minf(eff_mult, 1.8)

	if hp <= 0:
		if mat_type == BreakableMaterials.Type.CAR or mat_type == BreakableMaterials.Type.POLICE_CAR or mat_type == BreakableMaterials.Type.NEWS_VAN or mat_type == BreakableMaterials.Type.MOTO:
			if _driven_by_player:
				hp = 0
				_refresh_car_hp_bar()
				car_hp_depleted_while_driven.emit(self)
				return
			if _car_bomb_active:
				hp = 0
				_refresh_car_hp_bar()
				car_hp_depleted_while_bomb.emit(self)
				return
			_start_car_burn(dir, Tuning.CAR_BURN_DURATION, false)
			return
		if mat_type == BreakableMaterials.Type.GAS_CANISTER or mat_type == BreakableMaterials.Type.DYNAMITE_CRATE:
			_start_explosive_fuse(dir, Tuning.EXPLOSIVE_MELEE_FUSE, false)
			return
		if mat_type == BreakableMaterials.Type.FUEL_PUMP:
			_start_explosive_fuse(dir, Tuning.FUEL_PUMP_FUSE, false)
			return
		_break(dir, hit_world_pos, suppress_feedback)
		return

	_refresh_car_hp_bar()
	_on_material_hit(dir, hit_world_pos, local_hit, local_dir)

	if not suppress_feedback:
		var sfx_offset: float = Tuning.SFX_COLLISION_OFFSET_DB if from_collision else 0.0
		SFX.hit(hit_sfx, HitFeel.tier_of(damage, max_hp, false, false), sfx_offset + 1.5) # 越接近一下打碎越重

		if from_collision:
			FX.trigger_hitstop(Tuning.HITSTOP_COLLISION_DURATION)
			FX.add_trauma(Tuning.SHAKE_TRAUMA_COLLISION)
		else:
			HitFeel.kick(HitFeel.MID, dir)

	RunState.emit_noise(noise_hit, hit_world_pos)
	FX.register_hit_reward(hit_coins, hit_world_pos, false, is_big)


func _on_body_entered(body: Node) -> void:
	if _is_broken or _driven_by_player or _car_bomb_active:
		return

	# 高速移动或翻倒的家具（尤其倒下的书架）砸中警察 -> 警察被砸晕 2.5 秒
	if body is Police:
		var cop: Police = body as Police
		var lin_spd: float = maxf(linear_velocity.length(), _prev_velocity.length())
		var topple_spd: float = maxf(
			Vector2(angular_velocity.x, angular_velocity.z).length(),
			Vector2(_prev_ang_velocity.x, _prev_ang_velocity.z).length()
		) * (size.y * 0.55)
		var eff_speed: float = maxf(lin_spd, topple_spd)
		if eff_speed >= Tuning.POLICE_FURNITURE_SMASH_SPEED:
			var push_dir: Vector3 = cop.global_position - global_position
			push_dir.y = 0.0
			if push_dir.length_squared() < 0.0001:
				push_dir = Vector3.RIGHT
			else:
				push_dir = push_dir.normalized()
			cop.on_hit_by_furniture(eff_speed, push_dir, (global_position + cop.global_position) * 0.5)
		return

	if not (body is Breakable):
		return
	var other: Breakable = body as Breakable
	if other._is_broken:
		return
	# 每对家具互撞仅由 instance_id 较小的一方结算，避免重复扣血
	if get_instance_id() > other.get_instance_id():
		return
	if _collision_cooldown > 0.0 or other._collision_cooldown > 0.0:
		return

	# 计算平动相对速度 + 书架翻倒顶部的线速度，确保倒地砸物能触发高额连锁伤害
	var rel_curr: float = (linear_velocity - other.linear_velocity).length()
	var rel_prev: float = (_prev_velocity - other._prev_velocity).length()
	var tilt_self: float = maxf(
		Vector2(angular_velocity.x, angular_velocity.z).length(),
		Vector2(_prev_ang_velocity.x, _prev_ang_velocity.z).length()
	) * (size.y * 0.5)
	var tilt_other: float = maxf(
		Vector2(other.angular_velocity.x, other.angular_velocity.z).length(),
		Vector2(other._prev_ang_velocity.x, other._prev_ang_velocity.z).length()
	) * (other.size.y * 0.5)
	var rel_speed: float = maxf(maxf(rel_curr, rel_prev), maxf(tilt_self, tilt_other))
	if rel_speed < Tuning.BREAKABLE_COLLISION_SPEED_THRESHOLD:
		return

	_collision_cooldown = Tuning.BREAKABLE_COLLISION_COOLDOWN
	other._collision_cooldown = Tuning.BREAKABLE_COLLISION_COOLDOWN

	var dmg: int = maxi(1, int(floorf(rel_speed / maxf(Tuning.BREAKABLE_COLLISION_DAMAGE_DIVISOR, 0.5))))
	var mid_pos: Vector3 = (global_position + other.global_position) * 0.5
	var dir_to_self: Vector3 = global_position - other.global_position
	dir_to_self.y = 0.0
	if dir_to_self.length_squared() < 0.0001:
		dir_to_self = Vector3.RIGHT
	else:
		dir_to_self = dir_to_self.normalized()

	take_hit(dmg, dir_to_self, mid_pos, true)
	if is_instance_valid(other) and not other._is_broken:
		other.take_hit(dmg, -dir_to_self, mid_pos, true)


func _get_visual_damage() -> float:
	var max_survivable: int = maxi(max_hp - 1, 1)
	var hits_taken: int = clampi(max_hp - maxi(hp, 0), 0, max_survivable)
	if hits_taken <= 0:
		return 0.0
	if max_survivable == 1:
		return 1.0
	var t: float = float(hits_taken - 1) / float(max_survivable - 1)
	return lerpf(Tuning.CRACK_FIRST_HIT_DAMAGE, 1.0, clampf(t, 0.0, 1.0))


func _register_crack_hit(local_hit: Vector3, local_dir: Vector3, visual_damage: float) -> void:
	if _crack_mat == null and _tv_screen_crack_mat == null:
		return

	var ref_extent: float = maxf(size.x, maxf(size.y, size.z))
	var slot_idx: int = -1

	if _is_metal_scratch_type():
		# 金属类物件：每次受击在局部命中点新增一条沿挥击方向的细长划痕，不扩大旧划痕
		if _crack_active_hits < _MAX_CRACK_HITS:
			slot_idx = _crack_active_hits
			_crack_active_hits += 1
		else:
			slot_idx = (_metal_hit_count - 1) % _MAX_CRACK_HITS
		_crack_hit_points[slot_idx] = local_hit
		_crack_hit_dirs[slot_idx] = local_dir
		_crack_hit_radii[slot_idx] = 0.0
		_crack_target_radii[slot_idx] = lerpf(Tuning.METAL_SCRATCH_RADIUS_MIN, Tuning.METAL_SCRATCH_RADIUS_MAX, visual_damage)
		_tween_crack_radius(slot_idx, _crack_target_radii[slot_idx])
	else:
		# 其他材质：近距离合并并大幅扩大，新位置新开裂纹中心，同时让旧中心继续向外延伸
		var best_dist: float = Tuning.CRACK_MERGE_DIST
		for i: int in range(_crack_active_hits):
			var d: float = _crack_hit_points[i].distance_to(local_hit)
			if d < best_dist:
				best_dist = d
				slot_idx = i

		var cap_r: float = ref_extent * Tuning.CRACK_RADIUS_CAP_RATIO
		var grow_step: float = ref_extent * Tuning.CRACK_RADIUS_GROW_STEP

		if slot_idx >= 0:
			_crack_hit_points[slot_idx] = _crack_hit_points[slot_idx].lerp(local_hit, 0.35)
			_crack_hit_dirs[slot_idx] = local_dir
			_crack_target_radii[slot_idx] = minf(_crack_target_radii[slot_idx] + grow_step * 1.45, cap_r)
		elif _crack_active_hits < _MAX_CRACK_HITS:
			slot_idx = _crack_active_hits
			_crack_active_hits += 1
			_crack_hit_points[slot_idx] = local_hit
			_crack_hit_dirs[slot_idx] = local_dir
			_crack_hit_radii[slot_idx] = 0.0
			_crack_target_radii[slot_idx] = ref_extent * lerpf(Tuning.CRACK_RADIUS_MIN_RATIO, Tuning.CRACK_RADIUS_MAX_RATIO, visual_damage)
		else:
			# 满 8 个槽位时选择最近的一个继续扩大
			slot_idx = 0
			var nearest_d: float = INF
			for i: int in range(_MAX_CRACK_HITS):
				var d: float = _crack_hit_points[i].distance_to(local_hit)
				if d < nearest_d:
					nearest_d = d
					slot_idx = i
			_crack_hit_dirs[slot_idx] = local_dir
			_crack_target_radii[slot_idx] = minf(_crack_target_radii[slot_idx] + grow_step * 1.35, cap_r)

		if _tv_screen_crack_mat != null:
			var half_sw: float = _tv_screen_size.x * 0.44
			var half_sh: float = _tv_screen_size.y * 0.44
			_tv_screen_hit_points[slot_idx] = Vector3(
				clampf(_crack_hit_points[slot_idx].x, _tv_screen_center.x - half_sw, _tv_screen_center.x + half_sw),
				clampf(_crack_hit_points[slot_idx].y, _tv_screen_center.y - half_sh, _tv_screen_center.y + half_sh),
				_tv_screen_center.z
			)

		# 已有中心同步向外延伸，整体随血量损失越裂越大
		for i: int in range(_crack_active_hits):
			if i != slot_idx:
				_crack_target_radii[i] = minf(_crack_target_radii[i] + grow_step, cap_r)
			_tween_crack_radius(i, _crack_target_radii[i])

	if _crack_mat != null:
		_crack_mat.set_shader_parameter("hit_count", _crack_active_hits)
		_crack_mat.set_shader_parameter("hit_points", _crack_hit_points)
		_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)
		_crack_mat.set_shader_parameter("damage", visual_damage)
	if _tv_screen_crack_mat != null:
		_tv_screen_crack_mat.set_shader_parameter("hit_count", _crack_active_hits)
		_tv_screen_crack_mat.set_shader_parameter("hit_points", _tv_screen_hit_points)
		_tv_screen_crack_mat.set_shader_parameter("hit_dirs", _crack_hit_dirs)
		_tv_screen_crack_mat.set_shader_parameter("damage", visual_damage)
	_sync_crack_transform()


func _tween_crack_radius(slot_idx: int, target_r: float) -> void:
	if slot_idx < 0 or slot_idx >= _MAX_CRACK_HITS:
		return
	if _crack_tweens[slot_idx] != null and _crack_tweens[slot_idx].is_valid():
		_crack_tweens[slot_idx].kill()
	var start_r: float = _crack_hit_radii[slot_idx]
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_crack_radius.bind(slot_idx), start_r, target_r, Tuning.CRACK_GROW_DURATION)
	_crack_tweens[slot_idx] = tw


func _set_crack_radius(val: float, slot_idx: int) -> void:
	if _is_broken:
		return
	_crack_hit_radii[slot_idx] = val
	if _crack_mat != null:
		_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)
	if _tv_screen_crack_mat != null:
		_tv_screen_crack_mat.set_shader_parameter("hit_radii", _crack_hit_radii)


func _on_material_hit(dir: Vector3, hit_world_pos: Vector3, local_hit: Vector3, local_dir: Vector3) -> void:
	var visual_damage: float = _get_visual_damage()
	var damage_ratio: float = clampf(float(max_hp - maxi(hp, 0)) / float(maxi(max_hp, 1)), 0.0, 1.0)
	if _is_metal_scratch_type():
		_metal_hit_count += 1

	# 更新通用 3D 裂纹 / 划痕叠加层（0.12s 啪地长出）
	_register_crack_hit(local_hit, local_dir, visual_damage)

	match mat_type:
		BreakableMaterials.Type.GLASS, BreakableMaterials.Type.WINDOW:
			# 保留玻璃贴图绘制裂纹，并改为随损伤扩大加密：首击小星形，后续延伸旧星形并开新星形
			if _glass_image != null and _glass_texture != null:
				var uv := Vector2(
					clampf((local_hit.x / maxf(size.x, 0.1)) + 0.5, 0.12, 0.88),
					clampf(0.5 - (local_hit.y / maxf(size.y, 0.1)), 0.12, 0.88)
				)
				var reach: float = lerpf(0.20, 0.56, visual_damage)
				var branches: int = 4 + int(roundf(visual_damage * 4.0))
				for old_uv: Vector2 in _glass_hit_uvs:
					ProcTextures.paint_glass_cracks(_glass_image, old_uv, maxi(3, branches - 1), minf(reach * 1.18, 0.72))
				ProcTextures.paint_glass_cracks(_glass_image, uv, branches, reach)
				if _glass_hit_uvs.size() < 4:
					_glass_hit_uvs.append(uv)
				_glass_texture.update(_glass_image)
			for i: int in range(Tuning.GLASS_HIT_SHARDS):
				var col: Color = Palette.GLASS_HI if i % 2 == 0 else Palette.GLASS
				FX.spawn_debris(
					hit_world_pos,
					Debris3D.Kind.GLASS_PRISM,
					Vector3(randf_range(0.10, 0.18), randf_range(0.10, 0.18), 0.018),
					col,
					_rand_debris_vel(dir, 0.9),
					_rand_spin()
				)
			FX.spawn_glass_glints(hit_world_pos, dir, 5)

		BreakableMaterials.Type.WOOD:
			# 晃动 + 掉木屑 + 概率从书架上震落 1~2 本书
			_jitter_timer = Tuning.BREAKABLE_JITTER_DURATION
			var chip_cnt: int = randi_range(Tuning.WOOD_HIT_CHIPS_MIN, Tuning.WOOD_HIT_CHIPS_MAX)
			for i: int in range(chip_cnt):
				var col: Color = Palette.WOOD if i % 2 == 0 else Palette.WOOD_DARK
				FX.spawn_debris(
					hit_world_pos + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.15, 0.15)),
					Debris3D.Kind.WOOD_CHIP,
					Vector3(randf_range(0.10, 0.18), randf_range(0.04, 0.07), randf_range(0.06, 0.11)),
					col,
					_rand_debris_vel(dir, 0.85),
					_rand_spin()
				)
			if not _bookshelf_books.is_empty() and randf() <= Tuning.WOOD_HIT_BOOK_DROP_CHANCE:
				_drop_books_from_shelf(dir, local_hit)

		BreakableMaterials.Type.METAL:
			# 1. 命中点真实顶点凹陷，深度与半径随损伤比例加深
			var dent_depth: float = Tuning.METAL_DENT_DEPTH * lerpf(Tuning.METAL_DENT_DEPTH_MIN_MULT, Tuning.METAL_DENT_DEPTH_MAX_MULT, visual_damage)
			var dent_radius: float = Tuning.METAL_DENT_RADIUS * lerpf(1.0, Tuning.METAL_DENT_RADIUS_MAX_MULT, visual_damage)
			_dent_metal_mesh(local_hit, local_dir, dent_depth, dent_radius)
			# 2. 整体逐步压扁 + 略向挥击方向歪斜 + 碰撞体同步变矮 + 先猛压再回弹
			_apply_metal_flatten_hit(dir)
			# 3. 第 4 下以后门把手脱落变成物理碎块
			_check_detach_metal_handles(dir, local_hit, false)
			var spark_cnt: int = randi_range(Tuning.METAL_HIT_SPARKS_MIN, Tuning.METAL_HIT_SPARKS_MAX)
			FX.spawn_sparks(hit_world_pos, -dir, spark_cnt, Palette.SPARK)

		BreakableMaterials.Type.CLOTH:
			# 3D 全表面撕口由裂纹叠加层（深色暗边 + 内侧 FLUFF 棉絮）呈现，同时每下继续冒棉絮粒子
			var fluff_cnt: int = randi_range(Tuning.CLOTH_HIT_FLUFF_MIN, Tuning.CLOTH_HIT_FLUFF_MAX)
			FX.spawn_fluff(hit_world_pos + Vector3(0.0, 0.15, 0.0), dir, fluff_cnt, Vector3(0.35, 0.2, 0.25))

		BreakableMaterials.Type.ELECTRIC:
			# 电视屏幕雪花屏随损伤越闪越频、越暗 + 白色蛛网裂纹 + 冒火花
			_tv_damaged = true
			if _tv_screen_mat != null:
				_tv_screen_mat.set_shader_parameter("glitch_amount", clampf(0.45 + 0.55 * damage_ratio, 0.0, 1.0))
				_tv_screen_mat.set_shader_parameter("damage", visual_damage)
			FX.spawn_sparks(hit_world_pos, dir, Tuning.ELECTRIC_HIT_SPARKS, Palette.TV_SCREEN)

		BreakableMaterials.Type.SAFE:
			# 保险柜沿用金属凹陷与火花，但不压扁、不脱落门把手、不被打飞
			var safe_dent_depth: float = Tuning.METAL_DENT_DEPTH * 0.55 * lerpf(0.6, 1.25, visual_damage)
			var safe_dent_radius: float = Tuning.METAL_DENT_RADIUS * 0.85
			_dent_metal_mesh(local_hit, local_dir, safe_dent_depth, safe_dent_radius)
			var safe_sparks: int = randi_range(Tuning.METAL_HIT_SPARKS_MIN, Tuning.METAL_HIT_SPARKS_MAX)
			FX.spawn_sparks(hit_world_pos, -dir, safe_sparks, Palette.SPARK)

		BreakableMaterials.Type.CAMERA:
			FX.spawn_sparks(hit_world_pos, dir, Tuning.ELECTRIC_HIT_SPARKS, Palette.SPARK)

		BreakableMaterials.Type.SHELF:
			_jitter_timer = Tuning.BREAKABLE_JITTER_DURATION
			for _g: int in range(Tuning.SHELF_GOODS_HIT_DROP):
				if not _bookshelf_books.is_empty():
					_drop_books_from_shelf(dir, local_hit)
				else:
					break

		BreakableMaterials.Type.REGISTER:
			FX.spawn_sparks(hit_world_pos, dir, 10, Palette.COIN)
			for _c: int in range(3):
				FX.spawn_debris(
					hit_world_pos + Vector3(randf_range(-0.2, 0.2), 0.25, randf_range(-0.2, 0.2)),
					Debris3D.Kind.GOLD_COIN,
					Vector3(0.13, 0.028, 0.13),
					Palette.COIN,
					_rand_debris_vel(dir, 0.85, 110.0),
					_rand_spin() * 1.3
				)

		BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN:
			var body_local_hit: Vector3 = local_hit
			if is_instance_valid(_metal_mesh_inst):
				body_local_hit = _metal_mesh_inst.to_local(hit_world_pos)
			var car_dent_depth: float = Tuning.METAL_DENT_DEPTH * 0.95 * lerpf(0.7, 1.45, visual_damage)
			var car_dent_radius: float = Tuning.METAL_DENT_RADIUS * 1.35
			_dent_metal_mesh(body_local_hit, local_dir, car_dent_depth, car_dent_radius)
			FX.spawn_sparks(hit_world_pos, -dir, randi_range(Tuning.METAL_HIT_SPARKS_MIN, Tuning.METAL_HIT_SPARKS_MAX), Palette.SPARK)

		BreakableMaterials.Type.VENDING_MACHINE, BreakableMaterials.Type.TRASH_CAN, BreakableMaterials.Type.MAILBOX:
			var m_local_hit: Vector3 = _metal_mesh_inst.to_local(hit_world_pos) if is_instance_valid(_metal_mesh_inst) else local_hit
			_dent_metal_mesh(m_local_hit, local_dir, Tuning.METAL_DENT_DEPTH * 0.80, Tuning.METAL_DENT_RADIUS * 0.95)
			FX.spawn_sparks(hit_world_pos, -dir, 10, Palette.SPARK)
			if mat_type == BreakableMaterials.Type.VENDING_MACHINE:
				FX.spawn_debris(
					hit_world_pos,
					Debris3D.Kind.DRINK_CAN,
					Vector3(0.10, 0.18, 0.10),
					StreetSkin.tone(2, Palette.VENDING_RED) if randf() < 0.5 else StreetSkin.tone(0, Palette.TV_SCREEN),
					_rand_debris_vel(dir, 0.95, 100.0),
					_rand_spin()
				)

		BreakableMaterials.Type.BENCH, BreakableMaterials.Type.BLUEPRINT_TABLE, BreakableMaterials.Type.FENCE, BreakableMaterials.Type.WOOD_CRATE:
			_jitter_timer = Tuning.BREAKABLE_JITTER_DURATION
			for i: int in range(3):
				FX.spawn_debris(
					hit_world_pos + Vector3(randf_range(-0.18, 0.18), randf_range(-0.1, 0.2), randf_range(-0.18, 0.18)),
					Debris3D.Kind.WOOD_CHIP,
					Vector3(randf_range(0.10, 0.18), 0.05, randf_range(0.06, 0.11)),
					Palette.WOOD if i % 2 == 0 else Palette.WOOD_DARK,
					_rand_debris_vel(dir, 0.85),
					_rand_spin()
				)

		BreakableMaterials.Type.STREET_LAMP, BreakableMaterials.Type.BUCKET, BreakableMaterials.Type.GAS_CANISTER, BreakableMaterials.Type.FUEL_PUMP:
			FX.spawn_sparks(hit_world_pos, -dir, 10 if mat_type == BreakableMaterials.Type.FUEL_PUMP else 8, Palette.EXPLOSION_FIRE if mat_type == BreakableMaterials.Type.FUEL_PUMP else Palette.SPARK)

		BreakableMaterials.Type.DYNAMITE_CRATE:
			_jitter_timer = Tuning.BREAKABLE_JITTER_DURATION
			FX.spawn_sparks(hit_world_pos, -dir, 8, Palette.EXPLOSION_FIRE)


func _drop_books_from_shelf(dir: Vector3, local_hit: Vector3) -> void:
	var drop_cnt: int = mini(_bookshelf_books.size(), randi_range(Tuning.WOOD_HIT_BOOKS_MIN, Tuning.WOOD_HIT_BOOKS_MAX))
	for _k: int in range(drop_cnt):
		if _bookshelf_books.is_empty():
			break
		var best_idx: int = 0
		var best_d2: float = INF
		for i: int in range(_bookshelf_books.size()):
			var node: MeshInstance3D = _bookshelf_books[i]["node"] as MeshInstance3D
			if not is_instance_valid(node):
				continue
			var d2: float = node.position.distance_squared_to(local_hit)
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
		var book_info: Dictionary = _bookshelf_books[best_idx]
		_bookshelf_books.remove_at(best_idx)
		var b_node: MeshInstance3D = book_info["node"] as MeshInstance3D
		if not is_instance_valid(b_node):
			continue
		var spawn_pos: Vector3 = b_node.global_position
		var spawn_rot: Vector3 = b_node.global_rotation
		var b_size: Vector3 = book_info["size"]
		var b_col: Color = book_info["color"]
		b_node.queue_free()
		var debris: Node3D = FX.spawn_debris(
			spawn_pos,
			Debris3D.Kind.BOOK,
			b_size,
			b_col,
			_rand_debris_vel(dir, 0.95, 75.0),
			_rand_spin()
		)
		if debris != null:
			debris.global_rotation = spawn_rot


func _apply_metal_flatten_hit(dir: Vector3) -> void:
	var max_survivable: int = maxi(max_hp - 1, 1)
	var hits_taken: int = clampi(max_hp - maxi(hp, 0), 0, max_survivable)
	var progress: float = float(hits_taken) / float(max_survivable)

	var old_scale_y: float = _metal_base_scale_y
	var target_scale_y: float = lerpf(1.0, Tuning.METAL_MIN_SCALE_Y, progress)
	var target_scale_xz: float = lerpf(1.0, Tuning.METAL_MAX_BULGE_XZ, progress)
	_metal_base_scale_y = target_scale_y
	_metal_base_scale_xz = target_scale_xz

	# 碰撞体同步变矮并略微外扩，避免视觉压扁但碰撞仍保持原高度
	for col: CollisionShape3D in _collision_shapes:
		if not is_instance_valid(col):
			continue
		if col.shape is BoxShape3D:
			var box: BoxShape3D = col.shape as BoxShape3D
			box.size = Vector3(size.x * target_scale_xz, size.y * target_scale_y, size.z * target_scale_xz)

	# 降低质心 Y 让缩短后的冰箱底部仍紧贴地面不悬空
	var delta_half_h: float = 0.5 * size.y * maxf(old_scale_y - target_scale_y, 0.0)
	if delta_half_h > 0.0001:
		var min_y: float = 0.5 * size.y * target_scale_y
		global_position.y = maxf(min_y, global_position.y - delta_half_h)

	# 计算绕水平轴向挥击方向歪斜的累计角度（上限约 8°）
	var local_dir_xz: Vector3 = global_transform.basis.inverse() * dir
	local_dir_xz.y = 0.0
	if local_dir_xz.length_squared() > 0.0001:
		local_dir_xz = local_dir_xz.normalized()
		var tilt_axis: Vector3 = Vector3.UP.cross(local_dir_xz)
		if tilt_axis.length_squared() > 0.0001:
			tilt_axis = tilt_axis.normalized()
			var step_rad: float = deg_to_rad(Tuning.METAL_TILT_PER_HIT_DEG)
			_metal_target_tilt += Vector2(tilt_axis.x * step_rad, tilt_axis.z * step_rad)
			var max_rad: float = deg_to_rad(Tuning.METAL_MAX_TILT_DEG)
			if _metal_target_tilt.length() > max_rad:
				_metal_target_tilt = _metal_target_tilt.normalized() * max_rad

	# 补间动画：先猛压过冲（目标值 - 0.055），再弹性回弹到目标扁度
	if _metal_squash_tween != null and _metal_squash_tween.is_valid():
		_metal_squash_tween.kill()
	var over_y: float = maxf(target_scale_y - Tuning.METAL_SQUASH_OVERSHOOT_Y, 0.35)
	var over_xz: float = target_scale_xz + Tuning.METAL_SQUASH_OVERSHOOT_XZ
	var over_tilt: Vector2 = _metal_target_tilt * 1.25

	var tw: Tween = create_tween()
	tw.tween_property(self, "_metal_anim_scale_y", over_y, Tuning.METAL_SQUASH_PRESS_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_metal_anim_scale_xz", over_xz, Tuning.METAL_SQUASH_PRESS_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_metal_anim_tilt", over_tilt, Tuning.METAL_SQUASH_PRESS_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_metal_anim_scale_y", target_scale_y, Tuning.METAL_SQUASH_REBOUND_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_metal_anim_scale_xz", target_scale_xz, Tuning.METAL_SQUASH_REBOUND_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_metal_anim_tilt", _metal_target_tilt, Tuning.METAL_SQUASH_REBOUND_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_metal_squash_tween = tw


func _check_detach_metal_handles(dir: Vector3, local_hit: Vector3, force_all: bool) -> void:
	if _metal_handles.is_empty():
		return
	var want_detached: int = _metal_handles_detached
	if force_all:
		want_detached = _metal_handles_detached + _metal_handles.size()
	elif _metal_hit_count >= Tuning.METAL_HANDLE_DROP_HIT:
		want_detached = 1 + (_metal_hit_count - Tuning.METAL_HANDLE_DROP_HIT)

	while not _metal_handles.is_empty() and _metal_handles_detached < want_detached:
		var pick_idx: int = 0
		if not force_all:
			var best_d2: float = INF
			for i: int in range(_metal_handles.size()):
				var h_node_chk: MeshInstance3D = _metal_handles[i]["node"] as MeshInstance3D
				if not is_instance_valid(h_node_chk):
					continue
				var d2: float = h_node_chk.position.distance_squared_to(local_hit)
				if d2 < best_d2:
					best_d2 = d2
					pick_idx = i
		var h_info: Dictionary = _metal_handles[pick_idx]
		_metal_handles.remove_at(pick_idx)
		_metal_handles_detached += 1

		var h_node: MeshInstance3D = h_info["node"] as MeshInstance3D
		if not is_instance_valid(h_node):
			continue
		var h_base_size: Vector3 = h_info["size"]
		var scaled_size := Vector3(
			h_base_size.x * _metal_anim_scale_xz,
			h_base_size.y * _metal_anim_scale_y,
			h_base_size.z * _metal_anim_scale_xz
		)
		var handle_box := BoxMesh.new()
		handle_box.size = scaled_size
		var orig_mat: StandardMaterial3D = h_info["mat"] as StandardMaterial3D
		var debris_mat: StandardMaterial3D = null
		if orig_mat != null:
			debris_mat = orig_mat.duplicate() as StandardMaterial3D
			debris_mat.emission_enabled = false
		var spawn_pos: Vector3 = h_node.global_position
		var spawn_rot: Vector3 = h_node.global_rotation
		h_node.queue_free()

		var debris: Node3D = FX.spawn_debris(
			spawn_pos,
			Debris3D.Kind.CUSTOM_MESH,
			scaled_size,
			Palette.METAL_DARK,
			_rand_debris_vel(dir, 1.05, 85.0),
			_rand_spin() * 1.2,
			handle_box,
			debris_mat
		)
		if debris != null:
			debris.global_rotation = spawn_rot
			if debris is RigidBody3D:
				(debris as RigidBody3D).mass = 0.25


func _dent_metal_mesh(local_hit: Vector3, local_dir: Vector3, depth: float, radius: float) -> void:
	if _metal_mesh == null:
		return
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(_metal_mesh, 0) != OK:
		return

	var half: Vector3 = size * 0.5
	var changed: bool = false
	for i: int in range(mdt.get_vertex_count()):
		var v: Vector3 = mdt.get_vertex(i)
		var dist: float = v.distance_to(local_hit)
		if dist < radius:
			var falloff: float = 1.0 - (dist / radius)
			falloff = falloff * falloff
			var inward: Vector3 = (-v).normalized() if v.length_squared() > 0.0001 else local_dir
			var push_dir: Vector3 = (local_dir * 0.6 + inward * 0.4).normalized()
			var new_v: Vector3 = v + push_dir * (depth * falloff)
			# 避免顶点穿透对侧翻转
			new_v.x = clampf(new_v.x, -half.x, half.x)
			new_v.y = clampf(new_v.y, -half.y, half.y)
			new_v.z = clampf(new_v.z, -half.z, half.z)
			if new_v.length() > 0.14:
				mdt.set_vertex(i, new_v)
				changed = true

	if changed:
		_sync_metal_parts_to_dents(mdt)
		_recalc_mdt_normals(mdt)
		_metal_mesh.clear_surfaces()
		mdt.commit_to_surface(_metal_mesh)
		if _metal_mesh_inst != null and _metal_material != null:
			_metal_mesh_inst.set_surface_override_material(0, _metal_material)


func _sample_front_surface_z(mdt: MeshDataTool, target_x: float, target_y: float) -> float:
	var best_z: float = size.z * 0.5
	var best_d2: float = INF
	for i: int in range(mdt.get_vertex_count()):
		var v: Vector3 = mdt.get_vertex(i)
		if v.z <= 0.0:
			continue
		var dx: float = v.x - target_x
		var dy: float = v.y - target_y
		var d2: float = dx * dx + dy * dy
		if d2 < best_d2:
			best_d2 = d2
			best_z = v.z
	return best_z


func _sync_metal_parts_to_dents(mdt: MeshDataTool) -> void:
	# 让门缝与未脱落的把手紧贴凹陷后的正面门板，防止悬空
	if is_instance_valid(_metal_seam_inst):
		var sy: float = _metal_seam_inst.position.y
		var z_mid: float = _sample_front_surface_z(mdt, 0.0, sy)
		var z_l: float = _sample_front_surface_z(mdt, -size.x * 0.30, sy)
		var z_r: float = _sample_front_surface_z(mdt, size.x * 0.30, sy)
		_metal_seam_inst.position.z = minf(z_mid, (z_l + z_r) * 0.5) + 0.004

	for h_info: Dictionary in _metal_handles:
		var h_node: MeshInstance3D = h_info["node"] as MeshInstance3D
		if not is_instance_valid(h_node):
			continue
		var surf_z: float = _sample_front_surface_z(mdt, h_node.position.x, h_node.position.y)
		h_node.position.z = surf_z + float(h_info["z_pad"])


func _squash_metal_mesh_for_scrap() -> ArrayMesh:
	if _metal_mesh == null:
		return null
	# 先多凹几处，再把 Y 轴压扁烘焙进顶点里（衔接已经逐步打扁的状态）
	for _k: int in range(3):
		var rand_hit := Vector3(
			randf_range(-size.x * 0.45, size.x * 0.45),
			randf_range(-size.y * 0.35, size.y * 0.35),
			randf_range(-size.z * 0.45, size.z * 0.45)
		)
		var rand_dir: Vector3 = (-rand_hit).normalized()
		_dent_metal_mesh(rand_hit, rand_dir, Tuning.METAL_DENT_DEPTH * 1.35, Tuning.METAL_DENT_RADIUS * 1.25)

	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(_metal_mesh, 0) != OK:
		return _metal_mesh
	var scrap_y: float = minf(Tuning.METAL_SCRAP_SCALE_Y, _metal_base_scale_y * 0.58)
	var scrap_x: float = maxf(1.16, _metal_base_scale_xz * 1.04)
	var scrap_z: float = maxf(1.12, _metal_base_scale_xz * 1.02)
	for i: int in range(mdt.get_vertex_count()):
		var v: Vector3 = mdt.get_vertex(i)
		v.y *= scrap_y
		v.x *= scrap_x
		v.z *= scrap_z
		mdt.set_vertex(i, v)
	_recalc_mdt_normals(mdt)

	# 飞出的铁皮残骸继续保留金属划痕，切换为直接使用自身局部网格坐标
	if _crack_mat != null:
		var scaled_pts := PackedVector3Array()
		scaled_pts.resize(_MAX_CRACK_HITS)
		for i: int in range(_MAX_CRACK_HITS):
			var p: Vector3 = _crack_hit_points[i]
			scaled_pts[i] = Vector3(p.x * scrap_x, p.y * scrap_y, p.z * scrap_z)
		_crack_mat.set_shader_parameter("use_root_inv", false)
		_crack_mat.set_shader_parameter("hit_points", scaled_pts)
		_crack_mat.set_shader_parameter("hit_radii", _crack_target_radii)

	var scrap_mesh := ArrayMesh.new()
	mdt.commit_to_surface(scrap_mesh)
	return scrap_mesh


func _recalc_mdt_normals(mdt: MeshDataTool) -> void:
	for i: int in range(mdt.get_vertex_count()):
		var faces: PackedInt32Array = mdt.get_vertex_faces(i)
		if faces.is_empty():
			continue
		var n := Vector3.ZERO
		for f: int in faces:
			n += mdt.get_face_normal(f)
		if n.length_squared() > 0.0001:
			mdt.set_vertex_normal(i, n.normalized())


func _break(dir: Vector3, hit_world_pos: Vector3, suppress_feedback: bool = false) -> void:
	_is_broken = true
	_set_flash(false)
	for tw: Tween in _crack_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	if _metal_squash_tween != null and _metal_squash_tween.is_valid():
		_metal_squash_tween.kill()

	# 地面留下深色残骸印记（高处摄像头不留地面印记）
	if mat_type != BreakableMaterials.Type.CAMERA:
		FX.spawn_debris_mark(global_position, Vector2(size.x, size.z), mat_type == BreakableMaterials.Type.ELECTRIC)
	_on_material_break(dir, hit_world_pos)

	if not suppress_feedback:
		SFX.play(break_sfx)
		FX.trigger_hitstop(Tuning.HITSTOP_BREAK_DURATION)
		if is_big:
			FX.trigger_slowmo()
		FX.add_trauma(Tuning.SHAKE_TRAUMA_BREAK)
		FX.add_camera_push(dir, Tuning.CAMERA_BREAK_PUSH)
	RunState.emit_noise(noise_break, global_position)
	_maybe_spawn_card_shard(dir, global_position)
	_maybe_spawn_furniture_supply(dir)
	var final_break_coins: int = break_coins * (2 if (_fire_active and _fire_double_cash) else 1)
	FX.register_hit_reward(final_break_coins, global_position + Vector3(0.0, size.y * 0.35, 0.0), true, is_big)
	if _fire_active and _fire_double_cash:
		FX.spawn_popup(global_position + Vector3(0.0, size.y * 0.85, 0.0), "烤全街 ×2!", false, Palette.WEAPON_EVOLVED_GOLD)
	RunState.record_item_broken(mat_type == BreakableMaterials.Type.SAFE, global_position)

	# 伪装便衣（Lv.5+）：砸掉路边物件有 8% 几率里面藏着一个便衣跳出偷袭
	if not suppress_feedback and mat_type in [
		BreakableMaterials.Type.TRASH_CAN,
		BreakableMaterials.Type.STREET_LAMP,
		BreakableMaterials.Type.VENDING_MACHINE,
		BreakableMaterials.Type.MAILBOX,
		BreakableMaterials.Type.BENCH,
	]:
		if is_inside_tree():
			var cs_p: Node = get_tree().current_scene
			if is_instance_valid(cs_p) and cs_p.has_method("get_police_director"):
				var pd: Node = cs_p.call("get_police_director") as Node
				if is_instance_valid(pd) and pd.has_method("try_spawn_plain_from_prop"):
					pd.call("try_spawn_plain_from_prop", global_position)

	# 弹片玻璃道具：任何家具破碎时 25% 概率向 3m 内的家具和警察射出伤害弹片
	if mat_type != BreakableMaterials.Type.CAMERA and RunState.build != null and RunState.build.has_item("shrapnel_glass") and randf() < Tuning.ITEM_SHRAPNEL_CHANCE:
		_trigger_glass_shrapnel(global_position)

	if mat_type == BreakableMaterials.Type.WINDOW:
		window_broken.emit(global_position, custom_id)
	elif mat_type == BreakableMaterials.Type.CAMERA:
		camera_destroyed.emit(global_position)
		RunState.notify_camera_destroyed(global_position)

	queue_free()


func _maybe_spawn_card_shard(dir: Vector3, origin: Vector3) -> void:
	var arc_id: int = ArcanaDefs.material_to_arcana(mat_type)
	var drop_count: int = 0
	if mat_type == BreakableMaterials.Type.SAFE:
		drop_count = Tuning.SHARD_SAFE_DROP_COUNT
	else:
		var base_chance: float = Tuning.SHARD_DROP_CHANCE_BIG if is_big else Tuning.SHARD_DROP_CHANCE_NORMAL
		var mult: float = RunState.build.get_shard_drop_rate_mult() if RunState.build != null else 1.0
		var eff_chance: float = base_chance * mult
		drop_count = int(floorf(eff_chance))
		if randf() < (eff_chance - float(drop_count)):
			drop_count += 1

	for i: int in range(drop_count):
		var ang: float = atan2(dir.z, dir.x) + deg_to_rad(randf_range(-135.0, 135.0)) + float(i) * 1.15
		var spd: float = randf_range(2.2, 4.4)
		var vel := Vector3(cos(ang) * spd, randf_range(3.2, 4.8), sin(ang) * spd)
		FX.spawn_card_shard(origin + Vector3(0.0, maxf(size.y * 0.3, 0.25), 0.0), arc_id, vel)


func _maybe_spawn_furniture_supply(dir: Vector3) -> void:
	# 售货机在 _on_material_break 已单独结算较高补给掉率；部分常见家具/木箱也有小概率掉急救包或炸弹
	if mat_type == BreakableMaterials.Type.VENDING_MACHINE or mat_type == BreakableMaterials.Type.CAMERA or mat_type == BreakableMaterials.Type.FENCE or mat_type == BreakableMaterials.Type.WINDOW:
		return
	var eligible: bool = mat_type == BreakableMaterials.Type.METAL \
		or mat_type == BreakableMaterials.Type.CLOTH \
		or mat_type == BreakableMaterials.Type.SHELF \
		or mat_type == BreakableMaterials.Type.REGISTER \
		or mat_type == BreakableMaterials.Type.WOOD_CRATE \
		or mat_type == BreakableMaterials.Type.SAFE
	if not eligible:
		return
	var chance: float = 1.0 if mat_type == BreakableMaterials.Type.SAFE else Tuning.FURNITURE_SUPPLY_DROP_CHANCE
	if randf() < chance:
		if randf() < 0.62:
			_spawn_medkit_supply(dir)
		else:
			_spawn_bomb_supply(1, dir)


func _trigger_glass_shrapnel(origin: Vector3) -> void:
	if RunState.build == null or RunState.build.shrapnel_depth >= 2:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	RunState.build.shrapnel_depth += 1
	var r: float = Tuning.ITEM_SHRAPNEL_RADIUS
	var dmg: int = RunState.build.compute_attack_damage(Tuning.ITEM_SHRAPNEL_FURNITURE_DAMAGE)
	var hit_any: bool = false

	var w3d: World3D = get_world_3d()
	var breakables_snap: Array = []
	if w3d != null:
		var nearby: Dictionary = SpatialQuery.nearby_targets(w3d, origin, r + 0.8, r + 0.8)
		breakables_snap = nearby.get("breakables", [])
	for node_v: Variant in breakables_snap:
		if not is_instance_valid(node_v) or not (node_v is Breakable) or node_v == self:
			continue
		var other: Breakable = node_v as Breakable
		if other.is_broken() or other.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var closest: Vector3 = other.get_closest_point_to(origin)
		var d_xz: float = Vector2(closest.x - origin.x, closest.z - origin.z).length()
		if d_xz <= r:
			var out_d := Vector3(other.global_position.x - origin.x, 0.0, other.global_position.z - origin.z)
			out_d = out_d.normalized() if out_d.length_squared() > 0.001 else Vector3.RIGHT
			other.take_hit(dmg, out_d, closest, false, 1.35, true)
			hit_any = true

	var police_snap: Array = tree.get_nodes_in_group(&"police").duplicate()
	for p_v: Variant in police_snap:
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var d_p: float = Vector2(cop.global_position.x - origin.x, cop.global_position.z - origin.z).length()
		if d_p <= r:
			var out_p := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
			out_p = out_p.normalized() if out_p.length_squared() > 0.001 else Vector3.RIGHT
			cop.take_player_hit(out_p, origin, 2.2, 10.0, Tuning.ITEM_SHRAPNEL_POLICE_STUN, dmg)
			FX.spawn_popup(cop.global_position + Vector3(0.0, 1.85, 0.0), "弹片!", false, Palette.GLASS_HI)
			hit_any = true

	FX.spawn_glass_glints(origin + Vector3(0.0, 0.4, 0.0), Vector3.UP, 24)
	FX.spawn_landing_ring(origin, r)
	if hit_any:
		FX.spawn_popup(origin + Vector3(0.0, 1.1, 0.0), "弹片玻璃!", false, Palette.GLASS_HI)
	RunState.build.notify_item_triggered("shrapnel_glass", origin)
	RunState.build.shrapnel_depth = maxi(0, RunState.build.shrapnel_depth - 1)


func detach_from_wall_and_break(hit_dir: Vector3) -> void:
	# 挂在墙上的监控摄像头随墙板破碎一起掉落并损坏
	if _is_broken or mat_type != BreakableMaterials.Type.CAMERA:
		return
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	var dir: Vector3 = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else global_transform.basis.z.normalized()
	_is_broken = true
	if is_instance_valid(_cam_vision_cone):
		_cam_vision_cone.visible = false

	# 生成整只摄像头机身刚体碎块从墙面跌落翻滚 + 火花 + 烟雾
	var drop_vel: Vector3 = dir * 2.2 + Vector3(0.0, 0.8, 0.0)
	FX.spawn_debris(
		global_position,
		Debris3D.Kind.BOOK,
		Vector3(0.24, 0.17, 0.30),
		Palette.CAMERA_BODY,
		drop_vel,
		_rand_spin() * 0.9
	)
	for i: int in range(3):
		var c_off := Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), randf_range(-0.12, 0.12))
		FX.spawn_debris(
			global_position + c_off,
			Debris3D.Kind.BOOK,
			Vector3(randf_range(0.08, 0.14), randf_range(0.06, 0.10), randf_range(0.08, 0.14)),
			Palette.TV_BODY if i % 2 == 0 else Palette.CAMERA_BODY,
			_rand_debris_vel(dir, 0.7, 110.0),
			_rand_spin() * 1.3
		)
	FX.spawn_sparks(global_position, dir, Tuning.CAMERA_BREAK_SPARKS, Palette.SPARK)
	FX.spawn_smoke(global_position, 8)
	SFX.play(break_sfx)
	RunState.emit_noise(noise_break, global_position)
	_maybe_spawn_card_shard(dir, global_position)
	RunState.record_item_broken(false, global_position)
	FX.register_hit_reward(break_coins, global_position + Vector3(0.0, 0.2, 0.0), true, false)
	camera_destroyed.emit(global_position)
	RunState.notify_camera_destroyed(global_position)
	queue_free()


func _on_material_break(dir: Vector3, _hit_world_pos: Vector3) -> void:
	match mat_type:
		BreakableMaterials.Type.GLASS:
			# 40 片以上薄三角碎片（PrismMesh 压扁）飞散 + 自发光闪点
			for i: int in range(Tuning.GLASS_BREAK_SHARDS):
				var off := Vector3(
					randf_range(-size.x * 0.45, size.x * 0.45),
					randf_range(-size.y * 0.42, size.y * 0.42),
					randf_range(-size.z * 0.45, size.z * 0.45)
				)
				var col: Color = Palette.GLASS_HI if i % 3 == 0 else Palette.GLASS
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.GLASS_PRISM,
					Vector3(randf_range(0.10, 0.22), randf_range(0.10, 0.22), randf_range(0.014, 0.024)),
					col,
					_rand_debris_vel(dir, 1.2, 130.0),
					_rand_spin() * 1.4
				)
			FX.spawn_glass_glints(global_position + Vector3(0.0, 0.2, 0.0), dir, Tuning.GLASS_BREAK_GLINTS)

		BreakableMaterials.Type.WOOD:
			# 8 到 12 根长木板 + 一堆彩色书本小方块翻滚着落地
			var plank_cnt: int = randi_range(Tuning.WOOD_BREAK_PLANKS_MIN, Tuning.WOOD_BREAK_PLANKS_MAX)
			for i: int in range(plank_cnt):
				var off := Vector3(
					randf_range(-size.x * 0.45, size.x * 0.45),
					randf_range(-size.y * 0.4, size.y * 0.4),
					randf_range(-size.z * 0.35, size.z * 0.35)
				)
				var col: Color = Palette.WOOD if i % 3 != 0 else Palette.WOOD_DARK
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.55, 0.95), randf_range(0.045, 0.07), randf_range(0.16, 0.26)),
					col,
					_rand_debris_vel(dir, 1.0, 95.0),
					_rand_spin()
				)
			var book_colors: Array[Color] = FurnitureBuilder.get_book_palette()
			var book_cnt: int = randi_range(Tuning.WOOD_BREAK_BOOKS_MIN, Tuning.WOOD_BREAK_BOOKS_MAX)
			for i: int in range(book_cnt):
				var off := Vector3(
					randf_range(-size.x * 0.42, size.x * 0.42),
					randf_range(-size.y * 0.35, size.y * 0.38),
					randf_range(-0.15, 0.15)
				)
				var bcol: Color = book_colors[i % book_colors.size()]
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.BOOK,
					Vector3(randf_range(0.07, 0.11), randf_range(0.24, 0.32), randf_range(0.18, 0.24)),
					bcol,
					_rand_debris_vel(dir, 1.15, 115.0),
					_rand_spin() * 1.2
				)

		BreakableMaterials.Type.METAL:
			# 若还有未脱落的门把手，破碎瞬间一并崩飞
			_check_detach_metal_handles(dir, Vector3.ZERO, true)
			# 不碎成渣：从当前已经打扁的姿态衔接压成铁皮弹飞后停下，掉一把螺丝 + 火花
			var scrap_mesh: ArrayMesh = _squash_metal_mesh_for_scrap()
			var scrap_y: float = minf(Tuning.METAL_SCRAP_SCALE_Y, _metal_base_scale_y * 0.58)
			var scrap_x: float = maxf(1.16, _metal_base_scale_xz * 1.04)
			var scrap_z: float = maxf(1.12, _metal_base_scale_xz * 1.02)
			var scrap_size := Vector3(size.x * scrap_x, size.y * scrap_y, size.z * scrap_z)
			var launch_vel: Vector3 = dir * Tuning.METAL_SCRAP_LAUNCH_SPEED + Vector3(0.0, 3.6, 0.0)
			var spawn_pos: Vector3 = _visual_root.global_position if _visual_root != null else global_position
			var spawn_rot: Vector3 = _visual_root.global_rotation if _visual_root != null else global_rotation
			var scrap_debris: Node3D = FX.spawn_debris(
				spawn_pos,
				Debris3D.Kind.CUSTOM_MESH,
				scrap_size,
				Palette.METAL,
				launch_vel,
				Vector3(randf_range(-4.0, 4.0), randf_range(-7.0, 7.0), randf_range(-4.0, 4.0)),
				scrap_mesh,
				_metal_material
			)
			if scrap_debris != null:
				scrap_debris.global_rotation = spawn_rot
			for i: int in range(Tuning.METAL_BREAK_SCREWS):
				var off := Vector3(randf_range(-0.35, 0.35), randf_range(-0.4, 0.5), randf_range(-0.35, 0.35))
				var col: Color = Palette.METAL_DARK if i % 2 == 0 else Palette.METAL
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.METAL_SCREW,
					Vector3(0.055, 0.11, 0.055),
					col,
					_rand_debris_vel(dir, 1.15, 145.0),
					_rand_spin() * 1.5
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.2, 0.0), dir, Tuning.METAL_BREAK_SPARKS, Palette.SPARK)
			# 冰箱碎掉时额外掉出 3 个留在地上、可被踢动的食物（加入组 food）
			var food_kinds: Array[FoodItem.FoodKind] = [
				FoodItem.FoodKind.DRUMSTICK,
				FoodItem.FoodKind.BREAD,
				FoodItem.FoodKind.CHEESE,
			]
			for f_idx: int in range(Tuning.FOOD_DROP_COUNT):
				var f_off := Vector3(randf_range(-0.32, 0.32), randf_range(0.15, 0.55), randf_range(-0.32, 0.32))
				var f_vel: Vector3 = _rand_debris_vel(dir, 0.72, 120.0)
				FX.spawn_food(global_position + f_off, food_kinds[f_idx % food_kinds.size()], f_vel, _rand_spin() * 0.7)

		BreakableMaterials.Type.CLOTH:
			# 撕成几大块布片 + 大量棉絮爆开慢慢落下
			for i: int in range(Tuning.CLOTH_BREAK_PATCHES):
				var off := Vector3(
					randf_range(-size.x * 0.42, size.x * 0.42),
					randf_range(-size.y * 0.2, size.y * 0.35),
					randf_range(-size.z * 0.35, size.z * 0.35)
				)
				var col: Color = Palette.CLOTH if i % 2 == 0 else Palette.CLOTH_LIGHT
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.CLOTH_PATCH,
					Vector3(randf_range(0.36, 0.58), 0.055, randf_range(0.30, 0.48)),
					col,
					_rand_debris_vel(dir, 0.85, 110.0),
					_rand_spin() * 0.7
				)
			FX.spawn_fluff(
				global_position + Vector3(0.0, 0.25, 0.0),
				dir,
				Tuning.CLOTH_BREAK_FLUFF,
				Vector3(size.x * 0.45, 0.3, size.z * 0.4)
			)

		BreakableMaterials.Type.ELECTRIC:
			# 屏幕黑掉（留焦黑机身残骸 + 矮柜木板）+ 喷火花 + 冒一缕上浮变大变透明的烟
			FX.spawn_debris(
				global_position + Vector3(0.0, 0.25, 0.0),
				Debris3D.Kind.BOOK,
				Vector3(0.95, 0.55, 0.10),
				Palette.TV_BODY,
				dir * 3.8 + Vector3(0.0, 2.8, 0.0),
				_rand_spin() * 0.6
			)
			for i: int in range(5):
				var off := Vector3(randf_range(-0.45, 0.45), randf_range(-0.3, 0.1), randf_range(-0.2, 0.2))
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.35, 0.65), 0.05, randf_range(0.18, 0.28)),
					Palette.WOOD_DARK,
					_rand_debris_vel(dir, 0.95, 110.0),
					_rand_spin()
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.35, 0.0), dir, Tuning.ELECTRIC_BREAK_SPARKS, Palette.SPARK)
			FX.spawn_smoke(global_position + Vector3(0.0, 0.25, 0.0), Tuning.ELECTRIC_BREAK_SMOKE)

		BreakableMaterials.Type.SAFE:
			# 保险柜门飞出 + 喷出一大片金色圆片碎块 + 火花 + 螺丝
			var door_size := Vector3(size.x * 0.84, size.y * 0.84, 0.07)
			var door_box := BoxMesh.new()
			door_box.size = door_size
			var door_debris_mat: StandardMaterial3D = null
			if _safe_door_mat != null:
				door_debris_mat = _safe_door_mat.duplicate() as StandardMaterial3D
				door_debris_mat.emission_enabled = false
			var door_pos: Vector3 = _safe_door_root.global_position if is_instance_valid(_safe_door_root) else (global_position + global_transform.basis.z * (size.z * 0.55))
			var door_fwd: Vector3 = global_transform.basis.z.normalized()
			var door_vel: Vector3 = (door_fwd * 0.65 + dir * 0.35).normalized() * 6.4 + Vector3(0.0, 3.2, 0.0)
			var door_debris: Node3D = FX.spawn_debris(
				door_pos,
				Debris3D.Kind.CUSTOM_MESH,
				door_size,
				Palette.SAFE_TRIM,
				door_vel,
				Vector3(randf_range(-5.0, 5.0), randf_range(-8.0, 8.0), randf_range(-5.0, 5.0)),
				door_box,
				door_debris_mat
			)
			if door_debris != null:
				door_debris.global_rotation = global_rotation

			# 一大片金币圆片喷泉
			for i: int in range(Tuning.SAFE_BREAK_COIN_DEBRIS):
				var off := Vector3(
					randf_range(-size.x * 0.35, size.x * 0.35),
					randf_range(-size.y * 0.25, size.y * 0.35),
					randf_range(-size.z * 0.25, size.z * 0.35)
				)
				var coin_vel: Vector3 = _rand_debris_vel(door_fwd, 1.15, 165.0)
				coin_vel.y += randf_range(1.2, 2.8)
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.GOLD_COIN,
					Vector3(randf_range(0.11, 0.16), 0.028, randf_range(0.11, 0.16)),
					Palette.COIN,
					coin_vel,
					_rand_spin() * 1.4
				)
			for i: int in range(8):
				var s_off := Vector3(randf_range(-0.35, 0.35), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35))
				FX.spawn_debris(
					global_position + s_off,
					Debris3D.Kind.METAL_SCREW,
					Vector3(0.06, 0.12, 0.06),
					Palette.SAFE_BODY,
					_rand_debris_vel(dir, 1.1, 140.0),
					_rand_spin() * 1.5
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.3, 0.0), door_fwd, Tuning.SAFE_BREAK_SPARKS, Palette.COIN)

		BreakableMaterials.Type.WINDOW:
			var shard_cnt: int = maxi(24, Tuning.GLASS_BREAK_SHARDS / 2)
			for i: int in range(shard_cnt):
				var off := Vector3(
					randf_range(-size.x * 0.45, size.x * 0.45),
					randf_range(-size.y * 0.42, size.y * 0.42),
					randf_range(-0.08, 0.08)
				)
				var world_off: Vector3 = global_transform.basis * off
				var col: Color = Palette.GLASS_HI if i % 3 == 0 else Palette.GLASS
				FX.spawn_debris(
					global_position + world_off,
					Debris3D.Kind.GLASS_PRISM,
					Vector3(randf_range(0.10, 0.22), randf_range(0.10, 0.22), randf_range(0.014, 0.024)),
					col,
					_rand_debris_vel(dir, 1.15, 115.0),
					_rand_spin() * 1.4
				)
			FX.spawn_glass_glints(global_position, dir, Tuning.GLASS_BREAK_GLINTS)

		BreakableMaterials.Type.CAMERA:
			for i: int in range(4):
				var c_off := Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), randf_range(-0.12, 0.12))
				var col: Color = Palette.CAMERA_BODY if i % 2 == 0 else Palette.TV_BODY
				FX.spawn_debris(
					global_position + c_off,
					Debris3D.Kind.BOOK,
					Vector3(randf_range(0.08, 0.16), randf_range(0.07, 0.12), randf_range(0.08, 0.15)),
					col,
					_rand_debris_vel(dir, 0.85, 130.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position, dir, Tuning.CAMERA_BREAK_SPARKS, Palette.SPARK)
			FX.spawn_smoke(global_position, 6)

		BreakableMaterials.Type.SHELF:
			# 便利店货架一撞散一地彩色小商品 + 金属层板 + 1 个可吸引警犬的食物
			var goods_palette: Array[Color] = [
				Palette.SHIRT, Palette.COIN, Palette.ROOF_STORE, Palette.CLOTH_LIGHT,
				Palette.FOOD_BREAD, Palette.VENDING_RED, Palette.TV_SCREEN, Palette.UI_TEXT,
			]
			for i: int in range(Tuning.SHELF_GOODS_BREAK_DROP):
				var g_off := Vector3(randf_range(-size.x * 0.45, size.x * 0.45), randf_range(-size.y * 0.35, size.y * 0.40), randf_range(-size.z * 0.35, size.z * 0.35))
				FX.spawn_debris(
					global_position + g_off,
					Debris3D.Kind.GOODS_BOX,
					Vector3(randf_range(0.11, 0.19), randf_range(0.13, 0.24), randf_range(0.11, 0.19)),
					goods_palette[i % goods_palette.size()],
					_rand_debris_vel(dir, 1.25, 145.0),
					_rand_spin() * 1.35
				)
			for i: int in range(5):
				var p_off := Vector3(randf_range(-size.x * 0.35, size.x * 0.35), randf_range(-0.3, 0.4), randf_range(-0.2, 0.2))
				FX.spawn_debris(
					global_position + p_off,
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.55, 0.95), 0.045, randf_range(0.20, 0.32)),
					Palette.CAMERA_BODY if i % 2 == 0 else Palette.ROOF_STORE,
					_rand_debris_vel(dir, 0.95, 100.0),
					_rand_spin()
				)
			FX.spawn_food(global_position + Vector3(0.0, 0.35, 0.0), FoodItem.FoodKind.BREAD, _rand_debris_vel(dir, 0.7, 110.0), _rand_spin() * 0.6)

		BreakableMaterials.Type.REGISTER:
			for i: int in range(Tuning.REGISTER_BREAK_COINS_DEBRIS):
				var c_off := Vector3(randf_range(-0.35, 0.35), randf_range(0.0, 0.45), randf_range(-0.25, 0.25))
				var c_vel: Vector3 = _rand_debris_vel(dir, 1.15, 165.0)
				c_vel.y += randf_range(1.0, 2.2)
				FX.spawn_debris(
					global_position + c_off,
					Debris3D.Kind.GOLD_COIN,
					Vector3(randf_range(0.11, 0.15), 0.028, randf_range(0.11, 0.15)),
					Palette.COIN,
					c_vel,
					_rand_spin() * 1.4
				)
			for i: int in range(6):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.45, 0.45), randf_range(-0.2, 0.2), randf_range(-0.25, 0.25)),
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.42, 0.72), 0.055, randf_range(0.18, 0.28)),
					Palette.WOOD if i % 2 == 0 else Palette.TV_BODY,
					_rand_debris_vel(dir, 0.95, 110.0),
					_rand_spin()
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.3, 0.0), dir, 22, Palette.COIN)

		BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.MOTO:
			# 车辆砸烂：压扁铁皮块 + 4 个轮胎 + 车窗玻璃渣 + 螺丝 + 火花 + 浓烟
			var car_col: Color = _metal_material.albedo_color if _metal_material != null else Palette.CAR_RED
			for i: int in range(7):
				var off := Vector3(randf_range(-size.x * 0.45, size.x * 0.45), randf_range(-0.25, 0.45), randf_range(-size.z * 0.42, size.z * 0.42))
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.PLASTER_CHUNK,
					Vector3(randf_range(0.45, 0.85), 0.08, randf_range(0.45, 0.85)),
					car_col if i % 3 != 0 else Palette.METAL_DARK,
					_rand_debris_vel(dir, 1.15, 130.0),
					_rand_spin() * 0.9
				)
			for _w: int in range(4):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.7, 0.7), 0.1, randf_range(-1.2, 1.2)),
					Debris3D.Kind.GOLD_COIN,
					Vector3(0.55, 0.24, 0.55),
					Palette.CAR_TIRE,
					_rand_debris_vel(dir, 1.05, 150.0),
					_rand_spin() * 1.1
				)
			for i: int in range(16):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.55), randf_range(-0.9, 0.9)),
					Debris3D.Kind.GLASS_PRISM,
					Vector3(randf_range(0.12, 0.22), randf_range(0.12, 0.22), 0.02),
					Palette.GLASS_HI if i % 2 == 0 else Palette.GLASS,
					_rand_debris_vel(dir, 1.25, 140.0),
					_rand_spin() * 1.4
				)
			for _s: int in range(10):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-1.1, 1.1)),
					Debris3D.Kind.METAL_SCREW,
					Vector3(0.06, 0.12, 0.06),
					Palette.METAL_DARK,
					_rand_debris_vel(dir, 1.15, 150.0),
					_rand_spin() * 1.5
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.35, 0.0), dir, 30, Palette.SPARK)
			FX.spawn_smoke(global_position + Vector3(0.0, 0.45, 0.0), 18)

		BreakableMaterials.Type.FENCE when size.y > 2.0:
			_shatter_tree(dir)

		BreakableMaterials.Type.FENCE, BreakableMaterials.Type.BENCH:
			var plank_n: int = 6 if mat_type == BreakableMaterials.Type.FENCE else 8
			for i: int in range(plank_n):
				var off := Vector3(randf_range(-size.x * 0.45, size.x * 0.45), randf_range(-0.25, 0.35), randf_range(-0.2, 0.2))
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.45, 0.85), 0.055, randf_range(0.12, 0.22)),
					StreetSkin.bit(i) if StreetSkin.active() else (Palette.WOOD if i % 3 != 0 else Palette.WOOD_DARK),
					_rand_debris_vel(dir, 1.15, 105.0),
					_rand_spin() * 1.1
				)

		BreakableMaterials.Type.STREET_LAMP:
			for i: int in range(5):
				FX.spawn_debris(
					global_position + Vector3(0.0, randf_range(-1.0, 1.2), 0.0),
					Debris3D.Kind.WOOD_PLANK,
					Vector3(0.14, 0.14, randf_range(0.55, 0.95)),
					Palette.POLE_DARK,
					_rand_debris_vel(dir, 1.0, 110.0),
					_rand_spin()
				)
			for i: int in range(14):
				FX.spawn_debris(
					global_position + Vector3(0.0, size.y * 0.38, 0.0),
					Debris3D.Kind.GLASS_PRISM,
					Vector3(0.14, 0.14, 0.02),
					Palette.LAMP_GLOW if i % 2 == 0 else Palette.GLASS_HI,
					_rand_debris_vel(dir, 1.2, 140.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position + Vector3(0.0, size.y * 0.35, 0.0), dir, 18, Palette.LAMP_GLOW)

		BreakableMaterials.Type.TRASH_CAN, BreakableMaterials.Type.BUCKET:
			var base_col: Color = StreetSkin.tone(1, Palette.TRASH_GREEN) if mat_type == BreakableMaterials.Type.TRASH_CAN else Palette.BUCKET_YELLOW
			for i: int in range(6):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.25, 0.25), randf_range(-0.15, 0.25), randf_range(-0.25, 0.25)),
					Debris3D.Kind.GOODS_BOX,
					Vector3(randf_range(0.16, 0.28), randf_range(0.08, 0.18), randf_range(0.16, 0.26)),
					base_col if i % 2 == 0 else Palette.METAL,
					_rand_debris_vel(dir, 1.15, 130.0),
					_rand_spin() * 1.2
				)
			FX.spawn_sparks(global_position, dir, 12, Palette.SPARK)

		BreakableMaterials.Type.MAILBOX:
			for i: int in range(4):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.3), randf_range(-0.2, 0.2)),
					Debris3D.Kind.PLASTER_CHUNK,
					Vector3(randf_range(0.24, 0.38), 0.06, randf_range(0.24, 0.38)),
					StreetSkin.tone(2, Palette.MAILBOX_BLUE),
					_rand_debris_vel(dir, 1.05, 120.0),
					_rand_spin()
				)
			for _l: int in range(10):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.2, 0.2), randf_range(0.0, 0.35), randf_range(-0.2, 0.2)),
					Debris3D.Kind.GOODS_BOX,
					Vector3(0.20, 0.025, 0.14),
					Palette.UI_TEXT,
					_rand_debris_vel(dir, 1.1, 150.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position, dir, 14, Palette.SPARK)

		BreakableMaterials.Type.VENDING_MACHINE:
			var can_colors: Array[Color] = [Palette.VENDING_RED, Palette.TV_SCREEN, Palette.EXIT_GLOW, Palette.COIN, Palette.ROOF_STORE]
			for i: int in range(Tuning.VENDING_BREAK_CANS):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.5), randf_range(-0.3, 0.3)),
					Debris3D.Kind.DRINK_CAN,
					Vector3(0.11, 0.20, 0.11),
					can_colors[i % can_colors.size()],
					_rand_debris_vel(dir, 1.2, 155.0),
					_rand_spin() * 1.35
				)
			for i: int in range(Tuning.VENDING_BREAK_COINS_DEBRIS):
				var cv: Vector3 = _rand_debris_vel(dir, 1.15, 165.0)
				cv.y += randf_range(1.0, 2.2)
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.4), randf_range(-0.25, 0.25)),
					Debris3D.Kind.GOLD_COIN,
					Vector3(0.13, 0.028, 0.13),
					Palette.COIN,
					cv,
					_rand_spin() * 1.4
				)
			for _s: int in range(10):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.35, 0.35), randf_range(-0.3, 0.4), randf_range(-0.25, 0.25)),
					Debris3D.Kind.GLASS_PRISM,
					Vector3(0.14, 0.14, 0.02),
					Palette.GLASS_HI,
					_rand_debris_vel(dir, 1.15, 130.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.25, 0.0), dir, 22, Palette.SPARK)
			if randf() < Tuning.VENDING_BOMB_DROP_CHANCE:
				_spawn_bomb_supply(1, dir)
			if randf() < Tuning.VENDING_MEDKIT_DROP_CHANCE:
				_spawn_medkit_supply(dir)

		BreakableMaterials.Type.FUEL_PUMP:
			for i: int in range(10):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.45, 0.45), randf_range(-0.3, 0.5), randf_range(-0.35, 0.35)),
					Debris3D.Kind.PLASTER_CHUNK,
					Vector3(randf_range(0.28, 0.52), 0.08, randf_range(0.24, 0.44)),
					Palette.FUEL_PUMP_RED if i % 2 == 0 else Palette.FUEL_PUMP_WHITE,
					_rand_debris_vel(dir, 1.45, 165.0),
					_rand_spin() * 1.5
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.45, 0.0), dir, 32, Palette.EXPLOSION_CORE)
			FX.spawn_smoke(global_position + Vector3(0.0, 0.6, 0.0), 16)

		BreakableMaterials.Type.WOOD_CRATE:
			for i: int in range(8):
				var off := Vector3(randf_range(-size.x * 0.45, size.x * 0.45), randf_range(-size.y * 0.35, size.y * 0.35), randf_range(-size.z * 0.45, size.z * 0.45))
				FX.spawn_debris(
					global_position + off,
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.42, 0.78), 0.055, randf_range(0.14, 0.24)),
					Palette.WOOD_CRATE if i % 3 != 0 else Palette.WOOD_CRATE_DARK,
					_rand_debris_vel(dir, 1.05, 115.0),
					_rand_spin() * 1.15
				)

		BreakableMaterials.Type.GAS_CANISTER:
			for i: int in range(6):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.35), randf_range(-0.2, 0.2)),
					Debris3D.Kind.PLASTER_CHUNK,
					Vector3(randf_range(0.24, 0.42), 0.07, randf_range(0.20, 0.34)),
					Palette.GAS_TANK_RED if i % 2 == 0 else Palette.POLE_DARK,
					_rand_debris_vel(dir, 1.35, 160.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.25, 0.0), dir, 20, Palette.EXPLOSION_CORE)

		BreakableMaterials.Type.DYNAMITE_CRATE:
			for i: int in range(7):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.25), randf_range(-0.25, 0.25)),
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.35, 0.65), 0.05, randf_range(0.14, 0.22)),
					Palette.DYNAMITE_CRATE if i % 3 != 0 else Palette.DYNAMITE_RED,
					_rand_debris_vel(dir, 1.35, 160.0),
					_rand_spin() * 1.4
				)
			FX.spawn_sparks(global_position + Vector3(0.0, 0.2, 0.0), dir, 18, Palette.EXPLOSION_FIRE)

		BreakableMaterials.Type.BLUEPRINT_TABLE:
			for i: int in range(7):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.55, 0.55), randf_range(-0.2, 0.2), randf_range(-0.35, 0.35)),
					Debris3D.Kind.WOOD_PLANK,
					Vector3(randf_range(0.50, 0.85), 0.055, randf_range(0.16, 0.26)),
					Palette.WOOD if i % 2 == 0 else Palette.WOOD_DARK,
					_rand_debris_vel(dir, 1.0, 105.0),
					_rand_spin()
				)
			for i: int in range(6):
				FX.spawn_debris(
					global_position + Vector3(randf_range(-0.4, 0.4), 0.35, randf_range(-0.3, 0.3)),
					Debris3D.Kind.GOODS_BOX,
					Vector3(0.32, 0.022, 0.24),
					Palette.BLUEPRINT_BLUE if i % 2 == 0 else Palette.UI_TEXT,
					_rand_debris_vel(dir, 1.05, 135.0),
					_rand_spin() * 1.2
				)


func _rand_debris_vel(base_dir: Vector3, speed_mult: float = 1.0, spread_deg: float = -1.0) -> Vector3:
	var half_deg: float = Tuning.DEBRIS_SPREAD_DEG if spread_deg < 0.0 else spread_deg
	var base_ang: float = atan2(base_dir.z, base_dir.x)
	var ang: float = base_ang + deg_to_rad(randf_range(-half_deg, half_deg))
	var spd: float = randf_range(Tuning.DEBRIS_SPEED_MIN, Tuning.DEBRIS_SPEED_MAX) * speed_mult
	var vy: float = randf_range(Tuning.DEBRIS_UP_SPEED_MIN, Tuning.DEBRIS_UP_SPEED_MAX) * minf(speed_mult, 1.25)
	return Vector3(cos(ang) * spd, vy, sin(ang) * spd)


func _rand_spin() -> Vector3:
	var m: float = Tuning.DEBRIS_SPIN_MAX
	return Vector3(randf_range(-m, m), randf_range(-m, m), randf_range(-m, m))

class_name NewsReporter
extends CharacterBody3D

# 现场跟拍记者（平衡 3 · Lv.3+ 非攻击压力单位，同屏上限 2）：
# - 4 HP，扛着方块摄像机（带闪烁红点 REC）与地面镜头视野锥，保持 6~10m 距离跟拍玩家
# - 玩家处于镜头视野锥内（12m / ±30°）时，通缉进度增速 ×1.5（由 PoliceDirector 统一汇总到 Investigation）
# - 偶尔向既有 NewsDirector 推送搞笑跟拍字幕（不修改 ui/hud.gd）
# - 可被玩家任意武器/冲刺/爆炸放倒：摄像机作为刚体碎块掉地上 + 增加破坏损失分

signal knocked_out(reporter: NewsReporter, world_pos: Vector3)

const PoliceSpriteScript = preload("res://police/police_sprite.gd")
const VisionConeScript = preload("res://world/vision_cone.gd")

var max_hp: int = 4
var hp: int = 4
var _player: Node3D = null
var _news_director: Node = null
var _dead: bool = false
var _death_elapsed: float = 0.0
var _death_tilt_sign: float = 1.0
var _built: bool = false

var _facing_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _strafe_sign: float = 1.0
var _strafe_flip_timer: float = 3.2
var _nav_refresh_timer: float = 0.0
var _last_nav_dest: Vector3 = Vector3(1e9, 0.0, 1e9)
var _safe_nav_velocity: Vector3 = Vector3.ZERO
var _has_safe_nav_velocity: bool = false
var _knockback_vel: Vector3 = Vector3.ZERO

var _filming_player: bool = false
var _film_check_timer: float = 0.0
var _cone_rebuild_timer: float = 0.0
var _headline_timer: float = 6.0
var _rec_phase: float = 0.0
var _flash_pose_cd: float = 1.6
var _flash_pose_timer: float = 0.0
var _flash_shot_fired: bool = false

var _char_sprite: PoliceSprite = null
var _nav_agent: NavigationAgent3D = null
var _camera_pivot: Node3D = null
var _rec_led_mat: StandardMaterial3D = null
var _vision_cone: VisionCone3D = null
var _rec_label: Label3D = null


func setup(p_player: Node3D, p_news_director: Node = null) -> void:
	_player = p_player
	_news_director = p_news_director
	max_hp = Tuning.REPORTER_MAX_HP
	hp = max_hp
	_strafe_sign = -1.0 if randf() < 0.5 else 1.0
	_film_check_timer = randf_range(0.05, 0.16)
	_headline_timer = randf_range(5.0, 10.0)
	if is_inside_tree() and not _built:
		_build_components()


func _ready() -> void:
	add_to_group(&"reporters")
	collision_layer = 32
	collision_mask = 1 | 4 | 32
	if not _built:
		_build_components()


func is_dead() -> bool:
	return _dead


func is_filming_player() -> bool:
	return (not _dead) and _filming_player


func _build_components() -> void:
	_built = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.66
	col.shape = cap
	col.position = Vector3(0.0, 0.83, 0.0)
	add_child(col)

	_char_sprite = PoliceSpriteScript.new()
	_char_sprite.name = "CharacterSprite"
	_char_sprite.configure_appearance({
		"height": 1.66,
		"shirt_color": Palette.REPORTER_SHIRT,
		"pants_color": Palette.REPORTER_PANTS,
		"skin_color": Palette.SKIN,
		"has_hat": true,
		"hat_color": Palette.REPORTER_VEST,
		"has_vest": true,
		"vest_color": Palette.REPORTER_VEST,
		"has_badge": true,
		"badge_color": Palette.REPORTER_REC_RED,
		"shadow_scale": 0.92,
	})
	_char_sprite.set_tier_art("reporter")
	_char_sprite.set_face("starstruck")
	add_child(_char_sprite)
	_char_sprite.set_redraw_interval(Tuning.POLICE_SPRITE_REDRAW_INTERVAL)

	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavAgent"
	_nav_agent.path_desired_distance = 0.50
	_nav_agent.target_desired_distance = 0.80
	_nav_agent.path_max_distance = 2.0
	_nav_agent.radius = 0.36
	_nav_agent.height = 1.66
	_nav_agent.max_speed = Tuning.REPORTER_SPEED
	_nav_agent.avoidance_enabled = true
	_nav_agent.neighbor_distance = 2.2
	_nav_agent.max_neighbors = 5
	_nav_agent.avoidance_layers = 1
	_nav_agent.avoidance_mask = 1
	_nav_agent.velocity_computed.connect(_on_nav_velocity_computed)
	add_child(_nav_agent)

	# 3D 方块肩扛摄像机 + 闪烁红点 REC
	_build_shoulder_camera()
	# 贴图版记者手里已画了相机：隐藏旧 3D 肩扛摄像机模型
	if _camera_pivot != null:
		for c in _camera_pivot.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false

	# 地面摄像机取景视野锥
	_vision_cone = VisionConeScript.new()
	_vision_cone.name = "CameraVisionCone"
	_vision_cone.position = Vector3(0.0, 0.04, 0.0)
	_vision_cone.visible = not StageRun.active
	add_child(_vision_cone)
	_vision_cone.setup(
		Tuning.REPORTER_CAM_RANGE,
		Tuning.REPORTER_CAM_HALF_DEG,
		Palette.REPORTER_CONE,
		Palette.REPORTER_REC_RED,
		0.22,
		0.72,
		14,
		1.0
	)

	# 头顶闪烁 ● REC 世界空间提示
	_rec_label = Label3D.new()
	_rec_label.name = "RecLabel"
	_rec_label.text = "● REC"
	_rec_label.font = FX.get_ui_font()
	_rec_label.font_size = 42
	_rec_label.outline_size = 9
	_rec_label.pixel_size = 0.0095
	_rec_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rec_label.no_depth_test = true
	_rec_label.shaded = false
	_rec_label.render_priority = 22
	_rec_label.outline_render_priority = 21
	_rec_label.modulate = Palette.REPORTER_REC_RED
	_rec_label.outline_modulate = Palette.OUTLINE
	_rec_label.position = Vector3(0.0, 2.05, 0.0)
	add_child(_rec_label)


func _build_shoulder_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "ShoulderCameraPivot"
	_camera_pivot.position = Vector3(0.0, 1.24, 0.0)
	add_child(_camera_pivot)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Palette.REPORTER_CAMERA
	body_mat.metallic = 0.35
	body_mat.roughness = 0.42
	ProcTextures.apply_outline(body_mat, true)

	var cam_body := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.24, 0.24, 0.46)
	cam_body.mesh = cbox
	cam_body.position = Vector3(0.32, 0.04, 0.14)
	cam_body.material_override = body_mat
	_camera_pivot.add_child(cam_body)

	# 镜头遮光罩
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Palette.CAR_GLASS
	lens_mat.metallic = 0.65
	lens_mat.roughness = 0.15
	var lens := MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.top_radius = 0.105
	lcyl.bottom_radius = 0.085
	lcyl.height = 0.20
	lcyl.radial_segments = 10
	lens.mesh = lcyl
	lens.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	lens.position = Vector3(0.32, 0.04, 0.44)
	lens.material_override = lens_mat
	_camera_pivot.add_child(lens)

	# 顶部提手与麦克风
	var handle := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.08, 0.06, 0.32)
	handle.mesh = hbox
	handle.position = Vector3(0.32, 0.20, 0.14)
	handle.material_override = body_mat
	_camera_pivot.add_child(handle)

	# 闪烁红色 REC 录影指示灯
	_rec_led_mat = StandardMaterial3D.new()
	_rec_led_mat.albedo_color = Palette.REPORTER_REC_RED
	_rec_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rec_led_mat.emission_enabled = true
	_rec_led_mat.emission = Palette.REPORTER_REC_RED
	_rec_led_mat.emission_energy_multiplier = 4.2
	var led := MeshInstance3D.new()
	var lsph := SphereMesh.new()
	lsph.radius = 0.065
	lsph.height = 0.13
	lsph.radial_segments = 8
	lsph.rings = 4
	led.mesh = lsph
	led.position = Vector3(0.45, 0.15, 0.30)
	led.material_override = _rec_led_mat
	_camera_pivot.add_child(led)


func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	_safe_nav_velocity = Vector3(safe_velocity.x, 0.0, safe_velocity.z)
	_has_safe_nav_velocity = true


func take_player_hit(hit_dir: Vector3, _attacker_pos: Vector3, damage: int = 1) -> void:
	if _dead:
		return
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector3.RIGHT
	hp = maxi(0, hp - maxi(1, damage))
	_knockback_vel = dir_xz * 6.5
	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.UI_TEXT, 0.90)
	SFX.play("worker_yelp", -1.5)
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), dir_xz, 8, Palette.COIN)
	if hp <= 0:
		_knock_out(dir_xz)


func take_explosion_hit(blast_origin: Vector3, _blast_radius: float, _is_car: bool = false, _bonus: int = 0) -> void:
	if _dead:
		return
	var out_d := Vector3(global_position.x - blast_origin.x, 0.0, global_position.z - blast_origin.z)
	out_d = out_d.normalized() if out_d.length_squared() > 0.001 else Vector3.RIGHT
	hp = 0
	_knockback_vel = out_d * 9.5
	_knock_out(out_d)


func _knock_out(hit_dir: Vector3) -> void:
	if _dead:
		return
	_dead = true
	_filming_player = false
	_death_elapsed = 0.0
	_death_tilt_sign = -1.0 if hit_dir.x < 0.0 else 1.0
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_nav_agent):
		_nav_agent.avoidance_enabled = false
	if is_instance_valid(_camera_pivot):
		_camera_pivot.visible = false
	if is_instance_valid(_vision_cone):
		_vision_cone.visible = false
	if is_instance_valid(_rec_label):
		_rec_label.visible = false
	if _char_sprite != null:
		_char_sprite.set_redraw_interval(0.02)
		_char_sprite.play("hit")
		_char_sprite.set_face("melt")
		_char_sprite.trigger_flash(Palette.REPORTER_REC_RED, 0.95)

	# 摄像机摔落在地成为可见物理残骸
	var cam_drop_pos: Vector3 = global_position + Vector3(0.0, 1.15, 0.0)
	FX.spawn_debris(
		cam_drop_pos,
		Debris3D.Kind.BOOK,
		Vector3(0.26, 0.24, 0.46),
		Palette.REPORTER_CAMERA,
		hit_dir * 3.8 + Vector3(randf_range(-1.0, 1.0), 3.4, randf_range(-1.0, 1.0)),
		Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	)
	FX.spawn_debris(
		cam_drop_pos + Vector3(0.0, 0.1, 0.15),
		Debris3D.Kind.GLASS_PRISM,
		Vector3(0.16, 0.16, 0.08),
		Palette.GLASS_HI,
		hit_dir * 4.5 + Vector3(0.0, 3.8, 0.0),
		Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
	)
	FX.spawn_sparks(cam_drop_pos, Vector3.UP, 16, Palette.REPORTER_REC_RED)
	SFX.play("worker_yelp", 0.5)
	SFX.play("electric_break", -2.0)

	# 放倒记者增加破坏损失分 + 掉现金
	FX.register_hit_reward(Tuning.REPORTER_KILL_LOSS, global_position + Vector3(0.0, 1.4, 0.0), true, false)
	var cash_vel: Vector3 = hit_dir * 2.4 + Vector3(0.0, 3.8, 0.0)
	FX.spawn_pickup_item(global_position + Vector3(0.0, 0.7, 0.0), PickupItem.KIND_CASH, cash_vel, 120)
	FX.spawn_popup(global_position + Vector3(0.0, 2.15, 0.0), "放倒记者! 掉落摄像机!", true, Palette.COIN)

	if is_instance_valid(_news_director) and _news_director.has_method("on_reporter_knocked_out"):
		_news_director.call("on_reporter_knocked_out")
	knocked_out.emit(self, global_position)


func _process(delta: float) -> void:
	if _dead:
		_death_elapsed += delta
		var dp: float = clampf(_death_elapsed / 0.75, 0.0, 1.0)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 20.0 * delta)
		global_position += Vector3(_knockback_vel.x, 0.0, _knockback_vel.z) * delta
		var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
		global_position.y = lerpf(global_position.y, gy, clampf(delta * 14.0, 0.0, 1.0))
		if _char_sprite != null:
			var fall_p: float = clampf(dp / 0.30, 0.0, 1.0)
			_char_sprite.set_extra_tilt(_death_tilt_sign * deg_to_rad(86.0) * fall_p)
			_char_sprite.set_squashed_flat(fall_p > 0.6)
			_char_sprite.set_opacity(clampf(1.0 - maxf(0.0, (dp - 0.35) / 0.65), 0.0, 1.0))
			_char_sprite.play("idle")
		if dp >= 1.0:
			queue_free()
		return

	# REC 红灯与头顶标识闪烁
	_rec_phase += delta * (7.5 if _filming_player else 3.2)
	var blink_on: bool = sin(_rec_phase) >= -0.15
	if _rec_led_mat != null:
		_rec_led_mat.emission_energy_multiplier = (5.2 if blink_on else 0.4) if _filming_player else (2.4 if blink_on else 0.3)
	if _rec_label != null:
		if _filming_player:
			_rec_label.text = "● REC ×1.5" if blink_on else "○ REC ×1.5"
			_rec_label.modulate = Palette.REPORTER_REC_RED
		else:
			_rec_label.text = "● REC"
			_rec_label.modulate = Palette.REPORTER_VEST

	var yaw: float = atan2(_facing_dir.x, _facing_dir.z)
	if _camera_pivot != null:
		_camera_pivot.rotation.y = yaw
	if _vision_cone != null:
		_vision_cone.rotation.y = yaw
		_vision_cone.set_alert(_filming_player)
		_cone_rebuild_timer -= delta
		if _cone_rebuild_timer <= 0.0:
			_cone_rebuild_timer = 0.12
			_vision_cone.rebuild_mesh(true)


func _physics_process(delta: float) -> void:
	if _dead or RunState.run_ended or not is_instance_valid(_player):
		return

	_strafe_flip_timer -= delta
	if _strafe_flip_timer <= 0.0:
		_strafe_flip_timer = randf_range(2.8, 4.8)
		_strafe_sign = -_strafe_sign

	var p_pos: Vector3 = _player.global_position
	var to_p := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
	var dist_p: float = to_p.length()
	var dir_to_p: Vector3 = (to_p / dist_p) if dist_p > 0.05 else _facing_dir

	# 始终把摄像机对准玩家
	_facing_dir = _facing_dir.lerp(dir_to_p, clampf(delta * 8.0, 0.0, 1.0))
	_facing_dir.y = 0.0
	if _facing_dir.length_squared() > 0.001:
		_facing_dir = _facing_dir.normalized()

	# 维持 6~10m 最佳跟拍距离（太远追、太近倒退、合适距离绕侧跟拍）
	var desired_vel := Vector3.ZERO
	var using_nav: bool = false
	if dist_p > Tuning.REPORTER_PREF_DIST_MAX - 0.4:
		using_nav = true
		var nav_d: Vector3 = _compute_nav_dir(p_pos, delta)
		desired_vel = nav_d * Tuning.REPORTER_SPEED
	elif dist_p < Tuning.REPORTER_PREF_DIST_MIN - 0.3:
		var side := Vector3(-dir_to_p.z * _strafe_sign, 0.0, dir_to_p.x * _strafe_sign)
		desired_vel = (-dir_to_p * 0.82 + side * 0.45).normalized() * (Tuning.REPORTER_SPEED * 0.88)
	else:
		var side := Vector3(-dir_to_p.z * _strafe_sign, 0.0, dir_to_p.x * _strafe_sign)
		desired_vel = side * (Tuning.REPORTER_SPEED * 0.46)

	var final_vel: Vector3 = desired_vel
	if is_instance_valid(_nav_agent) and _nav_agent.avoidance_enabled:
		if using_nav:
			_nav_agent.set_velocity(desired_vel)
			if _has_safe_nav_velocity and _safe_nav_velocity.length_squared() > 0.01:
				final_vel = desired_vel * 0.42 + _safe_nav_velocity * 0.58
		else:
			_nav_agent.set_velocity(Vector3.ZERO)

	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 22.0 * delta)
	final_vel += _knockback_vel

	var vy: float = velocity.y
	if not is_on_floor():
		vy -= 16.0 * delta
	else:
		vy = 0.0
	velocity = Vector3(final_vel.x, vy, final_vel.z)
	move_and_slide()
	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y

	# 节流检查玩家是否处于摄像机取景锥内
	_film_check_timer -= delta
	if _film_check_timer <= 0.0:
		_film_check_timer = 0.15
		_filming_player = _check_filming_player(dist_p, dir_to_p)

	if _filming_player:
		_headline_timer -= delta
		if _headline_timer <= 0.0:
			_headline_timer = randf_range(14.0, 22.0)
			if is_instance_valid(_news_director) and _news_director.has_method("on_reporter_filming"):
				_news_director.call("on_reporter_filming")

	if _char_sprite != null:
		if absf(_facing_dir.x) > absf(_facing_dir.z):
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _facing_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
		else:
			_char_sprite.set_facing(CharacterSprite.Facing.FRONT if _facing_dir.z >= 0.0 else CharacterSprite.Facing.BACK)
		var move_spd: float = Vector2(velocity.x, velocity.z).length()
		_char_sprite.set_move_speed(move_spd)
		if _flash_pose_timer > 0.0:
			_flash_pose_timer = maxf(0.0, _flash_pose_timer - delta)
			if _flash_pose_timer > 0.65:
				_char_sprite.set_face("rage")
				_char_sprite.play("windup")
			else:
				if not _flash_shot_fired:
					_flash_shot_fired = true
					_char_sprite.set_face("staring")
					_char_sprite.play("swing")
					_char_sprite.trigger_flash(Color.WHITE, 0.72)
				else:
					_char_sprite.set_face("staring")
					_char_sprite.play("run" if move_spd > 0.35 else "idle")
		else:
			_char_sprite.set_face("starstruck")
			_char_sprite.play("run" if move_spd > 0.35 else "idle")
			if _filming_player:
				_flash_pose_cd -= delta
				if _flash_pose_cd <= 0.0:
					_flash_pose_cd = randf_range(2.4, 3.6)
					_flash_pose_timer = 1.0
					_flash_shot_fired = false


func _check_filming_player(dist_p: float, dir_to_p: Vector3) -> bool:
	if dist_p > Tuning.REPORTER_CAM_RANGE:
		return false
	var ang: float = _facing_dir.angle_to(dir_to_p)
	if ang > deg_to_rad(Tuning.REPORTER_CAM_HALF_DEG):
		return false
	var world: World3D = get_world_3d()
	if world == null:
		return true
	var eye_p: Vector3 = global_position + Vector3(0.0, 1.25, 0.0)
	var tgt_p: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	return VisionCone3D.has_line_of_sight(world.direct_space_state, eye_p, tgt_p, 1)


func _compute_nav_dir(dest: Vector3, delta: float) -> Vector3:
	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			_nav_refresh_timer -= delta
			if _nav_refresh_timer <= 0.0 or dest.distance_squared_to(_last_nav_dest) > 0.45:
				_nav_agent.target_position = dest
				_last_nav_dest = dest
				_nav_refresh_timer = randf_range(0.32, 0.48)
			if not _nav_agent.is_navigation_finished():
				var next_pt: Vector3 = _nav_agent.get_next_path_position()
				var to_next := Vector3(next_pt.x - global_position.x, 0.0, next_pt.z - global_position.z)
				if to_next.length_squared() > 0.0025:
					return to_next.normalized()
	var fb := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
	return fb.normalized() if fb.length_squared() > 0.0025 else Vector3.FORWARD

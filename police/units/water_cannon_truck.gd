class_name WaterCannonTruck
extends CharacterBody3D

# 高压水枪车（警察兵种第二批 - Lv.10 起，同时最多 1 辆）：
# - 低模重型水炮卡车，顶上有一门可旋转的水炮，开到离玩家 10~14m 处停下
# - 喷出高压水柱（持续 2.5s，冷却 5s）：
#   * 打中玩家：每秒往后推 6m + 每秒掉少量血
#   * 地面留湿地贴花（持续 10s），玩家在湿地上转向和停止响应降到 30%
#   * 扫到火焰立即浇灭（Breakable 着火、MolotovHazard、DodgeFirePatch/This is fine、Police 燃烧、MaodieFirePoolNode）
# - 车有血量，可被玩家近战/远程/炸弹/撞车砸烂，掉损失分，砸烂后司机下车变成巡警

signal spray_started(truck: WaterCannonTruck)
signal spray_ended(truck: WaterCannonTruck)
signal fire_extinguished(truck: WaterCannonTruck, pos: Vector3)
signal truck_destroyed(truck: WaterCannonTruck, pos: Vector3)

enum TruckState {
	APPROACH = 0,
	SPRAYING = 1,
	COOLDOWN = 2,
	DESTROYED = 3,
}


class WetFloorPatch extends Node3D:
	static var s_active_patches: Array = []

	var radius: float = 2.1
	var duration: float = 10.0
	var _age: float = 0.0
	var _mat: StandardMaterial3D = null
	var _ring_mat: StandardMaterial3D = null
	var _expired: bool = false

	func setup_wet(world_pos: Vector3, p_radius: float, p_duration: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(world_pos.x, gy + 0.032, world_pos.z)
		radius = maxf(0.8, p_radius)
		duration = maxf(1.0, p_duration)
		_age = 0.0
		_expired = false

		# 清理失效项并限制全图上限
		var alive: Array = []
		for p_v: Variant in s_active_patches:
			if is_instance_valid(p_v) and not (p_v as WetFloorPatch)._expired:
				alive.append(p_v)
		s_active_patches = alive
		while s_active_patches.size() >= Tuning.TROOP_WATER_WET_MAX_PATCHES:
			var old: WetFloorPatch = s_active_patches.pop_front() as WetFloorPatch
			if is_instance_valid(old):
				old._expired = true
				old.queue_free()
		s_active_patches.append(self)

		_build_visual()

	func _ready() -> void:
		add_to_group(&"wet_floor_patches")

	func _exit_tree() -> void:
		if is_in_group(&"wet_floor_patches"):
			remove_from_group(&"wet_floor_patches")
		var idx: int = s_active_patches.find(self)
		if idx >= 0:
			s_active_patches.remove_at(idx)

	func _build_visual() -> void:
		var disc := MeshInstance3D.new()
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius * 1.04
		cyl.height = 0.018
		cyl.radial_segments = 18
		disc.mesh = cyl
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.16, 0.54, 0.88, 0.44)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.roughness = 0.08
		_mat.metallic = 0.25
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		disc.material_override = _mat
		add_child(disc)

		var ring := MeshInstance3D.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pl := PlaneMesh.new()
		pl.size = Vector2(radius * 2.02, radius * 2.02)
		ring.mesh = pl
		ring.position.y = 0.014
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
		_ring_mat.albedo_color = Color(0.68, 0.90, 1.0, 0.24)
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		ring.material_override = _ring_mat
		add_child(ring)

	func _physics_process(delta: float) -> void:
		if _expired:
			return
		if RunState.run_ended:
			_expired = true
			queue_free()
			return
		_age += delta
		if _age >= duration:
			_expired = true
			queue_free()
			return
		var fade: float = clampf((duration - _age) / 1.4, 0.0, 1.0)
		var shimmer: float = 0.90 + 0.14 * sin(_age * 6.5)
		if _mat != null:
			_mat.albedo_color.a = 0.44 * fade * shimmer
		if _ring_mat != null:
			_ring_mat.albedo_color.a = 0.24 * fade

	func contains_xz(world_pos: Vector3) -> bool:
		if _expired:
			return false
		var dx: float = world_pos.x - global_position.x
		var dz: float = world_pos.z - global_position.z
		return dx * dx + dz * dz <= radius * radius

	static func is_point_wet(world_pos: Vector3) -> bool:
		for p_v: Variant in s_active_patches:
			if is_instance_valid(p_v) and (p_v as WetFloorPatch).contains_xz(world_pos):
				return true
		return false


var truck_state: int = TruckState.APPROACH
var max_hp: int = 24
var hp: int = 24
var _player: Node3D = null
var _director: Node = null
var _damage_mult: float = 1.0
var _body_yaw: float = 0.0
var _turret_yaw: float = 0.0
var _spray_timer: float = 0.0
var _cd_timer: float = 1.2
var _dps_accum: float = 0.0
var _wet_spawn_cd: float = 0.0
var _spray_fx_cd: float = 0.0
var _siren_phase: float = 0.0
var _hit_flash_timer: float = 0.0

var _model_root: Node3D = null
var _turret_pivot: Node3D = null
var _muzzle: Node3D = null
var _siren_red: StandardMaterial3D = null
var _siren_blue: StandardMaterial3D = null
var _beam_mesh: MeshInstance3D = null
var _beam_mat: StandardMaterial3D = null
var _hp_bar_root: Node3D = null
var _hp_bar_img: Image = null
var _hp_bar_tex: ImageTexture = null


func setup(p_player: Node3D, p_director: Node, spawn_pos: Vector3, hp_mult: float = 1.0, dmg_mult: float = 1.0) -> void:
	_player = p_player
	_director = p_director
	max_hp = maxi(12, int(roundf(float(Tuning.TROOP_WATER_HP) * clampf(hp_mult, 0.8, 2.5))))
	hp = max_hp
	_damage_mult = maxf(dmg_mult, 1.0)
	var gy: float = FX.sample_ground_y(spawn_pos, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(spawn_pos.x, gy, spawn_pos.z)
	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		if to_p.length_squared() > 0.01:
			_body_yaw = atan2(to_p.x, to_p.z)
			_turret_yaw = _body_yaw
	_build_components()


func _ready() -> void:
	add_to_group(&"water_trucks")
	collision_layer = 32
	collision_mask = 1 | 2 | 4 | 32


func _exit_tree() -> void:
	if is_in_group(&"water_trucks"):
		remove_from_group(&"water_trucks")


func is_destroyed() -> bool:
	return truck_state == TruckState.DESTROYED


func is_spraying() -> bool:
	return truck_state == TruckState.SPRAYING


func get_hit_radius() -> float:
	return 2.05


func _build_components() -> void:
	# 车身碰撞体
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.25, 2.40, 5.0)
	col.shape = box
	col.position = Vector3(0.0, 1.20, 0.0)
	add_child(col)

	var info: Dictionary = TroopModels.build_water_cannon_truck_mesh(self)
	_model_root = info["root"] as Node3D
	_turret_pivot = info["turret_pivot"] as Node3D
	_muzzle = info["muzzle"] as Node3D
	_siren_red = info["siren_red_mat"] as StandardMaterial3D
	_siren_blue = info["siren_blue_mat"] as StandardMaterial3D

	# 高压水柱网格（半透明亮蓝圆柱 + 白色泡沫核心，top_level 方便对齐炮口与射程）
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "WaterCannonBeam"
	_beam_mesh.top_level = true
	_beam_mesh.visible = false
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.24
	cyl.height = 1.0
	cyl.radial_segments = 12
	_beam_mesh.mesh = cyl
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = Color(0.45, 0.85, 1.0, 0.72)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.emission_enabled = true
	_beam_mat.emission = Color(0.55, 0.90, 1.0)
	_beam_mat.emission_energy_multiplier = 2.0
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mesh.material_override = _beam_mat
	add_child(_beam_mesh)

	_build_hp_bar()


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "WaterTruckHPBar"
	_hp_bar_root.position = Vector3(0.0, 3.35, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	_hp_bar_img = Image.create_empty(84, 12, false, Image.FORMAT_RGBA8)
	_hp_bar_tex = ImageTexture.create_from_image(_hp_bar_img)
	var sp := Sprite3D.new()
	sp.texture = _hp_bar_tex
	sp.pixel_size = 0.019
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.shaded = false
	sp.render_priority = 24
	_hp_bar_root.add_child(sp)


func _refresh_hp_bar() -> void:
	if _hp_bar_root == null or _hp_bar_img == null or _hp_bar_tex == null:
		return
	if truck_state == TruckState.DESTROYED or hp <= 0 or hp >= max_hp:
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_hp_bar_img.fill(Palette.OUTLINE)
	_hp_bar_img.fill_rect(Rect2i(1, 1, 82, 10), Palette.HP_BAR_BG)
	var fill_w: int = maxi(1, int(roundf(82.0 * ratio)))
	var fill_col: Color = Palette.POLICE_ALERT_RED if ratio <= 0.35 else Color(0.28, 0.78, 1.0)
	_hp_bar_img.fill_rect(Rect2i(1, 1, fill_w, 10), fill_col)
	_hp_bar_tex.update(_hp_bar_img)


func _physics_process(delta: float) -> void:
	if truck_state == TruckState.DESTROYED:
		return
	if RunState.run_ended:
		if is_instance_valid(_beam_mesh):
			_beam_mesh.visible = false
		return

	# 警灯闪烁
	_siren_phase += delta * 16.0
	var red_on: bool = sin(_siren_phase) >= 0.0
	if _siren_red != null:
		_siren_red.emission_energy_multiplier = 4.2 if red_on else 0.4
	if _siren_blue != null:
		_siren_blue.emission_energy_multiplier = 0.4 if red_on else 4.2

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if is_instance_valid(_model_root):
			_model_root.position.x = sin(_hit_flash_timer * 75.0) * 0.08
	elif is_instance_valid(_model_root):
		_model_root.position.x = 0.0

	if not is_instance_valid(_player):
		return

	var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	var dist_p: float = to_p.length()
	var dir_to_p: Vector3 = (to_p / dist_p) if dist_p > 0.05 else Vector3(sin(_body_yaw), 0.0, cos(_body_yaw))
	var desired_yaw: float = atan2(dir_to_p.x, dir_to_p.z)

	# 顶部水炮始终追踪玩家（喷水时转速慢一点，给玩家绕侧机会）
	var turn_spd: float = 1.45 if truck_state == TruckState.SPRAYING else 3.2
	_turret_yaw = _move_angle_toward(_turret_yaw, desired_yaw, turn_spd * delta)
	if is_instance_valid(_turret_pivot):
		_turret_pivot.rotation.y = _turret_yaw - _body_yaw

	var horiz_vel := Vector3.ZERO
	match truck_state:
		TruckState.APPROACH:
			if is_instance_valid(_beam_mesh):
				_beam_mesh.visible = false
			if dist_p > Tuning.TROOP_WATER_STOP_DIST_MAX:
				_body_yaw = _move_angle_toward(_body_yaw, desired_yaw, 2.2 * delta)
				horiz_vel = Vector3(sin(_body_yaw), 0.0, cos(_body_yaw)) * Tuning.TROOP_WATER_MOVE_SPEED
			elif dist_p < Tuning.TROOP_WATER_STOP_DIST_MIN - 2.0:
				# 离太近稍微缓退保持射界
				horiz_vel = -dir_to_p * (Tuning.TROOP_WATER_MOVE_SPEED * 0.45)
			else:
				_cd_timer -= delta
				if _cd_timer <= 0.0:
					start_spray()

		TruckState.SPRAYING:
			_spray_timer -= delta
			_update_water_beam(delta)
			if _spray_timer <= 0.0:
				truck_state = TruckState.COOLDOWN
				_cd_timer = Tuning.TROOP_WATER_SPRAY_CD
				if is_instance_valid(_beam_mesh):
					_beam_mesh.visible = false
				spray_ended.emit(self)

		TruckState.COOLDOWN:
			if is_instance_valid(_beam_mesh):
				_beam_mesh.visible = false
			_cd_timer -= delta
			if dist_p > Tuning.TROOP_WATER_STOP_DIST_MAX + 2.0:
				_body_yaw = _move_angle_toward(_body_yaw, desired_yaw, 2.2 * delta)
				horiz_vel = Vector3(sin(_body_yaw), 0.0, cos(_body_yaw)) * Tuning.TROOP_WATER_MOVE_SPEED
			if _cd_timer <= 0.0 and dist_p <= Tuning.TROOP_WATER_RANGE:
				start_spray()

	rotation.y = _body_yaw
	var vel_y: float = velocity.y
	if not is_on_floor():
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0
	velocity = Vector3(horiz_vel.x, vel_y, horiz_vel.z)
	move_and_slide()
	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y


func start_spray() -> void:
	if truck_state == TruckState.DESTROYED:
		return
	truck_state = TruckState.SPRAYING
	_spray_timer = Tuning.TROOP_WATER_SPRAY_SEC
	_wet_spawn_cd = 0.0
	_spray_fx_cd = 0.0
	_dps_accum = 0.0
	SFX.play("dash_whoosh", 1.2, 0.72)
	SFX.play("air_wind", 1.5, 1.15)
	FX.spawn_popup(global_position + Vector3(0.0, 3.2, 0.0), "高压水炮!", false, Color(0.35, 0.85, 1.0))
	spray_started.emit(self)


func _update_water_beam(delta: float) -> void:
	var beam_dir := Vector3(sin(_turret_yaw), 0.0, cos(_turret_yaw)).normalized()
	var muzzle_pos: Vector3 = _muzzle.global_position if is_instance_valid(_muzzle) else (global_position + Vector3(0.0, 2.75, 0.0) + beam_dir * 1.5)
	var beam_len: float = Tuning.TROOP_WATER_RANGE

	# 射线检测是否被建筑墙体挡住水柱
	var w3d: World3D = get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(muzzle_pos.x, global_position.y + 1.0, muzzle_pos.z),
			Vector3(muzzle_pos.x, global_position.y + 1.0, muzzle_pos.z) + beam_dir * beam_len,
			1
		)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col != null and is_instance_valid(col) and (col is Node) and (col as Node).name != "WorldGroundPhysics":
				var hp3: Vector3 = hit["position"] as Vector3
				beam_len = clampf(Vector2(hp3.x - muzzle_pos.x, hp3.z - muzzle_pos.z).length(), 1.5, Tuning.TROOP_WATER_RANGE)

	var end_ground_y: float = FX.sample_ground_y(muzzle_pos + beam_dir * beam_len, Tuning.BLOCK_ROAD_Y) + 0.55
	var end_pos := Vector3(muzzle_pos.x + beam_dir.x * beam_len, end_ground_y, muzzle_pos.z + beam_dir.z * beam_len)

	# 定位并拉伸水柱圆柱（CylinderMesh 沿局部 +Y 轴）
	if is_instance_valid(_beam_mesh):
		var span: Vector3 = end_pos - muzzle_pos
		var span_len: float = maxf(0.5, span.length())
		var span_dir: Vector3 = span / span_len
		var mid: Vector3 = (muzzle_pos + end_pos) * 0.5
		var pulse_r: float = 0.92 + 0.16 * sin(float(Time.get_ticks_msec()) * 0.04)
		var up_ref: Vector3 = Vector3.UP if absf(span_dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		var x_axis: Vector3 = up_ref.cross(span_dir).normalized()
		var z_axis: Vector3 = span_dir.cross(x_axis).normalized()
		_beam_mesh.visible = true
		_beam_mesh.global_transform = Transform3D(Basis(x_axis * pulse_r, span_dir * span_len, z_axis * pulse_r), mid)

	# 沿途定期生成水花和湿地贴花
	_spray_fx_cd -= delta
	if _spray_fx_cd <= 0.0:
		_spray_fx_cd = 0.08
		FX.spawn_sparks(end_pos, Vector3.UP, 6, Color(0.65, 0.92, 1.0))
	_wet_spawn_cd -= delta
	if _wet_spawn_cd <= 0.0:
		_wet_spawn_cd = 0.24
		var sample_frac: float = randf_range(0.32, 0.95)
		var wet_pos: Vector3 = Vector3(muzzle_pos.x, global_position.y, muzzle_pos.z) + beam_dir * (beam_len * sample_frac)
		spawn_wet_floor_patch(wet_pos)

	# 命中玩家：每秒后推 6m + 少量伤害
	var beam_origin_xz := Vector3(muzzle_pos.x, global_position.y, muzzle_pos.z)
	if is_instance_valid(_player):
		if _point_in_beam(_player.global_position, beam_origin_xz, beam_dir, beam_len, Tuning.TROOP_WATER_BEAM_HALF_WIDTH + Tuning.PLAYER_RADIUS):
			if _player.has_method("apply_water_push"):
				_player.call("apply_water_push", beam_dir * Tuning.TROOP_WATER_PUSH_SPEED, 0.14)
			_dps_accum += Tuning.TROOP_WATER_DPS * delta
			var dmg_tick: int = int(floorf(_dps_accum))
			if dmg_tick > 0:
				_dps_accum -= float(dmg_tick)
				if _player.has_method("take_damage"):
					_player.call("take_damage", maxi(1, int(roundf(float(dmg_tick) * _damage_mult))), global_position, 0.0, 0.0, 1.0, false, "water_cannon")
			# 玩家脚下也变湿
			if _wet_spawn_cd <= 0.05:
				spawn_wet_floor_patch(_player.global_position)

	# 浇灭沿途火焰
	extinguish_fires_along_beam(beam_origin_xz, beam_dir, beam_len)


func spawn_wet_floor_patch(world_pos: Vector3) -> WetFloorPatch:
	# 如果附近 1.5m 内已有新鲜湿地贴花则刷新时长，避免堆叠过多节点
	for p_v: Variant in WetFloorPatch.s_active_patches:
		if is_instance_valid(p_v):
			var wp: WetFloorPatch = p_v as WetFloorPatch
			if Vector2(wp.global_position.x - world_pos.x, wp.global_position.z - world_pos.z).length() <= 1.5:
				wp._age = 0.0
				return wp
	var parent_3d: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(parent_3d):
		parent_3d = get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return null
	var patch := WetFloorPatch.new()
	patch.name = "WetFloorPatch_%d" % Time.get_ticks_msec()
	parent_3d.add_child(patch)
	patch.setup_wet(world_pos, Tuning.TROOP_WATER_WET_RADIUS, Tuning.TROOP_WATER_WET_DURATION)
	return patch


func extinguish_fires_along_beam(origin_xz: Vector3, beam_dir: Vector3, beam_len: float) -> int:
	var ext_count: int = 0
	var hw: float = Tuning.TROOP_WATER_BEAM_HALF_WIDTH + 1.35

	# 1. 可破坏物件燃烧（Breakable.s_burning_list + 正在燃烧的车辆）
	for b_v: Variant in Breakable.s_burning_list.duplicate():
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or not b.is_on_fire():
			continue
		if _point_in_beam(b.global_position, origin_xz, beam_dir, beam_len, hw):
			if b.has_method("extinguish_fire") and bool(b.call("extinguish_fire")):
				ext_count += 1
				_spawn_extinguish_fx(b.global_position)

	# 2. 特警燃烧瓶火池（molotov_pools & molotov_warnings）
	if is_inside_tree():
		for grp: StringName in [&"molotov_pools", &"molotov_warnings"]:
			for m_v: Variant in get_tree().get_nodes_in_group(grp).duplicate():
				if not is_instance_valid(m_v) or not (m_v is Node3D):
					continue
				var m3d: Node3D = m_v as Node3D
				if _point_in_beam(m3d.global_position, origin_xz, beam_dir, beam_len, hw + 1.0):
					if m3d.has_method("extinguish"):
						m3d.call("extinguish")
					else:
						m3d.queue_free()
					ext_count += 1
					_spawn_extinguish_fx(m3d.global_position)

	# 3. 烈火战车火带（DodgeFirePatch，同时消除 This is fine 的站在火里状态）
	for dp_v: Variant in DodgeFirePatch.s_active_patches.duplicate():
		if not is_instance_valid(dp_v) or not (dp_v is Node3D):
			continue
		var dp3d: Node3D = dp_v as Node3D
		if _point_in_beam(dp3d.global_position, origin_xz, beam_dir, beam_len, hw + 0.6):
			if dp3d.has_method("extinguish"):
				dp3d.call("extinguish")
			else:
				dp3d.queue_free()
			ext_count += 1
			_spawn_extinguish_fx(dp3d.global_position)

	# 4. 警察身上的燃烧异常
	if is_inside_tree():
		for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.has_method("extinguish_burn") and _point_in_beam(cop.global_position, origin_xz, beam_dir, beam_len, hw):
				if bool(cop.call("extinguish_burn")):
					ext_count += 1
					_spawn_extinguish_fx(cop.global_position)

	# 5. Boss 留下的火焰池（耄耋 MaodieFirePoolNode，挂在 VFX 层，无需修改 boss/）
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		for child: Node in vfx_layer.get_children():
			if not is_instance_valid(child) or not (child is Node3D):
				continue
			if child is MaodieAttacks.MaodieFirePoolNode:
				var fp3d: Node3D = child as Node3D
				if _point_in_beam(fp3d.global_position, origin_xz, beam_dir, beam_len, hw + 1.1):
					var fpos: Vector3 = fp3d.global_position
					fp3d.queue_free()
					ext_count += 1
					_spawn_extinguish_fx(fpos)

	return ext_count


func _spawn_extinguish_fx(pos: Vector3) -> void:
	FX.spawn_smoke(pos + Vector3(0.0, 0.35, 0.0), 4)
	FX.spawn_popup(pos + Vector3(0.0, 1.15, 0.0), "火灭了!", false, Color(0.68, 0.92, 1.0))
	fire_extinguished.emit(self, pos)


func _point_in_beam(pt: Vector3, origin_xz: Vector3, dir_xz: Vector3, length: float, half_w: float) -> bool:
	var rel := Vector3(pt.x - origin_xz.x, 0.0, pt.z - origin_xz.z)
	var proj: float = rel.dot(dir_xz)
	if proj < -0.5 or proj > length + 0.6:
		return false
	var perp: Vector3 = rel - dir_xz * proj
	return perp.length() <= half_w


func take_player_damage(amount: int, hit_pos: Vector3 = Vector3.ZERO, _source: String = "") -> bool:
	if truck_state == TruckState.DESTROYED:
		return false
	var dmg: int = maxi(1, amount)
	hp = maxi(0, hp - dmg)
	_hit_flash_timer = 0.16
	_refresh_hp_bar()
	var imp: Vector3 = hit_pos if hit_pos.length_squared() > 0.01 else (global_position + Vector3(0.0, 1.3, 0.0))
	SFX.play("metal_hit", 0.5)
	FX.spawn_sparks(imp, Vector3.UP, 10, Palette.SPARK)
	if hp <= 0:
		_destroy_truck()
		return true
	return false


func _destroy_truck() -> void:
	if truck_state == TruckState.DESTROYED:
		return
	truck_state = TruckState.DESTROYED
	if is_instance_valid(_beam_mesh):
		_beam_mesh.visible = false
	if is_instance_valid(_hp_bar_root):
		_hp_bar_root.visible = false

	var pos: Vector3 = global_position
	SFX.play("car_explode", 1.2)
	FX.add_trauma(0.55)
	FX.spawn_sparks(pos + Vector3(0.0, 1.1, 0.0), Vector3.UP, 30, Palette.EXPLOSION_FIRE)
	FX.spawn_fire_puff(pos + Vector3(0.0, 1.0, 0.0), 2.4)
	FX.spawn_dust(pos, Vector3.UP, 16, Palette.RUBBLE_DUST, Vector3(1.6, 0.4, 1.6))

	# 砸烂水枪车：掉大额损失分 + 记入击毁车辆/兵种统计
	FX.register_hit_reward(Tuning.TROOP_WATER_KILL_LOSS, pos + Vector3(0.0, 1.8, 0.0), true, true)
	FX.spawn_popup(pos + Vector3(0.0, 2.6, 0.0), "水枪车砸烂! +¥%d" % Tuning.TROOP_WATER_KILL_LOSS, true, Palette.COIN)
	RunState.record_car_destroyed(true)
	RunState.record_police_kill("water_truck")
	Investigation.add_kill_progress("water_truck")

	# 开车的人下来变成普通巡警
	if is_instance_valid(_director) and _director.has_method("_spawn_unit"):
		var driver_pos: Vector3 = pos + Vector3(cos(_body_yaw) * 1.8, 0.0, -sin(_body_yaw) * 1.8)
		driver_pos.y = FX.sample_ground_y(driver_pos, Tuning.BLOCK_ROAD_Y)
		var driver: Variant = _director.call("_spawn_unit", PoliceTiers.Tier.PATROL, driver_pos, true)
		if is_instance_valid(driver):
			FX.spawn_popup(driver_pos + Vector3(0.0, 2.0, 0.0), "司机下车!", false, Palette.POLICE_ALERT_RED)

	truck_destroyed.emit(self, pos)
	queue_free()


static func _move_angle_toward(current: float, target: float, max_delta: float) -> float:
	var diff: float = wrapf(target - current, -PI, PI)
	if absf(diff) <= max_delta:
		return target
	return current + signf(diff) * max_delta

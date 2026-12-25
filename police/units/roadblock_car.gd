class_name RoadblockCar
extends Node

# 拦路警车战术控制器（挂在 Breakable(POLICE_CAR) 节点下）：
# - 预判玩家移动方向，在前方约 15m 路口/路段横停
# - 停稳后从车后下来 2~3 名现有巡警躲在车后掩体开枪（车身挡子弹，车后受远程伤害减半）
# - 玩家踹车、开车撞或炸它时，警车翻滚飞出 4~6 米，沿途压到的警察直接倒地
# - 落地后仍可被砸烂并正常掉损失分

signal flip_started(car: Breakable, push_dir: Vector3)
signal police_crushed(car: Breakable, cop: Node3D)

var car: Breakable = null
var player: Node3D = null
var cover_side_dir: Vector3 = Vector3(0.0, 0.0, -1.0) # 车后（远离玩家的一侧）方向
var crew: Array[Police] = []

var arrived: bool = false
var flipped: bool = false
var _flip_active: bool = false
var _flip_elapsed: float = 0.0
var _flip_duration: float = 0.58
var _flip_start: Vector3 = Vector3.ZERO
var _flip_end: Vector3 = Vector3.ZERO
var _flip_axis: Vector3 = Vector3.RIGHT
var _flip_start_basis: Basis = Basis.IDENTITY
var _crushed_ids: Dictionary = {}


func _ready() -> void:
	add_to_group(&"roadblock_cars")


func setup(p_car: Breakable, p_player: Node3D, p_cover_side_dir: Vector3) -> void:
	car = p_car
	player = p_player
	var flat := Vector3(p_cover_side_dir.x, 0.0, p_cover_side_dir.z)
	cover_side_dir = flat.normalized() if flat.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
	if is_instance_valid(car):
		car.set_meta("roadblock_controller", self)


func mark_arrived() -> void:
	arrived = true


func register_crew(cops: Array) -> void:
	crew.clear()
	for c_v: Variant in cops:
		if is_instance_valid(c_v) and c_v is Police:
			var cop: Police = c_v as Police
			crew.append(cop)


func is_cover_active() -> bool:
	return arrived and (not flipped) and (not _flip_active) and is_instance_valid(car) and (not car.is_broken()) and (not car.is_being_driven()) and (not car.is_car_bomb_active())


func get_cover_slot_pos(slot_idx: int, total_slots: int) -> Vector3:
	if not is_instance_valid(car):
		return Vector3.ZERO
	var along: Vector3 = car.global_transform.basis.z
	along.y = 0.0
	along = along.normalized() if along.length_squared() > 0.001 else Vector3.RIGHT
	var spread: float = (float(slot_idx) - float(maxi(total_slots - 1, 0)) * 0.5) * 1.35
	var pos: Vector3 = car.global_position + cover_side_dir * 1.65 + along * spread
	pos.y = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
	return pos


func is_unit_protected_from(unit_pos: Vector3, attacker_pos: Vector3) -> bool:
	# 判定警察是否在拦路警车后方掩体内，且攻击来自车身另一侧
	if not is_cover_active():
		return false
	var cpos: Vector3 = car.global_position
	var d_unit: float = Vector2(unit_pos.x - cpos.x, unit_pos.z - cpos.z).length()
	if d_unit > Tuning.TROOP_ROADBLOCK_COVER_RADIUS:
		return false
	var to_unit := Vector2(unit_pos.x - cpos.x, unit_pos.z - cpos.z)
	var to_atk := Vector2(attacker_pos.x - cpos.x, attacker_pos.z - cpos.z)
	if to_unit.length_squared() < 0.01 or to_atk.length_squared() < 0.01:
		return false
	# 攻击者与警察分别在车身两侧（点积 < 0.15）即视为有效车体掩体
	return to_unit.normalized().dot(to_atk.normalized()) < 0.15


func trigger_flip(push_dir: Vector3, dist_override: float = -1.0) -> bool:
	if flipped or _flip_active or not is_instance_valid(car) or car.is_broken():
		return false
	if car.is_being_driven() or car.is_car_bomb_active():
		return false

	flipped = true
	_flip_active = true
	_flip_elapsed = 0.0
	_flip_duration = Tuning.TROOP_ROADBLOCK_FLIP_SEC
	_crushed_ids.clear()

	var flat_dir := Vector3(push_dir.x, 0.0, push_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = cover_side_dir
	else:
		flat_dir = flat_dir.normalized()

	var flip_dist: float = dist_override if dist_override > 0.0 else randf_range(Tuning.TROOP_ROADBLOCK_FLIP_DIST_MIN, Tuning.TROOP_ROADBLOCK_FLIP_DIST_MAX)
	_flip_start = car.global_position
	var end_xz := Vector3(
		clampf(_flip_start.x + flat_dir.x * flip_dist, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
		_flip_start.y,
		clampf(_flip_start.z + flat_dir.z * flip_dist, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
	)
	var gy: float = FX.sample_ground_y(end_xz, Tuning.BLOCK_ROAD_Y)
	_flip_end = Vector3(end_xz.x, gy + car.size.y * 0.5, end_xz.z)
	_flip_axis = Vector3(-flat_dir.z, 0.0, flat_dir.x).normalized()
	_flip_start_basis = car.global_transform.basis.orthonormalized()

	car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.freeze = true
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO

	SFX.play("car_explode", -3.0, 1.35)
	FX.add_trauma(0.55)
	FX.spawn_dust(_flip_start, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(1.2, 0.4, 1.2))
	FX.spawn_popup(_flip_start + Vector3(0.0, 2.0, 0.0), "掀翻警车!!", true, Palette.COIN)
	flip_started.emit(car, flat_dir)
	return true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(car) or car.is_broken():
		queue_free()
		return
	if not _flip_active:
		return

	_flip_elapsed += delta
	var t: float = clampf(_flip_elapsed / maxf(_flip_duration, 0.1), 0.0, 1.0)
	var pos: Vector3 = _flip_start.lerp(_flip_end, t)
	pos.y += sin(t * PI) * 2.15
	car.global_position = pos
	# 沿垂直飞行方向的水平轴翻滚一整圈半（~360°）落地
	var spin_ang: float = t * TAU
	car.global_transform.basis = Basis(_flip_axis, spin_ang) * _flip_start_basis

	_check_crush_police()

	if t >= 1.0:
		_flip_active = false
		var gy: float = FX.sample_ground_y(_flip_end, Tuning.BLOCK_ROAD_Y)
		car.global_position = Vector3(_flip_end.x, gy + car.size.y * 0.5, _flip_end.z)
		car.global_transform.basis = _flip_start_basis
		car.freeze = false
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		SFX.play("land_thud", 1.5, 0.72)
		FX.add_trauma(0.45)
		FX.spawn_dust(car.global_position - Vector3(0.0, 0.4, 0.0), Vector3.UP, 18, Palette.RUBBLE_DUST, Vector3(1.5, 0.4, 1.5))


func _check_crush_police() -> void:
	if not is_inside_tree() or not is_instance_valid(car):
		return
	var cpos: Vector3 = car.global_position
	var crush_r: float = maxf(car.size.x, car.size.z) * 0.55 + 0.55
	var push_dir := Vector3(_flip_end.x - _flip_start.x, 0.0, _flip_end.z - _flip_start.z)
	push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else cover_side_dir

	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var cid: int = cop.get_instance_id()
		if _crushed_ids.has(cid):
			continue
		var d_xz: float = Vector2(cop.global_position.x - cpos.x, cop.global_position.z - cpos.z).length()
		if d_xz <= crush_r:
			_crushed_ids[cid] = true
			if cop.has_method("force_crush_down"):
				cop.call("force_crush_down", push_dir)
			else:
				cop.take_player_hit(push_dir, cpos, 3.0, 12.0, 2.5, Tuning.TROOP_ROADBLOCK_CRUSH_DAMAGE)
			police_crushed.emit(car, cop)

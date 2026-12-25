class_name PlayerVehicle
extends Node

# 玩家开车 + 跳车当炸弹控制器（简单街机手感）：
# - 靠近停放的 CAR / POLICE_CAR 约 2.2m 内显示 P5 风格"E 上车"提示条
# - 上车后隐藏玩家人物不销毁，玩家位置同步为车位置（镜头/剖面墙自动跟车），屏蔽原有招式
# - W 加速 / S 刹车倒车 / A,D 转向（车速越快转向越灵敏但有上限），松油门自然减速
# - 撞警察转圈击飞 + 喜感小字；撞石膏墙/木头直接穿；撞砖墙/金属撞停掉血；撞别车双双掉血推开
# - 车血 <= 25% 冒黑烟+着火提示"快跳车！"；车血归零仍在车内则爆炸并重伤炸飞玩家
# - 行驶中按 E 跳车滚出（短暂无敌），车继续前冲撞任何东西或减速后按初速插值爆炸

signal entered_vehicle(car: Breakable)
signal exited_vehicle(car: Breakable, bailed: bool, exit_speed: float)
signal vehicle_hit_police(car: Breakable, police: Node3D, speed: float, damage: int)
signal vehicle_hit_wall(car: Breakable, wall: Node3D, speed: float, damage: int, broke_through: bool)
signal vehicle_hit_prop(car: Breakable, prop: Breakable, speed: float, damage: int)
signal vehicle_bomb_detonated(pos: Vector3, launch_speed: float, radius: float, dmg_mult: float)
signal vehicle_wrecked(pos: Vector3, player_dmg: int)

enum VehicleType {
	CAR = 0,
	MOTO = 1,
}

var _player: CharacterBody3D = null
var active_car: Breakable = null
var vehicle_type: int = VehicleType.CAR
var speed: float = 0.0
var _prompt_car: Breakable = null
var _scan_timer: float = 0.0
var _noise_timer: float = 0.0
var _dust_timer: float = 0.0
var _hit_cooldowns: Dictionary = {} # instance_id -> remaining_sec
var _active_car_bombs: Array[Dictionary] = []

# 供 tools/autoplay.gd 使用的外部驾驶覆盖输入
var external_drive_active: bool = false
var external_throttle: float = 0.0
var external_steer: float = 0.0


func setup(p_player: CharacterBody3D) -> void:
	_player = p_player


func is_driving() -> bool:
	return is_instance_valid(active_car) and not active_car.is_broken()


func get_active_car() -> Breakable:
	return active_car if is_driving() else null


func get_vehicle_type() -> int:
	return vehicle_type


func is_riding_moto() -> bool:
	return is_driving() and vehicle_type == VehicleType.MOTO


func get_current_speed() -> float:
	return speed


func get_active_car_bomb_count() -> int:
	return _active_car_bombs.size()


func get_forward_dir() -> Vector3:
	if not is_driving():
		return Vector3(0.0, 0.0, -1.0)
	var fwd: Vector3 = active_car.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)


func find_nearest_drivable_car(max_surface_dist: float = -1.0) -> Breakable:
	if not is_instance_valid(_player) or not is_inside_tree():
		return null
	var p_pos: Vector3 = _player.global_position
	var limit: float = Tuning.DRIVE_ENTER_RANGE if max_surface_dist < 0.0 else max_surface_dist
	var best: Breakable = null
	var best_d: float = limit
	for node_v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var car: Breakable = node_v as Breakable
		if not car.is_drivable_car():
			continue
		var closest: Vector3 = car.get_closest_point_to(p_pos)
		var d_xz: float = Vector2(closest.x - p_pos.x, closest.z - p_pos.z).length()
		if d_xz <= best_d:
			best_d = d_xz
			best = car
	return best


func try_interact() -> bool:
	if not is_instance_valid(_player) or RunState.run_ended:
		return false
	if is_driving():
		if absf(speed) >= Tuning.DRIVE_BAIL_MIN_SPEED:
			_bail_as_car_bomb()
		else:
			_exit_car_normal()
		return true

	# 未开车：尝试上最近的停放车
	if _player.has_method("is_caught") and bool(_player.call("is_caught")):
		return false
	if _player.has_method("is_airborne") and bool(_player.call("is_airborne")):
		return false
	var target_car: Breakable = _prompt_car if (is_instance_valid(_prompt_car) and _prompt_car.is_drivable_car()) else find_nearest_drivable_car()
	if not is_instance_valid(target_car):
		return false
	var closest: Vector3 = target_car.get_closest_point_to(_player.global_position)
	if Vector2(closest.x - _player.global_position.x, closest.z - _player.global_position.z).length() > Tuning.DRIVE_ENTER_RANGE + 0.35:
		return false
	return enter_car(target_car)


func enter_car(car: Breakable) -> bool:
	if not is_instance_valid(car) or not car.is_drivable_car() or not is_instance_valid(_player):
		return false
	_clear_prompt()
	active_car = car
	vehicle_type = VehicleType.MOTO if car.mat_type == BreakableMaterials.Type.MOTO else VehicleType.CAR
	speed = 0.0
	_hit_cooldowns.clear()
	_noise_timer = 0.0
	_dust_timer = 0.0

	car.set_driven_state(true)
	if not car.car_hp_depleted_while_driven.is_connected(_on_car_hp_depleted_while_driven):
		car.car_hp_depleted_while_driven.connect(_on_car_hp_depleted_while_driven)

	if _player.has_method("on_enter_vehicle"):
		_player.call("on_enter_vehicle", car)
	_sync_player_to_car()

	SFX.play("moto_rev" if vehicle_type == VehicleType.MOTO else "metal_hit", -3.0, 1.0 if vehicle_type == VehicleType.MOTO else 0.72)
	var enter_txt: String = "骑上警用摩托! E跳车" if vehicle_type == VehicleType.MOTO else "上车飙车! E跳车"
	FX.spawn_popup(car.global_position + Vector3(0.0, car.size.y * 0.65 + 0.55, 0.0), enter_txt, false, Palette.COIN)
	print("[Drive] 玩家上车 | 车型=%s | 车血=%d/%d | 位置=%s" % [
		"警用摩托" if vehicle_type == VehicleType.MOTO else ("警车" if car.mat_type == BreakableMaterials.Type.POLICE_CAR else "民用车"),
		car.hp,
		car.max_hp,
		str(car.global_position.snapped(Vector3(0.1, 0.1, 0.1))),
	])
	entered_vehicle.emit(car)
	return true


func absorb_damage_for_player(raw_amount: int, source_pos: Vector3) -> bool:
	# 开车时警察近战/子弹等伤害打在车身上，扣车血
	if not is_driving() or raw_amount <= 0:
		return false
	var car_dmg: int = maxi(1, int(ceilf(float(raw_amount) / 4.5)))
	var hit_dir: Vector3 = active_car.global_position - source_pos
	hit_dir.y = 0.0
	hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.RIGHT
	var hit_pt: Vector3 = active_car.get_closest_point_to(source_pos)
	print("[Drive] 车辆受攻击 | 原始伤害=%d -> 车掉血=%d | 剩余车血=%d/%d" % [
		raw_amount,
		car_dmg,
		maxi(0, active_car.hp - car_dmg),
		active_car.max_hp,
	])
	active_car.take_hit(car_dmg, hit_dir, hit_pt, false, 0.0, true)
	SFX.play("metal_hit", -2.0)
	FX.spawn_sparks(hit_pt + Vector3(0.0, 0.35, 0.0), -hit_dir, 8, Palette.SPARK)
	FX.add_trauma(0.18)
	return true


func force_exit_on_run_end() -> void:
	_clear_prompt()
	if is_driving():
		var car: Breakable = active_car
		if car.car_hp_depleted_while_driven.is_connected(_on_car_hp_depleted_while_driven):
			car.car_hp_depleted_while_driven.disconnect(_on_car_hp_depleted_while_driven)
		car.set_driven_state(false)
		active_car = null
		speed = 0.0
		if is_instance_valid(_player) and _player.has_method("on_exit_vehicle"):
			_player.call("on_exit_vehicle", _player.global_position)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return

	# 1. 冷却衰减
	if not _hit_cooldowns.is_empty():
		var expired: Array = []
		for k: Variant in _hit_cooldowns.keys():
			var rem: float = float(_hit_cooldowns[k]) - delta
			if rem <= 0.0:
				expired.append(k)
			else:
				_hit_cooldowns[k] = rem
		for k: Variant in expired:
			_hit_cooldowns.erase(k)

	# 2. 更新所有已跳车飞驰中的“车炸弹”
	_step_car_bombs(delta)

	if RunState.run_ended:
		_clear_prompt()
		return

	# 3. 若当前正在开车：驱动车辆运动与撞击结算
	if is_instance_valid(active_car):
		if active_car.is_broken():
			active_car = null
			speed = 0.0
			return
		_step_driving(delta)
		return

	# 4. 未开车时定期扫描附近 2.2m 内的可开车辆，显示 P5 风格"E 上车"提示
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.10
		_update_enter_prompt()


func _update_enter_prompt() -> void:
	if not is_instance_valid(_player):
		_clear_prompt()
		return
	var caught: bool = _player.has_method("is_caught") and bool(_player.call("is_caught"))
	var airborne: bool = _player.has_method("is_airborne") and bool(_player.call("is_airborne"))
	if caught or airborne:
		_clear_prompt()
		return
	var nearest: Breakable = find_nearest_drivable_car(Tuning.DRIVE_ENTER_RANGE)
	if nearest != _prompt_car:
		if is_instance_valid(_prompt_car):
			_prompt_car.set_enter_prompt_visible(false)
		_prompt_car = nearest
		if is_instance_valid(_prompt_car):
			_prompt_car.set_enter_prompt_visible(true)
	elif is_instance_valid(_prompt_car):
		_prompt_car.set_enter_prompt_visible(true)


func has_prompt() -> bool:
	return is_instance_valid(_prompt_car)


func _clear_prompt() -> void:
	if is_instance_valid(_prompt_car):
		_prompt_car.set_enter_prompt_visible(false)
	_prompt_car = null


func _read_drive_inputs() -> Vector2:
	# x = steer (+1 左转 / -1 右转), y = throttle (+1 加速 / -1 刹车倒车)
	if bool(_player.get(&"input_locked")):
		return Vector2.ZERO
	if external_drive_active:
		return Vector2(clampf(external_steer, -1.0, 1.0), clampf(external_throttle, -1.0, 1.0))
	if Keys.touch and Keys.stick != Vector2.ZERO:
		return Keys.drive_dir(get_forward_dir())
	var throttle: float = 0.0
	if Keys.down("up"):
		throttle += 1.0
	if Keys.down("down"):
		throttle -= 1.0
	var steer: float = 0.0
	if Keys.down("left"):
		steer += 1.0
	if Keys.down("right"):
		steer -= 1.0
	return Vector2(steer, throttle)


func _step_driving(delta: float) -> void:
	var inp: Vector2 = _read_drive_inputs()
	var steer_in: float = inp.x
	var throttle_in: float = inp.y

	var is_moto: bool = (vehicle_type == VehicleType.MOTO)
	var max_spd: float = Tuning.TROOP_MOTO_MAX_SPEED if is_moto else Tuning.DRIVE_MAX_SPEED
	var rev_max_spd: float = Tuning.TROOP_MOTO_REVERSE_SPEED if is_moto else Tuning.DRIVE_REVERSE_MAX_SPEED
	var accel_val: float = Tuning.TROOP_MOTO_ACCEL if is_moto else Tuning.DRIVE_ACCEL
	var steer_base: float = Tuning.TROOP_MOTO_STEER_BASE if is_moto else Tuning.DRIVE_STEER_SPEED_BASE
	var steer_max: float = Tuning.TROOP_MOTO_STEER_MAX if is_moto else Tuning.DRIVE_STEER_SPEED_MAX

	# 街机加减速：顺向加速、反向强刹车、松油门自然减速
	if throttle_in > 0.05:
		if speed < 0.0:
			speed = minf(0.0, speed + Tuning.DRIVE_BRAKE_DECEL * delta)
		else:
			speed = minf(max_spd, speed + accel_val * throttle_in * delta)
	elif throttle_in < -0.05:
		if speed > 0.0:
			speed = maxf(0.0, speed - Tuning.DRIVE_BRAKE_DECEL * delta)
		else:
			speed = maxf(-rev_max_spd, speed + accel_val * 0.72 * throttle_in * delta)
	else:
		speed = move_toward(speed, 0.0, Tuning.DRIVE_COAST_DECEL * delta)

	# 转向：速度越快转向越灵敏但有上限，低速不原地打转；倒车反转转向符合直觉
	var abs_spd: float = absf(speed)
	if abs_spd >= Tuning.DRIVE_STEER_MIN_SPEED and absf(steer_in) > 0.01:
		var spd_ratio: float = clampf(abs_spd / maxf(max_spd, 1.0), 0.0, 1.0)
		var turn_rate: float = lerpf(steer_base, steer_max, spd_ratio)
		var rev_sign: float = 1.0 if speed >= 0.0 else -1.0
		active_car.rotation.y += steer_in * turn_rate * rev_sign * delta

	var fwd: Vector3 = get_forward_dir()
	var move_dir: Vector3 = fwd if speed >= 0.0 else -fwd
	var step_dist: float = speed * delta
	var cur_pos: Vector3 = active_car.global_position
	var target_xz := Vector3(cur_pos.x + fwd.x * step_dist, cur_pos.y, cur_pos.z + fwd.z * step_dist)

	# 城市边界限位
	var lim_x: float = Tuning.CITY_HALF_WIDTH - 2.6
	var lim_z: float = Tuning.CITY_HALF_DEPTH - 2.6
	var hit_perimeter: bool = false
	if absf(target_xz.x) > lim_x:
		target_xz.x = clampf(target_xz.x, -lim_x, lim_x)
		hit_perimeter = true
	if absf(target_xz.z) > lim_z:
		target_xz.z = clampf(target_xz.z, -lim_z, lim_z)
		hit_perimeter = true

	var gy: float = FX.sample_ground_y(target_xz, Tuning.BLOCK_ROAD_Y)
	var target_pos := Vector3(target_xz.x, gy + active_car.size.y * 0.5, target_xz.z)

	# 碰撞探测与撞击结算
	var blocked: bool = false
	if abs_spd > 0.15:
		blocked = _resolve_drive_collisions(active_car, target_pos, move_dir, abs_spd, false)
		if not is_driving():
			return

	if blocked or hit_perimeter:
		if hit_perimeter and abs_spd >= 4.0:
			SFX.play("metal_hit", -2.0)
			FX.add_trauma(0.22)
		if blocked:
			# 轻微后退防卡墙，同时允许玩家倒车/转向脱困
			var back_pos: Vector3 = cur_pos - move_dir * 0.06
			var back_gy: float = FX.sample_ground_y(back_pos, Tuning.BLOCK_ROAD_Y)
			active_car.global_position = Vector3(back_pos.x, back_gy + active_car.size.y * 0.5, back_pos.z)
		else:
			active_car.global_position = target_pos
		if blocked:
			speed = -signf(speed) * minf(abs_spd * 0.18, 2.2)
		else:
			speed = 0.0
	else:
		active_car.global_position = target_pos

	# 引擎动静 + 轮胎尘土
	if abs_spd >= 3.0:
		_noise_timer -= delta
		if _noise_timer <= 0.0:
			_noise_timer = 0.5
			RunState.emit_noise(Tuning.DRIVE_ENGINE_NOISE_PER_SEC * 0.5, active_car.global_position)
			Investigation.report_player_position(active_car.global_position)
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = clampf(0.14 - abs_spd * 0.005, 0.04, 0.14)
			var rear_pos: Vector3 = active_car.global_position - move_dir * (active_car.size.z * 0.48)
			rear_pos.y = gy + 0.15
			FX.spawn_dust(rear_pos, -move_dir, 4, Palette.DASH_DUST, Vector3(0.55, 0.12, 0.25))

	_sync_player_to_car()


func _sync_player_to_car() -> void:
	if not is_driving() or not is_instance_valid(_player):
		return
	var gy: float = FX.sample_ground_y(active_car.global_position, Tuning.BLOCK_ROAD_Y)
	_player.global_position = Vector3(active_car.global_position.x, gy, active_car.global_position.z)
	_player.velocity = Vector3.ZERO
	if vehicle_type == VehicleType.MOTO and _player.has_method("set_facing_from_dir"):
		_player.call("set_facing_from_dir", get_forward_dir())


func _query_car_overlaps(car: Breakable, probe_center_world: Vector3, step_len: float) -> Array[Dictionary]:
	var world: World3D = car.get_world_3d()
	if world == null:
		return []
	var gy: float = FX.sample_ground_y(probe_center_world, Tuning.BLOCK_ROAD_Y)
	var box := BoxShape3D.new()
	# 盒体底部抬高到离地 0.38m 以上，绝不误碰马路/人行道/0.1m路沿，只碰墙/车/家具/警察
	box.size = Vector3(car.size.x * 1.02, 0.96, car.size.z * 1.04 + clampf(step_len, 0.0, 0.85))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var probe_pos := Vector3(probe_center_world.x, gy + 0.88, probe_center_world.z)
	q.transform = Transform3D(car.global_transform.basis.orthonormalized(), probe_pos)
	q.collision_mask = 1 | 4 | 32
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = [car.get_rid()]
	if is_instance_valid(_player):
		q.exclude.append(_player.get_rid())
	return world.direct_space_state.intersect_shape(q, 24)


func _is_ahead_of_car(car: Breakable, target_pos: Vector3, move_dir: Vector3) -> bool:
	var to_t := Vector3(target_pos.x - car.global_position.x, 0.0, target_pos.z - car.global_position.z)
	if to_t.length_squared() < 0.01:
		return true
	return to_t.normalized().dot(move_dir) > -0.18


func _resolve_drive_collisions(car: Breakable, target_pos: Vector3, move_dir: Vector3, cur_speed: float, is_car_bomb: bool) -> bool:
	var hits: Array[Dictionary] = _query_car_overlaps(car, target_pos, cur_speed * 0.025)
	if hits.is_empty():
		return false

	var spd_t: float = clampf((cur_speed - Tuning.DRIVE_PROP_MIN_SPEED) / maxf(Tuning.DRIVE_MAX_SPEED - Tuning.DRIVE_PROP_MIN_SPEED, 1.0), 0.0, 1.0)
	var hard_blocked: bool = false
	var any_hit_for_bomb: bool = false
	var broken_window_this_step: bool = false
	var seen_ids: Dictionary = {}

	# 先收集并分类：优先处理警察和可破坏物（包括窗户），再处理墙板与静态建筑体
	var police_hits: Array[Node3D] = []
	var breakable_hits: Array[Breakable] = []
	var wall_hits: Array[Node3D] = []
	var static_hits: Array[StaticBody3D] = []

	for h: Dictionary in hits:
		var col: Object = h.get("collider")
		if col == null or not is_instance_valid(col) or col == car:
			continue
		var cid: int = col.get_instance_id()
		if seen_ids.has(cid):
			continue
		seen_ids[cid] = true

		if col is Node:
			var n: Node = col as Node
			if n.name == "WorldGroundPhysics":
				continue
			if n.is_in_group(&"police") and n is Node3D:
				police_hits.append(n as Node3D)
			elif n.is_in_group(&"water_trucks") and n is Node3D:
				if cur_speed >= Tuning.DRIVE_POLICE_MIN_SPEED and not _hit_cooldowns.has(cid):
					_hit_cooldowns[cid] = 0.45
					if n.has_method("take_player_damage"):
						n.call("take_player_damage", maxi(4, int(roundf(cur_speed * 0.5))), n.global_position + Vector3(0.0, 1.2, 0.0), "car_ram")
			elif n is Breakable:
				breakable_hits.append(n as Breakable)
			elif n.is_in_group(&"wall_panels") and n is Node3D:
				wall_hits.append(n as Node3D)
			elif n is StaticBody3D:
				static_hits.append(n as StaticBody3D)

	# 1. 撞警察
	for cop: Node3D in police_hits:
		if not is_instance_valid(cop):
			continue
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		if is_car_bomb:
			any_hit_for_bomb = true
			continue
		var cop_id: int = cop.get_instance_id()
		if _hit_cooldowns.has(cop_id):
			continue
		if cur_speed < Tuning.DRIVE_POLICE_MIN_SPEED:
			continue
		_hit_cooldowns[cop_id] = 0.38
		var p_t: float = clampf((cur_speed - Tuning.DRIVE_POLICE_MIN_SPEED) / maxf(Tuning.DRIVE_MAX_SPEED - Tuning.DRIVE_POLICE_MIN_SPEED, 1.0), 0.0, 1.0)
		var dmg_raw: float = lerpf(float(Tuning.DRIVE_POLICE_DMG_MIN), float(Tuning.DRIVE_POLICE_DMG_MAX), p_t)
		if car.mat_type == BreakableMaterials.Type.MOTO:
			dmg_raw *= Tuning.TROOP_MOTO_RAM_DMG_RATIO
		var dmg: int = maxi(1, int(roundf(dmg_raw)))
		var hit_dir: Vector3 = move_dir
		var to_cop := Vector3(cop.global_position.x - car.global_position.x, 0.0, cop.global_position.z - car.global_position.z)
		if to_cop.length_squared() > 0.04:
			hit_dir = (move_dir * 0.72 + to_cop.normalized() * 0.28).normalized()
		RunState.set_last_weapon_name("飙车冲撞")
		if cop.has_method("take_vehicle_hit"):
			cop.call("take_vehicle_hit", hit_dir, cur_speed, dmg, car.global_position)
		elif cop.has_method("take_player_hit"):
			cop.call("take_player_hit", hit_dir, car.global_position, 5.5, 18.0, Tuning.DRIVE_POLICE_STUN, dmg)
		speed *= 0.93
		FX.add_trauma(0.28)
		FX.trigger_hitstop(0.035)
		print("[Drive] 撞飞警察 | 车速=%.1f m/s | 伤害=%d | 车血=%d/%d" % [cur_speed, dmg, car.hp, car.max_hp])
		vehicle_hit_police.emit(car, cop, cur_speed, dmg)

	# 2. 撞可破坏物 / 家具 / 别的车
	for prop: Breakable in breakable_hits:
		if not is_instance_valid(prop) or prop.is_broken():
			continue
		if prop.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		if is_car_bomb:
			any_hit_for_bomb = true
			continue
		var prop_id: int = prop.get_instance_id()
		var is_other_car: bool = prop.mat_type == BreakableMaterials.Type.CAR or prop.mat_type == BreakableMaterials.Type.POLICE_CAR or prop.mat_type == BreakableMaterials.Type.NEWS_VAN or prop.mat_type == BreakableMaterials.Type.MOTO
		var is_heavy_metal: bool = prop.mat_type == BreakableMaterials.Type.SAFE

		if not _is_ahead_of_car(car, prop.global_position, move_dir):
			continue

		if is_other_car:
			hard_blocked = true
			if not _hit_cooldowns.has(prop_id) and cur_speed >= Tuning.DRIVE_PROP_MIN_SPEED:
				_hit_cooldowns[prop_id] = 0.36
				var other_dmg: int = maxi(1, int(roundf(lerpf(float(Tuning.DRIVE_CAR_COLLIDE_OTHER_DMG_MIN), float(Tuning.DRIVE_CAR_COLLIDE_OTHER_DMG_MAX), spd_t))))
				var self_dmg: int = maxi(1, int(roundf(lerpf(float(Tuning.DRIVE_CAR_COLLIDE_SELF_DMG_MIN), float(Tuning.DRIVE_CAR_COLLIDE_SELF_DMG_MAX), spd_t))))
				var mid_p: Vector3 = (car.global_position + prop.global_position) * 0.5
				var push_dir: Vector3 = (prop.global_position - car.global_position)
				push_dir.y = 0.0
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else move_dir
				if not prop.freeze:
					prop.sleeping = false
					prop.apply_central_impulse(push_dir * (prop.mass * lerpf(0.35, 0.85, spd_t) * Tuning.DRIVE_CAR_PUSH_SPEED * 0.25))
				if prop.has_meta("roadblock_controller"):
					var rb_c: Variant = prop.get_meta("roadblock_controller")
					if is_instance_valid(rb_c) and rb_c.has_method("trigger_flip"):
						rb_c.call("trigger_flip", push_dir)
				prop.take_hit(other_dmg, push_dir, mid_p, true, 1.8, false)
				print("[Drive] 撞到其他车辆 | 车速=%.1f m/s | 对方伤害=%d | 己车掉血=%d | 车血=%d/%d" % [
					cur_speed,
					other_dmg,
					self_dmg,
					maxi(0, car.hp - self_dmg),
					car.max_hp,
				])
				vehicle_hit_prop.emit(car, prop, cur_speed, other_dmg)
				SFX.play("metal_hit", 1.2)
				FX.spawn_sparks(mid_p + Vector3(0.0, 0.55, 0.0), -move_dir, 18, Palette.SPARK)
				FX.add_trauma(0.42)
				car.take_hit(self_dmg, -move_dir, mid_p, true, 0.0, true)
				if not is_driving():
					return true
			continue

		if _hit_cooldowns.has(prop_id):
			if is_heavy_metal:
				hard_blocked = true
			continue
		if cur_speed < Tuning.DRIVE_PROP_MIN_SPEED:
			hard_blocked = true
			continue

		_hit_cooldowns[prop_id] = 0.28
		var prop_dmg: int = maxi(2, int(roundf(lerpf(float(Tuning.DRIVE_PROP_DMG_MIN), float(Tuning.DRIVE_PROP_DMG_MAX), spd_t))))
		var hit_pt: Vector3 = prop.get_closest_point_to(car.global_position)
		if prop.mat_type == BreakableMaterials.Type.WINDOW:
			broken_window_this_step = true
		prop.take_hit(prop_dmg, move_dir, hit_pt, false, lerpf(1.6, 3.6, spd_t), false)
		print("[Drive] 撞击物件(%s) | 车速=%.1f m/s | 伤害=%d | 车血=%d/%d" % [prop.name, cur_speed, prop_dmg, car.hp, car.max_hp])
		vehicle_hit_prop.emit(car, prop, cur_speed, prop_dmg)

		if is_heavy_metal and is_instance_valid(prop) and not prop.is_broken():
			hard_blocked = true
			var safe_self_dmg: int = maxi(1, int(roundf(lerpf(1.0, 3.0, spd_t))))
			car.take_hit(safe_self_dmg, -move_dir, hit_pt, true, 0.0, true)
			if not is_driving():
				return true
		else:
			speed *= lerpf(0.88, 0.94, spd_t)

	# 3. 撞可破坏墙板（石膏墙直接穿；砖墙/金属/混凝土墙把车撞停并让车掉血）
	for wp: Node3D in wall_hits:
		if not is_instance_valid(wp):
			continue
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if is_car_bomb:
			any_hit_for_bomb = true
			continue
		var wp_center: Vector3 = wp.call("get_world_center") as Vector3 if wp.has_method("get_world_center") else wp.global_position
		if not _is_ahead_of_car(car, wp_center, move_dir):
			continue

		var wp_mat: int = int(wp.get(&"mat_type"))
		var wp_id: int = wp.get_instance_id()
		var hit_pt_w: Vector3 = wp.call("get_closest_point_to", car.global_position) as Vector3 if wp.has_method("get_closest_point_to") else wp_center

		if wp_mat == BreakableMaterials.Type.WALL_PLASTER:
			if cur_speed < Tuning.DRIVE_PROP_MIN_SPEED:
				hard_blocked = true
				continue
			if not _hit_cooldowns.has(wp_id):
				_hit_cooldowns[wp_id] = 0.25
				var w_max_hp: int = int(wp.get(&"max_hp"))
				var w_dmg: int = maxi(w_max_hp, int(roundf(lerpf(float(Tuning.DRIVE_PROP_DMG_MIN), float(Tuning.DRIVE_PROP_DMG_MAX), spd_t))))
				var broke: bool = bool(wp.call("take_hit", w_dmg, move_dir, hit_pt_w, true, false, true))
				speed *= Tuning.DRIVE_SOFT_PASS_SPEED_KEEP
				FX.add_trauma(0.28)
				print("[Drive] 撞穿石膏墙 | 车速=%.1f m/s | 伤害=%d | 击破=%s | 车血=%d/%d" % [cur_speed, w_dmg, str(broke), car.hp, car.max_hp])
				vehicle_hit_wall.emit(car, wp, cur_speed, w_dmg, broke)
		else:
			# 砖墙 / 金属卷帘门 / 混凝土墙 / 柱子：撞停并让车掉血
			hard_blocked = true
			if not _hit_cooldowns.has(wp_id) and cur_speed >= Tuning.DRIVE_PROP_MIN_SPEED:
				_hit_cooldowns[wp_id] = 0.35
				var w_dmg_hard: int = maxi(2, int(roundf(lerpf(float(Tuning.DRIVE_PROP_DMG_MIN), float(Tuning.DRIVE_PROP_DMG_MAX) * 0.85, spd_t))))
				var broke_hard: bool = bool(wp.call("take_hit", w_dmg_hard, move_dir, hit_pt_w, true, false, true))
				var self_dmg_w: int = maxi(1, int(roundf(lerpf(float(Tuning.DRIVE_HARD_WALL_SELF_DMG_MIN), float(Tuning.DRIVE_HARD_WALL_SELF_DMG_MAX), spd_t))))
				print("[Drive] 撞击硬墙(mat=%d) | 车速=%.1f m/s | 墙伤=%d(破=%s) | 车掉血=%d | 剩余车血=%d/%d" % [
					wp_mat,
					cur_speed,
					w_dmg_hard,
					str(broke_hard),
					self_dmg_w,
					maxi(0, car.hp - self_dmg_w),
					car.max_hp,
				])
				vehicle_hit_wall.emit(car, wp, cur_speed, w_dmg_hard, broke_hard)
				SFX.play("metal_hit", 1.5)
				SFX.play("dash_bonk", 0.5)
				FX.spawn_sparks(hit_pt_w + Vector3(0.0, 0.5, 0.0), -move_dir, 16, Palette.SPARK)
				FX.add_trauma(0.45)
				car.take_hit(self_dmg_w, -move_dir, hit_pt_w, true, 0.0, true)
				if not is_driving():
					return true

	# 4. 不可破坏的静态建筑 / 绿篱 / 边界柱 / 未碎窗户阻挡
	for sb: StaticBody3D in static_hits:
		if not is_instance_valid(sb):
			continue
		if broken_window_this_step and sb.name.begins_with("WindowNavBlocker"):
			continue
		if is_car_bomb:
			any_hit_for_bomb = true
			continue
		hard_blocked = true
		var sb_id: int = sb.get_instance_id()
		if not _hit_cooldowns.has(sb_id) and cur_speed >= 4.0:
			_hit_cooldowns[sb_id] = 0.40
			var sb_self_dmg: int = maxi(1, int(roundf(lerpf(float(Tuning.DRIVE_HARD_WALL_SELF_DMG_MIN), float(Tuning.DRIVE_HARD_WALL_SELF_DMG_MAX) * 0.75, spd_t))))
			var hit_pt_s: Vector3 = car.global_position + move_dir * (car.size.z * 0.48)
			print("[Drive] 撞击建筑/硬障碍(%s) | 车速=%.1f m/s | 车掉血=%d | 剩余车血=%d/%d" % [
				sb.name,
				cur_speed,
				sb_self_dmg,
				maxi(0, car.hp - sb_self_dmg),
				car.max_hp,
			])
			SFX.play("metal_hit", 1.0)
			FX.spawn_sparks(hit_pt_s, -move_dir, 14, Palette.SPARK)
			FX.add_trauma(0.36)
			car.take_hit(sb_self_dmg, -move_dir, hit_pt_s, true, 0.0, true)
			if not is_driving():
				return true

	return any_hit_for_bomb if is_car_bomb else hard_blocked


func _find_safe_exit_pos(car: Breakable) -> Dictionary:
	var right_dir: Vector3 = car.global_transform.basis.x
	right_dir.y = 0.0
	right_dir = right_dir.normalized() if right_dir.length_squared() > 0.001 else Vector3.RIGHT
	var fwd: Vector3 = get_forward_dir()
	var side_dist: float = car.size.x * 0.5 + 0.95
	var candidates: Array[Vector3] = [-right_dir, right_dir, -fwd, fwd]
	var world: World3D = car.get_world_3d()
	for dir: Vector3 in candidates:
		var cand: Vector3 = car.global_position + dir * side_dist
		cand.x = clampf(cand.x, -Tuning.CITY_HALF_WIDTH + 1.5, Tuning.CITY_HALF_WIDTH - 1.5)
		cand.z = clampf(cand.z, -Tuning.CITY_HALF_DEPTH + 1.5, Tuning.CITY_HALF_DEPTH - 1.5)
		var gy: float = FX.sample_ground_y(cand, Tuning.BLOCK_ROAD_Y)
		var start_ray := Vector3(car.global_position.x, gy + 0.9, car.global_position.z)
		var end_ray := Vector3(cand.x, gy + 0.9, cand.z)
		if world != null:
			var q := PhysicsRayQueryParameters3D.create(start_ray, end_ray, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = world.direct_space_state.intersect_ray(q)
			if hit.is_empty():
				return {"pos": Vector3(cand.x, gy, cand.z), "dir": dir}
		else:
			return {"pos": Vector3(cand.x, gy, cand.z), "dir": dir}
	var fallback_gy: float = FX.sample_ground_y(car.global_position, Tuning.BLOCK_ROAD_Y)
	return {"pos": Vector3(car.global_position.x - right_dir.x * side_dist, fallback_gy, car.global_position.z - right_dir.z * side_dist), "dir": -right_dir}


func _exit_car_normal() -> void:
	if not is_driving():
		return
	var car: Breakable = active_car
	var exit_speed: float = absf(speed)
	var exit_info: Dictionary = _find_safe_exit_pos(car)
	var exit_pos: Vector3 = exit_info["pos"] as Vector3

	if car.car_hp_depleted_while_driven.is_connected(_on_car_hp_depleted_while_driven):
		car.car_hp_depleted_while_driven.disconnect(_on_car_hp_depleted_while_driven)
	car.set_driven_state(false)
	active_car = null
	speed = 0.0

	if is_instance_valid(_player) and _player.has_method("on_exit_vehicle"):
		_player.call("on_exit_vehicle", exit_pos)

	SFX.play("metal_hit", -5.0, 0.85)
	FX.spawn_popup(exit_pos + Vector3(0.0, 1.85, 0.0), "下车", false, Palette.UI_TEXT)
	print("[Drive] 停车正常下车 | 车速=%.1f m/s | 车血=%d/%d" % [exit_speed, car.hp, car.max_hp])
	exited_vehicle.emit(car, false, exit_speed)


func _bail_as_car_bomb() -> void:
	if not is_driving():
		return
	var car: Breakable = active_car
	var launch_speed: float = absf(speed)
	var fwd: Vector3 = get_forward_dir()
	var vel_dir: Vector3 = fwd if speed >= 0.0 else -fwd
	var exit_info: Dictionary = _find_safe_exit_pos(car)
	var exit_pos: Vector3 = exit_info["pos"] as Vector3
	var roll_dir: Vector3 = exit_info["dir"] as Vector3

	if car.car_hp_depleted_while_driven.is_connected(_on_car_hp_depleted_while_driven):
		car.car_hp_depleted_while_driven.disconnect(_on_car_hp_depleted_while_driven)
	car.set_car_bomb_state(true)
	if not car.car_hp_depleted_while_bomb.is_connected(_on_car_bomb_hp_depleted):
		car.car_hp_depleted_while_bomb.connect(_on_car_bomb_hp_depleted)

	active_car = null
	speed = 0.0

	# 玩家恢复并向侧面翻滚出去 + 短暂无敌
	if is_instance_valid(_player):
		if _player.has_method("on_exit_vehicle"):
			_player.call("on_exit_vehicle", exit_pos)
		if _player.has_method("start_bail_roll"):
			_player.call("start_bail_roll", roll_dir, Tuning.DRIVE_BAIL_INVULN_DURATION)

	_active_car_bombs.append({
		"car": car,
		"vel_dir": vel_dir,
		"speed": launch_speed,
		"launch_speed": launch_speed,
		"age": 0.0,
		"fx_timer": 0.0,
	})

	SFX.play("dash_whoosh", 1.5, 0.92)
	FX.spawn_popup(car.global_position + Vector3(0.0, car.size.y * 0.65 + 0.6, 0.0), "跳车炸弹!!", true, Palette.EXPLOSION_FIRE)
	print("[Drive] 跳车当炸弹! | 跳车速度=%.1f m/s | 车血=%d/%d | 方向=%s" % [
		launch_speed,
		car.hp,
		car.max_hp,
		str(vel_dir.snapped(Vector3(0.01, 0.01, 0.01))),
	])
	exited_vehicle.emit(car, true, launch_speed)


func _step_car_bombs(delta: float) -> void:
	if _active_car_bombs.is_empty():
		return
	var remain: Array[Dictionary] = []
	var lim_x: float = Tuning.CITY_HALF_WIDTH - 2.4
	var lim_z: float = Tuning.CITY_HALF_DEPTH - 2.4

	for rec: Dictionary in _active_car_bombs:
		var car: Breakable = rec["car"] as Breakable
		if not is_instance_valid(car) or car.is_broken():
			continue
		var vel_dir: Vector3 = rec["vel_dir"] as Vector3
		var cur_spd: float = float(rec["speed"])
		var launch_spd: float = float(rec["launch_speed"])
		var age: float = float(rec["age"]) + delta
		var fx_t: float = float(rec["fx_timer"]) - delta

		cur_spd = maxf(0.0, cur_spd - Tuning.DRIVE_BOMB_DECEL * delta)
		var step: float = cur_spd * delta
		var next_xz := Vector3(car.global_position.x + vel_dir.x * step, car.global_position.y, car.global_position.z + vel_dir.z * step)
		var hit_edge: bool = absf(next_xz.x) >= lim_x or absf(next_xz.z) >= lim_z
		next_xz.x = clampf(next_xz.x, -lim_x, lim_x)
		next_xz.z = clampf(next_xz.z, -lim_z, lim_z)
		var gy: float = FX.sample_ground_y(next_xz, Tuning.BLOCK_ROAD_Y)
		var next_pos := Vector3(next_xz.x, gy + car.size.y * 0.5, next_xz.z)

		var hit_something: bool = false
		if age >= 0.04:
			hit_something = _resolve_drive_collisions(car, next_pos, vel_dir, cur_spd, true)

		car.global_position = next_pos

		if fx_t <= 0.0:
			fx_t = 0.08
			var spark_p: Vector3 = car.global_position - vel_dir * (car.size.z * 0.4) + Vector3(0.0, 0.25, 0.0)
			FX.spawn_fire_puff(spark_p, 0.72)
			FX.spawn_smoke(spark_p + Vector3(0.0, 0.25, 0.0), 3)

		if hit_something or hit_edge or cur_spd <= Tuning.DRIVE_BOMB_STOP_SPEED or age >= 4.5:
			_detonate_car_bomb_record(car, vel_dir, launch_spd, "撞击目标" if hit_something else ("边缘阻挡" if hit_edge else "减速停止"))
			continue

		rec["speed"] = cur_spd
		rec["age"] = age
		rec["fx_timer"] = fx_t
		remain.append(rec)
	_active_car_bombs = remain


func _on_car_bomb_hp_depleted(car: Breakable) -> void:
	for i: int in range(_active_car_bombs.size()):
		var rec: Dictionary = _active_car_bombs[i]
		if rec["car"] == car:
			var vel_dir: Vector3 = rec["vel_dir"] as Vector3
			var launch_spd: float = float(rec["launch_speed"])
			_active_car_bombs.remove_at(i)
			_detonate_car_bomb_record(car, vel_dir, launch_spd, "车血耗尽")
			return


func _detonate_car_bomb_record(car: Breakable, vel_dir: Vector3, launch_speed: float, reason: String) -> void:
	if not is_instance_valid(car) or car.is_broken():
		return
	var blast_pos: Vector3 = car.global_position
	var spd_t: float = clampf(
		(launch_speed - Tuning.DRIVE_BAIL_MIN_SPEED) / maxf(Tuning.DRIVE_MAX_SPEED - Tuning.DRIVE_BAIL_MIN_SPEED, 1.0),
		0.0,
		1.0
	)
	var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
	var is_moto_bomb: bool = car.mat_type == BreakableMaterials.Type.MOTO
	var blast_radius: float = lerpf(Tuning.DRIVE_BOMB_RADIUS_MIN, Tuning.DRIVE_BOMB_RADIUS_MAX, spd_t) * rad_mult * (Tuning.TROOP_MOTO_BAIL_RADIUS_RATIO if is_moto_bomb else 1.0)
	var dmg_mult: float = lerpf(Tuning.DRIVE_BOMB_DMG_MULT_MIN, Tuning.DRIVE_BOMB_DMG_MULT_MAX, spd_t) * (Tuning.TROOP_MOTO_BAIL_DMG_RATIO if is_moto_bomb else 1.0)

	RunState.set_last_weapon_name("跳车炸弹")
	print("[Drive] 跳车炸弹爆炸(%s) | 跳车速度=%.1f m/s | 爆炸半径=%.2fm | 伤害倍率=%.2fx | 位置=%s" % [
		reason,
		launch_speed,
		blast_radius,
		dmg_mult,
		str(blast_pos.snapped(Vector3(0.1, 0.1, 0.1))),
	])
	FX.spawn_popup(blast_pos + Vector3(0.0, 2.2, 0.0), "车爆! R=%.1fm" % blast_radius, true, Palette.EXPLOSION_FIRE)
	FX.add_trauma(lerpf(0.65, 1.0, spd_t))
	car.detonate_custom_car_blast(vel_dir, blast_radius, dmg_mult, true)
	vehicle_bomb_detonated.emit(blast_pos, launch_speed, blast_radius, dmg_mult)


func _on_car_hp_depleted_while_driven(car: Breakable) -> void:
	if car != active_car or not is_instance_valid(car):
		return
	var blast_pos: Vector3 = car.global_position
	var fwd: Vector3 = get_forward_dir()
	var exit_info: Dictionary = _find_safe_exit_pos(car)
	var eject_pos: Vector3 = exit_info["pos"] as Vector3
	var eject_dir: Vector3 = exit_info["dir"] as Vector3

	if car.car_hp_depleted_while_driven.is_connected(_on_car_hp_depleted_while_driven):
		car.car_hp_depleted_while_driven.disconnect(_on_car_hp_depleted_while_driven)
	active_car = null
	speed = 0.0

	var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
	var blast_r: float = Tuning.CAR_EXPLODE_RADIUS * rad_mult

	print("[Drive] 车血归零在车内爆炸! | 爆炸半径=%.2fm | 玩家重伤=%d | 位置=%s" % [
		blast_r,
		Tuning.DRIVE_WRECK_PLAYER_DAMAGE,
		str(blast_pos.snapped(Vector3(0.1, 0.1, 0.1))),
	])

	if is_instance_valid(_player):
		if _player.has_method("on_exit_vehicle"):
			_player.call("on_exit_vehicle", eject_pos)
		if _player.has_method("apply_vehicle_explosion_eject"):
			_player.call("apply_vehicle_explosion_eject", blast_pos, eject_dir, Tuning.DRIVE_WRECK_PLAYER_DAMAGE)

	car.detonate_custom_car_blast(fwd, blast_r, 1.0, false)
	vehicle_wrecked.emit(blast_pos, Tuning.DRIVE_WRECK_PLAYER_DAMAGE)

class_name MedicStretcher
extends Node3D

# 医疗兵二人组 + 独立担架受击盒控制器（Lv.8 起，同时最多 1 组）：
# - 两人抬担架跑向最近一个倒地（DOWNED）的警察
# - 抬上担架往远离玩家方向撤退 3 秒，之后伤员满血归队
# - 打中担架（独立受击盒），伤员摔下来；两名医疗兵都被打倒，担架掉在地上
# - 医疗兵不攻击玩家，被追上喊“医者仁心！”

signal patient_loaded(squad: MedicStretcher, patient: Police)
signal patient_revived(squad: MedicStretcher, patient: Police)
signal stretcher_hit(squad: MedicStretcher, dropped_patient: Police)
signal stretcher_dropped_ground(squad: MedicStretcher)

enum SquadState {
	SEARCHING = 0,
	APPROACHING = 1,
	RETREATING = 2,
	STAGGERED = 3,
	DROPPED = 4,
}

var squad_state: int = SquadState.SEARCHING
var medic_a: Police = null
var medic_b: Police = null
var player: Node3D = null
var patient: Police = null

var retreat_timer: float = 0.0
var _stagger_timer: float = 0.0
var _shout_cd: float = 0.0
var _drop_fade_timer: float = 0.0
var _wander_angle: float = 0.0

var _stretcher_root: Node3D = null
var _stretcher_hitbox: StaticBody3D = null
var _stretcher_col: CollisionShape3D = null
var _built: bool = false


func _ready() -> void:
	add_to_group(&"medic_squads")
	if not _built:
		_build_stretcher()


func setup(p_medic_a: Police, p_medic_b: Police, p_player: Node3D) -> void:
	medic_a = p_medic_a
	medic_b = p_medic_b
	player = p_player
	_wander_angle = randf() * TAU
	if is_instance_valid(medic_a):
		medic_a.set_meta("medic_squad", self)
		medic_a.set_meta("medic_role", "front")
	if is_instance_valid(medic_b):
		medic_b.set_meta("medic_squad", self)
		medic_b.set_meta("medic_role", "back")
	if not _built:
		_build_stretcher()
	_sync_stretcher_transform()


func _build_stretcher() -> void:
	_built = true
	_stretcher_root = TroopModels.build_stretcher_mesh(self)

	# 独立担架受击盒（挂载到 stretcher_hitboxes 组，玩家近战/远程/爆炸都能击中）
	_stretcher_hitbox = StaticBody3D.new()
	_stretcher_hitbox.name = "StretcherHitbox"
	_stretcher_hitbox.collision_layer = 0
	_stretcher_hitbox.collision_mask = 0
	_stretcher_hitbox.add_to_group(&"stretcher_hitboxes")
	_stretcher_hitbox.set_meta("medic_squad", self)
	_stretcher_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 0.55, 2.05)
	_stretcher_col.shape = box
	_stretcher_hitbox.add_child(_stretcher_col)
	add_child(_stretcher_hitbox)


func is_active_squad() -> bool:
	if squad_state == SquadState.DROPPED:
		return false
	return _is_medic_alive(medic_a) or _is_medic_alive(medic_b)


func _is_medic_alive(m: Variant) -> bool:
	# 医疗兵可能先于担架释放，强类型参数会在进入函数前拒绝失效引用。
	return is_instance_valid(m) and m is Police and not m.is_dead() and not m.is_downed()


func get_stretcher_world_pos() -> Vector3:
	return global_position


func take_stretcher_hit(hit_dir: Vector3, _damage: int = 1) -> bool:
	if squad_state == SquadState.DROPPED:
		return false
	var dropped: Police = null
	if is_instance_valid(patient):
		dropped = patient
		_drop_patient_to_ground(hit_dir)
	SFX.play("wood_hit", 0.6)
	FX.spawn_sparks(global_position + Vector3(0.0, 0.35, 0.0), hit_dir, 14, Palette.COIN)
	if dropped != null:
		FX.spawn_popup(global_position + Vector3(0.0, 1.5, 0.0), "担架被打翻!", true, Palette.COIN)
	else:
		FX.spawn_popup(global_position + Vector3(0.0, 1.4, 0.0), "打中担架!", false, Palette.COIN)
	squad_state = SquadState.STAGGERED
	_stagger_timer = 0.85
	stretcher_hit.emit(self, dropped)
	return true


func _drop_patient_to_ground(push_dir: Vector3 = Vector3.RIGHT) -> void:
	if not is_instance_valid(patient):
		patient = null
		return
	var pat: Police = patient
	patient = null
	pat.set_carried_by_medic(false)
	var flat := Vector3(push_dir.x, 0.0, push_dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.RIGHT
	var land: Vector3 = global_position + flat * 0.75
	land.y = FX.sample_ground_y(land, Tuning.BLOCK_ROAD_Y)
	pat.global_position = land


func _drop_stretcher_to_ground() -> void:
	if squad_state == SquadState.DROPPED:
		return
	squad_state = SquadState.DROPPED
	_drop_fade_timer = 4.5
	if is_instance_valid(patient):
		_drop_patient_to_ground(Vector3.RIGHT)
	if is_instance_valid(_stretcher_hitbox):
		_stretcher_hitbox.remove_from_group(&"stretcher_hitboxes")
	var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(global_position.x, gy + 0.08, global_position.z)
	if is_instance_valid(_stretcher_root):
		_stretcher_root.rotation = Vector3(0.0, _stretcher_root.rotation.y, deg_to_rad(14.0))
	FX.spawn_dust(global_position, Vector3.UP, 8, Palette.RUBBLE_DUST, Vector3(0.8, 0.2, 0.8))
	stretcher_dropped_ground.emit(self)


func _find_nearest_downed_police() -> Police:
	if not is_inside_tree():
		return null
	var origin: Vector3 = medic_a.global_position if _is_medic_alive(medic_a) else global_position
	var best: Police = null
	var best_d2: float = 42.0 * 42.0
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop == medic_a or cop == medic_b:
			continue
		if not cop.is_downed() or cop.is_carried_by_medic():
			continue
		var d2: float = cop.global_position.distance_squared_to(origin)
		if d2 < best_d2:
			best_d2 = d2
			best = cop
	return best


func _physics_process(delta: float) -> void:
	if RunState.run_ended:
		return

	if squad_state == SquadState.DROPPED:
		_drop_fade_timer -= delta
		if _drop_fade_timer <= 0.0:
			queue_free()
		return

	var a_alive: bool = _is_medic_alive(medic_a)
	var b_alive: bool = _is_medic_alive(medic_b)
	if not a_alive or not b_alive:
		# 两名医疗兵都倒下，或只剩一人抬不动担架：担架落地
		_drop_stretcher_to_ground()
		return

	if _shout_cd > 0.0:
		_shout_cd = maxf(0.0, _shout_cd - delta)

	# 被玩家追上喊“医者仁心！”
	if is_instance_valid(player) and _shout_cd <= 0.0:
		var d_a: float = Vector2(player.global_position.x - medic_a.global_position.x, player.global_position.z - medic_a.global_position.z).length()
		var d_b: float = Vector2(player.global_position.x - medic_b.global_position.x, player.global_position.z - medic_b.global_position.z).length()
		if minf(d_a, d_b) <= Tuning.TROOP_MEDIC_SHOUT_DIST:
			_shout_cd = 2.6
			var speaker: Police = medic_a if d_a <= d_b else medic_b
			FX.spawn_popup(speaker.global_position + Vector3(0.0, speaker._height + 0.45, 0.0), "医者仁心！", true, Color(0.95, 0.98, 1.0))

	if squad_state == SquadState.STAGGERED:
		_stagger_timer -= delta
		if _stagger_timer <= 0.0:
			squad_state = SquadState.SEARCHING
		_sync_stretcher_transform()
		return

	match squad_state:
		SquadState.SEARCHING:
			var target_down: Police = _find_nearest_downed_police()
			if target_down != null:
				patient = target_down
				squad_state = SquadState.APPROACHING
			else:
				_move_squad_wander(delta)

		SquadState.APPROACHING:
			if not is_instance_valid(patient) or not patient.is_downed() or patient.is_carried_by_medic():
				patient = null
				squad_state = SquadState.SEARCHING
			else:
				var dest: Vector3 = patient.global_position
				_move_squad_towards(dest, delta, Tuning.TROOP_MEDIC_SPEED)
				var mid: Vector3 = (medic_a.global_position + medic_b.global_position) * 0.5
				var d_xz: float = Vector2(dest.x - mid.x, dest.z - mid.z).length()
				if d_xz <= 1.75:
					# 抬上担架，开始往远离玩家的方向撤退 3 秒
					patient.set_carried_by_medic(true)
					retreat_timer = Tuning.TROOP_MEDIC_RETREAT_SEC
					squad_state = SquadState.RETREATING
					FX.spawn_popup(mid + Vector3(0.0, 2.9, 0.0), "抬上担架! 撤退!", true, Color(0.45, 1.0, 0.65))
					patient_loaded.emit(self, patient)

		SquadState.RETREATING:
			if not is_instance_valid(patient) or not patient.is_downed():
				patient = null
				squad_state = SquadState.SEARCHING
			else:
				var mid_r: Vector3 = (medic_a.global_position + medic_b.global_position) * 0.5
				var away := Vector3(1.0, 0.0, 0.0)
				if is_instance_valid(player):
					away = Vector3(mid_r.x - player.global_position.x, 0.0, mid_r.z - player.global_position.z)
					away = away.normalized() if away.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
				var retreat_dest := Vector3(
					clampf(mid_r.x + away.x * 8.0, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
					mid_r.y,
					clampf(mid_r.z + away.z * 8.0, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
				)
				_move_squad_towards(retreat_dest, delta, Tuning.TROOP_MEDIC_SPEED * 1.05)
				retreat_timer -= delta
				if retreat_timer <= 0.0:
					var revived_cop: Police = patient
					patient = null
					var drop_pos: Vector3 = global_position
					drop_pos.y = FX.sample_ground_y(drop_pos, Tuning.BLOCK_ROAD_Y)
					revived_cop.revive_full_hp(drop_pos)
					FX.spawn_sparks(drop_pos + Vector3(0.0, 1.0, 0.0), Vector3.UP, 18, Color(0.35, 1.0, 0.55))
					FX.spawn_popup(drop_pos + Vector3(0.0, 2.2, 0.0), "满血归队!!", true, Color(0.35, 1.0, 0.55))
					SFX.play("defuse_ok", -1.0)
					squad_state = SquadState.SEARCHING
					patient_revived.emit(self, revived_cop)

	_sync_stretcher_transform()


func _move_squad_wander(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var mid: Vector3 = (medic_a.global_position + medic_b.global_position) * 0.5
	var to_p := Vector3(player.global_position.x - mid.x, 0.0, player.global_position.z - mid.z)
	var dist: float = to_p.length()
	var dest: Vector3 = mid
	if dist < 8.5:
		# 离玩家太近，往外侧避开
		var away: Vector3 = (-to_p / maxf(dist, 0.1))
		dest = mid + away * 6.0
	elif dist > 18.0:
		dest = player.global_position - (to_p / maxf(dist, 0.1)) * 12.0
	else:
		_wander_angle += delta * 0.55
		dest = player.global_position + Vector3(cos(_wander_angle) * 12.0, 0.0, sin(_wander_angle) * 12.0)
	dest.x = clampf(dest.x, -Tuning.CITY_HALF_WIDTH + 3.5, Tuning.CITY_HALF_WIDTH - 3.5)
	dest.z = clampf(dest.z, -Tuning.CITY_HALF_DEPTH + 3.5, Tuning.CITY_HALF_DEPTH - 3.5)
	_move_squad_towards(dest, delta, Tuning.TROOP_MEDIC_SPEED * 0.85)


func _move_squad_towards(dest: Vector3, delta: float, move_spd: float) -> void:
	if not _is_medic_alive(medic_a) or not _is_medic_alive(medic_b):
		return
	if medic_a.is_stunned() or medic_b.is_stunned():
		return

	var mid: Vector3 = (medic_a.global_position + medic_b.global_position) * 0.5
	var to_d := Vector3(dest.x - mid.x, 0.0, dest.z - mid.z)
	var dist: float = to_d.length()
	var dir: Vector3 = (to_d / dist) if dist > 0.15 else medic_a._facing_dir
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD

	# 前后两名医疗兵保持约 2.65m 间距抬担架协同前进（担架与前后两人层次清晰不遮挡）
	var target_a: Vector3 = mid + dir * 1.35 + dir * minf(dist, move_spd * delta * 6.0)
	var target_b: Vector3 = mid - dir * 1.30 + dir * minf(dist, move_spd * delta * 6.0)
	_drive_medic_step(medic_a, target_a, dir, move_spd, delta)
	_drive_medic_step(medic_b, target_b, dir, move_spd, delta)


func _drive_medic_step(m: Police, target: Vector3, face_dir: Vector3, spd: float, delta: float) -> void:
	var to_t := Vector3(target.x - m.global_position.x, 0.0, target.z - m.global_position.z)
	var vel_xz := Vector3.ZERO
	if to_t.length() > 0.12:
		vel_xz = to_t.normalized() * spd
	var vel_y: float = m.velocity.y
	if not m.is_on_floor():
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0
	m.velocity = Vector3(vel_xz.x, vel_y, vel_xz.z)
	m.move_and_slide()
	m._set_facing_dir(face_dir)
	m._update_sprite_anim(vel_xz.length())


func _sync_stretcher_transform() -> void:
	if not _is_medic_alive(medic_a) or not _is_medic_alive(medic_b):
		return
	var pa: Vector3 = medic_a.global_position
	var pb: Vector3 = medic_b.global_position
	var mid: Vector3 = (pa + pb) * 0.5
	global_position = Vector3(mid.x, mid.y + 0.58, mid.z)
	var diff := Vector3(pa.x - pb.x, 0.0, pa.z - pb.z)
	if diff.length_squared() > 0.001:
		var yaw: float = atan2(diff.x, diff.z)
		if is_instance_valid(_stretcher_root):
			_stretcher_root.rotation = Vector3(0.0, yaw, 0.0)
		if is_instance_valid(_stretcher_hitbox):
			_stretcher_hitbox.rotation = Vector3(0.0, yaw, 0.0)

	if is_instance_valid(patient) and squad_state == SquadState.RETREATING:
		patient.global_position = Vector3(mid.x, mid.y + 0.72, mid.z)

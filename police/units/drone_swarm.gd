class_name SuicideDrone
extends Node3D

# 自爆无人机群单机（警察兵种第二批 - Lv.8 起，同时最多 1 群，每群 5~8 架）：
# - 在离地 2.5m 高度像鱼群一样松散跟随玩家（带 Boids 分离/汇聚），4 片桨叶持续旋转
# - 飞到玩家 1.5m 内时下降，0.5 秒后自爆（小范围中等伤害）
# - 玩家攻击命中即触发弹反：沿玩家朝向往回飞 8m 再爆炸，撞到警察炸伤警察，并连锁引爆附近 3m 内其他无人机
# - 被远程/爆炸打中不弹反则原地坠毁小爆一下

signal parried(drone: SuicideDrone, dir: Vector3)
signal exploded(drone: SuicideDrone, pos: Vector3, was_parried: bool, chain_count: int)

enum DroneState {
	SWARM = 0,
	DIVING = 1,
	PARRIED = 2,
	DEAD = 3,
}

var swarm_id: int = 0
var drone_state: int = DroneState.SWARM
var _player: Node3D = null
var _damage_mult: float = 1.0
var _vel: Vector3 = Vector3.ZERO
var _orbit_seed: float = 0.0
var _fuse_timer: float = 0.0
var _parry_dir: Vector3 = Vector3.FORWARD
var _parry_traveled: float = 0.0
var _parry_attacker: Node3D = null
var _rotor_angle: float = 0.0
var _beep_cd: float = 0.0
var _rotors: Array[Node3D] = []
var _led_mat: StandardMaterial3D = null
var _shadow_mesh: MeshInstance3D = null
var _model_root: Node3D = null


func setup(p_swarm_id: int, p_player: Node3D, spawn_pos: Vector3, p_damage_mult: float = 1.0) -> void:
	swarm_id = p_swarm_id
	_player = p_player
	_damage_mult = maxf(p_damage_mult, 1.0)
	_orbit_seed = randf() * TAU
	var gy: float = FX.sample_ground_y(spawn_pos, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(spawn_pos.x, gy + Tuning.TROOP_DRONE_HOVER_Y, spawn_pos.z)
	_build_visuals()


func _ready() -> void:
	add_to_group(&"suicide_drones")


func _exit_tree() -> void:
	if is_in_group(&"suicide_drones"):
		remove_from_group(&"suicide_drones")


func is_dead() -> bool:
	return drone_state == DroneState.DEAD


func is_parried() -> bool:
	return drone_state == DroneState.PARRIED


func _build_visuals() -> void:
	var info: Dictionary = TroopModels.build_drone_mesh(self)
	_model_root = info["root"] as Node3D
	var raw_rotors: Array = info["rotors"] as Array
	_rotors.clear()
	for r_v: Variant in raw_rotors:
		if r_v is Node3D:
			_rotors.append(r_v as Node3D)
	_led_mat = info["led_mat"] as StandardMaterial3D

	# 地面投影小阴影（方便玩家看清空中无人机水平位置）
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "DroneGroundShadow"
	_shadow_mesh.top_level = true
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.85, 0.85)
	_shadow_mesh.mesh = pl
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = ProcTextures.get_soft_shadow_texture()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.1, 0.1, 0.12, 0.55)
	_shadow_mesh.material_override = smat
	add_child(_shadow_mesh)


func _physics_process(delta: float) -> void:
	if drone_state == DroneState.DEAD:
		return
	if RunState.run_ended:
		drone_state = DroneState.DEAD
		queue_free()
		return

	# 桨叶高速旋转
	_rotor_angle += delta * (36.0 if drone_state == DroneState.PARRIED else 24.0)
	for i: int in range(_rotors.size()):
		if is_instance_valid(_rotors[i]):
			_rotors[i].rotation.y = _rotor_angle * (1.0 if i % 2 == 0 else -1.0)

	# 更新地面投影
	if is_instance_valid(_shadow_mesh):
		var gy_s: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
		_shadow_mesh.global_position = Vector3(global_position.x, gy_s + 0.04, global_position.z)

	match drone_state:
		DroneState.SWARM:
			_tick_swarm(delta)
		DroneState.DIVING:
			_tick_diving(delta)
		DroneState.PARRIED:
			_tick_parried(delta)


func _tick_swarm(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var ppos: Vector3 = _player.global_position
	var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	var target_y: float = gy + Tuning.TROOP_DRONE_HOVER_Y + sin(float(Time.get_ticks_msec()) * 0.005 + _orbit_seed) * 0.22

	var to_p := Vector3(ppos.x - global_position.x, 0.0, ppos.z - global_position.z)
	var dist_p: float = to_p.length()

	# 进入 1.5m 内：开始俯冲并在 0.5s 后自爆
	if dist_p <= Tuning.TROOP_DRONE_TRIGGER_DIST:
		drone_state = DroneState.DIVING
		_fuse_timer = Tuning.TROOP_DRONE_FUSE_SEC
		_beep_cd = 0.0
		SFX.play("bomb_beep", 0.6, 1.45)
		return

	# 鱼群 Boids 转向：朝玩家 + 同伴分离 + 轻微侧摆
	var seek_dir: Vector3 = (to_p / dist_p) if dist_p > 0.05 else Vector3.FORWARD
	var side := Vector3(-seek_dir.z, 0.0, seek_dir.x)
	var swirl: float = sin(float(Time.get_ticks_msec()) * 0.0028 + _orbit_seed) * 0.42
	var sep := Vector3.ZERO
	if is_inside_tree():
		for other_v: Variant in get_tree().get_nodes_in_group(&"suicide_drones"):
			if other_v == self or not is_instance_valid(other_v) or not (other_v is SuicideDrone):
				continue
			var od: SuicideDrone = other_v as SuicideDrone
			if od.is_dead():
				continue
			var diff := Vector3(global_position.x - od.global_position.x, 0.0, global_position.z - od.global_position.z)
			var d2: float = diff.length_squared()
			if d2 > 0.0001 and d2 < 2.25: # 1.5m 分离半径
				sep += diff.normalized() * (1.5 - sqrt(d2)) * 1.8

	var desired_dir: Vector3 = seek_dir + side * swirl + sep
	if desired_dir.length_squared() > 0.001:
		desired_dir = desired_dir.normalized()
	_vel = _vel.lerp(desired_dir * Tuning.TROOP_DRONE_SPEED, clampf(delta * 4.5, 0.0, 1.0))

	global_position.x += _vel.x * delta
	global_position.z += _vel.z * delta
	global_position.y = lerpf(global_position.y, target_y, clampf(delta * 5.0, 0.0, 1.0))

	if is_instance_valid(_model_root) and _vel.length_squared() > 0.1:
		_model_root.rotation.y = atan2(_vel.x, _vel.z)
		_model_root.rotation.x = 0.18 # 前倾飞行姿态

	if _led_mat != null:
		var pulse: bool = int(Time.get_ticks_msec() / 260) % 2 == 0
		_led_mat.emission_energy_multiplier = 4.2 if pulse else 1.2


func _tick_diving(delta: float) -> void:
	_fuse_timer -= delta
	_beep_cd -= delta
	if _beep_cd <= 0.0:
		_beep_cd = 0.14
		SFX.play("bomb_beep", 0.5, 1.65)
	if _led_mat != null:
		var fast_blink: bool = int(Time.get_ticks_msec() / 70) % 2 == 0
		_led_mat.emission_energy_multiplier = 7.5 if fast_blink else 0.8

	var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	var dive_target_y: float = gy + 0.85
	global_position.y = lerpf(global_position.y, dive_target_y, clampf(delta * 8.5, 0.0, 1.0))
	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		if to_p.length_squared() > 0.04:
			global_position += to_p.normalized() * (Tuning.TROOP_DRONE_SPEED * 0.45) * delta
	if is_instance_valid(_model_root):
		_model_root.rotation.x = 0.45

	if _fuse_timer <= 0.0:
		_detonate(false, false)


func _tick_parried(delta: float) -> void:
	var step: float = Tuning.TROOP_DRONE_PARRY_SPEED * delta
	global_position += _parry_dir * step
	var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	global_position.y = lerpf(global_position.y, gy + 1.15, clampf(delta * 10.0, 0.0, 1.0))
	_parry_traveled += step

	if is_instance_valid(_model_root):
		_model_root.rotation.y += delta * 20.0
		_model_root.rotation.x = 0.32
	if _led_mat != null:
		_led_mat.albedo_color = Palette.PARRY_GOLD
		_led_mat.emission = Palette.PARRY_GOLD
		_led_mat.emission_energy_multiplier = 6.5

	# 飞行途中检测是否撞到警察
	if is_inside_tree():
		for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.is_dead() or cop.is_in_caught_pile():
				continue
			var d_xz: float = Vector2(cop.global_position.x - global_position.x, cop.global_position.z - global_position.z).length()
			if d_xz <= 1.35:
				_detonate(true, true)
				return

		# 飞行途中撞到其他未弹反无人机也可提前引爆并连锁
		for d_v: Variant in get_tree().get_nodes_in_group(&"suicide_drones"):
			if d_v == self or not is_instance_valid(d_v) or not (d_v is SuicideDrone):
				continue
			var other: SuicideDrone = d_v as SuicideDrone
			if other.is_dead() or other.is_parried():
				continue
			var d2: float = Vector2(other.global_position.x - global_position.x, other.global_position.z - global_position.z).length()
			if d2 <= 0.95:
				_detonate(true, true)
				return

	# 往回飞满 8m 自动爆炸（同样可连锁附近 3m 内无人机）
	if _parry_traveled >= Tuning.TROOP_DRONE_PARRY_DIST:
		_detonate(true, true)


func parry(dir_xz: Vector3, attacker: Node3D = null) -> bool:
	# 玩家攻击命中触发弹反：沿玩家朝向往回飞 8m 再爆炸，撞警察并连锁引爆附近 3m 内其他无人机
	if drone_state == DroneState.DEAD or drone_state == DroneState.PARRIED:
		return false
	drone_state = DroneState.PARRIED
	var flat := Vector3(dir_xz.x, 0.0, dir_xz.z)
	_parry_dir = flat.normalized() if flat.length_squared() > 0.001 else Vector3.FORWARD
	_parry_traveled = 0.0
	_parry_attacker = attacker
	SFX.play("parry_clang", 1.4, 1.15)
	FX.spawn_sparks(global_position, _parry_dir, 18, Palette.PARRY_GOLD)
	FX.spawn_popup(global_position + Vector3(0.0, 0.75, 0.0), "弹反无人机!", true, Palette.PARRY_GOLD)
	parried.emit(self, _parry_dir)
	return true


func crash_destroy() -> void:
	# 被非弹反攻击打中：一碰就坏，原地坠毁小爆一下
	if drone_state == DroneState.DEAD:
		return
	_detonate(false, false, true)


func _detonate(friendly_to_player: bool, trigger_chain: bool, small_crash: bool = false, is_chain_child: bool = false) -> int:
	if drone_state == DroneState.DEAD:
		return 0
	drone_state = DroneState.DEAD
	var blast_pos: Vector3 = global_position
	var radius: float = Tuning.TROOP_DRONE_EXPLODE_RADIUS * (0.75 if small_crash else 1.0)

	if not is_chain_child:
		SFX.play("bomb_explode", -2.5 if small_crash else -0.5, 1.35)
		FX.add_trauma(0.18 if small_crash else 0.30)
	FX.spawn_sparks(blast_pos, Vector3.UP, 22, Palette.EXPLOSION_FIRE)
	FX.spawn_fire_puff(blast_pos, 1.15 if small_crash else 1.6)
	FX.spawn_landing_ring(Vector3(blast_pos.x, FX.sample_ground_y(blast_pos, Tuning.BLOCK_ROAD_Y) + 0.05, blast_pos.z), radius)

	# 1. 非弹反且非坠毁小爆：伤玩家
	if not friendly_to_player and not small_crash and is_instance_valid(_player):
		var d_p: float = Vector2(_player.global_position.x - blast_pos.x, _player.global_position.z - blast_pos.z).length()
		if d_p <= radius + Tuning.PLAYER_RADIUS:
			var dmg_p: int = maxi(1, int(roundf(float(Tuning.TROOP_DRONE_EXPLODE_DAMAGE) * _damage_mult)))
			if _player.has_method("take_damage"):
				_player.call("take_damage", dmg_p, blast_pos, 0.0, 0.0, 1.0, true, "drone_boom")

	# 2. 弹反爆炸：炸伤附近警察 + 连锁引爆附近 3m 内其他无人机
	var chain_cnt: int = 0
	if is_inside_tree():
		if friendly_to_player:
			var hit_cops: int = 0
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Police):
					continue
				var cop: Police = p_v as Police
				if cop.is_dead() or cop.is_in_caught_pile():
					continue
				var d_c: float = Vector2(cop.global_position.x - blast_pos.x, cop.global_position.z - blast_pos.z).length()
				if d_c <= radius + 0.85:
					var out_d := Vector3(cop.global_position.x - blast_pos.x, 0.0, cop.global_position.z - blast_pos.z)
					out_d = out_d.normalized() if out_d.length_squared() > 0.001 else _parry_dir
					var hit_pop: String = "" if is_chain_child else "炸翻!"
					cop.take_weapon_hit(out_d, blast_pos, Tuning.TROOP_DRONE_PARRY_POLICE_DMG, 4.2, 15.0, 1.4, "parry", true, "", hit_pop, Palette.EXPLOSION_FIRE, true)
					hit_cops += 1
			if hit_cops > 0 and not is_chain_child:
				FX.spawn_popup(blast_pos + Vector3(0.0, 1.05, 0.0), "炸飞警察×%d!" % hit_cops, true, Palette.EXPLOSION_FIRE)

		if trigger_chain:
			var chain_r: float = Tuning.TROOP_DRONE_CHAIN_RADIUS
			for d_v: Variant in get_tree().get_nodes_in_group(&"suicide_drones").duplicate():
				if d_v == self or not is_instance_valid(d_v) or not (d_v is SuicideDrone):
					continue
				var other: SuicideDrone = d_v as SuicideDrone
				if other.is_dead():
					continue
				var d_o: float = Vector2(other.global_position.x - blast_pos.x, other.global_position.z - blast_pos.z).length()
				if d_o <= chain_r:
					chain_cnt += 1 + other.chain_detonate()
			if chain_cnt > 0 and not is_chain_child:
				FX.spawn_popup(blast_pos + Vector3(0.0, 1.75, 0.0), "连锁引爆 ×%d!" % chain_cnt, true, Palette.COIN)

	# 击毁奖励（玩家弹反或打爆时给现金与通缉分）
	if friendly_to_player or small_crash:
		RunState.add_cash(Tuning.TROOP_DRONE_KILL_CASH)
		RunState.record_police_kill("drone")
		Investigation.add_kill_progress("drone")

	exploded.emit(self, blast_pos, friendly_to_player, chain_cnt)
	if is_instance_valid(_shadow_mesh):
		_shadow_mesh.queue_free()
	queue_free()
	return chain_cnt


func chain_detonate() -> int:
	# 被弹反无人机连锁引爆：对周围警察同样有效且继续传播 3m 连锁（不重复刷屏飘字）
	if drone_state == DroneState.DEAD:
		return 0
	return _detonate(true, true, false, true)

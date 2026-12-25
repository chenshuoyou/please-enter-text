extends CharacterBody3D
## 样板 Boss：会追人、砸地（先出红圈预警）、半血变快。复制本文件改名后再改，不要直接改这份。
## 标了【必须】的信号、变量、函数是游戏其他部分会用到的，名字和参数不能变。

signal battle_started(max_hp: int) # 【必须】出场时发，血条才会出现
signal hp_changed(cur_hp: int, max_hp: int) # 【必须】每次掉血都发
signal phase2_started() # 进二阶段时发，血条会播改名演出；没有二阶段可以不发
signal defeated(world_pos: Vector3) # 【必须】死亡时只发一次

enum State { INTRO, CHASE, WINDUP, RECOVER, DEAD }

const KIND := "样板" # 必须和 boss/extra_bosses.gd 里登记的名字一样
const HIT_RADIUS := 1.2
const SPEED := 3.6
const SLAM_RANGE := 3.4 # 离玩家多近开始砸
const SLAM_RADIUS := 3.0
const SLAM_DAMAGE := 12
const WINDUP_SEC := 0.8 # 预警时间，别低于 0.6 秒，否则玩家躲不开
const RECOVER_SEC := 0.9 # 出招后的破绽

var hp: int = 1 # 【必须】
var max_hp: int = 1 # 【必须】
var phase: int = 1

var _player: Node3D
var _bounds: Rect2
var _world: Node
var _state: int = State.INTRO
var _timer: float = 1.2
var _body: MeshInstance3D
var _mat: StandardMaterial3D
var _warning: MeshInstance3D
var _slam_pos: Vector3
var _flash: float = 0.0


## 【必须】游戏把节点放进场景后立刻调用
func setup(p_player: Node3D, p_bounds: Rect2, spawn_pos: Vector3, p_world: Node) -> void:
	_player = p_player
	_bounds = p_bounds
	_world = p_world
	global_position = Vector3(spawn_pos.x, FX.sample_ground_y(spawn_pos, Tuning.BLOCK_ROAD_Y), spawn_pos.z)
	# 血量一律用这个函数算，它会按玩家强度和重复出场次数放大
	max_hp = Investigation.boss_hp(KIND, int(ExtraBosses.get_def(KIND)["base_hp"]), 1.0, float(get_meta("boss_multiplier", 1.0)))
	hp = max_hp
	FX.spawn_landing_ring(global_position, 4.0)
	FX.add_trauma(0.4)
	SFX.play("card_slot_full", 2.0)
	battle_started.emit(max_hp)


func _ready() -> void:
	add_to_group(&"maodie_boss") # 【必须】历史原因叫这个名字，玩家的所有攻击都靠它找 Boss
	collision_layer = 128
	collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = HIT_RADIUS
	cap.height = 3.0
	col.shape = cap
	col.position.y = 1.5
	add_child(col)
	_body = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 1.0
	mesh.height = 3.0
	_body.mesh = mesh
	_body.position.y = 1.5
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("#c8102e")
	_mat.emission_enabled = true
	_mat.emission = Color.BLACK
	_body.material_override = _mat
	add_child(_body)


func _exit_tree() -> void:
	_clear_warning() # 预警是挂在场景里的，自己不在了要记得收掉


func is_defeated() -> bool: # 【必须】
	return _state == State.DEAD


func is_invulnerable() -> bool:
	return _state == State.INTRO or _state == State.DEAD


func get_hit_radius() -> float: # 【必须】
	return HIT_RADIUS


func is_telegraphing_near(pos: Vector3) -> bool: # 返回 true 时玩家冲刺会触发完美闪避
	return _state == State.WINDUP and _flat_dist(pos, _slam_pos) <= SLAM_RADIUS + 1.0


## 【必须】参数顺序不能变
func take_damage(amount: int, _hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if amount <= 0 or is_invulnerable():
		return false
	hp = maxi(0, hp - amount)
	_flash = 0.12
	FX.spawn_sparks(hit_pos, Vector3.UP, 6, Color.WHITE)
	FX.spawn_popup(global_position + Vector3.UP * 3.3, "%s -%d" % [source_label, amount], is_heavy)
	SFX.play("metal_hit", 0.5)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
	elif phase == 1 and hp * 2 <= max_hp:
		phase = 2
		phase2_started.emit()
	return true


func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_mat.emission = Color.WHITE * (0.8 if _flash > 0.0 else 0.0)
	if _state == State.DEAD or not is_instance_valid(_player):
		return
	_timer -= delta
	match _state:
		State.INTRO, State.RECOVER:
			if _timer <= 0.0:
				_state = State.CHASE
		State.CHASE:
			if _flat_dist(global_position, _player.global_position) <= SLAM_RANGE:
				_start_slam()
			else:
				var dir := global_position.direction_to(_player.global_position)
				dir.y = 0.0
				global_position += dir.normalized() * SPEED * (1.35 if phase == 2 else 1.0) * delta
				global_position.x = clampf(global_position.x, _bounds.position.x, _bounds.end.x)
				global_position.z = clampf(global_position.z, _bounds.position.y, _bounds.end.y)
		State.WINDUP:
			_body.scale = Vector3(1.0, 1.0 + 0.25 * (1.0 - _timer / WINDUP_SEC), 1.0)
			if _timer <= 0.0:
				_do_slam()


func _start_slam() -> void:
	_state = State.WINDUP
	_timer = WINDUP_SEC
	_slam_pos = _player.global_position # 预警画在哪，伤害就判在哪
	_warning = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = SLAM_RADIUS
	disc.bottom_radius = SLAM_RADIUS
	disc.height = 0.03
	_warning.mesh = disc
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.1, 0.1, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warning.material_override = m
	get_parent().add_child(_warning)
	_warning.global_position = _slam_pos + Vector3.UP * 0.06


func _do_slam() -> void:
	_clear_warning()
	_body.scale = Vector3.ONE
	FX.spawn_p5_slam(_slam_pos, SLAM_RADIUS)
	FX.add_trauma(0.35)
	SFX.play("caught_thud")
	if _flat_dist(_player.global_position, _slam_pos) <= SLAM_RADIUS:
		# 最后一个参数是伤害来源名，结算统计会用；格式：boss名_招式名
		_player.call("take_damage", SLAM_DAMAGE, _slam_pos, 0.0, 0.0, 1.0, false, "template_slam")
	_state = State.RECOVER
	_timer = RECOVER_SEC * (0.7 if phase == 2 else 1.0)


func _die() -> void:
	_state = State.DEAD
	_clear_warning()
	FX.spawn_explosion_vfx(global_position + Vector3.UP, 3.0, false)
	FX.add_trauma(0.6)
	defeated.emit(global_position)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.6)
	tw.tween_callback(queue_free)


func _clear_warning() -> void:
	if is_instance_valid(_warning):
		_warning.queue_free()
	_warning = null


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

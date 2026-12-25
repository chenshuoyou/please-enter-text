class_name ConstructionWorker
extends CharacterBody3D

# 施工工人 NPC（M4-2 重建施工队）：
# - 戴黄色安全帽 + 反光背心的 2D 纸片人，绕施工现场走动敲打
# - 非敌对，绝不攻击玩家；被打时惊呼逃跑
# - 打倒后计入少量损失并掉落现金，发射 knocked_out 信号；同工地工人全倒会中断施工

signal knocked_out(worker: ConstructionWorker)

enum State {
	WORK,
	FLEE,
	DYING,
	DISMISSED,
}

const CharacterSpriteScript = preload("res://player/character_sprite.gd")

var building_id: String = ""
var max_hp: int = 3
var hp: int = 3
var state: int = State.WORK

var _site_bounds: Rect2 = Rect2()
var _player: Node3D = null
var _char_sprite: CharacterSprite = null
var _target_pos: Vector3 = Vector3.ZERO
var _work_pause_timer: float = 0.0
var _flee_timer: float = 0.0
var _flee_origin: Vector3 = Vector3.ZERO
var _knockback_vel: Vector3 = Vector3.ZERO
var _death_elapsed: float = 0.0
var _death_tilt_sign: float = 1.0


func _ready() -> void:
	add_to_group(&"construction_workers")
	max_hp = Tuning.WORKER_MAX_HP
	hp = max_hp
	# 放在第 6 层（32）以免穿过墙，但不撞玩家防卡位（mask = 1）
	collision_layer = 0
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.82, 0.0)
	add_child(col)

	_char_sprite = CharacterSpriteScript.new()
	_char_sprite.name = "WorkerSprite"
	_char_sprite.configure_appearance({
		"shirt_color": Palette.WORKER_SHIRT,
		"pants_color": Palette.WORKER_PANTS,
		"skin_color": Palette.SKIN,
		"has_hat": false,
		"has_badge": false,
		"has_helmet": true,
		"helmet_color": Palette.HARDHAT_YELLOW,
		"visor_color": Color.TRANSPARENT,
		"has_vest": true,
		"vest_color": Palette.WORKER_VEST,
		"is_dog": false,
	})
	add_child(_char_sprite)
	_char_sprite.set_redraw_interval(0.06)


func setup_worker(b_id: String, site_bounds: Rect2, player: Node3D) -> void:
	building_id = b_id
	_site_bounds = site_bounds
	_player = player
	_pick_next_work_point()


func is_dead() -> bool:
	return state == State.DYING or state == State.DISMISSED or hp <= 0


func trigger_panic(threat_pos: Vector3) -> void:
	if is_dead():
		return
	state = State.FLEE
	_flee_origin = threat_pos
	_flee_timer = maxf(_flee_timer, 3.6)


func dismiss_after_rebuild() -> void:
	if state == State.DYING or state == State.DISMISSED:
		return
	state = State.DISMISSED
	_death_elapsed = 0.0


func take_player_hit(hit_dir: Vector3, attacker_pos: Vector3, damage: int = 1) -> void:
	if is_dead():
		return
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector3.RIGHT

	hp = maxi(0, hp - maxi(1, damage))
	_knockback_vel = dir_xz * 6.5
	_flee_origin = attacker_pos
	_flee_timer = 4.5

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.UI_TEXT, 0.9)

	SFX.play("worker_yelp")
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), dir_xz, 6, Palette.HARDHAT_YELLOW)

	if hp <= 0:
		_die(dir_xz)
	else:
		state = State.FLEE
		var lines: Array[String] = ["别打我!", "我只是打工的!", "救命啊!"]
		FX.spawn_popup(global_position + Vector3(0.0, 1.85, 0.0), lines[randi() % lines.size()], false, Palette.HARDHAT_YELLOW)


func _die(hit_dir: Vector3) -> void:
	if state == State.DYING:
		return
	state = State.DYING
	_death_elapsed = 0.0
	_death_tilt_sign = -1.0 if hit_dir.x < 0.0 else 1.0

	FX.register_hit_reward(Tuning.WORKER_KILL_LOSS, global_position + Vector3(0.0, 1.3, 0.0), true, false)
	var ang: float = randf_range(0.0, TAU)
	FX.spawn_pickup_item(
		global_position + Vector3(0.0, 0.8, 0.0),
		PickupItem.KIND_CASH,
		Vector3(cos(ang) * 2.2, 3.6, sin(ang) * 2.2),
		maxi(100, Tuning.WORKER_KILL_LOSS / 4)
	)
	FX.spawn_popup(global_position + Vector3(0.0, 1.9, 0.0), "工伤赔付!", false, Palette.WARNING_AMBER)
	knocked_out.emit(self)


func _physics_process(delta: float) -> void:
	if state == State.DYING or state == State.DISMISSED:
		_death_elapsed += delta
		var dur: float = 0.85 if state == State.DYING else 0.55
		var p: float = clampf(_death_elapsed / dur, 0.0, 1.0)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 22.0 * delta)
		global_position += _knockback_vel * delta
		if _char_sprite != null:
			if state == State.DYING:
				_char_sprite.set_extra_tilt(_death_tilt_sign * deg_to_rad(85.0) * minf(p * 3.0, 1.0))
			_char_sprite.set_opacity(1.0 - p)
		if p >= 1.0:
			queue_free()
		return

	var move_vel := Vector3.ZERO
	if _knockback_vel.length_squared() > 0.05:
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 24.0 * delta)
		move_vel = _knockback_vel
	elif state == State.FLEE:
		_flee_timer -= delta
		var threat: Vector3 = _player.global_position if is_instance_valid(_player) else _flee_origin
		var away := Vector3(global_position.x - threat.x, 0.0, global_position.z - threat.z)
		var away_dir: Vector3 = away.normalized() if away.length_squared() > 0.01 else Vector3.BACK
		move_vel = away_dir * Tuning.WORKER_FLEE_SPEED
		if _flee_timer <= 0.0:
			state = State.WORK
			_pick_next_work_point()
	else:
		# WORK: 绕工地边缘来回走动并停顿敲打
		if _work_pause_timer > 0.0:
			_work_pause_timer -= delta
			if _char_sprite != null:
				_char_sprite.play("swing" if fmod(_work_pause_timer, 0.6) < 0.25 else "idle")
			if _work_pause_timer <= 0.0:
				_pick_next_work_point()
		else:
			var to_t := Vector3(_target_pos.x - global_position.x, 0.0, _target_pos.z - global_position.z)
			if to_t.length() <= 0.55:
				_work_pause_timer = randf_range(1.2, 2.5)
			else:
				move_vel = to_t.normalized() * Tuning.WORKER_SPEED

	velocity = Vector3(move_vel.x, -4.0 if not is_on_floor() else 0.0, move_vel.z)
	move_and_slide()
	var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	if global_position.y < gy - 0.15:
		global_position.y = gy

	# 更新纸片人朝向和动画
	if _char_sprite != null:
		var spd: float = Vector2(move_vel.x, move_vel.z).length()
		if spd > 0.25:
			if absf(move_vel.x) > absf(move_vel.z):
				_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if move_vel.x > 0.0 else CharacterSprite.Facing.LEFT)
			else:
				_char_sprite.set_facing(CharacterSprite.Facing.FRONT if move_vel.z >= 0.0 else CharacterSprite.Facing.BACK)
			_char_sprite.play("run")
		elif _work_pause_timer <= 0.0:
			_char_sprite.play("idle")


func _pick_next_work_point() -> void:
	var pad: float = 1.45
	var side: int = randi() % 4
	var tx: float = _site_bounds.position.x + _site_bounds.size.x * 0.5
	var tz: float = _site_bounds.end.y + pad
	match side:
		0:
			tx = randf_range(_site_bounds.position.x, _site_bounds.end.x)
			tz = _site_bounds.end.y + pad
		1:
			tx = randf_range(_site_bounds.position.x, _site_bounds.end.x)
			tz = _site_bounds.position.y - pad
		2:
			tx = _site_bounds.position.x - pad
			tz = randf_range(_site_bounds.position.y, _site_bounds.end.y)
		3:
			tx = _site_bounds.end.x + pad
			tz = randf_range(_site_bounds.position.y, _site_bounds.end.y)
	_target_pos = Vector3(tx, global_position.y, tz)

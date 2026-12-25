extends Node3D
## 奶黄色可弹反能量弹（高可见度发光核心 + 暗红描边尾焰），沿用 projectiles 组与弹反协议。
var velocity := Vector3.ZERO
var boss: Node3D
var damage := 1
var age := 0.0
var parried := false
var _core_mat: StandardMaterial3D
var _tail_mat: StandardMaterial3D
var _drop: MeshInstance3D


func setup(pos: Vector3, dir: Vector3, owner_boss: Node3D, amount: int) -> void:
	global_position = pos
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.FORWARD
	velocity = flat * Tuning.NAILONG_BULLET_SPEED
	boss = owner_boss
	damage = amount
	add_to_group("projectiles")

	# 亮奶黄自发光弹芯
	var core := MeshInstance3D.new()
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := SphereMesh.new()
	ball.radius = maxf(0.30, Tuning.NAILONG_BULLET_RADIUS * 1.65)
	ball.height = ball.radius * 2.0
	core.mesh = ball
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(1.0, 0.92, 0.42)
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.80, 0.18)
	_core_mat.emission_energy_multiplier = 4.4
	core.material_override = _core_mat
	add_child(core)

	# 外圈猩红/黑描边光环 + 彗星尾锥（提升运动方向辨识度，方便玩家精准弹反）
	var tail := MeshInstance3D.new()
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.24
	cone.height = 1.05
	cone.radial_segments = 8
	tail.mesh = cone
	tail.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	tail.position = Vector3(0.0, 0.0, 0.55)
	_tail_mat = StandardMaterial3D.new()
	_tail_mat.albedo_color = Color(0.96, 0.22, 0.16, 0.88)
	_tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tail_mat.emission_enabled = true
	_tail_mat.emission = Color(1.0, 0.35, 0.12)
	_tail_mat.emission_energy_multiplier = 3.2
	tail.material_override = _tail_mat
	add_child(tail)
	if NaiFx.on(): # 立体模式：一颗实心奶滴，颜色跟着弹芯
		core.hide()
		tail.hide()
		_drop = NaiFx.drop(0.36, Color("#fff1cf"))
		add_child(_drop)

	_orient()


func _orient() -> void:
	if is_inside_tree() and velocity.length_squared() > 0.001:
		look_at(global_position + velocity.normalized(), Vector3.UP)


func is_parried() -> bool:
	return parried
func is_shell() -> bool:
	return false
func is_net() -> bool:
	return false


func parry(dir: Vector3, _target: Vector3, _perfect: bool, _player: Node3D = null) -> void:
	parried = true
	velocity = dir.normalized() * Tuning.NAILONG_BULLET_SPEED * Tuning.PARRY_SPEED_MULT
	if is_instance_valid(boss):
		velocity = (boss.global_position - global_position).normalized() * velocity.length()
	if _core_mat != null:
		_core_mat.albedo_color = Palette.PARRY_PERFECT_GOLD
		_core_mat.emission = Palette.PARRY_GOLD
		_core_mat.emission_energy_multiplier = 6.0
	if _tail_mat != null:
		_tail_mat.albedo_color = Color(1.0, 0.92, 0.35, 0.92)
		_tail_mat.emission = Palette.PARRY_GOLD
	_orient()


func _physics_process(delta: float) -> void:
	age += delta
	if _drop != null:
		var c: Color = _core_mat.albedo_color
		var m: ShaderMaterial = _drop.material_override as ShaderMaterial
		m.set_shader_parameter("tint", c if parried or c.b > 0.9 else Color("#fff1cf"))
		var w: float = 1.0 + 0.16 * sin(age * 26.0)
		_drop.scale = Vector3(w, 1.0 / w, 1.0 + 0.10 * cos(age * 26.0)) * 0.36
	var prev_pos: Vector3 = global_position
	var step_mult: float = Tuning.NAILONG_CALM_MULT if is_instance_valid(boss) and boss.get("form") == 1 else 1.0
	global_position += velocity * delta * step_mult
	_orient()

	# 撞墙消散
	var w3d: World3D = get_world_3d()
	if w3d != null and prev_pos.distance_squared_to(global_position) > 0.0001:
		var q := PhysicsRayQueryParameters3D.create(prev_pos, global_position, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			if _drop != null:
				NaiFx.plop(hit["position"] as Vector3, 0.7, NaiFx.TEAR if _core_mat.albedo_color.b > 0.9 else NaiFx.MILK)
			else:
				FX.spawn_sparks(hit["position"] as Vector3, -velocity.normalized(), 6, Color.GOLD)
			queue_free()
			return

	if parried:
		var hit_boss: bool = false
		if is_instance_valid(boss):
			if boss.has_method("intersects_circle_xz"):
				hit_boss = bool(boss.call("intersects_circle_xz", global_position, Tuning.NAILONG_BULLET_RADIUS + 0.45))
			else:
				hit_boss = global_position.distance_to(boss.global_position + Vector3.UP) < Tuning.NAILONG_CONTACT_RADIUS
		if hit_boss:
			boss.call("take_damage", damage, velocity.normalized(), global_position, "弹反奶弹", true)
			FX.spawn_sparks(global_position, -velocity.normalized(), 14, Palette.PARRY_GOLD)
			queue_free()
	else:
		for player: Node in get_tree().get_nodes_in_group("player"):
			if global_position.distance_to(player.global_position + Vector3.UP) < Tuning.NAILONG_BULLET_HIT_RADIUS:
				player.call("take_damage", damage, global_position, 0.0, 0.0, 1.0, false, "nailong_bullet")
				queue_free()
	if age > Tuning.NAILONG_BULLET_LIFETIME or RunState.run_ended or not is_instance_valid(boss):
		queue_free()

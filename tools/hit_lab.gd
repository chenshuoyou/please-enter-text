extends Node
## 受击慢放台：--hitlab=cop|heavy|kill|boss|wall|prop|hurt ，把主角和靶子摆好打一下，逐帧存进内存再写盘。
## 配合 --stage-bot=idle --god --snap=目录 用；每帧文件名里带离命中多少毫秒。
var _p: Player
var _w: Node3D
var _mode: String = "cop"
var _dir: String = ""
var _t: float = 0.0
var _shots: Array = []
var _t0: int = 0
var _on: bool = false
var _target: Node3D


func setup(w: Node3D, p: Player, mode: String, dir: String) -> void:
	_w = w
	_p = p
	_mode = mode
	_dir = dir
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.frame_post_draw.connect(_grab)
	_run.call_deferred()


func _run() -> void:
	var dirv := Vector3(1.0, 0.0, 0.25).normalized()
	await get_tree().create_timer(4.2 if _mode != "boss" else 7.5).timeout
	_p.external_control = true
	_p.external_attack = false
	_p.external_move_dir = Vector3.ZERO
	for c: Node in get_tree().get_nodes_in_group(&"police"):
		c.queue_free()
	var dmg: int = {"cop": 3, "heavy": 9, "kill": 9999}.get(_mode, 5)
	match _mode:
		"cop", "heavy", "kill":
			var cop: Police = _w.call("get_police_director").call("_spawn_unit", PoliceTiers.Tier.SWAT, _p.global_position + dirv * 1.5, true)
			if _mode != "kill":
				cop.max_hp = 40
				cop.hp = 40
			cop.force_downed_roll = 1.0
			cop.apply_meme_stun(3.0)
			_target = cop
		"boss":
			for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
				_target = b as Node3D
			if _target != null:
				_p.global_position = _target.global_position - dirv * 2.3
		"wall":
			_target = _near(&"wall_panels")
		"prop":
			_target = _near(&"breakables")
	if _target != null and _mode in ["wall", "prop"]:
		var c: Vector3 = _target.call("get_world_center") if _target.has_method("get_world_center") else _target.global_position
		var front := Vector3(0, 0, 1)
		_p.global_position = Vector3(c.x, 0.1, c.z) + front * 1.5
	await get_tree().create_timer(0.45).timeout
	var aim: Vector3 = _target.global_position if is_instance_valid(_target) else _p.global_position + dirv
	_p.external_aim_pos = aim
	await get_tree().physics_frame
	_t0 = Time.get_ticks_usec()
	_on = true
	await get_tree().create_timer(0.05, true, false, true).timeout
	var d: Vector3 = aim - _p.global_position
	d.y = 0.0
	d = d.normalized()
	_t0 = Time.get_ticks_usec()
	if _mode == "hurt":
		_p.set("_hurt_iframe_timer", 0.0)
		_p.take_damage(12, _p.global_position + dirv * 2.0, 0.0, 0.0, 1.0, false, "lab")
	else:
		_p._execute_melee_weapon("sledgehammer" if _mode == "heavy" else "bat", 5 if _mode == "kill" else 1, false)
		if _mode == "kill" and is_instance_valid(_target) and not (_target as Police).is_dead():
			(_target as Police).take_weapon_hit(d, _p.global_position, dmg, -1.0, -1.0, -1.0, "bat")
	await get_tree().create_timer(0.75, true, false, true).timeout
	_on = false
	for s: Array in _shots:
		(s[1] as Image).save_jpg("%s/%s_%s_%04d.jpg" % [_dir, StageRun.world, _mode, int(s[0]) + 1000], 0.92)
	var gap: int = 0
	for i: int in range(1, _shots.size()):
		gap = maxi(gap, int(_shots[i][0] - _shots[i - 1][0]))
	print("[卡顿] %s 最长一帧 %d 毫秒" % [_mode, gap])
	print("[hitlab] %s %s 存了 %d 帧" % [StageRun.world, _mode, _shots.size()])
	get_tree().quit()


func _near(g: StringName) -> Node3D:
	var best: Node3D = null
	var bd: float = 1e9
	for n: Node in get_tree().get_nodes_in_group(g):
		if not (n is Node3D) or bool(n.call("is_broken")):
			continue
		if g == &"wall_panels" and absf((n as Node3D).global_basis.z.z) < 0.9:
			continue
		if g == &"breakables" and int(n.get(&"mat_type")) != BreakableMaterials.Type.WOOD:
			continue
		var d: float = (n as Node3D).global_position.distance_to(_p.global_position)
		if d < bd:
			bd = d
			best = n
	return best


func _grab() -> void:
	if not _on:
		return
	var ms: float = float(Time.get_ticks_usec() - _t0) / 1000.0
	if not _shots.is_empty() and ms - float(_shots[-1][0]) < 15.0:
		return
	var im: Image = get_viewport().get_texture().get_image()
	var c := Vector2i(im.get_width() / 2, im.get_height() / 2)
	if _mode != "hurt":
		var cam: Camera3D = get_viewport().get_camera_3d()
		var at: Vector3 = (_target.global_position if is_instance_valid(_target) and _target.is_inside_tree() else _p.global_position)
		var s: Vector2 = cam.unproject_position((at + _p.global_position) * 0.5 + Vector3.UP * 0.9) if not has_meta("c") else get_meta("c")
		set_meta("c", s)
		s *= Vector2(im.get_size()) / get_viewport().get_visible_rect().size
		var half := Vector2i(330, 230) if _mode != "boss" else Vector2i(480, 340)
		c = Vector2i(s).clamp(half, im.get_size() - half)
		im = im.get_region(Rect2i(c - half, half * 2))
	_shots.append([ms, im])


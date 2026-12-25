extends Node
## 量“打中那一下卡不卡”：--hitlag=kill|prop|cop ，连打四次，打印脚本耗时和之后 0.4 秒里最长的一帧。
var _w: Node3D
var _p: Player
var _last: int = 0
var _max: int = 0


func setup(w: Node3D, p: Player, mode: String) -> void:
	_w = w
	_p = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.frame_post_draw.connect(_tick)
	_run.call_deferred(mode)


func _tick() -> void:
	var n: int = Time.get_ticks_usec()
	_max = maxi(_max, n - _last)
	_last = n


func _run(mode: String) -> void:
	await get_tree().create_timer(4.5).timeout
	_p.external_control = true
	_p.external_attack = false
	if mode == "parts":
		await _parts()
		get_tree().quit()
		return
	var out: String = ""
	for i: int in range(5):
		var d := Vector3(1.0, 0.0, 0.25).normalized()
		var tgt: Node3D = null
		if mode == "prop":
			for n: Node in get_tree().get_nodes_in_group(&"breakables"):
				if n is Node3D and not bool(n.call("is_broken")) and int(n.get(&"mat_type")) == BreakableMaterials.Type.WOOD:
					tgt = n as Node3D
					break
			_p.global_position = tgt.global_position + Vector3(0, 0.1, 1.5)
		else:
			tgt = _w.call("get_police_director").call("_spawn_unit", PoliceTiers.Tier.SWAT, _p.global_position + d * 1.5, true)
			(tgt as Police).apply_meme_stun(3.0)
		await get_tree().create_timer(0.8, true, false, true).timeout
		_p.external_aim_pos = tgt.global_position
		_max = 0
		await get_tree().create_timer(0.4, true, false, true).timeout
		var idle: int = _max
		_max = 0
		var a: int = Time.get_ticks_usec()
		if i > 0 or mode != "idle":
			_p._execute_melee_weapon("bat", 5 if mode != "cop" else 1, false)
		var b: int = Time.get_ticks_usec()
		await get_tree().create_timer(0.4, true, false, true).timeout
		out += " | 平时%d 脚本%d 打中%d" % [idle / 1000, (b - a) / 1000, _max / 1000]
	print("[顿] %s%s" % [mode, out])
	get_tree().quit()


func _one(what: String, f: Callable) -> void:
	await get_tree().create_timer(0.25, true, false, true).timeout
	_max = 0
	var a: int = Time.get_ticks_usec()
	f.call()
	var b: int = Time.get_ticks_usec()
	await get_tree().create_timer(0.2, true, false, true).timeout
	print("[零件] %-10s 脚本 %.1f 最长帧 %d" % [what, float(b - a) / 1000.0, _max / 1000])


func _parts() -> void:
	var at: Vector3 = _p.global_position + Vector3(1.5, 0.8, 0.0)
	for r: int in range(2):
		await _one("空", func() -> void: pass)
		await _one("地印", func() -> void: FX.spawn_debris_mark(at, Vector2(1, 1)))
		await _one("碎块", func() -> void: FX.spawn_debris(at, Debris3D.Kind.WOOD_PLANK, Vector3(0.6, 0.06, 0.2), Palette.WOOD, Vector3.UP * 3.0, Vector3.ONE))
		await _one("书", func() -> void: FX.spawn_debris(at, Debris3D.Kind.BOOK, Vector3(0.1, 0.3, 0.2), Palette.WOOD, Vector3.UP * 3.0, Vector3.ONE))
		await _one("灰尘", func() -> void: FX.spawn_dust(at, Vector3.RIGHT, 8))
		await _one("火花", func() -> void: FX.spawn_sparks(at, Vector3.RIGHT, 8))
		await _one("飘字小", func() -> void: FX.spawn_popup(at, "-3"))
		await _one("飘字大", func() -> void: FX.spawn_popup(at, "大满贯!", true))
		await _one("奖励", func() -> void: FX.register_hit_reward(5, at, true, false))
		await _one("声音", func() -> void: SFX.play("break_wood"))
		await _one("碎卡", func() -> void: FX.spawn_card_shard(at, 1, Vector3.UP * 3.0))
		await _one("补给", func() -> void: FX.spawn_pickup_item(at, 0, Vector3.UP * 3.0))
		await _one("砸地", func() -> void: FX.spawn_p5_slam(at))
		await _one("命中", func() -> void: HitFeel.burst(at, Vector3.RIGHT, 2))
		await _one("空挥", func() -> void: _p._execute_melee_weapon("bat", 1, false))

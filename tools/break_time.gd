extends Node
## 计时：把“砸碎一件家具”拆成一步一步，各花多少毫秒。跑法：res://tools/break_time.tscn -- --stage --world=neon --god --hero3d --no-fate --phone
var _w: Node
var _p: Player


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://title/title.tscn")
	get_tree().create_timer(60.0, true, false, true).timeout.connect(func() -> void: get_tree().quit(9))
	for i: int in range(60):
		await get_tree().create_timer(0.25, true, false, true).timeout
		_w = get_tree().current_scene
		if _w != null and _w.get("player") is Player:
			break
	await get_tree().create_timer(4.5, true, false, true).timeout
	get_tree().paused = false
	_p = _w.get("player")
	var at: Vector3 = _p.global_position + Vector3(2, 0.5, 0)
	var steps: Dictionary = {
		"残骸印": func() -> void: FX.spawn_debris_mark(at, Vector2(1, 1)),
		"音效": func() -> void: SFX.play("wood_break"),
		"定格": func() -> void: FX.trigger_hitstop(0.05),
		"噪音": func() -> void: RunState.emit_noise(8.0, at),
		"碎卡": func() -> void: FX.spawn_card_shard(at, 3, Vector3.UP),
		"赏金": func() -> void: FX.register_hit_reward(15, at, true, false),
		"记账": func() -> void: RunState.record_item_broken(false, at),
		"飘字": func() -> void: FX.spawn_popup(at, "试试", false),
		"碎块8": func() -> void:
			for i: int in range(8): FX.spawn_debris(at, 0, Vector3(0.1, 0.1, 0.6), Color.BROWN, Vector3.UP, Vector3.ONE),
	}
	for k: String in steps:
		var s: String = ""
		for i: int in range(5):
			var t0: int = Time.get_ticks_usec()
			(steps[k] as Callable).call()
			s += "%.1f " % ((Time.get_ticks_usec() - t0) / 1000.0)
			await get_tree().create_timer(0.25, true, false, true).timeout
		print("[计时] %s %s" % [k, s])
	var seen: Dictionary = {}
	for b: Node in get_tree().get_nodes_in_group("breakables"):
		if not (b is Breakable) or (b as Breakable).is_broken() or int(seen.get(b.mat_type, 0)) >= 3:
			continue
		seen[b.mat_type] = int(seen.get(b.mat_type, 0)) + 1
		var d: float = b.global_position.distance_to(_p.global_position)
		var t0: int = Time.get_ticks_usec()
		b.call("_on_material_break", Vector3.RIGHT, b.global_position)
		var t1: int = Time.get_ticks_usec()
		b.call("_break", Vector3.RIGHT, b.global_position)
		print("[计时] 整件 %s 碎块 %.1f 全套 %.1f（离玩家 %.0f 米）" % [BreakableMaterials.Type.keys()[b.mat_type], (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0, d])
		await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit()

extends Node
## 实测「不会被弄到墙外面」：靠边的楼塌了、招式追出去、掉落物飞出去，都得留在画里。
## 用法：WIN=1 res://tools/wall_check.tscn -- --stage --world=ukiyo --stage-index=1 --no-fate --god

var _bad: int = 0
var _n: int = 0


func _ready() -> void:
	_move.call_deferred()


func _move() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.current_scene = null
	tree.root.add_child(self)
	tree.change_scene_to_file("res://scenes/main.tscn")
	await _wait(3.0)
	var w: Node = tree.current_scene
	var p: Player = tree.get_first_node_in_group(&"player") as Player
	var life: BuildingLifecycle = w.get("_building_lifecycle") as BuildingLifecycle
	p.max_hp = 9999
	p.hp = 9999
	# 一、站在靠边的屋里，楼塌了
	var hx: float = StageLayout.HALF_W
	var hz: float = StageLayout.HALF_D
	var done: int = 0
	for id: String in life.get_building_ids():
		var e: Dictionary = life.get_building_entry(id)
		var wb: Rect2 = e["world_bounds"]
		var gaps: Array = [[hx - wb.end.x, Vector2(1, 0)], [hx + wb.position.x, Vector2(-1, 0)], [hz - wb.end.y, Vector2(0, 1)], [hz + wb.position.y, Vector2(0, -1)]]
		gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		if float(gaps[0][0]) > 3.0 or done >= 4:
			continue
		done += 1
		var d: Vector2 = gaps[0][1]
		var c: Vector2 = wb.get_center()
		var at := c + d * (wb.size * 0.5 - Vector2(0.7, 0.7))
		p.global_position = Vector3(at.x, 0.1, at.y)
		p.velocity = Vector3.ZERO
		await _wait(0.1)
		p.global_position = Vector3(at.x, 0.1, at.y)
		life._trigger_collapse_impact(e)
		await _wait(0.5)
		await _check("楼塌弹出 %s 离画框 %.1f 米" % [e["name"], gaps[0][0]], p)
	# 二、被什么东西送到墙外
	for at: Vector3 in [Vector3(hx + 1.4, 0, 3), Vector3(-hx - 0.4, 0, -4), Vector3(5, 0, hz + 1.2), Vector3(-9, 0, -hz - 3.0), Vector3(hx + 6.0, 4.0, hz + 6.0)]:
		p.global_position = at
		p.velocity = Vector3.ZERO
		await _wake()
		p.global_position = at
		await _wait(0.3)
		await _check("人在墙外 %s" % at, p)
	await _wake()
	# 三、站在墙边正常走动不该被挪
	p.global_position = Vector3(0, 0.05, 6)
	await _wait(0.2)
	var was: Vector3 = p.global_position
	await _wait(0.5)
	_ok("画里站着不动不会被挪", was.distance_to(p.global_position) < 0.05)
	# 四、钱飞出去
	for at: Vector3 in [Vector3(hx + 4.0, 1.0, 3), Vector3(-hx - 0.5, 1.0, -4), Vector3(5, 1.0, hz + 3.0)]:
		var it := PickupItem.new()
		w.add_child(it)
		it.global_position = at
		it.setup(0, Vector3.ZERO, 50)
		await _wake()
		await _wait(0.5)
		if not is_instance_valid(it):
			_ok("掉到墙外的钱还在", false)
			continue
		var q: Vector3 = it.global_position
		_ok("掉到墙外的钱回到画里", absf(q.x) < hx and absf(q.z) < hz and q.y > -0.5, str(q))
		it.queue_free()
	print("[边界检查] 共 %d 项，失败 %d 项" % [_n, _bad])
	tree.quit()


## 选卡、暂停会让整个游戏停住，测出来的“走不动”就是假的
func _wake() -> void:
	for i: int in range(30):
		if not RunState.build.is_choice_open():
			break
		_hold(KEY_1, true)
		await _wait(0.06)
		_hold(KEY_1, false)
		await _wait(0.25)
	if get_tree().paused:
		_ok("游戏没有被暂停", false)
		get_tree().paused = false


func _check(what: String, p: Player) -> void:
	await _wake()
	var q: Vector3 = p.global_position
	var inside: bool = absf(q.x) < StageLayout.HALF_W and absf(q.z) < StageLayout.HALF_D
	var best: float = 0.0
	for k: Key in [KEY_W, KEY_D, KEY_S, KEY_A]:
		var a: Vector3 = p.global_position
		_hold(k, true)
		await _wait(0.25)
		_hold(k, false)
		best = maxf(best, Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length())
	var r: Vector3 = p.global_position
	inside = inside and absf(r.x) < StageLayout.HALF_W and absf(r.z) < StageLayout.HALF_D
	_ok(what, inside and best > 0.8 and r.y > -0.5, "落在 (%.1f, %.1f)，能走 %.1f 米" % [q.x, q.z, best])


func _hold(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)


func _ok(what: String, good: bool, more: String = "") -> void:
	_n += 1
	if not good:
		_bad += 1
	print("[边界检查] %s %s %s" % ["通过" if good else "失败", what, more])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

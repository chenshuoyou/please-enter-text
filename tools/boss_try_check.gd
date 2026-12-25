extends Node
## 自检：真的按键盘把「试打老 Boss」走一遍。--out=前缀 时顺手拍下输、赢两个面板。

var _bad: int = 0
var _out: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): _out = a.trim_prefix("--out=")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go.call_deferred()


func _ok(what: String, good: bool) -> void:
	print("[试打自检] %s %s" % ["通过" if good else "失败", what])
	if not good: _bad += 1


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func _click(menu: Control, id: String) -> void:
	var at: Vector2 = (menu.call("_spots")[id] as Rect2).get_center() + (menu.call("_off") as Vector2)
	for down: bool in [true, false]:
		if not is_instance_valid(menu) or not menu.is_inside_tree(): return # 点了开打，选单已经换走
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = menu.get_viewport().get_screen_transform() * at
		e.global_position = e.position
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _until(what: String, f: Callable, sec: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call(): 
			_ok(what, true)
			return true
		await get_tree().process_frame
	_ok(what, false)
	print("  现场：scene=%s active=%s hud=%s paused=%s ts=%s boss=%s" % [_scene(), BossTry.active, _hud(), get_tree().paused, Engine.time_scale, _hud()._boss if _hud() != null else null])
	await _shot("fail")
	return false


func _scene() -> String:
	return get_tree().current_scene.scene_file_path if get_tree().current_scene != null else ""


func _hud() -> BossTryHud:
	return get_tree().root.find_children("*", "BossTryHud", true, false).pop_back() as BossTryHud


func _fighting() -> bool:
	return _scene().ends_with("main.tscn") and _hud() != null and is_instance_valid(_hud()._boss)


func _shot(n: String) -> void:
	if _out == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [_out, n], 0.9)


func _go() -> void:
	var bank: int = RunState.banked_total
	get_parent().remove_child(self)
	get_tree_root().add_child(self)
	BossTry.pick = 0
	get_tree().change_scene_to_file(BossTry.MENU)
	await _wait(0.6)
	var menu: Control = get_tree().current_scene as Control
	await _click(menu, "hero")
	_ok("鼠标关掉主角立体", not BossTry.hero)
	await _click(menu, "hero")
	_ok("鼠标再打开主角立体", BossTry.hero)
	await _click(menu, "boss4")
	_ok("鼠标点冰茶哥", BossTry.pick == 4)
	await _click(menu, "boss0")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_ok("方向键选到浣大侠", BossTry.pick == 2)
	await _key(KEY_RIGHT)
	_ok("右键选到第二阶段", BossTry.from_phase == 2)
	await _click(menu, "go")
	if not await _until("鼠标点开打，Boss 出场", _fighting, 14.0): return _end()
	await _until("直接跳到第二阶段", func() -> bool: return is_instance_valid(_hud()) and is_instance_valid(_hud()._boss) and int(_hud()._boss.get("phase")) == 2, 8.0)
	await _until("提示条写出当前招式", func() -> bool: return _hud()._plate_name != "", 10.0)
	_hud()._player.hp = 20
	await _wait(0.2)
	_ok("练习模式自动回满血", _hud()._player.hp == _hud()._player.max_hp)
	var old: BossTryHud = _hud()
	await _key(KEY_R)
	await _until("R 重打，还是这个 Boss", func() -> bool: return _hud() != null and _hud() != old and _fighting(), 14.0)
	BossTry.easy = false
	await _until("提示条又出现", func() -> bool: return _hud()._plate_name != "", 10.0)
	_hud()._last_hit = [_hud()._plate_name, _hud()._plate]
	RunState.cash_on_hand = 500
	RunState.end_run()
	await _until("倒下后弹出面板", func() -> bool: return _hud()._over == "lose", 3.0)
	await _wait(1.8)
	await _shot("lose")
	await _key(KEY_N)
	await _until("N 换下一个：对半哥", func() -> bool: return BossTry.pick == 3 and _fighting(), 16.0)
	await _wait(3.0)
	var b: Node3D = _hud()._boss
	b.set("hp", 1)
	for i: int in range(40):
		if not is_instance_valid(b) or _hud()._over != "": break
		b.call("take_damage", 5000, Vector3.RIGHT, b.global_position)
		await _wait(0.25)
	await _until("打赢后弹出面板", func() -> bool: return _hud()._over == "win", 10.0)
	await _wait(1.8)
	await _shot("win")
	await _key(KEY_T)
	await _wait(0.6)
	_ok("T 回到选单", _scene() == BossTry.MENU)
	_ok("回选单后试打状态关掉", not BossTry.active)
	_ok("存款没有变", RunState.banked_total == bank)
	_end()


func get_tree_root() -> Window:
	return Engine.get_main_loop().root


func _end() -> void:
	print("[试打自检] 结束，失败 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)

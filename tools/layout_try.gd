extends Node
## 试「摆按键」：假手指从封面设置点进去，拖、放大、恢复默认、存盘重读；再进一局看挪过的按键还灵不灵，暂停菜单里也能打开。
## 跑法：res://tools/layout_try.tscn -- --touch --phone --no-fate [--shot=文件夹]

var _dir: String = ""
var _bad: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): _dir = a.trim_prefix("--shot=")
	_go.call_deferred()


func _go() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_tree().create_timer(75.0, true, false, true).timeout.connect(func() -> void: get_tree().quit(9))
	Input.emulate_touch_from_mouse = false
	TouchLayout.reset() # 上次没跑完会留下挪过的摆法
	TitleScreen.stay = true
	get_tree().change_scene_to_file(TitleScreen.SELF)
	await _wait(3.0)
	var t := get_tree().current_scene as TitleScreen
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "set"))
	t._press()
	await _wait(0.6)
	var was: bool = GameSettings.sharp
	await _tap(t._switch_rect(0).get_center())
	await _tap(t._switch_rect(0).get_center())
	_ask("清晰：连点两下「开」还是开", GameSettings.sharp)
	await _tap(t._switch_rect(1).get_center())
	await _tap(t._switch_rect(1).get_center())
	_ask("清晰：连点两下「关」还是关", not GameSettings.sharp)
	GameSettings.set_sharp(was)
	_shot("1_设置")
	await _tap(t._row_rect(4).get_center())
	var ed := t._panel as TouchEditor
	_ask("设置里点得开", ed != null)
	await _wait(0.5)
	_shot("2_默认")
	var vp: Vector2 = ed.size
	var old: Vector2 = TouchLayout.spot("attack", vp)
	await _pull(old + Vector2(20, 10), old + Vector2(-180, -90))
	_ask("拖着走，手指按偏了也不跳", TouchLayout.spot("attack", vp).distance_to(old + Vector2(-200, -100)) < 2.0, TouchLayout.spot("attack", vp) - old)
	await _pull(TouchLayout.spot("skill2", vp), vp + Vector2(300, 300))
	var s2: Vector2 = TouchLayout.spot("skill2", vp)
	_ask("拖不出屏幕", s2.x <= vp.x - 49.0 and s2.y <= vp.y - 49.0, s2)
	for i: int in range(3): await _tap(ed.knob("#big").get_center())
	_ask("放大三下", is_equal_approx(TouchLayout.zoom("skill2"), 1.3), TouchLayout.zoom("skill2"))
	_ask("放大以后还在屏幕里", TouchLayout.spot("skill2", vp).x + TouchLayout.radius("skill2") <= vp.x + 0.5)
	for i: int in range(20): await _tap(ed.knob("#big").get_center(), 0.02)
	_ask("大小有上限", TouchLayout.zoom("skill2") <= TouchLayout.BIG + 0.01)
	await _pull(TouchLayout.spot("dash", vp), TouchLayout.spot("throw", vp) + Vector2(8, 8))
	await _wait(0.1)
	_shot("3_叠住提示")
	# 左右手对调：摇杆放右边，攻击和冲刺放左边
	await _pull(TouchLayout.spot("skill2", vp), Vector2(vp.x - 90, 330))
	await _pull(TouchLayout.spot("stick", vp), Vector2(vp.x - 300, vp.y - 200))
	await _pull(TouchLayout.spot("attack", vp), Vector2(250, vp.y - 260))
	await _pull(TouchLayout.spot("dash", vp), Vector2(400, vp.y - 330))
	await _pull(TouchLayout.spot("throw", vp), Vector2(120, vp.y - 370))
	await _wait(0.2)
	_shot("4_左手版")
	var keep: Dictionary = TouchLayout.now.duplicate()
	await _tap(ed.knob("#close").get_center())
	await _wait(0.5)
	_ask("点好了就关掉", t._panel == null)
	TouchLayout.now.clear()
	GameSettings.load_settings()
	_ask("存进文件，重开还在", TouchLayout.now.size() == keep.size() and TouchLayout.spot("attack", vp).distance_to(Vector2(250, vp.y - 260)) < 2.0, TouchLayout.now.size())
	# 进一局
	TitleScreen.stay = false
	get_tree().change_scene_to_file("res://title/title.tscn")
	var w: Node = null
	for i: int in range(60):
		await _wait(0.25)
		w = get_tree().current_scene
		if w != null and w.get("player") is Player: break
	await _wait(4.5)
	if get_tree().paused:
		await _tap(vp * 0.5 + Vector2(0, 152)) # 生日稍后再说
		await _wait(3.5)
	var p: Player = w.get("player")
	_shot("5_局内左手版")
	_finger(1, Vector2(250, vp.y - 260), true)
	await _wait(0.3)
	_ask("新位置按攻击有用", Keys.down("attack"))
	_shot("6_攻击")
	_finger(1, Vector2(250, vp.y - 260), false)
	await _wait(0.1)
	_finger(1, vp - Vector2(138, 196), true) # 原来的攻击位置，现在是摇杆那半边
	await _wait(0.2)
	_ask("老位置不再是攻击", not Keys.down("attack"))
	_finger(1, vp - Vector2(138, 196), false)
	var a: Vector3 = p.global_position
	_finger(0, vp - Vector2(300, 200), true)
	_slide(0, vp - Vector2(390, 200))
	await _wait(0.9)
	_ask("右边的摇杆往左走", p.global_position.x - a.x < -1.0, p.global_position.x - a.x)
	_finger(0, vp - Vector2(390, 200), false)
	await _wait(0.2)
	if not get_tree().paused:
		_finger(3, TouchLayout.spot("pause", vp), true)
		_finger(3, TouchLayout.spot("pause", vp), false)
		await _wait(0.8)
	var menu: Node = get_tree().root.find_child("KeysEntryButton", true, false)
	_ask("暂停菜单里有入口", menu is Button and get_tree().paused)
	_shot("6_暂停菜单")
	(menu as Button).pressed.emit()
	await _wait(0.6)
	var e2: Node = null
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		if n is TouchEditor: e2 = n
	_ask("暂停菜单里打得开", e2 != null)
	_shot("7_局内摆按键")
	await _tap((e2 as TouchEditor).knob("#reset").get_center())
	_ask("恢复默认先问一句", not TouchLayout.now.is_empty())
	await _tap((e2 as TouchEditor).knob("#reset").get_center())
	_ask("再点就恢复", TouchLayout.now.is_empty())
	Keys.press_esc()
	await _wait(0.6)
	_ask("返回键只关这一页，不会跳回游戏", not is_instance_valid(e2) and get_tree().paused)
	print("[摆按键] 完，坏 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _ask(what: String, ok: bool, more: Variant = "") -> void:
	if not ok: _bad += 1
	print("[摆按键] %s %s %s" % ["好" if ok else "坏", what, more])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _real(p)
	e.pressed = down
	Input.parse_input_event(e) # 系统会顺带变出鼠标事件，和真手机一样


func _slide(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _real(p)
	Input.parse_input_event(e)


func _real(p: Vector2) -> Vector2:
	return get_window().get_final_transform() * p


func _tap(p: Vector2, gap: float = 0.12) -> void:
	_finger(0, p, true)
	await _wait(0.04)
	_finger(0, p, false)
	await _wait(gap)


func _pull(a: Vector2, b: Vector2) -> void:
	_finger(0, a, true)
	await _wait(0.05)
	for i: int in range(1, 7):
		_slide(0, a.lerp(b, i / 6.0))
		await _wait(0.02)
	_finger(0, b, false)
	await _wait(0.08)


func _shot(n: String) -> void:
	if _dir != "" and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_dir, n], 0.88)

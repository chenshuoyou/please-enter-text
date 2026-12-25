extends Node
## 手机触屏自动试：假手指推摇杆、按按钮，看角色有没有照做，顺手截图。
## 跑法：res://tools/touch_try.tscn -- --touch --stage --world=real --god [--shot=文件夹]

var _w: Node
var _p: Player
var _dir: String = ""
var _bad: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): _dir = a.trim_prefix("--shot=")
	_go.call_deferred()


func _go() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null # 不然换场景会把自己也删掉
	get_tree().change_scene_to_file("res://title/title.tscn")
	get_tree().create_timer(70.0, true, false, true).timeout.connect(func() -> void: get_tree().quit(9))
	if OS.get_cmdline_user_args().has("--title"): # 只看主界面在手机屏幕上的样子
		await _wait(20.0) # 先放引擎标志，后台还在读主场景，太早退出会冒一串读不到图的假报错
		_shot("主界面")
		get_tree().quit()
		return
	for i: int in range(60): # 等标题自己跳进游戏
		await _wait(0.25)
		_w = get_tree().current_scene
		if _w != null and _w.get("player") is Player:
			break
	await _wait(4.5)
	if get_tree().paused: # 头一次玩会问生日，按返回跳过
		_shot("0_开头弹窗")
		await _press(get_viewport().get_visible_rect().size * 0.5 + Vector2(0, 152)) # 稍后再说
		await _wait(4.0)
		_ask("手指能点菜单", not get_tree().paused)
	_p = _w.get("player")
	var pad: CanvasLayer = Keys.pad
	_ask("按钮层出来了", pad != null and pad.visible)
	_shot("1_站着")
	var vp: Vector2 = get_viewport().get_visible_rect().size
	print("[触屏] 画面 %s" % vp)
	# 摇杆
	var a: Vector3 = _p.global_position
	_tap(0, Vector2(240, 430), true)
	_drag(0, Vector2(330, 430))
	await _wait(0.3)
	_ask("推摇杆不会误当成攻击", not Keys.down("attack"))
	await _wait(0.7)
	_ask("摇杆往右走", _p.global_position.x - a.x > 1.5)
	a = _p.global_position
	_drag(0, Vector2(240, 330))
	await _wait(0.8)
	_ask("摇杆往上走", _p.global_position.z - a.z < -1.0)
	# 边走边打
	var at: Vector2 = vp - Vector2(138, 196)
	_tap(1, at, true)
	await _wait(0.4)
	_ask("按住攻击", Keys.down("attack"))
	_shot("2_边走边打")
	_drag(1, at + Vector2(-90, 0))
	await _wait(0.3)
	_ask("拖着攻击键能手动瞄左边", _p.get_aim_dir().x < -0.8)
	_shot("3_手动瞄")
	_tap(1, at, false)
	_tap(0, Vector2(240, 330), false)
	await _wait(0.6)
	_ask("松手就停", Vector2(_p.velocity.x, _p.velocity.z).length() < 1.0 and not Keys.down("attack"))
	# 冲刺、扔弹、放雷
	var n0: int = _p.get_dash_charges()
	await _press(vp - Vector2(282, 92))
	_ask("冲刺", _p.get_dash_charges() < n0 or _p.is_dashing())
	await _wait(0.8)
	var b0: int = _p.bomb_count
	await _press(vp - Vector2(296, 222))
	await _wait(0.4)
	_ask("扔弹", _p.bomb_count < b0)
	_shot("4_扔弹")
	await _wait(1.5)
	# 招式
	RunState.build.skill_slots = ["palm", "slam"] as Array[String]
	RunState.build.skills_changed.emit()
	await _wait(0.4)
	_shot("5_招式按钮")
	await _press(vp - Vector2(226, 336))
	await _wait(0.3)
	_ask("招式一放出来了", _p.get_skill_runner().get_cooldown_remaining(0) > 0.0 or _p.get_skill_runner().is_skill_active())
	_shot("6_放招")
	await _wait(3.0)
	# 开车
	var car: Breakable = null
	for c: Node in get_tree().get_nodes_in_group(&"breakables"):
		if c is Breakable and (c as Breakable).is_drivable_car() and (car == null or (c as Node3D).global_position.distance_to(_p.global_position) < car.global_position.distance_to(_p.global_position)):
			car = c
	if car != null:
		_p.global_position = car.global_position + Vector3(0, 0, 1.6)
		await _wait(0.8)
		_shot("7_车边")
		await _press(vp - Vector2(412, 178))
		await _wait(0.4)
		_ask("上车", _p.is_driving())
		_tap(0, Vector2(240, 430), true)
		_drag(0, Vector2(330, 430))
		a = _p.global_position
		await _wait(1.6)
		_ask("摇杆能开车", _p.global_position.distance_to(a) > 2.0)
		_shot("8_开车")
		_tap(0, Vector2(330, 430), false)
	# 可能正好升级了：用手指挑一张
	if get_tree().paused:
		await _wait(1.8) # 牌还在发的时候点不中
		_shot("9_选牌")
		await _press(vp * 0.5 + Vector2(-10, 60))
		await _wait(2.5)
		_ask("手指能选牌", not get_tree().paused)
	# 暂停
	_tap(3, Vector2(vp.x - 44, 212), true)
	_tap(3, Vector2(vp.x - 44, 212), false)
	await _wait(0.8)
	_ask("暂停，按钮收起来", get_tree().paused and not pad.visible)
	_shot("9_暂停")
	Keys.press_esc()
	await _wait(0.6)
	_ask("返回键回到游戏", not get_tree().paused and pad.visible)
	print("[触屏] 完，坏 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _ask(what: String, ok: bool) -> void:
	if not ok: _bad += 1
	print("[触屏] %s %s" % ["好" if ok else "坏", what])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _tap(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_window().get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_window().get_final_transform() * p
	Input.parse_input_event(e)


func _press(p: Vector2) -> void:
	_tap(2, p, true)
	await _wait(0.12)
	_tap(2, p, false)


func _shot(n: String) -> void:
	if _dir != "" and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_dir, n], 0.85)

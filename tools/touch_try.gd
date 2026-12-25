extends Node
## 手机触屏自动试：假手指推摇杆、按按钮，看角色有没有照做，顺手截图。
## 跑法：res://tools/touch_try.tscn -- --touch --stage --world=real --god [--shot=文件夹]；再加 --pull 就改测拖着放招和选画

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
	get_tree().create_timer(110.0, true, false, true).timeout.connect(func() -> void: get_tree().quit(9))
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
	# 头一次玩会问生日，接着发开局的命运牌，都点掉才算开始
	var flow: Array[Node] = get_tree().root.find_children("*", "StageFlow", true, false)
	for i: int in range(24):
		await _wait(1.0)
		if not get_tree().paused and (flow.is_empty() or not (flow[0].get("_fate_due") or flow[0].get("_fate_open"))):
			break
		if get_tree().paused:
			_shot("0_开头弹窗")
			await _wait(1.5)
			var ask: bool = get_tree().root.find_children("*", "Button", true, false).any(func(n: Node) -> bool: return (n as Button).text == "稍后再说" and (n as Button).is_visible_in_tree())
			await _press(get_viewport().get_visible_rect().size * 0.5 + Vector2(0, 152 if ask else 0))
	_ask("手指能点菜单", not get_tree().paused)
	_p = _w.get("player")
	var pad: CanvasLayer = Keys.pad
	_ask("按钮层出来了", pad != null and pad.visible)
	_shot("1_站着")
	var vp: Vector2 = get_viewport().get_visible_rect().size
	print("[触屏] 画面 %s" % vp)
	if OS.get_cmdline_user_args().has("--pull"): # 拖着放招和选画单独跑，跟别的项分两边同时测
		await _pulls(vp)
		await _pick(vp)
		_end()
		return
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
	await _clear()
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
		var swap: bool = get_tree().root.find_children("*", "Button", true, false).any(func(n: Node) -> bool: return (n as Button).text.contains("放弃（") and (n as Button).is_visible_in_tree())
		_ask("手指能选牌", not get_tree().paused or swap) # 招式满了会接着问换掉哪个
	await _clear()
	# 暂停
	_tap(3, Vector2(vp.x - 44, 212), true)
	_tap(3, Vector2(vp.x - 44, 212), false)
	await _wait(0.8)
	_ask("暂停，按钮收起来", get_tree().paused and not pad.visible)
	_shot("9_暂停")
	Keys.press_esc()
	await _wait(0.6)
	_shot("9_返回")
	var lv: bool = get_tree().root.find_children("*", "ItemChoiceUI", true, false).any(func(n: Node) -> bool: return n.get("visible"))
	_ask("返回键回到游戏", lv or (not get_tree().paused and pad.visible)) # 正好升级弹牌也算回来了
	_end()


func _end() -> void:
	print("[触屏] 完，坏 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


## 按住招式往外拖：地上画范围，松手朝那边放；拖到叉上不放；点一下还是自动瞄
func _pulls(vp: Vector2) -> void:
	var at: Vector2 = vp - Vector2(226, 336)
	var sr: SkillRunner = _p.get_skill_runner()
	var todo: Array[String] = ["roar", "palm取消", "palm", "atata", "slam", "falcon", "fadeaway", "dunk", "kick", "dimension_slash"]
	var again: int = 3
	while not todo.is_empty():
		var sid: String = todo.pop_front()
		var full: String = sid
		var quit: bool = sid.ends_with("取消")
		sid = sid.trim_suffix("取消")
		RunState.build.skill_slots = [sid, "slam"] as Array[String]
		RunState.build.skills_changed.emit()
		for i: int in range(60): # 等上一招放完
			if not sr.is_skill_active():
				break
			await _wait(0.1)
		await _clear()
		sr.set("_cooldowns", [0.0, 0.0] as Array[float])
		_tap(1, at, true)
		for k: int in range(1, 5):
			_drag(1, at + Vector2(-26, -7) * k)
			await _wait(0.03)
		await _wait(0.15)
		if get_tree().paused and again > 0: # 正好升级弹牌，拖到一半被打断是对的；点掉牌重来
			again -= 1
			_tap(1, at, false)
			todo.push_front(full)
			continue
		_ask("%s 拖着还没放" % sid, not sr.is_skill_active() and sr.get_cooldown_remaining(0) <= 0.0)
		_shot("拖_%s" % sid)
		if quit: # 拖到叉上
			_drag(1, Vector2(vp.x - 150, 104))
			await _wait(0.1)
			_shot("拖_取消")
			_tap(1, Vector2(vp.x - 150, 104), false)
			await _wait(0.3)
			_ask("拖到叉上松手不放", sr.get_cooldown_remaining(0) <= 0.0 and not Keys.held.has("skill1"))
			continue
		var cut: bool = get_tree().paused
		_tap(1, at + Vector2(-104, -28), false)
		await _wait(0.07)
		if cut and again > 0:
			again -= 1
			todo.push_front(full)
			continue
		_ask("%s 松手朝左放" % sid, sr.get_cooldown_remaining(0) > 0.0 and (_p.get_aim_dir().x < -0.9 or sid == "dimension_slash"))
		await _wait(0.25)
		_shot("放_%s" % sid)
	for i: int in range(60):
		if not sr.is_skill_active():
			break
		await _wait(0.1)
	await _wait(0.6)
	await _clear()
	_ask("放完恢复自动瞄准", not Keys.pad.call("is_aimed") and not Keys.held.has("skill1"))
	sr.set("_cooldowns", [0.0, 0.0] as Array[float])
	_tap(1, at, true) # 点得飞快，按下松开在同一帧
	_tap(1, at, false)
	await _wait(0.2)
	_ask("点得飞快也放得出来", sr.get_cooldown_remaining(0) > 0.0)
	await _wait(2.5)
	await _clear()


## 放招砸东西会升级，弹出来的牌点掉
func _clear() -> void:
	for i: int in range(6):
		if not get_tree().paused:
			return
		await _wait(1.8)
		_shot("弹窗%d" % i)
		var no: Array[Node] = get_tree().root.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return (n as Button).text.contains("放弃（") and (n as Button).is_visible_in_tree())
		await _press(get_viewport().get_visible_rect().size * 0.5 if no.is_empty() else (no[0] as Button).get_global_rect().get_center())
		await _wait(1.6)


## 选画：左手还按着摇杆，右手点画中间的空当
func _pick(vp: Vector2) -> void:
	for kase: int in range(5):
		var far: bool = kase == 1
		var got: Array = []
		var lay := CanvasLayer.new()
		lay.layer = 50
		get_tree().root.add_child(lay)
		_tap(0, Vector2(240, 430), true)
		await _wait(0.2)
		if kase == 2: # 手指还按着，窗口闪了一下焦点（来了条通知之类）
			Keys.pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		get_tree().paused = true
		var pp := StageHud.PickPanel.new()
		lay.add_child(pp)
		pp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var offers: Array[Dictionary] = []
		for w: String in ["ink", "film"]:
			offers.append({"world": w, "cursed": false, "kind": "fight", "reward": "card"})
		pp.setup(offers, func(o: Dictionary) -> void: got.append(o["world"]))
		if kase == 3: # 打完 Boss 的慢动作还没过去
			FX.set_time_scale_override(true, 0.1)
		await _wait(0.32 if kase == 4 else 1.0)
		_shot("选画")
		var to := Vector2(vp.x * 0.5 + (190.0 if not far else 20.0), 300.0 if not far else vp.y - 60.0)
		_tap(2, to, true)
		await _wait(0.1)
		_tap(2, to, false)
		await _wait(1.2)
		_ask("选画%s" % ["，左手没离开摇杆也点得中", "点两幅中间偏下的空当也算", "，中途闪了下焦点也点得中", "，慢动作里也点得中", "，画刚落下来就点也算"][kase], got == ["film"])
		_tap(0, Vector2(240, 430), false)
		lay.queue_free()
		FX.force_restore_time_scale()
		get_tree().paused = false
		await _wait(0.4)


func _ask(what: String, ok: bool) -> void:
	if not ok: _bad += 1
	print("[触屏] %s %s" % ["好" if ok else "坏", what])
	if not ok and is_instance_valid(_p):
		var sr: SkillRunner = _p.get_skill_runner()
		var ui: Array = get_tree().root.find_children("*", "ItemChoiceUI", true, false).map(func(n: Node) -> Array: return [n.get("visible"), n.get("_replace_open"), n.get("_stage_3d").get("_mode") if n.get("_stage_3d") != null else -1])
		print("[触屏] 当时：暂停=%s 选牌界面=%s 冷却=%.1f 放招中=%s 能放=%s 朝向=%s 被抓=%s 麻=%.2f 晕=%.2f 按着=%s 拖着放=%s 摸鼠标=%s" % [get_tree().paused, ui, sr.get_cooldown_remaining(0), sr.is_skill_active(), sr.can_cast_slot(0), _p.get_aim_dir(), _p.get("_is_caught"), _p.get("_paralyze_timer"), _p.get("_wall_stun_timer"), Keys.held, Keys.pad.call("is_aimed"), Keys.pad.get("_mouse_i")])
		_shot("坏_%s" % what)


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

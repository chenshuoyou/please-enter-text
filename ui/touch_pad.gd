extends CanvasLayer
## 手机触屏操作：左半边浮动摇杆，右下角一圈按钮（位置和大小能自己摆，见 touch_layout.gd）。只在手机上（或命令行带 --touch 试用时）出现，电脑版完全不碰。
## 按钮按下等于对应的键按下，记在 Keys.held 里。瞄准默认自动找最近的敌人，按住攻击键往外拖就改成手动。
## 招式和扔弹是松手才放：点一下自动瞄，按住往外拖自己选方向和远近（地上会画出来，见 skill_aim.gd），拖到叉上松手就不放。

const DEAD := 0.16
const FAR := 9.5 # 自动瞄准找多远的敌人
const FOES: Array[StringName] = [&"police", &"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]
const DEAD_ASK: Array[StringName] = [&"is_dead", &"is_defeated", &"is_destroyed"]
const NEAR_PROP := 3.6 # 没敌人时，手边能砸的东西
const AIMED: Array[String] = ["skill1", "skill2", "throw"] # 能拖着放的
const PULL_DEAD := 22.0 # 手指动这么点还算点一下
const PULL_FULL := 115.0 # 拖这么远就是最远
const QUIT_R := 46.0

var player: Player
var _face: Control
var _fingers: Dictionary = {} # 手指编号 -> "stick" 或按钮编号
var _base: Vector2 = Vector2.ZERO # 摇杆底座
var _knob: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _slow: float = 0.0
var _prey: Node3D
var _prey_t: float = 0.0
var _pull: Dictionary = {} # 正拖着的按钮 -> {"at": 按下的位置, "v": 方向和远近, "t": 按了多久, "quit": 在不在叉上}
var _shot: Dictionary = {} # 刚松手放出去的那一下：{"id", "v", "left"}，招式放完之前都朝这边
var _let: Dictionary = {} # 松了手的按钮 -> 还要当成按着几个物理帧（手机卡的时候点得快会漏掉）
var _mouse_i: int = -1 # 系统拿哪根手指当鼠标
var _tip: int = 2 # 头两次放招提醒能拖


func aim_point(p: Player) -> Vector3:
	if is_aimed():
		return SkillAim.point(p.global_position, _shot["v"], SkillAim.shape(_shot["id"], _sid(_shot["id"])))
	if Keys.drag != Vector2.ZERO:
		return p.global_position + Vector3(Keys.drag.x, 0.0, Keys.drag.y) * 7.0
	return _auto_point(p)


## 这一下是不是拖着放的
func is_aimed() -> bool:
	return not _shot.is_empty()


## 拖的方向上最近的敌人（扑过去的招式用）
func foe_toward(p: Player, dir: Vector3, reach: float) -> Node3D:
	return _near_foe(p, reach, dir)


func _auto_point(p: Player) -> Vector3:
	var now: float = Time.get_ticks_msec() * 0.001
	if now - _prey_t > 0.12 or not is_instance_valid(_prey):
		_prey_t = now
		_prey = _find(p)
	if is_instance_valid(_prey):
		return _prey.global_position
	if Keys.stick.length() > DEAD:
		return p.global_position + Vector3(Keys.stick.x, 0.0, Keys.stick.y).normalized() * 3.0
	return p.global_position + p.get_aim_dir() * 3.0


## dir 不是零就只找那个方向的
func _near_foe(p: Player, reach: float, dir: Vector3 = Vector3.ZERO) -> Node3D:
	var foe: Node3D = null
	var fd: float = reach
	for g: StringName in FOES:
		for n: Node in p.get_tree().get_nodes_in_group(g):
			var e := n as Node3D
			if e == null or e.is_queued_for_deletion() or DEAD_ASK.any(func(m: StringName) -> bool: return e.has_method(m) and bool(e.call(m))):
				continue
			var v := Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z)
			if dir != Vector3.ZERO and (absf(v.angle_to(Vector2(dir.x, dir.z))) > SkillAim.SIDE or (e is Police and (e as Police).state == Police.State.CAUGHT_PILE)):
				continue
			if v.length() < fd:
				fd = v.length()
				foe = e
	return foe


func _find(p: Player) -> Node3D:
	var foe: Node3D = _near_foe(p, FAR)
	if foe != null:
		return foe
	var best: Node3D = null
	var bd: float = NEAR_PROP
	for n: Node in p.get_tree().get_nodes_in_group(&"breakables"):
		var b := n as Breakable
		if b == null or b.is_broken():
			continue
		var d: float = Vector2(b.global_position.x - p.global_position.x, b.global_position.z - p.global_position.z).length()
		if d < bd:
			bd = d
			best = b
	return best


func _ready() -> void:
	Keys.pad = self
	layer = 8 # 盖住局内界面，被选牌、暂停盖住
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("mobile"):
		Input.emulate_touch_from_mouse = true # 电脑上用鼠标试
	get_tree().quit_on_go_back = false
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)
	Keys.let_go()


func _exit_tree() -> void:
	Keys.let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Keys.press_esc()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_drop_all() # _mouse_i 不能动：系统那边没清，清了两边就对不上，右手又点不中了


func _busy() -> bool:
	return get_tree().paused or not is_instance_valid(player) or RunState.run_ended


func _drop_all() -> void:
	_fingers.clear()
	_pull.clear()
	_shot.clear()
	_let.clear()
	Keys.let_go()


func _physics_process(_delta: float) -> void:
	for id: String in _let.keys():
		_let[id] -= 1
		if _let[id] <= 0:
			_let.erase(id)
			Keys.held.erase(id)
			if id == "attack":
				Keys.drag = Vector2.ZERO
	if is_aimed():
		_shot["left"] -= 1
		var sr: SkillRunner = player.get_skill_runner() if is_instance_valid(player) else null
		if _shot["left"] <= 0 and (_shot["id"] == "throw" or sr == null or not sr.is_skill_active()):
			_shot.clear()


func _process(delta: float) -> void:
	_t += delta
	_keep_smooth(delta)
	var off: bool = _busy()
	if off and visible:
		_drop_all()
	visible = not off
	for id: String in _pull:
		_pull[id]["t"] += delta
	if visible:
		_face.queue_redraw()


## 帧数老是上不去，就把三维画面再缩小一点（界面不受影响）。只降不升，免得来回跳
func _keep_smooth(delta: float) -> void:
	if not GameSettings.phone or _t < 6.0 or get_tree().paused:
		return
	_slow = _slow + delta if Engine.get_frames_per_second() < 42.0 else maxf(0.0, _slow - delta)
	if _slow > 2.5 and get_tree().root.scaling_3d_scale > 0.44:
		_slow = 0.0
		get_tree().root.scaling_3d_scale -= 0.08


func _vp() -> Vector2:
	return _face.get_viewport_rect().size


func _spot(id: String) -> Vector2:
	return TouchLayout.spot(id, _vp())


## 这一下算不算要推摇杆：摇杆摆在哪半边，那半边空的地方都行
func _stick_side(p: Vector2) -> bool:
	var w: float = _vp().x
	return p.y > 150.0 and (p.x < w * 0.46 if _spot("stick").x < w * 0.5 else p.x > w * 0.54)


func _shown(id: String) -> bool:
	match id:
		"skill1", "skill2": return _skill(0 if id == "skill1" else 1) != ""
		"car": return player.is_driving() or player.near_car()
		"box": return RunState.build != null and RunState.build.sage_box_available
		"throw", "drop", "dash", "attack": return id == "attack" or not player.is_driving()
	return true


func _sid(id: String) -> String:
	return "" if id == "throw" else _skill(0 if id == "skill1" else 1)


func _skill(i: int) -> String:
	var b: BuildState = RunState.build
	return b.skill_slots[i] if b != null and i < b.skill_slots.size() else ""


func _hit_button(p: Vector2) -> String:
	var got: String = ""
	var best: float = 1.0
	for b: Array in TouchLayout.BTNS:
		if not _shown(b[0]):
			continue
		var k: float = p.distance_to(_spot(b[0])) / (TouchLayout.radius(b[0]) + 16.0) # 手指比画的圈大一点
		if k < best:
			best = k
			got = b[0]
	return got


## 取消用的叉：右上角；按钮要是被挪到那边了，就换到上边中间
func _quit_spot(id: String) -> Vector2:
	var q := Vector2(_vp().x - 150.0, 104.0)
	return q if _spot(id).distance_to(q) > 230.0 else Vector2(_vp().x * 0.5, 104.0)


## 系统只拿第一根手指当鼠标。左手还按着摇杆时弹出选牌、选画，右手怎么点都没反应，这里替它补一下
func _spare_click(e: InputEvent) -> bool:
	var t := e as InputEventScreenTouch
	if t == null:
		return false
	if not t.pressed:
		if t.index == _mouse_i:
			_mouse_i = -1
		return false
	if _mouse_i < 0:
		_mouse_i = t.index
		return false
	return t.index != _mouse_i


func _click(p: Vector2) -> void:
	for on: bool in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = on
		m.position = p
		m.global_position = p
		get_viewport().push_input(m, true)


func _input(e: InputEvent) -> void:
	var spare: bool = _spare_click(e)
	if not visible or _busy():
		if spare:
			_click.call_deferred((e as InputEventScreenTouch).position)
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touch(t.index, t.position)
		else:
			_lift(t.index)
	elif e is InputEventScreenDrag:
		_move((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)


func _touch(i: int, p: Vector2) -> void:
	if p.distance_to(_spot("pause")) < TouchLayout.radius("pause") + 16.0:
		Keys.press_esc()
		return
	var id: String = _hit_button(p)
	if id != "":
		_fingers[i] = id
		if AIMED.has(id):
			_pull[id] = {"at": p, "v": Vector2.ZERO, "t": 0.0, "quit": false}
		else:
			_let.erase(id)
			Keys.held[id] = true
		if OS.has_feature("mobile") and id != "attack":
			Input.vibrate_handheld(12)
	elif _stick_side(p) and not _fingers.values().has("stick"):
		_fingers[i] = "stick"
		var sr: float = TouchLayout.radius("stick")
		_base = p.clamp(Vector2(sr * 0.8, 0.0), _vp() - Vector2(sr * 0.8, sr * 0.7))
		_move(i, p)


func _move(i: int, p: Vector2) -> void:
	var id: String = _fingers.get(i, "")
	if id == "stick":
		var v: Vector2 = p - _base
		var sr: float = TouchLayout.radius("stick")
		if v.length() > sr * 1.25: # 手指滑远了，底座跟着走，反向时不用拖回来
			_base += v - v.limit_length(sr * 1.25)
			v = p - _base
		_knob = v.limit_length(sr)
		var k: float = _knob.length() / sr
		Keys.stick = Vector2.ZERO if k < DEAD else _knob.normalized() * clampf(remap(k, DEAD, 0.72, 0.35, 1.0), 0.35, 1.0)
	elif id == "attack":
		var d: Vector2 = p - _spot("attack")
		Keys.drag = d.normalized() if d.length() > 58.0 * TouchLayout.zoom("attack") else Vector2.ZERO
	elif _pull.has(id):
		var v: Vector2 = p - (_pull[id]["at"] as Vector2)
		_pull[id]["v"] = Vector2.ZERO if v.length() < PULL_DEAD else v.limit_length(PULL_FULL) / PULL_FULL
		_pull[id]["quit"] = p.distance_to(_quit_spot(id)) < QUIT_R + 14.0


func _lift(i: int) -> void:
	var id: String = _fingers.get(i, "")
	_fingers.erase(i)
	if id == "stick":
		Keys.stick = Vector2.ZERO
		_knob = Vector2.ZERO
	elif _pull.has(id):
		var d: Dictionary = _pull[id]
		_pull.erase(id)
		if d["quit"]:
			return
		_shot.clear()
		if d["v"] != Vector2.ZERO:
			_shot = {"id": id, "v": d["v"], "left": 6}
		if id != "throw":
			_tip = 0 if d["v"] != Vector2.ZERO else _tip - 1
		Keys.held[id] = true
		_let[id] = 2
	elif id != "":
		_let[id] = 2


func _paint() -> void:
	var c: Control = _face
	for id: String in _pull:
		_paint_aim(id)
	# 摇杆
	var moving: bool = _fingers.values().has("stick")
	TouchLayout.draw_stick(c, _base if moving else _spot("stick"), _knob if moving else Vector2.ZERO, TouchLayout.radius("stick"), moving)
	for b: Array in TouchLayout.BTNS:
		if _shown(b[0]):
			_paint_button(b)
	TouchLayout.draw_pause(c, _spot("pause"), TouchLayout.radius("pause"))


## 地上的范围；没拖就是自动瞄的那个
func _paint_aim(id: String) -> void:
	var d: Dictionary = _pull[id]
	var v: Vector2 = d["v"]
	if v == Vector2.ZERO and d["t"] < 0.16: # 只是点一下，不闪
		return
	var c: Control = _face
	var quit: bool = d["quit"]
	if _ready_now(id):
		var sh: Dictionary = SkillAim.shape(id, _sid(id))
		var to: Vector3 = SkillAim.point(player.global_position, v, sh) if v != Vector2.ZERO else _auto_point(player)
		if sh["kind"] == "spot": # 自动瞄的敌人太远，也只能落到最远处
			to = player.global_position + (to - player.global_position).limit_length(sh["far"])
		var foe: Node3D = null
		if sh["kind"] == "pick":
			foe = _near_foe(player, sh["r"], to - player.global_position)
		SkillAim.paint(c, player, sh, to, foe, Color(P5Theme.CREAM, 0.35) if quit else P5Theme.CREAM)
	if v != Vector2.ZERO:
		var at: Vector2 = d["at"]
		c.draw_arc(at, PULL_FULL, 0.0, TAU, 48, Color(P5Theme.CREAM, 0.4), 3.0, true)
		c.draw_circle(at + v * PULL_FULL, 26.0, Color(P5Theme.CREAM, 0.55), true, -1.0, true)
		var q: Vector2 = _quit_spot(id)
		TouchLayout.disc(c, q, QUIT_R * (1.12 if quit else 1.0), P5Theme.RED if quit else P5Theme.BLACK)
		for s: float in [1.0, -1.0]:
			c.draw_line(q + Vector2(-15.0, -15.0 * s), q + Vector2(15.0, 15.0 * s), P5Theme.WHITE, 7.0, true)


func _ready_now(id: String) -> bool:
	if id == "throw":
		return player.bomb_count > 0
	var sr: SkillRunner = player.get_skill_runner()
	return sr != null and sr.can_cast_slot(0 if id == "skill1" else 1)


func _paint_button(b: Array) -> void:
	var c: Control = _face
	var id: String = b[0]
	var o: Vector2 = _spot(id)
	var big: float = TouchLayout.zoom(id)
	var down: bool = Keys.held.has(id) or _pull.has(id)
	var r: float = TouchLayout.radius(id) * (0.92 if down else 1.0)
	var main: bool = id == "attack"
	TouchLayout.disc(c, o, r, P5Theme.RED if main or down else P5Theme.BLACK)
	var cool: float = 0.0 # 还要冷却的比例
	var left: float = 0.0
	var pic: Texture2D = null
	var word: String = b[4]
	match id:
		"skill1", "skill2":
			var i: int = 0 if id == "skill1" else 1
			pic = SkillDefs.get_icon(_skill(i))
			var sr: SkillRunner = player.get_skill_runner()
			if sr != null:
				left = sr.get_cooldown_remaining(i)
				cool = left / maxf(sr.get_cooldown_max(i), 0.01)
		"dash":
			if player.get_dash_charges() <= 0:
				cool = 1.0 - player.get_dash_charge_fill_ratio()
		"throw", "drop":
			pic = load("res://ui/kit/bomb_icon.png") if id == "throw" else null
		"car":
			word = "跳车" if player.is_driving() else "上车"
	if pic != null:
		var k: float = (r - 9.0) * 1.36
		if id == "throw":
			c.draw_texture_rect(pic, Rect2(o - Vector2(k, k) * 0.5, Vector2(k, k)), false)
		else: # 招式图是方的，裁成圆的贴满
			var ring := PackedVector2Array()
			var uvs := PackedVector2Array()
			for s: int in range(28):
				var dv := Vector2.RIGHT.rotated(TAU * s / 28.0)
				ring.append(o + dv * (r - 5.0))
				uvs.append(Vector2(0.5, 0.5) + dv * 0.47)
			c.draw_colored_polygon(ring, Color(1, 1, 1, 0.5 if cool > 0.0 else 1.0), uvs, pic)
	else:
		TouchLayout.word(c, word, o, int((46.0 if main else (34.0 if word.length() == 1 else 22.0)) * big), P5Theme.WHITE)
	if cool > 0.0:
		var pts := PackedVector2Array([o])
		for s: int in range(25):
			pts.append(o + Vector2.UP.rotated(-TAU * cool * s / 24.0) * (r - 4.0))
		c.draw_colored_polygon(pts, Color(P5Theme.BLACK, 0.62))
		if left > 0.05:
			TouchLayout.word(c, "%.0f" % ceilf(left), o, int(30.0 * big), P5Theme.CREAM)
	if _tip > 0 and id.begins_with("skill") and cool <= 0.0 and _pull.is_empty():
		TouchLayout.word(c, "按住拖方向", o - Vector2(0.0, r + 18.0), 17, P5Theme.CREAM)
	if main and Keys.drag != Vector2.ZERO: # 手动瞄准：往外指一个尖
		var sd: Vector2 = Keys.drag.orthogonal() * 16.0
		c.draw_colored_polygon(PackedVector2Array([o + Keys.drag * (r + 30.0), o + Keys.drag * (r + 8.0) + sd, o + Keys.drag * (r + 8.0) - sd]), P5Theme.CREAM)


extends CanvasLayer
## 手机触屏操作：左半边浮动摇杆，右下角一圈按钮。只在手机上（或命令行带 --touch 试用时）出现，电脑版完全不碰。
## 按钮按下等于对应的键按下，记在 Keys.held 里。瞄准默认自动找最近的敌人，按住攻击键往外拖就改成手动。

const R_STICK := 92.0
const DEAD := 0.16
# 编号, 离右边, 离下边, 半径, 字
const BTNS: Array = [
	["attack", 138.0, 196.0, 76.0, "砸"], ["dash", 282.0, 92.0, 56.0, "冲"], ["throw", 296.0, 222.0, 48.0, "扔弹"], ["drop", 398.0, 74.0, 42.0, "放雷"],
	["skill1", 226.0, 336.0, 50.0, ""], ["skill2", 96.0, 350.0, 50.0, ""], ["car", 412.0, 178.0, 46.0, "上车"], ["box", 412.0, 292.0, 42.0, "开箱"],
]
const FAR := 9.5 # 自动瞄准找多远的敌人
const FOES: Array[StringName] = [&"police", &"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]
const DEAD_ASK: Array[StringName] = [&"is_dead", &"is_defeated", &"is_destroyed"]
const NEAR_PROP := 3.6 # 没敌人时，手边能砸的东西

var player: Player
var _face: Control
var _fingers: Dictionary = {} # 手指编号 -> "stick" 或按钮编号
var _base: Vector2 = Vector2.ZERO # 摇杆底座
var _knob: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _slow: float = 0.0
var _prey: Node3D
var _prey_t: float = 0.0


func aim_point(p: Player) -> Vector3:
	if Keys.drag != Vector2.ZERO:
		return p.global_position + Vector3(Keys.drag.x, 0.0, Keys.drag.y) * 7.0
	var now: float = Time.get_ticks_msec() * 0.001
	if now - _prey_t > 0.12 or not is_instance_valid(_prey):
		_prey_t = now
		_prey = _find(p)
	if is_instance_valid(_prey):
		return _prey.global_position
	if Keys.stick.length() > DEAD:
		return p.global_position + Vector3(Keys.stick.x, 0.0, Keys.stick.y).normalized() * 3.0
	return p.global_position + p.get_aim_dir() * 3.0


func _find(p: Player) -> Node3D:
	var foe: Node3D = null
	var fd: float = FAR
	for g: StringName in FOES:
		for n: Node in p.get_tree().get_nodes_in_group(g):
			var e := n as Node3D
			if e == null or e.is_queued_for_deletion() or DEAD_ASK.any(func(m: StringName) -> bool: return e.has_method(m) and bool(e.call(m))):
				continue
			var d: float = Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length()
			if d < fd:
				fd = d
				foe = e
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
		_drop_all()


func _busy() -> bool:
	return get_tree().paused or not is_instance_valid(player) or RunState.run_ended


func _drop_all() -> void:
	_fingers.clear()
	Keys.let_go()


func _process(delta: float) -> void:
	_t += delta
	_keep_smooth(delta)
	var off: bool = _busy()
	if off and visible:
		_drop_all()
	visible = not off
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


func _spot(b: Array) -> Vector2:
	return _vp() - Vector2(b[1], b[2])


func _home() -> Vector2:
	return Vector2(176.0, _vp().y - 306.0)


func _pause_spot() -> Vector2:
	return Vector2(_vp().x - 44.0, 212.0)


func _shown(id: String) -> bool:
	match id:
		"skill1", "skill2": return _skill(0 if id == "skill1" else 1) != ""
		"car": return player.is_driving() or player.near_car()
		"box": return RunState.build != null and RunState.build.sage_box_available
		"throw", "drop", "dash", "attack": return id == "attack" or not player.is_driving()
	return true


func _skill(i: int) -> String:
	var b: BuildState = RunState.build
	return b.skill_slots[i] if b != null and i < b.skill_slots.size() else ""


func _hit_button(p: Vector2) -> String:
	var got: String = ""
	var best: float = 1.0
	for b: Array in BTNS:
		if not _shown(b[0]):
			continue
		var k: float = p.distance_to(_spot(b)) / (float(b[3]) + 16.0) # 手指比画的圈大一点
		if k < best:
			best = k
			got = b[0]
	return got


func _input(e: InputEvent) -> void:
	if not visible or _busy():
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
	if p.distance_to(_pause_spot()) < 44.0:
		Keys.press_esc()
		return
	var id: String = _hit_button(p)
	if id != "":
		_fingers[i] = id
		Keys.held[id] = true
		if OS.has_feature("mobile") and id != "attack":
			Input.vibrate_handheld(12)
	elif p.x < _vp().x * 0.46 and p.y > 150.0 and not _fingers.values().has("stick"):
		_fingers[i] = "stick"
		_base = Vector2(maxf(p.x, R_STICK * 0.8), minf(p.y, _vp().y - R_STICK * 0.7))
		_move(i, p)


func _move(i: int, p: Vector2) -> void:
	var id: String = _fingers.get(i, "")
	if id == "stick":
		var v: Vector2 = p - _base
		if v.length() > R_STICK * 1.25: # 手指滑远了，底座跟着走，反向时不用拖回来
			_base += v - v.limit_length(R_STICK * 1.25)
			v = p - _base
		_knob = v.limit_length(R_STICK)
		var k: float = _knob.length() / R_STICK
		Keys.stick = Vector2.ZERO if k < DEAD else _knob.normalized() * clampf(remap(k, DEAD, 0.72, 0.35, 1.0), 0.35, 1.0)
	elif id == "attack":
		var d: Vector2 = p - _spot(BTNS[0])
		Keys.drag = d.normalized() if d.length() > 58.0 else Vector2.ZERO


func _lift(i: int) -> void:
	var id: String = _fingers.get(i, "")
	_fingers.erase(i)
	if id == "stick":
		Keys.stick = Vector2.ZERO
		_knob = Vector2.ZERO
	elif id != "":
		Keys.held.erase(id)
		if id == "attack":
			Keys.drag = Vector2.ZERO


func _paint() -> void:
	var c: Control = _face
	# 摇杆
	var moving: bool = _fingers.values().has("stick")
	var at: Vector2 = _base if moving else _home()
	c.draw_circle(at, R_STICK, Color(P5Theme.BLACK, 0.30 if moving else 0.20))
	c.draw_arc(at, R_STICK, 0.0, TAU, 48, Color(P5Theme.CREAM, 0.75 if moving else 0.40), 4.0, true)
	for q: int in range(4): # 四个方向的小尖角
		var dv := Vector2.UP.rotated(q * PI * 0.5)
		var sd := dv.orthogonal() * 9.0
		c.draw_colored_polygon(PackedVector2Array([at + dv * 82.0, at + dv * 68.0 + sd, at + dv * 68.0 - sd]), Color(P5Theme.CREAM, 0.55))
	var kn: Vector2 = at + (_knob if moving else Vector2.ZERO)
	c.draw_circle(kn, 40.0, Color(P5Theme.BLACK, 0.85))
	c.draw_circle(kn, 34.0, Color(P5Theme.RED, 0.95 if moving else 0.70))
	for b: Array in BTNS:
		if _shown(b[0]):
			_paint_button(b)
	# 暂停
	var ps: Vector2 = _pause_spot()
	c.draw_circle(ps, 28.0, Color(P5Theme.BLACK, 0.72))
	c.draw_arc(ps, 28.0, 0.0, TAU, 32, Color(P5Theme.CREAM, 0.85), 3.0, true)
	for sx: float in [-8.0, 3.0]:
		c.draw_rect(Rect2(ps + Vector2(sx, -10.0), Vector2(5.0, 20.0)), P5Theme.CREAM)


func _paint_button(b: Array) -> void:
	var c: Control = _face
	var id: String = b[0]
	var o: Vector2 = _spot(b)
	var down: bool = Keys.held.has(id)
	var r: float = float(b[3]) * (0.92 if down else 1.0)
	var main: bool = id == "attack"
	c.draw_circle(o + Vector2(4.0, 5.0), r, Color(P5Theme.BLACK, 0.35))
	c.draw_circle(o, r, Color(P5Theme.CREAM, 0.95))
	c.draw_circle(o, r - 4.0, Color(P5Theme.RED if main or down else P5Theme.BLACK, 0.92))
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
		_word(word, o, 46 if main else (34 if word.length() == 1 else 22), P5Theme.WHITE)
	if cool > 0.0:
		var pts := PackedVector2Array([o])
		for s: int in range(25):
			pts.append(o + Vector2.UP.rotated(-TAU * cool * s / 24.0) * (r - 4.0))
		c.draw_colored_polygon(pts, Color(P5Theme.BLACK, 0.62))
		if left > 0.05:
			_word("%.0f" % ceilf(left), o, 30, P5Theme.CREAM)
	if main and Keys.drag != Vector2.ZERO: # 手动瞄准：往外指一个尖
		var sd: Vector2 = Keys.drag.orthogonal() * 16.0
		c.draw_colored_polygon(PackedVector2Array([o + Keys.drag * (r + 30.0), o + Keys.drag * (r + 8.0) + sd, o + Keys.drag * (r + 8.0) - sd]), P5Theme.CREAM)


func _word(s: String, o: Vector2, fs: int, col: Color) -> void:
	var f: Font = P5Theme.heavy_font()
	var w: Vector2 = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_face.draw_string(f, o + Vector2(-w.x * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

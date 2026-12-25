class_name TouchEditor
extends Control
## 手机上自己摆按键：拖着走，点中一个再调大小。松手就存，关掉马上生效。封面设置和暂停菜单共用。

signal closed

const BOX := Rect2(-230.0, -112.0, 460.0, 236.0) # 中间的小面板，相对屏幕中心
const CLOSE_SEC := 0.15

var _t: float = 0.0
var _out: float = -1.0
var _pick: String = "attack" # 正在调的那个
var _hold: bool = false
var _grab: Vector2 = Vector2.ZERO # 手指按在圈里的哪儿，拖的时候不会跳一下
var _body: Font
var _ask: float = 0.0 # 恢复默认要再点一下


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)
	SFX.play("card_flip", -4.0, 0.9)


func _process(delta: float) -> void:
	_t += delta
	_ask = maxf(0.0, _ask - delta)
	if _out >= 0.0:
		_out += delta / CLOSE_SEC
		if _out >= 1.0:
			closed.emit()
			queue_free()
			return
	queue_redraw()


## 面板上能点的，相对屏幕左上角
func knob(id: String) -> Rect2:
	var o: Vector2 = size * 0.5 + BOX.position
	match id:
		"#small": return Rect2(o + Vector2(172.0, 92.0), Vector2(64.0, 52.0))
		"#big": return Rect2(o + Vector2(360.0, 92.0), Vector2(64.0, 52.0))
		"#reset": return Rect2(o + Vector2(36.0, 166.0), Vector2(180.0, 48.0))
	return Rect2(o + Vector2(244.0, 166.0), Vector2(180.0, 48.0)) # #close


func _near(p: Vector2) -> String:
	var got: String = ""
	var best: float = 1.0
	for id: String in TouchLayout.ids():
		var k: float = p.distance_to(TouchLayout.spot(id, size)) / (TouchLayout.radius(id) + 12.0)
		if k < best:
			best = k
			got = id
	return got


## 跟谁叠得太多了，容易按错
func _crowd() -> String:
	for id: String in TouchLayout.ids():
		if id != _pick and TouchLayout.spot(id, size).distance_to(TouchLayout.spot(_pick, size)) < (TouchLayout.radius(id) + TouchLayout.radius(_pick)) * 0.82:
			return id
	return ""


func _gui_input(e: InputEvent) -> void:
	if _out >= 0.0 or not e is InputEventMouse: # 手指会被系统当成鼠标送过来
		return
	accept_event()
	var p: Vector2 = (e as InputEventMouse).position
	if e is InputEventMouseMotion:
		if _hold:
			TouchLayout.put(_pick, p + _grab, size)
		return
	var b := e as InputEventMouseButton
	if b.button_index != MOUSE_BUTTON_LEFT:
		return
	if not b.pressed:
		if _hold:
			_hold = false
			GameSettings.save_settings()
		return
	if _t < 0.25:
		return
	for id: String in ["#small", "#big", "#reset", "#close"]:
		if knob(id).grow(6.0).has_point(p):
			_press(id)
			return
	var id: String = _near(p)
	if id != "":
		_pick = id
		_hold = true
		_grab = TouchLayout.spot(id, size) - p
		_ask = 0.0
		SFX.play("card_flip", -12.0, 1.2)


func _press(id: String) -> void:
	SFX.play("card_flip", -10.0, 1.0)
	match id:
		"#small": TouchLayout.grow(_pick, -0.1, size)
		"#big": TouchLayout.grow(_pick, 0.1, size)
		"#close":
			close()
			return
		"#reset":
			if _ask <= 0.0: # 先问一句，免得白摆半天
				_ask = 3.0
				return
			_ask = 0.0
			TouchLayout.reset()
	GameSettings.save_settings()


func close() -> void:
	if _out < 0.0:
		GameSettings.save_settings()
		_out = 0.0


## 手机的返回键会变成 Esc
func _input(e: InputEvent) -> void:
	if e is InputEventKey and _out < 0.0:
		get_viewport().set_input_as_handled()
		if e.pressed and (e as InputEventKey).physical_keycode == KEY_ESCAPE:
			close()


func _draw() -> void:
	var a: float = clampf(_t / 0.18, 0.0, 1.0) * (1.0 - maxf(_out, 0.0))
	modulate.a = a
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.72))
	_paint_box(0.35 if _hold else 1.0) # 拖的时候面板变淡，看得见底下
	for id: String in TouchLayout.ids():
		if id != _pick:
			_paint_one(id)
	_paint_one(_pick)


func _paint_box(k: float) -> void:
	var f: Font = P5Theme.heavy_font()
	draw_set_transform(size * 0.5)
	P5Theme.draw_box(self, BOX, Color(0.09, 0.07, 0.08, k), 18.0, Color(P5Theme.CREAM, k), 5.0, Color(P5Theme.RED, k), Vector2(8, 8))
	P5Theme.draw_box(self, Rect2(BOX.position + Vector2(26.0, -24.0), Vector2(180.0, 56.0)), Color(P5Theme.RED, k), 12.0, Color(P5Theme.WHITE, k), 4.0, Color(P5Theme.BLACK, k), Vector2(5, 5))
	draw_string(f, BOX.position + Vector2(26.0, 16.0), "摆按键", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 32, Color(P5Theme.WHITE, k))
	var foe: String = _crowd()
	var tip: String = "按住拖到顺手的地方，松手就存好了" if foe == "" else "和「%s」叠在一起了，容易按错" % TouchLayout.title(foe)
	draw_string(_body, BOX.position + Vector2(0.0, 70.0), tip, HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 20, Color(0.86, 0.80, 0.74, k) if foe == "" else Color(1.0, 0.82, 0.25, k))
	draw_string(f, BOX.position + Vector2(36.0, 127.0), TouchLayout.title(_pick), HORIZONTAL_ALIGNMENT_LEFT, 130.0, 26, Color(P5Theme.CREAM, k))
	draw_string(f, BOX.position + Vector2(236.0, 127.0), "%d%%" % roundi(TouchLayout.zoom(_pick) * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 124.0, 26, Color(P5Theme.WHITE, k))
	draw_set_transform(Vector2.ZERO)
	for id: String in ["#small", "#big", "#reset", "#close"]:
		var r: Rect2 = knob(id)
		var hot: bool = id == "#close" or (id == "#reset" and _ask > 0.0)
		P5Theme.draw_box(self, r, Color(P5Theme.RED if hot else Color(0.2, 0.17, 0.18), k), 8.0, Color(P5Theme.CREAM, k), 3.0, Color(P5Theme.BLACK, k), Vector2(4, 4))
		if id in ["#small", "#big"]: # 直接画加减号，比字清楚
			var o: Vector2 = r.get_center()
			draw_rect(Rect2(o - Vector2(12.0, 3.0), Vector2(24.0, 6.0)), Color(P5Theme.WHITE, k))
			if id == "#big":
				draw_rect(Rect2(o - Vector2(3.0, 12.0), Vector2(6.0, 24.0)), Color(P5Theme.WHITE, k))
		else:
			draw_string(f, r.position + Vector2(0.0, 33.0), "好了" if id == "#close" else ("再点一下恢复" if _ask > 0.0 else "恢复默认"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 23, Color(P5Theme.WHITE, k))


func _paint_one(id: String) -> void:
	var o: Vector2 = TouchLayout.spot(id, size)
	var r: float = TouchLayout.radius(id)
	if id == _pick: # 选中的外面套一圈黄
		draw_arc(o, r + 9.0 + 2.0 * sin(_t * 6.0), 0.0, TAU, 56, Color(1.0, 0.82, 0.25), 5.0, true)
	if id == "stick":
		TouchLayout.draw_stick(self, o, Vector2.ZERO, r, true)
	elif id == "pause":
		TouchLayout.draw_pause(self, o, r)
	else:
		TouchLayout.disc(self, o, r, P5Theme.RED if id == "attack" else P5Theme.BLACK)
		var s: String = TouchLayout.row(id)[4]
		if s == "":
			s = TouchLayout.title(id)
		TouchLayout.word(self, s, o, int((46.0 if id == "attack" else (34.0 if s.length() == 1 else 22.0)) * TouchLayout.zoom(id)), P5Theme.WHITE)

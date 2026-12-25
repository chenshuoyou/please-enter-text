class_name KeysPanel
extends Control
## 按键页：左边走路四个键和玩法三句话，右边一列功能。点哪个键帽，再按想用的键就换过去。封面和暂停菜单共用。

signal closed

const BOX := Rect2(-490.0, -276.0, 980.0, 556.0) # 相对屏幕中心
const PAD: Array = [["up", Vector2(-370.0, -168.0)], ["left", Vector2(-438.0, -102.0)], ["down", Vector2(-370.0, -102.0)], ["right", Vector2(-302.0, -102.0)]]
const CAP := Vector2(60.0, 58.0)
const ROWS: Array[String] = ["attack", "dash", "throw", "drop", "skill1", "skill2", "car", "box", "restart"]
const ROW_X := -140.0
const ROW_Y := -206.0
const ROW_H := 40.0
const HOW: Array[String] = ["砸东西，攒满画面上方的进度条", "路上打一个特殊 Boss，最后打关底 Boss", "打赢了挑下一幅画，五幅画拆完就通关"]
const CLOSE_SEC := 0.18

var _t: float = 0.0
var _out: float = -1.0
var _body: Font
var _on: int = -1 # 鼠标或方向键停在第几个：先四个方向，再右边一列，最后两个按钮
var _wait: String = "" # 正在等新键的功能
var _wait_t: float = 0.0
var _note: String = ""
var _note_t: float = 0.0
var _glow: Dictionary = {} # 刚换过的键亮一下


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)
	SFX.play("card_flip", -4.0, 0.9)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_wait_t += delta
	_note_t = maxf(0.0, _note_t - delta)
	for k: String in _glow.keys():
		_glow[k] = maxf(0.0, float(_glow[k]) - delta * 1.6)
	if _out >= 0.0:
		_out += delta / CLOSE_SEC
		if _out >= 1.0:
			closed.emit()
			queue_free()
			return
	queue_redraw()


func _ids() -> Array[String]:
	var a: Array[String] = ["up", "left", "down", "right"]
	a.append_array(ROWS)
	a.append_array(["#reset", "#close"])
	return a


## 每个能点的东西的位置（相对屏幕中心）
func _spot(id: String) -> Rect2:
	for p: Array in PAD:
		if p[0] == id:
			return Rect2(p[1], CAP)
	if id == "#reset":
		return Rect2(BOX.end.x - 356.0, BOX.end.y - 62.0, 150.0, 40.0)
	if id == "#close":
		return Rect2(BOX.end.x - 184.0, BOX.end.y - 62.0, 150.0, 40.0)
	if id == "#mouse":
		return Rect2(BOX.position.x + 366.0, BOX.end.y - 62.0, 176.0, 40.0)
	return Rect2(ROW_X, ROW_Y + ROWS.find(id) * ROW_H, 590.0, ROW_H - 4.0)


func _draw() -> void:
	var gone: float = maxf(_out, 0.0)
	var a: float = (1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)) * (1.0 - gone)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.66 * a))
	var mid: Vector2 = size * 0.5 + Vector2(0.0, (1.0 - a) * 70.0)
	draw_set_transform(mid)
	var f: Font = P5Theme.heavy_font()
	P5Theme.draw_box(self, BOX, Color(0.09, 0.07, 0.08), 22.0, P5Theme.CREAM, 5.0, P5Theme.RED, Vector2(10, 10))
	P5Theme.draw_box(self, Rect2(BOX.position + Vector2(30.0, -24.0), Vector2(150.0, 62.0)), P5Theme.RED, 14.0, P5Theme.WHITE, 4.0, P5Theme.BLACK, Vector2(5, 5))
	draw_string(f, BOX.position + Vector2(30.0, 20.0), "按键", HORIZONTAL_ALIGNMENT_CENTER, 150.0, 36, P5Theme.WHITE)
	draw_string(_body, BOX.position + Vector2(200.0, 30.0), "想换哪个，点一下它，再按新的键", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.80, 0.74, 0.68))
	# 左边：走路
	for p: Array in PAD:
		_cap(Rect2(p[1], CAP), p[0], 24)
	draw_string(f, Vector2(-438.0, -14.0), "走路", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P5Theme.CREAM)
	draw_string(_body, Vector2(-378.0, -15.0), "开车时管油门和方向", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.72, 0.67, 0.63))
	# 左下：怎么玩
	var note := Rect2(-452.0, 14.0, 280.0, 182.0)
	P5Theme.draw_box(self, note, P5Theme.CREAM, 8.0, P5Theme.INK, 3.0, P5Theme.RED, Vector2(5, 6))
	draw_string(f, note.position + Vector2(24.0, 34.0), "怎么玩", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, P5Theme.RED)
	var y: float = 46.0
	for i: int in range(HOW.size()):
		draw_string(f, note.position + Vector2(20.0, y + 17.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, P5Theme.RED)
		draw_multiline_string(_body, note.position + Vector2(38.0, y + 16.0), HOW[i], HORIZONTAL_ALIGNMENT_LEFT, 228.0, 16, -1, P5Theme.INK)
		y += _body.get_multiline_string_size(HOW[i], HORIZONTAL_ALIGNMENT_LEFT, 228.0, 16).y + 4.0
	# 右边：功能一列
	for id: String in ROWS:
		_row(id, f)
	var esc := Rect2(ROW_X, ROW_Y + ROWS.size() * ROW_H, 590.0, ROW_H - 4.0)
	P5Theme.draw_box(self, Rect2(esc.position + Vector2(8.0, 3.0), Vector2(84.0, 29.0)), Color(0.30, 0.26, 0.27), 4.0, P5Theme.BLACK, 2.5, Color(0, 0, 0, 0))
	draw_string(f, esc.position + Vector2(8.0, 24.0), "Esc", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 18, P5Theme.CREAM)
	draw_string(f, esc.position + Vector2(112.0, 25.0), "暂停 / 商店", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P5Theme.CREAM)
	draw_string(_body, esc.position + Vector2(248.0, 24.0), "看状态、买东西、回封面，这个键不能改", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.72, 0.67, 0.63))
	# 底下：提示和两个按钮
	var foot := Vector2(BOX.position.x + 40.0, BOX.end.y - 35.0)
	if _wait != "":
		draw_string(f, foot, "%s：按下新的键，Esc 算了" % Keys.title(_wait), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.82, 0.25))
		_button("#mouse", "用鼠标左键", f)
	elif _note_t > 0.0:
		draw_string(f, foot, _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.82, 0.25, minf(_note_t * 2.0, 1.0)))
	_button("#reset", "恢复默认", f)
	_button("#close", "关闭", f)
	draw_set_transform(Vector2.ZERO)


func _is_on(id: String) -> bool:
	return _on >= 0 and _ids()[_on] == id


func _row(id: String, f: Font) -> void:
	var r: Rect2 = _spot(id)
	if _is_on(id) or _wait == id:
		P5Theme.draw_box(self, r, P5Theme.RED_DARK, 8.0, P5Theme.BLACK, 0.0, Color(0, 0, 0, 0))
	_cap(Rect2(r.position + Vector2(8.0, 3.0), Vector2(84.0, 29.0)), id, 18)
	draw_string(f, r.position + Vector2(112.0, 25.0), Keys.title(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P5Theme.WHITE)
	for d: Dictionary in Keys.LIST:
		if d["id"] == id:
			draw_string(_body, r.position + Vector2(248.0, 24.0), d["tip"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.80, 0.74, 0.68))


## 一个键帽。鼠标键在旁边画个小鼠标
func _cap(r: Rect2, id: String, fs: int) -> void:
	var wait: bool = _wait == id
	var hot: bool = _is_on(id) and not wait
	var g: float = float(_glow.get(id, 0.0))
	var fill: Color = P5Theme.CREAM.lerp(P5Theme.WHITE, 1.0 if hot else 0.0).lerp(Color(1.0, 0.82, 0.25), g)
	if wait:
		fill = P5Theme.RED.lerp(Color(1.0, 0.35, 0.36), 0.5 + 0.5 * sin(_wait_t * 9.0))
	var off := Vector2(0.0, 3.0 if hot else 0.0)
	P5Theme.draw_box(self, Rect2(r.position + Vector2(0.0, 5.0), r.size), Color(0.42, 0.34, 0.30), 4.0, P5Theme.BLACK, 2.5, Color(0, 0, 0, 0))
	P5Theme.draw_box(self, Rect2(r.position + off, r.size), fill, 4.0, P5Theme.BLACK, 2.5, Color(0, 0, 0, 0))
	var c: int = Keys.code(id)
	var s: String = "?" if wait else Keys.label(c)
	var f: Font = P5Theme.heavy_font()
	var mouse: bool = c < 0 and not wait
	var w: float = r.size.x - (22.0 if mouse else 6.0)
	while fs > 10 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 4.0:
		fs -= 1
	draw_string(f, r.position + off + Vector2(20.0 if mouse else 3.0, r.size.y * 0.5 + fs * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, P5Theme.WHITE if wait else P5Theme.INK)
	if mouse:
		_mouse_icon(r.position + off + Vector2(9.0, r.size.y * 0.5 - 9.0), -c)


func _mouse_icon(o: Vector2, b: int) -> void:
	var body := PackedVector2Array()
	for i: int in range(17):
		var u: float = TAU * i / 16.0
		body.append(o + Vector2(7.0 + cos(u) * 7.0, 9.0 + sin(u) * 9.0))
	draw_colored_polygon(body.slice(0, 16), P5Theme.WHITE)
	if b in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var s: float = -1.0 if b == MOUSE_BUTTON_LEFT else 1.0
		var q := PackedVector2Array([o + Vector2(7.0, 8.0)])
		for i: int in range(5):
			var u: float = PI * 0.5 * i / 4.0
			q.append(o + Vector2(7.0 + s * sin(u) * 7.0, 9.0 - cos(u) * 9.0))
		draw_colored_polygon(q, P5Theme.RED)
	else:
		draw_rect(Rect2(o + Vector2(5.5, 3.0), Vector2(3.0, 6.0)), P5Theme.RED)
	draw_polyline(body, P5Theme.INK, 1.8, true)


func _button(id: String, s: String, f: Font) -> void:
	var r: Rect2 = _spot(id)
	var hot: bool = _is_on(id) or (id == "#mouse" and r.has_point(get_local_mouse_position() - size * 0.5))
	P5Theme.draw_box(self, r, P5Theme.RED if hot else Color(0.2, 0.17, 0.18), 8.0, P5Theme.CREAM, 3.0, P5Theme.BLACK, Vector2(4, 4))
	draw_string(f, r.position + Vector2(0.0, 28.0), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, P5Theme.WHITE)


# ---------------------------------------------------------------- 操作

func _gui_input(e: InputEvent) -> void:
	if _out >= 0.0 or not e is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = (e as InputEventMouse).position - size * 0.5
	if e is InputEventMouseMotion:
		var ids: Array[String] = _ids()
		for i: int in range(ids.size()):
			if _spot(ids[i]).has_point(at) and _wait == "":
				_on = i
				return
		if _wait == "":
			_on = -1
		return
	if not (e as InputEventMouseButton).pressed or _t < 0.3:
		return
	var b: int = (e as InputEventMouseButton).button_index
	if b == MOUSE_BUTTON_LEFT:
		if _wait != "" and _spot("#mouse").has_point(at):
			_take(-MOUSE_BUTTON_LEFT)
			return
		_wait = ""
		for id: String in _ids():
			if _spot(id).has_point(at):
				_press(id)
				return
		if not BOX.grow(24.0).has_point(at):
			close()
	elif _wait != "" and Keys.from_event(e) != KEY_NONE:
		_take(Keys.from_event(e))


## 等新键的时候什么键都要抢在别人前面拿到，所以用 _input
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or _out >= 0.0:
		return
	get_viewport().set_input_as_handled()
	var k := e as InputEventKey
	if not k.pressed or k.echo:
		return
	if _wait != "":
		if k.physical_keycode == KEY_ESCAPE:
			_wait = ""
			SFX.play("card_flip", -10.0, 0.8)
		elif Keys.from_event(k) != KEY_NONE:
			_take(Keys.from_event(k))
		else:
			_say("这个键不能用，换一个")
		return
	var n: int = _ids().size()
	match k.physical_keycode:
		KEY_ESCAPE:
			close()
		KEY_UP, KEY_LEFT:
			_on = wrapi(_on - 1, 0, n)
		KEY_DOWN, KEY_RIGHT:
			_on = wrapi(_on + 1, 0, n)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _on >= 0:
				_press(_ids()[_on])


func _press(id: String) -> void:
	SFX.play("item_select", -6.0)
	match id:
		"#close":
			close()
		"#reset":
			Keys.reset()
			GameSettings.save_settings()
			for i: String in _ids():
				_glow[i] = 1.0
			_say("全部换回原来的键了")
		_:
			_wait = id
			_wait_t = 0.0
			_on = _ids().find(id)


func _take(c: int) -> void:
	var id: String = _wait
	_wait = ""
	var other: String = Keys.bind(id, c)
	GameSettings.save_settings()
	_glow[id] = 1.0
	if other != "":
		_glow[other] = 1.0
		_say("“%s”和它对调，换成了 %s" % [Keys.title(other), Keys.text(other)])
	else:
		_say("%s：%s" % [Keys.title(id), Keys.text(id)])
	SFX.play("item_select", -2.0, 1.2)


func _say(s: String) -> void:
	_note = s
	_note_t = 3.0


func close() -> void:
	if _out < 0.0:
		_out = 0.0
		SFX.play("card_flip", -8.0, 1.2)

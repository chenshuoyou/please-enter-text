class_name ConfirmBox
extends Control
## 问一句再动手：回封面、退出、重新开一局之前用。默认停在“不”那一边，手快也不会点错。

signal answered(yes: bool)

const BOX := Rect2(-270.0, -118.0, 540.0, 226.0)

var head: String = ""
var line: String = ""
var yes_text: String = "确定"
var no_text: String = "算了"
var _t: float = 0.0
var _yes: bool = false
var _body: Font


static func ask(parent: Node, p_head: String, p_line: String, p_yes: String, p_no: String, done: Callable) -> ConfirmBox:
	var c := ConfirmBox.new()
	c.head = p_head
	c.line = p_line
	c.yes_text = p_yes
	c.no_text = p_no
	c.answered.connect(func(y: bool) -> void:
		c.queue_free()
		if y:
			done.call())
	parent.add_child(c)
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)
	SFX.play("card_flip", -4.0, 0.9)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	queue_redraw()


func _spot(yes: bool) -> Rect2:
	return Rect2(BOX.position.x + (44.0 if yes else 284.0), BOX.end.y - 72.0, 212.0, 48.0)


func _draw() -> void:
	var a: float = 1.0 - pow(1.0 - clampf(_t / 0.18, 0.0, 1.0), 3.0)
	var f: Font = P5Theme.heavy_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.66 * a))
	draw_set_transform(size * 0.5 + Vector2(0.0, (1.0 - a) * 50.0))
	P5Theme.draw_box(self, BOX, Color(0.09, 0.07, 0.08), 18.0, P5Theme.CREAM, 5.0, P5Theme.RED, Vector2(9, 9))
	draw_string(f, BOX.position + Vector2(0.0, 58.0), head, HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 30, P5Theme.WHITE)
	draw_multiline_string(_body, BOX.position + Vector2(40.0, 96.0), line, HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x - 80.0, 19, -1, Color(0.84, 0.78, 0.72))
	for y: bool in [true, false]:
		var hot: bool = y == _yes
		var r: Rect2 = _spot(y)
		P5Theme.draw_box(self, r, P5Theme.CREAM if hot else Color(0.2, 0.17, 0.18), 9.0, P5Theme.RED if hot else P5Theme.BLACK, 3.0, P5Theme.BLACK, Vector2(4, 4))
		draw_string(f, r.position + Vector2(0.0, 33.0), yes_text if y else no_text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 23, P5Theme.INK if hot else P5Theme.CREAM)
	draw_set_transform(Vector2.ZERO)


func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = (e as InputEventMouse).position - size * 0.5
	for y: bool in [true, false]:
		if _spot(y).has_point(at):
			_yes = y
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _t > 0.35: # 双击的第二下不算
				_done(y)


func _input(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not e.pressed or e.echo:
		return
	match (e as InputEventKey).physical_keycode:
		KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D, KEY_UP, KEY_DOWN:
			_yes = not _yes
			SFX.play("card_flip", -10.0, 1.2)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _t > 0.35:
				_done(_yes)
		KEY_ESCAPE:
			_done(false)


func _done(y: bool) -> void:
	if is_queued_for_deletion():
		return
	SFX.play("item_select" if y else "card_flip", -5.0)
	answered.emit(y)

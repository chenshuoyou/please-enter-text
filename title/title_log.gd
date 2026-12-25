class_name TitleLog
extends Control
## 封面的「更新日志」：左边黑板是这一版做完的（勾一个个打上），右边一张纸是接下来要做的（空格子）。文字在 title_notes.gd。

signal closed

const LEFT := Rect2(-430.0, -205.0, 460.0, 400.0) # 相对屏幕中心
const RIGHT := Rect2(8.0, -170.0, 400.0, 400.0)
const CLOSE_SEC := 0.2

var _t: float = 0.0
var _out: float = -1.0
var _ticked: int = 0
var _body: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)
	SFX.play("card_flip", -4.0, 0.9)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	if _ticked < TitleNotes.DONE.size() and _t >= 0.45 + _ticked * 0.16 and _out < 0.0:
		SFX.play("item_select", -14.0, 1.2 + _ticked * 0.08)
		_ticked += 1
	if _out >= 0.0:
		_out += delta / CLOSE_SEC
		if _out >= 1.0:
			closed.emit()
			queue_free()
			return
	queue_redraw()


static func _soft(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _draw() -> void:
	var gone: float = maxf(_out, 0.0)
	var heavy: Font = P5Theme.heavy_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.6 * clampf(_t / 0.2, 0.0, 1.0) * (1.0 - gone)))
	var mid: Vector2 = size * 0.5

	# 右边的纸先垫在下面
	var kr: float = _soft((_t - 0.12) / 0.3) * (1.0 - gone)
	draw_set_transform(mid + Vector2((1.0 - kr) * 900.0, 14.0), 0.026)
	P5Theme.draw_box(self, RIGHT, Color(0.99, 0.965, 0.90), 0.0, P5Theme.INK, 4.0, P5Theme.RED, Vector2(10, 11))
	for i: int in range(6): # 本子的横线，正好在每行字底下
		draw_line(RIGHT.position + Vector2(46.0, 97.0 + i * 50.0), RIGHT.position + Vector2(RIGHT.size.x - 22.0, 97.0 + i * 50.0), Color(0.86, 0.78, 0.66), 1.5, true)
	draw_string(heavy, RIGHT.position + Vector2(50.0, 64.0), TitleNotes.NEXT_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, P5Theme.RED)
	draw_string(_body, RIGHT.position + Vector2(172.0, 62.0), "边做边改，可能会变", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.45, 0.38, 0.32))
	for i: int in range(TitleNotes.NEXT.size()):
		var a: float = _soft((_t - 0.5 - i * 0.08) / 0.2)
		var at: Vector2 = RIGHT.position + Vector2(50.0, 134.0 + i * 50.0)
		_box(at + Vector2(0.0, -19.0), i, Color(P5Theme.INK, a))
		draw_string(_body, at + Vector2(36.0, 0.0), TitleNotes.NEXT[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(P5Theme.INK, a))

	# 左边：这一版
	var kl: float = _soft(_t / 0.28) * (1.0 - gone)
	draw_set_transform(mid + Vector2((kl - 1.0) * 900.0, 0.0), -0.012)
	P5Theme.draw_box(self, LEFT, Color(0.09, 0.07, 0.08), 16.0, P5Theme.CREAM, 5.0, P5Theme.RED, Vector2(9, 10))
	P5Theme.draw_box(self, Rect2(LEFT.position + Vector2(28.0, -26.0), Vector2(206.0, 64.0)), P5Theme.RED, 14.0, P5Theme.WHITE, 4.0, P5Theme.BLACK, Vector2(5, 5))
	draw_string(heavy, LEFT.position + Vector2(28.0, 19.0), "更新日志", HORIZONTAL_ALIGNMENT_CENTER, 206.0, 36, P5Theme.WHITE)
	draw_string(heavy, LEFT.position + Vector2(40.0, 96.0), TitleNotes.VERSION, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, P5Theme.CREAM)
	var vw: float = heavy.get_string_size(TitleNotes.VERSION, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
	draw_string(heavy, LEFT.position + Vector2(56.0 + vw, 93.0), TitleNotes.DONE_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P5Theme.WHITE)
	draw_string(_body, LEFT.position + Vector2(0.0, 92.0), TitleNotes.DATE, HORIZONTAL_ALIGNMENT_RIGHT, LEFT.size.x - 34.0, 17, Color(0.72, 0.67, 0.63))
	var y: float = 140.0
	for i: int in range(TitleNotes.DONE.size()):
		var at: Vector2 = LEFT.position + Vector2(40.0, y)
		var a: float = _soft((_t - 0.3 - i * 0.08) / 0.2)
		_box(at, i + 3, Color(P5Theme.CREAM, a))
		_tick(at, clampf((_t - 0.45 - i * 0.16) / 0.16, 0.0, 1.0))
		var w: float = LEFT.size.x - 112.0
		draw_multiline_string(_body, at + Vector2(38.0, 20.0), TitleNotes.DONE[i], HORIZONTAL_ALIGNMENT_LEFT, w, 21, -1, Color(P5Theme.CREAM, a))
		y += _body.get_multiline_string_size(TitleNotes.DONE[i], HORIZONTAL_ALIGNMENT_LEFT, w, 21).y + 20.0
	draw_string(_body, Vector2(LEFT.position.x, LEFT.end.y - 24.0), "点一下或按 Esc 关闭", HORIZONTAL_ALIGNMENT_CENTER, LEFT.size.x, 17, Color(0.72, 0.67, 0.63))
	draw_set_transform(Vector2.ZERO)


## 手画的小方框，每个歪得不一样
func _box(at: Vector2, seed_i: int, col: Color) -> void:
	var p := PackedVector2Array()
	for j: int in range(4):
		p.append(at + [Vector2(0, 0), Vector2(22, 0), Vector2(22, 22), Vector2(0, 22)][j] + Vector2(sin(seed_i * 7.0 + j * 2.1), cos(seed_i * 5.0 + j * 3.3)) * 1.6)
	p.append(p[0])
	p.append(p[1])
	draw_polyline(p, col, 2.6, true)


func _tick(at: Vector2, k: float) -> void:
	if k <= 0.0:
		return
	var a: Vector2 = at + Vector2(3.0, 9.0)
	var b: Vector2 = at + Vector2(10.0, 18.0)
	var c: Vector2 = at + Vector2(27.0, -5.0)
	var pts := PackedVector2Array([a, a.lerp(b, minf(k / 0.35, 1.0))])
	if k > 0.35:
		pts.append(b.lerp(c, (k - 0.35) / 0.65))
	draw_polyline(pts, Color(1.0, 0.24, 0.28), 5.0, true)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _t > 0.45: # 习惯性双击的第二下，不算
			close()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and _out < 0.0:
		get_viewport().set_input_as_handled()
		if e.physical_keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]:
			close()


func close() -> void:
	if _out < 0.0:
		_out = 0.0
		SFX.play("card_flip", -8.0, 1.2)

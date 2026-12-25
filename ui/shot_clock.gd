class_name ShotClock
extends Control
## 冰茶哥大招「绝杀」的计时牌：贴在屏幕上方，左边大红数字倒数，右边一排格子是已经封盖了几下。

const W: float = 420.0
const H: float = 104.0
const RED := Color("#ff2b34")
const CREAM := Color("#fff3dc")
const INK := Color("#120f12")

var left: float = 5.0
var need: int = 8
var got: int = 0
var _end: float = -1.0
var _word: String = ""
var _pop: float = 0.0
var _digit: Font
var _text: Font


static func open(host: Node, sec: float, hits: int) -> ShotClock:
	var layer := CanvasLayer.new()
	layer.layer = 11
	host.add_child(layer)
	var s := ShotClock.new()
	s.left = sec
	s.need = hits
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._digit = P5Theme.heavy_font()
	s._text = P5Theme.heavy_font()
	layer.add_child(s)
	return s


func hit(n: int) -> void:
	got = n
	_pop = 1.0


func finish(word: String) -> void:
	_word = word
	_end = 0.0


func close() -> void:
	get_parent().queue_free()


func _process(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 6.0)
	if _end >= 0.0:
		_end += delta
		if _end > 1.1:
			close()
			return
	else:
		left = maxf(0.0, left - delta)
	queue_redraw()


func _quad(x: float, y: float, w: float, h: float, slant: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y), Vector2(x + w, y + h), Vector2(x, y + h)]), col)


func _draw() -> void:
	var x: float = (get_viewport_rect().size.x - W) * 0.5
	var y: float = 18.0
	var hot: bool = left < 2.0 and _end < 0.0 and fmod(left, 0.4) > 0.2
	_quad(x - 8.0, y - 7.0, W + 16.0, H + 14.0, 18.0, CREAM)
	_quad(x, y, W, H, 16.0, INK)
	_quad(x + 10.0, y + 9.0, 142.0, H - 18.0, 13.0, RED if hot else Color("#2a1114"))
	var num: String = "%.1f" % left if _end < 0.0 else ("0.0" if got < need else "%.1f" % left)
	var ns: Vector2 = _digit.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 62)
	draw_string(_digit, Vector2(x + 88.0 - ns.x * 0.5, y + H * 0.5 + 23.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, INK if hot else RED)
	var title: String = _word if _end >= 0.0 else "打他！封盖这个球"
	draw_string(_text, Vector2(x + 172.0, y + 42.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, CREAM if _end < 0.0 else (Color("#ffd92e") if got >= need else RED))
	var cw: float = 226.0 / need
	for i: int in range(need):
		var on: bool = i < got
		var g: float = 3.0 * _pop if i == got - 1 else 0.0
		_quad(x + 168.0 + i * cw - g, y + 60.0 - g, cw - 5.0 + g * 2.0, 24.0 + g * 2.0, 5.0, Color("#ff7a1a") if on else Color("#3a3036"))

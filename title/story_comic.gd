class_name StoryComic
extends Control
## 开场小漫画：六格三页，一格一格砸上来。点一下看下一格，Esc 或右下角跳过。

signal finished

const BASE := Vector2(1280.0, 720.0)
const HOLD := 3.0 # 一格停多久自动往下走
const PAGES: Array = [
	[
		{"img": "p1", "poly": [[28, 28], [752, 28], [711, 372], [28, 372]], "focus": [0.44, 0.415], "zoom": 1.0, "text": "小时候，我最爱画画。", "at": [48, 316], "sfx": "stamp_slam"},
		{"img": "p2", "poly": [[28, 394], [708, 394], [673, 692], [28, 692]], "focus": [0.5, 0.5], "zoom": 1.0, "text": "一口气画了十九张！", "at": [48, 636], "sfx": "card_flip"},
		{"img": "p3", "poly": [[777, 28], [1252, 28], [1252, 692], [698, 692]], "focus": [0.52, 0.45], "zoom": 1.0, "text": "长大后翻出来一看——", "at": [905, 636], "sfx": "stamp_slam"},
	],
	[
		{"img": "p4", "poly": [[28, 28], [500, 28], [462, 352], [28, 352]], "focus": [0.51, 0.43], "zoom": 1.12, "text": "这画的什么玩意儿？！", "at": [44, 292], "sfx": "stamp_slam", "big": true},
		{"img": "p4b", "poly": [[28, 374], [459, 374], [422, 692], [28, 692]], "focus": [0.46, 0.5], "zoom": 1.0, "text": "好丑。", "at": [44, 634], "sfx": "card_flip", "vein": [112, 468]},
		{"img": "p5", "poly": [[525, 28], [1252, 28], [1252, 692], [447, 692]], "focus": [0.575, 0.42], "zoom": 1.0, "text": "画里那位，不乐意了。", "at": [900, 636], "sfx": "sledge_slam", "voice": "不许说我丑！！"},
	],
	[
		{"img": "", "poly": [[0, 0], [1280, 0], [1280, 720], [0, 720]], "text": "自己画的，自己拆！", "at": [64, 560], "sfx": "sledge_slam", "last": true},
	],
]

var _page: int = 0
var _shown: int = 0 # 这一页亮了几格
var _t: float = 0.0
var _born: Array[float] = []
var _now: float = 0.0
var _shake: float = 0.0
var _out: bool = false
var _tex: Dictionary = {}
var _skip_hot: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for page: Array in PAGES:
		for p: Dictionary in page:
			if String(p["img"]) != "":
				_tex[p["img"]] = load("res://title/art/%s.png" % p["img"])
	_tex["hero"] = load("res://title/art/hero_fierce.png")
	_tex["demon"] = load("res://title/art/demon.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_reveal()


func _panel() -> Dictionary:
	return PAGES[_page][_shown - 1]


func _reveal() -> void:
	if _shown >= (PAGES[_page] as Array).size():
		if _page >= PAGES.size() - 1:
			_finish()
			return
		_page += 1
		_shown = 0
		_born.clear()
	_shown += 1
	_born.append(_now)
	_t = 0.0
	_shake = 1.0
	SFX.play(String(_panel()["sfx"]), 1.0)
	if _panel().has("voice"):
		SFX.play("maodie_roar", -4.0, 0.7)


func _finish() -> void:
	if _out:
		return
	_out = true
	finished.emit()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_now += delta
	_t += delta
	_shake = maxf(_shake - delta * 5.0, 0.0)
	if not _out and _t > HOLD + (0.5 if _panel().has("last") else 0.0):
		_reveal()
	_skip_hot = _skip_rect().has_point(_to_base(get_local_mouse_position()))
	queue_redraw()


func _k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)


func _to_base(p: Vector2) -> Vector2:
	return (p - (size - BASE * _k()) * 0.5) / _k()


func _skip_rect() -> Rect2:
	return Rect2(1140.0, 8.0, 124.0, 36.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _skip_rect().has_point(_to_base(e.position)):
			_finish()
		elif _t > 0.18:
			_reveal()


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	if e.physical_keycode == KEY_ESCAPE:
		_finish()
	elif _t > 0.18:
		_reveal()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.05, 0.07, 0.0 if _panel().has("last") else 0.80)) # 后面就是那片虚空
	var k: float = _k()
	var org: Vector2 = (size - BASE * k) * 0.5 + Vector2(sin(_now * 91.0), cos(_now * 77.0)) * 7.0 * _shake * _shake
	for i: int in range(_shown):
		_draw_panel(PAGES[_page][i], _now - _born[i], org, k)
	draw_set_transform(org, 0.0, Vector2(k, k))
	var f: Font = P5Theme.heavy_font()
	var r := _skip_rect()
	P5Theme.draw_box(self, r, P5Theme.RED if _skip_hot else P5Theme.BLACK, 7.0, P5Theme.CREAM, 2.0, Color(0, 0, 0, 0))
	draw_string(f, r.position + Vector2(0.0, 25.0), "跳过 Esc", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, P5Theme.CREAM)
	draw_set_transform(Vector2.ZERO)


func _draw_panel(p: Dictionary, age: float, org: Vector2, k: float) -> void:
	var poly := PackedVector2Array()
	for v: Array in p["poly"]:
		poly.append(Vector2(v[0], v[1]))
	var c := SmashWipe.center(poly)
	var a: float = clampf(age / 0.16, 0.0, 1.0)
	var pop: float = 1.0 + 0.16 * (1.0 - a) * (1.0 - a)
	var xf := Transform2D(0.0, Vector2(k, k) * pop, 0.0, org + c * k * (1.0 - pop))
	draw_set_transform_matrix(xf)
	var ring: PackedVector2Array = poly.duplicate()
	ring.append(ring[0])
	if p.has("last"):
		_draw_last(age, a)
	else:
		draw_colored_polygon(_shift(poly, Vector2(7, 8)), Color(0.80, 0.09, 0.16, a))
		var tex: Texture2D = _tex[p["img"]]
		draw_colored_polygon(poly, Color(1, 1, 1, a), _uv(poly, tex, p, age), tex)
		if String(p["img"]) == "p4":
			_draw_gloom(poly, a)
		draw_polyline(ring, Color(0.05, 0.03, 0.04, a), 9.0, true)
		draw_polyline(ring, Color(P5Theme.CREAM, a), 4.0, true)
	if p.has("vein") and age > 0.75:
		var b: float = clampf((age - 0.75) / 0.12, 0.0, 1.0)
		_draw_vein(Vector2(p["vein"][0], p["vein"][1]), 19.0 * (1.7 - 0.7 * b) * (1.0 + 0.08 * sin(_now * 18.0)), 0.2)
	if p.has("voice") and age > 0.35:
		_draw_voice(String(p["voice"]), age - 0.35)
	if age > 0.22:
		_draw_caption(p, age - 0.22)


## 图铺满这一格，焦点对准，慢慢推近
func _uv(poly: PackedVector2Array, tex: Texture2D, p: Dictionary, age: float) -> PackedVector2Array:
	var lo := poly[0]
	var hi := poly[0]
	for v: Vector2 in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var ts: Vector2 = tex.get_size()
	var s: float = maxf((hi.x - lo.x) / ts.x, (hi.y - lo.y) / ts.y) * float(p["zoom"]) * (1.0 + 0.012 * minf(age, 12.0))
	var foc := Vector2(p["focus"][0], p["focus"][1])
	var view: Vector2 = (hi - lo) / s / ts # 看得见多大一块（0~1）
	var from: Vector2 = (foc - view * 0.5).clamp(Vector2.ZERO, Vector2.ONE - view)
	var out := PackedVector2Array()
	for v: Vector2 in poly:
		out.append(from + (v - lo) / (hi - lo) * view)
	return out


## 晴天霹雳：上半截压黑、竖线
func _draw_gloom(poly: PackedVector2Array, a: float) -> void:
	var cols := PackedColorArray([Color(0.10, 0.06, 0.16, 0.82 * a), Color(0.10, 0.06, 0.16, 0.82 * a), Color(0.10, 0.06, 0.16, 0.0), Color(0.10, 0.06, 0.16, 0.0)])
	draw_polygon(PackedVector2Array([poly[0], poly[1], Vector2(476.0, 230.0), Vector2(28.0, 230.0)]), cols)
	for i: int in range(18):
		var x: float = 44.0 + 25.0 * i
		var h: float = 60.0 + 90.0 * absf(sin(float(i) * 2.3))
		draw_line(Vector2(x, 30.0), Vector2(x, 30.0 + h), Color(0.96, 0.94, 0.9, 0.55 * a), 2.0, true)


func _draw_voice(s: String, age: float) -> void:
	var f: Font = P5Theme.heavy_font()
	var x: float = 640.0
	for i: int in range(s.length()):
		var g: float = clampf((age - i * 0.045) / 0.1, 0.0, 1.0)
		if g <= 0.0:
			break
		var fs: int = int(46 + 7 * sin(i * 1.7))
		var at := Vector2(x, 100.0 + 9.0 * sin(i * 2.1) + sin(_now * 26.0 + i) * 1.6)
		draw_string_outline(f, at, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(0.05, 0.03, 0.04))
		draw_string_outline(f, at, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color("#fff6dd"))
		draw_string(f, at, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#7a2a96"))
		x += fs * 0.98


func _draw_caption(p: Dictionary, age: float) -> void:
	var f: Font = P5Theme.heavy_font()
	var big: bool = p.has("last")
	var fs: int = 58 if big else (30 if p.has("big") else 26)
	var s: String = p["text"]
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var a: float = clampf(age / 0.12, 0.0, 1.0)
	var at := Vector2(p["at"][0], p["at"][1])
	at.x = minf(at.x, 1232.0 - w - 40.0) - (1.0 - a) * 60.0
	var r := Rect2(at, Vector2((w + fs * 1.3) * a, fs * 1.62))
	if r.size.x < 30.0:
		return
	var red: bool = big or p.has("big")
	P5Theme.draw_box(self, r, P5Theme.RED if red else P5Theme.CREAM, fs * 0.35, P5Theme.BLACK, 4.0, P5Theme.CREAM if red else P5Theme.RED, Vector2(5, 6))
	if a >= 1.0:
		var n: int = clampi(int((age - 0.1) * 34.0), 0, s.length())
		draw_string(f, at + Vector2(fs * 0.62, fs * 1.17), s.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P5Theme.WHITE if red else P5Theme.INK)


func _draw_last(age: float, a: float) -> void:
	var base: Transform2D = Transform2D(0.0, Vector2(_k(), _k()), 0.0, (size - BASE * _k()) * 0.5)
	var dm: Texture2D = _tex["demon"]
	var ds: Vector2 = dm.get_size() * 0.52
	draw_set_transform_matrix(base * Transform2D(-0.12 + 0.03 * sin(_now * 2.0), Vector2(300.0, 300.0) + Vector2(sin(_now * 57.0), cos(_now * 49.0)) * 3.0))
	draw_texture_rect(dm, Rect2(-ds * 0.5, ds), false, Color(1, 1, 1, a))
	draw_set_transform_matrix(base)
	var tex: Texture2D = _tex["hero"]
	var s: float = 752.0 + 26.0 * (1.0 - exp(-age * 2.0)) + 120.0 * (1.0 - a)
	draw_texture_rect(tex, Rect2(Vector2(890.0 - s * 0.5, 744.0 - s), Vector2(s, s)), false, Color(1, 1, 1, a))


## 青筋
func _draw_vein(at: Vector2, r: float, rot: float) -> void:
	for pass_i: int in range(2):
		for q: int in range(4):
			var c: Vector2 = at + Vector2(r, r).rotated(rot + PI * 0.5 * q) * 1.36
			var pts := PackedVector2Array()
			for j: int in range(9):
				pts.append(c + Vector2.from_angle(rot + PI * 0.5 * q + PI + PI * 0.5 * (j / 8.0)) * r * 0.98)
			draw_polyline(pts, P5Theme.INK if pass_i == 0 else P5Theme.RED, r * (0.46 if pass_i == 0 else 0.24), true)


static func _shift(p: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * p

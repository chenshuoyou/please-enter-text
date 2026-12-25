class_name TitleLetter
extends Control
## 封面的「拆信」：信封从左下角飞到中间 → 贴纸蹦开 → 封口翻上去 → 信纸抽出来盖在前面 → 贴纸落到邮票框里 → 字一行行出来。
## 点邮箱或按钮复制，点外面 / Esc 收回去。动画没放完时点一下直接跳到放完。

signal closed

const OPEN_SEC := 1.95
const CLOSE_SEC := 0.3
const GUARD_SEC := 0.45
const ENV := Vector2(480.0, 300.0)
const PAPER := Vector2(620.0, 400.0)
const PAD := 8.0 # 素材四周留的空边
const SLOT := 430.0 / 620.0 # 信纸塞在信封里时的缩放

var from: Vector2 = Vector2(60, 660) # 左下角小信封的位置
var copy: Callable = DisplayServer.clipboard_set # 自测时换掉，不碰真剪贴板

var _t: float = 0.0
var _out: float = -1.0
var _said: int = 0 # 音效放到第几个了
var _copied: float = 0.0
var _hover: bool = false
var _tex: Dictionary = {}
var _body: Font
const CUES: Array = [[0.0, "whoosh", -4.0, 1.35], [0.46, "item_popup", -8.0, 1.5], [0.56, "card_flip", -4.0, 0.8], [0.80, "whoosh", -9.0, 1.8], [1.42, "stamp_slam", -10.0, 1.3]]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for n: String in ["mail_back", "mail_front", "mail_flap", "mail_flap_in", "mail_letter", "demon"]:
		_tex[n] = load("res://title/art/%s.png" % n)
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_copied = maxf(_copied - delta, 0.0)
	while _said < CUES.size() and _t >= float(CUES[_said][0]) and _out < 0.0:
		SFX.play(CUES[_said][1], CUES[_said][2], CUES[_said][3])
		_said += 1
	if _out >= 0.0:
		_out += delta / CLOSE_SEC
		if _out >= 1.0:
			closed.emit()
			queue_free()
			return
	queue_redraw()


## 时间轴上 a→b 这一段走了多少，0..1
func _seg(a: float, b: float) -> float:
	return clampf((_t - a) / (b - a), 0.0, 1.0)


static func _soft(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


static func _in_out(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## 冲过头一点再回来
static func _back(x: float) -> float:
	var y: float = x - 1.0
	return 1.0 + 2.2 * y * y * y + 1.2 * y * y


func _mid() -> Vector2:
	return size * 0.5


static func _place(at: Vector2, rot: float, sc: Vector2) -> Transform2D:
	return Transform2D(rot, sc, 0.0, at)


func _env_xf() -> Transform2D:
	var fly: float = _seg(0.0, 0.36)
	var drop: float = _in_out(_seg(0.72, 1.35))
	var home: Vector2 = _mid() + Vector2(0.0, 40.0 + 205.0 * drop)
	var at: Vector2 = from.lerp(home, _soft(fly)) + Vector2(0.0, -90.0 * sin(fly * PI))
	var wob: float = sin(_seg(0.36, 0.5) * TAU * 1.5) * 0.035 * (1.0 - _seg(0.36, 0.5)) # 贴纸蹦开前抖一下
	return _place(at, -0.55 * (1.0 - _soft(fly)) + wob, Vector2.ONE * lerpf(0.07, 1.0, _back(fly)))


func _letter_xf(env: Transform2D) -> Transform2D:
	var up: float = _in_out(_seg(0.72, 1.06))
	var inside: Transform2D = env * _place(Vector2(0.0, lerpf(6.0, -296.0, up)), 0.0, Vector2.ONE * SLOT)
	var k: float = _seg(1.04, 1.40)
	var rest: Transform2D = _place(_mid() + Vector2(0.0, -26.0 + sin(_t * 1.3) * 3.0 * _seg(1.4, 2.4)), -0.022, Vector2.ONE)
	if k <= 0.0:
		return inside
	return inside.interpolate_with(rest, _soft(k)).scaled_local(Vector2.ONE * (1.0 + 0.05 * sin(k * PI)))


func _sticker_xf(env: Transform2D, letter: Transform2D) -> Transform2D:
	var seal: Transform2D = env * _place(Vector2(0.0, 26.0), 0.12, Vector2.ONE)
	var stamp: Transform2D = letter * _place(Vector2(522.0, 102.0) - PAPER * 0.5, 0.0, Vector2.ONE * 0.80)
	var k: float = _seg(0.46, 1.42)
	if k <= 0.0:
		return seal
	var at: Vector2 = seal.origin.lerp(stamp.origin, _in_out(k)) + Vector2(0.0, -250.0 * sin(minf(k * 1.15, 1.0) * PI) * (1.0 - k * 0.3))
	var hit: float = 1.0 + 0.35 * (1.0 - _seg(1.42, 1.56)) if k >= 1.0 else 1.0 + 0.5 * sin(k * PI)
	return _place(at, lerpf(0.12, TAU + stamp.get_rotation(), _in_out(k)), Vector2.ONE * lerpf(1.0, 0.80, k) * hit)


## 收回去时整个往左下角的小信封里缩
func _whole_xf() -> Transform2D:
	if _out < 0.0:
		return Transform2D.IDENTITY
	var k: float = _out * _out
	return _place(_mid().lerp(from, k), -0.4 * k, Vector2.ONE * lerpf(1.0, 0.05, k)) * Transform2D(0.0, -_mid())


func _tex_mid(n: String, sz: Vector2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(_tex[n], Rect2(-sz * 0.5 - Vector2(PAD, PAD), sz + Vector2(PAD, PAD) * 2.0), false, tint)


func _draw() -> void:
	var dim: float = _seg(0.0, 0.25) * (1.0 - maxf(_out, 0.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.62 * dim))
	var all: Transform2D = _whole_xf()
	var env: Transform2D = _env_xf()
	var letter: Transform2D = _letter_xf(env)
	var front_letter: bool = _t >= 1.04 # 信纸整张抽出来以后才盖到信封前面
	draw_set_transform_matrix(all * env)
	_tex_mid("mail_back", ENV)
	var flap: float = _in_out(_seg(0.54, 0.76))
	if flap > 0.5:
		_draw_flap(all * env, flap)
	if not front_letter:
		_draw_letter(all * letter)
	draw_set_transform_matrix(all * env)
	_tex_mid("mail_front", ENV)
	if flap <= 0.5:
		_draw_flap(all * env, flap)
	if front_letter:
		_draw_letter(all * letter)
	_draw_burst(all * env)
	draw_set_transform_matrix(all * _sticker_xf(env, letter))
	draw_texture_rect(_tex["demon"], Rect2(-52.0, -52.0 * 1.0, 104.0, 104.0 * _tex["demon"].get_height() / _tex["demon"].get_width()), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 封口绕着信封上沿翻：先压扁到一条线，再从另一面立起来
func _draw_flap(env: Transform2D, k: float) -> void:
	var open: bool = k > 0.5
	draw_set_transform_matrix(env * Transform2D(0.0, Vector2(1.0, cos(k * PI)), 0.0, Vector2(0.0, -ENV.y * 0.5)))
	draw_texture_rect(_tex["mail_flap_in" if open else "mail_flap"], Rect2(-ENV.x * 0.5 - PAD, -PAD, ENV.x + PAD * 2.0, 196.0 + PAD * 2.0), false)


## 贴纸蹦开时的几根漫画线
func _draw_burst(env: Transform2D) -> void:
	var k: float = _seg(0.46, 0.68)
	if k <= 0.0 or k >= 1.0:
		return
	draw_set_transform_matrix(env)
	for i: int in range(10):
		var d := Vector2.from_angle(TAU * i / 10.0 + 0.2)
		var a: float = 60.0 + 80.0 * _soft(k)
		draw_line(Vector2(0, 26) + d * a, Vector2(0, 26) + d * (a + 46.0 * (1.0 - k)), P5Theme.RED if i % 2 == 0 else P5Theme.INK, 7.0 * (1.0 - k) + 1.0, true)


func _mail_box() -> Rect2:
	return Rect2(Vector2(44.0, 208.0) - PAPER * 0.5, Vector2(P5Theme.heavy_font().get_string_size(TitleNotes.MAIL, HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x + 10.0, 50.0))


func _button() -> Rect2:
	return Rect2(Vector2(50.0, 306.0) - PAPER * 0.5, Vector2(196.0, 52.0))


func _draw_letter(xf: Transform2D) -> void:
	var lift: float = _soft(_seg(1.04, 1.40))
	if lift > 0.0: # 盖到前面以后，底下错开一层红
		draw_set_transform_matrix(xf * _place(Vector2(11.0, 13.0) * lift, 0.0, Vector2.ONE))
		draw_rect(Rect2(-PAPER * 0.5, PAPER), P5Theme.RED)
	draw_set_transform_matrix(xf)
	_tex_mid("mail_letter", PAPER)
	var o: Vector2 = -PAPER * 0.5
	var heavy: Font = P5Theme.heavy_font()
	_line(heavy, o + Vector2(48.0, 92.0), TitleNotes.LETTER[0], 40, P5Theme.INK, 0)
	_line(_body, o + Vector2(50.0, 145.0), TitleNotes.LETTER[1], 23, P5Theme.INK, 1)
	_line(_body, o + Vector2(50.0, 187.0), TitleNotes.LETTER[2], 23, P5Theme.INK, 2)
	_line(heavy, o + Vector2(48.0, 246.0), TitleNotes.MAIL, 33, P5Theme.RED, 3)
	var u: float = _seg(1.72, 1.95) # 邮箱底下手画的一道线
	if u > 0.0:
		var pts := PackedVector2Array()
		var w: float = _mail_box().size.x - 10.0
		for i: int in range(25):
			var x: float = i / 24.0
			if x > u:
				break
			pts.append(o + Vector2(48.0 + w * x, 262.0 + sin(x * 9.0) * 2.2 - x * 3.0))
		if pts.size() > 1:
			draw_polyline(pts, P5Theme.INK, 4.0, true)
	var b: float = _soft(_seg(1.72, 1.95))
	if b > 0.0:
		var r: Rect2 = _button()
		var k: float = 1.0 if _hover or _copied > 0.0 else 0.0
		r.position.y += (1.0 - b) * 14.0
		P5Theme.draw_box(self, r.grow(2.0 * k), Color(P5Theme.INK if _copied > 0.0 else P5Theme.RED, b), 9.0, Color(P5Theme.INK, b), 3.5, Color(P5Theme.INK, b * 0.9), Vector2(5, 6) * (1.0 - 0.6 * k))
		draw_string(heavy, r.position + Vector2(0.0, 36.0), "已复制！" if _copied > 0.0 else "复制邮箱", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 25, Color(P5Theme.WHITE, b))
		draw_string(_body, o + Vector2(276.0, 342.0), "点外面或按 Esc 收起来", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.45, 0.38, 0.32, b))


func _line(f: Font, at: Vector2, text: String, fs: int, col: Color, i: int) -> void:
	var k: float = _seg(1.36 + i * 0.1, 1.56 + i * 0.1)
	if k > 0.0:
		draw_string(f, at + Vector2(-16.0 * (1.0 - _soft(k)), 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, k))


# ---------------------------------------------------------------- 操作

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouse) or _out >= 0.0:
		return
	accept_event()
	var p: Vector2 = _letter_xf(_env_xf()).affine_inverse() * (e as InputEventMouse).position
	_hover = _t >= OPEN_SEC and (_button().grow(4.0).has_point(p) or _mail_box().has_point(p))
	if not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if _t < GUARD_SEC: # 习惯性双击的第二下，不算
		return
	if _t < OPEN_SEC:
		skip()
	elif _hover:
		copy_mail()
	elif not Rect2(-PAPER * 0.5, PAPER).grow(14.0).has_point(p):
		close()


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or _out >= 0.0:
		return
	get_viewport().set_input_as_handled()
	if e.physical_keycode == KEY_ESCAPE:
		close()
	elif e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]:
		if _t < OPEN_SEC:
			skip()
		else:
			copy_mail()


func skip() -> void:
	_t = OPEN_SEC
	_said = CUES.size()


func copy_mail() -> void:
	copy.call(TitleNotes.MAIL)
	_copied = 1.8
	SFX.play("item_select", -4.0)


func close() -> void:
	if _out < 0.0:
		_out = 0.0
		SFX.play("whoosh", -8.0, 1.5)

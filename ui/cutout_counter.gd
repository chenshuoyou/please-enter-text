class_name CutoutCounter
extends Control
## 剪报拼贴字：每个字一张小纸片，底色、字体、角度按"从右数第几格"固定（数字变多时老格子不换样式）。
## 用 set_value() 显示金额：变化的数字像老虎机一样往下滚动换成新数，
## 变了的格子往上蹦，旁边的格子被"撞"一下跟着晃；平时所有格子轻轻摆动。
## 用 set_text() 显示静态文字（如"造成损失"）。

@export var font_size: int = 44
@export var prefix: String = "¥"
@export var idle_wiggle: float = 1.0 # 平时摆动强度（0 关掉）
@export var max_width: float = 0.0 # 超过这个宽度就整体缩小（0 不限）
## 0 = 按哈希随机配色；1 = 设定图的"造成损失"标题；2 = 设定图的金额数字
@export var preset: int = 0

const _CREAM_PAPER := Color(0.96, 0.94, 0.9)
const _TILE_BORDER: float = 2.5

const TILE_STYLES: Array = [
	# [底色, 字色, 是否网点]
	[P5Theme.BLACK, P5Theme.WHITE, false],
	[P5Theme.WHITE, P5Theme.INK, false],
	[P5Theme.RED, P5Theme.WHITE, false],
	[P5Theme.CREAM, P5Theme.INK, true],
	[P5Theme.WHITE, P5Theme.RED, false],
	[P5Theme.BLACK, P5Theme.CREAM, false],
	[P5Theme.RED, P5Theme.BLACK, true],
	[P5Theme.CREAM, P5Theme.RED, false],
]

var _tiles: Array[_Tile] = []
var _text: String = ""
var _value: int = -1
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_text(s: String) -> void:
	if s == _text:
		return
	_text = s
	_rebuild()


func set_value(v: int, animate: bool = true) -> void:
	if v == _value:
		return
	var old_text: String = _text
	var old_value: int = _value
	_value = v
	var s: String = prefix + _with_commas(v)
	if not animate or old_text == "" or s.length() != old_text.length():
		_text = s
		_rebuild()
		if animate and old_value >= 0:
			_bump_all(0.6)
		return
	_text = s
	# 长度没变：逐格比较，变了的数字从右往左依次滚动
	var n: int = s.length()
	var changed_idx: Array[int] = []
	for i: int in range(n):
		var oc: String = old_text[i]
		var nc: String = s[i]
		if oc != nc:
			changed_idx.append(i)
	var order: int = 0
	for k: int in range(changed_idx.size() - 1, -1, -1):
		var i: int = changed_idx[k]
		var spins: int = 0
		if old_value >= 0 and absi(v - old_value) > 50:
			spins = clampi(int(log(float(absi(v - old_value))) / log(10.0)) - (n - 1 - i) / 2, 0, 6)
		_tiles[i].roll_to(s[i], 0.035 * float(order), spins)
		order += 1
		_kick(i, 1.0)


func _with_commas(v: int) -> String:
	var raw: String = str(absi(v))
	var out: String = ""
	var cnt: int = 0
	for i: int in range(raw.length() - 1, -1, -1):
		out = raw[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if v < 0 else "") + out


## 测 0..9 最大字宽，避免窄数字（如 1）滚成宽数字（如 8）时左右被裁切
static func _max_digit_width(f: Font, fs: int) -> float:
	var mw: float = 0.0
	for d: int in range(10):
		var w: float = f.get_string_size(str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > mw:
			mw = w
	return mw


func _rebuild() -> void:
	for t: _Tile in _tiles:
		t.queue_free()
	_tiles.clear()
	var fonts: Array[Font] = P5Theme.cutout_fonts()
	var n: int = _text.length()
	var x: float = 0.0
	var line_h: float = float(font_size) * 1.24 + _TILE_BORDER * 2.0
	var max_h: float = line_h
	for i: int in range(n):
		var ch: String = _text[i]
		var from_right: int = n - 1 - i
		var h: int = _hash(from_right * 7919 + ch.unicode_at(0) * (1 if (ch == "," or ch == "¥") else 0))
		var is_comma: bool = ch == ","
		var is_yen: bool = ch == "¥"
		var is_digit: bool = ch.is_valid_int()
		var style: Array = TILE_STYLES[h % TILE_STYLES.size()]
		var t := _Tile.new()
		t.border_w = _TILE_BORDER
		t.font = fonts[(h / 7) % fonts.size()]
		t.font_size = int(float(font_size) * (0.56 if is_comma else (0.90 + 0.16 * float((h / 13) % 10) / 9.0)))
		t.base_rot = deg_to_rad(-5.0 + 10.0 * float((h / 3) % 11) / 10.0)
		if preset > 0:
			var ps: Array = _preset_style(ch, i, from_right)
			style = [ps[0], ps[1], ps[2]]
			t.bare = bool(ps[3])
			t.base_rot = deg_to_rad(float(ps[4]))
			t.font = fonts[0]
			if is_comma:
				t.font_size = int(float(font_size) * 0.64)
				t.outline_w = 2
				t.outline_col = P5Theme.CREAM
			elif is_yen:
				t.font_size = int(float(font_size) * 0.88)
				t.outline_w = 5
				t.outline_col = P5Theme.BLACK
			else:
				t.font_size = font_size
		t.bg = style[0]
		t.fg = style[1]
		t.halftone = bool(style[2])
		t.ch = ch
		t.phase = float(h % 100) * 0.37

		var gw: float = _max_digit_width(t.font, t.font_size) if is_digit else t.font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size).x
		var w: float = 0.0
		var hh: float = 0.0
		if t.bare:
			t.border_w = 0.0
			if is_comma:
				w = maxf(gw + 6.0, float(t.font_size) * 0.44)
				hh = float(t.font_size) * 1.25
				t.z_index = 2
			else:
				w = maxf(gw + 8.0, float(t.font_size) * 0.65)
				hh = float(t.font_size) * 1.24
				t.z_index = 2
		else:
			var pad: float = 0.16 if is_digit else 0.18
			w = maxf(gw + float(t.font_size) * pad, float(t.font_size) * 0.58) + t.border_w * 2.0
			hh = float(t.font_size) * 1.24 + t.border_w * 2.0

		# 逗号前加一点间距，避免前一张纸片的投影和倾角压住逗号
		if is_comma and i > 0:
			x += 2.5

		t.size = Vector2(w, hh)
		t.pivot_offset = t.size * 0.5
		var y_jit: float = 0.0 if t.bare else float(font_size) * 0.04 * (float((h / 17) % 5) / 4.0 - 0.5)
		var base_y_pos: float = (line_h - hh) * 0.5 + y_jit
		if is_comma:
			# 逗号沉到数字底边附近，不挡左右数字主体，也避免落进黑边里
			base_y_pos = line_h - hh - 5.0
		t.base_pos = Vector2(x, base_y_pos)
		t.position = t.base_pos
		t.rotation = t.base_rot
		add_child(t)
		_tiles.append(t)

		if is_yen:
			x += w + 4.0
		elif is_comma:
			x += w + 2.5
		else:
			x += w + 1.5
		max_h = maxf(max_h, hh)

	var total_w: float = maxf(x - 1.5, 0.0)
	custom_minimum_size = Vector2(total_w, max_h)
	size = custom_minimum_size
	pivot_offset = Vector2(0.0, max_h * 0.5)
	var k: float = 1.0
	if max_width > 0.0 and total_w > max_width:
		k = max_width / total_w
	scale = Vector2(k, k)


## 设定图里每一格的配色：[底色, 字色, 网点, 无底纸(只有字), 角度]
func _preset_style(ch: String, i: int, _from_right: int) -> Array:
	if preset == 1:
		var title_styles: Array = [
			[P5Theme.RED, P5Theme.WHITE, false, false, -3.5],
			[_CREAM_PAPER, P5Theme.INK, false, false, 2.5],
			[P5Theme.BLACK, P5Theme.WHITE, false, false, -2.0],
			[P5Theme.CREAM, P5Theme.INK, true, false, 3.0],
		]
		return title_styles[i % title_styles.size()]
	if ch == "¥":
		return [Color(0, 0, 0, 0), P5Theme.WHITE, false, true, -3.0]
	if ch == ",":
		return [Color(0, 0, 0, 0), P5Theme.RED, false, true, 0.0]
	# 数字从右往左数第几位（跳过逗号），保证老格子样式不变
	var d: int = 0
	for j: int in range(i + 1, _text.length()):
		if _text[j].is_valid_int():
			d += 1
	var money_styles: Array = [
		[P5Theme.BLACK, P5Theme.WHITE, false, false, 2.5],
		[P5Theme.CREAM, P5Theme.RED, false, false, -2.5],
		[_CREAM_PAPER, P5Theme.RED, true, false, 2.0],
		[P5Theme.CREAM, P5Theme.RED, false, false, -2.0],
		[P5Theme.CREAM, P5Theme.RED, true, false, 3.0],
		[P5Theme.RED, P5Theme.WHITE, false, false, -3.0],
		[P5Theme.CREAM, P5Theme.RED, false, false, 2.0],
		[P5Theme.RED, P5Theme.WHITE, false, false, -2.5],
	]
	return money_styles[d % money_styles.size()]


func _kick(i: int, strength: float) -> void:
	if i < 0 or i >= _tiles.size():
		return
	_tiles[i].impulse(strength)
	if i - 1 >= 0:
		_tiles[i - 1].impulse(strength * 0.45)
	if i + 1 < _tiles.size():
		_tiles[i + 1].impulse(strength * 0.45)


func _bump_all(strength: float) -> void:
	for i: int in range(_tiles.size()):
		_tiles[i].impulse(strength * (0.6 + 0.4 * float(i % 2)))


static func _hash(x: int) -> int:
	var h: int = (x * 2654435761) & 0x7fffffff
	h = ((h >> 13) ^ h) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


func _process(delta: float) -> void:
	_t += delta
	for t: _Tile in _tiles:
		t.step(delta, _t, idle_wiggle)


class _Tile:
	extends Control
	var font: Font
	var font_size: int = 40
	var bg: Color
	var fg: Color
	var halftone: bool = false
	var bare: bool = false # 只有字没有纸片（¥ 和逗号）
	var border_w: float = 2.5
	var outline_w: int = 0
	var outline_col: Color = P5Theme.BLACK
	var ch: String = ""
	var base_rot: float = 0.0
	var base_pos: Vector2 = Vector2.ZERO
	var phase: float = 0.0
	# 弹簧：竖直位移与转角
	var _oy: float = 0.0
	var _vy: float = 0.0
	var _orot: float = 0.0
	var _vrot: float = 0.0
	# 滚动
	var _queue: Array[String] = []
	var _delay: float = 0.0
	var _roll_p: float = 0.0
	var _next: String = ""
	var _glyph_oy: float = 0.0
	var _glyph_v: float = 0.0
	var _clip_box: Control = null
	var _glyph: _Glyph = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 用旋转安全的内框遮罩裁剪滚动字，避免溢到黑边和投影上
		if bare:
			_clip_box = Control.new()
			_clip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_clip_box.position = Vector2.ZERO
			_clip_box.size = size
		else:
			_clip_box = _RectMask.new()
			_clip_box.position = Vector2(border_w, border_w)
			_clip_box.size = Vector2(maxf(size.x - border_w * 2.0, 1.0), maxf(size.y - border_w * 2.0, 1.0))
		add_child(_clip_box)

		_glyph = _Glyph.new()
		_glyph.tile = self
		_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glyph.position = Vector2.ZERO
		_glyph.size = _clip_box.size
		_clip_box.add_child(_glyph)

	func roll_to(target: String, delay: float, spins: int) -> void:
		var seq: Array[String] = []
		var cur: String = _next if _next != "" else ch
		if cur.is_valid_int() and target.is_valid_int():
			var a: int = int(cur)
			var b: int = int(target)
			var steps: int = mini((b - a + 10) % 10 + 10 * spins, 12)
			for k: int in range(1, steps + 1):
				seq.append(str((b - steps + k + 100) % 10))
			if seq.is_empty():
				seq.append(target)
		else:
			seq.append(target)
		_queue = seq
		_delay = delay

	func impulse(s: float) -> void:
		_vy -= 220.0 * s
		_vrot += (4.5 if randf() < 0.5 else -4.5) * s

	func step(delta: float, t: float, wiggle: float) -> void:
		# 弹簧回位
		_vy += (-320.0 * _oy - 15.0 * _vy) * delta
		_oy = clampf(_oy + _vy * delta, -12.0, 12.0)
		_vrot += (-260.0 * _orot - 12.0 * _vrot) * delta
		_orot = clampf(_orot + _vrot * delta, -8.0, 8.0)
		var idle_y: float = wiggle * 1.0 * sin(t * 2.1 + phase)
		var idle_r: float = 0.0 if bare else wiggle * deg_to_rad(1.0) * sin(t * 1.4 + phase * 1.7)
		position = base_pos + Vector2(0.0, _oy + idle_y)
		rotation = base_rot + deg_to_rad(_orot) + idle_r
		# 滚动：新数字从上往下滑进来，旧数字往下滑出去
		if _delay > 0.0:
			_delay -= delta
		elif _next == "" and not _queue.is_empty():
			_next = _queue.pop_front()
			_roll_p = 0.0
		if _next != "":
			var dur: float = 0.045 if not _queue.is_empty() else 0.11
			_roll_p += delta / dur
			if _roll_p >= 1.0:
				ch = _next
				_next = ""
				_roll_p = 0.0
				if _queue.is_empty():
					_glyph_v = 180.0 # 最后一格落定时轻微顿一下再弹回
		_glyph_v += (-520.0 * _glyph_oy - 20.0 * _glyph_v) * delta
		_glyph_oy = clampf(_glyph_oy + _glyph_v * delta, -4.0, 4.0)
		if _glyph != null:
			_glyph.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		if bare:
			return
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(Vector2(2.5, 3.5), size), Color(0.0, 0.0, 0.0, 0.72)) # 错位投影
		draw_rect(r, P5Theme.BLACK)
		var inner := r.grow(-border_w)
		draw_rect(inner, bg)
		if halftone:
			var dot_c := Color(bg.r * 0.8, bg.g * 0.8, bg.b * 0.8)
			var step_px: float = 5.0
			var yy: float = inner.position.y + 2.0
			var row: int = 0
			while yy < inner.end.y:
				var xx: float = inner.position.x + 2.0 + (step_px * 0.5 if row % 2 == 1 else 0.0)
				while xx < inner.end.x:
					draw_circle(Vector2(xx, yy), 1.1, dot_c)
					xx += step_px
				yy += step_px
				row += 1

	func draw_glyphs(ci: CanvasItem) -> void:
		var ih: float = ci.size.y
		var base_y: float = ih * 0.5 + float(font_size) * 0.35 + _glyph_oy
		if _next == "":
			_draw_char(ci, ch, base_y)
			return
		# 步距略大于内框高度，起止帧不露边、滚动中段不断档
		var stride: float = ih + float(font_size) * 0.14
		var p: float = _roll_p * _roll_p * (3.0 - 2.0 * _roll_p)
		_draw_char(ci, ch, base_y + p * stride)
		_draw_char(ci, _next, base_y - stride + p * stride)

	func _draw_char(ci: CanvasItem, c: String, y: float) -> void:
		var w: float = font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var x: float = (ci.size.x - w) * 0.5
		if outline_w > 0:
			ci.draw_string_outline(font, Vector2(x, y), c, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_w, outline_col)
		ci.draw_string(font, Vector2(x, y), c, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fg)


class _RectMask:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


class _Glyph:
	extends Control
	var tile: Control = null

	func _draw() -> void:
		if tile != null:
			tile.call("draw_glyphs", self)

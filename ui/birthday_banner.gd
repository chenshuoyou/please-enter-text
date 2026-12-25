extends Control
## 生日祝福横幅（P5 斜切红黑米白底板 + 弹跳奶字 + 彩纸）

const P5_RED := Color(0.843, 0.078, 0.102)
const P5_CREAM := Color(0.949, 0.890, 0.741)
const P5_BLACK := Color(0.055, 0.047, 0.055)
const P5_WHITE := Color(0.98, 0.97, 0.94)

var age := 0.0
var letters: Dictionary = {}
var _font: Font = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = P5Theme.heavy_font()
	for letter in "HAPPYBIRTHDAY":
		if not letters.has(letter):
			letters[letter] = load("res://ui/kit/nailong/letters/%s.png" % letter)


func _process(delta: float) -> void:
	age += delta
	queue_redraw()
	if age > Tuning.NAILONG_BIRTHDAY_DURATION:
		queue_free()


func _draw() -> void:
	var vp: Vector2 = size
	if vp.x < 10.0:
		vp = Vector2(1280.0, 720.0)
	var in_p: float = clampf(age / 0.26, 0.0, 1.0)
	var out_p: float = clampf((Tuning.NAILONG_BIRTHDAY_DURATION - age) / 0.45, 0.0, 1.0)
	var alpha: float = minf(in_p, out_p)
	var ease_in: float = 1.0 - pow(1.0 - in_p, 3.0)

	# 1. P5 斜切剪纸横幅底板（黑底 + 猩红错位背板 + 米白粗描边 + 网点）
	var plate_w: float = 1070.0
	var plate_h: float = 136.0
	var center := Vector2(vp.x * 0.5, 206.0)
	var plate_r := Rect2(-plate_w * 0.5, -plate_h * 0.5, plate_w, plate_h)
	var slant: float = 28.0
	draw_set_transform(center, deg_to_rad(-1.1), Vector2(lerpf(0.25, 1.0, ease_in), lerpf(1.15, 1.0, ease_in)))
	# 猩红错位背板 + 黑外边
	var red_r := Rect2(plate_r.position + Vector2(12.0, 11.0), plate_r.size)
	draw_colored_polygon(P5Theme.slant(red_r.grow(4.5), slant + 2.0), Color(P5_BLACK, alpha))
	draw_colored_polygon(P5Theme.slant(red_r, slant + 1.0), Color(P5_RED, 0.96 * alpha))
	# 主板粗黑外框 + 米白粗描边 + 漆黑内底
	draw_colored_polygon(P5Theme.slant(plate_r.grow(9.0), slant + 2.0), Color(P5_BLACK, alpha))
	draw_colored_polygon(P5Theme.slant(plate_r.grow(4.5), slant + 1.0), Color(P5_CREAM, alpha))
	draw_colored_polygon(P5Theme.slant(plate_r, slant), Color(P5_BLACK, 0.94 * alpha))
	# 内底左侧/右侧猩红斜条 + 网点装饰
	var inner_l := PackedVector2Array([
		Vector2(plate_r.position.x + slant, plate_r.position.y),
		Vector2(plate_r.position.x + slant + 115.0, plate_r.position.y),
		Vector2(plate_r.position.x + 80.0, plate_r.end.y),
		Vector2(plate_r.position.x, plate_r.end.y),
	])
	draw_colored_polygon(inner_l, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.42 * alpha))
	var inner_r := PackedVector2Array([
		Vector2(plate_r.end.x - 80.0, plate_r.position.y),
		Vector2(plate_r.end.x, plate_r.position.y),
		Vector2(plate_r.end.x - slant, plate_r.end.y),
		Vector2(plate_r.end.x - slant - 115.0, plate_r.end.y),
	])
	draw_colored_polygon(inner_r, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.42 * alpha))
	P5Theme.draw_halftone(self, Rect2(plate_r.position.x + 32.0, plate_r.position.y + 8.0, 120.0, plate_h - 16.0), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.35 * alpha), 8.0, 1.8)
	P5Theme.draw_halftone(self, Rect2(plate_r.end.x - 152.0, plate_r.position.y + 8.0, 120.0, plate_h - 16.0), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.35 * alpha), 8.0, 1.8)
	# 上下猩红装饰细线
	draw_line(Vector2(plate_r.position.x + slant + 8.0, plate_r.position.y + 6.0), Vector2(plate_r.end.x - 12.0, plate_r.position.y + 6.0), Color(P5_RED, alpha), 3.0)
	draw_line(Vector2(plate_r.position.x + 12.0, plate_r.end.y - 6.0), Vector2(plate_r.end.x - slant - 8.0, plate_r.end.y - 6.0), Color(P5_RED, alpha), 3.0)

	# 右下角小号米白斜切标签
	var f: Font = _font if _font != null else P5Theme.heavy_font()
	var sub_txt := "★ 生日快乐 · 赠送保底金卡 ★"
	var sub_sz: Vector2 = f.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)
	var badge_r := Rect2(plate_r.end.x - sub_sz.x - 66.0, plate_r.end.y - 12.0, sub_sz.x + 36.0, 28.0)
	draw_colored_polygon(P5Theme.slant(Rect2(badge_r.position + Vector2(4.0, 4.0), badge_r.size), 9.0), Color(P5_RED, alpha))
	draw_colored_polygon(P5Theme.slant(badge_r.grow(3.0), 9.5), Color(P5_BLACK, alpha))
	draw_colored_polygon(P5Theme.slant(badge_r, 9.0), Color(P5_CREAM, alpha))
	draw_string(f, Vector2(badge_r.position.x + 18.0, badge_r.position.y + 20.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(P5_BLACK, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 弹跳奶字 HAPPY BIRTHDAY（贴在横幅底板正中）
	var word := "HAPPY BIRTHDAY"
	var step_x: float = 70.0
	var total_w: float = float(word.length() - 1) * step_x + 66.0
	var start_x: float = vp.x * 0.5 - total_w * 0.5
	for i in word.length():
		if word[i] == " " or age < float(i) * Tuning.NAILONG_LETTER_DELAY:
			continue
		var tex: Texture2D = letters[word[i]]
		var bounce := absf(sin((age - float(i) * Tuning.NAILONG_LETTER_DELAY) * 5.0)) * 12.0
		var letter_size := Vector2(tex.get_size()) * minf(66.0 / tex.get_width(), 98.0 / tex.get_height())
		var pos := Vector2(start_x + float(i) * step_x, 156.0 - bounce) + (Vector2(66.0, 98.0) - letter_size) * 0.5
		draw_texture_rect(tex, Rect2(pos, letter_size), false, Color(1, 1, 1, alpha))

	# 3. P5 剪纸彩纸碎屑
	var confetti_cols: Array[Color] = [P5_RED, P5_CREAM, Color(0.98, 0.78, 0.22), P5_WHITE]
	for i in 90:
		var p := Vector2(fmod(i * 97.0 + sin(age * 1.5 + i) * 18.0, vp.x), fmod(age * 115.0 + i * 31.0, vp.y))
		draw_set_transform(p, age * 1.6 + i)
		var col: Color = confetti_cols[i % confetti_cols.size()]
		var piece := PackedVector2Array([Vector2(-3.5, -6.0), Vector2(4.5, -5.0), Vector2(3.5, 6.0), Vector2(-4.5, 5.0)])
		draw_colored_polygon(piece, Color(P5_BLACK, 0.75 * alpha))
		draw_set_transform(p, age * 1.6 + i, Vector2(0.75, 0.75))
		draw_colored_polygon(piece, Color(col, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

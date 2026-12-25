class_name StarBurstControl
extends Control
## 连击用的爆炸星徽章：黑色锯齿外圈 + 红色锯齿内芯，慢慢转动，尖角长短不一。

@export var points: int = 13
@export var inner_ratio: float = 0.62

var big: String = "" # "x7"
var small: String = "连击"
var sub: String = "" # 倍率，没有就空
var big_color: Color = Color.WHITE
var _t: float = 0.0
var _lengths: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(points):
		_lengths.append(rng.randf_range(0.82, 1.08))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var rot: float = 0.06 * sin(_t * 1.3)
	draw_set_transform(c, rot, Vector2.ONE)
	draw_texture_rect(P5Kit.BURST, Rect2(-c, size), false)
	if big != "":
		var f: Font = P5Theme.heavy_font()
		draw_set_transform(c + Vector2(0.0, -2.0), rot - 0.1, Vector2.ONE)
		var bw: float = f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 40).x
		var sw: float = f.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x
		var x0: float = -(bw + sw + 2.0) * 0.5
		draw_string_outline(f, Vector2(x0, 12.0), big, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 40, 8, Color.BLACK)
		draw_string(f, Vector2(x0, 12.0), big, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 40, big_color)
		draw_string_outline(f, Vector2(x0 + bw + 2.0, 14.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, 6, Color.BLACK)
		draw_string(f, Vector2(x0 + bw + 2.0, 14.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color.WHITE)
		if sub != "":
			var uw: float = f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
			draw_string_outline(f, Vector2(-uw * 0.5 + 8.0, 34.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, 5, Color.BLACK)
			draw_string(f, Vector2(-uw * 0.5 + 8.0, 34.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, P5Theme.CREAM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

extends Node
## 录宣传片开头：主界面放一会儿，鼠标移到「开始游戏」点下去。只给 film_title.sh 用

const Title := preload("res://title/title.gd")
const COME := 2.6 # 鼠标几秒时进画面
const CLICK := 4.4

var _t: Control
var _now: float = 0.0
var _arrow: Polygon2D
var _pressed: bool = false
var _still: CanvasLayer # 碎片后面露出来的那张空白线稿（下一镜的第一帧）


func _ready() -> void:
	get_window().content_scale_size = Vector2i(1280, 720) # 录 1080p 时照 720 排版放大
	Title.stay = true
	_t = load("res://title/title.tscn").instantiate()
	add_child(_t)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 27), Vector2(6.4, 21), Vector2(10.6, 30.4), Vector2(15.2, 28.4), Vector2(11, 19.2), Vector2(19.6, 19.2)])
	_arrow = Polygon2D.new()
	_arrow.polygon = pts
	_arrow.color = Color.WHITE
	_arrow.antialiased = true
	var edge := Line2D.new()
	edge.points = pts
	edge.closed = true
	edge.width = 2.4
	edge.default_color = Color(0.06, 0.05, 0.06)
	edge.joint_mode = Line2D.LINE_JOINT_ROUND
	edge.antialiased = true
	_arrow.add_child(edge)
	_arrow.visible = false
	layer.add_child(_arrow)


func _show_still() -> void:
	_arrow.visible = false
	var bus: int = AudioServer.get_bus_index("Music")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, true) # 玻璃一碎，曲子也停
	_still = CanvasLayer.new()
	_still.layer = 110
	add_child(_still)
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(Image.load_from_file("D:/ai/claude_work/zawu_trailer/v05/rec/still_open.png"))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_now += delta
	if _still != null:
		return
	if _t._comic != null:
		_show_still()
		return
	var vp: Vector2 = _t.get_viewport_rect().size
	var goal: Vector2 = _t._item_rect(0).get_center() + Vector2(52.0, 8.0)
	var k: float = clampf((_now - COME) / (CLICK - COME - 0.45), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var from := Vector2(vp.x * 0.86, vp.y * 1.02)
	var at: Vector2 = from.lerp(goal, k) + Vector2(0.0, -70.0 * sin(k * PI))
	_arrow.visible = _now > COME
	_arrow.position = at
	var hit: float = 1.0 - clampf(absf(_now - CLICK) / 0.09, 0.0, 1.0)
	_arrow.scale = Vector2.ONE * (1.35 - 0.25 * hit)
	if _pressed or _now < COME:
		return
	var mv := InputEventMouseMotion.new()
	mv.position = at
	get_viewport().push_input(mv, true)
	if _now >= CLICK:
		_pressed = true
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = true
		b.position = at
		get_viewport().push_input(b, true)

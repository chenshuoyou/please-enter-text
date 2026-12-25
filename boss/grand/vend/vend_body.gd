class_name VendBody
extends MidBody
## 贩卖机：亮着灯的饮料机，取货口就是嘴。

const RED := Color("#d8343c")
const LINE := Color("#170f1c")
const DRINK := [Color("#ffcf3a"), Color("#3fb6e8"), Color("#ff7a4a"), Color("#62c96a")]

var mood: Color = Color("#fff2c8") # 橱窗灯的颜色：热饮橙，冷饮蓝
var _win: ShaderMaterial
var _btn: Array[ShaderMaterial] = []
var _jaw: Node3D
var _eyes: Array[Node3D] = []
var price: Label3D
var open: float = 0.0


func _build() -> void:
	turn_max = 0.6
	lean_back = 0.26
	hip = 0.55
	wide = 0.75
	poses = {
		"stand": {"l": Vector3(0, 0, -0.22), "r": Vector3(0, 0, 0.22)},
		"shake": {"l": Vector3(0, 0, -2.5), "r": Vector3(0, 0, 2.5)},
		"spit": {"waist": Vector3(0.28, 0, 0), "l": Vector3(0.6, 0, -0.6), "r": Vector3(0.6, 0, 0.6)},
		"point": {"r": Vector3(-1.6, 0, 0.2), "l": Vector3(0, 0, -0.4), "waist": Vector3(0, -0.2, 0)},
		"limp": {"waist": [Vector3(0.32, 0, 0.22), Vector3(0, -0.3, 0)], "l": Vector3(0.3, 0, -0.1), "r": Vector3(0.3, 0, 0.1)},
	}
	var red: ShaderMaterial = paint(RED, 0.07, {}, LINE)
	var ink: ShaderMaterial = paint(LINE, 0.0, {}, LINE)
	var steel: ShaderMaterial = paint(Color("#c9ced8"), 0.045, {}, LINE)
	var waist: Node3D = joint("waist", Vector3(0, hip, 0))
	add(ToyKit.box(2.7, 3.9, 1.5, 0.14), red, Vector3(0, 1.95, 0), waist)
	add(ToyKit.box(2.9, 0.30, 1.66, 0.06), steel, Vector3(0, 0.16, 0), waist)
	# 橱窗
	_win = paint(mood, 0.0, {"pat": 4}, LINE)
	add(ToyKit.box(1.74, 1.86, 0.08, 0.06), ink, Vector3(-0.30, 2.18, 0.76), waist)
	add(ToyKit.box(1.62, 1.74, 0.06, 0.05), _win, Vector3(-0.30, 2.18, 0.80), waist)
	for y: int in range(3):
		add(ToyKit.box(1.62, 0.06, 0.22), steel, Vector3(-0.30, 1.40 + 0.58 * y, 0.88), waist)
		for x: int in range(4):
			var m: ShaderMaterial = paint(DRINK[(x + y) % 4], 0.03, {}, LINE)
			add(ToyKit.tube(0.14, 0.14, 0.40, 10), m, Vector3(-0.90 + 0.40 * x, 1.63 + 0.58 * y, 0.92), waist)
	# 右边一条：价钱、按钮、投币口
	add(ToyKit.box(0.56, 0.40, 0.06, 0.04), ink, Vector3(0.95, 2.86, 0.77), waist)
	price = ToyKit.text("¥3", 0.34, Color("#7dff9a"), Color(0, 0, 0, 0))
	price.position = Vector3(0.95, 2.86, 0.83)
	waist.add_child(price)
	for i: int in range(3):
		var b: ShaderMaterial = paint(DRINK[i], 0.0, {"pat": 4}, LINE)
		add(ToyKit.tube(0.13, 0.13, 0.10, 12), b, Vector3(0.95, 2.42 - 0.36 * i, 0.79), waist, Vector3(PI * 0.5, 0, 0))
		_btn.append(b)
	add(ToyKit.box(0.10, 0.34, 0.08), ink, Vector3(0.95, 1.32, 0.78), waist)
	# 招牌上的眼睛
	add(ToyKit.box(2.4, 0.64, 0.10, 0.10), paint(Color("#fff6e2"), 0.04, {}, LINE), Vector3(0, 3.48, 0.76), waist)
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.46 * s, 3.48, 0.82)
		waist.add_child(e)
		add(ToyKit.ball(0.19, 1.2, 12), ink, Vector3.ZERO, e)
		add(ToyKit.ball(0.06, 1.0, 8), paint(Color.WHITE, 0.0, {"pat": 4}), Vector3(0.05, 0.08, 0.16), e)
		add(ToyKit.box(0.50, 0.11, 0.08), ink, Vector3(0, 0.27, 0.06), e, Vector3(0, 0, 0.30 * s))
		_eyes.append(e)
	# 取货口：嘴
	add(ToyKit.box(1.90, 0.66, 0.08, 0.06), ink, Vector3(-0.20, 0.72, 0.77), waist)
	_jaw = joint("jaw", Vector3(-0.20, 1.02, 0.82), waist)
	add(ToyKit.box(1.80, 0.52, 0.07, 0.05), steel, Vector3(0, -0.28, 0), _jaw)
	for s: float in [-1.0, 1.0]: # 胳膊是一串易拉罐
		var arm: Node3D = joint("l" if s < 0.0 else "r", Vector3(1.45 * s, 2.55, 0), waist)
		for i: int in range(3):
			add(ToyKit.tube(0.20, 0.20, 0.46, 12), paint(DRINK[i] if s < 0.0 else DRINK[3 - i], 0.045, {}, LINE), Vector3(0, -0.25 - 0.50 * i, 0), arm)
		add(ToyKit.ball(0.30, 1.0, 12), steel, Vector3(0, -1.66, 0), arm)
	_feet(steel, ToyKit.box(0.80, 0.34, 0.95, 0.10), ink, 0.16)


func _anim(delta: float) -> void:
	super._anim(delta)
	_win.set_shader_parameter("col", mood)
	_win.set_shader_parameter("lit", 0.86 + 0.14 * sin(t * 7.0))
	for i: int in range(3):
		_btn[i].set_shader_parameter("lit", 1.0 if int(t * 5.0) % 3 == i else 0.25)
	open = move_toward(open, 0.0, delta * 2.2)
	_jaw.rotation.x = -1.35 * clampf(open * 2.0, 0.0, 1.0)
	for e: Node3D in _eyes:
		e.scale.y = 0.12 if fmod(t, 3.7) < 0.10 else 1.0

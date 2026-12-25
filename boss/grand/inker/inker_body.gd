class_name InkerBody
extends ToyBody
## 主笔：一支活过来的蘸水笔。笔尖当脚一蹦一蹦，歪戴贝雷帽，两只飘着的白手套，左手墨水瓶，右手指人。

const INK := Color("#1a1524")
const PAPER := Color("#fdf7ea")
const HOT := Color("#ff3d6e")
const TEAL := Color("#17a7b8")
const GOLD := Color("#f4bf3a")

var _hop: float = 0.0
var _eyes: Array[Node3D] = []
var _pupil: Array[Node3D] = []
var _brow: Array[Node3D] = []
var _sweat: Array[Node3D] = []
var mad: float = 0.0
var tired: float = 0.0
var _blink: float = 2.0


func _build() -> void:
	turn_max = 0.65
	lean_back = 0.20
	poses = {
		"stand": {"l": [Vector3(0, 0, 0.1), Vector3.ZERO], "r": [Vector3.ZERO, Vector3.ZERO]},
		"raise": {"pen": Vector3(-0.22, 0, 0.06), "l": [Vector3(0, 0, 0.5), Vector3(0.1, 1.7, 0)], "r": [Vector3(0, 0, -0.5), Vector3(-0.1, 1.9, 0)]},
		"write": {"pen": Vector3(0.42, 0, 0.30), "l": [Vector3(0, 0, 0.2), Vector3(-0.2, 0.5, 0)], "r": [Vector3(0, 0.4, -0.8), Vector3(0.1, 0.6, 0.6)]},
		"point": {"pen": Vector3(0.10, 0.2, -0.16), "l": [Vector3(0, 0, 0.2), Vector3(0, 0.1, -0.2)], "r": [Vector3(0, -0.3, 0.5), Vector3(0.4, 1.0, 0.7)]},
		"dash": {"pen": Vector3(0.95, 0, 0), "l": [Vector3(-0.8, 0, 0), Vector3(0.2, 0.7, -0.8)], "r": [Vector3(-0.8, 0, 0), Vector3(-0.2, 0.7, -0.8)]},
		"splash": {"pen": Vector3(0.30, -0.5, -0.45), "l": [Vector3(1.6, 0, 0.6), Vector3(0.6, 1.0, 1.1)], "r": [Vector3(0, 0, 0.4), Vector3(0, 0.2, -0.3)]},
		"limp": {"pen": Vector3(0.10, 0, 0.62), "l": [Vector3(0.4, 0, 0.6), Vector3(-0.3, -1.3, 0.3)], "r": [Vector3(0.4, 0, -0.6), Vector3(0.7, -1.5, 0.3)]},
	}
	var pen: Node3D = joint("pen", Vector3(0, 0.02, 0))
	var line := 0.06
	# 笔尖
	var nib: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.10, 0.16), Vector2(0.40, 0.95), Vector2(0.46, 1.25), Vector2(0.40, 1.55), Vector2(-0.40, 1.55), Vector2(-0.46, 1.25), Vector2(-0.40, 0.95), Vector2(-0.10, 0.16)])
	add(ToyKit.extrude(nib, 0.30), paint(Color("#dfe3ea"), line, {"dark": Color("#8d93a8")}, INK), Vector3.ZERO, pen)
	add(ToyKit.box(0.05, 0.85, 0.02), paint(INK, 0.0), Vector3(0, 0.50, 0.16), pen)
	add(ToyKit.tube(0.10, 0.10, 0.03, 12), paint(INK, 0.0), Vector3(0, 0.98, 0.155), pen, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.box(0.14, 0.34, 0.31), paint(INK, 0.0), Vector3(0, 0.12, 0), pen)
	# 金圈 + 笔杆
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 1.98), Vector2(0.58, 1.98), Vector2(0.64, 1.88), Vector2(0.58, 1.76), Vector2(0.62, 1.66), Vector2(0.50, 1.42), Vector2(0, 1.42)]), 20), paint(GOLD, line, {"dark": Color("#b9751e")}, INK), Vector3.ZERO, pen)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 4.75), Vector2(0.62, 4.75), Vector2(0.80, 4.45), Vector2(0.88, 3.6), Vector2(0.84, 2.7), Vector2(0.56, 1.95), Vector2(0, 1.95)]), 22, 50.0), paint(PAPER, line, {"pat": 1, "dark": Color("#a89dbb")}, INK), Vector3.ZERO, pen)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 2.75), Vector2(0.94, 2.72), Vector2(0.97, 2.55), Vector2(0.86, 2.40), Vector2(0, 2.38)]), 22, 50.0), paint(TEAL, line, {}, INK), Vector3.ZERO, pen) # 围巾
	var tail: Node3D = joint("tail", Vector3(0.55, 2.5, 0.72), pen)
	add(ToyKit.extrude(PackedVector2Array([Vector2(-0.18, 0.1), Vector2(0.18, 0.1), Vector2(0.30, -0.95), Vector2(0.05, -0.80), Vector2(-0.16, -1.0)]), 0.12), paint(TEAL, 0.045, {}, INK), Vector3.ZERO, tail)
	# 脸
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.36 * s, 3.72, 0.80)
		e.rotation.y = 0.30 * s
		pen.add_child(e)
		add(ToyKit.tube(0.34, 0.34, 0.08, 18), paint(Color.WHITE, 0.035, {}, INK), Vector3.ZERO, e, Vector3(PI * 0.5, 0, 0))
		var pu := Node3D.new()
		pu.position = Vector3(-0.04 * s, 0, 0.06)
		e.add_child(pu)
		add(ToyKit.tube(0.15, 0.15, 0.05, 14), paint(INK, 0.0), Vector3.ZERO, pu, Vector3(PI * 0.5, 0, 0))
		add(ToyKit.tube(0.05, 0.05, 0.05, 8), paint(Color.WHITE, 0.0), Vector3(0.05, 0.06, 0.02), pu, Vector3(PI * 0.5, 0, 0))
		var b := Node3D.new()
		b.position = Vector3(0.37 * s, 4.16, 0.86)
		pen.add_child(b)
		add(ToyKit.box(0.62, 0.15, 0.10), paint(INK, 0.0), Vector3.ZERO, b)
		_eyes.append(e)
		_pupil.append(pu)
		_brow.append(b)
		var w: MeshInstance3D = add(ToyKit.ball(0.12, 1.5, 10), paint(Color("#8fe4f2"), 0.03, {}, INK), Vector3(0.95 * s, 4.3, 0.45), pen)
		w.visible = false
		_sweat.append(w)
	add(ToyKit.box(0.42, 0.07, 0.05), paint(INK, 0.0), Vector3(0.05, 3.18, 0.90), pen, Vector3(0, 0, 0.12))
	# 贝雷帽
	var hat: Node3D = joint("hat", Vector3(0, 4.68, 0), pen)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.58), Vector2(0.55, 0.52), Vector2(1.08, 0.28), Vector2(1.16, 0.08), Vector2(0.80, -0.08), Vector2(0, -0.10)]), 22, 60.0), paint(HOT, line, {"dark": Color("#a81f4d")}, INK), Vector3(0.18, 0.02, 0.0), hat, Vector3(0, 0, -0.24))
	add(ToyKit.tube(0.06, 0.08, 0.28, 8), paint(HOT, 0.04, {}, INK), Vector3(0.30, 0.68, 0), hat, Vector3(0, 0, -0.24))
	# 左手 + 墨水瓶
	var l: Node3D = joint("l", Vector3(-1.45, 2.35, 0.5))
	_glove(l, -1.0)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.42), Vector2(0.22, 0.42), Vector2(0.22, 0.26), Vector2(0.42, 0.16), Vector2(0.44, -0.34), Vector2(0, -0.36)]), 16), paint(Color("#2b2340"), 0.045, {"dark": Color("#15101f")}, INK), Vector3(-0.05, 0.62, 0.05), l)
	var tag: Label3D = ToyKit.text("墨", 0.46, PAPER)
	tag.position = Vector3(-0.05, 0.54, 0.52)
	l.add_child(tag)
	# 右手：伸出一根食指
	var r: Node3D = joint("r", Vector3(1.45, 2.35, 0.5))
	_glove(r, 1.0)
	add(ToyKit.ball(0.13, 2.3, 10), paint(Color.WHITE, 0.045, {"dark": Color("#b7aec8")}, INK), Vector3(0.10, 0.52, 0.10), r, Vector3(0.25, 0, -0.1))


func _glove(to: Node3D, s: float) -> void:
	var w: ShaderMaterial = paint(Color.WHITE, 0.05, {"dark": Color("#b7aec8")}, INK)
	add(ToyKit.ball(0.36, 0.92, 14), w, Vector3.ZERO, to)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.10), Vector2(0.27, 0.10), Vector2(0.31, 0.0), Vector2(0.27, -0.10), Vector2(0, -0.10)]), 14), w, Vector3(0, -0.36, 0), to)
	for i: int in range(3):
		add(ToyKit.ball(0.12, 1.25, 8), w, Vector3((-0.18 + 0.18 * i), 0.10, 0.28), to)
	add(ToyKit.ball(0.12, 1.4, 8), w, Vector3(-0.30 * s, 0.10, 0.12), to, Vector3(0, 0, 0.7 * s))


func _anim(delta: float) -> void:
	var k: float = clampf(speed / 3.0, 0.0, 1.0)
	_hop += delta * (3.4 + 6.5 * k)
	var up: float = absf(sin(_hop))
	var pen: Node3D = joints["pen"]
	var act: bool = _pose == "stand"
	if act:
		pen.position.y += up * (0.10 + 0.75 * k)
		pen.rotation.x += 0.22 * k
		pen.rotation.z += sin(_hop) * (0.05 + 0.13 * k)
	var sq: float = (1.0 - up) * 0.07 * (1.0 if act else 0.0)
	pen.scale = Vector3(1.0 + sq, 1.0 - sq * 1.4, 1.0 + sq)
	(joints["hat"] as Node3D).position.y += up * 0.10 * (k if act else 0.0)
	(joints["tail"] as Node3D).rotation = Vector3(-0.2 - 0.9 * k, 0, 0.25 + sin(t * 5.0) * 0.18)
	(joints["l"] as Node3D).position.y += sin(t * 2.3) * 0.14
	(joints["r"] as Node3D).position.y += sin(t * 2.3 + 1.6) * 0.14
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.8, 4.0)
	for i: int in range(2):
		var s: float = -1.0 if i == 0 else 1.0
		_eyes[i].scale.y = 0.12 if _blink < 0.10 else (1.0 - 0.45 * tired)
		_pupil[i].position.y = -0.10 * tired + sin(t * 1.3) * 0.02
		_brow[i].rotation.z = -s * (0.05 + 0.42 * mad - 0.55 * tired) * -1.0
		_brow[i].position.y = 4.16 - 0.10 * mad + 0.04 * tired
		var w: Node3D = _sweat[i]
		w.visible = tired > 0.3
		var f: float = fmod(t * 1.4 + 0.5 * i, 1.0)
		w.position = Vector3((0.95 + 0.35 * f) * s, 4.35 + 0.5 * f - 1.6 * f * f, 0.45)

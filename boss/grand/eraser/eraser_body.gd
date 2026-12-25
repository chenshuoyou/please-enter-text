class_name EraserBody
extends MidBody
## 橡皮大王：一块用旧了的大橡皮，左手修正带，右手涂改液，两条腿是铅笔头。

const PINK := Color("#ff9fb8")
const NAVY := Color("#2f3f78")
const LINE := Color("#221626")

var mad: float = 0.0
var worn: float = 0.0 # 磨掉多少
var _eyes: Array[Node3D] = []
var _brow: Array[Node3D] = []
var _mouth: MeshInstance3D
var _wheel: Node3D
var _low: Node3D
var _crumbs: Array[Node3D] = []


func _build() -> void:
	turn_max = 0.62
	lean_back = 0.26
	hip = 0.9
	wide = 0.72
	poses = {
		"stand": {"l": Vector3(0.05, 0, -0.30), "r": Vector3(0.05, 0, 0.30)},
		"run": {"waist": Vector3(0.12, 0, 0), "l": Vector3(0.4, 0, -0.4), "r": Vector3(0.4, 0, 0.4)},
		"raise": {"l": Vector3(0, 0, -2.6), "r": Vector3(0, 0, 2.6), "waist": [Vector3(-0.25, 0, 0), Vector3(0, 0.2, 0)]},
		"slam": {"l": Vector3(0.5, 0, -1.0), "r": Vector3(0.5, 0, 1.0), "waist": [Vector3(0.75, 0, 0), Vector3(0, -0.35, 0.4)]},
		"rub": {"waist": [Vector3(0.95, 0, 0), Vector3(0, -0.45, 0.5)], "l": Vector3(0.9, 0, -0.7), "r": Vector3(0.9, 0, 0.7)},
		"pour": {"r": Vector3(-1.5, 0, 0.3), "l": Vector3(0, 0, -0.5), "waist": Vector3(0.05, -0.3, 0)},
		"tape": {"l": Vector3(-1.4, 0, -0.3), "r": Vector3(0, 0, 0.5), "waist": Vector3(0.05, 0.3, 0)},
		"limp": {"waist": [Vector3(0.25, 0, 0.32), Vector3(0, -0.6, 0)], "l": Vector3(0.3, 0, -0.1), "r": Vector3(0.3, 0, 0.1)},
	}
	var pink: ShaderMaterial = paint(PINK, 0.07, {}, LINE)
	var ink: ShaderMaterial = paint(LINE, 0.0, {}, LINE)
	var navy: ShaderMaterial = paint(NAVY, 0.055, {}, LINE)
	var cream: ShaderMaterial = paint(Color("#fbf6ea"), 0.055, {}, LINE)
	var waist: Node3D = joint("waist", Vector3(0, hip, 0))
	_low = Node3D.new()
	waist.add_child(_low)
	add(ToyKit.box(2.55, 1.10, 1.45, 0.30), pink, Vector3(0, 0.50, 0), _low)
	add(ToyKit.box(1.90, 0.34, 1.20, 0.16), paint(PINK.darkened(0.30), 0.0, {}, LINE), Vector3(0.1, -0.02, 0), _low) # 擦黑的底
	# 纸套
	add(ToyKit.box(2.72, 0.62, 1.62, 0.05), navy, Vector3(0, 1.22, 0), waist)
	add(ToyKit.box(2.72, 0.46, 1.62, 0.05), cream, Vector3(0, 1.76, 0), waist)
	add(ToyKit.box(2.72, 0.30, 1.62, 0.05), navy, Vector3(0, 2.14, 0), waist)
	var tag: Label3D = ToyKit.text("4B", 0.42, Color.WHITE, Color(0, 0, 0, 0))
	tag.position = Vector3(-0.78, 1.22, 0.86)
	waist.add_child(tag)
	# 头：上半块橡皮
	var head: Node3D = joint("head", Vector3(0, 2.28, 0), waist)
	add(ToyKit.box(2.50, 1.75, 1.42, 0.34), pink, Vector3(0, 0.86, 0), head)
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.52 * s, 0.98, 0.70)
		head.add_child(e)
		add(ToyKit.ball(0.27, 1.2, 14), paint(Color.WHITE, 0.045, {}, LINE), Vector3.ZERO, e)
		add(ToyKit.ball(0.12, 1.1, 10), ink, Vector3(-0.05 * s, 0.0, 0.21), e)
		_eyes.append(e)
		var b := Node3D.new()
		b.position = Vector3(0.54 * s, 1.36, 0.80)
		head.add_child(b)
		add(ToyKit.box(0.72, 0.19, 0.12), ink, Vector3.ZERO, b)
		_brow.append(b)
	_mouth = add(ToyKit.box(0.92, 0.30, 0.10, 0.12), paint(Color("#7a1f3d"), 0.03, {}, LINE), Vector3(0, 0.40, 0.72), head)
	# 头顶一撮橡皮屑当王冠
	for i: int in range(7):
		var a: float = lerpf(-1.0, 1.0, i / 6.0)
		var q := Node3D.new()
		q.position = Vector3(a, 1.72, randf_range(-0.3, 0.3))
		q.rotation.z = -a * 0.6
		head.add_child(q)
		add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.62), Vector2(0.10, 0.40), Vector2(0.17, 0.12), Vector2(0.10, 0.0), Vector2(0, 0)]), 8), paint(PINK.lerp(Color("#8a8494"), 0.45), 0.035, {}, LINE), Vector3.ZERO, q)
		_crumbs.append(q)
	# 左手：修正带
	var l: Node3D = joint("l", Vector3(-1.45, 1.95, 0.1), waist)
	add(ToyKit.tube(0.13, 0.13, 0.9, 8), ink, Vector3(0, -0.42, 0), l)
	var teal: ShaderMaterial = paint(Color("#38b8b0"), 0.055, {}, LINE)
	add(ToyKit.box(0.62, 1.30, 0.50, 0.24), teal, Vector3(0, -1.35, 0.1), l)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, -1.20, 0.38)
	l.add_child(_wheel)
	add(ToyKit.tube(0.30, 0.30, 0.12, 8), cream, Vector3.ZERO, _wheel, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.tube(0.12, 0.12, 0.16, 6), ink, Vector3.ZERO, _wheel, Vector3(PI * 0.5, 0, 0))
	# 右手：涂改液
	var r: Node3D = joint("r", Vector3(1.45, 1.95, 0.1), waist)
	add(ToyKit.tube(0.13, 0.13, 0.9, 8), ink, Vector3(0, -0.42, 0), r)
	add(ToyKit.tube(0.36, 0.36, 0.95, 14), cream, Vector3(0, -1.20, 0.05), r)
	add(ToyKit.tube(0.16, 0.36, 0.30, 14), navy, Vector3(0, -1.80, 0.05), r, Vector3(PI, 0, 0))
	add(ToyKit.tube(0.10, 0.14, 0.30, 10), paint(Color("#e8432f"), 0.04, {}, LINE), Vector3(0, -2.08, 0.05), r, Vector3(PI, 0, 0))
	# 腿：铅笔头
	_feet(paint(GOLDEN, 0.045, {}, LINE), ToyKit.box(0.74, 0.40, 0.95, 0.14), navy, 0.19)


const GOLDEN := Color("#f6b92e")


func _anim(delta: float) -> void:
	super._anim(delta)
	mad = move_toward(mad, 0.0, delta * 0.6)
	_wheel.rotation.z -= delta * (1.0 + 9.0 * (1.0 if now() == "tape" else 0.0))
	_low.scale.y = 1.0 - 0.35 * worn
	for i: int in range(2):
		var s: float = -1.0 if i == 0 else 1.0
		_brow[i].rotation.z = (0.22 + 0.35 * mad) * s
		_brow[i].position.y = 1.36 - 0.10 * mad
		_eyes[i].scale.y = 0.12 if fmod(t, 3.9) < 0.10 else 1.0
	_mouth.scale = Vector3(1.0 - 0.15 * mad, 0.7 + 1.4 * mad, 1.0)
	for i: int in range(_crumbs.size()):
		_crumbs[i].rotation.x = sin(t * 3.0 + i) * 0.12

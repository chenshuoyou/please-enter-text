class_name ChatBody
extends MidBody
## 群主：一部戴王冠的手机，脸就在聊天界面上。

const LINE := Color("#12121c")
const GREEN := Color("#3dbb68")
const GOLD := Color("#f7bd2f")

var angry: float = 0.0
var title: Label3D
var typing: Label3D
var badge: Label3D
var _eyes: Array[Node3D] = []
var _brow: Array[Node3D] = []
var _mouth: MeshInstance3D
var _crown: Node3D


func _build() -> void:
	turn_max = 0.6
	lean_back = 0.26
	hip = 0.65
	poses = {
		"stand": {"l": Vector3(0, 0, -0.25), "r": Vector3(0, 0, 0.25)},
		"point": {"r": Vector3(-1.75, 0.2, 0.2), "l": Vector3(0, 0, -0.6), "waist": Vector3(0.06, -0.2, 0)},
		"raise": {"l": Vector3(0, 0, -2.7), "r": Vector3(0, 0, 2.7), "waist": Vector3(-0.12, 0, 0)},
		"swipe": {"r": Vector3(-1.2, 0, -0.9), "l": Vector3(0, 0, -0.5), "waist": Vector3(0, 0.45, -0.10)},
		"limp": {"waist": [Vector3(0.25, 0, 0.28), Vector3(0, -0.3, 0)], "l": Vector3(0.3, 0, -0.1), "r": Vector3(0.3, 0, 0.1)},
	}
	var ink: ShaderMaterial = paint(LINE, 0.0, {}, LINE)
	var waist: Node3D = joint("waist", Vector3(0, hip, 0))
	add(ToyKit.box(2.5, 4.1, 0.52, 0.36), paint(Color("#2b2d42"), 0.07, {}, LINE), Vector3(0, 2.05, 0), waist)
	add(ToyKit.box(2.20, 3.64, 0.08, 0.22), paint(Color("#e9efe9"), 0.0, {"pat": 4}), Vector3(0, 2.05, 0.26), waist)
	add(ToyKit.box(2.20, 0.52, 0.05, 0.10), paint(GREEN, 0.0, {"pat": 4}), Vector3(0, 3.58, 0.31), waist)
	title = ToyKit.text("相亲相爱(500)", 0.25, Color.WHITE, Color(0, 0, 0, 0))
	title.position = Vector3(0, 3.58, 0.36)
	waist.add_child(title)
	add(ToyKit.box(2.0, 0.42, 0.05, 0.12), paint(Color("#ffffff"), 0.02, {}, Color("#b9c4bd")), Vector3(0, 0.58, 0.31), waist)
	typing = ToyKit.text("群主正在输入…", 0.20, Color("#6b7a72"), Color(0, 0, 0, 0))
	typing.position = Vector3(0, 0.58, 0.36)
	waist.add_child(typing)
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.48 * s, 2.34, 0.32)
		waist.add_child(e)
		add(ToyKit.ball(0.25, 1.25, 14), ink, Vector3.ZERO, e)
		add(ToyKit.ball(0.08, 1.0, 8), paint(Color.WHITE, 0.0, {"pat": 4}), Vector3(0.08, 0.12, 0.22), e)
		_eyes.append(e)
		var b := Node3D.new()
		b.position = Vector3(0.50 * s, 2.82, 0.36)
		waist.add_child(b)
		add(ToyKit.box(0.62, 0.15, 0.08), ink, Vector3.ZERO, b)
		_brow.append(b)
	_mouth = add(ToyKit.box(0.80, 0.34, 0.08, 0.14), paint(Color("#d8323e"), 0.03, {}, LINE), Vector3(0, 1.54, 0.34), waist)
	# 王冠
	_crown = joint("crown", Vector3(0, 4.10, 0), waist)
	add(ToyKit.extrude(PackedVector2Array([Vector2(-0.85, 0), Vector2(0.85, 0), Vector2(1.02, 0.86), Vector2(0.48, 0.42), Vector2(0, 1.02), Vector2(-0.48, 0.42), Vector2(-1.02, 0.86)]), 0.42), paint(GOLD, 0.06, {}, LINE), Vector3.ZERO, _crown)
	for x: float in [-1.02, 0.0, 1.02]:
		add(ToyKit.ball(0.13, 1.0, 10), paint(Color("#e8432f"), 0.03, {}, LINE), Vector3(x, 1.05 if x == 0.0 else 0.92, 0), _crown)
	# 未读红点
	add(ToyKit.tube(0.44, 0.44, 0.16, 18), paint(Color("#f0383e"), 0.045, {}, LINE), Vector3(1.22, 3.95, 0.34), waist, Vector3(PI * 0.5, 0, 0))
	badge = ToyKit.text("99+", 0.32, Color.WHITE, Color(0, 0, 0, 0))
	badge.position = Vector3(1.22, 3.95, 0.46)
	waist.add_child(badge)
	var glove: ShaderMaterial = paint(Color("#fffdf6"), 0.05, {}, LINE)
	for s: float in [-1.0, 1.0]:
		var arm: Node3D = joint("l" if s < 0.0 else "r", Vector3(1.28 * s, 2.35, 0.05), waist)
		add(ToyKit.tube(0.10, 0.10, 1.1, 8), ink, Vector3(0, -0.55, 0), arm)
		add(ToyKit.ball(0.32, 0.95, 12), glove, Vector3(0, -1.20, 0.02), arm)
		add(ToyKit.tube(0.10, 0.12, 0.52, 8), glove, Vector3(0.02, -1.62, 0.04), arm)
	_feet(ink, ToyKit.box(0.72, 0.36, 0.95, 0.12), paint(Color("#e8432f"), 0.05, {}, LINE))


func _anim(delta: float) -> void:
	super._anim(delta)
	angry = move_toward(angry, 0.0, delta * 0.7)
	for i: int in range(2):
		var s: float = -1.0 if i == 0 else 1.0
		_brow[i].rotation.z = (0.10 + 0.45 * angry) * s
		_brow[i].position.y = 2.82 - 0.16 * angry
		_eyes[i].scale.y = 0.10 if fmod(t, 4.1) < 0.10 else 1.0 - 0.3 * angry
	_mouth.scale = Vector3(1.0, 0.5 + 1.3 * angry + 0.25 * absf(sin(t * 9.0)) * angry, 1.0)
	_crown.rotation.z += sin(t * 2.6) * 0.05
	badge.scale = Vector3.ONE * (1.0 + 0.12 * maxf(0.0, sin(t * 6.0)))

class_name ClockBody
extends MidBody
## 闹钟怪：双铃闹钟长了腿，两根指针就是它的眉毛和武器。

const RED := Color("#e8432f")
const GOLD := Color("#f6b92e")
const FACE := Color("#fff4dc")
const LINE := Color("#1d1220")

var point: float = -1.0 # 分针指着场上哪个方向（弧度），-1 = 自己走
var ringing: float = 0.0
var asleep: bool = false
var _h: Node3D
var _m: Node3D
var _lids: Array[Node3D] = []
var _bells: Array[Node3D] = []
var _hammer: Node3D
var _mouth: MeshInstance3D


func _build() -> void:
	turn_max = 0.6
	lean_back = 0.30
	hip = 0.8
	poses = {
		"stand": {"l": Vector3(0, 0, -0.35), "r": Vector3(0, 0, 0.35)},
		"wide": {"l": Vector3(0, 0, -1.7), "r": Vector3(0, 0, 1.7)},
		"point": {"l": Vector3(0, 0, -0.5), "r": Vector3(-1.5, 0, 0.3), "waist": Vector3(0.1, -0.15, 0)},
		"jump": {"l": Vector3(0, 0, -2.4), "r": Vector3(0, 0, 2.4), "waist": Vector3(-0.15, 0, 0)},
		"sleep": {"waist": [Vector3(0.10, 0, 0.35), Vector3(0, -0.55, 0)], "l": Vector3(0, 0, -0.1), "r": Vector3(0, 0, 0.1)},
		"limp": {"waist": [Vector3(0.2, 0, -0.3), Vector3(0, -0.6, 0)], "l": Vector3(0.2, 0, -0.1), "r": Vector3(0.2, 0, 0.9)},
	}
	var red: ShaderMaterial = paint(RED, 0.065, {}, LINE)
	var gold: ShaderMaterial = paint(GOLD, 0.055, {}, LINE)
	var ink: ShaderMaterial = paint(LINE, 0.0, {}, LINE)
	var steel: ShaderMaterial = paint(Color("#6d6478"), 0.04, {}, LINE)
	var waist: Node3D = joint("waist", Vector3(0, hip, 0))
	var c: Node3D = joint("case", Vector3(0, 1.45, 0), waist)
	add(ToyKit.tube(1.45, 1.45, 0.95, 28), red, Vector3.ZERO, c, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.tube(1.18, 1.18, 0.10, 28), paint(FACE, 0.0, {}, LINE), Vector3(0, 0, 0.47), c, Vector3(PI * 0.5, 0, 0))
	for i: int in range(12):
		var a: float = TAU * i / 12.0
		add(ToyKit.box(0.09 if i % 3 == 0 else 0.05, 0.24 if i % 3 == 0 else 0.13, 0.05), ink, Vector3(sin(a), cos(a), 0) * 0.98 + Vector3(0, 0, 0.53), c, Vector3(0, 0, -a))
	for s: float in [-1.0, 1.0]: # 眼睛，困的时候眼皮盖下来
		add(ToyKit.ball(0.20, 1.35, 14), ink, Vector3(0.40 * s, 0.18, 0.48), c)
		add(ToyKit.ball(0.07, 1.0, 8), paint(Color.WHITE, 0.0, {"pat": 4}), Vector3(0.40 * s + 0.06, 0.30, 0.66), c)
		var lid := Node3D.new()
		lid.position = Vector3(0.40 * s, 0.20, 0.62)
		c.add_child(lid)
		add(ToyKit.box(0.52, 0.52, 0.12, 0.12), paint(FACE.darkened(0.12), 0.03, {}, LINE), Vector3(0, 0.02, 0), lid)
		_lids.append(lid)
	_mouth = add(ToyKit.ball(0.26, 0.7, 14), ink, Vector3(0, -0.42, 0.46), c)
	_h = Node3D.new()
	_h.position = Vector3(0, 0, 0.72)
	c.add_child(_h)
	add(ToyKit.extrude(PackedVector2Array([Vector2(-0.09, -0.12), Vector2(0.09, -0.12), Vector2(0.09, 0.40), Vector2(0.20, 0.40), Vector2(0, 0.66), Vector2(-0.20, 0.40), Vector2(-0.09, 0.40)]), 0.07), red, Vector3.ZERO, _h)
	_m = Node3D.new()
	_m.position = Vector3(0, 0, 0.82)
	c.add_child(_m)
	add(ToyKit.extrude(PackedVector2Array([Vector2(-0.06, -0.15), Vector2(0.06, -0.15), Vector2(0.05, 0.80), Vector2(0.15, 0.80), Vector2(0, 1.08), Vector2(-0.15, 0.80), Vector2(-0.05, 0.80)]), 0.07), ink, Vector3.ZERO, _m)
	add(ToyKit.ball(0.12, 1.0, 10), gold, Vector3(0, 0, 0.04), _m)
	for s: float in [-1.0, 1.0]: # 双铃
		var bell := Node3D.new()
		bell.position = Vector3(0.86 * s, 1.38, 0)
		bell.rotation.z = -0.52 * s
		c.add_child(bell)
		add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.62), Vector2(0.40, 0.50), Vector2(0.62, 0.18), Vector2(0.66, 0.0), Vector2(0, 0.0)]), 18), gold, Vector3.ZERO, bell)
		add(ToyKit.ball(0.11, 1.0, 8), red, Vector3(0, 0.66, 0), bell)
		_bells.append(bell)
	_hammer = Node3D.new()
	_hammer.position = Vector3(0, 1.40, 0)
	c.add_child(_hammer)
	add(ToyKit.tube(0.05, 0.05, 0.55, 6), steel, Vector3(0, 0.25, 0), _hammer)
	add(ToyKit.tube(0.15, 0.15, 0.34, 10), steel, Vector3(0, 0.56, 0), _hammer, Vector3(0, 0, PI * 0.5))
	for s: float in [-1.0, 1.0]: # 胳膊和白手套
		var arm: Node3D = joint("l" if s < 0.0 else "r", Vector3(1.38 * s, 1.35, 0.05), waist)
		add(ToyKit.tube(0.10, 0.10, 0.95, 8), steel, Vector3(0, -0.50, 0), arm)
		add(ToyKit.ball(0.30, 0.95, 12), paint(Color("#fffaf0"), 0.05, {}, LINE), Vector3(0, -1.08, 0.04), arm)
	_feet(steel, ToyKit.box(0.62, 0.36, 0.85, 0.12), red)


func _anim(delta: float) -> void:
	super._anim(delta)
	ringing = move_toward(ringing, 0.0, delta * 1.2)
	shake = maxf(shake, 0.0)
	var c: Node3D = joints["case"]
	c.rotation.z += sin(t * 52.0) * 0.10 * ringing
	_hammer.rotation.z = sin(t * 52.0) * 0.75 * maxf(ringing, 0.04)
	for i: int in range(2):
		_bells[i].scale = Vector3.ONE * (1.0 + 0.10 * ringing * absf(sin(t * 52.0 + i * 1.6)))
		_lids[i].position.y = lerpf(_lids[i].position.y, 0.20 if asleep else 0.62, 1.0 - exp(-12.0 * delta))
		_lids[i].scale.y = lerpf(_lids[i].scale.y, 1.0 if asleep else 0.35, 1.0 - exp(-12.0 * delta))
	var want: float = -t * 0.9 if point < -0.5 else point - PI
	_m.rotation.z = lerp_angle(_m.rotation.z, want, 1.0 - exp(-14.0 * delta))
	_h.rotation.z = -t * 0.12 - 1.0
	_mouth.scale = Vector3(1.0, 0.35 if asleep else 0.6 + 1.0 * ringing, 1.0)

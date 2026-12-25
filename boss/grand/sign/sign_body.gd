class_name SignBody
extends ToyBody
## 招牌精的身子：圆灯牌当头、营业中灯箱当肚子、箭头灯和「拆」字牌当手、两根歪电线杆当腿。

const HOT := Color("#ff4a9e")
const ICE := Color("#38dcff")
const SUN := Color("#ffd23e")
const CASE := Color("#33265a")
const LINE := Color("#0c0716")

var power: float = 1.0 # 1 通电 0 停电
var _lamps: Array[Dictionary] = [] # {m 材质, l 字, col, buzz}
var _legs: Array[MeshInstance3D] = []
var _feet: Array[Node3D] = []
var _bulbs: Array[ShaderMaterial] = []
var _belly: Label3D
var _mouth: Array[MeshInstance3D] = []
var _eyes: Array[Node3D] = []
var _walk: float = 0.0
var _wire: Array[MeshInstance3D] = []
var _blink: float = 2.0


func _build() -> void:
	turn_max = 0.6
	lean_back = 0.26
	poses = {
		"stand": {"l": Vector3(0, 0, -0.20), "r": Vector3(0, 0, 0.22)},
		"point": {"l": Vector3(-0.2, 0.5, 1.05), "r": Vector3(0.2, 0, 0.35), "waist": Vector3(0.05, 0.25, -0.08)},
		"raise": {"l": Vector3(0, 0, -2.4), "r": Vector3(0, 0, 2.5), "waist": Vector3(-0.22, 0, 0), "head": [Vector3(-0.2, 0, 0), Vector3(0, 0.15, 0)]},
		"slam": {"l": Vector3(0.9, 0, -0.5), "r": Vector3(-1.5, 0, 0.35), "waist": Vector3(0.55, 0, 0), "head": Vector3(0.3, 0, 0)},
		"write": {"l": Vector3(-1.2, 0, 0.3), "r": Vector3(0, 0, 0.4), "waist": Vector3(0.12, 0.2, 0.06)},
		"off": {"waist": [Vector3(0.10, 0, 0), Vector3(0, -0.25, 0)], "l": Vector3(0, 0, -0.05), "r": Vector3(0, 0, 0.05), "head": Vector3(0.12, 0, 0)},
		"limp": {"waist": [Vector3(0.22, 0, 0.20), Vector3(0, -0.85, 0.1)], "l": Vector3(0.1, 0, 0.35), "r": Vector3(0.1, 0, -0.3), "head": [Vector3(0.15, 0, 0.42), Vector3(0.15, -0.2, 0.1)]},
	}
	var steel: ShaderMaterial = paint(Color("#6a6388"), 0.045, {}, LINE)
	var waist: Node3D = joint("waist", Vector3(0, 1.55, 0))
	# 肚子：营业中
	add(ToyKit.box(2.3, 1.9, 0.75, 0.18), paint(CASE, 0.06, {}, LINE), Vector3(0, 1.0, 0), waist)
	_lamp(waist, Vector3(0, 1.0, 0.40), Vector2(1.96, 1.56), HOT, "营业中", 0.60, 0.0)
	_belly = _lamps[-1]["l"]
	# 背后探出来的竖灯箱
	var side: Node3D = joint("side", Vector3(1.05, 1.85, -0.35), waist)
	side.rotation.z = -0.12
	add(ToyKit.box(0.86, 2.5, 0.5, 0.12), paint(CASE, 0.05, {}, LINE), Vector3(0.1, 0.9, 0), side)
	_lamp(side, Vector3(0.1, 0.9, 0.27), Vector2(0.62, 2.24), ICE, "大\n排\n档", 0.62, 1.7)
	# 头：圆灯牌
	var head: Node3D = joint("head", Vector3(-0.25, 2.35, 0.1), waist)
	add(ToyKit.tube(0.16, 0.16, 0.6, 8), steel, Vector3(0, -0.2, 0), head)
	var disc: ArrayMesh = ToyKit.tube(1.02, 1.02, 0.42, 26)
	add(disc, paint(CASE, 0.06, {}, LINE), Vector3(0, 0.95, 0), head, Vector3(PI * 0.5, 0, 0))
	var face: ShaderMaterial = paint(SUN, 0.0, {"pat": 4}, LINE)
	add(ToyKit.tube(0.80, 0.80, 0.10, 26), face, Vector3(0, 0.95, 0.20), head, Vector3(PI * 0.5, 0, 0))
	_lamps.append({"m": face, "l": null, "col": SUN, "buzz": 0.4})
	for i: int in range(12): # 一圈跑马灯泡
		var a: float = TAU * i / 12.0
		var bm: ShaderMaterial = paint(Color("#fff0c0"), 0.0, {"pat": 4}, LINE)
		add(ToyKit.ball(0.085, 1.0, 8), bm, Vector3(cos(a) * 0.91, 0.95 + sin(a) * 0.91, 0.24), head)
		_bulbs.append(bm)
	for s: float in [-1.0, 1.0]:
		var e: Node3D = Node3D.new()
		e.position = Vector3(0.32 * s, 1.12, 0.29)
		head.add_child(e)
		add(ToyKit.tube(0.19, 0.19, 0.05, 16), paint(LINE, 0.0), Vector3.ZERO, e, Vector3(PI * 0.5, 0, 0))
		add(ToyKit.tube(0.07, 0.07, 0.05, 10), paint(Color("#ffffff"), 0.0, {"pat": 4}), Vector3(0.05, 0.05, 0.03), e, Vector3(PI * 0.5, 0, 0))
		_eyes.append(e)
	var pts: Array[Vector2] = [Vector2(-0.42, 0.62), Vector2(-0.22, 0.50), Vector2(0.0, 0.62), Vector2(0.22, 0.50), Vector2(0.42, 0.62)]
	var ink: ShaderMaterial = paint(LINE, 0.0)
	for i: int in range(4): # 折线嘴
		var mi: MeshInstance3D = add(ToyKit.tube(0.045, 0.045, 1.0, 6), ink, Vector3.ZERO, head)
		ToyKit.link(mi, Vector3(pts[i].x, pts[i].y, 0.30), Vector3(pts[i + 1].x, pts[i + 1].y, 0.30))
		_mouth.append(mi)
	# 左手：箭头灯
	var l: Node3D = joint("l", Vector3(-1.2, 1.55, 0.1), waist)
	add(ToyKit.tube(0.10, 0.10, 0.9, 8), steel, Vector3(-0.35, -0.1, 0), l, Vector3(0, 0, -1.2))
	var arrow: PackedVector2Array = PackedVector2Array([Vector2(-0.28, 0.9), Vector2(0.28, 0.9), Vector2(0.28, -0.15), Vector2(0.72, -0.15), Vector2(0, -1.05), Vector2(-0.72, -0.15), Vector2(-0.28, -0.15)])
	var small: PackedVector2Array = PackedVector2Array([Vector2(-0.14, 0.74), Vector2(0.14, 0.74), Vector2(0.14, -0.29), Vector2(0.40, -0.29), Vector2(0, -0.80), Vector2(-0.40, -0.29), Vector2(-0.14, -0.29)])
	var ah: Node3D = Node3D.new()
	ah.position = Vector3(-0.85, -0.65, 0.12)
	l.add_child(ah)
	add(ToyKit.extrude(arrow, 0.36), paint(CASE, 0.055, {}, LINE), Vector3.ZERO, ah)
	var am: ShaderMaterial = paint(ICE, 0.0, {"pat": 4})
	add(ToyKit.extrude(small, 0.08), am, Vector3(0, 0, 0.20), ah)
	_lamps.append({"m": am, "l": null, "col": ICE, "buzz": 3.1})
	# 右手：拆
	var r: Node3D = joint("r", Vector3(1.2, 1.45, 0.25), waist)
	add(ToyKit.tube(0.10, 0.10, 0.9, 8), steel, Vector3(0.35, -0.1, 0), r, Vector3(0, 0, 1.2))
	var rh: Node3D = Node3D.new()
	rh.position = Vector3(0.85, -0.75, 0.12)
	r.add_child(rh)
	add(ToyKit.tube(0.78, 0.78, 0.34, 20), paint(CASE, 0.055, {}, LINE), Vector3.ZERO, rh, Vector3(PI * 0.5, 0, 0))
	var rm: ShaderMaterial = paint(Color("#ff3b30"), 0.0, {"pat": 4})
	add(ToyKit.tube(0.62, 0.62, 0.08, 20), rm, Vector3(0, 0, 0.17), rh, Vector3(PI * 0.5, 0, 0))
	var rl: Label3D = ToyKit.text("拆", 0.86, Color("#fff3e0"), Color(0, 0, 0, 0))
	rl.position = Vector3(0, 0, 0.24)
	rh.add_child(rl)
	_lamps.append({"m": rm, "l": rl, "col": Color("#fff3e0"), "buzz": 5.0})
	# 腿
	for s: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = add(ToyKit.tube(0.13, 0.13, 1.0, 8), steel, Vector3.ZERO, self)
		_legs.append(leg)
		var f: Node3D = Node3D.new()
		add_child(f)
		add(ToyKit.box(0.95, 0.42, 1.05, 0.10), paint(CASE, 0.05, {}, LINE), Vector3(0, 0.22, 0.12), f)
		var fm: ShaderMaterial = paint(SUN if s < 0 else HOT, 0.0, {"pat": 4})
		add(ToyKit.box(0.74, 0.22, 0.06), fm, Vector3(0, 0.23, 0.66), f)
		_lamps.append({"m": fm, "l": null, "col": SUN, "buzz": 7.0 + s})
		_feet.append(f)
	for i: int in range(2): # 耷拉着的电线
		_wire.append(add(ToyKit.tube(0.035, 0.035, 1.0, 6), paint(LINE, 0.0), Vector3.ZERO, waist))


func _lamp(to: Node3D, at: Vector3, size: Vector2, col: Color, s: String, tall: float, buzz: float) -> void:
	var m: ShaderMaterial = paint(col.darkened(0.55), 0.0, {"pat": 4})
	add(ToyKit.box(size.x, size.y, 0.06, 0.12), m, at, to)
	var l: Label3D = ToyKit.text(s, tall, Color("#fff4fb"), Color(col, 0.9))
	l.position = at + Vector3(0, 0, 0.06)
	to.add_child(l)
	_lamps.append({"m": m, "l": l, "col": Color("#fff4fb"), "buzz": buzz})


func say(s: String) -> void:
	_belly.text = s


func _anim(delta: float) -> void:
	_walk += delta * (3.0 + speed * 1.9) * (1.0 if speed > 0.4 else 0.0)
	var k: float = clampf(speed / 3.0, 0.0, 1.0)
	var waist: Node3D = joints["waist"]
	waist.position.y += absf(sin(_walk)) * 0.16 * k + sin(t * 2.2) * 0.03
	waist.rotation.z += sin(_walk) * 0.09 * k
	(joints["head"] as Node3D).rotation.z += sin(t * 1.7) * 0.05 - sin(_walk) * 0.10 * k
	(joints["side"] as Node3D).rotation.z += -0.12 + sin(t * 2.9) * 0.02
	for i: int in range(2):
		var s: float = -1.0 if i == 0 else 1.0
		var ph: float = _walk + PI * i
		var f := Vector3(0.72 * s, maxf(0.0, sin(ph)) * 0.55 * k, cos(ph) * 0.55 * k + 0.1)
		_feet[i].position = f
		_feet[i].rotation.x = -maxf(0.0, sin(ph)) * 0.4 * k
		ToyKit.link(_legs[i], f + Vector3(0, 0.35, 0), waist.position + waist.basis * Vector3(0.55 * s, 0.12, 0))
	ToyKit.link(_wire[0], Vector3(-0.8, 0.1, 0.30), Vector3(-0.62 + sin(t * 3.0) * 0.06 - sin(_walk) * 0.2 * k, -0.62, 0.36))
	ToyKit.link(_wire[1], Vector3(0.6, 0.1, 0.30), Vector3(0.78 + sin(t * 2.6 + 1.0) * 0.06 - sin(_walk) * 0.2 * k, -0.42, 0.36))
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.6, 3.6)
	for e: Node3D in _eyes:
		e.scale.y = 0.15 if _blink < 0.12 else 1.0
	for i: int in range(_bulbs.size()):
		_bulbs[i].set_shader_parameter("lit", power * (1.0 if posmod(i - int(t * 9.0), 3) == 0 else 0.25))
	for i: int in range(_lamps.size()):
		var q: Dictionary = _lamps[i]
		var tt: float = t * 11.0 + float(q["buzz"]) * 9.0
		var broke: bool = i == 1 and fmod(tt, 37.0) < 5.0 and fmod(tt, 2.0) < 1.0 # 竖的那块接触不良
		var on: float = power * (0.12 if broke else 0.94 + 0.06 * sin(t * 40.0 + float(q["buzz"])))
		if q["l"] == null and i == 2:
			on = maxf(on, 0.34) # 脸一直看得见
		(q["m"] as ShaderMaterial).set_shader_parameter("lit", on)
		if q["l"] != null:
			(q["l"] as Label3D).modulate = Color(q["col"]).lerp(Color("#4a4168"), 1.0 - on)
			(q["l"] as Label3D).outline_modulate.a = 0.9 * on

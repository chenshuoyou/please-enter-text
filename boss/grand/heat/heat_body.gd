class_name HeatBody
extends ToyBody
## 热感猎人：披着吉利服的热成像仪。三脚架当腿，大镜头当脸，抱着一杆长枪。

const DARK := Color("#24424a")
const DEEP := Color("#16262d")
const PINK := Color("#e0607c")
const METAL := Color("#3b4350")
const LINE := Color("#0d151a")

var _legs: Array[MeshInstance3D] = []
var _toe: Array[Node3D] = []
var _arm: Array[MeshInstance3D] = []
var _hand: Array[Node3D] = []
var _iris: Node3D
var _lid: Array[Node3D] = []
var _glass: Array[ShaderMaterial] = []
var _lamp: ShaderMaterial
var _walk: float = 0.0
var squint: float = 0.25 # 镜头盖合多少
var foggy: float = 0.0
var muzzle: Node3D


func _build() -> void:
	lean_back = 0.22
	turn_max = 0.8
	poses = {
		"stand": {"gun": Vector3(0.55, -0.55, 0)},
		"aim": {"gun": [Vector3(0.02, 0, 0), Vector3(-0.35, 0.35, 0.15)], "head": [Vector3(0.10, 0, 0.10), Vector3(0.05, -0.08, 0.05)], "waist": Vector3(0.10, 0, 0)},
		"launch": {"gun": [Vector3(-1.15, 0, 0), Vector3(-0.1, 0.1, 0)], "waist": Vector3(-0.18, 0, 0), "head": Vector3(-0.30, 0, 0)},
		"scan": {"gun": Vector3(0.9, -0.9, 0), "head": [Vector3(0.18, 0, 0), Vector3(0, 0.75, 0)]},
		"wind": {"gun": Vector3(0.1, 1.9, 0), "waist": Vector3(0, 0.6, 0)},
		"slash": {"gun": Vector3(0.25, -1.7, 0), "waist": Vector3(0.12, -0.7, 0)},
		"limp": {"gun": [Vector3(1.0, -0.5, 0.4), Vector3(0.1, -0.7, 0)], "head": [Vector3(0.55, 0.2, 0.40), Vector3(0.1, -0.12, 0.15)], "waist": [Vector3(0.22, 0, 0.14), Vector3(0, -0.45, 0)]},
	}
	var metal: ShaderMaterial = paint(METAL, 0.045, {}, LINE)
	for i: int in range(3):
		_legs.append(add(ToyKit.tube(0.10, 0.07, 1.0, 8), metal, Vector3.ZERO, self))
		var f := Node3D.new()
		add_child(f)
		add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.30), Vector2(0.14, 0.26), Vector2(0.24, 0.05), Vector2(0.24, 0), Vector2(0, 0)]), 12), paint(PINK, 0.045, {}, LINE), Vector3.ZERO, f)
		_toe.append(f)
	var waist: Node3D = joint("waist", Vector3(0, 1.75, 0))
	# 斗篷：一层层叶片
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 1.62), Vector2(0.42, 1.58), Vector2(0.72, 1.10), Vector2(0.95, 0.30), Vector2(1.02, -0.45), Vector2(0, -0.45)]), 16, 50.0), paint(DEEP, 0.0), Vector3.ZERO, waist)
	add(_leaves("a", 0), paint(DARK, 0.045, {"dark": Color("#13272f")}, LINE), Vector3.ZERO, waist)
	add(_leaves("b", 1), paint(PINK, 0.045, {"dark": Color("#8a2f52")}, LINE), Vector3.ZERO, waist)
	# 脑袋：热像仪
	var head: Node3D = joint("head", Vector3(0, 1.72, 0.12), waist)
	add(ToyKit.tube(0.20, 0.26, 0.5, 10), metal, Vector3(0, 0.0, 0), head)
	add(ToyKit.box(1.70, 1.18, 1.25, 0.22), paint(Color("#cfd8d6"), 0.06, {"dark": Color("#7d949a")}, LINE), Vector3(0, 0.80, -0.10), head)
	add(ToyKit.box(0.30, 0.86, 1.05, 0.08), paint(DARK, 0.05, {}, LINE), Vector3(-0.98, 0.78, -0.12), head)
	add(ToyKit.box(0.9, 0.16, 0.34, 0.05), paint(DARK, 0.045, {}, LINE), Vector3(0, 1.62, -0.1), head)
	add(ToyKit.box(0.14, 0.24, 0.24), paint(DARK, 0.03, {}, LINE), Vector3(-0.34, 1.46, -0.1), head)
	add(ToyKit.box(0.14, 0.24, 0.24), paint(DARK, 0.03, {}, LINE), Vector3(0.34, 1.46, -0.1), head)
	# 镜头
	add(ToyKit.lathe(PackedVector2Array([Vector2(0.44, 0.48), Vector2(0.62, 0.48), Vector2(0.66, 0.36), Vector2(0.56, 0.24), Vector2(0.60, 0.0), Vector2(0, 0.0)]), 22), paint(METAL, 0.05, {}, LINE), Vector3(0.05, 0.80, 0.52), head, Vector3(PI * 0.5, 0, 0))
	_iris = Node3D.new()
	_iris.position = Vector3(0.05, 0.80, 0.80)
	head.add_child(_iris)
	var rings: Array = [[0.54, Color("#2a0f4a")], [0.41, Color("#a5205f")], [0.28, Color("#ff5a1f")], [0.15, Color("#ffd84a")]]
	for i: int in range(4):
		var m: ShaderMaterial = paint(rings[i][1], 0.0, {"pat": 4})
		add(ToyKit.tube(rings[i][0], rings[i][0], 0.05, 20), m, Vector3(0, 0, 0.03 * i), _iris, Vector3(PI * 0.5, 0, 0))
		_glass.append(m)
	add(ToyKit.tube(0.07, 0.07, 0.05, 8), paint(Color.WHITE, 0.0, {"pat": 4}), Vector3(-0.24, 0.24, 0.16), _iris, Vector3(PI * 0.5, 0, 0))
	for s: float in [1.0, -1.0]: # 上下两片镜头盖 = 眼皮
		var l := Node3D.new()
		l.position = Vector3(0.05, 0.80 + 0.60 * s, 1.06)
		head.add_child(l)
		add(ToyKit.box(1.24, 0.62, 0.10, 0.10), paint(DARK, 0.045, {}, LINE), Vector3(0, 0.31 * s, 0), l)
		_lid.append(l)
	_lamp = paint(Color("#ff3048"), 0.0, {"pat": 4})
	add(ToyKit.ball(0.10), _lamp, Vector3(0.66, 1.18, 0.56), head)
	add(ToyKit.tube(0.03, 0.03, 0.8, 6), metal, Vector3(0.62, 1.75, -0.3), head)
	add(ToyKit.ball(0.10), paint(PINK, 0.03, {}, LINE), Vector3(0.62, 2.18, -0.3), head)
	# 枪
	var gun: Node3D = joint("gun", Vector3(0.62, 0.95, 0.75), waist)
	add(ToyKit.box(0.26, 0.42, 1.25, 0.06), paint(DARK, 0.045, {}, LINE), Vector3(0, 0, -0.1), gun)
	add(ToyKit.box(0.20, 0.52, 0.55, 0.05), paint(Color("#cfd8d6"), 0.045, {}, LINE), Vector3(0, -0.12, -0.92), gun)
	add(ToyKit.tube(0.10, 0.10, 1.9, 12), metal, Vector3(0, 0.05, 1.35), gun, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.tube(0.18, 0.18, 0.42, 12), paint(PINK, 0.04, {}, LINE), Vector3(0, 0.05, 2.28), gun, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.tube(0.15, 0.15, 0.72, 12), metal, Vector3(0, 0.36, 0.0), gun, Vector3(PI * 0.5, 0, 0))
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.05, 2.55)
	gun.add_child(muzzle)
	for i: int in range(2):
		_arm.append(add(ToyKit.tube(0.13, 0.13, 1.0, 8), paint(DARK, 0.04, {}, LINE), Vector3.ZERO, waist))
		var h := Node3D.new()
		h.position = Vector3(0, -0.16, 0.62 if i == 0 else -0.45)
		gun.add_child(h)
		add(ToyKit.ball(0.22, 1.0, 12), paint(DEEP, 0.04, {}, LINE), Vector3.ZERO, h)
		_hand.append(h)


## 叶片斗篷：绕身子一圈圈往下叠，which 取一半
func _leaves(tag: String, which: int) -> ArrayMesh:
	var key: String = "heat_leaf_" + tag
	if ToyKit._mesh.has(key):
		return ToyKit._mesh[key]
	var t := PackedVector3Array()
	var rows: Array = [[1.45, 0.55, 9, 0.75], [1.00, 0.86, 11, 0.85], [0.48, 1.06, 13, 0.95], [-0.05, 1.18, 14, 1.0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r: int in range(rows.size()):
		var n: int = rows[r][2]
		for i: int in range(n):
			var pick: int = 1 if rng.randf() < 0.30 else 0
			var a: float = TAU * (i + 0.5 * (r % 2)) / n + rng.randf_range(-0.08, 0.08)
			var long: float = float(rows[r][3]) * rng.randf_range(0.85, 1.2)
			if pick != which:
				continue
			var o := Vector3(sin(a), 0, cos(a))
			var s := Vector3(cos(a), 0, -sin(a))
			var top: Vector3 = o * (float(rows[r][1]) - 0.10) + Vector3.UP * (float(rows[r][0]) + 0.12)
			var mid: Vector3 = o * (float(rows[r][1]) + 0.12) + Vector3.UP * (float(rows[r][0]) - long * 0.42)
			var tip: Vector3 = o * (float(rows[r][1]) + 0.16) + Vector3.UP * (float(rows[r][0]) - long)
			var w: float = 0.26
			var bk: Vector3 = mid - o * 0.12
			t.append_array([top, mid, mid - s * w, top, mid + s * w, mid, mid, tip, mid - s * w, mid, mid + s * w, tip])
			t.append_array([top, mid - s * w, bk, top, bk, mid + s * w, bk, mid - s * w, tip, bk, tip, mid + s * w])
	return ToyKit.solid(key, t, 35.0)


func _anim(delta: float) -> void:
	_walk += delta * (2.6 + speed * 1.7) * (1.0 if speed > 0.3 else 0.0)
	var k: float = clampf(speed / 3.0, 0.0, 1.0)
	var waist: Node3D = joints["waist"]
	waist.position.y += sin(t * 1.8) * 0.03 + absf(sin(_walk * 1.5)) * 0.08 * k
	waist.rotation.x += 0.16 * k
	(joints["head"] as Node3D).rotation.y += sin(t * 0.9) * 0.10
	var down: Transform3D = waist.transform
	for i: int in range(3): # 三条腿轮着迈
		var a: float = TAU / 3.0 * i + 0.52
		var ph: float = _walk + TAU / 3.0 * i
		var home := Vector3(sin(a) * 0.98, 0, cos(a) * 0.86)
		var p: Vector3 = home + Vector3(0, maxf(0.0, sin(ph)) * 0.42 * k, cos(ph) * 0.42 * k)
		_toe[i].position = p
		ToyKit.link(_legs[i], p + Vector3(0, 0.15, 0), down * Vector3(sin(a) * 0.25, 0.1, cos(a) * 0.25))
	var gun: Node3D = joints["gun"]
	for i: int in range(2):
		var hand: Vector3 = gun.transform * _hand[i].position
		ToyKit.link(_arm[i], Vector3(-0.42 if i == 0 else 0.46, 1.18, 0.34), hand)
	for i: int in range(2):
		var s: float = 1.0 if i == 0 else -1.0
		var y: float = 0.80 + s * lerpf(0.66, 0.02, clampf(squint, 0.0, 1.0))
		_lid[i].position.y = lerpf(_lid[i].position.y, y, 1.0 - exp(-14.0 * delta))
	_iris.position.x = 0.05 + sin(t * 1.1) * 0.03
	for i: int in range(4):
		var base: Color = [Color("#2a0f4a"), Color("#a5205f"), Color("#ff5a1f"), Color("#ffd84a")][i]
		_glass[i].set_shader_parameter("col", base.lerp(Color("#bfe9ee"), foggy))
	_lamp.set_shader_parameter("lit", 1.0 if fmod(t, 0.9) < 0.5 else 0.2)

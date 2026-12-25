class_name GridBody
extends ToyBody
## 格子巨人的立体身子：三原色积木。拆开时每一块都真的飞出去，绕着头转，再一块块吸回来。

const RED := Color("#e2231a")
const YEL := Color("#f7c900")
const BLU := Color("#2f62e0")
const WHT := Color("#f4f1e8")
const BLK := Color("#141312")

var mad: bool = false
var _blow: float = 0.0 # 0 拼好 1 全拆开
var _bits: Array[Dictionary] = [] # 拆开时往哪飞
var _step: float = 0.0
var _legs: Array[Node3D] = []
var _eye: MeshInstance3D
var _eye_m: ShaderMaterial
var _doors: Array[Node3D] = []
var _open: float = 0.0
var _m: Dictionary = {}


func _build() -> void:
	turn_max = 0.75
	lean_back = 0.24
	stiff = 210.0
	damp = 18.0
	poses = {
		"stand": {"armL": Vector3(0.05, 0, 0.10), "armR": Vector3(0.05, 0, -0.10)},
		"idle": {"armL": Vector3(0.05, 0, 0.10), "armR": Vector3(0.05, 0, -0.10)},
		"open": {"armL": Vector3(-0.35, 0, 1.25), "armR": Vector3(-0.35, 0, -1.25), "foreL": Vector3(0, 0, 0.45), "foreR": Vector3(0, 0, -0.45), "waist": Vector3(-0.16, 0, 0)},
		"slam": {"armL": Vector3(-1.05, 0.25, 0.1), "armR": Vector3(-1.05, -0.25, -0.1), "foreL": Vector3(0.75, 0, 0), "foreR": Vector3(0.75, 0, 0), "waist": [Vector3(0.62, 0, 0), Vector3(0, -0.45, 0.1)], "head": Vector3(-0.5, 0, 0)},
		"burst": {"armL": Vector3(-0.2, 0, 0.9), "armR": Vector3(-0.2, 0, -0.9), "head": [Vector3.ZERO, Vector3(0, 0.35, 0)]},
	}
	for k: Array in [["r", RED], ["y", YEL], ["b", BLU], ["w", WHT]]:
		_m[k[0]] = paint(k[1], 0.075, {}, BLK)
	_m["k"] = paint(BLK, 0.0, {}, BLK)
	var waist: Node3D = joint("waist", Vector3(0, 1.75, 0))
	# 腿：不跟着上身弯
	for s: float in [-1.0, 1.0]:
		var leg: Node3D = joint("leg" + ("L" if s > 0.0 else "R"), Vector3(0.68 * s, 1.62, 0))
		_legs.append(leg)
		_b(1.02, 0.80, 1.0, "w", Vector3(0.06 * s, -0.42, 0), leg)
		_b(1.10, 0.14, 1.08, "b", Vector3(0.08 * s, -0.86, 0), leg)
		_b(1.26, 0.62, 1.55, "r", Vector3(0.12 * s, -1.28, 0.20), leg)
	# 胯和肚子
	_b(0.86, 0.56, 0.95, "r", Vector3(0, 0.02, 0.06), waist)
	_b(0.56, 0.50, 0.85, "y", Vector3(0.72, 0.02, 0), waist)
	_b(0.56, 0.50, 0.85, "y", Vector3(-0.72, 0.02, 0), waist)
	_b(0.74, 0.92, 1.00, "b", Vector3(0.80, 0.76, 0), waist)
	_b(0.74, 0.92, 1.00, "b", Vector3(-0.80, 0.76, 0), waist)
	_b(2.7, 0.62, 1.16, "w", Vector3(0, 1.55, -0.04), waist)
	# 胸口：两扇黄门，里面是炮膛
	_b(0.90, 1.02, 0.70, "k", Vector3(0, 0.98, 0.16), waist)
	for s: float in [-1.0, 1.0]:
		var hinge: Node3D = joint("door" + ("L" if s > 0.0 else "R"), Vector3(0.50 * s, 0.98, 0.56), waist)
		_b(0.50, 1.10, 0.12, "y", Vector3(-0.25 * s, 0, 0), hinge)
		_doors.append(hinge)
	_b(0.62, 0.34, 1.0, "r", Vector3(0, 2.02, 0.02), waist)
	# 头：白方块一只眼
	var head: Node3D = joint("head", Vector3(0, 2.30, 0.10), waist)
	_b(0.74, 0.74, 0.74, "w", Vector3(0, 0.36, 0), head)
	_b(0.16, 0.56, 0.52, "y", Vector3(0.46, 0.36, 0), head)
	_b(0.16, 0.56, 0.52, "y", Vector3(-0.46, 0.36, 0), head)
	_b(0.58, 0.24, 0.58, "r", Vector3(0, 0.84, 0), head)
	_eye_m = paint(BLK, 0.0, {}, BLK)
	_eye = add(ToyKit.box(0.32, 0.32, 0.10), _eye_m, Vector3(0, 0.36, 0.39), head)
	add(ToyKit.box(0.12, 0.12, 0.10), _m["w"], Vector3(0, 0.36, 0.43), head)
	# 胳膊：红肩、白上臂、黄护腕、红拳头
	for s: float in [-1.0, 1.0]:
		var id: String = "L" if s > 0.0 else "R"
		var arm: Node3D = joint("arm" + id, Vector3(1.62 * s, 1.72, 0), waist)
		_b(1.08, 0.80, 1.22, "r", Vector3(0.14 * s, 0.16, 0), arm)
		_b(0.76, 0.62, 0.88, "w", Vector3(0.28 * s, -0.52, 0), arm)
		var fore: Node3D = joint("fore" + id, Vector3(0.36 * s, -0.86, 0), arm)
		_b(0.98, 0.72, 1.04, "w", Vector3(0.06 * s, -0.30, 0.02), fore)
		_b(1.12, 0.26, 1.16, "y", Vector3(0.08 * s, -0.74, 0.04), fore)
		_b(1.14, 0.86, 1.20, "r", Vector3(0.08 * s, -1.28, 0.08), fore)
		for i: int in range(3): # 手指缝
			add(ToyKit.box(0.05, 0.50, 0.06), _m["k"], Vector3(0.08 * s + (i - 1) * 0.28, -1.44, 0.69), fore)
	for d: Dictionary in _bits:
		var mi: MeshInstance3D = d["n"]
		var c: Vector3 = to_local(mi.global_position) if is_inside_tree() else mi.position
		d["home"] = mi.position
		var out := Vector3(c.x, 0.0, c.z + 0.25)
		d["out"] = (out.normalized() if out.length() > 0.05 else Vector3.BACK) * randf_range(0.7, 1.5) + Vector3.UP * randf_range(-0.1, 0.8)
		d["ph"] = randf() * TAU


func _b(w: float, h: float, d: float, col: String, at: Vector3, to: Node3D) -> void:
	_bits.append({"n": add(ToyKit.box(w, h, d, 0.05), _m[col], at, to)})


func _anim(dt: float) -> void:
	var want: float = 1.0 if _pose == "burst" else 0.0
	_blow = move_toward(_blow, want, dt * (6.0 if want > _blow else 3.2))
	var k: float = 1.0 - pow(1.0 - _blow, 3.0)
	for d: Dictionary in _bits:
		var mi: MeshInstance3D = d["n"]
		var ph: float = float(d["ph"])
		mi.position = (d["home"] as Vector3) + ((d["out"] as Vector3) + Vector3(0, sin(t * 3.0 + ph) * 0.12, 0)) * k
		mi.rotation = Vector3(sin(ph + t * 1.7), cos(ph * 2.0 + t * 1.3), sin(ph * 3.0 + t)) * 0.9 * k
	# 走路：一脚一脚跺，方块人不会弯膝盖
	var go: float = clampf(speed / 2.5, 0.0, 1.0) * (1.0 - _blow)
	_step += dt * (3.0 + speed * 1.5) * go
	for i: int in range(2):
		var s: float = sin(_step + PI * i)
		_legs[i].position.y = 1.62 + maxf(0.0, s) * 0.42 * go
		_legs[i].position.z = cos(_step + PI * i) * 0.34 * go
		_legs[i].rotation.x = -maxf(0.0, s) * 0.25 * go
	(joints["waist"] as Node3D).rotation.z += sin(_step) * 0.09 * go
	(joints["waist"] as Node3D).position.y += absf(cos(_step)) * 0.10 * go + sin(t * 1.8) * 0.025
	if go > 0.05:
		(joints["armL"] as Node3D).rotation.x += sin(_step) * 0.35 * go
		(joints["armR"] as Node3D).rotation.x -= sin(_step) * 0.35 * go
	_open = move_toward(_open, 1.0 if _pose == "open" else 0.0, dt * 6.0)
	_doors[0].rotation.y = -2.0 * _open
	_doors[1].rotation.y = 2.0 * _open
	_eye_m.set_shader_parameter("col", RED if mad else BLK)
	_eye.scale = Vector3(1.25, 0.55 if mad else 1.0, 1.0)

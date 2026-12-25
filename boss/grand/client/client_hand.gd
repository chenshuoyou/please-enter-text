class_name ClientHand
extends Node3D
## 甲方的手：卡纸折的，每节手指都能弯。原点在脚下，手指朝下就是用两根手指走路。
## pose() 换手势，tick() 每帧往目标手势靠。

const SKIN := Color("#efbd97")
const NAIL := Color("#fbe3cf")
const SUIT := Color("#2c3448")
const CUFF := Color("#fbfaf5")
const INKC := Color("#1f1a1c")
const S := 0.72
const FX_X := [-0.78, -0.26, 0.26, 0.78]
const LEN := [0.94, 1.04, 0.97, 0.78]
const SEG := [0.84, 0.64, 0.50]
const FOLD := [1.5, 1.72, 1.15]
const OPEN := [0.0, 0.0, 0.0]

## 手势：pitch 整只手前倾（0 手指朝下，-PI/2 手指朝前掌心朝下，-PI 手指朝上）；y 手心离地；f 四根手指各三节；th 拇指收多少
const POSES := {
	"stand": {"pitch": -0.16, "roll": 0.0, "y": 2.86, "f": [OPEN, OPEN, FOLD, FOLD], "th": 0.9, "sp": 0.02},
	"point": {"pitch": -1.25, "roll": 0.0, "y": 2.3, "f": [OPEN, FOLD, FOLD, FOLD], "th": 1.0, "sp": 0.0},
	"wag": {"pitch": -2.85, "roll": 0.0, "y": 2.0, "f": [OPEN, FOLD, FOLD, FOLD], "th": 1.0, "sp": 0.0},
	"flat": {"pitch": -1.57, "roll": 0.0, "y": 0.46, "f": [OPEN, OPEN, OPEN, OPEN], "th": 0.0, "sp": 0.14},
	"raise": {"pitch": -1.95, "roll": 0.0, "y": 1.2, "f": [OPEN, OPEN, OPEN, OPEN], "th": 0.0, "sp": 0.10},
	"push": {"pitch": -2.45, "roll": 0.0, "y": 1.5, "f": [OPEN, OPEN, OPEN, OPEN], "th": 0.1, "sp": 0.08},
	"claw": {"pitch": -0.10, "roll": 0.0, "y": 2.9, "f": [[-0.35, 0.75, 0.55], [-0.40, 0.75, 0.55], [-0.35, 0.75, 0.55], [-0.25, 0.75, 0.55]], "th": 0.35, "sp": 0.10},
	"pen": {"pitch": -0.45, "roll": 0.0, "y": 2.5, "f": [[0.35, 0.85, 0.35], [0.5, 0.95, 0.4], FOLD, FOLD], "th": 0.75, "sp": 0.0},
	"flick0": {"pitch": -1.35, "roll": 0.0, "y": 1.9, "f": [[-0.15, 0.2, 0.1], [1.25, 1.65, 0.9], [-0.1, 0.25, 0.1], [-0.15, 0.3, 0.1]], "th": 0.9, "sp": 0.10},
	"flick1": {"pitch": -1.35, "roll": 0.0, "y": 1.9, "f": [[-0.15, 0.2, 0.1], [-0.25, 0.0, 0.0], [-0.1, 0.25, 0.1], [-0.15, 0.3, 0.1]], "th": 0.5, "sp": 0.10},
	"clap": {"pitch": -2.7, "roll": 0.0, "y": 1.7, "f": [OPEN, OPEN, OPEN, OPEN], "th": 0.0, "sp": 0.05},
	"limp": {"pitch": -1.30, "roll": 0.35, "y": 0.72, "f": [[0.5, 0.7, 0.5], [0.4, 0.6, 0.4], [0.6, 0.8, 0.5], [0.7, 0.9, 0.5]], "th": 0.4, "sp": 0.12},
	"good": {"pitch": -1.57, "roll": 1.57, "y": 1.6, "f": [FOLD, FOLD, FOLD, FOLD], "th": -0.35, "sp": 0.0},
}

var side: float = 1.0 # 1 右手 -1 左手
var badge: String = "甲方"
var look: Vector3 = Vector3.BACK
var speed: float = 0.0
var quick: float = 13.0 # 换手势的快慢
var sway: float = 0.0 # 晃手指（不行不行）
var pen: Node3D
var body: Node3D
var _hand: Node3D
var _fing: Array[Array] = []
var _thumb: Array[Node3D] = []
var _cur: Dictionary = {}
var _pose: String = "stand"
var _t: float = 0.0
var _step: float = 0.0
var _yaw: float = 0.0
var _mats: Array[ShaderMaterial] = []
static var _mesh_cache: Dictionary = {}


## 八棱柱：四个角削掉一点，像折出来的纸盒。竖着放，中心在原点
static func prism(w: float, d: float, h: float, cut: float, w2: float = -1.0, d2: float = -1.0) -> ArrayMesh:
	if w2 < 0.0:
		w2 = w
		d2 = d
	var key: String = "%.2f_%.2f_%.2f_%.2f_%.2f_%.2f" % [w, d, h, cut, w2, d2]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var ring := func(a: float, b: float, y: float) -> Array[Vector3]:
		var x: float = a * 0.5
		var z: float = b * 0.5
		var c: float = minf(cut, minf(x, z) * 0.8)
		var out: Array[Vector3] = [Vector3(x - c, y, z), Vector3(x, y, z - c), Vector3(x, y, -z + c), Vector3(x - c, y, -z), Vector3(-x + c, y, -z), Vector3(-x, y, -z + c), Vector3(-x, y, z - c), Vector3(-x + c, y, z)]
		return out
	var up: Array[Vector3] = ring.call(w, d, h * 0.5)
	var lo: Array[Vector3] = ring.call(w2, d2, -h * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n: Vector3 = (c - a).cross(b - a).normalized()
		for v: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	for i: int in range(8):
		var j: int = (i + 1) % 8
		tri.call(up[i], up[j], lo[j])
		tri.call(up[i], lo[j], lo[i])
		if i > 0 and i < 7:
			tri.call(up[0], up[j], up[i])
			tri.call(lo[0], lo[i], lo[j])
	_mesh_cache[key] = st.commit()
	return _mesh_cache[key]


func _part(mesh: Mesh, col: Color, at: Vector3, to: Node3D, line: float = 0.055) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m: ShaderMaterial = ModelKit.mat(col, 0.0, INKC, line).duplicate()
	_mats.append(m)
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


func _ready() -> void:
	body = Node3D.new()
	body.scale = Vector3.ONE * S
	add_child(body)
	_hand = Node3D.new()
	body.add_child(_hand)
	# 手掌、手腕、袖口、袖子
	_part(prism(1.9, 0.74, 1.9, 0.22, 2.2, 0.70), SKIN, Vector3.ZERO, _hand)
	_part(prism(1.35, 0.72, 0.7, 0.2), SKIN, Vector3(0, 1.2, 0), _hand)
	_part(prism(1.86, 1.16, 0.5, 0.26), CUFF, Vector3(0, 1.62, 0), _hand)
	_part(prism(2.5, 1.7, 2.3, 0.36, 2.12, 1.40), SUIT, Vector3(0, 2.95, 0), _hand)
	for j: int in range(3): # 袖扣
		_part(prism(0.17, 0.12, 0.17, 0.03), Color("#c9a24a"), Vector3(side * -0.62, 2.1 + 0.32 * j, 0.80), _hand, 0.03)
	# 手表
	_part(prism(1.44, 0.82, 0.24, 0.2), Color("#3a2a24"), Vector3(0, 1.24, 0), _hand, 0.03)
	_part(prism(0.56, 0.22, 0.56, 0.16), Color("#d8b256"), Vector3(0, 1.24, 0.42), _hand, 0.04)
	_part(prism(0.38, 0.22, 0.38, 0.10), Color("#fffdf4"), Vector3(0, 1.24, 0.46), _hand, 0.0)
	# 胸牌
	_part(prism(1.12, 0.07, 1.30, 0.05), Color("#fffdf6"), Vector3(side * 0.42, 2.92, 0.93), _hand, 0.045)
	_part(prism(1.12, 0.075, 0.34, 0.03), Color("#c9402a"), Vector3(side * 0.42, 3.42, 0.94), _hand, 0.0)
	var l := Label3D.new()
	l.text = badge
	l.font = P5Theme.heavy_font()
	l.font_size = 120
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.modulate = INKC
	l.shaded = false
	l.double_sided = false
	l.render_priority = 6
	l.position = Vector3(side * 0.42, 2.80, 0.99)
	_hand.add_child(l)
	# 四根手指
	for i: int in range(4):
		var x: float = FX_X[i] * -side
		var par: Node3D = _hand
		var at := Vector3(x, -0.92, 0.02)
		var segs: Array = []
		for j: int in range(3):
			var n := Node3D.new()
			n.position = at
			par.add_child(n)
			var h: float = SEG[j] * LEN[i]
			var w: float = [0.50, 0.46, 0.42][j]
			_part(prism(w, w * 0.96, h + 0.06, 0.13, w * 0.95, w * 0.92), SKIN, Vector3(0, -h * 0.5, 0), n, 0.05)
			if j == 2:
				_part(prism(0.26, 0.07, 0.30, 0.06), NAIL, Vector3(0, -h * 0.60, w * 0.48), n, 0.0)
			segs.append(n)
			par = n
			at = Vector3(0, -h, 0)
		_fing.append(segs)
	# 拇指
	var tp: Node3D = _hand
	var ta := Vector3(-side * 0.92, 0.42, -0.06)
	for j: int in range(2):
		var n := Node3D.new()
		n.position = ta
		tp.add_child(n)
		var h: float = [0.92, 0.66][j]
		_part(prism(0.54 - 0.05 * j, 0.50 - 0.04 * j, h + 0.06, 0.14), SKIN, Vector3(0, -h * 0.5, 0), n, 0.05)
		if j == 1:
			_part(prism(0.28, 0.07, 0.32, 0.06), NAIL, Vector3(0, -h * 0.58, 0.22), n, 0.0)
		_thumb.append(n)
		tp = n
		ta = Vector3(0, -h, 0)
	# 红笔（握着时才露面）
	pen = Node3D.new()
	_hand.add_child(pen)
	pen.position = Vector3(-side * 0.80, -1.25, 0.05)
	pen.rotation = Vector3(0.25, 0, side * 0.42)
	_part(prism(0.36, 0.36, 3.2, 0.1), Color("#c9402a"), Vector3(0, 0.45, 0), pen, 0.05)
	_part(prism(0.30, 0.30, 0.42, 0.09, 0.10, 0.10), Color("#fbf3e4"), Vector3(0, -1.34, 0), pen, 0.04)
	pen.visible = false
	_cur = (POSES["stand"] as Dictionary).duplicate(true)
	_apply()


func pose(id: String) -> void:
	_pose = id
	pen.visible = id == "pen"


func snap(id: String) -> void:
	pose(id)
	_cur = (POSES[id] as Dictionary).duplicate(true)
	_apply()


func face_now(d: Vector3) -> void:
	look = d
	_yaw = atan2(d.x, d.z)


func set_flash(on: bool) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("flash", 0.8 if on else 0.0)


func tick(delta: float) -> void:
	_t += delta
	var k: float = 1.0 - exp(-quick * delta)
	var p: Dictionary = POSES[_pose]
	_cur["pitch"] = lerpf(_cur["pitch"], p["pitch"], k)
	_cur["roll"] = lerpf(_cur["roll"], float(p["roll"]), k)
	_cur["y"] = lerpf(_cur["y"], p["y"], k)
	_cur["th"] = lerpf(_cur["th"], p["th"], k)
	_cur["sp"] = lerpf(_cur["sp"], p["sp"], k)
	var f: Array = []
	for i: int in range(4):
		var row: Array = []
		for j: int in range(3):
			row.append(lerpf(_cur["f"][i][j], p["f"][i][j], k))
		f.append(row)
	_cur["f"] = f
	_yaw = lerp_angle(_yaw, atan2(look.x, look.z), 1.0 - exp(-9.0 * delta))
	_step += delta * (3.0 + speed * 2.1) if speed > 0.4 else 0.0
	_apply()


func _apply() -> void:
	var walk: float = clampf(speed / 3.0, 0.0, 1.0) if _pose == "stand" else 0.0
	var bob: float = absf(sin(_step)) * 0.16 * walk
	var idle: float = sin(_t * 2.4) * 0.05
	_hand.position.y = float(_cur["y"]) + bob + (idle if _pose != "flat" else 0.0)
	_hand.basis = Basis(Vector3.UP, _yaw + sin(_t * 11.0) * 0.30 * sway) * Basis(Vector3.RIGHT, float(_cur["pitch"]) + idle * 0.4) * Basis(Vector3.UP, float(_cur["roll"]) * side) * Basis(Vector3.BACK, sin(_t * 9.0) * 0.16 * sway + sin(_step) * 0.06 * walk)
	for i: int in range(4):
		var b: Array = _cur["f"][i]
		var extra: float = 0.0
		var knee: float = 0.0
		if i < 2 and _pose == "stand": # 两根手指当腿
			var ph: float = _step + PI * i
			extra = sin(ph) * 0.62 * walk + 0.16 * (1.0 if i == 0 else -1.0) * (1.0 - walk)
			knee = maxf(0.0, cos(ph)) * 0.75 * walk
		(_fing[i][0] as Node3D).rotation = Vector3(float(b[0]) - extra, 0, (i - 1.5) * float(_cur["sp"]) * -side)
		(_fing[i][1] as Node3D).rotation.x = float(b[1]) + knee
		(_fing[i][2] as Node3D).rotation.x = float(b[2]) + knee * 0.3
	var th: float = _cur["th"]
	_thumb[0].rotation = Vector3(0.95 * maxf(th, 0.0), 0, -side * lerpf(1.0, 0.12, th))
	_thumb[1].rotation = Vector3(0.5 * maxf(th, 0.0), 0, side * 0.35 * maxf(th, 0.0))

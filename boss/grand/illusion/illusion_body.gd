class_name IllusionBody
extends ToyBody
## 错觉师：一只戴高礼帽的陀螺。脸是会转的催眠螺旋，两只白手套飘在旁边，手里晃着怀表。

const INK := Color("#121016")
const WHITE := Color("#f6f3ec")
const HOT := Color("#ff5a28")
const LINE := Color("#0a080c")

var way: float = 1.0 # 螺旋往哪边转；假的是反的
var mad: float = 0.0
var dizzy: float = 0.0 # 晃成什么样
var whirl: float = 1.0 # 陀螺转多快
var thin: float = 1.0  # 压成一条线（瞬移用）
var _wob: float = 0.05
var _roll: float = 0.0
var _face: ShaderMaterial
var _stripe: Array[ShaderMaterial] = []
var _chain: Array[MeshInstance3D] = []
var _watch: Node3D
var _hold: Node3D
var _bob: Vector3 = Vector3.ZERO
var _bv: Vector3 = Vector3.ZERO


func _build() -> void:
	lean_back = 0.20
	turn_max = 0.65
	stiff = 150.0
	damp = 14.0
	poses = {
		"stand": {},
		"snap": {"hr": [Vector3(0, 0, 0.5), Vector3(0.10, 1.35, 0.25)], "hl": [Vector3.ZERO, Vector3(0.05, -0.15, 0.1)], "head": Vector3(0, 0, 0.10)},
		"gaze": {"hr": [Vector3(0, 0, -0.4), Vector3(0.35, 0.75, 0.5)], "hl": [Vector3(0, 0, 0.4), Vector3(-0.35, 0.75, 0.5)], "head": [Vector3(0.18, 0, 0), Vector3(0, -0.05, 0.35)]},
		"cast": {"hr": [Vector3(-1.2, 0, 0), Vector3(-0.40, 0.25, 0.9)], "hl": [Vector3(-1.2, 0, 0), Vector3(0.40, 0.25, 0.9)], "head": Vector3(0.12, 0, 0)},
		"tuck": {"hr": [Vector3(0, 0, 0.8), Vector3(-0.75, 0.1, 0.35)], "hl": [Vector3(0, 0, -0.8), Vector3(0.75, 0.1, 0.35)], "head": Vector3(0.25, 0, 0)},
		"limp": {"hr": [Vector3(0.6, 0, -0.5), Vector3(0.1, -0.95, 0.1)], "hl": [Vector3(0.6, 0, 0.5), Vector3(-0.1, -0.95, 0.1)], "head": [Vector3(0.42, 0, 0.42), Vector3(0.25, -0.18, 0.15)], "hat": [Vector3(0.1, 0, -0.55), Vector3(-0.30, 0.22, 0)]},
	}
	var hip: Node3D = joint("hip", Vector3(0, 0.0, 0))
	var bw: Dictionary = {"pat": 2, "scale": 0.95, "col2": INK}
	# 陀螺身子
	var cone: ShaderMaterial = paint(WHITE, 0.055, bw, LINE)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0, 2.10), Vector2(0.42, 2.06), Vector2(0.62, 1.92), Vector2(1.28, 1.62), Vector2(1.20, 1.36), Vector2(0.72, 0.86), Vector2(0.30, 0.42), Vector2(0.10, 0.10), Vector2(0, 0.0)]), 28), cone, Vector3.ZERO, hip)
	_stripe.append(cone)
	add(ToyKit.lathe(PackedVector2Array([Vector2(1.20, 0.13), Vector2(1.40, 0.10), Vector2(1.40, -0.10), Vector2(1.20, -0.13)]), 28), paint(HOT, 0.05, {}, LINE), Vector3(0, 1.60, 0), hip)
	for i: int in range(4): # 橙圈上的铆钉，看得出在转
		var a: float = TAU * i / 4.0
		var n := Node3D.new()
		hip.add_child(n)
		n.name = "nail%d" % i
		add(ToyKit.ball(0.13, 1.0, 8), paint(WHITE, 0.035, {}, LINE), Vector3(sin(a) * 1.40, 1.60, cos(a) * 1.40), n)
	# 领结和脖子
	var neck: Node3D = joint("neck", Vector3(0, 2.05, 0), hip)
	add(ToyKit.tube(0.24, 0.34, 0.50, 14), paint(INK, 0.045, {}, LINE), Vector3(0, 0.15, 0), neck)
	for s: float in [-1.0, 1.0]:
		add(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.46), Vector2(0.25, 0.44), Vector2(0.06, 0.02), Vector2(0, 0.0)]), 8), paint(HOT, 0.04, {}, LINE), Vector3(0, 0.18, 0.40), neck, Vector3(0, 0, -PI * 0.5 * s)).scale = Vector3(1, 1, 0.6)
	add(ToyKit.ball(0.11, 1.0, 8), paint(HOT, 0.04, {}, LINE), Vector3(0, 0.18, 0.44), neck)
	# 脑袋：一面大圆盘
	var head: Node3D = joint("head", Vector3(0, 1.28, 0.08), neck)
	add(ToyKit.lathe(PackedVector2Array([Vector2(0.80, 0.26), Vector2(0.99, 0.22), Vector2(1.04, 0.0), Vector2(0.90, -0.30), Vector2(0.45, -0.55), Vector2(0, -0.62)]), 30), paint(INK, 0.055, {"dark": Color("#060508"), "rim": 0.5, "rim_col": Color("#6a6478")}, LINE), Vector3.ZERO, head, Vector3(PI * 0.5, 0, 0))
	_face = ShaderMaterial.new()
	_face.shader = preload("res://boss/grand/illusion/spiral_face.gdshader")
	_face.render_priority = 5
	for q: String in ["flash", "mad", "roll"]:
		_face.set_shader_parameter(q, 0.0)
	_face.set_shader_parameter("fade", 1.0)
	mats.append(_face)
	add(ToyKit.tube(0.86, 0.86, 0.06, 36), _face, Vector3(0, 0, 0.20), head, Vector3(PI * 0.5, 0, 0))
	# 高礼帽
	var hat: Node3D = joint("hat", Vector3(0.10, 0.86, -0.06), head)
	hat.rotation.z = -0.12
	add(ToyKit.tube(0.98, 0.98, 0.09, 26), paint(INK, 0.05, {}, LINE), Vector3.ZERO, hat)
	var tall: ShaderMaterial = paint(WHITE, 0.055, {"pat": 2, "scale": 1.5, "col2": INK}, LINE)
	add(ToyKit.tube(0.70, 0.58, 1.12, 24), tall, Vector3(0, 0.60, 0), hat)
	_stripe.append(tall)
	add(ToyKit.tube(0.61, 0.60, 0.20, 24), paint(HOT, 0.04, {}, LINE), Vector3(0, 0.15, 0), hat)
	# 白手套
	for s: float in [-1.0, 1.0]:
		var h: Node3D = joint("hr" if s > 0.0 else "hl", Vector3(1.72 * s, 1.75, 0.45), hip)
		var g: ShaderMaterial = paint(WHITE, 0.045, {"dark": Color("#a9a4b8")}, LINE)
		add(ToyKit.ball(0.32, 0.9, 14), g, Vector3.ZERO, h)
		add(ToyKit.tube(0.25, 0.30, 0.20, 12), paint(HOT, 0.04, {}, LINE), Vector3(-0.20 * s, -0.26, 0), h, Vector3(0, 0, -0.6 * s))
		for i: int in range(3):
			add(ToyKit.ball(0.12, 1.9, 8), g, Vector3((0.17 - 0.15 * i) * s, 0.30 - absf(i - 1.0) * 0.04, 0.03), h, Vector3(0, 0, (-0.25 + 0.25 * i) * s))
		add(ToyKit.ball(0.12, 1.6, 8), g, Vector3(-0.32 * s, 0.05, 0.08), h, Vector3(0, 0, 0.9 * s))
	# 怀表
	_hold = joints["hl"]
	var gold: ShaderMaterial = paint(Color("#ffb52e"), 0.04, {}, LINE)
	for i: int in range(3):
		_chain.append(add(ToyKit.tube(0.035, 0.035, 1.0, 6), gold, Vector3.ZERO, hip))
	_watch = Node3D.new()
	hip.add_child(_watch)
	add(ToyKit.tube(0.30, 0.30, 0.13, 18), gold, Vector3.ZERO, _watch, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.tube(0.23, 0.23, 0.05, 18), paint(WHITE, 0.0, {"order": 5}), Vector3(0, 0, 0.07), _watch, Vector3(PI * 0.5, 0, 0))
	add(ToyKit.box(0.04, 0.18, 0.03), paint(INK, 0.0, {"order": 6}), Vector3(0, 0.07, 0.11), _watch)
	add(ToyKit.box(0.13, 0.04, 0.03), paint(INK, 0.0, {"order": 6}), Vector3(0.05, 0.0, 0.11), _watch)


func _anim(delta: float) -> void:
	scale = Vector3(maxf(thin, 0.02), 1.0 + (1.0 - thin) * 0.25, 1.0)
	var w: float = lerpf(0.055, 0.30, dizzy) + clampf(speed * 0.012, 0.0, 0.10)
	_wob = lerpf(_wob, w, 1.0 - exp(-4.0 * delta))
	var hz: float = lerpf(3.4, 2.3, dizzy)
	var hip: Node3D = joints["hip"]
	hip.rotation += Vector3(cos(t * hz) * _wob, 0, sin(t * hz) * _wob) # 陀螺进动
	hip.position.y += absf(sin(t * 3.0)) * 0.05
	(joints["neck"] as Node3D).rotation -= Vector3(cos(t * hz) * _wob, 0, sin(t * hz) * _wob) * 0.7 # 头尽量正着
	var rate: float = whirl * lerpf(1.0, 0.25, dizzy)
	_roll += delta * rate * way
	_face.set_shader_parameter("roll", _roll * 0.9)
	_face.set_shader_parameter("mad", mad)
	_stripe[0].set_shader_parameter("roll", _roll * 2.2)
	_stripe[1].set_shader_parameter("roll", -_roll * 0.6)
	for i: int in range(4):
		(hip.get_node("nail%d" % i) as Node3D).rotation.y = -_roll * 5.5
	for q: String in ["hr", "hl"]:
		(joints[q] as Node3D).position.y += sin(t * 2.2 + (1.0 if q == "hr" else 0.0)) * 0.07
	# 怀表：真的单摆
	var top: Vector3 = _hold.position + Vector3(0, -0.1, 0.1)
	var want: Vector3 = Vector3(sin(t * 2.9) * 0.62, -1.0, 0.0).normalized() * 0.95
	_bv += ((want - _bob) * 60.0 - _bv * 7.0) * delta
	_bob += _bv * delta
	var at: Vector3 = top + _bob
	_watch.position = at
	_watch.rotation.z = -_bob.x * 0.9
	for i: int in range(3):
		ToyKit.link(_chain[i], top.lerp(at, i / 3.0), top.lerp(at, (i + 1) / 3.0))

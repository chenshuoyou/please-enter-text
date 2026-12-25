class_name AmoebaBody
extends ToyBody
## 变形虫：一团果冻。肚子里看得见细胞核和小零件，走路靠往前鼓包。

const LIME := Color("#c9ee4c")
const NUC := Color("#7a3fb0")
const LINE := Color("#0a2022")

var mini: bool = false
var flat: float = 0.0 # 摊平
var fat: float = 0.0  # 鼓起来
var _flat: float = 0.0
var _fat: float = 0.0
var _jelly: ShaderMaterial
var _edge: ShaderMaterial
var _lobe: Array[Vector4] = []
var _eyes: Array[Node3D] = []
var _bits: Array[Node3D] = []
var _walk: float = 0.0
var _blink: float = 2.0
var _dir: Vector3 = Vector3.ZERO
var shock: float = 0.0 # 瞪眼
var push_dir := Vector3.ZERO


func _build() -> void:
	turn_max = 0.7
	lean_back = 0.12
	stiff = 120.0
	damp = 11.0
	poses = {
		"stand": {},
		"wind": {"core": [Vector3(-0.15, 0, 0), Vector3(0, 0.25, -0.2)]},
		"reach": {"core": [Vector3(0.30, 0, 0), Vector3(0, -0.10, 0.45)]},
		"shake": {"core": [Vector3(0, 0, 0.12), Vector3(0, 0.1, 0)]},
		"limp": {"core": [Vector3(0.10, 0, 0.18), Vector3(0, -0.15, 0)]},
	}
	var core: Node3D = joint("core", Vector3(0, 0.05, 0))
	_jelly = ShaderMaterial.new()
	_jelly.shader = preload("res://boss/grand/amoeba/jelly.gdshader")
	_jelly.render_priority = 5
	_jelly.set_shader_parameter("flash", 0.0)
	_jelly.set_shader_parameter("fade", 1.0)
	mats.append(_jelly)
	_edge = ShaderMaterial.new()
	_edge.shader = preload("res://boss/grand/amoeba/jelly_edge.gdshader")
	_edge.render_priority = 3
	_edge.set_shader_parameter("fade", 1.0)
	var m: ArrayMesh = ToyKit.lathe(PackedVector2Array(_profile()), 30, 80.0)
	add(m, _edge, Vector3.ZERO, core)
	add(m, _jelly, Vector3.ZERO, core)
	# 细胞核
	var nuc: Node3D = joint("nuc", Vector3(0.10, 1.05, 0.15), core)
	add(ToyKit.ball(0.62, 0.92, 18), paint(NUC, 0.05, {"dark": Color("#3d1a66"), "order": 4}, Color("#1c0c33")), Vector3.ZERO, nuc)
	add(ToyKit.ball(0.22, 1.0, 12), paint(Color("#ffcf5a"), 0.03, {"order": 4}, Color("#1c0c33")), Vector3(0.16, 0.12, 0.46), nuc)
	if not mini:
		var spots: Array = [[Vector3(-0.95, 0.75, 0.55), Color("#ff7a5a")], [Vector3(1.05, 0.70, 0.45), Color("#4fd6c8")], [Vector3(-0.55, 0.55, 0.95), Color("#4fd6c8")], [Vector3(0.75, 1.55, 0.35), Color("#ff7a5a")], [Vector3(-0.85, 1.45, 0.25), Color("#ffcf5a")]]
		for q: Array in spots: # 线粒体什么的
			var b := Node3D.new()
			b.position = q[0]
			b.rotation = Vector3(randf() * 3.0, randf() * 3.0, 0)
			core.add_child(b)
			add(ToyKit.ball(0.17, 1.8, 10), paint(q[1], 0.035, {"order": 4}, LINE), Vector3.ZERO, b)
			_bits.append(b)
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.52 * s + 0.05, 2.02, 1.02)
		e.rotation = Vector3(-0.35, 0.25 * s, 0)
		core.add_child(e)
		var r: float = 0.36 if s > 0.0 else 0.29 # 一大一小
		add(ToyKit.ball(r, 1.0, 16), paint(Color.WHITE, 0.05, {"dark": Color("#b9d6c0"), "order": 6}, LINE), Vector3.ZERO, e)
		add(ToyKit.tube(r * 0.52, r * 0.52, 0.06, 14), paint(LINE, 0.0, {"order": 6}), Vector3(0, 0, r * 0.93), e, Vector3(PI * 0.5, 0, 0))
		add(ToyKit.tube(r * 0.17, r * 0.17, 0.06, 8), paint(Color.WHITE, 0.0, {"order": 7}), Vector3(r * 0.16, r * 0.18, r * 1.0), e, Vector3(PI * 0.5, 0, 0))
		_eyes.append(e)
	add(ToyKit.tube(0.17, 0.17, 0.06, 14), paint(LINE, 0.0, {"order": 6}), Vector3(0.05, 1.36, 1.62), core, Vector3(PI * 0.5 - 0.15, 0, 0)).scale = Vector3(1.5, 1, 0.8)
	_lobe.resize(6)
	for i: int in range(6):
		_lobe[i] = Vector4(1, 0, 0, 0)


func _profile() -> Array:
	return [Vector2(0, 2.55), Vector2(0.45, 2.50), Vector2(0.90, 2.32), Vector2(1.28, 2.0), Vector2(1.52, 1.58), Vector2(1.66, 1.10), Vector2(1.74, 0.62), Vector2(1.72, 0.28), Vector2(1.52, 0.06), Vector2(1.0, 0.0), Vector2(0, 0.0)]


func _anim(delta: float) -> void:
	_flat = lerpf(_flat, flat, 1.0 - exp(-10.0 * delta))
	_fat = lerpf(_fat, fat, 1.0 - exp(-8.0 * delta))
	var k: float = clampf(speed / 3.0, 0.0, 1.0)
	_walk += delta * (2.0 + speed * 1.2)
	var core: Node3D = joints["core"]
	var p: float = sin(_walk * 2.0) * 0.08 * (0.35 + k)
	core.scale = Vector3((1.0 + p) * (1.0 + 0.55 * _flat + 0.28 * _fat), (1.0 - p * 1.3) * (1.0 - 0.80 * _flat + 0.18 * _fat), (1.0 + p) * (1.0 + 0.55 * _flat + 0.28 * _fat))
	var go: Vector3 = Vector3(0, 0, 1)
	for i: int in range(6): # 伪足：前面三个轮流伸，后面拖一条尾巴
		var a: float = [-0.75, 0.0, 0.75, 2.3, 3.14, -2.3][i]
		var d: Vector3 = go.rotated(Vector3.UP, a) + Vector3(0, -0.22, 0)
		var w: float = (0.30 + 0.42 * maxf(0.0, sin(_walk * 1.6 + i * 2.1))) * (0.35 + 0.9 * k)
		if i == 4:
			w = 0.75 * k + 0.12
		_lobe[i] = Vector4(d.normalized().x, d.normalized().y, d.normalized().z, w * (1.0 - _flat))
	if push_dir != Vector3.ZERO:
		var l: Vector3 = (global_transform.basis.orthonormalized().inverse() * push_dir).normalized()
		_lobe[0] = Vector4(l.x, l.y, l.z, 1.1)
	for m: ShaderMaterial in [_jelly, _edge]:
		m.set_shader_parameter("lobe", _lobe)
		m.set_shader_parameter("wob", 0.05 + 0.07 * clampf(shock + _fat, 0.0, 1.0))
	for i: int in range(_bits.size()):
		_bits[i].rotation += Vector3(0.5, 0.7, 0.3) * delta * (1.0 + 0.3 * i)
		_bits[i].position.y += sin(t * 1.7 + i * 1.9) * 0.0015
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.4, 3.4)
	for i: int in range(2):
		_eyes[i].scale = Vector3.ONE * (1.0 + 0.3 * shock)
		_eyes[i].scale.y *= 0.12 if _blink < 0.10 and shock < 0.3 else 1.0
		_eyes[i].position.y = 2.02 + sin(t * 2.0 + i * 1.7) * 0.05


func set_fade(k: float) -> void:
	super.set_fade(k)
	_edge.set_shader_parameter("fade", k)

class_name HeroWeapon
extends Node3D
## 主角手里的立体武器：长 1，握把在原点附近、朝 +Y。两档明暗加描边，和人物同一套画法。
## 链锤的铁球是真的用弹簧甩的：手一停，球还会往前荡。

const IDS: PackedStringArray = ["bat", "sledgehammer", "katana", "pan", "fish", "flail", "chainsaw"]
const GRIP: Dictionary = {"bat": 0.14, "sledgehammer": 0.14, "katana": 0.16, "pan": 0.15, "fish": 0.12, "flail": 0.24, "chainsaw": 0.11}
static var _mesh: Dictionary = {}

var id: String = ""
var mats: Array[ShaderMaterial] = []
var ball: Node3D = null
var links: Array[Node3D] = []
var _bp: Vector3 = Vector3.INF # 铁球在世界里的位置和速度
var _bv: Vector3 = Vector3.ZERO
const CHAIN: float = 0.62
var _whip: Vector3 = Vector3.ZERO


static func has(weapon: String) -> bool:
	return IDS.has(weapon)


static func _load(n: String) -> Mesh:
	if not _mesh.has(n):
		var root: Node = (load("res://player/hero3d/weapons/%s.glb" % n) as PackedScene).instantiate()
		_mesh[n] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh if not root is MeshInstance3D else (root as MeshInstance3D).mesh
		root.free()
	return _mesh[n]


## full：带不带 _evo 后缀的名字
static func make(full: String) -> HeroWeapon:
	var w := HeroWeapon.new()
	w.id = full.trim_suffix("_evo")
	var g := Node3D.new()
	g.position.y = -float(GRIP.get(w.id, 0.14))
	w.add_child(g)
	g.add_child(w._part(full))
	if w.id == "flail":
		var s: String = "_evo" if full.ends_with("_evo") else ""
		for i: int in range(5):
			var l: Node3D = w._part("chain" + s)
			l.top_level = true
			w.add_child(l)
			w.links.append(l)
		w.ball = w._part("flail_ball" + s)
		w.ball.top_level = true
		w.add_child(w.ball)
	return w


func _part(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _load(n)
	var m: ShaderMaterial = ChunkBurst.toon(0.0, 1.5, Color.WHITE) # 描边只要细细一圈
	m.shader = load("res://fx/kit/weapon.gdshader") as Shader
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mats.append(m)
	return mi


func set_bias(v: float) -> void:
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("bias", v)
		(m.next_pass as ShaderMaterial).set_shader_parameter("bias", v)


func look(alpha: float, flash: Color, heat: float) -> void:
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("alpha", alpha)
		m.set_shader_parameter("flash", flash)
		m.set_shader_parameter("heat", heat)
		(m.next_pass as ShaderMaterial).set_shader_parameter("alpha", alpha)


## 出贴图用：球固定垂在这个方向
func hang(dir: Vector3) -> void:
	var top: Vector3 = global_transform * Vector3(0, 1.02 - float(GRIP["flail"]), 0)
	_bp = top + dir
	_string(top, global_basis.y.length())


## 抡链锤：把铁球往这个方向甩开
func whip(dir: Vector3, k: float) -> void:
	_whip = Vector3(dir.x, 0.0, dir.z).normalized() * k


## 武器尖在世界里的位置（刀光从这里拉出来）
func tip() -> Vector3:
	return ball.global_position if ball != null else global_transform * Vector3(0, 1.0 - float(GRIP.get(id, 0.14)), 0)


func _process(delta: float) -> void:
	if ball == null or not is_inside_tree():
		return
	var s: float = global_basis.y.length()
	var top: Vector3 = global_transform * Vector3(0, 1.02 - float(GRIP["flail"]), 0)
	var len: float = CHAIN * s
	if _bp == Vector3.INF or _bp.distance_to(top) > len * 4.0:
		_bp = top + Vector3.DOWN * len
		_bv = Vector3.ZERO
	var n: int = 3
	var dt: float = minf(delta, 0.05) / n
	for i: int in range(n):
		_bv += Vector3.DOWN * 26.0 * (1.0 - _whip.length()) * dt
		_bv *= exp(-1.6 * dt)
		if _whip.length() > 0.05: # 有人在抡：球被带着跑
			_bv = _bv.lerp((top + _whip.normalized() * len - _bp) * 34.0, 1.0 - exp(-40.0 * _whip.length() * dt))
		_bp += _bv * dt
		var d: Vector3 = _bp - top
		if d.length() > len: # 链子绷直：拉回来，去掉往外跑的速度
			var u: Vector3 = d.normalized()
			_bp = top + u * len
			_bv -= u * maxf(_bv.dot(u), 0.0)
	_whip = Vector3.ZERO
	_string(top, s)


## 把链子和球摆好：从 top 到球
func _string(top: Vector3, s: float) -> void:
	var dir: Vector3 = (_bp - top)
	var u2: Vector3 = dir.normalized() if dir.length() > 0.001 else Vector3.DOWN
	var sd: Vector3 = u2.cross(Vector3.RIGHT if absf(u2.x) < 0.9 else Vector3.BACK).normalized()
	ball.global_transform = Transform3D(Basis(sd, u2, sd.cross(u2)).scaled(Vector3.ONE * s), _bp)
	for i: int in range(links.size()):
		var a: Vector3 = sd if i % 2 == 0 else sd.cross(u2)
		links[i].global_transform = Transform3D(Basis(a, u2, a.cross(u2)).scaled(Vector3.ONE * s * 0.105), top + dir * ((i + 0.5) / float(links.size()) * 0.72))

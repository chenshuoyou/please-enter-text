class_name SageRig
extends Node3D
## 从课本插图里走出来的十四位智者：代码搭的铜版画小人，靠假发、帽子、胡子和衣服认人。
## 真人画像只在名牌上整张出现，这里不贴照片、不做鬼脸，也不会被打得变形。
## 正面朝 +Z，身高约 3 米。动作是一组关节角，每帧往目标角度靠，所以怎么切都不会跳。

const SHADER: Shader = preload("res://boss/book3d/engrave.gdshader")
const LINE: Shader = preload("res://player/hero3d/line_tex.gdshader")
const SKIN := "#f0c9a0"
const SPEC: Dictionary = {
	"gauss": {"kind": "robe", "coat": "#33406e", "trim": "#e0ab3e", "inner": "#f4e8cf", "hair": "#d8d2c4", "do": "side", "hat": "cap", "collar": "wing", "accent": "#ffc833"},
	"euler": {"kind": "robe", "coat": "#2f7fc4", "trim": "#173a68", "inner": "#f4efe2", "hair": "#8b7355", "do": "none", "hat": "turban", "collar": "cravat", "accent": "#4fc3ff"},
	"leibniz": {"kind": "coat", "coat": "#a8263c", "trim": "#e6b84a", "inner": "#f4e8cf", "hair": "#4a3228", "do": "wig_big", "collar": "cravat", "accent": "#ff5a4a"},
	"riemann": {"kind": "suit", "coat": "#2f5a48", "trim": "#24443a", "inner": "#f5efe0", "hair": "#5a4232", "do": "side", "beard": "full", "glasses": "oval", "collar": "bow", "accent": "#46d982"},
	"descartes": {"kind": "robe", "coat": "#2c2e3e", "trim": "#4a4e68", "inner": "#f7f2e6", "hair": "#3a2820", "do": "long", "beard": "stache", "collar": "wide", "accent": "#3fd6e8"},
	"fourier": {"kind": "coat", "coat": "#56689e", "trim": "#f0c24a", "inner": "#f7f0de", "hair": "#8a6a4a", "do": "curly", "collar": "high", "accent": "#ff9330"},
	"fermat": {"kind": "robe", "coat": "#8e3530", "trim": "#c98a3c", "inner": "#efe4cc", "hair": "#a08468", "do": "long", "collar": "bands", "accent": "#c78bff"},
	"newton": {"kind": "coat", "coat": "#8a5630", "trim": "#e0b060", "inner": "#f7f0de", "hair": "#d9d6d0", "do": "wig", "collar": "cravat", "accent": "#ff4a3d"},
	"galileo": {"kind": "robe", "coat": "#3a3446", "trim": "#d08a3a", "inner": "#e8e0cc", "hair": "#a49a8c", "do": "side", "beard": "long", "collar": "wide", "accent": "#ff9a3c"},
	"archimedes": {"kind": "toga", "coat": "#f0e2c4", "trim": "#d9702a", "inner": "#f0e2c4", "hair": "#7a5a3c", "do": "curly", "beard": "full", "collar": "none", "accent": "#ff8a3a"},
	"einstein": {"kind": "suit", "coat": "#7d8ca0", "trim": "#5e6b7e", "inner": "#8c9aae", "hair": "#f5f3ee", "do": "wild", "beard": "bigstache", "collar": "knit", "accent": "#ffd93a"},
	"maxwell": {"kind": "suit", "coat": "#40486e", "trim": "#2c3250", "inner": "#f3eee2", "hair": "#6e5a48", "do": "side", "beard": "huge", "collar": "bow", "accent": "#46b4ff"},
	"schrodinger": {"kind": "suit", "coat": "#8a74ac", "trim": "#6a5688", "inner": "#f7f2e8", "hair": "#5c5048", "do": "back", "glasses": "round", "collar": "bow", "accent": "#b86bff"},
	"heisenberg": {"kind": "suit", "coat": "#2c5c66", "trim": "#1e444c", "inner": "#f7f2e8", "hair": "#c09a5c", "do": "back", "collar": "tie", "accent": "#36e0c0"},
}
# 关节：b 腰前后弯  bz 腰左右  by 腰扭  hx/hy 头  rx/rz/re 右肩抬、右肩张、右肘  l* 左边  y 整体高低  ll/rl 腿
const REST: Dictionary = {"b": 0.03, "bz": 0.0, "by": 0.0, "hx": -0.22, "hy": 0.0, "rx": -0.25, "rz": 0.20, "re": 0.9, "lx": -0.1, "lz": 0.20, "le": 0.35, "y": 0.0, "ll": 0.0, "rl": 0.0}

var sid: String = "gauss"
var spec: Dictionary = {}
var accent := Color.WHITE
var hand_r: Node3D # 书就拿在这只手里
var hand_l: Node3D
var chest: Node3D # 施法时书飘在这前面
var pop: float = 1.0 # 0 = 平躺的纸片，1 = 立起来的人

var _want: Dictionary = REST.duplicate()
var _cur: Dictionary = REST.duplicate()
var _quick: float = 12.0
var _t: float = 0.0
var _stride: float = 0.0
var _go: float = 0.0
var _mats: Array[ShaderMaterial] = []
var _lines: Array[ShaderMaterial] = []
var _hip: Node3D
var _torso: Node3D
var _head: Node3D
var _skirt: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _fore_r: Node3D
var _fore_l: Node3D
var _leg_r: Node3D
var _leg_l: Node3D
var _hang: Array[Node3D] = [] # 会甩的：长发、胡子、衣摆
var _st: SurfaceTool
static var _ball_mesh: SphereMesh
static var _cache: Dictionary = {} # 每位的网格只算一次


func setup(p_sid: String) -> void:
	sid = p_sid if SPEC.has(p_sid) else "gauss"
	spec = SPEC[sid]
	accent = Color(spec["accent"] as String)
	_hip = _node(self, Vector3(0, 0.98, 0))
	_torso = _node(_hip, Vector3.ZERO)
	_head = _node(_torso, Vector3(0, 1.02, 0.02))
	_skirt = _node(_hip, Vector3.ZERO)
	_arm_r = _node(_torso, Vector3(-0.44, 0.80, 0))
	_arm_l = _node(_torso, Vector3(0.44, 0.80, 0))
	_fore_r = _node(_arm_r, Vector3(0, -0.44, 0))
	_fore_l = _node(_arm_l, Vector3(0, -0.44, 0))
	hand_r = _node(_fore_r, Vector3(0, -0.46, 0))
	hand_l = _node(_fore_l, Vector3(0, -0.46, 0))
	_leg_r = _node(_hip, Vector3(-0.19, 0, 0))
	_leg_l = _node(_hip, Vector3(0.19, 0, 0))
	chest = _node(_torso, Vector3(0, 0.72, 1.05))
	_build()
	tick(0.0)


func _node(to: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	to.add_child(n)
	return n


# —— 搭零件 ——
func _part(to: Node3D, key: String, draw: Callable) -> void:
	var k: String = sid + key
	if not _cache.has(k):
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		draw.call()
		_cache[k] = _st.commit()
	if (_cache[k] as ArrayMesh).get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[k]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 4
	m.set_shader_parameter("glow", accent)
	var l := ShaderMaterial.new()
	l.shader = LINE
	l.render_priority = 4
	l.set_shader_parameter("use_width", 0.0)
	l.set_shader_parameter("px", 2.6)
	m.next_pass = l
	mi.material_override = m
	_mats.append(m)
	_lines.append(l)
	to.add_child(mi)


func _ball(at: Vector3, r: Vector3, col: String, a: float = 1.0) -> void:
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 1.0
		_ball_mesh.height = 2.0
		_ball_mesh.radial_segments = 14
		_ball_mesh.rings = 8
	OldMoves._part(_st, _ball_mesh, Transform3D(Basis.from_scale(r), at), Color(Color(col), a))


func _box(at: Vector3, s: Vector3, col: String, rot: Vector3 = Vector3.ZERO, a: float = 1.0) -> void:
	OldMoves._part(_st, OldMoves._bx(s), Transform3D(Basis.from_euler(rot), at), Color(Color(col), a))


## 车出来的形：prof 是一串（半径，高度），从下往上；gap 是正面留多大的口子（弧度）
func _lathe(prof: Array, sq: float, col: String, gap: float = 0.0, seg: int = 20, wave: float = 0.0, off: Vector3 = Vector3.ZERO) -> void:
	var c := Color(col)
	for i: int in range(prof.size() - 1):
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
		for j: int in range(seg):
			var q: Array[Vector3] = []
			var n: Array[Vector3] = []
			for u: int in [j, j + 1]:
				var an: float = PI * 0.5 + gap * 0.5 + (TAU - gap) * float(u) / seg
				var d := Vector3(cos(an), 0, sin(an) * sq)
				for e: Vector2 in [a, b]:
					var rr: float = e.x * (1.0 + wave * sin(an * 9.0) * clampf(1.0 - (e.y - (prof[0] as Vector2).y) / 0.7, 0.0, 1.0))
					q.append(off + Vector3(d.x * rr, e.y, d.z * rr))
					n.append(Vector3(cos(an) * slope.x, slope.y, sin(an) * slope.x / maxf(sq, 0.3)).normalized())
			for t: int in [0, 2, 1, 1, 2, 3]:
				_st.set_color(c)
				_st.set_normal(n[t])
				_st.add_vertex(q[t])
			if gap > 0.01: # 敞开的衣服看得见里子
				for t: int in [0, 1, 2, 1, 3, 2]:
					_st.set_color(c.darkened(0.35))
					_st.set_normal(-n[t])
					_st.add_vertex(q[t] - Vector3(n[t].x, 0, n[t].z) * 0.012)


func _build() -> void:
	var kind: String = spec["kind"]
	var coat: String = spec["coat"]
	var trim: String = spec["trim"]
	var inner: String = spec["inner"]
	_part(_torso, "torso", func() -> void:
		_lathe([Vector2(0.0, -0.06), Vector2(0.34, -0.05), Vector2(0.35, 0.2), Vector2(0.42, 0.55), Vector2(0.40, 0.82), Vector2(0.20, 0.98), Vector2(0.0, 1.0)], 0.78, inner)
		var g: float = {"robe": 0.75, "coat": 0.95, "suit": 0.62, "toga": 0.0}[kind]
		if kind == "toga":
			# 斜披的布：右肩露着，左肩搭一大片
			for i: int in range(9):
				var k: float = i / 8.0
				_ball(Vector3(lerpf(-0.36, 0.42, k), lerpf(0.10, 0.92, k), 0.24 - 0.06 * absf(k - 0.5)), Vector3(0.17, 0.10, 0.15), trim if i % 3 == 0 else coat)
			_ball(Vector3(0.40, 0.72, -0.12), Vector3(0.22, 0.32, 0.26), coat)
			_lathe([Vector2(0.385, -0.02), Vector2(0.385, 0.06)], 0.8, trim)
		else:
			_lathe([Vector2(0.40, -0.10), Vector2(0.405, 0.2), Vector2(0.47, 0.58), Vector2(0.45, 0.84), Vector2(0.23, 1.0)], 0.80, coat, g)
			for s: float in [-1.0, 1.0]: # 门襟
				for i: int in range(6):
					var y: float = 0.0 + i * 0.145
					var rr: float = [0.41, 0.43, 0.47, 0.49, 0.48, 0.40][i]
					var an: float = PI * 0.5 - s * (g * 0.5)
					_ball(Vector3(cos(an) * rr, y, sin(an) * rr * 0.80), Vector3(0.05, 0.09, 0.045), trim)
			if kind == "coat":
				for i: int in range(4):
					_ball(Vector3(0.0, 0.12 + i * 0.16, 0.345 + 0.012 * i), Vector3(0.035, 0.035, 0.03), trim)
		_collar(trim, inner))
	_part(_skirt, "skirt", _draw_skirt.bind(kind, coat, trim, inner))
	for s: float in [-1.0, 1.0]:
		_part(_leg_r if s < 0.0 else _leg_l, "leg", func() -> void:
			var cloth: String = {"robe": "#4a4040", "coat": "#f2ead8", "suit": trim, "toga": SKIN}[kind]
			_lathe([Vector2(0.12, -0.86), Vector2(0.125, -0.45), Vector2(0.18, 0.02)], 1.0, cloth, 0.0, 10)
			if kind == "coat":
				_lathe([Vector2(0.17, -0.48), Vector2(0.20, 0.02)], 1.0, trim, 0.0, 10)
			_ball(Vector3(0, -0.90, 0.09), Vector3(0.14, 0.09, 0.25), "#8a5a34" if kind == "toga" else "#2a2226")
			if kind == "coat":
				_box(Vector3(0, -0.84, 0.24), Vector3(0.12, 0.06, 0.05), "#f0c24a"))
	for s: float in [-1.0, 1.0]:
		var bare: bool = kind == "toga"
		_part(_arm_r if s < 0.0 else _arm_l, "arm", func() -> void:
			_ball(Vector3(0, -0.02, 0), Vector3(0.17, 0.17, 0.17), SKIN if bare else coat)
			_lathe([Vector2(0.125, -0.46), Vector2(0.155, 0.0)], 1.0, SKIN if bare else coat, 0.0, 10))
		_part(_fore_r if s < 0.0 else _fore_l, "fore", func() -> void:
			if bare:
				_lathe([Vector2(0.085, -0.38), Vector2(0.12, 0.02)], 1.0, SKIN, 0.0, 10)
			elif kind == "robe": # 大袖口
				_lathe([Vector2(0.25, -0.34), Vector2(0.15, 0.02)], 1.0, coat, 0.0, 12)
				_lathe([Vector2(0.26, -0.36), Vector2(0.245, -0.28)], 1.0, trim, 0.0, 12)
				_lathe([Vector2(0.09, -0.40), Vector2(0.10, -0.2)], 1.0, inner, 0.0, 10)
			else:
				_lathe([Vector2(0.115, -0.32), Vector2(0.13, 0.02)], 1.0, coat, 0.0, 10)
				if kind == "coat":
					_lathe([Vector2(0.19, -0.32), Vector2(0.17, -0.14)], 1.0, trim, 0.0, 12)
					_ball(Vector3(0, -0.35, 0), Vector3(0.15, 0.06, 0.15), "#ffffff")
				else:
					_lathe([Vector2(0.10, -0.37), Vector2(0.10, -0.30)], 1.0, inner, 0.0, 10)
			_ball(Vector3(0, -0.44, 0), Vector3(0.105, 0.12, 0.11), SKIN)
			_ball(Vector3(-s * 0.08, -0.42, 0.05), Vector3(0.04, 0.07, 0.04), SKIN))
	_part(_head, "head", _draw_head)
	var tail: Node3D = _node(_head, Vector3(0, 0.40, 0))
	_part(tail, "hair", _draw_hair)
	_hang.append(tail)
	var chin: Node3D = _node(_head, Vector3(0, 0.26, 0.26))
	_part(chin, "beard", _draw_beard)
	_hang.append(chin)


func _draw_skirt(kind: String, coat: String, trim: String, inner: String) -> void:
	match kind:
		"robe":
			_lathe([Vector2(0.72, -0.86), Vector2(0.60, -0.55), Vector2(0.45, -0.18), Vector2(0.41, 0.02)], 0.86, coat, 0.34, 26, 0.06)
			_lathe([Vector2(0.735, -0.88), Vector2(0.71, -0.80)], 0.86, trim, 0.34, 26, 0.06)
			_lathe([Vector2(0.62, -0.86), Vector2(0.40, -0.2), Vector2(0.38, 0.0)], 0.84, inner)
			_lathe([Vector2(0.425, -0.05), Vector2(0.43, 0.05)], 0.82, trim)
		"coat":
			_lathe([Vector2(0.70, -0.56), Vector2(0.58, -0.32), Vector2(0.44, -0.08), Vector2(0.41, 0.04)], 0.88, coat, 1.15, 24, 0.07)
			_lathe([Vector2(0.715, -0.58), Vector2(0.69, -0.51)], 0.88, trim, 1.15, 24, 0.07)
		"suit":
			_lathe([Vector2(0.46, -0.28), Vector2(0.43, -0.1), Vector2(0.41, 0.03)], 0.82, coat, 0.5)
		"toga":
			_lathe([Vector2(0.62, -0.80), Vector2(0.52, -0.45), Vector2(0.42, -0.1), Vector2(0.38, 0.05)], 0.86, coat, 0.0, 26, 0.08)
			_lathe([Vector2(0.635, -0.80), Vector2(0.615, -0.70)], 0.86, trim, 0.0, 26, 0.08)


func _collar(trim: String, inner: String) -> void:
	match spec["collar"] as String:
		"wide": # 大白领
			_lathe([Vector2(0.50, 0.76), Vector2(0.36, 0.95), Vector2(0.18, 1.02)], 0.86, "#fbf7ec", 0.35)
		"wing":
			for s: float in [-1.0, 1.0]:
				_box(Vector3(s * 0.15, 0.96, 0.25), Vector3(0.24, 0.20, 0.05), "#fbf7ec", Vector3(-0.4, s * 0.5, s * 0.35))
			_ball(Vector3(0, 0.78, 0.35), Vector3(0.12, 0.17, 0.07), "#fbf7ec")
		"cravat":
			for i: int in range(3):
				_ball(Vector3(0, 0.94 - i * 0.12, 0.29 + i * 0.05), Vector3(0.16 - i * 0.02, 0.09, 0.09), "#fdfaf2")
		"high":
			_lathe([Vector2(0.27, 0.86), Vector2(0.27, 1.10)], 0.95, spec["coat"], 0.9)
			_ball(Vector3(0, 0.95, 0.24), Vector3(0.17, 0.14, 0.10), "#fdfaf2")
			_ball(Vector3(0, 0.80, 0.34), Vector3(0.10, 0.12, 0.07), "#fdfaf2")
		"bands":
			for s: float in [-1.0, 1.0]:
				_box(Vector3(s * 0.09, 0.80, 0.37), Vector3(0.15, 0.30, 0.04), "#fdfaf2", Vector3(-0.18, 0, s * 0.10))
			_lathe([Vector2(0.27, 0.90), Vector2(0.22, 1.02)], 0.95, "#fdfaf2")
		"bow":
			_ball(Vector3(0, 0.90, 0.34), Vector3(0.05, 0.06, 0.05), "#1e1a22")
			for s: float in [-1.0, 1.0]:
				_ball(Vector3(s * 0.13, 0.90, 0.33), Vector3(0.11, 0.085, 0.04), "#1e1a22")
		"tie":
			for i: int in range(4):
				_box(Vector3(0, 0.88 - i * 0.14, 0.33 + 0.02 * i), Vector3(0.10 + 0.02 * i, 0.15, 0.04), "#c8283c" if i % 2 == 0 else "#f2e6d0", Vector3(-0.1, 0, 0))
		"knit":
			_lathe([Vector2(0.27, 0.90), Vector2(0.25, 1.04)], 0.95, trim)
			_box(Vector3(0, 0.55, 0.41), Vector3(0.03, 0.6, 0.03), inner)


func _draw_head() -> void:
	_lathe([Vector2(0.15, -0.10), Vector2(0.16, 0.14)], 1.0, SKIN, 0.0, 10)
	_ball(Vector3(0, 0.40, 0.02), Vector3(0.36, 0.41, 0.36), SKIN)
	_ball(Vector3(0, 0.22, 0.10), Vector3(0.25, 0.20, 0.25), SKIN) # 下巴
	_ball(Vector3(0, 0.36, 0.40), Vector3(0.055, 0.10, 0.09), "#e2ae84") # 鼻子
	for s: float in [-1.0, 1.0]:
		_ball(Vector3(s * 0.355, 0.37, 0.0), Vector3(0.05, 0.10, 0.07), SKIN)
		_ball(Vector3(s * 0.145, 0.42, 0.335), Vector3(0.054, 0.050, 0.04), "#fffdf6", 0.0)
		_ball(Vector3(s * 0.140, 0.42, 0.362), Vector3(0.036, 0.046, 0.03), "#1c1418", 0.0)
		_box(Vector3(s * 0.15, 0.535, 0.345), Vector3(0.16, 0.040, 0.05), (Color(spec["hair"] as String).darkened(0.35)).to_html(false), Vector3(-0.25, s * 0.35, -s * 0.10))
	if not spec.has("beard"):
		_box(Vector3(0, 0.205, 0.335), Vector3(0.13, 0.022, 0.03), "#8a4a3c", Vector3.ZERO, 0.0)
	if spec.has("glasses"):
		var r: float = 0.105 if spec["glasses"] == "round" else 0.088
		for s: float in [-1.0, 1.0]:
			for i: int in range(12):
				var a: float = TAU * i / 12.0
				_box(Vector3(s * 0.15 + cos(a) * r, 0.42 + sin(a) * r * 0.95, 0.395), Vector3(0.018, r * 0.58, 0.018), "#16121a", Vector3(0, 0, a), 0.0)
			_box(Vector3(s * 0.31, 0.43, 0.24), Vector3(0.02, 0.02, 0.30), "#16121a", Vector3(0, s * 0.35, 0), 0.0)
		_box(Vector3(0, 0.435, 0.405), Vector3(0.09, 0.024, 0.024), "#16121a", Vector3.ZERO, 0.0)


func _draw_hair() -> void: # 原点在头心
	var h: String = spec["hair"]
	var dk: String = Color(h).darkened(0.22).to_html(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sid)
	match spec["do"] as String:
		"wig", "wig_big": # 一层层卷：从头顶分缝垂到肩膀
			var big: float = 1.25 if spec["do"] == "wig_big" else 1.0
			_ball(Vector3(0, 0.12, -0.08), Vector3(0.40, 0.36, 0.40), h)
			for s: float in [-1.0, 1.0]:
				_ball(Vector3(s * 0.17, 0.32 * big, 0.10), Vector3(0.22, 0.16 * big, 0.22), h)
				for i: int in range(5):
					for j: int in range(2):
						_ball(Vector3(s * (0.36 + 0.035 * i * big), 0.18 - i * 0.17 * big, 0.12 - j * 0.24), Vector3(0.15 * big, 0.12 * big, 0.15), h if (i + j) % 2 == 0 else dk)
			for i: int in range(4):
				for j: int in range(3):
					_ball(Vector3((j - 1) * 0.22, 0.10 - i * 0.19 * big, -0.36 - 0.02 * i), Vector3(0.17, 0.13, 0.13), h if (i + j) % 2 == 1 else dk)
		"long":
			_ball(Vector3(0, 0.12, -0.07), Vector3(0.40, 0.35, 0.40), h)
			for s: float in [-1.0, 1.0]:
				_ball(Vector3(s * 0.13, 0.36, 0.14), Vector3(0.20, 0.10, 0.20), h)
				for i: int in range(5):
					_ball(Vector3(s * (0.33 + 0.02 * i), 0.18 - i * 0.14, 0.08 - 0.02 * i), Vector3(0.10 + 0.012 * i, 0.15, 0.17), h if i % 2 == 0 else dk)
			for i: int in range(5):
				_ball(Vector3(0, 0.12 - i * 0.14, -0.28), Vector3(0.36, 0.14, 0.14), h if i % 2 == 0 else dk)
		"side": # 头顶光，两侧有
			for s: float in [-1.0, 1.0]:
				for i: int in range(3):
					_ball(Vector3(s * 0.33, 0.12 - i * 0.12, -0.06 - 0.05 * i), Vector3(0.10, 0.12, 0.16), h if i % 2 == 0 else dk)
			_ball(Vector3(0, -0.02, -0.26), Vector3(0.33, 0.24, 0.16), h)
			if not spec.has("hat"):
				_ball(Vector3(0.05, 0.36, -0.08), Vector3(0.26, 0.07, 0.24), h)
		"curly":
			_ball(Vector3(0, 0.16, -0.08), Vector3(0.38, 0.34, 0.36), dk)
			for i: int in range(26):
				var a: float = rng.randf() * TAU
				var e: float = rng.randf_range(0.0, 1.0)
				var p := Vector3(cos(a) * 0.38 * cos(e * 1.3), 0.12 + 0.36 * sin(e * 1.4), sin(a) * 0.36 * cos(e * 1.3) - 0.06)
				if p.z > 0.16 and p.y < 0.30:
					continue
				_ball(p, Vector3.ONE * rng.randf_range(0.09, 0.13), h if i % 3 != 0 else dk)
		"wild": # 一头炸开的白发
			_ball(Vector3(0, 0.14, -0.10), Vector3(0.42, 0.36, 0.38), h)
			for i: int in range(40):
				var a: float = rng.randf() * TAU
				var e: float = rng.randf_range(-0.25, 1.35)
				var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e) - 0.12).normalized()
				if d.z > 0.45 and d.y < 0.62:
					continue
				var st_len: float = rng.randf_range(0.17, 0.30)
				var b := Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
				OldMoves._part(_st, OldMoves._cyl(0.115, 0.012, st_len + 0.2, 7), Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.10, -0.04) + d * (0.36 + st_len * 0.4)), Color(h if i % 3 != 0 else "#d8d8dc"))
		"back":
			_ball(Vector3(0, 0.18, -0.09), Vector3(0.385, 0.33, 0.37), h)
			for i: int in range(5):
				_ball(Vector3((i - 2) * 0.13, 0.36 - 0.03 * absf(i - 2), 0.08), Vector3(0.10, 0.10, 0.22), h if i % 2 == 0 else dk)
	match String(spec.get("hat", "")):
		"cap": # 高斯的黑天鹅绒帽
			_lathe([Vector2(0.40, 0.14), Vector2(0.44, 0.22), Vector2(0.47, 0.40), Vector2(0.40, 0.52), Vector2(0.0, 0.56)], 1.0, "#2a2430", 0.0, 18, 0.0, Vector3(0.0, 0.0, -0.05))
			_lathe([Vector2(0.415, 0.10), Vector2(0.415, 0.19)], 1.0, "#e0ab3e", 0.0, 18, 0.0, Vector3(0.0, 0.0, -0.05))
			_ball(Vector3(0, 0.57, -0.05), Vector3(0.06, 0.05, 0.06), "#e0ab3e")
		"turban": # 欧拉的头巾
			_ball(Vector3(0, 0.24, -0.06), Vector3(0.42, 0.34, 0.42), "#f1ece0")
			for i: int in range(4):
				var b := Basis(Vector3.BACK, -0.28 + i * 0.17)
				for j: int in range(16):
					var a: float = TAU * j / 16.0
					_ball(b * Vector3(cos(a) * (0.43 - 0.03 * i), 0.12 + i * 0.12, sin(a) * (0.42 - 0.03 * i)) + Vector3(0, 0, -0.05), Vector3(0.10, 0.065, 0.10), "#f7f3e8" if i % 2 == 0 else "#8fb8dc")
			_ball(Vector3(-0.36, 0.02, -0.22), Vector3(0.10, 0.24, 0.10), "#f7f3e8")


func _draw_beard() -> void: # 原点在嘴边
	if not spec.has("beard"):
		return
	var h: String = spec["hair"]
	var dk: String = Color(h).darkened(0.2).to_html(false)
	var kind: String = spec["beard"]
	if kind in ["stache", "bigstache", "full", "huge", "long"]:
		var w: float = 0.12 if kind == "stache" else 0.15
		for s: float in [-1.0, 1.0]:
			_ball(Vector3(s * w * 0.62, 0.005, 0.10), Vector3(w * 0.72, 0.042 if kind == "stache" else 0.065, 0.05), h)
	if kind == "stache":
		_ball(Vector3(0, -0.11, 0.09), Vector3(0.045, 0.06, 0.04), h)
	if kind in ["full", "huge", "long"]:
		var n: int = {"full": 3, "huge": 5, "long": 5}[kind]
		var wide: float = {"full": 0.24, "huge": 0.34, "long": 0.22}[kind]
		for i: int in range(n):
			var k: float = i / float(n)
			for j: int in range(5):
				var x: float = (j - 2) * 0.5
				_ball(Vector3(x * wide * (1.0 - k * 0.45), -0.08 - i * 0.12 - 0.05 * (1.0 - absf(x)), 0.05 - absf(x) * 0.10 + 0.03 * k), Vector3(0.10, 0.12, 0.09) * (1.0 - k * 0.2), h if (i + j) % 2 == 0 else dk)


# —— 动作 ——
## 把目标关节角换成 p；没写的回到平常站姿。quick 越大越快到位
func pose(p: Dictionary, quick: float = 12.0) -> void:
	_quick = quick
	for k: String in REST:
		_want[k] = float(p.get(k, REST[k]))


func pop_from_page(k: float) -> void:
	pop = k


func set_look(flash: Color, a: float = 1.0, lit: float = 0.0, paper: float = 0.0) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("flash", flash)
		m.set_shader_parameter("alpha", a)
		m.set_shader_parameter("lit", lit)
		m.set_shader_parameter("paper", paper)
	for m: ShaderMaterial in _lines:
		m.set_shader_parameter("alpha", a)


## speed：这一帧走多快（米/秒），腿和衣摆跟着它
func tick(delta: float, speed: float = 0.0) -> void:
	_t += delta
	var e: float = 1.0 - exp(-delta * _quick)
	for k: String in _cur:
		_cur[k] = lerpf(_cur[k], _want[k], e)
	_go = lerpf(_go, clampf(absf(speed) / 3.0, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	_stride += delta * speed * 2.05
	var sw: float = sin(_stride) * _go
	var up: float = absf(cos(_stride)) * _go
	var br: float = sin(_t * 2.3)
	_hip.position = Vector3(0.05 * sin(_stride) * _go, 0.98 + _cur["y"] + 0.10 * up, 0)
	_hip.rotation = Vector3(0, 0.16 * sw, 0.05 * sw)
	_torso.rotation = Vector3(_cur["b"] + 0.10 * _go + 0.012 * br, _cur["by"] - 0.24 * sw, _cur["bz"] - 0.06 * sw)
	_torso.scale = Vector3(1.0, 1.0 + 0.008 * br, 1.0)
	_head.rotation = Vector3(_cur["hx"] - 0.06 * _go - 0.02 * br, _cur["hy"] - _cur["by"] * 0.5 + 0.10 * sw, -_cur["bz"] * 0.5)
	_arm_r.rotation = Vector3(_cur["rx"] + 0.45 * sw, 0, -_cur["rz"] - 0.02 * br)
	_arm_l.rotation = Vector3(_cur["lx"] - 0.65 * sw, 0, _cur["lz"] + 0.02 * br)
	_fore_r.rotation.x = -_cur["re"]
	_fore_l.rotation.x = -_cur["le"] - 0.25 * _go
	_leg_r.rotation.x = -0.75 * sw + _cur["rl"]
	_leg_l.rotation.x = 0.75 * sw + _cur["ll"]
	_leg_r.position.y = 0.12 * maxf(0.0, cos(_stride)) * _go - _cur["y"] * 0.6
	_leg_l.position.y = 0.12 * maxf(0.0, -cos(_stride)) * _go - _cur["y"] * 0.6
	_skirt.rotation = Vector3(0.13 * _go + 0.05 * sin(_stride * 2.0) * _go - _cur["b"] * 0.25, 0, 0.07 * sw)
	for i: int in range(_hang.size()):
		_hang[i].rotation.x = 0.05 * sin(_t * 2.3 - 0.6) + 0.07 * sin(_stride * 2.0 - 0.8) * _go - _cur["b"] * 0.12
		_hang[i].rotation.z = 0.04 * sin(_t * 1.7 + i) - 0.05 * sw
	# 立体贺卡：先是贴在书页上的一张纸片，绕着脚底弹起来，再鼓成立体
	var fl: float = clampf(pop / 0.55, 0.0, 1.0)
	var fat: float = clampf((pop - 0.45) / 0.55, 0.0, 1.0)
	var over: float = sin(fat * PI) * 0.30
	_flat = Vector3(1.0 + over * 0.35, 1.0 - over * 0.25, maxf(0.03, fat + over))
	_lie = -PI * 0.5 * pow(1.0 - fl, 1.6) + (0.16 * sin(fl * PI * 2.0) if fl < 1.0 else 0.0)


var _lie: float = 0.0
var _flat := Vector3.ONE # 纸片有多扁

## 外面摆位置时要乘上它（躺在书页上时整个人往后倒）
func lie_basis() -> Basis:
	return Basis(Vector3.RIGHT, _lie)

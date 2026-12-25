class_name BookRig
extends Node3D
## 立体课本：两片封面绕着书脊开合，里面两叠纸 + 几张一直在翻的书页，下面挂一条书签。
## 只有几个量在变：open 开多大、lie 躺平多少、flap 扇封面、flip 一秒翻几页、spin 整本转几圈。

const W := 2.75
const H := 3.75
const T := 0.62
const PAGE: Shader = preload("res://boss/book3d/page.gdshader")

var open: float = 0.0
var lie: float = 0.0
var flap: float = 0.0
var flip: float = 0.0
var tumble: float = 0.0
var yaw: float = 0.0
var want_open: float = 0.0
var want_lie: float = 0.0
var want_flap: float = 0.0
var want_flip: float = 0.0
var lean: float = 0.60 # 平时往后仰一点，正对镜头
var want_lean: float = 0.60

var _t: float = 0.0
var _wait: float = 0.0
var _faces: Array[Texture2D] = [] # 书里的每一面：偶数在左、奇数在右
var _at: int = 0 # 现在摊开的是第几对
var _leaf: Dictionary = {} # 正在翻的那张：k 翻到哪、sec 要翻多久
var _spine: Node3D
var _core: Node3D
var _hf: Node3D # 前封面的铰链
var _hb: Node3D # 后封面的铰链
var _block_l: MeshInstance3D
var _block_r: MeshInstance3D
var _top_l: MeshInstance3D
var _top_r: MeshInstance3D
var _tabs: Array[Node3D] = []
var _ribbon: Node3D
var _solids: Array[ShaderMaterial] = []
var _pages: Array[ShaderMaterial] = []


func setup(book: String) -> void:
	var cover := Color("#c61024") if book == "math" else Color("#141014")
	var spine := Color("#141014") if book == "math" else Color("#7d0a18")
	var tl: Texture2D = load("res://boss/book3d/%s_l.png" % book)
	var tr: Texture2D = load("res://boss/book3d/%s_r.png" % book)
	_core = Node3D.new()
	add_child(_core)
	var st := _st()
	OldMoves._part(st, OldMoves._bx(Vector3(0.14, H + 0.16, T + 0.18)), Transform3D(Basis.IDENTITY, Vector3(-0.05, 0, 0)), spine)
	for y: float in [1.35, 1.12, -1.12, -1.35]:
		OldMoves._part(st, OldMoves._bx(Vector3(0.17, 0.06, T + 0.20)), Transform3D(Basis.IDENTITY, Vector3(-0.055, y, 0)), Color("#f3e2ba") if book != "math" else Color("#e02038"))
	_spine = Node3D.new()
	_core.add_child(_spine)
	_solid(st, _spine)
	_hf = _cover(T * 0.5, cover, load("res://boss/book3d/%s_cover.png" % book), 1.0)
	_hb = _cover(-T * 0.5, cover, null, -1.0)
	_block_l = _block(_hf, -1.0)
	_block_r = _block(_hb, 1.0)
	_top_l = _sheet(_hf, tl, tl, true)
	_top_r = _sheet(_hb, tr, tr, false)
	_faces = [tl, tr]
	for i: int in range(2, 8):
		var f: String = "res://boss/book3d/%s_p%d.png" % [book, i]
		if ResourceLoader.exists(f):
			_faces.append(load(f))
	_leaf = {"m": _sheet(_core, tr, tl, false), "k": -1.0, "sec": 0.8}
	_at = randi() % (_faces.size() / 2)
	_show(_at, _at)
	# 书页上头伸出来的三张便利贴
	for q: Array in [["dx" if book == "math" else "F=ma", Color("#f3e2ba"), true, 1.9], ["Σ∞" if book == "math" else "E=mc²", Color("#ffd23c"), false, 0.8], ["∫" if book == "math" else "Ψ", Color("#faf5e8"), false, 2.0]]:
		var g := Node3D.new()
		var s2 := _st()
		OldMoves._part(s2, OldMoves._bx(Vector3(0.62, 0.72, 0.04)), Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), q[1])
		_solid(s2, g)
		var l := Label3D.new()
		l.text = q[0]
		l.font = P5Theme.serif_heavy_font()
		l.font_size = 64
		l.pixel_size = 0.0055 if (q[0] as String).length() < 4 else 0.0036
		l.outline_size = 0
		l.modulate = Color("#c61024")
		l.shaded = false
		l.double_sided = false
		l.render_priority = 6
		l.position = Vector3(0, 0.42, 0.03)
		g.add_child(l)
		(_hf if q[2] else _hb).add_child(g)
		g.position = Vector3(q[3], H * 0.5 - 0.22, -0.16 if q[2] else 0.16)
		if q[2]:
			g.rotation.y = PI
		_tabs.append(g)
	# 书签：两截红布
	_ribbon = Node3D.new()
	_ribbon.position = Vector3(0.35, -H * 0.5 + 0.05, 0)
	_core.add_child(_ribbon)
	var s3 := _st()
	OldMoves._part(s3, OldMoves._bx(Vector3(0.26, 0.62, 0.03)), Transform3D(Basis.IDENTITY, Vector3(0, -0.31, 0)), Color("#e02038"))
	_solid(s3, _ribbon)
	var tip := Node3D.new()
	tip.position.y = -0.60
	_ribbon.add_child(tip)
	var s4 := _st()
	OldMoves._part(s4, OldMoves._bx(Vector3(0.26, 0.40, 0.03)), Transform3D(Basis.IDENTITY, Vector3(0, -0.20, 0)), Color("#c61024"))
	_solid(s4, tip)
	_tabs.append(tip)
	tick(0.0, Color(1, 1, 1, 0))


func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _solid(st: SurfaceTool, to: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = OldMoves._solid(st, 3.0)
	_solids.append(mi.material_override as ShaderMaterial)
	to.add_child(mi)
	return mi


func _cover(z: float, col: Color, tex: Texture2D, side: float) -> Node3D:
	var h := Node3D.new()
	h.position.z = z
	_core.add_child(h)
	var st := _st()
	OldMoves._part(st, OldMoves._bx(Vector3(W + 0.12, H + 0.16, 0.10)), Transform3D(Basis.IDENTITY, Vector3(W * 0.5, 0, side * 0.05)), col)
	OldMoves._part(st, OldMoves._bx(Vector3(W - 0.04, H, 0.02)), Transform3D(Basis.IDENTITY, Vector3(W * 0.5, 0, -side * 0.01)), Color("#f3e2ba"))
	_solid(st, h)
	if tex != null:
		var m: ShaderMaterial = _page_mat(tex, tex)
		var q := QuadMesh.new()
		q.size = Vector2(W + 0.02, H + 0.06)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(W * 0.5, 0, 0.112)
		h.add_child(mi)
	return h


func _block(h: Node3D, side: float) -> MeshInstance3D:
	var st := _st()
	# 一叠纸：几层深浅不一的薄片，侧面看得见纸边
	for i: int in range(6):
		OldMoves._part(st, OldMoves._bx(Vector3(W - 0.16 - 0.02 * (i % 2), H - 0.14 - 0.03 * (i % 2), 1.0 / 6.0)), Transform3D(Basis.IDENTITY, Vector3(W * 0.5 - 0.02, 0, (i + 0.5) / 6.0 * side)), Color("#f6eeda") if i % 2 == 0 else Color("#d9cba8"))
	return _solid(st, h)


func _page_mat(a: Texture2D, b: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAGE
	m.render_priority = 5
	m.set_shader_parameter("front", a)
	m.set_shader_parameter("back", b)
	m.set_shader_parameter("wide", W)
	_pages.append(m)
	return m


## left：贴在左边那叠上的页，字要从书脊往左排，所以 u 反过来
func _sheet(h: Node3D, a: Texture2D, b: Texture2D, left: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 12
	var w: float = W - 0.14
	var hh: float = (H - 0.12) * 0.5
	for i: int in range(n):
		for q: Vector2 in ([Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)] if not left else [Vector2(0, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]):
			var u: float = (i + q.x) / n
			st.set_uv(Vector2(1.0 - u if left else u, q.y))
			st.add_vertex(Vector3(u * w, hh - q.y * hh * 2.0, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _page_mat(a, b)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-W, -H, -W), Vector3(W * 2, H * 2, W * 2))
	h.add_child(mi)
	return mi


func snap() -> void:
	open = want_open
	lie = want_lie


func tick(delta: float, flash: Color) -> void:
	_t += delta
	var e: float = 1.0 - exp(-delta * 13.0)
	open = lerpf(open, want_open, e)
	lie = lerpf(lie, want_lie, 1.0 - exp(-delta * 18.0))
	flap = lerpf(flap, want_flap, e)
	lean = lerpf(lean, want_lean, e)
	flip = lerpf(flip, want_flip, e)
	var o: float = clampf(open + flap * 0.34 * sin(_t * 15.0), 0.0, 1.06)
	_hf.rotation.y = -2.79 * o
	_hb.rotation.y = -0.35 * o
	# 书脊跟着转到背后去，两片封面的铰链就到了左右两边，摊开以后两边一样高
	var sa: float = -PI * 0.5 * minf(o, 1.0)
	var hs: float = T * 0.5 * lerpf(1.0, 0.5, minf(o, 1.0))
	_spine.rotation.y = sa
	_hf.position = Vector3(sin(sa), 0, cos(sa)) * hs
	_hb.position = -_hf.position
	var tr: float = lerpf(T - 0.04, 0.26, minf(o * 2.0, 1.0))
	var tl: float = lerpf(0.02, 0.26, minf(o * 2.0, 1.0))
	_block_r.scale.z = tr
	_block_l.scale.z = tl
	var tuck: float = -0.066 * minf(o, 1.0) # 两叠纸往书脊里收，中缝合上
	_block_l.position.x = tuck
	_block_r.position.x = tuck
	_top_r.position = Vector3(tuck, 0, tr + 0.012)
	_top_l.position = Vector3(tuck, 0, -tl - 0.012)
	_top_l.visible = o > 0.05
	_top_r.visible = o > 0.05
	(_top_l.material_override as ShaderMaterial).set_shader_parameter("bend", -0.16 * o)
	(_top_r.material_override as ShaderMaterial).set_shader_parameter("bend", 0.16 * o)
	_turn(delta, o)
	for i: int in range(_tabs.size()):
		_tabs[i].rotation.z = 0.10 * sin(_t * 5.0 + i * 1.7) + flap * 0.25 * sin(_t * 15.0 + i)
	_ribbon.rotation.z = 0.16 * sin(_t * 3.1)
	_ribbon.rotation.x = -lie * 1.2
	# 合着时书脊在左、封面居中；翻开后书脊居中
	_core.position.x = lerpf(-W * 0.5, 0.0, minf(o * 1.15, 1.0))
	var b := Basis(Vector3.UP, yaw * (1.0 - lie)) * Basis(Vector3.RIGHT, lerpf(-lean, -PI * 0.5, lie)) * Basis(Vector3.BACK, 0.05 * sin(_t * 1.9) * (1.0 - lie) * minf(lean * 2.0, 1.0))
	if tumble != 0.0:
		b = b * Basis(Vector3.UP, tumble)
	basis = b
	for m: ShaderMaterial in _solids:
		m.set_shader_parameter("flash", flash)
	for m: ShaderMaterial in _pages:
		m.set_shader_parameter("flash", flash)


## 左边印第 l 对的左页，右边印第 r 对的右页
func _show(l: int, r: int) -> void:
	(_top_l.material_override as ShaderMaterial).set_shader_parameter("front", _faces[l * 2])
	(_top_l.material_override as ShaderMaterial).set_shader_parameter("back", _faces[l * 2])
	(_top_r.material_override as ShaderMaterial).set_shader_parameter("front", _faces[r * 2 + 1])
	(_top_r.material_override as ShaderMaterial).set_shader_parameter("back", _faces[r * 2 + 1])


## 翻一页：正面是右页，背面是下一对的左页；起手和落下都正好贴在两边那叠纸上，落稳了左边才换
func _turn(delta: float, o: float) -> void:
	var mi: MeshInstance3D = _leaf["m"]
	var n: int = _faces.size() / 2
	var k: float = _leaf["k"]
	if k < 0.0:
		_wait -= delta
		if flip > 0.25 and o > 0.8 and _wait <= 0.0:
			k = 0.0
			_leaf["sec"] = minf(0.95, 0.80 / maxf(flip, 0.1))
			_wait = maxf(1.0 / maxf(flip, 0.1) - float(_leaf["sec"]), 0.0)
			var pm := mi.material_override as ShaderMaterial
			pm.set_shader_parameter("front", _faces[_at * 2 + 1])
			pm.set_shader_parameter("back", _faces[(_at + 1) % n * 2])
			_show(_at, (_at + 1) % n)
	else:
		k += delta / float(_leaf["sec"])
		if k >= 1.0:
			k = -1.0
			_at = (_at + 1) % n
			_show(_at, _at)
	_leaf["k"] = k
	mi.visible = k >= 0.0 and o > 0.35
	if not mi.visible:
		return
	var e: float = smoothstep(0.0, 1.0, k)
	var from: Vector3 = _hb.transform * _top_r.position
	var to: Vector3 = _hf.transform * _top_l.position
	mi.rotation.y = lerpf(_hb.rotation.y, _hf.rotation.y, e)
	mi.position = from.lerp(to, e) + Vector3(0, 0, 0.014)
	# 前半截捏着纸边走，纸边在前；过了中间被风顶着，纸边落在后头
	(mi.material_override as ShaderMaterial).set_shader_parameter("bend", lerpf(0.16, -0.16, e) * o + 0.62 * sin(k * TAU))
	(_top_l.material_override as ShaderMaterial).set_shader_parameter("dim", 1.0 - 0.16 * sin(clampf(k * 2.0 - 1.0, 0.0, 1.0) * PI))
	(_top_r.material_override as ShaderMaterial).set_shader_parameter("dim", 1.0 - 0.16 * sin(clampf(k * 2.0, 0.0, 1.0) * PI))


## 荧光笔：朝 -Y 是笔头，原点在笔尖
static func marker() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._bx(Vector3(0.42, 0.34, 0.20)), Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0)), Color("#e8c400"))
	OldMoves._part(st, OldMoves._cyl(0.26, 0.40, 0.34), Transform3D(Basis.IDENTITY, Vector3(0, 0.50, 0)), Color("#2a2a30"))
	OldMoves._part(st, OldMoves._cyl(0.44, 0.44, 1.75), Transform3D(Basis.IDENTITY, Vector3(0, 1.54, 0)), Color("#ffe11a"))
	OldMoves._part(st, OldMoves._cyl(0.455, 0.455, 0.42), Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 0)), Color("#2a2a30"))
	OldMoves._part(st, OldMoves._cyl(0.40, 0.36, 0.30), Transform3D(Basis.IDENTITY, Vector3(0, 2.56, 0)), Color("#2a2a30"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.4))
	return g


## 一沓作业
static func homework() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(7):
		OldMoves._part(st, OldMoves._bx(Vector3(1.6, 0.13, 2.1)), Transform3D(Basis(Vector3.UP, 0.12 * sin(i * 2.3)), Vector3(0.05 * sin(i * 1.7), i * 0.135, 0)), Color("#faf5e8") if i % 2 == 0 else Color("#d9cba8"))
	OldMoves._part(st, OldMoves._bx(Vector3(1.75, 0.05, 0.22)), Transform3D(Basis.IDENTITY, Vector3(0, 0.98, 0)), Color("#c61024"))
	OldMoves._part(st, OldMoves._bx(Vector3(0.22, 0.05, 2.2)), Transform3D(Basis.IDENTITY, Vector3(0, 0.99, 0)), Color("#c61024"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.2))
	return g


## 印章：手柄朝上
static func stamp(r: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._cyl(r, r, 0.16, 20), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), Color("#e02038"))
	OldMoves._part(st, OldMoves._cyl(r * 0.94, r * 0.80, 0.22, 20), Transform3D(Basis.IDENTITY, Vector3(0, 0.18, 0)), Color("#8a4a26"))
	OldMoves._part(st, OldMoves._cyl(r * 0.30, r * 0.24, 0.42, 12), Transform3D(Basis.IDENTITY, Vector3(0, 0.48, 0)), Color("#a85c30"))
	var sp := SphereMesh.new()
	sp.radius = r * 0.42
	sp.height = r * 0.84
	OldMoves._part(st, sp, Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0)), Color("#c87840"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.2))
	return g


## 飞出去的纸刃：折过一道的一页纸
static func blade() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		OldMoves._part(st, OldMoves._bx(Vector3(0.46, 0.035, 1.05)), Transform3D(Basis(Vector3.BACK, s * 0.34), Vector3(s * 0.21, 0.07, 0)), Color("#faf5e8") if s < 0.0 else Color("#e6dabb"))
		OldMoves._part(st, OldMoves._bx(Vector3(0.30, 0.04, 0.05)), Transform3D(Basis(Vector3.BACK, s * 0.34), Vector3(s * 0.21, 0.09, -0.25)), Color("#c61024"))
		OldMoves._part(st, OldMoves._bx(Vector3(0.30, 0.04, 0.05)), Transform3D(Basis(Vector3.BACK, s * 0.34), Vector3(s * 0.21, 0.09, 0.0)), Color("#2a2228"))
		OldMoves._part(st, OldMoves._bx(Vector3(0.22, 0.04, 0.05)), Transform3D(Basis(Vector3.BACK, s * 0.34), Vector3(s * 0.21, 0.09, 0.25)), Color("#2a2228"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.0))
	return g


static func apple() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp := SphereMesh.new()
	sp.radius = 0.56
	sp.height = 1.02
	OldMoves._part(st, sp, Transform3D.IDENTITY, Color("#d61f2c"))
	OldMoves._part(st, OldMoves._cyl(0.05, 0.035, 0.34, 6), Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0.02, 0.62, 0)), Color("#5a3418"))
	OldMoves._part(st, OldMoves._bx(Vector3(0.36, 0.05, 0.20)), Transform3D(Basis(Vector3.BACK, 0.45), Vector3(0.22, 0.66, 0)), Color("#3fae4a"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.2))
	return g


static func iron(r: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	OldMoves._part(st, sp, Transform3D.IDENTITY, Color("#4a505c"))
	OldMoves._part(st, OldMoves._cyl(r * 0.24, r * 0.24, 0.12, 12), Transform3D(Basis.IDENTITY, Vector3(0, r, 0)), Color("#2a2e36"))
	var g := Node3D.new()
	g.add_child(OldMoves._solid(st, 2.4))
	return g

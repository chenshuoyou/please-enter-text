class_name TankVisual
extends Node3D
## 装甲车外观：纯代码低多边形"警用防暴装甲车"。本地 +Z 为车头。
## 同材质零件合并成一个网格，绘制次数不随零件数增长；履带齿与负重轮按真实行驶距离转动。

const NAVY := Color("#2f4a80")
const NAVY_DARK := Color("#22345c")
const PLATE := Color("#5f7299")
const WHITE := Color("#eef2f8")
const RUBBER := Color("#1b1d24")
const STEEL := Color("#8a93a3")
const HAZARD := Color("#f2c230")
const DARK := Color("#14161c")
const BELT_X := 1.14
const BELT_W := 0.46
const BELT_HALF := 1.42 # 履带直线段半长
const BELT_R := 0.40
const CLEATS := 26

var armor_mats: Array[StandardMaterial3D] = []
var siren_red: StandardMaterial3D
var siren_blue: StandardMaterial3D
var turret: Node3D
var barrel: MeshInstance3D
var turret_mesh: Mesh # 击毁时炸飞的炮塔用同一个网格

var _mats := {}
var _tools := {}
var _wheels: Array[Node3D] = []
var _cleats: Array[MultiMesh] = []
var _roll: Array[float] = [0.0, 0.0]
var _last_pos := Vector3.INF
var _last_yaw := 0.0


func build() -> void:
	_mat("navy", NAVY, 0.25, 0.5, true)
	_mat("navy_dark", NAVY_DARK, 0.25, 0.55, true)
	_mat("plate", PLATE, 0.35, 0.42, true)
	_mat("white", WHITE, 0.1, 0.5, true)
	_mat("rubber", RUBBER, 0.0, 0.9)
	_mat("steel", STEEL, 0.6, 0.35)
	_mat("hazard", HAZARD, 0.1, 0.5, true)
	_mat("dark", DARK, 0.1, 0.8)
	_mat("lamp", Palette.CAR_HEADLIGHT, 0.0, 0.3)
	_glow(_mats["lamp"], Palette.CAR_HEADLIGHT, 2.6)
	_mat("glass", Palette.POLICE_SWAT_VISOR, 0.1, 0.2)
	_glow(_mats["glass"], Palette.POLICE_SWAT_VISOR, 0.7)
	siren_red = _mat("red", Palette.SIREN_RED, 0.0, 0.3)
	siren_blue = _mat("blue", Palette.SIREN_BLUE, 0.0, 0.3)
	_glow(siren_red, Palette.SIREN_RED, 3.2)
	_glow(siren_blue, Palette.SIREN_BLUE, 3.2)
	_build_hull()
	_build_tracks()
	_build_turret()


# ---------------- 车身 ----------------

func _build_hull() -> void:
	# 下车体：侧面看是船形，前后都有斜面
	_loft("navy_dark", _rect(1.80, 2.70, 0.30, 0.0), _rect(1.80, 3.55, 0.92, 0.0))
	# 上车体：四面内倾，前脸斜得更多
	_loft("navy", _rect(2.62, 3.55, 0.92, 0.0), _rect(2.62, 3.40, 1.08, 0.0))
	_loft("navy", _rect(2.62, 3.40, 1.08, 0.0), _quad(1.86, -1.62, 1.02, 1.56))
	# 前斜面贴一块浅色附加装甲 + 驾驶员观察窗
	var slope := Basis(Vector3.RIGHT, atan2(0.48, 0.68))
	_box("plate", Vector3(1.50, 0.07, 0.50), Vector3(0, 1.29, 1.44), slope, 0.03)
	_box("glass", Vector3(0.40, 0.05, 0.13), Vector3(-0.38, 1.40, 1.36), slope, 0.0)
	_box("glass", Vector3(0.40, 0.05, 0.13), Vector3(0.38, 1.40, 1.36), slope, 0.0)
	# 侧裙板：每侧四块，上白下蓝的警车腰线
	for s in [-1.0, 1.0]:
		for i in 4:
			var z := -1.26 + i * 0.84
			_box("plate" if i % 2 else "navy", Vector3(0.09, 0.40, 0.78), Vector3(s * 1.41, 0.80, z), Basis(Vector3.BACK, s * 0.10), 0.03)
			_box("white", Vector3(0.05, 0.13, 0.79), Vector3(s * 1.455, 0.86, z), Basis(Vector3.BACK, s * 0.10), 0.0)
		# 挡泥板
		_box("navy_dark", Vector3(0.62, 0.07, 3.66), Vector3(s * 1.10, 1.02, 0.0), Basis.IDENTITY, 0.03)
		# 白色翼子板条，俯视时勾出车身轮廓
		_box("white", Vector3(0.12, 0.04, 2.70), Vector3(s * 1.18, 1.09, -0.12), Basis.IDENTITY, 0.0)
		# 大灯 + 护框
		_box("dark", Vector3(0.40, 0.26, 0.16), Vector3(s * 0.98, 1.17, 1.66), Basis.IDENTITY, 0.04)
		_box("lamp", Vector3(0.30, 0.16, 0.08), Vector3(s * 0.98, 1.17, 1.74), Basis.IDENTITY, 0.03)
		# 排气管
		_cyl("steel", 0.09, 0.09, 0.62, Vector3(s * 0.80, 1.30, -1.72), Basis(Vector3.RIGHT, PI * 0.5), 8)
		_cyl("dark", 0.06, 0.06, 0.04, Vector3(s * 0.80, 1.30, -2.04), Basis(Vector3.RIGHT, PI * 0.5), 8)
		# 车尾工具箱
		_box("plate", Vector3(0.46, 0.24, 0.62), Vector3(s * 1.04, 1.18, -1.28), Basis.IDENTITY, 0.05)
	# 发动机格栅
	_box("dark", Vector3(1.16, 0.05, 0.52), Vector3(0, 1.57, -1.28), Basis.IDENTITY, 0.0)
	for i in 5:
		_box("steel", Vector3(1.10, 0.05, 0.045), Vector3(0, 1.60, -1.48 + i * 0.10), Basis.IDENTITY, 0.0)
	_build_plow()
	_flush(self)
	_decal("警察", self, Vector3(0, 1.345, 1.50), Vector3(-PI * 0.5 + atan2(0.48, 0.68), 0, 0), 60, WHITE)


# 车头 V 形推土铲，黄黑警示条
func _build_plow() -> void:
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.UP, s * 0.30) * Basis(Vector3.RIGHT, -0.16)
		var c := Vector3(s * 0.70, 0.52, 2.02)
		_box("hazard", Vector3(1.46, 0.66, 0.12), c, b, 0.04)
		for i in 4:
			var x := (-0.52 + i * 0.35)
			_box("dark", Vector3(0.15, 0.66, 0.02), c + b * Vector3(x, 0, 0.065), b * Basis(Vector3.BACK, -s * 0.32), 0.0)
		_box("steel", Vector3(1.48, 0.10, 0.18), c + b * Vector3(0, -0.34, 0.03), b, 0.03)
		_box("steel", Vector3(1.46, 0.07, 0.17), c + b * Vector3(0, 0.35, 0.0), b, 0.02)
		# 推臂
		_box("steel", Vector3(0.14, 0.14, 0.60), Vector3(s * 0.62, 0.62, 1.74), Basis.IDENTITY, 0.03)


# ---------------- 履带 ----------------

func _build_tracks() -> void:
	for side in 2:
		var x := -BELT_X if side == 0 else BELT_X
		# 履带本体：两头圆的长条
		var ring := PackedVector2Array()
		for i in 9:
			var a := -PI * 0.5 + PI * i / 8.0
			ring.append(Vector2(BELT_HALF + cos(a) * BELT_R, 0.42 + sin(a) * BELT_R))
		for i in 9:
			var a := PI * 0.5 + PI * i / 8.0
			ring.append(Vector2(-BELT_HALF + cos(a) * BELT_R, 0.42 + sin(a) * BELT_R))
		var l := PackedVector3Array()
		var r := PackedVector3Array()
		for p in ring:
			l.append(Vector3(x - BELT_W * 0.5, p.y, p.x))
			r.append(Vector3(x + BELT_W * 0.5, p.y, p.x))
		_loft("rubber", l, r)
		_flush(self)
		# 履带齿
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var cleat := BoxMesh.new()
		cleat.size = Vector3(BELT_W + 0.06, 0.07, 0.11)
		mm.mesh = cleat
		mm.instance_count = CLEATS
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats["dark"]
		mi.position.x = x
		add_child(mi)
		_cleats.append(mm)
		# 负重轮：贴在履带外侧，露在裙板下沿
		for i in 5:
			var w := Node3D.new()
			w.position = Vector3(x + signf(x) * (BELT_W * 0.5 + 0.02), 0.34, -1.36 + i * 0.68)
			add_child(w)
			var flat := Basis(Vector3.BACK, PI * 0.5)
			_cyl("steel", 0.27, 0.27, 0.07, Vector3.ZERO, flat, 10)
			_cyl("dark", 0.17, 0.17, 0.09, Vector3.ZERO, flat, 6)
			for k in 4:
				var a := TAU * k / 4.0
				_box("hazard", Vector3(0.10, 0.07, 0.07), Vector3(0, cos(a), sin(a)) * 0.21, Basis(Vector3.RIGHT, a), 0.0)
			_flush(w)
			_wheels.append(w)
	_place_cleats()


func _place_cleats() -> void:
	var straight := BELT_HALF * 2.0
	var arc := PI * BELT_R
	var total := (straight + arc) * 2.0
	for side in 2:
		for i in CLEATS:
			var d := fposmod(total * i / CLEATS + _roll[side], total)
			var y := 0.42
			var z := 0.0
			var ang := 0.0
			var rr := BELT_R + 0.025
			if d < straight: # 上段向前
				z = -BELT_HALF + d
				y += rr
			elif d < straight + arc:
				ang = (d - straight) / BELT_R
				z = BELT_HALF + sin(ang) * rr
				y += cos(ang) * rr
			elif d < straight * 2.0 + arc:
				ang = PI
				z = BELT_HALF - (d - straight - arc)
				y -= rr
			else:
				ang = PI + (d - straight * 2.0 - arc) / BELT_R
				z = -BELT_HALF + sin(ang) * rr
				y += cos(ang) * rr
			_cleats[side].set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, y, z)))


func _process(_delta: float) -> void:
	var pos := global_position
	var yaw := global_rotation.y
	if _last_pos == Vector3.INF:
		_last_pos = pos
		_last_yaw = yaw
		return
	var fwd := (pos - _last_pos).dot(global_basis.z.normalized())
	var turn := wrapf(yaw - _last_yaw, -PI, PI) * BELT_X
	_last_pos = pos
	_last_yaw = yaw
	if absf(fwd) + absf(turn) < 0.0005 or absf(fwd) > 1.5:
		return
	# 左右履带差速：原地转向时一正一反
	_roll[0] += (fwd + turn) * 1.0
	_roll[1] += (fwd - turn) * 1.0
	_place_cleats()
	for i in _wheels.size():
		_wheels[i].rotation.x = _roll[0 if i < 5 else 1] / 0.34


# ---------------- 炮塔 ----------------

func _build_turret() -> void:
	turret = Node3D.new()
	turret.name = "TurretPivot"
	turret.position = Vector3(0, 1.74, -0.10)
	add_child(turret)
	# 座圈 + 八角斜面炮塔
	_cyl("dark", 0.80, 0.84, 0.14, Vector3(0, -0.12, 0), Basis.IDENTITY, 16)
	_loft("navy", _octa(0.92, 1.12, 0.40, -0.05), _octa(0.98, 1.18, 0.40, 0.14))
	_loft("navy", _octa(0.98, 1.18, 0.40, 0.14), _octa(0.66, 0.82, 0.28, 0.58))
	# 尾舱
	_box("plate", Vector3(1.24, 0.36, 0.46), Vector3(0, 0.24, -1.16), Basis.IDENTITY, 0.07)
	# 顶面白板 + 指挥塔舱盖
	_loft("white", _octa(0.58, 0.72, 0.24, 0.58), _octa(0.56, 0.70, 0.23, 0.62))
	_cyl("navy_dark", 0.27, 0.30, 0.16, Vector3(0.30, 0.68, -0.30), Basis.IDENTITY, 10)
	_cyl("plate", 0.22, 0.24, 0.06, Vector3(0.30, 0.78, -0.30), Basis.IDENTITY, 10)
	# 两侧烟幕弹发射筒
	for s in [-1.0, 1.0]:
		for i in 3:
			var b := Basis(Vector3.UP, s * (0.55 + i * 0.18)) * Basis(Vector3.RIGHT, PI * 0.5 - 0.5)
			_cyl("steel", 0.075, 0.075, 0.30, Vector3(s * (0.80 + i * 0.045), 0.42, 0.62 - i * 0.17), b, 8)
	# 警灯座（灯在炮塔后部横排，俯视最显眼）
	_box("dark", Vector3(1.16, 0.08, 0.26), Vector3(0, 0.65, -0.72), Basis.IDENTITY, 0.02)
	_box("red", Vector3(0.50, 0.17, 0.22), Vector3(-0.29, 0.76, -0.72), Basis.IDENTITY, 0.05)
	_box("blue", Vector3(0.50, 0.17, 0.22), Vector3(0.29, 0.76, -0.72), Basis.IDENTITY, 0.05)
	# 探照灯
	_cyl("dark", 0.15, 0.12, 0.20, Vector3(-0.62, 0.66, 0.42), Basis(Vector3.RIGHT, PI * 0.5), 10)
	_cyl("lamp", 0.12, 0.12, 0.04, Vector3(-0.62, 0.66, 0.53), Basis(Vector3.RIGHT, PI * 0.5), 10)
	# 天线
	_cyl("dark", 0.012, 0.022, 1.10, Vector3(-0.52, 1.0, -1.20), Basis(Vector3.RIGHT, -0.12), 5)
	# 炮盾
	_box("plate", Vector3(0.62, 0.46, 0.34), Vector3(0, 0.24, 1.06), Basis.IDENTITY, 0.10)
	turret_mesh = _tools_mesh("navy")
	_flush(turret)
	_decal("警", turret, Vector3(-0.16, 0.635, 0.18), Vector3(-PI * 0.5, 0, 0), 110, NAVY_DARK)
	# 主炮：根部套筒、炮管、两级制退器（原点沿用旧位置，后坐动画不变）
	barrel = MeshInstance3D.new()
	barrel.name = "CannonBarrel"
	barrel.position = Vector3(0, 0.24, 1.65)
	turret.add_child(barrel)
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	_cyl("navy", 0.21, 0.24, 0.50, Vector3(0, 0, -0.28), along, 10)
	_cyl("plate", 0.135, 0.155, 0.90, Vector3(0, 0, 0.36), along, 10)
	_cyl("white", 0.165, 0.165, 0.10, Vector3(0, 0, 0.42), along, 10)
	_box("navy_dark", Vector3(0.44, 0.32, 0.34), Vector3(0, 0, 0.92), Basis.IDENTITY, 0.07)
	_box("dark", Vector3(0.46, 0.16, 0.09), Vector3(0, 0, 0.86), Basis.IDENTITY, 0.0)
	_box("dark", Vector3(0.46, 0.16, 0.09), Vector3(0, 0, 0.99), Basis.IDENTITY, 0.0)
	_cyl("dark", 0.10, 0.10, 0.03, Vector3(0, 0, 1.10), along, 10)
	_flush(barrel)


# ---------------- 网格工具 ----------------

func _mat(id: String, col: Color, metal: float, rough: float, armor := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	ProcTextures.apply_outline(m)
	_mats[id] = m
	if armor:
		armor_mats.append(m)
	return m


func _glow(m: StandardMaterial3D, col: Color, energy: float) -> void:
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy


func _decal(text: String, parent: Node3D, pos: Vector3, rot: Vector3, px: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = FX.get_ui_font()
	l.font_size = px
	l.pixel_size = 0.0062
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation = rot
	parent.add_child(l)


func _tool(id: String) -> SurfaceTool:
	if not _tools.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[id] = st
	return _tools[id]


func _tools_mesh(id: String) -> Mesh:
	return _tool(id).commit()


func _flush(parent: Node3D) -> void:
	for id in _tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (_tools[id] as SurfaceTool).commit()
		mi.material_override = _mats[id]
		parent.add_child(mi)
	_tools.clear()


func _rect(w: float, l: float, y: float, z: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-w / 2, y, z - l / 2), Vector3(w / 2, y, z - l / 2), Vector3(w / 2, y, z + l / 2), Vector3(-w / 2, y, z + l / 2)])


func _quad(w: float, z0: float, z1: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-w / 2, y, z0), Vector3(w / 2, y, z0), Vector3(w / 2, y, z1), Vector3(-w / 2, y, z1)])


func _octa(hx: float, hz: float, cut: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-hx + cut, y, -hz), Vector3(hx - cut, y, -hz), Vector3(hx, y, -hz + cut), Vector3(hx, y, hz - cut),
		Vector3(hx - cut, y, hz), Vector3(-hx + cut, y, hz), Vector3(-hx, y, hz - cut), Vector3(-hx, y, -hz + cut)])


## 两个点数相同的凸多边形连成一个凸体；法线按重心自动朝外
func _loft(id: String, a: PackedVector3Array, b: PackedVector3Array) -> void:
	var c := Vector3.ZERO
	for p in a:
		c += p
	for p in b:
		c += p
	c /= float(a.size() + b.size())
	_face(id, a, c)
	_face(id, b, c)
	for i in a.size():
		var j := (i + 1) % a.size()
		_face(id, PackedVector3Array([a[i], a[j], b[j], b[i]]), c)


func _face(id: String, pts: PackedVector3Array, center: Vector3) -> void:
	var st := _tool(id)
	var mid := Vector3.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	var n := Vector3.ZERO
	for i in pts.size():
		n += (pts[i] - mid).cross(pts[(i + 1) % pts.size()] - mid)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var flip := n.dot(mid - center) < 0.0
	if flip:
		n = -n
	for i in range(1, pts.size() - 1):
		# Godot 正面是顺时针
		var tri := [pts[0], pts[i], pts[i + 1]] if flip else [pts[0], pts[i + 1], pts[i]]
		for v in tri:
			st.set_normal(n)
			st.add_vertex(v)


## 倒角方块（c=0 就是普通方块）
func _box(id: String, size: Vector3, pos: Vector3, basis_in: Basis, c: float) -> void:
	var h := size * 0.5
	var layers: Array[PackedVector3Array] = []
	var rows := [[-h.y, c], [-h.y + c, 0.0], [h.y - c, 0.0], [h.y, c]] if c > 0.0 else [[-h.y, 0.0], [h.y, 0.0]]
	for r in rows:
		var x: float = h.x - r[1]
		var z: float = h.z - r[1]
		var ring := PackedVector3Array()
		var pts := [Vector3(-x + c, r[0], -z), Vector3(x - c, r[0], -z), Vector3(x, r[0], -z + c), Vector3(x, r[0], z - c), Vector3(x - c, r[0], z), Vector3(-x + c, r[0], z), Vector3(-x, r[0], z - c), Vector3(-x, r[0], -z + c)] if c > 0.0 else [Vector3(-x, r[0], -z), Vector3(x, r[0], -z), Vector3(x, r[0], z), Vector3(-x, r[0], z)]
		for p in pts:
			ring.append(pos + basis_in * p)
		layers.append(ring)
	_face(id, layers[0], pos)
	_face(id, layers[-1], pos)
	for k in layers.size() - 1:
		for i in layers[k].size():
			var j := (i + 1) % layers[k].size()
			_face(id, PackedVector3Array([layers[k][i], layers[k][j], layers[k + 1][j], layers[k + 1][i]]), pos)


func _cyl(id: String, top: float, bottom: float, height: float, pos: Vector3, basis_in: Basis, seg: int) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for i in seg:
		var ang := TAU * i / seg
		a.append(pos + basis_in * Vector3(cos(ang) * bottom, -height * 0.5, sin(ang) * bottom))
		b.append(pos + basis_in * Vector3(cos(ang) * top, height * 0.5, sin(ang) * top))
	_loft(id, a, b)

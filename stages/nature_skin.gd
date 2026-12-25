class_name NatureSkin
extends RefCounted
## 每个画中世界自己的植物：树、灌木、石头、地上的小东西。
## 改颜色和配对只动 WORLDS；形状在下面的 _t_xxx（树）和 _g_xxx（地面）里。
## cols: [树干暗, 树干亮, 叶暗, 叶亮, 点缀]；trees 每种一个形状；ground: [形状, 每平米密度, 成片程度]；h: 树整体放大

const WORLDS := {
	"real": {"trees": ["broad", "broad", "fir"], "cols": ["#4d3426", "#7d5a40", "#2f6338", "#86b84f", "#f0b7c4"], "bush": "leafy", "rock": ["#6d6a69", "#b5b0a8"], "ground": [["grass", 0.55], ["flower", 0.12], ["fern", 0.05]]},
	"pop": {"trees": ["lolly", "stack", "palm"], "cols": ["#ffffff", "#ffffff", "#ff2f8e", "#ffd400", "#18b6e6"], "bush": "balls", "rock": ["#e9559a", "#ffd9ea"], "ground": [["pebble", 0.03]]},
	"ink": {"trees": ["pads", "bamboo", "bare"], "cols": ["#1c1b1d", "#4a484a", "#2a2b2c", "#8d8d8a", "#c4281e"], "bush": "leafy", "rock": ["#3a3a3c", "#bdb9ae"], "ground": [["grass", 0.20], ["reed", 0.05]]},
	"grid": {"trees": ["cubes", "cubes", "cubes"], "cols": ["#141414", "#141414", "#1f49b6", "#e2231a", "#f7c900"], "bush": "cubes", "rock": ["#141414", "#f4f1e8"], "ground": []},
	"star": {"trees": ["cypress", "cypress", "swirl"], "cols": ["#2c2030", "#5a4038", "#2c6a58", "#a8c858", "#ffd84a"], "bush": "leafy", "rock": ["#27407a", "#8fb0d8"], "ground": [["wheat", 0.35], ["sunflower", 0.05]]},
	"monet": {"trees": ["willow", "poplar", "blossom"], "cols": ["#5a4a5c", "#8c7480", "#47795c", "#b4cf8a", "#f2b6c8"], "bush": "bloom", "rock": ["#7a7f9c", "#cfc6cf"], "ground": [["grass", 0.40], ["flower", 0.30], ["reed", 0.08]]},
	"ukiyo": {"trees": ["pads", "blossom", "maple"], "cols": ["#3c2c28", "#6d5142", "#2f5a4a", "#7f9f5c", "#f3b9bd"], "bush": "leafy", "rock": ["#4c5a66", "#b9b7a6"], "ground": [["grass", 0.30], ["fern", 0.10], ["reed", 0.04]]},
	"onebit": {"trees": ["bare", "fir", "bare"], "cols": ["#8a8a8a", "#e8e8e8", "#3c3c3c", "#d8d8d8", "#ffffff"], "bush": "leafy", "rock": ["#3a3a3a", "#e0e0e0"], "ground": [["grass", 0.16], ["reed", 0.05]]},
	"chalk": {"trees": ["binary", "solids", "solids"], "cols": ["#cfe0d4", "#f2f8f2", "#7fc79a", "#c9efc0", "#ffe98a"], "bush": "balls", "rock": ["#6f9484", "#d6e8dc"], "ground": []},
	"crayon": {"trees": ["cloud", "tiers", "cloud"], "cols": ["#8a5230", "#b87440", "#2f9a44", "#8fe06a", "#ff4d4a"], "bush": "cloud", "rock": ["#8f96b0", "#d8dcf0"], "ground": [["grass", 0.12], ["daisy", 0.12]]},
	"riso": {"trees": ["plates", "tiers", "plates"], "cols": ["#23416a", "#33557f", "#33557f", "#ee746e", "#f7cf5a"], "bush": "cloud", "rock": ["#33557f", "#f6f0e2"], "ground": [["sprig", 0.10]]},
	"infra": {"trees": ["broad", "poplar", "palm"], "cols": ["#4a4246", "#8a7f80", "#2f6b34", "#a8d880", "#7fc060"], "bush": "leafy", "rock": ["#4f6670", "#b8c6c6"], "ground": [["grass", 0.60], ["fern", 0.14], ["reed", 0.05]]},
	"topo": {"trees": ["discs", "discs", "cone"], "cols": ["#7a5a44", "#a5805e", "#4f8a63", "#a9c98a", "#c8553a"], "bush": "discs", "rock": ["#8c6a52", "#d8bf9c"], "ground": [["pin", 0.012]]},
	"neon": {"trees": ["neonpalm", "neontree", "neonpalm"], "cols": ["#1d1638", "#3a2c66", "#ff3f98", "#ff7ac2", "#30e0ff"], "bush": "neon", "rock": ["#1b1434", "#3c2f68"], "ground": [["prism", 0.03]], "unshaded": true},
	"micro": {"trees": ["coral", "virus", "coral"], "cols": ["#7c7c7c", "#c8c8c8", "#b8584c", "#f0a890", "#e8c070"], "bush": "spores", "rock": ["#6a6a6a", "#d0d0d0"], "ground": [["rods", 0.16], ["polyp", 0.05]]},
	"light": {"trees": ["egg", "hoops", "egg"], "cols": ["#b8a0d0", "#e0c8e0", "#d0b0d8", "#ffe4d8", "#ffb090"], "bush": "egg", "rock": ["#c8b8e0", "#f0e4f0"], "ground": [["orb", 0.018]]},
	"op": {"trees": ["cloud", "cone", "cloud"], "cols": ["#404040", "#d8d8d8", "#e2491f", "#ff8a4a", "#e8e8e8"], "bush": "egg", "rock": ["#909090", "#d8d8d8"], "ground": []},
	"model": {"trees": ["wire", "plates", "wire"], "cols": ["#8a8580", "#a8a29a", "#eceae4", "#ffffff", "#d0a56c"], "bush": "foam", "rock": ["#c8c4ba", "#f0eee8"], "ground": [["pinhead", 0.02]]},
	"comic": {"trees": ["spiky", "palm", "spiky"], "cols": ["#3a2050", "#6a3a78", "#1f8a86", "#7ff0b0", "#ff5a8a"], "bush": "spiky", "rock": ["#5a3a8c", "#d8a8e8"], "ground": [["grass", 0.14], ["sprig", 0.08]]},
}

static var _cache: Dictionary = {}


static func active() -> bool:
	return StageRun.active and WORLDS.has(StageRun.skin())


static func _cols(id: String) -> Array[Color]:
	var o: Array[Color] = []
	for h: String in WORLDS[id]["cols"]:
		o.append(Color(h))
	return o


## 打断时飞出来的叶子颜色
static func leaf_col(id: String, r: float) -> Color:
	if not WORLDS.has(id):
		return Color("#4f8a45")
	var c: Array[Color] = _cols(id)
	return c[4] if r > 0.86 else c[2].lerp(c[3], 0.3 + r * 0.6)


static func build_tree(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var id: String = StageRun.skin()
	var forms: Array = WORLDS[id]["trees"]
	var pick: int = absi(int(size.y * 9973.0)) % (forms.size() * 2)
	var mi := MeshInstance3D.new()
	mi.mesh = tree_mesh(id, pick)
	var mat: StandardMaterial3D = MeshKit.material(bool(WORLDS[id].get("unshaded", false)))
	if id == "real" and String(forms[pick % forms.size()]) != "fir": # 针叶太细，描边会糊成黑的
		ProcTextures.apply_outline(mat, true)
	mi.material_override = mat
	mi.position.y = -size.y * 0.5
	mi.scale = Vector3.ONE * (size.y / 3.2)
	root.add_child(mi)
	(result["flash_materials"] as Array[StandardMaterial3D]).append(mat)
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


## pick：前一半和后一半是同样的形状、不同的随机
static func tree_mesh(id: String, pick: int) -> ArrayMesh:
	var key: String = "%s_t%d" % [id, pick]
	if not _cache.has(key):
		var forms: Array = WORLDS[id]["trees"]
		var k := MeshKit.new(hash(key))
		_tree(k, forms[pick % forms.size()], _cols(id), id, pick)
		_cache[key] = k.commit()
	return _cache[key]


# ───────── 树（底部在 y=0，高约 3.2~4）─────────

static func _tree(k: MeshKit, form: String, c: Array[Color], id: String, pick: int) -> void:
	match form:
		"broad": _t_broad(k, c, c[2], c[3], 0.0)
		"blossom": _t_broad(k, c, c[4].darkened(0.16), c[4].lightened(0.35), 1.0)
		"maple": _t_broad(k, c, Color("#9c3a26"), Color("#f0913c"), 0.5)
		"fir": _t_fir(k, c)
		"poplar": _t_poplar(k, c)
		"willow": _t_willow(k, c)
		"cypress": _t_cypress(k, c)
		"swirl": _t_swirl(k, c)
		"pads": _t_pads(k, c)
		"bamboo": _t_bamboo(k, c)
		"bare": _t_bare(k, c, id == "ink")
		"lolly": _t_lolly(k, c, pick)
		"stack": _t_stack(k, c, pick, id == "op")
		"palm": _t_palm(k, c, id == "pop")
		"cubes": _t_cubes(k, c, pick)
		"binary": _t_binary(k, c)
		"solids": _t_solids(k, c, pick)
		"cloud": _t_cloud(k, c, pick)
		"tiers": _t_tiers(k, c)
		"plates": _t_plates(k, c, pick, id == "model")
		"discs": _t_discs(k, c)
		"cone": _t_cone(k, c)
		"neonpalm": _t_neonpalm(k, c)
		"neontree": _t_neontree(k, c)
		"coral": _t_coral(k, c)
		"virus": _t_virus(k, c)
		"egg": _t_egg(k, c)
		"hoops": _t_hoops(k, c)
		"wire": _t_wire(k, c)
		"spiky": _t_spiky(k, c)


static func _r(k: MeshKit, a: float, b: float) -> float:
	return k.rng.randf_range(a, b)


## 带弯的树干，返回顶点
static func _trunk(k: MeshKit, c: Array[Color], h: float, r0: float, r1: float, lean: float) -> Vector3:
	var d := Vector3(_r(k, -1, 1), 0, _r(k, -1, 1)).normalized() * lean
	var pts: Array = []
	var rs: Array = []
	for i: int in range(6):
		var t: float = i / 5.0
		pts.append(Vector3(0, h * t, 0) + d * sin(t * PI * 0.8) + Vector3(_r(k, -0.03, 0.03), 0, _r(k, -0.03, 0.03)))
		rs.append(lerpf(r0, r1, pow(t, 0.6)) * (1.55 if i == 0 else 1.0))
	k.tube(pts, rs, c[0], c[1], 8)
	# 树根
	for i: int in range(4):
		var a: float = TAU * i / 4.0 + _r(k, 0, 1)
		var o := Vector3(cos(a), 0, sin(a))
		k.tube([Vector3(0, 0.26, 0) + o * r0 * 0.6, Vector3(0, 0.09, 0) + o * r0 * 1.9, o * r0 * 3.1 - Vector3(0, 0.05, 0)], [r0 * 0.5, r0 * 0.38, 0.02], c[0], c[0], 5)
	return pts[5]


static func _t_broad(k: MeshKit, c: Array[Color], lo: Color, hi: Color, petals: float) -> void:
	var top: Vector3 = _trunk(k, c, 1.75, 0.17, 0.10, 0.10)
	var tips: Array = [[top + Vector3(0, 1.05, 0), 0.62]]
	var n: int = 5
	for i: int in range(n):
		var a: float = TAU * i / n + _r(k, -0.25, 0.25)
		var o := Vector3(cos(a), 0, sin(a))
		var e: Vector3 = top + o * _r(k, 0.62, 0.86) + Vector3.UP * _r(k, 0.12, 0.55)
		k.tube([top - Vector3(0, 0.35, 0), top.lerp(e, 0.5) + Vector3(0, 0.08, 0), e], [0.09, 0.065, 0.03], c[1], c[1], 5)
		tips.append([e + Vector3(0, 0.12, 0), _r(k, 0.46, 0.60)])
	tips.append([top + Vector3(0, 0.55, 0), 0.72])
	for t: Array in tips:
		var r := Vector3(float(t[1]), float(t[1]) * 0.80, float(t[1]))
		var up: float = clampf(((t[0] as Vector3).y - 1.7) / 1.3, 0.0, 1.0)
		var l: Color = lo.lerp(hi, up * 0.35)
		var h: Color = lo.lerp(hi, 0.55 + up * 0.45)
		k.blob(t[0], r, l.darkened(0.12), h.darkened(0.05), 0.16, 2.2, 12)
		k.leaves(t[0], r * 0.98, 96, 0.27, 0.085, l.darkened(0.16), h.lightened(0.14), 0.1)
	if petals > 0.9: # 落了一地花瓣
		for i: int in range(26):
			var a: float = _r(k, 0, TAU)
			var d: float = sqrt(k.rng.randf()) * 1.4
			k.leaf(Vector3(cos(a) * d, 0.02, sin(a) * d), Vector3(cos(a * 3), 0, sin(a * 3)), Vector3(-sin(a * 3), 0, cos(a * 3)), Vector3.UP, 0.11, 0.035, hi, hi)


static func _t_fir(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.0, 0), Vector3(0.03, 3.4, 0)], [0.17, 0.12, 0.02], c[0], c[1], 7)
	var n: int = 8
	for j: int in range(n):
		var t: float = float(j) / (n - 1)
		var y: float = lerpf(0.75, 3.15, t)
		var r: float = lerpf(1.18, 0.22, pow(t, 0.85))
		var m: int = 15 - j
		for i: int in range(m):
			var a: float = TAU * i / m + j * 0.7 + _r(k, -0.1, 0.1)
			var o := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-o.z, 0, o.x)
			var len: float = r * _r(k, 0.86, 1.10)
			var col: Color = c[2].lerp(c[3], t * 0.55 + _r(k, 0.0, 0.18))
			k.leaf(Vector3(0, y + 0.16, 0), (o - Vector3.UP * 0.42).normalized(), s, (o * 0.55 + Vector3.UP).normalized(), len * 1.1, 0.19 * (1.15 - t * 0.6), col.darkened(0.25), col.lightened(0.10), 0.25)
			# 侧枝上的短针
			for q: int in range(2):
				var p: Vector3 = Vector3(0, y + 0.16, 0) + (o - Vector3.UP * 0.42).normalized() * len * (0.45 + 0.28 * q)
				for sg: float in [-1.0, 1.0]:
					k.leaf(p + Vector3.UP * 0.02, (o * 0.7 + s * sg * 0.8 - Vector3.UP * 0.35).normalized(), Vector3.UP.cross(o + s * sg).normalized(), (o * 0.4 + Vector3.UP).normalized(), len * 0.30, 0.05, col, col.lightened(0.16))


static func _t_poplar(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0.02, 1.2, 0), Vector3(0, 3.6, 0)], [0.15, 0.10, 0.03], c[0], c[1], 7)
	for j: int in range(7):
		var t: float = j / 6.0
		var r: float = 0.50 * sin(lerpf(0.55, 2.85, t)) + 0.10
		var a: float = j * 2.4
		var p := Vector3(cos(a) * 0.10, lerpf(0.95, 3.75, t), sin(a) * 0.10)
		var l: Color = c[2].lerp(c[3], t * 0.35)
		var h: Color = c[2].lerp(c[3], 0.5 + t * 0.5)
		k.blob(p, Vector3(r, 0.42, r), l.darkened(0.1), h, 0.18, 2.4, 10)
		k.leaves(p, Vector3(r, 0.44, r), 54, 0.21, 0.06, l, h.lightened(0.08), -0.35)


static func _t_willow(k: MeshKit, c: Array[Color]) -> void:
	var top: Vector3 = _trunk(k, c, 1.9, 0.20, 0.12, 0.28)
	for b: Array in [[Vector3(0, 0.75, 0), 0.80], [Vector3(0.55, 0.45, 0.2), 0.58], [Vector3(-0.55, 0.50, -0.1), 0.60], [Vector3(0.0, 0.40, 0.5), 0.55], [Vector3(0.05, 0.42, -0.5), 0.55]]:
		k.blob(top + b[0], Vector3(b[1], b[1] * 0.62, b[1]), c[2], c[2].lerp(c[3], 0.8), 0.16, 2.0, 12)
		k.leaves(top + b[0], Vector3(b[1], b[1] * 0.62, b[1]), 46, 0.24, 0.05, c[2], c[3], 0.6)
	# 垂下来的枝条
	for i: int in range(46):
		var a: float = i * 2.39996
		var d: float = _r(k, 0.75, 1.22)
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		var p: Vector3 = top + o * d + Vector3.UP * _r(k, 0.30, 0.62)
		var len: float = _r(k, 1.0, 1.75)
		var col: Color = c[2].lerp(c[3], _r(k, 0.25, 0.95))
		for q: int in range(4):
			var e: Vector3 = p + Vector3(o.x * 0.05 * (2 - q), -len / 4.0, o.z * 0.05 * (2 - q))
			k.leaf(p + Vector3.UP * 0.05, (e - p).normalized(), s, (o + Vector3.UP * 0.6).normalized(), len / 4.0 * 1.35, 0.065, col.darkened(0.05 * q), col.lightened(0.04))
			p = e


## 星空里那种往上烧的柏树
static func _t_cypress(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 0.6, 0)], [0.18, 0.14], c[0], c[1], 7)
	for f: Array in [[Vector3(0, 0.30, 0), 3.9, 0.66, 0.0], [Vector3(0.36, 0.25, 0.12), 2.5, 0.42, 1.3], [Vector3(-0.34, 0.28, -0.08), 2.9, 0.44, 2.6], [Vector3(0.05, 0.25, 0.36), 1.9, 0.40, 4.0]]:
		var prof: Array = []
		var cols: Array = []
		var h: float = f[1]
		for j: int in range(15):
			var t: float = j / 14.0
			prof.append([maxf(0.012, float(f[2]) * pow(sin(PI * pow(t, 0.62)), 0.85) * (1.0 - t * 0.25)), h * t])
			cols.append(c[2].lerp(c[3], pow(t, 1.4) * 0.75))
		k.lathe(f[0], prof, cols, 22, 0.42, 5, 0.17)
	for i: int in range(70): # 火苗一样的笔触
		var a: float = i * 2.4
		var y: float = _r(k, 0.5, 3.0)
		var o := Vector3(cos(a), 0, sin(a))
		var r: float = 0.62 * (1.0 - y / 4.4)
		k.leaf(Vector3(0, y, 0) + o * r, (Vector3.UP + o * 0.18 + Vector3(-o.z, 0, o.x) * 0.45).normalized(), Vector3(-o.z, 0, o.x), (o + Vector3.UP * 0.4).normalized(), _r(k, 0.4, 0.7), 0.05, c[2], c[3].lerp(c[4], 0.25 if i % 5 == 0 else 0.0))


static func _t_swirl(k: MeshKit, c: Array[Color]) -> void:
	var top: Vector3 = _trunk(k, c, 1.6, 0.17, 0.10, 0.25)
	for b: Array in [[Vector3(0, 0.75, 0), 0.85], [Vector3(0.7, 0.35, 0.1), 0.55], [Vector3(-0.68, 0.42, 0.0), 0.58]]:
		var r: float = b[1]
		k.blob(top + b[0], Vector3(r, r * 0.85, r), c[2], c[2].lerp(c[3], 0.7), 0.08, 1.5, 14)
		for ring: int in range(3): # 一圈圈笔触绕着走
			var rr: float = r * (0.92 - ring * 0.28)
			var y: float = sqrt(maxf(0.0, 1.0 - pow(rr / r, 2))) * r * 0.85
			var m: int = int(rr * 22.0) + 4
			for i: int in range(m):
				var a: float = TAU * i / m + ring
				var o := Vector3(cos(a), 0, sin(a))
				k.leaf(top + b[0] + o * rr + Vector3.UP * (y + 0.02), Vector3(-o.z, 0.0, o.x), o, (o * 0.5 + Vector3.UP).normalized(), 0.34, 0.055, c[3].lerp(c[4], 0.15 + 0.3 * (ring % 2)), c[3])


## 松树：弯树干顶着一层层平的云片
static func _t_pads(k: MeshKit, c: Array[Color]) -> void:
	var s: float = 1.0 if k.rng.randf() < 0.5 else -1.0
	var pts: Array = [Vector3.ZERO, Vector3(0.22 * s, 0.6, 0.05), Vector3(0.34 * s, 1.15, 0.0), Vector3(0.05 * s, 1.75, -0.08), Vector3(-0.22 * s, 2.3, 0.0), Vector3(-0.05 * s, 2.85, 0.05)]
	k.tube(pts, [0.24, 0.17, 0.15, 0.12, 0.09, 0.05], c[0], c[1], 8)
	var pads: Array = [[Vector3(-0.05 * s, 3.05, 0.05), 0.72], [Vector3(-0.85 * s, 2.45, 0.15), 0.62], [Vector3(0.62 * s, 2.20, -0.18), 0.66], [Vector3(1.05 * s, 1.55, 0.12), 0.58], [Vector3(-0.55 * s, 1.80, -0.42), 0.46], [Vector3(0.1 * s, 2.35, 0.55), 0.48]]
	for i: int in range(pads.size()):
		var p: Vector3 = pads[i][0]
		var r: float = pads[i][1]
		var from: Vector3 = pts[clampi(5 - i, 2, 5)]
		k.tube([from, from.lerp(p, 0.55) + Vector3(0, -0.06, 0), p], [0.07, 0.05, 0.03], c[0], c[1], 5)
		k.blob(p, Vector3(r, r * 0.26, r * 0.82), c[2].darkened(0.2), c[2].lerp(c[3], 0.6), 0.16, 2.2, 14)
		for q: int in range(60): # 松针朝上扎
			var a: float = q * 2.39996
			var d: float = sqrt((q + 0.5) / 60.0)
			var o := Vector3(cos(a) * d, 0, sin(a) * d * 0.82)
			var up: Vector3 = (Vector3.UP + o * 0.9).normalized()
			k.leaf(p + o * r * 0.94 + Vector3.UP * r * 0.22 * sqrt(1.0 - d * d * 0.95), up, Vector3(-sin(a * 5), 0, cos(a * 5)), (Vector3.UP + o * 0.4).normalized(), 0.20, 0.030, c[2], c[3])


static func _t_bamboo(k: MeshKit, c: Array[Color]) -> void:
	for i: int in range(8):
		var a: float = i * 2.4
		var d: float = 0.16 + 0.42 * k.rng.randf()
		var b := Vector3(cos(a) * d, 0, sin(a) * d)
		var lean: Vector3 = b * _r(k, 0.3, 0.8)
		var h: float = _r(k, 2.5, 4.0)
		var seg: int = 6
		var prev: Vector3 = b
		for j: int in range(seg):
			var t: float = float(j + 1) / seg
			var p: Vector3 = b + lean * t * t + Vector3.UP * h * t
			k.tube([prev, p], [0.055, 0.048], c[1], c[1].lightened(0.12), 6)
			k.tube([p - Vector3.UP * 0.025, p + Vector3.UP * 0.025], [0.066, 0.066], c[0], c[0], 6)
			if j >= 2:
				for q: int in range(6):
					var la: float = _r(k, 0, TAU)
					var o := Vector3(cos(la), _r(k, -0.55, 0.1), sin(la)).normalized()
					k.leaf(p, o, o.cross(Vector3.UP).normalized(), (Vector3.UP + o * 0.3).normalized(), _r(k, 0.36, 0.6), 0.045, c[2], c[2].lerp(c[3], _r(k, 0.2, 0.9)), 0.3)
			prev = p


static func _branch(k: MeshKit, c: Array[Color], p: Vector3, d: Vector3, len: float, r: float, depth: int, ends: Array) -> void:
	var m: Vector3 = p + d * len * 0.5 + Vector3(_r(k, -0.08, 0.08), 0, _r(k, -0.08, 0.08)) * len
	var e: Vector3 = p + d * len
	k.tube([p, m, e], [r, r * 0.8, r * 0.6], c[0].lerp(c[1], 1.0 - depth / 5.0), c[0].lerp(c[1], 1.0 - (depth - 1) / 5.0), 6 if depth > 2 else 4)
	if depth <= 1:
		ends.append(e)
		return
	var n: int = 3 if depth >= 4 else 2
	var ax: Vector3 = d.cross(Vector3(0.3, 0.2, 1.0)).normalized().rotated(d, _r(k, 0, TAU))
	for i: int in range(n):
		var nd: Vector3 = d.rotated(ax.rotated(d, TAU * i / n), _r(k, 0.38, 0.72))
		nd = (nd + Vector3.UP * 0.12).normalized()
		_branch(k, c, e, nd, len * _r(k, 0.62, 0.80), r * 0.60, depth - 1, ends)


static func _t_bare(k: MeshKit, c: Array[Color], plum: bool) -> void:
	var ends: Array = []
	_branch(k, c, Vector3.ZERO, Vector3(_r(k, -0.15, 0.15), 1, _r(k, -0.12, 0.12)).normalized(), 1.15, 0.19, 5, ends)
	for i: int in range(ends.size()):
		if plum: # 红梅
			for q: int in range(2):
				k.blob((ends[i] as Vector3) + Vector3(_r(k, -0.1, 0.1), _r(k, -0.1, 0.1), _r(k, -0.1, 0.1)), Vector3.ONE * _r(k, 0.05, 0.085), c[4].darkened(0.1), c[4].lightened(0.15), 0.0, 1.0, 6)
		elif i % 3 == 0:
			k.leaf(ends[i], Vector3(_r(k, -1, 1), -0.4, _r(k, -1, 1)).normalized(), Vector3.RIGHT, Vector3.UP, 0.16, 0.05, c[3], c[4])
	if not plum: # 枝头停一只乌鸦
		var e: Vector3 = ends[k.rng.randi() % ends.size()]
		k.blob(e + Vector3(0, 0.07, 0), Vector3(0.10, 0.09, 0.17), Color("#101010"), Color("#303030"), 0.0, 1.0, 8)
		k.blob(e + Vector3(0, 0.15, 0.13), Vector3.ONE * 0.075, Color("#101010"), Color("#303030"), 0.0, 1.0, 6)
		k.leaf(e + Vector3(0, 0.15, 0.18), Vector3(0, -0.1, 1).normalized(), Vector3.RIGHT, Vector3.UP, 0.12, 0.02, c[4], c[4])


## 波普：大棒棒糖
static func _t_lolly(k: MeshKit, c: Array[Color], pick: int) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 2.0, 0)], [0.10, 0.10], c[0], c[1], 10)
	var b := Basis(Vector3.RIGHT, -0.45) * Basis(Vector3.UP, 0.25 * (1 if pick % 2 == 0 else -1))
	var cc: Array = [c[2], Color.WHITE, c[3], c[4], Color.WHITE] if pick < 3 else [c[4], Color.WHITE, c[2], Color.WHITE, c[3]]
	for i: int in range(5):
		var r: float = 1.12 - i * 0.22
		k.plate(MeshKit.circle(r, 32), 0.30 + i * 0.05, Vector3(0, 2.65, 0), b, cc[i], (cc[i] as Color).darkened(0.25))


## 摞起来的球
static func _t_stack(k: MeshKit, c: Array[Color], pick: int, accent: bool) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 0.7, 0)], [0.10, 0.09], c[0], c[0], 10)
	var y: float = 0.55
	var cc: Array = [c[2], c[3], c[4]]
	var n: int = 4 if pick % 2 == 0 else 3
	for i: int in range(n):
		var r: float = lerpf(0.82, 0.30, float(i) / (n - 1))
		y += r * 0.86
		var col: Color = cc[(i + pick) % 3]
		if accent:
			col = c[4] if (i == n - 1 or pick % 4 == 0 and i == 1) else c[2]
		k.blob(Vector3(0, y, 0), Vector3(r, r * 0.92, r), col.darkened(0.12), col.lightened(0.08), 0.0, 1.0, 26)
		y += r * 0.78


static func _t_palm(k: MeshKit, c: Array[Color], bold: bool) -> void:
	var s: float = _r(k, 0.25, 0.5) * (1.0 if k.rng.randf() < 0.5 else -1.0)
	var pts: Array = []
	var rs: Array = []
	for i: int in range(9):
		var t: float = i / 8.0
		pts.append(Vector3(s * t * t * 1.4, 3.0 * t, 0))
		rs.append(lerpf(0.17, 0.10, t) * (1.0 if i % 2 == 0 else 1.18))
	k.tube(pts, rs, c[0], c[1], 9)
	var top: Vector3 = pts[8]
	var lo: Color = c[2]
	var hi: Color = c[3]
	if bold:
		lo = c[4]
		hi = c[4].lightened(0.25)
	var n: int = 11
	for i: int in range(n):
		var a: float = TAU * i / n + _r(k, -0.12, 0.12)
		var o := Vector3(cos(a), 0, sin(a))
		var sd := Vector3(-o.z, 0, o.x)
		var p: Vector3 = top + Vector3(0, 0.04, 0)
		var up: float = 0.55 if i % 2 == 0 else 0.25
		var w: float = 0.05
		for q: int in range(6):
			var d: Vector3 = (o + Vector3.UP * (up - q * 0.30)).normalized()
			var e: Vector3 = p + d * 0.29
			var col: Color = lo.lerp(hi, q / 5.0)
			var nn: Vector3 = (Vector3.UP + o * 0.25 * q).normalized()
			if bold:
				k.leaf(p - d * 0.08, d, sd, nn, 0.46, 0.17 * (1.0 - q * 0.10), col, col)
			else:
				for sg: float in [-1.0, 1.0]:
					for m: int in range(2):
						k.leaf(p + d * 0.14 * m, (d * 0.55 + sd * sg * 0.9 - Vector3.UP * 0.28).normalized(), d, nn, 0.44 * (1.0 - absf(q - 2.0) * 0.11), 0.045, col.darkened(0.10), col.lightened(0.10))
				k.tube([p, e], [0.022, 0.018], c[1], c[1], 3, false)
			p = e
			w += 0.01
	for i: int in range(4):
		k.blob(top + Vector3(cos(i * 1.6) * 0.15, -0.10, sin(i * 1.6) * 0.15), Vector3.ONE * 0.11, c[0], c[4] if bold else c[1], 0.0, 1.0, 8)


## 三色格子：方块树，黑杠隔开
static func _t_cubes(k: MeshKit, c: Array[Color], pick: int) -> void:
	k.box(Vector3(0, 0.6, 0), Vector3(0.22, 1.2, 0.22), c[0])
	var white := Color("#f4f1e8")
	var cc: Array = [c[2], c[3], c[4], white]
	var y: float = 1.1
	var n: int = 3
	for i: int in range(n):
		var s: float = [1.55, 1.10, 0.66][i]
		var h: float = [0.78, 0.66, 0.52][i]
		k.box(Vector3(0, y + 0.05, 0), Vector3(s + 0.12, 0.10, s + 0.12), c[0])
		y += 0.10
		# 每层切成大小不一的四块
		var x: float = s * (0.62 if (i + pick) % 2 == 0 else 0.38)
		var z: float = s * (0.36 if (i + pick) % 3 == 0 else 0.6)
		var q: int = 0
		for bx: Array in [[-s / 2, -s / 2 + x], [-s / 2 + x, s / 2]]:
			for bz: Array in [[-s / 2, -s / 2 + z], [-s / 2 + z, s / 2]]:
				var hh: float = h * (1.0 if (q + pick) % 2 == 0 else 0.78)
				k.box(Vector3((bx[0] + bx[1]) / 2, y + hh / 2, (bz[0] + bz[1]) / 2), Vector3(bx[1] - bx[0] - 0.05, hh, bz[1] - bz[0] - 0.05), cc[(q * 3 + i + pick) % 4])
				q += 1
		k.box(Vector3(0, y + h * 0.38, 0), Vector3(s - 0.08, h * 0.74, s - 0.08), c[0])
		y += h * 0.9


## 黑板：二叉树
static func _t_binary(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.0, 0)], [0.09, 0.07], c[0], c[1], 8)
	var lv: Array = [[Vector3(0, 1.0, 0), 1.0]]
	for d: int in range(4):
		var nx: Array = []
		var r: float = 0.27 - d * 0.045
		for i: int in range(lv.size()):
			var p: Vector3 = lv[i][0]
			var col: Color = [c[4], c[2], c[3], c[4]][d]
			k.blob(p, Vector3.ONE * r, col.darkened(0.1), col, 0.0, 1.0, 14)
			if d < 3:
				for sg: float in [-1.0, 1.0]:
					var w: float = [0.78, 0.42, 0.22][d]
					var e: Vector3 = p + (Vector3(sg * w, 0.78 - d * 0.08, 0) if d % 2 == 0 else Vector3(sg * w * 0.45, 0.70, sg * w))
					k.tube([p, e], [0.045, 0.04], c[1], c[1], 6)
					nx.append([e, 1.0])
		lv = nx


## 黑板：几何体当树
static func _t_solids(k: MeshKit, c: Array[Color], pick: int) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.0, 0)], [0.10, 0.10], c[0], c[1], 8)
	if pick % 2 == 0:
		k.frustum(Vector3(0, 0.8, 0), 1.05, 0.0, 2.4, c[2], c[3], 28)
		k.hoop(Vector3(0, 0.82, 0), 1.06, 0.035, Basis(Vector3.RIGHT, PI / 2), c[4])
		k.hoop(Vector3(0, 1.9, 0), 0.58, 0.03, Basis(Vector3.RIGHT, PI / 2), c[1])
		k.tube([Vector3(0, 0.82, 0), Vector3(0, 3.6, 0)], [0.03, 0.03], c[4], c[4], 5)
	else:
		k.blob(Vector3(0, 2.0, 0), Vector3.ONE * 1.05, c[2], c[3], 0.0, 1.0, 26)
		k.hoop(Vector3(0, 2.0, 0), 1.08, 0.03, Basis(Vector3.RIGHT, PI / 2), c[4], 40)
		k.hoop(Vector3(0, 2.0, 0), 1.08, 0.03, Basis.IDENTITY, c[1], 40)
		k.hoop(Vector3(0, 2.0, 0), 1.08, 0.03, Basis(Vector3.UP, PI / 2), c[1], 40)


## 蜡笔：小孩画的云朵树，挂果子
static func _t_cloud(k: MeshKit, c: Array[Color], pick: int) -> void:
	k.frustum(Vector3.ZERO, 0.30, 0.20, 1.6, c[1], c[1], 10)
	var cc: Array = [[c[2], c[3]], [Color("#ff8fb8"), Color("#ffd0e0")], [Color("#ffb02e"), Color("#ffe070")]][[0, 1, 0, 2, 0, 1][pick % 6] if StageRun.skin() == "crayon" else 0]
	for i: int in range(8):
		var a: float = TAU * i / 7.0
		var p := Vector3(cos(a) * 0.72, 2.15 + 0.12 * sin(i * 2.0), sin(a) * 0.72) if i < 7 else Vector3(0, 2.72, 0)
		k.blob(p, Vector3.ONE * (0.60 if i < 7 else 0.80), cc[0], cc[1], 0.05, 1.3, 14)
	for i: int in range(9 if StageRun.skin() != "op" else 0):
		var a: float = i * 2.4
		var y: float = _r(k, 1.75, 2.7)
		var d: float = 1.24 - absf(y - 2.15) * 0.55
		k.blob(Vector3(cos(a) * d, y, sin(a) * d), Vector3.ONE * 0.16, c[4].darkened(0.1), c[4].lightened(0.1), 0.0, 1.0, 10)


## 三角树：波浪边的裙摆
static func _t_tiers(k: MeshKit, c: Array[Color]) -> void:
	k.frustum(Vector3.ZERO, 0.20, 0.15, 0.9, c[1], c[1], 10)
	for i: int in range(4):
		var r: float = 1.18 - i * 0.24
		var col: Color = c[2].lerp(c[3], i / 3.0)
		k.frustum(Vector3(0, 0.65 + i * 0.62, 0), r, r * 0.26, 0.95, col, col, 40, 0.07, 10 - i)
	k.blob(Vector3(0, 3.55, 0), Vector3.ONE * 0.18, c[4], c[4].lightened(0.15), 0.0, 1.0, 10)


## 插片树：两片板交叉插在一起
static func _t_plates(k: MeshKit, c: Array[Color], pick: int, wood: bool) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.1, 0)], [0.09, 0.08], c[0], c[1], 8)
	var pts := PackedVector2Array()
	match pick % 4:
		0: # 叶子形
			for i: int in range(29):
				var t: float = i / 28.0 * TAU
				pts.append(Vector2(sin(t) * 0.95 * (0.62 + 0.38 * cos(t * 0.5) * cos(t * 0.5)), 1.35 - cos(t) * 1.35))
		2: # 圆
			pts = MeshKit.circle(1.10, 32)
			for i: int in range(pts.size()):
				pts[i].y += 1.12
		_: # 三层锯齿
			pts = PackedVector2Array([Vector2(-1.05, 0), Vector2(1.05, 0), Vector2(0.52, 0.85), Vector2(0.82, 0.85), Vector2(0.36, 1.62), Vector2(0.58, 1.62), Vector2(0, 2.55), Vector2(-0.58, 1.62), Vector2(-0.36, 1.62), Vector2(-0.82, 0.85), Vector2(-0.52, 0.85)])
	var cc: Array = [c[4], c[2], c[3]] if wood else [c[3], c[2], c[4]]
	var n: int = 2 if wood else 3
	for i: int in range(n):
		var col: Color = cc[i % 3] if not wood else c[4]
		k.plate(pts, 0.07, Vector3(0, 0.75, 0), Basis(Vector3.UP, 0.35 + PI * i / n), col, col.darkened(0.25))


## 等高线：一圈圈叠上去
static func _t_discs(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 0.8, 0)], [0.13, 0.11], c[0], c[1], 8)
	var n: int = 9
	var o := Vector3.ZERO
	var ph: float = _r(k, 0, 6)
	for i: int in range(n):
		var t: float = float(i) / (n - 1)
		var r: float = 1.12 * sin(lerpf(0.85, 2.92, t))
		var pts := PackedVector2Array()
		for q: int in range(30):
			var a: float = TAU * q / 30.0
			pts.append(Vector2.from_angle(a) * r * (1.0 + 0.10 * sin(a * 2.0 + ph + t) + 0.05 * sin(a * 3.0 - ph)))
		var col: Color = c[2].lerp(c[3], t)
		k.plate(pts, 0.26, Vector3(0, 0.72 + i * 0.28, 0) + o, Basis(Vector3.RIGHT, PI / 2), col, col.darkened(0.22) if i % 2 == 0 else col.darkened(0.08))
		o += Vector3(0.03 * sin(ph), 0, 0.03 * cos(ph))


static func _t_cone(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 0.6, 0)], [0.12, 0.11], c[0], c[1], 8)
	var n: int = 7
	for i: int in range(n):
		var r0: float = lerpf(0.95, 0.10, float(i) / n)
		var r1: float = lerpf(0.95, 0.10, float(i + 1) / n)
		var col: Color = c[2].lerp(c[3], float(i) / n)
		k.frustum(Vector3(0, 0.5 + i * 0.42, 0), r0, r1, 0.42, col if i % 2 == 0 else col.darkened(0.14), col, 26)
	k.blob(Vector3(0, 3.55, 0), Vector3.ONE * 0.17, c[4], c[4], 0.0, 1.0, 12)


static func _t_neonpalm(k: MeshKit, c: Array[Color]) -> void:
	var s: float = _r(k, 0.2, 0.5) * (1.0 if k.rng.randf() < 0.5 else -1.0)
	var pts: Array = []
	for i: int in range(9):
		var t: float = i / 8.0
		pts.append(Vector3(s * t * t * 1.3, 3.1 * t, 0))
	k.tube(pts, [0.17, 0.15, 0.14, 0.13, 0.12, 0.11, 0.10, 0.10, 0.09], c[0], c[1], 8)
	for i: int in range(1, 9): # 树干上的灯圈
		k.tube([(pts[i] as Vector3) - Vector3.UP * 0.02, (pts[i] as Vector3) + Vector3.UP * 0.02], [0.165 - i * 0.007, 0.165 - i * 0.007], c[4], c[4], 8)
	var top: Vector3 = pts[8]
	for i: int in range(9):
		var a: float = TAU * i / 9.0
		var o := Vector3(cos(a), 0, sin(a))
		var sd := Vector3(-o.z, 0, o.x)
		var f: Array = []
		for q: int in range(7):
			var t: float = q / 6.0
			f.append(top + o * 1.45 * t + Vector3.UP * (0.62 * sin(t * 2.6) - 0.62 * t * t))
		k.tube(f, [0.045, 0.042, 0.04, 0.036, 0.032, 0.026, 0.018], c[2], c[3], 5)
		for q: int in range(1, 6): # 叶片只留灯管轮廓
			for sg: float in [-1.0, 1.0]:
				var e: Vector3 = (f[q] as Vector3) + (sd * sg * 0.75 + o * 0.5).normalized() * 0.42 * sin(q / 6.0 * PI) - Vector3.UP * 0.16
				k.tube([f[q], e], [0.024, 0.010], c[2], c[3], 4)


static func _t_neontree(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.1, 0)], [0.13, 0.10], c[0], c[1], 8)
	for i: int in range(6): # 一圈圈灯管搭的圣诞树
		var t: float = i / 5.0
		k.hoop(Vector3(0, 0.95 + t * 2.1, 0), lerpf(1.05, 0.16, t), 0.045, Basis(Vector3.RIGHT, PI / 2), c[4] if i % 2 == 0 else c[2], 30)
	for i: int in range(6):
		var a: float = TAU * i / 6.0
		k.tube([Vector3(cos(a) * 1.05, 0.95, sin(a) * 1.05), Vector3(0, 3.3, 0)], [0.022, 0.022], c[1].lightened(0.1), c[2], 4)
	k.frustum(Vector3(0, 0.98, 0), 0.92, 0.10, 2.1, c[0].lightened(0.03), c[0], 20)
	k.blob(Vector3(0, 3.42, 0), Vector3.ONE * 0.17, Color("#ffe070"), Color("#fff0a0"), 0.0, 1.0, 10)


static func _t_coral(k: MeshKit, c: Array[Color]) -> void:
	var ends: Array = []
	for i: int in range(3):
		var a: float = TAU * i / 3.0 + _r(k, 0, 1)
		_branch(k, c, Vector3(cos(a) * 0.08, 0, sin(a) * 0.08), Vector3(cos(a) * 0.42, 1, sin(a) * 0.42).normalized(), 1.05, 0.17, 4, ends)
	for e: Vector3 in ends:
		k.blob(e, Vector3.ONE * _r(k, 0.13, 0.22), c[2], c[3], 0.18, 2.6, 9)


## 一颗大病毒，立在柄上
static func _t_virus(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0.08, 0.7, 0), Vector3(0, 1.4, 0)], [0.20, 0.11, 0.14], c[0], c[1], 9)
	var o := Vector3(0, 2.25, 0)
	k.blob(o, Vector3.ONE * 0.85, c[2], c[3], 0.07, 3.0, 20)
	for i: int in range(40):
		var y: float = 1.0 - 2.0 * (i + 0.5) / 40.0
		var a: float = i * 2.39996
		var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
		k.tube([o + d * 0.80, o + d * 1.10], [0.035, 0.028], c[1], c[1], 4)
		k.blob(o + d * 1.15, Vector3.ONE * 0.085, c[4].darkened(0.1), c[4], 0.0, 1.0, 6)


static func _t_egg(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 1.0, 0)], [0.09, 0.06], c[0], c[1], 12)
	var prof: Array = []
	var cols: Array = []
	var w: float = _r(k, 0.72, 0.98)
	for j: int in range(17):
		var t: float = j / 16.0
		prof.append([maxf(0.001, w * sin(PI * pow(t, 0.72))), 0.72 + 2.75 * t])
		cols.append(c[2].lerp(c[3], t))
	k.lathe(Vector3.ZERO, prof, cols, 30)


## 光之房间：同心圆环，像一扇门
static func _t_hoops(k: MeshKit, c: Array[Color]) -> void:
	k.tube([Vector3.ZERO, Vector3(0, 0.75, 0)], [0.10, 0.08], c[0], c[1], 12)
	var b := Basis(Vector3.UP, _r(k, -0.5, 0.5)) * Basis(Vector3.RIGHT, -0.30)
	for i: int in range(4):
		k.hoop(Vector3(0, 1.95, 0), 1.18 - i * 0.29, 0.085, b, c[2].lerp(c[4], i / 3.0), 40)
	k.blob(Vector3(0, 1.95, 0), Vector3.ONE * 0.15, c[3], c[3], 0.0, 1.0, 16)


## 沙盘：铁丝树插泡沫球
static func _t_wire(k: MeshKit, c: Array[Color]) -> void:
	k.frustum(Vector3.ZERO, 0.34, 0.34, 0.07, c[4], c[4].lightened(0.1), 24)
	var ends: Array = []
	var thin: Array[Color] = [c[0], c[1], c[2], c[3], c[4]]
	_branch(k, thin, Vector3(0, 0.05, 0), Vector3.UP, 1.25, 0.075, 4, ends)
	for e: Vector3 in ends:
		k.blob(e, Vector3.ONE * _r(k, 0.26, 0.42), c[2].darkened(0.08), c[3], 0.05, 5.0, 13)
	k.blob(Vector3(0, 2.9, 0), Vector3.ONE * 0.50, c[2].darkened(0.08), c[3], 0.05, 5.0, 14)


## 潮漫：有棱有角的爆炸头
static func _t_spiky(k: MeshKit, c: Array[Color]) -> void:
	var top: Vector3 = _trunk(k, c, 1.6, 0.20, 0.12, 0.22)
	for b: Array in [[Vector3(0, 0.75, 0), 0.92], [Vector3(0.68, 0.30, 0.15), 0.60], [Vector3(-0.66, 0.42, -0.1), 0.64], [Vector3(0.05, 0.25, 0.62), 0.52]]:
		var r: float = b[1]
		var o: Vector3 = top + b[0]
		k.blob(o, Vector3.ONE * r * 0.86, c[2].darkened(0.15), c[3], 0.10, 1.6, 9, true)
		for i: int in range(22):
			var y: float = 1.0 - 2.0 * (i + 0.5) / 22.0
			var a: float = i * 2.39996
			var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
			if y < -0.6:
				continue
			var col: Color = c[2].lerp(c[3], clampf(y * 0.6 + 0.45, 0, 1))
			k.tube([o + d * r * 0.70, o + d * r * 1.28], [r * 0.24, 0.0], col.darkened(0.12), col.lightened(0.10), 4, false)
	for i: int in range(5):
		var a: float = i * 2.4
		k.blob(top + Vector3(cos(a) * 0.8, 0.4 + 0.2 * i, sin(a) * 0.8), Vector3.ONE * 0.13, c[4], c[4].lightened(0.2), 0.0, 1.0, 8)


# ───────── 灌木、石头、地面小东西（一种一个网格，合批摆）─────────

static func bush_mesh(id: String, v: int) -> ArrayMesh:
	var key: String = "%s_b%d" % [id, v]
	if not _cache.has(key):
		var k := MeshKit.new(hash(key))
		_bush(k, String(WORLDS[id]["bush"]), _cols(id))
		_cache[key] = k.commit()
	return _cache[key]


static func _bush(k: MeshKit, form: String, c: Array[Color]) -> void:
	var spots: Array = [[Vector3(0, 0.36, 0), 0.52], [Vector3(0.48, 0.26, 0.12), 0.38], [Vector3(-0.44, 0.28, 0.05), 0.40], [Vector3(0.08, 0.22, 0.42), 0.34]]
	match form:
		"leafy", "bloom":
			for s: Array in spots:
				var r := Vector3(s[1], float(s[1]) * 0.85, s[1])
				k.blob(s[0], r, c[2].darkened(0.15), c[2].lerp(c[3], 0.6), 0.16, 2.2, 10)
				k.leaves(s[0], r, 44, 0.19, 0.055, c[2], c[2].lerp(c[3], 0.95), 0.0)
			if form == "bloom":
				for i: int in range(26):
					var a: float = i * 2.4
					var y: float = _r(k, 0.25, 0.85)
					var d: float = sqrt(maxf(0.05, 1.0 - y * y)) * 0.68
					var col: Color = [c[4], Color("#ffffff"), Color("#c79be0")][i % 3]
					k.blob(Vector3(cos(a) * d, y * 0.92, sin(a) * d), Vector3.ONE * _r(k, 0.05, 0.08), col.darkened(0.08), col.lightened(0.1), 0.0, 1.0, 6)
		"balls", "cloud", "foam":
			for i: int in range(4):
				var col: Color = c[3] if form != "balls" else [c[2], c[4], c[3], c[2]][i]
				k.blob(spots[i][0], Vector3.ONE * float(spots[i][1]), (c[2] if form == "cloud" else col.darkened(0.10)), col, 0.04, 2.0, 14)
		"cubes":
			for i: int in range(4):
				var s: float = float(spots[i][1]) * 1.4
				k.box(Vector3(spots[i][0].x, s * 0.5, spots[i][0].z), Vector3.ONE * s, [c[3], c[4], c[2], c[0]][i])
		"discs":
			for i: int in range(4):
				var pts := PackedVector2Array()
				for q: int in range(24):
					var a: float = TAU * q / 24.0
					pts.append(Vector2.from_angle(a) * (0.80 - i * 0.19) * (1.0 + 0.12 * sin(a * 2.0 + i * 0.5)))
				var col: Color = c[2].lerp(c[3], i / 3.0)
				k.plate(pts, 0.17, Vector3(0, 0.09 + i * 0.18, 0), Basis(Vector3.RIGHT, PI / 2), col, col.darkened(0.2))
		"egg":
			k.blob(Vector3(0, 0.40, 0), Vector3(0.62, 0.50, 0.62), c[2], c[3], 0.0, 1.0, 26)
			k.blob(Vector3(0.62, 0.24, 0.2), Vector3(0.34, 0.30, 0.34), c[2], c[3], 0.0, 1.0, 20)
		"neon":
			k.blob(Vector3(0, 0.32, 0), Vector3(0.55, 0.42, 0.55), c[0], c[1], 0.0, 1.0, 14)
			for i: int in range(3):
				k.hoop(Vector3(0, 0.10 + i * 0.22, 0), 0.60 - i * 0.14, 0.028, Basis(Vector3.RIGHT, PI / 2), c[2] if i % 2 == 0 else c[4], 22)
		"spores":
			for i: int in range(9):
				var a: float = i * 2.4
				var r: float = _r(k, 0.13, 0.34)
				var d: float = 0.18 * sqrt(i) * 1.1
				k.blob(Vector3(cos(a) * d, r * 0.8, sin(a) * d), Vector3.ONE * r, c[2] if i % 3 == 0 else c[0], c[3] if i % 3 == 0 else c[1], 0.10, 3.5, 10)
		"spiky":
			for i: int in range(20):
				var a: float = i * 2.4
				var y: float = _r(k, 0.1, 1.0)
				var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
				var col: Color = c[2].lerp(c[3], y)
				k.tube([d * 0.12, d * _r(k, 0.65, 1.0)], [0.16, 0.0], col.darkened(0.15), col.lightened(0.1), 4, false)


static func rock_mesh(id: String, v: int) -> ArrayMesh:
	var key: String = "%s_r%d" % [id, v]
	if not _cache.has(key):
		var k := MeshKit.new(hash(key))
		var lo := Color(WORLDS[id]["rock"][0])
		var hi := Color(WORLDS[id]["rock"][1])
		if id == "grid":
			k.box(Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.6), hi if v == 0 else Color("#f7c900"))
			k.box(Vector3(0.3, 0.12, 0.4), Vector3(0.4, 0.24, 0.4), lo)
		else:
			var smooth: bool = id in ["light", "op", "crayon", "pop", "micro"]
			for i: int in range(2 + v):
				var a: float = i * 2.2
				var r: float = [0.62, 0.36, 0.24, 0.2][i]
				k.blob(Vector3(cos(a) * 0.52 * minf(i, 1), r * 0.42, sin(a) * 0.45 * minf(i, 1)), Vector3(r * 1.2, r * 0.82, r), lo, hi, 0.0 if smooth else 0.34, 1.3, 16 if smooth else 9, not smooth)
		_cache[key] = k.commit()
	return _cache[key]


static func ground_mesh(id: String, form: String) -> ArrayMesh:
	var key: String = "%s_g%s" % [id, form]
	if _cache.has(key):
		return _cache[key]
	var k := MeshKit.new(hash(key))
	var c: Array[Color] = _cols(id)
	match form:
		"grass", "wheat", "reed":
			var n: int = {"grass": 12, "wheat": 14, "reed": 8}[form]
			var h: float = {"grass": 0.32, "wheat": 0.62, "reed": 0.95}[form]
			var lo: Color = c[2]
			var hi: Color = c[3]
			if form == "wheat":
				lo = Color("#a5742a")
				hi = Color("#ffd65a")
			for i: int in range(n):
				var a: float = i * 2.4
				var d: float = 0.045 * sqrt(i) * (1.6 if form != "reed" else 1.0)
				var o := Vector3(cos(a), 0, sin(a))
				k.leaf(o * d, (Vector3.UP + o * _r(k, 0.15, 0.65)).normalized(), Vector3(-o.z, 0, o.x), Vector3.UP, h * _r(k, 0.65, 1.15), 0.022 if form != "grass" else 0.026, lo, hi, 0.5)
				if form != "grass" and i % 2 == 0:
					k.blob(o * d * 2.2 + Vector3.UP * h * 0.95, Vector3(0.03, 0.10, 0.03), hi.darkened(0.25), hi if form == "wheat" else c[0].lerp(c[1], 0.7), 0.0, 1.0, 5)
		"fern":
			for i: int in range(7):
				var a: float = TAU * i / 7.0
				var o := Vector3(cos(a), 0, sin(a))
				var p := Vector3(0, 0.03, 0)
				for q: int in range(4):
					var d: Vector3 = (o + Vector3.UP * (0.9 - q * 0.5)).normalized()
					for sg: float in [-1.0, 1.0]:
						k.leaf(p, (d + Vector3(-o.z, 0, o.x) * sg).normalized(), d, Vector3.UP, 0.17 - q * 0.02, 0.03, c[2], c[3])
					p += d * 0.12
		"flower", "daisy", "sunflower":
			var big: float = {"flower": 0.6, "daisy": 1.2, "sunflower": 1.9}[form]
			for i: int in range({"flower": 5, "daisy": 3, "sunflower": 2}[form]):
				var a: float = i * 2.4
				var b := Vector3(cos(a), 0, sin(a)) * 0.17 * i * 0.6
				var h: float = _r(k, 0.22, 0.34) * (1.0 + big * 0.5) * (0.55 if form == "flower" else 1.0)
				var head: Vector3 = b * 1.3 + Vector3.UP * h
				k.tube([b, head], [0.012 * big + 0.005, 0.010 * big + 0.004], c[3], c[3].lightened(0.2), 4, false)
				var pet: float = big * (1.7 if form == "flower" else 1.0)
				k.leaf(b.lerp(head, 0.4), Vector3(cos(a), 0.4, sin(a)).normalized(), Vector3.UP, Vector3.UP, 0.12 * big, 0.03 * big, c[2], c[3])
				var pc: Color = [c[4], Color("#ffffff"), Color("#b98ae0"), Color("#ffd84a")][i % 4] if form != "sunflower" else Color("#ffc21e")
				for q: int in range(8):
					var qa: float = TAU * q / 8.0
					var o := Vector3(cos(qa), 0.25, sin(qa)).normalized()
					k.leaf(head, o, Vector3(-sin(qa), 0, cos(qa)), Vector3.UP, 0.10 * pet, 0.030 * pet, pc.darkened(0.08), pc)
				k.blob(head + Vector3.UP * 0.012, Vector3(0.030, 0.018, 0.030) * pet, Color("#6a3a1c"), Color("#f0b030") if form != "sunflower" else Color("#7a4a22"), 0.0, 1.0, 6)
		"sprig":
			for i: int in range(3):
				var a: float = TAU * i / 3.0
				var o := Vector3(cos(a), 0, sin(a))
				k.leaf(Vector3.ZERO, (Vector3.UP * 0.8 + o * 0.6).normalized(), Vector3(-o.z, 0, o.x), Vector3.UP, 0.42, 0.085, c[2], c[3])
			k.blob(Vector3(0, 0.42, 0), Vector3.ONE * 0.05, c[4], c[4], 0.0, 1.0, 7)
		"pebble":
			for i: int in range(3):
				k.blob(Vector3(cos(i * 2.4) * 0.16, 0.05, sin(i * 2.4) * 0.16), Vector3(0.12, 0.08, 0.10), [c[2], c[3], c[4]][i].darkened(0.1), [c[2], c[3], c[4]][i], 0.0, 1.0, 12)
		"pin": # 地图图钉
			k.tube([Vector3.ZERO, Vector3(0, 0.55, 0)], [0.018, 0.022], Color("#c8c4ba"), Color("#e8e4da"), 6)
			k.blob(Vector3(0, 0.68, 0), Vector3.ONE * 0.16, c[4].darkened(0.15), c[4].lightened(0.1), 0.0, 1.0, 14)
		"prism":
			k.frustum(Vector3.ZERO, 0.30, 0.0, 0.52, c[0], c[0], 4)
			for i: int in range(4):
				var a: float = TAU * i / 4.0
				var b: float = TAU * (i + 1) / 4.0
				var p := Vector3(cos(a) * 0.30, 0.02, sin(a) * 0.30)
				k.tube([p, Vector3(cos(b) * 0.30, 0.02, sin(b) * 0.30)], [0.014, 0.014], c[4], c[4], 4, false)
				k.tube([p, Vector3(0, 0.53, 0)], [0.014, 0.014], c[2], c[2], 4, false)
		"rods": # 杆菌
			for i: int in range(5):
				var a: float = i * 2.4
				var p := Vector3(cos(a), 0, sin(a)) * 0.15 * sqrt(i)
				var o := Vector3(cos(a * 3.1), 0, sin(a * 3.1)) * 0.13
				var u := Vector3(0, 0.06, 0)
				k.tube([p - o + u, p - o * 0.8 + u, p + o * 0.8 + u, p + o + u], [0.02, 0.055, 0.055, 0.02], c[0], c[1], 7)
		"polyp":
			for i: int in range(4):
				var a: float = i * 2.4
				var p := Vector3(cos(a), 0, sin(a)) * 0.14 * sqrt(i)
				var h: float = _r(k, 0.25, 0.5)
				k.tube([p, p + Vector3.UP * h], [0.05, 0.035], c[0], c[1], 6)
				k.blob(p + Vector3.UP * h, Vector3(0.12, 0.08, 0.12), c[2], c[3], 0.0, 1.0, 9)
		"orb":
			k.blob(Vector3(0, 0.22, 0), Vector3.ONE * 0.24, c[4], c[3], 0.0, 1.0, 18)
		"pinhead": # 沙盘上的小人钉
			k.tube([Vector3.ZERO, Vector3(0, 0.36, 0)], [0.012, 0.012], c[0], c[0], 5)
			k.blob(Vector3(0, 0.40, 0), Vector3.ONE * 0.07, c[4], c[4].lightened(0.1), 0.0, 1.0, 9)
	_cache[key] = k.commit()
	return _cache[key]


## 院子和路边的植物：成片长，房子里和路上不长
static func dress(parent: Node3D, city: Dictionary, rng: RandomNumberGenerator) -> void:
	var id: String = String(city.get("world", ""))
	var blocked: Array[Rect2] = []
	blocked.assign(city.get("building_rects", []))
	var w: Dictionary = WORLDS[id]
	var mat: StandardMaterial3D = MeshKit.material(bool(w.get("unshaded", false)))
	var sets: Dictionary = {} # 网格 → 位置
	var keep: Array[Rect2] = blocked.duplicate() # 门前小路上也不长草木
	for cfg: Dictionary in city.get("buildings", []):
		for d: Dictionary in StreetSkin.doors_of(cfg):
			var a: Vector2 = d["pos"]
			keep.append(Rect2(a, Vector2.ZERO).expand(a + (d["dir"] as Vector2) * 12.0).grow(0.45))
	for y: Dictionary in city.get("yards", []):
		var r: Rect2 = (y["rect"] as Rect2).grow(-0.3)
		var area: float = r.get_area()
		for g: Array in w["ground"]:
			var left: int = int(area * float(g[1]))
			var mesh: ArrayMesh = ground_mesh(id, g[0])
			var lone: bool = float(g[1]) < 0.04
			while left > 0:
				var c := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
				var n: int = 1 if lone else rng.randi_range(5, 14)
				left -= n
				for i: int in range(n):
					var p: Vector2 = c + (Vector2.ZERO if lone else Vector2(rng.randfn(0.0, 0.62), rng.randfn(0.0, 0.62)))
					if r.has_point(p) and StreetDressing._free(p, keep, 0.15):
						_put(sets, mesh, p, rng.randf_range(0.75, 1.3), rng)
		for i: int in range(int(area / 42.0)): # 灌木：多半贴墙根
			var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
			if i % 3 != 0 and not blocked.is_empty():
				var b: Rect2 = blocked[rng.randi() % blocked.size()].grow(1.0)
				p = [Vector2(b.position.x, rng.randf_range(b.position.y, b.end.y)), Vector2(b.end.x, rng.randf_range(b.position.y, b.end.y)), Vector2(rng.randf_range(b.position.x, b.end.x), b.position.y)][rng.randi() % 3]
			if r.grow(-0.4).has_point(p) and StreetDressing._free(p, keep, 0.75):
				_put(sets, bush_mesh(id, rng.randi() % 2), p, rng.randf_range(0.8, 1.25), rng)
		for i: int in range(int(area / 95.0)):
			var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
			if StreetDressing._free(p, keep, 0.8):
				_put(sets, rock_mesh(id, rng.randi() % 3), p, rng.randf_range(0.45, 1.0), rng)
	for mesh: ArrayMesh in sets:
		var xf: Array[Transform3D] = []
		xf.assign(sets[mesh])
		if mesh.get_surface_count() > 0:
			StreetDressing._batch(parent, "Nature", mesh, mat, xf, [], mesh.get_aabb().size.y > 0.45)


static func _put(sets: Dictionary, mesh: ArrayMesh, p: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	if not sets.has(mesh):
		sets[mesh] = []
	(sets[mesh] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0.0, p.y)))

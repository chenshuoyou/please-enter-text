class_name StreetSkin
extends RefCounted
## 每个画中世界自己的围栏、路灯、长椅、门前小路和花坛。
## SETS：围栏, 路灯, 长椅, 小路石板, 主色三种 [暗, 亮, 点缀], 灯光颜色

const SETS := {
	"real": ["picket", "modern", "slat", "flag", ["#8c8f96", "#f2efe6", "#c9463d"], "#ffe2a0"],
	"pop": ["candy", "balls", "slab", "dots", ["#111111", "#ffffff", "#ff2f8e"], "#ffd400"],
	"ink": ["bamboo", "paper", "log", "flag", ["#232224", "#8a8780", "#c4281e"], "#f6e6c0"],
	"grid": ["bars", "cube", "slab", "square", ["#141414", "#f4f1e8", "#e2231a"], "#f7c900"],
	"star": ["plank", "swirl", "slat", "flag", ["#3a2a30", "#8a5a34", "#3f6ab8"], "#ffd84a"],
	"monet": ["picket", "lantern", "slat", "flag", ["#5f7a6c", "#f4ecec", "#7fae94"], "#ffe6a8"],
	"ukiyo": ["bamboo", "paper", "log", "flag", ["#3a2a24", "#c8a468", "#8c3a2c"], "#ffe2a0"],
	"onebit": ["iron", "lantern", "slab", "flag", ["#2a2a2a", "#d8d8d8", "#ffffff"], "#ffffff"],
	"chalk": ["frame", "bulb", "slab", "square", ["#cfe0d4", "#f2f8f2", "#ffe98a"], "#ffe98a"],
	"crayon": ["pencil", "pencil", "slat", "round", ["#ff9a3c", "#4aa8ff", "#ff5a6e"], "#fff07a"],
	"riso": ["picket", "balls", "slab", "round", ["#33557f", "#f6f0e2", "#ee746e"], "#f7cf5a"],
	"infra": ["stone", "modern", "slat", "flag", ["#5c6e74", "#cfdcda", "#8fa4a6"], "#fff4d8"],
	"topo": ["step", "pin", "slab", "contour", ["#8c6a4c", "#e6d2ac", "#c8553a"], "#c8553a"],
	"neon": ["rail", "tubes", "slab", "glow", ["#1d1638", "#30e0ff", "#ff3f98"], "#30e0ff"],
	"micro": ["chain", "angler", "blob", "cells", ["#7a7a7a", "#d8d8d8", "#d86a58"], "#ffb090"],
	"light": ["curve", "orb", "blob", "round", ["#b8a8dc", "#ffe6dc", "#ffb090"], "#fff0d8"],
	"op": ["stripe", "balls", "slab", "round", ["#303030", "#d8d8d8", "#ee5c33"], "#ee5c33"],
	"model": ["slats", "wire", "slab", "square", ["#a87c48", "#f2f0ea", "#d0a56c"], "#fff6dc"],
	"comic": ["stone", "modern", "slat", "flag", ["#4a2a68", "#ffd0a8", "#ff3d6e"], "#ffe04a"],
}

static var _cache: Dictionary = {}


static func active() -> bool:
	return StageRun.active and SETS.has(StageRun.skin())


## 售货机、邮筒、垃圾桶：现实街区还用原来的
static func boxes() -> bool:
	return active() and StageRun.skin() != "real"


static func tone(i: int, def_col: Color) -> Color:
	return Color(SETS[StageRun.skin()][4][i]) if boxes() else def_col


## 打碎时碎片的颜色
static func bit(i: int) -> Color:
	return Color(SETS[StageRun.skin()][4][[1, 1, 2, 0][i % 4]])


## 给 FurnitureBuilder 用：kind 是 fence / lamp / bench
static func build(kind: String, root: Node3D, size: Vector3, result: Dictionary) -> void:
	var id: String = StageRun.skin()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(id, kind)
	var mat: StandardMaterial3D = MeshKit.material(id == "neon")
	if id == "real":
		ProcTextures.apply_outline(mat, true)
	mi.material_override = mat
	mi.position.y = -size.y * 0.5
	root.add_child(mi)
	(result["flash_materials"] as Array[StandardMaterial3D]).append(mat)
	if kind == "lamp": # 灯泡单独一块，会发光
		var bulb := MeshInstance3D.new()
		bulb.mesh = mesh_of(id, "bulb")
		var bm: StandardMaterial3D = MeshKit.material(true)
		bm.emission_enabled = true
		bm.emission = Color(SETS[id][5])
		bm.emission_energy_multiplier = 0.35
		bulb.material_override = bm
		bulb.position.y = -size.y * 0.5
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bulb)
		(result["flash_materials"] as Array[StandardMaterial3D]).append(bm)
	var col: Vector3 = Vector3(0.36, size.y, 0.36) if kind == "lamp" else (Vector3(size.x, size.y, maxf(size.z, 0.2)) if kind == "fence" else size)
	result["collision_shapes"] = [{"size": col, "offset": Vector3.ZERO}]


static func mesh_of(id: String, kind: String) -> ArrayMesh:
	var key: String = id + kind
	if not _cache.has(key):
		var s: Array = SETS[id]
		var c: Array[Color] = [Color(s[4][0]), Color(s[4][1]), Color(s[4][2])]
		var k := MeshKit.new(hash(key))
		match kind:
			"fence": _fence(k, s[0], c)
			"lamp": _lamp(k, s[1], c, Color(s[5]), false)
			"bulb": _lamp(k, s[1], c, Color(s[5]), true)
			"bench": _bench(k, s[2], c)
			"stone": _stone(k, s[3], c, id)
			"trash": _trash(k, id, c)
			"mail": _mail(k, id, c)
			"vend": _vend(k, id, c, Color(s[5]))
			"bed": _bed(k, id, c)
		_cache[key] = k.commit()
	return _cache[key]


# ───── 围栏：长 2.2，高约 1，底在 y=0 ─────
static func _fence(k: MeshKit, f: String, c: Array[Color]) -> void:
	var W := 2.2
	match f:
		"picket":
			for y: float in [0.28, 0.70]:
				k.box(Vector3(0, y, 0), Vector3(W, 0.09, 0.05), c[1].darkened(0.1))
			for i: int in range(8):
				var x: float = -W / 2 + 0.14 + i * 0.275
				k.plate(PackedVector2Array([Vector2(-0.075, 0), Vector2(0.075, 0), Vector2(0.075, 0.84), Vector2(0, 0.98), Vector2(-0.075, 0.84)]), 0.05, Vector3(x, 0.02, 0.05), Basis.IDENTITY, c[1], c[1].darkened(0.2))
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * (W / 2 - 0.02), 0.52, 0), Vector3(0.13, 1.04, 0.13), c[0].lerp(c[1], 0.6))
		"candy":
			for i: int in range(3):
				var x: float = -1.0 + i
				for q: int in range(5):
					k.tube([Vector3(x, q * 0.18, 0), Vector3(x, q * 0.18 + 0.18, 0)], [0.09, 0.09], c[2] if q % 2 == 0 else c[1], c[2] if q % 2 == 0 else c[1], 12)
				k.blob(Vector3(x, 1.0, 0), Vector3.ONE * 0.16, Color("#ffd400"), Color("#ffe860"), 0.0, 1.0, 16)
				if i < 2: # 垂下来的绳子
					var p: Array = []
					for q: int in range(9):
						p.append(Vector3(x + q / 8.0, 0.84 - 0.32 * sin(PI * q / 8.0), 0))
					k.tube(p, [0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045], Color("#18b6e6"), Color("#18b6e6"), 7)
		"bamboo":
			for i: int in range(11):
				var x: float = -W / 2 + 0.1 + i * 0.2
				k.tube([Vector3(x, 0, 0), Vector3(x + k.rng.randf_range(-0.03, 0.03), k.rng.randf_range(0.82, 1.05), 0)], [0.055, 0.05], c[1].darkened(k.rng.randf() * 0.2), c[1], 7)
			for y: float in [0.30, 0.68]:
				for z: float in [-0.07, 0.07]:
					k.tube([Vector3(-W / 2, y, z), Vector3(W / 2, y, z)], [0.035, 0.035], c[0], c[0], 6)
			for x: float in [-0.7, 0.1, 0.9]: # 绳结
				k.box(Vector3(x, 0.68, 0), Vector3(0.07, 0.13, 0.24), c[2])
		"bars":
			k.box(Vector3(0, 0.5, 0), Vector3(W, 1.0, 0.06), c[0])
			var xs: Array = [-1.08, -0.42, 0.18, 1.08]
			var cc: Array = [c[1], c[2], Color("#1f49b6"), Color("#f7c900"), c[1], c[1]]
			for i: int in range(3):
				var mid: float = [0.62, 0.36, 0.7][i]
				k.box(Vector3((xs[i] + xs[i + 1]) / 2, mid / 2 + 0.02, 0), Vector3(xs[i + 1] - xs[i] - 0.09, mid - 0.09, 0.14), cc[i])
				k.box(Vector3((xs[i] + xs[i + 1]) / 2, (mid + 0.98) / 2, 0), Vector3(xs[i + 1] - xs[i] - 0.09, 0.98 - mid - 0.07, 0.14), cc[i + 3])
		"plank":
			for i: int in range(6):
				var x: float = -W / 2 + 0.18 + i * 0.37
				k.box(Vector3(x, 0.48, 0.03), Vector3(0.24, k.rng.randf_range(0.8, 1.05), 0.05), c[1].lerp(c[2], 0.18 * (i % 3)), Basis(Vector3.BACK, k.rng.randf_range(-0.09, 0.09)))
			for y: float in [0.26, 0.70]:
				k.box(Vector3(0, y, -0.03), Vector3(W, 0.11, 0.05), c[0], Basis(Vector3.BACK, k.rng.randf_range(-0.03, 0.03)))
		"iron":
			for y: float in [0.16, 0.78]:
				k.box(Vector3(0, y, 0), Vector3(W, 0.05, 0.05), c[1])
			for i: int in range(9):
				var x: float = -W / 2 + 0.12 + i * 0.245
				k.tube([Vector3(x, 0, 0), Vector3(x, 0.92, 0)], [0.025, 0.025], c[1], c[1], 5)
				k.frustum(Vector3(x, 0.90, 0), 0.06, 0.0, 0.17, c[1], c[1], 4)
		"frame":
			for x: float in [-1.05, 0.0, 1.05]:
				k.tube([Vector3(x, 0, 0), Vector3(x, 1.0, 0)], [0.05, 0.05], c[1], c[1], 6)
			for y: float in [0.12, 0.92]:
				k.tube([Vector3(-1.05, y, 0), Vector3(1.05, y, 0)], [0.04, 0.04], c[1], c[1], 6)
			k.tube([Vector3(-1.05, 0.12, 0), Vector3(0, 0.92, 0)], [0.035, 0.035], c[2], c[2], 6)
			k.tube([Vector3(0, 0.92, 0), Vector3(1.05, 0.12, 0)], [0.035, 0.035], c[2], c[2], 6)
		"pencil":
			var cc: Array = [c[0], c[1], c[2], Color("#8fdc6c"), Color("#c79be0"), Color("#ffd84a"), c[1]]
			for i: int in range(7):
				var x: float = -W / 2 + 0.16 + i * 0.315
				var h: float = 0.72 + 0.10 * (i % 3)
				k.tube([Vector3(x, 0, 0), Vector3(x, h, 0)], [0.14, 0.14], cc[i], cc[i], 6)
				k.frustum(Vector3(x, h, 0), 0.14, 0.05, 0.17, Color("#ffe3b8"), Color("#ffe3b8"), 6)
				k.frustum(Vector3(x, h + 0.17, 0), 0.05, 0.0, 0.08, cc[i], cc[i], 6)
		"stone": # 封面里那种矮石墙
			k.box(Vector3(0, 0.36, 0), Vector3(W, 0.72, 0.24), c[0])
			for row: int in range(3):
				var x: float = -W / 2
				while x < W / 2 - 0.12:
					var w: float = minf(k.rng.randf_range(0.26, 0.48), W / 2 - x)
					k.box(Vector3(x + w / 2, 0.13 + row * 0.24, 0), Vector3(w - 0.04, 0.20, 0.34), c[0].lerp(c[1], k.rng.randf_range(0.35, 0.95)))
					x += w
			k.box(Vector3(0, 0.80, 0), Vector3(W + 0.04, 0.12, 0.42), c[1])
		"step":
			for i: int in range(4):
				k.box(Vector3(0, 0.12 + i * 0.23, 0), Vector3(W, 0.23, 0.44 - i * 0.09), c[0].lerp(c[1], i / 3.0))
		"rail":
			for x: float in [-1.05, 0.0, 1.05]:
				k.box(Vector3(x, 0.5, 0), Vector3(0.12, 1.0, 0.12), c[0])
				k.box(Vector3(x, 1.02, 0), Vector3(0.14, 0.05, 0.14), c[2])
			for i: int in range(3):
				k.tube([Vector3(-1.05, 0.25 + i * 0.28, 0.02), Vector3(1.05, 0.25 + i * 0.28, 0.02)], [0.032, 0.032], c[1] if i != 1 else c[2], c[1] if i != 1 else c[2], 6)
		"chain":
			for i: int in range(6):
				var x: float = -W / 2 + 0.2 + i * 0.36
				var r: float = 0.24 if i % 2 == 0 else 0.19
				k.blob(Vector3(x, 0.24 + 0.05 * sin(i * 2.0), 0), Vector3(r, r * 1.1, r), c[0], c[1], 0.10, 2.5, 13)
				k.blob(Vector3(x + 0.05, 0.62 + 0.05 * cos(i * 2.0), 0.03), Vector3.ONE * r * 0.72, c[2] if i % 3 == 0 else c[0], c[2].lightened(0.25) if i % 3 == 0 else c[1], 0.10, 2.5, 11)
		"curve":
			var pts := PackedVector2Array([Vector2(-W / 2, 0), Vector2(W / 2, 0)])
			for q: int in range(13):
				var t: float = q / 12.0
				pts.append(Vector2(lerpf(W / 2, -W / 2, t), 0.55 + 0.42 * sin(PI * t)))
			k.plate(pts, 0.26, Vector3.ZERO, Basis.IDENTITY, c[1], c[0].lerp(c[1], 0.5))
		"stripe":
			for i: int in range(6):
				k.box(Vector3(-W / 2 + 0.19 + i * 0.365, 0.45, 0), Vector3(0.365, 0.72 + 0.18 * (i % 2), 0.20), c[1])
			k.blob(Vector3(-W / 2 + 0.1, 1.0, 0), Vector3.ONE * 0.15, c[2], c[2], 0.0, 1.0, 14)
		"slats":
			for i: int in range(14):
				k.box(Vector3(-W / 2 + 0.08 + i * 0.157, 0.45, 0), Vector3(0.045, 0.9, 0.05), c[2].darkened(0.05 * (i % 2)))
			for y: float in [0.05, 0.86]:
				k.box(Vector3(0, y, 0), Vector3(W, 0.06, 0.10), c[1])


# ───── 路灯：高 3.6。only_bulb 时只出灯泡 ─────
static func _lamp(k: MeshKit, f: String, c: Array[Color], g: Color, only_bulb: bool) -> void:
	var b: bool = only_bulb
	match f:
		"modern":
			if b:
				k.box(Vector3(0, 3.40, 0.72), Vector3(0.26, 0.06, 0.62), g)
			else:
				k.frustum(Vector3.ZERO, 0.20, 0.13, 0.32, c[0], c[0], 12)
				k.tube([Vector3(0, 0.3, 0), Vector3(0, 2.7, 0), Vector3(0, 3.25, 0.10), Vector3(0, 3.48, 0.40), Vector3(0, 3.50, 0.95)], [0.075, 0.06, 0.055, 0.05, 0.045], c[0], c[0].lightened(0.1), 9)
				k.box(Vector3(0, 3.47, 0.72), Vector3(0.36, 0.09, 0.74), c[0].lightened(0.1))
				k.box(Vector3(0, 1.75, 0.07), Vector3(0.34, 0.75, 0.03), c[2])
		"balls":
			if b:
				k.blob(Vector3(0, 3.25, 0), Vector3.ONE * 0.36, g, g.lightened(0.25), 0.0, 1.0, 22)
				for sx: float in [-1.0, 1.0]:
					k.blob(Vector3(sx * 0.52, 2.72, 0), Vector3.ONE * 0.23, g, g.lightened(0.25), 0.0, 1.0, 18)
			else:
				k.frustum(Vector3.ZERO, 0.26, 0.18, 0.18, c[2], c[2], 20)
				k.tube([Vector3(0, 0.15, 0), Vector3(0, 2.95, 0)], [0.075, 0.06], c[0], c[0], 10)
				k.tube([Vector3(-0.52, 2.52, 0), Vector3(-0.3, 2.42, 0), Vector3(0.3, 2.42, 0), Vector3(0.52, 2.52, 0)], [0.04, 0.045, 0.045, 0.04], c[2], c[2], 8)
		"paper": # 纸灯笼
			if b:
				k.lathe(Vector3(0.52, 1.72, 0), [[0.16, 0.0], [0.30, 0.14], [0.34, 0.36], [0.30, 0.58], [0.16, 0.72]], [g.darkened(0.12), g, g.lightened(0.1), g, g.darkened(0.12)], 18)
			else:
				k.box(Vector3(0, 1.5, 0), Vector3(0.16, 3.0, 0.16), c[0])
				k.box(Vector3(0.22, 2.75, 0), Vector3(1.05, 0.12, 0.12), c[0])
				for sg: float in [-1.0, 1.0]: # 小屋檐
					k.box(Vector3(0.18, 3.02, sg * 0.20), Vector3(1.35, 0.05, 0.50), c[2], Basis(Vector3.RIGHT, sg * 0.42))
				k.tube([Vector3(0.52, 2.72, 0), Vector3(0.52, 2.44, 0)], [0.02, 0.02], c[0], c[0], 4)
				for y: float in [1.68, 2.42]:
					k.frustum(Vector3(0.52, y, 0), 0.19, 0.19, 0.06, c[0], c[0], 14)
				k.box(Vector3(0.52, 1.55, 0), Vector3(0.04, 0.22, 0.04), c[2])
				k.blob(Vector3(0, 0.05, 0), Vector3(0.32, 0.16, 0.28), c[1].darkened(0.3), c[1], 0.3, 1.6, 9, true)
		"cube":
			if b:
				k.box(Vector3(0, 3.18, 0), Vector3(0.50, 0.50, 0.50), g)
			else:
				k.box(Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.42), c[0])
				k.box(Vector3(0, 1.6, 0), Vector3(0.12, 2.9, 0.12), c[0])
				k.box(Vector3(0, 1.05, 0), Vector3(0.24, 0.34, 0.24), c[2])
				k.box(Vector3(0, 1.75, 0), Vector3(0.24, 0.5, 0.24), Color("#1f49b6"))
				for y: float in [2.88, 3.48]:
					k.box(Vector3(0, y, 0), Vector3(0.62, 0.09, 0.62), c[0])
		"swirl": # 一圈圈光晕的灯
			if b:
				k.blob(Vector3(0, 3.05, 0), Vector3.ONE * 0.28, g, g.lightened(0.4), 0.0, 1.0, 16)
				for i: int in range(2):
					k.hoop(Vector3(0, 3.05, 0), 0.44 + i * 0.20, 0.035, Basis(Vector3.RIGHT, -0.6), g.darkened(0.08 + 0.12 * i), 26)
			else:
				k.tube([Vector3.ZERO, Vector3(0.05, 1.0, 0), Vector3(-0.04, 2.0, 0), Vector3(0, 2.8, 0)], [0.13, 0.08, 0.07, 0.06], c[0], c[1], 8)
				k.frustum(Vector3.ZERO, 0.28, 0.12, 0.25, c[0], c[0], 10)
		"lantern": # 老式煤气灯
			if b:
				k.frustum(Vector3(0, 2.78, 0), 0.13, 0.23, 0.46, g, g, 6)
			else:
				k.frustum(Vector3.ZERO, 0.24, 0.10, 0.45, c[0], c[0], 10)
				k.tube([Vector3(0, 0.4, 0), Vector3(0, 2.72, 0)], [0.065, 0.05], c[0], c[0], 8)
				k.frustum(Vector3(0, 1.0, 0), 0.10, 0.10, 0.08, c[0], c[0], 8)
				k.tube([Vector3(-0.32, 2.45, 0), Vector3(0.32, 2.45, 0)], [0.03, 0.03], c[0], c[0], 6)
				k.frustum(Vector3(0, 2.72, 0), 0.16, 0.15, 0.06, c[0], c[0], 6)
				k.frustum(Vector3(0, 3.24, 0), 0.31, 0.07, 0.24, c[0], c[0], 6)
				k.blob(Vector3(0, 3.54, 0), Vector3.ONE * 0.06, c[0], c[0], 0.0, 1.0, 7)
		"bulb": # 大灯泡：点子
			if b:
				k.lathe(Vector3(0, 2.62, 0), [[0.15, 0.0], [0.20, 0.14], [0.36, 0.40], [0.38, 0.60], [0.26, 0.82], [0.01, 0.92]], [g, g, g, g, g.lightened(0.2), g.lightened(0.3)], 20)
			else:
				k.tube([Vector3.ZERO, Vector3(0, 2.4, 0)], [0.06, 0.06], c[1], c[1], 7)
				for i: int in range(3):
					k.frustum(Vector3(0, 2.36 + i * 0.09, 0), 0.17, 0.15, 0.07, c[0], c[0], 14)
				k.frustum(Vector3.ZERO, 0.3, 0.3, 0.08, c[1], c[1], 20)
		"pencil":
			if b:
				k.blob(Vector3(0.0, 2.80, 0.62), Vector3(0.24, 0.24, 0.24), g, g.lightened(0.3), 0.0, 1.0, 14)
			else:
				k.tube([Vector3.ZERO, Vector3(0, 2.7, 0)], [0.17, 0.17], c[1], c[1], 6)
				k.tube([Vector3(0, 0.0, 0), Vector3(0, 0.25, 0)], [0.19, 0.19], c[2], c[2], 12)
				k.frustum(Vector3(0, 2.7, 0), 0.17, 0.05, 0.38, Color("#ffe3b8"), Color("#ffe3b8"), 6)
				k.frustum(Vector3(0, 3.08, 0), 0.05, 0.0, 0.14, c[1], c[1], 6)
				k.tube([Vector3(0, 2.6, 0.1), Vector3(0, 3.05, 0.4), Vector3(0, 3.02, 0.62)], [0.05, 0.05, 0.05], c[0], c[0], 7)
				k.frustum(Vector3(0, 2.84, 0.62), 0.38, 0.10, 0.30, c[2], c[2], 16)
		"pin":
			if b:
				k.blob(Vector3(0, 3.12, 0), Vector3.ONE * 0.36, g.darkened(0.08), g.lightened(0.15), 0.0, 1.0, 22)
			else:
				k.tube([Vector3.ZERO, Vector3(0, 2.8, 0)], [0.035, 0.06], c[1].darkened(0.2), c[1], 8)
				for i: int in range(3):
					k.frustum(Vector3(0, i * 0.07, 0), 0.42 - i * 0.12, 0.42 - i * 0.12, 0.07, c[0].lerp(c[1], i / 2.0), c[0].lerp(c[1], i / 2.0), 20)
		"tubes":
			if b:
				k.tube([Vector3(0.0, 0.4, 0.09), Vector3(0, 3.0, 0.09)], [0.035, 0.035], g, g, 6)
				k.hoop(Vector3(0, 3.1, 0), 0.42, 0.045, Basis(Vector3.RIGHT, PI / 2), c[2], 26)
				k.hoop(Vector3(0, 3.36, 0), 0.26, 0.04, Basis(Vector3.RIGHT, PI / 2), g, 22)
			else:
				k.box(Vector3(0, 1.75, 0), Vector3(0.14, 3.5, 0.14), c[0])
				k.box(Vector3(0, 0.12, 0), Vector3(0.44, 0.24, 0.44), c[0].lightened(0.08))
		"angler":
			if b:
				k.blob(Vector3(0.62, 2.45, 0), Vector3.ONE * 0.26, g, g.lightened(0.3), 0.06, 3.0, 14)
			else:
				k.tube([Vector3.ZERO, Vector3(-0.10, 1.2, 0), Vector3(-0.02, 2.4, 0), Vector3(0.22, 3.05, 0), Vector3(0.52, 3.0, 0), Vector3(0.62, 2.66, 0)], [0.20, 0.12, 0.09, 0.07, 0.05, 0.04], c[0], c[1], 9)
				for i: int in range(5):
					k.blob(Vector3(-0.08 + 0.04 * sin(i * 2.0), 0.4 + i * 0.42, 0.08 * cos(i * 2.0)), Vector3.ONE * 0.12, c[0], c[1], 0.1, 3.0, 8)
		"orb":
			if b:
				k.blob(Vector3(0, 3.05, 0), Vector3.ONE * 0.42, g, Color("#ffffff"), 0.0, 1.0, 26)
			else:
				k.tube([Vector3.ZERO, Vector3(0, 2.62, 0)], [0.05, 0.035], c[0], c[1], 12)
				k.frustum(Vector3.ZERO, 0.30, 0.05, 0.16, c[0], c[0], 26)
		"wire":
			if b:
				k.blob(Vector3(0.42, 3.05, 0), Vector3(0.13, 0.16, 0.13), g, Color("#ffffff"), 0.0, 1.0, 12)
			else:
				k.tube([Vector3.ZERO, Vector3(0, 2.7, 0), Vector3(0.08, 3.25, 0), Vector3(0.30, 3.42, 0), Vector3(0.42, 3.2, 0)], [0.03, 0.03, 0.03, 0.03, 0.03], c[0], c[0], 6)
				k.box(Vector3(0, 0.05, 0), Vector3(0.42, 0.10, 0.42), c[2])


# ───── 长椅：1.85 × 0.85 × 0.68 ─────
static func _bench(k: MeshKit, f: String, c: Array[Color]) -> void:
	match f:
		"slat":
			for i: int in range(4):
				k.box(Vector3(0, 0.44, -0.17 + i * 0.145), Vector3(1.82, 0.055, 0.115), c[2])
			for i: int in range(3):
				k.box(Vector3(0, 0.58 + i * 0.125, -0.27 - i * 0.025), Vector3(1.82, 0.095, 0.045), c[2].lightened(0.06), Basis(Vector3.RIGHT, -0.18))
			for sx: float in [-0.74, 0.74]:
				k.tube([Vector3(sx, 0, 0.27), Vector3(sx, 0.38, 0.24), Vector3(sx, 0.40, -0.18), Vector3(sx, 0.86, -0.32)], [0.035, 0.035, 0.035, 0.03], c[0], c[0], 6)
				k.tube([Vector3(sx, 0, -0.27), Vector3(sx, 0.40, -0.18)], [0.035, 0.035], c[0], c[0], 6)
				k.tube([Vector3(sx, 0.38, 0.24), Vector3(sx, 0.62, 0.22), Vector3(sx, 0.64, -0.24)], [0.028, 0.028, 0.028], c[0], c[0], 6)
		"slab":
			k.box(Vector3(0, 0.45, 0), Vector3(1.85, 0.13, 0.62), c[1])
			k.box(Vector3(-0.60, 0.19, 0), Vector3(0.20, 0.38, 0.50), c[0])
			k.box(Vector3(0.60, 0.19, 0), Vector3(0.20, 0.38, 0.50), c[2])
			k.box(Vector3(-0.32, 0.70, -0.24), Vector3(1.2, 0.36, 0.10), c[2])
		"log":
			k.tube([Vector3(-0.92, 0.42, 0), Vector3(0.92, 0.42, 0)], [0.21, 0.23], c[1].darkened(0.2), c[1], 12)
			for sx: float in [-0.55, 0.55]:
				k.blob(Vector3(sx, 0.13, 0), Vector3(0.22, 0.20, 0.27), c[0], c[0].lightened(0.2), 0.3, 1.5, 9, true)
			k.box(Vector3(0, 0.63, 0), Vector3(1.6, 0.05, 0.34), c[1])
		"blob":
			for i: int in range(5):
				var x: float = -0.74 + i * 0.37
				k.blob(Vector3(x, 0.26 + 0.03 * sin(i * 1.9), 0), Vector3(0.26, 0.27, 0.33), c[0], c[1], 0.03, 2.0, 16)


const ROUND := ["pop", "micro", "light", "crayon", "riso", "op", "topo"]


# ───── 垃圾桶 0.62 × 0.95、邮筒 0.56 × 1.25、售货机 1.15 × 1.92 × 0.82 ─────
static func _trash(k: MeshKit, id: String, c: Array[Color]) -> void:
	if id in ["ink", "ukiyo", "star", "monet", "onebit"]: # 木桶
		k.lathe(Vector3.ZERO, [[0.24, 0.0], [0.31, 0.30], [0.32, 0.55], [0.27, 0.82]], [c[1].darkened(0.25), c[1].darkened(0.08), c[1], c[1]], 14)
		for y: float in [0.18, 0.62]:
			k.hoop(Vector3(0, y, 0), 0.31, 0.025, Basis(Vector3.RIGHT, PI / 2), c[0], 18)
		k.frustum(Vector3(0, 0.80, 0), 0.30, 0.28, 0.06, c[0], c[0], 14)
		k.blob(Vector3(0, 0.90, 0), Vector3.ONE * 0.05, c[2], c[2], 0.0, 1.0, 7)
	elif id in ROUND:
		k.frustum(Vector3.ZERO, 0.24, 0.31, 0.72, c[1], c[1], 20)
		k.frustum(Vector3(0, 0.34, 0), 0.285, 0.305, 0.14, c[2], c[2], 20)
		k.blob(Vector3(0, 0.72, 0), Vector3(0.33, 0.22, 0.33), c[0], c[0].lightened(0.08), 0.0, 1.0, 18)
	else:
		k.box(Vector3(0, 0.40, 0), Vector3(0.54, 0.80, 0.54), c[1])
		k.box(Vector3(0, 0.48, 0), Vector3(0.57, 0.12, 0.57), c[2])
		k.box(Vector3(0, 0.86, 0), Vector3(0.62, 0.12, 0.62), c[0])


static func _mail(k: MeshKit, id: String, c: Array[Color]) -> void:
	var body: Color = c[2]
	if id in ROUND or id in ["ink", "ukiyo", "infra", "comic"]: # 圆筒邮筒
		k.frustum(Vector3.ZERO, 0.30, 0.28, 0.14, c[0], c[0], 18)
		k.frustum(Vector3(0, 0.14, 0), 0.24, 0.24, 0.84, body, body, 18)
		k.frustum(Vector3(0, 0.96, 0), 0.31, 0.29, 0.09, body.darkened(0.12), body, 18)
		k.blob(Vector3(0, 1.04, 0), Vector3(0.27, 0.17, 0.27), body, body.lightened(0.12), 0.0, 1.0, 16)
		k.box(Vector3(0, 0.80, 0.24), Vector3(0.26, 0.05, 0.05), c[0])
		k.box(Vector3(0, 0.56, 0.24), Vector3(0.20, 0.16, 0.03), c[1])
	else: # 立在木桩上的小信箱
		k.box(Vector3(0, 0.36, 0), Vector3(0.12, 0.72, 0.12), c[0])
		k.box(Vector3(0, 0.88, 0), Vector3(0.46, 0.34, 0.56), body)
		for sg: float in [-1.0, 1.0]:
			k.box(Vector3(sg * 0.13, 1.11, 0), Vector3(0.36, 0.05, 0.64), c[1], Basis(Vector3.BACK, -sg * 0.62))
		k.box(Vector3(0, 0.92, 0.29), Vector3(0.28, 0.05, 0.03), c[1])
		k.box(Vector3(0.26, 1.02, -0.10), Vector3(0.04, 0.30, 0.05), c[1])


static func _vend(k: MeshKit, id: String, c: Array[Color], g: Color) -> void:
	var drinks: Array[Color] = [c[2], c[0], g, c[2].lightened(0.3), c[0].lerp(c[2], 0.5)]
	if id in ["ink", "ukiyo", "monet", "star", "onebit", "infra", "comic"]: # 带小屋檐的木货柜
		k.box(Vector3(0, 0.84, 0), Vector3(1.06, 1.68, 0.70), c[1])
		for sx: float in [-0.52, 0.52]:
			k.box(Vector3(sx, 0.86, 0.32), Vector3(0.10, 1.72, 0.12), c[0])
		for sg: float in [-1.0, 1.0]:
			k.box(Vector3(0, 1.82, sg * 0.24), Vector3(1.32, 0.07, 0.62), c[2], Basis(Vector3.RIGHT, sg * 0.45))
		k.box(Vector3(0, 1.96, 0), Vector3(1.36, 0.08, 0.10), c[0])
		k.box(Vector3(0, 0.34, 0.36), Vector3(0.90, 0.42, 0.04), c[0].lerp(c[1], 0.4))
	else:
		k.box(Vector3(0, 0.08, 0), Vector3(1.04, 0.16, 0.70), c[0])
		k.box(Vector3(0, 0.98, 0), Vector3(1.12, 1.66, 0.76), c[2])
		k.box(Vector3(0, 1.84, 0), Vector3(1.18, 0.10, 0.82), c[1])
		if id in ROUND:
			k.blob(Vector3(0, 1.86, 0), Vector3(0.40, 0.26, 0.32), g, g.lightened(0.2), 0.0, 1.0, 16)
		else: # 顶上的灯箱
			k.box(Vector3(0, 1.98, 0.08), Vector3(0.84, 0.22, 0.42), c[0])
			k.box(Vector3(0, 1.98, 0.30), Vector3(0.72, 0.12, 0.03), g)
		k.box(Vector3(0, 0.34, 0.39), Vector3(0.78, 0.22, 0.03), c[0])
	for row: int in range(3): # 三层饮料
		var y: float = 0.72 + row * 0.33
		k.box(Vector3(0, y + 0.12, 0.37), Vector3(0.86, 0.29, 0.05), g.lerp(Color.WHITE, 0.35))
		for i: int in range(4):
			k.frustum(Vector3(-0.30 + i * 0.20, y, 0.42), 0.06, 0.06, 0.20, drinks[(i + row) % 5], c[1], 8)


# ───── 门前小路的一块石板（约 0.9 见方），贴地 ─────
static func _stone(k: MeshKit, f: String, c: Array[Color], id: String) -> void:
	var col: Color = c[1]
	var up := Basis(Vector3.RIGHT, -PI / 2)
	match f:
		"flag":
			var rk: Array = NatureSkin.WORLDS[id]["rock"]
			for i: int in range(3):
				var p := PackedVector2Array()
				var o := Vector2([-0.26, 0.24, 0.02][i], [-0.12, -0.16, 0.27][i])
				var r: float = [0.25, 0.22, 0.24][i]
				for q: int in range(7):
					p.append(Vector2.from_angle(TAU * q / 7.0) * r * k.rng.randf_range(0.82, 1.15) * Vector2(1.15, 0.9))
				var cc: Color = Color(rk[0]).lerp(Color(rk[1]), k.rng.randf_range(0.55, 0.95))
				k.plate(p, 0.07, Vector3(o.x, 0.012, o.y), up, cc, cc.darkened(0.25))
		"square":
			k.box(Vector3(0, 0.01, 0), Vector3(0.78, 0.05, 0.60), col)
		"round", "dots":
			k.frustum(Vector3(0, -0.01, 0), 0.40, 0.38, 0.05, c[2] if f == "dots" else col, c[2] if f == "dots" else col, 24)
		"contour":
			for i: int in range(3):
				k.frustum(Vector3(0, -0.02 + i * 0.03, 0), 0.44 - i * 0.12, 0.43 - i * 0.12, 0.035, c[0].lerp(c[1], 0.3 + i * 0.3), c[0].lerp(c[1], 0.3 + i * 0.3), 24)
		"glow":
			k.box(Vector3(0, 0.0, 0), Vector3(0.82, 0.04, 0.5), c[0].lightened(0.06))
			for sz: float in [-0.25, 0.25]:
				k.tube([Vector3(-0.41, 0.03, sz), Vector3(0.41, 0.03, sz)], [0.02, 0.02], c[1], c[1], 5)
		"cells":
			for i: int in range(3):
				k.blob(Vector3([-0.24, 0.22, 0.0][i], 0.0, [-0.1, -0.14, 0.24][i]), Vector3(0.24, 0.07, 0.21), c[0], c[1], 0.12, 2.0, 12)


## 墙角花坛：一圈矮边，里面种这幅画的植物
static func _bed(k: MeshKit, id: String, c: Array[Color]) -> void:
	k.box(Vector3(0, 0.13, 0), Vector3(1.9, 0.26, 0.78), c[1].lerp(c[0], 0.25))
	k.box(Vector3(0, 0.27, 0), Vector3(1.98, 0.05, 0.86), c[1])
	k.box(Vector3(0, 0.285, 0), Vector3(1.72, 0.05, 0.60), Color("#5a4034") if id != "neon" else c[0])
	var n: Array[Color] = NatureSkin._cols(id)
	for i: int in range(5):
		var x: float = -0.68 + i * 0.34
		var r: float = 0.19 + 0.04 * (i % 2)
		if id in ["grid", "model"]:
			k.box(Vector3(x, 0.30 + r, 0), Vector3.ONE * r * 1.6, [n[2], n[3], n[4]][i % 3])
			continue
		k.blob(Vector3(x, 0.38 + r * 0.5, 0.03 * (i % 2)), Vector3(r, r * 0.95, r * 1.1), n[2], n[3], 0.14, 2.4, 10)
		for q: int in range(4):
			var a: float = q * 2.4 + i
			k.blob(Vector3(x + cos(a) * r * 0.7, 0.42 + r * 1.1, sin(a) * r * 0.7), Vector3.ONE * 0.05, n[4].darkened(0.06), n[4].lightened(0.1), 0.0, 1.0, 6)


## 现实街区平屋顶上的东西，原点在墙顶正中
static func roof_mesh(style: String, sz: Vector2) -> ArrayMesh:
	var key: String = "roof_%s_%s" % [style, sz]
	if _cache.has(key):
		return _cache[key]
	var k := MeshKit.new(hash(key))
	var w: float = sz.x * 0.5
	var d: float = sz.y * 0.5
	var cream := Color("#f4e8cf")
	var steel := Color("#aeb6be")
	match style:
		"flat_store", "canopy_gas", "flat_warehouse":
			# 女儿墙压顶，四角一颗圆石
			for sg: float in [-1.0, 1.0]:
				k.box(Vector3(0, 0.50, sg * (d + 0.30)), Vector3(sz.x + 0.9, 0.16, 0.34), cream)
				k.box(Vector3(sg * (w + 0.30), 0.50, 0), Vector3(0.34, 0.16, sz.y + 0.9), cream)
				for sx: float in [-1.0, 1.0]:
					k.box(Vector3(sx * (w + 0.30), 0.62, sg * (d + 0.30)), Vector3(0.55, 0.40, 0.55), cream.darkened(0.06))
		"library_classic", "school_multistory":
			pass
	if style == "flat_store": # 条纹雨篷
		var n: int = maxi(6, roundi(sz.x / 0.9))
		for i: int in range(n):
			var x: float = lerpf(-w, w, (i + 0.5) / n)
			var col: Color = Color("#e0573c") if i % 2 == 0 else cream
			k.box(Vector3(x, -0.12, d + 0.78), Vector3(sz.x / n, 0.06, 1.15), col, Basis(Vector3.RIGHT, 0.42))
			k.frustum(Vector3(x, -0.50, d + 1.27), sz.x / n * 0.5, sz.x / n * 0.5, 0.16, col, col, 10)
	if style == "canopy_gas": # 顶板接缝和一排灯罩
		for i: int in range(5):
			k.box(Vector3(lerpf(-w, w, (i + 0.5) / 5.0), 0.52, 0), Vector3(0.10, 0.05, sz.y), steel)
		for sx: float in [-0.62, 0.62]:
			k.box(Vector3(sx * w, 0.62, -d * 0.35), Vector3(1.7, 0.34, 1.3), Color("#e0573c"))
			k.box(Vector3(sx * w, 0.82, -d * 0.35), Vector3(1.4, 0.08, 1.0), Color("#8fb7c9"))
	if style == "flat_warehouse": # 天窗带和转动风帽
		for i: int in range(3):
			var x: float = lerpf(-w, w, (i + 1.0) / 4.0)
			k.box(Vector3(x, 0.66, d * 0.12), Vector3(1.5, 0.22, sz.y * 0.42), cream)
			k.box(Vector3(x, 0.80, d * 0.12), Vector3(1.24, 0.08, sz.y * 0.38), Color("#8fc4d6"))
			k.frustum(Vector3(x + 1.6, 0.55, -d * 0.55), 0.26, 0.26, 0.32, steel, steel, 14)
			k.blob(Vector3(x + 1.6, 1.02, -d * 0.55), Vector3(0.42, 0.30, 0.42), steel.darkened(0.15), steel.lightened(0.2), 0.0, 1.0, 14)
	if style in ["flat_store", "library_classic", "flat_warehouse"]: # 屋顶花箱
		var y: float = 0.32 if style != "flat_warehouse" else 0.55
		for sx: float in [-0.72, 0.66]:
			var at := Vector3(sx * w, y, d * 0.62)
			k.box(at + Vector3(0, 0.16, 0), Vector3(2.0, 0.32, 0.72), Color("#a8683c"))
			k.box(at + Vector3(0, 0.33, 0), Vector3(1.8, 0.06, 0.54), Color("#5a4034"))
			for i: int in range(5):
				var p: Vector3 = at + Vector3(-0.72 + i * 0.36, 0.46, 0)
				k.blob(p, Vector3(0.25, 0.24, 0.27), Color("#4f8f3c"), Color("#8cc850"), 0.14, 2.4, 10)
				k.blob(p + Vector3(0.05, 0.22, 0.10), Vector3.ONE * 0.08, [Color("#ff8fb0"), Color("#ffd84a"), Color("#ffffff")][i % 3], Color.WHITE, 0.0, 1.0, 6)
	_cache[key] = k.commit()
	return _cache[key]


# ───── 摆放 ─────

## 围栏顺着人行道外沿一段一段地立，门口和拐角留空；路口立灯。返回给布局用的道具
static func outline(o: Rect2, rects: Array[Rect2], doors: Array[Vector2], paths: Array[Vector4], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Rect2 = o.grow(2.35) # 人行道外沿
	var T := BreakableMaterials.Type
	for side: int in range(4):
		var horiz: bool = side < 2
		var from: float = (r.position.x if horiz else r.position.y) + 2.0
		var to: float = (r.end.x if horiz else r.end.y) - 2.0
		var fix: float = [r.position.y, r.end.y, r.position.x, r.end.x][side]
		var t: float = from
		while t < to - 2.2:
			var run: int = rng.randi_range(2, 4)
			for i: int in range(run):
				var p := Vector2(t + 1.1, fix) if horiz else Vector2(fix, t + 1.1)
				t += 2.24
				if t > to:
					break
				var ok: bool = true
				for b: Rect2 in rects:
					if b.grow(0.5).has_point(p):
						ok = false
				for d: Vector4 in paths: # 不横在门前小路上
					var q := Vector2(d.x, d.y)
					var n: float = clampf((p - q).dot(Vector2(d.z, d.w)), 0.0, 12.5)
					if p.distance_to(q + Vector2(d.z, d.w) * n) < 1.75:
						ok = false
				for d: Vector2 in doors:
					if absf((d.x if horiz else d.y) - (p.x if horiz else p.y)) < 2.6 and absf((d.y if horiz else d.x) - fix) < 16.0:
						ok = false
				if ok:
					out.append({"type": T.FENCE, "pos": p, "ground_y": 0.0, "rot_y": 0.0 if horiz else PI * 0.5})
			t += rng.randf_range(2.6, 5.0)
	for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), Vector2(r.get_center().x + 6.0, r.position.y + 0.8), Vector2(r.get_center().x - 6.0, r.end.y - 0.8)]:
		out.append({"type": T.STREET_LAMP, "pos": c + (o.get_center() - c).normalized() * 0.9, "ground_y": 0.0, "rot_y": 0.0})
	return out


## 一栋楼通到室外的门，世界坐标 + 朝外的方向
static func doors_of(cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var off: Vector3 = cfg["offset"]
	for w: Dictionary in cfg["data"].get("walls", []):
		if not bool(w.get("is_outer", false)):
			continue
		var h: bool = String(w["orientation"]) == "horizontal"
		var dir: Vector3 = w.get("outward_dir", Vector3.ZERO)
		for op: Dictionary in w.get("openings", []):
			if String(op["kind"]) == "door":
				var p := Vector2(float(op["center"]), float(w["pos"])) if h else Vector2(float(w["pos"]), float(op["center"]))
				out.append({"pos": p + Vector2(off.x, off.z), "dir": Vector2(dir.x, dir.z), "wide": float(op.get("width", 1.5))})
	return out


## 门前铺石板到人行道，门两边放花坛；广场四角和环路加标线
static func dress(parent: Node3D, city: Dictionary, road_y: float, rng: RandomNumberGenerator) -> void:
	var id: String = String(city["world"])
	var ring: Rect2 = StageLayout.PLAZA.grow(StageLayout.ROAD_W + 2.0)
	var rects: Array[Rect2] = []
	rects.assign(city.get("building_rects", []))
	var stones: Array[Transform3D] = []
	var lift: float = 0.0 if id == "real" else 0.085
	var beds: Array[Transform3D] = []
	for cfg: Dictionary in city.get("buildings", []):
		var done: bool = false
		for d: Dictionary in doors_of(cfg):
			var p: Vector2 = d["pos"]
			var dir: Vector2 = d["dir"]
			if dir.length() < 0.5:
				continue
			var ang: float = atan2(dir.x, dir.y)
			var steps: int = 0
			var q: Vector2 = p + dir * 0.75
			# 一直铺到人行道；背对马路的门只铺三块
			while steps < 14 and not ring.has_point(q) and absf(q.x) < StageLayout.HALF_W - 1.0 and absf(q.y) < StageLayout.HALF_D - 1.0:
				if not StreetDressing._free(q, rects, 0.1):
					break
				var sway: Vector2 = Vector2(-dir.y, dir.x) * sin(steps * 1.1) * 0.12
				stones.append(Transform3D(Basis(Vector3.UP, ang + rng.randf_range(-0.12, 0.12)), Vector3(q.x + sway.x, lift, q.y + sway.y)))
				q += dir * 0.86
				steps += 1
				if steps >= 3 and dir.dot(-q.normalized()) < 0.2:
					break
			if not done and dir.y > 0.5: # 朝镜头的门两边放花坛
				done = true
				for sg: float in [-1.0, 1.0]:
					var b: Vector2 = p + dir * 0.62 + Vector2(sg * (float(d["wide"]) * 0.5 + 1.35), 0.0)
					if StreetDressing._free(b, rects, 0.05):
						beds.append(Transform3D(Basis(Vector3.UP, ang), Vector3(b.x, 0.0, b.y)))
	var mat: StandardMaterial3D = MeshKit.material(id == "neon")
	StreetDressing._batch(parent, "PathStones", mesh_of(id, "stone"), mat, stones)
	StreetDressing._batch(parent, "FlowerBeds", mesh_of(id, "bed"), mat, beds, [], true)
	# 四条路中间各一道斑马线
	var lines: Array[Transform3D] = []
	var pz: Rect2 = StageLayout.PLAZA
	for s: float in [-1.0, 1.0]:
		for i: int in range(6):
			var t: float = 0.95 + i * 1.02
			lines.append(Transform3D(Basis.from_scale(Vector3(2.6, 1.0, 0.52)), Vector3(9.0 * s, road_y + 0.012, s * (pz.end.y + t))))
			lines.append(Transform3D(Basis.from_scale(Vector3(0.52, 1.0, 2.6)), Vector3(s * (pz.end.x + t), road_y + 0.012, -4.0 * s)))
	var unit := PlaneMesh.new()
	unit.size = Vector2.ONE
	var lm := StandardMaterial3D.new()
	lm.albedo_color = WorldDefs.get_def(id)["lane"]
	lm.roughness = 0.9
	if not id in ["ink", "star", "monet", "ukiyo", "grid"]: # 路是河或者画上去的，不刷线
		StreetDressing._batch(parent, "Crosswalks", unit, lm, lines)

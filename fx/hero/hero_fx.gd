class_name HeroFx
extends RefCounted
## 主角特效的零件库：光凝成的巨掌、拳头、龙、火鸟，冲击环、声浪、拖尾、光针、落石。
## 只有一套画法（fx/hero/light.gdshaderinc）：漫画的分层平涂加墨线。颜色是主角自己的（PAL / GRAD），
## 哪个世界都压不住；跟着世界变的只有边缘质感。放出去的都自己播完自己删。

const BODY: Shader = preload("res://fx/hero/light_body.gdshader")
const RING: Shader = preload("res://fx/hero/light_ring.gdshader")
const TRAIL: Shader = preload("res://fx/hero/light_trail.gdshader")
const FIRE: Shader = preload("res://fx/hero/light_fire.gdshader")
## 漫画原画披在模型上的实体：[模型, 翅膀幅度, 尾巴甩多大, 从哪开始甩, 背光边]
const PAINT: Shader = preload("res://fx/hero/light_paint.gdshader")
const PAINTED := {
	"palm": ["palm_p", 0.0, 0.10, 0.42, "#ffb36b"], "fist": ["fist_p", 0.0, 0.12, 0.30, "#ffb36b"],
	"bird": ["bird_p", 0.55, 0.14, 0.35, "#ffb36b"], "dragon": ["dragon_p", 0.0, 0.17, 0.12, "#8fd6c4"],
	"lion": ["lion_p", 0.0, 0.0, 9.0, "#ffcf7a"], # 耄耋身后的狮子
}
# 从外到里：墨线 深 主 次 亮 芯。配色规矩：一个主色占六成，相近色三成，对比色最多一成而且压暗。
# 全套共用主角自己的红、金、黑，冷色只留给风和冲刺
const PAL := {
	"fire": ["#210a10", "#7d1524", "#d8321c", "#f47a1a", "#ffc53a", "#fff4cf"],
	"gold": ["#2b1408", "#9a4212", "#e08a16", "#f7b52a", "#ffdf7a", "#fffbe6"],
	"jade": ["#071c22", "#13505a", "#1f8a80", "#56b89a", "#b9e3bd", "#f7fbe8"],
	"storm": ["#0d1626", "#20436e", "#3b7fb0", "#7dbfd6", "#cdeaf0", "#ffffff"],
	"cat": ["#1a0609", "#5a101c", "#b01e2a", "#dd5636", "#f2b27c", "#fff1da"], # 耄耋：比主角的火更暗更血
	"dust": ["#3a322c", "#6e6258", "#a89a8a", "#cfc3b0", "#e8dfcf", "#fbf7ee"], # 尘土：不抢戏
	"dusk": ["#1a0a18", "#4d1836", "#a82a48", "#e0665a", "#f8c3a2", "#fffaf0"],
}
# 实体的底色，沿身体六段：[颜色, 轴, 从, 到, 边界多抖, 角/指甲, 眼, 背光边]
const GRAD := {
	"palm": [["#ffd75a", "#f8b832", "#ec931f", "#d2581c", "#a82a20", "#4a1628"], Vector3.BACK, -0.60, 0.86, 0.55, "#fff3b8", "#ffffff", "#ff5fa8"],
	"fist": [["#ffcf4a", "#f7a828", "#e87a1c", "#c93a1e", "#8a1c26", "#3a1530"], Vector3.BACK, -0.26, 0.80, 0.8, "#fff3b8", "#ffffff", "#ff5fa8"],
	"falcon_body": [["#ffd42a", "#ff8a10", "#ef2f1c", "#d0146a", "#6a2ad8", "#1fb6ff"], Vector3.BACK, -0.46, 0.85, 0.5, "", "#e8fbff", "#38d6ff"],
	"falcon_wing": [["#ffd42a", "#ff9410", "#f2361c", "#d0146a", "#6a2ad8", "#1fb6ff"], Vector3(0.35, 0.0, 1.0), -0.12, 0.66, 0.5, "", "#e8fbff", "#38d6ff"],
	"dragon_top": [["#8ff7c0", "#23cfa8", "#0e8fb5", "#d3143c", "#ff6a14", "#ffd21f"], Vector3.BACK, -0.62, 0.98, 0.7, "#ffc21f", "#fff6a0", "#ff5fa8"],
	"dragon_jaw": [["#8ff7c0", "#23cfa8", "#0e8fb5", "#0e8fb5", "#ff6a14", "#ffd21f"], Vector3.BACK, -0.62, 0.98, 0.3, "#ff3b2e", "#fff6a0", "#ff5fa8"],
}
const CRISP: PackedStringArray = ["pop", "ink", "grid", "ukiyo", "riso", "topo", "op", "model", "comic", "star", "infra"]
# 砸地崩出来的石头什么颜色，跟着地面走
const STONE := {
	"real": ["#8f8b86", "#b4afa8", "#6d6964"], "onebit": ["#f4ecd6", "#12161a", "#f4ecd6"], "chalk": ["#e9f0e6", "#9fb8a8", "#ffffff"], "neon": ["#2b2540", "#453a66", "#5fd8ef"],
	"ukiyo": ["#efe4cc", "#9fb4c0", "#2f618f"], "star": ["#2f4f86", "#6f97cc", "#f0c860"], "monet": ["#a9c0b0", "#d6c4d4", "#8fa7c0"], "comic": ["#3a2a5c", "#7a35ff", "#ffe95a"],
	"grid": ["#f2efe6", "#141414", "#e2231a"], "pop": ["#ffffff", "#2ab7f0", "#fff200"], "crayon": ["#ffffff", "#2f7ff0", "#ffb23d"],
}

static var _mesh: Dictionary = {}


static func world() -> String:
	return StageRun.skin() if StageRun.active else "real"


static func mode() -> int:
	var w: String = world()
	return 2 if w == "onebit" else (3 if w == "chalk" or w == "crayon" else (1 if CRISP.has(w) else 0))


static func stone() -> Array:
	var out: Array = []
	for h: String in STONE.get(world(), STONE["real"]):
		out.append(Color(h))
	return out


static var _pal: Dictionary = {}


static func colors(list: Array) -> PackedColorArray:
	var out := PackedColorArray()
	for h: String in list:
		out.append(Color(h))
	return out


## 色板。pal 可以写名字，也可以沿用老写法 false = 火 true = 金
static func pal(which: Variant = "fire") -> PackedColorArray:
	var n: String = which if which is String else ("gold" if bool(which) else "fire")
	if not _pal.has(n):
		_pal[n] = colors(PAL[n])
	return _pal[n]


## [主色, 亮色]
static func cols(which: Variant = "fire") -> Array[Color]:
	var c: PackedColorArray = pal(which)
	return [c[2], c[4]]


static func mat(sh: Shader, prio: int = 5, which: Variant = "fire") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = prio
	m.set_shader_parameter("pal", pal(which))
	m.set_shader_parameter("mode", mode())
	m.set_shader_parameter("seed", randf() * 40.0)
	return m


static func node(parent: Node3D, mesh: Mesh, m: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func param(mi: MeshInstance3D, key: String, v: Variant) -> void:
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(key, v)
	if m.next_pass != null and key in INK_KEYS:
		(m.next_pass as ShaderMaterial).set_shader_parameter(key, v)


static func glb(n: String) -> Mesh:
	if not _mesh.has(n):
		var root: Node = (load("res://fx/hero/%s.glb" % n) as PackedScene).instantiate()
		_mesh[n] = (root as MeshInstance3D).mesh if root is MeshInstance3D else (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _mesh[n]


## 朝 dir 飞的朝向（模型的前方是 -Z）
static func facing(dir: Vector3, roll: float = 0.0) -> Basis:
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var up: Vector3 = Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK
	return Basis.looking_at(d, up) * Basis(Vector3.BACK, roll)


# ---- 冲击 ----

## 落地冲击：贴地的环往外推，加一圈立起来的气浪。最外圈就是真正打得到的地方
static func shock(parent: Node3D, at: Vector3, radius: float, sec: float = 0.5, height: float = 1.6, gold: Variant = "fire") -> void:
	if parent == null:
		return
	ring(parent, at, radius, Vector3.RIGHT, 3.2, sec, 0.0, 0.42, 0.07, gold)
	if height <= 0.0:
		return
	if not _mesh.has("crown"):
		_mesh["crown"] = _band(48, 1.0, 1.28)
	var c: MeshInstance3D = node(parent, _mesh["crown"], mat(RING, 6, gold))
	c.global_position = at + Vector3(0.0, 0.03, 0.0)
	param(c, "kind", 1)
	param(c, "cells", float(clampi(roundi(radius * 3.4), 9, 20)))
	_run(c, sec * 0.85, func(p: float) -> void:
		var r: float = radius * lerpf(0.22, 0.80, _out(p))
		c.scale = Vector3(r, height, r))


## 立起来的一圈火苗，自己管大小和进度
static func crown(parent: Node3D, radius: float, which: Variant = "fire") -> MeshInstance3D:
	if not _mesh.has("crown"):
		_mesh["crown"] = _band(48, 1.0, 1.28)
	var c: MeshInstance3D = node(parent, _mesh["crown"], mat(RING, 6, which))
	param(c, "kind", 1)
	param(c, "cells", float(clampi(roundi(radius * 3.4), 9, 26)))
	return c


## 贴地推出去的一道环；half < 3.15 时只画朝 dir 的扇形
static func ring(parent: Node3D, at: Vector3, radius: float, dir: Vector3, half: float, sec: float = 0.5, delay: float = 0.0, thick: float = 0.36, lift: float = 0.07, gold: Variant = "fire") -> void:
	if parent == null:
		return
	if not _mesh.has("plane"):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_mesh["plane"] = pm
	var mi: MeshInstance3D = node(parent, _mesh["plane"], mat(RING, 4, gold))
	mi.global_position = at + Vector3(0.0, lift, 0.0)
	mi.rotation.y = atan2(-dir.z, dir.x)
	param(mi, "half_angle", half)
	param(mi, "thick", thick)
	_run(mi, sec, func(p: float) -> void:
		var r: float = radius * lerpf(0.16, 1.0, _out(p))
		mi.scale = Vector3(r, 1.0, r), delay)


## 一层声浪：弧形的墙，边推边散
static func shell(parent: Node3D, at: Vector3, reach: float, dir: Vector3, half: float, height: float, sec: float, delay: float, which: Variant = "jade") -> void:
	if parent == null:
		return
	var full: bool = half > 3.0
	var key: String = "shell%d" % roundi(half * 100.0)
	if not _mesh.has(key):
		_mesh[key] = _shell_mesh(PI if full else half * 1.06)
	var mi: MeshInstance3D = node(parent, _mesh[key], mat(RING, 6, which))
	mi.global_position = at
	mi.rotation.y = atan2(-dir.x, -dir.z)
	param(mi, "kind", 2)
	param(mi, "half_angle", 3.2 if full else half)
	_run(mi, sec, func(p: float) -> void:
		var r: float = reach * lerpf(0.22, 1.0, 1.0 - pow(1.0 - p, 1.7))
		mi.scale = Vector3(r, height * lerpf(0.5, 1.0, minf(p * 2.0, 1.0)), r), delay)


## 贴地的一片：kind 4 烧着的扇面（往外流），5 烧着的一滩。自己不会完，谁放谁删
static func patch(parent: Node3D, kind: int, radius: float, half: float, which: Variant = "fire") -> MeshInstance3D:
	if not _mesh.has("plane"):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_mesh["plane"] = pm
	var mi: MeshInstance3D = node(parent, _mesh["plane"], mat(RING, 3, which))
	param(mi, "kind", kind)
	param(mi, "half_angle", half)
	mi.scale = Vector3(radius, 1.0, radius)
	return mi


## 地上的落点影子：跟着招式走，自己删
static func spot(parent: Node3D, at: Vector3, radius: float, which: Variant = "fire") -> MeshInstance3D:
	if not _mesh.has("plane"):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_mesh["plane"] = pm
	var mi: MeshInstance3D = node(parent, _mesh["plane"], mat(RING, 2, which))
	param(mi, "kind", 3)
	mi.global_position = at + Vector3(0.0, 0.05, 0.0)
	mi.scale = Vector3(radius, 1.0, radius)
	return mi


static func _out(p: float) -> float: # 先快后慢，停下来的大小看得清
	return 1.0 - pow(1.0 - p, 3.2)


static func _run(mi: MeshInstance3D, sec: float, f: Callable, delay: float = 0.0) -> void:
	mi.visible = false
	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(func(p: float) -> void:
		mi.visible = true
		param(mi, "progress", p)
		f.call(p), 0.0, 1.0, sec)
	tw.tween_callback(mi.queue_free)


static func _band(segs: int, r0: float, r1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		for c: Array in [[0, 0], [1, 0], [1, 1], [1, 1], [0, 1], [0, 0]]:
			var u: float = float(i + int(c[0])) / float(segs)
			var top: float = float(c[1])
			var r: float = lerpf(r0, r1, top)
			st.set_uv(Vector2(u, 1.0 - top))
			st.add_vertex(Vector3(cos(u * TAU) * r, top, sin(u * TAU) * r))
	return st.commit()


static func _shell_mesh(half: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 28
	var rows: int = 6
	for i: int in range(segs):
		for j: int in range(rows):
			for c: Array in [[0, 0], [1, 0], [1, 1], [1, 1], [0, 1], [0, 0]]:
				var u: float = float(i + int(c[0])) / float(segs)
				var v: float = float(j + int(c[1])) / float(rows)
				var a: float = lerpf(-half, half, u)
				var r: float = 0.86 + 0.14 * sin(v * PI * 0.62) # 往外鼓
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(sin(a) * r, v, -cos(a) * r))
	return st.commit()


# ---- 光针：蓄力往里收 / 命中往外炸 ----

## out = true 往外炸，false 往里收。dir 非零时只朝那边（spread 弧度）
static func needles(parent: Node3D, at: Vector3, n: int, r0: float, r1: float, width: float, sec: float, out: bool = true, dir: Vector3 = Vector3.ZERO, spread: float = 0.6, gold: Variant = "fire", flat: float = 0.35) -> void:
	if parent == null:
		return
	if not _mesh.has("needle"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_mesh["needle"] = q
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh["needle"]
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m: ShaderMaterial = mat(TRAIL, 7, gold)
	m.set_shader_parameter("needle", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -r1 * 2.0, Vector3.ONE * r1 * 4.0)
	parent.add_child(mi)
	mi.global_position = at
	var cam: Camera3D = mi.get_viewport().get_camera_3d()
	var view: Vector3 = cam.global_basis.z if cam != null else Vector3(0.0, 0.85, 0.53)
	var ds: Array[Vector3] = []
	var k: PackedFloat32Array = []
	for i: int in range(n):
		var d: Vector3
		if dir.length_squared() > 0.001:
			var a: float = lerpf(-spread, spread, (i + randf()) / n)
			d = (dir.normalized().rotated(Vector3.UP, a) + Vector3.UP * randf_range(-0.05, flat)).normalized()
		else:
			var a2: float = TAU * (i + randf() * 0.7) / n
			d = Vector3(cos(a2), randf_range(0.0, flat), sin(a2)).normalized()
		ds.append(d)
		k.append(randf_range(0.55, 1.0))
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(p: float) -> void:
		for i: int in range(n):
			var head: float
			var tail: float
			if out:
				head = lerpf(r0, r1 * k[i], _out(p))
				tail = lerpf(r0, r1 * k[i], pow(p, 1.6))
			else:
				head = lerpf(r1 * k[i], r0, pow(clampf(p * 1.25 - (1.0 - k[i]) * 0.5, 0.0, 1.0), 1.7))
				tail = minf(head + (r1 - r0) * 0.42 * k[i], r1)
			var ln: float = maxf(absf(head - tail), 0.02)
			var x: Vector3 = ds[i] if out else -ds[i]
			var y: Vector3 = view.cross(x).normalized()
			mm.set_instance_transform(i, Transform3D(Basis(x * ln, y * width * k[i], view), ds[i] * (head + tail) * 0.5))
			mm.set_instance_color(i, Color(1, 1, 1, (1.0 - p * p) if out else sin(clampf(p, 0.05, 1.0) * PI * 0.9))), 0.0, 1.0, sec)
	tw.tween_callback(mi.queue_free)


## 砸起来的石头和石板，颜色跟地面
static func rubble(parent: Node3D, at: Vector3, radius: float, power: float = 1.0, plates: bool = true) -> void:
	var c: Array = []
	for k: Color in stone(): # 石头要退到火后面去：压暗、去色，只留一点世界的味道
		c.append(Color.from_hsv(k.h, k.s * 0.38, 0.22 + k.v * 0.42))
	ChunkBurst.burst(parent, at, clampi(roundi(9.0 * power + radius), 6, 20), c, 0.34 + 0.10 * power, 4.0 + radius * 0.8, 6.0 + 2.5 * power, radius * 0.35, 0.85)
	if plates:
		ChunkBurst.slabs(parent, at, radius, c, 0.55 * power, 0.42)


# ---- 拖尾 ----

static func trail(parent: Node3D, gold: Variant = "fire", prio: int = 5) -> MeshInstance3D:
	if not _mesh.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_mesh["quad"] = q
	return node(parent, _mesh["quad"], mat(TRAIL, prio, gold))


static func place_trail(mi: MeshInstance3D, head: Vector3, dir: Vector3, length: float, width: float) -> void:
	var cam: Camera3D = mi.get_viewport().get_camera_3d() if mi.is_inside_tree() else null
	var back: Vector3 = cam.global_basis.z if cam != null else Vector3(0.0, 0.85, 0.53)
	var x: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT
	var y: Vector3 = back.cross(x).normalized()
	mi.global_transform = Transform3D(Basis(x * length, y * width, x.cross(y)), head - x * length * 0.5)
	param(mi, "len", length)


static func fade_trail(mi: MeshInstance3D, sec: float = 0.25) -> void:
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(v: float) -> void: param(mi, "life", v), 1.0, 0.0, sec)
	tw.tween_callback(mi.queue_free)


# ---- 光凝成的东西 ----

## palm / fist / falcon_body / falcon_wing / dragon_top / dragon_jaw
const INK: Shader = preload("res://fx/hero/light_ink.gdshader")
const INK_KEYS: Array[String] = ["alpha", "dissolve", "tail_from", "tail_to", "hot", "flap", "flap_t", "wave", "wave_from", "curl", "jaw", "jaw_at", "jaw_line", "jaw_low", "tail_down", "window"]


static func body(parent: Node3D, n: String, gold: Variant = "fire", prio: int = 7) -> MeshInstance3D:
	var pt: bool = PAINTED.has(n)
	var m: ShaderMaterial = mat(PAINT if pt else BODY, prio, gold)
	var k: ShaderMaterial = mat(INK, prio, gold)
	k.set_shader_parameter("seed", m.get_shader_parameter("seed"))
	m.next_pass = k
	if pt:
		var q: Array = PAINTED[n]
		var ms: Mesh = glb(q[0])
		m.set_shader_parameter("tex", (ms.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		m.set_shader_parameter("cool", Color(String(q[4])))
		var pi: MeshInstance3D = node(parent, ms, m)
		param(pi, "flap", q[1])
		param(pi, "wave", q[2])
		param(pi, "wave_from", q[3])
		if n == "lion":
			param(pi, "window", 0.0)
		return pi
	var g: Array = GRAD[n]
	m.set_shader_parameter("grad", colors(g[0]))
	m.set_shader_parameter("axis", g[1])
	m.set_shader_parameter("g_from", g[2])
	m.set_shader_parameter("g_to", g[3])
	m.set_shader_parameter("wob", g[4])
	m.set_shader_parameter("horny", 0.0 if String(g[5]).is_empty() else 1.0)
	m.set_shader_parameter("horn", Color(String(g[5])) if not String(g[5]).is_empty() else Color.WHITE)
	m.set_shader_parameter("eye", Color(String(g[6])))
	m.set_shader_parameter("cool", Color(String(g[7])))
	return node(parent, glb(n), m)


## 火鸟：朝 -Z。翅膀在着色器里扇，翅尖比翅根慢半拍
class Bird extends Node3D:
	var mesh: MeshInstance3D
	var _t: float = randf() * 6.0
	var rate: float = 15.0

	static func make(parent: Node3D, gold: Variant = "fire") -> Bird:
		var b := Bird.new()
		parent.add_child(b)
		b.mesh = HeroFx.body(b, "bird", gold, 8)
		return b

	func _process(delta: float) -> void:
		_t += delta * rate
		setp("flap_t", floorf(_t * 1.4) / 1.4)

	func setp(key: String, v: Variant) -> void:
		HeroFx.param(mesh, key, v)


## 龙头：侧面画得最好看，所以永远把侧面转给镜头，朝哪边吼就往哪边伸。原点在脖子，朝 -Z
class Dragon extends Node3D:
	var mesh: MeshInstance3D

	static func make(parent: Node3D) -> Dragon:
		var d := Dragon.new()
		parent.add_child(d)
		d.mesh = HeroFx.body(d, "dragon", "fire", 8)
		HeroFx.param(d.mesh, "tail_down", 1.0)
		HeroFx.param(d.mesh, "tail_from", 0.62)
		HeroFx.param(d.mesh, "tail_to", 1.30)
		HeroFx.param(d.mesh, "jaw_low", DRAGON_NECK)
		HeroFx.param(d.mesh, "jaw_at", DRAGON_JAW)
		HeroFx.param(d.mesh, "jaw_line", DRAGON_LINE)
		return d

	func open(k: float) -> void: # 0 闭 1 张满
		HeroFx.param(mesh, "jaw", 0.62 * (1.0 - k))

	func setp(key: String, v: Variant) -> void:
		HeroFx.param(mesh, key, v)


const DRAGON_JAW := Vector3(0.0, 0.054, -0.10)
const DRAGON_LINE := Vector2(0.237, 0.074)
const DRAGON_NECK := Vector2(0.539, -0.271)


# ---- 漫画火苗 ----

## 一群火苗：从 src 的表面冒出来，往 rise 飘，烧完自己没。src 没了、火也灭了就自己删
class Flames extends MultiMeshInstance3D:
	var src: MeshInstance3D = null
	var hold: Node = null # 没有实体时，谁还在就不算完
	var pts: PackedVector3Array
	var rate: float = 60.0
	var size: float = 0.8
	var life: float = 0.34
	var rise := Vector3(0.0, 2.2, 0.0)
	var stop: bool = false
	var _acc: float = 0.0
	var _ps: Array = []

	static func make(parent: Node3D, n: int = 40, which: Variant = "fire", prio: int = 6) -> Flames:
		var f := Flames.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		q.center_offset = Vector3(0.0, 0.42, 0.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = n
		mm.visible_instance_count = 0
		f.multimesh = mm
		f.material_override = HeroFx.mat(HeroFx.FIRE, prio, which)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
		f.top_level = true
		parent.add_child(f)
		f.global_transform = Transform3D.IDENTITY
		return f

	## 贴着一个实体冒火；z_min 只从模型后半截冒（鬃毛、手腕）
	func follow(mi: MeshInstance3D, n: String, p_rate: float, p_size: float, p_life: float, z_min: float = -9.0) -> Flames:
		src = mi
		rate = p_rate
		size = p_size
		life = p_life
		pts = HeroFx.surface(n, z_min)
		return self

	## 裹着一颗球冒火
	func follow_ball(mi: MeshInstance3D, p_rate: float, p_size: float, p_life: float) -> Flames:
		src = mi
		rate = p_rate
		size = p_size / maxf(mi.scale.x, 0.01)
		life = p_life
		pts = PackedVector3Array([Vector3(0.3, 0.0, 0.0), Vector3(-0.3, 0.0, 0.0), Vector3(0.0, 0.2, 0.2), Vector3(0.0, 0.1, -0.2)])
		return self

	func add(at: Vector3, vel: Vector3, sz: float, sec: float) -> void:
		if _ps.size() >= multimesh.instance_count:
			_ps.pop_front()
		_ps.append([at, vel, sz * randf_range(0.75, 1.25), sec * randf_range(0.8, 1.2), 0.0, randf() * 20.0, 1.0 if randf() < 0.5 else -1.0])

	func _process(delta: float) -> void:
		var alive: bool = not stop and ((is_instance_valid(src) and src.is_inside_tree()) or (is_instance_valid(hold) and hold.is_inside_tree()))
		if alive and is_instance_valid(src) and src.is_visible_in_tree() and not pts.is_empty():
			var s0: float = src.global_basis.x.length() * size
			_acc += delta * rate
			while _acc >= 1.0:
				_acc -= 1.0
				add(src.global_transform * pts[randi() % pts.size()], rise + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8)), s0, life)
		var cam: Camera3D = get_viewport().get_camera_3d()
		var z: Vector3 = cam.global_basis.z if cam != null else Vector3.BACK
		var i: int = 0
		var keep: Array = []
		for q: Array in _ps:
			q[4] += delta
			var k: float = q[4] / q[3]
			if k >= 1.0:
				continue
			q[0] += (q[1] as Vector3) * delta
			keep.append(q)
			var y: Vector3 = (q[1] as Vector3) - z * z.dot(q[1])
			y = y.normalized() if y.length_squared() > 0.001 else Vector3.UP
			var s: float = q[2] * (0.45 + 0.75 * minf(k * 4.0, 1.0)) * (1.0 - 0.25 * k)
			multimesh.set_instance_transform(i, Transform3D(Basis(y.cross(z) * s * q[6], y * s * 1.25, z), q[0]))
			multimesh.set_instance_custom_data(i, Color(q[5], k, 0.0, 0.0))
			i += 1
		_ps = keep
		multimesh.visible_instance_count = i
		if not alive and i == 0:
			queue_free()


static var _pts: Dictionary = {}


## 模型表面的一把点（原点坐标系里），冒火用
static func surface(n: String, z_min: float = -9.0) -> PackedVector3Array:
	var key: String = "%s%.2f" % [n, z_min]
	if not _pts.has(key):
		var out := PackedVector3Array()
		var vs: PackedVector3Array = glb(String(PAINTED[n][0]) if PAINTED.has(n) else n).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i: int in range(0, vs.size(), 5):
			if vs[i].z >= z_min:
				out.append(vs[i])
		_pts[key] = out
	return _pts[key]


## 原地炸开一把火苗，往外往上窜
static func blaze(parent: Node3D, at: Vector3, n: int, radius: float, size: float, sec: float = 0.42, dir: Vector3 = Vector3.ZERO, which: Variant = "fire") -> void:
	if parent == null:
		return
	var f: Flames = Flames.make(parent, n, which, 7)
	for i: int in range(n):
		var a: float = TAU * (float(i) + randf()) / float(n)
		var d := Vector3(cos(a), 0.0, sin(a))
		if dir.length_squared() > 0.001:
			d = dir.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
		f.add(at + d * radius * randf_range(0.25, 0.75), d * radius * randf_range(1.0, 2.2) + Vector3.UP * randf_range(1.5, 4.0), size, sec)


# ---- 地面痕迹 ----

const CRACK: Texture2D = preload("res://fx/hero/crack.png")
const PALM_PRINT: Texture2D = preload("res://fx/hero/palm_print.png")


## 贴地的一张印子，待一会儿自己淡掉。关卡里一律短留，地面不堆花纹
static func decal(parent: Node3D, at: Vector3, tex: Texture2D, size: float, col: Color, sec: float, alpha: float = 0.9, lift: float = 0.024, yaw: float = 0.0) -> void:
	if parent == null:
		return
	var life: float = minf(sec, 1.5) if StageRun.active else sec
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(col, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, at.y + lift, at.z)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * 0.55
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.07)
	tw.tween_interval(maxf(life - 0.45, 0.05))
	tw.tween_property(m, "albedo_color:a", 0.0, 0.38)
	tw.tween_callback(mi.queue_free)


static func ink() -> Color:
	return Color(String(HitFeel.style()[3]))


static func crack(parent: Node3D, at: Vector3, radius: float, sec: float = 6.0) -> void:
	decal(parent, at, CRACK, radius * 2.0, ink(), sec, 0.9, 0.022, randf() * TAU)


## 小砸一下：环 + 裂缝 + 几块碎石。锤子、落地、自动武器都用它
static func thud(parent: Node3D, at: Vector3, radius: float, gold: Variant = "fire") -> void:
	if parent == null:
		return
	ring(parent, at, radius * 1.05, Vector3.RIGHT, 3.2, 0.36, 0.0, 0.30, 0.06, gold)
	crack(parent, at, radius * 0.72, 1.1)
	if radius >= 2.0:
		ChunkBurst.burst(parent, at, 6, stone(), 0.24, 3.0 + radius, 5.5, radius * 0.25, 0.6)


# ---- 冲刺 ----

## 冲刺时身后拉出来的一道风，停下就散
class Dash extends Node:
	var who: Node3D
	var from: Vector3
	var dir: Vector3
	var tr: MeshInstance3D
	var t: float = 0.0
	var reach: float = 0.3

	func _process(delta: float) -> void:
		t += delta
		if not is_instance_valid(who) or not is_instance_valid(tr):
			queue_free()
			return
		var head: Vector3 = who.global_position + Vector3(0.0, 0.75, 0.0)
		reach = maxf(reach, minf(Vector2(head.x - from.x, head.z - from.z).length() + 0.5, 4.6))
		HeroFx.place_trail(tr, head - dir * 0.15, dir, reach, 1.45)
		if t > 0.5 or (t > 0.05 and not bool(who.call("is_dashing"))):
			HeroFx.fade_trail(tr, 0.16)
			queue_free()


static func dash(parent: Node3D, who: Node3D, dir: Vector3) -> void:
	if parent == null:
		return
	var d := Dash.new()
	d.who = who
	d.from = who.global_position
	d.dir = dir.normalized()
	d.tr = trail(parent, "storm", 3)
	param(d.tr, "soft", 0.88)
	parent.add_child(d)
	d._process(0.0)


# ---- 成套动作 ----

## 一个大家伙砸过来打在 at 上：很快冲到 → 烧白停一瞬 → 散光
static func strike(parent: Node3D, n: String, at: Vector3, dir: Vector3, size: float, back: float) -> void:
	if parent == null:
		return
	var mi: MeshInstance3D = body(parent, n)
	param(mi, "tail_from", 0.62)
	param(mi, "tail_to", 1.30)
	var fl: Flames = Flames.make(parent, 50).follow(mi, n, 130.0, 0.42, 0.30, 0.0)
	fl.rise = Vector3.UP * 2.0 - dir * 3.0
	var b: Basis = facing(dir)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		var go: float = pow(clampf(t / 0.09, 0.0, 1.0), 1.6)
		var over: float = clampf((t - 0.09) / 0.36, 0.0, 1.0)
		mi.global_transform = Transform3D(b.scaled_local(Vector3.ONE * size * lerpf(0.6, 1.0, go)), at - dir * lerpf(back, 0.0, go) + dir * 0.7 * _out(over))
		param(mi, "hot", clampf(1.0 - over * 4.0, 0.0, 1.0) * 0.8 * go)
		var st: float = 0.55 * sin(go * PI) # 冲过来拉长，撞上压扁再弹回
		var sq: float = exp(-over * 6.0) * cos(over * 14.0) * (1.0 if go >= 1.0 else 0.0)
		mi.scale *= Vector3(1.0 - 0.25 * st + 0.16 * sq, 1.0 - 0.25 * st + 0.16 * sq, 1.0 + st - 0.26 * sq)
		param(mi, "dissolve", clampf(over * 1.7 - 0.7, 0.0, 1.0)), 0.0, 0.45, 0.45)
	tw.tween_callback(mi.queue_free)


## 把侧面转给镜头：朝向按屏幕上的方向算，头永远不倒着，再稍微偏一点露出立体感
static func profile(cam: Camera3D, dir: Vector3, turn: float = 0.24) -> Basis:
	if cam == null:
		return Basis.looking_at(dir, Vector3.UP)
	var c: Basis = cam.global_basis
	var w: Vector3 = (c.x * dir.dot(c.x) + c.y * dir.dot(c.y)).normalized()
	var s: float = 1.0 if dir.dot(c.x) >= -0.01 else -1.0
	var x: Vector3 = c.z * s
	return Basis(x, (-w).cross(x), -w) * Basis(Vector3.UP, -turn * s)


## 龙从主角身后探出来，张嘴吼，散掉。spin = 绕一圈
static func roar_dragon(parent: Node3D, at: Vector3, dir: Vector3, hold: float, spin: bool) -> void:
	if parent == null:
		return
	var d: Dragon = Dragon.make(parent)
	var total: float = 0.12 + hold + 0.24
	var fl: Flames = Flames.make(parent, 60).follow(d.mesh, "dragon", 90.0, 0.34, 0.30, 0.45) # 烧着的鬃毛
	fl.rise = Vector3.UP * 2.6 - dir * 1.5
	var tw: Tween = d.create_tween()
	tw.tween_method(func(t: float) -> void:
		var rear: float = clampf(t / 0.09, 0.0, 1.0) # 后仰蓄力
		var go: float = _out(clampf((t - 0.07) / 0.13, 0.0, 1.0)) # 扑出去
		var gone: float = clampf((t - 0.12 - hold) / 0.24, 0.0, 1.0)
		var bite: float = clampf((t - hold - 0.02) / 0.10, 0.0, 1.0) # 最后一口咬合
		var mouth: float = lerpf(0.12, 0.86 + 0.14 * sin(t * 60.0), go) * (1.0 - bite * 0.95)
		var f: Vector3 = dir.rotated(Vector3.UP, TAU * clampf((t - 0.08) / hold, 0.0, 1.0)) if spin else dir
		var lunge: float = sin(clampf((t - 0.07) / 0.26, 0.0, 1.0) * PI) # 冲出去过头一点，再收回来
		var roar: float = go * (1.0 - bite)
		var nod: float = 0.42 * _out(rear) * (1.0 - go) - 0.26 * lunge + 0.15 * sin(t * 13.0) * roar - 0.24 * sin(bite * PI)
		var sway: float = 0.17 * sin(t * 9.5 + 0.6) * roar
		var b: Basis = profile(d.get_viewport().get_camera_3d(), f) * Basis(Vector3.UP, sway) * Basis(Vector3.RIGHT, nod + 0.03 * sin(t * 95.0) * roar)
		var sq: float = 0.12 * lunge + 0.08 * sin(bite * PI)
		d.global_transform = Transform3D(b.scaled_local(Vector3(1.0, 1.0 - sq, 1.0 + sq * 1.5) * lerpf(1.7, 3.0, go)), at + Vector3.UP * (lerpf(1.6, 2.2, go) + 0.18 * sin(t * 13.0 + 1.0) * roar) + f * (lerpf(0.2 - 0.5 * rear, 2.5, go) + 0.8 * lunge + 0.5 * sin(bite * PI) + 0.5 * gone))
		d.open(clampf(mouth, 0.0, 1.0))
		d.setp("dissolve", maxf(1.0 - rear * 1.2, gone))
		if gone > 0.2 and is_instance_valid(fl):
			fl.stop = true
		d.setp("hot", clampf(1.0 - t / 0.16, 0.0, 1.0) * 0.6), 0.0, total, total)
	tw.tween_callback(d.queue_free)

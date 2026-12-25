class_name VoidWorld
extends Node3D
## 封面背后的虚空：深处一团柔光，薄雾，飘着她画过的画、蜡笔，和从画里掉出来的家具、武器、石像。
## 中间一条留空，给标题和按钮；越远越淡，最后融进雾里。

const FOV := 42.0
const TINTS: Dictionary = { # 深处的光、中间、边缘
	"dusk": [Color("#eef5f3"), Color("#426475"), Color("#070d17")],
	"dawn": [Color("#fbf3e6"), Color("#b9c4cf"), Color("#66778c")],
}
static var tint: String = "dusk"

var cam: Camera3D
var _items: Array[Dictionary] = []
var _rigs: Array[BossRig] = []
var _now: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _rush: float = 0.0
var _rng := RandomNumberGenerator.new()
var _demon: Dictionary = {}
var _stream := Node3D.new()
var fear: float = 0.0
var _tan: float = tan(deg_to_rad(FOV * 0.5))
var _paper: StandardMaterial3D
var _ink: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 11
	_paper = _mat(Color("#fbf5e6"))
	_ink = _mat(Color("#1a1518"))
	_build_air()
	_build_pictures()
	_build_stream()
	_build_things()
	_build_bits()


static func _mat(c: Color, rough: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.2
	return m


func _build_air() -> void:
	var t: Array = TINTS[tint]
	var sm := ShaderMaterial.new()
	sm.shader = load("res://title/void_sky.gdshader") as Shader
	sm.set_shader_parameter("glow", t[0])
	sm.set_shader_parameter("mid", t[1])
	sm.set_shader_parameter("deep", t[2])
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sm
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (t[1] as Color).lerp(Color.WHITE, 0.45)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 7.0
	env.fog_depth_end = 105.0
	env.fog_depth_curve = 0.62
	env.fog_density = 1.0
	env.fog_light_color = t[1]
	env.fog_aerial_perspective = 1.0
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.75, 0.55, 0.0)
	key.light_color = Color("#fff4e2")
	key.light_energy = 0.85
	add_child(key)
	var rim := DirectionalLight3D.new() # 从深处那团光打过来的逆光，给边缘一圈白
	rim.rotation = Vector3(-0.35, PI - 0.3, 0.0)
	rim.light_color = t[0]
	rim.light_energy = 0.9
	add_child(rim)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	# 几层慢慢移动的薄雾
	for i: int in range(4):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var d: float = [16.0, 25.0, 36.0, 50.0][i]
		qm.size = Vector2(d * 2.4, d * 1.1)
		q.mesh = qm
		var fm := ShaderMaterial.new()
		fm.shader = load("res://title/void_mist.gdshader") as Shader
		fm.set_shader_parameter("tint", (t[0] as Color).lerp(t[1], 0.35))
		fm.set_shader_parameter("seed", float(i) * 7.3)
		fm.set_shader_parameter("alpha", [0.10, 0.16, 0.20, 0.24][i])
		q.material_override = fm
		q.position = Vector3(0.0, [-1.6, 1.8, -2.5, 3.0][i], -d)
		add_child(q)
	# 光里的浮尘
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dq := QuadMesh.new()
	dq.size = Vector2(0.05, 0.05)
	mm.mesh = dq
	mm.instance_count = 320
	for i: int in range(mm.instance_count):
		var d: float = _rng.randf_range(3.0, 32.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.5, 1.8)), _spot(_rng.randf_range(-1.1, 1.1), _rng.randf_range(-1.1, 1.1), d)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var dm := ShaderMaterial.new()
	dm.shader = load("res://title/void_dust.gdshader") as Shader
	mi.material_override = dm
	add_child(mi)


## 画面坐标（-1..1）加距离 → 世界位置
func _spot(sx: float, sy: float, d: float) -> Vector3:
	return Vector3(sx * _tan * 16.0 / 9.0 * d, sy * _tan * d, -d)


func _add(n: Node3D, at: Vector3, rot: Vector3, spin: float, sway: bool = false) -> Dictionary:
	add_child(n)
	var ax := Vector3(_rng.randf_range(-0.5, 0.5), 1.0, _rng.randf_range(-0.5, 0.5)).normalized()
	var it := {"n": n, "at": at, "rot": Basis.from_euler(rot), "ax": ax, "sp": spin, "ph": _rng.randf() * TAU, "sway": sway}
	n.position = at
	_items.append(it)
	return it


func _box(p: Node3D, s: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	p.add_child(mi)
	return mi


## 一张画：白边、黑线，背面是空白纸
func _picture(id: String, k: float) -> Node3D:
	var n := Node3D.new()
	var pivot := Node3D.new()
	pivot.scale = Vector3.ONE * k
	n.add_child(pivot)
	_box(pivot, Vector3(1.10, 1.60, 0.022), Vector3.ZERO, _ink)
	_box(pivot, Vector3(1.075, 1.575, 0.028), Vector3.ZERO, _paper)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.97, 1.455)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = WorldDefs.cover(id)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.22
	q.material_override = m
	q.position.z = 0.0155
	pivot.add_child(q)
	return n


func _build_pictures() -> void:
	var ids: Array = ["monet", "ukiyo", "star", "topo", "crayon", "grid", "ink", "infra", "neon", "real", "pop", "light", "chalk", "op", "micro", "riso", "onebit", "model", "comic"]
	# 画面横、竖、距离、大小
	var at: Array = [
		[-0.84, 0.56, 7.6, 1.0], [0.66, 0.66, 8.6, 1.0], [-0.90, -0.40, 9.4, 1.1], [0.76, -0.76, 9.0, 0.95],
		[-0.33, -0.10, 14.0, 1.0], [0.99, -0.34, 12.0, 1.1], [-0.97, 0.10, 12.0, 1.1], [0.42, 0.16, 18.0, 1.2], [-0.38, 0.86, 16.0, 1.2],
		[0.36, 0.88, 21.0, 1.3], [-0.60, -0.82, 17.0, 1.2], [0.63, -0.36, 20.0, 1.3], [-0.24, -0.62, 27.0, 1.5], [0.20, -0.80, 25.0, 1.4],
		[-0.22, 0.30, 34.0, 1.6], [0.12, 0.55, 40.0, 1.8], [-0.64, 0.12, 25.0, 1.4], [0.60, 0.72, 28.0, 1.5], [0.28, -0.34, 36.0, 1.7],
	]
	for i: int in range(at.size()):
		var a: Array = at[i]
		_add(_picture(ids[i], a[3]), _spot(a[0], a[1], a[2]), Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.45, 0.45)), _rng.randf_range(0.22, 0.4), true)


## 远处一条由画组成的螺旋，慢慢转着被深处的光吸进去。一张图集一次画完，不费性能
func _build_stream() -> void:
	var ids: Array = WorldDefs.all_ids()
	for j: int in range(ids.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.5)
		mm.mesh = q
		mm.instance_count = 9
		for i: int in range(mm.instance_count):
			var k: float = (float(i * ids.size() + j) + 0.5) / float(9 * ids.size())
			var ang: float = k * TAU * 3.4 + _rng.randf_range(-0.10, 0.10)
			var rad: float = lerpf(15.5, 7.0, k) + _rng.randf_range(-1.9, 1.9)
			var b := Basis.from_euler(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.7, 0.7), ang + _rng.randf_range(-0.5, 0.5)))
			mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * _rng.randf_range(1.2, 2.1)), Vector3(cos(ang) * rad, sin(ang) * rad * 0.86, -lerpf(30.0, 150.0, pow(k, 1.25)))))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://title/void_card.gdshader") as Shader
		m.set_shader_parameter("glow", TINTS[tint][0])
		m.set_shader_parameter("mid", TINTS[tint][1])
		m.set_shader_parameter("tex", WorldDefs.cover(String(ids[j])))
		mi.material_override = m
		_stream.add_child(mi)
	add_child(_stream)


func _furn(type: int, s: Vector3, col: Color = Color.TRANSPARENT) -> Node3D:
	var n := Node3D.new()
	var v: Node3D = FurnitureBuilder.build_furniture(type, s, 1.2, col)["visual_root"]
	n.add_child(v)
	return n


func _crayon(c: Color) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [[0.10, 0.10, 0.80, 0.0, c], [0.04, 0.10, 0.16, 0.48, c.darkened(0.1)], [0.105, 0.105, 0.56, -0.02, c.lerp(Color.WHITE, 0.22)], [0.108, 0.108, 0.035, 0.20, Color("#1a1518")], [0.108, 0.108, 0.035, -0.24, Color("#1a1518")]]
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = p[0]
		cy.bottom_radius = p[1]
		cy.height = p[2]
		cy.radial_segments = 20
		cy.rings = 1
		mi.mesh = cy
		mi.position.y = p[3]
		mi.material_override = _mat(p[4], 0.7)
		n.add_child(mi)
	return n


func _cutout(path: String, h: float) -> Node3D:
	var n := Node3D.new()
	var s := Sprite3D.new()
	s.texture = load(path)
	s.pixel_size = h / s.texture.get_height()
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	n.add_child(s)
	return n


func _build_things() -> void:
	var T := BreakableMaterials.Type
	var list: Array = [ # 做法、画面横、竖、距离、转多快
		[_furn(T.CLOTH, Vector3(2.0, 0.9, 0.95)), -0.72, -0.13, 13.0, 0.10],
		[_furn(T.ELECTRIC, Vector3(1.3, 1.25, 0.6)), 0.52, 0.10, 12.5, -0.12],
		[_furn(T.STREET_LAMP, Vector3(0.5, 3.6, 0.5)), 0.90, 0.70, 17.0, 0.08],
		[_furn(T.CAR, Vector3(1.8, 1.4, 3.9), Color("#c22b3a")), -0.50, 0.84, 21.0, 0.09],
		[_furn(T.MAILBOX, Vector3(0.6, 1.2, 0.5)), 1.0, -0.80, 11.5, 0.16],
		[_furn(T.METAL, Vector3(0.95, 1.9, 0.8)), -0.42, -0.66, 19.0, -0.10],
		[_furn(T.WOOD, Vector3(1.4, 1.9, 0.5)), 0.46, -0.24, 24.0, 0.09],
		[_furn(T.BENCH, Vector3(1.8, 0.9, 0.7)), 0.50, 0.60, 22.0, 0.12],
		[_furn(T.WOOD_CRATE, Vector3(0.9, 0.9, 0.9)), -0.95, -0.76, 13.0, 0.18],
		[_furn(T.VENDING_MACHINE, Vector3(1.1, 2.0, 0.8)), -0.30, 0.60, 32.0, 0.08],
		[_furn(T.TRASH_CAN, Vector3(0.7, 1.0, 0.7)), 0.24, -0.58, 30.0, 0.15],
		[_furn(T.FENCE, Vector3(1.5, 3.4, 1.5), Color("#8fae78")), 0.94, 0.20, 24.0, 0.07],
		[_crayon(Color("#d81c2e")), -0.37, 0.16, 10.0, 0.30],
		[_crayon(Color("#f3b91f")), 0.33, -0.44, 9.6, -0.26],
		[_crayon(Color("#2b6fd0")), 0.42, 0.50, 11.0, 0.24],
		[_crayon(Color("#7a35a8")), -0.50, -0.42, 10.0, -0.28],
		[_crayon(Color("#2f9d57")), 0.96, 0.78, 10.0, 0.22],
		[_crayon(Color("#f07a28")), -0.92, 0.82, 11.0, 0.26],
	]
	for a: Array in list:
		_add(a[0], _spot(a[1], a[2], a[3]), Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6)), a[4])
	var arms: Array = [["bat", 0.33, 0.24, 9.5, 1.5], ["sledgehammer", -0.36, -0.30, 11.0, 1.5], ["pan", 0.94, 0.36, 9.0, 1.1], ["katana", -0.90, 0.36, 10.0, 1.7], ["fish", 0.36, -0.86, 11.0, 1.2], ["chainsaw", -0.72, 0.88, 14.0, 1.5]]
	for a: Array in arms:
		var n := Node3D.new()
		var w := HeroWeapon.make(a[0])
		w.position.y = -0.35 * float(a[4])
		w.scale = Vector3.ONE * float(a[4])
		n.add_child(w)
		_add(n, _spot(a[1], a[2], a[3]), Vector3(0.0, _rng.randf() * TAU, _rng.randf_range(-1.2, 1.2)), _rng.randf_range(0.16, 0.3) * (1.0 if _rng.randf() < 0.5 else -1.0))
	# 四位关底 Boss 当石像一样飘在雾里
	for a: Array in [["plaster", -0.57, 0.20, 23.0, 6.6, 0.5], ["negative", 0.79, 0.02, 25.0, 6.6, -0.45], ["wave", 0.45, -0.70, 34.0, 7.0, -0.3], ["compass", -0.40, -0.40, 38.0, 7.0, 0.35]]:
		var path: String = "res://boss/art_boss/%s/model.glb" % a[0]
		if not ResourceLoader.exists(path):
			continue
		var n := Node3D.new()
		var r := BossRig.new()
		var up := Node3D.new() # BossRig 自带后仰（给俯视镜头用的），这里扳回来
		up.rotation.x = BossRig.TILT
		n.add_child(up)
		up.add_child(r)
		r.setup(load(path), a[4], 0.10, a[0])
		r.position.y = -float(a[4]) * 0.5
		_rigs.append(r)
		_add(n, _spot(a[1], a[2], a[3]), Vector3(0.0, a[5], a[5] * -0.35), 0.05, true)
		for k: int in range(30):
			r.tick(1.0 / 30.0, 0.0, 0.0)
		r.place(0.0, Color(1, 1, 1, 0), 1.0, false)
	_demon = _add(_cutout("res://title/art/demon.png", 1.75), _spot(-0.36, -0.60, 8.2), Vector3(0.0, 0.0, 0.16), 0.3, true)
	_add(_cutout("res://title/art/note.png", 0.62), _spot(0.39, -0.10, 7.4), Vector3(0.0, 0.0, -0.14), 0.35, true)


func _build_bits() -> void:
	var cols: Array = [Color("#fbf5e6"), Color("#c02334"), Color("#2a2428"), Color("#d9cdb4")]
	for i: int in range(46):
		var n := Node3D.new()
		var s: float = _rng.randf_range(0.06, 0.22)
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(s, s * _rng.randf_range(0.7, 1.6), s * 0.25)
		pm.left_to_right = _rng.randf()
		mi.mesh = pm
		mi.material_override = _mat(cols[i % cols.size()])
		n.add_child(mi)
		var side: float = 1.0 if i % 2 == 0 else -1.0
		_add(n, _spot(side * _rng.randf_range(0.30, 1.05), _rng.randf_range(-1.0, 1.0), _rng.randf_range(6.0, 22.0)), Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0), _rng.randf_range(-0.7, 0.7))


## 往光里扎进去：0 平时，1 冲到底
func rush(sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_rush", 1.0, sec).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)


func calm() -> void:
	_rush = 0.0


## 漫画里另有一个大魔王，这边这个先躲起来
func hide_demon(on: bool) -> void:
	(_demon["n"] as Node3D).visible = not on


func step(delta: float, look: Vector2) -> void:
	_now += delta
	_look = look
	cam.position = Vector3(look.x * 1.1 + sin(_now * 0.13) * 0.25, -look.y * 0.7 + cos(_now * 0.17) * 0.18, -7.0 * _rush)
	cam.rotation = Vector3(-look.y * 0.035, -look.x * 0.05, sin(_now * 0.11) * 0.012)
	cam.fov = FOV + 46.0 * _rush
	for it: Dictionary in _items:
		var n: Node3D = it["n"]
		var ph: float = it["ph"]
		n.position = (it["at"] as Vector3) + Vector3(sin(_now * 0.21 + ph) * 0.22, sin(_now * 0.34 + ph * 1.7) * 0.30, 0.0)
		var a: float = sin(_now * float(it["sp"]) + ph) * 0.62 if bool(it["sway"]) else _now * float(it["sp"]) + ph
		n.basis = Basis(it["ax"], a) * (it["rot"] as Basis)
	_stream.rotation.z = _now * 0.022
	if fear > 0.0 and not _demon.is_empty():
		(_demon["n"] as Node3D).position += Vector3(sin(_now * 61.0), cos(_now * 53.0), 0.0) * 0.022 * fear
	for r: BossRig in _rigs:
		r.tick(delta, 0.0, 0.0)
		r.place(0.0, Color(1, 1, 1, 0), 1.0, false)

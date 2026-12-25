class_name SeaFx
extends Node3D
## 海浪鬼的水：立体浪、水花圈、泡沫尾迹、水珠。全部用网格和着色器算，不用贴图。
## 三段节奏：很快立起来 → 往前推 → 塌成一地泡沫。启动参数 --fx-old 换回旧贴图，方便对比。

const WAVE: Shader = preload("res://fx/sea/sea_wave.gdshader")
const LINE: Shader = preload("res://fx/sea/sea_line.gdshader")
const WAKE: Shader = preload("res://fx/sea/sea_wake.gdshader")
const DROP: Shader = preload("res://fx/sea/sea_drop.gdshader")

static var _old: int = -1
static var _line_mesh: ArrayMesh
static var _ring_mesh: ArrayMesh
static var _drop_mat: ShaderMaterial

var _body: ShaderMaterial
var _ink: ShaderMaterial
var _wake: ShaderMaterial
var _wake_node: MeshInstance3D
var _t: float = 0.0
var _life: float = 0.0 # 0 = 一直在，等外面删
var _rise: float = 0.16
var _fall: float = 0.22
var _ring_to: float = 0.0
var _wake_len: float = 0.0
var _drops: GPUParticles3D


static func enabled() -> bool:
	if _old < 0:
		_old = 1 if OS.get_cmdline_user_args().has("--fx-old") else 0
	return _old == 0


# 浪的截面：背脚 → 背 → 浪尖 → 唇 → 里侧凹面 → 前脚
static func _profile() -> PackedVector2Array:
	var key: Array[Vector2] = [Vector2(-0.62, 0.0), Vector2(-0.40, 0.20), Vector2(-0.24, 0.52), Vector2(-0.08, 0.84), Vector2(0.14, 1.0), Vector2(0.36, 0.95), Vector2(0.50, 0.78), Vector2(0.53, 0.64), Vector2(0.40, 0.70), Vector2(0.24, 0.62), Vector2(0.15, 0.38), Vector2(0.24, 0.14), Vector2(0.44, 0.0)]
	var out := PackedVector2Array()
	for i: int in range(key.size() - 1):
		var a: Vector2 = key[maxi(i - 1, 0)]
		var d: Vector2 = key[mini(i + 2, key.size() - 1)]
		for k: int in range(3):
			out.append(key[i].cubic_interpolate(key[i + 1], a, d, k / 3.0))
	out.append(key[-1])
	return out


static func _build(cols: int, caps: bool) -> ArrayMesh:
	var p: PackedVector2Array = _profile()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m: int = p.size()
	var vert := func(c: int, r: int) -> void:
		var a: Vector2 = p[maxi(r - 1, 0)]
		var b: Vector2 = p[mini(r + 1, m - 1)]
		var tan: Vector2 = (b - a).normalized()
		var u: float = float(r) / (m - 1)
		# 唇边那几排顶点带「手指量」，在着色器里伸出去
		var f: float = clampf(1.0 - absf(float(r) - 21.0) / 2.6, 0.0, 1.0)
		st.set_normal(Vector3(-tan.y, tan.x, 0.0))
		st.set_uv(Vector2(float(c) / cols, u))
		st.set_uv2(Vector2(f, 0.0))
		st.add_vertex(Vector3(p[r].x, p[r].y, float(c) / cols - 0.5))
	for c: int in range(cols):
		for r: int in range(m - 1):
			for q: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				vert.call(c + int(q[0]), r + int(q[1]))
	if caps:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(p)
		for side: int in [0, 1]:
			for i: int in range(0, idx.size(), 3):
				for k: int in ([0, 1, 2] if side == 0 else [0, 2, 1]):
					var v: Vector2 = p[idx[i + k]]
					st.set_normal(Vector3(0, 0, -1.0 if side == 0 else 1.0))
					st.set_uv(Vector2(float(side), v.y))
					st.set_uv2(Vector2(0.0, 1.0))
					st.add_vertex(Vector3(v.x, v.y, float(side) - 0.5))
	return st.commit()


static func _mat(shader: Shader, priority: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.render_priority = priority
	return sm


func _solid(mesh: Mesh, tall: float, wide: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_body = _mat(WAVE, 3)
	_ink = _mat(LINE, 3)
	_body.next_pass = _ink
	mi.material_override = _body
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	add_child(mi)
	_sp("tall", tall)
	_sp("wide", wide)
	_sp("seed", randf() * 40.0)
	_sp("grow", 0.0)
	return mi


func _sp(k: String, v: Variant) -> void:
	_body.set_shader_parameter(k, v)
	_ink.set_shader_parameter(k, v)


## 一段往 dir（±1，x 方向）推的直浪。几段并排能拼成一整堵，看不出缝。life 秒后自己塌掉
static func wall(length: float, tall: float, dir: float, life: float) -> SeaFx:
	var s := SeaFx.new()
	if _line_mesh == null:
		_line_mesh = _build(30, true)
	s._life = life
	var mi: MeshInstance3D = s._solid(_line_mesh, tall, tall * 0.95)
	mi.rotation.y = 0.0 if dir > 0.0 else PI
	s._sp("len", length)
	s._wake_len = tall * 2.6
	var w := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(s._wake_len, length)
	w.mesh = plane
	s._wake = _mat(WAKE, 2)
	w.material_override = s._wake
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(w)
	w.position = Vector3(-s._wake_len * 0.5 + tall * 0.35, 0.07, 0.0)
	s._wake_node = w
	s._drops = s._spray(int(8.0 * length / 2.6) + 4, 0.55, false)
	s._drops.position = Vector3(dir * tall * 0.35, tall * 0.8, 0.0)
	var pm: ParticleProcessMaterial = s._drops.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.2, 0.2, length * 0.5)
	pm.direction = Vector3(-dir * 0.4, 1.0, 0.0)
	return s


## 从中心往外炸开的一圈水：r0 → r1，边扩边矮，最后碎成泡沫
static func splash(parent: Node3D, at: Vector3, r0: float, r1: float, tall: float, sec: float, drops: int = 26) -> void:
	var s := SeaFx.new()
	if _ring_mesh == null:
		_ring_mesh = _build(72, false)
	s._life = sec
	s._rise = sec * 0.18
	s._fall = sec * 0.42
	s._ring_to = r1
	s._solid(_ring_mesh, tall, tall * 0.9)
	s._sp("ring", r0)
	s.set_meta("r0", r0)
	var w := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * r1 * 2.3
	w.mesh = plane
	s._wake = _mat(WAKE, 2)
	s._wake.set_shader_parameter("ring", 1.0)
	w.material_override = s._wake
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(w)
	w.position.y = 0.07
	s._wake_node = w
	parent.add_child(s)
	s.global_position = Vector3(at.x, at.y, at.z)
	if drops > 0:
		s._drops = s._spray(drops, 0.8, true)
		s._drops.position.y = 0.4
		var pm: ParticleProcessMaterial = s._drops.process_material
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = maxf(r0, 0.6)
		pm.direction = Vector3.UP
		pm.spread = 52.0
		pm.initial_velocity_min = 6.0
		pm.initial_velocity_max = 13.0


func _spray(n: int, sec: float, once: bool) -> GPUParticles3D:
	if _drop_mat == null:
		_drop_mat = _mat(DROP, 5)
	var g := GPUParticles3D.new()
	g.amount = n
	g.lifetime = sec
	g.one_shot = once
	g.explosiveness = 0.95 if once else 0.0
	var ball := SphereMesh.new()
	ball.radius = 0.15
	ball.height = 0.30
	ball.radial_segments = 10
	ball.rings = 5
	g.draw_pass_1 = ball
	g.material_override = _drop_mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.spread = 35.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, -24.0, 0)
	pm.scale_min = 0.45
	pm.scale_max = 1.35
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.6))
	c.add_point(Vector2(0.2, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	g.process_material = pm
	add_child(g)
	g.emitting = true
	return g


func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta
	var up: float = clampf(_t / _rise, 0.0, 1.0)
	_sp("grow", 1.0 + 0.22 * sin(up * PI) - pow(1.0 - up, 2.0) if up < 1.0 else 1.0)
	if _life <= 0.0:
		return
	var out: float = clampf((_t - (_life - _fall)) / _fall, 0.0, 1.0)
	_sp("gone", out)
	if _ring_to > 0.0:
		var k: float = 1.0 - pow(1.0 - clampf(_t / _life, 0.0, 1.0), 2.6)
		_sp("ring", maxf(lerpf(float(get_meta("r0")), _ring_to, k), 0.05))
		_wake_node.scale = Vector3.ONE * maxf(lerpf(float(get_meta("r0")) / _ring_to, 1.0, k), 0.02)
		_wake.set_shader_parameter("fade", clampf(1.0 - (_t - _life * 0.45) / 0.75, 0.0, 1.0))
		if _t > _life:
			_body.set_shader_parameter("gone", 1.0)
		if _t > maxf(_life * 0.45 + 0.75, 1.0):
			queue_free()
	elif out > 0.0:
		_wake.set_shader_parameter("fade", 1.0 - 0.6 * out)
		_drops.emitting = false


## 浪推到头被删的时候，地上留一摊泡沫慢慢散
func leave_foam() -> void:
	if _wake_node == null or not is_inside_tree():
		return
	var par: Node = get_parent()
	var w: MeshInstance3D = _wake_node
	var g: Transform3D = w.global_transform
	w.get_parent().remove_child(w)
	par.add_child(w)
	w.global_transform = g
	var m: ShaderMaterial = _wake
	var tw: Tween = w.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 0.4, 0.0, 0.5)
	tw.tween_callback(w.queue_free)
	_wake_node = null


## 泡沫弹：一团翻着的泡沫，后面拖一串水珠
static func foam_ball(radius: float) -> SeaFx:
	var s := SeaFx.new()
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 1.7
	mi.mesh = ball
	mi.material_override = _mat(preload("res://fx/sea/sea_ball.gdshader"), 4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = radius * 0.9
	s.add_child(mi)
	s._drops = s._spray(7, 0.42, false)
	s._drops.position.y = radius
	var pm: ParticleProcessMaterial = s._drops.process_material
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.0
	pm.spread = 80.0
	pm.scale_max = 1.0
	s._drops.local_coords = false
	return s

class_name SkillFX
## 主角招式的特效零件：冲击波、招式贴图、火焰拖尾、碎石圈。
## 都是放出去自己播完自己删；要跟着招式走的用 make_* 拿节点自己管。

const SHOCK: Shader = preload("res://fx/skill_shock.gdshader")
const PHANTOM: Shader = preload("res://fx/skill_phantom.gdshader")
const TRAIL: Shader = preload("res://fx/skill_trail.gdshader")
const TEX: Dictionary = {
	"dragon": preload("res://ui/kit/skill_fx/fx_dragon.png"),
	"falcon": preload("res://ui/kit/skill_fx/fx_falcon.png"),
	"fist": preload("res://ui/kit/skill_fx/fx_fist.png"),
	"leg": preload("res://ui/kit/skill_fx/fx_leg.png"),
	"palm": preload("res://ui/kit/skill_fx/fx_palm.png"),
	"ball": preload("res://ui/kit/skill_fx/fx_ball.png"),
}
const RED := Color("#d3122a")
const GOLD := Color("#ff9d0a")
const CREAM := Color("#fff0d2")

static var _plane: PlaneMesh = null
static var _crown: ArrayMesh = null


static func _node(parent: Node3D, mesh: Mesh, shader: Shader, priority: int = 4) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mat.set_shader_parameter("seed", randf() * 40.0)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func param(mi: MeshInstance3D, key: String, v: Variant) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(key, v)


## 落地冲击波：贴地环往外推 + 一圈立起来的浪冠
static func shock(parent: Node3D, at: Vector3, radius: float, main: Color, edge: Color = CREAM, sec: float = 0.5, height: float = 1.5) -> void:
	if parent == null:
		return
	wave(parent, at, radius, Vector3.RIGHT, 3.2, main, edge, sec)
	if height <= 0.0:
		return
	if _crown == null:
		_crown = _build_crown()
	var c: MeshInstance3D = _node(parent, _crown, SHOCK, 5)
	c.global_position = at + Vector3(0.0, 0.03, 0.0)
	param(c, "mode", 1)
	param(c, "main_col", main)
	param(c, "edge_col", edge)
	var tw: Tween = c.create_tween()
	tw.tween_method(func(p: float) -> void:
		var r: float = radius * lerpf(0.25, 0.86, 1.0 - pow(1.0 - p, 3.0))
		c.scale = Vector3(r, height, r)
		param(c, "progress", p), 0.0, 1.0, sec * 0.9)
	tw.tween_callback(c.queue_free)


## 贴地推出去的一道波。half_rad < 3.15 时只画朝 dir 的扇形
static func wave(parent: Node3D, at: Vector3, radius: float, dir: Vector3, half_rad: float, main: Color, edge: Color = CREAM, sec: float = 0.5, delay: float = 0.0, thick: float = 0.34, lift: float = 0.07) -> void:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2(2.0, 2.0)
	var mi: MeshInstance3D = _node(parent, _plane, SHOCK, 3)
	mi.global_position = at + Vector3(0.0, lift, 0.0)
	mi.rotation.y = atan2(-dir.z, dir.x)
	param(mi, "main_col", main)
	param(mi, "edge_col", edge)
	param(mi, "half_angle", half_rad)
	param(mi, "thick", thick)
	mi.visible = false
	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(func(p: float) -> void:
		mi.visible = true
		var r: float = radius * lerpf(0.18, 1.0, 1.0 - pow(1.0 - p, 2.6))
		mi.scale = Vector3(r, 1.0, r)
		param(mi, "progress", p), 0.0, 1.0, sec)
	tw.tween_callback(mi.queue_free)


static func _build_crown() -> ArrayMesh:
	# 往外翻的一圈：底半径 1，顶半径 1.22，高 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 48
	for i: int in range(segs):
		for c: Array in [[0, 0], [1, 0], [1, 1], [1, 1], [0, 1], [0, 0]]:
			var u: float = float(i + int(c[0])) / float(segs)
			var top: float = float(c[1])
			var r: float = lerpf(1.0, 1.22, top)
			st.set_uv(Vector2(u, 1.0 - top))
			st.add_vertex(Vector3(cos(u * TAU) * r, top, sin(u * TAU) * r))
	return st.commit()


## 一张招式贴图。size 是最长边（米）。要自己摆位置：用 aim_phantom
static func make_phantom(parent: Node3D, tex_name: String, size: float, priority: int = 7) -> MeshInstance3D:
	var tex: Texture2D = TEX[tex_name]
	var q := QuadMesh.new()
	q.size = Vector2(tex.get_width(), tex.get_height()) * size / float(maxi(tex.get_width(), tex.get_height()))
	var mi: MeshInstance3D = _node(parent, q, PHANTOM, priority)
	param(mi, "tex", tex)
	return mi


## 贴图的 +X 对准世界方向 dir，同时尽量正对镜头；朝左时自动上下翻，免得倒着
static func aim_phantom(mi: MeshInstance3D, pos: Vector3, dir: Vector3, sc: float = 1.0) -> void:
	var cam: Camera3D = mi.get_viewport().get_camera_3d() if mi.is_inside_tree() else null
	var back: Vector3 = cam.global_transform.basis.z if cam != null else Vector3(0.0, 0.8, 0.6)
	var up: Vector3 = cam.global_transform.basis.y if cam != null else Vector3(0.0, 0.6, -0.8)
	var x: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT
	var n: Vector3 = back - x * back.dot(x)
	n = n.normalized() if n.length_squared() > 0.001 else Vector3.UP
	var y: Vector3 = n.cross(x)
	if y.dot(up) < 0.0:
		y = -y
	mi.global_transform = Transform3D(Basis(x * sc, y * sc, n * sc), pos)


## 弹出 → 停一下 → 碎掉
static func burst_phantom(parent: Node3D, tex_name: String, pos: Vector3, dir: Vector3, size: float, hold: float, fade: float, push: float = 0.0, wave_amt: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = make_phantom(parent, tex_name, size)
	param(mi, "wave", wave_amt)
	aim_phantom(mi, pos, dir, 0.3)
	var total: float = 0.09 + hold + fade
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		var pop: float = clampf(t / 0.09, 0.0, 1.0)
		var sc: float = lerpf(0.35, 1.0, pop) + 0.16 * sin(pop * PI)
		aim_phantom(mi, pos + dir * push * (t / total), dir, sc)
		param(mi, "dissolve", clampf((t - 0.09 - hold) / fade, 0.0, 1.0)), 0.0, total, total)
	tw.tween_callback(mi.queue_free)
	return mi


## 火焰拖尾，头在 head，往 -dir 拖 length 米。每帧调 place_trail
static func make_trail(parent: Node3D, rim: Color = RED, mid: Color = GOLD) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi: MeshInstance3D = _node(parent, q, TRAIL, 6)
	param(mi, "rim_col", rim)
	param(mi, "mid_col", mid)
	return mi


static func place_trail(mi: MeshInstance3D, head: Vector3, dir: Vector3, length: float, width: float) -> void:
	aim_phantom(mi, head - dir.normalized() * length * 0.5, dir)
	mi.global_transform.basis = mi.global_transform.basis * Basis.from_scale(Vector3(length, width, 1.0))
	param(mi, "len", length)


static func fade_trail(mi: MeshInstance3D, sec: float = 0.25) -> void:
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(v: float) -> void: param(mi, "life", v), 1.0, 0.0, sec)
	tw.tween_callback(mi.queue_free)


## 一圈石头从地里顶出来再沉回去
static func rock_ring(parent: Node3D, at: Vector3, radius: float, count: int = 10) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.40, 0.36, 0.33)
	m.roughness = 0.95
	ProcTextures.apply_outline(m)
	var off: float = randf() * TAU
	for i: int in range(count):
		var a: float = off + TAU * (float(i) + randf_range(-0.25, 0.25)) / float(count)
		var rock := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(randf_range(0.6, 1.1), randf_range(0.9, 1.7), randf_range(0.45, 0.8))
		rock.mesh = prism
		rock.material_override = m
		parent.add_child(rock)
		rock.global_position = at + Vector3(cos(a) * radius, -1.0, sin(a) * radius)
		# 尖头往外倒
		rock.rotation = Vector3(sin(a) * 0.5, randf_range(-0.4, 0.4), -cos(a) * 0.5)
		var tw: Tween = rock.create_tween()
		tw.tween_property(rock, "global_position:y", at.y + 0.30, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(0.55, 0.85))
		tw.tween_property(rock, "global_position:y", at.y - 1.2, 0.3)
		tw.tween_callback(rock.queue_free)

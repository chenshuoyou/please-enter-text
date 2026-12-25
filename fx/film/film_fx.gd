class_name FilmFx
extends CanvasLayer
## 底片先生的特效：整块画面翻负片、把人真拍进照片、会甩的胶片、闪光灯。启动参数 --fx-old 换回旧的。
## 本节点自己是「翻负片」那层，画在 3D 画面之上、界面之下；没有闪光时整层关掉，不花性能。

const NEG: Shader = preload("res://fx/film/negative.gdshader")
const STRIP: Shader = preload("res://fx/film/strip.gdshader")
const PHOTO: Shader = preload("res://fx/film/photo.gdshader")
const BEAM: Shader = preload("res://fx/film/beam.gdshader")
const STAR: Shader = preload("res://fx/film/star.gdshader")
static var _ribbon: ArrayMesh

var _mat: ShaderMaterial
var _list: Array[Dictionary] = []


func _init() -> void:
	layer = -1
	visible = false
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = NEG
	r.material = _mat
	add_child(r)


## 种类：0 扇形(半角,半径) 1 长条(半宽,长) 2 全场 3 圆(—,半径)。白闪 white 秒 → 负片 hold 秒 → 网点退 out 秒
func negative(kind: int, at: Vector3, dir: Vector3, a: float, b: float, white: float = 0.05, hold: float = 0.14, out: float = 0.28) -> void:
	if _list.size() >= 6:
		_list.pop_front()
	_list.append({"at": Vector4(at.x, at.z, dir.x, dir.z), "shape": Vector4(kind, a, b, 0.0), "t": 0.0, "white": white, "hold": hold, "out": out})
	visible = true


func _process(delta: float) -> void:
	if _list.is_empty():
		visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var at: Array[Vector4] = []
	var sh: Array[Vector4] = []
	var pw: Array[Vector2] = []
	for i: int in range(_list.size() - 1, -1, -1):
		var e: Dictionary = _list[i]
		var t: float = e["t"]
		e["t"] = t + delta
		var w: float = float(e["white"])
		var neg: float = 1.0 - clampf((t - w - float(e["hold"])) / maxf(float(e["out"]), 0.01), 0.0, 1.0)
		if neg <= 0.0:
			_list.remove_at(i)
			continue
		at.append(e["at"])
		sh.append(e["shape"])
		pw.append(Vector2(neg, clampf(1.0 - (t - w) / 0.05, 0.0, 1.0) if t > w else 1.0))
	var n: int = at.size()
	while at.size() < 6:
		at.append(Vector4.ZERO)
		sh.append(Vector4.ZERO)
		pw.append(Vector2.ZERO)
	var pr: Projection = cam.get_camera_projection()
	var tf: Transform3D = cam.get_camera_transform()
	_mat.set_shader_parameter("cam", tf.origin)
	_mat.set_shader_parameter("basis_", tf.basis.orthonormalized())
	_mat.set_shader_parameter("lens", Vector2(1.0 / pr.x.x, 1.0 / pr.y.y))
	_mat.set_shader_parameter("count", n)
	_mat.set_shader_parameter("at", at)
	_mat.set_shader_parameter("shape", sh)
	_mat.set_shader_parameter("power", pw)


static func _mi(parent: Node3D, mesh: Mesh, shader: Shader, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	m.set_shader_parameter("seed", randf() * 40.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _p(mi: MeshInstance3D, k: String, v: Variant) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(k, v)


## 甩胶片：抽出去 → 落平 → 从根部抽走。stay = true 就留在地上，等 yank() 再抽
static func whip(parent: Node3D, at: Vector3, dir: Vector3, length: float, width: float, draw: float = 0.14, stay: bool = false) -> MeshInstance3D:
	if _ribbon == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 64
		for i: int in range(n):
			for c: int in range(4):
				for q: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					var x: float = (c + int(q[0])) / 4.0
					var z: float = float(i + int(q[1])) / n
					st.set_uv(Vector2(x, z))
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(x - 0.5, 0.0, z))
		_ribbon = st.commit()
	var mi: MeshInstance3D = _mi(parent, _ribbon, STRIP, 4)
	mi.custom_aabb = AABB(Vector3(-2, -1, 0), Vector3(4, 5, length))
	_p(mi, "len", length)
	_p(mi, "width", width)
	_p(mi, "head", 0.0)
	mi.global_position = Vector3(at.x, 0.0, at.z)
	mi.rotation.y = atan2(dir.x, dir.z)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void:
		_p(mi, "head", 1.0 - pow(1.0 - k, 2.5))
		_p(mi, "wave", 1.25), 0.02, 1.0, draw)
	tw.tween_method(func(k: float) -> void: _p(mi, "wave", 1.25 * pow(1.0 - k, 1.6)), 0.0, 1.0, 0.34)
	if not stay:
		yank(mi, tw)
	return mi


static func yank(mi: MeshInstance3D, tw: Tween = null) -> void:
	if tw == null:
		tw = mi.create_tween()
	tw.tween_method(func(k: float) -> void:
		_p(mi, "tail", k * k)
		_p(mi, "wave", 0.35 * sin(k * PI)), 0.0, 0.98, 0.24)
	tw.tween_callback(mi.queue_free)


## 真的在那个位置拍一张：临时小相机渲一帧，洗成照片掉在地上
static func photo(parent: Node3D, at: Vector3, w: float = 3.5, tall: float = 0.0) -> void: # tall：要把多高的东西整个拍进去
	var h: float = w * 0.80
	var vp := SubViewport.new()
	vp.size = Vector2i(264, 176)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.positional_shadow_atlas_size = 0
	parent.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.global_position = at + Vector3(0.0, 8.6, 7.2)
	cam.look_at(at + Vector3.UP * 0.7)
	if tall > 0.0:
		cam.fov = 38.0
		cam.global_position = at + Vector3(0.0, tall * 0.5 + 4.2, 9.0)
		cam.look_at(at + Vector3.UP * tall * 0.46)
	cam.current = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	var mi: MeshInstance3D = _mi(parent, pm, PHOTO, 1)
	_p(mi, "shot", vp.get_texture())
	var yaw: float = randf_range(-0.22, 0.22)
	mi.global_position = at + Vector3(0.0, 1.5, 0.0)
	mi.rotation = Vector3(0.75, yaw, 0.0)
	mi.scale = Vector3.ONE * 0.5
	var tw: Tween = mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "global_position:y", 0.075, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "rotation:x", 0.0, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void: _p(mi, "dev", k), 0.0, 1.0, 0.8)
	tw.chain().tween_interval(0.5)
	tw.chain().tween_method(func(k: float) -> void: _p(mi, "burn", k), 0.0, 1.0, 0.4)
	tw.chain().tween_callback(func() -> void:
		mi.queue_free()
		vp.queue_free())


## 从镜头射到地面的一扇光
static func beam(parent: Node3D, eye: Vector3, foot: Vector3, dir: Vector3, radius: float, half: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 20
	var o: Vector3 = eye - foot
	for i: int in range(n):
		for r: int in range(5):
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u: float = float(i + int(q[0])) / n
				var v: float = float(r + int(q[1])) / 5.0
				var g: Vector3 = dir.rotated(Vector3.UP, lerpf(-half, half, u)) * radius + Vector3.UP * 0.12
				st.set_uv(Vector2(u, v))
				st.add_vertex(o.lerp(g, v))
	var mi: MeshInstance3D = _mi(parent, st.commit(), BEAM, 7)
	mi.global_position = foot
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: _p(mi, "k", k), 1.4, 0.0, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(mi.queue_free)


## 镜头上的星：charge 秒里慢慢亮起来（这就是出招预告），然后猛地一闪
static func star(owner_: Node3D, local: Vector3, charge: float, size: float) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 2.0
	var mi: MeshInstance3D = _mi(owner_, qm, STAR, 9)
	mi.position = local
	mi.scale = Vector3.ONE * 0.01
	var tw: Tween = mi.create_tween()
	if charge > 0.0:
		tw.tween_property(mi, "scale", Vector3.ONE * size * 0.30, charge).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_method(func(k: float) -> void: _p(mi, "spin", k), 0.0, 3.0, charge)
	tw.tween_property(mi, "scale", Vector3.ONE * size, 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.05)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.16).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

class_name TearFx
extends CanvasLayer
## 「掰开」的三样画面：地上裂一道缝、地上写字分两半、整块屏幕沿着一条线错开。

const CUT: Shader = preload("res://fx/hero/screen_cut.gdshader")


## 屏幕沿着世界里的一条线错开再合上。amp 是错开屏高的几分之几
static func screen(who: Node3D, at: Vector3, dir: Vector3, amp: float = 0.035, sec: float = 0.45) -> void:
	var cam: Camera3D = who.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		return
	var l := TearFx.new()
	l.layer = -1
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = CUT
	r.material = m
	l.add_child(r)
	who.get_parent().add_child(l)
	var size: Vector2 = who.get_viewport().get_visible_rect().size
	var a: Vector2 = cam.unproject_position(at) / size
	var b: Vector2 = cam.unproject_position(at + dir) / size
	var asp: float = size.x / size.y
	var d: Vector2 = ((b - a) * Vector2(asp, 1.0)).normalized()
	m.set_shader_parameter("aspect", asp)
	m.set_shader_parameter("n", 1)
	m.set_shader_parameter("cuts", [Vector4(a.x, a.y, d.x, d.y), Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
	var tw: Tween = l.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("amp", k), 0.0, amp, 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_interval(sec * 0.35)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("amp", k), amp, 0.0, sec * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


static func _paint(prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = prio
	return m


## 地缝：先是一条细线，open 秒后猛地撑开到 width，过 hold 秒合上。返回节点好提前收掉
static func fissure(parent: Node3D, mid: Vector3, dir: Vector3, length: float, width: float, open: float, hold: float) -> Node3D:
	var im := ImmediateMesh.new()
	var n: int = 22
	var c: PackedVector2Array = [] # 中线左右摆、宽窄不一
	for i: int in range(n + 1):
		var u: float = float(i) / n
		c.append(Vector2(randf_range(-0.16, 0.16) + (0.22 if i % 2 == 0 else -0.22), sin(u * PI) * randf_range(0.75, 1.1) + 0.02))
	for layer: Array in [[1.0, Color("#ffe9c4"), 0.0], [0.80, Color("#5a3a2c"), 0.004], [0.55, Color("#120c0e"), 0.008]]:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in range(n + 1):
			var z: float = (float(i) / n - 0.5) * length
			for s: float in [-1.0, 1.0]:
				im.surface_set_color(layer[1])
				im.surface_add_vertex(Vector3((c[i].x * 0.4 + c[i].y * s * 0.5) * float(layer[0]), float(layer[2]), z))
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = _paint(1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = Vector3(mid.x, FX.sample_ground_y(mid, mid.y) + 0.06, mid.z)
	mi.rotation.y = atan2(dir.x, dir.z)
	mi.scale = Vector3(width * 0.10, 1.0, 0.05)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(width * 0.16, 1.0, 1.0), maxf(open, 0.05)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(width, 1.0, 1.0), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(mi, "scale", Vector3(0.01, 1.0, 1.0), 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
	return mi


## 把一块圆地分成两半，各写一个词。d 那边是 a 字，另一边是 b 字
static func deal(parent: Node3D, at: Vector3, d: Vector3, r: float, a: String, b: String, ca: Color, cb: Color) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3(at.x, FX.sample_ground_y(at, at.y) + 0.05, at.z)
	for q: Array in [[d, a, ca], [-d, b, cb]]:
		var dir: Vector3 = q[0]
		var col: Color = q[2]
		var im := ImmediateMesh.new()
		for lay: Array in [[r, 0.42], [r - 0.16, 0.0]]: # 外圈一道边，里面淡淡一层
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i: int in range(33):
				var v: Vector3 = dir.rotated(Vector3.UP, lerpf(-PI * 0.5, PI * 0.5, i / 32.0))
				var outer: float = float(lay[0])
				im.surface_set_color(Color(col, 0.95 if float(lay[1]) > 0.0 else 0.26))
				im.surface_add_vertex(v * outer + dir * 0.28)
				im.surface_set_color(Color(col, 0.95 if float(lay[1]) > 0.0 else 0.10))
				im.surface_add_vertex(v * (outer - 0.16 if float(lay[1]) > 0.0 else 0.0) + dir * 0.28)
			im.surface_end()
		var mi := MeshInstance3D.new()
		mi.mesh = im
		mi.material_override = _paint(0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var l := Label3D.new()
		l.text = q[1]
		l.font = FX.get_ui_font()
		l.font_size = 220
		l.outline_size = 40
		l.pixel_size = 0.0085
		l.modulate = col
		l.outline_modulate = Color("#15120f")
		l.rotation.x = -PI * 0.5
		l.shaded = false
		l.render_priority = 3
		l.outline_render_priority = 2
		l.position = dir * r * 0.52 + Vector3.UP * 0.03
		root.add_child(l)
	root.scale = Vector3(0.2, 1.0, 0.2)
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root

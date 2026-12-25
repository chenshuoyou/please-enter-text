class_name InkFx
extends CanvasLayer
## 浣大侠的水墨：地上写一笔、空中一道刀墨、溅墨、满地的墨、整屏变水墨画。

const BRUSH: Shader = preload("res://fx/ink/brush.gdshader")
const BLOT: Shader = preload("res://fx/ink/blot.gdshader")
const FLOOD: Shader = preload("res://fx/ink/flood.gdshader")
const WASH: Shader = preload("res://fx/ink/wash.gdshader")
const INK := Color("#1c1f2b")
const PAPER := Color("#fbf6e6")


static func _mi(parent: Node3D, mesh: Mesh, m: ShaderMaterial, prio: int) -> MeshInstance3D:
	m.render_priority = prio
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## 沿 +Z 的一条笔画：头重、腰细、尾巴收尖（tip=1）或顿住（tip=0）。y 平铺
static func _ribbon(length: float, width: float, bend: float, tip: float, upright: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n: int = 24
	for i: int in range(n + 1):
		var u: float = float(i) / n
		var w: float = width * 0.5 * (0.72 + 0.42 * exp(-u * 9.0) + (0.30 * smoothstep(0.80, 0.94, u) if tip < 0.5 else 0.0))
		w *= smoothstep(0.0, 0.03, u) * (1.0 - tip * smoothstep(0.55, 1.0, u)) * (1.0 if tip > 0.5 else 1.0 - 0.75 * smoothstep(0.95, 1.0, u))
		var c := Vector3(bend * sin(u * PI), 0.0, u * length)
		var s := Vector3.UP if upright else Vector3.RIGHT
		st.set_uv(Vector2(u, 0.0))
		st.add_vertex(c - s * w)
		st.set_uv(Vector2(u, 1.0))
		st.add_vertex(c + s * w)
	return st.commit()


## 地上写一笔：draw 秒写完，一直留着；返回节点，用 detonate() 收笔
static func stroke(parent: Node3D, from: Vector3, dir: Vector3, length: float, width: float, draw: float, tip: float = 0.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = BRUSH
	m.set_shader_parameter("ratio", length / width)
	m.set_shader_parameter("seed", randf() * 9.0)
	m.set_shader_parameter("head", 0.0)
	var mi: MeshInstance3D = _mi(parent, _ribbon(length, width, 0.0, tip, false), m, 1)
	mi.global_position = Vector3(from.x, FX.sample_ground_y(from, from.y) + 0.055 + randf() * 0.01, from.z)
	mi.rotation.y = atan2(dir.x, dir.z)
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("head", k), 0.0, 1.04, maxf(draw, 0.02))
	return mi


## 收刀：这一笔翻白炸开，再碎掉
static func detonate(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi):
		return
	var m: ShaderMaterial = mi.material_override as ShaderMaterial
	m.set_shader_parameter("head", 1.1)
	m.set_shader_parameter("burst", 1.0)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale:x", 1.5, 0.07)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("burst", k), 1.0, 0.0, 0.10)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.35)
	tw.tween_callback(mi.queue_free)


## 空中一道刀光：外面一圈墨，里面一道纸白
static func slash(parent: Node3D, from: Vector3, dir: Vector3, length: float, width: float, y: float = 0.95, sec: float = 0.30, dark: Color = INK, core: Color = PAPER) -> void:
	for lay: Array in [[1.0, dark, 0.62, 4], [0.42, core, 0.25, 5]]:
		var m := ShaderMaterial.new()
		m.shader = BRUSH
		m.set_shader_parameter("ratio", length / width)
		m.set_shader_parameter("seed", randf() * 9.0)
		m.set_shader_parameter("dry", lay[2])
		m.set_shader_parameter("col", lay[1])
		var mi: MeshInstance3D = _mi(parent, _ribbon(length, width * float(lay[0]), 0.35, 1.0, false), m, lay[3])
		mi.global_position = Vector3(from.x, FX.sample_ground_y(from, from.y) + y, from.z)
		mi.rotation.y = atan2(dir.x, dir.z)
		mi.rotate_object_local(Vector3.BACK, 0.35)
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("head", k), 0.2, 1.05, 0.06)
		tw.tween_interval(sec * 0.35)
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, sec * 0.65)
		tw.tween_callback(mi.queue_free)


static func blot(parent: Node3D, at: Vector3, r: float, hold: float = 1.2) -> void:
	var m := ShaderMaterial.new()
	m.shader = BLOT
	m.set_shader_parameter("seed", randf() * 9.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * r * 2.4
	var mi: MeshInstance3D = _mi(parent, pm, m, 1)
	mi.global_position = Vector3(at.x, FX.sample_ground_y(at, at.y) + 0.05 + randf() * 0.01, at.z)
	mi.rotation.y = randf() * TAU
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("grow", k), 0.2, 1.0, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.4)
	tw.tween_callback(mi.queue_free)


## 溅起来的墨滴
static func drops(parent: Node3D, at: Vector3, n: int, speed: float = 6.0, lean: Vector3 = Vector3.ZERO, cols: Array = [INK, Color("#2c3346"), Color("#0d0f16")]) -> void:
	ChunkBurst.burst(parent, at, n, cols, 0.20, speed, 7.0, 0.3, 0.75, 0.0, lean)


static func flood(parent: Node3D, mid: Vector3, reach: float, spots: Array[Vector3], spot_r: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = FLOOD
	var arr := PackedVector2Array([Vector2(999, 999), Vector2(999, 999), Vector2(999, 999)])
	for i: int in range(mini(spots.size(), 3)):
		arr[i] = Vector2(spots[i].x, spots[i].z)
	m.set_shader_parameter("spots", arr)
	m.set_shader_parameter("spot_r", spot_r)
	m.set_shader_parameter("mid", Vector2(mid.x, mid.z))
	m.set_shader_parameter("reach", reach)
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * reach * 2.0
	var mi: MeshInstance3D = _mi(parent, pm, m, 2)
	mi.global_position = Vector3(mid.x, FX.sample_ground_y(mid, mid.y) + 0.10, mid.z)
	return mi


## 整屏变成水墨画，hold 秒后退掉
static func wash(who: Node3D, hold: float = 0.10, out: float = 0.28) -> void:
	var l := InkFx.new()
	l.layer = -1
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = WASH
	m.set_shader_parameter("k", 1.0)
	m.set_shader_parameter("seed", randf() * 20.0)
	r.material = m
	l.add_child(r)
	who.get_parent().add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_interval(hold)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 1.0, 0.0, out)
	tw.tween_callback(l.queue_free)


## 垃圾桶替身：轻功走了，原地留一个
static func trash_can() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	OldMoves._part(st, OldMoves._cyl(0.46, 0.56, 1.15, 16), Transform3D(Basis.IDENTITY, Vector3(0, 0.60, 0)), Color("#8a97a3"))
	for y: float in [0.28, 0.62, 0.96]:
		OldMoves._part(st, OldMoves._cyl(0.545, 0.565, 0.07, 16), Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Color("#64717d"))
	OldMoves._part(st, OldMoves._cyl(0.64, 0.30, 0.20, 16), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.03, 1.28, 0)), Color("#a9b5bf"))
	OldMoves._part(st, OldMoves._bx(Vector3(0.30, 0.09, 0.09)), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.02, 1.44, 0)), Color("#64717d"))
	var root := Node3D.new()
	root.add_child(OldMoves._solid(st, 2.2))
	return root

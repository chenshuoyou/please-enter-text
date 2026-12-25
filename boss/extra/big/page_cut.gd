class_name PageCut
extends BigMove
## 浣大侠·把画切开：收刀不动，画面上一条条细墨线；“咔”一声，整张画沿着墨线错开成好几块。
## 站到线和线中间就没事。

const CUT: Shader = preload("res://boss/extra/big/page_cut.gdshader")
const W := 1.15
const LEN := 48.0

var _strokes: Array[Node3D] = []


func _go() -> void:
	snd("blade_hush", 2.0)
	after(0.7, func() -> void: _round(0))


func _round(i: int) -> void:
	if i >= (4 if rage else 3):
		after(0.25, func() -> void: end(0.0))
		return
	if i > 0 and boss.has_method("_travel_spot"): # 每切一刀换个地方站
		boss.call("_act", "run", "leap")
		boss.call("_move_to", boss.call("_travel_spot", 4.5, 7.5), 0.36, 2.4, func() -> void: boss.call("_act", "idle", "wait"))
	var c: Vector3 = pp()
	var a: float = randf_range(-0.5, 0.5)
	var lines: Array[Dictionary] = [] # {p 线上一点, d 方向}
	match i % 4:
		0: # 一排斜线，中间那条正好压着你
			for q: int in range(5):
				var d := Vector3(cos(a), 0, sin(a))
				lines.append({"p": c + Vector3(-d.z, 0, d.x) * (q - 2) * 4.3, "d": d})
		1: # 米字，圆心在你旁边
			var o: Vector3 = c + Vector3(cos(a * 7.0), 0, sin(a * 7.0)) * 1.4
			for q: int in range(4):
				var g: float = a + PI * q / 4.0
				lines.append({"p": o, "d": Vector3(cos(g), 0, sin(g))})
		2: # 井字
			for q: int in range(6):
				var d2: Vector3 = Vector3(cos(a), 0, sin(a)) if q < 3 else Vector3(-sin(a), 0, cos(a))
				lines.append({"p": c + Vector3(-d2.z, 0, d2.x) * ((q % 3) - 1) * 5.0, "d": d2})
		_: # 乱刀，但保证刀口之间有落脚的地方
			for q: int in range(6):
				var g2: float = a + PI * q / 6.0 + randf_range(-0.1, 0.1)
				lines.append({"p": c + Vector3(sin(g2 * 3.0), 0, cos(g2 * 5.0)) * 2.6, "d": Vector3(cos(g2), 0, sin(g2))})
	var sec: float = lerpf(1.65, 1.30, i / 3.0)
	for q: int in range(lines.size()):
		var p: Vector3 = lines[q]["p"]
		var d3: Vector3 = lines[q]["d"]
		after(0.07 * q, func() -> void:
			snd("blade_line", -5.0, 0.9 + 0.09 * q)
			zone(DangerZone.Shape.RECT, p - d3 * LEN * 0.5, d3, {"width": W, "length": LEN}, sec - 0.07 * q, 13, "cut")
			var ink: MeshInstance3D = InkFx.stroke(self, p - d3 * LEN * 0.5, d3, LEN, 0.26, 0.12)
			ink.global_position.y = high(ink.global_position) + 0.09
			_strokes.append(ink))
	after(sec, func() -> void: _snap(lines))
	after(sec + 0.62, func() -> void: _round(i + 1))


func _snap(lines: Array[Dictionary]) -> void:
	snd("blade_click", 3.0)
	snd("page_split", 3.0)
	if boss.has_method("_act"):
		boss.call("_act", "draw", "sheathe")
	for m: Node3D in _strokes:
		InkFx.detonate(m as MeshInstance3D)
	_strokes.clear()
	for l: Dictionary in lines:
		long_slash((l["p"] as Vector3) - (l["d"] as Vector3) * LEN * 0.5, l["d"], LEN, 1.3, 0.6, 0.30)
	FX.trigger_hitstop(0.06)
	FX.add_trauma(0.30)
	_screen(lines)


func _screen(lines: Array[Dictionary]) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var asp: float = size.x / size.y
	var arr: Array[Vector4] = []
	for l: Dictionary in lines:
		var p: Vector3 = ground(l["p"])
		var q: Vector3 = p + (l["d"] as Vector3) * 3.0
		if cam.is_position_behind(p) or cam.is_position_behind(q):
			continue
		var a: Vector2 = cam.unproject_position(p) / size
		var b: Vector2 = cam.unproject_position(q) / size
		var d: Vector2 = ((b - a) * Vector2(asp, 1.0)).normalized()
		arr.append(Vector4(a.x, a.y, d.x, d.y))
	var n: int = mini(arr.size(), 8)
	while arr.size() < 8:
		arr.append(Vector4.ZERO)
	var layer := CanvasLayer.new()
	layer.layer = -1 # 只切画面，不切界面
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = CUT
	m.set_shader_parameter("aspect", asp)
	m.set_shader_parameter("n", n)
	m.set_shader_parameter("cuts", arr)
	r.material = m
	layer.add_child(r)
	get_parent().add_child(layer)
	var go := func(k: float) -> void:
		m.set_shader_parameter("amp", 0.030 * k)
		m.set_shader_parameter("line_w", 0.0075 * k)
		m.set_shader_parameter("gray", 0.75 * k)
	var tw: Tween = layer.create_tween()
	tw.tween_method(go, 0.0, 1.0, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_interval(0.16)
	tw.tween_method(go, 1.0, 0.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(layer.queue_free)


func _undo() -> void:
	for m: Node3D in _strokes:
		if is_instance_valid(m):
			m.queue_free()

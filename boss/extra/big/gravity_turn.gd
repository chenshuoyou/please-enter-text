class_name GravityTurn
extends BigMove
## 物理课本·重力横过来：“下”突然变成屏幕的左边、上边、右边，人和碎块一起被拽过去，苹果横着“掉”过来。
## 顶着拽劲，从几排苹果的空里穿。

const SH: Shader = preload("res://boss/extra/big/gravity.gdshader")
const PULL := 3.6
const LANE := 3.5
const FAR := 19.0
const NAMES: Dictionary = {Vector3.RIGHT: "下面在右边！", Vector3.LEFT: "下面在左边！", Vector3.FORWARD: "下面在上边！"}
static var _apple: ArrayMesh

var _d := Vector3.ZERO
var _k: float = 0.0
var _mat: ShaderMaterial
var _plane: MeshInstance3D


static func apple_mesh() -> ArrayMesh:
	if _apple != null:
		return _apple
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 22
	s.rings = 12
	for i: int in range(5): # 几瓣拼成苹果的肩膀
		var a: float = TAU * i / 5.0
		OldMoves._part(st, s, Transform3D(Basis().scaled(Vector3(1.75, 1.85, 1.75)), Vector3(cos(a) * 0.24, 0.10, sin(a) * 0.24)), Color("#d8302f"))
	OldMoves._part(st, s, Transform3D(Basis().scaled(Vector3(1.45, 1.3, 1.45)), Vector3(0, -0.38, 0)), Color("#b51f2a"))
	OldMoves._part(st, OldMoves._cyl(0.07, 0.10, 0.62, 8), Transform3D(Basis(Vector3.BACK, 0.25), Vector3(-0.06, 1.18, 0)), Color("#5b3a1e"))
	OldMoves._part(st, s, Transform3D(Basis(Vector3.BACK, 0.5).scaled(Vector3(0.85, 0.16, 0.42)), Vector3(0.42, 1.26, 0)), Color("#5fae3a"))
	_apple = st.commit()
	return _apple


func _go() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SH
	_mat.render_priority = 1
	var pm := PlaneMesh.new()
	pm.size = Vector2(70, 50)
	_plane = thing(pm, _mat)
	add_child(_plane)
	_plane.global_position = ground(pp()) + Vector3.UP * 0.06
	var order: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
	order.shuffle()
	order.insert(1, Vector3.FORWARD)
	if rage:
		order.append(order[0])
	for i: int in range(order.size()):
		after(0.1 + 2.75 * i, func() -> void: _turn(order[i]))
	after(0.1 + 2.75 * order.size(), func() -> void:
		_d = Vector3.ZERO
		snd("gravity", -2.0, 1.3)
		_fade(0.0)
		tell("……好了，下面还是下面", 1.4)
		after(0.45, func() -> void: end(0.0)))


func _fade(to: float) -> void:
	var from: float = float(_mat.get_shader_parameter("fade")) if _mat.get_shader_parameter("fade") != null else 0.0
	create_tween().tween_method(func(k: float) -> void: _mat.set_shader_parameter("fade", k), from, to, 0.25)


func _turn(d: Vector3) -> void:
	_d = d
	tell(String(NAMES[d]), 1.5)
	snd("gravity", 3.0)
	FX.add_trauma(0.35)
	_plane.global_position = ground(pp()) + Vector3.UP * 0.06
	_mat.set_shader_parameter("dir", Vector2(d.x, d.z))
	_fade(1.0)
	var shoved: int = 0
	for b: Node in get_tree().get_nodes_in_group(&"debris"):
		if b is RigidBody3D and shoved < 60 and flat((b as Node3D).global_position, pp()) < 22.0:
			var rb: RigidBody3D = b
			rb.freeze = false
			rb.sleeping = false
			rb.linear_velocity = d * randf_range(8.0, 14.0) + Vector3.UP * randf_range(1.0, 4.0)
			shoved += 1
	_volley(0.45, 0)
	_volley(1.45, 1)


## 一排苹果：隔一路掉一路，第二排正好换到刚才的空里
func _volley(wait: float, odd: int) -> void:
	after(wait, func() -> void:
		var d: Vector3 = _d
		var side := Vector3(-d.z, 0, d.x)
		var c: Vector3 = pp()
		for q: int in range(-3, 4):
			if absi(q) % 2 != odd:
				continue
			var lane: Vector3 = c + side * q * LANE - d * FAR
			zone(DangerZone.Shape.RECT, lane, d, {"width": 2.3, "length": FAR * 2.0}, 0.85, 13, "apple", func(_h: bool) -> void: _streak(lane, d, q)))


func _streak(from: Vector3, d: Vector3, q: int) -> void:
	if q == 0 or absi(q) == 1:
		snd("apple_fall", 0.0)
		FX.add_trauma(0.16)
	var a: MeshInstance3D = thing(apple_mesh(), ChunkBurst.toon(0.0, 2.6))
	add_child(a)
	a.scale = Vector3.ONE * 1.25
	a.global_position = Vector3(from.x, high(from) + 1.3, from.z)
	var to: Vector3 = a.global_position + d * FAR * 2.0
	long_slash(from, d, FAR * 2.0, 1.3, 0.5, 0.28, Color("#b51f2a"), Color("#ffe3d0"))
	smash(from + d * FAR, 2.0)
	var tw: Tween = a.create_tween()
	tw.tween_property(a, "global_position", to, 0.30)
	tw.parallel().tween_property(a, "rotation", Vector3(d.z, 0, -d.x) * 14.0, 0.30)
	tw.tween_callback(func() -> void:
		ChunkBurst.burst(self, to, 8, [Color("#fff3c4"), Color("#d8302f"), Color("#ffe08a")], 0.24, 6.0, 5.0, 0.4, 0.7)
		a.queue_free())


func _tick(delta: float) -> void:
	_k = lerpf(_k, 1.0 if _d != Vector3.ZERO else 0.0, 1.0 - exp(-5.0 * delta))
	FX.view_roll = lerpf(FX.view_roll, _d.x * 0.075, 1.0 - exp(-4.0 * delta))
	if _d == Vector3.ZERO:
		return
	var p: Vector3 = who.global_position + _d * PULL * _k * delta
	p.x = clampf(p.x, area.position.x + 1.0, area.end.x - 1.0)
	p.z = clampf(p.z, area.position.y + 1.0, area.end.y - 1.0)
	who.global_position = p


func _undo() -> void:
	FX.view_roll = 0.0

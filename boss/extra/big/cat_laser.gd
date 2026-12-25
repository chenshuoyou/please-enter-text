class_name CatLaser
extends BigMove
## 耄耋·激光笔：一个小红点追着主角跑，天上两只巨爪左右开弓去拍。
## 反制：把红点引到耄耋自己头上，它会拍晕自己。

const R := 2.5
const FUR := Color("#c98a4b")
const STRIPE := Color("#7d4a22")
const SOCK := Color("#f6ead6")
const CLAW := Color("#fffaf0")
static var _mesh: ArrayMesh

var _dot: Node3D
var _paws: Array[Node3D] = []
var _busy: Array[bool] = [false, false]
var _n: int = 0
var _v := Vector3.ZERO


static func paw_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 24
	s.rings = 12
	OldMoves._part(st, s, Transform3D(Basis().scaled(Vector3(3.5, 1.9, 3.7)), Vector3(0, 0.85, 0)), SOCK)
	for i: int in range(4): # 四个脚趾，朝镜头这边
		var x: float = (i - 1.5) * 0.92
		var z: float = 1.55 - absf(i - 1.5) * 0.28
		OldMoves._part(st, s, Transform3D(Basis().scaled(Vector3(1.18, 1.10, 1.45)), Vector3(x, 0.60, z)), SOCK)
		OldMoves._part(st, OldMoves._cyl(0.17, 0.02, 0.72, 10), Transform3D(Basis(Vector3.RIGHT, PI * 0.62), Vector3(x, 0.42, z + 0.86)), CLAW)
	# 手臂：一节一节往天上去，隔一节一道虎斑
	var dir := Vector3(0, 0.80, -0.60)
	var up := Basis(Vector3.RIGHT, -atan2(0.60, 0.80))
	for i: int in range(17):
		var k: float = float(i) / 16.0
		var w: float = lerpf(1.36, 1.75, k)
		OldMoves._part(st, OldMoves._cyl(w, w + 0.03, 1.02, 22), Transform3D(up, Vector3(0, 1.25, -0.75) + dir * (i + 0.2)), SOCK if i < 1 else (STRIPE if i % 3 == 2 else FUR))
	_mesh = st.commit()
	return _mesh


func _go() -> void:
	snd("cat_laser", 2.0)
	_dot = Node3D.new()
	add_child(_dot)
	for lay: Array in [[0.95, Color(1.0, 0.10, 0.12, 0.30), 6], [0.46, Color(1.0, 0.16, 0.14, 0.95), 7], [0.20, Color(1.0, 0.92, 0.86, 1.0), 8]]:
		var c := CylinderMesh.new()
		c.top_radius = lay[0]
		c.bottom_radius = lay[0]
		c.height = 0.01
		var mi: MeshInstance3D = thing(c, flat_mat(lay[1], lay[2]))
		mi.position.y = 0.10 + 0.01 * int(lay[2])
		_dot.add_child(mi)
	var beam: MeshInstance3D = thing(OldMoves._cyl(0.045, 0.02, 34.0, 6), flat_mat(Color(1.0, 0.12, 0.12, 0.42), 6))
	beam.position = Vector3(6.0, 14.5, -8.0)
	beam.rotation = Vector3(-0.50, 0.0, -0.38)
	_dot.add_child(beam)
	_dot.global_position = ground(pp() + (boss.global_position - pp()).limit_length(3.0))
	for i: int in range(2):
		var p := Node3D.new()
		p.add_child(thing(paw_mesh(), ChunkBurst.toon(0.0, 3.2)))
		add_child(p)
		p.visible = false
		_paws.append(p)
	after(0.75, _slap)


func _tick(delta: float) -> void:
	var to: Vector3 = pp() - _dot.global_position
	to.y = 0.0
	_v = _v.lerp(to.normalized() * minf(to.length() * 5.0, 9.5), 1.0 - exp(-6.0 * delta))
	var j := Vector3(sin(t * 23.0), 0, cos(t * 19.0)) * 0.9
	_dot.global_position = ground(_dot.global_position + (_v + j) * delta)
	if boss.has_method("watch"):
		boss.call("watch", _dot.global_position)


func _slap() -> void:
	var total: int = 11 if rage else 8
	if _n >= total:
		after(0.55, func() -> void: end(0.0))
		return
	var i: int = _n % 2
	_n += 1
	var k: float = float(_n) / total
	var sec: float = lerpf(0.80, 0.62, k)
	var at: Vector3 = ground(_dot.global_position)
	zone(DangerZone.Shape.DISC, at, Vector3.BACK, {"radius": R}, sec, 14, "paw", func(_hit: bool) -> void: _land(at))
	_swing(_paws[i], at, sec, -1.0 if i == 0 else 1.0)
	after(lerpf(0.86, 0.50, k), _slap)


## 抬起来悬在上面，最后那一下才猛地拍下去
func _swing(paw: Node3D, at: Vector3, sec: float, side: float) -> void:
	paw.visible = true
	paw.rotation = Vector3(0.55, side * 0.16, side * -0.10)
	paw.global_position = at + Vector3(side * 5.0, 15.0, -6.0)
	var tw: Tween = paw.create_tween()
	tw.tween_property(paw, "global_position", at + Vector3(side * 0.4, 5.4, -0.8), sec - 0.20).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(paw, "global_position", at, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.08)
	tw.parallel().tween_property(paw, "rotation:x", 0.0, 0.12).set_delay(0.08)
	tw.tween_property(paw, "scale", Vector3(1.14, 0.70, 1.14), 0.04)
	tw.tween_property(paw, "scale", Vector3.ONE, 0.10)
	tw.tween_property(paw, "global_position", at + Vector3(side * 3.0, 17.0, -7.0), 0.24).set_ease(Tween.EASE_IN)
	tw.tween_callback(paw.hide)


func _land(at: Vector3) -> void:
	snd("cat_paw", 3.0)
	FX.add_trauma(0.30)
	FX.spawn_landing_ring(at, R)
	FX.spawn_dust(at + Vector3.UP * 0.2, Vector3.UP, 12, Palette.RUBBLE_DUST, Vector3(1.4, 0.1, 1.4))
	ChunkBurst.burst(self, at + Vector3.UP * 0.3, 8, [Color("#8a8f99"), Color("#b6bac2")], 0.26, 5.0, 6.0, 1.6, 0.7)
	smash(at, R * 0.8)
	if flat(boss.global_position, at) < R + 0.7:
		_dot.visible = false
		snd("cat_huh", 4.0)
		FX.trigger_hitstop(0.10)
		FX.add_trauma(0.4)
		FX.spawn_sparks(boss.global_position + Vector3.UP * 3.0, Vector3.UP, 26, Color("#ffe066"))
		tell("它把自己拍懵了！", 1.8)
		end(3.0)


func _near_more(_pos: Vector3) -> bool:
	return false

class_name Inequality
extends BigMove
## 数学课本·不等式：地上画坐标轴和曲线，曲线一侧涂满就整片炸。跨过曲线站到没涂的那边。
## 每一题都保证主角一开始站在会炸的那边，离安全的地方四步以内。

const SH: Shader = preload("res://boss/extra/big/inequality.gdshader")
const TEXT: Array = [["y > sin x", "y < sin x"], ["y < |x| − 3", "y > |x| − 3"], ["x² + y² > 16", "x² + y² < 16"], ["xy > 0", "xy < 0"], ["y > x² − 3", "y < x² − 3"], ["sin x · sin y > 0", "sin x · sin y < 0"]]

var _mat: ShaderMaterial
var _plane: MeshInstance3D
var _word: Label3D
var _kind: int = 0
var _flip: float = 1.0
var _org := Vector3.ZERO
var _left: float = -1.0
var _dur: float = 1.0
var _bag: Array[int] = []


func _go() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SH
	_mat.render_priority = 2
	_mat.set_shader_parameter("tint", tint)
	var pm := PlaneMesh.new()
	pm.size = Vector2(76, 56)
	_plane = thing(pm, _mat)
	add_child(_plane)
	_plane.visible = false
	_word = ExtraBossBase._label("", Color("#fff6e0"), Color("#1c1320"), 150, 0.010)
	_word.outline_size = 44
	add_child(_word)
	_bag = [0, 1, 2, 3, 4, 5]
	_bag.shuffle()
	after(0.9, func() -> void: _ask(0))


## 和着色器里的 f 一模一样，改一边要改另一边
func f(p: Vector2) -> float:
	match _kind:
		0: return p.y - 3.0 * sin(p.x * 0.62)
		1: return absf(p.x) * 0.9 - 3.0 - p.y
		2: return p.length() - 4.2
		3: return signf(p.x * p.y) * minf(absf(p.x), absf(p.y))
		4: return p.y - p.x * p.x * 0.16 + 3.0
	return sin(p.x * 0.72) * sin(p.y * 0.72) * 2.2


func _bad(at: Vector3) -> bool:
	return f(Vector2(at.x - _org.x, -(at.z - _org.z))) * _flip > 0.0


## 从 at 往外找最近的安全点有多远
func _to_safe(at: Vector3) -> float:
	for r: int in range(1, 14):
		for q: int in range(16):
			var g: Vector3 = at + Vector3(cos(TAU * q / 16.0), 0, sin(TAU * q / 16.0)) * r * 0.5
			if not _bad(g):
				return r * 0.5
	return 99.0


func _ask(i: int) -> void:
	if i >= (5 if rage else 4):
		after(0.2, func() -> void: end(0.0))
		return
	_kind = _bag[i % _bag.size()]
	_flip = 1.0 if randf() < 0.5 else -1.0
	var here: Vector3 = pp()
	for tries: int in range(40): # 原点挪到：主角在会炸的一边，而且走得出去
		_org = here + Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.0, 4.0))
		if tries == 25:
			_flip = -_flip
		var far: float = _to_safe(here) if _bad(here) else 99.0
		if far >= 1.5 and far <= 4.5:
			break
	if not _bad(here):
		_flip = -_flip
	_dur = 1.75 if i == 0 else 1.45
	_left = _dur
	_plane.visible = true
	_plane.global_position = ground(here) + Vector3.UP * 0.075
	for kv: Array in [["kind", _kind], ["flip", _flip], ["org", Vector2(_org.x, _org.z)], ["k", 0.0], ["boom", 0.0], ["fade", 1.0], ["draw", 0.0]]:
		_mat.set_shader_parameter(kv[0], kv[1])
	create_tween().tween_method(func(v: float) -> void: _mat.set_shader_parameter("draw", v), 0.0, 1.0, 0.35)
	_word.text = String(TEXT[_kind][0 if _flip > 0.0 else 1])
	_word.visible = true
	_word.global_position = here + Vector3(0, 0.6, -5.6)
	tell("%s 的地方会炸" % _word.text, _dur)
	snd("chalk_draw", 2.0, 0.95 + randf() * 0.1)
	after(_dur, func() -> void: _boom(i))


func _boom(i: int) -> void:
	_left = -1.0
	_mat.set_shader_parameter("k", 1.0)
	snd("chalk_boom", 2.0)
	FX.add_trauma(0.35)
	if _bad(pp()):
		hurt(14, _org, "ineq")
	else:
		snd("chalk_ok", -2.0)
	var spots: int = 0
	for q: int in range(40):
		var at: Vector3 = pp() + Vector3(randf_range(-13, 13), 0, randf_range(-8, 7))
		if spots < 9 and _bad(at):
			spots += 1
			ChunkBurst.burst(self, ground(at) + Vector3.UP * 0.2, 4, [Color("#fff6e0"), tint], 0.22, 4.0, 8.0, 0.4, 0.7)
			FX.spawn_dust(ground(at) + Vector3.UP * 0.2, Vector3.UP, 5, Color("#f3ead6"), Vector3(0.8, 0.1, 0.8))
			smash(at, 1.4)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("boom", v), 1.0, 0.0, 0.30)
	tw.parallel().tween_method(func(v: float) -> void: _mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.32).set_delay(0.06)
	_word.visible = false
	after(0.42, func() -> void: _ask(i + 1))


func _tick(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		_mat.set_shader_parameter("k", clampf(1.0 - _left / _dur, 0.0, 1.0))


func _near_more(pos: Vector3) -> bool:
	return _left > 0.0 and _left < 0.4 and _bad(pos)

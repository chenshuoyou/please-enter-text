class_name MisprintField
extends RefCounted
## 地上那层套印：画面在着色器里，这边存同一份数，用来算主角踩没踩在黑里。

var mat: ShaderMaterial
var pat: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var org: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var cov: Array[float] = [0.0, 0.0, 0.0]
var cir: Array[Vector4] = []
var rct: Array[Vector4] = []
var press: Array[float] = [0.0, 0.0, 0.0, 0.0]


func _init(m: ShaderMaterial) -> void:
	mat = m
	cir.resize(12)
	rct.resize(6)
	push()


func ok() -> bool:
	return is_instance_valid(mat.get_meta("node"))


func push() -> void:
	mat.set_shader_parameter("pat", pat)
	mat.set_shader_parameter("org", org)
	mat.set_shader_parameter("cov", cov)
	mat.set_shader_parameter("cir", cir)
	mat.set_shader_parameter("rct", rct)
	mat.set_shader_parameter("press", press)


static func _value(k: int, o: Vector2, per: float, p: Vector2) -> float:
	match k:
		1:
			return p.dot(o) / per
		2:
			return p.distance_to(o) / per
		3:
			return atan2(p.y - o.y, p.x - o.x) / TAU * per
	return 0.0


## 设一版花样；cover 这个点一定在墨里（逼着人挪窝）
func set_pat(i: int, k: int, o: Vector2, per: float, duty: float, cover: Vector2, ang: float = 0.0) -> void:
	if k == 4:
		org[i] = cover + Vector2.from_angle(randf() * TAU) * per * duty * 0.35
		pat[i] = Vector4(4, per, duty, ang)
		return
	org[i] = o
	pat[i] = Vector4(k, per, duty, fposmod(duty * randf_range(0.35, 0.65) - _value(k, o, per, cover), 1.0))


func ink(i: int, p: Vector2) -> bool:
	var q: Vector4 = pat[i]
	var k: int = int(q.x)
	if k == 0:
		return false
	if k == 4:
		var r: Vector2 = (p - org[i]).rotated(q.w) / q.y
		return Vector2(fposmod(r.x + 0.5, 1.0) - 0.5, fposmod(r.y + 0.5, 1.0) - 0.5).length() < q.z
	return fposmod(_value(k, org[i], q.y, p) + q.w, 1.0) < q.z


func black(p: Vector2) -> bool:
	return ink(0, p) and ink(1, p) and ink(2, p)


func in_set(j: int, p: Vector2) -> bool:
	for i: int in range(3):
		var c: Vector4 = cir[i * 4 + j]
		if p.distance_to(Vector2(c.x, c.y)) > c.z - 0.15:
			return false
	return true


func in_tracks(p: Vector2, half_w: float) -> bool:
	for i: int in range(3):
		var on: bool = false
		for j: int in range(2):
			var r: Vector4 = rct[i * 2 + j]
			if r != Vector4.ZERO:
				var e := Vector2(r.z - r.x, r.w - r.y)
				var q: Vector2 = p - Vector2(r.x, r.y)
				on = on or (q - e * clampf(q.dot(e) / maxf(e.length_squared(), 0.001), 0.0, 1.0)).length() < half_w
		if not on:
			return false
	return true

class_name MisprintBody
extends ToyBody
## 错版先生：三块版印出来的纸人。纸片零件挂在关节上，掉头像翻纸一样翻过去；粉黄蓝三块版各晃各的。

const K := 0.0050
const SRC := "res://boss/grand/misprint/"
var mask := Vector3.ONE: # 只留哪几块版（分身用）
	set(v):
		mask = v
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("mask", v)
var slip: float = 1.0 # 错得多厉害；0 = 套准了
var _slip: float = 1.0
var _walk: float = 0.0
var _turn: float = 0.0
var _jam: float = 0.0
var jam: bool = false


func _build() -> void:
	lean_back = 0.62
	stiff = 240.0
	poses = {
		"stand": {"ar": Vector3(0, 0, 0.35), "al": Vector3(0, 0, -0.30)},
		"point": {"ar": Vector3(0, 0, 1.9), "al": Vector3(0, 0, -0.6), "torso": Vector3(0, 0, -0.10), "head": Vector3(0, 0, 0.12)},
		"raise": {"ar": Vector3(0, 0, 2.75), "al": Vector3(0, 0, -2.6), "torso": [Vector3(0, 0, 0.05), Vector3(0, 0.12, 0)], "head": Vector3(0, 0, -0.15)},
		"slam": {"ar": Vector3(0, 0, 0.75), "al": Vector3(0, 0, -0.9), "torso": [Vector3(0, 0, 0.14), Vector3(0, -0.55, 0)], "head": Vector3(0, 0, 0.18), "ll": Vector3(0, 0, -0.75), "lr": Vector3(0, 0, 0.75)},
		"dash": {"ar": Vector3(0, 0, 1.45), "al": Vector3(0, 0, 0.9), "torso": Vector3(0, 0, -0.42), "head": Vector3(0, 0, 0.18), "ll": Vector3(0, 0, -0.9), "lr": Vector3(0, 0, 0.5)},
		"bow": {"ar": Vector3(0, 0, -0.9), "al": Vector3(0, 0, -1.2), "torso": Vector3(0, 0, -0.5), "head": Vector3(0, 0, -0.3)},
		"limp": {"ar": Vector3(0, 0, 0.1), "al": Vector3(0, 0, -0.1), "torso": [Vector3(0, 0, 0.32), Vector3(0, -0.5, 0)], "head": Vector3(0, 0, 0.5), "ll": Vector3(0, 0, -0.55), "lr": Vector3(0, 0, 0.6)},
	}
	var ll: Node3D = joint("ll", Vector3(-0.27, 2.0, -0.04))
	_quad("leg", Vector2(100, 24), ll)
	var lr: Node3D = joint("lr", Vector3(0.23, 2.0, -0.02))
	_quad("leg", Vector2(100, 24), lr)
	var torso: Node3D = joint("torso", Vector3(0, 1.62, 0))
	var al: Node3D = joint("al", Vector3(-0.62, 1.55, -0.05), torso)
	_quad("arm_l", Vector2(150, 60), al).scale.x = -1.0
	_quad("torso", Vector2(240, 415), torso)
	var head: Node3D = joint("head", Vector3(0, 1.62, 0.05), torso)
	_quad("head", Vector2(210, 520), head)
	var ar: Node3D = joint("ar", Vector3(0.62, 1.55, 0.09), torso)
	_quad("arm_r", Vector2(150, 60), ar)


func _quad(id: String, pivot: Vector2, to: Node3D) -> MeshInstance3D:
	var tex: Texture2D = load(SRC + id + ".png")
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/misprint/plate.gdshader")
	m.render_priority = 4
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("mask", mask)
	m.set_shader_parameter("flash", 0.0)
	m.set_shader_parameter("fade", 1.0)
	mats.append(m)
	var q := QuadMesh.new()
	q.size = Vector2(tex.get_width(), tex.get_height()) * K
	var mi: MeshInstance3D = ToyKit.part(q, m, Vector3((tex.get_width() * 0.5 - pivot.x) * K, (pivot.y - tex.get_height() * 0.5) * K, 0), to)
	mi.set_meta("px", Vector2(1.0 / tex.get_width(), 1.0 / tex.get_height()))
	m.set_meta("px", Vector2(1.0 / tex.get_width(), 1.0 / tex.get_height()))
	return mi


func tick(delta: float) -> void:
	super.tick(delta)
	var want: float = 0.0 if look.x > -0.15 and (look.x > 0.15 or _turn < 0.5) else 1.0
	_turn = move_toward(_turn, want, delta * 4.5)
	basis = Basis(Vector3.RIGHT, -lean_back) * Basis(Vector3.UP, smoothstep(0.0, 1.0, _turn) * PI + spin)
	_jam = move_toward(_jam, 1.0 if jam else 0.0, delta * 6.0)
	if _jam > 0.0: # 卡纸：一折一折
		basis = basis.scaled_local(Vector3(1.0 + 0.10 * _jam, 1.0 - 0.38 * _jam - 0.05 * sin(t * 22.0) * _jam, 1.0))


func _anim(delta: float) -> void:
	_walk += delta * (2.4 + speed * 2.1) * (1.0 if speed > 0.4 else 0.0)
	var k: float = clampf(speed / 3.0, 0.0, 1.0) if _pose == "stand" else 0.0
	(joints["ll"] as Node3D).rotation.z += sin(_walk) * 0.42 * k
	(joints["lr"] as Node3D).rotation.z -= sin(_walk) * 0.42 * k
	var torso: Node3D = joints["torso"]
	torso.position.y += absf(cos(_walk)) * 0.14 * k + sin(t * 2.0) * 0.02
	torso.rotation.z += sin(_walk) * 0.05 * k
	(joints["head"] as Node3D).rotation.z += sin(t * 1.6) * 0.04 - sin(_walk) * 0.06 * k
	_slip = lerpf(_slip, slip, 1.0 - exp(-7.0 * delta))
	var a: float = floor(t * 5.0) # 一格一格地抖，像印刷机
	var o0 := Vector2(sin(a * 1.7) * 2.0 - 6.0, cos(a * 2.3) * 2.0 + 3.0)
	var o1 := Vector2(sin(a * 2.9 + 1.0) * 2.0 + 4.0, cos(a * 1.3) * 2.0 - 5.0)
	var o2 := Vector2(sin(a * 1.1 + 2.0) * 2.0 + 6.0, cos(a * 2.7 + 1.0) * 2.0 + 4.0)
	for m: ShaderMaterial in mats:
		var px: Vector2 = m.get_meta("px")
		m.set_shader_parameter("o0", o0 * px * _slip)
		m.set_shader_parameter("o1", o1 * px * _slip)
		m.set_shader_parameter("o2", o2 * px * _slip)

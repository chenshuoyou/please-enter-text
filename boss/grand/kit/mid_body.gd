class_name MidBody
extends ToyBody
## 几位特殊 Boss 共用的腿脚：两条短腿，走路一颠一颠。身子挂在 waist 关节上。

var hip: float = 0.7 # 胯有多高
var wide: float = 0.6
var _walk: float = 0.0
var _leg: Array[MeshInstance3D] = []
var _foot: Array[Node3D] = []
var shake: float = 0.0


func _feet(leg: Material, shoe: Mesh, shoe_m: Material, r: float = 0.13) -> void:
	for s: float in [-1.0, 1.0]:
		_leg.append(add(ToyKit.tube(r, r, 1.0, 8), leg, Vector3.ZERO, self))
		var f := Node3D.new()
		add_child(f)
		add(shoe, shoe_m, Vector3(0, 0.18, 0.10), f)
		_foot.append(f)


func _anim(delta: float) -> void:
	_walk += delta * (3.0 + speed * 1.9) * (1.0 if speed > 0.4 else 0.0)
	var k: float = clampf(speed / 3.0, 0.0, 1.0)
	var waist: Node3D = joints["waist"]
	waist.position.y += absf(sin(_walk)) * 0.18 * k + sin(t * 2.4) * 0.03
	waist.rotation.z += sin(_walk) * 0.10 * k
	if shake > 0.0:
		waist.position += Vector3(sin(t * 71.0), 0.0, cos(t * 83.0)) * 0.10 * shake
		waist.rotation.z += sin(t * 60.0) * 0.07 * shake
	for i: int in range(_foot.size()):
		var s: float = -1.0 if i == 0 else 1.0
		var ph: float = _walk + PI * i
		var f := Vector3(wide * s, maxf(0.0, sin(ph)) * 0.5 * k, cos(ph) * 0.5 * k)
		_foot[i].position = f
		_foot[i].rotation.x = -maxf(0.0, sin(ph)) * 0.4 * k
		ToyKit.link(_leg[i], f + Vector3(0, 0.25, 0), waist.position + waist.basis * Vector3(wide * 0.8 * s, 0.08, 0))

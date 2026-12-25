class_name ToyRig
extends BossRig
## 让零件搭的身子（ToyBody）也能当贴图 Boss 的立体模型用：接口和 BossRig 一样，Boss 代码不用改。

var toy: ToyBody


static func of(b: ToyBody) -> ToyRig:
	var r := ToyRig.new()
	r.toy = b
	r.add_child(b)
	return r


func setup(_scene: PackedScene, h: float, _lift: float, p_kind: String = "toy") -> void:
	height = h
	kind = p_kind


func set_param(_k: String, _v: Variant) -> void:
	pass


func play(p: String) -> void:
	if p != pose:
		t = 0.0
	pose = p
	toy.pose(p)


func tick(dt: float, speed: float, face: float, _gaze_off: float = 0.0) -> void:
	t += dt
	yaw = face
	toy.look = Vector3(sin(face), 0.0, cos(face))
	toy.speed = absf(speed)
	toy.tick(dt)


func place(roll: float, flash: Color, alpha: float, mad: bool, _hole: Vector3 = Vector3.ZERO) -> void:
	basis = Basis(Vector3.BACK, roll)
	toy.set_flash(flash.a > 0.25)
	toy.set_fade(alpha)
	if "mad" in toy:
		toy.set("mad", mad)


func bone_at(n: String, local: Vector3 = Vector3.ZERO) -> Vector3:
	var j: Node3D = toy.joints.get(n) as Node3D
	return to_local(j.global_transform * local) if j != null else Vector3(0.0, height * 0.6, 0.0) + local

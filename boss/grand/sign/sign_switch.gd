class_name SignSwitch
extends Node3D
## 停电时唯一亮着的东西：电闸箱。打三下，闸推上去，来电。

signal done()
var left: int = 3
var _hit: BigTarget
var _m: Node3D
var _lever: Node3D
var _lamp: ShaderMaterial
var _t: float = 0.0
var _kick: float = 0.0
var _over: bool = false


func _ready() -> void:
	_hit = BigTarget.new()
	add_child(_hit)
	_hit.setup(1.15, 3.0, _on_hit)
	_m = Node3D.new()
	add_child(_m)
	ToyKit.part(ToyKit.box(0.3, 1.0, 0.3), ToyKit.mat(Color("#5a5480"), 0.05), Vector3(0, 0.5, 0), _m)
	ToyKit.part(ToyKit.box(1.7, 1.9, 0.8, 0.14), ToyKit.mat(Color("#e8b820"), 0.06), Vector3(0, 1.85, 0), _m)
	ToyKit.part(ToyKit.box(1.30, 1.45, 0.06, 0.08), ToyKit.mat(Color("#2a2342"), 0.0), Vector3(0, 1.85, 0.42), _m)
	_lamp = ToyKit.mat(Color("#45ff9a"), 0.0, {"pat": 4})
	ToyKit.part(ToyKit.ball(0.17), _lamp, Vector3(0.42, 2.38, 0.46), _m)
	_lever = Node3D.new()
	_lever.position = Vector3(-0.05, 1.75, 0.46)
	_m.add_child(_lever)
	ToyKit.part(ToyKit.box(0.16, 0.8, 0.16), ToyKit.mat(Color("#d8d4e6"), 0.03), Vector3(0, 0.35, 0.06), _lever)
	ToyKit.part(ToyKit.ball(0.2), ToyKit.mat(Color("#ff3b30"), 0.035), Vector3(0, 0.8, 0.08), _lever)
	_lever.rotation.z = -2.2
	var l: Label3D = ToyKit.text("电闸", 0.62, Color("#45ff9a"), Color("#06281a"), 9)
	l.position = Vector3(0, 3.25, 0.2)
	l.no_depth_test = true
	_m.add_child(l)
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	_m.rotation.z = sin(_t * 26.0) * 0.14 * _kick
	_lamp.set_shader_parameter("lit", 1.0 if sin(_t * 9.0) > 0.0 else 0.35)


func _on_hit(_amount: int, _dir: Vector3) -> void:
	if _over or _kick > 0.55:
		return
	left -= 1
	_kick = 1.0
	FX.spawn_sparks(global_position + Vector3.UP * 2.0, Vector3.UP, 16, Color("#ffe27a"))
	SFX.play("electric_hit", 0.0, 1.0 + 0.15 * (3 - left))
	create_tween().tween_property(_lever, "rotation:z", -2.2 + 2.2 * (3 - left) / 3.0, 0.12)
	if left > 0:
		return
	_over = true
	_hit.off()
	done.emit()


func leave() -> void:
	if _over and scale.x < 0.9:
		return
	_over = true
	_hit.off()
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_callback(queue_free)

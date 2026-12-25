class_name BigTarget
extends CharacterBody3D
## 压场招里能被主角打到的东西（停在地上的大球、小分身）。放进 Boss 组里，玩家的所有攻击都认得它。

var r: float = 1.0
var cb: Callable # (伤害, 方向) -> void
var on: bool = true


func setup(radius: float, tall: float, on_hit: Callable) -> void:
	r = radius
	cb = on_hit
	collision_layer = 128
	collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = tall
	c.shape = s
	c.position.y = tall * 0.5
	add_child(c)
	add_to_group(&"maodie_boss")


func off() -> void:
	on = false
	collision_layer = 0
	if is_in_group(&"maodie_boss"):
		remove_from_group(&"maodie_boss")


func is_defeated() -> bool:
	return not on


func is_invulnerable() -> bool:
	return not on


func get_hit_radius() -> float:
	return r


func is_telegraphing_near(_pos: Vector3) -> bool:
	return false


func take_damage(amount: int, hit_dir: Vector3, _hit_pos: Vector3 = Vector3.ZERO, _label: String = "", _heavy: bool = false) -> bool:
	if not on:
		return false
	cb.call(amount, hit_dir)
	return true

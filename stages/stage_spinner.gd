class_name StageSpinner
extends Node3D
## 慢慢转的东西（风车叶片）
@export var speed: float = 0.7

func _process(delta: float) -> void:
	rotate_z(-speed * delta)

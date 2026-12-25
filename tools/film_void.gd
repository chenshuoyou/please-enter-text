extends Node3D
## 录片尾背景用：只留封面的虚空，不要标题和菜单


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	add_child(VoidWorld.new())

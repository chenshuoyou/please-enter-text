class_name PolyMask
extends Control
## 画一个多边形当遮罩，子节点只在多边形里显示（头像裁进头像框用）。

var points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY


func _draw() -> void:
	if points.size() >= 3:
		draw_colored_polygon(points, Color.WHITE)

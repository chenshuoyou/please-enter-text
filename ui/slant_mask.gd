class_name SlantMask
extends Control
## 画一个平行四边形当遮罩，子节点被裁在里面。

var slant_px: float = 6.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY


func _draw() -> void:
	draw_colored_polygon(P5Theme.slant(Rect2(Vector2.ZERO, size), slant_px), Color.WHITE)

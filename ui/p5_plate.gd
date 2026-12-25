class_name P5Plate
extends Control
## HUD 背后的红黑斜切底板（带网点），让左上分数区和左下状态区"贴"在一块板子上。
## mode 0 = 左上，1 = 左下。铺满全屏，只在角落画。

@export var mode: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if mode == 0:
		draw_texture_rect(P5Kit.BANNER, Rect2(-46.0, -86.0, 680.0, 300.0), false)
	else:
		draw_texture_rect(P5Kit.BANNER, Rect2(-50.0, size.y - 250.0, 800.0, 352.0), false)

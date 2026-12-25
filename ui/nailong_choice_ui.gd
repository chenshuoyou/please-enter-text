extends PoincareChoiceUI
signal accepted()
signal rejected()


class P5BegSpotlight extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 152.0)

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.52
		# 背后斜切猩红剪纸菱带 + 网点，突出求饶贴纸
		draw_set_transform(Vector2(cx, cy), deg_to_rad(-2.2), Vector2.ONE)
		var local_r := Rect2(-190.0, -36.0, 380.0, 74.0)
		draw_colored_polygon(P5Theme.slant(local_r.grow(3.0), 22.0), P5_CREAM)
		draw_colored_polygon(P5Theme.slant(local_r, 22.0), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.88))
		P5Theme.draw_halftone(self, Rect2(-168.0, -30.0, 336.0, 60.0), Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.25), 7.0, 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	super._ready()
	# 直接复用 P5 选项对话框框架，换为奶蛙求饶图与奶蛙文案。
	_tag_ribbon.text = "NAIWA · YOUR CHOICE"
	_title_view.text = "别打了别打了……"
	_desc_label.text = "收下属于你的生肖奶蛙，还是获得九种形态的轮盘？"
	var spotlight := P5BegSpotlight.new()
	var art := TextureRect.new()
	art.texture = preload("res://ui/kit/nailong/misc/beg.png")
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spotlight.add_child(art)
	_vbox.add_child(spotlight)
	_vbox.move_child(spotlight, 2)
	rewind_chosen.connect(func(): accepted.emit())
	accept_zero_chosen.connect(func(): rejected.emit())


func open_nailong() -> void:
	open_choice(true)
	_rewind_btn.text = "【1】接受求饶 · 属于你自己的奶蛙"
	_zero_btn.text = "【2】拒绝求饶 · 获得奶蛙轮盘"

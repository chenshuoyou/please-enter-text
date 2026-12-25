extends Node3D
## 立体字自检：数字和公式的正面是不是完整的
func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#24443c")
	add_child(env)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 0, 12)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.0
	var y: float = 4.4
	for s: String in ["0123456789", "eiπ F=ma E=mc²", "5050 G?", "1+2+3 ∑"]:
		var mi: MeshInstance3D = SageFx.glyph(s, Color("#4fc3ff"), 1.5, 0.26, 3.4)
		add_child(mi)
		mi.position.y = y
		mi.rotation = Vector3(-0.2, 0.25, 0)
		y -= 2.2
	var it: MeshInstance3D = SageFx.integral(9.0, Color("#ffc833"))
	add_child(it)
	it.rotation = Vector3(PI * 0.5 - 0.3, PI * 0.5, 0) 
	it.position = Vector3(-4.0, -4.2, 0)
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_jpg("D:/ai/claude_work/worlds/snap/play/glyph.jpg", 0.92)
	get_tree().quit()

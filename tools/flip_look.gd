extends Node3D
## 看立体课本翻一页的全过程：上排立着，中排躺在地上，下排从侧面低角度看。--book=math|physics --out=图
func _ready() -> void:
	var a := {"book": "math", "out": "book.png"}
	for s: String in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#5c6a66")
	add_child(env)
	var n: int = 6
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = n * 6.6 / get_viewport().get_visible_rect().size.aspect()
	cam.position = Vector3(0, 0, 60)
	cam.make_current()
	for r: int in range(3):
		for i: int in range(n):
			var g := Node3D.new() # 整格转成镜头俯角，等于从那个角度看
			add_child(g)
			g.position = Vector3((i - (n - 1) * 0.5) * 6.6, (1 - r) * 5.4, 0)
			g.rotation = Vector3(deg_to_rad(58.0), 0, 0) if r < 2 else Vector3(deg_to_rad(12.0), 0, 0)
			var b := BookRig.new()
			g.add_child(b)
			b.setup(a["book"])
			b.want_open = 1.0
			b.want_lie = 0.0 if r == 0 else 1.0
			b.lean = 0.6
			b.snap()
			b._at = 1
			b._show(1, 1)
			for q: int in range(20):
				b.tick(0.016, Color(1, 1, 1, 0))
			if i > 0: # 第一格没在翻，后面依次翻到 0.08 … 落稳
				b.flip = 1.0
				b.want_flip = 1.0
				b._wait = 0.0
				b.tick(0.0, Color(1, 1, 1, 0))
				b._leaf["k"] = [0.0, 0.16, 0.36, 0.60, 0.86, 0.999][i]
				b.tick(0.0 if i < 5 else 0.02, Color(1, 1, 1, 0))
	for q: int in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a["out"])
	get_tree().quit()

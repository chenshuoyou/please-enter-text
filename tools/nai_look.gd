extends Node3D
## 看奶龙每个姿势的立体样子：--list=phase1,moves/kick … --out=图 [--yaw=0] [--cols=6] [--squash=]
func _ready() -> void:
	var a := {"list": "", "out": "nai.png", "cols": "6", "head": "", "top": "0"}
	for s: String in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#a8b4b0")
	add_child(env)
	var list: PackedStringArray = a["list"].split(",")
	if a["list"] == "":
		list = PackedStringArray(NaiSkin.MAP.keys())
	var cols: int = int(a["cols"])
	var rows: int = ceili(list.size() / float(cols))
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows * 5.8, cols * 5.5 / get_viewport().get_visible_rect().size.aspect())
	cam.rotation = Vector3(-deg_to_rad(58.0), 0, 0)
	cam.position = cam.basis.z * 60.0
	cam.make_current()
	var pl := Node3D.new()
	pl.add_to_group(&"player")
	add_child(pl)
	pl.position = Vector3(0, 0, 40)
	if a["head"] != "":
		var h: float = deg_to_rad(float(a["head"]))
		pl.position = Vector3(sin(h), 0, cos(h)) * 400.0
	for i: int in range(list.size()):
		var c: int = i % cols
		var r: int = i / cols
		var act := Node3D.new()
		add_child(act)
		act.position = Vector3((c - (cols - 1) * 0.5) * 5.4, 0, ((r - (rows - 1) * 0.5) * 5.6 + 1.2) / sin(deg_to_rad(58.0)))
		var sp: Sprite3D = NailongVisual.sticker(act, list[i], 4.2, false)
		NaiSkin.wrap(sp, act, 4.2, 0.69)
	await get_tree().create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a["out"])
	get_tree().quit()

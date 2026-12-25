extends Node3D
## 看立体 Boss 的动作：-- --kind=plaster --h=5.2 --shots=idle@1,thrust@0.5 --yaw=0 --out=路径
func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return a.get_slice("=", 1)
	return d
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#c9bfa9"))
	var kind: String = _arg("kind", "plaster")
	var h: float = float(_arg("h", "5.2"))
	var shots: PackedStringArray = _arg("shots", "idle@1").split(",")
	var cols: int = int(_arg("cols", "4"))
	var w: float = float(_arg("w", "6.5"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rows: int = ceili(float(shots.size()) / cols)
	cam.size = rows * w
	cam.rotation.x = -deg_to_rad(58.0)
	var fwd: Vector3 = -cam.basis.z
	for i: int in range(shots.size()):
		var q: PackedStringArray = shots[i].split("@")
		var r := BossRig.new()
		add_child(r)
		r.setup(load((_arg("dir", "res://boss/art_boss") + "/%s/model.glb") % kind), h, 0.0, kind)
		r.position = cam.basis * Vector3((i % cols - (cols - 1) * 0.5) * w, -(floori(float(i) / cols) - (rows - 1) * 0.5) * w - h * 0.32, 0.0)
		var y: float = deg_to_rad(float(q[2]) if q.size() > 2 else float(_arg("yaw", "0")))
		for k: int in range(60):
			r.tick(1.0 / 60.0, 3.0 if q[0] == "run" else 0.0, y)
		if _arg("cut", "") != "":
			r.set_param("cut", float(_arg("cut", "0")))
		r.play(q[0])
		r.t = 0.0
		for k: int in range(int(float(q[1]) * 60.0)):
			r.tick(1.0 / 60.0, 3.0 if q[0] == "run" else 0.0, y)
			r.place(0.0, Color(1, 1, 1, 0), 1.0, q[0] == "rage")
		r.tick(0.001, 3.0 if q[0] == "run" else 0.0, y)
	cam.position = -fwd * 60.0
	cam.far = 200.0
	for i: int in range(6): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_arg("out", ""), 0.92)
	get_tree().quit()

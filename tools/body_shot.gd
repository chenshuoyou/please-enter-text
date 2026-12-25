extends Node3D
## 给代码搭出来的 Boss 拍照：-- --who=mountain|client [--sheet=路径]。证件照存进 art_boss，sheet 是各种样子的检查图
func _ready() -> void:
	var who: String = "client"
	var sheet: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--who="):
			who = a.trim_prefix("--who=")
		if a.begins_with("--sheet="):
			sheet = a.trim_prefix("--sheet=")
	var sv := SubViewport.new()
	sv.size = Vector2i(1024, 1024)
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_4X
	sv.own_world_3d = true
	add_child(sv)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 9.4 if who == "mountain" else 7.4
	sv.add_child(c)
	c.look_at_from_position(Vector3(0, 9.0, 16.0), Vector3(0, 2.2, 0))
	if who == "mountain":
		var b := TerrainBody.new()
		b.flat = 0.0
		sv.add_child(b)
		for i: int in range(150):
			b.look = Vector3(0.0, 0, 1.0)
			b.tick(0.016, Vector3.ZERO)
		await _shot(sv, "res://boss/art_boss/mountain/idle.png", true)
		get_tree().quit()
		return
	var toys: Dictionary = {"sign": "point", "inker": "point", "misprint": "point", "heat": "aim", "amoeba": "stand", "illusion": "stand", "clock": "stand", "vend": "stand", "chat": "point", "eraser": "stand"}
	if toys.has(who):
		await _toy(sv, c, who, toys[who], sheet)
		get_tree().quit()
		return
	var h := ClientHand.new()
	sv.add_child(h)
	if sheet == "":
		h.snap("point")
		h.face_now(Vector3(-0.75, 0, 0.8))
		h.tick(0.001)
		await _shot(sv, "res://boss/art_boss/client/idle.png", true)
		get_tree().quit()
		return
	var ids: Array = ClientHand.POSES.keys()
	var out: Image = Image.create(4 * 360, 4 * 360, false, Image.FORMAT_RGBA8)
	out.fill(Color("#e9e6df"))
	for i: int in range(16):
		h.speed = 0.0
		if i < ids.size():
			h.snap(ids[i])
			h.face_now(Vector3(0.45, 0, 1.0))
		else: # 走路几帧
			h.snap("stand")
			h.face_now(Vector3(1, 0, 0.35))
			h.speed = 4.0
			for j: int in range(9 * (i - ids.size()) + 6):
				h.tick(0.016)
		h.tick(0.001)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = sv.get_texture().get_image()
		im.resize(360, 360, Image.INTERPOLATE_LANCZOS)
		out.blend_rect(im, Rect2i(0, 0, 360, 360), Vector2i(i % 4, i / 4) * 360)
	out.save_png(sheet)
	print("检查图 ", ids)
	get_tree().quit()


func _shot(sv: SubViewport, out: String, crop: bool) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im: Image = sv.get_texture().get_image()
	if crop:
		im = im.get_region(im.get_used_rect())
	im.save_png(ProjectSettings.globalize_path(out))
	print("拍好 ", im.get_size())


## 零件搭的身子：没给 sheet 就拍证件照，给了就把每个姿势和走路几帧拼一张
func _toy(sv: SubViewport, c: Camera3D, who: String, pose_id: String, sheet: String) -> void:
	var b: ToyBody = (load("res://boss/grand/%s/%s_body.gd" % [who, who]) as GDScript).new()
	sv.add_child(b)
	c.size = 7.6
	c.look_at_from_position(Vector3(0, 10.0, 15.0), Vector3(0, 2.4, 0))
	if sheet == "":
		b.look = Vector3(0.25, 0, 1.0)
		b.snap(pose_id)
		for i: int in range(40):
			b.tick(0.016)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://boss/art_boss/" + who))
		await _shot(sv, "res://boss/art_boss/%s/idle.png" % who, true)
		return
	var ids: Array = b.poses.keys()
	var out: Image = Image.create(5 * 360, 3 * 360, false, Image.FORMAT_RGBA8)
	out.fill(Color("#b9b4c4"))
	for i: int in range(15):
		b.snap(ids[i] if i < ids.size() else "stand")
		b.speed = 0.0 if i < ids.size() else 4.0
		b.look = Vector3(0.4, 0, 1.0) if i < ids.size() else Vector3(1.0, 0, 0.3)
		for j: int in range(30 if i < ids.size() else 9):
			b.tick(0.016)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = sv.get_texture().get_image()
		im.resize(360, 360, Image.INTERPOLATE_LANCZOS)
		out.blend_rect(im, Rect2i(0, 0, 360, 360), Vector2i(i % 5, i / 5) * 360)
	out.save_png(sheet)
	print("检查图 ", ids)

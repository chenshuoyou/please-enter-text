extends Node3D
## 把立体武器渲成透明贴图，给贴图版主角拿在手里：-- --out=文件夹（每张 高 = 模型长 × 1.08）
func _ready() -> void:
	var out: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	for id: String in HeroWeapon.IDS:
		for s: String in ["", "_evo"]:
			var vp := SubViewport.new()
			vp.own_world_3d = true
			vp.transparent_bg = true
			vp.msaa_3d = Viewport.MSAA_8X
			vp.size = Vector2i(288 if id != "flail" else 480, 415)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(vp)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 1.08
			vp.add_child(cam)
			cam.position = Vector3(0, 0.5 - float(HeroWeapon.GRIP[id]), 5.0)
			var w: HeroWeapon = HeroWeapon.make(id + s)
			vp.add_child(w)
			w.rotation.y = 0.42
			if id == "flail": # 球垂在旁边
				w.set_process(false)
				w.hang(Vector3(0.40, -0.52, 0.05))
			for i: int in range(6): await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im: Image = vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			im.save_png("%s/%s%s.png" % [out, id, s])
			vp.queue_free()
	get_tree().quit()

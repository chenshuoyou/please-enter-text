extends Node3D
## 立体武器总览：-- --out=路径
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#c9bfa9"))
	var ids: PackedStringArray = ["bat", "bat_evo", "sledgehammer", "sledgehammer_evo", "katana", "katana_evo", "pan", "pan_evo", "fish", "fish_evo", "flail", "flail_evo", "chainsaw", "chainsaw_evo"]
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.0
	cam.rotation.x = -deg_to_rad(30.0)
	cam.position = cam.basis.z * 30.0
	for i: int in range(ids.size()):
		for k: int in range(3):
			var w: Node3D = HeroWeapon.make(ids[i])
			add_child(w)
			w.position = cam.basis * Vector3((i % 7 - 3) * 1.13 + (k - 1) * 0.36, 1.05 - floori(i / 7.0) * 2.5 + (0.0 if k < 2 else 0.0), 0) + Vector3(0, -0.3, 0)
			w.rotation = Vector3([0.0, 0.0, 0.25][k], [0.0, 0.9, 2.4][k], 0.0)
			w.scale = Vector3.ONE * 1.55
	for i: int in range(30): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): get_viewport().get_texture().get_image().save_jpg(a.trim_prefix("--out="), 0.92)
	get_tree().quit()

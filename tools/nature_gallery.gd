extends Node
## 看植物建模用：--id=世界 --snap=文件。一排树加灌木石头，不进游戏
func _ready() -> void:
	var id: String = "real"
	var out: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--id="): id = a.trim_prefix("--id=")
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	get_window().size = Vector2i(1200, 420)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8f9aa0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#b8c4e0")
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	add_child(sun)
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	(g.mesh as PlaneMesh).size = Vector2(40, 20)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#a8b09a")
	g.material_override = gm
	add_child(g)
	var tris: int = 0
	var w: Dictionary = NatureSkin.WORLDS[id]
	var list: Array = []
	var t0: int = Time.get_ticks_msec()
	for i: int in range((w["trees"] as Array).size()): list.append([NatureSkin.tree_mesh(id, i), 3.0])
	var t1: int = Time.get_ticks_msec()
	list.append([NatureSkin.bush_mesh(id, 0), 2.0])
	list.append([NatureSkin.rock_mesh(id, 2), 1.7])
	for q: Array in w["ground"]: list.append([NatureSkin.ground_mesh(id, q[0]), 1.1])
	for q: String in ["fence", "lamp", "bench", "bed", "stone", "trash", "mail", "vend"]: list.append([StreetSkin.mesh_of(id, q), 2.5 if q != "lamp" else 2.0])
	var x: float = 0.0
	for m: Array in list:
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.material_override = MeshKit.material(bool(w.get("unshaded", false)))
		add_child(mi)
		mi.position = Vector3(x + float(m[1]) * 0.5, 0, 0)
		if m[0] == StreetSkin.mesh_of(id, "lamp"):
			var bl := MeshInstance3D.new()
			bl.mesh = StreetSkin.mesh_of(id, "bulb")
			bl.material_override = MeshKit.material(true)
			mi.add_child(bl)
		x += m[1]
		if (m[0] as ArrayMesh).get_surface_count() > 0:
			tris += (m[0] as ArrayMesh).surface_get_array_len(0) / 3
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(x * 0.5, 9.5, 12.5)
	cam.look_at(Vector3(x * 0.5, 1.4, 0))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = x + 0.5
	print("[Gallery] %s 树 %d ms，总三角 %d" % [id, t1 - t0, tris])
	for i: int in range(6): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out, 0.9)
	get_tree().quit()

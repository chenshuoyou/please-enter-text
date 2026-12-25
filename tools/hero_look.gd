extends Node3D
## 主角大招的实体摆在一起看颜色：俯角和局内一样。--out=图片 --bg=底色

func _ready() -> void:
	var out: String = "res://_shots/hero_look.png"
	var bg: String = "#c9c8c6"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--bg="): bg = a.trim_prefix("--bg=")
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 17.0
	cam.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	cam.position = cam.basis.z * 40.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(bg)
	add_child(env)
	var at := func(x: float, y: float) -> Vector3: return cam.basis.x * x + cam.basis.y * y
	var pm: MeshInstance3D = HeroFx.body(self, "palm")
	pm.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.1).scaled_local(Vector3.ONE * 5.0), at.call(-10.5, 2.5))
	HeroFx.param(pm, "tail_from", 0.40)
	HeroFx.param(pm, "tail_to", 1.05)
	HeroFx.Flames.make(self, 70).follow(pm, "palm", 120.0, 0.36, 0.34, 0.28)
	var fs: MeshInstance3D = HeroFx.body(self, "fist")
	fs.global_transform = Transform3D(HeroFx.facing(Vector3(1, 0, 0.2)).scaled_local(Vector3.ONE * 5.0), at.call(-9.5, -5.0))
	HeroFx.param(fs, "tail_from", 0.16)
	HeroFx.param(fs, "tail_to", 0.90)
	HeroFx.Flames.make(self, 50).follow(fs, "fist", 80.0, 0.42, 0.30, 0.0)
	var b: HeroFx.Bird = HeroFx.Bird.make(self)
	b.global_transform = Transform3D(HeroFx.facing(Vector3(1, 0, -0.2)).scaled_local(Vector3.ONE * 3.4), at.call(-1.0, 3.2))
	HeroFx.Flames.make(self, 80).follow(b.mesh, "bird", 230.0, 0.34, 0.26, 0.15).rise = Vector3(-5.0, 1.6, 1.0)
	var d: HeroFx.Dragon = HeroFx.Dragon.make(self)
	d.global_transform = Transform3D(HeroFx.profile(cam, Vector3.RIGHT).scaled_local(Vector3.ONE * 4.6), at.call(9.0, 3.0))
	d.open(1.0)
	HeroFx.Flames.make(self, 60).follow(d.mesh, "dragon", 90.0, 0.34, 0.30, 0.45)
	for i: int in range(4):
		var holder := Node3D.new()
		add_child(holder)
		holder.position = at.call(-3.0 + 4.0 * i, -5.6)
		var arc := SlashArc.new()
		holder.add_child(arc)
		arc.update_arc(["slash_light", "slash_heavy", "slash_light", "slash_spin"][i], [0.40, 0.45, 0.40, 0.5][i], 1.9, -PI * 0.5, 1.0, false, ["bat", "sledgehammer", "katana", "flail"][i])
	await get_tree().create_timer(0.75).timeout
	HeroFx.shock(self, at.call(13.0, -5.4), 2.6, 1.0, 1.6)
	HeroFx.needles(self, at.call(13.0, -5.4), 10, 0.6, 3.4, 0.34, 1.0)
	await get_tree().create_timer(0.30).timeout
	get_viewport().get_texture().get_image().save_jpg(out, 0.93)
	get_tree().quit()

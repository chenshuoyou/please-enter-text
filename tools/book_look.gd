extends Node3D
## 课本 Boss 的几招单独摆出来看（激光、闪电、欧拉圈、禁武圈、减速圈、归零圈）。--out=图片前缀

func _ready() -> void:
	var out: String = "res://_shots/book_look"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 34.0
	cam.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	cam.position = cam.basis.z * 60.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8f9a94")
	add_child(env)
	FX.set_vfx_layer(self) if FX.has_method("set_vfx_layer") else FX.set("_vfx_layer", self)
	var owner_n := Node3D.new()
	add_child(owner_n)
	owner_n.position = Vector3(-27, 0, -12)
	var z := func(n: Node3D) -> Node3D:
		add_child(n)
		return n
	(z.call(TextbookAttacks.EinsteinLaserNode.new()) as TextbookAttacks.EinsteinLaserNode).setup_laser(owner_n, null, Vector3(1, 0, 0.15))
	for i: int in range(3):
		(z.call(TextbookAttacks.MaxwellLightningBolt.new()) as TextbookAttacks.MaxwellLightningBolt).setup_bolt(Vector3(2 + i * 5.0, 0, -10), 0.4 * i, 0.12 * i, null)
	(z.call(TextbookAttacks.EulerIdentityNode.new()) as TextbookAttacks.EulerIdentityNode).setup_euler(Vector3(21, 0, -9), null)
	(z.call(TextbookAttacks.FermatMarginZone.new()) as TextbookAttacks.FermatMarginZone).setup_margin(Vector3(-22, 0, 9), null)
	(z.call(TextbookAttacks.RelativitySlowZone.new()) as TextbookAttacks.RelativitySlowZone).setup_zone(Vector3(-9, 0, 9), null)
	(z.call(TextbookAttacks.UltimateZoneNode.new()) as TextbookAttacks.UltimateZoneNode).setup_ultimate_zone(Vector3(6, 0, 10), 5.0, true)
	(z.call(TextbookAttacks.UltimateZoneNode.new()) as TextbookAttacks.UltimateZoneNode).setup_ultimate_zone(Vector3(20, 0, 10), 5.0, false)
	var last: float = 0.0
	for s: Array in [[0.45, "a"], [0.70, "b"], [0.92, "c"], [1.45, "d"]]:
		await get_tree().create_timer(float(s[0]) - last).timeout
		last = float(s[0])
		get_viewport().get_texture().get_image().save_jpg(out + "_" + String(s[1]) + ".jpg", 0.93)
	get_tree().quit()

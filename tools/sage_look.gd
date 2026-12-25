extends Node3D
## 看十四位智者的模型：--close 近看正面，否则用游戏镜头的角度
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var close: bool = a.has("--close")
	var yaw: float = 0.0
	var out: String = "D:/ai/claude_work/worlds/snap/play/sage.jpg"
	for s: String in a:
		if s.begins_with("--yaw="): yaw = deg_to_rad(float(s.trim_prefix("--yaw=")))
		if s.begins_with("--out="): out = s.trim_prefix("--out=")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8d95a0")
	add_child(env)
	var ids: Array = SageRig.SPEC.keys()
	var rigs: Array[SageRig] = []
	for i: int in range(ids.size()):
		var r := SageRig.new()
		add_child(r)
		r.setup(ids[i])
		r.position = Vector3((i % 7 - 3) * 2.5, 0, (i / 7) * (5.0 if not close else 0.0))
		if close: r.position = Vector3((i % 7 - 3) * 1.95, -(i / 7) * 3.5, 0)
		r.rotation.y = yaw
		rigs.append(r)
	var c := Camera3D.new()
	add_child(c)
	if close:
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = 7.6
		c.look_at_from_position(Vector3(0, 0.6, 20), Vector3(0, -0.15, 0))
	else:
		c.fov = 28
		c.look_at_from_position(Vector3(0, 21.2, 13.2 + 2.5), Vector3(0, 1.0, 2.5))
	for f: int in range(30):
		for r: SageRig in rigs: r.tick(0.016)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out, 0.93)
	get_tree().quit()

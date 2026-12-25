extends Node3D
## 刀光预览：三种挥法各取 6 个时刻并排，存一张图就退出。

func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 15.0
	cam.position = Vector3(12.5, 20.0, 19.0)
	cam.rotation_degrees = Vector3(-52.0, 0.0, 0.0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#3d3a38")
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var row: int = 0
	for kind: String in ["slash_light", "slash_heavy", "slash_spin"]:
		for k: int in range(6):
			var holder := Node3D.new()
			add_child(holder)
			holder.position = Vector3(float(k) * 5.0, 0.0, float(row) * 6.0 - 3.0)
			var arc := SlashArc.new()
			holder.add_child(arc)
			arc.update_arc(kind, [0.08, 0.22, 0.4, 0.55, 0.7, 0.86][k], 2.0, -PI * 0.5, 1.0, kind == "slash_spin")
		row += 1
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("res://_shots/slash_preview.png")
	get_tree().quit()

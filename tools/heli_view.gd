extends Node3D
## 直升机外观自检：六个角度拍一张，另拍一张游戏视角
func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#c9cbd2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.6, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 13.0
	add_child(cam)
	var all: Array[HeliVisual] = []
	for i: int in range(6):
		var v := HeliVisual.new()
		v.transport = i == 5
		add_child(v)
		v.build()
		all.append(v)
	var out: String = "D:/ai/claude_work/worlds/snap/play/heli"
	for shot: Array in [[58.0, "game"], [12.0, "low"]]:
		var pitch: float = deg_to_rad(shot[0])
		cam.rotation = Vector3(-pitch, 0, 0)
		cam.position = cam.basis.z * 30.0
		for i: int in range(6):
			all[i].position = cam.basis.x * (-7.4 + 7.4 * (i % 3)) + cam.basis.y * (3.0 - 6.2 * (i / 3))
			all[i].rotation.y = [0.6, 1.57, 2.6, -0.6, 3.14, -1.2][i]
		for k: int in range(8):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [out, shot[1]], 0.92)
	get_tree().quit()

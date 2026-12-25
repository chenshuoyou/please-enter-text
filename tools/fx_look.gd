extends Node3D
## 主角几个立体大特效摆一排拍照。--weak：模拟手机显卡算不准大数的 sin（大过一点就当 0），用来重现手机上的毛病。
## 跑法：res://tools/fx_look.tscn -- --hero3d --out=图片路径 [--weak]

const OLD := "fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453)"


func _ready() -> void:
	var out: String = "user://fx.png"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	if OS.get_cmdline_user_args().has("--weak"):
		var inc: ShaderInclude = load("res://fx/hero/light.gdshaderinc")
		print("[特效] 换成手机那种 sin：", inc.code.contains(OLD))
		inc.code = inc.code.replace(OLD, "fract((abs(dot(p, vec2(127.1, 311.7))) > 1500.0 ? 0.0 : sin(dot(p, vec2(127.1, 311.7)))) * 43758.5453)")
	if OS.get_cmdline_user_args().has("--all"): # 把全部着色器都编一遍，写错的会在日志里报 SHADER ERROR
		var n: int = _walk("res://")
		await get_tree().create_timer(1.0).timeout
		print("[特效] 编过 %d 个着色器" % n)
		get_tree().quit()
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pair="): # 换写法前后对比：文件夹里有 list.txt 和改之前的着色器，每格左旧右新
			await _pairs(a.trim_prefix("--pair="), out)
			return
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8f9398")
	add_child(env)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 6.5, 7.0)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.3, 0.0))
	RenderingServer.global_shader_parameter_set(&"hero_at", Vector3(-1.7, 0.6, 1.6))
	var x: float = -5.0
	for n: String in ["palm", "lion", "dragon", "bird", "fist"]:
		var at := Node3D.new()
		at.position = Vector3(x, 0.0, 0.0)
		at.scale = Vector3.ONE * 1.5
		add_child(at)
		if n == "dragon":
			HeroFx.Dragon.make(at)
			at.rotation.y = -PI * 0.5
		else:
			HeroFx.body(at, n)
		x += 2.5
	await get_tree().create_timer(4.0).timeout
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _pairs(dir: String, out: String) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.2
	cam.position = Vector3(0, 0, 10)
	add_child(cam)
	var i: int = 0
	for f: String in FileAccess.get_file_as_string(dir + "/list.txt").split("\n", false):
		for k: int in range(2):
			var sh: Shader = load("res://" + f)
			if k == 0:
				sh = Shader.new()
				sh.code = FileAccess.get_file_as_string(dir + "/" + f.replace("/", "_"))
			var m := ShaderMaterial.new()
			m.shader = sh
			for u: Dictionary in sh.get_shader_uniform_list(): # 没图的地方塞一张花纹，不然一片白看不出来
				if u["type"] == TYPE_OBJECT and String(u["hint_string"]).contains("Texture2D"):
					m.set_shader_parameter(u["name"], load("res://icon.svg") if ResourceLoader.exists("res://icon.svg") else null)
			var at := Vector2(i % 8 * 160 + 4 + k * 76, i / 8 * 118 + 4)
			if sh.get_mode() == Shader.MODE_CANVAS_ITEM:
				var c := ColorRect.new()
				c.position = at
				c.size = Vector2(74, 110)
				c.material = m
				add_child(c)
			elif sh.get_mode() == Shader.MODE_SPATIAL:
				var q := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.74, 1.10, 0.4)
				q.mesh = b
				q.position = Vector3((at.x + 37.0 - 640.0) / 100.0, (360.0 - at.y - 55.0) / 100.0, 0.0)
				q.material_override = m
				add_child(q)
		i += 1
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0.0)
	add_child(sun)
	await get_tree().create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _walk(dir: String) -> int:
	var n: int = 0
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			var m := ShaderMaterial.new()
			m.shader = load(dir + f)
			m.shader.get_shader_uniform_list()
			if m.shader.get_mode() == Shader.MODE_CANVAS_ITEM:
				var c := ColorRect.new()
				c.size = Vector2(4, 4)
				c.material = m
				add_child(c)
			elif m.shader.get_mode() == Shader.MODE_SPATIAL:
				var q := MeshInstance3D.new()
				q.mesh = QuadMesh.new()
				q.material_override = m
				add_child(q)
			n += 1
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not d.begins_with("_"):
			n += _walk(dir + d + "/")
	return n

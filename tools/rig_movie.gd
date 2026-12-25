extends Node3D
## 录立体 Boss 的连续动作（看流不流畅）：--write-movie 出片.avi --fixed-fps 30 … -- --kind=plaster --h=5.2 --list=idle@1.2,run@2,thrust@1.6
## 地面格子按移动速度往后滚，脚滑不滑一眼看得出来
var r: BossRig
var plan: Array = []
var at: int = -1
var left: float = 0.0
var speed: float = 0.0
var ground: ShaderMaterial
var off: float = 0.0
var mv: float = 3.8


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#c9bfa9"))
	var h: float = float(_arg("h", "5.2"))
	mv = float(_arg("speed", "3.8"))
	for s: String in _arg("list", "idle@1").split(","):
		plan.append([s.get_slice("@", 0), float(s.get_slice("@", 1))])
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(_arg("w", "10.5"))
	cam.rotation.x = -deg_to_rad(58.0)
	cam.position = cam.basis.z * 60.0 + Vector3(0, h * 0.42, -h * 0.42)
	cam.far = 200.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var g := MeshInstance3D.new()
	g.mesh = pm
	ground = ShaderMaterial.new()
	ground.shader = Shader.new()
	ground.shader.code = "shader_type spatial; render_mode unshaded; uniform float off; varying vec3 p; void vertex(){p=VERTEX;} void fragment(){ vec2 q=fract((p.xz+vec2(0.0,-off))/1.5); float l=step(q.x,0.03)+step(q.y,0.03); ALBEDO=mix(vec3(0.60,0.56,0.47),vec3(0.42,0.38,0.31),min(l,1.0)); }"
	g.material_override = ground
	g.position.y = -0.02
	add_child(g)
	var kind: String = _arg("kind", "plaster")
	r = BossRig.new()
	add_child(r)
	r.setup(load((_arg("dir", "res://boss/art_boss") + "/%s/model.glb") % kind), h, 0.0, kind)
	for i: int in range(60):
		_step(1.0 / 60.0)


func _step(dt: float) -> void:
	r.tick(dt, speed, deg_to_rad(float(_arg("yaw", "0"))))
	r.place(0.0, Color(1, 1, 1, 0), 1.0, r.pose == "rage")


func _process(dt: float) -> void:
	left -= dt
	if left <= 0.0:
		at += 1
		if at >= plan.size():
			get_tree().quit()
			return
		left = plan[at][1]
		speed = mv if plan[at][0] == "run" else 0.0
		r.play("idle" if plan[at][0] == "run" else plan[at][0])
	off -= speed * dt
	ground.set_shader_parameter("off", off)
	_step(dt * 0.5)
	_step(dt * 0.5)

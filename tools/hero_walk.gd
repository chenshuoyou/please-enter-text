extends Node3D
## 录立体主角跑步：和游戏同一个俯角，真的用 PlayerSprite。脚本化走位：站 → 右跑 → 急转左 → 斜下 → 停 → 往上 → 停。
## --write-movie 出片.avi --fixed-fps 60 … tools/hero_walk.tscn -- --size=4.5 [--weapon=bat] [--slow=1]

var ps: Node3D
var holder: CharacterBody3D
var cam: Camera3D
var t: float = 0.0
var pos := Vector3.ZERO
var vel := Vector3.ZERO
const PLAN: Array = [[0.5, Vector3.ZERO], [1.3, Vector3(1, 0, 0)], [1.0, Vector3(-1, 0, 0)], [1.0, Vector3(0.7, 0, 0.7)], [0.7, Vector3.ZERO], [1.0, Vector3(0, 0, -1)], [1.0, Vector3(0, 0, 1)], [0.8, Vector3.ZERO]]


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#c9bfa9"))
	cam = Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(_arg("size", "4.5"))
	cam.rotation.x = -deg_to_rad(58.0)
	cam.far = 200.0
	cam.current = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	var g := MeshInstance3D.new()
	g.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded; varying vec3 p; void vertex(){p=VERTEX;} void fragment(){ vec2 q=fract(p.xz); float l=step(q.x,0.02)+step(q.y,0.02); ALBEDO=mix(vec3(0.62,0.58,0.49),vec3(0.44,0.40,0.33),min(l,1.0)); }"
	g.material_override = m
	g.position.y = -0.02
	add_child(g)
	holder = CharacterBody3D.new()
	add_child(holder)
	ps = (load("res://player/player_sprite.gd") as GDScript).new() as Node3D
	holder.add_child(ps)
	ps.call("set_held_weapon", _arg("weapon", "bat"), false)


func _process(dt: float) -> void:
	t += dt
	var want := Vector3.ZERO
	var s: float = t
	var done: bool = true
	for q: Array in PLAN:
		if s < float(q[0]):
			want = (q[1] as Vector3).normalized() * float(_arg("speed", "6.0"))
			done = false
			break
		s -= float(q[0])
	if done:
		get_tree().quit()
		return
	vel = vel.move_toward(want, (55.0 if want != Vector3.ZERO else 45.0) * dt)
	pos += vel * dt
	holder.velocity = vel
	holder.global_position = pos
	ps.call("set_move_speed", vel.length())
	if _arg("hit", "") != "" and t > 0.8 and fmod(t, 0.6) < dt: # 边跑边打
		ps.call("set_aim_dir", vel.normalized() if vel.length() > 0.5 else Vector3.BACK)
		ps.call("play", "swing", 0.36)
	if vel.length() > 0.3:
		if absf(vel.x) > 0.5: ps.call("set_facing", CharacterSprite.Facing.RIGHT if vel.x > 0.0 else CharacterSprite.Facing.LEFT)
		else: ps.call("set_facing", CharacterSprite.Facing.FRONT if vel.z > 0.0 else CharacterSprite.Facing.BACK)
		ps.call("play", "run")
	else:
		ps.call("play", "idle")
	cam.position = pos + Vector3(0, 0.9, 0) + cam.basis.z * 40.0

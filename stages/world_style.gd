class_name WorldStyle
extends Node3D
## 画风：调灯光和色调，在镜头前挂滤镜，管「画慢慢画出来」和「擂台外压暗」。

const POST: Shader = preload("res://stages/world_post.gdshader")
const MODERN: Shader = preload("res://stages/world_post_modern.gdshader")
const IDS := ["real", "pop", "ink", "grid", "star", "chalk", "crayon", "monet", "ukiyo", "onebit"]

var mat: ShaderMaterial
var _quad: MeshInstance3D


func setup(cam: Camera3D, env_nodes: Dictionary, world_id: String) -> void:
	var def: Dictionary = WorldDefs.get_def(world_id)
	var env: Environment = (env_nodes["world_env"] as WorldEnvironment).environment
	var sun: DirectionalLight3D = env_nodes["sun"]
	var fill: DirectionalLight3D = env_nodes["fill"]
	env.background_color = def["bg"]
	env.ambient_light_color = def["ambient"]
	env.ambient_light_energy = def["ambient_e"]
	env.fog_enabled = false
	sun.light_color = def["sun"]
	sun.light_energy = def["sun_e"]
	fill.light_energy = def["fill_e"]
	if world_id != "real":
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.glow_intensity = 0.35
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.25
		env.ssao_intensity = 1.0
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_white = 1.6
		env.tonemap_exposure = 1.0
	mat = ShaderMaterial.new()
	var modern: bool = WorldSamples.IDS.has(world_id)
	mat.shader = MODERN if modern else POST
	mat.render_priority = -128
	mat.set_shader_parameter("style", 20 + WorldSamples.IDS.find(world_id) if modern else IDS.find(String(def.get("look", world_id))))
	mat.set_shader_parameter("bg", def["bg"])
	mat.set_shader_parameter("map_half", Vector2(StageLayout.HALF_W, StageLayout.HALF_D))
	mat.set_shader_parameter("arena_k", 0.0)
	mat.set_shader_parameter("plaza", Vector2(StageLayout.PLAZA.size.x, StageLayout.PLAZA.size.y) * 0.5)
	mat.set_shader_parameter("road_w", StageLayout.ROAD_W)
	var painted: bool = bool(def.get("ground", false)) and WorldDefs.ground_tex(world_id, 0) != null
	mat.set_shader_parameter("painted", painted)
	if painted:
		for i: int in range(4):
			mat.set_shader_parameter("gt%d" % i, WorldDefs.ground_tex(world_id, i))
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	_quad.mesh = q
	_quad.material_override = mat
	_quad.extra_cull_margin = 16384.0
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.position = Vector3(0.0, 0.0, -1.0)
	cam.add_child(_quad)


func _process(_delta: float) -> void:
	var who: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if who != null and mat != null:
		mat.set_shader_parameter("hero", Vector2(who.global_position.x, who.global_position.z))


func set_rooms(buildings: Array) -> void:
	var v := PackedVector4Array()
	for b: Dictionary in buildings:
		var r: Rect2 = b["world_bounds"]
		if v.size() < 16:
			v.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	var n: int = v.size()
	v.resize(16)
	mat.set_shader_parameter("rooms", v)
	mat.set_shader_parameter("room_n", n)


## 画从主角脚下开始往外画出来
func play_reveal(center: Vector3, sec: float = 2.2) -> void:
	mat.set_shader_parameter("reveal_center", Vector2(center.x, center.z))
	mat.set_shader_parameter("reveal", 0.5)
	var tw: Tween = create_tween()
	tw.tween_property(mat, "shader_parameter/reveal", 75.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: mat.set_shader_parameter("reveal", 999.0))


## 直接定颜色画到多远
func set_ink(center: Vector3, r: float) -> void:
	mat.set_shader_parameter("reveal_center", Vector2(center.x, center.z))
	mat.set_shader_parameter("reveal", r)


## 反过来：颜色从四周收回去，画被抽空
func play_erase(center: Vector3, sec: float = 0.9) -> Tween:
	mat.set_shader_parameter("reveal_center", Vector2(center.x, center.z))
	mat.set_shader_parameter("reveal", 40.0)
	var tw: Tween = create_tween()
	tw.tween_property(mat, "shader_parameter/reveal", -8.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tw


func set_arena(rect: Rect2, on: bool) -> void:
	var c: Vector2 = rect.get_center()
	mat.set_shader_parameter("arena", Vector4(c.x, c.y, rect.size.x * 0.5, rect.size.y * 0.5))
	var tw: Tween = create_tween()
	tw.tween_property(mat, "shader_parameter/arena_k", 1.0 if on else 0.0, 0.8)

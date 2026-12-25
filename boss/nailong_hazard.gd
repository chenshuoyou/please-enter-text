extends Node3D
var player: Node3D
var age := 0.0
var tick := 0.0
var damage := 1
var radius := 1.0
var slow := 1.0
var friendly := false

func setup(pos: Vector3, p_player: Node3D, color: Color, p_radius: float, p_damage: int, p_slow := 1.0, p_friendly := false) -> void:
	global_position = pos
	player = p_player
	damage = p_damage
	radius = p_radius
	slow = p_slow
	friendly = p_friendly
	if NaiFx.on():
		NaiFx.pool(self, radius, color, color == Color.RED, Tuning.NAILONG_HAZARD_DURATION)
		return
	var disc := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = 0.035
	disc.mesh = cylinder
	disc.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	add_child(disc)

func _process(delta: float) -> void:
	age += delta
	tick -= delta
	if tick <= 0:
		tick = Tuning.NAILONG_HAZARD_TICK
		if friendly:
			for cop: Node in get_tree().get_nodes_in_group("police"):
				if cop.global_position.distance_to(global_position) < radius and not cop.is_dead():
					cop.take_weapon_hit(Vector3.ZERO, global_position, damage)
		else:
			NailongVisual.hit_player(player, global_position, radius, damage, slow)
	if age > Tuning.NAILONG_HAZARD_DURATION or RunState.run_ended:
		queue_free()

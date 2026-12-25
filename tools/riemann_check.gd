extends Node3D
## 自检：黎曼之柱只挡敌人不挡主角。主角、警察各从一侧往柱子里走
func _ready() -> void:
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(60, 1, 60)
	cs.shape = bx
	floor_.position.y = -0.5
	floor_.collision_layer = 1
	floor_.add_child(cs)
	add_child(floor_)
	var rm := TextbookAttacks.RiemannSumNode.new()
	add_child(rm)
	rm.setup_riemann(Vector3.ZERO, 0.0, null, true)
	var tall_x: float = 0.0
	for c: Dictionary in rm._cols:
		if not bool(c["safe"]):
			tall_x = c["x"]
	await get_tree().physics_frame
	await get_tree().physics_frame
	for m: Array in [["主角", 1 | 4 | 32, false], ["警察", 1 | 2 | 4 | 32, true]]:
		var b := CharacterBody3D.new()
		var s := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.6
		s.shape = cap
		s.position.y = 0.85
		b.add_child(s)
		b.collision_mask = m[1]
		add_child(b)
		b.global_position = Vector3(tall_x, 0.02, 4.0)
		for i: int in range(90):
			b.velocity = Vector3(0, 0, -6)
			b.move_and_slide()
			await get_tree().physics_frame
		var stopped: bool = b.global_position.z > 0.5
		print("[riemann] %s 停在 z=%.2f %s" % [m[0], b.global_position.z, "对" if stopped == bool(m[2]) else "错"])
		b.queue_free()
	get_tree().quit()

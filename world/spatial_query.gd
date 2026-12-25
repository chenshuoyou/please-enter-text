class_name SpatialQuery
extends RefCounted

# 用一次物理形状查询找出某个范围内的家具和墙板，代替遍历全图几千个节点。
# 返回 {"breakables": Array, "wall_panels": Array}。（Claude 加，修帧率）


static func nearby_targets(world: World3D, center: Vector3, half_x: float, half_z: float) -> Dictionary:
	var out := {"breakables": [], "wall_panels": []}
	if world == null:
		return out
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(half_x * 2.0, 0.1), 6.0, maxf(half_z * 2.0, 0.1))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, Vector3(center.x, 2.0, center.z))
	q.collision_mask = 0xFFFFFFFF
	q.collide_with_areas = false
	var hits: Array[Dictionary] = world.direct_space_state.intersect_shape(q, 96)
	var seen: Dictionary = {}
	for h: Dictionary in hits:
		var n_v: Variant = h.get("collider")
		var depth: int = 0
		while depth < 4 and is_instance_valid(n_v) and n_v is Node:
			var n: Node = n_v as Node
			var nid: int = n.get_instance_id()
			if seen.has(nid):
				break
			if n.is_in_group(&"breakables"):
				seen[nid] = true
				(out["breakables"] as Array).append(n)
				break
			if n.is_in_group(&"wall_panels"):
				seen[nid] = true
				(out["wall_panels"] as Array).append(n)
				break
			n_v = n.get_parent()
			depth += 1
	return out


static func segment_targets(world: World3D, a: Vector3, b: Vector3, margin: float) -> Dictionary:
	var c := (a + b) * 0.5
	return nearby_targets(world, c, absf(a.x - b.x) * 0.5 + margin, absf(a.z - b.z) * 0.5 + margin)

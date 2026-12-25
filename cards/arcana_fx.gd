class_name ArcanaFX
extends RefCounted

# 塔罗牌效果的画面：头顶图标、落雷、光柱、镰刀、剑光、日轮。只管好看，不算伤害。
# 所有节点自己用 Tween 收尾，挂在 FX 的特效层下。

const _SUN_SHADER: Shader = preload("res://cards/sun_aura.gdshader")
const _GLOW_SHADER: Shader = preload("res://cards/arcana_glow.gdshader")


static func layer(fallback: Node3D) -> Node3D:
	var v: Node3D = FX.get_vfx_layer()
	if is_instance_valid(v):
		return v
	return fallback.get_parent() as Node3D if is_instance_valid(fallback) else null


static func _flat_mat(col: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 无光照材质不吃自发光，亮度直接乘进颜色里（超过 1 的部分会泛光）
	m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, col.a)
	return m


static func _mesh_node(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func flash_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, sec: float) -> void:
	if parent == null:
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, sec)
	tw.tween_callback(l.queue_free)


# === 头顶图标：牌面小图弹一下 ===
static func card_icon(host: Node3D, arcana_id: int, slot: int) -> void:
	var sp := Sprite3D.new()
	sp.texture = ArcanaDefs.get_thumb(arcana_id)
	sp.pixel_size = 0.0025 if StageRun.active else 0.0036
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.render_priority = 20
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(sp)
	var x: float = [0.0, 0.85, -0.85][slot % 3]
	sp.position = Vector3(x, 2.35, 0.0)
	sp.scale = Vector3.ONE * 0.2
	var tw: Tween = sp.create_tween()
	tw.tween_property(sp, "scale", Vector3.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "scale", Vector3.ONE, 0.08)
	tw.tween_interval(0.45)
	tw.tween_property(sp, "position:y", 2.95, 0.22)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.22)
	tw.tween_callback(sp.queue_free)


# === 塔：天雷 ===
static func lightning(parent: Node3D, ground: Vector3, col: Color) -> void:
	if parent == null:
		return
	var top := ground + Vector3(randf_range(-1.6, 1.6), 13.0, randf_range(-3.0, -1.0))
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = Vector3.ZERO
	var pts: Array[Vector3] = [top]
	var segs: int = 13
	for i: int in range(1, segs):
		var p: Vector3 = top.lerp(ground, float(i) / float(segs))
		pts.append(p + Vector3(randf_range(-0.85, 0.85), randf_range(-0.35, 0.35), randf_range(-0.3, 0.3)))
	pts.append(ground)
	var outer: StandardMaterial3D = _flat_mat(Color(col, 0.55), 2.2)
	var core: StandardMaterial3D = _flat_mat(Color(1.0, 0.98, 1.0, 1.0), 4.0)
	_mesh_node(root, _ribbon(pts, 0.19), outer)
	_mesh_node(root, _ribbon(pts, 0.07), core)
	# 两根小分叉
	for b: int in [4, 7, 9]:
		var tip: Vector3 = pts[b] + Vector3(randf_range(-2.2, 2.2), randf_range(-2.0, -1.0), randf_range(-0.6, 0.6))
		_mesh_node(root, _ribbon([pts[b], pts[b].lerp(tip, 0.5) + Vector3(0.2, 0.1, 0.0), tip], 0.07), core)
	flash_light(parent, ground + Vector3(0.0, 1.8, 0.0), col, 14.0, 9.0, 0.28)
	var tw: Tween = root.create_tween()
	tw.tween_interval(0.05)
	tw.tween_property(root, "visible", false, 0.0)
	tw.tween_interval(0.03)
	tw.tween_property(root, "visible", true, 0.0)
	tw.tween_property(core, "albedo_color:a", 0.0, 0.16)
	tw.parallel().tween_property(outer, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(root.queue_free)
	FX.spawn_sparks(ground + Vector3(0.0, 0.2, 0.0), Vector3.UP, 22, col)
	FX.spawn_dust(ground + Vector3(0.0, 0.15, 0.0), Vector3.UP, 10, Palette.RUBBLE_DUST, Vector3(0.7, 0.2, 0.7))
	FX.spawn_scorch_decal(ground, 0.9)


static func _ribbon(pts: Array, half_w: float) -> ImmediateMesh:
	# 朝镜头方向立着的带子：横向铺开即可（镜头固定俯视，不用逐帧转）
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d: Vector3 = b - a
		var side: Vector3 = d.cross(Vector3(0.0, 0.62, 0.78)).normalized() * half_w
		for v: Vector3 in [a - side, a + side, b + side, b + side, b - side, a - side]:
			im.surface_add_vertex(v)
	im.surface_end()
	return im


# === 审判：地面预警圈 + 光柱 ===
static func judge_mark(parent: Node3D, ground: Vector3, radius: float, sec: float, col: Color) -> void:
	if parent == null:
		return
	var tor := TorusMesh.new()
	tor.inner_radius = radius - 0.09
	tor.outer_radius = radius
	tor.rings = 40
	tor.ring_segments = 4
	var mat: StandardMaterial3D = _flat_mat(Color(col, 0.9), 1.5)
	var mi: MeshInstance3D = _mesh_node(parent, tor, mat)
	mi.global_position = ground + Vector3(0.0, 0.06, 0.0)
	mi.scale = Vector3(1.5, 0.3, 1.5)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.0, 0.3, 1.0), sec)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(mi.queue_free)


static func pillar(parent: Node3D, ground: Vector3, radius: float, col: Color) -> void:
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = ground
	var mats: Array[ShaderMaterial] = []
	for k: int in range(2):
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius * [0.92, 0.45][k]
		cyl.bottom_radius = radius * [0.92, 0.45][k]
		cyl.height = 14.0
		cyl.radial_segments = 32
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = _GLOW_SHADER
		m.set_shader_parameter("tint", Color("#ffcf5a") if k == 0 else Color(1.0, 1.0, 0.95))
		m.set_shader_parameter("strength", [1.7, 3.2][k])
		m.set_shader_parameter("fade", 1.0)
		var mi: MeshInstance3D = _mesh_node(root, cyl, m)
		mi.position.y = 7.0
		mats.append(m)
	root.scale = Vector3(0.12, 1.0, 0.12)
	flash_light(parent, ground + Vector3(0.0, 2.0, 0.0), col, 10.0, radius * 3.6, 0.5)
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.2)
	tw.tween_property(root, "scale", Vector3(0.0, 1.0, 0.0) + Vector3(0.05, 0.0, 0.05), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for m2: ShaderMaterial in mats:
		m2.set_shader_parameter("fade", 1.0)
		tw.parallel().tween_property(m2, "shader_parameter/fade", 0.0, 0.34)
	tw.tween_callback(root.queue_free)
	FX.spawn_landing_ring(ground, radius)
	FX.spawn_sparks(ground + Vector3(0.0, 0.3, 0.0), Vector3.UP, 26, col)


# === 死神：镰刀 ===
static func make_scythe(size: float, with_handle: bool) -> Node3D:
	# 平躺的弯月刀：外弧、内弧两圈三角形，深色刀身加一圈血红刃口
	var root := Node3D.new()
	var body := ImmediateMesh.new()
	var edge := ImmediateMesh.new()
	body.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	edge.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 14
	for i: int in range(n):
		for tri: Array in [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [1.0, 1.0], [0.0, 1.0], [0.0, 0.0]]:
			var t: float = (float(i) + float(tri[0])) / float(n)
			var ang: float = lerpf(-0.15, 2.05, t)
			var w: float = 0.30 * pow(1.0 - t, 0.75) + 0.01
			var r_out: float = 1.0
			var o: Vector3 = Vector3(cos(ang), 0.0, -sin(ang)) * size
			body.surface_add_vertex(o * lerpf(r_out - w, r_out - 0.03, float(tri[1])))
			edge.surface_add_vertex(o * lerpf(r_out - 0.045, r_out + 0.02, float(tri[1])))
	body.surface_end()
	edge.surface_end()
	var body_mat: StandardMaterial3D = _flat_mat(Color(0.93, 0.9, 0.82, 1.0), 1.0)
	var edge_mat: StandardMaterial3D = _flat_mat(Palette.ARCANA_DEATH, 2.6)
	_mesh_node(root, body, body_mat)
	_mesh_node(root, edge, edge_mat).position.y = 0.01
	if with_handle:
		var h := BoxMesh.new()
		h.size = Vector3(size * 0.98, 0.09, 0.12)
		var hm: MeshInstance3D = _mesh_node(root, h, _flat_mat(Color(0.12, 0.09, 0.09, 1.0), 1.0))
		hm.position = Vector3(size * 0.45, -0.02, 0.0)
	return root


static func reaper_sweep(parent: Node3D, center: Vector3, aim_yaw: float, radius: float, on_done: Callable) -> void:
	if parent == null:
		return
	var s: Node3D = make_scythe(radius * 0.94, true)
	parent.add_child(s)
	s.global_position = center + Vector3(0.0, 1.25, 0.0)
	s.rotation.y = aim_yaw - 2.5
	s.scale = Vector3.ONE * 0.4
	flash_light(parent, center + Vector3(0.0, 2.5, 0.0), Palette.ARCANA_DEATH, 9.0, radius * 1.6, 0.9)
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "rotation:y", aim_yaw + 2.6, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(on_done).set_delay(0.17)
	tw.tween_property(s, "scale", Vector3(1.15, 0.0, 1.15) + Vector3(0.0, 0.01, 0.0), 0.2)
	tw.tween_callback(s.queue_free)


# === 正义：扇形剑光 ===
static func sword_fan(parent: Node3D, center: Vector3, dir: Vector3, length: float, half_rad: float, col: Color) -> void:
	if parent == null:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 18
	for i: int in range(n):
		for tri: Array in [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [1.0, 1.0], [0.0, 1.0], [0.0, 0.0]]:
			var t: float = (float(i) + float(tri[0])) / float(n)
			var d: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, lerpf(-half_rad, half_rad, t))
			var thick: float = sin(t * PI)
			im.surface_set_uv(Vector2(t, float(tri[1])))
			im.surface_add_vertex(d * lerpf(1.0 - 0.42 * thick, 1.0, float(tri[1])))
	im.surface_end()
	var mat: StandardMaterial3D = _flat_mat(Color(col, 0.95), 1.9)
	var mi: MeshInstance3D = _mesh_node(parent, im, mat)
	mi.global_position = center + Vector3(0.0, 0.85, 0.0)
	mi.rotation.y = atan2(-dir.x, -dir.z)
	mi.scale = Vector3.ONE * (length * 0.3)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * length, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2)
	tw.tween_callback(mi.queue_free)
	flash_light(parent, center + dir * 2.0 + Vector3(0.0, 1.2, 0.0), col, 6.0, length * 1.3, 0.3)


# === 太阳：脚下日轮 ===
static func make_sun_aura() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var m := ShaderMaterial.new()
	m.shader = _SUN_SHADER
	var mi := MeshInstance3D.new()
	mi.name = "SunAura"
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

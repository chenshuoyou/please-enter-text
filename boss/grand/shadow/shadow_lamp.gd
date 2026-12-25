class_name ShadowLamp
extends Node3D
## 那盏灯：影子朝哪边倒、有多长，全看它在哪。主角打它，它就往那边滑。

var vel: Vector3 = Vector3.ZERO
var lock: bool = false # Boss 拿着它的时候打不动
var power: float = 1.0
var lift: float = 0.0 # 照着他的时候往上拉，别挡脸
var _hit: BigTarget
var _arm: Node3D # 会晃的部分；地上那圈光不跟着晃
var _bulb: MeshInstance3D
var _halo: Sprite3D
var _pool: MeshInstance3D
var _pool_mat: StandardMaterial3D
var _bob: float = 0.0
var _flash: float = 0.0
var _swing: float = 0.0


func _ready() -> void:
	_hit = BigTarget.new()
	add_child(_hit)
	_hit.setup(1.0, 3.4, _on_hit)
	_arm = Node3D.new()
	add_child(_arm)
	# 吊灯：一根线、一个罩子、一颗灯泡
	var cord := CylinderMesh.new()
	cord.top_radius = 0.035
	cord.bottom_radius = 0.035
	cord.height = 14.0
	_part(cord, Color("#3d3a78"), Vector3(0, 9.7, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.12
	cap.bottom_radius = 0.74
	cap.height = 0.85
	cap.radial_segments = 28
	_part(cap, Color("#ff8f6a"), Vector3(0, 2.75, 0))
	var s := SphereMesh.new()
	s.radius = 0.52
	s.height = 1.04
	_bulb = _part(s, Color(1.9, 1.65, 1.2), Vector3(0, 2.05, 0))
	_halo = Sprite3D.new()
	_halo.texture = _glow()
	_halo.pixel_size = 0.018
	_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.shaded = false
	_halo.modulate = Color(1.0, 0.90, 0.62, 0.75)
	_halo.position.y = 2.0
	_halo.render_priority = 7
	_arm.add_child(_halo)
	_pool = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7.4, 7.4)
	_pool.mesh = pm
	_pool_mat = StandardMaterial3D.new()
	_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_mat.albedo_texture = _soft()
	_pool_mat.albedo_color = Color(1.0, 0.95, 0.76, 0.85)
	_pool_mat.render_priority = 1
	_pool.material_override = _pool_mat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.06
	add_child(_pool)


static func _glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 192
	t.height = 192
	return t


static func _soft() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.80, 0.86])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


func _part(mesh: Mesh, col: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS # 不让画风滤镜改色
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	_arm.add_child(mi)
	return mi


func _on_hit(amount: int, dir: Vector3) -> void:
	_flash = 0.14
	_swing = 1.0
	FX.spawn_sparks(global_position + Vector3.UP * 2.1, Vector3.UP, 12, Color("#ffe6b0"))
	SFX.play("lamp_ding", -1.0, 0.9 + randf() * 0.2)
	if lock:
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() > 0.001:
		vel = vel * 0.3 + d.normalized() * clampf(11.0 + amount * 0.16, 11.0, 17.0)


func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_swing = move_toward(_swing, 0.0, delta * 1.1)
	_bob += delta
	if not lock and vel.length_squared() > 0.01:
		global_position += vel * delta
		vel *= exp(-2.7 * delta)
		var lx: float = GrandBoss.HW - 1.6
		var lz: float = GrandBoss.HD - 1.6
		if absf(global_position.x) > lx: # 碰到画框弹回来
			global_position.x = clampf(global_position.x, -lx, lx)
			vel.x = -vel.x * 0.75
		if absf(global_position.z) > lz:
			global_position.z = clampf(global_position.z, -lz, lz)
			vel.z = -vel.z * 0.75
	global_position.y = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
	_arm.position.y = lerpf(_arm.position.y, lift, 1.0 - exp(-12.0 * delta))
	_arm.rotation.z = sin(_bob * 9.0) * 0.10 * _swing - vel.x * 0.012
	_arm.rotation.x = vel.z * 0.012
	var hot: float = 1.0 + (1.6 if _flash > 0.0 else 0.0)
	(_bulb.material_override as StandardMaterial3D).albedo_color = Color(1.9 * hot * power, 1.65 * hot * power, 1.2 * hot * power + 0.1)
	_pool_mat.albedo_color.a = 0.85 * power
	_halo.modulate.a = clampf(0.75 * power * hot, 0.0, 1.0)

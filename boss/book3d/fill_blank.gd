class_name FillBlank
extends Node3D
## 课本的招：填空题。一张 13×9 米的大书页立在后面，朝镜头这边倒下来，盖住一大片；
## 纸上挖了一个空格，站在空格里就没事。

const W := 13.0
const L := 9.0
const HOLE := Vector2(1.45, 1.25) # 空格半宽、半长（米）
const PAGE: Shader = preload("res://boss/book3d/fill.gdshader")
const MARK: Shader = preload("res://boss/book3d/fill_mark.gdshader")
const FALL := 0.42

var _player: Node3D
var _dmg: int = 16
var _sec: float = 1.7
var _t: float = 0.0
var _done: float = -1.0
var _hole: Vector2 # 空格中心：x 从左边沿算，y 从铰链（远端）算
var _hinge: Node3D
var _page: ShaderMaterial
var _mark: ShaderMaterial


func setup(center: Vector3, player: Node3D, book: String, dmg: int, sec: float) -> void:
	_player = player
	_dmg = dmg
	_sec = sec
	global_position = Vector3(center.x, FX.sample_ground_y(center, center.y) + 0.06, center.z)
	# 空格别挖在人脚下，也别太远：两三步能走到
	var me := Vector2(W * 0.5, L * 0.5)
	if is_instance_valid(player):
		me = Vector2(player.global_position.x - center.x + W * 0.5, player.global_position.z - center.z + L * 0.5)
	for i: int in range(24):
		_hole = Vector2(randf_range(2.2, W - 2.2), randf_range(2.6, L - 1.8))
		var d: float = _hole.distance_to(me)
		if d > 2.6 and d < 5.2:
			break
	var uv := Vector4(_hole.x / W, _hole.y / L, HOLE.x / W, HOLE.y / L)
	_mark = ShaderMaterial.new()
	_mark.shader = MARK
	_mark.render_priority = 1
	_mark.set_shader_parameter("hole", uv)
	_mark.set_shader_parameter("aspect", W / L)
	var pm := PlaneMesh.new()
	pm.size = Vector2(W, L)
	add_child(_mi(pm, _mark))
	_page = ShaderMaterial.new()
	_page.shader = PAGE
	_page.render_priority = 5
	_page.set_shader_parameter("tex", load("res://boss/book3d/%s_fill.png" % book))
	_page.set_shader_parameter("aspect", W / L)
	# 铰链在远端：立着的时候字正对镜头，倒下来字朝上。倒平时远端是纸的下边，所以空格的竖坐标要反过来
	_page.set_shader_parameter("hole", Vector4(uv.x, uv.y, uv.z, uv.w))
	_hinge = Node3D.new()
	_hinge.position = Vector3(0, 0.02, -L * 0.5)
	add_child(_hinge)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(2):
		for s: int in range(2):
			st.set_uv(Vector2(float(s), float(i)))
			st.add_vertex(Vector3((s - 0.5) * W, 0.0, i * L))
	_hinge.add_child(_mi(st.commit(), _page))
	_hinge.rotation.x = -PI * 0.5
	_hinge.scale = Vector3(1, 1, 0.02)
	SFX.play("chair_throw", 1.0, 0.7)
	SFX.play("enemy_windup", 1.0)


func _mi(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func is_safe(at: Vector3) -> bool:
	var p := Vector2(at.x - global_position.x + W * 0.5, at.z - global_position.z + L * 0.5)
	if p.x < 0.0 or p.y < 0.0 or p.x > W or p.y > L:
		return true
	var q: Vector2 = (p - _hole).abs()
	return q.x <= HOLE.x + 0.1 and q.y <= HOLE.y + 0.1


func _process(delta: float) -> void:
	_t += delta
	if _done >= 0.0:
		_done += delta
		_page.set_shader_parameter("burn", clampf((_done - 0.45) / 0.4, 0.0, 1.0))
		if _done > 0.9:
			queue_free()
		return
	var up: float = clampf(_t / 0.28, 0.0, 1.0)
	var wob: float = 0.05 * sin(_t * 9.0) * (1.0 - clampf(_t / _sec, 0.0, 1.0))
	var k: float = clampf((_t - (_sec - FALL)) / FALL, 0.0, 1.0)
	k = k * k * k
	_hinge.scale.z = maxf(0.02, 1.0 - pow(1.0 - up, 3.0))
	_hinge.rotation.x = lerpf(-PI * 0.5 - 0.10 + wob, 0.0, k)
	_page.set_shader_parameter("shade", lerpf(0.90, 1.0, k))
	_mark.set_shader_parameter("progress", clampf(_t / _sec, 0.0, 1.0))
	if _t >= _sec:
		_land()


func _land() -> void:
	_done = 0.0
	_hinge.rotation.x = 0.0
	_mark.set_shader_parameter("fade", 0.0)
	SFX.play("building_collapse", -3.0, 1.2)
	SFX.play("land_thud", 2.0)
	FX.add_trauma(0.6)
	var layer: Node3D = get_parent() as Node3D
	for e: Vector3 in [Vector3(-W * 0.5, 0, 0), Vector3(W * 0.5, 0, 0), Vector3(0, 0, L * 0.5)]:
		FX.spawn_dust(global_position + e + Vector3.UP * 0.2, e.normalized(), 10, TextbookAttacks.P5_CREAM, Vector3(1.0 if e.x != 0.0 else W * 0.4, 0.2, L * 0.4 if e.x != 0.0 else 0.6))
		ChunkBurst.burst(layer, global_position + e * 0.96, 7, [Color("#faf5e8"), Color("#e8dcc0"), Color("#c81024")], 0.34, 4.5, 6.0, 0.4, 0.8, 0.0, e.normalized() * 3.0)
	if not is_instance_valid(_player):
		return
	if not is_safe(_player.global_position):
		TextbookAttacks._hit_player(_player, _dmg, global_position, "textbook_fill")
	else:
		var p := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z)
		if absf(p.x) < W * 0.5 and absf(p.y) < L * 0.5:
			FX.spawn_popup(_player.global_position + Vector3.UP * 2.4, "填对了！", true, Color("#b8ffc4"))
			SFX.play("item_popup", 2.0, 1.3)

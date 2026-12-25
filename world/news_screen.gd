class_name NewsScreen
extends StaticBody3D

# 3D 户外新闻大屏（M4-2）：
# - 挂在城区 3~4 栋较显眼建筑的南立面高处，带双钢架支柱落地
# - 屏幕发光材质绑定 NewsDirector 共享 15Hz 演播室 SubViewport 纹理
# - 可被玩家挥棒/冲撞/炸弹砸毁或随所在建筑倒塌一起损毁：
#   冒火花、黑屏显示“信号中断……”，计入损失估价并触发演播室吐槽字幕

signal screen_broken(screen: NewsScreen, building_id: String)

var building_id: String = ""
var building_name: String = ""
var max_hp: int = 5
var hp: int = 5

var _is_broken: bool = false
var _screen_mesh: MeshInstance3D = null
var _screen_mat: StandardMaterial3D = null
var _frame_mat: StandardMaterial3D = null
var _lost_label: Label3D = null
var _flash_timer: float = 0.0
var _screen_size := Vector2(4.4, 2.48)
var _mount_height: float = 2.65


func setup_screen(b_id: String, b_name: String, broadcast_tex: Texture2D) -> void:
	building_id = b_id
	building_name = b_name
	max_hp = Tuning.NEWS_SCREEN_HP
	hp = max_hp

	# 不放入第 1 层避免卡住门洞寻路，专门在 news_screens 组中接受挥棒/冲撞/爆炸命中
	collision_layer = 0
	collision_mask = 0

	_build_geometry(broadcast_tex)
	set_process(false)


func _ready() -> void:
	add_to_group(&"news_screens")


func _build_geometry(broadcast_tex: Texture2D) -> void:
	var sw: float = _screen_size.x
	var sh: float = _screen_size.y
	var cy: float = _mount_height

	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Palette.NEWS_FRAME
	_frame_mat.metallic = 0.55
	_frame_mat.roughness = 0.42
	ProcTextures.apply_outline(_frame_mat)

	# 1. 落地双钢架支柱（方便玩家站在地面挥棒/冲撞打坏大屏支架）
	for sx_sign: float in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.22, cy, 0.22)
		leg.mesh = leg_box
		leg.material_override = _frame_mat
		leg.position = Vector3(sx_sign * (sw * 0.40), cy * 0.5, -0.14)
		add_child(leg)

	# 2. 屏幕大框根节点（略微向下倾斜 8° 让 45° 俯视角更清晰阅读）
	var panel_root := Node3D.new()
	panel_root.name = "ScreenPanelRoot"
	panel_root.position = Vector3(0.0, cy, 0.0)
	panel_root.rotation.x = deg_to_rad(8.0)
	add_child(panel_root)

	var bezel := MeshInstance3D.new()
	var bezel_box := BoxMesh.new()
	bezel_box.size = Vector3(sw + 0.34, sh + 0.34, 0.24)
	bezel.mesh = bezel_box
	bezel.material_override = _frame_mat
	panel_root.add_child(bezel)

	# 顶部红色新闻灯带饰条
	var header_bar := MeshInstance3D.new()
	var hb_box := BoxMesh.new()
	hb_box.size = Vector3(sw + 0.36, 0.16, 0.26)
	header_bar.mesh = hb_box
	var hb_mat := StandardMaterial3D.new()
	hb_mat.albedo_color = Palette.NEWS_LIVE_RED
	hb_mat.emission_enabled = true
	hb_mat.emission = Palette.NEWS_LIVE_RED
	hb_mat.emission_energy_multiplier = 1.4
	header_bar.material_override = hb_mat
	header_bar.position = Vector3(0.0, (sh + 0.34) * 0.5 + 0.08, 0.0)
	panel_root.add_child(header_bar)

	# 3. 直播屏幕发光面（QuadMesh 面向 +Z 南侧镜头）
	_screen_mesh = MeshInstance3D.new()
	_screen_mesh.name = "ScreenQuad"
	var quad := QuadMesh.new()
	quad.size = Vector2(sw, sh)
	_screen_mesh.mesh = quad
	_screen_mesh.position = Vector3(0.0, 0.0, 0.13)
	_screen_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_screen_mat = StandardMaterial3D.new()
	_screen_mat.albedo_color = Color.WHITE
	_screen_mat.albedo_texture = broadcast_tex
	_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_screen_mesh.material_override = _screen_mat
	panel_root.add_child(_screen_mesh)

	# 4. 损毁后的“信号中断……”黑屏字幕（平时隐藏）
	_lost_label = Label3D.new()
	_lost_label.name = "SignalLostLabel"
	_lost_label.text = "信号中断……"
	_lost_label.font = FX.get_ui_font()
	_lost_label.font_size = 72
	_lost_label.outline_size = 12
	_lost_label.pixel_size = 0.011
	_lost_label.position = Vector3(0.0, 0.0, 0.17)
	_lost_label.modulate = Palette.NEWS_SIGNAL_LOST_TEXT
	_lost_label.outline_modulate = Palette.OUTLINE
	_lost_label.shaded = false
	_lost_label.visible = false
	panel_root.add_child(_lost_label)


func is_broken() -> bool:
	return _is_broken


func get_closest_point_to(world_point: Vector3) -> Vector3:
	var half_x: float = _screen_size.x * 0.5
	var cx: float = clampf(world_point.x, global_position.x - half_x, global_position.x + half_x)
	var cy: float = clampf(world_point.y, global_position.y, global_position.y + _mount_height + _screen_size.y * 0.5)
	var cz: float = clampf(world_point.z, global_position.z - 0.35, global_position.z + 0.35)
	return Vector3(cx, cy, cz)


func take_hit(damage: int, hit_dir: Vector3, hit_world_pos: Vector3) -> bool:
	if _is_broken or damage <= 0:
		return _is_broken

	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	hp = maxi(0, hp - damage)

	var spark_pos: Vector3 = hit_world_pos
	if spark_pos.y < global_position.y + 0.8:
		spark_pos.y = global_position.y + 1.4
	FX.spawn_sparks(spark_pos, -dir_xz, 12, Palette.SPARK)
	SFX.play("electric_hit")

	if hp <= 0:
		_break_screen(dir_xz, true)
		return true

	_flash_timer = 0.10
	if _frame_mat != null:
		_frame_mat.emission_enabled = true
		_frame_mat.emission = Palette.UI_TEXT
		_frame_mat.emission_energy_multiplier = 1.6
	set_process(true)
	FX.trigger_hitstop(Tuning.HITSTOP_NORMAL_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_HIT)
	return false


func force_break_from_collapse() -> void:
	if _is_broken:
		return
	_break_screen(Vector3(0.0, 0.0, 1.0), false)


func _break_screen(hit_dir: Vector3, play_feedback: bool) -> void:
	if _is_broken:
		return
	_is_broken = true
	set_process(false)
	if _frame_mat != null:
		_frame_mat.emission_enabled = false

	# 黑屏 + 显示“信号中断……”
	if _screen_mat != null:
		_screen_mat.albedo_texture = null
		_screen_mat.albedo_color = Palette.NEWS_SIGNAL_LOST_BG
	if _lost_label != null:
		_lost_label.visible = true

	var center_pos: Vector3 = global_position + Vector3(0.0, _mount_height, 0.15)
	FX.spawn_sparks(center_pos, hit_dir, 26, Palette.SPARK)
	for _i: int in range(10):
		var off := Vector3(randf_range(-1.8, 1.8), randf_range(-0.9, 0.9), 0.1)
		FX.spawn_debris(
			center_pos + off,
			Debris3D.Kind.GLASS_PRISM,
			Vector3(randf_range(0.18, 0.34), randf_range(0.14, 0.28), 0.03),
			Palette.GLASS_HI,
			hit_dir * randf_range(2.2, 5.2) + Vector3(randf_range(-2.0, 2.0), randf_range(1.5, 4.0), randf_range(-1.5, 1.5)),
			Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		)

	if play_feedback:
		SFX.play("electric_break", 1.5)
		FX.trigger_hitstop(Tuning.HITSTOP_BREAK_DURATION)
		FX.add_trauma(Tuning.SHAKE_TRAUMA_BREAK)

	FX.register_hit_reward(Tuning.NEWS_SCREEN_LOSS, center_pos, true, true)
	FX.spawn_popup(center_pos + Vector3(0.0, 0.8, 0.0), "大屏砸毁! 信号中断……", true, Palette.NEWS_LIVE_RED)
	RunState.record_news_screen_broken()
	screen_broken.emit(self, building_id)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			if _frame_mat != null:
				_frame_mat.emission_enabled = false
			set_process(false)

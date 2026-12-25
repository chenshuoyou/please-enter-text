class_name TarotCardOverlay
extends Control

# 3D 全息塔罗牌开牌演出层（覆盖在 HUD 上，透明 SubViewport 独立 3D 渲染）：
# - 真 3D 薄卡（双阶金属倒角框 + 正面/背面全息箔着色器）
# - 周围飘浮 3D 光尘；碎的时候像玻璃：裂纹从敲击点放射出去，再炸成大小不一的尖碎片（CardShatterMesh）
# - 普通卡（约 1.0s）：卡槽上方弹出牌背 -> 3D 翻到正面 -> 晃动出裂纹 -> 3D 碎块飞散 -> 属性数字飞入状态栏
# - 金卡（约 1.65s）：移到屏幕中央放大 + 全屏金色闪光 + 0.8s 慢镜头 + 华丽音效
# - 逆位卡：牌面倒转 180° + 泛红光 + 同步弹出红色诅咒飞字

signal card_flipped(card_record: Dictionary)
signal gold_card_center(card_record: Dictionary)
signal card_shattered(card_record: Dictionary)

const _FOIL_SHADER: Shader = preload("res://cards/tarot_foil.gdshader")
const _DRAWER_SCRIPT = preload("res://cards/tarot_face_drawer.gd")

const CARD_W_3D: float = 1.20
const CARD_H_3D: float = 2.00
const CARD_THICK_3D: float = 0.048
const _CRACK_SHADER: Shader = preload("res://cards/card_crack.gdshader")
const SHATTER_SEC: float = 0.58

enum AnimState {
	IDLE = 0,
	POP_UP = 1,
	FLIP = 2,
	SHOWCASE = 3,
	SHATTER = 4,
}

var _vp_container: SubViewportContainer = null
var _vp_3d: SubViewport = null
var _camera_3d: Camera3D = null
var _card_root: Node3D = null
var _card_whole: Node3D = null
var _edge_mat: StandardMaterial3D = null
var _front_mat: ShaderMaterial = null
var _back_mat: ShaderMaterial = null
var _key_light: DirectionalLight3D = null
var _glint_light: OmniLight3D = null

var _face_vp: SubViewport = null
var _face_mask_vp: SubViewport = null
var _back_vp: SubViewport = null
var _back_mask_vp: SubViewport = null
var _face_drawer: TarotFaceDrawer = null
var _face_mask_drawer: TarotFaceDrawer = null
var _back_drawer: TarotFaceDrawer = null
var _back_mask_drawer: TarotFaceDrawer = null

var _motes_root: Node3D = null
var _motes: Array[Dictionary] = []
var _shatter_root: Node3D = null
var _shatter_pieces: Array[Dictionary] = []
var _shatter_hit: Vector2 = Vector2.ZERO
var _crack_mesh: MeshInstance3D = null
var _crack_mat: ShaderMaterial = null

var _gold_flash_rect: ColorRect = null
var _gold_flash_alpha: float = 0.0
var _fly_layer: Control = null
var _flying_labels: Array[Dictionary] = []

var _queue: Array[Dictionary] = []
var _current_card: Dictionary = {}
var _state: int = AnimState.IDLE
var _state_elapsed: float = 0.0
var _total_elapsed: float = 0.0
var _is_gold: bool = false
var _is_reversed: bool = false
var _gold_center_emitted: bool = false
var _last_tick_usec: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last_tick_usec = Time.get_ticks_usec()
	_build_2d_texture_viewports()
	_build_3d_stage()
	_build_2d_effects()
	_set_stage_active(false)


func enqueue_card(card_record: Dictionary) -> void:
	_queue.append(card_record.duplicate())
	if _state == AnimState.IDLE:
		_start_next_card()


func is_playing() -> bool:
	return _state != AnimState.IDLE or not _queue.is_empty()


func _build_2d_texture_viewports() -> void:
	# 4 个 720×1200 离屏 2D SubViewport：正面、正面箔遮罩、背面、背面箔遮罩
	_face_vp = _create_tex_viewport("FaceVP")
	_face_drawer = _DRAWER_SCRIPT.new() as TarotFaceDrawer
	_face_vp.add_child(_face_drawer)

	_face_mask_vp = _create_tex_viewport("FaceMaskVP")
	_face_mask_drawer = _DRAWER_SCRIPT.new() as TarotFaceDrawer
	_face_mask_vp.add_child(_face_mask_drawer)

	_back_vp = _create_tex_viewport("BackVP")
	_back_drawer = _DRAWER_SCRIPT.new() as TarotFaceDrawer
	_back_drawer.configure("back", 0, 0, 1)
	_back_vp.add_child(_back_drawer)
	_back_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	_back_mask_vp = _create_tex_viewport("BackMaskVP")
	_back_mask_drawer = _DRAWER_SCRIPT.new() as TarotFaceDrawer
	_back_mask_drawer.configure("back_mask", 0, 0, 1)
	_back_mask_vp.add_child(_back_mask_drawer)
	_back_mask_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _create_tex_viewport(vp_name: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = vp_name
	vp.size = Vector2i(int(TarotFaceDrawer.CARD_W), int(TarotFaceDrawer.CARD_H))
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	return vp


func _build_3d_stage() -> void:
	_vp_container = SubViewportContainer.new()
	_vp_container.name = "TarotSubViewportContainer"
	_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp_container.stretch = true
	_vp_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_vp_container)

	_vp_3d = SubViewport.new()
	_vp_3d.name = "TarotSubViewport3D"
	_vp_3d.transparent_bg = true
	_vp_3d.own_world_3d = true
	_vp_3d.msaa_3d = Viewport.MSAA_4X
	_vp_3d.size = Vector2i(1280, 720)
	_vp_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp_container.add_child(_vp_3d)

	var stage := Node3D.new()
	stage.name = "StageRoot"
	_vp_3d.add_child(stage)

	# 独立环境：柔和暗环境 + 适度自发光泛光，凸显全息金箔
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8c0dc")
	env.ambient_light_energy = 0.72
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.35
	env.glow_intensity = 0.4
	env.glow_strength = 0.90
	env.glow_bloom = 0.04
	world_env.environment = env
	stage.add_child(world_env)

	# 透视相机（真实透视倾斜翻转）
	_camera_3d = Camera3D.new()
	_camera_3d.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera_3d.fov = 38.0
	_camera_3d.near = 0.1
	_camera_3d.far = 40.0
	_camera_3d.position = Vector3(0.0, 0.0, 5.4)
	_camera_3d.current = true
	stage.add_child(_camera_3d)

	# 三点灯光 + 移动高光灯让金属倒角闪耀
	_key_light = DirectionalLight3D.new()
	_key_light.light_color = Palette.LIGHT_WARM
	_key_light.light_energy = 1.45
	_key_light.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(32.0), 0.0)
	stage.add_child(_key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("#88ccff")
	rim_light.light_energy = 0.85
	rim_light.rotation = Vector3(deg_to_rad(22.0), deg_to_rad(-145.0), 0.0)
	stage.add_child(rim_light)

	_glint_light = OmniLight3D.new()
	_glint_light.light_color = Palette.TAROT_GOLD_BRIGHT
	_glint_light.light_energy = 3.2
	_glint_light.omni_range = 8.0
	_glint_light.position = Vector3(1.2, 1.0, 2.2)
	stage.add_child(_glint_light)

	# 卡片 3D 根与双阶金属倒角薄卡
	_card_root = Node3D.new()
	_card_root.name = "CardRoot"
	stage.add_child(_card_root)

	_card_whole = Node3D.new()
	_card_whole.name = "CardWhole"
	_card_root.add_child(_card_whole)

	_edge_mat = StandardMaterial3D.new()
	_edge_mat.albedo_color = Palette.TAROT_GOLD_LINE
	_edge_mat.metallic = 0.92
	_edge_mat.roughness = 0.20
	_edge_mat.emission_enabled = true
	_edge_mat.emission = Palette.TAROT_GOLD_LINE
	_edge_mat.emission_energy_multiplier = 0.25
	_edge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED # 碎片断口两面都要看得见

	# 外层倒角薄框（略宽略矮于核心，营造金属倒角阶梯反光感）
	var bevel_outer := MeshInstance3D.new()
	var outer_box := BoxMesh.new()
	outer_box.size = Vector3(CARD_W_3D + 0.045, CARD_H_3D + 0.045, CARD_THICK_3D * 0.56)
	bevel_outer.mesh = outer_box
	bevel_outer.material_override = _edge_mat
	_card_whole.add_child(bevel_outer)

	var bevel_core := MeshInstance3D.new()
	var core_box := BoxMesh.new()
	core_box.size = Vector3(CARD_W_3D, CARD_H_3D, CARD_THICK_3D)
	bevel_core.mesh = core_box
	bevel_core.material_override = _edge_mat
	_card_whole.add_child(bevel_core)

	# 正面牌面（全息箔 ShaderMaterial）
	_front_mat = ShaderMaterial.new()
	_front_mat.shader = _FOIL_SHADER
	_front_mat.set_shader_parameter("albedo_tex", _face_vp.get_texture())
	_front_mat.set_shader_parameter("foil_mask_tex", _face_mask_vp.get_texture())

	var front_inst := MeshInstance3D.new()
	front_inst.name = "FrontFace"
	var front_quad := QuadMesh.new()
	front_quad.size = Vector2(CARD_W_3D - 0.02, CARD_H_3D - 0.02)
	front_inst.mesh = front_quad
	front_inst.position = Vector3(0.0, 0.0, CARD_THICK_3D * 0.5 + 0.002)
	front_inst.material_override = _front_mat
	_card_whole.add_child(front_inst)

	# 背面牌背（全息箔 ShaderMaterial）
	_back_mat = ShaderMaterial.new()
	_back_mat.shader = _FOIL_SHADER
	_back_mat.set_shader_parameter("albedo_tex", _back_vp.get_texture())
	_back_mat.set_shader_parameter("foil_mask_tex", _back_mask_vp.get_texture())
	_back_mat.set_shader_parameter("rarity", 2)
	_back_mat.set_shader_parameter("holo_strength", 0.25)
	_back_mat.set_shader_parameter("gold_strength", 0.85)
	_back_mat.set_shader_parameter("sweep_strength", 0.45)
	_back_mat.set_shader_parameter("sparkle_strength", 0.35)

	var back_inst := MeshInstance3D.new()
	back_inst.name = "BackFace"
	var back_quad := QuadMesh.new()
	back_quad.size = Vector2(CARD_W_3D - 0.02, CARD_H_3D - 0.02)
	back_inst.mesh = back_quad
	back_inst.position = Vector3(0.0, 0.0, -(CARD_THICK_3D * 0.5 + 0.002))
	back_inst.rotation = Vector3(0.0, PI, 0.0)
	back_inst.material_override = _back_mat
	_card_whole.add_child(back_inst)

	# 周围飘浮的 18 粒 3D 光尘
	_build_motes(stage)
	# 碎片和裂纹：每张牌重新切一次，碎法都不一样
	_shatter_root = Node3D.new()
	_shatter_root.name = "ShatterRoot"
	_shatter_root.visible = false
	stage.add_child(_shatter_root)
	_crack_mat = ShaderMaterial.new()
	_crack_mat.shader = _CRACK_SHADER
	_crack_mesh = MeshInstance3D.new()
	_crack_mesh.name = "CrackLines"
	_crack_mesh.position = Vector3(0.0, 0.0, CARD_THICK_3D * 0.5 + 0.006)
	_crack_mesh.material_override = _crack_mat
	_card_whole.add_child(_crack_mesh)


func _build_motes(parent: Node3D) -> void:
	_motes_root = Node3D.new()
	_motes_root.name = "MotesRoot"
	parent.add_child(_motes_root)
	_motes.clear()

	for i: int in range(18):
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		var sz: float = randf_range(0.032, 0.062)
		box.size = Vector3(sz, sz, sz)
		m.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Palette.TAROT_GOLD_BRIGHT
		mat.emission_enabled = true
		mat.emission = Palette.TAROT_GOLD_BRIGHT
		mat.emission_energy_multiplier = 2.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mat
		_motes_root.add_child(m)
		_motes.append({
			"node": m,
			"mat": mat,
			"angle": TAU * float(i) / 18.0,
			"radius": randf_range(0.85, 1.55),
			"y_off": randf_range(-1.05, 1.05),
			"speed": randf_range(0.8, 1.7),
			"phase": randf_range(0.0, TAU),
		})


func _cut_new_shards() -> void:
	for piece: Dictionary in _shatter_pieces:
		(piece["node"] as Node).queue_free()
	_shatter_pieces.clear()
	var res: Dictionary = CardShatterMesh.cut(CARD_W_3D, CARD_H_3D)
	_shatter_hit = res["hit"]
	var polys: Array[PackedVector2Array] = res["pieces"]
	_crack_mesh.mesh = CardShatterMesh.build_cracks(polys, _shatter_hit, CARD_W_3D, CARD_H_3D)
	_crack_mat.set_shader_parameter("amount", 0.0)
	_crack_mat.set_shader_parameter("line_color", Color(1.0, 0.42, 0.45) if _is_reversed else Color(1.0, 0.96, 0.82))
	for poly: PackedVector2Array in polys:
		var inst := MeshInstance3D.new()
		inst.mesh = CardShatterMesh.build_piece(poly, CARD_W_3D, CARD_H_3D, CARD_THICK_3D * 0.85)
		inst.set_surface_override_material(0, _front_mat)
		inst.set_surface_override_material(1, _back_mat)
		inst.set_surface_override_material(2, _edge_mat)
		_add_shard(inst, CardShatterMesh.centroid(poly), sqrt(CardShatterMesh._area(poly)))
	# 敲击点崩出来的金色小渣
	for i: int in range(14):
		var a: float = randf() * TAU
		var sz: float = randf_range(0.025, 0.06)
		var tri := PackedVector2Array()
		for k: int in range(3):
			tri.append(Vector2.from_angle(a + float(k) * TAU / 3.0 + randf_range(-0.5, 0.5)) * sz * randf_range(0.7, 1.6))
		var chip := MeshInstance3D.new()
		chip.mesh = CardShatterMesh.build_piece(tri, CARD_W_3D, CARD_H_3D, 0.012)
		chip.material_override = _edge_mat
		_add_shard(chip, _shatter_hit + Vector2.from_angle(a) * randf_range(0.02, 0.16), 0.05)


func _add_shard(inst: MeshInstance3D, at: Vector2, size: float) -> void:
	_shatter_root.add_child(inst)
	_shatter_pieces.append({"node": inst, "base_offset": Vector3(at.x, at.y, 0.0), "size": size, "vel": Vector3.ZERO, "axis": Vector3.UP, "spin": 0.0})


func _build_2d_effects() -> void:
	# 金卡全屏金色闪光层
	_gold_flash_rect = ColorRect.new()
	_gold_flash_rect.name = "GoldFullScreenFlash"
	_gold_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_flash_rect.color = Color(Palette.RARITY_LEGENDARY.r, Palette.RARITY_LEGENDARY.g, Palette.RARITY_LEGENDARY.b, 0.0)
	_gold_flash_rect.visible = false
	_gold_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_gold_flash_rect)

	_fly_layer = Control.new()
	_fly_layer.name = "FlyingStatLayer"
	_fly_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fly_layer)


func _set_stage_active(active: bool) -> void:
	if _vp_container != null:
		_vp_container.visible = active
	if _vp_3d != null:
		_vp_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _face_vp != null:
		_face_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _face_mask_vp != null:
		_face_mask_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func _start_next_card() -> void:
	if _queue.is_empty():
		_state = AnimState.IDLE
		_set_stage_active(false)
		return

	_current_card = _queue.pop_front()
	var aid: int = int(_current_card["arcana_id"])
	var rar: int = int(_current_card["rarity"])
	_is_gold = (rar == ArcanaDefs.RARITY_LEGENDARY)
	_is_reversed = bool(_current_card["is_reversed"])
	_gold_center_emitted = false

	var rar_def: Dictionary = ArcanaDefs.get_rarity_def(rar)
	var arc_col: Color = _current_card["color"] as Color
	var tier: int = int(_current_card.get("tier", 1))

	# 刷新 2D 牌面与箔遮罩（并顺手确保牌背纹理已渲染）
	_face_drawer.configure("face", aid, rar, tier)
	_face_mask_drawer.configure("face_mask", aid, rar, tier)
	if _back_vp != null:
		_back_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _back_mask_vp != null:
		_back_mask_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	# 同步 3D 着色器稀有度与逆位参数
	_front_mat.set_shader_parameter("rarity", rar)
	_front_mat.set_shader_parameter("holo_strength", float(rar_def["holo_strength"]))
	_front_mat.set_shader_parameter("gold_strength", float(rar_def["gold_strength"]))
	_front_mat.set_shader_parameter("sweep_strength", float(rar_def["sweep_strength"]))
	_front_mat.set_shader_parameter("sparkle_strength", float(rar_def["sparkle_strength"]))
	_front_mat.set_shader_parameter("reversed_tint", 1.0 if _is_reversed else 0.0)
	_front_mat.set_shader_parameter("fade_alpha", 1.0)
	_front_mat.set_shader_parameter("accent_color", arc_col)
	_front_mat.set_shader_parameter("reversed_color", Palette.TAROT_REVERSED_RED)

	_back_mat.set_shader_parameter("reversed_tint", 0.55 if _is_reversed else 0.0)
	_back_mat.set_shader_parameter("fade_alpha", 1.0)

	# 金属倒角边缘材质随稀有度/逆位变色
	var edge_col: Color = Palette.TAROT_GOLD_LINE
	if rar == ArcanaDefs.RARITY_COMMON:
		edge_col = Color("#b5aa98")
	elif rar == ArcanaDefs.RARITY_LEGENDARY:
		edge_col = Palette.TAROT_GOLD_BRIGHT
	if _is_reversed:
		edge_col = edge_col.lerp(Palette.TAROT_REVERSED_RED, 0.45)
	_edge_mat.albedo_color = edge_col
	_edge_mat.emission = edge_col
	_edge_mat.emission_energy_multiplier = 0.75 if _is_gold else (0.45 if _is_reversed else 0.22)

	# 光尘染色
	var mote_col: Color = Palette.TAROT_REVERSED_RED if _is_reversed else (Palette.RARITY_LEGENDARY if _is_gold else arc_col)
	for m_info: Dictionary in _motes:
		var m_mat: StandardMaterial3D = m_info["mat"] as StandardMaterial3D
		m_mat.albedo_color = mote_col
		m_mat.emission = mote_col
		m_mat.emission_energy_multiplier = 3.4 if _is_gold else 2.2

	_cut_new_shards()
	_card_whole.visible = true
	_shatter_root.visible = false
	_motes_root.visible = true

	var slot_origin: Vector3 = _get_slot_world_pos()
	_card_root.position = slot_origin + Vector3(0.0, -0.85, 0.0)
	_card_root.rotation = Vector3(deg_to_rad(14.0), PI, 0.0) # 初始牌背朝向镜头
	_card_root.scale = Vector3(0.32, 0.32, 0.32)

	_state = AnimState.POP_UP
	_state_elapsed = 0.0
	_total_elapsed = 0.0
	_set_stage_active(true)

	# 触发慢镜头与音效
	var slow_dur: float = Tuning.CARD_GOLD_SLOWMO_DURATION if _is_gold else Tuning.CARD_NORMAL_SLOWMO_DURATION
	FX.trigger_slowmo(slow_dur)
	if _is_gold:
		SFX.play("card_gold", 1.2)
		_gold_flash_alpha = 0.68
		_gold_flash_rect.visible = true
		FX.add_trauma(0.45)
	else:
		SFX.play("card_flip")
	if _is_reversed:
		SFX.play("card_reversed", -1.0)


func _get_slot_world_pos() -> Vector3:
	# 对应屏幕左下角卡槽上方偏右位置（不遮挡屏幕中央游戏画面）
	return Vector3(-2.62, -0.62, 0.25) if StageRun.active else Vector3(-2.15, -0.58, 0.25)


func _get_gold_center_world_pos() -> Vector3:
	# 金卡移至屏幕正中央放大展示
	return Vector3(0.0, 0.10, 1.35)


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.08)
	_last_tick_usec = now_usec

	# 1. 金卡全屏金色闪光衰减
	if _gold_flash_alpha > 0.002:
		_gold_flash_alpha = maxf(0.0, _gold_flash_alpha - real_dt * 1.45)
		_gold_flash_rect.visible = _gold_flash_alpha > 0.002
		_gold_flash_rect.color = Color(
			Palette.RARITY_LEGENDARY.r,
			Palette.RARITY_LEGENDARY.g,
			Palette.RARITY_LEGENDARY.b,
			_gold_flash_alpha
		)

	# 2. 飞向状态栏的属性文字更新
	_update_flying_labels(real_dt)

	if _state == AnimState.IDLE:
		return

	_state_elapsed += real_dt
	_total_elapsed += real_dt

	_front_mat.set_shader_parameter("u_time", _total_elapsed)
	_back_mat.set_shader_parameter("u_time", _total_elapsed)
	if _glint_light != null:
		_glint_light.position = _card_root.position + Vector3(sin(_total_elapsed * 3.8) * 1.6, 0.8 + cos(_total_elapsed * 2.7) * 0.6, 1.9)

	_update_motes(real_dt)

	var slot_pos: Vector3 = _get_slot_world_pos()
	var target_pos: Vector3 = _get_gold_center_world_pos() if _is_gold else slot_pos
	var target_scale: float = 0.8 if _is_gold else (0.56 if StageRun.active else 0.82) # 金卡原 1.18 占满屏幕，缩小
	var target_roll: float = PI if _is_reversed else 0.0

	match _state:
		AnimState.POP_UP:
			var dur: float = 0.20 if _is_gold else 0.14
			var p: float = clampf(_state_elapsed / dur, 0.0, 1.0)
			var ease_p: float = 1.0 - pow(1.0 - p, 3.0)
			var start_p: Vector3 = slot_pos + Vector3(0.0, -0.85, 0.0)
			_card_root.position = start_p.lerp(slot_pos.lerp(target_pos, 0.35 if _is_gold else 1.0), ease_p)
			var sc: float = lerpf(0.32, target_scale * 0.92, ease_p)
			_card_root.scale = Vector3(sc, sc, sc)
			_card_root.rotation = Vector3(lerpf(deg_to_rad(14.0), deg_to_rad(-8.0), ease_p), PI, 0.0)
			if p >= 1.0:
				_state = AnimState.FLIP
				_state_elapsed = 0.0
				if _is_gold:
					SFX.play("card_flip", 0.5)

		AnimState.FLIP:
			var dur: float = 0.34 if _is_gold else 0.24
			var p: float = clampf(_state_elapsed / dur, 0.0, 1.0)
			var ease_p: float = 1.0 - pow(1.0 - p, 3.0)
			var from_p: Vector3 = slot_pos.lerp(target_pos, 0.35 if _is_gold else 1.0)
			_card_root.position = from_p.lerp(target_pos, ease_p)
			var sc: float = lerpf(target_scale * 0.92, target_scale, ease_p)
			_card_root.scale = Vector3(sc, sc, sc)
			var yaw: float = lerpf(PI, 0.0, ease_p)
			var roll: float = lerpf(0.0, target_roll, ease_p)
			var pitch: float = sin(p * PI) * deg_to_rad(16.0)
			_card_root.rotation = Vector3(pitch, yaw, roll)
			if p >= 1.0:
				_card_root.position = target_pos
				_card_root.rotation = Vector3(0.0, 0.0, target_roll)
				_state = AnimState.SHOWCASE
				_state_elapsed = 0.0
				card_flipped.emit(_current_card)

		AnimState.SHOWCASE:
			var dur: float = 0.78 if _is_gold else 0.32
			var p: float = clampf(_state_elapsed / dur, 0.0, 1.0)
			if _is_gold and not _gold_center_emitted and _state_elapsed >= 0.14:
				_gold_center_emitted = true
				gold_card_center.emit(_current_card)

			# 优雅 3D 倾斜展示全息彩虹色相变化，最后 35% 开始抖动并绽放裂纹
			var sway_y: float = sin(_state_elapsed * (5.2 if _is_gold else 8.0)) * deg_to_rad(22.0)
			var sway_x: float = cos(_state_elapsed * (3.8 if _is_gold else 6.0)) * deg_to_rad(11.0)
			var shake_off := Vector3.ZERO
			var crack_v: float = 0.0
			if p > 0.62:
				var cp: float = clampf((p - 0.62) / 0.38, 0.0, 1.0)
				crack_v = cp
				var amp: float = 0.055 * cp
				shake_off = Vector3(randf_range(-amp, amp), randf_range(-amp, amp), 0.0)
			# 裂纹先快后慢：啪一下裂开，再慢慢爬到边
			_crack_mat.set_shader_parameter("amount", pow(crack_v, 0.45))
			_card_root.position = target_pos + shake_off
			_card_root.rotation = Vector3(sway_x, sway_y, target_roll)
			var pulse_sc: float = target_scale * (1.0 + 0.04 * sin(p * PI))
			_card_root.scale = Vector3(pulse_sc, pulse_sc, pulse_sc)

			if p >= 1.0:
				_trigger_shatter()

		AnimState.SHATTER:
			var p: float = clampf(_state_elapsed / SHATTER_SEC, 0.0, 1.0)
			for piece: Dictionary in _shatter_pieces:
				var inst: MeshInstance3D = piece["node"] as MeshInstance3D
				var vel: Vector3 = piece["vel"] as Vector3
				vel.y -= 6.5 * real_dt
				vel *= exp(-1.1 * real_dt)
				piece["vel"] = vel
				inst.position += vel * real_dt
				inst.rotate(piece["axis"] as Vector3, float(piece["spin"]) * real_dt)
				# 碎片保持原大小飞出去，最后一小段才收没
				inst.scale = Vector3.ONE * maxf(0.001, 1.0 - smoothstep(0.68, 1.0, p))

			if p >= 1.0:
				_shatter_root.visible = false
				_start_next_card()


func _trigger_shatter() -> void:
	_state = AnimState.SHATTER
	_state_elapsed = 0.0
	_card_whole.visible = false
	_motes_root.visible = false
	_shatter_root.visible = true
	_shatter_root.position = _card_root.position
	_shatter_root.rotation = _card_root.rotation
	_shatter_root.scale = _card_root.scale

	for piece: Dictionary in _shatter_pieces:
		var inst: MeshInstance3D = piece["node"] as MeshInstance3D
		var base_off: Vector3 = piece["base_offset"] as Vector3
		inst.position = base_off
		inst.rotation = Vector3.ZERO
		inst.scale = Vector3.ONE
		var from_hit := Vector2(base_off.x, base_off.y) - _shatter_hit
		var near: float = 1.0 - clampf(from_hit.length() / CARD_H_3D, 0.0, 1.0)
		var out_dir: Vector2 = from_hit.normalized() if from_hit.length_squared() > 0.0001 else Vector2.UP
		# 离敲击点越近、块越小，飞得越快转得越快；大块慢慢翻
		var light: float = clampf(1.25 - float(piece["size"]) * 1.8, 0.45, 1.2)
		var speed: float = lerpf(1.5, 3.6, near) * light * randf_range(0.75, 1.3)
		piece["vel"] = Vector3(out_dir.x * speed, out_dir.y * speed + randf_range(0.5, 1.5), randf_range(0.2, 2.2) * light)
		piece["axis"] = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-0.6, 0.6)).normalized()
		piece["spin"] = randf_range(4.0, 11.0) * light
		# 头一帧就错开一点，裂缝不会先合上再炸
		inst.position += (piece["vel"] as Vector3) * 0.025
		inst.rotate(piece["axis"] as Vector3, float(piece["spin"]) * 0.02)

	SFX.play("card_shatter")
	_spawn_flying_stat_texts()
	card_shattered.emit(_current_card)


func _spawn_flying_stat_texts() -> void:
	var vp_sz: Vector2 = get_viewport_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(1280.0, 720.0)

	# 文字放在牌的位置，停一下再飞回左下角的小牌条
	var start_pos: Vector2 = Vector2(vp_sz.x * 0.5, vp_sz.y * 0.46) if _is_gold else Vector2(330.0, vp_sz.y - 300.0)
	var end_pos: Vector2 = Vector2(320.0, vp_sz.y - 205.0)
	var aid: int = int(_current_card.get("arcana_id", 0))
	var tier_up: bool = bool(_current_card.get("tier_up", false))
	var main_col: Color = _current_card.get("color", Palette.UI_TEXT) as Color
	if StageRun.active and not _is_gold:
		# 升阶也不在画面中间写大字：左下角小牌条会跳，具体效果暂停时能看
		start_pos = Vector2(215.0, vp_sz.y - 268.0)
		end_pos = Vector2(215.0, vp_sz.y - 190.0)
		var brief: String = "%s · %s阶" % [String(_current_card.get("name", "")), ArcanaDefs.TIER_ROMAN[int(_current_card.get("tier", 1))]] if tier_up else String(_current_card.get("bonus_text", ""))
		_create_flying_label(brief, start_pos, end_pos, main_col, 28 if tier_up else 18, 1.5 if tier_up else 0.9)
	elif tier_up:
		var title: String = "%s · %s阶" % [String(_current_card.get("name", "")), ArcanaDefs.TIER_ROMAN[int(_current_card.get("tier", 1))]]
		_create_flying_label(title, start_pos - Vector2(0.0, 46.0), end_pos, main_col, 46, 1.9)
		_create_flying_label(ArcanaDefs.get_tier_text(aid, int(_current_card.get("tier", 1))), start_pos + Vector2(0.0, 6.0), end_pos, P5Theme.WHITE, 22, 2.1)
	else:
		_create_flying_label(String(_current_card.get("bonus_text", "")), start_pos, end_pos, main_col, 26, 1.0)

	if _is_reversed:
		var curse_str: String = String(_current_card.get("curse_name", ""))
		if not curse_str.is_empty() and not StageRun.active: # 画中世界里小牌条上方有诅咒倒计时
			_create_flying_label("逆位 · 点数翻倍 · %s（%d 秒）" % [curse_str, roundi(Tuning.CARD_CURSE_SEC)], start_pos + Vector2(0.0, 44.0), end_pos, Palette.TAROT_REVERSED_RED, 20, 2.1)


func _create_flying_label(text: String, start_pos: Vector2, end_pos: Vector2, col: Color, font_size: int, duration: float) -> void:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override(&"font", FX.get_ui_font())
	lbl.add_theme_font_size_override(&"font_size", font_size)
	lbl.add_theme_color_override(&"font_color", col)
	lbl.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	lbl.add_theme_constant_override(&"outline_size", 6)
	_fly_layer.add_child(lbl)
	# 宽度按字数来，长句子不能跑出屏幕左边
	lbl.size = lbl.get_combined_minimum_size()
	var half: Vector2 = lbl.size * 0.5
	lbl.pivot_offset = half
	start_pos.x = maxf(start_pos.x, half.x * 1.4 + 12.0)
	lbl.position = start_pos - half

	_flying_labels.append({
		"label": lbl,
		"start": start_pos,
		"end": end_pos,
		"elapsed": 0.0,
		"duration": duration,
	})


func _update_flying_labels(real_dt: float) -> void:
	var idx: int = _flying_labels.size() - 1
	while idx >= 0:
		var item: Dictionary = _flying_labels[idx]
		var lbl: Label = item["label"] as Label
		var elapsed: float = float(item["elapsed"]) + real_dt
		var dur: float = maxf(float(item["duration"]), 0.1)
		item["elapsed"] = elapsed
		var t: float = clampf(elapsed / dur, 0.0, 1.0)
		var start_p: Vector2 = item["start"] as Vector2
		var end_p: Vector2 = item["end"] as Vector2

		# 先放大停留（长文字多停一会儿），最后 0.55 秒顺弧线飞向左下角小牌条
		var hold: float = clampf(1.0 - 0.55 / dur, 0.22, 0.8)
		var move_t: float = clampf((t - hold) / (1.0 - hold), 0.0, 1.0)
		var ease_m: float = move_t * move_t * (3.0 - 2.0 * move_t)
		var cur: Vector2 = start_p.lerp(end_p, ease_m)
		cur.y -= sin(move_t * PI) * 46.0
		lbl.position = cur - lbl.size * 0.5

		var sc: float = lerpf(1.38, 1.0, clampf(t / 0.18, 0.0, 1.0)) if t < hold else lerpf(1.0, 0.6, move_t)
		lbl.scale = Vector2(sc, sc)
		lbl.modulate.a = 1.0 - move_t * move_t

		if t >= 1.0:
			if is_instance_valid(lbl):
				lbl.queue_free()
			_flying_labels.remove_at(idx)
		idx -= 1


func _update_motes(real_dt: float) -> void:
	if not _motes_root.visible:
		return
	var center: Vector3 = _card_root.position
	for m_info: Dictionary in _motes:
		var m: MeshInstance3D = m_info["node"] as MeshInstance3D
		var ang: float = float(m_info["angle"]) + float(m_info["speed"]) * real_dt
		m_info["angle"] = ang
		var r: float = float(m_info["radius"]) * (1.28 if _is_gold else 0.92)
		var y_base: float = float(m_info["y_off"]) + sin(_total_elapsed * 2.4 + float(m_info["phase"])) * 0.22
		m.position = center + Vector3(cos(ang) * r, y_base, sin(ang) * 0.45 + 0.15)
		m.rotation += Vector3(real_dt * 3.0, real_dt * 4.2, 0.0)
		var blink: float = 0.45 + 0.55 * sin(_total_elapsed * 7.0 + float(m_info["phase"]))
		m.scale = Vector3(blink, blink, blink)

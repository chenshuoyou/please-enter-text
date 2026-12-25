class_name CardStage3D
extends Control
## 三渲二 3D 卡牌舞台：
## - 透明 SubViewport 叠在三选一界面上，仅在打开/收尾期间渲染，关闭时 UPDATE_DISABLED
## - 窄视角透视相机（FOV 20°），单主光 2 档硬阶卡通着色 + 外扩反面壳黑描边（#141012，3px）
## - 牌面正面由离屏 2D SubViewport 渲染现有 PokerCard（428×596）得到；背面使用 ui/kit/cards/back.png
## - 左下角 3D 错位牌堆发牌 + 悬停抬起/鼠标倾斜（±8°）压暗其余两张 + 顶点 crumple 揉皱变二十面体纸团低弧线抛入 3D 垃圾桶

signal card_clicked(index: int)
signal card_hovered(index: int)
signal trash_impact(discarded_count: int)
signal closing_finished()

const SHADER_TOON_PAPER: Shader = preload("res://shaders/toon_paper.gdshader")
const SHADER_TOON_OUTLINE: Shader = preload("res://shaders/toon_outline.gdshader")
const TEX_CARD_BACK: Texture2D = preload("res://ui/kit/cards/back.png")

const CAMERA_FOV: float = 20.0
const CAMERA_Z: float = 14.0

const CARD_W: float = 1.72
const CARD_H: float = 2.40
const CARD_THICK: float = 0.072
const CARD_CORNER_R: float = 0.108
const CARD_SUBDIV_X: int = 12
const CARD_SUBDIV_Y: int = 16

const FACE_VP_SIZE := Vector2i(428, 596)
const FACE_LOGICAL_SIZE := Vector2i(268, 373)

const COL_PAPER_EDGE := Color("#F4EBCE")
const COL_OUTLINE := Color("#141012")
const COL_TRASH_GRAY := Color("#8A8F98")
const COL_TRASH_STRIPE := Color("#1A171C")
const COL_TRASH_INSIDE := Color("#121014")

const DECK_POS := Vector3(-3.56, -0.44, -0.35)
const TRASH_SCALE := 0.66  # Claude 验收：桶原来太大，挤到右侧牌
const TRASH_POS := Vector3(3.78, -1.62, -0.22)
const TRASH_MOUTH_POS := Vector3(3.78, -1.25, -0.17)
const WEAPON_BAR_POS := Vector3(-2.78, -1.72, 0.35)

# 关闭演出各阶段时间点（单位：秒）
const DEAL_TOTAL_DUR: float = 0.56
const CRUMPLE_DUR: float = 0.24
const BALL_FLIGHT_DUR: float = 0.30
const IMPACT_TIME: float = CRUMPLE_DUR + BALL_FLIGHT_DUR # 0.54s
const CLOSE_TOTAL_DUR: float = 0.74

enum StageMode {
	IDLE = 0,
	DEALING = 1,
	INTERACTIVE = 2,
	CLOSING = 3,
	REROLLING = 4,
}

var _vp_container: SubViewportContainer = null
var _vp_3d: SubViewport = null
var _stage_root: Node3D = null
var _camera_3d: Camera3D = null
var _key_light: DirectionalLight3D = null

var _card_mesh_hi: ArrayMesh = null
var _card_mesh_deck: ArrayMesh = null
var _deck_root: Node3D = null
var _deck_cards: Array[Node3D] = []

var _trash_root: Node3D = null
var _trash_body_node: Node3D = null
var _trash_lid_pivot: Node3D = null
var _trash_inside_papers: Node3D = null
var _trash_lid_base_pos: Vector3 = Vector3.ZERO
var _trash_lid_base_rot: Vector3 = Vector3.ZERO

var _face_vps: Array[SubViewport] = []
var _face_cards: Array[PokerCard] = []
var _face_vp_refresh_frames: int = 0

var _card_slots: Array[Dictionary] = []
var _active_count: int = 0

var _mode: int = StageMode.IDLE
var _elapsed: float = 0.0
var _last_tick_usec: int = 0

var _hovered_idx: int = -1
var _hover_mouse_norm: Vector2 = Vector2.ZERO
var _forced_hover_idx: int = -1
var _forced_hover_norm: Vector2 = Vector2(0.55, 0.35)
var _pressed_idx: int = -1

var _chosen_idx: int = -1
var _discarded_count: int = 0
var _impact_fired: bool = false
var _trash_impact_timer: float = -1.0
var _discard_total_visual: int = 0
var _reroll_next_options: Array[Dictionary] = []
const REROLL_GATHER_DUR: float = 0.24


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last_tick_usec = Time.get_ticks_usec()

	_card_mesh_hi = _build_card_mesh(CARD_SUBDIV_X, CARD_SUBDIV_Y, CARD_THICK)
	_card_mesh_deck = _build_card_mesh(4, 6, CARD_THICK)

	_build_offscreen_face_pool(3)
	_build_3d_stage()
	set_stage_active(false)


func set_stage_active(active: bool) -> void:
	visible = active
	if _vp_container != null:
		_vp_container.visible = active
	if _vp_3d != null:
		_vp_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		_mode = StageMode.IDLE
		_hovered_idx = -1
		_forced_hover_idx = -1
		_pressed_idx = -1
		for vp: SubViewport in _face_vps:
			if vp != null:
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_discard_count(count: int) -> void:
	_discard_total_visual = maxi(0, count)
	if _trash_inside_papers != null:
		_trash_inside_papers.visible = (_discard_total_visual > 0)


func get_stage_mode() -> int:
	return _mode


func get_stage_elapsed() -> float:
	return _elapsed


func is_dealing() -> bool:
	return _mode == StageMode.DEALING


func get_trash_badge_screen_pos() -> Vector2:
	if _camera_3d == null or _trash_root == null:
		var vs: Vector2 = size if size.x > 10.0 else Vector2(1280.0, 720.0)
		return Vector2(vs.x * 0.865, vs.y * 0.785)
	var world_p: Vector3 = _trash_root.global_position + Vector3(0.0, 0.34, 0.48) * TRASH_SCALE
	var vp_p: Vector2 = _camera_3d.unproject_position(world_p)
	var vp_sz: Vector2 = Vector2(_vp_3d.size) if _vp_3d != null and _vp_3d.size.x > 0 else Vector2(1280.0, 720.0)
	var my_sz: Vector2 = size if size.x > 10.0 else vp_sz
	return Vector2(vp_p.x * (my_sz.x / maxf(1.0, vp_sz.x)), vp_p.y * (my_sz.y / maxf(1.0, vp_sz.y)))


func get_deck_button_screen_pos() -> Vector2:
	if _camera_3d == null or _deck_root == null:
		var vs: Vector2 = size if size.x > 10.0 else Vector2(1280.0, 720.0)
		return Vector2(vs.x * 0.095, vs.y * 0.77)
	var world_p: Vector3 = _deck_root.global_position + Vector3(0.05, -0.95, 0.35)
	var vp_p: Vector2 = _camera_3d.unproject_position(world_p)
	var vp_sz: Vector2 = Vector2(_vp_3d.size) if _vp_3d != null and _vp_3d.size.x > 0 else Vector2(1280.0, 720.0)
	var my_sz: Vector2 = size if size.x > 10.0 else vp_sz
	return Vector2(vp_p.x * (my_sz.x / maxf(1.0, vp_sz.x)), vp_p.y * (my_sz.y / maxf(1.0, vp_sz.y)))


func is_rerolling() -> bool:
	return _mode == StageMode.REROLLING


func play_reroll(new_options: Array[Dictionary], skip_animation: bool = false) -> void:
	if new_options.is_empty():
		return
	if skip_animation:
		open_options(new_options, true, _discard_total_visual)
		return
	_reroll_next_options.clear()
	for opt: Dictionary in new_options:
		_reroll_next_options.append(opt.duplicate(true))
	_hovered_idx = -1
	_forced_hover_idx = -1
	_pressed_idx = -1
	_elapsed = 0.0
	_last_tick_usec = Time.get_ticks_usec()
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		slot["close_start_pos"] = card_root.position
		slot["close_start_rot"] = card_root.rotation
		slot["close_start_scale"] = card_root.scale
		_set_card_dim(slot, 1.0)
	_mode = StageMode.REROLLING


func set_forced_hover(index: int, mouse_norm: Vector2 = Vector2(0.55, 0.32)) -> void:
	_forced_hover_idx = index
	_forced_hover_norm = Vector2(clampf(mouse_norm.x, -1.0, 1.0), clampf(mouse_norm.y, -1.0, 1.0))
	if index >= 0 and index < _active_count:
		_hovered_idx = index
		_hover_mouse_norm = _forced_hover_norm


func open_options(options: Array[Dictionary], skip_animation: bool = false, discard_count: int = 0) -> void:
	_active_count = mini(options.size(), _card_slots.size())
	_hovered_idx = -1
	_forced_hover_idx = -1
	_pressed_idx = -1
	_chosen_idx = -1
	_discarded_count = 0
	_impact_fired = false
	_trash_impact_timer = -1.0
	_elapsed = 0.0
	set_discard_count(discard_count)

	# 刷新离屏 2D 牌面纹理（UPDATE_ONCE）
	for i: int in range(_card_slots.size()):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var ball_root: Node3D = slot["ball_root"] as Node3D
		if i < _active_count:
			var pc: PokerCard = _face_cards[i]
			pc.size = Vector2(FACE_LOGICAL_SIZE)
			pc.setup(options[i])
			pc.show_face()
			_face_vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE
			card_root.visible = true
			ball_root.visible = false
			_set_card_crumple(slot, 0.0)
			_set_card_dim(slot, 1.0)
		else:
			card_root.visible = false
			ball_root.visible = false

	_face_vp_refresh_frames = 2
	_reset_deck_and_trash_pose()

	# 计算三张牌目标扇形落位
	_compute_fan_targets(_active_count)

	set_stage_active(true)
	_last_tick_usec = Time.get_ticks_usec()

	if skip_animation:
		_snap_dealt_pose()
		_mode = StageMode.INTERACTIVE
	else:
		_prepare_dealing_pose()
		_mode = StageMode.DEALING


func start_closing(chosen_idx: int, discarded_count: int) -> void:
	_chosen_idx = chosen_idx
	_discarded_count = discarded_count
	_hovered_idx = -1
	_forced_hover_idx = -1
	_pressed_idx = -1
	_impact_fired = false
	_elapsed = 0.0
	_last_tick_usec = Time.get_ticks_usec()
	_mode = StageMode.CLOSING

	var ball_order: int = 0
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var ball_root: Node3D = slot["ball_root"] as Node3D
		slot["close_start_pos"] = card_root.position
		slot["close_start_rot"] = card_root.rotation
		slot["close_start_scale"] = card_root.scale
		slot["switched_to_ball"] = false
		slot["ball_order"] = ball_order
		_set_card_dim(slot, 1.0)
		ball_root.visible = false
		if i != chosen_idx:
			ball_order += 1


func finish_immediately() -> void:
	set_stage_active(false)


func _build_offscreen_face_pool(count: int) -> void:
	_face_vps.clear()
	_face_cards.clear()
	for i: int in range(count):
		var vp := SubViewport.new()
		vp.name = "CardFaceVP_%d" % i
		vp.process_mode = Node.PROCESS_MODE_ALWAYS
		vp.size = FACE_VP_SIZE
		vp.size_2d_override = FACE_LOGICAL_SIZE
		vp.size_2d_override_stretch = true
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)

		var pc := PokerCard.new()
		pc.name = "OffscreenPokerCard_%d" % i
		pc.interactive = false
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.position = Vector2.ZERO
		pc.size = Vector2(FACE_LOGICAL_SIZE)
		vp.add_child(pc)

		_face_vps.append(vp)
		_face_cards.append(pc)


func _build_3d_stage() -> void:
	_vp_container = SubViewportContainer.new()
	_vp_container.name = "CardStage3DContainer"
	_vp_container.process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp_container.stretch = true
	_vp_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_vp_container)

	_vp_3d = SubViewport.new()
	_vp_3d.name = "CardStage3DViewport"
	_vp_3d.process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_3d.transparent_bg = true
	_vp_3d.own_world_3d = true
	_vp_3d.msaa_3d = Viewport.MSAA_4X
	_vp_3d.size = Vector2i(1280, 720)
	_vp_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp_container.add_child(_vp_3d)

	_stage_root = Node3D.new()
	_stage_root.name = "StageRoot3D"
	_stage_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_3d.add_child(_stage_root)

	# 干净的三渲二环境：无泛光、线性色调映射（保留原贴图准确色值）、无环境光干扰
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.0, 0.0, 0.0, 1.0)
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	world_env.environment = env
	_stage_root.add_child(world_env)

	# 窄视角透视相机（FOV = 20°，干净立体但无夸张畸变）
	_camera_3d = Camera3D.new()
	_camera_3d.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera_3d.fov = CAMERA_FOV
	_camera_3d.near = 0.5
	_camera_3d.far = 40.0
	_camera_3d.position = Vector3(0.0, 0.0, CAMERA_Z)
	_camera_3d.current = true
	_stage_root.add_child(_camera_3d)

	# 唯一平行主光（左前上方照向右后下方）：正面平牌 100% 亮面原色，侧边/折痕/纸团/垃圾桶形成干脆 2 档明暗
	_key_light = DirectionalLight3D.new()
	_key_light.light_color = Color.WHITE
	_key_light.light_energy = 1.0
	_key_light.shadow_enabled = false
	_key_light.look_at_from_position(Vector3(-3.8, 4.2, 6.8), Vector3.ZERO, Vector3.UP)
	_stage_root.add_child(_key_light)

	_build_deck_stack()
	_build_trash_bin()
	_build_card_slots(3)


func _create_outline_material(outline_px: float = 3.0, use_color_normal: bool = true, seed_val: float = 0.0) -> ShaderMaterial:
	var om := ShaderMaterial.new()
	om.shader = SHADER_TOON_OUTLINE
	om.set_shader_parameter("outline_color", COL_OUTLINE)
	om.set_shader_parameter("outline_px", outline_px)
	om.set_shader_parameter("use_smooth_normal_from_color", use_color_normal)
	om.set_shader_parameter("crumple", 0.0)
	om.set_shader_parameter("crumple_seed", seed_val)
	om.set_shader_parameter("card_half_w", CARD_W * 0.5)
	om.set_shader_parameter("card_half_h", CARD_H * 0.5)
	return om


func _create_paper_material(
	tex: Texture2D,
	base_col: Color,
	use_alpha_scissor: bool,
	flat_shade: bool,
	outline_px: float,
	seed_val: float = 0.0,
	enable_halftone: bool = true
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_TOON_PAPER
	mat.set_shader_parameter("use_texture", tex != null)
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("use_alpha_scissor", use_alpha_scissor)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("shadow_mult", 0.72)
	mat.set_shader_parameter("shadow_threshold", 0.24)
	mat.set_shader_parameter("dim_factor", 1.0)
	mat.set_shader_parameter("flat_shading", flat_shade)
	mat.set_shader_parameter("enable_halftone", enable_halftone)
	mat.set_shader_parameter("halftone_strength", 0.14)
	mat.set_shader_parameter("halftone_cell_px", 6.5)
	mat.set_shader_parameter("crumple", 0.0)
	mat.set_shader_parameter("crumple_seed", seed_val)
	mat.set_shader_parameter("card_half_w", CARD_W * 0.5)
	mat.set_shader_parameter("card_half_h", CARD_H * 0.5)
	if outline_px > 0.01:
		mat.next_pass = _create_outline_material(outline_px, true, seed_val)
	return mat


func _build_deck_stack() -> void:
	_deck_root = Node3D.new()
	_deck_root.name = "DeckStack3D"
	_deck_root.position = DECK_POS
	_stage_root.add_child(_deck_root)
	_deck_cards.clear()

	# 8 张牌背错位叠放，有机歪斜而非整齐阶梯
	var deck_back_mat: ShaderMaterial = _create_paper_material(TEX_CARD_BACK, Color.WHITE, true, false, 2.8, 0.0, true)
	var deck_edge_mat: ShaderMaterial = _create_paper_material(null, COL_PAPER_EDGE, false, false, 2.8, 0.0, true)

	var offsets: Array[Vector4] = [
		Vector4(-0.07, -0.05, 0.00, 14.0),
		Vector4(0.06, -0.02, 0.056, -9.0),
		Vector4(-0.04, 0.04, 0.112, 6.0),
		Vector4(0.08, 0.01, 0.168, -13.0),
		Vector4(-0.05, -0.03, 0.224, 11.0),
		Vector4(0.03, 0.05, 0.280, -6.0),
		Vector4(-0.03, 0.01, 0.336, 9.0),
		Vector4(0.02, -0.01, 0.392, -4.0),
	]

	for i: int in range(offsets.size()):
		var o: Vector4 = offsets[i]
		var inst := MeshInstance3D.new()
		inst.name = "DeckCard_%d" % i
		inst.mesh = _card_mesh_deck
		inst.set_surface_override_material(0, deck_back_mat)
		inst.set_surface_override_material(1, deck_back_mat)
		inst.set_surface_override_material(2, deck_edge_mat)
		inst.scale = Vector3(0.49, 0.49, 0.85)
		inst.position = Vector3(o.x, o.y, o.z)
		# 牌背朝前（绕 Y 转 PI），略微倾斜以露出 3D 厚度叠层
		inst.rotation = Vector3(deg_to_rad(-16.0), PI + deg_to_rad(14.0), deg_to_rad(o.w))
		_deck_root.add_child(inst)
		_deck_cards.append(inst)


func _build_card_slots(count: int) -> void:
	_card_slots.clear()
	var seeds: Array[float] = [1.35, 4.12, 7.68]
	for i: int in range(count):
		var seed_v: float = seeds[i % seeds.size()]

		var card_root := Node3D.new()
		card_root.name = "Card3D_%d" % i
		_stage_root.add_child(card_root)

		var front_tex: Texture2D = _face_vps[i].get_texture()
		var front_mat: ShaderMaterial = _create_paper_material(front_tex, Color.WHITE, true, false, 3.0, seed_v, true)
		var back_mat: ShaderMaterial = _create_paper_material(TEX_CARD_BACK, Color.WHITE, true, false, 3.0, seed_v, true)
		var edge_mat: ShaderMaterial = _create_paper_material(null, COL_PAPER_EDGE, false, false, 3.0, seed_v, true)

		var card_inst := MeshInstance3D.new()
		card_inst.name = "CardMesh"
		card_inst.mesh = _card_mesh_hi
		card_inst.set_surface_override_material(0, front_mat)
		card_inst.set_surface_override_material(1, back_mat)
		card_inst.set_surface_override_material(2, edge_mat)
		card_root.add_child(card_inst)

		# 低多边形纸团网格（细分 1 次二十面体 + 噪声位移，平直着色，同套三渲二材质，贴图用该牌正面纹理）
		var ball_root := Node3D.new()
		ball_root.name = "PaperBall3D_%d" % i
		ball_root.visible = false
		_stage_root.add_child(ball_root)

		var ball_mat: ShaderMaterial = _create_paper_material(front_tex, Color.WHITE, false, true, 3.2, 0.0, true)
		ball_mat.set_shader_parameter("shadow_threshold", 0.16)
		var ball_inst := MeshInstance3D.new()
		ball_inst.name = "PaperBallMesh"
		ball_inst.mesh = _build_paper_ball_mesh(seed_v)
		ball_inst.material_override = ball_mat
		ball_root.add_child(ball_inst)

		_card_slots.append({
			"index": i,
			"card_root": card_root,
			"card_inst": card_inst,
			"front_mat": front_mat,
			"back_mat": back_mat,
			"edge_mat": edge_mat,
			"ball_root": ball_root,
			"ball_inst": ball_inst,
			"ball_mat": ball_mat,
			"base_pos": Vector3.ZERO,
			"base_rot": Vector3.ZERO,
			"cur_dim": 1.0,
			"deal_start_pos": DECK_POS,
			"deal_delay": 0.08 * float(i),
			"close_start_pos": Vector3.ZERO,
			"close_start_rot": Vector3.ZERO,
			"close_start_scale": Vector3.ONE,
			"switched_to_ball": false,
			"ball_order": 0,
		})


func _build_trash_bin() -> void:
	_trash_root = Node3D.new()
	_trash_root.name = "TrashBin3D"
	_trash_root.position = TRASH_POS
	_stage_root.add_child(_trash_root)

	_trash_body_node = Node3D.new()
	_trash_body_node.name = "TrashBodyPivot"
	_trash_root.add_child(_trash_body_node)

	var mat_gray: ShaderMaterial = _create_paper_material(null, COL_TRASH_GRAY, false, true, 3.0, 0.0, true)
	mat_gray.set_shader_parameter("shadow_threshold", 0.18)
	var mat_stripe: ShaderMaterial = _create_paper_material(null, COL_TRASH_STRIPE, false, true, 3.0, 0.0, false)
	var mat_inside: ShaderMaterial = _create_paper_material(null, COL_TRASH_INSIDE, false, true, 0.0, 0.0, false)

	var body_inst := MeshInstance3D.new()
	body_inst.name = "TrashBodyMesh"
	body_inst.mesh = _build_trash_body_mesh()
	body_inst.set_surface_override_material(0, mat_gray)
	body_inst.set_surface_override_material(1, mat_stripe)
	body_inst.set_surface_override_material(2, mat_inside)
	_trash_body_node.add_child(body_inst)

	# 桶口里露出的小纸团装饰（有弃牌时显示）
	_trash_inside_papers = Node3D.new()
	_trash_inside_papers.name = "TrashInsidePapers"
	_trash_inside_papers.position = Vector3(0.0, 0.78, 0.0)
	_trash_body_node.add_child(_trash_inside_papers)
	var lump_mat: ShaderMaterial = _create_paper_material(null, COL_PAPER_EDGE, false, true, 2.4, 0.0, true)
	lump_mat.set_shader_parameter("shadow_threshold", 0.16)
	var lump_offsets: Array[Vector3] = [Vector3(-0.14, 0.02, 0.06), Vector3(0.12, 0.05, -0.02)]
	for k: int in range(lump_offsets.size()):
		var lump := MeshInstance3D.new()
		lump.mesh = _build_paper_ball_mesh(9.1 + float(k) * 2.7)
		lump.material_override = lump_mat
		lump.position = lump_offsets[k]
		lump.scale = Vector3(0.56, 0.50, 0.56)
		_trash_inside_papers.add_child(lump)

	# 歪着的垃圾桶盖子（独立节点以便纸团进桶时弹跳）
	_trash_lid_pivot = Node3D.new()
	_trash_lid_pivot.name = "TrashLidPivot"
	_trash_lid_base_pos = Vector3(-0.07, 0.92, 0.02)
	_trash_lid_base_rot = Vector3(deg_to_rad(4.0), deg_to_rad(-8.0), deg_to_rad(18.0))
	_trash_lid_pivot.position = _trash_lid_base_pos
	_trash_lid_pivot.rotation = _trash_lid_base_rot
	_trash_body_node.add_child(_trash_lid_pivot)

	var lid_inst := MeshInstance3D.new()
	lid_inst.name = "TrashLidMesh"
	lid_inst.mesh = _build_trash_lid_mesh()
	lid_inst.set_surface_override_material(0, mat_gray)
	lid_inst.set_surface_override_material(1, mat_inside)
	_trash_lid_pivot.add_child(lid_inst)

	# 略微俯视并侧转，凸显圆台与竖条凹槽的 3D 体积感
	_trash_root.rotation = Vector3(deg_to_rad(12.0), deg_to_rad(-16.0), 0.0)


func _compute_fan_targets(count: int) -> void:
	var mid: float = float(count - 1) * 0.5
	var spacing: float = 1.94 if count <= 3 else 1.66
	for i: int in range(count):
		var slot: Dictionary = _card_slots[i]
		var off: float = float(i) - mid
		var x: float = off * spacing
		var y: float = -0.42 - absf(off) * 0.09
		var z: float = 0.10 - absf(off) * 0.10
		# 左右两张各倾斜 ±6°（左牌逆时针 +6°，右牌顺时针 -6°），并略微朝镜头倾以凸显牌面厚度边
		var rot_z: float = deg_to_rad(-off * 6.0)
		var rot_y: float = deg_to_rad(-off * 9.5)
		var rot_x: float = deg_to_rad(-6.0)
		slot["base_pos"] = Vector3(x, y, z)
		slot["base_rot"] = Vector3(rot_x, rot_y, rot_z)
		slot["deal_delay"] = 0.06 + float(i) * 0.08


func _reset_deck_and_trash_pose() -> void:
	if _deck_root != null:
		_deck_root.position = DECK_POS
		_deck_root.rotation = Vector3.ZERO
		_deck_root.scale = Vector3.ONE
	if _trash_root != null:
		_trash_root.position = TRASH_POS
		_trash_root.rotation = Vector3(deg_to_rad(12.0), deg_to_rad(-16.0), 0.0)
		_trash_root.scale = Vector3.ONE * (1.06 * TRASH_SCALE)
	if _trash_body_node != null:
		_trash_body_node.rotation = Vector3.ZERO
		_trash_body_node.scale = Vector3.ONE
	if _trash_lid_pivot != null:
		_trash_lid_pivot.position = _trash_lid_base_pos
		_trash_lid_pivot.rotation = _trash_lid_base_rot


func _prepare_dealing_pose() -> void:
	var deck_top: Vector3 = DECK_POS + Vector3(0.02, -0.01, 0.42)
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		slot["deal_start_pos"] = deck_top + Vector3(0.0, 0.0, float(i) * 0.015)
		card_root.position = slot["deal_start_pos"] as Vector3
		card_root.rotation = Vector3(deg_to_rad(-14.0), PI + deg_to_rad(10.0), deg_to_rad(-8.0 + float(i) * 4.0))
		card_root.scale = Vector3(0.49, 0.49, 0.85)
		card_root.visible = false


func _snap_dealt_pose() -> void:
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		card_root.visible = true
		card_root.position = slot["base_pos"] as Vector3
		card_root.rotation = slot["base_rot"] as Vector3
		card_root.scale = Vector3.ONE
		_set_card_crumple(slot, 0.0)
		_set_card_dim(slot, 1.0)


func _set_card_crumple(slot: Dictionary, value: float) -> void:
	var v: float = clampf(value, 0.0, 1.0)
	for key: String in ["front_mat", "back_mat", "edge_mat"]:
		var mat: ShaderMaterial = slot[key] as ShaderMaterial
		mat.set_shader_parameter("crumple", v)
		if mat.next_pass is ShaderMaterial:
			(mat.next_pass as ShaderMaterial).set_shader_parameter("crumple", v)


func _set_card_dim(slot: Dictionary, dim: float) -> void:
	slot["cur_dim"] = dim
	for key: String in ["front_mat", "back_mat", "edge_mat"]:
		var mat: ShaderMaterial = slot[key] as ShaderMaterial
		mat.set_shader_parameter("dim_factor", dim)


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.08)
	_last_tick_usec = now_usec

	if not visible:
		return

	# 确保离屏 2D PokerCard 排版（含 RichTextLabel）完成渲染后再停表
	if _face_vp_refresh_frames > 0:
		_face_vp_refresh_frames -= 1
		for i: int in range(_active_count):
			_face_vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE

	if _trash_impact_timer >= 0.0:
		_update_trash_impact_anim(real_dt)

	match _mode:
		StageMode.DEALING:
			_elapsed += real_dt
			_update_dealing(real_dt)
		StageMode.INTERACTIVE:
			_update_interactive_hover(real_dt)
		StageMode.CLOSING:
			_elapsed += real_dt
			_update_closing(real_dt)
		StageMode.REROLLING:
			_elapsed += real_dt
			_update_rerolling(real_dt)


func _update_rerolling(_dt: float) -> void:
	var p: float = clampf(_elapsed / REROLL_GATHER_DUR, 0.0, 1.0)
	var ep: float = p * p * (3.0 - 2.0 * p)
	var deck_top: Vector3 = DECK_POS + Vector3(0.02, -0.01, 0.42)
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var start_p: Vector3 = slot["close_start_pos"] as Vector3
		var start_r: Vector3 = slot["close_start_rot"] as Vector3
		var start_s: Vector3 = slot["close_start_scale"] as Vector3
		card_root.position = start_p.lerp(deck_top, ep)
		card_root.rotation = start_r.lerp(Vector3(deg_to_rad(-14.0), PI + deg_to_rad(10.0), 0.0), ep)
		card_root.scale = start_s.lerp(Vector3(0.49, 0.49, 0.85), ep)
	if _deck_root != null:
		var amp: float = sin(p * PI) * deg_to_rad(8.0)
		_deck_root.rotation = Vector3(0.0, 0.0, sin(p * TAU * 2.0) * amp)
	if p >= 1.0:
		var opts: Array[Dictionary] = _reroll_next_options.duplicate(true)
		_reroll_next_options.clear()
		open_options(opts, false, _discard_total_visual)


func _update_dealing(_dt: float) -> void:
	# 0.00s ~ 0.16s：牌堆洗牌抖动
	if _deck_root != null:
		if _elapsed < 0.18:
			var sp: float = _elapsed / 0.18
			var amp: float = (1.0 - sp) * deg_to_rad(10.0)
			_deck_root.rotation = Vector3(0.0, sin(sp * TAU * 2.5) * amp * 0.5, sin(sp * TAU * 3.0) * amp)
			var pop_s: float = lerpf(0.76, 1.0, minf(1.0, _elapsed / 0.12))
			_deck_root.scale = Vector3(pop_s, pop_s, pop_s)
		else:
			_deck_root.rotation = Vector3.ZERO
			_deck_root.scale = Vector3.ONE

	# 垃圾桶入场微弹
	if _trash_root != null:
		var tp: float = clampf((_elapsed - 0.06) / 0.18, 0.0, 1.0)
		var ts: float = _ease_out_back(tp)
		_trash_root.scale = Vector3(ts, ts, ts) * TRASH_SCALE

	var fly_dur: float = 0.32
	var all_done: bool = true
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var delay: float = float(slot["deal_delay"])
		var local_t: float = _elapsed - delay
		if local_t < 0.0:
			all_done = false
			continue

		if not card_root.visible:
			card_root.visible = true
			SFX.play("card_flip", -4.0, 0.96 + float(i) * 0.07)

		var p: float = clampf(local_t / fly_dur, 0.0, 1.0)
		if p < 1.0:
			all_done = false

		var ep: float = 1.0 - pow(1.0 - p, 3.0)
		var start_p: Vector3 = slot["deal_start_pos"] as Vector3
		var end_p: Vector3 = slot["base_pos"] as Vector3
		var ctrl_p: Vector3 = (start_p + end_p) * 0.5 + Vector3(0.0, 0.42 + float(i) * 0.06, 0.95)
		var u: float = 1.0 - ep
		card_root.position = u * u * start_p + 2.0 * u * ep * ctrl_p + ep * ep * end_p

		# 飞行途中绕 Y 轴翻面（PI -> target_rot_y）
		var end_rot: Vector3 = slot["base_rot"] as Vector3
		var yaw: float = lerpf(PI + deg_to_rad(10.0), end_rot.y, ep)
		var pitch: float = lerpf(deg_to_rad(-14.0), end_rot.x, ep) + sin(p * PI) * deg_to_rad(10.0)
		var roll: float = lerpf(deg_to_rad(-8.0 + float(i) * 4.0), end_rot.z, ep)
		card_root.rotation = Vector3(pitch, yaw, roll)

		var sc: float = lerpf(0.49, 1.0, ep)
		card_root.scale = Vector3(sc, sc, lerpf(0.85, 1.0, ep))

	if all_done or _elapsed >= DEAL_TOTAL_DUR:
		_snap_dealt_pose()
		_reset_deck_and_trash_pose()
		_mode = StageMode.INTERACTIVE


func _update_interactive_hover(dt: float) -> void:
	if _forced_hover_idx >= 0 and _forced_hover_idx < _active_count:
		_hovered_idx = _forced_hover_idx
		_hover_mouse_norm = _forced_hover_norm
	else:
		_pick_card_under_mouse()

	var lerp_k: float = clampf(dt * 16.0, 0.0, 1.0)
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var base_p: Vector3 = slot["base_pos"] as Vector3
		var base_r: Vector3 = slot["base_rot"] as Vector3

		var target_p: Vector3 = base_p
		var target_r: Vector3 = base_r
		var target_s: Vector3 = Vector3.ONE
		var target_dim: float = 1.0

		if i == _hovered_idx:
			# 悬停：朝镜头抬起 + 按鼠标位置轻微倾斜（±8°）
			var press_pull: float = -0.18 if i == _pressed_idx else 0.0
			target_p = base_p + Vector3(0.0, 0.11, 1.02 + press_pull)
			var tilt_y: float = _hover_mouse_norm.x * deg_to_rad(8.0)
			var tilt_x: float = -_hover_mouse_norm.y * deg_to_rad(8.0)
			target_r = Vector3(tilt_x, tilt_y, 0.0)
			target_s = Vector3.ONE * (0.98 if i == _pressed_idx else 1.02)
			target_dim = 1.0
		elif _hovered_idx >= 0:
			# 其余两张稍微压暗并微退
			target_p = base_p + Vector3(0.0, -0.04, -0.18)
			target_dim = 0.68

		card_root.position = card_root.position.lerp(target_p, lerp_k)
		card_root.rotation = Vector3(
			lerpf(card_root.rotation.x, target_r.x, lerp_k),
			lerpf(card_root.rotation.y, target_r.y, lerp_k),
			lerpf(card_root.rotation.z, target_r.z, lerp_k)
		)
		card_root.scale = card_root.scale.lerp(target_s, lerp_k)
		var new_dim: float = lerpf(float(slot["cur_dim"]), target_dim, lerp_k)
		_set_card_dim(slot, new_dim)


func _update_closing(_dt: float) -> void:
	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		var ball_root: Node3D = slot["ball_root"] as Node3D
		var start_p: Vector3 = slot["close_start_pos"] as Vector3
		var start_r: Vector3 = slot["close_start_rot"] as Vector3
		var start_s: Vector3 = slot["close_start_scale"] as Vector3

		if i == _chosen_idx:
			# 选中的牌：先朝镜头放大一下（0~0.12s），再飞向左下角武器栏并缩小消失（0.12~0.48s）
			if _elapsed < 0.12:
				var p: float = clampf(_elapsed / 0.12, 0.0, 1.0)
				var ep: float = _ease_out_back(p)
				card_root.position = start_p.lerp(start_p + Vector3(0.0, -0.02, 0.78), ep)
				card_root.rotation = start_r.lerp(Vector3.ZERO, ep)
				card_root.scale = start_s.lerp(Vector3(1.04, 1.04, 1.04), ep)
			elif _elapsed < 0.50:
				var p: float = clampf((_elapsed - 0.12) / 0.38, 0.0, 1.0)
				var ep: float = p * p * (3.0 - 2.0 * p)
				var pop_p: Vector3 = start_p + Vector3(0.0, -0.02, 0.78)
				card_root.position = pop_p.lerp(WEAPON_BAR_POS, ep)
				card_root.rotation = Vector3(0.0, lerpf(0.0, deg_to_rad(14.0), ep), lerpf(0.0, deg_to_rad(18.0), ep))
				var sc: float = lerpf(1.04, 0.18, ep)
				if p > 0.84:
					sc = lerpf(sc, 0.001, (p - 0.84) / 0.16)
				card_root.scale = Vector3(sc, sc, sc)
			else:
				card_root.visible = false
		else:
			# 未选中的牌：0~CRUMPLE_DUR 揉纸团变形，到 1 换成低多边形纸团网格，再沿低弧线（最高点不超过屏幕中线）飞进 3D 垃圾桶
			if _elapsed < CRUMPLE_DUR:
				var cp: float = clampf(_elapsed / CRUMPLE_DUR, 0.0, 1.0)
				var ease_c: float = cp * cp * (3.0 - 2.0 * cp)
				_set_card_crumple(slot, ease_c)
				# 揉皱时轻微拧转，保留正面朝向镜头以便看清折痕明暗块面
				var dir_s: float = -1.0 if int(slot["ball_order"]) == 0 else 1.0
				card_root.position = start_p + Vector3(0.0, -0.04 * cp, 0.20 * sin(cp * PI))
				card_root.rotation = start_r + Vector3(deg_to_rad(12.0 * cp), deg_to_rad(14.0 * dir_s * cp), deg_to_rad(10.0 * dir_s * cp))
				card_root.scale = start_s
			else:
				if not bool(slot["switched_to_ball"]):
					slot["switched_to_ball"] = true
					card_root.visible = false
					ball_root.visible = true

				var b_ord: int = int(slot["ball_order"])
				# 近处纸团略晚 0.03s 起飞，双纸团空中错落有致
				var stagger: float = 0.03 if b_ord == 1 else 0.0
				var fp: float = clampf((_elapsed - CRUMPLE_DUR - stagger) / maxf(0.1, BALL_FLIGHT_DUR - stagger), 0.0, 1.0)
				if fp < 1.0:
					var ball_start: Vector3 = start_p + Vector3(0.0, -0.04, 0.0)
					# 严格限制抛物线最高点不超过屏幕中线（y = 0）：球心最高点控制在 -0.32 / -0.40，连同半径（~0.26）顶边也低于中线
					var max_center_y: float = -0.32 if b_ord == 0 else -0.40
					var z_bulge: float = 0.25 if b_ord == 0 else 0.42
					ball_root.position = _eval_low_parabola(ball_start, TRASH_MOUTH_POS, max_center_y, z_bulge, fp)
					var spin_sign: float = 1.0 if b_ord == 0 else -1.0
					ball_root.rotation = Vector3(fp * TAU * 1.4, fp * TAU * 1.8 * spin_sign, fp * TAU * 1.1)
					var b_sc: float = lerpf(1.04, 0.78, fp * fp)
					ball_root.scale = Vector3(b_sc, b_sc, b_sc)
				else:
					# 落进桶口（0.54s ~ 0.66s 沉入桶内，保证 c6_trash 在进桶瞬间清晰拍到纸团落入桶口与盖子弹起）
					var drop_p: float = clampf((_elapsed - IMPACT_TIME) / 0.13, 0.0, 1.0)
					var mouth_off := Vector3(-0.14 if b_ord == 0 else 0.14, 0.08, 0.05 if b_ord == 0 else -0.04)
					ball_root.position = (TRASH_MOUTH_POS + mouth_off).lerp(TRASH_POS + Vector3(0.0, 0.56 * TRASH_SCALE, 0.0), drop_p)
					var d_sc: float = lerpf(0.78, 0.42, drop_p)
					ball_root.scale = Vector3(d_sc, d_sc, d_sc)
					ball_root.visible = (drop_p < 0.96)

	# 进桶瞬间触发垃圾桶晃动 + 盖子弹跳 + 2D 计数 +2
	if not _impact_fired and _elapsed >= IMPACT_TIME:
		_impact_fired = true
		_trash_impact_timer = 0.0
		set_discard_count(_discard_total_visual + _discarded_count)
		trash_impact.emit(_discarded_count)

	if _elapsed >= CLOSE_TOTAL_DUR:
		_mode = StageMode.IDLE
		closing_finished.emit()


func _update_trash_impact_anim(dt: float) -> void:
	_trash_impact_timer += dt
	var t: float = _trash_impact_timer
	var dur: float = 0.24
	if t >= dur:
		_trash_impact_timer = -1.0
		if _trash_body_node != null:
			_trash_body_node.rotation = Vector3.ZERO
			_trash_body_node.scale = Vector3.ONE
		if _trash_lid_pivot != null:
			_trash_lid_pivot.position = _trash_lid_base_pos
			_trash_lid_pivot.rotation = _trash_lid_base_rot
		return

	var p: float = t / dur
	# 盖子弹起再落回（撞击前半段明显弹开）
	var lid_arc: float = sin(p * PI)
	if _trash_lid_pivot != null:
		_trash_lid_pivot.position = _trash_lid_base_pos + Vector3(-0.08 * lid_arc, 0.42 * lid_arc, 0.05 * lid_arc)
		_trash_lid_pivot.rotation = _trash_lid_base_rot + Vector3(deg_to_rad(-12.0 * lid_arc), 0.0, deg_to_rad(28.0 * lid_arc))

	# 桶身挤压晃动
	var wobble: float = sin(p * TAU * 1.5) * (1.0 - p)
	var sq: float = sin(p * PI) * (1.0 - p * 0.5)
	if _trash_body_node != null:
		_trash_body_node.rotation = Vector3(0.0, 0.0, deg_to_rad(-13.0 * wobble))
		_trash_body_node.scale = Vector3(1.0 + 0.14 * sq, 1.0 - 0.12 * sq, 1.0 + 0.14 * sq)


func _eval_low_parabola(p0: Vector3, p1: Vector3, max_center_y: float, z_bulge: float, t: float) -> Vector3:
	var x: float = lerpf(p0.x, p1.x, t)
	var z: float = lerpf(p0.z, p1.z, t) + 4.0 * t * (1.0 - t) * z_bulge
	# 解析控制抛物线最大高度，绝不超过 max_center_y（严格低于屏幕中线 y=0）
	var base_y: float = lerpf(p0.y, p1.y, t)
	var mid_y: float = (p0.y + p1.y) * 0.5
	var desired_lift: float = clampf(max_center_y - mid_y - 0.03, 0.08, 0.36)
	var y: float = base_y + 4.0 * t * (1.0 - t) * desired_lift
	y = minf(y, max_center_y)
	return Vector3(x, y, z)


## 点的时候要把点的位置传进来：手机上“鼠标位置”只跟第一根手指走，拿它算会点不中
func _pick_card_under_mouse(at: Vector2 = Vector2.INF) -> void:
	if _camera_3d == null or _vp_3d == null:
		return
	var local_mouse: Vector2 = at if at.is_finite() else get_local_mouse_position()
	var my_sz: Vector2 = size if size.x > 10.0 else Vector2(1280.0, 720.0)
	if local_mouse.x < 0.0 or local_mouse.y < 0.0 or local_mouse.x > my_sz.x or local_mouse.y > my_sz.y:
		if _hovered_idx != -1:
			_hovered_idx = -1
			card_hovered.emit(-1)
		return

	var vp_sz: Vector2 = Vector2(_vp_3d.size)
	var vp_mouse := Vector2(local_mouse.x * (vp_sz.x / maxf(1.0, my_sz.x)), local_mouse.y * (vp_sz.y / maxf(1.0, my_sz.y)))
	var ray_o: Vector3 = _camera_3d.project_ray_origin(vp_mouse)
	var ray_d: Vector3 = _camera_3d.project_ray_normal(vp_mouse)

	var best_idx: int = -1
	var best_dist: float = 1e9
	var best_norm := Vector2.ZERO
	var hw: float = CARD_W * 0.51
	var hh: float = CARD_H * 0.51

	for i: int in range(_active_count):
		var slot: Dictionary = _card_slots[i]
		var card_root: Node3D = slot["card_root"] as Node3D
		if not card_root.visible:
			continue
		var inv_xform: Transform3D = card_root.global_transform.affine_inverse()
		var lo: Vector3 = inv_xform * ray_o
		var ld: Vector3 = inv_xform.basis * ray_d
		if absf(ld.z) < 1e-5:
			continue
		var t_hit: float = -lo.z / ld.z
		if t_hit <= 0.0:
			continue
		var hit_local: Vector3 = lo + ld * t_hit
		if absf(hit_local.x) <= hw and absf(hit_local.y) <= hh:
			var hit_world: Vector3 = card_root.global_transform * hit_local
			var dist_cam: float = hit_world.distance_squared_to(ray_o)
			if dist_cam < best_dist:
				best_dist = dist_cam
				best_idx = i
				best_norm = Vector2(
					clampf(hit_local.x / (CARD_W * 0.5), -1.0, 1.0),
					clampf(hit_local.y / (CARD_H * 0.5), -1.0, 1.0)
				)

	if best_idx != _hovered_idx:
		_hovered_idx = best_idx
		card_hovered.emit(_hovered_idx)
	if best_idx >= 0:
		_hover_mouse_norm = best_norm


func _gui_input(event: InputEvent) -> void:
	if _mode != StageMode.INTERACTIVE:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_pick_card_under_mouse(mb.position)
			if mb.pressed:
				if _hovered_idx >= 0:
					_pressed_idx = _hovered_idx
					accept_event()
			else:
				var clicked: int = _pressed_idx
				_pressed_idx = -1
				if clicked >= 0 and clicked == _hovered_idx:
					accept_event()
					card_clicked.emit(clicked)


static func _ease_out_back(x: float) -> float:
	var c1: float = 1.70158
	var c3: float = c1 + 1.0
	var t: float = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + c3 * t * t * t + c1 * t * t


# ============================================================================
# 程序化 3D 网格构建（卡牌细分网格 + 厚度边、细分二十面体纸团、低多边形垃圾桶与盖）
# ============================================================================

static func _project_to_rounded_rect(gx: float, gy: float, rx: float, ry: float, cr: float) -> Dictionary:
	var ix: float = rx - cr
	var iy: float = ry - cr
	var ax: float = absf(gx)
	var ay: float = absf(gy)
	var dx: float = maxf(ax - ix, 0.0)
	var dy: float = maxf(ay - iy, 0.0)
	var dist: float = sqrt(dx * dx + dy * dy)
	var px: float = gx
	var py: float = gy
	if dist > cr and dist > 1e-5:
		var sc: float = cr / dist
		px = signf(gx) * (ix + dx * sc)
		py = signf(gy) * (iy + dy * sc)

	var out_xy := Vector2.ZERO
	if dx > 1e-4 and dy > 1e-4:
		out_xy = Vector2(signf(gx) * dx, signf(gy) * dy).normalized()
	elif ax >= rx - 1e-4:
		out_xy = Vector2(signf(gx), 0.0)
	elif ay >= ry - 1e-4:
		out_xy = Vector2(0.0, signf(gy))
	return {"pos": Vector2(px, py), "out_xy": out_xy}


static func _encode_normal_color(n: Vector3) -> Color:
	var nn: Vector3 = n.normalized() if n.length_squared() > 1e-8 else Vector3.UP
	return Color(nn.x * 0.5 + 0.5, nn.y * 0.5 + 0.5, nn.z * 0.5 + 0.5, 1.0)


static func _build_card_mesh(sx: int, sy: int, thick: float) -> ArrayMesh:
	var hx: float = CARD_W * 0.5
	var hy: float = CARD_H * 0.5
	var hz: float = thick * 0.5
	# 略微内缩 1.6% 以贴合 PNG 手绘黑边内缘，圆角用贴图 alpha 裁切同时避免侧边露出白角
	var rx: float = hx * 0.984
	var ry: float = hy * 0.984
	var cr: float = CARD_CORNER_R

	var cols: int = sx + 1
	var rows: int = sy + 1

	var grid_xy: Array[Vector2] = []
	var grid_out: Array[Vector2] = []
	grid_xy.resize(cols * rows)
	grid_out.resize(cols * rows)

	for iy: int in range(rows):
		var ty: float = float(iy) / float(sy)
		var gy: float = lerpf(ry, -ry, ty)
		for ix: int in range(cols):
			var tx: float = float(ix) / float(sx)
			var gx: float = lerpf(-rx, rx, tx)
			var pr: Dictionary = _project_to_rounded_rect(gx, gy, rx, ry, cr)
			var idx: int = iy * cols + ix
			grid_xy[idx] = pr["pos"] as Vector2
			grid_out[idx] = pr["out_xy"] as Vector2

	var mesh := ArrayMesh.new()

	# --- Surface 0: 正面 (+Z) ---
	var f_verts := PackedVector3Array()
	var f_norms := PackedVector3Array()
	var f_uvs := PackedVector2Array()
	var f_cols := PackedColorArray()
	var f_idx := PackedInt32Array()

	for iy: int in range(rows):
		for ix: int in range(cols):
			var idx: int = iy * cols + ix
			var p2: Vector2 = grid_xy[idx]
			var out2: Vector2 = grid_out[idx]
			var is_border: bool = (ix == 0 or ix == sx or iy == 0 or iy == sy)
			var sm_n: Vector3 = Vector3(out2.x, out2.y, 0.35).normalized() if (is_border and out2.length_squared() > 0.01) else Vector3(0.0, 0.0, 1.0)
			f_verts.append(Vector3(p2.x, p2.y, hz))
			f_norms.append(Vector3(0.0, 0.0, 1.0))
			f_uvs.append(Vector2(clampf(p2.x / CARD_W + 0.5, 0.0, 1.0), clampf(0.5 - p2.y / CARD_H, 0.0, 1.0)))
			f_cols.append(_encode_normal_color(sm_n))

	for iy: int in range(sy):
		for ix: int in range(sx):
			var a: int = iy * cols + ix
			var b: int = a + 1
			var c: int = a + cols + 1
			var d: int = a + cols
			f_idx.append(a)
			f_idx.append(b)
			f_idx.append(c)
			f_idx.append(a)
			f_idx.append(c)
			f_idx.append(d)

	var f_arr: Array = []
	f_arr.resize(Mesh.ARRAY_MAX)
	f_arr[Mesh.ARRAY_VERTEX] = f_verts
	f_arr[Mesh.ARRAY_NORMAL] = f_norms
	f_arr[Mesh.ARRAY_TEX_UV] = f_uvs
	f_arr[Mesh.ARRAY_COLOR] = f_cols
	f_arr[Mesh.ARRAY_INDEX] = f_idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f_arr)

	# --- Surface 1: 背面 (-Z) ---
	var b_verts := PackedVector3Array()
	var b_norms := PackedVector3Array()
	var b_uvs := PackedVector2Array()
	var b_cols := PackedColorArray()
	var b_idx := PackedInt32Array()

	for iy: int in range(rows):
		for ix: int in range(cols):
			var idx: int = iy * cols + ix
			var p2: Vector2 = grid_xy[idx]
			var out2: Vector2 = grid_out[idx]
			var is_border: bool = (ix == 0 or ix == sx or iy == 0 or iy == sy)
			var sm_n: Vector3 = Vector3(out2.x, out2.y, -0.35).normalized() if (is_border and out2.length_squared() > 0.01) else Vector3(0.0, 0.0, -1.0)
			b_verts.append(Vector3(p2.x, p2.y, -hz))
			b_norms.append(Vector3(0.0, 0.0, -1.0))
			# 背面水平镜像 UV，确保绕 Y 翻到背面时图案正立不镜像
			b_uvs.append(Vector2(clampf(0.5 - p2.x / CARD_W, 0.0, 1.0), clampf(0.5 - p2.y / CARD_H, 0.0, 1.0)))
			b_cols.append(_encode_normal_color(sm_n))

	for iy: int in range(sy):
		for ix: int in range(sx):
			var a: int = iy * cols + ix
			var b: int = a + 1
			var c: int = a + cols + 1
			var d: int = a + cols
			b_idx.append(a)
			b_idx.append(c)
			b_idx.append(b)
			b_idx.append(a)
			b_idx.append(d)
			b_idx.append(c)

	var b_arr: Array = []
	b_arr.resize(Mesh.ARRAY_MAX)
	b_arr[Mesh.ARRAY_VERTEX] = b_verts
	b_arr[Mesh.ARRAY_NORMAL] = b_norms
	b_arr[Mesh.ARRAY_TEX_UV] = b_uvs
	b_arr[Mesh.ARRAY_COLOR] = b_cols
	b_arr[Mesh.ARRAY_INDEX] = b_idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b_arr)

	# --- Surface 2: 米白色厚度侧边（顺着圆角外圈首尾闭合） ---
	var perim: Array[int] = []
	# 顶边 左->右
	for ix: int in range(sx):
		perim.append(ix)
	# 右边 上->下
	for iy: int in range(sy):
		perim.append(iy * cols + sx)
	# 底边 右->左
	for ix: int in range(sx, 0, -1):
		perim.append(sy * cols + ix)
	# 左边 下->上
	for iy: int in range(sy, 0, -1):
		perim.append(iy * cols)

	var r_verts := PackedVector3Array()
	var r_norms := PackedVector3Array()
	var r_uvs := PackedVector2Array()
	var r_cols := PackedColorArray()
	var r_idx := PackedInt32Array()

	var p_cnt: int = perim.size()
	for k: int in range(p_cnt):
		var i0: int = perim[k]
		var i1: int = perim[(k + 1) % p_cnt]
		var p0: Vector2 = grid_xy[i0]
		var p1: Vector2 = grid_xy[i1]
		var seg: Vector2 = p1 - p0
		if seg.length_squared() < 1e-8:
			continue
		# 顺时针遍历外圈，向外法线为 (-seg.y, seg.x)
		var face_n2: Vector2 = Vector2(-seg.y, seg.x).normalized()
		var face_n := Vector3(face_n2.x, face_n2.y, 0.0)
		var out0: Vector2 = grid_out[i0] if grid_out[i0].length_squared() > 0.01 else face_n2
		var out1: Vector2 = grid_out[i1] if grid_out[i1].length_squared() > 0.01 else face_n2

		var base_v: int = r_verts.size()
		r_verts.append(Vector3(p0.x, p0.y, hz))
		r_verts.append(Vector3(p0.x, p0.y, -hz))
		r_verts.append(Vector3(p1.x, p1.y, -hz))
		r_verts.append(Vector3(p1.x, p1.y, hz))
		for _m: int in range(4):
			r_norms.append(face_n)
		r_uvs.append(Vector2(0.0, 0.0))
		r_uvs.append(Vector2(0.0, 1.0))
		r_uvs.append(Vector2(1.0, 1.0))
		r_uvs.append(Vector2(1.0, 0.0))
		r_cols.append(_encode_normal_color(Vector3(out0.x, out0.y, 0.35)))
		r_cols.append(_encode_normal_color(Vector3(out0.x, out0.y, -0.35)))
		r_cols.append(_encode_normal_color(Vector3(out1.x, out1.y, -0.35)))
		r_cols.append(_encode_normal_color(Vector3(out1.x, out1.y, 0.35)))

		r_idx.append(base_v)
		r_idx.append(base_v + 1)
		r_idx.append(base_v + 2)
		r_idx.append(base_v)
		r_idx.append(base_v + 2)
		r_idx.append(base_v + 3)

	var r_arr: Array = []
	r_arr.resize(Mesh.ARRAY_MAX)
	r_arr[Mesh.ARRAY_VERTEX] = r_verts
	r_arr[Mesh.ARRAY_NORMAL] = r_norms
	r_arr[Mesh.ARRAY_TEX_UV] = r_uvs
	r_arr[Mesh.ARRAY_COLOR] = r_cols
	r_arr[Mesh.ARRAY_INDEX] = r_idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r_arr)

	return mesh


static func _build_paper_ball_mesh(seed_val: float) -> ArrayMesh:
	# 二十面体细分 1 次（42 顶点，80 三角面）+ 折痕噪声顶点位移，平直着色 + COLOR 平滑外扩法线
	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_v: Array[Vector3] = [
		Vector3(-1.0, phi, 0.0), Vector3(1.0, phi, 0.0), Vector3(-1.0, -phi, 0.0), Vector3(1.0, -phi, 0.0),
		Vector3(0.0, -1.0, phi), Vector3(0.0, 1.0, phi), Vector3(0.0, -1.0, -phi), Vector3(0.0, 1.0, -phi),
		Vector3(phi, 0.0, -1.0), Vector3(phi, 0.0, 1.0), Vector3(-phi, 0.0, -1.0), Vector3(-phi, 0.0, 1.0),
	]
	var verts_u: Array[Vector3] = []
	for v: Vector3 in raw_v:
		verts_u.append(v.normalized())

	var base_faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]

	# 细分 1 次
	var mid_cache: Dictionary = {}
	var faces: Array[Vector3i] = []
	for f: Vector3i in base_faces:
		var ab: int = _get_midpoint_index(verts_u, mid_cache, f.x, f.y)
		var bc: int = _get_midpoint_index(verts_u, mid_cache, f.y, f.z)
		var ca: int = _get_midpoint_index(verts_u, mid_cache, f.z, f.x)
		faces.append(Vector3i(f.x, ab, ca))
		faces.append(Vector3i(f.y, bc, ab))
		faces.append(Vector3i(f.z, ca, bc))
		faces.append(Vector3i(ab, bc, ca))

	# 确定性多频尖锐折痕位移（纸团感，而非光滑圆球）
	var disp_v: Array[Vector3] = []
	disp_v.resize(verts_u.size())
	var smooth_n: Array[Vector3] = []
	smooth_n.resize(verts_u.size())
	for i: int in range(verts_u.size()):
		var d: Vector3 = verts_u[i]
		var n1: float = absf(sin(d.x * 4.3 + d.y * 3.1 + seed_val)) * 2.0 - 1.0
		var n2: float = absf(cos(d.y * 5.2 - d.z * 4.7 + seed_val * 1.7)) * 2.0 - 1.0
		var n3: float = sin((d.x - d.z) * 6.1 + d.y * 2.4 + seed_val * 2.3)
		var r: float = 0.33 * (1.0 + 0.19 * n1 + 0.13 * n2 + 0.08 * n3)
		disp_v[i] = d * r
		smooth_n[i] = Vector3.ZERO

	# 预先累加平滑法线供反面壳黑描边使用，确保棱边外扩不裂缝
	for f: Vector3i in faces:
		var p0: Vector3 = disp_v[f.x]
		var p1: Vector3 = disp_v[f.y]
		var p2: Vector3 = disp_v[f.z]
		var fn: Vector3 = (p2 - p0).cross(p1 - p0)
		if fn.dot(p0 + p1 + p2) < 0.0:
			fn = -fn
		smooth_n[f.x] += fn
		smooth_n[f.y] += fn
		smooth_n[f.z] += fn

	for i: int in range(smooth_n.size()):
		smooth_n[i] = smooth_n[i].normalized() if smooth_n[i].length_squared() > 1e-8 else verts_u[i]

	# 输出平直着色的非共享三角面
	var out_verts := PackedVector3Array()
	var out_norms := PackedVector3Array()
	var out_uvs := PackedVector2Array()
	var out_cols := PackedColorArray()

	for f: Vector3i in faces:
		var ids: Array[int] = [f.x, f.y, f.z]
		var p0: Vector3 = disp_v[ids[0]]
		var p1: Vector3 = disp_v[ids[1]]
		var p2: Vector3 = disp_v[ids[2]]
		var fn: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
		if fn.dot(p0 + p1 + p2) < 0.0:
			# 调整绕序使其严格朝外
			var tmp: int = ids[1]
			ids[1] = ids[2]
			ids[2] = tmp
			p1 = disp_v[ids[1]]
			p2 = disp_v[ids[2]]
			fn = (p2 - p0).cross(p1 - p0).normalized()

		for vi: int in ids:
			var pv: Vector3 = disp_v[vi]
			var ud: Vector3 = verts_u[vi]
			out_verts.append(pv)
			out_norms.append(fn)
			# 将牌面贴图核心区域（0.10~0.90）包裹在纸团表面，避免采到透明圆角边
			var u: float = clampf(0.10 + (atan2(ud.x, ud.z) / TAU + 0.5) * 0.80, 0.08, 0.92)
			var v: float = clampf(0.10 + (0.5 - ud.y * 0.5) * 0.80, 0.08, 0.92)
			out_uvs.append(Vector2(u, v))
			out_cols.append(_encode_normal_color(smooth_n[vi]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_verts
	arrays[Mesh.ARRAY_NORMAL] = out_norms
	arrays[Mesh.ARRAY_TEX_UV] = out_uvs
	arrays[Mesh.ARRAY_COLOR] = out_cols

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _get_midpoint_index(verts: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var lo: int = mini(a, b)
	var hi: int = maxi(a, b)
	var key: int = (lo << 16) | hi
	if cache.has(key):
		return int(cache[key])
	var mid: Vector3 = (verts[lo] + verts[hi]).normalized()
	var idx: int = verts.size()
	verts.append(mid)
	cache[key] = idx
	return idx


static func _append_flat_quad(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	sm0: Vector3, sm1: Vector3, sm2: Vector3, sm3: Vector3
) -> void:
	var fn: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
	var pts: Array[Vector3] = [p0, p1, p2, p0, p2, p3]
	var sms: Array[Vector3] = [sm0, sm1, sm2, sm0, sm2, sm3]
	for k: int in range(6):
		verts.append(pts[k])
		norms.append(fn)
		cols.append(_encode_normal_color(sms[k]))


static func _build_trash_body_mesh() -> ArrayMesh:
	# 圆台桶身（底半径 0.34，顶半径 0.46，高 0.84）+ 10 道竖条凹槽黑条纹 + 顶口卷边 + 内部暗腔
	var mesh := ArrayMesh.new()
	var g_v := PackedVector3Array()
	var g_n := PackedVector3Array()
	var g_c := PackedColorArray()

	var s_v := PackedVector3Array()
	var s_n := PackedVector3Array()
	var s_c := PackedColorArray()

	var in_v := PackedVector3Array()
	var in_n := PackedVector3Array()
	var in_c := PackedColorArray()

	var flutes: int = 10
	var steps: int = flutes * 2 # 交替：外凸灰筋 + 内凹黑槽
	var r_bot_out: float = 0.35
	var r_top_out: float = 0.46
	var r_bot_in: float = 0.305
	var r_top_in: float = 0.405
	var y_bot: float = 0.0
	var y_top: float = 0.78
	var y_lip_top: float = 0.86
	var r_lip: float = 0.495
	var r_cavity: float = 0.42

	# 1. 桶身外壁（交替灰筋与凹槽黑条纹）
	for i: int in range(steps):
		var a0: float = float(i) / float(steps) * TAU
		var a1: float = float(i + 1) / float(steps) * TAU
		var is_groove: bool = (i % 2 == 1)

		var rb: float = r_bot_in if is_groove else r_bot_out
		var rt: float = r_top_in if is_groove else r_top_out

		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))

		var b0 := Vector3(d0.x * rb, y_bot, d0.z * rb)
		var b1 := Vector3(d1.x * rb, y_bot, d1.z * rb)
		var t0 := Vector3(d0.x * rt, y_top, d0.z * rt)
		var t1 := Vector3(d1.x * rt, y_top, d1.z * rt)

		var sm_b0: Vector3 = (d0 + Vector3(0.0, -0.22, 0.0)).normalized()
		var sm_b1: Vector3 = (d1 + Vector3(0.0, -0.22, 0.0)).normalized()
		var sm_t0: Vector3 = (d0 + Vector3(0.0, 0.12, 0.0)).normalized()
		var sm_t1: Vector3 = (d1 + Vector3(0.0, 0.12, 0.0)).normalized()

		if is_groove:
			_append_flat_quad(s_v, s_n, s_c, b0, b1, t1, t0, sm_b0, sm_b1, sm_t1, sm_t0)
			# 凹槽左右侧壁（朝向凹槽内侧，归为黑条纹）
			var ob0 := Vector3(d0.x * r_bot_out, y_bot, d0.z * r_bot_out)
			var ot0 := Vector3(d0.x * r_top_out, y_top, d0.z * r_top_out)
			var ob1 := Vector3(d1.x * r_bot_out, y_bot, d1.z * r_bot_out)
			var ot1 := Vector3(d1.x * r_top_out, y_top, d1.z * r_top_out)
			_append_flat_quad(s_v, s_n, s_c, ob0, b0, t0, ot0, sm_b0, sm_b0, sm_t0, sm_t0)
			_append_flat_quad(s_v, s_n, s_c, b1, ob1, ot1, t1, sm_b1, sm_b1, sm_t1, sm_t1)
		else:
			_append_flat_quad(g_v, g_n, g_c, b0, b1, t1, t0, sm_b0, sm_b1, sm_t1, sm_t0)

		# 2. 顶部厚卷边（一圈灰金属箍）
		var lb0 := Vector3(d0.x * r_lip, y_top, d0.z * r_lip)
		var lb1 := Vector3(d1.x * r_lip, y_top, d1.z * r_lip)
		var lt0 := Vector3(d0.x * r_lip, y_lip_top, d0.z * r_lip)
		var lt1 := Vector3(d1.x * r_lip, y_lip_top, d1.z * r_lip)
		var ic0 := Vector3(d0.x * r_cavity, y_lip_top, d0.z * r_cavity)
		var ic1 := Vector3(d1.x * r_cavity, y_lip_top, d1.z * r_cavity)

		var sm_lt0: Vector3 = (d0 + Vector3(0.0, 0.55, 0.0)).normalized()
		var sm_lt1: Vector3 = (d1 + Vector3(0.0, 0.55, 0.0)).normalized()
		# 卷边下沿台阶 + 外侧 + 顶缘
		_append_flat_quad(g_v, g_n, g_c, Vector3(d0.x * r_top_out, y_top, d0.z * r_top_out), Vector3(d1.x * r_top_out, y_top, d1.z * r_top_out), lb1, lb0, sm_t0, sm_t1, d1, d0)
		_append_flat_quad(g_v, g_n, g_c, lb0, lb1, lt1, lt0, d0, d1, sm_lt1, sm_lt0)
		_append_flat_quad(g_v, g_n, g_c, lt0, lt1, ic1, ic0, sm_lt0, sm_lt1, Vector3.UP, Vector3.UP)

		# 3. 桶底封口（灰，法线朝下）
		var center_bot := Vector3(0.0, y_bot, 0.0)
		var ob0_c := Vector3(d0.x * r_bot_out, y_bot, d0.z * r_bot_out)
		var ob1_c := Vector3(d1.x * r_bot_out, y_bot, d1.z * r_bot_out)
		g_v.append(center_bot)
		g_v.append(ob1_c)
		g_v.append(ob0_c)
		for _k: int in range(3):
			g_n.append(Vector3.DOWN)
		g_c.append(_encode_normal_color(Vector3.DOWN))
		g_c.append(_encode_normal_color(sm_b1))
		g_c.append(_encode_normal_color(sm_b0))

		# 4. 暗腔内壁（朝向桶心）与黑底（朝上）
		var ib0 := Vector3(d0.x * (r_cavity * 0.85), y_top - 0.30, d0.z * (r_cavity * 0.85))
		var ib1 := Vector3(d1.x * (r_cavity * 0.85), y_top - 0.30, d1.z * (r_cavity * 0.85))
		_append_flat_quad(in_v, in_n, in_c, ic0, ic1, ib1, ib0, -d0, -d1, -d1, -d0)
		in_v.append(Vector3(0.0, y_top - 0.30, 0.0))
		in_v.append(ib0)
		in_v.append(ib1)
		for _k: int in range(3):
			in_n.append(Vector3.UP)
			in_c.append(_encode_normal_color(Vector3.UP))

	for surf: Array in [[g_v, g_n, g_c], [s_v, s_n, s_c], [in_v, in_n, in_c]]:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = surf[0]
		arr[Mesh.ARRAY_NORMAL] = surf[1]
		arr[Mesh.ARRAY_COLOR] = surf[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	return mesh


static func _build_trash_lid_mesh() -> ArrayMesh:
	# 低多边形圆盘桶盖（阶梯盖面 + 顶部提手，平涂灰 + 反面壳黑描边）
	var mesh := ArrayMesh.new()
	var g_v := PackedVector3Array()
	var g_n := PackedVector3Array()
	var g_c := PackedColorArray()

	var u_v := PackedVector3Array()
	var u_n := PackedVector3Array()
	var u_c := PackedColorArray()

	var segs: int = 14
	var r_brim: float = 0.51
	var r_dome: float = 0.40
	var h_brim: float = 0.065
	var h_dome: float = 0.135

	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))

		var b0 := Vector3(d0.x * r_brim, 0.0, d0.z * r_brim)
		var b1 := Vector3(d1.x * r_brim, 0.0, d1.z * r_brim)
		var m0 := Vector3(d0.x * r_brim, h_brim, d0.z * r_brim)
		var m1 := Vector3(d1.x * r_brim, h_brim, d1.z * r_brim)
		var t0 := Vector3(d0.x * r_dome, h_dome, d0.z * r_dome)
		var t1 := Vector3(d1.x * r_dome, h_dome, d1.z * r_dome)

		var sm_b0: Vector3 = (d0 + Vector3(0.0, -0.35, 0.0)).normalized()
		var sm_b1: Vector3 = (d1 + Vector3(0.0, -0.35, 0.0)).normalized()
		var sm_m0: Vector3 = (d0 + Vector3(0.0, 0.45, 0.0)).normalized()
		var sm_m1: Vector3 = (d1 + Vector3(0.0, 0.45, 0.0)).normalized()
		var sm_t0: Vector3 = (d0 * 0.45 + Vector3(0.0, 0.90, 0.0)).normalized()
		var sm_t1: Vector3 = (d1 * 0.45 + Vector3(0.0, 0.90, 0.0)).normalized()

		# 盖边立面 + 斜坡 + 顶面
		_append_flat_quad(g_v, g_n, g_c, b0, b1, m1, m0, sm_b0, sm_b1, sm_m1, sm_m0)
		_append_flat_quad(g_v, g_n, g_c, m0, m1, t1, t0, sm_m0, sm_m1, sm_t1, sm_t0)
		g_v.append(Vector3(0.0, h_dome, 0.0))
		g_v.append(t0)
		g_v.append(t1)
		for _k: int in range(3):
			g_n.append(Vector3.UP)
		g_c.append(_encode_normal_color(Vector3.UP))
		g_c.append(_encode_normal_color(sm_t0))
		g_c.append(_encode_normal_color(sm_t1))

		# 盖底暗面
		u_v.append(Vector3(0.0, 0.0, 0.0))
		u_v.append(b1)
		u_v.append(b0)
		for _k: int in range(3):
			u_n.append(Vector3.DOWN)
		u_c.append(_encode_normal_color(Vector3.DOWN))
		u_c.append(_encode_normal_color(sm_b1))
		u_c.append(_encode_normal_color(sm_b0))

	# 顶部 U 形粗提手（3 个低多边形方柱）
	_append_box_to_arrays(g_v, g_n, g_c, Vector3(-0.14, h_dome + 0.055, 0.0), Vector3(0.07, 0.12, 0.08))
	_append_box_to_arrays(g_v, g_n, g_c, Vector3(0.14, h_dome + 0.055, 0.0), Vector3(0.07, 0.12, 0.08))
	_append_box_to_arrays(g_v, g_n, g_c, Vector3(0.0, h_dome + 0.11, 0.0), Vector3(0.36, 0.065, 0.085))

	for surf: Array in [[g_v, g_n, g_c], [u_v, u_n, u_c]]:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = surf[0]
		arr[Mesh.ARRAY_NORMAL] = surf[1]
		arr[Mesh.ARRAY_COLOR] = surf[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	return mesh


static func _append_box_to_arrays(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	center: Vector3,
	sz: Vector3
) -> void:
	var h: Vector3 = sz * 0.5
	var c000 := center + Vector3(-h.x, -h.y, -h.z)
	var c100 := center + Vector3(h.x, -h.y, -h.z)
	var c110 := center + Vector3(h.x, h.y, -h.z)
	var c010 := center + Vector3(-h.x, h.y, -h.z)
	var c001 := center + Vector3(-h.x, -h.y, h.z)
	var c101 := center + Vector3(h.x, -h.y, h.z)
	var c111 := center + Vector3(h.x, h.y, h.z)
	var c011 := center + Vector3(-h.x, h.y, h.z)

	var s000 := Vector3(-1, -1, -1).normalized()
	var s100 := Vector3(1, -1, -1).normalized()
	var s110 := Vector3(1, 1, -1).normalized()
	var s010 := Vector3(-1, 1, -1).normalized()
	var s001 := Vector3(-1, -1, 1).normalized()
	var s101 := Vector3(1, -1, 1).normalized()
	var s111 := Vector3(1, 1, 1).normalized()
	var s011 := Vector3(-1, 1, 1).normalized()

	# +Z, -Z, +X, -X, +Y, -Y
	_append_flat_quad(verts, norms, cols, c001, c011, c111, c101, s001, s011, s111, s101)
	_append_flat_quad(verts, norms, cols, c100, c110, c010, c000, s100, s110, s010, s000)
	_append_flat_quad(verts, norms, cols, c101, c111, c110, c100, s101, s111, s110, s100)
	_append_flat_quad(verts, norms, cols, c000, c010, c011, c001, s000, s010, s011, s001)
	_append_flat_quad(verts, norms, cols, c011, c010, c110, c111, s011, s010, s110, s111)
	_append_flat_quad(verts, norms, cols, c000, c001, c101, c100, s000, s001, s101, s100)

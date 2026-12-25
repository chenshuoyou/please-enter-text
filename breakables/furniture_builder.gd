class_name FurnitureBuilder
extends RefCounted

# 用 Godot 内置基础几何网格拼接 5 种 3D 家具，配置程序化贴图与反向外壳描边

const _TV_SHADER_CODE: String = """
shader_type spatial;

uniform vec4 screen_color : source_color = vec4(0.29, 0.816, 1.0, 1.0);
uniform vec4 hi_color : source_color = vec4(0.91, 0.984, 1.0, 1.0);
uniform vec4 spark_color : source_color = vec4(1.0, 0.945, 0.659, 1.0);
uniform vec4 dark_color : source_color = vec4(0.227, 0.227, 0.275, 1.0);
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength = 1.9;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	float scan = 0.92 + 0.08 * sin(uv.y * 110.0);
	float sheen = smoothstep(0.09, 0.0, abs((uv.x - uv.y * 0.35) - 0.32)) * 0.35;
	vec3 col = mix(screen_color.rgb, hi_color.rgb, sheen) * scan;
	float dim = 1.0;

	if (glitch_amount > 0.01 || damage > 0.01) {
		// 损伤越高，雪花刷新频率越快、黑屏闪烁越频繁、屏幕整体越暗
		float flick_speed = mix(14.0, 48.0, damage);
		float t = floor(TIME * flick_speed);
		float flick_rng = hash21(vec2(t * 0.73, 19.1));
		float burst_thresh = mix(0.62, 0.14, damage);
		float active_snow = (flick_rng > burst_thresh) ? 1.0 : mix(0.35, 0.85, damage);
		float eff_glitch = clamp(max(glitch_amount, damage * 0.75) * active_snow, 0.0, 1.0);

		vec2 cell = floor(uv * vec2(52.0, 36.0));
		float snow = hash21(cell + vec2(t * 1.37, t * 2.91));
		float band = hash21(vec2(floor(uv.y * 14.0), t));
		vec3 snow_col = mix(dark_color.rgb, hi_color.rgb, snow * mix(0.95, 0.55, damage));
		if (band > mix(0.82, 0.58, damage)) {
			snow_col = mix(snow_col, spark_color.rgb, 0.62);
		}
		col = mix(col, snow_col, eff_glitch);

		// 随损伤变暗 + 随机黑场闪烁掉帧
		dim = mix(1.0, 0.38, damage);
		float drop_rng = hash21(vec2(t * 1.91, 41.7));
		if (drop_rng > mix(0.92, 0.44, damage)) {
			dim *= mix(0.55, 0.16, damage);
			col = mix(col, dark_color.rgb, mix(0.35, 0.75, damage));
		}
	}

	col = mix(col * dim, vec3(1.0), flash_amount);
	ALBEDO = col;
	ROUGHNESS = 0.16;
	EMISSION = col * (emission_strength * mix(dim, 1.0, flash_amount) + flash_amount * 1.6);
}
"""

const _PAL = preload("res://config/palette.gd")
const _CRACK_SHADER: Shader = preload("res://fx/crack_overlay.gdshader")

static var _tv_shader: Shader = null


static func _create_crack_material(
	pattern_mode: int,
	crack_col: Color,
	inner_col: Color,
	has_inner: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _CRACK_SHADER
	mat.set_shader_parameter("pattern_mode", pattern_mode)
	mat.set_shader_parameter("hit_count", 0)
	mat.set_shader_parameter("damage", 0.0)
	mat.set_shader_parameter("crack_color", crack_col)
	mat.set_shader_parameter("inner_color", inner_col)
	mat.set_shader_parameter("has_inner_edge", has_inner)
	mat.set_shader_parameter("root_inv_transform", Transform3D.IDENTITY)
	mat.set_shader_parameter("use_root_inv", true)
	return mat


static func _attach_crack_pass(base_mat: Material, crack_mat: ShaderMaterial) -> void:
	if base_mat == null or crack_mat == null:
		return
	# 把裂纹叠加层插入在基础材质与反向外壳描边之间，避免改动共享描边材质
	if base_mat.next_pass != null and crack_mat.next_pass == null:
		crack_mat.next_pass = base_mat.next_pass
	base_mat.next_pass = crack_mat


static func get_book_palette() -> Array[Color]:
	return [
		_PAL.SHIRT,
		_PAL.PANTS,
		_PAL.CLOTH,
		_PAL.COIN,
		_PAL.TV_SCREEN,
		_PAL.PAINTING_A,
		_PAL.PAINTING_B,
		_PAL.WALL_TOP,
	]


static func build_furniture(
	mat_type: int,
	size: Vector3,
	tv_emission: float = 1.9,
	color_override: Color = Color.TRANSPARENT
) -> Dictionary:
	var root := Node3D.new()
	root.name = "VisualRoot"

	var flash_mats: Array[StandardMaterial3D] = []
	var col_shapes: Array[Dictionary] = []
	var result: Dictionary = {
		"visual_root": root,
		"flash_materials": flash_mats,
		"collision_shapes": col_shapes,
		"glass_image": null,
		"glass_texture": null,
		"cloth_image": null,
		"cloth_texture": null,
		"metal_mesh_inst": null,
		"metal_mesh": null,
		"metal_material": null,
		"metal_seam_inst": null,
		"metal_handles": [],
		"tv_screen_mat": null,
		"tv_screen_crack_mat": null,
		"tv_screen_center": Vector3.ZERO,
		"tv_screen_size": Vector2.ZERO,
		"crack_mat": null,
		"bookshelf_books": [],
		"safe_door_root": null,
		"safe_door_mat": null,
		"car_headlight_mat": null,
		"car_taillight_mat": null,
		"siren_red_mat": null,
		"siren_blue_mat": null,
		"news_dish_pivot": null,
		"news_live_label": null,
	}

	match mat_type:
		BreakableMaterials.Type.GLASS:
			_build_glass_cabinet(root, size, result)
		BreakableMaterials.Type.WOOD:
			_build_bookshelf(root, size, result)
		BreakableMaterials.Type.METAL:
			_build_fridge(root, size, result)
		BreakableMaterials.Type.CLOTH:
			_build_sofa(root, size, result)
		BreakableMaterials.Type.ELECTRIC:
			_build_tv_stand(root, size, result, tv_emission)
		BreakableMaterials.Type.SAFE:
			_build_safe(root, size, result)
		BreakableMaterials.Type.WINDOW:
			_build_window_pane(root, size, result)
		BreakableMaterials.Type.CAMERA:
			_build_camera(root, size, result)
		BreakableMaterials.Type.SHELF:
			_build_store_shelf(root, size, result)
		BreakableMaterials.Type.REGISTER:
			_build_cash_register(root, size, result)
		BreakableMaterials.Type.CAR:
			_build_car(root, size, result, color_override, false)
		BreakableMaterials.Type.POLICE_CAR:
			_build_car(root, size, result, _PAL.POLICE_CAR_DARK, true)
		BreakableMaterials.Type.NEWS_VAN:
			_build_news_van(root, size, result)
		BreakableMaterials.Type.MOTO:
			var m_info: Dictionary = TroopModels.build_moto_mesh(root, true)
			result["car_headlight_mat"] = m_info["headlight_mat"]
			result["car_taillight_mat"] = m_info["taillight_mat"]
			result["siren_red_mat"] = m_info["siren_red_mat"]
			result["siren_blue_mat"] = m_info["siren_blue_mat"]
			(result["collision_shapes"] as Array).append({"size": size, "offset": Vector3.ZERO})
		BreakableMaterials.Type.FENCE:
			if size.y > 2.0: # 高的「木栅栏」就是树，见 Breakable.setup_as_tree
				if NatureSkin.active():
					NatureSkin.build_tree(root, size, result)
				else:
					_build_tree(root, size, result, color_override)
			elif StreetSkin.active():
				StreetSkin.build("fence", root, size, result)
			else:
				_build_wood_fence(root, size, result)
		BreakableMaterials.Type.STREET_LAMP:
			if StreetSkin.active():
				StreetSkin.build("lamp", root, size, result)
			else:
				_build_street_lamp(root, size, result)
		BreakableMaterials.Type.TRASH_CAN:
			if StreetSkin.boxes():
				StreetSkin.build("trash", root, size, result)
			else:
				_build_trash_can(root, size, result)
		BreakableMaterials.Type.BENCH:
			if StreetSkin.active():
				StreetSkin.build("bench", root, size, result)
			else:
				_build_bench(root, size, result)
		BreakableMaterials.Type.MAILBOX:
			if StreetSkin.boxes():
				StreetSkin.build("mail", root, size, result)
			else:
				_build_mailbox(root, size, result)
		BreakableMaterials.Type.VENDING_MACHINE:
			if StreetSkin.boxes():
				StreetSkin.build("vend", root, size, result)
			else:
				_build_vending_machine(root, size, result)
		BreakableMaterials.Type.BLUEPRINT_TABLE:
			_build_blueprint_table(root, size, result)
		BreakableMaterials.Type.BUCKET:
			_build_bucket_cluster(root, size, result)
		BreakableMaterials.Type.GAS_CANISTER:
			_build_gas_canister(root, size, result)
		BreakableMaterials.Type.DYNAMITE_CRATE:
			_build_dynamite_crate(root, size, result)
		BreakableMaterials.Type.FUEL_PUMP:
			_build_fuel_pump(root, size, result)
		BreakableMaterials.Type.WOOD_CRATE:
			_build_wood_crate(root, size, result)

	return result


static func _build_glass_cabinet(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	# 木质/深色框架材质（带反向外壳描边）
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = _PAL.WOOD_DARK
	frame_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	frame_mat.roughness = 0.65
	ProcTextures.apply_outline(frame_mat)
	flash_mats.append(frame_mat)

	# 顶板、底板与 4 根角柱
	var cap_h: float = 0.06
	var post_t: float = 0.055
	_add_box(root, Vector3(w, cap_h, d), Vector3(0.0, h * 0.5 - cap_h * 0.5, 0.0), frame_mat)
	_add_box(root, Vector3(w, cap_h, d), Vector3(0.0, -h * 0.5 + cap_h * 0.5, 0.0), frame_mat)
	var px: float = w * 0.5 - post_t * 0.5
	var pz: float = d * 0.5 - post_t * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(post_t, h - cap_h * 2.0, post_t), Vector3(sx * px, 0.0, sz * pz), frame_mat)

	# 柜内装饰摆件（透过半透明玻璃可见）
	var deco_mat_a := StandardMaterial3D.new()
	deco_mat_a.albedo_color = _PAL.COIN
	deco_mat_a.metallic = 0.65
	deco_mat_a.roughness = 0.25
	flash_mats.append(deco_mat_a)

	var deco_mat_b := StandardMaterial3D.new()
	deco_mat_b.albedo_color = _PAL.PAINTING_A
	deco_mat_b.roughness = 0.35
	flash_mats.append(deco_mat_b)

	var vase := MeshInstance3D.new()
	var vase_cyl := CylinderMesh.new()
	vase_cyl.top_radius = 0.07
	vase_cyl.bottom_radius = 0.10
	vase_cyl.height = 0.28
	vase_cyl.radial_segments = 12
	vase.mesh = vase_cyl
	vase.position = Vector3(-w * 0.20, h * 0.12, 0.0)
	vase.material_override = deco_mat_a
	root.add_child(vase)

	var orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.11
	orb_mesh.height = 0.22
	orb_mesh.radial_segments = 12
	orb_mesh.rings = 8
	orb.mesh = orb_mesh
	orb.position = Vector3(w * 0.20, -h * 0.22, 0.0)
	orb.material_override = deco_mat_b
	root.add_child(orb)

	# 动态可画裂纹的半透明玻璃材质（低粗糙度、有高光）
	var glass_img: Image = ProcTextures.create_glass_image()
	var glass_tex: ImageTexture = ImageTexture.create_from_image(glass_img)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_texture = glass_tex
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.07
	glass_mat.metallic = 0.12
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var crack_mat: ShaderMaterial = _create_crack_material(1, _PAL.GLASS_HI, _PAL.UI_TEXT, true)
	_attach_crack_pass(glass_mat, crack_mat)
	flash_mats.append(glass_mat)

	var pane_t: float = 0.02
	var inner_h: float = h - cap_h * 2.0
	var inner_w: float = w - post_t * 2.0
	var inner_d: float = d - post_t * 2.0
	# 前后左右四面玻璃板 + 中间两层玻璃隔板
	_add_box(root, Vector3(inner_w, inner_h, pane_t), Vector3(0.0, 0.0, d * 0.5 - pane_t), glass_mat)
	_add_box(root, Vector3(inner_w, inner_h, pane_t), Vector3(0.0, 0.0, -d * 0.5 + pane_t), glass_mat)
	_add_box(root, Vector3(pane_t, inner_h, inner_d), Vector3(-w * 0.5 + pane_t, 0.0, 0.0), glass_mat)
	_add_box(root, Vector3(pane_t, inner_h, inner_d), Vector3(w * 0.5 - pane_t, 0.0, 0.0), glass_mat)
	_add_box(root, Vector3(inner_w, 0.025, inner_d), Vector3(0.0, -0.02, 0.0), glass_mat)
	_add_box(root, Vector3(inner_w, 0.025, inner_d), Vector3(0.0, -h * 0.32, 0.0), glass_mat)

	result["glass_image"] = glass_img
	result["glass_texture"] = glass_tex
	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_bookshelf(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = _PAL.WOOD
	wood_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	wood_mat.roughness = 0.74
	ProcTextures.apply_outline(wood_mat)
	_attach_crack_pass(wood_mat, crack_mat)
	flash_mats.append(wood_mat)

	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = _PAL.WOOD_DARK
	back_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD_DARK, _PAL.OUTLINE)
	back_mat.roughness = 0.82
	ProcTextures.apply_outline(back_mat)
	_attach_crack_pass(back_mat, crack_mat)
	flash_mats.append(back_mat)

	var board_t: float = 0.06
	# 左右侧板、顶底板、背板
	_add_box(root, Vector3(board_t, h, d), Vector3(-w * 0.5 + board_t * 0.5, 0.0, 0.0), wood_mat)
	_add_box(root, Vector3(board_t, h, d), Vector3(w * 0.5 - board_t * 0.5, 0.0, 0.0), wood_mat)
	_add_box(root, Vector3(w, board_t, d), Vector3(0.0, h * 0.5 - board_t * 0.5, 0.0), wood_mat)
	_add_box(root, Vector3(w, board_t, d), Vector3(0.0, -h * 0.5 + board_t * 0.5, 0.0), wood_mat)
	_add_box(root, Vector3(w - board_t * 1.5, h - board_t * 1.5, 0.04), Vector3(0.0, 0.0, -d * 0.5 + 0.025), back_mat)

	# 3 块横隔板，形成 4 层放书空间
	var shelf_levels: int = 4
	var usable_h: float = h - board_t * 2.0
	var level_h: float = usable_h / float(shelf_levels)
	for lvl: int in range(1, shelf_levels):
		var sy: float = -h * 0.5 + board_t + level_h * float(lvl)
		_add_box(root, Vector3(w - board_t * 2.0, 0.045, d - 0.04), Vector3(0.0, sy, 0.01), wood_mat)

	# 为每一层排布一排彩色书本
	var book_colors: Array[Color] = get_book_palette()
	var book_mats: Array[StandardMaterial3D] = []
	for col: Color in book_colors:
		var bm := StandardMaterial3D.new()
		bm.albedo_color = col
		bm.roughness = 0.68
		ProcTextures.apply_outline(bm, true)
		flash_mats.append(bm)
		book_mats.append(bm)

	var books_list: Array[Dictionary] = []
	var inner_left: float = -w * 0.5 + board_t + 0.04
	var inner_right: float = w * 0.5 - board_t - 0.04
	var color_idx: int = 0
	for lvl: int in range(shelf_levels):
		var shelf_top_y: float = -h * 0.5 + board_t + level_h * float(lvl) + (0.022 if lvl > 0 else 0.0)
		var x_cur: float = inner_left
		while x_cur < inner_right - 0.12:
			var bw: float = randf_range(0.075, 0.115)
			if x_cur + bw > inner_right:
				break
			var bh: float = randf_range(level_h * 0.62, level_h * 0.82)
			var bd: float = randf_range(d * 0.58, d * 0.72)
			var b_idx: int = color_idx % book_mats.size()
			var bm: StandardMaterial3D = book_mats[b_idx]
			var b_size := Vector3(bw, bh, bd)
			var b_inst: MeshInstance3D = _add_box(root, b_size, Vector3(x_cur + bw * 0.5, shelf_top_y + bh * 0.5, 0.03), bm)
			books_list.append({
				"node": b_inst,
				"size": b_size,
				"color": book_colors[b_idx],
			})
			x_cur += bw + randf_range(0.015, 0.06)
			color_idx += 1

	result["crack_mat"] = crack_mat
	result["bookshelf_books"] = books_list
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_fridge(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	# 细分 BoxMesh 转成 ArrayMesh，用于 MeshDataTool 真实顶点凹陷
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 6
	box.subdivide_height = 10
	box.subdivide_depth = 6

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = _PAL.METAL
	metal_mat.albedo_texture = ProcTextures.get_metal_texture()
	metal_mat.metallic = 0.35
	metal_mat.roughness = 0.4
	ProcTextures.apply_outline(metal_mat)
	_attach_crack_pass(metal_mat, scratch_mat)
	flash_mats.append(metal_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.name = "FridgeBody"
	body_inst.mesh = arr_mesh
	body_inst.set_surface_override_material(0, metal_mat)
	root.add_child(body_inst)

	# 冷冻/冷藏门缝与金属门把手
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = _PAL.METAL_DARK
	dark_mat.metallic = 0.4
	dark_mat.roughness = 0.22
	ProcTextures.apply_outline(dark_mat, true)
	flash_mats.append(dark_mat)

	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = _PAL.OUTLINE
	seam_mat.roughness = 0.9
	flash_mats.append(seam_mat)

	# 横向门缝（偏上部）
	var seam_inst: MeshInstance3D = _add_box(root, Vector3(w * 0.92, 0.025, 0.02), Vector3(0.0, h * 0.14, d * 0.5 + 0.004), seam_mat)
	# 上下两个竖直门把手
	var upper_handle_size := Vector3(0.04, 0.26, 0.055)
	var lower_handle_size := Vector3(0.04, 0.42, 0.055)
	var upper_handle: MeshInstance3D = _add_box(root, upper_handle_size, Vector3(w * 0.34, h * 0.30, d * 0.5 + 0.025), dark_mat)
	var lower_handle: MeshInstance3D = _add_box(root, lower_handle_size, Vector3(w * 0.34, -h * 0.12, d * 0.5 + 0.025), dark_mat)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = metal_mat
	result["metal_seam_inst"] = seam_inst
	result["metal_handles"] = [
		{"node": upper_handle, "size": upper_handle_size, "mat": dark_mat, "z_pad": 0.025},
		{"node": lower_handle, "size": lower_handle_size, "mat": dark_mat, "z_pad": 0.025},
	]
	result["crack_mat"] = scratch_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_sofa(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	# 动态可画撕口的布料贴图 + 3D 全表面撕裂棉絮叠加层
	var cloth_img: Image = ProcTextures.create_cloth_image(_PAL.CLOTH, _PAL.CLOTH_LIGHT)
	var cloth_tex: ImageTexture = ImageTexture.create_from_image(cloth_img)
	var tear_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.FLUFF, true)

	var main_mat := StandardMaterial3D.new()
	main_mat.albedo_texture = cloth_tex
	main_mat.roughness = 0.92
	ProcTextures.apply_outline(main_mat)
	_attach_crack_pass(main_mat, tear_mat)
	flash_mats.append(main_mat)

	var cushion_mat := StandardMaterial3D.new()
	cushion_mat.albedo_color = _PAL.CLOTH_LIGHT
	cushion_mat.albedo_texture = cloth_tex
	cushion_mat.roughness = 0.90
	ProcTextures.apply_outline(cushion_mat)
	_attach_crack_pass(cushion_mat, tear_mat)
	flash_mats.append(cushion_mat)

	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = _PAL.WOOD_DARK
	leg_mat.roughness = 0.78
	ProcTextures.apply_outline(leg_mat, true)
	flash_mats.append(leg_mat)

	# 4 个矮木脚
	var leg_h: float = 0.10
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.10, leg_h, 0.10), Vector3(sx * (w * 0.5 - 0.12), -h * 0.5 + leg_h * 0.5, sz * (d * 0.5 - 0.12)), leg_mat)

	# 底座
	var base_h: float = 0.24
	_add_box(root, Vector3(w - 0.04, base_h, d - 0.04), Vector3(0.0, -h * 0.5 + leg_h + base_h * 0.5, 0.0), main_mat)
	# 靠背（在 -Z 侧）
	var back_d: float = 0.22
	var back_h: float = h - leg_h
	_add_box(root, Vector3(w, back_h, back_d), Vector3(0.0, -h * 0.5 + leg_h + back_h * 0.5, -d * 0.5 + back_d * 0.5), main_mat)
	# 左右扶手
	var arm_w: float = 0.22
	var arm_h: float = 0.48
	_add_box(root, Vector3(arm_w, arm_h, d), Vector3(-w * 0.5 + arm_w * 0.5, -h * 0.5 + leg_h + arm_h * 0.5, 0.0), main_mat)
	_add_box(root, Vector3(arm_w, arm_h, d), Vector3(w * 0.5 - arm_w * 0.5, -h * 0.5 + leg_h + arm_h * 0.5, 0.0), main_mat)
	# 两块浅色坐垫
	var cush_w: float = (w - arm_w * 2.0 - 0.06) * 0.5
	var cush_h: float = 0.18
	var cush_d: float = d - back_d - 0.04
	var cush_y: float = -h * 0.5 + leg_h + base_h + cush_h * 0.5
	var cush_z: float = back_d * 0.5
	_add_box(root, Vector3(cush_w, cush_h, cush_d), Vector3(-cush_w * 0.5 - 0.015, cush_y, cush_z), cushion_mat)
	_add_box(root, Vector3(cush_w, cush_h, cush_d), Vector3(cush_w * 0.5 + 0.015, cush_y, cush_z), cushion_mat)

	result["cloth_image"] = cloth_img
	result["cloth_texture"] = cloth_tex
	result["crack_mat"] = tear_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_tv_stand(root: Node3D, size: Vector3, result: Dictionary, tv_emission: float) -> void:
	# 整体高度 size.y = 1.1m：下方矮柜 1.2×0.5×0.45 + 上方电视 1.0×0.6×0.12
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var total_h: float = size.y

	var stand_size := Vector3(1.2, 0.5, 0.45)
	var tv_size := Vector3(1.0, 0.6, 0.12)
	var stand_y: float = -total_h * 0.5 + stand_size.y * 0.5
	var tv_y: float = -total_h * 0.5 + stand_size.y + tv_size.y * 0.5

	var body_crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.TV_BODY, false)
	var screen_crack_mat: ShaderMaterial = _create_crack_material(1, _PAL.GLASS_HI, _PAL.UI_TEXT, true)

	# 矮柜
	var stand_mat := StandardMaterial3D.new()
	stand_mat.albedo_color = _PAL.WOOD_DARK
	stand_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD_DARK, _PAL.OUTLINE)
	stand_mat.roughness = 0.72
	ProcTextures.apply_outline(stand_mat)
	_attach_crack_pass(stand_mat, body_crack_mat)
	flash_mats.append(stand_mat)

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = _PAL.FRAME
	handle_mat.metallic = 0.6
	handle_mat.roughness = 0.35
	flash_mats.append(handle_mat)

	_add_box(root, stand_size, Vector3(0.0, stand_y, 0.0), stand_mat)
	# 抽屉把手点缀
	_add_box(root, Vector3(0.18, 0.03, 0.03), Vector3(-0.30, stand_y + 0.06, stand_size.z * 0.5 + 0.01), handle_mat)
	_add_box(root, Vector3(0.18, 0.03, 0.03), Vector3(0.30, stand_y + 0.06, stand_size.z * 0.5 + 0.01), handle_mat)

	# 电视底座立柱 + 电视机身
	var tv_body_mat := StandardMaterial3D.new()
	tv_body_mat.albedo_color = _PAL.TV_BODY
	tv_body_mat.roughness = 0.45
	tv_body_mat.metallic = 0.2
	ProcTextures.apply_outline(tv_body_mat)
	_attach_crack_pass(tv_body_mat, body_crack_mat)
	flash_mats.append(tv_body_mat)

	_add_box(root, Vector3(0.32, 0.06, 0.22), Vector3(0.0, -total_h * 0.5 + stand_size.y + 0.03, 0.0), tv_body_mat)
	_add_box(root, tv_size, Vector3(0.0, tv_y, 0.0), tv_body_mat)

	# 电视自发光屏幕（受击切换雪花屏 shader + 白色蛛网裂纹叠加层）
	if _tv_shader == null:
		_tv_shader = Shader.new()
		_tv_shader.code = _TV_SHADER_CODE

	var screen_mat := ShaderMaterial.new()
	screen_mat.shader = _tv_shader
	screen_mat.set_shader_parameter("screen_color", _PAL.TV_SCREEN)
	screen_mat.set_shader_parameter("hi_color", _PAL.GLASS_HI)
	screen_mat.set_shader_parameter("spark_color", _PAL.SPARK)
	screen_mat.set_shader_parameter("dark_color", _PAL.TV_BODY)
	screen_mat.set_shader_parameter("glitch_amount", 0.0)
	screen_mat.set_shader_parameter("damage", 0.0)
	screen_mat.set_shader_parameter("flash_amount", 0.0)
	screen_mat.set_shader_parameter("emission_strength", tv_emission)
	_attach_crack_pass(screen_mat, screen_crack_mat)

	var screen_inst := MeshInstance3D.new()
	screen_inst.name = "TVScreen"
	var quad := QuadMesh.new()
	var screen_size := Vector2(tv_size.x - 0.10, tv_size.y - 0.10)
	quad.size = screen_size
	screen_inst.mesh = quad
	var screen_pos := Vector3(0.0, tv_y, tv_size.z * 0.5 + 0.008)
	screen_inst.position = screen_pos
	screen_inst.material_override = screen_mat
	screen_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(screen_inst)

	result["tv_screen_mat"] = screen_mat
	result["tv_screen_crack_mat"] = screen_crack_mat
	result["tv_screen_center"] = screen_pos
	result["tv_screen_size"] = screen_size
	result["crack_mat"] = body_crack_mat
	result["collision_shapes"] = [
		{"size": stand_size, "offset": Vector3(0.0, stand_y, 0.0)},
		{"size": tv_size, "offset": Vector3(0.0, tv_y, 0.0)},
	]


static func _build_safe(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	# 细分 BoxMesh 转 ArrayMesh，复用冰箱的真实金属顶点凹陷
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 6
	box.subdivide_height = 8
	box.subdivide_depth = 6

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = _PAL.SAFE_BODY
	body_mat.albedo_texture = ProcTextures.get_metal_texture()
	body_mat.metallic = 0.55
	body_mat.roughness = 0.36
	ProcTextures.apply_outline(body_mat)
	_attach_crack_pass(body_mat, scratch_mat)
	flash_mats.append(body_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.name = "SafeBody"
	body_inst.mesh = arr_mesh
	body_inst.set_surface_override_material(0, body_mat)
	root.add_child(body_inst)

	# 保险柜门板、转盘与把手（位于正面 +Z）
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = _PAL.SAFE_TRIM
	door_mat.metallic = 0.60
	door_mat.roughness = 0.30
	ProcTextures.apply_outline(door_mat, true)
	flash_mats.append(door_mat)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = _PAL.COIN
	gold_mat.metallic = 0.78
	gold_mat.roughness = 0.24
	gold_mat.emission_enabled = true
	gold_mat.emission = _PAL.COIN
	gold_mat.emission_energy_multiplier = 0.22
	ProcTextures.apply_outline(gold_mat, true)
	flash_mats.append(gold_mat)

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = _PAL.OUTLINE
	dark_mat.metallic = 0.4
	dark_mat.roughness = 0.5
	flash_mats.append(dark_mat)

	var door_root := Node3D.new()
	door_root.name = "SafeDoor"
	door_root.position = Vector3(0.0, 0.0, d * 0.5 + 0.02)
	root.add_child(door_root)

	# 门板主体
	_add_box(door_root, Vector3(w * 0.84, h * 0.84, 0.045), Vector3.ZERO, door_mat)
	# 左侧两个金属铰链
	_add_box(door_root, Vector3(0.06, 0.14, 0.06), Vector3(-w * 0.42, h * 0.26, 0.015), dark_mat)
	_add_box(door_root, Vector3(0.06, 0.14, 0.06), Vector3(-w * 0.42, -h * 0.26, 0.015), dark_mat)

	# 正面密码转盘（圆柱朝向 +Z）
	var dial_outer := MeshInstance3D.new()
	var dial_cyl := CylinderMesh.new()
	dial_cyl.top_radius = 0.13
	dial_cyl.bottom_radius = 0.13
	dial_cyl.height = 0.045
	dial_cyl.radial_segments = 16
	dial_outer.mesh = dial_cyl
	dial_outer.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	dial_outer.position = Vector3(-0.04, 0.10, 0.035)
	dial_outer.material_override = gold_mat
	door_root.add_child(dial_outer)

	var dial_center := MeshInstance3D.new()
	var knob_cyl := CylinderMesh.new()
	knob_cyl.top_radius = 0.055
	knob_cyl.bottom_radius = 0.065
	knob_cyl.height = 0.06
	knob_cyl.radial_segments = 12
	dial_center.mesh = knob_cyl
	dial_center.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	dial_center.position = Vector3(-0.04, 0.10, 0.055)
	dial_center.material_override = dark_mat
	door_root.add_child(dial_center)

	# 右侧粗把手（旋转轮辐 + 横杆）
	_add_box(door_root, Vector3(0.055, 0.30, 0.055), Vector3(w * 0.24, -0.02, 0.045), gold_mat)
	_add_box(door_root, Vector3(0.24, 0.05, 0.05), Vector3(w * 0.24, -0.02, 0.055), gold_mat)
	_add_box(door_root, Vector3(0.06, 0.06, 0.05), Vector3(w * 0.24, -0.02, 0.025), dark_mat)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = body_mat
	result["crack_mat"] = scratch_mat
	result["safe_door_root"] = door_root
	result["safe_door_mat"] = door_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_window_pane(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = _PAL.WOOD_DARK
	frame_mat.roughness = 0.72
	ProcTextures.apply_outline(frame_mat, true)
	flash_mats.append(frame_mat)

	var ft: float = 0.07
	var fd: float = maxf(d, 0.14)
	# 外窗框与细十字窗棂
	_add_box(root, Vector3(w, ft, fd), Vector3(0.0, h * 0.5 - ft * 0.5, 0.0), frame_mat)
	_add_box(root, Vector3(w, ft, fd), Vector3(0.0, -h * 0.5 + ft * 0.5, 0.0), frame_mat)
	_add_box(root, Vector3(ft, h, fd), Vector3(-w * 0.5 + ft * 0.5, 0.0, 0.0), frame_mat)
	_add_box(root, Vector3(ft, h, fd), Vector3(w * 0.5 - ft * 0.5, 0.0, 0.0), frame_mat)
	_add_box(root, Vector3(0.045, h - ft * 2.0, 0.06), Vector3(0.0, 0.0, 0.0), frame_mat)
	_add_box(root, Vector3(w - ft * 2.0, 0.045, 0.06), Vector3(0.0, 0.08, 0.0), frame_mat)

	# 动态可画裂纹的玻璃板（复用玻璃柜的裂纹贴图与星形裂纹叠加层）
	var glass_img: Image = ProcTextures.create_glass_image()
	var glass_tex: ImageTexture = ImageTexture.create_from_image(glass_img)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_texture = glass_tex
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.12
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.emission_enabled = true
	glass_mat.emission = _PAL.WINDOW
	glass_mat.emission_energy_multiplier = 0.55
	if HouseSkin.active():
		HouseSkin.apply_window(frame_mat, glass_mat)
	var crack_mat: ShaderMaterial = _create_crack_material(1, _PAL.GLASS_HI, _PAL.UI_TEXT, true)
	_attach_crack_pass(glass_mat, crack_mat)
	flash_mats.append(glass_mat)

	var pane := _add_box(root, Vector3(w - ft * 1.6, h - ft * 1.6, 0.03), Vector3.ZERO, glass_mat)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	result["glass_image"] = glass_img
	result["glass_texture"] = glass_tex
	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": Vector3(w, h, maxf(d, 0.16)), "offset": Vector3.ZERO}]


static func _build_camera(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var bracket_mat := StandardMaterial3D.new()
	bracket_mat.albedo_color = _PAL.TV_BODY
	bracket_mat.metallic = 0.35
	bracket_mat.roughness = 0.5
	ProcTextures.apply_outline(bracket_mat, true)
	flash_mats.append(bracket_mat)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = _PAL.CAMERA_BODY
	body_mat.metallic = 0.2
	body_mat.roughness = 0.38
	ProcTextures.apply_outline(body_mat, true)
	flash_mats.append(body_mat)

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = _PAL.CAMERA_LED
	led_mat.emission_enabled = true
	led_mat.emission = _PAL.CAMERA_LED
	led_mat.emission_energy_multiplier = 2.8
	led_mat.roughness = 0.2
	flash_mats.append(led_mat)

	# 贴墙底座与支架（位于本地 -Z）
	_add_box(root, Vector3(0.14, 0.14, 0.05), Vector3(0.0, 0.04, -size.z * 0.42), bracket_mat)
	_add_box(root, Vector3(0.06, 0.06, 0.16), Vector3(0.0, 0.04, -size.z * 0.24), bracket_mat)

	# 微微向斜下方俯视的摄像头机身
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.0, 0.02)
	head.rotation = Vector3(-0.32, 0.0, 0.0)
	root.add_child(head)

	_add_box(head, Vector3(0.20, 0.15, 0.28), Vector3.ZERO, body_mat)

	var lens := MeshInstance3D.new()
	var lens_cyl := CylinderMesh.new()
	lens_cyl.top_radius = 0.055
	lens_cyl.bottom_radius = 0.062
	lens_cyl.height = 0.09
	lens_cyl.radial_segments = 12
	lens.mesh = lens_cyl
	lens.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	lens.position = Vector3(0.0, -0.01, 0.16)
	lens.material_override = bracket_mat
	head.add_child(lens)

	# 红色工作指示灯
	_add_box(head, Vector3(0.04, 0.04, 0.04), Vector3(0.06, 0.045, 0.14), led_mat)

	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_store_shelf(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.METAL_DARK, false)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = _PAL.CAMERA_BODY
	frame_mat.roughness = 0.55
	ProcTextures.apply_outline(frame_mat)
	_attach_crack_pass(frame_mat, crack_mat)
	flash_mats.append(frame_mat)

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = _PAL.ROOF_STORE
	trim_mat.roughness = 0.45
	flash_mats.append(trim_mat)

	# 金属立柱与中背板
	var post_t: float = 0.055
	_add_box(root, Vector3(w, 0.09, d), Vector3(0.0, -h * 0.5 + 0.045, 0.0), trim_mat)
	_add_box(root, Vector3(post_t, h, d * 0.85), Vector3(-w * 0.5 + post_t * 0.5, 0.0, 0.0), frame_mat)
	_add_box(root, Vector3(post_t, h, d * 0.85), Vector3(w * 0.5 - post_t * 0.5, 0.0, 0.0), frame_mat)
	_add_box(root, Vector3(w - post_t * 2.0, h - 0.12, 0.04), Vector3(0.0, 0.02, 0.0), frame_mat)

	# 3 层双面货架层板 + 琳琅满目的彩色小商品（复用 bookshelf_books 机制，挨打/撞碎满地散落）
	var levels: int = 3
	var usable_h: float = h - 0.16
	var lvl_h: float = usable_h / float(levels)
	var goods_colors: Array[Color] = [
		_PAL.SHIRT, _PAL.COIN, _PAL.ROOF_STORE, _PAL.CLOTH_LIGHT,
		_PAL.FOOD_BREAD, _PAL.VENDING_RED, _PAL.TV_SCREEN, _PAL.UI_TEXT,
	]
	var goods_mats: Array[StandardMaterial3D] = []
	for col: Color in goods_colors:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = col
		gm.roughness = 0.52
		ProcTextures.apply_outline(gm, true)
		flash_mats.append(gm)
		goods_mats.append(gm)

	var goods_list: Array[Dictionary] = []
	var c_idx: int = 0
	for lvl: int in range(levels):
		var board_y: float = -h * 0.5 + 0.10 + lvl_h * float(lvl)
		if lvl > 0:
			_add_box(root, Vector3(w - post_t * 1.5, 0.04, d), Vector3(0.0, board_y, 0.0), frame_mat)
		for side_z: float in [-d * 0.26, d * 0.26]:
			var x_cur: float = -w * 0.5 + 0.12
			while x_cur < w * 0.5 - 0.18:
				var gw: float = randf_range(0.11, 0.17)
				var gh: float = randf_range(lvl_h * 0.42, lvl_h * 0.68)
				var gd: float = randf_range(0.11, 0.17)
				var gi: int = c_idx % goods_mats.size()
				var g_size := Vector3(gw, gh, gd)
				var g_inst: MeshInstance3D = _add_box(
					root,
					g_size,
					Vector3(x_cur + gw * 0.5, board_y + 0.02 + gh * 0.5, side_z),
					goods_mats[gi]
				)
				goods_list.append({
					"node": g_inst,
					"size": g_size,
					"color": goods_colors[gi],
				})
				x_cur += gw + randf_range(0.03, 0.07)
				c_idx += 1

	result["crack_mat"] = crack_mat
	result["bookshelf_books"] = goods_list
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_cash_register(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var counter_mat := StandardMaterial3D.new()
	counter_mat.albedo_color = _PAL.WOOD
	counter_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	counter_mat.roughness = 0.68
	ProcTextures.apply_outline(counter_mat)
	_attach_crack_pass(counter_mat, crack_mat)
	flash_mats.append(counter_mat)

	var top_mat := StandardMaterial3D.new()
	top_mat.albedo_color = _PAL.CAMERA_BODY
	top_mat.roughness = 0.42
	ProcTextures.apply_outline(top_mat, true)
	flash_mats.append(top_mat)

	var reg_mat := StandardMaterial3D.new()
	reg_mat.albedo_color = _PAL.TV_BODY
	reg_mat.metallic = 0.35
	reg_mat.roughness = 0.4
	ProcTextures.apply_outline(reg_mat, true)
	flash_mats.append(reg_mat)

	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = _PAL.EXIT_GLOW
	screen_mat.emission_enabled = true
	screen_mat.emission = _PAL.EXIT_GLOW
	screen_mat.emission_energy_multiplier = 1.8
	flash_mats.append(screen_mat)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = _PAL.COIN
	gold_mat.metallic = 0.7
	gold_mat.roughness = 0.25
	flash_mats.append(gold_mat)

	# 柜台主体与台面
	var counter_h: float = h * 0.72
	_add_box(root, Vector3(w, counter_h, d), Vector3(0.0, -h * 0.5 + counter_h * 0.5, 0.0), counter_mat)
	_add_box(root, Vector3(w + 0.06, 0.07, d + 0.06), Vector3(0.0, -h * 0.5 + counter_h + 0.035, 0.0), top_mat)
	# 收银机主机、钱箱与绿光价格屏
	var reg_y: float = -h * 0.5 + counter_h + 0.07
	_add_box(root, Vector3(0.52, 0.14, 0.44), Vector3(0.18, reg_y + 0.07, 0.0), reg_mat)
	_add_box(root, Vector3(0.46, 0.04, 0.05), Vector3(0.18, reg_y + 0.06, 0.22), gold_mat)
	_add_box(root, Vector3(0.36, 0.22, 0.26), Vector3(0.18, reg_y + 0.23, -0.06), reg_mat)
	_add_box(root, Vector3(0.26, 0.11, 0.03), Vector3(0.18, reg_y + 0.25, 0.08), screen_mat)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_car(
	root: Node3D,
	size: Vector3,
	result: Dictionary,
	body_color: Color,
	is_police: bool
) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var main_col: Color = _PAL.CAR_RED if body_color.a <= 0.0 else body_color
	var body_h: float = h * 0.50
	var wheel_r: float = 0.34
	var body_y: float = -h * 0.5 + wheel_r * 0.72 + body_h * 0.5

	# 细分车身 ArrayMesh（支持真实金属顶点凹陷 + 金属划痕）
	var body_box := BoxMesh.new()
	body_box.size = Vector3(w, body_h, d)
	body_box.subdivide_width = 6
	body_box.subdivide_height = 4
	body_box.subdivide_depth = 10

	var arr_mesh: ArrayMesh = _shape_car_body(body_box, body_box.size)

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = _PAL.POLICE_CAR_DARK if is_police else main_col
	body_mat.albedo_texture = ProcTextures.get_metal_texture()
	body_mat.metallic = 0.42
	body_mat.roughness = 0.34
	ProcTextures.apply_outline(body_mat)
	_attach_crack_pass(body_mat, scratch_mat)
	flash_mats.append(body_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.name = "CarBody"
	body_inst.mesh = arr_mesh
	body_inst.position = Vector3(0.0, body_y, 0.0)
	body_inst.set_surface_override_material(0, body_mat)
	root.add_child(body_inst)

	# 警车中间白色车门与车顶装饰
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = _PAL.POLICE_CAR_WHITE if is_police else main_col.lightened(0.08)
	cabin_mat.metallic = 0.35
	cabin_mat.roughness = 0.36
	ProcTextures.apply_outline(cabin_mat, true)
	flash_mats.append(cabin_mat)

	if is_police:
		_add_box(root, Vector3(w + 0.02, body_h * 0.74, d * 0.40), Vector3(0.0, body_y - 0.04, -0.05), cabin_mat)

	# 车厢上半部（略短略窄）与深色玻璃窗带
	var cabin_h: float = h * 0.36
	var cabin_y: float = body_y + body_h * 0.5 + cabin_h * 0.5 - 0.02
	var cabin_w: float = w * 0.84
	var cabin_d: float = d * 0.50

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = _PAL.CAR_GLASS
	win_mat.metallic = 0.4
	win_mat.roughness = 0.14
	flash_mats.append(win_mat)
	win_mat.albedo_color = Color("#6f9db4") # 天光反在玻璃上的灰蓝，俯视也看得出风挡
	var glass := MeshInstance3D.new()
	glass.mesh = _frustum(Vector2(cabin_w, cabin_d * 1.12), Vector2(cabin_w * 0.84, cabin_d * 0.70), cabin_h, -0.06)
	glass.position = Vector3(0.0, cabin_y, -d * 0.05)
	glass.material_override = win_mat
	root.add_child(glass)
	# 车顶板 + 前后左右立柱
	var roof_y: float = cabin_y + cabin_h * 0.5
	_add_box(root, Vector3(cabin_w * 0.86, 0.07, cabin_d * 0.74), Vector3(0.0, roof_y, -d * 0.05 - 0.06), cabin_mat)
	for sx: float in [-1.0, 1.0]:
		var pillar: MeshInstance3D = _add_box(root, Vector3(0.05, cabin_h * 1.05, 0.13), Vector3(sx * cabin_w * 0.465, cabin_y, -d * 0.05 - 0.05), cabin_mat)
		pillar.rotation.z = sx * 0.13
		for sz: float in [-1.0, 1.0]:
			var post: MeshInstance3D = _add_box(root, Vector3(0.07, cabin_h * 1.16, 0.07), Vector3(sx * cabin_w * 0.455, cabin_y, -d * 0.05 - 0.03 + sz * cabin_d * 0.455), cabin_mat)
			post.rotation = Vector3(-sz * 0.70, 0.0, sx * 0.13)

	# 前后保险杠、进气格栅、车牌、后视镜、门缝、引擎盖中线
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("#26262b")
	trim.roughness = 0.6
	flash_mats.append(trim)
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#c9ccd1")
	chrome.metallic = 0.5
	chrome.roughness = 0.3
	flash_mats.append(chrome)
	for sz: float in [-1.0, 1.0]:
		_add_box(root, Vector3(w * 0.90, 0.16, 0.16), Vector3(0.0, body_y - body_h * 0.28, sz * (d * 0.5 + 0.02)), trim)
		_add_box(root, Vector3(0.44, 0.13, 0.04), Vector3(0.0, body_y - body_h * 0.10, sz * (d * 0.5 + 0.03)), chrome)
	_add_box(root, Vector3(w * 0.40, 0.13, 0.05), Vector3(0.0, body_y + 0.10, d * 0.5 - 0.02), trim)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.20, 0.12, 0.10), Vector3(sx * (w * 0.5 + 0.05), body_y + body_h * 0.5 + 0.05, d * 0.17), cabin_mat)
		_add_box(root, Vector3(0.03, body_h * 0.72, 0.03), Vector3(sx * w * 0.495, body_y + 0.02, -d * 0.03), trim)
		_add_box(root, Vector3(0.05, 0.05, 0.18), Vector3(sx * w * 0.495, body_y + body_h * 0.22, -d * 0.10), chrome)
	if not is_police:
		if main_col.is_equal_approx(_PAL.CAR_YELLOW):
			# 黄车就是出租车：顶灯 + 车身黑白格
			_add_box(root, Vector3(0.72, 0.20, 0.26), Vector3(0.0, roof_y + 0.13, -d * 0.06), chrome)
			_add_box(root, Vector3(0.50, 0.10, 0.28), Vector3(0.0, roof_y + 0.13, -d * 0.06), trim)
			for sx: float in [-1.0, 1.0]:
				for k: int in range(8):
					_add_box(root, Vector3(0.03, 0.11, 0.14), Vector3(sx * w * 0.492, body_y + (0.055 if k % 2 == 0 else -0.055), -d * 0.27 + 0.29 * float(k)), trim)
		elif main_col.is_equal_approx(_PAL.CAR_GREEN):
			# 绿车带行李架和箱子
			for sx: float in [-1.0, 1.0]:
				_add_box(root, Vector3(0.05, 0.10, cabin_d * 0.66), Vector3(sx * cabin_w * 0.36, roof_y + 0.08, -d * 0.06), trim)
			_add_box(root, Vector3(0.74, 0.24, 0.62), Vector3(-0.1, roof_y + 0.20, -d * 0.10), trim)
		else:
			# 双条赛车纹
			for sx: float in [-1.0, 1.0]:
				_add_box(root, Vector3(0.14, 0.012, cabin_d * 0.74), Vector3(sx * 0.15, roof_y + 0.04, -d * 0.05 - 0.06), chrome)

	# 4 个深黑轮胎
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = _PAL.CAR_TIRE
	tire_mat.roughness = 0.88
	flash_mats.append(tire_mat)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var w_cyl := CylinderMesh.new()
			w_cyl.top_radius = wheel_r
			w_cyl.bottom_radius = wheel_r
			w_cyl.height = 0.26
			w_cyl.radial_segments = 12
			wheel.mesh = w_cyl
			wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
			wheel.position = Vector3(sx * (w * 0.5 - 0.05), -h * 0.5 + wheel_r, sz * (d * 0.31))
			wheel.material_override = tire_mat
			root.add_child(wheel)
			var hub := MeshInstance3D.new()
			var h_cyl := CylinderMesh.new()
			h_cyl.top_radius = wheel_r * 0.52
			h_cyl.bottom_radius = wheel_r * 0.52
			h_cyl.height = 0.29
			h_cyl.radial_segments = 8
			hub.mesh = h_cyl
			hub.rotation = wheel.rotation
			hub.position = wheel.position
			hub.material_override = chrome
			root.add_child(hub)

	# 前大灯（+Z）与后尾灯（-Z）：供车辆警报交替闪烁
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = _PAL.CAR_HEADLIGHT
	head_mat.emission_enabled = true
	head_mat.emission = _PAL.CAR_HEADLIGHT
	head_mat.emission_energy_multiplier = 0.35 if is_police else 0.12
	head_mat.roughness = 0.2
	flash_mats.append(head_mat)

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = _PAL.CAR_TAILLIGHT
	tail_mat.emission_enabled = true
	tail_mat.emission = _PAL.CAR_TAILLIGHT
	tail_mat.emission_energy_multiplier = 0.35 if is_police else 0.15
	tail_mat.roughness = 0.2
	flash_mats.append(tail_mat)

	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.36, 0.17, 0.16), Vector3(sx * (w * 0.31), body_y + 0.06, d * 0.5 - 0.05), head_mat)
		_add_box(root, Vector3(0.36, 0.15, 0.14), Vector3(sx * (w * 0.31), body_y + 0.10, -d * 0.5 + 0.03), tail_mat)

	# 警车车顶红蓝交替闪警灯
	if is_police:
		var bar_base_mat := StandardMaterial3D.new()
		bar_base_mat.albedo_color = _PAL.TV_BODY
		bar_base_mat.roughness = 0.45
		flash_mats.append(bar_base_mat)

		var red_mat := StandardMaterial3D.new()
		red_mat.albedo_color = _PAL.SIREN_RED
		red_mat.emission_enabled = true
		red_mat.emission = _PAL.SIREN_RED
		red_mat.emission_energy_multiplier = 3.2
		red_mat.roughness = 0.18
		flash_mats.append(red_mat)

		var blue_mat := StandardMaterial3D.new()
		blue_mat.albedo_color = _PAL.SIREN_BLUE
		blue_mat.emission_enabled = true
		blue_mat.emission = _PAL.SIREN_BLUE
		blue_mat.emission_energy_multiplier = 0.25
		blue_mat.roughness = 0.18
		flash_mats.append(blue_mat)

		var roof_top_y: float = cabin_y + cabin_h * 0.5
		_add_box(root, Vector3(1.12, 0.08, 0.28), Vector3(0.0, roof_top_y + 0.04, -d * 0.04), bar_base_mat)
		_add_box(root, Vector3(0.46, 0.16, 0.24), Vector3(-0.30, roof_top_y + 0.14, -d * 0.04), red_mat)
		_add_box(root, Vector3(0.46, 0.16, 0.24), Vector3(0.30, roof_top_y + 0.14, -d * 0.04), blue_mat)

		result["siren_red_mat"] = red_mat
		result["siren_blue_mat"] = blue_mat

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = body_mat
	result["crack_mat"] = scratch_mat
	result["car_headlight_mat"] = head_mat
	result["car_taillight_mat"] = tail_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_news_van(root: Node3D, size: Vector3, result: Dictionary) -> void:
	# 方块风格白色新闻直播采访车 + 红蓝媒体条纹 + 车顶旋转卫星锅 + LIVE 红灯
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var wheel_r: float = 0.36
	var van_h: float = h * 0.72
	var van_y: float = -h * 0.5 + wheel_r * 0.72 + van_h * 0.5

	var body_box := BoxMesh.new()
	body_box.size = Vector3(w, van_h, d)
	body_box.subdivide_width = 6
	body_box.subdivide_height = 5
	body_box.subdivide_depth = 10
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = _PAL.NEWS_VAN_BODY
	body_mat.albedo_texture = ProcTextures.get_metal_texture()
	body_mat.metallic = 0.25
	body_mat.roughness = 0.36
	ProcTextures.apply_outline(body_mat)
	_attach_crack_pass(body_mat, scratch_mat)
	flash_mats.append(body_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.name = "NewsVanBody"
	body_inst.mesh = arr_mesh
	body_inst.position = Vector3(0.0, van_y, 0.0)
	body_inst.set_surface_override_material(0, body_mat)
	root.add_child(body_inst)

	# 车身两侧醒目红蓝新闻涂装条纹
	var red_stripe := StandardMaterial3D.new()
	red_stripe.albedo_color = _PAL.NEWS_VAN_STRIPE
	red_stripe.roughness = 0.35
	flash_mats.append(red_stripe)
	var blue_stripe := StandardMaterial3D.new()
	blue_stripe.albedo_color = _PAL.NEWS_VAN_ACCENT
	blue_stripe.roughness = 0.35
	flash_mats.append(blue_stripe)

	_add_box(root, Vector3(w + 0.04, 0.24, d * 0.88), Vector3(0.0, van_y - 0.14, 0.0), red_stripe)
	_add_box(root, Vector3(w + 0.035, 0.14, d * 0.88), Vector3(0.0, van_y - 0.35, 0.0), blue_stripe)

	# 前挡风玻璃 + 侧窗
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = _PAL.CAR_GLASS
	win_mat.metallic = 0.42
	win_mat.roughness = 0.14
	flash_mats.append(win_mat)
	_add_box(root, Vector3(w * 0.86, van_h * 0.42, 0.08), Vector3(0.0, van_y + 0.22, d * 0.5 + 0.01), win_mat)
	_add_box(root, Vector3(w + 0.03, van_h * 0.36, d * 0.26), Vector3(0.0, van_y + 0.22, d * 0.28), win_mat)

	# 4 个轮胎
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = _PAL.CAR_TIRE
	tire_mat.roughness = 0.88
	flash_mats.append(tire_mat)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var w_cyl := CylinderMesh.new()
			w_cyl.top_radius = wheel_r
			w_cyl.bottom_radius = wheel_r
			w_cyl.height = 0.28
			w_cyl.radial_segments = 12
			wheel.mesh = w_cyl
			wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
			wheel.position = Vector3(sx * (w * 0.5 - 0.05), -h * 0.5 + wheel_r, sz * (d * 0.33))
			wheel.material_override = tire_mat
			root.add_child(wheel)

	# 车灯
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = _PAL.CAR_HEADLIGHT
	head_mat.emission_enabled = true
	head_mat.emission = _PAL.CAR_HEADLIGHT
	head_mat.emission_energy_multiplier = 0.45
	flash_mats.append(head_mat)
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = _PAL.CAR_TAILLIGHT
	tail_mat.emission_enabled = true
	tail_mat.emission = _PAL.CAR_TAILLIGHT
	tail_mat.emission_energy_multiplier = 0.45
	flash_mats.append(tail_mat)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.38, 0.18, 0.08), Vector3(sx * (w * 0.32), van_y - 0.34, d * 0.5 + 0.02), head_mat)
		_add_box(root, Vector3(0.38, 0.18, 0.08), Vector3(sx * (w * 0.32), van_y - 0.34, -d * 0.5 - 0.02), tail_mat)

	# 车顶卫星天线底座 + 旋转卫星锅 + 红色直播信号灯
	var roof_y: float = van_y + van_h * 0.5
	var dish_mat := StandardMaterial3D.new()
	dish_mat.albedo_color = _PAL.NEWS_VAN_DISH
	dish_mat.metallic = 0.55
	dish_mat.roughness = 0.28
	ProcTextures.apply_outline(dish_mat, true)
	flash_mats.append(dish_mat)

	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = _PAL.TV_BODY
	mast_mat.metallic = 0.45
	mast_mat.roughness = 0.40
	flash_mats.append(mast_mat)

	_add_box(root, Vector3(0.85, 0.12, 0.95), Vector3(0.0, roof_y + 0.06, -0.45), mast_mat)
	_add_box(root, Vector3(0.16, 0.58, 0.16), Vector3(0.0, roof_y + 0.38, -0.45), mast_mat)

	var dish_pivot := Node3D.new()
	dish_pivot.name = "NewsSatelliteDish"
	dish_pivot.position = Vector3(0.0, roof_y + 0.68, -0.45)
	root.add_child(dish_pivot)

	var dish_cyl := CylinderMesh.new()
	dish_cyl.top_radius = 0.68
	dish_cyl.bottom_radius = 0.24
	dish_cyl.height = 0.22
	dish_cyl.radial_segments = 14
	var dish_inst := MeshInstance3D.new()
	dish_inst.mesh = dish_cyl
	dish_inst.rotation = Vector3(deg_to_rad(52.0), 0.0, 0.0)
	dish_inst.position = Vector3(0.0, 0.16, 0.12)
	dish_inst.material_override = dish_mat
	dish_pivot.add_child(dish_inst)

	# 锅中心发射器与闪烁红灯
	var feed_horn := MeshInstance3D.new()
	var fh_box := BoxMesh.new()
	fh_box.size = Vector3(0.10, 0.10, 0.44)
	feed_horn.mesh = fh_box
	feed_horn.rotation = Vector3(deg_to_rad(-38.0), 0.0, 0.0)
	feed_horn.position = Vector3(0.0, 0.30, 0.28)
	feed_horn.material_override = mast_mat
	dish_pivot.add_child(feed_horn)

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = _PAL.REPORTER_REC_RED
	beacon_mat.emission_enabled = true
	beacon_mat.emission = _PAL.REPORTER_REC_RED
	beacon_mat.emission_energy_multiplier = 4.2
	beacon_mat.roughness = 0.16
	flash_mats.append(beacon_mat)

	var beacon := MeshInstance3D.new()
	var b_sph := SphereMesh.new()
	b_sph.radius = 0.13
	b_sph.height = 0.26
	b_sph.radial_segments = 10
	b_sph.rings = 5
	beacon.mesh = b_sph
	beacon.position = Vector3(0.0, 0.44, 0.42)
	beacon.material_override = beacon_mat
	dish_pivot.add_child(beacon)

	# 车顶醒目世界空间标识（字体在 Breakable 实例中绑定，不在 static func 访问 Autoload FX）
	var live_lbl := Label3D.new()
	live_lbl.text = "● LIVE 采访车 ×2"
	live_lbl.font_size = 44
	live_lbl.pixel_size = 0.0095
	live_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	live_lbl.no_depth_test = true
	live_lbl.shaded = false
	live_lbl.modulate = _PAL.REPORTER_REC_RED
	live_lbl.outline_modulate = _PAL.OUTLINE
	live_lbl.outline_size = 10
	live_lbl.position = Vector3(0.0, roof_y + 1.48, 0.0)
	root.add_child(live_lbl)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = body_mat
	result["crack_mat"] = scratch_mat
	result["car_headlight_mat"] = head_mat
	result["car_taillight_mat"] = tail_mat
	result["siren_red_mat"] = beacon_mat
	result["news_dish_pivot"] = dish_pivot
	result["news_live_label"] = live_lbl
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_tree(root: Node3D, size: Vector3, result: Dictionary, leaf_color: Color) -> void:
	var h: float = size.y
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color("#6b4a33")
	trunk_mat.roughness = 0.92
	ProcTextures.apply_outline(trunk_mat, true)
	flash_mats.append(trunk_mat)
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.10
	cyl.bottom_radius = 0.19
	cyl.height = h * 0.62
	cyl.radial_segments = 8
	trunk.mesh = cyl
	trunk.position.y = -h * 0.5 + h * 0.31
	trunk.material_override = trunk_mat
	root.add_child(trunk)
	# 树冠：三层团块，越高越亮，像剪影画
	var leaf: Color = leaf_color if leaf_color.a > 0.0 else Color("#4f8a45")
	var layers: Array = [[Vector3(0.0, 0.22, 0.0), 0.92, -0.10], [Vector3(0.38, 0.34, 0.20), 0.60, 0.0], [Vector3(-0.36, 0.36, -0.12), 0.62, 0.02], [Vector3(0.02, 0.47, -0.02), 0.56, 0.12]]
	for l: Array in layers:
		var m := StandardMaterial3D.new()
		m.albedo_color = leaf.lightened(float(l[2])) if float(l[2]) >= 0.0 else leaf.darkened(-float(l[2]))
		m.roughness = 0.95
		ProcTextures.apply_outline(m, true)
		flash_mats.append(m)
		var blob := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = float(l[1])
		sph.height = float(l[1]) * 1.62
		sph.radial_segments = 11
		sph.rings = 6
		blob.mesh = sph
		blob.material_override = m
		blob.position = Vector3((l[0] as Vector3).x, h * (l[0] as Vector3).y, (l[0] as Vector3).z)
		root.add_child(blob)
	result["collision_shapes"] = [{"size": Vector3(size.x, h, size.z), "offset": Vector3.ZERO}]


static func _shape_car_body(mesh: BoxMesh, sz: Vector3) -> ArrayMesh:
	# 把方盒子捏成车身：车头车尾收窄、引擎盖往前压低、腰线内收
	var arrays: Array = mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var half: Vector3 = sz * 0.5
	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var tz: float = v.z / half.z # +1 车头
		var ty: float = v.y / half.y
		var end: float = clampf((absf(tz) - 0.62) / 0.38, 0.0, 1.0)
		v.x *= 1.0 - 0.13 * end * end
		if ty > 0.0:
			v.x *= 1.0 - 0.07 * ty
			v.y -= half.y * ty * (0.34 if tz > 0.0 else 0.20) * end * end
			v.z *= 1.0 - 0.035 * ty * end
		elif ty < -0.4:
			v.z *= 1.0 - 0.05 * end
		verts[i] = v
	arrays[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	return st.commit()


static func _frustum(bottom: Vector2, top: Vector2, h: float, z_shift: float) -> ArrayMesh:
	# 上窄下宽的车厢（带前后斜风挡）
	var b: Vector2 = bottom * 0.5
	var t: Vector2 = top * 0.5
	var p: Array[Vector3] = [
		Vector3(-b.x, -h * 0.5, b.y), Vector3(b.x, -h * 0.5, b.y), Vector3(b.x, -h * 0.5, -b.y), Vector3(-b.x, -h * 0.5, -b.y),
		Vector3(-t.x, h * 0.5, t.y + z_shift), Vector3(t.x, h * 0.5, t.y + z_shift), Vector3(t.x, h * 0.5, -t.y + z_shift), Vector3(-t.x, h * 0.5, -t.y + z_shift)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for q: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(p[int(q[k])])
	st.generate_normals()
	return st.commit()


static func _build_wood_fence(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = _PAL.WOOD
	wood_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	wood_mat.roughness = 0.80
	ProcTextures.apply_outline(wood_mat, true)
	flash_mats.append(wood_mat)

	# 上下两条横档 + 多块竖向木栅条
	_add_box(root, Vector3(w, 0.09, d * 0.55), Vector3(0.0, h * 0.22, 0.0), wood_mat)
	_add_box(root, Vector3(w, 0.09, d * 0.55), Vector3(0.0, -h * 0.24, 0.0), wood_mat)
	var pickets: int = maxi(4, int(roundf(w / 0.28)))
	var step: float = (w - 0.16) / float(maxi(pickets - 1, 1))
	for i: int in range(pickets):
		var px: float = -w * 0.5 + 0.08 + step * float(i)
		_add_box(root, Vector3(0.13, h, d * 0.45), Vector3(px, 0.0, 0.03), wood_mat)

	result["collision_shapes"] = [{"size": Vector3(w, h, maxf(d, 0.20)), "offset": Vector3.ZERO}]


static func _build_street_lamp(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var h: float = size.y
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = _PAL.POLE_DARK
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.42
	ProcTextures.apply_outline(pole_mat, true)
	flash_mats.append(pole_mat)

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = _PAL.LAMP_GLOW
	bulb_mat.emission_enabled = true
	bulb_mat.emission = _PAL.LAMP_GLOW
	bulb_mat.emission_energy_multiplier = 2.6
	bulb_mat.roughness = 0.15
	flash_mats.append(bulb_mat)

	# 底座 + 细长灯杆 + 伸出灯臂 + 发光灯头
	_add_box(root, Vector3(0.34, 0.28, 0.34), Vector3(0.0, -h * 0.5 + 0.14, 0.0), pole_mat)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.065
	cyl.bottom_radius = 0.095
	cyl.height = h - 0.2
	cyl.radial_segments = 10
	pole.mesh = cyl
	pole.position = Vector3(0.0, 0.08, 0.0)
	pole.material_override = pole_mat
	root.add_child(pole)

	_add_box(root, Vector3(0.10, 0.10, 0.78), Vector3(0.0, h * 0.5 - 0.14, 0.34), pole_mat)
	_add_box(root, Vector3(0.32, 0.12, 0.42), Vector3(0.0, h * 0.5 - 0.18, 0.62), pole_mat)
	_add_box(root, Vector3(0.24, 0.08, 0.34), Vector3(0.0, h * 0.5 - 0.24, 0.62), bulb_mat)

	result["collision_shapes"] = [{"size": Vector3(0.36, h, 0.36), "offset": Vector3.ZERO}]


static func _build_trash_can(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var box := BoxMesh.new()
	box.size = Vector3(w, h * 0.88, d)
	box.subdivide_width = 4
	box.subdivide_height = 5
	box.subdivide_depth = 4
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)
	var bin_mat := StandardMaterial3D.new()
	bin_mat.albedo_color = _PAL.TRASH_GREEN
	bin_mat.albedo_texture = ProcTextures.get_metal_texture()
	bin_mat.metallic = 0.32
	bin_mat.roughness = 0.46
	ProcTextures.apply_outline(bin_mat)
	_attach_crack_pass(bin_mat, scratch_mat)
	flash_mats.append(bin_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.mesh = arr_mesh
	body_inst.position = Vector3(0.0, -h * 0.06, 0.0)
	body_inst.set_surface_override_material(0, bin_mat)
	root.add_child(body_inst)

	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = _PAL.METAL_DARK
	lid_mat.metallic = 0.45
	lid_mat.roughness = 0.35
	ProcTextures.apply_outline(lid_mat, true)
	flash_mats.append(lid_mat)
	_add_box(root, Vector3(w + 0.06, h * 0.12, d + 0.06), Vector3(0.0, h * 0.44, 0.0), lid_mat)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = bin_mat
	result["crack_mat"] = scratch_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_bench(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = _PAL.WOOD
	wood_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	wood_mat.roughness = 0.76
	ProcTextures.apply_outline(wood_mat)
	_attach_crack_pass(wood_mat, crack_mat)
	flash_mats.append(wood_mat)

	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = _PAL.POLE_DARK
	leg_mat.metallic = 0.5
	leg_mat.roughness = 0.45
	ProcTextures.apply_outline(leg_mat, true)
	flash_mats.append(leg_mat)

	var seat_y: float = -h * 0.5 + 0.42
	_add_box(root, Vector3(w, 0.08, d * 0.65), Vector3(0.0, seat_y, 0.08), wood_mat)
	_add_box(root, Vector3(w, 0.28, 0.07), Vector3(0.0, seat_y + 0.28, -d * 0.34), wood_mat)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.09, 0.44, d * 0.72), Vector3(sx * (w * 0.42), -h * 0.5 + 0.22, 0.02), leg_mat)
		_add_box(root, Vector3(0.08, 0.42, 0.08), Vector3(sx * (w * 0.42), seat_y + 0.20, -d * 0.34), leg_mat)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_mailbox(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var box := BoxMesh.new()
	box.size = Vector3(w, h * 0.76, d)
	box.subdivide_width = 4
	box.subdivide_height = 6
	box.subdivide_depth = 4
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)
	var mail_mat := StandardMaterial3D.new()
	mail_mat.albedo_color = _PAL.MAILBOX_BLUE
	mail_mat.albedo_texture = ProcTextures.get_metal_texture()
	mail_mat.metallic = 0.40
	mail_mat.roughness = 0.36
	ProcTextures.apply_outline(mail_mat)
	_attach_crack_pass(mail_mat, scratch_mat)
	flash_mats.append(mail_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.mesh = arr_mesh
	body_inst.position = Vector3(0.0, h * 0.08, 0.0)
	body_inst.set_surface_override_material(0, mail_mat)
	root.add_child(body_inst)

	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = _PAL.POLE_DARK
	leg_mat.roughness = 0.5
	flash_mats.append(leg_mat)
	_add_box(root, Vector3(w * 0.78, h * 0.24, d * 0.78), Vector3(0.0, -h * 0.38, 0.0), leg_mat)
	_add_box(root, Vector3(w * 0.72, 0.07, 0.05), Vector3(0.0, h * 0.24, d * 0.5 + 0.015), leg_mat)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = mail_mat
	result["crack_mat"] = scratch_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_vending_machine(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 6
	box.subdivide_height = 8
	box.subdivide_depth = 6
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())

	var scratch_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)
	var vend_mat := StandardMaterial3D.new()
	vend_mat.albedo_color = _PAL.VENDING_RED
	vend_mat.albedo_texture = ProcTextures.get_metal_texture()
	vend_mat.metallic = 0.38
	vend_mat.roughness = 0.34
	ProcTextures.apply_outline(vend_mat)
	_attach_crack_pass(vend_mat, scratch_mat)
	flash_mats.append(vend_mat)

	var body_inst := MeshInstance3D.new()
	body_inst.mesh = arr_mesh
	body_inst.set_surface_override_material(0, vend_mat)
	root.add_child(body_inst)

	# 发光饮料展示窗 + 取货口
	var disp_mat := StandardMaterial3D.new()
	disp_mat.albedo_color = _PAL.GLASS_HI
	disp_mat.emission_enabled = true
	disp_mat.emission = _PAL.WINDOW
	disp_mat.emission_energy_multiplier = 1.45
	disp_mat.roughness = 0.14
	flash_mats.append(disp_mat)

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = _PAL.TV_BODY
	dark_mat.roughness = 0.55
	flash_mats.append(dark_mat)

	_add_box(root, Vector3(w * 0.66, h * 0.50, 0.04), Vector3(-w * 0.08, h * 0.14, d * 0.5 + 0.01), disp_mat)
	_add_box(root, Vector3(w * 0.16, h * 0.34, 0.05), Vector3(w * 0.34, h * 0.08, d * 0.5 + 0.015), dark_mat)
	_add_box(root, Vector3(w * 0.72, h * 0.18, 0.06), Vector3(0.0, -h * 0.30, d * 0.5 + 0.01), dark_mat)

	result["metal_mesh_inst"] = body_inst
	result["metal_mesh"] = arr_mesh
	result["metal_material"] = vend_mat
	result["crack_mat"] = scratch_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_blueprint_table(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = _PAL.WOOD
	wood_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD, _PAL.WOOD_DARK)
	wood_mat.roughness = 0.76
	ProcTextures.apply_outline(wood_mat)
	_attach_crack_pass(wood_mat, crack_mat)
	flash_mats.append(wood_mat)

	var bp_mat := StandardMaterial3D.new()
	bp_mat.albedo_color = _PAL.BLUEPRINT_BLUE
	bp_mat.roughness = 0.65
	flash_mats.append(bp_mat)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = _PAL.UI_TEXT
	white_mat.roughness = 0.75
	flash_mats.append(white_mat)

	# 桌面 + 4 条桌腿 + 铺开的蓝图与图纸卷
	_add_box(root, Vector3(w, 0.08, d), Vector3(0.0, h * 0.5 - 0.04, 0.0), wood_mat)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.09, h - 0.08, 0.09), Vector3(sx * (w * 0.44), -0.04, sz * (d * 0.42)), wood_mat)
	_add_box(root, Vector3(w * 0.62, 0.02, d * 0.68), Vector3(-0.12, h * 0.5 + 0.01, 0.0), bp_mat)
	_add_box(root, Vector3(w * 0.50, 0.025, 0.04), Vector3(-0.12, h * 0.5 + 0.018, 0.10), white_mat)
	_add_box(root, Vector3(0.14, 0.14, d * 0.58), Vector3(w * 0.34, h * 0.5 + 0.07, 0.0), white_mat)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_bucket_cluster(root: Node3D, size: Vector3, result: Dictionary) -> void:
	var h: float = size.y
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var bucket_mat := StandardMaterial3D.new()
	bucket_mat.albedo_color = _PAL.BUCKET_YELLOW
	bucket_mat.roughness = 0.48
	ProcTextures.apply_outline(bucket_mat, true)
	flash_mats.append(bucket_mat)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = _PAL.METAL
	metal_mat.metallic = 0.5
	metal_mat.roughness = 0.32
	ProcTextures.apply_outline(metal_mat, true)
	flash_mats.append(metal_mat)

	var positions: Array[Vector3] = [
		Vector3(-0.14, -h * 0.5 + 0.24, 0.08),
		Vector3(0.16, -h * 0.5 + 0.21, -0.09),
	]
	for i: int in range(positions.size()):
		var b_inst := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.17 if i == 0 else 0.14
		cyl.bottom_radius = 0.13 if i == 0 else 0.11
		cyl.height = 0.46 if i == 0 else 0.40
		cyl.radial_segments = 12
		b_inst.mesh = cyl
		b_inst.position = positions[i]
		b_inst.material_override = bucket_mat if i == 0 else metal_mat
		root.add_child(b_inst)

	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_gas_canister(root: Node3D, size: Vector3, result: Dictionary) -> void:
	# 车库煤气罐架子：深灰金属护架 + 2 个醒目警示红钢瓶 + 黄色危险环 + 顶部铜阀
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]

	var rack_mat := StandardMaterial3D.new()
	rack_mat.albedo_color = _PAL.POLE_DARK
	rack_mat.metallic = 0.55
	rack_mat.roughness = 0.42
	ProcTextures.apply_outline(rack_mat, true)
	flash_mats.append(rack_mat)

	var tank_mat := StandardMaterial3D.new()
	tank_mat.albedo_color = _PAL.GAS_TANK_RED
	tank_mat.metallic = 0.35
	tank_mat.roughness = 0.30
	ProcTextures.apply_outline(tank_mat)
	flash_mats.append(tank_mat)

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = _PAL.GAS_TANK_STRIPE
	stripe_mat.roughness = 0.45
	flash_mats.append(stripe_mat)

	var valve_mat := StandardMaterial3D.new()
	valve_mat.albedo_color = _PAL.COIN
	valve_mat.metallic = 0.72
	valve_mat.roughness = 0.25
	flash_mats.append(valve_mat)

	# 底座与前后护栏
	_add_box(root, Vector3(w, 0.08, d), Vector3(0.0, -h * 0.5 + 0.04, 0.0), rack_mat)
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.06, h * 0.86, 0.06), Vector3(sx * (w * 0.46), -0.04, -d * 0.40), rack_mat)
		_add_box(root, Vector3(0.06, h * 0.86, 0.06), Vector3(sx * (w * 0.46), -0.04, d * 0.40), rack_mat)
	_add_box(root, Vector3(w, 0.06, 0.05), Vector3(0.0, h * 0.14, d * 0.40), rack_mat)
	_add_box(root, Vector3(w, 0.06, 0.05), Vector3(0.0, h * 0.14, -d * 0.40), rack_mat)

	# 两只醒目红钢瓶
	for ox: float in [-w * 0.23, w * 0.23]:
		var cyl_inst := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.19
		cyl.bottom_radius = 0.20
		cyl.height = h * 0.76
		cyl.radial_segments = 14
		cyl_inst.mesh = cyl
		cyl_inst.position = Vector3(ox, -h * 0.5 + 0.08 + h * 0.38, 0.0)
		cyl_inst.material_override = tank_mat
		root.add_child(cyl_inst)

		# 瓶身黄色警示腰带
		var band_inst := MeshInstance3D.new()
		var band := CylinderMesh.new()
		band.top_radius = 0.202
		band.bottom_radius = 0.202
		band.height = 0.12
		band.radial_segments = 14
		band_inst.mesh = band
		band_inst.position = Vector3(ox, 0.04, 0.0)
		band_inst.material_override = stripe_mat
		root.add_child(band_inst)

		# 顶部铜阀
		var v_inst := MeshInstance3D.new()
		var vc := CylinderMesh.new()
		vc.top_radius = 0.065
		vc.bottom_radius = 0.055
		vc.height = 0.14
		vc.radial_segments = 10
		v_inst.mesh = vc
		v_inst.position = Vector3(ox, h * 0.5 - 0.10, 0.0)
		v_inst.material_override = valve_mat
		root.add_child(v_inst)

	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_dynamite_crate(root: Node3D, size: Vector3, result: Dictionary) -> void:
	# 工地板房炸药箱：木箱体 + 金属边角 + 红黄危险标牌 + 顶部露出的红色炸药卷
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = _PAL.DYNAMITE_CRATE
	crate_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.DYNAMITE_CRATE, _PAL.WOOD_DARK)
	crate_mat.roughness = 0.76
	ProcTextures.apply_outline(crate_mat)
	_attach_crack_pass(crate_mat, crack_mat)
	flash_mats.append(crate_mat)

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = _PAL.POLE_DARK
	band_mat.metallic = 0.5
	band_mat.roughness = 0.45
	flash_mats.append(band_mat)

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = _PAL.DYNAMITE_RED
	red_mat.emission_enabled = true
	red_mat.emission = _PAL.DYNAMITE_RED
	red_mat.emission_energy_multiplier = 0.35
	red_mat.roughness = 0.42
	ProcTextures.apply_outline(red_mat, true)
	flash_mats.append(red_mat)

	var warn_mat := StandardMaterial3D.new()
	warn_mat.albedo_color = _PAL.GAS_TANK_STRIPE
	warn_mat.roughness = 0.45
	flash_mats.append(warn_mat)

	# 主木箱 + 金属加固条
	var box_h: float = h * 0.84
	_add_box(root, Vector3(w, box_h, d), Vector3(0.0, -h * 0.5 + box_h * 0.5, 0.0), crate_mat)
	_add_box(root, Vector3(w + 0.04, 0.07, d + 0.04), Vector3(0.0, -h * 0.5 + 0.06, 0.0), band_mat)
	_add_box(root, Vector3(w + 0.04, 0.07, d + 0.04), Vector3(0.0, -h * 0.5 + box_h - 0.05, 0.0), band_mat)

	# 四面醒目红黄危险标牌
	_add_box(root, Vector3(w * 0.52, box_h * 0.42, 0.03), Vector3(0.0, -h * 0.06, d * 0.5 + 0.01), warn_mat)
	_add_box(root, Vector3(w * 0.36, box_h * 0.24, 0.035), Vector3(0.0, -h * 0.06, d * 0.5 + 0.015), red_mat)
	_add_box(root, Vector3(0.03, box_h * 0.42, d * 0.52), Vector3(w * 0.5 + 0.01, -h * 0.06, 0.0), warn_mat)
	_add_box(root, Vector3(0.035, box_h * 0.24, d * 0.36), Vector3(w * 0.5 + 0.015, -h * 0.06, 0.0), red_mat)

	# 箱顶露出的一捆红色炸药卷
	var top_y: float = -h * 0.5 + box_h + 0.06
	for ox: float in [-0.18, 0.0, 0.18]:
		var stick := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.055
		cyl.bottom_radius = 0.055
		cyl.height = d * 0.58
		cyl.radial_segments = 10
		stick.mesh = cyl
		stick.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		stick.position = Vector3(ox, top_y, 0.0)
		stick.material_override = red_mat
		root.add_child(stick)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_fuel_pump(root: Node3D, size: Vector3, result: Dictionary) -> void:
	# 加油站加油机（油泵）：混凝土底座 + 红白双色机身 + 发光数字屏 + 黑色油枪管
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(2, _PAL.GLASS_HI, _PAL.UI_TEXT, false)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = _PAL.CURB_STONE
	base_mat.roughness = 0.85
	ProcTextures.apply_outline(base_mat)
	flash_mats.append(base_mat)

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = _PAL.FUEL_PUMP_RED
	red_mat.metallic = 0.30
	red_mat.roughness = 0.32
	ProcTextures.apply_outline(red_mat)
	_attach_crack_pass(red_mat, crack_mat)
	flash_mats.append(red_mat)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = _PAL.FUEL_PUMP_WHITE
	white_mat.roughness = 0.36
	ProcTextures.apply_outline(white_mat)
	_attach_crack_pass(white_mat, crack_mat)
	flash_mats.append(white_mat)

	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = _PAL.FUEL_PUMP_SCREEN
	screen_mat.emission_enabled = true
	screen_mat.emission = _PAL.FUEL_PUMP_SCREEN
	screen_mat.emission_energy_multiplier = 2.0
	screen_mat.roughness = 0.18
	flash_mats.append(screen_mat)

	var hose_mat := StandardMaterial3D.new()
	hose_mat.albedo_color = _PAL.CAR_TIRE
	hose_mat.roughness = 0.78
	flash_mats.append(hose_mat)

	# 混凝土岛基座
	_add_box(root, Vector3(w * 1.08, 0.16, d * 1.12), Vector3(0.0, -h * 0.5 + 0.08, 0.0), base_mat)
	# 下部红色底座机身
	_add_box(root, Vector3(w * 0.90, h * 0.44, d * 0.84), Vector3(0.0, -h * 0.5 + 0.16 + h * 0.22, 0.0), red_mat)
	# 上部白色表头机身 + 顶帽红盖
	_add_box(root, Vector3(w * 0.86, h * 0.36, d * 0.80), Vector3(0.0, h * 0.5 - 0.14 - h * 0.18, 0.0), white_mat)
	_add_box(root, Vector3(w * 0.94, 0.16, d * 0.88), Vector3(0.0, h * 0.5 - 0.08, 0.0), red_mat)
	# 前后电子价目发光屏
	_add_box(root, Vector3(w * 0.60, h * 0.18, 0.03), Vector3(0.0, h * 0.18, d * 0.41), screen_mat)
	_add_box(root, Vector3(w * 0.60, h * 0.18, 0.03), Vector3(0.0, h * 0.18, -d * 0.41), screen_mat)
	# 侧面黑色油枪与橡胶油管
	_add_box(root, Vector3(0.08, h * 0.48, 0.08), Vector3(w * 0.49, 0.02, 0.0), hose_mat)
	_add_box(root, Vector3(0.08, h * 0.48, 0.08), Vector3(-w * 0.49, 0.02, 0.0), hose_mat)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _build_wood_crate(root: Node3D, size: Vector3, result: Dictionary) -> void:
	# 仓库木箱：木板箱体 + 四周加固边框 + 经典斜撑木条
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var flash_mats: Array[StandardMaterial3D] = result["flash_materials"]
	var crack_mat: ShaderMaterial = _create_crack_material(0, _PAL.OUTLINE, _PAL.WOOD_DARK, false)

	var main_mat := StandardMaterial3D.new()
	main_mat.albedo_color = _PAL.WOOD_CRATE
	main_mat.albedo_texture = ProcTextures.get_wood_texture(_PAL.WOOD_CRATE, _PAL.WOOD_CRATE_DARK)
	main_mat.roughness = 0.78
	ProcTextures.apply_outline(main_mat)
	_attach_crack_pass(main_mat, crack_mat)
	flash_mats.append(main_mat)

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = _PAL.WOOD_CRATE_DARK
	trim_mat.roughness = 0.82
	ProcTextures.apply_outline(trim_mat, true)
	flash_mats.append(trim_mat)

	_add_box(root, Vector3(w * 0.94, h * 0.94, d * 0.94), Vector3.ZERO, main_mat)
	# 上下加固框
	_add_box(root, Vector3(w, 0.10, d), Vector3(0.0, h * 0.5 - 0.05, 0.0), trim_mat)
	_add_box(root, Vector3(w, 0.10, d), Vector3(0.0, -h * 0.5 + 0.05, 0.0), trim_mat)
	# 四角立柱与前后斜撑
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.11, h, 0.11), Vector3(sx * (w * 0.5 - 0.055), 0.0, sz * (d * 0.5 - 0.055)), trim_mat)
	var brace_len: float = sqrt(w * w + h * h) * 0.82
	for fz: float in [-d * 0.49, d * 0.49]:
		var brace := _add_box(root, Vector3(brace_len, 0.09, 0.04), Vector3(0.0, 0.0, fz), trim_mat)
		brace.rotation.z = atan2(h, w) * (1.0 if fz > 0.0 else -1.0)

	result["crack_mat"] = crack_mat
	result["collision_shapes"] = [{"size": size, "offset": Vector3.ZERO}]


static func _add_box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	inst.mesh = mesh
	inst.position = pos
	inst.material_override = mat
	parent.add_child(inst)
	return inst

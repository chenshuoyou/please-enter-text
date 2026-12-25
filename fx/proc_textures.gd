class_name ProcTextures
extends RefCounted

# 代码生成程序化贴图与共享材质工具：
# 木地板、家具木纹、金属拉丝、布纹、地毯、圆形地面柔影、残骸地面印记、反向外壳描边材质、动态玻璃裂纹与布料撕口

const _PAL = preload("res://config/palette.gd")

static var _cache: Dictionary = {}


static func _get_tuning(prop: StringName, fallback: Variant) -> Variant:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop as SceneTree
		if tree.root != null:
			var t_node: Node = tree.root.get_node_or_null(NodePath("Tuning"))
			if t_node != null:
				return t_node.get(prop)
	return fallback


static func clear_cache() -> void:
	_cache.clear()


static func get_outline_material() -> StandardMaterial3D:
	if _cache.has("outline_mat"):
		return _cache["outline_mat"] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.grow = true
	mat.grow_amount = float(_get_tuning(&"OUTLINE_GROW_AMOUNT", 0.02))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = _PAL.OUTLINE
	_cache["outline_mat"] = mat
	return mat


static func get_debris_outline_material() -> StandardMaterial3D:
	if _cache.has("debris_outline_mat"):
		return _cache["debris_outline_mat"] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.grow = true
	mat.grow_amount = float(_get_tuning(&"DEBRIS_OUTLINE_GROW_AMOUNT", 0.01))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = _PAL.OUTLINE
	_cache["debris_outline_mat"] = mat
	return mat


static func apply_outline(mat: BaseMaterial3D, is_debris: bool = false) -> void:
	if not bool(_get_tuning(&"ENABLE_OUTLINE", true)):
		return
	mat.next_pass = get_debris_outline_material() if is_debris else get_outline_material()


static func get_floor_texture() -> ImageTexture:
	if _cache.has("floor_tex"):
		return _cache["floor_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 101
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.045

	var plank_count_x: int = 6
	var plank_w: float = float(w) / float(plank_count_x)
	var plank_len_y: int = 128
	var seam_col: Color = _PAL.OUTLINE

	for y: int in range(h):
		for x: int in range(w):
			var p_idx: int = mini(plank_count_x - 1, int(float(x) / plank_w))
			var local_x: float = float(x) - float(p_idx) * plank_w
			var y_off: int = (plank_len_y / 2) if (p_idx % 2 == 1) else 0
			var local_y: int = (y + y_off) % plank_len_y
			var board_hash: int = (p_idx * 37 + ((y + y_off) / plank_len_y) * 19) % 5

			var base_col: Color = _PAL.FLOOR_A if ((p_idx + (board_hash % 2)) % 2 == 0) else _PAL.FLOOR_B
			# 沿木板长度方向拉长的木纹噪声
			var n: float = noise.get_noise_2d(float(x) * 2.6, float(y) * 0.28 + float(p_idx) * 23.0)
			var grain: float = n * 0.085 + (float(board_hash) - 2.0) * 0.015
			var col: Color = base_col.lightened(grain) if grain >= 0.0 else base_col.darkened(-grain)

			# 木板纵缝与横缝
			if local_x < 1.5 or local_x > plank_w - 1.5 or local_y < 2:
				col = col.lerp(seam_col, 0.34)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["floor_tex"] = tex
	return tex


static func get_tile_floor_texture() -> ImageTexture:
	if _cache.has("tile_floor_tex"):
		return _cache["tile_floor_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 109
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08

	var cells: int = 4
	var cell_px: int = w / cells
	var grout_col: Color = _PAL.OUTLINE

	for y: int in range(h):
		for x: int in range(w):
			var cx: int = x / cell_px
			var cy: int = y / cell_px
			var lx: int = x % cell_px
			var ly: int = y % cell_px
			var base_col: Color = _PAL.TILE_A if ((cx + cy) % 2 == 0) else _PAL.TILE_B
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.04
			var col: Color = base_col.lightened(n) if n >= 0.0 else base_col.darkened(-n)
			if lx < 2 or ly < 2 or lx >= cell_px - 1 or ly >= cell_px - 1:
				col = col.lerp(grout_col, 0.42)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["tile_floor_tex"] = tex
	return tex


static func get_carpet_wood_texture() -> ImageTexture:
	if _cache.has("carpet_wood_tex"):
		return _cache["carpet_wood_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 113
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055

	var plank_count_x: int = 6
	var plank_w: float = float(w) / float(plank_count_x)
	var plank_len_y: int = 128
	var seam_col: Color = _PAL.OUTLINE

	for y: int in range(h):
		for x: int in range(w):
			var p_idx: int = mini(plank_count_x - 1, int(float(x) / plank_w))
			var local_x: float = float(x) - float(p_idx) * plank_w
			var y_off: int = (plank_len_y / 2) if (p_idx % 2 == 1) else 0
			var local_y: int = (y + y_off) % plank_len_y
			var board_hash: int = (p_idx * 29 + ((y + y_off) / plank_len_y) * 17) % 5

			var base_col: Color = _PAL.CARPET_WOOD_A if ((p_idx + (board_hash % 2)) % 2 == 0) else _PAL.CARPET_WOOD_B
			var n: float = noise.get_noise_2d(float(x) * 2.2, float(y) * 0.32 + float(p_idx) * 19.0)
			var weave: float = 0.025 if (((x / 2) + (y / 2)) % 2 == 0) else -0.02
			var delta: float = n * 0.075 + weave
			var col: Color = base_col.lightened(delta) if delta >= 0.0 else base_col.darkened(-delta)
			if local_x < 1.5 or local_x > plank_w - 1.5 or local_y < 2:
				col = col.lerp(seam_col, 0.30)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["carpet_wood_tex"] = tex
	return tex


static func get_outdoor_ground_texture() -> ImageTexture:
	if _cache.has("outdoor_ground_tex"):
		return _cache["outdoor_ground_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 127
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.085

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var n2: float = noise.get_noise_2d(float(x) * 3.1, float(y) * 3.1) * 0.14
			var t: float = clampf(n1 * 0.75 + n2, 0.0, 1.0)
			var col: Color = _PAL.OUTDOOR_A.lerp(_PAL.OUTDOOR_B, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["outdoor_ground_tex"] = tex
	return tex


static func get_wood_texture(base_color: Color = Color.TRANSPARENT, dark_color: Color = Color.TRANSPARENT, chip: bool = false) -> ImageTexture:
	var c_base: Color = _PAL.WOOD if base_color.a <= 0.0 else base_color
	var c_dark: Color = _PAL.WOOD_DARK if dark_color.a <= 0.0 else dark_color
	var key: String = "wood%s_%s_%s" % ["_chip" if chip else "", c_base.to_html(false), c_dark.to_html(false)]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var w: int = 48 if chip else 128 # 碎木片很小，画小一点：现算一张从 4.5 毫秒降到半毫秒多
	var h: int = w
	var k: float = 128.0 / w
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 202
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.06

	for y: int in range(h):
		for x: int in range(w):
			var n: float = noise.get_noise_2d(float(x) * k * 0.45, float(y) * k * 3.2)
			var ring: float = sin((float(y) * k * 0.32 + n * 4.5)) * 0.5 + 0.5
			var t: float = clampf(ring * 0.38 + (n * 0.5 + 0.5) * 0.22, 0.0, 0.65)
			var col: Color = c_base.lerp(c_dark, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_metal_texture() -> ImageTexture:
	if _cache.has("metal_tex"):
		return _cache["metal_tex"] as ImageTexture
	var w: int = 128
	var h: int = 128
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 303
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.14

	for y: int in range(h):
		for x: int in range(w):
			# 水平金属拉丝细纹
			var brush: float = noise.get_noise_2d(float(x) * 0.15, float(y) * 4.5)
			var fine: float = noise.get_noise_2d(float(x) * 0.8, float(y) * 1.2)
			var t: float = clampf(0.18 + brush * 0.16 + fine * 0.05, 0.0, 0.5)
			var col: Color = _PAL.METAL.lerp(_PAL.METAL_DARK, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["metal_tex"] = tex
	return tex


static func create_cloth_image(base_color: Color = Color.TRANSPARENT, light_color: Color = Color.TRANSPARENT) -> Image:
	var c_base: Color = _PAL.CLOTH if base_color.a <= 0.0 else base_color
	var c_light: Color = _PAL.CLOTH_LIGHT if light_color.a <= 0.0 else light_color
	var w: int = 128
	var h: int = 128
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 404
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.09

	for y: int in range(h):
		for x: int in range(w):
			# 经纬交织布纹 + 轻微柔和杂色
			var weave: float = 1.0 if (((x / 2) + (y / 2)) % 2 == 0) else 0.0
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var t: float = clampf(weave * 0.24 + n * 0.20, 0.0, 0.55)
			var col: Color = c_base.lerp(c_light, t)
			img.set_pixel(x, y, col)
	return img


static func get_cloth_texture() -> ImageTexture:
	if _cache.has("cloth_tex"):
		return _cache["cloth_tex"] as ImageTexture
	var img: Image = create_cloth_image()
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["cloth_tex"] = tex
	return tex


static func get_rug_texture() -> ImageTexture:
	if _cache.has("rug_tex"):
		return _cache["rug_tex"] as ImageTexture
	var w: int = 256
	var h: int = 160
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 505
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.12

	for y: int in range(h):
		for x: int in range(w):
			var dist_edge: int = mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			var weave: float = 0.06 if ((x + y) % 3 == 0) else -0.04
			var n: float = noise.get_noise_2d(float(x) * 1.4, float(y) * 1.4) * 0.06
			var col: Color = _PAL.RUG
			if dist_edge < 5:
				col = _PAL.OUTLINE
			elif dist_edge < 15:
				col = _PAL.RUG_EDGE
			elif dist_edge >= 21 and dist_edge <= 24:
				col = _PAL.RUG_EDGE
			var delta: float = weave + n
			col = col.lightened(delta) if delta >= 0.0 else col.darkened(-delta)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["rug_tex"] = tex
	return tex


static func get_soft_shadow_texture() -> ImageTexture:
	if _cache.has("soft_shadow_tex"):
		return _cache["soft_shadow_tex"] as ImageTexture
	var s: int = 64
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var half: float = float(s) * 0.5
	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep_f(0.25, 0.98, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(_PAL.OUTLINE.r, _PAL.OUTLINE.g, _PAL.OUTLINE.b, a * 0.42))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["soft_shadow_tex"] = tex
	return tex


static func get_ring_texture() -> ImageTexture:
	if _cache.has("ring_tex"):
		return _cache["ring_tex"] as ImageTexture
	var s: int = 96
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var half: float = float(s) * 0.5
	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var inner: float = smoothstep_f(0.56, 0.72, d)
			var outer: float = 1.0 - smoothstep_f(0.84, 0.98, d)
			var a: float = clampf(inner * outer, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["ring_tex"] = tex
	return tex


static func get_scorch_decal_texture() -> ImageTexture:
	if _cache.has("scorch_decal_tex"):
		return _cache["scorch_decal_tex"] as ImageTexture
	var s: int = 128
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1307
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.085
	var half: float = float(s) * 0.5
	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var rays: float = sin(ang * 9.0) * 0.06 + cos(ang * 15.0 + 1.1) * 0.05
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.22
			var r: float = d + n + rays
			var core: float = 1.0 - smoothstep_f(0.18, 0.88, r)
			var char_col: Color = _PAL.SCORCH_MARK.lerp(_PAL.EXPLOSION_SMOKE, clampf(d * 0.9, 0.0, 1.0))
			img.set_pixel(x, y, Color(char_col.r, char_col.g, char_col.b, clampf(core * 0.92, 0.0, 0.94)))
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["scorch_decal_tex"] = tex
	return tex


static func get_landing_shadow_texture() -> ImageTexture:
	if _cache.has("landing_shadow_tex"):
		return _cache["landing_shadow_tex"] as ImageTexture
	var s: int = 96
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var half: float = float(s) * 0.5
	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var fill_a: float = (1.0 - smoothstep_f(0.10, 0.80, d)) * 0.45
			var ring_in: float = smoothstep_f(0.74, 0.83, d)
			var ring_out: float = 1.0 - smoothstep_f(0.90, 0.98, d)
			var ring_a: float = clampf(ring_in * ring_out, 0.0, 1.0)
			var col: Color = _PAL.OUTLINE.lerp(_PAL.LANDING_RING, ring_a)
			var a: float = clampf(maxf(fill_a, ring_a * 0.92), 0.0, 0.95)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["landing_shadow_tex"] = tex
	return tex


static func get_plaster_wall_texture() -> ImageTexture:
	if _cache.has("plaster_wall_tex"):
		return _cache["plaster_wall_tex"] as ImageTexture
	var w: int = 128
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 811
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.14

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.045
			var n2: float = noise.get_noise_2d(float(x) * 3.0, float(y) * 3.0) * 0.025
			var delta: float = n1 + n2
			var col: Color = _PAL.WALL_PLASTER.lightened(delta) if delta >= 0.0 else _PAL.WALL_PLASTER.darkened(-delta)
			# 面板边缘淡淡拼缝与底部踢脚线提示
			if x < 2 or x >= w - 2:
				col = col.lerp(_PAL.WALL_PLASTER_DARK, 0.42)
			elif y > h - 18:
				col = col.lerp(_PAL.WALL_PLASTER_DARK, 0.35)
			elif y > h - 21:
				col = col.lerp(_PAL.OUTLINE, 0.25)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["plaster_wall_tex"] = tex
	return tex


static func get_brick_wall_texture() -> ImageTexture:
	if _cache.has("brick_wall_tex"):
		return _cache["brick_wall_tex"] as ImageTexture
	var w: int = 128
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 907
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.18

	var row_h: int = 16
	var brick_w: int = 32
	var mortar_t: int = 2

	for y: int in range(h):
		var row_idx: int = y / row_h
		var ly: int = y % row_h
		var x_offset: int = (brick_w / 2) if (row_idx % 2 == 1) else 0
		for x: int in range(w):
			var sx: int = (x + x_offset) % w
			var col_idx: int = sx / brick_w
			var lx: int = sx % brick_w

			if ly < mortar_t or lx < mortar_t:
				var mn: float = noise.get_noise_2d(float(x) * 2.0, float(y) * 2.0) * 0.05
				var mcol: Color = _PAL.WALL_BRICK_MORTAR.lightened(mn) if mn >= 0.0 else _PAL.WALL_BRICK_MORTAR.darkened(-mn)
				img.set_pixel(x, y, mcol)
			else:
				var b_hash: int = (row_idx * 41 + col_idx * 17) % 7
				var mix_t: float = float(b_hash) / 6.0
				var base_col: Color = _PAL.WALL_BRICK.lerp(_PAL.WALL_BRICK_DARK, mix_t * 0.55)
				var n: float = noise.get_noise_2d(float(x) * 1.6, float(y) * 1.6) * 0.075
				var bcol: Color = base_col.lightened(n) if n >= 0.0 else base_col.darkened(-n)
				if ly == mortar_t or lx == mortar_t:
					bcol = bcol.darkened(0.12)
				img.set_pixel(x, y, bcol)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["brick_wall_tex"] = tex
	return tex


static func get_shutter_wall_texture() -> ImageTexture:
	if _cache.has("shutter_wall_tex"):
		return _cache["shutter_wall_tex"] as ImageTexture
	var w: int = 128
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 947
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.22

	var slat_h: int = 12
	for y: int in range(h):
		var ly: int = y % slat_h
		var wave: float = sin(float(ly) / float(slat_h) * PI)
		for x: int in range(w):
			var n: float = noise.get_noise_2d(float(x) * 0.25, float(y) * 2.5) * 0.06
			var base_col: Color = _PAL.WALL_METAL_DARK.lerp(_PAL.WALL_METAL, clampf(0.28 + wave * 0.72, 0.0, 1.0))
			var col: Color = base_col.lightened(n) if n >= 0.0 else base_col.darkened(-n)
			if ly == 0 or ly == slat_h - 1:
				col = col.lerp(_PAL.OUTLINE, 0.42)
			elif x < 2 or x >= w - 2:
				col = col.lerp(_PAL.WALL_METAL_DARK, 0.35)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["shutter_wall_tex"] = tex
	return tex


static func get_concrete_wall_texture() -> ImageTexture:
	if _cache.has("concrete_wall_tex"):
		return _cache["concrete_wall_tex"] as ImageTexture
	var w: int = 128
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 977
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.16

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.06
			var n2: float = noise.get_noise_2d(float(x) * 3.5, float(y) * 3.5) * 0.035
			var delta: float = n1 + n2
			var col: Color = _PAL.WALL_CONCRETE.lightened(delta) if delta >= 0.0 else _PAL.WALL_CONCRETE.darkened(-delta)
			# 混凝土浇筑模板横竖分缝
			if (y % 64) < 2 or x < 2 or x >= w - 2:
				col = col.lerp(_PAL.WALL_CONCRETE_DARK, 0.52)
			# 模板对拉螺栓凹孔
			var cell_x: int = x % 64
			var cell_y: int = y % 64
			var dx: int = cell_x - 16
			var dy: int = cell_y - 32
			var dx2: int = cell_x - 48
			if dx * dx + dy * dy <= 7 or dx2 * dx2 + dy * dy <= 7:
				col = col.lerp(_PAL.OUTLINE, 0.45)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["concrete_wall_tex"] = tex
	return tex


static func get_hazard_stripe_texture() -> ImageTexture:
	if _cache.has("hazard_stripe_tex"):
		return _cache["hazard_stripe_tex"] as ImageTexture
	var w: int = 128
	var h: int = 64
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var stripe: int = ((x + y) / 16) % 2
			var col: Color = _PAL.BARRIER_YELLOW if stripe == 0 else _PAL.BARRIER_BLACK
			if y < 3 or y >= h - 3:
				col = _PAL.OUTLINE
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["hazard_stripe_tex"] = tex
	return tex


static func get_asphalt_texture() -> ImageTexture:
	if _cache.has("asphalt_tex"):
		return _cache["asphalt_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1013
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.24

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var grain: float = float(((x * 73 + y * 151) ^ (x * 17)) & 15) / 15.0
			var t: float = clampf(n1 * 0.65 + grain * 0.35, 0.0, 1.0)
			var col: Color = _PAL.ROAD_ASPHALT_A.lerp(_PAL.ROAD_ASPHALT_B, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["asphalt_tex"] = tex
	return tex


static func get_sidewalk_texture() -> ImageTexture:
	if _cache.has("sidewalk_tex"):
		return _cache["sidewalk_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1031
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.14

	var tile_px: int = 64
	for y: int in range(h):
		for x: int in range(w):
			var lx: int = x % tile_px
			var ly: int = y % tile_px
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.055
			var base_col: Color = _PAL.SIDEWALK_A if (((x / tile_px) + (y / tile_px)) % 2 == 0) else _PAL.SIDEWALK_A.lerp(_PAL.SIDEWALK_B, 0.35)
			var col: Color = base_col.lightened(n) if n >= 0.0 else base_col.darkened(-n)
			if lx < 2 or ly < 2:
				col = col.lerp(_PAL.SIDEWALK_B.darkened(0.28), 0.58)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["sidewalk_tex"] = tex
	return tex


static func get_grass_texture() -> ImageTexture:
	if _cache.has("grass_tex"):
		return _cache["grass_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1061
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var n2: float = noise.get_noise_2d(float(x) * 3.8, float(y) * 3.8) * 0.18
			var t: float = clampf(n1 * 0.78 + n2, 0.0, 1.0)
			var col: Color = _PAL.GRASS_A.lerp(_PAL.GRASS_B, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["grass_tex"] = tex
	return tex


static func get_dirt_texture() -> ImageTexture:
	if _cache.has("dirt_tex"):
		return _cache["dirt_tex"] as ImageTexture
	var w: int = 256
	var h: int = 256
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1093
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.12

	for y: int in range(h):
		for x: int in range(w):
			var n1: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var pebble: float = float(((x * 41 + y * 97) ^ (y * 13)) & 15) / 15.0
			var t: float = clampf(n1 * 0.7 + pebble * 0.3, 0.0, 1.0)
			var col: Color = _PAL.DIRT_A.lerp(_PAL.DIRT_B, t)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache["dirt_tex"] = tex
	return tex


static func get_debris_mark_texture(is_tv: bool = false) -> ImageTexture:
	var key: String = "debris_mark_tv" if is_tv else "debris_mark_std"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var s: int = 128
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 707 if is_tv else 606
	noise.frequency = 0.055
	var half: float = float(s) * 0.5

	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var dist: float = sqrt(dx * dx + dy * dy)
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.24
			var r: float = dist + n
			var alpha: float = clampf(1.0 - smoothstep_f(0.45, 0.92, r), 0.0, 1.0)
			var col: Color = _PAL.TV_BODY if is_tv else _PAL.OUTLINE
			var max_a: float = 0.58 if is_tv else float(_get_tuning(&"DEBRIS_MARK_ALPHA", 0.34))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha * max_a))

	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func create_glass_image() -> Image:
	var s: int = 128
	var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var base := Color(_PAL.GLASS.r, _PAL.GLASS.g, _PAL.GLASS.b, 0.44)
	var hi := Color(_PAL.GLASS_HI.r, _PAL.GLASS_HI.g, _PAL.GLASS_HI.b, 0.72)
	var rim := Color(_PAL.GLASS_HI.r, _PAL.GLASS_HI.g, _PAL.GLASS_HI.b, 0.65)
	for y: int in range(s):
		for x: int in range(s):
			var col: Color = base
			# 内圈高光细边
			if x < 4 or x >= s - 4 or y < 4 or y >= s - 4:
				col = rim
			else:
				# 两条斜向玻璃反光带
				var diag: float = float(x) - float(y) * 0.55
				if absf(diag - 26.0) < 7.0 or absf(diag - 48.0) < 3.5:
					col = hi
			img.set_pixel(x, y, col)
	return img


static func paint_glass_cracks(img: Image, center_uv: Vector2, branches: int, reach_ratio: float = 0.35) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var cx: int = clampi(int(center_uv.x * float(w)), 8, w - 9)
	var cy: int = clampi(int(center_uv.y * float(h)), 8, h - 9)
	var edge_crack := Color(_PAL.GLASS.r, _PAL.GLASS.g, _PAL.GLASS.b, 0.88)
	var light_crack := Color(_PAL.GLASS_HI.r, _PAL.GLASS_HI.g, _PAL.GLASS_HI.b, 0.96)
	var bright_core := Color(_PAL.UI_TEXT.r, _PAL.UI_TEXT.g, _PAL.UI_TEXT.b, 0.98)

	var max_reach: float = float(mini(w, h)) * clampf(reach_ratio, 0.14, 0.78)
	var seg_count: int = 3 if reach_ratio < 0.30 else 4
	var branch_cnt: int = maxi(branches, 3)
	var base_offset: float = randf_range(0.0, TAU)
	var ring_pts: Array[Vector2] = []

	for b: int in range(branch_cnt):
		var px: float = float(cx)
		var py: float = float(cy)
		var ang: float = base_offset + (TAU * float(b) / float(branch_cnt)) + randf_range(-0.24, 0.24)
		var seg_base: float = max_reach / float(seg_count)
		for seg: int in range(seg_count):
			ang += randf_range(-0.38, 0.38)
			var step_len: float = seg_base * randf_range(0.75, 1.25)
			var nx: float = clampf(px + cos(ang) * step_len, 2.0, float(w - 3))
			var ny: float = clampf(py + sin(ang) * step_len, 2.0, float(h - 3))
			draw_image_line(img, int(px), int(py), int(nx), int(ny), edge_crack, 3)
			draw_image_line(img, int(px), int(py), int(nx), int(ny), light_crack, 2)
			draw_image_line(img, int(px), int(py), int(nx), int(ny), bright_core, 1)
			if seg == 1:
				ring_pts.append(Vector2(nx, ny))
			px = nx
			py = ny

	# 损伤加深时在星形射线间补上细蛛网横连线
	if reach_ratio >= 0.34 and ring_pts.size() >= 3:
		for i: int in range(ring_pts.size()):
			var a: Vector2 = ring_pts[i]
			var b_pt: Vector2 = ring_pts[(i + 1) % ring_pts.size()]
			draw_image_line(img, int(a.x), int(a.y), int(b_pt.x), int(b_pt.y), light_crack, 1)


static func paint_cloth_tear(img: Image, center_uv: Vector2) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var cx: float = clampf(center_uv.x * float(w), 14.0, float(w - 15))
	var cy: float = clampf(center_uv.y * float(h), 14.0, float(h - 15))
	var ang: float = randf_range(0.0, TAU)
	var dir := Vector2(cos(ang), sin(ang))
	var pts: Array[Vector2] = []
	for s: int in range(5):
		var p := Vector2(cx, cy) + dir * (float(s - 2) * 10.0) + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
		p.x = clampf(p.x, 4.0, float(w - 5))
		p.y = clampf(p.y, 4.0, float(h - 5))
		pts.append(p)
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		draw_image_line(img, int(a.x), int(a.y), int(b.x), int(b.y), _PAL.OUTLINE, 4)
		draw_image_line(img, int(a.x), int(a.y), int(b.x), int(b.y), _PAL.FLUFF, 2)


static func draw_image_line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color, thickness: int = 1) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	var cx: int = x0
	var cy: int = y0
	var r: int = maxi(0, (thickness - 1) / 2)

	while true:
		for oy: int in range(-r, r + 1):
			for ox: int in range(-r, r + 1):
				var px: int = cx + ox
				var py: int = cy + oy
				if px >= 0 and px < w and py >= 0 and py < h:
					img.set_pixel(px, py, col)
		if cx == x1 and cy == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			cx += sx
		if e2 <= dx:
			err += dx
			cy += sy


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

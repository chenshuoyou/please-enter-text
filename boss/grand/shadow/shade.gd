class_name Shade
extends MeshInstance3D
## 一片贴地的影子：脚在原点，头朝 +Z。put() 摆位置、朝向、长宽。

const DIR := "res://boss/art_boss/shadow/"
static var _cache: Dictionary = {}
static var _quad: ArrayMesh = null

var mat: ShaderMaterial


static func tex(id: String) -> Texture2D:
	if not _cache.has(id):
		var im: Image = (load(DIR + id + ".png") as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.generate_mipmaps() # 边缘发虚靠的是小图
		_cache[id] = ImageTexture.create_from_image(im)
	return _cache[id]


static func make(a: String, b: String = "", order: int = 3) -> Shade:
	if _quad == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 10
		for i: int in range(n):
			var y0: float = float(i) / n
			var y1: float = float(i + 1) / n
			for q: Vector2 in [Vector2(0, y0), Vector2(1, y0), Vector2(1, y1), Vector2(0, y0), Vector2(1, y1), Vector2(0, y1)]:
				st.set_uv(Vector2(1.0 - q.x, 1.0 - q.y))
				st.add_vertex(Vector3(q.x - 0.5, 0.0, q.y))
		_quad = st.commit()
	var s := Shade.new()
	s.mesh = _quad
	s.mat = ShaderMaterial.new()
	s.mat.shader = preload("res://boss/grand/shadow/shade.gdshader")
	s.mat.render_priority = order
	s.mat.set_shader_parameter("tex_a", tex(a))
	s.mat.set_shader_parameter("tex_b", tex(b if b != "" else a))
	s.material_override = s.mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.extra_cull_margin = 8.0
	return s


func put(at: Vector3, dir: Vector3, wide: float, long: float) -> void:
	global_position = at
	rotation.y = atan2(dir.x, dir.z)
	scale = Vector3(maxf(wide, 0.01), 1.0, maxf(long, 0.01))


func p(key: String, v: Variant) -> void:
	mat.set_shader_parameter(key, v)

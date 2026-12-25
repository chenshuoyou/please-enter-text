extends Node
## 视频封面：拿主菜单的虚空重新摆一遍，横版竖版各出一张高清图。
## 跑法：res://tools/cover_shot.tscn -- --cover=wide|tall --out=图片路径 [--sec=飘到第几秒]

const BIG: Dictionary = {"wide": Vector2i(2560, 1600), "tall": Vector2i(2160, 2880)}
# 主角们摆哪：[_items 里第几个, 画面横, 竖, 距离]，横竖都是 -1..1。43~46 是四位 Boss，47 大魔王，48 小纸条
const PUT: Dictionary = {
	"wide": [[43, -0.62, -0.46, 21.0], [44, 0.68, -0.42, 21.5], [45, 0.40, -0.66, 26.0], [46, -0.33, -0.60, 29.0], [47, 0.0, -0.57, 6.1], [48, 0.24, -0.30, 9.0],
		[15, 0.95, -0.86, 11.0], [3, 0.58, -0.94, 13.0], [2, -0.93, -0.66, 10.0], [0, -0.87, 0.62, 8.4], [1, 0.87, 0.64, 9.0], [19, -0.98, 0.02, 17.0], [31, -0.97, -0.16, 14.0], [32, 0.22, -0.90, 10.4], [34, -0.24, -0.90, 11.0], [38, -0.44, -0.90, 13.0], [24, -0.99, -0.96, 21.0], [12, 0.16, -0.10, 27.0], [11, 0.99, -0.32, 20.0], [25, -0.96, 0.24, 30.0], [20, 0.93, 0.02, 15.0]],
	"tall": [[43, -0.62, -0.19, 23.5], [44, 0.68, -0.16, 23.5], [45, 0.56, -0.66, 24.0], [46, -0.58, -0.66, 26.0], [47, 0.0, -0.31, 5.7], [48, 0.40, -0.01, 9.8],
		[0, -0.74, 0.90, 12.0], [1, 0.74, 0.90, 12.5], [2, -0.82, -0.88, 12.5], [3, 0.80, -0.90, 13.0], [19, 0.10, -0.95, 20.0], [24, -0.98, -0.99, 24.0], [8, 0.95, -0.36, 20.0], [32, 0.34, -0.90, 13.0], [34, -0.34, -0.90, 13.0]],
}

var _kind: String = "wide"
var _ui: Control
var _size: Vector2
var _logo: Texture2D = load("res://title/art/logo.png")
var _bits: Texture2D = load("res://title/art/logo_bits.png")


func _ready() -> void:
	var out: String = "user://cover.png"
	var sec: float = 3.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cover="): _kind = a.trim_prefix("--cover=")
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--sec="): sec = float(a.trim_prefix("--sec="))
	var vp := SubViewport.new()
	vp.size = BIG[_kind]
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.msaa_2d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_size = Vector2(vp.size)
	var v := VoidWorld.new()
	vp.add_child(v)
	var asp: float = _size.x / _size.y
	if _kind == "tall": # 原来是照着宽屏撒的：横竖对调，再推远一点，不然全挤在两边外面
		for it: Dictionary in v._items:
			var p: Vector3 = it["at"]
			var d: float = -p.z
			var sx: float = p.x / (v._tan * 16.0 / 9.0 * d)
			var sy: float = p.y / (v._tan * d)
			it["at"] = _at(v, sy, sx, d * 1.35, asp)
	for a: Array in PUT[_kind]:
		v._items[a[0]]["at"] = _at(v, a[1], a[2], a[3], asp)
	_ui = Control.new()
	_ui.size = _size
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ui.draw.connect(_paint)
	vp.add_child(_ui)
	for i: int in range(int(sec * 30.0)):
		v.step(1.0 / 30.0, Vector2.ZERO)
	for i: int in range(20): # 贴图和天空要几帧才齐
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("[cover] ", out)
	get_tree().quit()


func _at(v: VoidWorld, sx: float, sy: float, d: float, asp: float) -> Vector3:
	return Vector3(sx * v._tan * asp * d, sy * v._tan * d, -d)


func _paint() -> void:
	var wide: bool = _kind == "wide"
	var tex: Texture2D = _logo
	var w: float = _size.x * (0.70 if wide else 0.93)
	var h: float = w * tex.get_height() / tex.get_width()
	var c := Vector2(_size.x * 0.5, _size.y * (0.205 if wide else 0.15))
	var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	_ui.draw_texture_rect(tex, r, false)
	_ui.draw_texture_rect(_bits, r, false)
	var k: float = w / 690.0 # 光标照主菜单的比例放大
	_ui.draw_set_transform(r.position + Vector2(w * 0.958, h * 0.24), 0.0, Vector2(k, k))
	P5Theme.draw_box(_ui, Rect2(Vector2.ZERO, Vector2(9.0, h * 0.56 / k)).grow(4.0), P5Theme.CREAM, 5.0, P5Theme.INK, 4.0, P5Theme.RED, Vector2(-4, 6))
	_strip("把二十幅画，全拆了", Vector2(c.x, c.y + h * (0.68 if wide else 0.72)), 0.052 if wide else 0.092, P5Theme.RED, P5Theme.WHITE, -0.025)
	if wide:
		_strip("免费玩 · 电脑 / 安卓", Vector2(c.x, c.y + h * 0.99), 0.028, P5Theme.INK, P5Theme.CREAM, -0.025)
	else:
		_strip("免费玩 · 电脑 / 安卓", Vector2(c.x, c.y + h * 1.16), 0.048, P5Theme.INK, P5Theme.CREAM, -0.025)


## 斜着的一条字。fs 是占画面宽的几分之几
func _strip(s: String, o: Vector2, fs: float, fill: Color, ink: Color, rot: float) -> void:
	var f: Font = P5Theme.heavy_font()
	var px: int = int(fs * _size.x)
	var tw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Vector2(tw + px * 1.3, px * 1.55)
	_ui.draw_set_transform(o, rot, Vector2.ONE)
	P5Theme.draw_box(_ui, Rect2(-box * 0.5, box), fill, px * 0.35, P5Theme.CREAM, px * 0.10, P5Theme.BLACK, Vector2(px * 0.14, px * 0.16))
	_ui.draw_string(f, Vector2(-tw * 0.5, px * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	_ui.draw_set_transform(Vector2.ZERO)

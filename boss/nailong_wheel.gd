class_name NailongWheel
extends Node2D
## 九格轮盘（P5 红黑米白剪纸网点风）：正角度顺时针；原图伸手方向约 +24°，选格包含此校准。
signal selected(index: int)
signal spin_started()
const IDS = ["cien", "pingjing", "bengzhu", "sikao", "emo", "shenge", "fennu", "youyu", "gaoxing"]
const NAMES = ["慈爱", "平静", "绷住", "深度思考", "恶魔", "神格", "愤怒", "忧郁", "高兴"]
const COLORS = [Color("66b980"), Color("719aca"), Color("37964d"), Color("35568f"), Color("be3e55"), Color("ad77dc"), Color("e24d3d"), Color("639cae"), Color("e7bc46")]
const P5_RED := Color(0.843, 0.078, 0.102)
const P5_CREAM := Color(0.949, 0.890, 0.741)
const P5_BLACK := Color(0.055, 0.047, 0.055)
const P5_WHITE := Color(0.98, 0.97, 0.94)

var anchor: Node3D
var interval := 12.0
var age := 0.0
var spinning := false
var spin_age := 0.0
var angle := 0.0
var from_angle := 0.0
var to_angle := 0.0
var target := 0
var active := -1
var forced_target := -1
var radius := 145.0
var offset := Vector2(0, -165)
var render_in_viewport := false
var fixed_screen_pos := Vector2(-1, -1) # >=0 时固定在屏幕这个点（打败奶蛙后的玩家轮盘：左上角）
var sky_mode := false # 二阶段：固定挂在屏幕右上的奶月位置（Claude 2026-12-15）
var banner_anchor: Node3D
var banner_time := 0.0
var _banner: ModeBanner
var _textures: Array[Texture2D] = []
var _pointer: Texture2D


class ModeBanner extends Node2D:
	var text := ""
	var color := Color.WHITE
	var compact := false
	var pop_age := 0.0

	func _draw() -> void:
		if text.is_empty():
			return
		var font: Font = P5Theme.heavy_font()
		var fs: int = 24 if compact else 32
		var pad_x: float = 24.0 if compact else 34.0
		var pad_y: float = 11.0 if compact else 14.0
		var slant: float = 12.0 if compact else 16.0
		var tsz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var w: float = tsz.x + pad_x * 2.0 + 16.0
		var h: float = float(fs) + pad_y * 2.0
		var r := Rect2(-w * 0.5, -h * 0.5, w, h)

		# 弹出过冲缩放 + 轻微 P5 倾斜
		var pop_p: float = clampf(pop_age / 0.16, 0.0, 1.0)
		var sc: float = lerpf(1.24, 1.0, 1.0 - pow(1.0 - pop_p, 3.0))
		draw_set_transform(Vector2.ZERO, deg_to_rad(-2.4), Vector2(sc, sc))

		# 1. 猩红/纯黑错位剪纸底影 + 网点
		var shadow_off := Vector2(6.0, 6.0) if not compact else Vector2(4.5, 4.5)
		draw_colored_polygon(P5Theme.slant(Rect2(r.position + shadow_off, r.size), slant), P5_BLACK)
		draw_colored_polygon(P5Theme.slant(Rect2(r.position + shadow_off * 0.6, r.size), slant), P5_RED)
		# 2. 粗黑外框
		draw_colored_polygon(P5Theme.slant(r.grow(5.5 if not compact else 4.0), slant + 1.5), P5_BLACK)
		# 3. 米白粗描边
		draw_colored_polygon(P5Theme.slant(r.grow(2.5 if not compact else 2.0), slant + 0.8), P5_CREAM)
		# 4. 形态主色斜切卡片底 + 右侧暗斜切装饰块
		draw_colored_polygon(P5Theme.slant(r, slant), color)
		var right_cut := PackedVector2Array([
			Vector2(r.end.x - 16.0, r.position.y),
			Vector2(r.end.x, r.position.y),
			Vector2(r.end.x - slant, r.end.y),
			Vector2(r.end.x - slant - 16.0, r.end.y),
		])
		draw_colored_polygon(right_cut, P5_BLACK)
		# 5. 左侧黑底斜块与米白小箭头
		var left_cut := PackedVector2Array([
			Vector2(r.position.x + slant, r.position.y),
			Vector2(r.position.x + slant + 22.0, r.position.y),
			Vector2(r.position.x + 22.0, r.end.y),
			Vector2(r.position.x, r.end.y),
		])
		draw_colored_polygon(left_cut, P5_BLACK)
		var tri := PackedVector2Array([
			Vector2(r.position.x + slant * 0.5 + 6.0, -6.0),
			Vector2(r.position.x + slant * 0.5 + 15.0, 0.0),
			Vector2(r.position.x + slant * 0.5 + 6.0, 6.0),
		])
		draw_colored_polygon(tri, P5_CREAM)

		# 6. 粗体白字 + 粗黑描边
		var text_pos := Vector2(-tsz.x * 0.5 + 6.0, float(fs) * 0.34)
		draw_string_outline(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9 if not compact else 7, P5_BLACK)
		draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P5_WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	for id in IDS:
		_textures.append(load("res://ui/kit/nailong/forms/%s.png" % id))
	_pointer = load("res://ui/kit/nailong/misc/wheel_pointer.png")
	age = interval - Tuning.NAILONG_FIRST_SPIN_DELAY
	# Boss 轮盘在低分辨率 3D 贴图中，字条单独在主视口绘制以保持可读。
	var banner_layer := CanvasLayer.new()
	banner_layer.layer = 2
	banner_layer.custom_viewport = anchor.get_viewport()
	add_child(banner_layer)
	_banner = ModeBanner.new()
	_banner.visible = false
	_banner.compact = radius < 105.0
	banner_layer.add_child(_banner)


func _process(delta: float) -> void:
	if not is_instance_valid(anchor):
		queue_free()
		return
	if fixed_screen_pos.x >= 0.0:
		position = fixed_screen_pos
		visible = true
	elif sky_mode:
		var vp_size := get_viewport().get_visible_rect().size
		position = Vector2(vp_size.x * Tuning.NAILONG_SKY_WHEEL_X, Tuning.NAILONG_SKY_WHEEL_Y)
		visible = true
	elif render_in_viewport:
		position = Vector2(256, 256)
	else:
		var camera := get_viewport().get_camera_3d()
		visible = not camera.is_position_behind(anchor.global_position)
		position = camera.unproject_position(anchor.global_position + Vector3.UP * Tuning.NAILONG_HEIGHT * 0.5) + offset
	age += delta
	banner_time = maxf(0.0, banner_time - delta)
	_banner.visible = banner_time > 0
	if _banner.visible:
		_banner.pop_age += delta
		_banner.queue_redraw()
		var viewport := anchor.get_viewport()
		var camera := viewport.get_camera_3d()
		var center: Vector2
		if sky_mode or fixed_screen_pos.x >= 0.0:
			center = position + Vector2(10.0, radius + 44.0)
		elif render_in_viewport and is_instance_valid(banner_anchor):
			center = camera.unproject_position(banner_anchor.global_position + camera.global_basis.y * Tuning.NAILONG_WHEEL_WORLD_SIZE * 0.5) - Vector2(0, 42)
		else:
			center = position - Vector2(0, radius + 36)
		var screen := viewport.get_visible_rect().size
		var pad_x: float = 142.0 if (sky_mode or fixed_screen_pos.x >= 0.0) else 180.0
		_banner.position = Vector2(clampf(center.x, pad_x, screen.x - pad_x), clampf(center.y, 130, screen.y - 210))
	if spinning:
		spin_age += delta
		var t := clampf(spin_age / Tuning.NAILONG_SPIN_DURATION, 0, 1)
		angle = lerpf(from_angle, to_angle, 1 - pow(1 - t, 3))
		if t >= 1:
			spinning = false
			active = target
			banner_time = 1.5
			_banner.compact = radius < 105.0
			_banner.pop_age = 0.0
			_banner.text = "切换%s模式" % NAMES[active]
			_banner.color = COLORS[active]
			_banner.queue_redraw()
			selected.emit(active)
	elif age >= interval:
		spin()
	queue_redraw()


func spin() -> void:
	age = 0
	spinning = true
	spin_age = 0
	target = forced_target if forced_target >= 0 else randi_range(0, 8)
	forced_target = -1
	from_angle = angle
	var desired := target * TAU / 9 - PI / 2 - Tuning.NAILONG_POINTER_OFFSET
	to_angle = angle + TAU * Tuning.NAILONG_SPIN_TURNS + fposmod(desired - angle, TAU)
	spin_started.emit()


func pointer_sector() -> int:
	return posmod(roundi((angle + Tuning.NAILONG_POINTER_OFFSET + PI / 2) / (TAU / 9)), 9)


func _draw() -> void:
	if _textures.is_empty():
		return
	var r: float = radius
	var outer_black: float = maxf(9.0, r * 0.088)
	var cream_rim: float = maxf(4.8, r * 0.048)
	var inner_black: float = maxf(2.2, r * 0.020)
	var div_w: float = maxf(3.0, r * 0.030)

	# 1. 半调网点（halftone）偏移阴影 + 猩红剪纸背影
	var shadow_off := Vector2(r * 0.085, r * 0.095)
	var shadow_r: float = r + outer_black + maxf(6.0, r * 0.055)
	var step_px: float = maxf(6.5, r * 0.068)
	var dot_rad: float = maxf(1.6, r * 0.017)
	var min_x: float = shadow_off.x - shadow_r
	var max_x: float = shadow_off.x + shadow_r
	var min_y: float = shadow_off.y - shadow_r
	var max_y: float = shadow_off.y + shadow_r
	var main_r_sq: float = pow(r + outer_black - 2.0, 2.0)
	var shadow_r_sq: float = shadow_r * shadow_r
	var y: float = min_y
	var row: int = 0
	while y <= max_y:
		var x: float = min_x + (step_px * 0.5 if row % 2 == 1 else 0.0)
		while x <= max_x:
			var pt := Vector2(x, y)
			if pt.length_squared() >= main_r_sq and (pt - shadow_off).length_squared() <= shadow_r_sq:
				draw_circle(pt, dot_rad, Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.72))
			x += step_px
		y += step_px
		row += 1
	draw_circle(shadow_off * 0.65, r + outer_black + 1.5, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.92))

	# 2. 外圈粗黑边 + 米白描边 + 内黑框
	draw_circle(Vector2.ZERO, r + outer_black, P5_BLACK)
	draw_circle(Vector2.ZERO, r + cream_rim, P5_CREAM)
	draw_circle(Vector2.ZERO, r + inner_black, P5_BLACK)

	# 3. 九格扇区填充（当前指向格高对比度亮起，未选中格压暗，一眼可读）
	var pointed_idx: int = pointer_sector() if spinning else active
	for i in 9:
		var a := i * TAU / 9 - PI / 2
		var poly := PackedVector2Array([Vector2.ZERO])
		for j in 13:
			poly.append(Vector2.from_angle(a - PI / 9 + j * (TAU / 9.0) / 12.0) * r)
		var is_hl: bool = (i == active) if not spinning else (i == pointed_idx)
		var fill_col: Color = COLORS[i].lightened(0.20) if is_hl else COLORS[i].darkened(0.42)
		draw_colored_polygon(poly, fill_col)
		if is_hl:
			# 选中格内沿粗米白高亮弧 + 边缘醒目红白指示块
			draw_arc(Vector2.ZERO, r - maxf(3.5, r * 0.036), a - PI / 9 + 0.035, a + PI / 9 - 0.035, 16, P5_CREAM, maxf(3.8, r * 0.044), true)
			var edge_l := Vector2.from_angle(a - PI / 9 + 0.035) * (r - 1.5)
			var edge_r := Vector2.from_angle(a + PI / 9 - 0.035) * (r - 1.5)
			draw_line(Vector2.ZERO, edge_l, P5_CREAM, maxf(2.2, r * 0.024), true)
			draw_line(Vector2.ZERO, edge_r, P5_CREAM, maxf(2.2, r * 0.024), true)

	# 4. 格子之间粗黑分隔线（绘制在扇区上方保持锐利）
	for i in 9:
		var edge_a := i * TAU / 9 - PI / 2 - PI / 9
		draw_line(Vector2.ZERO, Vector2.from_angle(edge_a) * (r + inner_black), P5_BLACK, div_w, true)

	# 5. 九形态贴纸（原贴纸自带米白+黑描边）
	for i in 9:
		var a := i * TAU / 9 - PI / 2
		var center := Vector2.from_angle(a) * r * 0.67
		var tex := _textures[i]
		var sz := Vector2(tex.get_size()) * minf(r * 0.35 / tex.get_width(), r * 0.41 / tex.get_height())
		draw_texture_rect(tex, Rect2(center - sz / 2, sz), false)

	# 6. 中心 P5 圆徽 + 指向扇区的锐利红白指针箭头 + 旋转指针奶蛙
	var hand_ang: float = angle + Tuning.NAILONG_POINTER_OFFSET
	var h_dir := Vector2.from_angle(hand_ang)
	var h_perp := Vector2(-h_dir.y, h_dir.x)
	var tip_outer := h_dir * (r * 0.46)
	var base_l := h_dir * (r * 0.24) - h_perp * (r * 0.105)
	var base_r := h_dir * (r * 0.24) + h_perp * (r * 0.105)
	draw_colored_polygon(PackedVector2Array([tip_outer + h_dir * 3.0, base_l - h_perp * 2.5, base_r + h_perp * 2.5]), P5_BLACK)
	draw_colored_polygon(PackedVector2Array([tip_outer, base_l, base_r]), P5_RED)
	draw_colored_polygon(PackedVector2Array([h_dir * (r * 0.42), h_dir * (r * 0.27) - h_perp * (r * 0.05), h_dir * (r * 0.27) + h_perp * (r * 0.05)]), P5_CREAM)

	draw_circle(Vector2.ZERO, r * 0.285, P5_BLACK)
	draw_circle(Vector2.ZERO, r * 0.255, P5_CREAM)
	draw_circle(Vector2.ZERO, r * 0.228, P5_BLACK)
	draw_circle(Vector2.ZERO, r * 0.175, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.72))
	draw_set_transform(Vector2.ZERO, angle)
	var psize := Vector2(_pointer.get_size()) * (r * 0.65 / _pointer.get_height())
	draw_texture_rect(_pointer, Rect2(-psize / 2, psize), false)
	draw_set_transform(Vector2.ZERO)

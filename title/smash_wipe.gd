class_name SmashWipe
extends CanvasLayer
## 整个屏幕像玻璃一样被砸碎，碎片飞走露出下一个画面。封面 → 漫画 → 进游戏都用它。

const FLY := 0.85

var _tex: Texture2D
var _cells: Array[Dictionary] = []
var _t: float = -1.0 # 小于 0：只裂开，还没飞
var _hold: float = 0.0
var _board: Control
var _note: String = ""


## hit 是砸中的点（视口坐标）；next 里换画面；note 是等加载时写的一行小字
static func go(tree: SceneTree, hit: Vector2, next: Callable, note: String = "") -> void:
	if DisplayServer.get_name() == "headless":
		next.call()
		return
	var w := SmashWipe.new()
	tree.root.add_child(w)
	w._run(hit, next, note)


func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS


func _run(hit: Vector2, next: Callable, note: String) -> void:
	await RenderingServer.frame_post_draw
	_tex = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	_note = note
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board.draw.connect(_paint)
	var size: Vector2 = get_viewport().get_visible_rect().size
	for poly: PackedVector2Array in crack(hit, size, 15, [0.0, 90.0, 220.0, 420.0, 760.0, 1700.0], int(hit.x) + 7):
		var c := center(poly)
		var d: Vector2 = (c - hit)
		var local := PackedVector2Array()
		var uv := PackedVector2Array()
		for p: Vector2 in poly:
			local.append(p - c)
			uv.append(p / size)
		_cells.append({"c": c, "p": local, "uv": uv, "v": d.normalized() * randf_range(420.0, 900.0) * (1.25 - minf(d.length() / 1300.0, 0.7)), "w": randf_range(-3.2, 3.2), "z": randf_range(0.2, 1.1), "d": minf(d.length() / 2600.0, 0.22)})
	SFX.play("glass_break", 4.0)
	SFX.play("sledge_slam", 1.0)
	_board.queue_redraw()
	await get_tree().create_timer(0.16, true, false, true).timeout
	next.call()
	# 等新画面真的站稳再让碎片飞（进游戏那一下要建整张地图，会停一会儿）
	for i: int in range(4):
		await get_tree().process_frame
	_note = ""
	_t = 0.0
	SFX.play("glass_break", 1.0)


func _process(delta: float) -> void:
	if _board == null:
		return
	if _t >= 0.0:
		_t += minf(delta, 1.0 / 30.0) / maxf(Engine.time_scale, 0.05)
		_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _t > FLY + 0.25:
			queue_free()
			return
	_board.queue_redraw()


func _paint() -> void:
	for c: Dictionary in _cells:
		var t: float = maxf(_t - float(c["d"]), 0.0)
		var k: float = clampf(t / FLY, 0.0, 1.0)
		var off: Vector2 = (c["v"] as Vector2) * t * (0.55 + 1.5 * t) + Vector2(0.0, 900.0 * t * t)
		if _t < 0.0:
			off = ((c["c"] as Vector2) - _board.size * 0.5) * 0.004
		_board.draw_set_transform((c["c"] as Vector2) + off, float(c["w"]) * t, Vector2.ONE * (1.0 + float(c["z"]) * t))
		_board.draw_colored_polygon(c["p"], Color(1, 1, 1, 1.0 - k * k), c["uv"], _tex)
		var ring: PackedVector2Array = (c["p"] as PackedVector2Array).duplicate()
		ring.append(ring[0])
		_board.draw_polyline(ring, Color(0.05, 0.03, 0.04, 1.0 - k), 5.0, true)
		_board.draw_polyline(ring, Color(1.0, 0.98, 0.92, 1.0 - k), 2.0, true)
	_board.draw_set_transform(Vector2.ZERO)
	if _note != "":
		var f: Font = P5Theme.heavy_font()
		var w: float = f.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var r := Rect2(_board.size - Vector2(w + 70.0, 74.0), Vector2(w + 44.0, 44.0))
		P5Theme.draw_box(_board, r, P5Theme.BLACK, 10.0, P5Theme.CREAM, 3.0, P5Theme.RED, Vector2(5, 5))
		_board.draw_string(f, r.position + Vector2(22.0, 31.0), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P5Theme.CREAM)


static func center(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p: Vector2 in poly:
		c += p
	return c / float(poly.size())


## 从 hit 往外裂成一块块多边形，裁在 size 里面
static func crack(hit: Vector2, size: Vector2, spokes: int, rings: Array, seed_v: int) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var frame := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var grid: Array = []
	for i: int in range(spokes):
		var a: float = TAU * (float(i) + rng.randf_range(-0.28, 0.28)) / float(spokes)
		var line: Array[Vector2] = []
		for r: float in rings:
			line.append(hit + Vector2.from_angle(a + (rng.randf_range(-0.09, 0.09) if r > 0.0 else 0.0)) * r * (rng.randf_range(0.82, 1.18) if r > 0.0 and r < 1500.0 else 1.0))
		grid.append(line)
	var out: Array[PackedVector2Array] = []
	for i: int in range(spokes):
		var l0: Array = grid[i]
		var l1: Array = grid[(i + 1) % spokes]
		for j: int in range(rings.size() - 1):
			var quad := PackedVector2Array([l0[j], l0[j + 1], l1[j + 1]])
			if float(rings[j]) > 0.0:
				quad.append(l1[j])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(quad, frame):
				if piece.size() >= 3:
					out.append(piece)
	return out

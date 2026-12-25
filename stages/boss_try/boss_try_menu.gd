extends Control
## 试打选单：左边挑 Boss，右边看每一招怎么躲，选从第几阶段开打。双击「试打老Boss.bat」进来。

const ROW_Y := 128.0
const TEXT_X := 440.0

var _pics: Array[Texture2D] = []
var _slide: Array[float] = []
var _hover: String = ""
var _t: float = 0.0
var _heavy: Font
var _going: bool = false
var COLS: int = 2 if BossTry.LIST.size() > 10 else 1 # 人多了排两列
var ROW_H: float = minf(72.0, 584.0 / ceilf(BossTry.LIST.size() / float(COLS)))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameSettings.ensure_loaded_and_applied(get_tree())
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	BossTry.active = false
	StageRun.stop()
	_heavy = P5Theme.heavy_font()
	for d: Dictionary in BossTry.LIST:
		_pics.append(load(String(d["pic"])) as Texture2D)
		_slide.append(0.0)
	for a: String in OS.get_cmdline_user_args(): # 自检用：--try=第几个[:阶段] 直接开打
		if a.begins_with("--try="):
			var p: PackedStringArray = a.trim_prefix("--try=").split(":")
			BossTry.pick = clampi(int(p[0]), 0, BossTry.LIST.size() - 1)
			BossTry.from_phase = int(p[1]) if p.size() > 1 else 1
			_start.call_deferred()
		elif a.begins_with("--try-show="):
			_show_shots(a.trim_prefix("--try-show="))


func _process(delta: float) -> void:
	_t += delta
	for i: int in range(_slide.size()):
		_slide[i] = move_toward(_slide[i], 1.0 if i == BossTry.pick else 0.0, delta * 7.0)
	queue_redraw()


# === 能点的地方 ===
func _spots() -> Dictionary: # 按 1280×720 排版，屏幕更大时整体居中
	var out: Dictionary = {}
	for i: int in range(BossTry.LIST.size()):
		out["boss%d" % i] = _row(i).grow_individual(4.0, 0.0, 4.0, 4.0)
	var x: float = TEXT_X
	for i: int in range((BossTry.cur()["phases"] as Array).size()):
		out["phase%d" % (i + 1)] = Rect2(x, 226.0, 138.0, 38.0)
		x += 150.0
	out["easy"] = Rect2(TEXT_X, 648.0, 196.0, 42.0)
	out["hero"] = Rect2(TEXT_X + 212.0, 648.0, 148.0, 42.0)
	out["solid"] = Rect2(TEXT_X + 376.0, 648.0, 150.0, 42.0)
	out["go"] = Rect2(1022.0, 632.0, 232.0, 64.0)
	return out


func _press(id: String) -> void:
	if id.begins_with("boss"):
		_choose(int(id.trim_prefix("boss")))
	elif id.begins_with("phase"):
		BossTry.from_phase = int(id.trim_prefix("phase"))
		SFX.play("item_popup", -4.0)
	elif id == "easy":
		BossTry.easy = not BossTry.easy
		SFX.play("item_popup", -4.0)
	elif id == "hero":
		BossTry.hero = not BossTry.hero
		SFX.play("item_popup", -4.0)
	elif id == "solid":
		BossTry.solid = not BossTry.solid
		SFX.play("item_popup", -4.0)
	elif id == "go":
		_start()


func _choose(i: int) -> void:
	var n: int = BossTry.LIST.size()
	BossTry.pick = (i + n) % n
	BossTry.from_phase = 1
	SFX.play("item_popup", -4.0)


func _start() -> void:
	if _going:
		return
	_going = true
	BossTry.active = true
	FX.reset_state()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_hover = ""
		for id: String in _spots():
			if (_spots()[id] as Rect2).has_point((e as InputEventMouse).position - _off()):
				_hover = id
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _hover != "":
		if _hover == "boss%d" % BossTry.pick and (e as InputEventMouseButton).double_click:
			_start()
		else:
			_press(_hover)
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	var k: InputEventKey = e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var n: int = (BossTry.cur()["phases"] as Array).size()
	match k.physical_keycode:
		KEY_UP, KEY_W: _choose(BossTry.pick - 1)
		KEY_DOWN, KEY_S: _choose(BossTry.pick + 1)
		KEY_LEFT, KEY_A: _press("phase%d" % maxi(1, BossTry.from_phase - 1))
		KEY_RIGHT, KEY_D: _press("phase%d" % mini(n, BossTry.from_phase + 1))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _start()
		KEY_ESCAPE: get_tree().quit()


# === 画面 ===
func _off() -> Vector2:
	return ((size - Vector2(1280.0, 720.0)) * 0.5).max(Vector2.ZERO)


func _text(at: Vector2, s: String, size_px: int, col: Color, width: float = -1.0) -> void:
	draw_string(_heavy, at, s, HORIZONTAL_ALIGNMENT_LEFT, width, size_px, col)


func _draw() -> void:
	var d: Dictionary = BossTry.cur()
	var col: Color = d["color"]
	draw_rect(Rect2(Vector2.ZERO, size), Color("#141114"))
	# 右边一大块 Boss 自己的颜色，压在人物后面
	draw_set_transform(_off())
	draw_colored_polygon(PackedVector2Array([Vector2(900, -315), Vector2(2000, -315), Vector2(2000, 1035), Vector2(1035, 1035)]), col.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(890, -315), Vector2(902, -315), Vector2(1037, 1035), Vector2(1025, 1035)]), P5Theme.CREAM)
	P5Theme.draw_halftone(self, Rect2(1090, 0, 190, 130), Color(0, 0, 0, 0.16), 12.0, 3.0)
	_draw_pic(col)
	_text(Vector2(40, 74), "试打 Boss", 46, P5Theme.WHITE)
	_text(Vector2(42, 104), "挑一个，看看怎么躲，再开打", 17, Color(P5Theme.CREAM, 0.75))
	for i: int in range(BossTry.LIST.size()):
		_draw_boss_row(i)
	_text(Vector2(TEXT_X, 82), String(d["kind"]).replace("课本", "课本 · "), 54, P5Theme.WHITE)
	_text(Vector2(TEXT_X + 2, 118), String(d["line"]), 20, P5Theme.CREAM)
	draw_multiline_string(_heavy, Vector2(TEXT_X + 2, 152), String(d["hit"]), HORIZONTAL_ALIGNMENT_LEFT, 486.0, 18, 2, Color("#ffc94a"))
	_draw_moves(d)
	_draw_buttons(d)


func _draw_pic(col: Color) -> void:
	var tex: Texture2D = _pics[BossTry.pick]
	if tex == null:
		return
	var s: Vector2 = tex.get_size()
	var k: float = minf(270.0 / s.x, 380.0 / s.y) * (1.0 + 0.012 * sin(_t * 2.4))
	var w: Vector2 = s * k
	var at := Vector2(1128.0 - w.x * 0.5 + (1.0 - _slide[BossTry.pick]) * 60.0, 560.0 - w.y)
	draw_texture_rect(tex, Rect2(at + Vector2(9, 9), w), false, Color(col.darkened(0.7), 0.85))
	draw_texture_rect(tex, Rect2(at, w), false)


## 第 i 个 Boss 的格子
func _row(i: int) -> Rect2:
	var per: int = ceili(BossTry.LIST.size() / float(COLS))
	var w: float = 320.0 if COLS == 1 else 184.0
	return Rect2(40.0 + (w + 10.0) * (i / per), ROW_Y + ROW_H * (i % per), w, ROW_H - 12.0)


func _draw_boss_row(i: int) -> void:
	var d: Dictionary = BossTry.LIST[i]
	var on: float = _slide[i]
	var r: Rect2 = _row(i)
	r.position.x += (16.0 if COLS == 1 else 5.0) * on
	var hot: bool = _hover == "boss%d" % i
	P5Theme.draw_box(self, r, Color("#2a2428").lerp(d["color"], on) if not hot or on > 0.5 else Color("#3d343a"), 14.0, P5Theme.BLACK, 3.0, Color(P5Theme.CREAM, on))
	var tex: Texture2D = _pics[i]
	if tex != null:
		var s: Vector2 = tex.get_size()
		var k: float = (ROW_H - 16.0) / maxf(s.x, s.y)
		draw_texture_rect(tex, Rect2(r.position + Vector2(46.0 if COLS == 1 else 34.0, (ROW_H - 12.0) * 0.5) - s * k * 0.5, s * k), false, Color.WHITE if on > 0.5 or hot else Color(0.8, 0.8, 0.8))
	_text(r.position + Vector2(88.0 if COLS == 1 else 66.0, (ROW_H - 12.0) * 0.5 + 8.0), String(d["kind"]), (27 if ROW_H > 64.0 else 24) if COLS == 1 else (24 if ROW_H > 50.0 else 21), P5Theme.WHITE if on > 0.5 or hot else Color(P5Theme.CREAM, 0.8))


func _draw_moves(d: Dictionary) -> void:
	var names: Array[String] = BossTry.phase_names(d)
	for i: int in range(names.size()):
		var r: Rect2 = _spots()["phase%d" % (i + 1)]
		var on: bool = BossTry.from_phase == i + 1
		P5Theme.draw_box(self, r, P5Theme.CREAM if on else Color("#332b30"), 8.0, P5Theme.BLACK, 2.0, Color(0, 0, 0, 0))
		_text(r.position + Vector2(24.0, 27.0), names[i], 19, P5Theme.INK if on else Color(P5Theme.CREAM, 0.8))
	var m: Dictionary = (d["phases"] as Array)[BossTry.from_phase - 1]
	var step: float = minf(36.0, 356.0 / maxf(float(m.size()), 1.0))
	var fs: int = 19 if step > 30.0 else 17
	var y: float = 298.0
	for id: String in m:
		var v: Array = m[id]
		draw_rect(Rect2(TEXT_X + 2.0, y - 13.0, 5.0, 16.0), d["color"].lightened(0.25))
		_text(Vector2(TEXT_X + 16.0, y), String(v[0]), fs, P5Theme.WHITE)
		_text(Vector2(TEXT_X + 176.0, y), String(v[1]), fs - 1, Color(P5Theme.CREAM, 0.88))
		y += step


func _draw_buttons(d: Dictionary) -> void:
	for it: Array in [["easy", "练习：自动回血", BossTry.easy], ["hero", "主角立体", BossTry.hero], ["solid", "Boss 立体", BossTry.solid]]:
		var r: Rect2 = _spots()[it[0]]
		var box := Rect2(r.position + Vector2(2.0, 9.0), Vector2(24.0, 24.0))
		draw_rect(box, P5Theme.CREAM if it[2] else Color("#332b30"))
		draw_rect(box, P5Theme.CREAM, false, 2.0)
		if it[2]:
			draw_polyline(PackedVector2Array([box.position + Vector2(5, 12), box.position + Vector2(10, 18), box.position + Vector2(20, 5)]), P5Theme.RED, 4.0)
		_text(r.position + Vector2(38.0, 29.0), it[1], 19, P5Theme.WHITE if _hover == it[0] else Color(P5Theme.CREAM, 0.9))
	var g: Rect2 = _spots()["go"]
	P5Theme.draw_box(self, g.grow(3.0 if _hover == "go" else 0.0), P5Theme.RED, 14.0, P5Theme.BLACK, 4.0, P5Theme.CREAM)
	var s: String = "开打" if BossTry.from_phase == 1 else "从%s开打" % BossTry.phase_names(d)[BossTry.from_phase - 1]
	var fs: int = 34 if BossTry.from_phase == 1 else 23
	draw_string(_heavy, Vector2(g.position.x, g.position.y + 32.0 + fs * 0.37), s, HORIZONTAL_ALIGNMENT_CENTER, g.size.x, fs, P5Theme.WHITE)


## 自检：每个 Boss、每个阶段各拍一张选单
func _show_shots(prefix: String) -> void:
	for i: int in range(BossTry.LIST.size()):
		_choose(i)
		for ph: int in range((BossTry.LIST[i]["phases"] as Array).size()):
			BossTry.from_phase = ph + 1
			await get_tree().create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%d%d.jpg" % [prefix, i, ph + 1], 0.9)
	get_tree().quit()

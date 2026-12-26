class_name TitleScreen
extends Control
## 封面 / 主菜单。背后是一片虚空（VoidWorld），飘着她的画和从画里掉出来的东西；标题在上，按钮居中。
## 带了测试参数启动时直接放行进游戏（跑图脚本、实测、各种 bat 都靠这个）。

const MAIN := "res://scenes/main.tscn"
const SELF := "res://title/title.tscn"
static var seen_file: String = "user://title.cfg"
const PASS_OK: Array[String] = ["--hero3d", "--boss3d", "--title", "--boss-log", "--fx-old"]
const BARE_TEST: Array[String] = ["--autoplay", "--shot", "--seed", "--fight", "--force-", "--fast-", "--all-weapons", "--give-fish", "--dodge-"]
const FRESH: Array = [
	{"id": "start", "text": "开始游戏", "fs": 44, "y": 408.0},
	{"id": "mode", "text": "其他模式", "fs": 25, "y": 501.0},
	{"id": "story", "text": "看剧情", "fs": 25, "y": 545.0},
	{"id": "set", "text": "设置", "fs": 25, "y": 589.0},
	{"id": "quit", "text": "退出", "fs": 25, "y": 633.0},
]
## 有存档时：最上面的大按钮换成「继续游戏」
const SAVED: Array = [
	{"id": "resume", "text": "继续游戏", "fs": 44, "y": 392.0},
	{"id": "start", "text": "新的一局", "fs": 25, "y": 505.0},
	{"id": "mode", "text": "其他模式", "fs": 25, "y": 546.0},
	{"id": "story", "text": "看剧情", "fs": 25, "y": 587.0},
	{"id": "set", "text": "设置", "fs": 25, "y": 628.0},
	{"id": "quit", "text": "退出", "fs": 25, "y": 669.0},
]
const CURSOR := true # 名字还没定，占位字后面跟一个闪烁的输入光标；定了改成 false
const DIVE_SEC := 0.55 # 按下开始后往光里扎的时间
const ROWS: Array = [["master", "总音量"], ["music", "音乐"], ["sfx", "音效"], ["full", "全屏"], ["keys", "按键"]]

static var stay: bool = false # 从游戏里点「回到封面」时置真，不放行

var ITEMS: Array = FRESH
var _save: Dictionary = {} # 上次没打完的那一局
var _tex: Dictionary = {}
var _void: VoidWorld
var _now: float = 0.0
var _sel: int = 0
var _anim: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _look: Vector2 = Vector2.ZERO
var _set_open: float = 0.0
var _set_on: bool = false
var _row: int = 0
var _drag: int = -1
var _busy: bool = false
var _mouse: bool = false
var _comic: StoryComic
var _chips: Array = [] # 左下角的小条：邮箱、更新日志。编号接在 ITEMS 后面，上下键也能选到
var _panel: Control # 打开着的信或更新日志
var _ui: Control
var _passing: bool = false
var _sure: bool = false # 已经答应丢掉旧的那一局
var _msaa: Viewport.MSAA = Viewport.MSAA_DISABLED


static func should_pass() -> bool:
	return not stay and is_test_run()


## 带着测试参数启动的：不停在封面，也不碰玩家的存档
static func is_test_run() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--title"):
		return false
	for a: String in args:
		if not PASS_OK.has(a):
			return true
	if args.is_empty():
		for a: String in OS.get_cmdline_args():
			for b: String in BARE_TEST:
				if a.begins_with(b):
					return true
	return DisplayServer.get_name() == "headless"


## 从游戏里回封面
static func back(tree: SceneTree) -> void:
	stay = true
	tree.paused = false
	FX.reset_state()
	StageRun.stop()
	tree.change_scene_to_file(SELF)


func _ready() -> void:
	if Keys.touch:
		get_tree().quit_on_go_back = false
	if should_pass():
		_passing = true
		visible = false
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	GameSettings.ensure_loaded_and_applied(get_tree())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for n: String in ["logo", "logo_bits"]:
		_tex[n] = load("res://title/art/%s.png" % n)
	_tex["github"] = load("res://title/art/github.svg")
	if not TitleNotes.MAIL.is_empty():
		_chips.append({"id": "mail", "text": "", "fs": 19})
	_chips.append({"id": "log", "text": "更新日志", "fs": 20})
	_chips.append({"id": "git", "text": "", "fs": 19})
	if is_test_run():
		GameIcon.now = maxi(GameIcon.now, 0) # 测试不碰玩家的存档
		GameIcon.flipped = GameIcon.won()
	else:
		GameIcon.start()
	if GameIcon.flipped: # 通关以后右下角多一张贴纸：处境对调了
		_chips.append({"id": "badge", "text": "", "fs": 19})
		_tex["badge"] = GameIcon.picture()
	_save = StageSave.read()
	if not _save.is_empty():
		ITEMS = SAVED
	_void = VoidWorld.new()
	add_child(_void)
	_ui = Control.new()
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.gui_input.connect(_on_gui)
	_ui.draw.connect(_paint)
	Music.play_world("title")
	_msaa = get_viewport().msaa_3d
	get_viewport().msaa_2d = Viewport.MSAA_4X # 斜边多，封面单独开抗锯齿
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if GameSettings.phone else Viewport.MSAA_4X
	ResourceLoader.load_threaded_request(MAIN)


## 手机返回键：开着设置或小窗就关掉它，都没开才退出
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _set_on or _panel != null or _comic != null:
			Keys.press_esc()
		elif not _busy and not _passing:
			get_tree().quit()


func _exit_tree() -> void:
	if not _passing:
		get_viewport().msaa_2d = Viewport.MSAA_DISABLED
		get_viewport().msaa_3d = _msaa


func _process(delta: float) -> void:
	if _passing:
		return
	delta = minf(delta, 0.05)
	_now += delta
	var vp: Vector2 = size
	var aim: Vector2 = ((get_local_mouse_position() - vp * 0.5) / vp).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) if _mouse else Vector2(sin(_now * 0.4), cos(_now * 0.3)) * 0.2
	_look = _look.lerp(aim, 1.0 - exp(-delta * 5.0))
	for i: int in range(_count()):
		_anim[i] = move_toward(_anim[i], 1.0 if i == _sel and not _set_on else 0.0, delta * 7.0)
	_set_open = move_toward(_set_open, 1.0 if _set_on else 0.0, delta * 6.0)
	_void.fear = _anim[0]
	_void.step(delta, _look)
	_ui.queue_redraw()


# ---------------------------------------------------------------- 画面

func _paint() -> void:
	_paint_logo()
	_paint_menu()
	_paint_chips()
	if _set_open > 0.0:
		_paint_settings(_ui.size)


func _mid() -> float:
	return _ui.size.x * 0.5


func _top() -> float:
	return (_ui.size.y - 720.0) * 0.5


func _paint_logo() -> void:
	var a: float = 1.0 - pow(1.0 - clampf(_now / 0.45, 0.0, 1.0), 3.0)
	var tex: Texture2D = _tex["logo"]
	var ratio: float = float(tex.get_width()) / tex.get_height()
	var w: float = (470.0 if ratio < 1.8 else 690.0) * (1.25 - 0.25 * a) # 两行的名字窄一点，一行的宽一点
	var sz := Vector2(w, w / ratio)
	var at := Vector2(_mid() + 8.0, _top() + 206.0 + sin(_now * 0.7) * 4.0) - sz * 0.5 + _look * 6.0
	_ui.draw_texture_rect(tex, Rect2(at, sz), false, Color(1, 1, 1, a))
	_ui.draw_texture_rect(_tex["logo_bits"], Rect2(at - _look * 16.0 + Vector2(sin(_now * 0.9) * 2.5, cos(_now * 1.1) * 4.0), sz), false, Color(1, 1, 1, a))
	if CURSOR and a >= 1.0 and fmod(_now, 1.06) < 0.6:
		var c := Rect2(at + Vector2(sz.x * 0.958, sz.y * 0.24), Vector2(9.0, sz.y * 0.56))
		P5Theme.draw_box(_ui, c.grow(4.0), P5Theme.CREAM, 5.0, P5Theme.INK, 4.0, P5Theme.RED, Vector2(-4, 6))


func _item_rect(i: int) -> Rect2:
	var fs: float = ITEMS[i]["fs"]
	var w: float = P5Theme.heavy_font().get_string_size(ITEMS[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x + fs * (2.2 if i == 0 else 1.7)
	return Rect2(_mid() - w * 0.5, _top() + float(ITEMS[i]["y"]), w, fs * 1.62)


func _paint_menu() -> void:
	var f: Font = P5Theme.heavy_font()
	for i: int in range(ITEMS.size()):
		var enter: float = clampf((_now - 0.35 - i * 0.08) / 0.25, 0.0, 1.0)
		if enter <= 0.0:
			continue
		var r := _item_rect(i)
		var fs: int = ITEMS[i]["fs"]
		var k: float = _anim[i]
		r.position.y += (1.0 - enter) * (1.0 - enter) * 26.0
		if i == 0:
			var pulse: float = 0.5 + 0.5 * sin(_now * 3.2)
			r = r.grow(3.0 * k)
			P5Theme.draw_box(_ui, r, P5Theme.RED.lerp(Color(1.0, 0.24, 0.28), k * 0.4 * pulse), 15.0, P5Theme.CREAM, 4.0, P5Theme.INK, Vector2(6, 7))
		elif k > 0.01:
			var w: float = r.size.x * k
			if w > 24.0:
				P5Theme.draw_box(_ui, Rect2(_mid() - w * 0.5, r.position.y, w, r.size.y), P5Theme.CREAM, 9.0, P5Theme.INK, 3.0, P5Theme.RED, Vector2(4, 5))
		var tw: float = f.get_string_size(ITEMS[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(_mid() - tw * 0.5, r.get_center().y + fs * 0.36)
		if i > 0 and k < 0.6:
			_ui.draw_string_outline(f, at, ITEMS[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(P5Theme.INK, 0.8 * enter))
		var col: Color = P5Theme.WHITE if i == 0 else P5Theme.CREAM.lerp(P5Theme.INK, k)
		_ui.draw_string(f, at, ITEMS[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, enter))
		if ITEMS[i]["id"] == "resume": # 上次打到哪了
			var s: String = StageSave.brief(_save)
			var sw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var sat := Vector2(_mid() - sw * 0.5, _top() + 494.0)
			_ui.draw_string_outline(f, sat, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, Color(P5Theme.INK, 0.8 * enter))
			_ui.draw_string(f, sat, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(P5Theme.CREAM, enter))


func _count() -> int:
	return ITEMS.size() + _chips.size()


func _chip_rect(j: int) -> Rect2:
	if _chips[j]["id"] == "badge":
		return Rect2(_ui.size - Vector2(176.0, 214.0), Vector2(140.0, 140.0))
	var x: float = 28.0
	for i: int in range(j + 1):
		var w: float = 54.0 # 只有图标没有字的（信封）就是一个小方块
		if _chips[i]["text"] != "":
			w = 84.0 + P5Theme.heavy_font().get_string_size(_chips[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, _chips[i]["fs"]).x
		if i == j:
			return Rect2(x, _ui.size.y - 66.0, w, 40.0)
		x += w + 26.0
	return Rect2()


## 左下角的邮箱、更新日志，右下角的版本号
func _paint_chips() -> void:
	var f: Font = P5Theme.heavy_font()
	for j: int in range(_chips.size()):
		var enter: float = clampf((_now - 0.75 - j * 0.1) / 0.25, 0.0, 1.0)
		if enter <= 0.0:
			continue
		var r := _chip_rect(j)
		var k: float = _anim[ITEMS.size() + j]
		if _chips[j]["id"] == "badge":
			_paint_badge(r, k, enter)
			continue
		r.position.x -= (1.0 - enter) * (1.0 - enter) * 60.0
		if _chips[j]["text"] != "":
			P5Theme.draw_box(_ui, r, Color(P5Theme.INK, 0.86).lerp(P5Theme.CREAM, k), 10.0, P5Theme.CREAM.lerp(P5Theme.INK, k), 2.5, P5Theme.RED, Vector2(4, 5) * k)
		P5Theme.draw_box(_ui, Rect2(r.position + Vector2(-2, -5), Vector2(58, 50)), P5Theme.RED.lerp(P5Theme.CREAM, k if _chips[j]["text"] == "" else 0.0), 12.0, P5Theme.CREAM.lerp(P5Theme.RED, k if _chips[j]["text"] == "" else 0.0), 3.0, Color(0, 0, 0, 0))
		if _chips[j]["id"] == "mail":
			if not (_panel is TitleLetter): # 信飞出去的时候，原位是空的
				_icon_mail(r.position + Vector2(12.0, 9.0 + 3.0 * k), k)
		elif _chips[j]["id"] == "git":
			_ui.draw_texture_rect(_tex["github"], Rect2(r.position + Vector2(10.0, 3.0 - 3.0 * k), Vector2(34.0, 34.0)), false, P5Theme.CREAM.lerp(P5Theme.INK, k))
		else:
			_icon_log(r.position + Vector2(17.0, 6.0), k)
		_ui.draw_string(f, r.position + Vector2(68.0, 27.0), _chips[j]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, _chips[j]["fs"], Color(P5Theme.CREAM.lerp(P5Theme.INK, k), enter))
	var a: float = clampf((_now - 0.95) / 0.3, 0.0, 1.0)
	var at := Vector2(0.0, _ui.size.y - 36.0)
	_ui.draw_string_outline(f, at, TitleNotes.VERSION, HORIZONTAL_ALIGNMENT_RIGHT, _ui.size.x - 30.0, 24, 8, Color(P5Theme.INK, 0.85 * a))
	_ui.draw_string(f, at, TitleNotes.VERSION, HORIZONTAL_ALIGNMENT_RIGHT, _ui.size.x - 30.0, 24, Color(P5Theme.CREAM, a))


## 通关贴纸：啪地贴上去；碰到它会抖
func _paint_badge(r: Rect2, k: float, enter: float) -> void:
	var pop: float = 1.0 + (1.0 - enter) * 0.6 + 0.08 * k
	_ui.draw_set_transform(r.get_center(), 0.09 + sin(_now * 26.0) * 0.045 * k + sin(_now * 0.8) * 0.02, Vector2.ONE * pop)
	_ui.draw_texture_rect(_tex["badge"], Rect2(-r.size * 0.5, r.size), false, Color(1, 1, 1, enter))
	_ui.draw_set_transform(Vector2.ZERO)


## 小信封，选中时打开一点、露出信纸
func _icon_mail(o: Vector2, k: float) -> void:
	var w := 31.0
	var h := 22.0
	var fold := PackedVector2Array([o, o + Vector2(w * 0.5, 13.0), o + Vector2(w, 0.0)])
	if k > 0.5:
		var flap := PackedVector2Array([o, o + Vector2(w * 0.5, lerpf(13.0, -10.0, k)), o + Vector2(w, 0.0)])
		_ui.draw_colored_polygon(flap, P5Theme.CREAM.darkened(0.16))
		_ui.draw_polyline(flap, P5Theme.INK, 2.5, true)
		var paper := Rect2(o + Vector2(5.0, -7.0 * k), Vector2(21.0, 20.0))
		_ui.draw_rect(paper, P5Theme.WHITE)
		_ui.draw_rect(paper, P5Theme.INK, false, 2.0)
		_ui.draw_rect(Rect2(o + Vector2(0.0, 5.0), Vector2(w, h - 5.0)), P5Theme.CREAM)
		_ui.draw_polyline(PackedVector2Array([o, o + Vector2(0.0, h), o + Vector2(w, h), o + Vector2(w, 0.0)]), P5Theme.INK, 2.5, true)
	else:
		_ui.draw_rect(Rect2(o, Vector2(w, h)), P5Theme.CREAM)
		_ui.draw_rect(Rect2(o, Vector2(w, h)), P5Theme.INK, false, 2.5)
	_ui.draw_polyline(fold, P5Theme.INK, 2.5, true)


## 小清单：两行打了勾，一行空着
func _icon_log(o: Vector2, k: float) -> void:
	_ui.draw_set_transform(o + Vector2(11.0, 14.0), 0.12 * k)
	_ui.draw_rect(Rect2(-11.0, -14.0, 22.0, 28.0), P5Theme.CREAM)
	_ui.draw_rect(Rect2(-11.0, -14.0, 22.0, 28.0), P5Theme.INK, false, 2.5)
	for i: int in range(3):
		var y: float = -7.0 + i * 7.0
		_ui.draw_line(Vector2(-1.0, y), Vector2(7.0, y), P5Theme.INK, 2.0)
		_ui.draw_rect(Rect2(-7.5, y - 2.0, 4.0, 4.0), P5Theme.RED if i < 2 else Color(0.6, 0.54, 0.46))
	_ui.draw_set_transform(Vector2.ZERO)


func _open_panel(p: Control) -> void:
	_panel = p
	add_child(p)
	p.connect("closed", func() -> void: _panel = null)


func _set_rect() -> Rect2:
	return Rect2(_ui.size.x * 0.5 - 250.0, _ui.size.y * 0.5 - 215.0, 500.0, 430.0)


func _row_rect(i: int) -> Rect2:
	var r := _set_rect()
	return Rect2(r.position.x + 40.0, r.position.y + 96.0 + i * 60.0, r.size.x - 80.0, 46.0)


func _bar_rect(i: int) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.position.x + 130.0, r.position.y + 15.0, 210.0, 16.0)


## 「开」「关」两个按钮，都在第 3 行
func _switch_rect(j: int) -> Rect2:
	return Rect2(_row_rect(3).position + Vector2(130.0 + j * 92.0, 5.0), Vector2(80.0, 36.0))


func _value(i: int) -> float:
	match i:
		0: return GameSettings.master_volume
		1: return GameSettings.music_volume
		2: return GameSettings.sfx_volume
	return 1.0 if (GameSettings.sharp if GameSettings.phone else GameSettings.fullscreen) else 0.0


func _set_value(i: int, v: float, done: bool) -> void:
	v = clampf(v, 0.0, 1.0)
	match i:
		0: GameSettings.set_master_volume(v, get_tree(), done)
		1: GameSettings.set_music_volume(v, get_tree(), done)
		2: GameSettings.set_sfx_volume(v, get_tree(), done)
		3:
			if GameSettings.phone:
				GameSettings.set_sharp(v > 0.5)
			else:
				GameSettings.set_fullscreen(v > 0.5)
	if done and i != 1:
		SFX.play("item_select", -4.0)


func _paint_settings(vp: Vector2) -> void:
	var f: Font = P5Theme.heavy_font()
	var a: float = _set_open
	_ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.03, 0.04, 0.5 * a))
	_ui.draw_set_transform(Vector2(0.0, (1.0 - a) * (1.0 - a) * 60.0))
	var r := _set_rect()
	P5Theme.draw_box(_ui, r, Color(0.09, 0.07, 0.08), 26.0, P5Theme.CREAM, 5.0, P5Theme.RED, Vector2(10, 10))
	P5Theme.draw_box(_ui, Rect2(r.position + Vector2(30.0, -22.0), Vector2(150.0, 62.0)), P5Theme.RED, 14.0, P5Theme.WHITE, 4.0, P5Theme.BLACK, Vector2(5, 5))
	_ui.draw_string(f, r.position + Vector2(66.0, 22.0), "设置", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, P5Theme.WHITE)
	for i: int in range(ROWS.size()):
		var row := _row_rect(i)
		if i == _row:
			P5Theme.draw_box(_ui, row, P5Theme.RED_DARK, 10.0, P5Theme.BLACK, 0.0, Color(0, 0, 0, 0))
		_ui.draw_string(f, row.position + Vector2(20.0, 32.0), ("清晰" if i == 3 and GameSettings.phone else ROWS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P5Theme.CREAM)
		var v: float = _value(i)
		if i < 3:
			var b := _bar_rect(i)
			_ui.draw_colored_polygon(P5Theme.slant(b, 5.0), Color(0.24, 0.20, 0.21))
			if v > 0.02:
				_ui.draw_colored_polygon(P5Theme.slant(Rect2(b.position, Vector2(maxf(b.size.x * v, 10.0), b.size.y)), 5.0), P5Theme.CREAM)
			P5Theme.draw_box(_ui, Rect2(b.position + Vector2(b.size.x * v - 8.0, -7.0), Vector2(18.0, 30.0)), P5Theme.WHITE, 6.0, P5Theme.BLACK, 3.0, Color(0, 0, 0, 0))
			_ui.draw_string(f, row.position + Vector2(350.0, 31.0), "%d" % int(round(v * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 60.0, 22, P5Theme.CREAM)
		elif i == 4:
			var kb := Rect2(row.position + Vector2(130.0, 5.0), Vector2(264.0, 36.0))
			P5Theme.draw_box(_ui, kb, P5Theme.CREAM if i == _row else Color(0.2, 0.17, 0.18), 8.0, P5Theme.BLACK, 3.0, Color(0, 0, 0, 0))
			_ui.draw_string(f, kb.position + Vector2(0.0, 25.0), "自己摆位置、调大小" if Keys.touch else "看每个键干什么、换键", HORIZONTAL_ALIGNMENT_CENTER, kb.size.x, 19, P5Theme.INK if i == _row else P5Theme.CREAM)
		else:
			for j: int in range(2):
				var on: bool = (v > 0.5) == (j == 0)
				var br := _switch_rect(j)
				P5Theme.draw_box(_ui, br, P5Theme.CREAM if on else Color(0.2, 0.17, 0.18), 8.0, P5Theme.BLACK, 3.0, Color(0, 0, 0, 0))
				_ui.draw_string(f, br.position + Vector2(0.0, 26.0), ["开", "关"][j], HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 22, P5Theme.INK if on else Color(0.62, 0.58, 0.56))
	_ui.draw_string(f, r.position + Vector2(0.0, r.size.y - 22.0), "点外面关闭" if Keys.touch else "点外面或按 Esc 关闭", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, Color(0.72, 0.67, 0.63))
	_ui.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 操作

func _on_gui(e: InputEvent) -> void:
	if _busy or _comic != null or _panel != null:
		return
	if e is InputEventMouseMotion:
		_mouse = true
	if _set_on:
		_settings_mouse(e)
		return
	if e is InputEventMouse:
		for i: int in range(_count()):
			var box: Rect2 = _item_rect(i).grow(4.0) if i < ITEMS.size() else _chip_rect(i - ITEMS.size()).grow(6.0)
			if box.has_point((e as InputEventMouse).position):
				_pick(i)
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					_press()
				return


func _settings_mouse(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if _drag >= 0:
			var b := _bar_rect(_drag)
			_set_value(_drag, (e.position.x - b.position.x) / b.size.x, false)
			return
		for i: int in range(ROWS.size()):
			if _row_rect(i).has_point(e.position):
				_row = i
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			if _drag >= 0:
				_set_value(_drag, _value(_drag), true)
			_drag = -1
			return
		if not _set_rect().grow(24.0).has_point(e.position):
			_close_settings()
			return
		for i: int in range(ROWS.size()):
			if not _row_rect(i).has_point(e.position):
				continue
			if i == 4:
				_drag = -1
				_open_panel(TouchEditor.new() if Keys.touch else KeysPanel.new()) # 手机没有键可换，改成摆按键
			elif i == 3:
				var on: Rect2 = _switch_rect(0).grow(5.0)
				var off: Rect2 = _switch_rect(1).grow(5.0)
				# 点「开」就是开、点「关」就是关；点在字上才来回切。以前点哪都是切，点亮着的「开」反而关了
				_set_value(3, 1.0 if on.has_point(e.position) else (0.0 if off.has_point(e.position) else 1.0 - _value(3)), true)
			elif _bar_rect(i).grow(16.0).has_point(e.position):
				_drag = i
				_set_value(i, (e.position.x - _bar_rect(i).position.x) / _bar_rect(i).size.x, false)


func _unhandled_key_input(e: InputEvent) -> void:
	if _passing or _busy or _comic != null or _panel != null or not (e is InputEventKey) or not e.pressed:
		return
	var k: int = e.physical_keycode
	if e.echo and not (k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]):
		return
	var up: bool = k in [KEY_UP, KEY_W]
	var down: bool = k in [KEY_DOWN, KEY_S]
	if _set_on:
		if k == KEY_ESCAPE:
			_close_settings()
		elif up or down:
			_row = wrapi(_row + (1 if down else -1), 0, ROWS.size())
		elif _row == 4:
			if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				_open_panel(TouchEditor.new() if Keys.touch else KeysPanel.new())
		elif k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			var d: float = 0.05 if k in [KEY_RIGHT, KEY_D] else -0.05
			_set_value(_row, _value(_row) + (d if _row < 3 else signf(-d)), true)
		elif _row in [3, 5] and k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_set_value(_row, 1.0 - _value(_row), true)
	elif up or down:
		_pick(wrapi(_sel + (1 if down else -1), 0, _count()))
	elif k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J]:
		_press()
	else:
		return
	get_viewport().set_input_as_handled()


func _pick(i: int) -> void:
	if i == _sel:
		return
	_sel = i
	SFX.play("card_flip", -10.0, 1.2)


func _close_settings() -> void:
	_set_on = false
	_drag = -1
	GameSettings.save_settings()
	SFX.play("card_flip", -8.0, 0.9)


func _press() -> void:
	var id: String = ITEMS[_sel]["id"] if _sel < ITEMS.size() else _chips[_sel - ITEMS.size()]["id"]
	if id == "start":
		StageRun.set_mode("story")
	_do(id)


func _do(id: String) -> void:
	match id:
		"mode":
			var p := ModePanel.new()
			_open_panel(p)
			p.go.connect(func(m: String, r: Dictionary) -> void:
				StageRun.set_mode(m, r)
				_do(m))
		"git":
			if TitleNotes.GITHUB.is_empty():
				_open_box("GitHub", "代码还没传上去，传好了这里就能点开。", "知道了", func() -> void: pass)
			else:
				_open_box("项目在 GitHub 上", TitleNotes.GITHUB.trim_prefix("https://"), "打开网页", func() -> void: OS.shell_open(TitleNotes.GITHUB))
		"resume":
			StageSave.apply(_save)
			_dive(_enter_game, "正在回到第 %d 幅画…" % (StageRun.index + 1))
		"start", "custom", "endless":
			if not _save.is_empty() and not _sure:
				var box := ConfirmBox.ask(self, "重新开一局？", "上次打到第 %d 幅，重开就接不上了。" % (int(_save["stage"]["index"]) + 1), "重新开始", "算了", func() -> void:
					_sure = true
					_do(id))
				_panel = box
				box.answered.connect(func(_y: bool) -> void: _panel = null)
				return
			StageRun.stop()
			if StageRun.knows("opened"):
				_dive(_open_first, "")
			else:
				_dive(_enter_game if _seen() else _open_comic.bind(true), "正在进入第一幅画…" if _seen() else "")
		"story":
			_dive(_open_comic.bind(false), "")
		"set":
			_set_on = true
			_row = 0
			SFX.play("item_select", -4.0)
		"quit":
			_busy = true
			get_tree().quit()
		"mail":
			var letter := TitleLetter.new()
			letter.from = _chip_rect(0).position + Vector2(27.0, 20.0)
			_open_panel(letter)
		"log":
			_open_panel(TitleLog.new())
		"badge":
			GameIcon.turn()
			_tex["badge"] = GameIcon.picture()
			SFX.play("item_select", -4.0)


func _open_box(head: String, line: String, yes: String, done: Callable) -> void:
	var box := ConfirmBox.ask(self, head, line, yes, "关闭", done)
	_panel = box
	box.answered.connect(func(_y: bool) -> void: _panel = null)


## 往虚空深处扎进去，然后画面碎开
func _dive(next: Callable, note: String) -> void:
	_busy = true
	SFX.play("whoosh", 0.0, 0.7)
	_void.rush(DIVE_SEC)
	await get_tree().create_timer(DIVE_SEC * 0.92, true, false, true).timeout
	SmashWipe.go(get_tree(), _ui.size * 0.5, next, note)


## 拆完过一幅的人，第一幅自己挑
func _open_first() -> void:
	_ui.visible = false
	var p := StageHud.PickPanel.new()
	p.head = "先拆哪一幅？"
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.setup(StageRun.make_first(), func(o: Dictionary) -> void:
		StageRun.first_pick = String(o["world"])
		StageRun.first_reward = String(o["reward"])
		SmashWipe.go(get_tree(), size * 0.5, _enter_game, "正在进入第一幅画…"))


func _open_comic(then_play: bool) -> void:
	_busy = false
	_void.calm()
	_void.hide_demon(true)
	_ui.visible = false
	_comic = StoryComic.new()
	add_child(_comic)
	Music.play_world("story")
	_comic.finished.connect(_comic_done.bind(then_play))


func _comic_done(then_play: bool) -> void:
	_mark_seen()
	if then_play:
		SmashWipe.go(get_tree(), size * Vector2(0.68, 0.5), _enter_game, "正在进入第一幅画…")
		return
	SmashWipe.go(get_tree(), size * 0.5, _close_comic)


func _close_comic() -> void:
	_busy = false
	_void.hide_demon(false)
	_comic.queue_free()
	_comic = null
	_ui.visible = true
	_now = 0.0
	Music.play_world("title")


func _enter_game() -> void:
	stay = false
	var packed: PackedScene = null
	if ResourceLoader.load_threaded_get_status(MAIN) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_IN_PROGRESS]:
		packed = ResourceLoader.load_threaded_get(MAIN) as PackedScene
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(MAIN)


static func _seen() -> bool:
	var c := ConfigFile.new()
	return c.load(seen_file) == OK and bool(c.get_value("story", "seen", false))


static func _mark_seen() -> void:
	var c := ConfigFile.new()
	c.load(seen_file)
	c.set_value("story", "seen", true)
	c.save(seen_file)

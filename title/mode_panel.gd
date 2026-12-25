class_name ModePanel
extends Control
## 封面上的「其他模式」：无尽、自定义。自定义调好的数会记住。

signal closed
signal go(mode: String, rules: Dictionary)

const BOX := Rect2(-350.0, -308.0, 700.0, 628.0)
const ROWS: Array = [
	{"id": "level", "name": "难度", "lo": 0, "hi": 3, "step": 1, "fmt": "%d"},
	{"id": "n", "name": "打几幅画", "lo": 1, "hi": StageRun.ENDLESS_N, "step": 1, "fmt": "%d 幅"},
	{"id": "hp", "name": "Boss 血量", "lo": 50, "hi": 500, "step": 25, "fmt": "%d%%"},
	{"id": "hp_up", "name": "血量每幅再涨", "lo": 0, "hi": 50, "step": 5, "fmt": "+%d%%"},
	{"id": "hurt", "name": "受到的伤害", "lo": 25, "hi": 500, "step": 25, "fmt": "%d%%"},
	{"id": "hurt_up", "name": "伤害每幅再涨", "lo": 0, "hi": 50, "step": 5, "fmt": "+%d%%"},
	{"id": "pace", "name": "Boss 出招快慢", "lo": 50, "hi": 200, "step": 25, "fmt": "%d%%"},
	{"id": "heal", "name": "回血效果", "lo": 0, "hi": 200, "step": 25, "fmt": "%d%%"},
	{"id": "police", "name": "警察数量", "lo": 50, "hi": 200, "step": 25, "fmt": "%d%%"},
	{"id": "gift", "name": "开局白送强化", "lo": 0, "hi": 5, "step": 1, "fmt": "%d 次"},
]
## 几档现成的难度；动了下面任何一项就变成「自己调」
const LEVELS: Array = [
	["轻松", {"hp": 75, "hp_up": 0, "hurt": 50, "hurt_up": 0, "pace": 75, "heal": 150, "police": 75, "gift": 2}],
	["普通", {"hp": 100, "hp_up": 0, "hurt": 100, "hurt_up": 0, "pace": 100, "heal": 100, "police": 100, "gift": 0}],
	["困难", {"hp": 150, "hp_up": 10, "hurt": 150, "hurt_up": 10, "pace": 125, "heal": 75, "police": 125, "gift": 0}],
	["噩梦", {"hp": 200, "hp_up": 20, "hurt": 200, "hurt_up": 20, "pace": 150, "heal": 50, "police": 150, "gift": 0}],
]
const TABS: Array = [["endless", "无尽"], ["custom", "自定义"]]

var tab: int = 0
var vals: Dictionary = StageRun.RULES.duplicate()
var _row: int = 0 # 0 是上面两个页签，最后一行是「开始」
var _t: float = 0.0
var _body: Font
var _best: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_body = P5Theme._var(P5Theme._SANS_FILE, 650)
	_best = StageRun.best_endless()
	var c := ConfigFile.new()
	if c.load(TitleScreen.seen_file) == OK:
		for r: Dictionary in ROWS.slice(1):
			vals[r["id"]] = clampi(int(c.get_value("custom", r["id"], vals[r["id"]])), r["lo"], r["hi"])
	SFX.play("card_flip", -4.0, 0.9)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	queue_redraw()


func _last() -> int:
	return ROWS.size() + 1 if tab == 1 else 1


func _tab_rect(i: int) -> Rect2:
	return Rect2(BOX.position.x + 200.0 + i * 156.0, BOX.position.y + 34.0, 140.0, 44.0)


func _row_rect(i: int) -> Rect2:
	return Rect2(BOX.position.x + 50.0, BOX.position.y + 90.0 + i * 43.0, BOX.size.x - 100.0, 39.0)


## 每行右边的减号、加号
func _step_rect(i: int, plus: bool) -> Rect2:
	var r := _row_rect(i)
	return Rect2(r.end.x - (52.0 if plus else 246.0), r.position.y + 3.0, 40.0, 33.0)


func _go_rect() -> Rect2:
	return Rect2(-120.0, BOX.end.y - 94.0, 240.0, 52.0)


func _draw() -> void:
	var a: float = 1.0 - pow(1.0 - clampf(_t / 0.18, 0.0, 1.0), 3.0)
	var f: Font = P5Theme.heavy_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.05, 0.6 * a))
	draw_set_transform(size * 0.5 + Vector2(0.0, (1.0 - a) * 50.0))
	P5Theme.draw_box(self, BOX, Color(0.09, 0.07, 0.08), 24.0, P5Theme.CREAM, 5.0, P5Theme.RED, Vector2(10, 10))
	P5Theme.draw_box(self, Rect2(BOX.position + Vector2(28.0, -24.0), Vector2(150.0, 62.0)), P5Theme.RED, 14.0, P5Theme.WHITE, 4.0, P5Theme.BLACK, Vector2(5, 5))
	draw_string(f, BOX.position + Vector2(28.0, 20.0), "模式", HORIZONTAL_ALIGNMENT_CENTER, 150.0, 36, P5Theme.WHITE)
	for i: int in range(2):
		var r := _tab_rect(i)
		P5Theme.draw_box(self, r, P5Theme.CREAM if i == tab else Color(0.2, 0.17, 0.18), 9.0, P5Theme.RED if _row == 0 and i == tab else P5Theme.BLACK, 3.0, Color(0, 0, 0, 0))
		draw_string(f, r.position + Vector2(0.0, 31.0), TABS[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, P5Theme.INK if i == tab else Color(0.68, 0.63, 0.6))
	if tab == 0:
		var lines: Array = ["一幅接一幅拆下去，没有终点。", "越往后 Boss 越硬、打人越疼。", "每五幅，会碰上一次压轴的画。"]
		for i: int in range(lines.size()):
			draw_string(_body, Vector2(BOX.position.x, -98.0 + i * 40.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 23, P5Theme.CREAM)
		draw_string(f, Vector2(BOX.position.x, 72.0), "最远到过第 %d 幅" % _best if _best > 0 else "还没有纪录", HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 32, Color("#ffd23f"))
	else:
		for i: int in range(ROWS.size()):
			var r := _row_rect(i)
			var d: Dictionary = ROWS[i]
			if _row == i + 1:
				P5Theme.draw_box(self, r, P5Theme.RED_DARK, 10.0, P5Theme.BLACK, 0.0, Color(0, 0, 0, 0))
			draw_string(f, r.position + Vector2(24.0, 28.0), d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, P5Theme.CREAM)
			for plus: bool in [false, true]:
				var s := _step_rect(i, plus)
				var can: bool = _next(i, 1 if plus else -1) != _now_of(i)
				P5Theme.draw_box(self, s, P5Theme.CREAM if can else Color(0.2, 0.17, 0.18), 7.0, P5Theme.BLACK, 3.0, Color(0, 0, 0, 0))
				var m: Vector2 = s.get_center()
				var ink: Color = P5Theme.INK if can else Color(0.45, 0.41, 0.4)
				draw_line(m - Vector2(8, 0), m + Vector2(8, 0), ink, 4.0)
				if plus:
					draw_line(m - Vector2(0, 8), m + Vector2(0, 8), ink, 4.0)
			var x: float = _step_rect(i, false).end.x
			draw_string(f, Vector2(x, r.position.y + 28.0), _show_of(i), HORIZONTAL_ALIGNMENT_CENTER, _step_rect(i, true).position.x - x, 23, Color("#ffd23f") if i == 0 else P5Theme.WHITE)
	var g := _go_rect()
	var hot: bool = _row == _last()
	P5Theme.draw_box(self, g.grow(3.0 if hot else 0.0), P5Theme.RED, 14.0, P5Theme.CREAM if hot else Color(0.55, 0.5, 0.48), 4.0, P5Theme.BLACK, Vector2(5, 5))
	draw_string(f, g.position + Vector2(0.0, 37.0), "开始", HORIZONTAL_ALIGNMENT_CENTER, g.size.x, 31, P5Theme.WHITE)
	draw_string(_body, Vector2(BOX.position.x, BOX.end.y - 18.0), "点外面或按 Esc 关闭", HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 16, Color(0.72, 0.67, 0.63))
	draw_set_transform(Vector2.ZERO)


func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = (e as InputEventMouse).position - size * 0.5
	var click: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _t > 0.25
	for i: int in range(2):
		if _tab_rect(i).has_point(at) and click:
			_row = 0
			_set_tab(i)
			return
	if tab == 1:
		for i: int in range(ROWS.size()):
			if _row_rect(i).has_point(at):
				_row = i + 1
				for plus: bool in [false, true]:
					if click and _step_rect(i, plus).grow(4.0).has_point(at):
						_step(i, 1 if plus else -1)
				return
	if _go_rect().has_point(at):
		_row = _last()
		if click:
			_start()
	elif click and not BOX.grow(20.0).has_point(at):
		_close()


func _input(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not e.pressed:
		return
	var k: int = (e as InputEventKey).physical_keycode
	if e.echo and not k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		return
	match k:
		KEY_UP, KEY_W:
			_row = wrapi(_row - 1, 0, _last() + 1)
		KEY_DOWN, KEY_S:
			_row = wrapi(_row + 1, 0, _last() + 1)
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			var d: int = 1 if k in [KEY_RIGHT, KEY_D] else -1
			if _row == 0:
				_set_tab(wrapi(tab + d, 0, 2))
			elif _row <= ROWS.size() and tab == 1:
				_step(_row - 1, d)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _t > 0.25:
				if _row == _last():
					_start()
				else:
					_row = _last()
		KEY_ESCAPE:
			_close()


func _set_tab(i: int) -> void:
	if i != tab:
		tab = i
		SFX.play("card_flip", -8.0, 1.1)


func _step(i: int, d: int) -> void:
	var v: int = _next(i, d)
	if v == _now_of(i):
		return
	if i == 0:
		vals.merge(LEVELS[v][1], true)
	else:
		vals[ROWS[i]["id"]] = v
	SFX.play("card_flip", -10.0, 1.3)


## 现在正好是哪一档，都对不上就是 -1
func _level() -> int:
	for l: int in range(LEVELS.size()):
		if (LEVELS[l][1] as Dictionary).keys().all(func(k: String) -> bool: return int(vals[k]) == int(LEVELS[l][1][k])):
			return l
	return -1


func _now_of(i: int) -> int:
	return _level() if i == 0 else int(vals[ROWS[i]["id"]])


func _next(i: int, d: int) -> int:
	var r: Dictionary = ROWS[i]
	if i == 0 and _level() < 0: # 自己调过以后，按一下先回到普通
		return 1
	return clampi(_now_of(i) + d * int(r["step"]), r["lo"], r["hi"])


func _show_of(i: int) -> String:
	var v: int = _now_of(i)
	if i == 0:
		return "自己调" if v < 0 else String(LEVELS[v][0])
	if ROWS[i]["id"] == "n" and v >= StageRun.ENDLESS_N:
		return "不封顶"
	return String(ROWS[i]["fmt"]) % v


func _remember() -> void:
	var c := ConfigFile.new()
	c.load(TitleScreen.seen_file)
	for k: String in vals:
		c.set_value("custom", k, vals[k])
	c.save(TitleScreen.seen_file)


func _start() -> void:
	if is_queued_for_deletion():
		return
	_remember()
	SFX.play("item_select", -4.0)
	closed.emit()
	queue_free()
	go.emit(TABS[tab][0], vals.duplicate())


func _close() -> void:
	if is_queued_for_deletion():
		return
	_remember()
	SFX.play("card_flip", -8.0, 0.9)
	closed.emit()
	queue_free()

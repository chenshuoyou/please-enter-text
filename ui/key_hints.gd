class_name KeyHints
extends Control
## 新手按键提示：只在第一局开头露一小会儿，用过哪个哪个就收走，到点全收，以后不再出来（别长期挡画面）。
## 忘了怎么按：暂停菜单底下一直有一排（pinned）。顺带画「按住重开」的进度条。

const ITEMS: Array = [["walk", "走路"], ["attack", "砸"], ["dash", "冲刺"], ["throw", "扔炸弹"], ["drop", "脚下放雷"], ["esc", "看全部按键"]]
const LIFE := 15.0 # 到点就收，不赖在画面上
const CAP_H := 32.0

var hold: float = 0.0 # 按住重开的进度 0～1
var quiet: bool = false # Boss 战、弹窗时先藏起来
var pinned: bool = false # 摆在暂停菜单里的那一排：全部列出来，一直在
var _left: Array = [] # 还没用过的：{id, text, gone}
var _t: float = 0.0
var _a: float = 0.0
var _body: Font


static func known() -> bool:
	var c := ConfigFile.new()
	return c.load(TitleScreen.seen_file) == OK and bool(c.get_value("story", "keys_known", false))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body = P5Theme.heavy_font()


## 摆进暂停菜单：常用的全列出来
func pin() -> void:
	pinned = true
	for it: Array in ITEMS.slice(0, 5) + [["skill1", "招式一"], ["skill2", "招式二"], ["car", "上车"]]:
		_left.append({"id": it[0], "text": it[1], "gone": 0.0})


func begin() -> void:
	for it: Array in ITEMS:
		_left.append({"id": it[0], "text": it[1], "gone": 0.0})


func _used(id: String) -> bool:
	match id:
		"walk": return Keys.down("up") or Keys.down("down") or Keys.down("left") or Keys.down("right")
		"esc": return Input.is_physical_key_pressed(KEY_ESCAPE)
	return Keys.down(id)


func _process(delta: float) -> void:
	if pinned:
		_a = 1.0
		if is_visible_in_tree():
			queue_redraw()
		return
	if not _left.is_empty():
		var off: bool = quiet or get_tree().paused # 选牌、暂停时让开
		if not off:
			_t += delta
		_a = move_toward(_a, 0.0 if off or _t < 3.4 or _t > LIFE else 1.0, delta * 4.0) # 等标题卡收了再出来
		if _t > 3.6 and not quiet:
			for d: Dictionary in _left:
				if float(d["gone"]) > 0.0 or (_used(d["id"]) and (not off or d["id"] == "esc")):
					d["gone"] = float(d["gone"]) + delta * 2.2
			_left = _left.filter(func(d: Dictionary) -> bool: return float(d["gone"]) < 1.0)
			if _left.is_empty():
				_remember()
		if _t > LIFE + 1.0:
			_left.clear()
			_remember()
	queue_redraw()


## 看过一次就算，下一局不再出来
func _remember() -> void:
	if TitleScreen.is_test_run():
		return
	var c := ConfigFile.new()
	c.load(TitleScreen.seen_file)
	c.set_value("story", "keys_known", true)
	c.save(TitleScreen.seen_file)


func _name(id: String) -> String:
	return Keys.walk() if id == "walk" else "Esc" if id == "esc" else Keys.text(id)


func _draw() -> void:
	if hold > 0.0:
		_draw_hold()
	if _left.is_empty() or _a <= 0.0:
		return
	var w: Array[float] = []
	var sum: float = 0.0
	for d: Dictionary in _left:
		var k: float = 1.0 - smoothstep(0.45, 1.0, float(d["gone"]))
		var one: float = (_cap_w(_name(d["id"])) + 8.0 + _body.get_string_size(d["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 22.0) * k
		w.append(one)
		sum += one
	# 缩小一圈放在冲刺条上面：贴底边会压住道具图标
	var k: float = 1.0 if pinned else 0.76
	var x: float = 522.0 / k
	var y: float = (size.y - 130.0) / k
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	if pinned:
		x = (size.x - sum + 22.0) * 0.5
		y = (size.y - CAP_H - 4.0) * 0.5
	for i: int in range(_left.size()):
		var g: float = float(_left[i]["gone"])
		var a: float = _a * (1.0 - smoothstep(0.35, 0.8, g))
		var s: String = _name(_left[i]["id"])
		var cw: float = _cap_w(s)
		var press: float = 3.0 if g > 0.0 else 0.0
		P5Theme.draw_box(self, Rect2(x, y + 4.0, cw, CAP_H), Color(0.42, 0.34, 0.30, a), 3.0, Color(P5Theme.BLACK, a), 2.5, Color(0, 0, 0, 0))
		P5Theme.draw_box(self, Rect2(x, y + press, cw, CAP_H), Color(P5Theme.CREAM.lerp(Color(1.0, 0.82, 0.25), minf(g * 5.0, 1.0)), a), 3.0, Color(P5Theme.BLACK, a), 2.5, Color(0, 0, 0, 0))
		draw_string(_body, Vector2(x, y + press + 22.5), s, HORIZONTAL_ALIGNMENT_CENTER, cw, 17, Color(P5Theme.INK, a))
		var at := Vector2(x + cw + 8.0, y + 23.0)
		draw_string_outline(_body, at, _left[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, Color(P5Theme.BLACK, a))
		draw_string(_body, at, _left[i]["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(P5Theme.WHITE, a))
		x += w[i]


func _cap_w(s: String) -> float:
	return maxf(CAP_H, _body.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 16.0)


func _draw_hold() -> void:
	var r := Rect2(size.x * 0.5 - 150.0, size.y * 0.66, 300.0, 44.0)
	P5Theme.draw_box(self, r, Color(0.09, 0.07, 0.08, 0.95), 9.0, P5Theme.CREAM, 3.0, P5Theme.BLACK, Vector2(4, 4))
	var w: float = (r.size.x - 12.0) * clampf(hold, 0.0, 1.0)
	if w > 14.0:
		draw_colored_polygon(P5Theme.slant(Rect2(r.position + Vector2(6.0, 6.0), Vector2(w, r.size.y - 12.0)), 7.0), P5Theme.RED)
	draw_string(_body, r.position + Vector2(0.0, 30.0), "按住 %s，重开一局" % Keys.text("restart"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, P5Theme.WHITE)

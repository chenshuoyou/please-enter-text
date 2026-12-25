class_name TouchLayout
## 手机按键的摆法：每个按键默认在哪、多大，玩家挪过的记在 now 里，跟设置存在同一个文件。
## 位置都从屏幕右下角往回量（摇杆和默认摆法在不同长度的手机上才不会跑偏）。

# 编号, 离右边, 离下边, 半径, 按键上的字, 摆按键时叫什么
const BTNS: Array = [
	["attack", 138.0, 196.0, 76.0, "砸", "攻击"], ["dash", 282.0, 92.0, 56.0, "冲", "冲刺"], ["throw", 296.0, 222.0, 48.0, "扔弹", "扔炸弹"], ["drop", 398.0, 74.0, 42.0, "放雷", "放地雷"],
	["skill1", 226.0, 336.0, 50.0, "", "招式一"], ["skill2", 96.0, 350.0, 50.0, "", "招式二"], ["car", 412.0, 178.0, 46.0, "上车", "上车"], ["box", 412.0, 292.0, 42.0, "开箱", "开箱"],
]
const STICK := 92.0 # 摇杆半径
const PAUSE := 28.0
const SMALL := 0.6
const BIG := 1.6

static var now: Dictionary = {} # 编号 -> Vector3(离右边, 离下边, 大小倍数)


static func ids() -> Array[String]:
	var a: Array[String] = ["stick", "pause"]
	for b: Array in BTNS:
		a.append(b[0])
	return a


static func row(id: String) -> Array:
	for b: Array in BTNS:
		if b[0] == id:
			return b
	return []


static func title(id: String) -> String:
	return "摇杆" if id == "stick" else ("暂停" if id == "pause" else str(row(id)[5]))


static func _def(id: String, vp: Vector2) -> Vector2:
	if id == "stick":
		return Vector2(176.0, vp.y - 306.0)
	if id == "pause":
		return Vector2(vp.x - 44.0, 212.0)
	var b: Array = row(id)
	return vp - Vector2(b[1], b[2])


static func zoom(id: String) -> float:
	return (now[id] as Vector3).z if now.has(id) else 1.0


static func radius(id: String) -> float:
	var r: float = STICK if id == "stick" else (PAUSE if id == "pause" else float(row(id)[3]))
	return r * zoom(id)


static func spot(id: String, vp: Vector2) -> Vector2:
	if not now.has(id):
		return _def(id, vp)
	var v: Vector3 = now[id]
	return _inside(vp - Vector2(v.x, v.y), radius(id), vp)


## 整个圈都留在屏幕里，不然拖出去就再也按不到了
static func _inside(p: Vector2, r: float, vp: Vector2) -> Vector2:
	return p.clamp(Vector2(r, r), (vp - Vector2(r, r)).max(Vector2(r, r)))


static func put(id: String, p: Vector2, vp: Vector2) -> void:
	var q: Vector2 = vp - _inside(p, radius(id), vp)
	now[id] = Vector3(q.x, q.y, zoom(id))


static func grow(id: String, by: float, vp: Vector2) -> void:
	var p: Vector2 = spot(id, vp)
	var q: Vector2 = vp - p
	now[id] = Vector3(q.x, q.y, clampf(snappedf(zoom(id) + by, 0.1), SMALL, BIG))
	put(id, p, vp)


static func reset() -> void:
	now.clear()


static func store(cfg: ConfigFile) -> void:
	for id: String in now:
		cfg.set_value("touch", id, now[id])


static func fetch(cfg: ConfigFile) -> void:
	now.clear()
	for id: String in ids():
		var v: Variant = cfg.get_value("touch", id, null)
		if v is Vector3 and (v as Vector3).is_finite(): # 文件被改坏的那个按键就回默认
			now[id] = Vector3(v.x, v.y, clampf(v.z, SMALL, BIG))


# ---------------------------------------------------------------- 画法，局内和摆按键的页面共用

static func disc(c: CanvasItem, o: Vector2, r: float, fill: Color) -> void:
	c.draw_circle(o + Vector2(4.0, 5.0), r, Color(P5Theme.BLACK, 0.35))
	c.draw_circle(o, r, Color(P5Theme.CREAM, 0.95))
	c.draw_circle(o, r - 4.0, Color(fill, 0.92))


static func draw_stick(c: CanvasItem, at: Vector2, knob: Vector2, r: float, live: bool) -> void:
	var k: float = r / STICK
	c.draw_circle(at, r, Color(P5Theme.BLACK, 0.30 if live else 0.20))
	c.draw_arc(at, r, 0.0, TAU, 48, Color(P5Theme.CREAM, 0.75 if live else 0.40), 4.0, true)
	for q: int in range(4): # 四个方向的小尖角
		var dv := Vector2.UP.rotated(q * PI * 0.5)
		var sd := dv.orthogonal() * 9.0 * k
		c.draw_colored_polygon(PackedVector2Array([at + dv * 82.0 * k, at + dv * 68.0 * k + sd, at + dv * 68.0 * k - sd]), Color(P5Theme.CREAM, 0.55))
	c.draw_circle(at + knob, 40.0 * k, Color(P5Theme.BLACK, 0.85))
	c.draw_circle(at + knob, 34.0 * k, Color(P5Theme.RED, 0.95 if live else 0.70))


static func draw_pause(c: CanvasItem, o: Vector2, r: float) -> void:
	var k: float = r / PAUSE
	c.draw_circle(o, r, Color(P5Theme.BLACK, 0.72))
	c.draw_arc(o, r, 0.0, TAU, 32, Color(P5Theme.CREAM, 0.85), 3.0, true)
	for sx: float in [-8.0, 3.0]:
		c.draw_rect(Rect2(o + Vector2(sx, -10.0) * k, Vector2(5.0, 20.0) * k), P5Theme.CREAM)


static func word(c: CanvasItem, s: String, o: Vector2, fs: int, col: Color) -> void:
	var f: Font = P5Theme.heavy_font()
	var w: Vector2 = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	c.draw_string(f, o + Vector2(-w.x * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

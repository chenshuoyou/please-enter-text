class_name CardPickPanel
extends Control
## 三选一的塔罗卡界面：命运牌、自选塔罗都用它。暂停时也能跑。
## 每张卡：{roman, name, nick, art: Texture2D, rows: [[标签, 文字, 标签底色], …]}

const CARD := Vector2(254.0, 526.0)
const GAP: float = 46.0
const TOP: float = 112.0
const PAPER := Color("#f3e7cc")
const INK := Color("#201a17")
const RED := Color("#a8272b")
const GREEN := Color("#2f6b46")

var _cards: Array[Dictionary] = []
var _title: String = ""
var _sub: String = ""
var _skip: String = ""
var _done: Callable
var _t: float = 0.0
var _want: int = -99 # 手机上点早了先记着，能选了就选它
var _hover: int = -1
var _chosen: int = -99
var _ct: float = 0.0
var _lift: Array[float] = []


## skip 为空就没有「不拿」按钮；done 收到选中的下标，不拿是 -1
func setup(title: String, sub: String, cards: Array[Dictionary], skip: String, done: Callable) -> void:
	_title = title
	_sub = sub
	_cards = cards
	_skip = skip
	_done = done
	for i: int in range(cards.size() + 1):
		_lift.append(0.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"no_skin")


func get_cards() -> Array[Dictionary]:
	return _cards


func _rect(i: int) -> Rect2:
	var n: int = _cards.size()
	var total: float = CARD.x * n + GAP * (n - 1)
	return Rect2(Vector2(size.x * 0.5 - total * 0.5 + i * (CARD.x + GAP), TOP), CARD)


func _skip_rect() -> Rect2:
	return Rect2(size.x * 0.5 - 170.0, TOP + CARD.y + 22.0, 340.0, 40.0)


func pick(i: int) -> void:
	if _chosen == -99 and _t < 0.7 and _t > 0.25 and Keys.touch and i < _cards.size():
		_want = i
	if _chosen != -99 or _t < 0.7 or i < -1 or i >= _cards.size() or (i == -1 and _skip.is_empty()):
		return
	_chosen = i
	_ct = 0.0
	SFX.play("card_gold" if i >= 0 else "item_select", 0.0)


func _hit(p: Vector2) -> int:
	for i: int in range(_cards.size()):
		if _rect(i).grow(8.0).has_point(p):
			return i
	return _cards.size() if not _skip.is_empty() and _skip_rect().grow(6.0).has_point(p) else -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h: int = _hit((e as InputEventMouseMotion).position)
		if h != _hover and h >= 0 and _chosen == -99:
			SFX.play("item_popup", -14.0, 1.5)
		_hover = h
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var h2: int = _hit((e as InputEventMouseButton).position)
		if h2 >= 0:
			pick(h2 if h2 < _cards.size() else -1)
		accept_event()


func _unhandled_key_input(e: InputEvent) -> void:
	var k: InputEventKey = e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode >= KEY_1 and k.physical_keycode < KEY_1 + _cards.size():
		pick(k.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_1 + _cards.size():
		pick(-1)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.1) # 按真实时间走：打完 Boss 那会儿是慢动作，跟着变慢的话，牌摆好了也点不动
	var before: float = _t
	_t += delta
	if _want != -99 and _t >= 0.7:
		var w: int = _want
		_want = -99
		pick(w)
	for i: int in range(_cards.size()):
		var flip_at: float = 0.32 + 0.13 * i
		if before < flip_at and _t >= flip_at:
			SFX.play("card_flip", -4.0, 1.0 + 0.08 * i)
	for i: int in range(_lift.size()):
		_lift[i] = move_toward(_lift[i], 1.0 if i == _hover and _chosen == -99 else 0.0, delta * 7.0)
	if _chosen != -99:
		_ct += delta
		if _ct > (0.85 if _chosen >= 0 else 0.35):
			set_process(false)
			_done.call(_chosen)
			return
	queue_redraw()


func _draw() -> void:
	var f: Font = P5Theme.heavy_font()
	var a: float = clampf(_t / 0.25, 0.0, 1.0)
	if _chosen != -99:
		a *= clampf((0.85 - _ct) / 0.25, 0.0, 1.0) if _chosen >= 0 else clampf((0.35 - _ct) / 0.3, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.05, 0.88 * a))
	# 斜着的红标题条
	var inn: float = 1.0 - pow(1.0 - clampf(_t / 0.28, 0.0, 1.0), 3.0)
	var off: float = (1.0 - inn) * -size.x
	draw_colored_polygon(PackedVector2Array([Vector2(off, 26.0), Vector2(size.x + off, 6.0), Vector2(size.x + off, 74.0), Vector2(off, 96.0)]), Color(P5Theme.RED, a))
	draw_line(Vector2(off, 100.0), Vector2(size.x + off, 78.0), Color(P5Theme.CREAM, a), 3.0)
	_center(f, _title, Vector2(size.x * 0.5 + off, 48.0), 38, Color(P5Theme.WHITE, a), Color(P5Theme.BLACK, a), 12)
	_center(f, _sub, Vector2(size.x * 0.5 + off, 80.0), 16, Color(P5Theme.CREAM, a), Color(P5Theme.BLACK, a), 6)
	for i: int in range(_cards.size()):
		_draw_card(i)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _skip.is_empty():
		var r: Rect2 = _skip_rect()
		var h: float = _lift[_cards.size()]
		var born: float = clampf((_t - 0.7) / 0.2, 0.0, 1.0) * a
		draw_colored_polygon(P5Theme.slant(r.grow(3.0), 10.0), Color(P5Theme.CREAM, born))
		draw_colored_polygon(P5Theme.slant(r, 10.0), Color(P5Theme.BLACK.lerp(P5Theme.RED, h), born))
		_center(f, "%d  %s" % [_cards.size() + 1, _skip], r.get_center(), 18, Color(P5Theme.WHITE, born))


func _draw_card(i: int) -> void:
	var c: Dictionary = _cards[i]
	var r: Rect2 = _rect(i)
	var fly: float = clampf((_t - 0.06 * i) / 0.3, 0.0, 1.0)
	fly = 1.0 - pow(1.0 - fly, 3.0)
	var flip: float = clampf((_t - 0.32 - 0.13 * i) / 0.26, 0.0, 1.0)
	var sx: float = absf(cos(flip * PI))
	var center: Vector2 = r.get_center() + Vector2(0.0, (1.0 - fly) * 620.0 - 14.0 * _lift[i])
	var rot: float = (1.0 - fly) * 0.35 * float(i - 1) + 0.012 * sin(_t * 1.7 + i * 2.0)
	var sc: float = 1.0 + 0.035 * _lift[i]
	var alpha: float = 1.0
	if _chosen != -99:
		if _chosen == i:
			sc += 0.09 * sin(clampf(_ct / 0.3, 0.0, 1.0) * PI * 0.5)
			center.y -= 700.0 * pow(clampf((_ct - 0.5) / 0.35, 0.0, 1.0), 2.0)
		else:
			# 没选的往下掉
			center.y += 760.0 * pow(clampf(_ct / 0.45, 0.0, 1.0), 2.0)
			rot += (0.5 if i % 2 == 0 else -0.5) * _ct
	draw_set_transform(center, rot, Vector2(maxf(sx, 0.02) * sc, sc))
	var b := Rect2(-CARD * 0.5, CARD)
	draw_rect(Rect2(b.position + Vector2(9.0, 11.0), b.size), Color(0.0, 0.0, 0.0, 0.45 * alpha))
	if flip < 0.5:
		draw_rect(b, TarotFaceDrawer.BACK_RED)
		draw_texture_rect(TarotFaceDrawer.BACK_TEX, Rect2(b.position + Vector2(6.0, (CARD.y - 363.0) * 0.5), Vector2(CARD.x - 12.0, 363.0)), false)
		draw_rect(b.grow(-4.0), PAPER, false, 3.0)
		return
	draw_rect(b, PAPER)
	draw_rect(b, INK, false, 4.0)
	draw_rect(b.grow(-6.0), RED.lerp(Color("#d9a63c"), _lift[i]), false, 3.0 + 1.5 * _lift[i])
	var serif: Font = TarotFaceDrawer.serif()
	var y: float = b.position.y
	_center(serif, String(c["roman"]), Vector2(0.0, y + 25.0), 21, INK)
	var art := Rect2(-104.0, y + 40.0, 208.0, 304.0)
	draw_texture_rect(c["art"] as Texture2D, art, false)
	draw_rect(art, INK, false, 2.5)
	_center(serif, String(c["name"]), Vector2(0.0, y + 366.0), 29, INK)
	_center(P5Theme.heavy_font(), String(c["nick"]), Vector2(0.0, y + 390.0), 15, RED)
	var ty: float = y + 404.0
	var f: Font = P5Theme.heavy_font()
	# 字尽量大，装不下再缩
	var w: float = CARD.x - 58.0
	var fs: int = 17
	while fs > 12:
		var total: float = 0.0
		for row: Array in c["rows"]:
			total += maxf(f.get_multiline_string_size(String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, w, fs).y, 20.0) + 5.0
		if ty + total <= b.end.y - 10.0:
			break
		fs -= 1
	for row: Array in c["rows"]:
		var h: float = f.get_multiline_string_size(String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
		draw_rect(Rect2(b.position.x + 14.0, ty + 1.0, 22.0, 20.0), row[2] as Color)
		_center(f, String(row[0]), Vector2(b.position.x + 25.0, ty + 11.0), 14, PAPER)
		draw_multiline_string(f, Vector2(b.position.x + 42.0, ty + 11.0 + fs * 0.36), String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, w, fs, 5, INK)
		ty += maxf(h, 20.0) + 5.0
	if _chosen == i:
		draw_rect(b, Color(1.0, 0.97, 0.85, maxf(0.0, 0.8 - _ct * 4.0)))


func _center(f: Font, s: String, at: Vector2, fs: int, col: Color, ol: Color = Color.TRANSPARENT, ow: int = 0) -> void:
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var p := at + Vector2(-w * 0.5, float(fs) * 0.36)
	if ow > 0:
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, ow, ol)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)


# === 两种卡面 ===

static func fate_card(id: String) -> Dictionary:
	var d: Dictionary = FateDefs.get_def(id)
	return {"id": id, "roman": d["roman"], "name": d["name"], "nick": "「%s」" % d["nick"], "art": load(String(d["art"])),
		"rows": [["得", d["good"], GREEN], ["失", d["bad"], RED]]}


static func arcana_card(id: int, gain: int) -> Dictionary:
	var b: BuildState = RunState.build
	var d: Dictionary = ArcanaDefs.get_arcana_def(id)
	var now: int = b.get_arcana_points(id)
	var t0: int = ArcanaDefs.points_to_tier(now)
	var t1: int = ArcanaDefs.points_to_tier(now + gain)
	var pi: int = ArcanaDefs.pair_of(id)
	var pair: Array = ArcanaDefs.PAIRS[pi]
	var mate: int = ArcanaDefs.partner_of(id)
	var state: String
	if b.has_duo(pi):
		state = "已合体"
	elif b.get_arcana_points(mate) <= 0:
		state = "还没有"
	else:
		state = "有了，%d 点" % b.get_arcana_points(mate)
	return {"id": id, "roman": d["roman"], "name": d["name"],
		"nick": "%d → %d 点%s" % [now, now + gain, "　升到%s阶！" % ArcanaDefs.TIER_ROMAN[t1] if t1 > t0 else ""],
		"art": load(String(d["art"])),
		"rows": [["效", ArcanaDefs.get_tier_text(id, maxi(t1, 1)), INK], ["搭", "%s（%s）→ %s：%s" % [ArcanaDefs.get_arcana_def(mate)["name"], state, pair[2], pair[3]], Color("#9a6b16")]]}

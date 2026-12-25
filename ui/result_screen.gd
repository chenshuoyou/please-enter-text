class_name ResultScreen
extends CanvasLayer
## 单局结算。整张板子按 1280×720 画好，再按窗口等比缩放：东西再多也只会叠牌、写「+N」，不会撑出屏幕。
## 左边：头像、这局的钱、几项战绩；右边：武器、招式、塔罗牌、道具；上边：五幅画走到哪了。

const LOCK_SEC: float = 0.9 # 刚倒下时手还按着空格，先别接

var _board: Board
var _back: ColorRect


func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_back = ColorRect.new()
	_back.color = Color(0.05, 0.035, 0.045, 0.955)
	_back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board = Board.new()
	_board.size = Board.SIZE
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	_back.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _board.hot((e as InputEventMouseButton).global_position):
			_restart())


func show_summary(summary: Dictionary) -> void:
	_board.fill(summary)
	visible = true
	_fit()


func _process(_delta: float) -> void:
	if visible:
		_fit()


func _fit() -> void:
	var vp: Vector2 = _back.get_viewport_rect().size
	var k: float = minf(vp.x / Board.SIZE.x, vp.y / Board.SIZE.y)
	_board.scale = Vector2(k, k)
	_board.position = (vp - Board.SIZE * k) * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_restart()


func _restart() -> void:
	if _board.t < LOCK_SEC:
		return
	get_tree().paused = false
	FX.reset_state()
	get_tree().reload_current_scene()


class Board extends Control:
	const SIZE := Vector2(1280.0, 720.0)
	const BUTTON := Rect2(884.0, 624.0, 360.0, 66.0)
	const GOLD := Color("#ffcf4a")
	const PANEL := Color(0.105, 0.09, 0.10)

	var t: float = 0.0
	var d: Dictionary = {}
	var won: bool = false
	var stage: bool = false
	var title: String = ""
	var sub: String = ""
	var boss_name: String = ""
	var boss_left: float = -1.0
	var weapons: Array = [] # [编号, 等级, 进化]
	var skills: Array = []  # [编号, 等级]
	var cards: Array = []   # [编号, 张数]
	var card_total: int = 0
	var fates: Array = []
	var items: Array = []   # [编号, 件数]
	var item_total: int = 0
	var tiles: Array = []
	var _font: Font
	var _face: Texture2D

	func fill(s: Dictionary) -> void:
		d = s
		t = 0.0
		_font = P5Theme.heavy_font()
		stage = bool(s.get("stage_mode", false))
		won = bool(s.get("stage_won", false)) or bool(s.get("graduated", false))
		_face = load("res://ui/portrait/chiyu_%s.png" % ("smug" if won else "dizzy")) as Texture2D
		_words(s)
		_build()
		var sec: int = maxi(0, int(float(s.get("elapsed", 0.0))))
		tiles = [
			["撑了", "%d:%02d" % [sec / 60, sec % 60], P5Theme.WHITE],
			["最高通缉", "Lv.%d" % int(s.get("max_wanted_level", 1)), GOLD],
			["打倒警察", "%d" % int(s.get("total_kills", 0)), P5Theme.WHITE],
			["拆掉房子", "%d 栋" % int(s.get("buildings_collapsed", 0)), P5Theme.WHITE],
			["砸碎东西", "%d 件" % int(s.get("items_broken", 0)), P5Theme.WHITE],
			["完美闪避", "%d 次" % int(s.get("perfect_dodges", 0)), Color("#7fe6ea")],
		]
		queue_redraw()

	func _words(s: Dictionary) -> void:
		sub = ""
		if stage:
			title = ("通关！五幅画全拆了" if StageRun.total() == 5 else "通关！%d 幅画全拆了" % StageRun.total()) if won else "倒在第 %d 幅画" % (int(s.get("stage_index", 0)) + 1)
			sub = String(s.get("stage_name", ""))
			if StageRun.mode == "endless":
				sub = "新纪录！" if StageFlow.new_best else "最远到过第 %d 幅" % maxi(StageRun.best_endless(), int(s.get("stage_index", 0)) + 1)
		elif int(s.get("credits_earned", 0)) > 0 and not bool(s.get("killed_by_textbook", false)):
			title = "课本修业结算"
			sub = "本局 %d 学分" % int(s.get("credits_earned", 0))
		else:
			title = "被捕结算"
		if bool(s.get("graduated", false)):
			sub = "恭喜毕业！损失奖励翻倍"
		elif bool(s.get("killed_by_textbook", false)):
			sub = "书还没读完，下局多一次复活"
		elif bool(s.get("killed_by_maodie", false)) and not stage:
			sub = "被应激者耄耋哈死了"
		boss_name = ""
		boss_left = -1.0
		if won or not is_inside_tree():
			return
		for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
			var hp: Variant = b.get("hp")
			var top: Variant = b.get("max_hp")
			if hp != null and top != null and int(top) > 0 and int(hp) > 0 and float(hp) / float(top) > boss_left:
				boss_left = clampf(float(hp) / float(top), 0.0, 1.0)
				var nm: Variant = b.get("kind")
				boss_name = String(nm) if nm is String or nm is StringName else ""
		if boss_left >= 0.0 and boss_name == "":
			boss_name = "耄耋" if bool(s.get("killed_by_maodie", false)) else "Boss"

	func _build() -> void:
		weapons.clear(); skills.clear(); cards.clear(); fates.clear(); items.clear()
		card_total = 0
		item_total = 0
		var b: BuildState = RunState.build
		if b == null:
			return
		for w: Dictionary in b.get_weapons():
			weapons.append([String(w["id"]), int(w["level"]), bool(w["evolved"])])
		for id: String in b.skill_slots:
			if id != "":
				skills.append([id, int(b.skill_levels.get(id, 1))])
		var n: Dictionary = {}
		for rec: Dictionary in b.opened_cards:
			var a: int = int(rec["arcana_id"])
			n[a] = int(n.get(a, 0)) + 1
			card_total += 1
		for a: Variant in n:
			cards.append([int(a), int(n[a])])
		cards.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
		fates = b.fates.duplicate()
		var m: Dictionary = {}
		for id: String in b.acquired_items: # 同一件只占一格，角上写件数
			m[id] = int(m.get(id, 0)) + 1
		for id: String in m:
			items.append([id, int(m[id])])
		item_total = b.acquired_items.size()

	func hot(at: Vector2 = Vector2.INF) -> bool: # 点的时候传点的位置（全屏坐标），手机上“鼠标位置”不一定是这根手指
		return BUTTON.grow(8.0).has_point(get_global_transform().affine_inverse() * at if at.is_finite() else get_local_mouse_position())

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
		queue_redraw()

	## 从 a 秒开始、用 dur 秒弹进来
	func _in(a: float, dur: float = 0.32) -> float:
		var x: float = clampf((t - a) / dur, 0.0, 1.0) - 1.0
		return 1.0 + 2.2 * x * x * x + 1.2 * x * x

	func _say(s: String, pos: Vector2, fs: int, col: Color, align: int = 0, max_w: float = 0.0, outline: int = 0) -> float:
		var w: float = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
		if max_w > 0.0 and w > max_w: # 太长就缩小字号，不换行也不出格
			fs = maxi(9, int(float(fs) * max_w / w))
			w = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
		pos.x -= w * (0.5 if align == 1 else (1.0 if align == 2 else 0.0))
		if outline > 0:
			draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, outline, P5Theme.BLACK)
		draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
		return w

	func _draw() -> void:
		if d.is_empty():
			return
		_draw_ground()
		_draw_title()
		if stage:
			_draw_road()
		_draw_left()
		_draw_right()
		_draw_bottom()

	func _draw_ground() -> void:
		# 斜着劈过去的一刀红，压在最底下
		var k: float = clampf(t / 0.28, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		var x: float = lerpf(-900.0, 0.0, k)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 400.0, -400.0), Vector2(x + 560.0, -400.0), Vector2(x + 250.0, 1120.0), Vector2(x - 400.0, 1120.0)]), P5Theme.RED_DARK)
		draw_colored_polygon(PackedVector2Array([Vector2(x + 578.0, -400.0), Vector2(x + 596.0, -400.0), Vector2(x + 286.0, 1120.0), Vector2(x + 268.0, 1120.0)]), P5Theme.RED)

	func _draw_title() -> void:
		var e: float = _in(0.06)
		draw_set_transform(Vector2(lerpf(-760.0, 0.0, e), 0.0))
		var w: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 50).x
		P5Theme.draw_box(self, Rect2(34.0, 26.0, w + 70.0, 74.0), Color("#c98a12") if won else P5Theme.RED, 16.0, P5Theme.BLACK, 4.0, P5Theme.CREAM, Vector2(6.0, 6.0))
		_say(title, Vector2(70.0, 81.0), 50, P5Theme.WHITE, 0, 0.0, 8)
		if sub != "":
			var sw: float = minf(_font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22).x, 250.0)
			P5Theme.draw_box(self, Rect2(w + 90.0, 60.0, sw + 40.0, 38.0), P5Theme.CREAM, 8.0, P5Theme.BLACK, 3.0, Color.TRANSPARENT)
			_say(sub, Vector2(w + 110.0, 87.0), 22, P5Theme.INK, 0, 250.0)
		draw_set_transform(Vector2.ZERO)

	func _draw_road() -> void:
		# 五个小画框：拆掉的打钩，倒下的那幅打叉，后面的还是问号
		var at: int = int(d.get("stage_index", 0))
		var from: int = maxi(0, at - 4) # 幅数多的时候只摆最近五幅
		for slot: int in range(5 if StageRun.total() == 0 else mini(5, StageRun.total())):
			var i: int = from + slot
			var e: float = _in(0.25 + 0.07 * float(slot))
			if e <= 0.01:
				continue
			var c := Vector2(858.0 + 88.0 * float(slot), 62.0)
			draw_set_transform(c, -0.05 + 0.03 * float(i % 3), Vector2(e, e))
			var known: bool = i < StageRun.visited.size()
			var def: Dictionary = WorldDefs.get_def(StageRun.visited[i]) if known else {}
			var done: bool = known and (i < at or won)
			draw_rect(Rect2(-37.0, -28.0, 74.0, 56.0), P5Theme.BLACK)
			draw_rect(Rect2(-35.0, -26.0, 70.0, 52.0), GOLD if done else (P5Theme.RED if known else Color(0.30, 0.27, 0.28)))
			draw_rect(Rect2(-30.0, -21.0, 60.0, 42.0), (def["bg"] as Color).darkened(0.12) if known else Color(0.13, 0.115, 0.12))
			if known:
				_say(String(def["name"]), Vector2(0.0, 6.0), 15, P5Theme.WHITE, 1, 56.0, 5)
				var m := Vector2(27.0, 17.0)
				draw_circle(m, 11.0, P5Theme.BLACK)
				if done:
					draw_polyline(PackedVector2Array([m + Vector2(-5.5, 0.0), m + Vector2(-1.5, 4.5), m + Vector2(6.0, -4.5)]), GOLD, 3.5)
				else:
					draw_line(m + Vector2(-4.5, -4.5), m + Vector2(4.5, 4.5), Color("#ff4a4a"), 3.5)
					draw_line(m + Vector2(4.5, -4.5), m + Vector2(-4.5, 4.5), Color("#ff4a4a"), 3.5)
			else:
				_say("?", Vector2(0.0, 10.0), 28, Color(0.42, 0.38, 0.39), 1)
			draw_set_transform(Vector2.ZERO)

	func _draw_left() -> void:
		# 头像
		var e: float = _in(0.16)
		draw_set_transform(Vector2(lerpf(-420.0, 0.0, e), 0.0))
		var f := Rect2(36.0, 132.0, 262.0, 262.0)
		P5Theme.draw_box(self, f, P5Theme.CREAM, 22.0, P5Theme.BLACK, 5.0, P5Theme.RED, Vector2(8.0, 8.0))
		P5Theme.draw_halftone(self, Rect2(f.position + Vector2(24.0, 12.0), f.size - Vector2(48.0, 24.0)), Color(0.78, 0.06, 0.15, 0.16), 11.0, 3.2)
		draw_texture_rect(_face, Rect2(f.position + Vector2(12.0, 26.0), Vector2(238.0, 224.8)), false)
		draw_set_transform(Vector2.ZERO)
		# 钱
		e = _in(0.30)
		draw_set_transform(Vector2(lerpf(-300.0, 0.0, e), 0.0), 0.0, Vector2.ONE)
		var a: float = clampf((t - 0.3) / 0.2, 0.0, 1.0)
		var k: float = 1.0 - pow(1.0 - clampf((t - 0.4) / 0.9, 0.0, 1.0), 3.0)
		var x: float = 326.0
		_say("造成损失", Vector2(x, 160.0), 20, Color(P5Theme.CREAM, a))
		_say(RunState.format_money(roundi(float(d.get("cash_on_hand", 0)) * k)), Vector2(x, 212.0), 48, Color(GOLD, a), 0, 288.0, 8)
		_say("存进存款 %s（%d%%）" % [RunState.format_money(int(d.get("kept_cash", 0))), roundi(float(d.get("caught_keep_ratio", 0.5)) * 100.0)], Vector2(x, 246.0), 18, Color(P5Theme.WHITE, a), 0, 288.0)
		_say("累计存款 %s" % RunState.format_money(int(d.get("banked_total", 0))), Vector2(x, 272.0), 18, Color(P5Theme.WHITE, a * 0.72), 0, 288.0)
		# 差多少就赢了
		if boss_left >= 0.0:
			var bar := Rect2(x, 334.0, 286.0, 24.0)
			_say("%s 还剩 %d%% 的血" % [boss_name.replace("课本", "课本·"), ceili(boss_left * 100.0)], Vector2(x, 322.0), 20, Color(P5Theme.WHITE, a), 0, 288.0)
			P5Theme.draw_box(self, bar, Color(0.16, 0.13, 0.14), 8.0, P5Theme.BLACK, 3.0, Color.TRANSPARENT)
			var w: float = maxf((bar.size.x - 6.0) * boss_left * k, 10.0)
			draw_colored_polygon(P5Theme.slant(Rect2(bar.position + Vector2(3.0, 3.0), Vector2(w, 18.0)), 6.0), P5Theme.RED)
			_say("就差一点！" if boss_left < 0.15 else ("快打赢了" if boss_left < 0.4 else ("过半了" if boss_left <= 0.5 else "再来一次")), Vector2(x, 386.0), 18, Color(P5Theme.CREAM, a))
		elif not (d.get("stage_bosses", []) as Array).is_empty():
			_say("打倒了", Vector2(x, 322.0), 20, Color(P5Theme.CREAM, a))
			var l: Array = d["stage_bosses"]
			_say("、".join(PackedStringArray(l.slice(maxi(0, l.size() - 3)))).replace("课本", "课本·"), Vector2(x, 352.0), 22, Color(P5Theme.WHITE, a), 0, 288.0)
			if l.size() > 3:
				_say("等 %d 个 Boss" % l.size(), Vector2(x, 380.0), 18, Color(P5Theme.WHITE, a * 0.8))
		draw_set_transform(Vector2.ZERO)
		# 六格战绩
		for i: int in range(tiles.size()):
			e = _in(0.45 + 0.05 * float(i))
			if e <= 0.01:
				continue
			var r := Rect2(-90.0, -40.0, 180.0, 80.0)
			draw_set_transform(Vector2(132.0 + 194.0 * float(i % 3), 466.0 + 92.0 * float(i / 3)), 0.0, Vector2(e, e))
			P5Theme.draw_box(self, r, PANEL, 10.0, P5Theme.BLACK, 3.0, Color(P5Theme.RED, 0.9), Vector2(3.0, 4.0))
			_say(String(tiles[i][0]), Vector2(-70.0, -14.0), 16, Color(P5Theme.CREAM, 0.8))
			_say(String(tiles[i][1]), Vector2(0.0, 24.0), 31, tiles[i][2], 1, 156.0)
			draw_set_transform(Vector2.ZERO)

	func _head(s: String, n: String, p: Vector2) -> void:
		draw_colored_polygon(P5Theme.slant(Rect2(p, Vector2(8.0, 22.0)), 3.0), P5Theme.RED)
		var w: float = _say(s, p + Vector2(18.0, 18.0), 20, P5Theme.WHITE)
		_say(n, p + Vector2(28.0 + w, 18.0), 16, Color(P5Theme.CREAM, 0.7))

	func _draw_right() -> void:
		var e: float = _in(0.34)
		draw_set_transform(Vector2(lerpf(680.0, 0.0, e), 0.0))
		var box := Rect2(650.0, 128.0, 594.0, 474.0)
		P5Theme.draw_box(self, box, PANEL, 18.0, P5Theme.BLACK, 5.0, P5Theme.CREAM, Vector2(6.0, 7.0))
		var x0: float = 680.0
		var wide: float = 536.0
		# 武器和招式同一排
		_head("武器", "%d 件" % weapons.size(), Vector2(x0, 146.0))
		var step: float = minf(68.0, 360.0 / maxf(float(weapons.size()), 1.0))
		for i: int in range(weapons.size()):
			var r := Rect2(x0 + step * float(i), 176.0, 60.0, 60.0)
			var evo: bool = weapons[i][2]
			P5Theme.draw_box(self, r, Color("#4a3410") if evo else Color(0.20, 0.17, 0.18), 6.0, GOLD if evo else P5Theme.CREAM, 2.0, Color.TRANSPARENT)
			var tex: Texture2D = P5Kit.weapon_icon(String(weapons[i][0]))
			if tex != null:
				draw_texture_rect(tex, r.grow(-7.0), false)
			else:
				WeaponDefs.draw_weapon_icon(self, String(weapons[i][0]), r.grow(-7.0), evo)
			_say("进化" if evo else "Lv.%d" % int(weapons[i][1]), Vector2(r.get_center().x, r.end.y + 7.0), 15, GOLD if evo else P5Theme.WHITE, 1, 0.0, 5)
		var sx: float = x0 + 378.0
		_head("招式", "", Vector2(sx, 146.0))
		var sstep: float = minf(56.0, 160.0 / maxf(float(skills.size()), 1.0))
		for i: int in range(skills.size()):
			var c := Vector2(sx + 25.0 + sstep * float(i), 206.0)
			draw_circle(c, 26.0, P5Theme.CREAM)
			draw_circle(c, 24.0, Color(0.20, 0.17, 0.18))
			if not _tex.has(skills[i][0]):
				_tex[skills[i][0]] = SkillDefs.get_icon(String(skills[i][0]))
			var ic: Texture2D = _tex[skills[i][0]]
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(20.0, 20.0), Vector2(40.0, 40.0)), false)
			_say("Lv.%d" % int(skills[i][1]), c + Vector2(0.0, 37.0), 15, P5Theme.WHITE, 1, 0.0, 5)
		if skills.is_empty():
			_say("没带招式", Vector2(sx, 212.0), 16, Color(P5Theme.WHITE, 0.4))
		# 塔罗牌：同一张只放一次，角上写张数
		_head("塔罗牌", "翻开 %d 张" % card_total, Vector2(x0, 268.0))
		var all: int = cards.size() + fates.size()
		if all == 0:
			_say("一张都没翻开", Vector2(x0, 340.0), 16, Color(P5Theme.WHITE, 0.4))
		var ch := Vector2(64.0, 93.5)
		var cs: float = minf(ch.x + 10.0, (wide - ch.x) / maxf(float(all - 1), 1.0))
		for i: int in range(all):
			var pop: float = _in(0.6 + 0.04 * float(i), 0.25)
			if pop <= 0.01:
				continue
			var p := Vector2(x0 + cs * float(i), 298.0 + 14.0 * (1.0 - pop))
			var fate: bool = i >= cards.size()
			var tx: Texture2D = _pic(String(FateDefs.get_def(String(fates[i - cards.size()]))["art"])) if fate else ArcanaDefs.get_thumb(int(cards[i][0]))
			draw_rect(Rect2(p - Vector2(3.0, 3.0), ch + Vector2(6.0, 6.0)), P5Theme.BLACK)
			draw_rect(Rect2(p - Vector2(1.5, 1.5), ch + Vector2(3.0, 3.0)), Color("#ff5a5a") if fate else GOLD)
			draw_texture_rect(tx, Rect2(p, ch), false)
			if not fate and int(cards[i][1]) > 1:
				var bp: Vector2 = p + Vector2(minf(cs - 4.0, ch.x) - 15.0, ch.y - 4.0)
				P5Theme.draw_box(self, Rect2(bp - Vector2(17.0, 11.0), Vector2(36.0, 22.0)), P5Theme.RED, 5.0, P5Theme.BLACK, 2.0, Color.TRANSPARENT)
				_say("×%d" % int(cards[i][1]), bp + Vector2(1.0, 6.0), 15, P5Theme.WHITE, 1, 32.0)
			elif fate:
				_say("命运", p + Vector2(minf(cs, ch.x) * 0.5, ch.y + 3.0), 15, Color("#ff8a8a"), 1, minf(cs - 6.0, ch.x), 5)
		# 道具：最多两排，放不下的写 +N
		_head("道具", "%d 件" % item_total, Vector2(x0, 420.0))
		if items.is_empty():
			_say("没拿到道具", Vector2(x0, 480.0), 16, Color(P5Theme.WHITE, 0.4))
		var per: int = 11
		var room: int = per * 2
		for i: int in range(mini(items.size(), room)):
			var c2 := Vector2(x0 + 22.0 + 48.8 * float(i % per), 476.0 + 50.0 * float(i / per))
			if i == room - 1 and items.size() > room:
				_say("+%d" % (items.size() - room + 1), c2 + Vector2(0.0, 7.0), 20, GOLD, 1)
				break
			draw_rect(Rect2(c2 - Vector2(21.0, 21.0), Vector2(42.0, 42.0)), Color(0.24, 0.20, 0.21))
			var it: Texture2D = _item_tex(String(items[i][0]))
			if it != null:
				draw_texture_rect(it, Rect2(c2 - Vector2(18.0, 18.0), Vector2(36.0, 36.0)), false)
			else:
				_say(_item_name(String(items[i][0])).left(2), c2 + Vector2(0.0, 6.0), 15, P5Theme.CREAM, 1, 38.0)
			if int(items[i][1]) > 1:
				_say("×%d" % int(items[i][1]), c2 + Vector2(12.0, 22.0), 15, GOLD, 1, 0.0, 6)
		var dodge: String = String(d.get("dodge_nodes_summary", "无"))
		_say("闪避　%s" % (dodge.replace(" | ", "　") if dodge != "无" else "还没点"), Vector2(x0, 582.0), 16, Color(P5Theme.CREAM, 0.85), 0, wide)
		draw_set_transform(Vector2.ZERO)

	## 画图时现读的贴图要留着引用，不然这一帧还没画完就被释放，只剩白块
	var _tex: Dictionary = {}
	func _pic(path: String) -> Texture2D:
		if not _tex.has(path):
			_tex[path] = load(path) if path != "" and ResourceLoader.exists(path) else null
		return _tex[path] as Texture2D

	func _item_tex(id: String) -> Texture2D:
		return _pic(MemeDefs.get_tex_path(id) if MemeDefs.is_meme_id(id) else "res://ui/kit/items/%s.png" % id)

	static func _item_name(id: String) -> String:
		return MemeDefs.get_meme_name(id) if MemeDefs.is_meme_id(id) else ItemDefs.get_item_name(id)

	func _draw_bottom() -> void:
		var e: float = _in(0.8)
		if e <= 0.01:
			return
		var on: bool = hot()
		var pulse: float = 1.0 + 0.018 * sin(t * 4.5) + (0.03 if on else 0.0)
		draw_set_transform(BUTTON.get_center(), 0.0, Vector2(pulse, pulse) * e)
		var r := Rect2(-BUTTON.size * 0.5, BUTTON.size)
		P5Theme.draw_box(self, r, P5Theme.RED.lightened(0.10) if on else P5Theme.RED, 16.0, P5Theme.BLACK, 4.0, P5Theme.CREAM, Vector2(5.0, 6.0))
		P5Theme.draw_box(self, Rect2(-150.0, -18.0, 78.0, 36.0), P5Theme.CREAM, 5.0, P5Theme.BLACK, 3.0, Color.TRANSPARENT)
		_say("空格", Vector2(-111.0, 8.0), 22, P5Theme.INK, 1)
		_say("再来一局", Vector2(42.0, 12.0), 34, P5Theme.WHITE, 1, 0.0, 6)
		draw_set_transform(Vector2.ZERO)
		var beaten: Array = d.get("stage_bosses", [])
		if boss_left >= 0.0 and not beaten.is_empty():
			_say("这一局打倒了：%s" % "、".join(PackedStringArray(beaten)).replace("课本", "课本·"), Vector2(44.0, 662.0), 19, Color(P5Theme.CREAM, 0.9 * clampf(e, 0.0, 1.0)), 0, 800.0)

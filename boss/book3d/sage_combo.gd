class_name SageCombo
extends BigMove
## 课本二阶段的连携技：好几位学者一起上场，各站各的位置，把两门学问拼成一招。
## 主讲的那位踩着书飘在场边（就是能打的那位），搭档从书页里弹出来帮忙，放完就收回去。

const LIST: Dictionary = { # 招 → [怎么躲, 招名, 主讲, 搭档…]
	"relay_physics": ["看谁举手，躲开他那条线", "七位接力", "newton"], "relay_math": ["看谁举手，躲开他那条线", "七位接力", "gauss"],
	"fall": ["别被吸到中间，看影子跑", "牛顿 × 伽利略：同时落地", "galileo", "newton"],
	"light": ["站到光线之间的空格里", "爱因斯坦 × 麦克斯韦：光电", "einstein", "maxwell"],
	"cat": ["盯住活猫的箱子，站到它旁边", "薛定谔 × 海森堡：叠加态", "schrodinger", "heisenberg"],
	"lever": ["离开木板，再躲开地球", "阿基米德 × 牛顿：撬动地球", "archimedes", "newton"],
	"wave": ["顺着波浪的缺口走", "笛卡尔 × 傅里叶：坐标里的波", "descartes", "fourier"],
	"area": ["先躲曲线下面，再躲上面", "黎曼 × 莱布尼茨：微积分", "riemann", "leibniz"],
	"bridges": ["每座桥只亮一次，走过的别踩", "欧拉 × 高斯：七桥求和", "euler", "gauss"],
	"margin": ["字写满之前，站到页边空白里", "费马 × 欧拉：这里写不下", "fermat", "euler"],
}
const SAY: Dictionary = {"gauss": "5050", "euler": "eiπ", "leibniz": "∫", "riemann": "∑", "descartes": "y = x²", "fourier": "sin", "fermat": "xⁿ + yⁿ", "newton": "F=ma", "galileo": "½gt²", "archimedes": "π", "einstein": "E=mc²", "maxwell": "∇×E", "schrodinger": "Ψ", "heisenberg": "Δx·Δp"}
const TALL := 1.42
static var _bar_mat: ShaderMaterial

var id: String = ""
var lead: String = ""
var seat := Vector3.ZERO # 主讲人该飘到哪
var c := Vector3.ZERO
var hw: float = 13.0
var hd: float = 9.0
var _men: Dictionary = {} # sid → {rig, face, wait, out, ring, tag}
var _pull: float = 0.0
var _walls: Array[Dictionary] = []
var _hot: Array[Dictionary] = [] # 踩了会疼的地方 {a, b, w, left}
var _hot_cd: float = 0.0
var _boxes: Array[Node3D] = []
var _chase: Dictionary = {}


static func begin(what: String, b: Node3D, player: Node3D, bounds: Rect2, p_rage: bool) -> SageCombo:
	var m := SageCombo.new()
	m.id = what
	m.lead = String((LIST[what] as Array)[2])
	m.boss = b
	m.who = player
	m.area = bounds
	m.prefix = "textbook"
	m.tint = TextbookAttacks.P5_RED
	m.rage = p_rage
	b.get_parent().add_child(m)
	m.hw = minf(bounds.size.x * 0.5 - 1.0, 14.0)
	m.hd = minf(bounds.size.y * 0.5 - 1.0, 9.0)
	m.c = m.ground(Vector3(clampf(player.global_position.x, bounds.position.x + m.hw, bounds.end.x - m.hw), 0.0, clampf(player.global_position.z, bounds.position.y + m.hd, bounds.end.y - m.hd)))
	m.seat = m.inside(m.c + Vector3(0, 0, -m.hd + 1.0), 1.5)
	var ui: StageHud = m._ui()
	if ui != null:
		ui.show_warning(String(LIST[what][0]), String(LIST[what][1]))
	SFX.play("card_slot_full", 1.0, 1.1)
	m._go()
	return m


func _go() -> void:
	match id:
		"relay_physics", "relay_math": _relay()
		"fall": _fall()
		"light": _light()
		"cat": _cat()
		"lever": _lever()
		"wave": _wave()
		"area": _under()
		"bridges": _bridges()
		"margin": _margin()


func _undo() -> void:
	for sid: String in _men.keys():
		_bye(sid)


# —— 学者 ——
func _call(sid: String, at: Vector3, wait: float = 0.0) -> void:
	var r := SageRig.new()
	get_parent().add_child(r)
	r.setup(sid)
	r.global_position = inside(at, 1.0)
	r.pop = 0.0
	r.visible = false
	r.pose({"rx": -0.4, "lx": -0.4}, 20.0)
	var tag: Label3D = ExtraBossBase._label(_name_of(sid), Color("#fff6e0"), Color("#1c1320"), 54, 0.0100)
	tag.position.y = 3.5
	r.add_child(tag)
	_men[sid] = {"rig": r, "wait": wait, "out": -1.0, "ring": null, "back": 0.0}


static func _name_of(sid: String) -> String:
	for s: Dictionary in TextbookDefs.get_math_sages() + TextbookDefs.get_physics_sages():
		if String(s["id"]) == sid:
			return String(s["name"])
	return ""


func _act(sid: String, what: String = "cast") -> void:
	if sid == lead:
		if boss is TextbookBoss:
			(boss as TextbookBoss)._act.act("raise" if what == "cast" else "point")
		return
	if not _men.has(sid):
		return
	var r: SageRig = _men[sid]["rig"]
	if is_instance_valid(r):
		r.pose({"rx": -2.85, "rz": 0.2, "re": 0.05, "lx": -1.0, "lz": 0.6, "le": 0.7, "b": -0.12, "hx": -0.4} if what == "cast" else {"rx": -1.55, "rz": -0.05, "re": 0.0, "lx": -0.3, "lz": 0.5, "le": 0.8, "b": 0.16, "by": 0.3, "hx": -0.2}, 18.0)
		_men[sid]["back"] = 0.65


func _at(sid: String) -> Vector3:
	return boss.global_position if sid == lead or not _men.has(sid) else (_men[sid]["rig"] as SageRig).global_position


func _bye(sid: String) -> void:
	if not _men.has(sid):
		return
	var m: Dictionary = _men[sid]
	_men.erase(sid)
	var r: SageRig = m["rig"]
	if is_instance_valid(m["ring"]):
		SageFx.circle_out(m["ring"], 0.0, 0.2)
	if is_instance_valid(r):
		if r.visible and is_instance_valid(FX.get_vfx_layer()):
			SageFx.pages(r.global_position + Vector3.UP * 1.4, 10, 4.0)
		r.queue_free()


func _tick_men(delta: float) -> void:
	for sid: String in _men.keys():
		var m: Dictionary = _men[sid]
		var r: SageRig = m["rig"]
		if not is_instance_valid(r):
			_men.erase(sid)
			continue
		m["wait"] = float(m["wait"]) - delta
		if float(m["wait"]) > 0.0:
			continue
		if not r.visible:
			r.visible = true
			SageFx.pages(r.global_position + Vector3.UP * 0.5, 9, 3.8)
			var ring: MeshInstance3D = SageFx.circle(get_parent() as Node3D, sid, 2.3, -1.0)
			ring.global_position = r.global_position + Vector3.UP * 0.09
			m["ring"] = ring
			snd("card_flip", -4.0, 1.0 + randf() * 0.2)
		r.pop = minf(r.pop + delta * 2.4, 1.0)
		if float(m["back"]) > 0.0:
			m["back"] = float(m["back"]) - delta
			if float(m["back"]) <= 0.0:
				r.pose({"rx": -1.05, "rz": 0.55, "re": 0.75, "lx": -1.05, "lz": 0.55, "le": 0.75, "hx": -0.12}, 9.0)
		r.tick(delta)
		var to: Vector3 = pp() - r.global_position
		r.basis = Basis(Vector3.UP, atan2(to.x, to.z)) * r.lie_basis() * Basis.from_scale(r._flat * TALL)
		r.set_look(Color(1, 1, 1, 0), 1.0, 0.45 if float(m["back"]) > 0.0 else 0.0, 1.0 - clampf(-float(m["wait"]) * 2.4 - 0.4, 0.0, 1.0))


# —— 小工具 ——
func _vel() -> Vector3:
	return (who as CharacterBody3D).velocity * Vector3(1, 0, 1) if who is CharacterBody3D else Vector3.ZERO


func _col(sid: String) -> Color:
	return Color(String((SageRig.SPEC[sid] as Dictionary)["accent"]))


func _word(text: String, col: Color, size: float = 1.0) -> Node3D:
	var ok: bool = true
	for ch: String in text:
		ok = ok and GlyphData.DATA.has(ch)
	if ok:
		var g: MeshInstance3D = SageFx.glyph(text, col, size * 1.5, 0.26, 3.4)
		g.basis = SageFx.face_cam() * Basis.from_scale(Vector3.ONE * size * 1.5)
		return g
	var l: Label3D = ExtraBossBase._label(text, col, Color("#1c1320"), 170, 0.0098 * size)
	l.outline_size = 40
	return l


## 一条公式顺着线飞过去
func _shoot(from: Vector3, d: Vector3, length: float, width: float, sid: String) -> void:
	var col: Color = _col(sid)
	long_slash(from, d, length, width, 0.5, 0.26, col.darkened(0.45), col.lightened(0.55))
	var w: Node3D = _word(String(SAY[sid]), col.lightened(0.2), 1.1)
	add_child(w)
	w.global_position = Vector3(from.x, high(from) + 1.5, from.z)
	var tw: Tween = w.create_tween()
	tw.tween_property(w, "global_position", w.global_position + d * length, 0.32)
	tw.tween_callback(w.queue_free)


func _lane(a: Vector3, b: Vector3, width: float, sec: float, dmg: int, key: String, cb: Callable) -> void:
	var d: Vector3 = (b - a) * Vector3(1, 0, 1)
	zone(DangerZone.Shape.RECT, a, d.normalized(), {"width": width, "length": d.length()}, sec, dmg, key, cb)


## 从天上掉下来的圆东西，正好在预警结束时落地
func _drop(node: Node3D, from: Vector3, at: Vector3, sec: float, rest: float, r: float, col: Color, spin: bool = true) -> void:
	add_child(node)
	node.global_position = from
	var up: float = maxf(from.y - at.y, 1.0)
	var tw: Tween = node.create_tween()
	tw.tween_method(func(k: float) -> void:
		var p: Vector3 = from.lerp(at + Vector3.UP * rest, k)
		p.y = lerpf(from.y, at.y + rest, k * k) + sin(k * PI) * up * 0.25
		node.global_position = p
		if spin:
			node.rotation += Vector3(0.11, 0.0, 0.07), 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		FarDrops.land_fx(at, r, col)
		HeroFx.crack(FX.get_vfx_layer(), at, r * 0.8, 2.5)
		smash(at, r))
	tw.tween_interval(0.35)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.16)
	tw.tween_callback(node.queue_free)


func _disc(at: Vector3, r: float, sec: float, dmg: int, key: String, cb: Callable = Callable()) -> void:
	zone(DangerZone.Shape.DISC, at, Vector3.BACK, {"radius": r}, sec, dmg, key, cb)


func _finish_at(sec: float) -> void:
	after(sec, func() -> void: end(0.0))


# —— 七位接力：站成一圈轮流念公式，最后七条线连成七角星 ——
func _relay() -> void:
	var ids: Array[String] = []
	for s: Dictionary in (TextbookDefs.get_physics_sages() if id == "relay_physics" else TextbookDefs.get_math_sages()):
		ids.append(String(s["id"]))
	ids.erase(lead)
	ids.push_front(lead)
	var n: int = ids.size()
	var spot: Array[Vector3] = []
	for i: int in range(n):
		var a: float = -PI * 0.5 + TAU * i / n
		spot.append(inside(c + Vector3(cos(a) * (hw - 1.0), 0, sin(a) * (hd - 0.6)), 1.0))
		if i == 0:
			seat = spot[0]
		else:
			_call(ids[i], spot[i], 0.09 * i)
	var gap: float = 0.46 if rage else 0.56
	for i: int in range(n):
		after(1.0 + gap * i, func() -> void:
			var k: int = i * 3 % n # 隔着人跳，猜不到下一个是谁
			_act(ids[k])
			var from: Vector3 = _at(ids[k])
			var d: Vector3 = ((pp() + _vel() * 0.4 - from) * Vector3(1, 0, 1)).normalized()
			_lane(from, from + d * 26.0, 2.3, 0.85, 11, "relay", func(_h: bool) -> void:
				_act(ids[k], "point")
				snd("whoosh", 1.0, 0.8 + 0.06 * i)
				_shoot(from, d, 26.0, 2.0, ids[k])))
	var t1: float = 1.0 + gap * n + 0.75
	var star := func(skip: int, wait: float) -> void:
		after(wait, func() -> void:
			snd("chalk_draw", 2.0)
			for i: int in range(n):
				_act(ids[i])
				_lane(spot[i], spot[(i + skip) % n], 1.7, 1.35, 15, "star", func(_h: bool) -> void:
					var d: Vector3 = (spot[(i + skip) % n] - spot[i]) * Vector3(1, 0, 1)
					_shoot(spot[i], d.normalized(), d.length(), 1.5, ids[i])
					if i == 0:
						snd("chalk_boom", 2.0)
						FX.add_trauma(0.5)))
	star.call(3, t1)
	if rage:
		star.call(2, t1 + 1.7)
		t1 += 1.7
	_finish_at(t1 + 1.9)


# —— 牛顿 × 伽利略：一个往里吸，一个从斜塔上往下扔 ——
func _fall() -> void:
	seat = inside(c + Vector3(hw * 0.55, 0, -hd + 1.0), 1.5)
	_call("newton", c + Vector3(-hw + 1.0, 0, -hd * 0.3))
	var tower: Node3D = SageFx.tower()
	add_child(tower)
	var foot: Vector3 = inside(c + Vector3(-1.0, 0, -hd - 0.5), 1.0)
	tower.scale = Vector3.ONE * 1.25
	tower.rotation = Vector3(0.10, 0, -0.12)
	tower.global_position = foot + Vector3.DOWN * 9.0
	tower.create_tween().tween_property(tower, "global_position", foot, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SageFx.shock(foot, 5.0, _col("galileo"))
	var well: MeshInstance3D = SageFx.spell(self, 1, 11.0, Color("#ff7a5a"), Color("#1a1430"), 0)
	well.global_position = c + Vector3.UP * 0.05
	SageFx.run(well, "fade", 0.0, 0.8, 0.4)
	after(0.6, func() -> void:
		_act("newton")
		_pull = 2.9
		snd("gravity", 2.0))
	var top := Vector3(foot.x + 1.2, foot.y + 9.0, foot.z + 0.8)
	var n: int = 6 if rage else 5
	for i: int in range(n):
		after(0.9 + 0.92 * i, func() -> void:
			_act("galileo")
			var at: Vector3 = inside(pp() + _vel() * 0.55, 1.5)
			var side: Vector3 = Vector3(at.z - c.z, 0, c.x - at.x).normalized() if flat(at, c) > 1.0 else Vector3.RIGHT
			var at2: Vector3 = inside(at + side * (5.0 if i % 2 == 0 else -5.0), 1.5)
			_drop(SageFx.ball(1.45, Color("#5a5f6b"), 3.0), top, at, 1.0, 1.2, 2.7, Color("#5a5f6b"))
			_drop(SageFx.ball(0.7, Color("#8d93a3"), 3.0), top + Vector3.RIGHT, at2, 1.0, 0.6, 2.0, Color("#8d93a3"))
			_disc(at, 2.7, 1.0, 14, "galileo")
			_disc(at2, 2.0, 1.0, 11, "galileo")
			var a: float = TAU * i / n + t # 苹果绕着中心一圈圈砸，挡住往外跑的路
			for q: int in range(2):
				var p: Vector3 = inside(c + Vector3(cos(a + PI * q), 0, sin(a + PI * q)) * 7.2, 1.0)
				var ap: MeshInstance3D = thing(GravityTurn.apple_mesh(), ChunkBurst.toon(0.0, 2.6))
				_drop(ap, p + Vector3.UP * 13.0, p, 1.0, 0.7, 1.6, Color("#d8302f"))
				_disc(p, 1.6, 1.0, 10, "newton_apple"))
	var t1: float = 0.9 + 0.92 * n + 0.35
	after(t1, func() -> void:
		_pull = 4.2
		_act("newton")
		tell("引力要塌了，往外跑！", 1.2)
		_disc(c, 5.6, 1.25, 18, "gravity", func(_h: bool) -> void:
			_pull = 0.0
			snd("building_collapse", 0.0)
			FX.add_trauma(0.6)
			SageFx.shock(c, 8.0, Color("#ff7a5a"))
			HeroFx.crack(FX.get_vfx_layer(), c, 4.6, 3.0)
			SageFx.run(well, "fade", 0.8, 0.0, 0.3)))
	after(t1 + 1.4, func() -> void: tower.create_tween().tween_property(tower, "global_position", foot + Vector3.DOWN * 10.0, 0.4).set_ease(Tween.EASE_IN))
	_finish_at(t1 + 1.9)


# —— 爱因斯坦 × 麦克斯韦：五根线圈，光在它们之间折来折去 ——
func _light() -> void:
	seat = inside(c + Vector3(-hw * 0.5, 0, -hd + 0.8), 1.5)
	_call("maxwell", c + Vector3(hw * 0.5, 0, -hd + 0.8))
	var pole: Array[Vector3] = []
	for i: int in range(5):
		var a: float = -PI * 0.5 + TAU * i / 5.0 + 0.32
		var p: Vector3 = inside(c + Vector3(cos(a) * hw * 0.80, 0, sin(a) * hd * 0.86), 1.0)
		pole.append(p)
		var g := Node3D.new()
		add_child(g)
		g.global_position = p + Vector3.DOWN * 3.2
		for q: int in range(4):
			var ring: MeshInstance3D = SageFx.toon_mesh(ToyKit.tube(0.46 - q * 0.05, 0.50 - q * 0.05, 0.42, 14), Color("#b8752e") if q % 2 == 0 else Color("#40486e"))
			ring.position.y = 0.35 + q * 0.52
			g.add_child(ring)
		var top: MeshInstance3D = SageFx.ball(0.52, _col("maxwell"))
		top.position.y = 2.7
		g.add_child(top)
		_boxes.append(g)
		g.create_tween().tween_property(g, "global_position", p, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var n: int = 5 if rage else 4
	for i: int in range(n):
		after(0.75 + 1.3 * i, func() -> void:
			_act("einstein" if i % 2 == 0 else "maxwell")
			var best: Array = []
			var near_d: float = 99.0
			for q: int in range(8): # 挑一条正好从主角身边穿过去的路线
				var o: Array = [0, 1, 2, 3, 4]
				o.shuffle()
				var m: float = 99.0
				for s: int in range(4):
					m = minf(m, _seg(pp() + _vel() * 0.4, pole[o[s]], pole[o[s + 1]]))
				if m < near_d:
					near_d = m
					best = o
			for s: int in range(4):
				_beam(pole[best[s]], pole[best[s + 1]], 1.9, 1.05 + 0.07 * s, 13))
	var t1: float = 0.75 + 1.3 * n + 0.2
	after(t1, func() -> void: # 最后全连上：站到格子里
		_act("einstein")
		_act("maxwell")
		tell("全部连上了，找空格站！", 1.4)
		for a: int in range(5):
			for b: int in range(a + 1, 5):
				_beam(pole[a], pole[b], 1.35, 1.55, 16))
	after(t1 + 1.75, func() -> void:
		for g: Node3D in _boxes:
			g.create_tween().tween_property(g, "position:y", g.position.y - 3.6, 0.3))
	_finish_at(t1 + 2.1)


static func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return q.distance_to(Vector2(p.x, p.z))


func _beam(a: Vector3, b: Vector3, width: float, sec: float, dmg: int) -> void:
	_lane(a, b, width, sec, dmg, "light", func(_h: bool) -> void:
		var d: Vector3 = (b - a) * Vector3(1, 0, 1)
		long_slash(a, d.normalized(), d.length(), width, 1.2, 0.30, Color("#d99a14"), Color("#fffbe0"))
		SageFx.bolt(b, _col("maxwell"), 6.0)
		snd("zap", -3.0, 0.9 + randf() * 0.3)
		FX.add_trauma(0.10))


# —— 薛定谔 × 海森堡：六只箱子一只活猫，箱子还会换位置 ——
func _cat() -> void:
	seat = inside(c + Vector3(0, 0, -hd + 0.6), 1.5)
	_call("heisenberg", c + Vector3(hw - 1.5, 0, 0))
	for i: int in range(6):
		var g := Node3D.new()
		add_child(g)
		var cr: Node3D = SageFx.crate()
		cr.scale = Vector3.ONE * 1.5
		cr.position.y = 0.72
		g.add_child(cr)
		var l: Label3D = ExtraBossBase._label("?", Color("#fff6e0"), Color("#1c1320"), 120, 0.0110)
		l.name = "Q"
		l.position.y = 2.6
		g.add_child(l)
		g.visible = false
		_boxes.append(g)
	var n: int = 4 if rage else 3
	for i: int in range(n):
		after(0.5 + 2.75 * i, func() -> void: _cat_round(i))
	_finish_at(0.5 + 2.75 * n + 0.2)


func _cat_round(i: int) -> void:
	var o: Vector3 = inside(pp() + _vel() * 0.3, 7.0)
	var live: int = randi() % 6
	var spot: Array[Vector3] = []
	var turn: float = randf() * TAU
	for q: int in range(6):
		spot.append(inside(o + Vector3(cos(turn + TAU * q / 6.0) * 6.6, 0, sin(turn + TAU * q / 6.0) * 5.2), 1.0))
		var g: Node3D = _boxes[q]
		g.visible = true
		g.global_position = spot[q]
		g.scale = Vector3.ONE * 0.05
		g.create_tween().tween_property(g, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var l: Label3D = g.get_node("Q")
		l.text = "活" if q == live else "?"
		l.modulate = Color("#7dffb0") if q == live else Color("#fff6e0")
	snd("item_popup", 1.0)
	_act("schrodinger")
	var swaps: int = 3 if rage else 2
	for s: int in range(swaps): # 海森堡把箱子换来换去
		after(0.55 + 0.30 * s, func() -> void:
			if s == 0:
				_act("heisenberg")
				(_boxes[live].get_node("Q") as Label3D).text = "?"
				(_boxes[live].get_node("Q") as Label3D).modulate = Color("#fff6e0")
			var a: int = live
			var b: int = (live + 1 + randi() % 5) % 6
			var pa: Vector3 = spot[a]
			spot[a] = spot[b]
			spot[b] = pa
			snd("whoosh", -5.0, 1.5)
			for q: int in [a, b]:
				_boxes[q].create_tween().tween_property(_boxes[q], "global_position", spot[q], 0.24).set_trans(Tween.TRANS_SINE))
	after(0.55 + 0.30 * swaps + 0.05, func() -> void:
		_act("schrodinger")
		(_boxes[live].get_node("Q") as Label3D).text = "喵"
		(_boxes[live].get_node("Q") as Label3D).modulate = Color("#7dffb0")
		var safe: MeshInstance3D = SageFx.circle(self, "schrodinger", 2.2, 1.15, 0.15)
		(safe.material_override as ShaderMaterial).set_shader_parameter("tint", Color("#46f08a"))
		safe.global_position = spot[live] + Vector3.UP * 0.12
		for q: int in range(6):
			if q != live:
				_disc(spot[q], 4.4, 1.2, 15, "cat")
		_disc(o, 4.4, 1.2, 15, "cat", func(_h: bool) -> void:
			snd("bomb_explode", 0.0, 1.1)
			FX.add_trauma(0.45)
			for q: int in range(6):
				if q != live:
					SageFx.shock(spot[q], 4.6, _col("schrodinger"), 0.35)
					ChunkBurst.burst(self, spot[q] + Vector3.UP * 0.6, 7, [Color("#b07a44"), Color("#d9a868")], 0.3, 6.0, 6.0, 0.5, 0.8)
				_boxes[q].visible = q == live))


# —— 阿基米德 × 牛顿：一根大杠杆把地球撬起来，砸下来还要滚一趟 ——
func _lever() -> void:
	seat = inside(c + Vector3(-hw + 1.5, 0, -hd * 0.5), 1.5)
	_call("newton", c + Vector3(hw - 1.5, 0, -hd * 0.5))
	var globe := Node3D.new()
	add_child(globe)
	globe.add_child(SageFx.ball(1.9, Color("#2f7fc4"), 3.6))
	for v: Vector3 in [Vector3(0.3, 0.6, 0.75), Vector3(-0.8, 0.1, 0.5), Vector3(0.7, -0.4, -0.6), Vector3(-0.2, 0.8, -0.6), Vector3(0.9, 0.3, 0.1), Vector3(-0.4, -0.7, 0.6)]:
		var land: MeshInstance3D = SageFx.ball(0.95, Color("#5fae3a"), 1.0)
		land.position = v.normalized() * 1.22
		globe.add_child(land)
	globe.visible = false
	var plank: MeshInstance3D = SageFx.box(Vector3(2.4, 0.34, 21.0), Color("#c98a4a"), 3.4)
	var hold := Node3D.new()
	add_child(hold)
	hold.add_child(plank)
	var foot: MeshInstance3D = SageFx.toon_mesh(ToyKit.tube(0.1, 1.5, 0.9, 4), Color("#d9702a"), 3.0)
	foot.position.y = 0.1
	hold.add_child(foot)
	plank.position.y = 0.85
	hold.visible = false
	var n: int = 4 if rage else 3
	var base: float = randf() * PI
	for i: int in range(n):
		after(0.6 + 2.9 * i, func() -> void:
			var ang: float = base + i * 1.05
			var d := Vector3(sin(ang), 0, cos(ang))
			var o: Vector3 = inside(pp() + _vel() * 0.3 + Vector3(d.z, 0, -d.x) * randf_range(-0.6, 0.6), 4.0)
			var up_end: float = 1.0 if (pp() - o).dot(d) >= 0.0 else -1.0
			hold.visible = true
			hold.global_position = o
			hold.rotation.y = ang
			plank.rotation.x = -0.14 * up_end
			globe.visible = true
			globe.scale = Vector3.ONE * 0.75
			globe.global_position = o - d * up_end * 9.2 + Vector3.UP * 2.0
			_act("archimedes")
			snd("building_creak", 0.0, 1.3)
			_lane(o - d * 10.5, o + d * 10.5, 3.0, 1.0, 14, "lever", func(_h: bool) -> void:
				plank.create_tween().tween_property(plank, "rotation:x", 0.14 * up_end, 0.07)
				snd("sledge_slam", 1.0, 0.8)
				FX.add_trauma(0.4)
				SageFx.shock(o + d * up_end * 9.0, 4.0, _col("archimedes"))
				_globe_up(globe)))
	after(0.6 + 2.9 * n, func() -> void:
		hold.visible = false
		globe.visible = false)
	_finish_at(0.6 + 2.9 * n + 0.3)


func _globe_up(globe: Node3D) -> void:
	_act("newton")
	snd("bomb_jump_whoosh", 1.0, 0.7)
	var from: Vector3 = globe.global_position
	var spot: Dictionary = {"at": inside(pp() + _vel() * 0.6, 2.0), "left": 0.5} # 影子先跟着人，最后半秒才停住
	_disc(spot["at"], 3.9, 0.95, 17, "earth", func(_h: bool) -> void:
		var at: Vector3 = spot["at"]
		snd("ball_slam", 2.0, 0.7)
		snd("building_collapse", -4.0, 0.9)
		FX.add_trauma(0.6)
		SageFx.shock(at, 6.5, Color("#6fc3ff"))
		HeroFx.crack(FX.get_vfx_layer(), at, 3.4, 3.0)
		smash(at, 3.6)
		var d: Vector3 = ((pp() + _vel() * 0.3 - at) * Vector3(1, 0, 1)).normalized() # 接着朝人滚
		if d.length() < 0.5:
			d = Vector3.RIGHT
		_lane(at, at + d * 20.0, 3.6, 0.62, 13, "earth", func(_h2: bool) -> void:
			snd("land_thud", 1.0, 0.8)
			var tw: Tween = globe.create_tween().set_parallel()
			tw.tween_property(globe, "global_position", globe.global_position + d * 20.0, 0.42)
			tw.tween_property(globe, "rotation", Vector3(d.z, 0, -d.x) * 9.0, 0.42)
			long_slash(at, d, 20.0, 3.2, 0.3, 0.3, Color("#1f4f86"), Color("#dff2ff"))))
	spot["z"] = _zs[-1]
	_chase = spot
	var tw2: Tween = globe.create_tween()
	tw2.tween_method(func(k: float) -> void:
		var to: Vector3 = spot["at"]
		var p: Vector3 = from.lerp(to + Vector3.UP * 1.9, k)
		p.y += sin(k * PI) * 11.0
		globe.global_position = p
		globe.scale = Vector3.ONE * lerpf(0.75, 1.55, k), 0.0, 1.0, 0.95)


# —— 笛卡尔 × 傅里叶：坐标网铺满场地，一道道波墙推过来，缺口自己连成一条正弦线 ——
func _wave() -> void:
	seat = inside(c + Vector3(0, 0, -hd - 0.5), 1.0)
	_call("fourier", c + Vector3(-hw - 0.5, 0, -hd + 1.0))
	var net: MeshInstance3D = SageFx.spell(self, 3, 19.0, _col("descartes"), Color("#132033"), 1)
	net.global_position = c + Vector3.UP * 0.06
	SageFx.run(net, "k", 0.0, 1.0, 0.7)
	_act("descartes")
	var n: int = 9 if rage else 8
	var ph: float = randf() * TAU
	for i: int in range(n):
		after(0.6 + 0.62 * i, func() -> void:
			if i % 2 == 0:
				_act("fourier", "point")
			_wall(1.0, sin(ph + i * 0.95) * (hd - 3.0), 2.15))
	var t1: float = 0.6 + 0.62 * n + 1.6
	after(t1 - 0.6, func() -> void: tell("反过来了，还是走缺口！", 1.3))
	for i: int in range(n - 3):
		after(t1 + 0.70 * i, func() -> void:
			_act("fourier", "point")
			_wall(-1.0, sin(ph + i * 1.6) * (hd - 3.0), 2.1))
	var t2: float = t1 + 0.70 * (n - 3) + 2.4
	after(t2, func() -> void: SageFx.run(net, "fade", 1.0, 0.0, 0.3))
	_finish_at(t2 + 0.4)


func _wall(side: float, gap: float, half: float) -> void:
	var cnt: int = 20
	var step: float = (hd * 2.0 + 5.0) / cnt
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bar := BoxMesh.new()
	bar.size = Vector3(0.8, 1.0, step * 0.82)
	mm.mesh = bar
	mm.instance_count = cnt
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if _bar_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvarying vec3 wn;\nvoid vertex() { wn = NORMAL; }\nvoid fragment() {\n	vec2 e = abs(UV - 0.5);\n	ALBEDO = COLOR.rgb * (wn.y > 0.5 ? 1.0 : 0.62);\n	ALPHA = 1.0;\n}"
		_bar_mat = ShaderMaterial.new()
		_bar_mat.shader = sh
		_bar_mat.render_priority = 4
	mi.material_override = _bar_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = c + Vector3(-side * (hw + 5.0), 0, 0)
	mi.extra_cull_margin = 6.0
	snd("electric_hit", -8.0, 0.8 + 0.05 * _walls.size())
	_walls.append({"n": mi, "mm": mm, "side": side, "gap": gap, "half": half, "step": step, "cnt": cnt, "hit": false, "age": 0.0})


func _tick_walls(delta: float) -> void:
	for w: Dictionary in _walls.duplicate():
		var mi: MultiMeshInstance3D = w["n"]
		w["age"] = float(w["age"]) + delta
		mi.global_position.x += float(w["side"]) * 8.4 * delta
		var mm: MultiMesh = w["mm"]
		var life: float = clampf(float(w["age"]) / 0.4, 0.0, 1.0) * clampf((hw + 5.0 - float(w["side"]) * (mi.global_position.x - c.x)) / 2.0, 0.0, 1.0)
		for i: int in range(int(w["cnt"])):
			var z: float = (i + 0.5 - float(w["cnt"]) * 0.5) * float(w["step"])
			var off: float = absf(z - float(w["gap"]))
			var h: float = 0.0
			if off > float(w["half"]):
				h = (1.15 + 0.55 * sin(z * 1.1 + float(w["age"]) * 9.0) + 0.3 * sin(z * 2.7 - float(w["age"]) * 6.0)) * life
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, maxf(h, 0.02), 1)), Vector3(0, h * 0.5 - (0.0 if h > 0.05 else 3.0), z)))
			mm.set_instance_color(i, Color("#d9772c") if i % 2 == 0 else Color("#efe0bf"))
		var p: Vector3 = pp()
		if not bool(w["hit"]) and life > 0.6 and absf(p.x - mi.global_position.x) < 0.75 and absf(p.z - c.z - float(w["gap"])) > float(w["half"]) + 0.15:
			w["hit"] = hurt(12, mi.global_position, "fourier")
		if float(w["side"]) * (mi.global_position.x - c.x) > hw + 5.0:
			_walls.erase(w)
			mi.queue_free()


# —— 黎曼 × 莱布尼茨：曲线下面一排柱子，积分号扫过去就全升起来；再反过来扫上面 ——
func _under() -> void:
	seat = inside(c + Vector3(-hw + 1.0, 0, -hd + 0.5), 1.0)
	_call("leibniz", c + Vector3(hw - 1.0, 0, -hd + 0.5))
	var n: int = 6 if rage else 4
	var ph: Array[float] = [randf() * TAU, randf() * TAU, randf() * TAU]
	for i: int in range(n):
		after(0.5 + 1.95 * i, func() -> void: _columns(ph[i / 2], i % 2 == 0, 1.0 if i % 2 == 0 else -1.0, i))
	_finish_at(0.5 + 1.95 * n + 0.5)


func _columns(ph: float, below: bool, way: float, i: int) -> void:
	_act("riemann" if below else "leibniz")
	if i % 2 == 0 and i > 0:
		tell("换了一条曲线", 0.9)
	var n: int = 11
	var w: float = (hw * 2.0 + 2.0) / n
	var lag: float = 0.06
	for q: int in range(n):
		var x: float = c.x + (q - (n - 1) * 0.5) * w
		var cut: float = c.z + sin(ph + q * 0.62) * (hd - 3.4) + 0.4 * sin(ph * 2.0 + q * 1.3)
		var a := Vector3(x, c.y, c.z + hd + 1.5 if below else c.z - hd - 1.5)
		var b := Vector3(x, c.y, cut + (0.25 if below else -0.25))
		var order: int = q if way > 0.0 else n - 1 - q
		_lane(a, b, w - 0.12, 1.15 + lag * order, 14, "riemann", func(_h: bool) -> void: _rise(a, b, w, q))
	var g: MeshInstance3D = SageFx.integral(6.5, _col("leibniz")) # 巨大的积分号从一头扫到另一头
	add_child(g)
	g.global_position = c + Vector3(-way * (hw + 3.0), 2.6, 3.0)
	g.basis = SageFx.face_cam() * Basis(Vector3.RIGHT, PI * 0.5)
	var tw: Tween = g.create_tween()
	tw.tween_interval(0.95)
	tw.tween_callback(func() -> void: snd("whoosh", 3.0, 0.6))
	tw.tween_property(g, "global_position:x", c.x + way * (hw + 3.0), 0.95)
	tw.tween_callback(g.queue_free)


func _rise(a: Vector3, b: Vector3, w: float, q: int) -> void:
	var len_: float = absf(b.z - a.z)
	var bar: MeshInstance3D = SageFx.box(Vector3(w * 0.86, 2.0, len_), Color("#45b578") if q % 2 == 0 else Color("#2f8a5a"), 3.0)
	add_child(bar)
	bar.global_position = Vector3(a.x, c.y - 1.2, (a.z + b.z) * 0.5)
	if q % 3 == 0:
		snd("rock_rise", -4.0, 1.0 + q * 0.04)
		FX.add_trauma(0.12)
	var tw: Tween = bar.create_tween()
	tw.tween_property(bar, "global_position:y", c.y + 0.75, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.16)
	tw.tween_property(bar, "global_position:y", c.y - 1.6, 0.22)
	tw.tween_callback(bar.queue_free)


# —— 欧拉 × 高斯：七座桥挨个亮、每座只走一次，走过的一直带电；最后四块地一起炸，再砸一颗 5050 ——
func _bridges() -> void:
	seat = inside(c + Vector3(-hw + 1.5, 0, -hd * 0.7), 1.0)
	_call("gauss", c + Vector3(hw - 1.0, 0, -hd * 0.8))
	for k: int in range(2 if rage else 1):
		_bridge_round(0.5 + k * 7.0, -1.0 if k == 1 else 1.0)
	_finish_at(7.4 + (7.0 if rage else 0.0))


func _bridge_round(wait: float, flip: float) -> void:
	var o: Array[Vector3] = [c + Vector3(-3.0 * flip, 0, -hd + 1.0), c + Vector3(-3.0 * flip, 0, hd - 1.0), c + Vector3(-3.0 * flip, 0, 0), c + Vector3((hw - 3.5) * flip, 0, 0)]
	var way: Array = [[0, 2, -1.9], [0, 2, 1.9], [1, 2, -1.9], [1, 2, 1.9], [0, 3, 0.0], [1, 3, 0.0], [2, 3, 0.0]]
	after(wait, func() -> void:
		_act("euler")
		for p: Vector3 in o:
			var isle: MeshInstance3D = SageFx.circle(self, "euler", 2.6, 5.6)
			isle.global_position = p + Vector3.UP * 0.10
		for e: Array in way: # 先把七座桥摆出来
			var a: Vector3 = o[e[0]] + Vector3(float(e[2]), 0, 0)
			var b: Vector3 = o[e[1]] + Vector3(float(e[2]), 0, 0)
			var br: MeshInstance3D = thing(BoxMesh.new(), flat_mat(Color("#7fc8ff", 0.24), 1))
			add_child(br)
			br.global_position = (a + b) * 0.5 + Vector3.UP * 0.05
			br.rotation.y = atan2(b.x - a.x, b.z - a.z)
			br.scale = Vector3(1.7, 0.03, flat(a, b))
			e.append_array([a, b, br]))
	var order: Array = [0, 1, 2, 3, 4, 5, 6]
	order.shuffle()
	for i: int in range(7):
		after(wait + 0.55 + 0.48 * i, func() -> void:
			var e: Array = way[order[i]]
			var a: Vector3 = e[3]
			var b: Vector3 = e[4]
			if i % 2 == 0:
				_act("gauss")
			_lane(a, b, 1.9, 0.9, 12, "bridge", func(_h: bool) -> void:
				_run_ball(str(i + 1), a, b)
				var br: MeshInstance3D = e[5]
				(br.material_override as StandardMaterial3D).albedo_color = Color("#ffb02e", 0.42)
				_hot.append({"a": a, "b": b, "w": 0.95, "left": wait + 5.5 - (wait + 1.45 + 0.48 * i)})
				var tw: Tween = br.create_tween()
				tw.tween_interval(maxf(0.1, 4.0 - 0.48 * i))
				tw.tween_property(br.material_override, "albedo_color:a", 0.0, 0.25)
				tw.tween_callback(br.queue_free)))
	after(wait + 4.5, func() -> void:
		_act("euler")
		_act("gauss")
		tell("走不完的，快离开四块地！", 1.2)
		for p: Vector3 in o:
			_disc(p, 3.5, 1.1, 15, "bridge", func(_h: bool) -> void:
				SageFx.shock(p, 4.4, _col("euler"))
				SageFx.bolt(p, _col("euler"), 7.0))
		snd("electric_break", 0.0))
	after(wait + 5.5, func() -> void:
		var at: Vector3 = inside(pp() + _vel() * 0.4, 1.5)
		var big: Node3D = _word("5050", _col("gauss"), 2.0)
		_drop(big, at + Vector3.UP * 13.0, at, 1.0, 1.4, 3.6, _col("gauss"), false)
		_disc(at, 3.6, 1.0, 17, "gauss_5050", func(_h: bool) -> void:
			FX.add_trauma(0.5)
			snd("bomb_explode", 1.0, 0.8)
			SageFx.shock(at, 5.5, _col("gauss"))))


func _run_ball(text: String, a: Vector3, b: Vector3) -> void:
	var w: Node3D = _word(text, _col("gauss"), 0.9)
	add_child(w)
	w.global_position = a + Vector3.UP * 1.3
	var tw: Tween = w.create_tween()
	tw.tween_property(w, "global_position", b + Vector3.UP * 1.3, 0.24)
	tw.tween_callback(w.queue_free)
	var d: Vector3 = (b - a) * Vector3(1, 0, 1)
	long_slash(a, d.normalized(), d.length(), 1.5, 0.4, 0.24, Color("#d99a14"), Color("#fff6d8"))
	snd("electric_hit", -3.0, 0.9 + 0.08 * text.to_int())


# —— 费马 × 欧拉：整个场地是一页纸，两边写满字，只有中间那条页边是空的，还越来越窄 ——
func _margin() -> void:
	seat = inside(c + Vector3(hw * 0.4, 0, -hd + 0.4), 1.0)
	_call("euler", c + Vector3(-hw * 0.5, 0, -hd + 0.4))
	var n: int = 5 if rage else 4
	for i: int in range(n):
		after(0.5 + 2.0 * i, func() -> void: _page(i, 3.9 - 0.35 * i))
	_finish_at(0.5 + 2.0 * n + 0.4)


func _page(i: int, wide: float) -> void:
	_act("fermat" if i % 2 == 0 else "euler")
	var across: bool = i % 2 == 0 # 竖着的页边和横着的页边轮流来
	var s: float = 1.0 if randf() < 0.5 else -1.0
	var here: Vector3 = pp()
	var g: float = (here.x if across else here.z) + s * randf_range(5.2, 6.6)
	var lo: float = (c.x - hw if across else c.z - hd) + 1.6
	var hi: float = (c.x + hw if across else c.z + hd) - 1.6
	if g < lo or g > hi:
		g = clampf((here.x if across else here.z) - s * 5.6, lo, hi)
	var sec: float = 1.45
	var mid := Vector3(g, c.y, c.z) if across else Vector3(c.x, c.y, g)
	var d := Vector3.RIGHT if across else Vector3.BACK
	var deep: float = (hd if across else hw) * 2.0 + 6.0
	var far: float = (hw if across else hd) * 2.0 + 4.0
	for q: float in [-1.0, 1.0]:
		zone(DangerZone.Shape.RECT, mid + d * q * wide * 0.5, d * q, {"width": deep, "length": far}, sec, 16, "margin", func(_h: bool) -> void:
			if q > 0.0:
				FX.add_trauma(0.4)
				snd("paper_slam", 2.0)
				SageFx.pages(pp() + Vector3.UP * 0.4, 22, 7.0, Vector3.ZERO, SageFx.CREAM, 6.0))
	var strip: MeshInstance3D = thing(PlaneMesh.new(), flat_mat(Color("#46f08a", 0.30), 3))
	(strip.mesh as PlaneMesh).size = Vector2(wide, deep) if across else Vector2(deep, wide)
	add_child(strip)
	strip.global_position = mid + Vector3.UP * 0.09
	var st: Tween = strip.create_tween()
	st.tween_interval(sec)
	st.tween_callback(strip.queue_free)
	for row: int in range(12): # 一行行写上去的字
		var ink: MeshInstance3D = thing(PlaneMesh.new(), flat_mat(Color("#fff4d6", 0.42) if boss.get("book_type") == "math" and StageRun.world in ["chalk", "shan", "topo"] or StageRun.world in ["neon", "star", "onebit"] else Color("#2a2140", 0.62), 3))
		var q: float = -1.0 if row % 2 == 0 else 1.0
		var long_: float = randf_range(6.0, 11.0)
		add_child(ink)
		var z: float = (row / 2 - 2.5) * 2.7
		var from: Vector3 = mid + d * q * (wide * 0.5 + 0.6)
		(ink.mesh as PlaneMesh).size = Vector2(1.0, 0.34) if across else Vector2(0.34, 1.0)
		var side: Vector3 = Vector3(0, 0, z) if across else Vector3(z * 1.7, 0, 0)
		var tw: Tween = ink.create_tween()
		ink.global_position = from + side + Vector3.UP * 0.10
		tw.tween_method(func(k: float) -> void:
			ink.scale = Vector3(maxf(k * long_, 0.01), 1, 1) if across else Vector3(1, 1, maxf(k * long_, 0.01))
			ink.global_position = from + side + d * q * k * long_ * 0.5 + Vector3.UP * 0.10, 0.0, 1.0, 0.5 + row * 0.07)
		tw.tween_interval(maxf(0.05, sec - 0.5 - row * 0.07))
		tw.tween_callback(ink.queue_free)
	snd("chalk_draw", 1.0, 1.1)
	var slot: Vector3 = mid + (Vector3(0, 0, here.z - c.z) if across else Vector3(here.x - c.x, 0, 0))
	after(0.55, func() -> void: # 页边里还插一个小注脚，不能站着不动
		_disc(inside(slot + (Vector3(0, 0, -2.6) if across else Vector3(-2.6, 0, 0)), 1.0), 1.7, 0.95, 10, "margin", func(_h: bool) -> void: snd("stamp_slam", -3.0)))


# —— 每帧 ——
func _tick(delta: float) -> void:
	_tick_men(delta)
	_tick_walls(delta)
	if _pull > 0.0:
		var to: Vector3 = (c - pp()) * Vector3(1, 0, 1)
		if to.length() > 1.6:
			var p: Vector3 = pp() + to.normalized() * _pull * delta
			who.global_position = Vector3(p.x, who.global_position.y, p.z)
	if not _chase.is_empty():
		_chase["left"] = float(_chase["left"]) - delta
		var z: Dictionary = _chase["z"]
		if float(_chase["left"]) > 0.0 and is_instance_valid(z["node"]):
			var at: Vector3 = (z["pos"] as Vector3).lerp(inside(pp() + _vel() * 0.45, 2.0), 1.0 - exp(-7.0 * delta))
			z["pos"] = at
			(z["node"] as Node3D).global_position = at + Vector3.UP * 0.07
			_chase["at"] = at
	_hot_cd -= delta
	for h: Dictionary in _hot.duplicate():
		h["left"] = float(h["left"]) - delta
		if float(h["left"]) <= 0.0:
			_hot.erase(h)
		elif _hot_cd <= 0.0 and _seg(pp(), h["a"], h["b"]) < float(h["w"]):
			_hot_cd = 0.7
			hurt(6, pp(), "bridge")


func _near_more(at: Vector3) -> bool:
	for w: Dictionary in _walls:
		if absf(at.x - (w["n"] as Node3D).global_position.x) < 2.4 and absf(at.z - c.z - float(w["gap"])) > float(w["half"]):
			return true
	return false

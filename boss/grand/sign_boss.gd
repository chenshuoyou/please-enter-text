class_name SignBoss
extends ToyBoss
## 招牌精：一堆旧灯箱拼成的。
## 招式：写大字（一笔一笔亮，坏掉那笔是缺口）/ 箭头灯道 / 掉招牌（落地后互相漏电）/ 滚动字幕 / 砸牌子。
## 大招：整条街停电，漏电的线闪一下就灭，记住再躲；打三下电闸，来电把他自己烧短路。

const TUBE := preload("res://boss/grand/sign/tube.gdshader")
const LANE := preload("res://boss/grand/sign/lane.gdshader")
const BOLT := preload("res://boss/grand/sign/bolt.gdshader")
const BLACK := preload("res://boss/grand/sign/blackout.gdshader")
# 字：每一笔 (x0,z0,x1,z1)，范围 -1～1
const CHARS := {
	"王": [[-0.9, -1, 0.9, -1], [-0.75, 0, 0.75, 0], [0, -1, 0, 1], [-1, 1, 1, 1]],
	"井": [[-1, -0.38, 1, -0.38], [-1, 0.42, 1, 0.42], [-0.38, -1, -0.38, 1], [0.42, -1, 0.42, 1]],
	"田": [[-1, -1, -1, 1], [-1, -1, 1, -1], [1, -1, 1, 1], [-1, 0, 1, 0], [0, -1, 0, 1], [-1, 1, 1, 1]],
	"大": [[-1, -0.35, 1, -0.35], [0, -1, -0.85, 1], [0, -0.35, 0.9, 1]],
	"米": [[-0.7, -0.95, -0.35, -0.35], [0.7, -0.95, 0.35, -0.35], [-1, 0, 1, 0], [0, -1, 0, 1], [-0.1, 0.1, -0.9, 0.95], [0.1, 0.1, 0.9, 0.95]],
	"中": [[-0.85, -0.5, -0.85, 0.35], [-0.85, -0.5, 0.85, -0.5], [0.85, -0.5, 0.85, 0.35], [-0.85, 0.35, 0.85, 0.35], [0, -1, 0, 1]],
}
const BOARDS := ["当心\n坠物", "有电", "施工", "歇业", "转让", "请勿\n拍打", "出口"]
const TICKER := ["老板跑路", "最后三天", "全场两折", "清仓甩卖", "走过路过", "别错过啊"]

var _tubes: Array[Dictionary] = []
var _boards: Array[Dictionary] = []
var _dark: ShaderMaterial = null
var _switch: SignSwitch = null
var _wires: PackedVector4Array = PackedVector4Array()


func _init() -> void:
	kind = "招牌精"
	src_prefix = "sign"
	art_dir = "res://boss/art_boss/sign"
	sprite_height = 5.0
	hit_radius = 1.6
	move_speed = 3.4
	keep_dist = 5.2
	zone_tint = Color("#ff4a9e")
	ult_name = "全街停电"
	ult_sub = "记住哪根线漏电"
	last_words = "……今日停业。"


func _make_body() -> ToyBody:
	return SignBody.new()


func sb() -> SignBody:
	return body as SignBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.9, func() -> void: _tell("欢迎光临——里面请！", 2.0))


func _on_phase2() -> void:
	sb().say("不打烊")
	_tell("今晚不打烊！", 2.0)
	body.pose("raise")
	_after(1.2, func() -> void: body.pose("stand"))


func _impact_sound(_r: float) -> void:
	SFX.play("metal_break", 0.0, 0.85 + randf() * 0.1)


func _choose(dist: float) -> String:
	var w: Dictionary = {"glyph": 1.3, "lane": 1.0, "boards": 1.1, "ticker": 0.8, "slam": 1.0}
	if dist < 4.0:
		w["slam"] = 1.7
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"glyph":
			_glyphs(2 if phase == 2 else 1)
		"lane":
			_lanes(4 if phase == 2 else 3)
		"boards":
			_drop_boards(6 if phase == 2 else 5)
		"ticker":
			_ticker()
		"slam":
			_slam(4 if phase == 2 else 3)
		_:
			_finish(0.5)


# --- 写大字：灯管一笔一笔亮起来，最后整个字猛地全亮；坏掉不亮的那一笔是安全的 ---
func _glyphs(left: int) -> void:
	var ids: Array = CHARS.keys()
	var ch: String = ids.pick_random()
	var strokes: Array = CHARS[ch]
	_tell("看清楚，这个字念「%s」。" % ch if left > 0 and randf() < 0.6 else "这一笔……怎么又不亮了？", 1.8)
	body.pose("write")
	var s: float = 8.6
	var c := Vector3(clampf(_pp().x, -HW + s + 0.6, HW - s - 0.6), 0, clampf(_pp().z, -HD + s + 0.6, HD - s - 0.6))
	var dead: int = randi() % strokes.size()
	var col: Color = SignBody.HOT if left != 2 else SignBody.ICE
	var step: float = 0.20
	var own: Array[Dictionary] = []
	_strafe(3.0, 0.7 + step * strokes.size())
	for i: int in range(strokes.size()):
		var q: Array = strokes[i]
		var a: Vector3 = c + Vector3(q[0], 0, q[1]) * s
		var b: Vector3 = c + Vector3(q[2], 0, q[3]) * s
		_after(0.12 + step * i, func() -> void:
			var d: Vector3 = b - a
			var tb: Dictionary = _tube(a, b, col, i == dead)
			own.append(tb)
			if i == dead:
				SFX.play("electric_hit", -10.0, 0.7)
				return
			_zone(Shape.RECT, a, d, {"width": 1.5, "length": d.length()}, 0.62, 11, "tube", func(_l: bool) -> void:
				tb["on"] = true
				(tb["m"] as ShaderMaterial).set_shader_parameter("on", 1.0)
				ToyKit.snd("neon_on", "lamp_ding", -4.0, 1.0 + 0.07 * i)))
	var t: float = 0.12 + step * strokes.size() + 0.62
	_after(t, func() -> void: # 整个字憋一口气
		body.pose("raise")
		ToyKit.snd("neon_surge", "giant_windup", 0.0, 1.1)
		for tb: Dictionary in own:
			if bool(tb["dead"]):
				continue
			var d: Vector3 = (tb["b"] as Vector3) - (tb["a"] as Vector3)
			var dir: Vector3 = d.normalized()
			_zone(Shape.RECT, (tb["a"] as Vector3) - dir * 1.2, dir, {"width": 5.0, "length": d.length() + 2.4}, 0.95, 18, "glyph")
			_ramp(tb["m"], "surge", 0.0, 1.0, 0.95, true))
	_after(t + 0.95, func() -> void:
		FX.add_trauma(0.55)
		ToyKit.snd("neon_boom", "electric_break", 3.0, 0.8)
		for tb: Dictionary in own:
			if not bool(tb["dead"]):
				for k: int in range(3):
					FX.spawn_sparks((tb["a"] as Vector3).lerp(tb["b"], 0.2 + 0.3 * k) + Vector3.UP * 0.3, Vector3.UP, 10, tb["col"])
		_drop_tubes(own)
		body.pose("stand")
		_after(0.35, func() -> void:
			if left > 1:
				_glyphs(left - 1)
			else:
				_finish(1.4)))


func _tube(a: Vector3, b: Vector3, col: Color, dead: bool) -> Dictionary:
	var d: Vector3 = b - a
	var size := Vector2(5.0, d.length() + 5.0)
	var m: ShaderMaterial = _decal(TUBE, size, (a + b) * 0.5, 3, 0.006 * _tubes.size())
	(m.get_meta("node") as Node3D).rotation.y = atan2(d.x, d.z)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("dead", 1.0 if dead else 0.0)
	m.set_shader_parameter("seed", randf() * 40.0)
	var tb: Dictionary = {"a": a, "b": b, "m": m, "on": false, "dead": dead, "cd": 0.0, "col": col}
	_tubes.append(tb)
	return tb


func _drop_tubes(which: Array[Dictionary]) -> void:
	for tb: Dictionary in which:
		_tubes.erase(tb)
		var n: Node = (tb["m"] as ShaderMaterial).get_meta("node")
		if is_instance_valid(n):
			_ramp(tb["m"], "fade", 1.0, 0.0, 0.3).tween_callback(n.queue_free)


static func _to_seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := Vector2(p.x - a.x, p.z - a.z)
	var e := Vector2(b.x - a.x, b.z - a.z)
	return (q - e * clampf(q.dot(e) / maxf(e.length_squared(), 0.001), 0.0, 1.0)).length()


func _tick_tubes(delta: float) -> void:
	for tb: Dictionary in _tubes:
		tb["cd"] = float(tb["cd"]) - delta
		if bool(tb["on"]) and float(tb["cd"]) <= 0.0 and _to_seg(_pp(), tb["a"], tb["b"]) < 0.62:
			if _hit(8, global_position, "tube"):
				tb["cd"] = 0.8
				SFX.play("electric_hit", -4.0)


# --- 箭头灯道：往这边走 →，然后一道亮光冲过去 ---
func _lanes(n: int) -> void:
	_tell(["往这边走——", "跟着箭头，别乱跑。"].pick_random(), 1.6)
	body.pose("point")
	var step: float = 0.52
	_strafe(3.2, step * n + 0.6)
	var flip: int = randi() % 2
	for i: int in range(n):
		_after(0.15 + step * i, func() -> void:
			var across: bool = (i + flip) % 2 == 0
			var s: float = 1.0 if randf() < 0.5 else -1.0
			var dir: Vector3 = (Vector3.RIGHT if across else Vector3.BACK) * s
			var long: float = (HW if across else HD) * 2.0
			var at: Vector3 = Vector3(0, 0, clampf(_pp().z, -HD + 2.2, HD - 2.2)) if across else Vector3(clampf(_pp().x, -HW + 2.2, HW - 2.2), 0, 0)
			var from: Vector3 = at - dir * long * 0.5
			var col: Color = [SignBody.SUN, SignBody.ICE, SignBody.HOT][i % 3]
			var m: ShaderMaterial = _decal(LANE, Vector2(4.4, long), at, 3, 0.004 * i)
			var node: Node3D = m.get_meta("node")
			node.rotation.y = atan2(-dir.x, -dir.z) + PI
			m.set_shader_parameter("size", Vector2(4.4, long))
			m.set_shader_parameter("col", col)
			_ramp(m, "k", 0.0, 1.0, 0.95)
			SFX.play("lamp_ding", -8.0, 1.3 + 0.1 * i)
			_zone(Shape.RECT, from, dir, {"width": 4.4, "length": long}, 1.0, 16, "lane", func(_l: bool) -> void:
				ToyKit.snd("neon_whoosh", "arm_sweep", 0.0, 1.4)
				FX.add_trauma(0.22)
				_ramp(m, "go", 0.0, 1.0, 0.28)
				_ramp(m, "fade", 1.0, 0.0, 0.45, true).tween_callback(node.queue_free)))
	_after(0.15 + step * n + 0.95, func() -> void:
		body.pose("stand")
		_finish(1.0))


# --- 掉招牌：砸下来立着不走，然后一块接一块互相漏电；打倒一块，电就断在那儿 ---
func _drop_boards(n: int) -> void:
	_tell(["当心坠物！", "哎，头顶上那几块好像松了。"].pick_random(), 1.6)
	body.pose("raise")
	_boards.clear()
	var used: Array = BOARDS.duplicate()
	used.shuffle()
	var step: float = 0.34
	for i: int in range(n):
		_after(0.1 + step * i, func() -> void:
			var at: Vector3 = _inside(_pp(), 2.0)
			if i % 2 == 1:
				for _k: int in range(12):
					at = _inside(_aim(1 + i / 2 + _k), 2.0)
					if _boards.all(func(b: Dictionary) -> bool: return _flat_dist(b["at"], at) > 3.6):
						break
			_board(at, used[i % used.size()], i))
	var t: float = 0.1 + step * n + 1.0
	_after(t - 0.3, func() -> void: body.pose("write"))
	for r: int in range(3 if phase == 2 else 2):
		_after(t + 1.25 * r, func() -> void: _chain(r % 2 == 1))
	_after(t + 1.25 * (3 if phase == 2 else 2) + 0.1, func() -> void:
		for b: Dictionary in _boards:
			if is_instance_valid(b["n"]):
				(b["hit"] as BigTarget).off()
				_gone(b["n"], 0.3)
		_boards.clear()
		body.pose("stand")
		_finish(1.2))


func _board(at: Vector3, s: String, i: int) -> void:
	var col: Color = [SignBody.HOT, SignBody.ICE, SignBody.SUN][i % 3]
	var n := Node3D.new()
	var two: bool = s.contains("\n")
	ToyKit.part(ToyKit.box(2.5, 1.9 if two else 1.35, 0.6, 0.14), ToyKit.mat(SignBody.CASE, 0.06, {}, SignBody.LINE), Vector3(0, 1.35, 0), n)
	ToyKit.part(ToyKit.box(2.2, 1.6 if two else 1.05, 0.06, 0.10), ToyKit.mat(col.darkened(0.55), 0.0, {"pat": 4}), Vector3(0, 1.35, 0.31), n)
	ToyKit.part(ToyKit.box(0.22, 0.6, 0.22), ToyKit.mat(Color("#6a6388"), 0.04, {}, SignBody.LINE), Vector3(0, 0.2, 0), n)
	var l: Label3D = ToyKit.text(s, 0.62 if two else 0.85, Color("#fff6ea"), Color(col, 0.9))
	l.position = Vector3(0, 1.35, 0.38)
	n.add_child(l)
	_place(n, _ground(at) + Vector3.UP * 15.0)
	n.rotation = Vector3(-0.46, 0, randf_range(-0.5, 0.5))
	var tw: Tween = _tween_on(n)
	tw.tween_interval(0.35)
	tw.tween_property(n, "global_position:y", _ground(at).y, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "rotation:z", randf_range(-0.16, 0.16), 0.55)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.2}, 0.9, 14, "board", func(_l: bool) -> void:
		if not is_instance_valid(n):
			return
		_impact(at, 2.2, 0.25)
		FX.spawn_sparks(at + Vector3.UP, Vector3.UP, 16, col)
		var hit := BigTarget.new()
		n.add_child(hit)
		var b: Dictionary = {"at": at, "n": n, "hit": hit, "ok": true, "i": i}
		hit.setup(1.2, 2.6, func(_a: int, dir: Vector3) -> void:
			b["ok"] = false
			hit.off()
			SFX.play("metal_break", 0.0, 1.2)
			SFX.play("glass_break", -4.0, 1.2)
			FX.spawn_sparks(n.global_position + Vector3.UP * 1.4, dir + Vector3.UP, 22, col)
			_extras.erase(n)
			var t2: Tween = n.create_tween().set_parallel(true)
			t2.tween_property(n, "global_position", n.global_position + dir * 5.0 + Vector3.UP * 0.4, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			t2.tween_property(n, "rotation", Vector3(2.0 * dir.z, randf() * 3.0, -2.0 * dir.x), 0.45)
			t2.chain().tween_property(n, "scale", Vector3.ONE * 0.01, 0.2)
			t2.chain().tween_callback(n.queue_free))
		_boards.append(b))


func _chain(back: bool) -> void:
	var on: Array[Dictionary] = _boards.filter(func(b: Dictionary) -> bool: return bool(b["ok"]) and is_instance_valid(b["n"]))
	if on.size() < 2:
		return
	SFX.play("electric_hit", -2.0, 0.8)
	var pairs: Array = []
	for i: int in range(on.size() - 1):
		pairs.append([on[i], on[i + 1]])
	if back and on.size() > 3: # 第二下换个连法
		pairs = []
		for i: int in range(on.size()):
			pairs.append([on[i], on[(i + 2) % on.size()]])
	for pr: Array in pairs:
		var a: Vector3 = pr[0]["at"]
		var b: Vector3 = pr[1]["at"]
		var d: Vector3 = b - a
		var size := Vector2(2.4, d.length())
		var m: ShaderMaterial = _decal(BOLT, size, (a + b) * 0.5, 4, 0.35)
		var node: Node3D = m.get_meta("node")
		node.rotation.y = atan2(d.x, d.z)
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("seed", randf() * 90.0)
		m.set_shader_parameter("power", 0.2)
		_zone(Shape.RECT, a, d, {"width": 2.2, "length": d.length()}, 0.85, 14, "chain", func(_l: bool) -> void:
			if not is_instance_valid(node):
				return
			if not bool(pr[0]["ok"]) or not bool(pr[1]["ok"]):
				node.queue_free()
				return
			m.set_shader_parameter("power", 1.0)
			_ramp(m, "power", 1.0, 0.61, 0.24).tween_callback(node.queue_free))
	_after(0.85, func() -> void:
		ToyKit.snd("zap", "electric_break", 2.0, 1.1)
		FX.add_trauma(0.3))


# --- 滚动字幕：一个个大字排着队从画框外滚过去，字和字之间有空 ---
func _ticker() -> void:
	_tell("走过路过，不要错过——", 1.8)
	body.pose("point")
	var rows: Array[float] = [-9.6, -3.2, 3.2, 9.6]
	var pick: Array = TICKER.duplicate()
	pick.shuffle()
	var spd: float = 8.4 if phase == 1 else 9.6
	for r: int in range(rows.size()):
		var s: float = 1.0 if r % 2 == 0 else -1.0
		var dir := Vector3(-s, 0, 0)
		var line: String = String(pick[r])
		if s < 0.0: # 从左往右滚的，最后一个字先出来，读着才是顺的
			line = line.reverse()
		var z: float = rows[r]
		_after(0.2 + 0.25 * r, func() -> void: # 先在画框边上亮一条，告诉你从哪边来
			_zone(Shape.RECT, Vector3(s * (HW - 0.2), 0, z), dir, {"width": 2.6, "length": 7.0}, 0.9, 0, "ticker")
			SFX.play("lamp_ding", -10.0, 1.1 + 0.1 * r))
		var pos: float = 0.0
		for w: int in range(2):
			for i: int in range(line.length()):
				var ch: String = line[i]
				var col: Color = [SignBody.HOT, SignBody.SUN, SignBody.ICE, SignBody.SUN][r]
				_after(1.05 + 0.25 * r + pos / spd, func() -> void:
					_proj(_block(ch, col), _ground(Vector3(s * (HW + 1.6), 0, z)), {"vel": dir * spd, "radius": 1.05, "dmg": 13, "key": "ticker", "life": (HW * 2.0 + 3.0) / spd, "ghost": true}))
				pos += 2.5
			pos += 6.4 # 空一段，从这儿钻
	_strafe(3.0, 3.4)
	_after(3.6, func() -> void:
		body.pose("stand")
		_finish(1.2))


func _block(ch: String, col: Color) -> Node3D:
	var n := Node3D.new()
	ToyKit.part(ToyKit.box(2.1, 2.1, 0.5, 0.16), ToyKit.mat(Color("#1a1233"), 0.06, {}, col.darkened(0.25)), Vector3(0, 1.1, 0), n)
	var l: Label3D = ToyKit.text(ch, 1.75, col.lightened(0.25), Color(col, 0.8))
	l.position = Vector3(0, 1.1, 0.30)
	n.add_child(l)
	n.rotation.x = -0.42 # 仰着脸给镜头看
	return n


# --- 砸牌子：抡着「拆」字牌跳过来砸 ---
func _slam(left: int) -> void:
	if left == (4 if phase == 2 else 3):
		_tell(["拆！", "拆拆拆！"].pick_random(), 1.2)
	body.pose("raise")
	var at: Vector3 = _inside(_pp(), 1.5)
	var last: bool = left == 1
	var r: float = 3.0 if not last else 4.2
	if last:
		_box_in(4 if phase == 2 else 3)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r}, 0.78 if not last else 0.95, 18, "slam")
	_after(0.34 if not last else 0.5, func() -> void:
		_move_to(_inside(at + Vector3(0, 0, -1.5), 0.6), 0.42, 4.0, func() -> void:
			body.snap("slam")
			_squash = 1.0
			_impact(at, r, 0.4 if not last else 0.7)
			FX.spawn_sparks(at + Vector3.UP * 0.5, Vector3.UP, 26, SignBody.SUN)
			if phase == 2 or last: # 灯泡崩出来
				for i: int in range(10):
					var a: float = TAU * (i + 0.5) / 10.0
					var v := Vector3(cos(a), 0, sin(a))
					_proj(ToyKit.part(ToyKit.ball(0.34, 1.0, 10), ToyKit.mat(Color("#fff0a0"), 0.05, {"pat": 4}, Color("#ff9a3a")), Vector3.ZERO, null), at + v * 1.6 + Vector3.UP * 0.8, {"vel": v * 9.0, "radius": 0.36, "dmg": 10, "key": "bulb", "life": 1.6, "on_end": func(p: Vector3) -> void: FX.spawn_sparks(p, Vector3.UP, 6, SignBody.SUN)})
			_after(0.26, func() -> void:
				if left > 1:
					_slam(left - 1)
				else:
					_finish(1.7))))


# === 大招：全街停电 ===
func _make_wires(r: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	var off: float = randf_range(-2.0, 2.0)
	match r % 4:
		0: # 竖着四根
			for i: int in range(4):
				var x: float = -13.5 + 9.0 * i + off
				out.append(Vector4(x, -HD, x + randf_range(-3, 3), HD))
		1: # 从玩家脚边散开
			var c := Vector2(clampf(_pp().x, -12, 12), clampf(_pp().z, -8, 8))
			var a0: float = randf() * TAU
			for i: int in range(5):
				var v: Vector2 = Vector2.from_angle(a0 + TAU * i / 5.0) * 32.0
				out.append(Vector4(c.x, c.y, c.x + v.x, c.y + v.y))
		2: # 横三根加一根斜的
			for i: int in range(3):
				var z: float = -8.0 + 8.0 * i + off * 0.6
				out.append(Vector4(-HW, z, HW, z))
			out.append(Vector4(-HW, -HD, HW, HD) if randf() < 0.5 else Vector4(-HW, HD, HW, -HD))
		3: # 折线
			var p := Vector2(-HW, randf_range(-8, 8))
			for i: int in range(6):
				var q := Vector2(-HW + 6.0 * (i + 1), (9.0 if i % 2 == 0 else -9.0) + randf_range(-2, 2))
				out.append(Vector4(p.x, p.y, q.x, q.y))
				p = q
	return out


func _ultimate() -> void:
	body.pose("off")
	SFX.play("light_off", 3.0)
	_dark = _cover(BLACK, 5, 10.0, 0.02)
	var m: ShaderMaterial = _dark
	_ramp(m, "dark", 0.0, 1.0, 0.16)
	sb().power = 0.0
	for p: Dictionary in _projs: # 字幕也跟着灭了，掉一地
		if is_instance_valid(p["node"]):
			FX.spawn_sparks((p["node"] as Node3D).global_position + Vector3.UP, Vector3.UP, 10, SignBody.SUN)
			(p["node"] as Node3D).queue_free()
	_projs.clear()
	_tell("……咦，谁把电掐了？", 1.6)
	_switch = SignSwitch.new()
	var best: Vector3 = Vector3.ZERO
	for i: int in range(30):
		best = _rand_spot(4.0)
		if _flat_dist(best, _pp()) > 6.5 and best.z < 7.0:
			break
	_place(_switch, _ground(best))
	_switch.done.connect(_power_back)
	var n: int = 5 if phase == 2 else 4
	var step: float = 1.72 if phase == 2 else 1.95
	_strafe(2.6, step * n)
	var base: int = randi() % 4
	for r: int in range(n):
		_after(0.7 + step * r, func() -> void:
			_wires = _make_wires(base + r)
			var arr := _wires.duplicate()
			arr.resize(6)
			m.set_shader_parameter("w", arr)
			m.set_shader_parameter("n", _wires.size())
			m.set_shader_parameter("boom", 0.0)
			SFX.play("electric_hit", 0.0, 0.8 + 0.08 * r)
			var tw: Tween = _tween_on(m.get_meta("node"))
			var show := func(k: float) -> void: m.set_shader_parameter("show", k)
			tw.tween_method(show, 0.0, 1.0, 0.06)
			tw.tween_method(show, 1.0, 0.3, 0.05)
			tw.tween_method(show, 0.3, 1.0, 0.05)
			tw.tween_interval(0.34)
			tw.tween_method(show, 1.0, 0.0, 0.10))
		_after(0.7 + step * r + step * 0.70, func() -> void:
			var close: float = 99.0
			for q: Vector4 in _wires:
				close = minf(close, _to_seg(_pp(), Vector3(q.x, 0, q.y), Vector3(q.z, 0, q.w)))
			if close < 1.62:
				_hit(20, _pp(), "wire")
			FX.add_trauma(0.5)
			ToyKit.snd("zap", "electric_break", 3.0, 0.75)
			_ramp(m, "boom", 1.0, 0.0, 0.32))
	_after(0.7 + step * n + 0.15, func() -> void:
		_lights_on()
		_tell("来电了来电了，接着营业。", 1.6)
		_finish(2.6)
		body.pose("limp"))


func _lights_on() -> void:
	sb().power = 1.0
	SFX.play("light_on", 2.0)
	if _dark != null and is_instance_valid(_dark.get_meta("node")):
		var n: Node = _dark.get_meta("node")
		_ramp(_dark, "dark", 1.0, 0.0, 0.2).tween_callback(n.queue_free)
	_dark = null
	if is_instance_valid(_switch):
		_switch.leave()


func _power_back() -> void:
	if _dark == null or _state == State.DEAD:
		return
	_extras.erase(_switch)
	_lights_on()
	_stunned(5.0, "电压太高", "短路！", "别、别一下全推上去——", "短路")
	sb().power = 0.15
	SFX.play("electric_break", 5.0, 0.7)
	for i: int in range(5):
		_after(0.25 * i, func() -> void: FX.spawn_sparks(global_position + Vector3(randf_range(-1.2, 1.2), randf_range(1.0, 4.0), 0.5), Vector3.UP, 24, SignBody.SUN))
	_after(4.6, func() -> void: sb().power = 1.0)


# === 每帧 ===
func _on_tick(delta: float) -> void:
	_tick_tubes(delta)
	if _dark != null:
		_dark.set_shader_parameter("me", Vector2(_pp().x, _pp().z))
	if _state == State.CHASE and sb().power < 0.9 and _dark == null:
		sb().power = 1.0


func _travel(to: Vector3) -> void:
	# 灯灭在这儿、亮在那儿：蹦过去
	SFX.play("metal_hit", -5.0, 0.8)
	_move_to(to, 0.5, 2.2, func() -> void:
		_squash = 0.6
		SFX.play("metal_hit", -2.0, 0.7)
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	_tubes.clear()
	_boards.clear()
	_dark = null
	if body != null:
		sb().power = 1.0


func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	sb().say("停业")
	sb().power = 0.12

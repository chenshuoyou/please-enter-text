class_name InkerBoss
extends ToyBoss
## 主笔：蘸水笔成精。
## 招式：拟声词（轰砰咚砸下来，立着，再喊一嗓子；打飞的字会砸回他身上）/ 速度线冲刺 / 对白框 / 甩墨 / 大特写（二阶段）。
## 大招：赶稿。整个场地变成一页漫画，按格子上的号码一格格撕掉；他趴在最后一格赶稿，打断他就画歪了。

const PAGE := preload("res://boss/grand/inker/page.gdshader")
const SPEED := preload("res://boss/grand/inker/speed.gdshader")
const WORDS := ["轰", "砰", "咚", "哐", "咣", "锵", "啪"]

var _page: ShaderMaterial = null
var _torn: Array[float] = [0, 0, 0, 0, 0, 0]
var _void_cd: float = 0.0
var _poke: int = 0
var _drawing: bool = false
var _drip: float = 0.0


func _init() -> void:
	kind = "主笔"
	src_prefix = "inker"
	art_dir = "res://boss/art_boss/inker"
	sprite_height = 5.0
	hit_radius = 1.45
	move_speed = 3.6
	keep_dist = 5.4
	zone_tint = Color("#3a1f8a")
	ult_name = "通宵赶稿"
	ult_sub = "看号码，按顺序撕"
	last_words = "……下期……停刊……"


func _make_body() -> ToyBody:
	return InkerBody.new()


func ib() -> InkerBody:
	return body as InkerBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.9, func() -> void: _tell("别动，这一格正好缺个挨打的。", 2.0))


func _on_phase2() -> void:
	ib().mad = 1.0
	_tell("编辑说了，今晚必须交！", 2.0)
	body.pose("raise")
	_after(1.2, func() -> void: body.pose("stand"))


func _impact_sound(_r: float) -> void:
	SFX.play("land_thud", 0.0, 0.9 + randf() * 0.15)


func _choose(dist: float) -> String:
	var w: Dictionary = {"words": 1.3, "speed": 1.1, "bubble": 1.0, "ink": 1.0}
	if phase == 2:
		w["zoom"] = 1.3
	if dist > 9.0:
		w["speed"] = 1.7
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"words":
			_words(5 if phase == 2 else 4)
		"speed":
			_speed(4 if phase == 2 else 3)
		"bubble":
			_bubbles(6 if phase == 2 else 4)
		"ink":
			_ink()
		"zoom":
			_zoom(3)
		_:
			_finish(0.5)


# --- 拟声词：字砸下来立在那儿抖，抖完朝四边喊出去。字能打，打飞的方向是他 ---
func _words(n: int) -> void:
	_tell(["拟声词，要大！", "这一页太安静了。"].pick_random(), 1.6)
	body.pose("raise")
	var bag: Array = WORDS.duplicate()
	bag.shuffle()
	var live: Array[Dictionary] = []
	var step: float = 0.48
	for i: int in range(n):
		_after(0.1 + step * i, func() -> void:
			var at: Vector3 = _inside(_pp(), 2.2)
			if i % 2 == 1:
				at = _inside(_aim(1 + i / 2), 2.2)
			_word_drop(at, bag[i], i, live))
	var t: float = 0.1 + step * n + 1.0
	for i: int in range(n):
		_after(t + 0.42 * i, func() -> void:
			if i < live.size():
				_shout(live[i], (i % 2 == 1) != (phase == 2 and i % 3 == 0)))
	_after(t - 0.2, func() -> void: body.pose("point"))
	_after(t + 0.42 * n + 0.75, func() -> void:
		body.pose("stand")
		_finish(1.2))


func _star(r: float, k: int, inner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in range(k * 2):
		var a: float = TAU * i / (k * 2)
		var q: float = r * (1.0 if i % 2 == 0 else inner) * (1.0 + 0.10 * sin(i * 2.4))
		out.append(Vector2(cos(a), sin(a)) * q)
	return out


func _word_drop(at: Vector3, ch: String, i: int, live: Array[Dictionary]) -> void:
	var n := Node3D.new()
	var col: Color = [Color("#ffd93b"), Color("#fdf7ea"), Color("#35c6d6")][i % 3]
	ToyKit.part(ToyKit.extrude(_star(2.1, 11, 0.74), 0.34), ToyKit.mat(col, 0.09, {}, InkerBody.INK), Vector3(0, 1.75, 0), n)
	var l: Label3D = ToyKit.text(ch, 2.5, InkerBody.INK if i % 3 != 1 else InkerBody.HOT, Color.WHITE)
	l.position = Vector3(0, 1.75, 0.24)
	l.rotation.z = 0.12
	n.add_child(l)
	_place(n, _ground(at) + Vector3.UP * 16.0)
	n.rotation = Vector3(-0.55, 0, randf_range(-0.4, 0.4))
	var tw: Tween = _tween_on(n)
	tw.tween_interval(0.40)
	tw.tween_property(n, "global_position:y", _ground(at).y + 0.1, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.7}, 0.85, 16, "word", func(_l: bool) -> void:
		if not is_instance_valid(n):
			return
		_impact(at, 2.7, 0.32)
		ToyKit.snd("word_slam", "ball_slam", 1.0, 0.85 + 0.06 * i)
		n.scale = Vector3(1.35, 0.6, 1.0)
		_tween_on(n).tween_property(n, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var hit := BigTarget.new()
		n.add_child(hit)
		var d: Dictionary = {"n": n, "at": at, "hit": hit, "ok": true, "i": i}
		live.append(d)
		hit.setup(1.7, 3.4, func(_a: int, _dir: Vector3) -> void:
			if not bool(d["ok"]):
				return
			d["ok"] = false
			hit.off()
			_throw_back(n, ch)))


## 把字打回去
func _throw_back(n: Node3D, _ch: String) -> void:
	SFX.play("paper_slam", 2.0, 1.2)
	FX.trigger_hitstop(0.05)
	FX.spawn_sparks(n.global_position + Vector3.UP * 1.6, Vector3.UP, 14, Color.WHITE)
	_extras.erase(n)
	var from: Vector3 = n.global_position
	var tw: Tween = n.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(self):
			n.global_position = from.lerp(global_position + Vector3.UP * 1.4, k) + Vector3.UP * sin(k * PI) * 2.0
		n.rotation.z += 0.45, 0.0, 1.0, 0.36)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and _state != State.DEAD:
			FX.add_trauma(0.35)
			SFX.play("land_thud", 2.0, 1.3)
			FX.spawn_sparks(global_position + Vector3.UP * 2.0, Vector3.UP, 26, InkerBody.INK)
			body.kick("pen", Vector3(-7.0, 0, randf_range(-6, 6)))
			_squash = 0.7
			take_damage(maxi(1, roundi(max_hp * 0.008)), Vector3.BACK, global_position, "拟声词", true)
		n.queue_free())


func _shout(d: Dictionary, diag: bool) -> void:
	if not bool(d["ok"]) or not is_instance_valid(d["n"]):
		return
	var n: Node3D = d["n"]
	var tw: Tween = _tween_on(n)
	tw.tween_property(n, "scale", Vector3(1.28, 1.28, 1.28), 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_IN)
	for j: int in range(4):
		var a: float = PI * 0.5 * j + (PI * 0.25 if diag else 0.0)
		_zone(Shape.RECT, d["at"], Vector3(cos(a), 0, sin(a)), {"width": 2.4, "length": 9.0}, 0.68, 15, "shout", func(_l: bool) -> void:
			if j > 0 or not is_instance_valid(n):
				return
			d["ok"] = false
			(d["hit"] as BigTarget).off()
			ToyKit.snd("word_shout", "bomb_small", 0.0, 1.1)
			FX.add_trauma(0.22)
			for q: int in range(4):
				var b: float = PI * 0.5 * q + (PI * 0.25 if diag else 0.0)
				_dash_lines((d["at"] as Vector3), Vector3(cos(b), 0, sin(b)), 9.0, 2.0)
			_gone(n, 0.16))


## 一道白底黑线闪一下就没
func _dash_lines(from: Vector3, dir: Vector3, long: float, wide: float, hold: float = 0.10) -> ShaderMaterial:
	var m: ShaderMaterial = _decal(SPEED, Vector2(wide, long), from + dir * long * 0.5, 4, 0.03)
	var node: Node3D = m.get_meta("node")
	node.rotation.y = atan2(-dir.x, -dir.z) + PI
	m.set_shader_parameter("size", Vector2(wide, long))
	m.set_shader_parameter("k", 1.0)
	var tw: Tween = node.create_tween()
	tw.tween_interval(hold)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.22)
	tw.tween_callback(node.queue_free)
	return m


# --- 速度线：先画线，再顺着线冲过去，一路滴墨 ---
func _speed(left: int) -> void:
	if left == (4 if phase == 2 else 3):
		_tell(["速度线——走你！", "这一下要有速度感。"].pick_random(), 1.4)
	var dir: Vector3 = _lev(_dir_to(_pp()))
	var far: Vector3 = _inside(global_position + dir * (_flat_dist(global_position, _pp()) + 5.5), 1.2)
	var from: Vector3 = global_position
	var long: float = maxf(_flat_dist(from, far), 4.0)
	dir = _lev(far - from)
	body.look = dir
	body.turn_max = PI
	body.pose("write")
	SFX.play("chalk_draw", -4.0, 1.5)
	_zone(Shape.RECT, from, dir, {"width": 3.4, "length": long + 1.5}, 0.72, 17, "speed")
	_after(0.72, func() -> void:
		body.snap("dash")
		SFX.play("dash_whoosh", 2.0, 0.9)
		_dash_lines(from, dir, long + 1.5, 3.2, 0.16)
		FX.add_trauma(0.25)
		_move_to(far, 0.17, 0.0, func() -> void:
			_squash = 0.7
			body.pose("stand")
			for i: int in range(2):
				var p: Vector3 = from.lerp(far, 0.3 + 0.35 * i)
				_pool(p, 1.4, 3.5, InkerBody.INK, 0, "ink", 0.45)
			_after(0.22, func() -> void:
				if left > 1:
					_speed(left - 1)
				else:
					body.turn_max = 0.65
					_finish(1.1)))) 


# --- 对白框：慢慢飘过来，憋不住就炸成一圈感叹号 ---
func _bubbles(n: int) -> void:
	_tell(["来，念台词。", "对白太长，删了它。"].pick_random(), 1.6)
	body.pose("point")
	_strafe(3.2, 0.5 * n + 0.8)
	var lines: Array = ["喂！", "可恶", "什么", "哈？", "纳尼", "受死"]
	lines.shuffle()
	for i: int in range(n):
		_after(0.15 + 0.46 * i, func() -> void:
			var b: Node3D = _balloon(lines[i % lines.size()])
			SFX.play("item_popup", -3.0, 0.8 + 0.08 * i)
			var a: float = TAU * i / n + randf()
			var v0: Vector3 = (_dir_to(_pp()) + Vector3(cos(a), 0, sin(a)) * 0.9).normalized() * 5.6
			_proj(b, global_position + Vector3.UP * 2.2, {"vel": v0, "radius": 1.0, "dmg": 11, "key": "bubble", "life": 2.5, "steer": func(p: Dictionary, delta: float) -> void:
				var node: Node3D = p["node"]
				var want: Vector3 = _lev(_pp() - node.global_position) * 5.0
				want.y = (_ground(node.global_position).y + 1.0 - node.global_position.y) * 2.0
				p["vel"] = (p["vel"] as Vector3).lerp(want, 1.0 - exp(-1.5 * delta))
				var k: float = float(p["t"])
				var f: float = 1.0 + (0.10 * sin(k * 34.0) + (k - 1.7) * 0.5 if k > 1.7 else 0.0)
				node.scale = Vector3.ONE * f * minf(1.0, k * 5.0),
			"on_end": func(at: Vector3) -> void:
				ToyKit.snd("bubble_pop", "card_shatter", -2.0, 1.2)
				_ring_marks(at)}))
	_after(0.15 + 0.46 * n + 2.2, func() -> void:
		body.pose("stand")
		_finish(1.2))


func _balloon(s: String) -> Node3D:
	var n := Node3D.new()
	var m: ShaderMaterial = ToyKit.mat(Color.WHITE, 0.10, {"dark": Color("#d9d2e6")}, InkerBody.INK)
	var o: MeshInstance3D = ToyKit.part(ToyKit.ball(1.0, 0.74, 18), m, Vector3.ZERO, n)
	o.scale = Vector3(1.35, 1.0, 0.5)
	var tail: MeshInstance3D = ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-0.30, 0.2), Vector2(0.22, 0.2), Vector2(-0.55, -0.62)]), 0.2), m, Vector3(-0.30, -0.70, 0), n)
	tail.rotation.z = -0.1
	var l: Label3D = ToyKit.text(s, 0.92, InkerBody.INK)
	l.position = Vector3(0, 0.0, 0.56)
	n.add_child(l)
	n.rotation.x = -0.55
	n.scale = Vector3.ONE * 0.05
	return n


func _ring_marks(at: Vector3) -> void:
	var k: int = 8 if phase == 1 else 10
	var off: float = randf() * TAU
	FX.spawn_sparks(at, Vector3.UP, 12, Color.WHITE)
	for i: int in range(k):
		var a: float = off + TAU * i / k
		var v := Vector3(cos(a), 0, sin(a))
		var b := Node3D.new()
		var m: ShaderMaterial = ToyKit.mat(InkerBody.INK, 0.09, {}, Color.WHITE)
		ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-0.20, 0.75), Vector2(0.20, 0.75), Vector2(0.09, -0.25), Vector2(-0.09, -0.25)]), 0.2), m, Vector3.ZERO, b)
		ToyKit.part(ToyKit.ball(0.15, 1.0, 10), m, Vector3(0, -0.52, 0), b)
		var hold := Node3D.new()
		hold.add_child(b)
		b.rotation = Vector3(-PI * 0.5, 0, 0)
		hold.rotation.y = atan2(v.x, v.z) + PI
		_proj(hold, Vector3(at.x, _ground(at).y + 0.9, at.z), {"vel": v * 9.5, "radius": 0.36, "dmg": 10, "key": "mark", "life": 1.5})


# --- 甩墨：瓶子一抡，三扇墨，落地成黏糊糊的一滩 ---
func _ink() -> void:
	_tell(["哎呀，手滑。", "留白太多，补点黑。"].pick_random(), 1.4)
	var n: int = 3 if phase == 1 else 4
	var step: float = 0.62
	for i: int in range(n):
		_after(0.1 + step * i, func() -> void:
			body.pose("splash")
			var dir: Vector3 = _lev(_dir_to(_pp()))
			if i == n - 1 and phase == 2: # 最后一下转一圈
				for j: int in range(3):
					_splash(dir.rotated(Vector3.UP, TAU / 3.0 * j), 0.95)
				return
			_splash(dir.rotated(Vector3.UP, [0.0, 0.35, -0.35, 0.0][i]), 0.80))
	_after(0.1 + step * n + 0.9, func() -> void:
		body.pose("stand")
		_finish(1.3))


func _splash(dir: Vector3, sec: float) -> void:
	var from: Vector3 = global_position
	_zone(Shape.CONE, from, dir, {"radius": 13.5, "half_angle": 0.40}, sec, 16, "ink", func(_l: bool) -> void:
		ToyKit.snd("ink_splash", "flood_rise", -2.0, 1.6)
		_squash = 0.5
		FX.add_trauma(0.25)
		for i: int in range(11):
			var a: float = randf_range(-0.38, 0.38)
			var d: float = randf_range(3.0, 13.0)
			var to: Vector3 = _inside(from + dir.rotated(Vector3.UP, a) * d, 0.5)
			var blob: MeshInstance3D = ToyKit.part(ToyKit.ball(0.34, 1.0, 10), ToyKit.mat(InkerBody.INK, 0.03, {"dark": Color("#0b0812")}, Color("#5b4b8c")), Vector3.ZERO, null)
			blob.scale = Vector3.ONE * randf_range(0.6, 1.5)
			_lob(blob, from + Vector3.UP * 2.6, _ground(to), 0.22 + d * 0.02, func(p: Vector3) -> void:
				if i % 4 == 0:
					_pool(p, randf_range(1.1, 1.8), 4.0, InkerBody.INK, 0, "ink", 0.45)
				FX.spawn_sparks(p, Vector3.UP, 5, InkerBody.INK)))


# --- 大特写：横着一整条，一双眼睛瞪过来。三条里两条要命 ---
func _zoom(rounds: int) -> void:
	_tell("给个大特写！", 1.4)
	body.pose("point")
	_strafe(3.0, 1.2 * rounds)
	var last: int = -1
	for r: int in range(rounds):
		var safe: int = randi() % 3
		while safe == last:
			safe = randi() % 3
		last = safe
		var keep: int = safe
		_after(0.15 + 1.25 * r, func() -> void:
			var wide: float = HD * 2.0 / 3.0
			SFX.play("card_slide", 0.0, 0.8 + 0.1 * r)
			for j: int in range(3):
				if j == keep:
					continue
				var z: float = -HD + wide * (j + 0.5)
				var s: float = 1.0 if (j + r) % 2 == 0 else -1.0
				var m: ShaderMaterial = _decal(SPEED, Vector2(wide - 0.3, HW * 2.0), Vector3(0, 0, z), 2, 0.01)
				var node: Node3D = m.get_meta("node")
				node.rotation.y = -PI * 0.5 * s
				m.set_shader_parameter("size", Vector2(wide - 0.3, HW * 2.0))
				m.set_shader_parameter("eyes", 1.0 if s > 0.0 else 0.0)
				m.set_shader_parameter("fade", 0.92)
				_ramp(m, "k", 0.0, 1.0, 0.22)
				_zone(Shape.RECT, Vector3(-s * HW, 0, z), Vector3(s, 0, 0), {"width": wide - 0.3, "length": HW * 2.0}, 1.05, 18, "zoom", func(_l: bool) -> void:
					_ramp(m, "glare", 0.0, 1.0, 0.08)
					ToyKit.snd("zoom_hit", "page_split", 0.0, 0.8)
					FX.add_trauma(0.35)
					var tw: Tween = node.create_tween()
					tw.tween_interval(0.12)
					tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 0.92, 0.0, 0.16)
					tw.tween_callback(node.queue_free)))
	_after(0.15 + 1.25 * rounds + 0.2, func() -> void:
		body.pose("stand")
		_finish(1.3))


# === 大招：赶稿 ===
static func panel_at(p: Vector3) -> int:
	var dv: float = p.x * 0.075
	var low: bool = p.z > dv
	var a: float = -5.5 - p.z * 0.20 if low else -6.0 + p.z * 0.18
	var b: float = 6.6 + p.z * 0.14 if low else 5.8 - p.z * 0.17
	return (0 if p.x < a else (1 if p.x < b else 2)) + (3 if low else 0)


static func panel_mid(i: int) -> Vector3:
	return [Vector3(-12.6, 0, -7.0), Vector3(-0.2, 0, -6.6), Vector3(12.4, 0, -6.0), Vector3(-12.4, 0, 6.2), Vector3(0.5, 0, 6.6), Vector3(12.8, 0, 7.0)][i]


func _ultimate() -> void:
	_poke = 0
	body.pose("raise")
	_new_page(1, 2 if phase == 2 else 1)


func _order(n: int) -> Array:
	if n == 1 and phase == 1:
		return [0, 1, 2, 3, 4, 5] if randf() < 0.5 else [2, 1, 0, 5, 4, 3]
	return [[0, 4, 2, 3, 1, 5], [3, 1, 5, 4, 0, 2], [5, 0, 4, 2, 3, 1], [1, 3, 2, 0, 5, 4]].pick_random()


func _new_page(no: int, total: int) -> void:
	var order: Array = _order(no)
	var end: int = order[5]
	_torn = [0, 0, 0, 0, 0, 0]
	var m: ShaderMaterial = _cover(PAGE, 1, 0.0, -0.03)
	var zero: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	m.set_shader_parameter("prog", zero)
	m.set_shader_parameter("torn", zero)
	_page = m
	_ramp(m, "show", 0.0, 1.0, 0.45)
	ToyKit.snd("page_turn", "page_crumple", 1.0, 0.9)
	_tell("第 %d 页，按号码来——" % no if total > 1 else "六格，一格都不许剩！", 1.8)
	var nums: Array[Node3D] = []
	for i: int in range(6): # 格子上的号码
		var l: Label3D = ToyKit.text(str(i + 1), 4.2, InkerBody.INK if i < 5 else InkerBody.HOT, Color.WHITE, 3)
		l.rotation = Vector3(-PI * 0.5, 0, 0)
		_place(l, _ground(panel_mid(order[i])) + Vector3.UP * (ground_y + 0.02))
		l.scale = Vector3.ONE * 0.01
		var tw: Tween = _tween_on(l)
		tw.tween_interval(0.25 + 0.07 * i)
		tw.tween_property(l, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		nums.append(l)
	_move_to(_inside(panel_mid(end) + Vector3(0, 0, -1.2), 1.0), 0.5, 3.0, func() -> void:
		_squash = 0.6
		_drawing = true
		body.pose("write"))
	var step: float = [1.28, 1.02, 0.94][(no - 1) + (1 if phase == 2 else 0)]
	var first: float = 1.0
	for i: int in range(5):
		var id: int = order[i]
		_after(first + step * i, func() -> void:
			SFX.play("chalk_draw", -2.0, 1.0 + 0.12 * i)
			var tw: Tween = _tween_on(m.get_meta("node"))
			tw.tween_method(func(k: float) -> void: _set_arr(m, "prog", id, k), 0.0, 1.0, step * 0.96))
		_after(first + step * (i + 1), func() -> void:
			_tear(m, id)
			_gone(nums[i], 0.1))
	_after(first + step * 5 + 0.35, func() -> void:
		_drawing = false
		_page = null
		var node: Node = m.get_meta("node")
		_gone(nums[5], 0.15)
		_ramp(m, "show", 0.72, 0.0, 0.3, true).tween_callback(node.queue_free)
		if no < total:
			_new_page(no + 1, total)
			return
		ib().tired = 1.0
		body.pose("limp")
		_tell("交……交稿了……", 2.0)
		_finish(2.8))


func _set_arr(m: ShaderMaterial, key: String, i: int, v: float) -> void:
	var a: Array = m.get_shader_parameter(key)
	a[i] = v
	m.set_shader_parameter(key, a)


func _tear(m: ShaderMaterial, id: int) -> void:
	_torn[id] = 1.0
	_set_arr(m, "torn", id, 1.0)
	ToyKit.snd("page_rip", "paper_rip_big", 2.0, 0.95 + randf() * 0.15)
	FX.add_trauma(0.4)
	if panel_at(_pp()) == id:
		_hit(20, _pp() + Vector3(0, 0, -1), "tear")
		_void_cd = 0.9
	var mid: Vector3 = _ground(panel_mid(id))
	for i: int in range(9): # 纸片飞起来
		var s := Node3D.new()
		var w: float = randf_range(0.8, 2.2)
		ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-w, -w * 0.6), Vector2(w * 0.8, -w * 0.7), Vector2(w, w * 0.5), Vector2(0.1, w * 0.35), Vector2(-w * 0.8, w * 0.7)]), 0.04), ToyKit.mat(InkerBody.PAPER, 0.05, {}, InkerBody.INK), Vector3.ZERO, s)
		_place(s, mid + Vector3(randf_range(-4, 4), 0.3, randf_range(-3.5, 3.5)))
		s.rotation = Vector3(-1.4, randf() * TAU, 0)
		var tw: Tween = s.create_tween().set_parallel(true)
		tw.tween_property(s, "global_position", s.global_position + Vector3(randf_range(-4, 4), randf_range(6, 11), randf_range(-4, 1)), 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(s, "rotation", s.rotation + Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5)), 0.75)
		tw.chain().tween_property(s, "scale", Vector3.ONE * 0.01, 0.2)
		tw.chain().tween_callback(s.queue_free)


## 趴在最后一格赶稿的时候挨够打：画歪了
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	if not ok or not _drawing or _state != State.ATTACK:
		return ok
	_poke += 1
	body.kick("pen", Vector3(0, 0, randf_range(-5, 5)))
	if _poke >= 14:
		_drawing = false
		ib().tired = 1.0
		_stunned(3.8, "手一抖", "画歪了！", "啊——！整页重画！", "画歪了")
	return ok


func counter_spot() -> Array:
	return [global_position + Vector3(0, 0, 2.2), global_position, true] if _drawing else []


# === 每帧 ===
func _on_tick(delta: float) -> void:
	_void_cd -= delta
	if _page != null and _void_cd <= 0.0 and _torn[panel_at(_pp())] > 0.5:
		if _hit(8, _pp(), "void"):
			_void_cd = 0.8
	if _state == State.CHASE and body.speed > 1.5: # 走路滴墨点
		_drip -= delta
		if _drip <= 0.0:
			_drip = 0.35
			FX.spawn_sparks(global_position + Vector3.UP * 0.1, Vector3.UP, 3, InkerBody.INK)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if ib() == null:
		return
	if _state == State.CHASE or _state == State.CUT:
		ib().tired = move_toward(ib().tired, 0.0, delta * 3.0)


func _travel(to: Vector3) -> void: # 赶路也是一道速度线
	var from: Vector3 = global_position
	var d: Vector3 = _lev(to - from)
	body.turn_max = PI
	body.look = d
	body.snap("dash")
	SFX.play("dash_whoosh", -3.0, 1.2)
	_dash_lines(from, d, _flat_dist(from, to), 1.6, 0.12)
	_move_to(to, 0.24, 0.3, func() -> void:
		body.turn_max = 0.65
		body.pose("stand")
		_squash = 0.5
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	_page = null
	_drawing = false
	_torn = [0, 0, 0, 0, 0, 0]
	if body != null:
		body.turn_max = 0.65


func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	ib().tired = 1.0

class_name GridBoss
extends GrandBoss
## 格子巨人：三原色方块拼的大块头，地上的格子就是它的武器。
## 招式：点名（喊红，红格就炸）/ 十字重拳 / 胸炮 / 拆开再合体 / 分块（一刀一刀把地方切小）；大招：方块雨。

const NAMES := ["白", "红", "黄", "蓝"]
const COLS := [Color("#f4f1e8"), Color("#e2231a"), Color("#f7c900"), Color("#2f62e0")]
const SHAPES := [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)]]


func _init() -> void:
	kind = "格子巨人"
	src_prefix = "gridman"
	art_dir = "res://boss/art_boss/grid"
	sprite_height = 5.4
	hit_radius = 1.9
	move_speed = 3.2
	keep_dist = 3.6
	pose_scale = {"slam": 0.98, "open": 0.97, "burst": 1.0}
	zone_tint = Color("#e2231a")
	ult_name = "方块雨"
	ult_sub = "站到没影子的格子里"


var _made: GridBody


func _toy_body() -> ToyBody:
	if _made == null:
		_made = GridBody.new()
	return _made


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("你，站歪了。", 2.0))


func _on_phase2() -> void:
	_set_pose("burst")
	_say("横！平！竖！直！", 1.9, Color("#f7c900"))


func _choose(dist: float) -> String:
	if dist < 5.2:
		return _pick({"fist": 1.3, "burst": 0.9, "call": 0.9, "cannon": 0.5, "divide": 0.9})
	return _pick({"call": 1.3, "cannon": 1.1, "burst": 0.8, "fist": 0.6, "divide": 1.1})


func _attack(id: String) -> void:
	match id:
		"call":
			_call_color()
		"fist":
			_fist()
		"cannon":
			_cannon()
		"burst":
			_burst()
		"divide":
			_divide()
		_:
			_finish(0.5)


func _cells() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var s: float = WorldDefs.CELL
	for x: int in range(-5, 5):
		for z: int in range(-4, 4):
			var c := Vector3((x + 0.5) * s, 0.0, (z + 0.5) * s)
			if absf(c.x) < HW + 1.0 and absf(c.z) < HD + 1.0:
				out.append(c)
	return out


## 一格方形预警，正好盖住地上的那一格
func _cell_zone(c: Vector3, sec: float, dmg: int, key: String, col: Color, cb: Callable = Callable()) -> void:
	var s: float = WorldDefs.CELL
	_zone(Shape.RECT, c + Vector3(0, 0, s * 0.5), Vector3(0, 0, -1), {"width": s - 0.15, "length": s - 0.15, "tint": col}, sec, dmg, key, cb)


# --- 点名：喊哪个颜色，哪个颜色的格子就炸 ---
func _call_color() -> void:
	_set_pose("open")
	var order: Array = [1, 2, 3]
	order.shuffle()
	var rounds: int = 3 if phase == 2 else 2
	for r: int in range(rounds):
		_after(1.25 * r, func() -> void:
			var calls: Array = [order[r % 3]] if phase == 1 else [order[r % 3], order[(r + 1) % 3]]
			var txt: String = ""
			for k: int in calls:
				txt += NAMES[k] + "！"
			_say(txt, 1.1, COLS[calls[0]])
			SFX.play("card_slot_full", 1.0, 0.8 + 0.15 * r)
			for c: Vector3 in _cells():
				var k: int = WorldDefs.cell_color(c)
				if not (k in calls):
					continue
				_cell_zone(c, 1.05, 17, "cell", COLS[k], func(_l: bool) -> void:
					var b: MeshInstance3D = _box(Vector3(3.6, 1.0, 3.6), COLS[k])
					get_parent().add_child(b)
					_extras.append(b)
					b.global_position = _ground(c) + Vector3.DOWN * 0.6
					var tw: Tween = b.create_tween()
					tw.tween_property(b, "global_position:y", 0.9, 0.08)
					tw.tween_property(b, "global_position:y", -0.8, 0.3).set_ease(Tween.EASE_IN)
					tw.tween_callback(b.queue_free))
			_after(1.06, func() -> void:
				FX.add_trauma(0.4)
				SFX.play("sledge_slam", 2.0)))
	_after(1.25 * rounds + 0.3, func() -> void:
		_set_pose("idle")
		_finish(1.1))


# --- 分块：一条黑线劈下来，有色的那半边整块压死；剩下的地方再劈、再压，一次比一次小 ---
var _slabs: Array[Rect2] = []
var _slab_tick: float = 0.0


func _divide() -> void:
	_set_pose("open")
	_say("地方太大，不好看。切。", 1.8)
	var left := [Rect2(-HW, -HD, HW * 2.0, HD * 2.0)]
	var n: int = 4 if phase == 2 else 3
	var step: float = 1.35 if phase == 1 else 1.18
	_slabs.clear()
	for i: int in range(n):
		_after(0.35 + step * i, func() -> void:
			var r: Rect2 = left[0]
			var tall: bool = r.size.x > r.size.y # 长的那边对半切
			var cut: float = randf_range(0.44, 0.56)
			var a: Rect2 = Rect2(r.position, Vector2(r.size.x * cut, r.size.y) if tall else Vector2(r.size.x, r.size.y * cut))
			var b: Rect2 = Rect2(a.position + (Vector2(a.size.x, 0) if tall else Vector2(0, a.size.y)), r.size - (Vector2(a.size.x, 0) if tall else Vector2(0, a.size.y)))
			var here: bool = a.has_point(Vector2(_pp().x, _pp().z))
			var bad: Rect2 = a if here == (i % 3 != 2) else b # 多半压你站的这边，偶尔骗你一次
			left[0] = b if bad == a else a
			var col: Color = COLS[1 + i % 3]
			var line: Vector3 = Vector3(b.position.x, 0, r.position.y) if tall else Vector3(r.position.x, 0, b.position.y)
			_stroke(line, Vector3.BACK if tall else Vector3.RIGHT, r.size.y if tall else r.size.x, 0.5, Color("#111111"), 3.6)
			SFX.play("katana_slash", -2.0, 0.7)
			var mid := Vector3(bad.get_center().x, 0, bad.position.y)
			_zone(Shape.RECT, mid, Vector3.BACK, {"width": bad.size.x, "length": bad.size.y, "tint": col}, step - 0.12, 16, "slab", func(_l: bool) -> void:
				_slab(bad, col)
				FX.add_trauma(0.4)
				SFX.play("sledge_slam", 1.0, 0.75)))
	_after(0.35 + step * n + 0.2, func() -> void: # 剩下那一小块也不让站久：围着再落一圈
		var r: Rect2 = (left[0] as Rect2).grow(-1.2)
		for i: int in range(3):
			var p: Vector3 = _pp() if i == 0 else Vector3(randf_range(r.position.x, r.end.x), 0, randf_range(r.position.y, r.end.y))
			_after(0.18 * i, _rubble.bind(_ground(Vector3(clampf(p.x, r.position.x, r.end.x), 0, clampf(p.z, r.position.y, r.end.y))), 1.5, 11, "rubble")))
	_after(0.35 + step * n + 1.5, func() -> void:
		_slabs.clear()
		_set_pose("idle")
		_finish(1.3))


## 压下来的色块：留在场上，踩上去会疼
func _slab(r: Rect2, col: Color) -> void:
	_slabs.append(r)
	var b: MeshInstance3D = _box(Vector3(r.size.x - 0.4, 0.5, r.size.y - 0.4), Color("#141312"))
	get_parent().add_child(b)
	var top: MeshInstance3D = _mesh(b.mesh, col.lerp(Color("#b9b2a2"), 0.38).darkened(0.10), true) # 整半场的大色块，压暗一点才不晃眼
	top.scale = Vector3(1.0 - 0.7 / r.size.x, 1.0, 1.0 - 0.7 / r.size.y)
	top.position.y = 0.03
	b.add_child(top)
	_extras.append(b)
	b.global_position = Vector3(r.get_center().x, 6.0, r.get_center().y)
	var tw: Tween = b.create_tween()
	tw.tween_property(b, "global_position:y", -0.16, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_interval(3.4)
	tw.tween_property(b, "global_position:y", -0.8, 0.4)
	tw.tween_callback(func() -> void:
		_slabs.erase(r)
		b.queue_free())


func _on_tick(delta: float) -> void:
	super._on_tick(delta)
	_slab_tick -= delta
	if _slab_tick > 0.0 or _slabs.is_empty():
		return
	for r: Rect2 in _slabs:
		if r.grow(-0.7).has_point(Vector2(_pp().x, _pp().z)):
			_slab_tick = 0.7
			_hit(6, _pp(), "slab_stand")
			return


func _clear_hazards() -> void:
	super._clear_hazards()
	_slabs.clear()


# --- 十字重拳：砸一个圈，横竖四条线跟着裂开 ---
func _fist() -> void:
	_set_pose("slam")
	SFX.play("enemy_windup", 1.0, 0.7)
	_box_in(4 if phase == 2 else 3)
	var at: Vector3 = _inside(global_position + _dir_to(_pp()) * 2.4)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.6}, 0.9, 20, "fist", func(_l: bool) -> void:
		_impact(at, 4.0, 0.55)
		for turn: int in range(2 if phase == 2 else 1):
			_after(0.55 * turn, func() -> void:
				for i: int in range(4):
					var d: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, PI * 0.5 * i + PI * 0.25 * turn)
					_zone(Shape.RECT, at, d, {"width": 2.3, "length": 15.0, "tint": COLS[1 + i % 3]}, 0.65, 14, "cross", func(_l2: bool) -> void:
						for k: int in range(4):
							_pop_block(at + d * (3.0 + 3.0 * k), COLS[1 + (i + k) % 3])
						FX.add_trauma(0.14)))
		_after(1.4, func() -> void:
			_set_pose("idle")
			_finish(1.1)))


func _pop_block(at: Vector3, col: Color) -> void:
	if absf(at.x) > HW or absf(at.z) > HD:
		return
	var b: MeshInstance3D = _box(Vector3(1.6, 1.6, 1.6), col)
	get_parent().add_child(b)
	_extras.append(b)
	b.global_position = _ground(at) + Vector3.DOWN
	var tw: Tween = b.create_tween()
	tw.tween_property(b, "global_position:y", 0.7, 0.08)
	tw.tween_interval(0.16)
	tw.tween_property(b, "global_position:y", -1.2, 0.2)
	tw.tween_callback(b.queue_free)


# --- 胸炮：胸口打开，横着、竖着推出一排排方块，中间留缝 ---
func _cannon() -> void:
	_set_pose("open")
	_say("排队。", 1.0)
	for r: int in range(4 if phase == 2 else 3):
		_after(0.4 + 0.85 * r, func() -> void:
			SFX.play("sledge_slam", -2.0, 1.4)
			var horizontal: bool = r % 2 == 0
			var span: float = HD if horizontal else HW
			var hole: float = clampf((_pp().z if horizontal else _pp().x) + randf_range(-5.0, 5.0), -span + 3.0, span - 3.0)
			var sign_dir: float = 1.0 if randf() < 0.5 else -1.0
			var n: int = int(span * 2.0 / 2.4)
			for i: int in range(n):
				var o: float = -span + 1.2 + 2.4 * i
				if absf(o - hole) < 2.5:
					continue
				var from: Vector3 = Vector3(-sign_dir * HW, 0.9, o) if horizontal else Vector3(o, 0.9, -sign_dir * HD)
				var vel: Vector3 = (Vector3.RIGHT if horizontal else Vector3.BACK) * sign_dir * 9.5
				_proj(_box(Vector3.ONE * 1.6, COLS[1 + (i + r) % 3]), from, {"vel": vel, "radius": 0.85, "dmg": 13, "key": "block", "life": (HW if horizontal else HD) * 2.0 / 9.5}))
	_after(0.4 + 0.85 * 3 + 2.2, func() -> void:
		_set_pose("idle")
		_finish(1.0))


# --- 拆开再合体：零件散到四周，再一起往中间撞 ---
func _burst() -> void:
	_set_pose("burst")
	_say("拆！", 0.8, Color("#f7c900"))
	SFX.play("wall_concrete_break", 2.0)
	var c: Vector3 = _inside(_pp(), 4.0)
	_move_to(c + Vector3(0, 0, -0.5), 0.55, 6.5, Callable())
	for i: int in range(10):
		var a: float = TAU * i / 10.0
		var from: Vector3 = c + Vector3(cos(a), 0, sin(a)) * 8.0
		_after(0.55, func() -> void:
			var b: MeshInstance3D = _box(Vector3(1.3, 1.3, 1.3), COLS[1 + i % 3])
			_proj(b, from + Vector3.UP * 0.9, {"vel": Vector3.ZERO, "radius": 0.8, "dmg": 12, "key": "part", "life": 1.5, "steer": func(p: Dictionary, _d: float) -> void:
				if float(p["t"]) > 0.65:
					p["vel"] = Vector3(-cos(a), 0, -sin(a)) * 9.5}))
	_zone(Shape.CIRCLE, c, Vector3.FORWARD, {"radius": 4.0}, 1.95, 22, "merge", func(_l: bool) -> void:
		_impact(c, 4.6, 0.7)
		_say("合！", 0.8, Color("#f7c900"))
		_set_pose("idle")
		_finish(1.5))


# --- 大招：俄罗斯方块从天而降，砸在整格上 ---
func _ultimate() -> void:
	_set_pose("open")
	var s: float = WorldDefs.CELL
	var n: int = 13 if phase == 2 else 9
	for i: int in range(n):
		_after(0.52 * i, func() -> void:
			var sh: Array = SHAPES[i % SHAPES.size()]
			var col: Color = COLS[1 + i % 3]
			var ox: int = floori(_pp().x / s) if i % 2 == 0 else randi_range(-5, 2)
			var oz: int = floori(_pp().z / s) if i % 2 == 0 else randi_range(-4, 2)
			var flip: bool = randf() < 0.5
			for q: Vector2i in sh:
				var cell := Vector2i(ox, oz) + (Vector2i(q.y, q.x) if flip else q)
				var c := Vector3((cell.x + 0.5) * s, 0, (cell.y + 0.5) * s)
				if absf(c.x) > HW + 1.0 or absf(c.z) > HD + 1.0:
					continue
				var b: MeshInstance3D = _box(Vector3(s - 0.3, 2.4, s - 0.3), col)
				_drop(b, _ground(c) + Vector3.UP * 0.6, 1.0, 17.0)
				_cell_zone(c, 1.0, 18, "tetris", col, func(_l: bool) -> void:
					var stay: MeshInstance3D = _box(Vector3(s - 0.3, 2.4, s - 0.3), col)
					get_parent().add_child(stay)
					_extras.append(stay)
					stay.global_position = _ground(c) + Vector3.UP * 0.6
					var tw: Tween = stay.create_tween()
					tw.tween_interval(0.3)
					tw.tween_property(stay, "global_position:y", -1.6, 0.4)
					tw.tween_callback(stay.queue_free))
			_after(1.0, func() -> void:
				FX.add_trauma(0.35)
				SFX.play("sledge_slam", 1.0, 0.8)))
	_after(0.52 * n + 1.4, func() -> void:
		_say("消……消不掉了？", 1.6)
		_set_pose("idle")
		_finish(2.4))

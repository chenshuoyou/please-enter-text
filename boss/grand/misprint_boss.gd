class_name MisprintBoss
extends ToyBoss
## 错版先生：红黄蓝三块版从来没对齐过的纸人。规矩只有一条：三种颜色叠在一起发黑的地方才疼。
## 招式：对网点 / 印条纹 / 滚筒 / 重影（落地还要再落两次）/ 三色分家（骗三个分身停在一处 = 套准，他当场愣住）。
## 大招：三色全印，一版一版刷上来，最后一版才看得出哪儿是黑的；印完卡纸。

const FIELD := preload("res://boss/grand/misprint/field.gdshader")
const INKS := [Color("#ff5570"), Color("#ffd13d"), Color("#2a6bbd")]
const TRACK := 1.6

var _f: MisprintField = null
var _twins: Array[MisprintBody] = []
var _spots: Array[Vector3] = []
var _track_cd: float = 0.0
var _last_hurt: int = -1


func _init() -> void:
	kind = "错版先生"
	src_prefix = "misprint"
	art_dir = "res://boss/art_boss/misprint"
	sprite_height = 5.0
	hit_radius = 1.45
	move_speed = 3.6
	keep_dist = 5.2
	zone_tint = Color("#22406e")
	ult_name = "三色全印"
	ult_sub = "只有叠黑的地方疼"
	last_words = "这一版……废了。"


func _make_body() -> ToyBody:
	return MisprintBody.new()


func mb() -> MisprintBody:
	return body as MisprintBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.7, func() -> void:
		body.pose("bow")
		_tell("别挑了，就差那么一点点没对齐。", 2.2))
	_after(1.7, func() -> void: body.pose("stand"))


func _on_phase2() -> void:
	mb().slip = 2.2
	_tell("加印！不校对了！", 2.0)
	body.pose("raise")
	_after(1.2, func() -> void: body.pose("stand"))


func _impact_sound(_r: float) -> void:
	ToyKit.snd("print_press", "stamp_slam", 0.0, 0.8 + randf() * 0.1)


func _choose(_dist_now: float) -> String:
	return _pick({"dots": 1.2, "bars": 1.2, "rollers": 1.0, "echo": 1.0, "split": 1.1})


func _attack(id: String) -> void:
	match id:
		"dots":
			_dots(9 if phase == 2 else 6)
		"bars":
			_bars(4 if phase == 2 else 3)
		"rollers":
			_rollers(6 if phase == 2 else 4)
		"echo":
			_echo(3 if phase == 2 else 2)
		"split":
			_split(2 if phase == 2 else 1)
		_:
			_finish(0.5)


func _field() -> MisprintField:
	if _f == null or not _f.ok():
		_f = MisprintField.new(_cover(FIELD, 1, 0.0, -0.03))
		_f.mat.set_shader_parameter("half_w", TRACK)
	return _f


func _wipe_field(sec: float = 0.3) -> void:
	if _f == null or not _f.ok():
		return
	var m: ShaderMaterial = _f.mat
	_f = null
	_ramp(m, "fade", 1.0, 0.0, sec).tween_callback((m.get_meta("node") as Node).queue_free)


static func _v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- 对网点：三个颜色的圆从三边滑过来，叠上的那块压下去 ---
func _dots(n: int) -> void:
	_tell(["对一下网点。", "三个点，凑一块儿。"].pick_random(), 1.6)
	body.pose("point")
	var f: MisprintField = _field()
	var step: float = 0.60 if phase == 1 else 0.46
	var glide: float = 1.02 if phase == 1 else 0.92
	_strafe(3.2, step * n + 0.6)
	for w: int in range(n):
		_after(0.1 + step * w, func() -> void:
			var j: int = w % 4
			var at: Vector2 = _v2(_inside(_pp(), 1.0))
			if w % 3 == 2: # 有一个不冲着人来，堵路用
				at = _v2(_inside(_pp() + Vector3(randf_range(-6, 6), 0, randf_range(-5, 5)), 1.0))
			var a0: float = randf() * TAU
			var r: float = 3.7
			SFX.play("card_slide", -5.0, 1.0 + 0.05 * w)
			var tw: Tween = _tween_on(f.mat.get_meta("node"))
			tw.tween_method(func(k: float) -> void:
				for i: int in range(3):
					var v: Vector2 = Vector2.from_angle(a0 + TAU * i / 3.0)
					var c: Vector2 = at + v * lerpf(11.0, 0.95, 1.0 - pow(1.0 - k, 3.0))
					f.cir[i * 4 + j] = Vector4(c.x, c.y, r * minf(1.0, k * 4.0), 0)
				f.push(), 0.0, 1.0, glide)
			tw.tween_interval(0.16)
			tw.tween_callback(func() -> void:
				ToyKit.snd("print_press", "stamp_slam", -2.0, 1.15)
				FX.add_trauma(0.2)
				if f.in_set(j, _v2(_pp())):
					_hit(15, Vector3(at.x, 0, at.y), "dots"))
			tw.tween_method(func(k: float) -> void:
				f.press[j] = 1.0 - k
				if k >= 1.0:
					for i: int in range(3):
						f.cir[i * 4 + j] = Vector4.ZERO
				f.push(), 0.0, 1.0, 0.20))
	_after(0.1 + step * n + 1.3, func() -> void:
		_wipe_field()
		body.pose("stand")
		_finish(1.1))


# --- 印条纹：三个方向的条子滑来滑去，停一下就压 ---
func _bars(n: int) -> void:
	_tell(["条纹布，三个色。", "滑一滑，总能对上。"].pick_random(), 1.6)
	body.pose("raise")
	var f: MisprintField = _field()
	var a0: float = randf() * PI
	for i: int in range(3):
		f.set_pat(i, 1, Vector2.from_angle(a0 + PI / 3.0 * i + randf_range(-0.15, 0.15)), 7.6 - 0.5 * i, 0.60, _v2(_pp()))
	f.push()
	var one: float = 1.42 if phase == 1 else 1.22
	for i: int in range(3):
		_after(0.08 + 0.16 * i, func() -> void: _roll_on(f, i, 0.28))
	var t: float = 0.35
	_strafe(2.8, t + one * n)
	for w: int in range(n):
		if w > 0:
			_after(t + one * w, func() -> void: # 滑到新位置：一定又盖住人
				var from: Array[Vector4] = f.pat.duplicate()
				for i: int in range(3):
					f.set_pat(i, 1, f.org[i], from[i].y, from[i].z, _v2(_pp()))
				var to: Array[Vector4] = f.pat.duplicate()
				SFX.play("card_slide", -2.0, 0.8 + 0.1 * w)
				_tween_on(f.mat.get_meta("node")).tween_method(func(k: float) -> void:
					for i: int in range(3):
						var d: float = to[i].w - from[i].w + (1.0 if i % 2 == 0 else -1.0)
						f.pat[i].w = from[i].w + d * k
					f.push(), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
		_after(t + one * w + 0.45, func() -> void: _ramp(f.mat, "ready", 0.0, 1.0, one - 0.65))
		_after(t + one * (w + 1) - 0.14, func() -> void: _slam_field(f, 16))
	_after(t + one * n + 0.15, func() -> void:
		_wipe_field()
		body.pose("stand")
		_finish(1.2))


func _roll_on(f: MisprintField, i: int, sec: float) -> void:
	SFX.play("paper_slam", -6.0, 0.9 + 0.15 * i)
	_tween_on(f.mat.get_meta("node")).tween_method(func(k: float) -> void:
		f.cov[i] = k * 1.02
		f.push(), 0.0, 1.0, sec)


## 整版压下去：踩在黑里的挨一下
func _slam_field(f: MisprintField, dmg: int) -> void:
	if not f.ok():
		return
	ToyKit.snd("print_press", "stamp_big", 1.0, 0.95)
	FX.add_trauma(0.4)
	body.kick("torso", Vector3(0, 0, 3.0))
	f.mat.set_shader_parameter("ready", 0.0)
	_ramp(f.mat, "slam", 1.0, 0.0, 0.26)
	if f.black(_v2(_pp())):
		_hit(dmg, _pp() + Vector3(0, 0, -1), "press")


# --- 滚筒：一根滚筒一道色，轧过去；三道叠住的地方一直是黑的 ---
func _rollers(n: int) -> void:
	_tell(["上滚筒！", "让一让，刚上的墨。"].pick_random(), 1.6)
	body.pose("slam")
	var f: MisprintField = _field()
	var step: float = 0.62 if phase == 1 else 0.50
	var flip: float = randf() * TAU
	for w: int in range(n):
		_after(0.12 + step * w, func() -> void:
			var ink: int = w % 3
			var a: float = flip + TAU * 0.381 * w
			var dir := Vector3(cos(a), 0, sin(a))
			var at: Vector3 = _inside(_pp(), 1.0)
			var from: Vector3 = _edge(at, -dir)
			var to: Vector3 = _edge(at, dir)
			var long: float = _flat_dist(from, to)
			_zone(Shape.RECT, from, dir, {"width": TRACK * 2.0, "length": long, "tint": INKS[ink] if ink != 1 else Color("#d98a00")}, 0.85, 16, "roller")
			_after(0.72, func() -> void:
				var d := Node3D.new()
				var m: ShaderMaterial = ToyKit.mat(INKS[ink], 0.07, {}, Color("#2a2036"))
				ToyKit.part(ToyKit.tube(0.95, 0.95, TRACK * 2.0, 20), m, Vector3.ZERO, d).rotation.z = PI * 0.5
				ToyKit.part(ToyKit.tube(0.28, 0.28, TRACK * 2.0 + 0.9, 10), ToyKit.mat(Color("#efe6d2"), 0.05), Vector3.ZERO, d).rotation.z = PI * 0.5
				var h := Node3D.new()
				h.add_child(d)
				_place(h, _ground(from) + Vector3.UP * 0.95)
				h.rotation.y = atan2(dir.x, dir.z)
				ToyKit.snd("print_roll", "arm_sweep", 0.0, 0.8 + 0.1 * ink)
				var tw: Tween = _tween_on(h)
				tw.tween_method(func(k: float) -> void:
					h.global_position = _ground(from.lerp(to, k)) + Vector3.UP * 0.95
					d.rotation.x = k * long / 0.95
					if f.ok():
						var e: Vector3 = from.lerp(to, k)
						f.rct[ink * 2 + (w / 3) % 2] = Vector4(from.x, from.z, e.x, e.z)
						f.push(), 0.0, 1.0, 0.34)
				tw.tween_callback(func() -> void: _gone(h, 0.12))))
	_after(0.12 + step * n + 2.0, func() -> void:
		_wipe_field()
		body.pose("stand")
		_finish(1.0))


func _edge(at: Vector3, dir: Vector3) -> Vector3:
	var tx: float = 99.0 if absf(dir.x) < 0.01 else ((HW if dir.x > 0.0 else -HW) - at.x) / dir.x
	var tz: float = 99.0 if absf(dir.z) < 0.01 else ((HD if dir.z > 0.0 else -HD) - at.z) / dir.z
	return at + dir * minf(tx, tz)


# --- 重影：跳起来踩一脚，粉的那版和蓝的那版晚半拍、歪一点，再踩两脚 ---
func _echo(left: int) -> void:
	if left == (3 if phase == 2 else 2):
		_tell(["重影了，见笑。", "一脚，印三遍。"].pick_random(), 1.5)
	body.pose("raise")
	var at: Vector3 = _inside(_pp(), 1.6)
	var a: float = randf() * TAU
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.1}, 0.82, 17, "echo")
	for i: int in range(2):
		var off: Vector3 = _inside(at + Vector3(cos(a + PI * i), 0, sin(a + PI * i)) * 3.9, 1.0)
		var late: float = 0.34 * (i + 1)
		_after(late, func() -> void:
			_zone(Shape.CIRCLE, off, Vector3.FORWARD, {"radius": 3.1, "tint": INKS[0] if i == 0 else INKS[2]}, 0.82, 14, "echo", func(_l: bool) -> void:
				_impact(off, 3.0, 0.25))
			_after(0.36, func() -> void:
				var g: MisprintBody = _twin(0 if i == 0 else 2, global_position)
				g.pose("raise")
				_fly(g, off, 0.46, 3.6, func() -> void:
					g.snap("slam")
					_drop_twin(g, 0.28))))
	_after(0.38, func() -> void:
		_move_to(at + Vector3(0, 0, -1.2), 0.44, 3.8, func() -> void:
			body.snap("slam")
			_squash = 1.0
			_impact(at, 3.1, 0.45)))
	_after(1.75, func() -> void:
		if left > 1:
			_echo(left - 1)
		else:
			body.pose("stand")
			_finish(1.4))


# --- 三色分家：三个单色的他，记三次你的位置，挨个冲 ---
func _split(left: int) -> void:
	_tell(["三块版，各走各的。", "分家！"].pick_random(), 1.5)
	SFX.play("page_split", 0.0, 1.1)
	body.pose("point")
	mb().mask = Vector3(1, 0, 0)
	_spots.clear()
	var a0: float = atan2(global_position.x - _pp().x, global_position.z - _pp().z)
	var who: Array[Node3D] = [self]
	for i: int in range(1, 3):
		var g: MisprintBody = _twin(i, global_position)
		g.pose("point")
		who.append(g)
		_solid(g)
	for i: int in range(3):
		var a: float = a0 + TAU / 3.0 * i
		var s: Vector3 = _inside(_pp() + Vector3(sin(a), 0, cos(a)) * 8.0, 1.0)
		if i == 0:
			_move_to(s, 0.42, 0.6, Callable())
		else:
			_fly(who[i] as MisprintBody, s, 0.42, 0.6, Callable())
	var step: float = 0.78 if phase == 1 else 0.68
	for i: int in range(3):
		_after(0.62 + step * i, func() -> void:
			var n: Node3D = who[i]
			if not is_instance_valid(n):
				return
			var from: Vector3 = n.global_position
			var to: Vector3 = _inside(_pp(), 0.8)
			var dir: Vector3 = _lev(to - from)
			_spots.append(to)
			if _spots.size() == 2 and _flat_dist(_spots[0], _spots[1]) < 2.7:
				_tell("等等……怎么要对上了？", 1.2)
			_zone(Shape.RECT, from, dir, {"width": 2.9, "length": _flat_dist(from, to) + 1.4, "tint": INKS[i] if i != 1 else Color("#d98a00")}, 0.62, 15, "split")
			var b: MisprintBody = body as MisprintBody if i == 0 else n as MisprintBody
			b.look = dir
			_after(0.52, func() -> void:
				if not is_instance_valid(n):
					return
				b.snap("dash")
				SFX.play("dash_whoosh", 0.0, 1.0 + 0.12 * i)
				if i == 0:
					_move_to(to, 0.14, 0.0, func() -> void: b.pose("slam"))
				else:
					_fly(b, to, 0.14, 0.0, func() -> void: b.pose("slam"))))
	_after(0.62 + step * 2.0 + 0.62 + 0.26, func() -> void:
		var far: float = 0.0
		for i: int in range(3):
			far = maxf(far, _flat_dist(_spots[i], _spots[(i + 1) % 3]))
		if far < 2.9:
			_aligned()
			return
		for g: MisprintBody in _twins.duplicate():
			_fly(g, global_position, 0.28, 0.8, func() -> void: _drop_twin(g, 0.0))
		_after(0.34, func() -> void:
			mb().mask = Vector3.ONE
			SFX.play("paper_slam", -2.0, 1.2)
			_squash = 0.6
			body.pose("stand")
			if left > 1:
				_after(0.25, func() -> void: _split(left - 1))
			else:
				_finish(1.4)))


## 三块版居然对上了
func _aligned() -> void:
	_clear_twins()
	mb().mask = Vector3.ONE
	_stunned(4.4, "三色归一", "套准了！", "我、我居然……对齐了？！", "套准")
	mb().slip = 0.0
	SFX.play("lamp_ding", 4.0, 1.3)
	FX.spawn_sparks(global_position + Vector3.UP * 3.0, Vector3.UP, 30, Color("#ffd13d"))
	_after(4.0, func() -> void: mb().slip = 2.2 if phase == 2 else 1.0)


# === 分身 ===
func _twin(ink: int, at: Vector3) -> MisprintBody:
	var g := MisprintBody.new()
	get_parent().add_child(g)
	g.global_position = _ground(at)
	g.mask = Vector3(1 if ink == 0 else 0, 1 if ink == 1 else 0, 1 if ink == 2 else 0)
	g.look = _dir_to(_pp())
	g.slip = 1.4
	_twins.append(g)
	return g


func _solid(g: MisprintBody) -> void:
	var hit := BigTarget.new()
	g.add_child(hit)
	hit.setup(1.3, 4.0, func(amount: int, dir: Vector3) -> void:
		if _last_hurt == Engine.get_physics_frames() or _state == State.DEAD:
			return
		_last_hurt = Engine.get_physics_frames()
		take_damage(amount, dir, g.global_position, "分身", false))


func _fly(g: MisprintBody, to: Vector3, sec: float, h: float, cb: Callable) -> void:
	var from: Vector3 = g.global_position
	var end: Vector3 = _ground(to)
	var tw: Tween = _tween_on(g)
	tw.tween_method(func(k: float) -> void: g.global_position = from.lerp(end, k) + Vector3.UP * sin(k * PI) * h, 0.0, 1.0, sec)
	if cb.is_valid():
		tw.tween_callback(cb)


func _drop_twin(g: MisprintBody, sec: float) -> void:
	_twins.erase(g)
	if not is_instance_valid(g):
		return
	if sec <= 0.0:
		g.queue_free()
		return
	var tw: Tween = g.create_tween()
	tw.tween_interval(sec)
	tw.tween_method(g.set_fade, 1.0, 0.0, 0.15)
	tw.tween_callback(g.queue_free)


func _clear_twins() -> void:
	for g: MisprintBody in _twins:
		if is_instance_valid(g):
			g.queue_free()
	_twins.clear()


# === 大招：三色全印 ===
func _deal(f: MisprintField, kind_id: int) -> void:
	var p: Vector2 = _v2(_pp())
	var a: float = randf() * TAU
	match kind_id:
		0: # 三个圆心的同心圆
			for i: int in range(3):
				f.set_pat(i, 2, Vector2.from_angle(a + TAU / 3.0 * i) * Vector2(13, 9), 7.4 + 0.6 * i, 0.60, p)
		1: # 太阳 + 圆 + 条
			f.set_pat(0, 3, p + Vector2.from_angle(a) * 5.0, 9.0, 0.58, p)
			f.set_pat(1, 2, Vector2(0, 0), 8.0, 0.60, p)
			f.set_pat(2, 1, Vector2.from_angle(a + 0.7), 7.0, 0.60, p)
		2: # 大圆点，三个角度
			for i: int in range(3):
				f.set_pat(i, 4, Vector2.ZERO, 8.6 + 0.7 * i, 0.46, p, a + 0.42 * i)
		3: # 宽条
			for i: int in range(3):
				f.set_pat(i, 1, Vector2.from_angle(a + PI / 3.0 * i), 9.0 - 0.8 * i, 0.62, p)
		_: # 三个太阳
			for i: int in range(3):
				f.set_pat(i, 3, Vector2.from_angle(a + TAU / 3.0 * i) * Vector2(12, 8), 8.0 + i, 0.60, p)


func _ultimate() -> void:
	body.pose("raise")
	_tell("粉的，黄的，最后上蓝的！", 2.2)
	var f: MisprintField = _field()
	var n: int = 5 if phase == 2 else 4
	var one: float = 2.05 if phase == 2 else 2.35
	var bag: Array = [0, 1, 2, 3, 4]
	bag.shuffle()
	_strafe(2.4, one * n)
	for w: int in range(n):
		var t: float = 0.1 + one * w
		_after(t, func() -> void:
			f.cov.assign([0.0, 0.0, 0.0])
			_deal(f, bag[w % 5])
			f.push())
		for i: int in range(3):
			_after(t + 0.04 + 0.36 * i, func() -> void:
				_roll_on(f, i, 0.24)
				body.pose("point" if i % 2 == 0 else "raise"))
		_after(t + 1.1, func() -> void: _ramp(f.mat, "ready", 0.0, 1.0, one - 1.35))
		_after(t + one - 0.22, func() -> void:
			_slam_field(f, 20)
			_tween_on(f.mat.get_meta("node")).tween_method(func(k: float) -> void:
				for i: int in range(3):
					f.cov[i] = 1.02 * (1.0 - k)
				f.push(), 0.0, 1.0, 0.2))
	_after(0.1 + one * n + 0.1, func() -> void:
		_wipe_field(0.15)
		mb().jam = true
		body.pose("limp")
		SFX.play("page_crumple", 3.0, 0.8)
		_banner("机器停了", "卡纸！")
		_tell("别拽！别拽——越拽越卡！", 2.2)
		_finish(3.2))


# === 每帧 ===
func _on_tick(delta: float) -> void:
	_track_cd -= delta
	if _f != null and _track_cd <= 0.0 and _f.ok() and _f.in_tracks(_v2(_pp()), TRACK):
		if _hit(8, _pp(), "track"):
			_track_cd = 0.8


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	for g: MisprintBody in _twins:
		if is_instance_valid(g):
			g.tick(delta)
			g.set_flash(_flash > 0.0)
	if _state == State.CHASE:
		mb().jam = false


func _travel(to: Vector3) -> void: # 赶路：像纸一样飘起来翻过去
	SFX.play("card_flip", 0.0, 0.8)
	body.pose("raise")
	_move_to(to, 0.46, 2.6, func() -> void:
		body.pose("stand")
		_squash = 0.5
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	_f = null
	_clear_twins()
	if body != null:
		mb().mask = Vector3.ONE
		mb().jam = false


func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	mb().slip = 7.0
	for i: int in range(3): # 三块版散了架，各飞各的
		var g: MisprintBody = _twin(i, global_position)
		g.pose("limp")
		var to: Vector3 = global_position + Vector3(cos(TAU / 3.0 * i + 0.5), 0, sin(TAU / 3.0 * i + 0.5)) * 4.0
		var tw: Tween = g.create_tween()
		tw.tween_interval(0.5)
		tw.tween_property(g, "global_position", _ground(to) + Vector3.UP * 1.5, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(g.set_fade, 1.0, 0.0, 0.5)


func _exit_tree() -> void:
	super._exit_tree()
	_clear_twins()

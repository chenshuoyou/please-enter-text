class_name CompassBoss
extends GrandBoss
## 圆规死神：三角板脑袋、圆规腿，一手黑板擦一手镰刀。
## 招式：画圆 / 圆规旋风 / 擦黑板 / 飞三角板 / 镰刀 / 圈地 / 粉笔头；大招：当堂测验（真的要答题）。
## 走位是画弧：以你为圆心，一条腿划着粉笔线绕过去。

const CHALK := Color("#f4f6ee")

var _spin_left: float = 0.0
var _spin_tick: float = 0.0
var _exams: int = 0
var _arc: Dictionary = {} # 正在画的弧：圆心、起止角、起止半径、进度、画完干什么


func _init() -> void:
	kind = "圆规死神"
	src_prefix = "compass"
	art_dir = "res://boss/art_boss/compass"
	sprite_height = 5.4
	hit_radius = 1.5
	move_speed = 4.4
	keep_dist = 3.4
	pose_scale = {"spin": 1.0, "erase": 1.0, "rage": 1.02}
	zone_tint = Color("#ffd86a")
	ult_marks = [0.66, 0.26] # 只考两次，中间隔够四个普通招，别整场都在答题
	ult_gap = 4
	ult_name = "当堂测验"
	ult_sub = "站到正确答案上"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("最后讲一道，就一道", 2.2))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("体育老师今天有事！！", 2.0, Color("#ffb0b0"))


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"scythe": 1.3, "lasso": 1.0, "circle": 0.8, "spin": 0.9, "chalk": 0.6, "erase": 0.5})
	return _pick({"chalk": 1.2, "lasso": 1.1, "circle": 0.9, "spin": 1.0, "erase": 0.8, "setsquare": 1.0})


func _attack(id: String) -> void:
	match id:
		"circle":
			_circles()
		"spin":
			_whirl()
		"erase":
			_erase()
		"scythe":
			_scythe()
		"setsquare":
			_setsquares()
		"lasso":
			_lasso(0)
		"chalk":
			_chalk_bits()
		_:
			_finish(0.5)


# --- 画圆：以自己为圆心画三个圈，画完一起斩 ---
func _circles() -> void:
	_set_pose("spin")
	_say("以我为圆心——", 1.2)
	var at: Vector3 = _inside(_pp() + _dir_to(_pp()) * -3.0, 3.0)
	_move_to(at, 0.3, 1.2, func() -> void:
		var radii: Array = [3.2, 6.2, 9.2]
		if phase == 2:
			radii = [9.2, 6.2, 3.2, 6.2, 9.2]
		for i: int in range(radii.size()):
			_after(0.36 * i, func() -> void:
				var r: float = radii[i]
				SFX.play("katana_slash", -4.0, 1.5)
				if SeaFx.enabled():
					ChalkFx.circle(get_parent() as Node3D, at, r, 0.74, 0.9)
				_zone(Shape.RING, at, Vector3.FORWARD, {"radius": r + 0.9, "inner": r - 0.9}, 0.8, 16, "circle", func(_l: bool) -> void:
					if SeaFx.enabled():
						ChalkFx.wall(get_parent() as Node3D, at, r, 1.9)
						FX.add_trauma(0.18)
						return
					FX.spawn_landing_ring(at, r)
					FX.add_trauma(0.18)
					for k: int in range(8):
						FX.spawn_dust(at + Vector3(cos(TAU * k / 8.0), 0.1, sin(TAU * k / 8.0)) * r, Vector3.UP, 3, CHALK, Vector3(0.3, 0.1, 0.3))))
		_after(0.36 * radii.size() + 1.0, func() -> void:
			_set_pose("idle")
			_finish(1.1)))


# --- 圆规旋风：转着圈追人，转晕了才停 ---
func _whirl() -> void:
	_set_pose("spin")
	SFX.play("enemy_windup", 1.0, 1.2)
	_zone(Shape.CIRCLE, global_position, Vector3.FORWARD, {"radius": 3.0}, 0.75, 14, "whirl", func(_l: bool) -> void:
		_spin_left = 3.4 if phase == 2 else 2.6
		_after(_spin_left + 0.02, func() -> void:
			_set_pose("idle")
			_say("晕……", 1.4)
			_finish(1.9)))


func _on_tick(delta: float) -> void:
	if not _arc.is_empty():
		_tick_arc(delta)
	if _spin_left <= 0.0:
		return
	_spin_left -= delta
	_spin_tick -= delta
	if SeaFx.enabled() and Engine.get_physics_frames() % 9 == 0:
		ChalkFx.circle(get_parent() as Node3D, global_position, 2.3, 0.12, 0.05)
	_sprite.flip_h = fmod(_spin_left, 0.16) < 0.08
	global_position = _ground(_clamp_pos(global_position + _dir_to(_pp()) * (6.4 if phase == 2 else 5.6) * delta))
	if _dist(_pp()) < 2.4 and _spin_tick <= 0.0:
		_spin_tick = 0.55
		_hit(13, global_position, "whirl")
	if Engine.get_physics_frames() % 6 == 0:
		if not SeaFx.enabled():
			FX.spawn_landing_ring(global_position, 2.6)
		_smash_props(global_position, 2.0)
	if Engine.get_physics_frames() % 14 == 0:
		SFX.play("flail_whirl", -2.0, 1.2)


# --- 画弧：绕着圆心走，脚下留一道粉笔线 ---
func _draw_arc(c: Vector3, turn: float, r1: float, sec: float, cb: Callable, ink: float = 0.9) -> void:
	_set_pose("run")
	var v: Vector3 = global_position - c
	_arc = {"c": c, "a0": atan2(v.x, v.z), "turn": turn, "r0": maxf(Vector2(v.x, v.z).length(), 0.5), "r1": r1, "t": 0.0, "dur": sec, "cb": cb, "mark": global_position, "ink": ink}


func _tick_arc(delta: float) -> void:
	_arc["t"] = float(_arc["t"]) + delta
	var k: float = clampf(float(_arc["t"]) / float(_arc["dur"]), 0.0, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k)
	var a: float = float(_arc["a0"]) + float(_arc["turn"]) * e
	var r: float = lerpf(float(_arc["r0"]), float(_arc["r1"]), minf(k * 3.0, 1.0))
	global_position = _inside((_arc["c"] as Vector3) + Vector3(sin(a), 0, cos(a)) * r, 1.2)
	_face(_pp())
	_walk += delta * 12.0
	var m: Vector3 = _arc["mark"]
	var gap: float = _flat_dist(m, global_position)
	if gap > 0.7 or k >= 1.0:
		if gap > 0.1:
			_stroke(m, Vector3(global_position.x - m.x, 0, global_position.z - m.z).normalized(), gap + 0.12, 0.22, Color(CHALK, 0.95), float(_arc["ink"]))
		_arc["mark"] = global_position
	if k >= 1.0:
		var cb: Callable = _arc["cb"]
		_arc = {}
		if cb.is_valid():
			cb.call()


func _travel(to: Vector3) -> void:
	var c: Vector3 = _pp()
	var v0: Vector3 = global_position - c
	var v1: Vector3 = to - c
	var turn: float = wrapf(atan2(v1.x, v1.z) - atan2(v0.x, v0.z), -PI, PI)
	_draw_arc(c, turn, Vector2(v1.x, v1.z).length(), 0.62, _arrive)


# --- 圈地：绕着你画一整圈，圈合上的时候圈里炸；二阶段接着反过来，圈外炸 ---
func _lasso(step: int) -> void:
	const R := 5.4
	if step == 0:
		_say("圈里的，都别走。", 1.2)
		var c: Vector3 = _inside(_pp(), 5.0)
		SFX.play("enemy_windup", 1.0, 1.1)
		_ring_walk(c, R, 1.3, 1.6) # 圈就是他自己的腿画出来的
		_zone(Shape.CIRCLE, c, Vector3.FORWARD, {"radius": R}, 1.36, 18, "lasso", func(_l: bool) -> void:
			_lasso_pop(c, R)
			if phase == 2:
				_lasso_out(c, R)
			else:
				_set_pose("idle")
				_finish(1.5))


## 先一步跨到圆周上，再落笔转一整圈，线才干净
func _ring_walk(c: Vector3, r: float, sec: float, ink: float) -> void:
	var v: Vector3 = Vector3(global_position.x - c.x, 0, global_position.z - c.z)
	var turn: float = TAU * (1.0 if randf() < 0.5 else -1.0)
	_move_to(c + (v.normalized() if v.length() > 0.2 else Vector3.FORWARD) * r, 0.16, 0.0, func() -> void: _draw_arc(c, turn, r, sec - 0.18, Callable(), ink))


func _lasso_out(c: Vector3, r: float) -> void:
	_say("圈外的，罚站！", 1.2)
	_ring_walk(c, r + 3.0, 1.2, 0.8)
	_zone(Shape.RING, c, Vector3.FORWARD, {"radius": 13.5, "inner": r - 1.0}, 1.25, 18, "lasso", func(_l: bool) -> void:
		_lasso_pop(c, r + 2.6)
		_after(0.12, func() -> void: _lasso_pop(c, r + 6.0))
		_set_pose("idle")
		_finish(1.5))


func _lasso_pop(c: Vector3, r: float) -> void:
	FX.add_trauma(0.35)
	SFX.play("sledge_slam", 1.0, 1.0)
	if SeaFx.enabled():
		ChalkFx.wall(get_parent() as Node3D, c, r, 2.4, 0.45)
		ChalkFx.wall(get_parent() as Node3D, c, r * 0.55, 1.6, 0.36)
	else:
		FX.spawn_landing_ring(c, r)


# --- 粉笔头：老师的基本功，一边走一边往你头上弹 ---
func _chalk_bits() -> void:
	_set_pose("erase")
	if _rig != null:
		_rig.play("flick")
	_say("后排那个，抬头！", 1.4)
	var n: int = 9 if phase == 2 else 6
	_strafe(move_speed * 1.15, 0.45 * n + 0.2)
	for i: int in range(n):
		_after(0.45 * i + 0.27, func() -> void:
			SFX.play("katana_slash", -6.0, 1.7)
			var lead: Vector3 = (_player as CharacterBody3D).velocity * (0.40 if i % 2 == 0 else 0.0)
			var from: Vector3 = global_position + Vector3.UP * 1.3
			var to: Vector3 = _pp() + lead
			var dir: Vector3 = Vector3(to.x - from.x, 0, to.z - from.z).normalized()
			for k: int in range(3 if i % 3 == 2 else 1):
				var d: Vector3 = dir.rotated(Vector3.UP, (k - 1) * 0.26 if i % 3 == 2 else 0.0)
				_proj(_chalk_stick(d), from + d * 1.2, {"vel": d * 15.0 + Vector3.DOWN * 0.5, "radius": 0.45, "dmg": 9, "key": "chalk", "life": 1.6, "on_end": func(at: Vector3) -> void: FX.spawn_dust(at, Vector3.UP, 5, CHALK, Vector3(0.3, 0.2, 0.3))}))
	_after(0.45 * n + 0.4, func() -> void:
		_set_pose("idle")
		_finish(1.2))


func _chalk_stick(dir: Vector3) -> Node3D:
	var root := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.15
	c.bottom_radius = 0.18
	c.height = 0.95
	c.radial_segments = 10
	var mi: MeshInstance3D = PencilFx.solid(c, CHALK) if SeaFx.enabled() else _mesh(c, CHALK, true)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	root.add_child(mi)
	root.rotation.y = atan2(dir.x, dir.z)
	return root


func _begin_phase2() -> void:
	_spin_left = 0.0
	_arc = {}
	super._begin_phase2()


# --- 擦黑板：半边擂台一把擦掉，再擦另外半边 ---
func _erase() -> void:
	_set_pose("erase")
	_say("这半边，擦了", 1.2)
	SFX.play("enemy_windup", 1.0, 0.8)
	var left_first: bool = _pp().x < 0.0
	for i: int in range(3 if phase == 2 else 2):
		var left: bool = left_first == (i % 2 == 0)
		_after(1.35 * i, func() -> void:
			_wipe(left, 1.2 if i == 0 else 1.1))
	_after(1.35 * (3 if phase == 2 else 2) + 0.5, func() -> void:
		_set_pose("idle")
		_finish(1.2))


func _wipe(left: bool, sec: float) -> void:
	var x: float = -HW * 0.5 if left else HW * 0.5
	_zone(Shape.RECT, Vector3(x, 0, HD), Vector3(0, 0, -1), {"width": HW + 0.8, "length": HD * 2.0, "tint": CHALK}, sec, 20, "erase", func(_l: bool) -> void:
		FX.add_trauma(0.45)
		SFX.play("sledge_slam", 1.0, 0.7)
		var b: Node3D = ChalkFx.eraser(Vector3(HW, 1.7, 3.0)) if SeaFx.enabled() else _box(Vector3(HW, 1.4, 3.0), Color("#c98f4a"))
		if SeaFx.enabled(): # 擦过去留下一片横着的粉印
			PencilFx.lines(get_parent() as Node3D, Vector3(x, 0, -HD), Vector3(0, 0, 1), HD * 2.0, HW, 34, 0.26, 0.05, 0.75, Color("#7f988c"))
		get_parent().add_child(b)
		_extras.append(b)
		b.global_position = Vector3(x, 0.8, -HD)
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "global_position:z", HD, 0.26)
		tw.tween_property(b, "scale", Vector3.ONE * 0.05, 0.12)
		tw.tween_callback(b.queue_free)
		for k: int in range(10):
			FX.spawn_dust(Vector3(x + randf_range(-8, 8), 0.4, randf_range(-12, 12)), Vector3.UP, 8, CHALK, Vector3(1.4, 0.3, 1.4)))


# --- 镰刀：一正一反两下 ---
func _scythe() -> void:
	_set_pose("idle")
	if _rig != null:
		_rig.play("scythe")
	for i: int in range(3 if phase == 2 else 2):
		_after(0.62 * i, func() -> void:
			_face(_pp())
			var dir: Vector3 = _dir_to(_pp())
			_zone(Shape.CONE, global_position, dir, {"radius": 6.2, "half_angle": 1.05}, 0.72, 17, "scythe", func(_l: bool) -> void:
				if SeaFx.enabled():
					ChalkFx.slash(get_parent() as Node3D, global_position, dir, 6.4, 1.0 if i % 2 == 0 else -1.0)
				else:
					ArcanaFX.sword_fan(get_parent() as Node3D, global_position + Vector3.UP * 0.7, dir, 6.2, 1.05, CHALK)
				SFX.play("katana_slash", 2.0, 0.8)
				FX.add_trauma(0.25)
				_move_to(global_position + dir * 1.6, 0.12, 0.0, Callable())))
	_after(0.62 * (3 if phase == 2 else 2) + 0.7, func() -> void:
		if _rig != null:
			_rig.play("idle")
		_finish(1.2))


# --- 飞三角板：撞到画框会弹回来 ---
func _setsquares() -> void:
	_set_pose("rage")
	for i: int in range(6 if phase == 2 else 4):
		_after(0.3 * i, func() -> void:
			var pr := PrismMesh.new()
			pr.size = Vector3(1.9, 1.7, 0.18)
			var root := Node3D.new()
			var tri: MeshInstance3D = _mesh(pr, Color("#ffe98a"), true)
			tri.rotation.x = -PI * 0.5
			root.add_child(tri)
			if SeaFx.enabled():
				root.free()
				root = ChalkFx.set_square(1.25, Color("#ffe98a"))
			var d: Vector3 = _dir_to(_pp()).rotated(Vector3.UP, (i % 3 - 1) * 0.4)
			SFX.play("flail_whirl", 0.0, 1.5)
			_proj(root, global_position + d * 1.4 + Vector3.UP * 0.7, {"vel": d * 11.0, "radius": 0.9, "dmg": 12, "key": "square", "life": 3.6, "spin": 12.0, "steer": func(p: Dictionary, _d: float) -> void:
				var n: Vector3 = (p["node"] as Node3D).global_position
				var v: Vector3 = p["vel"]
				if absf(n.x) > HW - 0.8 and signf(v.x) == signf(n.x):
					v.x = -v.x
				if absf(n.z) > HD - 0.8 and signf(v.z) == signf(n.z):
					v.z = -v.z
				p["vel"] = v}))
	_after(3.2, func() -> void:
		_set_pose("idle")
		_finish(1.0))


# --- 大招：当堂测验。场上三个答案，时间到时没站在对的那个上面就挨罚；答对反而它自己受罚 ---
func _ultimate() -> void:
	_set_pose("rage")
	_move_to(Vector3(0, 0, -9.0), 0.4, 3.0, Callable())
	_exams += 1
	var rounds: int = mini(_exams, 2) # 第一次一道，第二次两道
	_say("当堂测验！", 1.4)
	# 第一题多给点时间，后面越来越快；题目贴在屏幕上的答题纸上
	var when: float = 0.7
	for r: int in range(rounds):
		var sec: float = [5.0, 4.4][r]
		_after(when, func() -> void: _quiz(sec, "第 %d / %d 题" % [r + 1, rounds]))
		when += sec + 1.1
	_after(when, func() -> void:
		_set_pose("idle")
		_say("下……下课", 1.6)
		_finish(2.4))


const RING := 3.4 # 答案圈的半径
var _sheet: QuizSheet
func _quiz(sec: float, no: String) -> void:
	var a: int = randi_range(3, 9)
	var b: int = randi_range(3, 9)
	var plus: bool = randf() < 0.4
	var ans: int = a + b if plus else a * b
	SFX.play("card_slot_full", 2.0)
	var opts: Array[int] = [ans, ans + (randi_range(1, 3) if plus else a), ans - (randi_range(1, 3) if plus else b)]
	opts.shuffle()
	var spots: Array[Vector3] = []
	for i: int in range(3): # 圈往中间收一点，跑得到
		spots.append(_ground(Vector3(-9.0 + 9.0 * i, 0, 0.5 if i != 1 else 3.0)))
	_sheet = QuizSheet.open(get_parent(), _player, no, "%d %s %d = ？" % [a, "+" if plus else "×", b], opts, spots, ans, sec)
	for i: int in range(3):
		var at: Vector3 = spots[i]
		var l: Label3D = _label(str(opts[i]), CHALK, Color("#17332a"), 230, 0.011)
		get_parent().add_child(l)
		l.global_position = at + Vector3.UP * 1.9
		_extras.append(l)
		var tw: Tween = l.create_tween()
		tw.tween_interval(sec)
		tw.tween_callback(l.queue_free)
		_zone(Shape.RING, at, Vector3.FORWARD, {"radius": RING, "inner": RING - 0.45, "tint": Color("#8ac6e8")}, sec, 0, "quiz", func(_l2: bool) -> void:
			if opts[i] == ans:
				_judge(at))


func _judge(right: Vector3) -> void:
	var ok: bool = _flat_dist(_pp(), right) <= RING + 0.1
	if is_instance_valid(_sheet):
		_sheet.judge(ok)
	FX.spawn_landing_ring(right, RING + 0.4)
	if ok:
		_say("算你蒙对了", 1.0)
		FX.spawn_popup(_pp() + Vector3.UP * 2.4, "答对！", true, Color("#ffe98a"))
		SFX.play("item_popup", 2.0, 1.2)
		var back: int = maxi(1, int(max_hp * 0.035))
		if hp > back + 1:
			_state = State.ATTACK
			take_damage(back, Vector3.UP, global_position + Vector3.UP * 2.0, "答对", true)
	else:
		_say("错！", 1.0, Color("#ff8a7a"))
		FX.add_trauma(0.6)
		SFX.play("bomb_explode", 1.0)
		FX.spawn_dust(_pp() + Vector3.UP, Vector3.UP, 20, CHALK, Vector3(1, 0.6, 1))
		_hit(18, global_position, "quiz")

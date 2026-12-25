class_name ClockBoss
extends ToyBoss
## 闹钟怪：专治赖床。指针是刀，铃声是浪，倒数完只有指针指着的那一格是安全的。
## 招式：扫针（跟着转）/ 响铃（钻缺口）/ 倒数（站进指针指的格子）/ 贪睡（趁睡打，响之前跑）/ 扔铃铛。
## 大招：起床！！——一圈圈铃声的缺口连着转，最后再来一次倒数；响完没电，愣三秒。

const REDD := Color("#e8432f")
const BRASS := Color("#f6b92e")
const INKY := Color("#1d1220")

var _nap: bool = false


func _init() -> void:
	kind = "闹钟怪"
	src_prefix = "clock"
	art_dir = "res://boss/art_boss/clock"
	sprite_height = 4.4
	hit_radius = 1.5
	move_speed = 3.4
	keep_dist = 5.0
	zone_tint = REDD
	ult_marks = [0.55]
	mid_boss = true
	ult_name = "起床！！！"
	ult_sub = "跟着缺口转圈"
	last_words = "再……再睡五分钟……"


func _make_body() -> ToyBody:
	return ClockBody.new()


func cb() -> ClockBody:
	return body as ClockBody


func _on_intro() -> void:
	_timer = 2.2
	_after(0.7, func() -> void:
		_ring_bell(1.0)
		_tell("七点了！七点零一了！七点零二了！", 2.0))


func _on_phase2() -> void:
	_ring_bell(1.4)
	_tell("你按了几次稍后提醒，自己数数！", 2.0)
	body.pose("jump")
	_after(1.0, func() -> void: body.pose("stand"))


func _ring_bell(k: float = 1.0) -> void:
	cb().ringing = k
	ToyKit.snd("clock_ring", "lamp_ding", -1.0, 1.0)


func _choose(dist: float) -> String:
	var w: Dictionary = {"hands": 1.1, "ring": 1.1, "count": 1.0, "bells": 1.1, "snooze": 0.7}
	if dist < 4.5:
		w["ring"] = 1.5
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"hands":
			_to_center(func() -> void: _hands())
		"ring":
			_rings(4 if phase == 2 else 3)
		"count":
			_to_center(func() -> void: _count(3 if phase == 2 else 2))
		"bells":
			_bells()
		"snooze":
			_snooze()
		_:
			_finish(0.5)


func _to_center(then: Callable) -> void:
	if _flat_dist(global_position, C) < 1.5:
		then.call()
		return
	body.pose("jump")
	_move_to(C, 0.55, 3.6, func() -> void:
		_squash = 0.7
		body.pose("stand")
		_impact(global_position, 2.4, 0.3)
		then.call())


# --- 扫针：时针短而慢，分针长而快，顺着转的方向跑 ---
func _needle(len: float, wide: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var h: float = wide * 0.5
	var g: MeshInstance3D = ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-h * 0.7, 0.6), Vector2(h * 0.7, 0.6), Vector2(h * 0.55, len - 2.4), Vector2(h * 1.25, len - 2.4), Vector2(0, len), Vector2(-h * 1.25, len - 2.4), Vector2(-h * 0.55, len - 2.4)]), 0.34), ToyKit.mat(col, 0.09, {}, INKY), Vector3(0, 0.55, 0), n)
	g.rotation.x = PI * 0.5
	return n


func _hands() -> void:
	_tell(["时间不等人。", "跟上，跟上！"].pick_random(), 1.8)
	body.pose("wide")
	var s: float = 1.0 if randf() < 0.5 else -1.0
	var a: float = atan2(_pp().x, _pp().z) + PI * 0.75 * s
	var fast: float = 1.55 if phase == 1 else 1.85
	var list: Array = [
		{"a": a, "spd": fast * -s, "len": 17.0, "w": 1.1, "node": _needle(17.0, 1.1, INKY)},
		{"a": a + PI, "spd": fast * -s * 0.62, "len": 9.5, "w": 1.6, "node": _needle(9.5, 1.6, REDD)}]
	var sec: float = 5.2 if phase == 1 else 6.4
	var arm: ToyHaz.Arm = ToyHaz.Arm.go(self, C, list, 1.05, sec, 16, "hands")
	for i: int in range(int(sec / 0.5)):
		_after(1.05 + 0.5 * i, func() -> void: ToyKit.snd("clock_tick", "lamp_ding", -8.0, 1.0 if i % 2 == 0 else 1.15))
	if phase == 2: # 转到一半，时间倒流
		_after(1.05 + sec * 0.48, func() -> void:
			if not is_instance_valid(arm):
				return
			_tell("倒着走！", 1.0)
			_ring_bell(0.5)
			for d: Dictionary in arm.arms:
				var v: float = float(d["spd"])
				d["spd"] = 0.0
				_after(0.55, func() -> void: d["spd"] = -v))
	_after(1.05 + sec, func() -> void:
		body.pose("stand")
		_finish(1.4))


# --- 响铃：声波一圈圈往外走，缺口是绿的 ---
func _rings(n: int) -> void:
	_tell(["叮铃铃铃铃！", "还不起？！"].pick_random(), 1.4)
	body.pose("wide")
	var gap: float = atan2(_pp().x - global_position.x, _pp().z - global_position.z) + randf_range(-0.7, 0.7)
	var turn: float = (1.0 if randf() < 0.5 else -1.0) * (0.75 if phase == 1 else 0.95)
	for i: int in range(n):
		_after(0.65 + 0.85 * i, func() -> void:
			_ring_bell(0.8)
			FX.add_trauma(0.15)
			ToyHaz.Ring.go(self, global_position, {"speed": 8.2 if phase == 1 else 9.2, "w": 1.1, "gap": gap + turn * i, "half": 0.42, "dmg": 14, "key": "ring", "col": REDD, "col2": BRASS}))
	_after(0.65 + 0.85 * n + 0.5, func() -> void:
		body.pose("stand")
		_finish(1.4))


# --- 倒数：整个场子是表盘，数到零只有指针指着的那一格没事 ---
func _count(rounds: int, then: Callable = Callable()) -> void:
	_tell("三声之内，站到我指的地方！", 2.0)
	body.pose("point")
	body.turn_max = 0.0
	var dial: ShaderMaterial = ToyHaz.marks(self, 1, Vector2(HW, HD) * 2.0, C, Color("#d8352a"), Color("#fff1cf"), 2)
	dial.set_shader_parameter("gap_h", 0.36)
	dial.set_shader_parameter("k", 0.0)
	var one: float = 2.35 if phase == 1 else 1.95
	var last: float = atan2(_pp().x, _pp().z)
	for i: int in range(rounds):
		var a: float = last + (1.0 if randf() < 0.5 else -1.0) * randf_range(0.9, 1.9)
		last = a
		_after(one * i, func() -> void:
			dial.set_shader_parameter("gap_a", a)
			dial.set_shader_parameter("boom", 0.0)
			_ramp(dial, "k", 0.0, 1.0, one - 0.1, true)
			cb().point = wrapf(PI - a, 0.0, TAU)
			SFX.play("card_slide", -4.0, 1.2))
		for q: int in range(3):
			_after(one * i + (one - 0.25) / 3.0 * q, func() -> void:
				ToyKit.snd("clock_tick", "lamp_ding", 0.0, 1.0 + 0.1 * q)
				body.kick("case", Vector3(0, 0, 3.0 if q % 2 == 0 else -3.0))
				var w: Node3D = _word(["3", "2", "1"][q], [BRASS, Color("#ff9a3a"), REDD][q], 190)
				_place(w, _pp() + Vector3(0, 3.6, 0))
				var tw: Tween = w.create_tween()
				tw.tween_property(w, "scale", Vector3.ONE * 1.35, 0.12).from(Vector3.ONE * 0.4).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.35)
				tw.tween_callback(func() -> void: _gone(w, 0.12)))
		_after(one * (i + 1) - 0.12, func() -> void:
			_ring_bell(0.7)
			dial.set_shader_parameter("boom", 1.0)
			_ramp(dial, "boom", 1.0, 0.0, 0.25)
			FX.add_trauma(0.45)
			var v: Vector3 = _pp() - C
			if v.length() > 2.6 and absf(wrapf(atan2(v.x, v.z) - a, -PI, PI)) > 0.36 + 0.2 / v.length():
				_hit(20, C, "late")
				_tell("迟到！", 0.9)
			elif v.length() <= 2.6:
				_hit(20, C, "late"))
	_after(one * rounds + 0.15, func() -> void:
		ToyHaz.fade_out(self, dial, 0.25)
		cb().point = -1.0
		body.turn_max = 0.6
		body.pose("stand")
		if then.is_valid():
			then.call()
		else:
			_finish(1.3))


# --- 扔铃铛：两只铃轮着扔，落地弹一下再响 ---
func _bell() -> Node3D:
	var n := Node3D.new()
	ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(0, 1.2), Vector2(0.75, 0.95), Vector2(1.15, 0.35), Vector2(1.25, 0.0), Vector2(0, 0.0)]), 18), ToyKit.mat(BRASS, 0.08, {}, INKY), Vector3.ZERO, n)
	ToyKit.part(ToyKit.ball(0.22, 1.0, 10), ToyKit.mat(REDD, 0.05, {}, INKY), Vector3(0, 1.26, 0), n)
	return n


func _bells() -> void:
	_tell(["接铃！", "左耳进，右耳出！"].pick_random(), 1.4)
	var n: int = 4 if phase == 1 else 6
	_strafe(2.4, 0.34 * n + 0.6)
	for i: int in range(n):
		_after(0.25 + 0.34 * i, func() -> void:
			body.kick("l" if i % 2 == 0 else "r", Vector3(-9, 0, 0))
			SFX.play("arm_sweep", -6.0, 1.3)
			var to: Vector3 = _aim([0, 1, 3, 2][i % 4])
			var b: Node3D = _bell()
			_lob(b, global_position + Vector3(0, 3.2, 0), to, 0.95, func(_p: Vector3) -> void: pass, 5.0)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 2.1}, 0.95, 14, "bell", func(_l: bool) -> void:
				ToyKit.snd("clock_ring", "lamp_ding", -8.0, 1.25)
				_impact(to, 1.7, 0.2)
				if phase == 2 and i % 2 == 1: # 二阶段：落地的铃还会荡开一小圈
					ToyHaz.Ring.go(self, to, {"speed": 7.0, "w": 0.8, "gap": randf() * TAU, "half": 0.9, "reach": 7.0, "dmg": 11, "key": "ring", "col": BRASS, "col2": Color.WHITE})))
	_box_in(3 if phase == 2 else 2, 11, 0.55)
	_after(0.34 * n + 1.5, func() -> void: _finish(1.2))


# --- 贪睡：它睡着了，随便打；圈亮起来就快跑 ---
func _snooze() -> void:
	_tell("……呼……再睡……五分钟……", 2.4)
	body.pose("sleep")
	cb().asleep = true
	_nap = true
	for i: int in range(3):
		_after(0.4 + 0.6 * i, func() -> void:
			var w: Node3D = _word("z", Color("#cfe0ff"), 120 + 40 * i)
			_place(w, global_position + Vector3(0.8 + 0.4 * i, 3.4 + 0.5 * i, 0))
			w.create_tween().tween_property(w, "position:y", w.position.y + 1.2, 0.9)
			get_tree().create_timer(0.9).timeout.connect(func() -> void: _gone(w, 0.1)))
	var nap: float = 2.0
	_after(nap, func() -> void:
		SFX.play("enemy_windup", 1.0, 1.3)
		_zone(Shape.CIRCLE, global_position, Vector3.FORWARD, {"radius": 7.4}, 1.0, 22, "wake", func(_l: bool) -> void:
			_nap = false
			cb().asleep = false
			body.snap("jump")
			_ring_bell(1.5)
			_impact(global_position, 5.0, 0.6)
			_tell("起床啦！！！", 1.2)
			ToyHaz.Ring.go(self, global_position, {"speed": 10.0, "w": 1.1, "gap": atan2(_pp().x - global_position.x, _pp().z - global_position.z) + randf_range(-0.9, 0.9), "half": 0.5, "dmg": 14, "key": "ring", "col": REDD, "col2": BRASS})))
	_after(nap + 1.9, func() -> void:
		body.pose("stand")
		_finish(1.2))


# === 大招 ===
func _ultimate() -> void:
	_to_center(func() -> void:
		body.pose("jump")
		_tell("起！床！起！床！起！床！", 2.4)
		var gap: float = atan2(_pp().x, _pp().z)
		var turn: float = 0.62 if randf() < 0.5 else -0.62
		var n: int = 8 if phase == 1 else 10
		var beat: float = 0.62
		for i: int in range(n):
			_after(0.5 + beat * i, func() -> void:
				_ring_bell(1.0)
				FX.add_trauma(0.12)
				ToyHaz.Ring.go(self, C, {"speed": 8.6, "w": 0.9, "gap": gap + turn * i, "half": 0.46, "dmg": 13, "key": "ring", "col": REDD if i % 2 == 0 else Color("#ff8a2e"), "col2": BRASS}))
		_after(0.5 + beat * n + 0.9, func() -> void:
			_count(1, func() -> void:
				body.pose("limp")
				_tell("没……没电了……", 2.0)
				_banner("趁现在！", "没电了")
				_finish(3.2))))


func counter_spot() -> Array:
	return [global_position + Vector3(0, 0, 2.2), global_position, true] if _nap else []


func _travel(to: Vector3) -> void: # 蹦着走，一蹦一响
	body.pose("jump")
	_move_to(to, 0.44, 2.6, func() -> void:
		_squash = 0.6
		cb().ringing = 0.35
		SFX.play("lamp_ding", -8.0, 1.2)
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	_nap = false
	if body != null:
		cb().asleep = false
		cb().point = -1.0
		body.turn_max = 0.6

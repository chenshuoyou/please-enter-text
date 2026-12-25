class_name IllusionBoss
extends ToyBoss
## 错觉师：你看到的，不一定是真的。
## 招式：换环（一拍换一次）/ 哪个是我（真的有影子、螺旋反着转）/ 螺旋弹幕 / 陀螺弹墙 / 看着我的眼睛（往里吸）/ 涟漪（二阶段，钻缺口）。
## 大招：天旋地转。整个地面变成大风车一边转一边翻，镜头也跟着歪；转完他自己先晕了。

const BEAT := preload("res://boss/grand/illusion/beat.gdshader")
const WAVE := preload("res://boss/grand/illusion/wave.gdshader")
const PULL := preload("res://boss/grand/illusion/pull.gdshader")

var _fakes: Array[Dictionary] = []
var _hiding: bool = false # 正在玩「哪个是我」
var _found: int = 0
var _spiral_a: float = 0.0
var _beat_m: ShaderMaterial = null
var _beat_mode: int = 0
var _beat_mid: Vector3 = Vector3.ZERO
var _beat_odd: int = 0
var _wheel: float = 0.0
var _wheel_v: float = 0.0
var _roll_to: float = 0.0
var _wave_m: ShaderMaterial = null
var _waves: Array[Dictionary] = []
var _pulling: float = 0.0
var _pull_m: ShaderMaterial = null


func _init() -> void:
	kind = "错觉师"
	src_prefix = "illusion"
	art_dir = "res://boss/art_boss/illusion"
	sprite_height = 4.8
	hit_radius = 1.45
	move_speed = 3.8
	keep_dist = 6.0
	zone_tint = Color("#7a1200")
	ult_name = "天旋地转"
	ult_sub = "橙色的地方要翻脸"
	last_words = "这也是……错觉吧……"


func _make_body() -> ToyBody:
	return IllusionBody.new()


func ib() -> IllusionBody:
	return body as IllusionBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.9, func() -> void: _tell("它们没在动。是你在动。", 2.0))


func _on_phase2() -> void:
	ib().whirl = 6.0
	body.pose("gaze")
	_tell("现在，数到三，你就醒不过来了。", 2.2)
	_after(1.4, func() -> void:
		ib().whirl = 1.5
		body.pose("stand"))


func _choose(dist: float) -> String:
	var w: Dictionary = {"swap": 1.0, "clones": 1.0, "spiral": 1.0, "top": 1.1, "gaze": 0.9}
	if phase == 2:
		w["wave"] = 1.2
	if dist > 9.0:
		w["gaze"] = 1.5
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"swap":
			_swap(6 if phase == 2 else 5)
		"clones":
			_clones(4 if phase == 2 else 3)
		"spiral":
			_spiral(3)
		"top":
			_top(5 if phase == 2 else 4)
		"gaze":
			_gaze()
		"wave":
			_wave(5)
		_:
			_finish(0.5)


# --- 换环：以他为圆心一圈一圈，橙的那些马上翻脸，下一拍换另一半 ---
func _swap(n: int) -> void:
	_tell(["哪圈在转？哪圈都没转。", "一，二，一，二。"].pick_random(), 1.8)
	body.pose("snap")
	ib().whirl = 3.0
	_beat_mode = 0
	_beat_mid = global_position
	_beat_m = _cover(BEAT, 2)
	_beat_m.set_shader_parameter("mode", 0)
	_beat_m.set_shader_parameter("mid", Vector2(_beat_mid.x, _beat_mid.z))
	_ramp(_beat_m, "show", 0.0, 1.0, 0.25)
	var one: float = 1.05 if phase == 1 else 0.88
	_beats(n, one, 14, 0.2, randi() % 2)
	_after(0.2 + one * n + 0.3, func() -> void:
		_beat_off()
		ib().whirl = 1.0
		body.pose("stand")
		_finish(1.1))


func _beats(n: int, one: float, dmg: int, delay: float, first: int) -> void:
	for i: int in range(n):
		_after(delay + one * i, func() -> void:
			if _beat_m == null:
				return
			_beat_odd = (first + i) % 2
			_beat_m.set_shader_parameter("odd", float(_beat_odd))
			_ramp(_beat_m, "k", 0.0, 1.0, one - 0.10)
			body.kick("hr", Vector3(0, 0, -7))
			SFX.play("lamp_ding", -8.0, 1.0 if i % 2 == 0 else 1.3))
		_after(delay + one * (i + 1) - 0.06, func() -> void:
			if _beat_m == null:
				return
			_ramp(_beat_m, "hit", 1.0, 0.0, 0.22)
			ToyKit.snd("flip", "page_split", -2.0, 0.9 if i % 2 == 0 else 1.1)
			FX.add_trauma(0.22)
			if _beat_bad(_pp()):
				_hit(dmg, _beat_mid, "beat"))


func _beat_bad(p: Vector3) -> bool:
	var d: Vector3 = p - _beat_mid
	var r: float = Vector2(d.x, d.z).length()
	var u: float = r / 3.0 if _beat_mode == 0 else atan2(d.z, d.x) / TAU * 8.0 + r * 0.16 + _wheel
	var f: float = u - floorf(u)
	var slack: float = 0.10 if _beat_mode == 0 else clampf(0.35 * 8.0 / (TAU * maxf(r, 1.0)), 0.0, 0.3)
	return posmod(int(floorf(u)), 2) == _beat_odd and f > slack and f < 1.0 - slack


func _beat_off() -> void:
	if _beat_m != null:
		var node: Node = _beat_m.get_meta("node")
		_ramp(_beat_m, "show", 1.0, 0.0, 0.2).tween_callback(node.queue_free)
	_beat_m = null


# --- 哪个是我：一圈一模一样的，只有真的有影子 ---
func _clones(n: int) -> void:
	_tell("哪个是我？提示：影子不会骗人。", 2.6)
	ToyKit.snd("vanish", "dash_whoosh", 0.0, 1.4)
	_found = 0
	var home: Vector3 = _inside(_pp(), 6.0)
	home = Vector3(clampf(home.x, -HW + 7.5, HW - 7.5), home.y, clampf(home.z, -HD + 6.0, HD - 7.0))
	var a0: float = randf() * TAU
	var me: int = randi() % n
	_line(0.0, 0.12)
	_after(0.16, func() -> void:
		_hiding = true
		var turn: float = 1.0 if randf() < 0.5 else -1.0
		var spot := func(i: int, k: float) -> Vector3:
			var a: float = a0 + TAU * i / n + turn * 2.4 * k
			return _ground(home + Vector3(cos(a) * 6.6, 0, sin(a) * 5.2))
		for i: int in range(n):
			if i == me:
				global_position = spot.call(i, 0.0)
			else:
				_fake(spot.call(i, 0.0), i)
		_line(1.0, 0.18)
		var tw: Tween = _tween_on(self)
		tw.tween_method(func(k: float) -> void:
			global_position = spot.call(me, k)
			for d: Dictionary in _fakes:
				if is_instance_valid(d["n"]):
					(d["n"] as Node3D).global_position = spot.call(int(d["i"]), k), 0.0, 1.0, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	var beat: float = 0.66 if phase == 1 else 0.52
	var shots: int = 7 if phase == 1 else 9
	for s: int in range(shots):
		_after(1.55 + beat * s, func() -> void:
			var who: Array = [self]
			for d: Dictionary in _fakes:
				if is_instance_valid(d["n"]):
					who.append(d["n"])
			_beam((who[s % who.size()] as Node3D).global_position, 13))
	_after(1.55 + beat * shots + 0.7, func() -> void:
		_hiding = false
		for d: Dictionary in _fakes.duplicate():
			_pop(d, false)
		_finish(1.2))


func _fake(at: Vector3, i: int) -> void:
	var h := Node3D.new()
	var b := IllusionBody.new()
	b.way = -ib().way
	b.whirl = ib().whirl
	h.add_child(b)
	_place(h, at)
	b.thin = 0.02
	_tween_on(h).tween_property(b, "thin", 1.0, 0.18)
	var hit := BigTarget.new()
	h.add_child(hit)
	var d: Dictionary = {"n": h, "b": b, "hit": hit, "i": i}
	hit.setup(1.4, 4.6, func(_a: int, _dir: Vector3) -> void:
		if hit.on:
			_tell(["那是错觉。", "你确定你看见我了？", "猜错了。"].pick_random(), 1.0)
			_pop(d, true))
	_fakes.append(d)


func _pop(d: Dictionary, angry: bool) -> void:
	_fakes.erase(d)
	if not is_instance_valid(d["n"]):
		return
	(d["hit"] as BigTarget).off()
	var h: Node3D = d["n"]
	var at: Vector3 = h.global_position
	SFX.play("glass_break", -6.0, 1.5)
	_tween_on(h).tween_property(d["b"], "thin", 0.02, 0.10)
	_gone(h, 0.14)
	if angry: # 打错了要挨一圈
		for i: int in range(8):
			_ball(at, TAU * i / 8.0, 7.5, 9)


func _beam(from: Vector3, dmg: int) -> void:
	var dir: Vector3 = _lev(_pp() - from)
	_zone(Shape.RECT, from, dir, {"width": 1.7, "length": 15.0}, 0.68, dmg, "beam", func(_l: bool) -> void:
		SFX.play("blade_line", -4.0, 1.2)
		var mi: MeshInstance3D = ToyKit.part(ToyKit.tube(0.42, 0.42, 1.0, 12), ToyKit.mat(IllusionBody.WHITE, 0.08, {"pat": 2, "scale": 6.0, "col2": IllusionBody.INK}, IllusionBody.HOT), Vector3.ZERO, null)
		_place(mi, from)
		var a: Vector3 = _ground(from) + Vector3.UP * 0.9
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: ToyKit.link(mi, a + dir * (1.2 + 13.0 * maxf(0.0, k * 2.0 - 1.0)), a + dir * (1.4 + 13.6 * minf(1.0, k * 2.6)), 1.0 - 0.5 * k), 0.0, 1.0, 0.26)
		tw.tween_callback(func() -> void:
			_extras.erase(mi)
			mi.queue_free()))


# --- 螺旋弹幕：三条臂往外甩，中途反着转 ---
func _spiral(arms: int) -> void:
	_tell(["看着中间，别眨眼。", "它在往外，还是往里？"].pick_random(), 1.8)
	body.pose("cast")
	ib().whirl = 5.0
	_spiral_a = randf() * TAU
	var turn: float = 1.0 if randf() < 0.5 else -1.0
	var n: int = 26 if phase == 1 else 34
	for i: int in range(n):
		_after(0.5 + 0.13 * i, func() -> void:
			var way: float = turn if i < n / 2 else -turn
			_spiral_a += way * 0.24
			ib().way = way
			if i % 2 == 0:
				SFX.play("card_flip", -10.0, 1.1)
			for k: int in range(arms):
				_ball(global_position, _spiral_a + TAU * k / arms, 7.2, 11))
	_after(0.5 + 0.13 * n + 0.6, func() -> void:
		ib().whirl = 1.0
		body.pose("stand")
		_finish(1.3))


func _ball(from: Vector3, a: float, sp: float, dmg: int) -> void:
	var v := Vector3(cos(a), 0, sin(a))
	var m: MeshInstance3D = ToyKit.part(ToyKit.ball(0.36, 1.0, 12), _ball_mat(), Vector3.ZERO, null)
	_proj(m, _ground(from) + v * 1.5 + Vector3.UP * 0.9, {"vel": v * sp, "radius": 0.36, "dmg": dmg, "key": "ball", "life": 2.4, "spin": 6.0})


static var _bm: ShaderMaterial = null


static func _ball_mat() -> ShaderMaterial:
	if _bm == null:
		_bm = ToyKit.mat(IllusionBody.WHITE, 0.10, {"pat": 2, "scale": 2.4, "col2": IllusionBody.INK}, IllusionBody.HOT)
	return _bm


# --- 陀螺：歪着身子满场撞墙 ---
func _top(n: int) -> void:
	_tell(["让开，让开。", "转起来就停不下来——"].pick_random(), 1.5)
	body.pose("tuck")
	ib().whirl = 9.0
	ToyKit.snd("top_spin", "whoosh", 0.0, 0.8)
	_after(0.25, func() -> void: _dash(n, _lev(_pp() - global_position)))


func _dash(left: int, dir: Vector3) -> void:
	var from: Vector3 = global_position
	var lx: float = ((HW - 1.4) * signf(dir.x) - from.x) / dir.x if absf(dir.x) > 0.01 else 99.0
	var lz: float = ((HD - 1.4) * signf(dir.z) - from.z) / dir.z if absf(dir.z) > 0.01 else 99.0
	var side: bool = lx < lz
	var l: float = clampf(minf(lx, lz), 1.0, 30.0)
	var to: Vector3 = _ground(from + dir * l)
	_zone(Shape.RECT, from, dir, {"width": 3.0, "length": l}, 0.62, 17, "top", func(_h: bool) -> void:
		SFX.play("dash_whoosh", 0.0, 1.2)
		_move_to(to, maxf(0.12, l / 46.0), 0.0, func() -> void:
			SFX.play("ball_slam", -4.0, 1.3)
			FX.add_trauma(0.4)
			_squash = 0.7
			FX.spawn_sparks(to + Vector3.UP, -dir, 14, IllusionBody.HOT)
			if left <= 1:
				ib().whirl = 1.0
				ib().dizzy = 0.7
				body.pose("limp")
				_after(1.4, func() -> void: ib().dizzy = 0.0)
				_finish(1.8)
				return
			if phase == 2:
				for i: int in range(5):
					_ball(to, atan2(-dir.z, -dir.x) - 1.0 + 0.5 * i, 7.0, 9)
			var back := Vector3(-dir.x if side else dir.x, 0, dir.z if side else -dir.z)
			var aim: Vector3 = _lev(_pp() - to)
			var next: Vector3 = _lev(back * 0.45 + aim) # 弹开的方向，偏向主角
			if side and next.x * dir.x > -0.05:
				next.x = -signf(dir.x) * 0.35
			if not side and next.z * dir.z > -0.05:
				next.z = -signf(dir.z) * 0.35
			_dash(left - 1, _lev(next)), IllusionBody.HOT))


# --- 看着我的眼睛：地上一个大漩涡往里吸，然后炸 ---
func _gaze() -> void:
	_tell("看着……我的……眼睛……", 2.4)
	body.pose("gaze")
	ib().whirl = 4.0
	_ramp_mad(1.0, 0.4)
	_pull_m = _decal(PULL, Vector2(26, 26), global_position, 2)
	_ramp(_pull_m, "show", 0.0, 1.0, 0.4)
	ToyKit.snd("hypno", "gravity", 0.0, 0.8)
	var sec: float = 2.9
	_after(0.35, func() -> void: _pulling = 4.3 if phase == 1 else 5.0)
	for i: int in range(3 if phase == 1 else 5): # 一边吸一边在你背后砸，逼你往两边绕
		_after(0.8 + (0.62 if phase == 1 else 0.40) * i, func() -> void:
			var out: Vector3 = _lev(_pp() - global_position)
			_zone(Shape.CIRCLE, _inside(_pp() + out * 1.2, 0.8), Vector3.FORWARD, {"radius": 1.8}, 0.75, 12, "eye"))
	_after(sec, func() -> void:
		_zone(Shape.CIRCLE, global_position, Vector3.FORWARD, {"radius": 5.6}, 0.72, 19, "gaze", func(_l: bool) -> void:
			_impact(global_position, 5.4, 0.55)
			body.kick("head", Vector3(-8, 0, 0))))
	_after(sec + 0.35, func() -> void:
		_pulling = 0.0
		if _pull_m != null and is_instance_valid(_pull_m.get_meta("node")):
			_ramp(_pull_m, "show", 1.0, 0.0, 0.3)
		_pull_m = null)
	_after(sec + 1.0, func() -> void:
		_ramp_mad(0.0, 0.3)
		ib().whirl = 1.0
		body.pose("stand")
		_finish(1.5))


func _ramp_mad(to: float, sec: float) -> void:
	_tween_on(self).tween_property(ib(), "mad", to, sec)


# --- 涟漪：黑环一圈圈往外推，钻缺口 ---
func _wave(n: int) -> void:
	_tell("缺口在哪？再看一眼，它又跑了。", 2.0)
	body.pose("gaze")
	ib().whirl = 3.0
	_wave_m = _cover(WAVE, 2)
	_wave_m.set_shader_parameter("mid", Vector2(global_position.x, global_position.z))
	_beat_mid = global_position
	_waves.clear()
	var a: float = atan2(_pp().z - global_position.z, _pp().x - global_position.x) + 0.7
	for i: int in range(n):
		_after(0.3 + 0.95 * i, func() -> void:
			ToyKit.snd("ripple", "gravity", -4.0, 1.3)
			_squash = 0.5
			_waves.append({"r": 0.6, "a": a + i * (0.75 if i % 2 == 0 else -0.55), "v": 0.16 * (1.0 if i % 2 == 0 else -1.0), "hit": false}))
	_after(0.3 + 0.95 * n + 2.2, func() -> void:
		if _wave_m != null:
			var node: Node = _wave_m.get_meta("node")
			_extras.erase(node)
			node.queue_free()
		_wave_m = null
		_waves.clear()
		ib().whirl = 1.0
		body.pose("stand")
		_finish(1.2))


func _tick_waves(delta: float) -> void:
	var d: Vector3 = _pp() - _beat_mid
	var r: float = Vector2(d.x, d.z).length()
	var a: float = atan2(d.z, d.x)
	var arr: Array = []
	for w: Dictionary in _waves:
		w["r"] = float(w["r"]) + 6.6 * delta
		w["a"] = float(w["a"]) + float(w["v"]) * delta
		var half: float = clampf(1.75 / maxf(float(w["r"]), 1.0), 0.24, 0.9) # 缺口大概三米半宽
		arr.append(Vector4(float(w["r"]), float(w["a"]), 0.55, half))
		var g: float = absf(fposmod(a - float(w["a"]) + PI * 0.5, PI) - PI * 0.5)
		if not bool(w["hit"]) and absf(r - float(w["r"])) < 0.5 and g > half + 0.02:
			w["hit"] = _hit(13, _beat_mid, "wave")
	arr.resize(6)
	for i: int in range(6):
		if arr[i] == null:
			arr[i] = Vector4.ZERO
	_wave_m.set_shader_parameter("ring", arr)


# === 大招：天旋地转 ===
func _ultimate() -> void:
	_tell("站稳了——站不稳的。", 2.0)
	_move_to(_ground(C), 0.45, 1.5, func() -> void:
		body.pose("gaze")
		ib().whirl = 7.0
		_ramp_mad(1.0, 0.5)
		_beat_mode = 1
		_beat_mid = _ground(C)
		_wheel = 0.0
		_wheel_v = 0.0
		_beat_m = _cover(BEAT, 2)
		_beat_m.set_shader_parameter("mode", 1)
		_beat_m.set_shader_parameter("mid", Vector2(C.x, C.z))
		_ramp(_beat_m, "show", 0.0, 1.0, 0.3)
		SFX.play("gravity", 2.0, 0.7)
		var n: int = 6 if phase == 1 else 8
		var one: float = 1.42 if phase == 1 else 1.20
		var turn: float = 1.0 if randf() < 0.5 else -1.0
		for i: int in range(n): # 每两拍换个方向转，镜头往反方向歪
			_after(0.3 + one * i, func() -> void:
				var s: float = turn * (1.0 if (i / 2) % 2 == 0 else -1.0)
				_wheel_v = 0.34 * s if phase == 1 else 0.46 * s
				_roll_to = -0.13 * s
				ib().way = s)
		_beats(n, one, 20, 0.3, randi() % 2)
		_after(0.3 + one * n + 0.25, func() -> void:
			_roll_to = 0.0
			_wheel_v = 0.0
			_beat_off()
			_ramp_mad(0.0, 0.3)
			ib().whirl = 1.0
			ib().dizzy = 1.0
			body.pose("limp")
			_tell("等……等等……我也……晕……", 2.2)
			_after(3.0, func() -> void: ib().dizzy = 0.0)
			_finish(3.2)))


# === 反制：在一圈假的里面打中真的 ===
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	if not ok or not _hiding or _state != State.ATTACK:
		return ok
	_found += 1
	if _found >= 3:
		_hiding = false
		for d: Dictionary in _fakes.duplicate():
			_pop(d, false)
		_stunned(3.8, "影子不会骗人", "看穿了！", "你……怎么认出来的？", "看穿")
		ib().dizzy = 1.0
		_after(3.4, func() -> void: ib().dizzy = 0.0)
	return ok


func counter_spot() -> Array:
	if _hiding:
		return [global_position + Vector3(0, 0, 2.3), global_position, true]
	return []


# === 每帧 ===
func _on_tick(delta: float) -> void:
	if _pulling > 0.0:
		_pull(global_position, _pulling, delta)
	if _pull_m != null:
		_pull_m.set_shader_parameter("roll", float(_pull_m.get_shader_parameter("roll") if _pull_m.get_shader_parameter("roll") != null else 0.0) + delta * 1.3)
	if _wave_m != null:
		_tick_waves(delta)
	if _beat_m != null and _beat_mode == 1:
		_wheel += _wheel_v * delta
		_beat_m.set_shader_parameter("rot", _wheel)
	FX.view_roll = lerpf(FX.view_roll, _roll_to, 1.0 - exp(-2.2 * delta))


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	for d: Dictionary in _fakes:
		if is_instance_valid(d["b"]):
			var b: IllusionBody = d["b"]
			b.look = _dir_to(_pp())
			b.mad = ib().mad
			b.tick(delta)
	if ib().thin < 0.5:
		_shadow.visible = false


func _line(to: float, sec: float) -> void:
	_tween_on(self).tween_property(ib(), "thin", maxf(to, 0.02), sec)


func _travel(to: Vector3) -> void: # 赶路：压成一条线，没了；在那边又从一条线展开
	SFX.play("page_split", -6.0, 1.5)
	_line(0.0, 0.12)
	_after(0.14, func() -> void:
		_move_to(to, 0.20, 0.0, func() -> void:
			_line(1.0, 0.14)
			_arrive()))


func _clear_hazards() -> void:
	super._clear_hazards()
	_fakes.clear()
	_waves.clear()
	_hiding = false
	_pulling = 0.0
	_roll_to = 0.0
	_wheel_v = 0.0
	_beat_m = null
	_wave_m = null
	_pull_m = null
	if body != null:
		ib().thin = 1.0
		ib().mad = 0.0
		ib().whirl = 1.0
		ib().dizzy = 0.0

class_name HeatBoss
extends ToyBoss
## 热感猎人：看不见你，只看得见热。
## 招式：热追踪弹（引到他自己身上）/ 狙击 / 动作探测（扫到你的时候别动）/ 隐身摸过来（看脚印）/ 踩点爆破（二阶段）。
## 大招：热成像。脚印是热的，会一个个炸；踩进冷水坑身子就凉了，他看不见你——趁凉摸过去打他。

const THERMAL := preload("res://boss/grand/heat/thermal.gdshader")
const SCAN := preload("res://boss/grand/heat/scan.gdshader")
const HEAT := Color("#e0314f")

var _scans: Array[Dictionary] = []
var _missiles: Array[Dictionary] = []
var _laser: MeshInstance3D = null
var _laser_on: bool = false
var _laser_to: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.ZERO
var _still: float = 0.0 # 主角现在走多快（平滑过）
var _ghosting: float = 1.0
var _step_cd: float = 0.0
var _self_hit: int = 0
# 大招
var _view: ShaderMaterial = null
var _feet: Array[Vector4] = []
var _cold: Array[Vector4] = []
var _chill: float = 0.0 # 身上还凉多久
var _poke: int = 0
var _ring: MeshInstance3D = null


func _init() -> void:
	kind = "热感猎人"
	src_prefix = "heat"
	art_dir = "res://boss/art_boss/heat"
	sprite_height = 5.0
	hit_radius = 1.45
	move_speed = 3.5
	keep_dist = 7.0
	zone_tint = HEAT
	ult_name = "热成像"
	ult_sub = "脚印会炸，凉的看不见"
	last_words = "信号……丢失……"


func _make_body() -> ToyBody:
	return HeatBody.new()


func hb() -> HeatBody:
	return body as HeatBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.9, func() -> void: _tell("三十六度五。找到你了。", 2.0))


func _on_phase2() -> void:
	hb().squint = 0.0
	_tell("开夜视。今晚没有掩体。", 2.0)
	body.pose("scan")
	_after(1.2, func() -> void:
		body.pose("stand")
		hb().squint = 0.35)


func _choose(dist: float) -> String:
	var w: Dictionary = {"missile": 1.2, "snipe": 1.2, "scan": 1.0, "stalk": 1.0}
	if phase == 2:
		w["track"] = 1.1
	if dist < 5.0:
		w["stalk"] = 1.6
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"missile":
			_launch(5 if phase == 2 else 3)
		"snipe":
			_snipe(4 if phase == 2 else 3)
		"scan":
			_scan(4 if phase == 2 else 3)
		"stalk":
			_stalk(3 if phase == 2 else 2)
		"track":
			_track(9)
		_:
			_finish(0.5)


# --- 热追踪弹：转弯慢，绕着他走，就会砸在他自己头上 ---
func _launch(n: int) -> void:
	_tell(["它只认热的，不认人。", "热追踪，放。"].pick_random(), 1.8)
	body.pose("launch")
	_self_hit = 0
	_missiles.clear()
	for i: int in range(n):
		_after(0.35 + 0.30 * i, func() -> void:
			body.kick("gun", Vector3(4.0, 0, 0))
			ToyKit.snd("missile_go", "rocket_launch", -4.0, 1.2)
			var a: float = TAU * i / n + 0.4
			var from: Vector3 = hb().muzzle.global_position
			var up: Vector3 = _inside(global_position + Vector3(cos(a), 0, sin(a)) * 3.2, 0.5)
			_lob(_shell(), from, _ground(up) + Vector3.UP * 1.0, 0.65, func(p: Vector3) -> void: _seek(p, i), 0.0))
	_after(0.35 + 0.30 * n + 0.5, func() -> void: body.pose("stand"))
	_strafe(2.6, 0.30 * n + 4.4)
	_after(0.35 + 0.30 * n + 4.2, func() -> void: _finish(1.0))


func _shell() -> Node3D:
	var n := Node3D.new()
	var m := Node3D.new()
	n.add_child(m)
	m.rotation.x = PI * 0.5
	ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.85), Vector2(0.16, 0.62), Vector2(0.24, 0.35), Vector2(0.24, -0.55), Vector2(0, -0.55)]), 12), ToyKit.mat(Color("#e9eeec"), 0.05, {}, HeatBody.LINE), Vector3.ZERO, m)
	ToyKit.part(ToyKit.tube(0.26, 0.26, 0.18, 12), ToyKit.mat(HEAT, 0.05, {}, HeatBody.LINE), Vector3(0, 0.30, 0), m)
	for i: int in range(3):
		var f: MeshInstance3D = ToyKit.part(ToyKit.box(0.06, 0.36, 0.62), ToyKit.mat(HEAT, 0.03, {}, HeatBody.LINE), Vector3(0, -0.46, 0), m)
		f.rotation.y = TAU / 3.0 * i
	ToyKit.part(ToyKit.ball(0.17, 2.0, 10), ToyKit.mat(Color("#ffc23a"), 0.0, {"pat": 4}), Vector3(0, -0.72, 0), m)
	return n


func _seek(from: Vector3, i: int) -> void:
	if _state == State.DEAD:
		return
	var v0: Vector3 = _lev(_pp() - from)
	var n: Node3D = _shell()
	var d: Dictionary = _proj(n, from, {"vel": v0 * 6.0, "radius": 0.7, "dmg": 14, "key": "missile", "life": 3.7 + 0.12 * i, "steer": func(p: Dictionary, delta: float) -> void:
		var node: Node3D = p["node"]
		var v: Vector3 = p["vel"]
		var want: Vector3 = _lev(_pp() - node.global_position)
		var a: float = clampf(v.signed_angle_to(want, Vector3.UP), -2.1 * delta, 2.1 * delta) # 转弯慢
		v = v.rotated(Vector3.UP, a).normalized() * minf(10.5, v.length() + 3.2 * delta)
		p["vel"] = v
		node.rotation.y = atan2(v.x, v.z)
		if int(float(p["t"]) * 20.0) != int((float(p["t"]) - delta) * 20.0):
			FX.spawn_sparks(node.global_position - v * 0.08, -v.normalized(), 2, Color("#ffb03a"))
		if float(p["t"]) > 0.7 and _state != State.DEAD and _flat_dist(node.global_position, global_position) < 1.7:
			p["life"] = 0.0
			_own_goal(node.global_position),
	"on_end": func(at: Vector3) -> void:
		ToyKit.snd("missile_boom", "bomb_small", -2.0, 1.15)
		FX.add_trauma(0.2)
		_impact(at, 1.2, 0.15)})
	_missiles.append(d)


func _own_goal(at: Vector3) -> void:
	_self_hit += 1
	FX.spawn_sparks(at + Vector3.UP, Vector3.UP, 24, Color("#ffb03a"))
	body.kick("head", Vector3(-6, 0, 5))
	if _self_hit >= 2:
		_stunned(3.4, "自己也是热的", "误伤！", "我也……三十六度五？", "误伤")
	else:
		_tell("喂，我是自己人！", 1.4)
		take_damage(maxi(1, roundi(max_hp * 0.012)), Vector3.BACK, global_position, "误伤", true)


# --- 狙击：红线跟着人走，停住的那一下就是要开枪 ---
func _snipe(n: int) -> void:
	_tell(["呼吸，放慢。", "一枪一个。"].pick_random(), 1.6)
	body.turn_max = PI
	body.pose("aim")
	hb().squint = 0.62
	var one: float = 1.28 if phase == 1 else 1.10
	for i: int in range(n):
		_after(0.25 + one * i, func() -> void:
			_laser_on = true
			SFX.play("lamp_ding", -8.0, 1.6))
		_after(0.25 + one * i + (0.62 if phase == 1 else 0.46), func() -> void:
			_laser_on = false
			var from: Vector3 = global_position
			var dir: Vector3 = _lev(_pp() - from)
			body.look = dir
			var fan: Array = [0.0] if not (phase == 2 and i == n - 1) else [-0.30, 0.0, 0.30]
			for a: float in fan:
				var d: Vector3 = dir.rotated(Vector3.UP, a)
				_zone(Shape.RECT, from, d, {"width": 2.0, "length": 42.0}, 0.60, 19, "snipe", func(_l: bool) -> void:
					_tracer(from + d * 2.2, d)
					if a == 0.0:
						ToyKit.snd("snipe", "sniper_shot", 0.0, 0.9)
						FX.add_trauma(0.4)
						body.kick("gun", Vector3(-9.0, 0, 0))
						FX.spawn_sparks(hb().muzzle.global_position, d, 18, Color("#ffd84a"))))
	_after(0.25 + one * n + 0.35, func() -> void:
		body.turn_max = 0.8
		body.pose("stand")
		hb().squint = 0.25
		_finish(1.3))


func _tracer(from: Vector3, dir: Vector3) -> void:
	var m: ShaderMaterial = ToyKit.mat(Color("#fff0c0"), 0.10, {"pat": 4}, HEAT)
	var mi: MeshInstance3D = ToyKit.part(ToyKit.tube(0.10, 0.10, 1.0, 8), m, Vector3.ZERO, null)
	_place(mi, from)
	var a: Vector3 = _ground(from) + Vector3.UP * 1.3
	var b: Vector3 = a + dir * 40.0
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: ToyKit.link(mi, a.lerp(b, k * 0.7), b, 1.6 * (1.0 - k) + 0.05), 0.0, 1.0, 0.18)
	tw.tween_callback(func() -> void:
		_extras.erase(mi)
		mi.queue_free())


func _tick_laser() -> void:
	if not _laser_on:
		if _laser != null and is_instance_valid(_laser):
			_laser.visible = false
		return
	if _laser == null or not is_instance_valid(_laser):
		_laser = ToyKit.part(ToyKit.tube(0.045, 0.045, 1.0, 6), ToyKit.mat(Color("#ff3048"), 0.0, {"pat": 4}), Vector3.ZERO, null)
		_place(_laser, Vector3.ZERO)
	_laser.visible = true
	body.look = _lev(_pp() - global_position)
	var a: Vector3 = hb().muzzle.global_position
	var to: Vector3 = _pp() + Vector3.UP * 0.9
	var d: Vector3 = to - a
	ToyKit.link(_laser, a, a + d * 1.02, 1.0)


# --- 动作探测：一道光墙扫过来，扫到你的时候站住别动 ---
func _scan(n: int) -> void:
	_tell("动作探测——谁动打谁。", 2.4)
	body.pose("scan")
	hb().squint = 0.0
	var one: float = 1.55 if phase == 1 else 1.25
	for i: int in range(n):
		_after(0.35 + one * i, func() -> void:
			var across: bool = i % 2 == 0
			var s: float = 1.0 if randf() < 0.5 else -1.0
			var dir: Vector3 = (Vector3.RIGHT if across else Vector3.BACK) * s
			_scan_line(dir, 2.1 if phase == 1 else 1.8)
			if phase == 2 and i % 2 == 1:
				_scan_line(-dir, 1.8))
	_after(0.35 + one * n + 1.0, func() -> void:
		body.pose("stand")
		hb().squint = 0.25
		_finish(1.1))


func _scan_line(dir: Vector3, sec: float) -> void:
	var across: bool = absf(dir.x) > 0.5
	var size := Vector2((HD if across else HW) * 2.0, (HW if across else HD) * 2.0)
	var m: ShaderMaterial = _decal(SCAN, size, Vector3.ZERO, 3, 0.02)
	var node: Node3D = m.get_meta("node")
	node.rotation.y = atan2(dir.x, dir.z)
	m.set_shader_parameter("size", size)
	ToyKit.snd("scan", "gravity", -6.0, 1.5)
	var d: Dictionary = {"m": m, "node": node, "dir": dir, "long": size.y, "t": 0.0, "sec": sec, "done": false}
	_scans.append(d)


func _tick_scans(delta: float) -> void:
	for i: int in range(_scans.size() - 1, -1, -1):
		var d: Dictionary = _scans[i]
		if not is_instance_valid(d["node"]):
			_scans.remove_at(i)
			continue
		d["t"] = float(d["t"]) + delta
		var k: float = float(d["t"]) / float(d["sec"])
		(d["m"] as ShaderMaterial).set_shader_parameter("at", k)
		var h: float = lerpf(-2.0, float(d["long"]) + 2.0, k) - float(d["long"]) * 0.5
		var off: float = _pp().dot(d["dir"]) - h
		if not bool(d["done"]) and absf(off) < 1.1 and _still > 1.4:
			if _hit(15, _pp() - (d["dir"] as Vector3), "scan"):
				d["done"] = true
				(d["m"] as ShaderMaterial).set_shader_parameter("bad", 1.0)
				ToyKit.snd("alarm", "siren", -6.0, 1.6)
				_tell("动了。", 0.9)
		if k >= 1.0:
			_scans.remove_at(i)
			_extras.erase(d["node"])
			(d["node"] as Node).queue_free()


# --- 隐身：披风一裹就没影了，只剩地上三个脚印在绕圈 ---
func _stalk(left: int) -> void:
	if left == (3 if phase == 2 else 2):
		_tell(["看脚印。", "你看得见我吗？"].pick_random(), 1.6)
	SFX.play("dash_whoosh", -4.0, 0.7)
	body.pose("wind")
	_fade_to(0.0, 0.22)
	var a0: float = atan2(global_position.x - _pp().x, global_position.z - _pp().z)
	var turn: float = (1.0 if randf() < 0.5 else -1.0) * randf_range(1.5, 2.6)
	var from: Vector3 = global_position
	var sec: float = 0.95 if phase == 1 else 0.75
	var tw: Tween = _tween_on(self)
	tw.tween_interval(0.2)
	tw.tween_method(func(k: float) -> void:
		var r: float = lerpf(_flat_dist(from, _pp()), 3.4, k)
		var a: float = a0 + turn * k
		var p: Vector3 = _inside(_pp() + Vector3(sin(a), 0, cos(a)) * r, 1.0)
		global_position = _ground(global_position.lerp(p, 0.25))
		_step_cd -= get_process_delta_time()
		if _step_cd <= 0.0:
			_step_cd = 0.12
			_print(global_position), 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		_fade_to(1.0, 0.12)
		body.turn_max = PI
		var dir: Vector3 = _lev(_pp() - global_position)
		body.look = dir
		SFX.play("enemy_windup", 0.0, 1.2)
		_zone(Shape.CONE, global_position, dir, {"radius": 6.0, "half_angle": 1.05}, 0.62, 18, "slash", func(_l: bool) -> void:
			body.snap("slash")
			SFX.play("arm_sweep", 1.0, 1.1)
			FX.add_trauma(0.35))
		_after(0.95, func() -> void:
			body.turn_max = 0.8
			if left > 1:
				_stalk(left - 1)
			else:
				body.pose("stand")
				_finish(1.5)))


func _fade_to(k: float, sec: float) -> void:
	_tween_on(self).tween_method(func(v: float) -> void:
		_ghosting = v
		body.set_fade(v)
		_shadow.visible = v > 0.5, _ghosting, k, sec)


func _print(at: Vector3) -> void:
	for i: int in range(3):
		var a: float = TAU / 3.0 * i + randf() * 0.4
		var q: MeshInstance3D = ToyKit.part(ToyKit.tube(0.20, 0.20, 0.03, 10), ToyKit.mat(HeatBody.DEEP, 0.0), Vector3.ZERO, null)
		_place(q, _ground(at + Vector3(sin(a) * 0.8, 0, cos(a) * 0.7)) + Vector3.UP * ground_y)
		var tw: Tween = q.create_tween()
		tw.tween_interval(0.7)
		tw.tween_callback(func() -> void: _gone(q, 0.2))


# --- 踩点爆破：你站过的地方，过一会儿炸 ---
func _track(n: int) -> void:
	_tell("标定中。你走一步，我炸一步。", 2.0)
	body.pose("aim")
	_strafe(2.6, 0.30 * n + 0.8)
	for i: int in range(n):
		_after(0.15 + 0.30 * i, func() -> void: _bomb(_pp(), 0.85, 2.0, 15))
	_after(0.15 + 0.30 * n + 1.0, func() -> void:
		body.pose("stand")
		_finish(1.2))


func _bomb(at: Vector3, sec: float, r: float, dmg: int) -> void:
	var p: Vector3 = _inside(at, 0.5)
	_zone(Shape.CIRCLE, p, Vector3.FORWARD, {"radius": r}, sec, dmg, "foot", func(_l: bool) -> void:
		ToyKit.snd("heat_pop", "bomb_small", -6.0, 1.3 + randf() * 0.2)
		_impact(p, r * 0.8, 0.16)
		FX.spawn_sparks(p + Vector3.UP * 0.3, Vector3.UP, 12, Color("#ffb03a")))


# === 大招：热成像 ===
func _ultimate() -> void:
	SFX.play("light_off", 2.0, 0.8)
	_view = _cover(THERMAL, 1, 10.0, -0.02)
	_ramp(_view, "dark", 0.0, 0.97, 0.25)
	_feet.clear()
	_cold.clear()
	_chill = 0.0
	_poke = 0
	body.pose("scan")
	hb().squint = 0.0
	for k: int in range(3): # 三个冷水坑，散开
		var best := Vector3.ZERO
		var far: float = -1.0
		for q: int in range(24):
			var p: Vector3 = _rand_spot(3.6)
			var d: float = _flat_dist(p, _pp()) * 0.6
			for c: Vector4 in _cold:
				d = minf(d, _flat_dist(p, Vector3(c.x, 0, c.y)))
			d = minf(d, _flat_dist(p, global_position) * 0.8)
			if d > far:
				far = d
				best = p
		_cold.append(Vector4(best.x, best.z, 2.9, 0))
	_ring = ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(1.05, 0.02), Vector2(1.18, 0.02), Vector2(1.18, 0.0), Vector2(1.05, 0.0)]), 28), ToyKit.mat(Color("#8ff4ff"), 0.0, {"pat": 4, "order": 5}), Vector3.ZERO, null)
	_place(_ring, _pp())
	_tell("热的都看得见。凉的……没有。", 2.4)
	var secs: float = 9.0 if phase == 2 else 7.6
	var beat: float = 0.36 if phase == 2 else 0.42
	for i: int in range(int(secs / beat)):
		_after(0.7 + beat * i, func() -> void:
			if _chill > 0.0:
				return
			var at: Vector3 = _pp()
			_feet.append(Vector4(at.x, at.z, 0.85, 0.8))
			if _feet.size() > 24:
				_feet.pop_front()
			_bomb(at, 1.25, 2.1, 16))
	for i: int in range(int(secs / 2.4)): # 隔一会儿补一枪；你是凉的，他就乱打
		_after(1.9 + 2.4 * i, func() -> void:
			var dir: Vector3 = _lev(_pp() - global_position)
			if _chill > 0.0:
				dir = dir.rotated(Vector3.UP, (1.0 if randf() < 0.5 else -1.0) * randf_range(0.7, 1.6))
				_tell(["……人呢？", "刚才还在这儿。", "设备坏了？"].pick_random(), 1.3)
			body.turn_max = PI
			body.pose("aim")
			body.look = dir
			var from: Vector3 = global_position
			_zone(Shape.RECT, from, dir, {"width": 2.0, "length": 42.0}, 0.75, 19, "snipe", func(_l: bool) -> void:
				_tracer(from + dir * 2.2, dir)
				ToyKit.snd("snipe", "sniper_shot", 0.0, 0.9)
				FX.add_trauma(0.35)
				body.kick("gun", Vector3(-9.0, 0, 0))
				body.turn_max = 0.8
				body.pose("scan")))
	_after(0.7 + secs + 0.9, func() -> void:
		_view_off()
		body.pose("limp")
		_tell("过热……散热中……", 1.8)
		_finish(2.8))


func _view_off() -> void:
	if _view != null and is_instance_valid(_view.get_meta("node")):
		var n: Node = _view.get_meta("node")
		_ramp(_view, "dark", 0.97, 0.0, 0.25).tween_callback(n.queue_free)
	_view = null
	if is_instance_valid(_ring):
		_extras.erase(_ring)
		_ring.queue_free()
	SFX.play("light_on", 0.0)


func _tick_view(delta: float) -> void:
	_chill = maxf(0.0, _chill - delta)
	for i: int in range(_cold.size()): # 踩进去就凉，坑也会被踩热、慢慢缩
		var c: Vector4 = _cold[i]
		if c.z > 0.3 and _flat_dist(_pp(), Vector3(c.x, 0, c.y)) < c.z:
			if _chill <= 0.0:
				SFX.play("lamp_ding", -4.0, 0.7)
				FX.spawn_sparks(_pp() + Vector3.UP, Vector3.UP, 10, Color("#8ff4ff"))
			_chill = 2.6
			c.z = maxf(0.0, c.z - delta * 0.95)
			_cold[i] = c
	for i: int in range(_feet.size()):
		var f: Vector4 = _feet[i]
		f.z = maxf(0.0, f.z - delta * 0.55)
		_feet[i] = f
	var a: Array = _feet.duplicate()
	a.resize(24)
	for i: int in range(24):
		if a[i] == null:
			a[i] = Vector4(0, 0, 0, 1)
	var b: Array = _cold.duplicate()
	b.resize(4)
	for i: int in range(4):
		if b[i] == null:
			b[i] = Vector4.ZERO
	_view.set_shader_parameter("feet", a)
	_view.set_shader_parameter("cold", b)
	_view.set_shader_parameter("me", Vector2(_pp().x, _pp().z))
	_view.set_shader_parameter("me_hot", 0.0 if _chill > 0.0 else 1.0)
	_view.set_shader_parameter("him", Vector2(global_position.x, global_position.z))
	if is_instance_valid(_ring):
		_ring.visible = _chill > 0.0
		_ring.global_position = _ground(_pp()) + Vector3.UP * (ground_y + 0.03)
		_ring.scale = Vector3.ONE * lerpf(0.35, 1.0, clampf(_chill / 2.6, 0.0, 1.0))


## 凉着的时候他看不见你：摸过去打几下，镜头就起雾了
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	if not ok or _view == null or _chill <= 0.0 or _state != State.ATTACK:
		return ok
	_poke += 1
	body.kick("head", Vector3(0, randf_range(-6, 6), 0))
	if _poke >= 4:
		_view_off()
		_stunned(4.6, "冷热交替", "镜头起雾！", "谁？！谁在那儿？！", "起雾")
		hb().foggy = 1.0
		_after(4.2, func() -> void: hb().foggy = 0.0)
	return ok


func counter_spot() -> Array:
	if _view != null:
		if _chill > 0.6:
			return [global_position + Vector3(0, 0, 2.2), global_position, true]
		for c: Vector4 in _cold:
			if c.z > 0.8:
				return [Vector3(c.x, 0, c.y), Vector3(c.x, 0, c.y), false]
	for d: Dictionary in _missiles: # 导弹：贴着他站
		if is_instance_valid(d.get("node")):
			return [global_position + Vector3(0, 0, 1.7 if fmod(_t_now(), 2.0) < 1.0 else -1.7), global_position, false]
	return []


func _t_now() -> float:
	return Time.get_ticks_msec() * 0.001


# === 每帧 ===
func _on_tick(delta: float) -> void:
	var v: Vector3 = _pp() - _was
	_was = _pp()
	v.y = 0.0
	_still = lerpf(_still, v.length() / maxf(delta, 0.001), 1.0 - exp(-16.0 * delta))
	_tick_scans(delta)
	_tick_laser()
	if _view != null:
		_tick_view(delta)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if _ghosting < 0.5:
		_shadow.visible = false


func _travel(to: Vector3) -> void: # 赶路：披风一裹，人没了，到地方再冒出来
	SFX.play("dash_whoosh", -6.0, 0.8)
	_fade_to(0.0, 0.14)
	_after(0.12, func() -> void:
		_move_to(to, 0.34, 0.0, func() -> void:
			_fade_to(1.0, 0.14)
			_squash = 0.5
			_arrive()))


func _clear_hazards() -> void:
	super._clear_hazards()
	_scans.clear()
	_missiles.clear()
	_laser = null
	_laser_on = false
	_view = null
	_ring = null
	_chill = 0.0
	_ghosting = 1.0
	if body != null:
		body.set_fade(1.0)
		body.turn_max = 0.8
		hb().squint = 0.25 if phase == 1 else 0.35

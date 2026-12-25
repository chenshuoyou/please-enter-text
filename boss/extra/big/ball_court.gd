class_name BallCourt
extends BigMove
## 冰茶哥·全场运球：几颗房子大的球从屏幕这边弹到那边，落地跟着拍子走，相邻两路错开半拍。
## 反制：最后一球会停在地上，打它一下就飞回去砸他。

const BEAT := 0.56
const STEP := 5.0
const LANE := 4.7
const R := 2.2 # 落地伤人的圈
const BR := 1.55 # 球多大

var _balls: Array[Dictionary] = [] # {node, shade, from, to, t, dur, r}
var _last: BigTarget = null


func _go() -> void:
	snd("whistle", 3.0)
	TeaFx.court(self, pp(), 9.0, Vector3.BACK, 1.6)
	var dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
	dirs.shuffle()
	dirs.append(Vector3.BACK)
	if not rage:
		dirs.remove_at(1)
	_round(dirs, 0)


func _round(dirs: Array[Vector3], i: int) -> void:
	if i >= dirs.size():
		after(0.35, _final)
		return
	var d: Vector3 = dirs[i]
	var side := Vector3(-d.z, 0, d.x)
	var n: int = 6 if absf(d.x) < 0.5 else 5
	var hops: int = 5 if absf(d.x) < 0.5 else 7
	var c: Vector3 = pp()
	for q: int in range(n):
		var lane: Vector3 = c + side * (q - (n - 1) * 0.5) * LANE
		var start: Vector3 = lane - d * STEP * (hops * 0.5 + (0.5 if q % 2 == 1 else 0.0))
		after(0.25 + (BEAT * 0.5 if q % 2 == 1 else 0.0), func() -> void: _run(start, d, hops))
	if i > 0:
		snd("whistle", -2.0, 1.15)
	after(0.25 + BEAT * (hops + 0.6), func() -> void: _round(dirs, i + 1))


func _run(start: Vector3, d: Vector3, hops: int) -> void:
	var b: Dictionary = _make(BR)
	(b["node"] as Node3D).global_position = start - d * STEP + Vector3.UP * 9.0
	_hop(b, start - d * STEP, start, d, hops)


func _make(r: float) -> Dictionary:
	var node: MeshInstance3D = TeaFx.ball(r)
	add_child(node)
	var sh: MeshInstance3D = shade(r * 0.9)
	add_child(sh)
	var b := {"node": node, "shade": sh, "r": r, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 0.0, "dur": 1.0, "h": 5.2, "cb": Callable()}
	_balls.append(b)
	return b


func _hop(b: Dictionary, from: Vector3, to: Vector3, d: Vector3, left: int) -> void:
	b["from"] = from
	b["to"] = to
	b["t"] = 0.0
	b["dur"] = BEAT
	b["cb"] = func() -> void:
		_bounce(to, 1.0)
		if left > 1:
			_hop(b, to, to + d * STEP, d, left - 1)
		else:
			_drop_ball(b)
	zone(DangerZone.Shape.DISC, to, d, {"radius": R}, BEAT, 12, "court")


func _bounce(at: Vector3, big: float) -> void:
	var loud: float = clampf(1.0 - flat(at, pp()) / 26.0, 0.0, 1.0)
	snd("ball_slam", lerpf(-13.0, 0.0, loud) + (4.0 if big > 1.0 else 0.0), 0.95 + randf() * 0.1)
	FX.add_trauma(0.10 * loud * big)
	FX.spawn_landing_ring(ground(at), R * big)
	TeaFx.splash(self, ground(at) + Vector3.UP * 0.2, 5, 5.0)
	smash(at, 1.6 * big)


func _drop_ball(b: Dictionary) -> void:
	_balls.erase(b)
	(b["shade"] as Node).queue_free()
	var n: Node3D = b["node"]
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "global_position", n.global_position + (b["to"] as Vector3 - b["from"] as Vector3) * 1.6 + Vector3.UP * 6.0, 0.45)
	tw.parallel().tween_property(n, "scale", Vector3.ONE * 0.2, 0.45)
	tw.tween_callback(n.queue_free)


func _tick(delta: float) -> void:
	for b: Dictionary in _balls.duplicate():
		if not _balls.has(b) or float(b["dur"]) <= 0.0:
			continue
		b["t"] = float(b["t"]) + delta
		var k: float = clampf(float(b["t"]) / float(b["dur"]), 0.0, 1.0)
		var n: Node3D = b["node"]
		var r: float = b["r"]
		var p: Vector3 = ground((b["from"] as Vector3).lerp(b["to"], k))
		var y: float = 4.0 * k * (1.0 - k) * float(b["h"])
		var sq: float = clampf(1.0 - minf(k, 1.0 - k) * 9.0, 0.0, 1.0) # 贴地那一下压扁
		n.global_position = p + Vector3.UP * (y + r * (1.0 - 0.28 * sq))
		n.scale = Vector3(1.0 + 0.16 * sq, 1.0 - 0.28 * sq, 1.0 + 0.16 * sq)
		var d: Vector3 = (b["to"] as Vector3) - (b["from"] as Vector3)
		if d.length_squared() > 0.1:
			n.rotate(Vector3(d.z, 0, -d.x).normalized(), delta * 6.0)
		(b["shade"] as Node3D).global_position = p + Vector3.UP * 0.05
		(b["shade"] as Node3D).scale = Vector3.ONE * clampf(1.0 - y * 0.07, 0.4, 1.0)
		if k >= 1.0:
			(b["cb"] as Callable).call()


# --- 最后一球：追着弹三下，停住 ---
func _final() -> void:
	var b: Dictionary = _make(2.1)
	b["h"] = 7.0
	_chase(b, boss.global_position, 3)


func _chase(b: Dictionary, from: Vector3, left: int) -> void:
	var to: Vector3 = inside(from + (pp() - from).limit_length(9.0), 1.0)
	b["from"] = from
	b["to"] = to
	b["t"] = 0.0
	b["dur"] = 0.74
	zone(DangerZone.Shape.DISC, to, Vector3.BACK, {"radius": 3.0}, 0.74, 16, "court")
	b["cb"] = func() -> void:
		_bounce(to, 1.6)
		if left > 1:
			_chase(b, to, left - 1)
		else:
			_rest(b, to)


func _rest(b: Dictionary, at: Vector3) -> void:
	b["dur"] = 0.0
	var n: Node3D = b["node"]
	n.scale = Vector3.ONE
	n.global_position = ground(at) + Vector3.UP * 2.1
	tell("球停了，打回去！", 2.0)
	var hop: Tween = n.create_tween().set_loops(3)
	hop.tween_property(n, "global_position:y", n.global_position.y + 0.7, 0.18).set_ease(Tween.EASE_OUT)
	hop.tween_property(n, "global_position:y", n.global_position.y, 0.18).set_ease(Tween.EASE_IN)
	_last = BigTarget.new()
	add_child(_last)
	_last.global_position = ground(at)
	_last.setup(2.2, 3.6, func(_amount: int, _dir: Vector3) -> void: _send(b))
	after(2.4, func() -> void:
		if is_instance_valid(_last) and _last.on:
			_last.off()
			_drop_ball(b)
			after(0.3, func() -> void: end(0.0)))


func _send(b: Dictionary) -> void:
	if not _last.on:
		return
	_last.off()
	snd("ball_slam", 5.0, 1.25)
	FX.trigger_hitstop(0.09)
	FX.add_trauma(0.4)
	FX.spawn_p5_hit((b["node"] as Node3D).global_position, true, true)
	var n: Node3D = b["node"]
	b["from"] = n.global_position
	b["to"] = boss.global_position
	b["h"] = 1.5
	b["t"] = 0.0
	b["dur"] = 0.30
	b["cb"] = func() -> void:
		var at: Vector3 = boss.global_position
		_bounce(at, 1.6)
		TeaFx.sheet(self, at, Vector3.BACK, PI, 5.0, 2.4, 0.6)
		boss.call("take_damage", 14, (at - pp()).normalized(), at + Vector3.UP, "还你", true)
		_drop_ball(b)
		end(2.8)

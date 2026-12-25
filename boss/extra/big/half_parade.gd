class_name HalfParade
extends BigMove
## 对半哥·四分八：一分二、二分四、四分八，八个小的排成一排蹦过整个场子，队伍里空一格。
## 反制：打飞一个就自己开出一个缺口，伤害照样算在本体头上。最后全体叠回去砸一下。

const MODEL := "res://boss/extra/art/half/model.glb"
const TALL: Array[float] = [4.1, 3.4, 2.8, 2.35]
const HOP := 0.34

var _us: Array[Dictionary] = [] # {body, rig, shade, from, to, t, dur, h, tall, out}
var _tag: Label3D
var _hurt_cd: float = 0.0
var _march: bool = false


func _go() -> void:
	if boss.has_method("set_away"):
		boss.call("set_away", true)
	_spawn(ground(boss.global_position), TALL[0])
	for i: int in range(3):
		after(0.30 + 0.62 * i, func() -> void: _split(i))
	after(0.30 + 0.62 * 3 + 0.25, func() -> void: _line(0))


func _spawn(at: Vector3, tall: float) -> Dictionary:
	var body := BigTarget.new()
	add_child(body)
	body.global_position = at
	var u := {"body": body, "from": at, "to": at, "t": 1.0, "dur": 1.0, "h": 0.0, "tall": tall, "out": 0.0}
	var rig := BossRig.new()
	body.add_child(rig)
	rig.setup(load(MODEL) as PackedScene, TALL[0], 0.0, "half")
	rig.play("hop")
	var sh: MeshInstance3D = shade(0.9)
	body.add_child(sh)
	sh.position.y = 0.05
	u["rig"] = rig
	u["shade"] = sh
	body.setup(0.95, 2.6, func(amount: int, dir: Vector3) -> void: _knock(u, amount, dir))
	_us.append(u)
	return u


func _jump(u: Dictionary, to: Vector3, sec: float, h: float) -> void:
	u["from"] = (u["body"] as Node3D).global_position
	u["to"] = ground(to)
	u["t"] = 0.0
	u["dur"] = sec
	u["h"] = h


func _split(i: int) -> void:
	tell(["一分二！", "二分四！", "四分八！"][i], 0.9)
	snd("stone_split", 2.0, 0.85 + 0.15 * i)
	FX.add_trauma(0.22)
	var olds: Array = _us.duplicate()
	var c := Vector3.ZERO
	for u: Dictionary in olds:
		c += (u["body"] as Node3D).global_position / olds.size()
	var n: int = olds.size() * 2
	for u: Dictionary in olds:
		var at: Vector3 = (u["body"] as Node3D).global_position
		ChunkBurst.burst(self, at + Vector3.UP * TALL[i] * 0.5, 9, HalfBoss.ROCK, 0.26, 4.5, 5.0, 0.4, 0.7)
		_spawn(at, TALL[i + 1])
	for q: int in range(_us.size()):
		_us[q]["tall"] = TALL[i + 1]
		var a: float = TAU * q / n + 0.4
		_jump(_us[q], inside(c + Vector3(cos(a), 0, sin(a)) * (1.7 + 0.9 * i), 1.0), 0.42, 1.8)


## 排队：九个格子站八个，空一格
func _line(pass_i: int) -> void:
	if pass_i >= (3 if rage else 2):
		_merge()
		return
	var d: Vector3 = [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][pass_i % 3]
	var wide: float = 2.55 if absf(d.x) > 0.5 else 3.3
	var side := Vector3(-d.z, 0, d.x)
	var c: Vector3 = pp()
	var back: float = 13.0 if absf(d.x) > 0.5 else 9.5
	var gap: int = randi_range(1, 7)
	if absi(gap - 4) < 2: # 缺口别正好在主角脸上，也别太远
		gap = [2, 6].pick_random()
	if absf(d.x) > 0.5: # 竖着的队：空位开在画面上方，下面会被界面挡住；贴着上边时没地方跑，才开在下面
		gap = 2 if (d.x > 0.0) == (c.z - area.position.y > 7.0) else 6
	var slot: int = 0
	for u: Dictionary in _us:
		if slot == gap:
			slot += 1
		u["slot"] = side * ((slot - 4) * wide + (0.9 if slot > gap else -0.9)) # 空位两边再让开一点
		slot += 1
		_jump(u, c - d * back + (u["slot"] as Vector3), 0.62, 4.0)
	if _tag == null:
		_tag = ExtraBossBase._label("空位", Color("#fff1cf"), Color("#1c1320"), 88, 0.010)
		add_child(_tag)
	_tag.visible = true
	_tag.set_meta("off", side * (gap - 4) * wide)
	tell("排好队！一人一格！" if pass_i == 0 else "换个方向再来！", 1.4)
	after(0.62, func() -> void: snd("stone_split", 0.0, 0.7))
	var hops: int = 9 if absf(d.x) > 0.5 else 7
	for i: int in range(hops):
		after(1.05 + HOP * i, func() -> void:
			_march = true
			for u: Dictionary in _us:
				if float(u["out"]) <= 0.0:
					_jump(u, c - d * (back - (2.9 if absf(d.x) > 0.5 else 2.7) * (i + 1)) + (u["slot"] as Vector3), HOP * 0.92, 1.3))
		after(1.05 + HOP * i + HOP * 0.9, _thump)
	after(1.05 + HOP * hops + 0.1, func() -> void:
		_march = false
		_tag.visible = false
		_line(pass_i + 1))


func _thump() -> void:
	snd("stone_hop", 0.0)
	FX.add_trauma(0.10)
	for u: Dictionary in _us:
		if float(u["out"]) <= 0.0:
			var at: Vector3 = (u["body"] as Node3D).global_position
			FX.spawn_dust(at + Vector3.UP * 0.1, Vector3.UP, 3, Palette.RUBBLE_DUST, Vector3(0.5, 0.1, 0.5))
			smash(at, 1.0)


func _knock(u: Dictionary, amount: int, dir: Vector3) -> void:
	if float(u["out"]) > 0.0:
		return
	if boss.has_method("away_hit"):
		boss.call("away_hit", amount, dir, (u["body"] as Node3D).global_position)
	if not _march:
		return
	u["out"] = 1.6
	var d := Vector3(dir.x, 0, dir.z).normalized()
	_jump(u, inside((u["body"] as Node3D).global_position + d * 6.0, 1.0), 0.55, 3.2)
	snd("stone_split", -2.0, 1.4)


func _merge() -> void:
	var at: Vector3 = inside(pp(), 3.0)
	tell("合——体！", 1.2)
	snd("giant_windup", 0.0, 0.8)
	zone(DangerZone.Shape.DISC, at, Vector3.BACK, {"radius": 5.2}, 1.15, 20, "merge", func(_h: bool) -> void:
		snd("paper_slam", 3.0, 0.8)
		snd("stone_split", 3.0, 0.7)
		FX.add_trauma(0.55)
		FX.trigger_hitstop(0.08)
		FX.spawn_p5_slam(at, 5.2)
		FX.spawn_landing_ring(at, 6.0)
		ChunkBurst.slabs(self.get_parent() as Node3D, at, 5.0, HalfBoss.ROCK)
		smash(at, 4.0)
		boss.global_position = at
		end(0.0))
	for u: Dictionary in _us:
		u["out"] = 0.0
		_jump(u, at, 1.12, 9.0)


func _undo() -> void:
	if is_instance_valid(boss) and boss.has_method("set_away"):
		boss.call("set_away", false)


func _tick(delta: float) -> void:
	_hurt_cd -= delta
	var mid := Vector3.ZERO
	var alive: int = 0
	for u: Dictionary in _us:
		u["t"] = float(u["t"]) + delta
		u["out"] = float(u["out"]) - delta
		var k: float = clampf(float(u["t"]) / float(u["dur"]), 0.0, 1.0)
		var body: BigTarget = u["body"]
		body.global_position = (u["from"] as Vector3).lerp(u["to"], k)
		var air: float = 4.0 * k * (1.0 - k) * float(u["h"])
		var rig: BossRig = u["rig"]
		rig.position.y = air
		rig.scale = rig.scale.lerp(Vector3.ONE * (float(u["tall"]) / TALL[0]), 1.0 - exp(-14.0 * delta))
		rig.tick(minf(delta, 0.05), 0.0, atan2(pp().x - body.global_position.x, pp().z - body.global_position.z))
		rig.place(0.0, Color(1, 1, 1, 0), 1.0, true)
		(u["shade"] as Node3D).scale = Vector3.ONE * clampf(1.0 - air * 0.08, 0.4, 1.0) * float(u["tall"]) * 0.3
		if u.has("slot") and float(u["out"]) <= 0.0:
			mid += body.global_position - (u["slot"] as Vector3)
			alive += 1
			if _march and _hurt_cd <= 0.0 and air < 1.0 and flat(body.global_position, pp()) < 1.25:
				if hurt(12, body.global_position, "parade"):
					_hurt_cd = 0.9
	if _tag != null and _tag.visible and alive > 0:
		_tag.global_position = mid / alive + (_tag.get_meta("off") as Vector3) + Vector3.UP * (1.7 + 0.2 * sin(t * 9.0))


func _near_more(pos: Vector3) -> bool:
	if not _march:
		return false
	for u: Dictionary in _us:
		if float(u["out"]) <= 0.0 and flat((u["body"] as Node3D).global_position, pos) < 3.0:
			return true
	return false

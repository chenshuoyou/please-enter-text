class_name ToyHaz
extends RefCounted
## 会自己动、自己算命中的危险物：一圈圈往外走的声波（有缺口）、转圈扫的长臂、横着飞过去的长条。
## 都挂在 Boss 的清场名单里，换阶段、倒下时一起消失。

const MARKS := preload("res://boss/grand/kit/floor_marks.gdshader")


static func marks(b: ToyBoss, mode: int, size: Vector2, at: Vector3, col: Color, col2: Color, order: int = 3) -> ShaderMaterial:
	var m: ShaderMaterial = b._decal(MARKS, size, at, order)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("col2", col2)
	return m


static func fade_out(b: ToyBoss, m: ShaderMaterial, sec: float) -> void:
	var tw: Tween = b._ramp(m, "fade", 1.0, 0.0, sec)
	tw.tween_callback((m.get_meta("node") as Node).queue_free)


## 声波圈。o：speed, w, gap(缺口朝哪), half(缺口半角，0=没有), reach, dmg, key, col, col2
class Ring extends Node3D:
	var b: ToyBoss
	var o: Dictionary
	var m: ShaderMaterial
	var r: float = 1.6
	var done: bool = false

	static func go(boss: ToyBoss, at: Vector3, opt: Dictionary) -> Ring:
		var n := Ring.new()
		n.b = boss
		n.o = opt
		boss._place(n, boss._ground(at))
		var s: float = float(opt.get("reach", 26.0)) * 2.0 + 2.0
		n.m = ToyHaz.marks(boss, 0, Vector2(s, s), at, opt.get("col", boss.zone_tint), opt.get("col2", Color("#fff3d6")), 4)
		n.m.set_shader_parameter("w", opt.get("w", 1.0))
		n.m.set_shader_parameter("gap_a", opt.get("gap", 0.0))
		n.m.set_shader_parameter("gap_h", opt.get("half", 0.0))
		n.m.set_shader_parameter("r", n.r)
		return n

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(b) or not is_instance_valid(b._player):
			return
		r += float(o.get("speed", 8.0)) * dt
		m.set_shader_parameter("r", r)
		var reach: float = float(o.get("reach", 26.0))
		m.set_shader_parameter("fade", clampf((reach - r) * 0.6, 0.0, 1.0))
		var v: Vector3 = b._pp() - global_position
		var d: float = Vector2(v.x, v.z).length()
		if not done and absf(d - r) < float(o.get("w", 1.0)) * 0.5 + 0.25:
			var off: float = absf(wrapf(atan2(v.x, v.z) - float(o.get("gap", 0.0)), -PI, PI))
			if off > float(o.get("half", 0.0)) + 0.25 / maxf(d, 1.0):
				if b._hit(int(o.get("dmg", 14)), global_position, String(o.get("key", "ring"))):
					done = true
			elif r > d:
				done = true
		if r >= reach:
			b._gone(m.get_meta("node") as Node)
			b._gone(self)


## 转圈扫的臂。arms：[{a 起始角, spd 转速, len, w, node 模型}]，wait 秒内只是影子
class Arm extends Node3D:
	var b: ToyBoss
	var arms: Array = []
	var wait: float = 1.0
	var sec: float = 5.0
	var inner: float = 1.4
	var dmg: int = 16
	var key: String = "arm"
	var t: float = 0.0
	var cd: float = 0.0
	var on_step: Callable = Callable()

	static func go(boss: ToyBoss, at: Vector3, list: Array, wait_sec: float, sweep_sec: float, damage: int, src: String) -> Arm:
		var n := Arm.new()
		n.b = boss
		n.arms = list
		n.wait = wait_sec
		n.sec = sweep_sec
		n.dmg = damage
		n.key = src
		boss._place(n, boss._ground(at))
		for d: Dictionary in list:
			n.add_child(d["node"] as Node3D)
			(d["node"] as Node3D).rotation.y = float(d["a"])
		return n

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(b) or not is_instance_valid(b._player):
			return
		t += dt
		cd -= dt
		var live: bool = t > wait
		var k: float = clampf(t / maxf(wait, 0.01), 0.0, 1.0)
		var out: float = clampf((wait + sec - t) / 0.25, 0.0, 1.0)
		var v: Vector3 = b._pp() - global_position
		for d: Dictionary in arms:
			var node: Node3D = d["node"]
			node.scale = Vector3(1.0 if live else 0.25 + 0.15 * sin(t * 22.0), 1.0, k * out + 0.001)
			if not live:
				continue
			d["a"] = float(d["a"]) + float(d["spd"]) * dt * clampf((t - wait) / 0.5, 0.15, 1.0)
			node.rotation.y = float(d["a"])
			var dir := Vector3(sin(float(d["a"])), 0, cos(float(d["a"])))
			var along: float = v.dot(dir)
			var across: float = absf(v.x * dir.z - v.z * dir.x)
			if cd <= 0.0 and out > 0.5 and along > inner and along < float(d["len"]) and across < float(d["w"]) * 0.5 + 0.30:
				if b._hit(dmg, global_position, key):
					cd = 0.9
		if live and on_step.is_valid():
			on_step.call(self, dt)
		if t > wait + sec:
			b._gone(self)


## 横着飞过去的长条（聊天气泡、修正带）。half 是半长半宽（x 沿飞行方向）
class Mover extends Node3D:
	var b: ToyBoss
	var vel: Vector3
	var half: Vector2
	var dmg: int = 12
	var key: String = "mover"
	var left: float = 5.0
	var cd: float = 0.0
	var roll: Node3D = null # 会滚的那一截
	var roll_v: float = 0.0

	static func go(boss: ToyBoss, at: Vector3, v: Vector3, half_size: Vector2, damage: int, src: String, node: Node3D, life: float) -> Mover:
		var n := Mover.new()
		n.b = boss
		n.vel = v
		n.half = half_size
		n.dmg = damage
		n.key = src
		n.left = life
		n.add_child(node)
		boss._place(n, boss._ground(at))
		return n

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(b) or not is_instance_valid(b._player):
			return
		global_position += vel * dt
		if roll != null:
			roll.rotate_object_local(Vector3.UP, roll_v * dt)
		cd -= dt
		left -= dt
		var v: Vector3 = b._pp() - global_position
		if cd <= 0.0 and absf(v.x) < half.x + 0.3 and absf(v.z) < half.y + 0.3:
			if b._hit(dmg, global_position, key):
				cd = 0.9
		if left <= 0.0:
			b._gone(self)
